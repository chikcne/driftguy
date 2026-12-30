class_name MineShift
extends BiomeHazard

# The Subterranean zone's clock, told by the mine: tremors that grow and close
# up, the lamp string browning out, failing and falling, the cave light that
# goes with it, and how much rock is coming down (Rockfall does the falling).
# It also keeps the pit props, whose breaking brings the roof down, the things
# that come out of walls and down boreholes, and the runaway carts a tremor
# sets going.
#
# Brief: design/biomes/subterranean.md, sections 2 and 5.

const LAMP_EVERY := 16.0
const LAMP_HEIGHT := 6.4
const LAMP_CORD := 5.0
const POOL_RADIUS := 7.0
const WARM := Color(1.0, 0.86, 0.55)
const AMBER := Color(1.0, 0.62, 0.25)
const EMERGENCY := Color(0.62, 0.78, 1.0)
const DEAD := Color(0.13, 0.13, 0.16)
const LAMP_WARM := 0
const LAMP_AMBER := 1
const LAMP_EMERGENCY := 2
const LAMP_DEAD := 3
const LAMP_FALLEN := 4

const FIRST_TREMOR := 80.0
const FIRST_SHOCK := 240.0
const MAINS_FAIL := 360.0
const BLACKOUT_SECONDS := 3.0
const DUSK := 450.0
const BIG_ONE := 700.0
const MIDNIGHT := Biome.MIDNIGHT
const TREMOR_SECONDS: Array[float] = [0.0, 2.0, 4.0, 6.0, 8.0]
const TREMOR_SHAKE: Array[float] = [0.0, 0.15, 0.3, 0.5, 0.7]
const TREMOR_SWAY: Array[float] = [0.0, 0.17, 0.44, 0.7, 0.7]
const RUMBLE_LEAD := 0.8

const START_CLEAR := 150.0 # no rock this near the round's start
const GATE_CLEAR := 60.0 # nor this near an outpost
const PROP_FALL_RADIUS := 9.0
const PROP_FALL_WARNING := 1.5
const PROP_CHAIN := 14.0
const PROP_CHAIN_SECONDS := 0.4
const CART_FROM := 255.0
const CART_GAP := 70.0
const ALIVE_LIMIT := 96

static var props: Array[Prop] = []

var rock: Rockfall
var roof_rate := 1.0 # the Knocker raises it by eating pillars
var tremor := 0 # the size of the tremor running, 0 for none
var prefix := "subterranean_"

var _next_tremor := FIRST_TREMOR
var _tremors := 0
var _pending := 0
var _pending_in := 0.0
var _tremor_left := 0.0
var _sway_left := 0.0
var _sway := 0.0
var _patterns: Array[float] = [] # seconds until each pattern still owed
var _roof_falls: Array[float] = []
var _next_background := 0.0
var _last_carts := -1000.0
var _snaps: Array = [] # [Prop, seconds]
var _emerging: Array[Emerging] = []
var _felled := {} # lamp index -> true
var _dropping: Array = [] # [index, x, z, seconds]
var _wave_from := INF # where the last lamps began to die, as a u
var _prop_dust := 0.0

var _pool := 0.2
var _lamps: SimMath.InstanceBatch
var _pools: SimMath.InstanceBatch
var _shards: SimMath.InstanceBatch


class Prop:
	extends RefCounted
	var plant: World.Rooted
	var x := 0.0
	var z := 0.0
	var done := false
	var epoch := 0


class Emerging:
	extends RefCounted
	var kind := ""
	var x := 0.0
	var z := 0.0
	var wx := 0.0 # the wall face it breaks out of
	var wz := 0.0
	var left := 1.2
	var warning := 1.2
	var facing := 0.0
	var drop := false # down a borehole and not out of a wall
	var radius := 2.0


# A pit prop has been set down (Biome.lay_out_chunk). One that streams back in
# already broken is not counted again.
static func note_prop(plant: World.Rooted) -> void:
	for i in range(props.size() - 1, -1, -1):
		if props[i].epoch != MinePlan.epoch or props[i].plant.id == plant.id:
			props.remove_at(i)
	var prop := Prop.new()
	prop.epoch = MinePlan.epoch
	prop.plant = plant
	prop.x = plant.x
	prop.z = plant.z
	prop.done = plant.state == World.PLANT_UPROOTED
	props.append(prop)


