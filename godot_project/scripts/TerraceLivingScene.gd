extends Node2D
class_name TerraceLivingScene

# Modular Living-World Controller for Scene 01 (CosmoZoo Arrival Terrace).
# Strictly adheres to monotonic 2.5D depth ordering and separated asset layers:
#   z=4  : Separated building-free distant valley vegetation (subtle 1.15px wind shader — 0.00px on balconies!)
#   z=6  : Organic non-ant Omni watercolor citizens strolling, pairing & pausing on cleaned marble plaza & stairs
#   z=10 : Exposure-locked tight-matte curved watercolor monorail (ZERO horizontal boundary cutline!)
#   z=14 : Midground far hover-taxi (strictly IN FRONT OF distant starship & ringed planet!)
#   z=16 : Midground near hover-taxi (strictly IN FRONT OF distant starship & ringed planet!)
#   z=22 : Pixel-frozen brass balustrade filigree + stone curb + sunlit terrace walkway
#   z=28 : Close foreground left conservatory stone pillar & planters (occludes monorail & sky taxis!)
#   z=29 : Separated left conservatory hanging vines & palm fronds (gentle 1.8px wind shader!)
#   z=60/62 (mounted on parent fg_occluder_layer): Tier 4 pink flowers & broad green leaves (2.4px wind shader)

const ASSETS_DIR := "res://assets/scenes/"

var _fg_parent: Node2D = null
var _audio: AudioDirector = null
var _fg_sprites: Array[Sprite2D] = []
var _wind_shader: Shader = null

# Monorail state + object-attached 2D spatial audio (organic infrequent timetable!)
var _mono_sprite: Sprite2D = null
var _mono_entry_tex: Texture2D = null
var _mono_frames: Array[Texture2D] = []
var _mono_t := 0.0
var _mono_wait := 0.0
var _mono_active := false
var _mono_audio: AudioStreamPlayer2D = null
var _mono_sfx_played := false
const MONO_FPS := 24.0
const MONO_ENTRY_DUR := 0.65
const MONO_WAIT_MIN := 26.0
const MONO_WAIT_MAX := 48.0

# Midground hover-taxis (strictly IN FRONT OF starship & planet, BEHIND left conservatory pillar!)
var _taxi_far: Sprite2D = null
var _taxi_near: Sprite2D = null
var _taxi_states: Array[Dictionary] = []
var _qa_mode := false
var _demo_mode := false
# Calm futuristic CosmoZoo ambient spatial emitters (spaceport hum + periodic biodome chimes/calls)
var _spaceport_hum: AudioStreamPlayer2D = null
var _zoo_emitters: Array[Dictionary] = []

# Organic spaceport plaza citizens (non-uniform pacing, occasional pairs & scenic pauses!)
var _cit_frames: Array = []  # [3][48] of AtlasTexture
var _walkers: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

# Real frame-animated Veo 3.1 botanical atlases (ZERO cheap wavy shaders on close plants or wall vines!)
var _plant_anims: Array[Dictionary] = []  # {sprite, frames, fps, t}

# Subtle click-to-walk ground pulse indicator
var _click_ring_pos := Vector2.ZERO
var _click_ring_t := 99.0
var prof_rrrr_npc: ProfRrrrNpc = null


func setup(fg_occluder_layer: Node2D, audio_dir: AudioDirector = null, actor_parent: Node2D = null, scene_cfg: Dictionary = {}) -> void:
	_fg_parent = fg_occluder_layer
	_audio = audio_dir
	_qa_mode = ("--qa-capture" in OS.get_cmdline_user_args())
	_demo_mode = ("--demo-record" in OS.get_cmdline_user_args())
	if _qa_mode:
		_rng.seed = 208401
	elif _demo_mode:
		_rng.seed = 208402
	else:
		_rng.randomize()
	if ResourceLoader.exists("res://shaders/wind_sway_2d.gdshader"):
		_wind_shader = load("res://shaders/wind_sway_2d.gdshader")
	_build_layers()
	_setup_spatial_sfx()
	_init_traffic_schedules()
	_load_monorail_atlas()
	_load_citizen_atlases()
	_spawn_organic_plaza_citizens()
	if actor_parent != null and not scene_cfg.is_empty():
		prof_rrrr_npc = ProfRrrrNpc.new()
		prof_rrrr_npc.name = "ProfRrrrNpc"
		actor_parent.add_child(prof_rrrr_npc)
		prof_rrrr_npc.setup(scene_cfg, Vector2(1505.0, 916.0))


