class_name UrbanTollmen
extends RefCounted

# The Tollmen: what the Urban zone's raiders look like, their numbers, and the
# sheet they come by. Brief: design/biomes/urban.md, section 3. Those that
# steer themselves (the Sweeper, the Tar Wagon, the Longshot, the Van) are
# creatures, in files of their own.

const BLACK := Color(0.12, 0.12, 0.15)
const YELLOW := Color(1.0, 0.77, 0.08)
const WHITE := Color(0.95, 0.95, 0.92)
const ORANGE := Color(1.0, 0.47, 0.1)
const STEEL := Color(0.5, 0.52, 0.56)
const HIVIS := Color(0.8, 0.95, 0.15)
const GLASS := Color(0.2, 0.28, 0.36)
const LIT := Color(1.0, 0.88, 0.45, 0.55)
const AMBER := Color(1.0, 0.62, 0.1)
const RED := Color(1.0, 0.16, 0.1)
const BLUE := Color(0.25, 0.45, 1.0)
const AXLE := Vector3(0.0, 0.0, PI * 0.5)

const COURIER := "urban_courier"
const CAB := "urban_cab"
const DUSTCART := "urban_dustcart"
const CRUISER := "urban_cruiser"
const TORCH := "urban_torch"
const EXPRESS := "urban_express"

const TORCHES_FROM := 150.0
const EXPRESS_FROM := 180.0
const SWEEPERS_FROM := 300.0
const PURSUITS_FROM := 360.0
const LONGSHOTS_FROM := 450.0
const TAR_FROM := 720.0
const CULVERTS_FROM := 740.0
const RATS_FROM := 765.0
const TRUNK_FROM := 840.0

# One row a minute, as the brief gives it: [field, roster]. The specialists the
# quotas keep are added on top, because the spawner counts everything alive
# against a row.
const SHEET := [
	[3, [["urban_courier", 1.0]]],
	[8, [["urban_courier", 4.0], ["urban_cab", 1.0]]],
	[14, [["urban_courier", 3.0], ["urban_cab", 2.0], ["bomber", 0.6]]],
	[20, [["urban_courier", 2.0], ["urban_cab", 3.0], ["bomber", 0.7]]],
	[26, [["urban_courier", 4.0], ["urban_cab", 2.0], ["urban_dustcart", 1.0], ["bomber", 0.7]]],
	[24, [["urban_cab", 3.0], ["urban_dustcart", 2.0], ["bomber", 0.6]]],
	[34, [["urban_courier", 5.0], ["urban_cab", 1.0], ["urban_cruiser", 1.0], ["bomber", 0.8]]],
	[40, [["urban_courier", 3.0], ["urban_cruiser", 2.0], ["bomber", 0.7]]],
	[46, [["urban_courier", 3.0], ["urban_cab", 2.0], ["urban_cruiser", 1.0], ["bomber", 0.7]]],
	[40, [["urban_cab", 2.0], ["urban_dustcart", 2.0], ["urban_cruiser", 2.0]]],
	[54, [["urban_courier", 5.5], ["urban_cab", 2.0], ["bomber", 1.0]]],
	[60, [["urban_courier", 3.0], ["urban_cab", 2.0], ["urban_dustcart", 1.0], ["urban_cruiser", 1.0]]],
	[46, [["urban_courier", 3.0], ["urban_cab", 2.0], ["bomber", 0.7]]],
	[54, [["urban_courier", 3.0], ["urban_cruiser", 2.0], ["bomber", 0.7]]],
	[62, [["urban_courier", 4.0], ["urban_cab", 2.0], ["urban_dustcart", 1.0], ["bomber", 0.8]]],
	[54, [["urban_cab", 2.0], ["urban_dustcart", 2.0], ["urban_cruiser", 2.0]]],
	[68, [["urban_courier", 5.5], ["urban_cab", 2.0], ["bomber", 1.0]]],
	[72, [["urban_courier", 3.0], ["urban_cab", 2.0], ["urban_cruiser", 2.0], ["bomber", 0.8]]],
	[66, [["urban_cab", 3.0], ["urban_dustcart", 2.0], ["urban_cruiser", 1.0], ["bomber", 0.7]]],
	[76, [["urban_courier", 4.0], ["urban_cab", 2.0], ["urban_dustcart", 1.0], ["urban_cruiser", 1.0]]],
]
const LOOP := 4 # rows 16 to 19 repeat


