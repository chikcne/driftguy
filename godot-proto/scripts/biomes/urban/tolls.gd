class_name UrbanTolls
extends BiomeHazard

# What the Tollmen do with the streets themselves, each on a clock of its own:
# shutters that fly up along the next stretch of wall, and a roadblock two
# junctions on, wall to wall but for a gap to ram, with two more shutters in
# front of it. Both are Suburban's garage ambush and checkpoint made harder:
# AmbushDoor and RoadCheckpoint do the work (design/biomes/urban.md, 3.4, 4.2).

const SHUTTER := "urban_shutter"
const SHUTTERS_FROM := 200.0
const SHUTTERS_EVERY := 80.0
const SHUTTER_SECONDS := 4.0
const SHUTTER_GAP := 12.8 # two bays of wall
const SHUTTER_LEAD := 2.7 # seconds of driving to the first of them
const HEAVY_FROM := 600.0

const BLOCKS_FROM := 240.0
const BLOCKS_EVERY := 110.0
const BLOCKS_EVERY_LATE := 90.0
const LATE := 900.0
const GUNS_FROM := 840.0
const TRY_AGAIN := 10.0
const NEAREST := 135.0
const FURTHEST := 250.0 # RoadCheckpoint strikes what is further than 260
const CREW_AT := 78.0
const CREW_SECONDS := 2.5
const CREW_MOST := 4
const GUN_BACK := 60.0
const MARKER_SECONDS := 9.0
const FULL := 88

var doors := AmbushDoor.new(SHUTTER, door_mesh())
var blocks := UrbanRoadblock.new()
var longshot: UrbanLongshot
var raised := 0 # this round, for the tools
var armed := 0

var _shutters_due := SHUTTERS_FROM
var _block_due := BLOCKS_FROM
var _crew: Array[Dictionary] = [] # the standing roadblock's shutters, until they are armed
var _gun := {} # and its Longshot, until it is set up
var _marker: EnemySystem.Threat


func _init() -> void:
	doors.title = "Shutters"


static func register_icon() -> void:
	UrbanRoadblock.register_icon()
	ThreatArt.register("shutter", func(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
		for n in 4:
			ci.draw_rect(Rect2(c + Vector2(-0.75, -0.9 + 0.32 * n) * r, Vector2(1.5, 0.2) * r), colour)
		for x: float in [-0.4, 0.4]:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(x - 0.28, 0.45) * r, c + Vector2(x + 0.28, 0.45) * r, c + Vector2(x, 0.95) * r]), colour))


func enter(ctx: BiomeContext) -> void:
	raised = 0
	armed = 0
	_crew.clear()
	_gun = {}
	_marker = null
	_shutters_due = _next(SHUTTERS_FROM, SHUTTERS_EVERY, ctx.time)
	_block_due = _next(BLOCKS_FROM, BLOCKS_EVERY, ctx.time)


# The first beat of a clock at or after `now`.
static func _next(from: float, every: float, now: float) -> float:
	return from if now <= from else from + ceilf((now - from) / every) * every


func update(_dt: float, ctx: BiomeContext) -> void:
	if ctx.spawner.suspended:
		_shutters_due = maxf(_shutters_due, ctx.time + 4.0)
		_block_due = maxf(_block_due, ctx.time + 4.0)
	# The clock may have been moved on.
	if ctx.time > _shutters_due + 60.0:
		_shutters_due = _next(SHUTTERS_FROM, SHUTTERS_EVERY, ctx.time)
	if ctx.time > _block_due + 60.0:
		_block_due = _next(BLOCKS_FROM, BLOCKS_EVERY, ctx.time)
	if ctx.time >= _shutters_due:
		_shutters_due = ctx.time + (SHUTTERS_EVERY if _rattle(ctx) else 3.0)
	if ctx.time >= _block_due:
		var built := blocks.posts.is_empty() and _close_street(ctx)
		_block_due = ctx.time + ((BLOCKS_EVERY_LATE if ctx.time >= LATE else BLOCKS_EVERY) if built else TRY_AGAIN)
	_man_block(ctx)


# Light spills across the pavement from a shop that has just opened.
func draw(_time_s: float, _ctx: BiomeContext) -> void:
	for door in doors._opening:
		var glow := 1.0 - SimMath.saturate((float(door["age"]) - 1.5) / 1.8)
		var way := float(door["heading"])
		UrbanGlow.pool(float(door["x"]) + sin(way) * 3.0, float(door["z"]) + cos(way) * 3.0, 5.5, Color(1.0, 0.72, 0.34) * (0.9 * glow))


# --- shutters ---

