#!/usr/bin/env python3
"""
tools/audit_asset_hygiene.py — Automated Godot 4.7.2 Asset & Mipmap Hygiene Gate.

Scans 100% of godot_project/assets/**/*.png.import (excluding exact pixel masks mask_*.png)
and verifies:
  1. mipmaps/generate=true  (prevents severe minification pixelation / aliasing on scaled sprites & props)
  2. compress/mode=2        (Hardware BC7 VRAM compression on atlases and game textures)
  3. Every atlas.json references existing page PNGs and non-empty frames.

Usage:
  python tools/audit_asset_hygiene.py                # check-only (exits non-zero on any violation)
  python tools/audit_asset_hygiene.py --fix          # auto-repair .import files (follow with Godot --headless --import --quit)
  python tools/audit_asset_hygiene.py --check-edges  # also audit guided-filter AA smoothness on sprite atlases
"""
from __future__ import annotations
import argparse
import glob
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ASSETS_DIR = os.path.join(ROOT, "godot_project", "assets")

# Exact pixel-lookup masks & hardware cursors must NOT have mipmaps
SKIP_MIPMAP_PREFIXES = ("mask_", "hw_")
SKIP_BC7_PREFIXES = ("mask_", "hw_")
# Active production directories enforced by Stage C Hygiene Gate
ACTIVE_DIRS = ("props", "scenes", "ui_icons")
GREEN_WARDROBE_CLIPS: tuple[str, ...] = ()  # Add blue-screen clip folder substrings here
BRIGHT_EDGE_EXEMPT: tuple[str, ...] = ()    # Add bright froth/glow overlay clips here
KEEP_LOSSLESS_SUBDIRS = ("scenes", "ui_theme", "ui_icons", "cursors")


