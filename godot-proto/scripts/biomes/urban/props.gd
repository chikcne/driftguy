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
		"shelter": plain.call("shelter", shelter()),
		"planter": plain.call("planter", planter()),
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
		"stairhead": plain.call("stairhead", stairhead()),
		"dish": plain.call("dish", roof_dish()),
		"billboard0": plain.call("billboard0", billboard(0)),
		"billboard1": plain.call("billboard1", billboard(1)),
		"billboard2": plain.call("billboard2", billboard(2)),
		"catenary": plain.call("catenary", catenary()),
		"crossing": plain.call("crossing", SuburbProps.crossing_post()),
		"panel": plain.call("panel", blast_panel()),
		"gatehouse": plain.call("gatehouse", gatehouse()),
		"floodlight": plain.call("floodlight", floodlight()),
		"tower1": plain.call("tower1", tower_deco()),
		"tower2": plain.call("tower2", tower_brutalist()),
		"tower3": plain.call("tower3", tower_silos()),
		"tower4": plain.call("tower4", tower_ruin()),
		"tower5": plain.call("tower5", tower_rotunda()),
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


# Mid-century transit waiting shelter / commuter kiosk (7.6 m along X, cantilevered canopy).
static func shelter() -> ArrayMesh:
	var kit := ModelKit.new()
	var copper := Color(0.24, 0.48, 0.46)
	var bench := Color(0.56, 0.42, 0.28)
	kit.box(Vector3(7.6, 0.24, 2.8), Vector3(0.0, 0.12, 0.0), CONCRETE_DARK)
	# Back glass-and-concrete windbreak wall (+Z = north side)
	kit.box(Vector3(7.2, 2.5, 0.22), Vector3(0.0, 1.45, 1.1), Color(0.16, 0.26, 0.32))
	kit.box(Vector3(7.4, 0.32, 0.3), Vector3(0.0, 2.72, 1.1), CONCRETE_LIGHT)
	for x: float in [-3.4, 0.0, 3.4]:
		kit.box(Vector3(0.26, 2.8, 0.26), Vector3(x, 1.5, 1.08), STEEL_DARK)
	# Cantilevered sloped roof canopy + copper trim edge
	kit.box(Vector3(8.2, 0.26, 3.4), Vector3(0.0, 3.05, 0.0), CONCRETE_LIGHT, Vector3(0.08, 0.0, 0.0))
	kit.box(Vector3(8.3, 0.18, 0.28), Vector3(0.0, 2.94, -1.65), copper)
	# Bench + illuminated route-map board on the west end
	kit.box(Vector3(4.6, 0.14, 0.65), Vector3(0.6, 0.68, 0.55), bench)
	kit.box(Vector3(0.2, 0.52, 0.55), Vector3(-1.3, 0.38, 0.55), STEEL_DARK)
	kit.box(Vector3(0.2, 0.52, 0.55), Vector3(2.5, 0.38, 0.55), STEEL_DARK)
	kit.box(Vector3(1.4, 1.65, 0.22), Vector3(-2.5, 1.55, 0.72), STEEL_DARK)
	kit.box(Vector3(1.15, 1.35, 0.12), Vector3(-2.5, 1.55, 0.58), Color(0.95, 0.84, 0.52, 0.45))
	return kit.build()


# Low concrete civic planter island with matte urban greenery (6.0 x 3.2 m).
static func planter() -> ArrayMesh:
	var kit := ModelKit.new()
	var soil := Color(0.30, 0.26, 0.22)
	var leaf_a := Color(0.30, 0.48, 0.30)
	var leaf_b := Color(0.40, 0.56, 0.32)
	kit.box(Vector3(6.0, 0.75, 3.2), Vector3(0.0, 0.35, 0.0), CONCRETE)
	kit.box(Vector3(6.2, 0.16, 3.4), Vector3(0.0, 0.78, 0.0), CONCRETE_LIGHT)
	kit.box(Vector3(5.2, 0.12, 2.4), Vector3(0.0, 0.76, 0.0), soil)
	kit.blob(1.15, Vector3(-1.4, 1.35, 0.15), leaf_a, Vector3(1.25, 0.85, 1.05), 0.24, 11)
	kit.blob(0.95, Vector3(0.2, 1.25, -0.25), leaf_b, Vector3(1.15, 0.78, 1.0), 0.26, 17)
	kit.blob(1.10, Vector3(1.55, 1.3, 0.1), leaf_a.lightened(0.06), Vector3(1.2, 0.82, 1.05), 0.24, 23)
	return kit.build()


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

