class_name Rockfall
extends BiomeHazard

# Rock from the roof: the Subterranean zone's falls, and anything else's that
# wants them (Hell's echo). Add one to Biome.hazards and call fall(), or one of
# the patterns, from the biome's own clock. It owns the warnings, the impacts,
# the rubble a fall leaves and the boulders a roof fall leaves, and nothing
# about when rock falls: that is the caller's.
#
# Every fall is told the same way: a black shadow growing on the floor inside a
# white ring, with a second ring closing on it, dust streaming down, and a rock
# that drops in the last third of a second. White ring over a black disc means
# rock, here and nowhere else in the game.
#
# A biome with walls sets the callables below, so that rock lands on floor and
# never boxes the car in. Left unset, everywhere is open ground.

const SMALL_RADIUS := 3.2
const BIG_RADIUS := 7.0
const SMALL_WARNING := 1.6
const BIG_WARNING := 2.6
const SMALL_DAMAGE := 14.0
const BIG_DAMAGE := 34.0
const SMALL_SHOVE := 8.0
const BIG_SHOVE := 12.0
const RAIDER_FACTOR := 5.0 # a raider takes this many times what the car does, times the clock's health scale
const CAR_PAD := 1.1
const LANE := 8.0 # metres kept clear between two falls that are not one pattern

const RUBBLE_RADIUS := 2.4
const RUBBLE_SECONDS := 90.0
const RUBBLE_SLOWS := 0.7 # the share of its speed the car keeps
const RUBBLE_BREAKS_AT := 4.0
const RUBBLE_CRASHES_BIKES_AT := 9.0
const MAX_RUBBLE := 24
const BOULDER_RADIUS := 3.5
const BOULDER_HP := 120.0
const MAX_BOULDERS := 40
const BOULDER_KEEP_NEAR := 200.0
const RAM_SPEED := 8.0
const RAM_DAMAGE_PER_SPEED := 4.0

const RING_COLOR := Color(0.95, 0.95, 1.0)
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.78)
const STONE := Color(0.33, 0.32, 0.37)
const STONE_DARK := Color(0.2, 0.19, 0.24)
const ORE := Color(0.35, 0.95, 0.88)

# --- what the biome sets ---

var tag := "rockfall" # what the car's damage is booked under
var max_warnings := 16
# (x, z) -> metres to the nearest wall, negative inside rock.
var clearance := Callable()
# (x, z) -> bool: true where no rock may land (a steel roof, the start, a gate).
var sheltered := Callable()
# (x, z, radius) -> bool, or a Vector2: whether a boulder may be left there,
# or where beside it one may. Refused, it is rubble.
var boulder_fits := Callable()
# Enemy id -> multiplier on what rock does to it. 0 is immune.
var rock_scale := {}
# Enemy ids that clear rubble they cross, and ids that break boulders they touch.
var eats_rubble := {}
var crushes := {}
# (fall: Fall, ctx) after one has landed, hurt what it hurts and left what it leaves.
var landed := Callable()

var last_hurt_car := -100.0 # ctx.time when rock last hurt the car
var falls: Array[Fall] = []
var rubble: Array[Rubble] = []
var boulders: Array[Boulder] = []

var _discs: SimMath.InstanceBatch
var _rings: SimMath.InstanceBatch
var _rocks: SimMath.InstanceBatch
var _rubble_batch: SimMath.InstanceBatch
var _boulder_batch: SimMath.InstanceBatch
var _scan := 0
var _victims: Array[EnemySystem.Enemy] = []


class Fall:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var radius := SMALL_RADIUS
	var warning := SMALL_WARNING
	var left := SMALL_WARNING
	var wait := 0.0 # seconds before the warning starts
	var big := false
	var by_player := false
	var damage := SMALL_DAMAGE
	var shove := SMALL_SHOVE
	var leaves := true
	var dust := 0.0
	var turn := 0.0


class Rubble:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var life := RUBBLE_SECONDS
	var turn := 0.0


class Boulder:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var hp := BOULDER_HP
	var collider := -1
	var turn := 0.0
	var size := 1.0


# --- asking for rock ---

