extends RefCounted
class_name KeyboardNavController

# Single-Responsibility Direct Keyboard / Gamepad-Style Navigation & Hotspot Focus Controller:
# - WASD moves the protagonist directly inside the scene's walk polygon (with smooth wall sliding)
# - SHIFT sprints using the protagonist's calibrated 24 FPS Run cycle + root motion
# - Walking/running into an exit transition hotspot activates the scene transition automatically
# - In keyboard mode, nearby hotspots receive stronger warm hint highlighting (`proximity_weights`)
#   and the closest interactable ("close enough") hotspot displays the exact same hover icon + Option C label
# - Holding SPACE reveals ALL scene hotspots (hold-only, never toggle) and turns WASD into directional
#   hotspot switching; releasing SPACE triggers the default action (or held-item use) on the selected hotspot!

const NEARBY_HINT_RADIUS := 560.0
const INTERACT_RADIUS := 330.0
const FOCUS_HYSTERESIS_PX := 46.0
const EXIT_TRIGGER_DIST := 66.0

var main: Node
var item_cursor: KeyboardItemCursor
var kb_mode_active := false
var space_held := false
var space_swallowed := false
var space_cancelled := false
var focused_hs: Dictionary = {}
var focused_pinned_by_space := false
var _space_tool_override := ""  # "" | "verb:look" | "verb:use" | "verb:talk" | "item:<id>"
var current_item_id := ""       # Active satchel item (defaults to latest item in inventory!)
var proximity_weights: Dictionary = {}  # hs_id -> 0.0..1.0 stronger nearby hint strength
var scene_entry_grace := 0.0
var is_kb_moving := false
var _last_mouse_pos := Vector2(-9999.0, -9999.0)
var _bob_clock := 0.0
var focus_icon: TextureRect = null
var _icon_textures: Dictionary = {}


func _init(p_main: Node) -> void:
	main = p_main
	item_cursor = KeyboardItemCursor.new(main, self)


func get_current_item_id() -> String:
	if main.inventory.is_empty():
		current_item_id = ""
		return ""
	if current_item_id != "" and main.inventory.has(current_item_id):
		return current_item_id
	current_item_id = str(main.inventory[main.inventory.size() - 1])
	return current_item_id


func set_current_item(iid: String) -> void:
	if iid != "" and main.inventory.has(iid):
		current_item_id = iid


func notify_item_acquired(iid: String) -> void:
	if iid != "":
		current_item_id = iid


func reset_all_state() -> void:
	space_held = false
	space_swallowed = false
	space_cancelled = false
	focused_hs = {}
	focused_pinned_by_space = false
	_space_tool_override = ""
	is_kb_moving = false
	if item_cursor:
		item_cursor.reset()
	if focus_icon:
		focus_icon.visible = false


func attach_ui(ui_layer: CanvasLayer) -> void:
	focus_icon = TextureRect.new()
	focus_icon.visible = false
	focus_icon.size = Vector2(46.0, 46.0)
	focus_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	focus_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	focus_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_icon.z_index = 85
	ui_layer.add_child(focus_icon)


func on_scene_loaded() -> void:
	scene_entry_grace = 0.70
	focused_hs = {}
	focused_pinned_by_space = false
	_space_tool_override = ""
	proximity_weights.clear()
	is_kb_moving = false
	if item_cursor:
		item_cursor.reset()
	if focus_icon:
		focus_icon.visible = false


func is_space_reveal_active() -> bool:
	return space_held and not space_swallowed and not space_cancelled


func notify_mouse_motion(mpos: Vector2) -> void:
	if item_cursor:
		item_cursor.notify_mouse_motion(mpos)
	if _last_mouse_pos.x < -5000.0:
		_last_mouse_pos = mpos
		return
	if mpos.distance_to(_last_mouse_pos) > 14.0 and not space_held:
		_last_mouse_pos = mpos
		if kb_mode_active and (item_cursor == null or not item_cursor.is_controlling_wasd()):
			kb_mode_active = false
			focused_hs = {}
			focused_pinned_by_space = false
			_space_tool_override = ""
			proximity_weights.clear()
			if focus_icon:
				focus_icon.visible = false


