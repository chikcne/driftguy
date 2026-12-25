extends SceneTree

# Drives the path from an outpost to the next one, on autopilot, and reports
# how it went.
#
#   godot --path . --headless --fixed-fps 60 -s res://tools/drive_route.gd -- [from=desert_path] [along=rail] [seed=N] [skip=METRES] [minutes=N] [raiders=on] [clock=SECONDS] [shots=DIR] [every=SECONDS] [draw=on]
#
#   from=ID       the outpost the round starts from (Route.all_outpost_ids()).
#   along=rail    keep beside the track the whole way, instead of turning down
#                 the path at the junction: Hell's railway ends in the
#                 Terminus as its path does.
#   seed=N        the run seed the corridor is laid out from.
#   skip=METRES   start this far along the path instead of at the outpost, to
#                 look at one stretch without driving to it.
#   minutes=N     give up after this much game time (default 30).
#   raiders=on    leave the spawner and the War Train running. They are off
#                 by default, so the time is the empty-road time.
#   clock=SECONDS start with the round clock already at this time, to look at
#                 a biome's dusk or midnight (as the census's start_seconds).
#   shots=DIR     windowed runs only: save a screenshot into DIR every
#   every=SECONDS `every` seconds of game time (default 20), named by the
#                 time, the metres left and the biome.
#   draw=on       run the drawing code in a headless run too. It is skipped
#                 there by default, which changes nothing the run reports.
#
# The car cannot die and takes no upgrades. It follows the path at full
# throttle without nitro, steers round whatever stands in its way, and parks
# in the next open path outpost; in the last biome, which has none, it ends
# TERMINUS_REACHED metres from the middle of the Terminus. From a railway outpost it follows the track
# to the junction first. One line is printed per minute of game time:
#
#   min    the minute just ended
#   driven kilometres on the odometer
#   left   kilometres of path still to drive (Route.distance_to_outpost)
#   biome  the biome the car is in
#   m/s    average speed over the minute
#   hits   times the car struck something solid in the minute
#
# then what the biome's own hazards did to the car, by name, and the time it took. The run fails (exit code 1) if the car makes no
# headway for STUCK_SECONDS or the time runs out.
#
# A windowed run needs `--display-driver x11 --disable-vsync` on a machine
# whose desktop session is locked, and takes keyboard focus unless a
# temporary override.cfg sets `[display] window/size/no_focus=true`.

const RoundHarness := preload("res://tools/round_harness.gd")

const CAR_RADIUS := 1.45
const LOOK_AHEAD_SECONDS := 0.9
const LOOK_AHEAD_MIN := 14.0
const LOOK_AHEAD_MAX := 42.0
const DODGE_MARGIN := 1.1 # room left beside an obstacle, on top of both radii
const DODGE_ANGLES: Array[float] = [0.0, 0.1, -0.1, 0.2, -0.2, 0.32, -0.32, 0.46, -0.46, 0.64, -0.64, 0.9, -0.9, 1.25, -1.25]
const STEER_GAIN := 2.4
const YAW_DAMPING := 0.22
const RAIL_FOLLOW_OFF_PATH := 60.0 # further than this from the path, follow the track instead
const PARK_RANGE := 110.0 # metres of path left at which the car heads for the yard
const PARK_SPEED_PER_METRE := 0.3
const TERMINUS_REACHED := 75.0 # inside its gate
const TRACK_SIDE := 9.0 # metres north of the rails the car keeps
const STUCK_SECONDS := 25.0
# Standing still this long, it backs out with the back dash, as a player must:
# the car has no reverse gear.
const NOSED_IN_SECONDS := 1.5
const STUCK_HEADWAY := 15.0

