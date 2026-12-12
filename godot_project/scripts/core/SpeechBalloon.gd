extends Control
class_name SpeechBalloon

# Expressive Hand-Crafted Editorial Pen-and-Watercolor Speech Balloons (Style A)!
# - Silky-smooth multi-segment curved comic speech balloons (ZERO rough wobble or jagged corners!)
# - Subtle vertical parchment watercolor gradient + parallel engraved inner trim + soft sepia shadow
# - Dynamic multi-actor obstacle-aware layout solver: avoids EVERY visible character's head/body
#   (speaker + bystanders), avoids top HUD corners, prevents tails from crossing other heads, and
#   adaptively widens/compacts text layout under tight camera zoom (e.g. 1.20x bridge ambush)!
# - Arc-length parameterized curved starburst shout balloons so wide & tall shouts have even spikes
# - Zero-lag Frame-0 rendering via Godot's native TextParagraph!

const DEFAULT_STYLE := {
	"name": "ALISA",
	"top": Color(0.988, 0.976, 0.945, 0.98),
	"bot": Color(0.935, 0.895, 0.815, 0.98),
	"outline": Color(0.173, 0.161, 0.149, 1.0),
	"trim": Color(0.227, 0.537, 0.549, 0.55),
	"tag": Color(0.227, 0.537, 0.549, 1.0),
	"text": Color(0.173, 0.161, 0.149, 1.0),
}

const TAG_FONT_SIZE := 14
const BODY_FONT_SIZE := 22

var current_speaker := "alisa"
var is_shout := false
var anchor_screen_pos := Vector2(960, 500)
var balloon_rect := Rect2(700, 260, 480, 124)
var tail_tip := Vector2(940, 460)
var tail_root_a := Vector2(925, 384)
var tail_root_b := Vector2(955, 384)

var _active_tag := ""
var _active_text := ""
var _active_tp: TextParagraph = null
var _measured_body_h := 30.0
var _active_spike_hi := 26.0
var _active_spike_lo := 19.0
var _active_variant_idx := -1
var _active_mode := ""
var _variants: Array = []
var _last_obstacles: Array = []
var _layout_anchor_origin := Vector2.ZERO
var _layout_locked := false

var _pop_tween: Tween
var _pop_t := 1.0
var _clock := 0.0


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _style_for(speaker_id: String) -> Dictionary:
	var k := speaker_id.to_lower()
	if GameData.VOICE_SPEAKERS.has(k):
		var sp: Dictionary = GameData.VOICE_SPEAKERS[k]
		var st := DEFAULT_STYLE.duplicate()
		st["name"] = str(sp.get("display_name", k.to_upper())).to_upper()
		var accent: Color = sp.get("accent_color", DEFAULT_STYLE["tag"])
		st["tag"] = accent
		st["trim"] = Color(accent.r, accent.g, accent.b, 0.55)
		return st
	return DEFAULT_STYLE


func _build_variant(text: String, max_w: float, font_sz: int, pad_x: float, pad_y: float, spike_hi: float, spike_lo: float, pref_cost: float) -> Dictionary:
	var font := ThemeDB.fallback_font
	var tag_w := font.get_string_size(_active_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE).x + 28.0
	var tp := TextParagraph.new()
	tp.width = max_w
	tp.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	tp.add_string(text, font, font_sz)

	var max_line_w := 0.0
	for li in range(tp.get_line_count()):
		max_line_w = maxf(max_line_w, tp.get_line_size(li).x)
	var inner_w := maxf(tag_w, max_line_w + 16.0)
	# Reflow once cleanly at exact snug width so centering is 0.00px exact!
	tp.width = inner_w
	var body_h := tp.get_size().y
	var tag_h := 21.0
	var box_w := inner_w + pad_x * 2.0
	var box_h := tag_h + body_h + pad_y * 2.0
	var outer_pad := (spike_hi + 2.0) if is_shout else 5.0

	return {
		"tp": tp,
		"body_h": body_h,
		"box_size": Vector2(box_w, box_h),
		"spike_hi": spike_hi,
		"spike_lo": spike_lo,
		"outer_pad": outer_pad,
		"pref_cost": pref_cost,
	}


