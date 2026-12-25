extends "res://tools/drive_route.gd"

# Stages the Suburban zone's set pieces in front of the camera and saves
# screenshots of the moments that matter, for looking at how they read.
#
#   SCENE=<name> godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/suburban_shots.gd -- from=suburban_path minutes=1 shots=DIR [every=SECONDS] [clock=SECONDS] [seed=N]
#
# SCENE is one of:
#   corner      drifts each corner of the Parkway with a wave behind it
#   held        drifts round and round in a street, to see its smoke stay
#   halt        across the track beside a halt; crossing the same at a level
#               crossing with the War Train on its way
#   hopper      a Hedgehopper shadowing the car, coming out of a gap
#   shut        the same with every gap beside the car smoked
#   checkpoint  up to a checkpoint, through its gate
#   garage      slowly past a garage the Watch use
#   hunted      drives the Parkway with the Groundskeeper and its copies about
#   mower       the Groundskeeper: from the front, jammed, and from behind
# It is drive_route with the car made unkillable, so the other arguments are
# drive_route's. BUILD=max gives the car every upgrade, BUILD=typical a round's
# worth, for measuring what a jam costs the Groundskeeper. The scenes put the car where they need it: SKIP (metres of
# path, in the environment) moves them.

const START := {"corner": 7060.0, "hopper": 7900.0, "shut": 7900.0, "checkpoint": 9560.0, "garage": 13000.0, "mower": 13600.0, "hunted": 7060.0, "held": 12000.0, "halt": 4000.0, "crossing": 9000.0}

var _scene := "corner"
var _staged := false
var _snaps := {}
var _smoke_cd := 0.0
var _mode := ""


func _initialize() -> void:
	if OS.has_environment("SCENE"):
		_scene = OS.get_environment("SCENE")
	super._initialize()
	_skip = float(OS.get_environment("SKIP")) if OS.has_environment("SKIP") else float(START[_scene])
	_raiders = _scene == "corner" or _scene == "hunted" or _scene == "held"


func _snap(name: String, most: int = 1) -> void:
	var n := int(_snaps.get(name, 0))
	if n >= most or DisplayServer.get_name() == "headless" or _shot_dir == "":
		return
	_snaps[name] = n + 1
	root.get_texture().get_image().save_png("%s/%s_%d.png" % [_shot_dir, name, n])


func _build(name: String) -> void:
	var levels: Dictionary = _main._levels
	if name == "max":
		for upgrade in Upgrades.all_upgrades():
			levels[upgrade.id] = upgrade.max_level
	else:
		for id: String in ["rich", "fan", "linger", "ember", "toxic", "gun", "mines", "grenades"]:
			levels[id] = 3
	_main._stats = Upgrades.derive_stats(levels)
	Upgrades.apply_to_car(_main._car, _main._stats)
	_main._sync_car_attachments()
	_main._level = 99


func _stage(ctx: BiomeContext) -> void:
	_staged = true
	if OS.has_environment("BUILD"):
		_build(OS.get_environment("BUILD"))
	var car: CarBody = _main._car
	match _scene:
		"hopper", "shut":
			car.vx = 26.0
			car.vz = 0.0
			var at: Variant = SuburbHopper.place(ctx)
			if at is Vector3:
				var e := ctx.spawn(SuburbHopper.KIND, at.x, at.y, at.z)
				print("hopper at ", at, " ", e)
		"halt", "crossing":
			var spot := Vector2.INF
			if _scene == "halt":
				for site in Route.depot_sites():
					if site.x > car.x and Route.biome_id_at(site.x, site.y) == "suburban" and spot == Vector2.INF:
						spot = Vector2(site.x - 30.0, site.y - 14.0)
			else:
				var x := SuburbPlan.world(SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(SuburbPlan.local(car.x, 0.0).x)), 0.0).x
				spot = Vector2(x - 12.0, Route.rail_z_at(x) - 22.0)
				_main._train.send_now()
			# The line is grown as the car goes along: this far on it is not
			# there yet, and houses would be laid across it.
			for x in range(0, int(spot.x) + 4000, 1500):
				Rails.ensure_around(float(x), Route.rail_z_at(float(x)))
			car.x = spot.x
			car.z = spot.y
			car.heading = PI * 0.5
			_main._world.update_around(car.x, car.z)
			_main._snap_camera()
		"checkpoint":
			var here := SuburbPlan.local(car.x, car.z)
			var best := INF
			var from := Vector2.ZERO
			for site in SuburbPlan.checkpoints_near(here.x, here.y, 1200.0):
				var ahead := float(site["bx"]) - here.x
				if ahead > 60.0 and ahead < best and SuburbPlan.on_parkway(site["bx"], site["bz"], 2.0):
					best = ahead
					from = Vector2(float(site["bx"]) - 95.0, float(site["bz"]))
			if best < INF:
				var spot := SuburbPlan.world(from.x, from.y)
				car.x = spot.x
				car.z = spot.y
				car.heading = PI * 0.5
				_main._world.update_around(car.x, car.z)
				_main._snap_camera()
		"mower":
			# Beside a street, clear of the Parkway's checkpoints.
			var here := SuburbPlan.local(car.x, car.z)
			var spot := SuburbPlan.world(here.x + 50.0, (roundf(here.y / SuburbPlan.BLOCK_Z) + 2.0) * SuburbPlan.BLOCK_Z)
			car.x = spot.x
			car.z = spot.y
			car.heading = PI * 0.5
			car.vx = 0.1
			_main._world.update_around(car.x, car.z)
			_main._snap_camera()
		"garage":
			_main._time = maxf(_main._time, 760.0)
			var here := SuburbPlan.local(car.x, car.z)
			for door in SuburbPlan.garages_near(here.x, here.y, 500.0):
				if door.z > 0.0:
					continue # one facing south, so the camera sees its door
				var spot := SuburbPlan.world(door.x - 42.0, roundf((door.y - 6.0) / SuburbPlan.BLOCK_Z) * SuburbPlan.BLOCK_Z)
				car.x = spot.x
				car.z = spot.y
				car.heading = PI * 0.5
				_main._world.update_around(car.x, car.z)
				_main._snap_camera()
				break
	_start_time = _main._time
	_stuck_clock = 0.0
	_next_shot = 0.5


