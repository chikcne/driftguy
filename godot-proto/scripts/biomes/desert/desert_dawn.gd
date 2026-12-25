class_name DesertDawn
extends BiomeCreature

# False Dawn, the Desert's nemesis (design/biomes/desert.md, section 5): a
# black war tractor with a sun on its prow. It comes out of the west at
# midnight and its light is strong enough to throw the car's shadow ahead of
# the car.
#
# One attack to dodge: it stalks on the car's quarter, locks (a lane is drawn
# on the ground), then runs the lane at 64 m/s without steering. One moment
# to hurt it: it takes a fifth of everything while armoured (disc blazing,
# furnace dull), all of it while SPENT after a charge and half as much again
# while STUNNED from charging into something hard (disc dark, furnace and
# vents flaring). One answer to smoke: a horn that blows it away.
#
#   ARRIVE --the hour--> STALK --charge timer spent, holds the lock token--> LOCK --lock time--> CHARGE
#   CHARGE --hits hard scenery, the train or another Dawn--> STUNNED --3.0 s--> STALK
#   CHARGE --120 m run, or hits the car--> SPENT --2.6 s--> STALK  (or LOCK again: second wind)
#   STALK --horn timer spent and smoke on or near it--> HORN --1.0 s--> STALK
#   any --the car is at an open outpost's gate--> LEAVE --off screen--> gone
#
# A copy joins every four minutes, each harder (the tables below). The
# western light is the world's own sun turned round (WorldLook.relight): a
# second directional light would double the painted ground's brightness.

const KIND := "desert_dawn"

const ARRIVE := 0
const STALK := 1
const LOCK := 2
const CHARGE := 3
const SPENT := 4
const STUNNED := 5
const HORN := 6
const LEAVE := 7

const HEALTH := 45000.0
const HEALTH_STEP := 1.35 # each copy has this much more
const HEALTH_MOST := 200000.0
const CHARGE_DAMAGE: Array[float] = [60.0, 70.0, 80.0, 90.0, 100.0]
const LOCK_SECONDS: Array[float] = [1.4, 1.25, 1.1, 1.0, 1.0]
const STALK_SPEED: Array[float] = [36.0, 37.5, 39.0, 40.5, 42.0]
const CHARGE_WAIT: Array[float] = [7.0, 6.5, 6.0, 5.5, 5.0]
const HORN_WAIT: Array[float] = [14.0, 14.0, 10.0, 10.0, 10.0]
const BEAM_COLORS: Array[Color] = [
	Color(1.0, 0.9, 0.62), Color(1.0, 0.7, 0.28), Color(1.0, 0.42, 0.16), Color(0.95, 0.14, 0.12), Color(0.95, 0.14, 0.12),
]

const ARMOURED := 0.2 # the share of damage it takes with the disc lit
const OPEN := 1.0 # SPENT
const STUNNED_OPEN := 1.5
const WALL_HIT_FRESH := 0.3 # FastEnemy.wall_hit_cooldown is set to 0.35 by a hit on hard scenery

const ARRIVE_ASTERN := 180.0
const CLOSING_SPEED := 48.0 # while more than FAR from the car
const FAR := 120.0
const STALK_RANGE := 58.0 # it holds 45-70 m off
const QUARTER := 2.44 # 140 degrees off the car's travel heading
const TURN := 1.5 # rad/s
const ACCEL := 22.0
const BRAKE := 34.0

const LOCK_FIXED := 0.5 # the lane stops swinging this long before the charge
const LOCK_LEAD := 0.5 # while stalking it looks this far ahead of the car
const LEAD_MOST := 1.7 # seconds of its run it will aim ahead for: most of the lane
const TURN_READ_MOST := 0.9 # rad/s of the car's turn it will believe
const LOCK_RANGE := 80.0 # no lock from further off: its lane would end short of a car running from it
const LOCK_TOKEN := 2.0 # seconds between any two Dawns' locks
const SECOND_LOCK := 0.8
const SECOND_FIXED := 0.4
const LANE_LENGTH := 120.0
const LANE_WIDTH := 6.0
const CHARGE_SPEED := 64.0
const SPENT_SECONDS := 2.6
const STUN_SECONDS := 3.0
const CRASH_DAMAGE := 600.0
const LANE_HOLD := 10.0 # m/s it steers back to its lane after being shouldered aside
const HARD_RADIUS := 2.6 # scenery at least this big stops it: a spire, a big rock
const CAR_THROW := 16.0
const CAR_SPIN := 3.0

const HORN_SECONDS := 1.0
const HORN_RADIUS := 22.0
const HORN_REACH := 26.0
const HORN_THROW := 12.0
const HORN_DAMAGE := 15.0
const HORN_BLIND := 0.3
const HORN_SMOKE := 0.3

const SIGHT_LOST := 0.25 # obscuration along the line from disc to car
const BEAM_LENGTH := 70.0
const BEAM_HALF_ANGLE := 0.157 # 9 degrees
const BEAM_LOCKED_HALF_ANGLE := 0.0436 # 2.5
const BEAM_BRIGHTNESS := 0.5
const RALLY_HOLD := 0.6

const PARK_RANGE := 150.0
const LEAVE_SPEED := 9.0
const BUMP_SAFE := 7.0 # m/s: under the speed at which scenery hurts an enemy
const DODGES: Array[float] = [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95, 1.3, -1.3]

const LIGHT_RISE := 30.0 # the light comes up this long before the hour
const LIGHT_FADE := 5.0
# The painted ground is lit by "ground_light" and not by the sun, so the
# mood carries both: a low warm sun for the scenery and its shadows, and
# ground a little under half as bright as by day for the shadows to lie on.
const LIGHT := {
	"sun_color": Color(1.0, 0.82, 0.55),
	"sun_energy": 0.5,
	"sun_elevation_deg": 6.0,
	"shadow_opacity": 1.0,
	"ambient_color": Color(0.55, 0.42, 0.5),
	"ambient_energy": 0.55,
	"haze": Color(0.13, 0.08, 0.06),
	"ground_light": Color(0.44, 0.31, 0.17),
	"shadow_pigment": Color(0.03, 0.03, 0.1),
	"scenery_shadow_fill": Color(0.01, 0.012, 0.06),
	"unlit_tint": Color(0.6, 0.48, 0.42),
}
const JACKPOT_LEVELS := 4
const JACKPOT_PIECES := 16
const MOST := 6

