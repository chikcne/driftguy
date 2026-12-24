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
# What a kill pays, as the round goes on (scrap_pace): tuned with
# tools/census.gd to the Desert's levelling curve.
const SCRAP_PACE := [[0.0, 0.14], [600.0, 0.2], [900.0, 0.3]]

var _hoppers := SuburbHopper.new()
var _clubhouse := SuburbClubhouse.new()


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


func raiders() -> void:
	variants = SuburbWatch.variants()
	creatures = [SuburbBins.new(), SuburbMortar.new(), _clubhouse, _hoppers]
	waves = SuburbWatch.waves()
	waves_loop = 4
	quotas = SuburbWatch.quotas()
	events = SuburbWatch.events()
	baseline = {"hp": 1.35, "damage": 1.25, "speed": 1.0, "count": 1.0, "scrap": float(SCRAP_PACE[SCRAP_PACE.size() - 1][1])}
	full_scrap_kinds = ["parcel"]
	spawn_roles = {"pickup": "ahead", "jingle": "ahead", "removal": "ahead", SuburbMortar.KIND: "ahead", SuburbClubhouse.KIND: "path"}
	places_spawns = true
	pod_cap = 4
	hauler_flee_cone = deg_to_rad(35.0)
	SuburbHopper.register_icon()
	ThreatArt.register("mortar", func(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.75, 0.6) * r, c + Vector2(-0.35, 0.85) * r, c + Vector2(0.45, -0.25) * r, c + Vector2(0.05, -0.5) * r]), colour)
		ci.draw_circle(c + Vector2(0.55, -0.7) * r, 0.24 * r, colour)
		ci.draw_rect(Rect2(c + Vector2(-0.2, 0.62) * r, Vector2(0.95, 0.22) * r), colour))


func scrap_pace(time_s: float) -> float:
	var last: Array = SCRAP_PACE[SCRAP_PACE.size() - 1]
	for i in range(1, SCRAP_PACE.size()):
		var a: Array = SCRAP_PACE[i - 1]
		var b: Array = SCRAP_PACE[i]
		if time_s < float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (time_s - float(a[0])) / (float(b[0]) - float(a[0]))) / float(last[1])
	return 1.0


# Raiders come by road; Hedgehoppers through the gardens beside it.
func place_spawn(x: float, z: float, role: String, kind: String, ctx: BiomeContext) -> Variant:
	if kind == SuburbHopper.KIND:
		return SuburbHopper.place(ctx)
	return SuburbStreets.place(x, z, role, kind, ctx)


func on_player_hit(e: EnemySystem.Enemy, _damage: float, _closing_speed: float, ctx: BiomeContext) -> void:
	if (e.spec as EnemySystem.EnemySpec).id == SuburbHopper.KIND:
		_hoppers.hit_car(e, ctx)


# A paint tin from a Garden Mortar: a burst, and a patch of fire.
func on_spit(kind: String, x: float, z: float, radius: float, ctx: BiomeContext) -> bool:
	if kind != SuburbMortar.KIND:
		return false
	ctx.effects.spawn_blast(x, ctx.ground(x, z) + 0.4, z, radius)
	ctx.audio.explosion(0.35, ctx.loudness(x, z))
	if ctx.distance_to_car(x, z) < SuburbMortar.BLAST_RADIUS + 0.9:
		ctx.hurt_car(SuburbMortar.BLAST_DAMAGE, "mortar", x, z)
	ctx.ground_fire(x, z, SuburbMortar.BLAST_RADIUS, SuburbMortar.FIRE_SECONDS, SuburbMortar.FIRE_DAMAGE, "mortar")
	return true


func update(_dt: float, ctx: BiomeContext) -> void:
	# A party's warning becomes an ambush down the next side street, and Bin
	# Day's a file rolling through the next junction.
	for threat in ctx.spawner.threats:
		if threat.stage != EnemySystem.THREAT_WARNING or threat.placed or threat.enemy.is_empty():
			continue
		if threat.enemy == SuburbBins.KIND:
			threat.set_meta("abreast", 4)
			SuburbStreets.hold_ambush(threat, ctx, 62.0, 85.0)
		elif threat.size > 1 and threat.kind != "nemesis":
			SuburbStreets.hold_ambush(threat, ctx)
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
