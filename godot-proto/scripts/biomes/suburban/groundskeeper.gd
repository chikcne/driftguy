class_name Groundskeeper
extends BiomeCreature

# The Groundskeeper, the Suburban zone's nemesis (design/biomes/suburban.md,
# section 5): a street-wide gang mower that keeps to the roads. Its deck cuts
# whatever it meets, its hood eats the smoke laid in front of it, and nothing
# hurts it from the front or the sides. What it cannot cut is cars: three
# wrecks under the deck within twelve seconds of each other jam it, the cowl
# over its engine lifts, and for eight seconds it can be hurt from behind.
#
#   ARRIVE --the hour--> HUNT --the car is behind it--> TURN (three-point) --> HUNT
#   HUNT, TURN --third bite--> CHOKE --1 s of horn--> JAM --8 s--> HUNT
#   any --the car is at an open outpost's gate--> LEAVE --off screen--> gone
#
# The enemy in the pool is its ENGINE, not the whole machine: a body of
# COWL_RADIUS at the back, so smoke, guns and rockets all have to reach that
# spot. The hull and the deck in front of it are this file's own: boxes
# measured forward from the engine, tested against the car, the raiders and
# the loose wrecks. It is carried along its road (it has no velocity of its
# own), because the native code takes a share of an enemy's health for
# meeting scenery at speed.
#
# Each copy adds a way of hunting (the tables below, by role): the first
# comes down the car's own street, the second for the junction the car is
# about to reach, the third for the far end of the stretch it is in.

const KIND := "suburban_groundskeeper"
const TITLE := "The Groundskeeper"

const ARRIVE := 0
const HUNT := 1
const TURN := 2
const CHOKE := 3
const JAM := 4
const LEAVE := 5

const HEALTH := 110000.0 # a car with every upgrade does about 20,000 in one clean jam, a typical one a hundred
const HEALTH_STEP := 1.35
const HEALTH_MOST := 600000.0
const ROLES := 3
const SPEED: Array[float] = [27.0, 29.0, 29.0]
const BALES: Array[int] = [1, 3, 1]
const INTAKE_REACH: Array[float] = [22.0, 22.0, 30.0]
const INTAKE_PULL: Array[float] = [6.0, 6.0, 9.0]
const JAM_SECONDS: Array[float] = [8.0, 8.0, 6.0]
const SPEED_STEP := 1.05 # each time round the roles
const SPEED_MOST := 32.0

const ENGINE_OPEN := 1.0 # the share of damage it takes with the cowl up
const ENGINE_SHUT := 0.15

# The machine, in metres forward of the engine.
const TAIL := -1.6
const DECK_FROM := 7.0
const DECK_TO := 10.2
const MIDDLE := 4.4 # what it turns about
const HULL_HALF := 2.1
const REEL_HALF := 4.2 # the centre reel, with the wings up
const WINGS_HALF := 6.8 # with them down
const COWL_RADIUS := 2.2
const CAR_HALF := 0.95

const CORNER_SPEED := 11.0
const ACCEL := 9.0
const BRAKE := 26.0
const TURN_RATE := 1.5
const ABOUT_SECONDS := 4.5 # a half turn, in three points
const ABOUT_FROM := 2.0 # radians off its road before it takes the three points
const LOOK := 14.0 # how far down its road it steers for

const AHEAD := 300.0 # where it comes from
const LOST_AT := 330.0 # further than this from the car for LOST_SECONDS and it comes round ahead again
const LOST_SECONDS := 3.0

const CUT_DAMAGE := 70.0
const CUT_DAMAGE_STEP := 10.0 # from the fifth copy
const CUT_DAMAGE_MOST := 110.0
const CUT_THROW := 14.0
const CUT_REST := 0.9

const INTAKE_EVERY := 0.1
const INTAKE_SPEED := -2.6
const INTAKE_CONE := 0.61 # 35 degrees either side
const INTAKE_CAR := 14.0

const BALE_EVERY := 5.0
const BALE_TELL := 2.0
const BALE_FLIGHT := 1.4
const BALE_NEAR := 25.0
const BALE_FAR := 90.0
const BALE_RADIUS := 4.0
const BALE_DAMAGE := 35.0
const BALE_SHOVE := 10.0
const BALE_FAN := 0.175
const BALE_LIFE := 30.0
const BALES_MOST := 6

const BACKFIRE_RANGE := 11.0
const BACKFIRE_TELL := 0.8
const BACKFIRE_RADIUS := 9.0
const BACKFIRE_DAMAGE := 30.0
const BACKFIRE_SHOVE := 12.0
const BACKFIRE_EVERY := 4.0

const MARSHAL_RANGE := 50.0
const BITES := 3
const BITE_COOLS := 12.0
const CHOKE_SECONDS := 1.0
const ASIDE_SECONDS := 4.0 # a parked wreck it noses onto the lawn is not a bite for this long
const HEAVY: Array[String] = ["wreck", "bale"]
const RAIDER_BITES := {"pickup": 1, "jingle": 1, "removal": 1, "propane": 2}

const PARK_RANGE := 150.0
const JACKPOT_LEVELS := 4
const JACKPOT_PIECES := 16
const MOST := 4
const SWEEP := 0.05

const GREEN := Color(0.3, 0.6, 0.24)
const GREEN_LIGHT := Color(0.46, 0.78, 0.32)
const HAZARD := Color(0.95, 0.72, 0.08)
const RUST := Color(0.66, 0.34, 0.16)
const IRON := Color(0.26, 0.27, 0.31)
const BLADE := Color(0.62, 0.65, 0.68)
const REEL_COOL := Color(0.05, 0.05, 0.05)
const REEL_HOT := Color(1.0, 0.05, 0.01)
const ENGINE_DULL := Color(0.12, 0.02, 0.0)
const ENGINE_HOT := Color(1.0, 0.42, 0.05)
const BEACON := Color(1.0, 0.42, 0.04)
const LAMP := Color(1.0, 0.95, 0.78)
const WARN := Color(1.0, 0.35, 0.12)


class Copy:
	extends RefCounted
	var e: EnemySystem.Enemy
	var n := 1
	var role := 0
	var state := ARRIVE
	var t := 0.0
	var due := 0.0
	var hp := 0.0
	var dying := false
	var speed := 0.0
	var top := 27.0
	var plan_wait := 0.0
	var aim := Vector2.ZERO # where its road takes it, in the plan's coordinates
	var lost := 0.0
	var wings := 1.0
	var open := 0.0 # the cowl: 0 shut, 1 lifted
	var spin := 0.0
	var bites := 0
	var bite_t := 0.0
	var cut_wait := 0.0
	var bale_wait := 3.0
	var thump := 0.0 # > 0 while it compacts a bale
	var backfire_wait := 0.0
	var backfire := 0.0 # > 0 while the ring round the stack fills
	var intake_wait := 0.0
	var spark_wait := 0.0
	var howl_wait := 0.0
	var turn_from := 0.0
	var turn_by := 0.0
	var turn_for := 1.0


