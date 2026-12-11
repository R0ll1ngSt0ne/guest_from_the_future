# Art, Character, Scene & Mechanics Bible

> Living design bible — keep updated per commit with tracked `docs/reference_art/` keyframes, scene scale tables, UI patterns, and mechanics contracts.

## 1. Visual Direction & Palette (Locked: Style A — European Editorial Pen-and-Watercolor Retro-Futurism)

- **Master Style Anchor (Immutable Versioned — NEVER Overwrite):** Active pointer updated strictly to the latest approved versioned file in `docs/reference_art/style_anchors/` **LOCKED ACTIVE MASTER:** [`docs/reference_art/style_anchors/style_anchor_scene1_v6a_v1_watercolor.png`](reference_art/style_anchors/style_anchor_scene1_v6a_v1_watercolor.png) (exact `v1` luminous watercolor match, `p5=57.9`, `sat_mean=32.8%`; full traceable ledger in [`docs/STYLE_ANCHOR_HISTORY.md`](STYLE_ANCHOR_HISTORY.md)).
- **True-Scale Core Cast Anchor:** [`docs/reference_art/cast_lineup_core4.png`](reference_art/cast_lineup_core4.png) & [`docs/reference_art/cast_overview_12.png`](reference_art/cast_overview_12.png).
- **Artistic Lineage & Craft:**
  - 1970s European / Gennady Kalinovsky & Ronald Searle fine charcoal fountain-pen linework with delicate hatching, layered with sunlit translucent watercolor washes on crisp bright paper.
  - **World Tone (Post-Scarcity Utopian Sci-Fi):** Bright, optimistic 22nd-century Earth where equality, ecological abundance, and open-access interstellar travel belong to everyone—even a curious 10-year-old. Zero Soviet ideological iconography, zero military insignia, zero cyberpunk gloom.
  - **Selective Retro-Futurism (Zero Steampunk / Zero Gadget Overload):**
    - Spacefaring scientists & explorers carry tasteful, understated 1960s–70s retro-futuristic touches (Alisa's rounded shell backpack & wrist-comm, Professor Rrrr's minimal translucent translator ring-collar, Seleznyov's cream-and-teal CosmoZoo field jacket & botanical scanner, Gromozeka's cream-and-teal modular explorer suit).
    - Everyday ship crew, merchants, and visitors wear relaxed woven fabrics (cotton, linen, knit, canvas) free of glowing neon LED clutter or Victorian brass steampunk.
    - Wild alien creatures (`Govorun`, `Indikator`, `Kustik`) stay 100% natural, organic, and gadget-free (zero metal wings, cybernetics, or wearables).
- **Canonical Palette:**
  - Sunlit Cream / Ivory (`#FAF6EC` – `#EDE2CC`), Space-Age Turquoise-Teal (`#3A898C` – `#66B3B0`), Warm Coral-Vermilion (`#D85A3F`), Sunny Ochre (`#D89A3C`), Dusty Slate-Blue Shadows (`#5A6E82`), Fresh Botanical Sage (`#7E9A6E`), Warm Charcoal Ink (`#2C2926`).
