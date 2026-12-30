#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""task.py : the bookkeeping around one prompt to one T3 Code child agent. It never talks to T3 itself;
the orchestrator makes the delegate_task / t3_thread_send / task_cancel calls with what this prints.

  task.py research LETTER BRIEF [--fresh]          compose a research prompt for one brief (agent res-<l>-<Tn>)
  task.py send AGENT WHO PHASE PROMPT_FILE [EXPECT] [--timeout S] [--fresh]
  task.py nudge AGENT PHASE                        compose the one resume nudge for a prompt that left no output
  task.py started AGENT THREAD_ID TASK_ID          record the dispatch: the thread for later prompts, the task for a cancel
  task.py settle AGENT PHASE STATUS                STATUS: completed | failed | cancelled | timeout
  task.py watch                                    block until nothing is pending (exit 0) or a deadline passed (exit 3)
  task.py status                                   table of every prompt and its outcome

research / send / nudge print one JSON object: pass `task` verbatim, with `title` and `target`, to
delegate_task; when `thread` is set, send `task` to that thread with t3_thread_send instead.
settle exits 0 done, 1 failed, 2 timeout, and prints what to do next."""
import datetime as dt, json, os, re, sys, time

SKILL = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))


def _root():
    r = os.environ.get("ROOT")
    if not r:
        run = os.environ.get("RUN") or sys.exit("ROOT or RUN not set (prefix the command with RUN=<title>)")
        r = os.path.join(SKILL, "runs", run)
    return os.path.realpath(r)


ROOT = _root()
RUNNAME = os.path.basename(ROOT)
ORCH = os.path.join(ROOT, ".orchestrator")
STATE = os.path.join(ORCH, "state")
WORK = os.path.realpath(os.environ.get("WORK") or os.path.join(ROOT, "workspaces"))
os.makedirs(STATE, exist_ok=True)
cfgp = os.environ.get("MAR_CONFIG") or os.path.join(ORCH, "config.json")
if not os.path.isfile(cfgp):
    cfgp = os.path.join(SKILL, "config.json")
os.path.isfile(cfgp) or sys.exit(f"config missing: {cfgp} (copy config.json.example and fill it)")
CFG = json.load(open(cfgp))
TERMINAL = ("done", "failed", "timeout")


def now():
    return dt.datetime.now(dt.timezone.utc)


def iso(t):
    return t.strftime("%Y-%m-%dT%H:%M:%SZ")


def tl(agent, adapter, phase, event, note=None, at=None):
    d = {"agent": agent, "model": adapter, "phase": phase, "event": event, "at": iso(at or now())}
    if note:
        d["note"] = note
    with open(os.path.join(ORCH, "timeline.jsonl"), "a") as f:
        f.write(json.dumps(d, ensure_ascii=False) + "\n")


def ws_of(agent):
    m = re.match(r"res-([a-z])-", agent)
    return os.path.join(WORK, m.group(1).upper() if m else agent)


def adapter_for(who):
    if who in CFG["adapters"]:
        return who
    if len(who) == 1:
        return json.load(open(os.path.join(ORCH, "mapping.json")))[who.upper()]
    return CFG["roles"][who]["adapter"]


def timeout_for(phase):
    t = CFG.get("timeouts_s", {})
    return t.get(phase) or t.get(re.sub(r"-T\w+$", "", phase)) or t.get(phase.split("-")[0]) or t.get("research", 1800)


def spath(agent, phase):
    return os.path.join(STATE, f"task-{agent}--{re.sub(r'[^A-Za-z0-9.-]', '_', phase)}.json")


def load(agent, phase):
    p = spath(agent, phase)
    os.path.isfile(p) or sys.exit(f"no prompt recorded for {agent} {phase}; run send first")
    return json.load(open(p))


def save(st):
    json.dump(st, open(spath(st["agent"], st["phase"]), "w"), indent=1)


def thread_file(agent):
    return os.path.join(STATE, f"thread-{agent}")


def thread_of(agent):
    p = thread_file(agent)
    return open(p).read().strip() if os.path.isfile(p) else None


def task_id(agent):
    p = os.path.join(STATE, f"taskid-{agent}")
    return open(p).read().strip() if os.path.isfile(p) else None


def sig(path):
    if not path or not os.path.exists(path):
        return None
    s = os.stat(path)
    return f"{s.st_size}-{s.st_mtime_ns}"


def fresh(st):
    """An output left by an earlier attempt (a timeout keeps its partial file) is not proof this prompt was acted on."""
    e = st.get("expect")
    if not e:
        return True
    return os.path.exists(e) and os.path.getsize(e) > 0 and sig(e) != st.get("sig")


def compose(agent, who, phase, text, expect, timeout, is_fresh=False, note=""):
    ws = ws_of(agent)
    os.makedirs(ws, exist_ok=True)
    af = os.path.join(STATE, f"adapter-{agent}")
    adapter = open(af).read().strip() if os.path.isfile(af) else adapter_for(who)
    open(af, "w").write(adapter)
    a = CFG["adapters"][adapter]
    if is_fresh and os.path.isfile(thread_file(agent)):
        os.remove(thread_file(agent))
    if expect and not os.path.isabs(expect):
        expect = os.path.join(ws, expect)
    tag = re.sub(r"[^A-Za-z0-9.-]", "_", phase)
    # The prompt goes by file: T3 logs the task text, and the tag in it is how metrics.py finds this agent's usage.
    open(os.path.join(ws, f".task-{tag}.md"), "w").write(text)
    prior = json.load(open(spath(agent, phase))) if os.path.isfile(spath(agent, phase)) else {}
    attempt = prior.get("attempt", 0) + (0 if note else 1)
    st = {"agent": agent, "phase": phase, "adapter": adapter, "expect": expect, "sig": sig(expect), "sent_at": iso(now()),
          "deadline": int(time.time()) + int(timeout), "attempt": attempt, "outcome": None, "nudged": bool(note) or False}
    save(st)
    tl(agent, adapter, phase, "prompt-sent", f"attempt {attempt}{' ' + note if note else ''}")
    task = (f"[mar:{RUNNAME}:{agent}] Your working directory is {ws} . Change into it first; every relative path you are given is "
            f"inside it. Read the file `.task-{tag}.md` there and do exactly what it says.")
    out = {"agent": agent, "phase": phase, "title": f"mar {RUNNAME} {agent} {phase}", "task": task,
           "target": {"providerInstanceId": a["provider"], "model": a["model"], "options": a.get("options", {})},
           "thread": thread_of(agent), "timeout_s": int(timeout)}
    print(json.dumps(out, ensure_ascii=False, indent=1))


def args_flags(argv):
    flags = {"fresh": "--fresh" in argv, "timeout": None}
    rest = []
    it = iter(argv)
    for a in it:
        if a == "--fresh":
            continue
        if a == "--timeout":
            flags["timeout"] = next(it)
            continue
        rest.append(a)
    return rest, flags


def cmd_send(argv):
    rest, fl = args_flags(argv)
    len(rest) >= 4 or sys.exit("usage: task.py send AGENT WHO PHASE PROMPT_FILE [EXPECT] [--timeout S] [--fresh]")
    agent, who, phase, pf = rest[:4]
    expect = rest[4] if len(rest) > 4 else None
    text = open(pf, encoding="utf-8").read()
    left = re.findall(r"\{[A-Z_]+\}", text)
    if left:
        sys.exit(f"unfilled placeholder(s) in {pf}: {', '.join(sorted(set(left)))}")
    compose(agent, who, phase, text, expect, fl["timeout"] or timeout_for(phase), fl["fresh"])


def cmd_research(argv):
    rest, fl = args_flags(argv)
    len(rest) == 2 or sys.exit("usage: task.py research LETTER BRIEF [--fresh]")
    letter, brief = rest[0].upper(), os.path.basename(rest[1])
    ws = os.path.join(WORK, letter)
    sub = "tasks" if os.path.isfile(os.path.join(ws, "tasks", brief)) else "tasks-split"
    bp = os.path.join(ws, sub, brief)
    os.path.isfile(bp) or sys.exit(f"brief not in {ws}/tasks or tasks-split: {brief} (seed.sh copies them)")
    b = open(bp, errors="ignore").read()
    sb = CFG.get("search_budget", {})
    m = re.search(r"search[-_ ]budget:\s*(\d+|enumeration)", b, re.I)
    v = m.group(1).lower() if m else "default"
    budget = v if v.isdigit() else sb.get(v, sb.get("default", 40))
    tn = brief.split("-")[0].replace(".md", "")
    phase = f"research-{tn}"
    timeout = fl["timeout"] or (CFG["timeouts_s"].get("research_enumeration", 5400) if v == "enumeration" else timeout_for(phase))
    text = open(os.path.join(SKILL, "prompts", "researcher.md")).read().replace("{TASK}", f"{sub}/{brief}") \
        .replace("{OUT}", f"out/{brief}").replace("{SEARCH_BUDGET}", str(budget))
    os.makedirs(os.path.join(ws, "out"), exist_ok=True)
    compose(f"res-{letter.lower()}-{tn}", letter, phase, text, f"out/{brief}", timeout, fl["fresh"])


def cmd_nudge(argv):
    len(argv) == 2 or sys.exit("usage: task.py nudge AGENT PHASE")
    agent, phase = argv
    st = load(agent, phase)
    thread_of(agent) or sys.exit(f"{agent} has no recorded thread to nudge; send it again with --fresh instead")
    st.get("nudged") and sys.exit(f"{agent} {phase} was already nudged once; a second nudge only bills the tokens again")
    ws = ws_of(agent)
    rel = os.path.relpath(st["expect"], ws) if st.get("expect") else "the output file the task names"
    text = open(os.path.join(SKILL, "prompts", "resume-nudge.md")).read().replace("{EXPECT}", rel)
    grace = CFG.get("timeouts_s", {}).get("grace", 1200)
    compose(agent, st["adapter"], phase, text, st.get("expect"), min(grace, 600), note="resume-nudge")


def cmd_started(argv):
    len(argv) == 3 or sys.exit("usage: task.py started AGENT THREAD_ID TASK_ID")
    open(thread_file(argv[0]), "w").write(argv[1])
    open(os.path.join(STATE, f"taskid-{argv[0]}"), "w").write(argv[2])
    print(f"{argv[0]} recorded")


def cmd_settle(argv):
    len(argv) == 3 or sys.exit("usage: task.py settle AGENT PHASE completed|failed|cancelled|timeout")
    agent, phase, status = argv
    st = load(agent, phase)
    ok = fresh(st)
    e = st.get("expect")
    size = os.path.getsize(e) if e and os.path.exists(e) else 0
    at = None
    if status == "completed" and ok:
        outcome, note, nxt = "done", f"attempt {st['attempt']}", "nothing"
        if e:
            # The orchestrator may settle minutes after the agent stopped; the file's own time is when the work ended.
            at = max(dt.datetime.fromtimestamp(os.path.getmtime(e), dt.timezone.utc),
                     dt.datetime.strptime(st["sent_at"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc))
    elif status in ("timeout", "cancelled"):
        outcome = "timeout"
        note = f"attempt {st['attempt']} " + (f"timeout-partial: output kept ({size} B)" if ok and e else "no output")
        nxt = "never retry a timeout: queue the brief's split halves if it names any, else continue with what exists"
    else:
        outcome = "failed"
        why = "agent reported failure" if status == "failed" else "turn ended without the output file"
        note = f"attempt {st['attempt']} {why}"
        if not st.get("nudged") and thread_of(agent):
            nxt = f"task.py nudge {agent} {phase}, then send its task to the recorded thread"
        elif st["attempt"] < 2:
            nxt = "send it once more with --fresh (a new agent); that is the last attempt"
        else:
            nxt = "give up on this prompt: note the gap and continue with what exists"
    st["outcome"] = outcome
    save(st)
    tl(agent, st["adapter"], phase, outcome, note, at)
    print(json.dumps({"agent": agent, "phase": phase, "outcome": outcome, "output_bytes": size, "next": nxt}, indent=1))
    sys.exit({"done": 0, "failed": 1, "timeout": 2}[outcome])


def states():
    out = []
    for f in sorted(os.listdir(STATE)):
        if f.startswith("task-") and f.endswith(".json"):
            out.append(json.load(open(os.path.join(STATE, f))))
    return out


def cmd_watch(argv):
    while True:
        pend = [s for s in states() if s["outcome"] not in TERMINAL]
        if not pend:
            print("all settled")
            sys.exit(0)
        late = [s for s in pend if time.time() > s["deadline"]]
        if late:
            print(json.dumps({"overdue": [{"agent": s["agent"], "phase": s["phase"], "task_id": task_id(s["agent"])} for s in late],
                              "next": "task_cancel each one, then task.py settle AGENT PHASE timeout"}, indent=1))
            sys.exit(3)
        time.sleep(20)


def cmd_status(argv):
    print(f"{'agent':<16} {'phase':<16} {'attempt':<7} {'outcome':<8} {'left_s':>7}  expect")
    for s in states():
        left = "" if s["outcome"] in TERMINAL else str(int(s["deadline"] - time.time()))
        print(f"{s['agent']:<16} {s['phase']:<16} {s['attempt']:<7} {s['outcome'] or 'pending':<8} {left:>7}  {s.get('expect') or ''}")


CMDS = {"send": cmd_send, "research": cmd_research, "nudge": cmd_nudge, "started": cmd_started, "settle": cmd_settle,
        "watch": cmd_watch, "status": cmd_status}
if len(sys.argv) < 2 or sys.argv[1] not in CMDS:
    sys.exit(__doc__)
CMDS[sys.argv[1]](sys.argv[2:])
