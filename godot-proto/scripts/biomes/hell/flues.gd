class_name Flues
extends BiomeHazard

# Flues: iron grates flush in Hell's floor that throw a column of flame on
# every second stroke of the Beat. They take no side: they burn the car,
# raiders and Pall. Brief: design/biomes/hell.md, section 5.
#
#   COLD --the stroke before its own--> HEATING (dull red to white, the rim flashing for the last half second)
#        --its stroke, and its place in the row--> FIRING --> COLD
#
# Singles stand beside the Slag Road. A row lies across it and fires from one
# end to the other, the other way round each time: the safe crossing is
# behind the flame. In the Throat some rows are doubled, running opposite
# ways. Each hoard depot is ringed by four, in alternating pairs.
#
# The Terminus's rings are fired by the Prime Mover through fire_in().

const RADIUS := 2.6
const COLUMN := 2.8
const TALL := 9.0
const FIRE_SECONDS := 0.8
const SEAR_EVERY := 0.1 # seconds between looks for raiders in a column
const DAMAGE := 9.0
const BURN_SECONDS := 2.0
const BURN_DAMAGE := 3.0
const RAIDER_SHARE := 0.35
const BOSS_SHARE := 0.03
const FLASH_SECONDS := 0.5
const ROW_STEP := 0.35
const ROW_SPACING := 10.0
const REACH := 120.0
const ROWS_FROM := 3200.0
const ROW_EVERY := Vector2(600.0, 900.0)
const THROAT_ROW_EVERY := Vector2(300.0, 400.0)
const DOUBLE_GAP := 18.0
const SINGLE_EVERY := 130.0 # metres of path to each single
const SINGLE_OUT := Vector2(12.0, 55.0)
const DEPOT_OUT := 13.0

var lights: HellLights
var beat: HellBeat
var pall: Pall
var skips := 0 # strokes the grates miss (Shock smoke on the Prime Mover's bells)
var fired := 0 # for the tools
var hits := 0

var _flues: Array[Flue] = [] # by x
var _near: Array[Flue] = []
var _arena: Array[Flue] = []
var _look_again := 0.0
var _car_safe := 0.0
var _alight := 0.0
var _grates: SimMath.InstanceBatch
var _hot: SimMath.InstanceBatch
var _columns: SimMath.InstanceBatch
var _cores: SimMath.InstanceBatch


class Flue:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var row := -1 # -1 for a single
	var place := 0 # its place in the row, from one end
	var size := 1 # how many there are in it
	var flips := 1 # 1, or -1 for the second row of a double
	var odd := 0 # fires on strokes of (count / 2) % 2 == odd when `pairs`
	var pairs := false
	var wait := -1.0 # seconds until it fires; under 0, not called
	var warn := 1.0 # the warning it was given
	var firing := 0.0
	var burnt: Array[EnemySystem.Enemy] = []
	var burnt_car := false
	var sear := 0.0 # seconds until it next looks for raiders
	var checked := false # its ground has been looked at
	var blocked := false


# --- where they are ---

func enter(_ctx: BiomeContext) -> void:
	_lay()
	_near.clear()
	_arena.clear()
	_look_again = 0.0
	skips = 0
	_alight = 0.0


func exit(_ctx: BiomeContext) -> void:
	_near.clear()
	_arena.clear()
	_flues.clear()


