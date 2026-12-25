class_name UrbanLongshot
extends BiomeCreature

# The Longshot: a pickup with a six-metre rail gun bolted along its bed. It
# parks at the far end of the car's street and shoots down the length of it.
#
#   DRIVE --square in the car's street--> DEPLOY 0.8 s --> TRACK 1.5 s --> LOCK 0.6 s --> (fires) RELOAD 3.5 s --> TRACK
#   any of them --the car has left its street, or has gone by it--> PACK 0.8 s --> DRIVE
#
# The warning is the line itself, on the ground from the muzzle to the first
# hard thing in its way: thin and following while it tracks, wide, strobing
# and still for the last 0.6 seconds. It aims by sight: smoke on the line
# loses it the car, and smoke on the gun has it pack up. Its slug does not
# care whose side it hits.

const KIND := "urban_longshot"
const REACH := 170.0
const STAND_NEAR := 88.0
const STAND_FAR := 132.0
const DEPLOY_SECONDS := 0.8
const TRACK_SECONDS := 1.5
const LOCK_SECONDS := 0.6
const RELOAD_SECONDS := 3.5
const PACK_SECONDS := 0.8
const PACK_REST := 6.0 # from packing to the next shot, at the least
const GIVE_UP := 4.0 # seconds of tracking nothing before it fires all the same
const SIGHT_AGAIN := 0.5
const FOLLOW := 7.0 # metres a second the line can move across at the car
const TRAVERSE := 0.175
const HALF_LINE := 1.5
const CAR_HALF := 0.95
const DAMAGE := 24.0
const RAIDER_DAMAGE := 400.0
const LOSES_AT := 0.25
const BLIND_AT := 0.65
const MUZZLE := 3.6

const DRIVE := 0
const DEPLOY := 1
const TRACK := 2
const LOCK := 3
const RELOAD := 4
const PACK := 5

const RED := Color(1.0, 0.12, 0.08)
const COIL := Color(0.75, 0.92, 1.0)


class Gun:
	extends RefCounted
	var line := UrbanLanes.NOWHERE # the street it is set up in
	var axis := 0.0 # the way down it that it faces
	var aim := 0.0 # radians off that
	var seen := 0.0 # seconds of clear sight
	var rest := 0.0
	var reach := REACH # how far the line runs before it meets something
	var look := 0.0
	var wander := 0.0
	var ahead := 1.0 # which side of the car it means to stand
	var fixed := false # stands where it was put: a roadblock's


class Scar:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var heading := 0.0
	var length := 0.0
	var life := 1.0


var shots := 0 # this round, for the tools
var hits := 0
# Told (x, z, heading, length, ctx) when a slug goes down a street: Curfew.
var on_slug: Callable

var _bodies: SimMath.InstanceBatch
var _legs: SimMath.InstanceBatch
var _coils: SimMath.InstanceBatch
var _scars: Array[Scar] = []
var _guns: Array[EnemySystem.Enemy] = []


func _init() -> void:
	id = KIND
	title = "Longshot"
	like = "interceptor"
	mechanical = true
	gibs = "buggy"
	lamps = true
	stats = {
		"hp": 55.0, "speed": 20.0, "accel": 12.0, "turn": 1.8, "damage": 0.0, "scrap": 9.0, "mass": 1.0,
		"radius": 1.8, "half_length": 2.4, "half_width": 1.0, "height": 1.9, "front_armor": 10.0, "side_bonus": 8.0, "rear_bonus": 8.0,
	}


