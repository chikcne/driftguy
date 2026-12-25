class_name Clinkers
extends BiomeHazard

# The raiders of Hell: drivers burnt black who never stopped. What they are,
# when they come, and the one habit each has that its base kind does not.
# Brief: design/biomes/hell.md, section 4.
#
# The Backfire's nitro (_think_backfire), kept in Enemy.data as a Burn:
#
#   DRIVE --reloaded, 20 to 70 m off, the car ahead of it--> TELL (blue pops) --> NITRO (straight, a line of fire) --> DRIVE

const P := "hell_"
const CINDER_BIKE := P + "cinder_bike"
const SLAG_BUGGY := P + "slag_buggy"
const FURNACE := P + "furnace_truck"
const BACKFIRE := P + "backfire"
const BOMBER := P + "slag_bomber"
const TORCH := P + "torch_bike"
const DRUMMER := P + "piston_drummer"
const MOULD := P + "mould"
const MOULD_BUGGY := P + "mould_buggy"
# What the stalls of the Terminus roll out: slower to hatch, so that they can be smashed.
const PIT_MOULD := P + "pit_mould"
const PIT_MOULD_PAIR := P + "pit_mould_pair"
const PIT_MOULD_BUGGY := P + "pit_mould_buggy"
const PIT_MOULD_BACKFIRE := P + "pit_mould_backfire"
const CARRIER := P + "mould_carrier"
const CAMEL := P + "bone_camel"
const WORM := P + "slag_worm"
const ELDER := P + "elder_slag_worm"
const BEETLE := P + "ash_beetle"
const RIG := P + "hearth_rig"
const HAULER := P + "scrap_hauler"
const ASH_BIKE := P + "ash_bike"
const ASH_BUGGY := P + "ash_buggy"
const ASH_TRUCK := P + "ash_truck"
const ASH_BACKFIRE := P + "ash_backfire"

const CHAR := Color(0.13, 0.095, 0.105)
const CHAR_LIGHT := Color(0.25, 0.19, 0.2)
const SEAM := Color(1.0, 0.36, 0.07)
const WHITE_HOT := Color(1.0, 0.86, 0.6)
const BONE := Color(0.74, 0.62, 0.54)
const ASHEN := Color(0.78, 0.74, 0.77)

const WRECK_FIRE_RADIUS := 2.2
const WRECK_FIRE_SECONDS := 2.5
const FIRE_DAMAGE := 3.0
const TORCH_RADIUS := 2.8
const TORCH_SECONDS := 6.0
const TORCH_DAMAGE := 3.5
const PITCH_SECONDS := 5.0
const SHELL_SECONDS := 3.0
const BOMB_RADIUS := 1.2 # times the stock bomber's
const BOMB_SECONDS := 3.0
const SUMP_SECONDS := 8.0
const PIT_HATCH_SECONDS := 6.0
const BUGGY_MOULDS_FROM := 900.0
const RIG_PALL_EVERY := 4.0
const VENT_EVERY := 10.0
const ESCORT_FROM := 1200.0
const VENT_TELL := 0.8
const VENT_SECONDS := 1.5
const VENT_REACH := 8.0
const VENT_DAMAGE := 10.0

const NITRO_EVERY := 7.0
const NITRO_NEAR := 20.0
const NITRO_FAR := 70.0
const NITRO_FACING := deg_to_rad(30.0)
const NITRO_TELL := 0.5
const NITRO_SECONDS := 1.8
const NITRO_SPEED := 38.0
const NITRO_TURN := 0.4
const NITRO_FIRE := 1.5
const DRIVE := 0
const TELL := 1
const NITRO := 2

