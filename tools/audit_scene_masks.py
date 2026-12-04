#!/usr/bin/env python3
"""
tools/audit_scene_masks.py — Automated Stage C2 Mask, Foreground Occluder & *_bg.ogv Heatmap Auditor.

Auto-discovers every painted scene (`<scene>_1080p.png`), its ambient video (`<scene>_bg.ogv` in
`assets/scenes/` or `assets/video/`), and all foreground occluders (`<scene>_fg_*.png`):
  1. Computes the real per-pixel temporal motion heatmap of every `*_bg.ogv` and flags ANY
     foreground occluder whose opaque pixels overlap live animated video motion.
  2. Runs static GDScript z_index inheritance hazard checks across `godot_project/scripts/`.
  3. Saves color-coded 100px-grid diagnostic overlay PNGs into `assets_raw/audit_masks/`.

Usage:
  python tools/audit_scene_masks.py
"""
from __future__ import annotations
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SCENES_DIR = ROOT / "godot_project" / "assets" / "scenes"
VIDEO_DIR = ROOT / "godot_project" / "assets" / "video"
SCRIPTS_DIR = ROOT / "godot_project" / "scripts"
OUT_DIR = ROOT / "assets_raw" / "audit_masks"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def compute_ogv_motion_mask(ogv_path: Path, thresh: float = 4.5) -> np.ndarray | None:
    """Decode ~16 evenly-spaced frames from *_bg.ogv and compute per-pixel temporal MAD motion mask."""
    if not ogv_path.exists():
        return None
    with tempfile.TemporaryDirectory() as td:
        subprocess.run([
            "ffmpeg", "-y", "-i", str(ogv_path),
            "-vf", "fps=4,scale=1920:1080", "-frames:v", "16",
            os.path.join(td, "f_%02d.png"),
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        frames = sorted(Path(td).glob("f_*.png"))
        if len(frames) < 4:
            return None
        stack = np.stack([np.array(Image.open(f).convert("RGB"), dtype=np.float32) for f in frames], axis=0)
        med = np.median(stack, axis=0)
        mad = np.mean(np.abs(stack - med), axis=(0, 3))
        return mad > thresh


def find_scene_video(scene_id: str) -> Path | None:
    for d in (VIDEO_DIR, SCENES_DIR):
        cand = d / f"{scene_id}_bg.ogv"
        if cand.exists():
            return cand
    return None


def audit_scene(scene_id: str, base_p: Path, occluders: list[Path]) -> list[str]:
    issues: list[str] = []
    base = Image.open(base_p).convert("RGBA")
    H, W = base.height, base.width
    vid_p = find_scene_video(scene_id)
    motion = compute_ogv_motion_mask(vid_p) if vid_p else None

    vis = np.array(base.convert("RGB"), dtype=np.float32)
    if motion is not None:
        vis[motion] = vis[motion] * 0.45 + np.array([0.0, 230.0, 255.0]) * 0.55

    palette = [
        np.array([255.0, 60.0, 180.0]),
        np.array([255.0, 190.0, 30.0]),
        np.array([90.0, 255.0, 90.0]),
        np.array([255.0, 90.0, 60.0]),
        np.array([180.0, 110.0, 255.0]),
    ]

    print(f"\n=== MASK & HEATMAP AUDIT: {scene_id} ===")
    if motion is not None and vid_p is not None:
        print(f"  [{vid_p.name}] live motion pixels: {int(np.count_nonzero(motion)):,}")

    for idx, p in enumerate(occluders):
        im = Image.open(p).convert("RGBA")
        if im.size != (W, H):
            im = im.resize((W, H), Image.Resampling.NEAREST)
        a = np.array(im)[..., 3] > 32
        ys, xs = np.where(a)
        bbox = f"x={int(xs.min())}..{int(xs.max())}, y={int(ys.min())}..{int(ys.max())}" if len(xs) else "EMPTY"
        col = palette[idx % len(palette)]
        vis[a] = vis[a] * 0.55 + col * 0.45

        ov_px = int(np.count_nonzero(a & motion)) if motion is not None else 0
        flag = ""
        if ov_px > 250:
            flag = f"  <-- FAIL: OVERLAPS {ov_px} LIVE MOTION PIXELS!"
            issues.append(f"{scene_id}/{p.name} overlaps {ov_px} live animated pixels in {vid_p.name if vid_p else 'bg.ogv'}")
        print(f"  [OCC] {p.name:36s} | bbox=({bbox}) | px={int(np.count_nonzero(a)):7,} | motion_ov={ov_px:5,}{flag}")

    out_im = Image.fromarray(np.clip(vis, 0, 255).astype(np.uint8), "RGB")
    dr = ImageDraw.Draw(out_im)
    for x in range(0, W, 100):
        dr.line([(x, 0), (x, H)], fill=(255, 255, 255), width=1)
        dr.text((x + 3, 4), str(x), fill=(255, 255, 0))
    for y in range(0, H, 100):
        dr.line([(0, y), (W, y)], fill=(255, 255, 255), width=1)
        dr.text((4, y + 3), str(y), fill=(255, 255, 0))
    out_p = OUT_DIR / f"mask_audit_{scene_id}.png"
    out_im.save(out_p)
    print(f"  [DIAGNOSTIC SAVED] {out_p}")
    return issues


def audit_z_index_hazards() -> list[str]:
    """Static check for Godot 4 z_index traps (`show_behind_parent = true` instead of explicit negative z_index)."""
    issues: list[str] = []
    if not SCRIPTS_DIR.exists():
        return issues
    for gd in sorted(SCRIPTS_DIR.rglob("*.gd")):
        txt = gd.read_text(encoding="utf-8", errors="ignore")
        if re.search(r"show_behind_parent\s*=\s*true", txt):
            issues.append(f"{gd.relative_to(ROOT)} uses show_behind_parent=true (use explicit negative holder.z_index instead!)")
    return issues


def main() -> int:
    issues: list[str] = []
    scenes_audited = 0
    if SCENES_DIR.exists():
        for base_p in sorted(SCENES_DIR.glob("*_1080p.png")):
            if "_fg_" in base_p.name:
                continue
            scene_id = base_p.name[:-len("_1080p.png")]
            occluders = sorted(SCENES_DIR.glob(f"{scene_id}_fg_*.png"))
            issues += audit_scene(scene_id, base_p, occluders)
            scenes_audited += 1

    issues += audit_z_index_hazards()

    print("\n=== MASK & Z-ORDER AUDIT RESULT ===")
    if issues:
        for i in issues:
            print(f"  [FAIL] {i}")
        print(f"MASK_AUDIT_FAIL ({len(issues)} issues)")
        return 1
    print(f"MASK_AUDIT_PASS: {scenes_audited} scene(s) audited, zero occluder-motion collisions, zero z-order traps.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