func _lay() -> void:
	_flues.clear()
	var index := Route.BIOME_ORDER.find("hell")
	var from := Route.biome_along(index)
	var pit := HellTerminus.centre()
	var end := Route.path_locate(pit.x, pit.y).x - from - 420.0
	var rng := SimMath.SeededRng.new(Route.run_seed * 31 + 666)
	var at := ROWS_FROM
	var row := 0
	while at < end:
		var throat := SlagRoad.east_of(Route.path_at(from + at).x) > SlagRoad.WRECKING_END
		_row(from + at, row, 1, rng)
		if throat and row % 3 == 2:
			_row(from + at + DOUBLE_GAP, row, -1, rng)
		row += 1
		var every := THROAT_ROW_EVERY if throat else ROW_EVERY
		at += lerpf(every.x, every.y, rng.next())
	at = 260.0
	while at < end:
		var on := Route.path_at(from + at + rng.next() * SINGLE_EVERY * 0.6)
		var across := lerpf(SINGLE_OUT.x, SINGLE_OUT.y, rng.next()) * (1.0 if rng.next() < 0.5 else -1.0)
		_add(on.x + cos(on.z) * across, on.y - sin(on.z) * across)
		at += SINGLE_EVERY
	for depot in Route.depot_sites():
		if SlagRoad.east_of(depot.x) <= 0.0 or depot.z > 0.5:
			continue
		for n in 4:
			var a := PI * 0.25 + PI * 0.5 * float(n)
			var flue := _add(depot.x + sin(a) * DEPOT_OUT, depot.y + cos(a) * DEPOT_OUT)
			flue.pairs = true
			flue.odd = n % 2
	_flues.sort_custom(func(a: Flue, b: Flue) -> bool: return a.x < b.x)


func _row(along: float, row: int, flips: int, rng: SimMath.SeededRng) -> void:
	var on := Route.path_at(along)
	var count := 5 + int(rng.next() * 2.99)
	var askew := (rng.next() * 2.0 - 1.0) * deg_to_rad(20.0)
	var h := on.z + PI * 0.5 + askew
	for n in count:
		var out := (float(n) - float(count - 1) * 0.5) * ROW_SPACING
		var flue := _add(on.x + sin(h) * out, on.y + cos(h) * out)
		flue.row = row
		flue.place = n
		flue.size = count
		flue.flips = flips


func _add(x: float, z: float) -> Flue:
	var flue := Flue.new()
	flue.x = x
	flue.z = z
	_flues.append(flue)
	return flue


# The Terminus's rings: [[radius, how many], ...], as one list of Flues each.
func add_rings(centre: Vector2, rings: Array) -> Array:
	var out := []
	_arena.clear()
	for ring: Array in rings:
		var made: Array[Flue] = []
		for n in int(ring[1]):
			var a := TAU * (float(n) + 0.5) / float(ring[1])
			var flue := Flue.new()
			flue.x = centre.x + sin(a) * float(ring[0])
			flue.z = centre.y + cos(a) * float(ring[0])
			flue.checked = true
			made.append(flue)
			_arena.append(flue)
		out.append(made)
	return out


func drop_rings() -> void:
	_arena.clear()


# Calls one to fire in `seconds`, heating all that while.
func fire_in(flue: Flue, seconds: float) -> void:
	flue.wait = seconds
	flue.warn = maxf(0.3, seconds)


# Every Flue near the car, for the tools.
func near() -> Array[Flue]:
	return _near


# --- every frame ---

func build(_ctx: BiomeContext) -> void:
	var iron := Color(0.14, 0.11, 0.12)
	var kit := ModelKit.new()
	for n in 12:
		var a := TAU * float(n) / 12.0
		kit.box(Vector3(1.36, 0.34, 0.5), Vector3(sin(a) * RADIUS, 0.1, cos(a) * RADIUS), SlagRoad.OLD_BONE if n % 3 != 0 else SlagRoad.BONE_DARK, Vector3(0.0, a, 0.0))
	for n in 5:
		var across := (float(n) - 2.0) * 0.92
		kit.box(Vector3(0.34, 0.16, 2.0 * sqrt(maxf(0.1, 5.6 - across * across))), Vector3(across, 0.18, 0.0), iron)
	kit.box(Vector3(4.6, 0.12, 0.4), Vector3(0.0, 0.2, 0.0), iron)
	_grates = add_batch(kit.build(), 60)
	_grates.node.material_override = BiomeDirector.body_material
	kit = ModelKit.new()
	kit.cylinder(4.9, 4.9, 0.08, 20, Vector3(0.0, 0.08, 0.0), Color.WHITE)
	_hot = add_batch(kit.build(), 60, true, true)
	kit = ModelKit.new()
	kit.cylinder(5.2, 3.8, 1.0, 11, Vector3(0.0, 0.5, 0.0), Color.WHITE)
	var column := kit.build()
	_columns = add_batch(column, 48, true, true)
	_cores = add_batch(column, 48, true, true)


