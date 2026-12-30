#!/bin/bash
# run.sh NAME PHASE PROMPT_FILE [TIMEOUT_S] [EXPECT_PATH]
# Sends one prompt to a started session (session.sh start) and settles it. Logs prompt-sent and
# done|failed|timeout to the timeline (only through tl). Exit 0 done, 1 failed, 2 timeout.
# Policy baked in: stalled-status polling, blocked-dialog auto-approve for routine permissions,
# done-flicker debounce, one grace wait past timeout, one resume nudge before the caller relaunches.
source "$(dirname "$0")/lib.sh"; require_herdr
name=$1; phase=$2; pf=$3
[ -n "$name" ] && [ -n "$phase" ] && [ -s "$pf" ] || { echo "usage: run.sh NAME PHASE PROMPT_FILE [TIMEOUT_S] [EXPECT]" >&2; exit 1; }
adapter=$(cat "$STATE/adapter-$name" 2>/dev/null); [ -n "$adapter" ] || { echo "$name has no session; run session.sh start first" >&2; exit 1; }
kind=$(akind "$adapter"); model=$(amodel "$adapter"); ws=$(ws_of "$name"); pane=$(cat "$STATE/pane-$name")
to=${4:-$(cfg "timeouts_s.$phase")}; to=${to:-$(timeout_for "${phase%%-*}")}; expect=$5; grace=$(timeout_for grace)
attempt=$(( $(grep -c "\"agent\": \"$name\".*\"phase\": \"$phase\".*\"event\": \"prompt-sent\"" "$ORCH/timeline.jsonl" 2>/dev/null) + 1 ))
have_output() { [ -z "$expect" ] || [ -s "$expect" ]; }
# A file left by an earlier attempt (a timeout keeps its partial output) is not proof that this prompt was acted on.
out_sig() { [ -n "$expect" ] && [ -e "$expect" ] && echo "$(fsize "$expect")-$(fmtime "$expect")"; }
sig_start=$(out_sig)
fresh_output() { have_output && { [ -z "$expect" ] || [ "$(out_sig)" != "$sig_start" ]; }; }
nudge_file() { sed "s|{EXPECT}|${expect:-the output file the task names}|g" "$SKILL_DIR/prompts/resume-nudge.md"; }
pin_artifact() { # interactive kinds: the log file appears with the first prompt; pin it once
  [ "$kind" = print ] && return; [ -f "$STATE/artifact-$name" ] && return
  local since; since=$(grep "\"agent\": \"$name\".*\"phase\": \"session\".*\"event\": \"start\"" "$ORCH/timeline.jsonl" | head -1 | sed 's/.*"at": "\([^"]*\)".*/\1/')
  local art; art=$(ROOT="$ROOT" MAR_CONFIG="$CONFIG" python3 "$SKILL_DIR/tools/metrics.py" --locate "$adapter" "$ws" "$(iso_epoch "$since")" 2>/dev/null)
  [ -n "$art" ] && { tl "$name" "$adapter" session start "artifact=$art"; echo "$art" > "$STATE/artifact-$name"; }
}
# A TUI overlay takes the next Enter as a selection: Codex's usage-limit model picker appeared after a turn on
# 2026-09-14 and the following prompt's Enter switched the thread to gpt-5.6-luna. Esc overlays before every
# prompt; after every turn, compare the status-line model with the configured one and record any drift.
# "esc to cancel" is NOT an overlay: it is Antigravity's footer during every turn (2026-09-14 it earned a mid-turn Esc).
overlay_re='select (a )?model|model and effort|enter to (confirm|select)|esc to (go back|close|dismiss)|to (move|navigate)'
dismiss_overlay() { [ "$kind" = print ] && return 0; local i txt; for i in 1 2 3; do txt=$(herdr agent read "$name" --lines 25 2>/dev/null); echo "$txt" | grep -qiE "$overlay_re" || return 0; dlog "$name $phase overlay before prompt, sending esc: $(echo "$txt" | grep -iE "$overlay_re" | head -1 | head -c 100)"; herdr agent send-keys "$name" esc >/dev/null 2>&1; sleep 2; done; }
# Codex CLI 0.173 shows the display name ("GPT 6.2 Sol high · "), older builds the ID ("gpt-5.6-sol high · "): fold both to the ID form.
model_drift() { [ "$kind" = codex ] || return 0; local m; m=$(herdr agent read "$name" --lines 6 2>/dev/null | grep -oE '[A-Za-z0-9.-]+( [A-Za-z0-9.-]+)* (none|minimal|low|medium|high|xhigh) · ' | tail -1 | sed -E 's/ (none|minimal|low|medium|high|xhigh) · $//' | tr 'A-Z ' 'a-z-'); [ -n "$m" ] && [ "$m" != "$model" ] && echo "$m"; return 0; }
finish() { pin_artifact; local note=$2 d; d=$(model_drift); if [ -n "$d" ]; then note="$note; model-drift=$d"; printf -- '- %s %s %s: TUI model changed to %s (an overlay took a keystroke); stop and restart this session before reuse\n' "$(now)" "$name" "$phase" "$d" >> "$ORCH/notes.md"; fi; tl "$name" "$adapter" "$phase" "$1" "$note"; dlog "$name $phase -> $1 ($note)"; case "$1" in done) exit 0;; timeout) exit 2;; *) exit 1;; esac; }

