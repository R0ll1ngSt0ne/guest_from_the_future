extends Node
class_name AdventureUI

# Unified Style A — European Editorial Pen-and-Watercolor Retro-Futurism UI Kit!
# Shared Color & Material DNA across ALL surfaces (matches docs/ART_AND_DESIGN_BIBLE.md):
#   - Sunlit Cream / Ivory:      #FAF6EC - #EDE2CC  (paper cards, speech balloons, modals)
#   - Space-Age Turquoise-Teal:  #3A898C - #66B3B0  (HUD plaques, primary accents, slider fills)
#   - Warm Coral-Vermilion:      #D85A3F            (CTAs, active tabs, highlights)
#   - Sunny Ochre:               #D89A3C            (warm gold trim, rivets, stars)
#   - Dusty Slate-Blue:          #5A6E82            (secondary borders, cool watercolor shadows)
#   - Fresh Botanical Sage:      #7E9A6E            (completed objectives)
#   - Warm Charcoal Ink:         #2C2926            (fountain-pen outlines & crisp typography)

const CREAM_LIGHT := Color(0.980, 0.965, 0.925, 0.98)  # #FAF6EC
const CREAM_WARM  := Color(0.929, 0.886, 0.800, 0.96)  # #EDE2CC
const TEAL_DEEP   := Color(0.165, 0.375, 0.405, 0.94)
const TEAL_MID    := Color(0.227, 0.537, 0.549, 0.95)  # #3A898C
const TEAL_LIGHT  := Color(0.400, 0.702, 0.690, 0.96)  # #66B3B0
const CORAL       := Color(0.847, 0.353, 0.247, 0.96)  # #D85A3F
const CORAL_HOVER := Color(0.918, 0.424, 0.314, 1.00)
const OCHRE       := Color(0.847, 0.604, 0.235, 0.95)  # #D89A3C
const SLATE_BLUE  := Color(0.353, 0.431, 0.510, 0.90)  # #5A6E82
const SAGE        := Color(0.494, 0.604, 0.431, 0.92)  # #7E9A6E
const CHARCOAL    := Color(0.173, 0.161, 0.149, 1.00)  # #2C2926

static var _tex_cache: Dictionary = {}


static func load_ui_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null and FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[path] = tex
	return tex


