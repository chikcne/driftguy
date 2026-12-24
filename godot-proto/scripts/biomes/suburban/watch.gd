class_name SuburbWatch
extends RefCounted

# The Neighbourhood Watch: what the Suburban zone's raiders look like, their
# numbers, and the wave sheet they come by. Brief: design/biomes/suburban.md,
# section 3. The bins, the mortar and the Clubhouse are creatures, in
# watch_creatures.gd.

const YELLOW := SuburbProps.HIVIS
const ORANGE := SuburbProps.HIVIS_ORANGE
const WHITE := SuburbProps.WHITE
const AMBER := Color(1.0, 0.62, 0.1)
const PANEL := Color(0.55, 0.36, 0.22)
const TRIM := Color(0.24, 0.25, 0.29)
const GOLD := Color(0.72, 0.5, 0.16)
const PINK := Color(0.96, 0.55, 0.66)
const MINT := Color(0.66, 0.9, 0.82)
const BIN := Color(0.2, 0.4, 0.28)
const AXLE := Vector3(0.0, 0.0, PI * 0.5)

const GRILLERS_FROM := 180.0
const JINGLES_FROM := 330.0
const HOPPERS_FROM := 390.0
const REMOVALS_FROM := 480.0
const MORTARS_FROM := 600.0
const CRUISER_PARTIES_FROM := 420.0
const BIN_DAY_FROM := 540.0
const NIGHT_WATCH := 1020.0

# One row a minute, as the brief gives it: [field, roster]. The specialists
# the quotas keep are added on top, because the spawner counts everything
# alive against a row.
const SHEET := [
	[4, [["paperboy", 1.0]]],
	[12, [["paperboy", 4.0], ["wagon", 1.0]]],
	[20, [["paperboy", 3.0], ["wagon", 2.0], ["propane", 0.5]]],
	[28, [["paperboy", 2.0], ["wagon", 3.0], ["propane", 0.7]]],
	[26, [["paperboy", 3.0], ["wagon", 2.0], ["cruiser", 1.0]]],
	[38, [["paperboy", 4.0], ["wagon", 2.0], ["propane", 0.8]]],
	[34, [["wagon", 3.0], ["pickup", 1.5], ["propane", 0.6]]],
	[46, [["paperboy", 5.0], ["wagon", 2.0], ["cruiser", 1.0]]],
	[54, [["paperboy", 3.0], ["wagon", 2.0], ["pickup", 1.0], ["propane", 0.8]]],
	[48, [["wagon", 2.0], ["pickup", 2.0], ["cruiser", 2.0]]],
	[62, [["paperboy", 5.0], ["wagon", 2.0], ["propane", 1.0]]],
	[68, [["paperboy", 3.0], ["wagon", 2.0], ["cruiser", 2.0], ["propane", 0.7]]],
	[60, [["wagon", 3.0], ["pickup", 2.0], ["cruiser", 1.0]]],
	[72, [["paperboy", 5.0], ["wagon", 2.0], ["propane", 1.0]]],
	[76, [["paperboy", 3.0], ["wagon", 2.0], ["pickup", 1.0], ["cruiser", 1.0]]],
	[66, [["wagon", 2.0], ["pickup", 2.0], ["cruiser", 2.0]]],
	[76, [["paperboy", 5.0], ["wagon", 2.0], ["propane", 1.1]]],
	[68, [["cruiser", 4.0], ["paperboy", 2.0], ["pickup", 1.0]]],
	[76, [["paperboy", 4.0], ["wagon", 2.0], ["cruiser", 2.0], ["propane", 0.8]]],
	[72, [["wagon", 3.0], ["pickup", 2.0], ["cruiser", 2.0]]],
]
const LOOP := 4 # rows 16 to 19 repeat
const AFTER_MIDNIGHT := 0.8


static func quotas() -> Array:
	return [
		{"kind": "griller", "from": GRILLERS_FROM, "count": [1, 4], "full_at": 840.0, "respawn": 6.0},
		{"kind": "jingle", "from": JINGLES_FROM, "count": [1, 2], "full_at": 840.0, "respawn": 22.0, "warn": "drummer"},
		{"kind": SuburbHopper.KIND, "from": HOPPERS_FROM, "count": [1, 4], "full_at": 960.0, "respawn": 14.0, "warn": "hopper"},
		{"kind": "removal", "from": REMOVALS_FROM, "count": [1, 2], "full_at": 960.0, "respawn": 26.0, "warn": "carrier"},
		{"kind": SuburbMortar.KIND, "from": MORTARS_FROM, "count": [1, 2], "full_at": 1200.0, "respawn": 18.0, "warn": "mortar"},
	]


