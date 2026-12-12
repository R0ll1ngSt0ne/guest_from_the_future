extends RefCounted
class_name KeyboardItemCursor

# Single-Responsibility Keyboard Satchel Browser & Virtual Held-Item Screen Cursor:
# - Tab (when Space is NOT held): opens inventory drawer in keyboard-browse mode;
#   WASD navigates items in 2D with full physical pocket-lift + shimmer + caption feedback.
# - Space (in pouch browse): selects the highlighted item (or combines with held item),
#   closes the pouch, and enters WASD Held-Item Cursor Mode!
# - In WASD Held-Item Cursor Mode: WASD moves the held item across the 1920x1080 viewport
#   instead of walking the protagonist, mimicking mouse operations 1:1 (hotspot hover pill,
#   bottom-tab pack auto-open, item-on-item hover, Space = Left-Click, Esc = put back).

const CURSOR_SPEED := 720.0
const CURSOR_FAST_SPEED := 1140.0

var main: Node
var kb_nav: KeyboardNavController
var state := "inactive"  # "inactive" | "pouch_browse" | "item_cursor"
var browse_global_idx := 0
var cursor_pos := Vector2(960.0, 540.0)
var swallow_space_release := false
var _last_mouse_pos := Vector2(-9999.0, -9999.0)


func _init(p_main: Node, p_kb_nav: KeyboardNavController) -> void:
	main = p_main
	kb_nav = p_kb_nav


func is_controlling_wasd() -> bool:
	return state != "inactive"


func is_pouch_browsing() -> bool:
	return state == "pouch_browse"


func is_item_cursor_active() -> bool:
	return state == "item_cursor"


func _clear_pack_focus() -> void:
	if main == null or main.inv_panel == null:
		return
	for entry in main.inv_panel._slot_nodes:
		entry["hovered"] = false


func _apply_pack_caption(cap_id: String, kb_hint := false) -> void:
	var inv: Control = main.inv_panel
	if inv == null or inv.info_lbl == null or not GameData.INVENTORY_ITEMS.has(cap_id):
		return
	var def: Dictionary = GameData.INVENTORY_ITEMS[cap_id]
	var sel_id: String = inv.selected_item_id
	if sel_id != "" and sel_id != cap_id and GameData.INVENTORY_ITEMS.has(sel_id):
		inv.info_lbl.text = "Use %s with %s" % [str(GameData.INVENTORY_ITEMS[sel_id]["name"]), str(def["name"])]
	elif sel_id == cap_id:
		inv.info_lbl.text = ("Press Space to return %s to your pack" if kb_hint else "Click to return %s to your pack") % str(def["name"])
	else:
		var suffix := "  •  Space: Hold" if kb_hint else ""
		inv.info_lbl.text = "%s  —  %s%s" % [str(def["name"]), str(def["description"]), suffix]


func _set_pack_focus_idx(global_idx: int) -> String:
	var inv: Control = main.inv_panel
	if inv == null or inv.items_list.is_empty() or global_idx < 0:
		_clear_pack_focus()
		return ""
	var clamped := clampi(global_idx, 0, inv.items_list.size() - 1)
	var target_page := int(clamped / 8)
	if target_page != inv.page_index:
		inv.page_index = target_page
		inv.render_items(inv.items_list, inv.selected_item_id)
	var local_idx: int = clamped - inv.page_index * 8
	var focused_id := ""
	for i in range(inv._slot_nodes.size()):
		var entry: Dictionary = inv._slot_nodes[i]
		var is_f: bool = (i == local_idx)
		entry["hovered"] = is_f
		if is_f:
			entry["sweep_pos"] = -0.38
			focused_id = str(entry["id"])
	if focused_id != "":
		_apply_pack_caption(focused_id, true)
	return focused_id


func _get_pack_item_at(spos: Vector2) -> String:
	var inv: Control = main.inv_panel
	if inv == null:
		return ""
	for entry in inv._slot_nodes:
		var slot: Control = entry["slot"]
		var iid: String = str(entry["id"])
		var peek_h := 118.0 if false else 76.0
		var r := Rect2(slot.global_position + Vector2(0.0, -peek_h), slot.size + Vector2(0.0, peek_h))
		if r.has_point(spos):
			return iid
	return ""


