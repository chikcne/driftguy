extends SceneTree

# Fights Hell's final boss on autopilot, through the game's own systems, and
# reports how it went.
#
#   godot --path . --headless --fixed-fps 60 -s res://tools/hell_fight.gd -- [level=N] [seed=N] [clock=SECONDS] [from=path|rail] [skip=METRES] [limit=MINUTES] [trace=SECONDS] [phase=N] [shots=DIR] [every=SECONDS] [draw=on]
#
#   level=N    the car's level: N - 1 random cards, as the census takes them
#              (default 32, what the census reaches at 20:00).
#   clock=S    the round clock on the way in (default 1300; past 1800 it is
#              dark and a Forerunner comes too).
#   from=rail  arrive along the railway instead of the path.
#   skip=M     how far out to start (default 420 m).
#   limit=M    give up after this many minutes of the fight (default 12).
#   phase=N    go straight to that phase of the fight.
#   draw=on    run the drawing code in a headless run too. It is skipped
#              there otherwise, which changes nothing about the fight.
#   trace=S    print where everything is every S seconds, and how thick the
#              smoke is on the bells.
#
# The driver plays as the fight asks and no better: it holds a drift in a
# circle round the block until it stalls, runs at the nearest glowing band,
# comes round for another, and parks in the daylight at the end. It lays its
# own tyre smoke and rams with its own bumper; nothing here touches the boss.
# It does not dodge. The car cannot die: what it lost is reported by cause.
#
# It fails (exit code 1) if the run is not won in time.

const RoundHarness := preload("res://tools/round_harness.gd")

var _main: Node
var _level := 32
var _seed := 7
var _clock := 1300.0
var _rail := false
var _skip := 420.0
var _limit := 12.0
var _skip_to := 0
var _attack := false
var _at_band: PrimeMover.Band
var _lean := 0.85
var _orbit_at := 13.5
var _shot_dir := ""
var _trace := 0.0
var _next_trace := 0.0
var _shot_every := 5.0
var _next_shot := 0.0
var _started := false
var _hurt := 0.0
var _hp := 100.0
var _frame := 0
var _seconds := 0.0
var _fought := 0.0
var _said := 0
var _slow := 0.0
var _way := 1.0
var _phase_from := 0.0
var _hurt_by_phase := [0.0, 0.0, 0.0, 0.0]
var _smoky := 0.0
var _tagged := 0.0
var _struck_by := {}
var _stall_at := 0.0
var _draw := false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"level": _level = int(value)
			"seed": _seed = int(value)
			"clock": _clock = float(value)
			"from": _rail = value == "rail"
			"skip": _skip = float(value)
			"limit": _limit = float(value)
			"shots": _shot_dir = value
			"lean": _lean = float(value)
			"orbit": _orbit_at = float(value)
			"phase": _skip_to = int(value)
			"trace": _trace = float(value)
			"every": _shot_every = float(value)
			"draw": _draw = value == "on"
			_: push_error("hell_fight: unknown argument '%s'" % arg)
	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _prime() -> PrimeMover:
	return (Biomes.named("hell") as BiomeHell).prime


