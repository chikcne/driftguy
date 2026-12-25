extends "res://tools/drive_route.gd"

# Stages the Urban zone's set pieces in front of the camera and saves
# screenshots of the moments that matter, for looking at how they read; and
# fights Curfew, for measuring how it goes.
#
#   SCENE=<name> godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/urban_shots.gd -- from=urban_path minutes=1 shots=DIR [every=SECONDS] [clock=SECONDS] [seed=N]
#
# SCENE is one of:
#   avenue, cross, junction, square, carpark, circus, closed, tramway,
#   station, wall   drives (or, with STAND=1, stands) there
#   fill            drifts round in a cross street until its smoke fills it
#   roadblock       up to one and through its gap
#   shutter         past a shop whose shutter goes up
#   longshot        stands in a Longshot's street until it has fired twice
#   smoke           circles in a cross street and prints how thick its smoke is
#   hunted          drives the path under Curfew alone, for how it reads
#   fight           Curfew: hides in its own smoke in a circus, circles, and
#                   smokes the gunship when it comes low. Headless it prints
#                   how the fight went. PLACE=square or junction or street
#                   fights it there.
# It is drive_route with the car made unkillable, so the other arguments are
# drive_route's. BUILD=max gives the car every upgrade there is, more than its
# slots would hold; BUILD=level33 the random cards of that many levels,
# BUILD=smoke40 the same picked for smoke, BUILD=best every slot filled. SKIP (metres of path) moves a scene
# on.

const AT := {"wall": 27000.0}
# What a driver who means to smoke Curfew down takes first.
const WANTED := {"rich": 9.0, "linger": 8.0, "fan": 8.0, "ember": 7.0, "toxic": 7.0, "static": 6.0, "net": 6.0, "armor": 5.0, "engine": 4.0, "steering": 4.0}
# Every slot filled with the best there is for it.
const BEST := {
	"rich": 5, "fan": 5, "linger": 4, "dynamo": 5, "hotloads": 5, "armor": 5, "ember": 3, "toxic": 3,
	"net": 6, "evo_net": 1, "rockets": 6, "evo_rockets": 1, "gun": 6, "evo_gun": 1, "coil": 6, "evo_coil": 1,
}

var _scene := "avenue"
var _staged := false
var _snaps := {}
var _post := Vector2.INF # where it fights, or circles
var _round := 9.5
var _state := ""
var _taken := {}
var _down_for := 0.0
var _low_for := 0.0
var _began := -1.0
var _dps_from := 0.0
var _lost := 0.0 # health the car would have lost
var _lost_at := 0.0


func _initialize() -> void:
	if OS.has_environment("SCENE"):
		_scene = OS.get_environment("SCENE")
	super._initialize()
	_skip = float(OS.get_environment("SKIP")) if OS.has_environment("SKIP") else float(AT.get(_scene, 6000.0))
	if _scene in ["fight", "fill", "hunted"]:
		_raiders = true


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
	elif name == "best":
		levels.merge(BEST, true)
	elif name.begins_with("level") or name.begins_with("smoke"):
		# The cards of a round: any (level33), or a smoke driver's (smoke40).
		for level in range(1, int(name.substr(5))):
			var choices := Upgrades.roll_choices(levels, 3, level)
			if choices.is_empty():
				break
			var pick := choices[0]
			if name.begins_with("smoke"):
				var best := -1.0
				for choice in choices:
					var worth := float(WANTED.get(choice.id, 1.0))
					if worth > best:
						best = worth
						pick = choice
			if not Upgrades.find(pick.id) == null:
				levels[pick.id] = mini(pick.max_level, int(levels.get(pick.id, 0)) + 1)
	_main._stats = Upgrades.derive_stats(levels)
	Upgrades.apply_to_car(_main._car, _main._stats)
	_main._sync_car_attachments()
	_main._level = 99
	var fitted := {}
	for id: String in levels:
		if int(levels[id]) > 0:
			fitted[id] = levels[id]
	print("urban_shots: %s car, %.0f health: %s" % [name, _main._stats.max_hp, fitted])


# What the car would have lost is counted before drive_route makes it good.
func _process(delta: float) -> bool:
	if _started and _main._stats.max_hp > 9.0e6:
		_lost += maxf(0.0, 1.0e7 - _main._hp)
	return super._process(delta)


