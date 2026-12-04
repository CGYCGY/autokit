#!/usr/bin/env python3
"""metrics.py            : build $ORCH/metrics.jsonl (+ copy to $ROOT/metrics.jsonl) from timeline.jsonl
                          and each adapter's own session logs, priced from reference/pricing.json.
   metrics.py --probe A  : print "sessions=N tokens=T" for agent A over all its windows (smoke test).
Token fields are measured, never estimated; anything not found is null."""
import json, os, re, sys, glob, sqlite3, collections, datetime as dt
HOME = os.path.expanduser("~")
SKILL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def _root():
    r = os.environ.get("ROOT")
    if not r:
        run = os.environ.get("RUN") or sys.exit("ROOT or RUN not set (export RUN=<title>)")
        r = os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(__file__))), "runs", run)
    return os.path.realpath(r)
ROOT = _root()
ORCH = os.path.join(ROOT, ".orchestrator")
cfgp = os.environ.get("MAR_CONFIG") or os.path.join(ORCH, "config.json")
if not os.path.isfile(cfgp): cfgp = os.path.join(SKILL, "config.json")
CFG = json.load(open(cfgp)); WORK = os.environ.get("WORK") or os.path.join(ROOT, "workspaces")
PRICING = json.load(open(os.path.expandvars(CFG.get("pricing", "").replace("${CLAUDE_SKILL_DIR}", SKILL)) or os.path.join(SKILL, "reference/pricing.json")))["models"]
TERM = {"done", "failed", "timeout"}
def ts(s): return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)
def tsz(s): return dt.datetime.fromisoformat(s.replace("Z", "+00:00"))
def fmt(t): return t.strftime("%Y-%m-%dT%H:%M:%SZ")
def ws_of(agent):
    m = re.match(r"res-([a-z])-\d+$", agent)
    return os.path.join(WORK, m.group(1).upper()) if m else os.path.join(WORK, agent)
def letter(agent):
    m = re.match(r"res-([a-z])-", agent); return m.group(1).upper() if m else None
def inwin(t, windows): return any(s <= t <= (e or t) for s, e, _ in windows)
# ---- timeline -> windows
tl = [json.loads(l) for l in open(os.path.join(ORCH, "timeline.jsonl")) if l.strip()]
phases, sessions = {}, {}
for e in tl:
    a, m, p, ev, at = e["agent"], e["model"], e["phase"], e["event"], ts(e["at"])
    if a == "run": continue
    if p == "session":
        # first start wins: a later start event only carries the artifact pin
        if ev == "start" and a not in sessions: sessions[a] = (m, at)
        continue
    d = phases.setdefault((a, p), {"adapter": m, "windows": []})
    if ev == "prompt-sent": d["windows"].append([at, None, None])
    elif ev in TERM and d["windows"]: d["windows"][-1][1:] = [at, ev]   # last terminal event wins
# ---- artifacts: every session log becomes {"ws", "start", "msgs": [(at, usage)]} (interactive kinds) or
# {"ws", "start", "total": usage} (print kinds). Usage dict keys: input, cache_write, cache_read, output, cw5, cw1h.
def U(): return {"input": 0, "cache_write": 0, "cache_read": 0, "output": 0, "cw5": 0, "cw1h": 0}
def add(t, u):
    for k in t: t[k] += u.get(k, 0)
def a_claude(ws):
    out = []; slug = re.sub(r"[^A-Za-z0-9]", "-", ws)
    for f in glob.glob(f"{HOME}/.claude/projects/{slug}/*.jsonl"):
        seen = {}; first = None
        for l in open(f):
            try: d = json.loads(l)
            except Exception: continue
            if first is None and d.get("timestamp"): first = tsz(d["timestamp"])
            if d.get("type") == "assistant" and "usage" in d.get("message", {}):
                u = d["message"]["usage"]; cc = u.get("cache_creation") or {}
                seen[d["message"].get("id") or d.get("uuid")] = (tsz(d["timestamp"]), {"input": u.get("input_tokens", 0), "cache_write": u.get("cache_creation_input_tokens", 0),
                    "cache_read": u.get("cache_read_input_tokens", 0), "output": u.get("output_tokens", 0), "cw5": cc.get("ephemeral_5m_input_tokens", 0), "cw1h": cc.get("ephemeral_1h_input_tokens", 0)})
        if seen: out.append({"id": f, "ws": ws, "start": first or min(a for a, _ in seen.values()), "msgs": sorted(seen.values(), key=lambda x: x[0]), "note": "cache writes split 5m/1h from session log"})
    return out
