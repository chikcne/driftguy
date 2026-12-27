class_name PlainsScenery
extends RefCounted

# What stands on the Plains (design/biomes/plains.md, section 2): almost
# nothing, and what there is can be seen from a long way off. BiomePlains
# hands its layout hooks to this.
#
#   scatter     one boulder, acacia, termite mound or wreck in three chunks of ten
#   cairns      a mile cairn every 500 m of path, on alternate sides
#   windpumps   a tower and its stock tank every 2.6 km, some with scrap left at them
#   fences      runs of stock fence across the path: the car breaks a panel and pays for it
#   kopjes      a ring of granite off to one side every 1.6 km, with drift gates between the rocks
#   burrows     towns of low mounds that unsettle a fast car
#   hardpan     pale pans where the car is quicker and has less grip
#   poles       telegraph poles along the railway
#
# Everything that spans chunks is worked out from the run's seed and its place
# along the path, so every chunk it touches lays out the same piece, and
# update() can find the same mounds and pans the chunks drew.

const CAIRN_EVERY := 500.0
const WINDPUMP_EVERY := 2600.0
const WINDPUMP_CACHE_CHANCE := 0.35
const FENCE_EVERY := 800.0
const FENCE_PANEL := 4.0
const FENCE_HALF := Vector2(60.0, 200.0) # half a run's length, shortest and longest
const FENCE_DRAG := 0.04 # the share of its speed a panel costs the car: 1.2 m/s at 30
const KOPJE_EVERY := 1600.0
const KOPJE_RADIUS := Vector2(15.0, 22.0)
const KOPJE_ROCKS := Vector2i(5, 9)
const KOPJE_RUIN_CHANCE := 0.3
const BURROWS_EVERY := 1500.0
const BURROWS_FIRST := 700.0
const BURROWS_ACROSS := 75.0
const BURROWS_RADIUS := Vector2(15.0, 25.0)
const BURROWS_MOUNDS := Vector2i(14, 22)
const MOUND_RADIUS := 1.5
const MOUND_SPEED := 15.0 # a car faster than this is unsettled by a mound
const MOUND_COST := 2.0 # m/s
const MOUND_KICK := 0.25 # rad/s of yaw
const PAN_EVERY := 750.0
const PAN_FIRST := 350.0
const PAN_ACROSS := 150.0
const PAN_RADIUS := Vector2(40.0, 100.0) # half its length
const PAN_PLATE := 5.3 # metres between plates
const PAN_TOP_SPEED := 1.06
const PAN_GRIP := 0.88
const EMPTY_CHUNKS := 0.4 # of the chunks the scatter would fill, this share are cleared

const SLIDE_SECONDS := 3.0 # a drift held this long is a Long Slide
const SLIDE_MOST := 10.0 # and it pays for every second more, up to this
const SLIDE_SHARE := 0.08 # of the most a drift gate pays: about what a wide one does
const SLIDE_SLIP := 5.0 # m/s sideways
const SLIDE_SPEED := 12.0

var _biome_index: int
var _pans := {} # n -> [x, z, half length, half width, heading]
var _towns := {} # n -> PackedVector3Array of (x, z, scale)
var _laid_for := Vector3.ZERO # the seed and round the caches above belong to
var _mound_hit := {}
var _slide := 0.0
var slide_paid_total := 0.0 # what the Long Slide has paid this round, for the tools
var _slide_paid := 0.0
var _slide_gap := 0.0


func set_up(biome: Biome) -> void:
	_biome_index = biome.index()
	biome.scatter = [["rockA", 2.0], ["deadTree", 2.0], ["cactus", 3.0], ["wreck", 0.6]]
	biome.scatter_min = 0
	biome.scatter_max = 1
	biome.pebbles = 6
	biome.shrubs = 16
	biome.ruins_chance = 0.0
	biome.gate_chance = 0.05
	# Long sweepers: nothing tighter than about 350 m. The railway runs straighter still.
	biome.path_sweep = 2.0
	biome.rail_wander = 0.5
	# A stock fence is brush: only the car meets it, and breaks it.
	biome.brush = 0
	biome.brush_prop = "fence"
	biome.brush_radius = FENCE_PANEL * 0.5
	biome.brush_drag = FENCE_DRAG
	biome.features = [
		{"call": "cairn", "every": CAIRN_EVERY, "first": 250.0, "across": 8.5, "alternate": true},
		{"call": "windpump", "every": WINDPUMP_EVERY, "first": 1450.0, "across": 24.0, "alternate": true, "reach": 10.0},
		{"call": "fence", "every": FENCE_EVERY, "first": 420.0, "reach": FENCE_HALF.y + 44.0},
		{"call": "kopje", "every": KOPJE_EVERY, "first": 980.0, "across": 110.0, "alternate": true, "reach": KOPJE_RADIUS.y + 8.0},
		{"call": "burrows", "every": BURROWS_EVERY, "first": BURROWS_FIRST, "across": BURROWS_ACROSS, "alternate": true, "reach": BURROWS_RADIUS.y + 2.0},
		{"prop": "pylon", "line": "rail", "every": 60.0, "across": 8.0},
	]