# Industrial multi-unit HVAC chiller skid with twin fan cowls and duct elbow.
static func vent() -> ArrayMesh:
	var kit := ModelKit.new()
	var body := Color(0.56, 0.58, 0.60)
	var trim := Color(0.72, 0.72, 0.70)
	# Steel skid frame
	kit.box(Vector3(3.8, 0.24, 2.5), Vector3(0.0, 0.12, 0.0), STEEL_DARK)
	# Main chiller housing + top overhanging lid
	kit.box(Vector3(3.5, 1.25, 2.2), Vector3(0.0, 0.85, 0.0), body)
	kit.box(Vector3(3.7, 0.16, 2.4), Vector3(0.0, 1.54, 0.0), trim)
	# Louvered side grille recesses
	for sx: float in [-0.85, 0.85]:
		kit.box(Vector3(1.25, 0.75, 2.28), Vector3(sx, 0.85, 0.0), STEEL_DARK)
		# Top exhaust fan shrouds
		kit.cylinder(1.15, 1.25, 0.34, 10, Vector3(sx, 1.76, 0.0), STEEL)
		kit.cylinder(0.82, 0.82, 0.14, 10, Vector3(sx, 1.92, 0.0), INK)
	# Connected sheet-metal duct elbow dropping to roof
	kit.box(Vector3(1.1, 0.55, 0.9), Vector3(2.1, 0.72, 0.0), trim.darkened(0.08))
	kit.box(Vector3(0.7, 0.65, 0.85), Vector3(2.45, 0.32, 0.0), body.darkened(0.1))
	return kit.build()


# Classic elevated rooftop water tower on braced steel trestle legs with conical roof.
static func roof_tank() -> ArrayMesh:
	var kit := ModelKit.new()
	var barrel := Color(0.54, 0.44, 0.34)
	var copper := Color(0.26, 0.48, 0.44)
	# Four splayed steel legs + cross braces
	for sx: float in [-1.05, 1.05]:
		for sz: float in [-1.05, 1.05]:
			kit.box(Vector3(0.24, 2.6, 0.24), Vector3(sx, 1.25, sz), STEEL_DARK, Vector3(-sz * 0.1, 0.0, sx * 0.1))
	kit.box(Vector3(2.4, 0.16, 2.4), Vector3(0.0, 2.45, 0.0), STEEL)
	kit.box(Vector3(2.2, 0.12, 0.12), Vector3(0.0, 1.25, 1.05), STEEL_DARK)
	kit.box(Vector3(2.2, 0.12, 0.12), Vector3(0.0, 1.25, -1.05), STEEL_DARK)
	kit.box(Vector3(0.12, 0.12, 2.2), Vector3(1.05, 1.25, 0.0), STEEL_DARK)
	kit.box(Vector3(0.12, 0.12, 2.2), Vector3(-1.05, 1.25, 0.0), STEEL_DARK)
	# Wooden/steel stave tank + iron tension hoops + conical copper cap
	kit.cylinder(3.1, 3.2, 2.5, 12, Vector3(0.0, 3.75, 0.0), barrel)
	for hy: float in [2.95, 3.75, 4.55]:
		kit.cylinder(3.26, 3.26, 0.14, 12, Vector3(0.0, hy, 0.0), STEEL_DARK)
	kit.cylinder(0.25, 3.5, 1.15, 12, Vector3(0.0, 5.55, 0.0), copper)
	kit.cylinder(0.14, 0.14, 0.85, 6, Vector3(0.0, 6.4, 0.0), STEEL_DARK)
	return kit.build()


