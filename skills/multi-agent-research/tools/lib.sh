#!/bin/bash
# Shared by every tool. Source it; never run it.
# CONFIG resolution: $MAR_CONFIG > $ROOT/.orchestrator/config.json > skill config.json
# A run lives in $SKILL_DIR/runs/<RUN>/ (= ROOT); agent workspaces are runs/<RUN>/workspaces/ (= WORK), so many runs coexist
# and one rm -rf removes a whole run.
# ROOT env overrides RUN only for smoke.sh (runs/_smoke) and the legacy pre-runs/ project-root run.
set -o pipefail
# --no-project: a pyproject.toml above the caller's directory would otherwise be synced on every call.
py() { uv run --no-project -q python "$@"; }
command -v uv >/dev/null || { echo "uv not found; every tool here runs Python through it" >&2; exit 1; }
# Physical paths only (pwd -P / abspath), so the workspace path an agent is given is the one its tools report back.
# GNU and BSD userlands disagree on realpath -m, stat -c, date -d, find -newermt @epoch and md5sum (macOS smoke 2026-12-04);
# these wrappers are the only forms the tools may use.
abspath() { py -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1"; }
fsize() { wc -c < "$1" | tr -d ' '; }
fmtime() { stat -c%Y "$1" 2>/dev/null || stat -f%m "$1"; }
iso_epoch() { py -c 'import sys,time,datetime as d
s=sys.argv[1]; print(int(d.datetime.fromisoformat(s.replace("Z","+00:00")).timestamp()) if s else int(time.time()))' "${1:-}"; }
# local "YYYY-MM-DD HH:MM:SS" is the one -newermt spelling both finds parse
find_since() { py -c 'import sys,time; print(time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(int(sys.argv[1]))))' "$1"; }
SKILL_DIR="$(cd "${SKILL_DIR:-$(dirname "${BASH_SOURCE[0]}")/..}" && pwd -P)"
RUNS="$SKILL_DIR/runs"
if [ -z "${ROOT:-}" ]; then
  [ -n "${RUN:-}" ] || { echo "RUN not set: export RUN=<title>; a run lives in $RUNS/<title>/" >&2; exit 2; }
  case "$RUN" in ""|*[!A-Za-z0-9._-]*|[-_.]*) echo "bad RUN title '$RUN': [A-Za-z0-9._-] only, not starting with - _ ." >&2; exit 2;; esac
  ROOT="$RUNS/$RUN"
fi
export RUN ROOT="$(abspath "$ROOT")"
CONFIG="${MAR_CONFIG:-}"
[ -z "$CONFIG" ] && [ -n "${ROOT:-}" ] && [ -f "$ROOT/.orchestrator/config.json" ] && CONFIG="$ROOT/.orchestrator/config.json"
[ -z "$CONFIG" ] && CONFIG="$SKILL_DIR/config.json"
[ -f "$CONFIG" ] || { echo "config missing: $CONFIG (copy config.json.example and fill it)" >&2; exit 2; }
cfg() { py -c 'import json,sys
d=json.load(open(sys.argv[1]))
for k in sys.argv[2].split("."):
    d=d[int(k)] if isinstance(d,list) else d[k]
print(json.dumps(d) if isinstance(d,(dict,list)) else d)' "$CONFIG" "$1" 2>/dev/null; }
export WORK="$(abspath "${WORK:-$ROOT/workspaces}")"
export ORCH="$ROOT/.orchestrator"; export LOGS="$ORCH/logs"; export STATE="$ORCH/state"
mkdir -p "$ORCH" "$LOGS" "$STATE"
now() { date -u +%FT%TZ; }
dlog() { echo "$(now) $*" >> "$LOGS/driver.log"; }
# The only writer of timeline.jsonl. Fixed keys so metrics.py never meets a stray schema.
tl() { py - "$ORCH/timeline.jsonl" "$@" <<'PY'
import json,sys,datetime
f,agent,model,phase,event=sys.argv[1:6]; note=sys.argv[6] if len(sys.argv)>6 else None
d={"agent":agent,"model":model,"phase":phase,"event":event,"at":datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")}
if note: d["note"]=note
open(f,"a").write(json.dumps(d,ensure_ascii=False)+"\n")
PY
}
# adapter_for <letter|role> -> adapter name; letters come from mapping.json (orchestrator-only file)
adapter_for() {
  local who=$1
  if [ -n "$(cfg "adapters.$who.provider")" ]; then echo "$who"
  elif [ ${#who} -eq 1 ]; then py -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$ORCH/mapping.json" "$who"
  else cfg "roles.$who.adapter"; fi
}
pricing_path() { local p; p=$(cfg pricing); p=${p//\$\{CLAUDE_SKILL_DIR\}/$SKILL_DIR}; echo "${p:-$SKILL_DIR/reference/pricing.json}"; }
timeout_for() { local t; t=$(cfg "timeouts_s.$1"); [ -n "$t" ] && echo "$t" || cfg "timeouts_s.research"; }
# workspace dir for an agent name: res-<l>-<task> -> $WORK/<L>; anything else -> $WORK/<name>
ws_of() { local n=$1; case "$n" in res-?-*) echo "$WORK/$(echo "${n:4:1}" | tr a-z A-Z)";; *) echo "$WORK/$n";; esac; }