- **Hard Guardrails:** Strictly NO anime/chibi eyes, NO Pixar/Disney CGI cuteness, NO cartoon copying, NO steampunk tweed/brass gears, NO sepia vintage monochrome. Always anchor every new character/scene directly to `docs/reference_art/style_anchor_scene1.png`.
- **Canonical Production Model Stack (CRITICAL — Never Swap Art Models Silently!):**
  - **Style A Master Scenes, Sky Vehicles & Character Design Sheets:** **OpenAI `gpt-image-2.6-sunburst`** (`/v1/images/edits` anchored to `docs/reference_art/style_anchors/style_anchor_scene1_v6a_v1_watercolor.png`, `size="1536x1024"`, `quality="high"`, paid `OPENAI_API_KEY` — **always confirm cost with user before batches**). World sky props (e.g., `scene_01_taxi_near.png`, `scene_01_taxi_far.png`) are generated with `background="transparent"`, translucent glass-dome alpha, and packed at **exact `1:1` native 1080p pixels (`scale = 1.0`, crisp Mip-0)** — NEVER substitute `gemini-3-pro-image` for Style A watercolor scenes or props. Full-width wrought-iron balustrade terrace floor shadows (`scene_01_terrace_1080p.png`, `scene_01_balustrade_overlay.png`, `scene_01_left_pillar.png`) are unified across `x=0..1920` at one consistent down-left sun slope (`dx/dy = -2.18`, lavender-slate `blend_mul` ratio `vec3(0.675, 0.665, 0.718)`).
  - **Layered Scene Decomposition & Post-Layerize Cleanup:** **`fal.ai` `bytedance/seedream/v5.5/layerize`** (peeling clean inpainted `layer_00` + transparent RGBA layers) followed by **one surgical `bytedance/seedream/v5.5/edit`** (`auto_1K`, `~$0.05`) on `layer_00` to erase tiny static people from open plazas/stairs without adding negative prompts to the master painting.
  - **Isolated Character, Creature & Background Crowd Animation:** **Gemini Omni 1.2 Flash (`gemini-omni-1.2-flash`)** on pure `#00FF00` / `#0044FF` chroma-key + mandatory 300% tight face/eye contact-sheet audit before matting + He et al. guided-filter matting + sub-pixel FFT shoe-texture lock + `OmniActor.gd` **6-clip calm closed-mouth neutral locomotion suite** (`idle_calm`, upright neutral `walk_start` [24f], stutter-free 36f 2-step oppositional neutral `walk`, dual half-step zero-cut deceleration clips `walk_stop_L` [31f from `walk[0]`] & `walk_stop_R` [35f from `walk[18]`], and 35f fluid front-facing `180°` `turn` (arms relax naturally off waist, grounded single pivot step toward camera, brief 3-frame `~80 ms` head-turn blink, data-driven loose-arms walk handoff `turn[0..22] -> walk_start[22]` at `38 fps`, 300%-audited calm neutral eyes)) + `ProjectedShadow2D.gd` per-frame planted-sole midline pivot (`bot_px - 25.0`, `shadow_shear = -0.785, shadow_squash = 0.36`, `vec3(0.675, 0.665, 0.718)` 9-tap contact-hardening watercolor penumbra + cool-slate sole AO).
  - **Living Seamless-Loop Environments (`Tier 1–2`) & Real Frame-Animated Foreground Plants:** Reserve **`tools/wind_sway_2d.gdshader`** (`<= 0.75 px`, `$0.00` video budget) strictly for the separated building-free distant valley canopy (`scene_01_veg_distant.png`); animate close foreground flowers, broad leaves, and creeping conservatory wall vines as **real 42-frame `Veo 3.1` botanical sprite atlases** (`scene_01_anim_left_plants`, `scene_01_anim_fg_flowers`, `scene_01_anim_fg_leaves`) over a clean plant-free wall base; use regional `720p` **`Seedance 1.0 Pro`** (`camera_fixed=true`) with empirical cubic rail-fit extraction for true 3D-perspective curved-track monorail transit (`scene_01_monorail`).
  - **Audio Direction, Spatial SFX & Soundtrack:** Full 1981 OST analysis & modern Suno `v6` direction documented in [`docs/AUDIO_DIRECTION_AND_SUNO_PROMPTS.md`](AUDIO_DIRECTION_AND_SUNO_PROMPTS.md); terrace soundtrack via Suno `v6` (`terrace_music.mp3`) layered with realistic ElevenLabs 2D spatial SFX (`amb_terrace.mp3`, heel-synced stone footsteps `footstep_stone_0..3.mp3`, monorail/hover-taxi stereo passes, spaceport hum, and CosmoZoo biodome chimes).
  - **Independent Vision & Automated Physics QA:** **`tools/audit_living_scene.py`** (`LIVING_SCENE_AUDIT_PASS`) + **ChatGPT Connected App (`Antigravity Game QA`)** (`POST /v1/responses`, `gpt-6.1-terra`, `$0.00` OpenAI API spend) on native 1:1 multi-frame close-ups.

---

## 2. Characters (Canonical Reference Art, Chroma Keys & World-Scale Heights)

