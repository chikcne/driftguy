class_name DesertDevils
extends BiomeHazard

# Dust devils: whirlwinds that wander west across the corridor by day.
#
# Left alone one is a small moving obstacle that spins the car and throws
# bikes. Fed tyre smoke it carries that smoke on, west, into whatever is
# chasing the car: the Desert's lesson that smoke is a thing to be placed.
# It is not an enemy. It has no health, gives no scrap and counts against
# nothing.
#
# One devil (Devil.charge, the seconds of charge it has left):
#
#   plain --SOAK_SECONDS in fresh tyre smoke--> charged --charge runs out--> plain
#   charged --more fresh tyre smoke--> charged, for longer (up to CHARGE_MOST)
#
# "Fresh tyre smoke" is smoke the car laid within LAID_SECONDS, which the
# biome reports through note_smoke(): a charged devil's own cloud, dust and
# fire do not charge it.
#
# The round (from the clock): none before FROM; one every 50 s, shortening
# to 25 s from BUSY_FROM to BUSY_TO, then lengthening to 40 s; none start
# after UNTIL, when the wind drops and those alive fade out.

const FROM := 150.0
const BUSY_FROM := 540.0
const BUSY_TO := 720.0
const UNTIL := 840.0
const EVERY_AT_FIRST := 50.0
const EVERY_WHEN_BUSY := 25.0
const EVERY_AT_LAST := 40.0
const MOST := 3
const AHEAD := Vector2(150.0, 190.0)
const FIRST_AHEAD := 160.0
const ASIDE := 120.0
const LIFE := Vector2(40.0, 60.0)
const SPEED := 7.0
const CHARGED_SPEED := 9.0
const WESTING := 0.52 # radians either side of due west it may head
const WEAVE_METRES := 4.0
const WEAVE_SECONDS := 5.0
const REACH := 7.0
const CHARGED_REACH := 9.0
const CORE := 2.5
const FADE_IN := 1.5
const FADE_OUT := 3.0

const SAMPLE_EVERY := 0.25
const SMOKE_DENSITY := 0.6
const SOAK_SECONDS := 0.5
const CHARGE_SECONDS := 10.0
const CHARGE_MOST := 16.0
const LAID_SECONDS := 9.0
const LAID_REACH := 10.0
const LAID_STEP := 3.0 # metres between remembered places
const LAID_MOST := 48
const PUFFS_PER_SECOND := 6.0
const PUFF_RADIUS := 1.6
const PUFF_LIFE := 3.5
const DUST_PER_SECOND := 4.0

const CAR_YAW_KICK := -2.2 # anticlockwise seen from above, always
const CAR_SPEED_KEPT := 0.75
const CAR_REAR_GRIP := 0.4
const CAR_SLIP_SECONDS := 0.8
const CAR_REARM_SECONDS := 1.6
const LIGHT_KINDS := ["bike", "firebike", "scarab", "pod"]
const MIDDLE_KINDS := ["buggy", "bomber", "interceptor", "hoarder"]
const DAZE := 0.5
const SPIN := 5.0
const KNOCK := 8.0
const TEND_EVERY := 2 # raiders are looked at every other frame

const HEIGHT := 12.0
const SEGMENTS := 3
const FOOT_WIDTH := 1.2
const TOP_WIDTH := 5.0
const LEAN := 3.2 # metres the top leans toward the camera
# Darker than the sand it crosses, so that it shows against it at midday.
const SAND := Color(0.74, 0.53, 0.33)
const SAND_PALE := Color(0.93, 0.76, 0.52)


class Devil:
	extends RefCounted
	var x := 0.0 # where it is, weave included
	var z := 0.0
	var base_x := 0.0 # the straight line it weaves about
	var base_z := 0.0
	var heading := -PI * 0.5
	var age := 0.0
	var life := 50.0
	var dying := 0.0 # seconds of its fade left once it is going; 0 while it lives
	var charge := 0.0
	var soak := 0.0
	var sample := 0.0
	var puffs := 0.0
	var dust := 0.0
	var rearm := 0.0 # seconds until it can catch the car again
	var phase := 0.0
	var kind := SmokeSystem.PUFF_WHITE
	var color := Color.WHITE
	var color_2 := Color.WHITE
	var tint := 0.0 # 0 sand, 1 the smoke's colours: follows `charge`

	func reach() -> float:
		return lerpf(REACH, CHARGED_REACH, tint)

	func shown() -> float:
		var fade := SimMath.saturate(age / FADE_IN)
		if dying > 0.0:
			fade = minf(fade, dying / FADE_OUT)
		return fade


var devils: Array[Devil] = []
# How many have been charged this round, and what they threw: for the census.
var charged_count := 0
var thrown_count := 0

