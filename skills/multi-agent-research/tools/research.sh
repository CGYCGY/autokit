#!/bin/bash
# research.sh TASK_FILE... : run the given task briefs (file names under $WORK/<L>/tasks/) on every
# letter in parallel, up to roles.researcher.sessions sessions per letter, queue-fed. A task that
# fails is requeued up to 3 attempts; a timeout is not retried (run.sh already nudged it) but, if the brief carries a
# "Split on timeout: a.md b.md" line, those split briefs are queued once for that letter instead.
# Blocks until every letter's queue is drained. Prints a per-letter outcome table.
source "$(dirname "$0")/lib.sh"; require_herdr
[ $# -ge 1 ] || { echo "usage: research.sh TASK_FILE..." >&2; exit 1; }
tasks=$(for t in "$@"; do basename "$t"; done)
letters=$(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["letters"]))' "$CONFIG")
N=$(cfg roles.researcher.sessions); ntask=$(echo "$tasks" | wc -l); [ "$N" -gt "$ntask" ] && N=$ntask
worker() { # L n
  local L=$1 n=$2 l; l=$(echo "$L" | tr A-Z a-z); local name="res-$l-$n" Q="$STATE/queue-$L" task tn pf expect rc tries nostart=0
  while :; do
    until mkdir "$Q.lock" 2>/dev/null; do sleep 1; done
    task=$(ls "$Q" 2>/dev/null | sort | head -1); [ -n "$task" ] && rm -f "$Q/$task"; rmdir "$Q.lock"
    [ -z "$task" ] && break
    tn=${task%%-*}; tn=${tn%.md}
    if [ ! -f "$STATE/pane-$name" ]; then
      bash "$SKILL_DIR/tools/session.sh" start "$name" "$L" >/dev/null || { nostart=$((nostart+1)); dlog "$name could not start (try $nostart); requeue $task"; touch "$Q/$task"; [ $nostart -ge 3 ] && break; sleep 30; continue; }
    fi
    pf="$STATE/prompt-$name-$tn.md"; budget=$(search_budget_for "$WORK/$L/tasks/$task")
    sed -e "s|{TASK}|$task|g" -e "s|{SEARCH_BUDGET}|$budget|g" "$SKILL_DIR/prompts/researcher.md" > "$pf"
    expect="$WORK/$L/out/$task"
    # Enumeration briefs (long product/brand censuses) get their own, longer timeout: 2026-09-14 the 1800 s default
    # cut two of four researchers mid-file on a 6-group census.
    to=""; [ "$budget" = "$(cfg search_budget.enumeration)" ] && to=$(cfg timeouts_s.research_enumeration)
    bash "$SKILL_DIR/tools/run.sh" "$name" "research-$tn" "$pf" "$to" "$expect"; rc=$?
    if [ $rc -eq 1 ]; then
      # count real attempts only: run.sh's "resend after stall" and "resume-nudge" lines share the attempt number
      tries=$(grep -c "\"agent\": \"res-$l-.*\"phase\": \"research-$tn\".*\"note\": \"attempt [0-9]*\"" "$ORCH/timeline.jsonl")
      if [ "$tries" -lt 3 ] && ! grep "\"agent\": \"$name\"" "$ORCH/timeline.jsonl" | tail -1 | grep -q "provider error"; then dlog "$name requeue $task (attempts so far $tries)"; touch "$Q/$task"; fi
    elif [ $rc -eq 2 ]; then
      # Timeout policy: never retry, never cut candidates; if the brief names split briefs ("Split on timeout: a.md b.md"),
      # queue those once for this letter (they arrive via seed.sh in tasks-split/). The partial file stays in out/.
      splits=$(grep -m1 -oiE "^split on timeout:.*" "$WORK/$L/tasks/$task" | cut -d: -f2-)
      if [ -n "$splits" ] && [ ! -f "$STATE/split-$L-$tn" ]; then
        touch "$STATE/split-$L-$tn"
        for sp in $splits; do
          if [ -f "$WORK/$L/tasks-split/$sp" ]; then cp "$WORK/$L/tasks-split/$sp" "$WORK/$L/tasks/$sp"; touch "$Q/$sp"; dlog "$name timeout on $task -> queued split brief $sp"
          else dlog "$name timeout on $task -> split brief $sp missing in tasks-split/"; fi
        done
      fi
    fi
  done
  touch "$STATE/worker-done-$name"
}
# macOS has no setsid(1); os.setsid + exec detaches the same way on both systems and keeps $! valid as the worker's pid.
detach='import os,sys; os.setsid(); os.execvp(sys.argv[1], sys.argv[1:])'
for L in $letters; do
  Q="$STATE/queue-$L"; rm -rf "$Q" "$Q.lock"; mkdir -p "$Q"; for t in $tasks; do touch "$Q/$t"; done
  l=$(echo "$L" | tr A-Z a-z)
  for n in $(seq 1 "$N"); do rm -f "$STATE/worker-done-res-$l-$n"; python3 -c "$detach" nohup bash -c "$(declare -f worker dlog tl cfg search_budget_for akind amodel adapter_for ws_of cur_status status_of now); SKILL_DIR='$SKILL_DIR' STATE='$STATE' LOGS='$LOGS' ORCH='$ORCH' WORK='$WORK' ROOT='$ROOT' CONFIG='$CONFIG' MAR_CONFIG='$CONFIG' HERDR_ENV=1 HERDR_PANE_ID='$HERDR_PANE_ID'; worker $L $n" > "$LOGS/w-res-$l-$n.log" 2>&1 & echo $! > "$STATE/worker-pid-res-$l-$n"; done
