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
# How smoke lies between two walls: it lasts, and is not flung away. `held` is
# 1 in a street and falls to 0 in the middle of a square.
const SMOKE_LIFE := 1.1
const SMOKE_GROWTH := 0.12
const SMOKE_LAUNCH := 0.45
# What a kill pays as the round goes on (scrap_pace), tuned with
# tools/census.gd to the Desert's levelling curve. SCRAP_SHARE is the full
# pay, SCRAP_PACE the part of it paid by then.
const SCRAP_SHARE := 0.4
const SCRAP_PACE := [[0.0, 0.75], [300.0, 0.6], [600.0, 0.47], [900.0, 0.76], [1500.0, 0.9]]
const RESEAT_EVERY := 0.5
const RESEAT_AFTER := 4.0
const RESEAT_BOSS_AFTER := 6.0

var _sweeper := UrbanSweeper.new()
var _tar := UrbanTarWagon.new()
var _longshot := UrbanLongshot.new()
var _tolls := UrbanTolls.new()
var _curfew := UrbanCurfew.new()
var _astray := {} # raider -> seconds it has been out of touch with the car
var _reseat_wait := 0.0
var _reseat_half := 0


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
	covers_smoke = true
	walls_block_sight = true


func path_offset_at(into: float) -> float:
	return UrbanPlan.path_offset(into)


func solid_at(x: float, z: float) -> bool:
	var at := UrbanPlan.local(x, z)
	return UrbanPlan.solid(at.x, at.y)


func push_out(x: float, z: float, radius: float) -> Vector2:
	var at := UrbanPlan.local(x, z)
	return UrbanPlan.push_out(at.x, at.y, radius)


func sight_blocked(ax: float, az: float, bx: float, bz: float) -> bool:
	return UrbanLanes.sight_blocked(UrbanPlan.local(ax, az), UrbanPlan.local(bx, bz))


func shell_spot(x: float, z: float) -> Vector2:
	var at := UrbanPlan.local(x, z)
	return UrbanPlan.world_of(UrbanLanes.in_the_street(at.x, at.y, 2.0))


# Through a barricade's gap, and otherwise down the clear lane of the street.
func way_round(from: Vector2, target: Vector2) -> Vector2:
	for post in _tolls.blocks.posts:
		# Not one across a street the way turns out of before it.
		var before := (from.x - post.x) * post.fx + (from.y - post.z) * post.fz
		var after := (target.x - post.x) * post.fx + (target.y - post.z) * post.fz
		var across := (target.x - post.x) * post.fz - (target.y - post.z) * post.fx
		if before * after < 0.0 and absf(across) < float(post.site["front"]):
			return _tolls.blocks.way_through(from, target)
	if from.distance_to(target) > 60.0:
		# Off the path by a block or more: back to it by street.
		return UrbanPlan.world_of(UrbanLanes.steer_point(UrbanPlan.local(from.x, from.y), UrbanPlan.local(target.x, target.y)))
	return UrbanLanes.lane_ahead(from, target, 16.0)


func own_props() -> Dictionary:
	return UrbanProps.defs()


func lay_out_chunk(layout: ChunkLayout) -> void:
	UrbanLayout.lay_out(layout)


func raiders() -> void:
	variants = UrbanTollmen.variants()
	_tolls.longshot = _longshot
	_longshot.on_slug = _curfew.slug
	creatures = [_sweeper, _tar, _longshot, _tolls.doors, _curfew]
	hazards = [UrbanGlow.new(), UrbanSound.new(), UrbanLights.new(), UrbanTramway.new(), _tolls, _tolls.blocks, UrbanSewer.new()]
	waves = UrbanTollmen.waves()
	waves_loop = UrbanTollmen.LOOP
	quotas = UrbanTollmen.quotas()
	events = UrbanTollmen.events()
	baseline = {"hp": 1.45, "damage": 1.35, "speed": 1.0, "count": 1.0, "scrap": SCRAP_SHARE}
	full_scrap_kinds = [UrbanVan.KIND]
	spawn_roles = {
		UrbanTollmen.DUSTCART: "ahead", UrbanSweeper.KIND: "ahead", UrbanTarWagon.KIND: "ahead", UrbanTollmen.EXPRESS: "ahead",
	}
	places_spawns = true
	recycle_behind = 150.0
	UrbanSweeper.register_icon()
	UrbanLongshot.register_icon()
	UrbanTolls.register_icon()


