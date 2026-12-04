#!/usr/bin/env python3
"""
tools/update_speech_anchors.py — Backfill & Verify Automated Speech Anchors Across All Character Atlases.

Reads every packed `atlas.json` under `godot_project/assets/omni_*` (excluding `omni_cutscenes`),
auto-computes exact local-atlas `head_rect`, `body_rect`, `mouth_pos`, and `frame_mouths` using
`game_pipeline.compute_speech_anchor_from_alpha()`, writes `speech_anchor` back into `atlas.json`,
and saves a visual verification contact sheet in `assets_raw/audit/speech_anchors_verify.png`.
"""
from __future__ import annotations
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import game_pipeline as gp

ASSETS = gp.GODOT_ASSETS
AUDIT_DIR = gp.AUDIT_DIR


def extract_alpha_samples_from_atlas(clip_dir: Path, meta: dict):
    ow, oh = int(meta["orig_w"]), int(meta["orig_h"])
    frames = meta.get("frames", [])
    if not frames:
        return None, None
    pages = {}
    for pid, pname in enumerate(meta.get("pages", [])):
        p = clip_dir / pname
        if p.exists():
            pages[pid] = Image.open(p).convert("RGBA")
    if not pages:
        return None, None

    samples = []
    frame0_rgba = None
    for fm in frames:
        pid = int(fm["p"])
        if pid not in pages:
            continue
        crop = pages[pid].crop((fm["x"], fm["y"], fm["x"] + fm["w"], fm["y"] + fm["h"]))
        canvas = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
        canvas.paste(crop, (fm["ox"], fm["oy"]))
        if frame0_rgba is None:
            frame0_rgba = canvas
        samples.append(np.array(canvas)[:, :, 3])
    if not samples:
        return None, None
    return np.stack(samples, axis=0), frame0_rgba


def main() -> None:
    if not ASSETS.exists():
        print("No godot_project/assets directory yet — nothing to update.")
        return
    actor_dirs = [
        d for d in sorted(ASSETS.glob("omni_*"))
        if d.is_dir() and d.name != "omni_cutscenes"
    ]
    updated = 0
    previews = []

    for adir in actor_dirs:
        clip_jsons = sorted(adir.glob("*/atlas.json"))
        picked_preview = None
        for cj in clip_jsons:
            cdir = cj.parent
            meta = json.loads(cj.read_text(encoding="utf-8"))
            stack, f0 = extract_alpha_samples_from_atlas(cdir, meta)
            if stack is None:
                continue
            anchor = gp.compute_speech_anchor_from_alpha(stack)
            meta["speech_anchor"] = anchor
            cj.write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
            updated += 1
            if picked_preview is None or cdir.name in ("idle_calm", "idle", "talk"):
                picked_preview = (f"{adir.name}/{cdir.name}", f0, anchor)
        if picked_preview:
            previews.append(picked_preview)
            lbl, _, anc = picked_preview
            print(f"  [ANCHOR] {lbl:26s} head={anc['head_rect']} mouth={anc['mouth_pos']}")

    if not previews:
        print(f"UPDATED {updated} atlas.json files (no character atlases present yet).")
        return

    tile_w, tile_h = 380, 440
    sheet = Image.new("RGB", (tile_w * len(previews), tile_h), (26, 28, 32))
    draw = ImageDraw.Draw(sheet)
    for i, (lbl, rgba, anc) in enumerate(previews):
        x_off = i * tile_w
        draw.rectangle([x_off + 6, 36, x_off + tile_w - 6, tile_h - 6], fill=(42, 46, 52), outline=(95, 130, 132))
        ow, oh = rgba.size
        sc = min((tile_w - 28) / ow, (tile_h - 56) / oh)
        nw, nh = max(1, int(ow * sc)), max(1, int(oh * sc))
        px = x_off + (tile_w - nw) // 2
        py = 42 + (tile_h - 54 - nh) // 2
        resized = rgba.resize((nw, nh), Image.LANCZOS)
        sheet.paste(resized, (px, py), resized)

        def tx(x, y):
            return (px + x * sc, py + y * sc)

        br = anc["body_rect"]
        draw.rectangle([tx(br[0], br[1]), tx(br[0] + br[2], br[1] + br[3])], outline=(80, 170, 255), width=2)
        hr = anc["head_rect"]
        draw.rectangle([tx(hr[0], hr[1]), tx(hr[0] + hr[2], hr[1] + hr[3])], outline=(80, 255, 110), width=3)
        mx, my = tx(anc["mouth_pos"][0], anc["mouth_pos"][1])
        draw.ellipse([mx - 6, my - 6, mx + 6, my + 6], fill=(255, 65, 55), outline=(255, 255, 255), width=2)
        draw.text((x_off + 12, 10), lbl, fill=(245, 238, 220))

    out_p = AUDIT_DIR / "speech_anchors_verify.png"
    sheet.save(out_p)
    print(f"UPDATED {updated} atlas.json files -> verification sheet: {out_p}")


if __name__ == "__main__":
    main()
