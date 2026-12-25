class_name SuburbProps
extends RefCounted

# The Suburban zone's own scenery: bungalows, fences, the Highway's trucks and
# toll islands, the Watch's barricades. Biome.own_props() of both the Suburban
# zone and the Highway it opens on. Models face +Z (their street side) and
# are no taller than 4.4 m, so that a house never hides much of the ground
# behind it from the camera.

const HIVIS := Color(0.86, 0.93, 0.16)
const HIVIS_ORANGE := Color(1.0, 0.45, 0.08)
const WHITE := Color(0.93, 0.92, 0.88)
const ASPHALT := Color(0.2, 0.2, 0.23)
const CONCRETE := Color(0.68, 0.66, 0.62)
const CONCRETE_DARK := Color(0.5, 0.49, 0.47)
const BRICK := Color(0.62, 0.3, 0.24)
const SHINGLE := Color(0.5, 0.25, 0.2)
const SHINGLE_GREY := Color(0.36, 0.37, 0.42)
const SHINGLE_GREEN := Color(0.3, 0.42, 0.36)
const SIDING_CREAM := Color(0.86, 0.8, 0.66)
const SIDING_BLUE := Color(0.62, 0.74, 0.8)
const SIDING_PINK := Color(0.85, 0.66, 0.6)
const WOOD := Color(0.56, 0.42, 0.3)
const CHARRED := Color(0.16, 0.14, 0.14)
const STEEL := Color(0.3, 0.31, 0.34)
const STEEL_DARK := Color(0.17, 0.18, 0.2)
const HEDGE := Color(0.3, 0.46, 0.22)
const HEDGE_LIGHT := Color(0.42, 0.56, 0.28)
const SIGN_GREEN := Color(0.12, 0.42, 0.26)
const FIRE := Color(1.0, 0.62, 0.18, 0.1) # self-lit

const HOUSE_RADIUS := 4.0 # two circles this size, HOUSE_SPREAD either side of its middle
const HOUSE_SPREAD := 1.6
const RUIN_RADIUS := 4.3
const SHED_RADIUS := 1.7
const SKIP_RADIUS := 1.9
const GARAGE_RADIUS := 2.7 # the lock-up that fills a gap in the Inner Ring
const MOUND_RADIUS := 1.9
const TOLL_RADIUS := 1.0
const PUMP_RADIUS := 0.8
const CAB_RADIUS := 1.7
const TRAILER_RADIUS := 1.5
const TRAILER_SPACING := 2.8
const FENCE_LENGTH := 8.4
const BARRICADE_RADIUS := 1.3

static var _defs := {}


static func defs() -> Dictionary:
	if not _defs.is_empty():
		return _defs
	var none := Props._no_colliders()
	var plain := func(name: String, mesh: ArrayMesh, shadow: bool = true) -> Props.PropDef:
		return Props.PropDef.new(name, mesh, none, 1.0, 1.0, shadow, 0.0, null, null, false)
	_defs = {
		"houseA": plain.call("houseA", house_gable(SIDING_CREAM, SHINGLE)),
		"houseB": plain.call("houseB", house_hip(SIDING_BLUE, SHINGLE_GREY)),
		"houseC": plain.call("houseC", house_garage(SIDING_PINK, SHINGLE_GREEN)),
		"shell": plain.call("shell", shell()),
		"ruin": plain.call("ruin", ruin()),
		"slab": plain.call("slab", slab(), false),
		"lockup": plain.call("lockup", lockup()),
		"mound": plain.call("mound", mound()),
		"shed": plain.call("shed", shed()),
		"hedgeRow": plain.call("hedgeRow", hedge_row(), false),
		"cab": plain.call("cab", cab()),
		"trailer": plain.call("trailer", trailer(false)),
		"tanker": plain.call("tanker", trailer(true)),
		"tollIsland": plain.call("tollIsland", toll_island()),
		"barricade": plain.call("barricade", barricade()),
		"skip": plain.call("skip", skip()),
		"pump": plain.call("pump", pump()),
		"gantry": plain.call("gantry", gantry()),
		"chevrons": plain.call("chevrons", chevrons(1.0)),
		"chevronsL": plain.call("chevronsL", chevrons(-1.0)),
		"watchSign": plain.call("watchSign", watch_sign()),
		"turnArrow": plain.call("turnArrow", turn_arrow(1.0), false),
		"turnArrowL": plain.call("turnArrowL", turn_arrow(-1.0), false),
		"lamp": Props.PropDef.new("lamp", BiomeProps._street_lamp(ModelKit.new(), 0.0), Props._solid(0.3), 1.0, 1.0, true, 0.1, Props._stalk(0.15, 5.2, 0.22), Props.RootSpec.new(10.0, 5.0)),
		"deck": plain.call("deck", deck()),
		"waterTower": plain.call("waterTower", water_tower()),
		"crossing": plain.call("crossing", crossing_post()),
		"platform": plain.call("platform", platform()),
		# Things the car knocks about: they weigh next to nothing.
		"bin": Props.PropDef.new("bin", bin(), Props._solid(0.45), 1.0, 1.0, true, 0.0, Props._stalk(0.05, 1.1, 0.4)),
		# A garden fence panel: the car, or anything heavy, sends it flying.
		"fence": Props.PropDef.new("fence", fence(), [] as Array[Props.LocalCollider], 1.0, 1.0, false, 0.0, _panel()),
		# What the Groundskeeper spits out: a cube of the street, a wreck's weight.
		"bale": Props.PropDef.new("bale", bale(), Props._solid(1.2), 1.0, 1.0, true, 0.0, Props._stalk(1.0, 2.2, 1.0)),
		"trolley": Props.PropDef.new("trolley", trolley(), Props._solid(0.5), 1.0, 1.0, true, 0.0, Props._stalk(0.04, 1.0, 0.45)),
		# Brush: the car goes through it and it is gone.
		"mailbox": plain.call("mailbox", mailbox(), false),
		"arm": plain.call("arm", barrier_arm(), false),
	}
	return _defs


