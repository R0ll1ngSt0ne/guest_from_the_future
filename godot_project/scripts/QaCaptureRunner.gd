extends Node
class_name QaCaptureRunner

# Automated Native 1920x1080 Live Vulkan --qa-capture Harness AND --demo-record Showcase Recorder!
# - `--qa-capture`: silent multi-angle verification PNGs for Stage D QA.
# - `--demo-record`: real 60fps + live spatial audio gameplay showcase driven by a smooth rendered
#   adventure cursor clicking left & right across the sunlit CosmoZoo terrace (for `--write-movie`).

var _main: Node = null
var _out_dir := ""
var _demo_mode := false


class DemoCursorOverlay extends Node2D:
	var cursor_pos := Vector2(960.0, 560.0)
	var click_scale := 1.0
	var visible_cursor := true

	func _draw() -> void:
		if not visible_cursor:
			return
		var pts := PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(0.0, 29.0),
			Vector2(7.5, 22.5),
			Vector2(13.0, 33.5),
			Vector2(17.5, 31.2),
			Vector2(12.2, 20.5),
			Vector2(21.5, 20.0),
		])
		var shadow_pts := PackedVector2Array()
		var body_pts := PackedVector2Array()
		for p in pts:
			var sp := p * click_scale
			shadow_pts.append(cursor_pos + sp + Vector2(2.2, 2.8))
			body_pts.append(cursor_pos + sp)
		draw_colored_polygon(shadow_pts, Color(0.14, 0.12, 0.10, 0.34))
		draw_colored_polygon(body_pts, Color(0.98, 0.95, 0.88, 0.98))
		var closed := body_pts.duplicate()
		closed.append(body_pts[0])
		draw_polyline(closed, Color(0.22, 0.17, 0.14, 0.98), 2.2, true)


func start(main_node: Node, demo_mode: bool = false) -> void:
	_main = main_node
	_demo_mode = demo_mode
	_out_dir = "C:/Users/micha/.gemini/antigravity/brain/33546842-1e8a-484d-9043-ca297f6560bf/godot_poc_live_qa"
	DirAccess.make_dir_recursive_absolute(_out_dir + "/seq_frames")
	if _demo_mode:
		call_deferred("_run_demo_record")
	else:
		call_deferred("_run_sequence")


