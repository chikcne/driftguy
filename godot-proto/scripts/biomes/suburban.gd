class_name BiomeSuburban
extends Biome

# The Suburban zone, which opens on the Highway. Brief: design/biomes/suburban.md.
#
# Two movements in one round: five kilometres of highway where wreckage is
# met at speed, then streets that turn the car through right-angle corners
# someone else laid out. Where everything stands is SuburbPlan's; SuburbLayout
# sets it down; the rest of the biome lives beside this file in
# scripts/biomes/suburban/.


const SMOKE_LIFE := 0.8
const SMOKE_GROWTH := 0.3
const SMOKE_LAUNCH := 0.5
const CUTAWAY_RADIUS := 5.0
const CUTAWAY_ABOVE := 2.2
const CUTAWAY_KEPT := 0.25


func _init() -> void:
	id = "suburban"
	title = "Suburban"
	underground = false

	# Nothing is strewn at random: every lot, gap and yard is the plan's.
	scatter = []
	scatter_min = 0
	scatter_max = 0
	pebbles = 0
	shrubs = 0
	ruins_chance = 0.0
	gate_chance = 0.0
	gates_between_obstacles = false
	# Mailboxes are brush: the car takes them off their posts for nothing much.
	brush_prop = "mailbox"
	brush_scale = Vector2(1.0, 1.0)
	brush_radius = 0.5
	brush_drag = 0.01

	# The path is the Parkway, laid out by the plan: due east from outpost to
	# outpost, with the highway's bends, the exit ramp and the staircase
	# through the grid added by path_offset_at().
	path_half_width = SuburbPlan.PARKWAY_HALF
	path_paved = 1.0
	path_wrecks_per_km = 0.0
	path_wander = 0.0
	path_drift = 0.0
	shapes_path = true
	junction_metres = 4600.0 # Parkway Halt
	junction_path_share = 0.0
	opening = BiomeHighway.new()
	opening_metres = SuburbPlan.SPAN_AT
	covers_smoke = true


func path_offset_at(into: float) -> float:
	return SuburbPlan.path_bz(into)


func street_origin() -> Vector2:
	return SuburbPlan.grid_origin()


func own_props() -> Dictionary:
	return SuburbProps.defs()


func lay_out_chunk(layout: ChunkLayout) -> void:
	SuburbLayout.lay_out(layout)


func enter(ctx: BiomeContext) -> void:
	# The street grid the ground paints is the plan's, whichever outpost the
	# round began at.
	var ground := ctx.world._ground_material as ShaderMaterial
	if ground != null:
		ground.set_shader_parameter("grid_origin_metres", SuburbPlan.grid_origin())


func update(_dt: float, ctx: BiomeContext) -> void:
	# A yard behind a house is the one place a roof can come between the
	# camera and the car: thin whatever stands over it there.
	var car := ctx.car
	var at := SuburbPlan.local(car.x, car.z)
	var hidden := SuburbPlan.in_grid(at.x) and not SuburbPlan.on_parkway(at.x, at.y, 2.0)
	ctx.world.set_cutaway(Vector3(car.x, ctx.ground(car.x, car.z), car.z), CUTAWAY_RADIUS if hidden else 0.0, CUTAWAY_ABOVE, CUTAWAY_KEPT)


func exit(ctx: BiomeContext) -> void:
	ctx.world.set_cutaway(Vector3.ZERO, 0.0)


# Smoke hangs where walls stand on both sides of it: longest in an alley, a
# gap between two houses or a checkpoint, least on the Parkway, and as on
# open ground in a yard. It also spreads less and is flung less far, so a
# drifted corner stays smoked rather than thinning over the lawns.
func smoke_cover(x: float, z: float, out: SmokeCover) -> void:
	var at := SuburbPlan.local(x, z)
	var held := SuburbPlan.shelter(at.x, at.y)
	out.life = 1.0 + SMOKE_LIFE * held
	out.growth = 1.0 - SMOKE_GROWTH * held
	out.launch = 1.0 - SMOKE_LAUNCH * held