func update(dt: float, ctx: BiomeContext) -> void:
	_look_again -= dt
	if _look_again <= 0.0:
		_look_again = 0.4
		_find_near(ctx)
	_car_safe = maxf(0.0, _car_safe - dt)
	if _alight > 0.0:
		_alight -= dt
		ctx.burn_car(BURN_DAMAGE * dt, "flue_burn")
	if beat.struck and beat.count % 2 == 1 and beat.stopped < 0.0:
		_call_next(ctx)
	for flue in _near:
		_run(flue, dt, ctx)
	for flue in _arena:
		_run(flue, dt, ctx)


# An odd stroke: everything near heats for the next one, which is its own.
func _call_next(ctx: BiomeContext) -> void:
	if skips > 0:
		skips -= 1
		return
	var left := beat.until(beat.count + 1, ctx)
	var turn := (beat.count + 1) / 2
	var hissed := false
	for flue in _near:
		if flue.pairs and turn % 2 != flue.odd:
			continue
		var late := 0.0
		if flue.row >= 0:
			var backward := (turn % 2 == 0) != (flue.flips < 0)
			late = ROW_STEP * float(flue.size - 1 - flue.place if backward else flue.place)
		fire_in(flue, left + late)
		if not hissed and ctx.distance_to_car(flue.x, flue.z) < 45.0:
			hissed = true
			ctx.audio.play(HellSounds.HISS, 0.4, clampf(1.6 / maxf(0.6, left), 0.35, 1.2))


func _find_near(ctx: BiomeContext) -> void:
	var kept: Array[Flue] = []
	for flue in _flues:
		if flue.x < ctx.car.x - REACH:
			continue
		if flue.x > ctx.car.x + REACH:
			break
		if absf(flue.z - ctx.car.z) > REACH:
			continue
		if not flue.checked:
			flue.checked = true
			flue.blocked = Lava.is_molten(flue.x, flue.z) or Route.near_outpost(flue.x, flue.z, 12.0) or not ctx.world.obstacles_near(flue.x, flue.z, RADIUS * 0.8).is_empty()
		if not flue.blocked:
			kept.append(flue)
	_near = kept


func _run(flue: Flue, dt: float, ctx: BiomeContext) -> void:
	if flue.firing > 0.0:
		flue.firing -= dt
		_burn(flue, ctx)
		flue.sear -= dt
		if flue.sear <= 0.0:
			flue.sear = SEAR_EVERY
			_sear(flue, ctx)
		return
	if flue.wait < 0.0:
		return
	flue.wait -= dt
	if flue.wait <= 0.0:
		flue.wait = -1.0
		flue.firing = FIRE_SECONDS
		flue.burnt.clear()
		flue.sear = 0.0
		flue.burnt_car = false
		fired += 1
		pall.light_at(flue.x, flue.z, COLUMN)
		var loud := ctx.loudness(flue.x, flue.z)
		if loud > 0.1:
			ctx.audio.play(HellSounds.ROAR, loud * 0.55, randf_range(0.8, 0.95))
		if ctx.distance_to_car(flue.x, flue.z) < 14.0:
			ctx.shake(0.25)


func _burn(flue: Flue, ctx: BiomeContext) -> void:
	if not flue.burnt_car and _car_safe <= 0.0 and ctx.distance_to_car(flue.x, flue.z) < COLUMN + 0.7:
		flue.burnt_car = true
		_car_safe = 0.5
		_alight = BURN_SECONDS
		hits += 1
		ctx.hurt_car(DAMAGE, "flue", flue.x, flue.z, false, true)
		if ctx.once("flue_banner"):
			ctx.banner("FLUES FIRE ON EVERY SECOND BEAT")


