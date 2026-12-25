extends SceneTree

# Screenshots of Hell, each staged from a fresh round: the road at each stage
# of the clock, the places, and what lives there.
#
#   godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/hell_shots.gd -- <out_dir> [only=<scene>,...] [at=METRES] [across=METRES] [size=1792x828]
#
#   only        scene names; "clock" is every clock scene, "place" every place
#   at, across  where the clock scenes stand: metres along the path into Hell,
#               and metres to the right of it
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
var _across := 10.0
var _pin := 0 # frames of the scene the car is held still for
var _spot := Vector3.ZERO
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
		else:
			_out_dir = arg
	if _out_dir.is_empty():
		print("usage: -s res://tools/hell_shots.gd -- <out_dir> [only=<scene>,...] [at=METRES] [across=METRES]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_size(size)
	Input.emulate_touch_from_mouse = false
	RunState.save_path = "user://hell_shots_save.cfg"
	Profile.save_path = "user://hell_shots_profile.cfg"
	PlayerStats.save_path = "user://hell_shots_stats.cfg"
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_build_scenes()


func _ctx() -> BiomeContext:
	return _main._biomes.ctx


func _hell() -> BiomeHell:
	return Biomes.named("hell") as BiomeHell


func _put(at: Vector2, heading: float, speed: float = 0.0) -> void:
	var car: CarBody = _main._car
	car.x = at.x
	car.z = at.y
	car.heading = heading
	car.vx = sin(heading) * speed
	car.vz = cos(heading) * speed
	car.yaw_rate = 0.0
	_spot = Vector3(at.x, at.y, heading)


# Puts the car on a spot: metres along the path into Hell and metres to the
# right of it, facing along the path.
func _stand(along: float, across: float, speed: float = 0.0) -> void:
	var on := Route.path_at(Route.biome_along(_hell().index()) + along)
	_put(Vector2(on.x + cos(on.z) * across, on.y - sin(on.z) * across), on.z, speed)


func _give(levels: Dictionary) -> void:
	for id: String in levels:
		for upgrade in Upgrades.all_upgrades():
			if upgrade.id == id:
				_main._apply_debug_upgrade(upgrade, levels[id])


func _build_scenes() -> void:
	var idle := func(_f: int) -> Array: return []
	for minute: int in [0, 9, 12, 14, 17, 27, 30]:
		_add("clock_%02d" % minute, float(minute) * 60.0 + 10.0, func() -> void: _hold_at(_at, _across), idle, [110])
	_add("place_shelf", 60.0, func() -> void: _hold_at(1200.0, 0.0), idle, [110])
	_add("place_ribs", 60.0, func() -> void: _hold_at(3900.0, 4.0), idle, [110])
	_add("place_walls", 60.0, func() -> void: _hold_at(11500.0, 0.0), idle, [110])
	_add("place_throat", 60.0, func() -> void: _hold_at(19500.0, 0.0), idle, [110])
	_add("place_gate", 60.0, func() -> void:
		var pit := HellTerminus.centre()
		_put(pit + Vector2(-112.0, 0.0), PI * 0.5)
		_pin = 5000, idle, [110])
	_add("place_pit", 60.0, func() -> void:
		_put(HellTerminus.centre() + Vector2(-66.0, 30.0), PI * 0.5)
		_pin = 5000, idle, [110])
	_add("place_stall", 60.0, func() -> void:
		_put(HellTerminus.centre() + Vector2(-20.0, 62.0), PI * 0.5)
		_hell().terminus.open_stall(23, 60.0)
		_pin = 5000, idle, [110])
	_raider_scenes(idle)
	_ghost_scenes(idle)
	_boss_scenes(idle)
	_echo_scenes(idle)
	_add("place_sump", 60.0, func() -> void:
		var on := Route.path_at(Route.biome_along(_hell().index()) + 5200.0)
		var lake := Lava.nearest_lava(on.x, on.y, 400.0)
		var shore := Lava.nearest_dry(lake.x, lake.y, 60.0) if lake.is_finite() else Vector2(on.x, on.y)
		_put(shore, 0.0)
		_pin = 5000, idle, [110])
	_add("place_rail", 60.0, func() -> void: _by_rail(Route.rail_length() - 12000.0), idle, [110])
	_add("place_sidings", 60.0, func() -> void: _by_rail(Route.rail_length() - 500.0), idle, [110])
	_add("place_portal", 60.0, func() -> void: _by_rail(Route.rail_length() - 14.0), idle, [110])
	_add("place_depot", 60.0, func() -> void:
		for depot in Route.depot_sites():
			if SlagRoad.east_of(depot.x) > 0.0 and depot.z < 0.5:
				_put(Vector2(depot.x, depot.y - 6.0), PI * 0.5)
				_pin = 5000
				return, idle, [110])


# The clinkers, the Stoker and its Pall, and the Flues.
func _raider_scenes(idle: Callable) -> void:
	_add("raiders_field", 700.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_line_up([Clinkers.CINDER_BIKE, Clinkers.TORCH, Clinkers.SLAG_BUGGY, Clinkers.FURNACE, Clinkers.BACKFIRE, Clinkers.BOMBER, Stoker.ID]), idle, [60], _stand_still)
	_add("raiders_big", 700.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_line_up([Clinkers.DRUMMER, Clinkers.CARRIER, Clinkers.CAMEL, Clinkers.RIG, Clinkers.MOULD, Clinkers.ASH_BIKE, Clinkers.ASH_BUGGY, Clinkers.BEETLE]), idle, [60], _stand_still)
	_add("raiders_dark", 1830.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_line_up([Clinkers.CINDER_BIKE, Clinkers.TORCH, Clinkers.SLAG_BUGGY, Clinkers.FURNACE, Clinkers.BACKFIRE, Clinkers.BOMBER, Stoker.ID]), idle, [60], _stand_still)
	_add("nitro", 700.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_subject = _bring(Clinkers.BACKFIRE, 0.0, 42.0)
		_subject.data = null, idle, [120, 150, 175], func(f: int) -> void:
			if f == 60:
				(_subject.data as Clinkers.Burn).reload = 0.0
			elif f < 60:
				_freeze(_subject, 0.0, 42.0))
	_add("stoker_ring", 700.0, func() -> void:
		_hold_at(2600.0, 0.0)
		for n in 3:
			_bring(Stoker.RING_ID, TAU * float(n) / 3.0, 40.0), idle, [150, 240, 420])
	_add("pall_drift", 1500.0, func() -> void:
		_stand(2600.0, 0.0, 20.0)
		for n in 2:
			_bring(Stoker.ID, PI * float(n), 26.0), func(f: int) -> Array: return [KEY_W, KEY_D] + ([KEY_SPACE] if f % 90 < 22 else []), [200, 300, 420])
	_add("pall_burn", 700.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_lay_ring(20.0), idle, [58, 66, 74], func(f: int) -> void:
			if f == 50:
				_hell().fires.add(_spot.x, _spot.y + 20.0, 2.0, 1.0, 0.0))
	_add("rekindle", 700.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_lay_ring(14.0), idle, [100, 165, 200], func(f: int) -> void:
			if f == 45:
				var e := _bring(Clinkers.SLAG_BUGGY, 0.5, 14.0)
				_hell().pall.take_wreck(e)
				_ctx().dismiss(e))
	for dark: bool in [false, true]:
		_add("flue_row_dark" if dark else "flue_row", 1830.0 if dark else 420.0, func() -> void: _by_row(0), idle, [30, 230, 250, 290, 340, 380, 420], func(f: int) -> void:
			if f == 1:
				_hell().beat.count = 2
				_hell().beat.left = 1.0)


# The dead of the other biomes, and the Hearse Train.
func _echo_scenes(idle: Callable) -> void:
	for dark: bool in [false, true]:
		var tail := "_dark" if dark else ""
		var when := 1830.0 if dark else 700.0
		_add("echo_herd" + tail, when, func() -> void:
			_hold_at(2600.0, 0.0)
			_hell().echoes.send_herd(_ctx()), idle, [290, 320, 350, 380])
		_add("echo_thorns" + tail, when, func() -> void:
			_hold_at(2600.0, 0.0)
			for n in 3:
				_hell().echoes._trees.append(_bring(HellEchoes.THORN, 1.2 + 1.7 * float(n), 24.0))
			_hell().echoes._tree_time = _ctx().time, idle, [60, 200, 330])
		_add("echo_rock" + tail, when, func() -> void: _hold_at(2600.0, 0.0), idle, [90, 130, 160, 190], func(f: int) -> void:
			if f == 60:
				_hell().echoes.roof_falls(_ctx()))
		_add("hearse" + tail, when, func() -> void:
			_by_rail(Route.rail_length() - 12000.0)
			_spot.y -= 16.0
			_main._train.send_now(), idle, [420, 480, 540, 600, 620, 660], func(f: int) -> void:
				if f == 590:
					for t in _main._train.trains:
						_main._train._destroy_car(t, t.cars[3]))


# A Forerunner, by day (for its looks) and in the dark it comes in.
func _ghost_scenes(idle: Callable) -> void:
	for dark: bool in [false, true]:
		_add("ghost_orbit_dark" if dark else "ghost_orbit", 1830.0 if dark else 700.0, func() -> void:
			_hold_at(2600.0, 0.0)
			_ghost(1, 1.2, 20.0), idle, [60, 130, 220, 330], func(f: int) -> void:
				if f < 40:
					_ghost_state(Forerunner.ORBIT, 9.0)
				if f == 90:
					(_subject.data as Forerunner.Ghost).gun = 0.0)
	_add("ghost_pass", 1830.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_ghost(1, 1.0, 38.0), idle, [35, 65, 100, 115], func(f: int) -> void:
			if f == 2:
				_ghost_state(Forerunner.AIM, 1.2))
	_add("ghost_bleached", 1830.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_ghost(1, 1.0, 14.0), idle, [30, 90], func(f: int) -> void:
			if f == 2:
				_ghost_state(Forerunner.BLEACHED, 5.0))
	_add("ghost_arms", 1830.0, func() -> void:
		_hold_at(2600.0, 0.0)
		_ghost(4, 1.0, 20.0)
		_ghost(3, 4.0, 20.0), idle, [90, 200, 300], func(f: int) -> void:
			for e in _hell().forerunner.living():
				var g: Forerunner.Ghost = e.data
				if f == 3:
					g.mines = 0.0
					g.gun = 0.0
					g.net = 1.0
				if f == 190:
					g.state = Forerunner.BREAK
					g.timer = 4.0
					g.pod = 0.0
					g.beeps = 0)


func _ghost(tier: int, bearing: float, out: float) -> void:
	_subject = _ctx().spawn(Forerunner.ID, _spot.x, _spot.y, NAN, {"always": true, "hp_scale": 1.0})
	_main._biomes._mark_boss(_subject, tier, "hell", false)
	_freeze(_subject, bearing, out)


func _ghost_state(state: int, timer: float) -> void:
	var g: Forerunner.Ghost = _subject.data
	g.state = state
	g.timer = timer


# The Prime Mover. The car is held at a bearing and distance from the middle.
func _boss_scenes(idle: Callable) -> void:
	for side: Array in [["north", 0.0], ["east", PI * 0.5], ["south", PI], ["west", -PI * 0.5]]:
		_add("boss_p1_%s" % side[0], 1320.0, func() -> void: _by_boss(side[1], 13.0), idle, [70], func(f: int) -> void: _hold_phase(f, 1, 0.9))
	_add("boss_breath", 1320.0, func() -> void: _by_boss(2.0, 30.0), idle, [75, 150, 200], func(f: int) -> void:
		_hold_phase(f, 1, 2.0)
		if f == 40:
			_hell().prime._breath_wait = 0.0)
	_add("boss_choke", 1320.0, func() -> void: _by_boss(2.4, 14.0), idle, [90, 150], func(f: int) -> void:
		_hold_phase(f, 1, 1.2)
		_smoke_bells(3)
		_hell().prime.choke = 330.0)
	_add("boss_stall", 1320.0, func() -> void: _by_boss(1.6, 21.0), idle, [80, 110], func(f: int) -> void:
		_hold_phase(f, 1, 0.8)
		if f == 40:
			_hell().prime.choke = 5000.0)
	_add("boss_stall_dark", 1830.0, func() -> void: _by_boss(1.6, 21.0), idle, [80], func(f: int) -> void:
		_hold_phase(f, 1, 0.8)
		if f == 40:
			_hell().prime.choke = 5000.0)
	_add("boss_p2", 1320.0, func() -> void: _by_boss(2.2, 24.0), idle, [60, 100, 160, 220], func(f: int) -> void:
		_hold_phase(f, 2, 2.2)
		if f == 45:
			_hell().prime._stomp_wait = 0.0)
	_add("boss_vent", 1320.0, func() -> void: _by_boss(2.2, 40.0), idle, [70, 110], func(f: int) -> void:
		if f == 40:
			_hell().prime.mode = PrimeMover.VENTING
			_hell().prime._timer = PrimeMover.VENT_SECONDS)
	_add("boss_p3", 1320.0, func() -> void: _by_boss(2.6, 24.0), idle, [150, 230, 290, 350, 420], func(f: int) -> void: _hold_phase(f, 3, INF))
	_add("boss_p3_dark", 1830.0, func() -> void: _by_boss(2.6, 24.0), idle, [230, 290], func(f: int) -> void: _hold_phase(f, 3, INF))
	_add("boss_flywheel", 1320.0, func() -> void: _by_boss(-1.9, 26.0), idle, [80, 110], func(f: int) -> void:
		_hold_phase(f, 3, PI * 0.5)
		if f == 40:
			for n in 3:
				_hell().prime.bands[n].integrity = 0.0
			_hell().prime.choke = 5000.0)
	_add("boss_die", 1320.0, func() -> void: _by_boss(2.4, 26.0), idle, [50, 90, 150, 220, 300, 460, 560], func(f: int) -> void:
		_hold_phase(f, 3, PI * 0.5)
		if f == 40:
			for n in 3:
				_hell().prime.bands[n].integrity = 0.0
			_hell().prime.choke = 5000.0
		if f == 45:
			_hell().prime._hurt_band(_hell().prime.bands[3], 500.0, _ctx()))
	_add("boss_lift", 1320.0, func() -> void: _by_boss(2.4, 4.0), idle, [120, 240, 330, 420], func(f: int) -> void:
		_hold_phase(f, 3, PI * 0.5)
		if f == 20:
			_hell().prime.mode = PrimeMover.DAYLIGHT
			_hell().prime._timer = 0.0)


func _by_boss(bearing: float, out: float) -> void:
	var pit := HellTerminus.centre()
	_put(pit + Vector2(sin(bearing) * out, cos(bearing) * out), bearing + PI * 0.5)
	_main._snap_camera()
	_pin = 5000


# Has the fight be in a phase, and the block face one way (INF leaves it to it).
func _hold_phase(f: int, phase: int, heading: float) -> void:
	var prime := _hell().prime
	if f == 5 and phase > 1:
		prime.phase = phase - 1
		prime.mode = PrimeMover.VENTING
		prime._timer = 0.0
	if f > 5 and is_finite(heading) and prime.mode <= PrimeMover.STALLED:
		prime.heading = heading
		prime.x = HellTerminus.centre().x
		if phase == 3:
			prime._track_timer = 1.0


func _smoke_bells(count: int) -> void:
	var prime := _hell().prime
	for bell in PrimeMover.BELLS:
		for _n in count:
			var at := prime.at_local(bell.x + signf(bell.x) * randf_range(2.0, 12.0), bell.y + randf_range(-3.0, 3.0))
			_main._smoke.emit(SmokeSystem.PUFF_WHITE, at.x, _ctx().ground(at.x, at.y) + 0.4, at.y, randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0), 0.8, 1.6, 1.4, 0.7, 0.0)


