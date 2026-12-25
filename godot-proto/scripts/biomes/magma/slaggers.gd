class_name Slaggers
extends BiomeHazard

# The raiders of the Magma: what they are, when they come, and the one habit
# each has that its base kind does not. The Slaggers are foundry crews who
# stayed when the company left. They misjudge the lava: they take the
# straight line to the car even through a lake (the native driving cannot see
# lava), so a drift round a bay is a weapon. LavaTide does what lava does to
# them, by the weights given here.
#
# As a hazard this draws and runs what the habits leave behind: red-hot
# wrecks, the ring of slag round a Blast Kiln, coated raiders in lava.

const P := "magma_"
const CINDER_BIKE := P + "cinder_bike"
const CLINKER := P + "clinker"
const HAULER := P + "slag_hauler"
const RUNNER := P + "kiln_runner"
const SLINGER := P + "slag_slinger"
const KILN := P + "blast_kiln"
const INGOT := P + "ingot_runner"
const BELLOWS := P + "bellows_rig"
const CRUCIBLE := P + "crucible"
const CARRIER := P + "crucible_carrier"
const FOUNDRY := P + "foundry_rig"
const CINDERBACK := P + "cinderback"
const EEL := P + "eel"
const OLD_EEL := P + "old_eel"
const SKITTER := P + "ash_skitter"

const PLATE := Color(0.17, 0.165, 0.18)
const PLATE_LIGHT := Color(0.3, 0.29, 0.31)
const SEAM := Color(1.0, 0.42, 0.08)
const WHITE_HOT := Color(1.0, 0.86, 0.56)
const APRON := Color(0.62, 0.5, 0.36)
const MASK := Color(0.35, 0.75, 1.0)
const GOLD := Color(1.0, 0.78, 0.22)

const SLING_RADIUS := 2.6
const SLING_SECONDS := 7.0
const SPIT_RADIUS := 2.8
const EEL_REACH := 12.0 # metres from where it means to strike that an eel will look for lava
const NEEDS_LAVA := 60.0
const HOT_WRECK_SECONDS := 4.0
const HOT_WRECK_RADIUS := 2.2

