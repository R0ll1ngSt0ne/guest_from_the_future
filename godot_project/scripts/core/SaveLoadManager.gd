extends RefCounted
class_name SaveLoadManager

# Single-Responsibility Save/Load Persistence & 16:9 Thumbnail Capture Engine:
# - Manages 1 Autosave slot ("autosave") + 5 Manual Save slots ("slot_1".."slot_5") under `user://saves/`
# - Saves complete game state (scene, player pos/facing, flags, inventory, visited scenes, hint tier)
#   alongside a crisp 16:9 live viewport PNG thumbnail (`384x216`)
# - Strictly isolated from polluting real user saves during `--qa-capture` (`user://saves_qa_temp`)!

const SAVE_DIR := "user://saves"
const QA_SAVE_DIR := "user://saves_qa_temp"
const SLOT_IDS: Array[String] = ["autosave", "slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]
const THUMB_W := 384
const THUMB_H := 216

var qa_mode := false
var cached_world_thumb: Image = null


func _init() -> void:
	qa_mode = ("--qa-capture" in OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute(_base_dir())


func _base_dir() -> String:
	return QA_SAVE_DIR if qa_mode else SAVE_DIR


func _json_path(slot_id: String) -> String:
	return "%s/%s.json" % [_base_dir(), slot_id]


func _thumb_path(slot_id: String) -> String:
	return "%s/%s.png" % [_base_dir(), slot_id]


func slot_display_name(slot_id: String) -> String:
	if slot_id == "autosave":
		return "Autosave"
	if slot_id.begins_with("slot_"):
		return "Log %s" % slot_id.substr(5)
	return slot_id


func capture_viewport_thumbnail(main: Node) -> Image:
	if main == null or not is_instance_valid(main):
		return null
	var vp: Viewport = main.get_viewport()
	if vp == null:
		return null
	var tex := vp.get_texture()
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null or img.is_empty():
		return null
	var copy_img := img.duplicate()
	copy_img.resize(THUMB_W, THUMB_H, Image.INTERPOLATE_LANCZOS)
	cached_world_thumb = copy_img
	return copy_img


func _format_timestamp(dt: Dictionary) -> String:
	const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var m_idx := clampi(int(dt.get("month", 1)) - 1, 0, 11)
	var day := int(dt.get("day", 1))
	var hr := int(dt.get("hour", 0))
	var mn := int(dt.get("minute", 0))
	var ampm := "PM" if hr >= 12 else "AM"
	var hr12 := hr % 12
	if hr12 == 0:
		hr12 = 12
	return "%s %02d · %d:%02d %s" % [MONTHS[m_idx], day, hr12, mn, ampm]


func save_slot(main: Node, slot_id: String, thumb_override: Image = null) -> bool:
	if not (slot_id in SLOT_IDS):
		return false
	DirAccess.make_dir_recursive_absolute(_base_dir())

	var cfg: Dictionary = main.scene_configs.get(main.current_scene_id, {})
	var loc_name := str(cfg.get("title", main.current_scene_id.capitalize()))
	var objs := GameData.get_objectives(main.flags)
	var done_cnt := 0
	for o in objs:
		if bool(o.get("done", false)):
			done_cnt += 1

	var now_unix := int(Time.get_unix_time_from_system())
	var dt := Time.get_datetime_dict_from_system()
	var inv_arr: Array = []
	for iid in main.inventory:
		inv_arr.append(str(iid))

	var payload := {
		"version": 1,
		"slot_id": slot_id,
		"is_autosave": (slot_id == "autosave"),
		"scene_id": str(main.current_scene_id),
		"location_title": loc_name,
		"player_pos": [roundf(main.player_pos.x * 10.0) / 10.0, roundf(main.player_pos.y * 10.0) / 10.0],
		"player_facing": str(main.player_facing),
		"flags": main.flags.duplicate(true),
		"inventory": inv_arr,
		"visited_scenes": main.visited_scenes.duplicate(true),
		"hint_tier": int(main.hint_tier),
		"objectives_done": done_cnt,
		"objectives_total": objs.size(),
		"saved_at_unix": now_unix,
		"saved_at_label": _format_timestamp(dt),
	}

	var f := FileAccess.open(_json_path(slot_id), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()

	var img := thumb_override if thumb_override != null else (cached_world_thumb if cached_world_thumb != null else capture_viewport_thumbnail(main))
	if img != null and not img.is_empty():
		img.save_png(_thumb_path(slot_id))
	return true


func read_slot_meta(slot_id: String) -> Dictionary:
	var jp := _json_path(slot_id)
	if not FileAccess.file_exists(jp):
		return {}
	var txt := FileAccess.get_file_as_string(jp)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	return {}


func load_slot_thumbnail(slot_id: String) -> ImageTexture:
	var tp := _thumb_path(slot_id)
	if not FileAccess.file_exists(tp):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(tp))
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func delete_slot(slot_id: String) -> void:
	if slot_id == "autosave":
		return
	var jp := ProjectSettings.globalize_path(_json_path(slot_id))
	var tp := ProjectSettings.globalize_path(_thumb_path(slot_id))
	if FileAccess.file_exists(_json_path(slot_id)):
		DirAccess.remove_absolute(jp)
	if FileAccess.file_exists(_thumb_path(slot_id)):
		DirAccess.remove_absolute(tp)


func get_latest_save_slot() -> String:
	var best_slot := ""
	var best_ts := -1
	for sid in SLOT_IDS:
		var m := read_slot_meta(sid)
		if m.is_empty():
			continue
		var ts := int(m.get("saved_at_unix", 0))
		if ts > best_ts:
			best_ts = ts
			best_slot = sid
	return best_slot


func has_any_save() -> bool:
	return get_latest_save_slot() != ""


func restore_slot(main: Node, slot_id: String) -> bool:
	var data := read_slot_meta(slot_id)
	if data.is_empty():
		return false

	if main.audio:
		main.audio.stop_voice()
	if main.dialogue_panel:
		main.dialogue_panel.hide_speech()
	main._hide_choices()
	main._select_item("")
	main._cancel_pending_walk()
	if main.kb_nav:
		main.kb_nav.reset_all_state()
	if main.settings_overlay:
		main.settings_overlay.visible = false
	if main.save_load_modal:
		main.save_load_modal.close()
	if main.top_drawer:
		main.top_drawer.visible = true
		main.top_drawer.peek(2.6)
	main.player_forced_emotion = ""

	var base_flags := GameData.create_initial_flags()
	var saved_flags: Variant = data.get("flags", {})
	if saved_flags is Dictionary:
		for k in (saved_flags as Dictionary).keys():
			base_flags[k] = saved_flags[k]
	main.flags = base_flags

	var new_inv: Array[String] = []
	var raw_inv: Variant = data.get("inventory", [])
	if raw_inv is Array:
		for raw_id in (raw_inv as Array):
			var iid := str(raw_id)
			if GameData.INVENTORY_ITEMS.has(iid) and not (iid in new_inv):
				new_inv.append(iid)
	main.inventory.assign(new_inv)

	var raw_vis: Variant = data.get("visited_scenes", {})
	main.visited_scenes = (raw_vis as Dictionary).duplicate(true) if raw_vis is Dictionary else {}
	main.hint_tier = int(data.get("hint_tier", 0))

	var fallback_scene := GameData.START_SCENE_ID
	var scene_id := str(data.get("scene_id", fallback_scene))
	if not main.scene_configs.has(scene_id):
		scene_id = fallback_scene

	var cfg: Dictionary = main.scene_configs[scene_id]
	main.audio.start_music(str(cfg.get("music_theme", "terrace")))
	await main.load_scene(scene_id, "", true)

	var pos_arr: Variant = data.get("player_pos", [])
	var saved_facing := str(data.get("player_facing", "right"))
	if pos_arr is Array and (pos_arr as Array).size() >= 2:
		var poly: PackedVector2Array = cfg["walk_poly"]
		var raw_p := Vector2(float(pos_arr[0]), float(pos_arr[1]))
		main._place_player(WalkboxHelper.clamp_to_poly(raw_p, poly), saved_facing)
	main._render_inventory()
	main._show_toast("Loaded — %s" % str(data.get("location_title", scene_id.capitalize())))
	return true
