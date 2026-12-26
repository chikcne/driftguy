extends SceneTree

# Spawn census: plays a scripted round and reports, minute by minute, what the
# spawner fielded, where it arrived, how hard it pressed on the car and how
# fast the car levelled.
#
#   godot --path . --headless --fixed-fps 60 -s res://tools/census.gd -- [minutes] [seed] [start_seconds] [biome=<id>] [magnet=<metres>] [driver=path|circle] [draw=on]
#
# biome=<id> plays a round of that biome (default desert). magnet=<metres>
# sets the base scrap pickup range (default 15, the plan's figure).
#
# driver=path (the default) keeps to the dirt path and fights on the move at
# the pace the plan is built round (a biome's 26 km of path in the 30 minutes
# to midnight is about 15 m/s made good). It runs up the path for RUN_SECONDS,
# weaving and flicking the handbrake into each turn of the weave, then throws
# the car round in one full drifting loop through whatever is chasing it and
# runs on. It steers round what is in the way and backs out when stuck. It
# never turns back for scrap. driver=flat never loops: flat out up the path,
# the player who only runs. driver=circle is the old loop that stays where it
# started: the player who stops and is surrounded.
#
# A headless run skips the drawing nobody sees, which changes none of the
# figures; draw=on leaves it in, to run the drawing code as well.
#
# The car cannot die (its health is topped up every frame, and what was topped
# up is the "dmg" column) and takes a random card at every level-up, so its
# loadout grows the way an unfussy player's would.
#
# Columns, per minute of round time:
#   lvl      the car's level at the end of the minute
#   xp       scrap experience collected in the minute
#   m/s      the car's speed, averaged over the minute
#   alive    enemies alive, averaged over the minute
#   kills    enemies destroyed in the minute
#   dmg      health the car lost in the minute
#   a/s/b    of the enemies that arrived in the minute, the percentage that
#            came in ahead of the car's travel (within 60 degrees of it),
#            alongside, and behind (more than 120 degrees off it)
#   spawned  enemies that arrived in the minute, by kind
#   events   what the spawner announced in the minute, then what the monsters
#            and special raiders did in it
#   molotov  molotovs thrown by molotov bikes in the minute
#
# The last lines give the level at minutes 5, 10, 15 and 20, the whole
# round's arrival shares, and when each nemesis arrived.

const RoundHarness := preload("res://tools/round_harness.gd")

const LOOK_AHEAD := 45.0 # metres up the path the driver aims at
const WEAVE_PERIOD := 6.5 # seconds for one left-right swing across the path
const WEAVE_ANGLE := 0.55 # radians the swing leans off the path
const STEER_DEADBAND := 0.05
const DRIFT_SECONDS := 0.7 # handbrake held into each turn of the weave
const RUN_SECONDS := 5.0 # up the path between loops
const LOOP_SECONDS := 5.0 # the longest a loop is given to come round
const LOOP_MIN_SPEED := 14.0 # a loop is not started slower than this
const STUCK_SPEED := 2.5
const STILL_METRES := 14.0
const STILL_SECONDS := 20.0
const STUCK_SECONDS := 1.2
const REVERSE_SECONDS := 1.1

var _main: Node
var _minutes := 15.0
var _seed := 1234
var _start_seconds := 0.0
var _biome := "desert"
var _magnet := 15.0
var _driver := "path"
var _draw := false
var _frame := 0
var _started := false
var _seen: Dictionary = {} # Enemy instance id -> true
var _minute := -1
var _spawned: Dictionary = {} # kind id -> count this minute
var _events: Dictionary = {} # event name -> count this minute
var _alive_sum := 0
var _alive_frames := 0
var _speed_sum := 0.0
var _kills_at_minute := 0
var _xp_at_minute := 0.0
var _damage := 0.0
var _molotovs := 0
var _arrived := [0, 0, 0] # ahead, alongside, behind: this minute
var _arrived_total := [0, 0, 0]
var _levels_at: Dictionary = {} # minute -> level at its end
var _nemeses: Array[String] = []
var _travel_x := 1.0
var _travel_z := 0.0
var _avoid := World.AvoidanceResult.new()
var _stuck := 0.0
var _still := 0.0 # seconds since the car was last STILL_METRES from _still_at
var _still_at := Vector2.ZERO
var _run_left := RUN_SECONDS
var _loop_left := 0.0
var _loop_side := 1.0
var _loop_turned := 0.0
var _last_heading := 0.0
var _reverse := 0.0
var _reverse_side := 1.0
var _forward_molotov: Callable
var _forward_threat: Callable
var _forward_fx: Callable
var _forward_special_fx: Callable
var _totals: Dictionary = {}


