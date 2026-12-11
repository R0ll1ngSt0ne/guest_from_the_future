"""Reusable CPU-parallel (FamilyRoomPC fr-run friendly) Sprite Matting, Denoising, Sub-Pixel Alignment & BC7 Packing Tool.

Strictly obeys .agents/skills/sprite-matting-and-packing/SKILL.md:
  - Extracts from raw un-keyed .mp4 via ffmpeg
  - Uses game_pipeline.chroma_key_and_despill() preserving continuous 1..254 guided-filter AA edges (zero binary cutoff!)
  - Motion-gated 5-frame temporal bilateral denoiser (cyclic for loop=True, clamped for loop=False) + flat-paint smoothing
  - Constant studio-camera sub-pixel premultiplied bicubic affine transform (ZERO per-frame bbox cropping!)
  - Exact 0.00px Frame-0 registration to a reference 840x990 PNG (e.g. idle_calm[0])
  - Bottom-18% planted-shoe FFT lock on stationary clips (optional left-half lock for single-foot toe-tap!)
  - Single-page <=4096x4096 atlas packing + speech_anchor metadata via game_pipeline.pack_clip_atlas()

Usage:
  python tools/pack_actor_clips_batch.py --manifest jobs.json
"""
from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))
import game_pipeline as gp  # noqa: E402
import reground_actor_clips as rg  # noqa: E402


def temporal_and_flat_denoise(frames: list[np.ndarray], loop: bool = True) -> list[np.ndarray]:
    """Motion-gated 5-frame temporal bilateral denoiser + gentle flat-paint smoothing (alpha 100% untouched!)."""
    n = len(frames)
    if n < 3:
        return frames
    rgb_stack = [f[:, :, :3].astype(np.float32) for f in frames]
    a_stack = [f[:, :, 3] for f in frames]
    sigma_diff = 9.5
    hard_cut = 17.0
    inv_2s2 = 1.0 / (2.0 * sigma_diff * sigma_diff)
    t_weights = {-2: 0.45, -1: 0.80, 0: 1.0, 1: 0.80, 2: 0.45}

    out_frames: list[np.ndarray] = []
    for k in range(n):
        base_rgb = rgb_stack[k]
        base_a = a_stack[k]
        acc = base_rgb.copy()
        wsum = np.ones((base_rgb.shape[0], base_rgb.shape[1]), dtype=np.float32)
        for off, tw in t_weights.items():
            if off == 0:
                continue
            j = (k + off) % n if loop else max(0, min(n - 1, k + off))
            if j == k:
                continue
            nbr_rgb = rgb_stack[j]
            nbr_a = a_stack[j]
            diff = np.mean(np.abs(nbr_rgb - base_rgb), axis=2)
            a_ok = (base_a > 220) & (nbr_a > 220) & (diff < hard_cut)
            w = np.where(a_ok, tw * np.exp(-(diff * diff) * inv_2s2), 0.0).astype(np.float32)
            acc += nbr_rgb * w[:, :, None]
            wsum += w
        den = acc / np.maximum(wsum[:, :, None], 1e-4)

        # Gentle spatial flat-paint smoothing ONLY on interior flat regions (grad < 12, a > 235)
        luma = 0.299 * den[:, :, 0] + 0.587 * den[:, :, 1] + 0.114 * den[:, :, 2]
        gx = np.abs(ndimage.sobel(luma, axis=1)) / 8.0
        gy = np.abs(ndimage.sobel(luma, axis=0)) / 8.0
        grad = np.hypot(gx, gy)
        flat_mask = (base_a > 235) & (grad < 12.0)
        if flat_mask.any():
            for c in range(3):
                sm = ndimage.gaussian_filter(den[:, :, c], sigma=0.75)
                den[:, :, c] = np.where(flat_mask, den[:, :, c] * 0.65 + sm * 0.35, den[:, :, c])

        res = np.empty_like(frames[k])
        res[:, :, :3] = np.clip(np.round(den), 0, 255).astype(np.uint8)
        res[:, :, 3] = base_a
        out_frames.append(res)
    return out_frames


def measure_rgba_anchor(rgba: np.ndarray) -> tuple[float, float, float, float]:
    """Return (top, bot, height, shoe_cx) for an RGBA sprite."""
    yy, xx = np.where(rgba[:, :, 3] > 60)
    top, bot = float(yy.min()), float(yy.max())
    h = bot - top + 1.0
    sy0 = bot - h * 0.12
    shoe_xs = xx[yy >= sy0]
    shoe_cx = float(np.median(shoe_xs)) if shoe_xs.size else float(np.median(xx))
    return top, bot, h, shoe_cx