if [ "$kind" = print ]; then
  # ---- print-mode adapter: one process per prompt, stdout to a side file (never to the output file:
  # the CLI reopens stdout on exit and would truncate it), prompt passed via file (no shell quoting).
  bin=$(abin "$adapter"); args=$(aargs "$adapter"); tag=$(echo "$phase" | tr -c 'A-Za-z0-9\n' '_')
  mkdir -p "$ws"; cp "$pf" "$ws/.prompt-$tag"; rm -f "$ws/.rc-$tag" "$ws/.stdout-$tag"
  runner="$STATE/run-$name-$tag.sh"
  # MAR_RESUME_SESS=<session file>: send this prompt into an existing session (smoke uses it to test resume
  # through the same pane path the pipeline uses; a direct-shell resume was seen to block for the whole timeout)
  rs=""; [ -n "${MAR_RESUME_SESS:-}" ] && rs="$(cfg "adapters.$adapter.resume_flag") $(printf %q "$MAR_RESUME_SESS")"
  printf 'cd %q && timeout %s %s %s %s "$(cat .prompt-%s)" > .stdout-%s 2> .err-%s; echo $? > .rc-%s\n' "$ws" "$to" "$bin" "$args" "$rs" "$tag" "$tag" "$tag" "$tag" > "$runner"
  t0=$(date +%s); tl "$name" "$adapter" "$phase" prompt-sent "attempt $attempt"
  herdr pane run "$pane" bash "$runner" >/dev/null 2>&1
  while [ ! -f "$ws/.rc-$tag" ] && [ $(( $(date +%s) - t0 )) -lt $((to + 90)) ]; do sleep 2; done
  rc=$(cat "$ws/.rc-$tag" 2>/dev/null)
  if [ -n "$expect" ] && [ ! -s "$expect" ] && [ -s "$ws/.stdout-$tag" ] && [ "$(fsize "$ws/.stdout-$tag")" -gt 2000 ]; then cp "$ws/.stdout-$tag" "$expect"; fi
  # the root session file of this attempt: pinned in the outcome note so metrics never guesses, reused for resume
  sdir=$(eval echo "$(cfg "adapters.$adapter.session_dir")"); rflag=$(cfg "adapters.$adapter.resume_flag")
  # Two concurrent sessions in one workspace (split briefs) pinned the same file on 2026-09-14: match the prompt text too.
  pkey=$(head -c 300 "$ws/.prompt-$tag" | tr -d '\n')
  sess=$(find "$sdir" -name '*.jsonl' -newermt "$(find_since "$t0")" 2>/dev/null | while read -r f; do head -c 4000 "$f" | grep -q "$ws" && head -c 60000 "$f" | grep -qF -- "$pkey" && echo "$(fmtime "$f") $f"; done | sort -n | tail -1 | cut -d' ' -f2)
  [ -n "$sess" ] || sess=$(find "$sdir" -name '*.jsonl' -newermt "$(find_since "$t0")" 2>/dev/null | while read -r f; do head -c 4000 "$f" | grep -q "$ws" && echo "$(fmtime "$f") $f"; done | sort -n | tail -1 | cut -d' ' -f2)
  pin=${sess:+ artifact=$sess}
  # rc=124 with a file present = the CLI was killed at the timeout mid-write (2026-09-14: three such files were logged done).
  # Keep the partial file but report timeout so the caller can apply its own policy (split the brief, not retry).
  if have_output && [ "$rc" = 124 ]; then finish timeout "attempt $attempt rc=124 timeout-partial: output kept ($(fsize "$expect") B)$pin"; fi
  if have_output && [ -n "$rc" ]; then finish done "attempt $attempt rc=$rc$pin"; fi
  ev=$([ -z "$rc" ] || [ "$rc" = 124 ] && echo timeout || echo failed)
  [ -n "$MAR_NO_RESUME" ] && finish "$ev" "attempt $attempt rc=${rc:-none}$pin"
  # ---- resume once: the session file holds the work already done; a nudge is cheaper than a rerun.
  [ -n "$sess" ] && [ -n "$rflag" ] || finish "$ev" "attempt $attempt rc=${rc:-none}; no session to resume"
  # Transcripts are full of prices and IDs containing 401/402; only stderr and the errorMessage of the last turn are the provider talking.
  err=$({ cat "$ws/.err-$tag"; grep '"role":"assistant"' "$sess" | tail -1 | grep -oE '"errorMessage":"([^"\\]|\\.)*"'; } 2>/dev/null | grep -owE '402|Insufficient Balance|NO_MORE_CREDITS|401|invalid api key' | head -1)
  [ -n "$err" ] && finish failed "attempt $attempt rc=${rc:-none}; provider error: $err (fix credentials/balance, then relaunch)"
  nudge_file > "$ws/.prompt-$tag-resume"; rm -f "$ws/.rc-$tag"
  printf 'cd %q && timeout %s %s %s %s %q "$(cat .prompt-%s-resume)" > .stdout-%s-resume 2> .err-%s-resume; echo $? > .rc-%s\n' "$ws" "$grace" "$bin" "$args" "$rflag" "$sess" "$tag" "$tag" "$tag" "$tag" > "$runner"
  t1=$(date +%s); tl "$name" "$adapter" "$phase" prompt-sent "attempt $attempt resume of $(basename "$sess")"
  herdr pane run "$pane" bash "$runner" >/dev/null 2>&1
  while [ ! -f "$ws/.rc-$tag" ] && [ $(( $(date +%s) - t1 )) -lt $((grace + 90)) ]; do sleep 2; done
  rc=$(cat "$ws/.rc-$tag" 2>/dev/null)
  have_output && finish done "attempt $attempt resumed rc=$rc$pin"
  finish "$ev" "attempt $attempt resume did not produce output (rc=${rc:-none})$pin"
