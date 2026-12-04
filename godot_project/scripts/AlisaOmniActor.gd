extends OmniActor
class_name AlisaOmniActor

# Playable Lead Character Rig — Alisa Seleznyova (1.38 m canonical ruler height).
# Loads all 24 FPS High-DPI 840x990 isolated chroma-key clips from `res://assets/omni_alisa/actor_config.json`.
# When the art asset directory is not yet populated, degrades gracefully with zero startup errors.

const CONFIG_PATH := "res://assets/omni_alisa/actor_config.json"
const BASE_STANDING_PX := 440.0


func _ready() -> void:
	init_from_config(CONFIG_PATH)


func has_loaded_visuals() -> bool:
	return sprite != null and sprite.texture != null