> **Full Bios, Personalities, Canonical Lore, Voice Direction & Relationships:** See [`docs/CHARACTER_DOSSIERS.md`](CHARACTER_DOSSIERS.md) for scene-planning dossiers on all 12 characters.
> **Perspective Height Contract (`tools/game_pipeline.py:CANONICAL_HEIGHT_M`):** NEVER eyeball character scale! Every scene defines `horizon_y`, an architectural ruler (`ref_y`, `ref_px_per_m` using railings `1.00–1.12 m`, tables `0.76 m`, counters `1.00 m`, doorways `2.10 m`), and verifies every standing/seated/kneeling character via `compute_perspective_height_px()` & `verify_scene_perspective_scales()` (`±8%` max error) + `check_scene_camera_headroom()` BEFORE painting or locking any gameplay scene plate.

All dialogue & VO launch in **English** first (`eleven_v4` + Rhubarb lip-sync).

| Character (`char_id`) | Reference Sheet (`docs/reference_art/`) | Chroma Key | Standing / Seated / Kneeling (`m`) | Ratio vs. Alisa | Role & Voice Direction (`CANONICAL_VOICES`) |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Alisa Seleznyova** (`alisa`) | [`char_alisa.png`](reference_art/char_alisa.png) | `#00FF00` | **`1.38 m`** / `1.02 m` / `0.86 m` | `1.00×` *(Ruler)* | Fearless, quick-witted 10-year-old playable lead; natural bright youthful voice, hates being patronized. |
| **Professor Rrrr** (`prof_rrrr`) | [`char_prof_rrrr.png`](reference_art/char_prof_rrrr.png) | `#00FF00` *(warm sage, `0%` overlap)* | **`0.34 m`** / `0.29 m` / `0.27 m` | `0.25×` | Kitten-sized tailless Brastak archaeologist (18 academies), solemn lilac eye, minimal translator collar; crisp pompous-yet-loyal British-academic tone. |
| **Prof. Igor Seleznyov** (`seleznyov`) | [`char_seleznyov.png`](reference_art/char_seleznyov.png) | `#00FF00` | **`1.84 m`** / `1.34 m` / `1.10 m` | `1.33×` | Alisa's father & CosmoZoo Director; warm, dryly ironic straight-man scientist. |
| **Gromozeka** (`gromozeka`) | [`char_gromozeka.png`](reference_art/char_gromozeka.png) | `#00FF00` | **`2.35 m`** / `1.74 m` / `1.53 m` | `1.70×` | Monumental four-armed ochre Chumarozan archaeologist ("walrus" silhouette, valerian lover, 3 tender hearts); booming, theatrical, meltingly sentimental baritone. |
| **Capt. Gennady Poloskov** (`poloskov`) | [`char_poloskov.png`](reference_art/char_poloskov.png) | `#00FF00` | **`1.72 m`** / `1.26 m` / `1.03 m` | `1.25×` | Quiet, unflappable civilian *Pegasus* captain; polite, calm, dryly humorous authority. |
| **Mechanic Zelyony** (`zelyony`) | [`char_zelyony.png`](reference_art/char_zelyony.png) | `#00FF00` | **`1.88 m`** / `1.37 m` / `1.13 m` | `1.36×` | Chief flight engineer Filidor Zelyony (propulsion specialist, radio officer & reluctant cook); cleanly groomed auburn beard, spotless *Pegasus* flight uniform, endearing sensible pessimist (*"Nothing good will come of this"*). |
| **Balthazar Faux** (`balthazar_faux`) | [`char_balthazar_faux.png`](reference_art/char_balthazar_faux.png) | `#00FF00` | **`1.64 m`** / `1.21 m` / `1.02 m` | `1.19×` | Eccentric "Everything for the Spy" curiosity barterer (English adaptation of *Fuuuks*); sly whispery theatrical trickster trading secrets for secrets. |
| **Govorun** (`govorun`) | [`char_govorun.png`](reference_art/char_govorun.png) | `#00FF00` | **`0.48 m`** *(perched)* | `0.35×` | Golden-crested white-and-ivory feathered interstellar talking bird (100% organic plumage, zero metal wings); sleepy literal-minded vocal-playback mimic. |
| **Indikator** (`indikator`) | [`char_indikator.png`](reference_art/char_indikator.png) | `#00FF00` / `#0044FF` *(emerald)* | **`0.46 m`** *(knee-high)* | `0.33×` | Non-speaking velvety color-emotion companion (emerald = truth, yellow scowl = lie, lilac = delight, slate = hurt); reactive diegetic lie-detector & hint compass. |
| **Kustik** (`kustik`) | [`char_kustik.png`](reference_art/char_kustik.png) | `#0044FF` *(green foliage)* | **`0.56 m`** *(crown)* | `0.41×` | Faceless walking botanical thistle-shrub; expresses mood purely through swaying twigs, blooming petals, or wilting posture. |
| **Veselchak U** (`veselchak_u`) | [`char_veselchak_u.png`](reference_art/char_veselchak_u.png) | `#00FF00` | **`1.72 m`** / `1.29 m` / `1.10 m` | `1.25×` | Rotund, sly, cowardly space-pirate accomplice; eerily sweet high-pitched theatrical voice. |
| **Krys (Disguised Archivist)** (`krys`) | [`char_krys.png`](reference_art/char_krys.png) | `#00FF00` | **`1.82 m`** / `1.33 m` / `1.09 m` | `1.32×` | Cold, rigid, mask-faced shapeshifting mastermind posing as a museum archivist, shadowed by his tiny faceted crystal spy-turtle drone. |

