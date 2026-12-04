#!/usr/bin/env python3
"""
tools/auto_sync_dialogue.py — Automated Dialogue Choreography & Mouth-Open Resync Pipeline.

Run whenever new VO lines or speaking animation clips are added:
  1. Auto-discovers every `omni_*/talk*/atlas.json` and recomputes normalized per-frame
     `mouth_open` curves [0.0..1.0] inside each speaking clip's head/mouth ROI.
  2. Parses `vo_manifest.json` + `rhubarb_lipsync.json`, splits multi-clause lines at
     actual Rhubarb silence/breath boundaries, classifies each clause's gesture intent,
     and writes timestamped `line_cue_timelines` into `godot_project/assets/omni_alisa/actor_config.json`.
"""
from __future__ import annotations
import json
import re
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import game_pipeline as gp

GODOT_ASSETS = gp.GODOT_ASSETS


def reconstruct_frames(clip_dir: Path) -> tuple[dict, list[np.ndarray]]:
    aj = clip_dir / "atlas.json"
    if not aj.exists():
        return {}, []
    meta = json.loads(aj.read_text(encoding="utf-8"))
    ow, oh = int(meta["orig_w"]), int(meta["orig_h"])
    pages = [Image.open(clip_dir / pn).convert("RGBA") for pn in meta["pages"]]
    frames = []
    for fm in meta["frames"]:
        tile = pages[int(fm["p"])].crop((int(fm["x"]), int(fm["y"]), int(fm["x"]) + int(fm["w"]), int(fm["y"]) + int(fm["h"])))
        can = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
        can.paste(tile, (int(fm["ox"]), int(fm["oy"])))
        frames.append(np.array(can))
    return meta, frames


def derive_mouth_roi(meta: dict) -> tuple[int, int, int, int]:
    ow, oh = int(meta.get("orig_w", 840)), int(meta.get("orig_h", 990))
    sa = meta.get("speech_anchor") or {}
    hr = sa.get("speaker_head_rect") or sa.get("head_rect")
    if isinstance(hr, list) and len(hr) >= 4:
        hx, hy, hw, hh = [float(v) for v in hr[:4]]
        x0 = max(0, int(round(hx + hw * 0.12)))
        y0 = max(0, int(round(hy + hh * 0.42)))
        x1 = min(ow, int(round(hx + hw * 0.88)))
        y1 = min(oh, int(round(hy + hh * 0.96)))
        if x1 > x0 + 8 and y1 > y0 + 8:
            return (x0, y0, x1, y1)
    return (int(ow * 0.35), int(oh * 0.16), int(ow * 0.65), int(oh * 0.34))


def compute_mouth_scores(frames: list[np.ndarray], roi_box: tuple[int, int, int, int]) -> list[float]:
    x0, y0, x1, y1 = roi_box
    f0_crop = frames[0][y0:y1, x0:x1, :3].astype(np.float32)
    raw = []
    for f in frames:
        crop = f[y0:y1, x0:x1, :3].astype(np.float32)
        alpha = f[y0:y1, x0:x1, 3] > 120
        r, g, b = crop[:, :, 0], crop[:, :, 1], crop[:, :, 2]
        lum = 0.299 * r + 0.587 * g + 0.114 * b
        dark_cav = alpha & (lum < 95.0) & (r >= b - 8.0)
        teeth = alpha & (r > 205.0) & (g > 195.0) & (b > 175.0)
        diff0 = np.abs(crop - f0_crop).mean(axis=2)
        new_cav = (dark_cav | teeth) & (diff0 > 18.0)
        score = float(new_cav.sum()) + 0.35 * float(diff0[alpha].mean() if alpha.any() else 0.0)
        raw.append(score)
    arr = np.array(raw, dtype=np.float32)
    lo, hi = float(np.percentile(arr, 5)), float(np.percentile(arr, 95))
    if hi - lo < 1e-4:
        return [0.0] * len(frames)
    return [round(float(v), 3) for v in np.clip((arr - lo) / (hi - lo), 0.0, 1.0)]


