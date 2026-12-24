extends "res://tools/drive_route.gd"

# Measures how fast the car gets through each kind of Rainforest cover.
#
#   OFFSET=40 godot --path . --headless --fixed-fps 60 -s res://tools/rainforest_speed.gd -- from=rainforest_path [seed=N] [skip=METRES] [minutes=N]
#
# It is drive_route's autopilot, flat out and steering round trunks, but
# holding a line OFFSET metres to the right of the path (negative: left;
# default 40), so that it ploughs through whatever the forest puts in the
# way. At the end it prints, for each cover (path, verge, glade, open forest,
# thicket, cutting, trail, camp), the time spent on it and the average speed
# there, then the same counting only the time after SETTLE seconds on that
# cover, which is the speed the cover itself holds the car to.

const NAMES := ["path", "verge", "glade", "open forest", "thicket", "cutting", "trail", "camp"]

var _offset := 40.0
var _seconds := PackedFloat64Array()
var _metres := PackedFloat64Array()
var _settled_seconds := PackedFloat64Array()
var _settled_metres := PackedFloat64Array()
var _cover: RefCounted
var _last_kind := -1
var _on_kind_for := 0.0
var _slow_for := 0.0
var _slow_at := Vector2.INF
var _crawled := false
var _unstuck := 0

const SETTLE := 2.5


func _initialize() -> void:
	if OS.has_environment("OFFSET"):
		_offset = float(OS.get_environment("OFFSET"))
	_seconds.resize(NAMES.size())
	_metres.resize(NAMES.size())
	_settled_seconds.resize(NAMES.size())
	_settled_metres.resize(NAMES.size())
	super._initialize()


func _pilot(dt: float) -> Vector3:
	var car: CarBody = _main._car
	if _cover == null:
		_cover = Biomes.named("rainforest").get("cover")
	if Route.biome_id_at(car.x, car.z) == "rainforest" and car.speed >= 5.0:
		var kind: int = _cover.at(car.x, car.z)
		_seconds[kind] += dt
		_metres[kind] += car.speed * dt
		_on_kind_for = _on_kind_for + dt if kind == _last_kind else 0.0
		_last_kind = kind
		if _on_kind_for > SETTLE:
			_settled_seconds[kind] += dt
			_settled_metres[kind] += car.speed * dt
	# The autopilot cannot reverse: a car wedged against a trunk is lifted
	# clear, and the time it spent there is not counted.
	_slow_for += dt
	if _slow_for > 1.5:
		_slow_for = 0.0
		_crawled = Vector2(car.x, car.z).distance_to(_slow_at) < 4.0
		_slow_at = Vector2(car.x, car.z)
	if _slow_for == 0.0 and _moved_little(car):
		_unstuck += 1
		var free := Route.path_at(Route.path_locate(car.x, car.z).x + 12.0)
		var side := _offset + (10.0 if _unstuck % 2 == 0 else -10.0)
		car.x = free.x + cos(free.z) * side
		car.z = free.y - sin(free.z) * side
		car.heading = free.z
		_slow_at = Vector2(car.x, car.z)
		_last_at = Vector2(car.x, car.z)
		_last_kind = -1
	var look := clampf(car.speed * LOOK_AHEAD_SECONDS, LOOK_AHEAD_MIN, LOOK_AHEAD_MAX)
	var ahead := Route.path_at(Route.path_locate(car.x, car.z).x + look)
	var target := Vector2(ahead.x + cos(ahead.z) * _offset, ahead.y - sin(ahead.z) * _offset)
	if Route.distance_to_outpost(car.x, car.z) < PARK_RANGE + 60.0:
		return super._pilot(dt)
	var desired := atan2(target.x - car.x, target.y - car.z)
	var heading := _dodge(car, desired, look)
	if OS.has_environment("TRACE") and int(_main._time * 2.0) != int((_main._time - dt) * 2.0) and _main._time - _start_time > float(OS.get_environment("TRACE")):
		print("t %.1f at (%.0f, %.0f) speed %.1f heading %.2f wants %.2f dodge %.2f target (%.0f, %.0f) obstacles %d" % [_main._time - _start_time, car.x, car.z, car.speed, car.heading, desired, heading, target.x, target.y, _main._world.obstacles_near(car.x, car.z, look + 8.0).size()])
	var steer := clampf(SimMath.wrap_angle(heading - car.heading) * STEER_GAIN - car.yaw_rate * YAW_DAMPING, -1.0, 1.0)
	return Vector3(steer, 1.0, 0.0)


func _moved_little(_car: CarBody) -> bool:
	var crawled := _crawled
	_crawled = false
	return crawled


func _report(what: String, elapsed: float) -> void:
	super._report(what, elapsed)
	print("rainforest_speed: holding %.0f m off the path, lifted clear of a trunk %d times" % [_offset, _unstuck])
	for kind in NAMES.size():
		if _seconds[kind] > 0.5:
			print("  %-12s %6.0f s  %5.1f m/s   settled %5.0f s  %5.1f m/s" % [
				NAMES[kind], _seconds[kind], _metres[kind] / _seconds[kind],
				_settled_seconds[kind], _settled_metres[kind] / maxf(0.001, _settled_seconds[kind]),
			])