# Pitched glass skylight monitor with concrete curb and steel mullions.
static func skylight() -> ArrayMesh:
	var kit := ModelKit.new()
	var teal_glass := Color(0.16, 0.28, 0.35)
	kit.box(Vector3(6.2, 0.55, 3.2), Vector3(0.0, 0.25, 0.0), CONCRETE)
	kit.box(Vector3(5.8, 0.18, 1.65), Vector3(0.0, 0.88, 0.72), teal_glass, Vector3(0.46, 0.0, 0.0))
	kit.box(Vector3(5.8, 0.18, 1.65), Vector3(0.0, 0.88, -0.72), teal_glass.lightened(0.08), Vector3(-0.46, 0.0, 0.0))
	kit.box(Vector3(6.1, 0.22, 0.3), Vector3(0.0, 1.28, 0.0), CONCRETE_LIGHT)
	for x: float in [-2.85, -0.95, 0.95, 2.85]:
		kit.box(Vector3(0.16, 0.85, 3.0), Vector3(x, 0.82, 0.0), STEEL_DARK)
	return kit.build()


# Brutalist rooftop stairwell bulkhead with cantilevered concrete rain hood.
static func stairhead() -> ArrayMesh:
	var kit := ModelKit.new()
	var body := Color(0.66, 0.64, 0.60)
	kit.box(Vector3(4.8, 2.8, 3.4), Vector3(0.0, 1.35, 0.0), body)
	kit.box(Vector3(5.3, 0.34, 4.1), Vector3(0.0, 2.85, -0.25), CONCRETE_LIGHT)
	# Recessed door facing south (-Z toward camera) + yellow safety header
	kit.box(Vector3(1.4, 2.1, 0.2), Vector3(-0.8, 1.05, -1.72), STEEL_DARK)
	kit.box(Vector3(1.6, 0.26, 0.32), Vector3(-0.8, 2.25, -1.78), HAZARD)
	# Clerestory louver vent on east side
	kit.box(Vector3(1.4, 0.7, 0.18), Vector3(1.1, 1.9, -1.72), GLASS)
	return kit.build()


# Rooftop communications relay shack + steel mast + parabolic dish + red beacon.
static func roof_dish() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(3.4, 1.8, 2.8), Vector3(0.0, 0.85, 0.0), CONCRETE)
	kit.box(Vector3(3.7, 0.22, 3.1), Vector3(0.0, 1.84, 0.0), CONCRETE_LIGHT)
	kit.cylinder(0.18, 0.38, 6.2, 6, Vector3(0.4, 4.8, 0.2), STEEL)
	kit.box(Vector3(2.4, 0.14, 0.14), Vector3(0.4, 6.3, 0.2), STEEL_DARK)
	# Angled parabolic dish
	kit.cylinder(2.6, 0.6, 0.55, 10, Vector3(-0.6, 4.6, -0.5), CONCRETE_LIGHT, Vector3(-0.85, 0.4, 0.0))
	kit.cylinder(0.14, 0.14, 1.1, 6, Vector3(-0.9, 4.9, -0.9), STEEL_DARK, Vector3(-0.85, 0.4, 0.0))
	# Red aviation warning beacon (self-lit)
	kit.box(Vector3(0.32, 0.36, 0.32), Vector3(0.4, 8.05, 0.2), Color(1.0, 0.24, 0.18, 0.25))
	return kit.build()


