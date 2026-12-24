class_name BiomeHighway
extends Biome

# The Highway: the first five kilometres of the Suburban round. Six lanes of
# asphalt where the hazard is wreckage met at speed. Not a biome of its own in
# Route.BIOME_ORDER; BiomeSuburban opens on it, and its wreckage, the Toll
# Plaza and the exit are set down by SuburbLayout. Brief: design/biomes/suburban.md.


func _init() -> void:
	id = "highway"
	title = "Highway"
	underground = false

	# Open grass beside the road: boulders, signs, lamps and billboards. The
	# wreckage on the road is the layout's.
	scatter = [
		["spire", 0.5], ["cactus", 2.0], ["deadTree", 3.0], ["rockA", 2.0], ["rockB", 2.0], ["tireStack", 0.6],
	]
	scatter_min = 0
	scatter_max = 2
	pebbles = 10
	shrubs = 12
	ruins_chance = 0.0
	gate_chance = 0.0
	# Toll and level-crossing arms are brush: the car snaps them and pays a little speed.
	brush_prop = "arm"
	brush_scale = Vector2(1.0, 1.0)
	brush_radius = 2.0
	brush_drag = 0.05
	path_half_width = SuburbPlan.HIGHWAY_HALF
	path_paved = 1.0
	path_wrecks_per_km = 0.0


func own_props() -> Dictionary:
	return SuburbProps.defs()


func lay_out_chunk(layout: ChunkLayout) -> void:
	if layout.into > SuburbPlan.HIGHWAY_FROM:
		layout.gate_chance = 0.0
	SuburbLayout.lay_out(layout)
