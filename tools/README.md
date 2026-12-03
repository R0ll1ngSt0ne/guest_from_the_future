# Tools Inventory (`tools/`)

Classify every script added to `tools/` below as **Active Reusable Pipeline**, **Reusable Asset Template**, or **Legacy Historical Archive**.

## Active Reusable Pipeline
- `tools/game_pipeline.py` — Shared API key loaders, Gemini Omni 1.2 Flash generation, Seedream 5.5 edit/layerize, guided-filter chroma-key & despill, atlas packing, root-motion calibration, and `gpt-6.2-astra` vision QA critic.
- `tools/audit_agent_config.py` — Automated Antigravity rules & skills size/routing validator (`AGENT_CONFIG_PASS`).
- `tools/audit_asset_hygiene.py` — Automated Godot BC7/mipmap, atlas integrity, and guided-filter edge smoothness auditor (`ASSET_HYGIENE_PASS`).