def a_codex(ws):
    out = []; keys = ["input_tokens", "cached_input_tokens", "cache_write_input_tokens", "output_tokens", "reasoning_output_tokens"]
    for f in glob.glob(f"{HOME}/.codex/sessions/**/*.jsonl", recursive=True):
        try: head = json.loads(open(f).readline())
        except Exception: continue
        if head.get("payload", {}).get("cwd") != ws: continue
        prev = {k: 0 for k in keys}; msgs = []
        for l in open(f):
            try: d = json.loads(l)
            except Exception: continue
            pl = d.get("payload", {})
            if pl.get("type") == "token_count" and pl.get("info"):
                c = pl["info"]["total_token_usage"]; delta = {k: c.get(k, 0) - prev.get(k, 0) for k in keys}; prev = c
                # the counter is cumulative; each event becomes the increment since the previous one
                msgs.append((tsz(d["timestamp"]), {"input": delta["input_tokens"] - delta["cached_input_tokens"], "cache_read": delta["cached_input_tokens"],
                                                   "cache_write": delta["cache_write_input_tokens"], "output": delta["output_tokens"], "cw5": 0, "cw1h": 0}))
        if msgs: out.append({"id": f, "ws": ws, "start": tsz(head["timestamp"]), "msgs": msgs, "note": "deltas of the cumulative total_token_usage counter; reasoning tokens inside output"})
    return out
# Antigravity: protobuf-in-SQLite; field numbers verified 2026-09-12 (see reference/cli-adapters.md)
def _rv(b, i):
    s = r = 0
    while True:
        if i >= len(b): raise ValueError
        x = b[i]; r |= (x & 0x7f) << s; i += 1; s += 7
        if not x & 0x80: return r, i
        if s > 70: raise ValueError
def _dec(b, depth=0):
    out = []; i = 0
    while i < len(b):
        try: k, i = _rv(b, i)
        except ValueError: return None
        f, w = k >> 3, k & 7
        if f == 0: return None
        try:
            if w == 0: v, i = _rv(b, i); out.append((f, "v", v))
            elif w == 1: out.append((f, "f64", b[i:i+8])); i += 8
            elif w == 2:
                n, i = _rv(b, i)
                if i + n > len(b): return None
                blob = b[i:i+n]; i += n; sub = _dec(blob, depth + 1) if depth < 6 else None
                out.append((f, "msg", sub) if sub else (f, "bytes", blob))
            elif w == 5: out.append((f, "f32", b[i:i+4])); i += 4
            else: return None
        except ValueError: return None
    return out
def _leaves(t, path=""):
    out = {}
    for f, w, v in t:
        p = f"{path}.{f}"
        if w == "msg": out.update(_leaves(v, p))
        elif w == "v": out[p] = v
    return out
def a_agy(ws):
    out = []; base = f"{HOME}/.gemini/antigravity-cli"
    try:
        c = sqlite3.connect(f"file:{base}/conversation_summaries.db?mode=ro", uri=True)
        ids = [r[0] for r in c.execute("select conversation_id, workspace_uris from conversation_summaries") if f"file://{ws}" in (r[1] or "")]
    except Exception: return out
    for cid in ids:
        f = f"{base}/conversations/{cid}.db"
        if not os.path.isfile(f): continue
        msgs = []
        try: rows = sqlite3.connect(f"file:{f}?mode=ro", uri=True).execute("select metadata from steps order by idx")
        except Exception: continue
        for md, in rows:
            if not md: continue
            L = _leaves(_dec(md) or [])
            if ".9.3" not in L or ".1.1" not in L: continue
            msgs.append((dt.datetime.fromtimestamp(L[".1.1"], dt.timezone.utc), {"input": L.get(".9.2", 0), "cache_read": L.get(".9.5", 0), "output": L.get(".9.3", 0), "cache_write": 0, "cw5": 0, "cw1h": 0}))
        if msgs: out.append({"id": f, "ws": ws, "start": msgs[0][0], "msgs": msgs, "note": "usage from steps.metadata field 9 (2 uncached, 5 cached, 3 output incl. thinking); implicit cache, no write charge"})
    return out
