class_name SlagRoad
extends BiomeHazard

# Hell's ground: the Slag Road and its lanterns, the four stretches the drive
# runs through, and what the ash does to the tyres.
#
# By metres east of the biome's border:
#
#   the Cooling Shelf    0 - 3 km    Desert density
#   the Boneyard         3 - 9 km    rib rows, bone piles
#   the Wrecking Floor   9 - 15 km   walls of crushed cars, in lanes
#   the Throat          15 - 21 km   slag banks closing in (Biome.open_half_width_at)
#   the Terminus        21 km on     terminus.gd
#
# The meshes and colliders are laid with the chunks. As a hazard this lights
# the lanterns, loosens the grip on ash and slows what drives into a bank.
# Ash banks are a function of the chunk (bank_in), so nothing is remembered.

const P := "hell_"
const LANTERN := P + "lantern"
const BONES := P + "bones"
const SLAG_BANK := P + "slag_bank"
const RIB := P + "rib"
const CRUSHED := P + "crushed"
const ASH_BANK := P + "ash_bank"
const HOT_RAIL := P + "hot_rail"
const DEAD_TRACK := P + "dead_track"
const DEAD_WAGON := P + "dead_wagon"
const DEAD_ENGINE := P + "dead_engine"

const SHELF_END := 3000.0
const BONEYARD_END := 9000.0
const WRECKING_END := 15000.0
const LANTERN_EVERY := 90.0
const LANTERN_ACROSS := 8.0
const LAMP_HEIGHT := 4.3
const LAMP := Color(1.0, 0.66, 0.24)
const RIBS_EVERY := 500.0
const RIB_SPACING := 14.0
const RIB_HALF := 12.0
const WALL_CELL := Vector2(70.0, 50.0)
const WALL_PIECE := 5.0
const WALLS_REACH := 160.0
const HOT_RAIL_EVERY := 8.0
const SIDINGS := 1200.0
const SIDING_GAP := 12.0
const WAGON := 11.0
const BANK_SPEED := 0.7
const ASH_GRIP := 0.15

const SLAG := Color(0.1, 0.075, 0.085)
const SLAG_LIGHT := Color(0.19, 0.14, 0.15)
const OLD_BONE := Color(0.74, 0.66, 0.56)
const BONE_DARK := Color(0.5, 0.42, 0.37)
const IRON := Color(0.17, 0.14, 0.15)
const RUST := Color(0.33, 0.16, 0.11)
const ASH := Color(0.56, 0.5, 0.52)

var lights: HellLights
var beat: HellBeat

var _lanterns: Array[Vector3] = [] # near the car and standing: (x, z, phase)
var _banks: Array[Vector3] = [] # near the car: (x, z, radius)
var _look_again := 0.0
var _plume := 0.0


# Metres east of Hell's west border.
static func east_of(x: float) -> float:
	return x - Route.biome_x(Route.BIOME_ORDER.find("hell"))


static func own_props() -> Dictionary:
	var hook := Props.LooseSpec.new(0.14, 0.3, 2.0, [Vector4(0.0, 0.3, 0.0, 0.3), Vector4(0.0, 2.2, 0.0, 0.3), Vector4(0.0, 4.2, 0.0, 0.4)] as Array[Vector4])
	return {
		LANTERN: Props.PropDef.new(LANTERN, _lantern(), Props._solid(0.4), 1.0, 1.0, true, 0.1, hook, Props.RootSpec.new(8.0, 4.0)),
		BONES: Props.PropDef.new(BONES, _bones(), Props._no_colliders(), 1.0, 1.0, true, 0.0),
		SLAG_BANK: Props.PropDef.new(SLAG_BANK, _slag_bank(), Props._no_colliders(), 1.0, 1.0, true, 0.5),
	}


static func meshes() -> Dictionary:
	return {
		RIB: _rib(), CRUSHED: _crushed(), ASH_BANK: _ash_bank(), HOT_RAIL: _hot_rail(),
		DEAD_TRACK: _dead_track(), DEAD_WAGON: _dead_wagon(), DEAD_ENGINE: _dead_engine(),
	}


