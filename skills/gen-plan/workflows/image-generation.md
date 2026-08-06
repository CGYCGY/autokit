# Image Generation

Fill or update the embedded images in an existing plan `.html` file. Pick the sub-workflow based on the incoming `USER_PROMPT`:

| Sub-workflow | When to call it |
| --- | --- |
| Create | The prompt asks to generate, fill, or add the plan's images from scratch (empty `{{...IMAGE` slots) |
| Update | The prompt asks to change, refine, regenerate, or replace images that already exist in the plan |

## Config

Resolve `SKILL_DIR` to this skill's base directory (the directory containing `SKILL.md`, given when the skill is invoked), then source the config:

```bash
source "$SKILL_DIR/.env"
```

- No `.env` or no `IMAGE_BACKEND` → STOP. Tell the user to copy `$SKILL_DIR/.env.example` to `$SKILL_DIR/.env` and fill it in. Do not guess a backend.
- `IMAGE_BACKEND=gen-image` → use the render CLI below. If `bun` is missing or the CLI errors with `config_error` → STOP and report; NEVER fall back to the API backend (it bills credits).
- `IMAGE_BACKEND=openai-api` → use the bundled API scripts below. If `OPENAI_API_KEY` is unset → STOP and report. Never touch gen-image.

Shared rules for every image prompt:
- write full descriptions — subject, composition, lighting, palette, mood; the prompt is rendered verbatim
- wide landscape composition (`"size": "1536x1024"`, `"quality": "high"`)
- convey the one or two core ideas of that section for a professional software engineer
- match the plan's synced visual identity (professional, focused, minimal)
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

Bundled scripts in `$SKILL_DIR/scripts/` (API-credit billed; they read `OPENAI_API_KEY` from `$SKILL_DIR/.env` themselves). One call per image; do not run them relative to the project cwd:
- Create: `uv run "$SKILL_DIR/scripts/generate_gpt_image.py" "<prompt>" <output.png> --size 1536x1024 --quality high`
- Edit: `uv run "$SKILL_DIR/scripts/edit_gpt_image.py" "<instruction>" <output.png> <input.png> --size 1536x1024 --quality high`

## Create

1. Find slots - Grep the plan for `{{...IMAGE` placeholders (hero + per-phase). Each comment names the intended subject.
2. Write prompts - For each slot, write a prompt following the shared rules above.
3. Render - gen-image: compose ONE spec with every slot as an image entry (`out_path` = abs `IMAGES_OUTPUT_DIR/<file>.png`), run the CLI with `--stdin` and a 10-min timeout, then handle failures per the exit-code rules. openai-api: run the Create script per slot.
4. Embed - Replace each `<!-- {{...IMAGE: ...}} -->` placeholder with `<img src="<plan-name>/<file>.<ext>" alt="...">`, using each result's RETURNED `out_path` filename, keeping the existing `<figure>`/`<figcaption>`.
5. Report - List the images generated (returned path + bytes), the slots filled, and any warnings.

## Update

1. Identify targets - From the `USER_PROMPT`, determine which embedded `<img>` images to change; resolve each to its absolute file path.
2. Write instruction - Write an edit instruction describing the change, following the shared rules above.
3. Edit - gen-image: compose ONE spec of `op:"edit"` entries (abs `input_path` + instruction + abs `out_path`) and run the CLI as in Create. openai-api: run the Edit script per image. Overwrite the existing file (or write a `-v2` sibling if keeping the original).
4. Verify embed - Confirm each `<img>` points at the RETURNED `out_path` (extension may have been rewritten); update `src`/`alt`/`<figcaption>` if the change warrants it.
5. Report - List the images updated and what changed.
