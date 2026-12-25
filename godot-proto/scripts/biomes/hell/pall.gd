class_name Pall
extends BiomeHazard

# Pall: the enemy's own smoke. Black, low and heavy, laid in trails by
# Stokers, Hearth Rigs, the Hearse Train, the Forerunners and the Prime
# Mover, all out of one pool. Brief: design/biomes/hell.md, section 5.
#
# One segment is a circle; a trail drops one every few metres:
#
#   SETTLING (grey, harmless) --> BLACK (burns the car) --> FADING --> gone
#   SETTLING or BLACK --tyre smoke has eaten its body--> gone
#   SETTLING or BLACK --fire touches it--> BURNING --> gone, and lights its neighbours
#
# Its four rules: it burns the car and nobody else; tyre smoke eats it, and
# shields a car that is in some; fire runs along it, hurts everything in it
# and backfires a Stoker still laying it; and the wreck of a field raider
# that comes to rest in it drives out again, rekindled, unless it is cleared
# or lit in time.

const RADIUS := 3.4
const SPACING := 3.5 # metres a trail travels between segments
const MOST := 220
const SETTLE_SECONDS := 0.6
const BLACK_SECONDS := 6.0
const FADE_SECONDS := 1.4
const BURN_SECONDS := 0.25
const DAMAGE := 3.0 # a second, before the clock
const SMOKE_SHIELDS := 0.5 # tyre smoke this thick on the car keeps it out
const SMOKE_EATS := 0.35 # and this thick on a segment starts on it
const EAT_RATE := 2.4
const SPREAD_REACH := 4.5
const SPREAD_AFTER := 0.09
const BURN_SHARE := 0.2 # of a raider's health
const BURN_CAR := 5.0
const FLASHBACK_REACH := 7.0
const WHINE_SECONDS := 2.0
const REKINDLE_GAP := 0.5
const REKINDLED_MOST := 10
const REKINDLE_HEALTH := 0.6
const REKINDLE_EATS := 5.0
const LUMPS := 3

const SETTLING := 0
const BLACK := 1
const FADING := 2
const BURNING := 3

var lights: HellLights
# What comes back out of a wreck of each field raider: {kind: rekindled kind}.
var rekindles := {}
var on_flashback := Callable() # (enemy): the flame has run back to whoever is laying
var on_burnt := Callable() # (segment): one with a `tag` has gone up
var segments: Array[Segment] = []
var burnt := 0 # segments lit this round, for the tools
var eaten := 0 # and cleared by smoke
var rekindled := 0
var seconds_on_car := 0.0
var car_shielded := false # the car is in Pall, but its own smoke keeps it out

var _wrecks: Array[Wreck] = []
var _risen: Array[EnemySystem.Enemy] = []
var _rekindle_wait := 0.0
var _car_burn_wait := 0.0
var _frame := 0
var _hiss := 0.0
var _lumps: SimMath.InstanceBatch
var _under: SimMath.InstanceBatch


class Segment:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var radius := RADIUS
	var state := SETTLING
	var timer := SETTLE_SECONDS
	var age := 0.0
	var black_for := BLACK_SECONDS
	var damage := DAMAGE
	var body := 1.0
	var spread := false
	var owner: EnemySystem.Enemy = null
	var turn := 0.0
	var tag := ""


class Wreck:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var kind := ""
	var left := WHINE_SECONDS


# --- laying it ---

# Drops one segment. `owner` is the raider laying it, if the flame is to run
# back to it.
func lay(x: float, z: float, owner: EnemySystem.Enemy = null, radius: float = RADIUS, black_for: float = BLACK_SECONDS, damage: float = DAMAGE) -> Segment:
	if segments.size() >= MOST:
		_retire_oldest()
	var segment := Segment.new()
	segment.x = x
	segment.z = z
	segment.owner = owner
	segment.radius = radius
	segment.black_for = black_for
	segment.damage = damage
	segment.turn = randf() * TAU
	segments.append(segment)
	return segment


# The pool is full: the oldest one still standing starts to fade, and
# whatever has faded furthest goes at once.
func _retire_oldest() -> void:
	for segment in segments:
		if segment.state == SETTLING or segment.state == BLACK:
			segment.state = FADING
			segment.timer = FADE_SECONDS * 0.5
			break
	if segments.size() >= MOST:
		segments.pop_front()


# --- asking about it ---