func scrap_pace(time_s: float) -> float:
	return paced(SCRAP_PACE, time_s)


# Raiders come down the car's own streets; what lives below comes from below.
func place_spawn(x: float, z: float, role: String, kind: String, ctx: BiomeContext) -> Variant:
	if kind == UrbanSewer.CULVERT or kind == UrbanSewer.TRUNK:
		return Vector2(x, z)
	return UrbanLanes.place(role, kind, ctx)


func spawn_nemesis(tier: int, ctx: BiomeContext) -> Variant:
	return _curfew.arrive(tier, ctx)


func on_spit(kind: String, x: float, z: float, _radius: float, ctx: BiomeContext) -> bool:
	if kind != UrbanTarWagon.KIND:
		return false
	_tar.splash(x, z, ctx)
	return true


# Tyre smoke between two walls has nowhere to go: it fills the street from one
# to the other and hangs there. In a square it thins as it would anywhere.
func smoke_cover(x: float, z: float, out: SmokeCover) -> void:
	var at := UrbanPlan.local(x, z)
	if at.x < UrbanPlan.GRID_FROM - 12.0 or at.x > UrbanPlan.WALL_AT:
		return
	var off := UrbanLanes.off_streets(at.x, at.y)
	var held := clampf(1.0 - minf(off.x, off.y) / 8.0, 0.0, 1.0)
	out.life = 1.0 + SMOKE_LIFE * held
	out.growth = 1.0 + SMOKE_GROWTH * held
	out.launch = 1.0 - SMOKE_LAUNCH * held


func street_origin() -> Vector2:
	return UrbanPlan.world(UrbanPlan.GRID_FROM, 0.0)


func enter(ctx: BiomeContext) -> void:
	_paint_streets(ctx.world._ground_material as ShaderMaterial, true)
	_astray.clear()
	UrbanLanes.forget()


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


func update(dt: float, ctx: BiomeContext) -> void:
	UrbanLayout.build_one()
	for threat in ctx.spawner.threats:
		if threat.stage == EnemySystem.THREAT_WARNING and not threat.placed and not threat.enemy.is_empty() and not threat.has_meta("urban"):
			_brief(threat, ctx)
	_reseat_wait -= dt
	if _reseat_wait <= 0.0:
		_reseat_wait = RESEAT_EVERY * 0.5
		_bring_back(ctx)
	# A block south of a street stands between the camera and the foot of its
	# own wall: thin whatever is over the car, wherever it is.
	var car := ctx.car
	ctx.world.set_cutaway(Vector3(car.x, ctx.ground(car.x, car.z), car.z), CUTAWAY_RADIUS, CUTAWAY_ABOVE, CUTAWAY_KEPT)


# How a warned pack comes on when its countdown is spent.
func _brief(threat: EnemySystem.Threat, ctx: BiomeContext) -> void:
	threat.set_meta("urban", true)
	match threat.enemy:
		UrbanSewer.RAT:
			threat.on_release = UrbanSewer.loose_rats.bind(ctx)
		UrbanTollmen.COURIER, UrbanTollmen.TORCH:
			if threat.enemy == UrbanTollmen.TORCH and UrbanLanes.car_street(ctx).x != 1:
				threat.enemy = UrbanTollmen.COURIER # a torch has no room to stand off in a cross street
				threat.kind = "party"
			threat.on_release = _pincer.bind(ctx)
			# The other end of the street gets a marker too.
			var behind := UrbanLanes.down_street(ctx, -1.0, 90.0)
			if behind != Vector3.INF:
				ctx.warn_of_place(threat.kind, threat.countdown, behind.x, behind.y)
		UrbanTollmen.CRUISER:
			threat.on_release = _pursuit.bind(ctx)
		UrbanTollmen.EXPRESS:
			threat.on_release = _escort.bind(ctx)


