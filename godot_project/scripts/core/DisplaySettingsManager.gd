extends RefCounted
class_name DisplaySettingsManager

# Single-Responsibility Display Mode (Fullscreen / Windowed) & Resolution Controller:
# - Manages native desktop Fullscreen vs centered Windowed resolution presets
# - Persists cleanly under `[display]` in `user://settings.cfg`
# - Strictly skips DisplayServer mutations during `--qa-capture` so automated Vulkan QA
#   always captures native 1920x1080 borderless frames
# - Provides crisp supersampled editorial turquoise/charcoal fullscreen icons

const PRESET_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const CFG_PATH := "user://settings.cfg"

var is_fullscreen := false
var window_size := Vector2i(1280, 720)
var qa_mode := false
var on_changed: Callable = Callable()

static var _icon_enter_tex: ImageTexture = null
static var _icon_exit_tex: ImageTexture = null


func _init(p_on_changed: Callable = Callable()) -> void:
	on_changed = p_on_changed
	qa_mode = ("--qa-capture" in OS.get_cmdline_user_args()) or ("--demo-record" in OS.get_cmdline_user_args())


func get_available_resolutions() -> Array[Vector2i]:
	var scr := DisplayServer.window_get_current_screen()
	var scr_sz := DisplayServer.screen_get_size(scr)
	var out: Array[Vector2i] = []
	for r in PRESET_RESOLUTIONS:
		if scr_sz.x <= 0 or (r.x <= scr_sz.x and r.y <= scr_sz.y):
			out.append(r)
	if scr_sz.x >= 800 and scr_sz.y >= 450 and not (scr_sz in out):
		out.append(scr_sz)
	if out.is_empty():
		out.append(Vector2i(1280, 720))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var pa := a.x * a.y
		var pb := b.x * b.y
		return pa < pb if pa != pb else a.x < b.x
	)
	return out


func get_resolution_label() -> String:
	return "%d × %d" % [window_size.x, window_size.y]


func get_mode_label() -> String:
	return "Fullscreen" if is_fullscreen else "Windowed"


func load_and_apply() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		is_fullscreen = bool(cfg.get_value("display", "fullscreen", false))
		var w := int(cfg.get_value("display", "width", 1280))
		var h := int(cfg.get_value("display", "height", 720))
		if w >= 800 and h >= 450:
			window_size = Vector2i(w, h)
	if not qa_mode:
		apply(false)
	elif on_changed.is_valid():
		on_changed.call()


func save() -> void:
	if qa_mode:
		return
	var cfg := ConfigFile.new()
	cfg.load(CFG_PATH)
	cfg.set_value("display", "fullscreen", is_fullscreen)
	cfg.set_value("display", "width", window_size.x)
	cfg.set_value("display", "height", window_size.y)
	cfg.save(CFG_PATH)


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen)


func set_fullscreen(enable: bool) -> void:
	is_fullscreen = enable
	apply(true)


func cycle_resolution(step := 1) -> void:
	var avail := get_available_resolutions()
	if avail.is_empty():
		return
	var idx := -1
	for i in range(avail.size()):
		if avail[i] == window_size:
			idx = i
			break
	if idx < 0:
		var cur_area := window_size.x * window_size.y
		var best_i := 0
		var best_d := 999999999
		for i in range(avail.size()):
			var d := absi(avail[i].x * avail[i].y - cur_area)
			if d < best_d:
				best_d = d
				best_i = i
		idx = best_i
	var next_idx := posmod(idx + step, avail.size())
	window_size = avail[next_idx]
	if is_fullscreen:
		is_fullscreen = false
	apply(true)


func set_resolution(new_size: Vector2i) -> void:
	window_size = Vector2i(maxi(800, new_size.x), maxi(450, new_size.y))
	if is_fullscreen:
		is_fullscreen = false
	apply(true)


func apply(persist := true) -> void:
	if not qa_mode:
		if is_fullscreen:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			_apply_windowed_bounds()
			Callable(self, "_apply_windowed_bounds").call_deferred()
	if persist:
		save()
	if on_changed.is_valid():
		on_changed.call()


