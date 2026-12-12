extends Node2D

# Thin Top-Level Coordinator for Guest from the Future (Godot 4.7.2 AAA 2D Adventure Engine).
# Follows SRP & 450-line cap: delegates grounding/shadows to WalkboxHelper, cutscenes to CutsceneSequencer,
# audio/Rhubarb to AudioDirector, display to DisplaySettingsManager, saves to SaveLoadManager,
# UI modals to SettingsModal/SaveLoadModal, speech to SpeechBalloon/DialogueChoices, and WASD to KeyboardNavController.

const SETTINGS_CFG_PATH := "user://settings.cfg"

# World & 2.5D Render Layers (strict back-to-front ordering)
var world_root: Node2D
var cam: Camera2D
var bg_layer: Node2D
var static_bg: Sprite2D
var video_bg: VideoStreamPlayer
var cloud_bg: ColorRect
var behind_npc_layer: Node2D
var prop_layer: Node2D
var actor_layer: Node2D
var fg_occluder_layer: Node2D
var fx_overlay_layer: Node2D
var exit_overlay: ExitOverlay

# Player State (Alisa Seleznyova)
var player_root: Node2D
var player_shadow: ProjectedShadow2D
var player_rig: AlisaOmniActor
var living_scene: TerraceLivingScene = null
var qa_runner: QaCaptureRunner = null
var player_pos := Vector2(540.0, 885.0)
var player_facing := "right"
var player_scale := 1.0
var player_walking := false
var player_jogging := false
var player_tiptoeing := false
var player_forced_emotion := ""
var active_emotion := "neutral"
var walk_target := Vector2.ZERO
var walking_to_action := false
var _walk_cancel_token := 0

# Game State
var scene_configs: Dictionary = {}
var current_scene_id := ""
var flags: Dictionary = {}
var inventory: Array[String] = []
var visited_scenes: Dictionary = {}
var selected_item := ""
var hovered_hotspot: Dictionary = {}
var busy := false
var hint_tier := 0
var dynamic_cam_enabled := true
var hotspots_shown := false
var dialogue_ui_style := "thought_cloud"
var qa_capture_mode := false

# Camera Focus
var _cam_target_pos := Vector2(960.0, 540.0)
var _cam_target_zoom := 1.0
var _cam_focus_active := false
var _cam_shake_amp := 0.0
var _cam_shake_t := 0.0

# Core Subsystems
var audio: AudioDirector
var cutscenes: CutsceneSequencer
var display_mgr: DisplaySettingsManager
var save_mgr: SaveLoadManager
var kb_nav: KeyboardNavController

# UI Nodes (CanvasLayer 10)
var ui_layer: CanvasLayer
var top_drawer: TopMenuDrawer
var loc_panel: AdventureUI.OrnatePanel
var loc_lbl: Label
var actions_panel: AdventureUI.OrnatePanel
var cursor_pill: AdventureUI.OrnatePanel
var cursor_lbl: Label
var toast_panel: AdventureUI.OrnatePanel
var toast_lbl: Label
var _toast_tween: Tween
var dialogue_panel: SpeechBalloon
var choices_panel: DialogueChoices
var settings_modal: SettingsModal
var save_load_modal: SaveLoadModal
var inv_panel: Control = null
var held_cursor: TextureRect = null
var title_overlay: Control = null
var journal_overlay: Control = null
var settings_overlay: Control = null
var victory_overlay: Control = null
var radial_wheel: Control = null

var _tex_cache: Dictionary = {}
var _scene_fg_nodes: Array[Sprite2D] = []


func _ready() -> void:
	qa_capture_mode = ("--qa-capture" in OS.get_cmdline_user_args())
	var demo_record_mode := ("--demo-record" in OS.get_cmdline_user_args())
	scene_configs = GameData.build_scene_configs()
	flags = GameData.create_initial_flags()

	audio = AudioDirector.new()
	add_child(audio)
	if qa_capture_mode:
		audio.set_muted(true, false)

	cutscenes = CutsceneSequencer.new(self)
	display_mgr = DisplaySettingsManager.new(Callable(self, "_on_display_changed"))
	save_mgr = SaveLoadManager.new()
	kb_nav = KeyboardNavController.new(self)

	_load_gameplay_settings()
	display_mgr.load_and_apply()

	_build_world_tree()
	_build_ui_tree()
	await load_scene(GameData.START_SCENE_ID, "", false)
	if qa_capture_mode or demo_record_mode:
		qa_runner = QaCaptureRunner.new()
		add_child(qa_runner)
		qa_runner.start(self, demo_record_mode)


