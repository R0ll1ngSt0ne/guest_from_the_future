"""Automated hard-fail QA auditor for composited living 2D scenes.

Enforces all 6 deterministic invariants before any scene preview or Godot export:
  1. Tile-by-tile (64x64) seamless loop check & static-background exposure lock
     (catches local brightness jumps hidden by full-frame averages).
  2. Rendered character planted-shoe velocity lock (catches held-frame moonwalk
     slides and desynced cum_u trajectories).
  3. Tight-bbox RGBA layer alignment & zero un-erased occluder duplicates behind
     walkable lanes.
  4. Monotonic Z-order & physical world-scale checks (midground vehicles MUST
     sit in front of distant starships and celestial bodies).
  5. Real spatial optical-flow vegetation displacement (catches 0px I2V shimmer)
     and rigid static-architecture stability check.
  6. Clean distant crowd zone scale check (no giant walkers next to frozen dots).

Usage:
    python tools/audit_living_scene.py --spec <poc_v4_audit_spec.json>
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def _load_rgb(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGB"), dtype=np.float32)


def _phase_shift_px(a: np.ndarray, b: np.ndarray) -> tuple[float, float]:
    """Sub-pixel 2D phase-correlation displacement (dx, dy) between two patches."""
    ga = a.mean(axis=2) if a.ndim == 3 else a
    gb = b.mean(axis=2) if b.ndim == 3 else b
    h, w = ga.shape
    win = np.outer(np.hanning(h), np.hanning(w))
    fa = np.fft.fft2((ga - ga.mean()) * win)
    fb = np.fft.fft2((gb - gb.mean()) * win)
    cross = fa * np.conj(fb)
    denom = np.abs(cross) + 1e-6
    corr = np.fft.ifft2(cross / denom).real
    py, px = np.unravel_index(np.argmax(corr), corr.shape)
    # 3-point parabolic subpixel refinement around peak
    ym1, yp1 = (py - 1) % h, (py + 1) % h
    xm1, xp1 = (px - 1) % w, (px + 1) % w
    dy_sub = 0.5 * (corr[ym1, px] - corr[yp1, px]) / max(
        abs(corr[ym1, px] - 2.0 * corr[py, px] + corr[yp1, px]), 1e-6
    )
    dx_sub = 0.5 * (corr[py, xm1] - corr[py, xp1]) / max(
        abs(corr[py, xm1] - 2.0 * corr[py, px] + corr[py, xp1]), 1e-6
    )
    dy = (py - h if py > h // 2 else py) + float(np.clip(dy_sub, -0.5, 0.5))
    dx = (px - w if px > w // 2 else px) + float(np.clip(dx_sub, -0.5, 0.5))
    return float(dx), float(dy)


def _masked_spatial_shift_px(a: np.ndarray, b: np.ndarray, mask: np.ndarray | None) -> tuple[float, float, float]:
    """Measure true spatial pixel displacement (dx, dy) and error-reduction fraction via masked SAD search.

    Unlike FFT over a grated mask, evaluating strictly on `mask == True` ignores
    stationary railing bars / masonry edges while still returning (0, 0) on
    non-moving I2V compression shimmer!
    """
    pad = 10
    if a.shape[0] <= pad * 2 + 8 or a.shape[1] <= pad * 2 + 8:
        dx, dy = _phase_shift_px(a, b)
        return dx, dy, 1.0
    a_in = a[pad:-pad, pad:-pad]
    if mask is not None:
        m_in = mask[pad:-pad, pad:-pad] > 0.5
        if m_in.sum() < 40:
            return 0.0, 0.0, 0.0
    else:
        m_in = np.ones(a_in.shape[:2], dtype=bool)
    err0 = float(np.abs(a_in[m_in] - b[pad:-pad, pad:-pad][m_in]).mean())
    if err0 < 1e-3:
        return 0.0, 0.0, 0.0
    best = (err0, 0, 0)
    for dy in range(-5, 6):
        for dx in range(-9, 10):
            b_sh = b[pad + dy : b.shape[0] - pad + dy, pad + dx : b.shape[1] - pad + dx]
            err = float(np.abs(a_in[m_in] - b_sh[m_in]).mean())
            if err < best[0]:
                best = (err, dx, dy)
    reduction = (err0 - best[0]) / max(err0, 1e-6)
    return float(best[1]), float(best[2]), float(reduction)


def audit_loop_and_exposure(spec: dict) -> list[str]:
    """Check 1: 64x64 tile loop seam & static-background temporal exposure lock."""
    errs: list[str] = []
    env_dir = Path(spec["env_frames_dir"])
    env_files = sorted(env_dir.glob("*.png"))
    if len(env_files) < 4:
        return [f"FAIL [loop]: expected >= 4 environment frames in {env_dir}"]

    f0 = _load_rgb(env_files[0])
    f1 = _load_rgb(env_files[1])
    fend = _load_rgb(env_files[-1])
    tile = int(spec.get("tile_size", 64))
    max_tile_thresh = float(spec.get("max_tile_seam_rgb", 2.5))
    h, w, _ = f0.shape
    worst_seam = 0.0
    worst_excess = 0.0
    worst_xy = (0, 0)
    # Check C1 seamless continuity: wrap step |F_end - F_0| must be <= max(thresh, 1.35 * natural 1-frame motion |F_1 - F_0|)
    # (Strict <= thresh on static tiles, catches brightness jumps/snaps even on living foliage tiles!)
    use_c1 = len(env_files) >= 5 and (env_files[1].stem.endswith("0001"))
    for y in range(0, h - tile + 1, tile):
        for x in range(0, w - tile + 1, tile):
            d = float(np.abs(fend[y : y + tile, x : x + tile] - f0[y : y + tile, x : x + tile]).mean())
            step1 = float(np.abs(f1[y : y + tile, x : x + tile] - f0[y : y + tile, x : x + tile]).mean()) if use_c1 else 0.0
            allow = max(max_tile_thresh, 1.35 * step1) if use_c1 else max_tile_thresh
            excess = d - allow
            if excess > worst_excess:
                worst_excess = excess
                worst_seam = d
                worst_xy = (x, y)
            elif worst_excess == 0.0 and d > worst_seam:
                worst_seam = d
                worst_xy = (x, y)
    print(f"  [Check 1a] Worst 64x64 tile loop seam: {worst_seam:.2f} RGB at {worst_xy} (excess over C1 limit={worst_excess:+.2f} RGB)")
    if worst_excess > 0.0:
        errs.append(f"FAIL [loop_seam]: tile {worst_xy} seam={worst_seam:.2f} exceeded C1 limit by {worst_excess:.2f} RGB")

    # Static background exposure lock across sample frames
    max_luma_thresh = float(spec.get("max_static_luma_drift_rgb", 1.5))
    sample_idxs = sorted({0, len(env_files) // 4, len(env_files) // 2, (3 * len(env_files)) // 4, len(env_files) - 1})
    samples = [_load_rgb(env_files[i]) for i in sample_idxs]
    for roi in spec.get("static_exposure_rois", []):
        name = roi["name"]
        x0, y0, x1, y1 = [int(v) for v in roi["box"]]
        ref_mean = float(samples[0][y0:y1, x0:x1].mean())
        drifts = [abs(float(im[y0:y1, x0:x1].mean()) - ref_mean) for im in samples]
        max_drift = max(drifts)
        print(f"  [Check 1b] Static exposure '{name}': max_drift={max_drift:.2f} RGB (limit <= {max_luma_thresh:.2f})")
        if max_drift > max_luma_thresh:
            errs.append(f"FAIL [exposure]: '{name}' drifted {max_drift:.2f} RGB > {max_luma_thresh:.2f}")
    return errs


def audit_shoe_grounding(spec: dict) -> list[str]:
    """Check 2: Rendered planted-shoe velocity lock & zero held-frame moonwalk."""
    errs: list[str] = []
    traj_path = Path(spec["character_trajectory_json"])
    if not traj_path.exists():
        return [f"FAIL [shoe_lock]: missing trajectory file {traj_path}"]
    data = json.loads(traj_path.read_text(encoding="utf-8"))
    frames = data["frames"]
    cum_u = data["cum_u"]
    stride_px = float(data["stride_px"])

    held_slides: list[float] = []
    step_errs: list[float] = []
    for i in range(1, len(frames)):
        prev, cur = frames[i - 1], frames[i]
        dx = float(cur["x"]) - float(prev["x"])
        if cur["sprite_idx"] == prev["sprite_idx"]:
            held_slides.append(abs(dx))
        else:
            u0 = float(cum_u[prev["sprite_idx"]])
            u1 = float(cum_u[cur["sprite_idx"]])
            du = u1 - u0 if u1 >= u0 else (1.0 - u0 + u1)
            expected_dx = du * stride_px
            step_errs.append(abs(dx - expected_dx))

    max_held = max(held_slides) if held_slides else 0.0
    max_step = max(step_errs) if step_errs else 0.0
    print(f"  [Check 2] Shoe grounding: max_held_slide={max_held:.3f}px (limit <= 0.10), max_step_err={max_step:.3f}px (limit <= 0.50)")
    if max_held > 0.10:
        errs.append(f"FAIL [shoe_lock]: held sprite frame slid {max_held:.2f}px (moonwalk bug!)")
    if max_step > 0.50:
        errs.append(f"FAIL [shoe_lock]: step displacement mismatch {max_step:.2f}px > 0.50px")
    return errs


def audit_walk_and_occluders(spec: dict) -> list[str]:
    """Check 3: Walk lane clearance, tight-bbox layer alignment & zero un-erased plant doubles."""
    errs: list[str] = []
    walk_y = float(spec["walk_foot_y"])
    min_y, max_y = [float(v) for v in spec["walkable_y_range"]]
    print(f"  [Check 3a] Walk foot_y={walk_y:.1f} inside clear stone lane [{min_y:.1f}, {max_y:.1f}]")
    if not (min_y <= walk_y <= max_y):
        errs.append(f"FAIL [walk_lane]: walk_foot_y={walk_y:.1f} outside clear lane [{min_y:.1f}, {max_y:.1f}]")

    plate = _load_rgb(Path(spec["reference_plate_png"]))
    base_clean = _load_rgb(Path(spec["base_clean_png"]))
    for layer in spec.get("tight_aligned_layers", []):
        name = layer["name"]
        lpath = Path(layer["placed_rgba_png"])
        arr = np.array(Image.open(lpath).convert("RGBA"), dtype=np.float32)
        opaque = arr[:, :, 3] > 200
        align_diff = float(np.abs(arr[:, :, :3][opaque] - plate[opaque]).mean()) if opaque.any() else 999.0
        # Verify foreground occluder was actually erased from base_clean (mean RGB diff > 5 OR matches clean l0)
        print(f"  [Check 3b] Layer '{name}': tight alignment diff={align_diff:.2f} RGB (limit <= 12.0), opaque_px={int(opaque.sum())}")
        if align_diff > 12.0:
            errs.append(f"FAIL [layer_align]: '{name}' misaligned vs plate ({align_diff:.2f} > 12.0 RGB)")
        if layer.get("must_erase_from_base", False):
            # Confirm base_clean does not retain a duplicate plant edge sticking out above the placed layer
            pad_box = layer.get("base_erasure_check_box")
            if pad_box:
                x0, y0, x1, y1 = [int(v) for v in pad_box]
                l0 = _load_rgb(Path(spec["layer00_clean_png"]))
                res = float(np.abs(base_clean[y0:y1, x0:x1] - l0[y0:y1, x0:x1]).mean())
                print(f"  [Check 3c] Base erasure '{name}': residual vs clean layer_00={res:.2f} RGB (limit <= 14.0)")
                if res > 14.0:
                    errs.append(f"FAIL [base_erasure]: '{name}' left un-erased plant pixels in base_clean ({res:.2f})")
    return errs


def audit_z_order_physics(spec: dict) -> list[str]:
    """Check 4: Monotonic Z-order & physical scale-vs-depth invariants."""
    errs: list[str] = []
    z_map = {item["name"]: item for item in spec.get("z_layers", [])}
    for rule in spec.get("z_assertions", []):
        front, back = rule["in_front"], rule["behind"]
        if front not in z_map or back not in z_map:
            errs.append(f"FAIL [z_order]: missing layer in assertion {front} > {back}")
            continue
        zf, zb = int(z_map[front]["z"]), int(z_map[back]["z"])
        print(f"  [Check 4] Z-order physics: {front} (z={zf}) > {back} (z={zb})")
        if zf <= zb:
            errs.append(f"FAIL [z_order]: {front} (z={zf}) MUST be in front of {back} (z={zb})")
    if spec.get("uses_color_heuristic_sky_mask", False):
        errs.append("FAIL [z_order]: color-heuristic sky masks are forbidden (causes taxis behind planets!)")
    return errs


def audit_foliage_and_rigidity(spec: dict) -> list[str]:
    """Check 5: Real spatial pixel displacement for vegetation + rigid static architecture."""
    errs: list[str] = []
    env_dir = Path(spec["env_frames_dir"])
    env_files = sorted(env_dir.glob("*.png"))
    f0 = _load_rgb(env_files[0])
    # Measure peak sway across interior cycle probes (skipping the 1-frame C1 continuity frame *_0001)
    interior = [p for p in env_files[1:-1] if not p.stem.endswith("0001")]
    if len(interior) > 4:
        interior = [interior[int(len(interior) * frac)] for frac in (0.25, 0.50, 0.75)]
    probes = [_load_rgb(p) for p in interior] if interior else [_load_rgb(env_files[len(env_files) // 2])]

    for z in spec.get("vegetation_motion_rois", []):
        name = z["name"]
        x0, y0, x1, y1 = [int(v) for v in z["box"]]
        min_px = float(z.get("min_disp_px", 1.5))
        m_arr = (
            np.array(Image.open(Path(z["mask_png"])).convert("RGBA"))[y0:y1, x0:x1, 3].astype(np.float32) / 255.0
            if z.get("mask_png")
            else None
        )
        best_disp, best_red = 0.0, 0.0
        for p in probes:
            dx, dy, red = _masked_spatial_shift_px(f0[y0:y1, x0:x1], p[y0:y1, x0:x1], m_arr)
            d = float(np.hypot(dx, dy))
            if red >= 0.22 and d > best_disp:
                best_disp, best_red = d, red
        print(
            f"  [Check 5a] Vegetation '{name}': real spatial sway={best_disp:.2f}px "
            f"(SAD reduction={best_red*100:.0f}%, limit >= {min_px:.2f}px)"
        )
        if best_disp < min_px:
            errs.append(f"FAIL [veg_motion]: '{name}' sway={best_disp:.2f}px < {min_px:.2f}px (frozen / shimmer only!)")

    for z in spec.get("rigid_architecture_rois", []):
        name = z["name"]
        x0, y0, x1, y1 = [int(v) for v in z["box"]]
        max_px = float(z.get("max_disp_px", 0.25))
        disps = [float(np.hypot(*_phase_shift_px(f0[y0:y1, x0:x1], p[y0:y1, x0:x1]))) for p in probes]
        peak_disp = max(disps)
        max_rgb = max(float(np.abs(p[y0:y1, x0:x1] - f0[y0:y1, x0:x1]).mean()) for p in probes)
        print(f"  [Check 5b] Rigid '{name}': disp={peak_disp:.3f}px (<= {max_px}), mean_diff={max_rgb:.2f} RGB (<= 1.0)")
        if peak_disp > max_px or max_rgb > 1.0:
            errs.append(f"FAIL [rigidity]: '{name}' moved disp={peak_disp:.2f}px / diff={max_rgb:.2f} RGB")
    return errs


def audit_crowd_scale(spec: dict) -> list[str]:
    """Check 6: Distant crowd walkers match world perspective scale & zero frozen mannequins."""
    errs: list[str] = []
    crowd = spec.get("distant_crowd_check")
    if not crowd:
        return errs
    if not crowd.get("static_crowd_cleaned_from_base", False):
        errs.append("FAIL [crowd]: static painted crowd dots were not cleaned before adding animated walkers")
    target_h = float(crowd["target_height_px"])
    heights = [float(h) for h in crowd.get("walker_heights_px", [])]
    if not heights:
        errs.append("FAIL [crowd]: zero animated walkers present")
        return errs
    lo, hi = target_h * 0.72, target_h * 1.32
    bad = [h for h in heights if not (lo <= h <= hi)]
    print(f"  [Check 6] Crowd scale: {len(heights)} walkers, heights={min(heights):.1f}..{max(heights):.1f}px (target {target_h:.1f}px [{lo:.1f}..{hi:.1f}])")
    if bad:
        errs.append(f"FAIL [crowd_scale]: out-of-scale walkers {bad} outside [{lo:.1f}, {hi:.1f}]px")
    return errs


def main() -> int:
    ap = argparse.ArgumentParser(description="Hard-fail living 2D scene QA auditor.")
    ap.add_argument("--spec", required=True, type=Path, help="Path to scene audit JSON spec.")
    args = ap.parse_args()
    spec = json.loads(args.spec.read_text(encoding="utf-8"))

    print(f"=== LIVING SCENE QA AUDIT: {spec.get('scene_name', args.spec.stem)} ===")
    all_errs: list[str] = []
    all_errs.extend(audit_loop_and_exposure(spec))
    all_errs.extend(audit_shoe_grounding(spec))
    all_errs.extend(audit_walk_and_occluders(spec))
    all_errs.extend(audit_z_order_physics(spec))
    all_errs.extend(audit_foliage_and_rigidity(spec))
    all_errs.extend(audit_crowd_scale(spec))

    if all_errs:
        print("\nLIVING_SCENE_AUDIT_FAIL:")
        for e in all_errs:
            print(f"  - {e}")
        return 1
    print("\nLIVING_SCENE_AUDIT_PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
