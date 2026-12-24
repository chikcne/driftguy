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
const BRUSH_OPEN := 0.009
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
	brush_scale = Vector2(0.8, 1.4)
	brush_radius = ForestProps.BUSH_HIT_RADIUS
	brush_drag = 0.075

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

# How much of its speed each kind keeps in thicket (in open forest it loses
# three tenths as much, and on the path, a verge, a glade, a trail or the
# cutting nothing). Road raiders are fast on the dirt and slow off it; the
# forest's own keep nearly all of it. Kinds not listed are not slowed.
const COVER_FACTOR := {
	"rainforest_trailbike": 0.9,
	"rainforest_swampbuggy": 0.85,
	"rainforest_logtruck": 0.9,
	"rainforest_burncrew": 0.7,
	"rainforest_tapper": 0.9,
	"bike": 0.5,
	"interceptor": 0.45,
	"drummer": 0.6,
	"carrier": 0.6,
	"hoarder": 0.5,
}
const COVER_EASE := 6.0 # the share of the excess speed shed in a second
const COVER_EVERY := 3 # frames between looks at one raider

const TAPPER_RANGE := Vector2(7.0, 27.0)
const TAPPER_COOLDOWN := Vector2(4.5, 6.5)
const TAPPER_FLIGHT := 0.95
const LATEX_RADIUS := 3.2
const LATEX_SECONDS := 6.0
const LATEX_DAMAGE := 5.0
const BURN_SECONDS := 3.0
const FELLER_SWATHE := 4.0
const LOG_TRUCK_SPILL := 3
const BRUSH_TUG := 0.32 # radians a second of yaw a bush gives the car, toward its side
const CUTAWAY_RADIUS := 12.0

var floor := RainforestFloor.new()
var _frame := 0
var _tug := 0.0
var _last_roadblock := -1


