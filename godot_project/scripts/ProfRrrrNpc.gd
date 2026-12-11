extends Node2D
class_name ProfRrrrNpc

# Modular Ambient NPC Controller for Professor Rrrr on the CosmoZoo Arrival Terrace.
# Uses our shared OmniActor + ProjectedShadow2D pipeline so his distracted-on-tablet idle animation
# renders with exact perspective scaling, 60 FPS GPU silhouette shadows, and zero bloat in Main.gd!

const BASE_STANDING_PX := 440.0  # 840 atlas px * 0.52381 display_scale = 440.0 screen px @ scale=1.0
const CONFIG_PATH := "res://assets/omni_prof_rrrr/actor_config.json"

var rig: OmniActor = null
var shadow: ProjectedShadow2D = null
var anchor_pos: Vector2 = Vector2(1505.0, 950.0)
var npc_scale: float = 1.0


func setup(scene_cfg: Dictionary, pos: Vector2 = Vector2(1505.0, 950.0)) -> void:
	anchor_pos = pos
	position = anchor_pos
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	rig = OmniActor.new()
	rig.name = "ProfRrrrRig"
	add_child(rig)
	rig.init_from_config(CONFIG_PATH)
	rig.set_facing("right")  # Clip itself is authored facing 3/4 left toward Alisa & the terrace!

	shadow = ProjectedShadow2D.new()
	shadow.name = "ProfRrrrShadow"
	add_child(shadow)
	shadow.setup(rig, -0.785, 0.36)
	# Compensate for Prof. Rrrr's smaller canonical scale (~0.55x) so shadow penumbra matches balustrade softness!
	if shadow.silhouette_sprite and shadow.silhouette_sprite.material is ShaderMaterial:
		var smat := (shadow.silhouette_sprite.material as ShaderMaterial).duplicate() as ShaderMaterial
		smat.set_shader_parameter("soft_blur_px", 5.5)
		smat.set_shader_parameter("shadow_strength", 0.88)
		shadow.silhouette_sprite.material = smat
	if shadow.sole_contact_sprite:
		shadow.sole_contact_sprite.modulate.a = 0.88

	npc_scale = WalkboxHelper.compute_actor_depth_scale("prof_rrrr", anchor_pos.y, scene_cfg, BASE_STANDING_PX)
	rig.scale = Vector2(npc_scale, npc_scale)
	shadow.sync_to_actor(npc_scale)


func _process(delta: float) -> void:
	if rig == null:
		return
	var dt := minf(0.05, delta)
	rig.poll_async_preloads()
	rig.set_rig_state("idle", "neutral", "X", 1.0)
	rig.update_facial_and_blink(dt, false)
	if shadow != null:
		shadow.sync_to_actor(npc_scale)
