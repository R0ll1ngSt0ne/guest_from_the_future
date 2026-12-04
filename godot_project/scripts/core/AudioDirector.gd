extends Node
class_name AudioDirector

# Data-Driven Multi-Movement iMUSE Crossfade Music, Ambience, SFX & Rhubarb Lip-Sync Audio Director!
# - Reads music suites from `GameData.MUSIC_THEMES` and ambience loops from `GameData.AMBIENCE_TRACKS`
# - Automatic 3.5-second crossfade into the next movement before each track finishes (ZERO hard loops!)
# - Hardware-latency-compensated Rhubarb Lip Sync v1.14.0 Preston Blair viseme lookup (`A..H, X`)
# - Persists user volume & mute settings in `user://settings.cfg` (skip saving in `--qa-capture` via `save_cfg=false`!)

var decks: Array[AudioStreamPlayer] = []
var active_deck := 0
var stream_cache: Dictionary = {}
var suite_indices: Dictionary = {}
var music_started := false
var crossfading_next := false
var active_fade_tween: Tween = null
var active_amb_tween: Tween = null

var amb_players: Dictionary = {}
var vo_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var sfx_player_2: AudioStreamPlayer
var footstep_player: AudioStreamPlayer
var footstep_2d: AudioStreamPlayer2D
var _footstep_rr := 0

var manifest: Dictionary = {}
var lipsync_data: Dictionary = {}
var rhubarb_data: Dictionary = {}
var current_theme := "terrace"
var current_vo_id := ""
var current_rhubarb_key := ""
var muted := false
var is_speaking := false

# User-configurable audio balance (0.0 .. 1.0 linear, persisted in user://settings.cfg)
var master_volume := 1.0
var music_volume := 0.85
var voice_volume := 1.0
var sfx_volume := 0.90

const MUSIC_BASE_DB := -13.5
const MUSIC_DUCK_DB := -21.0
const AMB_BASE_DB := -11.5
const SILENT_DB := -60.0
const AUTO_XFADE_LEAD_SEC := 4.0
const SETTINGS_CFG_PATH := "user://settings.cfg"


func _ready() -> void:
	_load_json_data()
	_load_audio_settings()

	for k in GameData.MUSIC_THEMES.keys():
		suite_indices[str(k)] = 0

	for _i in range(2):
		var d := AudioStreamPlayer.new()
		d.volume_db = SILENT_DB
		add_child(d)
		decks.append(d)

	for amb_id in GameData.AMBIENCE_TRACKS.keys():
		var a := AudioStreamPlayer.new()
		a.stream = _load_mp3(str(GameData.AMBIENCE_TRACKS[amb_id]), true)
		a.volume_db = SILENT_DB
		add_child(a)
		amb_players[str(amb_id)] = a

	vo_player = AudioStreamPlayer.new()
	vo_player.volume_db = _effective_vo_db()
	add_child(vo_player)

	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = _effective_sfx_db(-3.0)
	add_child(sfx_player)

	sfx_player_2 = AudioStreamPlayer.new()
	sfx_player_2.volume_db = _effective_sfx_db(-3.0)
	add_child(sfx_player_2)

	footstep_player = AudioStreamPlayer.new()
	footstep_player.volume_db = _effective_sfx_db(-12.0)
	add_child(footstep_player)

	footstep_2d = AudioStreamPlayer2D.new()
	footstep_2d.volume_db = _effective_sfx_db(-12.0)
	footstep_2d.max_distance = 1900.0
	footstep_2d.attenuation = 0.65
	footstep_2d.panning_strength = 1.25
	add_child(footstep_2d)

	_apply_master_bus()


func _vol_db(v: float) -> float:
	if v <= 0.005:
		return SILENT_DB
	return linear_to_db(clampf(v, 0.005, 1.5))


func _effective_music_db(ducked: bool) -> float:
	if music_volume <= 0.005:
		return SILENT_DB
	return (MUSIC_DUCK_DB if ducked else MUSIC_BASE_DB) + _vol_db(music_volume)