fi

# ---- herdr-tracked interactive agent
approvals=0
# Status is not the only truth: on 2026-09-14 Antigravity reported idle for minutes while its pane was fetching pages
# (prompt resent, nudged, logged failed; the agent delivered anyway). A screen that keeps changing is a working agent.
pane_sig() { herdr agent read "$name" --lines 40 2>/dev/null | cksum; }
wait_quiet() { # $1=deadline -> done when the pane has not changed for 60 s and status is not working/blocked; timeout past deadline
  local deadline=$1 sig last quiet=0 st
  last=$(pane_sig)
  while [ $(date +%s) -lt "$deadline" ]; do
    sleep 15; sig=$(pane_sig); st=$(cur_status "$name")
    if [ "$sig" != "$last" ] || [ "$st" = working ] || [ "$st" = blocked ]; then quiet=0; last=$sig; else quiet=$((quiet+15)); fi
    [ "$quiet" -ge 60 ] && { echo done; return; }
  done
  echo timeout
}
settle() { # $1=rc $2=out $3=deadline -> echoes done|failed|timeout
  local rc=$1 out=$2 deadline=$3 st rem sig0 sig1 active
  while :; do
    if [ "$rc" -ne 0 ]; then
      if echo "$out" | grep -q agent_prompt_stalled; then
        # TUI slow to show activity after submission; poll up to 2 min before believing it, watching the screen as well.
        st=idle; active=0; sig0=$(pane_sig)
        for i in $(seq 1 12); do sleep 10; st=$(cur_status "$name"); { [ "$st" = working ] || [ "$st" = blocked ]; } && break; sig1=$(pane_sig); [ "$sig1" != "$sig0" ] && active=1; sig0=$sig1; done
        if [ "$st" = working ] || [ "$st" = blocked ]; then
          rem=$(( (deadline - $(date +%s)) * 1000 )); [ "$rem" -lt 60000 ] && { echo timeout; return; }
          out=$(herdr agent wait "$name" --timeout "$rem" 2>&1); rc=$?; continue
        fi
        if [ "$active" = 1 ]; then dlog "$name $phase status idle but pane active (no-status-activity); waiting on pane"; wait_quiet "$deadline"; return; fi
        # never worked: either it finished within 5 s or the TUI swallowed the keystrokes (seen on a fresh
        # Antigravity/Codex right after start). The caller resends once when there is no output.
        if fresh_output; then echo done; else echo stalled; fi; return
      fi
      if echo "$out" | grep -qE '"timeout"|timed out'; then echo timeout; else echo failed; fi; return
    fi
    st=$(echo "$out" | status_of)
    case "$st" in
      idle|done) echo done; return;;
      blocked)
        rem=$(( (deadline - $(date +%s)) * 1000 )); [ "$rem" -lt 60000 ] && { echo timeout; return; }
        local txt; txt=$(herdr agent read "$name" --lines 30 2>/dev/null)
        if [ "$approvals" -lt 5 ] && echo "$txt" | grep -qiE 'allow|approve|permission|trust|proceed|\(y/n\)|yes'; then
          approvals=$((approvals+1)); herdr agent send-keys "$name" enter >/dev/null 2>&1
          dlog "$name $phase blocked -> auto-approved #$approvals: $(echo "$txt" | grep -iE 'allow|approve|permission|trust|proceed|yes' | head -1 | head -c 120)"
        else
          touch "$STATE/blocked-$name"; dlog "$name $phase BLOCKED (not auto-approved)"
        fi
        sleep 20
        out=$(herdr agent wait "$name" --until idle --until done --timeout "$rem" 2>&1); rc=$?; rm -f "$STATE/blocked-$name";;
      *) echo failed; return;;
    esac
  done
}
confirm() { # $1=ev $2=deadline -> debounce a done that has no output yet (status flicker or idle-while-working)
  local ev=$1 deadline=$2 tries=0 st rem out2 rc2 sig
  sig=$(pane_sig)
  while [ "$ev" = done ] && ! have_output && [ $tries -lt 18 ]; do
    sleep 10; tries=$((tries+1)); st=$(cur_status "$name")
    if [ "$st" = working ] || [ "$st" = blocked ]; then
      dlog "$name $phase resumed working after a false settle"
      rem=$(( (deadline - $(date +%s)) * 1000 )); [ "$rem" -lt 60000 ] && { echo timeout; return; }
      out2=$(herdr agent wait "$name" --timeout "$rem" 2>&1); rc2=$?; ev=$(settle "$rc2" "$out2" "$deadline"); [ "$ev" = stalled ] && ev=done; tries=0
    elif [ "$(pane_sig)" != "$sig" ]; then
      [ $(date +%s) -ge "$deadline" ] && { echo timeout; return; }
      tries=0; sig=$(pane_sig)   # screen still changing: keep waiting, bounded by the deadline
    fi
  done
  if [ "$ev" = done ] && ! have_output; then echo failed; else echo "$ev"; fi
}
prompt=$(cat "$pf"); deadline=$(( $(date +%s) + to ))
tl "$name" "$adapter" "$phase" prompt-sent "attempt $attempt"
dismiss_overlay; out=$(herdr agent prompt "$name" "$prompt" --wait --timeout "$((to*1000))" 2>&1); rc=$?
dlog "$name $phase prompt rc=$rc :: $(echo "$out" | head -c 200)"
ev=$(settle "$rc" "$out" "$deadline")
if [ "$ev" = stalled ]; then
  dlog "$name $phase prompt swallowed (stalled, never working, no output); resending once"
  tl "$name" "$adapter" "$phase" prompt-sent "attempt $attempt resend after stall"
  dismiss_overlay; out=$(herdr agent prompt "$name" "$prompt" --wait --timeout "$(( (deadline - $(date +%s)) * 1000 ))" 2>&1); rc=$?
  ev=$(settle "$rc" "$out" "$deadline"); [ "$ev" = stalled ] && ev=failed
