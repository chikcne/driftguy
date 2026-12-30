extends "res://tools/drive_route.gd"

# Stages the Rainforest's set pieces in front of the camera and saves a
# screenshot every `every` seconds, for looking at how they read.
#
#   SCENE=<name> godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/rainforest_shots.gd -- from=rainforest_path [seed=N] [skip=METRES] minutes=N shots=DIR [every=SECONDS]
#
# SCENE is one of:
#   walker   13:00. A Rootwalker asleep on the verge ahead; the car rolls up
#            to it and loiters, so it wakes, lashes and sends a root.
#   grove    21:00. The same with a grove and a Grandfather.
#   banyan   30:00. The Old Banyan, with the car circling Her.
#   smoke    A day drive through the forest OFFSET metres off the path
#            (default 40), handbrake on and off, laying smoke under the trees.
#   clock    A drive up the path with the clock set to CLOCK seconds, for
#            the look of the round by day, at dusk and at midnight.
# It is drive_route with the car made unkillable, so the other arguments are
# drive_route's.

var _scene := "walker"
var _staged := false
var _offset := 40.0
var _clock := 0.0


func _initialize() -> void:
	_scene = OS.get_environment("SCENE") if OS.has_environment("SCENE") else "walker"
	if OS.has_environment("OFFSET"):
		_offset = float(OS.get_environment("OFFSET"))
	if OS.has_environment("CLOCK"):
		_clock = float(OS.get_environment("CLOCK"))
	_raiders = _scene != "walker" and _scene != "grove"
	super._initialize()


func _stage() -> void:
	_staged = true
	var biome: Biome = Biomes.named("rainforest")
	var ctx: BiomeContext = _main._biomes.ctx
	var car: CarBody = _main._car
	match _scene:
		"walker":
			_main._time = 780.0
			for across: float in [6.5, -7.0]:
				var spot: Variant = biome._walker_spot(car.x + 55.0, car.z, across)
				if spot != null:
					ctx.spawn(biome.walker.id, spot.x, spot.y, spot.z, {"keep": true})
		"grove":
			_main._time = 1260.0
			for i in 5:
				var on_path := Route.path_at(Route.path_locate(car.x, car.z).x + 60.0 + float(i) * 8.0)
				var spot: Variant = biome._walker_spot(on_path.x, on_path.y, 7.0 if i % 2 == 0 else -7.0)
				if spot != null:
					ctx.spawn(biome.walker.id, spot.x, spot.y, spot.z, {"keep": true})
			var far := ctx.point_ahead(70.0, 25.0)
			ctx.spawn(biome.elder.id, far.x, far.y)
		"banyan":
			_main._time = Biome.MIDNIGHT
			var rise := ctx.point_ahead(45.0)
			var heart := ctx.spawn(biome.banyan.id, rise.x, rise.y)
			if heart != null:
				_main._biomes._mark_boss(heart, 1, biome.id, false)
		"clock":
			_main._time = _clock
		"smoke":
			_main._time = 200.0
	# The run's own clock starts here, whatever the round's was set to.
	_start_time = _main._time
	_stuck_clock = 0.0
	_minute = 0
	_next_shot = 0.5


func _key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _pilot(dt: float) -> Vector3:
	var car: CarBody = _main._car
	_main._stats.max_hp = 1.0e7
	_main._hp = 1.0e7
	if not _staged:
		_stage()
	var elapsed: float = _main._time - _start_time
	match _scene:
		"walker", "grove":
			# Roll up, loiter beside the trees, then pull away and come back.
			var drive := super._pilot(dt)
			var phase := fmod(_main._time, 14.0)
			var want := 9.0 if phase < 9.0 else 26.0
			return Vector3(drive.x, 1.0 if car.speed < want else 0.0, 1.0 if car.speed > want + 4.0 else 0.0)
		"banyan":
			# Round and round the car's own tail, wide enough to drift.
			var want := 20.0
			return Vector3(0.55 if fmod(_main._time, 9.0) < 6.5 else -0.2, 1.0 if car.speed < want else 0.0, 0.0)
		"smoke":
			var look := clampf(car.speed * LOOK_AHEAD_SECONDS, LOOK_AHEAD_MIN, LOOK_AHEAD_MAX)
			var ahead := Route.path_at(Route.path_locate(car.x, car.z).x + look)
			var weave := _offset + sin(_main._time * 0.9) * 14.0
			var target := Vector2(ahead.x + cos(ahead.z) * weave, ahead.y - sin(ahead.z) * weave)
			var heading := _dodge(car, atan2(target.x - car.x, target.y - car.z), look)
			var steer := clampf(SimMath.wrap_angle(heading - car.heading) * STEER_GAIN - car.yaw_rate * YAW_DAMPING, -1.0, 1.0)
			_key(KEY_SPACE, fmod(_main._time, 3.0) < 1.0 and car.speed > 14.0)
			return Vector3(steer, 1.0, 0.0)
	return super._pilot(dt)