static func _rng(what: String, count: int) -> SimMath.SeededRng:
	return SimMath.SeededRng.new(hash([Route.run_seed, what, count]))


# The caches are a run's: a new seed, or a round begun somewhere else, and
# the same count means another place.
func _check_caches() -> void:
	var origin := Route.round_origin()
	var key := Vector3(float(Route.run_seed), origin.x, origin.y)
	if key != _laid_for:
		_laid_for = key
		_pans.clear()
		_towns.clear()
		_mound_hit.clear()


# --- laying a chunk out ------------------------------------------------------

func lay_out_chunk(layout: ChunkLayout) -> void:
	_check_caches()
	# Seven chunks in ten have nothing standing in them at all.
	if layout.rng.next() < EMPTY_CHUNKS:
		layout.scatter_max = 0
	_lay_pans(layout)


func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	_check_caches()
	if Route.near_outpost(x, z, 70.0):
		return
	match String(row["call"]):
		"cairn":
			if layout.inside(x, z) and layout.fits(x, z, 1.0):
				layout.add_mesh("cairn", SimMath.sim_transform(x, DesertTerrain.ground_height(x, z) - 0.1, z, float(count) * 1.7))
				layout.add_collider(x, z, 0.8, false)
		"windpump":
			_windpump(layout, count, x, z, heading)
		"fence":
			_fence(layout, count, x, z, heading)
		"kopje":
			_kopje(layout, count, x, z)
		"burrows":
			if layout.inside(x, z):
				layout.reserve(x, z, BURROWS_RADIUS.y)
			for mound in _town(count, x, z):
				if layout.inside(mound.x, mound.y) and not Route.near_path(mound.x, mound.y, 8.0):
					layout.add_mesh("burrow", SimMath.sim_transform(mound.x, DesertTerrain.ground_height(mound.x, mound.y) - 0.05, mound.y, mound.z * 5.0, 0.0, 0.0, mound.z, mound.z, mound.z))


func _windpump(layout: ChunkLayout, count: int, x: float, z: float, heading: float) -> void:
	if not layout.inside(x, z) or Route.rail_distance(x, z) < 30.0:
		return
	var rng := _rng("windpump", count)
	layout.reserve(x, z, 9.0)
	layout.add_mesh("windpump", SimMath.sim_transform(x, DesertTerrain.ground_height(x, z) - 0.1, z, heading + rng.next() * TAU))
	layout.add_collider(x, z, 1.3, true)
	# The tank stands on the side away from the path.
	var out := 5.2 * (1.0 if count % 2 == 0 else -1.0)
	var tx := x + cos(heading) * out
	var tz := z - sin(heading) * out
	layout.add_mesh("tank", SimMath.sim_transform(tx, DesertTerrain.ground_height(tx, tz) - 0.15, tz, 0.0))
	layout.add_collider(tx, tz, 2.5, true)
	if rng.next() < WINDPUMP_CACHE_CHANCE:
		# Somebody left scrap at this one.
		var points := PackedVector2Array()
		for k in 6:
			var a := float(k) / 6.0 * TAU
			points.append(Vector2(x + sin(a) * 4.2 - cos(heading) * out * 0.9, z + cos(a) * 4.2 + sin(heading) * out * 0.9))
		layout.add_scrap(points)