func _build_world_tree() -> void:
	world_root = Node2D.new()
	add_child(world_root)

	cam = Camera2D.new()
	cam.position = Vector2(960.0, 540.0)
	cam.enabled = true
	world_root.add_child(cam)
	var listener := AudioListener2D.new()
	cam.add_child(listener)
	listener.make_current()

	bg_layer = Node2D.new()
	bg_layer.z_index = 0
	world_root.add_child(bg_layer)

	static_bg = Sprite2D.new()
	static_bg.centered = false
	bg_layer.add_child(static_bg)

	video_bg = VideoStreamPlayer.new()
	video_bg.position = Vector2.ZERO
	video_bg.size = Vector2(1920.0, 1080.0)
	video_bg.expand = true
	video_bg.loop = true
	video_bg.visible = false
	bg_layer.add_child(video_bg)

	cloud_bg = ColorRect.new()
	cloud_bg.position = Vector2.ZERO
	cloud_bg.size = Vector2(1920.0, 1080.0)
	cloud_bg.color = Color(1, 1, 1, 0)
	cloud_bg.visible = false
	cloud_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.add_child(cloud_bg)

	behind_npc_layer = Node2D.new()
	behind_npc_layer.z_index = 10
	world_root.add_child(behind_npc_layer)

	prop_layer = Node2D.new()
	prop_layer.z_index = 20
	world_root.add_child(prop_layer)

	actor_layer = Node2D.new()
	actor_layer.z_index = 40
	actor_layer.y_sort_enabled = true
	world_root.add_child(actor_layer)

	player_root = Node2D.new()
	actor_layer.add_child(player_root)

	player_rig = AlisaOmniActor.new()
	player_rig.footstep_hit.connect(func(wpos: Vector2): audio.play_footstep(wpos))
	player_root.add_child(player_rig)

	player_shadow = ProjectedShadow2D.new()
	player_shadow.setup(player_rig, -0.785, 0.36)
	player_root.add_child(player_shadow)

	fg_occluder_layer = Node2D.new()
	fg_occluder_layer.z_index = 60
	world_root.add_child(fg_occluder_layer)

	fx_overlay_layer = Node2D.new()
	fx_overlay_layer.z_index = 70
	world_root.add_child(fx_overlay_layer)

	exit_overlay = ExitOverlay.new()
	exit_overlay.availability_checker = Callable(self, "is_hotspot_available")
	exit_overlay.dynamic_rect_getter = Callable(self, "get_hotspot_live_rect")
	fx_overlay_layer.add_child(exit_overlay)