static func _windows(kit: ModelKit, half_wide: float, front: float, door_x: float) -> void:
	kit.box(Vector3(1.1, 2.1, 0.12), Vector3(door_x, 1.25, front), BRICK.darkened(0.35))
	kit.box(Vector3(1.6, 1.1, 0.12), Vector3(door_x + 2.4, 1.9, front), Palette.GLASS)
	kit.box(Vector3(1.6, 1.1, 0.12), Vector3(door_x - 2.4, 1.9, front), Palette.GLASS)
	kit.box(Vector3(0.12, 1.1, 1.6), Vector3(-half_wide, 1.9, 0.6), Palette.GLASS)
	kit.box(Vector3(0.12, 1.1, 1.6), Vector3(half_wide, 1.9, -0.8), Palette.GLASS)
	kit.box(Vector3(1.6, 1.1, 0.12), Vector3(-1.6, 1.9, -front), Palette.GLASS)


# A bungalow with its gable to the street.
static func house_gable(siding: Color, roof: Color) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(10.0, 3.3, 8.4), Vector3(0.0, 1.35, 0.0), siding)
	kit.box(Vector3(10.15, 0.5, 8.55), Vector3(0.0, 0.05, 0.0), CONCRETE_DARK)
	kit.box(Vector3(5.5, 0.24, 9.0), Vector3(-2.55, 3.7, 0.0), roof, Vector3(0.0, 0.0, 0.27))
	kit.box(Vector3(5.5, 0.24, 9.0), Vector3(2.55, 3.7, 0.0), roof.darkened(0.14), Vector3(0.0, 0.0, -0.27))
	kit.box(Vector3(5.6, 0.75, 8.3), Vector3(0.0, 3.3, 0.0), siding.darkened(0.12))
	kit.box(Vector3(2.4, 0.5, 8.3), Vector3(0.0, 3.85, 0.0), siding.darkened(0.12))
	kit.box(Vector3(0.9, 1.5, 0.9), Vector3(3.0, 3.9, -2.0), BRICK)
	kit.box(Vector3(2.4, 0.18, 1.3), Vector3(-1.8, 0.32, 4.8), CONCRETE)
	_windows(kit, 5.0, 4.2, -1.8)
	return kit.build()


# A bungalow under a stepped hip roof.
static func house_hip(siding: Color, roof: Color) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(10.0, 3.0, 8.4), Vector3(0.0, 1.5, 0.0), siding)
	kit.box(Vector3(10.15, 0.5, 8.55), Vector3(0.0, 0.05, 0.0), CONCRETE_DARK)
	kit.box(Vector3(10.7, 0.45, 9.1), Vector3(0.0, 3.2, 0.0), roof)
	kit.box(Vector3(7.6, 0.45, 6.0), Vector3(0.0, 3.62, 0.0), roof.darkened(0.1))
	kit.box(Vector3(4.4, 0.4, 2.9), Vector3(0.0, 4.02, 0.0), roof.darkened(0.2))
	kit.box(Vector3(3.6, 0.2, 2.0), Vector3(1.6, 2.7, 5.0), roof.darkened(0.1))
	kit.box(Vector3(0.18, 2.5, 0.18), Vector3(0.1, 1.4, 5.8), WHITE)
	kit.box(Vector3(0.18, 2.5, 0.18), Vector3(3.1, 1.4, 5.8), WHITE)
	_windows(kit, 5.0, 4.2, 1.6)
	return kit.build()