func _make_spatial_player(parent_node: Node, sfx_rel: String, pitch: float, max_dist: float, pan_str: float) -> AudioStreamPlayer2D:
	if _audio == null or parent_node == null:
		return null
	var st := _audio.load_mp3("res://assets/audio/sfx/%s.mp3" % sfx_rel, false)
	if st == null:
		return null
	var p := AudioStreamPlayer2D.new()
	p.stream = st
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.attenuation = 0.72
	p.panning_strength = pan_str
	p.volume_db = AudioDirector.SILENT_DB
	parent_node.add_child(p)
	return p


func _setup_spatial_sfx() -> void:
	_mono_audio = _make_spatial_player(self, "monorail_glide", 1.0, 2100.0, 1.4)
	# Calm distant orbital spaceport velvet hum anchored right at the starship gantry (1690, 195)
	if _audio != null:
		var hum_st := _audio.load_mp3("res://assets/audio/sfx/cosmozoo_spaceport_hum.mp3", true)
		if hum_st != null:
			_spaceport_hum = AudioStreamPlayer2D.new()
			_spaceport_hum.stream = hum_st
			_spaceport_hum.position = Vector2(1690.0, 195.0)
			_spaceport_hum.max_distance = 2400.0
			_spaceport_hum.attenuation = 0.65
			_spaceport_hum.panning_strength = 0.85
			_spaceport_hum.volume_db = _audio.get_sfx_db(-25.0)
			add_child(_spaceport_hum)
			_spaceport_hum.play()
	# Occasional serene CosmoZoo biodome harmonic chimes & soft distant exotic garden calls
	_zoo_emitters.clear()
	var chime_p := _make_spatial_player(self, "cosmozoo_dome_chime", 0.98, 2200.0, 1.0)
	if chime_p != null:
		chime_p.position = Vector2(1060.0, 320.0)
		_zoo_emitters.append({"player": chime_p, "base_db": -26.0, "wmin": 22.0, "wmax": 42.0, "wait": 6.5 if _demo_mode else _rng.randf_range(8.0, 18.0), "x0": 820.0, "x1": 1340.0, "y": 330.0})
	var calls_p := _make_spatial_player(self, "cosmozoo_exotic_calls", 1.0, 2200.0, 1.1)
	if calls_p != null:
		calls_p.position = Vector2(1180.0, 360.0)
		_zoo_emitters.append({"player": calls_p, "base_db": -24.0, "wmin": 18.0, "wmax": 36.0, "wait": 12.8 if _demo_mode else _rng.randf_range(4.0, 12.0), "x0": 760.0, "x1": 1460.0, "y": 360.0})


func _init_traffic_schedules() -> void:
	_mono_active = _qa_mode
	_mono_t = 0.0
	_mono_wait = 0.0 if _qa_mode else (1.8 if _demo_mode else _rng.randf_range(4.0, 9.0))
	if _mono_sprite != null:
		_mono_sprite.visible = false
	_taxi_states.clear()
	if _taxi_near != null:
		_taxi_near.visible = false
		var na := _make_spatial_player(_taxi_near, "hover_taxi_pass", 0.96, 1950.0, 1.35)
		_taxi_states.append({
			"sprite": _taxi_near, "audio": na, "base_db": -16.0, "base_pitch": 0.96,
			"x0": 315.0, "x1": 1960.0, "y0": 58.0, "y1": 30.0, "y_jit": 12.0,
			"dur_min": 5.6, "dur_max": 7.6, "wait_min": 10.0, "wait_max": 28.0,
			"bob_hz": 1.4, "bob_phase": 0.0,
			"active": _qa_mode, "t": 0.25 if _qa_mode else 0.0,
			"dur": 6.2, "wait": 0.0 if _qa_mode else (3.6 if _demo_mode else _rng.randf_range(2.5, 8.0)), "y_off": 0.0,
		})
	if _taxi_far != null:
		_taxi_far.visible = false
		var fa := _make_spatial_player(_taxi_far, "hover_taxi_pass", 1.18, 2200.0, 1.25)
		_taxi_states.append({
			"sprite": _taxi_far, "audio": fa, "base_db": -23.0, "base_pitch": 1.18,
			"x0": 1945.0, "x1": 345.0, "y0": 162.0, "y1": 92.0, "y_jit": 10.0,
			"dur_min": 6.4, "dur_max": 8.8, "wait_min": 14.0, "wait_max": 34.0,
			"bob_hz": 1.2, "bob_phase": 1.1,
			"active": _qa_mode, "t": 0.35 if _qa_mode else 0.0,
			"dur": 7.0, "wait": 0.0 if _qa_mode else (10.5 if _demo_mode else _rng.randf_range(6.0, 15.0)), "y_off": 0.0,
		})


