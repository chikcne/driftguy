class_name Motherlode
extends BiomeCreature

# The Magma's nemesis: the thing whose breathing is the tide. A serpent of
# basalt plate over a white-hot core, 46 m long, that lives under the lava and
# comes up to breathe. Brief: design/biomes/magma.md, section 6.
#
# One Enemy is one Motherlode: its health pool, and its head. It is shielded
# while it is under. Every copy lives by one turn of the tide, TURN seconds,
# kept in `_turn`, so that they all surface in the same breath:
#
#   ARRIVE (once) --the lake draws back, and it comes up and roars-->
#   CIRCLE 0-22 --> EBB 22-26 --> INHALE 26-31 --> TELL --> EXHALE --> DIVE 34.3-40 --> CIRCLE
#
# INHALE is the opening: the gills are open and the smoke at its mouth does
# three times its damage. A frost crust under the head pins it there up to
# PIN_MOST seconds longer; that one breathes out late and dives late.
#
# In CIRCLE it lobs slag, and at SWELL_AT sends a Swell over the land, or, if
# the car has been sitting on cold ground, a Lunge across the road:
#
#   LUNGE_WARN (a ring; it stops following for the last second) --> LUNGE_DOWN (stunned on the deck) --> back under

const ID := "magma_motherlode"
const HEALTH := 180000.0 # 10,000 on the clock and the baseline of 30:00
const TURN := 40.0
const CIRCLE_END := 22.0
const EBB_END := 26.0
const INHALE_END := 31.0
const TELL_END := 31.8
const EXHALE_END := 34.3
const PIN_MOST := 3.0
const ARRIVE_EBB := 6.0
const ARRIVE_ROAR := 4.0

const CIRCLE := 0
const EBB := 1
const INHALE := 2
const TELL := 3
const EXHALE := 4
const DIVE := 5
const ARRIVE := 6

const HEAD_HEIGHT := 9.0
const HEAD_RADIUS := 4.6
const SEGMENTS := 10
const EBB_DROP := 0.3
const ARRIVE_DROP := 0.6
const ORBIT := Vector2(45.0, 70.0)
const ORBIT_SPEED := 30.0
const MORTAR_EVERY := 6.0
const GLOB_RADIUS := 2.8
const GLOB_DAMAGE := 14.0
const GLOB_SPREAD := 9.0
const SURFACE := Vector2(14.0, 40.0)
const APART := deg_to_rad(60.0)
const LOST := 170.0 # further from the car than this, under the lava, it comes up somewhere nearer
const INHALE_REACH := 30.0
const INHALE_FADE := 45.0
const INHALE_PULL := 6.0
const RAIDER_PULL := 12.0
const BITE_REACH := 5.0
const BITE_DAMAGE := 40.0
const BITE_THROW := 18.0
const MOUTH_SMOKE := 2.0 # added to the smoke's own damage: three times in all
const CONE_LENGTH := 42.0
const CONE_DAMAGE := 28.0
const CONE_TURN := 0.6
const STEAM_SHARE := 0.02
const STEAM_FLASHES := 3
const SWELL_AT := 10.0
const SWELL_WARN := 2.5
const SWELL_WIDTH := 60.0
const SWELL_LANES := 12
const SWELL_SPEED := 14.0
const SWELL_REACH := 70.0
const SWELL_DAMAGE := 12.0
const SWELL_SHOVE := 8.0
const COLD_SECONDS := 8.0
const LUNGE_WARN := 1.6
const LUNGE_FIXED := 1.0
const LUNGE_RADIUS := 8.0
const LUNGE_DAMAGE := 30.0
const LUNGE_THROW := 14.0
const LUNGE_STUN := 3.0
const EELS_FROM := 3
const EELS_MOST := 6
const SHOCK_SHARE := 0.3

const CORE := Color(2.6, 1.9, 1.0)
const CORE_SHUT := Color(1.5, 0.45, 0.08)

var tide: LavaTide
var alive := 0
var breaths := 0 # how many times one has surfaced, for the tools

var _turn := 0.0
var _arriving := -1.0
var _minds: Array[Mind] = []
var _globs: Array[Glob] = []
var _swells: Array[Swell] = []
var _on_cold := 0.0
var _frosted: Array[Vector3] = [] # where Frost smoke lies: (x, z, seconds left)
var _suck := 0.0
var _heads: SimMath.InstanceBatch
var _gills: SimMath.InstanceBatch
var _bodies: SimMath.InstanceBatch
var _cores: SimMath.InstanceBatch
var _lumps: SimMath.InstanceBatch


class Mind:
	extends RefCounted
	var e: EnemySystem.Enemy
	var n := 1 # which copy it is, from 1
	var phase := CIRCLE
	var angle := 0.0 # its place on the orbit
	var x := 0.0 # its head
	var z := 0.0
	var heading := 0.0
	var up := 0.0 # 0 under, 1 risen
	var open := 0.0 # the gills
	var pin := 0.0
	var mortar := 3.0
	var swelled := false
	var bitten := false
	var flashes := 0
	var lunge := 0.0 # seconds left of the lunge's warning
	var stun := 0.0
	var lx := 0.0
	var lz := 0.0
	var toxin := 0.0
	var fire := 0.0


