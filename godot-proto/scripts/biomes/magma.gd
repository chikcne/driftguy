class_name BiomeMagma
extends Biome

# The Magma: basalt caverns flooding with lava. Brief: design/biomes/magma.md.
#
# The lava is in scripts/biomes/magma/: Lava says where it is and how high,
# and LavaTide is what it does to the round (the level by the clock, the car,
# its tyres, the raiders, thrown slag and frost crust).

# The light by the clock (WorldLook mood keys): pale, cold work floods far
# overhead that fail stage by stage, and the lava underneath that takes over.
# By midnight it is not dark but glare: the dry ground goes black while the
# lava brightens.
const LIGHT: Array[Dictionary] = [
	{
		"at": 0.0, "sun_color": Color(0.86, 0.93, 1.0), "sun_energy": 0.85, "sun_elevation_deg": 66.0, "shadow_opacity": 0.65,
		"ambient_color": Color(0.62, 0.62, 0.7), "ambient_energy": 0.7, "haze": Color(0.075, 0.06, 0.07),
		"ground_light": Color(1.0, 1.02, 1.1), "shadow_pigment": Color(0.06, 0.05, 0.1), "scenery_shadow_fill": Color(0.02, 0.018, 0.03),
		"unlit_tint": Color(0.8, 0.8, 0.86), "glow": 0.4,
	},
	{
		"at": 540.0, "sun_color": Color(0.9, 0.92, 0.95), "sun_energy": 0.78, "sun_elevation_deg": 66.0, "shadow_opacity": 0.62,
		"ambient_color": Color(0.7, 0.58, 0.58), "ambient_energy": 0.7, "haze": Color(0.085, 0.045, 0.045),
		"ground_light": Color(0.98, 0.93, 0.92), "shadow_pigment": Color(0.08, 0.04, 0.08), "scenery_shadow_fill": Color(0.03, 0.015, 0.02),
		"unlit_tint": Color(0.8, 0.74, 0.76), "glow": 0.45,
	},
	{
		"at": 840.0, "sun_color": Color(1.0, 0.74, 0.55), "sun_energy": 0.5, "sun_elevation_deg": 62.0, "shadow_opacity": 0.5,
		"ambient_color": Color(0.95, 0.52, 0.38), "ambient_energy": 0.72, "haze": Color(0.11, 0.032, 0.02),
		"ground_light": Color(0.82, 0.64, 0.56), "shadow_pigment": Color(0.1, 0.025, 0.05), "scenery_shadow_fill": Color(0.05, 0.012, 0.005),
		"unlit_tint": Color(0.84, 0.64, 0.56), "glow": 0.52,
	},
	{
		"at": 1020.0, "sun_color": Color(1.0, 0.62, 0.42), "sun_energy": 0.34, "sun_elevation_deg": 60.0, "shadow_opacity": 0.42,
		"ambient_color": Color(1.0, 0.44, 0.26), "ambient_energy": 0.8, "haze": Color(0.16, 0.042, 0.018),
		"ground_light": Color(0.66, 0.47, 0.4), "shadow_pigment": Color(0.1, 0.018, 0.03), "scenery_shadow_fill": Color(0.07, 0.014, 0.004),
		"unlit_tint": Color(0.84, 0.58, 0.48), "glow": 0.58,
	},
	{
		"at": 1620.0, "sun_color": Color(1.0, 0.56, 0.36), "sun_energy": 0.3, "sun_elevation_deg": 60.0, "shadow_opacity": 0.38,
		"ambient_color": Color(1.0, 0.4, 0.22), "ambient_energy": 0.84, "haze": Color(0.2, 0.048, 0.018),
		"ground_light": Color(0.56, 0.37, 0.31), "shadow_pigment": Color(0.09, 0.014, 0.02), "scenery_shadow_fill": Color(0.09, 0.016, 0.003),
		"unlit_tint": Color(0.84, 0.54, 0.43), "glow": 0.62,
	},
	{
		"at": 1800.0, "sun_color": Color(1.0, 0.45, 0.28), "sun_energy": 0.2, "sun_elevation_deg": 60.0, "shadow_opacity": 0.3,
		"ambient_color": Color(1.0, 0.33, 0.14), "ambient_energy": 0.92, "haze": Color(0.3, 0.066, 0.02),
		"ground_light": Color(0.42, 0.25, 0.21), "shadow_pigment": Color(0.07, 0.01, 0.012), "scenery_shadow_fill": Color(0.12, 0.02, 0.003),
		"unlit_tint": Color(0.86, 0.48, 0.36), "glow": 0.68,
	},
]
# How far the veins in cool rock are lit, by the same times.
const VEINS: Array[Vector2] = [Vector2(0.0, 0.3), Vector2(540.0, 0.36), Vector2(840.0, 0.45), Vector2(1020.0, 0.6), Vector2(1620.0, 0.7), Vector2(1800.0, 0.95)]

