---
name: visual-qa-and-pr-gate
description: >-
  Run the mandatory 4-stage visual QA pipeline (Stages A-D), automated asset/mask/config
  audits, native 1920x1080 live Godot Vulkan --qa-capture, ChatGPT Pro (gpt-6.1-terra)
  critique, living docs sync, and GitHub PR creation. MUST read before auditing
  assets, presenting previews, committing, or opening a PR.
---

# Four-Stage Visual QA Gate, Living Docs & Pull Request Workflow

NEVER skip a stage, NEVER show un-audited previews to the user before Stage D passes, and NEVER open a Pull Request until ALL FOUR stages return clean PASS.

## Stage A — Canonical Keyframe & Asset Gate (Before Video or Godot Import)
- Verify direct 2K lossless PNG source (never `.jpg`-compressing subagents) anchored to `docs/reference_art/char_*.png`.
- Verify multi-character/prop cutscene Frame 0 is pixel-composited at exact live-engine world coordinates and scale ratios.
- Verify Omni mode matches clip type (`loop=True`: `[F0, F0]`; `loop=False`: `[F0]` only; surgical bridge splice: `[F_start, F_end]`).
- Visually inspect static props/overlays at 200% zoom for symmetry, lighting warmth, hardware uniformity, and clean alpha.

## Stage B — Post-Omni Extraction & `1:1` In-Scene 1080p Proportion Gate
- **NEVER audit isolated dark-slate contact sheets alone** (they hide 1.5x–2x prop/creature bloat and occluder leaks).
- Composite key extracted frames `1:1` directly onto `*_1080p.png` + `*_fg_*.png` alongside live-scale scene rulers BEFORE wiring into GDScript, and run `game_pipeline.verify_scene_perspective_scales()` against `CANONICAL_HEIGHT_M` + the scene's calibrated `horizon_y` / architectural ruler (`±8%` max tolerance — catches environment-scale drift even when characters match each other!).
- Audit BOTH the 6-frame contact sheet (`F00..F_end`) AND the `1:1` 1080p composite via `game_pipeline.openai_vision_qa_critic()` (routed via ChatGPT Connected App `Antigravity Game QA` via `tools/chatgpt_oauth.py`, default `gpt-6.1-terra`, `reasoning_effort="medium"`, \$0 OpenAI API credit spend) side-by-side with `docs/reference_art/char_*.png`.
- Verify: exact face/hair/costume on-model fidelity, relative scale proportions, strict limb/hand/prop counts, zero chroma halo (`rem_green == 0`), and 400% edge smoothness parity vs the canonical idle atlas. Re-roll or re-matte immediately on any `NEEDS_FIX`.

## Stage C — Automated Hygiene, Mask, Config & Syntax Gate
Run ALL four automated checks after every asset/script/doc batch:
1. **Godot Headless Import & Syntax:**
   Run `--headless --path godot_project --import --quit`, then `--headless --path godot_project --script <file> --check-only` on every edited `.gd` file. Revert any untouched CRLF-only `.import` churn before committing (`git diff --ignore-cr-at-eol`).
2. **Asset, Mipmap, BC7 & Edge Hygiene:**
   `python tools/audit_asset_hygiene.py` (`--fix` + re-import if needed, plus `--check-edges` on updated sprite atlases). Confirm `ASSET_HYGIENE_PASS` and verify scaled `Sprite2D` nodes use `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`.
3. **Scene Masks & Living-Scene Physics Hygiene:**
   `python tools/audit_scene_masks.py` (`MASK_AUDIT_PASS`) AND `python tools/audit_living_scene.py --spec <spec.json>` (`LIVING_SCENE_AUDIT_PASS` — enforces `64×64` tile loop seams `<= 2.5 RGB`, static exposure drift `<= 1.5 RGB`, `0.00 px` held-frame shoe slide, tight-bbox layer alignment, monotonic Z-order physics, real spatial vegetation displacement `>= 1.5 px`, and true-scale cleaned distant crowds). NEVER rely on full-frame averages that hide local brightness jumps or `0 px` I2V shimmer!
4. **Agent Rules & Skills Size Hygiene:**
   `python tools/audit_agent_config.py` (`AGENT_CONFIG_PASS` — enforces `AGENTS.md <= 18 KB`, every `SKILL.md <= 16 KB / 350 lines`, valid frontmatter, and zero unrouted skills).
5. **Mandatory Sub-Pixel Grounding & Anti-Stutter Gate (`python tools/audit_live_grounding.py`):**
   ALWAYS run `python tools/audit_live_grounding.py` (verifying EVERY frame `0..N-1` on BOTH planted shoes independently `<= 0.75 px` across ALL `idle_*` clips including `idle_calm`, transition idle-seams `<= 1.00 px`, and calibrated FFT `cum_u`/`cum_px` on EVERY loop and moving transition clip) AND run `--video <60fps_demo.mp4> --windows ...` on live Godot Vulkan 60 FPS video covering BOTH idle (`ptp <= 1.25 px`) AND moving windows (`|sole_vx| <= 26 px/s`, `60Hz_jitter <= 1.50 px`) (`LIVE_GROUNDING_AUDIT_PASS`). NEVER ship or preview without passing this gate!