class Glob:
	extends RefCounted
	var x0 := 0.0
	var z0 := 0.0
	var x1 := 0.0
	var z1 := 0.0
	var t := 0.0
	var span := 1.4


class Swell:
	extends RefCounted
	var x := 0.0 # the middle of the front as it starts
	var z := 0.0
	var dx := 0.0
	var dz := 1.0
	var warn := SWELL_WARN
	var gone := 0.0 # metres it has come
	var dead := PackedByteArray() # by lane: it has met cold ground there
	var hit := {}
	var hit_car := false


func _init() -> void:
	id = ID
	title = "Motherlode"
	like = "camel"
	stats = {
		"hp": HEALTH, "speed": 0.0, "radius": HEAD_RADIUS, "mass": 90.0, "damage": 0.0, "scrap": 80.0, "height": HEAD_HEIGHT,
		"half_length": 5.0, "half_width": 4.0, "recycles": false,
	}
	gibs = ""


func build(_ctx: BiomeContext) -> void:
	var plate := Color(0.2, 0.19, 0.21)
	var pale := Color(0.4, 0.37, 0.38)
	# A blunt wedge, like a drill shield.
	var kit := ModelKit.new()
	kit.box(Vector3(7.4, 4.6, 6.0), Vector3(0.0, 0.0, -1.2), plate)
	kit.box(Vector3(6.0, 3.6, 3.6), Vector3(0.0, 0.2, 2.8), pale, Vector3(-0.22, 0.0, 0.0))
	kit.box(Vector3(4.4, 1.2, 7.0), Vector3(0.0, 2.6, -0.8), pale, Vector3(-0.1, 0.0, 0.0))
	kit.box(Vector3(1.1, 1.4, 4.6), Vector3(0.0, 3.4, -1.4), plate, Vector3(-0.2, 0.0, 0.0))
	kit.box(Vector3(5.2, 0.7, 3.0), Vector3(0.0, -2.2, 3.0), plate, Vector3(0.28, 0.0, 0.0))
	_heads = add_batch(kit.build(), 6)
	# A gill plate, hinged at its front edge.
	kit = ModelKit.new()
	kit.box(Vector3(0.4, 3.6, 1.9), Vector3(0.0, 0.0, -0.95), pale)
	_gills = add_batch(kit.build(), 36)
	kit = ModelKit.new()
	kit.box(Vector3(6.2, 4.4, 2.3), Vector3(0.0, 0.0, 0.0), plate)
	kit.box(Vector3(4.6, 1.2, 2.0), Vector3(0.0, 2.4, 0.0), pale)
	kit.box(Vector3(0.9, 1.5, 1.6), Vector3(0.0, 3.3, -0.2), plate, Vector3(-0.3, 0.0, 0.0))
	_bodies = add_batch(kit.build(), 60)
	kit = ModelKit.new()
	kit.blob(1.0, Vector3.ZERO, Color.WHITE, Vector3.ONE, 0.12, 5, 2)
	_cores = add_batch(kit.build(), 120, true, true)
	kit = ModelKit.new()
	kit.blob(1.0, Vector3.ZERO, Color.WHITE, Vector3(1.0, 0.8, 0.8), 0.3, 9, 1)
	_lumps = add_batch(kit.build(), 200, true, true)


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var m := Mind.new()
	m.e = e
	m.x = e.x
	m.z = e.z
	m.angle = atan2(e.x - ctx.car.x, e.z - ctx.car.z) + PI * float(_minds.size())
	e.data = m
	e.keep = true
	if _minds.is_empty():
		# The first: the longest ebb of the round, and then it comes up.
		_arriving = 0.0
		_turn = 0.0
		m.phase = ARRIVE
	_minds.append(m)
	ctx.shield(e, true)


# Where one arrives: the open lava nearest a point 60 m ahead.
static func arrival(ctx: BiomeContext) -> Vector2:
	var ahead := ctx.point_ahead(60.0)
	var at := Lava.nearest_lava(ahead.x, ahead.y, 60.0)
	return at if at.is_finite() else ahead


func update(dt: float, ctx: BiomeContext) -> void:
	for i in range(_minds.size() - 1, -1, -1):
		var e := _minds[i].e
		if e.life != EnemySystem.LIFE_ACTIVE or e.gone or e.data != _minds[i] or not ctx.enemies.active.has(e):
			_minds.remove_at(i)
	alive = _minds.size()
	_fly_globs(dt, ctx)
	_run_swells(dt, ctx)
	for i in range(_frosted.size() - 1, -1, -1):
		_frosted[i].z -= dt
		if _frosted[i].z <= 0.0:
			_frosted.remove_at(i)
	if alive == 0:
		if tide != null and tide.follows_clock:
			tide.offset = 0.0
		_arriving = -1.0
		return
	_on_cold = _on_cold + dt if Lava.cold(ctx.car.x, ctx.car.z) > 0.4 else 0.0
	if _arriving >= 0.0:
		_arriving += dt
		tide.offset = -ARRIVE_DROP if _arriving < ARRIVE_EBB else 0.0
		if _arriving >= ARRIVE_EBB + ARRIVE_ROAR:
			_arriving = -1.0
			_turn = 0.0
	else:
		_turn += dt
		if _turn >= TURN:
			_turn -= TURN
			for m in _minds:
				m.pin = 0.0
				m.mortar = 3.0
				m.swelled = false
				m.bitten = false
				m.flashes = 0
		tide.offset = -EBB_DROP if _turn >= CIRCLE_END and _turn < EXHALE_END else 0.0


