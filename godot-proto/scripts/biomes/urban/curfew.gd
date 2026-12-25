class_name UrbanCurfew
extends BiomeCreature

# Curfew, the Urban zone's nemesis (design/biomes/urban.md, section 5): a
# matte-black gunship, and the only thing in the city that ignores the walls.
# It hunts with a searchlight, strafes the street the car is in and drops
# rubble in front of it, all from a height where three weapons barely reach
# it. Hidden in thick enough smoke, the car brings it down to look; and low
# over a street its engine breathes what is under it.
#
#   ARRIVE --the hour--> HUNT --the light has held the car 1.2 s--> SWING --> RUN --> BANK --> HUNT
#   HUNT --the car has been hidden 2.5 s near the light--> DESCEND --> LOW --7 s--> LIFT --> HUNT
#   LOW --it has breathed enough smoke--> STALL --> DOWN --6 s--> LIFT
#   HUNT --the car is at an open outpost's gate--> LEAVE
#
# One Enemy stands for one gunship: its health, and the spot on the ground
# under it where weapons and smoke find it. Which of them may hurt it, and by
# how much, goes by its height: `c.hp` is its real health, and each frame
# what the weapons took (settled in update()) and what the smoke took
# (settled in steer(), after the native code has dealt it) are scaled and
# written back. It also changes the enemy's spec with its height: no body at
# all in the air, a street-filling one on the ground.
#
# Each copy adds to what the last one did (the tables below, by copy).

const KIND := "urban_curfew"
const TITLE := "Curfew"

const ARRIVE := 0
const HUNT := 1
const SWING := 2
const RUN := 3
const BANK := 4
const DESCEND := 5
const LOW := 6
const STALL := 7
const DOWN := 8
const LIFT := 9
const LEAVE := 10

const HEALTH := 180000.0 # a car with every upgrade takes a third of it in a good stall; a round's random cards, a tenth in a minute
const HEALTH_STEP := 0.3
const HIGH_SHARE := 0.15
const DOWN_SHARE := 3.0
const RAM_SHARE := 1.0 / 150.0 # of a first copy's health, for each ram while it is down
const RAM_SPEED := 20.0

const TOP_SPEED := 36.0
const ACCEL := 22.0
const HIGH_AT := 17.0
const LOW_AT := 8.0 # over the top of the smoke it comes down to look in
const ROTOR := 5.5
const STAND_OFF := 13.0 # north of its light: never between the camera and the car

const LIGHT_RADIUS := 9.0
const LIGHT_LAG := 0.5
const LIGHT_SPEED := 30.0
const LIGHT_FINDS := 1.2
const HIDDEN_AT := 0.2
const LOST_AT := 0.6
const LOST_SECONDS := 2.5
const LOST_NEAR := 45.0

const RUN_BEHIND := 70.0
const RUN_SPEED := 52.0
const RUN_LENGTH := 120.0
const RUN_WARNING := 0.9
const RUN_REST := 6.0
const LANE_WIDTH := 2.2
const LANE_APART := 5.0
const LANE_ASIDE := 0.6 # the lane it aims at the car, off the car's own line
# Its damage does not grow with the clock: it comes when the clock has run out.
const RUN_DAMAGE := 26.0
const RUN_TICK := 0.15
const RUN_FRONT := 9.0 # metres of lane under fire at once
const BANK_SECONDS := 3.0

const ROCKET_WARNING := 1.6
const ROCKET_RADIUS := 5.5
const ROCKET_DAMAGE := 40.0
const ROCKET_RAIDERS := 260.0
const RUBBLE_RADIUS := 3.2
const RUBBLE_SECONDS := 25.0
const GAP := 8.0 # clear road left in a row of rubble
const RUBBLE_MOST := 24

const DESCEND_SECONDS := 2.0
const LOW_SECONDS := 7.0
const LOW_REST := 5.0
const WASH_EVERY := 0.35
const WASH_REACH := 20.0
const WASH_SPEED := 18.0
const WASH_PUSH := 5.0
const NET_MOST := 6.0 # seconds nets can hold it in one hover
const GUNNER_EVERY := 0.34
const GUNNER_DAMAGE := 11.0
const GUNNER_REACH := 55.0
const BREATH_CAP := 2.5
const BREATH_FADE := 0.4
const STALL_SECONDS := 1.5
const CRUSH := 900.0 # what a raider under it takes, times the clock's health scale
const LIFT_SECONDS := 1.6

const CALL_EVERY := 40.0
const CALL_WARNING := 4.0
const CALL_EACH := 4
const SLUG_DAMAGE := HEALTH / 30.0

# By copy, the last one's for all that follow.
const LANES: Array[int] = [2, 3, 3, 3]
const ROCKETS: Array[int] = [4, 6, 6, 6]
const ROCKETS_EVERY: Array[float] = [22.0, 16.0, 16.0, 16.0]
const CHOKES_AT: Array[float] = [6.0, 7.5, 7.5, 7.5]
const DOWN_SECONDS: Array[float] = [6.0, 6.0, 6.0, 4.0]
const SECOND_LIGHT_FROM := 3
const SECOND_LIGHT_AHEAD := 40.0
const PAIR_NEAR := 30.0

const PARK_RANGE := 130.0
const JACKPOT_LEVELS := 4
const JACKPOT_PIECES := 16
const MOST := 6

const BLACK := Color(0.21, 0.21, 0.26)
const EDGE := Color(0.3, 0.32, 0.4)
const TRIM := Color(0.3, 0.34, 0.46) # its edges, drawn in their own light so that it is a shape at midnight
const GLASS := Color(0.3, 0.42, 0.5)
const RED := Color(1.0, 0.1, 0.08)
const BLUE := Color(0.2, 0.4, 1.0)
const BEAM := Color(0.92, 0.97, 1.0)
const FOUND := Color(1.0, 0.36, 0.28)
const TRACER := Color(1.0, 0.8, 0.35)
const BREATH := Color(1.0, 0.55, 0.12)


class Strafe:
	extends RefCounted
	var x := 0.0 # where the lanes begin, on the line down the middle of them
	var z := 0.0
	var heading := 0.0
	var length := RUN_LENGTH
	var lanes := PackedFloat32Array() # metres across of each


class Rocket:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var left := ROCKET_WARNING
	var from := Vector3.ZERO


class Rubble:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var yaw := 0.0
	var life := RUBBLE_SECONDS
	var id := -1


class Fall: # one that has been killed, on its way down
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vz := 0.0
	var heading := 0.0
	var t := 0.0


class Copy:
	extends RefCounted
	var e: EnemySystem.Enemy
	var n := 1
	var state := ARRIVE
	var t := 0.0
	var due := 0.0
	var hp := 0.0
	var dying := false
	var x := 0.0
	var z := 0.0
	var vx := 0.0
	var vz := 0.0
	var up := 60.0 # metres over the ground
	var heading := 0.0
	var pitch := 0.0
	var roll := 0.0
	var light := Vector2.ZERO
	var second := Vector2.ZERO # the third copy's other light
	var seen := Vector2.ZERO # where it last had the car
	var exposure := 0.0
	var lost := 0.0 # seconds the car has been hidden near the light
	var rest := 4.0 # to the next strafing run, at the least
	var low_rest := 0.0
	var rockets := 9.0
	var call := CALL_EVERY
	var called := 0 # quarters of its health it has called for
	var sway := 0.0
	var runs: Array[Strafe] = []
	var front := 0.0 # metres down the lanes the fire has come; under 0 it is only marked
	var tick := 0.0
	var breath := 0.0
	var wash := 0.0
	var held := 0.0
	var gunner := 0.0
	var shot := 0.0 # > 0 while a round of the gunner's shows
	var shot_at := Vector2.ZERO
	var spot := Vector2.ZERO # where it is coming down
	var ram := 0.0
	var low_from := 0.0 # the height it lifts off from


var copies: Array[Copy] = []
# For the tools: what has happened since the round began.
var strafes := 0
var hits := 0
var hovers := 0
var stalls := 0
var rams := 0
var called := 0
var breathed := 0.0 # density under it, summed over
var breathed_for := 0.0 # these seconds of low hover

