# Godot 4.7.2 Reusable Adventure Engine Architecture (`godot_project/`)

This document summarizes the battle-tested 2D point-and-click adventure runtime ported into `guest_from_the_future/godot_project/`, styled natively to **Style A (European Editorial Pen-and-Watercolor Retro-Futurism)**.

## 1. Scene Layer Stack (`Main.gd`)
Strict back-to-front 2.5D compositing order:
1. `bg_layer` (`z=0`): `static_bg` (`*_1080p.png`) + `video_bg` (strict-whitelist `*_bg.ogv`) + optional `cloud_bg` (`shaders/cloud_scroll.gdshader`)
2. `behind_npc_layer` (`z=10`): Behind-counter / behind-window ambient NPCs (`StoryboardBase` subclasses)
3. `prop_layer` (`z=20`): Dynamic pickupable/world props
4. `actor_layer` (`z=40`): `player_root` (`WalkboxHelper.make_soft_ground_shadow()` + `AlisaOmniActor`), mobile NPCs, and world-space `CutsceneSequencer` sprites
5. `fg_occluder_layer` (`z=60`): Transparent foreground occluders (`*_fg_*.png` — railings, tables, archways)
6. `fx_overlay_layer` (`z=70`): `ExitOverlay` (feathered radial hotspot blooms + discovery glints, zero rectangular boxes)
7. `ui_layer` (`CanvasLayer 10`): `TopMenuDrawer`, `SpeechBalloon`, `DialogueChoices`, `SettingsModal`, `SaveLoadModal`

## 2. Character Grounding, Perspective Scaling & Shadows (`scripts/core/WalkboxHelper.gd`)
- **Mathematical Perspective Scaling:** Every scene in `GameData.gd` defines calibrated `horizon_y`, `ref_y`, and `ref_px_per_m` matching `tools/game_pipeline.py:CANONICAL_HEIGHT_M`. `WalkboxHelper.compute_actor_depth_scale(char_id, foot_y, scene_cfg)` enforces exact `px_per_m(y)` projection at every walkbox position.
- **Walkbox Clamping & Wall-Sliding:** `WalkboxHelper.clamp_to_poly()` and `WalkboxHelper.slide_in_poly()` keep boots strictly inside walkable geometry for both mouse click-to-walk and WASD movement.
- **Unified Soft Ground Contact Shadows:** `WalkboxHelper.make_soft_ground_shadow()` generates a deterministic soft-feathered RGBA oval contact shadow scaled uniformly with actor depth (tinted dusty slate-blue `#5A6E82` for sunlit watercolor plates).

## 3. Characters, Lip-Sync & Hand-Tracked Props (`OmniActor.gd`, `StoryboardBase.gd`)
- **`OmniActor.gd`:** Data-driven 24 FPS High-DPI `840x990` actor runtime (`actor_config.json`) with negative-LOD CAS crispness shader (`shaders/crisp_2d_actor.gdshader`), bounded LRU VRAM eviction, sole-contact `cum_u` root motion for `walk`/`run`/`tiptoe`, stride-synchronized 180° turns, weighted multi-idle pool, per-line Rhubarb lip-sync choreography, and live `get_speech_anchor_screen()`.
- **`StoryboardBase.gd`:** Shared base & static utilities for ambient NPC storyboards — threaded atlas preloading, VRAM eviction, steady `step_lipsync_clock`, live screen-space `speech_anchor` projection, and hand-tracked prop carry (`play_carried_prop_action` + `shaders/hand_grip_overlay.gdshader`).

## 4. Cutscenes & Standardized `ITEM_TARGET_ANIMATIONS` (`CutsceneSequencer.gd`)
- Register `"<item_id>-><target_hotspot_id>"` in `GameData.ITEM_TARGET_ANIMATIONS`.
- `CutsceneSequencer.play_item_target_animation()` runs all 4 continuity-locked phases:
  1. Walk/turn to `actor_start`, lock `entry_clip` at `entry_frame` (`0.00px` entry lock).
  2. Play world-space `1280x720` Omni atlas (`play_world_omni_sequence`) or `.ogv` video with frame triggers (`trigger_frame`, `on_frame_tick`).
  3. Snap live `player_rig` onto post-cutscene `F00` in `on_before_reveal` (`0.00px` exit lock) before freeing cutscene sprite & evicting VRAM.
  4. Execute post-cutscene hooks and restore camera focus.

## 5. Dialogue, Audio, Controls, Settings & Saves
- **`SpeechBalloon.gd` & `DialogueChoices.gd`:** Obstacle-aware editorial speech balloons with steady text boxes + live mouth-tracking tails, plus user-selectable `thought_cloud` and `draft_balloon` choice UI.
- **`AudioDirector.gd`:** Dual-deck iMUSE crossfade music (`GameData.MUSIC_THEMES`), ambience loops (`GameData.AMBIENCE_TRACKS`), ElevenLabs VO playback, and hardware-latency-compensated Rhubarb Preston Blair visemes (`A..H, X`).
- **`KeyboardNavController.gd` & `KeyboardItemCursor.gd`:** Full WASD + Shift sprint, Hold-Space hotspot focus, and virtual held-item cursor.
- **`DisplaySettingsManager.gd` & `SaveLoadManager.gd`:** Fullscreen/resolution persistence (`user://settings.cfg`) and 16:9 `384x216` thumbnail saves (`user://saves/`), both strictly guarded in `--qa-capture` mode (`audio.set_muted(true, false)`, `user://saves_qa_temp/`).
