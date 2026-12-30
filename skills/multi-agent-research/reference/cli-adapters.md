# CLI adapters: facts the tools depend on

Observed 2026-09-12 to 14; model IDs updated 2026-12-04, when claude, codex and agy passed smoke on macOS on every column. Re-verify with `smoke.sh`.

The tools run on Linux and macOS with the system bash and Python 3.9+; GNU/BSD differences go through the wrappers at the top of `tools/lib.sh`. Smoke does not exercise `research.sh`.

| adapter | kind | launched as | session log | usage fields | resume |
|---|---|---|---|---|---|
| claude | herdr | `herdr agent start --kind claude -- <args>` | `~/.claude/projects/<slug>/*.jsonl`, slug = cwd with every non-alphanumeric char → `-` | assistant messages: `usage.input_tokens`, `cache_creation_input_tokens` (+`cache_creation.ephemeral_5m/1h_input_tokens`), `cache_read_input_tokens`, `output_tokens`; dedupe by `message.id` | session stays open in the pane; a second `herdr agent prompt` continues it |
| codex | herdr | `--kind codex` | `~/.codex/sessions/YYYY/MM/DD/*.jsonl`; first line `session_meta.payload.cwd` | `token_count` events carry a cumulative `info.total_token_usage` (`input_tokens`, `cached_input_tokens` ⊂ input, `cache_write_input_tokens`, `output_tokens`, `reasoning_output_tokens` ⊂ output); take deltas per window | same as claude |
| agy (Antigravity CLI) | herdr | `--kind agy` | `~/.gemini/antigravity-cli/conversations/<id>.db` (SQLite); `conversation_summaries.db` maps `conversation_id` → `workspace_uris` (`file:///cwd`) | protobuf in `steps.metadata`: 1.1 = unix seconds, 9.2 uncached prompt, 9.5 cached prompt, 9.3 output (9.9 thinking + 9.10 answer); only generation steps carry field 9 | same as claude |
| prime | print | `herdr pane run <pane> bash <runner>`, binary `prime-agent -p` | `~/.prime/agent/sessions/<uuid>.jsonl`; header `cwd`, `rlmDepth` (0 = root); sub-agents under `~/.prime/agent/session-artifacts/<root>/sub-*/…` | `message.role == assistant` → `usage.input/output/cacheRead/cacheWrite`; the per-message `cost` object is a stale flat table, ignore it | `prime-agent --resume <id\|path>`; `--fork` also exists |
| pi | print | as prime, `pi -p --mode json` | `~/.pi/agent/sessions/<slug>/…` (slug = cwd with `/` → `-`, wrapped in `--`) | same schema family as prime (unverified for cost) | `pi --session <path\|id>`, `--fork` |

Launch flags and model IDs live in `config.json`.

## Which model really runs
- agy takes its model from `~/.gemini/antigravity-cli/settings.json`, not from the adapter args; `agy models` lists the IDs. The config's `model` only selects the price, and nothing checks that the two agree.
- Codex's status line (`<model> <effort> · …`) is the only place its live model shows; `run.sh` compares it after every turn. No other adapter is checked for drift. Near a usage limit Codex pops a model picker, and any Enter selects a cheaper model.
- prime-agent's deepseek provider lists only `deepseek-v4-flash`, a legacy alias DeepSeek now serves with V4.1 Flash.

## Known weak spots
- prime failed the first smoke prompt in 2 of 3 runs: its bash tool backgrounds a command after about 1 s, and print mode ends the turn before `sleep 12` returns.
- pi had no DeepSeek API key.
- Codex and Antigravity can swallow keystrokes right after start; `run.sh` resends once.

## Herdr status semantics
- `agent prompt --wait` returns `agent_prompt_stalled` when the TUI shows no activity within 5 s of submission. It is not a failure: `run.sh` polls for up to 2 min before deciding.
- `idle`/`done` can flicker while an agent works, and Antigravity has sat on `idle` for minutes mid-task. `run.sh` therefore treats a done with no output file as unconfirmed and trusts the screen: a pane whose last 40 lines keep changing is working (`pane_sig`), and it is quiet only after 60 s without change. Antigravity's footer shows "esc to cancel" during every turn; it is not an overlay.
- `blocked` is an approval or question dialog. `run.sh` answers Enter up to 5 times per prompt when the text looks like a routine permission; otherwise it leaves it blocked and flags `state/blocked-<name>`.

## Folder trust
- `session.sh` pre-trusts each workspace through `tools/trust.py`: Claude `~/.claude.json` → `projects[<dir>].hasTrustDialogAccepted`; Codex `~/.codex/config.toml` → `[projects."<dir>"] trust_level = "trusted"`; Antigravity `~/.gemini/antigravity-cli/settings.json` → `trustedWorkspaces[]`.
- Fallback when a dialog still shows, retried for up to 60 s: Claude Code's "Is this a project you trust?" has the cursor on "No, exit", so `session.sh` sends Down then Enter when it sees `❯ No`; Codex and Antigravity accept Enter.

## Print mode (prime, pi)
- Never redirect stdout into the file the model is told to write: the CLI reopens stdout on exit and truncates it. `run.sh` sends stdout to `.stdout-<phase>` and copies it over only if the model wrote nothing and it exceeds 2,000 bytes.
- Keep the no-delegation clause in the prompt: without it the model spawns sub-workers and exits with a "standing by" stub.
- Pass prompts through a file (`.prompt-<phase>`), never as a shell argument: an apostrophe broke a launch.
- Keep sessions on (`--no-session` only in the preflight probe): the session file is the only usage record and the only way to resume.
- Web search in prime-agent: the built-in `websearch` skill calls Serper with `SERPER_API_KEY` or the `serper` entry in `~/.prime/agent/auth.json`; `exa-search` uses `EXA_API_KEY` or the `exa` entry. With neither working the model hand-scrapes, so `preflight.sh` probes both. Its only tool is a Python cell, so it writes `for q in queries:` loops unless the prompt forbids them.
- Provider errors (`402 Insufficient Balance`, `401`) surface in `.err-<phase>` and as `errorMessage` on the last assistant message of the session file; `run.sh` looks only there, does not resume on them and reports "provider error".

## Antigravity protobuf decoder
`metrics.py` carries a minimal varint/length-delimited decoder (`_dec`). If a CLI version moves the usage submessage, dump `steps.metadata` through `_leaves` and look for the triple where field 9 + field 10 = field 3 on every row; that is the usage block.