# ==============================================================================
# 1. RETRO-FUTURISTIC EDITORIAL HUD PLAQUE (Turquoise-Teal & Warm Charcoal Ink)
#    Used for Top HUD plaques, Hotspot Hover Pill, Inventory Caption strip, and Toasts.
# ==============================================================================
class OrnatePanel extends PanelContainer:
	var variant := "ribbon"  # plaque | pill | satchel | toast | ribbon
	var corner_radius := 14.0
	var show_rivets := true

	func _init(p_variant := "ribbon") -> void:
		variant = p_variant
		var sb := StyleBoxFlat.new()
		sb.bg_color = AdventureUI.TEAL_DEEP
		sb.border_color = AdventureUI.CHARCOAL
		sb.set_border_width_all(3)
		sb.shadow_color = Color(0.11, 0.14, 0.18, 0.40)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
		sb.anti_aliasing = true
		sb.anti_aliasing_size = 1.2

		if variant == "plaque" or variant == "wood":
			corner_radius = 16.0
			sb.set_corner_radius_all(16)
			sb.content_margin_left = 26
			sb.content_margin_right = 26
			sb.content_margin_top = 10
			sb.content_margin_bottom = 10
		elif variant == "pill":
			corner_radius = 14.0
			sb.set_corner_radius_all(14)
			sb.content_margin_left = 26
			sb.content_margin_right = 26
			sb.content_margin_top = 8
			sb.content_margin_bottom = 9
		elif variant == "satchel":
			corner_radius = 13.0
			sb.set_corner_radius_all(13)
			sb.content_margin_left = 28
			sb.content_margin_right = 28
			sb.content_margin_top = 8
			sb.content_margin_bottom = 8
		elif variant == "toast":
			corner_radius = 15.0
			sb.set_corner_radius_all(15)
			sb.content_margin_left = 34
			sb.content_margin_right = 34
			sb.content_margin_top = 12
			sb.content_margin_bottom = 12
		else:
			corner_radius = 15.0
			sb.set_corner_radius_all(15)
			sb.content_margin_left = 32
			sb.content_margin_right = 32
			sb.content_margin_top = 12
			sb.content_margin_bottom = 12

		add_theme_stylebox_override("panel", sb)
		resized.connect(queue_redraw)

	func _build_rounded_ring(rect: Rect2, r: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var rad := clampf(r, 2.0, minf(rect.size.x, rect.size.y) * 0.5)
		var segs := 6
		var corners := [
			[Vector2(rect.position.x + rect.size.x - rad, rect.position.y + rad), -PI * 0.5, 0.0],
			[Vector2(rect.position.x + rect.size.x - rad, rect.position.y + rect.size.y - rad), 0.0, PI * 0.5],
			[Vector2(rect.position.x + rad, rect.position.y + rect.size.y - rad), PI * 0.5, PI],
			[Vector2(rect.position.x + rad, rect.position.y + rad), PI, PI * 1.5],
		]
		for c in corners:
			var center: Vector2 = c[0]
			var a0: float = float(c[1])
			var a1: float = float(c[2])
			for i in range(segs + 1):
				var a := lerpf(a0, a1, float(i) / float(segs))
				pts.append(center + Vector2(cos(a), sin(a)) * rad)
		if pts.size() > 0:
			pts.append(pts[0])
		return pts

	func _draw() -> void:
		if size.x < 24.0 or size.y < 16.0:
			return
		var inset_rect := Rect2(Vector2(4.0, 4.0), size - Vector2(8.0, 8.0))
		var inner_r := maxf(4.0, corner_radius - 3.5)
		var top_y := inset_rect.position.y + 1.5
		draw_line(
			Vector2(inset_rect.position.x + inner_r, top_y),
			Vector2(inset_rect.position.x + inset_rect.size.x - inner_r, top_y),
			Color(0.85, 0.95, 0.94, 0.30), 1.5, true
		)
		var ring := _build_rounded_ring(inset_rect, inner_r)
		draw_polyline(ring, AdventureUI.CREAM_WARM, 2.0, true)
		if show_rivets and size.x >= 80.0:
			var cy := size.y * 0.5
			var rivet_x := 13.5
			for rx in [rivet_x, size.x - rivet_x]:
				var c := Vector2(rx, cy)
				draw_circle(c, 3.6, AdventureUI.CHARCOAL)
				draw_circle(c, 2.4, AdventureUI.OCHRE)
				draw_circle(c + Vector2(-0.7, -0.8), 0.9, AdventureUI.CREAM_LIGHT)


# ==============================================================================
# 2. EDITORIAL WATERCOLOR FOLIO CARD (Gracefully supports optional painted PNGs
#    OR crisp vector sunlit-cream paper card with double fountain-pen ink border!)
# ==============================================================================
class FolioCard extends Control:
	var bg_panel: PanelContainer
	var art_rect: TextureRect
	var content_margin: MarginContainer
	var _open_tween: Tween

	func _init(p_size := Vector2(1320, 760), art_tex_path := "") -> void:
		size = p_size
		pivot_offset = p_size * 0.5
		mouse_filter = Control.MOUSE_FILTER_STOP

		bg_panel = PanelContainer.new()
		bg_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_panel.mouse_filter = Control.MOUSE_FILTER_PASS
		var sb := StyleBoxFlat.new()
		sb.bg_color = AdventureUI.CREAM_LIGHT
		sb.border_color = AdventureUI.CHARCOAL
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(18)
		sb.shadow_color = Color(0.10, 0.14, 0.18, 0.45)
		sb.shadow_size = 18
		sb.shadow_offset = Vector2(0, 6)
		sb.anti_aliasing = true
		bg_panel.add_theme_stylebox_override("panel", sb)
		add_child(bg_panel)

		var tex := AdventureUI.load_ui_tex(art_tex_path) if art_tex_path != "" else null
		if tex != null:
			art_rect = TextureRect.new()
			art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art_rect.stretch_mode = TextureRect.STRETCH_SCALE
			art_rect.texture = tex
			art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bg_panel.add_child(art_rect)

		content_margin = MarginContainer.new()
		content_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		content_margin.add_theme_constant_override("margin_left", 42)
		content_margin.add_theme_constant_override("margin_right", 42)
		content_margin.add_theme_constant_override("margin_top", 34)
		content_margin.add_theme_constant_override("margin_bottom", 34)
		bg_panel.add_child(content_margin)
		resized.connect(queue_redraw)

	func _draw() -> void:
		# Delicate turquoise-teal inner editorial border framing the paper folio
		var r := Rect2(Vector2(10.0, 10.0), size - Vector2(20.0, 20.0))
		draw_rect(r, Color(0.227, 0.537, 0.549, 0.35), false, 2.0, true)

	func set_content(child: Control) -> void:
		for c in content_margin.get_children():
			content_margin.remove_child(c)
			c.queue_free()
		content_margin.add_child(child)

	func unroll() -> void:
		if _open_tween and _open_tween.is_valid():
			_open_tween.kill()
		pivot_offset = size * 0.5
		scale = Vector2(0.94, 0.94)
		modulate.a = 0.0
		_open_tween = create_tween().set_parallel(true)
		_open_tween.tween_property(self, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func snap_open() -> void:
		if _open_tween and _open_tween.is_valid():
			_open_tween.kill()
		scale = Vector2.ONE
		modulate.a = 1.0


# ==============================================================================
# 3. STYLED EDITORIAL BUTTONS & SLIDERS
# ==============================================================================
static func style_ribbon_button(b: Button, tex_icon: Texture2D = null, icon_sz := 32, font_sz := 19) -> void:
	var sn := _make_bevel_box(TEAL_DEEP, CREAM_WARM, 12, 2, Color(0.10, 0.13, 0.16, 0.42), 6)
	var sh := _make_bevel_box(TEAL_MID, CREAM_LIGHT, 12, 2, Color(0.40, 0.70, 0.69, 0.32), 9)
	var sp := _make_bevel_box(Color(0.12, 0.28, 0.31, 0.98), OCHRE, 12, 2, Color(0.10, 0.13, 0.16, 0.30), 3)

	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("focus", sh)
	b.add_theme_color_override("font_color", CREAM_LIGHT)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.95))
	b.add_theme_color_override("font_pressed_color", OCHRE)
	b.add_theme_color_override("font_outline_color", Color(0.12, 0.11, 0.10, 0.85))
	b.add_theme_constant_override("outline_size", 2)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_constant_override("h_separation", 10)
	b.add_theme_constant_override("icon_max_width", icon_sz)
	if tex_icon != null:
		b.icon = tex_icon
		b.expand_icon = false
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	attach_hover_pop(b, 1.045)