# A hurricane lamp on a crook of bone.
static func _lantern() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.tube([Vector3(0.0, -0.4, 0.0), Vector3(-0.1, 1.8, 0.0), Vector3(0.0, 3.9, 0.0), Vector3(0.45, 5.0, 0.0), Vector3(1.05, 5.1, 0.0)], [Vector2(0.24, 0.24), Vector2(0.17, 0.17), Vector2(0.15, 0.15), Vector2(0.12, 0.12), Vector2(0.08, 0.08)], Vector3(0.0, 0.0, 1.0), OLD_BONE, 6)
	kit.blob(0.36, Vector3(0.0, 0.05, 0.0), BONE_DARK, Vector3(1.3, 0.7, 1.3), 0.3, 5)
	kit.box(Vector3(0.06, 0.5, 0.06), Vector3(1.0, 4.85, 0.0), IRON)
	kit.cylinder(0.3, 0.66, 0.24, 7, Vector3(1.0, 4.66, 0.0), IRON)
	kit.cylinder(0.5, 0.56, 0.56, 7, Vector3(1.0, 4.28, 0.0), BiomeProps._self_lit(LAMP, 1.0))
	kit.cylinder(0.66, 0.6, 0.16, 7, Vector3(1.0, 3.94, 0.0), IRON)
	return kit.build()


# A heap of ribs and skulls.
static func _bones() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.blob(0.8, Vector3(0.0, 0.12, 0.0), BONE_DARK, Vector3(1.4, 0.5, 1.3), 0.4, 41)
	kit.blob(0.36, Vector3(0.35, 0.62, 0.3), OLD_BONE, Vector3(0.9, 0.85, 1.2), 0.18, 12)
	kit.blob(0.32, Vector3(-0.5, 0.5, -0.2), OLD_BONE, Vector3(0.9, 0.85, 1.2), 0.18, 14)
	for n in 6:
		var a := TAU * float(n) / 6.0
		kit.cylinder(0.05, 0.15, 1.7, 4, Vector3(sin(a) * 0.55, 0.55, cos(a) * 0.55), OLD_BONE if n % 2 == 0 else BONE_DARK, Vector3(0.9 * cos(a), 0.0, -0.9 * sin(a)))
	return kit.build()


# One 16 m cell of the Throat's banks: tipped slag, still hot in its folds.
static func _slag_bank() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.blob(6.6, Vector3(-1.0, 0.6, 0.0), SLAG, Vector3(1.35, 0.8, 1.3), 0.26, 51, 1)
	kit.blob(4.6, Vector3(3.6, 1.6, -2.0), SLAG_LIGHT, Vector3(1.1, 0.95, 1.15), 0.3, 53, 1)
	kit.blob(3.4, Vector3(-3.4, 3.4, 2.6), SLAG, Vector3(1.2, 0.8, 1.1), 0.3, 57, 1)
	kit.blob(1.6, Vector3(1.4, 3.7, 3.4), BiomeProps._self_lit(Color(0.75, 0.09, 0.05), 0.75), Vector3(1.7, 0.5, 0.8), 0.35, 59)
	return kit.build()


# One rib of something enormous: a stump leaning toward +X.
static func _rib() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.tube([Vector3(-0.3, -1.0, 0.0), Vector3(-0.35, 1.8, 0.0), Vector3(0.1, 4.0, 0.0), Vector3(1.0, 5.6, 0.0), Vector3(1.9, 6.4, 0.0)], [Vector2(1.15, 0.95), Vector2(1.0, 0.8), Vector2(0.85, 0.65), Vector2(0.6, 0.45), Vector2(0.28, 0.2)], Vector3(0.0, 0.0, 1.0), [BONE_DARK, OLD_BONE, OLD_BONE, BONE_DARK], 7)
	kit.blob(1.3, Vector3(-0.3, -0.1, 0.0), SLAG_LIGHT, Vector3(1.3, 0.5, 1.4), 0.3, 61)
	return kit.build()


