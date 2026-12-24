class_name BiomePlains
extends Biome

# The Plains. Brief: design/biomes/plains.md. As built: godot-proto/README.md.
#
# Open grass with almost nothing to hide behind, and herds of buffalo on it.
# The herds are PlainsHerds (scripts/biomes/plains/herds.gd), which any biome
# can call; the animals, riders and bulls are creatures in the files beside
# it; what is set down along the path and the track is PlainsScenery. This
# file is the sheet, and the round's script: where the herds stand, when they
# are woken, the Drive, the Crossing and the nemesis.

const COBALT := Color("#2f55b4")
const BONE := Color("#efe6d0")

# The herds' clock, in seconds of the round.
const HERDS_FROM := 300.0 # bands only before this, herds after
const RUN_FROM := 720.0 # the Crossings begin
const BED_FROM := 1020.0 # the herds lie down for the night
const RESTLESS_FROM := 1620.0 # and are back on their feet, spooking at twice the range

const SITE_GAP := Vector2(900.0, 1500.0) # metres of path between herd sites
const SITE_REACH := 250.0 # how far from the path one may stand
const SITE_RAIL_GAP := 150.0 # and how close to the track it may not
const SITE_WAKE := 320.0
const SITE_SLEEP := 460.0
const SITES_AWAKE := 2
const FIRST_SITE := 600.0 # metres from the start of the round
const BAND := Vector2i(10, 16)
const HERD := Vector2i(28, 90)
const GREAT_HERD := Vector2i(160, 240)

const CROSSING_FIRST := 750.0
const CROSSING_EVERY := 150.0
const CROSSING_WARNING := 7.0
const CROSSING_AHEAD := 350.0 # metres of path ahead of the car it crosses at
const CROSSING_LEAD := 56.0 # metres its head is short of the path when it appears
const CROSSING_DROVERS_FROM := 900.0
const DRIVE_BAND := 16
const DRIVE_REACH := 260.0
const TAILGATE_ANIMALS := 8

const NEMESIS_FIELD := 0.6
const NEMESIS_REAL_LIMIT := 30
const NIGHT_HERD := 30
const NIGHT_DEAF_SECONDS := 6.0 # how long the Night Herd ignores smoke after a call
const CALL_HERDS_REACH := 300.0

var herds: PlainsHerds
var scenery: PlainsScenery
var pale_bull: PlainsBulls.PaleBull

var _sites: Array[Site] = []
var _site_timer := 0.0
var _next_crossing := CROSSING_FIRST
var _crossing: EnemySystem.Threat
var _crossing_at := Vector3.ZERO # where it will cross the path, and its heading
var _drive_at := -1000.0
var _stage := -1 # which part of the herds' clock is in force
var _thunder := 0.0


# A place a herd stands, dormant until the car comes near.
class Site:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var along := 0.0
	var heading := 0.0 # the path's, there
	var size := 0.5 # 0 to 1 between the smallest and the largest for the hour
	var roll := 0.0
	var first := false
	var herd: PlainsHerds.Herd
	var done := false


func _init() -> void:
	id = "plains"
	title = "Plains"
	underground = false
	scenery = PlainsScenery.new()
	scenery.set_up(self)


# --- Scenery: PlainsScenery lays it all ---

func lay_out_chunk(layout: ChunkLayout) -> void:
	scenery.lay_out_chunk(layout)


func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	scenery.place_feature(layout, row, count, x, z, heading)


# --- Raiders, herds and the nemesis ---

