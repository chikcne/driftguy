class_name SuburbMortar
extends BiomeCreature

# The Garden Mortar: a quad bike towing a drainpipe mortar, its gunner in a
# deckchair on the trailer. It stands 26 to 44 m off, on the next street over
# when the car is in one, and lobs paint tins over the roofs. Each leaves a
# patch of fire. Smoke on the line to the car makes it lob wide; houses do
# not. The shot is the dromedary's (MonsterSystem), told apart by its kind in
# BiomeSuburban.on_spit().

const KIND := "mortar"
const NEAR := 26.0
const FAR := 44.0
const RANGE := 50.0
const COOLDOWN := 4.6
const WINDUP := 0.7
const BLAST_RADIUS := 3.2
const BLAST_DAMAGE := 10.0
const FIRE_SECONDS := 3.0
const FIRE_DAMAGE := 6.0

const ROAM := 0
const AIM := 1

var _bodies: SimMath.InstanceBatch


func _init() -> void:
	id = KIND
	title = "Garden Mortar"
	like = "camel"
	mechanical = true
	gibs = "buggy"
	stats = {
		"hp": 130.0, "speed": 13.5, "accel": 10.0, "turn": 1.9, "grip": 3.0, "damage": BLAST_DAMAGE, "scrap": 14.0,
		"radius": 1.9, "half_length": 2.6, "half_width": 0.9, "height": 2.0, "mass": 1.1,
	}
	glows = [[Vector3(0.0, 1.5, 1.6), SuburbWatch.AMBER, 0.7]]


func build(_ctx: BiomeContext) -> void:
	_bodies = add_batch(_model(), 6)


func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	e.mon_state = ROAM
	e.mon_cooldown = randf_range(1.5, 3.0)
	e.ai_side = 1.0 if randf() < 0.5 else -1.0


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var dx := e.x - car.x
	var dz := e.z - car.z
	var dist := sqrt(dx * dx + dz * dz) + 0.001
	e.mon_cooldown -= dt
	if e.mon_state == AIM:
		e.mon_timer -= dt
		e.mon_anim = SimMath.damp(e.mon_anim, 1.0, 9.0, dt)
		# Turns the trailer on the car as it brakes.
		ctx.drive_toward(e, car.x, car.z, 0.12)
		if e.mon_timer <= 0.0:
			ctx.enemies.monsters._spit(e, car, ctx.smoke, ctx.damage_scale)
			e.mon_anim = -0.6
			e.mon_state = ROAM
			e.mon_cooldown = COOLDOWN * randf_range(0.85, 1.2)
		return
	e.mon_anim = SimMath.damp(e.mon_anim, 0.0, 6.0, dt)
	if e.mon_cooldown <= 0.0 and dist > 12.0 and dist < RANGE and e.blind < EnemySystem.BLIND_NO_THROW:
		e.mon_state = AIM
		e.mon_timer = WINDUP
		return
	var target := _stand(e, Vector2(car.x + car.vx * 0.8, car.z + car.vz * 0.8), dist, dx / dist, dz / dist)
	ctx.drive_toward(e, target.x, target.y, 1.0 if dist > FAR or dist < NEAR else 0.7)


