class_name DesertGround
extends RefCounted

# What the Desert's ground is strewn with and what stands on its path.
#
# The drive is one theme in four stretches, by metres east of the start:
#
#   the Apron     0 - 5.3 km   open sand, a nearly straight path, the railhead
#   the Boneyard  5.3 - 12 km  wrecks, tyres, walls and ruins; the path threads them
#   the Spires    12 - 18.9 km rock country; the path winds too tightly to take flat out
#   the Fade      18.9 km on   rocks thin out, brush thickens, the path straightens
#
# On the path: a pole every 96 m, scrap breadcrumbs out of the first outpost,
# a drift gate about every 1.26 km at the sharpest bend to hand, and three
# raider roadblocks on the straightest ground near 7.8, 12.2 and 16.6 km.
#
# A roadblock's raiders (_blocks, by block): the line of walls is scenery,
# laid with the chunk. Its raiders are spawned parked when the car comes
# within PLACE_RANGE, sit still until it is within WAKE_RANGE or one of them
# is hurt, and are ordinary raiders from then on.
#
#   unplaced --car within PLACE_RANGE--> asleep --car within WAKE_RANGE, or one hurt--> awake

const APRON_END := 5300.0
const BONEYARD_END := 12000.0
const SPIRES_END := 18900.0
const NO_RUINS_BEFORE := 1300.0

const APRON_SCATTER := [["cactus", 4.0], ["deadTree", 3.0], ["rockA", 1.5], ["rockB", 1.0], ["pylon", 0.5], ["wreck", 0.5]]
const BONEYARD_SCATTER := [["wreck", 5.0], ["tireStack", 3.0], ["wall", 2.0], ["rockA", 2.0], ["pylon", 1.0], ["cactus", 1.0]]
const SPIRES_SCATTER := [["rockB", 4.0], ["rockA", 4.0], ["deadTree", 1.0]]
const FADE_SCATTER := [["rockA", 3.0], ["rockB", 2.0], ["deadTree", 2.0], ["cactus", 2.0]]

const POLE := "desert_pole"
const POLE_EVERY := 96.0
const POLE_ACROSS := 7.0
const AVENUE_METRES := 600.0
const CRUMBS_EVERY := 60.0
const CRUMBS_UNTIL := 1500.0
const SIGN_LEAN := 0.6 # radians the railhead's signboard leans back, to face the camera
const CRUMB_PAIRS := 10 # the first this many are pairs: the 600 m of the avenue
const GATE_FIRST := 400.0
const GATE_EVERY := 1260.0
const GATE_COUNT := 20
const GATE_SEARCH := 160.0 # a gate is put at the sharpest bend this near its place
const GATE_NEAR_BLOCK := 600.0 # a roadblock is the gate of its stretch of path
const BLOCK_AT: Array[float] = [7800.0, 12200.0, 16600.0]
const BLOCK_SEARCH := 420.0 # and a roadblock on the straightest ground this near
const BLOCK_GAPS: Array[float] = [9.0, 7.0, 5.5]
const BLOCK_REACH := 44.0
const BLOCK_CREWS := [
	[["truck", 2], ["bike", 4]],
	[["truck", 2], ["drummer", 1], ["bike", 6]],
	[["truck", 3], ["drummer", 1], ["firebike", 6]],
]
const PLACE_RANGE := 400.0
const WAKE_RANGE := 80.0
const BEND_SPAN := 14.0

# Shared by chunk placement and the parked crews, even across biome instances.
static var _spot_seed := 0
static var _spot_origin := Vector2.INF
static var _gate_spots: Dictionary[int, Vector3] = {}
static var _block_spots: Dictionary[int, Vector3] = {}
var _blocks: Array = [] # per roadblock: {"state": 0 unplaced / 1 asleep / 2 awake, "crew": [[enemy, x, z, heading], ...]}
var _block_check := 0.0


