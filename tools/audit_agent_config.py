#!/usr/bin/env python3
"""
tools/audit_agent_config.py — Automated Antigravity Rules & Skills Size/Routing Gate.

Enforces AGENTS.md Section 1 size and structure limits so rules are never silently
truncated by Antigravity's 24,000-byte per-file rule cap and every workspace skill
stays concise, well-formed, and routed from AGENTS.md:
  - AGENTS.md & any GEMINI.md / .agents/rules/*.md: <= 18,000 bytes (hard cap)
  - Aggregate always-on rules combined: <= 48,000 bytes
  - Every .agents/skills/<name>/SKILL.md:
      * <= 16,000 bytes and <= 350 lines
      * valid YAML frontmatter with `name` matching directory and `description` <= 350 chars
  - Bidirectional routing check between AGENTS.md and .agents/skills/*/SKILL.md

Usage:
  python tools/audit_agent_config.py
"""
from __future__ import annotations

import glob
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))

RULE_MAX_BYTES = 18_000
RULE_SOFT_BYTES = 12_000
AGGREGATE_RULES_MAX_BYTES = 48_000
SKILL_MAX_BYTES = 16_000
SKILL_SOFT_BYTES = 10_000
SKILL_MAX_LINES = 350
SKILL_DESC_MAX_CHARS = 350


def parse_frontmatter(text: str) -> tuple[dict[str, str], list[str]]:
    errors: list[str] = []
    m = re.match(r"\A---\r?\n(.*?)\r?\n---\r?\n", text, flags=re.DOTALL)
    if not m:
        return {}, ["missing YAML frontmatter block (--- ... ---)"]
    block = m.group(1)
    fields: dict[str, str] = {}
    lines = block.splitlines()
    i = 0
    while i < len(lines):
        line = lines[i]
        if not line.strip():
            i += 1
            continue
        km = re.match(r"^([A-Za-z0-9_-]+):\s*(.*)$", line)
        if not km:
            errors.append(f"unparseable frontmatter line: {line!r}")
            i += 1
            continue
        key, val = km.group(1), km.group(2).strip()
        if val in (">-", ">", "|-", "|"):
            buf: list[str] = []
            i += 1
            while i < len(lines) and (lines[i].startswith("  ") or not lines[i].strip()):
                buf.append(lines[i].strip())
                i += 1
            fields[key] = " ".join(x for x in buf if x).strip()
        else:
            fields[key] = val.strip("\"'")
            i += 1
    return fields, errors


