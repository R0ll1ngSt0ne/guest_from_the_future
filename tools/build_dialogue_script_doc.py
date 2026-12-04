#!/usr/bin/env python3
"""
tools/build_dialogue_script_doc.py — Single-Source-of-Truth Dialogue Script & Voice Direction Generator.

Reads `godot_project/assets/audio/vo_manifest.json`, `rhubarb_lipsync.json`, and
`tools/game_pipeline.py:CANONICAL_VOICES`, backfills canonical voice metadata into `vo_manifest.json`,
and regenerates `docs/DIALOGUE_SCRIPT.md` organized cleanly by Scene & Narrative Beat.
"""
from __future__ import annotations
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import game_pipeline as gp

MF_PATH = gp.GODOT_ASSETS / "audio" / "vo_manifest.json"
RH_PATH = gp.GODOT_ASSETS / "audio" / "rhubarb_lipsync.json"
OUT_DOC = gp.ROOT / "docs" / "DIALOGUE_SCRIPT.md"

SECTION_ORDER = [
    ("Scene 1 — CosmoZoo Arrival Terrace", lambda lid: lid.startswith(("s01_", "terrace_"))),
    ("Scene 2 — Pegasus Bio-Deck & Bridge", lambda lid: lid.startswith(("s02_", "pegasus_"))),
    ("Scene 3 — Palaputra Bazaar & Mirror Glade", lambda lid: lid.startswith(("s03_", "palaputra_"))),
    ("Inventory Examine & Combine Quips", lambda lid: lid.startswith("inv_")),
    ("Generic & Fallback Responses", lambda lid: lid.startswith("gen_")),
]


def _parse_emotion(tts_text: str) -> str:
    m = re.match(r"^\s*\[([^\]]+)\]", tts_text or "")
    return m.group(1).strip() if m else "neutral"


def _fmt_settings(vs: dict) -> str:
    if not vs:
        return "default"
    return ", ".join(f"`{k}={v}`" for k, v in vs.items())


def main() -> None:
    if not MF_PATH.exists():
        print(f"No {MF_PATH} yet — generating placeholder docs/DIALOGUE_SCRIPT.md.")
        mf: dict = {}
    else:
        mf = json.loads(MF_PATH.read_text(encoding="utf-8"))
    rh = json.loads(RH_PATH.read_text(encoding="utf-8")) if RH_PATH.exists() else {}

    for lid, info in mf.items():
        spk = info.get("speaker", "alisa")
        vc = gp.CANONICAL_VOICES.get(spk, {})
        tts_text = info.get("tts_text") or info.get("subtitle", "")
        info["tts_text"] = tts_text
        info["emotion"] = _parse_emotion(tts_text)
        if vc:
            info["voice_id"] = vc.get("voice_id", info.get("voice_id", ""))
            info["voice_name"] = vc.get("voice_name", info.get("voice_name", ""))
            info["model"] = vc.get("model_id", "eleven_v4")
            info["voice_settings"] = vc.get("voice_settings", {})
        if lid in rh and "duration" in rh[lid]:
            info["duration"] = round(float(rh[lid]["duration"]), 2)

    if MF_PATH.exists():
        MF_PATH.write_text(json.dumps(mf, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    lines_md = [
        "# Complete Dialogue Script & Voice Direction (`docs/DIALOGUE_SCRIPT.md`)",
        "",
        "> Auto-generated from `godot_project/assets/audio/vo_manifest.json`, `rhubarb_lipsync.json`, and `tools/game_pipeline.py:CANONICAL_VOICES`.",
        "> Run `python tools/build_dialogue_script_doc.py` after every VO update.",
        "",
        "## Canonical Voice Cast (`eleven_v4`)",
        "",
        "| Speaker (`char_id`) | Voice Name | Voice ID | Settings |",
        "| :--- | :--- | :--- | :--- |",
    ]
    if gp.CANONICAL_VOICES:
        for spk, vc in gp.CANONICAL_VOICES.items():
            lines_md.append(
                f"| `{spk}` | {vc.get('voice_name', 'TBD')} | `{vc.get('voice_id', 'TBD')}` | {_fmt_settings(vc.get('voice_settings', {}))} |"
            )
    else:
        lines_md.append("| *(Pending voice casting)* | — | — | Populate `CANONICAL_VOICES` in `tools/game_pipeline.py` |")

    assigned: set[str] = set()
    for sec_title, pred in SECTION_ORDER:
        sec_ids = [lid for lid in sorted(mf.keys()) if lid not in assigned and pred(lid)]
        if not sec_ids:
            continue
        lines_md += ["", f"## {sec_title}", "", "| Line ID | Speaker | Emotion | Dur | Subtitle |", "| :--- | :--- | :--- | ---: | :--- |"]
        for lid in sec_ids:
            assigned.add(lid)
            info = mf[lid]
            dur = f"{info.get('duration', 0.0):.2f}s" if info.get("duration") else "—"
            sub = str(info.get("subtitle", "")).replace("|", "\\|")
            lines_md.append(f"| `{lid}` | `{info.get('speaker', '')}` | `{info.get('emotion', 'neutral')}` | {dur} | {sub} |")

    leftovers = [lid for lid in sorted(mf.keys()) if lid not in assigned]
    if leftovers:
        lines_md += ["", "## Other Dialogue Lines", "", "| Line ID | Speaker | Emotion | Dur | Subtitle |", "| :--- | :--- | :--- | ---: | :--- |"]
        for lid in leftovers:
            info = mf[lid]
            dur = f"{info.get('duration', 0.0):.2f}s" if info.get("duration") else "—"
            sub = str(info.get("subtitle", "")).replace("|", "\\|")
            lines_md.append(f"| `{lid}` | `{info.get('speaker', '')}` | `{info.get('emotion', 'neutral')}` | {dur} | {sub} |")

    OUT_DOC.parent.mkdir(parents=True, exist_ok=True)
    OUT_DOC.write_text("\n".join(lines_md) + "\n", encoding="utf-8")
    print(f"WROTE {OUT_DOC} ({len(mf)} lines across {len(gp.CANONICAL_VOICES)} cast voices)")


if __name__ == "__main__":
    main()
