extends RefCounted
class_name IdleSequencer

# Modular Hub-and-Spoke Interrupt-to-Conclude Expressive Idle State Machine (SRP Collaborator for OmniActor).
# Supports TWO seamless patterns anchored 0.00px to `idle_calm[0]`:
#   Pattern A ("gesture", 1 clip: idle_calm[0] -> gesture -> idle_calm[0]):
#     - On walk/action interrupt during early <= rewind_cutoff (default 0.35): smoothly REWINDS at 1.45x back to idle_calm[0]!
#     - On interrupt after > rewind_cutoff: briskly CONCLUDES forward at 1.45x (or 1.70x fast/double-click) back to idle_calm[0]!
#   Pattern B ("sustained", 3 clips: intro -> loop [1..N cycles] -> outro):
#     - On interrupt during intro: smoothly REWINDS intro (1.45x / 1.70x fast) back to idle_calm[0]!
#     - On interrupt during loop: finishes current sub-beat cleanly to nearest loop boundary (or immediate outro if near start/end)
#       and runs outro briskly (1.40x normal / 1.70x double-click) to physically stow props (e.g. tablet -> backpack) before walking!
#     - On interrupt during outro: simply speeds up remaining outro (1.40x / 1.70x) to finish stowing cleanly!
#
# ZERO popping out of an idle, ZERO vanishing props in midair, ZERO bloat in OmniActor.gd or Main.gd!

enum Phase {
	CALM,
	GESTURE,
	GESTURE_REWIND,
	SUSTAINED_IN,
	SUSTAINED_IN_REWIND,
	SUSTAINED_LOOP,
	SUSTAINED_OUT,
}

var phase: int = Phase.CALM
var calm_clip: String = "idle_calm"
var calm_loops_min: int = 2
var calm_loops_max: int = 3
var calm_loops_remaining: int = 2

# Structured idle definitions parsed from actor_config.json["expressive_idles"]
# Each entry: {id, type ("gesture"|"sustained"), clip / in_clip / loop_clip / out_clip,
#              weight, fps, in_fps, loop_fps, out_fps, loop_min, loop_max, rewind_cutoff}
var defs: Array[Dictionary] = []
var active_def: Dictionary = {}
var last_idle_id: String = ""

var current_clip: String = "idle_calm"
var clock: float = 0.0
var sustained_loops_left: int = 1
var concluding: bool = false
var conclude_fast: bool = false

# Optional forced next idle queue (used by QA/demo choreography or story beats)
var forced_queue: Array[String] = []


func configure(cfg: Dictionary, fallback_calm: String = "idle_calm") -> void:
	calm_clip = str(cfg.get("calm_idle_clip", fallback_calm))
	calm_loops_min = maxi(1, int(cfg.get("calm_loops_min", 2)))
	calm_loops_max = maxi(calm_loops_min, int(cfg.get("calm_loops_max", 3)))
	defs.clear()
	var raw_list: Variant = cfg.get("expressive_idles", [])
	if typeof(raw_list) == TYPE_ARRAY:
		for item in (raw_list as Array):
			if typeof(item) == TYPE_DICTIONARY:
				var d: Dictionary = (item as Dictionary).duplicate(true)
				if str(d.get("id", "")) != "":
					defs.append(d)
	# Legacy fallback: plain expressive_idle_clips string array becomes Pattern A gesture defs
	if defs.is_empty():
		for cname in cfg.get("expressive_idle_clips", []):
			var cs := str(cname)
			if cs != "":
				defs.append({
					"id": cs,
					"type": "gesture",
					"clip": cs,
					"weight": 1.0,
					"fps": 20.0,
					"rewind_cutoff": 0.35,
				})
	reset_to_calm(calm_clip)


func has_expressive_idles() -> bool:
	return not defs.is_empty()


func is_in_expressive_idle() -> bool:
	return phase != Phase.CALM


func is_concluding() -> bool:
	return concluding and phase != Phase.CALM


func queue_next_idle(idle_id: String) -> void:
	if idle_id != "":
		forced_queue.append(idle_id)