func raiders() -> void:
	herds = PlainsHerds.shared()

	# One row a minute. The field is about a third of the Desert's: 20 of the
	# 100 are always held back for buffalo, and a herd takes up to 36.
	var outrider := "plains_outrider"
	var catcher := "plains_bullcatcher"
	var longhorn := "plains_longhorn"
	waves = [
		[3, [[outrider, 1.0]]],
		[9, [[outrider, 4.0], ["buggy", 1.0]]],
		[16, [[outrider, 3.0], ["buggy", 2.0]]],
		[22, [[outrider, 2.0], ["buggy", 3.0], ["bomber", 0.5]]],
		[28, [[outrider, 4.0], ["buggy", 2.0], [catcher, 1.0]]],
		[26, [["buggy", 3.0], [catcher, 2.0], ["bomber", 0.5]]],
		[36, [[outrider, 5.0], ["buggy", 1.0], [longhorn, 1.0]]],
		[42, [[outrider, 3.0], [longhorn, 2.0], ["bomber", 0.6]]],
		[48, [[outrider, 3.0], ["buggy", 2.0], [longhorn, 1.0], ["bomber", 0.6]]],
		[42, [["buggy", 2.0], [catcher, 2.0], [longhorn, 2.0]]],
		[52, [[outrider, 5.5], ["buggy", 2.0], ["bomber", 0.9]]],
		[56, [[outrider, 3.0], ["buggy", 2.0], [catcher, 1.0], [longhorn, 1.0]]],
		[40, [[outrider, 3.0], ["buggy", 2.0], ["bomber", 0.6]]],
		[46, [[outrider, 3.0], [longhorn, 2.0], ["bomber", 0.6]]],
		[52, [[outrider, 4.0], ["buggy", 2.0], [catcher, 1.0], ["bomber", 0.7]]],
		[46, [["buggy", 2.0], [catcher, 2.0], [longhorn, 2.0]]],
	]
	# Minutes 16 to 19 repeat until midnight, and after it.
	var late := [
		[56, [[outrider, 5.5], ["buggy", 2.0], ["bomber", 0.9]]],
		[58, [[outrider, 3.0], ["buggy", 2.0], [longhorn, 2.0], ["bomber", 0.7]]],
		[52, [["buggy", 3.0], [catcher, 2.0], [longhorn, 1.0], ["bomber", 0.6]]],
		[60, [[outrider, 4.0], ["buggy", 2.0], [catcher, 1.0], [longhorn, 1.0]]],
	]
	for _i in 4:
		waves.append_array(late)
	waves_loop = 4

	quotas = [
		{"kind": "firebike", "from": 210.0, "count": [1, 4], "full_at": 900.0, "respawn": 6.0},
		{"kind": "plains_drover", "from": 270.0, "count": [1, 4], "full_at": 900.0, "respawn": 14.0, "warn": "drover"},
		{"kind": "drummer", "from": 360.0, "count": [1, 2], "full_at": 900.0, "respawn": 20.0, "warn": "drummer"},
		{"kind": "plains_roper", "from": 540.0, "count": [1, 3], "full_at": 1080.0, "respawn": 16.0, "warn": "roper"},
	]

	events = [
		{"id": "hoarder", "first": 105.0, "every": 105.0, "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": "hoarder", "only_one": true, "approach": "ahead", "distance": 92.0},
		]},
		# A war party every 70 s: outriders, and in turn a Drive (two drovers
		# for the nearest herd; update() brings a band in if there is none)
		# and a pack of Longhorns.
		{"id": "war_party", "first": 70.0, "every": 70.0, "warn": 4.0, "packs": [
			{"icon": "party", "kind": outrider, "size": [5, 12], "grow": 60.0, "spread": 0.22},
			{"icon": "drover", "kind": "plains_drover", "from": 270.0, "size": [2, 2], "spread": 0.3},
			{"icon": "pursuit", "kind": longhorn, "from": 360.0, "size": [3, 6], "grow": 240.0, "grow_from": 360.0, "spread": 0.22},
		]},
		# A boss every 165 s from 3:00: the Stockade Rig, taking turns with a
		# Herd Bull from 12:00.
		{"id": "boss", "first": 180.0, "every": 165.0, "warn": 6.0, "packs": [
			{"icon": "herdbull", "kind": "plains_herdbull", "from": RUN_FROM, "big": true, "approach": "ahead"},
			{"icon": "boss", "kind": "plains_stockade", "big": true},
		]},
		# Striders across the car's bows, as the Desert's scarabs come.
		{"id": "flock", "first": 480.0, "every": 80.0, "warn": 3.5, "packs": [
			{
				"icon": "flock", "kind": "plains_strider", "size": [14, 24], "grow": 40.0, "grow_from": 480.0,
				"approach": "across", "column": true, "distance": 95.0,
			},
		]},
	]

	baseline = {"hp": 1.3, "damage": 1.15}
	alive_cap = 100
	reserve = 20
	spawn_roles = {"plains_roper": "side", "plains_drover": "side"}

	variants = [
		{
			"id": outrider, "of": "bike", "name": "Outrider",
			"hp": 0.875, "speed": 1.125, "accel": 1.125,
			"colors": {Palette.RAIDER_RED: COBALT, Palette.RAIDER_YELLOW: BONE},
			"parts": func(kit: ModelKit) -> void:
				# A bone-white lance flag, to tell it from a Desert bike at a glance.
				kit.box(Vector3(0.06, 1.3, 0.06), Vector3(0.0, 1.5, -0.75), BONE)
				kit.box(Vector3(0.04, 0.3, 0.5), Vector3(0.0, 2.0, -1.0), COBALT),
		},
		{
			"id": catcher, "of": "truck", "name": "Bull-catcher",
			"speed": 1.128, "mass": 1.467, "front_armor": 1.43, "set": {"front_bonus": 22.0},
			"colors": {Palette.RAIDER_RED: COBALT, Palette.RAIDER_YELLOW: BONE, Palette.RUST: COBALT, Palette.RUST_LIGHT: BONE, Palette.RUST_DARK: COBALT.darkened(0.35)},
			"parts": func(kit: ModelKit) -> void:
				# The catcher: a bone-white frame of bars across the nose.
				kit.box(Vector3(2.5, 0.18, 0.18), Vector3(0.0, 0.75, 2.75), BONE)
				kit.box(Vector3(2.5, 0.18, 0.18), Vector3(0.0, 1.35, 2.75), BONE)
				for side: float in [-1.0, 0.0, 1.0]:
					kit.box(Vector3(0.18, 0.9, 0.18), Vector3(1.1 * side, 1.05, 2.75), BONE),
		},
		{
			"id": longhorn, "of": "interceptor", "name": "Longhorn",
			"hp": 0.833, "speed": 1.184, "set": {"front_bonus": 18.0},
			"colors": {Palette.RAIDER_RED: COBALT, Palette.RAIDER_YELLOW: BONE, Palette.RAIDER_PURPLE: COBALT},
			"parts": func(kit: ModelKit) -> void:
				# A pair of long horns across the bonnet.
				kit.box(Vector3(2.9, 0.16, 0.16), Vector3(0.0, 1.0, 1.55), BONE)
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0.16, 0.16, 0.6), Vector3(1.45 * side, 1.0, 1.85), BONE),
		},
		{
			"id": "plains_strider", "of": "scarab", "name": "Strider",
			"speed": 1.069, "set": {"height": 1.9}, "scale": 1.35, "tint": Color(0.72, 0.8, 1.0),
			"think": _strider_think,
		},
		{
			"id": "plains_stockade", "of": "rig", "name": "Stockade Rig",
			"hp": 1.111, "speed": 1.104,
			"colors": {Palette.RAIDER_RED: COBALT, Palette.RAIDER_YELLOW: BONE, Palette.RUST: COBALT, Palette.RUST_LIGHT: BONE, Palette.RUST_DARK: COBALT.darkened(0.35)},
			"parts": func(kit: ModelKit) -> void:
				# Stock rails down both sides of the trailer.
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0.14, 0.16, 6.4), Vector3(1.55 * side, 3.5, -2.6), BONE)
					kit.box(Vector3(0.14, 0.16, 6.4), Vector3(1.55 * side, 2.9, -2.6), BONE),
			"think": _stockade_think,
		},
	]

	pale_bull = PlainsBulls.PaleBull.new()
	pale_bull.on_call = _on_call
	creatures = [
		PlainsAnimals.Buffalo.new(), PlainsAnimals.Bull.new(), PlainsAnimals.NightBull.new(),
		PlainsRiders.Drover.new(), PlainsRiders.Roper.new(),
		PlainsBulls.HerdBull.new(), pale_bull,
	]
	# The Pale Bull is spawned by spawn_nemesis(); this is what the framework
	# falls back on when the field has no room for it at that moment.
	nemesis = {"kind": "plains_palebull", "tier_hp": 0.35, "tier_damage": 0.0, "tier_speed": 0.0, "jackpot": 400.0}

	PlainsArt.register()


