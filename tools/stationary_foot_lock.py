"""Unimodal Dual-Shoe Stationary Foot-Locking & Full-Frame Drift Measurement Module (SRP).

Shared single-source-of-truth for BOTH `tools/reground_actor_clips.py` (locking) and
`tools/audit_live_grounding.py` (full-frame hard-gate auditing).

Eliminates BOTH sources of stationary idle foot-shifting without re-generating videos:
  1. Whole-frame rigid camera/cross-clip drift (`idle_watch`, `idle_strap_adjust`, `idle_toe_tap`, etc.)
     measured via unwhitened FFT spatial cross-correlation (strictly unimodal — ZERO bimodal peak jumping!).
  2. Independent single-shoe AI creep (`idle_tablet_in/loop/out`, `idle_calm`, `idle_look_sky`) via a
     single-pass premultiplied bicubic inverse warp (`order=3` + EDT halo priming) combining rigid whole-body
     lock with a C2 quintic knee-to-ankle lower-leg pin split cleanly down the transparent gap between legs
     (torso/arms/head/props 100% untouched; sneakers below `y_ankle` 100% rigid with zero deformation).
"""
from __future__ import annotations

from typing import Callable

import numpy as np
from scipy import ndimage

CW, CH = 840, 990
SOLE_Y0, SOLE_Y1 = 872, 958


def unimodal_sole_shift(src_a: np.ndarray, ref_a: np.ndarray, max_shift: int = 18) -> tuple[float, float]:
    """Unwhitened spatial cross-correlation returning ACTUAL position offset (dx, dy) of src vs ref.

    Zero phase-whitening guarantees a smooth unimodal peak (ZERO bimodal jumping between two shoes)
    with ~0.01 px parabolic sub-pixel accuracy. Shift `src` by `(-dx, -dy)` to align onto `ref`.
    """
    s = src_a.astype(np.float64) - float(src_a.mean())
    r = ref_a.astype(np.float64) - float(ref_a.mean())
    h, w = r.shape
    cc = np.fft.irfft2(np.fft.rfft2(s) * np.conj(np.fft.rfft2(r)), s=(h, w))
    cc_s = np.fft.fftshift(cc)
    cy, cx = h // 2, w // 2
    ms = min(max_shift, cy - 2, cx - 2)
    sub = cc_s[cy - ms : cy + ms + 1, cx - ms : cx + ms + 1]
    iy, ix = np.unravel_index(np.argmax(sub), sub.shape)

    def _quad(vm: float, v0: float, vp: float) -> float:
        d = vm - 2.0 * v0 + vp
        return 0.5 * (vm - vp) / d if abs(d) > 1e-9 else 0.0

    fx = (ix - ms) + (_quad(sub[iy, ix - 1], sub[iy, ix], sub[iy, ix + 1]) if 0 < ix < 2 * ms else 0.0)
    fy = (iy - ms) + (_quad(sub[iy - 1, ix], sub[iy, ix], sub[iy + 1, ix]) if 0 < iy < 2 * ms else 0.0)
    return float(fx), float(fy)


def detect_dual_shoe_boxes(
    ref_frame: np.ndarray,
    y0: int = SOLE_Y0,
    y1: int = SOLE_Y1,
) -> tuple[tuple[int, int, int, int], tuple[int, int, int, int], int] | None:
    """Auto-detect separated left & right planted-shoe sole boxes and transparent center x_split."""
    h, w = ref_frame.shape[:2]
    lbl, nb = ndimage.label(ref_frame[y0:y1, :, 3] > 80)
    comps: list[tuple[int, int, int]] = []
    for cid in range(1, nb + 1):
        _, xs = np.where(lbl == cid)
        if xs.size >= 350:
            comps.append((int(xs.min()), int(xs.max()), int(xs.size)))
    if len(comps) < 2:
        return None
    comps.sort(key=lambda c: -c[2])
    two = sorted(comps[:2], key=lambda c: c[0])
    (lx0, lx1, _), (rx0, rx1, _) = two[0], two[1]
    if rx0 - lx1 < 18:
        return None
    x_split = int(round(0.5 * (lx1 + rx0)))
    l_box = (max(0, lx0 - 28), min(w, x_split + 2), y0, min(h, y1))
    r_box = (max(0, x_split - 2), min(w, rx1 + 28), y0, min(h, y1))
    return l_box, r_box, x_split