var _main: Node
var _from := "desert_path"
var _along_rail := false
var _seed := Route.DEFAULT_SEED
var _skip := 0.0
var _minutes := 30.0
var _raiders := false
var _clock := 0.0
var _draw := false
var _shot_dir := ""
var _shot_every := 20.0
var _next_shot := 0.5 # the first frames of a run are not drawn yet
var _started := false
var _done := false # failed: quit(1) has been asked for
var _start_time := 0.0
var _driven := 0.0
var _last_at := Vector2.ZERO
var _minute := 0
var _minute_driven := 0.0
var _minute_hits := 0
var _hits := 0
var _was_hit := false
var _dodge_side := 0.0
var _nosed_in := 0.0
var _nose_at := Vector2.INF
var _dashes := 0
var _deaths := 0
var _stuck_clock := 0.0
var _trail: Array[Vector2] = [] # the last STUCK_SECONDS, a point a second
var _stuck_left := INF
var _junction_x := INF # past it, a car off the path makes for the path
var _contact := World.Contact.new()


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"from":
				_from = value
			"along":
				_along_rail = value == "rail"
			"seed":
				_seed = int(value)
			"skip":
				_skip = float(value)
			"minutes":
				_minutes = float(value)
			"raiders":
				_raiders = value == "on"
			"clock":
				_clock = float(value)
			"draw":
				_draw = value == "on"
			"shots":
				_shot_dir = value
			"every":
				_shot_every = float(value)
			_:
				push_error("drive_route: unknown argument '%s'" % arg)
	if not Route.all_outpost_ids().has(_from):
		push_error("drive_route: no outpost '%s'. Outposts: %s" % [_from, ", ".join(Route.all_outpost_ids())])
		quit(1)
		return
	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _setup_run() -> void:
	seed(_seed)
	# A test drive from the chosen outpost: never saved, worth nothing.
	var run := RunState.begin(_from)
	run.run_seed = _seed
	run.transient = true
	_main._run = run
	_main._start_run()
	RoundHarness.draw_only_if_seen(_main, _draw)
	var at := Vector2.ZERO
	if _skip > 0.0:
		var skipped := Route.path_at(Route.path_along_at_x(0.0) + _skip)
		at = Vector2(skipped.x, skipped.y)
	var car: CarBody = _main._car
	car.reset()
	car.x = at.x
	car.z = at.y
	car.heading = Route.travel_heading_at(at.x, at.y) if _skip > 0.0 else Route.START_HEADING
	_main._world.reset_world()
	_main._world.update_around(car.x, car.z)
	_main._rails.reset()
	_main._rails.update_around(car.x, car.z)
	_main._snap_camera()
	if not _raiders:
		DevTuning.train_spawn_rate = 0.0
	if _clock > 0.0:
		_main._advance_debug_time(_clock)
	_main.autopilot = Callable(self, "_pilot")
	_start_time = _main._time
	_last_at = at
	_stuck_left = _left(car)
	if _shot_dir != "":
		DirAccess.make_dir_recursive_absolute(_shot_dir)
	print("drive_route: from %s, seed %d, %.1f km of path to %s" % [_from, _seed, _stuck_left / 1000.0, _goal_name(car)])
	var start_length := Route.path_along_at_x(car.x)
	for site in Route.depot_sites():
		var down_path := Route.path_along_at_x(site.x) - start_length
		if site.z > 0.5 and down_path > 0.0 and down_path < _stuck_left:
			_junction_x = minf(_junction_x, site.x + 40.0)
			print("drive_route: junction depot %.1f km down the path" % (down_path / 1000.0))
	print("%4s %8s %8s  %-13s %6s %5s" % ["min", "driven", "left", "biome", "m/s", "hits"])


func _goal_name(car: CarBody) -> String:
	var id := Route.next_outpost_id(car.x, car.z)
	return id if id != "" else "the end of the path"