# [field, roster]: head-counts of field raiders, a row a minute. sheet() adds
# the specialists due that minute, because the spawner counts all that is
# alive against a row.
const SHEET := [
	[4, [[CINDER_BIKE, 1.0]]],
	[12, [[CINDER_BIKE, 4.0], [CLINKER, 1.0]]],
	[20, [[CINDER_BIKE, 3.0], [CLINKER, 2.0], [KILN, 0.6]]],
	[28, [[CINDER_BIKE, 2.0], [CLINKER, 3.0], [KILN, 0.7]]],
	[36, [[CINDER_BIKE, 4.0], [CLINKER, 2.0], [HAULER, 1.0], [KILN, 0.7]]],
	[32, [[CLINKER, 3.0], [HAULER, 2.0], [KILN, 0.7]]],
	[42, [[CINDER_BIKE, 5.0], [CLINKER, 1.0], [KILN, 0.9]]],
	[48, [[CINDER_BIKE, 3.0], [RUNNER, 2.0], [KILN, 0.7]]],
	[54, [[CINDER_BIKE, 3.0], [CLINKER, 2.0], [RUNNER, 1.0], [KILN, 0.7]]],
	[46, [[CLINKER, 2.0], [HAULER, 2.0], [RUNNER, 2.0]]],
	[56, [[CINDER_BIKE, 5.0], [CLINKER, 2.0], [KILN, 1.0]]],
	[62, [[CINDER_BIKE, 3.0], [CLINKER, 2.0], [HAULER, 1.0], [RUNNER, 1.0]]],
	[48, [[CINDER_BIKE, 3.0], [CLINKER, 2.0], [KILN, 0.7]]],
	[54, [[CINDER_BIKE, 3.0], [RUNNER, 2.0], [KILN, 0.7]]],
	[60, [[CINDER_BIKE, 4.0], [CLINKER, 2.0], [HAULER, 1.0], [KILN, 0.8]]],
	[54, [[CLINKER, 2.0], [HAULER, 2.0], [RUNNER, 2.0]]],
	[64, [[CINDER_BIKE, 5.0], [CLINKER, 2.0], [KILN, 1.0]]],
	[68, [[CINDER_BIKE, 3.0], [CLINKER, 2.0], [RUNNER, 2.0], [KILN, 0.8]]],
	[60, [[CLINKER, 3.0], [HAULER, 2.0], [RUNNER, 1.0], [KILN, 0.7]]],
	[68, [[CINDER_BIKE, 4.0], [CLINKER, 2.0], [HAULER, 1.0], [RUNNER, 1.0]]],
	[62, [[CINDER_BIKE, 3.0], [HAULER, 2.0], [RUNNER, 2.0]]],
	[68, [[CINDER_BIKE, 4.0], [CLINKER, 2.0], [HAULER, 2.0], [KILN, 1.0]]],
	[60, [[CLINKER, 2.0], [HAULER, 3.0], [RUNNER, 2.0]]],
	[68, [[CINDER_BIKE, 3.0], [CLINKER, 2.0], [HAULER, 2.0], [RUNNER, 1.0]]],
	[62, [[CINDER_BIKE, 3.0], [HAULER, 2.0], [RUNNER, 2.0], [KILN, 0.8]]],
	[68, [[CINDER_BIKE, 4.0], [CLINKER, 2.0], [HAULER, 2.0], [KILN, 1.0]]],
	[62, [[CLINKER, 2.0], [HAULER, 3.0], [RUNNER, 2.0]]],
	[54, [[CLINKER, 2.0], [HAULER, 3.0], [RUNNER, 2.0]]],
	[62, [[CINDER_BIKE, 3.0], [HAULER, 3.0], [RUNNER, 2.0]]],
	[68, [[CINDER_BIKE, 2.0], [HAULER, 3.0], [RUNNER, 2.0], [KILN, 1.0]]],
]
const LATE_SHARE := 0.8 # rows 26 to 29 again after midnight, thinned to leave room for Motherlode

var tide: LavaTide
var _kilns := {} # live Blast Kilns -> where each was last seen
var _hot: Array[Vector3] = [] # red-hot wrecks: (x, z, seconds left)
var _tick := 0.0
var _refused := 0
var _near: Array[EnemySystem.Enemy] = []


# --- what they are ---

func quotas(skimmer: String) -> Array:
	return [
		{"kind": SLINGER, "from": 150.0, "count": [2, 5], "full_at": 720.0, "respawn": 5.0},
		{"kind": BELLOWS, "from": 210.0, "count": [1, 2], "full_at": 720.0, "respawn": 18.0, "warn": "drummer"},
		{"kind": CARRIER, "from": 330.0, "count": [1, 2], "full_at": 660.0, "respawn": 24.0, "warn": "carrier"},
		{"kind": skimmer, "from": 540.0, "count": [1, 5], "full_at": 1620.0, "respawn": 14.0, "warn": "skimmer"},
		{"kind": CINDERBACK, "from": 720.0, "count": [1, 3], "full_at": 1080.0, "respawn": 16.0, "warn": "herd"},
		{"kind": EEL, "from": 740.0, "count": [1, 3], "full_at": 1200.0, "respawn": 22.0, "warn": "worm", "warn_always": true},
	]


