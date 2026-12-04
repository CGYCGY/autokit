#!/bin/bash
# smoke.sh [ADAPTER...] : prove every adapter still works before a run costs anything: start (workspace
# pre-trusted), prompt, output file, session log found, usage extractable, resume works, model unchanged, status
# reported as working during a 12 s task (warn only: run.sh falls back on pane activity when status lies).
# All adapters run in parallel inside the throwaway run runs/_smoke so a real timeline stays clean.
# One row per adapter; exit 1 if any column FAILs.
here=$(cd "$(dirname "$0")" && pwd -P); SKILL_DIR=$(cd "$here/.." && pwd -P)
export MAR_CONFIG="${MAR_CONFIG:-$SKILL_DIR/config.json}"
[ -f "$MAR_CONFIG" ] || { echo "config missing: $MAR_CONFIG" >&2; exit 2; }
export ROOT="$SKILL_DIR/runs/_smoke" WORK="$SKILL_DIR/runs/_smoke/workspaces"   # "_" prefix is reserved for tool-owned runs
rm -rf "$ROOT" "$WORK"; mkdir -p "$ROOT/.orchestrator" "$WORK"
source "$here/lib.sh"; require_herdr
adapters=${*:-$(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["adapters"]))' "$CONFIG")}
to=$(timeout_for smoke); export MAR_NO_RESUME=1
events() { grep "\"agent\": \"$1\"" "$ORCH/timeline.jsonl" 2>/dev/null; }
smoke_one() { # one adapter, all checks; row written to $LOGS/smoke-$a.row
  local a=$1 name="smoke-$1" ws="$WORK/smoke-$1" t0 S=FAIL P=- O=- L=- U=- R=- M=- ST=- note="" kind sdir rflag sess probe secs
  t0=$(date +%s); rm -f "$STATE/pane-$name" "$STATE/adapter-$name"
  if bash "$here/session.sh" start "$name" "$a" >/dev/null 2>"$LOGS/smoke-$a.err"; then S=ok; else note="start: $(tail -c 100 "$LOGS/smoke-$a.err" | tr '\n' ' ')"; fi
  if [ $S = ok ]; then
    if bash "$here/run.sh" "$name" smoke "$SKILL_DIR/prompts/smoke.md" "$to" "$ws/smoke.txt" >/dev/null 2>>"$LOGS/smoke-$a.err"; then P=ok; else P=FAIL; note="prompt: $(events "$name" | tail -1 | python3 -c 'import sys,json; print(json.load(sys.stdin).get("note",""))')"; fi
    grep -q "SMOKE OK" "$ws/smoke.txt" 2>/dev/null && O=ok || O=FAIL
    # resume: interactive agents keep the session; print-mode adapters reopen it by id through run.sh (pane path)
    kind=$(akind "$a")
    if [ "$kind" = print ]; then
      sdir=$(eval echo "$(cfg "adapters.$a.session_dir")"); rflag=$(cfg "adapters.$a.resume_flag")
      sess=$(find "$sdir" -name '*.jsonl' -newermt "$(find_since "$t0")" 2>/dev/null | while read -r f; do head -c 4000 "$f" | grep -q "$ws" && echo "$(fmtime "$f") $f"; done | sort -n | tail -1 | cut -d' ' -f2)
      if [ -n "$sess" ]; then MAR_RESUME_SESS="$sess" bash "$here/run.sh" "$name" smoke-resume "$SKILL_DIR/prompts/smoke-resume.md" "$to" >/dev/null 2>>"$LOGS/smoke-$a.err"; fi
    else
      bash "$here/run.sh" "$name" smoke-resume "$SKILL_DIR/prompts/smoke-resume.md" "$to" >/dev/null 2>>"$LOGS/smoke-$a.err"
    fi
    grep -q RESUMED "$ws/smoke.txt" 2>/dev/null && R=ok || R=FAIL
    # run.sh notes "model-drift=<model>" when the TUI status line no longer shows the configured model
    if events "$name" | grep -q model-drift; then M=FAIL; note="$note; $(events "$name" | grep -o 'model-drift=[^";]*' | tail -1)"; else M=ok; fi
    # status: the 12 s sleep in the prompt must be seen as working/blocked by Herdr; if run.sh had to fall back on
    # pane activity or resend after a stall, the adapter's status is unreliable (warn: run.sh copes, but slower)
    if [ "$kind" = print ]; then ST=n/a
    elif grep -q "$name .*\(no-status-activity\|prompt swallowed\|false settle\)" "$LOGS/driver.log" 2>/dev/null; then ST=warn; note="$note; status unreliable: $(grep -o "$name .*\(no-status-activity\|prompt swallowed\|false settle\)" "$LOGS/driver.log" | head -1 | sed "s/^$name [a-z-]* //" | head -c 60)"
    else ST=ok; fi
    probe=$(python3 "$here/metrics.py" --probe "$name" 2>>"$LOGS/smoke-$a.err"); L=$(echo "$probe" | grep -q 'sessions=0' && echo FAIL || echo ok)
    U=$(echo "$probe" | grep -qE 'tokens=[1-9]' && echo ok || echo FAIL)
    [ $L = FAIL ] && note="$note; no session file (check session_dir / log paths in reference/cli-adapters.md)"
  fi
  bash "$here/session.sh" stop "$name" >/dev/null 2>&1
  secs=$(( $(date +%s) - t0 ))
  printf '%-8s %-6s %-6s %-6s %-8s %-8s %-6s %-6s %-6s %-5s %s\n' "$a" "$S" "$P" "$O" "$L" "$U" "$R" "$M" "$ST" "$secs" "$note" > "$LOGS/smoke-$a.row"
}
for a in $adapters; do smoke_one "$a" & done; wait
printf '%-8s %-6s %-6s %-6s %-8s %-8s %-6s %-6s %-6s %-5s %s\n' adapter start prompt output session usage resume model status secs note
anyfail=0; for a in $adapters; do cat "$LOGS/smoke-$a.row"; grep -qw FAIL "$LOGS/smoke-$a.row" && anyfail=1; done
cp "$ORCH/timeline.jsonl" "$LOGS/smoke-timeline.jsonl" 2>/dev/null
rm -rf "$WORK"
[ $anyfail -eq 0 ] && echo "SMOKE PASS" || { echo "SMOKE FAIL (details: $LOGS/smoke-*.err, $LOGS/driver.log)"; exit 1; }
