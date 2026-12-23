extends SceneTree

# Spawn census: plays a scripted run and reports, minute by minute, what the
# spawner fielded and how hard the run was pressing on the car.
#
#   godot --path . --headless --fixed-fps 60 -s res://tools/census.gd -- [minutes] [seed] [start_seconds]
#
# The car drives the same scripted run-and-drift loop as tools/bench.gd, cannot
# die (its health is topped up every frame, and what was topped up is the
# "dmg" column), and takes a random card at every level-up, so its loadout
# grows the way an unfussy player's would. The scripted loop never goes back
# for scrap, so the car's magnet is stretched to MAGNET_RADIUS to stand in for
# a driver who does.
#
# Columns, per minute of run time:
#   lvl      the car's level at the end of the minute
#   alive    enemies alive, averaged over the minute
#   kills    enemies destroyed in the minute
#   dmg      health the car lost in the minute
#   spawned  enemies that arrived in the minute, by kind
#   events   what the spawner announced in the minute, then what the monsters
#            did in it (sandworm breaches, dromedary spits)
#   molotov  molotovs thrown by molotov bikes in the minute

const MAGNET_RADIUS := 45.0

var _main: Node
var _minutes := 15.0
var _seed := 1234
var _start_seconds := 0.0
var _frame := 0
var _started := false
var _seen: Dictionary = {} # Enemy instance id -> true
var _minute := -1
var _spawned: Dictionary = {} # kind id -> count this minute
var _events: Dictionary = {} # event name -> count this minute
var _alive_sum := 0
var _alive_frames := 0
var _kills_at_minute := 0
var _damage := 0.0
var _molotovs := 0
var _forward_molotov: Callable
var _forward_threat: Callable
var _forward_fx: Callable
var _forward_special_fx: Callable
var _totals: Dictionary = {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_minutes = float(args[0])
	if args.size() > 1:
		_seed = int(args[1])
	if args.size() > 2:
		_start_seconds = float(args[2])
	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _setup_run() -> void:
	seed(_seed)
	_main._start_run()
	seed(_seed)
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
	print("%4s %4s %6s %6s %6s  %-52s %-44s %s" % ["min", "lvl", "alive", "kills", "dmg", "spawned", "events", "molotov"])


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
	print("%4d %4d %6.1f %6d %6.0f  %-52s %-44s %d" % [
		_minute + 1,
		int(_main._level),
		float(_alive_sum) / maxf(1.0, float(_alive_frames)),
		int(_main._kills) - _kills_at_minute,
		_damage,
		_tally(_spawned),
		_tally(_events),
		_molotovs,
	])
	for kind: String in _spawned:
		_totals[kind] = int(_totals.get(kind, 0)) + int(_spawned[kind])
	_spawned.clear()
	_events.clear()
	_alive_sum = 0
	_alive_frames = 0
	_kills_at_minute = int(_main._kills)
	_damage = 0.0
	_molotovs = 0


func _process(_delta: float) -> bool:
	if not _started:
		_setup_run()
		_started = true
	_frame += 1

	# Unkillable: what it takes to refill the car is the damage it took.
	_damage += maxf(0.0, float(_main._stats.max_hp) - float(_main._hp))
	_main._hp = _main._stats.max_hp
	_main._stats.magnet_radius = maxf(float(_main._stats.magnet_radius), MAGNET_RADIUS)
	if _main._phase == GamePhase.LEVELUP:
		var choices: Array = Upgrades.roll_choices(_main._levels, 3, _main._level)
		_main._pick_guard = 0.0
		_main._apply_upgrade(choices[randi() % choices.size()])
	if _main._phase != GamePhase.PLAYING:
		_main._set_phase(GamePhase.PLAYING)

	var enemies: EnemySystem = _main._enemies
	# Worms arrive under the sand, in the monsters' own list.
	for list: Array in [enemies.active, enemies.monsters.burrowed]:
		for enemy: EnemySystem.Enemy in list:
			var key := enemy.get_instance_id()
			if _seen.has(key):
				continue
			_seen[key] = true
			_spawned[enemy.spec.id] = int(_spawned.get(enemy.spec.id, 0)) + 1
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

	var t := fmod(float(_frame) / 60.0, 7.0)
	var drifting := t > 3.2
	_key(KEY_W, true)
	_key(KEY_D, drifting and t < 5.6)
	_key(KEY_A, (not drifting and t > 1.2 and t < 1.9) or t >= 5.6)
	_key(KEY_SPACE, drifting and fmod(t, 1.2) < 0.75)
	_key(KEY_E, t > 0.2 and t < 0.3)
	Input.flush_buffered_events()

	if float(_main._time) >= _start_seconds + _minutes * 60.0:
		print("total spawned: %s" % _tally(_totals))
		return true
	return false