# A bungalow with a garage wing. The doorway is a dark opening: the door is
# drawn by whoever is behind it (GarageAmbush), shut or flung up.
static func house_garage(siding: Color, roof: Color) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(6.2, 3.3, 8.4), Vector3(-1.9, 1.35, 0.0), siding)
	kit.box(Vector3(3.8, 2.7, 7.0), Vector3(3.1, 1.35, 0.7), siding.darkened(0.08))
	kit.box(Vector3(10.15, 0.5, 8.55), Vector3(0.0, 0.05, 0.0), CONCRETE_DARK)
	kit.box(Vector3(3.5, 0.24, 9.0), Vector3(-3.5, 3.65, 0.0), roof, Vector3(0.0, 0.0, 0.36))
	kit.box(Vector3(3.5, 0.24, 9.0), Vector3(-0.3, 3.65, 0.0), roof.darkened(0.14), Vector3(0.0, 0.0, -0.36))
	kit.box(Vector3(3.4, 0.9, 8.3), Vector3(-1.9, 3.3, 0.0), siding.darkened(0.12))
	kit.box(Vector3(4.2, 0.28, 7.5), Vector3(3.1, 2.84, 0.7), roof.darkened(0.2))
	kit.box(Vector3(3.0, 2.2, 0.3), Vector3(3.1, 1.1, 4.1), CHARRED)
	kit.box(Vector3(1.1, 2.1, 0.12), Vector3(-0.2, 1.25, 4.2), BRICK.darkened(0.35))
	kit.box(Vector3(1.6, 1.1, 0.12), Vector3(-3.0, 1.9, 4.2), Palette.GLASS)
	kit.box(Vector3(0.12, 1.1, 1.6), Vector3(-5.0, 1.9, 0.6), Palette.GLASS)
	kit.box(Vector3(1.6, 1.1, 0.12), Vector3(-2.0, 1.9, -4.2), Palette.GLASS)
	return kit.build()


# The walls of a house with the roof gone.
static func shell() -> ArrayMesh:
	var kit := ModelKit.new()
	var wall := Color(0.72, 0.68, 0.6)
	kit.box(Vector3(10.0, 0.3, 8.4), Vector3(0.0, 0.1, 0.0), CHARRED)
	kit.box(Vector3(4.4, 2.8, 0.3), Vector3(-2.8, 1.4, 4.05), wall)
	kit.box(Vector3(2.6, 1.5, 0.3), Vector3(3.5, 0.75, 4.05), wall.darkened(0.1))
	kit.box(Vector3(0.3, 2.9, 5.0), Vector3(-4.85, 1.45, 1.6), wall.darkened(0.06))
	kit.box(Vector3(0.3, 1.6, 3.2), Vector3(-4.85, 0.8, -2.5), wall)
	kit.box(Vector3(0.3, 2.3, 8.2), Vector3(4.85, 1.15, 0.0), wall.darkened(0.14), Vector3(0.0, 0.0, 0.04))
	kit.box(Vector3(6.0, 2.1, 0.3), Vector3(-1.9, 1.05, -4.05), wall.darkened(0.1))
	kit.box(Vector3(3.2, 0.2, 2.6), Vector3(1.0, 0.5, 0.4), SHINGLE.darkened(0.3), Vector3(0.3, 0.5, 0.2))
	kit.box(Vector3(0.16, 2.6, 0.16), Vector3(0.6, 1.3, -1.6), CHARRED, Vector3(0.2, 0.0, 0.3))
	kit.blob(1.1, Vector3(2.4, 0.3, -1.8), CONCRETE_DARK, Vector3(1.5, 0.6, 1.3), 0.35, 5)
	return kit.build()


# What is left of a house: a heap no higher than a car's roof.
static func ruin() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.blob(2.6, Vector3(-0.6, 0.2, 0.2), CONCRETE_DARK, Vector3(1.45, 0.5, 1.3), 0.34, 3)
	kit.blob(1.8, Vector3(1.9, 0.3, -1.2), CONCRETE, Vector3(1.3, 0.6, 1.2), 0.36, 9)
	kit.blob(1.4, Vector3(-2.2, 0.3, -2.2), CONCRETE, Vector3(1.2, 0.6, 1.1), 0.36, 13)
	kit.box(Vector3(3.6, 0.3, 2.4), Vector3(0.4, 1.35, 0.6), SHINGLE.darkened(0.2), Vector3(0.25, 0.6, 0.2))
	kit.box(Vector3(2.4, 1.6, 0.3), Vector3(-3.0, 0.8, 2.6), SIDING_CREAM.darkened(0.2), Vector3(0.0, 0.3, 0.1))
	kit.box(Vector3(0.3, 1.3, 2.0), Vector3(3.6, 0.65, 1.6), BRICK, Vector3(0.1, 0.0, -0.12))
	kit.box(Vector3(0.14, 2.0, 0.14), Vector3(0.9, 1.5, -1.0), Palette.RUST_DARK, Vector3(0.3, 0.0, -0.3))
	kit.box(Vector3(0.14, 1.7, 0.14), Vector3(-1.4, 1.4, 1.2), CHARRED, Vector3(-0.3, 0.0, 0.3))
	return kit.build()