static func quotas() -> Array:
	return [
		{"kind": TORCH, "from": TORCHES_FROM, "count": [1, 4], "full_at": 720.0, "respawn": 6.0},
		{"kind": UrbanSweeper.KIND, "from": SWEEPERS_FROM, "count": [1, 2], "full_at": 840.0, "respawn": 22.0, "warn": "sweeper"},
		{"kind": UrbanLongshot.KIND, "from": LONGSHOTS_FROM, "count": [1, 3], "full_at": 1080.0, "respawn": 14.0, "warn": "longshot"},
		{"kind": UrbanTarWagon.KIND, "from": TAR_FROM, "count": [1, 3], "full_at": 1080.0, "respawn": 16.0, "warn": "camel"},
		{"kind": UrbanSewer.CULVERT, "from": CULVERTS_FROM, "count": [1, 2], "full_at": 1200.0, "respawn": 22.0, "warn": "worm", "warn_always": true},
	]


static func waves() -> Array:
	var out := []
	for minute in 35:
		var row: Array = SHEET[minute] if minute < SHEET.size() else SHEET[SHEET.size() - LOOP + (minute - SHEET.size()) % LOOP]
		out.append([float(row[0]) + _specialists_at(float(minute) * 60.0), row[1]])
	return out


# How many specialists the quotas keep on the field at a time of the round.
static func _specialists_at(time_s: float) -> float:
	var heads := 0.0
	for quota: Dictionary in quotas():
		if time_s < float(quota["from"]):
			continue
		var grown := clampf((time_s - float(quota["from"])) / (float(quota["full_at"]) - float(quota["from"])), 0.0, 1.0)
		heads += floorf(lerpf(float(quota["count"][0]), float(quota["count"][1]), grown) + 0.001)
	return heads


static func events() -> Array:
	return [
		# The Pincer: half from each end of the car's street (BiomeUrban sees to
		# that). One in three is a Pursuit from behind, one in three Torches.
		{"id": "pincer", "first": 65.0, "every": 65.0, "warn": 4.0, "packs": [
			{"icon": "party", "kind": COURIER, "size": [4, 16], "grow": 45.0, "spread": 0.0, "approach": "ahead"},
			{"icon": "pursuit", "kind": CRUISER, "from": PURSUITS_FROM, "size": [2, 8], "grow": 180.0, "grow_from": PURSUITS_FROM, "spread": 0.0, "approach": "behind"},
			{"icon": "fire", "kind": TORCH, "from": TORCHES_FROM, "size": [3, 6], "grow": 240.0, "grow_from": TORCHES_FROM, "spread": 0.0, "approach": "ahead"},
		]},
		{"id": "boss", "first": EXPRESS_FROM, "every": 165.0, "warn": 6.0, "packs": [
			{"icon": "boss", "kind": EXPRESS, "big": true, "only_one": true, "approach": "ahead"},
			{"icon": "worm", "kind": UrbanSewer.TRUNK, "from": TRUNK_FROM, "big": true, "only_one": true, "approach": "ahead"},
		]},
		{"id": "van", "first": 105.0, "every": 105.0, "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": UrbanVan.KIND, "only_one": true, "approach": "ahead"},
		]},
		{"id": "rats", "first": RATS_FROM, "every": 70.0, "warn": 3.5, "packs": [
			{"icon": "swarm", "kind": UrbanSewer.RAT, "size": [12, 20], "grow": 30.0, "grow_from": RATS_FROM, "spread": 0.0, "approach": "across"},
		]},
	]


