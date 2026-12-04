extends Control
class_name DialogueChoices

# Modernized Dual-Mode Editorial Dual-Mode Dialogue Choices UI!
# Replaces the screen-blocking choice scroll with two user-selectable balloon-native styles
# (toggled live in Settings & persisted in user://settings.cfg):
#   1. "thought_cloud" — Orbiting Thought-Bubble Cloud ("Brainstorm Halo"):
#        Compact parchment thought pills arc on the open side beside the protagonist with trailing
#        thought-dots to his temple; hovering swells a bubble to reveal his full witty line!
#   2. "draft_balloon" — In-Balloon "Draft & Switch" Thought Ribbon:
#        A single dashed/hatched-outline thought bubble (NO pointed speech tip!) floats above
#        the protagonist showing the full previewed line, with compact brass pill tabs clipped beneath
#        plus instant mouse-wheel & arrow-key cycling; clicking the thought bubble commits & speaks!

signal choice_selected(idx: int, choice: Dictionary)
signal choice_hovered(idx: int)

const PARCH_TOP := Color(1.00, 0.985, 0.945, 0.96)
const PARCH_BOT := Color(0.955, 0.915, 0.815, 0.96)
const DRAFT_TOP := Color(1.00, 0.99, 0.955, 0.92)
const DRAFT_BOT := Color(0.95, 0.915, 0.835, 0.92)
const EXIT_TOP := Color(0.93, 0.895, 0.805, 0.90)
const EXIT_BOT := Color(0.87, 0.825, 0.72, 0.90)
const INK := Color(0.173, 0.161, 0.149, 1.0)
const INK_SOFT := Color(0.353, 0.431, 0.510, 0.92)
const BRASS := Color(0.227, 0.537, 0.549, 0.88)
const BRASS_DIM := Color(0.400, 0.702, 0.690, 0.58)
const CRIMSON := Color(0.847, 0.353, 0.247, 1.0)
const CRIMSON_FILL := Color(0.227, 0.537, 0.549, 0.96)
const DARK_LEATHER := Color(0.165, 0.375, 0.405, 0.95)
const CREAM_TEXT := Color(0.98, 0.92, 0.78, 1.0)
const GOLD_TEXT := Color(1.00, 0.89, 0.56, 1.0)
const BODY_TEXT := Color(0.173, 0.161, 0.149, 1.0)

const BODY_FONT_SIZE := 21
const HOOK_FONT_SIZE := 19
const TAB_FONT_SIZE := 15
const TAG_FONT_SIZE := 13

var mode := "thought_cloud"  # "thought_cloud" | "draft_balloon"
var choices: Array = []
var selected_idx := 0
var hovered_idx := -1
var hovered_bubble := false

var _actor_mouth := Vector2(540.0, 560.0)
var _actor_head := Rect2(460.0, 480.0, 140.0, 150.0)
var _obstacles: Array = []

var _open_t := 0.0
var _open_tween: Tween
var _clock := 0.0
var _tex_quill: Texture2D

# Computed layout geometry (recomputed cleanly on show / hover / selection / anchor update)
var _cloud_items: Array = []       # Pre-measured per-choice compact & expanded sizes + TextParagraphs
var _cloud_rects: Array = []       # Live continuously morphed Array[Rect2] per choice
var _cloud_slot_cy: Array = []     # Stable reference vertical centers for smooth cursor proximity blending
var _cloud_side := 1               # +1 right of the protagonist, -1 left of the protagonist
var _cloud_base_x := 640.0
var _cloud_base_top_y := 220.0
var _cloud_expand: Array = []      # Live damped expansion weight [0..1] per bubble
var _cloud_targets: Array = []     # Target continuous expansion weight [0..1] per bubble
var _cloud_dot_anchor := Vector2.ZERO
var _last_mouse_pos := Vector2(-9999.0, -9999.0)
var _mouse_in_cloud := false

var _draft_rect := Rect2(380.0, 220.0, 540.0, 148.0)
var _draft_tp: TextParagraph = null
var _draft_body_h := 30.0
var _tab_rects: Array = []         # Array[Rect2] per choice tab in draft_balloon mode
var _scroll_badge_rect := Rect2()


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1920.0, 1080.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_tex_quill = AdventureUI.load_ui_tex("res://assets/ui_icons/icon_quill.png")


