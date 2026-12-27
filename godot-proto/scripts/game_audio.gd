class_name GameAudio
extends Node

# Procedural synthesized audio matching src/audio.ts.
# Uses pre-generated procedural PCM AudioStreamWAV buffers + native C++ AudioServer
# DSP buses (lowpass/bandpass/compressor) for zero per-frame GDScript DSP cost on iOS.

const SAMPLE_RATE := 22050
const MASTER_VOLUME_DB := -6.5
const GEAR_COUNT := 4.0
const POP_GAP := 0.045
const BLAST_GAP := 0.07
const SCREECH_GAP := 0.12
const CRUNCH_GAP := 0.06
const RAM_SMASH_GAP := 0.06
const SHOT_GAP := 0.05
const OIL_IGNITE_GAP := 0.28
const ZAP_GAP := 0.09
const SAW_GAP := 0.07
const TRAIN_SHOT_GAP := 0.05
const TRAIN_WEAK_HIT_GAP := 0.055
const TRAIN_HULL_HIT_GAP := 0.065
const SFX_POOL_SIZE := 18

static var _native_pcm := ClassDB.class_exists("FastHud") and ClassDB.class_has_method("FastHud", "pack_wav_pcm16")

var muted := false

var _engine_player: AudioStreamPlayer
var _skid_player: AudioStreamPlayer
var _nitro_player: AudioStreamPlayer
var _flame_player: AudioStreamPlayer
var _engine_filter: AudioEffectLowPassFilter
var _skid_filter: AudioEffectBandPassFilter
var _nitro_filter: AudioEffectBandPassFilter
var _flame_filter: AudioEffectBandPassFilter
var _hooves_player: AudioStreamPlayer
var _hooves_filter: AudioEffectBandPassFilter
var _hooves_gain := 0.0

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor := 0
var _streams: Dictionary = {}
var _ui_theme: Theme

var _clock := 0.0
var _last_shot := -1.0
var _last_pop := -1.0
var _last_screech := -1.0
var _last_crunch := -1.0
var _last_ram_smash := -1.0
var _last_blast := -1.0
var _last_oil_ignite := -1.0
var _last_zap := -1.0
var _last_saw := -1.0
var _last_train_shot := -1.0
var _last_train_weak_hit := -1.0
var _last_train_hull_hit := -1.0

var _engine_freq := 42.0
var _engine_cutoff := 500.0
var _engine_gain := 0.0
var _skid_gain := 0.0
var _skid_cutoff := 700.0
var _nitro_gain := 0.0
var _nitro_cutoff := 1400.0
var _flame_gain := 0.0
var _flame_cutoff := 560.0


func setup() -> void:
	# Overlap the two expensive biome banks with the rest of startup.
	UrbanSound.prewarm_async()
	HellSounds.prewarm_async()
	_setup_buses()
	_generate_all_streams()
	_build_ui_theme()
	_setup_players()


func get_ui_theme() -> Theme:
	return _ui_theme


func _process(delta: float) -> void:
	_clock += delta


func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)


func drive(dt: float, speed_fraction: float, throttle: float, slide: float, boost: float, active: bool) -> void:
	if _engine_player == null:
		return
	var gear_pos := clampf(speed_fraction, 0.0, 0.999) * GEAR_COUNT
	var gear_frac := gear_pos - floorf(gear_pos)
	var cruise := clampf(0.25 + 0.6 * gear_frac + 0.15 * speed_fraction + slide * 0.25 * throttle, 0.0, 1.2)
	var revs := lerpf(cruise, 1.45, boost * 0.85)
	var target_freq := lerpf(42.0, 150.0, revs)
	var target_cutoff := lerpf(320.0, 1500.0, clampf(throttle * 0.7 + revs * 0.4, 0.0, 1.0))
	var target_egain := (0.1 + 0.1 * throttle + 0.07 * boost) if active else 0.0
	var target_sgain := clampf(slide, 0.0, 1.2) * 0.2 if active else 0.0
	var target_scut := lerpf(500.0, 1100.0, speed_fraction)
	var target_ngain := boost * 0.2 if active else 0.0
	var target_ncut := lerpf(1100.0, 2600.0, boost)

	_engine_freq = SimMath.damp(_engine_freq, target_freq, 20.0, dt)
	_engine_cutoff = SimMath.damp(_engine_cutoff, target_cutoff, 12.5, dt)
	_engine_gain = SimMath.damp(_engine_gain, target_egain, 12.5, dt)
	_skid_gain = SimMath.damp(_skid_gain, target_sgain, 16.0, dt)
	_skid_cutoff = SimMath.damp(_skid_cutoff, target_scut, 10.0, dt)
	_nitro_gain = SimMath.damp(_nitro_gain, target_ngain, 20.0, dt)
	_nitro_cutoff = SimMath.damp(_nitro_cutoff, target_ncut, 8.0, dt)

	# Engine base wave is generated at 100 Hz
	_engine_player.pitch_scale = clampf(_engine_freq / 100.0, 0.25, 3.0)
	_engine_player.volume_db = _gain_to_db(_engine_gain)
	_engine_filter.cutoff_hz = _engine_cutoff

	_skid_player.volume_db = _gain_to_db(_skid_gain)
	_skid_filter.cutoff_hz = _skid_cutoff

	_nitro_player.volume_db = _gain_to_db(_nitro_gain)
	_nitro_filter.cutoff_hz = _nitro_cutoff


func flame(dt: float, intensity: float, active: bool) -> void:
	if _flame_player == null:
		return
	var level := clampf(intensity, 0.0, 1.0) if active else 0.0
	var target_gain := level * 0.24
	var target_cut := lerpf(460.0, 880.0, level)
	_flame_gain = SimMath.damp(_flame_gain, target_gain, 16.0, dt)
	_flame_cutoff = SimMath.damp(_flame_cutoff, target_cut, 12.0, dt)
	_flame_player.volume_db = _gain_to_db(_flame_gain)
	_flame_filter.cutoff_hz = _flame_cutoff


# A herd running: a low drumming that swells with `level`, 0 to 1. Call it
# every frame while there is one to hear, and with 0 when there is not.
func hooves(dt: float, level: float) -> void:
	if _hooves_player == null:
		return
	var loud := clampf(level, 0.0, 1.0)
	_hooves_gain = SimMath.damp(_hooves_gain, loud * 0.5, 6.0, dt)
	# The drumming: the gain beats at a gallop, faster the nearer it is.
	var beat := 0.72 + 0.28 * sin(_clock * lerpf(26.0, 38.0, loud)) * sin(_clock * 7.3)
	_hooves_player.volume_db = _gain_to_db(_hooves_gain * beat)
	_hooves_filter.cutoff_hz = lerpf(70.0, 130.0, loud)