# The segment that would burn a car at a point, or null.
func black_at(x: float, z: float, pad: float = 0.0) -> Segment:
	var worst: Segment = null
	for segment in segments:
		if segment.state == BLACK and _covers(segment, x, z, pad) and (worst == null or segment.damage > worst.damage):
			worst = segment
	return worst


static func _covers(segment: Segment, x: float, z: float, pad: float) -> bool:
	var dx := segment.x - x
	var dz := segment.z - z
	var reach := segment.radius + pad
	return dx * dx + dz * dz < reach * reach


# --- ending it ---

# Fire touches a point: whatever Pall it reaches burns. Returns how many.
func light_at(x: float, z: float, reach: float) -> int:
	var lit := 0
	for segment in segments:
		if (segment.state == BLACK or segment.state == SETTLING) and _covers(segment, x, z, reach):
			_light(segment)
			lit += 1
	return lit


func light_in_cone(x: float, z: float, heading: float, half_angle: float, reach: float) -> void:
	for segment in segments:
		if segment.state != BLACK and segment.state != SETTLING:
			continue
		var dx := segment.x - x
		var dz := segment.z - z
		var far := sqrt(dx * dx + dz * dz)
		if far < reach + segment.radius * 0.5 and absf(SimMath.wrap_angle(atan2(dx, dz) - heading)) < half_angle + atan2(segment.radius, maxf(1.0, far)):
			_light(segment)


# Everything one raider laid that is still there.
func light_trail_of(owner: EnemySystem.Enemy) -> void:
	for segment in segments:
		if segment.owner == owner and (segment.state == BLACK or segment.state == SETTLING):
			_light(segment)


func _light(segment: Segment) -> void:
	segment.state = BURNING
	segment.timer = BURN_SECONDS
	segment.spread = false
	burnt += 1


# Blown away: gone at once, with no flame.
func clear_at(x: float, z: float, reach: float) -> void:
	for segment in segments:
		if segment.state != BURNING and _covers(segment, x, z, reach):
			segment.state = FADING
			segment.timer = minf(segment.timer, FADE_SECONDS * 0.4)


# --- the dead ---

# A field raider's wreck has come to rest. True when it lies in Pall, and so
# may come back.
func take_wreck(e: EnemySystem.Enemy) -> bool:
	var kind := (e.spec as EnemySystem.EnemySpec).id
	if not rekindles.has(kind) or black_at(e.x, e.z) == null:
		return false
	var wreck := Wreck.new()
	wreck.x = e.x
	wreck.z = e.z
	wreck.kind = rekindles[kind]
	_wrecks.append(wreck)
	return true


func _update_wrecks(dt: float, ctx: BiomeContext) -> void:
	_rekindle_wait = maxf(0.0, _rekindle_wait - dt)
	for i in range(_risen.size() - 1, -1, -1):
		if _risen[i].life != EnemySystem.LIFE_ACTIVE:
			_risen.remove_at(i)
	for i in range(_wrecks.size() - 1, -1, -1):
		var wreck := _wrecks[i]
		if black_at(wreck.x, wreck.z) == null:
			_wrecks.remove_at(i)
			continue
		wreck.left -= dt
		if wreck.left > 0.0:
			continue
		if _rekindle_wait > 0.0 or _risen.size() >= REKINDLED_MOST:
			if wreck.left < -2.0:
				_wrecks.remove_at(i)
			continue
		_wrecks.remove_at(i)
		_rekindle_wait = REKINDLE_GAP
		for segment in segments:
			if segment.state != BURNING and _covers(segment, wreck.x, wreck.z, REKINDLE_EATS - segment.radius):
				segment.state = FADING
				segment.timer = FADE_SECONDS * 0.4
		var e := ctx.spawn(wreck.kind, wreck.x, wreck.z, NAN, {"hp_scale": ctx.hp_scale * REKINDLE_HEALTH, "no_scrap": true})
		if e != null:
			_risen.append(e)
			rekindled += 1
			ctx.dust(wreck.x, wreck.z, 1.6, 8, 4.0)
			ctx.audio.play(HellSounds.REV, ctx.loudness(wreck.x, wreck.z) * 0.7, 1.35)


# --- every frame ---

func build(ctx: BiomeContext) -> void:
	HellSounds.add_to(ctx.audio)
	var kit := ModelKit.new()
	kit.blob(1.0, Vector3.ZERO, Color.WHITE, Vector3(1.0, 0.62, 1.0), 0.16, 66, 2)
	_lumps = add_batch(kit.build(), MOST * LUMPS, true, true)
	_under = SimMath.InstanceBatch.new(_stage, HellLights._fading_disc(18), lights._pools.node.material_override, MOST, true, false, "PallUnder")
	_batches.append(_under)


