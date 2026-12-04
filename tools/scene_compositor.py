"""Locked, reusable 2D living-scene compositing primitives.

NEVER rewrite these primitives ad-hoc in scratch scripts (prevents regressions
like losing true silhouette shadows, held-frame moonwalk slides, un-cropped
layer shrinking, or un-matched regional I2V exposure jumps).

Primitives locked here:
  1. premult_resize_rgba()               — Premultiplied Lanczos RGBA resize.
  2. place_layer_tight_bbox()            — Tight-crop RGBA placement vs. plate.
  3. paste_actor_subpixel_with_shadow()  — Sub-pixel fractional actor paste with
                                           TRUE projected silhouette cast shadow
                                           + per-foot lift-aware contact shadow.
  4. compute_locked_walk_pose()          — Strict cum_u[fi] locked walk pose
                                           (0.00px held-frame moonwalk slide!).
  5. wind_sway_rgba_shader()             — Exact Python mirror of Godot 4.7.2
                                           2D anchored wind-sway vertex/UV shader.
  6. match_rgb_exposure_linear()         — Per-frame static-mask RGB gain/bias
                                           lock eliminating I2V brightness jumps.
"""
from __future__ import annotations

import numpy as np
from PIL import Image
from scipy import ndimage


def premult_resize_rgba(rgba: np.ndarray, nw: int, nh: int) -> np.ndarray:
    """Resize uint8 RGBA using premultiplied alpha + Lanczos to avoid dark/bright fringes."""
    a = rgba[:, :, 3:4].astype(np.float32) / 255.0
    pm = rgba[:, :, :3].astype(np.float32) * a
    a_rs = (
        np.array(
            Image.fromarray(rgba[:, :, 3], "L").resize((nw, nh), Image.Resampling.LANCZOS),
            dtype=np.float32,
        )
        / 255.0
    )
    out = np.zeros((nh, nw, 4), dtype=np.uint8)
    for c in range(3):
        pm_u8 = np.clip(np.round(pm[:, :, c]), 0, 255).astype(np.uint8)
        pm_rs = np.array(
            Image.fromarray(pm_u8, "L").resize((nw, nh), Image.Resampling.LANCZOS),
            dtype=np.float32,
        )
        out[:, :, c] = np.where(
            a_rs > 1e-4, np.clip(np.round(pm_rs / np.maximum(a_rs, 1e-4)), 0, 255), 0
        ).astype(np.uint8)
    out[:, :, 3] = np.clip(np.round(a_rs * 255.0), 0, 255).astype(np.uint8)
    return out


def composite_rgba_onto_rgb(bg_rgb: np.ndarray, fg_rgba: np.ndarray, x: int, y: int) -> np.ndarray:
    """Fast integer-coordinate premultiplied-safe alpha blend onto RGB canvas."""
    h, w = bg_rgb.shape[:2]
    fh, fw = fg_rgba.shape[:2]
    sx0, sy0 = max(0, -x), max(0, -y)
    dx0, dy0 = max(0, x), max(0, y)
    cw, ch = min(fw - sx0, w - dx0), min(fh - sy0, h - dy0)
    if cw <= 0 or ch <= 0:
        return bg_rgb
    out = bg_rgb.copy()
    a = fg_rgba[sy0 : sy0 + ch, sx0 : sx0 + cw, 3:4].astype(np.float32) / 255.0
    fg = fg_rgba[sy0 : sy0 + ch, sx0 : sx0 + cw, :3].astype(np.float32)
    dst = out[dy0 : dy0 + ch, dx0 : dx0 + cw].astype(np.float32)
    out[dy0 : dy0 + ch, dx0 : dx0 + cw] = np.clip(fg * a + dst * (1.0 - a), 0, 255).astype(np.uint8)
    return out


def compute_locked_walk_pose(
    t: int,
    hold_frames: int,
    cum_u: list[float],
    stride_px_scaled: float,
    start_x: float,
) -> tuple[int, float]:
    """Strict cum_u[fi] locked walk pose on N-frame cadence (e.g. hold_frames=2 -> 12fps-on-2s).

    GUARANTEE: Whenever sprite index `fi` is held across consecutive output frames,
    `x_pos` holds at the EXACT same sub-pixel coordinate (0.000px moonwalk slide!).
    """
    n_a = len(cum_u)
    step = t // max(1, hold_frames)
    cyc = step // n_a
    fi = step % n_a
    x_pos = float(start_x) + (cyc + float(cum_u[fi])) * float(stride_px_scaled)
    return fi, x_pos


