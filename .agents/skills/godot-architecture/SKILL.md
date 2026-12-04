---
name: godot-architecture
description: >-
  Follow Godot 4.7.2 OOP/SRP modular architecture, 450/700-line script caps,
  shared actor/storyboard/cutscene/UI interfaces, BC7/VRAM memory hygiene, and
  GDScript --check-only verification. MUST read before writing or refactoring
  any .gd script or Python pipeline module.
---

# Godot 4.7.2 OOP Architecture, Contracts & Performance

Use this runbook whenever writing, extending, or refactoring `godot_project/scripts/*.gd` or `tools/*.py`.

## 1. Single-Responsibility Principle (SRP) & Modular Composition
- **`Main.gd`** MUST remain a **thin top-level orchestrator** (scene tree bootstrap, scene switching, main loop delegation, input routing). NEVER bloat `Main.gd` with cutscene timelines, puzzle trees, modal builders, or QA capture harnesses.
- Keep domains separated into focused, composable classes communicating via signals and typed interfaces:
  - **World / Scene FX:** `SceneFxBuilder.gd` (lights, flames, ambient particles, props).
  - **UI & Overlays:** `GameOverlays.gd`, `TopMenuDrawer.gd` (auto-hiding top pull-out bar), `SettingsModal.gd`, `DisplaySettingsManager.gd` (fullscreen + resolution presets), `SaveLoadManager.gd`, `SaveLoadModal.gd` (illustrated thumbnail save/load ledger), inventory drawer, speech balloons, dialogue choices, radial action wheel, custom cursor.
  - **Story, Cutscenes & Input:** `StoryController.gd`, `CutsceneDirector.gd`, per-scene cutscene helpers, `KeyboardNavController.gd`, `KeyboardItemCursor.gd` (keyboard pouch browse + WASD held-item virtual cursor).
  - **Actors & Ambient NPCs:** `OmniActor.gd`, `StoryboardBase.gd`, and one dedicated file per ambient NPC storyboard.
  - **Automated Visual QA Harness:** `QaCaptureRunner.gd` + `QaCaptureUiSuite.gd` (isolated `--qa-capture` runner).

## 2. File-Size Caps & Cleanliness
- **Soft Target:** `<= 450` lines per `.gd` script or `.py` module.
- **Hard Refactor Ceiling:** **`700` lines** (excluding pure static data tables like `GameData.gd`). Before adding features to any file approaching 600 lines, extract a cohesive collaborator class first.
- **One Primary `class_name` Per File:** Never pack unrelated inner classes into a single monolithic `.gd` file.
- **Zero Dead Legacy Code:** Delete superseded legacy scripts immediately once replaced.

## 3. Standardized Cross-Scene & Cross-Character Contracts
- **Perspective-Calibrated Walkbox & NPC Scaling:** Every scene definition in `GameData.gd` MUST store its calibrated `horizon_y`, `ref_y`, `ref_px_per_m`, and `CANONICAL_HEIGHT_M` reference so actor walkbox `scale` at any `foot_y` is derived mathematically (`px_per_m(y) = ref_px_per_m * (y - horizon_y) / (ref_y - horizon_y)`) rather than hand-guessed magic scales.
- **Speech Anchors:** Every speaking character MUST implement `get_speech_anchor_screen() -> Dictionary` backed by auto-computed `atlas.json["speech_anchor"]` (including `allow_hidden=true` obstacle support when a rig is swapped for a world-space cutscene sprite). ZERO scene-specific pixel magic numbers in `Main.gd`.
- **Hand-Tracked Prop Carry:** Pickup/placement actions (`interact_grab`, `interact_place_low`) read `atlas.json["hand_track"]` via `OmniActor.get_current_hand_world_pos()` + `StoryboardBase.play_carried_prop_action()` so world props stay visible until grasped, follow the hand, and vanish only when stowed.
- **Standardized Item-on-Target Animations:** Register every `"<item_id>-><target_hotspot_id>"` sequence in `GameData.ITEM_TARGET_ANIMATIONS` and play it through `CutsceneDirector.play_item_target_animation()` reading alignment, FPS, frame count, and trigger frame dynamically from `atlas.json`.
- **Steady Lip-Sync Clock:** NEVER modify `OmniActor._advance_lipsync_clock` or `StoryboardBase.step_lipsync_clock` to dynamically pump or jitter speech FPS.
- **Unobstructed Auto-Hiding HUD & Safe Display Persistence:** Use auto-hiding pull-out drawers for top navigation and inventory; guard display/save persistence in `--qa-capture` mode (`not ("--qa-capture" in OS.get_cmdline_user_args())`) so automated QA stays `1920x1080` borderless, muted without persisting, and isolated from real `user://saves/`.

## 4. Assets, Compression, Shaders & Memory Hygiene
- **Hardware BC7 + Mipmaps:** All `atlas_*.png.import` and non-mask game textures require `compress/mode=2` and `mipmaps/generate=true`. Skip mipmaps ONLY on exact pixel-lookup masks (`mask_*.png`) and hardware cursors (`hw_*.png`).
- **Scaled Sprite Filtering:** Every scaled `Sprite2D` must use `CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`.
- **Dynamic Memory Hygiene:** Preserve LRU clip eviction in `OmniActor.gd` and scene/cutscene atlas eviction in `StoryboardBase.gd` / `Main.gd`.

## 5. Verification Commands (Windows PowerShell 5.1)
- Always chain commands with `;` (never `&&`).
- After adding new `class_name` scripts, run `--headless --path godot_project --import --quit` once to register them, then run `--check-only` on every edited `.gd` file:
  ```powershell
  & "<Godot_v4.7.2-stable_win64_console.exe>" --headless --path godot_project --script res://scripts/<File>.gd --check-only
  ```
- Verify zero credentials are hardcoded or printed anywhere in scripts or logs.