func show_choices(p_choices: Array, actor_anchor: Dictionary, obstacles: Array, p_mode := "thought_cloud", snap := false) -> void:
	choices = p_choices.duplicate(true)
	mode = p_mode if p_mode in ["thought_cloud", "draft_balloon"] else "thought_cloud"
	_obstacles = obstacles
	selected_idx = 0
	hovered_idx = 0 if mode == "thought_cloud" else -1
	hovered_bubble = false

	_apply_anchor_dict(actor_anchor)
	_mouse_in_cloud = false
	_cloud_expand.clear()
	_cloud_targets.clear()
	for i in range(choices.size()):
		var init_w := 1.0 if (mode == "thought_cloud" and i == 0) else 0.0
		_cloud_expand.append(init_w)
		_cloud_targets.append(init_w)

	_prepare_cloud_items()
	_rebuild_layout()
	if not _cloud_rects.is_empty():
		var r0: Rect2 = _cloud_rects[0]
		_cloud_dot_anchor = Vector2(r0.position.x - 6.0 if _cloud_side == 1 else r0.end.x + 6.0, r0.get_center().y)
	visible = true

	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()
	if snap:
		_open_t = 1.0
	else:
		_open_t = 0.0
		_open_tween = create_tween()
		_open_tween.tween_method(func(v: float):
			_open_t = v
			queue_redraw()
		, 0.0, 1.0, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func hide_choices() -> void:
	visible = false
	choices.clear()
	hovered_idx = -1
	hovered_bubble = false
	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()


func set_mode_live(p_mode: String, snap := true) -> void:
	var nm := p_mode if p_mode in ["thought_cloud", "draft_balloon"] else "thought_cloud"
	if nm == mode:
		return
	mode = nm
	if visible and not choices.is_empty():
		hovered_idx = selected_idx if mode == "thought_cloud" else -1
		_mouse_in_cloud = false
		_cloud_expand.clear()
		_cloud_targets.clear()
		for i in range(choices.size()):
			var init_w := 1.0 if (mode == "thought_cloud" and i == selected_idx) else 0.0
			_cloud_expand.append(init_w)
			_cloud_targets.append(init_w)
		_prepare_cloud_items()
		_rebuild_layout()
		if snap:
			_open_t = 1.0
		queue_redraw()


func set_qa_preview_state(p_mode: String, p_selected := 0) -> void:
	mode = p_mode if p_mode in ["thought_cloud", "draft_balloon"] else "thought_cloud"
	selected_idx = clampi(p_selected, 0, max(0, choices.size() - 1))
	hovered_idx = selected_idx if mode == "thought_cloud" else -1
	_mouse_in_cloud = false
	_cloud_expand.clear()
	_cloud_targets.clear()
	for i in range(choices.size()):
		var init_w := 1.0 if (mode == "thought_cloud" and i == selected_idx) else 0.0
		_cloud_expand.append(init_w)
		_cloud_targets.append(init_w)
	_open_t = 1.0
	_prepare_cloud_items()
	_rebuild_layout()
	if selected_idx < _cloud_rects.size():
		var rs: Rect2 = _cloud_rects[selected_idx]
		_cloud_dot_anchor = Vector2(rs.position.x - 6.0 if _cloud_side == 1 else rs.end.x + 6.0, rs.get_center().y)
	queue_redraw()


func update_anchor(actor_anchor: Dictionary, obstacles: Array) -> void:
	if not visible:
		return
	var prev := _actor_mouth
	_apply_anchor_dict(actor_anchor)
	if not obstacles.is_empty():
		_obstacles = obstacles
	if prev.distance_to(_actor_mouth) > 12.0:
		_prepare_cloud_items()
		_rebuild_layout()
		queue_redraw()


func _apply_anchor_dict(actor_anchor: Dictionary) -> void:
	if actor_anchor.has("mouth"):
		_actor_mouth = actor_anchor["mouth"]
	if actor_anchor.has("speaker_head_rect"):
		_actor_head = actor_anchor["speaker_head_rect"]
	elif actor_anchor.has("head_rect"):
		_actor_head = actor_anchor["head_rect"]


func _process(delta: float) -> void:
	if not visible:
		return
	var dt := minf(0.05, delta)
	_clock += dt
	var changed := false
	if mode == "thought_cloud" and _cloud_expand.size() == choices.size():
		if _cloud_targets.size() != choices.size():
			_set_discrete_cloud_target(selected_idx)
		var damp := 1.0 - exp(-12.5 * dt)
		for i in range(choices.size()):
			var tgt := float(_cloud_targets[i])
			var cur := float(_cloud_expand[i])
			if absf(cur - tgt) > 0.0015:
				_cloud_expand[i] = lerpf(cur, tgt, damp)
				changed = true
			elif cur != tgt:
				_cloud_expand[i] = tgt
				changed = true
	if changed:
		_rebuild_layout()
	# Smoothly glide the trailing thought-dots centroid along with the morphing bubbles!
	if mode == "thought_cloud" and not _cloud_rects.is_empty():
		var w_sum := 0.0
		var y_acc := 0.0
		var x_acc := 0.0
		for i in range(_cloud_rects.size()):
			var w := maxf(0.0, float(_cloud_expand[i]))
			if w > 0.001:
				var r: Rect2 = _cloud_rects[i]
				var ex := (r.position.x - 6.0) if _cloud_side == 1 else (r.end.x + 6.0)
				x_acc += ex * w
				y_acc += r.get_center().y * w
				w_sum += w
		if w_sum > 0.01:
			var tgt_dot := Vector2(x_acc / w_sum, y_acc / w_sum)
			if _cloud_dot_anchor == Vector2.ZERO:
				_cloud_dot_anchor = tgt_dot
			else:
				_cloud_dot_anchor = _cloud_dot_anchor.lerp(tgt_dot, 1.0 - exp(-16.0 * dt))
	queue_redraw()


func _set_discrete_cloud_target(idx: int) -> void:
	_cloud_targets.clear()
	for i in range(choices.size()):
		_cloud_targets.append(1.0 if i == idx else 0.0)


func _update_cloud_proximity_targets(mp: Vector2) -> int:
	if _cloud_slot_cy.is_empty() or _cloud_rects.is_empty():
		return -1
	var min_x := INF
	var max_x := -INF
	for r in _cloud_rects:
		min_x = minf(min_x, (r as Rect2).position.x)
		max_x = maxf(max_x, (r as Rect2).end.x)
	var min_y := float(_cloud_slot_cy[0]) - 64.0
	var max_y := float(_cloud_slot_cy[_cloud_slot_cy.size() - 1]) + 64.0
	var in_band := (mp.x >= min_x - 36.0 and mp.x <= max_x + 36.0 and mp.y >= min_y and mp.y <= max_y)
	_mouse_in_cloud = in_band
	if not in_band:
		_set_discrete_cloud_target(selected_idx)
		return -1

	# Continuous macOS-Dock-style vertical proximity blend between adjacent thought slots:
	# as the pointer moves from bubble k toward bubble k+1, bubble k smoothly shrinks (1 -> 0)
	# while bubble k+1 simultaneously expands (0 -> 1), keeping total stack height rock-steady!
	var n := _cloud_slot_cy.size()
	_cloud_targets.resize(n)
	for i in range(n):
		_cloud_targets[i] = 0.0

	var dom_idx := 0
	if n == 1 or mp.y <= float(_cloud_slot_cy[0]):
		_cloud_targets[0] = 1.0
		dom_idx = 0
	elif mp.y >= float(_cloud_slot_cy[n - 1]):
		_cloud_targets[n - 1] = 1.0
		dom_idx = n - 1
	else:
		for k in range(n - 1):
			var y0 := float(_cloud_slot_cy[k])
			var y1 := float(_cloud_slot_cy[k + 1])
			if mp.y >= y0 and mp.y <= y1:
				var raw_u := clampf((mp.y - y0) / maxf(1.0, y1 - y0), 0.0, 1.0)
				# Gentle center deadzone (~14%) so resting near a bubble's center keeps it 100% full & steady
				var u := clampf((raw_u - 0.14) / 0.72, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				_cloud_targets[k] = 1.0 - s
				_cloud_targets[k + 1] = s
				dom_idx = k if s < 0.5 else (k + 1)
				break
	return dom_idx


func _short_hook_for(c: Dictionary, idx: int) -> String:
	var h := str(c.get("hook", "")).strip_edges()
	if h != "":
		return h
	var full := str(c.get("text", "")).strip_edges()
	if full.length() <= 30:
		return full
	var words := full.split(" ", false)
	var out := ""
	for w in words:
		if (out + " " + w).strip_edges().length() > 26:
			break
		out = (out + " " + w).strip_edges()
	return (out + "…") if out != "" else ("Option %d" % (idx + 1))


func _short_tab_for(c: Dictionary, idx: int) -> String:
	var t := str(c.get("tag", "")).strip_edges()
	if t != "":
		return t
	var hook := _short_hook_for(c, idx)
	if hook.length() <= 14:
		return hook
	var words := hook.split(" ", false)
	if words.size() >= 2 and (words[0].length() + words[1].length() + 1) <= 14:
		return words[0] + " " + words[1]
	return words[0].substr(0, 13) if not words.is_empty() else ("#%d" % (idx + 1))


func _is_exit_choice(c: Dictionary, idx: int) -> bool:
	if c.has("is_exit"):
		return bool(c["is_exit"])
	var low := str(c.get("text", "")).to_lower()
	return (idx == choices.size() - 1) and (low.find("see you") != -1 or low.find("bye") != -1 or low.find("back to") != -1 or low.find("never mind") != -1 or low.find("leave") != -1)


func _rect_overlap_area(a: Rect2, b: Rect2) -> float:
	if not a.intersects(b):
		return 0.0
	var inter := a.intersection(b)
	return inter.size.x * inter.size.y


func _make_tp(text: String, max_w: float, fsz: int, align := HORIZONTAL_ALIGNMENT_CENTER) -> TextParagraph:
	var font := ThemeDB.fallback_font
	var tp := TextParagraph.new()
	tp.width = max_w
	tp.alignment = align
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	tp.add_string(text, font, fsz)
	var mlw := 0.0
	for li in range(tp.get_line_count()):
		mlw = maxf(mlw, tp.get_line_size(li).x)
	tp.width = maxf(120.0, mlw + 10.0)
	return tp


func _score_rect_obstacles(r: Rect2) -> float:
	var score := 0.0
	if r.position.x < 18.0 or r.end.x > 1902.0 or r.position.y < 14.0 or r.end.y > 1020.0:
		score += 220000.0
	for obs in _obstacles:
		var okind := str(obs.get("kind", ""))
		if okind == "speaker_head":
			continue
		var orect: Rect2 = obs["rect"]
		# Reserve a generous 24px breathing margin around every character's head/scalp!
		if okind == "head":
			orect = orect.grow(24.0)
		var ov := _rect_overlap_area(r, orect)
		if ov <= 0.0:
			continue
		if okind == "head":
			score += 240000.0 + ov * 65.0
		elif okind == "hud":
			score += 180000.0 + ov * 40.0
		elif okind == "body":
			score += 14000.0 + ov * 6.0
	return score


func _rebuild_layout() -> void:
	if choices.is_empty():
		return
	if mode == "thought_cloud":
		_layout_thought_cloud()
	else:
		_layout_draft_balloon()


func _prepare_cloud_items() -> void:
	_cloud_items.clear()
	_cloud_slot_cy.clear()
	if choices.is_empty():
		return

	# Decide once which side of the protagonist has cleaner open real estate (right vs left), avoiding NPC heads & HUD!
	var test_right := Rect2(_actor_head.end.x + 76.0, maxf(135.0, _actor_head.position.y - 110.0), 470.0, 390.0)
	var test_left := Rect2(_actor_head.position.x - 76.0 - 470.0, maxf(135.0, _actor_head.position.y - 110.0), 470.0, 390.0)
	var sr := _score_rect_obstacles(test_right)
	var sl := _score_rect_obstacles(test_left)
	_cloud_side = 1 if sr <= sl else -1

	if _cloud_side == 1:
		_cloud_base_x = clampf(_actor_head.end.x + 86.0, 26.0, 1920.0 - 540.0)
	else:
		_cloud_base_x = clampf(_actor_head.position.x - 86.0, 540.0, 1894.0)

	# Pre-measure BOTH compact & expanded sizes + TextParagraphs ONCE so morphing is 100% continuous & zero-alloc!
	var gap_y := 14.0 if choices.size() >= 4 else 16.0
	var max_extra_h := 0.0
	var compact_sum_h := 0.0
	for i in range(choices.size()):
		var c: Dictionary = choices[i]
		var is_exit := _is_exit_choice(c, i)
		var hook_txt := "%d.  %s" % [i + 1, _short_hook_for(c, i)]
		var fsz := 17 if is_exit else HOOK_FONT_SIZE
		var c_tp := _make_tp(hook_txt, 290.0, fsz)
		var c_bw := clampf(c_tp.width + 54.0, 210.0 if is_exit else 245.0, 345.0)
		var c_bh := maxf(50.0 if is_exit else 58.0, c_tp.get_size().y + (24.0 if is_exit else 28.0))

		var full_txt := "“%s”" % str(c.get("text", ""))
		var e_tp := _make_tp(full_txt, 410.0, BODY_FONT_SIZE)
		var e_bw := clampf(e_tp.width + 92.0, 390.0, 520.0)
		var e_bh := maxf(88.0, e_tp.get_size().y + 52.0)

		compact_sum_h += c_bh
		max_extra_h = maxf(max_extra_h, e_bh - c_bh)
		_cloud_items.append({
			"is_exit": is_exit,
			"c_sz": Vector2(c_bw, c_bh),
			"e_sz": Vector2(e_bw, e_bh),
			"c_tp": c_tp,
			"e_tp": e_tp,
		})

	# Lock ONE rock-steady top_y using the worst-case expanded stack height so bubbles NEVER jump out from under your mouse!
	var worst_h := compact_sum_h + max_extra_h + gap_y * maxf(0.0, float(choices.size() - 1))
	var pref_y := clampf(_actor_head.get_center().y - worst_h * 0.56, 92.0, 995.0 - worst_h)
	var best_top_y := pref_y
	var best_score := INF
	var cand_ys := [pref_y, 132.0, 112.0, 92.0, 74.0, clampf(_actor_head.position.y - 110.0, 74.0, 995.0 - worst_h), clampf(_actor_head.position.y - 20.0, 74.0, 995.0 - worst_h)]
	for cand_y in cand_ys:
		var group_w := 515.0
		var gx := _cloud_base_x if _cloud_side == 1 else (_cloud_base_x - group_w)
		var sc := _score_rect_obstacles(Rect2(gx, cand_y, group_w, worst_h)) + absf(cand_y - pref_y) * 1.4
		if sc < best_score:
			best_score = sc
			best_top_y = cand_y
	_cloud_base_top_y = best_top_y

	# Stable reference vertical centers (uniformly spaced inside the steady stack) for glitch-free mouse proximity!
	var ref_y := _cloud_base_top_y
	var avg_boost := max_extra_h / maxf(1.0, float(choices.size()))
	for i in range(_cloud_items.size()):
		var h_i: float = (_cloud_items[i]["c_sz"] as Vector2).y + avg_boost
		_cloud_slot_cy.append(ref_y + h_i * 0.5)
		ref_y += h_i + gap_y


func _layout_thought_cloud() -> void:
	if _cloud_items.size() != choices.size():
		_prepare_cloud_items()
	_cloud_rects.clear()
	if _cloud_items.is_empty():
		return

	var gap_y := 14.0 if choices.size() >= 4 else 16.0
	var cy := _cloud_base_top_y
	for i in range(_cloud_items.size()):
		var it: Dictionary = _cloud_items[i]
		var exp_t := clampf(float(_cloud_expand[i]) if i < _cloud_expand.size() else 0.0, 0.0, 1.0)
		var sz: Vector2 = (it["c_sz"] as Vector2).lerp(it["e_sz"] as Vector2, exp_t)
		var mid_f := float(i) - float(choices.size() - 1) * 0.5
		var arc_shift := (1.0 - minf(1.0, absf(mid_f) * 0.55)) * 22.0 + exp_t * 6.0
		var rx: float
		if _cloud_side == 1:
			rx = clampf(_cloud_base_x + arc_shift, 24.0, 1896.0 - sz.x)
		else:
			rx = clampf(_cloud_base_x - arc_shift - sz.x, 24.0, 1896.0 - sz.x)
		_cloud_rects.append(Rect2(Vector2(rx, cy), sz))
		cy += sz.y + gap_y


func _layout_draft_balloon() -> void:
	selected_idx = clampi(selected_idx, 0, max(0, choices.size() - 1))
	var c: Dictionary = choices[selected_idx]
	var full_txt := "“%s”" % str(c.get("text", ""))
	var tp := _make_tp(full_txt, 510.0, BODY_FONT_SIZE)
	_draft_tp = tp
	_draft_body_h = tp.get_size().y

	var bw := clampf(tp.width + 72.0, 390.0, 590.0)
	var bh := maxf(104.0, _draft_body_h + 62.0)

	# Compute compact bottom tab strip dimensions first so obstacle check clears BOTH bubble AND tabs!
	var font := ThemeDB.fallback_font
	var tab_ws: Array = []
	var tabs_total_w := 0.0
	for i in range(choices.size()):
		var tlbl := "%d. %s" % [i + 1, _short_tab_for(choices[i], i)]
		var tw := font.get_string_size(tlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, TAB_FONT_SIZE).x + 28.0
		tab_ws.append(tw)
		tabs_total_w += tw + 9.0
	var scroll_w := 82.0
	tabs_total_w += scroll_w
	bw = maxf(bw, minf(680.0, tabs_total_w + 18.0))

	var tab_h := 36.0
	var total_h := bh + 12.0 + tab_h
	var sp_top := _actor_head.position.y

	# Evaluate clean candidates above the protagonist (leaving 44px air gap for subtle thought dots, zero HUD/head hits!)
	var ideal_y := clampf(sp_top - 48.0 - total_h, 126.0, 880.0 - total_h)
	var cand_ys := [ideal_y, clampf(sp_top - 34.0 - total_h, 126.0, 880.0 - total_h), 128.0]
	var cand_xs := [
		clampf(_actor_mouth.x - bw * 0.5, 24.0, 1896.0 - bw),
		clampf(_actor_mouth.x - bw * 0.30, 24.0, 1896.0 - bw),
		clampf(_actor_mouth.x - bw * 0.70, 24.0, 1896.0 - bw),
		clampf(534.0, 24.0, 1896.0 - bw),
		clampf(_actor_head.end.x + 48.0, 24.0, 1896.0 - bw),
		clampf(_actor_head.position.x - 48.0 - bw, 24.0, 1896.0 - bw),
	]

	var best_pos := Vector2(cand_xs[0], ideal_y)
	var best_sc := INF
	for cy in cand_ys:
		for cx in cand_xs:
			var full_r := Rect2(Vector2(cx, cy), Vector2(bw, total_h))
			var sc := _score_rect_obstacles(full_r)
			if full_r.end.y > sp_top - 16.0 and full_r.position.x < _actor_head.end.x and full_r.end.x > _actor_head.position.x:
				sc += 180000.0
			sc += absf((cx + bw * 0.5) - _actor_mouth.x) * 0.55 + absf(cy - ideal_y) * 2.0
			if sc < best_sc:
				best_sc = sc
				best_pos = Vector2(cx, cy)

	_draft_rect = Rect2(best_pos, Vector2(bw, bh))

	# Lay out compact brass pill tabs neatly centered along the bottom lip of the thought bubble!
	_tab_rects.clear()
	var ty := _draft_rect.end.y + 11.0
	var tx := _draft_rect.get_center().x - tabs_total_w * 0.5
	tx = clampf(tx, 22.0, 1898.0 - tabs_total_w)
	for i in range(choices.size()):
		var tw: float = float(tab_ws[i])
		_tab_rects.append(Rect2(Vector2(tx, ty), Vector2(tw, tab_h)))
		tx += tw + 9.0
	_scroll_badge_rect = Rect2(Vector2(tx, ty + 3.0), Vector2(scroll_w, tab_h - 6.0))


func _commit_choice(idx: int) -> void:
	if idx < 0 or idx >= choices.size():
		return
	var chosen: Dictionary = choices[idx]
	hide_choices()
	choice_selected.emit(idx, chosen)


func _gui_input(event: InputEvent) -> void:
	if not visible or choices.is_empty():
		return

	if event is InputEventMouseMotion:
		var mp: Vector2 = event.position
		_last_mouse_pos = mp
		var hit_any := false
		if mode == "thought_cloud":
			var dom_idx := _update_cloud_proximity_targets(mp)
			var exact_hit := -1
			for i in range(_cloud_rects.size()):
				if (_cloud_rects[i] as Rect2).has_point(mp):
					exact_hit = i
					hit_any = true
					break
			var new_hov := exact_hit if exact_hit >= 0 else dom_idx
			if new_hov != hovered_idx:
				hovered_idx = new_hov
				if new_hov >= 0:
					selected_idx = new_hov
					choice_hovered.emit(new_hov)
			queue_redraw()
		else:
			hovered_bubble = _draft_rect.has_point(mp)
			hit_any = hovered_bubble
			var tab_hov := -1
			for i in range(_tab_rects.size()):
				if (_tab_rects[i] as Rect2).has_point(mp):
					tab_hov = i
					hit_any = true
					break
			if tab_hov >= 0 and tab_hov != selected_idx:
				selected_idx = tab_hov
				choice_hovered.emit(tab_hov)
				_rebuild_layout()
				queue_redraw()
			elif tab_hov != hovered_idx:
				hovered_idx = tab_hov
				queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hit_any else Control.CURSOR_ARROW
		accept_event()

	elif event is InputEventMouseButton and event.pressed:
		var mp: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			selected_idx = posmod(selected_idx - 1, choices.size())
			choice_hovered.emit(selected_idx)
			if mode == "thought_cloud":
				_mouse_in_cloud = false
				hovered_idx = selected_idx
				_set_discrete_cloud_target(selected_idx)
			else:
				_rebuild_layout()
			queue_redraw()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			selected_idx = posmod(selected_idx + 1, choices.size())
			choice_hovered.emit(selected_idx)
			if mode == "thought_cloud":
				_mouse_in_cloud = false
				hovered_idx = selected_idx
				_set_discrete_cloud_target(selected_idx)
			else:
				_rebuild_layout()
			queue_redraw()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if mode == "thought_cloud":
				for i in range(_cloud_rects.size()):
					if (_cloud_rects[i] as Rect2).has_point(mp):
						_commit_choice(i)
						accept_event()
						return
			else:
				if _draft_rect.has_point(mp):
					_commit_choice(selected_idx)
					accept_event()
					return
				for i in range(_tab_rects.size()):
					if (_tab_rects[i] as Rect2).has_point(mp):
						if i == selected_idx:
							_commit_choice(i)
						else:
							selected_idx = i
							choice_hovered.emit(i)
							_rebuild_layout()
							queue_redraw()
						accept_event()
						return
			accept_event()


func handle_key_input(keycode: int) -> bool:
	if not visible or choices.is_empty():
		return false
	if keycode >= KEY_1 and keycode <= KEY_9:
		var idx := keycode - KEY_1
		if idx < choices.size():
			_commit_choice(idx)
			return true
	if keycode == KEY_LEFT or keycode == KEY_UP or keycode == KEY_W or keycode == KEY_A:
		selected_idx = posmod(selected_idx - 1, choices.size())
		choice_hovered.emit(selected_idx)
		if mode == "thought_cloud":
			_mouse_in_cloud = false
			hovered_idx = selected_idx
			_set_discrete_cloud_target(selected_idx)
		else:
			_rebuild_layout()
		queue_redraw()
		return true
	elif keycode == KEY_RIGHT or keycode == KEY_DOWN or keycode == KEY_S or keycode == KEY_D:
		selected_idx = posmod(selected_idx + 1, choices.size())
		choice_hovered.emit(selected_idx)
		if mode == "thought_cloud":
			_mouse_in_cloud = false
			hovered_idx = selected_idx
			_set_discrete_cloud_target(selected_idx)
		else:
			_rebuild_layout()
		queue_redraw()
		return true
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == KEY_SPACE:
		_commit_choice(selected_idx)
		return true
	return false


# --- VECTOR HAND-PAINTED RENDERING HELPERS ---

func _build_rounded_poly(r: Rect2, rad: float, segs := 12) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rr := minf(rad, minf(r.size.x * 0.45, r.size.y * 0.45))
	var corners := [
		[Vector2(r.end.x - rr, r.position.y + rr), -PI * 0.5, 0.0],
		[Vector2(r.end.x - rr, r.end.y - rr), 0.0, PI * 0.5],
		[Vector2(r.position.x + rr, r.end.y - rr), PI * 0.5, PI],
		[Vector2(r.position.x + rr, r.position.y + rr), PI, PI * 1.5],
	]
	for c in corners:
		var cc: Vector2 = c[0]
		var a0: float = c[1]
		var a1: float = c[2]
		for i in range(segs + 1):
			var a := lerpf(a0, a1, float(i) / float(segs))
			pts.append(cc + Vector2(cos(a) * rr, sin(a) * rr))
	return pts


func _vertex_grad(pts: PackedVector2Array, top_col: Color, bot_col: Color, y0: float, y1: float) -> PackedColorArray:
	var cols := PackedColorArray()
	var span := maxf(1.0, y1 - y0)
	for p in pts:
		var t := clampf((p.y - y0) / span, 0.0, 1.0)
		cols.append(top_col.lerp(bot_col, t * t * (3.0 - 2.0 * t)))
	return cols


func _draw_dashed_poly(pts: PackedVector2Array, col: Color, width: float, dash_len := 14.0, gap_len := 9.0) -> void:
	if pts.size() < 2:
		return
	var closed := pts.duplicate()
	closed.append(pts[0])
	var accum := 0.0
	var cycle := dash_len + gap_len
	for i in range(closed.size() - 1):
		var a := closed[i]
		var b := closed[i + 1]
		var seg_len := a.distance_to(b)
		if seg_len < 0.1:
			continue
		var d := (b - a) / seg_len
		var pos := 0.0
		while pos < seg_len:
			var mod_p := fposmod(accum, cycle)
			if mod_p < dash_len:
				var take := minf(dash_len - mod_p, seg_len - pos)
				draw_line(a + d * pos, a + d * (pos + take), col, width, true)
				pos += take
				accum += take
			else:
				var skip := minf(cycle - mod_p, seg_len - pos)
				pos += skip
				accum += skip


func _draw_thought_dots(from_pt: Vector2, to_pt: Vector2, count: int, alpha: float) -> void:
	for i in range(count):
		var u := float(i + 1) / float(count + 1)
		var p := from_pt.lerp(to_pt, u)
		var r := lerpf(9.5, 4.5, float(i) / maxf(1.0, float(count - 1)))
		draw_circle(p + Vector2(2.0, 3.0), r + 1.0, Color(0.05, 0.025, 0.015, 0.28 * alpha))
		draw_circle(p, r, Color(PARCH_TOP.r, PARCH_TOP.g, PARCH_TOP.b, 0.94 * alpha))
		draw_arc(p, r, 0.0, TAU, 20, Color(INK_SOFT.r, INK_SOFT.g, INK_SOFT.b, alpha), 2.5, true)


func _draw_parchment_bubble(r: Rect2, rad: float, top_c: Color, bot_c: Color, out_c: Color, out_w: float, trim_c: Color, dashed: bool, glow_strength: float, alpha: float) -> void:
	var pts := _build_rounded_poly(r, rad, 12)
	if glow_strength > 0.01:
		var g_pts := _build_rounded_poly(r.grow(6.0 * glow_strength), rad + 5.0 * glow_strength, 10)
		draw_colored_polygon(g_pts, Color(0.95, 0.72, 0.24, 0.24 * glow_strength * alpha))

	# Soft warm sepia drop shadow
	for pass_i in range(2):
		var off := Vector2(4.0 + float(pass_i) * 3.0, 6.0 + float(pass_i) * 4.0)
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + off)
		draw_colored_polygon(sh, Color(0.05, 0.025, 0.015, (0.22 if pass_i == 0 else 0.10) * alpha))

	var tc := Color(top_c.r, top_c.g, top_c.b, top_c.a * alpha)
	var bc := Color(bot_c.r, bot_c.g, bot_c.b, bot_c.a * alpha)
	draw_polygon(pts, _vertex_grad(pts, tc, bc, r.position.y, r.end.y))

	var oc := Color(out_c.r, out_c.g, out_c.b, out_c.a * alpha)
	if dashed:
		_draw_dashed_poly(pts, oc, out_w, 15.0, 9.0)
		# Delicate hatched corner ticks inside thought bubble to emphasize "forming thought"
		if trim_c.a > 0.01:
			var ir := r.grow(-8.0)
			var ipts := _build_rounded_poly(ir, maxf(6.0, rad - 7.0), 10)
			_draw_dashed_poly(ipts, Color(trim_c.r, trim_c.g, trim_c.b, trim_c.a * alpha), 1.6, 8.0, 7.0)
	else:
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, oc, out_w, true)
		if trim_c.a > 0.01:
			var ir := r.grow(-7.0)
			var ipts := _build_rounded_poly(ir, maxf(6.0, rad - 6.0), 10)
			ipts.append(ipts[0])
			draw_polyline(ipts, Color(trim_c.r, trim_c.g, trim_c.b, trim_c.a * alpha), 1.5, true)