# --- the cars ------------------------------------------------------------------

static func variants() -> Array:
	return [
		{
			"id": COURIER, "of": "bike", "name": "Couriers",
			"hp": 7.0 / 8.0, "speed": 26.5 / 24.0, "accel": 19.0 / 16.0, "turn": 3.1 / 2.8,
			"set": {"ram_arc": 7.0}, "model": courier,
		},
		{
			"id": CAB, "of": "buggy", "name": "Cabs",
			"hp": 34.0 / 26.0, "speed": 19.5 / 18.2, "turn": 2.3 / 2.1, "damage": 8.0 / 7.0, "front_armor": 22.0 / 18.0, "scrap": 1.25,
			"set": {"ram_arc": 8.0, "half_length": 1.9}, "model": cab,
			"glows": [[Vector3(0.0, 1.72, -0.2), Color(1.0, 0.85, 0.4), 0.8]],
		},
		{
			"id": DUSTCART, "of": "truck", "name": "Dustcarts",
			"hp": 140.0 / 110.0, "speed": 12.5 / 13.3, "damage": 20.0 / 18.0, "front_armor": 34.0 / 28.0, "scrap": 8.0 / 7.0,
			"set": {"mass": 3.0, "ram_arc": 9.0}, "model": dustcart,
			"glows": [[Vector3(-0.8, 3.0, 1.9), AMBER, 0.8], [Vector3(0.8, 3.0, 1.9), AMBER, 0.8]],
		},
		{
			"id": CRUISER, "of": "interceptor", "name": "Cruisers",
			"hp": 70.0 / 60.0, "speed": 27.0 / 24.5, "accel": 17.0 / 15.0, "scrap": 4.5 / 4.0,
			"set": {"ram_arc": 8.0}, "model": cruiser,
			"glows": [[Vector3(-0.5, 1.6, -0.3), RED, 1.2], [Vector3(0.5, 1.6, -0.3), BLUE, 1.2]],
		},
		{
			"id": TORCH, "of": "firebike", "name": "Torches",
			"model": torch, "glows": [[Vector3(0.0, 1.2, -0.75), Color(1.0, 0.45, 0.1), 0.6]],
		},
		{
			"id": EXPRESS, "of": "rig", "name": "The Express",
			"hp": 1150.0 / 900.0, "speed": 16.5 / 15.4, "damage": 34.0 / 30.0, "scrap": 55.0 / 45.0,
			"set": {"mass": 5.0, "ram_arc": 10.0}, "model": express,
			"glows": [[Vector3(-0.9, 2.2, 5.6), Color(1.0, 0.9, 0.6), 1.3], [Vector3(0.9, 2.2, 5.6), Color(1.0, 0.9, 0.6), 1.3], [Vector3(0.0, 3.9, 0.0), RED, 1.0]],
		},
		{
			"id": UrbanSewer.RAT, "of": "scarab", "name": "Rat tide", "set": {"speed": 27.0},
			"traits": {"run_seconds": 11.0}, "model": UrbanSewer.rat,
		},
		UrbanVan.variant(),
		UrbanSewer.culvert(),
		UrbanSewer.trunk(),
	]


static func wheels(kit: ModelKit, x: float, z: float, diameter: float, width: float) -> void:
	for side: float in [-1.0, 1.0]:
		kit.cylinder(diameter, diameter, width, 8, Vector3(side * x, diameter * 0.5, z), Palette.RUBBER, AXLE)
		kit.cylinder(diameter * 0.45, diameter * 0.45, width + 0.04, 6, Vector3(side * x, diameter * 0.5, z), STEEL, AXLE)


# A figure lying flat on a roof at `at`, read from the south: seven bars.
const BARS := ["abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg"]