# A Strider snakes from side to side of its line as it runs.
static func _strider_think(e: EnemySystem.Enemy, dt: float, _ctx: BiomeContext) -> void:
	e.mon_phase += dt * TAU / 3.0
	var sideways := cos(e.mon_phase + float(e.get_instance_id() % 7)) * 8.0 * TAU / 3.0
	e.x += cos(e.heading) * sideways * dt
	e.z -= sin(e.heading) * sideways * dt


# A Stockade Rig drops its tailgate at two thirds and at one third of its
# health: eight buffalo come out of the back and run at the car.
func _stockade_think(e: EnemySystem.Enemy, _dt: float, ctx: BiomeContext) -> void:
	var dropped: int = e.data if e.data is int else 0
	if dropped >= 2 or e.hp > e.max_hp * (0.66 if dropped == 0 else 0.33):
		return
	e.data = dropped + 1
	var bx := e.x - sin(e.heading) * 16.0
	var bz := e.z - cos(e.heading) * 16.0
	var herd := herds.add_herd(ctx, bx, bz, TAILGATE_ANIMALS, e.heading + PI, PlainsHerds.GRAZE, {"tag": "tailgate", "bulls": 0.25})
	herds.spook_toward(herd, atan2(ctx.car.x - bx, ctx.car.z - bz), ctx)
	ctx.dust(bx, bz, 4.0, 10, 3.0)
	ctx.audio.thud(0.9 * ctx.loudness(e.x, e.z))