# [field, roster]: head-counts of field raiders, a row a minute; the last
# four come round again after midnight. sheet() adds the specialists due that
# minute, because the spawner counts all that is alive against a row.
const SHEET := [
	[4, [[CINDER_BIKE, 1.0]]],
	[10, [[CINDER_BIKE, 4.0], [SLAG_BUGGY, 1.0]]],
	[18, [[CINDER_BIKE, 3.0], [SLAG_BUGGY, 2.0], [BOMBER, 0.6]]],
	[26, [[CINDER_BIKE, 2.0], [SLAG_BUGGY, 3.0], [BOMBER, 0.8]]],
	[24, [[SLAG_BUGGY, 3.0], [FURNACE, 1.5], [BOMBER, 0.5]]],
	[34, [[CINDER_BIKE, 5.0], [SLAG_BUGGY, 1.0], [BOMBER, 0.9]]],
	[30, [[CINDER_BIKE, 2.0], [BACKFIRE, 2.0], [BOMBER, 0.6]]],
	[40, [[CINDER_BIKE, 3.0], [SLAG_BUGGY, 2.0], [BACKFIRE, 1.0], [BOMBER, 0.7]]],
	[36, [[SLAG_BUGGY, 2.0], [FURNACE, 2.0], [BACKFIRE, 2.0]]],
	[48, [[CINDER_BIKE, 5.5], [SLAG_BUGGY, 2.0], [BOMBER, 1.1]]],
	[54, [[CINDER_BIKE, 3.0], [SLAG_BUGGY, 2.0], [FURNACE, 1.0], [BACKFIRE, 1.0]]],
	[46, [[SLAG_BUGGY, 3.0], [FURNACE, 2.0], [BOMBER, 0.7]]],
	[50, [[CINDER_BIKE, 3.0], [BACKFIRE, 2.0], [BOMBER, 0.7]]],
	[56, [[CINDER_BIKE, 4.0], [SLAG_BUGGY, 2.0], [FURNACE, 1.0], [BOMBER, 0.8]]],
	[40, [[SLAG_BUGGY, 2.0], [FURNACE, 2.0], [BACKFIRE, 2.0]]],
	[58, [[CINDER_BIKE, 5.5], [SLAG_BUGGY, 2.0], [BOMBER, 1.1]]],
	[64, [[CINDER_BIKE, 3.0], [SLAG_BUGGY, 2.0], [BACKFIRE, 2.0], [BOMBER, 0.8]]],
	[54, [[SLAG_BUGGY, 3.0], [FURNACE, 2.0], [BACKFIRE, 1.0], [BOMBER, 0.7]]],
	[66, [[CINDER_BIKE, 4.0], [SLAG_BUGGY, 2.0], [FURNACE, 1.0], [BACKFIRE, 1.0]]],
	[60, [[CINDER_BIKE, 3.0], [BACKFIRE, 3.0]]],
	[70, [[CINDER_BIKE, 5.0], [SLAG_BUGGY, 2.0], [BOMBER, 1.2]]],
	[62, [[SLAG_BUGGY, 2.0], [FURNACE, 2.0], [BACKFIRE, 2.0]]],
	[70, [[CINDER_BIKE, 3.0], [SLAG_BUGGY, 2.0], [FURNACE, 1.0], [BACKFIRE, 2.0]]],
	[64, [[CINDER_BIKE, 4.0], [BACKFIRE, 2.0], [BOMBER, 1.0]]],
	[70, [[CINDER_BIKE, 5.5], [SLAG_BUGGY, 2.0], [FURNACE, 1.0]]],
	[62, [[SLAG_BUGGY, 3.0], [FURNACE, 2.0], [BACKFIRE, 2.0], [BOMBER, 0.7]]],
	[70, [[CINDER_BIKE, 3.0], [SLAG_BUGGY, 2.0], [BACKFIRE, 2.0], [BOMBER, 0.8]]],
	[56, [[FURNACE, 2.0], [BACKFIRE, 3.0]]],
	[64, [[CINDER_BIKE, 4.0], [SLAG_BUGGY, 2.0], [FURNACE, 1.0], [BACKFIRE, 2.0]]],
	[36, [[CINDER_BIKE, 1.0]]],
	[60, [[CINDER_BIKE, 3.0], [SLAG_BUGGY, 2.0], [BACKFIRE, 2.0], [BOMBER, 0.8]]],
	[70, [[CINDER_BIKE, 5.0], [SLAG_BUGGY, 2.0], [FURNACE, 1.0], [BACKFIRE, 1.0]]],
	[60, [[SLAG_BUGGY, 3.0], [FURNACE, 2.0], [BACKFIRE, 2.0]]],
	[70, [[CINDER_BIKE, 4.0], [BACKFIRE, 3.0], [BOMBER, 1.0]]],
]
const LOOP := 4
const FIELD_MOST := 88.0 # field and specialists together: the rest of the hundred is for packs

var fires: HellFires
var pall: Pall
var lights: HellLights
var beat: HellBeat
var nitros := 0 # for the tools
var _bombers := {} # live Slag Bombers -> where each was last seen
var _ctx: BiomeContext


class Burn:
	extends RefCounted
	var state := DRIVE
	var timer := 0.0
	var reload := 3.0
	var heading := 0.0
	var laid := 0.0
	var pops := 0


class Vents:
	extends RefCounted
	var timer := 5.0
	var laid := 0.0


# --- what they are ---