func _effective_vo_db() -> float:
	if voice_volume <= 0.005:
		return SILENT_DB
	return _vol_db(voice_volume)


func _effective_sfx_db(base_db := -3.0) -> float:
	if sfx_volume <= 0.005:
		return SILENT_DB
	return base_db + _vol_db(sfx_volume)


func _effective_amb_db() -> float:
	if sfx_volume <= 0.005:
		return SILENT_DB
	return AMB_BASE_DB + _vol_db(sfx_volume)


func _apply_master_bus() -> void:
	if master_volume <= 0.005:
		AudioServer.set_bus_volume_db(0, SILENT_DB)
	else:
		AudioServer.set_bus_volume_db(0, _vol_db(master_volume))
	AudioServer.set_bus_mute(0, muted)


func set_volumes(p_master: float, p_music: float, p_voice: float, p_sfx: float, save_cfg := true) -> void:
	master_volume = clampf(p_master, 0.0, 1.0)
	music_volume = clampf(p_music, 0.0, 1.0)
	voice_volume = clampf(p_voice, 0.0, 1.0)
	sfx_volume = clampf(p_sfx, 0.0, 1.0)
	_apply_master_bus()

	if vo_player:
		vo_player.volume_db = _effective_vo_db()
	if not decks.is_empty():
		var p: AudioStreamPlayer = decks[active_deck]
		if p and p.playing and not crossfading_next:
			p.volume_db = _effective_music_db(is_speaking)
	if music_started:
		for k in amb_players.keys():
			var ks := str(k)
			var a: AudioStreamPlayer = amb_players[k]
			a.volume_db = _effective_amb_db() if ks == current_theme else SILENT_DB
	if save_cfg:
		_save_audio_settings()


func _load_audio_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_CFG_PATH) == OK:
		master_volume = clampf(float(cf.get_value("audio", "master", 1.0)), 0.0, 1.0)
		music_volume = clampf(float(cf.get_value("audio", "music", 0.85)), 0.0, 1.0)
		voice_volume = clampf(float(cf.get_value("audio", "voice", 1.0)), 0.0, 1.0)
		sfx_volume = clampf(float(cf.get_value("audio", "sfx", 0.90)), 0.0, 1.0)
		muted = bool(cf.get_value("audio", "muted", false))


func _save_audio_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_CFG_PATH)
	cf.set_value("audio", "master", master_volume)
	cf.set_value("audio", "music", music_volume)
	cf.set_value("audio", "voice", voice_volume)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.set_value("audio", "muted", muted)
	cf.save(SETTINGS_CFG_PATH)


func _process(_delta: float) -> void:
	if not music_started or crossfading_next or decks.size() < 2:
		return
	var cur_p: AudioStreamPlayer = decks[active_deck]
	if not cur_p.playing or cur_p.stream == null:
		return
	var total_len := cur_p.stream.get_length()
	if total_len <= AUTO_XFADE_LEAD_SEC + 2.0:
		return
	var pos := cur_p.get_playback_position()
	if pos >= total_len - AUTO_XFADE_LEAD_SEC:
		crossfading_next = true
		var tracks: Array = GameData.MUSIC_THEMES.get(current_theme, [])
		if tracks.size() > 1:
			var next_idx: int = (int(suite_indices.get(current_theme, 0)) + 1) % tracks.size()
			suite_indices[current_theme] = next_idx
			_crossfade_to_path(str(tracks[next_idx]), 3.5)
		elif not tracks.is_empty():
			_crossfade_to_path(str(tracks[0]), 2.5)