func _setup_run() -> void:
	RoundHarness.start_round(_main, "hell", _seed)
	RoundHarness.draw_only_if_seen(_main, _draw)
	DevTuning.train_spawn_rate = 0.0
	_main._advance_debug_time(_clock)
	for _n in _level - 1:
		var choices := Upgrades.roll_choices(_main._levels, 3, _n + 2)
		if not choices.is_empty():
			var pick: Upgrades.UpgradeDef = choices[randi() % choices.size()]
			_main._levels[pick.id] = int(_main._levels[pick.id]) + 1
	_main._level = _level
	_main._derive_stats()
	_hp = _main._stats.max_hp
	var pit := HellTerminus.centre()
	var car: CarBody = _main._car
	car.reset()
	if _rail:
		car.x = pit.x - _skip
		car.z = Route.rail_z_at(minf(car.x, Route.rail_x_max()))
		car.heading = PI * 0.5
	else:
		var on := Route.path_at(Route.path_locate(pit.x, pit.y).x - _skip)
		car.x = on.x
		car.z = on.y
		car.heading = on.z
	_main._world.reset_world()
	_main._world.update_around(car.x, car.z)
	_main._rails.reset()
	_main._rails.update_around(car.x, car.z)
	_main._snap_camera()
	_main.autopilot = Callable(self, "_pilot")
	if _shot_dir != "":
		DirAccess.make_dir_recursive_absolute(_shot_dir)
	var cards: Array[String] = []
	for id: String in _main._levels:
		if int(_main._levels[id]) > 0:
			cards.append("%s %d" % [id, _main._levels[id]])
	print("hell_fight: level %d, seed %d, clock %d, by %s; health %d, smoke %.0f, ram plow %.1f" % [_level, _seed, int(_clock), "rail" if _rail else "path", int(_hp), _main._stats.smoke_damage, _main._stats.ram_plow_mass])
	print("hell_fight: %s" % ", ".join(cards))


func _key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _toward(tx: float, tz: float, brake_to: float = INF) -> Vector3:
	var car: CarBody = _main._car
	var want := atan2(tx - car.x, tz - car.z)
	var turn := SimMath.wrap_angle(want - car.heading)
	var steer := clampf(turn * 2.4 - car.yaw_rate * 0.22, -1.0, 1.0)
	if car.speed > brake_to:
		return Vector3(steer, 0.0, 1.0)
	return Vector3(steer, 1.0 if absf(turn) < 1.6 or car.speed < 9.0 else 0.4, 0.0)


func _pilot(_dt: float) -> Vector3:
	var prime := _prime()
	var car: CarBody = _main._car
	var pit := HellTerminus.centre()
	_key(KEY_SPACE, false)
	match prime.mode:
		PrimeMover.WAITING, PrimeMover.VENTING:
			var out := Vector2(car.x - pit.x, car.z - pit.y)
			if out.length() > 60.0:
				# In by the mouth, west of the middle.
				if _rail:
					return _toward(minf(car.x + 25.0, pit.x - 40.0), Route.rail_z_at(minf(car.x + 25.0, Route.rail_x_max())))
				var ahead := Route.path_point_ahead(car.x, car.z, 25.0)
				if ahead.distance_to(Vector2(car.x, car.z)) < 8.0:
					ahead = pit
				return _toward(ahead.x, ahead.y)
			return _orbit(prime.x, prime.z, _orbit_at)
		PrimeMover.RUNNING:
			if prime.phase == 3:
				# Round and round beside the rails, and it comes to the smoke.
				var side := 1.0 if car.z >= pit.y else -1.0
				return _orbit(pit.x, pit.y + side * 15.0, 6.5, 12.0)
			return _orbit(prime.x, prime.z, _orbit_at)
		PrimeMover.STALLED:
			return _ram(prime)
		PrimeMover.DAYLIGHT, PrimeMover.LIFTING:
			var away := Vector2(car.x - pit.x, car.z - pit.y).length()
			return _toward(pit.x, pit.y, 3.0 if away < 9.0 else maxf(6.0, away * 0.5))
	return Vector3(0.0, 0.0, 1.0)


# Round a point at a radius, tail out: the handbrake keeps the slide going.
func _orbit(cx: float, cz: float, radius: float, pace: float = 14.0) -> Vector3:
	var car: CarBody = _main._car
	var ox := car.x - cx
	var oz := car.z - cz
	var out := sqrt(ox * ox + oz * oz)
	var bearing := atan2(ox, oz)
	if out > radius + 9.0:
		# Which way round is shorter from here.
		var moving := SimMath.wrap_angle(car.heading - bearing)
		_way = 1.0 if moving >= 0.0 else -1.0
		return _toward(cx + sin(bearing + _way * 0.7) * radius, cz + cos(bearing + _way * 0.7) * radius)
	# The way it should travel: along the circle, and in or out to regain it.
	var travel := bearing + _way * (PI * 0.5 + clampf((out - radius) * 0.14, -0.7, 0.9))
	# The nose points inside that: that is the drift.
	var slide := -_way * car.get_drift_angle()
	var steer := clampf(SimMath.wrap_angle(travel + _way * _lean - car.heading) * 2.6 - car.yaw_rate * 0.35, -1.0, 1.0)
	_key(KEY_SPACE, car.speed > 7.0 and slide < _lean + 0.15 or car.speed > pace)
	return Vector3(steer, 1.0 if car.speed < pace + 5.0 else 0.4, 0.3 if car.speed > pace + 12.0 else 0.0)