const HULL := Color("#131114")
const HULL_LIGHT := Color("#221e22")
const GILT := Color("#c79a3c")
const DISC_LIT := Color(1.0, 0.93, 0.7)
const DISC_DARK := Color(0.1, 0.085, 0.07)
const FURNACE_DULL := Color(0.3, 0.08, 0.03)
const FURNACE_HOT := Color(1.0, 0.5, 0.1)
const LANE_GOLD := Color(1.0, 0.88, 0.55)
const LANE_RED := Color(0.95, 0.16, 0.1)


class Copy:
	extends RefCounted
	var e: EnemySystem.Enemy
	var n := 1 # which copy it is: 1 at 30:00
	var state := ARRIVE
	var t := 0.0 # seconds in the state
	var due := 0.0 # the round clock it arrives on
	var hp := 0.0 # its health a frame ago, for the armour
	var side := 1.0 # which quarter it stalks on
	var charge_wait := 0.0
	var horn_wait := 0.0
	var speed := 0.0
	var lock_for := 0.0
	var fixed_for := 0.0
	var lane_x := 0.0
	var lane_z := 0.0
	var lane_heading := 0.0
	var lane_fixed := false
	var seen_x := 0.0 # where it last saw the car
	var seen_z := 0.0
	var sees := true
	var look_wait := 0.0
	var run := 0.0 # metres charged
	var second_wind := false # this charge is followed by another
	var open := 0.0 # 0 armoured, 1 open: what the disc and furnace show
	var lamps := 1.0
	var beam_heading := 0.0
	var beam_half := BEAM_HALF_ANGLE
	var hit := false # this charge has hit the car
	var dying := false # its health is spent: update() ends it
	var dodge := 0.0 # radians off its line, round scenery
	var dodge_wait := 0.0


var _car_course := 0.0
var _car_turn := 0.0
var _turn_read_at := -1.0
var copies: Array[Copy] = []
# For the tools: what has happened since the round began.
var charges := 0
var stuns := 0
var horns := 0
var car_hits := 0

var _hulls: SimMath.InstanceBatch
var _discs: SimMath.InstanceBatch
var _furnaces: SimMath.InstanceBatch
var _flames: SimMath.InstanceBatch
var _beams: Array[MeshInstance3D] = []
var _beam_mats: Array[ShaderMaterial] = []
var _next_n := 0
var _lock_free_at := 0.0
var _light := 0.0
var _light_heading := PI # the bearing of the light from the car: west
var _lit := false
var _sweep := 0.0
var _crushed: Array[EnemySystem.Enemy] = []
var _near: Array[EnemySystem.Enemy] = []
var _round_time := -1.0


func _init() -> void:
	id = KIND
	title = "False Dawn"
	like = "rig"
	mechanical = true
	gibs = "rig"
	# It rams for nothing: only the charge hurts, and that is dealt here.
	stats = {
		"hp": HEALTH, "speed": CLOSING_SPEED, "accel": ACCEL, "turn": TURN, "radius": 4.2,
		"half_length": 6.5, "half_width": 2.2, "height": 4.6, "mass": 8.0, "damage": 0.0, "scrap": 0.0,
	}


static func _at(table: Array, n: int) -> Variant:
	return table[clampi(n - 1, 0, table.size() - 1)]


static func health_of(n: int) -> float:
	return minf(HEALTH * pow(HEALTH_STEP, float(n - 1)), HEALTH_MOST)


# --- arriving ---

# Called by the Desert when the director's clock says a copy is due, a few
# seconds early. It is put astern, out of sight and out of harm, and let go
# on the hour.
func arrive(tier: int, ctx: BiomeContext) -> EnemySystem.Enemy:
	var back := _car_heading(ctx) + PI
	var x := ctx.car.x + sin(back) * ARRIVE_ASTERN
	var z := ctx.car.z + cos(back) * ARRIVE_ASTERN
	_next_n = tier
	var e := ctx.spawn(KIND, x, z, back + PI, {
		"keep": true, "always": true, "no_scrap": true, "hp_scale": DevTuning.enemy_health_scale * health_of(tier) / HEALTH,
	})
	_next_n = 0
	if e == null:
		return null
	var c: Copy = e.data
	c.due = Biome.MIDNIGHT + Biome.NEMESIS_EVERY * float(tier - 1)
	if ctx.time < c.due:
		ctx.shield(e, true)
	return e


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var c := Copy.new()
	c.e = e
	c.n = _next_n if _next_n > 0 else copies.size() + 1
	c.hp = e.hp
	c.due = ctx.time
	# The first two take the rear quarters, the third dead astern, the rest
	# come round ahead on alternate sides.
	c.side = 1.0 if c.n % 2 == 1 else -1.0
	c.charge_wait = float(_at(CHARGE_WAIT, c.n))
	c.horn_wait = float(_at(HORN_WAIT, c.n)) * 0.5
	c.seen_x = ctx.car.x
	c.seen_z = ctx.car.z
	c.beam_heading = e.heading
	e.data = c
	e.keep = true
	copies.append(c)


static func _car_heading(ctx: BiomeContext) -> float:
	var car := ctx.car
	if car.vx * car.vx + car.vz * car.vz > 25.0:
		return atan2(car.vx, car.vz)
	return car.heading


# --- one copy, every simulated frame ---