func _build_layout_variants(text: String) -> Array:
	var font := ThemeDB.fallback_font
	var single_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BODY_FONT_SIZE).x

	var std_w: float
	if single_w <= 330.0:
		std_w = maxf(210.0, single_w + 18.0)
	elif single_w <= 880.0:
		std_w = clampf(single_w * 0.56 + 24.0, 310.0, 500.0)
	else:
		std_w = clampf(single_w * 0.34 + 28.0, 460.0, 580.0)
	if is_shout:
		std_w = maxf(std_w, 360.0)

	var out: Array = []
	# 0. Classic balanced comic balloon (preferred whenever headroom is comfortable)
	out.append(_build_variant(
		text, std_w, BODY_FONT_SIZE,
		44.0 if is_shout else 30.0,
		26.0 if is_shout else 18.0,
		26.0, 19.0, 0.0
	))

	# 1. Wide sky-banner variant (automatically selected when camera zoom compresses headroom!)
	if single_w > 540.0:
		var wide_w := clampf(single_w * 0.52 + 24.0, 660.0, 860.0)
		out.append(_build_variant(
			text, wide_w, BODY_FONT_SIZE,
			38.0 if is_shout else 28.0,
			20.0 if is_shout else 15.0,
			20.0, 14.0, 220.0
		))

	# 2. Ultra-wide compact banner for 160+ char monologues under tight 1.20x zoom (fits cleanly above BOTH heads!)
	if single_w > 980.0:
		var ultra_w := clampf(single_w * 0.42 + 24.0, 860.0, 1020.0)
		out.append(_build_variant(
			text, ultra_w, 20,
			34.0 if is_shout else 24.0,
			16.0 if is_shout else 13.0,
			17.0, 12.0, 480.0
		))

	# 3. Compact side-column variant (great for sitting beside an edge speaker without hitting HUD/other heads)
	if single_w > 460.0:
		var side_w := clampf(single_w * 0.36 + 20.0, 340.0, 430.0)
		out.append(_build_variant(
			text, side_w, 21,
			36.0 if is_shout else 26.0,
			20.0 if is_shout else 15.0,
			20.0, 14.0, 340.0
		))

	return out