func _draw() -> void:
	if not visible or choices.is_empty():
		return
	var alpha := clampf(_open_t * 1.35, 0.0, 1.0)
	if mode == "thought_cloud":
		_draw_thought_cloud(alpha)
	else:
		_draw_draft_balloon(alpha)


func _draw_thought_cloud(alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var temple := Vector2(_actor_head.end.x + 6.0 if _cloud_side == 1 else _actor_head.position.x - 6.0, _actor_head.get_center().y - 10.0)

	# Trailing thought dots glide smoothly alongside the active/morphing bubble centroid!
	if _cloud_dot_anchor != Vector2.ZERO:
		_draw_thought_dots(_cloud_dot_anchor, temple, 3, alpha)

	for i in range(_cloud_rects.size()):
		if i >= _cloud_items.size():
			break
		var r: Rect2 = _cloud_rects[i]
		var it: Dictionary = _cloud_items[i]
		var is_exit: bool = bool(it["is_exit"])
		var exp_t := clampf(float(_cloud_expand[i]) if i < _cloud_expand.size() else 0.0, 0.0, 1.0)

		# Subtle organic floating drift
		var bob := sin(_clock * 2.2 + float(i) * 1.4) * 2.0
		var dr := Rect2(r.position + Vector2(0.0, bob), r.size)

		# Continuously morph colors, corner radius, border thickness, trim & warm glow from compact -> expanded!
		var base_top := EXIT_TOP if is_exit else PARCH_TOP
		var base_bot := EXIT_BOT if is_exit else PARCH_BOT
		var base_out := INK_SOFT if is_exit else INK
		var base_trim := Color(BRASS_DIM.r, BRASS_DIM.g, BRASS_DIM.b, 0.0) if is_exit else BRASS_DIM
		var tc := base_top.lerp(PARCH_TOP, exp_t)
		var bc := base_bot.lerp(PARCH_BOT, exp_t)
		var oc := base_out.lerp(CRIMSON, exp_t)
		var tr := base_trim.lerp(BRASS, exp_t)
		var out_w := lerpf(3.2 if is_exit else 3.8, 4.6, exp_t)
		var rad := lerpf(24.0, 32.0, exp_t)

		_draw_parchment_bubble(dr, rad, tc, bc, oc, out_w, tr, false, exp_t, alpha)

		# Complementary zero-blank cross-fade: compact hook stays 100% visible while the bubble grows
		# until the full quote actually fits without overflow, then hands off seamlessly (`compact_a + full_a == alpha`)!
		var e_tp: TextParagraph = it["e_tp"]
		var fit_x := clampf((dr.size.x - (e_tp.width + 58.0)) / 24.0, 0.0, 1.0)
		var fit_y := clampf((dr.size.y - (e_tp.get_size().y + 30.0)) / 18.0, 0.0, 1.0)
		var full_t := minf(fit_x, fit_y) * clampf((exp_t - 0.35) / 0.45, 0.0, 1.0)
		var compact_a := (1.0 - full_t) * alpha
		var full_a := full_t * alpha

		if compact_a > 0.02:
			var c_tp: TextParagraph = it["c_tp"]
			var cx := dr.get_center().x - c_tp.width * 0.5
			var cy := dr.get_center().y - c_tp.get_size().y * 0.5
			var c_col := INK_SOFT if is_exit else BODY_TEXT
			c_tp.draw(get_canvas_item(), Vector2(cx, cy), Color(c_col.r, c_col.g, c_col.b, compact_a))

		if full_a > 0.02:
			var text_x := dr.position.x + 24.0
			if _tex_quill != null:
				var q_sc := lerpf(0.75, 1.0, full_a / maxf(0.01, alpha))
				var q_sz := 36.0 * q_sc
				draw_texture_rect(_tex_quill, Rect2(dr.position + Vector2(18.0 + (36.0 - q_sz) * 0.5, dr.size.y * 0.5 - q_sz * 0.5), Vector2(q_sz, q_sz)), false, Color(1, 1, 1, full_a))
				text_x = dr.position.x + 62.0
			var hdr := "THOUGHT #%d  •  CLICK TO SAY" % (i + 1)
			draw_string(font, Vector2(text_x, dr.position.y + 24.0), hdr, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE, Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, full_a))
			var body_y := dr.position.y + 30.0 + maxf(0.0, (dr.size.y - 42.0 - e_tp.get_size().y) * 0.5)
			var avail_w := dr.end.x - 20.0 - text_x
			e_tp.draw(get_canvas_item(), Vector2(text_x + maxf(0.0, (avail_w - e_tp.width) * 0.5), body_y), Color(BODY_TEXT.r, BODY_TEXT.g, BODY_TEXT.b, full_a))