func enter(ctx: BiomeContext) -> void:
	herds.begin_round(ctx)
	herds.on_gore = _on_gore
	field_scale = 1.0
	_stage = -1
	_crossing = null
	_drive_at = -1000.0
	_site_timer = 0.0
	_next_crossing = CROSSING_FIRST
	while _next_crossing < ctx.time:
		_next_crossing += CROSSING_EVERY
	_lay_sites(ctx)


func exit(ctx: BiomeContext) -> void:
	# What is awake is left to run; the sites are this biome's.
	for site in _sites:
		if site.herd != null:
			herds.remove_herd(site.herd, ctx)
	_sites.clear()
	field_scale = 1.0
	herds.real_limit = PlainsHerds.REAL_MAX
	herds.reach_scale = 1.0


func update(dt: float, ctx: BiomeContext) -> void:
	scenery.update(dt, ctx)

	var stage := 0
	if ctx.time >= RESTLESS_FROM:
		stage = 3
	elif ctx.time >= BED_FROM:
		stage = 2
	elif ctx.time >= HERDS_FROM:
		stage = 1
	if stage != _stage:
		_stage = stage
		herds.reach_scale = 2.0 if stage == 3 else 1.0
		for site in _sites:
			if site.herd != null and not site.herd.removed:
				herds.settle(site.herd, PlainsHerds.BED if stage == 2 else PlainsHerds.GRAZE)

	_site_timer -= dt
	if _site_timer <= 0.0:
		_site_timer = 0.5
		_update_sites(ctx)
		_update_drive(ctx)

	if ctx.time >= _next_crossing - CROSSING_WARNING and _crossing == null:
		_announce_crossing(ctx)
	if _crossing != null and ctx.time >= _next_crossing:
		_release_crossing(ctx)

	# While a Pale Bull lives the field thins and the herds give up room.
	var bulls := pale_bull.alive_count(ctx)
	field_scale = NEMESIS_FIELD if bulls > 0 else 1.0
	herds.real_limit = NEMESIS_REAL_LIMIT if bulls > 0 else PlainsHerds.REAL_MAX

	# A plough on the nose parts the animals pressing on the car.
	herds.press_ease = 1.0
	if ctx.stats.ram_immune:
		herds.press_ease = 0.2
	elif ctx.stats.ram_front_armor >= Upgrades.RAM_FRONT_ARMOR[4]:
		herds.press_ease = 0.5
	elif ctx.stats.ram_front_armor > 0.0:
		herds.press_ease = 0.7

	# Hooves.
	_thunder = SimMath.damp(_thunder, herds.thunder, 5.0, dt)
	ctx.audio.hooves(dt, _thunder)


# --- the herds' sites --------------------------------------------------------

