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
#
# design/BIOME_GUIDE.md is the how-to and scripts/biomes/desert.gd the worked
# example. A biome fills these fields in from raiders(). Whatever it leaves
# empty is the Desert's (Biomes.named() copies it over), so a biome with an
# empty raiders() plays as the Desert on a harder baseline.

const MIDNIGHT := 780.0 # the round clock at which the nemesis comes (13:00)
const NEMESIS_EVERY := 120.0 # and how long until each harder copy joins it

# The round, one row a minute, the way Vampire Survivors lays a stage out:
# [field, [[kind, weight], ...]]. `field` is how many enemies the waves work
# to keep alive at the start of that minute, sliding to the next row's by its
# end; the rest is what those waves are made of. Write rows for minutes 0 to
# 30. Past the last row the final `waves_loop` rows repeat.
var waves: Array = []
var waves_loop := 4

# Specials rationed apart from the field, each kept up to a head-count:
# {"kind", "from", "count": [at first, when full], "full_at", "respawn",
#  "warn": icon or "", "warn_always": bool}
var quotas: Array = []

# Things on a clock of their own (war parties, bosses, swarms):
# {"id", "first", "every": seconds or a DevTuning id, "warn": seconds,
#  "packs": [{"icon", "kind", "from", "size": [base, most], "grow", ...}]}
# The packs of an event take turns. EnemySystem.Spawner documents every key.
var events: Array = []

# How much harder everything here is than in the Desert, as multipliers:
# {"hp", "damage", "speed", "count", "scrap"}. "scrap" is what a kill pays,
# which is how a biome sets its levelling pace. A key left out takes
# default_baseline()'s.
var baseline := {}
# Kinds whose kill pays its whole scrap whatever baseline["scrap"] says: a
# jackpot is a reward of its own, not part of the levelling pace.
var full_scrap_kinds: Array[String] = []

# Enemies that are an existing kind with a new name, look and numbers.
# EnemyVariants documents the keys: {"id", "of", "name", "hp": 1.5, ...}
var variants: Array = []

# Enemies steered and drawn by this biome's own script: BiomeCreature objects.
var creatures: Array = []

# Things in the world that are not enemies: BiomeHazard objects.
var hazards: Array = []

# What comes at midnight: a variant declaration ({"of": "rig", ...}) or
# {"kind": id} naming a variant or creature of this biome, with optional
# "tier_hp", "tier_damage", "tier_speed" (added per tier past the first) and
# "jackpot" (scrap dropped by tier 1). Empty means placeholder_nemesis().
var nemesis := {}

# The boss met at the end of the biome's path, in the same form. Only Hell has
# one. Killing it wins the run.
var final_boss := {}

# How many may be alive at once, everything counted: the field, packs,
# specials, burrowed worms, pods, the biome's own creatures and nemeses. The
# waves stop FIELD_HEADROOM short of `alive_cap - reserve` and give way first:
# a pack, a special or a nemesis that finds no room has the furthest field
# raiders sent off to make it, and a nemesis comes even if none can be. `reserve` is held back for what the biome
# spawns itself with ctx.spawn() (herds, pods), which may fill the cap.
var alive_cap := 100
var reserve := 0

# How far out raiders are put: [nearest, furthest] metres from where the car
# will be in a second and a half. Never where the camera can see.
var spawn_distance := Vector2(115.0, 140.0)

# Where a kind is put, when it is not wherever its wave or pack is going:
# {kind: "ahead" | "path" | "side" | "behind" | "any"}. "path" is ahead and
# on the dirt path.
var spawn_roles := {}

# Set this to have place_spawn() asked about every spawn point.
var places_spawns := false

# A pursuer left this many metres behind along the way the car is going is
# brought round again, ahead or beside. 0 leaves them to the 215 m box that
# catches whatever falls out of the fight in any direction.
var recycle_behind := 140.0

# Pursuers more than CATCH_UP_FROM metres astern drive this much faster than
# their top speed until they are back in the fight. 1 turns it off.
var catch_up := 1.35

# What the field's head-count is multiplied by. A biome can lower it while
# something of its own is about (a herd, a nemesis) and raise it again.
var field_scale := 1.0

# How well raiders here burn: a multiplier on what fire does to them (the
# flamethrower, burning oil, being alight).
var fire_scale := 1.0

# A multiplier on the burst of steam when Frost smoke is flashed by fire.
var steam_scale := 1.0

# Set this to have sight_blocked() asked by those who aim by sight: the War
# Train's crew. With a wall in the way they do not shoot, and its gun shells
# the car at any range.
var walls_block_sight := false

# Set this to have smoke_cover() asked where tyre smoke is laid.
var covers_smoke := false

