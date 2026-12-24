class_name BiomeRainforest
extends Biome

# The Rainforest. Brief: design/biomes/rainforest.md.
#
# A 9 m dirt path winds through forest. On it the car is flat out; off it
# every bush the car ploughs through costs speed, a little in open forest
# and a lot in thicket, while tyre smoke hangs longer under the trees. So
# the slow ground is where the car's weapon is strongest. What stands where
# is RainforestCover's map, and the rest of the biome lives beside this file
# in scripts/biomes/rainforest/.

const Cover := preload("res://scripts/biomes/rainforest/forest_cover.gd")
const ForestProps := preload("res://scripts/biomes/rainforest/forest_props.gd")

# Plants per square metre, by cover: brush (costs speed), ferns (cost
# nothing), canopy trees (break, at a price) and giant trees (never break).
const BRUSH_VERGE := 0.004
const BRUSH_OPEN := 0.012
const BRUSH_THICKET := 0.045
const FERNS_OPEN := 0.012
const FERNS_THICKET := 0.02
const CANOPY_OPEN := 0.002
const CANOPY_THICKET := 0.003
const CANOPY_BY_TRAIL := 0.012
const GIANT_OPEN := 0.001
const GIANT_THICKET := 0.0012
# Trees keep this far from the path's centre line. South of the path they
# stand between the camera and the dirt, so they keep further off.
const CANOPY_CLEAR := 10.0
const CANOPY_CLEAR_SOUTH := 13.0
const GIANT_CLEAR := 14.0
const GIANT_CLEAR_SOUTH := 24.0
const GIANT_SCALE := Vector2(0.9, 1.2)

const ROADBLOCK_GAP := 6.0
const ROADBLOCKS := [1900.0, 4700.0, 7600.0, 10400.0, 13300.0, 16100.0, 19000.0, 22000.0]

var cover := Cover.new()


func _init() -> void:
	id = "rainforest"
	title = "Rainforest"
	underground = false

	# The ground. Rocks and the odd wreck come from the stock scatter; every
	# plant is set down by lay_out_chunk() from the cover map.
	scatter = [["rockA", 2.0], ["rockB", 2.0], ["wreck", 0.6]]
	scatter_min = 0
	scatter_max = 2
	pebbles = 6
	shrubs = 0
	brush = 0
	ruins_chance = 0.0
	gate_chance = 0.05
	gates_between_obstacles = false

	brush_prop = "bush"
	brush_scale = Vector2(0.9, 1.5)
	brush_radius = ForestProps.BUSH_RADIUS
	brush_drag = 0.1

	path_half_width = Cover.PATH_HALF_WIDTH
	path_sweep = 0.6
	path_wander = 1.3

	features = [
		{"prop": "marker", "every": 40.0, "first": 20.0, "across": 5.5, "alternate": true},
		{"prop": "foxfire", "every": 25.0, "first": 8.0, "across": 5.1, "alternate": true},
		{"call": "roadblock", "at": ROADBLOCKS, "reach": 8.0},
		{"call": "camp", "every": Cover.CAMP_EVERY, "first": Cover.CAMP_FIRST, "reach": 700.0},
		{"prop": "stump", "line": "rail", "every": 21.0, "first": 6.0, "across": 12.5, "alternate": true},
	]


func own_props() -> Dictionary:
	return ForestProps.defs()


# --- the ground ---

func lay_out_chunk(layout: ChunkLayout) -> void:
	cover.biome_index = layout.biome_index
	var cx := int(floor(layout.x0 / Cover.CHUNK))
	var cz := int(floor(layout.z0 / Cover.CHUNK))
	var grid := cover.grid_of(cx, cz)
	var south := cover.offsets_of(cx, cz)
	var rng := layout.rng
	var cleared := cover.logged_out(layout.x0 + layout.size * 0.5)
	var cell := Cover.CELL
	var area := cell * cell
	var any_forest := false
	for iz in Cover.SIDE:
		for ix in Cover.SIDE:
			var kind: int = grid[iz * Cover.SIDE + ix]
			if kind == Cover.PATH or kind == Cover.CUT or kind == Cover.CAMP or kind == Cover.TRAIL:
				continue
			var x := layout.x0 + float(ix) * cell
			var z := layout.z0 + float(iz) * cell
			var off: float = south[iz * Cover.SIDE + ix]
			var thick := kind == Cover.THICKET
			var wooded := thick or kind == Cover.OPEN
			any_forest = any_forest or wooded

			var bushes := BRUSH_VERGE
			var ferns := 0.004
			if wooded:
				bushes = BRUSH_THICKET if thick else BRUSH_OPEN
				ferns = FERNS_THICKET if thick else FERNS_OPEN
			elif kind == Cover.GLADE:
				bushes = 0.0
			for _i in int(floor(bushes * area + rng.next())):
				layout.add_brush(x + rng.next() * cell, z + rng.next() * cell, lerpf(brush_scale.x, brush_scale.y, rng.next()), rng.next() * TAU)
			for _i in int(floor(ferns * area + rng.next())):
				var fx := x + rng.next() * cell
				var fz := z + rng.next() * cell
				var size := lerpf(0.9, 1.7, rng.next())
				layout.add_mesh("fern", SimMath.sim_transform(fx, DesertTerrain.ground_height(fx, fz), fz, rng.next() * TAU, 0.0, 0.0, size, size, size))

			if not wooded:
				continue
			# Trees. A game trail has them right at its edges.
			var by_trail := _beside_trail(grid, ix, iz)
			var canopy := CANOPY_BY_TRAIL if by_trail else (CANOPY_THICKET if thick else CANOPY_OPEN)
			if rng.next() < canopy * area and (absf(off) > CANOPY_CLEAR_SOUTH or (off < 0.0 and -off > CANOPY_CLEAR)):
				layout.place("stump" if cleared else "deadTree", x + rng.next() * cell, z + rng.next() * cell, rng.next() * TAU)
			var giant := GIANT_THICKET if thick else GIANT_OPEN
			if not by_trail and rng.next() < giant * area and (absf(off) > GIANT_CLEAR_SOUTH or (off < 0.0 and -off > GIANT_CLEAR)):
				if cleared:
					layout.place("stump", x + rng.next() * cell, z + rng.next() * cell, rng.next() * TAU, 2.6)
				else:
					layout.place("spire", x + rng.next() * cell, z + rng.next() * cell, rng.next() * TAU, lerpf(GIANT_SCALE.x, GIANT_SCALE.y, rng.next()))
	if not any_forest:
		layout.scatter_max = 1


