class_name UrbanProps
extends RefCounted

# The Urban zone's own scenery: the dead traffic, what stands on the
# pavements and the roofs, the Tollmen's barricades, the Institute's wall.
# Biome.own_props(). Models that have a front face +Z. Nothing that stands in
# a street is taller than a bus unless it is as thin as a lamp post, so that
# nothing hides the car from the camera.

const HALF_PI := PI * 0.5
const HAZARD := Color(1.0, 0.78, 0.08)
const INK := Color(0.09, 0.09, 0.1)
const WHITE := Color(0.92, 0.92, 0.9)
const CONCRETE := Color(0.62, 0.61, 0.6)
const CONCRETE_DARK := Color(0.4, 0.4, 0.42)
const CONCRETE_LIGHT := Color(0.76, 0.75, 0.72)
const ROOF := Color(0.25, 0.25, 0.29)
const ROOF_DARK := Color(0.19, 0.19, 0.23)
const STEEL := Color(0.32, 0.33, 0.36)
const STEEL_DARK := Color(0.16, 0.17, 0.19)
const GLASS := Color(0.14, 0.17, 0.22)
const SODIUM := Color(1.0, 0.6, 0.2)

const HUSK_RADIUS := 1.12 # two of these
const HUSK_SPREAD := 1.05
const BUS_RADIUS := 1.5 # five of these
const BUS_SPACING := 2.15
const LAMP_HEAD := Vector3(2.0, 5.3, 0.0) # where a street lamp's head hangs from its foot
const HUSK_LOOKS := 4

static var _defs := {}


static func defs() -> Dictionary:
	if not _defs.is_empty():
		return _defs
	var none := Props._no_colliders()
	var plain := func(name: String, mesh: ArrayMesh, shadow: bool = true) -> Props.PropDef:
		return Props.PropDef.new(name, mesh, none, 1.0, 1.0, shadow, 0.0, null, null, false)
	var lamp_stalk := Props._stalk(0.15, 5.2, 0.22)
	_defs = {
		"husk0": plain.call("husk0", husk(Color(0.74, 0.73, 0.7), 0)),
		"husk1": plain.call("husk1", husk(Color(0.4, 0.47, 0.55), 1)),
		"husk2": plain.call("husk2", husk(Color(0.2, 0.19, 0.2), 0)),
		"husk3": plain.call("husk3", husk(Color(0.56, 0.36, 0.3), 1)),
		"bus": plain.call("bus", bus()),
		"trailer": plain.call("trailer", trailer()),
		"barrier": plain.call("barrier", barrier()),
		"stack": plain.call("stack", stack()),
		"berm": plain.call("berm", berm()),
		"lamp": Props.PropDef.new("lamp", lamp(false), Props._solid(0.3), 1.0, 1.0, true, 0.1, lamp_stalk, Props.RootSpec.new(7.0, 3.5)),
		"lampLit": Props.PropDef.new("lampLit", lamp(true), Props._solid(0.3), 1.0, 1.0, true, 0.1, lamp_stalk, Props.RootSpec.new(7.0, 3.5)),
		"signal": Props.PropDef.new("signal", signal_post(), Props._solid(0.3), 1.0, 1.0, true, 0.1, Props._stalk(0.15, 4.2, 0.24), Props.RootSpec.new(7.0, 3.5)),
		"bollard": Props.PropDef.new("bollard", bollard(), Props._solid(0.35), 1.0, 1.0, true, 0.1, Props._stalk(0.08, 1.0, 0.3), Props.RootSpec.new(3.0, 1.5)),
		"crate": Props.PropDef.new("crate", crate(), Props._solid(0.55), 1.0, 1.0, true, 0.0, Props._stalk(0.06, 1.2, 0.5)),
		"plinth": plain.call("plinth", plinth()),
		"fountain": plain.call("fountain", fountain()),
		"kerbwall": plain.call("kerbwall", kerb_wall()),
		"chevrons": plain.call("chevrons", chevrons(1.0)),
		"chevronsL": plain.call("chevronsL", chevrons(-1.0)),
		"chevronsUp": plain.call("chevronsUp", chevrons_upright(1.0)),
		"chevronsDown": plain.call("chevronsDown", chevrons_upright(-1.0)),
		"arrow": plain.call("arrow", SuburbProps.turn_arrow(1.0), false),
		"arrowL": plain.call("arrowL", SuburbProps.turn_arrow(-1.0), false),
		"grate": plain.call("grate", grate(), false),
		"cover": plain.call("cover", cover(), false),
		"stair": plain.call("stair", stair()),
		"vent": plain.call("vent", vent()),
		"roofTank": plain.call("roofTank", roof_tank()),
		"skylight": plain.call("skylight", skylight(), false),
		"catenary": plain.call("catenary", catenary()),
		"crossing": plain.call("crossing", SuburbProps.crossing_post()),
		"panel": plain.call("panel", blast_panel()),
		"gatehouse": plain.call("gatehouse", gatehouse()),
		"floodlight": plain.call("floodlight", floodlight()),
		"tower1": plain.call("tower1", tower(18.0, 13.0, 22.0, Color(0.5, 0.49, 0.5), 0)),
		"tower2": plain.call("tower2", tower(14.0, 12.0, 26.0, Color(0.44, 0.45, 0.5), 1)),
		"tower3": plain.call("tower3", tower(20.0, 14.0, 15.0, Color(0.55, 0.5, 0.46), 2)),
		"tower4": plain.call("tower4", tower(12.0, 12.0, 20.0, Color(0.38, 0.38, 0.42), 1)),
		"tower5": plain.call("tower5", tower(20.0, 12.0, 11.0, Color(0.58, 0.56, 0.54), 0)),
	}
	return _defs


