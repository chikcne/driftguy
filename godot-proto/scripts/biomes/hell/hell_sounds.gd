class_name HellSounds
extends RefCounted

# Hell's own sounds, synthesized once and shared across rounds.

const THUD := "hell_thud"
const RINGING_THUD := "hell_thud_ring"
const COUGH := "hell_cough"
const BACKFIRE := "hell_backfire"
const HISS := "hell_hiss"
const ROAR := "hell_roar"
const CHUFF := "hell_chuff"
const WHISTLE := "hell_whistle"
const STALL := "hell_stall"
const BAND := "hell_band"
const REV := "hell_rev"
const BEEP := "hell_beep"
const DRONE := "hell_drone"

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


static func add_to(audio: GameAudio) -> void:
	finish_prewarm()
	if audio.has_sound(THUD):
		return
	if _streams.is_empty():
		_synthesize()
	for key in _streams:
		audio.add_sound(key, _streams[key])


static func _synthesize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	var buf := GameAudio._zero_buf(0.9)
	GameAudio._mix_sine_drop(buf, 0.0, 0.42, 78.0, 34.0, 1.0)
	GameAudio._mix_sweep(buf, 0.0, 0.1, 420.0, 120.0, 0.3, false, rng)
	GameAudio._mix_sweep(buf, 0.3, 0.34, 900.0, 300.0, 0.12, false, rng)
	_streams[THUD] = GameAudio._make_wav(buf, false)
	GameAudio._mix_notes_into(buf, [[311.0, 0.01, 0.5, 0.07, 0], [466.0, 0.01, 0.36, 0.045, 0]])
	_streams[RINGING_THUD] = GameAudio._make_wav(buf, false)
	buf = GameAudio._zero_buf(0.5)
	GameAudio._mix_sweep(buf, 0.0, 0.1, 1700.0, 500.0, 0.4, true, rng)
	GameAudio._mix_sweep(buf, 0.14, 0.12, 1300.0, 400.0, 0.3, true, rng)
	_streams[COUGH] = GameAudio._make_wav(buf, false)
	buf = GameAudio._zero_buf(1.3)
	GameAudio._mix_sweep(buf, 0.0, 0.09, 8000.0, 1200.0, 0.9, true, rng)
	GameAudio._mix_sine_drop(buf, 0.0, 0.7, 130.0, 28.0, 0.9)
	GameAudio._mix_sweep(buf, 0.03, 1.1, 1500.0, 70.0, 0.6, true, rng)
	_streams[BACKFIRE] = GameAudio._make_wav(buf, false)
	buf = GameAudio._zero_buf(1.0)
	GameAudio._mix_sweep(buf, 0.0, 0.95, 1800.0, 5200.0, 0.3, false, rng)
	_streams[HISS] = GameAudio._make_wav(buf, false)
	buf = GameAudio._zero_buf(0.9)
	GameAudio._mix_sweep(buf, 0.0, 0.8, 1300.0, 160.0, 0.7, true, rng)
	GameAudio._mix_sine_drop(buf, 0.0, 0.3, 110.0, 40.0, 0.4)
	_streams[ROAR] = GameAudio._make_wav(buf, false)
	buf = GameAudio._zero_buf(0.22)
	GameAudio._mix_sweep(buf, 0.0, 0.16, 760.0, 240.0, 0.55, true, rng)
	_streams[CHUFF] = GameAudio._make_wav(buf, false)
	buf = GameAudio._synth_notes([[620.0, 0.0, 0.5, 0.3, 1], [820.0, 0.3, 0.6, 0.35, 1], [1040.0, 0.8, 0.7, 0.4, 1]])
	GameAudio._mix_sweep(buf, 0.0, 1.4, 900.0, 5000.0, 0.3, false, rng)
	_streams[WHISTLE] = GameAudio._make_wav(buf, false)
	buf = GameAudio._zero_buf(1.8)
	for n in 7:
		GameAudio._mix_sweep(buf, 0.05 + 0.2 * float(n) + 0.02 * float(n * n), 0.13, 900.0 - 80.0 * float(n), 180.0, 0.6 - 0.06 * float(n), true, rng)
	GameAudio._mix_sine_drop(buf, 0.0, 1.6, 120.0, 24.0, 0.6)
	_streams[STALL] = GameAudio._make_wav(buf, false)
	buf = GameAudio._zero_buf(1.0)
	GameAudio._mix_sine_drop(buf, 0.0, 0.4, 200.0, 38.0, 0.8)
	GameAudio._mix_sweep(buf, 0.0, 0.3, 5000.0, 300.0, 0.7, true, rng)
	GameAudio._mix_clatter(buf, 0.06, 6, 0.6, 0.3, rng)
	_streams[BAND] = GameAudio._make_wav(buf, false)
	buf = GameAudio._synth_notes([[90.0, 0.0, 0.5, 0.4, 1], [135.0, 0.3, 0.5, 0.45, 1], [190.0, 0.65, 0.6, 0.5, 1]])
	GameAudio._mix_sweep(buf, 0.2, 1.0, 600.0, 3000.0, 0.25, true, rng)
	_streams[REV] = GameAudio._make_wav(buf, false)
	_streams[BEEP] = GameAudio._make_wav(GameAudio._synth_notes([[1180.0, 0.0, 0.09, 0.5, 3]]), false)
	# The Seizing drone: two seconds that loop, a grind of near fifths.
	var length := GameAudio.SAMPLE_RATE * 2
	var drone := PackedFloat32Array()
	drone.resize(length)
	for i in length:
		var t := float(i) / float(GameAudio.SAMPLE_RATE)
		var low := fposmod(t * 46.0, 1.0) * 2.0 - 1.0
		var high := fposmod(t * 69.5, 1.0) * 2.0 - 1.0
		drone[i] = (low * 0.6 + high * 0.4) * (0.55 + 0.45 * sin(t * TAU * 5.0)) * 0.5
	_streams[DRONE] = GameAudio._make_wav(drone, true)