# Three crushed cars, one on another: a WALL_PIECE of wall along Z.
static func _crushed() -> ArrayMesh:
	var kit := ModelKit.new()
	var paints := [RUST, Color(0.22, 0.2, 0.24), Color(0.36, 0.27, 0.16)]
	for n in 3:
		var y := 0.55 + 1.05 * float(n)
		var twist := 0.1 * float(n - 1)
		var paint: Color = paints[n]
		kit.box(Vector3(2.5, 0.7, 4.9), Vector3(0.12 * float(n - 1), y, 0.0), paint, Vector3(0.0, twist, 0.03 * float(1 - n)))
		kit.box(Vector3(2.1, 0.34, 2.6), Vector3(0.1 * float(n), y + 0.46, -0.2), IRON, Vector3(0.05, twist, 0.0))
		for end: float in [-1.0, 1.0]:
			kit.cylinder(0.8, 0.8, 2.7, 7, Vector3(0.0, y - 0.1, 1.55 * end), Color(0.09, 0.08, 0.09), Vector3(0.0, twist, PI * 0.5))
	kit.box(Vector3(0.5, 0.16, 0.12), Vector3(-0.7, 2.75, 2.5), BiomeProps._self_lit(Color(0.8, 0.2, 0.08), 0.5))
	return kit.build()


# A drift of ash with a radius of 1, to be scaled.
static func _ash_bank() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.blob(1.0, Vector3(0.0, -0.12, 0.0), ASH, Vector3(1.0, 0.3, 0.92), 0.12, 71, 2)
	kit.blob(0.55, Vector3(0.28, 0.0, 0.2), ASH.lightened(0.1), Vector3(1.0, 0.36, 0.9), 0.14, 73, 2)
	return kit.build()


# What a length of the running line wears down here: rails worn white-hot,
# and long bones between the sleepers.
static func _hot_rail() -> ArrayMesh:
	var kit := ModelKit.new()
	var hot := BiomeProps._self_lit(Color(1.0, 0.86, 0.62), 1.0)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.05, HOT_RAIL_EVERY + 0.1), Vector3(Rails.HALF_GAUGE * side, Rails.RAIL_TOP + 0.03, 0.0), hot)
	for n in 3:
		var z := (float(n) - 1.0) * HOT_RAIL_EVERY / 3.0
		kit.cylinder(0.2, 0.2, 3.3, 5, Vector3(0.0, 0.2, z), OLD_BONE, Vector3(0.0, 0.06 * float(n - 1), PI * 0.5))
		for side: float in [-1.0, 1.0]:
			kit.blob(0.24, Vector3(1.65 * side, 0.22, z), OLD_BONE, Vector3(0.9, 0.8, 1.3), 0.2, 5 + n)
	return kit.build()


static func _dead_track() -> ArrayMesh:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.2, 12.0), Vector3(side, 0.24, 0.0), Color(0.3, 0.24, 0.23))
	for n in 6:
		kit.cylinder(0.24, 0.24, 3.2, 5, Vector3(0.0, 0.1, float(n) * 2.0 - 5.0), BONE_DARK, Vector3(0.0, 0.0, PI * 0.5))
	return kit.build()


static func _dead_wagon() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(2.9, 0.5, 10.2), Vector3(0.0, 1.05, 0.0), IRON)
	kit.box(Vector3(2.8, 2.3, 9.8), Vector3(0.0, 2.4, 0.0), RUST)
	kit.box(Vector3(3.0, 0.24, 10.0), Vector3(0.0, 3.6, 0.0), IRON, Vector3(0.0, 0.0, 0.05))
	for n in 5:
		kit.box(Vector3(2.95, 2.2, 0.2), Vector3(0.0, 2.4, float(n) * 2.3 - 4.6), IRON)
	for end: float in [-1.0, 1.0]:
		kit.cylinder(1.1, 1.1, 2.4, 9, Vector3(0.0, 0.62, 3.4 * end), Color(0.1, 0.09, 0.1), Vector3(0.0, 0.0, PI * 0.5))
	kit.blob(1.5, Vector3(0.0, 3.7, 1.0), ASH, Vector3(0.9, 0.25, 2.6), 0.2, 77)
	return kit.build()


