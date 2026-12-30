#!/bin/bash
# smoke.sh init            : reset the throwaway run runs/_smoke, so a real timeline stays clean
# smoke.sh check [ADAPTER...] : one row per adapter after the orchestrator ran the two smoke prompts on agent
#                               smoke-<adapter> (phases smoke, smoke-resume). Exit 1 if any column FAILs.
# Columns: output (first prompt wrote the file), resume (the follow-up reached the same thread and appended),
# usage (metrics.py found the agent's tokens in T3's logs).
here=$(cd "$(dirname "$0")" && pwd -P); SKILL_DIR=$(cd "$here/.." && pwd -P)
export MAR_CONFIG="${MAR_CONFIG:-$SKILL_DIR/config.json}"
[ -f "$MAR_CONFIG" ] || { echo "config missing: $MAR_CONFIG" >&2; exit 2; }
export ROOT="$SKILL_DIR/runs/_smoke" WORK="$SKILL_DIR/runs/_smoke/workspaces"   # "_" prefix is reserved for tool-owned runs
case "$1" in
  init) rm -rf "$ROOT"; mkdir -p "$ROOT/.orchestrator/state" "$WORK"; echo "smoke run reset: ROOT=$ROOT";;
  check)
    shift; source "$here/lib.sh"
    adapters=${*:-$(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["adapters"]))' "$CONFIG")}
    printf '%-10s %-7s %-7s %-7s %s\n' adapter output resume usage note; anyfail=0
    for a in $adapters; do
      f="$WORK/smoke-$a/smoke.txt"; O=FAIL; R=FAIL; U=FAIL
      grep -q "SMOKE OK" "$f" 2>/dev/null && O=ok; grep -q RESUMED "$f" 2>/dev/null && R=ok
      probe=$(python3 "$here/metrics.py" --probe "smoke-$a" 2>&1); echo "$probe" | grep -qE 'tokens=[1-9]' && U=ok
      printf '%-10s %-7s %-7s %-7s %s\n' "$a" "$O" "$R" "$U" "$probe"
      [ "$O$R$U" = okokok ] || anyfail=1
    done
    [ $anyfail -eq 0 ] && echo "SMOKE PASS" || { echo "SMOKE FAIL"; exit 1; };;
  *) echo "usage: smoke.sh init | check [ADAPTER...]" >&2; exit 1;;
esac
