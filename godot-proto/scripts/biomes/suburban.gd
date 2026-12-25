class_name BiomeSuburban
extends Biome

# The Suburban zone, which opens on the Highway. Brief: design/biomes/suburban.md.
#
# Two movements in one round: five kilometres of highway where wreckage is
# met at speed, then streets that turn the car through right-angle corners
# someone else laid out. Where everything stands is SuburbPlan's; SuburbLayout
# sets it down; the rest of the biome lives beside this file in
# scripts/biomes/suburban/.


const GARAGES_FROM := 420.0
const SIRENS_FROM := 540.0
const THREE_COME_OUT := 720.0
const SMOKE_LIFE := 0.8
const SMOKE_GROWTH := 0.3
const SMOKE_LAUNCH := 0.5
const CUTAWAY_RADIUS := 5.0
const CUTAWAY_ABOVE := 2.2
const CUTAWAY_KEPT := 0.25
# What a kill pays, as the round goes on (scrap_pace): tuned with
# tools/census.gd to the Desert's levelling curve.
const SCRAP_PACE := [[0.0, 0.14], [600.0, 0.2], [900.0, 0.3], [1500.0, 0.37]]

var _hoppers := SuburbHopper.new()
var _clubhouse := SuburbClubhouse.new()
var _checkpoints := RoadCheckpoint.new()
var _garages := AmbushDoor.new("garage_door")
var _mower := Groundskeeper.new()
var _railway := SuburbRailway.new()
var _halts := {}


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


# Depots here are commuter halts.
func depot_meshes(_empty: bool) -> Dictionary:
	if _halts.is_empty():
		_halts = SuburbRailway.halt_meshes()
	return _halts


func enter(ctx: BiomeContext) -> void:
	# The street grid the ground paints is the plan's, whichever outpost the
	# round began at.
	var ground := ctx.world._ground_material as ShaderMaterial
	if ground != null:
		ground.set_shader_parameter("grid_origin_metres", SuburbPlan.grid_origin())


func raiders() -> void:
	variants = SuburbWatch.variants()
	creatures = [SuburbBins.new(), SuburbMortar.new(), _clubhouse, _hoppers, _checkpoints.wardens("warden"), _garages, _mower]
	nemesis = {"kind": Groundskeeper.KIND, "jackpot": 0.0}
	_mower.raze = _checkpoints.raze
	hazards = [_checkpoints, _railway, SuburbLights.new()]
	_checkpoints.sites_near = _checkpoint_sites
	_garages.doors_near = _garage_doors
	_garages.from_time = GARAGES_FROM
	RoadCheckpoint.register_icon()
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


func spawn_nemesis(tier: int, ctx: BiomeContext) -> Variant:
	return _mower.arrive(tier, ctx)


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
	_checkpoints.extra_bottles = 1 if ctx.time >= SuburbWatch.NIGHT_WATCH else 0
	if ctx.time >= SuburbWatch.NIGHT_WATCH and ctx.time < SuburbWatch.NIGHT_WATCH + 5.0 and ctx.once("night_watch"):
		ctx.banner("THE NIGHT WATCH IS ON")
		ctx.audio.train_horn()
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


# --- checkpoints and garages ---

# The plan's checkpoints near the car, as RoadCheckpoint wants them.
func _checkpoint_sites(ctx: BiomeContext) -> Array:
	var at := SuburbPlan.local(ctx.car.x, ctx.car.z)
	var out := []
	for site in SuburbPlan.checkpoints_near(at.x, at.y, RoadCheckpoint.RAISE_AT):
		var spot := SuburbPlan.world(site["bx"], site["bz"])
		if Rails.near_track(spot.x, spot.y, 22.0) or Rails.near_depot(spot.x, spot.y, 22.0):
			continue
		var first: bool = site["first"]
		out.append({
			"key": site["key"], "x": spot.x, "z": spot.y, "heading": PI * 0.5,
			"half_road": site["half_road"], "front": site["front"], "gate_side": site["gate_side"],
			"bottles": 1 if first else 2, "siren": ctx.time >= SIRENS_FROM and not first, "cache": 5,
		})
	return out


func _garage_doors(ctx: BiomeContext) -> Array:
	var at := SuburbPlan.local(ctx.car.x, ctx.car.z)
	var out := []
	if not SuburbPlan.in_grid(at.x):
		return out
	for door in SuburbPlan.garages_near(at.x, at.y, 90.0):
		var spot := SuburbPlan.world(door.x, door.y)
		if Rails.near_track(spot.x, spot.y, 20.0) or Route.near_outpost(spot.x, spot.y, 14.0):
			continue
		out.append({
			"key": "%d:%d" % [int(door.x), int(door.y)], "x": spot.x, "z": spot.y,
			"heading": 0.0 if door.z > 0.0 else PI,
			"kinds": ["wagon", "paperboy", "wagon"], "count": 3 if ctx.time >= THREE_COME_OUT else 2,
		})
	return out


func way_round(from: Vector2, target: Vector2) -> Vector2:
	var past := _checkpoints.way_through(from, target)
	if past != target:
		return past
	# In among the houses, as a player would: back out to the street first,
	# and not on through the gap the path happens to lie beyond.
	var at := SuburbPlan.local(from.x, from.y)
	if SuburbPlan.in_grid(at.x):
		var off := SuburbStreets.off_roads(at.x, at.y)
		if off.x > SuburbPlan.EDGE + 3.0 and off.y > SuburbPlan.EDGE + 3.0:
			return SuburbPlan.world(at.x, float(SuburbStreets.nearest_street(at.y)) * SuburbPlan.BLOCK_Z)
	return target