# The most Drop Pods alive at once here, under Dev Mode's own cap.
var pod_cap := 12

# A spooked Scrap Hauler runs within this many radians of the way the path
# goes, so that chasing it is progress. PI lets it run anywhere, away from
# the car, as it always did.
var hauler_flee_cone := PI


# Fill the fields above in here. Called once, by Biomes.named().
func raiders() -> void:
	pass


# The car has come into this biome, or a round has begun in it.
func enter(_ctx: BiomeContext) -> void:
	pass


# Every simulated frame the car is in this biome.
func update(_dt: float, _ctx: BiomeContext) -> void:
	pass


# The car has left, or the round is over. Take down whatever enter() put up.
func exit(_ctx: BiomeContext) -> void:
	pass


# Every simulated frame the car is in this biome: show the round clock
# (ctx.time, with ctx.midnight running 0 to 1 over the 30 minutes) in the
# world. The sky does this above ground. An `underground` biome has no sky and
# must do it here: lamps failing, quakes, lava rising.
func show_clock(_ctx: BiomeContext) -> void:
	pass


# Asked about every spawn point when `places_spawns` is set. (x, z) is where
# the spawner means to put one of `kind`, `role` why ("ahead", "path",
# "side", "behind" or "any"). Return a Vector2 to put it there (the same
# point, or a better one: on a street, out of the lava), a Vector3 (x, z,
# heading) to turn it as well, or null to refuse the point: the spawner
# tries a few more bearings and then gives up until its next turn.
func place_spawn(x: float, z: float, _role: String, _kind: String, _ctx: BiomeContext) -> Variant:
	return Vector2(x, z)


# Asked when `walls_block_sight` is set: whether something solid stands
# between (ax, az) and (bx, bz).
func sight_blocked(_ax: float, _az: float, _bx: float, _bz: float) -> bool:
	return false


# Where a shell the War Train means for (x, z) is to land: somewhere it can.
func shell_spot(x: float, z: float) -> Vector2:
	return Vector2(x, z)


# The nemesis of tier `tier` (1 at midnight, 2 four minutes on, ...) is due.
# Return null to have the declared one sent (`nemesis`, scaled up by tier).
# A biome whose nemesis is not one enemy spawns it here and returns the
# Enemy that must die for it to count: the framework marks that one, pays
# the jackpot and tells main.gd when it dies. See design/BIOME_GUIDE.md.
func spawn_nemesis(_tier: int, _ctx: BiomeContext) -> Variant:
	return null


# The car is near the end of this biome's path. Return null to have the
# declared `final_boss` sent, or spawn it here, where it belongs, and return
# the Enemy whose death wins the run.
func spawn_final_boss(_ctx: BiomeContext) -> Variant:
	return null


# Where the declared nemesis arrives. Vector2.INF, the default, is off
# screen ahead of the car.
func nemesis_point(_tier: int, _ctx: BiomeContext) -> Vector2:
	return Vector2.INF


# --- notices: what happened this frame, while the car is in this biome ---

# An explosion, the player's or anything else's.
func on_blast(_x: float, _z: float, _radius: float, _damage: float, _ctx: BiomeContext) -> void:
	pass