# --- traffic ---

# A dead car, long along +Z. The glass is gone and the tyres are flat.
static func husk(paint: Color, shape: int) -> ArrayMesh:
	var kit := ModelKit.new()
	var dark := paint.darkened(0.3)
	kit.box(Vector3(1.9, 0.62, 4.3), Vector3(0.0, 0.62, 0.0), paint)
	kit.box(Vector3(1.96, 0.2, 4.1), Vector3(0.0, 0.32, 0.0), INK)
	if shape == 0:
		kit.box(Vector3(1.6, 0.62, 2.0), Vector3(0.0, 1.2, -0.25), INK)
		kit.box(Vector3(1.5, 0.14, 1.7), Vector3(0.0, 1.54, -0.25), paint.lightened(0.12))
		kit.box(Vector3(1.55, 0.08, 1.1), Vector3(0.05, 0.98, 1.5), dark, Vector3(-0.12, 0.05, 0.0))
	else:
		kit.box(Vector3(1.66, 0.7, 2.9), Vector3(0.0, 1.22, -0.5), INK)
		kit.box(Vector3(1.58, 0.14, 2.7), Vector3(0.0, 1.62, -0.5), paint.lightened(0.12))
		kit.box(Vector3(1.0, 0.24, 1.2), Vector3(0.1, 1.8, -0.6), Color(0.45, 0.34, 0.24), Vector3(0.0, 0.2, 0.0))
	for sx: float in [-0.9, 0.9]:
		for sz: float in [-1.35, 1.35]:
			kit.box(Vector3(0.26, 0.42, 0.7), Vector3(sx, 0.24, sz), STEEL_DARK)
	kit.box(Vector3(1.5, 0.12, 0.1), Vector3(0.0, 0.78, 2.17), Color(0.5, 0.5, 0.48))
	kit.box(Vector3(1.2, 0.1, 0.08), Vector3(0.0, 0.78, -2.17), Color(0.5, 0.12, 0.1))
	return kit.build()


