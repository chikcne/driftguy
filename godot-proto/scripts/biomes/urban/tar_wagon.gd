class_name UrbanTarWagon
extends BiomeCreature

# The Tar Wagon: a flatbed with a tar boiler and a throwing arm. It holds off
# down the car's own street, or just inside the mouth of a side street, and
# lobs. The lob, its closing ring and what smoke does to its aim are the
# dromedary's (MonsterSystem); the pool it leaves is this file's: wider, slow
# to go cold, and as hard to drive through as it looks. Two side by side close
# a lane.

const KIND := "urban_tarwagon"
const NEAR := 26.0
const FAR := 44.0
const RANGE := 50.0
const COOLDOWN := 4.4
const WINDUP := 0.7
const POOL_RADIUS := 3.6
const POOL_SECONDS := 7.0
const POOLS_MOST := 6
const SPLASH := 9.0
const BURN := 5.0 # a second in the pool, which lies three times as long as a dromedary's
const DRAG := 1.1

const ROAM := 0
const AIM := 1

const TAR := Color(0.03, 0.025, 0.03)

var _bodies: SimMath.InstanceBatch
var _arms: SimMath.InstanceBatch
var _tar: SimMath.InstanceBatch
var _pools: Array[Vector3] = [] # (x, z, seconds left)


func _init() -> void:
	id = KIND
	title = "Tar Wagon"
	like = "camel"
	mechanical = true
	gibs = "truck"
	stats = {
		"hp": 170.0, "speed": 14.5, "accel": 9.0, "turn": 1.6, "grip": 3.0, "damage": SPLASH, "scrap": 16.0,
		"radius": 2.1, "half_length": 2.9, "half_width": 1.1, "height": 2.4, "mass": 1.8,
	}
	glows = [[Vector3(0.0, 1.5, -0.2), Color(1.0, 0.42, 0.08), 1.8]]


func build(_ctx: BiomeContext) -> void:
	_bodies = add_batch(_model(), 5)
	_arms = add_batch(_arm(), 5)
	var kit := ModelKit.new()
	kit.cylinder(2.0, 2.0, 0.1, 18, Vector3.ZERO, TAR)
	for n in 7:
		var a := TAU * float(n) / 7.0
		kit.cylinder(0.7, 0.7, 0.1, 9, Vector3(sin(a) * 0.82, 0.0, cos(a) * 0.82), TAR)
	_tar = add_batch(kit.build(), POOLS_MOST)


func enter(_ctx: BiomeContext) -> void:
	_pools.clear()


func exit(_ctx: BiomeContext) -> void:
	_pools.clear()


func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	e.spec.traits["spit_radius"] = POOL_RADIUS
	e.mon_state = ROAM
	e.mon_cooldown = randf_range(1.5, 3.0)


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var dist := ctx.distance_to_car(e.x, e.z) + 0.001
	e.mon_cooldown -= dt
	if e.mon_state == AIM:
		e.mon_timer -= dt
		e.mon_anim = SimMath.damp(e.mon_anim, 1.0, 9.0, dt)
		ctx.drive_toward(e, car.x, car.z, 0.12)
		if e.mon_timer <= 0.0:
			ctx.enemies.monsters._spit(e, car, ctx.smoke, ctx.damage_scale)
			e.mon_anim = -0.8
			e.mon_state = ROAM
			e.mon_cooldown = COOLDOWN * randf_range(0.85, 1.2)
		return
	e.mon_anim = SimMath.damp(e.mon_anim, 0.0, 4.0, dt)
	var at := UrbanPlan.local(e.x, e.z)
	var to := UrbanPlan.local(car.x, car.z)
	var seen := UrbanLanes.same_street(at, to) or dist < 40.0 and not UrbanLanes.sight_blocked(at, to)
	if e.mon_cooldown <= 0.0 and dist > 12.0 and dist < RANGE and seen and e.blind < EnemySystem.BLIND_NO_THROW:
		e.mon_state = AIM
		e.mon_timer = WINDUP
		return
	if seen and dist < FAR:
		# Off down the street, away from the car; it backs no further than it must.
		var away := (at - to) / dist
		var line := UrbanLanes.line_at(at.x, at.y, away.x, away.y)
		if line != UrbanLanes.NOWHERE:
			var u := UrbanLanes.along(line, at.x, at.y)
			var dir := signf(away.x if line.x == 1 else away.y)
			var spot := UrbanPlan.world_of(UrbanLanes.point(line, u + dir * 16.0, UrbanLanes.lane_v(line, u + dir * 16.0)))
			ctx.drive_toward(e, spot.x, spot.y, 1.0 if dist < NEAR else 0.35)
			return
	var aim := UrbanPlan.world_of(UrbanLanes.steer_point(at, to))
	ctx.drive_toward(e, aim.x, aim.y)