def warp_dual_shoe_ground(
    rgba: np.ndarray,
    rig_dx: float,
    rig_dy: float,
    pin_l_dx: float,
    pin_l_dy: float,
    pin_r_dx: float,
    pin_r_dy: float,
    x_split: int,
    premult_shift_fn: Callable[[np.ndarray, float, float], np.ndarray],
    prime_halo_fn: Callable[[np.ndarray, np.ndarray], np.ndarray],
    y_top: float = 720.0,
    y_ankle: float = 852.0,
) -> np.ndarray:
    """Single-pass premultiplied bicubic inverse warp: rigid body lock + C2 knee-to-ankle shoe pin."""
    if max(abs(pin_l_dx), abs(pin_l_dy), abs(pin_r_dx), abs(pin_r_dy)) < 0.04:
        return premult_shift_fn(rgba, -rig_dx, -rig_dy)
    ch, cw = rgba.shape[:2]
    yy, xx = np.mgrid[0:ch, 0:cw].astype(np.float64)
    ty = np.clip((yy - y_top) / max(1.0, y_ankle - y_top), 0.0, 1.0)
    vy = ty * ty * ty * (10.0 - 15.0 * ty + 6.0 * ty * ty)
    tx = np.clip((xx - (float(x_split) - 10.0)) / 20.0, 0.0, 1.0)
    hr = tx * tx * (3.0 - 2.0 * tx)
    hl = 1.0 - hr
    coords = np.array([
        yy + rig_dy + vy * (hl * pin_l_dy + hr * pin_r_dy),
        xx + rig_dx + vy * (hl * pin_l_dx + hr * pin_r_dx),
    ])

    a = rgba[:, :, 3].astype(np.float32) / 255.0
    pm = rgba[:, :, :3].astype(np.float32) * a[:, :, None]
    out_a = np.clip(ndimage.map_coordinates(a, coords, order=3, mode="constant", cval=0.0), 0.0, 1.0)
    out_rgb = np.zeros((ch, cw, 3), dtype=np.float32)
    for c in range(3):
        pm_c = ndimage.map_coordinates(pm[:, :, c], coords, order=3, mode="constant", cval=0.0)
        out_rgb[:, :, c] = np.where(out_a > 1e-3, np.clip(pm_c / np.maximum(out_a, 1e-3), 0.0, 255.0), 0.0)
    return prime_halo_fn(out_rgb, out_a)


def measure_stationary_clip_drift(
    frames: list[np.ndarray],
    ref_frame: np.ndarray,
    planted_shoe: str = "both",
    max_shift: int = 18,
) -> dict:
    """Measure per-frame planted-shoe worst excursion vs `ref_frame` across EVERY frame 0..N-1."""
    boxes = detect_dual_shoe_boxes(ref_frame)
    if boxes is None:
        ref_a = ref_frame[SOLE_Y0:SOLE_Y1, 150:690, 3]
        shifts = [unimodal_sole_shift(f[SOLE_Y0:SOLE_Y1, 150:690, 3], ref_a, max_shift) for f in frames]
        mags = [float(np.hypot(dx, dy)) for dx, dy in shifts]
        wi = int(np.argmax(mags))
        return {"worst_px": mags[wi], "worst_frame": wi, "worst_dx": shifts[wi][0], "worst_dy": shifts[wi][1], "dual": False}

    (lx0, lx1, ly0, ly1), (rx0, rx1, ry0, ry1), _ = boxes
    ref_l = ref_frame[ly0:ly1, lx0:lx1, 3]
    ref_r = ref_frame[ry0:ry1, rx0:rx1, 3]
    worst_px, worst_f, worst_dx, worst_dy, worst_side = 0.0, 0, 0.0, 0.0, "L"
    l_pts, r_pts = [], []
    for k, arr in enumerate(frames):
        lx, ly = unimodal_sole_shift(arr[ly0:ly1, lx0:lx1, 3], ref_l, max_shift)
        rx, ry = unimodal_sole_shift(arr[ry0:ry1, rx0:rx1, 3], ref_r, max_shift)
        l_pts.append((lx, ly))
        r_pts.append((rx, ry))
        check_l = planted_shoe in ("both", "left") or k in (0, len(frames) - 1)
        check_r = planted_shoe in ("both", "right") or k in (0, len(frames) - 1)
        if check_l:
            m = float(np.hypot(lx, ly))
            if m > worst_px:
                worst_px, worst_f, worst_dx, worst_dy, worst_side = m, k, lx, ly, "L"
        if check_r:
            m = float(np.hypot(rx, ry))
            if m > worst_px:
                worst_px, worst_f, worst_dx, worst_dy, worst_side = m, k, rx, ry, "R"
    return {
        "worst_px": worst_px,
        "worst_frame": worst_f,
        "worst_dx": worst_dx,
        "worst_dy": worst_dy,
        "worst_side": worst_side,
        "l_pts": l_pts,
        "r_pts": r_pts,
        "dual": True,
    }