def _sum_session_file(f, t):
    n = 0
    for l in open(f):
        try: d = json.loads(l)
        except Exception: continue
        if d.get("type") != "message": continue
        m = d.get("message", {}); u = m.get("usage")
        if m.get("role") != "assistant" or not u: continue
        n += 1; add(t, {"input": u.get("input", 0), "output": u.get("output", 0), "cache_read": u.get("cacheRead", 0), "cache_write": u.get("cacheWrite", 0)})
    return n
def a_print(ws, acfg):
    out = []; sdir = os.path.expanduser(acfg.get("session_dir", "")); adir = os.path.expanduser(acfg.get("artifacts_dir", "") or "")
    for f in glob.glob(f"{sdir}/**/*.jsonl", recursive=True):
        try: head = json.loads(open(f).readline())
        except Exception: continue
        if head.get("cwd") != ws or head.get("rlmDepth", 0) != 0: continue
        try: start = tsz(head["timestamp"])
        except Exception: start = dt.datetime.fromtimestamp(os.path.getmtime(f), dt.timezone.utc)
        t = U(); _sum_session_file(f, t); subs = 0; first_user = ""
        for l in open(f):
            try: d = json.loads(l)
            except Exception: continue
            if d.get("type") == "message" and d.get("message", {}).get("role") == "user":
                first_user = json.dumps(d["message"].get("content"), ensure_ascii=False)[:3000]; break
        rid = os.path.splitext(os.path.basename(f))[0]
        # Sub-agent sessions live under session-artifacts/<root>/sub-*/...; the root never rolls them up.
        if adir and os.path.isdir(os.path.join(adir, rid)):
            for g in glob.glob(f"{adir}/{rid}/**/*.jsonl", recursive=True):
                if os.path.basename(g).startswith("semantic"): continue
                subs += 1 if _sum_session_file(g, t) else 0
        out.append({"id": f, "ws": ws, "start": start, "total": t, "first_user": first_user, "note": f"root session + {subs} sub-agent file(s) from artifacts_dir"})
    return out
def artifacts_for(adapter, ws):
    acfg = CFG["adapters"].get(adapter, {}); kind = acfg.get("kind", adapter)
    if kind == "claude": return a_claude(ws)
    if kind == "codex": return a_codex(ws)
    if kind == "agy": return a_agy(ws)
    if kind == "print": return a_print(ws, acfg)
    return []
# ---- attribution. Exact when the session-start note carries "artifact=<path>" (session.sh --locate);
# otherwise agents and artifacts of one workspace are paired in start order (concurrent sessions of one
# letter start seconds apart, so "closest preceding start" alone mis-assigns them). Print-mode artifacts
# belong to the closest preceding prompt-sent whose window contains their start.
SLACK = dt.timedelta(seconds=60)
pinned = {}        # artifact id -> agent (interactive), from session-start notes
pinned_phase = {}  # artifact id -> (agent, phase) (print-mode), from terminal-event notes
for e in tl:
    m = re.search(r"artifact=(\S+)", e.get("note", "") or "")
    if not m: continue
    if e["phase"] == "session": pinned[m.group(1)] = e["agent"]
    else: pinned_phase[m.group(1)] = (e["agent"], e["phase"])
def ws_agents(ws):
    idx = {}
    for a, (ad, st) in sessions.items():
        if ws_of(a) == ws: idx[a] = st
    for (a, p), d in phases.items():
        if a not in idx and ws_of(a) == ws and d["windows"]: idx[a] = d["windows"][0][0]
    return sorted(idx.items(), key=lambda kv: kv[1])