func enter(_ctx: BiomeContext) -> void:
	_reset()
	burnt = 0
	eaten = 0
	rekindled = 0
	seconds_on_car = 0.0


func exit(_ctx: BiomeContext) -> void:
	_reset()


func _reset() -> void:
	segments.clear()
	_wrecks.clear()
	_risen.clear()


func update(dt: float, ctx: BiomeContext) -> void:
	_frame += 1
	_car_burn_wait = maxf(0.0, _car_burn_wait - dt)
	if not segments.is_empty():
		_burn_with_weapons(ctx)
	var car := ctx.car
	for i in range(segments.size() - 1, -1, -1):
		var segment := segments[i]
		segment.age += dt
		segment.timer -= dt
		match segment.state:
			SETTLING, BLACK:
				# A third of them look at the smoke each frame.
				if (i + _frame) % 3 == 0:
					var near := ctx.distance_to_car(segment.x, segment.z)
					var thick := 0.0
					if near < 140.0:
						thick = ctx.smoke.sample_density(segment.x, segment.z)
					if near < segment.radius + 6.0 and near > 0.5:
						# The part of it nearest the car: a drift past its edge counts.
						var toward := minf(1.0, segment.radius * 0.7 / near)
						thick = maxf(thick, ctx.smoke.sample_density(segment.x + (car.x - segment.x) * toward, segment.z + (car.z - segment.z) * toward))
					if thick >= SMOKE_EATS:
						segment.body -= EAT_RATE * thick * dt * 3.0
						if segment.body <= 0.0:
							eaten += 1
							segments.remove_at(i)
							continue
				if segment.timer <= 0.0:
					if segment.state == SETTLING:
						segment.state = BLACK
						segment.timer = segment.black_for
					else:
						segment.state = FADING
						segment.timer = FADE_SECONDS
			BURNING:
				if not segment.spread and segment.timer <= BURN_SECONDS - SPREAD_AFTER:
					segment.spread = true
					_flash(segment, ctx)
				if segment.timer <= 0.0:
					segments.remove_at(i)
			FADING:
				if segment.timer <= 0.0:
					segments.remove_at(i)
	_burn_car(dt, ctx)
	_update_wrecks(dt, ctx)


# What the player's flamethrower is pointed at.
func _burn_with_weapons(ctx: BiomeContext) -> void:
	var combat := ctx.combat
	if ctx.stats.flame_dps > 0.0 and combat.flame_firing > 0.4:
		light_in_cone(ctx.car.x, ctx.car.z, combat.flame_aim_angle, ctx.stats.flame_arc, ctx.stats.flame_range)


# A segment has been alight for a moment: it burns what is in it and passes
# the flame on.
func _flash(segment: Segment, ctx: BiomeContext) -> void:
	for other in segments:
		if (other.state == BLACK or other.state == SETTLING) and _covers(other, segment.x, segment.z, SPREAD_REACH - other.radius):
			_light(other)
	for e in ctx.enemies.active:
		if absf(e.x - segment.x) > segment.radius + 2.0 or absf(e.z - segment.z) > segment.radius + 2.0:
			continue
		if e.tier > 0 or e.final_boss or not _covers(segment, e.x, e.z, e.spec.radius * 0.5):
			continue
		ctx.hurt_enemy(e, e.max_hp * BURN_SHARE * (0.4 if e.spec.kind == "rig" else 1.0))
		ctx.enemies.ignite_enemy(e, 0.8)
	if _car_burn_wait <= 0.0 and _covers(segment, ctx.car.x, ctx.car.z, 0.4):
		_car_burn_wait = 0.6
		ctx.burn_car(BURN_CAR, "pall_fire")
		ctx.shake(0.3)
	if not segment.tag.is_empty() and on_burnt.is_valid():
		on_burnt.call(segment)
	var owner := segment.owner
	if owner != null and owner.life == EnemySystem.LIFE_ACTIVE and on_flashback.is_valid():
		if (owner.x - segment.x) * (owner.x - segment.x) + (owner.z - segment.z) * (owner.z - segment.z) < FLASHBACK_REACH * FLASHBACK_REACH:
			on_flashback.call(owner)
	if SimMath.in_view(segment.x, segment.z, 4.0):
		var y := ctx.ground(segment.x, segment.z)
		for _n in 3:
			ctx.smoke.emit(
				SmokeSystem.PUFF_FIRE, segment.x + SimMath.rand_signed(2.0), y + 0.5, segment.z + SimMath.rand_signed(2.0),
				SimMath.rand_signed(2.0), randf_range(2.0, 5.0), SimMath.rand_signed(2.0), randf_range(0.9, 1.5), 1.6, randf_range(0.35, 0.6), 0.95, 2.6,
			)
		if burnt % 4 == 0:
			ctx.audio.play(HellSounds.CHUFF, ctx.loudness(segment.x, segment.z) * 0.5, randf_range(0.5, 0.7))