# The path's own bends, on top of the corridor's wander (which the Desert
# halves): none in the Apron, bends of about 170 m radius through the
# Boneyard and 130 m through the Spires, easing out again into the Fade.
# With the wander they come to 100 m at the tightest: tools/verify_route.gd
# fails a path that bends tighter than 90 m.
static func path_offset_at(into_x: float) -> float:
	var boneyard := smoothstep(APRON_END, APRON_END + 600.0, into_x) * (1.0 - smoothstep(BONEYARD_END - 500.0, BONEYARD_END + 100.0, into_x))
	var spires := smoothstep(BONEYARD_END - 200.0, BONEYARD_END + 500.0, into_x) * (1.0 - smoothstep(SPIRES_END - 600.0, SPIRES_END + 100.0, into_x))
	return 24.0 * boneyard * sin(into_x / 64.0) + 16.0 * spires * sin(into_x / 45.4 + 1.3)


func features() -> Array:
	var gates: Array = []
	for n in GATE_COUNT:
		var at := GATE_FIRST + GATE_EVERY * float(n)
		var free := true
		for block in BLOCK_AT:
			if absf(at - block) < GATE_NEAR_BLOCK:
				free = false
		if free:
			gates.append(at)
	return [
		# A pole every 96 m on alternate sides, with its arms across the view;
		# out of the first outpost they stand in pairs, as an avenue.
		{"prop": POLE, "every": POLE_EVERY, "first": POLE_EVERY * 0.5, "across": POLE_ACROSS, "alternate": true, "turn": -PI * 0.5},
		{"prop": POLE, "every": POLE_EVERY, "first": POLE_EVERY * 0.5, "to": AVENUE_METRES, "across": -POLE_ACROSS, "alternate": true, "turn": -PI * 0.5},
		# The path pays: scrap on it out of the gate, and beside it after.
		{"call": "crumbs", "every": CRUMBS_EVERY, "first": CRUMBS_EVERY, "to": CRUMBS_UNTIL, "reach": 3.0},
		{"call": "crumbs", "every": 320.0, "first": CRUMBS_UNTIL + 200.0, "across": 9.0, "alternate": true, "reach": 3.0},
		{"call": "gate", "at": gates, "reach": GATE_SEARCH + 30.0},
		{"call": "block", "at": BLOCK_AT, "reach": BLOCK_SEARCH + BLOCK_REACH},
		{"call": "railhead", "line": "rail", "at": [0.0], "reach": 70.0},
	]


func lay_out_chunk(layout: ChunkLayout) -> void:
	var east := layout.x0 + layout.size * 0.5 - Route.biome_x(layout.biome_index)
	var rng := layout.rng
	if east < APRON_END:
		layout.scatter = APRON_SCATTER
		layout.scatter_max = 1
		if east < NO_RUINS_BEFORE:
			layout.ruins_chance = 0.0
	elif east < BONEYARD_END:
		layout.scatter = BONEYARD_SCATTER
		layout.scatter_min = 1
		layout.ruins_chance = 0.14
		# The convoy's leavings: lying scrap twice as often as elsewhere.
		if rng.next() < 0.21:
			var sx := layout.x0 + lerpf(10.0, layout.size - 10.0, rng.next())
			var sz := layout.z0 + lerpf(10.0, layout.size - 10.0, rng.next())
			if layout.fits(sx, sz, 4.0):
				layout.add_scrap(_cluster(sx, sz, 3, 2.2, rng.next() * TAU))
	elif east < SPIRES_END:
		layout.scatter = SPIRES_SCATTER
		layout.scatter_min = 1
		layout.ruins_chance = 0.04
		# Spires taller than the scatter makes them, to throw long shadows
		# at golden hour and to stop a charging Dawn.
		for _i in 2:
			var px := layout.x0 + rng.next() * layout.size
			var pz := layout.z0 + rng.next() * layout.size
			var yaw := rng.next() * TAU
			var scale := lerpf(1.2, 1.9, rng.next())
			if rng.next() < 0.46:
				layout.place("spire", px, pz, yaw, scale)
	else:
		layout.scatter = FADE_SCATTER
		layout.scatter_max = 1
		layout.shrubs *= 3