done
echo "launched: letters [$letters], $N session(s) each, tasks: $(echo $tasks)"
while :; do
  left=0; for L in $letters; do l=$(echo "$L" | tr A-Z a-z); for n in $(seq 1 "$N"); do [ -f "$STATE/worker-done-res-$l-$n" ] || { kill -0 "$(cat "$STATE/worker-pid-res-$l-$n")" 2>/dev/null && left=$((left+1)); }; done; done
  [ $left -eq 0 ] && break; sleep 30
done
splits=$(for t in $tasks; do for L in $letters; do grep -m1 -oiE "^split on timeout:.*" "$WORK/$L/tasks/$t" 2>/dev/null | cut -d: -f2-; done; done | tr ' ' '\n' | sort -u | tr '\n' ' ')
python3 - "$ORCH/timeline.jsonl" $tasks $splits <<'PY'
import json,sys,collections,re,datetime as dt
tl=[json.loads(l) for l in open(sys.argv[1]) if l.strip()]; want={t.split('-')[0].replace('.md','') for t in sys.argv[2:]}
last={}; att=collections.Counter(); start={}
for e in tl:
    a,p,ev=e["agent"],e["phase"],e["event"]
    if not a.startswith("res-") or not p.startswith("research-") or p[9:] not in want: continue
    L=a[4].upper(); k=(L,p[9:])
    if ev=="prompt-sent":
        start.setdefault(k,e["at"])
        if re.fullmatch(r"attempt \d+", e.get("note","")): att[k]+=1   # resend / resume / nudge lines are not attempts
    elif ev in ("done","failed","timeout"): last[k]=(ev,e["at"])
print(f"{'letter':6} {'task':6} {'outcome':8} {'attempts':8} {'min':>6}")
for k in sorted(last):
    ev,at=last[k]; t0=dt.datetime.fromisoformat(start[k].replace('Z','+00:00')); t1=dt.datetime.fromisoformat(at.replace('Z','+00:00'))
    print(f"{k[0]:6} {k[1]:6} {ev:8} {att[k]:8} {(t1-t0).total_seconds()/60:6.1f}")
PY
bad=0
for L in $letters; do
  l=$(echo "$L" | tr A-Z a-z)
  for n in $(seq 1 "$N"); do [ -f "$STATE/worker-done-res-$l-$n" ] || { echo "worker res-$l-$n died: $(tail -1 "$LOGS/w-res-$l-$n.log")" >&2; bad=1; }; done
  for t in $(ls "$STATE/queue-$L"); do echo "letter $L: $t left in the queue (see $LOGS/driver.log)" >&2; bad=1; done
done
exit $bad
