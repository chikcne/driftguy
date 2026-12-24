class_name GameMusic
extends Node

const BUS := "Music"
const TRACK_NONE := ""
const TRACK_OUTPOST := "outpost"
const TRACK_MIDNIGHT := "midnight"
const TRACK_FILES := {
	"desert": "res://music/01_desert.ogg",
	"plains": "res://music/02_plains.ogg",
	"rainforest": "res://music/03_rainforest.ogg",
	"suburban": "res://music/04_suburban.ogg",
	"urban": "res://music/05_urban.ogg",
	"subterranean": "res://music/06_subterranean.ogg",
	"magma": "res://music/07_magma.ogg",
	"hell": "res://music/08_hell.ogg",
	TRACK_OUTPOST: "res://music/09_outpost.ogg",
	TRACK_MIDNIGHT: "res://music/10_midnight.ogg",
}
const DECK_COUNT := 2
const FADE_OUT_SECONDS := 2.0
const FADE_IN_SECONDS := 2.0
const DEATH_FADE_OUT_SECONDS := 0.6
const MIDNIGHT_HUSH_SECONDS := 4.0
const MIDNIGHT_FADE_IN_SECONDS := 0.4
const BIOME_SETTLE_SECONDS := 4.0
const SILENT_LEVEL := 0.001
const MUFFLE_OPEN_HZ := 20000.0
const MUFFLE_BYPASS_HZ := 18000.0
const MUFFLE_PAUSED_HZ := 600.0
const MUFFLE_LEVELUP_HZ := 1800.0
const MUFFLE_RATE := 9.0

var _bus_index := -1
var _muffle: AudioEffectLowPassFilter
var _muffle_slot := 0
var _muffle_hz := MUFFLE_OPEN_HZ
var _muffle_target_hz := MUFFLE_OPEN_HZ
var _decks: Array[AudioStreamPlayer] = []
var _deck_levels: Array[float] = []
var _live_deck := 0
var _streams := {}
var _requested := {}
var _wanted := TRACK_NONE
var _playing := TRACK_NONE
var _hush_left := 0.0
var _fade_in_seconds := FADE_IN_SECONDS
var _fade_out_seconds := FADE_OUT_SECONDS
var _settling_track := TRACK_NONE
var _settling_seconds := 0.0


func setup() -> void:
	_bus_index = AudioServer.get_bus_index(BUS)
	if _bus_index == -1:
		_bus_index = AudioServer.bus_count
		AudioServer.add_bus(_bus_index)
		AudioServer.set_bus_name(_bus_index, BUS)
		AudioServer.set_bus_send(_bus_index, "Master")
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = MUFFLE_OPEN_HZ
	_muffle_slot = AudioServer.get_bus_effect_count(_bus_index)
	AudioServer.add_bus_effect(_bus_index, _muffle)
	AudioServer.set_bus_effect_enabled(_bus_index, _muffle_slot, false)
	for index in DECK_COUNT:
		var deck := AudioStreamPlayer.new()
		deck.name = "Deck%d" % index
		deck.bus = BUS
		deck.volume_db = linear_to_db(SILENT_LEVEL)
		add_child(deck)
		_decks.append(deck)
		_deck_levels.append(0.0)


func _exit_tree() -> void:
	for track: String in _requested:
		if not _streams.has(track):
			ResourceLoader.load_threaded_get(TRACK_FILES[track])


func current_track() -> String:
	return _wanted


func follow(phase: int, biome_id: String, clock_seconds: float, dt: float) -> void:
	match phase:
		GamePhase.TITLE, GamePhase.OUTPOST, GamePhase.GAMEOVER:
			_muffle_target_hz = MUFFLE_OPEN_HZ
			play(TRACK_OUTPOST)
		GamePhase.PLAYING:
			_muffle_target_hz = MUFFLE_OPEN_HZ
			_follow_drive(biome_id, clock_seconds, dt)
		GamePhase.PAUSED:
			_muffle_target_hz = MUFFLE_PAUSED_HZ
		GamePhase.LEVELUP:
			_muffle_target_hz = MUFFLE_LEVELUP_HZ
		GamePhase.DYING:
			_muffle_target_hz = MUFFLE_OPEN_HZ
			play(TRACK_NONE, 0.0, FADE_IN_SECONDS, DEATH_FADE_OUT_SECONDS)
		_:
			_muffle_target_hz = MUFFLE_OPEN_HZ
			play(TRACK_NONE)