static func _dead_engine() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(2.9, 0.6, 10.4), Vector3(0.0, 1.0, 0.0), IRON)
	kit.cylinder(2.6, 2.6, 6.4, 10, Vector3(0.0, 2.6, 1.6), Color(0.13, 0.11, 0.12), Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(2.8, 3.2, 3.0), Vector3(0.0, 2.8, -3.4), RUST)
	kit.cylinder(0.9, 0.6, 1.8, 8, Vector3(0.0, 4.6, 3.8), IRON)
	kit.box(Vector3(2.4, 1.2, 1.0), Vector3(0.0, 0.8, 5.3), OLD_BONE, Vector3(0.4, 0.0, 0.0))
	for n in 4:
		kit.cylinder(1.3, 1.3, 2.6, 9, Vector3(0.0, 0.7, float(n) * 2.4 - 3.4), Color(0.1, 0.09, 0.1), Vector3(0.0, 0.0, PI * 0.5))
	return kit.build()


# --- laid with the chunks ---

static func features() -> Array:
	return [
		{"prop": LANTERN, "every": LANTERN_EVERY, "first": LANTERN_EVERY * 0.5, "across": LANTERN_ACROSS, "alternate": true},
		{"call": "ribs", "every": RIBS_EVERY, "first": 3300.0, "from": SHELF_END, "to": 9900.0, "reach": 160.0},
		{"call": "hot_rail", "line": "rail", "every": HOT_RAIL_EVERY, "reach": 2.0},
	]


static func lay_out(layout: ChunkLayout) -> void:
	var east := east_of(layout.x0 + layout.size * 0.5)
	var h := SimMath.hash2(int(floor(layout.x0 / 64.0)) * 13 + 5, int(floor(layout.z0 / 64.0)) * 7 + 3)
	layout.brush = 1 + int(h * 40.0) % 3 if h < 0.3 else 0
	if east < SHELF_END:
		layout.scatter_min = 0
		layout.scatter_max = 2
	elif east < BONEYARD_END:
		layout.brush = 1 + int(h * 40.0) % 4 if h < 0.6 else 0
	elif east < WRECKING_END:
		layout.scatter = [["wreck", 7.0], ["rockA", 1.5], ["rockB", 1.0], ["tireStack", 3.0], ["cactus", 1.0], ["wall", 1.0]]
		layout.scatter_min = 0
		layout.scatter_max = 1
		layout.ruins_chance = 0.0
		_wreck_walls(layout)
	else:
		layout.ruins_chance = 0.0
		layout.scatter_max = 2
	var bank := bank_in(int(floor(layout.x0 / layout.size)), int(floor(layout.z0 / layout.size)))
	if bank.z > 0.0:
		layout.reserve(bank.x, bank.y, bank.z)
		var y := DesertTerrain.ground_height(bank.x, bank.y)
		layout.add_mesh(ASH_BANK, SimMath.sim_transform(bank.x, y, bank.y, h * 9.0, 0.0, 0.0, bank.z, bank.z * 0.8, bank.z))
	if Route.rail_distance(layout.x0 + 32.0, layout.z0 + 32.0) < 90.0:
		_sidings(layout)