## Stage D — Native `1920x1080` Live Vulkan `--qa-capture` & ChatGPT Pro (`gpt-6.1-terra`) Gate
- ALWAYS capture at **native `1920x1080`** (`--resolution 1920x1080 -- --qa-capture`, NEVER `1280x720`).
- Produce clean unobstructed full-scene 1080p renders AND dedicated **native 1:1 / 200% multi-frame close-up crops** (NEVER downscaled thumbnail strips!) of every modified prop, animated vehicle exit bend, sky/starship Z-order crossing, character shoe grounding + projected silhouette shadow across consecutive frames, foliage sway pair, and occluder overlap.
- Explicitly verify all 5 Spatial Grounding & Occlusion checks at 200% zoom:
  1. **Zero floating gaps** (furniture/boots grounded flush with contact shadows).
  2. **Zero prop-silhouette collisions** (nothing poking into armpits, elbows, faces, or UI frames).
  3. **Unobstructed faces** (mullions/bars/balloons never bisect eyes or heads).
  4. **Zero foreground-mask leakage** (`*_fg_*.png` contains ONLY clean foreground architecture).
  5. **Silky edge parity** (zero 1-bit stair-stepping or bright tan/green halos).
- **Mandatory Transition-Seam 250% Leg-Parity Audit (`gpt-6.2-astra`, `$0.00` Connected App):** Whenever adding or modifying ANY locomotion or interruptible-idle transition (`turn -> walk_start`, `walk_start -> walk`, `walk -> walk_stop_L/R`, `idle_calm <-> idle_*`), build a 250%-zoomed frame-by-frame seam board (`4 pre-seam frames | red divider | 4 post-seam frames` focused on hips, knees, shoes, arms & held props) and audit it with `gpt-6.2-astra` (`reasoning_effort="high"`, `backend="connected_app"`, `allow_api_fallback=False`) explicitly checking near (viewer-side) vs far (background-side) leg depth continuity so 2D-silhouette-identical half-cycle leg swaps are caught before shipping.
- Run `game_pipeline.openai_vision_qa_critic()` (ChatGPT Connected App `Antigravity Game QA` via `tools/chatgpt_oauth.py`, `gpt-6.1-terra`, `reasoning_effort="medium"`, `allow_api_fallback=False`) with neutral context on ALL full-scene 1080p renders and detail panels.
- **Hard Block:** Fix EVERY blocking defect and re-run Stage D until the ChatGPT Pro vision critic returns **`VERDICT: PASS`** on every modified scene, UI panel, and clip.
- **Paid API Budget Guard:** NEVER pass `allow_api_fallback=True` without explicit user permission. Reserve `OPENAI_API_KEY` strictly for image models (`gpt-image-2.6-sunburst`), and confirm with the user before any heavy paid batch.

## Living Documentation & Pull Request Checklist (Mandatory Per Commit)
- **Tracked Reference Art:** Copy new canonical keyframes (max 1280px PNG) to `docs/reference_art/`; always link tracked images instead of prose-only art descriptions.
- **Update Living Docs:** `docs/ART_AND_DESIGN_BIBLE.md`, `tools/README.md`, `docs/DIALOGUE_SCRIPT.md`.
- **Branch-First PR (`main` protected):** NEVER commit/push directly to `main` once the repo is initialized. Commit on `feat/<topic>` / `fix/<topic>`, copy curated 1080p Vulkan renders to `docs/pr_media/<branch>/`, push to `origin`, and open a PR via `gh pr create` containing all 5 required sections:
  1. **Stage Summary & Decisions Established**
  2. **Experiments Conducted**
  3. **Proofs of Concept Discussed & Visual Evidence** — **GitHub PR Image Embedding Rule:** NEVER use repo-relative paths (`![](docs/pr_media/...)` — GitHub PR bodies do not resolve relative links) and NEVER use `raw.githubusercontent.com` (404s without auth on private repos). ALWAYS embed committed PR media with full GitHub blob `?raw=true` URLs:
     `![Caption](https://github.com/<owner>/<repo>/blob/<branch>/docs/pr_media/<dir>/<file>.png?raw=true)`
     while the PR is open, and immediately after squash-merging & deleting the branch, update those PR URLs from `blob/<branch>/` to `blob/main/` via `gh pr edit` so images never break post-merge.
  4. **Verification & QA Audit Results**
  5. **Follow-Ups / Open Questions**
- Wait for explicit user review and merge approval — NEVER force-merge.
