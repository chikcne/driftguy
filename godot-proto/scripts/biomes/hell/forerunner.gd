class_name Forerunner
extends BiomeCreature

# The Forerunners, Hell's nemesis: the drivers who came before, in the
# player's own car burnt black. Each drifts, lays smoke, burns nitro and
# carries the player's weapons. Brief: design/biomes/hell.md, section 6.
#
#   ORBIT --time up--> BREAK (out to 65 m) --> AIM (the lane is drawn) --> PASS (nitro) --> ORBIT
#   PASS --hits something solid--> STUNNED --> ORBIT
#   ORBIT --its own Pall burns back to it--> STUNNED (short) --> ORBIT
#   ORBIT --the car sits on its tail--> TELL --> DASH (backwards) --> ORBIT
#   any but PASS --dense tyre smoke for WHITE_SECONDS--> BLEACHED (flees, bare to smoke) --> ORBIT
#
# Its weapons go by its tier (the copy's number): 1 the spiral gun, 2 mines,
# 3 rockets, 4 the capture net. Mines and rockets are this script's own; what
# flies straight or falls on a ring is HellBolts's.
#
# It is a machine of the player's own size, so nothing about it grows with
# the clock: all damage is flat, and 8% more with each copy.

const ID := "hell_forerunner"
const TITLE := "The Forerunner"
const HP := 92000.0

const ORBIT := 0
const BREAK := 1
const AIM := 2
const PASS := 3
const STUNNED := 4
const BLEACHED := 5
const TELL := 6
const DASH := 7

const SPEED := 36.0
const ORBIT_OUT := 22.0
const ORBIT_IN := 14.0
const ORBIT_SECONDS := Vector2(8.0, 12.0)
const ORBIT_FASTER := 9.0
const LAY_RADIUS := 4.2
const LAY_BLACK := 10.0
const LAY_BLACK_LATE := 20.0
const LAY_DAMAGE := 12.0
const BREAK_OUT := 66.0
const BREAK_SECONDS := 5.0
const AIM_SECONDS := 1.2
const AIM_FIXED := 0.7
const LANE_WIDTH := 5.0
const PASS_SPEED := 52.0
const PASS_LENGTH := 125.0
const PASS_DAMAGE := 34.0
const PASS_KICK := 14.0
const PASS_SPIN := 2.6
const PASS_FIRE := 4.0
const SCISSOR_GAP := 0.4
const STUN_SECONDS := 2.5
const STALL_SECONDS := 1.5
const STALL_SHARE := 0.03
const STALL_EVERY := 6.0
const SMOKE_TAKEN := 0.15
const WHITE_AT := 1.0
const WHITE_SECONDS := 2.0
const WHITE_WINDOW := 4.0
const BLEACHED_SECONDS := 5.0
const TAIL_REACH := 8.0
const DASH_DAMAGE := 18.0
const COPY_DAMAGE := 0.08
const MOST_ALIVE := 6

const GUN_EVERY := 14.0
const GUN_SECONDS := 5.0
const GUN_STEP := 0.16
const GUN_TURN := 1.1
const MINES_EVERY := 15.0
const MINES := 7
const MINE_ARMS := 0.8
const MINE_LIFE := 26.0
const ROCKET_EVERY := 16.0
const ROCKET_SPEED := 24.0
const ROCKET_TURN := 1.6
const ROCKET_LIFE := 6.0
const CHAFF := 0.6
const NET_EVERY := 18.0
const NET_RADIUS := 5.0
const NET_SECONDS := 1.2
const NET_SPEED := 8.0

const CHAR := Color(0.075, 0.06, 0.07)
const CHAR_LIGHT := Color(0.17, 0.14, 0.155)
const RIM := Color(1.0, 0.36, 0.07)
const DULL_RED := Color(0.75, 0.05, 0.03)
const ASHEN := Color(0.66, 0.63, 0.66)

var lights: HellLights
var pall: Pall
var fires: HellFires
var bolts: HellBolts
var prime: PrimeMover
var passes := 0 # for the tools
var pass_hits := 0
var bleachings := 0
var stuns := 0

var _live: Array[EnemySystem.Enemy] = []
var _mines: Array[Mine] = []
var _rockets: Array[Rocket] = []
var _netted := 0.0
var _next_way := 1.0
var _cars: SimMath.InstanceBatch
var _pale: SimMath.InstanceBatch
var _wheels: SimMath.InstanceBatch
var _mine_batch: SimMath.InstanceBatch
var _rocket_batch: SimMath.InstanceBatch
var _beams: SimMath.InstanceBatch