static func slab() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(9.4, 0.5, 7.6), Vector3(0.0, -0.1, 0.0), Color(0.3, 0.29, 0.29)) \
		.box(Vector3(2.6, 0.1, 1.8), Vector3(-1.6, 0.18, 0.8), CHARRED) \
		.box(Vector3(0.9, 0.7, 0.9), Vector3(3.6, 0.4, -2.6), BRICK.darkened(0.3)) \
		.build()


# A lock-up garage between a pair of houses.
static func lockup() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(5.6, 2.6, 6.6), Vector3(0.0, 1.2, 0.0), BRICK.lightened(0.12)) \
		.box(Vector3(5.9, 0.24, 6.9), Vector3(0.0, 2.6, 0.0), STEEL_DARK) \
		.box(Vector3(4.2, 2.0, 0.12), Vector3(0.0, 1.0, 3.32), Color(0.5, 0.56, 0.6)) \
		.box(Vector3(4.2, 0.08, 0.14), Vector3(0.0, 1.3, 3.34), STEEL_DARK) \
		.build()


static func mound() -> ArrayMesh:
	return ModelKit.new() \
		.blob(1.5, Vector3(0.0, 0.5, 0.0), CONCRETE_DARK, Vector3(1.25, 0.8, 1.2), 0.36, 3) \
		.box(Vector3(2.3, 0.3, 1.5), Vector3(0.2, 1.5, 0.1), CONCRETE, Vector3(0.32, 0.4, 0.22)) \
		.box(Vector3(1.3, 0.3, 1.0), Vector3(-1.0, 1.0, -0.6), CONCRETE.lightened(0.12), Vector3(-0.4, 1.1, 0.3)) \
		.box(Vector3(0.8, 0.5, 0.5), Vector3(1.1, 0.7, 0.9), BRICK, Vector3(0.2, 0.7, 0.3)) \
		.box(Vector3(0.08, 1.7, 0.08), Vector3(0.4, 2.0, -0.2), Palette.RUST_DARK, Vector3(0.3, 0.0, -0.35)) \
		.build()


static func shed() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(3.0, 2.1, 2.5), Vector3(0.0, 1.05, 0.0), WOOD) \
		.box(Vector3(3.4, 0.16, 2.9), Vector3(0.0, 2.25, 0.0), STEEL_DARK, Vector3(0.0, 0.0, 0.1)) \
		.box(Vector3(1.0, 1.7, 0.1), Vector3(-0.5, 0.9, 1.27), WOOD.darkened(0.3)) \
		.build()


# A run of garden hedge, 8 m long.
static func hedge_row() -> ArrayMesh:
	var kit := ModelKit.new()
	for n in 4:
		kit.blob(0.8, Vector3(-3.0 + 2.0 * float(n), 0.55, 0.0), HEDGE if n % 2 == 0 else HEDGE_LIGHT, Vector3(1.4, 0.85, 0.8), 0.3, 4 + n * 3, 0)
	return kit.build()


# One panel of white garden fence, FENCE_LENGTH long along X.
static func fence() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(FENCE_LENGTH, 0.7, 0.07), Vector3(0.0, 0.75, 0.0), WHITE)
	kit.box(Vector3(FENCE_LENGTH, 0.1, 0.1), Vector3(0.0, 0.3, 0.0), WHITE.darkened(0.14))
	for n in 4:
		kit.box(Vector3(0.14, 1.25, 0.14), Vector3(-FENCE_LENGTH * 0.5 + 0.1 + float(n) * (FENCE_LENGTH - 0.2) / 3.0, 0.6, 0.0), WHITE.darkened(0.08))
	return kit.build()


static func _panel() -> Props.LooseSpec:
	var points: Array[Vector4] = []
	for n in 6:
		points.append(Vector4((float(n) - 2.5) * 1.5, 0.6, 0.0, 0.45))
	return Props.LooseSpec.new(0.04, 0.6, 0.6, points)