# Steer, throttle and brake for this step.
func _pilot(_dt: float) -> Vector3:
	var car: CarBody = _main._car
	var look := clampf(car.speed * LOOK_AHEAD_SECONDS, LOOK_AHEAD_MIN, LOOK_AHEAD_MAX)
	var target := Route.path_point_ahead(car.x, car.z, look)
	var want_speed := INF
	var on_path := Route.nearest_path_point(car.x, car.z)
	var pit := Route.terminus()
	if _last_leg(car) and Vector2(pit.x - car.x, pit.y - car.z).length() < pit.z + 60.0:
		target = Vector2(pit.x, pit.y)
	elif _along_rail and _last_leg(car):
		target = _beside_track(car, look)
	elif car.x < _junction_x and on_path.distance_to(Vector2(car.x, car.z)) > RAIL_FOLLOW_OFF_PATH:
		# Off the path (a round begun at a railway outpost): the track leads to
		# the junction, where the path comes alongside.
		var ahead_x := minf(car.x + look, Route.rail_x_max())
		if ahead_x > Route.rail_x_min():
			target = Vector2(ahead_x, Route.rail_z_at(ahead_x) + TRACK_SIDE)
	var goal := Route.outpost_named(Route.next_outpost_id(car.x, car.z))
	if not goal.is_empty() and Route.distance_to_outpost(car.x, car.z) < PARK_RANGE:
		var yard := Route.outpost_centre(goal)
		var gate := Vector2(yard.x - Route.OUTPOST_HALF_LENGTH - 6.0, yard.y)
		# Line up on the gate, then roll in.
		target = gate if car.x < gate.x - 4.0 else yard
		want_speed = maxf(4.0, Vector2(car.x, car.z).distance_to(yard) * PARK_SPEED_PER_METRE)

	var way := Biomes.at(car.x, car.z).way_round(Vector2(car.x, car.z), target)
	var desired := atan2(way.x - car.x, way.y - car.z)
	# A gate is tighter than _dodge() likes: once lined up on one, go for it.
	var through := way != target and way.distance_to(Vector2(car.x, car.z)) < 30.0
	var heading := desired if through else _dodge(car, desired, look)
	var steer := clampf(SimMath.wrap_angle(heading - car.heading) * STEER_GAIN - car.yaw_rate * YAW_DAMPING, -1.0, 1.0)
	if car.speed > want_speed + 1.5:
		return Vector3(steer, 0.0, 1.0)
	return Vector3(steer, 1.0 if car.speed < want_speed else 0.0, 0.0)


# True on the way to the Terminus, past the last outpost.
func _last_leg(car: CarBody) -> bool:
	return Route.terminus().z > 0.0 and Route.next_outpost_id(car.x, car.z) == ""


# Metres still to drive. Beside the track the path is no measure of it.
func _left(car: CarBody) -> float:
	if _along_rail and _last_leg(car):
		return maxf(0.0, Route.rail_x_max() - car.x) + absf(Route.rail_z_at(minf(car.x, Route.rail_x_max())) - car.z)
	return Route.distance_to_outpost(car.x, car.z)


# A point `look` metres on, beside the track.
func _beside_track(car: CarBody, look: float) -> Vector2:
	var x := minf(car.x + look, Route.rail_x_max())
	return Vector2(x, Route.rail_z_at(x) + TRACK_SIDE)


# The heading nearest `desired` with nothing standing in it for `look` metres.
func _dodge(car: CarBody, desired: float, look: float) -> float:
	var obstacles: PackedVector3Array = _main._world.obstacles_near(car.x, car.z, look + 8.0)
	if obstacles.is_empty():
		_dodge_side = 0.0
		return desired
	var best := desired
	var best_score := -INF
	for offset in DODGE_ANGLES:
		var candidate := desired + offset
		var ux := sin(candidate)
		var uz := cos(candidate)
		var free := look
		for obstacle in obstacles:
			var rx := obstacle.x - car.x
			var rz := obstacle.y - car.z
			var reach := obstacle.z + CAR_RADIUS + DODGE_MARGIN
			var along := rx * ux + rz * uz
			if along <= 0.0 or along - reach >= free:
				continue
			var across_sq := rx * rx + rz * rz - along * along
			if across_sq < reach * reach:
				free = minf(free, maxf(0.0, along - sqrt(reach * reach - across_sq)))
		var score := free / look * 4.0 - absf(offset)
		if offset * _dodge_side > 0.0:
			score += 0.08
		if score > best_score:
			best_score = score
			best = candidate
			if free >= look and offset == 0.0:
				break
	var turned := SimMath.wrap_angle(best - desired)
	_dodge_side = signf(turned) if absf(turned) > 0.01 else 0.0
	return best