# The ash bank in a chunk: (x, z, radius), with radius 0 where there is none.
static func bank_in(cx: int, cz: int) -> Vector3:
	if SimMath.hash2(cx * 31 + 7, cz * 17 + 11) > 0.25:
		return Vector3.ZERO
	var x := (float(cx) + 0.2 + 0.6 * SimMath.hash2(cx, cz * 3 + 1)) * 64.0
	var z := (float(cz) + 0.2 + 0.6 * SimMath.hash2(cx * 5 + 2, cz)) * 64.0
	var east := east_of(x)
	if east < 300.0 or east > WRECKING_END or Route.near_path(x, z, 14.0) or Route.rail_distance(x, z) < 14.0:
		return Vector3.ZERO
	if Route.near_outpost(x, z, 10.0) or Rails.near_depot(x, z, 8.0):
		return Vector3.ZERO
	return Vector3(x, z, 3.0 + 2.2 * SimMath.hash2(cx * 11, cz * 5 + 9))


static func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	match row["call"]:
		"ribs":
			_rib_row(layout, count)
		"hot_rail":
			if layout.inside(x, z) and not Route.near_outpost(x, z, -8.0):
				var ahead := Vector2(x + sin(heading) * 4.0, z + cos(heading) * 4.0)
				var behind := Vector2(x - sin(heading) * 4.0, z - cos(heading) * 4.0)
				var low := DesertTerrain.ground_height(behind.x, behind.y)
				var high := DesertTerrain.ground_height(ahead.x, ahead.y)
				layout.add_mesh(HOT_RAIL, SimMath.sim_transform(x, (low + high) * 0.5, z, heading, -atan2(high - low, 8.0)))


# Two lines of rib stumps, RIB_HALF either side of a line that keeps pace
# with the path: down the middle of it in one of three, beside it otherwise.
static func _rib_row(layout: ChunkLayout, count: int) -> void:
	var middle := Route.biome_along(layout.biome_index) + 3300.0 + RIBS_EVERY * float(count) + 120.0 * SimMath.hash2(count, 21)
	var length := lerpf(60.0, 200.0, SimMath.hash2(count, 22))
	var side := 1.0 if SimMath.hash2(count, 23) < 0.5 else -1.0
	var off := 0.0 if count % 3 == 1 else side * lerpf(26.0, 40.0, SimMath.hash2(count, 24))
	var stumps := int(length / RIB_SPACING)
	for n in stumps:
		var on := Route.path_at(middle + (float(n) - float(stumps - 1) * 0.5) * RIB_SPACING)
		for flank: float in [-1.0, 1.0]:
			# One in seven has fallen.
			if SimMath.hash2(count * 37 + n, 25 if flank < 0.0 else 26) < 0.14:
				continue
			var across := off + RIB_HALF * flank
			var x := on.x + cos(on.z) * across
			var z := on.y - sin(on.z) * across
			if not layout.inside(x, z) or Route.near_path(x, z, 3.0) or Route.rail_distance(x, z) < 9.0 or Route.near_outpost(x, z, 6.0) or Rails.near_depot(x, z, 4.0):
				continue
			var size := lerpf(0.9, 1.15, SimMath.hash2(count * 41 + n, 27))
			# It leans in over the row: its own +X is the way to the middle.
			layout.add_mesh(RIB, SimMath.sim_transform(x, DesertTerrain.ground_height(x, z), z, on.z + (0.0 if flank < 0.0 else PI), 0.0, 0.0, size, size, size))
			layout.add_collider(x, z, 1.1 * size, true, true)
			layout.reserve(x, z, 5.0)


# The Wrecking Floor: walls of crushed cars on a grid of WALL_CELL laid along
# the path, so they make lanes and crossings, with a gap in every wall. The
# lane the path runs down is left clear.
static func _wreck_walls(layout: ChunkLayout) -> void:
	if absf(layout.across) > WALLS_REACH + 50.0:
		return
	var base := Route.biome_along(layout.biome_index)
	var from := layout.along - base - 60.0
	var to := layout.along - base + 60.0
	for row in range(int(floor(from / WALL_CELL.x)), int(floor(to / WALL_CELL.x)) + 1):
		for lane in range(-3, 4):
			var seed_a := row * 53 + lane * 7
			# A wall along the lane, on the line between it and the next.
			var line := (float(lane) - 0.5) * WALL_CELL.y
			var length := lerpf(30.0, 55.0, SimMath.hash2(seed_a, 31))
			var skew := (SimMath.hash2(seed_a, 32) - 0.5) * 0.3
			if SimMath.hash2(seed_a, 33) < 0.8:
				_wall(layout, base + (float(row) + 0.5) * WALL_CELL.x, line, length, 0.0, skew)
			# And one across it, but never across the path's own lane.
			if lane != 0 and SimMath.hash2(seed_a, 34) < 0.45:
				_wall(layout, base + float(row) * WALL_CELL.x, float(lane) * WALL_CELL.y, 32.0, PI * 0.5, skew)