func show_speech(speaker_id: String, text: String, head_screen_pos: Vector2, shout := false, snap := false, obstacles: Array = []) -> void:
	current_speaker = speaker_id
	is_shout = shout
	anchor_screen_pos = head_screen_pos
	_active_text = text
	_last_obstacles = obstacles
	_active_variant_idx = -1
	_active_mode = ""

	var st := _style_for(speaker_id)
	_active_tag = str(st["name"])
	_variants = _build_layout_variants(text)
	_layout_locked = false
	_solve_best_layout(head_screen_pos, obstacles)
	_layout_anchor_origin = head_screen_pos
	_layout_locked = true

	visible = true
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()
	if snap:
		_pop_t = 1.0
		_apply_pop_transform()
	else:
		_pop_t = 0.0
		_apply_pop_transform()
		_pop_tween = create_tween()
		_pop_tween.tween_method(func(v: float):
			_pop_t = v
			_apply_pop_transform()
		, 0.0, 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func hide_speech() -> void:
	visible = false
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()


func _find_speaker_head_rect(obstacles: Array) -> Rect2:
	var sp_key := current_speaker.to_lower()
	# Match exact speaker id
	for obs in obstacles:
		if str(obs.get("kind", "")) == "speaker_head" and str(obs.get("owner", "")) == sp_key:
			return obs["rect"]
	for obs in obstacles:
		if str(obs.get("kind", "")) == "head" and str(obs.get("owner", "")) == sp_key:
			return obs["rect"]
	return Rect2()


func update_anchor(head_screen_pos: Vector2, dt: float, obstacles: Array = []) -> void:
	if not visible:
		return
	_clock += dt
	var smooth := 1.0 - exp(-14.0 * dt)
	anchor_screen_pos = anchor_screen_pos.lerp(head_screen_pos, smooth)
	if not obstacles.is_empty():
		_last_obstacles = obstacles

	# Keep the balloon body ROCK-STEADY during talking animations (nods, leans, pointing low)
	# so text never jitters or becomes hard to read! ONLY glide the tail connector smoothly
	# to track the speaker's live head/mouth — re-solving balloon position ONLY on major camera pan/walk!
	var sp_head := _find_speaker_head_rect(_last_obstacles)
	var needs_relayout := (not _layout_locked) or (_active_mode == "") or (anchor_screen_pos.distance_to(_layout_anchor_origin) > 115.0)
	if not needs_relayout and sp_head.size.x > 1.0 and balloon_rect.intersects(sp_head):
		needs_relayout = true

	if needs_relayout:
		_solve_best_layout(anchor_screen_pos, _last_obstacles)
		_layout_anchor_origin = anchor_screen_pos
		_layout_locked = true
	else:
		var live_tail := _make_tail_for_candidate(balloon_rect, _active_mode, anchor_screen_pos, sp_head)
		tail_tip = tail_tip.lerp(live_tail["tip"], smooth)
		tail_root_a = tail_root_a.lerp(live_tail["ra"], smooth)
		tail_root_b = tail_root_b.lerp(live_tail["rb"], smooth)
	queue_redraw()


func _rect_overlap_area(a: Rect2, b: Rect2) -> float:
	if not a.intersects(b):
		return 0.0
	var inter := a.intersection(b)
	return inter.size.x * inter.size.y


func _segment_intersects_rect(p0: Vector2, p1: Vector2, r: Rect2) -> bool:
	if r.has_point(p0) or r.has_point(p1):
		return true
	var tl := r.position
	var tr := Vector2(r.end.x, r.position.y)
	var br := r.end
	var bl := Vector2(r.position.x, r.end.y)
	if Geometry2D.segment_intersects_segment(p0, p1, tl, tr) != null:
		return true
	if Geometry2D.segment_intersects_segment(p0, p1, tr, br) != null:
		return true
	if Geometry2D.segment_intersects_segment(p0, p1, br, bl) != null:
		return true
	if Geometry2D.segment_intersects_segment(p0, p1, bl, tl) != null:
		return true
	return false


func _ray_exit_rect_dist(origin: Vector2, dir: Vector2, r: Rect2) -> float:
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return 42.0
	if not r.has_point(origin):
		return 0.0
	var tx := INF
	var ty := INF
	if absf(dir.x) > 0.0001:
		tx = ((r.end.x - origin.x) / dir.x) if dir.x > 0.0 else ((r.position.x - origin.x) / dir.x)
	if absf(dir.y) > 0.0001:
		ty = ((r.end.y - origin.y) / dir.y) if dir.y > 0.0 else ((r.position.y - origin.y) / dir.y)
	return maxf(0.0, minf(tx, ty))


func _make_tail_for_candidate(rect: Rect2, mode: String, mouth_pos: Vector2, speaker_head_rect: Rect2) -> Dictionary:
	var c := rect.get_center()
	var rx := maxf(1.0, rect.size.x * 0.50)
	var ry := maxf(1.0, rect.size.y * 0.52)
	var hw := 15.0 if is_shout else 13.0
	var root_edge: Vector2

	if mode == "above":
		var margin_x := clampf(rect.size.x * 0.11, 38.0, 82.0)
		var base_x := clampf(mouth_pos.x, rect.position.x + margin_x, rect.end.x - margin_x)
		var root_y: float
		if is_shout:
			var nx := clampf((base_x - c.x) / rx, -0.88, 0.88)
			root_y = c.y + ry * sqrt(maxf(0.05, 1.0 - nx * nx))
		else:
			root_y = rect.end.y
		root_edge = Vector2(base_x, root_y)
	elif mode == "right":
		var margin_y := clampf(rect.size.y * 0.20, 24.0, 48.0)
		var root_y := clampf(mouth_pos.y, rect.position.y + margin_y, rect.end.y - margin_y)
		var root_x: float
		if is_shout:
			var ny := clampf((root_y - c.y) / ry, -0.82, 0.82)
			root_x = c.x - rx * sqrt(maxf(0.05, 1.0 - ny * ny))
		else:
			root_x = rect.position.x
		root_edge = Vector2(root_x, root_y)
	else: # "left"
		var margin_y := clampf(rect.size.y * 0.20, 24.0, 48.0)
		var root_y := clampf(mouth_pos.y, rect.position.y + margin_y, rect.end.y - margin_y)
		var root_x: float
		if is_shout:
			var ny := clampf((root_y - c.y) / ry, -0.82, 0.82)
			root_x = c.x + rx * sqrt(maxf(0.05, 1.0 - ny * ny))
		else:
			root_x = rect.end.x
		root_edge = Vector2(root_x, root_y)

	# Aim tail tip DIRECTLY toward the speaker's live mouth_pos, stopping cleanly ~16px outside their hair/hat box!
	# (Accounts for the 5.2px outer ink stroke so the visible air gap outside hair curls is always 12-18 native px!)
	var from_mouth := root_edge - mouth_pos
	var dist_total := from_mouth.length()
	var ray_dir := from_mouth / maxf(1.0, dist_total)
	var head_guard := speaker_head_rect.grow(17.0) if speaker_head_rect.size.x > 4.0 else Rect2(mouth_pos - Vector2(48.0, 54.0), Vector2(96.0, 108.0))
	var exit_d := _ray_exit_rect_dist(mouth_pos, ray_dir, head_guard)
	# Keep a clean minimum tail protrusion (>= 22px) while never poking into the speaker's hair/crown
	var max_tip_d := maxf(0.0, dist_total - (26.0 if is_shout else 22.0))
	var tip := mouth_pos + ray_dir * minf(exit_d, max_tip_d)

	# Build an unpinched root perpendicular to the actual tail vector, inset cleanly inside balloon fill!
	var to_tip := (tip - root_edge).normalized()
	if to_tip.length_squared() < 0.01:
		to_tip = Vector2(0.0, 1.0)
	var perp := Vector2(-to_tip.y, to_tip.x)
	var root_inset := root_edge - to_tip * (16.0 if is_shout else 12.0)
	var ra := root_inset - perp * hw
	var rb := root_inset + perp * hw

	return {"tip": tip, "ra": ra, "rb": rb}


func _solve_best_layout(head_pos: Vector2, obstacles: Array) -> void:
	if _variants.is_empty():
		return

	# Find speaker's own head rect from obstacles (prefer dedicated `speaker_head` for multi-actor clips!)
	var sp_key := current_speaker.to_lower()
	# Match exact speaker id
	var sp_head := Rect2()
	for obs in obstacles:
		if str(obs.get("kind", "")) == "speaker_head" and str(obs.get("owner", "")) == sp_key:
			sp_head = obs["rect"]
			break
	if sp_head.size.x <= 1.0:
		for obs in obstacles:
			if str(obs.get("kind", "")) == "head" and str(obs.get("owner", "")) == sp_key:
				sp_head = obs["rect"]
				break

	var sp_top_y := sp_head.position.y if sp_head.size.y > 1.0 else (head_pos.y - 4.0)
	var sp_left_x := sp_head.position.x if sp_head.size.x > 1.0 else (head_pos.x - 74.0)
	var sp_right_x := sp_head.end.x if sp_head.size.x > 1.0 else (head_pos.x + 74.0)

	var best_score := INF
	var best_choice := {}

	for vi in range(_variants.size()):
		var v: Dictionary = _variants[vi]
		var bsz: Vector2 = v["box_size"]
		var bw := bsz.x
		var bh := bsz.y
		var opad: float = float(v["outer_pad"])
		var min_x := 22.0 + opad
		var max_x := 1898.0 - opad - bw
		var min_y := 12.0 + opad
		var max_y := 900.0 - opad - bh

		var candidates: Array = []

		# --- A. ABOVE-HEAD CANDIDATES (cozy above-head comic default + HUD-clearing lanes!) ---
		var ideal_gap := (22.0 if is_shout else 38.0) + opad
		var y_ideal := clampf(sp_top_y - ideal_gap - bh, min_y, max_y)
		var y_tight := clampf(sp_top_y - ((14.0 if is_shout else 26.0) + opad) - bh, min_y, max_y)
		var y_below_hud := clampf(124.0 + opad, min_y, max_y)
		var above_ys: Array = [y_ideal]
		if absf(y_tight - y_ideal) > 6.0:
			above_ys.append(y_tight)
		if y_below_hud + bh + opad < sp_top_y - 12.0 and absf(y_below_hud - y_ideal) > 8.0:
			above_ys.append(y_below_hud)
		if min_y < y_tight - 6.0:
			above_ys.append(min_y)

		var sky_left_x := 532.0 + opad
		var sky_right_x := 1400.0 - opad - bw
		var sky_clamped_x := clampf(head_pos.x - bw * 0.5, sky_left_x, maxf(sky_left_x, sky_right_x))
		var above_xs: Array = [
			clampf(head_pos.x - bw * 0.5, min_x, max_x),
			clampf(sky_clamped_x, min_x, max_x),
			clampf(head_pos.x - bw * 0.65, min_x, max_x),
			clampf(head_pos.x - bw * 0.35, min_x, max_x),
			clampf(head_pos.x - bw * 0.80, min_x, max_x),
			clampf(head_pos.x - bw * 0.20, min_x, max_x),
		]
		for ay in above_ys:
			for ax in above_xs:
				candidates.append({"rect": Rect2(Vector2(ax, ay), bsz), "mode": "above"})

		# --- B. SIDE-LEFT & SIDE-RIGHT CANDIDATES (for edge speakers or tight zoom when side lane is clear!) ---
		var side_gap := 46.0 + opad
		var side_ys: Array = [
			clampf(sp_top_y - bh * 0.25, min_y, max_y),
			clampf(sp_top_y + 10.0, min_y, max_y),
			clampf(min_y, min_y, max_y),
		]
		# Right of speaker
		if sp_right_x + side_gap <= max_x + 40.0:
			var rx_pos := clampf(sp_right_x + side_gap, min_x, max_x)
			for sy in side_ys:
				candidates.append({"rect": Rect2(Vector2(rx_pos, sy), bsz), "mode": "right"})
		# Left of speaker
		if sp_left_x - side_gap - bw >= min_x - 40.0:
			var lx_pos := clampf(sp_left_x - side_gap - bw, min_x, max_x)
			for sy in side_ys:
				candidates.append({"rect": Rect2(Vector2(lx_pos, sy), bsz), "mode": "left"})

		# Evaluate every candidate against ALL obstacles (heads, bodies, HUD, tail crossing, aesthetics)
		for cand in candidates:
			var r: Rect2 = cand["rect"]
			var mode: String = str(cand["mode"])
			var vis_r := r.grow(opad)
			var tail := _make_tail_for_candidate(r, mode, head_pos, sp_head)
			var t_mid: Vector2 = (tail["ra"] + tail["rb"]) * 0.5
			var t_tip: Vector2 = tail["tip"]

			var score: float = float(v["pref_cost"])

			# Hysteresis bonus to keep layout rock-steady during gentle camera pans
			if vi == _active_variant_idx and mode == _active_mode:
				score -= 180.0

			# 1. Check ALL obstacles (heads = FORBIDDEN, bodies & HUD = strongly avoided)
			for obs in obstacles:
				var orect: Rect2 = obs["rect"]
				var okind: String = str(obs.get("kind", ""))
				var oowner: String = str(obs.get("owner", ""))
				if okind == "speaker_head":
					continue
				var ov := _rect_overlap_area(vis_r, orect)
				if okind == "head":
					if ov > 0.0:
						score += 220000.0 + ov * 65.0
					# Tail must NEVER cross over another character's head/face!
					if oowner != sp_key and _segment_intersects_rect(t_mid, t_tip, orect.grow(8.0)):
						score += 180000.0
				elif okind == "body":
					if ov > 0.0:
						score += 16000.0 + ov * 8.0
				elif okind == "hud":
					if ov > 0.0:
						score += 195000.0 + ov * 40.0

			# 2. If mode is "above" but the balloon got clamped down below speaker's head top, forbid it!
			if mode == "above" and vis_r.end.y > sp_top_y - 12.0:
				score += 180000.0 + (vis_r.end.y - (sp_top_y - 12.0)) * 900.0

			# 3. Screen-edge clipping check (in case outer spikes extend past frame)
			if vis_r.position.x < 10.0 or vis_r.end.x > 1910.0 or vis_r.position.y < 6.0 or vis_r.end.y > 960.0:
				score += 90000.0

			# 4. Aesthetic preferences: stay cozy above speaker, avoid stretched needle tails!
			if mode != "above":
				score += 260.0
			var horiz_off := absf(r.get_center().x - head_pos.x)
			score += horiz_off * 0.42
			var tlen := t_mid.distance_to(t_tip)
			if tlen > 86.0:
				score += (tlen - 86.0) * 24.0
			elif tlen < 24.0:
				score += (24.0 - tlen) * 26.0
			# Strongly prefer staying cozy above speaker's head rather than floating up into the ceiling
			if mode == "above":
				var float_gap := maxf(0.0, sp_top_y - vis_r.end.y)
				if float_gap > 48.0:
					score += (float_gap - 48.0) * 18.0

			if score < best_score:
				best_score = score
				best_choice = {
					"vi": vi,
					"v": v,
					"rect": r,
					"mode": mode,
					"tail": tail,
				}

	if best_choice.is_empty():
		return

	var chosen_v: Dictionary = best_choice["v"]
	_active_variant_idx = int(best_choice["vi"])
	_active_mode = str(best_choice["mode"])
	_active_tp = chosen_v["tp"]
	_measured_body_h = float(chosen_v["body_h"])
	_active_spike_hi = float(chosen_v["spike_hi"])
	_active_spike_lo = float(chosen_v["spike_lo"])
	balloon_rect = best_choice["rect"]
	var chosen_tail: Dictionary = best_choice["tail"]
	tail_tip = chosen_tail["tip"]
	tail_root_a = chosen_tail["ra"]
	tail_root_b = chosen_tail["rb"]
	_apply_pop_transform()


func _apply_pop_transform() -> void:
	# Elastic pop-in radiating straight out of the speaker's mouth (`tail_tip`)!
	var sc := lerpf(0.76, 1.0, _pop_t)
	var a := clampf(_pop_t * 1.4, 0.0, 1.0)
	pivot_offset = tail_tip
	scale = Vector2(sc, sc)
	modulate.a = a


func _build_smooth_rounded_poly(r: Rect2, rad: float, segs := 14) -> PackedVector2Array:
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


func _build_curved_shout_poly(r: Rect2) -> PackedVector2Array:
	# Arc-length parameterized Disney/LucasArts comic starburst!
	# Evenly distributes spikes along the TRUE ellipse perimeter with outward surface normals,
	# so both compact AND wide shout banners look balanced, hand-inked, and never bunched!
	var c := r.get_center()
	var rx := r.size.x * 0.50
	var ry := r.size.y * 0.52

	# 1. Sample ellipse perimeter arc length table
	var sample_n := 240
	var arc_s := PackedFloat32Array()
	arc_s.resize(sample_n + 1)
	arc_s[0] = 0.0
	var prev_p := c + Vector2(rx, 0.0)
	for k in range(1, sample_n + 1):
		var a := (float(k) / float(sample_n)) * TAU
		var p := c + Vector2(cos(a) * rx, sin(a) * ry)
		arc_s[k] = arc_s[k - 1] + p.distance_to(prev_p)
		prev_p = p
	var total_perim := arc_s[sample_n]

	# Choose even spike count proportional to perimeter (~112px per scallop)
	var n_pts := clampi(int(round(total_perim / 112.0)), 14, 28)
	if n_pts % 2 != 0:
		n_pts += 1

	# Map evenly spaced arc-lengths back to ellipse angles
	var angles := PackedFloat32Array()
	angles.resize(n_pts + 1)
	var scan_k := 0
	for i in range(n_pts):
		var target_s := (float(i) / float(n_pts)) * total_perim
		while scan_k < sample_n - 1 and arc_s[scan_k + 1] < target_s:
			scan_k += 1
		var s0 := arc_s[scan_k]
		var s1 := arc_s[scan_k + 1]
		var frac := (target_s - s0) / maxf(0.0001, s1 - s0)
		angles[i] = ((float(scan_k) + frac) / float(sample_n)) * TAU
	angles[n_pts] = angles[0] + TAU

	var pts := PackedVector2Array()
	var valley_in := minf(9.0, _active_spike_lo * 0.55)
	for i in range(n_pts):
		var a0 := angles[i]
		var a1 := angles[i + 1]
		var am := (a0 + a1) * 0.5
		var sp0 := _active_spike_hi if (i % 2 == 0) else _active_spike_lo
		var sp1 := _active_spike_hi if ((i + 1) % 2 == 0) else _active_spike_lo

		var b0 := c + Vector2(cos(a0) * rx, sin(a0) * ry)
		var b1 := c + Vector2(cos(a1) * rx, sin(a1) * ry)
		var bm := c + Vector2(cos(am) * rx, sin(am) * ry)

		var n0 := Vector2(cos(a0) / rx, sin(a0) / ry).normalized()
		var n1 := Vector2(cos(a1) / rx, sin(a1) / ry).normalized()
		var nm := Vector2(cos(am) / rx, sin(am) / ry).normalized()

		var p0 := b0 + n0 * sp0
		var p2 := b1 + n1 * sp1
		var ctrl := bm - nm * valley_in
		var sub := 6
		for k in range(sub):
			var u := float(k) / float(sub)
			var q := (1.0 - u) * (1.0 - u) * p0 + 2.0 * (1.0 - u) * u * ctrl + u * u * p2
			pts.append(q)
	return pts


func _build_curved_tail_poly() -> PackedVector2Array:
	var p_l := tail_root_a
	var p_r := tail_root_b
	var tip := tail_tip
	var root_mid := (p_l + p_r) * 0.5
	var to_tip := tip - root_mid
	var dist := to_tip.length()
	if dist < 1.0:
		return PackedVector2Array([p_l, tip, p_r])
	var perp := Vector2(-to_tip.y, to_tip.x) / dist
	# Bend smoothly toward the balloon center's side for an organic hand-inked comic swoosh
	var c_vec := balloon_rect.get_center() - root_mid
	var bend_sign := 1.0 if c_vec.dot(perp) >= 0.0 else -1.0
	var bend := clampf(dist * 0.14, 4.0, 15.0) * bend_sign
	var ctrl_l := (p_l + tip) * 0.5 + perp * (bend * 0.60)
	var ctrl_r := (p_r + tip) * 0.5 + perp * (bend * 0.25)

	var pts := PackedVector2Array()
	var steps := 12
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		pts.append((1.0 - u) * (1.0 - u) * p_l + 2.0 * (1.0 - u) * u * ctrl_l + u * u * tip)
	for i in range(1, steps + 1):
		var u := float(i) / float(steps)
		pts.append((1.0 - u) * (1.0 - u) * tip + 2.0 * (1.0 - u) * u * ctrl_r + u * u * p_r)
	return pts


func _vertex_gradient_colors(pts: PackedVector2Array, top_col: Color, bot_col: Color, y0: float, y1: float) -> PackedColorArray:
	var cols := PackedColorArray()
	var span := maxf(1.0, y1 - y0)
	for p in pts:
		var t := clampf((p.y - y0) / span, 0.0, 1.0)
		cols.append(top_col.lerp(bot_col, t * t * (3.0 - 2.0 * t)))
	return cols


func _draw() -> void:
	if not visible:
		return
	var st := _style_for(current_speaker)
	var top_col: Color = st["top"]
	var bot_col: Color = st["bot"]
	var out_col: Color = st["outline"]
	var trim_col: Color = st["trim"]
	var tag_col: Color = st["tag"]
	var text_col: Color = st["text"]

	var body_pts := _build_curved_shout_poly(balloon_rect) if is_shout else _build_smooth_rounded_poly(balloon_rect, 28.0, 14)
	var tail_pts := _build_curved_tail_poly()

	# 1. Soft multi-layer warm sepia drop shadow behind balloon + tail
	for pass_i in range(2):
		var off := Vector2(4.0 + float(pass_i) * 3.0, 6.0 + float(pass_i) * 4.0)
		var sh_col := Color(0.05, 0.025, 0.015, 0.24 if pass_i == 0 else 0.12)
		var sh_body := PackedVector2Array()
		for p in body_pts:
			sh_body.append(p + off)
		var sh_tail := PackedVector2Array()
		for p in tail_pts:
			sh_tail.append(p + off)
		draw_colored_polygon(sh_tail, sh_col)
		draw_colored_polygon(sh_body, sh_col)

	# 2. Crisp bold outer hand-inked outline (tail + body drawn first so interior fill hides join seam!)
	var closed_tail := tail_pts.duplicate()
	closed_tail.append(tail_pts[0])
	var closed_body := body_pts.duplicate()
	closed_body.append(body_pts[0])

	var stroke_w := 5.8 if is_shout else 5.2
	draw_polyline(closed_tail, out_col, stroke_w, true)
	draw_polyline(closed_body, out_col, stroke_w, true)

	# 3. Rich smooth vertical watercolor-parchment fill
	var tail_cols := _vertex_gradient_colors(tail_pts, bot_col, bot_col.darkened(0.06), balloon_rect.end.y - 14.0, tail_tip.y)
	draw_polygon(tail_pts, tail_cols)
	var body_cols := _vertex_gradient_colors(body_pts, top_col, bot_col, balloon_rect.position.y, balloon_rect.end.y)
	draw_polygon(body_pts, body_cols)

	# 4. Parallel engraved antique-brass inner trim (non-shout)
	if not is_shout:
		var inner_r := balloon_rect.grow(-7.0)
		var inner_pts := _build_smooth_rounded_poly(inner_r, 21.0, 12)
		inner_pts.append(inner_pts[0])
		draw_polyline(inner_pts, trim_col, 1.5, true)

	# 5. Crisp zero-lag Frame-0 Speaker Tag + Exact Centered Wrapped Dialogue Text!
	var font := ThemeDB.fallback_font
	var total_content_h := 21.0 + _measured_body_h
	var content_top := balloon_rect.get_center().y - total_content_h * 0.5
	var tag_sz := font.get_string_size(_active_tag, HORIZONTAL_ALIGNMENT_CENTER, -1, TAG_FONT_SIZE)
	draw_string(
		font,
		Vector2(balloon_rect.get_center().x - tag_sz.x * 0.5, content_top + 13.0),
		_active_tag,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		TAG_FONT_SIZE,
		tag_col
	)
	if _active_tp != null:
		var tp_x := balloon_rect.get_center().x - _active_tp.width * 0.5
		_active_tp.draw(get_canvas_item(), Vector2(tp_x, content_top + 21.0), text_col)
