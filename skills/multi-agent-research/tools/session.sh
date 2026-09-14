#!/bin/bash
# session.sh start NAME WHO   : split a pane in WORK/<ws>, start the adapter's agent, absorb the trust dialog
# session.sh stop NAME        : close the pane, log session end
# session.sh status NAME      : print herdr status (or "print" for print-mode adapters)
# WHO = letter (A-D, resolved through mapping.json) or role (merger, judge, ranker, verifier, builder)
source "$(dirname "$0")/lib.sh"; require_herdr
cmd=$1; name=$2; who=$3
[ -n "$cmd" ] && [ -n "$name" ] || { echo "usage: session.sh start NAME WHO | stop NAME | status NAME" >&2; exit 1; }
pane_of() { cat "$STATE/pane-$1" 2>/dev/null; }
case "$cmd" in
start)
  [ -n "$who" ] || { echo "start needs WHO" >&2; exit 1; }
  [ -f "$STATE/pane-$name" ] && { echo "$name already has pane $(pane_of "$name")"; exit 0; }
  adapter=$(adapter_for "$who"); kind=$(akind "$adapter"); model=$(amodel "$adapter"); ws=$(ws_of "$name")
  mkdir -p "$ws"
  from=${MAR_SPLIT_FROM:-$HERDR_PANE_ID}; dir=${MAR_SPLIT_DIR:-down}
  out=$(herdr pane split --pane "$from" --direction "$dir" --cwd "$ws" --no-focus 2>&1) || out=$(herdr pane split --pane "$from" --direction "$dir" --cwd "$ws" 2>&1)
  pane=$(echo "$out" | python3 -c 'import sys,json
try: print(json.load(sys.stdin)["result"]["pane"]["pane_id"])
except Exception: print("")')
  [ -n "$pane" ] || { echo "pane split failed: $out" >&2; exit 1; }
  echo "$pane" > "$STATE/pane-$name"; echo "$adapter" > "$STATE/adapter-$name"
  t0=$(date +%s); tl "$name" "$adapter" session start "pane $pane cwd $ws"
  if [ "$kind" = print ]; then echo "$pane"; exit 0; fi
  args=$(aargs "$adapter")
  python3 "$SKILL_DIR/tools/trust.py" "$kind" "$ws" >/dev/null 2>&1   # no folder-trust dialog on a fresh workspace
  out=$(eval herdr agent start "$name" --kind "$kind" --pane "$pane" --timeout 120000 -- $args 2>&1); rc=$?
  dlog "$name start rc=$rc :: $(echo "$out" | head -c 200)"
  # Fallback for dialogs trust.py cannot pre-answer (first-run onboarding, a new CLI version):
  # Enter accepts the default. Up to 12 tries, then give up.
  st=""
  for i in $(seq 1 12); do
    st=$(cur_status "$name")
    case "$st" in idle|done) break;; esac
    txt=$(herdr agent read "$name" --lines 40 2>/dev/null)
    if echo "$txt" | grep -qiE 'trust|proceed|continue|accept|allow|yes'; then
      # Claude Code's folder-trust dialog defaults to "No, exit": move the cursor off it first.
      if echo "$txt" | grep -qE '❯ *No'; then herdr agent send-keys "$name" down >/dev/null 2>&1; sleep 1; fi
      herdr agent send-keys "$name" enter >/dev/null 2>&1; dlog "$name startup dialog: answered (try $i)"
    fi
    sleep 5
  done
  if [ "$st" != idle ] && [ "$st" != done ]; then
    tl "$name" "$adapter" session failed "agent not ready after start: $st"; echo "$name not ready: $st" >&2; exit 1
  fi
  sleep 4  # TUIs report idle a moment before the input box accepts keystrokes
  # Pin this agent's session log so metrics never has to guess between concurrent sessions of one letter.
  # Claude Code creates the file on the first prompt, so the lookup is retried by run.sh after that.
  art=$(ROOT="$ROOT" MAR_CONFIG="$CONFIG" python3 "$SKILL_DIR/tools/metrics.py" --locate "$adapter" "$ws" "$t0" 2>/dev/null)
  [ -n "$art" ] && { tl "$name" "$adapter" session start "artifact=$art"; echo "$art" > "$STATE/artifact-$name"; }
  echo "$pane";;
stop)
  pane=$(pane_of "$name"); adapter=$(cat "$STATE/adapter-$name" 2>/dev/null || echo -)
  [ -n "$pane" ] && herdr pane close "$pane" >/dev/null 2>&1
  tl "$name" "$adapter" session end
  rm -f "$STATE/pane-$name" "$STATE/adapter-$name" "$STATE/blocked-$name" "$STATE/artifact-$name";;
status)
  adapter=$(cat "$STATE/adapter-$name" 2>/dev/null); kind=$(akind "$adapter" 2>/dev/null)
  [ "$kind" = print ] && echo print || cur_status "$name";;
*) echo "unknown command $cmd" >&2; exit 1;;
esac