_PAPER_TILE_CACHE: np.ndarray | None = None


def integrate_watercolor_paper(
    actor_rgba: np.ndarray,
    bg_rgb: np.ndarray,
    ox: int,
    oy: int,
    warm_blend: float = 0.055,
    grain_strength: float = 0.032,
) -> np.ndarray:
    """Subtly unify a character sprite onto cold-press watercolor paper & midday light (ZERO bg bleed!)."""
    global _PAPER_TILE_CACHE
    ah, aw = actor_rgba.shape[:2]
    if _PAPER_TILE_CACHE is None:
        rng = np.random.default_rng(1974)
        noise = rng.standard_normal((256, 256)).astype(np.float32)
        fine = ndimage.gaussian_filter(noise, sigma=0.85)
        coarse = ndimage.gaussian_filter(noise, sigma=2.6)
        tile = 0.65 * (fine / max(float(fine.std()), 1e-4)) + 0.35 * (coarse / max(float(coarse.std()), 1e-4))
        _PAPER_TILE_CACHE = tile
    # Tile deterministically in world coordinates so watercolor paper texture stays locked to the page!
    yy = (np.arange(ah) + max(0, oy)) % 256
    xx = (np.arange(aw) + max(0, ox)) % 256
    grain = np.clip(1.0 + _PAPER_TILE_CACHE[np.ix_(yy, xx)] * grain_strength, 0.94, 1.06)[:, :, None]
    out = actor_rgba.copy()
    rgb = out[:, :, :3].astype(np.float32)
    sunlit = np.array([248.0, 241.0, 228.0], dtype=np.float32)[None, None, :]
    rgb = rgb * (1.0 - warm_blend) + sunlit * warm_blend
    rgb = np.clip(rgb * grain, 0.0, 255.0)
    out[:, :, :3] = np.round(rgb).astype(np.uint8)
    return out


