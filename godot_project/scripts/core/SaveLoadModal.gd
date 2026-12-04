extends RefCounted
class_name SaveLoadModal

# Single-Responsibility Illustrated 16:9 Thumbnail Save & Load Editorial Folio Modal:
# - 3x2 grid of 6 framed thumbnail cards: Autosave + Logs 1..5
# - Save / Load tabs, live 16:9 world thumbnails, timestamps, objective counters,
#   autosave protection, and slot deletion.

var main: Node
var overlay: ColorRect
var card: AdventureUI.FolioCard
var mode := "load"  # "save" | "load"
var can_save_now := true

var btn_tab_save: Button
var btn_tab_load: Button
var subtitle_lbl: Label
var grid: GridContainer


func _init(p_main: Node, ui_layer: CanvasLayer) -> void:
	main = p_main
	_build(ui_layer)


func _style_tab_btn(b: Button, active: bool) -> void:
	AdventureUI.style_paper_button(b, null, active, 18, 17)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st)
		if sb:
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
			sb.content_margin_left = 18
			sb.content_margin_right = 18


func _build(ui_layer: CanvasLayer) -> void:
	overlay = ColorRect.new()
	overlay.visible = false
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.08, 0.11, 0.14, 0.74)
	ui_layer.add_child(overlay)

	card = AdventureUI.FolioCard.new(Vector2(1300, 760))
	card.position = Vector2(310, 160)
	overlay.add_child(card)
	overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not card.get_global_rect().has_point(ev.global_position):
				close()
	)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)

	var top_h := HBoxContainer.new()
	top_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_theme_constant_override("separation", 12)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	var title_lbl := Label.new()
	title_lbl.text = "Expedition Log — Save & Load"
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", AdventureUI.TEAL_DEEP)
	subtitle_lbl = Label.new()
	subtitle_lbl.add_theme_font_size_override("font_size", 14)
	subtitle_lbl.add_theme_color_override("font_color", AdventureUI.SLATE_BLUE)
	title_v.add_child(title_lbl)
	title_v.add_child(subtitle_lbl)
	top_h.add_child(title_v)

	btn_tab_save = Button.new()
	btn_tab_save.text = "Save Log"
	btn_tab_save.pressed.connect(func():
		if can_save_now:
			mode = "save"
			refresh()
	)
	btn_tab_load = Button.new()
	btn_tab_load.text = "Load Log"
	btn_tab_load.pressed.connect(func():
		mode = "load"
		refresh()
	)
	top_h.add_child(btn_tab_save)
	top_h.add_child(btn_tab_load)
	vb.add_child(top_h)

	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	vb.add_child(grid)

	card.set_content(vb)


func is_visible() -> bool:
	return overlay != null and overlay.visible


func open(initial_mode := "save", allow_save := true, snap := false) -> void:
	if main.settings_modal:
		main.settings_modal.close()
	can_save_now = allow_save
	mode = initial_mode if (allow_save or initial_mode == "load") else "load"
	if allow_save and main.save_mgr:
		main.save_mgr.capture_viewport_thumbnail(main)
	refresh()
	overlay.visible = true
	if snap:
		card.snap_open()
	else:
		card.unroll()


func close() -> void:
	if overlay:
		overlay.visible = false


func refresh() -> void:
	if grid == null or main.save_mgr == null:
		return
	btn_tab_save.visible = can_save_now
	_style_tab_btn(btn_tab_save, mode == "save")
	_style_tab_btn(btn_tab_load, mode == "load")
	if mode == "save":
		subtitle_lbl.text = "Select a manual slot (1–5) to record your progress with a live 16:9 snapshot."
	else:
		subtitle_lbl.text = "Choose any saved snapshot below to resume your expedition."

	for ch in grid.get_children():
		grid.remove_child(ch)
		ch.queue_free()

	var latest_id: String = main.save_mgr.get_latest_save_slot()
	for sid in SaveLoadManager.SLOT_IDS:
		grid.add_child(_build_slot_card(sid, sid == latest_id))