def lock_planted_feet_fft(
    placed: list[np.ndarray],
    x_slice: tuple[int, int] | None = None,
    max_shift_px: float = 12.0,
) -> list[np.ndarray]:
    """Sub-pixel FFT lock on bottom-18% planted shoes against Frame 0 (supports left-only slice for toe-tap!)."""
    if len(placed) < 2:
        return placed
    ref = placed[0]
    ref_top, ref_bot, ref_h, _ = measure_rgba_anchor(ref)
    y0 = max(0, int(ref_bot - ref_h * 0.18))
    y1 = min(rg.CH, int(ref_bot + 14))
    x0 = 0 if x_slice is None else max(0, x_slice[0])
    x1 = rg.CW if x_slice is None else min(rg.CW, x_slice[1])

    def foot_patch(im: np.ndarray) -> np.ndarray:
        sub = im[y0:y1, x0:x1]
        a = sub[:, :, 3].astype(np.float32) / 255.0
        luma = (0.299 * sub[:, :, 0] + 0.587 * sub[:, :, 1] + 0.114 * sub[:, :, 2]) / 255.0
        return (a * (0.45 + 0.55 * luma)).astype(np.float32)

    p0 = foot_patch(ref)
    out = [ref]
    max_d = 0.0
    for k in range(1, len(placed)):
        pk = foot_patch(placed[k])
        dx, dy = gp.phase_shift_subpixel(pk, p0)
        # _phase_corr_subpixel(ref, cur) returns shift to move cur -> ref (verify sign: if cur is right of ref, dx < 0)
        if abs(dx) > max_shift_px or abs(dy) > max_shift_px:
            dx, dy = 0.0, 0.0
        max_d = max(max_d, abs(dx), abs(dy))
        out.append(rg.premult_shift_rgba(placed[k], dx, dy))
    print(f"    [FFT Foot Lock] max corrected drift = {max_d:.2f}px (x={x0}..{x1}, y={y0}..{y1})", flush=True)
    return out


def matte_one(args_tuple: tuple[int, Path, str]) -> tuple[int, np.ndarray]:
    idx, fpath, key_color = args_tuple
    rgb = np.array(Image.open(fpath).convert("RGB"))
    return idx, gp.chroma_key_and_despill(rgb, key_color=key_color)