func _ram(prime: PrimeMover) -> Vector3:
	var car: CarBody = _main._car
	var best: PrimeMover.Band = null
	var score := INF
	for band in prime.bands:
		if not band.open:
			continue
		var at := prime.at_local(band.at.x, band.at.z)
		var far := Vector2(at.x - car.x, at.y - car.z).length()
		if far < score:
			score = far
			best = band
	if best == null:
		return _orbit(prime.x, prime.z, _orbit_at)
	var at := prime.at_local(best.at.x, best.at.z)
	var ox := sin(prime.heading + best.faces)
	var oz := cos(prime.heading + best.faces)
	var rx := car.x - at.x
	var rz := car.z - at.y
	var out := rx * ox + rz * oz # metres off its face
	var aside := absf(rx * oz - rz * ox)
	var facing := absf(SimMath.wrap_angle(atan2(-rx, -rz) - car.heading))
	# Nose against it and out of speed: back off with the dash and come again.
	if out < 9.0 and out > 0.0 and facing < 0.8 and car.speed < 9.0 and not _main._dashing():
		_key(KEY_X, true)
		_attack = true
		return Vector3(0.0, 0.0, 0.0)
	_key(KEY_X, false)
	if _main._dashing():
		return Vector3(0.0, 0.0, 0.0)
	if best != _at_band:
		_at_band = best
		_attack = false
	if out < 2.0 or aside > out * 1.4:
		_attack = false
	elif out > 11.0 or facing < 0.5:
		_attack = true
	if _attack:
		return _toward(at.x, at.y)
	# Out to a run-up, by the way the car is already going.
	var side := signf(rx * oz - rz * ox)
	return _toward(at.x + ox * 13.0 + oz * side * 4.0, at.y + oz * 13.0 - ox * side * 4.0, 24.0)