# Half from each end of the car's street at once.
static func _pincer(threat: EnemySystem.Threat, ctx: BiomeContext) -> void:
	var halves: Array[Array] = [[], []]
	for n in threat.members.size():
		halves[n % 2].append(threat.members[n])
	for end in 2:
		var from := UrbanLanes.down_street(ctx, 1.0 if end == 0 else -1.0, 105.0, 0.0)
		if from == Vector3.INF:
			from = UrbanLanes.side_arm(ctx, 1.0 if end == 0 else -1.0, 0.0)
		if from != Vector3.INF:
			var file: Array[EnemySystem.Enemy] = []
			file.assign(halves[end])
			UrbanLanes.stand_in_file(file, Vector2(from.x, from.y), from.z, 2, 2.8, 2.6, ctx)


# From behind, two abreast.
static func _pursuit(threat: EnemySystem.Threat, ctx: BiomeContext) -> void:
	var from := UrbanLanes.down_street(ctx, -1.0, 90.0, 0.0)
	if from != Vector3.INF:
		UrbanLanes.stand_in_file(threat.members, Vector2(from.x, from.y), from.z, 2, 6.0, 5.0, ctx)


# The Express, horn sounding, with four couriers behind it.
static func _escort(threat: EnemySystem.Threat, ctx: BiomeContext) -> void:
	if threat.members.is_empty():
		return
	var bus := threat.members[0]
	var from := UrbanLanes.down_street(ctx, 1.0, 125.0, 0.0)
	if from != Vector3.INF:
		UrbanLanes.stand_in_file(threat.members, Vector2(from.x, from.y), from.z, 1, 1.0, 1.0, ctx)
	ctx.audio.train_horn()
	for n in 4:
		@warning_ignore("integer_division")
		var back := 9.0 + 3.0 * float(n / 2)
		var side := 1.5 if n % 2 == 0 else -1.5
		var fx := sin(bus.heading)
		var fz := cos(bus.heading)
		ctx.spawn(UrbanTollmen.COURIER, bus.x - fx * back + fz * side, bus.z - fz * back - fx * side, bus.heading)


# Raiders drive straight at the car and slide round one corner after it; two
# turns lose them. Those it has lost, and the camera cannot see, are put back
# on one of its streets. The Express sounds its horn.
func _bring_back(ctx: BiomeContext) -> void:
	_reseat_half = 1 - _reseat_half
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	if car.x < UrbanPlan.GRID_FROM - 40.0 or car.x > UrbanPlan.WALL_AT:
		return
	var street := UrbanLanes.car_street(ctx)
	var active := ctx.enemies.active
	for i in range(_reseat_half, active.size(), 2):
		var e := active[i]
		var spec := e.spec as EnemySystem.EnemySpec
		if spec.monster or not spec.recycles or e.keep or e.net_timer > 0.0 or e.seize_timer > 0.0:
			continue
		if (SimMath.view_active and ctx.in_view(e.x, e.z, 4.0)) or UrbanLanes.in_touch(UrbanPlan.local(e.x, e.z), car, street):
			_astray.erase(e)
			continue
		var lost := float(_astray.get(e, 0.0)) + RESEAT_EVERY
		_astray[e] = lost
		if lost < (RESEAT_BOSS_AFTER if spec.kind == "rig" else RESEAT_AFTER):
			continue
		var at: Variant = UrbanLanes.place("any", spec.id, ctx)
		if at == null:
			continue
		_astray.erase(e)
		ctx.spawner.reseat(e, at)
		if spec.kind == "rig":
			ctx.audio.train_horn()
	if _astray.size() > 160:
		_astray.clear()


func exit(ctx: BiomeContext) -> void:
	ctx.world.set_cutaway(Vector3.ZERO, 0.0)
	_paint_streets(ctx.world._ground_material as ShaderMaterial, false)