static func waves() -> Array:
	var out := []
	for minute in 35:
		var row: Array = SHEET[minute] if minute < SHEET.size() else SHEET[SHEET.size() - LOOP + (minute - SHEET.size()) % LOOP]
		var field := float(row[0]) * (AFTER_MIDNIGHT if minute >= 30 else 1.0)
		out.append([field + _specialists_at(float(minute) * 60.0), row[1]])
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
		# A block party every 65 s: on the grid it waits down a side avenue
		# (SuburbStreets.plan_ambush). Every third is Grillers, and from 7:00
		# another third are Cruisers.
		{"id": "party", "first": 65.0, "every": 65.0, "warn": 4.0, "packs": [
			{"icon": "party", "kind": "paperboy", "size": [4, 16], "grow": 80.0, "spread": 0.2, "approach": "ahead"},
			{"icon": "pursuit", "kind": "cruiser", "from": CRUISER_PARTIES_FROM, "size": [3, 6], "grow": 180.0, "grow_from": CRUISER_PARTIES_FROM, "spread": 0.2, "approach": "behind"},
			{"icon": "fire", "kind": "griller", "from": GRILLERS_FROM, "size": [3, 6], "grow": 240.0, "grow_from": GRILLERS_FROM, "spread": 0.2, "approach": "ahead"},
		]},
		{"id": "boss", "first": 300.0, "every": 165.0, "warn": 6.0, "packs": [
			{"icon": "boss", "kind": SuburbClubhouse.KIND, "big": true, "approach": "path", "distance": 150.0},
		]},
		{"id": "parcel", "first": 105.0, "every": 105.0, "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": "parcel", "only_one": true, "approach": "path", "distance": 92.0},
		]},
		{"id": "bin_day", "first": BIN_DAY_FROM, "every": 80.0, "warn": 3.5, "packs": [
			{
				"icon": "swarm", "kind": SuburbBins.KIND, "size": [12, 18], "grow": 60.0, "grow_from": BIN_DAY_FROM,
				"approach": "across", "column": true, "distance": 95.0,
			},
		]},
	]


# --- the cars ------------------------------------------------------------------

static func variants() -> Array:
	return [
		{
			"id": "paperboy", "of": "bike", "name": "Paperboys",
			"hp": 7.0 / 8.0, "speed": 22.5 / 24.0, "turn": 3.4 / 2.8, "damage": 3.0 / 3.5,
			"model": paperboy, "glows": [_beacon(1.15, -0.8, 0.5)],
		},
		{
			"id": "wagon", "of": "buggy", "name": "Wagons",
			"hp": 34.0 / 26.0, "speed": 17.5 / 18.2, "turn": 2.3 / 2.1, "damage": 8.0 / 7.0, "scrap": 1.25,
			"set": {"half_length": 1.95, "wreck_seconds": 2.0},
			"model": wagon, "glows": [_beacon(1.9, 0.5)],
		},
		{
			"id": "pickup", "of": "truck", "name": "Pickups",
			"hp": 125.0 / 110.0, "speed": 14.5 / 13.3, "turn": 1.4 / 1.2, "front_armor": 34.0 / 28.0,
			"set": {"side_armor": 2.0},
			"model": pickup, "glows": [_beacon(2.75, 0.6)],
		},
		{
			"id": "cruiser", "of": "interceptor", "name": "Cruisers",
			"hp": 1.1, "speed": 26.0 / 24.5, "turn": 2.2 / 1.9, "damage": 15.0 / 14.0,
			"model": cruiser, "glows": [
				[Vector3(-0.5, 1.55, -0.3), Color(1.0, 0.25, 0.12), 1.1], [Vector3(0.5, 1.55, -0.3), Color(0.25, 0.45, 1.0), 1.1],
			],
		},
		{
			"id": "griller", "of": "firebike", "name": "Grillers", "hp": 12.0 / 14.0,
			"model": griller, "glows": [[Vector3(0.0, 1.2, -0.75), Color(1.0, 0.45, 0.1), 0.6]],
		},
		{
			"id": "propane", "of": "bomber", "name": "Propane Runners",
			"hp": 28.0 / 22.0, "speed": 19.0 / 21.5, "traits": {"fuse_seconds": 1.1},
			"model": propane, "glows": [_beacon(2.2, 0.2)],
		},
		{
			"id": "jingle", "of": "drummer", "name": "Jingle Van", "hp": 150.0 / 130.0,
			"model": jingle, "glows": [[Vector3(0.0, 3.6, 0.6), PINK, 1.6]],
		},
		{
			"id": "bin_pod", "of": "pod", "name": "Wheelie bins",
			"traits": {"hatches": "paperboy"}, "model": bin_pod,
		},
		{
			"id": "removal", "of": "carrier", "name": "Removal Van", "hp": 170.0 / 160.0, "traits": {"pods": "bin_pod"},
			"model": removal, "glows": [_beacon(3.6, 1.6)],
		},
		{
			"id": "parcel", "of": "hoarder", "name": "Parcel Van", "scrap": 40.0 / 35.0,
			"model": parcel, "glows": [[Vector3(0.0, 2.4, 0.9), Color(1.0, 0.85, 0.35), 0.9]],
		},
	]


