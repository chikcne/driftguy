extends SceneTree

# Screenshots of the Magma, each staged from a fresh round: the lava at each
# stage of the clock from one spot, the car on the shore and in the lava, and
# the set pieces.
#
#   godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/magma_shots.gd -- <out_dir> [only=<scene>,...] [at=METRES] [across=METRES] [dots=on] [size=1792x828]
#
#   at, across  where the clock scenes stand: metres along the path into the
#               Magma, and metres to the right of it.
#   dots=on     draws the game's own idea of the ground over the picture, on a
#               2 m grid: a red dot where Lava says open lava, a blue one on
#               skin. The dots must fill the painted lava and stop at its edge.
#
# It needs a window (not --headless). A temporary override.cfg with
# `[display] window/size/no_focus=true` keeps it from taking the keyboard.

const RoundHarness := preload("res://tools/round_harness.gd")
const SETUP_FRAME := 8

var _main: Node
var _out_dir := ""
var _only: PackedStringArray = []
var _scenes: Array[Dictionary] = []
var _scene := -1
var _frame := 0
var _at := 2600.0
var _across := 30.0
var _dots := false
var _pin := 0 # frames of the scene the car is held still for
var _dot_node: MultiMeshInstance3D
var _subject: EnemySystem.Enemy


func _initialize() -> void:
	var size := Vector2i(1792, 828)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("size="):
			var dims := arg.get_slice("=", 1).split("x")
			size = Vector2i(int(dims[0]), int(dims[1]))
		elif arg.begins_with("only="):
			_only = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("at="):
			_at = float(arg.get_slice("=", 1))
		elif arg.begins_with("across="):
			_across = float(arg.get_slice("=", 1))
		elif arg == "dots=on":
			_dots = true
		else:
			_out_dir = arg
	if _out_dir.is_empty():
		print("usage: -s res://tools/magma_shots.gd -- <out_dir> [only=<scene>,...] [at=METRES] [across=METRES] [dots=on]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_size(size)
	Input.emulate_touch_from_mouse = false
	RunState.save_path = "user://magma_shots_save.cfg"
	Profile.save_path = "user://magma_shots_profile.cfg"
	PlayerStats.save_path = "user://magma_shots_stats.cfg"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_build_scenes()


func _ctx() -> BiomeContext:
	return _main._biomes.ctx


func _magma() -> BiomeMagma:
	return Biomes.named("magma") as BiomeMagma


# Puts the car on a spot: metres along the path into the Magma and metres to
# the right of it, facing along the path.
func _stand(along: float, across: float) -> void:
	var on := Route.path_at(Route.biome_along(_magma().index()) + along)
	var car: CarBody = _main._car
	car.x = on.x + cos(on.z) * across
	car.z = on.y - sin(on.z) * across
	car.vx = 0.0
	car.vz = 0.0
	car.heading = on.z


func _build_scenes() -> void:
	var idle := func(_f: int) -> Array: return []
	for minute: int in [0, 9, 14, 17, 27, 30]:
		_add("clock_%02d" % minute, float(minute) * 60.0 + 10.0, func() -> void: _stand(_at, _across), idle, [110])
	_add("pad", 1000.0, func() -> void:
		var pad := Lava.pads[4]
		_stand(pad.w - Route.biome_along(_magma().index()) - 12.0, 0.0), idle, [110])
	_add("rail", 1700.0, func() -> void:
		var on := Route.rail_at(Route.rail_along_at_x(Lava.west_x + 9000.0))
		var car: CarBody = _main._car
		car.x = on.x
		car.z = on.y - 6.0
		car.vx = 0.0
		car.vz = 0.0, idle, [110])
	# The junction, a depot, an outpost's gate, and the Ladle Train.
	_add("junction", 1000.0, func() -> void: _by_depot(true), idle, [110])
	_add("depot", 1700.0, func() -> void: _by_depot(false), idle, [110])
	_add("gate", 1000.0, func() -> void:
		for outpost in Route.outposts():
			var centre := Route.outpost_centre(outpost)
			if absf(centre.x - Lava.east_x) < 200.0:
				_put(Vector2(centre.x - 40.0, centre.y), PI * 0.5), idle, [110])
	_add("ladle", 1700.0, func() -> void:
		_ctx().suspend_spawns(true)
		var on := Route.rail_at(Route.rail_along_at_x(Lava.west_x + 9000.0))
		# The line is laid as the car goes along it; this car has not.
		for n in range(0, int(on.x) + 1500, 100):
			Rails.ensure_around(float(n), Route.rail_z_at(float(n)))
		_put(Vector2(on.x, on.y - 9.0), PI * 0.5)
		_pin = 5000
		_main._train.send_now(),
		idle, [165, 240, 300, 360, 420, 480, 540, 600, 660, 720], func(f: int) -> void:
			var ladles := _magma().ladles
			if f == 150:
				_main._biomes.on_shell(_main._car.x + 8.0, _main._car.z - 4.0, 4.0)
			for train in _main._train.trains:
				for c in train.cars:
					if c.kind == "tanker" and c.alive and _ctx().distance_to_car(c.x, c.z) < 14.0:
						_main._train._hurt_weak(train, c, 99999.0, TrainSystem.DMG_RAM, c.x, c.z, 0.0, -1.0)
					if c.kind == "tanker" and c.alive and _ctx().distance_to_car(c.x, c.z) < 14.0:
						_main._train._hurt_weak(train, c, 99999.0, TrainSystem.DMG_RAM, c.x, c.z, 0.0, -1.0)
					if f % 60 == 0:
						print("  ladle f%d: %s at %.0f, %.0f m, alive %s, tips %d, chills %d" % [f, c.kind, c.x - _main._car.x, _ctx().distance_to_car(c.x, c.z), c.alive, ladles.tips, ladles.chills]))
	_add("parade", 60.0, _parade, idle, [70])
	# Drifting on hot ground until the tyres cook, and then until they blow.
	_add("cook", 1300.0, func() -> void:
		_ctx().suspend_spawns(true)
		_put(_find(_at, 0.36, 0.5), 0.5, 20.0),
		func(f: int) -> Array: return [KEY_W, KEY_A, KEY_SPACE] if f % 40 < 12 else [KEY_W, KEY_A],
		[120, 200, 280, 360, 440, 520], func(f: int) -> void: _tell("cook", f))
	# Flat out into a lake.
	_add("lake", 1300.0, func() -> void:
		_ctx().suspend_spawns(true)
		var from := _find(_at, 0.4, 0.9)
		var to := Lava.nearest_lava(from.x, from.y, 60.0)
		_put(from, atan2(to.x - from.x, to.y - from.y), 18.0),
		func(_f: int) -> Array: return [KEY_W], [45, 65, 90, 120], func(f: int) -> void: _tell("lake", f))
	# A pack that takes the straight line across a lake to the car.
	_add("cut", 1400.0, func() -> void:
		_ctx().suspend_spawns(true)
		var lake := _find(_at, -9.0, -0.6)
		var shore := Lava.nearest_dry(lake.x, lake.y, 90.0, 0.4)
		var away := (lake - shore).normalized()
		# Across the widest water from this bit of shore.
		var most := 0.0
		for turn in 24:
			var way := Vector2.from_angle(TAU * float(turn) / 24.0)
			var wet := Lava.lava_between(shore.x, shore.y, shore.x + way.x * 70.0, shore.y + way.y * 70.0)
			if wet > most:
				most = wet
				away = way
		lake = shore + away * 60.0
		_pin = 1000
		_put(shore, atan2(shore.x - lake.x, shore.y - lake.y))
		for n in 10:
			var kind: String = [Slaggers.CINDER_BIKE, Slaggers.CLINKER, Slaggers.HAULER][n % 3]
			_ctx().spawn(kind, lake.x + away.x * 10.0 + away.y * (float(n) - 5.0) * 4.0, lake.y + away.y * 10.0 - away.x * (float(n) - 5.0) * 4.0),
		idle, [40, 70, 100, 130, 160, 200], func(f: int) -> void: _tell("cut", f))
	# What heat does to the smokes and oil: Frost laid in a slide out over a
	# lake, Frost and oil on hot ground, and a jolt at the shore.
	_add("frost", 1300.0, func() -> void:
		_ctx().suspend_spawns(true)
		_give({"coolant": 3})
		_across_lake(16.0),
		func(f: int) -> Array: return [KEY_W, KEY_A] if f % 30 < 15 else [KEY_W, KEY_D],
		[30, 50, 70, 90, 120, 200], func(f: int) -> void: _tell_smokes("frost", f))
	_add("steam", 1300.0, func() -> void:
		_ctx().suspend_spawns(true)
		_give({"coolant": 3, "oil": 5})
		_put(_find(_at, 0.36, 0.5), 0.5, 20.0),
		func(f: int) -> Array: return [KEY_W, KEY_A, KEY_SPACE] if f % 40 < 12 else [KEY_W, KEY_A],
		[60, 90, 120, 150, 180, 240], func(f: int) -> void: _tell_smokes("steam", f))
	_add("ember", 1300.0, func() -> void:
		_ctx().suspend_spawns(true)
		_give({"ember": 3})
		_put(_find(_at, 0.36, 0.5), 0.5, 20.0),
		func(f: int) -> Array: return [KEY_W, KEY_A, KEY_SPACE] if f % 40 < 12 else [KEY_W, KEY_A],
		[60, 90, 120], func(f: int) -> void: _tell_smokes("ember", f))
	_add("arc", 1300.0, func() -> void:
		_ctx().suspend_spawns(true)
		_give({"static": 3})
		_across_lake(0.0)
		_pin = 400
		var car: CarBody = _main._car
		for n in 9:
			var at := Vector2(car.x + sin(car.heading) * (3.0 + float(n) * 2.0) + float(n % 3) * 3.0, car.z + cos(car.heading) * (3.0 + float(n) * 2.0))
			_ctx().spawn(Slaggers.HAULER, at.x, at.y),
		idle, [32, 36, 42, 50], func(f: int) -> void:
			if f % 10 == 0:
				var car: CarBody = _main._car
				_magma().smokes.on_jolt(car.x + sin(car.heading) * 3.0, car.z + cos(car.heading) * 3.0, 30.0, _ctx())
			_tell_smokes("arc", f))
	# A Skimmer beside the car, through a harpoon and a haul.
	_add("skimmer", 1400.0, func() -> void:
		_ctx().suspend_spawns(true)
		var lake := _find(_at, -9.0, -0.5)
		var shore := Lava.nearest_dry(lake.x, lake.y, 90.0, 0.4)
		_put(shore, atan2(shore.x - lake.x, shore.y - lake.y))
		_pin = 400
		_subject = _ctx().spawn(Skimmer.ID, lake.x, lake.y),
		func(f: int) -> Array: return [KEY_W] if f > 400 else [],
		[60, 130, 170, 190, 230, 300, 350, 420],
		func(f: int) -> void:
			_ctx().car_mods.block_smoke()
			if _subject != null and f % 10 == 0:
				print("  skimmer f%d: state %d, away %.0f, depth under it %.2f, hooks %d, harpoons %d, hits %d" % [
					f, _subject.mon_state, _ctx().distance_to_car(_subject.x, _subject.z), Lava.depth(_subject.x, _subject.z),
					_magma().skimmer.hooks, _magma().skimmer.harpoons, _magma().skimmer.hits]))
	# Motherlode: its arrival, a turn of its tide, and a lunge at a car that
	# stays on the road.
	_add("mother", 1796.0, func() -> void:
		var shore := _shore(_at)
		_pin = 3000
		_put(shore, 0.0),
		func(_f: int) -> Array: return [],
		[420, 640, 760, 1050, 1080, 1130, 1500, 2210, 2300, 2380, 2450, 2520, 2590, 2680, 2760], func(f: int) -> void: _tell_mother(f))
	_add("lunge", 1796.0, func() -> void:
		_pin = 3000
		_stand(_at, 0.0),
		func(_f: int) -> Array: return [], [1400, 1450, 1500, 1540, 1600, 1680], func(f: int) -> void: _tell_mother(f))
	# The car driven off the road into whatever lies to the south.
	_add("shore", 1300.0, func() -> void:
		_stand(_at, 18.0)
		_main._car.heading += 0.7,
		func(f: int) -> Array:
			return [KEY_W] if f < 150 else ([KEY_W, KEY_A, KEY_SPACE] if f % 50 < 34 else [KEY_W, KEY_A]),
		[90, 130, 170, 210, 260, 320, 380],
		func(f: int) -> void:
			if f % 10 == 0:
				var car: CarBody = _main._car
				var tide := _magma().tide
				print("  shore f%d: depth %.2f, band %d, g %.2f, heat %.2f, cooked %.2f, tyres %d, in lava %.1f s, speed %.0f, hp lost %.0f" % [
					f, Lava.depth(car.x, car.z), Lava.band(car.x, car.z), tide.ground_heat, car.rear_tyre_heat, tide.cooked, tide.tyre_state,
					tide.seconds_in_lava, car.speed, RoundHarness.SAFE_HP - float(_main._hp)]))


# The nearest spot to a place on the path whose depth is between two bounds.
func _find(along: float, least: float, most: float) -> Vector2:
	var on := Route.path_at(Route.biome_along(_magma().index()) + along)
	for ring in range(3, 60):
		for n in 24:
			var a := TAU * float(n) / 24.0
			var x := on.x + sin(a) * float(ring) * 4.0
			var z := on.y + cos(a) * float(ring) * 4.0
			var d := Lava.depth(x, z)
			if d >= least and d <= most and Lava.heat(x, z) > 0.5 and Route.path_distance(x, z) > 16.0 and not Route.blocked_at(x, z):
				return Vector2(x, z)
	return on_path(on)


# Hot ground beside a lake, off the road.
func _shore(along: float) -> Vector2:
	var lake := _find(along, -9.0, -0.6)
	return Lava.nearest_dry(lake.x, lake.y, 90.0, 0.4)


func _tell_mother(f: int) -> void:
	if f % 60 != 0:
		return
	var mother := _magma().motherlode
	if mother._minds.is_empty():
		return
	var m := mother._minds[0]
	print("  mother f%d: turn %.1f, arriving %.1f, phase %d, up %.1f, away %.0f, depth %.2f, level %.2f, hp %.0f, shield %s, lunge %.1f stun %.1f, swells %d, by tag %s" % [
		f, mother._turn, mother._arriving, m.phase, m.up, _ctx().distance_to_car(m.x, m.z), Lava.depth(m.x, m.z), Lava.level, m.e.hp, m.e.shield, m.lunge, m.stun,
		mother._swells.size(), _main._biomes.damage_by_tag])


static func on_path(on: Vector3) -> Vector2:
	return Vector2(on.x, on.y)


func _put(at: Vector2, heading: float, speed: float = 0.0) -> void:
	var car: CarBody = _main._car
	car.x = at.x
	car.z = at.y
	car.heading = heading
	car.vx = sin(heading) * speed
	car.vz = cos(heading) * speed


func _give(levels: Dictionary) -> void:
	for id: String in levels:
		for upgrade in Upgrades.all_upgrades():
			if upgrade.id == id:
				_main._apply_debug_upgrade(upgrade, levels[id])


func _by_depot(junction: bool) -> void:
	for depot in Route.depot_sites():
		if depot.x > Lava.west_x and depot.x < Lava.east_x and (depot.z > 0.5) == junction:
			_put(Vector2(depot.x, depot.y - 6.0), PI * 0.5)
			return


# On a shore, facing out over the widest water from it.
func _across_lake(speed: float) -> void:
	var lake := _find(_at, -9.0, -0.8)
	var shore := Lava.nearest_dry(lake.x, lake.y, 90.0, 0.4)
	_put(shore, atan2(lake.x - shore.x, lake.y - shore.y), speed)


func _tell_smokes(label: String, f: int) -> void:
	if f % 15 != 0:
		return
	var car: CarBody = _main._car
	var smokes := _magma().smokes
	print("  %s f%d: depth %.2f, on frost %s, crusts %d, flashes %d, arcs %d, in lava %.2f s, speed %.0f, slide %.2f, by tag %s" % [
		label, f, Lava.depth(car.x, car.z), Lava.frost_at(car.x, car.z) != null, smokes.crusts, smokes.flashes, smokes.arcs,
		_magma().tide.seconds_in_lava, car.speed, car.slide_intensity(), _main._biomes.damage_by_tag])


func _tell(label: String, f: int) -> void:
	if f % 15 != 0:
		return
	var car: CarBody = _main._car
	var tide := _magma().tide
	var hurt: float = _main._biomes.damage_by_tag.get("lava", 0.0)
	print("  %s f%d: depth %.2f, g %.2f, heat %.2f, cooked %.2f, tyres %d, in lava %.2f s, lava damage %.1f, blowouts %d, lava kills %d, speed %.0f" % [
		label, f, Lava.depth(car.x, car.z), tide.ground_heat, car.rear_tyre_heat, tide.cooked, tide.tyre_state,
		tide.seconds_in_lava, hurt, tide.blowouts, tide.lava_kills, car.speed])


# Every kind there is, parked in rows round the car on the road.
func _parade() -> void:
	_stand(700.0, 0.0)
	_pin = 1000
	_ctx().suspend_spawns(true)
	var car: CarBody = _main._car
	var kinds: Array[String] = [
		Slaggers.CINDER_BIKE, Slaggers.CLINKER, Slaggers.HAULER, Slaggers.RUNNER, Slaggers.SLINGER, Slaggers.KILN,
		Slaggers.INGOT, Slaggers.BELLOWS, Slaggers.CARRIER, Slaggers.CRUCIBLE, Slaggers.CINDERBACK, Slaggers.FOUNDRY, Skimmer.ID, Slaggers.SKITTER,
	]
	for n in kinds.size():
		var e := _ctx().spawn(kinds[n], car.x - 24.0 + 8.0 * float(n % 7), car.z + (11.0 if n < 7 else -11.0), PI * 0.8)
		if e != null:
			e.net_timer = 100.0


func _add(scene_name: String, time: float, setup: Callable, keys: Callable, shots: Array, each: Callable = Callable()) -> void:
	if _only.is_empty() or _only.has(scene_name) or (scene_name.begins_with("clock") and _only.has("clock")):
		_scenes.append({"name": scene_name, "time": time, "setup": setup, "keys": keys, "shots": shots, "each": each})


func _hold_key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


# The game's own idea of the ground round the car, as dots.
func _show_dots() -> void:
	if _dot_node == null:
		var box := BoxMesh.new()
		box.size = Vector3(0.45, 0.1, 0.45)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.no_depth_test = true
		box.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = box
		mm.instance_count = 8000
		_dot_node = MultiMeshInstance3D.new()
		_dot_node.multimesh = mm
		_main.add_child(_dot_node)
	var car: CarBody = _main._car
	var mm := _dot_node.multimesh
	var n := 0
	var cx := roundf(car.x / 2.0) * 2.0
	var cz := roundf(car.z / 2.0) * 2.0
	for ix in range(-44, 45):
		for iz in range(-30, 46):
			var x := cx + float(ix) * 2.0 + 1.0
			var z := cz + float(iz) * 2.0 + 1.0
			var d := Lava.depth(x, z)
			if d >= Lava.SKIN_DEPTH or n >= 8000:
				continue
			mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, Vector3(x, DesertTerrain.ground_height(x, z) + 0.3, -z)))
			mm.set_instance_color(n, Color(0.0, 0.9, 1.0) if d < 0.0 else Color(0.2, 0.2, 1.0))
			n += 1
	mm.visible_instance_count = n


func _process(_delta: float) -> bool:
	if _scene < 0 or _frame - SETUP_FRAME > int((_scenes[_scene]["shots"] as Array).back()):
		_scene += 1
		if _scene >= _scenes.size():
			return true
		_frame = 0
		_subject = null
		_pin = 0
		RoundHarness.start_round(_main, "magma", 1234)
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
	if _frame - SETUP_FRAME < _pin and _frame > SETUP_FRAME:
		_main._car.vx = 0.0
		_main._car.vz = 0.0
	if _dots:
		_show_dots()
	if (scene["shots"] as Array).has(_frame - SETUP_FRAME):
		var path := "%s/%s_%04d.png" % [_out_dir, scene["name"], _frame - SETUP_FRAME]
		root.get_texture().get_image().save_png(path)
		var car: CarBody = _main._car
		print("saved %s  (clock %.0f, level %.2f here %.2f, depth under car %.2f)" % [path, _main._time, Lava.level, Lava.level_at(car.x), Lava.depth(car.x, car.z)])
	return false
