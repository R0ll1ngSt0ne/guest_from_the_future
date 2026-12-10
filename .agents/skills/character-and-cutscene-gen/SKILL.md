---
name: character-and-cutscene-gen
description: >-
  Generate canonical 2K lossless PNG character keyframes, Gemini Omni 1.2 Flash
  character loops and one-shot cutscenes, 0.00px entry/exit continuity locks, and
  ItemTargetAnimation sequences. MUST read before generating any character, creature,
  or cutscene keyframe or video.
---

# Character Keyframe, Omni Video & Cutscene Generation

Use this runbook for ALL animated characters (protagonists, NPCs, and small creatures) and all world-space cutscenes.

## 1. Zero Procedural Fake Animations
- **NEVER** fake character or creature motion with procedural warp/breathing/squash shaders, `sin()` bobbing/rotation filters, or rigid static-frame slide tweens.
- Every resting, peeking, walking, talking, or action beat MUST be a real isolated chroma-key **Gemini Omni 1.2 Flash** (`720p`, `4s`) clip.
- Characters/creatures entering or exiting doorways/walls MUST travel **100% opaque** until completely occluded behind solid foreground architecture — NEVER alpha-fade them in thin air.

## 2. Direct 2K Lossless PNG Keyframes ONLY
- **NEVER delegate character or prop keyframes to `.jpg`-compressing subagents** (like `image-generator`) — 4:2:0 JPEG compression destroys `#00FF00` / `#0044FF` chroma purity and causes facial/eyebrow drift.
- Always generate character/prop keyframes **directly in Python** from canonical tracked lossless PNG anchors (`docs/reference_art/char_*.png`) via:
  - `gemini-3-pro-image` Interactions API (`http_options=types.HttpOptions(api_version="v1beta")`, `response_modalities=["image"]`, `response_format={"type": "image", "aspect_ratio": "16:9", "image_size": "2K"}`, reading `inter.output_image.data`), OR
  - `game_pipeline.edit_image_seedream(..., image_size="2K")` (enforcing `assets_raw/fal_budget_ledger.json`).
- **Multi-Character & Character+Prop Cutscene Start Frames:** NEVER ask an image generator to repaint characters or duos from text. ALWAYS **pixel-composite the exact canonical atlas frames** (`omni_<char>/*/atlas_0.png` + exact scaled props) onto `#00FF00` / `#0044FF` at their **exact live-engine world coordinates and scale ratios**, and inspect Frame 0 before generating video.
- Copy every new canonical start keyframe (max 1280px wide PNG) into `docs/reference_art/` and document it in `docs/ART_AND_DESIGN_BIBLE.md`.

## 3. Strict Gemini Omni 1.2 Flash Video Mode Rules
Call `game_pipeline.generate_omni_video()` with the exact mode for the clip type (`duration="4s"` is the most reliable fast-path):
- **Seamless Loops (`loop=True`):** Pass `[first_frame, first_frame]` with explicit prompt role: `"Use this image as both the starting frame and the final frame."`
- **One-Shot Action Cutscenes (`loop=False`):** Pass **ONLY `[first_frame]`** with explicit prompt role: `"Use this image as the starting frame."` NEVER duplicate the start frame as the final frame on a non-looping action.
- **Surgical Mid-Clip Splices (`last_image=end_frame`):** To fix a specific sub-segment without disturbing strong opening/closing frames, export exact start/end RGBA atlas frames onto pure `#00FF00`, generate a `4s` 2-frame transition (`first_frame -> last_frame`), visually verify every frame, and splice between the untouched original segments (`0.00px` locked at both seams!).
- **Resolution, Polling & Screen-Space Prop Lock:** Use `background=True` polling (`concurrency <= 2`) to prevent Windows TCP stalls and RPM bursts; use `resolution="1080p"` for tall foreground characters (`> 600px` on-screen, e.g. Gromozeka) so fine dip-pen whiskers/knuckles supersample down rather than upscaling from `720p`; always lock held props with explicit screen-space phrasing (`"hand on the LEFT SIDE OF THE IMAGE"` — never ambiguous `"upper-right hand"`).