var _air: EnemySystem.EnemySpec
var _low: EnemySystem.EnemySpec
var _track: Array[Vector2] = [] # where the car has been, a frame each
var _rockets: Array[Rocket] = []
var _rubble: Array[Rubble] = []
var _falls: Array[Fall] = []
var _packs: Array[Vector2] = [] # cruisers on their way: (seconds left, which end)
var _next_n := 0
var _round_time := -1.0

var _bodies: SimMath.InstanceBatch
var _trims: SimMath.InstanceBatch
var _near_body: SimMath.InstanceBatch
var _near_trim: SimMath.InstanceBatch
var _near_blades: SimMath.InstanceBatch
var _blades: SimMath.InstanceBatch
var _discs: SimMath.InstanceBatch
var _beams: SimMath.InstanceBatch
var _lamps: SimMath.InstanceBatch
var _streaks: SimMath.InstanceBatch
var _piles: SimMath.InstanceBatch


func _init() -> void:
	id = KIND
	title = TITLE
	like = "rig"
	mechanical = true
	gibs = "rig"
	stats = {
		"hp": HEALTH, "speed": TOP_SPEED, "accel": ACCEL, "turn": 1.5, "radius": 3.6, "half_length": 4.3, "half_width": 1.7,
		"height": 3.0, "mass": 60.0, "damage": 0.0, "scrap": 0.0, "recycles": false,
		"front_armor": 0.0, "side_armor": 0.0, "rear_armor": 0.0,
	}


static func health_of(n: int) -> float:
	return HEALTH * (1.0 + HEALTH_STEP * float(n - 1))


static func name_of(n: int) -> String:
	const NUMERALS: Array[String] = ["", "", " II", " III", " IV", " V", " VI", " VII", " VIII", " IX", " X"]
	return TITLE + (NUMERALS[n] if n < NUMERALS.size() else " %d" % n)


static func by_copy(table: Array, n: int) -> Variant:
	return table[clampi(n - 1, 0, table.size() - 1)]


# --- arriving ---

func arrive(tier: int, ctx: BiomeContext) -> EnemySystem.Enemy:
	var way := ctx.car.heading
	_next_n = tier
	var e := ctx.spawn(KIND, ctx.car.x - sin(way) * 130.0, ctx.car.z - cos(way) * 130.0, way, {
		"keep": true, "always": true, "no_scrap": true, "hp_scale": DevTuning.enemy_health_scale * health_of(tier) / HEALTH,
	})
	_next_n = 0
	if e == null:
		return null
	var c: Copy = e.data
	c.due = Biome.MIDNIGHT + Biome.NEMESIS_EVERY * float(tier - 1)
	ctx.warn_of_place("nemesis", maxf(1.0, c.due - ctx.time), e.x, e.z, true)
	return e


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if _air == null:
		_air = _shaped(0.4, -6.0, 0.01)
		_low = _shaped(3.4, -6.0, 0.01)
	var c := Copy.new()
	c.e = e
	c.n = _next_n if _next_n > 0 else copies.size() + 1
	c.hp = e.hp
	c.due = ctx.time
	c.x = e.x
	c.z = e.z
	c.light = Vector2(ctx.car.x, ctx.car.z)
	c.second = c.light
	c.seen = c.light
	c.sway = float(c.n) * 2.1
	c.rockets = 9.0 + 4.0 * float(c.n % 3)
	e.data = c
	e.keep = true
	e.spec = _air
	copies.append(c)
	ctx.shield(e, true)
	e.shield_hp = 1.0


# Its spec with another body. A half length under zero meets no car, and next
# to no mass moves no raider: both are how it passes over them.
func _shaped(radius: float, half: float, mass: float) -> EnemySystem.EnemySpec:
	var made := EnemySystem.EnemySpec.new(spec.kind, spec.radius, spec.hp, spec.speed, spec.accel, spec.turn, spec.grip, 0.0, 0.0, half, half, mass, 0.0, 0.0, 0.0)
	for property in spec.get_property_list():
		var name: String = property["name"]
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE or ClassDB.class_has_method("FastEnemySpec", "set_" + name):
			if name not in ["script", "radius", "half_length", "half_width", "mass", "damage", "scrap"]:
				made.set(name, spec.get(name))
	made.radius = radius
	return made


# --- every simulated frame ---

func steer(e: EnemySystem.Enemy, _dt: float, _ctx: BiomeContext) -> void:
	var c := e.data as Copy
	if c == null:
		return
	# What the frame's smoke and fire have just taken.
	_settle(c, 0.0 if c.state != LOW and c.state != STALL and c.state != DOWN else _share(c))
	_pin(c)


func _share(c: Copy) -> float:
	match c.state:
		ARRIVE:
			return HIGH_SHARE if _round_time >= c.due else 0.0
		LOW, STALL:
			return 1.0
		DOWN:
			return DOWN_SHARE
	return HIGH_SHARE


func _settle(c: Copy, share: float) -> void:
	if c.dying:
		return # its health is spent, and is not to be given back
	var lost := c.hp - c.e.hp
	if lost > 0.0:
		if c.e.wall_hit_cooldown > 0.3:
			lost = 0.0
		c.hp -= lost * share
		if c.hp <= 1.0:
			c.dying = true
	c.e.hp = maxf(c.hp, 1.0)
	c.e.shield_hp = 1.0


func _pin(c: Copy) -> void:
	c.e.x = c.x
	c.e.z = c.z
	c.e.vx = 0.0
	c.e.vz = 0.0
	c.e.spin = 0.0
	c.e.heading = c.heading


func update(dt: float, ctx: BiomeContext) -> void:
	if ctx.time < _round_time:
		_forget(ctx)
	_round_time = ctx.time
	for i in range(copies.size() - 1, -1, -1):
		var gone := copies[i].e
		if gone.life == EnemySystem.LIFE_GONE or gone.gone:
			copies.remove_at(i)
	_fall(dt, ctx)
	_age_rubble(dt, ctx)
	_fly_rockets(dt, ctx)
	_bring_packs(dt, ctx)
	if copies.is_empty():
		_track.clear()
		return
	_track.append(Vector2(ctx.car.x, ctx.car.z))
	while _track.size() > int(LIGHT_LAG / maxf(dt, 0.001)) + 1:
		_track.pop_front()
	for c in copies.duplicate():
		if c.e.life != EnemySystem.LIFE_ACTIVE:
			continue
		_settle(c, _share(c))
		if c.dying:
			c.e.shield = false
			ctx.hurt_enemy(c.e, 1.0e9)
			continue
		_live(c, dt, ctx)
		_pin(c)
		if c.state != ARRIVE and c.state != DOWN:
			UrbanSound.loop("rotor", clampf(1.3 - ctx.distance_to_car(c.x, c.z) / 90.0, 0.0, 1.0) * (0.8 if c.state == LOW else 0.45))
	_show_bar(ctx)


func _forget(ctx: BiomeContext) -> void:
	copies.clear()
	_rockets.clear()
	_falls.clear()
	_packs.clear()
	_track.clear()
	for pile in _rubble:
		ctx.world.remove_collider(pile.id)
	_rubble.clear()
	strafes = 0
	hits = 0
	hovers = 0
	stalls = 0
	rams = 0
	called = 0
	breathed = 0.0
	breathed_for = 0.0


func _go(c: Copy, state: int) -> void:
	c.state = state
	c.t = 0.0