func _is_modal_or_cutscene_blocking() -> bool:
	return (
		(main.title_overlay and main.title_overlay.visible)
		or (main.dialogue_panel and main.dialogue_panel.visible)
		or (main.choices_panel and main.choices_panel.visible)
		or (main.journal_overlay and main.journal_overlay.visible)
		or (main.settings_modal and main.settings_modal.is_visible())
		or (main.save_load_modal and main.save_load_modal.is_visible())
		or (main.victory_overlay and main.victory_overlay.visible)
		or (main.radial_wheel and main.radial_wheel.visible)
		or (main.busy and not main.walking_to_action)
	)


func _get_active_hotspots() -> Array:
	var out: Array = []
	if not main.scene_configs.has(main.current_scene_id):
		return out
	for hs in main.scene_configs[main.current_scene_id]["hotspots"]:
		if hs.has("flag_show") and not main.flags.get(hs["flag_show"], false):
			continue
		if hs.has("flag_hide") and main.flags.get(hs["flag_hide"], false):
			continue
		if main.is_hotspot_available(str(hs["id"])):
			out.append(hs)
	return out


func _get_hs_rect(hs: Dictionary) -> Rect2:
	if bool(hs.get("ephemeral", false)):
		var lr: Rect2 = main.get_hotspot_live_rect(str(hs["id"]))
		if lr.size.x > 1.0 and lr.size.y > 1.0:
			return lr
	return hs["rect"]


func _get_hs_anchor_world(hs: Dictionary) -> Vector2:
	if bool(hs.get("is_exit", false)) and hs.has("exit_beacon"):
		return Vector2(hs["exit_beacon"])
	return _get_hs_rect(hs).get_center()


func _get_hs_distance_to_gb(hs: Dictionary) -> float:
	var gb_p: Vector2 = main.player_pos
	var walk_pt: Vector2 = hs.get("walk_to", _get_hs_anchor_world(hs))
	if str(hs["id"]) == "bar_rat" and main.rat_story:
		walk_pt = main.rat_story.get_walk_to_pos()
	var ctr := _get_hs_anchor_world(hs)
	var d_horiz: float = absf(gb_p.x - ctr.x) + absf(gb_p.y - clampf(ctr.y, gb_p.y - 260.0, gb_p.y + 80.0)) * 0.45
	return minf(gb_p.distance_to(walk_pt), d_horiz)


func _cursor_mode_for_hs(hs: Dictionary) -> String:
	if hs.is_empty():
		return ""
	if bool(hs.get("is_exit", false)):
		var edir := str(hs.get("exit_dir", "right"))
		return "exit_left" if edir == "left" else ("exit_enter" if edir == "enter" else "exit_right")
	var dv := str(hs.get("default_verb", "look"))
	return "talk" if dv == "talk" else ("grab" if dv == "use" else "look")


func _load_cursor_icon_tex(mode: String) -> Texture2D:
	if _icon_textures.has(mode):
		return _icon_textures[mode]
	if main != null and main.has_method("get_cursor_icon_path"):
		var path := str(main.call("get_cursor_icon_path", mode))
		if path != "":
			var tex: Texture2D = main._load_tex(path)
			_icon_textures[mode] = tex
			return tex
	return null


