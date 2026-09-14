Print to the user, in this order, nothing else first:
1. Run title and directory (`runs/<title>/`), then the artifact link (if published) and the path to `$ROOT/report.html`.
2. The judge's summary from `$ORCH/summary.txt` verbatim.
3. Metrics as a short table: agent | model | phase | minutes | USD (from `$ROOT/metrics.jsonl`, skip startup lines), then the total line and the real-money figure for api-billed adapters after console reconciliation.
4. Incidents: each failed/timeout event in one line with its cause and what the tool did about it.
5. `$ORCH/mapping.json` contents, so the user learns which letter was which adapter only now.
6. Path to `run-report.html`.
Mode line at the very top if the run was `survey`: "Survey edition: disagreements between researchers were not adjudicated."
