class_name BiomeDesert
extends Biome

# The Desert: every run's first round. Brief: design/biomes/desert.md.
#
# It is the old game refitted from circling one spot to a drive east: every
# stock raider, specialist and monster with its own numbers, on a field cut
# to the phone's budget. What it adds is in scripts/biomes/desert/:
#
#   desert_ground.gd   the four stretches, path poles and gates, roadblocks,
#                      scrap breadcrumbs and the railhead
#   desert_devils.gd   dust devils, the hazard the car arms with its smoke
#   desert_dawn.gd     False Dawn, the nemesis
#
# It is also the reference biome: a biome that declares no sheet plays this
# one on its own baseline (Biomes._declare).


# --- Raiders, hazards and the nemesis ---

# Each thing the Desert brings has a debut of its own, spread over the 20
# minutes a round takes to drive.
const DEVILS_FROM := 150.0
const SCARABS_FROM := 540.0
const CAMELS_FROM := 630.0
const WORMS_FROM := 720.0
const ELDER_FROM := 840.0
# The hush before midnight: nothing is announced, so the nemesis has a quiet
# stage. An event due in it is dropped, not put off.
const HUSH_FROM := 1710.0
# A kill pays this share of its kind's scrap, by the second: little at the
# gate, where the path's own scrap and gates do the levelling, and more as
# the raiders toughen. No flat rate reached the brief's levels at both
# minute 5 and minute 20.
const SCRAP_PACE := [[0.0, 0.12], [600.0, 0.21], [900.0, 0.32]]

# One row a minute, as the brief gives it: [field, roster]. `field` here is
# raiders only. raiders() adds the specialists due that minute, because the
# spawner counts everything alive against a row.
const SHEET := [
	[3, [["bike", 1.0]]],
	[9, [["bike", 4.0], ["buggy", 1.0]]],
	[16, [["bike", 3.0], ["buggy", 2.0], ["bomber", 0.6]]],
	[22, [["bike", 2.0], ["buggy", 3.0], ["bomber", 0.7]]],
	[26, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0]]],
	[24, [["buggy", 3.0], ["truck", 2.0], ["bomber", 0.6]]],
	[34, [["bike", 5.0], ["buggy", 1.0], ["bomber", 0.8]]],
	[38, [["bike", 3.0], ["interceptor", 2.0], ["bomber", 0.6]]],
	[44, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
	[38, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
	[50, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.0]]],
	[54, [["bike", 3.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
	[40, [["bike", 3.0], ["buggy", 2.0], ["bomber", 0.7]]],
	[46, [["bike", 3.0], ["interceptor", 2.0], ["bomber", 0.7]]],
	[52, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["bomber", 0.8]]],
	[46, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
	[58, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
	[62, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 0.8]]],
	[58, [["buggy", 3.0], ["truck", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
	[64, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
	[60, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 1.0]]],
	[64, [["bike", 4.0], ["interceptor", 3.0], ["bomber", 0.8]]],
	[58, [["buggy", 2.0], ["truck", 3.0], ["interceptor", 2.0]]],
	[66, [["bike", 5.0], ["buggy", 2.0], ["bomber", 1.2]]],
	[62, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 3.0], ["bomber", 0.8]]],
	[66, [["bike", 3.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 3.0]]],
	[60, [["truck", 3.0], ["interceptor", 3.0], ["bomber", 1.0]]],
	[66, [["bike", 5.0], ["interceptor", 2.0], ["bomber", 1.2]]],
	[56, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
	[40, [["bike", 3.0], ["interceptor", 2.0]]],
	[50, [["bike", 4.0], ["interceptor", 3.0], ["bomber", 1.0]]],
	[58, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 3.0], ["bomber", 0.8]]],
	[62, [["bike", 5.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 1.2]]],
	[54, [["truck", 3.0], ["interceptor", 3.0], ["bomber", 1.0]]],
]