# Holds the car a little short of a row of Flues.
func _by_row(row: int) -> void:
	for flue: Flues.Flue in _hell().flues._flues:
		if flue.row == row and flue.place == flue.size / 2:
			var at := Route.path_locate(flue.x, flue.z)
			_hold_at(at.x - Route.biome_along(_hell().index()) - 9.0, 0.0)
			return


func _lay_ring(out: float) -> void:
	var count := int(TAU * out / Pall.SPACING)
	for n in count:
		var a := TAU * float(n) / float(count)
		_hell().pall.lay(_spot.x + sin(a) * out, _spot.y + cos(a) * out)


# One enemy at a bearing and distance from the car, facing it.
func _bring(kind: String, bearing: float, out: float, options: Dictionary = {}) -> EnemySystem.Enemy:
	options["always"] = true
	options["keep"] = true
	return _ctx().spawn(kind, _spot.x + sin(bearing) * out, _spot.y + cos(bearing) * out, NAN, options)


func _freeze(e: EnemySystem.Enemy, bearing: float, out: float) -> void:
	if e == null:
		return
	e.x = _spot.x + sin(bearing) * out
	e.z = _spot.y + cos(bearing) * out
	e.heading = bearing + PI
	e.vx = 0.0
	e.vz = 0.0


var _cast: Array[EnemySystem.Enemy] = []