func _put(at: Vector2, heading: float, speed: float) -> void:
	var car: CarBody = _main._car
	var spot := UrbanPlan.world_of(at)
	car.x = spot.x
	car.z = spot.y
	car.heading = heading
	car.vx = sin(heading) * speed
	car.vz = cos(heading) * speed
	for x in range(0, int(spot.x) + 3000, 1500):
		Rails.ensure_around(float(x), Route.rail_z_at(float(x)))
	_main._world.update_around(car.x, car.z)
	_main._rails.update_around(car.x, car.z)
	_main._snap_camera()


# The nearest junction, block or stretch to a point that is what is asked for.
func _find(from: Vector2, what: String) -> Vector2:
	var c0 := UrbanPlan.column_near(from.x)
	var r0 := UrbanPlan.row_near(from.y)
	var best := INF
	var found := Vector2.INF
	for c in range(maxi(1, c0 - 24), mini(UrbanPlan.COLUMNS - 1, c0 + 24)):
		for r in range(r0 - 14, r0 + 14):
			if r == 0 or r == -1:
				continue
			var ok := false
			var at := Vector2(UrbanPlan.column_bx(c), UrbanPlan.row_bz(r))
			match what:
				"circus":
					ok = UrbanPlan.is_circus(c, r)
				"square":
					ok = UrbanPlan.block(c, r).kind == UrbanPlan.SQUARE
					at += Vector2(UrbanPlan.PITCH_X, UrbanPlan.PITCH_Z) * 0.5
				"carpark":
					ok = UrbanPlan.block(c, r).kind == UrbanPlan.CAR_PARK
					at += Vector2(UrbanPlan.PITCH_X, UrbanPlan.PITCH_Z) * 0.5
				"closed":
					ok = UrbanPlan.street(true, c, r).closed
					at.x += 4.0
				_:
					ok = not UrbanPlan.is_circus(c, r)
			var far := at.distance_squared_to(from)
			if ok and far < best:
				best = far
				found = at
	return found