# Bold retro-urban graphic rooftop billboard on steel A-frame trusses, facing south (-Z).
static func billboard(variant: int) -> ArrayMesh:
	var kit := ModelKit.new()
	var bg := Color(0.68, 0.28, 0.22)
	var stripe := Color(0.86, 0.80, 0.68)
	var accent := Color(0.16, 0.22, 0.28)
	if variant == 1:
		bg = Color(0.20, 0.44, 0.46)
		stripe = Color(0.82, 0.64, 0.24)
		accent = Color(0.86, 0.83, 0.76)
	elif variant == 2:
		bg = Color(0.18, 0.19, 0.22)
		stripe = HAZARD
		accent = Color(0.86, 0.84, 0.78)
	# Steel support legs & diagonal back braces
	for x: float in [-4.4, -1.5, 1.5, 4.4]:
		kit.box(Vector3(0.26, 5.2, 0.26), Vector3(x, 2.5, 0.35), STEEL_DARK)
		kit.box(Vector3(0.2, 4.8, 0.2), Vector3(x, 2.3, 1.65), STEEL_DARK, Vector3(0.52, 0.0, 0.0))
	# Service catwalk ledge along the bottom of the board
	kit.box(Vector3(11.4, 0.18, 1.1), Vector3(0.0, 1.45, -0.35), STEEL)
	# Framed graphic signboard
	kit.box(Vector3(11.2, 3.8, 0.36), Vector3(0.0, 3.55, 0.0), STEEL_DARK)
	kit.box(Vector3(10.6, 3.3, 0.16), Vector3(0.0, 3.55, -0.18), bg)
	# Bold modernist graphic shapes on the south-facing front (-Z)
	if variant == 0:
		kit.box(Vector3(3.6, 3.3, 0.12), Vector3(-3.5, 3.55, -0.24), stripe)
		kit.box(Vector3(5.6, 0.65, 0.12), Vector3(1.8, 4.2, -0.24), stripe)
		kit.box(Vector3(4.2, 0.45, 0.12), Vector3(1.2, 3.1, -0.24), accent)
	elif variant == 1:
		kit.box(Vector3(10.6, 0.9, 0.12), Vector3(0.0, 4.45, -0.24), stripe)
		kit.cylinder(2.1, 2.1, 0.16, 12, Vector3(-2.8, 3.1, -0.24), accent, Vector3(HALF_PI, 0.0, 0.0))
		kit.box(Vector3(4.4, 0.55, 0.12), Vector3(2.2, 3.1, -0.24), accent)
	else:
		for n in 5:
			kit.box(Vector3(1.1, 3.1, 0.12), Vector3(-4.0 + float(n) * 2.0, 3.55, -0.24), stripe if n % 2 == 0 else accent, Vector3(0.0, 0.0, 0.25))
	# Three warm overhead sign floodlight arms (subtle self-lit lamps!)
	for x: float in [-3.4, 0.0, 3.4]:
		kit.box(Vector3(0.14, 0.14, 1.3), Vector3(x, 5.5, -0.65), STEEL_DARK)
		kit.box(Vector3(0.55, 0.2, 0.35), Vector3(x, 5.45, -1.25), Color(1.0, 0.80, 0.45, 0.35))
	return kit.build()


# --- Set-back architectural towers (max 20x14 m footprint, <= 26 m tall) ---