# A city bus, 11.5 m long along +Z.
static func bus() -> ArrayMesh:
	var body := Color(0.72, 0.5, 0.16)
	var kit := ModelKit.new()
	kit.box(Vector3(2.6, 1.3, 11.5), Vector3(0.0, 0.95, 0.0), body.darkened(0.15))
	kit.box(Vector3(2.5, 0.85, 11.2), Vector3(0.0, 2.0, 0.0), INK)
	kit.box(Vector3(2.6, 0.35, 11.5), Vector3(0.0, 2.6, 0.0), body)
	kit.box(Vector3(2.2, 0.16, 11.0), Vector3(0.0, 2.84, 0.0), Color(0.8, 0.78, 0.7))
	for z: float in [-3.6, 0.2, 3.4]:
		kit.box(Vector3(1.3, 0.24, 1.4), Vector3(0.1, 2.98, z), Color(0.5, 0.49, 0.47))
	for z: float in [-4.2, -2.1, 0.0, 2.1, 4.2]:
		kit.box(Vector3(2.62, 0.9, 0.16), Vector3(0.0, 2.0, z), body)
	for sx: float in [-1.2, 1.2]:
		for z: float in [-3.6, 3.7]:
			kit.cylinder(1.0, 1.0, 0.3, 10, Vector3(sx, 0.45, z), INK, Vector3(0.0, 0.0, HALF_PI))
	return kit.build()


# A box trailer with its cab folded round against it, 12 m long along +Z.
static func trailer() -> ArrayMesh:
	var kit := ModelKit.new()
	var side := Color(0.66, 0.67, 0.68)
	kit.box(Vector3(2.5, 2.1, 9.2), Vector3(0.0, 1.85, -1.4), side)
	kit.box(Vector3(2.52, 0.5, 9.0), Vector3(0.0, 1.9, -1.4), Color(0.24, 0.42, 0.4))
	kit.box(Vector3(2.3, 0.1, 9.0), Vector3(0.0, 2.92, -1.4), side.lightened(0.2))
	for z: float in [-5.0, -3.2, -1.4, 0.4, 2.2]:
		kit.box(Vector3(2.4, 0.14, 0.16), Vector3(0.0, 2.96, z), side.darkened(0.2))
	kit.box(Vector3(2.0, 0.4, 9.0), Vector3(0.0, 0.7, -1.4), INK)
	for z: float in [-5.0, -3.9]:
		kit.cylinder(1.0, 1.0, 2.5, 8, Vector3(0.0, 0.5, z), INK, Vector3(0.0, 0.0, HALF_PI))
	kit.box(Vector3(2.3, 1.9, 2.3), Vector3(0.7, 1.4, 4.6), Color(0.55, 0.22, 0.18), Vector3(0.0, 0.55, 0.0))
	kit.box(Vector3(2.0, 0.6, 1.9), Vector3(0.7, 2.45, 4.5), INK, Vector3(0.0, 0.55, 0.0))
	kit.box(Vector3(2.1, 0.14, 2.0), Vector3(0.7, 2.8, 4.5), Color(0.6, 0.26, 0.2), Vector3(0.0, 0.55, 0.0))
	return kit.build()


# Four metres of concrete barrier along X, striped by whoever owns it now.
static func barrier() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(4.0, 0.5, 1.3), Vector3(0.0, 0.25, 0.0), CONCRETE_DARK)
	kit.box(Vector3(4.0, 0.9, 0.7), Vector3(0.0, 0.9, 0.0), CONCRETE_LIGHT)
	for n in 4:
		kit.box(Vector3(0.5, 0.92, 0.74), Vector3(-1.5 + float(n), 0.9, 0.0), HAZARD if n % 2 == 0 else INK)
	return kit.build()


# What closes the mouth of a street for good: buses stood on buses, 12 m wide
# along X, with the Tollmen's stripe along the bottom.
static func stack() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(12.0, 2.5, 2.8), Vector3(0.0, 1.35, 0.0), Color(0.46, 0.4, 0.32))
	kit.box(Vector3(11.6, 0.7, 2.86), Vector3(0.0, 1.8, 0.0), INK)
	kit.box(Vector3(10.6, 1.7, 2.6), Vector3(0.7, 3.35, 0.1), Color(0.5, 0.24, 0.2), Vector3(0.0, 0.05, 0.04))
	kit.box(Vector3(10.2, 0.2, 2.4), Vector3(0.7, 4.3, 0.1), Color(0.6, 0.55, 0.48), Vector3(0.0, 0.05, 0.04))
	for n in 8:
		kit.box(Vector3(0.9, 0.7, 0.1), Vector3(-5.2 + 1.5 * float(n), 0.6, 1.5), HAZARD if n % 2 == 0 else INK, Vector3(0.0, 0.0, 0.5))
	return kit.build()