static func number(kit: ModelKit, digit: int, at: Vector3, high: float, colour: Color) -> void:
	var w := high * 0.55
	var t := high * 0.17
	var bars := {
		"a": [0.0, 0.5, true], "g": [0.0, 0.0, true], "d": [0.0, -0.5, true],
		"b": [0.5, 0.25, false], "c": [0.5, -0.25, false], "f": [-0.5, 0.25, false], "e": [-0.5, -0.25, false],
	}
	for bar: String in BARS[digit]:
		var b: Array = bars[bar]
		var size := Vector3(w + t, 0.05, t) if b[2] else Vector3(t, 0.05, high * 0.5 + t * 0.5)
		kit.box(size, at + Vector3(float(b[0]) * w, 0.0, float(b[1]) * (high - t)), colour)


static func chequer(kit: ModelKit, y: float, x: float, from: float, to: float, size: float) -> void:
	var n := 0
	var z := from
	while z < to:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.05, size, size), Vector3(side * x, y + (size * 0.5 if n % 2 == 0 else -size * 0.5), z), BLACK)
		z += size
		n += 1


static func hazard(kit: ModelKit, y: float, z: float, width: float, height: float) -> void:
	kit.box(Vector3(width, height, 0.08), Vector3(0.0, y, z), YELLOW)
	var count := maxi(2, int(width / 0.7))
	for n in count:
		kit.box(Vector3(0.24, height * 1.02, 0.1), Vector3((float(n) + 0.5) * width / float(count) - width * 0.5, y, z), BLACK, Vector3(0.0, 0.0, 0.5))


static func _motorbike(kit: ModelKit, tank: Color) -> void:
	kit \
		.cylinder(0.7, 0.7, 0.18, 8, Vector3(0.0, 0.35, 0.86), Palette.RUBBER, AXLE) \
		.cylinder(0.7, 0.7, 0.24, 8, Vector3(0.0, 0.35, -0.78), Palette.RUBBER, AXLE) \
		.box(Vector3(0.24, 0.3, 1.1), Vector3(0.0, 0.52, 0.0), BLACK) \
		.box(Vector3(0.4, 0.3, 0.62), Vector3(0.0, 0.82, 0.24), tank) \
		.box(Vector3(0.3, 0.12, 0.7), Vector3(0.0, 0.86, -0.4), BLACK) \
		.box(Vector3(0.3, 0.07, 0.6), Vector3(0.0, 0.82, 0.95), tank, Vector3(-0.2, 0.0, 0.0)) \
		.box(Vector3(0.86, 0.07, 0.07), Vector3(0.0, 1.08, 0.55), STEEL) \
		.box(Vector3(0.26, 0.22, 0.12), Vector3(0.0, 0.98, 0.7), Palette.HEADLIGHT)


static func courier(kit: ModelKit) -> void:
	_motorbike(kit, YELLOW)
	kit.box(Vector3(0.62, 0.52, 0.56), Vector3(0.0, 1.05, -0.92), YELLOW)
	kit.box(Vector3(0.66, 0.16, 0.6), Vector3(0.0, 1.0, -0.92), BLACK)
	kit.box(Vector3(0.4, 0.05, 0.36), Vector3(0.0, 1.33, -0.92), WHITE)


static func torch(kit: ModelKit) -> void:
	_motorbike(kit, Color(0.75, 0.16, 0.08))
	kit.box(Vector3(0.66, 0.36, 0.5), Vector3(0.0, 1.0, -0.9), BLACK)
	for x: float in [-0.18, 0.18]:
		kit.cylinder(0.16, 0.2, 0.44, 6, Vector3(x, 1.3, -0.9), Color(0.5, 0.75, 0.4))
		kit.cylinder(0.06, 0.12, 0.2, 5, Vector3(x, 1.58, -0.9), Color(1.0, 0.55, 0.12, 0.3))