var _ground := DesertGround.new()
var _dawn := DesertDawn.new()
var _devils := DesertDevils.new()
var _hush_checked := 0.0


func scrap_pace(time_s: float) -> float:
	var last: Array = SCRAP_PACE[SCRAP_PACE.size() - 1]
	for i in range(1, SCRAP_PACE.size()):
		var a: Array = SCRAP_PACE[i - 1]
		var b: Array = SCRAP_PACE[i]
		if time_s < float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (time_s - float(a[0])) / (float(b[0]) - float(a[0]))) / float(last[1])
	return 1.0


func raiders() -> void:
	# The specialists, rationed apart from the field. Sandworms are under the
	# sand and are not in the field's count. Dev Mode sets the War Drummer's
	# and Bike Carrier's head-counts and respawn times.
	quotas = [
		{"kind": "firebike", "from": 150.0, "count": [2, 6], "full_at": 720.0, "respawn": 6.0},
		{"kind": "drummer", "from": 210.0, "count": [1, 2], "full_at": 840.0, "respawn": 20.0, "warn": "drummer"},
		{"kind": "carrier", "from": 330.0, "count": [1, 2], "full_at": 720.0, "respawn": 26.0, "warn": "carrier"},
		{"kind": "camel", "from": CAMELS_FROM, "count": [1, 4], "full_at": 1440.0, "respawn": 18.0, "warn": "herd"},
		{"kind": "worm", "from": WORMS_FROM, "count": [1, 3], "full_at": 1560.0, "respawn": 24.0, "warn": "worm", "warn_always": true},
	]

	waves = []
	for minute in SHEET.size():
		waves.append([float(SHEET[minute][0]) + _specialists_at(float(minute) * 60.0), SHEET[minute][1]])
	waves_loop = 4

	events = [
		# A war party every 70 s, from one side of the car's bows. Every third
		# is a Fire Party of molotov bikes, and another third, from 7:00, a
		# Pursuit Pack of interceptors that comes up from astern.
		{"id": "war_party", "first": 70.0, "every": "war_party_interval", "warn": 4.0, "packs": [
			{"icon": "party", "kind": "bike", "size": [4, 14], "grow": 60.0, "spread": 0.22, "approach": "across"},
			{"icon": "pursuit", "kind": "interceptor", "from": 420.0, "size": [3, 6], "grow": 180.0, "grow_from": 420.0, "spread": 0.22, "approach": "behind"},
			{"icon": "fire", "kind": "firebike", "from": 150.0, "size": [3, 6], "grow": 240.0, "grow_from": 150.0, "spread": 0.22, "approach": "across"},
		]},
		# A boss every 180 s from 5:00, head-on down the path: War Rigs at 5,
		# 8 and 11, then the Elder Worm at 14:00 and turn about after that.
		# 3:00 is left free: it is when the car reaches the railhead.
		{"id": "boss", "first": 300.0, "every": "boss_interval", "warn": 6.0, "packs": [
			{"icon": "boss", "kind": "rig", "big": true, "approach": "path", "distance": 150.0},
			{"icon": "elder", "kind": "elderworm", "from": ELDER_FROM, "big": true},
		]},
		# A Scrap Hauler to chase, on the path ahead, unless one is still about.
		{"id": "hoarder", "first": 90.0, "every": "hoarder_interval", "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": "hoarder", "only_one": true, "approach": "path", "distance": 92.0},
		]},
		# A scarab swarm across the car's bows: 12 beetles, one more every
		# 45 s, up to 20. They are harmless and pay scrap, so they come first
		# of the monsters and say that the ground is alive.
		{"id": "swarm", "first": SCARABS_FROM, "every": "swarm_interval", "warn": 3.5, "packs": [
			{
				"icon": "swarm", "kind": "scarab", "size": [12, 20], "grow": 45.0, "grow_from": SCARABS_FROM,
				"approach": "across", "column": true, "distance": 95.0,
			},
		]},
	]

	# The Desert is what the others are measured against. What a kill pays
	# is what sets the levelling, not the size of the field: the census bot
	# kills a wave as fast as it is refilled. See scrap_pace().
	baseline = {"hp": 1.0, "damage": 1.0, "speed": 1.0, "count": 1.0, "scrap": float(SCRAP_PACE[SCRAP_PACE.size() - 1][1])}
	full_scrap_kinds = ["hoarder"] # a Hauler's jackpot is still a jackpot

	# The slow kinds are put where the car is going and met; the fast ones
	# hunt from wherever their wave comes.
	spawn_roles = {"truck": "path", "drummer": "ahead", "carrier": "ahead", "camel": "ahead"}
	pod_cap = 6
	hauler_flee_cone = deg_to_rad(35.0)

	hazards = [_devils]
	creatures = [_dawn]
	nemesis = {"kind": DesertDawn.KIND, "jackpot": 0.0}


