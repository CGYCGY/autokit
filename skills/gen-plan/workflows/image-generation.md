# Image Generation

Fill or update the images of a projected review page (`REVIEW_DIR/index.html`). Pick the sub-workflow based on the incoming `USER_PROMPT`:

| Sub-workflow | When to call it |
| --- | --- |
| Create | The prompt asks to generate, fill, or add the page's images from scratch (empty image slots) |
| Update | The prompt asks to change, refine, regenerate, or replace images that already exist on the page |

Images are human-only: they exist to replace paragraphs on the review page. They live in `IMAGES_OUTPUT_DIR` (`REVIEW_DIR/images/`), are referenced only by `REVIEW_DIR/index.html`, and are never read by a build agent. Never illustrate `plan.md` or `DOCS_DIR` — if the plan needs structure, it uses a mermaid block or a table.

## Config

`SKILL_DIR` is defined in SKILL.md's Variables. Source the config:

```bash
source "$SKILL_DIR/.env"
```

- No `.env` or no `IMAGE_BACKEND` → STOP. Tell the user to copy `$SKILL_DIR/.env.example` to `$SKILL_DIR/.env` and fill it in. Do not guess a backend.
- `IMAGE_BACKEND=gen-image` → use the render CLI below. If `bun` is missing or the CLI errors with `config_error` → STOP and report; NEVER fall back to the API backend (it bills credits).
- `IMAGE_BACKEND=openai-api` → use the `generate-image` / `edit-image` tools (declared in SKILL.md's Tools section). If `OPENAI_API_KEY` is unset → STOP and report. Never touch gen-image.

Shared rules for every image prompt:
- write full descriptions — subject, composition, lighting, palette, mood; the prompt is rendered verbatim
- wide landscape composition (`"size": "1536x1024"`, `"quality": "high"`)
- CONTRACT ALTITUDE, same rule as the page it sits on: illustrate behavior at the system boundary, a cost, a risk, or the shape of a decision — never internal mechanism. Depict no class, method, column, cache key, or lock. The audience is the human reviewer deciding, not the agent building.
- convey the one or two core ideas of that section for a professional software engineer
- match the review page's palette and visual identity (professional, focused, minimal)
- keep total words shown in the image under 10
- save images to `IMAGES_OUTPUT_DIR` (parent dirs are created for you)

## Backend: gen-image

`gpt-image-2` on the Codex/ChatGPT subscription (no API key). One CLI call takes a JSON spec, renders every image concurrently, and prints ONE result line.

```bash
bun "${GEN_IMAGE_DIR:-$HOME/.gen-image}/cli/render.ts" --stdin <spec.json
```

Rules (full detail lives in the gen-image skill's `reference/` docs — trust these, don't re-derive):
- ONE call for the whole batch — all slots in a single spec. Never fan out per image; concurrency is inside the call and excess queues, never fails.
- Synchronous and slow: ~1–2 min whether 1 image or 12. Pass Bash `timeout: 600000`. Never poll, kill, or re-run a slow call — a killed run burns quota and writes nothing.
- Write the spec to an absolute temp file with the Write tool and pass `--stdin` (don't hand-escape prose into shell args).
- Spec shape: `{"style": [..optional..], "images": [{"prompt": "...", "out_path": "/abs/....png", "size": "1536x1024", "quality": "high"}, ...]}`. Edits use `{"op": "edit", "input_path": "/abs/in.png", "instruction": "...", "out_path": "/abs/out.png"}`. All paths absolute; `out_path` unique within the spec. Unknown keys are hard errors.
- Optional `style` names (e.g. `diagram`, `blueprint`, `isometric`) — ordered, last wins; an unknown name fails the whole spec and prints the available set (retry is free, nothing rendered).
- Result = LAST line of stdout: `{"kind":"results","results":[...]}`, one entry per image in request order.
  - Embed/report the RETURNED `out_path`, never the requested one — `requested_path` present means delivery rewrote the extension.
  - Surface any `warning` verbatim. `attempts` means it already retried — not an action item.
  - Exit 1 = mixed: keep successes, re-request only the failed `out_path`s once, then report remaining errors. Exit 2 = nothing rendered: read `detail`, fix the spec, re-run the whole thing.

## Backend: openai-api

The `generate-image` (Create) and `edit-image` (Edit) tools from SKILL.md's Tools section. One call per image; always use the absolute skill-dir path from the tool's `Run:` line, never a path relative to the project cwd.

## Create

1. Find slots - List every `<img>` in `REVIEW_DIR/index.html` whose `images/...` src has no file under `IMAGES_OUTPUT_DIR` yet — the projection writes concrete srcs for files that don't exist; a missing file IS an unfilled slot. The projection decides the count, not the spec: one image per page section that an image can carry instead of a paragraph, typically ~5–7 for the whole page. There is no one-image-per-plan-section rule.
2. Write prompts - For each slot, write a prompt following the shared rules above, sourced from that section's text on the page (which is already at contract altitude) — not from `plan.md`.
3. Render - gen-image: compose ONE spec with every slot as an image entry (`out_path` = abs `IMAGES_OUTPUT_DIR/<file>.png`), run the CLI with `--stdin` and a 10-min timeout, then handle failures per the exit-code rules. openai-api: run the Create script per slot.
4. Embed - Confirm each `<img>` in `REVIEW_DIR/index.html` matches its result's RETURNED `out_path` filename (`requested_path` present means the extension was rewritten — update the src), keeping the existing `<figure>`/`<figcaption>`. The src stays relative (`images/<file>.<ext>`) — publishing stages `images/` next to `index.html`, so any absolute or `../` path breaks on the published page.
5. Report - List the images generated (returned path + bytes), the slots filled, and any warnings.

## Update

1. Identify targets - From the `USER_PROMPT` (or from the caller's delta list — only images whose section's meaning changed), determine which `<img>` images to change; resolve each to its absolute file path under `IMAGES_OUTPUT_DIR`.
2. Write instruction - Write an edit instruction describing the change, following the shared rules above.
3. Edit - gen-image: compose ONE spec of `op:"edit"` entries (abs `input_path` + instruction + abs `out_path`) and run the CLI as in Create. openai-api: run the Edit script per image. Overwrite the existing file (or write a `-v2` sibling if keeping the original).
4. Verify embed - Confirm each `<img>` in `REVIEW_DIR/index.html` points at the RETURNED `out_path` filename via a relative `images/...` src (the extension may have been rewritten); update `src`/`alt`/`<figcaption>` if the change warrants it.
5. Report - List the images updated and what changed.
