extends RefCounted
class_name SettingsModal

# Single-Responsibility Settings & Controls Editorial Folio Modal:
# Owns Audio Balance sliders, Display (Fullscreen + Resolution selector),
# Gameplay toggles, and Controls reference card.

var main: Node
var overlay: ColorRect
var card: AdventureUI.FolioCard

var btn_fs: Button
var btn_res: Button
var btn_mute: Button
var btn_cam: Button
var btn_hot: Button
var btn_dlg: Button


func _init(p_main: Node, ui_layer: CanvasLayer) -> void:
	main = p_main
	_build(ui_layer)


static func _style_compact_btn(b: Button, tex: Texture2D = null, font_sz := 15, icon_sz := 20) -> void:
	AdventureUI.style_paper_button(b, tex, false, icon_sz, font_sz)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st)
		if sb:
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
			sb.content_margin_left = 12
			sb.content_margin_right = 12


static func _make_sec_hdr(title_text: String) -> Label:
	var h := Label.new()
	h.text = title_text
	h.add_theme_font_size_override("font_size", 18)
	h.add_theme_color_override("font_color", AdventureUI.TEAL_DEEP)
	return h


static func _make_volume_row(label_text: String, initial_val: float, on_change: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(132, 0)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", AdventureUI.CHARCOAL)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 100.0
	sl.step = 2.0
	sl.value = round(initial_val * 100.0)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(140, 22)
	AdventureUI.style_paper_slider(sl)

	var pct := Label.new()
	pct.text = "%d%%" % int(round(initial_val * 100.0))
	pct.custom_minimum_size = Vector2(46, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.add_theme_font_size_override("font_size", 15)
	pct.add_theme_color_override("font_color", AdventureUI.CORAL)

	sl.value_changed.connect(func(v: float):
		pct.text = "%d%%" % int(round(v))
		on_change.call(v / 100.0)
	)
	hb.add_child(lbl)
	hb.add_child(sl)
	hb.add_child(pct)
	return hb


func _build(ui_layer: CanvasLayer) -> void:
	overlay = ColorRect.new()
	overlay.visible = false
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.08, 0.11, 0.14, 0.72)
	ui_layer.add_child(overlay)

	card = AdventureUI.FolioCard.new(Vector2(1240, 720))
	card.position = Vector2(340, 180)
	overlay.add_child(card)
	overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not card.get_global_rect().has_point(ev.global_position):
				close()
	)

	var s_vb := VBoxContainer.new()
	s_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s_vb.add_theme_constant_override("separation", 12)

	var s_top := HBoxContainer.new()
	s_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_top.add_theme_constant_override("separation", 12)
	var s_title := Label.new()
	s_title.text = "Settings & Controls"
	s_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_title.add_theme_font_size_override("font_size", 28)
	s_title.add_theme_color_override("font_color", AdventureUI.TEAL_DEEP)
	s_top.add_child(s_title)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Game"
	exit_btn.custom_minimum_size = Vector2(138, 38)
	exit_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	AdventureUI.style_paper_button(exit_btn, null, true, 16, 15)
	exit_btn.pressed.connect(func():
		if main.save_mgr != null and main.save_mgr.qa_mode:
			return
		close()
		await main.get_tree().process_frame
		main._autosave_progress()
		main.get_tree().quit()
	)
	s_top.add_child(exit_btn)
	s_vb.add_child(s_top)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 22)

	# LEFT COLUMN: Audio Balance + Display
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)

	left_col.add_child(_make_sec_hdr("Audio Balance"))
	left_col.add_child(_make_volume_row("Master", main.audio.master_volume, func(v: float):
		main.audio.set_volumes(v, main.audio.music_volume, main.audio.voice_volume, main.audio.sfx_volume)
	))
	left_col.add_child(_make_volume_row("Music", main.audio.music_volume, func(v: float):
		main.audio.set_volumes(main.audio.master_volume, v, main.audio.voice_volume, main.audio.sfx_volume)
	))
	left_col.add_child(_make_volume_row("Dialogue", main.audio.voice_volume, func(v: float):
		main.audio.set_volumes(main.audio.master_volume, main.audio.music_volume, v, main.audio.sfx_volume)
	))
	left_col.add_child(_make_volume_row("SFX & Ambience", main.audio.sfx_volume, func(v: float):
		main.audio.set_volumes(main.audio.master_volume, main.audio.music_volume, main.audio.voice_volume, v)
	))

	var disp_gap := Control.new()
	disp_gap.custom_minimum_size = Vector2(0, 8)
	left_col.add_child(disp_gap)
	left_col.add_child(_make_sec_hdr("Display"))

	btn_fs = Button.new()
	btn_fs.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_compact_btn(btn_fs, DisplaySettingsManager.get_fullscreen_icon(false), 15, 20)
	btn_fs.pressed.connect(func():
		main._toggle_fullscreen()
		refresh_buttons()
	)
	left_col.add_child(btn_fs)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 6)
	var btn_res_prev := Button.new()
	btn_res_prev.text = "◀"
	btn_res_prev.custom_minimum_size = Vector2(40, 0)
	_style_compact_btn(btn_res_prev, null, 15, 16)
	btn_res_prev.pressed.connect(func():
		main._cycle_resolution(-1)
		refresh_buttons()
	)
	btn_res = Button.new()
	btn_res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_res.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_compact_btn(btn_res, null, 15, 16)
	btn_res.pressed.connect(func():
		main._cycle_resolution(1)
		refresh_buttons()
	)
	var btn_res_next := Button.new()
	btn_res_next.text = "▶"
	btn_res_next.custom_minimum_size = Vector2(40, 0)
	_style_compact_btn(btn_res_next, null, 15, 16)
	btn_res_next.pressed.connect(func():
		main._cycle_resolution(1)
		refresh_buttons()
	)
	res_row.add_child(btn_res_prev)
	res_row.add_child(btn_res)
	res_row.add_child(btn_res_next)
	left_col.add_child(res_row)
	cols.add_child(left_col)

	var vdiv := ColorRect.new()
	vdiv.custom_minimum_size = Vector2(2, 0)
	vdiv.color = Color(0.353, 0.431, 0.510, 0.28)
	cols.add_child(vdiv)

	# RIGHT COLUMN: Gameplay Toggles + Controls Card
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)

	right_col.add_child(_make_sec_hdr("Gameplay"))
	var gp_grid := GridContainer.new()
	gp_grid.columns = 2
	gp_grid.add_theme_constant_override("h_separation", 8)
	gp_grid.add_theme_constant_override("v_separation", 6)

	btn_mute = Button.new()
	btn_mute.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_mute.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_compact_btn(btn_mute)
	btn_mute.pressed.connect(func():
		main.audio.set_muted(not main.audio.muted)
		refresh_buttons()
	)

	btn_cam = Button.new()
	btn_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cam.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_compact_btn(btn_cam)
	btn_cam.pressed.connect(func():
		main.dynamic_cam_enabled = not main.dynamic_cam_enabled
		refresh_buttons()
	)

	btn_hot = Button.new()
	btn_hot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_hot.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_compact_btn(btn_hot)
	btn_hot.pressed.connect(func():
		main._toggle_hotspots()
		refresh_buttons()
	)

	btn_dlg = Button.new()
	btn_dlg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_dlg.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_compact_btn(btn_dlg)
	btn_dlg.pressed.connect(func():
		main.dialogue_ui_style = "draft_balloon" if main.dialogue_ui_style == "thought_cloud" else "thought_cloud"
		main._save_gameplay_settings()
		if main.choices_panel:
			main.choices_panel.set_mode_live(main.dialogue_ui_style, true)
		refresh_buttons()
	)

	gp_grid.add_child(btn_mute)
	gp_grid.add_child(btn_cam)
	gp_grid.add_child(btn_hot)
	gp_grid.add_child(btn_dlg)
	right_col.add_child(gp_grid)

	var ctrl_gap := Control.new()
	ctrl_gap.custom_minimum_size = Vector2(0, 6)
	right_col.add_child(ctrl_gap)
	right_col.add_child(_make_sec_hdr("Controls"))

	var ctrl_card := PanelContainer.new()
	ctrl_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_card.add_theme_stylebox_override("panel", AdventureUI.make_paper_card_style(false))
	var ctrl_vb := VBoxContainer.new()
	ctrl_vb.add_theme_constant_override("separation", 5)
	var rows := [
		["Left Click", "Walk / Action / Use Item / Skip"],
		["WASD + Shift", "Walk / Run / Move Held Item"],
		["Hold Space", "Focus (W/S) · Action+Item (A/D)"],
		["Tab  /  I", "Open Pack (WASD + Space to Hold)"],
		["F5 / F9 / F11", "Quick Save / Load / Fullscreen"],
		["M  /  Esc", "Mute / Settings"],
	]
	for pair in rows:
		var r_h := HBoxContainer.new()
		r_h.add_theme_constant_override("separation", 8)
		var k_lbl := Label.new()
		k_lbl.text = pair[0]
		k_lbl.custom_minimum_size = Vector2(126, 0)
		k_lbl.add_theme_font_size_override("font_size", 15)
		k_lbl.add_theme_color_override("font_color", AdventureUI.CORAL)
		var v_lbl := Label.new()
		v_lbl.text = pair[1]
		v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_lbl.clip_text = true
		v_lbl.add_theme_font_size_override("font_size", 15)
		v_lbl.add_theme_color_override("font_color", AdventureUI.CHARCOAL)
		r_h.add_child(k_lbl)
		r_h.add_child(v_lbl)
		ctrl_vb.add_child(r_h)
	ctrl_card.add_child(ctrl_vb)
	right_col.add_child(ctrl_card)
	cols.add_child(right_col)

	s_vb.add_child(cols)
	card.set_content(s_vb)
	refresh_buttons()