func handle_key_event(event: InputEventKey) -> bool:
	if main.title_overlay and main.title_overlay.visible:
		return false

	# Dialogue choices: W/S (and Up/Down/Space/Enter) handled directly inside DialogueChoices!
	if main.choices_panel and main.choices_panel.visible:
		if event.pressed and not event.echo:
			if event.keycode == KEY_SPACE:
				space_held = true
				space_swallowed = true
			if main.choices_panel.handle_key_input(event.keycode):
				return true
		elif not event.pressed and event.keycode == KEY_SPACE:
			space_held = false
			space_swallowed = false
			space_cancelled = false
			return true
		return false

	# Skip active VO dialogue line on SPACE press (never trigger hotspot on release!)
	if main.dialogue_panel and main.dialogue_panel.visible:
		if event.keycode == KEY_SPACE:
			if event.pressed and not event.echo:
				space_held = true
				space_swallowed = true
				main.audio.stop_voice()
				return true
			elif not event.pressed:
				space_held = false
				space_swallowed = false
				space_cancelled = false
				return true
		return false

	# Delegate first to KeyboardItemCursor when pouch-browsing or steering a held item!
	if item_cursor and (item_cursor.is_controlling_wasd() or item_cursor.swallow_space_release):
		if item_cursor.handle_key_event(event):
			return true

	# Pressing TAB when SPACE is NOT pressed -> open leather pouch in keyboard WASD browse mode!
	if event.pressed and not event.echo and event.keycode == KEY_TAB and not space_held:
		if not _is_modal_or_cutscene_blocking() and main.inv_panel and main.inv_panel.visible:
			if item_cursor:
				item_cursor.open_pouch_browse()
			return true

	# ESC cancels an active SPACE hotspot selection without activating it
	if event.pressed and not event.echo and event.keycode == KEY_ESCAPE and space_held:
		space_cancelled = true
		focused_pinned_by_space = false
		_space_tool_override = ""
		return true

	# Hold-to-reveal SPACE + release-to-activate selected hotspot!
	if event.keycode == KEY_SPACE:
		if event.pressed:
			if event.echo:
				return true
			if _is_modal_or_cutscene_blocking():
				space_swallowed = true
				return false
			space_held = true
			space_swallowed = false
			space_cancelled = false
			_space_tool_override = ""
			kb_mode_active = true
			if main.walking_to_action:
				main._cancel_pending_walk()
			main.player_walking = false
			main.player_jogging = false
			is_kb_moving = false
			# Refresh proximity focus immediately so any close-enough hotspot is ready for tap-SPACE!
			_refresh_proximity_focus()
			return true
		else:
			var was_active := space_held and not space_swallowed and not space_cancelled
			var chosen_tool := _space_tool_override
			space_held = false
			space_swallowed = false
			space_cancelled = false
			_space_tool_override = ""
			if was_active and not _is_modal_or_cutscene_blocking():
				var target_hs := focused_hs
				focused_pinned_by_space = false
				if not target_hs.is_empty() and main.is_hotspot_available(str(target_hs["id"])):
					var jog := Input.is_key_pressed(KEY_SHIFT)
					if chosen_tool.begins_with("item:"):
						var item_id := chosen_tool.substr(5)
						main._select_item("")
						main._handle_use_item(item_id, target_hs, jog)
					elif chosen_tool.begins_with("verb:"):
						var verb_id := chosen_tool.substr(5)
						main._select_item("")
						main._handle_hotspot_action(target_hs, verb_id, jog)
					elif main.selected_item != "":
						var held_id: String = main.selected_item
						main._select_item("")
						main._handle_use_item(held_id, target_hs, jog)
					else:
						main._handle_hotspot_action(target_hs, str(target_hs.get("default_verb", "look")), jog)
			else:
				focused_pinned_by_space = false
			return true

	# While SPACE is held down:
	#   - W / S (and Up / Down) cycles ONLY through hotspots highlighted due to proximity!
	#   - A / D (and Left / Right) cycles strictly through the 3 actions + current item (latest by default)!
	#   - TAB switches selected action to current item on first press, then cycles through satchel items!
	if space_held and not space_swallowed and not space_cancelled and event.pressed and not event.echo:
		if event.keycode == KEY_W or event.keycode == KEY_UP:
			_cycle_proximity_hotspot(-1)
			return true
		elif event.keycode == KEY_S or event.keycode == KEY_DOWN:
			_cycle_proximity_hotspot(1)
			return true
		elif event.keycode == KEY_A or event.keycode == KEY_LEFT:
			_cycle_hotspot_tool(-1)
			return true
		elif event.keycode == KEY_D or event.keycode == KEY_RIGHT:
			_cycle_hotspot_tool(1)
			return true
		elif event.keycode == KEY_TAB:
			_cycle_space_tab_item(-1 if not Input.is_key_pressed(KEY_SHIFT) else 1)
			return true

	return false


