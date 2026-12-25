class_name BiomeUrban
extends Biome

# The Urban zone. Brief: design/biomes/urban.md.
#
# A dead city on a strict grid, solid from wall to wall: the driver chooses
# which street, which lane and which gap. Where everything stands is
# UrbanPlan's; UrbanLayout sets it down; the rest of the zone lives beside
# this file in scripts/biomes/urban/.

const CUTAWAY_RADIUS := 5.0
const CUTAWAY_ABOVE := 2.2
const CUTAWAY_KEPT := 0.22


func _init() -> void:
	id = "urban"
	title = "Urban"
	underground = false

	# Nothing is strewn at random: every wreck in every street is the plan's.
	scatter = []
	scatter_min = 0
	scatter_max = 0
	pebbles = 0
	shrubs = 0
	ruins_chance = 0.0
	gate_chance = 0.0
	gates_between_obstacles = false

	# The path is a route along streets, marked by a ribbon of drifted sand.
	path_half_width = 2.2
	path_paved = 0.0
	path_wander = 0.0
	rail_wander = 0.0
	shapes_path = true
	lays_path = true
	rail_straight = true
	hard_border = true
	depots_certain = true
	junction_metres = UrbanPlan.column_bx(UrbanPlan.STATION) + UrbanPlan.PITCH_X * 0.5

	solid_mask = true
	builds_own_walls = true
	pushes_out = true


func path_offset_at(into: float) -> float:
	return UrbanPlan.path_offset(into)


func solid_at(x: float, z: float) -> bool:
	var at := UrbanPlan.local(x, z)
	return UrbanPlan.solid(at.x, at.y)


func push_out(x: float, z: float, radius: float) -> Vector2:
	var at := UrbanPlan.local(x, z)
	return UrbanPlan.push_out(at.x, at.y, radius)


func own_props() -> Dictionary:
	return UrbanProps.defs()


func lay_out_chunk(layout: ChunkLayout) -> void:
	UrbanLayout.lay_out(layout)


func street_origin() -> Vector2:
	return UrbanPlan.world(UrbanPlan.GRID_FROM, 0.0)


func enter(ctx: BiomeContext) -> void:
	_paint_streets(ctx.world._ground_material as ShaderMaterial, true)


# The ground shader's city: which widths, where the grid begins and ends.
func _paint_streets(ground: ShaderMaterial, on: bool) -> void:
	if ground == null:
		return
	ground.set_shader_parameter("city_on", 1.0 if on else 0.0)
	if not on:
		return
	ground.set_shader_parameter("grid_origin_metres", street_origin())
	ground.set_shader_parameter("city_roads", Vector4(UrbanPlan.AVE_ROAD, UrbanPlan.AVE_HALF - UrbanPlan.AVE_ROAD, UrbanPlan.CROSS_ROAD, UrbanPlan.CROSS_HALF - UrbanPlan.CROSS_ROAD))
	ground.set_shader_parameter("city_wide", Vector4(UrbanPlan.WIDE_ROAD, UrbanPlan.WIDE_HALF - UrbanPlan.WIDE_ROAD, UrbanPlan.RESERVE_HALF, 0.0))
	# The shader counts rows and measures distance to the south.
	ground.set_shader_parameter("city_approach", Vector2(-float(UrbanPlan.end_row()), float(UrbanPlan.COLUMNS - UrbanPlan.APPROACH_COLUMNS) * UrbanPlan.PITCH_X))
	ground.set_shader_parameter("city_span", Vector2(-UrbanPlan.CROSS_HALF, UrbanPlan.WALL_AT - UrbanPlan.GRID_FROM))
	var yards := UrbanPlan.yards()
	ground.set_shader_parameter("city_yards", Vector4(-yards[0].y, -yards[0].x, -yards[1].y, -yards[1].x))


func update(_dt: float, ctx: BiomeContext) -> void:
	# A block south of a street stands between the camera and the foot of its
	# own wall: thin whatever is over the car, wherever it is.
	var car := ctx.car
	ctx.world.set_cutaway(Vector3(car.x, ctx.ground(car.x, car.z), car.z), CUTAWAY_RADIUS, CUTAWAY_ABOVE, CUTAWAY_KEPT)


func exit(ctx: BiomeContext) -> void:
	ctx.world.set_cutaway(Vector3.ZERO, 0.0)
	_paint_streets(ctx.world._ground_material as ShaderMaterial, false)
