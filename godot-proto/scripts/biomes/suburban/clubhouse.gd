class_name SuburbClubhouse
extends BiomeCreature

# The Clubhouse: the committee's motorhome. It comes at the car down its own
# street, and 70 m off slews across the carriageway and stops broadside, kerb
# to kerb, with six Paperboys coming out of its side door. Broadside it shows
# its thin side and stands still in a street that holds smoke: that is the
# moment to kill it. Then it turns and chases, by road.

const KIND := "clubhouse"
const BLOCK_AT := 70.0
const BLOCK_SECONDS := 8.0
const PASSED := 20.0
const REST_BETWEEN := 14.0
const RIDERS := 6
const RIDER_EVERY := 0.5
const JINGLE_FROM := 720.0

const COME := 0
const SLEW := 1
const HOLD := 2
const CHASE := 3

var _bodies: SimMath.InstanceBatch
var _arrivals: Array[Array] = [] # [kind, x, z, heading], for update(): nothing may be spawned from steer()


func _init() -> void:
	id = KIND
	title = "The Clubhouse"
	like = "rig"
	mechanical = true
	gibs = "rig"
	stats = {
		"hp": 1000.0, "speed": 14.5, "accel": 7.0, "turn": 1.15, "scrap": 50.0, "half_length": 6.2, "height": 4.2,
		"front_armor": 40.0, "side_armor": 10.0, "recycles": false,
	}
	glows = [
		[Vector3(0.0, 4.3, 3.4), SuburbWatch.AMBER, 1.3], [Vector3(1.4, 2.6, 0.5), Color(1.0, 0.8, 0.45), 1.0],
		[Vector3(-1.4, 2.6, 0.5), Color(1.0, 0.8, 0.45), 1.0], [Vector3(0.0, 1.8, -6.0), Color(1.0, 0.4, 0.1), 1.0],
	]


func build(_ctx: BiomeContext) -> void:
	_bodies = add_batch(_model(), 4)


func enter(_ctx: BiomeContext) -> void:
	_arrivals.clear()


func update(_dt: float, ctx: BiomeContext) -> void:
	for a in _arrivals:
		ctx.spawn(a[0], a[1], a[2], a[3])
	_arrivals.clear()


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	e.mon_state = COME
	e.data = {"riders": 0, "next": 0.0, "slew": 1.0 if randf() < 0.5 else -1.0, "across": 0.0}
	if ctx.time >= JINGLE_FROM:
		var fx := sin(e.heading)
		var fz := cos(e.heading)
		_arrivals.append(["jingle", e.x - fx * 13.0, e.z - fz * 13.0, e.heading])


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var dx := car.x - e.x
	var dz := car.z - e.z
	var dist := sqrt(dx * dx + dz * dz) + 0.001
	var state: Dictionary = e.data
	e.mon_cooldown -= dt
	e.mon_timer -= dt
	match e.mon_state:
		COME, CHASE:
			var road := _road_heading(e)
			# In front of the car, on its road, and closing: block it.
			if (
				e.mon_cooldown <= 0.0 and dist < BLOCK_AT and dist > 26.0 and is_finite(road)
				and (car.vx * -dx + car.vz * -dz) / dist > 6.0
				and absf(dx * cos(road) - dz * sin(road)) < 12.0
			):
				e.mon_state = SLEW
				e.mon_timer = 1.6
				state["across"] = road + PI * 0.5 * float(state["slew"])
				ctx.audio.screech(1.0, 1.0, ctx.loudness(e.x, e.z))
				return
			var at := SuburbPlan.local(e.x, e.z)
			var to := SuburbPlan.local(car.x + car.vx * 0.5, car.z + car.vz * 0.5)
			var via := SuburbStreets.steer_point(at, to) if SuburbPlan.in_grid(at.x) else to
			var spot := SuburbPlan.world(via.x, via.y)
			# Brakes for the junction it is about to turn at.
			var near_turn := via != to and at.distance_to(via) < 22.0
			ctx.drive_toward(e, spot.x, spot.y, 0.55 if near_turn else 1.0)
		SLEW:
			var err := SimMath.wrap_angle(float(state["across"]) - e.heading)
			e.heading += clampf(err, -2.4 * dt, 2.4 * dt)
			var drag := exp(-1.9 * dt)
			e.vx *= drag
			e.vz *= drag
			if ctx.in_view(e.x, e.z) and randf() < dt * 20.0:
				ctx.dust(e.x, e.z, 3.0, 1, 1.5)
			if absf(err) < 0.06 or e.mon_timer <= 0.0:
				e.mon_state = HOLD
				e.mon_timer = BLOCK_SECONDS
				state["riders"] = RIDERS
				state["next"] = 0.2
		HOLD:
			var stop := exp(-6.0 * dt)
			e.vx *= stop
			e.vz *= stop
			if int(state["riders"]) > 0:
				state["next"] = float(state["next"]) - dt
				if float(state["next"]) <= 0.0:
					state["next"] = RIDER_EVERY
					state["riders"] = int(state["riders"]) - 1
					# Out of whichever side faces the car.
					var side := 1.0 if dx * cos(e.heading) - dz * sin(e.heading) > 0.0 else -1.0
					var px := e.x + cos(e.heading) * side * 3.6
					var pz := e.z - sin(e.heading) * side * 3.6
					_arrivals.append(["paperboy", px, pz, atan2(dx, dz)])
			var passed := dist > PASSED and (car.vx * dx + car.vz * dz) > 0.0 and e.mon_timer < BLOCK_SECONDS - 1.5
			if e.mon_timer <= 0.0 or passed:
				e.mon_state = CHASE
				e.mon_cooldown = REST_BETWEEN
				state["slew"] = -float(state["slew"])