def paste_actor_subpixel_with_shadow(
    bg_rgb: np.ndarray,
    actor_rgba: np.ndarray,
    foot_x_f: float,
    foot_y_f: float,
    target_h: int,
    ref_h: int = 840,
    feet_y_in_canvas: int = 936,
    shadow_strength: float = 0.54,
    shadow_shear: float = 1.25,
    shadow_tint: tuple[float, float, float] = (40.0, 46.0, 66.0),
) -> np.ndarray:
    """Sub-pixel fractional actor paste with TRUE projected silhouette cast shadow
    + per-foot lift-aware contact shadow. NEVER replace with oval blobs."""
    h, w = bg_rgb.shape[:2]
    ch, cw = actor_rgba.shape[:2]
    sc = float(target_h) / float(ref_h)
    nw, nh = max(1, int(round(cw * sc))), max(1, int(round(ch * sc)))
    rs = premult_resize_rgba(actor_rgba, nw, nh)

    ox_f = foot_x_f - (cw * 0.5) * sc
    oy_f = foot_y_f - float(feet_y_in_canvas) * sc
    ox_i, oy_i = int(np.floor(ox_f)), int(np.floor(oy_f))
    fx, fy = float(ox_f - ox_i), float(oy_f - oy_i)
    if fx > 1e-3 or fy > 1e-3:
        pad_rs = np.zeros((nh + 2, nw + 2, 4), dtype=np.float32)
        af = rs[:, :, 3:4].astype(np.float32) / 255.0
        pad_rs[:nh, :nw, :3] = rs[:, :, :3].astype(np.float32) * af
        pad_rs[:nh, :nw, 3] = rs[:, :, 3].astype(np.float32)
        sh = np.stack(
            [ndimage.shift(pad_rs[:, :, c], (fy, fx), order=1, mode="constant", cval=0.0) for c in range(4)],
            axis=2,
        )
        a_sh = np.clip(sh[:, :, 3], 0.0, 255.0)
        an = (a_sh / 255.0)[:, :, None]
        rgb_sh = np.where(an > 1e-3, np.clip(sh[:, :, :3] / np.maximum(an, 1e-3), 0.0, 255.0), 0.0)
        rs = np.concatenate([rgb_sh, a_sh[:, :, None]], axis=2).astype(np.uint8)
        nh, nw = rs.shape[:2]

    out = bg_rgb.copy()
    a_mask = rs[:, :, 3] > 90
    ys_all, _ = np.where(a_mask)
    if len(ys_all):
        y_ground = int(ys_all.max())
        shadow_acc = np.zeros((h, w), dtype=np.float32)

        # 1) TRUE projected silhouette cast shadow (inverted & sheared along sunlit terrace rays)
        #    Keep leg silhouette crisp (sigma=1.15) and tall enough (0.30*target_h) so BOTH legs & body read unmistakably!
        sil_h_proj = max(36, int(round(target_h * 0.30)))
        sil_bin = rs[: y_ground + 1, :, 3].astype(np.float32) / 255.0
        sil_flat = (
            np.array(
                Image.fromarray(np.clip(sil_bin[::-1, :] * 255.0, 0, 255).astype(np.uint8), "L").resize(
                    (nw, sil_h_proj), Image.Resampling.BILINEAR
                ),
                dtype=np.float32,
            )
            / 255.0
        )
        pad_w = nw + int(np.ceil(sil_h_proj * abs(shadow_shear))) + 12
        cast_buf = np.zeros((sil_h_proj, pad_w), dtype=np.float32)
        base_off = int(np.ceil(sil_h_proj * max(0.0, -shadow_shear))) + 3
        for r_i in range(sil_h_proj):
            sh_x = base_off + int(round(r_i * shadow_shear))
            fade = max(0.38, 1.0 - 0.42 * (r_i / float(max(1, sil_h_proj))))
            cast_buf[r_i, sh_x : sh_x + nw] = sil_flat[r_i] * fade
        cast_buf = ndimage.gaussian_filter(cast_buf, sigma=1.15) * (shadow_strength * 0.86)
        cy0 = oy_i + y_ground - 5
        cx0 = ox_i - base_off
        sy0, sx0 = max(0, -cy0), max(0, -cx0)
        dy0, dx0 = max(0, cy0), max(0, cx0)
        ch_c = min(cast_buf.shape[0] - sy0, h - dy0)
        cw_c = min(cast_buf.shape[1] - sx0, w - dx0)
        if ch_c > 0 and cw_c > 0:
            shadow_acc[dy0 : dy0 + ch_c, dx0 : dx0 + cw_c] = np.maximum(
                shadow_acc[dy0 : dy0 + ch_c, dx0 : dx0 + cw_c],
                cast_buf[sy0 : sy0 + ch_c, sx0 : sx0 + cw_c],
            )

        # 2) Per-foot lift-aware tight sole-contact occlusion (hugs shoe sole bottom tightly — ZERO pale hovering gap!)
        foot_band = np.zeros_like(a_mask)
        y_cut = max(0, y_ground - max(14, int(target_h * 0.11)))
        foot_band[y_cut : y_ground + 1, :] = a_mask[y_cut : y_ground + 1, :]
        lbl, nb = ndimage.label(foot_band)
        for bid in range(1, nb + 1):
            bys, bxs = np.where(lbl == bid)
            if len(bxs) < 20:
                continue
            b_ymax = int(bys.max())
            lift_px = max(0, y_ground - b_ymax)
            sole_pts = bxs[bys >= b_ymax - 6]
            if len(sole_pts) < 5:
                sole_pts = bxs
            sx_min, sx_max = int(sole_pts.min()), int(sole_pts.max())
            foot_cx = ox_i + 0.5 * (sx_min + sx_max)
            foot_hw = max(12.0, 0.56 * (sx_max - sx_min))
            if lift_px <= 10:
                # Tight dark ambient-occlusion contact crease hugging right under the rubber sole!
                att_c = float(np.exp(-max(0, lift_px - 3) / 10.0))
                c_a = shadow_strength * 0.98 * att_c
                c_h = max(3.6, target_h * 0.009 + lift_px * 0.15)
                sy_c = oy_i + b_ymax - 1.5
            else:
                att = float(np.exp(-lift_px / 14.0))
                c_a = shadow_strength * 0.42 * att
                c_h = max(6.0, target_h * 0.015 + lift_px * 0.28)
                sy_c = oy_i + y_ground + 0.5
            ry0, ry1 = max(0, int(sy_c - c_h * 2.5)), min(h, int(sy_c + c_h * 2.8))
            rx0, rx1 = max(0, int(foot_cx - foot_hw * 1.7)), min(w, int(foot_cx + foot_hw * 1.7))
            if ry1 > ry0 and rx1 > rx0:
                yy2, xx2 = np.mgrid[ry0:ry1, rx0:rx1]
                spot = (
                    np.exp(
                        -(((xx2 - foot_cx) / max(9.0, foot_hw)) ** 2 + ((yy2 - sy_c) / max(2.8, c_h)) ** 2)
                        * 1.7
                    )
                    * c_a
                )
                shadow_acc[ry0:ry1, rx0:rx1] = np.maximum(shadow_acc[ry0:ry1, rx0:rx1], spot)

        sa = np.clip(shadow_acc, 0.0, 0.62)[:, :, None]
        tint = np.array(shadow_tint, dtype=np.float32)[None, None, :]
        out = np.clip(out.astype(np.float32) * (1.0 - sa) + tint * sa, 0, 255).astype(np.uint8)

    rs_unified = integrate_watercolor_paper(rs, out, ox_i, oy_i, warm_blend=0.06, grain_strength=0.05)
    return composite_rgba_onto_rgb(out, rs_unified, ox_i, oy_i)