# Its shot has landed: Biome.on_spit().
func splash(x: float, z: float, ctx: BiomeContext) -> void:
	if ctx.distance_to_car(x, z) < POOL_RADIUS + 0.6:
		ctx.hurt_car(SPLASH, "tar", x, z)
	ctx.audio.monster_splat(ctx.loudness(x, z))
	ctx.dust(x, z, POOL_RADIUS * 0.6, 5, 4.0)
	if _pools.size() >= POOLS_MOST:
		_pools.pop_front()
	_pools.append(Vector3(x, z, POOL_SECONDS))


func update(dt: float, ctx: BiomeContext) -> void:
	for i in range(_pools.size() - 1, -1, -1):
		_pools[i].z -= dt
		if _pools[i].z <= 0.0:
			_pools.remove_at(i)
			continue
		if ctx.distance_to_car(_pools[i].x, _pools[i].y) < POOL_RADIUS:
			ctx.burn_car(BURN * dt, "tar")
			ctx.slow_car(DRAG, 9.0)


func draw_one(e: EnemySystem.Enemy, _time_s: float, ctx: BiomeContext) -> void:
	var y := ctx.ground(e.x, e.z)
	_bodies.push(e.x, y, e.z, e.heading)
	_arms.push(e.x - sin(e.heading) * 1.1, y + 1.7, e.z - cos(e.heading) * 1.1, e.heading, -0.5 + 1.1 * e.mon_anim)


func draw(time_s: float, ctx: BiomeContext) -> void:
	for pool in _pools:
		var grown := SimMath.saturate((POOL_SECONDS - pool.z) / 0.25) * SimMath.saturate(pool.z / 0.7)
		var r := POOL_RADIUS * grown
		_tar.push(pool.x, ctx.ground(pool.x, pool.y) + 0.1, pool.y, pool.x, 0.0, 0.0, r, 1.0, r)
		UrbanGlow.ring(pool.x, pool.y, POOL_RADIUS, Color(1.0, 0.45, 0.1, 0.8 * grown), 0.35, 1.7, time_s * 1.2)


static func _model() -> ArrayMesh:
	var kit := ModelKit.new()
	UrbanTollmen.wheels(kit, 1.0, 1.9, 0.95, 0.36)
	UrbanTollmen.wheels(kit, 1.0, -1.4, 0.95, 0.36)
	kit \
		.box(Vector3(2.0, 0.3, 5.6), Vector3(0.0, 0.85, -0.1), UrbanTollmen.BLACK) \
		.box(Vector3(2.0, 1.2, 1.2), Vector3(0.0, 1.6, 2.0), UrbanTollmen.YELLOW) \
		.box(Vector3(1.8, 0.5, 0.2), Vector3(0.0, 1.85, 2.58), UrbanTollmen.GLASS) \
		.cylinder(1.6, 1.7, 1.5, 10, Vector3(0.0, 1.75, 0.3), Color(0.32, 0.3, 0.32)) \
		.cylinder(1.4, 1.4, 0.08, 10, Vector3(0.0, 2.52, 0.3), TAR) \
		.cylinder(0.3, 0.3, 1.5, 6, Vector3(0.75, 2.4, 0.8), UrbanTollmen.STEEL) \
		.box(Vector3(0.9, 0.4, 0.2), Vector3(0.0, 1.2, 1.16), Color(1.0, 0.45, 0.08, 0.25)) \
		.box(Vector3(2.04, 0.2, 2.6), Vector3(0.0, 1.05, -1.4), UrbanTollmen.STEEL)
	UrbanTollmen.hazard(kit, 1.0, -2.92, 1.9, 0.34)
	return kit.build()


static func _arm() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.22, 0.22, 2.6), Vector3(0.0, 0.2, -0.5), UrbanTollmen.YELLOW) \
		.cylinder(0.9, 0.6, 0.4, 8, Vector3(0.0, 0.4, -1.8), UrbanTollmen.STEEL) \
		.cylinder(0.75, 0.75, 0.1, 8, Vector3(0.0, 0.58, -1.8), TAR) \
		.build()