static func _beacon(y: float, z: float, size: float = 0.7) -> Array:
	return [Vector3(0.0, y, z), AMBER, size]


static func _wheels(kit: ModelKit, x: float, z: float, diameter: float, width: float) -> void:
	for side: float in [-1.0, 1.0]:
		kit.cylinder(diameter, diameter, width, 8, Vector3(side * x, diameter * 0.5, z), Palette.RUBBER, AXLE)
		kit.cylinder(diameter * 0.5, diameter * 0.5, width + 0.04, 6, Vector3(side * x, diameter * 0.5, z), WHITE, AXLE)


# Orange chevrons across a panel facing forward or back at z.
static func _chevrons(kit: ModelKit, y: float, z: float, width: float, height: float) -> void:
	kit.box(Vector3(width, height, 0.06), Vector3(0.0, y, z), YELLOW)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(width * 0.13, height * 1.05, 0.08), Vector3(side * width * 0.2, y, z), ORANGE, Vector3(0.0, 0.0, side * 0.5))


static func _roof_lamp(kit: ModelKit, y: float, z: float) -> void:
	kit.box(Vector3(0.5, 0.08, 0.28), Vector3(0.0, y, z), TRIM)
	kit.cylinder(0.2, 0.26, 0.2, 6, Vector3(0.0, y + 0.13, z), AMBER)


static func _moped(kit: ModelKit, paint: Color) -> void:
	kit \
		.cylinder(0.62, 0.62, 0.2, 8, Vector3(0.0, 0.31, 0.82), Palette.RUBBER, AXLE) \
		.cylinder(0.62, 0.62, 0.24, 8, Vector3(0.0, 0.31, -0.76), Palette.RUBBER, AXLE) \
		.box(Vector3(0.34, 0.2, 1.3), Vector3(0.0, 0.42, 0.0), paint) \
		.box(Vector3(0.5, 0.62, 0.12), Vector3(0.0, 0.72, 0.6), WHITE, Vector3(-0.25, 0.0, 0.0)) \
		.box(Vector3(0.44, 0.34, 0.7), Vector3(0.0, 0.68, -0.45), paint) \
		.box(Vector3(0.34, 0.12, 0.6), Vector3(0.0, 0.88, -0.3), TRIM) \
		.box(Vector3(0.8, 0.07, 0.07), Vector3(0.0, 1.02, 0.6), TRIM) \
		.box(Vector3(0.24, 0.2, 0.14), Vector3(0.0, 0.94, 0.72), Palette.HEADLIGHT)


static func paperboy(kit: ModelKit) -> void:
	_moped(kit, YELLOW)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.26, 0.44, 0.6), Vector3(side * 0.36, 0.66, -0.55), ORANGE)
		kit.box(Vector3(0.2, 0.2, 0.44), Vector3(side * 0.36, 0.94, -0.55), WHITE)
	kit.box(Vector3(0.05, 1.3, 0.05), Vector3(0.0, 1.4, -0.86), TRIM)
	kit.box(Vector3(0.04, 0.4, 0.5), Vector3(0.0, 1.9, -1.1), ORANGE)