def assign_interactive(arts, ws):
    """One artifact per agent. Pins first; then the artifact whose messages fall in windows that belong to
    this agent only (exclusive evidence); then start-order pairing for whatever is left."""
    agents = ws_agents(ws); owner = {}; free = [a for a, _ in agents]
    for art in arts:
        if art["id"] in pinned and pinned[art["id"]] in free: owner[art["id"]] = pinned[art["id"]]; free.remove(pinned[art["id"]])
    def wins(a): return [w for (ag, p), d in phases.items() if ag == a for w in d["windows"]]
    W = {a: wins(a) for a, _ in agents}
    def inside(t, ws_): return any(s <= t <= (e or t) for s, e, _ in ws_)
    scores = []
    for art in arts:
        if art["id"] in owner: continue
        for a in free:
            excl = sum(1 for at, _ in art["msgs"] if inside(at, W[a]) and not any(inside(at, W[b]) for b in free if b != a))
            if excl: scores.append((excl, art["id"], a))
    for excl, aid, a in sorted(scores, reverse=True):
        if aid not in owner and a in free: owner[aid] = a; free.remove(a)
    rest = sorted((art for art in arts if art["id"] not in owner), key=lambda x: x["start"])
    for art in rest:
        cands = [(st, a) for a, st in agents if a in free and st - SLACK <= art["start"]] or [(st, a) for a, st in agents if st - SLACK <= art["start"]]
        if not cands: continue
        _, a = max(cands); owner[art["id"]] = a
        if a in free: free.remove(a)
    return owner
def assign_print(art, wins):
    if art["id"] in pinned_phase: return pinned_phase[art["id"]]
    cands = [(w[0], a, p) for a, p, w in wins if w[0] - SLACK <= art["start"] <= (w[1] or art["start"])]
    if not cands: return None
    # concurrent tasks of one letter launch within seconds: prefer the window whose task name the prompt names
    task_re = re.compile(r"research-(T\d+)$")  # hoisted: a backslash inside an f-string expression is a SyntaxError before Python 3.12
    named = [c for c in cands if task_re.match(c[2]) and f"tasks/{task_re.match(c[2]).group(1)}-" in art.get("first_user", "")]
    _, a, p = max(named or cands); return (a, p)
_cache = {}
def agent_usage(agent, adapter):
    """-> {phase: (usage, nfiles, notes)} for one agent, computed once per (adapter, ws)."""
    ws = ws_of(agent); key = (adapter, ws)
    if key not in _cache:
        arts = artifacts_for(adapter, ws); kind = CFG["adapters"].get(adapter, {}).get("kind", adapter)
        per = collections.defaultdict(lambda: collections.defaultdict(lambda: [U(), 0, set()]))  # agent -> phase -> [usage, files, notes]
        wins = [(a, p, w) for (a, p), d in phases.items() if ws_of(a) == ws for w in d["windows"]]
        owner = {} if kind == "print" else assign_interactive(arts, ws)
        for art in arts:
            if kind == "print":
                ap = assign_print(art, wins)
                if not ap: continue
                a, p = ap; add(per[a][p][0], art["total"]); per[a][p][1] += 1; per[a][p][2].add(art["note"])
            else:
                a = owner.get(art["id"])
                if not a: continue
                for p, d in ((p, d) for (ag, p), d in phases.items() if ag == a):
                    hit = False
                    for at, u in art["msgs"]:
                        if any(s <= at <= (e or at) for s, e, _ in d["windows"]): add(per[a][p][0], u); hit = True
                    if hit: per[a][p][1] += 1; per[a][p][2].add(art["note"])
        _cache[key] = per
    return _cache[key].get(agent, {})
def cost_of(model, t):
    p = PRICING.get(model)
    if not p: return None
    cw = t["cache_write"]
    if "cache_write_5m" in p:
        cw5, cw1 = (t["cw5"], t["cw1h"]) if (t["cw5"] + t["cw1h"]) else (cw, 0)
        w = cw5 * p["cache_write_5m"] + cw1 * p.get("cache_write_1h", p["cache_write_5m"])
    else: w = cw * p.get("cache_write", p["input"])
    return (t["input"] * p["input"] + w + t["cache_read"] * p.get("cache_read", 0) + t["output"] * p["output"]) / 1e6
if len(sys.argv) > 4 and sys.argv[1] == "--locate":
    ad, ws, since = sys.argv[2], sys.argv[3], dt.datetime.fromtimestamp(float(sys.argv[4]) - 120, dt.timezone.utc)
    arts = [a for a in artifacts_for(ad, ws) if a["start"] >= since]
    print(max(arts, key=lambda a: a["start"])["id"] if arts else ""); sys.exit(0)