func _stage(ctx: BiomeContext) -> void:
	_staged = true
	if OS.has_environment("BUILD"):
		_build(OS.get_environment("BUILD"))
	var car: CarBody = _main._car
	var here := UrbanPlan.local(car.x, car.z)
	match _scene:
		"cross", "junction":
			var at := _find(here, "junction")
			if _scene == "cross":
				_put(at + Vector2(0.0, 20.0), 0.0, 18.0)
			else:
				_put(at + Vector2(-46.0, 0.0), PI * 0.5, 20.0)
		"fill", "smoke":
			_post = _find(here, "junction") + Vector2(0.0, 40.0)
			_round = 5.0
			_put(_post + Vector2(-5.0, 0.0), 0.0, 10.0)
		"circus", "square", "carpark", "closed":
			var at := _find(here, _scene)
			_post = at
			_round = 11.0
			_put(at + Vector2(-11.0, 0.0), 0.0 if _scene != "closed" else PI * 0.5, 10.0)
		"tramway":
			_put(Vector2(here.x, -11.0), PI * 0.5, 22.0)
		"station":
			for site in Route.depot_sites():
				var at := UrbanPlan.local(site.x, site.y)
				if at.x > here.x and Route.biome_id_at(site.x, site.y) == "urban":
					_put(at + Vector2(-34.0, -16.0), PI * 0.5, 12.0)
					break
		"wall":
			_put(Vector2(UrbanPlan.WALL_AT - 60.0, UrbanPlan.end_bz()), PI * 0.5, 10.0)
		"longshot":
			var at := _find(here, "junction")
			_put(at + Vector2(30.0, 0.0), PI * 0.5, 0.2)
			var from := UrbanLanes.down_street(ctx, 1.0, 105.0, 0.0)
			if from != Vector3.INF:
				ctx.spawn(UrbanLongshot.KIND, from.x, from.y, from.z)
		"fight":
			var place := OS.get_environment("PLACE") if OS.has_environment("PLACE") else "circus"
			_post = _find(here, place)
			_round = {"circus": 9.5, "square": 7.0}.get(place, 6.0)
			_put(_post + Vector2(-_round, 0.0), 0.0, 12.0)
			_dps_from = _main._time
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
	if OS.has_environment("STAND"):
		return Vector3(0.0, 0.0, 1.0 if car.speed > 0.5 else 0.0)
	match _scene:
		"smoke":
			var at := UrbanPlan.world_of(_post)
			if int(_main._time * 0.5) != int((_main._time - dt) * 0.5):
				print("%5.1f s  at the car %.2f  at the middle %.2f  %.1f m off  %.1f m/s  heat %.2f" % [
					_main._time - _start_time, ctx.smoke.sample_density(car.x, car.z), ctx.smoke.sample_density(at.x, at.y), at.distance_to(Vector2(car.x, car.z)), car.speed, car.smoke_intensity()])
			return _donut(at, 4.0) if OS.get_environment("HOW") == "donut" else _orbit(at, 6.0, true)
		"fill", "circus", "square", "carpark":
			return _orbit(UrbanPlan.world_of(_post), _round, _scene == "fill")
		"longshot":
			for e: EnemySystem.Enemy in ctx.enemies.active:
				if e.spec.id == UrbanLongshot.KIND:
					if e.mon_state == UrbanLongshot.TRACK and e.mon_timer < 0.7:
						_snap("track", 2)
					if e.mon_state == UrbanLongshot.LOCK and e.mon_timer < 0.4:
						_snap("lock", 3)
			var gun: UrbanLongshot = Biomes.named("urban")._longshot
			if gun.shots > 0:
				_snap("fired", 2)
			return Vector3(0.0, 0.0, 1.0 if car.speed > 0.5 else 0.0)
		"roadblock":
			for post in (Biomes.named("urban")._tolls as UrbanTolls).blocks.posts:
				var off := ctx.distance_to_car(post.x, post.z)
				if off < 70.0:
					_snap("far", 1)
				if off < 40.0:
					_snap("near", 1)
				if off < 12.0:
					_snap("through", 2)
		"shutter":
			var doors := (Biomes.named("urban")._tolls as UrbanTolls).doors
			for e: EnemySystem.Enemy in ctx.enemies.active:
				if e.spec.id == "urban_shutter" and ctx.distance_to_car(e.x, e.z) < 45.0:
					_snap("door%d" % int(e.mon_state), 3)
			for door in doors._opening:
				if ctx.in_view(door["x"], door["z"], -4.0):
					for age: float in [0.12, 0.5, 1.1]:
						if absf(float(door["age"]) - age) < 0.03:
							_snap("open_%d" % int(age * 100.0), 2)
		"fight":
			return _fight(dt, ctx)
		"hunted":
			# Its cruisers and the field are left out of the picture.
			ctx.suspend_spawns(true)
			for e: EnemySystem.Enemy in ctx.enemies.active:
				if e.spec.id != UrbanCurfew.KIND:
					ctx.dismiss(e)
			var boss: UrbanCurfew = Biomes.named("urban")._curfew
			for c in boss.copies:
				if c.state == UrbanCurfew.HUNT and c.t > 2.0 and ctx.in_view(c.x, c.z, -8.0):
					_snap("hunt", 3)
				if c.state == UrbanCurfew.RUN and c.front < -8.0 and c.front > -20.0:
					_snap("marked", 3)
				if c.state == UrbanCurfew.RUN and c.front > 25.0:
					_snap("fire", 3)
			if not boss._rockets.is_empty() and boss._rockets[0].left < 0.6:
				_snap("rockets", 3)
			if boss._rubble.size() > 2 and ctx.distance_to_car(boss._rubble[0].x, boss._rubble[0].z) < 30.0:
				_snap("rubble", 3)
	return super._pilot(dt)


# Round a point, `reach` out from it: a drifted ring.
func _orbit(centre: Vector2, reach: float, slide: bool) -> Vector3:
	var car: CarBody = _main._car
	var off := Vector2(car.x - centre.x, car.z - centre.y)
	var out := atan2(off.x, off.y)
	var want := out + PI * 0.5 + clampf((off.length() - reach) * 0.14, -0.7, 1.2)
	_hold(KEY_SPACE, slide and car.speed > 8.0 and fposmod(_main._time, 1.0) < 0.75)
	return Vector3(clampf(SimMath.wrap_angle(want - car.heading) * 2.2 - car.yaw_rate * 0.2, -1.0, 1.0), 1.0 if car.speed < 17.0 else 0.0, 0.0)


