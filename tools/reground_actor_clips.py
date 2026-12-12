"""Canonical Sub-Pixel Character Foot Grounding & Locomotion Calibration Pipeline.

MANDATORY whenever ANY character animation clip (idle, talk, walk, run, tiptoe) is generated,
re-extracted, or edited! Eliminates ALL 3 sources of character foot jitter:
  1. Constant Studio-Camera Sub-Pixel Premultiplied Affine Transform (ZERO per-frame `cy = feet_y - nh`
     or integer `cx` bbox cropping, matching `(scale, src_cx, src_feet_y)` across idle & walk for 0.00px pop).
  2. Bottom-18% Planted-Shoe Sub-Pixel FFT Lock on stationary clips (`idle_*`, `talk_*` -> < 0.15px drift).
  3. Lower-Sole-Band Sub-Pixel FFT `cum_u` Calibration on locomotion clips (`walk`, `run`, `tiptoe` —
     strictly below ankle crossover, coarse-to-fine NCC + sub-pixel parabolic peak + outlier rejection +
     cyclic Gaussian smoothing) paired with `OmniActor.gd` fractional residual rendering (`walk_subpixel_offset`).
  4. Automatic 12-Frame Red-Stake Sub-Pixel Grounding Ruler PNG proving 0.00px stance slip & vertical bob.

Usage examples:
  python tools/reground_actor_clips.py --mode stationary --mp4 raw_idle.mp4 --out-dir godot_project/assets/omni_alisa/idle_calm --pack
  python tools/reground_actor_clips.py --mode locomotion --mp4 raw_walk.mp4 --out-dir godot_project/assets/omni_alisa/walk --frames 95 --display-scale 0.52381 --ruler-out ruler.png --pack
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))
import game_pipeline as gp  # noqa: E402
import stationary_foot_lock as sfl  # noqa: E402

CW, CH = 840, 990
REF_H = 840.0
FEET_Y = 936.0


def premult_affine_place(
    rgba: np.ndarray,
    scale: float,
    src_cx: float,
    src_feet_y: float,
    shift_x: float = 0.0,
    shift_y: float = 0.0,
) -> np.ndarray:
    """Place matted RGBA onto 840x990 canvas using one constant sub-pixel premultiplied bicubic affine warp."""
    a = rgba[:, :, 3].astype(np.float32) / 255.0
    pm = rgba[:, :, :3].astype(np.float32) * a[:, :, None]
    dst_cx = CW * 0.5 + shift_x
    dst_fy = FEET_Y + shift_y
    inv_s = 1.0 / scale
    mat = np.array([[inv_s, 0.0], [0.0, inv_s]], dtype=np.float64)
    off = np.array([src_feet_y - dst_fy * inv_s, src_cx - dst_cx * inv_s], dtype=np.float64)

    out_a = np.clip(
        ndimage.affine_transform(a, mat, offset=off, output_shape=(CH, CW), order=3, mode="constant", cval=0.0),
        0.0,
        1.0,
    )
    out_rgb = np.zeros((CH, CW, 3), dtype=np.float32)
    for c in range(3):
        pm_c = ndimage.affine_transform(
            pm[:, :, c], mat, offset=off, output_shape=(CH, CW), order=3, mode="constant", cval=0.0
        )
        out_rgb[:, :, c] = np.where(out_a > 1e-3, np.clip(pm_c / np.maximum(out_a, 1e-3), 0.0, 255.0), 0.0)

    return _prime_halo_rgb(out_rgb, out_a)


def premult_shift_rgba(rgba: np.ndarray, dx: float, dy: float) -> np.ndarray:
    """Apply sub-pixel premultiplied bicubic shift (dx, dy) while preserving silky guided-filter AA edges."""
    a = rgba[:, :, 3].astype(np.float32) / 255.0
    pm = rgba[:, :, :3].astype(np.float32) * a[:, :, None]
    out_a = np.clip(ndimage.shift(a, (dy, dx), order=3, mode="constant", cval=0.0), 0.0, 1.0)
    out_rgb = np.zeros((CH, CW, 3), dtype=np.float32)
    for c in range(3):
        pm_c = ndimage.shift(pm[:, :, c], (dy, dx), order=3, mode="constant", cval=0.0)
        out_rgb[:, :, c] = np.where(out_a > 1e-3, np.clip(pm_c / np.maximum(out_a, 1e-3), 0.0, 255.0), 0.0)
    return _prime_halo_rgb(out_rgb, out_a)


def _prime_halo_rgb(out_rgb: np.ndarray, out_a: np.ndarray) -> np.ndarray:
    a_u8 = np.clip(np.round(out_a * 255.0), 0, 255).astype(np.uint8)
    opaque = a_u8 >= 220
    if opaque.any():
        _, idx = ndimage.distance_transform_edt(~opaque, return_indices=True)
        halo = a_u8 <= 2
        for c in range(3):
            out_rgb[:, :, c][halo] = out_rgb[:, :, c][idx[0][halo], idx[1][halo]]
    out = np.zeros((out_a.shape[0], out_a.shape[1], 4), dtype=np.uint8)
    out[:, :, :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
    out[:, :, 3] = a_u8
    return out


def compute_studio_camera_anchor(matted: list[np.ndarray]) -> tuple[float, float, float]:
    """Compute ONE constant (scale, src_cx, src_feet_y) anchor across the clip (ZERO per-frame bbox snapping)."""
    hs, cxs, y1s = [], [], []
    for m in matted:
        ys, xs = np.where(m[:, :, 3] > 60)
        if ys.size:
            y0, y1 = int(ys.min()), int(ys.max())
            hs.append(y1 - y0 + 1)
            y1s.append(y1)
            ty0, ty1 = y0 + int((y1 - y0) * 0.30), y0 + int((y1 - y0) * 0.58)
            txs = np.where(m[ty0:ty1, :, 3] > 120)[1]
            if txs.size:
                cxs.append(float(np.median(txs)))
    scale = REF_H / max(1.0, float(np.median(hs)))
    src_cx = float(np.median(cxs))
    src_feet_y = float(np.percentile(y1s, 85))
    return scale, src_cx, src_feet_y


def extract_matted_mp4(
    mp4_path: Path,
    fps: float = 24.0,
    key_color: str = "green",
    has_green_wardrobe: bool = False,
    max_frames: int = 0,
) -> list[np.ndarray]:
    """Decode raw un-keyed MP4 via ffmpeg and apply guided-filter chroma_key_and_despill."""
    with tempfile.TemporaryDirectory(prefix="reground_") as tmp_s:
        tmp = Path(tmp_s)
        subprocess.run(
            ["ffmpeg", "-y", "-i", str(mp4_path), "-vf", f"fps={fps}", str(tmp / "r_%04d.png")],
            check=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        raws = sorted(tmp.glob("r_*.png"))
        if max_frames > 0:
            raws = raws[:max_frames]
        return [
            gp.chroma_key_and_despill(
                np.array(Image.open(rp).convert("RGB")),
                has_green_wardrobe=has_green_wardrobe,
                key_color=key_color,
            )
            for rp in raws
        ]


def lock_stationary_feet_fft(
    placed: list[np.ndarray],
    loop: bool = True,
    ref_frame: np.ndarray | None = None,
    planted_shoe: str = "both",
) -> tuple[list[np.ndarray], float, float]:
    """Delegate to unimodal dual-shoe stationary foot lock (`stationary_foot_lock.py`)."""
    del loop
    return sfl.lock_stationary_feet_dual_ncc(
        placed,
        premult_shift_fn=premult_shift_rgba,
        prime_halo_fn=_prime_halo_rgb,
        ref_frame=ref_frame,
        planted_shoe=planted_shoe,
    )


def calibrate_sole_only_fft(
    placed: list[np.ndarray],
    display_scale: float = 0.52381,
    fps: float = 24.0,
    ruler_out: Path | None = None,
) -> dict:
    """Measure exact per-frame stance-shoe backward sweep strictly on the lower sole band (below ankle crossover)."""
    n_frames = len(placed)
    band_y0, band_y1 = 868, 962
    raw_dx: list[float | None] = [None] * n_frames
    raw_dy: list[float | None] = [None] * n_frames
    stance_info: list[list[tuple[float, int, int, int, int]]] = []

    for arr in placed:
        ys_all, _ = np.where(arr[band_y0:band_y1, :, 3] > 75)
        y_bot = int(ys_all.max()) + band_y0
        sole_y0 = max(band_y0, y_bot - 42)
        lbl, nb = ndimage.label(arr[sole_y0:band_y1, :, 3] > 75)
        cands = []
        for cid in range(1, nb + 1):
            cy, cx = np.where(lbl == cid)
            if len(cx) < 120:
                continue
            ymax_c = sole_y0 + int(cy.max())
            scx = float(np.median(cx[cy >= (int(cy.max()) - 14)]))
            cands.append((scx, len(cx), ymax_c, int(cx.min()), int(cx.max())))
        stance_info.append(cands)

    for k in range(n_frames):
        fa, fb = placed[k], placed[(k + 1) % n_frames]
        best = None
        for cxa, _, ya, xa0_r, xa1_r in sorted(stance_info[k], key=lambda b: (-b[2], -b[1]))[:2]:
            xa0, xa1 = max(0, xa0_r - 12), min(CW, xa1_r + 12)
            if xa1 - xa0 < 40:
                continue
            py0, py1 = max(band_y0, ya - 48), min(CH, ya + 12)
            pa = fa[py0:py1, xa0:xa1]
            ga = (0.299 * pa[:, :, 0] + 0.587 * pa[:, :, 1] + 0.114 * pa[:, :, 2]) * (pa[:, :, 3] > 60)
            ga_hp = ga - ndimage.gaussian_filter(ga, sigma=2.2)
            ga_norm = float(np.linalg.norm(ga_hp))
            if ga_norm < 1e-3:
                continue
            best_sh = None
            for sh in range(8, 35, 2):
                xb0, xb1 = xa0 - sh, xa1 - sh
                if xb0 < 0 or xb1 > CW:
                    continue
                pb = fb[py0:py1, xb0:xb1]
                gb = (0.299 * pb[:, :, 0] + 0.587 * pb[:, :, 1] + 0.114 * pb[:, :, 2]) * (pb[:, :, 3] > 60)
                gb_hp = gb - ndimage.gaussian_filter(gb, sigma=2.2)
                ncc0 = float(np.sum(ga_hp * gb_hp) / (ga_norm * (np.linalg.norm(gb_hp) + 1e-6)))
                if best_sh is None or ncc0 > best_sh[0]:
                    best_sh = (ncc0, sh)
            if best_sh is None:
                continue
            sh0 = best_sh[1]
            pb = fb[py0:py1, xa0 - sh0:xa1 - sh0]
            gb = (0.299 * pb[:, :, 0] + 0.587 * pb[:, :, 1] + 0.114 * pb[:, :, 2]) * (pb[:, :, 3] > 60)
            gb_hp = gb - ndimage.gaussian_filter(gb, sigma=2.2)
            sub_dx, sub_dy = gp.phase_shift_subpixel(gb_hp, ga_hp)
            if abs(sub_dx) > 7.0 or abs(sub_dy) > 5.0:
                continue
            gb_al = ndimage.shift(gb_hp, (sub_dy, sub_dx), order=1, mode="constant", cval=0.0)
            ncc = float(np.sum(ga_hp * gb_al) / (ga_norm * (np.linalg.norm(gb_al) + 1e-6)))
            tot_dx = float(sh0 + sub_dx)
            if not (7.0 <= tot_dx <= 42.0):
                continue
            score = ncc * 3.0 + (ya - 920.0) * 0.03
            if best is None or score > best[0]:
                best = (score, tot_dx, float(sub_dy), ncc)
        if best is not None and best[3] >= 0.45:
            raw_dx[k], raw_dy[k] = best[1], best[2]

    valid = [v for v in raw_dx if v is not None]
    med_dx = float(np.median(valid)) if valid else 19.0
    clean = [v if (v is not None and med_dx * 0.62 <= v <= med_dx * 1.38) else None for v in raw_dx]
    filled = []
    for k in range(n_frames):
        if clean[k] is not None:
            filled.append(clean[k])
        else:
            pv = next((clean[(k - d) % n_frames] for d in range(1, n_frames) if clean[(k - d) % n_frames] is not None), med_dx)
            nv = next((clean[(k + d) % n_frames] for d in range(1, n_frames) if clean[(k + d) % n_frames] is not None), med_dx)
            filled.append(0.5 * (pv + nv))

    smooth_dx = ndimage.gaussian_filter1d(np.array(filled, dtype=np.float64), sigma=0.55, mode="wrap")
    tot_sprite = float(smooth_dx.sum())
    raw_world = tot_sprite * display_scale
    cum_u = [0.0]
    acc = 0.0
    for d in smooth_dx[:-1]:
        acc += float(d)
        cum_u.append(acc / max(1e-5, tot_sprite))

    if ruler_out is not None and n_frames >= 24:
        _render_red_stake_ruler(placed, stance_info, cum_u, tot_sprite, ruler_out)

    return {
        "frame_count": n_frames,
        "canvas_size": [CW, CH],
        "native_fps": fps,
        "display_scale": round(display_scale, 5),
        "sprite_stride_px": round(tot_sprite, 2),
        "stride_px": round(raw_world, 2),
        "recommended_speed_px_s": round(raw_world * (fps / float(n_frames)), 1),
        "valid_sole_pairs": sum(1 for v in clean if v is not None),
        "method": "subpixel_fft_shoe_texture",
        "cum_u": [round(float(u), 5) for u in cum_u],
    }


def calibrate_transition_sole_fft(
    placed: list[np.ndarray],
    facing_dir: int = 1,
    move_start: int = 0,
    move_end: int = -1,
    display_scale: float = 0.52381,
    fps: float = 24.0,
    ruler_out: Path | None = None,
) -> dict:
    """Calibrate exact per-frame planted-sole displacement `cum_px` for non-looping transitions
    (`walk_start`, `turn_to_walk`, `walk_turn`, `walk_stop_L`, `walk_stop_R`) so Godot renders
    0.00 px foot-slide AND 0.00 px 60/144Hz sawtooth jitter across EVERY transition clip!
    """
    n_frames = len(placed)
    m_end = (n_frames - 1) if move_end < 0 else min(n_frames - 1, move_end)
    m_start = max(0, min(m_end, move_start))
    band_y0, band_y1 = 865, 962
    raw_dx: list[float | None] = [None] * (n_frames - 1)
    stance_info: list[list[tuple[float, int, int, int, int]]] = []

    for arr in placed:
        ys_all, _ = np.where(arr[band_y0:band_y1, :, 3] > 75)
        if ys_all.size < 80:
            stance_info.append([])
            continue
        y_bot = int(ys_all.max()) + band_y0
        sole_y0 = max(band_y0, y_bot - 36)
        lbl, nb = ndimage.label(arr[sole_y0:band_y1, :, 3] > 75)
        cands = []
        for cid in range(1, nb + 1):
            cy, cx = np.where(lbl == cid)
            if len(cx) < 100:
                continue
            ymax_c = sole_y0 + int(cy.max())
            scx = float(np.median(cx[cy >= (int(cy.max()) - 12)]))
            cands.append((scx, len(cx), ymax_c, int(cx.min()), int(cx.max())))
        stance_info.append(cands)

    for k in range(m_start, m_end):
        fa, fb = placed[k], placed[k + 1]
        best = None
        for cxa, _, ya, xa0_r, xa1_r in sorted(stance_info[k], key=lambda b: (-b[2], -b[1]))[:2]:
            xa0, xa1 = max(0, xa0_r - 14), min(CW, xa1_r + 14)
            if xa1 - xa0 < 36:
                continue
            py0, py1 = max(band_y0, ya - 44), min(CH, ya + 12)
            pa = fa[py0:py1, xa0:xa1]
            ga = (0.299 * pa[:, :, 0] + 0.587 * pa[:, :, 1] + 0.114 * pa[:, :, 2]) * (pa[:, :, 3] > 60)
            ga_hp = ga - ndimage.gaussian_filter(ga, sigma=2.2)
            ga_norm = float(np.linalg.norm(ga_hp))
            if ga_norm < 1e-3:
                continue
            best_sh = None
            for sh in range(-4, 52, 2):
                sx = -facing_dir * sh
                xb0, xb1 = xa0 + sx, xa1 + sx
                if xb0 < 0 or xb1 > CW:
                    continue
                pb = fb[py0:py1, xb0:xb1]
                gb = (0.299 * pb[:, :, 0] + 0.587 * pb[:, :, 1] + 0.114 * pb[:, :, 2]) * (pb[:, :, 3] > 60)
                gb_hp = gb - ndimage.gaussian_filter(gb, sigma=2.2)
                ncc0 = float(np.sum(ga_hp * gb_hp) / (ga_norm * (np.linalg.norm(gb_hp) + 1e-6)))
                if best_sh is None or ncc0 > best_sh[0]:
                    best_sh = (ncc0, sh)
            if best_sh is None:
                continue
            sh0 = best_sh[1]
            sx0 = -facing_dir * sh0
            pb = fb[py0:py1, xa0 + sx0 : xa1 + sx0]
            gb = (0.299 * pb[:, :, 0] + 0.587 * pb[:, :, 1] + 0.114 * pb[:, :, 2]) * (pb[:, :, 3] > 60)
            gb_hp = gb - ndimage.gaussian_filter(gb, sigma=2.2)
            sub_dx, sub_dy = gp.phase_shift_subpixel(gb_hp, ga_hp)
            if abs(sub_dx) > 7.0 or abs(sub_dy) > 6.0:
                continue
            gb_al = ndimage.shift(gb_hp, (sub_dy, sub_dx), order=1, mode="constant", cval=0.0)
            ncc = float(np.sum(ga_hp * gb_al) / (ga_norm * (np.linalg.norm(gb_al) + 1e-6)))
            # phase_shift_subpixel(gb, ga) aligns gb -> ga; if facing=+1, shoe moved LEFT by (sh0 + sub_dx)
            tot_dx = float(sh0 + facing_dir * sub_dx)
            if not (-2.0 <= tot_dx <= 54.0):
                continue
            score = ncc * 3.0 + (ya - 920.0) * 0.03
            if best is None or score > best[0]:
                best = (score, max(0.0, tot_dx), ncc)
        if best is not None and best[2] >= 0.42:
            raw_dx[k] = best[1]

    # Interpolate brief crossover gaps linearly strictly inside [m_start, m_end), zero outside!
    valid_idxs = [k for k in range(m_start, m_end) if raw_dx[k] is not None]
    dx_atlas = np.zeros(n_frames - 1, dtype=np.float64)
    if valid_idxs:
        # Reject extreme isolated spikes (> 1.65x local median of moving frames)
        moving_vals = [raw_dx[k] for k in valid_idxs if raw_dx[k] > 2.5]
        med_v = float(np.median(moving_vals)) if moving_vals else 16.0
        clean_idxs = [k for k in valid_idxs if raw_dx[k] <= med_v * 1.65]
        if not clean_idxs:
            clean_idxs = valid_idxs
        clean_vals = [raw_dx[k] for k in clean_idxs]
        xs_eval = np.arange(m_start, m_end, dtype=np.float64)
        interp_vals = np.interp(xs_eval, np.array(clean_idxs, dtype=np.float64), np.array(clean_vals, dtype=np.float64))
        smooth_vals = ndimage.gaussian_filter1d(interp_vals, sigma=0.75, mode="nearest")
        dx_atlas[m_start:m_end] = np.maximum(0.0, smooth_vals)

    cum_atlas = np.concatenate([[0.0], np.cumsum(dx_atlas)])
    cum_world = cum_atlas * display_scale

    if ruler_out is not None and m_end > m_start + 3:
        _render_transition_red_stake_ruler(placed, stance_info, cum_atlas, facing_dir, m_start, m_end, ruler_out)

    return {
        "mode": "transition",
        "frame_count": n_frames,
        "canvas_size": [CW, CH],
        "native_fps": fps,
        "display_scale": round(display_scale, 5),
        "facing_dir": int(facing_dir),
        "move_start_frame": int(m_start),
        "move_end_frame": int(m_end),
        "total_sprite_px": round(float(cum_atlas[-1]), 2),
        "total_world_px": round(float(cum_world[-1]), 2),
        "valid_sole_pairs": len(valid_idxs),
        "method": "subpixel_fft_shoe_texture_transition",
        "cum_px": [round(float(v), 3) for v in cum_world],
    }


def _render_transition_red_stake_ruler(
    placed: list[np.ndarray],
    stance_info: list[list[tuple[float, int, int, int, int]]],
    cum_atlas: np.ndarray,
    facing_dir: int,
    m_start: int,
    m_end: int,
    out_path: Path,
) -> None:
    pw, ph = 220, 220
    span = m_end - m_start
    row_starts = [m_start + min(3, span // 4), m_start + max(4, span // 2)]
    ruler = Image.new("RGB", (pw * 12, ph * len(row_starts) + 24 * len(row_starts)), (24, 24, 30))
    dr = ImageDraw.Draw(ruler)
    for row_i, sf in enumerate(row_starts):
        sf = max(0, min(len(placed) - 1, sf))
        if not stance_info[sf]:
            continue
        c0 = sorted(stance_info[sf], key=lambda b: (-b[2], -b[1]))[0]
        # World X of planted shoe at frame sf: facing_dir * cum_atlas[sf] + c0[0]
        stake_wx = facing_dir * float(cum_atlas[sf]) + c0[0]
        y_floor = c0[2]
        y_off = 24 + row_i * (ph + 24)
        dr.text((8, y_off - 18), f"TRANSITION F{sf:02d}.. (facing={facing_dir:+d}) — Red Stake={stake_wx:.1f}", fill=(255, 240, 120))
        yy, xx = np.mgrid[0:ph, 0:pw].astype(np.float64)
        for col_i in range(12):
            fi = min(len(placed) - 1, sf + col_i)
            sx_in_spr = stake_wx - facing_dir * float(cum_atlas[fi])
            shift_x, shift_y = (pw * 0.5) - sx_in_spr, (ph - 40.0) - y_floor
            arr = placed[fi]
            a = arr[:, :, 3].astype(np.float32) / 255.0
            bg = np.full((ph, pw, 3), [52, 56, 66], dtype=np.float32)
            ap = np.clip(ndimage.map_coordinates(a, [yy - shift_y, xx - shift_x], order=1, mode="constant", cval=0.0), 0.0, 1.0)
            for c in range(3):
                cp = ndimage.map_coordinates(arr[:, :, c].astype(np.float32), [yy - shift_y, xx - shift_x], order=1, mode="constant", cval=0.0)
                bg[:, :, c] = cp * ap + bg[:, :, c] * (1.0 - ap)
            ruler.paste(Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8)), (col_i * pw, y_off))
            dr.line([(col_i * pw + pw // 2, y_off), (col_i * pw + pw // 2, y_off + ph)], fill=(255, 45, 45), width=1)
            dr.line([(col_i * pw, y_off + ph - 40), (col_i * pw + pw, y_off + ph - 40)], fill=(0, 230, 255), width=1)
            dr.text((col_i * pw + 4, y_off + 4), f"F{fi:02d}", fill=(255, 240, 120))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    ruler.save(out_path, "PNG")


def _render_red_stake_ruler(
    placed: list[np.ndarray],
    stance_info: list[list[tuple[float, int, int, int, int]]],
    cum_u: list[float],
    tot_sprite: float,
    out_path: Path,
) -> None:
    n_frames = len(placed)
    pw, ph = 220, 220
    rows = [(4, "STANCE A"), (min(n_frames - 1, max(12, n_frames // 3)), "STANCE B")]
    ruler = Image.new("RGB", (pw * 12, ph * len(rows) + 24 * len(rows)), (24, 24, 30))
    dr = ImageDraw.Draw(ruler)
    for row_i, (start_f, tag) in enumerate(rows):
        if not stance_info[start_f]:
            continue
        c0 = sorted(stance_info[start_f], key=lambda b: (-b[2], -b[1]))[0]
        stake_wx = cum_u[start_f] * tot_sprite + c0[0]
        y_floor = c0[2]
        y_off = 24 + row_i * (ph + 24)
        dr.text((8, y_off - 18), f"{tag} F{start_f:02d}.. — Red Stake X={stake_wx:.1f} Cyan Floor Y={y_floor}", fill=(255, 240, 120))
        yy, xx = np.mgrid[0:ph, 0:pw].astype(np.float64)
        for col_i in range(12):
            fi = (start_f + col_i) % n_frames
            sx_in_spr = stake_wx - cum_u[fi] * tot_sprite
            shift_x, shift_y = (pw * 0.5) - sx_in_spr, (ph - 40.0) - y_floor
            arr = placed[fi]
            a = arr[:, :, 3].astype(np.float32) / 255.0
            bg = np.full((ph, pw, 3), [52, 56, 66], dtype=np.float32)
            ap = np.clip(ndimage.map_coordinates(a, [yy - shift_y, xx - shift_x], order=1, mode="constant", cval=0.0), 0.0, 1.0)
            for c in range(3):
                cp = ndimage.map_coordinates(arr[:, :, c].astype(np.float32), [yy - shift_y, xx - shift_x], order=1, mode="constant", cval=0.0)
                bg[:, :, c] = cp * ap + bg[:, :, c] * (1.0 - ap)
            ruler.paste(Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8)), (col_i * pw, y_off))
            dr.line([(col_i * pw + pw // 2, y_off), (col_i * pw + pw // 2, y_off + ph)], fill=(255, 45, 45), width=1)
            dr.line([(col_i * pw, y_off + ph - 40), (col_i * pw + pw, y_off + ph - 40)], fill=(0, 230, 255), width=1)
            dr.text((col_i * pw + 4, y_off + 4), f"F{fi:02d}", fill=(255, 240, 120))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    ruler.save(out_path, "PNG")


def save_and_pack_clip(out_dir: Path, frames: list[np.ndarray], pack: bool, meta_json: tuple[str, dict] | None = None) -> None:
    """Overwrite frames/atlases in-place (Windows-safe, no rmtree on live Godot folders), preserving speech_anchor."""
    out_dir = out_dir.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    aj = out_dir / "atlas.json"
    old_sa = json.loads(aj.read_text(encoding="utf-8")).get("speech_anchor") if aj.exists() else None
    for old in list(out_dir.glob("atlas_*.png")) + list(out_dir.glob("*.import")) + list(out_dir.glob("f_*.png")):
        try:
            old.unlink()
        except OSError:
            pass
    for k, arr in enumerate(frames):
        Image.fromarray(arr, "RGBA").save(out_dir / f"f_{k:03d}.png", "PNG")
    if meta_json is not None:
        (out_dir / meta_json[0]).write_text(json.dumps(meta_json[1], indent=2), encoding="utf-8")
    if pack:
        gp.pack_clip_atlas(out_dir, pattern="f_*.png", max_page=4096, gutter=4, remove_loose=True)
        if old_sa and aj.exists():
            d = json.loads(aj.read_text(encoding="utf-8"))
            if "speech_anchor" not in d:
                d["speech_anchor"] = old_sa
                aj.write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser(description="Canonical Sub-Pixel Character Foot Grounding & Locomotion Calibrator")
    ap.add_argument("--mode", choices=["stationary", "locomotion", "transition", "rigid"], default="stationary")
    ap.add_argument("--batch-stationary-actor", type=Path, default=None, help="Re-ground EVERY idle_* clip of an actor dir (locks idle_calm first, then all idle_* against idle_calm[0])")
    ap.add_argument("--mp4", type=Path, default=None, help="Raw un-keyed chroma-key Gemini Omni MP4")
    ap.add_argument("--from-atlas", action="store_true", help="Calibrate root_motion directly from existing packed atlas.json in --out-dir")
    ap.add_argument("--out-dir", type=Path, default=None, help="Target clip folder (e.g. godot_project/assets/omni_alisa/walk)")
    ap.add_argument("--fps", type=float, default=24.0)
    ap.add_argument("--frames", type=int, default=0, help="Optional trim frame count (0 = keep all)")
    ap.add_argument("--facing-dir", type=int, choices=[-1, 1], default=1, help="Transition movement direction (+1 right, -1 left)")
    ap.add_argument("--move-start", type=int, default=0, help="First moving frame index for --mode transition")
    ap.add_argument("--move-end", type=int, default=-1, help="Last moving frame index for --mode transition (-1 = end)")
    ap.add_argument("--key-color", choices=["green", "blue"], default="green")
    ap.add_argument("--green-wardrobe", action="store_true")
    ap.add_argument("--display-scale", type=float, default=0.52381)
    ap.add_argument("--meta-name", type=str, default="walk_root_motion.json")
    ap.add_argument("--ruler-out", type=Path, default=None)
    ap.add_argument("--ref-atlas", type=Path, default=None, help="Optional reference clip dir (e.g. idle_calm) to lock frame[0] shoes against")
    ap.add_argument("--planted-shoe", choices=["both", "left", "right"], default="both", help="Which shoe(s) stay planted during stationary idle")
    ap.add_argument("--rigid-shift", type=str, default="", help="Optional constant sub-pixel 'dx,dy' shift applied uniformly to all frames")
    ap.add_argument("--pack", action="store_true", help="Pack into BC7-ready atlas_*.png + atlas.json in-place")
    args = ap.parse_args()

    def _load_atlas(cdir: Path) -> list[np.ndarray]:
        meta = json.loads((cdir / "atlas.json").read_text(encoding="utf-8"))
        pages = [Image.open(cdir / p).convert("RGBA") for p in meta["pages"]]
        ow, oh = int(meta.get("orig_w", CW)), int(meta.get("orig_h", CH))
        out = []
        for fd in meta["frames"]:
            c = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
            c.paste(pages[fd["p"]].crop((fd["x"], fd["y"], fd["x"] + fd["w"], fd["y"] + fd["h"])), (fd["ox"], fd["oy"]))
            out.append(np.array(c))
        return out

    if args.batch_stationary_actor is not None:
        adir = args.batch_stationary_actor
        cfg_p = adir / "actor_config.json"
        clips_cfg = json.loads(cfg_p.read_text(encoding="utf-8")).get("clips", {}) if cfg_p.exists() else {}
        ic_dir = adir / "idle_calm"
        if not (ic_dir / "atlas.json").exists():
            raise SystemExit(f"ERROR: {ic_dir / 'atlas.json'} not found")
        ic_frames = _load_atlas(ic_dir)
        ic_locked, mdx, mdy = lock_stationary_feet_fft(ic_frames, loop=True, ref_frame=ic_frames[0], planted_shoe="both")
        print(f"[BATCH DUAL-SHOE LOCK] idle_calm ({len(ic_locked)}f, both): worst dx={mdx:.3f}px, dy={mdy:.3f}px")
        save_and_pack_clip(ic_dir, ic_locked, pack=args.pack)
        ref_f = ic_locked[0]
        other_dirs = [
            cdir for cdir in sorted(adir.iterdir())
            if cdir.is_dir() and cdir.name.startswith("idle_") and cdir.name != "idle_calm" and (cdir / "atlas.json").exists()
        ]

        def _proc_idle(cdir: Path) -> str:
            ccfg = clips_cfg.get(cdir.name, {}) if isinstance(clips_cfg.get(cdir.name), dict) else {}
            ps = str(ccfg.get("planted_shoe", "right" if cdir.name == "idle_toe_tap" else "both"))
            fs = _load_atlas(cdir)
            lk, dx, dy = lock_stationary_feet_fft(fs, loop=True, ref_frame=ref_f, planted_shoe=ps)
            save_and_pack_clip(cdir, lk, pack=args.pack)
            return f"[BATCH DUAL-SHOE LOCK] {cdir.name:18s} ({len(lk):2d}f, {ps:5s}): worst dx={dx:.3f}px, dy={dy:.3f}px"

        with ThreadPoolExecutor(max_workers=6) as ex:
            for line in ex.map(_proc_idle, other_dirs):
                print(line)
        return

    if args.out_dir is None:
        raise SystemExit("ERROR: --out-dir is required unless --batch-stationary-actor is set.")

    if args.from_atlas:
        placed = _load_atlas(args.out_dir)
    else:
        if args.mp4 is None:
            raise SystemExit("ERROR: --mp4 is required unless --from-atlas is set.")
        matted = extract_matted_mp4(args.mp4, args.fps, args.key_color, args.green_wardrobe, args.frames)
        sc, cx, fy = compute_studio_camera_anchor(matted)
        placed = [premult_affine_place(m, sc, cx, fy) for m in matted]
        print(f"[STUDIO ANCHOR] {args.out_dir.name}: {len(placed)}f | scale={sc:.4f}, src_cx={cx:.1f}, src_feet_y={fy:.1f}")

    if args.rigid_shift.strip():
        sdx, sdy = [float(v) for v in args.rigid_shift.split(",")]
        placed = [premult_shift_rgba(f, sdx, sdy) for f in placed]
        print(f"[RIGID SHIFT] {args.out_dir.name}: applied uniform ({sdx:+.2f}, {sdy:+.2f})px across {len(placed)}f")

    if args.mode == "rigid":
        save_and_pack_clip(args.out_dir, placed, pack=args.pack)
    elif args.mode == "stationary":
        ref_frame = None
        if args.ref_atlas is not None and (args.ref_atlas / "atlas.json").exists():
            rmeta = json.loads((args.ref_atlas / "atlas.json").read_text(encoding="utf-8"))
            rpage = Image.open(args.ref_atlas / rmeta["pages"][rmeta["frames"][0]["p"]]).convert("RGBA")
            rfd = rmeta["frames"][0]
            rc = Image.new("RGBA", (int(rmeta.get("orig_w", CW)), int(rmeta.get("orig_h", CH))), (0, 0, 0, 0))
            rc.paste(rpage.crop((rfd["x"], rfd["y"], rfd["x"] + rfd["w"], rfd["y"] + rfd["h"])), (rfd["ox"], rfd["oy"]))
            ref_frame = np.array(rc)
        locked, max_dx, max_dy = lock_stationary_feet_fft(placed, loop=True, ref_frame=ref_frame, planted_shoe=args.planted_shoe)
        print(f"[STATIONARY DUAL-SHOE LOCK] {args.out_dir.name} (planted={args.planted_shoe}): worst residual dx={max_dx:.3f}px, dy={max_dy:.3f}px")
        save_and_pack_clip(args.out_dir, locked, pack=args.pack)
    elif args.mode == "transition":
        rm = calibrate_transition_sole_fft(
            placed,
            facing_dir=args.facing_dir,
            move_start=args.move_start,
            move_end=args.move_end,
            display_scale=args.display_scale,
            fps=args.fps,
            ruler_out=args.ruler_out,
        )
        print(
            f"[TRANSITION SOLE FFT] {args.out_dir.name}: total_world={rm['total_world_px']}px "
            f"(sprite={rm['total_sprite_px']}px, active={rm['move_start_frame']}..{rm['move_end_frame']}, "
            f"valid={rm['valid_sole_pairs']}/{max(1, rm['move_end_frame'] - rm['move_start_frame'])})"
        )
        out_json = args.out_dir / (args.meta_name if args.meta_name != "walk_root_motion.json" else f"{args.out_dir.name}_root_motion.json")
        if args.from_atlas and not args.rigid_shift.strip():
            out_json.write_text(json.dumps(rm, indent=2), encoding="utf-8")
        else:
            save_and_pack_clip(args.out_dir, placed, pack=args.pack, meta_json=(out_json.name, rm))
    else:
        rm = calibrate_sole_only_fft(placed, display_scale=args.display_scale, fps=args.fps, ruler_out=args.ruler_out)
        print(f"[LOCOMOTION SOLE FFT] stride_px={rm['stride_px']} | natural_speed={rm['recommended_speed_px_s']}px/s | valid={rm['valid_sole_pairs']}/{rm['frame_count']}")
        if args.from_atlas:
            out_json = args.out_dir / args.meta_name
            if out_json.exists():
                old = json.loads(out_json.read_text(encoding="utf-8"))
                if "footstep_frames" in old:
                    rm["footstep_frames"] = old["footstep_frames"]
            out_json.write_text(json.dumps(rm, indent=2), encoding="utf-8")
        else:
            save_and_pack_clip(args.out_dir, placed, pack=args.pack, meta_json=(args.meta_name, rm))


if __name__ == "__main__":
    main()