func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var c := e.data as Copy
	if c == null:
		return
	if c.dying:
		return
	if c.state != ARRIVE:
		_armour(e, c, ctx)
	e.rally_timer = 0.0 # the drummers' beat is not for it
	e.keep = true # it is never recycled for being far behind: the director clears this on a nemesis
	c.t += dt
	var car := ctx.car
	var to_car_x := car.x - e.x
	var to_car_z := car.z - e.z
	var range_to_car := sqrt(to_car_x * to_car_x + to_car_z * to_car_z)
	_watch(e, c, dt, ctx)
	var want_open := 0.0

	if c.state != LEAVE and c.state != ARRIVE and _car_is_parking(ctx):
		_go(c, LEAVE)

	match c.state:
		ARRIVE:
			# Held astern of the car until the hour.
			var back := _car_heading(ctx) + PI
			e.x = car.x + sin(back) * ARRIVE_ASTERN
			e.z = car.z + cos(back) * ARRIVE_ASTERN
			e.heading = back + PI
			e.vx = 0.0 # it is carried, not driven: nothing to run into
			e.vz = 0.0
			c.speed = car.speed
			c.hp = e.hp
			if ctx.time >= c.due:
				_go(c, STALK)
				ctx.audio.train_horn()
			return
		STALK:
			c.charge_wait -= dt
			c.horn_wait -= dt
			var spot := _stalk_spot(c, ctx)
			var top := CLOSING_SPEED if range_to_car > FAR else float(_at(STALK_SPEED, c.n))
			_drive(e, c, dt, spot.x + car.vx * 0.6, spot.y + car.vz * 0.6, top, ctx)
			if c.horn_wait <= 0.0 and (e.blind >= HORN_BLIND or ctx.smoke.sample_density(e.x, e.z) > HORN_SMOKE):
				_go(c, HORN)
				ctx.audio.train_horn()
			elif c.charge_wait <= 0.0 and range_to_car < LOCK_RANGE and ctx.time >= _lock_free_at:
				_begin_lock(c, float(_at(LOCK_SECONDS, c.n)), LOCK_FIXED, ctx)
				c.second_wind = c.n >= 3 or (c.n == 2 and randf() < 0.5)
		LOCK:
			# It slows and squares up to the lane. The lane swings with the car
			# until it is fixed; a car it cannot see is aimed at where it was.
			if not c.lane_fixed:
				_aim(e, c, ctx)
				if c.t >= c.lock_for - c.fixed_for:
					c.lane_fixed = true
			_turn(e, c.lane_heading, 3.2 * dt)
			c.speed = move_toward(c.speed, 6.0, BRAKE * dt)
			_roll(e, c)
			if c.t >= c.lock_for:
				e.heading = c.lane_heading
				c.run = 0.0
				c.hit = false
				c.speed = CHARGE_SPEED
				charges += 1
				_go(c, CHARGE)
				ctx.audio.train_rev(1.0, ctx.loudness(e.x, e.z))
		CHARGE:
			# It carries itself down its lane and has no velocity of its own.
			# The native code takes a share of an enemy's full health for
			# meeting scenery at speed, so a pebble would kill it; carried,
			# lesser scenery only shoulders it aside, and it steers back.
			var fx := sin(c.lane_heading)
			var fz := cos(c.lane_heading)
			var off := (e.x - c.lane_x) * fz - (e.z - c.lane_z) * fx
			var back := clampf(-off, -LANE_HOLD * dt, LANE_HOLD * dt)
			e.heading = c.lane_heading
			c.speed = CHARGE_SPEED
			e.vx = 0.0
			e.vz = 0.0
			e.x += fx * CHARGE_SPEED * dt + fz * back
			e.z += fz * CHARGE_SPEED * dt - fx * back
			c.run += CHARGE_SPEED * dt
			if _charge_hits_car(e, c, ctx):
				_end_charge(e, c, ctx)
			elif _charge_hits_something_hard(e, c, ctx):
				_stun(c, ctx)
			elif c.run >= LANE_LENGTH:
				_end_charge(e, c, ctx)
		SPENT:
			want_open = 1.0
			c.speed = move_toward(c.speed, 3.0, CHARGE_SPEED / SPENT_SECONDS * 1.2 * dt)
			_turn(e, atan2(to_car_x, to_car_z), 0.5 * dt)
			_roll(e, c)
			if c.t >= SPENT_SECONDS:
				_rearm(c)
		STUNNED:
			want_open = 1.0
			c.speed = 0.0
			e.vx = 0.0
			e.vz = 0.0
			if c.t >= STUN_SECONDS:
				_rearm(c)
		HORN:
			c.speed = move_toward(c.speed, 8.0, BRAKE * dt)
			_roll(e, c)
			if c.t >= HORN_SECONDS:
				_sound_horn(e, c, ctx)
				c.horn_wait = float(_at(HORN_WAIT, c.n))
				_go(c, STALK)
		LEAVE:
			# The car has reached an outpost: it kills its lamps, backs away
			# into the dark and is gone once nobody can see it.
			c.lamps = move_toward(c.lamps, 0.0, dt * 1.5)
			c.speed = move_toward(c.speed, -LEAVE_SPEED, BRAKE * dt)
			_roll(e, c)
			if c.t > 1.5 and not ctx.in_view(e.x, e.z, 12.0):
				ctx.dismiss(e)
	c.open = move_toward(c.open, want_open, dt * 5.0)
	# Its bumper: the native code takes a share of an enemy's full health for
	# meeting hard scenery at more than 30 km/h, and all of it at 100. It
	# comes down to a crawl before it touches anything.
	if c.state != CHARGE and c.state != STUNNED and absf(c.speed) > BUMP_SAFE and _about_to_hit(e, ctx).is_finite():
		c.speed = clampf(c.speed, -BUMP_SAFE, BUMP_SAFE)
		_roll(e, c)


func _go(c: Copy, state: int) -> void:
	c.state = state
	c.t = 0.0


func _rearm(c: Copy) -> void:
	c.charge_wait = float(_at(CHARGE_WAIT, c.n))
	c.side = -c.side
	_go(c, STALK)