if len(sys.argv) > 2 and sys.argv[1] == "--probe":
    a = sys.argv[2]; ad = next((d["adapter"] for (ag, p), d in phases.items() if ag == a), None) or sessions.get(a, ("-",))[0]
    per = agent_usage(a, ad); n = sum(v[1] for v in per.values()); tok = sum(v[0]["input"] + v[0]["cache_read"] + v[0]["cache_write"] + v[0]["output"] for v in per.values())
    print(f"sessions={n} tokens={tok} adapter={ad} phases={list(per)}"); sys.exit(0)
# ---- assemble
lines = []
def emit(agent, adapter, phase, started, ended, wall, t, cost, src, notes):
    acfg = CFG["adapters"].get(adapter, {}); model = acfg.get("model", adapter)
    lines.append({"agent": agent, "letter": letter(agent), "model": model, "tool": adapter, "phase": phase, "started_at": started, "ended_at": ended,
                  "wall_seconds": wall, "input_tokens": t and t["input"], "cache_write_tokens": t and t["cache_write"], "cache_read_tokens": t and t["cache_read"],
                  "output_tokens": t and t["output"], "cost_usd": None if cost is None else round(cost, 4), "billing": acfg.get("billing", "unknown"), "cost_source": src, "notes": notes})
for a, (ad, st) in sorted(sessions.items()):
    firsts = [w[0] for (ag, p), d in phases.items() if ag == a for w in d["windows"]]
    if firsts: emit(a, ad, "startup", fmt(st), fmt(min(firsts)), int((min(firsts) - st).total_seconds()), None, None, "n/a", "session start -> first prompt")
    else: emit(a, ad, "startup", fmt(st), None, None, None, None, "n/a", "no prompt sent")
ORDER = {p: i for i, p in enumerate(["research", "merge", "judge-pass1", "rebuttal", "judge-pass2", "ranking", "verify", "html"])}
sum_wall = 0; sum_cost = 0.0
for (a, p) in sorted(phases, key=lambda k: (ORDER.get(k[1].split("-T")[0], 99), k[1], k[0])):
    d = phases[(a, p)]; ws_ = d["windows"]; last = ws_[-1]
    wall = int((last[1] - last[0]).total_seconds()) if last[1] else None
    notes = [f"outcome={last[2] or 'no terminal event'}"]
    if len(ws_) > 1: notes.append(f"attempts={len(ws_)} (wall = last attempt; tokens/cost = all attempts)")
    u = agent_usage(a, d["adapter"]).get(p); t = u[0] if u else None; src = "session-log" if u else "unavailable"
    cost = cost_of(CFG["adapters"].get(d["adapter"], {}).get("model", ""), t) if u else None
    if u: notes.append(f"{u[1]} session file(s)"); notes += sorted(u[2])
    else: notes.append("no session log matched this workspace and window")
    emit(a, d["adapter"], p, fmt(last[0]), fmt(last[1]) if last[1] else None, wall, t, cost, src, "; ".join(notes))
    if wall: sum_wall += wall
    if cost: sum_cost += cost
starts = [ts(e["at"]) for e in tl if e["agent"] == "run" and e["event"] == "start"]
ends = [ts(e["at"]) for e in tl if e["agent"] == "run" and e["event"] == "done"]
t0 = starts[0] if starts else min(ts(e["at"]) for e in tl); t1 = ends[-1] if ends else max(ts(e["at"]) for e in tl)
lines.append({"agent": "total", "letter": None, "model": None, "tool": None, "phase": "all", "started_at": fmt(t0), "ended_at": fmt(t1), "wall_seconds": sum_wall,
              "elapsed_seconds": int((t1 - t0).total_seconds()), "cost_usd": round(sum_cost, 4),
              "notes": "wall_seconds = sum of per-phase agent wall times (excl. startup); elapsed = first run start to last run done; cost sums list-price estimates incl. subscription-billed (notional) lines"})
out = os.path.join(ORCH, "metrics.jsonl")
with open(out, "w") as f:
    for l in lines: f.write(json.dumps(l, ensure_ascii=False) + "\n")
import shutil; shutil.copy(out, os.path.join(ROOT, "metrics.jsonl"))
print(f"{len(lines)} lines; elapsed={int((t1 - t0).total_seconds())}s agent-wall-sum={sum_wall}s cost=${sum_cost:.2f} -> {out}")