func _build_ui_tree() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	top_drawer = TopMenuDrawer.new()
	ui_layer.add_child(top_drawer)

	loc_panel = AdventureUI.OrnatePanel.new("plaque")
	loc_panel.position = Vector2(0.0, 4.0)
	loc_lbl = Label.new()
	loc_lbl.text = "CosmoZoo Arrival Terrace"
	loc_lbl.add_theme_font_size_override("font_size", 21)
	loc_lbl.add_theme_color_override("font_color", AdventureUI.CREAM_LIGHT)
	loc_panel.add_child(loc_lbl)
	top_drawer.drawer_root.add_child(loc_panel)

	actions_panel = AdventureUI.OrnatePanel.new("plaque")
	actions_panel.position = Vector2(1380.0, 4.0)
	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 10)
	var btn_save := Button.new()
	btn_save.text = "Save / Load"
	AdventureUI.style_ribbon_button(btn_save, null, 24, 17)
	btn_save.pressed.connect(func(): save_load_modal.open("save", true))
	var btn_set := Button.new()
	btn_set.text = "Settings"
	AdventureUI.style_ribbon_button(btn_set, null, 24, 17)
	btn_set.pressed.connect(func(): settings_modal.open())
	var btn_fs := Button.new()
	btn_fs.text = ""
	btn_fs.tooltip_text = "Toggle Fullscreen (F11)"
	AdventureUI.style_ribbon_button(btn_fs, DisplaySettingsManager.get_fullscreen_icon(display_mgr.is_fullscreen), 24, 17)
	btn_fs.pressed.connect(Callable(self, "_toggle_fullscreen"))
	act_hb.add_child(btn_save)
	act_hb.add_child(btn_set)
	act_hb.add_child(btn_fs)
	actions_panel.add_child(act_hb)
	top_drawer.drawer_root.add_child(actions_panel)

	cursor_pill = AdventureUI.OrnatePanel.new("pill")
	cursor_pill.visible = false
	cursor_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor_lbl = Label.new()
	cursor_lbl.add_theme_font_size_override("font_size", 18)
	cursor_lbl.add_theme_color_override("font_color", AdventureUI.CREAM_LIGHT)
	cursor_pill.add_child(cursor_lbl)
	ui_layer.add_child(cursor_pill)

	toast_panel = AdventureUI.OrnatePanel.new("toast")
	toast_panel.visible = false
	toast_panel.position = Vector2(640.0, 960.0)
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_lbl = Label.new()
	toast_lbl.add_theme_font_size_override("font_size", 19)
	toast_lbl.add_theme_color_override("font_color", AdventureUI.CREAM_LIGHT)
	toast_panel.add_child(toast_lbl)
	ui_layer.add_child(toast_panel)

	dialogue_panel = SpeechBalloon.new()
	ui_layer.add_child(dialogue_panel)

	choices_panel = DialogueChoices.new()
	ui_layer.add_child(choices_panel)

	settings_modal = SettingsModal.new(self, ui_layer)
	settings_overlay = settings_modal.overlay
	save_load_modal = SaveLoadModal.new(self, ui_layer)
	kb_nav.attach_ui(ui_layer)


func load_scene(scene_id: String, from_scene := "", autosave := true) -> void:
	if not scene_configs.has(scene_id):
		return
	current_scene_id = scene_id
	visited_scenes[scene_id] = true
	var cfg: Dictionary = scene_configs[scene_id]

	# Background static plate + optional strict-whitelist ambient video
	static_bg.texture = _load_tex(str(cfg.get("bg", "")))
	var vid_path := str(cfg.get("bg_video", ""))
	if vid_path != "" and FileAccess.file_exists(vid_path):
		var vs := VideoStreamTheora.new()
		vs.file = vid_path
		video_bg.stream = vs
		video_bg.visible = true
		video_bg.play()
	else:
		video_bg.stop()
		video_bg.visible = false

	# Mount foreground occluders (*_fg_*.png) cleanly on fg_occluder_layer
	for sp in _scene_fg_nodes:
		if is_instance_valid(sp):
			sp.queue_free()
	_scene_fg_nodes.clear()
	for occ_path in cfg.get("fg_occluders", []):
		var tex := _load_tex(str(occ_path))
		if tex != null:
			var sp := Sprite2D.new()
			sp.centered = false
			sp.texture = tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			fg_occluder_layer.add_child(sp)
			_scene_fg_nodes.append(sp)

	# Mount modular living-scene controller for scene_01_terrace (cleanly isolated from Main.gd!)
	if living_scene != null and is_instance_valid(living_scene):
		living_scene.cleanup()
		living_scene.queue_free()
		living_scene = null
	if scene_id == "scene_01_terrace":
		living_scene = TerraceLivingScene.new()
		bg_layer.add_child(living_scene)
		living_scene.setup(fg_occluder_layer, audio, actor_layer, cfg)

	var spawns: Dictionary = cfg.get("spawn", {})
	var spawn_pos: Vector2 = spawns.get(from_scene, spawns.get("default", Vector2(540.0, 885.0)))
	var facings: Dictionary = cfg.get("spawn_facing", {})
	var spawn_face := str(facings.get(from_scene, facings.get("default", "right")))
	_place_player(WalkboxHelper.clamp_to_poly(spawn_pos, cfg["walk_poly"]), spawn_face)
	if player_rig:
		player_rig.set_indoor_mode(bool(cfg.get("is_indoor", false)))

	var title := str(cfg.get("title", scene_id.capitalize()))
	if loc_lbl:
		loc_lbl.text = title
	if top_drawer:
		top_drawer.set_location_badge(title)
		top_drawer.peek(2.6)

	exit_overlay.set_scene_hotspots(cfg.get("hotspots", []))
	kb_nav.on_scene_loaded()
	var theme_name := str(cfg.get("music_theme", "terrace"))
	if not audio.music_started:
		audio.start_music(theme_name)
	else:
		audio.set_theme(theme_name)
	if autosave and not qa_capture_mode:
		_autosave_progress()