---

## 3. POC Vertical Slice — 3-Scene Layering Architecture

**Working Premise (English POC):** Original post-scarcity utopian sci-fi mystery inspired by Kir Bulychyov's *Alice's Journey*, *Alice's Birthday*, and *A Million Adventures*—following Alisa, Professor Rrrr, Professor Seleznyov, Gromozeka, and the *Pegasus* crew tracking a vanished explorer's clue carried by a wounded Govorun.

| Scene ID | Location | Master Plate (`1920x1080`) | Foreground Occluders (`*_fg_*.png`) | Strict-Whitelist Ambient Video (`*_bg.ogv`) | Core Puzzles & Dynamic Mechanics |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `scene_01_terrace` | **CosmoZoo Arrival Terrace** *(Sunlit Earth Hub)* | TBD (`style_anchor_scene1.png` v2b anchor) | Terrace balustrade, cafe table edge, foreground flower pots | Gliding elevated monorail, floating glass hover-taxis, drifting clouds, conservatory glass shimmer, valerian steam | Water & calm the **Kustik** (`ItemTargetAnimation`); adopt **Indikator**; decode **Govorun's** vocal-mimicry clue with **Professor Rrrr**; barter a secret with **Balthazar Faux** for the "fake" Invisibility Cap. |
| `scene_02_pegasus` | ***Pegasus* Bio-Deck & Bridge** *(Starship Hub)* | TBD | Circular aquatic tank rim, cargo crate frame, console sill | Orbital sky porthole parallax, bubbling aquatic alien tank caustics, subtle instrument indicators | Banter with **Zelyony** & **Poloskov**; scrub a charred star-chart backward in time on the **Retro-Time Rewind Tray**; unlock acoustic launch clearance via **Govorun's** vocal mimicry. |
| `scene_03_palaputra` | **Palaputra Bazaar & Mirror Glade** *(Off-World Climax)* | TBD | Alien bazaar stall arch, glowing Mirror Flower foreground stems | Alien skyline floating hostels, drifting spores & twilight sky reflections | Cross-examine disguised **Krys** watching **Indikator flash bright yellow** on lies; scrub **Mirror Flowers** to reveal hidden history; pull off the "fake" **Invisibility Cap** stealth-swap finale against **Veselchak U** & **Krys**. |

---

## 4. UI & Controls Architecture

- Auto-hiding top pull-out menu drawer + bottom explorer-pack inventory drawer (`TopMenuDrawer`, inventory satchel).
- Fullscreen & resolution settings persisted in `user://settings.cfg` (skipped in `--qa-capture`).
- Illustrated 16:9 thumbnail Save / Load ledger + Continue + Autosave (`SaveLoadManager`, `SaveLoadModal`).
- Dual Mouse + Keyboard (`WASD` walk/item cursor, `Hold Space + W/S/A/D/Tab`, `Tab` satchel browse) support.
- Distinct `Look` vs. `Use` vs. `Talk` vs. `Item-Combine` commentary with full ElevenLabs `eleven_v4` VO + Rhubarb lip-sync (`mouth_curve`), plus diegetic hints via **Indikator** color reactions and chatting with **Professor Rrrr** or **Dad**.
