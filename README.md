# Guest from the Future — AAA 2D Adventure Game (Godot 4.7.2)

Reusable AI-assisted 2D point-and-click adventure game production framework, agent constitution, progressive workspace skills, and core asset/QA pipeline tooling.

## Production Rules & Skills
- **Always-On Constitution & Skill Router:** [`AGENTS.md`](AGENTS.md)
- **Workspace Skills (`.agents/skills/`):**
  - `character-and-cutscene-gen` — Direct 2K lossless PNG keyframes, Gemini Omni 1.2 Flash loops/one-shots/splices, `0.00px` continuity, `ItemTargetAnimation`.
  - `sprite-matting-and-packing` — Guided-filter anti-aliased chroma-key matting (`#00FF00` / `#0044FF`), temporal denoising, `840x990` / `1280x720` atlas packing, BC7 + mipmaps.
  - `scene-and-background-art` — Painted 1080p scene plates, world-scale lock, Occupied-First Multi-Reference decomposition, foreground occluders, strict-whitelist `*_bg.ogv`.
  - `voice-and-dialogue-sync` — ElevenLabs `eleven_v4` VO casting, Rhubarb lip-sync, mouth-open curve automation, zero `Look`/`Use` overlap, manifest & script sync.
  - `godot-architecture` — Godot 4.7.2 OOP/SRP modularity, 450/700-line caps, shared actor/cutscene/drawer/save-load/display interfaces, `--check-only`.
  - `visual-qa-and-pr-gate` — Mandatory 4-stage Visual QA (Stages A–D), native `1920x1080` Vulkan `--qa-capture`, `gpt-6.2-astra` PASS gate, living docs, and branch-first PR workflow.

## Reusable Tools (`tools/`)
- `tools/game_pipeline.py` — Core key loaders, Gemini Omni 1.2 Flash video generation, Seedream 5.5 edit/layerize, guided-filter chroma-key matting, atlas packing, locomotion calibration, and `gpt-6.2-astra` vision QA critic.
- `tools/audit_agent_config.py` — Enforces `AGENTS.md` and `SKILL.md` size/routing limits (`AGENT_CONFIG_PASS`).
- `tools/audit_asset_hygiene.py` — Audits BC7 compression, mipmaps, atlas integrity, and guided-filter edge smoothness (`ASSET_HYGIENE_PASS`).