# How many specialists the quotas keep on the field at a time of the round.
func _specialists_at(time_s: float) -> float:
	var heads := 0.0
	for quota: Dictionary in quotas:
		if quota["kind"] == "worm" or time_s < float(quota["from"]):
			continue
		var grown := clampf((time_s - float(quota["from"])) / maxf(1.0, float(quota["full_at"]) - float(quota["from"])), 0.0, 1.0)
		heads += floorf(lerpf(float(quota["count"][0]), float(quota["count"][1]), grown) + 0.001)
	return heads


func enter(ctx: BiomeContext) -> void:
	_hush_checked = 0.0
	_ground.enter(ctx)


func update(dt: float, ctx: BiomeContext) -> void:
	_ground.update(dt, ctx)
	# The hush: every event that falls due before midnight is passed over.
	if ctx.time >= HUSH_FROM and ctx.time < MIDNIGHT:
		_hush_checked -= dt
		if _hush_checked <= 0.0:
			_hush_checked = 0.5
			for i in events.size():
				ctx.spawner._skip_event(i, MIDNIGHT + float(events[i].get("warn", 4.0)))


func exit(ctx: BiomeContext) -> void:
	_ground.exit(ctx)


func spawn_nemesis(tier: int, ctx: BiomeContext) -> Variant:
	return _dawn.arrive(tier, ctx)


# Tyre smoke is what a dust devil charges on.
func on_smoke(x: float, z: float, _compound: int, _puffs: int, ctx: BiomeContext) -> void:
	_devils.note_smoke(x, z, ctx.time)


# --- Scenery, obstacles and roads ---

func _init() -> void:
	id = "desert"
	title = "Desert"
	underground = false

	path_half_width = 4.5
	path_wander = 0.5
	# The railhead: an empty depot the path passes about 4.5 km down it, where
	# the track begins. Four hoard depots follow, worth less each than the old
	# game's, because here they are certain finds on a known route.
	junction_metres = 4000.0
	depot_spacing = 4700.0
	depots_certain = true
	# No train until the car has taken a hoard: taking their scrap is what
	# brings it. None runs back as far as the railhead.
	train_waits_for_hoard = true
	train_first_seconds = Vector2(20.0, 20.0)
	train_every = Vector2(75.0, 110.0)

	features = _ground.features()


func path_offset_at(into_x: float) -> float:
	return DesertGround.path_offset_at(into_x)


func depot_hoard_levels(nth: int) -> float:
	return minf(3.0, 1.5 + 0.5 * float(nth))


func decor_meshes() -> Dictionary:
	return DesertGround.decor_meshes()


func lay_out_chunk(layout: ChunkLayout) -> void:
	_ground.lay_out_chunk(layout)


func place_feature(layout: ChunkLayout, row: Dictionary, count: int, x: float, z: float, heading: float) -> void:
	_ground.place_feature(layout, row, count, x, z, heading)