func is_visible() -> bool:
	return overlay != null and overlay.visible


func open(snap := false) -> void:
	if main.save_load_modal:
		main.save_load_modal.close()
	refresh_buttons()
	overlay.visible = true
	if snap:
		card.snap_open()
	else:
		card.unroll()


func close() -> void:
	if overlay:
		overlay.visible = false


func refresh_buttons() -> void:
	if main == null:
		return
	if btn_fs and main.display_mgr:
		btn_fs.text = "Display: %s  (F11)" % main.display_mgr.get_mode_label()
		btn_fs.icon = DisplaySettingsManager.get_fullscreen_icon(main.display_mgr.is_fullscreen)
	if btn_res and main.display_mgr:
		btn_res.text = main.display_mgr.get_resolution_label()
	if btn_mute and main.audio:
		btn_mute.text = "Sound: OFF" if main.audio.muted else "Sound: ON"
	if btn_cam:
		btn_cam.text = "Camera: Dynamic" if main.dynamic_cam_enabled else "Camera: Static"
	if btn_hot:
		btn_hot.text = "Hotspots: ON" if main.hotspots_shown else "Hotspots: Hold Space"
	if btn_dlg:
		btn_dlg.text = "Choices: Cloud" if main.dialogue_ui_style == "thought_cloud" else "Choices: Draft"