# Rubble heaped 10 m across, for the length of a closed street.
static func berm() -> ArrayMesh:
	return ModelKit.new() \
		.blob(4.4, Vector3(0.0, 0.4, 0.0), CONCRETE_DARK, Vector3(1.15, 0.62, 1.1), 0.34, 5) \
		.blob(2.6, Vector3(2.6, 0.8, -2.4), CONCRETE, Vector3(1.1, 0.8, 1.0), 0.36, 9) \
		.box(Vector3(3.8, 0.4, 2.6), Vector3(-1.4, 2.6, 0.6), CONCRETE_LIGHT, Vector3(0.3, 0.5, 0.24)) \
		.box(Vector3(2.6, 0.36, 2.0), Vector3(1.8, 2.7, 1.8), CONCRETE, Vector3(-0.34, 1.2, 0.2)) \
		.box(Vector3(0.12, 2.4, 0.12), Vector3(0.4, 3.2, -0.6), Palette.RUST_DARK, Vector3(0.4, 0.0, -0.4)) \
		.build()


# --- street furniture ---

# A street lamp whose head hangs out toward +X, over the road.
static func lamp(lit: bool) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.6, 0.8, 0.6), Vector3(0.0, -0.4, 0.0), CONCRETE_DARK)
	kit.cylinder(0.42, 0.5, 0.5, 6, Vector3(0.0, 0.25, 0.0), CONCRETE_DARK)
	kit.cylinder(0.14, 0.24, 5.4, 6, Vector3(0.0, 2.7, 0.0), STEEL)
	kit.box(Vector3(2.0, 0.12, 0.12), Vector3(1.0, 5.4, 0.0), STEEL)
	kit.box(Vector3(1.0, 0.18, 0.44), Vector3(1.9, 5.42, 0.0), STEEL_DARK)
	if lit:
		kit.box(Vector3(0.9, 0.1, 0.4), Vector3(1.9, 5.54, 0.0), Color(1.0, 0.72, 0.36, 0.25))
	return kit.build()


static func signal_post() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.5, 0.8, 0.5), Vector3(0.0, -0.4, 0.0), CONCRETE_DARK) \
		.cylinder(0.14, 0.2, 4.4, 6, Vector3(0.0, 2.2, 0.0), STEEL_DARK) \
		.box(Vector3(3.4, 0.14, 0.14), Vector3(1.7, 4.4, 0.0), STEEL_DARK) \
		.box(Vector3(0.44, 1.2, 0.4), Vector3(3.2, 4.1, 0.0), INK) \
		.box(Vector3(0.28, 0.28, 0.46), Vector3(3.2, 4.45, 0.0), Color(1.0, 0.2, 0.14, 0.2)) \
		.box(Vector3(0.46, 0.1, 0.3), Vector3(3.2, 4.74, 0.0), Color(1.0, 0.2, 0.14, 0.3)) \
		.build()


static func bollard() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.4, 0.46, 1.0, 8, Vector3(0.0, 0.5, 0.0), CONCRETE_LIGHT) \
		.cylinder(0.44, 0.44, 0.2, 8, Vector3(0.0, 0.8, 0.0), HAZARD) \
		.build()


static func crate() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(1.0, 1.0, 1.0), Vector3(0.0, 0.5, 0.0), Color(0.55, 0.42, 0.28)) \
		.box(Vector3(1.04, 0.16, 1.04), Vector3(0.0, 0.5, 0.0), Color(0.36, 0.27, 0.19)) \
		.build()