static func events() -> Array:
	return [
		{"id": "ingot_runner", "first": 105.0, "every": "hoarder_interval", "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": INGOT, "only_one": true, "approach": "ahead", "distance": 92.0},
		]},
		# A Cinder Party; every third is a Slag Party from 2:30, and another
		# third a Runner Pack from 7:00.
		{"id": "war_party", "first": 65.0, "every": "war_party_interval", "warn": 4.0, "packs": [
			{"icon": "party", "kind": CINDER_BIKE, "size": [4, 16], "grow": 35.0, "spread": 0.22, "approach": "across"},
			{"icon": "fire", "kind": SLINGER, "from": 150.0, "size": [3, 6], "grow": 240.0, "grow_from": 150.0, "spread": 0.22, "approach": "across"},
			{"icon": "pursuit", "kind": RUNNER, "from": 420.0, "size": [3, 6], "grow": 180.0, "grow_from": 420.0, "spread": 0.22, "approach": "behind"},
		]},
		{"id": "boss", "first": 180.0, "every": "boss_interval", "warn": 6.0, "packs": [
			{"icon": "boss", "kind": FOUNDRY, "big": true},
			{"icon": "elder", "kind": OLD_EEL, "from": 840.0, "big": true},
		]},
		{"id": "swarm", "first": 765.0, "every": "swarm_interval", "warn": 3.5, "packs": [
			{
				"icon": "swarm", "kind": SKITTER, "size": [12, 20], "grow": 45.0, "grow_from": 765.0,
				"approach": "across", "column": true, "distance": 95.0,
			},
		]},
	]


static func sheet(specials: Array) -> Array:
	var out := []
	for minute in SHEET.size():
		out.append([float(SHEET[minute][0]) + _specials_at(specials, float(minute) * 60.0), SHEET[minute][1]])
	for minute in range(26, 30):
		out.append([float(SHEET[minute][0]) * LATE_SHARE + _specials_at(specials, 1800.0), SHEET[minute][1]])
	return out


# How many specialists the quotas keep up at a time, but for the eels, which
# are under the lava and not in the field's count.
static func _specials_at(specials: Array, time_s: float) -> float:
	var heads := 0.0
	for quota: Dictionary in specials:
		if quota["kind"] == EEL or time_s < float(quota["from"]):
			continue
		var grown := clampf((time_s - float(quota["from"])) / maxf(1.0, float(quota["full_at"]) - float(quota["from"])), 0.0, 1.0)
		heads += floorf(lerpf(float(quota["count"][0]), float(quota["count"][1]), grown) + 0.001)
	return heads