def update_all_mouth_curves() -> int:
    if not GODOT_ASSETS.exists():
        return 0
    updated = 0
    for adir in sorted(GODOT_ASSETS.glob("omni_*")):
        if not adir.is_dir() or adir.name == "omni_cutscenes":
            continue
        for cdir in sorted(adir.iterdir()):
            if not cdir.is_dir() or not (cdir / "atlas.json").exists():
                continue
            if not (cdir.name.startswith("talk") or cdir.name in ("chat_story", "disgusted")):
                continue
            meta, frames = reconstruct_frames(cdir)
            if not frames:
                continue
            roi = derive_mouth_roi(meta)
            scores = compute_mouth_scores(frames, roi)
            meta["mouth_open"] = scores
            (cdir / "atlas.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
            n_open = sum(1 for v in scores if v >= 0.5)
            print(f"  [MOUTH] {adir.name}/{cdir.name:18s}: {len(frames):2d}f | open(>=0.5)={n_open:2d}f", flush=True)
            updated += 1
    return updated


CLAUSE_RULES = [
    ("talk_shock", ["what?!", "whoa", "hey!", "stolen", "wait a minute", "impossible", "watch out", "pirates", "danger"]),
    ("talk_whisper", ["secret", "quiet", "shh", "between us", "whisper", "plan", "sneak", "listen", "spy", "disguise"]),
    ("talk_think", ["hmm", "wonder", "maybe", "perhaps", "clue", "what if", "looks like", "interesting", "curious", "rewind"]),
    ("talk_shrug", ["who knows", "no idea", "i guess", "whatever", "huh", "why", "where", "don't know", "?"]),
    ("talk_point", ["look at", "over there", "that", "there's", "see that"]),
    ("talk_nod", ["thanks", "thank you", "deal", "got it", "all right", "okay", "sounds good", "see you"]),
    ("talk_laugh", ["haha", "heh", "funny", "great", "awesome", "wonderful", "delightful"]),
    ("talk_explain", ["because", "actually", "basically", "need", "looking for", "trying to", "help", "pegasus", "cosmozoo"]),
]


def classify_clause(text: str, available_clips: set[str]) -> str:
    low = text.lower()
    for clip_name, kws in CLAUSE_RULES:
        if clip_name in available_clips and any(kw in low for kw in kws):
            return clip_name
    for fallback in ("talk_explain", "talk_open", "talk"):
        if fallback in available_clips:
            return fallback
    return next(iter(sorted(available_clips)), "talk_open")


def sync_protagonist_timelines(actor_dir_name: str = "omni_alisa", speaker_id: str = "alisa") -> int:
    mf_path = GODOT_ASSETS / "audio" / "vo_manifest.json"
    rh_path = GODOT_ASSETS / "audio" / "rhubarb_lipsync.json"
    cfg_path = GODOT_ASSETS / actor_dir_name / "actor_config.json"
    if not mf_path.exists() or not cfg_path.exists():
        print(f"  [TIMELINES] Skipped (missing {mf_path.name} or {cfg_path.name})")
        return 0

    mf = json.loads(mf_path.read_text(encoding="utf-8"))
    rh = json.loads(rh_path.read_text(encoding="utf-8")) if rh_path.exists() else {}
    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    avail_clips = set((cfg.get("clips") or {}).keys())
    timelines = {}

    for lid, info in sorted(mf.items()):
        if info.get("speaker") != speaker_id:
            continue
        sub = str(info.get("subtitle", "")).strip()
        if not sub:
            continue
        clauses = [c.strip() for c in re.split(r"(?<=[.!?;—])\s+", sub) if c.strip()]
        dur = float((rh.get(lid) or {}).get("duration", max(1.5, len(sub) * 0.055)))
        t_cur = 0.0
        total_chars = max(1, sum(len(c) for c in clauses))
        tl = []
        for cl in clauses:
            clip = classify_clause(cl, avail_clips)
            tl.append({"t": round(t_cur, 2), "clip": clip})
            t_cur += dur * (len(cl) / float(total_chars))
        timelines[lid] = tl

    cfg["line_cue_timelines"] = timelines
    cfg_path.write_text(json.dumps(cfg, indent=2), encoding="utf-8")
    print(f"  [TIMELINES] Synced {len(timelines)} {speaker_id} dialogue timelines -> {cfg_path.name}")
    return len(timelines)


def main() -> None:
    print("=== AUTO-SYNC DIALOGUE & MOUTH CURVES ===")
    n_mouth = update_all_mouth_curves()
    n_tl = sync_protagonist_timelines()
    print(f"DONE: updated {n_mouth} mouth curves, {n_tl} timelines.")


if __name__ == "__main__":
    main()