# A run of fence across the path, FENCE_PANEL at a time. The path itself is
# left open: brush is never set down on it.
func _fence(layout: ChunkLayout, count: int, x: float, z: float, heading: float) -> void:
	var rng := _rng("fence", count)
	var half := lerpf(FENCE_HALF.x, FENCE_HALF.y, rng.next())
	var run := heading + PI * 0.5 + (rng.next() - 0.5) * 0.6
	var shift := (rng.next() - 0.5) * 80.0
	var dx := sin(run)
	var dz := cos(run)
	var yaw := atan2(-dz, dx)
	var panels := int(half * 2.0 / FENCE_PANEL)
	for k in panels:
		var t := -half + shift + (float(k) + 0.5) * FENCE_PANEL
		var px := x + dx * t
		var pz := z + dz * t
		if layout.inside(px, pz) and Route.rail_distance(px, pz) > 12.0 and not Route.near_path(px, pz, 4.0) and layout.fits(px, pz, 0.5):
			layout.add_brush(px, pz, 1.0, yaw)


# A kopje: a ring of granite with gaps a car can drift through.
func _kopje(layout: ChunkLayout, count: int, x: float, z: float) -> void:
	if Route.rail_distance(x, z) < 60.0 or Route.path_distance(x, z) < KOPJE_RADIUS.y + 20.0:
		return
	var rng := _rng("kopje", count)
	var radius := lerpf(KOPJE_RADIUS.x, KOPJE_RADIUS.y, rng.next())
	var rocks := KOPJE_ROCKS.x + int(rng.next() * float(KOPJE_ROCKS.y - KOPJE_ROCKS.x + 1))
	var turn := rng.next() * TAU
	var ruin := rng.next() < KOPJE_RUIN_CHANCE
	if layout.inside(x, z):
		layout.reserve(x, z, radius * 0.5)
		if ruin:
			layout.ruins_chance = 1.0
	for k in rocks:
		var a := turn + (float(k) + (rng.next() - 0.5) * 0.35) / float(rocks) * TAU
		var r := radius * (0.85 + 0.3 * rng.next())
		var prop := "spire" if rng.next() < 0.35 else "rockB"
		var scale := 1.0 + 0.5 * rng.next()
		var yaw := rng.next() * TAU
		layout.place(prop, x + sin(a) * r, z + cos(a) * r, yaw, scale)


# The mounds of burrow town `count`, centred on (x, z), as (x, z, scale).
func _town(count: int, x: float, z: float) -> PackedVector3Array:
	if _towns.has(count):
		return _towns[count]
	var rng := _rng("burrows", count)
	var radius := lerpf(BURROWS_RADIUS.x, BURROWS_RADIUS.y, rng.next())
	var mounds := PackedVector3Array()
	var most := BURROWS_MOUNDS.x + int(rng.next() * float(BURROWS_MOUNDS.y - BURROWS_MOUNDS.x + 1))
	for k in most:
		var r := radius * sqrt((float(k) + 0.5) / float(most))
		var a := float(k) * 2.39996 + rng.next() * 0.8
		mounds.append(Vector3(x + sin(a) * r, z + cos(a) * r, 0.9 + 0.5 * rng.next()))
	_towns[count] = mounds
	return mounds


# --- hardpan -----------------------------------------------------------------

# Pan `n` of the biome: [x, z, half length, half width, heading].
func _pan(n: int) -> Array:
	if _pans.has(n):
		return _pans[n]
	var rng := _rng("pan", n)
	var on := Route.path_at(Route.biome_along(_biome_index) + PAN_FIRST + float(n) * PAN_EVERY)
	var across := (rng.next() * 2.0 - 1.0) * PAN_ACROSS
	var half := lerpf(PAN_RADIUS.x, PAN_RADIUS.y, rng.next())
	var pan := [on.x + cos(on.z) * across, on.y - sin(on.z) * across, half, half * lerpf(0.5, 0.7, rng.next()), rng.next() * PI]
	_pans[n] = pan
	return pan


# How deep into a pan a point is: 0 outside, 1 at its middle.
static func _in_pan(pan: Array, x: float, z: float) -> float:
	var dx: float = x - float(pan[0])
	var dz: float = z - float(pan[1])
	var s := sin(float(pan[4]))
	var c := cos(float(pan[4]))
	var along := (dx * s + dz * c) / float(pan[2])
	var across := (dx * c - dz * s) / float(pan[3])
	return 1.0 - (along * along + across * across)


func _pans_near(into: float) -> Array:
	var n := int(round((into - PAN_FIRST) / PAN_EVERY))
	var near: Array = []
	for k in range(maxi(0, n - 1), n + 2):
		near.append(_pan(k))
	return near