class Bale:
	extends RefCounted
	var from := Vector3.ZERO
	var to := Vector2.ZERO
	var t := 0.0
	var body: LooseSystem.LooseBody # once it is down
	var copy: Copy


var copies: Array[Copy] = []
var bales: Array[Bale] = []
# For the tools: what has happened since the round began.
var cuts := 0
var bitten := 0
var jams := 0
var backfires := 0

# Told (x, z, radius, ctx) when the deck meets a checkpoint; answers whether
# one was wrecked. Set by the biome.
var raze: Callable

var _hulls: SimMath.InstanceBatch
var _cowls: SimMath.InstanceBatch
var _engines: SimMath.InstanceBatch
var _wings_right: SimMath.InstanceBatch
var _wings_left: SimMath.InstanceBatch
var _reels: SimMath.InstanceBatch
var _hot: SimMath.InstanceBatch
var _lights: SimMath.InstanceBatch
var _flying: SimMath.InstanceBatch
var _beams: Array[MeshInstance3D] = []
var _next_n := 0
var _sweep := 0.0
var _rally_wait := 0.0
var _round_time := -1.0
var _aside := {} # loose bodies it has nosed off the road: when each counts again
var _seen := {} # loose bodies that were already loose before it reached them
var _near: Array[EnemySystem.Enemy] = []


func _init() -> void:
	id = KIND
	title = TITLE
	like = "rig"
	mechanical = true
	gibs = "rig"
	# It rams for nothing: the deck does the hurting, and that is dealt here.
	stats = {
		"hp": HEALTH, "speed": 30.0, "accel": ACCEL, "turn": TURN_RATE, "radius": COWL_RADIUS,
		"half_length": 2.0, "half_width": 1.8, "height": 3.0, "mass": 9.0, "damage": 0.0, "scrap": 0.0,
	}


static func health_of(n: int) -> float:
	return minf(HEALTH * pow(HEALTH_STEP, float(n - 1)), HEALTH_MOST)


# --- arriving ---

# Called by the biome when the director's clock says a copy is due, a few
# seconds early. It waits out of sight until the hour.
func arrive(tier: int, ctx: BiomeContext) -> EnemySystem.Enemy:
	var spot := _ahead_of_car(ctx)
	_next_n = tier
	var e := ctx.spawn(KIND, spot.x, spot.y, spot.z, {
		"keep": true, "always": true, "no_scrap": true, "hp_scale": DevTuning.enemy_health_scale * health_of(tier) / HEALTH,
	})
	_next_n = 0
	if e == null:
		return null
	var c: Copy = e.data
	c.due = Biome.MIDNIGHT + Biome.NEMESIS_EVERY * float(tier - 1)
	ctx.shield(e, true)
	ctx.warn_of_place("nemesis", maxf(1.0, c.due - ctx.time), spot.x, spot.y, true)
	return e


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var c := Copy.new()
	c.e = e
	c.n = _next_n if _next_n > 0 else copies.size() + 1
	c.role = (c.n - 1) % ROLES
	@warning_ignore("integer_division")
	c.top = minf(SPEED[c.role] * pow(SPEED_STEP, float((c.n - 1) / ROLES)), SPEED_MOST)
	c.hp = e.hp
	c.due = ctx.time
	e.data = c
	e.keep = true
	copies.append(c)


# A point AHEAD metres up the road the car is on, as (x, z, heading back to
# the car).
func _ahead_of_car(ctx: BiomeContext) -> Vector3:
	var car := SuburbPlan.local(ctx.car.x, ctx.car.z)
	var along := Vector2(sin(ctx.car.heading), cos(ctx.car.heading))
	if ctx.car.speed > 4.0:
		along = Vector2(ctx.car.vx, ctx.car.vz)
	var at := Vector2.ZERO
	var facing := 0.0
	if SuburbPlan.in_grid(car.x):
		var off := SuburbStreets.off_roads(car.x, car.y)
		if off.x <= off.y or absf(along.x) > absf(along.y):
			var dir := 1.0 if along.x >= 0.0 else -1.0
			at = Vector2(car.x + dir * AHEAD, float(SuburbStreets.nearest_street(car.y)) * SuburbPlan.BLOCK_Z)
			facing = -dir * PI * 0.5
			if not SuburbPlan.in_grid(at.x):
				at.x = car.x - dir * AHEAD
				facing = -facing
		else:
			var dir := 1.0 if along.y >= 0.0 else -1.0
			at = Vector2(SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(car.x)), car.y + dir * AHEAD)
			facing = PI if dir > 0.0 else 0.0
	else:
		at.x = car.x + (AHEAD if along.x >= 0.0 else -AHEAD)
		at.y = SuburbPlan.path_bz(at.x)
		facing = atan2(car.x - at.x, car.y - at.y)
	var spot := SuburbPlan.world(at.x, at.y)
	return Vector3(spot.x, spot.y, facing)


