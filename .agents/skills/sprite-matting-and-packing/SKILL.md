---
name: sprite-matting-and-packing
description: >-
  Extract chroma-keyed Gemini Omni 1.2 Flash animations, preserve silky He et al.
  guided-filter anti-aliased edges, pack BC7 sprite atlases, and compute root-motion
  or hand-track metadata. MUST read before extracting, re-matting, or packing any
  character, creature, prop, or world cutscene clip.
---

# Sprite Matting, Edge Smoothness & Atlas Packing

Use this runbook whenever extracting frames from raw `#00FF00` or `#0044FF` Gemini Omni 1.2 Flash `.mp4` videos and packing them into `godot_project/assets/omni_*` atlases.

## 1. Input & Chroma-Key Selection
- **ALWAYS extract from the raw, un-keyed `.mp4` source** — NEVER re-key or downscale pre-keyed PNGs.
- **Default key color:** Pure flat `#00FF00` (`key_color="green"`).
- **Green-wardrobe characters:** Pure flat `#0044FF` (`key_color="blue"`).

## 2. Canonical Guided-Filter Matting Invariants (Zero Jagged Edges!)
Always start from `tools/game_pipeline.py:chroma_key_and_despill()` (Luma-Guided He et al. Filter + Foreground Color Decontamination + Transparent-Halo RGB Priming).

**FORBIDDEN Post-Filters (These Destroy Anti-Aliasing & Cause 1-Bit Stair-Stepping):**
1. **NEVER apply hard binary alpha cutoffs** (`a < 10 -> 0`, `a < 55 -> 0`, `olive -> a *= 0.35`, `green_hole -> a = 0`) after guided-filter matting. Continuous semi-transparent perimeter pixels `1..254` MUST survive intact (`MinNZ_A <= 3`).
2. **NEVER erode `clean_core` past thin `1.5px` dark ink outlines** and overwrite semi-transparent outline pixels with bright interior skin/cloth RGB (`near_rgb`). On `4 <= a <= 254`, apply **in-place RGB green/blue despill ONLY** (preserving dark ink luma `<= 96`), and apply Voronoi EDT RGB priming **strictly on `a <= 2`** from non-eroded `a >= 220` boundary pixels.
3. **NEVER unsharp-mask edge pixels** — only sharpen interior `a > 245` eroded by 2px.
4. **NEVER resize RGBA with straight (un-premultiplied) Lanczos** — always premultiply RGB by alpha before Lanczos resampling, then un-premultiply and re-prime `a <= 2` via EDT.

## 2b. Motion-Gated Temporal & Flat-Paint Denoising (Zero Video Grain!)
720p Gemini Omni video carries subtle temporal diffusion grain that becomes visible on zoomed cutscenes and close-up sprites:
- Apply a **5-frame motion-gated temporal bilateral denoiser** (`sigma_diff=9.5`, `hard_cut=17.0`) plus gentle spatial flat-paint smoothing (`grad < 12`, `a > 235` only):
  - **Seamless loops:** wrap frame offsets cyclically `(k + off) % n`.
  - **One-shot cutscenes (`loop=False`):** clamp frame offsets to `0 <= j < n` (NEVER wrap end frames onto start frames!).
- Keep **alpha 100% untouched** and reject blending on moving edges (`|dRGB| > hard_cut`) so ink linework stays crisp with zero motion ghosting.
- Inspect 400% painted-surface crops (skin, fabric, hair) to confirm grain reduction without blur.

## 3. Resolution, High-DPI Supersampling & Mandatory Sub-Pixel Foot Re-Grounding
**MANDATORY ON EVERY CHARACTER FRAME CHANGE:** Whenever ANY character clip (`idle_*`, `talk_*`, `walk`, `run`, `tiptoe`) is generated, edited, or re-extracted, ALWAYS re-ground it through **`tools/reground_actor_clips.py`** (NEVER use ad-hoc per-frame bbox cropping!):
- **Constant Studio-Camera Sub-Pixel Affine Transform (`premult_affine_place`):**
  - Compute ONE constant `(scale, src_cx, src_feet_y)` across the clip (`compute_studio_camera_anchor`) and warp full matted frames onto `840x990` with premultiplied bicubic affine transform + EDT halo priming.
  - **FORBIDDEN:** NEVER crop per-frame `(x0..x1, y0..y1)` before resizing, NEVER pin `cy = feet_y - nh` (yanks planted shoes vertically by `±8 px` whenever the swing foot dips!), and NEVER snap `cx` to integer pixels or dynamically re-scale individual frames.