func _lay_pans(layout: ChunkLayout) -> void:
	var mid := layout.mid()
	for pan: Array in _pans_near(layout.into):
		var reach: float = float(pan[2]) + layout.size
		if absf(mid.x - float(pan[0])) > reach or absf(mid.y - float(pan[1])) > reach:
			continue
		var by_rail := Route.rail_near_rect(layout.x0, layout.z0, layout.x0 + layout.size, layout.z0 + layout.size, 8.0)
		var steps := int(layout.size / PAN_PLATE)
		for ix in steps:
			for iz in steps:
				var px := layout.x0 + (float(ix) + 0.2 + 0.6 * layout.rng.next()) * PAN_PLATE
				var pz := layout.z0 + (float(iz) + 0.2 + 0.6 * layout.rng.next()) * PAN_PLATE
				var size := PAN_PLATE * (1.7 + 0.4 * layout.rng.next())
				var yaw := layout.rng.next() * TAU
				# The edge breaks up: plates thin out towards it.
				if _in_pan(pan, px, pz) < 0.12 * layout.rng.next() or Route.near_path(px, pz, 5.0) or (by_rail and Route.rail_distance(px, pz) < 8.0):
					continue
				layout.add_mesh("pan", SimMath.sim_transform(px, DesertTerrain.ground_height(px, pz) + 0.02 + 0.05 * layout.rng.next(), pz, yaw, 0.0, 0.0, size, 1.0, size))


# --- the frame ---------------------------------------------------------------

func update(dt: float, ctx: BiomeContext) -> void:
	_check_caches()
	var car := ctx.car
	var into := Route.path_locate(car.x, car.z).x - Route.biome_along(_biome_index)

	# Hardpan: quicker, and looser under the tyres.
	for pan: Array in _pans_near(into):
		if _in_pan(pan, car.x, car.z) > 0.0:
			ctx.car_mods.scale_top_speed(PAN_TOP_SPEED)
			ctx.car_mods.scale_grip(PAN_GRIP)
			break

	# Burrow towns: the nearest one's mounds, if the car is in among them.
	var n := int(round((into - BURROWS_FIRST) / BURROWS_EVERY))
	if n >= 0 and car.speed > MOUND_SPEED:
		var on := Route.path_at(Route.biome_along(_biome_index) + BURROWS_FIRST + float(n) * BURROWS_EVERY)
		var across := BURROWS_ACROSS * (-1.0 if n % 2 == 1 else 1.0)
		var tx := on.x + cos(on.z) * across
		var tz := on.y - sin(on.z) * across
		if absf(car.x - tx) < BURROWS_RADIUS.y + 3.0 and absf(car.z - tz) < BURROWS_RADIUS.y + 3.0:
			var mounds := _town(n, tx, tz)
			for k in mounds.size():
				var mound := mounds[k]
				var reach := MOUND_RADIUS * mound.z + 0.9
				if (car.x - mound.x) * (car.x - mound.x) + (car.z - mound.y) * (car.z - mound.y) > reach * reach:
					continue
				var key := n * 64 + k
				if float(_mound_hit.get(key, -10.0)) > ctx.time - 0.6:
					continue
				_mound_hit[key] = ctx.time
				var keep := maxf(0.0, car.speed - MOUND_COST) / car.speed
				car.vx *= keep
				car.vz *= keep
				ctx.car_mods.kick_yaw(MOUND_KICK * (1.0 if randf() < 0.5 else -1.0))
				ctx.dust(mound.x, mound.y, 1.2, 5, 3.0)
				ctx.shake(0.25)
				ctx.audio.thud(0.5)

	_update_slide(dt, ctx)


# The Long Slide: nothing out here to drift round, so a drift simply held
# pays as a wide gate does, and again for every second it goes on.
func _update_slide(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	if absf(car.lateral_speed) > SLIDE_SLIP and car.speed > SLIDE_SPEED:
		_slide += dt
		_slide_gap = 0.0
	else:
		_slide_gap += dt
		if _slide_gap > 0.3:
			_slide = 0.0
			_slide_paid = 0.0
		return
	var due := SLIDE_SECONDS + _slide_paid
	if _slide < due or due > SLIDE_MOST:
		return
	_slide_paid += 1.0
	var main := ctx.main
	var most: float = maxf(main.GATE_XP_MAX_MIN, Upgrades.scrap_needed(main._level)) * DevTuning.gate_xp_reward
	var xp := maxf(1.0, roundf(most * SLIDE_SHARE))
	main._scrap += xp
	slide_paid_total += xp
	main._hud.show_xp_popup(int(xp))
	ctx.audio.thud(0.3)