# A large animal's bellow.
func bellow(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("bellow", 0.6 * loudness, randf_range(0.86, 1.12), "Impacts")


func oil_ignite(loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_oil_ignite < OIL_IGNITE_GAP:
		return
	_last_oil_ignite = _clock
	_play_sfx("oil_ignite", 0.56 * loudness, randf_range(0.90, 1.12), "Impacts")


func thud(strength: float) -> void:
	_play_sfx("thud", clampf(strength, 0.1, 1.0) * 0.65, randf_range(0.9, 1.1), "Master")


func wreck(size: float, loudness: float) -> void:
	if loudness <= 0.02 or _clock - _last_pop < POP_GAP:
		return
	_last_pop = _clock
	var pitch := lerpf(1.18, 0.72, size) * randf_range(0.88, 1.12)
	_play_sfx("wreck", (0.55 + size * 0.35) * loudness, pitch, "Impacts")


func screech(_seconds: float, size: float, loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_screech < SCREECH_GAP:
		return
	_last_screech = _clock
	var pitch := lerpf(1.25, 0.68, size) * randf_range(0.9, 1.1)
	_play_sfx("screech", 0.55 * loudness, pitch, "Impacts")


func crunch(strength: float, loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_crunch < CRUNCH_GAP:
		return
	_last_crunch = _clock
	_play_sfx("crunch", (0.35 + strength * 0.3) * loudness, randf_range(0.9, 1.12), "Impacts")


func ram_smash(strength: float, loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_ram_smash < RAM_SMASH_GAP:
		return
	_last_ram_smash = _clock
	var s := clampf(strength, 0.0, 1.0)
	var pitch := lerpf(0.92, 1.14, s) * randf_range(0.96, 1.04)
	_play_sfx("ram_smash", (0.58 + s * 0.34) * loudness, pitch, "Impacts")


func explosion(power: float, loudness: float) -> void:
	if loudness <= 0.02 or _clock - _last_blast < BLAST_GAP:
		return
	_last_blast = _clock
	var pitch := lerpf(1.12, 0.8, power) * randf_range(0.9, 1.1)
	_play_sfx("explosion", 0.95 * loudness, pitch, "Impacts")


func shot() -> void:
	if _clock - _last_shot < SHOT_GAP:
		return
	_last_shot = _clock
	_play_sfx("shot", 0.14, randf_range(0.92, 1.08), "Master")


func mine_drop() -> void:
	_play_sfx("mine_drop", 0.24, randf_range(0.94, 1.06), "Master")


func grenade_toss() -> void:
	_play_sfx("grenade_toss", 0.22, randf_range(0.92, 1.1), "Master")


func zap(loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_zap < ZAP_GAP:
		return
	_last_zap = _clock
	_play_sfx("zap", 0.34 * loudness, randf_range(0.88, 1.16), "Impacts")


func saw_bite(loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_saw < SAW_GAP:
		return
	_last_saw = _clock
	_play_sfx("saw_bite", 0.3 * loudness, randf_range(0.9, 1.14), "Impacts")


func rocket_launch() -> void:
	_play_sfx("rocket_launch", 0.3, randf_range(0.92, 1.08), "Master")


func net_launch() -> void:
	_play_sfx("net_launch", 0.28, randf_range(0.94, 1.08), "Master")


func net_snare(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("net_snare", 0.42 * loudness, randf_range(0.92, 1.08), "Impacts")


func pickup(pitch_step: float) -> void:
	var scale := (660.0 + pitch_step * 40.0) / 660.0
	_play_sfx("pickup", 0.16, scale, "Master")


func nitro_ignite() -> void:
	_play_sfx("nitro_ignite", 0.85, 1.0, "Impacts")


func nitro_ready() -> void:
	_play_sfx("nitro_ready", 0.25, 1.0, "Master")


func nitro_empty() -> void:
	_play_sfx("nitro_empty", 0.22, 1.0, "Master")


func reverse_dash() -> void:
	_play_sfx("reverse_dash", 0.75, randf_range(0.95, 1.05), "Impacts")


func level_up() -> void:
	_play_sfx("level_up", 0.28, 1.0, "Master")


func defeat() -> void:
	_play_sfx("defeat", 0.32, 1.0, "Master")


func train_horn() -> void:
	_play_sfx("train_horn", 0.5, 1.0, "Master")


func train_chuff(strength: float, loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("train_chuff", (0.22 + strength * 0.2) * loudness, randf_range(0.92, 1.06), "Impacts")


# Engine brake: `loudness` should fall off gently, it carries a long way.
func train_brake(strength: float, loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("train_brake", (0.4 + strength * 0.35) * loudness, randf_range(0.94, 1.04), "Impacts")


func train_rev(strength: float, loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("train_rev", (0.4 + strength * 0.35) * loudness, randf_range(0.95, 1.05), "Impacts")


func train_artillery(loudness: float) -> void:
	_play_sfx("train_artillery", 0.8 * loudness, randf_range(0.92, 1.05), "Impacts")


func train_shell_whistle(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("train_shell_whistle", 0.5 * loudness, randf_range(0.95, 1.05), "Master")


func train_shot(loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_train_shot < TRAIN_SHOT_GAP:
		return
	_last_train_shot = _clock
	_play_sfx("train_shot", 0.3 * loudness, randf_range(0.9, 1.08), "Impacts")


func train_throw(strength: float, loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("grenade_toss", 0.2 * strength * loudness, randf_range(0.8, 0.95), "Master")


func train_weak_hit(strength: float, hurt_frac: float, loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_train_weak_hit < TRAIN_WEAK_HIT_GAP:
		return
	_last_train_weak_hit = _clock
	var s := clampf(strength, 0.0, 1.0)
	var pitch := lerpf(0.92, 1.32, clampf(hurt_frac, 0.0, 1.0)) * randf_range(0.96, 1.04)
	_play_sfx("train_weak_hit", (0.34 + s * 0.34) * loudness, pitch, "Impacts")


func train_hull_hit(strength: float, loudness: float) -> void:
	if loudness <= 0.03 or _clock - _last_train_hull_hit < TRAIN_HULL_HIT_GAP:
		return
	_last_train_hull_hit = _clock
	var s := clampf(strength, 0.0, 1.0)
	_play_sfx("train_hull_hit", (0.24 + s * 0.26) * loudness, randf_range(0.88, 1.12), "Impacts")


# A sandworm gathering itself under the sand, and going back down into it.
func monster_rumble(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("monster_rumble", 0.8 * loudness, randf_range(0.92, 1.06), "Impacts")


func monster_breach(size: float, loudness: float) -> void:
	if loudness <= 0.02:
		return
	_play_sfx("monster_breach", (0.75 + 0.25 * size) * loudness, lerpf(1.08, 0.82, size) * randf_range(0.95, 1.05), "Impacts")


func monster_spit(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("monster_spit", 0.4 * loudness, randf_range(0.9, 1.1), "Impacts")


func monster_splat(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("monster_splat", 0.5 * loudness, randf_range(0.88, 1.1), "Impacts")


func warning(heavy: bool) -> void:
	_play_sfx("warning_boss" if heavy else "warning_party", 0.35 if heavy else 0.24, 1.0, "Master")


func bomber_prime(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("bomber_prime", 0.42 * loudness, randf_range(0.95, 1.08), "Master")


func hoarder_alert() -> void:
	_play_sfx("hoarder_alert", 0.34, 1.0, "Master")


func hoarder_spill(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("hoarder_spill", 0.36 * loudness, randf_range(0.94, 1.12), "Master")


func drummer_beat(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("drummer_beat", 0.48 * loudness, randf_range(0.95, 1.05), "Impacts")


func carrier_drop(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("carrier_drop", 0.45 * loudness, randf_range(0.92, 1.06), "Impacts")


func pod_hatch(loudness: float) -> void:
	if loudness <= 0.03:
		return
	_play_sfx("pod_hatch", 0.40 * loudness, randf_range(0.92, 1.08), "Impacts")


# A biome's own sound, made with the _mix_* helpers and _make_wav(). Keys are
# global: start them with the biome's id. play() plays it.
func add_sound(key: String, stream: AudioStream) -> void:
	_streams[key] = stream


func has_sound(key: String) -> bool:
	return _streams.has(key)


func play(key: String, linear_gain: float, pitch: float = 1.0, bus_name: String = "Impacts") -> void:
	_play_sfx(key, linear_gain, pitch, bus_name)


func _play_sfx(key: String, linear_gain: float, pitch: float, bus_name: String) -> void:
	if linear_gain <= 0.005 or not _streams.has(key):
		return
	var p := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % SFX_POOL_SIZE
	p.stream = _streams[key]
	p.bus = bus_name
	p.volume_db = _gain_to_db(linear_gain)
	p.pitch_scale = clampf(pitch, 0.35, 3.0)
	p.play()


static func _gain_to_db(linear_gain: float) -> float:
	if linear_gain <= 0.0005:
		return -80.0
	return linear_to_db(linear_gain)


func _ensure_bus(bus_name: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	return idx


func _setup_buses() -> void:
	AudioServer.set_bus_volume_db(0, MASTER_VOLUME_DB)

	var ui_idx := _ensure_bus("UI")
	AudioServer.set_bus_volume_db(ui_idx, -2.0)

	var eng_idx := _ensure_bus("Engine")
	_engine_filter = AudioEffectLowPassFilter.new()
	_engine_filter.cutoff_hz = 500.0
	AudioServer.add_bus_effect(eng_idx, _engine_filter)

	var skid_idx := _ensure_bus("Skid")
	_skid_filter = AudioEffectBandPassFilter.new()
	_skid_filter.cutoff_hz = 700.0
	_skid_filter.resonance = 0.8
	AudioServer.add_bus_effect(skid_idx, _skid_filter)

	var nitro_idx := _ensure_bus("Nitro")
	_nitro_filter = AudioEffectBandPassFilter.new()
	_nitro_filter.cutoff_hz = 1400.0
	_nitro_filter.resonance = 0.6
	AudioServer.add_bus_effect(nitro_idx, _nitro_filter)

	var flame_idx := _ensure_bus("Flame")
	_flame_filter = AudioEffectBandPassFilter.new()
	_flame_filter.cutoff_hz = 560.0
	_flame_filter.resonance = 0.75
	AudioServer.add_bus_effect(flame_idx, _flame_filter)

	var hooves_idx := _ensure_bus("Hooves")
	_hooves_filter = AudioEffectBandPassFilter.new()
	_hooves_filter.cutoff_hz = 90.0
	_hooves_filter.resonance = 0.55
	AudioServer.add_bus_effect(hooves_idx, _hooves_filter)

	var imp_idx := _ensure_bus("Impacts")
	var comp := AudioEffectCompressor.new()
	comp.threshold = -16.0
	comp.ratio = 9.0
	comp.attack_us = 2000.0
	comp.release_ms = 220.0
	AudioServer.add_bus_effect(imp_idx, comp)


static func _make_ui_randomizer(stream: AudioStream, pitch_spread: float, vol_db: float) -> AudioStreamRandomizer:
	return _make_ui_randomizer_pool([stream], pitch_spread, vol_db)


static func _make_ui_randomizer_pool(streams: Array[AudioStream], pitch_spread: float, vol_db: float) -> AudioStreamRandomizer:
	var sound := AudioStreamRandomizer.new()
	sound.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	sound.random_pitch = pitch_spread
	sound.random_volume_offset_db = vol_db
	for i in streams.size():
		sound.add_stream(i, streams[i], 1.0)
	return sound


func _build_ui_theme() -> void:
	_ui_theme = Theme.new()
	var hover := _make_ui_randomizer(_streams["ui_hover"], 1.08, 0.8)
	var focus := _make_ui_randomizer(_streams["ui_focus"], 1.05, 0.6)
	var click := _make_ui_randomizer(_streams["ui_click"], 1.06, 0.8)
	var toggle := _make_ui_randomizer(_streams["ui_toggle"], 1.05, 0.7)
	var disabled := _make_ui_randomizer(_streams["ui_disabled"], 1.04, 0.5)
	var grab := _make_ui_randomizer(_streams["ui_slider_grab"], 1.05, 0.6)
	var release := _make_ui_randomizer(_streams["ui_slider_release"], 1.05, 0.6)
	var step := _make_ui_randomizer(_streams["ui_slider_step"], 1.09, 1.0)

	for control_type in [&"BaseButton", &"CheckBox", &"TabBar"]:
		_ui_theme.set_sound(&"hover_sound", control_type, hover)
		_ui_theme.set_sound(&"pressed_sound", control_type, toggle if control_type == &"CheckBox" else click)
		_ui_theme.set_sound(&"pressed_disabled_sound", control_type, disabled)
	for control_type in [&"BaseButton", &"CheckBox", &"Slider", &"LineEdit", &"TabBar", &"SpinBox", &"ItemList"]:
		_ui_theme.set_sound(&"focus_sound", control_type, focus)

	for variation in [
		&"CtaButton",
		&"BackButton",
		&"UpgradeCard",
		&"ToggleButton",
		&"GarageRow",
		&"GarageSpendButton",
		&"GarageMaxButton",
		&"GarageLockedButton",
	]:
		_ui_theme.set_type_variation(variation, &"Button")
	_ui_theme.set_sound(&"pressed_sound", &"CtaButton", _make_ui_randomizer(_streams["ui_cta"], 1.015, 0.4))
	_ui_theme.set_sound(&"pressed_sound", &"BackButton", _make_ui_randomizer(_streams["ui_back"], 1.05, 0.6))
	_ui_theme.set_sound(&"pressed_sound", &"UpgradeCard", _make_ui_randomizer(_streams["ui_card_pick"], 1.015, 0.4))
	_ui_theme.set_sound(&"hover_sound", &"UpgradeCard", focus)
	_ui_theme.set_sound(&"focus_sound", &"UpgradeCard", focus)
	_ui_theme.set_sound(&"pressed_sound", &"ToggleButton", toggle)

	var garage_spend := _make_ui_randomizer_pool([
		_streams["ui_garage_spend_0"],
		_streams["ui_garage_spend_1"],
		_streams["ui_garage_spend_2"],
		_streams["ui_garage_spend_3"],
	], 1.055, 0.8)
	var garage_max := _make_ui_randomizer_pool([
		_streams["ui_garage_max_0"],
		_streams["ui_garage_max_1"],
	], 1.035, 0.5)
	_ui_theme.set_sound(&"pressed_sound", &"GarageRow", _make_ui_randomizer(_streams["ui_garage_select"], 1.07, 0.8))
	_ui_theme.set_sound(&"hover_sound", &"GarageSpendButton", focus)
	_ui_theme.set_sound(&"pressed_sound", &"GarageSpendButton", garage_spend)
	_ui_theme.set_sound(&"hover_sound", &"GarageMaxButton", focus)
	_ui_theme.set_sound(&"pressed_sound", &"GarageMaxButton", garage_max)
	_ui_theme.set_sound(&"pressed_sound", &"GarageLockedButton", disabled)

	_ui_theme.set_sound(&"point_spend_sound", &"OutpostScreen", _make_ui_randomizer_pool([
		_streams["ui_point_spend_0"],
		_streams["ui_point_spend_1"],
		_streams["ui_point_spend_2"],
	], 1.10, 1.2))
	_ui_theme.set_sound(&"point_gain_sound", &"OutpostScreen", _make_ui_randomizer_pool([
		_streams["ui_point_gain_0"],
		_streams["ui_point_gain_1"],
	], 1.09, 1.0))
	_ui_theme.set_sound(&"weapon_unfit_sound", &"OutpostScreen", _make_ui_randomizer(_streams["ui_weapon_unfit"], 1.10, 1.0))

	for control_type in [&"Slider", &"TabBar"]:
		_ui_theme.set_sound(&"drag_started_sound", control_type, grab)
		_ui_theme.set_sound(&"drag_ended_sound", control_type, release)
	_ui_theme.set_sound(&"value_changed_sound", &"Slider", step)
	_ui_theme.set_sound(&"value_change_rejected_sound", &"Slider", disabled)
	_ui_theme.set_sound(&"caret_moved_sound", &"LineEdit", _make_ui_randomizer(_streams["ui_caret"], 1.06, 0.8))
	_ui_theme.set_sound(&"caret_move_rejected_sound", &"LineEdit", disabled)
	_ui_theme.set_sound(&"text_changed_sound", &"LineEdit", _make_ui_randomizer(_streams["ui_type"], 1.09, 1.0))
	_ui_theme.set_sound(&"text_change_rejected_sound", &"LineEdit", disabled)
	_ui_theme.set_sound(&"text_submitted_sound", &"LineEdit", _make_ui_randomizer(_streams["ui_submit"], 1.02, 0.4))
	_ui_theme.set_sound(&"item_hovered_sound", &"PopupMenu", hover)
	_ui_theme.set_sound(&"item_activated_sound", &"PopupMenu", click)
	_ui_theme.set_sound(&"item_activated_disabled_sound", &"PopupMenu", disabled)
	_ui_theme.set_sound(&"pressed_sound", &"SpinBox", step)
	_ui_theme.set_sound(&"pressed_disabled_sound", &"SpinBox", disabled)
	_ui_theme.set_sound(&"item_hovered_sound", &"ItemList", hover)
	_ui_theme.set_sound(&"item_selected_sound", &"ItemList", click)
	_ui_theme.set_sound(&"item_selected_disabled_sound", &"ItemList", disabled)


func _setup_players() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.name = "EngineLoop"
	_engine_player.stream = _streams["engine_loop"]
	_engine_player.bus = "Engine"
	_engine_player.volume_db = -80.0
	add_child(_engine_player)
	_engine_player.play()

	_skid_player = AudioStreamPlayer.new()
	_skid_player.name = "SkidLoop"
	_skid_player.stream = _streams["noise_loop"]
	_skid_player.bus = "Skid"
	_skid_player.volume_db = -80.0
	add_child(_skid_player)
	_skid_player.play()

	_nitro_player = AudioStreamPlayer.new()
	_nitro_player.name = "NitroLoop"
	_nitro_player.stream = _streams["noise_loop"]
	_nitro_player.bus = "Nitro"
	_nitro_player.volume_db = -80.0
	add_child(_nitro_player)
	_nitro_player.play(0.7)

	_flame_player = AudioStreamPlayer.new()
	_flame_player.name = "FlameLoop"
	_flame_player.stream = _streams["noise_loop"]
	_flame_player.bus = "Flame"
	_flame_player.volume_db = -80.0
	add_child(_flame_player)
	_flame_player.play(1.3)

	_hooves_player = AudioStreamPlayer.new()
	_hooves_player.name = "HoovesLoop"
	_hooves_player.stream = _streams["noise_loop"]
	_hooves_player.bus = "Hooves"
	_hooves_player.volume_db = -80.0
	add_child(_hooves_player)
	_hooves_player.play(0.4)

	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_%d" % i
		add_child(p)
		_sfx_pool.append(p)


func _generate_all_streams() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x517CC1B7

	# 1. Engine loop: sawtooth @ 100 Hz + 0.35 * square @ 50.2 Hz (2 seconds seamless)
	var eng_len := SAMPLE_RATE * 2
	var eng := PackedFloat32Array()
	eng.resize(eng_len)
	for i in eng_len:
		var t := float(i) / float(SAMPLE_RATE)
		var p1 := fposmod(t * 100.0, 1.0)
		var saw := p1 * 2.0 - 1.0
		var p2 := fposmod(t * 50.0, 1.0)
		var sq := 1.0 if p2 < 0.5 else -1.0
		eng[i] = (saw + 0.35 * sq) * 0.65
	_streams["engine_loop"] = _make_wav(eng, true)

	# 2. White noise loop (2 seconds seamless)
	var noise_len := SAMPLE_RATE * 2
	var noise := PackedFloat32Array()
	noise.resize(noise_len)
	for i in noise_len:
		noise[i] = rng.randf_range(-1.0, 1.0)
	_streams["noise_loop"] = _make_wav(noise, true)

	# 3. Thud: 0.18s lowpass noise @ 220 Hz
	_streams["thud"] = _make_wav(_synth_filtered_noise(0.18, 220.0, 140.0, false, false, rng), false)

	# 4. Shot: 0.04s highpass noise @ 2400 Hz
	_streams["shot"] = _make_wav(_synth_highpass_noise(0.045, 2400.0, rng), false)

	# 5. Pickup: 0.07s triangle @ 660 Hz
	_streams["pickup"] = _make_wav(_synth_notes([[660.0, 0.0, 0.075, 0.75, 2]]), false)

	# 6. Wreck: sine drop 170->42 + filtered noise sweep 2400->240 + metallic clatter
	var wreck_buf := _zero_buf(0.55)
	_mix_sine_drop(wreck_buf, 0.0, 0.24, 170.0, 42.0, 0.65)
	_mix_sweep(wreck_buf, 0.0, 0.34, 2400.0, 240.0, 0.42, false, rng)
	_mix_clatter(wreck_buf, 0.1, 3, 0.3, 0.14, rng)
	_streams["wreck"] = _make_wav(wreck_buf, false)

	# 7. Screech: resonant bandpass noise sweeping 1350 -> 820 Hz
	_streams["screech"] = _make_wav(_synth_screech(0.75, 1350.0, 820.0, rng), false)

	# 8. Crunch: impact drop + waveshaped crunch sweep + clatter
	var crunch_buf := _zero_buf(0.24)
	_mix_sine_drop(crunch_buf, 0.0, 0.12, 170.0, 60.0, 0.55)
	_mix_sweep(crunch_buf, 0.0, 0.14, 2400.0, 400.0, 0.45, true, rng)
	_mix_clatter(crunch_buf, 0.03, 2, 0.12, 0.12, rng)
	_streams["crunch"] = _make_wav(crunch_buf, false)

	# 9. Explosion: multi-layer crack + deep sub drop + waveshaped roar + rumble + clatter
	var exp_buf := _zero_buf(1.9)
	_mix_sweep(exp_buf, 0.0, 0.07, 7000.0, 1500.0, 0.55, true, rng)
	_mix_sine_drop(exp_buf, 0.0, 0.9, 150.0, 27.0, 0.9)
	_mix_sweep(exp_buf, 0.0, 1.2, 3600.0, 80.0, 0.8, true, rng)
	_mix_sweep(exp_buf, 0.05, 1.8, 190.0, 55.0, 0.45, false, rng)
	_mix_clatter(exp_buf, 0.2, 5, 0.7, 0.14, rng)
	_streams["explosion"] = _make_wav(exp_buf, false)

	# 10. Nitro ignite
	var ni_buf := _zero_buf(0.95)
	_mix_sine_drop(ni_buf, 0.0, 0.5, 170.0, 38.0, 0.8)
	_mix_sweep(ni_buf, 0.0, 0.45, 500.0, 7000.0, 0.45, true, rng)
	_mix_sweep(ni_buf, 0.02, 0.88, 6000.0, 900.0, 0.28, false, rng)
	_mix_notes_into(ni_buf, [[330.0, 0.0, 0.22, 0.12, 1], [495.0, 0.035, 0.22, 0.12, 1], [990.0, 0.07, 0.22, 0.12, 1]])
	_streams["nitro_ignite"] = _make_wav(ni_buf, false)

	# 11. Nitro ready: crisp square chime
	_streams["nitro_ready"] = _make_wav(_synth_notes([
		[988.0, 0.0, 0.14, 0.5, 3],
		[1319.0, 0.06, 0.14, 0.5, 3],
		[1976.0, 0.12, 0.14, 0.5, 3],
	]), false)

	# 12. Nitro empty
	var ne_buf := _synth_notes([[120.0, 0.0, 0.09, 0.55, 3]])
	_mix_sweep(ne_buf, 0.0, 0.05, 900.0, 600.0, 0.35, false, rng)
	_streams["nitro_empty"] = _make_wav(ne_buf, false)

	# 13. Level up: ascending triangle arpeggio
	_streams["level_up"] = _make_wav(_synth_notes([
		[523.0, 0.0, 0.16, 0.55, 2],
		[659.0, 0.07, 0.16, 0.55, 2],
		[784.0, 0.14, 0.16, 0.55, 2],
		[1047.0, 0.21, 0.22, 0.6, 2],
	]), false)

	# 14. Defeat: descending sawtooth chord
	_streams["defeat"] = _make_wav(_synth_notes([
		[392.0, 0.0, 0.3, 0.55, 1],
		[311.0, 0.16, 0.3, 0.55, 1],
		[233.0, 0.32, 0.3, 0.55, 1],
		[155.0, 0.48, 0.38, 0.6, 1],
	]), false)

	# 15. Warnings (party & boss)
	_streams["warning_party"] = _make_wav(_synth_notes([
		[740.0, 0.0, 0.14, 0.5, 3],
		[740.0, 0.2, 0.14, 0.5, 3],
	]), false)
	_streams["warning_boss"] = _make_wav(_synth_notes([
		[196.0, 0.0, 0.14, 0.65, 1],
		[196.0, 0.2, 0.14, 0.65, 1],
		[196.0, 0.4, 0.14, 0.65, 1],
		[196.0, 0.6, 0.16, 0.65, 1],
	]), false)

	# 16. Mine drop: metallic latch clunk + arming chirp
	var md_buf := _zero_buf(0.18)
	_mix_sine_drop(md_buf, 0.0, 0.09, 260.0, 95.0, 0.55)
	_mix_clatter(md_buf, 0.0, 2, 0.05, 0.18, rng)
	_mix_notes_into(md_buf, [[880.0, 0.05, 0.08, 0.35, 3]])
	_streams["mine_drop"] = _make_wav(md_buf, false)

	# 17. Grenade toss: hollow pneumatic pop/thump
	var gt_buf := _zero_buf(0.16)
	_mix_sine_drop(gt_buf, 0.0, 0.10, 320.0, 110.0, 0.6)
	_mix_sweep(gt_buf, 0.0, 0.11, 1400.0, 320.0, 0.35, false, rng)
	_streams["grenade_toss"] = _make_wav(gt_buf, false)

	# 18. Reverse dash: heavy low punch + gritty reverse thrust burst
	var rd_buf := _zero_buf(0.32)
	_mix_sine_drop(rd_buf, 0.0, 0.22, 220.0, 52.0, 0.8)
	_mix_sweep(rd_buf, 0.0, 0.28, 3200.0, 380.0, 0.55, true, rng)
	_streams["reverse_dash"] = _make_wav(rd_buf, false)

	# 19. Ram plow smash: tight punchy bass kick + crisp steel impact + rewarding harmonic ring
	var ram_buf := _zero_buf(0.30)
	_mix_sine_drop(ram_buf, 0.0, 0.16, 200.0, 56.0, 0.72)
	_mix_sweep(ram_buf, 0.0, 0.085, 3600.0, 750.0, 0.36, true, rng)
	_mix_notes_into(ram_buf, [
		[440.0, 0.0, 0.20, 0.32, 2],
		[660.0, 0.012, 0.22, 0.28, 0],
		[880.0, 0.024, 0.20, 0.20, 2],
	])
	_streams["ram_smash"] = _make_wav(ram_buf, false)

	# 20. Net launch: snappy pneumatic thwip + taut cord unfurl whoosh
	var nl_buf := _zero_buf(0.20)
	_mix_sine_drop(nl_buf, 0.0, 0.08, 420.0, 140.0, 0.52)
	_mix_sweep(nl_buf, 0.0, 0.17, 2600.0, 520.0, 0.48, false, rng)
	_mix_notes_into(nl_buf, [[520.0, 0.01, 0.07, 0.22, 2]])
	_streams["net_launch"] = _make_wav(nl_buf, false)

	# 21. Net snare: weighted anchor thump + metallic cinch clink
	var ns_buf := _zero_buf(0.24)
	_mix_sine_drop(ns_buf, 0.0, 0.14, 190.0, 62.0, 0.62)
	_mix_sweep(ns_buf, 0.0, 0.12, 1600.0, 320.0, 0.32, false, rng)
	_mix_clatter(ns_buf, 0.01, 3, 0.09, 0.16, rng)
	_streams["net_snare"] = _make_wav(ns_buf, false)

	# 22. Oil ignite: fiery low-mid fwoosh + warm crackle bloom
	var oi_buf := _zero_buf(0.42)
	_mix_sine_drop(oi_buf, 0.0, 0.22, 180.0, 48.0, 0.65)
	_mix_sweep(oi_buf, 0.0, 0.18, 320.0, 2600.0, 0.55, true, rng)
	_mix_sweep(oi_buf, 0.06, 0.34, 1800.0, 280.0, 0.45, false, rng)
	_streams["oil_ignite"] = _make_wav(oi_buf, false)

	# Static Coil arc: a hard crack, then a falling buzz
	var zap_buf := _zero_buf(0.22)
	_mix_sweep(zap_buf, 0.0, 0.05, 6400.0, 2400.0, 0.6, true, rng)
	_mix_sweep(zap_buf, 0.02, 0.18, 3800.0, 700.0, 0.4, true, rng)
	_mix_notes_into(zap_buf, [
		[1480.0, 0.0, 0.07, 0.26, 1],
		[990.0, 0.03, 0.12, 0.2, 1],
	])
	_streams["zap"] = _make_wav(zap_buf, false)

	# Saw Blades biting: a short metal rasp
	var saw_buf := _zero_buf(0.16)
	_mix_sweep(saw_buf, 0.0, 0.13, 2400.0, 4600.0, 0.5, true, rng)
	_mix_clatter(saw_buf, 0.0, 4, 0.09, 0.2, rng)
	_mix_notes_into(saw_buf, [[1760.0, 0.0, 0.1, 0.16, 1]])
	_streams["saw_bite"] = _make_wav(saw_buf, false)

	# Seeker Rockets leaving the pod: a thump and a rising whoosh
	var rk_buf := _zero_buf(0.4)
	_mix_sine_drop(rk_buf, 0.0, 0.12, 260.0, 90.0, 0.5)
	_mix_sweep(rk_buf, 0.0, 0.36, 500.0, 3400.0, 0.5, false, rng)
	_streams["rocket_launch"] = _make_wav(rk_buf, false)


	# 23. War Train horn: one short and one long blast of a sour two-note chord
	_streams["train_horn"] = _make_wav(_synth_notes([
		[155.0, 0.0, 0.34, 0.5, 1],
		[185.0, 0.0, 0.34, 0.42, 1],
		[155.0, 0.44, 1.5, 0.55, 1],
		[185.0, 0.44, 1.5, 0.46, 1],
		[233.0, 0.44, 1.5, 0.22, 3],
	]), false)

	# 24. War Train wheel-beat: a dull piston thump with a hiss of exhaust
	var tc_buf := _zero_buf(0.16)
	_mix_sine_drop(tc_buf, 0.0, 0.12, 95.0, 46.0, 0.7)
	_mix_sweep(tc_buf, 0.0, 0.14, 1100.0, 240.0, 0.4, false, rng)
	_streams["train_chuff"] = _make_wav(tc_buf, false)

	# 25. War Train turret shot: heavier and duller than the player's gun
	var ts_buf := _zero_buf(0.14)
	_mix_sine_drop(ts_buf, 0.0, 0.09, 250.0, 70.0, 0.7)
	_mix_sweep(ts_buf, 0.0, 0.1, 3000.0, 520.0, 0.5, true, rng)
	_streams["train_shot"] = _make_wav(ts_buf, false)

	# 25b. War Train weak-point hit: crisp steel crack + resonant tank crit ping
	var twh_buf := _zero_buf(0.18)
	_mix_sine_drop(twh_buf, 0.0, 0.065, 310.0, 115.0, 0.52)
	_mix_sweep(twh_buf, 0.0, 0.055, 5200.0, 1400.0, 0.44, true, rng)
	_mix_notes_into(twh_buf, [
		[880.0, 0.0, 0.13, 0.34, 2],
		[1320.0, 0.008, 0.14, 0.26, 0],
	])
	_streams["train_weak_hit"] = _make_wav(twh_buf, false)

	# 25c. War Train hull hit: shorter, duller armoured steel clang/ricochet
	var thh_buf := _zero_buf(0.12)
	_mix_sine_drop(thh_buf, 0.0, 0.055, 220.0, 88.0, 0.48)
	_mix_sweep(thh_buf, 0.0, 0.05, 3200.0, 900.0, 0.34, true, rng)
	_mix_clatter(thh_buf, 0.0, 2, 0.055, 0.18, rng)
	_streams["train_hull_hit"] = _make_wav(thh_buf, false)

	# 28. War Train gun: a deep report with a long rolling tail
	var ta_buf := _zero_buf(1.1)
	_mix_sine_drop(ta_buf, 0.0, 0.5, 120.0, 32.0, 1.1)
	_mix_sweep(ta_buf, 0.0, 0.16, 2400.0, 300.0, 0.7, true, rng)
	_mix_sweep(ta_buf, 0.1, 0.95, 420.0, 90.0, 0.4, false, rng)
	_streams["train_artillery"] = _make_wav(ta_buf, false)

	# 29. Incoming shell: a falling whistle, rising in loudness to the end
	var tw_buf := _zero_buf(1.1)
	var tw_phase := 0.0
	for i in tw_buf.size():
		var u := float(i) / float(tw_buf.size())
		tw_phase += TAU * lerpf(2300.0, 780.0, u * u) / float(SAMPLE_RATE)
		tw_buf[i] = (sin(tw_phase) * 0.5 + sin(tw_phase * 2.01) * 0.12) * u * u * minf(1.0, (1.0 - u) * 25.0)
	_streams["train_shell_whistle"] = _make_wav(tw_buf, false)

	# 26. War Train engine brake: a slowing machine-gun bark of exhaust pops
	# over a squeal of iron
	var tb_buf := _zero_buf(1.25)
	var tb_at := 0.0
	while tb_at < 1.1:
		var tb_u := tb_at / 1.1
		_mix_sine_drop(tb_buf, tb_at, 0.05, lerpf(210.0, 120.0, tb_u), 55.0, 0.95 * (1.0 - 0.5 * tb_u))
		_mix_sweep(tb_buf, tb_at, 0.03, 1800.0, 500.0, 0.35 * (1.0 - 0.5 * tb_u), true, rng)
		tb_at += lerpf(0.03, 0.062, tb_u)
	var tb_squeal := _synth_screech(1.2, 2300.0, 1250.0, rng)
	for i in tb_squeal.size():
		var u := float(i) / float(tb_squeal.size())
		tb_buf[i] += tb_squeal[i] * 0.22 * sin(PI * u)
	_streams["train_brake"] = _make_wav(tb_buf, false)

	# 27. War Train throttle: a big petrol engine winding up, rough with
	# harmonics, over a rush of exhaust
	var tr_buf := _zero_buf(1.6)
	var tr_phase := 0.0
	for i in tr_buf.size():
		var u := float(i) / float(tr_buf.size())
		var freq := lerpf(38.0, 118.0, u * u * (3.0 - 2.0 * u))
		tr_phase += freq / float(SAMPLE_RATE)
		var saw := fmod(tr_phase, 1.0) * 2.0 - 1.0
		var growl := saw * 0.6 + sin(TAU * tr_phase * 0.5) * 0.5 + sin(TAU * tr_phase * 3.0) * 0.2
		# Uneven firing, so it lopes rather than hums.
		growl *= 0.7 + 0.3 * sin(TAU * tr_phase * 0.25)
		tr_buf[i] = growl * 0.85 * minf(1.0, u * 12.0) * minf(1.0, (1.0 - u) * 4.0)
	_mix_sweep(tr_buf, 0.0, 1.5, 300.0, 1700.0, 0.3, true, rng)
	_streams["train_rev"] = _make_wav(tr_buf, false)

	# 30. Sandworm under the sand: a low grinding rumble that swells until it breaks the surface
	var mr_buf := _zero_buf(1.6)
	var mr_lp := 0.0
	var mr_phase := 0.0
	for i in mr_buf.size():
		var u := float(i) / float(mr_buf.size())
		mr_lp += 0.012 * (rng.randf_range(-1.0, 1.0) - mr_lp)
		mr_phase += TAU * lerpf(30.0, 46.0, u) / float(SAMPLE_RATE)
		var swell := u * u * minf(1.0, (1.0 - u) * 14.0)
		mr_buf[i] = (tanh(mr_lp * 14.0) * 0.6 + sin(mr_phase) * 0.55) * (0.15 + 0.85 * swell) * minf(1.0, u * 30.0)
	_streams["monster_rumble"] = _make_wav(mr_buf, false)

	# 31. Sandworm breach: the ground bursting, then a roar from a very large throat
	var mb_buf := _zero_buf(1.5)
	_mix_sine_drop(mb_buf, 0.0, 0.8, 110.0, 26.0, 1.0)
	_mix_sweep(mb_buf, 0.0, 0.9, 2600.0, 90.0, 0.75, true, rng)
	var mb_phase := 0.0
	var mb_start := int(0.12 * float(SAMPLE_RATE))
	for i in range(mb_start, mb_buf.size()):
		var u := float(i - mb_start) / float(mb_buf.size() - mb_start)
		mb_phase += lerpf(92.0, 58.0, u) * (1.0 + 0.05 * sin(u * 60.0)) / float(SAMPLE_RATE)
		var saw := fmod(mb_phase, 1.0) * 2.0 - 1.0
		var roar := saw * 0.5 + sin(TAU * mb_phase * 0.5) * 0.45 + sin(TAU * mb_phase * 2.5) * 0.16
		mb_buf[i] += roar * 0.7 * minf(1.0, u * 9.0) * (1.0 - u) * (1.0 - u)
	_streams["monster_breach"] = _make_wav(mb_buf, false)

	# A bellow: a reedy low note that rises, breaks and falls away
	var bw_buf := _zero_buf(0.9)
	var bw_phase := 0.0
	for i in bw_buf.size():
		var u := float(i) / float(bw_buf.size())
		var note := lerpf(96.0, 150.0, minf(1.0, u * 3.0)) * (1.0 - 0.35 * maxf(0.0, u - 0.45))
		bw_phase += note * (1.0 + 0.03 * sin(u * 70.0)) / float(SAMPLE_RATE)
		var saw := fmod(bw_phase, 1.0) * 2.0 - 1.0
		var voice := saw * 0.45 + sin(TAU * bw_phase) * 0.5 + sin(TAU * bw_phase * 3.0) * 0.2
		bw_buf[i] = tanh(voice * 1.6) * 0.6 * minf(1.0, u * 14.0) * minf(1.0, (1.0 - u) * 3.0)
	_streams["bellow"] = _make_wav(bw_buf, false)

	# 32. Dromedary spit: a wet, hollow pop
	var ms_buf := _zero_buf(0.2)
	_mix_sine_drop(ms_buf, 0.0, 0.14, 430.0, 150.0, 0.7)
	_mix_sweep(ms_buf, 0.0, 0.12, 2600.0, 600.0, 0.3, false, rng)
	_streams["monster_spit"] = _make_wav(ms_buf, false)

	# 33. Something wet landing: the spit, and a monster coming apart
	var mp_buf := _zero_buf(0.4)
	_mix_sine_drop(mp_buf, 0.0, 0.2, 150.0, 55.0, 0.6)
	_mix_sweep(mp_buf, 0.0, 0.32, 1500.0, 180.0, 0.7, true, rng)
	_streams["monster_splat"] = _make_wav(mp_buf, false)

	# 34. Nitro Bomber priming: rapid rising siren chirp + pressurized fuel hiss
	var bp_buf := _zero_buf(0.42)
	_mix_notes_into(bp_buf, [
		[660.0, 0.0, 0.08, 0.42, 3],
		[880.0, 0.11, 0.08, 0.46, 3],
		[1175.0, 0.22, 0.14, 0.52, 3],
	])
	_mix_sweep(bp_buf, 0.0, 0.38, 900.0, 3600.0, 0.22, false, rng)
	_streams["bomber_prime"] = _make_wav(bp_buf, false)

	# 35. Scrap Hauler alert: bright golden three-note treasure horn
	_streams["hoarder_alert"] = _make_wav(_synth_notes([
		[587.0, 0.0, 0.11, 0.45, 2],
		[740.0, 0.10, 0.11, 0.48, 2],
		[880.0, 0.20, 0.24, 0.55, 2],
	]), false)

	# 36. Scrap Hauler hit spill: crisp metallic scrap clink shower
	var hs_buf := _zero_buf(0.24)
	_mix_clatter(hs_buf, 0.0, 4, 0.16, 0.25, rng)
	_mix_notes_into(hs_buf, [
		[1318.0, 0.0, 0.08, 0.30, 0],
		[1760.0, 0.05, 0.10, 0.28, 0],
	])
	_streams["hoarder_spill"] = _make_wav(hs_buf, false)

	# 37. War Drummer rally beat: heavy wasteland double war-drum thump
	var db_buf := _zero_buf(0.38)
	_mix_sine_drop(db_buf, 0.0, 0.14, 115.0, 42.0, 0.85)
	_mix_sweep(db_buf, 0.0, 0.08, 700.0, 160.0, 0.28, false, rng)
	_mix_sine_drop(db_buf, 0.16, 0.20, 145.0, 46.0, 0.95)
	_mix_sweep(db_buf, 0.16, 0.11, 950.0, 180.0, 0.34, false, rng)
	_streams["drummer_beat"] = _make_wav(db_buf, false)

	# 38. Bike Carrier pod drop: heavy iron ramp clunk + pneumatic latch
	var cd_buf := _zero_buf(0.30)
	_mix_sine_drop(cd_buf, 0.0, 0.16, 175.0, 52.0, 0.78)
	_mix_clatter(cd_buf, 0.03, 3, 0.12, 0.28, rng)
	_mix_sweep(cd_buf, 0.08, 0.18, 2100.0, 460.0, 0.32, false, rng)
	_streams["carrier_drop"] = _make_wav(cd_buf, false)

	# 39. Drop Pod hatch: crisp latch pop + bike rev burst
	var ph_buf := _zero_buf(0.28)
	_mix_sine_drop(ph_buf, 0.0, 0.10, 340.0, 110.0, 0.62)
	_mix_clatter(ph_buf, 0.0, 3, 0.08, 0.22, rng)
	_mix_sweep(ph_buf, 0.05, 0.20, 480.0, 2400.0, 0.42, true, rng)
	_streams["pod_hatch"] = _make_wav(ph_buf, false)

	_generate_ui_streams(rng)


func _generate_ui_streams(rng: RandomNumberGenerator) -> void:
	# Keep frequent ticks dry and quiet. Give the relay a second contact.
	_streams["ui_hover"] = _make_ui_wav(_ui_strike(0.022, 1850.0, 930.0, 0.085, rng))
	var focus := _ui_strike(0.030, 1480.0, 820.0, 0.16, rng)
	_mix_notes_into(focus, [[2140.0, 0.008, 0.018, 0.075, 0]])
	_streams["ui_focus"] = _make_ui_wav(focus)

	var click := _ui_strike(0.055, 590.0, 160.0, 0.34, rng)
	_mix_notes_into(click, [[2280.0, 0.0, 0.012, 0.14, 0], [940.0, 0.013, 0.031, 0.17, 0]])
	_streams["ui_click"] = _make_ui_wav(click)

	# The latch lands first, then a staggered major chord rings out.
	var latch := _ui_strike(0.130, 270.0, 74.0, 0.46, rng)
	_mix_notes_into(latch, [
		[1560.0, 0.0, 0.023, 0.18, 0],
		[330.0, 0.014, 0.112, 0.22, 0],
		[415.3, 0.032, 0.098, 0.18, 0],
		[495.0, 0.050, 0.080, 0.16, 0],
	])
	_streams["ui_cta"] = _make_ui_wav(latch)

	var back := _ui_strike(0.065, 720.0, 135.0, 0.22, rng)
	_mix_sweep(back, 0.004, 0.061, 3700.0, 320.0, 0.24, false, rng)
	_streams["ui_back"] = _make_ui_wav(back)

	var pick := _ui_strike(0.150, 325.0, 85.0, 0.45, rng)
	_mix_clatter(pick, 0.003, 3, 0.020, 0.075, rng)
	_mix_notes_into(pick, [
		[660.0, 0.024, 0.120, 0.20, 0],
		[990.0, 0.055, 0.095, 0.17, 0],
		[1320.0, 0.080, 0.070, 0.095, 0],
	])
	_streams["ui_card_pick"] = _make_ui_wav(pick)

	var toggle := _ui_strike(0.045, 1050.0, 370.0, 0.24, rng)
	_mix_notes_into(toggle, [[1770.0, 0.011, 0.034, 0.14, 0], [680.0, 0.012, 0.023, 0.13, 0]])
	_streams["ui_toggle"] = _make_ui_wav(toggle)
	var disabled := _zero_buf(0.070)
	_mix_sine_drop(disabled, 0.0, 0.070, 185.0, 80.0, 0.26)
	_mix_sweep(disabled, 0.0, 0.045, 740.0, 190.0, 0.18, false, rng)
	_streams["ui_disabled"] = _make_ui_wav(disabled)

	_streams["ui_slider_grab"] = _make_ui_wav(_ui_strike(0.030, 710.0, 1350.0, 0.15, rng))
	_streams["ui_slider_release"] = _make_ui_wav(_ui_strike(0.035, 880.0, 285.0, 0.20, rng))
	_streams["ui_slider_step"] = _make_ui_wav(_ui_strike(0.020, 1630.0, 675.0, 0.065, rng))
	_streams["ui_type"] = _make_ui_wav(_ui_strike(0.022, 1130.0, 375.0, 0.14, rng))
	_streams["ui_caret"] = _make_ui_wav(_ui_strike(0.016, 1360.0, 820.0, 0.048, rng))
	var submit := _ui_strike(0.075, 810.0, 250.0, 0.20, rng)
	_mix_notes_into(submit, [[880.0, 0.005, 0.064, 0.14, 0], [1320.0, 0.025, 0.050, 0.10, 0]])
	_streams["ui_submit"] = _make_ui_wav(submit)

	# Garage upgrades: selecting a part, spending upgrade points (multi-variant
	# for AudioStreamRandomizer), maxing a stat, and counter ticks.
	var garage_select := _ui_strike(0.042, 920.0, 290.0, 0.24, rng)
	_mix_notes_into(garage_select, [[1920.0, 0.009, 0.022, 0.11, 0]])
	_streams["ui_garage_select"] = _make_ui_wav(garage_select)

	var spend_specs: Array = [
		{
			"f0": 410.0, "f1": 105.0,
			"clinks": [[2217.0, 0.008, 0.042, 0.16, 0], [2960.0, 0.028, 0.052, 0.14, 2]],
			"notes": [[659.3, 0.022, 0.115, 0.18, 0], [987.8, 0.046, 0.115, 0.16, 0]],
		},
		{
			"f0": 380.0, "f1": 92.0,
			"clinks": [[2489.0, 0.006, 0.036, 0.15, 0], [3136.0, 0.024, 0.048, 0.13, 2]],
			"notes": [[740.0, 0.020, 0.105, 0.17, 0], [1108.7, 0.044, 0.118, 0.15, 0]],
		},
		{
			"f0": 440.0, "f1": 118.0,
			"clinks": [[1976.0, 0.010, 0.044, 0.16, 0], [2637.0, 0.031, 0.054, 0.14, 2]],
			"notes": [[659.3, 0.024, 0.105, 0.17, 0], [830.6, 0.046, 0.115, 0.16, 0], [1318.5, 0.068, 0.095, 0.10, 0]],
		},
		{
			"f0": 355.0, "f1": 88.0,
			"clinks": [[2093.0, 0.007, 0.038, 0.15, 0], [2794.0, 0.026, 0.050, 0.14, 2]],
			"notes": [[587.3, 0.022, 0.100, 0.16, 0], [987.8, 0.045, 0.118, 0.16, 0]],
		},
	]
	for i in spend_specs.size():
		var spec: Dictionary = spend_specs[i]
		var spend := _ui_strike(0.170, float(spec["f0"]), float(spec["f1"]), 0.36, rng)
		_mix_clatter(spend, 0.002, 2, 0.018, 0.055, rng)
		_mix_notes_into(spend, spec["clinks"])
		_mix_notes_into(spend, spec["notes"])
		_streams["ui_garage_spend_%d" % i] = _make_ui_wav(spend)

	var max_specs: Array = [
		{
			"f0": 295.0, "f1": 74.0,
			"clinks": [[2217.0, 0.007, 0.042, 0.16, 0], [2637.0, 0.022, 0.046, 0.15, 2], [3322.0, 0.040, 0.056, 0.13, 0]],
			"notes": [[659.3, 0.020, 0.160, 0.18, 0], [830.6, 0.044, 0.150, 0.16, 0], [987.8, 0.068, 0.140, 0.16, 0], [1318.5, 0.092, 0.130, 0.13, 0]],
		},
		{
			"f0": 275.0, "f1": 68.0,
			"clinks": [[2093.0, 0.006, 0.040, 0.16, 0], [2794.0, 0.024, 0.048, 0.15, 2], [3520.0, 0.042, 0.054, 0.12, 0]],
			"notes": [[659.3, 0.018, 0.165, 0.18, 0], [987.8, 0.044, 0.155, 0.16, 0], [1108.7, 0.068, 0.140, 0.14, 0], [1318.5, 0.094, 0.130, 0.13, 0]],
		},
	]
	for i in max_specs.size():
		var spec: Dictionary = max_specs[i]
		var maxed := _ui_strike(0.240, float(spec["f0"]), float(spec["f1"]), 0.44, rng)
		_mix_clatter(maxed, 0.003, 3, 0.026, 0.065, rng)
		_mix_notes_into(maxed, spec["clinks"])
		_mix_notes_into(maxed, spec["notes"])
		_streams["ui_garage_max_%d" % i] = _make_ui_wav(maxed)

	var spend_tick_freqs: Array[float] = [2349.0, 2637.0, 2794.0]
	for i in spend_tick_freqs.size():
		var tick := _ui_strike(0.026, 1680.0 + float(i) * 90.0, 840.0, 0.075, rng)
		_mix_notes_into(tick, [[spend_tick_freqs[i], 0.002, 0.018, 0.095, 0]])
		_streams["ui_point_spend_%d" % i] = _make_ui_wav(tick)

	var gain_tick_freqs: Array[float] = [2637.0, 2960.0]
	for i in gain_tick_freqs.size():
		var tick := _zero_buf(0.028)
		_mix_sine_drop(tick, 0.0, 0.026, 1280.0 + float(i) * 80.0, 1840.0 + float(i) * 100.0, 0.08)
		_mix_notes_into(tick, [[gain_tick_freqs[i], 0.003, 0.020, 0.085, 0]])
		_streams["ui_point_gain_%d" % i] = _make_ui_wav(tick)

	var unfit := _ui_strike(0.055, 680.0, 210.0, 0.19, rng)
	_mix_clatter(unfit, 0.003, 2, 0.020, 0.045, rng)
	_streams["ui_weapon_unfit"] = _make_ui_wav(unfit)


static func _ui_strike(dur_s: float, f0: float, f1: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buf := _zero_buf(dur_s)
	_mix_sine_drop(buf, 0.0, dur_s, f0, f1, amp)
	_mix_sweep(buf, 0.0, minf(0.024, dur_s), 5100.0, 850.0, amp * 0.95, false, rng)
	return buf


static func _make_ui_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	# Round off the PCM edges without losing the initial impact.
	var attack := int(SAMPLE_RATE * 0.0004)
	var release := int(SAMPLE_RATE * 0.003)
	for i in attack:
		buf[i] *= float(i) / attack
	for i in release:
		buf[-1 - i] *= float(i) / release
	return _make_wav(buf, false)


static func _zero_buf(seconds: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(ceil(seconds * float(SAMPLE_RATE))))
	buf.fill(0.0)
	return buf


static func _mix_sine_drop(buf: PackedFloat32Array, start_s: float, dur_s: float, f0: float, f1: float, amp: float) -> void:
	var s0 := int(start_s * float(SAMPLE_RATE))
	var count := mini(buf.size() - s0, int(dur_s * float(SAMPLE_RATE)))
	if count <= 0:
		return
	var phase := 0.0
	var log_ratio := log(maxf(1.0, f1) / maxf(1.0, f0))
	for i in count:
		var t := float(i) / float(count)
		var freq := f0 * exp(log_ratio * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := exp(-5.0 * t)
		buf[s0 + i] += sin(phase) * env * amp


static func _mix_sweep(buf: PackedFloat32Array, start_s: float, dur_s: float, f0: float, f1: float, amp: float, crunch_on: bool, rng: RandomNumberGenerator) -> void:
	var s0 := int(start_s * float(SAMPLE_RATE))
	var count := mini(buf.size() - s0, int(dur_s * float(SAMPLE_RATE)))
	if count <= 0:
		return
	var lp := 0.0
	var log_ratio := log(maxf(20.0, f1) / maxf(20.0, f0))
	for i in count:
		var t := float(i) / float(count)
		var cutoff := f0 * exp(log_ratio * t)
		var rc := 1.0 / (TAU * cutoff)
		var dt := 1.0 / float(SAMPLE_RATE)
		var alpha := clampf(dt / (rc + dt), 0.0, 1.0)
		var n := rng.randf_range(-1.0, 1.0)
		lp += alpha * (n - lp)
		var sample := tanh(lp * 3.0) if crunch_on else lp
		var env := exp(-4.8 * t)
		buf[s0 + i] += sample * env * amp


static func _mix_clatter(buf: PackedFloat32Array, start_s: float, hits: int, spread_s: float, amp: float, rng: RandomNumberGenerator) -> void:
	for _h in hits:
		var at := start_s + rng.randf() * spread_s
		var s0 := int(at * float(SAMPLE_RATE))
		var count := mini(buf.size() - s0, int(0.07 * float(SAMPLE_RATE)))
		if count <= 0:
			continue
		var freq := rng.randf_range(1500.0, 4100.0)
		var vol := amp * rng.randf_range(0.5, 1.5) * 2.4
		var phase := 0.0
		for i in count:
			var t := float(i) / float(count)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := exp(-6.5 * t)
			buf[s0 + i] += (sin(phase) * 0.6 + rng.randf_range(-0.4, 0.4)) * env * vol


static func _synth_filtered_noise(dur_s: float, f0: float, f1: float, crunch_on: bool, _unused: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buf := _zero_buf(dur_s)
	_mix_sweep(buf, 0.0, dur_s, f0, f1, 0.9, crunch_on, rng)
	return buf


static func _synth_highpass_noise(dur_s: float, cutoff: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buf := _zero_buf(dur_s)
	var lp := 0.0
	var rc := 1.0 / (TAU * cutoff)
	var dt := 1.0 / float(SAMPLE_RATE)
	var alpha := clampf(dt / (rc + dt), 0.0, 1.0)
	var count := buf.size()
	for i in count:
		var t := float(i) / float(count)
		var n := rng.randf_range(-1.0, 1.0)
		lp += alpha * (n - lp)
		var hp := n - lp
		buf[i] = hp * exp(-5.5 * t) * 0.9
	return buf


static func _synth_screech(dur_s: float, f0: float, f1: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buf := _zero_buf(dur_s)
	var count := buf.size()
	var y1 := 0.0
	var y2 := 0.0
	var log_ratio := log(f1 / f0)
	for i in count:
		var t := float(i) / float(count)
		var freq := f0 * exp(log_ratio * t)
		var w := TAU * freq / float(SAMPLE_RATE)
		var r := 0.94
		var x := rng.randf_range(-1.0, 1.0) * 0.25
		var y := x + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		var attack := minf(1.0, (float(i) / float(SAMPLE_RATE)) / 0.05)
		var decay := exp(-3.5 * t)
		buf[i] = clampf(y * attack * decay * 0.65, -1.0, 1.0)
	return buf


static func _synth_notes(notes: Array) -> PackedFloat32Array:
	# Each note: [freq, delay_s, dur_s, amp, wave_type (0=sine,1=saw,2=tri,3=sq)]
	var max_end := 0.05
	for n in notes:
		max_end = maxf(max_end, float(n[1]) + float(n[2]) + 0.02)
	var buf := _zero_buf(max_end)
	_mix_notes_into(buf, notes)
	return buf


static func _mix_notes_into(buf: PackedFloat32Array, notes: Array) -> void:
	for n in notes:
		var freq: float = n[0]
		var s0 := int(float(n[1]) * float(SAMPLE_RATE))
		var count := mini(buf.size() - s0, int(float(n[2]) * float(SAMPLE_RATE)))
		var amp: float = n[3]
		var wave: int = n[4]
		for i in count:
			var t := float(i) / float(count)
			var p := fposmod((float(i) / float(SAMPLE_RATE)) * freq, 1.0)
			var sample := 0.0
			match wave:
				0: sample = sin(p * TAU)
				1: sample = p * 2.0 - 1.0
				2: sample = 1.0 - 4.0 * absf(p - 0.5)
				3: sample = 1.0 if p < 0.5 else -1.0
			var env := exp(-4.8 * t)
			buf[s0 + i] += sample * env * amp


static func _make_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	if _native_pcm:
		bytes = ClassDB.class_call_static("FastHud", "pack_wav_pcm16", samples)
	else:
		bytes.resize(samples.size() * 2)
		for i in samples.size():
			var v := int(clampf(tanh(samples[i]), -1.0, 1.0) * 32767.0)
			bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