func _update_pack_virtual_hover(spos: Vector2) -> String:
	var inv: Control = main.inv_panel
	if inv == null:
		return ""
	var hit_id := _get_pack_item_at(spos)
	for entry in inv._slot_nodes:
		var is_h: bool = (str(entry["id"]) == hit_id and hit_id != "")
		if is_h and not bool(entry["hovered"]):
			entry["sweep_pos"] = -0.38
		entry["hovered"] = is_h
	if hit_id != "":
		inv.hide_timer = 0.0
		_apply_pack_caption(hit_id, false)
	return hit_id


func reset() -> void:
	state = "inactive"
	swallow_space_release = false
	_clear_pack_focus()


func notify_mouse_motion(mpos: Vector2) -> void:
	if _last_mouse_pos.x < -5000.0:
		_last_mouse_pos = mpos
		return
	if mpos.distance_to(_last_mouse_pos) > 16.0:
		_last_mouse_pos = mpos
		if state == "item_cursor" or state == "pouch_browse":
			state = "inactive"
			_clear_pack_focus()


func open_pouch_browse() -> void:
	if main.inv_panel == null or not main.inv_panel.visible:
		return
	state = "pouch_browse"
	kb_nav.kb_mode_active = true
	kb_nav.is_kb_moving = false
	if main.walking_to_action:
		main._cancel_pending_walk()
	main.player_walking = false
	main.player_jogging = false
	if main.radial_wheel:
		main.radial_wheel.close_wheel()
	main.cursor_pill.visible = false
	main.hovered_hotspot = {}
	if kb_nav.focus_icon:
		kb_nav.focus_icon.visible = false
	main._set_inventory_open(true, true)

	if main.inventory.is_empty():
		browse_global_idx = 0
		_clear_pack_focus()
		return

	var cur_iid: String = kb_nav.get_current_item_id()
	var idx: int = main.inventory.find(cur_iid)
	if idx < 0:
		idx = main.inventory.size() - 1
	browse_global_idx = idx
	_set_pack_focus_idx(browse_global_idx)


func close_pouch_browse(return_to_cursor := false) -> void:
	_clear_pack_focus()
	main._set_inventory_open(false, false)
	if return_to_cursor and main.selected_item != "":
		state = "item_cursor"
		_sync_held_cursor_visual()
	else:
		state = "inactive"


func enter_item_cursor(item_id: String) -> void:
	if not GameData.INVENTORY_ITEMS.has(item_id):
		return
	kb_nav.set_current_item(item_id)
	state = "item_cursor"
	kb_nav.kb_mode_active = true
	kb_nav.is_kb_moving = false
	if kb_nav.focus_icon:
		kb_nav.focus_icon.visible = false
	_clear_pack_focus()
	main._select_item(item_id)
	main._set_inventory_open(false, false)

	# Spawn virtual held-item cursor cleanly in front of the protagonist inside the playable viewport
	var face_x := 1.0 if main.player_facing == "right" else -1.0
	var start_s: Vector2 = main._world_to_screen(main.player_pos + Vector2(face_x * 120.0, -160.0))
	cursor_pos = Vector2(clampf(start_s.x, 140.0, 1780.0), clampf(start_s.y, 140.0, 880.0))
	_sync_held_cursor_visual()


func _sync_held_cursor_visual() -> void:
	if main.held_cursor and main.held_cursor.visible:
		main.held_cursor.position = cursor_pos - main.held_cursor.size * 0.5
	if main.inv_panel and main.inv_panel.visible and main.inv_panel.is_open and main._is_pos_over_hud(cursor_pos):
		_update_pack_virtual_hover(cursor_pos)
		main.cursor_pill.visible = false
		main.hovered_hotspot = {}
	else:
		if main.inv_panel and main.inv_panel.is_open:
			_clear_pack_focus()
		main.update_hover_at(cursor_pos)


func _move_pouch_grid(dx: int, dy: int) -> void:
	var n: int = main.inventory.size()
	if n <= 0 or main.inv_panel == null:
		return
	var cols: int = maxi(1, main.inv_panel.get_visible_cols())
	var next_idx := browse_global_idx
	if dx != 0:
		next_idx = posmod(browse_global_idx + dx, n)
	elif dy != 0:
		var cand := browse_global_idx + dy * cols
		if cand >= 0 and cand < n:
			next_idx = cand
		elif dy > 0:
			next_idx = browse_global_idx % cols
		else:
			var col := browse_global_idx % cols
			var last_row_start := int((n - 1) / cols) * cols
			next_idx = mini(n - 1, last_row_start + col)
	browse_global_idx = clampi(next_idx, 0, n - 1)
	var focused_id: String = _set_pack_focus_idx(browse_global_idx)
	if focused_id != "":
		kb_nav.set_current_item(focused_id)


