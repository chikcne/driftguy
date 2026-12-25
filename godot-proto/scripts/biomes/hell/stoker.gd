class_name Stoker
extends BiomeCreature

# Hell's own raider: a long black car with one tall smokestack, that lays
# Pall in a ring round the car. Brief: design/biomes/hell.md, section 5.
#
#   APPROACH --within CIRCLE_FROM--> CIRCLE (laying) --> STOKE (not laying) --> CIRCLE ...
#   any --tyre smoke on it--> SMOTHERED --> STOKE
#   CIRCLE --its own trail burns back to it--> BACKFIRED (stalled) --> STOKE
#
# It rides at the car's own speed and a little more. A car driving flat out
# leaves it and its trail behind; one that drifts on the spot is walled in.
# Spawns alternate clockwise and anticlockwise, so two close a ring from both
# ends. When it dies its boiler bursts and everything it laid burns.
#
# The same script is the ring's Stokers (`ring`): they take evenly spaced
# places round the car, wait for each other, and lay the first time longer.

const ID := "hell_stoker"
const RING_ID := "hell_ring_stoker"

const APPROACH := 0
const CIRCLE := 1
const STOKE := 2
const SMOTHERED := 3
const BACKFIRED := 4

const CIRCLE_FROM := 45.0
const CIRCLE_AT := 20.0
const CIRCLE_SECONDS := 6.0
const RING_AT := 22.0
const RING_SECONDS := 8.0
const RING_WAIT := 7.0
const STOKE_AT := 28.0
const STOKE_SECONDS := 3.5
const FLARE_SECONDS := 0.7
const FASTER := 8.0
const SLOWEST := 16.0
const SMOTHER_AT := 0.45
const SMOTHER_SECONDS := 2.0
const BACKFIRE_SHARE := 0.4
const BACKFIRE_SECONDS := 2.0
const COLD_SECONDS := 5.0
const LOST := 210.0

const BODY := Color(0.1, 0.085, 0.095)
const BODY_LIGHT := Color(0.2, 0.17, 0.18)
const SEAM := Color(1.0, 0.36, 0.07)

static var _next_way := 1.0

var pall: Pall
var lights: HellLights
var ring := false
var laid := 0 # segments laid, for the tools
var backfires := 0

var _bodies: SimMath.InstanceBatch
var _live: Array[EnemySystem.Enemy] = []
var _ring_from := 0.0


class Boiler:
	extends RefCounted
	var way := 1.0 # 1 clockwise, seen from above
	var cold := 0.0 # seconds it cannot lay for
	var lx := 0.0 # where it last laid
	var lz := 0.0
	var chuffs := 0
	var place := -1.0 # its bearing in the ring while the ring forms; under 0, none
	var age := 0.0


func _init(as_ring: bool = false) -> void:
	ring = as_ring
	id = RING_ID if ring else ID
	title = "Stoker Ring" if ring else "Stokers"
	like = "interceptor"
	# The brief's 31 m/s and 95 health, before Hell's own baseline.
	stats = {
		"hp": 80.0, "speed": 25.0, "accel": 18.0, "turn": 2.4, "grip": 3.0, "damage": 7.0, "scrap": 9.0, "mass": 0.9,
		"radius": 1.8, "half_length": 2.3, "half_width": 1.0, "height": 1.7, "sway": 0.6, "front_armor": 8.0,
	}
	mechanical = true
	gibs = "interceptor"
	glows = [[Vector3(0.0, 0.7, 2.4), SEAM, 1.3], [Vector3(0.0, 0.6, -2.4), SEAM, 1.0]]
	ThreatArt.register("ring" if ring else "stoker", _ring_icon if ring else _icon)


static func _icon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-0.8, 0.15) * r, Vector2(1.6, 0.45) * r), color)
	ci.draw_rect(Rect2(c + Vector2(-0.05, -0.35) * r, Vector2(0.32, 0.5) * r), color)
	ci.draw_circle(c + Vector2(0.0, -0.6) * r, r * 0.26, color)
	ci.draw_circle(c + Vector2(-0.38, -0.72) * r, r * 0.2, color)
	ci.draw_circle(c + Vector2(-0.68, -0.62) * r, r * 0.13, color)


static func _ring_icon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_arc(c, r * 0.72, 0.0, TAU, 24, color, r * 0.22)
	for n in 3:
		var a := TAU * float(n) / 3.0 - PI * 0.5
		ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.72, r * 0.27, color)