func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	match row["call"]:
		"crumbs":
			if layout.inside(x, z) and not Route.near_outpost(x, z, 4.0) and not Rails.near_depot(x, z, 4.0):
				# Pairs down the avenue of poles, single pieces on to 1.5 km, and
				# threes after that. (The brief's threes from the start paid a
				# level every 150 m by themselves.)
				var pieces := 3 if row.has("across") else (2 if count < CRUMB_PAIRS else 1)
				layout.add_scrap(_cluster(x, z, pieces, 1.5 if pieces > 1 else 0.0, heading))
		"gate":
			var spot := _spot("gate", count, x, z)
			if spot.is_finite():
				_build_gate(layout, count, spot.x, spot.y, spot.z)
		"block":
			var spot := block_spot(count)
			if spot.is_finite():
				_build_block(layout, count, spot.x, spot.y, spot.z)
		"railhead":
			_build_railhead(layout, x, z, heading)


static func _cluster(x: float, z: float, pieces: int, radius: float, turn: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in pieces:
		var angle := turn + TAU * float(i) / float(pieces)
		points.append(Vector2(x + sin(angle) * radius, z + cos(angle) * radius))
	return points


# --- where the set pieces stand ---

static func _bend_at(along: float) -> float:
	return absf(SimMath.wrap_angle(Route.path_at(along + BEND_SPAN).z - Route.path_at(along - BEND_SPAN).z)) / (BEND_SPAN * 2.0)


# Where the `count`-th gate or roadblock stands, given the place its row
# names: a gate moves to the sharpest bend near by, a roadblock to the
# straightest ground. Found once for a round and remembered, since every
# chunk the piece could reach asks.
func _spot(what: String, count: int, x: float = 0.0, z: float = 0.0) -> Vector3:
	var origin := Route.round_origin()
	if _spot_seed != Route.run_seed or _spot_origin != origin:
		_spot_seed = Route.run_seed
		_spot_origin = origin
		_gate_spots.clear()
		_block_spots.clear()
	var spots := _gate_spots if what == "gate" else _block_spots
	if spots.has(count):
		return spots[count]
	if what == "block":
		var on_path := Route.path_at(Route.biome_along(0) + BLOCK_AT[count])
		x = on_path.x
		z = on_path.y
	var nominal := Route.path_locate(x, z).x
	var best := nominal
	if what == "gate":
		var sharpest := -1.0
		var d := -GATE_SEARCH
		while d <= GATE_SEARCH:
			var bend := _bend_at(nominal + d) - absf(d) * 0.000004 # the nearer of two alike
			if bend > sharpest:
				sharpest = bend
				best = nominal + d
			d += 16.0
	else:
		var straightest := INF
		var d := -BLOCK_SEARCH
		while d <= BLOCK_SEARCH:
			# The maximum can only increase. Stop once this site cannot win.
			var bend := _bend_at(nominal + d)
			if bend < straightest:
				bend = maxf(bend, _bend_at(nominal + d - 36.0))
			if bend < straightest:
				bend = maxf(bend, _bend_at(nominal + d + 36.0))
			if bend < straightest:
				straightest = bend
				best = nominal + d
			d += 28.0
	var at := Route.path_at(best)
	var spot := at
	if Route.near_outpost(at.x, at.y, 90.0) or Rails.near_depot(at.x, at.y, 40.0) or Rails.near_track(at.x, at.y, 30.0):
		spot = Vector3.INF
	spots[count] = spot
	return spot


# The roadblocks of the round, for the raiders that wait behind them.
func block_spot(index: int) -> Vector3:
	return _spot("block", index)


# --- a drift gate on the path ---

# Two obstacles either side of the path with a gap between them, which the
# world makes a drift gate of: wide in the Apron, tighter by stretch.
func _build_gate(layout: ChunkLayout, count: int, x: float, z: float, heading: float) -> void:
	var rng := SimMath.SeededRng.new(int(floor(SimMath.hash2(count * 131 + 17, Route.run_seed) * 4294967296.0)))
	var east := x - Route.biome_x(layout.biome_index)
	var kinds := ["pylons", "rocks"]
	var gap_from := 10.5
	var gap_to := 15.0
	if east >= BONEYARD_END:
		kinds = ["spire", "rocks", "rocks"]
		gap_from = 4.8
		gap_to = 7.0
	elif east >= APRON_END:
		kinds = ["walls", "wallRock", "rocks"]
		gap_from = 6.2
		gap_to = 9.6
	var kind: String = kinds[int(floor(rng.next() * float(kinds.size()))) % kinds.size()]
	var pieces := layout.world._gate_pieces(kind, rng)
	var gap := lerpf(gap_from, gap_to, rng.next())
	var theta := heading + PI * 0.5
	var ux := sin(theta)
	var uz := cos(theta)
	var near: Array = pieces["near"]
	var far: Array = pieces["far"]
	var near_d := -(gap * 0.5 + float(near[3]))
	var far_d := gap * 0.5 + float(far[3])
	layout.world._gate_piece = true
	layout.set_down(near[0], x + ux * near_d, z + uz * near_d, theta - float(near[1]), float(near[2]))
	layout.set_down(far[0], x + ux * far_d, z + uz * far_d, theta + PI - float(far[1]), float(far[2]))
	layout.world._gate_piece = false
	var fx := sin(heading)
	var fz := cos(heading)
	for step: float in [-18.0, -9.0, 0.0, 9.0, 18.0]:
		layout.reserve(x + fx * step, z + fz * step, 8.0)
	layout.reserve(x + ux * near_d, z + uz * near_d, 9.0)
	layout.reserve(x + ux * far_d, z + uz * far_d, 9.0)


# --- a roadblock ---

# A line of walls across the path with one gap on it, wrecks and tyres at its
# ends, and a hoard of scrap behind. The last one's gap is between two spires.
func _build_block(layout: ChunkLayout, index: int, x: float, z: float, heading: float) -> void:
	var gap := BLOCK_GAPS[index]
	var fx := sin(heading)
	var fz := cos(heading)
	var ux := fz
	var uz := -fx
	var world := layout.world
	world._gate_piece = true
	for side: float in [-1.0, 1.0]:
		var wall := 1.1
		var hinge := gap * 0.5
		if index == 2:
			var spire := 1.25
			var reach := 3.45 * spire
			layout.set_down("spire", x + ux * side * (hinge + reach), z + uz * side * (hinge + reach), heading - side * PI * 0.5 - atan2(-0.5, 0.87), spire)
			hinge += reach * 2.0 - 0.6
		else:
			layout.set_down("wall", x + ux * side * (hinge + 4.8 * wall), z + uz * side * (hinge + 4.8 * wall), heading, wall)
			hinge += 9.6 * wall - 0.8
		# A second wall swept back from the end of the first, as a wing.
		var sweep := 0.5
		var wx := ux * side * cos(sweep) + fx * sin(sweep)
		var wz := uz * side * cos(sweep) + fz * sin(sweep)
		var hx := x + ux * side * hinge
		var hz := z + uz * side * hinge
		layout.set_down("wall", hx + wx * 4.8 * wall, hz + wz * 4.8 * wall, heading - side * sweep, wall)
		# A wreck drawn up in front of the line and tyres at the wing's end.
		layout.set_down("wreck", hx - fx * 5.0 - ux * side * 2.0, hz - fz * 5.0 - uz * side * 2.0, heading + side * 0.7, World.WRECK_SCALE)
		var tx := hx + wx * (9.6 * wall + 2.6)
		var tz := hz + wz * (9.6 * wall + 2.6)
		if layout.inside(tx, tz):
			world._place_stack(layout.chunk, Props.TIRE_STACK, Props.TIRE_STACK_FOOTPRINT, tx, tz, heading * 3.0 + side, layout.rng)
	world._gate_piece = false
	# The hoard, behind the line.
	for side: float in [-1.0, 1.0]:
		var sx := x + fx * 15.0 + ux * side * 6.0
		var sz := z + fz * 15.0 + uz * side * 6.0
		if layout.inside(sx, sz):
			layout.add_scrap(_cluster(sx, sz, 4, 1.8, heading))
	for step: float in [-24.0, -12.0, 0.0, 12.0, 24.0]:
		layout.reserve(x + ux * step, z + uz * step, 12.0)
		layout.reserve(x + fx * 20.0 + ux * step, z + fz * 20.0 + uz * step, 12.0)


# --- the railhead ---

# Where the track begins: a buffer stop, a dead handcar on the rails, sand
# drifted over the first of them, and a signboard with the two ways east.
func _build_railhead(layout: ChunkLayout, x: float, z: float, heading: float) -> void:
	var fx := sin(heading)
	var fz := cos(heading)
	_stand(layout, "desert_buffer", x + fx * 1.5, z + fz * 1.5, heading, 1.5, true)
	_stand(layout, "desert_handcar", x + fx * 17.0, z + fz * 17.0, heading, 1.3, false)
	for i in 5:
		var along := 4.0 + 6.0 * float(i)
		var side := 0.7 * sin(float(i) * 2.4)
		var sx := x + fx * along + fz * side
		var sz := z + fz * along - fx * side
		if layout.inside(sx, sz):
			var size := 1.0 + 0.35 * sin(float(i) * 1.7 + 0.4)
			layout.add_mesh("desert_drift", SimMath.sim_transform(sx, DesertTerrain.ground_height(sx, sz), sz, float(i) * 1.9, 0.0, 0.0, size, 1.0, size))
	# The sign stands on the path's side of the track, facing the camera.
	var on_path := Route.nearest_path_point(x, z)
	var toward := (on_path - Vector2(x, z)).normalized()
	var px := x + toward.x * 15.0 - fx * 6.0
	var pz := z + toward.y * 15.0 - fz * 6.0
	if layout.inside(px, pz):
		layout.add_mesh("desert_sign", SimMath.sim_transform(px, DesertTerrain.ground_height(px, pz) - 0.4, pz, 0.0, SIGN_LEAN))
		layout.add_collider(px, pz, 0.6, false)


static func _stand(layout: ChunkLayout, mesh: String, x: float, z: float, yaw: float, radius: float, hard: bool) -> void:
	if not layout.inside(x, z):
		return
	layout.add_mesh(mesh, SimMath.sim_transform(x, DesertTerrain.ground_height(x, z), z, yaw))
	layout.add_collider(x, z, radius, hard)


# --- the roadblocks' raiders ---

func enter(_ctx: BiomeContext) -> void:
	_blocks.clear()
	for _i in BLOCK_AT.size():
		_blocks.append({"state": 0, "crew": []})
	_block_check = 0.0


func exit(_ctx: BiomeContext) -> void:
	for block: Dictionary in _blocks:
		_wake(block)


func update(dt: float, ctx: BiomeContext) -> void:
	for index in _blocks.size():
		var block: Dictionary = _blocks[index]
		if block["state"] != 1:
			continue
		# Asleep: held where they were parked.
		var hurt := false
		for member: Array in block["crew"]:
			var e: EnemySystem.Enemy = member[0]
			if e.life != EnemySystem.LIFE_ACTIVE or e.hp < e.max_hp:
				hurt = true
				continue
			e.x = member[1]
			e.z = member[2]
			e.heading = member[3]
			e.vx = 0.0
			e.vz = 0.0
		var spot := block_spot(index)
		if hurt or ctx.distance_to_car(spot.x, spot.y) < WAKE_RANGE:
			_wake(block)
	_block_check -= dt
	if _block_check > 0.0:
		return
	_block_check = 0.3
	for index in _blocks.size():
		if _blocks[index]["state"] != 0:
			continue
		var spot := block_spot(index)
		if spot.is_finite() and ctx.distance_to_car(spot.x, spot.y) < PLACE_RANGE and ctx.once("desert_block_%d" % index):
			_park_crew(index, spot, ctx)


static func _wake(block: Dictionary) -> void:
	if block["state"] != 1:
		return
	block["state"] = 2
	for member: Array in block["crew"]:
		(member[0] as EnemySystem.Enemy).keep = false
	block["crew"] = []


# Parks a roadblock's raiders behind its line, facing back down the path.
func _park_crew(index: int, spot: Vector3, ctx: BiomeContext) -> void:
	var block: Dictionary = _blocks[index]
	block["state"] = 1
	var fx := sin(spot.z)
	var fz := cos(spot.z)
	var ux := fz
	var uz := -fx
	var facing := spot.z + PI
	var row := 0
	for entry: Array in BLOCK_CREWS[index]:
		var kind: String = entry[0]
		var count: int = entry[1]
		var heavy := kind == "truck" or kind == "drummer"
		for n in count:
			var across := (float(n) - float(count - 1) * 0.5) * (9.0 if heavy else 4.2)
			var back := 12.0 + 8.0 * float(row) + (2.0 if n % 2 == 1 else 0.0)
			var x := spot.x + fx * back + ux * across
			var z := spot.y + fz * back + uz * across
			var e := ctx.spawn(kind, x, z, facing, {"keep": true})
			if e != null:
				e.vx = 0.0
				e.vz = 0.0
				block["crew"].append([e, x, z, facing])
		row += 1


# --- meshes ---

static func decor_meshes() -> Dictionary:
	var kit := ModelKit.new()
	var amber := BiomeProps._self_lit(Color(1.0, 0.62, 0.12), 0.5)
	var rag := Color("#c2472d")
	# The telegraph pole of the scatter, with a rag flag on one arm and an
	# amber reflector at 2 m: by day the line of them shows where the path
	# goes beyond the next dune, and by night the amber dots are the path.
	var pole := kit \
		.cylinder(0.82, 1.05, 0.95, 6, Vector3(0.0, 0.475, 0.0), Palette.CONCRETE_DARK) \
		.cylinder(0.34, 0.56, 9.4, 6, Vector3(0.0, 4.7, 0.0), Palette.DEAD_WOOD, Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(3.2, 0.24, 0.24), Vector3(0.2, 8.3, 0.0), Palette.DEAD_WOOD) \
		.box(Vector3(2.1, 0.2, 0.2), Vector3(0.16, 7.3, 0.0), Palette.DEAD_WOOD) \
		.box(Vector3(0.16, 0.4, 0.16), Vector3(-1.05, 8.56, 0.0), Palette.TEAL) \
		.box(Vector3(0.9, 1.5, 0.06), Vector3(1.35, 7.4, 0.0), rag, Vector3(0.0, 0.0, 0.12)) \
		.box(Vector3(0.7, 0.5, 0.06), Vector3(1.3, 6.5, 0.0), rag.darkened(0.2), Vector3(0.0, 0.0, -0.2)) \
		.cylinder(1.25, 1.25, 0.6, 8, Vector3(0.0, 2.0, 0.0), amber) \
		.build()
	# A buffer stop: two raked rails, a timber beam and a red lamp housing.
	var buffer := kit \
		.box(Vector3(0.22, 1.9, 0.22), Vector3(-0.75, 0.8, 0.3), Palette.RUST_DARK, Vector3(0.5, 0.0, 0.0)) \
		.box(Vector3(0.22, 1.9, 0.22), Vector3(0.75, 0.8, 0.3), Palette.RUST_DARK, Vector3(0.5, 0.0, 0.0)) \
		.box(Vector3(0.2, 1.5, 0.2), Vector3(-0.75, 0.75, 0.9), Palette.RUST) \
		.box(Vector3(0.2, 1.5, 0.2), Vector3(0.75, 0.75, 0.9), Palette.RUST) \
		.box(Vector3(2.6, 0.5, 0.4), Vector3(0.0, 1.35, 0.95), Palette.DEAD_WOOD) \
		.box(Vector3(0.5, 0.5, 0.2), Vector3(0.0, 1.9, 0.95), Palette.RAIDER_RED) \
		.build()
	# A handcar that stopped here for good: deck, four wheels, the pump arm.
	var handcar := kit \
		.box(Vector3(1.9, 0.22, 2.8), Vector3(0.0, 0.62, 0.0), Palette.DEAD_WOOD) \
		.box(Vector3(2.1, 0.16, 0.3), Vector3(0.0, 0.46, 0.95), Palette.METAL_DARK) \
		.box(Vector3(2.1, 0.16, 0.3), Vector3(0.0, 0.46, -0.95), Palette.METAL_DARK) \
		.cylinder(0.62, 0.62, 0.16, 8, Vector3(-0.92, 0.36, 0.95), Palette.RUST_DARK, Vector3(0.0, 0.0, PI * 0.5)) \
		.cylinder(0.62, 0.62, 0.16, 8, Vector3(0.92, 0.36, 0.95), Palette.RUST_DARK, Vector3(0.0, 0.0, PI * 0.5)) \
		.cylinder(0.62, 0.62, 0.16, 8, Vector3(-0.92, 0.36, -0.95), Palette.RUST_DARK, Vector3(0.0, 0.0, PI * 0.5)) \
		.cylinder(0.62, 0.62, 0.16, 8, Vector3(0.92, 0.36, -0.95), Palette.RUST_DARK, Vector3(0.0, 0.0, PI * 0.5)) \
		.box(Vector3(0.22, 1.2, 0.22), Vector3(0.0, 1.3, 0.0), Palette.RUST) \
		.box(Vector3(0.14, 0.14, 2.6), Vector3(0.0, 1.95, 0.1), Palette.RUST_LIGHT, Vector3(0.28, 0.0, 0.0)) \
		.box(Vector3(0.7, 0.1, 0.1), Vector3(0.0, 2.32, 1.35), Palette.METAL) \
		.build()
	# Sand the wind has laid over the first rails.
	var drift := kit.blob(1.0, Vector3(0.0, 0.05, 0.0), Palette.SAND_LIGHT, Vector3(2.6, 0.34, 1.9), 0.18, 31, 2).build()
	# The signboard, read from the south and leaned back to face the camera:
	# a rail that bears away north-east above, a tyre track that runs on east
	# below, each with its arrow.
	var board := Palette.PAPER.darkened(0.08)
	var sign := kit \
		.cylinder(0.3, 0.36, 6.4, 6, Vector3(-3.4, 3.2, 0.0), Palette.DEAD_WOOD) \
		.cylinder(0.3, 0.36, 6.4, 6, Vector3(3.4, 3.2, 0.0), Palette.DEAD_WOOD) \
		.box(Vector3(8.2, 4.6, 0.16), Vector3(0.0, 4.6, 0.0), board) \
		.box(Vector3(8.2, 0.2, 0.26), Vector3(0.0, 6.95, 0.0), Palette.INK) \
		.box(Vector3(8.2, 0.2, 0.26), Vector3(0.0, 2.25, 0.0), Palette.INK) \
		.box(Vector3(8.0, 0.08, 0.06), Vector3(0.0, 4.6, -0.1), Palette.INK) \
		.box(Vector3(4.0, 0.2, 0.06), Vector3(-1.4, 3.75, -0.1), Palette.INK) \
		.box(Vector3(4.0, 0.2, 0.06), Vector3(-1.4, 3.1, -0.1), Palette.INK) \
		.box(Vector3(1.5, 0.3, 0.06), Vector3(2.5, 3.9, -0.1), Palette.INK, Vector3(0.0, 0.0, -0.7)) \
		.box(Vector3(1.5, 0.3, 0.06), Vector3(2.5, 2.95, -0.1), Palette.INK, Vector3(0.0, 0.0, 0.7)) \
		.box(Vector3(1.6, 0.3, 0.06), Vector3(1.6, 3.42, -0.1), Palette.INK) \
		.box(Vector3(3.8, 0.16, 0.06), Vector3(-1.6, 5.5, -0.1), Palette.RUST, Vector3(0.0, 0.0, 0.42)) \
		.box(Vector3(3.8, 0.16, 0.06), Vector3(-1.9, 6.0, -0.1), Palette.RUST, Vector3(0.0, 0.0, 0.42)) \
		.box(Vector3(0.14, 0.7, 0.06), Vector3(-2.9, 5.2, -0.1), Palette.RUST, Vector3(0.0, 0.0, 0.42)) \
		.box(Vector3(0.14, 0.7, 0.06), Vector3(-1.9, 5.63, -0.1), Palette.RUST, Vector3(0.0, 0.0, 0.42)) \
		.box(Vector3(0.14, 0.7, 0.06), Vector3(-0.9, 6.06, -0.1), Palette.RUST, Vector3(0.0, 0.0, 0.42)) \
		.box(Vector3(1.4, 0.3, 0.06), Vector3(2.3, 6.3, -0.1), Palette.RUST, Vector3(0.0, 0.0, -0.3)) \
		.box(Vector3(1.4, 0.3, 0.06), Vector3(2.7, 5.75, -0.1), Palette.RUST, Vector3(0.0, 0.0, 1.14)) \
		.box(Vector3(1.7, 0.3, 0.06), Vector3(1.5, 5.65, -0.1), Palette.RUST, Vector3(0.0, 0.0, 0.42)) \
		.build()
	return {"desert_pole": pole, "desert_buffer": buffer, "desert_handcar": handcar, "desert_drift": drift, "desert_sign": sign}
