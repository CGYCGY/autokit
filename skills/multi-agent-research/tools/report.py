#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""report.py [OUT.html] : self-contained post-mortem of the run from timeline.jsonl, metrics.jsonl,
notes.md and mapping.json. Sections: summary, per-phase time and cost, per-model time and cost, per-agent table, incidents
(failed/timeout events with their notes), inconsistencies. No JS, no external resources."""
import json, os, sys, html, collections, datetime as dt
def _root():
    r = os.environ.get("ROOT")
    if not r:
        run = os.environ.get("RUN") or sys.exit("ROOT or RUN not set (export RUN=<title>)")
        r = os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(__file__))), "runs", run)
    return os.path.realpath(r)
ROOT = _root(); ORCH = os.path.join(ROOT, ".orchestrator")
out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "run-report.html")
tl = [json.loads(l) for l in open(os.path.join(ORCH, "timeline.jsonl")) if l.strip()]
mx = [json.loads(l) for l in open(os.path.join(ORCH, "metrics.jsonl")) if l.strip()] if os.path.isfile(os.path.join(ORCH, "metrics.jsonl")) else []
mapping = json.load(open(os.path.join(ORCH, "mapping.json"))) if os.path.isfile(os.path.join(ORCH, "mapping.json")) else {}
notes = open(os.path.join(ORCH, "notes.md")).read() if os.path.isfile(os.path.join(ORCH, "notes.md")) else ""
E = html.escape
def ts(s): return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ")
total = next((m for m in mx if m["agent"] == "total"), {})
rows = [m for m in mx if m["agent"] != "total"]
ev = collections.Counter(e["event"] for e in tl)
# per-phase group
g = collections.defaultdict(lambda: {"cost": 0.0, "wall": 0, "n": 0})
for m in rows:
    p = m["phase"]; k = "research" if p.startswith("research") else p
    g[k]["cost"] += m.get("cost_usd") or 0; g[k]["wall"] += m.get("wall_seconds") or 0; g[k]["n"] += 1
tc = sum(v["cost"] for v in g.values()) or 1
incidents = [e for e in tl if e["event"] in ("failed", "timeout")]
attempts = collections.Counter((e["agent"], e["phase"]) for e in tl if e["event"] == "prompt-sent")
# inconsistencies worth flagging
issues = []
for (a, p), n in attempts.items():
    term = [e for e in tl if e["agent"] == a and e["phase"] == p and e["event"] in ("done", "failed", "timeout")]
    if len(term) > n: issues.append(f"{a} {p}: {len(term)} terminal events for {n} prompts (a superseded event; last one wins)")
    if not term: issues.append(f"{a} {p}: prompt-sent without a terminal event (wall time null)")
for m in rows:
    if m.get("cost_source") == "unavailable" and m["phase"] != "startup": issues.append(f"{m['agent']} {m['phase']}: no usage found in the T3 logs; tokens null")
css = """body{font:15px/1.5 system-ui,sans-serif;max-width:1100px;margin:0 auto;padding:24px 16px;color:#1b1b1b;background:#fafafa}
h1{font-size:1.6em}h2{margin-top:2em;border-bottom:1px solid #ccc}table{border-collapse:collapse;width:100%;font-size:.92em;margin:.6em 0}
th,td{border:1px solid #ddd;padding:4px 8px;text-align:left;vertical-align:top}th{background:#eee}td.n{text-align:right;font-variant-numeric:tabular-nums}
.wrap{overflow-x:auto}.k{display:inline-block;margin:4px 12px 4px 0;padding:6px 10px;border:1px solid #ddd;border-radius:6px;background:#fff}
.k b{display:block;font-size:1.3em}pre{white-space:pre-wrap;background:#f0f0f0;padding:8px;border-radius:4px}
@media(prefers-color-scheme:dark){body{background:#151515;color:#e6e6e6}th{background:#2a2a2a}th,td{border-color:#3a3a3a}.k{background:#1f1f1f;border-color:#3a3a3a}pre{background:#222}h2{border-color:#3a3a3a}}"""
def kpi(l, v): return f'<div class="k"><b>{E(str(v))}</b>{E(l)}</div>'
h = [f"<title>Run report</title><style>{css}</style><h1>Multi-agent research run report</h1>",
     f"<p>Generated {dt.datetime.now(dt.timezone.utc).strftime('%Y-%m-%d %H:%M UTC')} from <code>{E(ORCH)}</code>.</p><h2>1. Summary</h2><div>",
     kpi("elapsed (h)", round((total.get("elapsed_seconds") or 0) / 3600, 2)), kpi("agent wall (min)", round((total.get("wall_seconds") or 0) / 60, 1)),
     kpi("cost USD (list, notional for subscriptions)", round(total.get("cost_usd") or 0, 2)), kpi("agents", len({e['agent'] for e in tl if e['agent'] != 'run'})),
     kpi("prompts", ev["prompt-sent"]), kpi("failed", ev["failed"]), kpi("timeouts", ev["timeout"]), "</div>"]
if mapping: h.append("<p>Letter mapping (revealed only here): " + ", ".join(f"<b>{E(k)}</b> = {E(v)}" for k, v in mapping.items()) + "</p>")
h.append("<h2>2. Time and cost by phase</h2><div class=wrap><table><tr><th>phase</th><th>lines</th><th>wall min</th><th>cost USD</th><th>share</th></tr>")
for k, v in sorted(g.items(), key=lambda kv: -kv[1]["cost"]):
    h.append(f"<tr><td>{E(k)}</td><td class=n>{v['n']}</td><td class=n>{v['wall']/60:.1f}</td><td class=n>{v['cost']:.2f}</td><td class=n>{100*v['cost']/tc:.0f}%</td></tr>")
# per-model roll-up: the question "what did each model cost and how long did it run" in one table
pm = collections.defaultdict(lambda: {"agents": set(), "roles": set(), "n": 0, "wall": 0, "in": 0, "cr": 0, "out": 0, "cost": 0.0, "billing": set(), "null": 0})
for m in rows:
    if m["phase"] == "startup": continue
    k = m.get("model") or m.get("tool") or "?"; v = pm[k]
    v["agents"].add(m["agent"]); v["roles"].add("research" if m["phase"].startswith("research") else m["phase"]); v["n"] += 1
    v["wall"] += m.get("wall_seconds") or 0; v["in"] += m.get("input_tokens") or 0; v["cr"] += m.get("cache_read_tokens") or 0; v["out"] += m.get("output_tokens") or 0
    if m.get("cost_usd") is None: v["null"] += 1
    else: v["cost"] += m["cost_usd"]
    if m.get("billing"): v["billing"].add(m["billing"])
h.append("</table></div><h2>2b. Time and cost by model</h2><div class=wrap><table><tr><th>model</th><th>agents</th><th>roles</th><th>prompts</th><th>wall min</th><th>input</th><th>cache read</th><th>output</th><th>USD</th><th>share</th><th>billing</th></tr>")
for k, v in sorted(pm.items(), key=lambda kv: -kv[1]["cost"]):
    usd = f"{v['cost']:.2f}" + (f" (+{v['null']} null)" if v["null"] else "")
    h.append(f"<tr><td>{E(k)}</td><td>{len(v['agents'])}</td><td>{E(', '.join(sorted(v['roles'])))}</td><td class=n>{v['n']}</td><td class=n>{v['wall']/60:.1f}</td><td class=n>{v['in']:,}</td><td class=n>{v['cr']:,}</td><td class=n>{v['out']:,}</td><td class=n>{E(usd)}</td><td class=n>{100*v['cost']/tc:.0f}%</td><td>{E('/'.join(sorted(v['billing'])))}</td></tr>")
h.append("</table></div><p>Subscription-billed models are list-price notional; api-billed lines are real money and should be reconciled with the provider console.</p><h2>3. Per agent and phase</h2><div class=wrap><table><tr><th>agent</th><th>L</th><th>model</th><th>phase</th><th>min</th><th>in</th><th>cache w</th><th>cache r</th><th>out</th><th>USD</th><th>billing</th><th>notes</th></tr>")
for m in rows:
    n = lambda k: "" if m.get(k) is None else f"{m[k]:,}" if isinstance(m[k], int) else m[k]
    h.append(f"<tr><td>{E(m['agent'])}</td><td>{E(m.get('letter') or '')}</td><td>{E(m.get('model') or '')}</td><td>{E(m['phase'])}</td><td class=n>{'' if m.get('wall_seconds') is None else round(m['wall_seconds']/60,1)}</td>"
             f"<td class=n>{n('input_tokens')}</td><td class=n>{n('cache_write_tokens')}</td><td class=n>{n('cache_read_tokens')}</td><td class=n>{n('output_tokens')}</td><td class=n>{'' if m.get('cost_usd') is None else m['cost_usd']}</td><td>{E(m.get('billing') or '')}</td><td>{E(m.get('notes') or '')}</td></tr>")
h.append("</table></div><h2>4. Incidents</h2>")
if incidents:
    h.append("<div class=wrap><table><tr><th>at</th><th>agent</th><th>phase</th><th>event</th><th>note</th></tr>")
    for e in incidents: h.append(f"<tr><td>{E(e['at'])}</td><td>{E(e['agent'])}</td><td>{E(e['phase'])}</td><td>{E(e['event'])}</td><td>{E(e.get('note',''))}</td></tr>")
    h.append("</table></div>")
else: h.append("<p>No failed or timeout events.</p>")
if notes: h.append("<h3>Orchestrator notes</h3><pre>" + E(notes) + "</pre>")
h.append("<h2>5. Data inconsistencies</h2>" + ("<ul>" + "".join(f"<li>{E(i)}</li>" for i in issues) + "</ul>" if issues else "<p>None detected.</p>"))
h.append("<h2>6. Timeline</h2><div class=wrap><table><tr><th>at</th><th>agent</th><th>adapter</th><th>phase</th><th>event</th><th>note</th></tr>")
for e in tl: h.append(f"<tr><td>{E(e['at'])}</td><td>{E(e['agent'])}</td><td>{E(e['model'])}</td><td>{E(e['phase'])}</td><td>{E(e['event'])}</td><td>{E(e.get('note',''))}</td></tr>")
h.append("</table></div>")
open(out, "w", encoding="utf-8").write("\n".join(h))
print(f"{out} ({os.path.getsize(out)} bytes)")