func build(_ctx: BiomeContext) -> void:
	# A lamp hung by its cord from the unseen roof: the mesh's origin is the
	# top of the cord, so it swings from there.
	var kit := ModelKit.new()
	kit.box(Vector3(0.07, LAMP_CORD, 0.07), Vector3(0.0, -LAMP_CORD * 0.5, 0.0), Color(0.25, 0.25, 0.25))
	kit.cylinder(0.6, 2.0, 0.6, 8, Vector3(0.0, -LAMP_CORD - 0.1, 0.0), Color(0.3, 0.3, 0.3))
	kit.cylinder(1.5, 0.9, 0.4, 8, Vector3(0.0, -LAMP_CORD - 0.55, 0.0), Color(1.0, 1.0, 1.0))
	_lamps = add_batch(kit.build(), 64, true, true)
	var shard := ModelKit.new()
	shard.cylinder(0.3, 1.3, 0.3, 6, Vector3(0.0, 0.15, 0.0), Color(0.3, 0.3, 0.32), Vector3(0.5, 0.0, 0.2))
	_shards = add_batch(shard.build(), 48)

	# The pool of light on the floor: bright in the middle, nothing at the rim,
	# added to what is under it so that it also lights whatever drives through.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[float] = [0.0, 0.42, 0.74, 1.0]
	var glow: Array[float] = [1.0, 0.7, 0.26, 0.0]
	var sides := 24
	for ring in 3:
		for side in sides:
			var a0 := TAU * float(side) / float(sides)
			var a1 := TAU * float(side + 1) / float(sides)
			var inner := Color(glow[ring], glow[ring], glow[ring])
			var outer := Color(glow[ring + 1], glow[ring + 1], glow[ring + 1])
			var p00 := Vector3(cos(a0) * rings[ring], 0.0, sin(a0) * rings[ring])
			var p01 := Vector3(cos(a1) * rings[ring], 0.0, sin(a1) * rings[ring])
			var p10 := Vector3(cos(a0) * rings[ring + 1], 0.0, sin(a0) * rings[ring + 1])
			var p11 := Vector3(cos(a1) * rings[ring + 1], 0.0, sin(a1) * rings[ring + 1])
			for corner: Array in [[p00, inner], [p10, outer], [p11, outer], [p00, inner], [p11, outer], [p01, inner]]:
				st.set_color(corner[1])
				st.add_vertex(corner[0])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.render_priority = 4
	mat.disable_fog = true
	_pools = SimMath.InstanceBatch.new(_stage, st.commit(), mat, 72, true, false, "MineLampPools")
	_batches.append(_pools)


func enter(ctx: BiomeContext) -> void:
	MinePlan.ensure()
	roof_rate = 1.0
	tremor = 0
	_pending = 0
	_tremor_left = 0.0
	_sway_left = 0.0
	_tremors = 0
	_patterns.clear()
	_roof_falls.clear()
	_snaps.clear()
	_emerging.clear()
	_felled.clear()
	_dropping.clear()
	_wave_from = INF
	_last_carts = -1000.0
	_cart_runs.clear()
	_next_tremor = maxf(FIRST_TREMOR, ctx.time + 8.0)
	_next_background = ctx.time + 5.0


func exit(ctx: BiomeContext) -> void:
	ctx.main._look.clear_cave_light()
	_emerging.clear()
	tremor = 0


# --- the clock ---

# Seconds between tremors at a time of the round.
static func tremor_every(t: float) -> float:
	if t < FIRST_SHOCK:
		return 75.0
	if t < MAINS_FAIL:
		return 60.0
	if t < DUSK:
		return 45.0
	if t < BIG_ONE:
		return lerpf(40.0, 25.0, (t - DUSK) / (BIG_ONE - DUSK))
	if t < MIDNIGHT:
		return 25.0
	return 20.0


# Seconds between background falls, or 0 for none.
static func background_every(t: float) -> float:
	if t < FIRST_SHOCK:
		return 0.0
	if t < MAINS_FAIL:
		return 20.0
	if t < DUSK:
		return 12.0
	if t < BIG_ONE:
		return lerpf(10.0, 5.0, (t - DUSK) / (BIG_ONE - DUSK))
	if t < MIDNIGHT:
		return 3.0
	return 2.0


# The share of the cave's light at a time of the round.
static func cave_light(t: float) -> float:
	if t < FIRST_SHOCK:
		return 1.0
	if t < MAINS_FAIL:
		return lerpf(1.0, 0.7, (t - FIRST_SHOCK) / (MAINS_FAIL - FIRST_SHOCK))
	if t < MAINS_FAIL + BLACKOUT_SECONDS:
		return 0.25
	if t < DUSK:
		return lerpf(0.5, 0.45, (t - MAINS_FAIL) / (DUSK - MAINS_FAIL))
	if t < BIG_ONE:
		return 0.45
	if t < MIDNIGHT:
		return lerpf(0.45, 0.25, (t - BIG_ONE) / (MIDNIGHT - BIG_ONE))
	return 0.25


func show_clock(ctx: BiomeContext) -> void:
	var flicker := 1.0
	if _tremor_left > 0.0:
		flicker = 1.0 - 0.06 * float(tremor) * absf(sin(ctx.time * 23.0))
	ctx.main._look.set_cave_light(cave_light(ctx.time), flicker)


