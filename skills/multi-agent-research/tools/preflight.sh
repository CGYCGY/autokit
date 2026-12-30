#!/bin/bash
# preflight.sh : what can be checked from the shell before any research prompt goes out.
# Exit 1 on any FAIL. WARN lines do not block. Whether T3 Code can run each adapter's provider and model is
# the orchestrator's check (orchestrator_capabilities), because only it can call T3.
source "$(dirname "$0")/lib.sh"
fail=0; row() { printf '%-5s %-22s %s\n' "$1" "$2" "$3"; [ "$1" = FAIL ] && fail=1; return 0; }
[ -n "${RUN:-}" ] && row PASS run "$RUN -> $ROOT" || row WARN run "ROOT override ($ROOT); RUN unset (legacy or smoke)"
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$CONFIG" 2>/dev/null && row PASS config "$CONFIG" || row FAIL config "invalid JSON: $CONFIG"
case "$WORK" in "$ROOT"/?*) row PASS isolation "ROOT=$ROOT WORK=$WORK";; *) row FAIL isolation "WORK must be a subdir of ROOT (got WORK=$WORK)";; esac
sb=$(cfg search_budget.default); [ -n "$sb" ] && row PASS search-budget "default $sb / enumeration $(cfg search_budget.enumeration) per task" || row WARN search-budget "config.search_budget missing; prompt falls back to 40"
te=$(cfg timeouts_s.research_enumeration); [ -n "$te" ] && [ "$te" -ge 3600 ] && row PASS timeout-enum "research_enumeration ${te}s" || row WARN timeout-enum "timeouts_s.research_enumeration missing or < 3600 s; enumeration briefs will time out"
[ -f "$ORCH/mapping.json" ] && row PASS mapping "present (orchestrator-only)" || row WARN mapping "missing; seed.sh writes it"
[ -d "$ROOT/prompts/tasks" ] && [ "$(ls "$ROOT/prompts/tasks"/*.md 2>/dev/null | wc -l)" -gt 0 ] && row PASS tasks "$(ls "$ROOT/prompts/tasks"/*.md | wc -l | tr -d ' ') brief(s)" || row FAIL tasks "no briefs in $ROOT/prompts/tasks"
# README* is orchestrator-facing and may name tools; everything else under prompts/ reaches an agent
agent_prompts=$(ls "$ROOT/prompts"/*.md "$ROOT/prompts/tasks"/*.md "$ROOT/prompts/tasks-split"/*.md 2>/dev/null | grep -v -i readme)
if [ -n "$agent_prompts" ]; then
  python3 "$SKILL_DIR/tools/scrub.py" --check $agent_prompts >/dev/null 2>&1 && row PASS blind "no model/tool names in agent-facing prompts" || row FAIL blind "prompts name a model or tool: $(python3 "$SKILL_DIR/tools/scrub.py" --check $agent_prompts | head -3 | tr '\n' ' ')"
fi
adapters=$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); s=set(c["researchers"])|{r["adapter"] for r in c["roles"].values() if r["adapter"]!="per-letter"}; print(" ".join(sorted(s)))' "$CONFIG")
for a in $adapters; do
  p=$(cfg "adapters.$a.provider"); m=$(cfg "adapters.$a.model")
  case "$p" in claudeAgent|codex|antigravity) row PASS "provider:$a" "$p $m";; "") row FAIL "provider:$a" "adapter missing or has no provider";; *) row WARN "provider:$a" "$p: metrics.py has no usage reader for it, tokens and cost will be null";; esac
  python3 -c 'import json,sys; sys.exit(0 if sys.argv[2] in json.load(open(sys.argv[1]))["models"] else 1)' "$(pricing_path)" "$m" 2>/dev/null && row PASS "pricing:$a" "$m" || row WARN "pricing:$a" "$m not in pricing.json; its cost will be null"
done
t3=$(cfg t3_userdata); t3=${t3:-"~/.t3/userdata"}; t3=${t3/#\~/$HOME}
[ -d "$t3/logs/provider" ] && row PASS t3-logs "$t3/logs/provider" || row FAIL t3-logs "no $t3/logs/provider: metrics.py reads usage there (set t3_userdata in the config)"
free=$(df -Pk "$ROOT" | awk 'NR==2{print int($4/1024)}'); [ "$free" -gt 1024 ] && row PASS disk "${free} MB free" || row FAIL disk "${free} MB free under $ROOT"
[ $fail -eq 0 ] && echo "PREFLIGHT PASS" || { echo "PREFLIGHT FAIL"; exit 1; }