# One fall at (x, z): a rockfall, or with `big` a roof fall. Options:
#   "radius", "warning", "damage", "shove"  in place of the size's own
#   "wait"       seconds before its warning starts
#   "by_player"  the player brought it down
#   "forced"     part of a pattern: not refused for being near another fall
#   "leaves"     false to leave no rubble or boulder
# Null when it was refused: sheltered ground, solid rock, too many warnings
# already, or (unless forced) too close to another to leave a lane between.
func fall(x: float, z: float, big: bool = false, options: Dictionary = {}) -> Fall:
	var forced := bool(options.get("forced", false))
	if falls.size() >= max_warnings + (8 if forced else 0):
		return null
	var radius := float(options.get("radius", BIG_RADIUS if big else SMALL_RADIUS))
	if sheltered.is_valid() and sheltered.call(x, z):
		return null
	if clearance.is_valid() and float(clearance.call(x, z)) < 1.0:
		return null
	if not forced:
		for other in falls:
			var reach := radius + other.radius + LANE
			if (other.x - x) * (other.x - x) + (other.z - z) * (other.z - z) < reach * reach:
				return null
	var f := Fall.new()
	f.x = x
	f.z = z
	f.y = DesertTerrain.ground_height(x, z)
	f.radius = radius
	f.big = big
	f.warning = float(options.get("warning", BIG_WARNING if big else SMALL_WARNING))
	f.left = f.warning
	f.wait = float(options.get("wait", 0.0))
	f.damage = float(options.get("damage", BIG_DAMAGE if big else SMALL_DAMAGE))
	f.shove = float(options.get("shove", BIG_SHOVE if big else SMALL_SHOVE))
	f.by_player = bool(options.get("by_player", false))
	f.leaves = bool(options.get("leaves", true))
	f.turn = randf() * TAU
	falls.append(f)
	return f


# Five rockfalls in a line along `heading`, 9 m apart, the first `lead` metres
# on from (x, z), landing a quarter of a second apart.
func stitch(x: float, z: float, heading: float, lead: float = 14.0, warning: float = SMALL_WARNING) -> int:
	var made := 0
	for i in 5:
		var along := lead + 9.0 * float(i)
		if fall(x + sin(heading) * along, z + cos(heading) * along, false, {"forced": true, "warning": warning + 0.25 * float(i)}) != null:
			made += 1
	return made


# A line of rockfalls across `heading` through (x, z), from `from` to `to`
# metres to its right, landing together, with a gap LANE wide around `gap`.
func curtain(x: float, z: float, heading: float, from: float, to: float, gap: float, warning: float = SMALL_WARNING) -> int:
	var made := 0
	var across := from + SMALL_RADIUS
	while across <= to - SMALL_RADIUS + 0.1:
		if absf(across - gap) >= LANE * 0.5 + SMALL_RADIUS:
			if fall(x + cos(heading) * across, z - sin(heading) * across, false, {"forced": true, "warning": warning}) != null:
				made += 1
		across += SMALL_RADIUS * 2.0 + 0.4
	return made


# Up to `count` rockfalls on open floor within `reach` of a point, none
# nearer than `keep_off` to it.
func scatter(x: float, z: float, count: int, reach: float = 45.0, keep_off: float = 8.0) -> int:
	var made := 0
	for _try in count * 5:
		if made >= count:
			break
		var angle := randf() * TAU
		var out := randf_range(keep_off, reach)
		var px := x + sin(angle) * out
		var pz := z + cos(angle) * out
		if clearance.is_valid() and float(clearance.call(px, pz)) < SMALL_RADIUS:
			continue
		if fall(px, pz) != null:
			made += 1
	return made


# Six rockfalls `out` metres around a point, turned by `turn`, then (with
# `closes`) a roof fall on the middle 0.9 s later. Leave through a gap.
func ring(x: float, z: float, out: float = 14.0, turn: float = 0.0, closes: bool = true, count: int = 6, warning: float = SMALL_WARNING) -> int:
	var made := 0
	for i in count:
		var angle := turn + TAU * float(i) / float(count)
		if fall(x + sin(angle) * out, z + cos(angle) * out, false, {"forced": true, "warning": warning}) != null:
			made += 1
	if closes:
		fall(x, z, true, {"forced": true, "warning": warning + 0.9, "radius": minf(BIG_RADIUS, out - SMALL_RADIUS - 2.0)})
	return made