func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	StoryboardBase.poll_all_preloads()
	if player_rig:
		player_rig.poll_async_preloads()

	var modal_blocking := (settings_modal.is_visible() or save_load_modal.is_visible() or choices_panel.visible)
	if top_drawer:
		top_drawer.update_drawer(dt, modal_blocking or dialogue_panel.visible)

	kb_nav.update(dt)
	_step_click_walk(dt)
	_update_player_rig(dt)
	_update_camera(dt)

	if exit_overlay:
		var hov_id := str(hovered_hotspot.get("id", ""))
		exit_overlay.update_overlay(dt, hov_id, hotspots_shown or kb_nav.is_space_reveal_active(), flags, kb_nav.proximity_weights)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_F11:
				_toggle_fullscreen()
				return
			if kev.keycode == KEY_F5 and not qa_capture_mode:
				if save_mgr.save_slot(self, "slot_1"):
					_show_toast("Quick Saved — Log 1")
				return
			if kev.keycode == KEY_F9 and not qa_capture_mode:
				save_mgr.restore_slot(self, "slot_1")
				return
			if kev.keycode == KEY_M:
				audio.set_muted(not audio.muted)
				settings_modal.refresh_buttons()
				return
			if kev.keycode == KEY_ESCAPE:
				if save_load_modal.is_visible():
					save_load_modal.close()
				elif settings_modal.is_visible():
					settings_modal.close()
				else:
					settings_modal.open()
				return
		if kb_nav.handle_key_event(kev):
			return

	if event is InputEventMouseMotion:
		var mpos := (event as InputEventMouseMotion).position
		kb_nav.notify_mouse_motion(mpos)
		if not _is_pos_over_hud(mpos) and not busy:
			update_hover_at(mpos)

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if settings_modal.is_visible() or save_load_modal.is_visible() or choices_panel.visible:
				return
			if dialogue_panel.visible:
				audio.stop_voice()
				dialogue_panel.hide_speech()
				return
			if _is_pos_over_hud(mb.position) or busy:
				return
			var wpos := _screen_to_world(mb.position)
			var hs := _find_hotspot(wpos)
			if not hs.is_empty():
				_handle_hotspot_verb(hs, str(hs.get("default_verb", "look")), mb.double_click)
			else:
				command_click_walk(wpos, mb.double_click)


func command_click_walk(world_pos: Vector2, jog: bool = false) -> void:
	if not scene_configs.has(current_scene_id): return
	var poly: PackedVector2Array = scene_configs[current_scene_id]["walk_poly"]
	walk_target = WalkboxHelper.clamp_to_poly(world_pos, poly)
	player_walking = true
	player_jogging = jog
	if absf(walk_target.x - player_pos.x) > 4.0:
		player_facing = "right" if walk_target.x >= player_pos.x else "left"
	if living_scene != null and is_instance_valid(living_scene):
		living_scene.show_click_marker(walk_target)