func cleanup() -> void:
	if prof_rrrr_npc != null and is_instance_valid(prof_rrrr_npc):
		prof_rrrr_npc.queue_free()
		prof_rrrr_npc = null
	for sp in _fg_sprites:
		if is_instance_valid(sp):
			sp.queue_free()
	_fg_sprites.clear()
	_plant_anims.clear()


func show_click_marker(world_pos: Vector2) -> void:
	_click_ring_pos = world_pos
	_click_ring_t = 0.0
	queue_redraw()


func _make_wind_mat(
	amp_px: float,
	speed: float,
	freq_x: float,
	freq_y: float,
	phase_off: float,
	pin_mode: int,
	pin_y_base: float = 1.0,
	pin_y_tip: float = 0.0
) -> ShaderMaterial:
	if _wind_shader == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = _wind_shader
	mat.set_shader_parameter("amp_px", amp_px)
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("freq_x", freq_x)
	mat.set_shader_parameter("freq_y", freq_y)
	mat.set_shader_parameter("phase_offset", phase_off)
	mat.set_shader_parameter("pin_mode", pin_mode)
	mat.set_shader_parameter("pin_y_base", pin_y_base)
	mat.set_shader_parameter("pin_y_tip", pin_y_tip)
	return mat


func _load_tex(rel: String) -> Texture2D:
	var p := ASSETS_DIR + rel
	if ResourceLoader.exists(p):
		return load(p)
	if FileAccess.file_exists(p):
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		if img:
			return ImageTexture.create_from_image(img)
	return null


func _add_layer_sprite(rel: String, z: int, mat: ShaderMaterial = null, target_parent: Node2D = null) -> Sprite2D:
	var tex := _load_tex(rel)
	if tex == null:
		return null
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sp.z_index = z
	if mat != null:
		sp.material = mat
	var par := target_parent if target_parent != null else self
	par.add_child(sp)
	if target_parent != null:
		_fg_sprites.append(sp)
	return sp


