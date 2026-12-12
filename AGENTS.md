# AGENTS.md — AAA 2D Adventure Game (Godot 4.7.2) Production Rules

This file is the **always-on constitution and skill router** for all AI agents, swarm workers, and contributors building a hand-painted 2D desktop adventure game in **Godot 4.7.2** (`guest_from_the_future`).

---

## 1. Always-On Rule: Agent Rules & Skill Size Discipline

Antigravity enforces a hard **`24,000`-byte per-file truncation limit** on always-on rule files (`AGENTS.md`, `GEMINI.md`, `.agents/rules/*.md`) and a **`20,000`-token aggregate always-on rules budget**, while `.agents/skills/*/SKILL.md` files load progressively on demand.

**Mandatory Size & Structure Caps (Enforced by `python tools/audit_agent_config.py`):**
- **`AGENTS.md` and any `.agents/rules/*.md`:** Soft target **`<= 12,000` bytes**, hard ceiling **`<= 18,000` bytes** (6 KB safety buffer below truncation). Total combined always-on rules MUST stay **`<= 48,000` bytes**.
- **Every `.agents/skills/<name>/SKILL.md`:** Soft target **`<= 10,000` bytes**, hard ceiling **`<= 16,000` bytes** and **`<= 350` lines**. YAML frontmatter `name` MUST match the folder name and `description` MUST be **`<= 350` characters**.
- **Routing Rule:** Keep `AGENTS.md` strictly as high-level invariants + the Skill Router below. Put all step-by-step procedures in `.agents/skills/<name>/SKILL.md`, and put bulky inventories, logs, or reference tables in `docs/` (linked from skills, never duplicated).
- **Zero Orphaned or Broken Skills:** Every skill in `.agents/skills/` MUST be listed in the table below, and every listed skill MUST exist and pass `python tools/audit_agent_config.py`.
- **Swarm Worker Briefs:** Whenever spawning a worker, explicitly name the matching `.agents/skills/<name>/SKILL.md` and the exact validator command (`audit_asset_hygiene.py`, `audit_scene_masks.py`, `audit_agent_config.py`) in the brief.

---

## 2. Mandatory Task → Skill Router

Before editing assets, generating art/audio, writing code, or running QA, **MUST read the matching workspace skill(s) first**:

| Task / Domain | Mandatory Workspace Skill (Read First) | Automated Gate / Validator |
| :--- | :--- | :--- |
| Chroma-key extraction, guided-filter AA matting, `840x990`/`1280x720` atlas packing, root-motion & `hand_track` | `.agents/skills/sprite-matting-and-packing/SKILL.md` | `python tools/audit_asset_hygiene.py --check-edges` + `python tools/audit_live_grounding.py` |
| 2K lossless PNG character keyframes, Gemini Omni 1.2 Flash loops/cutscenes, `0.00px` continuity, `ItemTargetAnimation` | `.agents/skills/character-and-cutscene-gen/SKILL.md` | Stage A + Stage B `1:1` 1080p composite audit |
| `*_1080p.png` scene edits, NPC world-scale lock, Occupied-First layering, `*_fg_*.png` occluders, `*_bg.ogv` ambient video | `.agents/skills/scene-and-background-art/SKILL.md` | `python tools/audit_scene_masks.py` |
| ElevenLabs `eleven_v4` VO casting, Rhubarb lip-sync, mouth curves, zero `Look`/`Use` overlap, dialogue docs | `.agents/skills/voice-and-dialogue-sync/SKILL.md` | `python tools/auto_sync_dialogue.py` + `build_dialogue_script_doc.py` |
| GDScript OOP/SRP architecture, 450/700-line caps, actor/cutscene/UI interfaces, BC7/VRAM hygiene, `--check-only` | `.agents/skills/godot-architecture/SKILL.md` | `Godot --headless --script <file> --check-only` |
| 4-stage Visual QA (Stages A–D), native `1920x1080` Vulkan `--qa-capture`, ChatGPT Pro (`gpt-6.1-terra`) PASS gate, living docs, GitHub PRs | `.agents/skills/visual-qa-and-pr-gate/SKILL.md` | `audit_asset_hygiene.py` + `audit_scene_masks.py` + `audit_live_grounding.py` + `audit_agent_config.py` + Stage D `PASS` |