# The armour. Every source of damage is native and knows nothing of states,
# so the damage a frame did is read off its health and scaled after the fact.
# It also wears the framework's shield, set to give back only a last point
# of health: the native code kills any enemy that meets hard scenery at
# speed (a share of its full health, all of it above 100 km/h), and a thing
# that hunts by charging at rocks has to live through that. What running
# into scenery costs it is _stun()'s to say.
func _armour(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	if not e.shield:
		ctx.shield(e, true)
	e.shield_hp = 1.0
	if e.hp > c.hp:
		e.hp = c.hp # nothing repairs it
	var lost := c.hp - e.hp
	if lost <= 0.0:
		return
	if e.wall_hit_cooldown > WALL_HIT_FRESH:
		lost = 0.0
	elif e.hp <= 1.0:
		c.dying = true # a blow bigger than all it had left
	var share := ARMOURED
	if c.state == SPENT:
		share = OPEN
	elif c.state == STUNNED:
		share = STUNNED_OPEN
	c.hp -= lost * share
	if c.hp <= 1.0:
		c.dying = true
	e.hp = maxf(c.hp, 1.0)


func _car_is_parking(ctx: BiomeContext) -> bool:
	for outpost: Dictionary in Route.outposts():
		if not bool(outpost.get("open", false)):
			continue
		var centre := Route.outpost_centre(outpost)
		var dx := ctx.car.x - (centre.x - Route.OUTPOST_HALF_LENGTH)
		var dz := ctx.car.z - centre.y
		if dx * dx + dz * dz < PARK_RANGE * PARK_RANGE:
			return true
	return false


# Where it wants to be: off the car's quarter, by which copy it is.
func _stalk_spot(c: Copy, ctx: BiomeContext) -> Vector2:
	var off := c.side * QUARTER
	if c.n == 3:
		off = PI + c.side * 0.2
	elif c.n >= 4:
		off = c.side * 0.7
	var bearing := _car_heading(ctx) + off
	return Vector2(ctx.car.x + sin(bearing) * STALK_RANGE, ctx.car.z + cos(bearing) * STALK_RANGE)


# Drives at a point as a heavy thing drives: it turns at its own rate and
# its speed follows how far off the point is and how square it is to it.
func _drive(e: EnemySystem.Enemy, c: Copy, dt: float, x: float, z: float, top: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var dx := x - e.x
	var dz := z - e.z
	var off := sqrt(dx * dx + dz * dz)
	var want := e.heading
	var want_speed := 0.0
	if off > 8.0:
		want = atan2(dx, dz)
		want_speed = minf(top, car.speed * 0.6 + off * 0.9)
	else:
		# On its spot: it runs with the car.
		want = atan2(car.vx, car.vz) if car.speed > 5.0 else e.heading
		want_speed = minf(top, car.speed)
	c.dodge_wait -= dt
	if c.dodge_wait <= 0.0:
		c.dodge_wait = 0.07
		c.dodge = _way_round(e, c, want, ctx)
	want += c.dodge
	want_speed *= maxf(0.35, cos(angle_difference(e.heading, want)))
	_turn(e, want, TURN * (1.6 if c.dodge != 0.0 else 1.0) * dt)
	c.speed = move_toward(c.speed, want_speed, (ACCEL if want_speed > c.speed else BRAKE) * dt)
	_roll(e, c)


# How far to turn off `want` to pass what stands in the way: the nearest
# clear heading, or none if every one is blocked.
func _way_round(e: EnemySystem.Enemy, c: Copy, want: float, ctx: BiomeContext) -> float:
	var look := 16.0 + absf(c.speed) * 0.75
	var obstacles := ctx.world.obstacles_near(e.x + sin(want) * look * 0.5, e.z + cos(want) * look * 0.5, look * 0.5 + 8.0)
	if obstacles.is_empty():
		return 0.0
	for turn: float in DODGES:
		var ux := sin(want + turn)
		var uz := cos(want + turn)
		var clear := true
		for obstacle in obstacles:
			if obstacle.z < 0.9:
				continue # nothing to it
			var rx := obstacle.x - e.x
			var rz := obstacle.y - e.z
			var along := rx * ux + rz * uz
			if along > -2.0 and along < look + obstacle.z and absf(rx * uz - rz * ux) < obstacle.z + 3.6:
				clear = false
				break
		if clear:
			return turn
	return 0.0


func _turn(e: EnemySystem.Enemy, want: float, step: float) -> void:
	var off := angle_difference(e.heading, want)
	e.heading += clampf(off, -step, step)


func _roll(e: EnemySystem.Enemy, c: Copy) -> void:
	e.vx = sin(e.heading) * c.speed
	e.vz = cos(e.heading) * c.speed


# How fast the car's course is turning, read ten times a second and smoothed.
func _read_turn(ctx: BiomeContext) -> void:
	if ctx.time == _turn_read_at:
		return
	var course := atan2(ctx.car.vx, ctx.car.vz)
	var since := ctx.time - _turn_read_at
	if since > 0.0 and since < 0.5 and ctx.car.speed > 6.0:
		_car_turn = lerpf(_car_turn, clampf(angle_difference(_car_course, course) / since, -TURN_READ_MOST, TURN_READ_MOST), 0.5)
	else:
		_car_turn = 0.0
	_car_course = course
	_turn_read_at = ctx.time


# Where the car will be in `seconds` if it holds its speed and its turn.
func _car_in(ctx: BiomeContext, course: float, pace: float, seconds: float) -> Vector2:
	var swing := clampf(_car_turn * seconds, -1.2, 1.2)
	if absf(swing) < 0.02:
		return Vector2(ctx.car.x + ctx.car.vx * seconds, ctx.car.z + ctx.car.vz * seconds)
	var arc := pace * seconds / swing # the bend's radius
	return Vector2(
		ctx.car.x + arc * (cos(course) - cos(course + swing)),
		ctx.car.z + arc * (sin(course + swing) - sin(course)),
	)


# What it sees. The line from its disc to the car is tested ten times a
# second; smoke on that line, or on the Dawn, takes the car away from it.
func _watch(e: EnemySystem.Enemy, c: Copy, dt: float, ctx: BiomeContext) -> void:
	c.look_wait -= dt
	if c.look_wait <= 0.0:
		c.look_wait = 0.1
		_read_turn(ctx)
		var nose_x := e.x + sin(e.heading) * 6.0
		var nose_z := e.z + cos(e.heading) * 6.0
		c.sees = e.blind < 0.6 and ctx.smoke.obscuration_along_ray(nose_x, nose_z, ctx.car.x, ctx.car.z) <= SIGHT_LOST
	if c.sees:
		# It aims at where the car will be when it gets there: a car that
		# holds its course is hit, one that turns out of the lane is not.
		# (The brief's half second of lead never caught a car at speed.)
		# It reads the car's turn as well as its speed, so a car held in a
		# steady bend is caught like one held straight.
		var wait := maxf(c.lock_for - c.t, 0.0) if c.state == LOCK else LOCK_LEAD
		var pace := sqrt(ctx.car.vx * ctx.car.vx + ctx.car.vz * ctx.car.vz)
		var course := atan2(ctx.car.vx, ctx.car.vz)
		var run := 0.0
		for _pass in 3:
			var spot := _car_in(ctx, course, pace, wait + run)
			run = minf(sqrt((spot.x - e.x) * (spot.x - e.x) + (spot.y - e.z) * (spot.y - e.z)) / CHARGE_SPEED, LEAD_MOST)
		var aim := _car_in(ctx, course, pace, wait + run)
		c.seen_x = aim.x
		c.seen_z = aim.y
	# The beam follows the car while it is seen, and falls back to the bow.
	var locked := c.state == LOCK or c.state == CHARGE
	var beam_to := e.heading
	if locked:
		beam_to = c.lane_heading
	elif c.sees:
		beam_to = e.heading + clampf(angle_difference(e.heading, atan2(ctx.car.x - e.x, ctx.car.z - e.z)), -1.2, 1.2)
	c.beam_heading += clampf(angle_difference(c.beam_heading, beam_to), -4.0 * dt, 4.0 * dt)
	c.beam_half = move_toward(c.beam_half, BEAM_LOCKED_HALF_ANGLE if locked else BEAM_HALF_ANGLE, dt * 0.12)


func _begin_lock(c: Copy, seconds: float, fixed: float, ctx: BiomeContext) -> void:
	_lock_free_at = ctx.time + LOCK_TOKEN
	c.lock_for = seconds
	c.fixed_for = fixed
	c.lane_fixed = false
	_go(c, LOCK)
	_aim(c.e, c, ctx)
	ctx.audio.train_brake(0.8, ctx.loudness(c.e.x, c.e.z))


# The lane runs from its nose through where it last saw the car going.
func _aim(e: EnemySystem.Enemy, c: Copy, _ctx: BiomeContext) -> void:
	c.lane_x = e.x
	c.lane_z = e.z
	var dx := c.seen_x - e.x
	var dz := c.seen_z - e.z
	if dx * dx + dz * dz > 4.0:
		c.lane_heading = atan2(dx, dz)
	else:
		c.lane_heading = e.heading


func _charge_hits_car(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> bool:
	if c.hit:
		return false
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var dx := ctx.car.x - e.x
	var dz := ctx.car.z - e.z
	var along := dx * fx + dz * fz
	var across := dx * fz - dz * fx
	if along < -7.5 or along > 8.2 or absf(across) > 3.4:
		return false
	c.hit = true
	car_hits += 1
	ctx.hurt_car(float(_at(CHARGE_DAMAGE, c.n)), "false_dawn", ctx.car.x, ctx.car.z, true, true)
	var out := 1.0 if across >= 0.0 else -1.0
	ctx.shove_car(fz * out + fx * 0.4, -fx * out + fz * 0.4, CAR_THROW, CAR_SPIN * out)
	ctx.shake(1.0)
	return true


# What its hull will touch within the next frames, as (x, z, radius), or
# Vector3.INF when the way is clear.
func _about_to_hit(e: EnemySystem.Enemy, ctx: BiomeContext) -> Vector3:
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	if speed < BUMP_SAFE:
		return Vector3.INF
	var ux := e.vx / speed
	var uz := e.vz / speed
	var hull: float = spec.radius
	var step := speed * 0.05 + 0.5
	for obstacle in ctx.world.obstacles_near(e.x + ux * step, e.z + uz * step, hull + 7.0):
		var rx := obstacle.x - e.x
		var rz := obstacle.y - e.z
		if rx * ux + rz * uz <= 0.0:
			continue
		var touching := hull + obstacle.z
		if sqrt(rx * rx + rz * rz) - touching < step and absf(rx * uz - rz * ux) < touching:
			return obstacle
	return Vector3.INF


# Something that stops it dead: scenery of a spire's size, the War Train's
# hull, another Dawn (which is stunned too).
func _charge_hits_something_hard(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> bool:
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	for obstacle in ctx.world.obstacles_near(e.x + fx * 5.0, e.z + fz * 5.0, 9.0):
		if obstacle.z < HARD_RADIUS:
			continue
		var dx := obstacle.x - e.x
		var dz := obstacle.y - e.z
		var along := dx * fx + dz * fz
		if along > 0.0 and along < 7.4 + obstacle.z and absf(dx * fz - dz * fx) < 2.0 + obstacle.z:
			return true
	var nose_x := e.x + fx * 6.8
	var nose_z := e.z + fz * 6.8
	var train_system: TrainSystem = ctx.main._train
	if train_system != null:
		for train in train_system.trains:
			if nose_x < train.min_x - 6.0 or nose_x > train.max_x + 6.0 or nose_z < train.min_z - 6.0 or nose_z > train.max_z + 6.0:
				continue
			for wagon in train.cars:
				var wx := sin(wagon.heading)
				var wz := cos(wagon.heading)
				var dx := nose_x - wagon.x
				var dz := nose_z - wagon.z
				if absf(dx * wx + dz * wz) < wagon.half + 1.5 and absf(dx * wz - dz * wx) < 3.6:
					ctx.audio.train_hull_hit(1.0, ctx.loudness(nose_x, nose_z))
					return true
	for other in copies:
		if other == c or other.state == ARRIVE or other.e.life != EnemySystem.LIFE_ACTIVE:
			continue
		var dx := other.e.x - e.x
		var dz := other.e.z - e.z
		if dx * dx + dz * dz < 9.0 * 9.0:
			_stun(other, ctx)
			return true
	return false


func _stun(c: Copy, ctx: BiomeContext) -> void:
	var e := c.e
	stuns += 1
	c.second_wind = false
	c.speed = 0.0
	e.vx = 0.0
	e.vz = 0.0
	# The crash is not armoured against.
	c.hp -= CRASH_DAMAGE * DevTuning.enemy_health_scale
	c.dying = c.dying or c.hp <= 1.0
	e.hp = maxf(c.hp, 1.0)
	_go(c, STUNNED)
	var nose_x := e.x + sin(e.heading) * 6.5
	var nose_z := e.z + cos(e.heading) * 6.5
	ctx.dust(nose_x, nose_z, 4.0, 10, 4.0)
	ctx.gibs.sparks(nose_x, ctx.ground(nose_x, nose_z) + 1.6, nose_z, 22, 20.0, 0.0, 0.0)
	ctx.ring(nose_x, nose_z, 9.0)
	var loud := ctx.loudness(e.x, e.z)
	ctx.audio.ram_smash(1.0, loud)
	if loud > 0.2:
		ctx.shake(0.7)


# The end of a run that hit nothing hard: SPENT, or at once into a second
# lock where it stopped.
func _end_charge(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	if c.second_wind:
		c.second_wind = false
		c.speed = 20.0
		_begin_lock(c, SECOND_LOCK, SECOND_FIXED, ctx)
		return
	_go(c, SPENT)
	ctx.audio.train_brake(1.0, ctx.loudness(e.x, e.z))


# The horn: the smoke round it is blown away, and so is a car that is close.
func _sound_horn(e: EnemySystem.Enemy, _c: Copy, ctx: BiomeContext) -> void:
	horns += 1
	ctx.smoke.shockwave(e.x, e.z, HORN_REACH, 34.0)
	e.blind = 0.0
	ctx.ring(e.x, e.z, HORN_REACH)
	ctx.dust(e.x, e.z, 8.0, 12, 1.5)
	ctx.audio.explosion(0.7, ctx.loudness(e.x, e.z))
	var dx := ctx.car.x - e.x
	var dz := ctx.car.z - e.z
	if dx * dx + dz * dz < HORN_RADIUS * HORN_RADIUS:
		ctx.hurt_car(HORN_DAMAGE, "false_dawn", ctx.car.x, ctx.car.z, true)
		ctx.shove_car(dx, dz, HORN_THROW)
		ctx.shake(0.6)


# --- everything that is not one copy ---

func update(dt: float, ctx: BiomeContext) -> void:
	if ctx.time < _round_time:
		# A new round: nothing of the last one carries over.
		copies.clear()
		_lock_free_at = 0.0
		charges = 0
		stuns = 0
		horns = 0
		car_hits = 0
	_round_time = ctx.time
	for i in range(copies.size() - 1, -1, -1):
		var e := copies[i].e
		if e.life == EnemySystem.LIFE_GONE or e.gone:
			copies.remove_at(i)
	_light_world(dt, ctx)
	if copies.is_empty():
		return
	_sweep -= dt
	if _sweep > 0.0:
		return
	_sweep = 0.1
	for c in copies:
		var e := c.e
		if e.life != EnemySystem.LIFE_ACTIVE:
			continue
		if c.dying:
			e.shield = false
			ctx.hurt_enemy(e, 1.0e9)
			continue
		if c.state == CHARGE:
			_crush(e, ctx)
		elif c.state == STALK and c.sees and c.lamps > 0.5:
			_rally(e, c, ctx)


# Raiders in the lane of a charge are run down.
func _crush(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	_near.clear()
	ctx.enemies.all_within(e.x + fx * 4.0, e.z + fz * 4.0, 12.0, _near)
	_crushed.clear()
	for other in _near:
		if other == e or other.tier > 0 or other.final_boss or other.life != EnemySystem.LIFE_ACTIVE:
			continue
		var dx := other.x - e.x
		var dz := other.z - e.z
		var along := dx * fx + dz * fz
		if along > -6.5 and along < 11.0 and absf(dx * fz - dz * fx) < LANE_WIDTH * 0.5 + other.spec.radius * 0.5:
			_crushed.append(other)
	for other in _crushed:
		ctx.hurt_enemy(other, other.hp + 1.0)


# Raiders in the stalking beam are driven on by it, as by a drummer.
func _rally(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	var bx := sin(c.beam_heading)
	var bz := cos(c.beam_heading)
	_near.clear()
	ctx.enemies.all_within(e.x + bx * BEAM_LENGTH * 0.5, e.z + bz * BEAM_LENGTH * 0.5, BEAM_LENGTH * 0.5, _near)
	var spread := tan(BEAM_HALF_ANGLE)
	for other in _near:
		if other == e or other.tier > 0 or not SpecialRaiders._is_rally_eligible(other):
			continue
		var dx := other.x - e.x
		var dz := other.z - e.z
		var along := dx * bx + dz * bz
		if along > 6.0 and along < BEAM_LENGTH and absf(dx * bz - dz * bx) < along * spread + 1.5:
			other.rally_timer = maxf(other.rally_timer, RALLY_HOLD)


# The western light: up over the half minute before midnight while the car
# is in the Desert, on for as long as a copy lives, from the bearing of the
# nearest, and gone five seconds after the last.
func _light_world(dt: float, ctx: BiomeContext) -> void:
	var want := 0.0
	var bearing := -PI * 0.5 # due west
	var nearest := INF
	for c in copies:
		if c.state == LEAVE or c.e.life != EnemySystem.LIFE_ACTIVE:
			continue
		want = 1.0
		var dx := c.e.x - ctx.car.x
		var dz := c.e.z - ctx.car.z
		var d := dx * dx + dz * dz
		if d < nearest and d > 1.0:
			nearest = d
			bearing = atan2(dx, dz)
	var rising := ctx.time - (Biome.MIDNIGHT - LIGHT_RISE)
	if want <= 0.0 and rising >= 0.0 and rising < LIGHT_RISE + 12.0 and ctx.biome != null and ctx.biome.id == "desert":
		want = SimMath.saturate(rising / LIGHT_RISE)
		if ctx.once("desert_dawn_light"):
			var west := Vector2(ctx.car.x - 400.0, ctx.car.z)
			ctx.warn_of_place("nemesis", LIGHT_RISE, west.x, west.y, true)
			ctx.audio.train_horn()
	if want > _light:
		_light = minf(want, _light + dt / 2.0) if not copies.is_empty() else want
	else:
		_light = maxf(want, _light - dt / LIGHT_FADE)
	if _light <= 0.0 and not _lit:
		return
	_light_heading += clampf(angle_difference(_light_heading, bearing), -1.2 * dt, 1.2 * dt)
	var mood := LIGHT.duplicate()
	mood["sun_heading"] = Vector2(sin(_light_heading), cos(_light_heading))
	ctx.main._look.relight(mood, _light)
	_lit = _light > 0.0


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	# The War Rig's death, larger, and what it was carrying.
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	for i in 3:
		var along := (float(i) - 1.0) * 4.5
		ctx.blast(e.x + fx * along, e.z + fz * along, 9.0, 300.0)
	ctx.shake(1.0)
	var level: int = ctx.main._level
	var worth := 0.0
	for i in JACKPOT_LEVELS:
		worth += Upgrades.scrap_needed(level + i)
	ctx.combat.drop_pickup("scrap", e.x, e.z, JACKPOT_PIECES, worth / float(JACKPOT_PIECES))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		ctx.combat.place_pickup("repair", e.x + fz * 4.0 * side, e.z - fx * 4.0 * side, DevTuning.repair_crate_value)


# --- drawing ---

func build(_ctx: BiomeContext) -> void:
	_hulls = add_batch(_hull_mesh(), MOST)
	_discs = add_batch(_disc_mesh(), MOST, true, true)
	_furnaces = add_batch(_furnace_mesh(), MOST, true, true)
	_flames = add_batch(_flame_mesh(), MOST * 2, true, true)
	var shader: Shader = load("res://shaders/look/lamp_beam.gdshader")
	var box := BoxMesh.new()
	for i in MOST:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("width_at_lamp", 0.12)
		material.set_shader_parameter("tallest_lit_metres", 3.5)
		var node := MeshInstance3D.new()
		node.name = "DawnBeam%d" % i
		node.mesh = box
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = SimMath.HUGE_AABB
		node.visible = false
		_stage.add_child(node)
		_beams.append(node)
		_beam_mats.append(material)


func exit(_ctx: BiomeContext) -> void:
	for node in _beams:
		node.visible = false


func draw(time_s: float, ctx: BiomeContext) -> void:
	var used := 0
	for c in copies:
		var e := c.e
		if c.state == ARRIVE or e.life != EnemySystem.LIFE_ACTIVE:
			continue
		_draw_marks(e, c, ctx)
		if used >= _beams.size():
			continue
		# Its beam, which reaches the car from well off the screen.
		var lit := c.lamps * (1.0 - c.open)
		var node := _beams[used]
		node.visible = lit > 0.02
		if node.visible:
			var locked := c.state == LOCK or c.state == CHARGE
			var hx := sin(c.beam_heading)
			var hz := cos(c.beam_heading)
			var width := 2.0 * BEAM_LENGTH * tan(c.beam_half)
			var from_x := e.x + sin(e.heading) * 6.6
			var from_z := e.z + cos(e.heading) * 6.6
			var cx := from_x + hx * BEAM_LENGTH * 0.5
			var cz := from_z + hz * BEAM_LENGTH * 0.5
			node.transform = Transform3D(
				Basis(Vector3(hz * width, 0.0, hx * width), Vector3(0.0, 8.0, 0.0), Vector3(-hx * BEAM_LENGTH, 0.0, hz * BEAM_LENGTH)),
				Vector3(cx, ctx.ground(cx, cz), -cz),
			)
			var color: Color = _at(BEAM_COLORS, c.n)
			if locked:
				color = color.lerp(Color(1.0, 1.0, 1.0), 0.7)
			var blinded := 0.45 if not c.sees else 1.0
			_beam_mats[used].set_shader_parameter("beam_color", Vector3(color.r, color.g, color.b))
			_beam_mats[used].set_shader_parameter("brightness", BEAM_BRIGHTNESS * lit * blinded * (1.8 if locked else 1.0))
		used += 1
	for i in range(used, _beams.size()):
		_beams[i].visible = false


# The lane of a lock or a charge, and the ring of a horn.
func _draw_marks(e: EnemySystem.Enemy, c: Copy, ctx: BiomeContext) -> void:
	if c.state == LOCK or c.state == CHARGE:
		var left := 1.0 - c.t / maxf(0.01, c.lock_for) if c.state == LOCK else 0.0
		var fx := sin(c.lane_heading)
		var fz := cos(c.lane_heading)
		var from_x := c.lane_x + fx * 6.5
		var from_z := c.lane_z + fz * 6.5
		ctx.mark_lane(from_x, from_z, c.lane_heading, LANE_LENGTH, LANE_WIDTH - 1.0, left, LANE_GOLD)
		var edge := LANE_WIDTH * 0.5 - 0.25
		# The edges turn solid red when the lane is fixed.
		var edge_left := 0.0 if c.lane_fixed or c.state == CHARGE else 1.0
		ctx.mark_lane(from_x + fz * edge, from_z - fx * edge, c.lane_heading, LANE_LENGTH, 0.5, edge_left, LANE_RED)
		ctx.mark_lane(from_x - fz * edge, from_z + fx * edge, c.lane_heading, LANE_LENGTH, 0.5, edge_left, LANE_RED)
	elif c.state == HORN:
		ctx.mark(e.x, e.z, HORN_RADIUS, 1.0 - c.t / HORN_SECONDS, Color(1.0, 0.75, 0.3))


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var c := e.data as Copy
	if c == null or c.state == ARRIVE:
		return
	var ground := ctx.ground(e.x, e.z)
	# A stunned one shudders; a charging one sits down on its stern.
	var shudder := sin(time_s * 47.0) * 0.012 * (1.0 if c.state == STUNNED else 0.0)
	var pitch := -0.035 if c.state == CHARGE else (0.05 if c.state == SPENT else 0.0)
	_hulls.push(e.x, ground, e.z, e.heading + shudder, pitch, shudder)
	var flicker := 0.85 + 0.15 * sin(time_s * 31.0 + float(c.n) * 2.1)
	var lock_pulse := 1.0
	if c.state == LOCK:
		lock_pulse = 1.0 + 0.5 * absf(sin(c.t * 16.0))
	var disc := DISC_DARK.lerp(DISC_LIT.lerp(_at(BEAM_COLORS, c.n), 0.35), (1.0 - c.open) * c.lamps)
	_discs.push(e.x, ground, e.z, e.heading + shudder, pitch, shudder)
	_discs.tint(Color(disc.r * lock_pulse, disc.g * lock_pulse, disc.b * lock_pulse))
	var furnace := FURNACE_DULL.lerp(FURNACE_HOT, c.open) * (flicker if c.open > 0.1 else 1.0) * maxf(c.lamps, 0.15)
	_furnaces.push(e.x, ground, e.z, e.heading + shudder, pitch, shudder)
	_furnaces.tint(furnace)
	# Two exhaust flames, long when it is open or running hard.
	var burn := maxf(c.open, 0.35 + 0.65 * SimMath.saturate(absf(c.speed) / CHARGE_SPEED)) * c.lamps
	if burn > 0.05:
		var fx := sin(e.heading)
		var fz := cos(e.heading)
		for i in 2:
			var side := -1.05 if i == 0 else 1.05
			var long := burn * (0.8 + 0.2 * sin(time_s * 38.0 + float(i) * 1.7))
			_flames.push(e.x - fx * 6.6 + fz * side, ground + 3.1, e.z - fz * 6.6 - fx * side, e.heading, 0.0, 0.0, 1.0, 1.0, long)
			_flames.tint(FURNACE_HOT.lerp(Color(1.0, 0.85, 0.5), c.open * 0.5))


# 13 m long, 4.4 m wide, 4.6 m tall: a wedge-nosed tractor on eight wheels,
# matt black, with gilded ribs for the ink line to catch.
static func _hull_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(3.9, 1.1, 12.2), Vector3(0.0, 1.45, -0.2), HULL)
	kit.box(Vector3(3.5, 2.1, 7.6), Vector3(0.0, 3.0, -1.9), HULL_LIGHT)
	kit.box(Vector3(2.9, 0.5, 6.4), Vector3(0.0, 4.3, -2.2), HULL)
	# The wedge: a sloped prow down to a plough edge.
	kit.box(Vector3(3.7, 1.5, 4.4), Vector3(0.0, 2.35, 4.0), HULL_LIGHT, Vector3(0.42, 0.0, 0.0))
	kit.box(Vector3(4.4, 1.3, 0.5), Vector3(0.0, 1.0, 6.2), HULL, Vector3(-0.35, 0.0, 0.0))
	kit.box(Vector3(4.4, 0.16, 0.6), Vector3(0.0, 0.42, 6.42), GILT)
	# Ribs along the flanks and a spine.
	for i in 6:
		var z := -5.2 + float(i) * 1.35
		kit.box(Vector3(0.14, 2.3, 0.3), Vector3(-1.78, 3.0, z), GILT)
		kit.box(Vector3(0.14, 2.3, 0.3), Vector3(1.78, 3.0, z), GILT)
	kit.box(Vector3(0.3, 0.14, 6.4), Vector3(0.0, 4.6, -2.2), GILT)
	kit.box(Vector3(3.96, 0.14, 12.2), Vector3(0.0, 2.02, -0.2), GILT)
	# Eight wheels.
	for i in 4:
		var z := -4.9 + float(i) * 2.85
		kit.cylinder(1.9, 1.9, 0.9, 10, Vector3(-1.9, 0.95, z), Color("#0c0b0c"), Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(1.9, 1.9, 0.9, 10, Vector3(1.9, 0.95, z), Color("#0c0b0c"), Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(0.7, 0.7, 0.96, 6, Vector3(-1.9, 0.95, z), GILT.darkened(0.3), Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(0.7, 0.7, 0.96, 6, Vector3(1.9, 0.95, z), GILT.darkened(0.3), Vector3(0.0, 0.0, PI * 0.5))
	# The ring the sun's lamps sit in, upright on the prow.
	kit.cylinder(4.3, 4.3, 0.36, 16, Vector3(0.0, 3.3, 5.1), HULL, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(4.5, 4.5, 0.16, 16, Vector3(0.0, 3.3, 5.0), GILT, Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(0.5, 2.2, 1.6), Vector3(0.0, 2.9, 4.4), HULL)
	# Two stacks at the stern.
	kit.cylinder(0.6, 0.7, 1.5, 8, Vector3(-1.05, 3.1, -6.3), HULL, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(0.6, 0.7, 1.5, 8, Vector3(1.05, 3.1, -6.3), HULL, Vector3(PI * 0.5, 0.0, 0.0))
	return kit.build()


# The sun: twelve lamps round one large one, in white for the tint.
static func _disc_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	var white := Color(1.0, 1.0, 1.0)
	kit.cylinder(1.9, 1.9, 0.2, 12, Vector3(0.0, 3.3, 5.32), white, Vector3(PI * 0.5, 0.0, 0.0))
	for i in 12:
		var a := TAU * float(i) / 12.0
		kit.cylinder(0.56, 0.56, 0.2, 6, Vector3(sin(a) * 1.62, 3.3 + cos(a) * 1.62, 5.32), white, Vector3(PI * 0.5, 0.0, 0.0))
	return kit.build()


# The furnace grille across the stern and the vents along the hull.
static func _furnace_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	var white := Color(1.0, 1.0, 1.0)
	for i in 5:
		kit.box(Vector3(3.3, 0.2, 0.12), Vector3(0.0, 1.5 + float(i) * 0.34, -6.34), white)
	for i in 5:
		var z := -4.5 + float(i) * 1.35
		kit.box(Vector3(0.1, 0.5, 0.8), Vector3(-1.8, 3.2, z), white)
		kit.box(Vector3(0.1, 0.5, 0.8), Vector3(1.8, 3.2, z), white)
		kit.box(Vector3(0.5, 0.1, 0.8), Vector3(-0.9, 4.58, z + 2.0), white)
		kit.box(Vector3(0.5, 0.1, 0.8), Vector3(0.9, 4.58, z + 2.0), white)
	return kit.build()


# One exhaust flame, 3 m long, trailing back from its origin.
static func _flame_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.75, 0.08, 3.0, 6, Vector3(0.0, 0.0, -1.5), Color(1.0, 1.0, 1.0), Vector3(PI * 0.5, 0.0, 0.0))
	return kit.build()