# A patch of rubble, as a rockfall leaves.
func add_rubble(x: float, z: float) -> void:
	if clearance.is_valid() and float(clearance.call(x, z)) < 0.5:
		return
	if rubble.size() >= MAX_RUBBLE:
		rubble.pop_front()
	var patch := Rubble.new()
	patch.x = x
	patch.z = z
	patch.y = DesertTerrain.ground_height(x, z)
	patch.turn = randf() * TAU
	rubble.append(patch)


# A boulder, as a roof fall leaves; rubble where one may not stand. True when
# it is a boulder.
func add_boulder(x: float, z: float, ctx: BiomeContext) -> bool:
	var fits := true
	if boulder_fits.is_valid():
		var answer: Variant = boulder_fits.call(x, z, BOULDER_RADIUS)
		if answer is Vector2:
			x = answer.x
			z = answer.y
		else:
			fits = bool(answer)
	elif clearance.is_valid():
		fits = float(clearance.call(x, z)) > BOULDER_RADIUS + 9.0
	if fits:
		for other in boulders:
			if (other.x - x) * (other.x - x) + (other.z - z) * (other.z - z) < 81.0:
				fits = false
				break
	if not fits:
		add_rubble(x, z)
		return false
	if boulders.size() >= MAX_BOULDERS:
		_drop_a_boulder(ctx)
	var b := Boulder.new()
	b.x = x
	b.z = z
	b.y = DesertTerrain.ground_height(x, z)
	b.turn = randf() * TAU
	b.size = randf_range(0.92, 1.08)
	b.collider = ctx.world.add_collider(x, z, BOULDER_RADIUS, true)
	boulders.append(b)
	return true


func break_boulder(b: Boulder, ctx: BiomeContext) -> void:
	if not boulders.has(b):
		return
	boulders.erase(b)
	ctx.world.remove_collider(b.collider)
	for i in 3:
		var angle := b.turn + TAU * float(i) / 3.0
		add_rubble(b.x + sin(angle) * 1.6, b.z + cos(angle) * 1.6)
	ctx.dust(b.x, b.z, 2.5, 8, 3.0)
	if ctx.in_view(b.x, b.z):
		ctx.audio.thud(0.7 * ctx.loudness(b.x, b.z))


# An explosion breaks boulders it reaches. Call it from Biome.on_blast().
func on_blast(x: float, z: float, radius: float, damage: float, ctx: BiomeContext) -> void:
	for i in range(boulders.size() - 1, -1, -1):
		var b := boulders[i]
		var reach := radius + BOULDER_RADIUS
		if (b.x - x) * (b.x - x) + (b.z - z) * (b.z - z) > reach * reach:
			continue
		b.hp -= damage
		if b.hp <= 0.0:
			break_boulder(b, ctx)
	for i in range(rubble.size() - 1, -1, -1):
		var patch := rubble[i]
		if (patch.x - x) * (patch.x - x) + (patch.z - z) * (patch.z - z) < radius * radius:
			rubble.remove_at(i)


# True while any fall, warned or about to be, covers a point.
func threatens(x: float, z: float, pad: float = 0.0) -> bool:
	for f in falls:
		var reach := f.radius + pad
		if (f.x - x) * (f.x - x) + (f.z - z) * (f.z - z) < reach * reach:
			return true
	return false


func clear(ctx: BiomeContext) -> void:
	for b in boulders:
		ctx.world.remove_collider(b.collider)
	boulders.clear()
	rubble.clear()
	falls.clear()
	last_hurt_car = -100.0


# --- the hazard ---