# The phase a copy is in: the tide's, held back by a frost crust.
func _phase_of(m: Mind) -> int:
	if _arriving >= 0.0 and m.phase == ARRIVE:
		return ARRIVE
	if _turn < CIRCLE_END:
		return CIRCLE
	if _turn < EBB_END:
		return EBB
	var t := _turn - m.pin
	if t < INHALE_END:
		return INHALE
	if t < TELL_END:
		return TELL
	return EXHALE if t < EXHALE_END else DIVE


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var m: Mind = e.data
	if m == null:
		return
	m.n = maxi(1, e.tier)
	e.vx = 0.0
	e.vz = 0.0
	e.spin = 0.0
	if m.up <= 0.0 and m.stun <= 0.0 and ctx.distance_to_car(m.x, m.z) > LOST:
		var near := arrival(ctx)
		m.x = near.x
		m.z = near.y
	var before := m.phase
	m.phase = _phase_of(m)
	if m.phase != before:
		_begin(m, ctx)
	match m.phase:
		ARRIVE:
			_arrive(m, dt, ctx)
		CIRCLE:
			_circle(m, dt, ctx)
		EBB:
			_sink(m, dt, 2.0)
			if randf() < dt * 14.0:
				_spout(m.x, m.z, 5.0, ctx)
		INHALE:
			_inhale(m, dt, ctx)
		TELL:
			m.open = 1.0
		EXHALE:
			_exhale(m, dt, ctx)
		DIVE:
			m.open = maxf(0.0, m.open - dt * 2.0)
			_sink(m, dt, 0.8)
	_wear(m, dt, ctx)
	var out := m.up > 0.6 or m.stun > 0.0
	ctx.shield(e, not (out and m.phase != ARRIVE))
	e.x = m.x
	e.z = m.z
	e.heading = m.heading


func _begin(m: Mind, ctx: BiomeContext) -> void:
	match m.phase:
		EBB:
			m.lunge = 0.0
			m.stun = 0.0
			var spot := _surfacing(m, ctx)
			m.x = spot.x
			m.z = spot.y
			m.heading = atan2(ctx.car.x - m.x, ctx.car.z - m.z)
			ctx.audio.monster_rumble(ctx.loudness(m.x, m.z))
		INHALE:
			breaths += 1
			_surface(m, ctx)
		TELL:
			ctx.audio.warning(true)
		EXHALE:
			ctx.audio.explosion(0.8, ctx.loudness(m.x, m.z))
			ctx.shake(0.5)
		DIVE:
			for n in 4:
				var out := CONE_LENGTH * (0.25 + 0.23 * float(n))
				Lava.add_slag(m.x + sin(m.heading) * out, m.z + cos(m.heading) * out, 2.6, 5.0, "motherlode")
			if m.n >= EELS_FROM:
				for n in 2:
					if ctx.enemies.count_kind(Slaggers.EEL) < EELS_MOST:
						ctx.spawn(Slaggers.EEL, m.x + SimMath.rand_signed(6.0), m.z + SimMath.rand_signed(6.0))


func _surface(m: Mind, ctx: BiomeContext) -> void:
	ctx.audio.monster_breach(1.0, ctx.loudness(m.x, m.z))
	ctx.shake(0.7)
	ctx.ring(m.x, m.z, 9.0)
	for n in 26:
		_spout(m.x, m.z, 6.0, ctx)


# The open lava nearest the car that is SURFACE metres from it, and 60
# degrees round from where any other copy is coming up.
func _surfacing(m: Mind, ctx: BiomeContext) -> Vector2:
	var car := ctx.car
	var best := Vector2.INF
	var least := INF
	for ring in range(int(SURFACE.x), 141, 6):
		for n in 20:
			var a := TAU * float(n) / 20.0 + float(ring)
			var x := car.x + sin(a) * float(ring)
			var z := car.z + cos(a) * float(ring)
			if Lava.depth(x, z) > -0.15:
				continue
			var close := false
			for other in _minds:
				if other != m and other.phase == EBB and other.up <= 0.0:
					var there := atan2(other.x - car.x, other.z - car.z)
					close = close or absf(SimMath.wrap_angle(there - a)) < APART
			# In front of the car for choice, where it will be seen.
			var cost := float(ring) + 8.0 * absf(SimMath.wrap_angle(a - car.heading)) / PI + (60.0 if close else 0.0)
			if cost < least:
				least = cost
				best = Vector2(x, z)
		if best.is_finite() and least < float(ring):
			break
	return best if best.is_finite() else Vector2(m.x, m.z)


func _sink(m: Mind, dt: float, rate: float) -> void:
	m.up = maxf(0.0, m.up - dt * rate)
	if m.phase == EBB:
		m.open = 0.0