func _process(_delta: float) -> bool:
	if _main == null or _done:
		return _main == null
	if not _started:
		_setup_run()
		_started = true
	var car: CarBody = _main._car
	_main._hp = _main._stats.max_hp
	_main._scrap = 0.0
	if _main._phase != GamePhase.PLAYING:
		if _main._phase == GamePhase.DYING:
			# Killed by one hit: it drives on, and dying had hidden the car.
			_deaths += 1
			_main._car_model.visible = true
		_main._set_phase(GamePhase.PLAYING)
	if not _raiders:
		_main._spawner.reset()

	var at := Vector2(car.x, car.z)
	_driven += at.distance_to(_last_at)
	_minute_driven += at.distance_to(_last_at)
	_last_at = at
	var hit: bool = _main._world.resolve(car, CAR_RADIUS + 0.05, _contact).hit
	if hit and not _was_hit:
		_hits += 1
		_minute_hits += 1
	_was_hit = hit

	var elapsed: float = _main._time - _start_time
	if int(elapsed) != int(elapsed - _delta):
		_trail.append(at.round())
		if _trail.size() > int(STUCK_SECONDS):
			_trail.pop_front()
	var left := _left(car)
	if _shot_dir != "" and elapsed >= _next_shot and DisplayServer.get_name() != "headless":
		_next_shot = maxf(_next_shot, 0.0) + _shot_every if _next_shot > 0.5 else _shot_every
		var path := "%s/t%04d_left%05d_%s.png" % [_shot_dir, int(elapsed), int(left), Route.biome_id_at(car.x, car.z)]
		root.get_texture().get_image().save_png(path)

	if int(elapsed / 60.0) > _minute:
		_minute += 1
		print("%4d %7.2fk %7.2fk  %-13s %6.1f %5d" % [_minute, _driven / 1000.0, left / 1000.0, Route.biome_id_at(car.x, car.z), _minute_driven / 60.0, _minute_hits])
		_minute_driven = 0.0
		_minute_hits = 0

	# Grinding on the spot between two wrecks counts as standing still.
	if at.distance_to(_nose_at) > 2.5 or elapsed <= 3.0 or left <= 100.0:
		_nose_at = at
		_nosed_in = 0.0
	else:
		_nosed_in += _delta
	var dash := InputEventKey.new()
	dash.keycode = KEY_X
	dash.pressed = _nosed_in > NOSED_IN_SECONDS
	if dash.pressed != Input.is_key_pressed(KEY_X):
		Input.parse_input_event(dash)
		_dashes += int(dash.pressed)

	var parked := Route.outpost_parked_in(car.x, car.z, car.speed)
	if parked != "":
		_report("reached %s" % parked, elapsed)
		return true
	var pit := Route.terminus()
	if _last_leg(car):
		if at.distance_to(Vector2(pit.x, pit.y)) < TERMINUS_REACHED:
			_report("reached the Terminus", elapsed)
			return true
	elif left <= 1.0:
		_report("reached the end of the path", elapsed)
		return true

	if left < _stuck_left - STUCK_HEADWAY:
		_stuck_left = left
		_stuck_clock = elapsed
	elif elapsed - _stuck_clock > STUCK_SECONDS:
		_report("STUCK at (%.0f, %.0f) in %s with %.2f km left" % [car.x, car.z, Route.biome_id_at(car.x, car.z), left / 1000.0], elapsed)
		_what_is_there(car)
		_done = true
		quit(1)
		return false
	if elapsed > _minutes * 60.0:
		_report("OUT OF TIME with %.2f km left" % (left / 1000.0), elapsed)
		_done = true
		quit(1)
		return false
	return false


# What stands round a car that has got stuck, east and north of it.
func _what_is_there(car: CarBody) -> void:
	print("  where it has been, a second apart: %s" % [_trail])
	var way := Biomes.at(car.x, car.z).way_round(Vector2(car.x, car.z), Route.path_point_ahead(car.x, car.z, LOOK_AHEAD_MIN))
	print("  heading %.0f at %.1f m/s, making for (%.1f, %.1f)" % [rad_to_deg(car.heading), car.speed, way.x - car.x, way.y - car.z])
	for o in (_main._world as World).obstacles_near(car.x, car.z, 9.0):
		print("  scenery (%.1f, %.1f) r %.1f" % [o.x - car.x, o.y - car.z, o.z])
	for e: EnemySystem.Enemy in _main._enemies.active:
		if Vector2(e.x - car.x, e.z - car.z).length() < 12.0:
			print("  %s (%.1f, %.1f)" % [e.spec.id, e.x - car.x, e.z - car.z])


func _report(what: String, elapsed: float) -> void:
	print("drive_route: hurt by the biome: %s" % [_main._biomes.damage_by_tag])
	print("drive_route: %s in %d:%02d (%.2f km driven, average %.1f m/s, %d hits, backed out %d times, killed %d times)" % [
		what, int(elapsed) / 60, int(elapsed) % 60, _driven / 1000.0, _driven / maxf(1.0, elapsed), _hits, _dashes, _deaths,
	])