# What a kill pays, set by the census to the levelling curve: the baseline, and
# (time, share of it) as the sheet thickens with raiders that die slowly.
const SCRAP := 0.33
const SCRAP_PACE: Array[Vector2] = [
	Vector2(0.0, 1.0), Vector2(540.0, 1.0), Vector2(720.0, 1.6), Vector2(900.0, 1.8), Vector2(1200.0, 1.9), Vector2(1500.0, 1.85), Vector2(1800.0, 1.9),
]

var tide := LavaTide.new()
var smokes := LavaSmokes.new()
var works := MagmaWorks.new()
var ladles := LadleTrain.new()
var slaggers := Slaggers.new()
var skimmer := Skimmer.new()
var motherlode := Motherlode.new()
var _light_at := -1.0
var _light_mood := {}


func _init() -> void:
	id = "magma"
	title = "Magma"
	underground = true

	scatter = [
		["rockA", 4.0], ["rockB", 4.0], ["spire", 2.0], ["cactus", 3.0], ["deadTree", 2.0],
	]
	scatter_min = 1
	scatter_max = 3
	pebbles = 12
	shrubs = 6
	ruins_chance = 0.02
	# No cave walls: the chamber is one open floor, and lava is what divides it.
	open_half_width = 0.0
	path_half_width = Lava.DECK # the Cold Road's deck
	features = [
		{"prop": MagmaWorks.PIPE, "every": MagmaWorks.PIPE_EVERY, "first": 20.0, "across": 7.9, "alternate": true, "from": 60.0, "to": 21600.0},
		{"call": "tubs", "line": "rail", "every": 760.0, "first": 500.0, "across": 8.4, "reach": 12.0},
	]

	World.ground_field = Lava.field_for_chunk
	places_spawns = true


# --- Raiders, hazards and the nemesis ---

func raiders() -> void:
	# Tougher than the mines by the framework's own steps, but no more
	# numerous: the sheet's head-counts are already set against the hundred
	# that may be alive.
	baseline = default_baseline()
	baseline["damage"] = 1.45
	baseline["count"] = 1.0
	baseline["scrap"] = SCRAP
	full_scrap_kinds = [Slaggers.INGOT]
	fire_scale = 0.6 # plate that has stood by lava
	variants = slaggers.variants()
	quotas = slaggers.quotas(Skimmer.ID)
	waves = Slaggers.sheet(quotas)
	waves_loop = 4
	events = Slaggers.events()
	pod_cap = 6
	spawn_roles = {Slaggers.HAULER: "path", Slaggers.BELLOWS: "ahead", Slaggers.CARRIER: "ahead", Slaggers.CINDERBACK: "ahead"}
	tide.weights = Slaggers.weights()
	tide.weights[Skimmer.ID] = LavaTide.OF_THE_LAVA
	tide.rally_shields = true
	slaggers.tide = tide
	tide.on_surge = func() -> void: works.all_at_once = 3.0
	hazards = [tide, works, slaggers, smokes, ladles]
	motherlode.tide = tide
	smokes.tide = tide
	smokes.on_frost = motherlode.note_frost
	smokes.on_conduct = motherlode.shock
	steam_scale = 1.5
	tide.weights[Motherlode.ID] = LavaTide.OF_THE_LAVA
	creatures = [skimmer, motherlode]
	nemesis = {"kind": Motherlode.ID, "tier_hp": 0.35, "tier_damage": 0.0, "tier_speed": 0.0}


func scrap_pace(time_s: float) -> float:
	return _by_clock(SCRAP_PACE, time_s)


func place_spawn(x: float, z: float, _role: String, kind: String, ctx: BiomeContext) -> Variant:
	return slaggers.place(x, z, kind, Skimmer.ID, ctx)


func nemesis_point(_tier: int, ctx: BiomeContext) -> Vector2:
	return Motherlode.arrival(ctx)


func on_enemy_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	slaggers.on_wreck_settled(e, ctx)