# A semi's cab, on its wheels, nose along +Z.
static func cab() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(2.6, 1.0, 5.6), Vector3(0.0, 0.9, 0.0), STEEL_DARK) \
		.box(Vector3(2.5, 2.0, 2.4), Vector3(0.0, 2.1, 0.6), Palette.RUST_LIGHT) \
		.box(Vector3(2.3, 0.9, 1.6), Vector3(0.0, 1.5, 2.1), Palette.RUST) \
		.box(Vector3(2.3, 0.8, 0.1), Vector3(0.0, 2.5, 1.82), Palette.GLASS) \
		.box(Vector3(0.2, 2.0, 0.2), Vector3(1.2, 3.0, -0.7), STEEL) \
		.cylinder(1.1, 1.1, 2.8, 8, Vector3(0.0, 0.55, 1.9), Palette.RUBBER, Vector3(0.0, 0.0, PI * 0.5)) \
		.cylinder(1.1, 1.1, 2.8, 8, Vector3(0.0, 0.55, -1.8), Palette.RUBBER, Vector3(0.0, 0.0, PI * 0.5)) \
		.build()


# A 14 m trailer lying on its side along +Z: a box van's, or a tanker's with a
# hazard diamond and a dripping valve.
static func trailer(tank: bool) -> ArrayMesh:
	var kit := ModelKit.new()
	if tank:
		kit.cylinder(2.7, 2.7, 13.4, 10, Vector3(0.0, 1.35, 0.0), Color(0.78, 0.8, 0.8), Vector3(PI * 0.5, 0.0, 0.0))
		kit.box(Vector3(2.9, 0.3, 0.5), Vector3(0.0, 1.35, 3.0), STEEL)
		kit.box(Vector3(2.9, 0.3, 0.5), Vector3(0.0, 1.35, -3.0), STEEL)
		kit.box(Vector3(1.3, 1.3, 0.1), Vector3(0.0, 2.75, 0.0), HIVIS_ORANGE, Vector3(HALF_PI, PI * 0.25, 0.0))
		kit.box(Vector3(0.4, 0.5, 0.4), Vector3(1.3, 0.3, -5.6), Palette.RUST_DARK)
	else:
		kit.box(Vector3(2.8, 2.6, 14.0), Vector3(0.0, 1.3, 0.0), WHITE.darkened(0.12))
		kit.box(Vector3(2.85, 0.5, 14.05), Vector3(0.0, 0.3, 0.0), Palette.RUST)
		kit.box(Vector3(0.1, 1.2, 8.0), Vector3(-1.42, 1.5, 0.0), Palette.TEAL)
	# The bogie, in the air now.
	kit.box(Vector3(0.5, 1.6, 3.2), Vector3(-1.5, 1.3, -4.6), STEEL_DARK)
	kit.cylinder(1.0, 1.0, 0.5, 8, Vector3(-2.0, 0.7, -3.6), Palette.RUBBER)
	kit.cylinder(1.0, 1.0, 0.5, 8, Vector3(-2.0, 0.7, -5.6), Palette.RUBBER)
	kit.cylinder(1.0, 1.0, 0.5, 8, Vector3(-2.0, 2.1, -3.6), Palette.RUBBER)
	kit.cylinder(1.0, 1.0, 0.5, 8, Vector3(-2.0, 2.1, -5.6), Palette.RUBBER)
	return kit.build()


const HALF_PI := PI * 0.5


# A toll island: a kerbed plinth with the stump of its booth. The road runs
# along +Z.
static func toll_island() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(1.6, 0.5, 7.0), Vector3(0.0, 0.2, 0.0), CONCRETE) \
		.box(Vector3(1.62, 0.2, 1.2), Vector3(0.0, 0.5, 3.2), HIVIS) \
		.box(Vector3(1.62, 0.2, 1.2), Vector3(0.0, 0.5, -3.2), HIVIS) \
		.box(Vector3(1.4, 1.5, 2.0), Vector3(0.0, 1.2, 0.0), Color(0.3, 0.5, 0.6)) \
		.box(Vector3(1.3, 0.6, 1.9), Vector3(0.0, 2.2, 0.0), Palette.GLASS) \
		.box(Vector3(0.16, 3.4, 0.16), Vector3(0.5, 1.9, -0.8), STEEL, Vector3(0.0, 0.0, 0.1)) \
		.build()


# A toll or level-crossing arm: brush, so the car snaps it. It lies along X.
static func barrier_arm() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.3, 1.1, 0.3), Vector3(-2.0, 0.55, 0.0), STEEL_DARK)
	for n in 4:
		kit.box(Vector3(1.0, 0.14, 0.1), Vector3(-1.5 + float(n), 1.0, 0.0), Palette.TAIL_LIGHT if n % 2 == 0 else WHITE)
	return kit.build()