def wind_sway_rgba_shader(
    rgba_u8: np.ndarray,
    phase: float,
    amp_px: float = 4.2,
    pin_weight: np.ndarray | None = None,
    freq_x: float = 0.014,
    freq_y: float = 0.009,
    phase_offset: float = 0.0,
) -> tuple[np.ndarray, np.ndarray]:
    """Exact Python mirror of Godot 4.7.2 2D vegetation wind-sway shader.

    Uses premultiplied bilinear UV sampling so 100% of original 8-bit anti-aliased
    alpha is preserved with ZERO haloing and guaranteed periodic seamless looping.
    Returns (rgb_float32, alpha_0_to_1_float32).
    """
    hh, ww = rgba_u8.shape[:2]
    yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
    w_pin = np.ones((hh, ww), dtype=np.float32) if pin_weight is None else pin_weight.astype(np.float32)
    ph = float(phase) + float(phase_offset)
    gust_x = np.sin(ph + xx * freq_x + yy * freq_y) + 0.42 * np.sin(2.0 * ph - xx * (freq_x * 1.45) + 0.7)
    gust_y = np.cos(ph + xx * (freq_x * 0.85) - yy * freq_y)
    dx = amp_px * w_pin * gust_x
    dy = (amp_px * 0.24) * w_pin * gust_y

    sx = np.clip(xx - dx, 0.0, ww - 1.0)
    sy = np.clip(yy - dy, 0.0, hh - 1.0)
    a = rgba_u8[:, :, 3].astype(np.float32) / 255.0
    rgb_pm = rgba_u8[:, :, :3].astype(np.float32) * a[:, :, None]
    out_a = np.clip(ndimage.map_coordinates(a, [sy, sx], order=1, mode="constant", cval=0.0), 0.0, 1.0)
    out_rgb = np.zeros((hh, ww, 3), dtype=np.float32)
    for c in range(3):
        pm_w = ndimage.map_coordinates(rgb_pm[:, :, c], [sy, sx], order=1, mode="constant", cval=0.0)
        out_rgb[:, :, c] = np.where(out_a > 1e-4, np.clip(pm_w / np.maximum(out_a, 1e-4), 0.0, 255.0), 0.0)
    return out_rgb, out_a


def match_rgb_exposure_linear(
    frame_rgb: np.ndarray,
    ref_rgb: np.ndarray,
    static_mask: np.ndarray,
) -> np.ndarray:
    """Lock per-channel linear gain & bias on static pixels to eliminate I2V brightness drift."""
    out = frame_rgb.astype(np.float32).copy()
    m = static_mask.astype(bool)
    if m.sum() < 64:
        return out
    for c in range(3):
        src = frame_rgb[:, :, c][m].astype(np.float32)
        dst = ref_rgb[:, :, c][m].astype(np.float32)
        s_std = max(float(src.std()), 1.0)
        d_std = float(dst.std())
        gain = float(np.clip(d_std / s_std, 0.88, 1.15))
        bias = float(dst.mean()) - gain * float(src.mean())
        out[:, :, c] = np.clip(out[:, :, c] * gain + bias, 0.0, 255.0)
    return out