# The island of a circus: a kerbed drum with a toppled statue, 6 m in radius.
static func plinth() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(12.0, 12.4, 0.7, 16, Vector3(0.0, 0.3, 0.0), CONCRETE_LIGHT) \
		.cylinder(11.0, 11.0, 0.1, 16, Vector3(0.0, 0.7, 0.0), Color(0.42, 0.42, 0.3)) \
		.cylinder(4.6, 5.2, 1.6, 8, Vector3(0.0, 1.4, 0.0), CONCRETE) \
		.cylinder(1.3, 1.7, 1.6, 7, Vector3(0.0, 2.8, 0.0), Color(0.36, 0.5, 0.44)) \
		.box(Vector3(1.1, 1.0, 3.6), Vector3(2.9, 1.3, 1.5), Color(0.36, 0.5, 0.44), Vector3(0.3, 0.7, 0.2)) \
		.blob(0.6, Vector3(4.2, 1.2, 3.0), Color(0.4, 0.55, 0.48), Vector3.ONE, 0.12, 3) \
		.build()


# A dry fountain, 5 m in radius, in the middle of a square.
static func fountain() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(10.0, 10.4, 1.0, 14, Vector3(0.0, 0.45, 0.0), CONCRETE_LIGHT) \
		.cylinder(8.6, 8.6, 0.1, 14, Vector3(0.0, 0.94, 0.0), Color(0.3, 0.36, 0.36)) \
		.cylinder(3.4, 1.4, 0.5, 10, Vector3(0.0, 2.1, 0.0), CONCRETE) \
		.cylinder(1.0, 1.5, 1.8, 8, Vector3(0.0, 1.5, 0.0), CONCRETE) \
		.build()


# A metre-high wall, 10 m long along X, round a car park.
static func kerb_wall() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(10.0, 1.1, 0.8), Vector3(0.0, 0.45, 0.0), CONCRETE)
	kit.box(Vector3(10.2, 0.16, 1.0), Vector3(0.0, 1.05, 0.0), CONCRETE_LIGHT)
	return kit.build()


# Three chevrons leaning back toward the camera, pointing along +X.
static func chevrons(side: float) -> ArrayMesh:
	var kit := ModelKit.new()
	var tilt := Vector3(-0.5, 0.0, 0.0)
	kit.box(Vector3(7.6, 2.7, 0.16), Vector3(0.0, 1.7, 0.0), INK, tilt)
	for n in 3:
		var x := (float(n) - 1.0) * 2.4
		for half: float in [-1.0, 1.0]:
			# The board leans, so what is up it is also back from it.
			var up := 0.5 * half
			kit.box(Vector3(1.4, 0.52, 0.12), Vector3(x + side * 0.12, 1.7 + up * 0.92 + 0.07, -0.16 - up * 0.48 + 0.24), Color(1.0, 0.8, 0.1, 0.35), Vector3(-0.5, 0.0, -side * half * 0.75))
	for x: float in [-3.0, 3.0]:
		kit.box(Vector3(0.24, 2.2, 0.24), Vector3(x, 0.8, -0.3), STEEL_DARK)
	return kit.build()


# The same board with its chevrons pointing up it (away from the camera, to
# the north) or down.
static func chevrons_upright(way: float) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(7.6, 2.7, 0.16), Vector3(0.0, 1.7, 0.0), INK, Vector3(-0.5, 0.0, 0.0))
	for n in 3:
		var x := (float(n) - 1.0) * 2.4
		for half: float in [-1.0, 1.0]:
			kit.box(Vector3(1.35, 0.52, 0.12), Vector3(x + half * 0.42, 1.77, 0.24 - 0.16), Color(1.0, 0.8, 0.1, 0.35), Vector3(-0.5, 0.0, -way * half * 0.8))
	for x: float in [-3.0, 3.0]:
		kit.box(Vector3(0.24, 2.2, 0.24), Vector3(x, 0.8, -0.3), STEEL_DARK)
	return kit.build()


# --- the culvert ---

static func grate() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(3.0, 0.06, 3.0), Vector3(0.0, 0.0, 0.0), STEEL_DARK)
	for n in 6:
		kit.box(Vector3(0.22, 0.08, 2.6), Vector3(-1.25 + 0.5 * float(n), 0.03, 0.0), STEEL)
	return kit.build()