func _activate_at_cursor(jog: bool) -> void:
	if main.selected_item == "":
		reset()
		return
	var held_id: String = main.selected_item

	# 1. If hovering inside the open leather pack -> combine with target item or return to pocket!
	if main.inv_panel and main.inv_panel.visible and main.inv_panel.is_open:
		var slot_iid := _get_pack_item_at(cursor_pos)
		if slot_iid != "":
			if slot_iid == held_id:
				main._select_item("")
				reset()
				main._set_inventory_open(false, false)
			else:
				reset()
				main._handle_combine_items(held_id, slot_iid)
			return
		if main._is_pos_over_hud(cursor_pos):
			return

	# 2. Ignore clicks over Top HUD bar
	if main._is_pos_over_hud(cursor_pos):
		return

	# 3. Check scene hotspot at virtual item cursor (mimics mouse Left-Click 1:1!)
	var wpos: Vector2 = main._screen_to_world(cursor_pos)
	var hs: Dictionary = main._find_hotspot(wpos)
	main._select_item("")
	reset()
	main.cursor_pill.visible = false
	main.hovered_hotspot = {}
	if not hs.is_empty():
		main._handle_use_item(held_id, hs, jog)


func handle_key_event(event: InputEventKey) -> bool:
	if not event.pressed and event.keycode == KEY_SPACE and swallow_space_release:
		swallow_space_release = false
		return true

	if state == "pouch_browse":
		if event.keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			if event.pressed:
				if event.keycode == KEY_W or event.keycode == KEY_UP:
					_move_pouch_grid(0, -1)
				elif event.keycode == KEY_S or event.keycode == KEY_DOWN:
					_move_pouch_grid(0, 1)
				elif event.keycode == KEY_A or event.keycode == KEY_LEFT:
					_move_pouch_grid(-1, 0)
				elif event.keycode == KEY_D or event.keycode == KEY_RIGHT:
					_move_pouch_grid(1, 0)
			return true
		if event.pressed and not event.echo:
			if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
				if event.keycode == KEY_SPACE:
					swallow_space_release = true
				if main.inventory.is_empty():
					close_pouch_browse(false)
					return true
				var iid: String = str(main.inventory[clampi(browse_global_idx, 0, main.inventory.size() - 1)])
				if main.selected_item == "":
					enter_item_cursor(iid)
				elif main.selected_item == iid:
					main._select_item("")
					close_pouch_browse(false)
				else:
					var held: String = main.selected_item
					close_pouch_browse(false)
					main._handle_combine_items(held, iid)
				return true
			if event.keycode == KEY_TAB:
				close_pouch_browse(main.selected_item != "")
				return true
			if event.keycode == KEY_ESCAPE:
				if main.selected_item != "":
					main._select_item("")
				close_pouch_browse(false)
				return true
		return false

	if state == "item_cursor":
		if event.pressed and not event.echo:
			if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
				if event.keycode == KEY_SPACE:
					swallow_space_release = true
				_activate_at_cursor(Input.is_key_pressed(KEY_SHIFT))
				return true
			if event.keycode == KEY_TAB:
				open_pouch_browse()
				return true
			if event.keycode == KEY_ESCAPE:
				main._select_item("")
				reset()
				main.cursor_pill.visible = false
				main.hovered_hotspot = {}
				return true
		return false

	return false


func update(dt: float, modal_or_cutscene_blocking: bool) -> void:
	if state == "inactive":
		return
	if modal_or_cutscene_blocking:
		if state == "pouch_browse":
			close_pouch_browse(false)
		else:
			reset()
		return

	if state == "pouch_browse":
		if main.inv_panel == null or not main.inv_panel.is_open:
			reset()
		return

	if state == "item_cursor":
		if main.selected_item == "":
			reset()
			return
		var mv := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			mv.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			mv.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			mv.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			mv.x += 1.0
		if mv.length_squared() > 0.01:
			var spd := CURSOR_FAST_SPEED if Input.is_key_pressed(KEY_SHIFT) else CURSOR_SPEED
			cursor_pos += mv.normalized() * spd * dt
			cursor_pos = Vector2(clampf(cursor_pos.x, 24.0, 1896.0), clampf(cursor_pos.y, 72.0, 1068.0))
		_sync_held_cursor_visual()