var _next := 0.0
var _sent_first := false
var _slip := 0.0
var _frame := 0
var _laid := PackedVector3Array() # (x, z, clock) of tyre smoke lately laid
var _near: Array[EnemySystem.Enemy] = []
var _funnels: SimMath.InstanceBatch
var _swirls: SimMath.InstanceBatch


func build(_ctx: BiomeContext) -> void:
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.vertex_color_use_as_albedo = true
	haze.vertex_color_is_srgb = true
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	_funnels = SimMath.InstanceBatch.new(_stage, _funnel_mesh(), haze, MOST * SEGMENTS, true, true, "DesertDevilFunnels")
	_batches.append(_funnels)
	var flat := haze.duplicate() as StandardMaterial3D
	flat.no_depth_test = true
	flat.render_priority = 18
	_swirls = SimMath.InstanceBatch.new(_stage, _swirl_mesh(), flat, MOST, true, false, "DesertDevilSwirls")
	_batches.append(_swirls)


func enter(_ctx: BiomeContext) -> void:
	devils.clear()
	_laid.clear()
	_next = 0.0
	_sent_first = false
	_slip = 0.0
	charged_count = 0
	thrown_count = 0


func exit(_ctx: BiomeContext) -> void:
	devils.clear()


# Tyre smoke was laid at a point: what a devil charges on.
func note_smoke(x: float, z: float, time_s: float) -> void:
	if not _laid.is_empty():
		var last := _laid[_laid.size() - 1]
		if (last.x - x) * (last.x - x) + (last.y - z) * (last.y - z) < LAID_STEP * LAID_STEP:
			_laid[_laid.size() - 1] = Vector3(last.x, last.y, time_s)
			return
	if _laid.size() >= LAID_MOST:
		_laid.remove_at(0)
	_laid.append(Vector3(x, z, time_s))


# Seconds between devils at a time of the round.
static func every_at(time_s: float) -> float:
	if time_s < BUSY_FROM:
		return lerpf(EVERY_AT_FIRST, EVERY_WHEN_BUSY, SimMath.saturate((time_s - FROM) / (BUSY_FROM - FROM)))
	return lerpf(EVERY_WHEN_BUSY, EVERY_AT_LAST, SimMath.saturate((time_s - BUSY_TO) / (UNTIL - BUSY_TO)))


func update(dt: float, ctx: BiomeContext) -> void:
	_frame += 1
	var blowing := ctx.time >= FROM and ctx.time < UNTIL
	if blowing:
		_next -= dt
		if _next <= 0.0 and devils.size() < MOST:
			_next = every_at(ctx.time)
			_start(ctx)
	else:
		_next = 0.0
	while not _laid.is_empty() and ctx.time - _laid[0].z > LAID_SECONDS:
		_laid.remove_at(0)

	if _slip > 0.0:
		_slip -= dt
		ctx.car_mods.scale_rear_grip(CAR_REAR_GRIP)

	for i in range(devils.size() - 1, -1, -1):
		var devil := devils[i]
		if not _advance(devil, dt, ctx, blowing):
			devils.remove_at(i)
			continue
		_take_smoke(devil, dt, ctx)
		_meet_car(devil, ctx)
		if (_frame + i) % TEND_EVERY == 0:
			_meet_raiders(devil, ctx)


func _start(ctx: BiomeContext) -> void:
	var car := ctx.car
	var devil := Devil.new()
	if not _sent_first:
		# The first of a round comes straight down the path at the car.
		_sent_first = true
		var on_path := Route.path_point_ahead(car.x, car.z, FIRST_AHEAD)
		devil.base_x = on_path.x
		devil.base_z = on_path.y
		devil.heading = atan2(car.x - on_path.x, car.z - on_path.y)
	else:
		var on_path := Route.path_point_ahead(car.x, car.z, randf_range(AHEAD.x, AHEAD.y))
		devil.base_x = on_path.x
		devil.base_z = on_path.y + SimMath.rand_signed(ASIDE)
		devil.heading = -PI * 0.5 + SimMath.rand_signed(WESTING)
	devil.x = devil.base_x
	devil.z = devil.base_z
	devil.life = randf_range(LIFE.x, LIFE.y)
	devil.phase = randf() * TAU
	devils.append(devil)