func build(_ctx: BiomeContext) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 28
	disc.rings = 1
	_discs = _ground_batch(disc, 32, 18, "RockShadows")
	var torus := TorusMesh.new()
	torus.inner_radius = 0.955
	torus.outer_radius = 1.045
	torus.rings = 36
	torus.ring_segments = 5
	_rings = _ground_batch(torus, 64 + MAX_BOULDERS, 21, "RockRings")

	var rock := ModelKit.new()
	rock.blob(1.0, Vector3(0.0, 0.0, 0.0), STONE, Vector3(1.0, 0.8, 0.95), 0.32, 7, 1)
	_rocks = add_batch(rock.build(), 32)
	var heap := ModelKit.new()
	heap.blob(0.75, Vector3(0.2, 0.3, 0.1), STONE, Vector3(1.3, 0.6, 1.1), 0.3, 3, 1)
	heap.blob(0.5, Vector3(-1.1, 0.2, 0.6), STONE_DARK, Vector3(1.1, 0.6, 1.0), 0.3, 5, 1)
	heap.blob(0.45, Vector3(0.9, 0.2, -1.0), STONE_DARK, Vector3(1.0, 0.6, 1.2), 0.3, 9, 1)
	heap.blob(0.36, Vector3(-0.5, 0.15, -1.3), STONE, Vector3(1.0, 0.6, 1.0), 0.3, 11, 1)
	heap.blob(0.3, Vector3(1.5, 0.12, 0.9), STONE, Vector3(1.0, 0.6, 1.0), 0.3, 13, 1)
	heap.blob(0.26, Vector3(-1.6, 0.1, -0.4), STONE_DARK, Vector3(1.0, 0.6, 1.0), 0.3, 15, 1)
	_rubble_batch = add_batch(heap.build(), MAX_RUBBLE)
	var boulder := ModelKit.new()
	boulder.blob(3.3, Vector3(0.0, 1.5, 0.0), STONE, Vector3(1.0, 0.82, 0.96), 0.24, 21, 2)
	boulder.blob(1.5, Vector3(2.1, 0.7, 1.3), STONE_DARK, Vector3(1.0, 0.8, 1.0), 0.28, 23, 1)
	boulder.blob(1.2, Vector3(-2.2, 0.5, -1.4), STONE_DARK, Vector3(1.0, 0.8, 1.0), 0.28, 25, 1)
	_boulder_batch = add_batch(boulder.build(), MAX_BOULDERS)


# A batch drawn flat on the floor over everything, unshaded, in the colour
# each instance is given: it shows the same in a blackout.
func _ground_batch(mesh: Mesh, most: int, priority: int, batch_name: String) -> SimMath.InstanceBatch:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.render_priority = priority
	mat.disable_fog = true
	var batch := SimMath.InstanceBatch.new(_stage, mesh, mat, most, true, false, batch_name)
	_batches.append(batch)
	return batch


func enter(ctx: BiomeContext) -> void:
	clear(ctx)


func exit(ctx: BiomeContext) -> void:
	clear(ctx)


func update(dt: float, ctx: BiomeContext) -> void:
	for i in range(falls.size() - 1, -1, -1):
		var f := falls[i]
		if f.wait > 0.0:
			f.wait -= dt
			if f.wait > 0.0:
				continue
			_crack(f, ctx)
		elif f.left == f.warning:
			_crack(f, ctx)
		f.left -= dt
		f.dust -= dt
		if f.dust <= 0.0:
			f.dust = 0.16
			ctx.dust(f.x, f.z, f.radius * 0.6, 1, 0.6)
		if f.left <= 0.0:
			falls.remove_at(i)
			_land(f, ctx)
	_update_rubble(dt, ctx)
	_update_boulders(ctx)
	_scan_raiders(ctx)


func _crack(f: Fall, ctx: BiomeContext) -> void:
	if ctx.in_view(f.x, f.z, 12.0):
		ctx.audio.crunch(0.32 if f.big else 0.2, ctx.loudness(f.x, f.z))