static func cab(kit: ModelKit) -> void:
	wheels(kit, 0.84, 1.2, 0.74, 0.3)
	wheels(kit, 0.84, -1.2, 0.74, 0.3)
	kit \
		.box(Vector3(1.74, 0.56, 3.9), Vector3(0.0, 0.68, 0.0), YELLOW) \
		.box(Vector3(1.5, 0.5, 2.0), Vector3(0.0, 1.18, -0.3), GLASS) \
		.box(Vector3(1.54, 0.12, 2.06), Vector3(0.0, 1.46, -0.3), YELLOW) \
		.box(Vector3(1.0, 0.3, 0.42), Vector3(0.0, 1.66, -0.2), LIT) \
		.box(Vector3(1.04, 0.06, 0.46), Vector3(0.0, 1.84, -0.2), BLACK) \
		.box(Vector3(0.5, 0.05, 1.0), Vector3(0.0, 0.98, 1.35), BLACK)
	chequer(kit, 0.72, 0.9, -1.7, 1.7, 0.28)
	for y: float in [0.45, 0.8, 1.1]:
		kit.cylinder(0.12, 0.12, 1.9, 6, Vector3(0.0, y, 2.15), STEEL, AXLE)
	for x: float in [-0.7, 0.7]:
		kit.box(Vector3(0.12, 0.9, 0.14), Vector3(x, 0.76, 2.08), STEEL)


static func dustcart(kit: ModelKit) -> void:
	wheels(kit, 1.1, 1.8, 1.1, 0.44)
	wheels(kit, 1.1, -1.1, 1.1, 0.44)
	wheels(kit, 1.1, -2.2, 1.1, 0.44)
	kit \
		.box(Vector3(2.1, 0.4, 5.6), Vector3(0.0, 0.9, -0.1), BLACK) \
		.box(Vector3(2.2, 1.5, 1.3), Vector3(0.0, 1.8, 1.9), WHITE) \
		.box(Vector3(2.0, 0.6, 0.2), Vector3(0.0, 2.05, 2.52), GLASS) \
		.box(Vector3(2.3, 1.9, 3.5), Vector3(0.0, 2.05, -0.8), ORANGE) \
		.box(Vector3(2.36, 0.3, 3.4), Vector3(0.0, 1.5, -0.8), WHITE) \
		.box(Vector3(2.1, 1.3, 0.6), Vector3(0.0, 1.8, -2.75), BLACK, Vector3(-0.3, 0.0, 0.0)) \
		.box(Vector3(2.0, 0.06, 3.1), Vector3(0.0, 3.02, -0.8), Color(0.82, 0.36, 0.08)) \
		.box(Vector3(1.55, 1.05, 0.16), Vector3(0.72, 0.8, 3.0), STEEL, Vector3(0.24, 0.5, 0.0)) \
		.box(Vector3(1.55, 1.05, 0.16), Vector3(-0.72, 0.8, 3.0), STEEL, Vector3(0.24, -0.5, 0.0)) \
		.box(Vector3(0.24, 0.2, 0.24), Vector3(-0.8, 2.66, 1.9), AMBER) \
		.box(Vector3(0.24, 0.2, 0.24), Vector3(0.8, 2.66, 1.9), AMBER)
	hazard(kit, 1.2, -3.0, 2.0, 0.4)
	# Plain bands across the roof. (Figures ran together there, seen from above.)
	for z: float in [0.3, -0.5, -1.9]:
		kit.box(Vector3(1.7, 0.05, 0.34), Vector3(0.0, 3.07, z), WHITE)