def main() -> int:
    violations: list[str] = []
    warnings: list[str] = []

    # 1. Check always-on rule files
    rule_files: list[str] = []
    for candidate in ("AGENTS.md", "GEMINI.md"):
        p = os.path.join(ROOT, candidate)
        if os.path.isfile(p):
            rule_files.append(p)
    rule_files.extend(sorted(glob.glob(os.path.join(ROOT, ".agents", "rules", "*.md"))))

    if not any(os.path.basename(p) == "AGENTS.md" for p in rule_files):
        violations.append("AGENTS.md is missing at repository root")

    total_rule_bytes = 0
    for rp in rule_files:
        rel = os.path.relpath(rp, ROOT).replace("\\", "/")
        size = os.path.getsize(rp)
        total_rule_bytes += size
        if size > RULE_MAX_BYTES:
            violations.append(
                f"{rel}: {size:,} bytes exceeds hard cap {RULE_MAX_BYTES:,} bytes "
                f"(Antigravity truncates rule files at 24,000 bytes)"
            )
        elif size > RULE_SOFT_BYTES:
            warnings.append(f"{rel}: {size:,} bytes (above soft target {RULE_SOFT_BYTES:,} B; hard cap {RULE_MAX_BYTES:,} B)")

    if total_rule_bytes > AGGREGATE_RULES_MAX_BYTES:
        violations.append(
            f"Aggregate always-on rules: {total_rule_bytes:,} bytes exceeds cap {AGGREGATE_RULES_MAX_BYTES:,} bytes"
        )

    # 2. Check workspace skills under .agents/skills/*/SKILL.md
    skill_paths = sorted(glob.glob(os.path.join(ROOT, ".agents", "skills", "*", "SKILL.md")))
    discovered_rel_skills: set[str] = set()

    if not skill_paths:
        violations.append("No workspace skills found under .agents/skills/*/SKILL.md")

    for sp in skill_paths:
        rel = os.path.relpath(sp, ROOT).replace("\\", "/")
        discovered_rel_skills.add(rel)
        folder_name = os.path.basename(os.path.dirname(sp))
        size = os.path.getsize(sp)
        with open(sp, "r", encoding="utf-8") as f:
            text = f.read()
        line_count = len(text.splitlines())

        if size > SKILL_MAX_BYTES:
            violations.append(f"{rel}: {size:,} bytes exceeds hard cap {SKILL_MAX_BYTES:,} bytes")
        elif size > SKILL_SOFT_BYTES:
            warnings.append(f"{rel}: {size:,} bytes (above soft target {SKILL_SOFT_BYTES:,} B)")

        if line_count > SKILL_MAX_LINES:
            violations.append(f"{rel}: {line_count} lines exceeds hard cap {SKILL_MAX_LINES} lines")

        fm, fm_errs = parse_frontmatter(text)
        for err in fm_errs:
            violations.append(f"{rel}: {err}")
        name = fm.get("name", "")
        desc = fm.get("description", "")
        if not name:
            violations.append(f"{rel}: frontmatter missing `name`")
        elif name != folder_name:
            violations.append(f"{rel}: frontmatter `name` ({name!r}) != directory name ({folder_name!r})")
        if not desc:
            violations.append(f"{rel}: frontmatter missing `description`")
        elif len(desc) > SKILL_DESC_MAX_CHARS:
            violations.append(
                f"{rel}: frontmatter `description` is {len(desc)} chars (cap {SKILL_DESC_MAX_CHARS})"
            )

    # 3. Check bidirectional routing between AGENTS.md and .agents/skills/*/SKILL.md
    agents_path = os.path.join(ROOT, "AGENTS.md")
    if os.path.isfile(agents_path):
        with open(agents_path, "r", encoding="utf-8") as f:
            agents_text = f.read()
        referenced = set(re.findall(r"\.agents/skills/[A-Za-z0-9_-]+/SKILL\.md", agents_text))
        for ref in sorted(referenced):
            if not os.path.isfile(os.path.join(ROOT, ref)):
                violations.append(f"AGENTS.md references missing skill: {ref}")
        for disc in sorted(discovered_rel_skills):
            if disc not in referenced:
                violations.append(f"Orphaned skill not routed from AGENTS.md: {disc}")

    # Report
    print(f"Rules checked: {len(rule_files)} file(s), {total_rule_bytes:,} / {AGGREGATE_RULES_MAX_BYTES:,} aggregate bytes")
    for rp in rule_files:
        rel = os.path.relpath(rp, ROOT).replace("\\", "/")
        print(f"  [RULE]  {rel:35s} {os.path.getsize(rp):6,} / {RULE_MAX_BYTES:,} bytes")
    print(f"Skills checked: {len(skill_paths)} skill(s)")
    for sp in skill_paths:
        rel = os.path.relpath(sp, ROOT).replace("\\", "/")
        with open(sp, "r", encoding="utf-8") as f:
            lc = len(f.read().splitlines())
        print(f"  [SKILL] {rel:52s} {os.path.getsize(sp):6,} / {SKILL_MAX_BYTES:,} B | {lc:3d} / {SKILL_MAX_LINES} lines")

    for w in warnings:
        print(f"  [WARN]  {w}")

    if violations:
        print(f"\nAGENT_CONFIG_FAIL: {len(violations)} violation(s):")
        for v in violations:
            print(f"  [FAIL]  {v}")
        return 1

    print("\nAGENT_CONFIG_PASS: all always-on rules and workspace skills are within limits and cleanly routed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