func _initialize() -> void:
	var positional := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("biome="):
			_biome = arg.get_slice("=", 1)
		elif arg.begins_with("magnet="):
			_magnet = float(arg.get_slice("=", 1))
		elif arg.begins_with("driver="):
			_driver = arg.get_slice("=", 1)
		elif arg == "draw=on":
			_draw = true
		else:
			match positional:
				0: _minutes = float(arg)
				1: _seed = int(arg)
				2: _start_seconds = float(arg)
			positional += 1
	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _setup_run() -> void:
	DevTuning.set_value("pickup_radius", _magnet, false)
	RoundHarness.start_round(_main, _biome, _seed)
	RoundHarness.draw_only_if_seen(_main, _draw)
	if _start_seconds > 0.0:
		_main._advance_debug_time(_start_seconds)
	_forward_molotov = _main._cb_throw_molotov
	_main._cb_throw_molotov = Callable(self, "_count_molotov")
	_forward_threat = _main._spawner.on_threat
	_main._spawner.on_threat = Callable(self, "_count_threat")
	_forward_fx = _main._monsters.on_fx
	_main._monsters.on_fx = Callable(self, "_count_fx")
	_forward_special_fx = _main._specials.on_fx
	_main._specials.on_fx = Callable(self, "_count_special_fx")
	_minute = int(floor(float(_main._time) / 60.0))
	_kills_at_minute = int(_main._kills)
	_xp_at_minute = _xp()
	var along := Route.travel_heading_at(_main._car.x, _main._car.z)
	_travel_x = sin(along)
	_travel_z = cos(along)
	print("=== census: %s round, %.0f minutes from %.0fs, seed %d, %s driver, pickup range %.0f m ===" % [_biome, _minutes, _start_seconds, _seed, _driver, _magnet])
	print("%4s %4s %6s %5s %6s %6s %6s %-9s  %-52s %-44s %s" % ["min", "lvl", "xp", "m/s", "alive", "kills", "dmg", "a/s/b %", "spawned", "events", "molotov"])


# All the scrap experience the car has collected this round.
func _xp() -> float:
	var total := float(_main._scrap)
	for level in range(1, int(_main._level)):
		total += Upgrades.scrap_needed(level)
	return total


func _count_molotov(x: float, y: float, z: float, aim_x: float, aim_z: float, damage: float) -> void:
	_molotovs += 1
	_forward_molotov.call(x, y, z, aim_x, aim_z, damage)


func _count_threat(threat: EnemySystem.Threat) -> void:
	_events[threat.kind] = int(_events.get(threat.kind, 0)) + 1
	if _forward_threat.is_valid():
		_forward_threat.call(threat)


func _count_fx(fx: String, x: float, z: float, size: float) -> void:
	if fx == "breach" or fx == "spit":
		_events[fx] = int(_events.get(fx, 0)) + 1
	_forward_fx.call(fx, x, z, size)


func _count_special_fx(fx: String, x: float, z: float, size: float) -> void:
	if fx in ["prime", "carrier_drop", "pod_hatch", "hoarder_escape"]:
		_events[fx] = int(_events.get(fx, 0)) + 1
	_forward_special_fx.call(fx, x, z, size)


func _key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