class Ghost:
	extends RefCounted
	var state := ORBIT
	var timer := 10.0
	var way := 1.0
	var hp := 0.0
	var white := 0.0 # dense smoke lately, in seconds
	var stalled := 0.0 # until its trail can stall it again
	var lx := 0.0
	var lz := 0.0
	var lane := 0.0 # the way it will pass
	var run := 0.0 # metres of the pass done
	var hit := false
	var behind := 0.0
	var gun := 5.0
	var arm := 0.0
	var firing := 0.0
	var step := 0.0
	var mines := 4.0
	var to_drop := 0
	var rocket := 0.0
	var pod := -1.0 # seconds since the pod started lighting; under 0, it has not
	var net := 6.0
	var slide := 0.0 # how far its nose points off its way, for drawing
	var steer := 0.0
	var roll := 0.0
	var beeps := 0


class Mine:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var age := 0.0
	var damage := 20.0


class Rocket:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var heading := 0.0
	var life := ROCKET_LIFE
	var locked := true
	var damage := 14.0


func _init() -> void:
	id = ID
	title = TITLE
	like = "interceptor"
	stats = {
		"hp": HP, "speed": SPEED / 1.28, "accel": 22.0, "turn": 3.4, "grip": 5.0, "damage": 4.0, "scrap": 0.0, "mass": 3.6,
		"radius": 1.9, "half_length": 2.3, "half_width": 1.05, "height": 1.7, "sway": 0.4, "recycles": false,
		"front_armor": 0.0, "side_armor": 0.0, "rear_armor": 0.0, "front_bonus": 0.0, "side_bonus": 0.0, "rear_bonus": 0.0,
	}
	mechanical = true
	gibs = "interceptor"
	ThreatArt.register("forerunner", _icon)


# The player's own car, from the front, with nobody in it.
static func _icon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_rect(Rect2(c.x - r * 0.85, c.y - r * 0.1, r * 1.7, r * 0.6), color)
	ci.draw_rect(Rect2(c.x - r * 0.55, c.y - r * 0.6, r * 1.1, r * 0.55), color)
	ci.draw_rect(Rect2(c.x - r * 0.4, c.y - r * 0.46, r * 0.8, r * 0.34), Color(0.1, 0.02, 0.03))
	for side: float in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(r * 0.55 * side, r * 0.18), r * 0.17, Color(0.1, 0.02, 0.03))


# --- what it looks like ---

# A mesh of the player's car with its paint changed, colour by colour.
static func _burnt(mesh: ArrayMesh, paint: Array) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for n in colors.size():
		var best := INF
		var to := CHAR
		for row: Array in paint:
			var from: Color = row[0]
			var c := colors[n]
			var far := absf(c.r - from.r) + absf(c.g - from.g) + absf(c.b - from.b)
			if far < best:
				best = far
				to = row[1]
		colors[n] = to
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _paint(body: Color, light: Color) -> Array:
	return [
		[Palette.CAR_BODY, body], [Palette.CAR_STRIPE, body], [Palette.CAR_STRIPE_ALT, light], [Palette.METAL, light], [Palette.METAL_DARK, body],
		[Palette.RAIDER_RED, light], [Palette.RAIDER_YELLOW, light], [Palette.RUBBER, Color(0.03, 0.025, 0.03)],
		[Palette.GLASS, BiomeProps._self_lit(DULL_RED, 0.9)], [Palette.HEADLIGHT, BiomeProps._self_lit(Color.WHITE, 1.0)], [Palette.TAIL_LIGHT, BiomeProps._self_lit(DULL_RED, 1.0)],
	]