func variants() -> Array:
	# Charred black, seams like coals, over every stock body.
	var black := {
		Palette.RAIDER_RED: CHAR, Palette.RUST: CHAR, Palette.RUST_DARK: Color(0.08, 0.06, 0.07), Palette.RAIDER_YELLOW: SEAM,
		SpecialRaiders.BOMBER_ORANGE: CHAR, SpecialRaiders.BOMBER_STRIPE: SEAM, SpecialRaiders.DRUMMER_CRIMSON: Color(0.4, 0.08, 0.05),
		SpecialRaiders.CARRIER_TEAL: CHAR_LIGHT, SpecialRaiders.CARRIER_DARK: CHAR,
	}
	var ash := {
		Palette.RAIDER_RED: ASHEN, Palette.RUST: ASHEN, Palette.RUST_DARK: Color(0.5, 0.46, 0.5), Palette.RAIDER_YELLOW: Color(1.0, 0.93, 0.9),
	}
	var seam := BiomeProps._self_lit(SEAM, 0.9)
	var white := BiomeProps._self_lit(WHITE_HOT, 1.0)
	return [
		{
			"id": CINDER_BIKE, "of": "bike", "name": "Cinder Bikes", "hp": 1.25, "speed": 1.04, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.14, 0.14, 1.6), Vector3(0.0, 0.62, 0.0), seam)
				kit.box(Vector3(0.3, 0.5, 0.3), Vector3(0.0, 0.95, -0.35), CHAR_LIGHT),
			"glows": [[Vector3(0.0, 0.5, -0.8), SEAM, 0.8]],
		},
		{
			"id": SLAG_BUGGY, "of": "buggy", "name": "Slag Buggies", "hp": 1.308, "front_armor": 1.444, "mass": 1.333, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(2.3, 0.75, 0.35), Vector3(0.0, 0.65, 1.75), BONE, Vector3(-0.3, 0.0, 0.0))
				for n in 4:
					kit.box(Vector3(0.2, 0.3, 0.7), Vector3(-0.84 + 0.56 * float(n), 0.45, 2.0), BONE)
				kit.box(Vector3(1.6, 0.4, 1.2), Vector3(0.0, 1.4, -0.6), CHAR_LIGHT, Vector3(0.1, 0.0, 0.08))
				kit.box(Vector3(1.9, 0.12, 0.14), Vector3(0.0, 1.15, 0.7), seam)
				kit.box(Vector3(0.12, 0.12, 2.4), Vector3(0.92, 0.85, -0.1), seam)
				kit.box(Vector3(0.12, 0.12, 2.4), Vector3(-0.92, 0.85, -0.1), seam),
			"glows": [[Vector3(0.0, 1.2, 0.2), SEAM, 1.2]],
		},
		{
			"id": FURNACE, "of": "truck", "name": "Furnace Trucks", "hp": 1.364, "speed": 1.053, "damage": 1.11, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(2.4, 1.6, 2.4), Vector3(0.0, 2.1, -1.3), CHAR)
				kit.box(Vector3(1.9, 0.2, 1.9), Vector3(0.0, 2.92, -1.3), white)
				kit.box(Vector3(2.5, 0.5, 0.2), Vector3(0.0, 2.0, -0.05), seam)
				for n in 3:
					kit.box(Vector3(0.25, 1.9, 0.25), Vector3(1.25, 2.2, -2.2 + 0.9 * float(n)), CHAR_LIGHT)
					kit.box(Vector3(0.25, 1.9, 0.25), Vector3(-1.25, 2.2, -2.2 + 0.9 * float(n)), CHAR_LIGHT),
			"glows": [[Vector3(0.0, 3.1, -1.3), Color(1.0, 0.55, 0.16), 3.0]],
		},
		{
			"id": BACKFIRE, "of": "interceptor", "name": "Backfires", "hp": 1.167, "colors": black, "tint": Color(0.42, 0.36, 0.4),
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.7, 0.4, 0.9), Vector3(0.0, 0.62, -2.1), white)
				kit.box(Vector3(1.7, 0.1, 0.12), Vector3(0.0, 0.85, 1.9), seam)
				kit.box(Vector3(0.1, 0.1, 3.2), Vector3(0.95, 0.75, 0.0), seam)
				kit.box(Vector3(0.1, 0.1, 3.2), Vector3(-0.95, 0.75, 0.0), seam),
			"glows": [[Vector3(0.0, 0.65, -2.4), WHITE_HOT, 1.4]],
			"think": _think_backfire,
		},
		{
			# Its blast leaves slag burning: update().
			"id": BOMBER, "of": "bomber", "name": "Slag Bombers", "hp": 1.18, "traits": {"blast_radius": DevTuning.bomber_blast_radius * BOMB_RADIUS}, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.cylinder(1.9, 1.3, 1.2, 9, Vector3(0.0, 1.7, -0.35), CHAR_LIGHT)
				kit.cylinder(1.6, 1.6, 0.16, 9, Vector3(0.0, 2.34, -0.35), white),
			"glows": [[Vector3(0.0, 2.5, -0.35), Color(1.0, 0.55, 0.16), 2.0]],
			"think": _think_bomber,
		},
		{
			# Its bottle burns longer: petrol().
			"id": TORCH, "of": "firebike", "name": "Torch Bikes", "hp": 1.286, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.14, 0.14, 1.5), Vector3(0.35, 1.5, -0.5), BONE, Vector3(-0.7, 0.0, 0.0))
				kit.box(Vector3(0.35, 0.45, 0.35), Vector3(0.35, 2.05, -1.0), white),
			"glows": [[Vector3(0.35, 2.1, -1.0), Color(1.0, 0.55, 0.16), 1.6]],
		},
		{
			"id": DRUMMER, "of": "drummer", "name": "Piston Drummers", "hp": 1.308, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(1.9, 0.9, 1.6), Vector3(0.0, 2.6, -0.5), CHAR)
				kit.cylinder(1.7, 1.7, 1.5, 9, Vector3(0.0, 3.7, -0.5), CHAR_LIGHT)
				kit.cylinder(2.3, 2.3, 0.4, 9, Vector3(0.0, 4.4, -0.5), BONE)
				kit.cylinder(1.8, 1.8, 0.2, 9, Vector3(0.0, 3.2, -0.5), white),
			"glows": [[Vector3(0.0, 3.4, -0.5), Color(1.0, 0.5, 0.14), 2.6]],
			"think": _think_drummer,
		},
		{
			"id": MOULD, "of": "pod", "name": "Casting Moulds", "traits": {"hatches": CINDER_BIKE}, "colors": black,
			"glows": [[Vector3(0.0, 1.2, 0.0), SEAM, 1.8]],
			"think": _think_mould,
		},
		{
			"id": MOULD_BUGGY, "of": MOULD, "name": "Casting Moulds", "traits": {"hatches": SLAG_BUGGY, "hatch_count": 1.0},
			"glows": [[Vector3(0.0, 1.2, 0.0), WHITE_HOT, 2.2]],
			"think": _think_mould,
		},
		_pit_mould(PIT_MOULD, CINDER_BIKE, 3.0),
		_pit_mould(PIT_MOULD_PAIR, CINDER_BIKE, 2.0),
		_pit_mould(PIT_MOULD_BUGGY, SLAG_BUGGY, 2.0),
		_pit_mould(PIT_MOULD_BACKFIRE, BACKFIRE, 1.0),
		{
			"id": CARRIER, "of": "carrier", "name": "Mould Carriers", "hp": 1.25, "traits": {"pod": MOULD}, "colors": black,
			"glows": [[Vector3(0.0, 2.4, -1.4), SEAM, 2.4]],
			"think": _think_carrier,
		},
		{
			# What it spits is burning pitch: spit().
			"id": CAMEL, "of": "camel", "name": "Bone Camels", "hp": 1.263, "tint": Color(0.95, 0.84, 0.82),
			"colors": {},
			"parts": func(kit: ModelKit) -> void:
				for n in 5:
					var z := 1.0 - 0.55 * float(n)
					kit.box(Vector3(1.9 - 0.12 * absf(float(n) - 2.0), 0.14, 0.16), Vector3(0.0, 3.25, z), BONE)
					kit.box(Vector3(0.14, 1.2, 0.16), Vector3(0.95, 2.7, z), BONE)
					kit.box(Vector3(0.14, 1.2, 0.16), Vector3(-0.95, 2.7, z), BONE)
				kit.box(Vector3(1.4, 0.9, 2.2), Vector3(0.0, 2.6, -0.1), BiomeProps._self_lit(Color(0.75, 0.16, 0.05), 0.7)),
			"glows": [[Vector3(0.0, 2.9, 0.0), SEAM, 2.8]],
		},
		{
			"id": WORM, "of": "worm", "name": "Slag Worms", "hp": 1.267, "tint": Color(0.36, 0.26, 0.27),
			"glows": [[Vector3(0.0, 1.5, 0.0), SEAM, 4.0]],
			"traits": {"up_seconds": 4.0, "breached": _breached.bind(3.5)},
		},
		{
			"id": ELDER, "of": "elderworm", "name": "The Elder Slag Worm", "hp": 1.263, "tint": Color(0.36, 0.26, 0.27),
			"glows": [[Vector3(0.0, 2.5, 0.0), SEAM, 7.0]],
			"traits": {"up_seconds": 4.0, "breached": _breached.bind(5.0)},
		},
		{
			"id": BEETLE, "of": "scarab", "name": "Ash Beetles", "speed": 1.07, "mass": 1.3, "tint": Color(0.62, 0.57, 0.6),
		},
		{
			"id": RIG, "of": "rig", "name": "Hearth Rig", "hp": 1.278, "scrap": 1.333, "colors": black,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(3.2, 2.4, 4.6), Vector3(0.0, 3.0, -3.0), CHAR)
				kit.box(Vector3(2.4, 1.3, 0.3), Vector3(0.0, 3.0, -5.35), white)
				kit.box(Vector3(3.3, 0.24, 4.7), Vector3(0.0, 2.2, -3.0), seam)
				for side: float in [-1.0, 1.0]:
					kit.cylinder(0.95, 1.3, 3.0, 8, Vector3(0.9 * side, 5.4, -2.0), CHAR_LIGHT)
					kit.cylinder(1.5, 0.95, 0.5, 8, Vector3(0.9 * side, 7.0, -2.0), CHAR)
					kit.box(Vector3(0.2, 0.7, 2.8), Vector3(1.66 * side, 3.3, -3.0), CHAR_LIGHT)
				kit.box(Vector3(3.6, 1.2, 0.5), Vector3(0.0, 1.0, 5.5), BONE, Vector3(-0.25, 0.0, 0.0)),
			"glows": [[Vector3(0.0, 3.0, -5.6), WHITE_HOT, 3.4], [Vector3(0.9, 7.2, -2.0), SEAM, 2.0], [Vector3(-0.9, 7.2, -2.0), SEAM, 2.0]],
			"think": _think_rig,
		},
		{"id": HAULER, "of": "hoarder", "name": "Scrap Hauler", "glows": [[Vector3(0.0, 2.2, -0.9), Color(1.0, 0.8, 0.3), 2.4]]},
		# The rekindled: ash-white, and worth nothing. Trucks and Backfires keep
		# their own looks, because only eight can be drawn at once.
		{"id": ASH_BIKE, "of": "bike", "name": "Rekindled", "hp": 1.25, "speed": 1.04, "colors": ash, "glows": [[Vector3(0.0, 0.8, 0.0), Color(0.9, 0.88, 1.0), 1.0]]},
		{"id": ASH_BUGGY, "of": "buggy", "name": "Rekindled", "hp": 1.308, "front_armor": 1.444, "mass": 1.333, "colors": ash, "glows": [[Vector3(0.0, 1.2, 0.0), Color(0.9, 0.88, 1.0), 1.4]]},
		{"id": ASH_TRUCK, "of": FURNACE, "name": "Rekindled", "glows": [[Vector3(0.0, 2.0, 0.0), Color(0.9, 0.88, 1.0), 3.0]]},
		{"id": ASH_BACKFIRE, "of": BACKFIRE, "name": "Rekindled", "glows": [[Vector3(0.0, 0.9, 0.0), Color(0.9, 0.88, 1.0), 1.8]], "think": _think_backfire},
	]


