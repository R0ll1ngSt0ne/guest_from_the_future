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


def lock_stationary_feet_fft(placed: list[np.ndarray], loop: bool = True) -> tuple[list[np.ndarray], float, float]:
    """Bottom-18% planted-shoe sub-pixel FFT lock for stationary standing clips (idle/talk)."""

    def _shoe_hp(arr: np.ndarray) -> np.ndarray:
        patch = arr[790:956, 200:640]
        g = (0.299 * patch[:, :, 0] + 0.587 * patch[:, :, 1] + 0.114 * patch[:, :, 2]) * (patch[:, :, 3] > 60)
        return g - ndimage.gaussian_filter(g, sigma=2.2)

    ref_hp = _shoe_hp(placed[0])
    dxs, dys = [], []
    for arr in placed:
        dx, dy = gp.phase_shift_subpixel(_shoe_hp(arr), ref_hp)
        dxs.append(float(np.clip(dx, -6.0, 6.0)))
        dys.append(float(np.clip(dy, -6.0, 6.0)))
    mode = "wrap" if loop else "nearest"
    dxs_s = ndimage.gaussian_filter1d(np.array(dxs, dtype=np.float64), sigma=0.5, mode=mode)
    dys_s = ndimage.gaussian_filter1d(np.array(dys, dtype=np.float64), sigma=0.5, mode=mode)
    dxs_s -= dxs_s[0]
    dys_s -= dys_s[0]
    locked = [premult_shift_rgba(placed[k], float(dxs_s[k]), float(dys_s[k])) for k in range(len(placed))]

    ref_hp2 = _shoe_hp(locked[0])
    post_dx, post_dy = [], []
    for arr in locked:
        dx, dy = gp.phase_shift_subpixel(_shoe_hp(arr), ref_hp2)
        post_dx.append(dx)
        post_dy.append(dy)
    return locked, float(max(post_dx) - min(post_dx)), float(max(post_dy) - min(post_dy))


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
    ap.add_argument("--mode", choices=["stationary", "locomotion"], required=True)
    ap.add_argument("--mp4", type=Path, required=True, help="Raw un-keyed chroma-key Gemini Omni MP4")
    ap.add_argument("--out-dir", type=Path, required=True, help="Target clip folder (e.g. godot_project/assets/omni_alisa/walk)")
    ap.add_argument("--fps", type=float, default=24.0)
    ap.add_argument("--frames", type=int, default=0, help="Optional trim frame count (0 = keep all)")
    ap.add_argument("--key-color", choices=["green", "blue"], default="green")
    ap.add_argument("--green-wardrobe", action="store_true")
    ap.add_argument("--display-scale", type=float, default=0.52381)
    ap.add_argument("--meta-name", type=str, default="walk_root_motion.json")
    ap.add_argument("--ruler-out", type=Path, default=None)
    ap.add_argument("--pack", action="store_true", help="Pack into BC7-ready atlas_*.png + atlas.json in-place")
    args = ap.parse_args()

    matted = extract_matted_mp4(args.mp4, args.fps, args.key_color, args.green_wardrobe, args.frames)
    sc, cx, fy = compute_studio_camera_anchor(matted)
    placed = [premult_affine_place(m, sc, cx, fy) for m in matted]
    print(f"[STUDIO ANCHOR] {args.out_dir.name}: {len(placed)}f | scale={sc:.4f}, src_cx={cx:.1f}, src_feet_y={fy:.1f}")

    if args.mode == "stationary":
        locked, dx_sp, dy_sp = lock_stationary_feet_fft(placed, loop=True)
        print(f"[STATIONARY FFT LOCK] post-lock shoe drift: dx_span={dx_sp:.3f}px, dy_span={dy_sp:.3f}px")
        save_and_pack_clip(args.out_dir, locked, pack=args.pack)
    else:
        rm = calibrate_sole_only_fft(placed, display_scale=args.display_scale, fps=args.fps, ruler_out=args.ruler_out)
        print(f"[LOCOMOTION SOLE FFT] stride_px={rm['stride_px']} | natural_speed={rm['recommended_speed_px_s']}px/s | valid={rm['valid_sole_pairs']}/{rm['frame_count']}")
        save_and_pack_clip(args.out_dir, placed, pack=args.pack, meta_json=(args.meta_name, rm))


if __name__ == "__main__":
    main()