func _lay_sites(ctx: BiomeContext) -> void:
	_sites.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Route.run_seed, "plains_herds", roundi(Route.round_origin().x)])
	var west := Route.biome_along(index())
	var here := Route.path_locate(ctx.car.x, ctx.car.z).x
	var along := maxf(west, here) + FIRST_SITE
	var east_x := Route.biome_x(index() + 1)
	var first := true
	while true:
		var on := Route.path_at(along)
		if on.x > east_x - 300.0 or _sites.size() >= 40:
			break
		var site := Site.new()
		site.along = along
		site.heading = on.z
		site.size = rng.randf()
		site.roll = rng.randf()
		site.first = first
		# To the right of the path facing along it is (cos h, -sin h).
		var across := 30.0 if first else (rng.randf_range(-18.0, 18.0) if rng.randf() < 0.4 else rng.randf_range(45.0, SITE_REACH) * (1.0 if rng.randf() < 0.5 else -1.0))
		for attempt in 3:
			site.x = on.x + cos(on.z) * across
			site.z = on.y - sin(on.z) * across
			if Route.rail_distance(site.x, site.z) >= SITE_RAIL_GAP and not Route.near_outpost(site.x, site.z, 80.0):
				break
			across = -across if attempt == 0 else across * 0.4
		if Route.rail_distance(site.x, site.z) >= SITE_RAIL_GAP * 0.5 and not Route.near_outpost(site.x, site.z, 60.0):
			_sites.append(site)
		first = false
		along += rng.randf_range(SITE_GAP.x, SITE_GAP.y)


func _update_sites(ctx: BiomeContext) -> void:
	var car := ctx.car
	var here := Route.path_locate(car.x, car.z).x
	var awake := 0
	for site in _sites:
		if site.herd != null:
			if site.herd.removed:
				site.herd = null
				site.done = true
				continue
			# Left well behind and out of sight, it is put away.
			var away := ctx.distance_to_car(site.herd.x, site.herd.z)
			if away > SITE_SLEEP + site.herd.half_w and not ctx.in_view(site.herd.x, site.herd.z, site.herd.half_w + 30.0):
				herds.remove_herd(site.herd, ctx)
				site.herd = null
				site.done = here > site.along
				continue
			awake += 1
	if awake >= SITES_AWAKE:
		return
	for site in _sites:
		if site.herd != null or site.done:
			continue
		if ctx.distance_to_car(site.x, site.z) > SITE_WAKE or ctx.in_view(site.x, site.z, 40.0):
			continue
		_wake(site, ctx)
		awake += 1
		if awake >= SITES_AWAKE:
			return


# Stands a site's herd up as the hour has it: grazing bands early, herds and
# walking columns from 5:00, bedded on the path after dark, restless before
# midnight.
func _wake(site: Site, ctx: BiomeContext) -> void:
	var count := 12 if site.first else roundi(lerpf(float(BAND.x), float(BAND.y), site.size))
	var state := PlainsHerds.GRAZE
	var heading := site.roll * TAU
	var x := site.x
	var z := site.z
	if ctx.time >= HERDS_FROM and not site.first:
		count = roundi(lerpf(float(HERD.x), float(HERD.y), site.size * site.size))
		if ctx.time >= BED_FROM and ctx.time < RESTLESS_FROM:
			state = PlainsHerds.BED
			if site.roll < 0.5:
				# Often on the path itself.
				var on := Route.path_at(site.along)
				x = on.x
				z = on.y
		elif ctx.time >= RESTLESS_FROM:
			heading = -PI * 0.5 # on their feet, facing west
		elif site.roll < 0.5:
			# A column walking across the path.
			state = PlainsHerds.WALK
			var side := 1.0 if site.roll < 0.25 else -1.0
			heading = site.heading + PI * 0.5 * side + (site.size - 0.5) * 0.5
			var on := Route.path_at(site.along)
			x = on.x - sin(heading) * 70.0
			z = on.y - cos(heading) * 70.0
	site.herd = herds.add_herd(ctx, x, z, count, heading, state, {"tag": "site"})


# --- the Drive ---------------------------------------------------------------