static func style_action_button(b: Button, tex_icon: Texture2D = null, accent := false, icon_sz := 34, font_sz := -1) -> void:
	var n_bg := CORAL if accent else TEAL_DEEP
	var h_bg := CORAL_HOVER if accent else TEAL_MID
	var p_bg := Color(0.68, 0.26, 0.18, 1.0) if accent else Color(0.12, 0.28, 0.31, 0.98)
	var n_bd := CHARCOAL
	var h_bd := CREAM_LIGHT

	var sn := _make_bevel_box(n_bg, n_bd, 10, 2, Color(0.12, 0.14, 0.16, 0.36), 6)
	var sh := _make_bevel_box(h_bg, h_bd, 10, 2, Color(0.85, 0.35, 0.25, 0.28), 9)
	var sp := _make_bevel_box(p_bg, n_bd, 10, 2, Color(0.12, 0.14, 0.16, 0.28), 3)

	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("focus", sh)
	b.add_theme_color_override("font_color", CREAM_LIGHT)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.96))
	b.add_theme_color_override("font_pressed_color", CREAM_WARM)
	b.add_theme_color_override("font_outline_color", Color(0.14, 0.12, 0.10, 0.80))
	b.add_theme_constant_override("outline_size", 2)
	b.add_theme_font_size_override("font_size", font_sz if font_sz > 0 else (24 if accent else 19))
	b.add_theme_constant_override("h_separation", 12)
	b.add_theme_constant_override("icon_max_width", icon_sz)
	if tex_icon != null:
		b.icon = tex_icon
		b.expand_icon = false
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	attach_hover_pop(b, 1.04 if accent else 1.03)