static func cover() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(5.0, 5.0, 0.06, 18, Vector3.ZERO, STEEL_DARK) \
		.cylinder(4.3, 4.3, 0.08, 18, Vector3(0.0, 0.02, 0.0), STEEL) \
		.box(Vector3(3.6, 0.1, 0.3), Vector3(0.0, 0.05, 0.0), STEEL_DARK) \
		.box(Vector3(0.3, 0.1, 3.6), Vector3(0.0, 0.05, 0.0), STEEL_DARK) \
		.build()


# A subway stair in the pavement: a rail round a black hole.
static func stair() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(2.4, 0.06, 4.4), Vector3(0.0, 0.03, 0.0), INK) \
		.box(Vector3(0.16, 1.0, 4.6), Vector3(-1.3, 0.5, 0.0), Color(0.16, 0.36, 0.28)) \
		.box(Vector3(0.16, 1.0, 4.6), Vector3(1.3, 0.5, 0.0), Color(0.16, 0.36, 0.28)) \
		.box(Vector3(2.7, 1.0, 0.16), Vector3(0.0, 0.5, -2.3), Color(0.16, 0.36, 0.28)) \
		.build()


# --- roofs ---

static func vent() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(2.6, 1.0, 1.8), Vector3(0.0, 0.45, 0.0), ROOF.lightened(0.12)) \
		.box(Vector3(2.0, 0.12, 1.3), Vector3(0.0, 1.0, 0.0), ROOF_DARK) \
		.build()


static func roof_tank() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(2.6, 2.6, 1.5, 9, Vector3(0.0, 0.7, 0.0), ROOF.lightened(0.16)) \
		.cylinder(2.2, 2.6, 0.3, 9, Vector3(0.0, 1.55, 0.0), ROOF.lightened(0.06)) \
		.build()


static func skylight() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(5.0, 0.4, 2.4), Vector3(0.0, 0.15, 0.0), ROOF.lightened(0.14)) \
		.box(Vector3(4.6, 0.1, 2.0), Vector3(0.0, 0.38, 0.0), GLASS) \
		.build()


# A set-back tower, standing on a 5 m podium. It throws the long shadows.
static func tower(wide: float, deep: float, high: float, wall: Color, ruin: int) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(wide, high + 3.0, deep), Vector3(0.0, high * 0.5 - 1.5, 0.0), wall)
	var y := 2.0
	while y < high - 1.0:
		kit.box(Vector3(wide + 0.14, 1.2, deep + 0.14), Vector3(0.0, y, 0.0), GLASS)
		y += 3.1
	kit.box(Vector3(wide + 0.4, 0.4, deep + 0.4), Vector3(0.0, high, 0.0), wall.lightened(0.22))
	kit.box(Vector3(wide - 0.8, 0.1, deep - 0.8), Vector3(0.0, high + 0.22, 0.0), ROOF_DARK)
	if ruin == 1:
		kit.box(Vector3(wide * 0.6, 3.0, deep), Vector3(-wide * 0.18, high + 1.6, 0.0), wall.darkened(0.14))
		kit.box(Vector3(wide * 0.3, 2.2, deep * 0.5), Vector3(-wide * 0.28, high + 3.9, -deep * 0.2), wall)
		kit.box(Vector3(0.2, 3.4, 0.2), Vector3(wide * 0.3, high + 1.6, deep * 0.3), Palette.RUST_DARK, Vector3(0.1, 0.0, -0.3))
	elif ruin == 2:
		kit.box(Vector3(3.0, 1.6, 2.4), Vector3(wide * 0.25, high + 0.8, 0.0), wall.darkened(0.2))
		kit.cylinder(2.8, 2.8, 2.2, 8, Vector3(-wide * 0.25, high + 1.1, 0.0), Palette.RUST_DARK)
	else:
		kit.box(Vector3(wide * 0.4, 1.4, deep * 0.4), Vector3(0.0, high + 0.7, 0.0), wall.darkened(0.2))
	return kit.build()


# --- the Tramway and the Institute ---

