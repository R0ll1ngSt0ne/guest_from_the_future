# Style Anchor Revision History & Traceability Ledger

> **Immutable Versioning Policy:** NEVER overwrite a historical style anchor file. Every revision is archived permanently under [`docs/reference_art/style_anchors/`](reference_art/style_anchors/) with an explicit version suffix (`style_anchor_scene1_v<N>.png`), and [`docs/ART_AND_DESIGN_BIBLE.md`](ART_AND_DESIGN_BIBLE.md) always points to the **latest approved versioned filename** so any change can be audited, reproduced, or rolled back cleanly.

---

## Revision Table & Quantitative Watercolor Metrics

All luminance (`p5`, `p15`, `p50`, `std` on `0..255`) and HSV saturation (`sat_mean`, `sat_p90` in `%`) metrics are measured on full-frame `1536x1024` masters so tonal/watercolor drift against original **`v1`** is immediately visible.

| Version | Archived File (`docs/reference_art/style_anchors/`) | Model / Method | Exact Inputs & Parameters | Luminance (`p5` / `p15` / `p50` / `std`) | Saturation (`mean` / `p90`) | Status & Notes |
| :---: | :--- | :--- | :--- | :---: | :---: | :--- |
| **`v1`** | [`style_anchor_scene1_v1.png`](reference_art/style_anchors/style_anchor_scene1_v1.png) | OpenAI `gpt-image-2.6-sunburst` (`images/generations`) | Text-to-image (`r2_A_kalinovsky_editorial_ink`, `1536x1024`, `high`) | **`57.9` / `84.8` / `148.5` / `49.6`** | **`32.7%` / `56.1%`** | **Original Approved Style A Watercolor Benchmark.** Luminous airy Kalinovsky/Searle paper look; had steampunk straps/books & Yoda-like Rrrr. |
| **`v2`** | [`style_anchor_scene1_v2.png`](reference_art/style_anchors/style_anchor_scene1_v2.png) | OpenAI `gpt-image-2.6-sunburst` (`images/edits`) | `v1` + `cast_lineup_core4` + `char_prof_rrrr` + `char_kustik` + `char_govorun` (`1536x1024`, `high`) | `~86.7` (`p5` lifted) | Flattened | Updated cast to 22nd-century outfits & rounded-ear Rrrr; **rejected defects:** metal wing on Govorun + washed-out shadows. |
| **`v2b`** | [`style_anchor_scene1_v2b.png`](reference_art/style_anchors/style_anchor_scene1_v2b.png) | OpenAI `gpt-image-2.6-sunburst` (`images/edits`) | `v2` + `v1` (`1536x1024`, `high`) | Flatter than `v1` | Flatter than `v1` | Removed metal wing on Govorun; **rejected defect:** foreground depth still felt flatter than `v1`. |
| **`v3_raw`** | [`style_anchor_scene1_v3_raw.png`](reference_art/style_anchors/style_anchor_scene1_v3_raw.png) | OpenAI `gpt-image-2.6-sunburst` (`images/edits`) | `v1` + `cast_lineup_core4` + `char_prof_rrrr` + `char_kustik` (`1536x1024`, `high`) | `45.9` / `71.6` / `142.0` / `54.9` | `38.1%` / `68.3%` | Spotless calm Alisa, clean non-insectile shell backpack, untouched Indikator, organic Govorun, 4-armed Gromozeka; **defects:** Rrrr seated like a cat + over-dark/over-saturated vs `v1`. |
| **`v3b`** | [`style_anchor_scene1_v3b.png`](reference_art/style_anchors/style_anchor_scene1_v3b.png) | `v3_raw` + polygon splice from `v1` + `1024x1024` Sunburst Rrrr crop | Feathered polygon `[185..635]` + rounded box `[118,70,260,312]` | `48.0` (`p5`) | Over-saturated | Stood Rrrr upright; **defects discovered later:** polygon clipped/shifted Indikator (`x=165..185`) and box `y0=70` clipped top of Rrrr's head/ears (`y=46`). |
| **`v4`** | [`style_anchor_scene1_v4.png`](reference_art/style_anchors/style_anchor_scene1_v4.png) | OpenAI `gpt-image-2.6-sunburst` (`images/edits`, single pass) | Pristine `v1` + `cast_lineup_core4` + `char_prof_rrrr` + `char_kustik` (`1536x1024`, `high`) | `46.3` / `73.5` / `142.5` / `54.2` | Over-saturated | Zero splices, intact upright Rrrr & Indikator; **rejected defects:** Alisa expression turned sad/worried & backpack became segmented/insectile. |
| **`v5_pristine`** | [`style_anchor_scene1_v5_pristine.png`](reference_art/style_anchors/style_anchor_scene1_v5_pristine.png) | Deterministic sub-pixel composite (`$0` API) | Un-spliced `v3_raw` + sub-pixel aligned (`dx=-0.04px, dy=-0.01px`) upright Rrrr crop (`_rrrr_v3_crop_fixed.png`) with generous above-ear polygon (`y=30..326`, 4.5px feather) | `46.0` / `71.8` / `142.0` / `54.8` | `38.1%` / `68.3%` | Zero splice/ear damage, calm determined Alisa, clean backpack, untouched Indikator, organic Govorun; **defect vs `v1`:** inherited `v3_raw`'s heavier shading (`-12` `p5`) & higher saturation (`+12.2%` `p90`). |
| **`v6a`** *(LOCKED ACTIVE MASTER)* | [`style_anchor_scene1_v6a_v1_watercolor.png`](reference_art/style_anchors/style_anchor_scene1_v6a_v1_watercolor.png) | Deterministic CIE Lab Tone + Chroma Match (`$0` API) | `v5_pristine` matched via 201-point monotone quantile CDF on CIE `L*` and chroma `C*` + 50% `a*/b*` paper-warmth alignment directly to **`v1`** | **`57.9` / `84.8` / `148.7` / `49.7`** | **`32.8%` / `56.2%`** | **Exact `0.1`-pt tonal & watercolor-saturation parity with original `v1`**, keeping every spotless character upgrade from `v5_pristine` (zero splices/clipping). |
| **`v6b`** *(Candidate B)* | [`style_anchor_scene1_v6b_middle_ground.png`](reference_art/style_anchors/style_anchor_scene1_v6b_middle_ground.png) | Deterministic 50/50 CIE Lab Blend (`$0` API) | Exact 50% CIE Lab interpolation between `v6a` (exact `v1` watercolor) and `v5_pristine` | `52.0` / `78.1` / `145.3` / `52.2` | `35.4%` / `62.0%` | Clean middle ground between `v1`'s airy softness and `v5_pristine`'s slightly deeper contrast. |

---

## Exact Reproduction & Rollback Rules

1. **To roll back to any version:** Point [`docs/ART_AND_DESIGN_BIBLE.md`](ART_AND_DESIGN_BIBLE.md) (Section 1: Master Style Anchor) to the desired archived file in `docs/reference_art/style_anchors/style_anchor_scene1_v<N>.png` — never overwrite older files.
2. **To create a future revision (`v7+`):**
   - Always save to a brand-new versioned filename `docs/reference_art/style_anchors/style_anchor_scene1_v<N>.png`.
   - Record exact model, prompt/script, source inputs, and CIE Lab / luminance / saturation deltas vs `v1` in this table.
   - Visually inspect 250–400% zoom crops + run `Antigravity Game QA` (`gpt-6-luna`, `$0.00` API) BEFORE updating pointers in `docs/ART_AND_DESIGN_BIBLE.md`.
