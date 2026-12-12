extends RefCounted
class_name CutsceneSequencer

# Single-Responsibility Reusable World-Space Omni Cutscene & 4-Phase Item-on-Target Sequencer!
# Standardizes EVERY custom world-space Omni atlas cutscene & `GameData.ITEM_TARGET_ANIMATIONS` sequence:
#   Phase 1 (0.00px Entry Lock): Walk/tiptoe player to `actor_start`, face `entry_facing`, lock `entry_clip`/`entry_frame`
#   Phase 2 (Playback): World-space 1280x720 Omni atlas (`play_world_omni_sequence`) OR `.ogv` video (`video_path`) + frame triggers
#   Phase 3 (0.00px Exit Lock): Snap live `player_rig` onto `F00` at `actor_end`/`exit_facing`/`exit_emotion` in `on_before_reveal`
#   Phase 4 (Interactive Return): Run post-cutscene hooks, evict cutscene atlas from VRAM, and restore camera focus.

var main: Node


func _init(p_main: Node) -> void:
	main = p_main


static func vec2_from_meta(raw: Variant, fallback: Vector2) -> Vector2:
	if raw is Vector2:
		return raw
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 2:
		var a := raw as Array
		return Vector2(float(a[0]), float(a[1]))
	return fallback


static func read_atlas_alignment(clip_dir: String) -> Dictionary:
	var jpath := clip_dir + "atlas.json"
	if FileAccess.file_exists(jpath):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jpath))
		if typeof(parsed) == TYPE_DICTIONARY:
			return parsed
	return {}


func snap_player_to_idle_frame0(pos: Vector2, face: String, forced_emo := "") -> void:
	main.player_pos = pos
	main.player_facing = face
	main.player_walking = false
	main.player_jogging = false
	main.player_tiptoeing = false
	main.player_forced_emotion = forced_emo
	main._apply_player_depth()
	if main.player_rig:
		main.player_rig.force_clip_for_qa("", -1)
		main.player_rig.set_facing(face)
		var emo := forced_emo if forced_emo != "" else "neutral"
		main.player_rig.set_rig_state("idle", emo, "X", 1.0)
		main.player_rig.clock = 0.0
		main.player_rig.update_facial_and_blink(0.0, false)


