extends SceneTree

# Screenshots of the Plains' set pieces, each staged from a fresh round: a
# herd grazing, the car driven into one, a stampede turned by a drift, the
# riders at work, the bulls with their lanes showing.
#
#   godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/plains_shots.gd -- <out_dir> [only=<scene>,<scene>] [size=1792x828]
#
# It needs a window (not --headless). A temporary override.cfg with
# `[display] window/size/no_focus=true` keeps it from taking the keyboard.
# Each scene prints what the herds did (PlainsHerds.trampled, turned), so it
# doubles as a check that the mechanics fire.

const RoundHarness := preload("res://tools/round_harness.gd")
const SETUP_FRAME := 8

var _main: Node
var _out_dir := ""
var _only: PackedStringArray = []
var _scenes: Array[Dictionary] = []
var _scene := -1
var _frame := 0
var _herd: PlainsHerds.Herd
var _subject: EnemySystem.Enemy


func _initialize() -> void:
	var size := Vector2i(1792, 828)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("size="):
			var dims := arg.get_slice("=", 1).split("x")
			size = Vector2i(int(dims[0]), int(dims[1]))
		elif arg.begins_with("only="):
			_only = arg.get_slice("=", 1).split(",")
		else:
			_out_dir = arg
	if _out_dir.is_empty():
		print("usage: -s res://tools/plains_shots.gd -- <out_dir> [only=<scene>,...] [size=1792x828]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_size(size)
	Input.emulate_touch_from_mouse = false
	RunState.save_path = "user://plains_shots_save.cfg"
	Profile.save_path = "user://plains_shots_profile.cfg"
	PlayerStats.save_path = "user://plains_shots_stats.cfg"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_build_scenes()


func _ctx() -> BiomeContext:
	return _main._biomes.ctx


func _herds() -> PlainsHerds:
	return PlainsHerds.shared()


# Each scene: "name", "time" (the round clock), "setup" (called once the round
# is running), "keys" (frame -> the keys held), "shots" (frames to save at),
# and "each" (called every frame, optional).
func _build_scenes() -> void:
	var cruise := func(_f: int) -> Array: return [KEY_W]
	var idle := func(_f: int) -> Array: return []
	_add("day_graze", 150.0, func() -> void:
		var p := _ctx().point_ahead(46.0, -6.0)
		_herd = _herds().add_herd(_ctx(), p.x, p.y, 14, 0.4, PlainsHerds.GRAZE),
		func(f: int) -> Array: return [KEY_W] if f < 70 else [], [60, 100])
	_add("bogged", 400.0, func() -> void:
		var p := _ctx().point_ahead(70.0, 0.0)
		_herd = _herds().add_herd(_ctx(), p.x, p.y, 60, 0.4, PlainsHerds.GRAZE),
		func(f: int) -> Array: return [KEY_W] if f < 200 else [], [120, 150, 200, 320],
		func(f: int) -> void:
			if f % 10 == 0 and f >= 90 and f <= 230:
				print("  bogged f%d: %.1f m/s, %.0f m from the herd's middle, state %d" % [f, _main._car.speed, _ctx().distance_to_car(_herd.x, _herd.z), _herd.state]))
	_add("turned", 500.0, func() -> void:
		# A stampede coming south at a car that drifts circles across its front.
		var car: CarBody = _main._car
		_herd = _herds().add_herd(_ctx(), car.x + 38.0, car.z + 130.0, 60, PI, PlainsHerds.GRAZE)
		_herds().spook_toward(_herd, PI, _ctx())
		for k in 10:
			_ctx().spawn("plains_outrider", car.x + 40.0 + 6.0 * float(k), car.z - 50.0 - 4.0 * float(k % 3), 0.0),
		func(f: int) -> Array:
			if f < 110:
				return [KEY_W]
			return [KEY_W, KEY_A, KEY_SPACE] if f % 60 < 40 else [KEY_W, KEY_A],
		[200, 260, 320, 380, 440, 500, 560],
		func(f: int) -> void:
			if f % 30 == 0 and f >= 120:
				print("  turned f%d: herd heading %.2f, turn %.2f, state %d, %.0f m from the car, alive %d, turned %d, trampled %d" % [f, _herd.heading, _herd.turn, _herd.state, _ctx().distance_to_car(_herd.x, _herd.z), _herd.alive, _herds().turned, _herds().trampled]))
	_add("dusk_bedded", 1300.0, func() -> void:
		var p := _ctx().point_ahead(48.0, 4.0)
		_herd = _herds().add_herd(_ctx(), p.x, p.y, 44, 0.0, PlainsHerds.BED),
		func(f: int) -> Array: return [KEY_W] if f < 60 else [], [70, 110])
	_add("midnight", 1760.0, func() -> void:
		var p := _ctx().point_ahead(50.0, -8.0)
		_herd = _herds().add_herd(_ctx(), p.x, p.y, 40, -PI * 0.5, PlainsHerds.GRAZE),
		func(f: int) -> Array: return [KEY_W] if f < 60 else [], [70, 110])
	_add("crossing", 760.0, func() -> void:
		var biome := Biomes.named("plains") as BiomePlains
		biome._next_crossing = _ctx().time + 1.0,
		cruise, [200, 330, 420, 520, 620])
	_add("drover", 420.0, func() -> void:
		var p := _ctx().point_ahead(60.0, -30.0)
		_herd = _herds().add_herd(_ctx(), p.x, p.y, 30, 0.4, PlainsHerds.GRAZE)
		for k in 2:
			_ctx().spawn("plains_drover", p.x - 30.0 + 60.0 * float(k), p.y + 50.0),
		func(f: int) -> Array: return [KEY_W] if f < 40 else [], [150, 240, 300, 380, 470])
	_add("roper", 600.0, func() -> void:
		var car: CarBody = _main._car
		for k in 2:
			_ctx().spawn("plains_roper", car.x - 10.0, car.z + (16.0 if k == 0 else -16.0), PI * 0.5),
		cruise, [150, 210, 280, 360])
	_add("herdbull", 760.0, func() -> void:
		var p := _ctx().point_ahead(60.0, 14.0)
		_subject = _ctx().spawn("plains_herdbull", p.x, p.y),
		func(f: int) -> Array: return [KEY_W] if f < 50 else [], [150, 240, 330, 400, 460, 520])
	_add("stockade", 400.0, func() -> void:
		var p := _ctx().point_ahead(40.0, 10.0)
		_subject = _ctx().spawn("plains_stockade", p.x, p.y, PI * 0.5),
		cruise, [90, 200, 330],
		func(f: int) -> void:
			if f == 100 and _subject != null:
				_subject.hp = _subject.max_hp * 0.6)
	_add("flock", 500.0, func() -> void:
		var car: CarBody = _main._car
		for k in 16:
			_ctx().spawn("plains_strider", car.x + 50.0 + 3.0 * float(k % 4), car.z + 40.0 + 4.0 * float(k / 4), PI),
		cruise, [60, 100])
	_add("palebull", 1792.0, func() -> void: pass, func(f: int) -> Array: return [KEY_W] if f % 240 < 150 else [], [300, 620, 700, 760, 820, 900, 1100, 1400, 1700],
		func(f: int) -> void:
			if f % 20 != 0:
				return
			for e: EnemySystem.Enemy in _main._enemies.active:
				if e.tier > 0:
					print("  palebull f%d: state %d, timer %.1f, %.0f m away, hp %.0f, car %.0f m/s" % [f, e.mon_state, e.mon_timer, _ctx().distance_to_car(e.x, e.z), e.hp, _main._car.speed]))
	# The set pieces along the first 1.5 km of path, visited one after another.
	_add("tour", 200.0, func() -> void: pass, idle, [75, 155, 235, 315, 395, 475, 555],
		func(f: int) -> void:
			var biome := Biomes.named("plains") as BiomePlains
			var base := Route.biome_along(biome.index())
			var stops := [
				[250.0, 8.5, -16.0], [420.0, 0.0, -18.0], [700.0, 75.0, -8.0], [980.0, 110.0, -6.0], [1450.0, 24.0, -16.0], [2020.0, 0.0, -14.0],
			]
			var k := (f - 1) / 80
			if (f - 1) % 80 != 0 or k > stops.size():
				return
			var car: CarBody = _main._car
			var at := Vector2.ZERO
			if k == stops.size():
				var pan: Array = biome.scenery._pan(1)
				at = Vector2(float(pan[0]) - 20.0, float(pan[1]))
			else:
				var on := Route.path_at(base + float(stops[k][0]))
				at = Vector2(on.x + cos(on.z) * float(stops[k][1]) + float(stops[k][2]), on.y - sin(on.z) * float(stops[k][1]))
			car.x = at.x
			car.z = at.y
			car.vx = 0.0
			car.vz = 0.0
			car.heading = PI * 0.5)
	_add("variants", 380.0, func() -> void:
		var car: CarBody = _main._car
		var kinds := ["plains_outrider", "plains_bullcatcher", "plains_longhorn", "plains_stockade", "plains_drover", "plains_roper", "plains_buffalo", "plains_bull", "plains_nightbull"]
		for k in kinds.size():
			_ctx().spawn(kinds[k], car.x + 34.0 + 9.0 * float(k % 5), car.z + (11.0 if k < 5 else -11.0), PI * 0.5),
		cruise, [70, 100])


func _add(scene_name: String, time: float, setup: Callable, keys: Callable, shots: Array, each: Callable = Callable()) -> void:
	if _only.is_empty() or _only.has(scene_name):
		_scenes.append({"name": scene_name, "time": time, "setup": setup, "keys": keys, "shots": shots, "each": each})


func _hold_key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _process(_delta: float) -> bool:
	if _scene < 0 or _frame - SETUP_FRAME > int((_scenes[_scene]["shots"] as Array).back()):
		if _scene >= 0:
			var herds := _herds()
			print("scene %s: trampled %d, turned %d, herds %d, real %d, hp lost %.0f" % [_scenes[_scene]["name"], herds.trampled, herds.turned, herds.herds.size(), herds.real_count, RoundHarness.SAFE_HP - float(_main._hp)])
		_scene += 1
		if _scene >= _scenes.size():
			return true
		_frame = 0
		_herd = null
		_subject = null
		RoundHarness.start_round(_main, "plains", 1234)
		_main._advance_debug_time(float(_scenes[_scene]["time"]) - float(_main._time))
		return false
	var scene: Dictionary = _scenes[_scene]
	_frame += 1
	RoundHarness.keep_alive(_main)
	if _main._phase != GamePhase.PLAYING:
		_main._set_phase(GamePhase.PLAYING)
	if _frame == SETUP_FRAME:
		(scene["setup"] as Callable).call()
	if _frame > SETUP_FRAME:
		var held: Array = (scene["keys"] as Callable).call(_frame - SETUP_FRAME)
		for code: Key in [KEY_W, KEY_A, KEY_D, KEY_S, KEY_SPACE]:
			_hold_key(code, held.has(code))
		Input.flush_buffered_events()
		if (scene["each"] as Callable).is_valid():
			(scene["each"] as Callable).call(_frame - SETUP_FRAME)
	if (scene["shots"] as Array).has(_frame - SETUP_FRAME):
		var path := "%s/%s_%04d.png" % [_out_dir, scene["name"], _frame - SETUP_FRAME]
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
	return false