func force_start_idle(idle_id: String, calm_override: String = "") -> bool:
	if calm_override != "":
		calm_clip = calm_override
	for d in defs:
		if str(d.get("id", "")) == idle_id:
			_enter_def(d)
			return true
	return false


func reset_to_calm(calm_override: String = "") -> void:
	if calm_override != "":
		calm_clip = calm_override
	phase = Phase.CALM
	active_def = {}
	current_clip = calm_clip
	clock = 0.0
	concluding = false
	conclude_fast = false
	calm_loops_remaining = randi_range(calm_loops_min, calm_loops_max)


func request_interrupt(fast: bool = false, clip_len_cb: Callable = Callable()) -> bool:
	# Returns true while an expressive idle still needs frames to conclude/stow cleanly back to idle_calm[0].
	# Returns false immediately if already in calm idle (caller can start walking/turning on this exact frame!).
	if phase == Phase.CALM:
		concluding = false
		conclude_fast = false
		return false
	concluding = true
	if fast:
		conclude_fast = true
	var n_frames := 1
	if clip_len_cb.is_valid():
		n_frames = maxi(1, int(clip_len_cb.call(current_clip)))
	var progress := clampf(clock / float(n_frames), 0.0, 1.0)
	var cutoff := float(active_def.get("rewind_cutoff", 0.35))
	match phase:
		Phase.GESTURE:
			if progress <= cutoff:
				phase = Phase.GESTURE_REWIND
		Phase.SUSTAINED_IN:
			if progress <= 0.65:
				phase = Phase.SUSTAINED_IN_REWIND
		Phase.SUSTAINED_LOOP:
			# Exit loop smoothly into outro as soon as we're near loop boundary (or immediately if within 25% of seam!)
			sustained_loops_left = 0
			if progress <= 0.22 or progress >= 0.78:
				_begin_sustained_outro()
		_:
			pass
	return true


func get_all_clip_names() -> Array[String]:
	var out: Array[String] = []
	for d in defs:
		var t := str(d.get("type", "gesture"))
		if t == "sustained":
			for k in ["in_clip", "loop_clip", "out_clip"]:
				var cn := str(d.get(k, ""))
				if cn != "" and not (cn in out):
					out.append(cn)
		else:
			var cn := str(d.get("clip", ""))
			if cn != "" and not (cn in out):
				out.append(cn)
	return out


func step(
	dt: float,
	allow_variety: bool,
	calm_override: String,
	clip_len_cb: Callable,
	clip_fps_cb: Callable,
	preload_cb: Callable = Callable(),
) -> Dictionary:
	# Advances the active idle clip and returns {"clip": String, "frame": int, "just_concluded": bool}.
	if calm_override != "" and calm_override != calm_clip:
		calm_clip = calm_override
		if phase == Phase.CALM:
			current_clip = calm_clip
	var just_concluded := false
	var speed_mult := 1.0
	if concluding:
		speed_mult = 1.70 if conclude_fast else (1.40 if phase == Phase.SUSTAINED_OUT else 1.45)

	var n_frames := maxi(1, int(clip_len_cb.call(current_clip)))
	var base_fps := _resolve_phase_fps(clip_fps_cb)

	match phase:
		Phase.CALM:
			clock += dt * base_fps
			if clock >= float(n_frames):
				clock = fmod(clock, float(n_frames))
				if allow_variety and not defs.is_empty():
					if not forced_queue.is_empty():
						var fid := str(forced_queue.pop_front())
						if not force_start_idle(fid, calm_clip):
							_maybe_pick_random_idle(preload_cb)
					else:
						calm_loops_remaining -= 1
						if calm_loops_remaining <= 0:
							_maybe_pick_random_idle(preload_cb)
						elif calm_loops_remaining == 1 and preload_cb.is_valid():
							preload_cb.call(get_all_clip_names())
		Phase.GESTURE:
			clock += dt * base_fps * speed_mult
			if clock >= float(n_frames):
				just_concluded = concluding
				reset_to_calm(calm_clip)
		Phase.GESTURE_REWIND:
			clock -= dt * base_fps * speed_mult
			if clock <= 0.0:
				just_concluded = concluding
				reset_to_calm(calm_clip)
		Phase.SUSTAINED_IN:
			clock += dt * base_fps * speed_mult
			if clock >= float(n_frames):
				if concluding:
					_begin_sustained_outro()
				else:
					phase = Phase.SUSTAINED_LOOP
					current_clip = str(active_def.get("loop_clip", calm_clip))
					clock = 0.0
					if preload_cb.is_valid():
						var oc := str(active_def.get("out_clip", ""))
						if oc != "":
							preload_cb.call([oc])
		Phase.SUSTAINED_IN_REWIND:
			clock -= dt * base_fps * speed_mult
			if clock <= 0.0:
				just_concluded = concluding
				reset_to_calm(calm_clip)
		Phase.SUSTAINED_LOOP:
			var loop_speed := (1.45 if conclude_fast else 1.25) if concluding else 1.0
			clock += dt * base_fps * loop_speed
			if clock >= float(n_frames):
				clock = fmod(clock, float(n_frames))
				sustained_loops_left -= 1
				if concluding or sustained_loops_left <= 0:
					_begin_sustained_outro()
		Phase.SUSTAINED_OUT:
			clock += dt * base_fps * speed_mult
			if clock >= float(n_frames):
				just_concluded = concluding
				reset_to_calm(calm_clip)

	var final_n := maxi(1, int(clip_len_cb.call(current_clip)))
	var frame_idx := clampi(int(clock), 0, final_n - 1)
	return {"clip": current_clip, "frame": frame_idx, "just_concluded": just_concluded}


