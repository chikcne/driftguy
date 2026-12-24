class_name BiomeSuburban
extends Biome

# The Suburban zone, which opens on the Highway. Brief: design/biomes/suburban.md.
#
# Two movements in one round: five kilometres of highway where wreckage is
# met at speed, then streets that turn the car through right-angle corners
# someone else laid out. Where everything stands is SuburbPlan's; SuburbLayout
# sets it down; the rest of the biome lives beside this file in
# scripts/biomes/suburban/.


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
	# through the grid added by path_shift().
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


func path_shift(into: float) -> float:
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