static func _tally(counts: Dictionary) -> String:
	var names := counts.keys()
	names.sort()
	var parts: Array[String] = []
	for name: String in names:
		parts.append("%s %d" % [name, counts[name]])
	return " ".join(parts)


func _close_minute() -> void:
	var arrivals: int = _arrived[0] + _arrived[1] + _arrived[2]
	var shares := "-"
	if arrivals > 0:
		shares = "%d/%d/%d" % [roundi(100.0 * _arrived[0] / arrivals), roundi(100.0 * _arrived[1] / arrivals), roundi(100.0 * _arrived[2] / arrivals)]
	print("%4d %4d %6.0f %5.1f %6.1f %6d %6.0f %-9s  %-52s %-44s %d" % [
		_minute + 1,
		int(_main._level),
		_xp() - _xp_at_minute,
		_speed_sum / maxf(1.0, float(_alive_frames)),
		float(_alive_sum) / maxf(1.0, float(_alive_frames)),
		int(_main._kills) - _kills_at_minute,
		_damage,
		shares,
		_tally(_spawned),
		_tally(_events),
		_molotovs,
	])
	_levels_at[_minute + 1] = int(_main._level)
	for kind: String in _spawned:
		_totals[kind] = int(_totals.get(kind, 0)) + int(_spawned[kind])
	for i in 3:
		_arrived_total[i] += _arrived[i]
		_arrived[i] = 0
	_spawned.clear()
	_events.clear()
	_alive_sum = 0
	_alive_frames = 0
	_speed_sum = 0.0
	_kills_at_minute = int(_main._kills)
	_xp_at_minute = _xp()
	_damage = 0.0
	_molotovs = 0


# Where an enemy that has just arrived stands, against the way the car is
# travelling: 0 ahead, 1 alongside, 2 behind.
func _note_arrival(enemy: EnemySystem.Enemy) -> void:
	var car: CarBody = _main._car
	var dx := enemy.x - car.x
	var dz := enemy.z - car.z
	var reach := sqrt(dx * dx + dz * dz)
	if reach < 0.01:
		return
	var along := (dx * _travel_x + dz * _travel_z) / reach
	_arrived[0 if along > 0.5 else (2 if along < -0.5 else 1)] += 1
	if enemy.tier > 0:
		_nemeses.append("%s tier %d at %s" % [enemy.spec.title, enemy.tier, _clock(float(_main._time))])
	elif enemy.final_boss:
		_nemeses.append("%s (final boss) at %s" % [enemy.spec.title, _clock(float(_main._time))])


static func _clock(time_s: float) -> String:
	return "%d:%04.1f" % [int(time_s / 60.0), fmod(time_s, 60.0)]


func _process(_delta: float) -> bool:
	if not _started:
		_setup_run()
		_started = true
	_frame += 1

	# Unkillable: what it takes to refill the car is the damage it took.
	_damage += RoundHarness.keep_alive(_main)
	if _main._phase == GamePhase.LEVELUP:
		var choices: Array = Upgrades.roll_choices(_main._levels, 3, _main._level)
		_main._pick_guard = 0.0
		if not choices.is_empty():
			_main._apply_upgrade(choices[randi() % choices.size()])
	if _main._phase != GamePhase.PLAYING:
		_main._set_phase(GamePhase.PLAYING)

	# The way the car is travelling: its own motion, or the corridor's
	# heading while it is all but stopped.
	var car: CarBody = _main._car
	if car.vx * car.vx + car.vz * car.vz > 16.0:
		var pace := sqrt(car.vx * car.vx + car.vz * car.vz)
		_travel_x = lerpf(_travel_x, car.vx / pace, 0.02)
		_travel_z = lerpf(_travel_z, car.vz / pace, 0.02)
	_speed_sum += sqrt(car.vx * car.vx + car.vz * car.vz)

	var enemies: EnemySystem = _main._enemies
	# Worms arrive under the sand, in the monsters' own list.
	for list: Array in [enemies.active, enemies.monsters.burrowed]:
		for enemy: EnemySystem.Enemy in list:
			var key := enemy.get_instance_id()
			if _seen.has(key):
				continue
			_seen[key] = true
			_spawned[enemy.spec.id] = int(_spawned.get(enemy.spec.id, 0)) + 1
			_note_arrival(enemy)
	_alive_sum += enemies.active.size()
	_alive_frames += 1

	var minute := int(floor(float(_main._time) / 60.0))
	if minute != _minute:
		_close_minute()
		_minute = minute
		# Enemy objects are freed as they die, and an id can come round again.
		_seen.clear()
		for enemy in enemies.active:
			_seen[enemy.get_instance_id()] = true
		for worm in enemies.monsters.burrowed:
			_seen[worm.get_instance_id()] = true

	if _driver == "circle":
		_drive_circle()
	else:
		_drive_path(car)
	Input.flush_buffered_events()

	if float(_main._time) >= _start_seconds + _minutes * 60.0:
		_report()
		return true
	return false