static func style_paper_button(b: Button, tex_icon: Texture2D = null, accent := false, icon_sz := 28, font_sz := 18) -> void:
	var n_bg := CORAL if accent else Color(0.955, 0.922, 0.850, 0.88)
	var h_bg := CORAL_HOVER if accent else Color(0.992, 0.978, 0.935, 0.98)
	var p_bg := Color(0.70, 0.26, 0.18, 1.0) if accent else Color(0.880, 0.840, 0.750, 0.96)
	var n_bd := CHARCOAL if accent else Color(0.353, 0.431, 0.510, 0.65)
	var h_bd := CHARCOAL if accent else TEAL_MID

	var sn := _make_clean_flat(n_bg, n_bd, 8, 2 if accent else 1)
	var sh := _make_clean_flat(h_bg, h_bd, 8, 2)
	var sp := _make_clean_flat(p_bg, n_bd, 8, 2 if accent else 1)

	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sp)
	b.add_theme_stylebox_override("focus", sh)
	var txt_col := CREAM_LIGHT if accent else CHARCOAL
	var txt_hov := Color(1.0, 0.99, 0.96) if accent else TEAL_DEEP
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_hov)
	b.add_theme_color_override("font_pressed_color", txt_hov)
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_constant_override("h_separation", 10)
	b.add_theme_constant_override("icon_max_width", icon_sz)
	if tex_icon != null:
		b.icon = tex_icon
		b.expand_icon = false
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	attach_hover_pop(b, 1.025)


static func make_paper_card_style(done := false) -> StyleBoxFlat:
	var bg := Color(0.84, 0.91, 0.80, 0.62) if done else Color(0.955, 0.922, 0.848, 0.56)
	var bd := Color(0.35, 0.55, 0.34, 0.60) if done else Color(0.353, 0.431, 0.510, 0.38)
	var s := _make_clean_flat(bg, bd, 9, 1)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


static func style_paper_slider(sl: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.353, 0.431, 0.510, 0.30)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5
	track.content_margin_bottom = 5

	var fill := StyleBoxFlat.new()
	fill.bg_color = TEAL_MID
	fill.border_color = CHARCOAL
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(5)

	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)


static func _make_clean_flat(bg: Color, bd: Color, radius: int, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 18
	s.content_margin_top = 9
	s.content_margin_bottom = 9
	s.shadow_size = 0
	return s


static func _make_bevel_box(bg: Color, bd: Color, radius: int, bw: int, sh_col: Color, sh_sz: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.border_width_left = bw
	s.border_width_right = bw
	s.border_width_top = bw
	s.border_width_bottom = bw + 1
	s.set_corner_radius_all(radius)
	s.content_margin_left = 18
	s.content_margin_right = 20
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = sh_col
	s.shadow_size = sh_sz
	s.shadow_offset = Vector2(0, 2)
	return s


static func attach_hover_pop(ctrl: Control, hover_scale := 1.04) -> void:
	ctrl.resized.connect(func():
		ctrl.pivot_offset = ctrl.size * 0.5
	)
	ctrl.mouse_entered.connect(func():
		ctrl.pivot_offset = ctrl.size * 0.5
		var tw := ctrl.create_tween()
		tw.tween_property(ctrl, "scale", Vector2(hover_scale, hover_scale), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	ctrl.mouse_exited.connect(func():
		var tw := ctrl.create_tween()
		tw.tween_property(ctrl, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
