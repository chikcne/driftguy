class_name Skimmer
extends BiomeCreature

# A flat iron skiff with a caged fan and a harpoon winch. It lives on open
# lava and skin, where the car cannot go, and tries to pull the car in.
#
#   PROWL --loaded, car within RANGE, sees it--> AIM --AIM_SECONDS--> FIRE --hit--> HOOKED --line breaks, or HOOK_SECONDS--> RECOVER --> PROWL
#                                                 \--smoke on it--> RECOVER     \--miss--> RECOVER
#
# e.mon_state is the state and e.mon_timer what is left of it. Between
# harpoons `reload` counts down from RELOAD.
#
# The line breaks when the car dashes back, gets BREAK_RANGE away, smokes the
# rider out, sweeps saw blades through it, or kills the skiff. On a frost
# crust the skiff is beached: stopped, and taking double damage.

const ID := "magma_skimmer"
const PROWL := 0
const AIM := 1
const FIRE := 2
const HOOKED := 3
const RECOVER := 4

const RANGE := 28.0
const HOLD_NEAR := 12.0
const HOLD_FAR := 24.0
const AIM_SECONDS := 0.9
const AIM_LOCK := 0.3 # the last of the aim: the mark no longer follows the car
const HARPOON_SPEED := 60.0
const HARPOON_HIT := 1.6
const HARPOON_DAMAGE := 6.0
const WIDE := 7.0
const HOOK_SECONDS := 4.0
const PULL := 7.0
const BREAK_RANGE := 34.0
const RELOAD := 6.0
const RECOVER_SECONDS := 3.0
const SIGHT_SMOKE := 0.25
const COUGH := 0.6
const PROBE := 10.0
const ACCEL := 20.0
const RAM_KILL := 15.0
const PAIRS_FROM := 1200.0 # one car hooked by one skiff at a time before this, two after
const DECK := 0.55

var hooks := 0 # how many have the car now
var harpoons := 0 # fired this round, and how many took hold, for the census
var hits := 0

var _hulls: SimMath.InstanceBatch
var _fans: SimMath.InstanceBatch
var _lines: SimMath.InstanceBatch
var _heads: SimMath.InstanceBatch
var _live: Array[EnemySystem.Enemy] = []
var _told := 0


class Skiff:
	extends RefCounted
	var reload := 2.5
	var ax := 0.0 # where the harpoon is aimed
	var az := 0.0
	var hx := 0.0 # the harpoon in flight: where it is, its way, how far it has to go
	var hz := 0.0
	var dx := 0.0
	var dz := 1.0
	var left := 0.0
	var side := 1.0
	var beached := false
	var last_hp := 0.0


func _init() -> void:
	id = ID
	title = "Skimmers"
	like = "buggy"
	stats = {
		"hp": 70.0, "speed": 22.0, "radius": 1.6, "mass": 0.7, "damage": 6.0, "scrap": 6.0, "half_length": 1.7, "half_width": 0.95, "height": 1.8,
		"front_armor": 0.0, "side_armor": 0.0, "rear_armor": 0.0, "recycles": false,
	}
	mechanical = true
	gibs = "buggy"
	glows = [[Vector3(0.0, 0.5, -1.7), Color(1.0, 0.5, 0.12), 1.6]]
	ThreatArt.register("skimmer", _icon)


# A hull on a wave, with a hook over it.
static func _icon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-0.8, 0.1) * r, c + Vector2(0.8, 0.1) * r, c + Vector2(0.45, 0.5) * r, c + Vector2(-0.55, 0.5) * r,
	]), color)
	ci.draw_line(c + Vector2(-0.1, 0.1) * r, c + Vector2(-0.1, -0.55) * r, color, r * 0.16)
	ci.draw_arc(c + Vector2(0.2, -0.5) * r, r * 0.3, PI, TAU + PI * 0.4, 12, color, r * 0.15)
	ci.draw_arc(c + Vector2(0.0, 1.1) * r, r * 0.5, PI * 1.2, PI * 1.8, 10, color, r * 0.13)


