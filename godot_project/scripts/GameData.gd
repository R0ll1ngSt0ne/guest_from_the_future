extends RefCounted
class_name GameData

# Single Source of Truth for Guest from the Future (Godot 4.7.2 PoC):
#   - Canonical 12-character heights & architectural rulers (mirrors tools/game_pipeline.py)
#   - Style A editorial speaker accent colors for SpeechBalloon
#   - Data-driven music suites, ambience loops, inventory items, and ITEM_TARGET_ANIMATIONS
#   - Physically calibrated scene configs for the 3 POC vertical-slice locations

const START_SCENE_ID := "scene_01_terrace"

# Mirror of tools/game_pipeline.py:CANONICAL_HEIGHT_M & docs/ART_AND_DESIGN_BIBLE.md
const CANONICAL_HEIGHT_M := {
	"alisa":          {"standing_m": 1.38, "seated_mult": 0.74, "kneeling_mult": 0.62, "head_frac": 0.155},
	"prof_rrrr":      {"standing_m": 0.62, "seated_mult": 0.85, "kneeling_mult": 0.78, "head_frac": 0.340},
	"seleznyov":      {"standing_m": 1.84, "seated_mult": 0.73, "kneeling_mult": 0.60, "head_frac": 0.128},
	"gromozeka":      {"standing_m": 2.35, "seated_mult": 0.74, "kneeling_mult": 0.65, "head_frac": 0.210},
	"poloskov":       {"standing_m": 1.72, "seated_mult": 0.73, "kneeling_mult": 0.60, "head_frac": 0.130},
	"zelyony":        {"standing_m": 1.88, "seated_mult": 0.73, "kneeling_mult": 0.60, "head_frac": 0.132},
	"balthazar_faux": {"standing_m": 1.64, "seated_mult": 0.74, "kneeling_mult": 0.62, "head_frac": 0.138},
	"govorun":        {"standing_m": 0.48, "seated_mult": 0.90, "kneeling_mult": 0.85, "head_frac": 0.260},
	"indikator":      {"standing_m": 0.46, "seated_mult": 0.82, "kneeling_mult": 0.75, "head_frac": 0.320},
	"kustik":         {"standing_m": 0.56, "seated_mult": 0.85, "kneeling_mult": 0.72, "head_frac": 0.000},
	"veselchak_u":    {"standing_m": 1.72, "seated_mult": 0.75, "kneeling_mult": 0.64, "head_frac": 0.145},
	"krys":           {"standing_m": 1.82, "seated_mult": 0.73, "kneeling_mult": 0.60, "head_frac": 0.130},
}

const ARCHITECTURAL_RULERS_M := {
	"balustrade_low": 0.90,
	"balustrade_sky": 1.12,
	"cafe_table": 0.76,
	"bridge_console": 1.05,
	"counter": 1.00,
	"doorway": 2.10,
	"starship_hatch": 2.25,
}

# Speaker display labels & Style A watercolor-ink accent colors for SpeechBalloon
const VOICE_SPEAKERS := {
	"alisa":          {"display_name": "Alisa",           "accent_color": Color(0.847, 0.353, 0.247, 1.0)},
	"prof_rrrr":      {"display_name": "Professor Rrrr",  "accent_color": Color(0.460, 0.340, 0.580, 1.0)},
	"seleznyov":      {"display_name": "Prof. Seleznyov", "accent_color": Color(0.227, 0.537, 0.549, 1.0)},
	"gromozeka":      {"display_name": "Gromozeka",       "accent_color": Color(0.760, 0.500, 0.160, 1.0)},
	"poloskov":       {"display_name": "Capt. Poloskov",  "accent_color": Color(0.260, 0.410, 0.540, 1.0)},
	"zelyony":        {"display_name": "Mechanic Zelyony","accent_color": Color(0.620, 0.320, 0.180, 1.0)},
	"balthazar_faux": {"display_name": "Balthazar Faux",  "accent_color": Color(0.540, 0.220, 0.360, 1.0)},
	"govorun":        {"display_name": "Govorun",         "accent_color": Color(0.740, 0.560, 0.140, 1.0)},
	"indikator":      {"display_name": "Indikator",       "accent_color": Color(0.240, 0.560, 0.360, 1.0)},
	"kustik":         {"display_name": "Kustik",          "accent_color": Color(0.380, 0.540, 0.280, 1.0)},
	"veselchak_u":    {"display_name": "Veselchak U",     "accent_color": Color(0.660, 0.200, 0.220, 1.0)},
	"krys":           {"display_name": "Archivist Krys",  "accent_color": Color(0.310, 0.340, 0.420, 1.0)},
}