func _step_click_walk(dt: float) -> void:
	if not scene_configs.has(current_scene_id): return
	var poly: PackedVector2Array = scene_configs[current_scene_id]["walk_poly"]
	var fdir := Vector2(1.0 if (player_rig.facing_right if player_rig else player_facing != "left") else -1.0, 0.0)
	if not player_walking:
		if player_rig and player_rig.is_stopping_walk():
			var d_stop := player_rig.step_active_transition(dt, fdir)
			if d_stop > 0.001:
				player_pos = WalkboxHelper.slide_in_poly(player_pos, fdir * d_stop * player_scale, poly)["pos"]
				_apply_player_depth()
		return
	var dv := walk_target - player_pos
	var dist := dv.length()
	var dual_stop := (player_rig != null and not player_jogging and player_rig.has_dual_walk_stops())
	var target_dir_x := 1.0 if player_facing != "left" else -1.0
	var passed_target := (dv.x * target_dir_x <= 0.0)
	var rem_dist := 0.0 if passed_target else dist
	if dual_stop and player_rig.try_begin_walk_stop(rem_dist, player_scale, dt):
		player_walking = false
		_apply_player_depth()
		return
	if dist <= 8.0 and not dual_stop:
		player_pos = walk_target
		player_walking = false
		player_jogging = false
		_apply_player_depth()
		return
	if player_rig:
		if player_rig.request_idle_interrupt(player_jogging): _apply_player_depth(); return
		player_rig.request_facing(player_facing, true)
		if player_rig.is_turning():
			if player_rig.is_turn_waiting_stride():
				var rw := WalkboxHelper.slide_in_poly(player_pos, fdir * player_rig.get_natural_walk_speed() * player_scale * dt, poly)
				player_pos = rw["pos"]
				if float(rw["dist"]) > 0.1: player_rig.advance_walk_distance(float(rw["dist"]), player_scale, fdir)
			else:
				var td := dv.normalized() if (not passed_target and dist > 4.0) else Vector2(target_dir_x, 0.0)
				var d_trn := player_rig.step_active_transition(dt, td)
				if d_trn > 0.001:
					player_pos = WalkboxHelper.slide_in_poly(player_pos, td * d_trn * player_scale, poly)["pos"]
			_apply_player_depth(); return
	var move_vec := dv.normalized() if (not passed_target and dist > 4.0) else Vector2(target_dir_x, 0.0)
	if player_rig and not player_jogging:
		if player_rig.current_state == "idle" and not player_rig.is_starting_walk():
			player_rig.set_rig_state("walk", active_emotion, "X", 1.0)
		if player_rig.is_starting_walk():
			var d_ws := player_rig.step_active_transition(dt, move_vec)
			if d_ws > 0.001: player_pos = WalkboxHelper.slide_in_poly(player_pos, move_vec * d_ws * player_scale, poly)["pos"]
			_apply_player_depth(); return
	var base_spd := player_rig.get_run_speed() if (player_rig and player_jogging) else (player_rig.get_natural_walk_speed() if player_rig else 220.0)
	var step := (base_spd * player_scale * dt) if dual_stop else minf(base_spd * player_scale * dt, dist)
	var prev_pos := player_pos
	var res := WalkboxHelper.slide_in_poly(player_pos, move_vec * step, poly)
	player_pos = res["pos"]
	var moved := float(res["dist"])
	if player_rig and moved > 0.1:
		var mdir := (player_pos - prev_pos).normalized()
		if player_jogging: player_rig.advance_run_distance(moved, player_scale, mdir)
		else: player_rig.advance_walk_distance(moved, player_scale, mdir)
	elif dual_stop and rem_dist <= 8.0 and player_rig and not player_rig.is_starting_walk():
		player_rig.advance_walk_distance(base_spd * player_scale * dt, player_scale, move_vec)
	_apply_player_depth()


func _update_player_rig(dt: float) -> void:
	if not player_rig: return
	if (player_walking or kb_nav.is_kb_moving) and player_rig.is_in_expressive_idle():
		player_rig.request_idle_interrupt(player_jogging)
	var st := "idle"
	if (player_walking or kb_nav.is_kb_moving) and not player_rig.is_concluding_idle():
		st = "run" if player_jogging else ("tiptoe" if player_tiptoeing else "walk")
	elif audio.is_speaking and audio.get_speaker(audio.current_vo_id) == "alisa":
		st = "talk"
	var emo := player_forced_emotion if player_forced_emotion != "" else active_emotion
	var vis := audio.get_rhubarb_viseme() if st == "talk" else "X"
	player_rig.set_rig_state(st, emo, vis, 1.0)
	player_rig.update_facial_and_blink(dt, st == "idle")
	if player_shadow: player_shadow.sync_to_actor(player_scale)


func _place_player(pos: Vector2, face: String) -> void:
	player_pos = pos
	player_facing = face
	player_walking = false
	player_jogging = false
	if player_rig:
		player_rig.set_facing(face)
	_apply_player_depth()