func build(ctx: BiomeContext) -> void:
	HellSounds.add_to(ctx.audio)
	var hot := BiomeProps._self_lit(SEAM, 1.0)
	var kit := ModelKit.new()
	kit.box(Vector3(1.9, 0.6, 4.7), Vector3(0.0, 0.62, 0.0), BODY)
	kit.box(Vector3(1.5, 0.5, 1.7), Vector3(0.0, 0.85, 1.35), BODY_LIGHT)
	kit.box(Vector3(1.5, 0.55, 1.1), Vector3(0.0, 1.15, 0.05), BODY)
	kit.box(Vector3(1.3, 0.24, 0.08), Vector3(0.0, 1.2, 0.62), hot)
	kit.box(Vector3(1.95, 0.1, 3.8), Vector3(0.0, 0.42, 0.0), hot)
	# The boiler behind the cab, and the stack.
	kit.cylinder(1.35, 1.35, 1.7, 9, Vector3(0.0, 1.1, -1.35), BODY_LIGHT, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(1.42, 1.42, 0.16, 9, Vector3(0.0, 1.1, -1.0), hot, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(0.55, 0.8, 1.9, 8, Vector3(0.0, 2.4, -1.0), BODY)
	kit.cylinder(1.0, 0.55, 0.4, 8, Vector3(0.0, 3.4, -1.0), BODY_LIGHT)
	kit.cylinder(0.8, 0.8, 0.12, 8, Vector3(0.0, 3.62, -1.0), hot)
	for side: float in [-1.0, 1.0]:
		for along: float in [1.45, -1.5]:
			kit.cylinder(0.92, 0.92, 0.36, 9, Vector3(0.98 * side, 0.46, along), Color(0.05, 0.045, 0.05), Vector3(0.0, 0.0, PI * 0.5))
			kit.cylinder(0.46, 0.46, 0.4, 7, Vector3(0.98 * side, 0.46, along), hot, Vector3(0.0, 0.0, PI * 0.5))
	_bodies = add_batch(kit.build(), 14)


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var b := Boiler.new()
	b.way = _next_way
	_next_way = -_next_way
	b.lx = e.x
	b.lz = e.z
	e.data = b
	e.mon_state = APPROACH
	e.mon_timer = 0.0
	if ring:
		_live = _live.filter(func(other: EnemySystem.Enemy) -> bool: return other.life == EnemySystem.LIFE_ACTIVE)
		if _live.is_empty() or ctx.time - _ring_from > 6.0:
			_live.clear()
			_ring_from = ctx.time
		_live.append(e)
		for n in _live.size():
			(_live[n].data as Boiler).place = TAU * float(n) / float(_live.size())


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	# Its boiler bursts, and lights what it laid.
	pall.light_trail_of(e)
	pall.light_at(e.x, e.z, 3.0)
	ctx.audio.play(HellSounds.BACKFIRE, ctx.loudness(e.x, e.z) * 0.6, 1.5)


# The flame has run back up its trail.
func flash_back(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if e.mon_state != CIRCLE:
		return
	backfires += 1
	var b: Boiler = e.data
	b.cold = COLD_SECONDS
	e.mon_state = BACKFIRED
	e.mon_timer = BACKFIRE_SECONDS
	ctx.hurt_enemy(e, e.max_hp * BACKFIRE_SHARE)
	ctx.audio.play(HellSounds.BACKFIRE, ctx.loudness(e.x, e.z) * 0.7, 1.3)
	ctx.gibs.sparks(e.x, ctx.ground(e.x, e.z) + 2.5, e.z, 16, 14.0, 0.0, 0.0)


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var b: Boiler = e.data
	var car := ctx.car
	b.age += dt
	b.cold = maxf(0.0, b.cold - dt)
	e.mon_timer -= dt
	var away := ctx.distance_to_car(e.x, e.z)
	if away > LOST and b.age > 8.0:
		ctx.dismiss(e)
		return
	if e.mon_state != BACKFIRED and ctx.smoke.sample_density(e.x, e.z) >= SMOTHER_AT:
		e.mon_state = SMOTHERED
		e.mon_timer = SMOTHER_SECONDS
	match e.mon_state:
		APPROACH:
			var ready := away < CIRCLE_FROM
			if b.place >= 0.0 and b.age < RING_WAIT + 6.0:
				ready = _ring_ready(ctx)
			if ready:
				_circle(e, b, ctx)
		CIRCLE:
			if e.mon_timer <= 0.0:
				e.mon_state = STOKE
				e.mon_timer = STOKE_SECONDS
				b.chuffs = 0
				b.place = -1.0
			elif b.cold <= 0.0:
				_lay(e, b)
		STOKE:
			# Three chuffs with the stack flaring, and then it lays again.
			var due := 3 - int(ceilf(maxf(0.0, e.mon_timer) / FLARE_SECONDS * 3.0))
			if due > b.chuffs and e.mon_timer < FLARE_SECONDS:
				b.chuffs = due
				ctx.audio.play(HellSounds.CHUFF, ctx.loudness(e.x, e.z) * 0.7, 0.9 + 0.15 * float(due))
			if e.mon_timer <= 0.0:
				if away < CIRCLE_FROM + 10.0:
					_circle(e, b, ctx)
				else:
					e.mon_state = APPROACH
		SMOTHERED, BACKFIRED:
			if e.mon_timer <= 0.0:
				e.mon_state = STOKE
				e.mon_timer = STOKE_SECONDS
				b.chuffs = 0
	if e.mon_state == BACKFIRED:
		var stop := exp(-3.0 * dt)
		e.vx *= stop
		e.vz *= stop
		return
	_ride(e, b, away, ctx)


func _circle(e: EnemySystem.Enemy, b: Boiler, _ctx: BiomeContext) -> void:
	e.mon_state = CIRCLE
	e.mon_timer = RING_SECONDS if b.place >= 0.0 else CIRCLE_SECONDS
	b.lx = e.x
	b.lz = e.z


# The ring starts laying when every one still alive has come up, or the first
# has waited long enough.
func _ring_ready(ctx: BiomeContext) -> bool:
	if ctx.time - _ring_from > RING_WAIT:
		return true
	for other in _live:
		if other.life == EnemySystem.LIFE_ACTIVE and ctx.distance_to_car(other.x, other.z) > CIRCLE_FROM:
			return false
	return true


func _lay(e: EnemySystem.Enemy, b: Boiler) -> void:
	var tail := 2.6
	var x := e.x - sin(e.heading) * tail
	var z := e.z - cos(e.heading) * tail
	if (x - b.lx) * (x - b.lx) + (z - b.lz) * (z - b.lz) >= Pall.SPACING * Pall.SPACING:
		b.lx = x
		b.lz = z
		laid += 1
		pall.lay(x, z, e)


# Round the car at its distance: it aims at the point of the ring a little
# ahead of its own bearing, carried along with the car.
func _ride(e: EnemySystem.Enemy, b: Boiler, away: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var out := STOKE_AT
	if e.mon_state == CIRCLE:
		out = RING_AT if ring and b.place >= 0.0 else CIRCLE_AT
	elif e.mon_state == APPROACH:
		out = 32.0 if b.place >= 0.0 else CIRCLE_AT
	var bearing := atan2(e.x - car.x, e.z - car.z)
	var ahead := 0.55 * b.way
	if e.mon_state == APPROACH:
		ahead = 0.0
		if b.place >= 0.0:
			# To its own place in the ring, the long way round if need be.
			ahead = clampf(SimMath.wrap_angle(b.place - bearing), -0.7, 0.7)
	var lead := clampf(away / 30.0, 0.35, 1.2)
	var tx := car.x + car.vx * lead + sin(bearing + ahead) * out
	var tz := car.z + car.vz * lead + cos(bearing + ahead) * out
	var top := e.spec.speed as float
	var want := top
	if e.mon_state != APPROACH and away < out + 14.0:
		want = clampf(car.speed + FASTER, SLOWEST, top)
	ctx.drive_toward(e, tx, tz, want / top)


func draw_rolls_dice() -> bool:
	return true


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var b: Boiler = e.data
	var y := ctx.ground(e.x, e.z)
	_bodies.push(e.x, y, e.z, e.heading, 0.0, 0.05 * sin(time_s * 13.0 + e.sway_phase) * e.blind)
	var sx := e.x - sin(e.heading) * 1.0
	var sz := e.z - cos(e.heading) * 1.0
	var glow := 0.35
	match e.mon_state:
		CIRCLE:
			glow = 0.55
			if randf() < 0.3:
				ctx.smoke.emit(SmokeSystem.PUFF_SOOT, sx, y + 3.8, sz, SimMath.rand_signed(0.6), 1.6, SimMath.rand_signed(0.6), 0.6, 1.4, 0.7, 0.9, 0.4)
		STOKE:
			glow = lerpf(0.3, 1.0, 1.0 - SimMath.saturate(e.mon_timer / STOKE_SECONDS))
			if e.mon_timer < FLARE_SECONDS:
				glow = 1.8 + 1.2 * float(b.chuffs % 2)
		SMOTHERED:
			glow = 0.1
		BACKFIRED:
			glow = 1.0 + sin(time_s * 40.0)
	lights.glow(sx, y + 3.8, sz, SEAM * glow, 1.6 + 1.5 * glow)