func _pit_mould(id: String, hatches: String, count: float) -> Dictionary:
	return {
		"id": id, "of": MOULD, "name": "Casting Moulds", "hp": 1.6, "scale": 1.25, "traits": {"hatches": hatches, "hatch_count": count},
		"glows": [[Vector3(0.0, 1.4, 0.0), SEAM if hatches == CINDER_BIKE else WHITE_HOT, 2.8]],
		"think": _think_pit_mould,
	}


static func is_pit_mould(e: EnemySystem.Enemy) -> bool:
	return (e.spec as EnemySystem.EnemySpec).id.begins_with(PIT_MOULD)


static func rekindles() -> Dictionary:
	return {CINDER_BIKE: ASH_BIKE, SLAG_BUGGY: ASH_BUGGY, FURNACE: ASH_TRUCK, BACKFIRE: ASH_BACKFIRE}


# How each stands up to the sump pools.
static func weights() -> Dictionary:
	return {
		CINDER_BIKE: LavaTide.LIGHT, TORCH: LavaTide.LIGHT, ASH_BIKE: LavaTide.LIGHT,
		SLAG_BUGGY: LavaTide.MEDIUM, ASH_BUGGY: LavaTide.MEDIUM, BACKFIRE: LavaTide.MEDIUM, ASH_BACKFIRE: LavaTide.MEDIUM, BOMBER: LavaTide.MEDIUM,
		CAMEL: LavaTide.MEDIUM, Stoker.ID: LavaTide.MEDIUM, Stoker.RING_ID: LavaTide.MEDIUM,
		FURNACE: LavaTide.HEAVY, ASH_TRUCK: LavaTide.HEAVY, DRUMMER: LavaTide.HEAVY, CARRIER: LavaTide.HEAVY, HAULER: LavaTide.HEAVY, RIG: LavaTide.HEAVY,
		MOULD: LavaTide.OF_THE_LAVA, MOULD_BUGGY: LavaTide.OF_THE_LAVA, WORM: LavaTide.OF_THE_LAVA, ELDER: LavaTide.OF_THE_LAVA, BEETLE: LavaTide.OF_THE_LAVA,
	}


