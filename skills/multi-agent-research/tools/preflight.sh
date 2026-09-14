#!/bin/bash
# preflight.sh : everything that killed time last run, checked before any research prompt goes out.
# Exit 1 on any FAIL. WARN lines do not block.
source "$(dirname "$0")/lib.sh"
fail=0; row() { printf '%-5s %-22s %s\n' "$1" "$2" "$3"; [ "$1" = FAIL ] && fail=1; return 0; }
[ "${HERDR_ENV:-}" = 1 ] && row PASS herdr "HERDR_ENV=1" || row FAIL herdr "not inside Herdr"
herdr agent list >/dev/null 2>&1 && row PASS herdr-cli "agent list ok" || row FAIL herdr-cli "herdr agent list failed"
[ -n "${RUN:-}" ] && row PASS run "$RUN -> $ROOT" || row WARN run "ROOT override ($ROOT); RUN unset (legacy or smoke)"
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$CONFIG" 2>/dev/null && row PASS config "$CONFIG" || row FAIL config "invalid JSON: $CONFIG"
case "$WORK" in "$ROOT"/?*) row PASS isolation "ROOT=$ROOT WORK=$WORK";; *) row FAIL isolation "WORK must be a subdir of ROOT (got WORK=$WORK)";; esac
sb=$(cfg search_budget.default); [ -n "$sb" ] && row PASS search-budget "default $sb / enumeration $(cfg search_budget.enumeration) per task" || row WARN search-budget "config.search_budget missing; prompt falls back to 40"
te=$(cfg timeouts_s.research_enumeration); [ -n "$te" ] && [ "$te" -ge 3600 ] && row PASS timeout-enum "research_enumeration ${te}s" || row WARN timeout-enum "timeouts_s.research_enumeration missing or < 3600 s; enumeration briefs use research timeout $(cfg timeouts_s.research)s (cut two researchers mid-file on 2026-09-14)"
[ -f "$ORCH/mapping.json" ] && row PASS mapping "present (orchestrator-only)" || row WARN mapping "missing; seed.sh writes it"
[ -d "$ROOT/prompts/tasks" ] && [ "$(ls "$ROOT/prompts/tasks"/*.md 2>/dev/null | wc -l)" -gt 0 ] && row PASS tasks "$(ls "$ROOT/prompts/tasks"/*.md | wc -l) brief(s)" || row FAIL tasks "no briefs in $ROOT/prompts/tasks"
# README* is orchestrator-facing and may name tools; everything else under prompts/ reaches an agent
agent_prompts=$(ls "$ROOT/prompts"/*.md "$ROOT/prompts/tasks"/*.md "$ROOT/prompts/tasks-split"/*.md 2>/dev/null | grep -v -i readme)
if [ -n "$agent_prompts" ]; then
  python3 "$SKILL_DIR/tools/scrub.py" --check $agent_prompts >/dev/null 2>&1 && row PASS blind "no model/tool names in agent-facing prompts" || row FAIL blind "prompts name a model or tool: $(python3 "$SKILL_DIR/tools/scrub.py" --check $agent_prompts 2>/dev/null | head -1)"
fi
adapters=$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); s=set(c["researchers"])|{r["adapter"] for r in c["roles"].values() if r["adapter"]!="per-letter"}; print(" ".join(sorted(s)))' "$CONFIG")
for a in $adapters; do
  kind=$(akind "$a"); bin=$([ "$kind" = print ] && abin "$a" || echo "$kind")
  [ "$kind" = agy ] && bin=agy
  command -v "$bin" >/dev/null 2>&1 && row PASS "bin:$a" "$(command -v "$bin")" || row FAIL "bin:$a" "$bin not on PATH"
  if [ "$kind" = print ] && [ "$(cfg "adapters.$a.billing")" = api ]; then
    # Balance probe: a one-line prompt with sessions off. 402/401 here would have cost a whole phase.
    args=$(aargs "$a"); out=$(cd /tmp && eval timeout 90 "$bin" $args --no-session '"Reply with the single word OK and nothing else."' 2>&1); rc=$?
    if echo "$out" | grep -qiE '402|insufficient balance|no_more_credits|401|invalid api key|unauthorized'; then row FAIL "balance:$a" "$(echo "$out" | grep -oiE '402[^\"]{0,40}|insufficient balance|no_more_credits|401[^\"]{0,30}|invalid api key' | head -1)"
    elif [ $rc -eq 0 ] && echo "$out" | grep -q OK; then row PASS "balance:$a" "probe answered"
    else row WARN "balance:$a" "probe rc=$rc: $(echo "$out" | tail -c 120 | tr '\n' ' ')"; fi
  fi
  m=$(amodel "$a"); python3 -c 'import json,sys; sys.exit(0 if sys.argv[2] in json.load(open(sys.argv[1]))["models"] else 1)' "$(pricing_path)" "$m" 2>/dev/null && row PASS "pricing:$a" "$m" || row WARN "pricing:$a" "$m not in pricing.json; cost will be null"
done
# Search providers the print-mode researchers rely on (prime-agent's websearch = Serper, exa-search = Exa).
# A key may live in the env or in prime-agent's auth.json. A configured key that answers 401/402 is a FAIL:
# that is exactly what turned T7 into 30 min of hand scraping last run. None configured is only a WARN.
search_rows=$(python3 - "$CONFIG" <<'PY'
import json,os,sys,urllib.request
cfg=json.load(open(sys.argv[1])); provs=cfg.get("search_providers",{}); configured=0
for name,p in provs.items():
    key=os.environ.get(p.get("env",""),"").strip()
    if not key and p.get("auth_json"):
        try:
            cred=json.load(open(os.path.expanduser(p["auth_json"]))).get(p.get("auth_id",name),{})
            key=str(cred.get("key","")).strip() if isinstance(cred,dict) and cred.get("type")=="api_key" else ""
            key="" if key.startswith("!") else (os.environ.get(key) or key)
        except Exception: key=""
    if not key: print(f"WARN|search:{name}|no key in env or auth.json"); continue
    configured+=1
    req=urllib.request.Request(p["probe_url"],data=p["body"].encode(),headers={p["header"]:key,"Content-Type":"application/json"},method="POST")
    try: code=urllib.request.urlopen(req,timeout=20).status
    except urllib.error.HTTPError as e: code=e.code
    except Exception as e: print(f"WARN|search:{name}|probe error: {str(e)[:60]}"); continue
    if code==200: print(f"PASS|search:{name}|answers 200")
    elif code in (401,402,403): print(f"FAIL|search:{name}|HTTP {code}: key invalid or credits exhausted (top up or remove it)")
    else: print(f"WARN|search:{name}|HTTP {code}")
if not configured: print("WARN|search|no provider configured; print-mode researchers will hand-scrape and run slower")
PY
)
while IFS='|' read -r st name msg; do [ -n "$st" ] && row "$st" "$name" "$msg"; done <<< "$search_rows"
free=$(df -Pk "$ROOT" | awk 'NR==2{print int($4/1024)}'); [ "$free" -gt 1024 ] && row PASS disk "${free} MB free" || row FAIL disk "${free} MB free under $ROOT"
[ $fail -eq 0 ] && echo "PREFLIGHT PASS" || { echo "PREFLIGHT FAIL"; exit 1; }