func _report() -> void:
	print("total spawned: %s" % _tally(_totals))
	var marks: Array[String] = []
	for minute: int in [5, 10, 15, 20, 25, 30]:
		if _levels_at.has(minute):
			marks.append("%d at %d:00" % [_levels_at[minute], minute])
	print("level: %s" % ", ".join(marks))
	var arrivals: int = _arrived_total[0] + _arrived_total[1] + _arrived_total[2]
	if arrivals > 0:
		print("arrived: %d%% ahead, %d%% alongside, %d%% behind (of %d)" % [
			roundi(100.0 * _arrived_total[0] / arrivals), roundi(100.0 * _arrived_total[1] / arrivals),
			roundi(100.0 * _arrived_total[2] / arrivals), arrivals,
		])
	var car: CarBody = _main._car
	print("driven: to (%.0f, %.0f), %.1f km from the start" % [car.x, car.z, sqrt(car.x * car.x + car.z * car.z) / 1000.0])
	print("nemesis: %s" % ("none" if _nemeses.is_empty() else "; ".join(_nemeses)))
	var hurt: Dictionary = _main._biomes.damage_by_tag
	if not hurt.is_empty():
		print("hurt by the biome: %s" % _tally(hurt))


# Says so when the car has gone nowhere for STILL_SECONDS, and what holds it:
# the raiders and the scenery within a few metres.
func _note_standstill(car: CarBody) -> void:
	var at := Vector2(car.x, car.z)
	if at.distance_to(_still_at) > STILL_METRES:
		_still_at = at
		_still = 0.0
		return
	_still += 1.0 / 60.0
	if _still < STILL_SECONDS:
		return
	_still = 0.0
	var crowd := {}
	for e: EnemySystem.Enemy in _main._enemies.active:
		if Vector2(e.x, e.z).distance_to(at) < 7.0:
			crowd[e.spec.id] = int(crowd.get(e.spec.id, 0)) + 1
	var walls: Array[String] = []
	for o in (_main._world as World).obstacles_near(car.x, car.z, 7.0):
		var off := Vector2(o.x - car.x, o.y - car.z)
		if off.length() < 7.0 + o.z:
			walls.append("(%.1f, %.1f) r %.1f" % [off.x, off.y, o.z])
	print("     went nowhere for %d s at %.1f min: (%.0f, %.0f) in %s, heading %.0f; within 7 m: %s; scenery %s" % [
		int(STILL_SECONDS), float(_main._time) / 60.0, car.x, car.z, Route.biome_id_at(car.x, car.z), rad_to_deg(car.heading), _tally(crowd), ", ".join(walls)])