func variants() -> Array:
	# Black plate with orange-hot seams, over every stock body.
	var black := {
		Palette.RAIDER_RED: PLATE, Palette.RUST: PLATE, Palette.RUST_DARK: Color(0.1, 0.1, 0.11), Palette.RAIDER_YELLOW: SEAM,
		SpecialRaiders.BOMBER_ORANGE: PLATE, SpecialRaiders.BOMBER_STRIPE: SEAM, SpecialRaiders.DRUMMER_CRIMSON: Color(0.42, 0.13, 0.08),
		SpecialRaiders.CARRIER_TEAL: Color(0.38, 0.32, 0.3), SpecialRaiders.CARRIER_DARK: PLATE,
	}
	var seam := BiomeProps._self_lit(SEAM, 0.9)
	var white := BiomeProps._self_lit(WHITE_HOT, 1.0)
	return [
		{
			"id": CINDER_BIKE, "of": "bike", "name": "Cinder Bikes", "speed": 1.083, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.12, 0.12, 1.7), Vector3(0.0, 0.62, 0.0), seam)
				kit.box(Vector3(0.1, 0.1, 1.5), Vector3(0.34, 0.95, 0.1), PLATE_LIGHT),
			"glows": [[Vector3(0.0, 0.35, -0.9), SEAM, 0.5]],
		},
		{
			"id": CLINKER, "of": "buggy", "name": "Clinkers", "hp": 1.308, "front_armor": 1.333, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(1.9, 0.5, 1.0), Vector3(0.0, 1.0, 1.35), PLATE, Vector3(-0.25, 0.0, 0.0))
				kit.box(Vector3(1.7, 0.4, 1.3), Vector3(0.0, 1.45, -0.7), PLATE_LIGHT, Vector3(0.12, 0.0, 0.06))
				kit.box(Vector3(1.75, 0.1, 0.12), Vector3(0.0, 1.2, 0.75), seam)
				kit.box(Vector3(0.1, 0.12, 2.6), Vector3(0.88, 0.85, 0.0), seam)
				kit.box(Vector3(0.1, 0.12, 2.6), Vector3(-0.88, 0.85, 0.0), seam),
			"glows": [[Vector3(0.0, 1.3, -0.2), SEAM, 0.9]],
		},
		{
			"id": HAULER, "of": "truck", "name": "Slag Haulers", "hp": 1.364, "speed": 0.902, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.cylinder(2.3, 1.7, 1.3, 10, Vector3(0.0, 2.2, -1.2), PLATE_LIGHT)
				kit.cylinder(1.95, 1.95, 0.2, 10, Vector3(0.0, 2.86, -1.2), white)
				kit.box(Vector3(2.5, 0.12, 0.12), Vector3(0.0, 1.1, 2.6), seam)
				kit.box(Vector3(0.5, 1.0, 4.6), Vector3(1.35, 0.55, 0.0), Color(0.11, 0.11, 0.12))
				kit.box(Vector3(0.5, 1.0, 4.6), Vector3(-1.35, 0.55, 0.0), Color(0.11, 0.11, 0.12)),
			"glows": [[Vector3(0.0, 3.0, -1.2), Color(1.0, 0.6, 0.2), 2.2]],
		},
		{
			"id": RUNNER, "of": "interceptor", "name": "Kiln Runners", "speed": 1.061, "tint": Color(0.24, 0.23, 0.27),
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.24, 0.24, 0.5), Vector3(0.45, 0.6, -2.0), white)
				kit.box(Vector3(0.24, 0.24, 0.5), Vector3(-0.45, 0.6, -2.0), white)
				kit.box(Vector3(0.1, 0.08, 2.4), Vector3(0.0, 1.32, 0.0), seam),
			"glows": [[Vector3(0.45, 0.6, -2.2), WHITE_HOT, 0.8], [Vector3(-0.45, 0.6, -2.2), WHITE_HOT, 0.8]],
		},
		{
			# Its pot leaves slag: Biome.on_petrol.
			"id": SLINGER, "of": "firebike", "name": "Slag Slingers", "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.1, 0.1, 2.3), Vector3(0.4, 1.35, -0.2), PLATE_LIGHT, Vector3(-0.35, 0.0, 0.0))
				kit.cylinder(0.7, 0.45, 0.55, 8, Vector3(0.4, 1.8, 0.95), PLATE)
				kit.cylinder(0.55, 0.55, 0.1, 8, Vector3(0.4, 2.08, 0.95), white)
				kit.cylinder(0.8, 0.6, 0.7, 8, Vector3(-0.45, 0.9, -0.6), PLATE)
				kit.cylinder(0.62, 0.62, 0.1, 8, Vector3(-0.45, 1.26, -0.6), white),
			"glows": [[Vector3(0.4, 2.1, 0.95), Color(1.0, 0.6, 0.2), 0.9]],
		},
		{
			"id": KILN, "of": "bomber", "name": "Blast Kilns", "colors": black, "tint": Color(0.55, 0.5, 0.5),
			"parts": func(kit: ModelKit) -> void:
				kit.cylinder(1.9, 2.1, 1.5, 9, Vector3(0.0, 1.35, -0.3), PLATE)
				kit.cylinder(1.0, 1.9, 0.5, 9, Vector3(0.0, 2.3, -0.3), PLATE_LIGHT)
				kit.box(Vector3(0.95, 0.75, 0.2), Vector3(0.0, 1.35, 0.72), white)
				kit.cylinder(2.16, 2.16, 0.14, 9, Vector3(0.0, 1.0, -0.3), seam),
			"glows": [[Vector3(0.0, 1.4, 0.85), Color(1.0, 0.6, 0.2), 1.4]],
			"think": _think_kiln,
		},
		{
			"id": INGOT, "of": "hoarder", "name": "Ingot Runner",
			"parts": func(kit: ModelKit) -> void:
				for n in 6:
					kit.box(Vector3(0.6, 0.3, 1.0), Vector3(-0.65 + 0.65 * float(n % 3), 1.9 + 0.32 * float(n / 3), -0.9), GOLD, Vector3(0.0, 0.08 * float(n - 2), 0.0)),
			"glows": [[Vector3(0.0, 2.2, -0.9), GOLD, 1.6]],
			"think": _think_ingot,
		},
		{
			# Its beat keeps the pack from burning: LavaTide.rally_shields.
			"id": BELLOWS, "of": "drummer", "name": "Bellows Rigs", "traits": {"heal_share": 0.0}, "colors": black, "tint": Color(0.8, 0.72, 0.68),
			"parts": func(kit: ModelKit) -> void:
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0.5, 1.6, 1.8), Vector3(1.15 * side, 2.7, -0.4), APRON, Vector3(0.0, 0.0, 0.2 * side))
					kit.box(Vector3(0.56, 0.14, 1.9), Vector3(1.15 * side, 2.5, -0.4), PLATE)
					kit.box(Vector3(0.56, 0.14, 1.9), Vector3(1.15 * side, 3.0, -0.4), PLATE)
				kit.cylinder(1.1, 1.4, 1.2, 8, Vector3(0.0, 2.9, 0.6), PLATE)
				kit.cylinder(0.9, 0.9, 0.14, 8, Vector3(0.0, 3.5, 0.6), white),
			"glows": [[Vector3(0.0, 3.6, 0.6), Color(1.0, 0.6, 0.2), 2.0]],
		},
		{
			"id": CRUCIBLE, "of": "pod", "name": "Crucibles", "traits": {"hatches": CINDER_BIKE}, "colors": black,
			"glows": [[Vector3(0.0, 1.2, 0.0), SEAM, 1.3]],
		},
		{
			"id": CARRIER, "of": "carrier", "name": "Crucible Carriers", "traits": {"pod": CRUCIBLE}, "colors": black,
			"glows": [[Vector3(0.0, 2.4, -1.4), SEAM, 1.8]],
		},
		{
			"id": FOUNDRY, "of": "rig", "name": "Foundry Rig", "hp": 1.222, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.cylinder(3.6, 4.0, 3.0, 12, Vector3(0.0, 3.6, -1.2), PLATE)
				kit.box(Vector3(1.6, 1.2, 0.3), Vector3(0.0, 3.6, 0.85), white)
				kit.cylinder(1.0, 1.4, 2.0, 8, Vector3(0.0, 6.0, -1.8), PLATE_LIGHT)
				kit.cylinder(3.2, 2.2, 1.8, 12, Vector3(0.0, 3.4, -5.2), PLATE_LIGHT, Vector3(0.18, 0.0, 0.0))
				kit.cylinder(2.8, 2.8, 0.2, 12, Vector3(0.0, 4.3, -5.05), white, Vector3(0.18, 0.0, 0.0))
				kit.box(Vector3(5.0, 0.22, 0.22), Vector3(0.0, 2.3, 5.4), seam),
			"glows": [[Vector3(0.0, 4.5, -5.0), Color(1.0, 0.6, 0.2), 4.0], [Vector3(0.0, 3.6, 1.2), WHITE_HOT, 1.8]],
		},
		{
			# A spatter cone with legs. What it throws is slag: Biome.on_spit.
			"id": CINDERBACK, "of": "camel", "name": "Cinderbacks", "hp": 1.263, "speed": 0.733, "tint": Color(0.36, 0.32, 0.33),
			"parts": func(kit: ModelKit) -> void:
				kit.blob(1.5, Vector3(0.0, 2.3, -0.2), PLATE, Vector3(1.0, 0.75, 1.35), 0.3, 81, 2)
				kit.cylinder(1.0, 2.3, 1.2, 8, Vector3(0.0, 3.5, -0.4), PLATE_LIGHT)
				kit.cylinder(0.8, 0.8, 0.12, 8, Vector3(0.0, 4.12, -0.4), white)
				kit.box(Vector3(0.12, 1.1, 0.12), Vector3(0.7, 3.1, 0.35), seam, Vector3(-0.5, 0.0, 0.45))
				kit.box(Vector3(0.12, 1.1, 0.12), Vector3(-0.75, 3.0, 0.1), seam, Vector3(-0.3, 0.0, -0.5)),
			"glows": [[Vector3(0.0, 4.3, -0.4), Color(1.0, 0.6, 0.2), 1.8]],
		},
		{
			"id": EEL, "of": "worm", "name": "Magma Eels", "tint": Color(0.4, 0.3, 0.3),
			"glows": [[Vector3(0.0, 1.5, 0.0), SEAM, 3.0]],
			"traits": {"strike_point": eel_point, "furrow": _furrow.bind(1.0), "breached": _breached.bind(4, 7.0)},
		},
		{
			"id": OLD_EEL, "of": "elderworm", "name": "The Old Eel", "tint": Color(0.4, 0.3, 0.3),
			"glows": [[Vector3(0.0, 2.5, 0.0), SEAM, 6.0]],
			"traits": {"strike_point": eel_point, "furrow": _furrow.bind(2.2), "breached": _breached.bind(8, 10.0)},
		},
		{
			"id": SKITTER, "of": "scarab", "name": "Ash Skitters", "tint": Color(0.5, 0.32, 0.28),
			"glows": [[Vector3(0.0, 0.7, 0.0), SEAM, 1.1]],
			"think": _think_skitter,
		},
	]


