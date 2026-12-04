extends Control
class_name TopMenuDrawer

# Auto-Hiding Top Menu Pull-Out Drawer (Editorial Pen-and-Watercolor Turquoise-Teal):
# - Rests cleanly tucked above the top screen edge, leaving ONLY a sleek 30px top-center
#   pull-tab so 99.6% of the painted 1080p art stays unobstructed.
# - Hovering the tab (or top screen edge y <= 10px) springs the full Top HUD Bar downward.
# - Peeks automatically for 2.6s when arriving in a new scene, then glides smoothly away!

const CLOSED_BAR_Y := -116.0
const OPEN_BAR_Y := 14.0
const TAB_OPEN_Y := -40.0
const TAB_CLOSED_Y := 0.0

var drawer_root: Control
var closed_tab_btn: Button
var tab_lbl: Label

var is_open := false
var is_pinned := false
var hide_timer := 0.0
var peek_timer := 0.0
var drawer_tween: Tween


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1920, 140)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	closed_tab_btn = Button.new()
	closed_tab_btn.position = Vector2(810, TAB_CLOSED_Y)
	closed_tab_btn.size = Vector2(300, 32)
	closed_tab_btn.focus_mode = Control.FOCUS_NONE
	closed_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	closed_tab_btn.tooltip_text = "Hover or click for Menu (Save/Load · Settings · Fullscreen)"

	var sb_n := _make_tab_style(AdventureUI.TEAL_DEEP, AdventureUI.CREAM_WARM)
	var sb_h := _make_tab_style(AdventureUI.TEAL_MID, AdventureUI.CREAM_LIGHT)
	closed_tab_btn.add_theme_stylebox_override("normal", sb_n)
	closed_tab_btn.add_theme_stylebox_override("hover", sb_h)
	closed_tab_btn.add_theme_stylebox_override("pressed", sb_h)
	closed_tab_btn.add_theme_stylebox_override("focus", sb_h)

	tab_lbl = Label.new()
	tab_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	tab_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tab_lbl.text = "✦  MENU  ▾"
	tab_lbl.add_theme_font_size_override("font_size", 15)
	tab_lbl.add_theme_color_override("font_color", AdventureUI.CREAM_LIGHT)
	tab_lbl.add_theme_color_override("font_outline_color", Color(0.11, 0.10, 0.09, 0.90))
	tab_lbl.add_theme_constant_override("outline_size", 2)
	tab_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed_tab_btn.add_child(tab_lbl)

	closed_tab_btn.mouse_entered.connect(func():
		set_open(true, false)
	)
	closed_tab_btn.pressed.connect(func():
		set_open(true, true)
	)
	add_child(closed_tab_btn)

	drawer_root = Control.new()
	drawer_root.position = Vector2(24, CLOSED_BAR_Y)
	drawer_root.size = Vector2(1872, 78)
	drawer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(drawer_root)


func _make_tab_style(bg: Color, bd: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 0
	s.border_width_bottom = 2
	s.corner_radius_top_left = 0
	s.corner_radius_top_right = 0
	s.corner_radius_bottom_left = 13
	s.corner_radius_bottom_right = 13
	s.shadow_color = Color(0.08, 0.10, 0.12, 0.40)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	return s


func set_location_badge(loc_title: String) -> void:
	if tab_lbl:
		tab_lbl.text = "✦  %s  ▾" % (loc_title if loc_title != "" else "MENU")


func set_open(open_state: bool, pin := false) -> void:
	is_pinned = pin if open_state else false
	var was_open := is_open
	is_open = open_state
	if was_open == open_state and (drawer_tween == null or not drawer_tween.is_valid()):
		return
	if drawer_tween and drawer_tween.is_valid():
		drawer_tween.kill()
	drawer_tween = create_tween().set_parallel(true)
	if is_open:
		drawer_tween.tween_property(drawer_root, "position:y", OPEN_BAR_Y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		drawer_tween.tween_property(closed_tab_btn, "position:y", TAB_OPEN_Y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		drawer_tween.tween_property(drawer_root, "position:y", CLOSED_BAR_Y, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		drawer_tween.tween_property(closed_tab_btn, "position:y", TAB_CLOSED_Y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func peek(duration := 2.6) -> void:
	peek_timer = maxf(peek_timer, duration)
	set_open(true, false)


func snap_for_qa(open_state: bool) -> void:
	if drawer_tween and drawer_tween.is_valid():
		drawer_tween.kill()
	is_open = open_state
	is_pinned = open_state
	peek_timer = 0.0
	drawer_root.position.y = OPEN_BAR_Y if open_state else CLOSED_BAR_Y
	closed_tab_btn.position.y = TAB_OPEN_Y if open_state else TAB_CLOSED_Y


func is_point_over_drawer(mpos: Vector2, loc_panel: Control, actions_panel: Control) -> bool:
	if not visible:
		return false
	if is_open:
		if loc_panel and loc_panel.get_global_rect().has_point(mpos):
			return true
		if actions_panel and actions_panel.get_global_rect().has_point(mpos):
			return true
	elif closed_tab_btn:
		if closed_tab_btn.get_global_rect().has_point(mpos):
			return true
	return false


func update_drawer(dt: float, blocked_by_modal: bool, keep_open := false) -> void:
	if not visible:
		return
	if peek_timer > 0.0:
		peek_timer = maxf(0.0, peek_timer - dt)

	var mpos := get_viewport().get_mouse_position()
	var in_tab := (mpos.x >= 795.0 and mpos.x <= 1125.0 and mpos.y <= 34.0) or (mpos.y <= 8.0 and mpos.x >= 1200.0)
	var in_bar_zone := (mpos.y <= 104.0)

	if not is_open:
		if in_tab and not blocked_by_modal:
			set_open(true, false)
	else:
		if blocked_by_modal and not keep_open:
			set_open(false, false)
		elif in_bar_zone or is_pinned or keep_open or peek_timer > 0.0:
			hide_timer = 0.0
		else:
			hide_timer += dt
			if hide_timer >= 0.45:
				hide_timer = 0.0
				set_open(false, false)
