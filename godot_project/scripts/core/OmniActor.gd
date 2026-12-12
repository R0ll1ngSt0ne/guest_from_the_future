extends Node2D
class_name OmniActor

# Generalized, Data-Driven High-DPI 24 FPS Gemini Omni Character & Dialogue Acting Engine!
# Reusable for ANY character (Alisa, Seleznyov, Gromozeka, Prof. Rrrr, etc.) via actor_config.json:
#   - High-DPI crisp ink filtering (840x990 @ 0.5238x -> razor-sharp even at 1.25x close-up zoom!)
#   - Seamless 180-degree Pivot Turn (`turn` clip): waits cleanly for the nearest neutral passing walk/run
#     stride frame before pivoting smoothly on the spot!
#   - Weighted calm-dominant multi-idle pool transitioning strictly at shared Master Frame 0
#   - Per-line explicit cues + Whole-word/phrase/emotion Dialogue Acting Director + Rhubarb cadence
#   - Exact sole-contact distance-driven foot-locked Walk AND Run root motion via cum_u lookup!

var base_dir := ""
var config: Dictionary = {}

var sprite: Sprite2D
var clips: Dictionary = {}        # clip_name -> Array[Texture2D] (lazy-loaded on demand from compact atlases!)
var _clip_lru: Array[String] = [] # tracks dynamic clip recency for bounded GPU VRAM!
const MAX_RESIDENT_DYNAMIC_CLIPS := 5
var clip_mouth_open: Dictionary = {}  # clip_name -> PackedFloat32Array per-frame mouth openness [0..1]
var clip_speech_anchors: Dictionary = {}  # clip_name -> { "anchor": Dictionary, "orig_size": Vector2 }
var clip_hand_tracks: Dictionary = {}  # clip_name -> { "points": Variant, "orig_size": Vector2, ... }
var clip_defs_cfg: Dictionary = {}
var _pending_async_clips: Dictionary = {}  # clip_name -> { "meta": Dictionary, "paths": Array[String] }
var display_scale := 0.52381
var feet_offset_y := -459.0
var walk_speed_boost := 1.20
var high_dpi_crisp := true

signal footstep_hit(world_pos: Vector2)

# Calibrated locomotion root motion (walk + run)
var walk_stride_px := 278.1
var walk_natural_speed := 218.5
var walk_cum_u: Array[float] = []
var walk_footstep_frames: Array[int] = []
var walk_dist_accum := 0.0
var walk_frame_idx := 0
var walk_subpixel_offset := Vector2.ZERO
var _walk_move_dir := Vector2.RIGHT

var walk_shout_stride_px := 320.3
var walk_shout_natural_speed := 215.0
var walk_shout_cum_u: Array[float] = []
var walk_shout_dist_accum := 0.0
var walk_shout_frame_idx := 0

var run_stride_px := 544.9
var run_natural_speed := 433.4
var run_cum_u: Array[float] = []
var run_dist_accum := 0.0
var run_frame_idx := 0

var tiptoe_stride_px := 427.1
var tiptoe_natural_speed := 221.2
var tiptoe_cum_u: Array[float] = []
var tiptoe_dist_accum := 0.0
var tiptoe_frame_idx := 0

var walk_back_scared_stride_px := 489.2
var walk_back_scared_cum_u: Array[float] = []
var walk_back_scared_dist_accum := 0.0
var walk_back_scared_frame_idx := 0

# Exact FFT-calibrated per-frame cumulative world displacement (at actor_scale=1.0) for ALL non-looping transitions!
var transition_cum_px: Dictionary = {}  # clip_name -> Array[float]
var transition_subpixel_offset := Vector2.ZERO
var _transition_stepped_frame := false

# Seamless stride-synchronized 180-degree pivot turning & dual-phase idle<->walk step transitions
var turning := false
var turn_clock := 0.0
var active_turn_clip := "turn"
var pending_turn_clip := "turn"
var turn_walk_exit_frame := -1
var turn_walk_start_entry := 2.0
var turn_to_walk_move_start := 0.52
var walk_turn_move_start := 0.38
var walk_start_exit_walk_frame := 0
var walk_stop_R_trigger_frame := -1
var pending_turn_face := ""
var pending_turn_wait := 0.0
var starting_walk := false
var walk_start_clock := 0.0
const WALK_START_FPS := 30.0
var stopping_walk := false
var walk_stop_clip := "walk_stop_L"
var walk_stop_clock := 0.0
var walk_stop_speed_scale := 1.0
var _stop_wait_elapsed := 0.0
const WALK_STOP_FPS := 34.0

# Weighted multi-idle & dialogue-aware state machine
var calm_idle_clip := "idle_calm"
var indoor_calm_idle_clip := ""
var calm_loops_min := 2
var calm_loops_max := 3
var expressive_idle_clips: Array[String] = []
var indoor_expressive_idle_clips: Array[String] = []
var indoor_mode := false
var default_talk_clips: Array[String] = []
var dialogue_intents: Array = []
var line_cues: Dictionary = {}
var line_cue_timelines: Dictionary = {}
var active_timeline: Array = []
var active_timeline_idx := 0
var line_elapsed := 0.0

var active_idle_clip := "idle_calm"
var calm_loops_remaining := 2
var last_expressive_idle := ""
var idle_seq: IdleSequencer = IdleSequencer.new()

var active_talk_clip := "talk_open"
var queued_talk_clips: Array[String] = []
var last_talk_clip := ""

var facing_right := true
var current_state := "idle"
var emotion := "neutral"
var viseme := "X"
var clock := 0.0
var smooth_talk_fps := 12.0
var silence_hold := 999.0
var walk_speed_scale := 1.0
var qa_locked_clip := ""
var qa_locked_frame := -1
var active_action_clip := ""
var action_clock := 0.0
var action_fps := 24.0
var action_reverse := false

# Compatibility fields
var blink_dur := 0.0
var active_idle_anim := "idle_calm"
var idle_action_remaining := 0.0