func _burn_car(dt: float, ctx: BiomeContext) -> void:
	car_shielded = false
	var on := black_at(ctx.car.x, ctx.car.z)
	if on == null:
		return
	if ctx.smoke.sample_density(ctx.car.x, ctx.car.z) >= SMOKE_SHIELDS:
		car_shielded = true
		return
	seconds_on_car += dt
	ctx.burn_car(on.damage * dt, "pall")
	_hiss -= dt
	if _hiss <= 0.0:
		_hiss = 0.5
		ctx.audio.play(HellSounds.HISS, 0.35, 0.6)
		if ctx.once("pall_banner"):
			ctx.banner("PALL: drift through it, or light it")


# --- drawing ---

const GREY := Color(0.36, 0.31, 0.33)
const SOOT := Color(0.055, 0.035, 0.05)
const ALIGHT := Color(1.0, 0.5, 0.1)

func draw(time_s: float, ctx: BiomeContext) -> void:
	for segment in segments:
		if not SimMath.in_view(segment.x, segment.z, segment.radius + 2.0):
			continue
		var size := 1.0
		var color := SOOT
		var glow := 1.0
		match segment.state:
			SETTLING:
				var t := 1.0 - segment.timer / SETTLE_SECONDS
				size = lerpf(0.35, 1.0, sqrt(SimMath.saturate(t)))
				color = GREY.lerp(SOOT, t * t)
				glow = t
			FADING:
				size = SimMath.saturate(segment.timer / FADE_SECONDS)
				glow = size * size
			BURNING:
				var t := SimMath.saturate(segment.timer / BURN_SECONDS)
				size = lerpf(1.25, 1.0, t)
				color = ALIGHT.lerp(Color(1.0, 0.85, 0.5), t)
				glow = 3.0
		size *= 0.45 + 0.55 * SimMath.saturate(segment.body)
		var y := ctx.ground(segment.x, segment.z)
		var breath := 0.75 + 0.25 * sin(time_s * 2.6 + segment.turn)
		_under.push(segment.x, y + 0.2, segment.z, 0.0, 0.0, 0.0, segment.radius * 1.35, 1.0, segment.radius * 1.35)
		_under.tint(Color(0.85, 0.07, 0.03) * (breath * glow))
		var scale := segment.radius / RADIUS
		for n in LUMPS:
			var a := segment.turn + TAU * float(n) / float(LUMPS)
			var out := (1.35 + 0.25 * sin(time_s * 1.7 + a)) * scale
			var bulk := (1.75 + 0.22 * sin(time_s * 2.3 + a * 2.0)) * scale * size
			var shade := 1.0 + 0.7 * float(n)
			_lumps.push(segment.x + sin(a) * out, y + 0.12, segment.z + cos(a) * out, segment.turn * 2.0 + float(n) + time_s * 0.7, 0.0, 0.0, bulk, bulk * 0.8, bulk)
			_lumps.tint(Color(color.r * shade, color.g * shade, color.b * shade) if segment.state != BURNING else color)
	for wreck in _wrecks:
		# Whatever is in there is winding itself up.
		var near := 1.0 - SimMath.saturate(wreck.left / WHINE_SECONDS)
		var pulse := 0.6 + 0.4 * sin(time_s * lerpf(10.0, 34.0, near))
		lights.glow(wreck.x, ctx.ground(wreck.x, wreck.z) + 1.8, wreck.z, Color(1.0, 0.85, 0.7) * (0.6 + near) * pulse, 3.0 + 2.0 * near)
	for e in _risen:
		if e.life == EnemySystem.LIFE_ACTIVE:
			lights.glow(e.x, ctx.ground(e.x, e.z) + 1.0, e.z, Color(0.75, 0.72, 0.8) * 0.4, 3.2)