func build(_ctx: BiomeContext) -> void:
	var hot := BiomeProps._self_lit(Color(1.0, 0.46, 0.1), 1.0)
	var kit := ModelKit.new()
	kit.box(Vector3(1.8, 0.4, 2.7), Vector3(0.0, 0.3, -0.2), Slaggers.PLATE_LIGHT)
	kit.box(Vector3(1.2, 0.36, 1.0), Vector3(0.0, 0.42, 1.35), Slaggers.PLATE_LIGHT, Vector3(-0.35, 0.0, 0.0))
	kit.box(Vector3(2.0, 0.14, 3.0), Vector3(0.0, 0.1, -0.1), hot)
	# The fan cage at the stern.
	kit.cylinder(1.7, 1.7, 0.4, 12, Vector3(0.0, 1.2, -1.4), Slaggers.PLATE, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(1.3, 1.3, 0.44, 12, Vector3(0.0, 1.2, -1.4), Color(0.32, 0.3, 0.32), Vector3(PI * 0.5, 0.0, 0.0))
	# The winch, and the rider at it.
	kit.box(Vector3(0.7, 0.5, 0.5), Vector3(0.0, 0.8, 0.7), Color(0.75, 0.62, 0.3))
	kit.cylinder(0.14, 0.14, 1.3, 6, Vector3(0.0, 1.15, 1.2), Color(0.8, 0.82, 0.85), Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(0.55, 0.9, 0.4), Vector3(0.0, 1.2, -0.15), Slaggers.APRON)
	kit.box(Vector3(0.38, 0.38, 0.38), Vector3(0.0, 1.85, -0.15), Slaggers.PLATE)
	kit.box(Vector3(0.3, 0.1, 0.06), Vector3(0.0, 1.88, 0.07), BiomeProps._self_lit(Slaggers.MASK, 1.0))
	_hulls = add_batch(kit.build(), 12)
	kit = ModelKit.new()
	kit.box(Vector3(1.4, 0.16, 0.06), Vector3.ZERO, Color(0.85, 0.85, 0.9))
	kit.box(Vector3(0.16, 1.4, 0.06), Vector3.ZERO, Color(0.85, 0.85, 0.9))
	_fans = add_batch(kit.build(), 12)
	# A metre of line along Z, its near end at the origin.
	kit = ModelKit.new()
	kit.box(Vector3(1.0, 1.0, 1.0), Vector3(0.0, 0.0, 0.5), Color.WHITE)
	_lines = add_batch(kit.build(), 24, true, true)
	kit = ModelKit.new()
	kit.box(Vector3(0.16, 0.16, 1.2), Vector3(0.0, 0.0, -0.4), Color(0.9, 0.9, 0.95))
	kit.box(Vector3(0.7, 0.16, 0.16), Vector3(0.0, 0.0, 0.0), Color(1.0, 0.7, 0.3))
	kit.box(Vector3(0.3, 0.2, 0.5), Vector3(0.0, 0.0, 0.3), Color(1.0, 0.95, 0.85))
	_heads = add_batch(kit.build(), 12, true)


func enter(ctx: BiomeContext) -> void:
	if ctx.time < 1.0:
		harpoons = 0
		hits = 0
		_told = 0


func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	var s := Skiff.new()
	s.side = 1.0 if randf() < 0.5 else -1.0
	s.last_hp = e.hp
	e.data = s
	e.mon_state = PROWL
	_live.append(e)


func update(_dt: float, _ctx: BiomeContext) -> void:
	hooks = 0
	for i in range(_live.size() - 1, -1, -1):
		var e := _live[i]
		if e.life != EnemySystem.LIFE_ACTIVE or e.gone:
			_live.remove_at(i)
		elif e.mon_state == HOOKED:
			hooks += 1


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var s: Skiff = e.data
	var car := ctx.car
	var away := ctx.distance_to_car(e.x, e.z)
	# Left behind, or its lake has gone from under it.
	if away > 190.0:
		ctx.dismiss(e)
		return
	s.beached = Lava.frost_at(e.x, e.z) != null
	if s.beached and e.hp < s.last_hp and e.hp > 0.0:
		ctx.hurt_enemy(e, s.last_hp - e.hp)
	s.last_hp = e.hp
	s.reload -= dt
	e.mon_timer -= dt
	e.mon_phase += dt
	var smoked := e.blind > COUGH or e.net_timer > 0.0 or e.seize_timer > 0.0 or s.beached

	match e.mon_state:
		PROWL:
			var may_hook := hooks < (2 if ctx.time >= PAIRS_FROM else 1)
			if s.reload <= 0.0 and away < RANGE and may_hook and not smoked and ctx.smoke.obscuration_along_ray(e.x, e.z, car.x, car.z) < SIGHT_SMOKE:
				e.mon_state = AIM
				e.mon_timer = AIM_SECONDS
		AIM:
			if e.mon_timer > AIM_LOCK:
				var flight := e.mon_timer + away / HARPOON_SPEED
				s.ax = car.x + car.vx * flight
				s.az = car.z + car.vz * flight
			if smoked:
				e.mon_state = RECOVER
				e.mon_timer = 1.2
			elif e.mon_timer <= 0.0:
				_fire(e, s, ctx)
		FIRE:
			_fly(e, s, dt, ctx)
		HOOKED:
			_haul(e, s, away, smoked, ctx)
		RECOVER:
			if e.mon_timer <= 0.0:
				e.mon_state = PROWL
	_ride(e, s, dt, away, ctx)
	# A ram at speed wrecks it.
	if away < 3.0:
		var rx := car.vx - e.vx
		var rz := car.vz - e.vz
		if rx * rx + rz * rz > RAM_KILL * RAM_KILL:
			ctx.hurt_enemy(e, e.max_hp * 2.0)


func _fire(e: EnemySystem.Enemy, s: Skiff, ctx: BiomeContext) -> void:
	harpoons += 1
	var ax := s.ax
	var az := s.az
	if ctx.smoke.obscuration_along_ray(e.x, e.z, ctx.car.x, ctx.car.z) > SIGHT_SMOKE:
		ax += SimMath.rand_signed(WIDE)
		az += SimMath.rand_signed(WIDE)
	var dx := ax - e.x
	var dz := az - e.z
	var length := maxf(0.1, sqrt(dx * dx + dz * dz))
	s.dx = dx / length
	s.dz = dz / length
	s.hx = e.x
	s.hz = e.z
	s.left = RANGE + 6.0
	s.reload = RELOAD
	e.mon_state = FIRE
	ctx.audio.net_launch()


func _fly(e: EnemySystem.Enemy, s: Skiff, dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var step := HARPOON_SPEED * dt
	# The nearest the car comes to this frame's stretch of its flight.
	var t := clampf((car.x - s.hx) * s.dx + (car.z - s.hz) * s.dz, 0.0, step)
	var nx := s.hx + s.dx * t - car.x
	var nz := s.hz + s.dz * t - car.z
	s.hx += s.dx * step
	s.hz += s.dz * step
	s.left -= step
	if nx * nx + nz * nz < HARPOON_HIT * HARPOON_HIT:
		if hooks >= (2 if ctx.time >= PAIRS_FROM else 1):
			e.mon_state = RECOVER
			e.mon_timer = RECOVER_SECONDS
			return
		hits += 1
		hooks += 1
		ctx.hurt_car(HARPOON_DAMAGE, "harpoon")
		ctx.audio.net_snare(1.0)
		e.mon_state = HOOKED
		e.mon_timer = HOOK_SECONDS
		if _told < 2:
			_told += 1
			ctx.banner("HOOKED: DASH BACK TO SNAP THE LINE")
	elif s.left <= 0.0:
		e.mon_state = RECOVER
		e.mon_timer = RECOVER_SECONDS
		if SimMath.in_view(s.hx, s.hz, 4.0):
			ctx.gibs.sparks(s.hx, ctx.ground(s.hx, s.hz) + 0.3, s.hz, 5, 9.0, 0.0, 0.0)


func _haul(e: EnemySystem.Enemy, _s: Skiff, away: float, smoked: bool, ctx: BiomeContext) -> void:
	var car := ctx.car
	var snapped: bool = ctx.main._dashing() or away > BREAK_RANGE or _sawn(e, ctx)
	if snapped or smoked or e.mon_timer <= 0.0:
		e.mon_state = RECOVER
		e.mon_timer = RECOVER_SECONDS
		if snapped:
			ctx.audio.zap(0.6)
			ctx.gibs.sparks((car.x + e.x) * 0.5, ctx.ground(car.x, car.z) + 1.0, (car.z + e.z) * 0.5, 14, 14.0, 0.0, 0.0)
		return
	if away > 2.0:
		ctx.car_mods.push((e.x - car.x) / away * PULL, (e.z - car.z) / away * PULL)
	ctx.main._hud.urge_dash()


# Whether a saw blade has swept through the line.
func _sawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> bool:
	var car := ctx.car
	var lx := e.x - car.x
	var lz := e.z - car.z
	var squared := maxf(0.1, lx * lx + lz * lz)
	for i in ctx.combat._saw_live:
		var bx := ctx.combat._saw_x[i] - car.x
		var bz := ctx.combat._saw_z[i] - car.z
		var t := clampf((bx * lx + bz * lz) / squared, 0.0, 1.0)
		var ox := bx - lx * t
		var oz := bz - lz * t
		if ox * ox + oz * oz < 0.8:
			return true
	return false


# Rides the lava: alongside the car, HOLD_NEAR to HOLD_FAR out where the lake
# allows; backing off toward deep lava with the car on its line. It looks
# PROBE metres each way and never takes a heading that ends on dry ground.
func _ride(e: EnemySystem.Enemy, s: Skiff, dt: float, away: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	if s.beached or e.net_timer > 0.0 or e.seize_timer > 0.0:
		var stop := exp(-8.0 * dt)
		e.vx *= stop
		e.vz *= stop
		return
	var ox := (e.x - car.x) / maxf(0.1, away)
	var oz := (e.z - car.z) / maxf(0.1, away)
	var tx := 0.0
	var tz := 0.0
	var pace := e.spec.speed as float
	if e.mon_state == HOOKED:
		tx = ox
		tz = oz
		pace *= 0.35
	elif away > HOLD_FAR:
		# Where the car is going, or it would only ever chase.
		tx = car.x + car.vx * 0.9 + ox * HOLD_NEAR - e.x
		tz = car.z + car.vz * 0.9 + oz * HOLD_NEAR - e.z
		pace *= 1.35 if away > 45.0 else 1.1
	elif away < HOLD_NEAR:
		tx = ox + car.vx * 0.03
		tz = oz + car.vz * 0.03
	else:
		# Alongside: with the car's own way, or round it when it is slow.
		tx = car.vx * 0.05 + oz * s.side * 0.5
		tz = car.vz * 0.05 - ox * s.side * 0.5
	var want := atan2(tx, tz)
	var best := INF
	var way := e.heading + PI
	for turn: float in [0.0, 0.45, -0.45, 0.95, -0.95, 1.6, -1.6, 2.4, -2.4, PI]:
		var a := want + turn
		if absf(turn) >= best:
			continue
		if Lava.is_molten(e.x + sin(a) * PROBE, e.z + cos(a) * PROBE) and Lava.is_molten(e.x + sin(a) * PROBE * 0.4, e.z + cos(a) * PROBE * 0.4):
			best = absf(turn)
			way = a
	if best == INF:
		pace = 0.0
		if not Lava.is_molten(e.x, e.z):
			# The tide has gone out from under it: back to the nearest lava, or away.
			var back := Lava.nearest_lava(e.x, e.z, 30.0)
			if not back.is_finite():
				if not SimMath.in_view(e.x, e.z, 4.0):
					ctx.dismiss(e)
				return
			way = atan2(back.x - e.x, back.y - e.z)
			pace = 8.0
	elif best > 1.0:
		s.side = -s.side if randf() < dt else s.side
	var gx := sin(way) * pace
	var gz := cos(way) * pace
	var step := ACCEL * dt
	e.vx += clampf(gx - e.vx, -step, step)
	e.vz += clampf(gz - e.vz, -step, step)
	# It must never touch dry ground.
	if not Lava.is_molten(e.x + e.vx * 0.25, e.z + e.vz * 0.25) and Lava.is_molten(e.x, e.z):
		e.vx *= exp(-14.0 * dt)
		e.vz *= exp(-14.0 * dt)
	var facing := way
	if e.mon_state == AIM or e.mon_state == FIRE or e.mon_state == HOOKED:
		facing = atan2(car.x - e.x, car.z - e.z)
	e.heading += clampf(SimMath.wrap_angle(facing - e.heading), -5.0 * dt, 5.0 * dt)
	# The rooster tail.
	if SimMath.in_view(e.x, e.z, 4.0) and randf() < dt * 30.0:
		var bx := e.x - sin(e.heading) * 1.9
		var bz := e.z - cos(e.heading) * 1.9
		ctx.smoke.emit(
			SmokeSystem.PUFF_FIRE, bx, ctx.ground(bx, bz) + 0.5, bz, -sin(e.heading) * 5.0, randf_range(2.0, 4.5), -cos(e.heading) * 5.0,
			0.6, 1.3, randf_range(0.3, 0.5), 0.9, 2.2,
		)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	# Its scrap is thrown onto the nearest dry ground.
	var dry := Lava.nearest_dry(e.x, e.z, 48.0)
	if dry.is_finite() and Lava.is_open(e.x, e.z):
		ctx.drop_scrap(dry.x, dry.y, 2, 6.0 * EnemySystem.Spawner.base_scrap)


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var s: Skiff = e.data
	var ground := ctx.ground(e.x, e.z)
	var y := ground + 0.15 + 0.1 * sin(time_s * 3.0 + e.mon_phase)
	var tip := 0.05 * sin(time_s * 2.3 + e.x)
	_hulls.push(e.x, y, e.z, e.heading, tip, tip)
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	_fans.push(e.x - fx * 1.65, y + 1.2, e.z - fz * 1.65, e.heading, 0.0, time_s * 26.0)
	var wx := e.x + fx * 1.4
	var wz := e.z + fz * 1.4
	var car := ctx.car
	match e.mon_state:
		AIM:
			# A bright line to where it is aimed, thickening as it makes ready.
			var ready := 1.0 - e.mon_timer / AIM_SECONDS
			var locked := e.mon_timer <= AIM_LOCK
			var color := Color(3.0, 2.6, 2.2) if locked and sin(time_s * 60.0) > 0.0 else Color(2.4, 0.5 + 0.8 * ready, 0.15)
			_line(wx, y + 1.0, wz, s.ax, ctx.ground(s.ax, s.az) + 0.7, s.az, 0.07 + 0.1 * ready, color)
		FIRE:
			var hy := ctx.ground(s.hx, s.hz) + 0.9
			_heads.push(s.hx, hy, s.hz, atan2(s.dx, s.dz))
			_line(wx, y + 1.0, wz, s.hx, hy, s.hz, 0.09, Color(1.5, 1.4, 1.3))
		HOOKED:
			var hy := ctx.ground(car.x, car.z) + 0.9
			_heads.push(car.x, hy, car.z, atan2(car.x - e.x, car.z - e.z), 0.0, 0.0, 1.4, 1.4, 1.4)
			_line(wx, y + 1.0, wz, car.x, hy, car.z, 0.15 + 0.04 * sin(time_s * 50.0), Color(2.2, 2.0, 1.6))


func _line(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, thick: float, color: Color) -> void:
	var dx := x1 - x0
	var dz := z1 - z0
	var flat := maxf(0.01, sqrt(dx * dx + dz * dz))
	_lines.push(x0, y0, z0, atan2(dx, dz), -atan2(y1 - y0, flat), 0.0, thick, thick, sqrt(flat * flat + (y1 - y0) * (y1 - y0)))
	_lines.tint(color)