# Arms a row of shutters along the wall the car is coming up to.
func _rattle(ctx: BiomeContext) -> bool:
	var speed := sqrt(ctx.car.vx * ctx.car.vx + ctx.car.vz * ctx.car.vz)
	if speed < 6.0 or ctx.alive() > FULL:
		return false
	var street := UrbanLanes.car_street(ctx)
	var line := Vector2i(street.x, street.y)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	if car.x < UrbanPlan.GRID_FROM + 20.0 or line == Vector2i(1, 0):
		return false
	var dir := float(street.z)
	var from := UrbanLanes.along(line, car.x, car.y) + dir * clampf(speed * SHUTTER_LEAD, 45.0, 90.0)
	var most := 4 if ctx.time >= 1080.0 else (3 if ctx.time >= HEAVY_FROM else 2)
	var found: Array[Dictionary] = []
	# The far wall first: that is the one the camera looks at.
	for side: float in [1.0, -1.0]:
		for n in 6:
			if found.size() >= most:
				break
			var door := _door(line, from + dir * SHUTTER_GAP * float(n), side, ctx)
			if not door.is_empty():
				found.append(door)
	if found.size() < 2:
		return false
	var heavy := ctx.time >= HEAVY_FROM
	for door in found:
		door["kinds"] = [UrbanTollmen.CAB, UrbanTollmen.COURIER, UrbanTollmen.COURIER] if heavy else [UrbanTollmen.COURIER]
		door["count"] = 3 if heavy else 2
		door["seconds"] = SHUTTER_SECONDS
		if doors.arm(door, ctx) != null:
			armed += 1
	ctx.warn_of_place("shutter", SHUTTER_SECONDS, found[0]["x"], found[0]["z"])
	return true


# A shutter in the wall on one side of a street (+1 is north or east), or
# nothing where there is no wall there to have one.
func _door(line: Vector2i, u: float, side: float, ctx: BiomeContext) -> Dictionary:
	var n := UrbanLanes.stretch(line, u)
	if not UrbanLanes.exists(line, n):
		return {}
	var s := UrbanLanes.street_of(line, n)
	var on := u - UrbanLanes.junction_u(line, n)
	if s.closed or on < s.from_u() + 9.0 or on > s.to_u() - 9.0:
		return {}
	var wall := UrbanLanes.point(line, u, side * s.half)
	var beyond := UrbanLanes.point(line, u, side * (s.half + 1.5))
	if not UrbanPlan.solid(beyond.x, beyond.y):
		return {}
	var spot := UrbanPlan.world_of(wall)
	if Route.near_outpost(spot.x, spot.y, 20.0):
		return {}
	# Nothing standing right in front of it.
	var step := UrbanPlan.world_of(UrbanLanes.point(line, u, side * (s.half - 3.4)))
	for thing in ctx.world.obstacles_near(step.x, step.y, 3.0):
		if Vector2(thing.x, thing.y).distance_to(step) < thing.z + 1.4:
			return {}
	return {
		"key": "%d:%d:%d" % [int(wall.x), int(wall.y), int(ctx.time)], "x": spot.x, "z": spot.y,
		"heading": UrbanLanes.heading_of(Vector2i(1 - line.x, 0), -side),
	}


# --- the roadblock ---