# Multi-movement iMUSE music suites & scene ambience loops
const MUSIC_THEMES := {
	"terrace": [
		"res://assets/audio/music/terrace_music.mp3",
	],
	"pegasus": [
		"res://assets/audio/music/pegasus_music.mp3",
	],
	"palaputra": [
		"res://assets/audio/music/palaputra_music.mp3",
	],
}

const AMBIENCE_TRACKS := {
	"terrace": "res://assets/audio/music/amb_terrace.mp3",
	"pegasus": "res://assets/audio/music/amb_pegasus.mp3",
	"palaputra": "res://assets/audio/music/amb_palaputra.mp3",
}

const INVENTORY_ITEMS := {
	"watering_bulb": {
		"name": "Botanical Watering Bulb",
		"description": "A sunlit glass CosmoZoo watering bulb filled with mineral dew.",
		"icon": "res://assets/props/item_watering_bulb.png",
	},
	"invisibility_cap": {
		"name": "'Fake' Invisibility Cap",
		"description": "Balthazar Faux's suspiciously theatrical wide-brimmed cloak-cap.",
		"icon": "res://assets/props/item_invisibility_cap.png",
	},
	"charred_starchart": {
		"name": "Charred Star-Chart",
		"description": "Scorched expedition coordinates recovered from Govorun's flight capsule.",
		"icon": "res://assets/props/item_charred_starchart.png",
	},
	"mirror_petal": {
		"name": "Mirror Flower Petal",
		"description": "A luminous Palaputra petal holding a fleeting optical memory.",
		"icon": "res://assets/props/item_mirror_petal.png",
	},
}

# Standardized 4-Phase Item-on-Target Animation Registry (`"<item_id>-><target_hotspot_id>"`)
# Played cleanly through CutsceneSequencer.play_item_target_animation().
const ITEM_TARGET_ANIMATIONS := {
	"watering_bulb->kustik": {
		"clip_dir": "res://assets/omni_cutscenes/alisa_water_kustik/",
		"walk_mode": "walk",
		"actor_start": Vector2(1140.0, 880.0),
		"actor_end": Vector2(1140.0, 880.0),
		"entry_facing": "right",
		"exit_facing": "right",
		"entry_clip": "idle_calm",
		"entry_frame": 0,
		"fps": 18.0,
		"z_index": 4,
	},
}


static func create_initial_flags() -> Dictionary:
	return {
		"kustik_calmed": false,
		"indikator_adopted": false,
		"govorun_clue_decoded": false,
		"has_invisibility_cap": false,
		"starchart_rewound": false,
		"pegasus_cleared_for_launch": false,
		"krys_lie_exposed": false,
		"finale_complete": false,
	}


static func get_objectives(flags: Dictionary) -> Array:
	return [
		{"id": "kustik", "title": "Water and calm the nervous Kustik on the CosmoZoo Terrace", "done": bool(flags.get("kustik_calmed", false))},
		{"id": "govorun", "title": "Decode Govorun's vocal-mimicry clue with Professor Rrrr", "done": bool(flags.get("govorun_clue_decoded", false))},
		{"id": "cap", "title": "Barter a secret with Balthazar Faux for the Invisibility Cap", "done": bool(flags.get("has_invisibility_cap", false))},
		{"id": "pegasus", "title": "Rewind the charred star-chart and clear Pegasus for launch", "done": bool(flags.get("pegasus_cleared_for_launch", false))},
		{"id": "palaputra", "title": "Expose Krys's disguise with Indikator at Palaputra Bazaar", "done": bool(flags.get("finale_complete", false))},
	]