static func cruiser(kit: ModelKit) -> void:
	wheels(kit, 0.9, 1.35, 0.74, 0.3)
	wheels(kit, 0.9, -1.35, 0.74, 0.34)
	kit \
		.box(Vector3(1.86, 0.46, 4.5), Vector3(0.0, 0.62, 0.0), BLACK) \
		.box(Vector3(1.9, 0.42, 1.7), Vector3(0.0, 0.64, -0.2), WHITE) \
		.box(Vector3(1.5, 0.44, 1.9), Vector3(0.0, 1.05, -0.35), GLASS) \
		.box(Vector3(1.5, 0.08, 1.6), Vector3(0.0, 1.3, -0.35), WHITE) \
		.box(Vector3(1.4, 0.1, 0.36), Vector3(0.0, 1.39, -0.3), BLACK) \
		.box(Vector3(0.6, 0.2, 0.34), Vector3(-0.38, 1.5, -0.3), Color(1.0, 0.15, 0.1, 0.35)) \
		.box(Vector3(0.6, 0.2, 0.34), Vector3(0.38, 1.5, -0.3), Color(0.2, 0.4, 1.0, 0.35)) \
		.box(Vector3(1.6, 0.5, 0.14), Vector3(0.0, 0.62, 2.4), STEEL) \
		.box(Vector3(0.12, 0.66, 0.2), Vector3(0.5, 0.66, 2.46), BLACK) \
		.box(Vector3(0.12, 0.66, 0.2), Vector3(-0.5, 0.66, 2.46), BLACK) \
		.box(Vector3(0.36, 0.05, 1.3), Vector3(0.0, 0.87, 1.5), YELLOW)
	hazard(kit, 0.72, -2.27, 1.6, 0.3)


# A bendy bus armoured in shutter slats: two cars and the bellows between.
static func express(kit: ModelKit) -> void:
	for z: float in [3.6, 0.9, -1.6, -4.2]:
		wheels(kit, 1.36, z, 1.15, 0.46)
	kit \
		.box(Vector3(2.9, 2.3, 5.2), Vector3(0.0, 1.75, 2.7), BLACK) \
		.box(Vector3(2.9, 2.3, 4.5), Vector3(0.0, 1.75, -3.15), BLACK) \
		.box(Vector3(2.5, 2.0, 1.2), Vector3(0.0, 1.7, -0.4), Color(0.3, 0.29, 0.32)) \
		.box(Vector3(2.7, 0.14, 5.0), Vector3(0.0, 2.95, 2.7), YELLOW) \
		.box(Vector3(2.7, 0.14, 4.3), Vector3(0.0, 2.95, -3.15), YELLOW) \
		.box(Vector3(2.5, 0.9, 0.12), Vector3(0.0, 2.05, 5.32), GLASS) \
		.box(Vector3(2.0, 0.4, 0.14), Vector3(0.0, 2.72, 5.34), LIT) \
		.box(Vector3(3.1, 0.7, 0.2), Vector3(0.0, 0.85, 5.5), STEEL, Vector3(-0.35, 0.0, 0.0))
	for n in 5:
		kit.box(Vector3(0.16, 1.1, 0.7), Vector3((float(n) - 2.0) * 0.64, 0.75, 5.75), STEEL, Vector3(-0.5, 0.0, 0.0))
	for z: float in [3.9, 2.7, 1.5, -2.2, -3.4, -4.5]:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.1, 1.1, 0.95), Vector3(side * 1.5, 2.0, z), STEEL)
			kit.box(Vector3(0.12, 0.1, 0.95), Vector3(side * 1.51, 1.8, z), BLACK)
			kit.box(Vector3(0.12, 0.1, 0.95), Vector3(side * 1.51, 2.2, z), BLACK)
	for z: float in [-0.75, -0.4, -0.05]:
		kit.box(Vector3(2.7, 2.2, 0.12), Vector3(0.0, 1.72, z), Color(0.2, 0.2, 0.22))
	kit.box(Vector3(0.7, 0.4, 0.7), Vector3(0.0, 3.2, -4.4), RED)
	number(kit, 9, Vector3(0.0, 3.05, 2.7), 2.6, BLACK)
	hazard(kit, 1.1, -5.44, 2.7, 0.6)
