extends Node2D
class_name ExitOverlay

# Painterly Subtle Hotspot Illumination & Discovery Shimmer Motes:
# - ZERO sharp rectangular targeting boxes or corner L-brackets!
# - Interactive scene hotspots catch an organic sunlit feathered radial bloom + delicate star glints.

var exit_hotspots: Array = []
var interactive_hotspots: Array = []
var hovered_id := ""
var hover_blend: Dictionary = {}
var proximity_hints: Dictionary = {}
var active_flags: Dictionary = {}
var clock := 0.0
var show_strong_beacons := false
var availability_checker: Callable
var dynamic_rect_getter: Callable

var _soft_glow_tex: Texture2D = null
var _spark_tex: Texture2D = null
var _add_mat: CanvasItemMaterial = null
var _glow_layer: Node2D = null
var _glow_sprites: Dictionary = {}


func _ready() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([
		Color(1.0, 0.94, 0.70, 0.36),
		Color(0.65, 0.90, 0.88, 0.14),
		Color(0.45, 0.78, 0.76, 0.04),
		Color(0.45, 0.78, 0.76, 0.0),
	])
	g.offsets = PackedFloat32Array([0.0, 0.36, 0.70, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 160
	gt.height = 160
	_soft_glow_tex = gt

	var sg := Gradient.new()
	sg.colors = PackedColorArray([
		Color(1.0, 0.98, 0.86, 0.95),
		Color(0.85, 0.65, 0.28, 0.32),
		Color(0.40, 0.72, 0.70, 0.0),
	])
	sg.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	var st := GradientTexture2D.new()
	st.gradient = sg
	st.fill = GradientTexture2D.FILL_RADIAL
	st.fill_from = Vector2(0.5, 0.5)
	st.fill_to = Vector2(0.5, 0.0)
	st.width = 48
	st.height = 48
	_spark_tex = st

	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_glow_layer = Node2D.new()
	_glow_layer.z_index = -1
	add_child(_glow_layer)


func set_scene_hotspots(hotspots: Array) -> void:
	exit_hotspots.clear()
	interactive_hotspots.clear()
	hover_blend.clear()
	hovered_id = ""
	if _glow_layer:
		for ch in _glow_layer.get_children():
			ch.queue_free()
	_glow_sprites.clear()

	for hs in hotspots:
		var hid := str(hs["id"])
		hover_blend[hid] = 0.0
		var is_ex := bool(hs.get("is_exit", false))
		if is_ex:
			exit_hotspots.append(hs)
		else:
			interactive_hotspots.append(hs)

		if _glow_layer and _soft_glow_tex:
			var r: Rect2 = _get_hs_rect(hs)
			var sp := Sprite2D.new()
			sp.texture = _soft_glow_tex
			sp.material = _add_mat
			sp.position = r.get_center()
			var sx := clampf(r.size.x / 120.0, 0.9, 5.2)
			var sy := clampf(r.size.y / 120.0, 0.9, 4.2)
			sp.scale = Vector2(sx, sy)
			sp.modulate = Color(1.0, 0.96, 0.84, 0.0)
			_glow_layer.add_child(sp)
			_glow_sprites[hid] = {
				"sp": sp,
				"base_scale": Vector2(sx, sy),
				"is_exit": is_ex,
			}
	queue_redraw()


func _is_hs_active(hs: Dictionary) -> bool:
	if hs.has("flag_show") and not bool(active_flags.get(hs["flag_show"], false)):
		return false
	if hs.has("flag_hide") and bool(active_flags.get(hs["flag_hide"], false)):
		return false
	if availability_checker.is_valid() and not bool(availability_checker.call(str(hs["id"]))):
		return false
	return true


func _get_hs_rect(hs: Dictionary) -> Rect2:
	if bool(hs.get("ephemeral", false)) and dynamic_rect_getter.is_valid():
		var lr: Rect2 = dynamic_rect_getter.call(str(hs["id"]))
		if lr.size.x > 1.0 and lr.size.y > 1.0:
			return lr
	return hs["rect"]


func update_overlay(dt: float, current_hovered_id: String, hotspots_active: bool, scene_flags: Dictionary = {}, p_proximity_hints: Dictionary = {}) -> void:
	clock += dt
	hovered_id = current_hovered_id
	show_strong_beacons = hotspots_active
	active_flags = scene_flags
	proximity_hints = p_proximity_hints
	var pulse := 0.5 + 0.5 * sin(clock * 2.8)
	for hs in exit_hotspots + interactive_hotspots:
		var hid := str(hs["id"])
		var is_act := _is_hs_active(hs)
		var target := (1.0 if hid == hovered_id else 0.0) if is_act else 0.0
		var cur := float(hover_blend.get(hid, 0.0))
		var hb := lerpf(cur, target, 1.0 - exp(-10.0 * dt))
		hover_blend[hid] = hb

		if _glow_sprites.has(hid):
			var info: Dictionary = _glow_sprites[hid]
			var sp: Sprite2D = info["sp"]
			var bsc: Vector2 = info["base_scale"]
			var is_ex: bool = info["is_exit"]
			if not is_act:
				sp.modulate.a = 0.0
				continue
			if bool(hs.get("ephemeral", false)):
				var dr := _get_hs_rect(hs)
				sp.position = dr.get_center()
				bsc = Vector2(clampf(dr.size.x / 120.0, 0.7, 3.0), clampf(dr.size.y / 120.0, 0.7, 3.0))
			var prox := float(proximity_hints.get(hid, 0.0))
			var prox_a := prox * (0.48 if is_ex else 0.44)
			var hint_a := (0.44 if is_ex else 0.40) if show_strong_beacons else 0.0
			var a := maxf(maxf(hb * (0.64 if is_ex else 0.56), hint_a), prox_a)
			sp.modulate.a = a * (0.82 + 0.18 * pulse)
			var breathe := 1.0 + 0.05 * pulse
			sp.scale = bsc * breathe
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(clock * 2.8)
	for hs in interactive_hotspots + exit_hotspots:
		if not _is_hs_active(hs):
			continue
		var hid := str(hs["id"])
		var is_ex := bool(hs.get("is_exit", false))
		var hb := float(hover_blend.get(hid, 0.0))
		var prox := float(proximity_hints.get(hid, 0.0))
		var eff := maxf(maxf(hb, prox * 0.72), 0.64 if show_strong_beacons else 0.0)
		if eff < 0.03:
			continue
		var r: Rect2 = _get_hs_rect(hs)
		var ctr: Vector2 = hs.get("exit_beacon", r.get_center()) if is_ex else r.get_center()
		var h_seed := float(abs(hid.hash()) % 19) * 0.43

		var glint_strength := maxf(1.0 if show_strong_beacons else 0.0, maxf(prox * 0.92, hb * 0.85))
		if glint_strength > 0.12:
			var tw := 0.46 + 0.54 * (0.5 + 0.5 * sin(clock * 3.1 + h_seed))
			var glint_a := tw * glint_strength * (0.76 if is_ex else 0.66)
			var arm := (12.0 if is_ex else 9.5) * (0.80 + 0.30 * tw) * (0.85 + 0.25 * hb)
			var g_col := Color(0.99, 0.95, 0.78, glint_a)
			var g_soft := Color(0.38, 0.74, 0.72, glint_a * 0.52)
			if _spark_tex != null:
				var ssz := arm * 3.4
				draw_texture_rect(_spark_tex, Rect2(ctr - Vector2(ssz, ssz) * 0.5, Vector2(ssz, ssz)), false, g_soft)
			draw_line(ctr - Vector2(arm, 0.0), ctr + Vector2(arm, 0.0), g_col, 1.9, true)
			draw_line(ctr - Vector2(0.0, arm), ctr + Vector2(0.0, arm), g_col, 1.9, true)
			var diag := arm * 0.44
			draw_line(ctr - Vector2(diag, diag), ctr + Vector2(diag, diag), g_soft, 1.2, true)
			draw_line(ctr - Vector2(diag, -diag), ctr + Vector2(diag, -diag), g_soft, 1.2, true)

		if _spark_tex != null and not is_ex:
			var rx := minf(r.size.x * 0.24, 62.0)
			var ry := minf(r.size.y * 0.22, 42.0)
			var n_motes := 2 if hb > 0.1 else 1
			for k in range(n_motes):
				var ph := clock * (1.25 + float(k) * 0.50) + float(k) * 2.8 + h_seed
				var mp := ctr + Vector2(cos(ph) * rx, sin(ph * 1.25) * ry)
				var ma := (0.45 + 0.55 * (0.5 + 0.5 * sin(clock * 4.2 + float(k) * 2.1 + h_seed))) * eff
				var msz := (16.0 + 5.0 * pulse) * (0.72 + 0.28 * hb)
				draw_texture_rect(_spark_tex, Rect2(mp - Vector2(msz, msz) * 0.5, Vector2(msz, msz)), false, Color(0.99, 0.94, 0.74, ma * 0.60))