func update(dt: float, ctx: BiomeContext) -> void:
	MinePlan.ensure()
	var t := ctx.time
	_scripted(t, ctx)
	if t >= _next_tremor and _pending == 0 and _tremor_left <= 0.0:
		_tremors += 1
		var size := 1
		if t >= MIDNIGHT or t >= BIG_ONE:
			size = 3
		elif t >= DUSK:
			size = 3 if _tremors % 3 == 0 else 2
		elif t >= FIRST_SHOCK:
			size = 2
		start_tremor(size, ctx)
	if _pending > 0:
		_pending_in -= dt
		if _pending_in <= 0.0:
			_begin(_pending, ctx)
			_pending = 0
	if _tremor_left > 0.0:
		_tremor_left -= dt
		var swell := sin(PI * SimMath.saturate(_tremor_left / TREMOR_SECONDS[tremor]))
		ctx.shake(TREMOR_SHAKE[tremor] * (0.45 + 0.55 * swell))
		if _tremor_left <= 0.0:
			tremor = 0
	_sway_left = maxf(0.0, _sway_left - dt)
	for i in range(_patterns.size() - 1, -1, -1):
		_patterns[i] -= dt
		if _patterns[i] <= 0.0:
			_patterns.remove_at(i)
			_pattern(ctx, tremor >= 3)
	for i in range(_roof_falls.size() - 1, -1, -1):
		_roof_falls[i] -= dt
		if _roof_falls[i] <= 0.0:
			_roof_falls.remove_at(i)
			_roof_fall(ctx)
	_background(t, ctx)
	_update_props(dt, ctx)
	_update_emerging(dt, ctx)
	update_carts(dt, ctx)
	for i in range(_dropping.size() - 1, -1, -1):
		_dropping[i][3] -= dt
		if _dropping[i][3] <= 0.0:
			var drop: Array = _dropping[i]
			_dropping.remove_at(i)
			ctx.gibs.sparks(drop[1], ctx.ground(drop[1], drop[2]) + 0.4, drop[2], 9, 9.0, 0.0, 0.0)
			if ctx.in_view(drop[1], drop[2]):
				ctx.audio.crunch(0.15, ctx.loudness(drop[1], drop[2]))


# The scripted ones. Each happens in the two seconds after its time, so that a
# round joined later does not replay it.
func _scripted(t: float, ctx: BiomeContext) -> void:
	if t >= FIRST_TREMOR and t < FIRST_TREMOR + 2.0 and ctx.once("mine_lesson"):
		start_tremor(1, ctx)
		var ahead := _ahead(ctx, 30.0)
		rock.fall(ahead.x, ahead.y, false, {"forced": true, "wait": RUMBLE_LEAD + 0.4})
	if t >= FIRST_SHOCK and t < FIRST_SHOCK + 2.0 and ctx.once("mine_first_shock"):
		start_tremor(3, ctx)
		ctx.banner("THE FANS HAVE STOPPED")
	if t >= MAINS_FAIL and t < MAINS_FAIL + 2.0 and ctx.once("mine_mains_fail"):
		start_tremor(3, ctx)
		ctx.audio.explosion(0.5, 0.7)
		ctx.banner("MAINS FAIL")
	if t >= BIG_ONE and t < BIG_ONE + 2.0 and ctx.once("mine_big_one"):
		start_tremor(4, ctx)
		_wave_from = MinePlan.locate(ctx.car.x, ctx.car.z).x - 420.0
		ctx.banner("THE BIG ONE")
	if t >= MIDNIGHT and t < MIDNIGHT + 2.0 and ctx.once("mine_midnight"):
		start_tremor(4, ctx)
	if t >= BIG_ONE and is_inf(_wave_from):
		# Joined after the big one: the wave has long since passed.
		_wave_from = -INF


# A tremor of a size from 1 (a settle) to 4 (the big one): heard first, then
# felt, then it brings the rock its size owes.
func start_tremor(size: int, ctx: BiomeContext) -> void:
	_pending = clampi(size, 1, 4)
	_pending_in = RUMBLE_LEAD
	_next_tremor = ctx.time + tremor_every(ctx.time)
	ctx.audio.monster_rumble(0.45 + 0.18 * float(size))


func _begin(size: int, ctx: BiomeContext) -> void:
	tremor = size
	_tremor_left = TREMOR_SECONDS[size]
	_sway_left = TREMOR_SECONDS[size] + 3.0
	_sway = TREMOR_SWAY[size]
	var length := TREMOR_SECONDS[size]
	match size:
		1:
			if randf() < 0.6 and ctx.time > FIRST_TREMOR + 10.0:
				rock.scatter(ctx.car.x, ctx.car.z, 1, 45.0, 14.0)
		2:
			_patterns.append(randf_range(0.2, length * 0.5))
			_fell_lamps(randi_range(1, 2), ctx)
		3:
			_patterns.append(randf_range(0.2, 1.2))
			_patterns.append(randf_range(2.4, length - 1.0))
			_roof_falls.append(randf_range(1.0, length - 1.5))
			_fell_lamps(randi_range(3, 5), ctx)
			_snap_props(0.25, ctx)
		4:
			_patterns.append(randf_range(0.2, 1.0))
			_patterns.append(randf_range(2.6, 3.6))
			_patterns.append(randf_range(5.2, length - 1.0))
			_roof_falls.append(randf_range(1.0, 3.0))
			_roof_falls.append(randf_range(4.0, length - 1.0))
			_fell_lamps(randi_range(6, 8), ctx)
			_snap_props(0.5, ctx)
	if size >= 2:
		_runaway_carts(ctx)