func _get_proximity_hotspots() -> Array:
	if proximity_weights.is_empty():
		_refresh_proximity_focus()
	var prox_hs: Array = []
	for hs in _get_active_hotspots():
		var hid := str(hs["id"])
		if float(proximity_weights.get(hid, 0.0)) > 0.0:
			prox_hs.append(hs)
	prox_hs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := _get_hs_anchor_world(a)
		var pb := _get_hs_anchor_world(b)
		if absf(pa.y - pb.y) > 22.0:
			return pa.y < pb.y
		return pa.x < pb.x
	)
	return prox_hs


func _cycle_proximity_hotspot(step: int) -> void:
	var prox_hs := _get_proximity_hotspots()
	if prox_hs.is_empty():
		focused_hs = {}
		focused_pinned_by_space = false
		return

	var cur_id := str(focused_hs.get("id", ""))
	var cur_idx := -1
	for i in range(prox_hs.size()):
		if str(prox_hs[i]["id"]) == cur_id:
			cur_idx = i
			break

	if cur_idx < 0:
		# Pick nearest proximity-highlighted hotspot to the protagonist on first press
		var best_idx := 0
		var best_d := INF
		for i in range(prox_hs.size()):
			var d := _get_hs_distance_to_gb(prox_hs[i])
			if d < best_d:
				best_d = d
				best_idx = i
		focused_hs = prox_hs[best_idx]
	else:
		var next_idx := posmod(cur_idx + step, prox_hs.size())
		focused_hs = prox_hs[next_idx]
		if _space_tool_override.begins_with("verb:"):
			_space_tool_override = ""
	focused_pinned_by_space = true


func _get_tools_for_hotspot(hs: Dictionary) -> Array[String]:
	var tools: Array[String] = []
	if bool(hs.get("is_exit", false)):
		tools.append("verb:use")
		return tools
	var def_v := str(hs.get("default_verb", "look"))
	tools.append("verb:" + def_v)
	for v in ["look", "use", "talk"]:
		var key: String = "verb:" + str(v)
		if not (key in tools):
			tools.append(key)
	var cur_iid := get_current_item_id()
	if cur_iid != "" and GameData.INVENTORY_ITEMS.has(cur_iid):
		tools.append("item:" + cur_iid)
	return tools


func _cycle_space_tab_item(step: int) -> void:
	if focused_hs.is_empty() or not main.is_hotspot_available(str(focused_hs.get("id", ""))):
		var prox_hs := _get_proximity_hotspots()
		if prox_hs.is_empty():
			return
		_cycle_proximity_hotspot(1)
	if focused_hs.is_empty() or bool(focused_hs.get("is_exit", false)) or main.inventory.is_empty():
		return
	var cur_tool := _space_tool_override
	if cur_tool == "" and main.selected_item != "" and main.inventory.has(main.selected_item):
		cur_tool = "item:" + main.selected_item
	if not cur_tool.begins_with("item:"):
		# First TAB while holding SPACE switches action straight to current item (latest by default)!
		var iid := get_current_item_id()
		if iid != "":
			_space_tool_override = "item:" + iid
			focused_pinned_by_space = true
		return
	# Subsequent TAB presses cycle through all carried items (newest -> older, Shift+Tab reverses)
	var cur_iid := cur_tool.substr(5)
	var idx: int = main.inventory.find(cur_iid)
	if idx < 0:
		idx = main.inventory.size() - 1
	else:
		idx = posmod(idx + step, main.inventory.size())
	current_item_id = str(main.inventory[idx])
	_space_tool_override = "item:" + current_item_id
	focused_pinned_by_space = true


