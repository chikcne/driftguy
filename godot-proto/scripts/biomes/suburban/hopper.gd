class_name SuburbHopper
extends BiomeCreature

# The Hedgehopper: a stripped ride-on mower that keeps pace with the car
# through the back gardens and comes out of a gap between two houses into its
# side, unless the gap has been shut with smoke. Brief: section 4.
#
#   SHADOW --a door it can make in time--> SET --the car is TELL short--> TELL
#     ^  (balks at a smoked door and takes the next)                       |
#     |                                                                    v
#   STALL (hit the far houses) / ACROSS <--------- past the car --------- LUNGE
#
# A door (SuburbPlan.doors) is an open gap or a bare lot in the house row
# beside the car's street, or a block's alley when the car is on an avenue.
# It always lunges square to the road, so the only question is when: it goes
# when the car, holding its speed, will be level as it gets there.

const KIND := "hedgehopper"
const SHADOW := 0
const SET := 1
const TELL := 2
const LUNGE := 3
const ACROSS := 4
const STALL := 5

const BAND := 27.0 # metres from the block's street edge to the line it runs, behind the sheds
const START := 21.0 # and to where it waits, at the garden end of a door
const PICK_EVERY := 0.4
const TELL_SECONDS := 0.8
const LUNGE_SPEED := 28.0
const LEAD_SECONDS := 2.6 # how far ahead of the car it runs, in the car's own seconds
const LEAD_MIN := 28.0
const LEAD_MAX := 80.0
const SMOKED := 0.35
const DOOR_SHUT := 6.0
const REST := 5.0
const STALLED := 1.2
const LOST_BEHIND := 60.0
const SHOVE := 8.0
const SHADOW_BOOST := 1.38 # it keeps up with a car faster than it is

var _bodies: SimMath.InstanceBatch
var _bars: SimMath.InstanceBatch
var balked := 0 # this round, for the shots tool and the census
var lunges := 0
var hits := 0


# What one is up to.
class Run:
	extends RefCounted
	var side := 1.0 # the side of the car's road it is on: +1 north, or east
	var pick := 0.0
	var on_avenue := false
	var door := Vector2.INF # the middle of the road off the door, (bx, bz)
	var heading := 0.0 # the way it will come out
	var shut := {} # doors it has balked at: key -> the time they open again
	var forced := false # coming through smoke for want of another door
	var crossed := 0.0


func _init() -> void:
	id = KIND
	title = "Hedgehopper"
	like = "camel"
	mechanical = true
	gibs = "bike"
	stats = {
		"hp": 42.0, "speed": 26.0, "accel": 18.0, "turn": 2.8, "grip": 3.4, "damage": 12.0, "scrap": 5.0,
		"radius": 1.2, "half_length": 1.1, "half_width": 0.9, "height": 1.4, "mass": 0.5, "recycles": false,
	}
	glows = [[Vector3(0.0, 0.9, 1.2), Color(1.0, 0.95, 0.7), 1.3]]


static func register_icon() -> void:
	ThreatArt.register("hopper", func(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
		ci.draw_rect(Rect2(c + Vector2(-0.9, -0.5) * r, Vector2(0.42, 1.1) * r), colour)
		ci.draw_rect(Rect2(c + Vector2(0.48, -0.5) * r, Vector2(0.42, 1.1) * r), colour)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, 0.8) * r, c + Vector2(-0.38, 0.05) * r, c + Vector2(0.38, 0.05) * r]), colour)
		ci.draw_rect(Rect2(c + Vector2(-0.14, -0.7) * r, Vector2(0.28, 0.8) * r), colour))


func build(_ctx: BiomeContext) -> void:
	_bodies = add_batch(_model(), 8)
	_bars = add_batch(_bar_model(), 8)


func enter(_ctx: BiomeContext) -> void:
	balked = 0
	lunges = 0
	hits = 0