# --- where rock lands ---

# A point `metres` on from the car along the gallery it is in.
func _ahead(ctx: BiomeContext, metres: float) -> Vector2:
	var heading := _gallery_heading(ctx)
	return Vector2(ctx.car.x + sin(heading) * metres, ctx.car.z + cos(heading) * metres)


# The way the gallery the car is in runs, turned to the way the car is going.
func _gallery_heading(ctx: BiomeContext) -> float:
	var car := ctx.car
	var heading := Route.travel_heading_at(car.x, car.z)
	if MinePlan.in_workings(car.x, car.z):
		heading = MinePlan.point(MinePlan.last_u).z
	if car.vx * sin(heading) + car.vz * cos(heading) < -4.0:
		heading += PI
	return heading


func _pattern(ctx: BiomeContext, allow_ring: bool) -> void:
	var car := ctx.car
	var heading := _gallery_heading(ctx)
	var roll := randf()
	if allow_ring and roll < 0.3:
		rock.ring(car.x + car.vx * 0.7, car.z + car.vz * 0.7, 14.0, randf() * TAU)
	elif roll < 0.55:
		rock.stitch(car.x, car.z, heading)
	elif roll < 0.8:
		if not _curtain(ctx, heading, randf_range(30.0, 40.0)):
			rock.stitch(car.x, car.z, heading)
	else:
		rock.scatter(car.x, car.z, randi_range(3, 5), 45.0, 9.0)


# A curtain across the gallery `ahead` metres on. False where there is no
# gallery there, or one too narrow to leave a gap in.
func _curtain(ctx: BiomeContext, heading: float, ahead: float, warning: float = Rockfall.SMALL_WARNING) -> bool:
	var px := ctx.car.x + sin(heading) * ahead
	var pz := ctx.car.z + cos(heading) * ahead
	if MinePlan.depth(px, pz) < 2.0:
		return false
	var rx := cos(heading)
	var rz := -sin(heading)
	var to := 0.0
	while to < 44.0 and MinePlan.depth(px + rx * (to + 2.0), pz + rz * (to + 2.0)) > 0.5:
		to += 2.0
	var from := 0.0
	while from > -44.0 and MinePlan.depth(px + rx * (from - 2.0), pz + rz * (from - 2.0)) > 0.5:
		from -= 2.0
	if to - from < 17.0:
		return false
	var gap := randf_range(from + 5.0, to - 5.0)
	return rock.curtain(px, pz, heading, from, to, gap, warning) > 0


# A roof fall near the car, against a wall, where a boulder is least in the way.
func _roof_fall(ctx: BiomeContext) -> void:
	var heading := _gallery_heading(ctx)
	for _try in 10:
		var angle := heading + SimMath.rand_signed(1.1)
		var out := randf_range(16.0, 46.0)
		var x := ctx.car.x + sin(angle) * out
		var z := ctx.car.z + cos(angle) * out
		var depth := MinePlan.depth(x, z)
		if depth < 2.0 or depth > 9.0:
			continue
		if rock.fall(x, z, true) != null:
			return


func _background(t: float, ctx: BiomeContext) -> void:
	var every := background_every(t)
	if every <= 0.0:
		return
	if t < _next_background:
		return
	_next_background = t + every / roof_rate * randf_range(0.7, 1.3)
	var car := ctx.car
	if randf() < 0.5 and t - rock.last_hurt_car > 2.5:
		var lead := Rockfall.SMALL_WARNING * randf_range(0.55, 1.0)
		rock.fall(car.x + car.vx * lead + SimMath.rand_signed(5.0), car.z + car.vz * lead + SimMath.rand_signed(5.0))
		return
	var heading := _gallery_heading(ctx)
	for _try in 6:
		var angle := heading + (SimMath.rand_signed(1.0) if randf() < 0.7 else PI + SimMath.rand_signed(1.0))
		var out := randf_range(12.0, 50.0)
		var x := car.x + sin(angle) * out
		var z := car.z + cos(angle) * out
		if MinePlan.depth(x, z) > Rockfall.SMALL_RADIUS and rock.fall(x, z) != null:
			return


# No rock near the round's start, at an outpost's gate, or under steel.
func sheltered(x: float, z: float) -> bool:
	if x * x + z * z < START_CLEAR * START_CLEAR:
		return true
	return MinePlan.under_steel(x, z) or Route.near_outpost(x, z, GATE_CLEAR)