func _live(c: Copy, dt: float, ctx: BiomeContext) -> void:
	c.t += dt
	c.shot -= dt
	c.ram -= dt
	var e := c.e
	if c.state != LOW and c.state != STALL and c.state != DOWN:
		e.net_timer = 0.0 # nothing is thrown that high
	e.seize_timer = 0.0
	e.keep = true
	if c.state == ARRIVE:
		var way := ctx.car.heading
		c.x = ctx.car.x - sin(way) * 130.0
		c.z = ctx.car.z - cos(way) * 130.0
		c.light = Vector2(ctx.car.x - sin(way) * 60.0, ctx.car.z - cos(way) * 60.0)
		c.hp = e.hp
		if ctx.time >= c.due:
			c.hp = e.max_hp
			e.hp = e.max_hp
			_go(c, HUNT)
			UrbanSound.siren(1.0)
		return
	if ctx.biome.underground:
		ctx.dismiss(e)
		return
	if c.state == HUNT and _car_is_parking(ctx):
		_go(c, LEAVE)
	c.rest -= dt
	c.low_rest -= dt
	_shine(c, dt, ctx)
	match c.state:
		HUNT:
			_hunt(c, dt, ctx)
		SWING:
			_swing(c, dt, ctx)
		RUN:
			_run(c, dt, ctx)
		BANK:
			_fly(c, c.x + sin(c.heading) * 30.0, c.z + cos(c.heading) * 30.0, TOP_SPEED, dt)
			c.roll = SimMath.damp(c.roll, 0.6, 3.0, dt)
			if c.t >= BANK_SECONDS * 0.4:
				_fly(c, ctx.car.x, ctx.car.z + STAND_OFF, TOP_SPEED, dt)
			if c.t >= BANK_SECONDS:
				_go(c, HUNT)
		DESCEND:
			_fly(c, c.spot.x, c.spot.y, TOP_SPEED, dt)
			c.up = move_toward(c.up, LOW_AT, (HIGH_AT - LOW_AT) / DESCEND_SECONDS * dt)
			if c.t >= DESCEND_SECONDS and Vector2(c.x, c.z).distance_to(c.spot) < 6.0 or c.t > DESCEND_SECONDS * 2.0:
				hovers += 1
				c.breath = 0.0
				c.held = 0.0
				c.up = LOW_AT
				e.spec = _low
				_go(c, LOW)
		LOW:
			_hover(c, dt, ctx)
		STALL:
			c.x = SimMath.damp(c.x, c.spot.x, 3.0, dt)
			c.z = SimMath.damp(c.z, c.spot.y, 3.0, dt)
			c.heading += 4.5 * dt * (1.0 - c.t / STALL_SECONDS)
			c.up = LOW_AT * (1.0 - pow(minf(1.0, c.t / STALL_SECONDS), 2.0))
			c.roll = 0.25 * sin(c.t * 9.0)
			if c.t >= STALL_SECONDS:
				_land(c, ctx)
		DOWN:
			c.up = 0.0
			c.roll = SimMath.damp(c.roll, 0.13, 8.0, dt)
			_take_ram(c, ctx)
			if randf() < dt * 14.0:
				ctx.smoke.emit(SmokeSystem.PUFF_DUST, c.x, ctx.ground(c.x, c.z) + 2.6, c.z, SimMath.rand_signed(0.8), 3.4, SimMath.rand_signed(0.8), 0.6, 1.6, 1.2, 0.6, 0.2)
			if c.t >= float(by_copy(DOWN_SECONDS, c.n)):
				_rise(c, 30.0, 26.0, ctx)
		LIFT:
			c.up = lerpf(c.low_from, HIGH_AT, SimMath.smoothstep_f(0.0, 1.0, c.t / LIFT_SECONDS)) if c.t < LIFT_SECONDS else HIGH_AT
			c.roll = SimMath.damp(c.roll, 0.0, 4.0, dt)
			if c.t >= LIFT_SECONDS:
				c.lost = 0.0
				c.low_rest = LOW_REST
				c.exposure = 0.0
				_go(c, HUNT)
		LEAVE:
			c.up += 9.0 * dt
			_fly(c, c.x - 60.0, c.z + 30.0, TOP_SPEED, dt)
			if c.t > 5.0:
				ctx.dismiss(e)
	if c.state != DOWN and c.state != LEAVE:
		_call_in(c, dt, ctx)
	if c.state != LOW and c.state != DOWN and c.state != STALL and c.state != DESCEND and c.state != LIFT:
		c.rockets -= dt
		if c.rockets <= 0.0 and ctx.distance_to_car(c.x, c.z) < 90.0:
			c.rockets = float(by_copy(ROCKETS_EVERY, c.n))
			_demolish(c, ctx)


# Flies at a point, slowing for it, and leans with it. Left far behind, it
# catches up: the car on nitro is faster than it is.
func _fly(c: Copy, x: float, z: float, top: float, dt: float) -> void:
	var dx := x - c.x
	var dz := z - c.z
	var far := sqrt(dx * dx + dz * dz)
	if far > 60.0:
		top += minf(24.0, (far - 60.0) * 0.6)
	var want := minf(top, far * 1.6)
	var tx := dx / maxf(far, 0.01) * want
	var tz := dz / maxf(far, 0.01) * want
	var ax := tx - c.vx
	var az := tz - c.vz
	var change := sqrt(ax * ax + az * az)
	var step := minf(1.0, ACCEL * dt / maxf(change, 0.001))
	c.vx += ax * step
	c.vz += az * step
	c.x += c.vx * dt
	c.z += c.vz * dt
	var fx := sin(c.heading)
	var fz := cos(c.heading)
	c.pitch = SimMath.damp(c.pitch, -clampf((c.vx * fx + c.vz * fz) * 0.008, -0.3, 0.3), 4.0, dt)
	c.roll = SimMath.damp(c.roll, clampf((c.vx * fz - c.vz * fx) * 0.012, -0.4, 0.4), 4.0, dt)


func _face(c: Copy, heading: float, rate: float, dt: float) -> void:
	c.heading += clampf(SimMath.wrap_angle(heading - c.heading), -rate * dt, rate * dt)


# --- the light ---