# Moves one on. False when it has blown itself out.
func _advance(devil: Devil, dt: float, ctx: BiomeContext, blowing: bool) -> bool:
	devil.age += dt
	devil.rearm = maxf(0.0, devil.rearm - dt)
	if devil.dying > 0.0:
		devil.dying -= dt
		if devil.dying <= 0.0:
			return false
	elif devil.age >= devil.life or not blowing or ctx.distance_to_car(devil.x, devil.z) > 320.0:
		devil.dying = FADE_OUT
	if devil.charge > 0.0:
		devil.charge -= dt
	devil.tint = SimMath.damp(devil.tint, 1.0 if devil.charge > 0.0 else 0.0, 4.0, dt)
	var speed := lerpf(SPEED, CHARGED_SPEED, devil.tint)
	var fx := sin(devil.heading)
	var fz := cos(devil.heading)
	devil.base_x += fx * speed * dt
	devil.base_z += fz * speed * dt
	var weave := WEAVE_METRES * sin(devil.age * TAU / WEAVE_SECONDS + devil.phase)
	devil.x = devil.base_x + fz * weave
	devil.z = devil.base_z - fx * weave
	if not ctx.in_view(devil.x, devil.z, 14.0):
		return true
	# Sand kicked up at its foot.
	devil.dust += DUST_PER_SECOND * devil.shown() * dt
	while devil.dust >= 1.0:
		devil.dust -= 1.0
		var a := randf() * TAU
		var r := randf_range(0.6, 2.4)
		var px := devil.x + sin(a) * r
		var pz := devil.z + cos(a) * r
		ctx.smoke.emit(
			SmokeSystem.PUFF_DUST, px, ctx.ground(px, pz) + 0.3, pz,
			cos(a) * 4.0 + fx * speed, randf_range(1.5, 3.2), -sin(a) * 4.0 + fz * speed,
			randf_range(0.7, 1.1), 1.4, randf_range(0.8, 1.3), 0.6, 0.2,
		)
	return true


# Charges it on fresh tyre smoke, and has a charged one give that smoke out.
func _take_smoke(devil: Devil, dt: float, ctx: BiomeContext) -> void:
	devil.sample -= dt
	if devil.sample <= 0.0 and devil.dying <= 0.0:
		devil.sample = SAMPLE_EVERY
		if _in_fresh_smoke(devil, ctx):
			devil.soak += SAMPLE_EVERY
			if devil.soak >= SOAK_SECONDS:
				_charge(devil, ctx)
		elif devil.charge <= 0.0:
			devil.soak = 0.0
	if devil.charge <= 0.0:
		return
	devil.puffs += PUFFS_PER_SECOND * devil.shown() * dt
	while devil.puffs >= 1.0:
		devil.puffs -= 1.0
		var a := randf() * TAU
		var r := sqrt(randf()) * CHARGED_REACH
		var px := devil.x + sin(a) * r
		var pz := devil.z + cos(a) * r
		# It turns with the wind, anticlockwise, and drifts on with the devil.
		ctx.smoke.emit(
			devil.kind, px, ctx.ground(px, pz) + randf_range(0.5, 3.0), pz,
			-cos(a) * 2.5 + sin(devil.heading) * CHARGED_SPEED * 0.6, randf_range(0.3, 1.0), sin(a) * 2.5 + cos(devil.heading) * CHARGED_SPEED * 0.6,
			PUFF_RADIUS, 0.5, PUFF_LIFE, 1.0, 0.0,
		)


func _in_fresh_smoke(devil: Devil, ctx: BiomeContext) -> bool:
	var near := false
	for laid in _laid:
		if (laid.x - devil.x) * (laid.x - devil.x) + (laid.y - devil.z) * (laid.y - devil.z) < LAID_REACH * LAID_REACH:
			near = true
			break
	return near and ctx.smoke.sample_density(devil.x, devil.z) >= SMOKE_DENSITY


func _charge(devil: Devil, ctx: BiomeContext) -> void:
	var first := devil.charge <= 0.0
	devil.charge = CHARGE_SECONDS if first else minf(CHARGE_MOST, devil.charge + SAMPLE_EVERY * 2.0)
	var mix: SmokeMixtures.MixDef = ctx.main._active_smoke_mix()
	devil.kind = mix.puff_kind if mix != null else SmokeSystem.PUFF_WHITE
	devil.color = mix.color if mix != null else Color(0.96, 0.95, 0.92)
	devil.color_2 = mix.secondary_color if mix != null and mix.tier > 1 else devil.color
	if first:
		charged_count += 1
		ctx.audio.oil_ignite(ctx.loudness(devil.x, devil.z))
		ctx.ring(devil.x, devil.z, CHARGED_REACH)


# A plain one spins a car that drives through its core. A charged one, which
# is the player's own, lets the car through.
func _meet_car(devil: Devil, ctx: BiomeContext) -> void:
	if devil.charge > 0.0 or devil.rearm > 0.0 or devil.shown() < 0.6:
		return
	if ctx.distance_to_car(devil.x, devil.z) > CORE:
		return
	devil.rearm = CAR_REARM_SECONDS
	ctx.car_mods.kick_yaw(CAR_YAW_KICK)
	ctx.car.vx *= CAR_SPEED_KEPT
	ctx.car.vz *= CAR_SPEED_KEPT
	_slip = CAR_SLIP_SECONDS
	ctx.shake(0.4)
	ctx.audio.thud(0.6)
	ctx.dust(devil.x, devil.z, 2.0, 8, 4.0)


