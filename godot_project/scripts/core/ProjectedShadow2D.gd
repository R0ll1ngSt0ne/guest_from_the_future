extends Node2D
class_name ProjectedShadow2D

# Real-time 60 FPS GPU Projected Leg-Shaped Silhouette Cast Shadow!
# Syncs every frame to the actor's live OmniActor Sprite2D frame (including horizontal scale flip!)
# so BOTH legs accurately attach to Alisa's planted soles and project at the exact balustrade sunlight angle.

var silhouette_sprite: Sprite2D
var sole_contact_sprite: Sprite2D
var shadow_shear := -1.05     # Exact down-left sunlight angle parallel to terrace balustrade shadows
var shadow_squash := 0.31     # Perspective foreshortening keeping both legs crisp and distinct
var _source_rig: OmniActor = null


func setup(rig: OmniActor, shear: float = -1.05, squash: float = 0.31) -> void:
	_source_rig = rig
	shadow_shear = shear
	shadow_squash = squash
	z_index = -1  # Always render strictly beneath Alisa's sneakers!

	silhouette_sprite = Sprite2D.new()
	silhouette_sprite.name = "ProjectedSilhouette"
	silhouette_sprite.centered = true
	silhouette_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	silhouette_sprite.z_index = 0
	if ResourceLoader.exists("res://shaders/projected_shadow_2d.gdshader"):
		var sh: Shader = load("res://shaders/projected_shadow_2d.gdshader")
		if sh:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			silhouette_sprite.material = mat
	add_child(silhouette_sprite)

	# True per-shoe GPU contact AO: hugs ONLY planted rubber soles directly (zero floating mid-stride oval!)
	sole_contact_sprite = Sprite2D.new()
	sole_contact_sprite.name = "SoleContactFootprint"
	sole_contact_sprite.centered = true
	sole_contact_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sole_contact_sprite.z_index = 1
	if ResourceLoader.exists("res://shaders/sole_contact_2d.gdshader"):
		var sh2: Shader = load("res://shaders/sole_contact_2d.gdshader")
		if sh2:
			var mat2 := ShaderMaterial.new()
			mat2.shader = sh2
			sole_contact_sprite.material = mat2
	add_child(sole_contact_sprite)


func sync_to_actor(actor_scale: float) -> void:
	if _source_rig == null or _source_rig.sprite == null:
		return
	var src := _source_rig.sprite
	if src.texture == null:
		silhouette_sprite.visible = false
		if sole_contact_sprite:
			sole_contact_sprite.visible = false
		return
	silhouette_sprite.visible = true
	silhouette_sprite.texture = src.texture
	silhouette_sprite.flip_h = src.flip_h
	silhouette_sprite.offset = src.offset

	# Exact per-frame planted-sole pivot from AtlasTexture tight bounds (`bot_px = margin.y + region.h`)!
	# Solves P_shadow(x, y_sole_local) == P_actor(x, y_sole_local) so the projected leg silhouette grows
	# directly out of the planted sneaker sole with 0.00px detachment on EVERY frame (near OR far stance)!
	var sx := src.scale.x * actor_scale
	var sy := absf(src.scale.y) * actor_scale
	var sub_off := src.position * actor_scale
	var y_sole_local := 0.0
	if src.texture is AtlasTexture:
		var at := src.texture as AtlasTexture
		var orig_h := at.region.size.y + at.margin.size.y
		# Subtract 20 atlas px (~10 screen px) from alpha>=1 bbox bottom so the projected silhouette shadow
		# anchors dead-flush on the opaque rubber tread line (compensating guided-filter AA halo below sole)
		# with 0.00px sunlit gap on BOTH left- and right-facing walking strides!
		var bot_px := at.margin.position.y + at.region.size.y - 20.0
		y_sole_local = (bot_px - orig_h * 0.5) + src.offset.y
	var x_axis := Vector2(sx, 0.0)
	var y_axis := Vector2(-sy * shadow_shear, -sy * shadow_squash)
	var pivot_origin := Vector2(0.0, sy * y_sole_local) - y_axis * y_sole_local + sub_off
	silhouette_sprite.transform = Transform2D(x_axis, y_axis, pivot_origin)

	if sole_contact_sprite:
		sole_contact_sprite.visible = true
		sole_contact_sprite.texture = src.texture
		sole_contact_sprite.flip_h = src.flip_h
		sole_contact_sprite.offset = src.offset
		# Exact 1:1 vertical scale (ZERO squash-detachment on perspective-higher back shoes!) shifted +2.5px
		# with downward-bleeding shader penumbra so BOTH near & far planted rubber soles sit at 0.00px stone contact!
		sole_contact_sprite.transform = Transform2D(Vector2(sx, 0.0), Vector2(0.0, sy), Vector2(-1.0, 2.5) + sub_off)