func _shine(c: Copy, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var density := ctx.smoke.sample_density(car.x, car.z)
	var hidden := density >= HIDDEN_AT
	var was: Vector2 = _track[0] if not _track.is_empty() else Vector2(car.x, car.z)
	if not hidden:
		c.seen = was
	var goal := c.seen
	if hidden:
		# Round and round where it last had it.
		goal += Vector2(sin(ctx.time * 1.3 + c.sway), cos(ctx.time * 1.7 + c.sway)) * 8.0
	elif c.n > 1:
		goal += Vector2(sin(ctx.time * 0.7 + c.sway), cos(ctx.time * 0.9 + c.sway)) * 3.0
	var far := c.light.distance_to(goal)
	c.light = c.light.move_toward(goal, minf(LIGHT_SPEED + maxf(0.0, far - 25.0) * 1.5, far * 6.0) * dt)
	var here := Vector2(car.x, car.z)
	var lit := here.distance_to(c.light) < LIGHT_RADIUS
	if c.n >= SECOND_LIGHT_FROM:
		var street := UrbanLanes.car_street(ctx)
		var way := UrbanLanes.heading_of(Vector2i(street.x, street.y), float(street.z))
		var on := here + Vector2(sin(way), cos(way)) * SECOND_LIGHT_AHEAD + Vector2(cos(way), -sin(way)) * sin(ctx.time * 1.4) * 9.0
		c.second = c.second.move_toward(on, maxf(LIGHT_SPEED * 1.6, c.second.distance_to(on) * 2.0) * dt)
		lit = lit or here.distance_to(c.second) < LIGHT_RADIUS
	if c.state != HUNT:
		return
	c.exposure = clampf(c.exposure + (dt if lit and not hidden else -0.5 * dt), 0.0, LIGHT_FINDS)
	if density >= LOST_AT and here.distance_to(c.light) < LOST_NEAR:
		c.lost += dt
	else:
		c.lost = maxf(0.0, c.lost - dt * 0.6)


func _hunt(c: Copy, dt: float, ctx: BiomeContext) -> void:
	var sway := sin(ctx.time * 0.55 + c.sway) * 13.0
	_fly(c, c.light.x + sway + ctx.car.vx * 0.5, c.light.y + STAND_OFF + float(c.n % 3) * 3.0 + ctx.car.vz * 0.5, TOP_SPEED, dt)
	_face(c, atan2(c.light.x - c.x, c.light.y - c.z), 1.8, dt)
	c.up = SimMath.damp(c.up, HIGH_AT, 1.4, dt)
	if c.lost >= LOST_SECONDS and c.low_rest <= 0.0 and not _one_is_low():
		c.spot = _thickest(ctx)
		c.lost = 0.0
		c.runs.clear()
		_go(c, DESCEND)
		ctx.audio.monster_rumble(0.7)
	elif c.exposure >= LIGHT_FINDS and c.rest <= 0.0:
		c.exposure = 0.0
		_go(c, SWING)
		ctx.audio.warning(false)


func _one_is_low() -> bool:
	for c in copies:
		if c.state >= DESCEND and c.state <= LIFT:
			return true
	return false


# Over a street, where the smoke round the car is thickest.
func _thickest(ctx: BiomeContext) -> Vector2:
	var best := -1.0
	var found := Vector2(ctx.car.x, ctx.car.z)
	for gx in range(-3, 4):
		for gz in range(-3, 4):
			var x := ctx.car.x + float(gx) * 4.0
			var z := ctx.car.z + float(gz) * 4.0
			var density := 0.0
			for off: Vector2 in [Vector2.ZERO, Vector2(2.5, 0.0), Vector2(-2.5, 0.0), Vector2(0.0, 2.5), Vector2(0.0, -2.5)]:
				density += minf(BREATH_CAP, ctx.smoke.sample_density(x + off.x, z + off.y))
			density -= 0.03 * (absf(float(gx)) + absf(float(gz)))
			if density > best:
				best = density
				found = Vector2(x, z)
	var at := UrbanPlan.local(found.x, found.y)
	return UrbanPlan.world_of(UrbanLanes.in_the_street(at.x, at.y, 5.0))


# --- the strafing run ---

func _swing(c: Copy, dt: float, ctx: BiomeContext) -> void:
	var street := UrbanLanes.car_street(ctx)
	var way := UrbanLanes.heading_of(Vector2i(street.x, street.y), float(street.z))
	var x := ctx.car.x - sin(way) * RUN_BEHIND + ctx.car.vx * 0.6
	var z := ctx.car.z - cos(way) * RUN_BEHIND + ctx.car.vz * 0.6
	_fly(c, x, z, RUN_SPEED, dt)
	c.vx += (x - c.x) * dt * 0.8
	c.vz += (z - c.z) * dt * 0.8
	_face(c, way, 3.0, dt)
	if c.t > 1.0 and Vector2(x - c.x, z - c.z).length() < 26.0 or c.t > 3.6:
		_commit(c, street, ctx)


# Paints the lanes. They begin a little behind where the car will be when the
# first round lands, and one of them is down the line it is on.
func _commit(c: Copy, street: Vector3i, ctx: BiomeContext) -> void:
	strafes += 1
	c.runs.clear()
	c.front = -RUN_WARNING * RUN_SPEED
	c.tick = 0.0
	var line := Vector2i(street.x, street.y)
	_mark_run(c, line, float(street.z), ctx, true)
	if c.n >= SECOND_LIGHT_FROM:
		var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
		var u := UrbanLanes.along(line, car.x, car.y)
		var n := UrbanLanes.next_junction(line, u, float(street.z))
		if UrbanLanes.is_junction(line, n) and absf(UrbanLanes.junction_u(line, n) - u) < PAIR_NEAR + absf(ctx.car.speed) * 0.5:
			_mark_run(c, UrbanLanes.crossing(line, n), 1.0 if randf() < 0.5 else -1.0, ctx, false, UrbanLanes.crossing_u(line))
	c.heading = c.runs[0].heading
	_go(c, RUN)
	ctx.audio.warning(true)


func _mark_run(c: Copy, line: Vector2i, dir: float, ctx: BiomeContext, mine: bool, across_at: float = 0.0) -> void:
	var run := Strafe.new()
	run.heading = UrbanLanes.heading_of(line, dir)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	var fx := sin(run.heading)
	var fz := cos(run.heading)
	var at: Vector2
	if mine:
		var ahead := maxf(0.0, ctx.car.vx * fx + ctx.car.vz * fz) * RUN_WARNING - 14.0
		at = Vector2(ctx.car.x + fx * ahead, ctx.car.z + fz * ahead)
	else:
		at = UrbanPlan.world_of(UrbanLanes.point(line, across_at - dir * RUN_LENGTH * 0.45))
	run.x = at.x
	run.z = at.y
	# One lane where the car is, and the rest out to the side with more road.
	var v := car.y - UrbanPlan.row_bz(line.y) if line.x == 1 else car.x - UrbanPlan.column_bx(line.y)
	var right := (-v if line.x == 1 else v) * dir # how far right of the middle the car is
	var side := -1.0 if right > 0.0 else 1.0
	if not mine:
		side = 0.0
	run.lanes.append(side * LANE_ASIDE)
	for n in range(1, int(by_copy(LANES, c.n))):
		if n == 1:
			run.lanes.append(side * (LANE_ASIDE + LANE_APART) if mine else LANE_APART)
		else:
			run.lanes.append(side * (LANE_ASIDE - LANE_APART) if mine else -LANE_APART)
	c.runs.append(run)


func _run(c: Copy, dt: float, ctx: BiomeContext) -> void:
	var run := c.runs[0]
	var fx := sin(run.heading)
	var fz := cos(run.heading)
	c.front += RUN_SPEED * dt
	# Over its own fire, on the line.
	var u := c.front - 20.0
	var x := run.x + fx * u
	var z := run.z + fz * u
	var share := 1.0 - exp(-7.0 * dt)
	c.x += (x - c.x) * share + fx * RUN_SPEED * dt * (1.0 - share)
	c.z += (z - c.z) * share + fz * RUN_SPEED * dt * (1.0 - share)
	c.vx = fx * RUN_SPEED * 0.8
	c.vz = fz * RUN_SPEED * 0.8
	_face(c, run.heading, 4.0, dt)
	c.pitch = SimMath.damp(c.pitch, -0.2, 4.0, dt)
	c.roll = SimMath.damp(c.roll, 0.0, 4.0, dt)
	c.up = SimMath.damp(c.up, HIGH_AT, 2.0, dt)
	c.tick -= dt
	if c.front > 0.0 and c.tick <= 0.0:
		c.tick += RUN_TICK
		for strafe in c.runs:
			_rake(c, strafe, ctx)
		ctx.audio.train_shot(1.0)
	if c.front >= run.length:
		c.runs.clear()
		c.rest = RUN_REST
		c.exposure = 0.0
		_go(c, BANK)


func _rake(c: Copy, run: Strafe, ctx: BiomeContext) -> void:
	var fx := sin(run.heading)
	var fz := cos(run.heading)
	var car := ctx.car
	var along := (car.x - run.x) * fx + (car.z - run.z) * fz
	var across := (car.x - run.x) * fz - (car.z - run.z) * fx
	var under := along > c.front - RUN_FRONT and along < c.front + 1.5
	for lane in run.lanes:
		if under and absf(across - lane) < LANE_WIDTH * 0.5 + 0.9:
			if ctx.hurt_car(RUN_DAMAGE, "curfew_guns", car.x, car.z, true):
				hits += 1
		for back: float in [0.0, 4.0]:
			var x := run.x + fx * (c.front - back) + fz * (lane + SimMath.rand_signed(0.9))
			var z := run.z + fz * (c.front - back) - fx * (lane + SimMath.rand_signed(0.9))
			if ctx.in_view(x, z, 4.0):
				ctx.gibs.sparks(x, ctx.ground(x, z) + 0.2, z, 3, 10.0, fx * 6.0, fz * 6.0)
				ctx.smoke.emit(SmokeSystem.PUFF_DUST, x, ctx.ground(x, z) + 0.3, z, SimMath.rand_signed(1.0), 3.2, SimMath.rand_signed(1.0), 0.4, 1.2, 0.6, 0.7, 0.2)
	for other in ctx.enemies.active:
		if other.data is Copy or other.tier > 0:
			continue
		var ox := other.x - run.x
		var oz := other.z - run.z
		var far := ox * fx + oz * fz
		if far < c.front - RUN_FRONT or far > c.front + 1.5:
			continue
		for lane in run.lanes:
			if absf(ox * fz - oz * fx - lane) < LANE_WIDTH * 0.5 + other.spec.half_width:
				ctx.hurt_enemy(other, 1.0e6)
				break


# --- demolition ---

# A row of rubble across the car's street in front of it, with one way
# through; or, where that would land at a junction, one of the arms leaving it.
func _demolish(c: Copy, ctx: BiomeContext) -> void:
	var street := UrbanLanes.car_street(ctx)
	var line := Vector2i(street.x, street.y)
	var dir := float(street.z)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	if car.x < UrbanPlan.GRID_FROM or car.x > UrbanPlan.WALL_AT:
		return
	var u := UrbanLanes.along(line, car.x, car.y)
	var at := u + dir * clampf(35.0 + ctx.car.speed * 1.5, 60.0, 90.0)
	var n := UrbanLanes.next_junction(line, u + dir * 10.0, dir)
	var gap := true
	if UrbanLanes.is_junction(line, n) and absf(UrbanLanes.junction_u(line, n) - at) < 24.0:
		var middle := UrbanLanes.junction_u(line, n)
		var cross := UrbanLanes.crossing(line, n)
		var cross_u := UrbanLanes.crossing_u(line)
		var arms: Array = []
		for arm: Array in [[line, middle, dir], [cross, cross_u, 1.0], [cross, cross_u, -1.0]]:
			if UrbanLanes.open_run(arm[0], arm[1], arm[2], 60.0) >= 60.0:
				arms.append(arm)
		var shut: Array = arms.pick_random() if arms.size() > 1 else [line, middle, dir]
		gap = arms.size() < 2
		line = shut[0]
		dir = shut[2]
		at = float(shut[1]) + dir * 25.0
	elif UrbanLanes.open_run(line, u, dir, absf(at - u)) < absf(at - u):
		return
	_drop_row(c, line, at, gap, ctx)


func _drop_row(c: Copy, line: Vector2i, u: float, gap: bool, ctx: BiomeContext) -> void:
	var stretch := UrbanLanes.stretch(line, u)
	if not UrbanLanes.exists(line, stretch):
		return
	var half := UrbanPlan.half_of(stretch, line.y) if line.x == 1 else UrbanPlan.CROSS_HALF
	var lane := UrbanLanes.lane_v(line, u)
	var spots := PackedFloat32Array()
	if gap:
		var clear := GAP * 0.5 + RUBBLE_RADIUS
		for side: float in [-1.0, 1.0]:
			var from := lane + side * clear
			while side * from < half - 1.0:
				spots.append(from)
				from += side * RUBBLE_RADIUS * 1.75
	else:
		var count := int(ceil(half * 2.0 / (RUBBLE_RADIUS * 2.0)))
		for n in count:
			spots.append(-half + (float(n) + 0.5) * half * 2.0 / float(count))
	var most := int(by_copy(ROCKETS, c.n))
	for n in maxi(most, mini(spots.size(), most + 2)):
		if spots.is_empty():
			break
		var again := n >= spots.size()
		if again and not gap:
			break
		var v := spots[n % spots.size()]
		var p := UrbanPlan.world_of(UrbanLanes.point(line, u + (0.0 if not again else 5.0 * (1.0 if n % 2 == 0 else -1.0)), v))
		var rocket := Rocket.new()
		rocket.x = p.x
		rocket.z = p.y
		rocket.left = ROCKET_WARNING + float(n) * 0.09
		rocket.from = Vector3(c.x, c.up, c.z)
		_rockets.append(rocket)
	ctx.audio.rocket_launch()


func _fly_rockets(dt: float, ctx: BiomeContext) -> void:
	var fell := false
	for i in range(_rockets.size() - 1, -1, -1):
		var rocket := _rockets[i]
		rocket.left -= dt
		if rocket.left > 0.0:
			continue
		_rockets.remove_at(i)
		fell = true
		if ctx.distance_to_car(rocket.x, rocket.z) < ROCKET_RADIUS + 0.8:
			if ctx.hurt_car(ROCKET_DAMAGE, "curfew_rocket", rocket.x, rocket.z, true, true):
				ctx.shove_car(ctx.car.x - rocket.x, ctx.car.z - rocket.z, 9.0, SimMath.rand_signed(1.5))
		ctx.blast(rocket.x, rocket.z, ROCKET_RADIUS, ROCKET_RAIDERS * ctx.hp_scale)
		while _rubble.size() >= RUBBLE_MOST:
			ctx.world.remove_collider(_rubble[0].id)
			_rubble.remove_at(0)
		var pile := Rubble.new()
		pile.x = rocket.x
		pile.z = rocket.z
		pile.yaw = randf() * TAU
		# Not on top of the car: it is thrown clear of the pile.
		var off := Vector2(ctx.car.x - pile.x, ctx.car.z - pile.z)
		if off.length() < RUBBLE_RADIUS + 1.5:
			var out := off.normalized() if off.length() > 0.1 else Vector2(1.0, 0.0)
			pile.x -= out.x * (RUBBLE_RADIUS + 1.5 - off.length())
			pile.z -= out.y * (RUBBLE_RADIUS + 1.5 - off.length())
		pile.id = ctx.world.add_collider(pile.x, pile.z, RUBBLE_RADIUS)
		_rubble.append(pile)
	if fell:
		ctx.world.refresh_colliders()


func _age_rubble(dt: float, ctx: BiomeContext) -> void:
	var gone := false
	for i in range(_rubble.size() - 1, -1, -1):
		var pile := _rubble[i]
		pile.life -= dt
		if pile.life <= 0.0:
			ctx.world.remove_collider(pile.id)
			ctx.dust(pile.x, pile.z, 2.5, 6, 2.0)
			_rubble.remove_at(i)
			gone = true
	if gone:
		ctx.world.refresh_colliders()


# --- low, and down ---

func _hover(c: Copy, dt: float, ctx: BiomeContext) -> void:
	var netted := c.e.net_timer > 0.0 and c.held < NET_MOST
	if netted:
		c.held += dt
		c.t -= dt # held there for as long as the net lasts, up to a point
	var car := ctx.car
	# It noses about after the car, slowly.
	var to := Vector2(car.x - c.x, car.z - c.z)
	if not netted and to.length() > 5.0:
		c.spot += to.normalized() * 1.6 * dt
	c.x = SimMath.damp(c.x, c.spot.x, 2.0, dt)
	c.z = SimMath.damp(c.z, c.spot.y, 2.0, dt)
	c.vx = 0.0
	c.vz = 0.0
	c.up = LOW_AT + 0.3 * sin(c.t * 3.0)
	c.pitch = SimMath.damp(c.pitch, 0.0, 3.0, dt)
	c.roll = 0.05 * sin(c.t * 2.3)
	_face(c, atan2(to.x, to.y) + PI * 0.5, 1.2, dt) # the gunner sits in the left-hand door
	var density := minf(BREATH_CAP, ctx.smoke.sample_density(c.x, c.z))
	breathed += density * dt
	breathed_for += dt
	c.breath = maxf(0.0, c.breath + (density - BREATH_FADE) * dt)
	if not netted:
		c.wash -= dt
		if c.wash <= 0.0:
			c.wash = WASH_EVERY
			ctx.smoke.shockwave(c.x, c.z, WASH_REACH, WASH_SPEED)
			ctx.dust(c.x, c.z, 5.0, 2, 1.0)
		_push(c, WASH_PUSH * dt * 3.0, 14.0, ctx)
	_gun(c, dt, ctx)
	if c.breath >= float(by_copy(CHOKES_AT, c.n)):
		stalls += 1
		var at := UrbanPlan.local(c.x, c.z)
		c.spot = UrbanPlan.world_of(UrbanLanes.in_the_street(at.x, at.y, 4.8))
		c.wash = 0.0
		_go(c, STALL)
		ctx.audio.screech(1.0, 1.0, 1.0)
		ctx.audio.explosion(0.5, 0.8)
	elif c.t >= LOW_SECONDS:
		_rise(c, WASH_REACH, WASH_SPEED, ctx)


func _push(c: Copy, speed: float, reach: float, ctx: BiomeContext) -> void:
	var off := Vector2(ctx.car.x - c.x, ctx.car.z - c.z)
	if off.length() < reach and off.length() > 0.2:
		ctx.shove_car(off.x, off.y, speed * (1.0 - off.length() / reach))
	for e in ctx.enemies.active:
		var ox := e.x - c.x
		var oz := e.z - c.z
		var far := sqrt(ox * ox + oz * oz)
		if far < reach and far > 0.2 and e.tier == 0:
			e.vx += ox / far * speed * 1.6 * (1.0 - far / reach)
			e.vz += oz / far * speed * 1.6 * (1.0 - far / reach)


func _gun(c: Copy, dt: float, ctx: BiomeContext) -> void:
	c.gunner -= dt
	if c.gunner > 0.0:
		return
	c.gunner = GUNNER_EVERY
	var car := ctx.car
	var far := ctx.distance_to_car(c.x, c.z)
	if far > GUNNER_REACH:
		return
	var blind := ctx.smoke.obscuration_along_ray(c.x, c.z, car.x, car.z) >= 0.25 or ctx.smoke.sample_density(car.x, car.z) >= HIDDEN_AT
	var spread := 6.0 if blind else 0.9 + car.speed * 0.045
	c.shot = 0.12
	c.shot_at = Vector2(car.x + SimMath.rand_signed(spread), car.z + SimMath.rand_signed(spread))
	ctx.gibs.sparks(c.shot_at.x, ctx.ground(c.shot_at.x, c.shot_at.y) + 0.2, c.shot_at.y, 3, 9.0, 0.0, 0.0)
	ctx.audio.train_shot(0.7)
	if c.shot_at.distance_to(Vector2(car.x, car.z)) < 1.5:
		if ctx.hurt_car(GUNNER_DAMAGE, "curfew_gunner", c.shot_at.x, c.shot_at.y, true):
			hits += 1


func _land(c: Copy, ctx: BiomeContext) -> void:
	c.up = 0.0
	c.x = c.spot.x
	c.z = c.spot.y
	c.e.spec = spec
	c.e.net_timer = 0.0
	_go(c, DOWN)
	for other in ctx.enemies.active:
		if other != c.e and Vector2(other.x - c.x, other.z - c.z).length() < 4.5 + other.spec.radius:
			ctx.hurt_enemy(other, CRUSH * ctx.hp_scale)
	ctx.shake(0.9)
	ctx.audio.wreck(1.0, 1.0)
	ctx.audio.thud(1.0)
	ctx.dust(c.x, c.z, 5.0, 18, 4.0)
	ctx.gibs.sparks(c.x, ctx.ground(c.x, c.z) + 0.6, c.z, 40, 20.0, 0.0, 0.0)
	ctx.enemies._grid_valid = false


# Rammed while it is down. What the bumper itself does, the native code deals.
func _take_ram(c: Copy, ctx: BiomeContext) -> void:
	if c.ram > 0.0:
		return
	var dx := c.x - ctx.car.x
	var dz := c.z - ctx.car.z
	var far := sqrt(dx * dx + dz * dz)
	if far > 6.6 or far < 0.1:
		return
	if (ctx.car.vx * dx + ctx.car.vz * dz) / far < RAM_SPEED * 0.85 or ctx.car.speed < RAM_SPEED:
		return
	c.ram = 0.7
	rams += 1
	c.hp -= HEALTH * RAM_SHARE
	c.e.hp = maxf(1.0, c.hp)
	ctx.gibs.sparks((c.x + ctx.car.x) * 0.5, ctx.ground(c.x, c.z) + 1.2, (c.z + ctx.car.z) * 0.5, 36, 24.0, 0.0, 0.0)
	ctx.audio.train_weak_hit(1.0, 0.6, 1.0)
	ctx.shake(0.6)
	c.roll += 0.25


func _rise(c: Copy, reach: float, speed: float, ctx: BiomeContext) -> void:
	c.e.spec = _air
	c.e.net_timer = 0.0
	ctx.smoke.shockwave(c.x, c.z, reach, speed)
	_push(c, 9.0, 16.0, ctx)
	c.low_from = c.up
	ctx.enemies._grid_valid = false
	_go(c, LIFT)
	ctx.audio.monster_rumble(0.8)


# A Longshot's slug has gone down a street. UrbanLongshot.on_slug.
func slug(x: float, z: float, heading: float, length: float, ctx: BiomeContext) -> void:
	for c in copies:
		if c.state != LOW and c.state != STALL and c.state != DOWN:
			continue
		var along := (c.x - x) * sin(heading) + (c.z - z) * cos(heading)
		var across := (c.x - x) * cos(heading) - (c.z - z) * sin(heading)
		if along > 0.0 and along < length + 3.0 and absf(across) < 4.5:
			c.hp -= SLUG_DAMAGE
			c.e.hp = maxf(1.0, c.hp)
			ctx.gibs.sparks(c.x, ctx.ground(c.x, c.z) + c.up + 1.0, c.z, 40, 26.0, sin(heading) * 14.0, cos(heading) * 14.0)
			ctx.audio.train_weak_hit(1.0, 1.0, 1.0)


# --- its cruisers ---

func _call_in(c: Copy, dt: float, ctx: BiomeContext) -> void:
	c.call -= dt
	var quarter := int(floor((1.0 - c.hp / maxf(1.0, c.e.max_hp)) * 4.0))
	if c.call > 0.0 and quarter <= c.called:
		return
	c.called = maxi(c.called, quarter)
	c.call = CALL_EVERY
	called += 1
	UrbanSound.siren(0.8)
	for end: float in [1.0, -1.0]:
		_packs.append(Vector2(CALL_WARNING, end))
		var from := UrbanLanes.down_street(ctx, end, 100.0, 0.0)
		if from != Vector3.INF:
			ctx.warn_of_place("party", CALL_WARNING, from.x, from.y)


func _bring_packs(dt: float, ctx: BiomeContext) -> void:
	for i in range(_packs.size() - 1, -1, -1):
		_packs[i].x -= dt
		if _packs[i].x > 0.0:
			continue
		var end := _packs[i].y
		_packs.remove_at(i)
		var from := UrbanLanes.down_street(ctx, end, 100.0, 0.0)
		if from == Vector3.INF:
			from = UrbanLanes.side_arm(ctx, end, 0.0)
		if from == Vector3.INF:
			continue
		var file: Array[EnemySystem.Enemy] = []
		for _n in CALL_EACH:
			var e := ctx.spawn(UrbanTollmen.CRUISER, from.x, from.y, from.z)
			if e != null:
				file.append(e)
		UrbanLanes.stand_in_file(file, Vector2(from.x, from.y), from.z, 2, 6.5, 4.6, ctx)


func _car_is_parking(ctx: BiomeContext) -> bool:
	for outpost: Dictionary in Route.outposts():
		if not bool(outpost.get("open", false)):
			continue
		var centre := Route.outpost_centre(outpost)
		if ctx.distance_to_car(centre.x - Route.OUTPOST_HALF_LENGTH, centre.y) < PARK_RANGE:
			return true
	return false


# --- the end of one ---

func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var c := e.data as Copy
	if c == null:
		return
	var fall := Fall.new()
	fall.x = c.x
	fall.y = maxf(0.2, c.up)
	fall.z = c.z
	fall.vx = c.vx * 0.5
	fall.vz = c.vz * 0.5
	fall.heading = c.heading
	_falls.append(fall)
	ctx.gibs.sparks(c.x, ctx.ground(c.x, c.z) + c.up, c.z, 50, 24.0, c.vx, c.vz)
	ctx.audio.explosion(1.0, 1.0)
	var worth := 0.0
	for i in JACKPOT_LEVELS:
		worth += Upgrades.scrap_needed(int(ctx.main._level) + i)
	var at := UrbanPlan.local(c.x, c.z)
	var spot := UrbanPlan.world_of(UrbanLanes.in_the_street(at.x, at.y, 2.0))
	ctx.combat.drop_pickup("scrap", spot.x, spot.y, JACKPOT_PIECES, worth / float(JACKPOT_PIECES))


func _fall(dt: float, ctx: BiomeContext) -> void:
	for i in range(_falls.size() - 1, -1, -1):
		var fall := _falls[i]
		fall.t += dt
		fall.y -= (4.0 + 16.0 * fall.t) * dt
		fall.x += fall.vx * dt
		fall.z += fall.vz * dt
		fall.heading += 6.0 * dt
		if randf() < dt * 40.0:
			ctx.smoke.emit(SmokeSystem.PUFF_FIRE, fall.x, ctx.ground(fall.x, fall.z) + fall.y + 1.0, fall.z, 0.0, 2.0, 0.0, 0.8, 1.6, 0.6, 0.9, 0.5)
		if fall.y > 0.0:
			continue
		_falls.remove_at(i)
		for n in 4:
			var a := TAU * float(n) / 4.0
			ctx.blast(fall.x + sin(a) * 3.0, fall.z + cos(a) * 3.0, 7.0, 400.0 * ctx.hp_scale)
		ctx.shake(1.0)


# --- showing it ---

func _show_bar(ctx: BiomeContext) -> void:
	var shown: Copy = null
	for c in copies:
		if c.state == ARRIVE:
			continue
		if c.state == LOW or c.state == STALL or c.state == DOWN:
			shown = c
			break
		if shown == null:
			shown = c
	if shown == null:
		return
	var second := -1.0
	if shown.state == LOW:
		second = clampf(shown.breath / float(by_copy(CHOKES_AT, shown.n)), 0.0, 1.0)
	elif shown.state == STALL or shown.state == DOWN:
		second = 1.0
	ctx.boss_bar(name_of(shown.n), shown.hp / maxf(1.0, shown.e.max_hp), second)


func build(_ctx: BiomeContext) -> void:
	_bodies = add_batch(_body_mesh(), MOST + 2)
	_trims = add_batch(_trim_mesh(), MOST + 2, true)
	var blade := ModelKit.new().box(Vector3(0.34, 0.07, ROTOR * 2.0), Vector3.ZERO, EDGE).box(Vector3(ROTOR * 2.0, 0.07, 0.34), Vector3.ZERO, EDGE).build()
	_blades = add_batch(blade, MOST + 2)
	_near_body = _over(_body_mesh(), BiomeDirector.body_material, 3)
	_near_trim = _over(_trim_mesh(), BiomeDirector.glow_material, 4)
	_near_blades = _over(blade, BiomeDirector.body_material, 5)
	_lamps = add_batch(ModelKit.new().box(Vector3.ONE, Vector3.ZERO, Color.WHITE).build(), MOST * 6, true, true)
	_piles = add_batch(_rubble_mesh(), RUBBLE_MOST)
	_streaks = add_batch(ModelKit.new().box(Vector3.ONE, Vector3.ZERO, Color.WHITE).build(), 48, true, true)
	var disc := CylinderMesh.new()
	disc.top_radius = ROTOR
	disc.bottom_radius = ROTOR
	disc.height = 0.05
	disc.radial_segments = 20
	disc.rings = 1
	_discs = _haze(disc, Color(0.6, 0.7, 0.85, 0.045), MOST + 2, false)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.03
	beam.bottom_radius = 1.0
	beam.height = 1.0
	beam.radial_segments = 14
	beam.rings = 1
	beam.cap_top = false
	beam.cap_bottom = false
	_beams = _haze(beam, Color(0.75, 0.85, 1.0, 0.05), MOST * 2, true)


# A batch drawn over everything: the smoke it comes down into must not hide
# it. Its parts are stood in the mesh from the lowest up.
func _over(mesh: Mesh, like_material: Material, priority: int) -> SimMath.InstanceBatch:
	var material := like_material.duplicate() as StandardMaterial3D
	material.next_pass = null
	material.no_depth_test = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = priority
	var batch := SimMath.InstanceBatch.new(_stage, mesh, material, 2, false, false, "UrbanCurfew_over_%d" % _batches.size())
	_batches.append(batch)
	return batch


func _haze(mesh: Mesh, color: Color, most: int, adds: bool) -> SimMath.InstanceBatch:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if adds else BaseMaterial3D.BLEND_MODE_MIX
	material.cull_mode = BaseMaterial3D.CULL_DISABLED if not adds else BaseMaterial3D.CULL_BACK
	material.albedo_color = color
	material.disable_fog = true
	var batch := SimMath.InstanceBatch.new(_stage, mesh, material, most, false, false, "UrbanCurfew_haze_%d" % _batches.size())
	_batches.append(batch)
	return batch


# How high the roof under a point stands, 0 in a street.
static func roof_under(x: float, z: float) -> float:
	var at := UrbanPlan.local(x, z)
	for slab in UrbanPlan.slabs_near(at.x, at.y, 1.0):
		if absf(at.x - slab.bx) < slab.hx and absf(at.y - slab.bz) < slab.hz:
			return slab.high
	return 0.0


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var c := e.data as Copy
	if c != null and c.state != ARRIVE:
		_draw_body(c.x, ctx.ground(c.x, c.z) + c.up, c.z, c.heading, c.pitch, c.roll, time_s, c.state == DOWN, c.state >= DESCEND and c.state <= DOWN)


func _draw_body(x: float, y: float, z: float, heading: float, pitch: float, roll: float, time_s: float, still: bool, near: bool) -> void:
	(_near_body if near else _bodies).push(x, y, z, heading, pitch, roll)
	(_near_trim if near else _trims).push(x, y, z, heading, pitch, roll)
	(_near_blades if near else _blades).push(x, y + 3.0, z, time_s * (4.0 if still else 23.0))
	if not still:
		_discs.push(x, y + 3.02, z)
	# The strobe on the tail, and the cabin's own light.
	var fx := sin(heading)
	var fz := cos(heading)
	var beat := fmod(time_s * 2.4, 1.0)
	var strobe := RED if beat < 0.5 else BLUE
	_lamps.push(x - fx * 6.3, y + 3.9, z - fz * 6.3, heading, 0.0, 0.0, 0.7, 0.55, 0.7)
	_lamps.tint(strobe * (1.0 if fmod(beat, 0.5) < 0.3 else 0.25))
	for side: float in [-1.0, 1.0]:
		_lamps.push(x + fz * side * 1.35 - fx * 0.3, y + 1.2, z - fx * side * 1.35 - fz * 0.3, heading, 0.0, 0.0, 0.18, 0.6, 1.3)
		_lamps.tint(Color(0.9, 0.35, 0.16))


func draw(time_s: float, ctx: BiomeContext) -> void:
	for fall in _falls:
		_draw_body(fall.x, ctx.ground(fall.x, fall.z) + fall.y, fall.z, fall.heading, -0.4, 0.5, time_s, true, false)
	for c in copies:
		if c.state != ARRIVE and c.e.life == EnemySystem.LIFE_ACTIVE:
			_draw_signs(c, time_s, ctx)
	for rocket in _rockets:
		ctx.mark(rocket.x, rocket.z, ROCKET_RADIUS, clampf(rocket.left / ROCKET_WARNING, 0.0, 1.0), Color(1.0, 0.3, 0.12))
		UrbanGlow.pool(rocket.x, rocket.z, ROCKET_RADIUS, RED * 0.5, 0.6)
		if rocket.left < 0.8:
			var u := 1.0 - rocket.left / 0.8
			_streak(rocket.from.lerp(Vector3(rocket.x, 0.0, rocket.z), u), rocket.from.lerp(Vector3(rocket.x, 0.0, rocket.z), minf(1.0, u + 0.12)), 0.5, TRACER, ctx)
	for pile in _rubble:
		if ctx.in_view(pile.x, pile.z, 6.0):
			var sunk := SimMath.saturate(1.0 - pile.life)
			_piles.push(pile.x, ctx.ground(pile.x, pile.z) - sunk * 3.0, pile.z, pile.yaw)
			UrbanGlow.pool(pile.x, pile.z, 4.8, Color(1.0, 0.4, 0.12) * (0.55 * SimMath.saturate((pile.life - 14.0) / 11.0) + 0.12))


# What tells the driver where it is and what it means to do.
func _draw_signs(c: Copy, time_s: float, ctx: BiomeContext) -> void:
	var ground := ctx.ground(c.x, c.z)
	var low := c.state == LOW or c.state == STALL
	# The circle under it, always.
	var lift := roof_under(c.x, c.z) if not low and c.state != DOWN else 0.0
	if c.state != DOWN:
		UrbanGlow.ring(c.x, c.z, ROTOR, Color(1.0, 0.85, 0.8, 0.9) if low else Color(1.0, 0.3, 0.26, 0.8), 0.5 if low else 0.32, 2.2, time_s * 5.0, lift, true)
	if low:
		# How much it has breathed: the circle fills from the middle.
		var full := clampf(c.breath / float(by_copy(CHOKES_AT, c.n)), 0.0, 1.0)
		if full > 0.02:
			UrbanGlow.ring(c.x, c.z, ROTOR * full, Color(1.0, 0.5, 0.1, 0.8), 0.6, 0.0, 0.0, 0.0, true)
		UrbanGlow.pool(c.x, c.z, 12.0, Color(0.5, 0.5, 0.55), 0.2)
	elif c.state == DOWN:
		UrbanGlow.pool(c.x, c.z, 11.0, Color(1.0, 0.45, 0.15) * (0.8 + 0.2 * sin(time_s * 15.0)), 0.1)
		UrbanGlow.ring(c.x, c.z, 6.6 + 0.4 * sin(time_s * 6.0), Color(1.0, 0.75, 0.2, 0.9), 0.4, 0.0, 0.0, 0.0, true)
	if c.state != DOWN and c.state != STALL and c.state != LEAVE and not low:
		var found := c.exposure / LIGHT_FINDS
		_beam(Vector3(c.x, ground + c.up, c.z), c.light, found, c.heading, ctx)
		if c.n >= SECOND_LIGHT_FROM:
			_beam(Vector3(c.x, ground + c.up, c.z), c.second, found, c.heading, ctx)
	for run in c.runs:
		var fx := sin(run.heading)
		var fz := cos(run.heading)
		var done := maxf(0.0, c.front)
		for lane in run.lanes:
			var x := run.x + fz * lane
			var z := run.z - fx * lane
			UrbanGlow.strip(x + fx * done, z + fz * done, run.heading, run.length - done, LANE_WIDTH, Color(1.0, 0.1, 0.06, 0.62 + 0.25 * sin(time_s * 26.0)), 4.0, done, true)
			if c.front > 0.0:
				UrbanGlow.strip(x + fx * maxf(0.0, done - RUN_FRONT), z + fz * maxf(0.0, done - RUN_FRONT), run.heading, minf(RUN_FRONT, done), LANE_WIDTH * 0.8, Color(1.0, 0.9, 0.55, 0.9))
		if c.front > -8.0 and run == c.runs[0]:
			for lane in run.lanes:
				var jump := fmod(time_s * 13.0 + lane, 1.0) * 6.0
				_streak(Vector3(c.x, c.up, c.z).lerp(Vector3(run.x + fx * (done - jump) + fz * lane, 0.0, run.z + fz * (done - jump) - fx * lane), 0.55), Vector3(run.x + fx * (done - jump) + fz * lane, 0.0, run.z + fz * (done - jump) - fx * lane), 0.24, TRACER, ctx)
	if c.shot > 0.0:
		_streak(Vector3(c.x, c.up + 0.8, c.z).lerp(Vector3(c.shot_at.x, 0.2, c.shot_at.y), 0.3), Vector3(c.shot_at.x, 0.2, c.shot_at.y), 0.2, TRACER, ctx)


func _beam(from: Vector3, to: Vector2, found: float, heading: float, ctx: BiomeContext) -> void:
	var colour := BEAM.lerp(FOUND, found)
	UrbanGlow.pool(to.x, to.y, LIGHT_RADIUS, colour * (0.42 + 0.2 * found), 0.9)
	var nose := Vector3(from.x + sin(heading) * 3.4, from.y + 0.2, -(from.z + cos(heading) * 3.4))
	var foot := Vector3(to.x, ctx.ground(to.x, to.y), -to.y)
	var down := nose - foot
	var length := down.length()
	if length < 1.0:
		return
	var up := down / length
	var side := up.cross(Vector3.FORWARD).normalized()
	var front := side.cross(up)
	_beams.push_transform(Transform3D(Basis(side * LIGHT_RADIUS, down, front * LIGHT_RADIUS), (nose + foot) * 0.5))


# A line of light between two points: (x, metres over the ground, z).
func _streak(a: Vector3, b: Vector3, thick: float, colour: Color, ctx: BiomeContext) -> void:
	var middle := (a + b) * 0.5
	if not ctx.in_view(middle.x, middle.z, 20.0):
		return
	var way := b - a
	var flat := sqrt(way.x * way.x + way.z * way.z)
	_streaks.push(middle.x, ctx.ground(middle.x, middle.z) + middle.y, middle.z, atan2(way.x, way.z), -atan2(way.y, flat), 0.0, thick, thick, way.length())
	_streaks.tint(colour)


static func _body_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit \
			.box(Vector3(0.16, 0.16, 4.2), Vector3(side * 1.15, 0.08, 0.6), EDGE) \
			.box(Vector3(0.12, 0.6, 0.12), Vector3(side * 1.05, 0.4, 1.6), EDGE) \
			.box(Vector3(0.12, 0.6, 0.12), Vector3(side * 1.05, 0.4, -0.4), EDGE)
	kit.box(Vector3(0.5, 0.5, 0.8), Vector3(0.0, 0.62, 2.9), Color(0.95, 0.97, 1.0))
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.62, 0.62, 1.7, 6, Vector3(side * 2.2, 1.0, 0.3), EDGE, Vector3(PI * 0.5, 0.0, 0.0))
	return kit \
		.box(Vector3(5.0, 0.22, 1.1), Vector3(0.0, 1.35, 0.1), EDGE) \
		.box(Vector3(1.9, 1.1, 1.6), Vector3(0.0, 1.35, 3.0), BLACK, Vector3(0.18, 0.0, 0.0)) \
		.box(Vector3(0.8, 0.9, 4.4), Vector3(0.0, 1.9, -3.6), BLACK) \
		.box(Vector3(2.3, 1.9, 4.2), Vector3(0.0, 1.5, 0.4), BLACK) \
		.box(Vector3(1.7, 0.8, 1.3), Vector3(0.0, 2.05, 2.5), GLASS, Vector3(0.35, 0.0, 0.0)) \
		.box(Vector3(3.3, 0.14, 1.1), Vector3(0.0, 2.0, -5.0), BLACK) \
		.box(Vector3(1.5, 0.7, 2.6), Vector3(0.0, 2.6, -0.2), EDGE) \
		.box(Vector3(0.22, 2.0, 1.1), Vector3(0.0, 2.8, -6.0), BLACK, Vector3(-0.3, 0.0, 0.0)) \
		.box(Vector3(0.3, 0.5, 0.3), Vector3(0.0, 2.95, 0.0), EDGE) \
		.build()