## 3b. Mandatory 300% Face/Eye Audit, Expression Lock & Zero-Cut Sub-Step Locomotion
- **Expression Consistency:** Every locomotion clip (`idle_calm`, `walk`, `walk_start`, `walk_stop_L`, `walk_stop_R`, `turn`) MUST share the **exact same neutral resting facial expression** (e.g., calm closed-mouth neutral for Alisa — NEVER open into a grin only when walking!).
- **Dual-Phase Stop Selection + Distance-Matched Stop Warping (Mandatory for ALL Walking Characters):**
  - Every walking actor MUST generate **BOTH** half-step stop deceleration clips anchored to a clean 2-step Left+Right `walk` loop: **`walk_stop_L`** (starting pixel-for-pixel from `walk[0]` passing pose → `idle_calm[0]`) AND **`walk_stop_R`** (starting pixel-for-pixel from `walk[half]` opposite passing pose → `idle_calm[0]`).
  - Wire via `OmniActor.gd` (`has_dual_walk_stops()`, `try_begin_walk_stop(rem_dist, actor_scale, dt)`): instead of cutting mid-frame when an arbitrary click arrives, let the actor finish the active half-step to the nearest matching passing frame (`walk[0]` or `walk[half]`) and trigger the matching `walk_stop_L`/`walk_stop_R` with gentle bounded deceleration-glide scaling (Motion Warping / Distance Matching) so the final planted foot lands right on the click target with zero mid-stride pop. Lock click facing once on click in `Main.gd` so small sub-step completion overshoots never trigger an unintended reverse turnaround.
  - Ultra-short clicks (< 1 half-step) chain cleanly from `walk_start` directly into `walk_stop_L` (never a raw idle snap).
- **Natural Front-Facing `180°` Pivot (`turn`):** Always pivot **toward the camera** (front-facing across midpoint — never turning the back away unless explicitly scripted) in one smooth, grounded, everyday step: arms relax casually near the body (never glued stiffly on hips waddling in place, and never flung wide in a ballet spin), low grounded sneaker pivot, zero lingering pause facing camera; when turning to walk (`current_state == "walk"`), hand off directly into `walk_start` once arms are relaxed and facing the new direction.
- **300% Tight Face/Eye Sheet:** Before matting any raw Omni `.mp4`, ALWAYS inspect BOTH a dense full-body sheet (for 2-leg/2-arm anatomical lock and natural grounded choreography) AND a **300% cropped Face/Eye contact sheet of EVERY SINGLE frame** in the trimmed span — immediately reject or reroll any clip with one-eye smears, asymmetric winks, dark-blob eyes, or lip morphs.

## 4. Physical Choreography & Cross-Body Stow Consistency
- Keep handedness and pocket/bag physics consistent with the character's 3/4 facing direction (foreground viewer-side hand vs far hand).
- Never let picked-up or stolen props magically vanish in thin air — animate them physically entering a pocket, coat lapel, bag, or backpack, and ensure the prompt explicitly guards against object duplication (`"strictly ONLY ONE single <item>"`).

## 5. Mandatory `0.00px` Cutscene Continuity & `ItemTargetAnimation`
- **Entry Lock:** Frame `0` MUST align `0.00px` to the live engine's exact pre-cutscene actor/prop positions and scale.
- **Exit Lock:** Sub-pixel register (or bridge-lock) Frame `N-1` onto the exact post-cutscene canonical pose (`actor_start` / `actor_end` in `atlas.json`). In `CutsceneDirector.play_world_omni_sequence()`, use `on_before_reveal` to snap live rigs onto `F00` of their post-cutscene state BEFORE freeing the cutscene sprite (zero 1-frame flash or position pop).
- **Item-on-Target Standard Mechanic:** Register every bespoke `"<item_id>-><target_hotspot_id>"` sequence in `GameData.ITEM_TARGET_ANIMATIONS` and drive it via `CutsceneDirector.play_item_target_animation()` reading alignment, FPS, frame count, and trigger frame dynamically from `atlas.json`.

## 5b. Mandatory Sub-Pixel FFT Shoe-Texture Lock (All Walking Characters)
- Every walking character MUST be calibrated via `game_pipeline.calibrate_locomotion_frames(..., method="subpixel_fft_shoe_texture")` (masked high-pass 2D FFT sub-pixel phase correlation directly on the textured planted shoe — NEVER rough silhouette-centroid tracking, which introduces ~15–20% foot-slide during heel-to-toe roll!).
- Render/composite walking strides using true fractional sub-pixel coordinates (`cv2.warpAffine` / Godot sub-pixel float positioning, never integer-pixel snapping) and visually verify planted-sole lock across a 10-frame tile-stake strip before shipping.

## 6. Mandatory Handoff
After generating any raw `.mp4`, immediately follow `.agents/skills/sprite-matting-and-packing/SKILL.md` for extraction and `.agents/skills/visual-qa-and-pr-gate/SKILL.md` (Stage B `1:1` in-scene proportion check + Stage D ChatGPT Pro (`gpt-6.1-terra`) gate).
