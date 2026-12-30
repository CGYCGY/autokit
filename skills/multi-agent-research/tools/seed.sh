#!/bin/bash
# seed.sh [PRIOR_DIR] : blind mapping + researcher workspaces for run $RUN (ROOT=runs/<title>).
# Refuses a title that already started (mapping or timeline present) unless RESUME=1, so a second run
# can never overwrite a first. Writes $ORCH/mapping.json (letters shuffled over config.researchers)
# if missing, creates $WORK/<L>/{tasks,out,prior}, copies $ROOT/prompts/tasks/*.md and PRIOR_DIR/*.md in.
source "$(dirname "$0")/lib.sh"
prior=$1
if [ "${RESUME:-0}" != 1 ] && { [ -f "$ORCH/mapping.json" ] || [ -s "$ORCH/timeline.jsonl" ]; }; then
  echo "run '$RUN' already started at $ROOT; pick a new title or RESUME=1 to continue it" >&2; exit 1
fi
[ -d "$ROOT/prompts/tasks" ] && ls "$ROOT/prompts/tasks"/*.md >/dev/null 2>&1 || { echo "no task briefs in $ROOT/prompts/tasks (write them from templates/task-brief.md first)" >&2; exit 1; }
if [ -n "$prior" ]; then
  [ -d "$prior" ] || { echo "PRIOR_DIR not a directory: $prior" >&2; exit 1; }
  # copied, never linked: the run must stay self-contained after the source moves or is deleted
  mkdir -p "$ROOT/prior"; cp -L "$prior"/*.md "$ROOT/prior/" 2>/dev/null || { echo "no *.md in $prior" >&2; exit 1; }
fi
if [ ! -f "$ORCH/mapping.json" ]; then
  python3 - "$CONFIG" "$ORCH/mapping.json" <<'PY' || { echo "mapping not written; run not seeded" >&2; exit 1; }
import json,random,sys
c=json.load(open(sys.argv[1])); L=c["letters"]; R=c["researchers"]
assert len(L)==len(R), "letters and researchers must have the same length"
random.shuffle(R); json.dump(dict(zip(L,R)),open(sys.argv[2],"w"))
PY
  echo "mapping written (orchestrator-only): $ORCH/mapping.json"
fi
cp "$CONFIG" "$ORCH/config.json" 2>/dev/null
for L in $(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["letters"]))' "$CONFIG"); do
  mkdir -p "$WORK/$L/tasks" "$WORK/$L/out"
  cp "$ROOT/prompts/tasks/"*.md "$WORK/$L/tasks/"
  # reserve briefs the orchestrator runs when a brief times out ("Split on timeout:" line); not prompted otherwise
  if ls "$ROOT/prompts/tasks-split"/*.md >/dev/null 2>&1; then mkdir -p "$WORK/$L/tasks-split"; cp "$ROOT/prompts/tasks-split/"*.md "$WORK/$L/tasks-split/"; fi
  if [ -d "$ROOT/prior" ]; then mkdir -p "$WORK/$L/prior"; cp -L "$ROOT/prior"/*.md "$WORK/$L/prior/"; fi
done
mkdir -p "$ROOT/research"
(shopt -s nullglob; python3 "$SKILL_DIR/tools/scrub.py" --check "$ROOT/prompts/tasks/"*.md "$ROOT/prompts/tasks-split/"*.md "$ROOT/prompts/"*.md | tail -1)
[ -s "$ORCH/timeline.jsonl" ] || tl run - all start "seeded"
echo "run '$RUN': $ROOT ; workspaces under $WORK"