func play(track: String, hush_seconds := 0.0, fade_in_seconds := FADE_IN_SECONDS, fade_out_seconds := FADE_OUT_SECONDS) -> void:
	if track == _wanted:
		return
	_wanted = track
	_hush_left = hush_seconds
	_fade_in_seconds = fade_in_seconds
	_fade_out_seconds = fade_out_seconds
	_settling_track = TRACK_NONE
	_request_stream(track)


func _follow_drive(biome_id: String, clock_seconds: float, dt: float) -> void:
	var track := TRACK_MIDNIGHT if clock_seconds >= Biome.MIDNIGHT else biome_id
	if not TRACK_FILES.has(track) or track == _wanted:
		_settling_track = TRACK_NONE
		return
	var arriving_from_a_screen := _wanted == TRACK_NONE or _wanted == TRACK_OUTPOST
	if arriving_from_a_screen:
		play(track)
		return
	if track == TRACK_MIDNIGHT:
		play(track, MIDNIGHT_HUSH_SECONDS, MIDNIGHT_FADE_IN_SECONDS)
		return
	if track != _settling_track:
		_settling_track = track
		_settling_seconds = 0.0
	_settling_seconds += dt
	if _settling_seconds >= BIOME_SETTLE_SECONDS:
		play(track)


func _request_stream(track: String) -> void:
	if track == TRACK_NONE or _streams.has(track) or _requested.has(track):
		return
	_requested[track] = true
	ResourceLoader.load_threaded_request(TRACK_FILES[track], "AudioStream")


func _stream_is_ready(track: String) -> bool:
	if _streams.has(track):
		return true
	var path: String = TRACK_FILES[track]
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	var stream: AudioStream = null
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		stream = ResourceLoader.load_threaded_get(path) as AudioStream
	if stream == null:
		push_warning("GameMusic: could not load %s" % path)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_streams[track] = stream
	return true


func _start_wanted_track() -> void:
	_playing = _wanted
	var stream: AudioStream = _streams.get(_wanted)
	if stream == null:
		return
	_live_deck = (_live_deck + 1) % DECK_COUNT
	var deck := _decks[_live_deck]
	deck.stop()
	deck.stream = stream
	_deck_levels[_live_deck] = 0.0
	deck.volume_db = linear_to_db(SILENT_LEVEL)
	deck.play()


func _process(delta: float) -> void:
	AudioServer.set_bus_volume_db(_bus_index, DevTuning.music_volume_db)
	_hush_left = maxf(0.0, _hush_left - delta)
	if _playing != _wanted:
		if _wanted == TRACK_NONE:
			_playing = TRACK_NONE
		elif _hush_left <= 0.0 and _stream_is_ready(_wanted):
			_start_wanted_track()
	for index in DECK_COUNT:
		var deck := _decks[index]
		var holds_wanted_track := index == _live_deck and _playing == _wanted and _wanted != TRACK_NONE
		var fade_seconds := _fade_in_seconds if holds_wanted_track else _fade_out_seconds
		_deck_levels[index] = move_toward(_deck_levels[index], 1.0 if holds_wanted_track else 0.0, delta / fade_seconds)
		deck.volume_db = linear_to_db(maxf(SILENT_LEVEL, sqrt(_deck_levels[index])))
		if _deck_levels[index] <= 0.0 and deck.playing:
			deck.stop()
	_muffle_hz = SimMath.damp(_muffle_hz, _muffle_target_hz, MUFFLE_RATE, delta)
	_muffle.cutoff_hz = _muffle_hz
	AudioServer.set_bus_effect_enabled(_bus_index, _muffle_slot, _muffle_hz < MUFFLE_BYPASS_HZ)