func _cycle_hotspot_tool(step: int) -> void:
	if focused_hs.is_empty() or not main.is_hotspot_available(str(focused_hs.get("id", ""))):
		var prox_hs := _get_proximity_hotspots()
		if prox_hs.is_empty():
			return
		_cycle_proximity_hotspot(1)
	if focused_hs.is_empty():
		return
	var tools := _get_tools_for_hotspot(focused_hs)
	if tools.size() <= 1:
		return
	var cur_tool := _space_tool_override
	if cur_tool == "":
		if main.selected_item != "" and ("item:" + main.selected_item) in tools:
			cur_tool = "item:" + main.selected_item
		else:
			cur_tool = tools[0]
	var idx := tools.find(cur_tool)
	if idx < 0:
		idx = 0
	_space_tool_override = tools[posmod(idx + step, tools.size())]
	focused_pinned_by_space = true


func _refresh_proximity_focus() -> void:
	proximity_weights.clear()
	var active := _get_active_hotspots()
	if not kb_mode_active:
		if not space_held:
			focused_hs = {}
		return

	var cur_id := str(focused_hs.get("id", ""))
	var cur_in_prox := false
	var cur_dist := INF
	var best_hs: Dictionary = {}
	var best_score := INF
	var face_x := 1.0 if main.player_facing == "right" else -1.0

	for hs in active:
		var hid := str(hs["id"])
		var d := _get_hs_distance_to_gb(hs)
		# Stronger nearby hint weight for gamepad/keyboard discoverability
		if d < NEARBY_HINT_RADIUS:
			var w := 1.0 - (d / NEARBY_HINT_RADIUS)
			proximity_weights[hid] = clampf(0.30 + 0.70 * w * w, 0.0, 1.0)
			if hid == cur_id:
				cur_in_prox = true
				cur_dist = d
		if d <= INTERACT_RADIUS:
			var ctr: Vector2 = _get_hs_anchor_world(hs)
			var gb_p: Vector2 = main.player_pos
			var in_front: bool = ((ctr.x - gb_p.x) * face_x) >= -36.0
			var sc: float = d - (58.0 if in_front else 0.0)
			if sc < best_score:
				best_score = sc
				best_hs = hs

	if focused_pinned_by_space and space_held and cur_in_prox:
		return

	if cur_in_prox and cur_dist <= INTERACT_RADIUS + FOCUS_HYSTERESIS_PX and not best_hs.is_empty():
		if str(best_hs["id"]) == cur_id or (cur_dist - best_score) < FOCUS_HYSTERESIS_PX:
			return

	focused_hs = best_hs


func update(dt: float) -> void:
	_bob_clock += dt
	if scene_entry_grace > 0.0:
		scene_entry_grace = maxf(0.0, scene_entry_grace - dt)

	var blocked := _is_modal_or_cutscene_blocking()
	if item_cursor:
		item_cursor.update(dt, blocked)
		if item_cursor.is_controlling_wasd():
			is_kb_moving = false
			if focus_icon:
				focus_icon.visible = false
			return

	if blocked:
		is_kb_moving = false
		if focus_icon:
			focus_icon.visible = false
		return

	# Poll direct WASD movement whenever SPACE is NOT held
	var move_v := Vector2.ZERO
	if not space_held:
		if Input.is_key_pressed(KEY_W):
			move_v.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			move_v.y += 1.0
		if Input.is_key_pressed(KEY_A):
			move_v.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			move_v.x += 1.0

	if move_v.length_squared() > 0.01:
		move_v = move_v.normalized()
		kb_mode_active = true
		focused_pinned_by_space = false
		if main.walking_to_action:
			main._cancel_pending_walk()
		main.player_walking = false
		var running := Input.is_key_pressed(KEY_SHIFT)
		main.player_jogging = running
		is_kb_moving = true
		_step_direct_walk(dt, move_v, running)
		if _try_walk_into_exit(move_v):
			return
	elif is_kb_moving:
		is_kb_moving = false
		main.player_jogging = false
		if main.player_rig and not main.player_walking:
			main.player_rig.set_rig_state("idle", "neutral", "X", 1.0)

	_refresh_proximity_focus()
	_sync_focus_visuals()