# Whether a boulder may be left at a point: never in the running lane, and
# only where it leaves nine metres of floor clear to one side of itself.
func boulder_fits(x: float, z: float, radius: float) -> Variant:
	var heading := Route.travel_heading_at(x, z)
	var moved := false
	if MinePlan.in_workings(x, z):
		heading = MinePlan.point(MinePlan.last_u).z
		var d := MinePlan.last_d
		var short := 6.0 + radius + 0.2 - absf(d)
		if short > 0.0:
			# It would lie in the running lane. A little further from the
			# path it may not: against the wall, where a pit prop stood.
			if short > 2.6 or absf(d) < 1.0:
				return false
			x += cos(heading) * signf(d) * short
			z -= sin(heading) * signf(d) * short
			if MinePlan.depth(x, z) < 0.8:
				return false
			moved = true
	var rx := cos(heading)
	var rz := -sin(heading)
	for side: float in [-1.0, 1.0]:
		var clear := 0.0
		while clear < 9.0 and MinePlan.depth(x + rx * side * (radius + clear + 1.5), z + rz * side * (radius + clear + 1.5)) > 0.5:
			clear += 1.5
		if clear < 9.0:
			continue
		var blocked := false
		for other in rock.boulders:
			var ox := other.x - x
			var oz := other.z - z
			var across := (ox * rx + oz * rz) * side
			var along := absf(ox * rz - oz * rx)
			if along < 6.0 + radius * 2.0 and across > 0.0 and across < radius * 2.0 + 9.0:
				blocked = true
				break
		if not blocked:
			return Vector2(x, z) if moved else true
	return false


# Any explosion six metres across or more may bring a rockfall down on itself.
func shake_roof(x: float, z: float, radius: float, ctx: BiomeContext) -> void:
	if radius < 6.0 or ctx.time - _last_shaken < 0.5:
		return
	var chance := 0.35
	if ctx.time >= BIG_ONE:
		chance = 1.0
	elif ctx.time >= MAINS_FAIL:
		chance = 0.6
	if randf() < chance and rock.fall(x, z, false, {"wait": 1.0, "forced": true, "by_player": true}) != null:
		_last_shaken = ctx.time
	for prop in props:
		if not prop.done and (prop.x - x) * (prop.x - x) + (prop.z - z) * (prop.z - z) < radius * radius:
			snap(prop, ctx)


var _last_shaken := -10.0


# --- pit props ---

func snap(prop: Prop, ctx: BiomeContext) -> void:
	if prop.done or prop.plant.state == World.PLANT_UPROOTED:
		return
	ctx.world._uproot(prop.plant)


func _snap_props(share: float, ctx: BiomeContext) -> void:
	for prop in props:
		if not prop.done and randf() < share and ctx.distance_to_car(prop.x, prop.z) < 60.0:
			snap(prop, ctx)


