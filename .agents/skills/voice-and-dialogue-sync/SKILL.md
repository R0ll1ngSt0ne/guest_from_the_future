---
name: voice-and-dialogue-sync
description: >-
  Generate ElevenLabs eleven_v4 dialogue VO, run Rhubarb lip-sync, update
  auto_sync_dialogue mouth curves, enforce zero Look/Use VO overlaps, and sync
  vo_manifest.json and docs/DIALOGUE_SCRIPT.md. MUST read before adding, editing,
  or re-voicing any dialogue or audio line.
---

# Voice Acting, Rhubarb Lip-Sync & Dialogue Script Sync

Use this runbook whenever adding, editing, re-voicing, or wiring spoken dialogue or ambient NPC foley.

## 1. Canonical Voices & TTS Generation
- Use **ONLY** `CANONICAL_VOICES` defined in `tools/game_pipeline.py` (ElevenLabs `eleven_v4`, `mp3_44100_128`). NEVER guess or invent voice IDs.
- Read `ELEVENLABS_API_KEY` exclusively via `game_pipeline.load_elevenlabs_key()` (never hardcode, print, or commit keys).
- Keep ElevenLabs parallel requests conservative (`max_workers <= 2` with exponential backoff) to avoid HTTP 429 rate limits.
- If the game supports alternate voice sets (e.g., Default + Classic/Alternate), generate **all** configured variants together in the same batch so live voice switching never hits a missing line.

## 2. Zero `Look` vs `Use` & Stowed Inventory Overlap Rule
- Every interactive hotspot and every stowed inventory item MUST have **distinct** observation (`Look`) and usage (`Use`) VO lines.
- **NEVER** reuse an observation (`Look`) line as a `Use` reaction, and **NEVER** reuse a world-placement line for a stowed inventory item.
- Keep observation lines punchy, character-authentic, and consistent with the character's animation choreography (e.g., never yell loudly right before acting stealthy).
- Run a programmatic overlap check confirming `0` overlapping line IDs and `0` missing `.mp3` files across game scripts and audio folders.

## 3. Rhubarb Lip-Sync & Atlas Mouth Curves
- Every spoken VO line MUST have 100% Rhubarb viseme coverage in `godot_project/assets/audio/rhubarb_lipsync.json` generated via `rhubarb.exe` (`-f json -r phonetic -d <transcript.txt>`).
- After updating ANY speaking NPC or character sprite atlas (or changing line text/timings), run:
  ```powershell
  python tools/auto_sync_dialogue.py
  ```
- **Steady Playback FPS (ZERO Runtime Jitter):** NEVER dynamically pump or jitter speech animation FPS (`OmniActor._advance_lipsync_clock` / `StoryboardBase.step_lipsync_clock`). Maintain steady real-time native framerate with gentle pause easing on silence (`"X"`).

## 4. Frame-Exact Ambient NPC Foley
- Lock ambient NPC SFX (murmurs, laughs, footsteps, prop taps) **1:1 to exact verified animation frame indices** — NEVER use blind random timers.

## 5. Mandatory Manifest & Living Script Sync (Per Commit)
- Every spoken line by EVERY character MUST be preserved in `godot_project/assets/audio/vo_manifest.json` using the exact schema expected by `AudioDirector.gd` (top-level dict keyed by `line_id` containing `subtitle`, `tts_text` with `[emotion/inflection]` tags, `speaker`, `voice_id`, `model`, `voice_settings`, `emotion`, and `duration`).
- Whenever adding, editing, or re-voicing any line, regenerate `docs/DIALOGUE_SCRIPT.md` before committing:
  ```powershell
  python tools/build_dialogue_script_doc.py
  ```
- Run Godot `--headless --path godot_project --import --quit` after adding `.mp3` files.
- Ensure `--qa-capture` always calls `audio.set_muted(true, false)` so `user://settings.cfg` never persists `muted=true`.