# A raider has just been destroyed and is starting to slide as a wreck.
func on_enemy_wrecked(_e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	pass


# The wreck has come to rest and gone up: (e.x, e.z) is where, and where
# its scrap has just dropped. Monsters and creatures, which leave no wreck,
# come straight here.
func on_enemy_killed(_e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	pass


# A raider has rammed the car for `damage` (already off its health unless
# the car was briefly invulnerable).
func on_player_hit(_e: EnemySystem.Enemy, _damage: float, _closing_speed: float, _ctx: BiomeContext) -> void:
	pass


# A spitting monster's shot (a dromedary's, or a variant's of it: `kind` is
# the spitter's id) has landed at (x, z). Return true to have dealt with it
# here: it then leaves no pool and does no splash damage of its own.
func on_spit(_kind: String, _x: float, _z: float, _radius: float, _ctx: BiomeContext) -> bool:
	return false


# A thrown petrol bomb (a molotov bike's, or the War Train's) has landed and
# is about to burn. Return true to have dealt with it here: no fire is lit.
func on_petrol(_x: float, _z: float, _ctx: BiomeContext) -> bool:
	return false


# Shock smoke has jolted a raider at (x, z) for `damage`. The arc to its
# nearest neighbour is done already.
# One of the War Train's shells has landed and done its damage.
func on_shell(_x: float, _z: float, _radius: float, _ctx: BiomeContext) -> void:
	pass


func on_jolt(_x: float, _z: float, _damage: float, _ctx: BiomeContext) -> void:
	pass


# Tyre smoke was laid this frame: `puffs` of them behind the car at (x, z),
# of SmokeSystem puff kind `compound`.
func on_smoke(_x: float, _z: float, _compound: int, _puffs: int, _ctx: BiomeContext) -> void:
	pass


# Asked once a frame while smoke is being laid, when `covers_smoke` is set:
# how the place changes the smoke. Fill `out` in: life, growth and launch
# are multipliers, 1 for open ground. Under a canopy or a roof smoke lasts.
func smoke_cover(_x: float, _z: float, _out: SmokeCover) -> void:
	pass


class SmokeCover:
	extends RefCounted
	var life := 1.0 # how long a puff lasts
	var growth := 1.0 # how fast it spreads
	var launch := 1.0 # how hard it is flung and how fast it rises


func default_baseline() -> Dictionary:
	var step := float(maxi(0, index()))
	return {
		"hp": 1.0 + 0.12 * step,
		"damage": 1.0 + 0.07 * step,
		"speed": 1.0 + 0.04 * step,
		"count": 1.0 + 0.06 * step,
		"scrap": 1.0 + 0.1 * step,
	}


# A War Rig made very large and very tough, so that the schedule works in a
# biome that has no nemesis of its own yet.
func placeholder_nemesis() -> Dictionary:
	return {
		"name": "%s Nemesis" % title,
		"of": "rig",
		"scale": 1.7,
		"hp": 110.0,
		"damage": 6.0,
		"speed": 1.15,
		"tint": Color(0.5, 0.36, 0.62),
		"colors": {Palette.RAIDER_RED: Color("#7d2bd6"), Palette.RAIDER_YELLOW: Color("#ff3b6b")},
	}


func baseline_of(stat: String) -> float:
	return float(baseline.get(stat, 1.0))


# What a kill pays at `time_s` of the round, as a share of baseline["scrap"]:
# a biome whose raiders are worth more as they toughen overrides this.
func scrap_pace(_time_s: float) -> float:
	return 1.0


# A value read off `steps`, rows of [second, value], in a straight line from
# one row to the next and level after the last. For scrap_pace().
static func paced(steps: Array, time_s: float) -> float:
	for i in range(1, steps.size()):
		if time_s < float(steps[i][0]):
			var share := (time_s - float(steps[i - 1][0])) / (float(steps[i][0]) - float(steps[i - 1][0]))
			return lerpf(float(steps[i - 1][1]), float(steps[i][1]), share)
	return float(steps[steps.size() - 1][1])


# The row of the sheet for a minute of the round.
func wave_row(minute: int) -> Array:
	if minute < waves.size():
		return waves[minute]
	var loop := clampi(waves_loop, 1, waves.size())
	return waves[waves.size() - loop + (minute - waves.size()) % loop]


# The display name of an enemy kind met here.
func kind_title(kind: String) -> String:
	for variant: Dictionary in variants:
		if variant.get("id", "") == kind:
			return String(variant.get("name", kind.capitalize()))
	for creature: BiomeCreature in creatures:
		if creature.id == kind:
			return creature.title if not creature.title.is_empty() else kind.capitalize()
	return String(EnemySystem.TITLES.get(kind, kind.capitalize()))


# When each thing is first met here, earliest first: [[name, seconds], ...].
func debuts() -> Array:
	if not _debuts.is_empty():
		return _debuts
	var first := {}
	for minute in waves.size():
		for entry: Array in waves[minute][1]:
			_note_debut(first, entry[0], float(minute) * 60.0)
	for quota: Dictionary in quotas:
		_note_debut(first, quota["kind"], float(quota.get("from", 0.0)))
	for event: Dictionary in events:
		for pack: Dictionary in event["packs"]:
			_note_debut(first, pack["kind"], maxf(float(event.get("first", 0.0)), float(pack.get("from", 0.0))))
	for kind: String in first:
		if float(first[kind]) > 0.0:
			_debuts.append([kind_title(kind), first[kind]])
	_debuts.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return _debuts


var _debuts: Array = []


static func _note_debut(first: Dictionary, kind: String, at: float) -> void:
	if not first.has(kind) or at < float(first[kind]):
		first[kind] = at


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
# Set this when path_offset_at() turns right-angle corners (a road that
# follows a street grid): tools/verify_route.gd then does not ask the path
# to be smooth. Use it with path_wander = 0.
var shapes_path := false
# True for a biome whose path is all its own: the path's z is that of the
# border it came in at plus path_offset_at(), which must then end at
# Route.rail_gap(index()) - Route.rail_gap(index() + 1), where the next
# border's outposts are. The junction depot is wherever the track is.
var lays_path := false
# True for a track that runs dead straight from border to border.
var rail_straight := false
# True to keep a border's chunks from being mixed with the neighbour's
# scenery: each is laid out as whichever biome its middle is in.
var hard_border := false
# Where the junction depot stands: metres east of the biome's west border (0
# picks 2.8 to 4.9 km by seed), and how much of the gap between the two
# outposts the path covers to get there (0: the track comes all the way over).
var junction_metres := 0.0
var junction_path_share := 0.35
# Metres of track between hoard depots, after the junction.
var depot_spacing := 1800.0
# A hoard depot is not built where the track is close to the path. True
# moves such a site east to open ground instead, so none goes missing.
var depots_certain := false
# The War Train. With train_waits_for_hoard none comes until the car has
# reached a depot's hoard this round, and the first follows
# train_first_seconds after that; otherwise the first comes that long after
# the track is first seen. train_every is the wait between trains. Both are
# (least, most) seconds.
var train_waits_for_hoard := false
var train_first_seconds := Vector2(15.0, 30.0)
var train_every := Vector2(60.0, 95.0)
# What the train is made of, front to back: kinds of TrainSystem.CAR_DEFS,
# "loco" first. Empty for the usual one, longer with each train that comes.
var train_consist: Array = []
# Its crew's and its weak bands' health, against the usual.
var train_crew_scale := 1.0
var train_band_scale := 1.0


# False where no train is to set out: the wait stands still for a car there.
func trains_run(_x: float, _z: float) -> bool:
	return true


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
# True for a biome that builds its solid ground itself in lay_out_chunk(), with
# its own colliders (ChunkLayout.add_collider) and meshes (ChunkLayout.add_node):
# the world then marks no cells, lays no wall colliders and draws no wall props
# in its chunks. solid_at() is still what Route.blocked_at() answers with.
var builds_own_walls := false
# True to have the car (and loose bodies) held off those walls by push_out(),
# which knows their exact shape. Colliders laid with
# ChunkLayout.add_wall_collider() are then for raiders alone to steer by.
var pushes_out := false


# The cave's half width `into` metres east of the biome's west border.
func open_half_width_at(_into: float) -> float:
	return open_half_width


# Metres added to the path's z at `into_x` metres east of the biome's west
# border, on top of its wander: a biome's own bends, tighter in one stretch
# than another. It must be smooth, and zero at both borders and for 200 m
# either side of the junction depot, which the path has to pass. More bend
# is a longer drive: rerun tools/drive_route.gd. Route calls this while it
# lays the corridor out, so it may ask Route nothing but run_seed and
# rail_side(). A biome with `shapes_path` set need not be smooth.
func path_offset_at(_into_x: float) -> float:
	return 0.0


# Where a test driver at `from` should aim to reach `target` past anything
# this biome has put across the path: a barricade's gate, say. Only the tools
# that drive by themselves (tools/drive_route.gd, tools/census.gd) ask.
func way_round(_from: Vector2, target: Vector2) -> Vector2:
	return target


# What the nth hoard depot met in a run (0 for the first) is worth here, in
# levels at the level the car finds it at.
func depot_hoard_levels(nth: int) -> float:
	return 2.0 + float(nth)


# Meshes of this biome's own, by name, to draw with ChunkLayout.add_mesh():
# signs, lamps, set dressing. They have no collider (ChunkLayout.add_collider
# gives one) and cast shadows. Names are global: start them with the biome's
# id. Vertex colours with alpha below 1 are self-lit (BiomeProps._self_lit).
func decor_meshes() -> Dictionary:
	return {}


# Whether the ground at a point is solid, when solid_mask is set. It must be
# a pure function of the position (and of Route.run_seed), since it is asked
# again whenever the ground streams back in, and by raiders, spawns and sight
# lines. Positions are the round's; add Route.round_origin() for a layout
# that is the same in every round of a run.
func solid_at(_x: float, _z: float) -> bool:
	return false


# Asked about the car and every loose body, every step, near a chunk of a
# biome with `pushes_out` set: how far to move a circle of `radius` at (x, z)
# to bring it clear of the biome's walls. ZERO where it touches none.
func push_out(_x: float, _z: float, _radius: float) -> Vector2:
	return Vector2.ZERO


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


# Props only this biome has, beyond the stock ones BiomeProps redraws for it:
# {name: Props.PropDef}. Name them in scatter, features, brush_prop and the
# ChunkLayout calls like any other prop. Asked once, the first time a chunk
# of the biome is laid out.
func own_props() -> Dictionary:
	return {}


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
