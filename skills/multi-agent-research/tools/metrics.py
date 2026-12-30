#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""metrics.py            : build $ORCH/metrics.jsonl (+ copy to $ROOT/metrics.jsonl) from timeline.jsonl
                          and T3 Code's provider logs, priced from reference/pricing.json.
   metrics.py --probe A  : print "records=N tokens=T" for agent A over all its prompts (smoke test).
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
    m = re.match(r"res-([a-z])-", agent)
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
# ---- usage: every agent's prompts carry the tag [mar:<run>:<agent>], and T3 Code logs each child thread's provider
# traffic to its own file. Usage dict keys: input, cache_write, cache_read, output, cw5, cw1h.
T3 = os.path.expanduser(CFG.get("t3_userdata", "~/.t3/userdata"))
RUNNAME = os.path.basename(ROOT)
def U(): return {"input": 0, "cache_write": 0, "cache_read": 0, "output": 0, "cw5": 0, "cw1h": 0}
def add(t, u):
    for k in t: t[k] += u.get(k, 0)
def tag(agent): return f"[mar:{RUNNAME}:{agent}]"
def _events(f):
    for l in open(f, errors="replace"):
        i = l.find("{")
        if not l.startswith("[") or i < 0: continue
        try: yield tsz(l[1:l.index("]")]), json.loads(l[i:])
        except Exception: continue
def _logs(agent):
    """Child-thread logs only: the orchestrator's own log holds every tag, inside its tool calls."""
    t = tag(agent); out = []
    for f in glob.glob(f"{T3}/logs/provider/events.thread-*"):
        try:
            if t in open(f, errors="replace").read(): out.append(f)
        except OSError: pass
    return sorted(out)
def u_claude(agent):
    msgs = []; models = set()
    for f in _logs(agent):
        buf = []   # per-request usage since the last result, used only when a turn was cut off before its result
        for at, d in _events(f):
            p = (d.get("event") or {}).get("payload") or {}
            if p.get("type") == "stream_event" and (p.get("event") or {}).get("type") == "message_delta":
                u = p["event"].get("usage") or {}; cc = {}
                for it in u.get("iterations") or []: cc = it.get("cache_creation") or cc
                buf.append((at, {"input": u.get("input_tokens", 0), "cache_write": u.get("cache_creation_input_tokens", 0), "cache_read": u.get("cache_read_input_tokens", 0),
                                 "output": u.get("output_tokens", 0), "cw5": cc.get("ephemeral_5m_input_tokens", 0), "cw1h": cc.get("ephemeral_1h_input_tokens", 0)}))
            elif p.get("type") == "result":
                # The per-model block also counts requests the stream never shows (web search, compaction).
                mu = p.get("model_usage_since_last_result") or {}
                if mu:
                    for m, v in mu.items():
                        models.add(m)
                        msgs.append((at, {"input": v.get("inputTokens", 0), "cache_write": v.get("cacheCreationInputTokens", 0), "cache_read": v.get("cacheReadInputTokens", 0),
                                          "output": v.get("outputTokens", 0), "cw5": v.get("cacheCreationEphemeral5mInputTokens", 0), "cw1h": v.get("cacheCreationEphemeral1hInputTokens", 0)}))
                else: msgs += buf
                buf = []
        msgs += buf
    return msgs, "T3 provider log, per-turn model usage" + (f"; executed={','.join(sorted(models))}" if models else "")
def u_codex(agent):
    msgs = []
    for f in _logs(agent):
        prev = {}
        for at, d in _events(f):
            p = (d.get("event") or {}).get("payload") or {}
            if p.get("method") != "thread/tokenUsage/updated": continue
            pr = p.get("params") or {}; c = (pr.get("tokenUsage") or {}).get("total") or {}; q = prev.get(pr.get("threadId"), {})
            dl = {k: c.get(k, 0) - q.get(k, 0) for k in ("inputTokens", "cachedInputTokens", "cacheWriteInputTokens", "outputTokens")}
            prev[pr.get("threadId")] = c
            if any(dl.values()):
                # cachedInputTokens is a subset of inputTokens; reasoning tokens are inside outputTokens
                msgs.append((at, {"input": dl["inputTokens"] - dl["cachedInputTokens"], "cache_read": dl["cachedInputTokens"], "cache_write": dl["cacheWriteInputTokens"],
                                  "output": dl["outputTokens"], "cw5": 0, "cw1h": 0}))
    return msgs, "T3 provider log, deltas of the cumulative thread token counter"