static func griller(kit: ModelKit) -> void:
	_moped(kit, Color(0.16, 0.15, 0.17))
	kit \
		.cylinder(0.74, 0.4, 0.3, 8, Vector3(0.0, 1.06, -0.75), Color(0.62, 0.14, 0.1)) \
		.cylinder(0.66, 0.66, 0.06, 8, Vector3(0.0, 1.22, -0.75), Color(1.0, 0.5, 0.12)) \
		.box(Vector3(0.05, 1.2, 0.05), Vector3(0.0, 1.5, -1.05), TRIM) \
		.box(Vector3(0.04, 0.36, 0.5), Vector3(0.0, 1.95, -1.3), Color(1.0, 0.6, 0.12))
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.24, 0.24, 0.5, 6, Vector3(side * 0.36, 0.62, -0.4), YELLOW)


static func wagon(kit: ModelKit) -> void:
	_wheels(kit, 0.82, 1.2, 0.72, 0.28)
	_wheels(kit, 0.82, -1.2, 0.72, 0.28)
	kit \
		.box(Vector3(1.7, 0.55, 3.9), Vector3(0.0, 0.66, 0.0), YELLOW) \
		.box(Vector3(1.76, 0.26, 2.9), Vector3(0.0, 0.64, -0.3), PANEL) \
		.box(Vector3(1.5, 0.5, 2.3), Vector3(0.0, 1.16, -0.62), Palette.GLASS) \
		.box(Vector3(1.54, 0.1, 2.4), Vector3(0.0, 1.44, -0.62), WHITE) \
		.box(Vector3(1.3, 0.24, 1.9), Vector3(0.0, 1.62, -0.75), Color(0.7, 0.76, 0.84)) \
		.box(Vector3(1.34, 0.08, 0.12), Vector3(0.0, 1.7, -0.3), TRIM) \
		.box(Vector3(1.34, 0.08, 0.12), Vector3(0.0, 1.7, -1.2), TRIM) \
		.box(Vector3(0.5, 0.05, 1.1), Vector3(0.0, 0.95, 1.3), ORANGE)
	for post_x: float in [-0.75, -0.38, 0.0, 0.38, 0.75]:
		kit.box(Vector3(0.18, 0.75, 0.1), Vector3(post_x, 0.62, 2.12), WHITE)
	kit.box(Vector3(1.8, 0.12, 0.1), Vector3(0.0, 0.72, 2.05), PANEL)
	_chevrons(kit, 0.72, -1.97, 1.6, 0.4)
	_roof_lamp(kit, 1.52, 0.42)


static func pickup(kit: ModelKit) -> void:
	_wheels(kit, 1.1, 1.75, 1.1, 0.44)
	_wheels(kit, 1.1, -1.75, 1.1, 0.44)
	kit \
		.box(Vector3(2.1, 0.8, 5.4), Vector3(0.0, 1.05, -0.1), WHITE) \
		.box(Vector3(2.14, 0.22, 5.44), Vector3(0.0, 1.0, -0.1), YELLOW) \
		.box(Vector3(1.9, 0.75, 1.9), Vector3(0.0, 1.8, 0.35), Palette.GLASS) \
		.box(Vector3(1.96, 0.12, 2.0), Vector3(0.0, 2.2, 0.35), YELLOW) \
		.box(Vector3(1.7, 0.1, 2.2), Vector3(0.0, 1.5, -1.65), TRIM) \
		.box(Vector3(0.14, 0.4, 2.3), Vector3(0.98, 1.65, -1.65), WHITE) \
		.box(Vector3(0.14, 0.4, 2.3), Vector3(-0.98, 1.65, -1.65), WHITE) \
		.box(Vector3(2.0, 0.1, 0.1), Vector3(0.0, 2.3, -1.0), STEEL) \
		.box(Vector3(2.0, 0.1, 0.1), Vector3(0.0, 2.3, -2.5), STEEL) \
		.box(Vector3(0.12, 0.12, 2.6), Vector3(0.5, 2.42, -1.7), PANEL) \
		.box(Vector3(0.3, 0.1, 2.6), Vector3(-0.4, 2.42, -1.7), PANEL) \
		.box(Vector3(1.4, 0.95, 0.16), Vector3(0.64, 0.75, 2.95), ORANGE, Vector3(0.2, 0.42, 0.0)) \
		.box(Vector3(1.4, 0.95, 0.16), Vector3(-0.64, 0.75, 2.95), ORANGE, Vector3(0.2, -0.42, 0.0))
	_chevrons(kit, 1.1, -2.84, 1.9, 0.5)
	_roof_lamp(kit, 2.3, 0.7)