static func register_icon() -> void:
	ThreatArt.register("longshot", func(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
		ci.draw_arc(c, r * 0.62, 0.0, TAU, 24, colour, r * 0.16)
		for n in 4:
			var a := PI * 0.5 * float(n)
			ci.draw_line(c + Vector2(cos(a), sin(a)) * r * 0.35, c + Vector2(cos(a), sin(a)) * r, colour, r * 0.16)
		ci.draw_circle(c, r * 0.14, colour))


func build(_ctx: BiomeContext) -> void:
	_bodies = add_batch(_model(), 6)
	_legs = add_batch(ModelKit.new().box(Vector3(1.5, 0.14, 0.3), Vector3(0.75, 0.0, 0.0), UrbanTollmen.STEEL).box(Vector3(0.5, 0.12, 0.7), Vector3(1.5, -0.1, 0.0), UrbanTollmen.YELLOW).build(), 12)
	_coils = add_batch(ModelKit.new().box(Vector3(0.62, 0.62, 0.34), Vector3.ZERO, COIL).build(), 24, true, true)


func enter(_ctx: BiomeContext) -> void:
	_scars.clear()
	_guns.clear()
	shots = 0
	hits = 0


func exit(_ctx: BiomeContext) -> void:
	_scars.clear()


func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	var gun := Gun.new()
	gun.ahead = 1.0 if randf() < 0.7 else -1.0
	gun.wander = randf() * TAU
	e.data = gun
	e.mon_state = DRIVE
	_guns.append(e)


# One set up in a street for good, looking down it: a roadblock's.
func post(x: float, z: float, heading: float, ctx: BiomeContext) -> EnemySystem.Enemy:
	var e := ctx.spawn(KIND, x, z, heading, {"keep": true})
	if e != null:
		var gun: Gun = e.data
		gun.fixed = true
		gun.axis = heading
		var at := UrbanPlan.local(x, z)
		gun.line = UrbanLanes.line_at(at.x, at.y, sin(heading), cos(heading))
		_go(e, DEPLOY, DEPLOY_SECONDS)
	return e


static func _go(e: EnemySystem.Enemy, state: int, seconds: float) -> void:
	e.mon_state = state
	e.mon_timer = seconds


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var gun := e.data as Gun
	if gun == null:
		return
	gun.rest -= dt
	e.mon_timer -= dt
	if e.mon_state == DRIVE:
		_drive(e, gun, dt, ctx)
		return
	e.vx *= exp(-9.0 * dt)
	e.vz *= exp(-9.0 * dt)
	if e.seize_timer > 0.0 or e.net_timer > 0.0:
		e.mon_timer += dt
		return
	e.mon_anim = SimMath.damp(e.mon_anim, 0.0 if e.mon_state == PACK else 1.0, 7.0, dt)
	var car := ctx.car
	var mx := e.x + sin(gun.axis) * MUZZLE
	var mz := e.z + cos(gun.axis) * MUZZLE
	var dx := car.x - mx
	var dz := car.z - mz
	var along := dx * sin(gun.axis) + dz * cos(gun.axis)
	var across := dx * cos(gun.axis) - dz * sin(gun.axis)
	var gone := along < 8.0 or along > REACH - 8.0 or absf(across) > 17.0
	match e.mon_state:
		DEPLOY:
			e.heading += clampf(SimMath.wrap_angle(gun.axis - e.heading), -3.0 * dt, 3.0 * dt)
			if e.mon_timer <= 0.0:
				gun.aim = 0.0
				gun.seen = SIGHT_AGAIN
				_go(e, TRACK, TRACK_SECONDS)
				ctx.audio.bomber_prime(ctx.loudness(car.x, car.z) * 0.5)
		TRACK:
			if e.blind >= BLIND_AT or gone and not gun.fixed:
				_pack(e, gun)
				return
			if gone:
				e.mon_timer = TRACK_SECONDS
				gun.aim = move_toward(gun.aim, 0.0, 0.1 * dt)
				return
			var want := atan2(across, along)
			if ctx.smoke.obscuration_along_ray(mx, mz, car.x, car.z) >= LOSES_AT:
				gun.seen = 0.0
				want += sin(gun.wander + e.mon_timer * 2.6) * 5.0 / maxf(20.0, along)
			else:
				gun.seen += dt
			var step := FOLLOW / maxf(18.0, along) * dt
			gun.aim = clampf(gun.aim + clampf(want - gun.aim, -step, step), -TRAVERSE, TRAVERSE)
			if (e.mon_timer <= 0.0 and gun.seen >= SIGHT_AGAIN) or e.mon_timer <= TRACK_SECONDS - GIVE_UP:
				_go(e, LOCK, LOCK_SECONDS)
				ctx.audio.warning(false)
		LOCK:
			if e.mon_timer <= 0.0:
				_fire(e, gun, ctx)
				_go(e, RELOAD, RELOAD_SECONDS)
		RELOAD:
			if gone and not gun.fixed:
				_pack(e, gun)
			elif e.mon_timer <= 0.0:
				gun.seen = SIGHT_AGAIN
				_go(e, TRACK, TRACK_SECONDS)
				ctx.audio.bomber_prime(ctx.loudness(car.x, car.z) * 0.5)
		PACK:
			if e.mon_timer <= 0.0:
				gun.line = UrbanLanes.NOWHERE
				gun.ahead = 1.0 if randf() < 0.7 else -1.0
				e.mon_state = DRIVE
	gun.look -= dt
	if gun.look <= 0.0:
		gun.look = 0.1
		var way := gun.axis + gun.aim
		gun.reach = ctx.world.line_of_fire(e.x + sin(way) * MUZZLE, e.z + cos(way) * MUZZLE, way, REACH)


static func _pack(e: EnemySystem.Enemy, gun: Gun) -> void:
	gun.rest = PACK_REST
	_go(e, PACK, PACK_SECONDS)


# To a place on the middle of the car's street, in front of it if it can be,
# with the length of the street between them.
func _drive(e: EnemySystem.Enemy, gun: Gun, dt: float, ctx: BiomeContext) -> void:
	e.mon_anim = SimMath.damp(e.mon_anim, 0.0, 7.0, dt)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	var at := UrbanPlan.local(e.x, e.z)
	var street := UrbanLanes.car_street(ctx)
	var line := Vector2i(street.x, street.y)
	var u := UrbanLanes.along(line, car.x, car.y)
	var mine := UrbanLanes.along(line, at.x, at.y)
	var off := at.y - UrbanPlan.row_bz(line.y) if line.x == 1 else at.x - UrbanPlan.column_bx(line.y)
	var gap := absf(mine - u)
	var closing := (ctx.car.vx if line.x == 1 else ctx.car.vz) * signf(mine - u)
	if absf(off) < 6.0 and gap > 46.0 + maxf(0.0, closing) * 1.2 and gap < STAND_FAR + 14.0 and gun.rest < PACK_REST - 1.6 and not _taken(e, line) and UrbanLanes.open_between(line, u, mine):
		gun.line = line
		gun.axis = UrbanLanes.heading_of(line, signf(u - mine))
		_go(e, DEPLOY, DEPLOY_SECONDS)
		return
	var dir := float(street.z) * gun.ahead
	var stand := UrbanLanes.open_run(line, u, dir, STAND_FAR)
	if stand < STAND_NEAR:
		gun.ahead = -gun.ahead
	var goal := UrbanLanes.point(line, u + dir * clampf(stand - 4.0, 30.0, STAND_FAR - 12.0))
	var aim := UrbanPlan.world_of(UrbanLanes.steer_point(at, goal))
	ctx.drive_toward(e, aim.x, aim.y)


# Never two down one street.
func _taken(e: EnemySystem.Enemy, line: Vector2i) -> bool:
	for i in range(_guns.size() - 1, -1, -1):
		var other := _guns[i]
		if other.life != EnemySystem.LIFE_ACTIVE or not (other.data is Gun):
			_guns.remove_at(i)
		elif other != e and other.mon_state != DRIVE and (other.data as Gun).line == line:
			return true
	return false


func _fire(e: EnemySystem.Enemy, gun: Gun, ctx: BiomeContext) -> void:
	shots += 1
	var way := gun.axis + gun.aim
	var fx := sin(way)
	var fz := cos(way)
	var mx := e.x + fx * MUZZLE
	var mz := e.z + fz * MUZZLE
	var length := ctx.world.line_of_fire(mx, mz, way, REACH)
	var car := ctx.car
	var along := (car.x - mx) * fx + (car.z - mz) * fz
	var across := (car.x - mx) * fz - (car.z - mz) * fx
	if along > 0.0 and along < length + 1.0 and absf(across) < HALF_LINE + CAR_HALF:
		if ctx.hurt_car(DAMAGE, "longshot", car.x - fx * 1.5, car.z - fz * 1.5, false, true):
			hits += 1
			ctx.shove_car(fx, fz, 7.0, SimMath.rand_signed(1.4))
	for other in ctx.enemies.active:
		if other == e or other.keep and other.spec.monster and other.nemesis_of != "":
			continue
		var ox := other.x - mx
		var oz := other.z - mz
		var far := ox * fx + oz * fz
		if far > 0.0 and far < length and absf(ox * fz - oz * fx) < HALF_LINE + other.spec.radius * 0.7:
			ctx.hurt_enemy(other, RAIDER_DAMAGE)
	ctx.world.flatten_lane(mx, mz, way, length, HALF_LINE)
	for body in ctx.world.get_loose_bodies():
		var far := (body.x - mx) * fx + (body.z - mz) * fz
		if far > 0.0 and far < length and absf((body.x - mx) * fz - (body.z - mz) * fx) < HALF_LINE + 1.0:
			body.state = LooseSystem.BODY_AWAKE
			body.calm = 0.0
			body.vx = fx * 24.0
			body.vz = fz * 24.0
			body.vy = 3.0
	if on_slug.is_valid():
		on_slug.call(mx, mz, way, length, ctx)
	var scar := Scar.new()
	scar.x = mx
	scar.z = mz
	scar.heading = way
	scar.length = length
	_scars.append(scar)
	var n := 4.0
	while n < length:
		var px := mx + fx * n
		var pz := mz + fz * n
		if ctx.in_view(px, pz, 4.0):
			ctx.smoke.emit(SmokeSystem.PUFF_DUST, px, ctx.ground(px, pz) + 0.9, pz, SimMath.rand_signed(1.0), 1.6, SimMath.rand_signed(1.0), 0.5, 1.4, 0.9, 0.5, 0.2)
		n += 5.0
	var ex := mx + fx * length
	var ez := mz + fz * length
	if length < REACH - 1.0:
		ctx.effects.spawn_blast(ex, ctx.ground(ex, ez) + 1.0, ez, 2.4)
	ctx.audio.train_artillery(maxf(0.35, ctx.loudness(e.x, e.z)))
	ctx.shake(0.3)


func update(dt: float, _ctx: BiomeContext) -> void:
	for i in range(_scars.size() - 1, -1, -1):
		_scars[i].life -= dt / 0.9
		if _scars[i].life <= 0.0:
			_scars.remove_at(i)


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var gun := e.data as Gun
	if gun == null:
		return
	var y := ctx.ground(e.x, e.z)
	_bodies.push(e.x, y, e.z, e.heading, 0.0, 0.04 * e.mon_anim * sin(time_s * 60.0) if e.mon_state == LOCK else 0.0)
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	for side: float in [-1.0, 1.0]:
		var yaw := e.heading + (0.0 if side > 0.0 else PI)
		_legs.push(e.x + fz * side * 0.7 - fx * 0.8, y + 0.5, e.z - fx * side * 0.7 - fz * 0.8, yaw, 0.0, lerpf(1.2, -0.25, e.mon_anim))
	var charge := 0.0
	if e.mon_state == TRACK:
		charge = 0.25 + 0.5 * SimMath.saturate(1.0 - e.mon_timer / TRACK_SECONDS)
	elif e.mon_state == LOCK:
		charge = 1.0
	for n in 4:
		var u := 0.2 + float(n) * 0.95
		_coils.push(e.x + fx * u, y + 1.62, e.z + fz * u, e.heading)
		_coils.tint(COIL * (0.12 + charge * (0.75 + 0.25 * sin(time_s * 40.0 - float(n) * 1.4))))


func draw(time_s: float, _ctx: BiomeContext) -> void:
	for e in _guns:
		if e.life != EnemySystem.LIFE_ACTIVE or not (e.data is Gun) or (e.mon_state != TRACK and e.mon_state != LOCK):
			continue
		var gun: Gun = e.data
		var way := gun.axis + gun.aim
		var mx := e.x + sin(way) * MUZZLE
		var mz := e.z + cos(way) * MUZZLE
		if e.mon_state == TRACK:
			UrbanGlow.strip(mx, mz, way, gun.reach, 0.55, Color(1.0, 0.1, 0.06, 0.9))
		else:
			var white := fmod(time_s * 11.0, 1.0) < 0.5
			UrbanGlow.strip(mx, mz, way, gun.reach, HALF_LINE * 2.0, Color(1.0, 0.95, 0.9, 0.85) if white else Color(1.0, 0.1, 0.06, 0.75))
	for scar in _scars:
		UrbanGlow.strip(scar.x, scar.z, scar.heading, scar.length, 1.2 + 2.4 * (1.0 - scar.life), Color(1.0, 0.85, 0.55, scar.life * 0.9))


static func _model() -> ArrayMesh:
	var kit := ModelKit.new()
	var matte := Color(0.17, 0.17, 0.2)
	UrbanTollmen.wheels(kit, 0.9, 1.5, 0.9, 0.36)
	UrbanTollmen.wheels(kit, 0.9, -1.5, 0.9, 0.36)
	kit \
		.box(Vector3(1.8, 0.5, 4.8), Vector3(0.0, 0.78, 0.0), matte) \
		.box(Vector3(1.6, 0.55, 1.2), Vector3(0.0, 1.25, -1.5), UrbanTollmen.GLASS) \
		.box(Vector3(1.64, 0.1, 1.26), Vector3(0.0, 1.56, -1.5), matte) \
		.box(Vector3(1.84, 0.16, 0.7), Vector3(0.0, 1.0, 1.9), UrbanTollmen.YELLOW) \
		.box(Vector3(0.24, 0.42, 6.2), Vector3(-0.22, 1.62, 1.0), UrbanTollmen.STEEL) \
		.box(Vector3(0.24, 0.42, 6.2), Vector3(0.22, 1.62, 1.0), UrbanTollmen.STEEL) \
		.box(Vector3(0.9, 0.7, 1.1), Vector3(0.0, 1.55, -0.7), matte) \
		.box(Vector3(0.96, 0.08, 0.5), Vector3(0.0, 1.94, -0.7), UrbanTollmen.WHITE)
	return kit.build()