# A Slag Slinger's pot, or a ladler's from the train: slag, not petrol.
func on_petrol(x: float, z: float, ctx: BiomeContext) -> bool:
	Lava.add_slag(x, z, Slaggers.SLING_RADIUS, Slaggers.SLING_SECONDS)
	ctx.audio.monster_splat(ctx.loudness(x, z) * 0.6)
	return true


# The Ladle Train's shells are full of slag.
func on_shell(x: float, z: float, _radius: float, _ctx: BiomeContext) -> void:
	Lava.add_slag(x, z, 3.0, 5.0, "shell")


# A Cinderback's glob.
func on_spit(kind: String, x: float, z: float, _radius: float, ctx: BiomeContext) -> bool:
	if kind != Slaggers.CINDERBACK:
		return false
	Lava.add_slag(x, z, Slaggers.SPIT_RADIUS, Slaggers.SLING_SECONDS)
	ctx.audio.monster_splat(ctx.loudness(x, z) * 0.8)
	return true


func on_smoke(x: float, z: float, compound: int, _puffs: int, ctx: BiomeContext) -> void:
	smokes.on_smoke(x, z, compound, ctx)


func on_jolt(x: float, z: float, damage: float, ctx: BiomeContext) -> void:
	smokes.on_jolt(x, z, damage, ctx)


func update(_dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	# Basalt stacks between the camera and the car are thinned, so it is never lost.
	ctx.world.set_cutaway(Vector3(car.x, ctx.ground(car.x, car.z), car.z), 7.0, 2.5)


func on_blast(x: float, z: float, radius: float, _damage: float, ctx: BiomeContext) -> void:
	works.on_blast(x, z, radius, ctx)
	# A blast on skin breaks it.
	var d := Lava.depth(x, z)
	if d >= 0.0 and d < Lava.SKIN_DEPTH:
		Lava.add_slag(x, z, maxf(1.5, radius * 0.6), 4.0)


func show_clock(ctx: BiomeContext) -> void:
	var weight := Route.biome_weight_at(id, ctx.car.x, ctx.car.z)
	if absf(ctx.time - _light_at) > 0.5:
		_light_at = ctx.time
		_light_mood = _light_by_clock(ctx.time)
	ctx.main._look.relight(_light_mood, weight, true)
	ctx.main._look.ground_material.set_shader_parameter("lava_lit_reach", _by_clock(VEINS, ctx.time) * weight)


func exit(ctx: BiomeContext) -> void:
	ctx.world.set_cutaway(Vector3.ZERO, 0.0)
	ctx.main._look.relight({}, 0.0)
	ctx.main._look.ground_material.set_shader_parameter("lava_lit_reach", 0.0)


static func _light_by_clock(time_s: float) -> Dictionary:
	var later := 1
	while later < LIGHT.size() - 1 and float(LIGHT[later]["at"]) < time_s:
		later += 1
	var from := LIGHT[later - 1]
	var to := LIGHT[later]
	var mood := WorldLook._between(from, to, SimMath.saturate((time_s - float(from["at"])) / (float(to["at"]) - float(from["at"]))))
	mood["lamps_on"] = 1.0
	return mood


static func _by_clock(keys: Array[Vector2], time_s: float) -> float:
	for k in range(1, keys.size()):
		if time_s < keys[k].x:
			return lerpf(keys[k - 1].y, keys[k].y, (time_s - keys[k - 1].x) / (keys[k].x - keys[k - 1].x))
	return keys[keys.size() - 1].y


# --- Scenery, obstacles and roads ---

func decor_meshes() -> Dictionary:
	return MagmaWorks.meshes()


func lay_out_chunk(layout: ChunkLayout) -> void:
	MagmaWorks.lay_out(layout)


# A string of rusted ore tubs shunted off the track, on the edge of the bank.
func place_feature(layout: ChunkLayout, row: Dictionary, _count: int, x: float, z: float, heading: float) -> void:
	if row["call"] != "tubs" or Route.near_outpost(x, z, 20.0) or Rails.near_depot(x, z, 16.0) or Route.near_path(x, z, 26.0):
		return
	for n in 3:
		var tx := x + sin(heading) * 3.2 * float(n - 1)
		var tz := z + cos(heading) * 3.2 * float(n - 1)
		if layout.inside(tx, tz):
			layout.add_mesh(MagmaWorks.TUB, SimMath.sim_transform(tx, DesertTerrain.ground_height(tx, tz), tz, heading))
			layout.add_collider(tx, tz, 1.3)