# A wreck plated with road signs: one of a checkpoint's barricades. It lies
# along Z, as a wreck does, behind three circles of BARRICADE_RADIUS.
static func barricade() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(2.2, 0.9, 5.0), Vector3(0.0, 0.75, 0.0), Palette.RUST) \
		.box(Vector3(2.0, 0.8, 2.4), Vector3(0.0, 1.55, -0.2), Palette.RUST_DARK) \
		.box(Vector3(2.5, 1.5, 0.12), Vector3(0.0, 1.0, 2.55), HIVIS, Vector3(0.0, 0.0, 0.04)) \
		.box(Vector3(2.5, 0.3, 0.14), Vector3(0.0, 1.1, 2.57), HIVIS_ORANGE, Vector3(0.0, 0.0, 0.04)) \
		.box(Vector3(0.12, 1.5, 5.2), Vector3(1.2, 1.0, 0.0), WHITE, Vector3(0.0, 0.0, -0.05)) \
		.box(Vector3(0.14, 0.34, 5.2), Vector3(1.22, 1.2, 0.0), Palette.TAIL_LIGHT, Vector3(0.0, 0.0, -0.05)) \
		.box(Vector3(0.12, 1.5, 5.2), Vector3(-1.2, 1.0, 0.0), HIVIS, Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(0.14, 0.34, 5.2), Vector3(-1.22, 0.9, 0.0), STEEL_DARK, Vector3(0.0, 0.0, 0.05)) \
		.cylinder(0.9, 0.9, 2.4, 7, Vector3(0.0, 0.45, 1.6), Palette.RUBBER, Vector3(0.0, 0.0, HALF_PI)) \
		.cylinder(0.9, 0.9, 2.4, 7, Vector3(0.0, 0.45, -1.6), Palette.RUBBER, Vector3(0.0, 0.0, HALF_PI)) \
		.build()


static func skip() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(2.3, 1.3, 3.4), Vector3(0.0, 0.85, 0.0), Color(0.86, 0.66, 0.12)) \
		.box(Vector3(2.5, 0.16, 3.9), Vector3(0.0, 1.5, 0.0), Color(0.7, 0.52, 0.1)) \
		.blob(0.9, Vector3(0.1, 1.6, 0.2), CONCRETE_DARK, Vector3(1.1, 0.5, 1.6), 0.35, 7, 0) \
		.box(Vector3(0.1, 1.2, 0.1), Vector3(0.4, 2.0, -0.6), WOOD, Vector3(0.3, 0.0, 0.3)) \
		.build()


# A striped "ROAD CLOSED" board on trestle legs, 2.8 m long along X.
static func board() -> ArrayMesh:
	var kit := ModelKit.new()
	for n in 4:
		kit.box(Vector3(0.7, 0.5, 0.08), Vector3(-1.05 + 0.7 * float(n), 1.0, 0.0), Palette.TAIL_LIGHT if n % 2 == 0 else WHITE)
	kit.box(Vector3(0.1, 1.2, 0.7), Vector3(-1.2, 0.6, 0.0), WOOD)
	kit.box(Vector3(0.1, 1.2, 0.7), Vector3(1.2, 0.6, 0.0), WOOD)
	return kit.build()


# An oil drum with a fire in it.
static func drum() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.9, 0.9, 1.2, 8, Vector3(0.0, 0.6, 0.0), Palette.RUST) \
		.cylinder(0.92, 0.92, 0.1, 8, Vector3(0.0, 0.85, 0.0), Palette.RUST_DARK) \
		.blob(0.4, Vector3(0.0, 1.35, 0.0), FIRE, Vector3(1.0, 1.4, 1.0), 0.3, 3, 0) \
		.build()


static func mailbox() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.12, 1.1, 0.12), Vector3(0.0, 0.55, 0.0), WOOD) \
		.box(Vector3(0.34, 0.3, 0.6), Vector3(0.0, 1.2, 0.0), Color(0.3, 0.42, 0.62)) \
		.box(Vector3(0.05, 0.3, 0.2), Vector3(0.2, 1.3, 0.1), Palette.TAIL_LIGHT) \
		.build()


static func bin() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.7, 1.0, 0.8), Vector3(0.0, 0.6, 0.0), Color(0.2, 0.36, 0.26)) \
		.box(Vector3(0.78, 0.12, 0.9), Vector3(0.0, 1.16, 0.0), Color(0.16, 0.28, 0.2)) \
		.cylinder(0.26, 0.26, 0.8, 6, Vector3(0.0, 0.13, -0.3), Palette.RUBBER, Vector3(0.0, 0.0, HALF_PI)) \
		.build()


static func trolley() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.7, 0.5, 1.0), Vector3(0.0, 0.8, 0.0), Color(0.7, 0.72, 0.76)) \
		.box(Vector3(0.6, 0.06, 0.9), Vector3(0.0, 0.3, 0.0), STEEL) \
		.box(Vector3(0.7, 0.06, 0.06), Vector3(0.0, 1.15, -0.55), Palette.TAIL_LIGHT) \
		.build()