func _apply_player_depth() -> void:
	if not scene_configs.has(current_scene_id):
		return
	var cfg: Dictionary = scene_configs[current_scene_id]
	player_scale = WalkboxHelper.compute_actor_depth_scale("alisa", player_pos.y, cfg, AlisaOmniActor.BASE_STANDING_PX)
	player_root.position = player_pos
	if player_rig:
		player_rig.scale = Vector2(player_scale, player_scale)
	if player_shadow:
		player_shadow.sync_to_actor(player_scale)


func _walk_player_to(dest: Vector2, jog := false, _line := "", tiptoe := false) -> void:
	var poly: PackedVector2Array = scene_configs[current_scene_id]["walk_poly"]
	walk_target = WalkboxHelper.clamp_to_poly(dest, poly)
	player_walking = true
	player_jogging = jog
	player_tiptoeing = tiptoe
	walking_to_action = true
	var my_tok := _walk_cancel_token
	while player_walking and my_tok == _walk_cancel_token:
		await get_tree().process_frame
	player_tiptoeing = false
	walking_to_action = false


func _play_player_action(clip_name: String, trigger_ratio := 0.72, on_mid_trigger: Callable = Callable(), fps := 24.0, reverse := false, carry_prop: Dictionary = {}) -> void:
	await StoryboardBase.play_carried_prop_action(self, clip_name, trigger_ratio, on_mid_trigger, fps, reverse, carry_prop)


func _cancel_pending_walk() -> void:
	_walk_cancel_token += 1
	player_walking = false
	player_jogging = false
	walking_to_action = false


func _handle_hotspot_verb(hs: Dictionary, _verb: String, jog := false) -> void:
	if bool(hs.get("is_exit", false)) and hs.has("target_scene"):
		await _walk_player_to(Vector2(hs.get("walk_to", player_pos)), jog)
		await load_scene(str(hs["target_scene"]), current_scene_id, true)
		return
	var line_id := str(hs.get("look_vo", ""))
	if line_id != "":
		await say_line(line_id)


func _handle_use_item(item_id: String, hs: Dictionary, _jog := false) -> void:
	var combo_key := "%s->%s" % [item_id, str(hs.get("id", ""))]
	if GameData.ITEM_TARGET_ANIMATIONS.has(combo_key):
		await cutscenes.play_item_target_animation(combo_key)
		return
	_show_toast("Nothing happens when using %s on %s." % [item_id, str(hs.get("name", "that"))])


func _handle_combine_items(item_a: String, item_b: String) -> void:
	_show_toast("Cannot combine %s with %s." % [item_a, item_b])


func say_line(line_id: String, emo := "neutral", shout := false) -> void:
	var text := audio.get_subtitle(line_id)
	var spk := audio.get_speaker(line_id)
	active_emotion = emo
	var anchor := player_rig.get_speech_anchor_screen() if (spk == "alisa" and player_rig) else {}
	var mouth: Vector2 = anchor.get("mouth", _world_to_screen(player_pos + Vector2(0.0, -260.0)))
	if text != "":
		dialogue_panel.show_speech(spk, text, mouth, shout)
	await audio.play_voice(line_id)
	dialogue_panel.hide_speech()
	active_emotion = "neutral"


func update_hover_at(spos: Vector2) -> void:
	var hs := _find_hotspot(_screen_to_world(spos))
	hovered_hotspot = hs
	if hs.is_empty():
		cursor_pill.visible = false
		return
	cursor_lbl.text = str(hs.get("default_label", hs.get("name", "")))
	cursor_pill.visible = true
	cursor_pill.reset_size()
	var sz := cursor_pill.get_combined_minimum_size()
	cursor_pill.position = Vector2(clampf(spos.x - sz.x * 0.5, 20.0, 1900.0 - sz.x), clampf(spos.y - sz.y - 26.0, 96.0, 980.0))


func _find_hotspot(wpos: Vector2) -> Dictionary:
	if not scene_configs.has(current_scene_id):
		return {}
	for hs in scene_configs[current_scene_id].get("hotspots", []):
		if not is_hotspot_available(str(hs["id"])):
			continue
		if (hs["rect"] as Rect2).has_point(wpos):
			return hs
	return {}