func init_from_config(config_path: String) -> void:
	base_dir = config_path.get_base_dir() + "/"
	if FileAccess.file_exists(config_path):
		var f := FileAccess.open(config_path, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				config = parsed

	display_scale = float(config.get("display_scale", 0.52381))
	feet_offset_y = float(config.get("feet_offset_y", -459.0))
	high_dpi_crisp = bool(config.get("high_dpi_crisp", true))
	walk_speed_boost = float(config.get("walk_speed_boost", 1.20))
	calm_idle_clip = str(config.get("calm_idle_clip", "idle_calm"))
	indoor_calm_idle_clip = str(config.get("indoor_calm_idle_clip", ""))
	calm_loops_min = int(config.get("calm_loops_min", 2))
	calm_loops_max = int(config.get("calm_loops_max", 3))
	turn_walk_exit_frame = int(config.get("turn_walk_exit_frame", -1))
	turn_walk_start_entry = float(config.get("turn_walk_start_entry", 2.0))
	turn_to_walk_move_start = float(config.get("turn_to_walk_move_start", 0.52))
	walk_turn_move_start = float(config.get("walk_turn_move_start", 0.38))
	walk_start_exit_walk_frame = int(config.get("walk_start_exit_walk_frame", 0))
	walk_stop_R_trigger_frame = int(config.get("walk_stop_R_trigger_frame", -1))

	expressive_idle_clips.clear()
	for c in config.get("expressive_idle_clips", []):
		expressive_idle_clips.append(str(c))

	indoor_expressive_idle_clips.clear()
	for c in config.get("indoor_expressive_idle_clips", []):
		indoor_expressive_idle_clips.append(str(c))

	default_talk_clips.clear()
	for c in config.get("default_talk_clips", []):
		default_talk_clips.append(str(c))

	dialogue_intents = config.get("dialogue_intents", [])
	var lc: Variant = config.get("line_cues", {})
	if typeof(lc) == TYPE_DICTIONARY:
		line_cues = lc
	var lct: Variant = config.get("line_cue_timelines", {})
	if typeof(lct) == TYPE_DICTIONARY:
		line_cue_timelines = lct

	_load_locomotion_json(base_dir + "walk/walk_root_motion.json", "walk")
	_load_locomotion_json(base_dir + "walk_shout/walk_shout_root_motion.json", "walk_shout")
	_load_locomotion_json(base_dir + "run/run_root_motion.json", "run")
	_load_locomotion_json(base_dir + "tiptoe/tiptoe_root_motion.json", "tiptoe")
	_load_locomotion_json(base_dir + "walk_back_scared/walk_back_scared_root_motion.json", "walk_back_scared")
	for tclip in ["walk_start", "turn_to_walk", "walk_turn", "walk_stop_L", "walk_stop_R"]:
		_load_transition_root_motion(tclip)
	clip_defs_cfg = config.get("clips", {})
	# Instant startup: ONLY preload essential calm idle + locomotion + turn atlases!
	# All dialogue & expressive idle clips load lazily on demand from a single compact atlas in <8ms!
	for essential in [calm_idle_clip, "walk", "run", "turn", "turn_to_walk", "walk_turn", "walk_start", "walk_stop_L", "walk_stop_R"]:
		if clip_defs_cfg.has(essential):
			_ensure_clip_loaded(essential)

	sprite = Sprite2D.new()
	sprite.name = "OmniSprite"
	sprite.centered = true
	sprite.offset = Vector2(0.0, feet_offset_y)
	sprite.scale = Vector2(display_scale, display_scale)
	# Hardware Mipmaps + Anisotropic filtering paired with our negative-LOD CAS crispness shader
	# eliminates BOTH Mip-1 downscale blur AND plain-linear outline aliasing!
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceLoader.exists("res://shaders/crisp_2d_actor.gdshader"):
		var sh: Shader = load("res://shaders/crisp_2d_actor.gdshader")
		if sh:
			var smat := ShaderMaterial.new()
			smat.shader = sh
			sprite.material = smat
	sprite.z_index = 2
	add_child(sprite)

	idle_seq.configure(config, calm_idle_clip)
	active_idle_clip = calm_idle_clip
	active_idle_anim = calm_idle_clip
	var init_arr: Array = _get_clip(calm_idle_clip)
	if not init_arr.is_empty():
		sprite.texture = init_arr[0]


func _load_tex(path: String) -> Texture2D:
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


func preload_clips_async(clip_names: Array) -> void:
	# Queue heavy 4K atlas PNGs onto Godot's background I/O threads (ZERO main-thread stutter during gameplay!).
	for raw_name in clip_names:
		var cname := str(raw_name)
		if clips.has(cname) or _pending_async_clips.has(cname) or not _has_clip(cname):
			continue
		var cdir := base_dir + cname + "/"
		var atlas_json := cdir + "atlas.json"
		if not FileAccess.file_exists(atlas_json):
			continue
		var f := FileAccess.open(atlas_json, FileAccess.READ)
		if not f:
			continue
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = parsed
		var paths: Array[String] = []
		for pname in d.get("pages", []):
			var p := cdir + str(pname)
			paths.append(p)
			if ResourceLoader.exists(p):
				var st := ResourceLoader.load_threaded_get_status(p)
				if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS and st != ResourceLoader.THREAD_LOAD_LOADED:
					ResourceLoader.load_threaded_request(p)
		_pending_async_clips[cname] = {"meta": d, "paths": paths}


func poll_async_preloads() -> void:
	# Finalize at most ONE ready background-loaded clip per frame so GPU texture setup never hitches a frame!
	if _pending_async_clips.is_empty():
		return
	var ready_clip := ""
	for cname in _pending_async_clips.keys():
		if clips.has(cname):
			_pending_async_clips.erase(cname)
			continue
		var info: Dictionary = _pending_async_clips[cname]
		var paths: Array = info["paths"]
		var all_ready := true
		for p in paths:
			var ps := str(p)
			if not ResourceLoader.exists(ps):
				continue
			var st := ResourceLoader.load_threaded_get_status(ps)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				all_ready = false
				break
		if all_ready:
			ready_clip = str(cname)
			break
	if ready_clip != "":
		var info: Dictionary = _pending_async_clips[ready_clip]
		_pending_async_clips.erase(ready_clip)
		_build_clip_from_atlas_dict(ready_clip, info["meta"])


func _build_clip_from_atlas_dict(cname: String, d: Dictionary) -> Array:
	var cdir := base_dir + cname + "/"
	var orig_w: float = float(d.get("orig_w", 840))
	var orig_h: float = float(d.get("orig_h", 990))
	var page_texs: Array = []
	for pname in d.get("pages", []):
		page_texs.append(_load_tex(cdir + str(pname)))
	var arr: Array = []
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
	var mo_raw: Variant = d.get("mouth_open", [])
	if typeof(mo_raw) == TYPE_ARRAY and (mo_raw as Array).size() == arr.size():
		var pfa := PackedFloat32Array()
		for v in (mo_raw as Array):
			pfa.append(float(v))
		clip_mouth_open[cname] = pfa
	var sa_raw: Variant = d.get("speech_anchor", {})
	if typeof(sa_raw) == TYPE_DICTIONARY and not (sa_raw as Dictionary).is_empty():
		clip_speech_anchors[cname] = {
			"anchor": sa_raw,
			"orig_size": Vector2(orig_w, orig_h),
		}
	var ht_raw: Variant = d.get("hand_track", null)
	if (typeof(ht_raw) == TYPE_ARRAY and not (ht_raw as Array).is_empty()) or (typeof(ht_raw) == TYPE_DICTIONARY and not (ht_raw as Dictionary).is_empty()):
		clip_hand_tracks[cname] = {
			"points": ht_raw,
			"orig_size": Vector2(orig_w, orig_h),
			"grasp_frame": int(d.get("grasp_frame", 10)),
			"stow_frame": int(d.get("stow_frame", 24)),
			"retrieve_frame": int(d.get("retrieve_frame", 12)),
			"place_frame": int(d.get("place_frame", 28)),
		}
	clips[cname] = arr
	_touch_clip_lru(cname)
	return arr


func _is_core_clip(cname: String) -> bool:
	if cname == "walk" or cname == "run" or cname == "turn" or cname == "turn_to_walk" or cname == "walk_turn" or cname == "walk_start" or cname == "walk_stop_L" or cname == "walk_stop_R":
		return true
	if cname == "walk_shout" and (current_state == "walk" or current_state == "walk_shout"):
		return true
	if cname == "tiptoe" and current_state == "tiptoe":
		return true
	if cname == "walk_back_scared" and current_state == "walk_back_scared":
		return true
	if cname == _active_calm_idle() or cname == active_idle_clip or cname == idle_seq.current_clip or cname == active_talk_clip or cname == active_action_clip:
		return true
	if cname in queued_talk_clips:
		return true
	return false


func _touch_clip_lru(cname: String) -> void:
	if _is_core_clip(cname):
		return
	var idx := _clip_lru.find(cname)
	if idx >= 0:
		_clip_lru.remove_at(idx)
	_clip_lru.append(cname)
	while _clip_lru.size() > MAX_RESIDENT_DYNAMIC_CLIPS:
		var victim: String = str(_clip_lru.pop_front())
		if not _is_core_clip(victim):
			clips.erase(victim)
			clip_mouth_open.erase(victim)


func evict_inactive_clips(keep_core := true) -> void:
	# Free GPU VRAM of unused / off-lighting / off-scene clips cleanly!
	for cname in clips.keys():
		var cs := str(cname)
		if keep_core and _is_core_clip(cs):
			continue
		clips.erase(cs)
		clip_mouth_open.erase(cs)
	_clip_lru.clear()
	_pending_async_clips.clear()


func _load_locomotion_json(jpath: String, mode_str: String) -> void:
	if not FileAccess.file_exists(jpath):
		return
	var f := FileAccess.open(jpath, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	var cum: Array[float] = []
	for v in d.get("cum_u", []):
		cum.append(float(v))
	if mode_str == "run":
		run_stride_px = float(d.get("stride_px", 544.9))
		run_natural_speed = float(d.get("recommended_speed_px_s", 433.4))
		run_cum_u = cum
	elif mode_str == "tiptoe":
		tiptoe_stride_px = float(d.get("stride_px", 427.1))
		tiptoe_natural_speed = float(d.get("recommended_speed_px_s", 221.2))
		tiptoe_cum_u = cum
	elif mode_str == "walk_back_scared":
		walk_back_scared_stride_px = float(d.get("stride_px", 489.2))
		walk_back_scared_cum_u = cum
	elif mode_str == "walk_shout":
		walk_shout_stride_px = float(d.get("stride_px", 320.3))
		walk_shout_natural_speed = float(d.get("recommended_speed_px_s", 215.0))
		walk_shout_cum_u = cum
	else:
		walk_stride_px = float(d.get("stride_px", 278.1))
		walk_natural_speed = float(d.get("recommended_speed_px_s", 218.5))
		walk_cum_u = cum
		walk_footstep_frames.clear()
		for fv in d.get("footstep_frames", []):
			walk_footstep_frames.append(int(fv))


func _load_transition_root_motion(cname: String) -> void:
	var jpath := base_dir + cname + "/" + cname + "_root_motion.json"
	if not FileAccess.file_exists(jpath):
		return
	var f := FileAccess.open(jpath, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var arr: Array[float] = []
	for v in (parsed as Dictionary).get("cum_px", []):
		arr.append(float(v))
	if not arr.is_empty():
		transition_cum_px[cname] = arr


func _sample_transition_cum_px(cname: String, clk: float) -> float:
	var arr: Array = transition_cum_px.get(cname, [])
	if arr.is_empty():
		return 0.0
	var max_i := arr.size() - 1
	var c := clampf(clk, 0.0, float(max_i))
	var i0 := int(floor(c))
	var i1 := mini(i0 + 1, max_i)
	return lerpf(float(arr[i0]), float(arr[i1]), c - float(i0))


func _transition_frame_cum_px(cname: String, idx: int) -> float:
	var arr: Array = transition_cum_px.get(cname, [])
	if arr.is_empty():
		return 0.0
	return float(arr[clampi(idx, 0, arr.size() - 1)])


func _transition_total_px(cname: String, fallback: float) -> float:
	var arr: Array = transition_cum_px.get(cname, [])
	return float(arr[arr.size() - 1]) if not arr.is_empty() else fallback


func _calc_transition_fps(cname: String, clk: float, fallback_fps: float) -> float:
	var arr: Array = transition_cum_px.get(cname, [])
	if arr.size() < 2:
		return fallback_fps
	var i0 := clampi(int(floor(clk)), 0, arr.size() - 2)
	var step_px := float(arr[i0 + 1]) - float(arr[i0])
	if cname == "turn_to_walk" or cname == "walk_turn":
		if step_px < 1.5:
			return _clip_fps(cname, fallback_fps)
		# Exact 1:1 ground-velocity match into `walk` so step-out never accelerates/decelerates or skates!
		return clampf(get_natural_walk_speed() / step_px, 11.0, 28.0)
	if cname == "walk_start" and step_px >= 5.0:
		return clampf(get_natural_walk_speed() / step_px, 18.0, 30.0)
	return _clip_fps(cname, fallback_fps)


func step_active_transition(dt: float, move_dir: Vector2) -> float:
	# Atomic exact-root-motion + 0.00px 60/144Hz sub-pixel residual step for turn_to_walk, walk_turn,
	# walk_start, walk_stop_L, and walk_stop_R! Returns exact normalized world displacement (scale=1.0).
	var mdir := move_dir.normalized() if move_dir.length_squared() > 0.0001 else Vector2(1.0 if facing_right else -1.0, 0.0)
	_transition_stepped_frame = true

	if turning:
		var turn_arr: Array = _get_clip(active_turn_clip)
		if turn_arr.is_empty():
			set_facing(pending_turn_face)
			transition_subpixel_offset = Vector2.ZERO
			return 0.0
		var t_len := turn_arr.size()
		var is_direct := (active_turn_clip == "turn_to_walk" or active_turn_clip == "walk_turn")
		var is_walk_turn := (current_state == "walk" or current_state == "run" or current_state == "tiptoe")
		if not is_direct and is_walk_turn and turn_walk_exit_frame > 0 and turn_walk_exit_frame < t_len:
			t_len = turn_walk_exit_frame
		var prev_disp := _sample_transition_cum_px(active_turn_clip, turn_clock)
		var fallback_fps := 25.0 if is_direct else (48.0 if is_walk_turn else 40.0)
		var t_fps := _calc_transition_fps(active_turn_clip, turn_clock, fallback_fps)
		var prev_tidx := int(turn_clock)
		turn_clock += dt * t_fps
		var tidx := int(turn_clock)
		if active_turn_clip == "turn_to_walk" and ((prev_tidx < 31 and tidx >= 31) or (prev_tidx < 43 and tidx >= 43)):
			footstep_hit.emit(global_position)
		elif active_turn_clip == "walk_turn" and ((prev_tidx < 26 and tidx >= 26) or (prev_tidx < 40 and tidx >= 40)):
			footstep_hit.emit(global_position)
		if tidx >= t_len:
			var end_disp := _sample_transition_cum_px(active_turn_clip, float(t_len - 1))
			turning = false
			facing_right = (pending_turn_face != "left")
			pending_turn_face = ""
			transition_subpixel_offset = Vector2.ZERO
			if is_direct:
				starting_walk = false
				var exit_f := 1 if (active_turn_clip == "walk_turn" and walk_cum_u.size() > 1) else 0
				walk_frame_idx = exit_f
				walk_dist_accum = (walk_cum_u[exit_f] * walk_stride_px) if exit_f > 0 else 0.0
				run_dist_accum = 0.0
				run_frame_idx = 0
				tiptoe_dist_accum = 0.0
				tiptoe_frame_idx = 0
			elif current_state == "walk" and _has_clip("walk_start"):
				_ensure_clip_loaded("walk_start")
				starting_walk = true
				walk_start_clock = turn_walk_start_entry
				walk_dist_accum = 0.0
				walk_frame_idx = 0
			else:
				walk_dist_accum = 0.0
				walk_frame_idx = 0
				run_dist_accum = 0.0
				run_frame_idx = 0
				tiptoe_dist_accum = 0.0
				tiptoe_frame_idx = 0
			return maxf(0.0, end_disp - prev_disp)
		var cur_disp := _sample_transition_cum_px(active_turn_clip, turn_clock)
		var f_disp := _transition_frame_cum_px(active_turn_clip, tidx)
		transition_subpixel_offset = -mdir * (cur_disp - f_disp)
		return maxf(0.0, cur_disp - prev_disp)

	if starting_walk and current_state == "walk":
		var ws_arr: Array = _get_clip("walk_start")
		if ws_arr.is_empty():
			starting_walk = false
			transition_subpixel_offset = Vector2.ZERO
			return 0.0
		var prev_disp := _sample_transition_cum_px("walk_start", walk_start_clock)
		var prev_ws := int(walk_start_clock)
		var ws_fps := _calc_transition_fps("walk_start", walk_start_clock, WALK_START_FPS)
		walk_start_clock += dt * ws_fps
		var ws_idx := int(walk_start_clock)
		if (prev_ws < 14 and ws_idx >= 14) or (prev_ws < 34 and ws_idx >= 34):
			footstep_hit.emit(global_position)
		if ws_idx >= ws_arr.size():
			var end_disp := _sample_transition_cum_px("walk_start", float(ws_arr.size() - 1))
			starting_walk = false
			walk_start_clock = 0.0
			transition_subpixel_offset = Vector2.ZERO
			var w_sz := maxi(1, _get_clip("walk").size())
			var exit_f := clampi(walk_start_exit_walk_frame, 0, w_sz - 1)
			walk_frame_idx = exit_f
			walk_dist_accum = (walk_cum_u[exit_f] * walk_stride_px) if (exit_f > 0 and exit_f < walk_cum_u.size()) else 0.0
			return maxf(0.0, end_disp - prev_disp)
		var cur_disp := _sample_transition_cum_px("walk_start", walk_start_clock)
		var f_disp := _transition_frame_cum_px("walk_start", ws_idx)
		transition_subpixel_offset = -mdir * (cur_disp - f_disp)
		return maxf(0.0, cur_disp - prev_disp)

	if stopping_walk and current_state == "idle":
		var wp_arr: Array = _get_clip(walk_stop_clip)
		if wp_arr.is_empty():
			stopping_walk = false
			transition_subpixel_offset = Vector2.ZERO
			return 0.0
		var prev_disp := _sample_transition_cum_px(walk_stop_clip, walk_stop_clock)
		var prev_wp := int(walk_stop_clock)
		var w_fps := _clip_fps(walk_stop_clip, 35.0 if walk_stop_clip == "walk_stop_R" else WALK_STOP_FPS)
		walk_stop_clock += dt * w_fps
		var wp_idx := int(walk_stop_clock)
		var step_f := 10 if walk_stop_clip == "walk_stop_R" else 8
		if prev_wp < step_f and wp_idx >= step_f:
			footstep_hit.emit(global_position)
		if wp_idx >= wp_arr.size():
			var end_disp := _sample_transition_cum_px(walk_stop_clip, float(wp_arr.size() - 1))
			stopping_walk = false
			walk_stop_clock = 0.0
			clock = 0.0
			transition_subpixel_offset = Vector2.ZERO
			return maxf(0.0, end_disp - prev_disp)
		var cur_disp := _sample_transition_cum_px(walk_stop_clip, walk_stop_clock)
		var f_disp := _transition_frame_cum_px(walk_stop_clip, wp_idx)
		transition_subpixel_offset = -mdir * (cur_disp - f_disp)
		return maxf(0.0, cur_disp - prev_disp)

	transition_subpixel_offset = Vector2.ZERO
	return 0.0


func _has_clip(cname: String) -> bool:
	return clip_defs_cfg.has(cname) or clips.has(cname)


func _ensure_clip_loaded(cname: String) -> Array:
	if clips.has(cname):
		return clips[cname]
	if _pending_async_clips.has(cname):
		var info: Dictionary = _pending_async_clips[cname]
		_pending_async_clips.erase(cname)
		return _build_clip_from_atlas_dict(cname, info["meta"])
	var arr: Array = []
	var cdir := base_dir + cname + "/"
	var atlas_json := cdir + "atlas.json"
	if FileAccess.file_exists(atlas_json):
		var f := FileAccess.open(atlas_json, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				return _build_clip_from_atlas_dict(cname, parsed as Dictionary)
	else:
		var count: int = int(clip_defs_cfg.get(cname, 0))
		for i in range(count):
			var t := _load_tex(cdir + "f_%03d.png" % i)
			if t:
				arr.append(t)
	clips[cname] = arr
	_touch_clip_lru(cname)
	return arr


func _get_clip(cname: String) -> Array:
	if not _has_clip(cname):
		return []
	return _ensure_clip_loaded(cname)


func _active_calm_idle() -> String:
	if indoor_mode and indoor_calm_idle_clip != "" and _has_clip(indoor_calm_idle_clip):
		return indoor_calm_idle_clip
	return calm_idle_clip


func _active_expressive_idles() -> Array[String]:
	if indoor_mode and not indoor_expressive_idle_clips.is_empty():
		return indoor_expressive_idle_clips
	return expressive_idle_clips


func set_indoor_mode(is_indoor: bool) -> void:
	var changed := (indoor_mode != is_indoor)
	indoor_mode = is_indoor
	var want_calm := _active_calm_idle()
	if current_state == "idle":
		active_idle_clip = want_calm
		active_idle_anim = want_calm
		clock = 0.0
	if changed:
		evict_inactive_clips(true)
	_ensure_clip_loaded(want_calm)
	if indoor_mode:
		preload_clips_async(_active_expressive_idles())


func get_natural_walk_speed() -> float:
	return walk_natural_speed * walk_speed_boost


func get_run_speed() -> float:
	# Noticeably brisker sprint (~2.0x walk speed); advance_run_distance() keeps boots 100% locked!
	return maxf(run_natural_speed * 1.24, get_natural_walk_speed() * 1.88)


func get_tiptoe_speed() -> float:
	# Cautious sneaky tiptoe (~56% of normal walk speed); advance_tiptoe_distance() keeps boots 100% locked!
	return tiptoe_natural_speed * 0.67


func is_turning() -> bool:
	# Returns true BOTH during the active 180-deg pivot AND during the 1-3 frame stride deceleration
	# before pivot starts so Main.gd NEVER moonwalks backwards before turning!
	return turning or pending_turn_face != ""


func get_turn_progress() -> float:
	if not turning:
		return 0.0
	var turn_arr: Array = _get_clip(active_turn_clip)
	if turn_arr.is_empty():
		return 1.0
	return clampf(turn_clock / float(turn_arr.size()), 0.0, 1.0)


func is_turn_waiting_stride() -> bool:
	return (not turning) and pending_turn_face != "" and pending_turn_clip == "walk_turn"


func get_turn_move_speed_mult() -> float:
	if not turning or (active_turn_clip != "turn_to_walk" and active_turn_clip != "walk_turn"):
		return 0.0
	var u := get_turn_progress()
	var start_u := walk_turn_move_start if active_turn_clip == "walk_turn" else turn_to_walk_move_start
	if u < start_u:
		return 0.0
	var ramp_end := minf(1.0, start_u + 0.09)
	if u >= ramp_end:
		return 1.0
	var t := clampf((u - start_u) / maxf(0.01, ramp_end - start_u), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func is_starting_walk() -> bool:
	return starting_walk


func is_stopping_walk() -> bool:
	return stopping_walk


func _clip_len(cname: String) -> int:
	return _get_clip(cname).size()


func _clip_fps(cname: String, fallback: float = 24.0) -> float:
	if clip_defs_cfg.has(cname) and typeof(clip_defs_cfg[cname]) == TYPE_DICTIONARY:
		return float((clip_defs_cfg[cname] as Dictionary).get("fps", fallback))
	return fallback


func is_in_expressive_idle() -> bool:
	return idle_seq.is_in_expressive_idle()


func is_concluding_idle() -> bool:
	return idle_seq.is_concluding()


func request_idle_interrupt(fast: bool = false) -> bool:
	return idle_seq.request_interrupt(fast, Callable(self, "_clip_len"))


func queue_next_idle(idle_id: String) -> void:
	idle_seq.queue_next_idle(idle_id)


func force_start_idle(idle_id: String) -> bool:
	return idle_seq.force_start_idle(idle_id, _active_calm_idle())


func get_walk_start_speed_mult() -> float:
	if not starting_walk:
		return 1.0
	var ws_arr: Array = _get_clip("walk_start")
	if ws_arr.is_empty():
		return 1.0
	# Frames 0..13: hands lowering off hips + weight shift while both sneakers remain planted (0.0 drift!).
	# Frames 14..25: smooth organic push-off acceleration into full stride velocity (1.0x from frame 25..end -> walk[0]!).
	if walk_start_clock < 14.0:
		return 0.0
	var ramp_end := minf(25.0, float(ws_arr.size()))
	if walk_start_clock >= ramp_end:
		return 1.0
	var t := clampf((walk_start_clock - 14.0) / maxf(1.0, ramp_end - 14.0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func get_walk_stop_speed_mult() -> float:
	if not stopping_walk:
		return 0.0
	if walk_stop_clip == "walk_stop_R":
		if walk_stop_clock < 3.0:
			return 0.65 * walk_stop_speed_scale
		if walk_stop_clock >= 14.5:
			return 0.0
		var tr := clampf((walk_stop_clock - 3.0) / 11.5, 0.0, 1.0)
		return 0.65 * (1.0 - tr * tr * (3.0 - 2.0 * tr)) * walk_stop_speed_scale
	# walk_stop_L: frames 0..8 pin planted left sole (~1.0x), frames 8..16 settle (~0.75->0), frames 16..30 stationary!
	if walk_stop_clock < 8.0:
		return 1.0 * walk_stop_speed_scale
	if walk_stop_clock >= 16.0:
		return 0.0
	var tl := clampf((walk_stop_clock - 8.0) / 8.0, 0.0, 1.0)
	return (1.0 - tl * tl * (3.0 - 2.0 * tl)) * walk_stop_speed_scale


func has_dual_walk_stops() -> bool:
	return _has_clip("walk_stop_L") and _has_clip("walk_stop_R")


func try_begin_walk_stop(rem_dist_world: float, actor_scale: float, dt: float = 0.016) -> bool:
	# Zero-cut dual half-step stopping: ALWAYS exits strictly at exact walk[0] (walk_stop_L) or walk[half] (walk_stop_R)!
	if stopping_walk or turning or starting_walk or not has_dual_walk_stops():
		return false
	var w_arr: Array = _get_clip("walk")
	var n := maxi(1, w_arr.size())
	var half := walk_stop_R_trigger_frame if (walk_stop_R_trigger_frame > 0 and walk_stop_R_trigger_frame < n) else (n / 2)
	var at_L := (walk_frame_idx <= 2 or walk_frame_idx >= n - 2)
	var at_R := (absi(walk_frame_idx - half) <= 2)
	if rem_dist_world <= 16.0:
		_stop_wait_elapsed += dt
	else:
		_stop_wait_elapsed = 0.0
	var max_L_dist := maxf(102.0, _transition_total_px("walk_stop_L", 92.0) * 1.15) * actor_scale
	var max_R_dist := maxf(46.0, _transition_total_px("walk_stop_R", 12.0) + 38.0) * actor_scale
	if at_L and (rem_dist_world <= max_L_dist or _stop_wait_elapsed > 0.0):
		_ensure_clip_loaded("walk_stop_L")
		walk_stop_clip = "walk_stop_L"
		stopping_walk = true
		walk_stop_clock = 0.0
		_stop_wait_elapsed = 0.0
		walk_subpixel_offset = Vector2.ZERO
		transition_subpixel_offset = Vector2.ZERO
		walk_stop_speed_scale = 1.0
		return true
	if at_R and (rem_dist_world <= max_R_dist or _stop_wait_elapsed > 0.0):
		_ensure_clip_loaded("walk_stop_R")
		walk_stop_clip = "walk_stop_R"
		stopping_walk = true
		walk_stop_clock = 0.0
		_stop_wait_elapsed = 0.0
		walk_subpixel_offset = Vector2.ZERO
		transition_subpixel_offset = Vector2.ZERO
		walk_stop_speed_scale = 1.0
		return true
	# Safety wall fallback only if pinned at walkbox edge for >0.55s without advancing frames
	if _stop_wait_elapsed > 0.55:
		var use_L := (mini(walk_frame_idx, n - walk_frame_idx) <= absi(walk_frame_idx - half))
		walk_stop_clip = "walk_stop_L" if use_L else "walk_stop_R"
		_ensure_clip_loaded(walk_stop_clip)
		stopping_walk = true
		walk_stop_clock = 0.0
		_stop_wait_elapsed = 0.0
		walk_subpixel_offset = Vector2.ZERO
		walk_stop_speed_scale = 0.0
		return true
	return false


func set_facing(face: String) -> void:
	# Instant facing set (used on scene spawn / teleport / QA)
	turning = false
	pending_turn_face = ""
	facing_right = (face != "left")
	if sprite:
		var sx := absf(sprite.scale.x)
		if sx < 0.01:
			sx = display_scale
		sprite.scale.x = sx if facing_right else -sx


func request_facing(face: String, for_walk: bool = false) -> void:
	# Seamless direct 180-deg turning:
	#   - Idle -> Walk: dedicated `turn_to_walk` (drops hands ONCE, pivots toward camera, steps straight into walk[0]!)
	#   - Walk -> Walk: dedicated `walk_turn` (waits cleanly for walk[0] passing pose, reverses with loose arms -> walk[0]!)
	#   - Idle -> Idle: classic `turn` (hands settle back onto hips because actor stays idle)
	var want_right := (face != "left")
	if want_right == facing_right:
		if not turning:
			pending_turn_face = ""
		return
	if turning:
		return
	var walking_now := (current_state == "walk" or current_state == "run" or current_state == "tiptoe")
	var loose_arms := (walking_now and not starting_walk) or (stopping_walk and walk_stop_clock < 14.0)
	var target_clip := "turn"
	if loose_arms and _has_clip("walk_turn"):
		target_clip = "walk_turn"
	elif (for_walk or walking_now) and _has_clip("turn_to_walk"):
		target_clip = "turn_to_walk"
	var turn_arr: Array = _get_clip(target_clip)
	if turn_arr.is_empty():
		turn_arr = _get_clip("turn")
		target_clip = "turn"
	if turn_arr.is_empty():
		set_facing(face)
		return
	if target_clip == "walk_turn" and current_state == "walk" and not stopping_walk:
		var w_n := maxi(1, _get_clip("walk").size())
		if walk_frame_idx >= w_n - 2:
			_begin_turn(face, "walk_turn")
		else:
			pending_turn_face = face
			pending_turn_clip = "walk_turn"
			pending_turn_wait = 0.0
	else:
		_begin_turn(face, target_clip)


func _begin_turn(target_face: String, clip_name: String = "turn") -> void:
	stopping_walk = false
	starting_walk = false
	active_turn_clip = clip_name if _has_clip(clip_name) else "turn"
	_ensure_clip_loaded(active_turn_clip)
	turning = true
	turn_clock = 0.0
	pending_turn_face = target_face
	pending_turn_clip = active_turn_clip
	walk_subpixel_offset = Vector2.ZERO


func _is_neutral_stride_frame() -> bool:
	if current_state == "walk":
		var w_arr: Array = _get_clip("walk")
		var n: int = w_arr.size()
		if n <= 0:
			return true
		var half: int = n / 2
		return walk_frame_idx <= 1 or walk_frame_idx >= n - 2 or abs(walk_frame_idx - half) <= 1
	if current_state == "run":
		var r_arr: Array = _get_clip("run")
		var nr: int = r_arr.size()
		if nr <= 0:
			return true
		var halfr: int = nr / 2
		return run_frame_idx <= 1 or run_frame_idx >= nr - 2 or abs(run_frame_idx - halfr) <= 1
	return true


func _pick_next_non_repeating(pool: Array, last_name: String) -> String:
	var candidates: Array = []
	for item in pool:
		if str(item) != last_name and _has_clip(str(item)):
			candidates.append(str(item))
	if candidates.is_empty():
		return str(pool[0]) if not pool.is_empty() else calm_idle_clip
	return candidates[randi() % candidates.size()]


func _tokenize_words(text: String) -> PackedStringArray:
	var clean := text.to_lower()
	var out := PackedStringArray()
	var cur := ""
	for i in range(clean.length()):
		var ch := clean[i]
		if (ch >= "a" and ch <= "z") or ch == "'":
			cur += ch
		else:
			if cur != "":
				out.append(cur)
				cur = ""
	if cur != "":
		out.append(cur)
	return out


func _apply_directional_pointing(list: Array[String], target_rel_dir: String, is_explicit_cue: bool) -> Array[String]:
	# 3-Way Spatial Direction-Aware Pointing:
	#   - "back"      -> swap forward/low finger point into over-the-shoulder thumb jerk (`talk_thumb_back`)!
	#   - "front_low" -> swap forward/upward point into downward ground point (`talk_point_low`), and open
	#                    low-object examine lines naturally with `talk_point_low`!
	#   - "front"     -> swap `talk_thumb_back` / `talk_point_low` into eye-level `talk_point`!
	#   - ""          -> never allow heuristic rules to point blindly at empty air (fallback to `talk_explain`)!
	var out: Array[String] = []
	for i in range(list.size()):
		var c := list[i]
		var mapped := c
		if target_rel_dir == "back" and (c == "talk_point" or c == "talk_point_low") and _has_clip("talk_thumb_back"):
			mapped = "talk_thumb_back"
		elif target_rel_dir == "front_low" and _has_clip("talk_point_low"):
			if c == "talk_point" or c == "talk_thumb_back":
				mapped = "talk_point_low"
			elif i == 0 and (c == "talk_open" or c == "talk_explain"):
				# When examining a low/ground object, start with a clear downward point instead of neutral standing!
				mapped = "talk_point_low"
		elif target_rel_dir == "front" and (c == "talk_thumb_back" or c == "talk_point_low") and _has_clip("talk_point"):
			mapped = "talk_point"
		elif target_rel_dir == "" and not is_explicit_cue and (c == "talk_point" or c == "talk_point_low" or c == "talk_thumb_back"):
			mapped = "talk_explain" if _has_clip("talk_explain") else "talk_open"
		out.append(mapped)
	return out


func set_dialogue_line(line_id: String, subtitle: String, p_emotion := "neutral", target_rel_dir := "") -> void:
	# 0. Check automated Rhubarb-pause-synced multi-clause timeline first!
	queued_talk_clips.clear()
	active_timeline.clear()
	active_timeline_idx = 0
	line_elapsed = 0.0

	if line_id != "" and line_cue_timelines.has(line_id):
		var raw_tl: Variant = line_cue_timelines[line_id]
		if typeof(raw_tl) == TYPE_ARRAY and not (raw_tl as Array).is_empty():
			var clip_names: Array[String] = []
			var times: Array[float] = []
			for entry in (raw_tl as Array):
				if typeof(entry) == TYPE_DICTIONARY:
					var cn := str((entry as Dictionary).get("clip", ""))
					if _has_clip(cn):
						clip_names.append(cn)
						times.append(float((entry as Dictionary).get("t", 0.0)))
			var dir_clips := _apply_directional_pointing(clip_names, target_rel_dir, line_cues.has(line_id))
			for i in range(dir_clips.size()):
				active_timeline.append({"t": times[i], "clip": dir_clips[i]})
				queued_talk_clips.append(dir_clips[i])
			if not active_timeline.is_empty():
				active_talk_clip = str(active_timeline[0]["clip"])
				last_talk_clip = active_talk_clip
				clock = 0.0
				for qc in queued_talk_clips:
					_ensure_clip_loaded(qc)
				return

	# 1. Check explicit dramatic/comedic per-line acting cues!
	if line_id != "" and line_cues.has(line_id):
		var raw_cues: Array[String] = []
		for c in line_cues[line_id]:
			if _has_clip(str(c)):
				raw_cues.append(str(c))
		queued_talk_clips = _apply_directional_pointing(raw_cues, target_rel_dir, true)
		if not queued_talk_clips.is_empty():
			active_talk_clip = queued_talk_clips[0]
			last_talk_clip = active_talk_clip
			clock = 0.0
			for qc in queued_talk_clips:
				_ensure_clip_loaded(qc)
			return

	# 2. Generalized Whole-Word + Phrase + Emotion Acting Director
	var lower_sub := subtitle.to_lower()
	var words := _tokenize_words(lower_sub)
	var word_set := {}
	for w in words:
		word_set[w] = true

	var best_score := 0
	var best_clips: Array[String] = []

	for rule in dialogue_intents:
		var score := 0
		var r_emos: Array = rule.get("emotions", [])
		if p_emotion != "" and p_emotion in r_emos:
			score += 6
		for ww in rule.get("whole_words", []):
			if word_set.has(str(ww).to_lower()):
				score += 3
		for ph in rule.get("phrases", []):
			if lower_sub.find(str(ph).to_lower()) != -1:
				score += 4
		for punc in rule.get("punctuation", []):
			if lower_sub.find(str(punc)) != -1:
				score += 2
		if score > best_score:
			best_score = score
			best_clips.clear()
			for c in rule.get("clips", []):
				if _has_clip(str(c)):
					best_clips.append(str(c))

	if best_score > 0 and not best_clips.is_empty():
		if best_clips.size() > 1 and best_clips[0] == last_talk_clip and best_score < 6:
			var rotated: Array[String] = best_clips.duplicate()
			var first: String = str(rotated.pop_front())
			rotated.append(first)
			queued_talk_clips = rotated
		else:
			queued_talk_clips = best_clips
	else:
		var p1 := _pick_next_non_repeating(default_talk_clips, last_talk_clip)
		var p2 := _pick_next_non_repeating(default_talk_clips, p1)
		queued_talk_clips = [p1, p2]

	if not queued_talk_clips.is_empty():
		queued_talk_clips = _apply_directional_pointing(queued_talk_clips, target_rel_dir, false)
		active_talk_clip = queued_talk_clips[0]
		last_talk_clip = active_talk_clip
		clock = 0.0
		# Preload ALL queued clips synchronously BEFORE audio.play_voice() begins so there is
		# ZERO mid-sentence main-thread decode stall or audio/animation desync!
		for qc in queued_talk_clips:
			_ensure_clip_loaded(qc)


func set_rig_state(target_state: String, p_emotion: String, p_viseme: String, p_walk_scale := 1.0) -> void:
	emotion = p_emotion
	viseme = p_viseme
	walk_speed_scale = p_walk_scale
	if target_state != current_state:
		var prev := current_state
		current_state = target_state
		if target_state == "idle":
			active_idle_clip = _active_calm_idle()
			active_idle_anim = active_idle_clip
			calm_loops_remaining = randi_range(calm_loops_min, calm_loops_max)
			idle_seq.reset_to_calm(active_idle_clip)
			starting_walk = false
			clock = 0.0
		elif target_state == "talk":
			idle_seq.reset_to_calm(_active_calm_idle())
			stopping_walk = false
			if prev != "talk":
				if queued_talk_clips.is_empty():
					active_talk_clip = _pick_next_non_repeating(default_talk_clips, last_talk_clip)
					last_talk_clip = active_talk_clip
				clock = 0.0
		elif target_state == "walk" or target_state == "walk_shout":
			idle_seq.reset_to_calm(_active_calm_idle())
			stopping_walk = false
			if prev != "walk" and prev != "walk_shout":
				walk_dist_accum = 0.0
				walk_frame_idx = 0
				walk_shout_dist_accum = 0.0
				walk_shout_frame_idx = 0
				if prev == "idle" and target_state == "walk" and _has_clip("walk_start") and not turning:
					_ensure_clip_loaded("walk_start")
					starting_walk = true
					walk_start_clock = 0.0
				else:
					starting_walk = false
		elif target_state == "run":
			stopping_walk = false
			if prev != "run":
				run_dist_accum = 0.0
				run_frame_idx = 0
		elif target_state == "tiptoe":
			stopping_walk = false
			if prev != "tiptoe":
				tiptoe_dist_accum = 0.0
				tiptoe_frame_idx = 0
		else:
			stopping_walk = false
			clock = 0.0


func _lookup_cum_u(u: float, cum_u: Array[float], n: int) -> int:
	return int(_lookup_cum_u_nearest(u, cum_u, n)["idx"])


func _lookup_cum_u_nearest(u: float, cum_u: Array[float], n: int) -> Dictionary:
	if cum_u.size() == n and n > 0:
		var best_i := 0
		var best_du := 999.0
		for i in range(n):
			var d := u - cum_u[i]
			if d > 0.5:
				d -= 1.0
			elif d < -0.5:
				d += 1.0
			if absf(d) < absf(best_du):
				best_du = d
				best_i = i
		return {"idx": best_i, "du": best_du}
	return {"idx": int(floor(u * float(n))) % maxi(1, n), "du": 0.0}


func _resolve_move_dir(move_dir: Vector2) -> Vector2:
	if move_dir.length_squared() > 0.0001:
		return move_dir.normalized()
	return Vector2(1.0 if facing_right else -1.0, 0.0)


func _emit_crossed_footsteps(prev_idx: int, cur_idx: int, n_frames: int) -> void:
	if walk_footstep_frames.is_empty() or prev_idx == cur_idx or n_frames <= 1:
		return
	var step_span := posmod(cur_idx - prev_idx, n_frames)
	if step_span <= 0 or step_span > 8:
		return
	for s in range(1, step_span + 1):
		var fi := (prev_idx + s) % n_frames
		if fi in walk_footstep_frames:
			footstep_hit.emit(global_position)
			return


func advance_walk_distance(delta_world_px: float, actor_scale: float, move_dir: Vector2 = Vector2.ZERO) -> void:
	if turning or starting_walk:
		walk_subpixel_offset = Vector2.ZERO
		return
	_walk_move_dir = _resolve_move_dir(move_dir)
	var norm_px := delta_world_px / maxf(0.15, actor_scale)
	var arr: Array = _get_clip("walk")
	if not arr.is_empty():
		var prev_idx := walk_frame_idx
		walk_dist_accum = fposmod(walk_dist_accum + norm_px, maxf(1.0, walk_stride_px))
		var u := walk_dist_accum / maxf(1.0, walk_stride_px)
		var res := _lookup_cum_u_nearest(u, walk_cum_u, arr.size())
		walk_frame_idx = int(res["idx"])
		# Exact fractional sub-pixel residual cancels 60/144Hz-vs-24fps sawtooth foot jitter to 0.00px!
		walk_subpixel_offset = -_walk_move_dir * (float(res["du"]) * walk_stride_px)
		_emit_crossed_footsteps(prev_idx, walk_frame_idx, arr.size())
	if _has_clip("walk_shout"):
		var ws_arr: Array = _get_clip("walk_shout")
		if not ws_arr.is_empty():
			walk_shout_dist_accum = fposmod(walk_shout_dist_accum + norm_px, maxf(1.0, walk_shout_stride_px))
			var u_ws := walk_shout_dist_accum / maxf(1.0, walk_shout_stride_px)
			walk_shout_frame_idx = _lookup_cum_u(u_ws, walk_shout_cum_u, ws_arr.size())


func advance_run_distance(delta_world_px: float, actor_scale: float, move_dir: Vector2 = Vector2.ZERO) -> void:
	if turning or pending_turn_face != "":
		walk_subpixel_offset = Vector2.ZERO
		return
	var arr: Array = _get_clip("run")
	if arr.is_empty():
		advance_walk_distance(delta_world_px, actor_scale, move_dir)
		return
	_walk_move_dir = _resolve_move_dir(move_dir)
	var norm_px := delta_world_px / maxf(0.15, actor_scale)
	run_dist_accum = fposmod(run_dist_accum + norm_px, maxf(1.0, run_stride_px))
	var u := run_dist_accum / maxf(1.0, run_stride_px)
	var res := _lookup_cum_u_nearest(u, run_cum_u, arr.size())
	run_frame_idx = int(res["idx"])
	walk_subpixel_offset = -_walk_move_dir * (float(res["du"]) * run_stride_px)


func advance_tiptoe_distance(delta_world_px: float, actor_scale: float, move_dir: Vector2 = Vector2.ZERO) -> void:
	if turning or pending_turn_face != "":
		walk_subpixel_offset = Vector2.ZERO
		return
	var arr: Array = _get_clip("tiptoe")
	if arr.is_empty():
		advance_walk_distance(delta_world_px, actor_scale, move_dir)
		return
	_walk_move_dir = _resolve_move_dir(move_dir)
	var norm_px := delta_world_px / maxf(0.15, actor_scale)
	tiptoe_dist_accum = fposmod(tiptoe_dist_accum + norm_px, maxf(1.0, tiptoe_stride_px))
	var u := tiptoe_dist_accum / maxf(1.0, tiptoe_stride_px)
	var res := _lookup_cum_u_nearest(u, tiptoe_cum_u, arr.size())
	tiptoe_frame_idx = int(res["idx"])
	walk_subpixel_offset = -_walk_move_dir * (float(res["du"]) * tiptoe_stride_px)


func play_action_clip(clip_name: String, fps := 24.0, reverse := false) -> void:
	if not _has_clip(clip_name):
		active_action_clip = ""
		action_reverse = false
		return
	_ensure_clip_loaded(clip_name)
	active_action_clip = clip_name
	action_clock = 0.0
	action_fps = fps
	action_reverse = reverse


func is_playing_action() -> bool:
	return active_action_clip != ""


func get_action_progress() -> float:
	if active_action_clip == "":
		return 1.0
	var arr: Array = _get_clip(active_action_clip)
	if arr.is_empty():
		return 1.0
	return clampf(action_clock / float(arr.size()), 0.0, 1.0)


func force_clip_for_qa(clip_name: String, frame_idx: int) -> void:
	qa_locked_clip = clip_name
	qa_locked_frame = frame_idx
	turning = false
	pending_turn_face = ""
	var arr: Array = _get_clip(clip_name)
	if sprite and not arr.is_empty():
		sprite.offset = Vector2(0.0, feet_offset_y)
		sprite.scale = Vector2(display_scale if facing_right else -display_scale, display_scale)
		sprite.texture = arr[clampi(frame_idx, 0, arr.size() - 1)]


func _advance_lipsync_clock(cur_clk: float, dt: float, _clip_name: String, n_frames: int, v: String) -> float:
	if n_frames <= 0:
		return 0.0
	# Steady, natural real-time cartoon framerate (12.0 fps for 36f 4s clips — ZERO per-frame FPS pumping!).
	# Only eases gently during genuine multi-frame breath pauses (>0.18s) so arms NEVER jerk or stutter.
	var native_fps := clampf(float(n_frames) / 3.0, 9.0, 14.0)
	if v == "X":
		silence_hold += dt
	else:
		silence_hold = 0.0
	var target_fps := native_fps * 0.68 if silence_hold >= 0.18 else native_fps
	smooth_talk_fps = lerpf(smooth_talk_fps, target_fps, 1.0 - exp(-5.0 * dt))
	return fposmod(cur_clk + dt * smooth_talk_fps, float(n_frames))


func update_facial_and_blink(dt: float, allow_idle_variety := true) -> void:
	if not sprite:
		return
	if qa_locked_clip != "" and qa_locked_frame >= 0:
		var qarr: Array = _get_clip(qa_locked_clip)
		if not qarr.is_empty():
			sprite.position = Vector2.ZERO
			sprite.offset = Vector2(0.0, feet_offset_y)
			sprite.scale = Vector2(display_scale if facing_right else -display_scale, display_scale)
			sprite.texture = qarr[clampi(qa_locked_frame, 0, qarr.size() - 1)]
		return

	var stepped_already := _transition_stepped_frame
	_transition_stepped_frame = false

	# Wait cleanly for exact walk[35] -> walk_turn[0] passing pose before entering `walk_turn`!
	if not turning and pending_turn_face != "":
		if pending_turn_clip == "walk_turn" and current_state == "walk":
			pending_turn_wait += dt
			var w_n := maxi(1, _get_clip("walk").size())
			if walk_frame_idx >= w_n - 2 or pending_turn_wait >= 0.85:
				_begin_turn(pending_turn_face, "walk_turn")
		else:
			_begin_turn(pending_turn_face, pending_turn_clip)

	# Active 180-degree front-pass pivot turn (`turn_to_walk`, `walk_turn`, or idle-only `turn`) with exact sub-pixel residual!
	if turning:
		if not stepped_already:
			step_active_transition(dt, Vector2(-1.0 if facing_right else 1.0, 0.0))
			_transition_stepped_frame = false
		if turning:
			var turn_arr: Array = _get_clip(active_turn_clip)
			if not turn_arr.is_empty():
				sprite.position = transition_subpixel_offset
				sprite.offset = Vector2(0.0, feet_offset_y)
				sprite.scale = Vector2(display_scale if facing_right else -display_scale, display_scale)
				sprite.texture = turn_arr[clampi(int(turn_clock), 0, turn_arr.size() - 1)]
				return

	# Smooth idle -> walk step-out transition (`walk_start`) with exact sub-pixel residual!
	if starting_walk and current_state == "walk":
		if not stepped_already:
			step_active_transition(dt, Vector2(1.0 if facing_right else -1.0, 0.0))
			_transition_stepped_frame = false
		if starting_walk:
			var ws_arr: Array = _get_clip("walk_start")
			if not ws_arr.is_empty():
				sprite.position = transition_subpixel_offset
				sprite.offset = Vector2(0.0, feet_offset_y)
				sprite.scale = Vector2(display_scale if facing_right else -display_scale, display_scale)
				sprite.texture = ws_arr[clampi(int(walk_start_clock), 0, ws_arr.size() - 1)]
				return

	# Smooth dual-phase walk -> idle deceleration step (`walk_stop_L` / `walk_stop_R`) with exact sub-pixel residual!
	if stopping_walk and current_state == "idle":
		if not stepped_already:
			step_active_transition(dt, Vector2(1.0 if facing_right else -1.0, 0.0))
			_transition_stepped_frame = false
		if stopping_walk:
			var wp_arr: Array = _get_clip(walk_stop_clip)
			if not wp_arr.is_empty():
				sprite.position = transition_subpixel_offset
				sprite.offset = Vector2(0.0, feet_offset_y)
				sprite.scale = Vector2(display_scale if facing_right else -display_scale, display_scale)
				sprite.texture = wp_arr[clampi(int(walk_stop_clock), 0, wp_arr.size() - 1)]
				return

	sprite.offset = Vector2(0.0, feet_offset_y)
	sprite.scale = Vector2(display_scale if facing_right else -display_scale, display_scale)
	var is_locomoting := (current_state == "walk" or current_state == "walk_shout" or current_state == "run" or current_state == "tiptoe") and active_action_clip == ""
	sprite.position = walk_subpixel_offset if is_locomoting else Vector2.ZERO

	# One-shot High-DPI item interaction / crouch / grab / use action clip!
	if active_action_clip != "":
		var aarr: Array = _get_clip(active_action_clip)
		if not aarr.is_empty():
			action_clock += dt * action_fps
			var aidx := int(action_clock)
			if aidx >= aarr.size():
				active_action_clip = ""
				action_clock = 0.0
				action_reverse = false
			else:
				var show_idx := (aarr.size() - 1 - aidx) if action_reverse else aidx
				sprite.texture = aarr[show_idx]
				return
		else:
			active_action_clip = ""
			action_reverse = false

	if current_state == "run":
		var rarr: Array = _get_clip("run")
		if rarr.is_empty():
			rarr = _get_clip("walk")
		if not rarr.is_empty():
			sprite.texture = rarr[run_frame_idx % rarr.size()]
		return

	if current_state == "walk_shout":
		var ws_only: Array = _get_clip("walk_shout")
		if ws_only.is_empty():
			ws_only = _get_clip("walk")
			if not ws_only.is_empty():
				sprite.texture = ws_only[walk_frame_idx % ws_only.size()]
			return
		sprite.texture = ws_only[walk_shout_frame_idx % ws_only.size()]
		return

	if current_state == "walk":
		if viseme != "X":
			silence_hold = 0.0
		else:
			silence_hold += dt
		if _has_clip("walk_shout") and silence_hold < 0.55:
			var ws_arr: Array = _get_clip("walk_shout")
			if not ws_arr.is_empty():
				sprite.texture = ws_arr[walk_shout_frame_idx % ws_arr.size()]
				return
		var warr: Array = _get_clip("walk")
		if not warr.is_empty():
			sprite.texture = warr[walk_frame_idx % warr.size()]
		return

	if current_state == "tiptoe":
		var ttarr: Array = _get_clip("tiptoe")
		if ttarr.is_empty():
			ttarr = _get_clip("walk")
		if not ttarr.is_empty():
			sprite.texture = ttarr[tiptoe_frame_idx % ttarr.size()]
		return

	if current_state == "walk_back_scared":
		var wbs: Array = _get_clip("walk_back_scared")
		if wbs.is_empty():
			wbs = _get_clip("walk")
		if not wbs.is_empty():
			sprite.texture = wbs[walk_back_scared_frame_idx % wbs.size()]
		return

	if current_state == "spit":
		var sarr: Array = _get_clip("spit")
		if not sarr.is_empty():
			clock += dt * 20.0
			sprite.texture = sarr[mini(int(clock), sarr.size() - 1)]
			return

	if current_state == "disgusted" or (emotion == "disgusted" and current_state != "talk"):
		var darr: Array = _get_clip("disgusted")
		if not darr.is_empty():
			# Smooth non-talking reaction framerate (15 fps, matching expressive idle — never throttled by silent viseme!)
			clock = fposmod(clock + dt * 15.0, float(darr.size()))
			sprite.texture = darr[int(clock) % darr.size()]
			return

	if (emotion == "scared" or emotion == "nervous") and current_state == "idle" and _has_clip("idle_scared"):
		var sc_arr: Array = _get_clip("idle_scared")
		if not sc_arr.is_empty():
			clock = fposmod(clock + dt * 14.0, float(sc_arr.size()))
			sprite.texture = sc_arr[int(clock) % sc_arr.size()]
			return

	if current_state == "talk" or current_state == "shout":
		line_elapsed += dt
		var fallback_talk := "talk_shout" if _has_clip("talk_shout") else "talk_open"
		var forced_talk_clip := ""
		if (emotion == "scared" or emotion == "nervous") and _has_clip("talk_scared"):
			forced_talk_clip = "talk_scared"
		elif emotion == "confused" and _has_clip("talk_confused"):
			forced_talk_clip = "talk_confused"
		var t_clip := forced_talk_clip if forced_talk_clip != "" else active_talk_clip
		var tarr: Array = _get_clip(t_clip)
		if tarr.is_empty():
			t_clip = fallback_talk
			tarr = _get_clip(t_clip)
		if tarr.is_empty():
			return
		var prev_clock := clock
		clock = _advance_lipsync_clock(clock, dt, t_clip, tarr.size(), viseme)
		# STRICT Master Frame 0 transition ONLY (NEVER snap mid-gesture, NEVER leak a non-emotion frame on loop wrap!):
		if forced_talk_clip == "" and clock < prev_clock - float(tarr.size()) * 0.5:
			var next_clip := ""
			if active_timeline.size() > 1 and active_timeline_idx + 1 < active_timeline.size():
				# Advance to the latest clause beat that is due (or the next beat in sequence) cleanly at Frame 0!
				var target_idx := active_timeline_idx + 1
				while target_idx + 1 < active_timeline.size() and line_elapsed >= float(active_timeline[target_idx + 1].get("t", 999.0)):
					target_idx += 1
				active_timeline_idx = target_idx
				var cand := str(active_timeline[active_timeline_idx].get("clip", ""))
				if _has_clip(cand) and cand != active_talk_clip:
					next_clip = cand
			elif queued_talk_clips.size() > 1:
				queued_talk_clips.pop_front()
				var cand2 := str(queued_talk_clips[0])
				if _has_clip(cand2) and cand2 != active_talk_clip:
					next_clip = cand2
			if next_clip == "":
				next_clip = _pick_next_non_repeating(default_talk_clips, last_talk_clip)
			active_talk_clip = next_clip
			last_talk_clip = next_clip
			t_clip = active_talk_clip
			tarr = _get_clip(t_clip)
		if not tarr.is_empty():
			sprite.texture = tarr[int(clock) % tarr.size()]
		return

	var calm_key := _active_calm_idle()
	if idle_seq.has_expressive_idles():
		var step_res := idle_seq.step(
			dt,
			allow_idle_variety,
			calm_key,
			Callable(self, "_clip_len"),
			Callable(self, "_clip_fps"),
			Callable(self, "preload_clips_async")
		)
		active_idle_clip = str(step_res["clip"])
		active_idle_anim = active_idle_clip
		var sarr: Array = _get_clip(active_idle_clip)
		if sarr.is_empty():
			sarr = _get_clip(calm_key)
		if not sarr.is_empty():
			var fi := clampi(int(step_res["frame"]), 0, sarr.size() - 1)
			clock = float(fi)
			sprite.texture = sarr[fi]
		return

	var expr_pool := _active_expressive_idles()
	var iarr: Array = _get_clip(active_idle_clip)
	if iarr.is_empty():
		iarr = _get_clip(calm_key)
	if iarr.is_empty():
		return
	var default_ifps := 12.0 if active_idle_clip == calm_key else 15.0
	var ifps := default_ifps
	if clip_defs_cfg.has(active_idle_clip) and typeof(clip_defs_cfg[active_idle_clip]) == TYPE_DICTIONARY:
		ifps = float((clip_defs_cfg[active_idle_clip] as Dictionary).get("fps", default_ifps))
	clock += dt * ifps
	if clock >= float(iarr.size()):
		clock = fmod(clock, float(iarr.size()))
		if allow_idle_variety and not expr_pool.is_empty():
			if active_idle_clip == calm_key:
				calm_loops_remaining -= 1
				if calm_loops_remaining <= 0:
					active_idle_clip = _pick_next_non_repeating(expr_pool, last_expressive_idle)
					last_expressive_idle = active_idle_clip
			else:
				active_idle_clip = calm_key
				calm_loops_remaining = randi_range(calm_loops_min, calm_loops_max)
		else:
			active_idle_clip = calm_key
		active_idle_anim = active_idle_clip
		iarr = _get_clip(active_idle_clip)

	if not iarr.is_empty():
		sprite.texture = iarr[int(clock) % iarr.size()]


func get_speech_anchor_screen() -> Dictionary:
	var p_item := get_parent() as CanvasItem
	var root_vis := p_item.is_visible_in_tree() if p_item != null else is_visible_in_tree()
	if sprite == null or not root_vis:
		return {}
	# Use active clip's per-frame head tracking (e.g. talk_point_low lean) so the speech balloon tail
	# stays physically attached while SpeechBalloon locks the text box rock-steady for readability!
	var active_clip := calm_idle_clip
	var cur_frame := 0
	if qa_locked_clip != "" and qa_locked_frame >= 0:
		active_clip = qa_locked_clip
		cur_frame = qa_locked_frame
	elif active_action_clip != "":
		active_clip = active_action_clip
		cur_frame = int(action_clock * action_fps)
	elif current_state == "talk":
		active_clip = active_talk_clip
		cur_frame = int(clock)
	elif current_state == "walk_shout":
		active_clip = "walk_shout"
		cur_frame = walk_shout_frame_idx
	elif current_state == "walk":
		active_clip = "walk"
		cur_frame = walk_frame_idx
	elif current_state == "run":
		active_clip = "run"
		cur_frame = run_frame_idx
	elif current_state == "tiptoe":
		active_clip = "tiptoe"
		cur_frame = tiptoe_frame_idx
	elif current_state == "walk_back_scared":
		active_clip = "walk_back_scared"
		cur_frame = walk_back_scared_frame_idx
	else:
		active_clip = active_idle_clip
		cur_frame = int(clock)

	var info: Dictionary = clip_speech_anchors.get(active_clip, {})
	if info.is_empty():
		info = clip_speech_anchors.get(calm_idle_clip, {})
		cur_frame = -1
	if info.is_empty() and not clip_speech_anchors.is_empty():
		info = clip_speech_anchors.values()[0]
		cur_frame = -1
	if info.is_empty():
		return {}
	return StoryboardBase.compute_sprite_speech_anchor_screen(sprite, info, -1, cur_frame, true)


func get_clip_hand_meta(cname: String) -> Dictionary:
	_ensure_clip_loaded(cname)
	return clip_hand_tracks.get(cname, {})


func get_hand_world_pos(cname: String, frame_idx: int) -> Vector2:
	_ensure_clip_loaded(cname)
	var hmeta: Dictionary = clip_hand_tracks.get(cname, {})
	if sprite != null and not hmeta.is_empty():
		var orig_sz: Vector2 = hmeta.get("orig_size", Vector2(840.0, 990.0))
		var pts: Variant = hmeta.get("points", null)
		var pt_xy: Variant = null
		if typeof(pts) == TYPE_ARRAY:
			var arr := pts as Array
			if not arr.is_empty():
				var fi := clampi(frame_idx, 0, arr.size() - 1)
				pt_xy = arr[fi]
				if pt_xy == null:
					for d in range(1, arr.size()):
						if fi - d >= 0 and arr[fi - d] != null:
							pt_xy = arr[fi - d]
							break
						if fi + d < arr.size() and arr[fi + d] != null:
							pt_xy = arr[fi + d]
							break
		elif typeof(pts) == TYPE_DICTIONARY:
			var dct := pts as Dictionary
			if dct.has(str(frame_idx)):
				pt_xy = dct[str(frame_idx)]
			elif dct.has(frame_idx):
				pt_xy = dct[frame_idx]
			else:
				var best_d := 999999
				for k in dct.keys():
					var ki := int(str(k))
					if abs(ki - frame_idx) < best_d and dct[k] != null:
						best_d = abs(ki - frame_idx)
						pt_xy = dct[k]
		if typeof(pt_xy) == TYPE_ARRAY and (pt_xy as Array).size() >= 2:
			var pa := pt_xy as Array
			var px := (orig_sz.x - float(pa[0])) if sprite.flip_h else float(pa[0])
			var local_pt := Vector2(px - orig_sz.x * 0.5, float(pa[1]) - orig_sz.y * 0.5) + sprite.offset
			return sprite.to_global(local_pt)
		elif typeof(pt_xy) == TYPE_DICTIONARY and (pt_xy as Dictionary).has("x"):
			var pd := pt_xy as Dictionary
			var px2 := (orig_sz.x - float(pd["x"])) if sprite.flip_h else float(pd["x"])
			var local_pt2 := Vector2(px2 - orig_sz.x * 0.5, float(pd["y"]) - orig_sz.y * 0.5) + sprite.offset
			return sprite.to_global(local_pt2)
	var sign_x := 1.0 if facing_right else -1.0
	return global_position + Vector2(68.0 * sign_x * scale.x, -195.0 * scale.y)


func get_current_hand_world_pos() -> Vector2:
	if qa_locked_clip != "" and qa_locked_frame >= 0:
		return get_hand_world_pos(qa_locked_clip, qa_locked_frame)
	if active_action_clip != "":
		var aarr: Array = _get_clip(active_action_clip)
		var aidx := int(action_clock)
		var show_idx := (aarr.size() - 1 - aidx) if (action_reverse and not aarr.is_empty()) else aidx
		return get_hand_world_pos(active_action_clip, maxi(0, show_idx))
	return get_hand_world_pos(calm_idle_clip, int(clock))
