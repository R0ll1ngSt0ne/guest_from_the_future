extends RefCounted
class_name WalkboxHelper

# Single-Responsibility Walkbox Geometry, Physically-Calibrated Perspective Scaling & Ground Shadow Helper.
# Encodes the exact battle-tested grounding & scale rules:
#   - Point-in-polygon clamping and smooth axis-sliding along walkbox walls (WASD + click-to-walk)
#   - Physically calibrated perspective height scaling derived from scene `horizon_y`, `ref_y`,
#     `ref_px_per_m`, and `GameData.CANONICAL_HEIGHT_M` (with `scale_range` fallback)
#   - Deterministic soft-feathered RGBA elliptical ground contact shadow (`make_soft_ground_shadow`)


static func is_point_in_poly(p: Vector2, poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return true
	return Geometry2D.is_point_in_polygon(p, poly)


static func clamp_to_poly(p: Vector2, poly: PackedVector2Array) -> Vector2:
	if poly.size() < 3:
		return p
	if Geometry2D.is_point_in_polygon(p, poly):
		return p
	var best := poly[0]
	var best_d := INF
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var proj := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := proj.distance_to(p)
		if d < best_d:
			best_d = d
			best = proj
	return best


static func slide_in_poly(old_pos: Vector2, delta_move: Vector2, poly: PackedVector2Array) -> Dictionary:
	var cand := clamp_to_poly(old_pos + delta_move, poly)
	var dist := cand.distance_to(old_pos)
	# If diagonal wall clamped movement heavily, try sliding along X or Y axis independently
	if dist < delta_move.length() * 0.35:
		var cand_x := clamp_to_poly(old_pos + Vector2(delta_move.x, 0.0), poly)
		var cand_y := clamp_to_poly(old_pos + Vector2(0.0, delta_move.y), poly)
		if cand_x.distance_to(old_pos) > dist:
			cand = cand_x
			dist = cand.distance_to(old_pos)
		if cand_y.distance_to(old_pos) > dist:
			cand = cand_y
			dist = cand.distance_to(old_pos)
	return {"pos": cand, "dist": dist}


static func compute_perspective_height_px(
	char_id: String,
	foot_y: float,
	scene_cfg: Dictionary,
	posture: String = "standing"
) -> float:
	# Mirrors tools/game_pipeline.py:compute_perspective_height_px() verbatim:
	# px_per_m(y) = ref_px_per_m * (foot_y - horizon_y) / max(1.0, ref_y - horizon_y)
	var h_spec: Dictionary = GameData.CANONICAL_HEIGHT_M.get(char_id, {"standing_m": 1.38, "seated_mult": 0.74, "kneeling_mult": 0.62})
	var mult := 1.0
	if posture == "seated":
		mult = float(h_spec.get("seated_mult", 0.74))
	elif posture == "kneeling":
		mult = float(h_spec.get("kneeling_mult", 0.62))
	var horizon_y := float(scene_cfg.get("horizon_y", 420.0))
	var ref_y := float(scene_cfg.get("ref_y", 860.0))
	var ref_px_per_m := float(scene_cfg.get("ref_px_per_m", 240.0))
	var px_per_m := ref_px_per_m * ((foot_y - horizon_y) / maxf(1.0, ref_y - horizon_y))
	return maxf(48.0, float(h_spec.get("standing_m", 1.38)) * mult * px_per_m)


static func compute_actor_depth_scale(
	char_id: String,
	foot_y: float,
	scene_cfg: Dictionary,
	base_standing_px: float = 440.0,
	posture: String = "standing"
) -> float:
	# Primary contract: mathematically derived from calibrated scene perspective parameters
	if scene_cfg.has("horizon_y") and scene_cfg.has("ref_y") and scene_cfg.has("ref_px_per_m"):
		var target_h := compute_perspective_height_px(char_id, foot_y, scene_cfg, posture)
		var min_s := float(scene_cfg.get("min_scale_clamp", 0.25))
		var max_s := float(scene_cfg.get("max_scale_clamp", 1.65))
		return clampf(target_h / maxf(1.0, base_standing_px), min_s, max_s)
	# Legacy fallback: linear interpolation over `scale_range`
	var sr: Dictionary = scene_cfg.get("scale_range", {"min_y": 640.0, "max_y": 960.0, "min_s": 0.70, "max_s": 1.05})
	var t := clampf((foot_y - float(sr["min_y"])) / maxf(1.0, float(sr["max_y"]) - float(sr["min_y"])), 0.0, 1.0)
	return lerpf(float(sr["min_s"]), float(sr["max_s"]), t)


static func make_soft_ground_shadow(
	rx: float = 58.0,
	ry: float = 15.0,
	shadow_tint: Color = Color(0.18, 0.22, 0.28, 1.0),
	peak_alpha: float = 0.42
) -> Sprite2D:
	# Deterministic soft-feathered RGBA oval contact shadow with broad grounded under-foot core
	# (tinted dusty slate-blue #5A6E82 for sunlit pen-and-watercolor scenes; customize per scene!).
	var w := maxi(64, int(round(rx * 2.35)))
	var h := maxi(24, int(round(ry * 2.25)))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx := float(w - 1) * 0.5
	var cy := float(h - 1) * 0.5
	var inv_rx := 1.0 / maxf(1.0, cx)
	var inv_ry := 1.0 / maxf(1.0, cy)
	for py in range(h):
		var dy := (float(py) - cy) * inv_ry
		var dy2 := dy * dy
		for px in range(w):
			var dx := (float(px) - cx) * inv_rx
			var r := sqrt(dx * dx + dy2)
			if r >= 1.0:
				img.set_pixel(px, py, Color(shadow_tint.r, shadow_tint.g, shadow_tint.b, 0.0))
			else:
				var fall := 1.0 - smoothstep(0.42, 1.0, r)
				var a := peak_alpha * (fall * fall * (3.0 - 2.0 * fall))
				img.set_pixel(px, py, Color(shadow_tint.r, shadow_tint.g, shadow_tint.b, a))
	var sp := Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(img)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sp.position = Vector2(0.0, 2.0)
	sp.z_index = 1
	return sp