func _land(f: Fall, ctx: BiomeContext) -> void:
	var car := ctx.car
	var dx := car.x - f.x
	var dz := car.z - f.z
	var away := sqrt(dx * dx + dz * dz)
	if ctx.in_view(f.x, f.z, f.radius + 6.0):
		ctx.dust(f.x, f.z, f.radius * 0.7, 10 if f.big else 5, 4.0 if f.big else 3.0)
		ctx.gibs.sparks(f.x, f.y + 0.6, f.z, 10 if f.big else 5, 11.0, 0.0, 0.0)
	var near := SimMath.saturate(1.0 - away / 90.0)
	if near > 0.04:
		ctx.shake((0.6 if f.big else 0.3) * near)
		ctx.audio.thud((1.0 if f.big else 0.6) * near)
	if away < f.radius + CAR_PAD:
		if ctx.hurt_car(f.damage, tag, f.x, f.z, true, f.big):
			last_hurt_car = ctx.time
		if away > 0.05:
			ctx.shove_car(dx, dz, f.shove)
		else:
			ctx.shove_car(sin(car.heading), cos(car.heading), f.shove)
	# Raiders: collected first, since hurting one may change the list.
	_victims.clear()
	for e in ctx.enemies.active:
		var reach := f.radius + e.spec.radius * 0.5
		if (e.x - f.x) * (e.x - f.x) + (e.z - f.z) * (e.z - f.z) < reach * reach:
			_victims.append(e)
	var hits := f.damage * RAIDER_FACTOR * ctx.hp_scale
	for e in _victims:
		var scale := float(rock_scale.get(e.spec.id, 1.0))
		if scale > 0.0 and e.spec.driver == null:
			ctx.hurt_enemy(e, hits * scale)
	_victims.clear()
	for i in range(rubble.size() - 1, -1, -1):
		if (rubble[i].x - f.x) * (rubble[i].x - f.x) + (rubble[i].z - f.z) * (rubble[i].z - f.z) < f.radius * f.radius:
			rubble.remove_at(i)
	if f.leaves:
		if f.big:
			add_boulder(f.x, f.z, ctx)
			for i in 4:
				var angle := f.turn + TAU * float(i) / 4.0
				add_rubble(f.x + sin(angle) * (f.radius * 0.72), f.z + cos(angle) * (f.radius * 0.72))
		else:
			add_rubble(f.x, f.z)
	if landed.is_valid():
		landed.call(f, ctx)