func _arrive(m: Mind, dt: float, ctx: BiomeContext) -> void:
	if _arriving < ARRIVE_EBB:
		m.up = 0.0
		m.heading = atan2(ctx.car.x - m.x, ctx.car.z - m.z)
		if randf() < dt * 20.0:
			_spout(m.x, m.z, 7.0, ctx)
		return
	if m.up <= 0.0:
		_surface(m, ctx)
		ctx.audio.monster_rumble(1.0)
		ctx.shake(1.0)
	m.up = minf(1.0, m.up + dt * 1.4) if _arriving < ARRIVE_EBB + ARRIVE_ROAR - 0.8 else maxf(0.01, m.up - dt * 1.4)
	m.open = m.up


# --- under the lava ---

func _circle(m: Mind, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	if m.lunge > 0.0 or m.stun > 0.0:
		_lunge(m, dt, ctx)
	else:
		_sink(m, dt, 1.2)
		if m.up <= 0.0:
			m.angle += ORBIT_SPEED / ORBIT.x * dt * (1.0 if m.n % 2 == 1 else -1.0) * 0.8
			var out := lerpf(ORBIT.x, ORBIT.y, 0.5 + 0.5 * sin(_turn * 0.7 + float(m.n)))
			var tx := car.x + car.vx * 0.5 + sin(m.angle) * out
			var tz := car.z + car.vz * 0.5 + cos(m.angle) * out
			var dx := tx - m.x
			var dz := tz - m.z
			var away := maxf(0.01, sqrt(dx * dx + dz * dz))
			var step := minf(away, (ORBIT_SPEED + maxf(0.0, away - 40.0)) * dt)
			m.x += dx / away * step
			m.z += dz / away * step
			m.heading = atan2(dx, dz)
			if randf() < dt * 24.0 and Lava.is_molten(m.x, m.z):
				_spout(m.x, m.z, 2.4, ctx)
	m.mortar -= dt
	if m.mortar <= 0.0 and _turn < CIRCLE_END - 1.0:
		m.mortar += MORTAR_EVERY
		_volley(m, ctx)
	if _turn >= SWELL_AT and not m.swelled:
		m.swelled = true
		var cold := _on_cold >= COLD_SECONDS
		if cold or m.n >= 4:
			m.lunge = LUNGE_WARN
			m.lx = car.x
			m.lz = car.z
			ctx.audio.monster_rumble(1.0)
		if not cold or m.n >= 4:
			_send_swell(m, ctx)


func _volley(m: Mind, ctx: BiomeContext) -> void:
	var car := ctx.car
	ctx.audio.monster_spit(ctx.loudness(m.x, m.z))
	for _n in mini(9, 4 + m.n):
		var g := Glob.new()
		g.x0 = m.x
		g.z0 = m.z
		g.span = randf_range(1.2, 1.6)
		var a := randf() * TAU
		var r := sqrt(randf()) * GLOB_SPREAD
		g.x1 = car.x + car.vx * g.span * 0.8 + sin(a) * r
		g.z1 = car.z + car.vz * g.span * 0.8 + cos(a) * r
		if not Route.near_outpost(g.x1, g.z1, 14.0):
			_globs.append(g)


func _fly_globs(dt: float, ctx: BiomeContext) -> void:
	for i in range(_globs.size() - 1, -1, -1):
		var g := _globs[i]
		g.t += dt
		if g.t < g.span:
			continue
		_globs.remove_at(i)
		Lava.add_slag(g.x1, g.z1, GLOB_RADIUS, 7.0, "mortar")
		if ctx.distance_to_car(g.x1, g.z1) < GLOB_RADIUS:
			ctx.hurt_car(GLOB_DAMAGE, "mortar", g.x1, g.z1, true)
		if SimMath.in_view(g.x1, g.z1, 6.0):
			ctx.audio.monster_splat(ctx.loudness(g.x1, g.z1) * 0.7)
			for _n in 5:
				_spout(g.x1, g.z1, 1.6, ctx)


func _send_swell(m: Mind, ctx: BiomeContext) -> void:
	var car := ctx.car
	var s := Swell.new()
	var dx := car.x - m.x
	var dz := car.z - m.z
	var away := maxf(1.0, sqrt(dx * dx + dz * dz))
	s.dx = dx / away
	s.dz = dz / away
	# From the shore: the last of the lava on the way to the car.
	var from := maxf(0.0, away - 40.0)
	var at := away - 12.0
	while at > from and Lava.depth(m.x + s.dx * at, m.z + s.dz * at) >= 0.0:
		at -= 3.0
	from = maxf(from, at)
	s.x = m.x + s.dx * from
	s.z = m.z + s.dz * from
	s.dead.resize(SWELL_LANES)
	_swells.append(s)
	ctx.audio.monster_rumble(ctx.loudness(s.x, s.z))


func _run_swells(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	for i in range(_swells.size() - 1, -1, -1):
		var s := _swells[i]
		if s.warn > 0.0:
			s.warn -= dt
			if s.warn <= 0.0:
				ctx.shake(0.4)
				ctx.audio.monster_breach(0.7, ctx.loudness(s.x, s.z))
			continue
		s.gone += SWELL_SPEED * dt
		if s.gone >= SWELL_REACH:
			_swells.remove_at(i)
			continue
		var living := 0
		for lane in SWELL_LANES:
			if s.dead[lane] != 0:
				continue
			var across := _lane_across(lane)
			var x := s.x + s.dx * s.gone + s.dz * across
			var z := s.z + s.dz * s.gone - s.dx * across
			if Lava.cold(x, z) > 0.4 or Route.path_distance(x, z) < Lava.ROAD_DRY or Route.near_outpost(x, z, 14.0):
				s.dead[lane] = 1
				continue
			living += 1
		if living == 0:
			_swells.remove_at(i)
			continue
		if not s.hit_car and _swell_touches(s, car.x, car.z, 1.6):
			s.hit_car = true
			ctx.hurt_car(SWELL_DAMAGE, "swell", car.x, car.z, true)
			ctx.shove_car(s.dx, s.dz, SWELL_SHOVE)
			tide.scorch(0.6)
		for e in ctx.enemies.active:
			if s.hit.has(e) or e.life != EnemySystem.LIFE_ACTIVE or not _swell_touches(s, e.x, e.z, 1.2):
				continue
			s.hit[e] = true
			match tide._weight_of(e):
				LavaTide.LIGHT:
					ctx.hurt_enemy(e, e.max_hp * 2.0)
				LavaTide.MEDIUM:
					ctx.hurt_enemy(e, e.max_hp * 0.4)
					e.vx += s.dx * SWELL_SHOVE
					e.vz += s.dz * SWELL_SHOVE


static func _lane_across(lane: int) -> float:
	return (float(lane) + 0.5) / float(SWELL_LANES) * SWELL_WIDTH - SWELL_WIDTH * 0.5


static func _swell_touches(s: Swell, x: float, z: float, thick: float) -> bool:
	var rx := x - s.x
	var rz := z - s.z
	if absf(rx * s.dx + rz * s.dz - s.gone) > thick:
		return false
	var across := rx * s.dz - rz * s.dx
	var lane := int(floor((across + SWELL_WIDTH * 0.5) / SWELL_WIDTH * float(SWELL_LANES)))
	return lane >= 0 and lane < SWELL_LANES and s.dead[lane] == 0


func _lunge(m: Mind, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	if m.stun > 0.0:
		m.stun -= dt
		m.up = 1.0
		m.open = 0.6
		if m.stun <= 0.0:
			m.up = 0.0
			m.open = 0.0
			ctx.dust(m.x, m.z, 5.0, 10, 3.0)
		return
	m.up = 0.0
	m.lunge -= dt
	if m.lunge > LUNGE_FIXED:
		m.lx = car.x + car.vx * m.lunge * 0.9
		m.lz = car.z + car.vz * m.lunge * 0.9
	if m.lunge > 0.0:
		return
	m.x = m.lx
	m.z = m.lz
	m.stun = LUNGE_STUN
	var on := Route.path_locate(m.x, m.z).x
	var along := Route.path_at(on).z
	m.heading = along + PI * 0.5
	ctx.shake(1.0)
	ctx.audio.monster_breach(1.0, 1.0)
	ctx.ring(m.x, m.z, LUNGE_RADIUS)
	for _n in 16:
		_spout(m.x, m.z, 5.0, ctx)
	for e in ctx.enemies.active:
		if e != m.e and e.life == EnemySystem.LIFE_ACTIVE and (e.x - m.x) * (e.x - m.x) + (e.z - m.z) * (e.z - m.z) < LUNGE_RADIUS * LUNGE_RADIUS * 0.6:
			ctx.hurt_enemy(e, e.max_hp * 0.6)
	if ctx.distance_to_car(m.x, m.z) < LUNGE_RADIUS:
		ctx.hurt_car(LUNGE_DAMAGE, "lunge", m.x, m.z, true, true)
		# Along the road, never off it.
		var way := 1.0 if (car.x - m.x) * sin(along) + (car.z - m.z) * cos(along) >= 0.0 else -1.0
		car.x = m.x + sin(along) * way * (HEAD_RADIUS + 3.0)
		car.z = m.z + cos(along) * way * (HEAD_RADIUS + 3.0)
		ctx.shove_car(sin(along) * way, cos(along) * way, LUNGE_THROW)


# --- up ---

func _inhale(m: Mind, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	m.up = minf(1.0, m.up + dt * 2.2)
	m.open = minf(1.0, m.open + dt * 1.6)
	var dx := m.x - car.x
	var dz := m.z - car.z
	var away := maxf(0.1, sqrt(dx * dx + dz * dz))
	m.heading += clampf(SimMath.wrap_angle(atan2(-dx, -dz) - m.heading), -0.8 * dt, 0.8 * dt)
	var pull := INHALE_PULL * SimMath.saturate((INHALE_FADE - away) / (INHALE_FADE - INHALE_REACH))
	if pull > 0.0 and not m.bitten:
		ctx.car_mods.push(dx / away * pull, dz / away * pull)
	if away < BITE_REACH and not m.bitten:
		m.bitten = true
		ctx.hurt_car(BITE_DAMAGE, "bite", m.x, m.z, true, true)
		var dry := Lava.nearest_dry(car.x, car.z, 80.0)
		if dry.is_finite():
			car.vx = 0.0
			car.vz = 0.0
			ctx.shove_car(dry.x - car.x + (car.x - m.x) * 0.1, dry.y - car.z + (car.z - m.z) * 0.1, BITE_THROW, 1.5)
	# The smoke streams into its mouth, and so do raiders.
	_suck -= dt
	if _suck <= 0.0:
		_suck = 0.12
		ctx.smoke.shockwave(m.x, m.z, INHALE_REACH, -4.5)
	for e in ctx.enemies.active:
		if e.life != EnemySystem.LIFE_ACTIVE or e.gone or (e.spec as EnemySystem.EnemySpec).anchored or e.data is Mind:
			continue
		var ex := m.x - e.x
		var ez := m.z - e.z
		var far := maxf(0.1, sqrt(ex * ex + ez * ez))
		if far > INHALE_REACH:
			continue
		e.vx += ex / far * RAIDER_PULL * dt
		e.vz += ez / far * RAIDER_PULL * dt
		if far < BITE_REACH + 1.0 and e.tier == 0 and (e.spec as EnemySystem.EnemySpec).kind != "rig":
			ctx.dismiss(e)
	_choke(m, dt, MOUTH_SMOKE, ctx)
	# Frozen in: it stays up as long as the crust holds it, up to a limit.
	if m.pin < PIN_MOST and _turn - m.pin > INHALE_END - 0.4 and _crusted(m):
		m.pin = minf(PIN_MOST, m.pin + dt)
	if SimMath.in_view(m.x, m.z, 30.0):
		for _n in 2:
			var a := randf() * TAU
			var r := randf_range(12.0, 26.0)
			var x := m.x + sin(a) * r
			var z := m.z + cos(a) * r
			ctx.gibs.sparks(x, ctx.ground(x, z) + 1.0, z, 1, 1.0, -sin(a) * 24.0, -cos(a) * 24.0)


# What smoke at the mouth does beyond what it does to any raider.
func _choke(m: Mind, dt: float, times: float, ctx: BiomeContext) -> void:
	var fx := sin(m.heading) * 3.0
	var fz := cos(m.heading) * 3.0
	var density := maxf(ctx.smoke.sample_density(m.x, m.z), ctx.smoke.sample_density(m.x + fx, m.z + fz))
	if density > EnemySystem.SMOKE_THRESHOLD:
		ctx.hurt_enemy(m.e, ctx.stats.smoke_damage * minf(density, EnemySystem.SMOKE_DENSITY_CAP) * times * dt)


static func _crusted(m: Mind) -> bool:
	for n in 8:
		var a := TAU * float(n) / 8.0
		if Lava.frost_at(m.x + sin(a) * 5.0, m.z + cos(a) * 5.0) != null:
			return true
	return Lava.frost_at(m.x, m.z) != null


func half_angle(n: int) -> float:
	return deg_to_rad(minf(40.0, 20.0 + 5.0 * float(n)))


func _exhale(m: Mind, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	m.up = 1.0
	m.open = 1.0
	var dx := car.x - m.x
	var dz := car.z - m.z
	var away := sqrt(dx * dx + dz * dz)
	var off := SimMath.wrap_angle(atan2(dx, dz) - m.heading)
	m.heading += clampf(off, -CONE_TURN * dt, CONE_TURN * dt)
	var half := half_angle(m.n)
	if away < CONE_LENGTH and absf(off) < half:
		ctx.burn_car(CONE_DAMAGE * dt, "breath", true)
		ctx.car_mods.heat_tyres(0.8)
	m.fire -= dt
	if m.fire <= 0.0:
		m.fire = 0.15
		for e in ctx.enemies.active:
			if e.data is Mind or e.life != EnemySystem.LIFE_ACTIVE:
				continue
			var ex := e.x - m.x
			var ez := e.z - m.z
			if ex * ex + ez * ez < CONE_LENGTH * CONE_LENGTH and absf(SimMath.wrap_angle(atan2(ex, ez) - m.heading)) < half:
				ctx.enemies.ignite_enemy(e, EnemySystem.BURN_LINGER)
		# It blows the smoke in its way off the field.
		for n in 4:
			var out := 6.0 + 10.0 * float(n)
			var x := m.x + sin(m.heading) * out
			var z := m.z + cos(m.heading) * out
			ctx.smoke.trigger_heat_at(x, z, out * 0.4, true)
			ctx.smoke.shockwave(x - sin(m.heading) * 6.0, z - cos(m.heading) * 6.0, 10.0, 16.0)
		# Frost smoke in its breath goes to steam inside the plate.
		if m.flashes < STEAM_FLASHES:
			for spot in _frosted:
				if (spot.x - m.x) * (spot.x - m.x) + (spot.y - m.z) * (spot.y - m.z) < 64.0:
					m.flashes += 1
					ctx.hurt_enemy(m.e, m.e.max_hp * STEAM_SHARE)
					ctx.ring(m.x, m.z, 6.0)
					_frosted.erase(spot)
					break
	if SimMath.in_view(m.x, m.z, CONE_LENGTH):
		for _n in 5:
			var a := m.heading + SimMath.rand_signed(half)
			var speed := randf_range(34.0, 58.0)
			var x := m.x + sin(a) * 5.0
			var z := m.z + cos(a) * 5.0
			ctx.smoke.emit(
				SmokeSystem.PUFF_FIRE, x, ctx.ground(x, z) + randf_range(1.5, 4.0), z, sin(a) * speed, randf_range(-1.5, 1.0), cos(a) * speed,
				randf_range(1.2, 2.0), 2.6, randf_range(0.6, 0.9), 0.95, 2.6,
			)


# --- what reaches it under the lava ---

# Frost smoke was laid here.
func note_frost(x: float, z: float) -> void:
	if alive > 0 and _frosted.size() < 60:
		_frosted.append(Vector3(x, z, 4.0))


# A jolt has run through the lava: a third of it gets to any that are under.
func shock(x: float, z: float, damage: float, ctx: BiomeContext) -> void:
	for m in _minds:
		if m.e.shield and (m.x - x) * (m.x - x) + (m.z - z) * (m.z - z) < 70.0 * 70.0:
			_wound(m, damage * SHOCK_SHARE, ctx)


# Damage that gets past the shield.
func _wound(m: Mind, damage: float, _ctx: BiomeContext) -> void:
	m.e.shield_hp -= damage
	m.e.hp -= damage


# A coat of Toxic smoke taken in while it was up goes on corroding it below.
func _wear(m: Mind, dt: float, ctx: BiomeContext) -> void:
	if m.e.toxic_timer > 0.0 and m.up > 0.6:
		m.toxin = 12.0
	elif m.up <= 0.0 and m.toxin > 0.0 and ctx.stats.toxic_dps > 0.0:
		m.toxin -= dt
		_wound(m, ctx.stats.toxic_dps * dt, ctx)
	if m.stun > 0.0:
		_choke(m, dt, 1.0, ctx)


func _spout(x: float, z: float, spread: float, ctx: BiomeContext) -> void:
	if not SimMath.in_view(x, z, 10.0):
		return
	var a := randf() * TAU
	var r := sqrt(randf()) * spread
	var px := x + sin(a) * r
	var pz := z + cos(a) * r
	ctx.smoke.emit(
		SmokeSystem.PUFF_FIRE, px, ctx.ground(px, pz) + 0.4, pz, sin(a) * randf_range(1.0, 5.0), randf_range(3.0, 9.0), cos(a) * randf_range(1.0, 5.0),
		randf_range(0.8, 1.6), 1.6, randf_range(0.5, 0.9), 0.95, 2.4,
	)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var m: Mind = e.data
	_minds.erase(m)
	ctx.shake(1.0)
	for _n in 40:
		_spout(m.x, m.z, 8.0, ctx)


func exit(_ctx: BiomeContext) -> void:
	_minds.clear()
	_arriving = -1.0
	_globs.clear()
	_swells.clear()


# --- drawing ---

func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var m: Mind = e.data
	if m == null:
		return
	var fx := sin(m.heading)
	var fz := cos(m.heading)
	var ground := ctx.ground(m.x, m.z)
	if m.up <= 0.0:
		_draw_wake(m, time_s, ctx)
		return
	# Down on the deck in a lunge, the head lies low; surfacing, it stands up.
	var tall := HEAD_HEIGHT if m.stun <= 0.0 else 3.4
	var y := ground - 5.0 + (tall + 5.0 - 1.4) * smoothstep(0.0, 1.0, m.up)
	var nod := 0.06 * sin(time_s * 1.7) + (0.18 if m.phase == TELL else 0.0)
	_heads.push(m.x, y, m.z, m.heading, nod)
	var hot := CORE_SHUT.lerp(CORE, m.open)
	if m.phase == TELL and sin(time_s * 40.0) > 0.0:
		hot = Color(3.4, 3.2, 3.0)
	# The core at the throat and behind the gills.
	_cores.push(m.x - fx * 1.4, y, m.z - fz * 1.4, m.heading, 0.0, 0.0, 3.4 + 0.75 * m.open, 1.9, 2.9)
	_cores.tint(hot)
	if m.open > 0.1:
		_cores.push(m.x + fx * 3.6, y - 1.0, m.z + fz * 3.6, m.heading, 0.0, 0.0, 2.2 * m.open, 1.3 * m.open, 1.6)
		_cores.tint(hot)
	# Two seams in its crown, which show from above whichever way it faces.
	for side: float in [-1.0, 1.0]:
		_cores.push(m.x + fx * 0.4 + fz * side * 1.5, y + 3.0, m.z + fz * 0.4 - fx * side * 1.5, m.heading, 0.0, 0.0, 0.42 + 0.3 * m.open, 0.5, 3.0)
		_cores.tint(hot)
	for side: float in [-1.0, 1.0]:
		for n in 3:
			var back := 0.9 - 1.9 * float(n)
			var gx := m.x + fx * back + fz * side * 3.75
			var gz := m.z + fz * back - fx * side * 3.75
			_gills.push(gx, y, gz, m.heading - side * m.open * 1.05)
	# The body: back and down in an arc, into the lava.
	var bx := m.x - fx * 4.6
	var bz := m.z - fz * 4.6
	for n in SEGMENTS:
		var s := float(n + 1) / float(SEGMENTS)
		var swing := sin(time_s * 1.3 - float(n) * 0.55) * 1.8 * s
		var by := y - 0.6 - (y - ground + 5.0) * s * s
		if by < ground - 3.6:
			break
		var x := bx + fz * swing
		var z := bz - fx * swing
		_bodies.push(x, by, z, m.heading, 0.9 * s)
		_cores.push(x + fx * 1.7, by + 0.3, z + fz * 1.7, m.heading, 0.0, 0.0, 3.3, 2.5, 1.0)
		_cores.tint(hot)
		bx -= fx * 3.4
		bz -= fz * 3.4


# Under the lava: humps of its back breaking the surface behind a bow wave.
func _draw_wake(m: Mind, time_s: float, ctx: BiomeContext) -> void:
	if m.phase != CIRCLE:
		return
	var fx := sin(m.heading)
	var fz := cos(m.heading)
	for n in 6:
		var x := m.x - fx * 4.4 * float(n)
		var z := m.z - fz * 4.4 * float(n)
		if not Lava.is_molten(x, z):
			continue
		var y := ctx.ground(x, z)
		if n == 0:
			_lumps.push(x, y + 0.3, z, m.heading, 0.0, 0.0, 4.4, 1.6, 2.2)
			_lumps.tint(CORE)
			continue
		_bodies.push(x, y - 2.6 + 0.5 * sin(time_s * 4.0 - float(n)), z, m.heading)


func draw_rolls_dice() -> bool:
	return true


func draw(time_s: float, ctx: BiomeContext) -> void:
	for g in _globs:
		var t := SimMath.saturate(g.t / g.span)
		var x := lerpf(g.x0, g.x1, t)
		var z := lerpf(g.z0, g.z1, t)
		var y := lerpf(ctx.ground(g.x0, g.z0), ctx.ground(g.x1, g.z1), t) + 4.0 * 14.0 * t * (1.0 - t) + 0.8
		_lumps.push(x, y, z, time_s * 5.0, time_s * 4.0, 0.0, 0.9, 0.9, 0.9)
		_lumps.tint(Color(2.8, 1.3, 0.25))
		ctx.mark(g.x1, g.z1, GLOB_RADIUS, 1.0 - t, Color(1.0, 0.95, 0.85))
	for s in _swells:
		_draw_swell(s, time_s, ctx)
	for m in _minds:
		if m.phase == EBB:
			ctx.mark(m.x, m.z, 6.0, (EBB_END - _turn) / (EBB_END - CIRCLE_END), Color(1.0, 0.98, 0.95))
		elif m.lunge > 0.0:
			ctx.mark(m.lx, m.lz, LUNGE_RADIUS, m.lunge / LUNGE_WARN, Color(1.0, 0.3, 0.2) if m.lunge < LUNGE_FIXED else Color(1.0, 0.95, 0.9))
		elif m.phase == TELL or m.phase == EXHALE:
			var half := half_angle(m.n)
			var left := SimMath.saturate((TELL_END - _turn + m.pin) / (TELL_END - INHALE_END))
			for side: float in [-1.0, 0.0, 1.0]:
				ctx.mark_lane(m.x, m.z, m.heading + half * side, CONE_LENGTH, 1.4 if side != 0.0 else 7.0, left, Color(1.0, 0.92, 0.8))


func _draw_swell(s: Swell, time_s: float, ctx: BiomeContext) -> void:
	var heading := atan2(s.dx, s.dz)
	if s.warn > 0.0:
		# Chevrons over the strip it will cross, running the way it will go.
		var run := fposmod(time_s * 1.6, 1.0)
		for row in 5:
			var out := (float(row) + run) * SWELL_REACH / 5.0
			for lane in range(0, SWELL_LANES, 2):
				var across := _lane_across(lane) + SWELL_WIDTH / float(SWELL_LANES) * 0.5
				var x := s.x + s.dx * out + s.dz * across
				var z := s.z + s.dz * out - s.dx * across
				if not SimMath.in_view(x, z, 2.0) or Lava.cold(x, z) > 0.4:
					continue
				for side: float in [-1.0, 1.0]:
					_lumps.push(x + s.dz * side * 0.9, ctx.ground(x, z) + 0.35, z - s.dx * side * 0.9, heading + side * 0.85, 0.0, 0.0, 1.5, 0.12, 0.3)
					_lumps.tint(Color(2.6, 2.3, 1.9))
		# The shore bulges and brightens.
		var grown := 1.0 - s.warn / SWELL_WARN
		for lane in SWELL_LANES:
			var across := _lane_across(lane)
			var x := s.x + s.dz * across
			var z := s.z - s.dx * across
			_lumps.push(x, ctx.ground(x, z), z, heading, 0.0, 0.0, 3.2, 1.4 * grown, 1.6)
			_lumps.tint(CORE_SHUT.lerp(CORE, grown))
		return
	var tail := SimMath.saturate((SWELL_REACH - s.gone) / 12.0)
	for lane in SWELL_LANES:
		if s.dead[lane] != 0:
			continue
		var across := _lane_across(lane)
		var x := s.x + s.dx * s.gone + s.dz * across
		var z := s.z + s.dz * s.gone - s.dx * across
		if not SimMath.in_view(x, z, 6.0):
			continue
		var roll := 0.3 * sin(time_s * 11.0 + float(lane))
		_lumps.push(x, ctx.ground(x, z) + 0.6, z, heading, 0.0, 0.0, 3.4, (2.3 + roll) * tail, 1.7)
		_lumps.tint(Color(2.6, 1.1, 0.2))
		_lumps.push(x - s.dx * 2.4, ctx.ground(x, z) + 0.2, z - s.dz * 2.4, heading, 0.0, 0.0, 3.3, 1.2 * tail, 2.4)
		_lumps.tint(Color(1.7, 0.4, 0.06))
		if randf() < 0.25:
			_spout(x, z, 2.0, ctx)