func raiders() -> void:
	hazards = [floor]

	variants = [
		{
			"id": "rainforest_trailbike", "of": "bike", "name": "Trail Bikes",
			"hp": 9.0 / 8.0, "speed": 22.0 / 24.0,
			"tint": Color(0.62, 0.78, 0.5),
		},
		{
			"id": "rainforest_swampbuggy", "of": "buggy", "name": "Swamp Buggies",
			"hp": 32.0 / 26.0, "speed": 17.0 / 18.2, "mass": 0.75 / 0.6,
			"tint": Color(0.55, 0.7, 0.55),
			"parts": func(kit: ModelKit) -> void:
				# A snorkel and a rack of jerrycans.
				kit.box(Vector3(0.14, 1.1, 0.14), Vector3(0.62, 1.5, 0.3), Color(0.16, 0.18, 0.16))
				kit.box(Vector3(0.9, 0.32, 0.5), Vector3(0.0, 1.25, -0.95), Color(0.5, 0.42, 0.16)),
		},
		{
			"id": "rainforest_logtruck", "of": "truck", "name": "Log Trucks",
			"hp": 120.0 / 110.0,
			"parts": func(kit: ModelKit) -> void:
				ForestProps.add_log(kit, 3.6, 0.5, Vector3(-0.45, 2.0, -1.0))
				ForestProps.add_log(kit, 3.6, 0.5, Vector3(0.45, 2.0, -1.0))
				ForestProps.add_log(kit, 3.4, 0.46, Vector3(0.0, 2.42, -1.0)),
		},
		{
			"id": "rainforest_burncrew", "of": "bomber", "name": "Burn Crews",
			"tint": Color(1.0, 0.72, 0.45),
		},
		{
			"id": "rainforest_tapper", "of": "bike", "name": "Tappers",
			"hp": 14.0 / 8.0, "speed": 22.5 / 24.0, "scrap": 2.2,
			"tint": Color(1.25, 1.22, 1.05),
			"parts": func(kit: ModelKit) -> void:
				# Two latex pots slung over the back wheel.
				kit.blob(0.3, Vector3(0.38, 0.95, -0.7), Color(0.95, 0.94, 0.86), Vector3.ONE, 0.2, 3, 0)
				kit.blob(0.3, Vector3(-0.38, 0.95, -0.7), Color(0.95, 0.94, 0.86), Vector3.ONE, 0.2, 5, 0),
			"think": _tapper_think,
		},
		{
			"id": "rainforest_toad", "of": "camel", "name": "Toads",
			"hp": 160.0 / 190.0,
			"traits": {"keep_near": 14.0, "keep_far": 28.0},
			"tint": Color(0.5, 0.85, 0.42),
		},
		{
			"id": "rainforest_peccary", "of": "scarab", "name": "Stampedes",
			"hp": 11.0 / 9.0, "speed": 26.0 / 29.0, "mass": 0.4 / 0.25,
			"tint": Color(0.62, 0.46, 0.36),
			"scale": 1.25,
		},
		{
			"id": "rainforest_feller", "of": "rig", "name": "The Feller",
			"hp": 1000.0 / 900.0,
			"colors": {Palette.RAIDER_RED: Color(0.93, 0.72, 0.1), Palette.RAIDER_YELLOW: Color(0.2, 0.2, 0.2)},
			"parts": func(kit: ModelKit) -> void:
				# The saw head on its boom.
				kit.box(Vector3(0.4, 0.4, 3.2), Vector3(0.0, 2.6, 3.4), Color(0.93, 0.72, 0.1), Vector3(-0.25, 0.0, 0.0))
				kit.cylinder(2.2, 2.2, 0.16, 10, Vector3(0.0, 1.5, 5.0), Color(0.75, 0.76, 0.78), Vector3(0.0, 0.0, PI * 0.5)),
			"think": _feller_think,
		},
	]

	# One row a minute. The field is half the Desert's: in a forest of trunks
	# smoke is far more lethal, and the specials and the trees take the rest
	# of the room under the cap. It dips for the log trucks at 5:00 and at
	# dusk, when the trees start to walk, and from 24:00 the raiders begin to
	# leave the forest to them.
	waves = [
		[3, [["rainforest_trailbike", 1.0]]],
		[10, [["rainforest_trailbike", 4.0], ["bike", 1.0]]],
		[18, [["rainforest_trailbike", 3.0], ["bike", 2.0], ["rainforest_swampbuggy", 1.0]]],
		[26, [["bike", 3.0], ["rainforest_swampbuggy", 2.0], ["rainforest_burncrew", 0.6]]],
		[34, [["rainforest_trailbike", 4.0], ["rainforest_swampbuggy", 2.0], ["rainforest_burncrew", 0.7]]],
		[28, [["rainforest_swampbuggy", 3.0], ["rainforest_logtruck", 1.5], ["rainforest_burncrew", 0.6]]],
		[42, [["rainforest_trailbike", 5.0], ["bike", 2.0], ["rainforest_burncrew", 0.8]]],
		[50, [["rainforest_trailbike", 3.0], ["rainforest_swampbuggy", 2.0], ["rainforest_logtruck", 1.0]]],
		[44, [["rainforest_swampbuggy", 3.0], ["rainforest_logtruck", 2.0]]],
		[48, [["rainforest_swampbuggy", 3.0], ["rainforest_trailbike", 2.0], ["rainforest_logtruck", 1.0], ["rainforest_burncrew", 0.4]]],
		[60, [["rainforest_trailbike", 5.0], ["bike", 2.0], ["rainforest_swampbuggy", 1.0]]],
		[54, [["rainforest_trailbike", 3.0], ["rainforest_swampbuggy", 3.0], ["rainforest_logtruck", 1.0], ["rainforest_burncrew", 0.8]]],
		[44, [["rainforest_trailbike", 3.0], ["rainforest_swampbuggy", 2.0]]],
		[54, [["rainforest_trailbike", 4.0], ["rainforest_swampbuggy", 2.0], ["rainforest_logtruck", 1.0], ["rainforest_burncrew", 0.7]]],
		[62, [["rainforest_trailbike", 4.0], ["bike", 2.0], ["interceptor", 1.0]]],
		[56, [["rainforest_swampbuggy", 2.0], ["rainforest_logtruck", 2.0], ["interceptor", 2.0]]],
		[70, [["rainforest_trailbike", 5.0], ["rainforest_swampbuggy", 2.0], ["rainforest_burncrew", 1.0]]],
		[76, [["rainforest_trailbike", 3.0], ["rainforest_swampbuggy", 2.0], ["interceptor", 2.0], ["rainforest_burncrew", 0.7]]],
		[68, [["rainforest_swampbuggy", 3.0], ["rainforest_logtruck", 2.0], ["interceptor", 1.0]]],
		[80, [["rainforest_trailbike", 4.0], ["rainforest_swampbuggy", 2.0], ["rainforest_logtruck", 1.0], ["interceptor", 1.0]]],
		[72, [["rainforest_trailbike", 5.0], ["rainforest_swampbuggy", 2.0], ["rainforest_burncrew", 1.0]]],
		[80, [["rainforest_trailbike", 3.0], ["rainforest_swampbuggy", 2.0], ["interceptor", 2.0], ["rainforest_burncrew", 0.7]]],
		[72, [["rainforest_swampbuggy", 3.0], ["rainforest_logtruck", 2.0], ["interceptor", 1.0]]],
		[84, [["rainforest_trailbike", 4.0], ["rainforest_swampbuggy", 2.0], ["rainforest_logtruck", 1.0], ["interceptor", 1.0]]],
		[72, [["rainforest_trailbike", 4.0], ["rainforest_swampbuggy", 2.0], ["interceptor", 1.0]]],
		[66, [["rainforest_swampbuggy", 3.0], ["rainforest_logtruck", 2.0]]],
		[70, [["rainforest_trailbike", 5.0], ["rainforest_burncrew", 1.0]]],
		[62, [["rainforest_trailbike", 3.0], ["rainforest_swampbuggy", 2.0], ["interceptor", 2.0]]],
		[66, [["rainforest_swampbuggy", 2.0], ["rainforest_logtruck", 2.0], ["interceptor", 1.0]]],
		[60, [["rainforest_trailbike", 4.0], ["rainforest_swampbuggy", 2.0]]],
		# Midnight: the last four rows again, for as long as the Banyan allows.
		[70, [["rainforest_trailbike", 5.0], ["rainforest_burncrew", 1.0]]],
		[62, [["rainforest_trailbike", 3.0], ["rainforest_swampbuggy", 2.0], ["interceptor", 2.0]]],
		[66, [["rainforest_swampbuggy", 2.0], ["rainforest_logtruck", 2.0], ["interceptor", 1.0]]],
		[60, [["rainforest_trailbike", 4.0], ["rainforest_swampbuggy", 2.0]]],
	]
	waves_loop = 4

	quotas = [
		{"kind": "rainforest_tapper", "from": 180.0, "count": [1, 5], "full_at": 840.0, "respawn": 6.0},
		{"kind": "drummer", "from": 270.0, "count": [1, 2], "full_at": 840.0, "respawn": 20.0, "warn": "drummer"},
		{"kind": "carrier", "from": 420.0, "count": [1, 1], "full_at": 420.0, "respawn": 26.0, "warn": "carrier"},
		{"kind": "rainforest_toad", "from": 720.0, "count": [1, 3], "full_at": 1200.0, "respawn": 16.0, "warn": "herd"},
	]

	events = [
		# A war party every 65 s: trail gangs out of the trees, with a tapper
		# party every third time from 3:00 and, from 14:00, a highway patrol
		# of interceptors up the path.
		{"id": "war_party", "first": 65.0, "every": 65.0, "warn": 4.0, "packs": [
			{"icon": "party", "kind": "rainforest_trailbike", "size": [4, 14], "grow": 45.0, "spread": 0.22},
			{"icon": "fire", "kind": "rainforest_tapper", "from": 180.0, "size": [3, 6], "grow": 240.0, "grow_from": 180.0, "spread": 0.22},
			{"icon": "party", "kind": "rainforest_trailbike", "size": [4, 14], "grow": 45.0, "spread": 0.22},
			{"icon": "pursuit", "kind": "interceptor", "from": 840.0, "size": [3, 6], "grow": 180.0, "grow_from": 840.0, "spread": 0.12, "approach": "path"},
		]},
		# The Feller every 165 s from 3:00.
		{"id": "boss", "first": 180.0, "every": 165.0, "warn": 6.0, "packs": [
			{"icon": "boss", "kind": "rainforest_feller", "big": true, "approach": "path"},
		]},
		# A Scrap Hauler to chase down the path.
		{"id": "hoarder", "first": 105.0, "every": 105.0, "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": "hoarder", "only_one": true, "approach": "path", "distance": 92.0},
		]},
		# A stampede of peccaries down the path at the car.
		{"id": "stampede", "first": 360.0, "every": 90.0, "warn": 3.5, "packs": [
			{
				"icon": "swarm", "kind": "rainforest_peccary", "size": [10, 20], "grow": 60.0, "grow_from": 360.0,
				"approach": "path", "column": true, "distance": 95.0,
			},
		]},
	]

	# Authored here and not left to the framework's steps: half the Desert's
	# head-count on tougher raiders, and each one worth more, so that the
	# round still levels the car.
	baseline = {"hp": 1.55, "damage": 1.3, "speed": 1.0, "count": 1.0, "scrap": 1.6}

	alive_cap = 100
	spawn_distance = Vector2(95.0, 120.0)
	spawn_roles = {
		"bike": "path", "interceptor": "path", "rainforest_logtruck": "path", "rainforest_burncrew": "path",
		"drummer": "path", "carrier": "path", "hoarder": "path", "rainforest_feller": "path",
		"rainforest_trailbike": "side", "rainforest_swampbuggy": "side", "rainforest_tapper": "side", "rainforest_toad": "side",
	}
	covers_smoke = true