# Antigravity: T3 logs no content for it, but keeps the CLI's own stores; usage is protobuf inside SQLite.
# Field numbers verified 2026-09-12 and again through T3 on 2026-12-31 (see reference/providers.md).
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
def u_agy(agent):
    msgs = []; t = tag(agent)
    for base in glob.glob(f"{T3}/providers/antigravity/*/antigravity-acp"):
        for tr in glob.glob(f"{base}/brain/*/.system_generated/logs/transcript_full.jsonl"):
            try:
                if t not in open(tr, errors="replace").read(): continue
            except OSError: continue
            cid = tr.split("/brain/")[1].split("/")[0]; f = f"{base}/conversations/{cid}.db"
            if not os.path.isfile(f): continue
            try: rows = sqlite3.connect(f"file:{f}?mode=ro", uri=True).execute("select metadata from steps order by idx").fetchall()
            except Exception: continue
            for md, in rows:
                if not md: continue
                L = _leaves(_dec(md) or [])
                if ".9.3" not in L or ".1.1" not in L: continue
                msgs.append((dt.datetime.fromtimestamp(L[".1.1"], dt.timezone.utc), {"input": L.get(".9.2", 0), "cache_read": L.get(".9.5", 0), "output": L.get(".9.3", 0), "cache_write": 0, "cw5": 0, "cw1h": 0}))
    return msgs, "Antigravity conversation store, steps.metadata field 9 (2 uncached, 5 cached, 3 output incl. thinking); no cache-write charge"
READERS = {"claudeAgent": u_claude, "codex": u_codex, "antigravity": u_agy}
_cache = {}
def agent_usage(agent, adapter):
    """-> {phase: (usage, nmsgs, notes)}. One agent is one T3 thread taking its prompts in order, so a usage record
    belongs to the latest prompt sent before it; the terminal event is not a bound, because the orchestrator can settle late.
    No slack on the comparison: a Claude turn logs its usage at its end, seconds before the next prompt is composed."""
    if agent not in _cache:
        rd = READERS.get(CFG["adapters"].get(adapter, {}).get("provider"))
        msgs, note = rd(agent) if rd else ([], "")
        starts = sorted((w[0], p) for (ag, p), d in phases.items() if ag == agent for w in d["windows"])
        per = {}
        for at, u in sorted(msgs, key=lambda x: x[0]):
            own = [p for s, p in starts if s <= at]
            if not own: continue
            e = per.setdefault(own[-1], [U(), 0, {note}]); add(e[0], u); e[1] += 1
        _cache[agent] = per
    return _cache[agent]
def cost_of(model, t):
    p = PRICING.get(model)
    if not p: return None
    cw = t["cache_write"]
    if "cache_write_5m" in p:
        cw5, cw1 = (t["cw5"], t["cw1h"]) if (t["cw5"] + t["cw1h"]) else (cw, 0)
        w = cw5 * p["cache_write_5m"] + cw1 * p.get("cache_write_1h", p["cache_write_5m"])
    else: w = cw * p.get("cache_write", p["input"])
    return (t["input"] * p["input"] + w + t["cache_read"] * p.get("cache_read", 0) + t["output"] * p["output"]) / 1e6
if len(sys.argv) > 2 and sys.argv[1] == "--probe":
    a = sys.argv[2]; ad = next((d["adapter"] for (ag, p), d in phases.items() if ag == a), None) or sessions.get(a, ("-",))[0]
    per = agent_usage(a, ad); n = sum(v[1] for v in per.values()); tok = sum(v[0]["input"] + v[0]["cache_read"] + v[0]["cache_write"] + v[0]["output"] for v in per.values())
    print(f"records={n} tokens={tok} adapter={ad} phases={list(per)} logs={len(_logs(a))}"); sys.exit(0)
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
    if u: notes.append(f"{u[1]} usage record(s)"); notes += sorted(u[2])
    else: notes.append("no usage found for this agent's tag in the T3 logs")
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