# Donuts about a point: full lock on the handbrake, straightening out while
# the car points back at it.
func _donut(centre: Vector2, reach: float) -> Vector3:
	var car: CarBody = _main._car
	var off := Vector2(centre.x - car.x, centre.y - car.z)
	var home := absf(SimMath.wrap_angle(atan2(off.x, off.y) - atan2(car.vx, car.vz)))
	_hold(KEY_SPACE, car.speed > 6.0 and fposmod(_main._time, 1.0) < 0.7)
	return Vector3(0.25 if off.length() > reach and home < 0.8 else 1.0, 1.0, 0.0)


func _fight(dt: float, ctx: BiomeContext) -> Vector3:
	var boss: UrbanCurfew = Biomes.named("urban")._curfew
	var t: float = _main._time - _start_time
	if boss.copies.is_empty() or boss.copies[0].state == UrbanCurfew.ARRIVE:
		if _began >= 0.0:
			print("fight: Curfew is down %.0f s after it came. %d stalls, %d hovers, %d strafes, %d hits, %d rams, %d calls; low %.0f s at %.2f density, down %.0f s" % [
				_main._time - _began, boss.stalls, boss.hovers, boss.strafes, boss.hits, boss.rams, boss.called, _low_for, boss.breathed / maxf(0.01, boss.breathed_for), _down_for])
			print("fight: the car lost %.0f health, %s of it to the zone" % [_lost - _lost_at, _main._biomes.damage_by_tag])
			_done = true
			quit(0)
		return _orbit(UrbanPlan.world_of(_post), _round, false)
	var c: UrbanCurfew.Copy = boss.copies[0]
	if t > _minutes * 60.0 - 0.5 and _state != "over":
		_state = "over"
		print("fight: not over after %.0f s: %.0f health left. %d stalls, %d hovers, %d strafes, %d hits; the car lost %.0f health, %s of it to the zone" % [
			_main._time - _began, c.hp, boss.stalls, boss.hovers, boss.strafes, boss.hits, _lost - _lost_at, _main._biomes.damage_by_tag])
		return Vector3.ZERO
	if _began < 0.0:
		_began = _main._time
		_lost_at = _lost
	if c.state == UrbanCurfew.LOW:
		_low_for += dt
	if c.state == UrbanCurfew.DOWN:
		_down_for += dt
	var name: String = ["arrive", "hunt", "swing", "run", "bank", "descend", "LOW", "STALL", "DOWN", "lift", "leave"][c.state]
	if name != _state:
		_state = name
		print("%6.1f s %-8s hp %6.0f  breath %.1f  at the car %.2f  under it %.2f  density low so far %.2f  %d alive" % [
			_main._time - _began, name, c.hp, c.breath, ctx.smoke.sample_density(ctx.car.x, ctx.car.z), ctx.smoke.sample_density(c.x, c.z), boss.breathed / maxf(0.01, boss.breathed_for), ctx.alive()])
	if c.state == UrbanCurfew.HUNT and c.t > 1.0:
		_snap("hunt", 3)
	if c.state == UrbanCurfew.RUN:
		_snap("run_marked" if c.front < 0.0 else "run_fire", 2)
	if not boss._rockets.is_empty() and boss._rockets[0].left < 0.7:
		_snap("rockets", 2)
	if boss._rubble.size() > 2:
		_snap("rubble", 1)
	if c.state == UrbanCurfew.LOW and c.t > 1.0:
		_snap("low", 2)
	if c.state == UrbanCurfew.LOW and c.t > 4.5:
		_snap("low_late", 1)
	if c.state == UrbanCurfew.STALL and c.t > 0.8:
		_snap("stall", 1)
	if c.state == UrbanCurfew.DOWN and c.t > 0.6:
		_snap("down", 2)
	if c.state == UrbanCurfew.DOWN and c.t > 3.0:
		_snap("down_late", 1)
	if c.state == UrbanCurfew.LOW or c.state == UrbanCurfew.STALL:
		return _donut(Vector2(c.x, c.z), 3.0)
	if c.state == UrbanCurfew.DOWN:
		return _orbit(Vector2(c.x, c.z), 7.2, true)
	return _donut(_ring_spot(), 4.0)


# In a circus it circles beside the island, not on it.
func _ring_spot() -> Vector2:
	var at := UrbanPlan.world_of(_post)
	return at + Vector2(0.0, -11.5) if UrbanPlan.is_circus(UrbanPlan.column_near(_post.x), UrbanPlan.row_near(_post.y)) else at


func _hold(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
