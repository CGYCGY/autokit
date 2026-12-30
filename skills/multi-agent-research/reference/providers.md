# T3 Code providers: facts the tools depend on

Observed 2026-12-31 on macOS, when claude, codex and agy passed smoke on every column. Re-verify with the smoke mode after a T3 Code or provider update.

Launch settings live in `config.json`: an adapter is `{provider, model, options, billing}`, where `provider` is T3's `providerInstanceId`, and `model` is both what T3 runs and the key into `reference/pricing.json`. `orchestrator_capabilities` lists the valid values.

## Where usage comes from

T3 Code writes each thread's provider traffic to `~/.t3/userdata/logs/provider/events.<thread>.log`, one line per event: `[<UTC time>] NTIVE: <json>`. `metrics.py` picks an agent's files by the `[mar:<run>:<agent>]` tag in its prompts, looking only at `events.thread-*` (child threads), because the orchestrator's own log contains every tag.

| provider | usage record | notes |
|---|---|---|
| `claudeAgent` | `event.payload.type == "result"` → `model_usage_since_last_result.<model>`: `inputTokens`, `outputTokens`, `cacheReadInputTokens`, `cacheCreationInputTokens`, `cacheCreationEphemeral5m/1hInputTokens` | One per turn. It counts requests the stream never shows (web search, compaction), so it is higher than the sum of the `message_delta` stream events, which are the fallback for a turn cut off before its result. The keys are the models that really ran, and `metrics.py` puts them in the line's notes as `executed=`. |
| `codex` | `event.payload.method == "thread/tokenUsage/updated"` → `params.tokenUsage.total` | Cumulative per Codex thread; take deltas. `cachedInputTokens` ⊂ `inputTokens`, `reasoningOutputTokens` ⊂ `outputTokens`. |
| `antigravity` | not in T3's log, which records only request names | T3 keeps the CLI's own stores under `~/.t3/userdata/providers/antigravity/<id>/antigravity-acp/`. `brain/<conversation>/.system_generated/logs/transcript_full.jsonl` holds the prompt text (and so the tag); `conversations/<conversation>.db` holds usage as protobuf in `steps.metadata`: 1.1 = unix seconds, 9.2 uncached prompt, 9.5 cached prompt, 9.3 output (9.9 thinking + 9.10 answer); only generation steps carry field 9. |

A usage record belongs to the latest prompt the agent was sent before it. Each agent is one thread that takes its prompts in order, so that is exact, and it does not depend on when the orchestrator got round to settling.

If a provider's usage comes back null: check the tag reached the child (`grep -l '\[mar:<run>:<agent>\]' ~/.t3/userdata/logs/provider/events.thread-*`), then look at one usage line and compare its field names with the table. For Antigravity, dump `steps.metadata` through `_leaves` in `metrics.py` and look for the triple where field 9 + field 10 = field 3 on every row; that is the usage block.

## Behaviour

- A child starts in the project folder of the orchestrating thread, not in its workspace. All three providers changed into the workspace they were told to and wrote there.
- A `t3_thread_send` to a finished child continues the same session with its context on all three providers, and returns a new `taskId`.
- The model that runs is the one in `target`: T3 sets it per child, Antigravity included (its own settings file under T3's provider folder, not `~/.gemini`).
- T3 has no per-task timeout. `task.py watch` is the deadline; the orchestrator cancels what it reports.
- Not available here: DeepSeek through `prime-agent` or `pi`, which the pipeline used before the move to T3 Code. T3's Pi provider was disabled when this was written; with it enabled, an adapter needs a usage reader in `metrics.py` before its cost is anything but null.