# A row of enemies held still north of the car, side on.
func _line_up(kinds: Array) -> void:
	_cast.clear()
	for kind: String in kinds:
		_cast.append(_bring(kind, 0.0, 14.0))
	_stand_still(0)


func _stand_still(_f: int) -> void:
	for n in _cast.size():
		var e := _cast[n]
		if e == null:
			continue
		e.x = _spot.x + (float(n) - float(_cast.size() - 1) * 0.5) * 9.0
		e.z = _spot.y + 13.0
		e.heading = 2.3
		e.vx = 0.0
		e.vz = 0.0


func _hold_at(along: float, across: float) -> void:
	_stand(along, across)
	_pin = 5000


func _by_rail(along: float) -> void:
	var on := Route.rail_at(along)
	for n in range(0, int(on.x) + 1500, 200):
		Rails.ensure_around(float(n), Route.rail_z_at(float(n)))
	_put(Vector2(on.x, on.y - 4.0), on.z)
	_pin = 5000


func _add(scene_name: String, time: float, setup: Callable, keys: Callable, shots: Array, each: Callable = Callable()) -> void:
	var family := scene_name.get_slice("_", 0)
	if _only.is_empty() or _only.has(scene_name) or _only.has(family):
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
	if _main == null:
		return true
	if _scene < 0 or _frame - SETUP_FRAME > int((_scenes[_scene]["shots"] as Array).back()):
		_scene += 1
		if _scene >= _scenes.size():
			return true
		_frame = 0
		_subject = null
		_pin = 0
		RoundHarness.start_round(_main, "hell", 1234)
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
		var f := _frame - SETUP_FRAME
		var held: Array = (scene["keys"] as Callable).call(f)
		for code: Key in [KEY_W, KEY_A, KEY_D, KEY_S, KEY_SPACE, KEY_E]:
			_hold_key(code, held.has(code))
		Input.flush_buffered_events()
		if f < _pin:
			var car: CarBody = _main._car
			car.x = _spot.x
			car.z = _spot.y
			car.heading = _spot.z
			car.vx = 0.0
			car.vz = 0.0
			car.yaw_rate = 0.0
		if (scene["each"] as Callable).is_valid():
			(scene["each"] as Callable).call(f)
		if (scene["shots"] as Array).has(f):
			var many := (scene["shots"] as Array).size() > 1
			var file := "%s/%s%s.png" % [_out_dir, scene["name"], "_%04d" % f if many else ""]
			root.get_texture().get_image().save_png(file)
			print("saved %s" % file)
	return false
