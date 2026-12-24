extends SceneTree

# Screenshots of what the Desert adds, each at its own place and hour, for
# checking that it reads from the fixed camera at phone size. A windowed run
# (--headless draws nothing):
#
#   godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/desert_shots.gd -- <out_dir> [size=1792x828] [only=avenue,dawn] [seed=1234]
#
# The car is put on the path at each scene's distance, the clock is set, and
# it drives on by autopilot until the shot. Scenes, in clock order:
#
#   avenue    0:05   the paired poles and scrap breadcrumbs out of Last Pump
#   gate      0:40   the first path gate, at 400 m
#   railhead  3:00   the buffer stop, the handcar and the signboard
#   devil     5:00   a dust devil, plain and then charged with the car's smoke
#   block     8:00   the first roadblock and its crew
#   boneyard  10:00  the Boneyard's wrecks and a tighter gate
#   spires    17:00  the Spires at golden hour
#   night     25:00  the path poles' reflectors after dark
#   dawn      29:40  the western light, then False Dawn stalking, locked and spent

const RoundHarness := preload("res://tools/round_harness.gd")
const LOADOUT: Array[String] = ["rich", "fan", "linger", "ember", "toxic", "gun", "mines"]
const CRUISE := 21.0

var _main: Node
var _out_dir := ""
var _seed := 1234
var _only: PackedStringArray = []
var _scenes: Array[Dictionary] = []
var _scene := -1
var _frame := 0 # frames into the scene
var _shots_left: Array = []
var _started := false
var _devil: DesertDevils.Devil
var _dawn_shots := {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("size="):
			DisplayServer.window_set_size(Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1))))
		elif arg.begins_with("only="):
			_only = value.split(",")
		elif arg.begins_with("seed="):
			_seed = int(value)
		else:
			_out_dir = arg
	if _out_dir == "":
		print("godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/desert_shots.gd -- <out_dir> [size=1792x828] [only=avenue,dawn] [seed=1234]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	# name, clock, metres of path from the outpost (or "x": metres east), frames to each shot
	_scenes = [
		{"name": "avenue", "clock": 5.0, "along": 120.0, "shots": [150]},
		{"name": "gate", "clock": 40.0, "along": 300.0, "shots": [240, 330, 420]},
		{"name": "railhead", "clock": 180.0, "x": 3900.0, "shots": [150, 260]},
		{"name": "devil", "clock": 300.0, "along": 5200.0, "shots": [130, 165, 250, 290]},
		{"name": "block", "clock": 480.0, "block": 0, "shots": [330, 420, 520]},
		{"name": "boneyard", "clock": 600.0, "x": 8600.0, "shots": [200, 420]},
		{"name": "spires", "clock": 1020.0, "x": 15400.0, "shots": [200, 420]},
		{"name": "night", "clock": 1500.0, "x": 19000.0, "shots": [200], "raiders": true},
		{"name": "dawn", "clock": 1780.0, "x": 15400.0, "shots": [3600]},
	]
	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		if not RoundHarness.start_round(_main, "desert", _seed):
			quit(1)
			return true
		var levels: Dictionary = _main._levels
		for id in LOADOUT:
			levels[id] = 3
		_main._stats = Upgrades.derive_stats(levels)
		Upgrades.apply_to_car(_main._car, _main._stats)
		_main._sync_car_attachments()
		_main.autopilot = Callable(self, "_pilot")
		return _next_scene()
	RoundHarness.keep_alive(_main)
	_main._scrap = 0.0
	if _main._phase != GamePhase.PLAYING:
		_main._set_phase(GamePhase.PLAYING)
	_frame += 1
	var scene := _scenes[_scene]
	match scene["name"]:
		"devil":
			_stage_devil()
		"dawn":
			_stage_dawn()
	if not _shots_left.is_empty() and _frame >= int(_shots_left[0]):
		_shots_left.pop_front()
		_save("%s_%d" % [scene["name"], _frame])
	if _shots_left.is_empty():
		return _next_scene()
	return false


func _next_scene() -> bool:
	_scene += 1
	while _scene < _scenes.size() and not _only.is_empty() and not _only.has(_scenes[_scene]["name"]):
		_scene += 1
	if _scene >= _scenes.size():
		quit(0)
		return true
	var scene := _scenes[_scene]
	_frame = 0
	_shots_left = (scene["shots"] as Array).duplicate()
	var ctx: BiomeContext = _main._biomes.ctx
	var at: Vector3
	if scene.has("block"):
		var desert := Biomes.named("desert") as BiomeDesert
		var spot: Vector3 = desert._ground.block_spot(int(scene["block"]))
		at = Route.path_at(Route.path_locate(spot.x, spot.y).x - 170.0)
	elif scene.has("x"):
		at = Route.path_at(Route.path_along_at_x(float(scene["x"])))
	else:
		at = Route.path_at(Route.path_along_at_x(0.0) + float(scene["along"]))
	var car: CarBody = _main._car
	car.reset()
	car.x = at.x
	car.z = at.y
	car.heading = Route.travel_heading_at(at.x, at.y)
	_main._world.update_around(car.x, car.z)
	_main._rails.update_around(car.x, car.z)
	_main._snap_camera()
	_main._advance_debug_time(float(scene["clock"]) - float(_main._time))
	ctx.suspend_spawns(not bool(scene.get("raiders", false)))
	if not bool(scene.get("raiders", false)):
		for e: EnemySystem.Enemy in _main._enemies.active.duplicate():
			ctx.dismiss(e)
	print("scene %s at %.0f, %.0f, clock %.0f" % [scene["name"], car.x, car.z, _main._time])
	return false


# Follows the path at a steady pace, drifting now and then so there is smoke.
func _pilot(_dt: float) -> Vector3:
	var car: CarBody = _main._car
	if _scene >= _scenes.size():
		return Vector3.ZERO
	var target := Route.path_point_ahead(car.x, car.z, 26.0)
	var desired := atan2(target.x - car.x, target.y - car.z)
	var steer := clampf(SimMath.wrap_angle(desired - car.heading) * 2.2 - car.yaw_rate * 0.35, -1.0, 1.0)
	return Vector3(steer, 1.0 if car.speed < CRUISE else 0.0, 0.0)


# A devil of its own, 40 m up the path, then charged.
func _stage_devil() -> void:
	var desert := Biomes.named("desert") as BiomeDesert
	var ctx: BiomeContext = _main._biomes.ctx
	var devils: DesertDevils = desert._devils
	if _frame == 60:
		devils._start(ctx)
		_devil = devils.devils[devils.devils.size() - 1]
		var ahead := Route.path_point_ahead(_main._car.x, _main._car.z, 55.0)
		_devil.base_x = ahead.x
		_devil.base_z = ahead.y + 11.0
		_devil.x = _devil.base_x
		_devil.z = _devil.base_z
	if _frame == 170 and _devil != null:
		devils._charge(_devil, ctx)


# The Dawn's states as they first come up.
func _stage_dawn() -> void:
	var desert := Biomes.named("desert") as BiomeDesert
	var dawn: DesertDawn = desert._dawn
	if _frame == 500:
		_save("dawn_light_rising")
	for copy in dawn.copies:
		var names := {DesertDawn.STALK: "stalk", DesertDawn.LOCK: "lock", DesertDawn.CHARGE: "charge", DesertDawn.SPENT: "spent", DesertDawn.STUNNED: "stunned", DesertDawn.HORN: "horn"}
		if not names.has(copy.state):
			continue
		var key: String = names[copy.state]
		var wait := 0.9 if copy.state == DesertDawn.LOCK else (1.0 if copy.state == DesertDawn.SPENT else 0.3)
		if copy.state == DesertDawn.STALK:
			wait = 5.0
		if copy.t >= wait and not _dawn_shots.has(key):
			_dawn_shots[key] = true
			_save("dawn_%s" % key)
		# And whenever it is close enough to be seen whole.
		var near := "near_%s" % key
		var apart := Vector2(copy.e.x - _main._car.x, copy.e.z - _main._car.z)
		if absf(apart.x) < 34.0 and absf(apart.y) < 16.0 and not _dawn_shots.has(near):
			_dawn_shots[near] = true
			_save("dawn_%s" % near)


func _save(shot_name: String) -> void:
	var path := "%s/%s.png" % [_out_dir, shot_name]
	root.get_texture().get_image().save_png(path)
	print("saved ", path, " ", root.size)