const STEEL := Color(0.45, 0.47, 0.5)


static func cruiser(kit: ModelKit) -> void:
	_wheels(kit, 0.9, 1.35, 0.74, 0.3)
	_wheels(kit, 0.9, -1.35, 0.74, 0.34)
	kit \
		.box(Vector3(1.86, 0.44, 4.5), Vector3(0.0, 0.62, 0.0), Color(0.13, 0.14, 0.19)) \
		.box(Vector3(1.9, 0.4, 1.7), Vector3(0.0, 0.64, -0.2), WHITE) \
		.box(Vector3(1.5, 0.44, 1.9), Vector3(0.0, 1.04, -0.35), Palette.GLASS) \
		.box(Vector3(1.5, 0.08, 1.5), Vector3(0.0, 1.29, -0.35), WHITE) \
		.box(Vector3(1.3, 0.1, 0.34), Vector3(0.0, 1.38, -0.3), TRIM) \
		.box(Vector3(0.56, 0.18, 0.32), Vector3(-0.38, 1.48, -0.3), AMBER) \
		.box(Vector3(0.56, 0.18, 0.32), Vector3(0.38, 1.48, -0.3), Color(0.3, 0.5, 1.0)) \
		.box(Vector3(1.5, 0.5, 0.14), Vector3(0.0, 0.62, 2.4), STEEL) \
		.box(Vector3(0.12, 0.62, 0.2), Vector3(0.5, 0.66, 2.46), TRIM) \
		.box(Vector3(0.12, 0.62, 0.2), Vector3(-0.5, 0.66, 2.46), TRIM) \
		.box(Vector3(0.4, 0.05, 1.3), Vector3(0.0, 0.86, 1.5), YELLOW)
	_chevrons(kit, 0.7, -2.27, 1.7, 0.34)


static func propane(kit: ModelKit) -> void:
	_wheels(kit, 0.75, 0.95, 0.56, 0.26)
	_wheels(kit, 0.75, -0.95, 0.56, 0.26)
	kit \
		.box(Vector3(1.4, 0.3, 2.7), Vector3(0.0, 0.5, 0.0), YELLOW) \
		.box(Vector3(1.3, 0.4, 0.5), Vector3(0.0, 0.8, 1.1), WHITE, Vector3(-0.3, 0.0, 0.0)) \
		.box(Vector3(1.1, 0.4, 0.4), Vector3(0.0, 0.86, 0.1), TRIM) \
		.box(Vector3(1.4, 0.1, 1.4), Vector3(0.0, 1.9, 0.35), WHITE) \
		.blob(0.22, Vector3(0.0, 1.45, 0.15), Palette.RAIDER_BONE, Vector3.ONE, 0.05)
	for corner: Vector2 in [Vector2(0.62, 0.95), Vector2(-0.62, 0.95), Vector2(0.62, -0.25), Vector2(-0.62, -0.25)]:
		kit.box(Vector3(0.07, 1.2, 0.07), Vector3(corner.x, 1.3, corner.y), TRIM)
	for x: float in [-0.42, 0.02, 0.44]:
		for z: float in [-0.65, -1.15]:
			kit.cylinder(0.4, 0.4, 0.95, 7, Vector3(x, 1.12, z), Color(0.95, 0.95, 0.96))
			kit.cylinder(0.16, 0.22, 0.16, 6, Vector3(x, 1.66, z), Color(0.85, 0.16, 0.12))
	_roof_lamp(kit, 1.98, 0.2)


static func jingle(kit: ModelKit) -> void:
	_wheels(kit, 1.05, 1.45, 0.86, 0.36)
	_wheels(kit, 1.05, -1.45, 0.86, 0.36)
	kit \
		.box(Vector3(2.1, 1.0, 4.6), Vector3(0.0, 0.95, 0.0), PINK) \
		.box(Vector3(2.06, 1.0, 3.2), Vector3(0.0, 1.9, -0.6), WHITE) \
		.box(Vector3(1.9, 0.62, 0.9), Vector3(0.0, 1.7, 1.35), Palette.GLASS) \
		.box(Vector3(2.2, 0.14, 4.0), Vector3(0.0, 2.46, -0.25), MINT) \
		.box(Vector3(0.5, 0.1, 1.9), Vector3(1.25, 2.1, -0.6), ORANGE, Vector3(0.0, 0.0, -0.3)) \
		.box(Vector3(0.08, 0.7, 1.6), Vector3(1.06, 1.75, -0.6), TRIM) \
		.cylinder(0.75, 0.1, 1.2, 8, Vector3(0.0, 3.1, 0.5), Color(0.84, 0.6, 0.32)) \
		.blob(0.5, Vector3(0.0, 3.85, 0.5), WHITE, Vector3(1.0, 0.85, 1.0), 0.08) \
		.blob(0.3, Vector3(0.0, 4.25, 0.5), PINK, Vector3.ONE, 0.08)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.7, 0.24, 0.6, 8, Vector3(side * 0.65, 2.8, 1.35), STEEL, Vector3(PI * 0.5, 0.0, 0.0))
	_chevrons(kit, 0.95, -2.33, 1.9, 0.5)