---

## 3. Core Non-Negotiable Production Invariants

These baseline rules apply to **every** turn and **every** worker without exception:

1. **Credentials & Security:** NEVER hardcode, print, or commit API keys. Always load `GEMINI_API_KEY`, `ELEVENLABS_API_KEY`, `OPENAI_API_KEY`, and `FAL_KEY` via `tools/game_pipeline.py:load_*_key()`.
2. **Real Isolated Omni Character Animation + Mandatory Sub-Pixel Shoe Re-Grounding (ALL Stationary Idles, Loops & Transition Clips!):** ALL characters and creatures MUST be real isolated chroma-key (`#00FF00` default; `#0044FF` for green wardrobes) **Gemini Omni 1.2 Flash** clips — NEVER fake character motion with procedural warp/wobble shaders or alpha-fade characters in thin air. **EVERY TIME ANY character frame or locomotion/transition script is generated, edited, or re-extracted**, MUST run `tools/reground_actor_clips.py` (constant studio-camera sub-pixel premultiplied affine transform — NEVER per-frame `cy = feet_y - nh` or integer `cx` bbox cropping; unimodal dual-shoe spatial-NCC + $C^2$ knee-to-ankle pin via `tools/stationary_foot_lock.py` / `--batch-stationary-actor` on ALL stationary clips `idle_*`/`talk_*` — NEVER whitened phase-correlation across two separated shoes; lower-sole-band FFT `cum_u` calibration on loops AND `--mode transition` `cum_px` calibration on ALL moving transitions `walk_start`, `turn_to_walk`, `walk_turn`, `walk_stop_L/R` — NEVER hand-guessed smoothstep speeds with `sprite.position = Vector2.ZERO`!) paired with `OmniActor.gd` / `ProjectedShadow2D.gd` fractional sub-pixel residual rendering (`walk_subpixel_offset` & `transition_subpixel_offset`) AND pass `python tools/audit_live_grounding.py` (every-frame `0..N-1` dual-shoe stationary audit `<= 0.75 px`, transition idle-seam audit `<= 1.00 px`, AND live 60 FPS video idle + locomotion check) for `0.00 px` foot-slide and zero `60 Hz` sawtooth stutter.
3. **Direct 2K Lossless PNG Keyframes Only:** NEVER delegate character or prop keyframes to `.jpg`-compressing subagents (`image-generator`). Always generate keyframes directly in Python via `gemini-3-pro-image` (`2K` PNG) or `Seedream 5.5` (`2K` PNG) anchored to tracked `docs/reference_art/char_*.png`.
4. **Silky Guided-Filter Edges & Real Frame-Animated Foreground Plants (NO Wavy Wall/Foreground Shaders!):** Extract character `.mp4`s via `game_pipeline.chroma_key_and_despill()` preserving `1..254` AA alpha (`MinNZ_A <= 3`, `HaloDelta <= +12`, `AA/Perim >= 6.0`, `GreenSpill <= 20`), premultiplied Lanczos, `840x990` actors, and `1280x720` world cutscenes. NEVER use cheap wavy UV shaders on creeping wall vines, potted plants, or close foreground flowers/leaves, and NEVER slide a plant cutout over a static painted copy on a wall: build a clean plant-free wall/floor base from `layer_00.png` and animate foreground/wall plants as **real frame-animated sprite atlases** via locked-tripod video (`Veo 3.1` / `Seedance`) + alpha-preserving dense optical-flow RGBA transfer. Reserve a gentle distance-calibrated UV wind shader (`<= 0.9 px`) **strictly** for the separated building-free distant background vegetation layer ONLY. Alisa is a smart, resourceful, unadorned European 10-year-old (NEVER cutesy anime eyes, NEVER makeup/heavy eyeliner, NEVER a frozen statue with flapping clothes).
5. **Pristine Layered Base & Strict Whitelist for `*_bg.ogv`:** NEVER bake animated characters into `*_bg.ogv`, and NEVER leave blemishes by erasing moving props from `orig` when `Seedream 5.5` `layer_00.png` already has a clean sky/background plate. Start from `layer_00` + pixel-locked grounded foreground architecture, enforce seamless looping, and freeze solid foreground structures 100%.
6. **Voice, Lip-Sync & Zero `Look`/`Use` Overlaps:** Use ONLY `CANONICAL_VOICES` (`eleven_v4`), 100% Rhubarb coverage, distinct `Look` vs `Use` and stowed-inventory VO lines, and steady native playback FPS (NEVER pump or jitter `OmniActor._advance_lipsync_clock` / `StoryboardBase.step_lipsync_clock`).
7. **Godot Modularity & VRAM Hygiene:** Keep `Main.gd` thin; enforce 450 soft / 700 hard line caps on `.gd`/`.py` modules (excluding static data tables like `GameData.gd`); enforce BC7 (`compress/mode=2`) + `mipmaps/generate=true` on all non-mask textures; call `audio.set_muted(true, false)` and skip persisted display overrides in `--qa-capture`.
8. **Hard Four-Stage QA Gate & Branch-First PRs:** NEVER show un-audited previews or open a PR before native `1920x1080` live Vulkan Stage D returns a **`VERDICT: PASS`** via ChatGPT Connected App (`Antigravity Game QA`, `tools/chatgpt_oauth.py`, `gpt-6.1-terra`, `reasoning_effort="medium"`) and all automated audits pass (`ASSET_HYGIENE_PASS`, `MASK_AUDIT_PASS`, `AGENT_CONFIG_PASS`). Update living docs per commit (`docs/ART_AND_DESIGN_BIBLE.md`, `docs/DIALOGUE_SCRIPT.md`, `tools/README.md`, `docs/reference_art/`) and open a comprehensive 5-section PR via `gh pr create` instead of pushing directly to protected `main`.
9. **ChatGPT Connected App Quota Sharing & Heavy-Usage Confirmation:** Route ALL visual/text QA audits strictly through the registered **ChatGPT Connected App** (`Antigravity Game QA`, `tools/chatgpt_oauth.py` -> `~/.config/antigravity_game_qa_chatgpt_oauth.json`, `POST /v1/responses` with `store=false, stream=true`, default `gpt-6.1-terra`, `allow_api_fallback=False` — \$0 OpenAI API spend, zero Codex CLI). Reserve paid `OPENAI_API_KEY` credits **strictly for image models** (`gpt-image-2.6-sunburst`), which are unavailable via Connected App quota sharing. **ALWAYS confirm with the user first** (stating expected call count and estimated cost) before launching any heavy paid usage (OpenAI image edits/generations, multi-clip Gemini Omni / Seedream / fal.ai / ElevenLabs batches, or any run expected to spend > ~\$0.50).

---

## 4. Living Reference Documents

- **Art, Character, Scene & Mechanics Bible:** `docs/ART_AND_DESIGN_BIBLE.md` (with immutable versioned style-anchor ledger in `docs/STYLE_ANCHOR_HISTORY.md` — NEVER overwrite anchor versions; always point guides to the latest approved versioned file)
- **Full 12-Character Dossiers (Bios, Lore, Voice & Relationships):** `docs/CHARACTER_DOSSIERS.md`
- **Complete Dialogue Script & Voice Direction:** `docs/DIALOGUE_SCRIPT.md` + `godot_project/assets/audio/vo_manifest.json`
- **Tools Inventory:** `tools/README.md`