# --- when they come ---

static func quotas() -> Array:
	return [
		{"kind": Stoker.ID, "from": 90.0, "count": [1, 4], "full_at": 900.0, "respawn": 14.0, "warn": "stoker"},
		{"kind": TORCH, "from": 150.0, "count": [2, 6], "full_at": 720.0, "respawn": 5.0},
		{"kind": DRUMMER, "from": 240.0, "count": [1, 2], "full_at": 720.0, "respawn": 20.0, "warn": "drummer"},
		{"kind": CARRIER, "from": 330.0, "count": [1, 2], "full_at": 660.0, "respawn": 24.0, "warn": "carrier"},
		{"kind": CAMEL, "from": 720.0, "count": [1, 3], "full_at": 1080.0, "respawn": 16.0, "warn": "herd"},
		{"kind": WORM, "from": 740.0, "count": [1, 2], "full_at": 1200.0, "respawn": 22.0, "warn": "worm", "warn_always": true},
	]


static func events() -> Array:
	return [
		{"id": "scrap_hauler", "first": 105.0, "every": "hoarder_interval", "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": HAULER, "only_one": true, "approach": "ahead", "distance": 92.0},
		]},
		{"id": "war_party", "first": 65.0, "every": "war_party_interval", "warn": 4.0, "packs": [
			{"icon": "party", "kind": CINDER_BIKE, "size": [4, 14], "grow": 60.0, "spread": 0.22, "approach": "across"},
			{"icon": "fire", "kind": TORCH, "from": 150.0, "size": [3, 6], "grow": 240.0, "grow_from": 150.0, "spread": 0.22, "approach": "across"},
			{"icon": "pursuit", "kind": BACKFIRE, "from": 360.0, "size": [3, 6], "grow": 240.0, "grow_from": 360.0, "spread": 0.22, "approach": "behind"},
			{"icon": "ring", "kind": Stoker.RING_ID, "from": 600.0, "size": [3, 4], "grow": 480.0, "grow_from": 600.0, "spread": 0.9, "approach": "ahead"},
		]},
		{"id": "boss", "first": 180.0, "every": "boss_interval", "warn": 6.0, "packs": [
			{"icon": "boss", "kind": RIG, "big": true},
			{"icon": "elder", "kind": ELDER, "from": 720.0, "big": true},
		]},
		{"id": "swarm", "first": 765.0, "every": "swarm_interval", "warn": 3.5, "packs": [
			{
				"icon": "swarm", "kind": BEETLE, "size": [12, 22], "grow": 30.0, "grow_from": 765.0,
				"approach": "across", "column": true, "distance": 95.0,
			},
		]},
	]