func _pilot(dt: float) -> Vector3:
	var car: CarBody = _main._car
	var ctx: BiomeContext = _main._biomes.ctx
	_main._stats.max_hp = 1.0e7
	_main._hp = 1.0e7
	_stuck_clock = _main._time - _start_time
	if not _staged:
		_stage(ctx)
	var drive := super._pilot(dt)
	match _scene:
		"corner":
			var ahead := Route.path_point_ahead(car.x, car.z, 26.0)
			var turn := absf(SimMath.wrap_angle(atan2(ahead.x - car.x, ahead.y - car.z) - car.heading))
			_hold(KEY_SPACE, turn > 0.45 and car.speed > 13.0)
		"halt", "crossing":
			drive = Vector3(0.0, 1.0 if car.speed < 3.0 and _scene == "halt" else 0.0, 0.0)
			var railway: SuburbRailway = Biomes.named("suburban")._railway
			if railway.set_downs > 0:
				_snap("set_down", 1)
			if not railway._ringing.is_empty():
				_snap("ringing", 4)
		"held":
			var t: float = _main._time - _start_time
			_hold(KEY_SPACE, t < 14.0 and car.speed > 7.0 and fposmod(t, 1.0) < 0.7)
			drive = Vector3(1.0, 1.0, 0.0) if t < 14.0 else Vector3(0.0, 0.0, 1.0 if car.speed > 1.0 else 0.0)
		"hopper", "shut":
			for e: EnemySystem.Enemy in _main._enemies.active:
				if e.spec.id != SuburbHopper.KIND:
					continue
				if e.mon_state == SuburbHopper.TELL and e.mon_timer < 0.45:
					_snap("tell", 4)
				if e.mon_state == SuburbHopper.LUNGE and e.mon_timer < 1.25:
					_snap("lunge_%d" % int(e.mon_timer * 10.0), 2)
			if _scene == "shut":
				_smoke_doors(car, dt)
			var creature: SuburbHopper = Biomes.named("suburban")._hoppers
			if creature.balked > 0:
				_snap("balked", 3)
			var state := "%d lunges, %d hits, %d balked" % [creature.lunges, creature.hits, creature.balked]
			if state != _mode:
				_mode = state
				print("%.1f s: %s" % [_main._time - _start_time, state])
			if car.speed > 26.0:
				drive.y = 0.0
		"checkpoint":
			for post in (Biomes.named("suburban")._checkpoints as RoadCheckpoint).posts:
				var off := ctx.distance_to_car(post.x, post.z)
				if off < 48.0:
					_snap("near", 1)
				if off < 24.0:
					_snap("gate", 1)
				if off < 11.0:
					_snap("through", 2)
			if car.speed > 20.0:
				drive.y = 0.0
		"garage":
			drive.x = clampf(SimMath.wrap_angle(PI * 0.5 - car.heading) * 2.0 - car.yaw_rate * 0.3, -1.0, 1.0)
			if car.speed > 7.0:
				drive.y = 0.0
		"mower":
			drive = _bait(drive, car, ctx)
		"hunted":
			var mower: Groundskeeper = Biomes.named("suburban")._mower
			var tally := "cuts %d, bites %d, jams %d, backfires %d" % [mower.cuts, mower.bitten, mower.jams, mower.backfires]
			if tally != _mode:
				_mode = tally
				print("%.0f s: %s, %d bales" % [_main._time, tally, mower.bales.size()])
			for c in mower.copies:
				if c.state != Groundskeeper.ARRIVE and ctx.distance_to_car(c.e.x, c.e.z) < 38.0:
					_snap("mower%d" % c.n, 6)
	return drive