func _update_rubble(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var speed_sq := car.vx * car.vx + car.vz * car.vz
	var reach := (RUBBLE_RADIUS + 0.9) * (RUBBLE_RADIUS + 0.9)
	for i in range(rubble.size() - 1, -1, -1):
		var patch := rubble[i]
		patch.life -= dt
		if patch.life <= 0.0:
			rubble.remove_at(i)
			continue
		if (patch.x - car.x) * (patch.x - car.x) + (patch.z - car.z) * (patch.z - car.z) > reach:
			continue
		if speed_sq < RUBBLE_BREAKS_AT * RUBBLE_BREAKS_AT:
			continue
		rubble.remove_at(i)
		car.vx *= RUBBLE_SLOWS
		car.vz *= RUBBLE_SLOWS
		ctx.dust(patch.x, patch.z, 1.6, 5, 2.4)
		ctx.gibs.sparks(patch.x, patch.y + 0.4, patch.z, 5, 9.0, car.vx * 0.5, car.vz * 0.5)
		ctx.shake(0.18)
		ctx.audio.crunch(0.35, 1.0)


# The car rams boulders: speed into one breaks it down. (The wall it also is
# has already cost the car what a wall costs.)
func _update_boulders(ctx: BiomeContext) -> void:
	var car := ctx.car
	var speed := sqrt(car.vx * car.vx + car.vz * car.vz)
	if speed < RAM_SPEED:
		return
	var reach := BOULDER_RADIUS + 3.0
	for i in range(boulders.size() - 1, -1, -1):
		var b := boulders[i]
		var dx := b.x - car.x
		var dz := b.z - car.z
		var away_sq := dx * dx + dz * dz
		if away_sq > reach * reach:
			continue
		var closing := (car.vx * dx + car.vz * dz) / maxf(0.1, sqrt(away_sq))
		if closing < RAM_SPEED:
			continue
		b.hp -= closing * RAM_DAMAGE_PER_SPEED
		if b.hp <= 0.0:
			break_boulder(b, ctx)


# A sixth of the raiders a frame are looked at against the rubble and the
# boulders: bikes crash on rubble, grubs eat it, a crusher clears both.
func _scan_raiders(ctx: BiomeContext) -> void:
	_scan = (_scan + 1) % 6
	if rubble.is_empty() and (boulders.is_empty() or crushes.is_empty()):
		return
	var active := ctx.enemies.active
	var i := _scan
	while i < active.size():
		var e := active[i]
		i += 6
		var id: String = e.spec.id
		var eats := eats_rubble.has(id)
		var breaks := crushes.has(id)
		if not eats and not breaks and e.spec.kind != "bike":
			continue
		var reach := RUBBLE_RADIUS + e.spec.radius
		for r in range(rubble.size() - 1, -1, -1):
			var patch := rubble[r]
			if (patch.x - e.x) * (patch.x - e.x) + (patch.z - e.z) * (patch.z - e.z) > reach * reach:
				continue
			if eats or breaks:
				rubble.remove_at(r)
			elif e.vx * e.vx + e.vz * e.vz > RUBBLE_CRASHES_BIKES_AT * RUBBLE_CRASHES_BIKES_AT:
				rubble.remove_at(r)
				ctx.dust(patch.x, patch.z, 1.2, 3, 2.0)
				ctx.hurt_enemy(e, e.hp + 1.0)
				break
		if breaks:
			var touch := BOULDER_RADIUS + e.spec.radius + 1.2
			for b_index in range(boulders.size() - 1, -1, -1):
				var b := boulders[b_index]
				if (b.x - e.x) * (b.x - e.x) + (b.z - e.z) * (b.z - e.z) < touch * touch:
					break_boulder(b, ctx)


# Over the cap: the oldest one far from the car goes, or else the oldest.
func _drop_a_boulder(ctx: BiomeContext) -> void:
	var pick := 0
	for i in boulders.size():
		if ctx.distance_to_car(boulders[i].x, boulders[i].z) > BOULDER_KEEP_NEAR:
			pick = i
			break
	ctx.world.remove_collider(boulders[pick].collider)
	boulders.remove_at(pick)


func draw(time_s: float, _ctx: BiomeContext) -> void:
	for f in falls:
		if f.wait > 0.0 or not SimMath.in_view(f.x, f.z, f.radius + 4.0):
			continue
		var u := SimMath.saturate(f.left / f.warning)
		var y := f.y + 0.3
		_discs.push(f.x, y, f.z, 0.0, 0.0, 0.0, f.radius * lerpf(1.0, 0.3, u), 1.0, f.radius * lerpf(1.0, 0.3, u))
		_discs.tint(SHADOW_COLOR)
		_rings.push(f.x, y, f.z, 0.0, 0.0, 0.0, f.radius, 0.5, f.radius)
		_rings.tint(Color(RING_COLOR.r, RING_COLOR.g, RING_COLOR.b, 0.75 + 0.25 * sin(time_s * 18.0)))
		var closing := f.radius * lerpf(1.0, 2.3, u)
		_rings.push(f.x, y, f.z, 0.0, 0.0, 0.0, closing, 0.5, closing)
		_rings.tint(Color(RING_COLOR.r, RING_COLOR.g, RING_COLOR.b, lerpf(0.95, 0.3, u)))
		# The rock itself, in the last third of a second.
		if f.left < 0.34:
			var size := f.radius * (0.62 if f.big else 0.5)
			_rocks.push(f.x, f.y + f.left * 60.0 + size * 0.5, f.z, f.turn + time_s * 3.0, f.turn, 0.0, size, size, size)
	for patch in rubble:
		if SimMath.in_view(patch.x, patch.z, 4.0):
			var fade := SimMath.saturate(patch.life / 2.0)
			_rubble_batch.push(patch.x, patch.y, patch.z, patch.turn, 0.0, 0.0, 1.0, fade, 1.0)
	for b in boulders:
		if SimMath.in_view(b.x, b.z, 6.0):
			_boulder_batch.push(b.x, b.y - 0.3, b.z, b.turn, 0.0, 0.0, b.size, b.size, b.size)
			# The ore seam at its foot, so that it reads in a blackout.
			_rings.push(b.x, b.y + 0.2, b.z, 0.0, 0.0, 0.0, BOULDER_RADIUS, 0.4, BOULDER_RADIUS)
			_rings.tint(Color(ORE.r, ORE.g, ORE.b, 0.55))