func _step_direct_walk(dt: float, move_v: Vector2, running: bool) -> void:
	if not main.player_rig or not main.scene_configs.has(main.current_scene_id):
		return
	var poly: PackedVector2Array = main.scene_configs[main.current_scene_id]["walk_poly"]
	var base_spd: float = main.player_rig.get_run_speed() if running else main.player_rig.get_natural_walk_speed()
	var gsc: float = float(main.player_scale)
	# Vertical depth movement scaled slightly (~0.62x) for natural 2.5D perspective foreshortening
	var dir_scaled := Vector2(move_v.x, move_v.y * 0.62)
	var step: float = base_spd * gsc * dt

	if absf(move_v.x) > 0.15:
		var want_face := "right" if move_v.x >= 0.0 else "left"
		main.player_facing = want_face
		main.player_rig.request_facing(want_face, true)

	if main.player_rig.is_turning() or (not running and main.player_rig.is_starting_walk()):
		main.player_rig.set_rig_state("run" if running else "walk", "neutral", "X", 1.0)
		var d_tr: float = main.player_rig.step_active_transition(dt, dir_scaled.normalized())
		if d_tr > 0.001:
			_move_clamped_with_slide(dir_scaled.normalized() * (d_tr * gsc), poly)
		main._apply_player_depth()
		return

	var prev_p: Vector2 = main.player_pos
	var moved := _move_clamped_with_slide(dir_scaled * step, poly)
	if moved > 0.25:
		var mdir: Vector2 = (main.player_pos - prev_p).normalized()
		if running:
			main.player_rig.set_rig_state("run", "neutral", "X", 1.0)
			main.player_rig.advance_run_distance(moved, main.player_scale, mdir)
		else:
			main.player_rig.set_rig_state("walk", "neutral", "X", 1.0)
			main.player_rig.advance_walk_distance(moved, main.player_scale, mdir)
	else:
		main.player_rig.set_rig_state("idle", "neutral", "X", 1.0)
	main._apply_player_depth()


func _move_clamped_with_slide(delta_move: Vector2, poly: PackedVector2Array) -> float:
	var old_pos: Vector2 = main.player_pos
	var cand: Vector2 = WalkboxHelper.clamp_to_poly(old_pos + delta_move, poly)
	var dist := cand.distance_to(old_pos)
	# If diagonal wall clamped movement heavily, try sliding along X or Y axis independently!
	if dist < delta_move.length() * 0.35:
		var cand_x: Vector2 = WalkboxHelper.clamp_to_poly(old_pos + Vector2(delta_move.x, 0.0), poly)
		var cand_y: Vector2 = WalkboxHelper.clamp_to_poly(old_pos + Vector2(0.0, delta_move.y), poly)
		if cand_x.distance_to(old_pos) > dist:
			cand = cand_x
			dist = cand.distance_to(old_pos)
		if cand_y.distance_to(old_pos) > dist:
			cand = cand_y
			dist = cand.distance_to(old_pos)
	main.player_pos = cand
	return dist