# Tower 1: Art-Deco Stepped Ziggurat Spire with fluted pilasters and copper crown.
static func tower_deco() -> ArrayMesh:
	var kit := ModelKit.new()
	var stone := Color(0.75, 0.71, 0.63)
	var trim := Color(0.86, 0.83, 0.75)
	var copper := Color(0.24, 0.50, 0.47)
	var glass := Color(0.14, 0.22, 0.28)
	# Tier 1 base (18.5 x 13 x 9.5 m)
	kit.box(Vector3(18.5, 11.5, 13.0), Vector3(0.0, 3.75, 0.0), stone)
	for y: float in [2.2, 5.4, 8.2]:
		kit.box(Vector3(18.75, 1.35, 13.25), Vector3(0.0, y, 0.0), glass)
	# Vertical fluted Art-Deco pilasters wrapping Tier 1
	for x: float in [-8.4, -4.2, 0.0, 4.2, 8.4]:
		kit.box(Vector3(1.15, 10.6, 13.65), Vector3(x, 4.4, 0.0), trim)
	for z: float in [-5.6, 0.0, 5.6]:
		kit.box(Vector3(19.1, 10.6, 1.15), Vector3(0.0, 4.4, z), trim)
	kit.box(Vector3(19.3, 0.6, 13.8), Vector3(0.0, 9.7, 0.0), trim)
	kit.box(Vector3(17.8, 0.2, 12.2), Vector3(0.0, 10.05, 0.0), ROOF_DARK)

	# Tier 2 setback (13.4 x 9.6 x 7.5 m)
	kit.box(Vector3(13.4, 7.6, 9.6), Vector3(0.0, 13.6, 0.0), stone.lightened(0.04))
	for y: float in [11.6, 14.6]:
		kit.box(Vector3(13.6, 1.35, 9.8), Vector3(0.0, y, 0.0), glass)
	for x: float in [-5.8, -2.0, 2.0, 5.8]:
		kit.box(Vector3(0.95, 7.9, 10.1), Vector3(x, 13.7, 0.0), trim)
	kit.box(Vector3(14.1, 0.55, 10.3), Vector3(0.0, 17.5, 0.0), copper)

	# Tier 3 crown + verdigris copper ziggurat & radio spire (up to 25.5 m)
	kit.box(Vector3(8.2, 4.4, 6.2), Vector3(0.0, 19.6, 0.0), trim)
	kit.box(Vector3(8.45, 1.25, 6.45), Vector3(0.0, 19.6, 0.0), Color(1.0, 0.78, 0.44, 0.55))
	kit.box(Vector3(6.4, 1.3, 4.6), Vector3(0.0, 22.3, 0.0), copper)
	kit.box(Vector3(3.8, 1.0, 2.8), Vector3(0.0, 23.4, 0.0), copper.lightened(0.08))
	kit.cylinder(0.18, 0.55, 3.6, 8, Vector3(0.0, 25.4, 0.0), trim)
	kit.box(Vector3(0.36, 0.36, 0.36), Vector3(0.0, 27.3, 0.0), Color(1.0, 0.28, 0.20, 0.25))
	return kit.build()


# Tower 2: Brutalist Cantilevered Megastructure with exo-fins & asymmetric overhang.
static func tower_brutalist() -> ArrayMesh:
	var kit := ModelKit.new()
	var conc := Color(0.56, 0.56, 0.55)
	var conc_l := Color(0.72, 0.71, 0.69)
	var conc_d := Color(0.38, 0.39, 0.41)
	var ochre := Color(0.76, 0.56, 0.18)
	# Core shaft (12.5 x 11 x 16.5 m)
	kit.box(Vector3(12.5, 18.5, 11.0), Vector3(-1.2, 7.25, 0.0), conc)
	for y: float in [2.6, 5.8, 9.0, 12.2, 15.2]:
		kit.box(Vector3(12.75, 1.45, 11.25), Vector3(-1.2, y, 0.0), GLASS)
	# Deep exterior brutalist concrete vertical ribs
	for x: float in [-6.8, -4.0, -1.2, 1.6, 4.4]:
		kit.box(Vector3(0.65, 17.0, 11.9), Vector3(x, 8.2, 0.0), conc_l)
	# Dramatic cantilevered executive penthouse block jutting east (+3.8 m)!
	kit.box(Vector3(16.6, 6.2, 11.6), Vector3(1.4, 19.6, 0.0), conc_d)
	kit.box(Vector3(16.9, 1.6, 11.9), Vector3(1.4, 19.7, 0.0), GLASS)
	kit.box(Vector3(17.2, 0.65, 12.2), Vector3(1.4, 22.9, 0.0), conc_l)
	kit.box(Vector3(15.6, 0.2, 10.6), Vector3(1.4, 23.25, 0.0), ROOF_DARK)
	kit.box(Vector3(16.9, 0.5, 11.85), Vector3(1.4, 17.0, 0.0), ochre)
	# Heavy diagonal concrete knee-braces supporting the cantilever
	for z: float in [-4.0, 0.0, 4.0]:
		kit.box(Vector3(0.95, 5.8, 0.95), Vector3(6.2, 14.8, z), conc_l, Vector3(0.0, 0.0, -0.52))
	# Twin elevator cores + rusted rooftop maintenance jib
	kit.box(Vector3(4.2, 3.2, 4.4), Vector3(-3.8, 24.6, -2.0), conc)
	kit.box(Vector3(3.4, 2.4, 3.4), Vector3(4.4, 24.2, 2.2), conc_d)
	kit.box(Vector3(7.5, 0.35, 0.35), Vector3(1.2, 25.4, -2.0), Palette.RUST_DARK, Vector3(0.0, 0.25, 0.14))
	return kit.build()