# The heading of the road it is on, or NAN when it is not on one.
static func _road_heading(e: EnemySystem.Enemy) -> float:
	var at := SuburbPlan.local(e.x, e.z)
	if at.x < SuburbPlan.HIGHWAY_FROM or at.x > SuburbPlan.GRID_TO + 200.0:
		return NAN
	if not SuburbPlan.in_grid(at.x):
		return PI * 0.5 if absf(at.y - SuburbPlan.path_bz(at.x)) < 14.0 else NAN
	var off := SuburbStreets.off_roads(at.x, at.y)
	if minf(off.x, off.y) > SuburbStreets.ON_ROAD:
		return NAN
	return PI * 0.5 if off.x <= off.y else 0.0


func draw_one(e: EnemySystem.Enemy, _time_s: float, ctx: BiomeContext) -> void:
	_bodies.push(e.x, ctx.ground(e.x, e.z), e.z, e.heading)


static func _model() -> ArrayMesh:
	var kit := ModelKit.new()
	for z: float in [4.2, -2.6, -4.2]:
		SuburbWatch._wheels(kit, 1.3, z, 1.2, 0.5)
	kit \
		.box(Vector3(2.8, 0.7, 12.0), Vector3(0.0, 1.0, 0.0), SuburbWatch.TRIM) \
		.box(Vector3(2.8, 2.4, 10.6), Vector3(0.0, 2.5, -0.6), SuburbWatch.WHITE) \
		.box(Vector3(2.86, 0.4, 10.2), Vector3(0.0, 1.9, -0.6), SuburbWatch.YELLOW) \
		.box(Vector3(2.88, 0.2, 10.2), Vector3(0.0, 2.25, -0.6), SuburbWatch.ORANGE) \
		.box(Vector3(2.6, 1.2, 1.3), Vector3(0.0, 1.9, 5.2), SuburbWatch.WHITE) \
		.box(Vector3(2.5, 1.0, 0.2), Vector3(0.0, 2.9, 4.78), Palette.GLASS, Vector3(-0.25, 0.0, 0.0)) \
		.box(Vector3(2.7, 0.12, 10.0), Vector3(0.0, 3.76, -0.7), Color(0.8, 0.8, 0.76)) \
		.box(Vector3(1.2, 0.3, 1.2), Vector3(0.0, 3.95, -1.6), SuburbWatch.TRIM) \
		.box(Vector3(1.0, 0.3, 1.0), Vector3(0.3, 3.95, -3.9), SuburbWatch.STEEL) \
		.cylinder(1.5, 0.3, 0.35, 10, Vector3(-0.5, 4.5, 1.6), SuburbWatch.WHITE, Vector3(0.6, 0.4, 0.0)) \
		.cylinder(0.12, 0.12, 0.8, 5, Vector3(-0.5, 4.1, 1.5), SuburbWatch.TRIM) \
		.box(Vector3(0.7, 0.2, 0.4), Vector3(0.0, 3.92, 3.4), SuburbWatch.TRIM) \
		.box(Vector3(0.6, 0.3, 0.3), Vector3(0.0, 4.14, 3.4), SuburbWatch.AMBER) \
		.box(Vector3(1.3, 0.1, 4.4), Vector3(1.95, 3.35, -0.6), SuburbWatch.ORANGE, Vector3(0.0, 0.0, -0.32)) \
		.box(Vector3(0.08, 1.9, 0.9), Vector3(1.44, 2.1, 1.9), PANEL_DOOR) \
		.box(Vector3(0.08, 0.8, 1.5), Vector3(-1.44, 2.9, -2.2), Palette.GLASS) \
		.box(Vector3(0.08, 0.8, 1.5), Vector3(1.44, 2.9, -3.6), Palette.GLASS) \
		.box(Vector3(1.6, 0.16, 0.9), Vector3(0.0, 1.0, -6.3), SuburbWatch.TRIM) \
		.cylinder(0.8, 0.5, 0.5, 8, Vector3(0.0, 1.4, -6.3), Color(0.55, 0.12, 0.1)) \
		.box(Vector3(2.9, 0.9, 0.2), Vector3(0.0, 1.1, 6.0), SuburbWatch.STEEL)
	SuburbWatch._chevrons(kit, 1.1, 6.12, 2.8, 0.7)
	SuburbWatch._chevrons(kit, 2.6, -5.92, 2.4, 1.0)
	return kit.build()


const PANEL_DOOR := Color(0.35, 0.22, 0.14)
