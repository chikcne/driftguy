class_name UrbanSound
extends BiomeHazard

# The city's own noises: a siren, a rotor overhead, a crossing's bells. A
# loop plays for as long as something asks for it each frame (loop()), as
# loud as the loudest that asked.

const LOOPS: Array[String] = ["rotor", "bells", "brushes"]
const FADE := 6.0

static var _players := {} # name -> AudioStreamPlayer
static var _wanted := {}
static var _level := {}

static var _streams: Dictionary[String, AudioStreamWAV] = {}
static var _task_id := -1


# Only the worker touches the bank until the main thread joins it. Even a
# completed task must be collected if this biome is never visited.
static func prewarm_async() -> void:
	if _task_id != -1 or not _streams.is_empty():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not tree.root.is_inside_tree():
		return
	tree.root.tree_exiting.connect(finish_prewarm, CONNECT_ONE_SHOT)
	_task_id = WorkerThreadPool.add_task(_synthesize)


static func finish_prewarm() -> void:
	if _task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1


static func _synthesize() -> void:
	_streams["siren"] = GameAudio._make_wav(_siren(), false)
	_streams["rotor"] = GameAudio._make_wav(_rotor(), true)
	_streams["bells"] = GameAudio._make_wav(_bells(), true)
	_streams["brushes"] = GameAudio._make_wav(_brushes(), true)


static func siren(gain: float) -> void:
	var player: AudioStreamPlayer = _players.get("siren")
	if player != null:
		player.volume_db = linear_to_db(maxf(0.01, gain * 0.5))
		player.pitch_scale = GameAudio.random_pitch_exp()
		player.play()


static func loop(name: String, gain: float) -> void:
	_wanted[name] = maxf(float(_wanted.get(name, 0.0)), gain)


func build(_ctx: BiomeContext) -> void:
	finish_prewarm()
	if _streams.is_empty():
		_synthesize()
	_players.clear()
	_level.clear()
	for name in _streams:
		_make(name)


func _make(name: String) -> void:
	var player := AudioStreamPlayer.new()
	player.name = "Urban_" + name
	player.stream = _streams[name]
	player.bus = "Impacts"
	player.volume_db = -80.0
	_stage.add_child(player)
	_players[name] = player


func enter(_ctx: BiomeContext) -> void:
	_wanted.clear()


func update(dt: float, _ctx: BiomeContext) -> void:
	for name in LOOPS:
		var player: AudioStreamPlayer = _players[name]
		var level := SimMath.damp(float(_level.get(name, 0.0)), float(_wanted.get(name, 0.0)), FADE, dt)
		_level[name] = level
		_wanted[name] = 0.0
		if level > 0.01:
			player.volume_db = linear_to_db(level)
			if not player.playing:
				player.pitch_scale = GameAudio.random_pitch_exp()
				player.play()
		elif player.playing:
			player.stop()


func exit(_ctx: BiomeContext) -> void:
	for name: String in _players:
		(_players[name] as AudioStreamPlayer).stop()
	_level.clear()
	_wanted.clear()


static func _blank(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * GameAudio.SAMPLE_RATE))
	return out


# An old air-raid siren: it winds up, holds and runs down.
static func _siren() -> PackedFloat32Array:
	var out := _blank(4.2)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / GameAudio.SAMPLE_RATE
		var wind := SimMath.smoothstep_f(0.0, 1.4, t) * (1.0 - 0.6 * SimMath.smoothstep_f(2.4, 4.2, t))
		phase += TAU * (180.0 + 410.0 * wind) / GameAudio.SAMPLE_RATE
		var tone := sin(phase) * 0.6 + sin(phase * 2.0) * 0.25 + sin(phase * 1.5) * 0.3
		out[i] = tone * 0.6 * SimMath.smoothstep_f(0.0, 0.3, t) * (1.0 - SimMath.smoothstep_f(3.4, 4.2, t))
	return out


# Eleven blade slaps a second.
static func _rotor() -> PackedFloat32Array:
	var out := _blank(1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var low := 0.0
	for i in out.size():
		var beat := fmod(float(i) / GameAudio.SAMPLE_RATE * 11.0, 1.0)
		low += 0.09 * (rng.randf_range(-1.0, 1.0) - low)
		out[i] = (low * 2.4 + sin(TAU * 58.0 * beat / 11.0) * 0.8) * exp(-4.5 * beat) + low * 0.35
	return out


static func _bells() -> PackedFloat32Array:
	var out := _blank(0.9)
	for i in out.size():
		var t := float(i) / GameAudio.SAMPLE_RATE
		for n in 2:
			var since := fposmod(t - 0.45 * float(n), 0.9)
			var pitch := 1180.0 if n == 0 else 990.0
			out[i] += (sin(TAU * pitch * since) + 0.5 * sin(TAU * pitch * 2.41 * since)) * 0.35 * exp(-9.0 * since)
	return out


static func _brushes() -> PackedFloat32Array:
	var out := _blank(0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var low := 0.0
	for i in out.size():
		var t := float(i) / GameAudio.SAMPLE_RATE
		var n := rng.randf_range(-1.0, 1.0)
		low += 0.3 * (n - low)
		out[i] = (n - low) * (0.22 + 0.16 * sin(TAU * 7.5 * t)) + low * 0.12
	return out