func _sear(flue: Flue, ctx: BiomeContext) -> void:
	for e in ctx.enemies.active:
		var dx := e.x - flue.x
		var dz := e.z - flue.z
		var reach := COLUMN + e.spec.radius * 0.6
		if absf(dx) > reach or absf(dz) > reach or dx * dx + dz * dz > reach * reach or flue.burnt.has(e):
			continue
		flue.burnt.append(e)
		if e.final_boss:
			continue
		var share := BOSS_SHARE if e.tier > 0 or e.spec.kind == "rig" else (2.0 if e.spec.fragile else RAIDER_SHARE)
		ctx.hurt_enemy(e, e.max_hp * share)
		ctx.enemies.ignite_enemy(e, 2.0)


# --- drawing ---

func draw_rolls_dice() -> bool:
	return true


func draw(time_s: float, ctx: BiomeContext) -> void:
	for flue in _near:
		_draw_one(flue, time_s, ctx)
	for flue in _arena:
		_draw_one(flue, time_s, ctx)


func _draw_one(flue: Flue, time_s: float, ctx: BiomeContext) -> void:
	if not SimMath.in_view(flue.x, flue.z, 6.0):
		return
	var y := ctx.ground(flue.x, flue.z)
	_grates.push(flue.x, y, flue.z, 0.0)
	var heat := 0.12
	if flue.wait >= 0.0:
		heat = lerpf(0.2, 1.0, 1.0 - SimMath.saturate(flue.wait / flue.warn))
	elif flue.firing > 0.0:
		heat = 1.0
	var color := Color(0.34, 0.03, 0.02).lerp(Color(1.0, 0.3, 0.05), SimMath.saturate(heat * 1.6))
	color = color.lerp(Color(1.0, 0.93, 0.72), SimMath.saturate(heat * 2.4 - 1.4))
	_hot.push(flue.x, y, flue.z)
	_hot.tint(color)
	lights.pool(flue.x, flue.z, 3.4 + 3.6 * heat, Color(1.0, 0.25, 0.06) * (0.12 + 0.75 * heat * heat))
	if flue.wait >= 0.0 and flue.wait < FLASH_SECONDS:
		ctx.mark(flue.x, flue.z, COLUMN, flue.wait / FLASH_SECONDS, Color(1.0, 0.9, 0.6) if fmod(flue.wait, 0.16) < 0.09 else Color(1.0, 0.3, 0.08))
	if flue.firing <= 0.0:
		return
	var t := 1.0 - flue.firing / FIRE_SECONDS
	var up := TALL * sin(minf(1.0, t * 2.6) * PI * 0.5) * (1.0 if t < 0.7 else (1.0 - t) / 0.3)
	var wide := (0.82 + 0.12 * sin(time_s * 46.0 + flue.x)) * (1.0 if t < 0.75 else (1.0 - t) / 0.25)
	_columns.push(flue.x, y, flue.z, time_s * 9.0, 0.0, 0.0, wide * 1.05, maxf(0.05, up), wide * 1.05)
	_columns.tint(Color(1.0, 0.36, 0.05))
	_cores.push(flue.x, y, flue.z, -time_s * 7.0, 0.0, 0.0, wide * 0.6, maxf(0.05, up * 1.08), wide * 0.6)
	_cores.tint(Color(1.0, 0.86, 0.45))
	lights.glow(flue.x, y + up * 0.5, flue.z, Color(1.0, 0.42, 0.1) * 0.9, 13.0 * wide)
	lights.pool(flue.x, flue.z, 11.0, Color(1.0, 0.36, 0.08) * 0.9)
	if randf() < 0.6:
		ctx.smoke.emit(SmokeSystem.PUFF_FIRE, flue.x + SimMath.rand_signed(1.6), y + up, flue.z + SimMath.rand_signed(1.6), SimMath.rand_signed(3.0), 7.0, SimMath.rand_signed(3.0), 1.0, 2.2, 0.5, 0.95, 2.6)
