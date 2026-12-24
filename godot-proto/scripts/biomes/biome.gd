class_name Biome
extends RefCounted

# What one biome is: its raiders and hazards, and what its ground is strewn
# and blocked with. One subclass per biome in scripts/biomes/<id>.gd, built
# from its brief in design/biomes/<id>.md. Biomes.named() hands them out.
#
# The base class answers as the Desert does, so a biome only overrides what
# it changes.

var id := ""
var title := ""
var underground := false # no sky: the clock shows some other way


func index() -> int:
	return Route.BIOME_ORDER.find(id)


# --- Raiders, hazards and the nemesis: owned by the biome framework area ---


# --- Scenery, obstacles and roads: owned by the world-and-route area ---
#
# World generation reads these for every 64 m chunk of ground the biome
# covers (World._create_chunk), and Route reads the path's. The defaults are
# the Desert's. Props are named as in Props.build_props(); one is drawn with
# this biome's mesh for it where BiomeProps has one ("spire" is a house in
# Suburban), and keeps its desert collider. design/WORLD_GUIDE.md walks
# through all of it.

# Obstacles strewn on open ground: [prop, weight] rows, how many a chunk gets,
# and a multiplier on their size. "tireStack" is the stack of loose tyres.
var scatter: Array = [
	["rockA", 5.0], ["rockB", 4.0], ["spire", 1.4], ["wreck", 1.6], ["tireStack", 1.0],
	["cactus", 3.0], ["deadTree", 2.0], ["pylon", 0.8], ["wall", 0.7],
]
var scatter_min := 0
var scatter_max := 2
var scatter_scale := 1.0
# Small things with no collider, per chunk.
var pebbles := 16
var shrubs := 9
# The chance a chunk holds a ring of ruins, or else a drift gate.
var ruins_chance := 0.08
var gate_chance := 0.15
# False to make no drift gate of two obstacles that merely happen to stand a
# gate's width apart; gates the generator places (gate_chance) still count.
var gates_between_obstacles := true

# Brush: plants only the car meets. Driving through one shreds it and costs
# the car brush_drag of its speed; raiders pass through. A chunk gets `brush`
# of them (ChunkLayout.add_brush() places more by hand).
var brush := 0
var brush_prop := "shrub"
var brush_scale := Vector2(1.6, 2.6) # smallest and largest
var brush_radius := 0.9 # at scale 1
var brush_drag := 0.012

# The path through the biome: half its width in metres, whether it is a dirt
# track (0) or asphalt with lane lines (1), and wrecks left on each kilometre.
# Its colour is "path_dirt" in the biome's look (WorldLook), and where the
# look has cracks or lava the path is painted over them.
var path_half_width := 3.4
var path_paved := 0.0
var path_wrecks_per_km := 0.0
# How the path and the track run: multipliers on their wander (0 is a smooth
# line from border to junction to border) and on how far north or south the
# path drifts over the biome (0: it leaves at the z it came in at).
# path_sweep makes the path's bends that many times larger and longer, which
# opens them out without making the drive shorter, as less wander would.
var path_wander := 1.0
var path_sweep := 1.0
var rail_wander := 1.0
var path_drift := 1.0
# Where the junction depot stands: metres east of the biome's west border (0
# picks 2.8 to 4.9 km by seed), and how much of the gap between the two
# outposts the path covers to get there (0: the track comes all the way over).
var junction_metres := 0.0
var junction_path_share := 0.35
# Metres of track between hoard depots, after the junction.
var depot_spacing := 4200.0

# Things set down along the path or the track. Each row is a Dictionary:
#   "prop": String       what to set down, or
#   "call": String       a name passed to place_feature() below to build it
#   "line": "path"       or "rail"
#   "every": float       one each this many metres along the line, or
#   "at": Array          the distances to put one at
#   "first": float       where the first of an "every" row stands
#   "from", "to": float  the row only applies between these distances
#   "across": float      metres to the right of the line (negative: left)
#   "alternate": bool    swap sides from one to the next
#   "turn": float        radians added to the line's heading
#   "scale": float
# Distances are metres of line into the biome, from its west border.
var features: Array = []

