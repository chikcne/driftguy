class_name BiomeHell
extends Biome

# Hell: the basin everything that dies on the surface sinks to, and the end of
# a run. Brief: design/biomes/hell.md.
#
# Its parts are in scripts/biomes/hell/: SlagRoad lays the ground, HellBeat is
# the clock (light, ash, tempo) and Flues fire on it, Clinkers are the raiders
# and Stoker lays Pall round the car, HellTerminus is the arena at the end.

const THROAT_FROM := 15000.0
const THROAT_LENGTH := 6000.0
const THROAT_MOUTH := 120.0 # half widths
const THROAT_NECK := 35.0

# The sump pools: burning oil in the lowest ground, at a level that never
# moves. Metres of ground height, and metres east of the border they lie between.
const SUMP_LEVEL := -2.9
const SUMP_FROM := 600.0
const SUMP_TO := 21000.0

const NO_TRAIN_WITHIN := 2000.0 # of the Terminus

# What a kill pays against its kind's own scrap, and the share of that by the
# clock, set with the census. It is steep: 6% more is three levels at 15:00.
const SCRAP := 0.323
const SCRAP_PACE := [[0.0, 1.0], [300.0, 0.95], [600.0, 0.82], [900.0, 0.975], [1200.0, 1.14], [1800.0, 1.18]]

var lights := HellLights.new()
var road := SlagRoad.new()
var beat := HellBeat.new()
var terminus := HellTerminus.new()
var sump := LavaTide.new()
var fires := HellFires.new()
var pall := Pall.new()
var flues := Flues.new()
var clinkers := Clinkers.new()
var stoker := Stoker.new()
var ring_stoker := Stoker.new(true)
var bolts := HellBolts.new()
var prime := PrimeMover.new()
var forerunner := Forerunner.new()
var echoes := HellEchoes.new()
var hearse := HearseTrain.new()


func _init() -> void:
	id = "hell"
	title = "Hell"
	underground = true
	scatter = [
		["rockA", 4.0], ["rockB", 3.0], ["cactus", 3.5], ["wreck", 2.5], ["deadTree", 1.5],
		["spire", 1.2], ["tireStack", 0.6], ["wall", 0.5], ["pylon", 0.3],
	]
	scatter_min = 1
	scatter_max = 3
	pebbles = 10
	shrubs = 6
	ruins_chance = 0.04
	path_half_width = 6.0
	features = SlagRoad.features()
	brush_prop = SlagRoad.BONES
	brush_scale = Vector2(0.85, 1.25)
	brush_radius = 1.4
	brush_drag = 0.02
	wall_prop = SlagRoad.SLAG_BANK
	wall_scale = Vector2(1.0, 1.0)
	train_every = Vector2(45.0, 70.0)
	train_consist = ["loco", "tanker", "guncar", "flatbed", "guncar", "caboose"]
	train_crew_scale = 1.5
	train_band_scale = 1.3


func open_half_width_at(into: float) -> float:
	if into < THROAT_FROM:
		return 0.0
	return lerpf(THROAT_MOUTH, THROAT_NECK, clampf((into - THROAT_FROM) / THROAT_LENGTH, 0.0, 1.0))


# --- Raiders, hazards and the nemesis ---

func raiders() -> void:
	nemesis = {"kind": Forerunner.ID, "tier_hp": 0.3, "tier_damage": 0.0, "tier_speed": 0.0, "jackpot": 150.0}
	final_boss = {"kind": PrimeMover.ID}
	baseline = default_baseline()
	baseline["damage"] = 1.5
	baseline["count"] = 1.0
	baseline["scrap"] = SCRAP
	full_scrap_kinds = [Clinkers.HAULER]
	variants = clinkers.variants()
	quotas = Clinkers.quotas()
	waves = Clinkers.sheet(quotas)
	waves_loop = Clinkers.LOOP
	events = Clinkers.events()
	pod_cap = 6
	spawn_roles = {Clinkers.FURNACE: "path", Clinkers.DRUMMER: "ahead", Clinkers.CARRIER: "ahead", Clinkers.CAMEL: "ahead"}
	creatures = [stoker, ring_stoker, prime, forerunner, echoes.thorns]

	sump.follows_clock = false
	sump.weights = Clinkers.weights()
	for part: Variant in [road, beat, terminus, fires, pall, flues, clinkers, stoker, ring_stoker, bolts, prime, forerunner, echoes, hearse]:
		part.lights = lights
	for part: Variant in [road, flues, clinkers, prime, echoes]:
		part.beat = beat
	for part: Variant in [fires, flues, clinkers, stoker, ring_stoker, prime, forerunner, hearse]:
		part.pall = pall
	clinkers.fires = fires
	prime.fires = fires
	prime.flues = flues
	prime.bolts = bolts
	prime.terminus = terminus
	forerunner.fires = fires
	forerunner.bolts = bolts
	forerunner.prime = prime
	pall.rekindles = Clinkers.rekindles()
	# The Beat runs before everything that keeps time by it.
	hazards = [lights, beat, sump, road, terminus, pall, fires, flues, clinkers, bolts, echoes, echoes.rock, hearse]