static func weights() -> Dictionary:
	return {
		CINDER_BIKE: LavaTide.LIGHT, SLINGER: LavaTide.LIGHT,
		CLINKER: LavaTide.MEDIUM, RUNNER: LavaTide.MEDIUM, KILN: LavaTide.MEDIUM, CINDERBACK: LavaTide.MEDIUM,
		HAULER: LavaTide.HEAVY, BELLOWS: LavaTide.HEAVY, CARRIER: LavaTide.HEAVY, INGOT: LavaTide.HEAVY, FOUNDRY: LavaTide.HEAVY,
		CRUCIBLE: LavaTide.OF_THE_LAVA, EEL: LavaTide.OF_THE_LAVA, OLD_EEL: LavaTide.OF_THE_LAVA, SKITTER: LavaTide.OF_THE_LAVA,
	}


# --- where they come from ---

# What lives in the lava is put in it, or refused where there is none near the
# car. The rest are put on ground that is not open lava, with no more than
# MOST_LAVA of it on the straight line to the car; after a few refusals, on
# the Cold Road ahead of the car or behind it.
const MOST_LAVA := 25.0
const REFUSALS := 3

func place(x: float, z: float, kind: String, skimmer: String, ctx: BiomeContext) -> Variant:
	var car := ctx.car
	if kind == EEL or kind == OLD_EEL or kind == skimmer:
		var near_car := Lava.nearest_lava(car.x, car.z, NEEDS_LAVA)
		if not near_car.is_finite():
			# The Old Eel is announced and must come: it waits under the rock.
			return Vector2(x, z) if kind == OLD_EEL else null
		var spot := Lava.nearest_lava(x, z, 48.0)
		return spot if spot.is_finite() and _unseen(spot) else null
	if kind == SKITTER:
		var from := Lava.nearest_lava(x, z, 24.0)
		return from if from.is_finite() and _unseen(from) else Vector2(x, z)
	var at := Vector2(x, z)
	if Lava.is_molten(x, z):
		at = Lava.nearest_dry(x, z, 40.0)
	if at.is_finite() and _unseen(at) and Lava.lava_between(at.x, at.y, car.x, car.z) <= MOST_LAVA:
		_refused = 0
		return at
	_refused += 1
	if _refused < REFUSALS:
		return null
	_refused = 0
	var along := Route.path_locate(car.x, car.z).x
	for way: float in ([1.0, -1.0] if randf() < 0.7 else [-1.0, 1.0]):
		var on := Route.path_at(along + way * randf_range(120.0, 140.0))
		var across := SimMath.rand_signed(Lava.DECK - 2.0)
		var spot := Vector2(on.x + cos(on.z) * across, on.y - sin(on.z) * across)
		if _unseen(spot):
			return Vector3(spot.x, spot.y, on.z + (PI if way > 0.0 else 0.0))
	return null