# Where it wants to be: on the next street over, level with the car, when
# that street lies within its band, and otherwise a circle round the car.
func _stand(e: EnemySystem.Enemy, car: Vector2, dist: float, out_x: float, out_z: float) -> Vector2:
	var at := SuburbPlan.local(e.x, e.z)
	var to := SuburbPlan.local(car.x, car.y)
	if SuburbPlan.in_grid(at.x) and SuburbPlan.in_grid(to.x) and dist < 160.0:
		# The alley behind the houses on its side of the car's street.
		var side := 1.0 if at.y > to.y else -1.0
		var street := float(SuburbStreets.nearest_street(to.y)) * SuburbPlan.BLOCK_Z
		var stand := Vector2(to.x + e.ai_side * 12.0, street + side * (SuburbPlan.EDGE + SuburbPlan.ALLEY_V))
		if absf(at.y - stand.y) < 14.0:
			return SuburbPlan.world(stand.x, stand.y)
		# Get there by road.
		var a := SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(at.x))
		if absf(at.x - a) < 8.0:
			return SuburbPlan.world(a, stand.y)
		var via := SuburbStreets.steer_point(at, Vector2(SuburbPlan.avenue_bx(SuburbStreets.nearest_avenue(stand.x)), stand.y))
		return SuburbPlan.world(via.x, via.y)
	if dist > FAR:
		return car
	var round_x := out_z * e.ai_side
	var round_z := -out_x * e.ai_side
	if dist < NEAR:
		return Vector2(e.x + (out_x * 0.8 + round_x * 0.6) * 14.0, e.z + (out_z * 0.8 + round_z * 0.6) * 14.0)
	return Vector2(e.x + (round_x - out_x * 0.1) * 14.0, e.z + (round_z - out_z * 0.1) * 14.0)


func draw_one(e: EnemySystem.Enemy, _time_s: float, ctx: BiomeContext) -> void:
	_bodies.push(e.x, ctx.ground(e.x, e.z), e.z, e.heading, -0.12 * e.mon_anim)


static func _model() -> ArrayMesh:
	var kit := ModelKit.new()
	SuburbWatch._wheels(kit, 0.6, 1.9, 0.66, 0.3)
	SuburbWatch._wheels(kit, 0.6, 0.8, 0.66, 0.3)
	SuburbWatch._wheels(kit, 0.78, -1.5, 0.7, 0.24)
	kit \
		.box(Vector3(0.7, 0.4, 1.9), Vector3(0.0, 0.7, 1.35), SuburbWatch.YELLOW) \
		.box(Vector3(0.9, 0.08, 0.1), Vector3(0.0, 1.15, 1.8), SuburbWatch.TRIM) \
		.blob(0.24, Vector3(0.0, 1.55, 1.1), Palette.RAIDER_BONE, Vector3.ONE, 0.05) \
		.box(Vector3(0.44, 0.55, 0.3), Vector3(0.0, 1.15, 1.05), SuburbWatch.ORANGE) \
		.box(Vector3(0.1, 0.1, 1.4), Vector3(0.0, 0.5, -0.1), SuburbWatch.TRIM) \
		.box(Vector3(1.5, 0.14, 2.3), Vector3(0.0, 0.62, -1.5), SuburbWatch.WHITE) \
		.cylinder(0.62, 0.72, 1.7, 8, Vector3(0.0, 1.45, -1.0), Color(0.62, 0.66, 0.7), Vector3(0.55, 0.0, 0.0)) \
		.cylinder(0.74, 0.74, 0.14, 8, Vector3(0.0, 2.1, -0.6), SuburbWatch.ORANGE, Vector3(0.55, 0.0, 0.0)) \
		.box(Vector3(0.7, 0.08, 0.7), Vector3(0.0, 0.95, -2.2), Color(0.3, 0.55, 0.85)) \
		.box(Vector3(0.7, 0.8, 0.08), Vector3(0.0, 1.3, -2.55), Color(0.3, 0.55, 0.85), Vector3(-0.35, 0.0, 0.0)) \
		.blob(0.22, Vector3(0.0, 1.6, -2.2), Palette.RAIDER_BONE, Vector3.ONE, 0.05) \
		.box(Vector3(0.5, 0.5, 0.3), Vector3(0.0, 1.2, -2.2), SuburbWatch.YELLOW)
	for x: float in [-0.5, 0.5]:
		kit.cylinder(0.32, 0.32, 0.34, 7, Vector3(x, 0.88, -1.7), Color(0.85, 0.2, 0.2) if x < 0.0 else Color(0.2, 0.45, 0.85))
	return kit.build()