func _apply_windowed_bounds() -> void:
	if qa_mode or is_fullscreen:
		return
	var scr := DisplayServer.window_get_current_screen()
	var scr_sz := DisplayServer.screen_get_size(scr)
	var target := window_size
	if scr_sz.x > 0 and scr_sz.y > 0:
		target.x = mini(target.x, scr_sz.x)
		target.y = mini(target.y, scr_sz.y)
	DisplayServer.window_set_size(target)
	var usable := DisplayServer.screen_get_usable_rect(scr)
	if usable.size.x > 0 and usable.size.y > 0:
		var cx := usable.position.x + int(round((usable.size.x - target.x) * 0.5))
		var cy := usable.position.y + int(round((usable.size.y - target.y) * 0.5))
		cy = maxi(cy, usable.position.y + (32 if target.y < usable.size.y - 36 else 0))
		DisplayServer.window_set_position(Vector2i(cx, cy))


func sync_from_window() -> bool:
	if qa_mode:
		return false
	var mode := DisplayServer.window_get_mode()
	var actual_fs := (mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	if actual_fs != is_fullscreen:
		is_fullscreen = actual_fs
		if on_changed.is_valid():
			on_changed.call()
		return true
	return false


static func get_fullscreen_icon(exit_mode: bool) -> ImageTexture:
	if exit_mode:
		if _icon_exit_tex == null:
			_icon_exit_tex = _build_editorial_fullscreen_icon(true)
		return _icon_exit_tex
	if _icon_enter_tex == null:
		_icon_enter_tex = _build_editorial_fullscreen_icon(false)
	return _icon_enter_tex


static func _build_editorial_fullscreen_icon(exit_mode: bool) -> ImageTexture:
	# 2x supersampled 128x128 -> Lanczos 64x64 retro-futuristic turquoise/ochre 4-corner frame icon
	# with warm charcoal fountain-pen ink outline matching AdventureUI!
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var segs: Array[Rect2i] = []
	if not exit_mode:
		var m := 16
		var arm := 34
		var th := 13
		segs = [
			Rect2i(m, m, arm, th), Rect2i(m, m, th, arm),
			Rect2i(s - m - arm, m, arm, th), Rect2i(s - m - th, m, th, arm),
			Rect2i(m, s - m - th, arm, th), Rect2i(m, s - m - arm, th, arm),
			Rect2i(s - m - arm, s - m - th, arm, th), Rect2i(s - m - th, s - m - arm, th, arm),
		]
	else:
		var c := 46
		var arm := 30
		var th := 13
		segs = [
			Rect2i(c - arm, c - th, arm, th), Rect2i(c - th, c - arm, th, arm),
			Rect2i(s - c, c - th, arm, th), Rect2i(s - c, c - arm, th, arm),
			Rect2i(c - arm, s - c, arm, th), Rect2i(c - th, s - c, th, arm),
			Rect2i(s - c, s - c, arm, th), Rect2i(s - c, s - c, th, arm),
		]

	var ink := Color(0.17, 0.16, 0.15, 0.98)
	var pad := 4
	for r in segs:
		var er := Rect2i(r.position.x - pad, r.position.y - pad, r.size.x + pad * 2, r.size.y + pad * 2)
		for py in range(maxi(0, er.position.y), mini(s, er.position.y + er.size.y)):
			for px in range(maxi(0, er.position.x), mini(s, er.position.x + er.size.x)):
				img.set_pixel(px, py, ink)

	for r in segs:
		for py in range(maxi(0, r.position.y), mini(s, r.position.y + r.size.y)):
			var t := float(py) / float(s - 1)
			var base_col := Color(0.40, 0.70, 0.69, 1.0).lerp(Color(0.23, 0.54, 0.55, 1.0), t)
			var is_top_hl := (py - r.position.y <= 2)
			var col := base_col.lightened(0.24) if is_top_hl else base_col
			for px in range(maxi(0, r.position.x), mini(s, r.position.x + r.size.x)):
				img.set_pixel(px, py, col)

	img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)