func enter(ctx: BiomeContext) -> void:
	cover.biome_index = index()
	ctx.world.on_brush_shredded = _on_brush_shredded.bind(ctx)
	_tug = 0.0
	_last_roadblock = -1


func exit(ctx: BiomeContext) -> void:
	ctx.world.on_brush_shredded = Callable()
	ctx.world.set_cutaway(Vector3.ZERO, 0.0)


func update(dt: float, ctx: BiomeContext) -> void:
	_frame += 1
	var car := ctx.car
	# Crowns between the camera and the car are thinned, so it is never lost.
	ctx.world.set_cutaway(Vector3(car.x, ctx.ground(car.x, car.z), car.z), CUTAWAY_RADIUS)

	# The bushes the car ploughed through this frame tug its nose about.
	if _tug != 0.0:
		ctx.car_mods.kick_yaw(clampf(_tug, -1.2, 1.2))
		_tug = 0.0

	# Raiders are slowed by the cover they are in, each kind by its own share.
	var enemies := ctx.enemies.active
	var shed := COVER_EASE * dt * float(COVER_EVERY)
	for i in range(_frame % COVER_EVERY, enemies.size(), COVER_EVERY):
		var e: EnemySystem.Enemy = enemies[i]
		var factor: float = COVER_FACTOR.get(e.spec.id, 1.0)
		if factor >= 1.0:
			continue
		var density := cover.density_at(e.x, e.z)
		if density <= 0.0:
			continue
		var most: float = e.spec.speed * lerpf(1.0, factor, density)
		var speed_sq := e.vx * e.vx + e.vz * e.vz
		if speed_sq > most * most:
			var keep := maxf(most / sqrt(speed_sq), 1.0 - shed)
			e.vx *= keep
			e.vz *= keep