func _process(delta: float) -> bool:
	if not _started:
		_setup_run()
		_started = true
	_frame += 1
	_seconds += delta
	var prime := _prime()
	if _main._phase == GamePhase.GAMEOVER:
		_report("WON" if String(_main._run_result.get("reason", "")) == RunState.END_WON else "LOST")
		quit(0 if String(_main._run_result.get("reason", "")) == RunState.END_WON else 1)
		return true
	var lost := RoundHarness.keep_alive(_main)
	if _skip_to > 1 and prime.mode == PrimeMover.RUNNING:
		prime.phase = _skip_to - 1
		prime.mode = PrimeMover.VENTING
		prime._timer = 0.1
		_skip_to = 0
	if prime.mode > PrimeMover.WAITING and prime.mode < PrimeMover.DYING:
		_hurt += lost
		if lost > 4.0:
			_blame(lost)
		_hurt_by_phase[prime.phase] += lost
		_fought += delta
		if prime.mode == PrimeMover.RUNNING:
			for drink in prime._drink:
				_smoky += drink * delta * 0.25
	if _main._phase == GamePhase.LEVELUP:
		var choices: Array = Upgrades.roll_choices(_main._levels, 3, _main._level)
		_main._pick_guard = 0.0
		if not choices.is_empty():
			_main._apply_upgrade(choices[randi() % choices.size()])
	if _main._phase != GamePhase.PLAYING:
		_main._set_phase(GamePhase.PLAYING)
	while _said < prime.journal.size():
		print("  %s   (lost %d so far)" % [prime.journal[_said], int(_hurt)])
		_said += 1
	var car: CarBody = _main._car
	# Nosed in with nowhere to go: back dash, as a player would.
	_slow = _slow + delta if car.speed < 1.5 and prime.mode < PrimeMover.DYING and _seconds > 2.0 else 0.0
	if prime.mode != PrimeMover.STALLED:
		_key(KEY_X, _slow > 0.8)
	if _shot_dir != "" and _seconds >= _next_shot and DisplayServer.get_name() != "headless":
		_next_shot = _seconds + _shot_every
		root.get_texture().get_image().save_png("%s/f%04d_p%d_m%d.png" % [_shot_dir, int(_seconds), prime.phase, prime.mode])
	if _trace > 0.0 and _seconds >= _next_trace:
		_next_trace = _seconds + (minf(_trace, 0.4) if prime.mode == PrimeMover.STALLED else _trace)
		if prime.mode == PrimeMover.STALLED and _at_band != null:
			var to := prime.to_local(car.x, car.z)
			print("      %s, attack %s, car at (%.0f, %.0f) of the block, dashing %s" % [_at_band.title, _attack, to.x, to.y, _main._dashing()])
		var thick := []
		for bell in PrimeMover.BELLS:
			for reach in PrimeMover.BELL_REACH:
				var at := prime.at_local(bell.x + signf(bell.x) * reach, bell.y)
				thick.append(snappedf(_main._smoke.sample_density(at.x, at.y), 0.1))
		print("    %5.1f m%d t%d  out %5.1f  %4.1f m/s slip %4d smoke %.2f  boss (%d) %4d deg  choke %4d  %s" % [
			_seconds, prime.mode, prime._track, Vector2(car.x - prime.x, car.z - prime.z).length(), car.speed,
			roundi(rad_to_deg(car.get_drift_angle())), car.smoke_intensity(), int(prime.x - HellTerminus.centre().x), roundi(rad_to_deg(prime.heading)), int(prime.choke), thick])
	Input.flush_buffered_events()
	if _fought > _limit * 60.0 or _seconds > _limit * 60.0 + 90.0:
		_report("NOT WON in time, phase %d, choke %.0f" % [prime.phase, prime.choke])
		quit(1)
		return true
	return false


# Which raider was nearest when the car was struck, for hits no hazard owns up to.
func _blame(lost: float) -> void:
	var car: CarBody = _main._car
	var tagged := 0.0
	for tag: String in _main._biomes.damage_by_tag:
		tagged += float(_main._biomes.damage_by_tag[tag])
	var owned := tagged - _tagged
	_tagged = tagged
	if owned > lost * 0.5:
		return
	var by := "nothing near"
	var near := 14.0
	for e: EnemySystem.Enemy in _main._enemies.active:
		var far := Vector2(e.x - car.x, e.z - car.z).length()
		if far < near:
			near = far
			by = (e.spec as EnemySystem.EnemySpec).id
	_struck_by[by] = snappedf(float(_struck_by.get(by, 0.0)) + lost, 1.0)


func _report(what: String) -> void:
	var prime := _prime()
	print("hell_fight: %s. The fight took %d:%02d, %d stalls, %d rams; the bells drank %.0f%% of what they can." % [what, int(_fought) / 60, int(_fought) % 60, prime.stalls, prime.rams, 100.0 * _smoky / maxf(1.0, _fought)])
	for e: EnemySystem.Enemy in _main._enemies.active:
		if e.tier > 0:
			print("hell_fight: Forerunner %d has %d%% of its health left" % [e.tier, roundi(100.0 * e.hp / e.max_hp)])
	print("hell_fight: the car lost %d (its own health is %d): %d, %d, %d by phase; by cause %s; by raiders %s" % [int(_hurt), int(_hp), int(_hurt_by_phase[1]), int(_hurt_by_phase[2]), int(_hurt_by_phase[3]), _main._biomes.damage_by_tag, _struck_by])
