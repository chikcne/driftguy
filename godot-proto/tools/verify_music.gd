extends SceneTree

const FRAME_SECONDS := 1.0 / 60.0
const LOAD_TIMEOUT_MSEC := 20000
const SHORTEST_LOOP_SECONDS := 180.0
const MAIN_BOOT_FRAMES := 90

var _failures := 0
var _music: GameMusic


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		_failures += 1


func _follow_for(seconds: float, phase: int, biome_id: String, clock_seconds: float) -> void:
	for frame in int(round(seconds / FRAME_SECONDS)):
		_music.follow(phase, biome_id, clock_seconds, FRAME_SECONDS)
		await process_frame


func _follow_until_sounding(track: String, phase: int, biome_id: String, clock_seconds: float) -> void:
	var deadline := Time.get_ticks_msec() + LOAD_TIMEOUT_MSEC
	while not _is_sounding(track) and Time.get_ticks_msec() < deadline:
		_music.follow(phase, biome_id, clock_seconds, FRAME_SECONDS)
		await process_frame
		OS.delay_msec(2)


func _is_sounding(track: String) -> bool:
	var path: String = GameMusic.TRACK_FILES[track]
	for deck in _music._decks:
		if deck.playing and deck.stream != null and deck.stream.resource_path == path:
			return true
	return false


func _decks_playing() -> int:
	var count := 0
	for deck in _music._decks:
		if deck.playing:
			count += 1
	return count


func _muffled() -> bool:
	return AudioServer.is_bus_effect_enabled(_music._bus_index, _music._muffle_slot)


func _check_every_loop_loads() -> void:
	for track: String in GameMusic.TRACK_FILES:
		var stream := load(GameMusic.TRACK_FILES[track]) as AudioStreamOggVorbis
		_check(stream != null and stream.get_length() >= SHORTEST_LOOP_SECONDS,
				"%s loads as a loop of %.0f s" % [track, stream.get_length() if stream != null else 0.0])
	for biome_id: String in Route.BIOME_ORDER:
		_check(GameMusic.TRACK_FILES.has(biome_id), "The %s biome has a track" % biome_id)


func _check_player() -> void:
	_music = GameMusic.new()
	root.add_child(_music)
	_music.setup()

	await _follow_until_sounding(GameMusic.TRACK_OUTPOST, GamePhase.TITLE, "desert", 0.0)
	_check(_is_sounding(GameMusic.TRACK_OUTPOST), "The title plays the outpost track")
	var outpost_stream := load(GameMusic.TRACK_FILES[GameMusic.TRACK_OUTPOST]) as AudioStreamOggVorbis
	_check(outpost_stream.loop, "A track that has started is set to loop")
	await _follow_for(1.0, GamePhase.OUTPOST, "desert", 0.0)
	_check(_music.current_track() == GameMusic.TRACK_OUTPOST and _decks_playing() == 1, "Entering the garage keeps the same track playing")

	await _follow_until_sounding("desert", GamePhase.PLAYING, "desert", 5.0)
	_check(_is_sounding("desert"), "Driving off starts the biome's track at once")
	await _follow_for(GameMusic.FADE_OUT_SECONDS + 0.5, GamePhase.PLAYING, "desert", 8.0)
	_check(not _is_sounding(GameMusic.TRACK_OUTPOST) and _decks_playing() == 1, "The outpost track stops once it has faded out")

	await _follow_for(GameMusic.BIOME_SETTLE_SECONDS - 1.0, GamePhase.PLAYING, "plains", 20.0)
	_check(_music.current_track() == "desert", "A biome border crossed for under 4 s does not change the track")
	await _follow_for(0.5, GamePhase.PLAYING, "desert", 24.0)
	await _follow_for(GameMusic.BIOME_SETTLE_SECONDS - 1.0, GamePhase.PLAYING, "plains", 25.0)
	_check(_music.current_track() == "desert", "Dipping back over the border restarts the 4 s wait")
	await _follow_for(1.5, GamePhase.PLAYING, "plains", 29.0)
	_check(_music.current_track() == "plains", "Staying in the new biome switches to its track")
	await _follow_until_sounding("plains", GamePhase.PLAYING, "plains", 30.0)
	_check(_is_sounding("plains"), "The new biome's track plays")

	await _follow_for(0.5, GamePhase.PAUSED, "plains", 40.0)
	_check(_muffled() and _is_sounding("plains"), "Pausing low-passes the music and keeps it playing")
	await _follow_for(1.5, GamePhase.PLAYING, "plains", 41.0)
	_check(not _muffled(), "Resuming opens the filter again")

	await _follow_for(GameMusic.MIDNIGHT_HUSH_SECONDS - 1.0, GamePhase.PLAYING, "plains", Biome.MIDNIGHT)
	_check(_music.current_track() == GameMusic.TRACK_MIDNIGHT and not _is_sounding(GameMusic.TRACK_MIDNIGHT),
			"At 30:00 the midnight track is chosen but held back for the hush")
	_check(not _is_sounding("plains"), "The biome track has faded out during the hush")
	await _follow_until_sounding(GameMusic.TRACK_MIDNIGHT, GamePhase.PLAYING, "plains", Biome.MIDNIGHT + 4.0)
	_check(_is_sounding(GameMusic.TRACK_MIDNIGHT), "After the hush the midnight track plays")
	await _follow_for(2.0, GamePhase.PLAYING, "rainforest", Biome.MIDNIGHT + 60.0)
	await _follow_for(GameMusic.BIOME_SETTLE_SECONDS + 1.0, GamePhase.PLAYING, "rainforest", Biome.MIDNIGHT + 70.0)
	_check(_music.current_track() == GameMusic.TRACK_MIDNIGHT, "Driving on into the next biome after midnight keeps the midnight track")

	await _follow_for(GameMusic.DEATH_FADE_OUT_SECONDS + 0.3, GamePhase.DYING, "rainforest", Biome.MIDNIGHT + 80.0)
	_check(_decks_playing() == 0, "Dying fades the music out")
	await _follow_until_sounding(GameMusic.TRACK_OUTPOST, GamePhase.GAMEOVER, "rainforest", Biome.MIDNIGHT + 80.0)
	_check(_is_sounding(GameMusic.TRACK_OUTPOST), "The run-end screen brings the outpost track back")
	_music.queue_free()


func _check_main_scene() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for frame in MAIN_BOOT_FRAMES:
		await process_frame
	var music: GameMusic = main.get("_music")
	_check(music != null and music.current_track() == GameMusic.TRACK_OUTPOST, "The game boots to its title with the outpost track chosen")
	_check(AudioServer.get_bus_index(GameMusic.BUS) != -1 and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(GameMusic.BUS)), DevTuning.music_volume_db),
			"The Music bus exists at Dev Mode's music volume")
	main.queue_free()


func _run() -> void:
	_check_every_loop_loads()
	await _check_player()
	await _check_main_scene()
	print("Music verification: ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)