# Dazes the raiders in its reach, and in its core throws the light ones and
# spins the middling ones out. Trucks and heavier, monsters and the nemesis
# take no notice.
func _meet_raiders(devil: Devil, ctx: BiomeContext) -> void:
	if devil.shown() < 0.6:
		return
	var reach := devil.reach()
	ctx.enemies.all_within(devil.x, devil.z, reach, _near)
	for e in _near:
		if e.life != EnemySystem.LIFE_ACTIVE or e.tier > 0:
			continue
		var kind: String = e.spec.kind
		var light := LIGHT_KINDS.has(kind)
		if not light and not MIDDLE_KINDS.has(kind):
			continue
		e.blind = maxf(e.blind, DAZE)
		e.reel = maxf(e.reel, DAZE)
		var dx: float = e.x - devil.x
		var dz: float = e.z - devil.z
		var apart := sqrt(dx * dx + dz * dz)
		if apart > CORE + float(e.spec.radius):
			continue
		if light:
			thrown_count += 1
			e.spin = SPIN * 2.0
			ctx.hurt_enemy(e, e.hp + 1.0)
		elif e.knock_x * e.knock_x + e.knock_z * e.knock_z < 4.0:
			var out := maxf(apart, 0.1)
			e.spin = SPIN
			e.knock_x = dx / out * KNOCK
			e.knock_z = dz / out * KNOCK


func draw(time_s: float, ctx: BiomeContext) -> void:
	var day: Color = WorldLook.mood_at(ctx.time)["unlit_tint"]
	for devil in devils:
		var reach := devil.reach()
		if not ctx.in_view(devil.x, devil.z, reach + HEIGHT):
			continue
		var shown := devil.shown()
		var ground := ctx.ground(devil.x, devil.z)
		var sand := SAND * day
		var pale := SAND_PALE * day
		var body := sand.lerp(devil.color, devil.tint)
		var body_2 := pale.lerp(devil.color_2, devil.tint)
		var swell := 1.0 + 0.25 * devil.tint
		for s in SEGMENTS:
			var from := float(s) / float(SEGMENTS)
			var mid := from + 0.5 / float(SEGMENTS)
			var width := lerpf(FOOT_WIDTH, TOP_WIDTH, mid) * swell * (0.4 + 0.6 * shown)
			# Each turns at its own rate, and the column snakes as it leans.
			var sway := 0.5 + 0.9 * mid
			var ox := sin(time_s * 2.3 + devil.phase + float(s) * 1.9) * sway
			var oz := cos(time_s * 1.7 + devil.phase + float(s) * 2.6) * sway - LEAN * mid * mid
			_funnels.push(
				devil.x + ox, ground + HEIGHT * from * shown, devil.z + oz,
				-time_s * (5.2 - 1.3 * float(s)) + devil.phase, 0.0, 0.0,
				width, HEIGHT / float(SEGMENTS) * shown * 1.12, width,
			)
			var tone := body if s % 2 == 0 else body_2
			_funnels.tint(Color(tone.r, tone.g, tone.b, (0.86 - 0.12 * float(s)) * shown))
		_swirls.push(devil.x, ground + 0.3, devil.z, -time_s * 2.6 + devil.phase, 0.0, 0.0, reach, 1.0, reach)
		_swirls.tint(Color(body.r, body.g, body.b, 0.7 * shown))


# One length of funnel, a unit tall and a unit across at its top: a faceted
# cone with pale streaks wound round it, so that its turning shows.
static func _funnel_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(1.0, 0.62, 1.0, 9, Vector3(0.0, 0.5, 0.0), Color(1.0, 1.0, 1.0))
	for i in 3:
		var a := TAU * float(i) / 3.0
		kit.box(Vector3(0.16, 1.02, 0.05), Vector3(sin(a) * 0.42, 0.5, cos(a) * 0.42), Color(0.8, 0.8, 0.8), Vector3(0.0, a, 0.5))
	return kit.build()


# The ground it has hold of: two broken rings, a unit in radius.
static func _swirl_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	for ring in 2:
		var radius := 1.0 - 0.36 * float(ring)
		var arcs := 15 - 3 * ring
		for i in arcs:
			if i % 3 == 2:
				continue
			var a := TAU * float(i) / float(arcs) + float(ring) * 0.7
			kit.box(Vector3(TAU * radius / float(arcs) * 1.02, 0.02, 0.15 - 0.04 * float(ring)), Vector3(sin(a) * radius, 0.0, cos(a) * radius), Color(1.0, 1.0, 1.0), Vector3(0.0, a, 0.0))
	return kit.build()