static func _wall(layout: ChunkLayout, along: float, across: float, length: float, turn: float, skew: float) -> void:
	var on := Route.path_at(along)
	var cx := on.x + cos(on.z) * across
	var cz := on.y - sin(on.z) * across
	if cx < layout.x0 - 34.0 or cx > layout.x0 + layout.size + 34.0 or cz < layout.z0 - 34.0 or cz > layout.z0 + layout.size + 34.0:
		return
	var heading := on.z + turn + skew
	var pieces := int(length / WALL_PIECE)
	for n in pieces:
		var step := (float(n) - float(pieces - 1) * 0.5) * WALL_PIECE
		var x := cx + sin(heading) * step
		var z := cz + cos(heading) * step
		if not layout.inside(x, z) or Route.near_path(x, z, 12.0) or Route.rail_distance(x, z) < 11.0 or Rails.near_depot(x, z, 12.0) or Route.near_outpost(x, z, 10.0):
			continue
		var tall := lerpf(0.85, 1.15, SimMath.hash2(int(x), int(z)))
		layout.add_mesh(CRUSHED, SimMath.sim_transform(x, DesertTerrain.ground_height(x, z) - 0.15, z, heading + (PI if n % 2 == 0 else 0.0), 0.0, 0.0, 1.0, tall, 1.0))
		layout.add_collider(x, z, 1.9, true, n == 0 or n == pieces - 1)


# The rail yard outside the Terminus: tracks either side of the running line,
# with dead trains on them to thread between.
static func _sidings(layout: ChunkLayout) -> void:
	var stop := Route.rail_length()
	var here := Route.rail_locate(layout.x0 + 32.0, layout.z0 + 32.0).x
	if here < stop - SIDINGS - 50.0:
		return
	for track: float in [-2.0, -1.0, 1.0, 2.0]:
		var n := int(floor((here - 60.0) / 12.0))
		while float(n) * 12.0 < here + 60.0:
			var along := float(n) * 12.0
			n += 1
			if along < stop - SIDINGS or along > stop - 40.0:
				continue
			var on := Route.rail_at(along)
			var across := track * SIDING_GAP
			var x := on.x + cos(on.z) * across
			var z := on.y - sin(on.z) * across
			if not layout.inside(x, z) or Route.near_outpost(x, z, 14.0) or Route.near_path(x, z, 14.0) or Route.blocked_at(x, z):
				continue
			var y := DesertTerrain.ground_height(x, z)
			layout.add_mesh(DEAD_TRACK, SimMath.sim_transform(x, y, z, on.z))
			# Trains of three to six cars with two or three lengths between.
			var place := posmod(n + int(track) * 3, 8)
			if place >= 3 + posmod(n / 8 + int(track), 3):
				continue
			layout.add_mesh(DEAD_ENGINE if place == 0 and posmod(n / 8, 2) == 0 else DEAD_WAGON, SimMath.sim_transform(x, y, z, on.z))
			layout.reserve(x, z, 8.0)
			for end: float in [-3.4, 0.0, 3.4]:
				layout.add_collider(x + sin(on.z) * end, z + cos(on.z) * end, 1.7)


# --- what it does ---

func enter(ctx: BiomeContext) -> void:
	_look_again = 0.0
	ctx.world.on_brush_shredded = _on_bones.bind(ctx)