# A biome may open on a stretch that is laid out and painted as something
# else: Suburban opens on the Highway. `opening` is a Biome of its own, whose
# id names its look in WorldLook and its meshes in BiomeProps.
var opening: Biome = null
var opening_metres := 0.0

# Streets. Where the biome's look paints a street grid (streets() below),
# each block between the streets is divided into plots about lot_plot_metres
# across, and this share of them holds a solid building: lot_building_prop
# scaled by lot_building_scale (footprint, height), behind a round collider.
# Plots the path, the railway or an outpost cross are left empty.
var lot_buildings := 0.0
var lot_plot_metres := 24.0
var lot_building_prop := "spire"
var lot_building_scale := Vector2(1.6, 1.5)
var lot_building_radius := 5.4

# Solid ground: where nothing can drive, stand or spawn (Route.blocked_at).
# Two rules make it, and a biome may use either or both.
#   open_half_width: above zero, ground further than this from both the path
#     and the railway is rock: cave walls. open_half_width_at() can vary it.
#   solid_mask: true to have solid_at() asked about every cell.
# The world fills solid ground in cells wall_cell metres across (8 or 16),
# each behind a round collider that raiders steer by. With walls_flat the car
# meets the cells as flat-sided squares; otherwise as the same rounds. One
# wall_prop is drawn on every cell, scaled by wall_scale (footprint, height);
# "" draws nothing, for a biome that builds its own walls in lay_out_chunk().
# The wall at the end of a world is built the same way.
var open_half_width := 0.0
var solid_mask := false
var wall_cell := 16.0
var walls_flat := false
var wall_prop := "rockB"
var wall_scale := Vector2(6.5, 2.6)


# The cave's half width `into` metres east of the biome's west border.
func open_half_width_at(_into: float) -> float:
	return open_half_width


# Whether the ground at a point is solid, when solid_mask is set. It must be
# a pure function of the position (and of Route.run_seed), since it is asked
# again whenever the ground streams back in, and by raiders, spawns and sight
# lines. Positions are the round's; add Route.round_origin() for a layout
# that is the same in every round of a run.
func solid_at(_x: float, _z: float) -> bool:
	return false


# Called once for each chunk of this biome's ground as it streams in, after
# the railway, outposts, solid ground and features are down and before the
# scatter. Set things down through `layout`, and change the scatter it will
# get (layout.scatter, scatter_min, ruins_chance, brush, ...) by where the
# chunk is: layout.into, layout.across, layout.height.
func lay_out_chunk(_layout: ChunkLayout) -> void:
	pass


# Builds a feature whose row has "call": the `count`-th one along its line,
# at (x, z) facing `heading` along the line. Only what falls inside the chunk
# should be set down; a set piece that spans chunks is asked for by each.
func place_feature(_layout: ChunkLayout, _row: Dictionary, _count: int, _x: float, _z: float, _heading: float) -> void:
	pass


# Meshes to draw a depot's buildings with in this biome, by the names in
# Rails.DEPOT_STRUCTURES ("shed", "fuel_tower", "tank", "mast"): only those
# given are swapped, and null leaves one out. `empty` is true for a junction
# depot. Each mesh is modelled as Rails' own are; the colliders do not move.
func depot_meshes(_empty: bool) -> Dictionary:
	return {}


# The street grid the biome's look paints, as (block along X, block along Z,
# half the width of a road with its verges), or ZERO when it paints none.
# Roads run along the grid lines through street_origin().
func streets() -> Vector3:
	var ground: Dictionary = WorldLook.biome_named(id)["ground"]
	if float(ground.get("paving", 0.0)) <= 0.0 or float(ground.get("cross_streets", 0.0)) <= 0.0:
		return Vector3.ZERO
	var block: Vector2 = ground["block_metres"]
	var road: float = ground.get("road_half_width_metres", WorldLook.DESERT_GROUND["road_half_width_metres"])
	var verge: float = ground.get("verge_metres", WorldLook.DESERT_GROUND["verge_metres"])
	return Vector3(block.x, block.y, road + verge)


# A point two streets of the grid cross at, in the round's coordinates. The
# ground is painted to match in a round that starts in this biome.
func street_origin() -> Vector2:
	return Vector2.ZERO