static func _unseen(at: Vector2) -> bool:
	return not SimMath.view_active or not SimMath.in_view(at.x, at.y, EnemySystem.Spawner.VIEW_PAD)


# --- habits ---

func enter(_ctx: BiomeContext) -> void:
	_kilns.clear()
	_hot.clear()
	_refused = 0


# Where an eel may come up near a point: the nearest lava or skin within its
# reach that no frost crust covers.
static func eel_point(x: float, z: float) -> Vector2:
	var at := Lava.nearest_lava(x, z, EEL_REACH, Lava.SKIN_DEPTH)
	if at.is_finite() and Lava.frost_at(at.x, at.y) != null:
		return Vector2.INF
	return at


# Under the lava an eel shows as a bright bow wave; under rock not at all.
func _furrow(x: float, z: float, size: float) -> void:
	if _ctx == null or not SimMath.in_view(x, z, 6.0) or not Lava.is_molten(x, z):
		return
	for _n in 2:
		var px := x + SimMath.rand_signed(1.6 * size)
		var pz := z + SimMath.rand_signed(1.6 * size)
		_ctx.smoke.emit(
			SmokeSystem.PUFF_FIRE, px, _ctx.ground(px, pz) + 0.2, pz, SimMath.rand_signed(1.0), randf_range(1.2, 2.6), SimMath.rand_signed(1.0),
			0.9 * size, 1.5, randf_range(0.4, 0.7), 0.95, 2.4,
		)