func _on_brush_shredded(x: float, z: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var dx := x - car.x
	var dz := z - car.z
	if dx * dx + dz * dz < 36.0:
		floor.shred(x, z, car.vx, car.vz)
		# A bush on the car's right drags its nose to the right.
		var side := dx * cos(car.heading) - dz * sin(car.heading)
		_tug += BRUSH_TUG * clampf(side / 1.5, -1.0, 1.0) * clampf(car.speed / 20.0, 0.0, 1.0)
	else:
		floor.shred(x, z, 0.0, 0.0)


# Smoke hangs under the trees: it lasts longer, spreads slower and stays low.
func smoke_cover(x: float, z: float, out: SmokeCover) -> void:
	match cover.at(x, z):
		Cover.THICKET:
			out.life = 1.5
			out.growth = 0.8
			out.launch = 0.6
		Cover.OPEN, Cover.TRAIL:
			out.life = 1.25
			out.growth = 0.9
			out.launch = 0.8


# Every blast clears the undergrowth it reaches.
func on_blast(x: float, z: float, radius: float, _damage: float, ctx: BiomeContext) -> void:
	ctx.world.shred_brush(x, z, radius * 0.8)


func on_enemy_wrecked(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if e.spec.id == "rainforest_logtruck":
		# Its load comes off across the way it was going.
		for i in LOG_TRUCK_SPILL:
			var back := 2.5 + float(i) * 2.6
			floor.fell(e.x - sin(e.heading) * back, e.z - cos(e.heading) * back, e.heading + PI * 0.5 + SimMath.rand_signed(0.5), 5.5, 0.8, ctx, false)


func on_enemy_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if e.spec.id == "rainforest_burncrew":
		# A burn crew's charge leaves the ground alight.
		ctx.ground_fire(e.x, e.z, 4.5, BURN_SECONDS, 6.0, "burn_crew")


# A tapper lobs a pot of raw latex where the car is going. The pool gums the
# engine: it does little damage and costs a lot of speed.
func _tapper_think(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var wait: float = e.data if e.data != null else randf_range(0.5, 2.0)
	wait -= dt
	e.data = wait
	if wait > 0.0 or e.blind:
		return
	var car := ctx.car
	var range_now := ctx.distance_to_car(e.x, e.z)
	if range_now < TAPPER_RANGE.x or range_now > TAPPER_RANGE.y:
		return
	e.data = randf_range(TAPPER_COOLDOWN.x, TAPPER_COOLDOWN.y)
	var to_x := car.x + car.vx * TAPPER_FLIGHT * 0.9
	var to_z := car.z + car.vz * TAPPER_FLIGHT * 0.9
	floor.lob(e.x, ctx.ground(e.x, e.z) + 1.6, e.z, to_x, to_z, TAPPER_FLIGHT, LATEX_RADIUS, LATEX_SECONDS, LATEX_DAMAGE)
	ctx.audio.crunch(0.25 * ctx.loudness(e.x, e.z), 1.6)


# The Feller mows the undergrowth as it drives, leaving a lane the car can use.
func _feller_think(e: EnemySystem.Enemy, _dt: float, ctx: BiomeContext) -> void:
	if (_frame + e.get_instance_id()) % 6 == 0:
		ctx.world.shred_brush(e.x + sin(e.heading) * 3.0, e.z + cos(e.heading) * 3.0, FELLER_SWATHE)