func play_item_target_animation(key_or_cfg: Variant, callbacks: Dictionary = {}) -> bool:
	var base_cfg: Dictionary = {}
	if typeof(key_or_cfg) == TYPE_STRING:
		base_cfg = GameData.ITEM_TARGET_ANIMATIONS.get(str(key_or_cfg), {}).duplicate()
	elif typeof(key_or_cfg) == TYPE_DICTIONARY:
		base_cfg = (key_or_cfg as Dictionary).duplicate()
	if base_cfg.is_empty():
		return false

	var clip_dir := str(base_cfg.get("clip_dir", ""))
	var video_path := str(base_cfg.get("video_path", ""))
	var meta := read_atlas_alignment(clip_dir) if clip_dir != "" else {}

	var walk_mode := str(meta.get("walk_mode", base_cfg.get("walk_mode", "walk")))
	var start_raw: Variant = meta.get("actor_start", meta.get("gb_start", base_cfg.get("actor_start", main.player_pos)))
	var end_raw: Variant = meta.get("actor_end", meta.get("gb_end", base_cfg.get("actor_end", start_raw)))
	var actor_start := vec2_from_meta(start_raw, main.player_pos)
	var actor_end := vec2_from_meta(end_raw, actor_start)
	var entry_facing := str(meta.get("entry_facing", base_cfg.get("entry_facing", "right")))
	var exit_facing := str(meta.get("exit_facing", base_cfg.get("exit_facing", entry_facing)))
	var entry_clip := str(meta.get("entry_clip", base_cfg.get("entry_clip", "idle_calm")))
	var entry_frame := int(meta.get("entry_frame", base_cfg.get("entry_frame", 0)))
	var exit_emotion := str(meta.get("exit_emotion", base_cfg.get("exit_emotion", "")))
	var n_frames := int(meta.get("frame_count", base_cfg.get("n_frames", 72)))
	var fps := float(meta.get("fps", base_cfg.get("fps", 18.0)))
	var trig_frame := int(meta.get("trigger_frame", base_cfg.get("trigger_frame", maxi(1, int(n_frames * 0.72)))))
	var z_idx := int(base_cfg.get("z_index", meta.get("z_index", 2)))
	var hide_nodes: Array = callbacks.get("hide_nodes", [])

	# Phase 1: Pixel-matched entry walk, facing alignment, optional pre-line, and 0.00px Frame-0 rig lock!
	await main._walk_player_to(actor_start, false, "", walk_mode == "tiptoe")
	main.player_pos = actor_start
	if entry_facing != "":
		main.player_facing = entry_facing
		if main.player_rig:
			main.player_rig.request_facing(entry_facing)
			while main.player_rig.is_turning():
				await main.get_tree().process_frame
	main._apply_player_depth()
	if base_cfg.has("cam_focus"):
		main._set_cam_focus(vec2_from_meta(base_cfg["cam_focus"], actor_start), float(base_cfg.get("cam_zoom", 1.18)))

	var cb_before: Variant = callbacks.get("on_before_play", Callable())
	if cb_before is Callable and (cb_before as Callable).is_valid():
		await (cb_before as Callable).call()

	main.player_pos = actor_start
	main._apply_player_depth()
	if main.player_rig:
		main.player_rig.set_facing(entry_facing)
		if entry_clip != "" and main.player_rig._has_clip(entry_clip):
			main.player_rig.force_clip_for_qa(entry_clip, entry_frame)

	var cb_trig: Callable = callbacks.get("on_trigger", Callable())
	var frame_cbs: Dictionary = callbacks.get("frame_callbacks", {}).duplicate()
	if cb_trig.is_valid():
		frame_cbs[trig_frame] = cb_trig

	var on_tick := func(fidx: int, nf: int):
		var u := smoothstep(0.0, float(maxi(1, nf - 1)), float(fidx))
		main.player_pos = actor_start.lerp(actor_end, u)
		main._apply_player_depth()
		var user_tick: Variant = callbacks.get("on_frame_tick", Callable())
		if user_tick is Callable and (user_tick as Callable).is_valid():
			(user_tick as Callable).call(fidx, nf)

	# Phase 3 closure: snap live rig onto post-cutscene F00 BEFORE freeing cutscene sprite/video!
	var on_exit_lock := func():
		var cb_pre_rev: Variant = callbacks.get("on_before_reveal", Callable())
		if cb_pre_rev is Callable and (cb_pre_rev as Callable).is_valid():
			(cb_pre_rev as Callable).call()
		snap_player_to_idle_frame0(actor_end, exit_facing, exit_emotion)

	# Phase 2: Play .ogv video clip OR world-space Omni atlas sequence (with safe rig fallback if asset pending)
	if video_path != "" and FileAccess.file_exists(video_path):
		await _play_world_ogv_cutscene(video_path, float(trig_frame) / maxf(1.0, fps), cb_trig, on_exit_lock, hide_nodes)
	elif clip_dir != "" and not meta.is_empty():
		await play_world_omni_sequence(
			clip_dir, n_frames, fps, frame_cbs, true, hide_nodes,
			Vector2(-9999.0, -9999.0), -1.0, false, z_idx, -1.0, on_tick, on_exit_lock
		)
	else:
		if main.player_rig:
			main.player_rig.force_clip_for_qa("", -1)
		await main._play_player_action("interact_grab", 0.72, cb_trig, 24.0, false)
		on_exit_lock.call()

	# Phase 4: Follow-up reaction & smooth return to interactive control
	var cb_after: Variant = callbacks.get("on_after_play", Callable())
	if cb_after is Callable and (cb_after as Callable).is_valid():
		await (cb_after as Callable).call()
	if bool(callbacks.get("clear_cam_on_exit", true)):
		main._clear_cam_focus()
	return true