func _try_walk_into_exit(move_v: Vector2) -> bool:
	if scene_entry_grace > 0.0:
		return false
	for hs in _get_active_hotspots():
		if not bool(hs.get("is_exit", false)) or not hs.has("target_scene"):
			continue
		var walk_pt := Vector2(hs["walk_to"])
		var edir := str(hs.get("exit_dir", "right"))
		var pushing_into := false
		if edir == "right":
			pushing_into = (move_v.x > 0.25)
		elif edir == "left":
			pushing_into = (move_v.x < -0.25)
		elif edir == "enter":
			pushing_into = (move_v.y < -0.20 or (main.player_pos.distance_to(walk_pt) < 48.0 and move_v.x > 0.20))
		if not pushing_into:
			continue
		if main.player_pos.distance_to(walk_pt) <= EXIT_TRIGGER_DIST:
			is_kb_moving = false
			main.player_jogging = false
			main.load_scene(str(hs["target_scene"]), main.current_scene_id, true)
			return true
	return false


func _sync_focus_visuals() -> void:
	if not kb_mode_active:
		if focus_icon:
			focus_icon.visible = false
		return

	if focused_hs.is_empty() or not main.is_hotspot_available(str(focused_hs.get("id", ""))):
		main.cursor_pill.visible = false
		if focus_icon:
			focus_icon.visible = false
		return

	# Show the active tool (Action Verb or Satchel Item) on the focused proximity hotspot!
	var hs := focused_hs
	var anchor_w := _get_hs_anchor_world(hs)
	var anchor_s: Vector2 = main._world_to_screen(anchor_w)

	var active_tool := _space_tool_override
	if active_tool == "" and main.selected_item != "" and GameData.INVENTORY_ITEMS.has(main.selected_item):
		active_tool = "item:" + main.selected_item

	var tex: Texture2D = null
	if active_tool.begins_with("item:"):
		var iid := active_tool.substr(5)
		if GameData.INVENTORY_ITEMS.has(iid):
			var item_cfg: Dictionary = GameData.INVENTORY_ITEMS[iid]
			main.cursor_lbl.text = "Use %s on %s" % [str(item_cfg["name"]), str(hs["name"])]
			tex = main._load_tex(str(item_cfg.get("icon", "")))
	elif active_tool.begins_with("verb:"):
		var vid := active_tool.substr(5)
		var def_v := str(hs.get("default_verb", "look"))
		if vid == def_v:
			main.cursor_lbl.text = str(hs.get("default_label", hs["name"]))
		elif vid == "look":
			main.cursor_lbl.text = "Look at %s" % str(hs["name"])
		elif vid == "talk":
			main.cursor_lbl.text = "Talk to %s" % str(hs["name"])
		else:
			main.cursor_lbl.text = "Use %s" % str(hs["name"])
		if bool(hs.get("is_exit", false)):
			tex = _load_cursor_icon_tex(_cursor_mode_for_hs(hs))
		elif vid == "talk":
			tex = _load_cursor_icon_tex("talk")
		elif vid == "use":
			tex = _load_cursor_icon_tex("grab")
		else:
			tex = _load_cursor_icon_tex("look")
	else:
		main.cursor_lbl.text = str(hs.get("default_label", hs["name"]))
		tex = _load_cursor_icon_tex(_cursor_mode_for_hs(hs))

	main.cursor_pill.visible = true
	main.cursor_pill.reset_size()
	var pill_sz: Vector2 = main.cursor_pill.get_combined_minimum_size()
	var bob := sin(_bob_clock * 3.4) * 3.0
	main.cursor_pill.position = Vector2(
		clampf(anchor_s.x - pill_sz.x * 0.5, 24.0, 1896.0 - pill_sz.x),
		clampf(anchor_s.y - pill_sz.y - 38.0 + bob * 0.5, 108.0, 930.0)
	)

	if focus_icon:
		if tex != null:
			focus_icon.texture = tex
			focus_icon.position = Vector2(
				clampf(anchor_s.x - focus_icon.size.x * 0.5, 16.0, 1904.0 - focus_icon.size.x),
				clampf(main.cursor_pill.position.y + pill_sz.y + 6.0 + bob, 140.0, 990.0)
			)
			focus_icon.visible = true
		else:
			focus_icon.visible = false