# Closes the street two junctions on, just past the far side of the junction,
# where it can be seen while there is still time to turn.
func _close_street(ctx: BiomeContext) -> bool:
	var speed := sqrt(ctx.car.vx * ctx.car.vx + ctx.car.vz * ctx.car.vz)
	if speed < 10.0 or ctx.alive() > FULL:
		return false
	var street := UrbanLanes.car_street(ctx)
	var line := Vector2i(street.x, street.y)
	var dir := float(street.z)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	if car.x < UrbanPlan.GRID_FROM or line == Vector2i(1, 0):
		return false
	var u := UrbanLanes.along(line, car.x, car.y)
	var n := UrbanLanes.next_junction(line, u, dir)
	var step := int(dir)
	var past := 22.5 if line.x == 1 else 25.0
	while absf(UrbanLanes.junction_u(line, n) + dir * past - u) < NEAREST:
		n += step
	var at := UrbanLanes.junction_u(line, n) + dir * past
	if absf(at - u) > FURTHEST or not UrbanLanes.is_junction(line, n):
		return false
	var beyond := n if dir > 0.0 else n - 1
	if not UrbanLanes.exists(line, beyond) or not UrbanLanes.open_between(line, u, at + dir * 60.0):
		return false
	var s := UrbanLanes.street_of(line, beyond)
	var cross := UrbanLanes.crossing(line, n)
	var here := UrbanLanes.crossing_u(line)
	if s.half > 16.0 or UrbanPlan.is_circus(cross.y if line.x == 1 else line.y, line.y if line.x == 1 else cross.y):
		return false
	# Both arms of the junction before it have to be open for a whole block.
	for arm: float in [-1.0, 1.0]:
		var most := UrbanPlan.PITCH_Z if line.x == 1 else UrbanPlan.PITCH_X
		if UrbanLanes.open_run(cross, here, arm, most) < most:
			return false
	var middle := UrbanPlan.world_of(UrbanLanes.point(line, at))
	if Route.near_outpost(middle.x, middle.y, 60.0) or Rails.near_depot(middle.x, middle.y, 50.0) or ctx.in_view(middle.x, middle.y, 16.0):
		return false
	var avenue := line.x == 1
	# Across is measured to the right of the heading: south for an avenue.
	var heading := UrbanLanes.heading_of(line, 1.0)
	# The gap is where the street's own clear lane runs just beyond it, so that
	# the way through leads on and not into the back of a jam.
	var lane := clampf(UrbanLanes.lane_v(line, at + dir * 12.0), -8.5, 8.5) if avenue else clampf(UrbanLanes.lane_v(line, at + dir * 12.0), -4.5, 4.5)
	var gate_at := -lane if avenue else lane
	raised += 1
	var corners := []
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			corners.append(UrbanPlan.world_of(UrbanLanes.point(line, UrbanLanes.junction_u(line, n) + a * ((UrbanPlan.CROSS_HALF if avenue else UrbanPlan.AVE_HALF) - 1.5), b * (s.half - 1.6))))
	blocks.raise({
		"key": "block%d" % raised, "x": middle.x, "z": middle.y, "heading": heading, "half_road": s.half, "front": s.half,
		"gate": 7.0 if avenue else 6.5, "gate_at": gate_at, "row": dir, "corners": corners,
	}, ctx)
	_marker = ctx.warn_of_place("roadblock", MARKER_SECONDS, middle.x, middle.y)
	_crew.clear()
	var before := UrbanLanes.junction_u(line, n) - dir * ((UrbanPlan.CROSS_HALF if avenue else UrbanPlan.AVE_HALF) + 11.0)
	for side: float in [1.0, -1.0]:
		for back in 3:
			var door := _door(line, before - dir * 6.4 * float(back), side, ctx)
			if not door.is_empty():
				_crew.append(door)
				break
	var gate_v := lane
	_gun = {}
	if ctx.time >= GUNS_FROM:
		var stand := UrbanPlan.world_of(UrbanLanes.point(line, at + dir * GUN_BACK, gate_v))
		_gun = {"x": stand.x, "z": stand.y, "heading": UrbanLanes.heading_of(line, -dir)}
	# The toll chest, behind the gap.
	var chest := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		chest.append(UrbanPlan.world_of(UrbanLanes.point(line, at + dir * 7.5, gate_v)) + Vector2(sin(a), cos(a)) * (1.0 if i % 2 == 0 else 1.9))
	ctx.main._on_spawn_cache(chest)
	if randf() < 0.25:
		var crate := UrbanPlan.world_of(UrbanLanes.point(line, at + dir * 11.0, gate_v))
		ctx.combat.place_pickup("repair", crate.x, crate.y, 1.0)
	return true


func _man_block(ctx: BiomeContext) -> void:
	if blocks.posts.is_empty():
		_crew.clear()
		_gun = {}
		return
	var post := blocks.posts[0]
	var off := ctx.distance_to_car(post.x, post.z)
	if _marker != null:
		_marker.distance = off
		if _marker.countdown <= 0.0:
			_marker = null
	if not _gun.is_empty() and off < 175.0:
		if not ctx.in_view(_gun["x"], _gun["z"], 6.0) and longshot.post(_gun["x"], _gun["z"], _gun["heading"], ctx) != null:
			pass
		_gun = {}
	if _crew.is_empty():
		return
	var heavy := ctx.time >= HEAVY_FROM
	for i in range(_crew.size() - 1, -1, -1):
		var door := _crew[i]
		if ctx.distance_to_car(door["x"], door["z"]) > CREW_AT:
			continue
		_crew.remove_at(i)
		door["kinds"] = [UrbanTollmen.CAB, UrbanTollmen.COURIER, UrbanTollmen.COURIER] if heavy else [UrbanTollmen.COURIER]
		door["count"] = 3
		door["seconds"] = CREW_SECONDS
		if doors.arm(door, ctx) != null:
			armed += 1


# A roller shutter as wide as a shopfront, with the Tollmen's stripes on it.
static func door_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(5.2, 2.9, 0.14), Vector3(0.0, 1.45, 0.0), Color(0.5, 0.51, 0.54))
	for n in 7:
		kit.box(Vector3(5.1, 0.07, 0.2), Vector3(0.0, 0.3 + 0.4 * float(n), 0.0), Color(0.34, 0.35, 0.38))
	kit.box(Vector3(5.0, 0.7, 0.24), Vector3(0.0, 1.5, 0.0), UrbanProps.HAZARD)
	for n in 6:
		kit.box(Vector3(0.34, 0.72, 0.26), Vector3(-2.1 + 0.84 * float(n), 1.5, 0.0), UrbanProps.INK, Vector3(0.0, 0.0, 0.5))
	return kit.build()