# Where one goes in: the gardens beside the car's road, ahead of it. Null
# when the car is not among houses.
static func place(ctx: BiomeContext) -> Variant:
	var car := SuburbPlan.local(ctx.car.x, ctx.car.z)
	if not SuburbPlan.in_grid(car.x) or car.x > SuburbPlan.GRID_TO:
		return null
	var off := SuburbStreets.off_roads(car.x, car.y)
	if minf(off.x, off.y) > 14.0:
		return null
	var side := 1.0 if randf() < 0.5 else -1.0
	var at := Vector2.ZERO
	if off.x <= off.y:
		var dir := 1.0 if ctx.car.vx >= 0.0 else -1.0
		at = Vector2(car.x + dir * 105.0, float(SuburbStreets.nearest_street(car.y)) * SuburbPlan.BLOCK_Z + side * (SuburbPlan.EDGE + BAND))
	else:
		var dir := 1.0 if ctx.car.vz >= 0.0 else -1.0
		at = Vector2(SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(car.x)) + side * (SuburbPlan.EDGE + BAND), car.y + dir * 90.0)
	var spot := SuburbPlan.world(at.x, at.y)
	if SimMath.view_active and ctx.in_view(spot.x, spot.y, 4.0):
		return null
	return Vector3(spot.x, spot.y, atan2(ctx.car.vx, ctx.car.vz))


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var run := Run.new()
	e.data = run
	e.mon_state = SHADOW
	e.mon_cooldown = 1.0
	var at := SuburbPlan.local(e.x, e.z)
	var car := SuburbPlan.local(ctx.car.x, ctx.car.z)
	run.side = 1.0 if at.y >= car.y else -1.0


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var run: Run = e.data
	var car := ctx.car
	var at := SuburbPlan.local(e.x, e.z)
	var to := SuburbPlan.local(car.x, car.z)
	e.mon_phase += dt * 30.0
	e.mon_cooldown -= dt
	if not SuburbPlan.in_grid(to.x):
		# No gardens to run through: it gives up once out of sight.
		if not ctx.in_view(e.x, e.z):
			ctx.dismiss(e)
		else:
			ctx.drive_toward(e, e.x - (car.x - e.x), e.z - (car.z - e.z))
		return
	match e.mon_state:
		SHADOW:
			_shadow(e, run, at, to, dt, ctx)
		SET:
			_wait(e, run, at, to, dt, ctx)
		TELL:
			e.mon_timer -= dt
			var stop := exp(-9.0 * dt)
			e.vx *= stop
			e.vz *= stop
			e.heading += clampf(SimMath.wrap_angle(run.heading - e.heading), -7.0 * dt, 7.0 * dt)
			if randf() < dt * 14.0:
				ctx.dust(e.x + sin(run.heading) * 7.0, e.z + cos(run.heading) * 7.0, 1.6, 1, 2.0)
			if e.mon_timer <= 0.0:
				e.mon_state = LUNGE
				e.mon_timer = 1.7
				lunges += 1
				e.heading = run.heading
				ctx.audio.reverse_dash()
		LUNGE:
			_lunge(e, run, at, to, dt, ctx)
		ACROSS:
			_across(e, run, at, dt, ctx)
		STALL:
			e.mon_timer -= dt
			var stop := exp(-5.0 * dt)
			e.vx *= stop
			e.vz *= stop
			if e.mon_timer <= 0.0:
				_back_to_shadow(e, run, at, to)


# Which way the car is going along the road it is on, and where that is:
# x and z of the road's centre line at the car, and the travel sign.
func _shadow(e: EnemySystem.Enemy, run: Run, at: Vector2, to: Vector2, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var off := SuburbStreets.off_roads(to.x, to.y)
	run.on_avenue = off.y < off.x and absf(car.vz) > absf(car.vx) * 0.8
	var speed := sqrt(car.vx * car.vx + car.vz * car.vz)
	var lead := clampf(speed * LEAD_SECONDS, LEAD_MIN, LEAD_MAX)
	var goal := Vector2.ZERO
	var behind := 0.0
	if run.on_avenue:
		var dir := 1.0 if car.vz >= 0.0 else -1.0
		var avenue := SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(to.x))
		goal = Vector2(avenue + run.side * (SuburbPlan.EDGE + BAND), to.y + dir * lead)
		behind = (to.y - at.y) * dir
	else:
		var dir := 1.0 if car.vx >= 0.0 else -1.0
		var street := float(SuburbStreets.nearest_street(to.y)) * SuburbPlan.BLOCK_Z
		goal = Vector2(to.x + dir * lead, street + run.side * (SuburbPlan.EDGE + BAND))
		behind = (to.x - at.x) * dir
	# Left behind, or on the wrong side of the street: put back ahead, unseen.
	if behind > LOST_BEHIND or at.distance_to(to) > 170.0:
		if not ctx.in_view(e.x, e.z, 4.0):
			var place_at: Variant = place(ctx)
			if place_at is Vector3:
				e.x = place_at.x
				e.z = place_at.y
				e.heading = place_at.z
				e.vx = car.vx
				e.vz = car.vz
				run.side = signf((SuburbPlan.local(e.x, e.z) - to).dot(Vector2(1.0, 0.0) if run.on_avenue else Vector2(0.0, 1.0)))
				return
	var spot := SuburbPlan.world(goal.x, goal.y)
	var short := at.distance_to(goal)
	ctx.drive_toward(e, spot.x, spot.y, SHADOW_BOOST if short > 10.0 else 1.0)
	if randf() < dt * 11.0 and speed > 6.0:
		ctx.dust(e.x, e.z, 0.7, 1, 4.5) # the plume that follows it behind the roofs
	run.pick -= dt
	if run.pick <= 0.0 and e.mon_cooldown <= 0.0 and speed > 9.0 and off[1 if run.on_avenue else 0] < 14.0:
		run.pick = PICK_EVERY
		_pick(e, run, at, to, speed, ctx)