static func pump() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(1.4, 0.3, 3.0), Vector3(0.0, 0.1, 0.0), CONCRETE) \
		.box(Vector3(0.8, 1.7, 0.7), Vector3(0.0, 1.1, 0.7), Palette.TAIL_LIGHT.darkened(0.2)) \
		.box(Vector3(0.8, 1.7, 0.7), Vector3(0.0, 1.1, -0.7), WHITE) \
		.box(Vector3(0.82, 0.4, 0.5), Vector3(0.0, 1.6, 0.7), Palette.GLASS) \
		.build()


# The exit's sign: a green board on two legs, 8 m across, facing -Z.
static func gantry() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.4, 7.0, 0.4), Vector3(-3.6, 3.5, 0.0), STEEL) \
		.box(Vector3(0.4, 7.0, 0.4), Vector3(3.6, 3.5, 0.0), STEEL) \
		.box(Vector3(8.4, 3.0, 0.3), Vector3(0.0, 6.2, 0.0), SIGN_GREEN) \
		.box(Vector3(7.8, 0.14, 0.34), Vector3(0.0, 7.4, 0.0), WHITE) \
		.box(Vector3(7.8, 0.14, 0.34), Vector3(0.0, 5.0, 0.0), WHITE) \
		.box(Vector3(3.6, 0.5, 0.34), Vector3(-1.2, 6.5, 0.0), WHITE) \
		.box(Vector3(2.2, 0.4, 0.34), Vector3(-1.9, 5.7, 0.0), WHITE) \
		.box(Vector3(1.5, 0.5, 0.36), Vector3(2.6, 6.1, 0.0), WHITE, Vector3(0.0, 0.0, 0.6)) \
		.build()


# A board of black and yellow chevrons on two posts, 5 m across, for the
# outside of a corner. The arrows point along +X, or -X for `side` -1. The
# board leans back (its top toward +Z) so that it reads from overhead.
static func chevrons(side: float) -> ArrayMesh:
	var board := ModelKit.new()
	board.box(Vector3(5.0, 1.5, 0.1), Vector3.ZERO, Color(1.0, 0.82, 0.1, 0.55))
	for n in 4:
		var x := -1.8 + 1.2 * float(n)
		board.box(Vector3(0.85, 0.26, 0.16), Vector3(x, 0.26, 0.0), Palette.INK, Vector3(0.0, 0.0, -0.75 * side))
		board.box(Vector3(0.85, 0.26, 0.16), Vector3(x, -0.26, 0.0), Palette.INK, Vector3(0.0, 0.0, 0.75 * side))
	var posts := ModelKit.new()
	posts.box(Vector3(0.16, 1.5, 0.16), Vector3(-2.2, 0.75, 0.3), STEEL)
	posts.box(Vector3(0.16, 1.5, 0.16), Vector3(2.2, 0.75, 0.3), STEEL)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(posts.build(), 0, Transform3D.IDENTITY)
	st.append_from(board.build(), 0, Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0.0, 1.55, 0.0)))
	return st.commit()


static func watch_sign() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.2, 3.2, 0.2), Vector3(-1.6, 1.6, 0.0), STEEL) \
		.box(Vector3(0.2, 3.2, 0.2), Vector3(1.6, 1.6, 0.0), STEEL) \
		.box(Vector3(4.2, 2.0, 0.14), Vector3(0.0, 2.8, 0.0), HIVIS) \
		.box(Vector3(3.6, 0.3, 0.18), Vector3(0.0, 3.3, 0.0), Palette.INK) \
		.box(Vector3(2.8, 0.22, 0.18), Vector3(0.0, 2.8, 0.0), Palette.INK) \
		.cylinder(0.9, 0.9, 0.2, 10, Vector3(0.0, 2.2, 0.0), HIVIS_ORANGE, Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


# A white arrow painted on the road: a stem along +Z that bends to +X.
# `side` is -1 for one that bends to -X.
static func turn_arrow(side: float) -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.7, 0.04, 4.4), Vector3(0.0, 0.0, -1.0), WHITE) \
		.box(Vector3(2.2, 0.04, 0.7), Vector3(side * 0.75, 0.0, 1.55), WHITE) \
		.box(Vector3(1.5, 0.04, 0.6), Vector3(side * 2.0, 0.0, 1.9), WHITE, Vector3(0.0, side * 0.75, 0.0)) \
		.box(Vector3(1.5, 0.04, 0.6), Vector3(side * 2.0, 0.0, 1.2), WHITE, Vector3(0.0, -side * 0.75, 0.0)) \
		.build()