# Drovers with no herd to drive have a band brought in for them, ahead of the
# car and off to one side.
func _update_drive(ctx: BiomeContext) -> void:
	if ctx.time - _drive_at < 45.0:
		return
	var drovers := 0
	for e in ctx.enemies.active:
		if (e.spec as EnemySystem.EnemySpec).id == "plains_drover":
			drovers += 1
	if drovers < 2 or herds.nearest_herd(ctx.car.x, ctx.car.z, DRIVE_REACH, true) != null:
		return
	var side := 1.0 if randf() < 0.5 else -1.0
	var p := ctx.point_ahead(150.0, 70.0 * side)
	if ctx.in_view(p.x, p.y, 30.0) or Route.near_outpost(p.x, p.y, 60.0):
		return
	_drive_at = ctx.time
	herds.add_herd(ctx, p.x, p.y, DRIVE_BAND, randf() * TAU, PlainsHerds.GRAZE, {"tag": "drive"})


# --- the Crossing ------------------------------------------------------------

func _announce_crossing(ctx: BiomeContext) -> void:
	var car := ctx.car
	var at := Route.path_point_ahead(car.x, car.z, CROSSING_AHEAD)
	var along := Route.path_locate(at.x, at.y).x
	var path_heading := Route.path_at(along).z
	var side := 1.0 if randf() < 0.5 else -1.0
	_crossing_at = Vector3(at.x, at.y, path_heading + side * PI * 0.5 + randf_range(-0.43, 0.43))
	_crossing = ctx.warn_of_place("crossing", CROSSING_WARNING, at.x, at.y, true)
	ctx.audio.monster_rumble(0.8)


func _release_crossing(ctx: BiomeContext) -> void:
	_crossing = null
	_next_crossing += CROSSING_EVERY
	var heading := _crossing_at.z
	var count := randi_range(GREAT_HERD.x, GREAT_HERD.y)
	var herd := herds.add_herd(ctx, _crossing_at.x, _crossing_at.y, count, heading, PlainsHerds.RIVER, {"committed": true, "tag": "crossing"})
	# Its head is short of the path, and the rest of it strung out behind.
	herd.x -= sin(heading) * (CROSSING_LEAD + herd.front)
	herd.z -= cos(heading) * (CROSSING_LEAD + herd.front)
	herd.speed = PlainsHerds.RUN_SPEED
	if ctx.time >= CROSSING_DROVERS_FROM:
		# Four drovers ride its flanks.
		for k in 4:
			var flank := (1.0 if k % 2 == 0 else -1.0) * (herd.half_w + 9.0)
			var back := herd.front - 20.0 - 30.0 * float(k / 2)
			var e := ctx.spawn("plains_drover", herd.x + cos(heading) * flank + sin(heading) * back, herd.z - sin(heading) * flank + cos(heading) * back, heading)
			if e != null:
				PlainsRiders.Drover.ride_with(e, herd)


# --- notices -----------------------------------------------------------------

func on_player_hit(e: EnemySystem.Enemy, _damage: float, closing_speed: float, ctx: BiomeContext) -> void:
	var driver: BiomeCreature = (e.spec as EnemySystem.EnemySpec).driver
	if driver == null or driver.get("is_herd_animal") != true:
		return
	# Ram Plow parts the herd a little; the Juggernaut nearly drives through.
	var keep := PlainsHerds.HEAD_ON_KEEP
	if ctx.stats.ram_immune:
		keep = 0.9
		e.seize_timer = maxf(e.seize_timer, 1.2) # its shockwave staggers the animal
	elif ctx.stats.ram_front_armor >= Upgrades.RAM_FRONT_ARMOR[4]:
		keep = 0.8
	elif ctx.stats.ram_front_armor > 0.0:
		keep = 0.7
	herds.car_hit(e, closing_speed, keep, ctx)
	ctx.audio.bellow(0.5)


func on_blast(x: float, z: float, _radius: float, _damage: float, ctx: BiomeContext) -> void:
	herds.blast_at(x, z, ctx)