# Seconds it needs from here to be through a door and over the road.
func _seconds_through(at: Vector2, start: Vector2) -> float:
	return at.distance_to(start) / (24.0 * SHADOW_BOOST) + 0.25 + TELL_SECONDS + _crossing()


static func _crossing() -> float:
	return (START + SuburbPlan.EDGE) / LUNGE_SPEED + 0.12


func _pick(e: EnemySystem.Enemy, run: Run, at: Vector2, to: Vector2, speed: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var found: Array[Vector3] = [] # door's road point, and metres ahead of the car
	if run.on_avenue:
		var dir := 1.0 if car.vz >= 0.0 else -1.0
		var a := SuburbStreets.nearest_avenue(to.x)
		var i := a if run.side > 0.0 else a - 1
		var here := int(floor(to.y / SuburbPlan.BLOCK_Z))
		for n in 3:
			var j := here + int(dir) * n
			var z := float(j) * SuburbPlan.BLOCK_Z + SuburbPlan.EDGE + SuburbPlan.ALLEY_V
			if (z - to.y) * dir > 10.0 and SuburbPlan.has_block(i):
				found.append(Vector3(SuburbPlan.avenue_bx(a), z, (z - to.y) * dir))
	else:
		var dir := 1.0 if car.vx >= 0.0 else -1.0
		var street := SuburbStreets.nearest_street(to.y)
		var far := to.x + dir * 130.0
		for door in SuburbPlan.doors(street, int(run.side), minf(to.x, far), maxf(to.x, far)):
			found.append(Vector3(door.x, float(street) * SuburbPlan.BLOCK_Z, (door.x - to.x) * dir))
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	var smoked := Vector3.INF
	for door in found:
		var start := _start_of(run, Vector2(door.x, door.y))
		if door.z / speed < _seconds_through(at, start):
			continue
		var key := "%d:%d" % [int(door.x), int(door.y)]
		if float(run.shut.get(key, 0.0)) > ctx.time:
			smoked = door if smoked.z == INF else smoked
			continue
		if _is_smoked(run, Vector2(door.x, door.y), ctx):
			run.shut[key] = ctx.time + DOOR_SHUT
			balked += 1
			smoked = door if smoked.z == INF else smoked
			continue
		_take(e, run, Vector2(door.x, door.y), false)
		return
	# Every door in reach is smoked: through the smoke, then.
	if smoked.z < INF and smoked.z <= 90.0 and found.size() <= 2:
		_take(e, run, Vector2(smoked.x, smoked.y), true)


func _take(e: EnemySystem.Enemy, run: Run, door: Vector2, forced: bool) -> void:
	run.door = door
	run.forced = forced
	run.heading = (-PI * 0.5 * run.side) if run.on_avenue else (PI if run.side > 0.0 else 0.0)
	e.mon_state = SET
	e.mon_timer = 6.0


func _start_of(run: Run, door: Vector2) -> Vector2:
	var back := SuburbPlan.EDGE + START
	return door + (Vector2(run.side * back, 0.0) if run.on_avenue else Vector2(0.0, run.side * back))


# Smoke at the door's mouth and in the middle of it.
func _is_smoked(run: Run, door: Vector2, ctx: BiomeContext) -> bool:
	for depth: float in [2.5, 8.0, 13.0]:
		var out := SuburbPlan.EDGE + depth
		var p := door + (Vector2(run.side * out, 0.0) if run.on_avenue else Vector2(0.0, run.side * out))
		var w := SuburbPlan.world(p.x, p.y)
		if ctx.smoke.sample_density(w.x, w.y) >= SMOKED:
			return true
	return false


func _wait(e: EnemySystem.Enemy, run: Run, at: Vector2, to: Vector2, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	e.mon_timer -= dt
	var start := _start_of(run, run.door)
	var short := at.distance_to(start)
	var spot := SuburbPlan.world(start.x, start.y)
	if short > 2.2:
		ctx.drive_toward(e, spot.x, spot.y, SHADOW_BOOST if short > 14.0 else 0.75)
	else:
		var stop := exp(-8.0 * dt)
		e.vx = e.vx * stop + (spot.x - e.x) * 2.0 * dt
		e.vz = e.vz * stop + (spot.y - e.z) * 2.0 * dt
		e.heading += clampf(SimMath.wrap_angle(run.heading - e.heading), -6.0 * dt, 6.0 * dt)
	# How long until the car is level with the door, as it is going now.
	var gap := (run.door.y - to.y) if run.on_avenue else (run.door.x - to.x)
	var pace := car.vz if run.on_avenue else car.vx
	var eta := gap / pace if absf(pace) > 5.0 else INF
	if eta < -0.1 or e.mon_timer <= 0.0 or absf(gap) > 150.0:
		e.mon_state = SHADOW # it went another way, or past
		e.mon_cooldown = 0.6
		return
	if not run.forced and eta < 3.0 and _is_smoked(run, run.door, ctx):
		run.shut["%d:%d" % [int(run.door.x), int(run.door.y)]] = ctx.time + DOOR_SHUT
		balked += 1
		e.mon_state = SHADOW
		return
	if short < 5.0 and eta <= TELL_SECONDS + _crossing():
		if eta < _crossing() + 0.3:
			e.mon_state = SHADOW # too late to be fair about it
			e.mon_cooldown = 0.4
			return
		e.mon_state = TELL
		e.mon_timer = TELL_SECONDS
		if ctx.in_view(e.x, e.z, 20.0):
			ctx.audio.bomber_prime(ctx.loudness(e.x, e.z))


func _lunge(e: EnemySystem.Enemy, run: Run, at: Vector2, to: Vector2, dt: float, ctx: BiomeContext) -> void:
	e.mon_timer -= dt
	var fx := sin(run.heading)
	var fz := cos(run.heading)
	# Once over the kerb it can still lean toward the car, a little.
	var out := absf((at.x - run.door.x) if run.on_avenue else (at.y - run.door.y))
	var past := ((at.x - to.x) * fx + (at.y - to.y) * fz) > 1.5
	var heading := run.heading
	if out < SuburbPlan.EDGE + 3.0 and not past:
		var want := SimMath.wrap_angle(atan2(to.x + ctx.car.vx * 0.12 - at.x, to.y + ctx.car.vz * 0.12 - at.y) - run.heading)
		heading += clampf(want, -0.34, 0.34)
	var blind := e.blind * sin(e.sway_phase) * 0.5
	e.heading += clampf(SimMath.wrap_angle(heading + blind - e.heading), -5.0 * dt, 5.0 * dt)
	var speed := LUNGE_SPEED * (0.75 if e.blind > 0.5 else 1.0)
	e.vx = SimMath.damp(e.vx, sin(e.heading) * speed, 11.0, dt)
	e.vz = SimMath.damp(e.vz, cos(e.heading) * speed, 11.0, dt)
	if randf() < dt * 25.0:
		ctx.dust(e.x, e.z, 0.8, 1, 2.0)
	if past or e.mon_timer <= 0.0:
		e.mon_state = ACROSS
		e.mon_timer = 1.4
		run.crossed = 0.0


# Past the car and over the far kerb: into the houses there, as like as not.
func _across(e: EnemySystem.Enemy, run: Run, at: Vector2, dt: float, ctx: BiomeContext) -> void:
	e.mon_timer -= dt
	run.crossed += dt
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	var over := ((run.door.x - at.x) if run.on_avenue else (run.door.y - at.y)) * run.side
	if over > SuburbPlan.EDGE + 2.0 and run.crossed > 0.1 and speed < 9.0:
		ctx.hurt_enemy(e, e.max_hp * 0.5)
		ctx.dust(e.x, e.z, 1.4, 6, 3.0)
		ctx.audio.crunch(0.7, ctx.loudness(e.x, e.z))
		e.mon_state = STALL
		e.mon_timer = STALLED
		return
	var drag := exp(-0.5 * dt)
	e.vx *= drag
	e.vz *= drag
	if e.mon_timer <= 0.0 or over > SuburbPlan.EDGE + BAND - 4.0:
		_back_to_shadow(e, run, at, SuburbPlan.local(ctx.car.x, ctx.car.z))


func _back_to_shadow(e: EnemySystem.Enemy, run: Run, at: Vector2, to: Vector2) -> void:
	e.mon_state = SHADOW
	e.mon_cooldown = REST
	var off := (at.x - to.x) if run.on_avenue else (at.y - to.y)
	run.side = 1.0 if off >= 0.0 else -1.0
	run.door = Vector2.INF


# It has run into the car: shoved sideways, toward the houses behind it.
func hit_car(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if e.mon_state != LUNGE and e.mon_state != ACROSS:
		return
	hits += 1
	var run: Run = e.data
	ctx.shove_car(sin(run.heading), cos(run.heading), SHOVE, 0.6)
	e.mon_state = ACROSS
	e.mon_timer = 0.6


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var y := ctx.ground(e.x, e.z)
	var shake := sin(time_s * 60.0) * 0.05 if e.mon_state == TELL else 0.0
	_bodies.push(e.x, y + absf(sin(e.mon_phase * 0.5)) * 0.06, e.z, e.heading, 0.03 * sin(e.mon_phase * 0.4), shake)
	_bars.push(e.x + sin(e.heading + PI * 0.5) * sin(time_s * 50.0) * 0.06, y, e.z, e.heading)
	if e.mon_state != TELL:
		return
	# Chevrons across the lawn from the gap to the kerb.
	var run: Run = e.data
	var from := SuburbPlan.world(run.door.x, run.door.y)
	var back := SuburbPlan.EDGE + 15.0
	var fx := sin(run.heading)
	var fz := cos(run.heading)
	ctx.mark_lane(from.x - fx * back, from.y - fz * back, run.heading, back - 1.0, 3.2, SimMath.saturate(e.mon_timer / TELL_SECONDS), SuburbWatch.AMBER)


static func _model() -> ArrayMesh:
	var kit := ModelKit.new()
	SuburbWatch._wheels(kit, 0.5, 0.75, 0.46, 0.24)
	SuburbWatch._wheels(kit, 0.58, -0.6, 0.8, 0.34)
	return kit \
		.box(Vector3(0.6, 0.34, 1.9), Vector3(0.0, 0.52, 0.0), Color(0.78, 0.16, 0.1)) \
		.box(Vector3(0.66, 0.4, 0.8), Vector3(0.0, 0.78, 0.6), Color(0.86, 0.2, 0.12)) \
		.box(Vector3(0.36, 0.2, 0.1), Vector3(0.0, 0.84, 1.04), Color(1.0, 0.96, 0.7)) \
		.cylinder(0.14, 0.14, 0.7, 5, Vector3(0.3, 1.05, 0.4), SuburbWatch.STEEL) \
		.box(Vector3(0.5, 0.1, 0.5), Vector3(0.0, 0.8, -0.35), SuburbWatch.TRIM) \
		.box(Vector3(0.44, 0.55, 0.3), Vector3(0.0, 1.12, -0.35), SuburbWatch.YELLOW) \
		.blob(0.22, Vector3(0.0, 1.52, -0.32), SuburbWatch.ORANGE, Vector3.ONE, 0.04) \
		.box(Vector3(0.52, 0.14, 0.16), Vector3(0.0, 1.52, -0.32), SuburbWatch.TRIM) \
		.build()


# The hedge-trimmer bars, a metre out of each side at axle height.
static func _bar_model() -> ArrayMesh:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(1.05, 0.07, 0.16), Vector3(side * 1.05, 0.42, 0.25), SuburbWatch.WHITE)
		for n in 4:
			kit.box(Vector3(0.08, 0.05, 0.36), Vector3(side * (0.65 + 0.26 * float(n)), 0.44, 0.25), SuburbWatch.STEEL)
	return kit.build()