static func removal(kit: ModelKit) -> void:
	_wheels(kit, 1.15, 1.85, 1.0, 0.42)
	_wheels(kit, 1.15, -1.6, 1.0, 0.42)
	kit \
		.box(Vector3(2.2, 0.4, 5.6), Vector3(0.0, 0.85, 0.0), TRIM) \
		.box(Vector3(2.2, 1.3, 1.4), Vector3(0.0, 1.6, 2.1), YELLOW) \
		.box(Vector3(2.0, 0.55, 0.9), Vector3(0.0, 1.95, 2.42), Palette.GLASS) \
		.box(Vector3(2.4, 2.3, 3.9), Vector3(0.0, 2.2, -0.75), WHITE) \
		.box(Vector3(2.46, 0.5, 3.5), Vector3(0.0, 2.1, -0.75), ORANGE) \
		.box(Vector3(2.0, 0.05, 3.2), Vector3(0.0, 3.37, -0.75), Color(0.8, 0.8, 0.78)) \
		.box(Vector3(1.7, 0.5, 0.8), Vector3(0.0, 3.6, 0.1), PANEL) \
		.box(Vector3(0.9, 0.7, 0.9), Vector3(-0.4, 3.7, -1.3), Color(0.45, 0.5, 0.66))
	for x: float in [-0.7, 0.0, 0.7]:
		kit.box(Vector3(0.56, 0.95, 0.5), Vector3(x, 1.2, -2.95), BIN)
		kit.box(Vector3(0.62, 0.12, 0.58), Vector3(x, 1.72, -2.95), YELLOW)
	_roof_lamp(kit, 2.3, 2.2)


static func bin_pod(kit: ModelKit) -> void:
	kit \
		.box(Vector3(1.3, 1.5, 1.2), Vector3(0.0, 0.95, 0.0), BIN) \
		.box(Vector3(1.46, 0.18, 1.4), Vector3(0.0, 1.78, 0.0), YELLOW) \
		.box(Vector3(0.9, 0.5, 0.06), Vector3(0.0, 1.05, 0.62), ORANGE) \
		.cylinder(0.4, 0.4, 0.2, 7, Vector3(0.6, 0.2, -0.5), Palette.RUBBER, AXLE) \
		.cylinder(0.4, 0.4, 0.2, 7, Vector3(-0.6, 0.2, -0.5), Palette.RUBBER, AXLE)


static func parcel(kit: ModelKit) -> void:
	_wheels(kit, 0.9, 1.15, 0.78, 0.32)
	_wheels(kit, 0.9, -1.15, 0.78, 0.32)
	kit \
		.box(Vector3(1.8, 0.5, 3.6), Vector3(0.0, 0.7, 0.0), GOLD) \
		.box(Vector3(1.84, 1.35, 2.4), Vector3(0.0, 1.55, -0.55), GOLD) \
		.box(Vector3(1.88, 0.3, 2.3), Vector3(0.0, 1.5, -0.55), Color(0.4, 0.26, 0.12)) \
		.box(Vector3(1.6, 0.6, 0.7), Vector3(0.0, 1.25, 1.0), Palette.GLASS) \
		.box(Vector3(0.8, 0.6, 0.8), Vector3(0.3, 2.5, -0.9), Color(0.78, 0.6, 0.38)) \
		.box(Vector3(0.6, 0.5, 0.6), Vector3(-0.45, 2.45, -0.3), Color(0.72, 0.54, 0.34)) \
		.box(Vector3(0.12, 0.62, 0.82), Vector3(0.3, 2.51, -0.9), Palette.SCRAP)