func _on_gore(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	ctx.audio.bellow(0.8)
	ctx.dust(e.x, e.z, 2.0, 4, 2.5)


# --- the nemesis -------------------------------------------------------------

# The Pale Bull comes out of the dark ahead with the Night Herd behind it.
# Every copy is the same creature; its tier is what makes it harder.
func spawn_nemesis(tier: int, ctx: BiomeContext) -> Variant:
	var side := 1.0 if tier % 2 == 1 else -1.0
	var at := ctx.point_ahead(150.0, 40.0 * side)
	var e := ctx.spawn("plains_palebull", at.x, at.y, NAN, {"hp_scale": DevTuning.enemy_health_scale * PlainsBulls.PaleBull.tier_health(tier), "keep": true})
	if e == null:
		return null
	ctx.warn_of_place("palebull", BiomeDirector.NEMESIS_WARNING, at.x, at.y, true)
	ctx.audio.bellow(1.0)
	if ctx.once("plains_pale_bull"):
		ctx.banner("THE PALE BULL")
	_raise_night_herd(at.x - sin(e.heading) * 40.0, at.y - cos(e.heading) * 40.0, e.heading, ctx)
	return e


func nemesis_point(tier: int, ctx: BiomeContext) -> Vector2:
	return ctx.point_ahead(150.0, 40.0 * (1.0 if tier % 2 == 1 else -1.0))


# There is only ever one Night Herd: a new copy of the bull brings it back up
# to strength where it stands, or raises it if it is gone.
func _raise_night_herd(x: float, z: float, heading: float, ctx: BiomeContext) -> void:
	var night := night_herd()
	if night != null:
		if night.alive >= NIGHT_HERD / 2 or ctx.in_view(night.x, night.z, night.half_w + 20.0):
			return
		herds.remove_herd(night, ctx)
	herds.add_herd(ctx, x, z, NIGHT_HERD, heading, PlainsHerds.GRAZE, {"kind": PlainsHerds.NIGHT, "no_scrap": true, "tag": "night", "abreast": 15, "crescent": 0.012})


# The Pale Bull has called. The Night Herd forms up ahead of the car, if it
# can do so unseen, and comes at it deaf to smoke for a while; every other
# herd within earshot comes too.
func _on_call(bull: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var car := ctx.car
	ctx.ring(bull.x, bull.z, 30.0)
	var night := night_herd()
	if night != null and night.state < PlainsHerds.ALERT:
		if not ctx.in_view(night.x, night.z, night.half_w + 12.0):
			for reach: float in [70.0, 90.0, 110.0, 130.0]:
				var p := ctx.point_ahead(reach, 0.0)
				if not ctx.in_view(p.x, p.y, night.half_w + 6.0):
					herds.move_herd(night, p.x, p.y, ctx)
					break
		night.smoke_proof = ctx.time + NIGHT_DEAF_SECONDS + PlainsHerds.ALERT_SECONDS
		herds.spook_toward(night, atan2(car.x - night.x, car.z - night.z), ctx)
	for h in herds.herds:
		if h != night and not h.removed and absf(h.x - bull.x) < CALL_HERDS_REACH and absf(h.z - bull.z) < CALL_HERDS_REACH:
			herds.spook_toward(h, atan2(car.x - h.x, car.z - h.z), ctx)


func night_herd() -> PlainsHerds.Herd:
	for h in herds.herds:
		if h.night and not h.removed:
			return h
	return null


# --- for tools/verify_biome.gd -------------------------------------------------

# Failures, if any.
# For tools/bench.gd (stage=herd): keeps a stampede of 60 coming at the car, so
# the frame is timed with a herd on screen. Called once a second.
func bench_stage(stage: String, ctx: BiomeContext) -> void:
	if stage != "herd":
		return
	var near := herds.nearest_herd(ctx.car.x, ctx.car.z, 110.0, false)
	if near != null and near.alive >= 20:
		return
	var p := ctx.point_ahead(80.0, 0.0)
	herds.add_herd(ctx, p.x, p.y, 60, atan2(ctx.car.x - p.x, ctx.car.z - p.y), PlainsHerds.STAMPEDE, {"bulls": 4, "tag": "bench"})


func verify_report() -> PackedStringArray:
	var failures: PackedStringArray = []
	if _sites.size() < 12:
		failures.append("only %d herd sites were laid along the path" % _sites.size())
	if herds.host == null or not herds.host._built:
		failures.append("the herds were never built")
	return failures