func _put(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	var spot := _ahead_of_car(ctx)
	e.x = spot.x
	e.z = spot.y
	e.heading = spot.z
	c.speed = c.top
	c.lost = 0.0
	c.plan_wait = 0.0


# --- one copy, every simulated frame ---

# Nothing may be spawned or killed from here: that waits for update().
func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var c := e.data as Copy
	if c == null or c.dying:
		return
	e.vx = 0.0
	e.vz = 0.0
	e.rally_timer = 0.0
	e.blind = 0.0
	e.keep = true
	c.t += dt
	if c.state == ARRIVE:
		_put(e, c, ctx)
		c.hp = e.hp
		if ctx.time >= c.due:
			_go(c, HUNT)
			ctx.audio.train_horn()
		return
	_armour(e, c, ctx)
	c.cut_wait -= dt
	if c.state != LEAVE and _car_is_parking(ctx):
		_go(c, LEAVE)
	if c.bites > 0 and c.state != JAM and c.state != CHOKE:
		c.bite_t -= dt
		if c.bite_t <= 0.0:
			c.bites -= 1
			c.bite_t = BITE_COOLS
	match c.state:
		HUNT:
			_drive(e, c, dt, ctx)
		TURN:
			# Back and forth across the road, a third of the turn at a time.
			var share := clampf(c.t / c.turn_for, 0.0, 1.0)
			_face(e, c.turn_from + c.turn_by * share)
			_move(e, sin(share * TAU * 1.5) * 3.0 * dt)
			c.speed = 0.0
			if share >= 1.0:
				c.plan_wait = 0.0
				_go(c, HUNT)
		CHOKE:
			c.speed = move_toward(c.speed, 0.0, BRAKE * dt)
			_move(e, c.speed * dt)
			if c.t >= CHOKE_SECONDS:
				jams += 1
				_go(c, JAM)
		JAM:
			c.speed = 0.0
			if c.t >= JAM_SECONDS[c.role]:
				c.bites = 0
				c.backfire_wait = 0.0
				c.bale_wait = BALE_EVERY
				_go(c, HUNT)
				ctx.audio.train_horn()
		LEAVE:
			c.speed = move_toward(c.speed, -9.0, ACCEL * dt)
			_move(e, c.speed * dt)
			if c.t > 1.5 and not ctx.in_view(e.x + sin(e.heading) * MIDDLE, e.z + cos(e.heading) * MIDDLE, 14.0):
				ctx.dismiss(e)
	var stopped := c.state == JAM or c.state == CHOKE
	c.open = move_toward(c.open, 1.0 if c.state == JAM else 0.0, dt * 3.5)
	c.spin += dt * (-2.0 if stopped else (18.0 if c.state != LEAVE else 0.0))
	var in_street := SuburbPlan.in_grid(SuburbPlan.local(e.x, e.z).x)
	c.wings = move_toward(c.wings, 1.0 if in_street and c.state != LEAVE else 0.0, dt * 0.8)
	_meet_car(e, c, ctx)
	if c.state == HUNT or c.state == TURN:
		_intake(e, c, dt, ctx)
		_compact(e, c, dt, ctx)
		_guard_rear(e, c, dt, ctx)
	else:
		c.thump = 0.0
		c.backfire = 0.0


func _go(c: Copy, state: int) -> void:
	c.state = state
	c.t = 0.0


# Turns it about its middle, and not about the engine at its tail.
func _face(e: EnemySystem.Enemy, heading: float) -> void:
	var mx := e.x + sin(e.heading) * MIDDLE
	var mz := e.z + cos(e.heading) * MIDDLE
	e.heading = heading
	e.x = mx - sin(heading) * MIDDLE
	e.z = mz - cos(heading) * MIDDLE


func _move(e: EnemySystem.Enemy, by: float) -> void:
	e.x += sin(e.heading) * by
	e.z += cos(e.heading) * by


# Down its road: it steers for a point LOOK metres on along the centre line,
# slows for a corner, and takes three points to come about.
func _drive(e: EnemySystem.Enemy, c: Copy, dt: float, ctx: BiomeContext) -> void:
	var at := SuburbPlan.local(e.x + sin(e.heading) * MIDDLE, e.z + cos(e.heading) * MIDDLE)
	c.plan_wait -= dt
	if c.plan_wait <= 0.0:
		c.plan_wait = 0.5
		c.aim = SuburbStreets.steer_point(at, _quarry(c, ctx))
	var steer_for := c.aim
	var corner := false
	if SuburbPlan.in_grid(at.x) and SuburbPlan.in_grid(c.aim.x):
		var off := SuburbStreets.off_roads(at.x, at.y)
		var to := c.aim - at
		var street_bz := float(SuburbStreets.nearest_street(at.y)) * SuburbPlan.BLOCK_Z
		var avenue_bx := SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(at.x))
		var on_street := off.x <= SuburbStreets.ON_ROAD
		if on_street and off.y <= SuburbStreets.ON_ROAD:
			on_street = absf(to.x) > absf(to.y)
			if to.length() < 6.0:
				c.plan_wait = 0.0
		if on_street:
			steer_for = Vector2(at.x + (LOOK if to.x >= 0.0 else -LOOK), street_bz)
			corner = absf(to.x) < 24.0 and absf(_quarry(c, ctx).y - street_bz) > 16.0
		else:
			steer_for = Vector2(avenue_bx, at.y + (LOOK if to.y >= 0.0 else -LOOK))
			corner = absf(to.y) < 24.0 and absf(_quarry(c, ctx).x - avenue_bx) > 16.0
	var want := atan2(steer_for.x - at.x, steer_for.y - at.y)
	var off_line := angle_difference(e.heading, want)
	if absf(off_line) > ABOUT_FROM and SuburbPlan.in_grid(at.x):
		c.turn_from = e.heading
		c.turn_by = off_line
		c.turn_for = ABOUT_SECONDS * absf(off_line) / PI
		_go(c, TURN)
		ctx.audio.train_brake(0.8, ctx.loudness(e.x, e.z))
		return
	_face(e, e.heading + clampf(off_line, -TURN_RATE * dt, TURN_RATE * dt))
	var top := c.top
	if corner or absf(off_line) > 0.35:
		top = CORNER_SPEED
	c.speed = move_toward(c.speed, top, (ACCEL if top > c.speed else BRAKE) * dt)
	_move(e, c.speed * dt)
	# Left behind by a car on a long straight, it comes round ahead of it.
	if ctx.distance_to_car(e.x, e.z) > LOST_AT and not ctx.in_view(e.x, e.z, 14.0):
		c.lost += dt
		if c.lost > LOST_SECONDS:
			_put(e, c, ctx)
			ctx.audio.train_horn()
	else:
		c.lost = 0.0


# What it is after, by role, in the plan's coordinates: the car; the junction
# the car will reach next; the far end of the stretch beyond that.
func _quarry(c: Copy, ctx: BiomeContext) -> Vector2:
	var car := SuburbPlan.local(ctx.car.x, ctx.car.z)
	if c.role == 0 or not SuburbPlan.in_grid(car.x) or ctx.distance_to_car(c.e.x, c.e.z) < 40.0:
		return car
	var past := 0.5 if c.role == 1 else 1.4
	if absf(ctx.car.vx) > absf(ctx.car.vz):
		var dir := 1.0 if ctx.car.vx >= 0.0 else -1.0
		var next := SuburbStreets.nearest_avenue(car.x + dir * SuburbPlan.BLOCK_X * past)
		return Vector2(SuburbPlan.avenue_bx(next), float(SuburbStreets.nearest_street(car.y)) * SuburbPlan.BLOCK_Z)
	var dir := 1.0 if ctx.car.vz >= 0.0 else -1.0
	var next := SuburbStreets.nearest_street(car.y + dir * SuburbPlan.BLOCK_Z * past)
	return Vector2(SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(car.x)), float(next) * SuburbPlan.BLOCK_Z)


