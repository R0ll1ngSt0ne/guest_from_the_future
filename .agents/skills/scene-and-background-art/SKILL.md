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

## 1. Hard World-Scale Lock (NEVER Shrink Characters to Dodge Props!)
- Before editing any alcove, counter, window, or booth, lock the NPC's canonical world scale (`target_h` matched to the protagonist's head height at the interaction point — typically **75–95%** of protagonist face height for a nearby background NPC; NEVER shrink to ~55%) and natural waist/sill height (desks/counters at waist level, NEVER chest level).
- Verify proportions with `game_pipeline.check_npc_scale_ratio()` before generating any image.
- If a background prop crowds the true-size character, move or resize the **prop**, NEVER shrink the character.

## 2. Occupied-First Multi-Reference -> Decompose (Zero Blind Retries!)
NEVER edit an empty character alcove blind across 5–10 attempts:
1. Composite the **scale-locked canonical character keyframe** at its exact target coordinates (with the protagonist visible nearby as a live human scale ruler when cropping wider context) and pass it into `Seedream 5.5` so furniture, seating, sill-level desk depth, prop clearances, and contact lighting are painted around the **real full-size character** in 1–2 shots.
2. Once the occupied composite passes visual QA, derive the pixel-locked empty background plate and foreground occluders in 1 step via `game_pipeline.layerize_image_seedream()` (`bytedance/seedream/v5.5/layerize`) OR a single `game_pipeline.edit_image_seedream()` call (*"Remove ONLY the character and held props, keeping all furniture, props, and lighting 100% pixel-locked"*).

## 3. Model Escalation Order
1. **Primary (Passes 1–2):** Native-aspect (`1:1` / `4:3` / `16:9`) Gemini edits + exact 1px coordinate-grid architectural polygon masking (preserves the game's canonical ink linework, palette, and perspective).
2. **Escalation (`game_pipeline.edit_image_seedream()`, `bytedance/seedream/v5.5/edit`, default `auto_1K`):** Escalate ONLY if Gemini + `gpt-6.2-astra` stalls after 2–3 iterations on geometric/structural obedience, or when multi-reference occupied-first composition / `layerize` / RGBA output is specifically needed. Always enforce `assets_raw/fal_budget_ledger.json` spend caps.
3. **Sunburst (`game_pipeline.inpaint_region_masked()`, `gpt-image-2.6-sunburst`):** Reserve strictly for tiny localized cleanup where cross-model style drift will not show. NEVER use Sunburst on `#00FF00` chroma-key backgrounds.

## 4. Foreground Occluders (`*_fg_*.png`) & Sky/Effect Masks (`mask_*.png`)
- Foreground occluders MUST contain **ONLY** solid foreground architectural geometry (counters, window frames, doorways, posts, furniture) — NEVER stray background prop shards or feathered alpha ramps cutting characters off in thin air inside open archways/doorways.
- Use `1.2px` smooth AA + EDT RGB halo priming on clean architectural edges.
- **Sky & Parallax Masks (`mask_sky_*.png`):** NEVER use hard rectangular `x >= N` box bounds on scene masks — always extract full-width continuous sky silhouettes excluding hills, roofs, foliage, and background trees, and inspect the full 1080p mask overlay before committing.
- **Static Props & Painted Scene Overlays:** Never paste a duplicate full-body AI prop on top of an existing painted prop — mask strictly to the animated interior region and layer a pixel-exact foreground occluder cut directly from `*_1080p.png` on top.

## 5. Full-Scene Ambient Video (`*_bg.ogv`) — Strict Whitelist ONLY
- **Allowed Scope ONLY:** Cleanly separable environmental motion — water reflections, views through windows/portholes/open doorways, isolated flames, embers, or rising smoke/steam.
- **NEVER bake animated characters into `*_bg.ogv`** (warps adjacent shelves, props, tables, and walls). Layer isolated chroma-key NPCs cleanly between the static background and `*_fg_*.png`.
- **Whitelist Construction (NEVER Blacklist):** Start every frame from 100.000% static `*_1080p.png` and allow video pixels ONLY inside explicit, pixel-verified environmental whitelist masks. Freeze all dense architectural/prop surfaces 100% from `*_1080p.png`. Verify with a per-pixel temporal motion heatmap so ZERO ghost artifacts or wall shimmers leak outside the whitelist.
- **Shared Wind Coherence & Mass-Based Inertia:** Wind-affected elements (flags, foliage, hanging signs, lanterns, smoke) should share loosely coupled wind gusts with organic phase offsets and realistic mass inertia.

## 6. Mandatory Scene Verification
- Run `python tools/audit_scene_masks.py` (`MASK_AUDIT_PASS`) after ANY edit to `*_fg_*.png`, `*_bg.ogv`, `mask_*.png`, or storyboard `z_index`.
- Run `python tools/audit_asset_hygiene.py` + Stage D `1920x1080` live Vulkan `--qa-capture` + `gpt-6.2-astra` audit (see `.agents/skills/visual-qa-and-pr-gate/SKILL.md`).
- Update scene tables and tracked reference links in `docs/ART_AND_DESIGN_BIBLE.md`.