fi
ev=$(confirm "$ev" "$deadline")
pane_busy() { local a; a=$(pane_sig); sleep 12; [ "$(pane_sig)" != "$a" ]; }
if [ "$ev" = timeout ] && [ "$grace" -gt 0 ] && { [ "$(cur_status "$name")" = working ] || pane_busy; }; then
  dlog "$name $phase timeout but still working; grace ${grace}s"; deadline=$(( $(date +%s) + grace ))
  out=$(herdr agent wait "$name" --timeout "$((grace*1000))" 2>&1); rc=$?
  ev=$(settle "$rc" "$out" "$deadline"); [ "$ev" = stalled ] && ev=done
  [ "$ev" = done ] && ! have_output && ev=$(wait_quiet "$deadline")   # status returned early; trust the screen
  ev=$(confirm "$ev" "$deadline")
fi
[ "$ev" = done ] && finish done "attempt $attempt"
[ -n "$MAR_NO_RESUME" ] && finish "$ev" "attempt $attempt"
# ---- resume nudge: the session is alive and holds the work; ask it to finish instead of relaunching.
st=$(cur_status "$name"); case "$st" in idle|done) ;; *) finish "$ev" "attempt $attempt; status $st, no nudge";; esac
pane_busy && finish "$ev" "attempt $attempt; pane still active, no nudge (collect the file when it lands)"
nto=$(( grace < 600 ? grace : 600 )); deadline=$(( $(date +%s) + nto ))
tl "$name" "$adapter" "$phase" prompt-sent "attempt $attempt resume-nudge"
dismiss_overlay; out=$(herdr agent prompt "$name" "$(nudge_file)" --wait --timeout "$((nto*1000))" 2>&1); rc=$?
ev2=$(settle "$rc" "$out" "$deadline"); [ "$ev2" = stalled ] && ev2=failed; ev2=$(confirm "$ev2" "$deadline")
[ "$ev2" = done ] && finish done "attempt $attempt after resume-nudge"
finish "$ev" "attempt $attempt; resume-nudge -> $ev2"