func _draw_draft_balloon(alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var bob := sin(_clock * 2.0) * 1.5
	var dr := Rect2(_draft_rect.position + Vector2(0.0, bob), _draft_rect.size)

	# NO pointed speech tip — subtle descending thought-dots connect the dashed thought bubble to the protagonist's crown!
	var crown_pt := Vector2(clampf(_actor_mouth.x, _actor_head.position.x + 16.0, _actor_head.end.x - 16.0), _actor_head.position.y - 16.0)
	var start_dot := Vector2(clampf(_actor_mouth.x, dr.position.x + 48.0, dr.end.x - 48.0), dr.end.y + 48.0)
	if crown_pt.y > dr.end.y + 52.0:
		_draw_thought_dots(start_dot, crown_pt, 2, alpha * 0.85)
	else:
		var side_pt := Vector2(_actor_head.end.x + 14.0 if dr.get_center().x > _actor_mouth.x else _actor_head.position.x - 14.0, _actor_head.get_center().y - 14.0)
		var bubble_edge := Vector2(dr.position.x - 6.0 if dr.get_center().x > _actor_mouth.x else dr.end.x + 6.0, dr.end.y - 26.0)
		_draw_thought_dots(bubble_edge, side_pt, 2, alpha * 0.85)

	# Hatched/dashed charcoal-outline thought bubble (distinct from solid spoken SpeechBalloon!)
	var out_col := CRIMSON if hovered_bubble else INK_SOFT
	_draw_parchment_bubble(dr, 28.0, DRAFT_TOP, DRAFT_BOT, out_col, 4.2, BRASS, true, 1.0 if hovered_bubble else 0.0, alpha)

	var hdr := "ALISA (THINKING — CLICK TO SAY)"
	var hsz := font.get_string_size(hdr, HORIZONTAL_ALIGNMENT_CENTER, -1, TAG_FONT_SIZE)
	draw_string(font, Vector2(dr.get_center().x - hsz.x * 0.5, dr.position.y + 25.0), hdr, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE, Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, alpha))

	if _draft_tp != null:
		var tx := dr.get_center().x - _draft_tp.width * 0.5
		var ty := dr.position.y + 32.0 + maxf(0.0, (dr.size.y - 44.0 - _draft_body_h) * 0.5)
		_draft_tp.draw(get_canvas_item(), Vector2(tx, ty), Color(BODY_TEXT.r, BODY_TEXT.g, BODY_TEXT.b, alpha))

	# Compact brass pill tabs below the thought bubble
	for i in range(_tab_rects.size()):
		var tr: Rect2 = _tab_rects[i]
		var tr_b := Rect2(tr.position + Vector2(0.0, bob), tr.size)
		var active := (i == selected_idx)
		var bg := CRIMSON_FILL if active else DARK_LEATHER
		var rim := GOLD_TEXT if active else BRASS
		var tpts := _build_rounded_poly(tr_b, 12.0, 8)
		draw_colored_polygon(tpts, Color(bg.r, bg.g, bg.b, bg.a * alpha))
		var tclosed := tpts.duplicate()
		tclosed.append(tpts[0])
		draw_polyline(tclosed, Color(rim.r, rim.g, rim.b, rim.a * alpha), 2.4 if active else 1.8, true)
		var lbl := "%d. %s" % [i + 1, _short_tab_for(choices[i], i)]
		var lsz := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, TAB_FONT_SIZE)
		var tcol := GOLD_TEXT if active else CREAM_TEXT
		draw_string(font, Vector2(tr_b.get_center().x - lsz.x * 0.5, tr_b.get_center().y + 5.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, TAB_FONT_SIZE, Color(tcol.r, tcol.g, tcol.b, alpha))

	# Subtle Scroll ⇅ pill badge
	if _scroll_badge_rect.size.x > 10.0:
		var sb := Rect2(_scroll_badge_rect.position + Vector2(0.0, bob), _scroll_badge_rect.size)
		var spts := _build_rounded_poly(sb, 9.0, 6)
		draw_colored_polygon(spts, Color(0.08, 0.05, 0.03, 0.80 * alpha))
		var sclosed := spts.duplicate()
		sclosed.append(spts[0])
		draw_polyline(sclosed, Color(BRASS_DIM.r, BRASS_DIM.g, BRASS_DIM.b, alpha), 1.3, true)
		var slbl := "Scroll ⇅"
		var ssz := font.get_string_size(slbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		draw_string(font, Vector2(sb.get_center().x - ssz.x * 0.5, sb.get_center().y + 4.5), slbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(GOLD_TEXT.r, GOLD_TEXT.g, GOLD_TEXT.b, alpha))
