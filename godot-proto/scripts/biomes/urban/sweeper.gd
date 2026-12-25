class_name UrbanSweeper
extends BiomeCreature

# The Sweeper: a street-sweeping truck with a turbine where its brushes were.
# It rides at the head of a file and blows a hole in the smoke for whoever is
# behind it. The fan only works forwards: smoke that reaches the intake at its
# back hurts it twice over, and a net or a frost stops it while it holds. Dead,
# it lets go one large gust.

const KIND := "urban_sweeper"
const GUST_EVERY := 0.3
const GUST_AHEAD := 7.0
const GUST_REACH := 10.0
const GUST_SPEED := 16.0
const LAST_GUST := 18.0
const HOWL_EVERY := 1.7

var _bodies: SimMath.InstanceBatch
var _drums: SimMath.InstanceBatch


func _init() -> void:
	id = KIND
	title = "Sweeper"
	like = "drummer"
	mechanical = true
	gibs = "truck"
	stats = {"hp": 150.0, "ram_arc": 8.0}
	glows = [
		[Vector3(-0.8, 3.2, 1.2), UrbanTollmen.AMBER, 1.0], [Vector3(0.8, 3.2, 1.2), UrbanTollmen.AMBER, 1.0],
		[Vector3(0.0, 1.2, 3.0), Color(0.6, 0.85, 1.0), 1.4],
	]


static func register_icon() -> void:
	ThreatArt.register("sweeper", func(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
		for n in 5:
			var a := TAU * float(n) / 5.0 - PI * 0.5
			var out := Vector2(cos(a), sin(a))
			var aside := Vector2(-out.y, out.x)
			ci.draw_colored_polygon(PackedVector2Array([c + out * r * 0.18, c + (out * 0.9 + aside * 0.12) * r, c + (out * 0.62 + aside * 0.5) * r]), colour)
		ci.draw_circle(c, r * 0.2, colour))


func build(_ctx: BiomeContext) -> void:
	_bodies = add_batch(_model(), 4)
	_drums = add_batch(_drum(), 4)


func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	e.mon_timer = randf() * GUST_EVERY
	e.mon_cooldown = 0.5


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var at := UrbanPlan.local(e.x, e.z)
	var lead := clampf(ctx.distance_to_car(e.x, e.z) / 40.0, 0.2, 1.0)
	var aim := UrbanPlan.world_of(UrbanLanes.steer_point(at, UrbanPlan.local(car.x + car.vx * lead, car.z + car.vz * lead)))
	ctx.drive_toward(e, aim.x, aim.y)
	var stopped := e.net_timer > 0.0 or e.seize_timer > 0.0
	e.mon_anim = SimMath.damp(e.mon_anim, 0.0 if stopped else 1.0, 5.0, dt)
	e.mon_phase += dt * 22.0 * e.mon_anim
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	# What it breathes in: smoke at its back hurts it a second time.
	var behind := ctx.smoke.sample_density(e.x - fx * 2.8, e.z - fz * 2.8)
	if behind > EnemySystem.SMOKE_THRESHOLD:
		e.hp -= ctx.stats.smoke_damage * minf(behind, EnemySystem.SMOKE_DENSITY_CAP) * dt
		e.flinch = maxf(e.flinch, 0.3)
	if stopped:
		return
	e.mon_timer -= dt
	if e.mon_timer <= 0.0:
		e.mon_timer = GUST_EVERY
		ctx.smoke.shockwave(e.x + fx * GUST_AHEAD, e.z + fz * GUST_AHEAD, GUST_REACH, GUST_SPEED)
		if ctx.in_view(e.x, e.z):
			var side := SimMath.rand_signed(2.4)
			var px := e.x + fx * 4.5 + fz * side
			var pz := e.z + fz * 4.5 - fx * side
			ctx.smoke.emit(
				SmokeSystem.PUFF_DUST, px, ctx.ground(px, pz) + 0.4, pz,
				fx * 17.0 + fz * side * 1.5, 1.6, fz * 17.0 - fx * side * 1.5, 0.7, 1.4, 0.8, 0.5, 0.2,
			)
	e.mon_cooldown -= dt
	if e.mon_cooldown <= 0.0:
		e.mon_cooldown = HOWL_EVERY
		ctx.audio.drummer_beat(ctx.loudness(e.x, e.z) * 0.8)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	ctx.smoke.shockwave(e.x, e.z, LAST_GUST, GUST_SPEED * 1.2)
	ctx.ring(e.x, e.z, LAST_GUST)


func draw_one(e: EnemySystem.Enemy, _time_s: float, ctx: BiomeContext) -> void:
	var y := ctx.ground(e.x, e.z)
	_bodies.push(e.x, y, e.z, e.heading)
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	_drums.push(e.x + fx * 2.9, y + 1.25, e.z + fz * 2.9, e.heading, 0.0, e.mon_phase)


static func _model() -> ArrayMesh:
	var kit := ModelKit.new()
	UrbanTollmen.wheels(kit, 1.05, 1.3, 1.0, 0.4)
	UrbanTollmen.wheels(kit, 1.05, -1.6, 1.0, 0.4)
	kit \
		.box(Vector3(2.0, 0.4, 4.8), Vector3(0.0, 0.85, -0.2), UrbanTollmen.BLACK) \
		.box(Vector3(2.1, 1.3, 1.3), Vector3(0.0, 1.8, 1.1), UrbanTollmen.WHITE) \
		.box(Vector3(1.9, 0.6, 0.3), Vector3(0.0, 2.1, 1.65), UrbanTollmen.GLASS) \
		.box(Vector3(2.2, 1.5, 2.6), Vector3(0.0, 1.8, -1.1), Color(0.2, 0.62, 0.62)) \
		.box(Vector3(2.26, 0.3, 2.5), Vector3(0.0, 1.5, -1.1), UrbanTollmen.YELLOW) \
		.box(Vector3(0.26, 0.24, 0.26), Vector3(-0.8, 2.6, 1.1), UrbanTollmen.AMBER) \
		.box(Vector3(0.26, 0.24, 0.26), Vector3(0.8, 2.6, 1.1), UrbanTollmen.AMBER) \
		.cylinder(2.3, 2.3, 0.7, 12, Vector3(0.0, 1.25, 2.5), UrbanTollmen.STEEL, Vector3(PI * 0.5, 0.0, 0.0)) \
		.cylinder(2.5, 2.5, 0.2, 12, Vector3(0.0, 1.25, 2.85), UrbanTollmen.YELLOW, Vector3(PI * 0.5, 0.0, 0.0))
	# The intake: slats across the back.
	for n in 4:
		kit.box(Vector3(1.9, 0.16, 0.1), Vector3(0.0, 1.25 + 0.36 * float(n), -2.44), UrbanTollmen.BLACK, Vector3(0.4, 0.0, 0.0))
	UrbanTollmen.number(kit, 3, Vector3(0.0, 2.58, -1.1), 1.7, UrbanTollmen.WHITE)
	return kit.build()


static func _drum() -> ArrayMesh:
	var kit := ModelKit.new()
	for n in 6:
		var a := TAU * float(n) / 6.0
		kit.box(Vector3(0.3, 0.9, 0.08), Vector3(sin(a) * 0.52, cos(a) * 0.52, 0.0), UrbanTollmen.WHITE if n % 2 == 0 else UrbanTollmen.BLACK, Vector3(0.0, 0.0, -a))
	kit.cylinder(0.4, 0.5, 0.4, 8, Vector3(0.0, 0.0, 0.1), UrbanTollmen.RED, Vector3(PI * 0.5, 0.0, 0.0))
	return kit.build()