func _beside_trail(grid: PackedByteArray, ix: int, iz: int) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var jx := ix + dx
			var jz := iz + dz
			if jx >= 0 and jx < Cover.SIDE and jz >= 0 and jz < Cover.SIDE and grid[jz * Cover.SIDE + jx] == Cover.TRAIL:
				return true
	return false


func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	match String(row["call"]):
		"roadblock":
			_place_roadblock(layout, x, z, heading)
		"camp":
			_place_camp(layout, count)


# Two log piles across the path with a gap between them that pays as a drift
# gate. The verges are open: a driver who does not fancy the gap goes round.
func _place_roadblock(layout: ChunkLayout, x: float, z: float, heading: float) -> void:
	if Route.near_outpost(x, z, 30.0) or Rails.near_track(x, z, 20.0):
		return
	var out := ROADBLOCK_GAP * 0.5 + ForestProps.LOG_PILE_RADIUS
	for side: float in [-1.0, 1.0]:
		var px := x + cos(heading) * out * side
		var pz := z - sin(heading) * out * side
		if not layout.inside(px, pz):
			continue
		layout.add_mesh("logPile", SimMath.sim_transform(px, DesertTerrain.ground_height(px, pz), pz, heading + PI * 0.5 + 0.12 * side))
		layout.add_collider(px, pz, ForestProps.LOG_PILE_RADIUS, true, true)
		layout.reserve(px, pz, 6.0)


# A logging camp: a glade off the path at the end of a spur, with stumps, log
# piles, a shack and scrap left lying.
func _place_camp(layout: ChunkLayout, count: int) -> void:
	cover.biome_index = layout.biome_index
	if count >= cover.camp_count():
		return
	var site := cover.camp(count)
	var x := site.x
	var z := site.y
	if x + 26.0 < layout.x0 or x - 26.0 >= layout.x0 + layout.size or z + 26.0 < layout.z0 or z - 26.0 >= layout.z0 + layout.size:
		return
	if Route.near_outpost(x, z, 40.0) or Rails.near_track(x, z, 34.0) or Rails.near_depot(x, z, 30.0):
		return
	var rng := SimMath.SeededRng.new(int(floor(SimMath.hash2(count * 31 + 7, 1013) * 4294967296.0)))
	var toward := atan2(site.z - x, site.w - z) # heading from the camp to the path
	layout.reserve(x, z, Cover.CAMP_RADIUS)
	# The shack stands at the back, the piles to either side, so the spur
	# drives straight in to the scrap.
	var back_x := x - sin(toward) * 11.0
	var back_z := z - cos(toward) * 11.0
	layout.set_down("shack", back_x, back_z, toward, 1.05)
	for side: float in [-1.0, 1.0]:
		var px := x + cos(toward) * 10.0 * side - sin(toward) * 1.5
		var pz := z - sin(toward) * 10.0 * side - cos(toward) * 1.5
		if layout.inside(px, pz):
			layout.add_mesh("logPile", SimMath.sim_transform(px, DesertTerrain.ground_height(px, pz), pz, toward + 0.3 * side))
			layout.add_collider(px, pz, ForestProps.LOG_PILE_RADIUS, true)
	var stumps := 12 + int(floor(rng.next() * 9.0))
	for i in stumps:
		var bearing := rng.next() * TAU
		var out := lerpf(12.0, Cover.CAMP_RADIUS + 3.0, rng.next())
		var sx := x + sin(bearing) * out
		var sz := z + cos(bearing) * out
		# Keep the way in clear.
		if absf(Cover._off_segment(sx, sz, site.x, site.y, site.z, site.w)) < 4.0 and Cover._along_segment(sx, sz, site) > -1.0:
			continue
		if layout.inside(sx, sz):
			layout.set_down("stump", sx, sz, bearing, lerpf(1.0, 1.8, rng.next()))
	if rng.next() < 0.4:
		var wx := x + cos(toward) * -5.0 - sin(toward) * 6.0
		var wz := z - sin(toward) * -5.0 - cos(toward) * 6.0
		layout.set_down("wreck", wx, wz, rng.next() * TAU)
	if layout.inside(x, z):
		var scrap := PackedVector2Array()
		var pieces := 5 + int(floor(rng.next() * 2.0))
		for i in pieces:
			var bearing := float(i) / float(pieces) * TAU + rng.next() * 0.5
			scrap.append(Vector2(x + sin(bearing) * 3.2, z + cos(bearing) * 3.2))
		layout.add_scrap(scrap)


# --- raiders, hazards and the nemesis ---

func raiders() -> void:
	pass
