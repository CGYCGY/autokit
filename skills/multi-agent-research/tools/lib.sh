#!/bin/bash
# Shared by every tool. Source it; never run it.
# CONFIG resolution: $MAR_CONFIG > $ROOT/.orchestrator/config.json > skill config.json
# A run lives in $SKILL_DIR/runs/<RUN>/ (= ROOT); agent workspaces are runs/<RUN>/workspaces/ (= WORK), so many runs coexist
# and one rm -rf removes a whole run.
# ROOT env overrides RUN only for smoke.sh (runs/_smoke) and the legacy pre-runs/ project-root run.
set -o pipefail
# Physical paths only (pwd -P / abspath): CLIs log os.getcwd(), which resolves symlinks such as /mnt/__data -> /mnt/wsl/__data,
# and session lookup is a string match on that cwd.
# GNU and BSD userlands disagree on realpath -m, stat -c, date -d, find -newermt @epoch and md5sum (macOS smoke 2026-12-04);
# these wrappers are the only forms the tools may use.
abspath() { python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1"; }
fsize() { wc -c < "$1" | tr -d ' '; }
fmtime() { stat -c%Y "$1" 2>/dev/null || stat -f%m "$1"; }
iso_epoch() { python3 -c 'import sys,time,datetime as d
s=sys.argv[1]; print(int(d.datetime.fromisoformat(s.replace("Z","+00:00")).timestamp()) if s else int(time.time()))' "${1:-}"; }
# local "YYYY-MM-DD HH:MM:SS" is the one -newermt spelling both finds parse
find_since() { python3 -c 'import sys,time; print(time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(int(sys.argv[1]))))' "$1"; }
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
cfg() { python3 -c 'import json,sys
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
tl() { python3 - "$ORCH/timeline.jsonl" "$@" <<'PY'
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
  if cfg "adapters.$who.kind" >/dev/null 2>&1 && [ -n "$(cfg "adapters.$who.kind")" ]; then echo "$who"
  elif [ ${#who} -eq 1 ]; then python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$ORCH/mapping.json" "$who"
  else cfg "roles.$who.adapter"; fi
}
akind() { cfg "adapters.$1.kind"; }
amodel() { cfg "adapters.$1.model"; }
aargs() { python3 -c 'import json,sys,shlex; print(" ".join(shlex.quote(a) for a in json.load(open(sys.argv[1]))["adapters"][sys.argv[2]].get("args",[])))' "$CONFIG" "$1"; }
abin() { cfg "adapters.$1.bin"; }
pricing_path() { local p; p=$(cfg pricing); p=${p//\$\{CLAUDE_SKILL_DIR\}/$SKILL_DIR}; echo "${p:-$SKILL_DIR/reference/pricing.json}"; }
# search_budget_for BRIEF -> soft per-task web-search cap: brief line "search budget: N|enumeration" else config default.
# 2026-09-12: uncapped prime-agent fired ~2,750 Exa queries (60% from sub-agents, 16% of result cells truncated unread).
search_budget_for() { python3 - "$1" "$CONFIG" <<'PY'
import re,sys,json
b=open(sys.argv[1],errors="ignore").read(); c=json.load(open(sys.argv[2])).get("search_budget",{})
m=re.search(r"search[-_ ]budget:\s*(\d+|enumeration)",b,re.I); v=m.group(1).lower() if m else "default"
print(v if v.isdigit() else c.get(v,c.get("default",40)))
PY
}
timeout_for() { local t; t=$(cfg "timeouts_s.$1"); [ -n "$t" ] && echo "$t" || cfg "timeouts_s.research"; }
status_of() { python3 -c 'import sys,json
try: print(json.load(sys.stdin)["result"]["agent"]["agent_status"])
except Exception: print("err")'; }
cur_status() { herdr agent get "$1" 2>/dev/null | status_of; }
# workspace dir for an agent name: res-<l>-<n> -> $WORK/<L>; anything else -> $WORK/<name>
ws_of() { local n=$1; case "$n" in res-?-*) echo "$WORK/$(echo "${n:4:1}" | tr a-z A-Z)";; *) echo "$WORK/$n";; esac; }
require_herdr() { [ "${HERDR_ENV:-}" = 1 ] || { echo "not inside Herdr (HERDR_ENV != 1)" >&2; exit 3; }; }
