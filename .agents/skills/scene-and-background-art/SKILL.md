---
name: scene-and-background-art
description: >-
  Edit painted 1080p scene plates, enforce NPC world-scale lock, run Occupied-First
  Multi-Reference decomposition, cut foreground occluders (*_fg_*.png), and build
  strict-whitelist ambient videos (*_bg.ogv). MUST read before editing any scene
  background, foreground mask, prop overlay, or ambient video.
---

# Scene Plates, Foreground Occluders & Ambient Video (`*_bg.ogv`)

Use this runbook when editing `*_1080p.png` master scenes, cutting `*_fg_*.png` foreground occluders, placing static/animated props, or building `*_bg.ogv` ambient loops.

## 1. Hard World-Scale & Perspective Calibration Lock (NEVER Eyeball or Shrink Characters!)
- **Mandatory Scene Perspective Contract:** Every `*_1080p.png` scene plate MUST record its exact `horizon_y`, architectural ruler (`ref_object`, `ref_y`, `ref_height_m`, `ref_height_px` -> `ref_px_per_m`), and walkbox `walk_y_min..walk_y_max` in `docs/ART_AND_DESIGN_BIBLE.md`.
- **Pre-Paint Camera Headroom Gate:** Before locking any gameplay scene plate, run `game_pipeline.check_scene_camera_headroom()` against `CANONICAL_HEIGHT_M` so BOTH our tallest standing actor (`gromozeka = 2.35 m`, `<= 84%` of frame height) AND our playable lead (`alisa = 1.38 m`, `>= 280px` readable) fit naturally with true architectural proportions (railings `~1.0–1.12 m`, tables `~0.76 m`, doorways `~2.10 m`).
- **Context & Distance Projection:** NEVER eyeball character scale! Compute every standing, seated, or kneeling placement strictly via `game_pipeline.compute_perspective_height_px(char_id, foot_y, horizon_y, ref_y, ref_px_per_m, posture)` and verify ALL placements within `±8%` via `game_pipeline.verify_scene_perspective_scales()` (plus `check_npc_scale_ratio()` for head-to-head alcove framing).
- If a background prop or tight camera crowds a true-size character, pull back the camera or move/resize the **prop** — NEVER shrink the character!

## 2. Occupied-First Multi-Reference -> Decompose (Zero Blind Retries!)
NEVER edit an empty character alcove blind across 5–10 attempts:
1. Composite the **scale-locked canonical character keyframe** at its exact target coordinates (with the protagonist visible nearby as a live human scale ruler when cropping wider context) and pass it into `Seedream 5.5` so furniture, seating, sill-level desk depth, prop clearances, and contact lighting are painted around the **real full-size character** in 1–2 shots.
2. Once the occupied composite passes visual QA, derive the pixel-locked empty background plate and foreground occluders in 1 step via `game_pipeline.layerize_image_seedream()` (`bytedance/seedream/v5.5/layerize`) OR a single `game_pipeline.edit_image_seedream()` call (*"Remove ONLY the character and held props, keeping all furniture, props, and lighting 100% pixel-locked"*).