func _resolve_phase_fps(clip_fps_cb: Callable) -> float:
	if phase == Phase.CALM:
		return float(clip_fps_cb.call(calm_clip, 24.0))
	var key := "fps"
	if phase == Phase.SUSTAINED_IN or phase == Phase.SUSTAINED_IN_REWIND:
		key = "in_fps"
	elif phase == Phase.SUSTAINED_LOOP:
		key = "loop_fps"
	elif phase == Phase.SUSTAINED_OUT:
		key = "out_fps"
	if active_def.has(key):
		return float(active_def[key])
	return float(clip_fps_cb.call(current_clip, 22.0))


func _begin_sustained_outro() -> void:
	var oc := str(active_def.get("out_clip", ""))
	if oc == "":
		reset_to_calm(calm_clip)
		return
	phase = Phase.SUSTAINED_OUT
	current_clip = oc
	clock = 0.0


func _maybe_pick_random_idle(preload_cb: Callable) -> void:
	var pool: Array[Dictionary] = []
	for d in defs:
		if defs.size() == 1 or str(d.get("id", "")) != last_idle_id:
			pool.append(d)
	if pool.is_empty():
		pool = defs
	var total_w := 0.0
	for d in pool:
		total_w += maxf(0.05, float(d.get("weight", 1.0)))
	var r := randf() * total_w
	var chosen: Dictionary = pool[0]
	var acc := 0.0
	for d in pool:
		acc += maxf(0.05, float(d.get("weight", 1.0)))
		if r <= acc:
			chosen = d
			break
	_enter_def(chosen)
	if preload_cb.is_valid() and str(chosen.get("type", "gesture")) == "sustained":
		var warm: Array[String] = []
		for k in ["loop_clip", "out_clip"]:
			var cn := str(chosen.get(k, ""))
			if cn != "":
				warm.append(cn)
		if not warm.is_empty():
			preload_cb.call(warm)


func _enter_def(d: Dictionary) -> void:
	active_def = d
	last_idle_id = str(d.get("id", ""))
	concluding = false
	conclude_fast = false
	clock = 0.0
	if str(d.get("type", "gesture")) == "sustained":
		phase = Phase.SUSTAINED_IN
		current_clip = str(d.get("in_clip", calm_clip))
		var lmin := maxi(1, int(d.get("loop_min", 1)))
		var lmax := maxi(lmin, int(d.get("loop_max", 2)))
		sustained_loops_left = randi_range(lmin, lmax)
	else:
		phase = Phase.GESTURE
		current_clip = str(d.get("clip", calm_clip))