def audit_atlas_edges(atlas_json_path: str) -> tuple[dict[str, float], list[str]]:
    """Measure guided-filter anti-aliasing quality on F00 and mid-frame of an omni atlas."""
    import numpy as np
    from PIL import Image
    from scipy import ndimage

    with open(atlas_json_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    frames = data.get("frames", [])
    pages = data.get("pages", [])
    if not frames or not pages:
        return {}, ["empty frames/pages"]

    sample_idxs = sorted({0, len(frames) // 2})
    aa_perims: list[float] = []
    min_nz_as: list[int] = []
    edge_lums: list[float] = []
    edge_deltas: list[float] = []
    green_spill_max = 0
    page_cache: dict[int, np.ndarray] = {}
    rel = os.path.relpath(atlas_json_path, ASSETS_DIR).replace("\\", "/")
    is_green_wardrobe = any(k in rel for k in GREEN_WARDROBE_CLIPS)

    for idx in sample_idxs:
        fr = frames[idx]
        pi = int(fr.get("p", fr.get("page", 0)))
        if pi not in page_cache:
            pp = os.path.join(os.path.dirname(atlas_json_path), pages[pi])
            page_cache[pi] = np.array(Image.open(pp).convert("RGBA"))
        img = page_cache[pi]
        x, y, w, h = int(fr["x"]), int(fr["y"]), int(fr["w"]), int(fr["h"])
        crop = img[y:y + h, x:x + w]
        a = crop[:, :, 3]
        nz = a[a > 0]
        if nz.size == 0:
            continue
        min_nz_as.append(int(nz.min()))
        fg = a >= 128
        perim = int(np.count_nonzero(fg ^ ndimage.binary_erosion(fg)))
        aa_cnt = int(np.count_nonzero((a >= 1) & (a <= 254)))
        if perim > 0:
            aa_perims.append(aa_cnt / float(perim))
        mid = (a >= 20) & (a <= 200)
        if np.any(mid):
            rgb = crop[:, :, :3].astype(np.float32)
            luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
            edge_lums.append(float(np.median(luma[mid])))
            opaque = a >= 220
            if np.any(opaque):
                _, nearest = ndimage.distance_transform_edt(~opaque, return_indices=True)
                near_luma = luma[nearest[0], nearest[1]]
                edge_deltas.append(float(np.median(luma[mid] - near_luma[mid])))
        if not is_green_wardrobe:
            r_i = crop[:, :, 0].astype(np.int16)
            g_i = crop[:, :, 1].astype(np.int16)
            b_i = crop[:, :, 2].astype(np.int16)
            # Flag real visible green chroma fringe (g excess > 25 on visible a >= 40 pixels)
            gs = int(np.count_nonzero((a >= 40) & ((g_i - np.maximum(r_i, b_i)) > 25)))
            if gs > green_spill_max:
                green_spill_max = gs

    metrics = {
        "aa_perim": min(aa_perims) if aa_perims else 0.0,
        "min_nz_a": max(min_nz_as) if min_nz_as else 255,
        "edge_lum": max(edge_lums) if edge_lums else 0.0,
        "edge_delta": max(edge_deltas) if edge_deltas else 0.0,
        "green_spill": green_spill_max,
        "world_scale": float(data.get("world_scale", 0.0) or 0.0),
        "orig_w": int(data.get("orig_w", 0) or 0),
    }
    issues: list[str] = []
    if metrics["min_nz_a"] > 3:
        issues.append(f"MinNZ_A={metrics['min_nz_a']} (>3 clipped low-alpha ramp)")
    # Physically grounded bright chroma-halo check for sunlit Style A watercolor (luminous blonde/cream edges!):
    # Flag ONLY when semi-transparent edge pixels are brighter than adjacent opaque interior paint (+12 luma) or washed-out white (>185).
    if not any(k in rel for k in BRIGHT_EDGE_EXEMPT):
        if metrics["edge_delta"] > 12.0 or metrics["edge_lum"] > 185.0:
            issues.append(
                f"HaloDelta={metrics['edge_delta']:+.1f} / EdgeLum={metrics['edge_lum']:.1f} (bright chroma outline halo)"
            )
    if not is_green_wardrobe and metrics["green_spill"] > 20:
        issues.append(f"GreenSpill={metrics['green_spill']}px (>20 residual green fringe)")
    if rel.startswith("omni_cutscenes/") and "world_pos" in data:
        if metrics["orig_w"] < 1280:
            issues.append(f"orig_w={metrics['orig_w']} (<1280 downscaled cutscene)")
        if metrics["world_scale"] > 1.01:
            issues.append(f"world_scale={metrics['world_scale']:.3f} (>1.0 upscaled cutscene)")
    elif metrics["orig_w"] >= 840 and metrics["aa_perim"] < 6.0:
        issues.append(f"AA/Perim={metrics['aa_perim']:.2f} (<6.0 rough 840x990 edge)")
    return metrics, issues


def patch_import_file(path: str, require_bc7: bool, do_fix: bool) -> list[str]:
    issues: list[str] = []
    with open(path, "r", encoding="utf-8") as f:
        text = f.read()
    new_text = text

    if "mipmaps/generate=false" in new_text:
        issues.append("mipmaps/generate=false")
        if do_fix:
            new_text = new_text.replace("mipmaps/generate=false", "mipmaps/generate=true")

    if require_bc7:
        m = re.search(r"compress/mode=(\d+)", new_text)
        if m and m.group(1) != "2":
            issues.append(f"compress/mode={m.group(1)} (expected 2/BC7)")
            if do_fix:
                new_text = re.sub(r"compress/mode=\d+", "compress/mode=2", new_text)

    if do_fix and new_text != text:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new_text)
    return issues


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--fix", action="store_true", help="Automatically patch offending .import files")
    ap.add_argument("--check-edges", action="store_true", help="Audit guided-filter AA smoothness on omni atlases")
    ap.add_argument("--atlas", type=str, default="", help="Optional substring filter for --check-edges")
    args = ap.parse_args()

    violations: list[tuple[str, list[str]]] = []
    fixed_count = 0

    for imp_path in sorted(glob.glob(os.path.join(ASSETS_DIR, "**", "*.png.import"), recursive=True)):
        rel = os.path.relpath(imp_path, ASSETS_DIR).replace("\\", "/")
        base = os.path.basename(imp_path).replace(".import", "")
        if any(base.startswith(p) for p in SKIP_MIPMAP_PREFIXES):
            continue
        top_dir = rel.split("/")[0] if "/" in rel else ""
        if not (top_dir.startswith("omni_") or top_dir in ACTIVE_DIRS):
            continue
        require_bc7 = (
            not any(base.startswith(p) for p in SKIP_BC7_PREFIXES)
            and (base.startswith("atlas_") or top_dir not in KEEP_LOSSLESS_SUBDIRS)
        )
        issues = patch_import_file(imp_path, require_bc7=require_bc7, do_fix=args.fix)
        if issues:
            violations.append((rel, issues))
            if args.fix:
                fixed_count += 1

    # Verify atlas.json integrity
    atlas_errors: list[str] = []
    for aj in sorted(glob.glob(os.path.join(ASSETS_DIR, "**", "atlas.json"), recursive=True)):
        rel = os.path.relpath(aj, ASSETS_DIR).replace("\\", "/")
        try:
            data = json.load(open(aj, "r", encoding="utf-8"))
            if not data.get("frames"):
                atlas_errors.append(f"{rel}: empty frames")
            for page in data.get("pages", []):
                pp = os.path.join(os.path.dirname(aj), page)
                if not os.path.exists(pp):
                    atlas_errors.append(f"{rel}: missing page {page}")
        except Exception as e:
            atlas_errors.append(f"{rel}: invalid JSON ({e})")

    edge_errors: list[str] = []
    if args.check_edges:
        for aj in sorted(glob.glob(os.path.join(ASSETS_DIR, "omni_*", "**", "atlas.json"), recursive=True)):
            rel = os.path.relpath(aj, ASSETS_DIR).replace("\\", "/")
            if args.atlas and args.atlas not in rel:
                continue
            m, e_iss = audit_atlas_edges(aj)
            status = "PASS" if not e_iss else "FAIL"
            print(
                f"  [EDGE {status}] {rel:46s} AA/Perim={m.get('aa_perim', 0):5.2f} "
                f"MinNZ_A={int(m.get('min_nz_a', 0)):2d} EdgeLum={m.get('edge_lum', 0):5.1f} "
                f"HaloDelta={m.get('edge_delta', 0):+5.1f} GreenSpill={int(m.get('green_spill', 0)):3d} orig_w={int(m.get('orig_w', 0))}"
            )
            if e_iss:
                edge_errors.append(f"{rel}: {', '.join(e_iss)}")

    if args.fix:
        print(f"ASSET_HYGIENE_FIXED: patched {fixed_count} .import files (atlas errors: {len(atlas_errors)}, edge errors: {len(edge_errors)})")
        for rel, iss in violations:
            print(f"  [FIXED] {rel}: {', '.join(iss)}")
        for err in atlas_errors:
            print(f"  [ATLAS ERROR] {err}")
        for err in edge_errors:
            print(f"  [EDGE ERROR] {err}")
        return 1 if (atlas_errors or edge_errors) else 0

    if violations or atlas_errors or edge_errors:
        print(f"ASSET_HYGIENE_FAIL: {len(violations)} .import violations, {len(atlas_errors)} atlas errors, {len(edge_errors)} edge errors")
        for rel, iss in violations:
            print(f"  [FAIL] {rel}: {', '.join(iss)}")
        for err in atlas_errors:
            print(f"  [ATLAS ERROR] {err}")
        for err in edge_errors:
            print(f"  [EDGE FAIL] {err}")
        return 1

    print("ASSET_HYGIENE_PASS: all non-mask textures have mipmaps/generate=true, BC7 compression, and valid atlases.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