func _add_animated_plant_atlas(sub_dir: String, z: int, target_parent: Node2D = null, phase_off: float = 0.0) -> void:
	var dir_res := ASSETS_DIR + sub_dir + "/"
	var frames := _load_atlas_frames(dir_res)
	if frames.is_empty():
		return
	var pos := Vector2.ZERO
	var fps := 14.0
	var jpath := dir_res + "atlas.json"
	if FileAccess.file_exists(jpath):
		var f := FileAccess.open(jpath, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(d) == TYPE_DICTIONARY:
			var wp: Array = (d as Dictionary).get("world_pos", [0.0, 0.0])
			if wp.size() >= 2:
				pos = Vector2(float(wp[0]), float(wp[1]))
			fps = float((d as Dictionary).get("fps", 14.0))
	var sp := Sprite2D.new()
	sp.centered = false
	sp.position = pos
	sp.texture = frames[0]
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sp.z_index = z
	var par := target_parent if target_parent != null else self
	par.add_child(sp)
	if target_parent != null:
		_fg_sprites.append(sp)
	_plant_anims.append({"sprite": sp, "frames": frames, "fps": fps, "t": phase_off})


func _build_layers() -> void:
	# z=4: Separated building-free distant valley vegetation ONLY (ultra-subtle 0.75px distant canopy whisper — 0.00px on balconies/walls!)
	_add_layer_sprite("scene_01_veg_distant.png", 4, _make_wind_mat(0.75, 0.55, 0.0014, 0.0012, 0.0, 0))

	# z=10: Monorail carrier node
	_mono_sprite = Sprite2D.new()
	_mono_sprite.name = "MonorailSprite"
	_mono_sprite.centered = false
	_mono_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mono_sprite.z_index = 10
	add_child(_mono_sprite)
	_mono_entry_tex = _load_tex("scene_01_monorail_entry.png")

	# z=14 & z=16: Midground Hover-Taxis (1:1 native 1080p Style A watercolor sprites, scale=1.0 Mip-0, ZERO shader!) — strictly IN FRONT OF starship & planet!
	_taxi_far = _add_layer_sprite("scene_01_taxi_far.png", 14)
	_taxi_near = _add_layer_sprite("scene_01_taxi_near.png", 16)

	# z=22: Pixel-frozen brass balustrade filigree + stone curb + terrace floor
	_add_layer_sprite("scene_01_balustrade_overlay.png", 22)

	# z=28: 100% spotless vine-free left stone conservatory pillar & glass arch (layer_00) + frozen solid terracotta pots (0.00px sway!)
	_add_layer_sprite("scene_01_left_pillar.png", 28)

	# z=29: REAL Veo 3.1 42-frame animated creeping wall vine, hanging orange blossoms & potted palm fronds (ZERO shader warp!)
	_add_animated_plant_atlas("scene_01_anim_left_plants", 29, null, 0.0)

	# z=60/62 (on fg_occluder_layer, strictly IN FRONT OF Alisa z=40): REAL Veo 3.1 42-frame animated foreground pink flowers & broad leaves!
	if _fg_parent != null:
		_add_animated_plant_atlas("scene_01_anim_fg_flowers", 2, _fg_parent, 0.4)
		_add_animated_plant_atlas("scene_01_anim_fg_leaves", 4, _fg_parent, 1.1)


func _load_atlas_frames(dir_res: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var jpath := dir_res + "atlas.json"
	if not FileAccess.file_exists(jpath):
		return out
	var f := FileAccess.open(jpath, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return out
	var meta: Dictionary = d
	var orig_w := float(meta.get("orig_w", 960))
	var orig_h := float(meta.get("orig_h", 540))
	var pages: Array[Texture2D] = []
	for pname in meta.get("pages", []):
		var pp := dir_res + str(pname)
		if ResourceLoader.exists(pp):
			pages.append(load(pp))
		elif FileAccess.file_exists(pp):
			pages.append(ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(pp))))
	for fm in meta.get("frames", []):
		var pid := int(fm["p"])
		if pid < pages.size() and pages[pid] != null:
			var at := AtlasTexture.new()
			at.atlas = pages[pid]
			var fw := float(fm["w"])
			var fh := float(fm["h"])
			at.region = Rect2(float(fm["x"]), float(fm["y"]), fw, fh)
			at.margin = Rect2(float(fm["ox"]), float(fm["oy"]), orig_w - fw, orig_h - fh)
			at.filter_clip = true
			out.append(at)
	return out


func _load_monorail_atlas() -> void:
	_mono_frames = _load_atlas_frames(ASSETS_DIR + "scene_01_monorail/")


func _load_citizen_atlases() -> void:
	_cit_frames.clear()
	for ci in range(3):
		_cit_frames.append(_load_atlas_frames(ASSETS_DIR + "scene_01_citizens/citizen_%d/" % ci))


func _spawn_organic_plaza_citizens() -> void:
	if _cit_frames.is_empty() or (_cit_frames[0] as Array).is_empty():
		return
	# Pixel-verified flat white marble plaza deck (y=356..370), grand marble stair lanes
	# ((1682,353)->(1772,288) & (1716,353)->(1798,288)), and left sunlit ramp ((1452,430)->(1552,362)).
	# Strictly zero walkers on vertical retaining wall below y=372!
	# Natural atmospheric clusters (strolling pairs & small groups, matching the painted gantry crowd!)
	# Strictly on flat white marble plaza deck (y=356..370) & inside stair lanes (zero wall-walkers!).
	var specs := [
		# Strolling pair #1 on mid-left marble deck
		{"cit": 0, "p0": Vector2(1548, 366), "p1": Vector2(1915, 365), "h0": 18.5, "h1": 18.2, "spd": 16.5, "u": 0.18, "pause": true},
		{"cit": 1, "p0": Vector2(1548, 363), "p1": Vector2(1915, 362), "h0": 18.0, "h1": 17.8, "spd": 16.2, "u": 0.205, "pause": true},
		# Strolling pair #2 heading left across the sunlit plaza
		{"cit": 2, "p0": Vector2(1915, 360), "p1": Vector2(1545, 361), "h0": 17.6, "h1": 18.0, "spd": 18.8, "u": 0.33, "pause": false},
		{"cit": 0, "p0": Vector2(1915, 363), "p1": Vector2(1545, 364), "h0": 18.0, "h1": 18.3, "spd": 18.5, "u": 0.355, "pause": false},
		# Quiet conversational trio/pair near right deck
		{"cit": 1, "p0": Vector2(1552, 358), "p1": Vector2(1912, 357), "h0": 17.2, "h1": 17.0, "spd": 14.5, "u": 0.68, "pause": true},
		{"cit": 2, "p0": Vector2(1552, 362), "p1": Vector2(1912, 361), "h0": 17.8, "h1": 17.6, "spd": 14.2, "u": 0.71, "pause": true},
		# Grand marble staircase pair ascending & single visitor descending cleanly inside stair banisters
		{"cit": 2, "p0": Vector2(1686, 352), "p1": Vector2(1772, 288), "h0": 16.8, "h1": 13.0, "spd": 12.8, "u": 0.34, "pause": true},
		{"cit": 1, "p0": Vector2(1698, 352), "p1": Vector2(1782, 288), "h0": 16.6, "h1": 13.0, "spd": 12.5, "u": 0.39, "pause": true},
		{"cit": 0, "p0": Vector2(1796, 288), "p1": Vector2(1716, 352), "h0": 13.0, "h1": 16.8, "spd": 14.2, "u": 0.66, "pause": false},
		# Left sunlit marble access ramp visitor
		{"cit": 1, "p0": Vector2(1456, 424), "p1": Vector2(1552, 362), "h0": 19.5, "h1": 18.0, "spd": 13.8, "u": 0.46, "pause": false},
	]
	for sp_cfg in specs:
		var root := Node2D.new()
		root.z_index = 6
		add_child(root)
		var sh := WalkboxHelper.make_soft_ground_shadow(5.5, 1.4, Color(0.24, 0.27, 0.36, 1.0), 0.22)
		sh.position = Vector2(-1.5, 0.5)
		root.add_child(sh)
		var spr := Sprite2D.new()
		spr.centered = true
		spr.offset = Vector2(0.0, -23.0)  # feet sit at y=49 in crisp 40x52 sprite (center y=26 -> -23)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.modulate = Color(0.92, 0.90, 0.92, 1.0)
		root.add_child(spr)
		var p0: Vector2 = sp_cfg["p0"]
		var p1: Vector2 = sp_cfg["p1"]
		_walkers.append({
			"node": root,
			"sprite": spr,
			"shadow": sh,
			"cit": int(sp_cfg["cit"]),
			"p0": p0,
			"p1": p1,
			"len": maxf(1.0, p0.distance_to(p1)),
			"h0": float(sp_cfg["h0"]),
			"h1": float(sp_cfg["h1"]),
			"spd": float(sp_cfg["spd"]),
			"u": float(sp_cfg["u"]),
			"phase": _rng.randf_range(0.0, 48.0),
			"can_pause": bool(sp_cfg["pause"]),
			"pause_timer": 0.0,
			"next_pause_u": _rng.randf_range(0.28, 0.72),
		})


func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	_step_monorail(dt)
	_step_taxis(dt)
	_step_cosmozoo_ambience(dt)
	_step_citizens(dt)
	_step_plant_anims(dt)
	if _click_ring_t < 0.65:
		_click_ring_t += dt
		queue_redraw()


func _step_cosmozoo_ambience(dt: float) -> void:
	if _audio == null:
		return
	if _spaceport_hum != null:
		_spaceport_hum.volume_db = _audio.get_sfx_db(-25.0)
	for em in _zoo_emitters:
		var p: AudioStreamPlayer2D = em["player"]
		if p == null or p.playing:
			continue
		em["wait"] = float(em["wait"]) - dt
		if float(em["wait"]) <= 0.0:
			p.position = Vector2(_rng.randf_range(float(em["x0"]), float(em["x1"])), float(em["y"]))
			p.pitch_scale = _rng.randf_range(0.95, 1.05)
			p.volume_db = _audio.get_sfx_db(float(em["base_db"]))
			p.play()
			em["wait"] = _rng.randf_range(float(em["wmin"]), float(em["wmax"]))


func _step_plant_anims(dt: float) -> void:
	for pa in _plant_anims:
		var frames: Array = pa["frames"]
		if frames.is_empty():
			continue
		pa["t"] = fposmod(float(pa["t"]) + dt * float(pa["fps"]), float(frames.size()))
		var sp: Sprite2D = pa["sprite"]
		if is_instance_valid(sp):
			sp.texture = frames[int(floor(float(pa["t"]))) % frames.size()]


func _step_monorail(dt: float) -> void:
	if _mono_sprite == null or _mono_frames.is_empty():
		return
	if not _mono_active:
		_mono_sprite.visible = false
		if _mono_audio != null and _mono_audio.playing:
			_mono_audio.stop()
		_mono_wait -= dt
		if _mono_wait <= 0.0:
			_mono_active = true
			_mono_t = 0.0
			_mono_sfx_played = false
			if _mono_audio != null:
				_mono_audio.pitch_scale = _rng.randf_range(0.97, 1.03)
		return

	var clip_dur := float(_mono_frames.size()) / MONO_FPS
	var active_dur := MONO_ENTRY_DUR + clip_dur
	_mono_t += dt
	if _mono_t >= active_dur:
		_mono_active = false
		_mono_sprite.visible = false
		_mono_wait = 2.4 if _qa_mode else _rng.randf_range(MONO_WAIT_MIN, MONO_WAIT_MAX)
		if _mono_audio != null and _mono_audio.playing:
			_mono_audio.stop()
		return

	if _mono_t < MONO_ENTRY_DUR:
		if _mono_entry_tex != null:
			var u := _mono_t / MONO_ENTRY_DUR
			_mono_sprite.visible = true
			_mono_sprite.texture = _mono_entry_tex
			_mono_sprite.position = Vector2(lerpf(142.0, 438.0, u), lerpf(116.0, 138.0, u))
	else:
		var fi := clampi(int(floor((_mono_t - MONO_ENTRY_DUR) * MONO_FPS)), 0, _mono_frames.size() - 1)
		_mono_sprite.visible = true
		_mono_sprite.texture = _mono_frames[fi]
		_mono_sprite.position = Vector2(456.0, 20.0)

	# Object-tracked stereo panning & distance envelope along the curved viaduct!
	if _mono_audio != null and _audio != null:
		var u_all := clampf(_mono_t / maxf(0.1, active_dur), 0.0, 1.0)
		_mono_audio.position = Vector2(lerpf(360.0, 1410.0, u_all), lerpf(180.0, 295.0, u_all))
		if not _mono_sfx_played and _mono_t >= 0.25:
			_mono_sfx_played = true
			_mono_audio.play()
		var env_db := linear_to_db(maxf(0.01, sin(u_all * PI)))
		_mono_audio.volume_db = _audio.get_sfx_db(-14.5 + env_db * 0.55)


func _step_taxis(dt: float) -> void:
	for ts in _taxi_states:
		var sp: Sprite2D = ts["sprite"]
		var aud: AudioStreamPlayer2D = ts["audio"]
		if not bool(ts["active"]):
			sp.visible = false
			if aud != null and aud.playing:
				aud.stop()
			ts["wait"] = float(ts["wait"]) - dt
			if float(ts["wait"]) <= 0.0:
				ts["active"] = true
				ts["t"] = 0.0
				ts["dur"] = _rng.randf_range(float(ts["dur_min"]), float(ts["dur_max"]))
				ts["y_off"] = _rng.randf_range(-float(ts["y_jit"]), float(ts["y_jit"]))
				if aud != null:
					aud.pitch_scale = float(ts["base_pitch"]) * _rng.randf_range(0.96, 1.04)
					aud.play()
			continue
		var cur_t := float(ts["t"]) + dt
		var dur := maxf(0.5, float(ts["dur"]))
		if cur_t >= dur:
			ts["active"] = false
			ts["wait"] = 3.2 if _qa_mode else _rng.randf_range(float(ts["wait_min"]), float(ts["wait_max"]))
			sp.visible = false
			if aud != null and aud.playing:
				aud.stop()
			continue
		ts["t"] = cur_t
		var u := cur_t / dur
		var y_base := lerpf(float(ts["y0"]), float(ts["y1"]), u) + float(ts["y_off"])
		sp.visible = true
		sp.position = Vector2(lerpf(float(ts["x0"]), float(ts["x1"]), u), y_base + 3.0 * sin(cur_t * float(ts["bob_hz"]) + float(ts["bob_phase"])))
		if aud != null and _audio != null:
			if not aud.playing:
				aud.play()
			var env_db := linear_to_db(maxf(0.01, sin(u * PI)))
			aud.volume_db = _audio.get_sfx_db(float(ts["base_db"]) + env_db * 0.65)


func _step_citizens(dt: float) -> void:
	for w in _walkers:
		var u: float = float(w["u"])
		var p0: Vector2 = w["p0"]
		var p1: Vector2 = w["p1"]
		var paused := false
		if float(w["pause_timer"]) > 0.0:
			w["pause_timer"] = float(w["pause_timer"]) - dt
			paused = true
		else:
			var prev_u := u
			u += (float(w["spd"]) * dt) / float(w["len"])
			if bool(w["can_pause"]) and prev_u < float(w["next_pause_u"]) and u >= float(w["next_pause_u"]):
				w["pause_timer"] = _rng.randf_range(2.0, 4.2)
				w["next_pause_u"] = -1.0  # pause at most once per crossing
				paused = true
			if u >= 1.0:
				u = fposmod(u, 1.0)
				w["spd"] = float(w["spd"]) * _rng.randf_range(0.92, 1.08)
				w["spd"] = clampf(float(w["spd"]), 13.0, 27.0)
				w["next_pause_u"] = _rng.randf_range(0.25, 0.74) if bool(w["can_pause"]) else -1.0
			w["u"] = u
			w["phase"] = fposmod(float(w["phase"]) + dt * (float(w["spd"]) * 0.65), 48.0)

		var pos := p0.lerp(p1, u)
		var ht := lerpf(float(w["h0"]), float(w["h1"]), u)
		var sc_c := ht / 46.0  # crisp opaque citizen sprite height ~46px inside 40x52
		var root: Node2D = w["node"]
		var spr: Sprite2D = w["sprite"]
		var sh: Sprite2D = w["shadow"]
		root.position = pos
		spr.scale = Vector2(sc_c, sc_c)
		spr.flip_h = (p1.x < p0.x)
		# WalkboxHelper shadow texture has a 64x24 min size -> scale by 0.14 for a crisp 9x3px tiny sole shadow!
		sh.scale = Vector2(0.14 * (ht / 19.0), 0.14 * (ht / 19.0))
		var arr: Array = _cit_frames[int(w["cit"])]
		var fi := 0 if paused else (int(floor(float(w["phase"]))) % arr.size())
		spr.texture = arr[fi]
		# Gentle fade at ramp/top-stair entry/exit edges so walkers never pop into view!
		var edge_a := clampf(minf(u / 0.06, (1.0 - u) / 0.06), 0.0, 1.0)
		root.modulate.a = edge_a


func _draw() -> void:
	if _click_ring_t >= 0.65:
		return
	var u := _click_ring_t / 0.65
	var r := lerpf(8.0, 34.0, u)
	var a := (1.0 - u) * 0.75
	draw_arc(_click_ring_pos, r, 0.0, TAU, 32, Color(0.98, 0.90, 0.66, a), 2.5, true)
	draw_arc(_click_ring_pos, r * 0.55, 0.0, TAU, 24, Color(0.35, 0.62, 0.64, a * 0.8), 1.8, true)