func _play_world_ogv_cutscene(
	video_path: String,
	trig_sec: float,
	cb_trig: Callable,
	on_exit_lock: Callable,
	hide_nodes: Array = []
) -> void:
	var vs := VideoStreamTheora.new()
	vs.file = video_path
	var vp_node := VideoStreamPlayer.new()
	vp_node.position = Vector2.ZERO
	vp_node.size = Vector2(1920, 1080)
	vp_node.expand = true
	vp_node.stream = vs
	vp_node.z_index = 8
	main.actor_layer.add_child(vp_node)

	if main.player_rig:
		main.player_rig.visible = false
	for n in hide_nodes:
		if n is CanvasItem and is_instance_valid(n):
			(n as CanvasItem).visible = false

	vp_node.play()
	var t_el := 0.0
	var fired := false
	while vp_node.is_playing():
		if not fired and cb_trig.is_valid() and t_el >= trig_sec:
			fired = true
			cb_trig.call()
		await main.get_tree().process_frame
		t_el += minf(0.05, main.get_process_delta_time())
	if not fired and cb_trig.is_valid():
		cb_trig.call()

	on_exit_lock.call()
	if main.player_rig:
		main.player_rig.visible = true
	for n in hide_nodes:
		if n is CanvasItem and is_instance_valid(n):
			(n as CanvasItem).visible = true
	vp_node.queue_free()


func play_world_omni_sequence(
	clip_dir: String,
	n_frames: int,
	fps: float,
	frame_callbacks: Dictionary = {},
	hide_player := false,
	hide_extra_nodes: Array = [],
	override_pos := Vector2(-9999.0, -9999.0),
	override_scale := -1.0,
	centered := false,
	z_idx := 6,
	loop_duration_sec := -1.0,
	on_frame_tick: Callable = Callable(),
	on_before_reveal: Callable = Callable(),
	start_frame := 0
) -> void:
	var frames: Array = StoryboardBase.load_atlas_or_frames(clip_dir, "f_", n_frames, 3)
	if frames.is_empty():
		await main.get_tree().create_timer(0.6).timeout
		return

	var meta := read_atlas_alignment(clip_dir)
	var pos := override_pos
	if pos.x < -9000.0:
		var wp: Array = meta.get("world_pos", [0.0, 0.0])
		pos = Vector2(float(wp[0]), float(wp[1]))
	var sc := override_scale if override_scale > 0.0 else float(meta.get("world_scale", 1.0))

	var f0 := clampi(start_frame, 0, frames.size() - 1)
	var sp := Sprite2D.new()
	sp.centered = centered
	sp.position = pos
	sp.scale = Vector2(sc, sc)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	StoryboardBase.apply_crisp_material(sp, -0.45, 0.24, 0.06, 0.45)
	sp.z_index = z_idx
	sp.texture = frames[f0]
	main.actor_layer.add_child(sp)

	if hide_player and main.player_rig:
		main.player_rig.visible = false
	for n in hide_extra_nodes:
		if n is CanvasItem and is_instance_valid(n):
			(n as CanvasItem).visible = false

	var fired: Dictionary = {}
	var t_elapsed := 0.0
	while true:
		var fidx := f0 + int(t_elapsed * fps)
		if loop_duration_sec > 0.0:
			if t_elapsed >= loop_duration_sec:
				break
			sp.texture = frames[fidx % frames.size()]
		else:
			if fidx >= frames.size():
				break
			sp.texture = frames[fidx]
		if on_frame_tick.is_valid():
			on_frame_tick.call(mini(fidx, frames.size() - 1), frames.size())
		for kf in frame_callbacks.keys():
			var trigger_f := int(kf)
			if not fired.get(trigger_f, false) and fidx >= trigger_f:
				fired[trigger_f] = true
				var cb: Callable = frame_callbacks[kf]
				if cb.is_valid():
					cb.call()
		await main.get_tree().process_frame
		t_elapsed += minf(0.05, main.get_process_delta_time())

	if on_before_reveal.is_valid():
		on_before_reveal.call()
	if hide_player and main.player_rig:
		main.player_rig.visible = true
	for n in hide_extra_nodes:
		if n is CanvasItem and is_instance_valid(n):
			(n as CanvasItem).visible = true
	sp.queue_free()
	StoryboardBase.evict_atlas(clip_dir)