# A piece of the fallen overpass: a deck slab tipped over its own rubble.
static func deck() -> ArrayMesh:
	return ModelKit.new() \
		.blob(2.6, Vector3(0.0, 0.4, 0.0), CONCRETE_DARK, Vector3(1.5, 0.8, 1.3), 0.34, 5) \
		.box(Vector3(9.0, 0.7, 6.0), Vector3(0.4, 2.2, 0.0), CONCRETE, Vector3(0.0, 0.0, 0.28)) \
		.box(Vector3(9.0, 0.16, 5.4), Vector3(0.3, 2.62, 0.0), ASPHALT, Vector3(0.0, 0.0, 0.28)) \
		.box(Vector3(1.4, 3.0, 1.4), Vector3(-3.2, 1.5, -1.6), CONCRETE.darkened(0.1), Vector3(0.1, 0.0, 0.14)) \
		.box(Vector3(0.1, 2.2, 0.1), Vector3(3.6, 3.6, 1.6), Palette.RUST_DARK, Vector3(0.3, 0.0, -0.5)) \
		.box(Vector3(0.1, 1.8, 0.1), Vector3(4.0, 3.4, -1.2), Palette.RUST_DARK, Vector3(-0.3, 0.0, -0.3)) \
		.build()


static func water_tower() -> ArrayMesh:
	var kit := ModelKit.new()
	for n in 4:
		var angle := PI * 0.25 + float(n) * HALF_PI
		kit.box(Vector3(0.3, 12.0, 0.3), Vector3(sin(angle) * 2.4, 6.0, cos(angle) * 2.4), STEEL)
	kit.cylinder(7.0, 6.0, 4.0, 10, Vector3(0.0, 13.6, 0.0), Color(0.72, 0.78, 0.8))
	kit.cylinder(1.0, 7.2, 1.4, 10, Vector3(0.0, 16.3, 0.0), Palette.RUST)
	kit.box(Vector3(4.6, 0.7, 0.2), Vector3(0.0, 13.8, 3.4), HIVIS)
	return kit.build()


# A level crossing's post: a lamp pair and a cross.
static func crossing_post() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.2, 3.4, 0.2), Vector3(0.0, 1.7, 0.0), STEEL) \
		.box(Vector3(1.6, 0.26, 0.08), Vector3(0.0, 3.2, 0.0), WHITE, Vector3(0.0, 0.0, 0.6)) \
		.box(Vector3(1.6, 0.26, 0.08), Vector3(0.0, 3.2, 0.0), WHITE, Vector3(0.0, 0.0, -0.6)) \
		.box(Vector3(1.2, 0.5, 0.2), Vector3(0.0, 2.4, 0.0), STEEL_DARK) \
		.cylinder(0.36, 0.36, 0.1, 8, Vector3(-0.36, 2.4, 0.12), Color(1.0, 0.2, 0.15, 0.3), Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.36, 0.36, 0.1, 8, Vector3(0.36, 2.4, 0.12), Color(1.0, 0.2, 0.15, 0.3), Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


# A halt's platform shelter, in place of a depot's shed.
static func platform() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(5.0, 0.9, 18.0), Vector3(0.0, 0.45, 0.0), CONCRETE) \
		.box(Vector3(0.3, 0.08, 18.0), Vector3(2.2, 0.92, 0.0), HIVIS) \
		.box(Vector3(3.4, 0.2, 9.0), Vector3(-0.4, 3.5, 0.0), Color(0.5, 0.2, 0.22), Vector3(0.0, 0.0, 0.08)) \
		.box(Vector3(0.2, 2.6, 0.2), Vector3(0.9, 2.2, 3.8), WHITE) \
		.box(Vector3(0.2, 2.6, 0.2), Vector3(0.9, 2.2, -3.8), WHITE) \
		.box(Vector3(0.2, 2.6, 8.6), Vector3(-1.9, 2.2, 0.0), Color(0.86, 0.8, 0.66)) \
		.box(Vector3(2.2, 0.8, 0.14), Vector3(0.0, 2.9, 5.2), SIGN_GREEN) \
		.build()


# A bale of whatever the Groundskeeper has eaten.
static func bale() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(2.2, 2.2, 2.0, 9, Vector3(0.0, 1.1, 0.0), Color(0.42, 0.46, 0.24), Vector3(HALF_PI, 0.0, 0.0)) \
		.box(Vector3(2.3, 0.2, 2.1), Vector3(0.0, 1.1, 0.0), WHITE.darkened(0.2)) \
		.box(Vector3(0.2, 2.3, 2.1), Vector3(0.0, 1.1, 0.0), WHITE.darkened(0.2)) \
		.box(Vector3(0.9, 0.3, 0.5), Vector3(0.5, 2.0, 0.4), Palette.RUST, Vector3(0.3, 0.5, 0.2)) \
		.build()