def process_clip(job: dict, max_workers: int) -> dict:
    t0 = time.time()
    name = job["name"]
    mp4_path = Path(job["mp4"])
    out_dir = Path(job["out_dir"])
    key_color = job.get("key_color", "green")
    start_f = int(job.get("start_frame", 0))
    end_f = int(job.get("end_frame", -1))  # inclusive; -1 means all
    step_f = int(job.get("step", 1))
    loop = bool(job.get("loop", True))
    lock_feet = bool(job.get("lock_feet", True))
    lock_feet_x = job.get("lock_feet_x", None)  # optional [x0, x1]
    ref_rgba_path = job.get("ref_rgba_840", None)
    target_h = float(job.get("target_h", 840.0))
    target_feet_y = float(job.get("target_feet_y", 936.0))
    target_shoe_cx = float(job.get("target_shoe_cx", 434.0))
    # Explicit fixed affine override (when matching idle_calm[0] or tablet_hold directly!)
    force_scale = job.get("force_scale", None)
    force_src_cx = job.get("force_src_cx", None)
    force_src_feet_y = job.get("force_src_feet_y", None)

    print(f"\n[{name}] Extracting from {mp4_path.name} (frames {start_f}..{end_f}, step={step_f}, loop={loop})...", flush=True)
    with tempfile.TemporaryDirectory() as td:
        tdir = Path(td)
        cmd = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(mp4_path), str(tdir / "raw_%04d.png")]
        subprocess.run(cmd, check=True)
        raw_files = sorted(tdir.glob("raw_*.png"))
        total_raw = len(raw_files)
        last_idx = (total_raw - 1) if end_f < 0 else min(total_raw - 1, end_f)
        target_frames = int(job.get("target_frames", 0))
        if target_frames >= 2 and (last_idx - start_f + 1) > target_frames:
            idxs = [int(round(start_f + i * (last_idx - start_f) / float(target_frames - 1))) for i in range(target_frames)]
            sel_files = [raw_files[i] for i in idxs]
        else:
            sel_files = [raw_files[i] for i in range(start_f, last_idx + 1, step_f)]
        print(f"  Selected {len(sel_files)} / {total_raw} raw frames; matting on {max_workers} workers...", flush=True)

        matted_map: dict[int, np.ndarray] = {}
        with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as ex:
            for idx, m in ex.map(matte_one, [(i, p, key_color) for i, p in enumerate(sel_files)]):
                matted_map[idx] = m
        matted = [matted_map[i] for i in range(len(sel_files))]

    # Temporal + flat-paint denoiser BEFORE affine warp (maximizes crispness on 720p source!)
    matted = temporal_and_flat_denoise(matted, loop=loop)

    # Compute ONE constant studio-camera affine anchored to Frame 0 matching target_h / target_feet_y / target_shoe_cx
    if force_scale is not None and force_src_cx is not None and force_src_feet_y is not None:
        scale = float(force_scale)
        src_cx = float(force_src_cx)
        src_feet_y = float(force_src_feet_y)
    else:
        _, f0_bot, f0_h, f0_scx = measure_rgba_anchor(matted[0])
        scale = target_h / max(1.0, f0_h)
        src_cx = f0_scx
        src_feet_y = f0_bot

    shift_x = target_shoe_cx - (rg.CW * 0.5)
    shift_y = target_feet_y - rg.FEET_Y

    def place_one(m: np.ndarray) -> np.ndarray:
        return rg.premult_affine_place(m, scale, src_cx, src_feet_y, shift_x=shift_x, shift_y=shift_y)

    with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as ex:
        placed = list(ex.map(place_one, matted))

    # Optional exact Frame-0 sub-pixel polish against reference 840x990 PNG (e.g. idle_calm[0]!)
    if ref_rgba_path and Path(ref_rgba_path).exists():
        ref_im = np.array(Image.open(ref_rgba_path).convert("RGBA"))
        r_top, r_bot, r_h, r_scx = measure_rgba_anchor(ref_im)
        c_top, c_bot, c_h, c_scx = measure_rgba_anchor(placed[0])
        # Compute fine bottom-18% FFT alignment between placed[0] and ref_im
        y0 = max(0, int(r_bot - r_h * 0.18))
        y1 = min(rg.CH, int(r_bot + 12))
        p_ref = ref_im[y0:y1, :, 3].astype(np.float32) / 255.0
        p_cur = placed[0][y0:y1, :, 3].astype(np.float32) / 255.0
        fdx, fdy = gp.phase_shift_subpixel(p_cur, p_ref)
        if abs(fdx) <= 10.0 and abs(fdy) <= 10.0:
            print(f"  [Ref F0 Lock] applying constant shift ({fdx:+.2f}, {fdy:+.2f})px -> idle_calm[0]", flush=True)
            with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as ex:
                placed = list(ex.map(lambda im: rg.premult_shift_rgba(im, fdx, fdy), placed))

    if lock_feet:
        xs = (int(lock_feet_x[0]), int(lock_feet_x[1])) if lock_feet_x else None
        placed = lock_planted_feet_fft(placed, x_slice=xs)

    # Save temp PNGs and pack into <=4096x4096 atlas via game_pipeline.pack_clip_atlas()
    out_dir.mkdir(parents=True, exist_ok=True)
    # Remove any old atlas pages / loose PNGs cleanly (preserve root_motion json if any!)
    for old in list(out_dir.glob("atlas_*.png")) + list(out_dir.glob("f_*.png")):
        old.unlink()
    for i, arr in enumerate(placed):
        Image.fromarray(arr, "RGBA").save(out_dir / f"f_{i:03d}.png")

    gp.GODOT_ASSETS = out_dir.resolve().parent
    atlas_meta = gp.pack_clip_atlas(out_dir.resolve(), max_page=4096)
    # Remove loose f_*.png immediately per sprite-matting-and-packing SKILL.md!
    for fpng in out_dir.glob("f_*.png"):
        fpng.unlink()

    # Check final Frame 0 anchor metrics
    f0_top, f0_bot, f0_h, f0_scx = measure_rgba_anchor(placed[0])
    dt = time.time() - t0
    print(
        f"  [{name}] PACKED {len(placed)} frames -> {len(atlas_meta.get('pages', []))} page(s) in {dt:.1f}s "
        f"(F0: top={f0_top:.0f}, bot={f0_bot:.0f}, h={f0_h:.0f}, shoe_cx={f0_scx:.1f})",
        flush=True,
    )
    return {"name": name, "frames": len(placed), "pages": atlas_meta.get("pages", []), "sec": round(dt, 1)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", required=True, help="JSON file containing list of clip jobs")
    ap.add_argument("--workers", type=int, default=int(os.environ.get("FR_MAX_WORKERS", "8")))
    args = ap.parse_args()
    jobs = json.loads(Path(args.manifest).read_text(encoding="utf-8"))
    results = []
    for job in jobs:
        results.append(process_clip(job, max(1, min(12, args.workers))))
    print("\n=== ALL CLIPS PACKED ===", flush=True)
    for r in results:
        print(f"  {r['name']:24s}: {r['frames']:3d}f -> {r['pages']} ({r['sec']}s)", flush=True)


if __name__ == "__main__":
    main()
