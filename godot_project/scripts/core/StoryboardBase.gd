extends Node2D
class_name StoryboardBase

# Shared base class & static atlas/anchor/shader utilities for ALL 24 FPS isolated chroma-key NPCs.
# Provides:
#   - Threaded atlas preload, cache, and scene-switch VRAM eviction
#   - Crisp negative-LOD CAS shader material helper
#   - Steady native-FPS Rhubarb lip-sync clock advancement (NEVER dynamically jitter/pump!)
#   - Standardized live screen-space `speech_anchor` projection (`head_rect`, `body_rect`, `mouth`)
#   - Hand-tracked prop carry (`play_carried_prop_action` + `hand_grip_overlay.gdshader`)

static var _atlas_cache: Dictionary = {}
static var _pending_atlas_loads: Dictionary = {}
static var _crisp_shader: Shader = null


static func apply_crisp_material(sp: Sprite2D, p_lod_bias := -0.85, p_sharpen := 0.44, p_ink := 0.08, p_edge_tighten := 0.0) -> void:
	if sp == null:
		return
	if _crisp_shader == null and ResourceLoader.exists("res://shaders/crisp_2d_actor.gdshader"):
		_crisp_shader = load("res://shaders/crisp_2d_actor.gdshader")
	if _crisp_shader == null:
		return
	var smat := ShaderMaterial.new()
	smat.shader = _crisp_shader
	smat.set_shader_parameter("lod_bias", p_lod_bias)
	smat.set_shader_parameter("sharpen_strength", p_sharpen)
	smat.set_shader_parameter("ink_darken", p_ink)
	smat.set_shader_parameter("edge_tighten", p_edge_tighten)
	sp.material = smat


static func load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var res: Resource = ResourceLoader.load_threaded_get(path)
			if res is Texture2D:
				return res
		return load(path)
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img:
			return ImageTexture.create_from_image(img)
	return null