static func sheet(specials: Array) -> Array:
	var out := []
	for minute in SHEET.size():
		out.append([minf(FIELD_MOST, float(SHEET[minute][0]) + _specials_at(specials, float(minute) * 60.0)), SHEET[minute][1]])
	return out


# How many specialists the quotas keep up at a time, but for the worms, which
# are under the ground and not in the field's count.
static func _specials_at(specials: Array, time_s: float) -> float:
	var heads := 0.0
	for quota: Dictionary in specials:
		if quota["kind"] == WORM or time_s < float(quota["from"]):
			continue
		var grown := clampf((time_s - float(quota["from"])) / maxf(1.0, float(quota["full_at"]) - float(quota["from"])), 0.0, 1.0)
		heads += floorf(lerpf(float(quota["count"][0]), float(quota["count"][1]), grown) + 0.001)
	return heads


# --- habits ---

func enter(ctx: BiomeContext) -> void:
	_ctx = ctx
	_bombers.clear()
	nitros = 0


func build(ctx: BiomeContext) -> void:
	_ctx = ctx


func _think_backfire(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	if not (e.data is Burn):
		var fresh := Burn.new()
		fresh.reload = randf_range(2.0, NITRO_EVERY)
		e.data = fresh
	var b: Burn = e.data
	var held := e.net_timer > 0.0 or e.seize_timer > 0.0
	b.timer -= dt
	var tail_x := e.x - sin(e.heading) * 2.4
	var tail_z := e.z - cos(e.heading) * 2.4
	match b.state:
		DRIVE:
			b.reload -= dt
			if b.reload > 0.0 or held or e.blind > 0.4:
				return
			var dx := ctx.car.x - e.x
			var dz := ctx.car.z - e.z
			var away := sqrt(dx * dx + dz * dz)
			if away > NITRO_NEAR and away < NITRO_FAR and absf(SimMath.wrap_angle(atan2(dx, dz) - e.heading)) < NITRO_FACING:
				b.state = TELL
				b.timer = NITRO_TELL
				b.pops = 0
		TELL:
			if held:
				b.state = DRIVE
				b.reload = 2.0
				return
			if b.pops < 2 and b.timer < NITRO_TELL - 0.24 * float(b.pops):
				b.pops += 1
				ctx.audio.play(HellSounds.CHUFF, ctx.loudness(e.x, e.z) * 0.9, 1.7)
				ctx.gibs.sparks(tail_x, ctx.ground(tail_x, tail_z) + 0.6, tail_z, 5, 9.0, 0.0, 0.0)
			if b.timer <= 0.0:
				nitros += 1
				b.state = NITRO
				b.timer = NITRO_SECONDS
				b.heading = e.heading
				b.laid = 0.0
				ctx.audio.play(HellSounds.ROAR, ctx.loudness(e.x, e.z) * 0.8, 1.5)
		NITRO:
			var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
			var began := NITRO_SECONDS - b.timer
			if b.timer <= 0.0 or held or e.blind > 0.85:
				b.state = DRIVE
				b.reload = NITRO_EVERY
				return
			if began > 0.35 and speed < NITRO_SPEED * 0.45:
				# It has hit something that did not give.
				ctx.hurt_enemy(e, e.max_hp * 2.0)
				return
			var want := atan2(ctx.car.x - e.x, ctx.car.z - e.z)
			var most := e.spec.turn * NITRO_TURN * dt
			b.heading += clampf(SimMath.wrap_angle(want - b.heading), -most, most)
			e.heading = b.heading
			var pace := lerpf(maxf(speed, 20.0), NITRO_SPEED, SimMath.saturate(began / 0.3))
			e.vx = sin(b.heading) * pace
			e.vz = cos(b.heading) * pace
			b.laid += pace * dt
			if b.laid > 3.4:
				b.laid = 0.0
				fires.add(tail_x, tail_z, 1.7, NITRO_FIRE, FIRE_DAMAGE, "backfire")


func _think_bomber(e: EnemySystem.Enemy, _dt: float, _c: BiomeContext) -> void:
	_bombers[e] = Vector2(e.x, e.z)


# The piston falls on the Beat: slow and weak early, relentless late.
func _think_drummer(e: EnemySystem.Enemy, _dt: float, _c: BiomeContext) -> void:
	e.mon_timer = 0.0 if beat.struck and not beat.misfired else maxf(e.mon_timer, 0.3)


# A casting mould cools faster than a stock pod hatches: 2.6 s for 3.5.
func _think_mould(e: EnemySystem.Enemy, dt: float, _c: BiomeContext) -> void:
	if e.seize_timer <= 0.0:
		e.mon_timer -= dt * 0.35


# Six seconds from the stall to the hatching.
func _think_pit_mould(e: EnemySystem.Enemy, dt: float, _c: BiomeContext) -> void:
	e.mon_timer = minf(DevTuning.pod_hatch_seconds, e.mon_timer + dt * (1.0 - DevTuning.pod_hatch_seconds / PIT_HATCH_SECONDS))


# From 15:00 one mould in three is cast as a buggy.
func _think_carrier(e: EnemySystem.Enemy, _dt: float, ctx: BiomeContext) -> void:
	if e.data == null:
		e.data = true
		(e.spec as EnemySystem.EnemySpec).traits["pod"] = MOULD_BUGGY if ctx.time >= BUGGY_MOULDS_FROM and randf() < 0.34 else MOULD


func _breached(e: EnemySystem.Enemy, radius: float) -> void:
	Lava.add_slag(e.x, e.z, radius, SUMP_SECONDS, "worm_sump")
	pall.light_at(e.x, e.z, radius)


# A curtain of Pall behind it for as long as it lives, and every so often a
# gout of flame out of both flanks: not the moment to ram it from the side.
func _think_rig(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	if not (e.data is Vents):
		e.data = Vents.new()
		if ctx.time >= ESCORT_FROM: # and then it does not come alone
			ctx.spawn(DRUMMER, e.x - sin(e.heading) * 14.0, e.z - cos(e.heading) * 14.0, e.heading)
	var v: Vents = e.data
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	v.laid += speed * dt
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	if v.laid >= RIG_PALL_EVERY and e.blind < 0.6:
		v.laid = 0.0
		pall.lay(e.x - fx * 7.5, e.z - fz * 7.5, null, 3.6)
	v.timer -= dt
	if v.timer <= -VENT_SECONDS:
		v.timer = VENT_EVERY - VENT_SECONDS
	if v.timer <= 0.0:
		var venting := -v.timer
		for side: float in [-1.0, 1.0]:
			var ox := fz * side
			var oz := -fx * side
			if randf() < 0.8:
				var along := randf_range(-4.5, -1.5)
				ctx.smoke.emit(
					SmokeSystem.PUFF_FIRE, e.x + fx * along + ox * 1.8, ctx.ground(e.x, e.z) + 2.0, e.z + fz * along + oz * 1.8,
					ox * 16.0 + e.vx, randf_range(-1.0, 1.0), oz * 16.0 + e.vz, 0.8, 1.9, 0.5, 0.95, 2.6,
				)
			var rx := ctx.car.x - e.x
			var rz := ctx.car.z - e.z
			var out := rx * ox + rz * oz
			var down := rx * fx + rz * fz
			if out > 0.0 and out < VENT_REACH + 1.5 and down > -7.0 and down < 1.5:
				ctx.burn_car(VENT_DAMAGE * dt, "rig_vent")
		if venting < dt * 1.5:
			ctx.audio.play(HellSounds.ROAR, ctx.loudness(e.x, e.z) * 0.8, 1.0)
		pall.light_at(e.x + fz * 6.0 - fx * 3.0, e.z - fx * 6.0 - fz * 3.0, 2.0)
		pall.light_at(e.x - fz * 6.0 - fx * 3.0, e.z + fx * 6.0 - fz * 3.0, 2.0)


# --- what they leave ---

func update(_dt: float, ctx: BiomeContext) -> void:
	_ctx = ctx
	for bomber: EnemySystem.Enemy in _bombers.keys():
		if bomber.life == EnemySystem.LIFE_ACTIVE and not bomber.gone:
			continue
		var at: Vector2 = _bombers[bomber]
		_bombers.erase(bomber)
		if not bomber.gone and ctx.distance_to_car(at.x, at.y) < 120.0:
			var reach := DevTuning.bomber_blast_radius * BOMB_RADIUS
			for n in 5:
				var a := TAU * float(n) / 5.0
				var out := 0.0 if n == 0 else reach * 0.55
				fires.add(at.x + sin(a) * out, at.y + cos(a) * out, reach * 0.42, BOMB_SECONDS, FIRE_DAMAGE, "slag")


# A wreck has come to rest.
func on_wreck_settled(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var burning := e.burn_timer > 0.0
	if burning:
		pall.light_at(e.x, e.z, 2.0)
	var taken := pall.take_wreck(e)
	match (e.spec as EnemySystem.EnemySpec).id:
		CINDER_BIKE:
			if not taken and ctx.distance_to_car(e.x, e.z) < 90.0:
				fires.add(e.x, e.z, WRECK_FIRE_RADIUS, WRECK_FIRE_SECONDS, FIRE_DAMAGE, "cinder")
		RIG:
			ctx.combat.drop_pickup("repair", e.x + 3.0, e.z, 1, DevTuning.repair_crate_value)
			pall.light_at(e.x, e.z, 8.0)


func petrol(x: float, z: float, ctx: BiomeContext) -> void:
	fires.add(x, z, TORCH_RADIUS, TORCH_SECONDS, TORCH_DAMAGE, "molotov")
	ctx.audio.play(HellSounds.CHUFF, ctx.loudness(x, z), 0.8)


func spit(x: float, z: float, radius: float, ctx: BiomeContext) -> void:
	fires.add(x, z, radius, PITCH_SECONDS, TORCH_DAMAGE, "pitch")
	ctx.audio.monster_splat(ctx.loudness(x, z) * 0.8)


func draw(time_s: float, ctx: BiomeContext) -> void:
	for e in ctx.enemies.active:
		if not SimMath.in_view(e.x, e.z, 8.0):
			continue
		if e.data is Burn:
			var b: Burn = e.data
			if b.state == DRIVE:
				continue
			var x := e.x - sin(e.heading) * 2.6
			var z := e.z - cos(e.heading) * 2.6
			var y := ctx.ground(x, z) + 0.7
			if b.state == TELL:
				var pop := absf(sin(b.timer / 0.24 * PI))
				lights.glow(x, y, z, Color(0.35, 0.6, 1.0) * (0.6 + 1.6 * pop), 2.0 + 3.0 * pop)
			else:
				lights.glow(x, y, z, Color(1.0, 0.66, 0.3) * 1.6, 4.5 + sin(time_s * 50.0))
		elif e.data is Vents:
			var v: Vents = e.data
			if v.timer < VENT_TELL:
				var heat := 1.0 if v.timer <= 0.0 else 1.0 - v.timer / VENT_TELL
				for side: float in [-1.0, 1.0]:
					var ox := cos(e.heading) * side
					var oz := -sin(e.heading) * side
					var bx := e.x - sin(e.heading) * 3.0 + ox * 1.8
					var bz := e.z - cos(e.heading) * 3.0 + oz * 1.8
					lights.glow(bx, ctx.ground(bx, bz) + 3.2, bz, Color(1.0, 0.9, 0.7) * (1.6 * heat), 3.5 * heat)
					lights.pool(bx + ox * 4.5, bz + oz * 4.5, 5.0, Color(1.0, 0.4, 0.1) * (0.8 * heat))