# The native code does all damage and knows nothing of cowls, so what a frame
# did is read off its health and scaled after the fact. The framework's
# shield, set to give back only a last point, keeps one blow from ending it.
func _armour(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	if not e.shield:
		ctx.shield(e, true)
	e.shield_hp = 1.0
	if e.hp > c.hp:
		e.hp = c.hp
	var lost := c.hp - e.hp
	if lost <= 0.0:
		return
	if e.wall_hit_cooldown > 0.3:
		lost = 0.0
	c.hp -= lost * (ENGINE_OPEN if c.state == JAM else ENGINE_SHUT)
	if c.hp <= 1.0:
		c.dying = true
	e.hp = maxf(c.hp, 1.0)


func _car_is_parking(ctx: BiomeContext) -> bool:
	for outpost: Dictionary in Route.outposts():
		if not bool(outpost.get("open", false)):
			continue
		var centre := Route.outpost_centre(outpost)
		if ctx.distance_to_car(centre.x - Route.OUTPOST_HALF_LENGTH, centre.y) < PARK_RANGE:
			return true
	return false


func half_width(c: Copy) -> float:
	return lerpf(REEL_HALF, WINGS_HALF, c.wings)


# --- the deck and the hull ---

# The deck cuts the car and throws it; the hull, and a jammed deck, are walls.
func _meet_car(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	var car := ctx.car
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var dx := car.x - e.x
	var dz := car.z - e.z
	var along := dx * fx + dz * fz
	var across := dx * fz - dz * fx
	if along < TAIL - 1.0 or along > DECK_TO + CAR_HALF or absf(across) > WINGS_HALF + CAR_HALF:
		return
	var half := half_width(c) + CAR_HALF
	if along > DECK_FROM - CAR_HALF and absf(across) < half:
		var cutting := c.state == HUNT or c.state == TURN
		if cutting and along > DECK_FROM + 0.4:
			if c.cut_wait <= 0.0:
				c.cut_wait = CUT_REST
				cuts += 1
				var damage := minf(CUT_DAMAGE + CUT_DAMAGE_STEP * maxf(0.0, float(c.n - 4)), CUT_DAMAGE_MOST)
				ctx.hurt_car(damage, "groundskeeper", car.x, car.z, true, true)
				var out := signf(across) * 0.5 * absf(across) / half
				car.vx = fx * c.speed * 0.6
				car.vz = fz * c.speed * 0.6
				ctx.shove_car(fx + fz * out, fz - fx * out, CUT_THROW, 3.0 * signf(across))
				ctx.gibs.sparks(car.x, ctx.ground(car.x, car.z) + 0.6, car.z, 26, 22.0, fx * 8.0, fz * 8.0)
				ctx.shake(1.0)
		# Out by the nearest side: ahead of the blades, behind them or round
		# the end.
		var ahead := DECK_TO + CAR_HALF - along
		var behind := along - (DECK_FROM - CAR_HALF)
		var aside := half - absf(across)
		if cutting and ahead < aside:
			_push_car(ctx, fx, fz, ahead)
		elif aside < minf(ahead, behind):
			_push_car(ctx, fz * signf(across), -fx * signf(across), aside)
		elif behind < ahead and absf(across) > HULL_HALF + CAR_HALF:
			_push_car(ctx, -fx, -fz, behind)
		else:
			_push_car(ctx, fx, fz, ahead)
	elif along <= DECK_FROM and along > TAIL + 1.0 and absf(across) < HULL_HALF + CAR_HALF:
		_push_car(ctx, fz * signf(across), -fx * signf(across), HULL_HALF + CAR_HALF - absf(across))


# Moves the car out along a unit vector and takes away its speed the other way.
func _push_car(ctx: BiomeContext, nx: float, nz: float, by: float) -> void:
	var car := ctx.car
	car.x += nx * by
	car.z += nz * by
	var into := car.vx * nx + car.vz * nz
	if into < 0.0:
		car.vx -= nx * into * 1.2
		car.vz -= nz * into * 1.2


# Smoke ahead of the hood is drawn in, and a car that is close with it.
func _intake(e: EnemySystem.Enemy, c: Copy, dt: float, ctx: BiomeContext) -> void:
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var hood_x := e.x + fx * (DECK_FROM + 1.0)
	var hood_z := e.z + fz * (DECK_FROM + 1.0)
	c.intake_wait -= dt
	if c.intake_wait <= 0.0:
		c.intake_wait = INTAKE_EVERY
		ctx.smoke.shockwave(hood_x, hood_z, INTAKE_REACH[c.role], INTAKE_SPEED)
	var dx := ctx.car.x - hood_x
	var dz := ctx.car.z - hood_z
	var off := sqrt(dx * dx + dz * dz)
	c.howl_wait -= dt
	if c.howl_wait <= 0.0 and off < 70.0:
		c.howl_wait = 1.3
		ctx.audio.train_rev(0.7, ctx.loudness(hood_x, hood_z))
	if off > 0.5 and off < INTAKE_CAR and absf(angle_difference(e.heading, atan2(dx, dz))) < INTAKE_CONE:
		ctx.car_mods.push(-dx / off * INTAKE_PULL[c.role], -dz / off * INTAKE_PULL[c.role])


func _in_cone(e: EnemySystem.Enemy, ctx: BiomeContext) -> bool:
	return absf(angle_difference(e.heading, atan2(ctx.car.x - e.x, ctx.car.z - e.z))) < INTAKE_CONE


# A bale: two seconds of the compactor, then it is lobbed at where the car is
# going to be. Not at a car right in front of the blades.
func _compact(e: EnemySystem.Enemy, c: Copy, dt: float, ctx: BiomeContext) -> void:
	c.bale_wait -= dt
	var off := ctx.distance_to_car(e.x, e.z)
	var clear := off > BALE_NEAR and off < BALE_FAR and (off > 45.0 or not _in_cone(e, ctx))
	if c.thump <= 0.0:
		if c.bale_wait <= 0.0 and clear and bales.size() < BALES_MOST:
			c.thump = BALE_TELL
			ctx.audio.train_chuff(1.0, ctx.loudness(e.x, e.z))
		return
	var was := c.thump
	c.thump -= dt
	if int(was * 2.0) != int(c.thump * 2.0):
		ctx.audio.thud(0.9 * ctx.loudness(e.x, e.z))
	if c.thump > 0.0:
		return
	c.bale_wait = BALE_EVERY - BALE_TELL
	if off < BALE_NEAR * 0.7 or off > BALE_FAR * 1.3:
		return
	ctx.audio.train_throw(1.0, ctx.loudness(e.x, e.z))
	var car := ctx.car
	var aim := Vector2(car.x + car.vx * BALE_FLIGHT - e.x, car.z + car.vz * BALE_FLIGHT - e.z)
	var many := BALES[c.role]
	for n in many:
		var bale := Bale.new()
		bale.copy = c
		bale.from = Vector3(e.x + sin(e.heading) * 5.0, ctx.ground(e.x, e.z) + 4.4, e.z + cos(e.heading) * 5.0)
		bale.to = Vector2(e.x, e.z) + aim.rotated((float(n) - float(many - 1) * 0.5) * BALE_FAN)
		bales.append(bale)


# The stack goes off at a car that sits behind it.
func _guard_rear(e: EnemySystem.Enemy, c: Copy, dt: float, ctx: BiomeContext) -> void:
	c.backfire_wait -= dt
	var dx := ctx.car.x - e.x
	var dz := ctx.car.z - e.z
	var off := sqrt(dx * dx + dz * dz)
	if c.backfire <= 0.0:
		if c.backfire_wait <= 0.0 and off < BACKFIRE_RANGE and dx * sin(e.heading) + dz * cos(e.heading) < 2.0:
			c.backfire = BACKFIRE_TELL
			ctx.audio.train_shell_whistle(ctx.loudness(e.x, e.z))
		return
	c.backfire -= dt
	if c.backfire > 0.0:
		return
	c.backfire_wait = BACKFIRE_EVERY
	backfires += 1
	ctx.effects.spawn_blast(e.x, ctx.ground(e.x, e.z) + 2.0, e.z, BACKFIRE_RADIUS * 0.6)
	ctx.ring(e.x, e.z, BACKFIRE_RADIUS)
	ctx.smoke.shockwave(e.x, e.z, BACKFIRE_RADIUS + 3.0, 16.0)
	ctx.audio.explosion(0.8, ctx.loudness(e.x, e.z))
	if off < BACKFIRE_RADIUS:
		ctx.hurt_car(BACKFIRE_DAMAGE, "groundskeeper", ctx.car.x, ctx.car.z, true)
		ctx.shove_car(dx, dz, BACKFIRE_SHOVE)
		ctx.shake(0.6)


# --- everything that is not one copy ---

func update(dt: float, ctx: BiomeContext) -> void:
	if ctx.time < _round_time:
		copies.clear()
		bales.clear()
		_aside.clear()
		_seen.clear()
		cuts = 0
		bitten = 0
		jams = 0
		backfires = 0
	_round_time = ctx.time
	for i in range(copies.size() - 1, -1, -1):
		var gone := copies[i].e
		if gone.life == EnemySystem.LIFE_GONE or gone.gone:
			copies.remove_at(i)
	_fly(dt, ctx)
	if copies.is_empty():
		return
	for c in copies:
		# A net or a seized engine would stop it dead: an enemy held by either
		# is not steered at all. It cuts nets.
		c.e.net_timer = 0.0
		c.e.seize_timer = 0.0
	_sweep -= dt
	_rally_wait -= dt
	if _sweep > 0.0:
		return
	_sweep = SWEEP
	var rally := _rally_wait <= 0.0
	if rally:
		_rally_wait = 0.3
	for c in copies.duplicate():
		var e: EnemySystem.Enemy = c.e
		if e.life != EnemySystem.LIFE_ACTIVE or c.state == ARRIVE:
			continue
		if c.dying:
			e.shield = false
			ctx.hurt_enemy(e, 1.0e9)
			continue
		if c.state == HUNT or c.state == TURN:
			_mow(e, c, ctx)
			if rally:
				_marshal(e, ctx)


# What the deck meets: scenery goes down, raiders are cut up, and anything
# heavy that is loose is a bite. A wreck still parked where it was left is
# nosed onto the lawn, and only jams it if somebody has knocked it loose.
func _mow(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var half := half_width(c)
	var deck_x := e.x + fx * DECK_FROM
	var deck_z := e.z + fz * DECK_FROM
	if ctx.distance_to_car(e.x, e.z) < 130.0:
		for body in ctx.world.get_loose_bodies():
			if body.kind.get_file() in HEAVY:
				_seen[body.get_instance_id()] = true
		ctx.world.flatten_lane(deck_x, deck_z, e.heading, DECK_TO - DECK_FROM + 1.2, half)
		var eaten: Array[LooseSystem.LooseBody] = []
		for body in ctx.world.get_loose_bodies():
			var dx := body.x - deck_x
			var dz := body.z - deck_z
			var along := dx * fx + dz * fz
			var across := dx * fz - dz * fx
			if along < -0.5 or along > DECK_TO - DECK_FROM + 1.6 or absf(across) > half + 0.8:
				continue
			if not (body.kind.get_file() in HEAVY):
				eaten.append(body)
				continue
			var key := body.get_instance_id()
			if not _seen.has(key):
				_aside[key] = ctx.time + ASIDE_SECONDS
			if ctx.time < float(_aside.get(key, -1.0)):
				var side := 1.0 if across >= 0.0 else -1.0
				body.state = LooseSystem.BODY_AWAKE
				body.calm = 0.0
				body.vx = fx * c.speed * 0.5 + fz * side * 11.0
				body.vz = fz * c.speed * 0.5 - fx * side * 11.0
				body.vy = 3.0
				continue
			eaten.append(body)
			_bite(c, 1, body.x, body.z, ctx)
		for body in eaten:
			ctx.gibs.sparks(body.x, body.y + 0.5, body.z, 5, 12.0, fx * 6.0, fz * 6.0)
			ctx.world.take_loose(body)
			for bale in bales:
				if bale.body == body:
					bales.erase(bale)
					break
	if raze.is_valid() and raze.call(e.x + fx * DECK_TO, e.z + fz * DECK_TO, 7.0, ctx):
		_bite(c, 1, e.x + fx * DECK_TO, e.z + fz * DECK_TO, ctx)
		ctx.dust(e.x + fx * DECK_TO, e.z + fz * DECK_TO, 7.0, 14, 5.0)
	_near.clear()
	ctx.enemies.all_within(deck_x + fx * 1.5, deck_z + fz * 1.5, WINGS_HALF + 2.0, _near)
	for other in _near:
		if other == e or other.tier > 0 or other.final_boss or other.life != EnemySystem.LIFE_ACTIVE:
			continue
		var dx := other.x - deck_x
		var dz := other.z - deck_z
		var along := dx * fx + dz * fz
		if along < -0.5 or along > DECK_TO - DECK_FROM + 0.8 or absf(dx * fz - dz * fx) > half + 0.6:
			continue
		other.no_scrap = true
		other.shield = false
		_bite(c, int(RAIDER_BITES.get(other.spec.id, 0)), other.x, other.z, ctx)
		ctx.hurt_enemy(other, other.hp + 1.0e6)


# One reel glows for each bite, and three stop it.
func _bite(c: Copy, count: int, x: float, z: float, ctx: BiomeContext) -> void:
	if count <= 0 or c.state == CHOKE or c.state == JAM:
		return
	bitten += count
	c.bites = mini(BITES, c.bites + count)
	c.bite_t = BITE_COOLS
	ctx.gibs.sparks(x, ctx.ground(x, z) + 1.0, z, 30, 24.0, 0.0, 0.0)
	ctx.dust(x, z, 2.5, 6, 3.0)
	ctx.audio.saw_bite(ctx.loudness(x, z))
	ctx.audio.wreck(1.0, ctx.loudness(x, z))
	if ctx.loudness(x, z) > 0.3:
		ctx.shake(0.4)
	if c.bites >= BITES:
		_go(c, CHOKE)
		ctx.audio.train_horn()


# Raiders near it are driven on, as by a Jingle Van.
func _marshal(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	_near.clear()
	ctx.enemies.all_within(e.x, e.z, MARSHAL_RANGE, _near)
	for other in _near:
		if other != e and other.tier == 0 and SpecialRaiders._is_rally_eligible(other):
			other.rally_timer = maxf(other.rally_timer, 0.6)


# Bales in the air and on the ground.
func _fly(dt: float, ctx: BiomeContext) -> void:
	for i in range(bales.size() - 1, -1, -1):
		var bale := bales[i]
		var was := bale.t
		bale.t += dt
		if bale.body != null:
			if bale.t > BALE_FLIGHT + BALE_LIFE and not ctx.in_view(bale.body.x, bale.body.z, 3.0):
				ctx.world.take_loose(bale.body)
				bales.remove_at(i)
			continue
		if was < BALE_FLIGHT and bale.t >= BALE_FLIGHT:
			var x := bale.to.x
			var z := bale.to.y
			ctx.dust(x, z, 2.6, 9, 3.5)
			ctx.ring(x, z, BALE_RADIUS)
			ctx.audio.wreck(1.0, ctx.loudness(x, z))
			if ctx.distance_to_car(x, z) < BALE_RADIUS:
				ctx.hurt_car(BALE_DAMAGE, "groundskeeper", x, z, true)
				ctx.shove_car(ctx.car.x - x, ctx.car.z - z, BALE_SHOVE)
				ctx.shake(0.6)
			bale.body = ctx.world.drop_loose("bale", x, ctx.ground(x, z) + 0.3, z, randf() * TAU)
			bale.body.vx = (x - bale.from.x) * 0.12
			bale.body.vz = (z - bale.from.z) * 0.12


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	for i in 4:
		var along := float(i) * 3.2
		ctx.blast(e.x + sin(e.heading) * along, e.z + cos(e.heading) * along, 8.0, 300.0)
	ctx.shake(1.0)
	var level: int = ctx.main._level
	var worth := 0.0
	for i in JACKPOT_LEVELS:
		worth += Upgrades.scrap_needed(level + i)
	ctx.combat.drop_pickup("scrap", e.x, e.z, JACKPOT_PIECES, worth / float(JACKPOT_PIECES))
	for side: float in [-1.0, 1.0]:
		ctx.combat.place_pickup("repair", e.x + cos(e.heading) * 4.0 * side, e.z - sin(e.heading) * 4.0 * side, DevTuning.repair_crate_value)


# --- drawing ---

func build(_ctx: BiomeContext) -> void:
	_hulls = add_batch(_hull_mesh(), MOST)
	_cowls = add_batch(_cowl_mesh(), MOST)
	_engines = add_batch(_engine_mesh(), MOST, true, true)
	_wings_right = add_batch(_wing_mesh(1.0), MOST)
	_wings_left = add_batch(_wing_mesh(-1.0), MOST)
	_reels = add_batch(_reel_mesh(), MOST * 5)
	_hot = add_batch(_heat_mesh(), MOST * 5, true, true)
	_lights = add_batch(_light_mesh(), MOST, true, true)
	_flying = add_batch(SuburbProps.bale(), BALES_MOST + 3)
	# Raiders show through smoke as a flat silhouette, drawn wherever
	# something that is not a raider stands before them (stencil 1). Its own
	# lights must count as part of it, or they would be painted over.
	var lit: StandardMaterial3D = BiomeDirector.glow_material.duplicate()
	lit.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	lit.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	lit.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	lit.stencil_reference = 1
	for batch: SimMath.InstanceBatch in [_engines, _hot, _lights]:
		batch.node.material_override = lit
	var shader: Shader = load("res://shaders/look/lamp_beam.gdshader")
	for i in MOST:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("width_at_lamp", 0.4)
		material.set_shader_parameter("tallest_lit_metres", 1.8)
		material.set_shader_parameter("beam_color", Vector3(LAMP.r, LAMP.g, LAMP.b))
		var node := MeshInstance3D.new()
		node.name = "MowerBeam%d" % i
		node.mesh = BoxMesh.new()
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = SimMath.HUGE_AABB
		node.visible = false
		_stage.add_child(node)
		_beams.append(node)


func exit(_ctx: BiomeContext) -> void:
	for node in _beams:
		node.visible = false


const BEAM_LENGTH := 46.0
const BEAM_WIDE := 24.0

func draw_rolls_dice() -> bool:
	return true


func draw(time_s: float, ctx: BiomeContext) -> void:
	var used := 0
	for c in copies:
		var e := c.e
		if c.state == ARRIVE or e.life != EnemySystem.LIFE_ACTIVE or used >= _beams.size():
			continue
		_draw_marks(e, c, time_s, ctx)
		var node := _beams[used]
		used += 1
		node.visible = c.state != LEAVE
		var hx := sin(e.heading)
		var hz := cos(e.heading)
		var cx := e.x + hx * (DECK_TO - 0.4 + BEAM_LENGTH * 0.5)
		var cz := e.z + hz * (DECK_TO - 0.4 + BEAM_LENGTH * 0.5)
		node.transform = Transform3D(
			Basis(Vector3(hz * BEAM_WIDE, 0.0, hx * BEAM_WIDE), Vector3(0.0, 8.0, 0.0), Vector3(-hx * BEAM_LENGTH, 0.0, hz * BEAM_LENGTH)),
			Vector3(cx, ctx.ground(cx, cz), -cz),
		)
		(node.material_override as ShaderMaterial).set_shader_parameter("brightness", 0.26 * (1.0 - 0.6 * c.open))
	for i in range(used, _beams.size()):
		_beams[i].visible = false
	for bale in bales:
		if bale.body != null:
			continue
		var share := clampf(bale.t / BALE_FLIGHT, 0.0, 1.0)
		var x := lerpf(bale.from.x, bale.to.x, share)
		var z := lerpf(bale.from.z, bale.to.y, share)
		var y := lerpf(bale.from.y, ctx.ground(bale.to.x, bale.to.y), share) + 26.0 * share * (1.0 - share)
		_flying.push(x, y, z, time_s * 3.0, time_s * 5.0)
		ctx.mark(bale.to.x, bale.to.y, BALE_RADIUS, 1.0 - share, WARN)


# Streaks running into the hood, the ring of a backfire, the open tail.
func _draw_marks(e: EnemySystem.Enemy, c: Copy, time_s: float, ctx: BiomeContext) -> void:
	if c.backfire > 0.0:
		ctx.mark(e.x, e.z, BACKFIRE_RADIUS, c.backfire / BACKFIRE_TELL, WARN)
	if c.state == JAM:
		ctx.mark(e.x, e.z, COWL_RADIUS + 1.6, 1.0 - c.t / JAM_SECONDS[c.role], ENGINE_HOT)
	if c.state != HUNT and c.state != TURN:
		return
	var reach := INTAKE_REACH[c.role]
	for n in 6:
		var turn := (float(n) - 2.5) / 2.5 * INTAKE_CONE * 0.9
		var run := fposmod(-time_s * 1.7 + float(n) * 0.37, 1.0)
		var from := DECK_TO + 1.0 + run * (reach - 3.0)
		var hx := sin(e.heading + turn)
		var hz := cos(e.heading + turn)
		ctx.mark_lane(e.x + sin(e.heading) * DECK_FROM + hx * (from - DECK_FROM), e.z + cos(e.heading) * DECK_FROM + hz * (from - DECK_FROM), e.heading + turn, 3.2, 0.22, 0.0, Color(0.85, 0.9, 1.0, 0.6 * (1.0 - run)))


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var c := e.data as Copy
	if c == null or c.state == ARRIVE:
		return
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var ground := ctx.ground(e.x + fx * MIDDLE, e.z + fz * MIDDLE)
	var shudder := sin(time_s * 51.0) * 0.012 * (1.0 if c.state == CHOKE or c.state == JAM else 0.25)
	var yaw := e.heading + shudder
	_hulls.push(e.x, ground, e.z, yaw, 0.0, shudder)
	_cowls.push(e.x + fx * 1.5, ground + 2.7, e.z + fz * 1.5, yaw, 1.15 * c.open)
	var flicker := 0.85 + 0.15 * sin(time_s * 33.0)
	_engines.push(e.x, ground, e.z, yaw)
	_engines.tint(ENGINE_DULL.lerp(ENGINE_HOT, maxf(c.open, 0.7 if c.backfire > 0.0 else 0.0)) * flicker)
	_lights.push(e.x, ground, e.z, yaw)
	_lights.tint(BEACON * (0.5 + 0.7 * maxf(0.0, sin(time_s * 9.0))))
	# The reels: two under the hull's deck, one on each wing.
	var deck_x := e.x + fx * 8.7
	var deck_z := e.z + fz * 8.7
	for side: float in [-1.0, 1.0]:
		_reels.push(deck_x + fz * 2.1 * side, ground + 0.8, deck_z - fx * 2.1 * side, yaw, c.spin)
	var fold := (1.0 - c.wings) * 1.35
	var hinge_x := fz * REEL_HALF
	var hinge_z := -fx * REEL_HALF
	_wings_right.push(deck_x + hinge_x, ground + 0.8, deck_z + hinge_z, yaw, 0.0, fold)
	_wings_left.push(deck_x - hinge_x, ground + 0.8, deck_z - hinge_z, yaw, 0.0, -fold)
	if c.wings > 0.9:
		for side: float in [-1.0, 1.0]:
			_reels.push(deck_x + fz * 5.5 * side, ground + 0.8, deck_z - fx * 5.5 * side, yaw, c.spin, 0.0, 0.62)
	# Bitten reels glow: right wing, left wing, then the middle.
	var pulse := 0.8 + 0.2 * sin(time_s * 20.0)
	for n in c.bites:
		var across: float = [5.5, -5.5, 0.0][n] if c.wings > 0.9 else [2.8, -2.8, 0.0][n]
		_hot.push(deck_x + fz * across, ground + 0.8, deck_z - fx * across, yaw, c.spin, 0.0, 0.62 if n < 2 else 1.6)
		_hot.tint(REEL_HOT * pulse)
	if (c.state == HUNT or c.state == TURN) and time_s > c.spark_wait and SimMath.view_active and ctx.in_view(deck_x, deck_z, 8.0):
		c.spark_wait = time_s + 0.06
		var at := randf_range(-1.0, 1.0) * half_width(c)
		ctx.gibs.sparks(deck_x + fz * at, ground + 0.2, deck_z - fx * at, 2, 9.0, -fx * 5.0, -fz * 5.0)


# 10.5 m of municipal tractor, measured forward from the engine at its tail.
static func _hull_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(2.6, 0.7, 8.6), Vector3(0.0, 1.1, 3.0), IRON)
	# Engine bed, with the cowl's hinge ahead of it.
	kit.box(Vector3(3.4, 1.1, 3.0), Vector3(0.0, 1.5, 0.0), IRON)
	kit.box(Vector3(3.8, 0.3, 0.3), Vector3(0.0, 2.7, 1.6), HAZARD)
	kit.box(Vector3(3.9, 0.5, 0.3), Vector3(0.0, 1.2, -1.55), HAZARD)
	for x: float in [-1.3, -0.45, 0.45, 1.3]:
		kit.box(Vector3(0.42, 0.52, 0.32), Vector3(x, 1.2, -1.57), IRON, Vector3(0.0, 0.0, 0.5))
	# The stack, off to one side so the cowl can lift.
	kit.cylinder(0.5, 0.6, 3.6, 8, Vector3(1.75, 3.4, 1.9), RUST)
	kit.cylinder(0.75, 0.75, 0.3, 8, Vector3(1.75, 5.2, 1.9), IRON)
	# Cab: an open seat under a roll bar.
	kit.box(Vector3(3.6, 1.7, 3.0), Vector3(0.0, 2.3, 3.3), GREEN)
	kit.box(Vector3(3.7, 0.3, 3.1), Vector3(0.0, 2.2, 3.3), HAZARD)
	kit.box(Vector3(1.3, 0.9, 0.3), Vector3(0.0, 3.6, 2.5), IRON)
	kit.box(Vector3(0.9, 1.0, 0.7), Vector3(0.0, 3.6, 3.0), Color(0.24, 0.3, 0.42))
	kit.blob(0.34, Vector3(0.0, 4.4, 3.05), Palette.RAIDER_BONE, Vector3.ONE, 0.05)
	kit.cylinder(1.5, 1.6, 0.12, 10, Vector3(0.0, 4.65, 3.05), Color(0.82, 0.7, 0.42))
	kit.cylinder(0.7, 0.8, 0.35, 8, Vector3(0.0, 4.82, 3.05), Color(0.82, 0.7, 0.42))
	kit.cylinder(0.3, 0.3, 0.95, 7, Vector3(0.0, 4.4, 3.05), HAZARD, Vector3(0.0, 0.0, PI * 0.5))
	kit.box(Vector3(0.18, 2.0, 0.18), Vector3(-1.6, 3.9, 4.6), IRON)
	kit.box(Vector3(0.18, 2.0, 0.18), Vector3(1.6, 3.9, 4.6), IRON)
	kit.box(Vector3(3.5, 0.2, 0.25), Vector3(0.0, 4.9, 4.6), IRON)
	# Bonnet, then the hood that eats the smoke.
	kit.box(Vector3(3.0, 1.5, 2.4), Vector3(0.0, 2.2, 5.8), GREEN_LIGHT)
	kit.box(Vector3(0.5, 0.12, 2.42), Vector3(0.0, 2.98, 5.8), HAZARD)
	kit.box(Vector3(7.4, 1.5, 1.5), Vector3(0.0, 2.5, 7.4), GREEN, Vector3(-0.3, 0.0, 0.0))
	kit.box(Vector3(6.8, 1.1, 0.3), Vector3(0.0, 2.5, 8.2), Color(0.03, 0.03, 0.04), Vector3(-0.3, 0.0, 0.0))
	for n in 7:
		kit.box(Vector3(0.14, 1.2, 0.2), Vector3(-3.0 + float(n), 2.5, 8.35), RUST, Vector3(-0.3, 0.0, 0.0))
	# The deck's housing over the reels, striped.
	kit.box(Vector3(8.4, 0.35, 1.8), Vector3(0.0, 1.75, 8.5), HAZARD)
	for n in 6:
		kit.box(Vector3(0.7, 0.38, 1.84), Vector3(-3.5 + float(n) * 1.4, 1.75, 8.5), IRON)
	for x: float in [-4.2, 4.2]:
		kit.box(Vector3(0.24, 1.7, 2.0), Vector3(x, 1.0, 8.6), RUST)
	# Wheels: two great ones behind, two small in front.
	for x: float in [-1.0, 1.0]:
		kit.cylinder(2.5, 2.5, 0.9, 12, Vector3(x * 2.1, 1.25, 2.4), Palette.RUBBER, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(1.2, 1.2, 0.96, 8, Vector3(x * 2.1, 1.25, 2.4), HAZARD, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(1.5, 1.5, 0.7, 10, Vector3(x * 1.8, 0.75, 6.2), Palette.RUBBER, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(1.7, 1.7, 0.7, 10, Vector3(x * 1.9, 0.85, -0.4), Palette.RUBBER, Vector3(0.0, 0.0, PI * 0.5))
	return kit.build()


# The engine cowl, hung from its front edge.
static func _cowl_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(3.5, 0.3, 3.2), Vector3(0.0, 0.0, -1.6), GREEN_LIGHT)
	kit.box(Vector3(2.7, 0.5, 2.6), Vector3(0.0, 0.3, -1.6), GREEN)
	kit.box(Vector3(3.5, 1.0, 0.2), Vector3(0.0, -0.45, -3.15), GREEN)
	for x: float in [-1.0, 0.0, 1.0]:
		kit.box(Vector3(0.5, 0.14, 2.2), Vector3(x, 0.6, -1.6), IRON)
	kit.box(Vector3(3.52, 0.22, 0.24), Vector3(0.0, -0.1, -3.16), HAZARD)
	return kit.build()


# What is under it: a block of cylinders that glows.
static func _engine_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	var white := Color(1.0, 1.0, 1.0)
	kit.box(Vector3(2.4, 0.5, 2.4), Vector3(0.0, 2.15, 0.0), white)
	for z: float in [-0.8, 0.0, 0.8]:
		for x: float in [-0.65, 0.65]:
			kit.cylinder(0.6, 0.7, 0.5, 7, Vector3(x, 2.5, z), white)
	kit.box(Vector3(2.8, 0.3, 0.1), Vector3(0.0, 1.75, -1.56), white)
	return kit.build()


static func _wing_mesh(side: float) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(2.6, 0.32, 1.7), Vector3(1.3 * side, 0.9, -0.1), HAZARD)
	for n in 2:
		kit.box(Vector3(0.6, 0.36, 1.74), Vector3((0.7 + float(n) * 1.3) * side, 0.9, -0.1), IRON)
	kit.box(Vector3(0.22, 1.6, 1.9), Vector3(2.6 * side, 0.1, 0.0), RUST)
	return kit.build()


# Four metres of helical blade, lying across the deck.
static func _reel_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.5, 0.5, 4.1, 6, Vector3.ZERO, IRON, Vector3(0.0, 0.0, PI * 0.5))
	for blade in 5:
		for n in 4:
			var turn := TAU * float(blade) / 5.0 + float(n) * 0.32
			kit.box(Vector3(1.06, 0.12, 0.34), Vector3(-1.54 + float(n) * 1.03, cos(turn) * 0.6, sin(turn) * 0.6), BLADE if (blade + n) % 2 == 0 else HAZARD.darkened(0.2), Vector3(turn, 0.0, 0.0))
	return kit.build()


static func _heat_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	for blade in 5:
		var turn := TAU * float(blade) / 5.0
		kit.box(Vector3(4.1, 0.2, 0.42), Vector3(0.0, cos(turn) * 0.68, sin(turn) * 0.68), Color(1.0, 1.0, 1.0), Vector3(turn, 0.0, 0.0))
	return kit.build()


# The beacon over the hood and the four floodlights on the roll bar.
static func _light_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.6, 0.7, 0.5, 8, Vector3(0.0, 3.55, 7.0), Color(1.0, 1.0, 1.0))
	for x: float in [-1.4, -0.5, 0.5, 1.4]:
		kit.box(Vector3(0.6, 0.45, 0.2), Vector3(x, 4.9, 4.8), Color(1.0, 1.0, 1.0))
	return kit.build()