func _build_slot_card(slot_id: String, is_latest: bool) -> Control:
	var meta: Dictionary = main.save_mgr.read_slot_meta(slot_id)
	var occupied := not meta.is_empty()
	var is_auto := (slot_id == "autosave")
	var clickable := (occupied if mode == "load" else not is_auto)

	var slot_panel := PanelContainer.new()
	slot_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_panel.custom_minimum_size = Vector2(300, 224)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.955, 0.922, 0.855, 0.85) if occupied else Color(0.93, 0.90, 0.83, 0.50)
	if is_auto and mode == "save":
		sb.bg_color = Color(0.88, 0.85, 0.79, 0.44)
	sb.border_color = AdventureUI.CORAL if is_latest else Color(0.353, 0.431, 0.510, 0.50)
	sb.set_border_width_all(2 if is_latest else 1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	slot_panel.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var thumb_frame := PanelContainer.new()
	thumb_frame.custom_minimum_size = Vector2(276, 157)
	thumb_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.14, 0.20, 0.24, 0.92) if occupied else Color(0.35, 0.43, 0.51, 0.20)
	tsb.border_color = AdventureUI.TEAL_MID if occupied else Color(0.353, 0.431, 0.510, 0.42)
	tsb.set_border_width_all(2)
	tsb.set_corner_radius_all(6)
	tsb.content_margin_left = 2
	tsb.content_margin_right = 2
	tsb.content_margin_top = 2
	tsb.content_margin_bottom = 2
	thumb_frame.add_theme_stylebox_override("panel", tsb)

	var thumb_inner := Control.new()
	thumb_inner.custom_minimum_size = Vector2(272, 153)
	thumb_inner.clip_contents = true
	thumb_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_frame.add_child(thumb_inner)

	if occupied:
		var tex: ImageTexture = main.save_mgr.load_slot_thumbnail(slot_id)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb_inner.add_child(tr)
		if is_latest:
			var badge := PanelContainer.new()
			badge.position = Vector2(6, 6)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bsb := StyleBoxFlat.new()
			bsb.bg_color = AdventureUI.CORAL
			bsb.border_color = AdventureUI.CREAM_LIGHT
			bsb.set_border_width_all(1)
			bsb.set_corner_radius_all(5)
			bsb.content_margin_left = 8
			bsb.content_margin_right = 8
			bsb.content_margin_top = 2
			bsb.content_margin_bottom = 2
			badge.add_theme_stylebox_override("panel", bsb)
			var bl := Label.new()
			bl.text = "LATEST"
			bl.add_theme_font_size_override("font_size", 11)
			bl.add_theme_color_override("font_color", AdventureUI.CREAM_LIGHT)
			badge.add_child(bl)
			thumb_inner.add_child(badge)
	else:
		var empty_c := CenterContainer.new()
		empty_c.set_anchors_preset(Control.PRESET_FULL_RECT)
		empty_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var empty_lbl := Label.new()
		empty_lbl.text = "Automatic Slot" if is_auto else ("Click to Save Here" if mode == "save" else "Empty Slot")
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 14)
		empty_lbl.add_theme_color_override("font_color", AdventureUI.SLATE_BLUE)
		empty_c.add_child(empty_lbl)
		thumb_inner.add_child(empty_c)
	vb.add_child(thumb_frame)

	var foot_h := HBoxContainer.new()
	foot_h.add_theme_constant_override("separation", 6)
	var text_v := VBoxContainer.new()
	text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_v.add_theme_constant_override("separation", 1)
	text_v.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var row1 := Label.new()
	var sname: String = main.save_mgr.slot_display_name(slot_id)
	row1.text = ("%s · %s" % [sname, str(meta.get("location_title", "CosmoZoo"))]) if occupied else sname
	row1.clip_text = true
	row1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row1.add_theme_font_size_override("font_size", 15)
	row1.add_theme_color_override("font_color", AdventureUI.TEAL_DEEP if occupied else AdventureUI.SLATE_BLUE)

	var row2 := Label.new()
	if occupied:
		row2.text = "%s  ·  %d/%d Goals" % [
			str(meta.get("saved_at_label", "")),
			int(meta.get("objectives_done", 0)),
			int(meta.get("objectives_total", 0)),
		]
	elif is_auto:
		row2.text = "Updates automatically on scene changes"
	else:
		row2.text = "No log recorded yet"
	row2.clip_text = true
	row2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row2.add_theme_font_size_override("font_size", 12)
	row2.add_theme_color_override("font_color", AdventureUI.CHARCOAL)

	text_v.add_child(row1)
	text_v.add_child(row2)
	foot_h.add_child(text_v)

	if occupied and not is_auto:
		var del_btn := Button.new()
		del_btn.text = "✕"
		del_btn.tooltip_text = "Erase this save slot"
		del_btn.custom_minimum_size = Vector2(28, 28)
		AdventureUI.style_paper_button(del_btn, null, false, 12, 13)
		var cap_del := slot_id
		del_btn.pressed.connect(func():
			main.save_mgr.delete_slot(cap_del)
			refresh()
		)
		foot_h.add_child(del_btn)

	vb.add_child(foot_h)
	slot_panel.add_child(vb)

	if clickable:
		slot_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		slot_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cap_sid := slot_id
		slot_panel.mouse_entered.connect(func():
			sb.bg_color = AdventureUI.CREAM_LIGHT
			sb.border_color = AdventureUI.TEAL_MID
			sb.set_border_width_all(2)
		)
		slot_panel.mouse_exited.connect(func():
			sb.bg_color = Color(0.955, 0.922, 0.855, 0.85) if occupied else Color(0.93, 0.90, 0.83, 0.50)
			sb.border_color = AdventureUI.CORAL if is_latest else Color(0.353, 0.431, 0.510, 0.50)
			sb.set_border_width_all(2 if is_latest else 1)
		)
		slot_panel.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				slot_panel.accept_event()
				_on_slot_activated(cap_sid)
		)

	return slot_panel


func _on_slot_activated(slot_id: String) -> void:
	if mode == "save":
		if slot_id == "autosave":
			main._show_toast("Autosave updates automatically — choose Log 1–5.")
			return
		if main.save_mgr.save_slot(main, slot_id):
			refresh()
			main._show_toast("Saved — %s" % main.save_mgr.slot_display_name(slot_id))
	else:
		close()
		main.save_mgr.restore_slot(main, slot_id)