func exit(ctx: BiomeContext) -> void:
	ctx.world.on_brush_shredded = Callable()


func _on_bones(x: float, z: float, ctx: BiomeContext) -> void:
	var loud := ctx.loudness(x, z)
	ctx.audio.crunch(0.5 * loud, loud)
	ctx.dust(x, z, 1.0, 6, 3.0)
	ctx.gibs.burst("camel", x, z, randf() * TAU, ctx.car.vx * 0.4, ctx.car.vz * 0.4, 0.0, 0.0, 0.5, false)
	if randf() < 0.3:
		ctx.drop_scrap(x, z, 1, 1.0)


# 0 on the road and on the plate, 1 on open ash.
static func ash_under(x: float, z: float) -> float:
	if Route.near_outpost(x, z, 0.0):
		return 0.0
	return SimMath.saturate((Route.path_distance(x, z) - 6.0) / 2.0)


func update(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	_look_again -= dt
	if _look_again <= 0.0:
		_look_again = 0.4
		_look_round(ctx)
	var loose := HellBeat.ash_at(ctx.time)
	if loose > 0.0:
		ctx.car_mods.scale_grip(1.0 - ASH_GRIP * loose * ash_under(car.x, car.z))
	for bank in _banks:
		var reach := bank.z * 0.85
		if ctx.distance_to_car(bank.x, bank.y) < reach:
			ctx.car_mods.scale_top_speed(BANK_SPEED)
			ctx.car_mods.scale_engine(0.8)
			_plume -= dt
			if _plume <= 0.0 and car.speed > 5.0:
				_plume = 0.05
				ctx.dust(car.x, car.z, 1.2, 3, 4.0)
		for e in ctx.enemies.active:
			if absf(e.x - bank.x) < reach and absf(e.z - bank.y) < reach:
				var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
				var most := (e.spec as EnemySystem.EnemySpec).speed * BANK_SPEED
				if speed > most:
					e.vx *= most / speed
					e.vz *= most / speed


func _look_round(ctx: BiomeContext) -> void:
	var car := ctx.car
	_banks.clear()
	var cx := int(floor(car.x / 64.0))
	var cz := int(floor(car.z / 64.0))
	for ix in range(cx - 1, cx + 2):
		for iz in range(cz - 1, cz + 2):
			var bank := bank_in(ix, iz)
			if bank.z > 0.0:
				_banks.append(bank)
	_lanterns.clear()
	var base := Route.biome_along(Route.BIOME_ORDER.find("hell"))
	var along := Route.path_locate(car.x, car.z).x - base
	for n in range(maxi(0, int((along - 130.0) / LANTERN_EVERY)), int((along + 150.0) / LANTERN_EVERY) + 1):
		var on := Route.path_at(base + LANTERN_EVERY * (float(n) + 0.5))
		var across := LANTERN_ACROSS if n % 2 == 0 else -LANTERN_ACROSS
		var x := on.x + cos(on.z) * across
		var z := on.y - sin(on.z) * across
		# Out once it has been knocked down.
		if not ctx.world.obstacles_near(x, z, 0.6).is_empty():
			_lanterns.append(Vector3(x + cos(on.z), z - sin(on.z), float(n)))


func draw(time_s: float, ctx: BiomeContext) -> void:
	var guttering := ctx.time > HellBeat.SEIZING_AT and ctx.time < HellBeat.COLD_AT
	for lamp in _lanterns:
		var strength := 0.92 + 0.08 * sin(time_s * 7.0 + lamp.z * 2.4)
		if guttering:
			strength *= 0.35 + 0.65 * SimMath.hash2(int(time_s * 9.0), int(lamp.z))
		lights.glow(lamp.x, ctx.ground(lamp.x, lamp.y) + LAMP_HEIGHT, lamp.y, LAMP * (0.75 * strength), 4.4)
		lights.pool(lamp.x, lamp.y, 9.0, Color(0.34, 0.17, 0.05) * strength)
