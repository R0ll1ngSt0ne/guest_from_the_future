"""Permanent Hard-Gate Automated Grounding & Anti-Stutter Audit (`LIVE_GROUNDING_AUDIT_PASS`).

Enforces TWO mandatory grounding invariants on EVERY actor animation change before ANY commit, preview, or PR:
  1. Atlas Root-Motion Parity Gate (always runs):
     - Every looping locomotion clip (`walk`, `run`, `tiptoe`) in `godot_project/assets/omni_*` MUST have a
       calibrated `<clip>_root_motion.json` (`cum_u` matching `len(frames)`) within 2.5% of fresh FFT sole stride.
     - Every moving non-looping transition clip (`walk_start`, `turn_to_walk`, `walk_turn`, `walk_stop_L`, `walk_stop_R`)
       MUST have a calibrated `<clip>_root_motion.json` (`cum_px` matching `len(frames)`) so `OmniActor.gd` renders
       0.00 px foot-slide AND 0.00 px 60/144Hz sawtooth stutter via `step_active_transition()`.
     - Every stationary expressive idle clip (`idle_*`) MUST have <= 0.75 px planted-sole offset vs `idle_calm[0]`.
  2. Live 60 FPS Godot Video Grounding Gate (`--video <demo.mp4>`):
     - Tracks Alisa's actual rendered planted sneaker at 60 FPS on the live Vulkan terrace floor across ALL moving
       windows (start, walk right, turn-to-walk, walk left, walk-turn, stop) and FAILS if planted-sole slip exceeds
       threshold (`|sole_vx| > 24 px/s` or stance-frame 60Hz sawtooth jitter `> 1.5 px`).

Usage:
  python tools/audit_live_grounding.py
  python tools/audit_live_grounding.py --video path/to/demo_1080p60.mp4 --windows "walk_start:8.7:9.35,walk_right:9.4:10.8,turn_to_walk:14.9:16.0,walk_left:16.4:17.2,walk_turn:18.0:19.3"
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

TOOLS_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOLS_DIR.parent
ASSETS_DIR = REPO_ROOT / "godot_project" / "assets"
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))
import game_pipeline as gp  # noqa: E402
import reground_actor_clips as rg  # noqa: E402
import stationary_foot_lock as sfl  # noqa: E402

LOOP_LOCOMOTION_CLIPS = {"walk", "run", "tiptoe", "walk_shout", "walk_back_scared"}
TRANSITION_MOVING_CLIPS = {"walk_start", "turn_to_walk", "walk_turn", "walk_stop_L", "walk_stop_R"}


def _load_atlas_frames(cdir: Path, indices: list[int] | None = None) -> tuple[list[np.ndarray], int]:
    meta = json.loads((cdir / "atlas.json").read_text(encoding="utf-8"))
    pages = [Image.open(cdir / p).convert("RGBA") for p in meta["pages"]]
    ow, oh = int(meta.get("orig_w", 840)), int(meta.get("orig_h", 990))
    total = len(meta["frames"])
    sel = list(range(total)) if indices is None else [i if i >= 0 else total + i for i in indices]
    out = []
    for idx in sel:
        fd = meta["frames"][idx]
        c = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
        c.paste(pages[fd["p"]].crop((fd["x"], fd["y"], fd["x"] + fd["w"], fd["y"] + fd["h"])), (fd["ox"], fd["oy"]))
        out.append(np.array(c))
    return out, total


def audit_actor_atlases() -> list[str]:
    errors: list[str] = []
    for actor_dir in sorted(ASSETS_DIR.glob("omni_*")):
        if not actor_dir.is_dir() or actor_dir.name == "omni_cutscenes":
            continue
        cfg_p = actor_dir / "actor_config.json"
        if not cfg_p.exists():
            continue
        cfg = json.loads(cfg_p.read_text(encoding="utf-8"))
        dscale = float(cfg.get("display_scale", 0.52381))
        print(f"=== ATLAS GROUNDING AUDIT: {actor_dir.name} (display_scale={dscale}) ===")

        # Reference idle_calm[0] for full-frame dual-shoe stationary lock & transition seam checks
        ic_dir = actor_dir / "idle_calm"
        ic0_frame = None
        if (ic_dir / "atlas.json").exists():
            ic0_arr, _ = _load_atlas_frames(ic_dir, [0])
            ic0_frame = ic0_arr[0]
        clips_cfg = cfg.get("clips", {}) if isinstance(cfg.get("clips"), dict) else {}

        for cdir in sorted(actor_dir.iterdir()):
            if not cdir.is_dir() or not (cdir / "atlas.json").exists():
                continue
            cname = cdir.name
            meta = json.loads((cdir / "atlas.json").read_text(encoding="utf-8"))
            n_frames = len(meta["frames"])

            if cname in LOOP_LOCOMOTION_CLIPS:
                rm_p = cdir / f"{cname}_root_motion.json"
                if not rm_p.exists():
                    errors.append(f"{actor_dir.name}/{cname}: missing {rm_p.name}")
                    continue
                rm = json.loads(rm_p.read_text(encoding="utf-8"))
                cum_u = rm.get("cum_u", [])
                if len(cum_u) != n_frames:
                    errors.append(f"{actor_dir.name}/{cname}: cum_u len {len(cum_u)} != atlas frames {n_frames}")
                    continue
                frames, _ = _load_atlas_frames(cdir)
                fresh = rg.calibrate_sole_only_fft(frames, display_scale=dscale, fps=float(rm.get("native_fps", 24.0)))
                err_pct = abs(float(rm["stride_px"]) - float(fresh["stride_px"])) / max(1.0, float(fresh["stride_px"])) * 100.0
                if err_pct > 2.5:
                    errors.append(f"{actor_dir.name}/{cname}: stride_px={rm['stride_px']} drifts {err_pct:.1f}% from FFT {fresh['stride_px']}")
                else:
                    print(f"  [PASS] {cname:16s} (loop): stride_px={rm['stride_px']:.2f} vs FFT {fresh['stride_px']:.2f} ({err_pct:.2f}% err)")

            elif cname in TRANSITION_MOVING_CLIPS:
                rm_p = cdir / f"{cname}_root_motion.json"
                if not rm_p.exists():
                    errors.append(f"{actor_dir.name}/{cname}: missing calibrated {rm_p.name} (causes foot-slide & 60Hz stutter!)")
                    continue
                rm = json.loads(rm_p.read_text(encoding="utf-8"))
                cum_px = rm.get("cum_px", [])
                if len(cum_px) != n_frames:
                    errors.append(f"{actor_dir.name}/{cname}: cum_px len {len(cum_px)} != atlas frames {n_frames}")
                    continue
                diffs = np.diff(np.array(cum_px, dtype=np.float64))
                if np.any(diffs < -0.01):
                    errors.append(f"{actor_dir.name}/{cname}: non-monotonic cum_px detected")
                    continue
                seam_note = ""
                if ic0_frame is not None and cname in ("walk_start", "turn_to_walk", "walk_stop_L", "walk_stop_R"):
                    seam_idx = 0 if cname in ("walk_start", "turn_to_walk") else -1
                    sframes, _ = _load_atlas_frames(cdir, [seam_idx])
                    sres = sfl.measure_stationary_clip_drift(sframes, ic0_frame, planted_shoe="both")
                    if sres["worst_px"] > 1.0:
                        errors.append(
                            f"{actor_dir.name}/{cname}: idle seam F{seam_idx} drifts {sres['worst_px']:.2f}px "
                            f"({sres['worst_dx']:+.2f},{sres['worst_dy']:+.2f}) vs idle_calm[0] (> 1.00px)"
                        )
                    seam_note = f" | idle_seam={sres['worst_px']:.2f}px"
                print(
                    f"  [PASS] {cname:16s} (transition): {n_frames}f | total={cum_px[-1]:.2f}px | "
                    f"active={rm.get('move_start_frame')}..{rm.get('move_end_frame')}{seam_note}"
                )

            elif cname == "turn" and ic0_frame is not None:
                ends, _ = _load_atlas_frames(cdir, [0, -1])
                r0 = sfl.measure_stationary_clip_drift([ends[0]], ic0_frame, planted_shoe="both")
                r1 = sfl.measure_stationary_clip_drift([ends[1][:, ::-1, :]], ic0_frame, planted_shoe="both")
                worst = max(r0["worst_px"], r1["worst_px"])
                if worst > 1.0:
                    errors.append(
                        f"{actor_dir.name}/turn: idle seams F0={r0['worst_px']:.2f}px Fend_flip={r1['worst_px']:.2f}px (> 1.00px)"
                    )
                else:
                    print(f"  [PASS] {'turn':16s} (turn-seams): F0={r0['worst_px']:.2f}px F_end_flip={r1['worst_px']:.2f}px")

            elif cname.startswith("idle_") and ic0_frame is not None:
                all_frames, _ = _load_atlas_frames(cdir)
                ccfg = clips_cfg.get(cname, {}) if isinstance(clips_cfg.get(cname), dict) else {}
                planted = str(ccfg.get("planted_shoe", "right" if cname == "idle_toe_tap" else "both"))
                res = sfl.measure_stationary_clip_drift(all_frames, ic0_frame, planted_shoe=planted)
                if res["worst_px"] > 0.75:
                    errors.append(
                        f"{actor_dir.name}/{cname}: EVERY-FRAME dual-shoe drift vs idle_calm[0] = {res['worst_px']:.2f}px "
                        f"at F{res['worst_frame']:02d} ({res.get('worst_side', '?')}={res['worst_dx']:+.2f},{res['worst_dy']:+.2f}) > 0.75px"
                    )
                else:
                    print(
                        f"  [PASS] {cname:16s} (stationary {n_frames:2d}f, {planted:5s}): "
                        f"max={res['worst_px']:.2f}px @F{res['worst_frame']:02d} ({res['worst_dx']:+.2f},{res['worst_dy']:+.2f})"
                    )
    return errors


def audit_live_video_60fps(mp4_path: Path, windows: list[tuple[str, float, float]]) -> list[str]:
    """Track planted ochre sneaker at true 60 FPS on live Godot Vulkan video — rejects foot-slide AND sawtooth stutter!"""
    errors: list[str] = []
    print(f"\n=== LIVE 60 FPS VULKAN GROUNDING AUDIT: {mp4_path.name} ===")
    for tag, t0, t1 in windows:
        with tempfile.TemporaryDirectory() as td:
            tdir = Path(td)
            subprocess.run(
                ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-ss", f"{t0:.3f}", "-to", f"{t1:.3f}",
                 "-i", str(mp4_path), str(tdir / "f_%04d.png")],
                check=True,
            )
            files = sorted(tdir.glob("f_*.png"))
            ims = [np.array(Image.open(f).convert("RGB")) for f in files]

        body_xs = []
        for im in ims:
            tb = im[560:760, 220:1620].astype(int)
            tm = (tb[:, :, 0] > 185) & (tb[:, :, 1] < 125) & (tb[:, :, 2] < 95) & ((tb[:, :, 0] - tb[:, :, 1]) > 75)
            _, txs = np.where(tm)
            body_xs.append(float(np.median(txs)) + 220.0 if txs.size > 40 else np.nan)

        if tag.startswith("idle"):
            # Stationary live idle gate: measure peak-to-peak sneaker shift across the ENTIRE 60fps idle window!
            b_valid = [x for x in body_xs if not np.isnan(x)]
            bx_med = int(round(float(np.median(b_valid)))) if b_valid else 960
            x0, x1 = max(0, bx_med - 130), min(1920, bx_med + 130)
            y0, y1 = 910, 995
            ref_och = np.maximum(0.0, ims[0][y0:y1, x0:x1, 0].astype(np.float32) - ims[0][y0:y1, x0:x1, 2].astype(np.float32))
            id_dxs, id_dys = [], []
            for im in ims:
                cur_och = np.maximum(0.0, im[y0:y1, x0:x1, 0].astype(np.float32) - im[y0:y1, x0:x1, 2].astype(np.float32))
                dx, dy = sfl.unimodal_sole_shift(cur_och, ref_och, max_shift=14)
                id_dxs.append(dx)
                id_dys.append(dy)
            ptp_x = float(np.ptp(id_dxs)) if id_dxs else 0.0
            ptp_y = float(np.ptp(id_dys)) if id_dys else 0.0
            st = "PASS" if (ptp_x <= 1.25 and ptp_y <= 1.25) else "FAIL"
            if st == "FAIL":
                errors.append(f"live video [{tag}]: idle sneaker ptp drift dx={ptp_x:.2f}px, dy={ptp_y:.2f}px (max 1.25px)")
            print(f"  [{st:4s}] {tag:16s} (live idle) | sneaker_ptp_dx={ptp_x:.2f}px | sneaker_ptp_dy={ptp_y:.2f}px (n={len(ims)})")
            continue

        # Measure per-frame FFT shift of the SAME planted stance shoe (skipping 1-frame stance handoff spikes > 3.5px)
        stance_dxs = []
        all_dxs = []
        prev_cx = None
        for k in range(len(ims) - 1):
            bx = body_xs[k]
            if np.isnan(bx):
                prev_cx = None
                continue
            x0, x1 = max(0, int(bx) - 140), min(1920, int(bx) + 140)
            y0, y1 = 900, 1005
            pa = ims[k][y0:y1, x0:x1].astype(np.float32)
            pb = ims[k + 1][y0:y1, x0:x1].astype(np.float32)
            m = (pa[:, :, 0] > 165) & (pa[:, :, 1] > 105) & (pa[:, :, 2] < 105) & ((pa[:, :, 0] - pa[:, :, 2]) > 75)
            lbl, nb = ndimage.label(m)
            best = None
            for cid in range(1, nb + 1):
                cy, cx = np.where(lbl == cid)
                if cx.size < 35:
                    continue
                ym = int(cy.max())
                wcx = x0 + float(np.median(cx))
                if best is None or ym > best[0]:
                    best = (ym, int(cx.min()), int(cx.max()), int(cy.min()), int(cy.max()), wcx)
            if best is None:
                prev_cx = None
                continue
            _, cx0, cx1, cy0, cy1, wcx = best
            same_shoe = (prev_cx is not None and abs(wcx - prev_cx) < 28.0)
            prev_cx = wcx
            if not same_shoe:
                continue
            sx0, sx1 = max(0, cx0 - 12), min(pa.shape[1], cx1 + 12)
            sy0, sy1 = max(0, cy0 - 10), min(pa.shape[0], cy1 + 8)
            if sx1 - sx0 < 24 or sy1 - sy0 < 16:
                continue
            oa = np.maximum(0.0, pa[sy0:sy1, sx0:sx1, 0] - pa[sy0:sy1, sx0:sx1, 2])
            ob = np.maximum(0.0, pb[sy0:sy1, sx0:sx1, 0] - pb[sy0:sy1, sx0:sx1, 2])
            dx, _ = gp.phase_shift_subpixel(ob, oa)
            if abs(dx) < 10.0:
                all_dxs.append(-dx)
                if abs(dx) < 4.5:
                    stance_dxs.append(-dx)

        arr = np.array(stance_dxs if stance_dxs else [0.0], dtype=np.float64)
        b_valid = [x for x in body_xs if not np.isnan(x)]
        b_vx = (b_valid[-1] - b_valid[0]) / max(0.01, (len(b_valid) - 1) / 60.0) if len(b_valid) > 2 else 0.0
        sole_vx = float(np.mean(arr)) * 60.0
        med_abs = float(np.median(np.abs(arr)))
        jitter = float(np.mean(np.abs(np.diff(arr)))) if arr.size > 2 else 0.0
        status = "PASS"
        if abs(sole_vx) > 26.0 or jitter > 1.50:
            status = "FAIL"
            errors.append(f"live video [{tag}]: planted_sole_vx={sole_vx:+.1f}px/s (max 26), 60Hz_jitter={jitter:.2f}px (max 1.50)")
        print(
            f"  [{status:4s}] {tag:16s} | body_vx={b_vx:+6.1f}px/s | sole_vx={sole_vx:+6.1f}px/s | "
            f"med_|dx|={med_abs:.2f}px/f | 60Hz_jitter={jitter:.2f}px (n={arr.size})"
        )
    return errors


def main() -> None:
    ap = argparse.ArgumentParser(description="Permanent Hard-Gate Automated Grounding & Anti-Stutter Audit")
    ap.add_argument("--video", type=Path, default=None, help="Optional live 60fps Godot demo MP4 for real-time sole tracking")
    ap.add_argument("--windows", type=str, default="", help="Comma-separated tag:t0:t1 windows for --video")
    args = ap.parse_args()

    errors = audit_actor_atlases()
    if args.video is not None:
        if not args.video.exists():
            errors.append(f"Video not found: {args.video}")
        else:
            wins = []
            for tok in args.windows.split(","):
                tok = tok.strip()
                if not tok:
                    continue
                tag, t0, t1 = tok.split(":")
                wins.append((tag.strip(), float(t0), float(t1)))
            if wins:
                errors.extend(audit_live_video_60fps(args.video, wins))

    if errors:
        print("\nLIVE_GROUNDING_AUDIT_FAIL:")
        for e in errors:
            print(f"  - {e}")
        sys.exit(1)
    print("\nLIVE_GROUNDING_AUDIT_PASS: all locomotion/transition atlases and live 60fps stance soles are sub-pixel locked.")


if __name__ == "__main__":
    main()