func _update_props(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	_prop_dust -= dt
	var dusty := _prop_dust <= 0.0
	if dusty:
		_prop_dust = 0.45
	for i in range(props.size() - 1, -1, -1):
		var prop := props[i]
		var dx := prop.x - car.x
		var dz := prop.z - car.z
		if absf(dx) > 520.0 or absf(dz) > 520.0 or prop.epoch != MinePlan.epoch:
			props.remove_at(i)
			continue
		if prop.done:
			continue
		if prop.plant.state == World.PLANT_UPROOTED:
			prop.done = true
			_prop_broke(prop, dx * dx + dz * dz < 64.0, ctx)
		elif dusty and absf(dx) < 70.0 and absf(dz) < 50.0:
			ctx.dust(prop.x, prop.z, 1.4, 1, 0.5)
	for i in range(_snaps.size() - 1, -1, -1):
		_snaps[i][1] -= dt
		if _snaps[i][1] <= 0.0:
			var due: Prop = _snaps[i][0]
			_snaps.remove_at(i)
			snap(due, ctx)


# A prop has gone: the roof it held follows a second and a half later, and
# every prop within fourteen metres goes with it.
func _prop_broke(prop: Prop, by_car: bool, ctx: BiomeContext) -> void:
	rock.fall(prop.x, prop.z, true, {
		"radius": PROP_FALL_RADIUS, "warning": PROP_FALL_WARNING, "forced": true, "by_player": by_car,
	})
	if ctx.in_view(prop.x, prop.z, 10.0):
		ctx.audio.crunch(0.5, ctx.loudness(prop.x, prop.z))
		ctx.dust(prop.x, prop.z, 2.0, 5, 1.5)
	for other in props:
		if other.done or other == prop:
			continue
		if (other.x - prop.x) * (other.x - prop.x) + (other.z - prop.z) * (other.z - prop.z) < PROP_CHAIN * PROP_CHAIN:
			_snaps.append([other, PROP_CHAIN_SECONDS])


# Rock that lands on a prop breaks it.
func rock_landed(f: Rockfall.Fall, ctx: BiomeContext) -> void:
	for prop in props:
		if prop.done:
			continue
		var dx := prop.x - f.x
		var dz := prop.z - f.z
		if dx * dx + dz * dz < f.radius * f.radius and dx * dx + dz * dz > 0.5:
			snap(prop, ctx)


# --- out of the walls, down the boreholes ---

# Has one of `kind` break out of a wall face near the car after `warning`
# seconds. False when there is no wall to come out of, or no room.
func emerge_from_wall(kind: String, warning: float, ctx: BiomeContext, near: float = 18.0, far: float = 40.0) -> bool:
	if ctx.alive() + _emerging.size() >= ALIVE_LIMIT:
		return false
	var car := ctx.car
	for _try in 14:
		var angle := randf() * TAU
		var out := randf_range(near, far)
		var x := car.x + car.vx * 0.6 + sin(angle) * out
		var z := car.z + car.vz * 0.6 + cos(angle) * out
		var depth := MinePlan.depth(x, z)
		if depth < 2.2 or depth > 6.5:
			continue
		# Walk to the face: down the slope of the depth.
		var gx := MinePlan.depth(x + 1.0, z) - MinePlan.depth(x - 1.0, z)
		var gz := MinePlan.depth(x, z + 1.0) - MinePlan.depth(x, z - 1.0)
		var length := sqrt(gx * gx + gz * gz)
		if length < 0.2:
			continue
		var e := Emerging.new()
		e.kind = kind
		e.x = x
		e.z = z
		e.wx = x - gx / length * (depth + 0.6)
		e.wz = z - gz / length * (depth + 0.6)
		e.left = warning
		e.warning = warning
		e.facing = atan2(gx, gz)
		e.radius = (ctx.enemies.specs[kind] as EnemySystem.EnemySpec).radius + 1.0
		_emerging.append(e)
		return true
	return false


# Drops one of `kind` (a skip) down a borehole onto open floor ahead of the car.
func drop_from_roof(kind: String, warning: float, ctx: BiomeContext) -> bool:
	if ctx.alive() + _emerging.size() >= ALIVE_LIMIT:
		return false
	var heading := _gallery_heading(ctx)
	for _try in 10:
		var angle := heading + SimMath.rand_signed(0.9)
		var out := randf_range(24.0, 48.0)
		var x := ctx.car.x + sin(angle) * out
		var z := ctx.car.z + cos(angle) * out
		if MinePlan.depth(x, z) < 3.5 or rock.threatens(x, z, 3.0):
			continue
		var e := Emerging.new()
		e.kind = kind
		e.x = x
		e.z = z
		e.left = warning
		e.warning = warning
		e.drop = true
		_emerging.append(e)
		return true
	return false


func _update_emerging(dt: float, ctx: BiomeContext) -> void:
	for i in range(_emerging.size() - 1, -1, -1):
		var e := _emerging[i]
		e.left -= dt
		if e.left > 0.0:
			if not e.drop and randf() < dt * 9.0:
				ctx.dust(e.wx, e.wz, 1.4, 1, 1.2)
			continue
		_emerging.remove_at(i)
		ctx.dust(e.x, e.z, 1.6, 7, 3.0)
		if e.drop:
			ctx.spawn(e.kind, e.x, e.z)
			ctx.shake(0.2 * SimMath.saturate(1.0 - ctx.distance_to_car(e.x, e.z) / 60.0))
			if ctx.distance_to_car(e.x, e.z) < 2.0 + Rockfall.CAR_PAD:
				ctx.hurt_car(6.0, "skip", e.x, e.z, true)
		else:
			var born := ctx.spawn(e.kind, e.wx + sin(e.facing) * 1.5, e.wz + cos(e.facing) * 1.5, e.facing)
			if born != null:
				born.vx = sin(e.facing) * 9.0
				born.vz = cos(e.facing) * 9.0
			ctx.gibs.sparks(e.wx, ctx.ground(e.wx, e.wz) + 1.2, e.wz, 8, 10.0, sin(e.facing) * 5.0, cos(e.facing) * 5.0)
			if ctx.in_view(e.wx, e.wz):
				ctx.audio.crunch(0.4, ctx.loudness(e.wx, e.wz))


# The spawner has asked where to put one that does not drive in: it is
# queued here instead, and the spawner is told there is no such point. It
# asks Spawner.PLACE_TRIES times for each one it wants, so every fourth
# asking in a frame is a new one. A pack is released in one frame and may
# queue all of itself; the waves ask for one at a time and are held to a few
# waiting at once.
func queue_arrival(kind: String, warning: float, drop: bool, ctx: BiomeContext) -> void:
	if not is_equal_approx(_asked_time, ctx.time) or _asked_kind != kind:
		_asked_time = ctx.time
		_asked_kind = kind
		_asked = 0
		_may_queue = _emerging.size() < 3
	_asked += 1
	if (_asked - 1) % EnemySystem.Spawner.PLACE_TRIES != 0 or not _may_queue:
		return
	if drop:
		drop_from_roof(kind, warning, ctx)
		drop_from_roof(kind, warning + 0.25, ctx)
	else:
		emerge_from_wall(kind, warning, ctx)


var _asked_time := -1.0
var _asked_kind := ""
var _asked := 0
var _may_queue := true


# --- runaway carts ---

# With a shock, if the cart track is near and none have run for a while: a
# file of ore tubs down the track from ahead, warned as a swarm is.
func _runaway_carts(ctx: BiomeContext) -> void:
	var t := ctx.time
	if t < CART_FROM or t - _last_carts < CART_GAP:
		return
	var car := ctx.car
	if not MinePlan.in_workings(car.x, car.z):
		return
	var u := MinePlan.last_u
	var d := MinePlan.last_d
	if absf(d - MinePlan.cart_side(u) * 7.0) > 40.0:
		return
	var count := mini(9, 5 + int((t - CART_FROM) / 180.0))
	if ctx.alive() + count > ALIVE_LIMIT:
		return
	var from := u + 150.0
	var mouth := MinePlan.point(from, MinePlan.cart_side(from) * 7.0)
	if MinePlan.depth(mouth.x, mouth.y) < 1.5 or ctx.in_view(mouth.x, mouth.y, 10.0):
		return
	_last_carts = t
	ctx.warn_of_place("swarm", 3.5, mouth.x, mouth.y)
	ctx.audio.train_brake(0.5, 0.6)
	_cart_runs.append([3.5, from, count])


var _cart_runs: Array = [] # [seconds, u, count]


func update_carts(dt: float, ctx: BiomeContext) -> void:
	for i in range(_cart_runs.size() - 1, -1, -1):
		_cart_runs[i][0] -= dt
		if _cart_runs[i][0] > 0.0:
			continue
		var run: Array = _cart_runs[i]
		_cart_runs.remove_at(i)
		for n in int(run[2]):
			var u: float = run[1] + float(n) * 5.0
			var at := MinePlan.point(u, MinePlan.cart_side(u) * 7.0)
			if MinePlan.depth(at.x, at.y) < 1.0:
				continue
			var cart := ctx.spawn(prefix + "cart", at.x, at.y, at.z + PI, {"keep": true})
			if cart != null:
				cart.data = {"u": u}


# --- lamps ---

# What a lamp of the string is doing at a time of the round. `index` counts
# lamps along the line it hangs over, `u` is how far along it is.
func lamp_state(index: int, u: float, t: float) -> int:
	if _felled.has(index):
		return LAMP_FALLEN
	var dice := SimMath.hash2(index, 911)
	if t < FIRST_SHOCK:
		return LAMP_WARM
	if t < MAINS_FAIL:
		var gone := (t - FIRST_SHOCK) / (MAINS_FAIL - FIRST_SHOCK)
		if dice < 0.3 * gone:
			return LAMP_DEAD if SimMath.hash2(index, 913) < 0.5 else LAMP_FALLEN
		return LAMP_AMBER if SimMath.hash2(index, 912) < gone * 1.15 else LAMP_WARM
	if t < MAINS_FAIL + BLACKOUT_SECONDS:
		return LAMP_FALLEN if dice < 0.15 else LAMP_DEAD
	if index % 3 == 0:
		if t >= BIG_ONE and (is_inf(_wave_from) or u < _wave_from + (t - BIG_ONE) * 60.0):
			return LAMP_DEAD
		return LAMP_EMERGENCY
	return LAMP_FALLEN if dice < 0.15 + 0.85 * SimMath.saturate((t - MAINS_FAIL) / (DUSK - MAINS_FAIL)) else LAMP_DEAD


# Brings down `count` of the lamps on screen that still hang.
func _fell_lamps(count: int, ctx: BiomeContext) -> void:
	var car := ctx.car
	if not MinePlan.in_workings(car.x, car.z):
		return
	var middle := int(round(MinePlan.last_u / LAMP_EVERY))
	for _try in count * 4:
		if count <= 0:
			break
		var index := middle + randi_range(-4, 4)
		var state := lamp_state(index, float(index) * LAMP_EVERY, ctx.time)
		if state == LAMP_FALLEN:
			continue
		var at := MinePlan.point(float(index) * LAMP_EVERY)
		_felled[index] = true
		_dropping.append([index, at.x, at.y, 0.9])
		count -= 1


func draw(time_s: float, ctx: BiomeContext) -> void:
	if not MinePlan.valid:
		return
	var t := ctx.time
	var car := ctx.car
	var sway := _sway * SimMath.saturate(_sway_left / 3.0)
	# A pool shows more as the cave around it darkens.
	_pool = lerpf(0.34, 0.2, SimMath.saturate((cave_light(t) - 0.25) / 0.75))
	# The path's string.
	var car_u := MinePlan.locate(car.x, car.z).x
	var first := int(floor((car_u - 96.0) / LAMP_EVERY))
	for index in range(maxi(first, -1), first + 13):
		var u := float(index) * LAMP_EVERY
		var at := MinePlan.point(u)
		if not SimMath.in_view(at.x, at.y, 14.0) or MinePlan.under_steel(at.x, at.y):
			continue
		_draw_lamp(index, at.x, at.y, lamp_state(index, u, t), sway, time_s)
	# The railway's, over the roadway beside the track.
	if Route.rail_distance(car.x, car.z) < 90.0:
		var along := Route.rail_locate(car.x, car.z).x
		var rail_first := int(floor((along - 96.0) / LAMP_EVERY))
		for index in range(rail_first, rail_first + 13):
			var on_rail := Route.rail_at(float(index) * LAMP_EVERY)
			var x := on_rail.x + cos(on_rail.z) * 8.0
			var z := on_rail.y - sin(on_rail.z) * 8.0
			if not SimMath.in_view(x, z, 14.0) or MinePlan.depth(x, z) < 2.0 or MinePlan.under_steel(x, z):
				continue
			_draw_lamp(index + 500000, x, z, lamp_state(index + 500000, -INF, t), sway, time_s)
	# A loading station keeps its own floodlamps until the big one.
	if t < BIG_ONE:
		var origin := Route.round_origin()
		var rooms := MinePlan.rooms()
		for r in rooms.size():
			if MinePlan.room_kind(r) == "outpost":
				continue
			var room := rooms[r]
			var x := room.x - origin.x
			var z := room.y - origin.y
			if not SimMath.in_view(x, z, room.z + room.w + 10.0):
				continue
			for n in range(-1, 2):
				var px := x + float(n) * room.z * 0.75
				_pools.push(px, ctx.ground(px, z) + 0.3, z, 0.0, 0.0, 0.0, room.w * 0.9, 1.0, room.w * 0.9)
				_pools.tint(Color(0.5, 0.52, 0.56))
	# Lamps on their way down.
	for drop: Array in _dropping:
		var fallen := 1.0 - float(drop[3]) / 0.9
		var y := ctx.ground(drop[1], drop[2]) + LAMP_HEIGHT + LAMP_CORD - fallen * fallen * 7.0
		_lamps.push(drop[1], y, drop[2], 0.0, fallen * 1.4, 0.0)
		_lamps.tint(WARM if t < MAINS_FAIL else DEAD)
	# What comes out of the walls and down the boreholes.
	for e in _emerging:
		var u := SimMath.saturate(e.left / e.warning)
		if e.drop:
			ctx.mark(e.x, e.z, 2.0, u, Color(1.0, 0.7, 0.2))
			ctx.mark_patch(e.x, e.z, 2.0 * lerpf(1.0, 0.3, u), Color(0.0, 0.0, 0.0, 0.6))
		else:
			var pulse := 0.5 + 0.5 * sin(time_s * 22.0)
			ctx.mark_patch(e.wx, e.wz, e.radius * lerpf(1.25, 0.6, u), Color(0.35, 0.95, 0.88, 0.3 + 0.3 * pulse))


func _draw_lamp(index: int, x: float, z: float, state: int, sway: float, time_s: float) -> void:
	var ground := DesertTerrain.ground_height(x, z)
	if state == LAMP_FALLEN:
		_shards.push(x + 0.8, ground, z - 0.5, float(index) * 1.7)
		return
	var swing := sway * sin(time_s * 2.3 + float(index) * 1.9)
	var roll := sway * 0.6 * sin(time_s * 1.7 + float(index) * 0.7)
	_lamps.push(x, ground + LAMP_HEIGHT + LAMP_CORD, z, 0.0, swing, roll)
	var color := DEAD
	var strength := 0.0
	match state:
		LAMP_WARM:
			color = WARM
			strength = _pool
		LAMP_AMBER:
			color = AMBER
			strength = _pool * 0.7 * (0.88 + 0.12 * sin(time_s * 31.0 + float(index)))
		LAMP_EMERGENCY:
			color = EMERGENCY
			strength = _pool * 0.6
	_lamps.tint(color)
	if strength <= 0.0:
		return
	# The pool slides as the lamp swings: up to two metres either way.
	var px := x + clampf(sin(roll) * LAMP_CORD * 1.2, -2.0, 2.0)
	var pz := z + clampf(sin(swing) * LAMP_CORD * 1.2, -2.0, 2.0)
	_pools.push(px, ground + 0.3, pz, 0.0, 0.0, 0.0, POOL_RADIUS, 1.0, POOL_RADIUS)
	_pools.tint(Color(color.r * strength, color.g * strength, color.b * strength))
