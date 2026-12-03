# Art, Character, Scene & Mechanics Bible

> Living design bible — keep updated per commit with tracked `docs/reference_art/` keyframes, scene scale tables, UI patterns, and mechanics contracts.

## 1. Visual Direction & Palette
- *TBD — define artistic style, linework thickness, color palette, and lighting language here.*

## 2. Characters (Canonical Reference Art & Scale)
| Character | Reference Keyframe (`docs/reference_art/`) | Chroma Key | Scale / Height Spec | Voice (`CANONICAL_VOICES`) |
| :--- | :--- | :--- | :--- | :--- |
| *Protagonist* | `docs/reference_art/char_protagonist.png` | `#00FF00` | TBD | TBD |

## 3. Scenes & Layering Architecture
| Scene ID | Master Plate (`1920x1080`) | Foreground Occluders (`*_fg_*.png`) | Ambient Video (`*_bg.ogv`) | Sky / FX Masks |
| :--- | :--- | :--- | :--- | :--- |
| *Opening Scene* | TBD | TBD | TBD | TBD |

## 4. UI & Controls Architecture
- Auto-hiding top pull-out menu drawer + bottom inventory drawer (`TopMenuDrawer`, inventory satchel).
- Fullscreen & resolution settings persisted in `user://settings.cfg` (skipped in `--qa-capture`).
- Illustrated 16:9 thumbnail Save / Load ledger + Continue + Autosave (`SaveLoadManager`, `SaveLoadModal`).
- Dual Mouse + Keyboard (`WASD` walk/item cursor, `Hold Space + W/S/A/D/Tab`, `Tab` pouch browse) support.