## 3. Model Escalation Order
1. **Primary (Passes 1–2):** Native-aspect (`1:1` / `4:3` / `16:9`) Gemini edits + exact 1px coordinate-grid architectural polygon masking (preserves the game's canonical ink linework, palette, and perspective).
2. **Escalation (`game_pipeline.edit_image_seedream()`, `bytedance/seedream/v5.5/edit`, default `auto_1K`):** Escalate ONLY if Gemini + ChatGPT Pro `gpt-6.1-terra` stalls after 2–3 iterations on geometric/structural obedience, or when multi-reference occupied-first composition / `layerize` / RGBA output is specifically needed. Always enforce `assets_raw/fal_budget_ledger.json` spend caps.
3. **Sunburst (`game_pipeline.inpaint_region_masked()`, `gpt-image-2.6-sunburst`):** Reserve strictly for tiny localized cleanup where cross-model style drift will not show. NEVER use Sunburst on `#00FF00` chroma-key backgrounds.

## 4. Foreground Occluders (`*_fg_*.png`) & Sky/Effect Masks (`mask_*.png`)
- Foreground occluders MUST contain **ONLY** solid foreground architectural geometry (counters, window frames, doorways, posts, furniture) — NEVER stray background prop shards or feathered alpha ramps cutting characters off in thin air inside open archways/doorways.
- Use `1.2px` smooth AA + EDT RGB halo priming on clean architectural edges.
- **Sky & Parallax Masks (`mask_sky_*.png`):** NEVER use hard rectangular `x >= N` box bounds on scene masks — always extract full-width continuous sky silhouettes excluding hills, roofs, foliage, and background trees, and inspect the full 1080p mask overlay before committing.
- **Static Props & Painted Scene Overlays:** Never paste a duplicate full-body AI prop on top of an existing painted prop — mask strictly to the animated interior region and layer a pixel-exact foreground occluder cut directly from `*_1080p.png` on top.

## 5. Living Scene Assembly, Clean Background Pass & Vegetation Shaders
- **Never Bake Characters or Static Crowds into Living Plates:** Paint the master scene naturally FIRST (never add negative prompts like "no people anywhere" that warp scale/perspective). After `Seedream 5.5 Layerize` removes all foreground/hero layers, run **ONE clean post-layerize edit on `layer_00`** to erase any tiny static background people from open plazas/stairs — NEVER ask I2V to animate tiny painted people (it leaves them frozen and spawns oversized ghosts).
- **Real Frame-Animated Foreground/Wall Plants vs Distant-Only Shader (ZERO Wavy Wall Shaders!):** NEVER apply wavy UV shaders to creeping wall vines, potted plants, or close foreground flowers/leaves, and NEVER slide a plant cutout over a static painted twin on a wall. **MANDATORY `#FF00FF` MAGENTA X-RAY GATE:** Before packing ANY separated moving plant or vehicle layer, composite it over pure `#FF00FF` magenta and visually inspect at 1:1 to guarantee ZERO stone wall, window mullion, balcony, or railing pixels leaked into its alpha. Animate close/wall plants strictly as **real frame-animated BC7 sprite atlases** (real locked-tripod `Veo 3.1` / `Seedance` painted frames over frozen stone pots/masonry, or alpha-preserving Veo optical-flow RGBA for transparent foreground occluders strictly in front of actors). Reserve a subtle distance-calibrated Godot wind-sway shader (`<= 0.9 px`, slow `speed <= 0.6`) **strictly** for the magenta-verified building-free **distant background valley vegetation layer** (`*_veg_distant.png`) ONLY.
- **Regional Curved-Track Vehicles (`Seedance 1.0 Pro 720p`) + Temporal-Difference Exposure Lock:** For true 3D-perspective vehicles curving along tracks (e.g., monorails), run a dedicated regional `720p` `Seedance 1.0 Pro` pass (`camera_fixed=true`, `first_frame = real painted vehicle entering`, `last_frame = empty track`, zero clouds/fog). ALWAYS lock per-frame static-pixel RGB exposure to `base_clean` via `tools/scene_compositor.py:match_rgb_exposure_linear()` and composite ONLY the moving vehicle silhouette via temporal difference against the empty frame — guaranteeing **`0.00` background brightness drift** and **`0.00` loop flash**.
- **Locked Compositing Primitives (`tools/scene_compositor.py`) — NEVER Regress Working Features:** ALWAYS reuse `tools/scene_compositor.py` (`premult_resize_rgba`, tight-bbox layer placement, `compute_locked_walk_pose`, `paste_actor_subpixel_with_shadow` with **TRUE projected silhouette cast shadow + per-foot lift-aware contact shadow**). NEVER replace silhouette shadows with oval blobs, NEVER interpolate `x_pos` across held sprite frames (causes moonwalk slide!), NEVER shrink padded RGBA layers into tight bboxes, and NEVER use color-heuristic sky masks (`B > R + 10` puts flying cars behind planets!).
- **Monotonic Z-Order & Clear Walkable Lanes:** Assign every sky/midground/foreground element an explicit monotonic `z_order` respecting real world scale (midground vehicles with visible passengers MUST pass **in front of** distant starships and celestial bodies!). Keep `walk_foot_y` strictly inside the clear stone walkway — never walking over foreground planter beds.
- **Whitelist & Automated Living-Scene Gate:** Run `python tools/audit_living_scene.py --spec <scene_audit_spec.json>` (`LIVING_SCENE_AUDIT_PASS`) verifying `64×64` tile-level loop seams (`<= 2.5 RGB`), static exposure lock (`<= 1.5 RGB`), zero held-frame shoe slide (`<= 0.10 px`), tight-bbox alignment, monotonic Z-order, and real optical-flow vegetation displacement (`>= 1.5 px`).

## 6. Lighting Fixtures & Wind-Synced Animated Props
- **Calm Enclosed Flame Restraint:** Enclosed glass lamps/lanterns MUST use calm, centered flames (`10–12 FPS`), preserving dark metal cages/mullions; use soft `BLEND_MODE_ADD` glows strictly to enhance real animation (`atlas.json["flame_luma"]`).
- **Indoor Stationary Lamps:** Pack `10 FPS` wick loops masked strictly inside each lamp's glass polygon behind mullions (`0.00px` wall bleed).
- **Outdoor Hanging Lamps & Wind Props:** Erase static hanging fixtures below hooks on `*_1080p.png` via Seedream 5.5, extract `0.00px`-registered transparent RGBA cutouts, composite `12 FPS` wick flames with despill + EDT RGB priming (`MinNZ_A=1`), and drive all hanging props from ONE shared **`WindField`** via 2nd-order damped spring-pendulums (`±1°..±4.2°` sway).

## 7. Mandatory Scene Verification
- Run `python tools/audit_scene_masks.py` (`MASK_AUDIT_PASS`) and `python tools/audit_living_scene.py --spec <spec.json>` (`LIVING_SCENE_AUDIT_PASS`) after ANY scene/layer/z-order edit.
- Run `python tools/audit_asset_hygiene.py` + Stage D native `1920x1080` live Vulkan `--qa-capture` + ChatGPT Connected App (`gpt-6.1-terra`) 1:1 multi-frame audit (`VERDICT: PASS`).
- **Immutable Style Anchors:** NEVER overwrite `style_anchor_scene1_v<N>.png`; archive every revision in `docs/reference_art/style_anchors/`, log metrics in `docs/STYLE_ANCHOR_HISTORY.md`, and point `docs/ART_AND_DESIGN_BIBLE.md` to the latest approved versioned filename.
