# Tools Inventory (`tools/`)

Classify every script added to `tools/` below as **Active Reusable Pipeline**, **Reusable Asset Template**, or **Legacy Historical Archive**.

## Active Reusable Pipeline
- `tools/game_pipeline.py` — Shared API key loaders, Gemini Omni 1.2 Flash generation (`720p`/`1080p` with retry backoff), Seedream 5.5 edit/layerize, guided-filter chroma-key & despill, atlas packing, root-motion calibration, perspective height math, and ChatGPT Connected App (`Antigravity Game QA` via `tools/chatgpt_oauth.py`, `gpt-6.1-terra`) vision QA critic (\$0 OpenAI API spend).
- `tools/reground_actor_clips.py` — **Mandatory** canonical sub-pixel character foot-grounding & locomotion calibration CLI (constant studio-camera premultiplied affine warp, bottom-18% stationary FFT shoe lock, lower-sole-band locomotion FFT `cum_u` + 12-frame Red-Stake Ruler generator, in-place BC7-ready atlas packing).
- `tools/pack_actor_clips_batch.py` — CPU-parallel (`FamilyRoomPC` `fr-run`-ready) batch chroma-key matte, 5-frame motion-gated temporal + flat-paint denoiser, `0.00 px` `idle_calm[0]` sub-pixel registration, bottom-18% planted-foot FFT lock (with optional single-foot slice for toe-tap), and single-page `<=4096×4096` BC7 atlas packer.
- `tools/scene_compositor.py` — Locked reusable 2D living-scene compositing primitives: premultiplied Lanczos RGBA resize, locked `cum_u[fi]` walk trajectory (`0.00px` held-frame slide), sub-pixel actor paste with **TRUE projected silhouette cast shadow + per-foot lift-aware contact shadow**, GPU-mirrored anchored vegetation wind-sway shader, and per-frame static-pixel RGB exposure locking.
- `tools/wind_sway_2d.gdshader` — Godot 4.7.2 `canvas_item` 2D multi-frequency anchored wind-sway shader for separated vegetation canopy RGBA layers (`0.00px` at pots/trunks/walls, `3–5px` canopy breeze, 60 fps, \$0 video budget).
- `tools/audit_living_scene.py` — Hard-fail living-scene physics & seam validator (`LIVING_SCENE_AUDIT_PASS`): `64×64` tile-by-tile loop seam (`<= 2.5 RGB`), static exposure lock (`<= 1.5 RGB`), rendered planted-shoe velocity (`<= 0.10px` held slide), tight-bbox layer alignment, monotonic Z-order physics, real optical-flow vegetation displacement (`>= 1.5px`), and true-scale cleaned distant crowds.
- `tools/audit_agent_config.py` — Automated Antigravity rules & skills size/routing validator (`AGENT_CONFIG_PASS`).
- `tools/audit_asset_hygiene.py` — Automated Godot BC7/mipmap, atlas integrity, and guided-filter edge smoothness auditor (`ASSET_HYGIENE_PASS`).
- `tools/audit_scene_masks.py` — Automated Stage C2 mask, foreground occluder, `*_bg.ogv` motion heatmap, and GDScript `z_index` auditor (`MASK_AUDIT_PASS`).
- `tools/update_speech_anchors.py` — Automated `speech_anchor` (`head_rect`, `body_rect`, `mouth_pos`, `frame_mouths`) backfill & visual verification sheet generator across all `omni_*` atlases.
- `tools/auto_sync_dialogue.py` — Automated `mouth_open` curve resync and Rhubarb-aligned `line_cue_timelines` choreography sync into `omni_alisa/actor_config.json`.
- `tools/build_dialogue_script_doc.py` — Single-source-of-truth `vo_manifest.json` metadata sync & `docs/DIALOGUE_SCRIPT.md` generator.