static func build_scene_configs() -> Dictionary:
	return {
		"scene_01_terrace": {
			"title": "CosmoZoo Arrival Terrace",
			"bg": "res://assets/scenes/scene_01_terrace_1080p.png",
			"bg_video": "",
			"fg_occluders": [],
			"music_theme": "terrace",
			"is_indoor": false,
			"horizon_y": 310.0,
			"ref_y": 842.0,
			"ref_px_per_m": 328.0,
			"spawn": {"default": Vector2(420.0, 946.0), "scene_02_pegasus": Vector2(1580.0, 935.0)},
			"spawn_facing": {"default": "right", "scene_02_pegasus": "left"},
			"walk_poly": PackedVector2Array([
				Vector2(275.0, 882.0),
				Vector2(1415.0, 882.0),
				Vector2(1415.0, 962.0),
				Vector2(1595.0, 962.0),
				Vector2(1595.0, 882.0),
				Vector2(1745.0, 882.0),
				Vector2(1745.0, 1008.0),
				Vector2(255.0, 1008.0),
			]),
			"hotspots": [],
		},
		"scene_02_pegasus": {
			"title": "Pegasus Bio-Deck & Bridge",
			"bg": "res://assets/scenes/scene_02_pegasus_1080p.png",
			"bg_video": "res://assets/video/scene_02_pegasus_bg.ogv",
			"fg_occluders": [],
			"music_theme": "pegasus",
			"is_indoor": true,
			"horizon_y": 435.0,
			"ref_y": 895.0,
			"ref_px_per_m": 255.0,
			"spawn": {"default": Vector2(420.0, 895.0), "scene_01_terrace": Vector2(360.0, 895.0), "scene_03_palaputra": Vector2(1520.0, 895.0)},
			"spawn_facing": {"default": "right", "scene_01_terrace": "right", "scene_03_palaputra": "left"},
			"walk_poly": PackedVector2Array([
				Vector2(260.0, 835.0),
				Vector2(1660.0, 835.0),
				Vector2(1720.0, 965.0),
				Vector2(200.0, 965.0),
			]),
			"hotspots": [
				{
					"id": "exit_to_terrace",
					"name": "Airlock to CosmoZoo Terrace",
					"default_label": "Return to CosmoZoo Terrace",
					"default_verb": "use",
					"is_exit": true,
					"exit_dir": "left",
					"target_scene": "scene_01_terrace",
					"rect": Rect2(90.0, 540.0, 210.0, 360.0),
					"walk_to": Vector2(280.0, 890.0),
					"exit_beacon": Vector2(190.0, 720.0),
				},
				{
					"id": "exit_to_palaputra",
					"name": "Disembark to Palaputra Bazaar",
					"default_label": "Travel to Palaputra Bazaar",
					"default_verb": "use",
					"is_exit": true,
					"exit_dir": "right",
					"target_scene": "scene_03_palaputra",
					"rect": Rect2(1640.0, 540.0, 210.0, 360.0),
					"walk_to": Vector2(1620.0, 890.0),
					"exit_beacon": Vector2(1740.0, 720.0),
				},
			],
		},
		"scene_03_palaputra": {
			"title": "Palaputra Bazaar & Mirror Glade",
			"bg": "res://assets/scenes/scene_03_palaputra_1080p.png",
			"bg_video": "res://assets/video/scene_03_palaputra_bg.ogv",
			"fg_occluders": [],
			"music_theme": "palaputra",
			"is_indoor": false,
			"horizon_y": 415.0,
			"ref_y": 890.0,
			"ref_px_per_m": 244.0,
			"spawn": {"default": Vector2(420.0, 890.0), "scene_02_pegasus": Vector2(360.0, 890.0)},
			"spawn_facing": {"default": "right", "scene_02_pegasus": "right"},
			"walk_poly": PackedVector2Array([
				Vector2(200.0, 825.0),
				Vector2(1720.0, 825.0),
				Vector2(1780.0, 965.0),
				Vector2(140.0, 965.0),
			]),
			"hotspots": [
				{
					"id": "exit_back_pegasus",
					"name": "Shuttle Pad to Pegasus",
					"default_label": "Return to Pegasus Bio-Deck",
					"default_verb": "use",
					"is_exit": true,
					"exit_dir": "left",
					"target_scene": "scene_02_pegasus",
					"rect": Rect2(80.0, 550.0, 210.0, 350.0),
					"walk_to": Vector2(240.0, 890.0),
					"exit_beacon": Vector2(180.0, 720.0),
				},
			],
		},
	}