# White smoke across the mouth of every gap beside the car.
func _smoke_doors(car: CarBody, dt: float) -> void:
	_smoke_cd -= dt
	if _smoke_cd > 0.0:
		return
	_smoke_cd = 0.25
	var at := SuburbPlan.local(car.x, car.z)
	var street := SuburbStreets.nearest_street(at.y)
	for side: int in [-1, 1]:
		for door in SuburbPlan.doors(street, side, at.x + 10.0, at.x + 110.0):
			var mouth := SuburbPlan.world(door.x, float(street) * SuburbPlan.BLOCK_Z + float(side) * (SuburbPlan.EDGE + 8.0))
			for _i in 2:
				_main._smoke.emit(SmokeSystem.PUFF_WHITE, mouth.x + randf_range(-2.0, 2.0), 0.6, mouth.y + randf_range(-3.0, 3.0), 0.0, 1.0, 0.0, 1.6, 1.4, 6.0, 0.9, 0.0)


# Stands in the street until the Groundskeeper is close, jams it with wrecks
# dropped in its way, goes round behind it and drifts there.
func _bait(_drive: Vector3, car: CarBody, ctx: BiomeContext) -> Vector3:
	var mower: Groundskeeper = Biomes.named("suburban")._mower
	var state := "cuts %d, bites %d, jams %d, backfires %d, bales %d" % [mower.cuts, mower.bitten, mower.jams, mower.backfires, mower.bales.size()]
	if state != _mode:
		_mode = state
		print("mower %.1f s: %s" % [_main._time - _start_time, state])
	if mower.copies.is_empty() or mower.copies[0].state == Groundskeeper.ARRIVE:
		return Vector3(0.0, 0.0, 1.0 if car.speed > 0.5 else 0.0)
	var c := mower.copies[0]
	var e := c.e
	if int(c.t) != int(c.t - ctx.dt):
		print("  %s %.0f s: %.0f health" % [["arrive", "hunt", "turn", "choke", "JAM", "leave"][c.state], c.t, c.hp])
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var off := ctx.distance_to_car(e.x, e.z)
	match c.state:
		Groundskeeper.HUNT, Groundskeeper.TURN:
			if off < 46.0:
				_snap("front_far", 1)
			if off < 24.0:
				_snap("front_near", 2)
			if off < 60.0 and off > 24.0 and mower.jams == 0 and not _snaps.has("fed"):
				_snaps["fed"] = 1
				for n in 3:
					var ahead := 16.0 + float(n) * 2.6
					ctx.world.drop_loose("wreck", e.x + fx * ahead, ctx.ground(e.x, e.z) + 0.5, e.z + fz * ahead, float(n))
			if mower.jams > 0:
				_snap("after", 2)
				return Vector3(0.0, 1.0, 0.0)
		Groundskeeper.CHOKE:
			_snap("choke", 1)
		Groundskeeper.JAM:
			if c.t > 0.5:
				_snap("jam_front", 1)
			if c.t > 1.0 and not _snaps.has("moved"):
				_snaps["moved"] = 1
				car.x = e.x - fx * 9.0
				car.z = e.z - fz * 9.0
				car.heading = e.heading + PI * 0.5
				car.vx = sin(car.heading) * 12.0
				car.vz = cos(car.heading) * 12.0
			if c.t > 1.6:
				_snap("behind", 1)
			if c.t > 3.5:
				_snap("smoked", 1)
			if c.t > 6.5:
				_snap("smoked_late", 1)
			if _snaps.has("moved"):
				# A drifted ring round the tail.
				var out := atan2(car.x - e.x, car.z - e.z)
				var want := out + PI * 0.5 + clampf((off - 8.0) * 0.12, -0.6, 0.9)
				_hold(KEY_SPACE, car.speed > 9.0)
				return Vector3(clampf(SimMath.wrap_angle(want - car.heading) * 2.0 - car.yaw_rate * 0.2, -1.0, 1.0), 1.0, 0.0)
	_hold(KEY_SPACE, false)
	return Vector3(0.0, 0.0, 1.0 if car.speed > 0.5 else 0.0)


func _hold(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