func _breached(e: EnemySystem.Enemy, puddles: int, out: float) -> void:
	for n in puddles:
		var a := TAU * (float(n) + 0.5) / float(puddles)
		Lava.add_slag(e.x + sin(a) * out, e.z + cos(a) * out, 2.0, 5.0, "eel")


# Fire starts a bomber's fuse already; lava, slag and burning smoke all set
# raiders alight. What is left is the ring of slag its blast throws, wherever
# and however it goes up.
func _think_kiln(e: EnemySystem.Enemy, _dt: float, _c: BiomeContext) -> void:
	_kilns[e] = Vector2(e.x, e.z)
	if e.mon_state == SpecialRaiders.BOMBER_CHASE and Lava.slag_at(e.x, e.z) != null:
		e.burn_timer = maxf(e.burn_timer, 0.2)


# Spooked, the Ingot Runner makes for the nearest open lava and across it.
func _think_ingot(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	if e.mon_state == SpecialRaiders.HOARDER_CRUISE:
		return
	var held: Variant = e.data
	if held is Vector2 and randf() > dt * 1.5:
		return
	# The lava on the far side from the car, so that it runs and does not turn back.
	var ax := e.x - ctx.car.x
	var az := e.z - ctx.car.z
	var length := maxf(1.0, sqrt(ax * ax + az * az))
	var goal := Vector2.INF
	for reach: float in [30.0, 55.0, 85.0]:
		var spot := Lava.nearest_lava(e.x + ax / length * reach, e.z + az / length * reach, 28.0)
		if spot.is_finite():
			goal = spot
			break
	if goal.is_finite():
		# Through it, not to its edge.
		var gx := goal.x - e.x
		var gz := goal.y - e.z
		var far := maxf(1.0, sqrt(gx * gx + gz * gz))
		e.data = Vector2(e.x + gx / far * (far + 60.0), e.z + gz / far * (far + 60.0))
	else:
		e.data = null


# Alight: each one touched warms the tyres. Frost smoke puts one out for good.
func _think_skitter(e: EnemySystem.Enemy, _dt: float, ctx: BiomeContext) -> void:
	if e.chill_timer > 0.0 or e.chill_buildup > 0.05:
		if SimMath.in_view(e.x, e.z, 3.0):
			ctx.gibs.sparks(e.x, ctx.ground(e.x, e.z) + 0.4, e.z, 4, 8.0, 0.0, 0.0)
		ctx.hurt_enemy(e, e.max_hp * 2.0)
		return
	if e.data == null and absf(e.x - ctx.car.x) < 2.6 and absf(e.z - ctx.car.z) < 2.6:
		e.data = true
		tide.scorch(0.12)


# --- what they leave ---

var _ctx: BiomeContext


func build(ctx: BiomeContext) -> void:
	_ctx = ctx


func update(dt: float, ctx: BiomeContext) -> void:
	_ctx = ctx
	for kiln: EnemySystem.Enemy in _kilns.keys():
		if kiln.life == EnemySystem.LIFE_ACTIVE and not kiln.gone:
			continue
		var at: Vector2 = _kilns[kiln]
		_kilns.erase(kiln)
		if not kiln.gone and ctx.distance_to_car(at.x, at.y) < 110.0:
			for n in 5:
				var a := TAU * float(n) / 5.0
				Lava.add_slag(at.x + sin(a) * 9.0, at.y + cos(a) * 9.0, 1.8, 5.0, "kiln")
	for i in range(_hot.size() - 1, -1, -1):
		var wreck := _hot[i]
		wreck.z -= dt
		if wreck.z <= 0.0:
			_hot.remove_at(i)
			continue
		if ctx.distance_to_car(wreck.x, wreck.y) < HOT_WRECK_RADIUS + 0.6:
			tide.scorch(0.4)
			ctx.gibs.sparks(wreck.x, ctx.ground(wreck.x, wreck.y) + 0.5, wreck.y, 10, 12.0, ctx.car.vx * 0.5, ctx.car.vz * 0.5)
			_hot.remove_at(i)
			continue
		_hot[i] = wreck
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.2
		_corrode(ctx)


# A raider still coated in Toxic smoke that goes into lava takes all of what
# is left of it at once, half as much again. Heavies wade, so this is what
# punishes a Slag Hauler for crossing.
func _corrode(ctx: BiomeContext) -> void:
	if ctx.stats.toxic_dps <= 0.0:
		return
	for e in ctx.enemies.active:
		if e.toxic_timer <= 0.05 or e.life != EnemySystem.LIFE_ACTIVE:
			continue
		if Lava.is_open(e.x, e.z) or Lava.slag_at(e.x, e.z) != null:
			var due := ctx.stats.toxic_dps * e.toxic_timer * 1.5
			e.toxic_timer = 0.0
			ctx.hurt_enemy(e, due)


func on_wreck_settled(e: EnemySystem.Enemy, _c: BiomeContext) -> void:
	match (e.spec as EnemySystem.EnemySpec).id:
		CLINKER:
			if not Lava.is_molten(e.x, e.z):
				_hot.append(Vector3(e.x, e.z, HOT_WRECK_SECONDS))
		FOUNDRY:
			Lava.add_slag(e.x, e.z, 9.0, 10.0, "foundry")


func draw(time_s: float, ctx: BiomeContext) -> void:
	for wreck in _hot:
		if SimMath.in_view(wreck.x, wreck.y, 3.0):
			var heat := SimMath.saturate(wreck.z / HOT_WRECK_SECONDS)
			ctx.mark_patch(wreck.x, wreck.y, HOT_WRECK_RADIUS, Color(1.0, 0.36 + 0.1 * sin(time_s * 8.0), 0.06, 0.25 + 0.5 * heat))