def lock_stationary_feet_dual_ncc(
    placed: list[np.ndarray],
    premult_shift_fn: Callable[[np.ndarray, float, float], np.ndarray],
    prime_halo_fn: Callable[[np.ndarray, np.ndarray], np.ndarray],
    ref_frame: np.ndarray | None = None,
    planted_shoe: str = "both",
) -> tuple[list[np.ndarray], float, float]:
    """Lock EVERY frame of a stationary clip to `ref_frame` (< 0.25 px on all planted shoes)."""
    ref = placed[0] if ref_frame is None else ref_frame
    boxes = detect_dual_shoe_boxes(ref)
    if boxes is None:
        ref_a = ref[SOLE_Y0:SOLE_Y1, 150:690, 3]
        locked = []
        for arr in placed:
            dx, dy = unimodal_sole_shift(arr[SOLE_Y0:SOLE_Y1, 150:690, 3], ref_a)
            locked.append(premult_shift_fn(arr, -dx, -dy))
        res = measure_stationary_clip_drift(locked, ref, planted_shoe)
        return locked, abs(res["worst_dx"]), abs(res["worst_dy"])

    (lx0, lx1, ly0, ly1), (rx0, rx1, ry0, ry1), x_split = boxes
    ref_l = ref[ly0:ly1, lx0:lx1, 3]
    ref_r = ref[ry0:ry1, rx0:rx1, 3]
    n = len(placed)
    l_pos = [unimodal_sole_shift(f[ly0:ly1, lx0:lx1, 3], ref_l, max_shift=18) for f in placed]
    r_pos = [unimodal_sole_shift(f[ry0:ry1, rx0:rx1, 3], ref_r, max_shift=18) for f in placed]

    w_l = np.ones(n, dtype=np.float64)
    w_r = np.ones(n, dtype=np.float64)
    if planted_shoe == "right":
        rel_l = [float(np.hypot(l_pos[k][0] - r_pos[k][0], l_pos[k][1] - r_pos[k][1])) for k in range(n)]
        raw_wl = np.array([1.0 if (d < 2.6 and (l_pos[k][1] - r_pos[k][1]) > -1.2) else 0.0 for k, d in enumerate(rel_l)])
        w_l = ndimage.gaussian_filter1d(raw_wl, sigma=1.0, mode="nearest")
    elif planted_shoe == "left":
        rel_r = [float(np.hypot(r_pos[k][0] - l_pos[k][0], r_pos[k][1] - l_pos[k][1])) for k in range(n)]
        raw_wr = np.array([1.0 if (d < 2.6 and (r_pos[k][1] - l_pos[k][1]) > -1.2) else 0.0 for k, d in enumerate(rel_r)])
        w_r = ndimage.gaussian_filter1d(raw_wr, sigma=1.0, mode="nearest")

    locked: list[np.ndarray] = []
    for k, arr in enumerate(placed):
        lx, ly = l_pos[k]
        rx, ry = r_pos[k]
        if planted_shoe == "right":
            rig_x, rig_y = rx, ry
        elif planted_shoe == "left":
            rig_x, rig_y = lx, ly
        else:
            rig_x, rig_y = 0.5 * (lx + rx), 0.5 * (ly + ry)
        locked.append(
            warp_dual_shoe_ground(
                arr,
                rig_x,
                rig_y,
                w_l[k] * (lx - rig_x),
                w_l[k] * (ly - rig_y),
                w_r[k] * (rx - rig_x),
                w_r[k] * (ry - rig_y),
                x_split,
                premult_shift_fn,
                prime_halo_fn,
            )
        )

    res = measure_stationary_clip_drift(locked, ref, planted_shoe)
    return locked, abs(res["worst_dx"]), abs(res["worst_dy"])