- **Stationary Standing/Seated Clips (`--mode stationary` / `--batch-stationary-actor`):**
  - Run unimodal dual-shoe spatial-NCC + $C^2$ knee-to-ankle premultiplied bicubic pinning (`tools/stationary_foot_lock.py`, `--ref-atlas <actor>/idle_calm`, `--planted-shoe right|left|both` declared in `actor_config.json`) to hold **EVERY frame (`0..N-1`)** of BOTH planted shoes `<= 0.25 px` vs `idle_calm[0]` while keeping torso/head/props 100% natural and sneakers 100% rigid. **FORBIDDEN:** NEVER use whitened phase-correlation across two separated shoes (causes bimodal 4–9 px frame-snap glitches!) and NEVER audit only `[0, -1]` endpoints!
- **Locomotion & Moving Transition Clips (`--mode locomotion` AND `--mode transition`):**
  - Run lower-sole-band sub-pixel FFT (`calibrate_sole_only_fft` for loops `walk`/`run`/`tiptoe` -> `cum_u`; `calibrate_transition_sole_fft` for ALL moving non-looping transitions `walk_start`, `turn_to_walk`, `walk_turn`, `walk_stop_L`, `walk_stop_R` -> `cum_px`), NEVER hand-guess smoothstep speeds with `sprite.position = Vector2.ZERO`, and inspect EVERY generated **12-frame Red-Stake Sub-Pixel Grounding Ruler** (`--ruler-out`) proving `0.00 px` stance slip BEFORE packing.
  - **Engine Parity & Hard Gate:** Drive ALL loops (`walk_subpixel_offset`) AND ALL moving transitions (`step_active_transition` + `transition_subpixel_offset`) with atomic fractional sub-pixel residual rendering synced 1:1 into `ProjectedShadow2D.gd` (`src.position * actor_scale`), and ALWAYS run `python tools/audit_live_grounding.py` (`LIVE_GROUNDING_AUDIT_PASS`).
  - **Turning clips:** NEVER apply per-frame `median(bxs)` recentering.
  - **Waist-up / behind-counter NPCs:** Use pure constant Frame-0 transform (no FFT over moving hands/props) and include **20–25% extra lower torso** extending below `*_fg_*.png`.
- **World-Space Cutscenes (`omni_cutscenes/*`):**
  - **NEVER downscale `1280x720` cutscenes** — camera zoom (`1.15x–1.25x`) magnifies downscaled frames into chunky stair-steps.
  - Pack at **native `1280x720` (`orig_w=1280, orig_h=720`)** with `world_scale = target_world_w / 1280.0` in `atlas.json` (and match any foreground cutout masks to `1280x720`).
- **Shader Parity in Godot:** Keep `edge_tighten = 0.0` (world cutscenes) or `0.0–0.25` (`OmniActor`) on `crisp_2d_actor.gdshader` so the shader does not crush the `1..254` guided-filter alpha ramp.

## 4. Atlas Packing & Metadata Contracts
- Pack every clip via `game_pipeline.pack_clip_atlas()` into `<=4096x4096` `atlas_*.png` + `atlas.json`. Delete all loose `f_*.png` and stale `.import` files immediately.
- **Walking clips:** Calibrate `*_root_motion.json` at each character's **true** `display_scale`.
- **Pickup / placement clips (`interact_grab`, `interact_place_low`):** Store `hand_track` coordinates + `grasp_frame` / `stow_frame` (or `retrieve_frame` / `place_frame`) in `atlas.json`.
- **Speaking clips:** Preserve `speech_anchor` in `atlas.json` and run `python tools/auto_sync_dialogue.py` after updating any speaking atlas.

## 5. Mandatory Verification (Before Handing Off)
1. **Quantitative Edge Gate (`python tools/audit_asset_hygiene.py --check-edges`):**
   - `840x990` actor clips: `AA/Perim >= 6.0`, `HaloDelta <= +12` (`EdgeLum <= 185` for Style A sunlit watercolor), `MinNZ_A <= 3`, `GreenSpill <= 20` (non-green wardrobes).
   - `1280x720` world cutscenes: continuous `1..254` AA ramp, `HaloDelta <= +12`, `MinNZ_A <= 3`, `world_scale <= 1.0`.
2. **400% Visual Parity Audit:** Compare 400% crops on BOTH light sky/gray AND dark backgrounds against the canonical reference actor idle atlas.
3. **BC7 & Mipmaps:** Run Godot `--headless --path godot_project --import --quit`, then `python tools/audit_asset_hygiene.py --fix`, then re-import and confirm `ASSET_HYGIENE_PASS`.