func _load_json_data() -> void:
	var mf_path := "res://assets/audio/vo_manifest.json"
	if FileAccess.file_exists(mf_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(mf_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			manifest = parsed

	var ls_path := "res://assets/audio/lipsync.json"
	if FileAccess.file_exists(ls_path):
		var parsed2: Variant = JSON.parse_string(FileAccess.get_file_as_string(ls_path))
		if typeof(parsed2) == TYPE_DICTIONARY:
			lipsync_data = parsed2

	var rh_path := "res://assets/audio/rhubarb_lipsync.json"
	if FileAccess.file_exists(rh_path):
		var parsed3: Variant = JSON.parse_string(FileAccess.get_file_as_string(rh_path))
		if typeof(parsed3) == TYPE_DICTIONARY:
			rhubarb_data = parsed3


func _load_mp3(path: String, should_loop: bool) -> AudioStreamMP3:
	if path == "":
		return null
	var cache_key := "%s|%s" % [path, str(should_loop)]
	if stream_cache.has(cache_key):
		return stream_cache[cache_key]
	if not FileAccess.file_exists(path):
		return null
	var data := FileAccess.get_file_as_bytes(path)
	var stream := AudioStreamMP3.new()
	stream.data = data
	stream.loop = should_loop
	stream_cache[cache_key] = stream
	return stream


func start_music(theme: String) -> void:
	music_started = true
	for k in amb_players.keys():
		var a: AudioStreamPlayer = amb_players[k]
		if a.stream and not a.playing:
			a.play()
	set_theme(theme)


func set_theme(theme: String) -> void:
	var prev_theme := current_theme
	current_theme = theme
	if not music_started:
		return
	var tracks: Array = GameData.MUSIC_THEMES.get(theme, [])
	var idx: int = int(suite_indices.get(theme, 0)) % maxi(1, tracks.size())
	var track_path: String = str(tracks[idx]) if not tracks.is_empty() else ""

	var cur_p: AudioStreamPlayer = decks[active_deck]
	if prev_theme != theme or not cur_p.playing:
		_crossfade_to_path(track_path, 1.5)

	if active_amb_tween and active_amb_tween.is_valid():
		active_amb_tween.kill()
	if not amb_players.is_empty():
		active_amb_tween = create_tween().set_parallel(true)
		for k in amb_players.keys():
			var a: AudioStreamPlayer = amb_players[k]
			var target_amb := _effective_amb_db() if str(k) == theme else SILENT_DB
			active_amb_tween.tween_property(a, "volume_db", target_amb, 1.2)


func _crossfade_to_path(path: String, xfade_sec := 1.8) -> void:
	if path == "" or decks.size() < 2:
		crossfading_next = false
		return
	var stream := _load_mp3(path, false)
	if stream == null:
		crossfading_next = false
		return
	var old_idx := active_deck
	var new_idx := 1 - active_deck
	active_deck = new_idx

	var old_p: AudioStreamPlayer = decks[old_idx]
	var new_p: AudioStreamPlayer = decks[new_idx]
	new_p.stop()
	new_p.stream = stream
	new_p.volume_db = SILENT_DB
	new_p.play()

	if active_fade_tween and active_fade_tween.is_valid():
		active_fade_tween.kill()
	var target_db := _effective_music_db(is_speaking)
	active_fade_tween = create_tween().set_parallel(true)
	active_fade_tween.tween_property(new_p, "volume_db", target_db, xfade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	active_fade_tween.tween_property(old_p, "volume_db", SILENT_DB, xfade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	active_fade_tween.finished.connect(func():
		if active_deck != old_idx:
			old_p.stop()
		crossfading_next = false
	)


func set_muted(m: bool, save_cfg := true) -> void:
	muted = m
	AudioServer.set_bus_mute(0, muted)
	if save_cfg:
		_save_audio_settings()


func get_subtitle(line_id: String) -> String:
	if manifest.has(line_id):
		return str(manifest[line_id].get("subtitle", ""))
	return ""


func get_speaker(line_id: String) -> String:
	if manifest.has(line_id):
		return str(manifest[line_id].get("speaker", "alisa"))
	return "alisa"


func stop_voice() -> void:
	if vo_player and vo_player.playing:
		vo_player.stop()
	is_speaking = false
	current_vo_id = ""
	current_rhubarb_key = ""
	_restore_music_duck()


func _duck_music() -> void:
	if not decks.is_empty():
		var p: AudioStreamPlayer = decks[active_deck]
		if p and p.playing:
			create_tween().tween_property(p, "volume_db", _effective_music_db(true), 0.25)


func _restore_music_duck() -> void:
	if not decks.is_empty():
		var p: AudioStreamPlayer = decks[active_deck]
		if p and p.playing:
			create_tween().tween_property(p, "volume_db", _effective_music_db(false), 0.45)


func play_voice(line_id: String) -> void:
	stop_voice()
	var path := "res://assets/audio/vo/%s.mp3" % line_id
	var stream := _load_mp3(path, false)
	if stream == null:
		await get_tree().create_timer(1.8).timeout
		return
	current_vo_id = line_id
	current_rhubarb_key = line_id
	is_speaking = true
	_duck_music()
	vo_player.volume_db = _effective_vo_db()
	vo_player.stream = stream
	vo_player.play()
	while vo_player.playing and current_vo_id == line_id:
		await get_tree().process_frame
	if current_vo_id == line_id:
		is_speaking = false
		current_vo_id = ""
		current_rhubarb_key = ""
		_restore_music_duck()


# True Rhubarb Lip Sync v1.14.0 Preston Blair Phonetic Viseme Lookup (A, B, C, D, E, F, G, H, X)
# Compensates for AudioServer mix jitter + hardware output latency + 45ms visual anticipation!
func get_rhubarb_viseme() -> String:
	if not is_speaking or not vo_player.playing or current_vo_id == "":
		return "X"
	var mix_delta := AudioServer.get_time_since_last_mix()
	var latency := AudioServer.get_output_latency()
	var t := maxf(0.0, vo_player.get_playback_position() + mix_delta - latency + 0.045)
	var lookup_key := current_rhubarb_key if current_rhubarb_key != "" else current_vo_id
	if rhubarb_data.has(lookup_key):
		var cues: Array = rhubarb_data[lookup_key].get("cues", [])
		for cue in cues:
			if t >= float(cue["s"]) and t < float(cue["e"]):
				return str(cue["v"])
		return "X"
	if lipsync_data.has(current_vo_id):
		var frames: Array = lipsync_data[current_vo_id]
		var idx := int(t * 24.0)
		if idx >= 0 and idx < frames.size():
			return "C" if float(frames[idx]) > 0.15 else "X"
	return "C"


func get_mouth_level() -> int:
	var v := get_rhubarb_viseme()
	if v == "X" or v == "A":
		return 0
	if v in ["D", "C", "E"]:
		return 2
	return 1


func is_mouth_open() -> bool:
	return get_mouth_level() > 0


func load_mp3(path: String, should_loop: bool) -> AudioStreamMP3:
	return _load_mp3(path, should_loop)


func get_sfx_db(base_db := -3.0) -> float:
	return _effective_sfx_db(base_db)


func play_sfx(sfx_name: String, vol_db := -3.0) -> void:
	var stream := _load_mp3("res://assets/audio/sfx/%s.mp3" % sfx_name, false)
	if stream:
		var target_p := sfx_player if not sfx_player.playing else sfx_player_2
		target_p.stream = stream
		target_p.volume_db = _effective_sfx_db(vol_db)
		target_p.play()


func play_footstep(world_pos: Vector2, vol_db := -21.0) -> void:
	var idx := _footstep_rr % 4
	_footstep_rr += 1
	var stream := _load_mp3("res://assets/audio/sfx/footstep_stone_%d.mp3" % idx, false)
	if stream == null or footstep_2d == null:
		return
	footstep_2d.global_position = world_pos
	footstep_2d.stream = stream
	footstep_2d.pitch_scale = randf_range(0.94, 1.06)
	footstep_2d.volume_db = _effective_sfx_db(vol_db)
	footstep_2d.play()