func _capture_png(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := _main.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(path)


func _wait_seconds(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await _main.get_tree().process_frame
		t += minf(float(_main.get_process_delta_time()), 0.05)


func _glide_cursor_and_click(cur: DemoCursorOverlay, target: Vector2, glide_sec: float) -> void:
	var start_p := cur.cursor_pos
	var t := 0.0
	while t < glide_sec:
		await _main.get_tree().process_frame
		t += minf(float(_main.get_process_delta_time()), 0.05)
		var u := clampf(t / maxf(0.05, glide_sec), 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		cur.cursor_pos = start_p.lerp(target, e)
		cur.queue_redraw()
	cur.cursor_pos = target
	cur.click_scale = 0.84
	cur.queue_redraw()
	_main.command_click_walk(target)
	await _wait_seconds(0.11)
	cur.click_scale = 1.0
	cur.queue_redraw()


func _run_demo_record() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	if _main.top_drawer:
		_main.top_drawer.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 50
	var cur := DemoCursorOverlay.new()
	layer.add_child(cur)
	_main.add_child(layer)

	# 1. Opening beat: Alisa naturally glances at her wrist-comm, then pulls out her glass tablet!
	if _main.player_rig:
		_main.player_rig.force_start_idle("idle_watch")
	await _wait_seconds(2.35)
	if _main.player_rig:
		_main.player_rig.force_start_idle("idle_tablet")
	await _wait_seconds(3.6)

	# 2. Click sunlit right flagstones in front of Prof. Rrrr MID-TABLET -> Alisa rolls slim baton shut, slips into pocket, then walks RIGHT!
	await _glide_cursor_and_click(cur, Vector2(1305.0, 978.0), 0.75)
	var captured_hero := false
	var t_walk := 0.0
	while _main.player_walking and t_walk < 11.0:
		await _main.get_tree().process_frame
		t_walk += minf(float(_main.get_process_delta_time()), 0.05)
		if not captured_hero and _main.player_pos.x >= 960.0:
			captured_hero = true
			await _capture_png(_out_dir + "/demo_live_hero_frame.png")

	# 3. Calm pause beside Prof. Rrrr (watching him distracted on his tablet!)
	await _wait_seconds(2.1)

	# 4. Click sunlit left terrace near conservatory arch -> Alisa performs single-motion `turn_to_walk` (ZERO double-hips!) & walks LEFT!
	await _glide_cursor_and_click(cur, Vector2(515.0, 956.0), 0.85)
	var t_ret := 0.0
	var did_mid_rev := false
	while _main.player_walking and t_ret < 9.5:
		await _main.get_tree().process_frame
		t_ret += minf(float(_main.get_process_delta_time()), 0.05)
		if not did_mid_rev and _main.player_pos.x <= 790.0:
			did_mid_rev = true
			# 4b. Mid-walk click back right -> seamless loose-arms `walk_turn` 180-deg reversal (hands NEVER touch hips!)
			await _glide_cursor_and_click(cur, Vector2(1010.0, 962.0), 0.55)

	# 5. Gentle resting settle beat before clean ending
	await _wait_seconds(1.8)
	print("DEMO_RECORD_DONE end_x=%.1f" % _main.player_pos.x)
	_main.get_tree().quit(0)


func _run_sequence() -> void:
	# Force exact native 1920x1080 borderless framebuffer (immune to fullscreen focus-loss shrink!)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	if _main.top_drawer:
		_main.top_drawer.visible = false
	for _i in range(24):
		await _main.get_tree().process_frame

	# 1. Capture crisp standing calm idle still at spawn (x=420, y=946) + Prof. Rrrr by right railing
	await _capture_png(_out_dir + "/live_01_idle_spawn.png")

	# 1b. Capture Alisa actively using her inward-facing slim scroll tablet (mid-screen inner tap F02) & wrist-comm!
	if _main.player_rig:
		_main.player_rig.force_clip_for_qa("idle_tablet_loop", 2)
		await _wait_seconds(0.08)
		await _capture_png(_out_dir + "/live_06_alisa_tablet_idle.png")
		_main.player_rig.force_clip_for_qa("idle_watch", 20)
		await _wait_seconds(0.08)
		await _capture_png(_out_dir + "/live_07_alisa_watch_idle.png")
		_main.player_rig.qa_locked_clip = ""
		_main.player_rig.qa_locked_frame = -1
		await _wait_seconds(0.06)

	# 2. Simulate real mouse click on sunlit open terrace (x=1260, y=978 — generous clearance beside Prof. Rrrr at 1505!)
	_main.command_click_walk(Vector2(1260.0, 978.0))
	var seq_idx := 0
	var captured_mid := false
	var sim_t := 0.0
	var sample_acc := 0.0
	var capture_dt := 1.0 / 16.0
	while sim_t < 6.0:
		await _main.get_tree().process_frame
		var dt := minf(float(_main.get_process_delta_time()), 0.05)
		sim_t += dt
		sample_acc += dt
		if sample_acc >= capture_dt:
			sample_acc = 0.0
			await _capture_png("%s/seq_frames/f_%04d.png" % [_out_dir, seq_idx])
			seq_idx += 1
		if not captured_mid and _main.player_pos.x >= 820.0:
			captured_mid = true
			await _capture_png(_out_dir + "/live_02_walk_open_stone.png")
		if not _main.player_walking:
			break

	# Pause briefly at right-center terrace so we capture the full single-motion idle -> turn_to_walk -> left walk!
	await _wait_seconds(0.35)
	var turn_start_idx := seq_idx
	# 3. Simulate real click back LEFT along clean foreground aisle (x=680, y=996)
	_main.command_click_walk(Vector2(680.0, 996.0))
	var ret_t := 0.0
	var captured_flowers := false
	var captured_left_open := false
	while ret_t < 6.0 and _main.player_walking:
		await _main.get_tree().process_frame
		var dt := minf(float(_main.get_process_delta_time()), 0.05)
		ret_t += dt
		sample_acc += dt
		if sample_acc >= capture_dt:
			sample_acc = 0.0
			await _capture_png("%s/seq_frames/f_%04d.png" % [_out_dir, seq_idx])
			seq_idx += 1
		if not captured_flowers and _main.player_pos.x <= 1060.0:
			captured_flowers = true
			await _capture_png(_out_dir + "/live_04_walk_left_return.png")
		if not captured_left_open and _main.player_pos.x <= 800.0:
			captured_left_open = true
			await _capture_png(_out_dir + "/live_05_walk_left_open.png")

	var sz := _main.get_viewport().get_texture().get_image().get_size()
	print("QA_CAPTURE_DONE frames=%d turn_start=%d viewport=%dx%d end_x=%.1f" % [seq_idx, turn_start_idx, sz.x, sz.y, _main.player_pos.x])
	_main.get_tree().quit(0)