static func _trim_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit \
			.box(Vector3(0.14, 0.1, 4.3), Vector3(side * 1.12, 2.46, 0.4), TRIM) \
			.box(Vector3(0.12, 0.1, 4.0), Vector3(side * 0.4, 2.37, -3.4), TRIM) \
			.box(Vector3(0.12, 0.1, 1.1), Vector3(side * 2.5, 1.5, 0.1), TRIM)
	kit.box(Vector3(2.3, 0.1, 0.14), Vector3(0.0, 2.46, 2.5), TRIM)
	# 00:00 across the tailplane, for the camera above it.
	for n in 4:
		UrbanTollmen.number(kit, 0, Vector3([-1.25, -0.6, 0.6, 1.25][n], 2.1, -5.0), 0.8, UrbanTollmen.WHITE)
	for up: float in [-0.18, 0.18]:
		kit.box(Vector3(0.16, 0.05, 0.16), Vector3(0.0, 2.1, -5.0 + up), UrbanTollmen.WHITE)
	return kit.build()


static func _rubble_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	var grey := Color(0.5, 0.48, 0.46)
	var dark := Color(0.34, 0.33, 0.34)
	var brick := Color(0.55, 0.3, 0.24)
	kit.blob(RUBBLE_RADIUS, Vector3(0.0, 0.1, 0.0), dark, Vector3(1.0, 0.42, 1.0), 0.3, 21, 1)
	for n in 11:
		var a := TAU * float(n) / 11.0 + 0.4 * sin(float(n) * 5.0)
		var r := 0.8 + 1.9 * absf(sin(float(n) * 2.7))
		kit.box(
			Vector3(1.2 + 0.5 * sin(float(n)), 0.5 + 0.3 * absf(cos(float(n))), 0.9), Vector3(sin(a) * r, 1.25 - r * 0.3, cos(a) * r),
			[grey, brick, dark][n % 3], Vector3(0.5 * sin(float(n) * 3.0), a, 0.4 * cos(float(n))),
		)
	return kit.build()