# The Hearse Train keeps clear of the end of the line.
func trains_run(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(HellTerminus.centre()) > NO_TRAIN_WITHIN


func scrap_pace(time_s: float) -> float:
	return paced(SCRAP_PACE, time_s)


func enter(ctx: BiomeContext) -> void:
	forerunner.reset()
	pall.on_flashback = _flash_back.bind(ctx)
	pall.on_burnt = prime.pall_burnt.bind(ctx)
	prime.reset(ctx)
	var west := Route.biome_x(index())
	Lava.set_pool(west + SUMP_FROM, west + SUMP_TO, SUMP_LEVEL, 600.0)


func _flash_back(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var driver := (e.spec as EnemySystem.EnemySpec).driver
	if driver is Stoker:
		(driver as Stoker).flash_back(e, ctx)
	elif driver is Forerunner:
		(driver as Forerunner).flash_back(e, ctx)


func clear_callbacks() -> void:
	pall.on_flashback = Callable()
	pall.on_burnt = Callable()


func exit(ctx: BiomeContext) -> void:
	clear_callbacks()
	prime.reset(ctx)
	Lava.set_pool(0.0, 0.0, Lava.NO_LAVA)
	ctx.world.set_cutaway(Vector3.ZERO, 0.0)


func update(_dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	# The waves thin for each Forerunner about: the night is about them.
	field_scale = maxf(0.5, 1.0 - 0.09 * float(forerunner.living().size()))
	# Whatever stands between the camera and the car is thinned: the Prime
	# Mover, a house of iron, more than the rest.
	var by_prime := prime.fighting() and ctx.distance_to_car(prime.x, prime.z) < 34.0
	ctx.world.set_cutaway(Vector3(car.x, ctx.ground(car.x, car.z), car.z), 9.5 if by_prime else 7.0, 2.0 if by_prime else 2.5, 0.12 if by_prime else 0.3)


# --- notices ---

func spawn_nemesis(tier: int, ctx: BiomeContext) -> Variant:
	return forerunner.instead_of(tier, ctx)


func spawn_final_boss(ctx: BiomeContext) -> Variant:
	return prime.arrive(ctx)


func on_enemy_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if Clinkers.is_pit_mould(e):
		prime.mould_broken(e, ctx)
	clinkers.on_wreck_settled(e, ctx)


func on_petrol(x: float, z: float, ctx: BiomeContext) -> bool:
	clinkers.petrol(x, z, ctx)
	return true


func on_spit(kind: String, x: float, z: float, radius: float, ctx: BiomeContext) -> bool:
	if kind != Clinkers.CAMEL:
		return false
	clinkers.spit(x, z, radius, ctx)
	return true


func on_shell(x: float, z: float, _radius: float, _ctx: BiomeContext) -> void:
	fires.add(x, z, 3.0, Clinkers.SHELL_SECONDS, Clinkers.FIRE_DAMAGE, "shell")


func on_blast(x: float, z: float, radius: float, damage: float, ctx: BiomeContext) -> void:
	pall.light_at(x, z, radius * 0.8)
	echoes.rock.on_blast(x, z, radius, damage, ctx)
	PlainsHerds.shared(ctx).blast_at(x, z, ctx)


func on_player_hit(e: EnemySystem.Enemy, _damage: float, closing_speed: float, ctx: BiomeContext) -> void:
	PlainsHerds.shared(ctx).player_hit(e, closing_speed, ctx)


func on_jolt(x: float, z: float, _damage: float, _ctx: BiomeContext) -> void:
	pall.light_at(x, z, 1.5)


func show_clock(ctx: BiomeContext) -> void:
	beat.show(ctx, Route.biome_weight_at(id, ctx.car.x, ctx.car.z))


# For tools/bench.gd, called once a second:
#
#   stage=pall    the car stands in the thick of 180 segments of Pall
#   stage=flues   the Terminus's three rings of Flues round the car, one ring firing each second
#   stage=ghosts  three Forerunners
#   stage=boss    the fight in the Terminus, from its second phase
func bench_stage(stage: String, ctx: BiomeContext) -> void:
	var car := ctx.car
	match stage:
		"pall":
			for n in 40:
				var a := randf() * TAU
				var out := randf_range(4.0, 32.0)
				pall.lay(car.x + car.vx * 0.5 + sin(a) * out, car.z + car.vz * 0.5 + cos(a) * out)
		"flues":
			var rings := flues.add_rings(Vector2(car.x, car.z), PrimeMover.RINGS)
			for flue: Flues.Flue in rings[int(ctx.time) % rings.size()]:
				flues.fire_in(flue, 0.2)
		"ghosts":
			while forerunner.living().size() < 3:
				var at := ctx.point_ahead(30.0, 12.0)
				if ctx.spawn(Forerunner.ID, at.x, at.y, NAN, {"always": true, "hp_scale": 100.0}) == null:
					break
		"boss":
			var pit := HellTerminus.centre()
			if ctx.distance_to_car(pit.x, pit.y) > 100.0:
				car.x = pit.x - 40.0
				car.z = pit.y
			elif prime.core == null:
				spawn_final_boss(ctx)


# --- Scenery, obstacles and roads ---

func own_props() -> Dictionary:
	return SlagRoad.own_props()


func decor_meshes() -> Dictionary:
	var out := SlagRoad.meshes()
	out.merge(HellTerminus.meshes())
	return out


func lay_out_chunk(layout: ChunkLayout) -> void:
	SlagRoad.lay_out(layout)
	HellTerminus.lay_out(layout)


func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	SlagRoad.place_feature(layout, row, count, x, z, heading)