# A mast for the overhead wire, standing in the reserve.
static func catenary() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.6, 0.5, 0.6), Vector3(0.0, 0.2, 0.0), CONCRETE_DARK) \
		.box(Vector3(0.24, 6.2, 0.24), Vector3(0.0, 3.1, 0.0), Color(0.24, 0.36, 0.32)) \
		.box(Vector3(0.12, 0.12, 4.6), Vector3(0.0, 6.0, -2.0), Color(0.24, 0.36, 0.32)) \
		.box(Vector3(0.1, 0.1, 2.6), Vector3(0.0, 5.4, -1.1), Color(0.24, 0.36, 0.32), Vector3(0.45, 0.0, 0.0)) \
		.build()


# Sixteen metres of blast wall along X, 5.6 m high.
static func blast_panel() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(16.0, 5.8, 2.2), Vector3(0.0, 2.7, 0.0), CONCRETE_LIGHT)
	kit.box(Vector3(16.0, 0.5, 3.0), Vector3(0.0, 5.7, 0.0), CONCRETE)
	kit.box(Vector3(16.0, 0.9, 2.4), Vector3(0.0, 0.5, 0.0), HAZARD)
	for n in 8:
		kit.box(Vector3(1.0, 0.92, 2.44), Vector3(-7.0 + 2.0 * float(n), 0.5, 0.0), INK)
	for x: float in [-7.6, 0.0, 7.6]:
		kit.box(Vector3(0.8, 5.6, 3.0), Vector3(x, 2.6, 0.0), CONCRETE)
	return kit.build()


# Over the gate: a lattice headframe with its winding wheel, thin enough to
# see the road through. Straddles 22 m along X.
static func gatehouse() -> ArrayMesh:
	var kit := ModelKit.new()
	for x: float in [-12.0, 12.0]:
		kit.box(Vector3(2.4, 7.4, 3.6), Vector3(x, 3.6, 0.0), CONCRETE)
		kit.box(Vector3(2.6, 0.4, 3.8), Vector3(x, 7.4, 0.0), HAZARD)
		kit.box(Vector3(0.4, 13.0, 0.4), Vector3(x * 0.82, 12.0, 0.0), STEEL, Vector3(0.0, 0.0, x * 0.03))
	kit.box(Vector3(26.0, 0.6, 1.0), Vector3(0.0, 7.6, 0.0), STEEL_DARK)
	kit.box(Vector3(15.0, 0.4, 0.5), Vector3(0.0, 13.0, 0.0), STEEL)
	kit.box(Vector3(9.0, 0.5, 0.8), Vector3(0.0, 18.2, 0.0), STEEL_DARK)
	for n in 8:
		var angle := TAU * float(n) / 8.0
		kit.box(Vector3(2.9, 0.3, 0.4), Vector3(cos(angle) * 3.4, 18.4 + sin(angle) * 3.4, 0.0), Palette.RUST_DARK, Vector3(0.0, 0.0, angle + HALF_PI))
	for n in 4:
		kit.box(Vector3(6.8, 0.14, 0.2), Vector3(0.0, 18.4, 0.0), Palette.RUST, Vector3(0.0, 0.0, PI * float(n) / 4.0))
	return kit.build()


static func floodlight() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(1.0, 0.6, 1.0), Vector3(0.0, 0.25, 0.0), CONCRETE_DARK) \
		.cylinder(0.2, 0.34, 9.0, 6, Vector3(0.0, 4.5, 0.0), STEEL) \
		.box(Vector3(0.5, 1.4, 3.0), Vector3(0.4, 9.2, 0.0), STEEL_DARK, Vector3(0.0, 0.0, 0.5)) \
		.box(Vector3(0.12, 1.1, 2.7), Vector3(0.72, 9.1, 0.0), Color(0.86, 0.94, 1.0, 0.1), Vector3(0.0, 0.0, 0.5)) \
		.box(Vector3(0.9, 0.12, 2.7), Vector3(0.4, 9.95, 0.0), Color(0.86, 0.94, 1.0, 0.3), Vector3(0.0, 0.0, 0.5)) \
		.build()