# Tower 3: Industrial Twin Silos & Elevated Glazed Skybridge Complex.
static func tower_silos() -> ArrayMesh:
	var kit := ModelKit.new()
	var brick := Color(0.62, 0.42, 0.34)
	var conc := Color(0.56, 0.55, 0.54)
	var trim := Color(0.76, 0.72, 0.66)
	# Podium base
	kit.box(Vector3(19.0, 6.2, 11.6), Vector3(0.0, 1.8, 0.0), brick)
	kit.box(Vector3(19.4, 0.48, 12.0), Vector3(0.0, 5.0, 0.0), trim)
	kit.box(Vector3(19.1, 0.55, 11.75), Vector3(0.0, 1.6, 0.0), HAZARD)
	# Twin ribbed concrete/steel silos
	for sx: float in [-5.2, 5.2]:
		kit.cylinder(7.6, 7.8, 11.0, 12, Vector3(sx, 10.2, 0.0), conc)
		for hy: float in [6.8, 10.2, 13.6]:
			kit.cylinder(8.1, 8.1, 0.45, 12, Vector3(sx, hy, 0.0), STEEL_DARK)
		kit.cylinder(8.2, 8.2, 0.55, 12, Vector3(sx, 15.8, 0.0), trim)
		kit.cylinder(2.2, 7.4, 1.8, 12, Vector3(sx, 16.9, 0.0), brick.darkened(0.08))
		kit.cylinder(1.4, 1.4, 2.2, 8, Vector3(sx, 18.6, 0.0), STEEL_DARK)
	# Elevated glazed skybridge connecting the two silos
	kit.box(Vector3(9.4, 2.8, 4.2), Vector3(0.0, 11.6, 0.0), STEEL_DARK)
	kit.box(Vector3(8.8, 1.5, 4.4), Vector3(0.0, 11.6, 0.0), Color(0.16, 0.28, 0.34))
	kit.box(Vector3(9.6, 0.3, 4.6), Vector3(0.0, 13.1, 0.0), trim)
	# Exterior vertical industrial exhaust stacks
	for sx: float in [-1.6, 1.6]:
		kit.cylinder(0.95, 1.1, 14.5, 8, Vector3(sx, 11.8, -4.4), Palette.RUST_DARK)
	return kit.build()