# The body with what is bolted to its roof: gun, mine chute, rocket pod, net.
static func _whole(source: CarModel, paint: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := [
		[source._build_body_mesh(), Vector3.ZERO], [source._build_gun_mesh(), Vector3(0.0, 1.42, -0.35)],
		[source._build_rocket_pod_mesh(), Vector3(0.5, 1.45, -0.9)],
	]
	for part: Array in parts:
		st.append_from(_burnt(part[0], paint), 0, Transform3D(Basis.IDENTITY, Vector3(part[1].x, part[1].y, part[1].z)))
	return st.commit()


func build(ctx: BiomeContext) -> void:
	HellSounds.add_to(ctx.audio)
	var source := CarModel.new()
	_cars = add_batch(_whole(source, _paint(CHAR, CHAR_LIGHT)), 8)
	_pale = add_batch(_whole(source, _paint(ASHEN, Color(0.45, 0.43, 0.46))), 8)
	source.free()
	var kit := ModelKit.new()
	kit.cylinder(0.82, 0.82, 0.34, 10, Vector3.ZERO, Color(0.03, 0.025, 0.03), Vector3(0.0, 0.0, PI * 0.5))
	kit.cylinder(0.6, 0.6, 0.38, 10, Vector3.ZERO, BiomeProps._self_lit(RIM, 1.0), Vector3(0.0, 0.0, PI * 0.5))
	kit.box(Vector3(0.4, 0.12, 0.62), Vector3.ZERO, CHAR)
	_wheels = add_batch(kit.build(), 32)
	kit = ModelKit.new()
	kit.cylinder(1.1, 1.3, 0.3, 8, Vector3(0.0, 0.15, 0.0), CHAR_LIGHT)
	kit.cylinder(0.5, 0.5, 0.16, 8, Vector3(0.0, 0.36, 0.0), BiomeProps._self_lit(DULL_RED, 1.0))
	_mine_batch = add_batch(kit.build(), 48)
	kit = ModelKit.new()
	kit.box(Vector3(0.34, 0.34, 1.4), Vector3.ZERO, CHAR_LIGHT)
	kit.box(Vector3(0.36, 0.36, 0.3), Vector3(0.0, 0.0, 0.75), BiomeProps._self_lit(DULL_RED, 1.0))
	kit.box(Vector3(0.9, 0.08, 0.36), Vector3(0.0, 0.0, -0.6), CHAR)
	_rocket_batch = add_batch(kit.build(), 32)
	_beams = SimMath.InstanceBatch.new(_stage, PrimeMoverArt.cone(), HellLights.light_material(), 8, true, false, "ForerunnerBeams")
	_batches.append(_beams)


# --- coming and going ---

func reset() -> void:
	_live.clear()
	_mines.clear()
	_rockets.clear()
	_netted = 0.0
	passes = 0
	pass_hits = 0
	bleachings = 0
	stuns = 0


func living() -> Array[EnemySystem.Enemy]:
	return _live.filter(func(e: EnemySystem.Enemy) -> bool: return e.life == EnemySystem.LIFE_ACTIVE)


# Biome.spawn_nemesis(): copy `tier` is due in a few seconds. A seventh does
# not come; the oldest alive is made what it would have been.
func instead_of(tier: int, ctx: BiomeContext) -> EnemySystem.Enemy:
	var alive := living()
	if alive.size() < MOST_ALIVE:
		return null
	var oldest := alive[0]
	var more := (1.0 + 0.3 * float(tier - 1)) / (1.0 + 0.3 * float(maxi(1, oldest.tier) - 1))
	oldest.max_hp *= more
	oldest.hp *= more
	(oldest.data as Ghost).hp = oldest.hp
	ctx.banner("THE FORERUNNERS GROW STRONGER")
	return oldest


# It comes up the road behind the car; in the Terminus, out of a stall.
func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var g := Ghost.new()
	g.way = _next_way
	_next_way = -_next_way
	g.hp = e.hp
	e.data = g
	_live = living()
	_live.append(e)
	var heading := PI * 0.5
	var pit := HellTerminus.centre()
	if prime != null and prime.mode != PrimeMover.WAITING:
		var mouth := prime.stall_away_from(ctx.car.x, ctx.car.z)
		prime.terminus.open_stall(int(mouth.w), 5.0)
		e.x = mouth.x
		e.z = mouth.y
		heading = mouth.z
	else:
		var out := 125.0
		var x := ctx.car.x - out
		var on := Route.nearest_path_point(x, ctx.car.z)
		# On the road if the road is near, and never in the pit's wall.
		var z := on.y if absf(on.y - ctx.car.z) < 90.0 else ctx.car.z
		if (x - pit.x) * (x - pit.x) + (z - pit.y) * (z - pit.y) < 100.0 * 100.0:
			x = pit.x - 125.0
			z = pit.y
		e.x = x
		e.z = z
		heading = atan2(ctx.car.x - x, ctx.car.z - z)
	e.heading = heading
	e.vx = sin(heading) * SPEED
	e.vz = cos(heading) * SPEED
	g.lx = e.x
	g.lz = e.z
	ctx.audio.play(HellSounds.REV, 0.9, 0.8)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	pall.light_trail_of(e)
	_live = living()
	for side: float in [-1.0, 1.0]:
		ctx.combat.drop_pickup("repair", e.x + 3.0 * side, e.z, 1, DevTuning.repair_crate_value)
	ctx.blast(e.x, e.z, 7.0, 0.0)


func power(e: EnemySystem.Enemy) -> float:
	return 1.0 + COPY_DAMAGE * float(maxi(1, e.tier) - 1)


# --- driving ---

func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var g: Ghost = e.data
	if prime != null and prime.mode >= PrimeMover.DYING:
		return # it coasts: PrimeMover._crumble()
	var thick := ctx.smoke.sample_density(e.x, e.z)
	_take(e, g, thick, dt, ctx)
	if e.hp <= 0.0:
		return
	# A net holds it for less than half the time it holds a raider.
	if e.net_timer > 0.0:
		e.net_timer = maxf(0.0, e.net_timer - dt * 1.5)
	e.chill_buildup = 0.0
	e.chill_timer = 0.0
	g.stalled = maxf(0.0, g.stalled - dt)
	g.timer -= dt
	var car := ctx.car
	var dx := car.x - e.x
	var dz := car.z - e.z
	var away := sqrt(dx * dx + dz * dz)
	var slide := 0.0
	var before := e.heading
	match g.state:
		ORBIT:
			_orbit(e, g, away, dt, ctx)
			slide = 0.62 * g.way
			_watch_tail(e, g, dx, dz, dt, ctx)
			if g.timer <= 0.0 and away < 60.0:
				g.state = BREAK
				g.timer = BREAK_SECONDS
				g.pod = 0.0 if e.tier >= 3 and g.rocket <= 0.0 else -1.0
				g.beeps = 0
		BREAK:
			var out := atan2(-dx, -dz) + 0.35 * g.way
			var to := _inside(Vector2(car.x + sin(out) * (BREAK_OUT + 8.0), car.z + cos(out) * (BREAK_OUT + 8.0)))
			ctx.drive_toward(e, to.x, to.y, 1.0)
			_rocket_pod(e, g, dt, ctx)
			if away > BREAK_OUT - 6.0 or g.timer <= 0.0:
				_aim(e, g, AIM_SECONDS, ctx)
				_call_scissor(e, ctx)
		AIM:
			var stop := exp(-2.2 * dt)
			e.vx *= stop
			e.vz *= stop
			if g.timer > AIM_FIXED:
				var lead := g.timer + away / PASS_SPEED
				g.lane = atan2(dx + car.vx * lead, dz + car.vz * lead)
			e.heading = SimMath.wrap_angle(e.heading + clampf(SimMath.wrap_angle(g.lane - e.heading), -7.0 * dt, 7.0 * dt))
			if g.timer <= 0.0:
				g.state = PASS
				g.run = 0.0
				g.hit = false
				passes += 1
				ctx.audio.play(HellSounds.ROAR, ctx.loudness(e.x, e.z), 1.4)
		PASS:
			_pass(e, g, dt, ctx)
		STUNNED:
			var stop := exp(-4.0 * dt)
			e.vx *= stop
			e.vz *= stop
			if g.timer <= 0.0:
				_to_orbit(e, g)
		BLEACHED:
			var out := atan2(-dx, -dz)
			var to := _inside(Vector2(car.x + sin(out) * 74.0, car.z + cos(out) * 74.0))
			ctx.drive_toward(e, to.x, to.y, 0.9)
			if g.timer <= 0.0:
				_to_orbit(e, g)
		TELL:
			var stop := exp(-1.5 * dt)
			e.vx *= stop
			e.vz *= stop
			if g.timer <= 0.0:
				g.state = DASH
				g.timer = 0.6
				g.hit = false
				ctx.audio.play(HellSounds.CHUFF, ctx.loudness(e.x, e.z), 1.6)
		DASH:
			e.vx = -sin(e.heading) * 27.0
			e.vz = -cos(e.heading) * 27.0
			if not g.hit and away < 3.6:
				g.hit = true
				if ctx.hurt_car(DASH_DAMAGE * power(e), "ghost_dash", e.x, e.z, true, true):
					ctx.shove_car(dx, dz, 9.0)
			if g.timer <= 0.0:
				_to_orbit(e, g)
	_weapons(e, g, away, dt, ctx)
	g.slide = SimMath.damp(g.slide, slide, 4.0, dt)
	g.steer = SimMath.damp(g.steer, clampf(SimMath.wrap_angle(e.heading - before) / maxf(0.0001, dt) * 0.3, -0.5, 0.5), 8.0, dt)
	g.roll += sqrt(e.vx * e.vx + e.vz * e.vz) / 0.41 * dt
	g.hp = e.hp


# What it has lost since the last frame, put right: smoke counts for little
# until it is bleached, and everything for double while it is stunned.
func _take(e: EnemySystem.Enemy, g: Ghost, thick: float, dt: float, ctx: BiomeContext) -> void:
	var lost := g.hp - e.hp
	if lost > 0.0:
		var by_smoke := minf(lost, thick * ctx.stats.smoke_damage * dt * 1.3)
		var rest := lost - by_smoke
		if g.state == BLEACHED:
			by_smoke *= 1.25
			rest *= 1.25
		else:
			by_smoke *= SMOKE_TAKEN
			if g.state == STUNNED:
				by_smoke *= 2.0
				rest *= 2.0
		e.hp = g.hp - by_smoke - rest
	# Dense tyre smoke eats the shroud.
	if g.state == BLEACHED or g.state == PASS:
		return
	if thick >= WHITE_AT:
		g.white += dt
	else:
		g.white = maxf(0.0, g.white - dt * WHITE_SECONDS / (WHITE_WINDOW - WHITE_SECONDS))
	if g.white >= WHITE_SECONDS:
		g.white = 0.0
		g.state = BLEACHED
		g.timer = BLEACHED_SECONDS
		g.firing = 0.0
		bleachings += 1
		ctx.audio.play(HellSounds.HISS, ctx.loudness(e.x, e.z), 1.0)
		if ctx.once("bleached_banner"):
			ctx.banner("BLEACHED: smoke hurts it now")


func _to_orbit(e: EnemySystem.Enemy, g: Ghost) -> void:
	g.state = ORBIT
	g.timer = maxf(5.0, randf_range(ORBIT_SECONDS.x, ORBIT_SECONDS.y) - float(maxi(0, e.tier - 4)))
	g.lx = e.x
	g.lz = e.z


# Inside the Terminus's wall while the fight there is on.
func _inside(at: Vector2) -> Vector2:
	if prime == null or prime.mode == PrimeMover.WAITING:
		return at
	var pit := HellTerminus.centre()
	return pit + (at - pit).limit_length(80.0)


func _orbit(e: EnemySystem.Enemy, g: Ghost, away: float, _dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var bearing := atan2(e.x - car.x, e.z - car.z)
	var out := lerpf(ORBIT_IN, ORBIT_OUT, SimMath.saturate(g.timer / 9.0))
	var lead := clampf(away / 34.0, 0.3, 1.1)
	var ahead := 0.6 * g.way * SimMath.saturate(1.6 - away / 60.0)
	var to := _inside(Vector2(car.x + car.vx * lead + sin(bearing + ahead) * out, car.z + car.vz * lead + cos(bearing + ahead) * out))
	var top := (SPEED + float(maxi(0, e.tier - 4))) / maxf(1.0, e.spec.speed)
	var effort := top
	if away < out + 16.0:
		effort = minf(top, clampf(car.speed + ORBIT_FASTER, 19.0, SPEED) / maxf(1.0, e.spec.speed))
	ctx.drive_toward(e, to.x, to.y, effort)
	if away > 62.0 or e.net_timer > 0.0:
		g.lx = e.x
		g.lz = e.z
		return
	var x := e.x - sin(e.heading) * 2.4
	var z := e.z - cos(e.heading) * 2.4
	if (x - g.lx) * (x - g.lx) + (z - g.lz) * (z - g.lz) >= Pall.SPACING * Pall.SPACING * 1.2:
		g.lx = x
		g.lz = z
		# Pall's damage grows with the clock; its own does not.
		pall.lay(x, z, e, LAY_RADIUS, LAY_BLACK_LATE if e.tier >= 4 else LAY_BLACK, LAY_DAMAGE * power(e) / maxf(1.0, ctx.damage_scale))


func _watch_tail(e: EnemySystem.Enemy, g: Ghost, dx: float, dz: float, dt: float, ctx: BiomeContext) -> void:
	var back := -(dx * sin(e.heading) + dz * cos(e.heading))
	var side := absf(dx * cos(e.heading) - dz * sin(e.heading))
	if back > 1.0 and back < TAIL_REACH and side < 2.4:
		g.behind += dt
		if g.behind > 0.5:
			g.behind = -2.0
			g.state = TELL
			g.timer = 0.35
			ctx.audio.play(HellSounds.BEEP, ctx.loudness(e.x, e.z), 0.7)
	else:
		g.behind = minf(g.behind + dt, 0.0) if g.behind < 0.0 else 0.0


func _aim(e: EnemySystem.Enemy, g: Ghost, seconds: float, ctx: BiomeContext) -> void:
	g.state = AIM
	g.timer = seconds
	g.lane = atan2(ctx.car.x - e.x, ctx.car.z - e.z)
	ctx.audio.play(HellSounds.REV, ctx.loudness(e.x, e.z), 1.2)


# From the third copy on, another one far enough out comes across at the
# same time, a moment later.
func _call_scissor(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	for other in living():
		if other == e or maxi(other.tier, e.tier) < 3:
			continue
		var g: Ghost = other.data
		var away := ctx.distance_to_car(other.x, other.z)
		if (g.state == ORBIT or g.state == BREAK) and away > 24.0 and away < 95.0:
			_aim(other, g, AIM_SECONDS + SCISSOR_GAP, ctx)
			return


func _pass(e: EnemySystem.Enemy, g: Ghost, dt: float, ctx: BiomeContext) -> void:
	var fx := sin(g.lane)
	var fz := cos(g.lane)
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	if g.run > 12.0 and speed < PASS_SPEED * 0.45 or _solid_ahead(e, fx, fz, ctx):
		_stun(e, g, STUN_SECONDS, ctx)
		return
	e.heading = g.lane
	var pace := minf(PASS_SPEED, maxf(speed, 26.0) + 90.0 * dt)
	e.vx = fx * pace
	e.vz = fz * pace
	g.run += pace * dt
	if fmod(g.run, 4.0) < pace * dt:
		fires.add(e.x - fx * 3.0, e.z - fz * 3.0, 2.0, PASS_FIRE, 6.0, "ghost_fire", true)
	var dx := ctx.car.x - e.x
	var dz := ctx.car.z - e.z
	var along := dx * fx + dz * fz
	var across := dx * fz - dz * fx
	if not g.hit and absf(across) < 2.5 and absf(along) < 3.6:
		g.hit = true
		if ctx.hurt_car(PASS_DAMAGE * power(e), "ghost_pass", e.x, e.z, true, true):
			pass_hits += 1
			var side := signf(across) if absf(across) > 0.1 else 1.0
			ctx.shove_car(fx * 0.8 + fz * side * 0.7, fz * 0.8 - fx * side * 0.7, PASS_KICK, PASS_SPIN * side)
	if g.run > PASS_LENGTH or along < -45.0:
		_to_orbit(e, g)


# Rocks, wrecks and walls, and the Prime Mover.
func _solid_ahead(e: EnemySystem.Enemy, fx: float, fz: float, ctx: BiomeContext) -> bool:
	var px := e.x + fx * 2.6
	var pz := e.z + fz * 2.6
	for thing in ctx.world.obstacles_near(px, pz, 3.0):
		if (thing.x - px) * (thing.x - px) + (thing.y - pz) * (thing.y - pz) < (thing.z + 0.9) * (thing.z + 0.9):
			return true
	if prime != null and prime.mode != PrimeMover.WAITING:
		var pit := HellTerminus.centre()
		if (px - pit.x) * (px - pit.x) + (pz - pit.y) * (pz - pit.y) > (HellTerminus.FACE - 1.0) * (HellTerminus.FACE - 1.0):
			return true
		var local := prime.to_local(px, pz)
		return absf(local.x) < PrimeMover.HALF_WIDTH + 1.0 and absf(local.y) < PrimeMover.HALF_LENGTH + 1.0
	return false


func _stun(e: EnemySystem.Enemy, g: Ghost, seconds: float, ctx: BiomeContext) -> void:
	g.state = STUNNED
	g.timer = seconds
	g.firing = 0.0
	stuns += 1
	e.vx *= -0.15
	e.vz *= -0.15
	ctx.audio.ram_smash(1.0, ctx.loudness(e.x, e.z))
	ctx.gibs.sparks(e.x, ctx.ground(e.x, e.z) + 0.8, e.z, 22, 18.0, 0.0, 0.0)
	ctx.dust(e.x, e.z, 2.0, 10, 5.0)
	if ctx.distance_to_car(e.x, e.z) < 30.0:
		ctx.shake(0.5)


# Pall.on_flashback: the flame has run up its trail to it.
func flash_back(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var g: Ghost = e.data
	if g.state != ORBIT or g.stalled > 0.0:
		return
	g.stalled = STALL_EVERY
	_stun(e, g, STALL_SECONDS, ctx)
	e.hp -= e.max_hp * STALL_SHARE * 0.5 # doubled by the stun
	ctx.audio.play(HellSounds.BACKFIRE, ctx.loudness(e.x, e.z), 1.0)


# --- its weapons ---

func _weapons(e: EnemySystem.Enemy, g: Ghost, away: float, dt: float, ctx: BiomeContext) -> void:
	g.gun -= dt
	g.mines -= dt
	g.rocket -= dt
	g.net -= dt
	if g.state != ORBIT or away > 55.0 or e.net_timer > 0.0:
		return
	if g.gun <= 0.0:
		g.gun = GUN_EVERY
		g.firing = GUN_SECONDS
		g.arm = randf() * TAU
	if g.firing > 0.0:
		g.firing -= dt
		g.arm += GUN_TURN * dt * g.way
		g.step -= dt
		if g.step <= 0.0:
			g.step = GUN_STEP
			for n in 3:
				bolts.shoot(e.x, e.z, g.arm + TAU * float(n) / 3.0, 20.0, 3.0, 5.0 * power(e), "ghost_gun", true, Color(1.0, 0.45, 0.2))
			ctx.audio.train_shot(ctx.loudness(e.x, e.z) * 0.5)
	if e.tier >= 2:
		if g.mines <= 0.0:
			g.mines = MINES_EVERY
			g.to_drop = MINES
		if g.to_drop > 0 and g.mines < MINES_EVERY - 4.0 * (1.0 - float(g.to_drop) / float(MINES)):
			g.to_drop -= 1
			if _mines.size() < 40:
				var mine := Mine.new()
				mine.x = e.x - sin(e.heading) * 3.0
				mine.z = e.z - cos(e.heading) * 3.0
				mine.damage = 20.0 * power(e)
				_mines.append(mine)
	if e.tier >= 4 and g.net <= 0.0 and away < 40.0:
		g.net = NET_EVERY
		var car := ctx.car
		bolts.drop(car.x + car.vx * 0.8, car.z + car.vz * 0.8, NET_RADIUS, 1.0, _net_lands.bind(ctx))
		ctx.audio.train_throw(1.0, ctx.loudness(e.x, e.z))


func _net_lands(x: float, z: float, ctx: BiomeContext) -> void:
	ctx.dust(x, z, NET_RADIUS * 0.6, 8, 3.0)
	if ctx.distance_to_car(x, z) < NET_RADIUS:
		_netted = NET_SECONDS
		ctx.audio.thud(0.8)
		if ctx.once("netted_banner"):
			ctx.banner("NETTED: back dash tears it")


# Four lamps light on its roof one by one, and four rockets go.
func _rocket_pod(e: EnemySystem.Enemy, g: Ghost, dt: float, ctx: BiomeContext) -> void:
	if g.pod < 0.0:
		return
	g.pod += dt
	if g.beeps < 4 and g.pod > 0.2 * float(g.beeps):
		g.beeps += 1
		ctx.audio.play(HellSounds.BEEP, ctx.loudness(e.x, e.z), 0.9 + 0.15 * float(g.beeps))
	if g.pod < 0.9:
		return
	g.pod = -1.0
	g.rocket = ROCKET_EVERY
	for n in 4:
		var rocket := Rocket.new()
		rocket.x = e.x
		rocket.z = e.z
		rocket.heading = atan2(ctx.car.x - e.x, ctx.car.z - e.z) + (float(n) - 1.5) * 0.55
		rocket.damage = 14.0 * power(e)
		_rockets.append(rocket)
	ctx.audio.train_artillery(ctx.loudness(e.x, e.z) * 0.6)


func update(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	if _netted > 0.0:
		_netted -= dt
		if ctx.main._dashing():
			_netted = 0.0
		else:
			ctx.slow_car(9.0, NET_SPEED)
	for i in range(_mines.size() - 1, -1, -1):
		var mine := _mines[i]
		mine.age += dt
		if mine.age > MINE_LIFE or ctx.distance_to_car(mine.x, mine.z) > 160.0:
			_mines.remove_at(i)
		elif mine.age > MINE_ARMS and ctx.distance_to_car(mine.x, mine.z) < 3.0:
			_mines.remove_at(i)
			ctx.blast(mine.x, mine.z, 5.0, 0.0)
			if ctx.hurt_car(mine.damage, "ghost_mine", mine.x, mine.z, true, true):
				ctx.shove_car(car.x - mine.x, car.z - mine.z, 6.0)
	for i in range(_rockets.size() - 1, -1, -1):
		var rocket := _rockets[i]
		rocket.life -= dt
		if rocket.locked:
			if ctx.smoke.sample_density(rocket.x, rocket.z) >= CHAFF:
				rocket.locked = false
			var want := SimMath.wrap_angle(atan2(car.x - rocket.x, car.z - rocket.z) - rocket.heading)
			rocket.heading += clampf(want, -ROCKET_TURN * dt, ROCKET_TURN * dt)
		rocket.x += sin(rocket.heading) * ROCKET_SPEED * dt
		rocket.z += cos(rocket.heading) * ROCKET_SPEED * dt
		if SimMath.in_view(rocket.x, rocket.z, 4.0) and randf() < 0.6:
			ctx.smoke.emit(SmokeSystem.PUFF_SOOT, rocket.x, ctx.ground(rocket.x, rocket.z) + 1.4, rocket.z, 0.0, 0.6, 0.0, 0.3, 0.7, 0.5, 0.8, 0.8)
		var close := ctx.distance_to_car(rocket.x, rocket.z)
		if close < 2.2 or rocket.life <= 0.0:
			_rockets.remove_at(i)
			ctx.blast(rocket.x, rocket.z, 3.5, 0.0)
			if close < 3.5:
				ctx.hurt_car(rocket.damage, "ghost_rocket", rocket.x, rocket.z, true)


# --- drawing ---

func draw_rolls_dice() -> bool:
	return true


func draw(time_s: float, ctx: BiomeContext) -> void:
	for mine in _mines:
		if not SimMath.in_view(mine.x, mine.z, 2.0):
			continue
		var y := ctx.ground(mine.x, mine.z)
		_mine_batch.push(mine.x, y, mine.z)
		var blink := 1.0 if fmod(time_s * (2.0 if mine.age < MINE_ARMS else 4.5) + mine.x, 1.0) < 0.5 else 0.15
		lights.glow(mine.x, y + 0.7, mine.z, Color(1.0, 0.08, 0.04) * (1.8 * blink), 2.4)
	for rocket in _rockets:
		var y := ctx.ground(rocket.x, rocket.z) + 1.3
		_rocket_batch.push(rocket.x, y, rocket.z, rocket.heading)
		lights.glow(rocket.x - sin(rocket.heading), y, rocket.z - cos(rocket.heading), Color(1.0, 0.6, 0.25) if rocket.locked else Color(0.5, 0.5, 0.55), 2.2)
		if rocket.locked:
			lights.pool(rocket.x, rocket.z, 1.8, Color(0.7, 0.06, 0.03))
	if _netted > 0.0:
		ctx.mark(ctx.car.x, ctx.car.z, 3.4, _netted / NET_SECONDS, Color(0.9, 0.9, 1.0))


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var g: Ghost = e.data
	var y := ctx.ground(e.x, e.z)
	var yaw := e.heading + g.slide
	var lean := 0.09 * g.slide + 0.03 * sin(time_s * 21.0)
	var pale := g.state == BLEACHED
	(_pale if pale else _cars).push(e.x, y, e.z, yaw, 0.0, lean)
	var fx := sin(yaw)
	var fz := cos(yaw)
	for n in 4:
		var side := -1.0 if n % 2 == 0 else 1.0
		var along := CarBody.AXLE_FRONT if n < 2 else -CarBody.AXLE_REAR
		var wx := e.x + fz * side * CarModel.WHEEL_X + fx * along
		var wz := e.z - fx * side * CarModel.WHEEL_X + fz * along
		_wheels.push(wx, y + 0.41, wz, yaw + ((g.steer - g.slide * 0.9) if n < 2 else 0.0), -g.roll, 0.0)
		if not pale:
			lights.glow(wx + fz * side * 0.2, y + 0.4, wz - fx * side * 0.2, RIM * 0.5, 1.5)
	if pale:
		if randf() < 0.4:
			ctx.smoke.emit(SmokeSystem.PUFF_DUST, e.x, y + 1.0, e.z, SimMath.rand_signed(1.0), 2.0, SimMath.rand_signed(1.0), 0.6, 1.4, 0.7, 0.5, 0.0)
		return
	# Red behind the glass, and the lamps with their beam.
	lights.glow(e.x, y + 1.2, e.z, DULL_RED * 0.8, 2.6)
	lights.pool(e.x, e.z, 4.6, Color(0.55, 0.08, 0.03) * 0.6)
	if g.state != STUNNED:
		for side: float in [-0.62, 0.62]:
			lights.glow(e.x + fx * 2.3 + fz * side, y + 0.75, e.z + fz * 2.3 - fx * side, Color(0.95, 0.97, 1.0) * 1.1, 1.3)
		_beams.push(e.x + fx * 2.0, y + 0.4, e.z + fz * 2.0, yaw, 0.0, 0.0, 5.0, 1.0, 22.0)
		_beams.tint(Color(0.34, 0.5, 1.6))
	var tail := Vector2(e.x - fx * 2.4, e.z - fz * 2.4)
	match g.state:
		AIM:
			# The exhaust goes blue-white, and the lane is on the ground.
			var near := 1.0 - SimMath.saturate(g.timer / AIM_SECONDS)
			lights.glow(tail.x, y + 0.6, tail.y, Color(0.6, 0.8, 1.0) * (1.0 + near), 2.5 + 2.5 * near)
			var fixed := g.timer <= AIM_FIXED
			ctx.mark_lane(e.x, e.z, g.lane, PASS_LENGTH * 0.8, LANE_WIDTH, SimMath.saturate(g.timer / AIM_SECONDS), Color(1.0, 0.25, 0.08) if fixed else Color(1.0, 0.7, 0.3))
		PASS:
			lights.glow(tail.x, y + 0.6, tail.y, Color(0.7, 0.85, 1.0) * 2.0, 6.0 + sin(time_s * 50.0))
		TELL:
			for side: float in [-0.62, 0.62]:
				lights.glow(tail.x + fz * side, y + 0.75, tail.y - fx * side, Color.WHITE * (2.0 if fmod(time_s * 12.0, 1.0) < 0.6 else 0.3), 2.4)
		STUNNED:
			if randf() < 0.3:
				ctx.gibs.sparks(e.x, y + 1.0, e.z, 3, 8.0, 0.0, 0.0)
			lights.glow(e.x, y + 1.6, e.z, Color(1.0, 0.85, 0.4) * (0.7 + 0.5 * sin(time_s * 18.0)), 4.0)
	if g.pod >= 0.0:
		for n in g.beeps:
			lights.glow(e.x + fz * (0.15 + 0.25 * float(n)) - fx, y + 1.9, e.z - fx * (0.15 + 0.25 * float(n)) - fz, Color(1.0, 0.1, 0.05) * 1.8, 0.9)