# Keeps to the path, weaving across it and drifting into each turn.
func _drive_path(car: CarBody) -> void:
	_note_standstill(car)
	var t := float(_frame) / 60.0
	var along := Route.travel_heading_at(car.x, car.z)
	var aim := Route.nearest_path_point(car.x + sin(along) * LOOK_AHEAD, car.z + cos(along) * LOOK_AHEAD)
	aim = Biomes.at(car.x, car.z).way_round(Vector2(car.x, car.z), aim)
	var want := along
	if absf(aim.x - car.x) + absf(aim.y - car.z) > 1.0:
		want = atan2(aim.x - car.x, aim.y - car.z)
	var swing := fmod(t, WEAVE_PERIOD) / WEAVE_PERIOD
	want += sin(swing * TAU) * WEAVE_ANGLE
	var speed := sqrt(car.vx * car.vx + car.vz * car.vz)
	(_main._world as World).steer_around_obstacles(car.x, car.z, car.heading, want, 1.7, maxf(speed, 10.0), 1.0, 2.2, INF, _avoid.side_bias, _avoid)
	var off := SimMath.wrap_angle(_avoid.heading - car.heading)

	# Backs out of whatever it has driven into.
	if _reverse > 0.0:
		_reverse -= 1.0 / 60.0
		_key(KEY_W, false)
		_key(KEY_S, true)
		# The brake never turns into a reverse gear: the back dash is the only
		# way out of a dead end.
		_key(KEY_X, true)
		_key(KEY_A, _reverse_side > 0.0)
		_key(KEY_D, _reverse_side < 0.0)
		_key(KEY_SPACE, false)
		_key(KEY_E, false)
		return
	_key(KEY_X, false)
	_stuck = _stuck + 1.0 / 60.0 if speed < STUCK_SPEED and t > 2.0 else 0.0
	if _stuck > STUCK_SECONDS:
		_stuck = 0.0
		_loop_left = 0.0
		_reverse = REVERSE_SECONDS
		_reverse_side = 1.0 if off > 0.0 else -1.0

	# One full drifting loop, through whatever is chasing.
	if _loop_left > 0.0:
		_loop_left -= 1.0 / 60.0
		_loop_turned += absf(SimMath.wrap_angle(car.heading - _last_heading))
		_last_heading = car.heading
		if _loop_turned >= TAU - 0.6 or _avoid.avoiding and _loop_turned > PI:
			_loop_left = 0.0
		_key(KEY_S, false)
		_key(KEY_W, true)
		_key(KEY_D, _loop_side > 0.0)
		_key(KEY_A, _loop_side < 0.0)
		_key(KEY_SPACE, fmod(_loop_left, 1.1) > 0.45)
		_key(KEY_E, false)
		return
	if _driver == "path":
		_run_left -= 1.0 / 60.0
		if _run_left <= 0.0 and speed > LOOP_MIN_SPEED and not _avoid.avoiding:
			_run_left = RUN_SECONDS
			_loop_left = LOOP_SECONDS
			_loop_side = -_loop_side
			_loop_turned = 0.0
			_last_heading = car.heading
			return

	# The handbrake goes on as the weave turns back across the path, which
	# is where a player throws the tail out.
	var turning := fmod(swing + 0.25, 0.5) * WEAVE_PERIOD < DRIFT_SECONDS
	_key(KEY_S, false)
	_key(KEY_W, true)
	_key(KEY_D, off > STEER_DEADBAND)
	_key(KEY_A, off < -STEER_DEADBAND)
	_key(KEY_SPACE, turning and speed > 12.0 and not _avoid.avoiding)
	_key(KEY_E, fmod(t, 9.0) < 0.1)


# The run-and-drift loop tools/bench.gd drives: it goes nowhere.
func _drive_circle() -> void:
	var t := fmod(float(_frame) / 60.0, 7.0)
	var drifting := t > 3.2
	_key(KEY_W, true)
	_key(KEY_D, drifting and t < 5.6)
	_key(KEY_A, (not drifting and t > 1.2 and t < 1.9) or t >= 5.6)
	_key(KEY_SPACE, drifting and fmod(t, 1.2) < 0.75)
	_key(KEY_E, t > 0.2 and t < 0.3)