# Tower 4: Sheared / Half-Collapsed Highrise Ruin with exposed steel girders.
static func tower_ruin() -> ArrayMesh:
	var kit := ModelKit.new()
	var wall := Color(0.48, 0.50, 0.55)
	var trim := Color(0.68, 0.70, 0.72)
	# Intact west half (8 x 11 x 20 m) with strong structural frame
	kit.box(Vector3(8.2, 21.5, 11.2), Vector3(-3.4, 8.75, 0.0), wall)
	for y: float in [2.5, 5.8, 9.1, 12.4, 15.7, 18.5]:
		kit.box(Vector3(8.5, 1.4, 11.5), Vector3(-3.4, y, 0.0), GLASS)
		kit.box(Vector3(8.7, 0.36, 11.7), Vector3(-3.4, y + 0.9, 0.0), trim)
	kit.box(Vector3(8.8, 0.45, 11.8), Vector3(-3.4, 19.7, 0.0), trim)
	kit.box(Vector3(3.6, 2.4, 4.0), Vector3(-4.6, 21.0, -2.0), wall.darkened(0.12))

	# Sheared east half: stepped broken lower floors + exposed steel I-beam girders!
	kit.box(Vector3(7.6, 10.5, 11.0), Vector3(4.2, 3.25, 0.0), wall.darkened(0.08))
	for y: float in [2.5, 5.8]:
		kit.box(Vector3(7.8, 1.4, 11.2), Vector3(4.2, y, 0.0), GLASS)
	kit.box(Vector3(8.0, 0.5, 11.4), Vector3(4.2, 8.6, 0.0), trim.darkened(0.1))
	# Partially collapsed upper slab leaning diagonally down from the shear line
	kit.box(Vector3(6.8, 0.55, 8.8), Vector3(3.4, 11.8, -0.6), trim, Vector3(0.12, 0.08, -0.46))
	# Exposed dark-steel floor girders and bent rebar jutting out of the shear face!
	for y: float in [12.4, 15.7, 18.5]:
		for z: float in [-3.8, 0.0, 3.8]:
			var reach := 4.4 if y < 14.0 else (3.1 if y < 17.0 else 2.2)
			kit.box(Vector3(reach, 0.26, 0.26), Vector3(0.7 + reach * 0.5, y, z), Palette.RUST_DARK, Vector3(0.0, 0.0, -0.08))
	# Tilted antenna mast
	kit.box(Vector3(0.24, 5.4, 0.24), Vector3(-1.4, 21.8, 2.6), STEEL_DARK, Vector3(0.16, 0.0, -0.28))
	return kit.build()


# Tower 5: Mid-Century Civic Pavilion with Concrete Brise-Soleil & Copper Rotunda.
static func tower_rotunda() -> ArrayMesh:
	var kit := ModelKit.new()
	var travertine := Color(0.80, 0.77, 0.70)
	var copper := Color(0.25, 0.52, 0.48)
	var teal := Color(0.14, 0.25, 0.32)
	# Recessed teal-glass core (17.5 x 11 x 9.5 m)
	kit.box(Vector3(17.5, 11.0, 11.0), Vector3(0.0, 4.0, 0.0), teal)
	# Crisp floating horizontal floor slabs
	for y: float in [3.2, 6.4]:
		kit.box(Vector3(19.4, 0.48, 12.8), Vector3(0.0, y, 0.0), travertine)
	# Rhythmic exterior white concrete brise-soleil cage fins
	for n in 7:
		var x := lerpf(-9.2, 9.2, float(n) / 6.0)
		kit.box(Vector3(0.48, 9.8, 13.0), Vector3(x, 4.7, 0.0), travertine)
	for z: float in [-6.2, 0.0, 6.2]:
		kit.box(Vector3(19.6, 9.8, 0.48), Vector3(0.0, 4.7, z), travertine)
	# Wide dramatic floating cantilevered roof slab!
	kit.box(Vector3(21.2, 0.85, 14.4), Vector3(0.0, 9.9, 0.0), travertine.lightened(0.06))
	kit.box(Vector3(19.6, 0.22, 12.8), Vector3(0.0, 10.4, 0.0), ROOF_DARK)
	# Dramatic oxidized-copper & glass circular rotunda dome crown!
	kit.cylinder(9.2, 9.6, 2.2, 14, Vector3(0.0, 11.4, 0.0), travertine)
	kit.cylinder(8.6, 8.6, 1.35, 14, Vector3(0.0, 11.6, 0.0), teal)
	kit.cylinder(9.8, 9.8, 0.4, 14, Vector3(0.0, 12.7, 0.0), travertine.lightened(0.05))
	kit.cylinder(5.8, 8.8, 2.1, 14, Vector3(0.0, 13.9, 0.0), copper)
	kit.cylinder(2.6, 5.6, 1.1, 14, Vector3(0.0, 15.45, 0.0), copper.lightened(0.08))
	kit.cylinder(0.9, 0.9, 1.2, 8, Vector3(0.0, 16.5, 0.0), Color(1.0, 0.82, 0.48, 0.45))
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
