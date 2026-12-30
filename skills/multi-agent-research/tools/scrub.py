#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""scrub.py SRC DST LABEL  |  scrub.py --check PATH...
Copy SRC to DST dropping lines that name a model or tool (matched outside URLs);
removals are appended to $ORCH/notes.md. --check greps and exits 1 on any hit."""
import re, sys, os, json, datetime
skill = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import sys as _sys
if not os.environ.get("ROOT"):
    _run = os.environ.get("RUN") or _sys.exit("ROOT or RUN not set (export RUN=<title>)")
    os.environ["ROOT"] = os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(__file__))), "runs", _run)
cfgp = os.environ.get("MAR_CONFIG") or os.path.join(os.environ["ROOT"], ".orchestrator", "config.json")
if not os.path.isfile(cfgp): cfgp = os.path.join(skill, "config.json")
cfg = json.load(open(cfgp))
pat = re.compile(cfg.get("identity_terms", r"claude|anthropic|codex|openai|gpt|antigravity|gemini|google|deepseek|prime-agent"), re.I)
url = re.compile(r"https?://\S+|[a-z0-9.-]+\.(com|cn|net|org|io|ai|dev)\b[^\s)]*", re.I)
def hits(path):
    out = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for i, line in enumerate(f, 1):
            if pat.search(url.sub("", line)): out.append((i, line.rstrip("\n")))
    return out
if sys.argv[1] == "--check":
    bad = 0
    for p in sys.argv[2:]:
        for i, l in hits(p): print(f"{p}:{i}: {l[:160]}"); bad += 1
    print(f"{bad} identity hit(s)"); sys.exit(1 if bad else 0)
src, dst, label = sys.argv[1:4]
removed = {i for i, _ in hits(src)}
with open(src, encoding="utf-8", errors="replace") as f, open(dst, "w", encoding="utf-8") as o:
    kept = 0; dropped = []
    for i, line in enumerate(f, 1):
        if i in removed: dropped.append((i, line.rstrip("\n")))
        else: o.write(line); kept += 1
if dropped:
    orch = os.path.join(os.environ["ROOT"], ".orchestrator")
    with open(os.path.join(orch, "notes.md"), "a", encoding="utf-8") as n:
        n.write(f"\n## scrub {label} ({datetime.datetime.now(datetime.timezone.utc).isoformat()}) — {len(dropped)} line(s) removed from {os.path.basename(src)}\n")
        for i, l in dropped: n.write(f"- L{i}: {l[:200]}\n")
print(f"{label}: {len(dropped)} removed, {kept} kept")