static func request_atlas_preload(dir_path: String) -> void:
	if _atlas_cache.has(dir_path) or _pending_atlas_loads.has(dir_path):
		return
	var atlas_json := dir_path + "atlas.json"
	if not FileAccess.file_exists(atlas_json):
		return
	var f := FileAccess.open(atlas_json, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	var paths: Array[String] = []
	for pname in d.get("pages", []):
		var p := dir_path + str(pname)
		paths.append(p)
		if ResourceLoader.exists(p):
			var st := ResourceLoader.load_threaded_get_status(p)
			if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS and st != ResourceLoader.THREAD_LOAD_LOADED:
				ResourceLoader.load_threaded_request(p)
	_pending_atlas_loads[dir_path] = {"meta": d, "paths": paths}


static func poll_all_preloads() -> void:
	if _pending_atlas_loads.is_empty():
		return
	var ready_dir := ""
	for dir_path in _pending_atlas_loads.keys():
		if _atlas_cache.has(dir_path):
			_pending_atlas_loads.erase(dir_path)
			continue
		var info: Dictionary = _pending_atlas_loads[dir_path]
		var all_ready := true
		for p in info["paths"]:
			var ps := str(p)
			if not ResourceLoader.exists(ps):
				continue
			if ResourceLoader.load_threaded_get_status(ps) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				all_ready = false
				break
		if all_ready:
			ready_dir = str(dir_path)
			break
	if ready_dir != "":
		var info: Dictionary = _pending_atlas_loads[ready_dir]
		_pending_atlas_loads.erase(ready_dir)
		_build_cached_atlas(ready_dir, info["meta"])


static func _build_cached_atlas(dir_path: String, d: Dictionary) -> Array:
	var arr: Array = []
	var orig_w: float = float(d.get("orig_w", 340))
	var orig_h: float = float(d.get("orig_h", 360))
	var page_texs: Array = []
	for pname in d.get("pages", []):
		page_texs.append(load_tex(dir_path + str(pname)))
	for fm in d.get("frames", []):
		var pid: int = int(fm["p"])
		if pid < page_texs.size() and page_texs[pid] != null:
			var at := AtlasTexture.new()
			at.atlas = page_texs[pid]
			var fw: float = float(fm["w"])
			var fh: float = float(fm["h"])
			at.region = Rect2(float(fm["x"]), float(fm["y"]), fw, fh)
			at.margin = Rect2(float(fm["ox"]), float(fm["oy"]), orig_w - fw, orig_h - fh)
			at.filter_clip = true
			arr.append(at)
	_atlas_cache[dir_path] = arr
	return arr


static func evict_atlas(dir_path: String) -> void:
	_atlas_cache.erase(dir_path)
	_pending_atlas_loads.erase(dir_path)


static func evict_atlases_with_prefix(prefix: String) -> void:
	for k in _atlas_cache.keys():
		if str(k).begins_with(prefix):
			_atlas_cache.erase(k)
	for k in _pending_atlas_loads.keys():
		if str(k).begins_with(prefix):
			_pending_atlas_loads.erase(k)


static func load_atlas_or_frames(dir_path: String, prefix: String, fallback_count: int, pad := 3) -> Array:
	if _atlas_cache.has(dir_path):
		return _atlas_cache[dir_path]
	if _pending_atlas_loads.has(dir_path):
		var info: Dictionary = _pending_atlas_loads[dir_path]
		_pending_atlas_loads.erase(dir_path)
		return _build_cached_atlas(dir_path, info["meta"])
	var arr: Array = []
	var atlas_json := dir_path + "atlas.json"
	if FileAccess.file_exists(atlas_json):
		var f := FileAccess.open(atlas_json, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				return _build_cached_atlas(dir_path, parsed as Dictionary)
	for i in range(fallback_count):
		var fmt := "%s%%0%dd.png" % [prefix, pad]
		var t := load_tex(dir_path + (fmt % i))
		if t:
			arr.append(t)
	_atlas_cache[dir_path] = arr
	return arr


static func load_atlas_mouth_open(dir_path: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var atlas_json := dir_path + "atlas.json"
	if FileAccess.file_exists(atlas_json):
		var f := FileAccess.open(atlas_json, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				var mo_raw: Variant = (parsed as Dictionary).get("mouth_open", [])
				if typeof(mo_raw) == TYPE_ARRAY:
					for v in (mo_raw as Array):
						out.append(float(v))
	return out


static func load_atlas_speech_anchor(dir_path: String) -> Dictionary:
	var atlas_json := dir_path + "atlas.json"
	if FileAccess.file_exists(atlas_json):
		var f := FileAccess.open(atlas_json, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				var d: Dictionary = parsed
				var sa: Variant = d.get("speech_anchor", {})
				if typeof(sa) == TYPE_DICTIONARY and not (sa as Dictionary).is_empty():
					return {
						"anchor": sa,
						"orig_size": Vector2(float(d.get("orig_w", 340)), float(d.get("orig_h", 360))),
					}
	return {}


static func _atlas_pt_to_screen(sp: Sprite2D, xform: Transform2D, orig_size: Vector2, px: float, py: float) -> Vector2:
	var ax := (orig_size.x - px) if sp.flip_h else px
	var local_pt: Vector2
	if sp.centered:
		local_pt = Vector2(ax - orig_size.x * 0.5, py - orig_size.y * 0.5) + sp.offset
	else:
		local_pt = Vector2(ax, py) + sp.offset
	return xform * local_pt


static func _atlas_rect_to_screen(sp: Sprite2D, xform: Transform2D, orig_size: Vector2, r_arr: Array) -> Rect2:
	if r_arr.size() < 4:
		return Rect2()
	var rx := float(r_arr[0])
	var ry := float(r_arr[1])
	var rw := float(r_arr[2])
	var rh := float(r_arr[3])
	var p0 := _atlas_pt_to_screen(sp, xform, orig_size, rx, ry)
	var p1 := _atlas_pt_to_screen(sp, xform, orig_size, rx + rw, ry + rh)
	return Rect2(p0, p1 - p0).abs()


static func compute_sprite_speech_anchor_screen(sp: Sprite2D, sa_info: Dictionary, sub_head_idx := -1, frame_idx := -1, allow_hidden := false) -> Dictionary:
	if sp == null or (not allow_hidden and not sp.is_visible_in_tree()) or sa_info.is_empty():
		return {}
	var anc: Dictionary = sa_info.get("anchor", {})
	var orig_size: Vector2 = sa_info.get("orig_size", Vector2(340.0, 360.0))
	if anc.is_empty():
		return {}
	var vp := sp.get_viewport()
	var xform := (vp.get_canvas_transform() * sp.get_global_transform()) if vp != null else sp.get_global_transform_with_canvas()
	var head_rect := _atlas_rect_to_screen(sp, xform, orig_size, anc.get("head_rect", []))
	var body_rect := _atlas_rect_to_screen(sp, xform, orig_size, anc.get("body_rect", []))
	var sp_head_arr: Array = anc.get("speaker_head_rect", anc.get("head_rect", []))
	var mouth_arr: Array = anc.get("mouth_pos", [])
	var sub_heads: Variant = anc.get("sub_heads", [])
	if sub_head_idx >= 0 and typeof(sub_heads) == TYPE_ARRAY and sub_head_idx < (sub_heads as Array).size():
		var sh: Dictionary = (sub_heads as Array)[sub_head_idx]
		sp_head_arr = sh.get("head_rect", sp_head_arr)
		mouth_arr = sh.get("mouth_pos", mouth_arr)
	var speaker_head_rect := _atlas_rect_to_screen(sp, xform, orig_size, sp_head_arr)
	var base_mouth := speaker_head_rect.get_center()
	if mouth_arr.size() >= 2:
		base_mouth = _atlas_pt_to_screen(sp, xform, orig_size, float(mouth_arr[0]), float(mouth_arr[1]))
	var live_mouth := base_mouth
	var live_head_rect := speaker_head_rect
	if frame_idx >= 0 and sub_head_idx < 0:
		var fm: Variant = anc.get("frame_mouths", [])
		if typeof(fm) == TYPE_ARRAY and not (fm as Array).is_empty():
			var fm_arr: Array = fm
			var fi := clampi(frame_idx, 0, fm_arr.size() - 1)
			var pt: Variant = fm_arr[fi]
			if typeof(pt) == TYPE_ARRAY and (pt as Array).size() >= 2:
				live_mouth = _atlas_pt_to_screen(sp, xform, orig_size, float(pt[0]), float(pt[1]))
				var delta := live_mouth - base_mouth
				live_head_rect = Rect2(speaker_head_rect.position + delta, speaker_head_rect.size)
	return {
		"mouth": live_mouth,
		"base_mouth": base_mouth,
		"head_rect": head_rect,
		"speaker_head_rect": live_head_rect,
		"body_rect": body_rect,
	}


static func step_lipsync_clock(cur_clk: float, dt: float, _mo: PackedFloat32Array, n_frames: int, v: String, clip_dur_sec := 4.0) -> float:
	if n_frames <= 0:
		return 0.0
	var native_fps := float(n_frames) / maxf(1.0, clip_dur_sec)
	var mult := 0.65 if v == "X" else 1.0
	return fposmod(cur_clk + dt * (native_fps * mult), float(n_frames))


# Hand-Tracked Prop Carry (`interact_grab` & `interact_place_low`):
# Keeps world props visible until `grasp_frame`, tracks `actor_rig.get_hand_world_pos()`,
# and stows/retrieves cleanly at `stow_frame` / `retrieve_frame`.
static func update_carried_prop_frame(sp: Sprite2D, actor_rig: Node, clip_name: String, f_float: float, carry_prop: Dictionary) -> bool:
	var mode := str(carry_prop.get("mode", "pickup"))
	var hmeta: Dictionary = actor_rig.get_clip_hand_meta(clip_name) if (actor_rig and actor_rig.has_method("get_clip_hand_meta")) else {}
	var f_idx := int(floor(f_float))
	var hand_pos: Vector2 = actor_rig.get_hand_world_pos(clip_name, f_idx) if (actor_rig and actor_rig.has_method("get_hand_world_pos")) else Vector2.ZERO
	var face_sign := 1.0 if (actor_rig == null or bool(actor_rig.facing_right)) else -1.0
	var raw_off: Vector2 = carry_prop.get("grip_offset", Vector2.ZERO)
	var grip_off := Vector2(raw_off.x * face_sign, raw_off.y)

	if mode == "place":
		var ret_f := float(carry_prop.get("retrieve_frame", hmeta.get("retrieve_frame", 12)))
		var plc_f := float(carry_prop.get("place_frame", hmeta.get("place_frame", 28)))
		if f_float < ret_f or f_float >= plc_f:
			sp.visible = false
			return f_float >= plc_f
		sp.visible = true
		var end_pos: Vector2 = carry_prop.get("end_world_pos", hand_pos + grip_off)
		var u_all := clampf((f_float - ret_f) / maxf(1.0, plc_f - ret_f), 0.0, 1.0)
		var u_land := smoothstep(maxf(ret_f, plc_f - 4.0), plc_f, f_float)
		sp.position = (hand_pos + grip_off).lerp(end_pos, u_land)
		var sc0 := float(carry_prop.get("start_scale", float(carry_prop.get("scale", 0.40)) * 0.62))
		var sc1 := float(carry_prop.get("scale", 0.40))
		var sc := lerpf(sc0, sc1, smoothstep(0.0, 0.55, u_all))
		sp.scale = Vector2(sc, sc)
		sp.rotation = lerpf(float(carry_prop.get("start_rot", -0.18 * face_sign)), float(carry_prop.get("end_rot", 0.0)), u_all)
		return false

	var grp_f := float(carry_prop.get("grasp_frame", hmeta.get("grasp_frame", 10)))
	var stw_f := float(carry_prop.get("stow_frame", hmeta.get("stow_frame", 24)))
	if f_float < grp_f or f_float >= stw_f:
		sp.visible = false
		return f_float >= grp_f
	sp.visible = true
	var start_pos: Vector2 = carry_prop.get("start_world_pos", hand_pos + grip_off)
	var u_grab := clampf((f_float - grp_f) / 3.0, 0.0, 1.0)
	var u_stow := clampf((f_float - grp_f) / maxf(1.0, stw_f - grp_f), 0.0, 1.0)
	sp.position = start_pos.lerp(hand_pos + grip_off, u_grab)
	var p_sc0 := float(carry_prop.get("scale", 0.50))
	var p_sc1 := float(carry_prop.get("end_scale", p_sc0 * 0.58))
	var p_sc := lerpf(p_sc0, p_sc1, smoothstep(0.55, 1.0, u_stow))
	sp.scale = Vector2(p_sc, p_sc)
	sp.rotation = lerpf(float(carry_prop.get("start_rot", 0.0)), float(carry_prop.get("end_rot", 0.0)), u_stow)
	return true


static func _sync_hand_grip_overlay(hand_sp: Sprite2D, actor_rig: Node, clip_name: String, f_idx: int, show_over: bool) -> void:
	if hand_sp == null or not is_instance_valid(hand_sp):
		return
	if not show_over or actor_rig == null or actor_rig.sprite == null or actor_rig.sprite.texture == null:
		hand_sp.visible = false
		return
	var atex := actor_rig.sprite.texture as AtlasTexture
	var hmeta: Dictionary = actor_rig.get_clip_hand_meta(clip_name) if actor_rig.has_method("get_clip_hand_meta") else {}
	if atex == null or atex.atlas == null or hmeta.is_empty():
		hand_sp.visible = false
		return
	var pts: Variant = hmeta.get("points", null)
	var pt_xy: Variant = null
	if typeof(pts) == TYPE_ARRAY and not (pts as Array).is_empty():
		var arr := pts as Array
		pt_xy = arr[clampi(f_idx, 0, arr.size() - 1)]
	if typeof(pt_xy) != TYPE_ARRAY or (pt_xy as Array).size() < 2:
		hand_sp.visible = false
		return
	var pa := pt_xy as Array
	var px := float(pa[0])
	var py := float(pa[1])
	var reg := atex.region
	var marg := atex.margin
	var ax := reg.position.x + (px - marg.position.x)
	var ay := reg.position.y + (py - marg.position.y)
	var asz := atex.atlas.get_size()
	if asz.x < 1.0 or asz.y < 1.0:
		hand_sp.visible = false
		return
	hand_sp.texture = atex
	hand_sp.centered = actor_rig.sprite.centered
	hand_sp.offset = actor_rig.sprite.offset
	hand_sp.flip_h = actor_rig.sprite.flip_h
	hand_sp.global_transform = actor_rig.sprite.global_transform
	var smat := hand_sp.material as ShaderMaterial
	if smat != null:
		smat.set_shader_parameter("hand_uv", Vector2(ax / asz.x, ay / asz.y))
		smat.set_shader_parameter("radius_uv", Vector2(28.0 / asz.x, 28.0 / asz.y))
	hand_sp.visible = true


static func _make_hand_grip_sprite(main: Node, z_idx: int) -> Sprite2D:
	var hsp := Sprite2D.new()
	hsp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	hsp.z_index = z_idx
	hsp.visible = false
	if ResourceLoader.exists("res://shaders/hand_grip_overlay.gdshader"):
		var sh: Shader = load("res://shaders/hand_grip_overlay.gdshader")
		if sh:
			var smat := ShaderMaterial.new()
			smat.shader = sh
			hsp.material = smat
	main.actor_layer.add_child(hsp)
	return hsp


static func make_qa_carried_prop(main: Node, clip_name: String, frame_idx: int, carry_prop: Dictionary) -> Array:
	var sp := Sprite2D.new()
	sp.texture = main._load_tex(str(carry_prop.get("tex_path", "")))
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sp.z_index = int(carry_prop.get("z_index", 4))
	main.actor_layer.add_child(sp)
	update_carried_prop_frame(sp, main.player_rig, clip_name, float(frame_idx), carry_prop)
	var nodes: Array = [sp]
	if bool(carry_prop.get("hand_over", false)):
		var hsp := _make_hand_grip_sprite(main, sp.z_index + 1)
		_sync_hand_grip_overlay(hsp, main.player_rig, clip_name, frame_idx, sp.visible)
		nodes.append(hsp)
	return nodes


static func play_carried_prop_action(main: Node, clip_name: String, trigger_ratio: float, on_mid_trigger: Callable, fps: float, reverse: bool, carry_prop: Dictionary) -> void:
	var actor_rig: Node = main.player_rig
	if actor_rig == null:
		if on_mid_trigger.is_valid():
			on_mid_trigger.call()
		return
	actor_rig.play_action_clip(clip_name, fps, reverse)
	var carried_sp: Sprite2D = null
	var hand_over_sp: Sprite2D = null
	var mode := str(carry_prop.get("mode", ""))
	if not carry_prop.is_empty() and carry_prop.has("tex_path"):
		carried_sp = Sprite2D.new()
		carried_sp.texture = main._load_tex(str(carry_prop["tex_path"]))
		carried_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		carried_sp.z_index = int(carry_prop.get("z_index", 4))
		carried_sp.visible = false
		main.actor_layer.add_child(carried_sp)
		if bool(carry_prop.get("hand_over", false)):
			hand_over_sp = _make_hand_grip_sprite(main, carried_sp.z_index + 1)

	var hmeta: Dictionary = actor_rig.get_clip_hand_meta(clip_name) if (carried_sp != null and actor_rig.has_method("get_clip_hand_meta")) else {}
	var n_frames := maxi(1, actor_rig._get_clip(clip_name).size())
	var eff_ratio := trigger_ratio
	if carried_sp != null:
		if mode == "pickup":
			eff_ratio = float(carry_prop.get("grasp_frame", hmeta.get("grasp_frame", 10))) / float(n_frames)
		elif mode == "place":
			eff_ratio = float(carry_prop.get("place_frame", hmeta.get("place_frame", 28))) / float(n_frames)

	var fired := false
	while actor_rig.is_playing_action():
		var prog: float = actor_rig.get_action_progress()
		if carried_sp != null:
			var f_cur := (1.0 - prog) * float(n_frames) if reverse else prog * float(n_frames)
			update_carried_prop_frame(carried_sp, actor_rig, clip_name, f_cur, carry_prop)
			if hand_over_sp != null:
				_sync_hand_grip_overlay(hand_over_sp, actor_rig, clip_name, int(floor(f_cur)), carried_sp.visible)
		if not fired and prog >= eff_ratio:
			fired = true
			if on_mid_trigger.is_valid():
				on_mid_trigger.call()
		await main.get_tree().process_frame

	if hand_over_sp != null and is_instance_valid(hand_over_sp):
		hand_over_sp.queue_free()
	if carried_sp != null and is_instance_valid(carried_sp):
		carried_sp.queue_free()
	if not fired and on_mid_trigger.is_valid():
		on_mid_trigger.call()