func is_hotspot_available(_hs_id: String) -> bool:
	return true


func get_hotspot_live_rect(_hs_id: String) -> Rect2:
	return Rect2()


func _is_pos_over_hud(mpos: Vector2) -> bool:
	if top_drawer and top_drawer.is_point_over_drawer(mpos, loc_panel, actions_panel):
		return true
	return false


func _screen_to_world(spos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * spos


func _world_to_screen(wpos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * wpos


func _set_cam_focus(world_center: Vector2, zoom_val := 1.15) -> void:
	_cam_focus_active = true; _cam_target_pos = world_center; _cam_target_zoom = zoom_val
func _clear_cam_focus() -> void:
	_cam_focus_active = false; _cam_target_pos = Vector2(960.0, 540.0); _cam_target_zoom = 1.0
func _shake_cam(amp: float, dur: float) -> void:
	_cam_shake_amp = amp; _cam_shake_t = dur

func _update_camera(dt: float) -> void:
	var target_z := _cam_target_zoom if (_cam_focus_active and dynamic_cam_enabled) else 1.0
	var target_p := _cam_target_pos if (_cam_focus_active and dynamic_cam_enabled) else Vector2(960.0, 540.0)
	var k := 1.0 - exp(-5.0 * dt)
	var z := lerpf(cam.zoom.x, target_z, k)
	cam.zoom = Vector2(z, z)
	var half_w := 960.0 / maxf(1.0, z)
	var half_h := 540.0 / maxf(1.0, z)
	target_p = Vector2(clampf(target_p.x, half_w, 1920.0 - half_w), clampf(target_p.y, half_h, 1080.0 - half_h))
	var shake := Vector2.ZERO
	if _cam_shake_t > 0.0:
		_cam_shake_t = maxf(0.0, _cam_shake_t - dt)
		shake = Vector2(randf_range(-_cam_shake_amp, _cam_shake_amp), randf_range(-_cam_shake_amp, _cam_shake_amp))
	cam.position = cam.position.lerp(target_p, k) + shake


func _load_tex(path: String) -> Texture2D:
	if path == "": return null
	if _tex_cache.has(path): return _tex_cache[path]
	var tex := StoryboardBase.load_tex(path); _tex_cache[path] = tex; return tex
func _select_item(item_id: String) -> void: selected_item = item_id
func _set_inventory_open(_open: bool, _pin := false) -> void: pass
func _render_inventory() -> void: pass
func _hide_choices() -> void:
	if choices_panel: choices_panel.hide_choices()
func _toggle_hotspots() -> void: hotspots_shown = not hotspots_shown
func _toggle_fullscreen() -> void: display_mgr.toggle_fullscreen()
func _cycle_resolution(step: int) -> void: display_mgr.cycle_resolution(step)
func _on_display_changed() -> void:
	if settings_modal: settings_modal.refresh_buttons()
func _autosave_progress() -> void:
	if save_mgr and not qa_capture_mode and current_scene_id != "": save_mgr.save_slot(self, "autosave")
func _load_gameplay_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_CFG_PATH) == OK:
		dynamic_cam_enabled = bool(cf.get_value("gameplay", "dynamic_cam", true))
		dialogue_ui_style = str(cf.get_value("gameplay", "dialogue_ui_style", "thought_cloud"))
func _save_gameplay_settings() -> void:
	if qa_capture_mode: return
	var cf := ConfigFile.new(); cf.load(SETTINGS_CFG_PATH)
	cf.set_value("gameplay", "dynamic_cam", dynamic_cam_enabled)
	cf.set_value("gameplay", "dialogue_ui_style", dialogue_ui_style); cf.save(SETTINGS_CFG_PATH)


func _show_toast(msg: String, dur := 2.6) -> void:
	if toast_panel == null or toast_lbl == null: return
	toast_lbl.text = msg
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0
	toast_panel.reset_size()
	toast_panel.position.x = clampf(960.0 - toast_panel.size.x * 0.5, 40.0, 1880.0 - toast_panel.size.x)
	if _toast_tween and _toast_tween.is_valid(): _toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(dur)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.finished.connect(func(): toast_panel.visible = false)
