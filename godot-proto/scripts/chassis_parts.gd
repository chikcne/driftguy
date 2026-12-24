class_name ChassisParts
extends RefCounted

# The part of the car that shows each chassis stat, and how it looks at each
# tier. CarModel.set_chassis() puts them on the car, in the garage and on the
# road alike. A part grows with its tier and is absent at tier 0:
#
#   top speed      a rear wing on end plates, and a front splitter
#   acceleration   exhaust stacks through the bonnet, one more a side per tier
#   handling       coilover struts at the wheels
#   max health     armour: door plates, window slats, a rear plate, a bull bar
#   tyre heat      wider tyres
#   nitro tanks    nitro bottles along the sills, one per tier
#   nitro burn     afterburner nozzles on the exhausts
#   scrap pull     a horseshoe magnet on the nose
#
# Positions are in ModelKit's axes (+Z is the car's nose). They keep clear of
# each other; the weapon mounts they share the car with are noted where a part
# comes close to one.

const HALF_PI := PI * 0.5
const TYRE_WIDTH := 0.32
const TYRE_WIDTH_PER_TIER := 0.05
const TYRE_OUTSET_PER_TIER := 0.025

# "name" is what the shop calls the part, "anchor" the point it grows from
# when bought, "view" the camera angle that shows it best (Garage.camera_home
# keys).
const PARTS := {
	Chassis.TOP_SPEED: {"name": "Rear wing", "anchor": Vector3(0.0, 1.4, -2.1), "view": {"yaw_deg": 146.0, "tilt_deg": 16.0, "distance": 7.2}},
	Chassis.ACCELERATION: {"name": "Exhaust stacks", "anchor": Vector3(0.0, 0.9, 1.4), "view": {"yaw_deg": 34.0, "tilt_deg": 30.0, "distance": 5.6}},
	Chassis.HANDLING: {"name": "Coilovers", "anchor": Vector3(0.0, 0.8, 0.0), "view": {"yaw_deg": 62.0, "tilt_deg": 21.0, "distance": 6.0}},
	Chassis.MAX_HEALTH: {"name": "Armour plating", "anchor": Vector3(0.0, 0.8, 0.0), "view": {"yaw_deg": 78.0, "tilt_deg": 13.0, "distance": 6.6}},
	Chassis.TYRE_HEAT: {"name": "Wide tyres", "anchor": Vector3.ZERO, "view": {"yaw_deg": 112.0, "tilt_deg": 9.0, "distance": 6.8}},
	Chassis.NITRO_TANKS: {"name": "Nitro bottles", "anchor": Vector3(0.0, 0.5, 0.0), "view": {"yaw_deg": -84.0, "tilt_deg": 11.0, "distance": 5.6}},
	Chassis.NITRO_BURN: {"name": "Afterburners", "anchor": Vector3(0.0, 0.5, -2.3), "view": {"yaw_deg": 150.0, "tilt_deg": 17.0, "distance": 6.6}},
	Chassis.SCRAP_PULL: {"name": "Scrap magnet", "anchor": Vector3(0.0, 0.95, 1.95), "view": {"yaw_deg": 22.0, "tilt_deg": 24.0, "distance": 5.4}},
}

static var _meshes := {}


static func part_name(stat_id: String) -> String:
	return PARTS[stat_id]["name"] if PARTS.has(stat_id) else ""


# The part's mesh at a tier, or null when the tier shows nothing (tier 0, and
# tyre heat, which changes the wheels instead: see wheel_mesh).
static func mesh(stat_id: String, tier: int) -> ArrayMesh:
	if tier <= 0 or stat_id == Chassis.TYRE_HEAT or not PARTS.has(stat_id):
		return null
	var key := "%s:%d" % [stat_id, tier]
	if not _meshes.has(key):
		var kit := ModelKit.new()
		match stat_id:
			Chassis.TOP_SPEED:
				_wing(kit, tier)
			Chassis.ACCELERATION:
				_stacks(kit, tier)
			Chassis.HANDLING:
				_coilovers(kit, tier)
			Chassis.MAX_HEALTH:
				_plating(kit, tier)
			Chassis.NITRO_TANKS:
				_bottles(kit, tier)
			Chassis.NITRO_BURN:
				_afterburners(kit, tier)
			Chassis.SCRAP_PULL:
				_magnet(kit, tier)
		_meshes[key] = kit.build()
	return _meshes[key]


# A wheel for a tyre-heat tier above 0, around its own axle.
static func wheel_mesh(tier: int) -> ArrayMesh:
	var key := "wheel:%d" % tier
	if not _meshes.has(key):
		var width := TYRE_WIDTH + TYRE_WIDTH_PER_TIER * float(tier)
		var across := Vector3(0.0, 0.0, HALF_PI)
		var diameter := CarModel.WHEEL_RADIUS * 2.0
		var kit := ModelKit.new()
		kit.cylinder(diameter, diameter, width, 10, Vector3.ZERO, Palette.RUBBER, across)
		if tier >= 2:
			kit.cylinder(0.56, 0.56, width + 0.012, 10, Vector3.ZERO, Palette.RAIDER_BONE, across)
		if tier >= 3:
			for side: float in [-1.0, 1.0]:
				kit.cylinder(diameter + 0.035, diameter + 0.035, 0.06, 10, Vector3(side * width * 0.27, 0.0, 0.0), Palette.RUBBER.lightened(0.1), across)
		kit.cylinder(0.4, 0.4, width + 0.024, 6, Vector3.ZERO, Palette.CAR_STRIPE if tier >= 4 else Palette.CAR_STRIPE_ALT, across)
		kit.box(Vector3(width + 0.04, 0.1, 0.5), Vector3.ZERO, Palette.METAL_DARK)
		if tier >= 5:
			kit.box(Vector3(width + 0.06, 0.14, 0.14), Vector3.ZERO, Palette.SCRAP)
		_meshes[key] = kit.build()
	return _meshes[key]


# How far a wheel moves out from its hub, so a wider tyre clears the body.
static func wheel_outset(tier: int) -> float:
	return TYRE_OUTSET_PER_TIER * float(tier)


# A wing above the stock spoiler, clear of the turbine fan behind it and of
# the roof gun's barrels sweeping in front. It rises and widens with the tier;
# a front splitter grows with it.
static func _wing(kit: ModelKit, tier: int) -> void:
	kit.box(Vector3(1.7 + 0.06 * float(tier), 0.05, 0.16 + 0.07 * float(tier)), Vector3(0.0, 0.33, 2.2 + 0.035 * float(tier)), Palette.METAL_DARK)
	if tier == 1:
		kit.box(Vector3(1.78, 0.11, 0.06), Vector3(0.0, 1.36, -2.22), Palette.CAR_STRIPE)
		return
	var lift: float = [0.0, 0.0, 0.2, 0.28, 0.36, 0.44][tier]
	var span := 1.7 + 0.07 * float(tier)
	var chord := 0.32 + 0.04 * float(tier)
	var wing_y := 1.3 + lift
	var rake := Vector3(-0.14, 0.0, 0.0)
	kit.box(Vector3(span, 0.06, chord), Vector3(0.0, wing_y, -2.14), Palette.CAR_BODY, rake)
	kit.box(Vector3(span, 0.02, chord * 0.3), Vector3(0.0, wing_y + 0.045, -2.14 - chord * 0.27), Palette.CAR_STRIPE, rake)
	var plate := 0.2 + 0.03 * float(tier)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, plate, chord + 0.1), Vector3(side * span * 0.5, wing_y + plate * 0.18, -2.14), Palette.CAR_STRIPE)
		kit.box(Vector3(0.06, lift + 0.04, 0.09), Vector3(side * 0.52, 1.28 + lift * 0.5, -2.1), Palette.METAL_DARK)
	if tier >= 4:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.3, 0.04, 0.36), Vector3(side * 1.0, 0.56, 1.93), Palette.CAR_STRIPE, Vector3(0.12, 0.0, -side * 0.2))
	if tier == 5:
		kit.box(Vector3(span - 0.1, 0.04, chord * 0.42), Vector3(0.0, wing_y + 0.17, -2.26), Palette.CAR_STRIPE_ALT, Vector3(-0.36, 0.0, 0.0))


# Pipes through the bonnet either side of the net launcher's mount, raked back.
static func _stacks(kit: ModelKit, tier: int) -> void:
	var length := 0.34 + 0.03 * float(tier)
	var tip: Color = [Palette.RUST_LIGHT, Palette.RUST_LIGHT, Palette.CAR_STRIPE_ALT, Palette.CAR_STRIPE_ALT, Palette.CAR_STRIPE][tier - 1]
	for side: float in [-1.0, 1.0]:
		var lean := Vector3(side * 0.1, 0.96, -0.26)
		var turn := Vector3(-0.26, 0.0, -side * 0.1)
		kit.box(Vector3(0.15, 0.07, 0.26 * float(tier) + 0.04), Vector3(side * 0.6, 0.9, 1.95 - 0.13 * float(tier - 1)), Palette.METAL_DARK)
		for pipe in tier:
			var foot := Vector3(side * 0.6, 0.88, 1.95 - 0.26 * float(pipe))
			kit.cylinder(0.1, 0.12, length, 7, foot + lean * length * 0.5, Palette.METAL, turn)
			kit.cylinder(0.15, 0.12, 0.08, 7, foot + lean * (length - 0.02), tip, turn)


# A sprung strut leaning in over each wheel arch: the front pair, then all
# four, then heavier springs, then remote reservoirs.
static func _coilovers(kit: ModelKit, tier: int) -> void:
	var tall: float = [0.0, 0.3, 0.3, 0.38, 0.38, 0.42][tier]
	var girth: float = [0.0, 0.1, 0.1, 0.13, 0.13, 0.145][tier]
	var spring: Color = [Palette.METAL, Palette.METAL, Palette.METAL, Palette.RAIDER_YELLOW, Palette.RAIDER_YELLOW, Palette.CAR_STRIPE][tier]
	var axles: Array[float] = [CarBody.AXLE_FRONT]
	if tier >= 2:
		axles.append(-CarBody.AXLE_REAR)
	for z in axles:
		for side: float in [-1.0, 1.0]:
			_strut(kit, Vector3(side * 1.0, 0.76, z), side, tall, girth, spring)
			kit.box(Vector3(0.2, 0.05, 0.16), Vector3(side * 0.9, 0.79 + tall, z), Palette.SCRAP if tier == 5 else Palette.METAL_DARK)
			if tier >= 4:
				kit.cylinder(0.08, 0.08, 0.24, 6, Vector3(side * 0.99, 0.92, z - 0.2), Palette.TEAL)
				kit.cylinder(0.05, 0.05, 0.05, 6, Vector3(side * 0.99, 1.06, z - 0.2), Palette.METAL_DARK)


static func _strut(kit: ModelKit, foot: Vector3, side: float, tall: float, girth: float, spring: Color) -> void:
	var middle := foot + Vector3(-side * 0.05, tall * 0.5, 0.0)
	var turn := Vector3(0.0, 0.0, side * atan2(0.1, tall))
	kit.cylinder(0.06, 0.06, tall, 6, middle, Palette.METAL_DARK, turn)
	kit.cylinder(girth, girth, tall * 0.66, 8, middle, spring, turn)
	for coil in 3:
		var up := (float(coil) - 1.0) * tall * 0.22
		kit.cylinder(girth + 0.035, girth + 0.035, 0.035, 8, middle + Vector3(-side * 0.1 * up / tall, up, 0.0), spring.darkened(0.4), turn)


# Plate bolted on in layers. The bull bar sits below the bonnet line, under
# the scrap magnet.
static func _plating(kit: ModelKit, tier: int) -> void:
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.36, 1.3), Vector3(side * 0.93, 0.69, -0.05), Palette.METAL)
		for rivet_z: float in [-0.6, 0.5]:
			for rivet_y: float in [0.56, 0.82]:
				kit.box(Vector3(0.03, 0.05, 0.05), Vector3(side * 0.955, rivet_y, rivet_z), Palette.METAL_DARK)
		if tier >= 2:
			for slat in 3:
				kit.box(Vector3(0.05, 0.07, 1.84), Vector3(side * 0.8, 0.95 + 0.13 * float(slat), -0.3), Palette.METAL_DARK)
		if tier >= 5:
			kit.box(Vector3(0.04, 0.2, 1.12), Vector3(side * 0.972, 0.7, -0.05), Palette.RUST)
			kit.box(Vector3(0.06, 0.05, 1.32), Vector3(side * 0.94, 0.89, -0.05), Palette.RAIDER_YELLOW)
	if tier >= 3:
		kit.box(Vector3(1.5, 0.4, 0.05), Vector3(0.0, 1.08, -1.28), Palette.METAL)
		for slit_y: float in [1.0, 1.14]:
			kit.box(Vector3(1.1, 0.04, 0.06), Vector3(0.0, slit_y, -1.285), Palette.RAIDER_BLACK)
		kit.box(Vector3(1.62, 0.05, 0.3), Vector3(0.0, 1.31, 0.76), Palette.METAL, Vector3(0.38, 0.0, 0.0))
	if tier >= 4:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.08, 0.5, 0.08), Vector3(side * 0.52, 0.64, 2.36), Palette.METAL_DARK)
			kit.box(Vector3(0.08, 0.08, 0.2), Vector3(side * 0.52, 0.46, 2.28), Palette.METAL_DARK)
		for bar_y: float in [0.5, 0.82]:
			kit.cylinder(0.08, 0.08, 1.56, 6, Vector3(0.0, bar_y, 2.38), Palette.METAL, Vector3(0.0, 0.0, HALF_PI))
	if tier >= 5:
		kit.box(Vector3(1.5, 0.04, 1.2), Vector3(0.0, 1.43, -0.52), Palette.METAL)


# One bottle per tier on the sills between the wheels, in front of the door
# plates; the fifth stands behind the cab.
static func _bottles(kit: ModelKit, tier: int) -> void:
	var sills := [Vector2(-1.07, 0.45), Vector2(1.07, 0.45), Vector2(-1.05, 0.7), Vector2(1.05, 0.7)]
	var lying := Vector3(HALF_PI, 0.0, 0.0)
	for i in mini(tier, 4):
		var at := Vector3(sills[i].x, sills[i].y, -0.1)
		kit.cylinder(0.21, 0.21, 0.76, 8, at, Palette.NITRO_CYAN, lying)
		kit.cylinder(0.09, 0.21, 0.1, 8, at + Vector3(0.0, 0.0, 0.43), Palette.NITRO_CYAN, lying)
		kit.cylinder(0.07, 0.07, 0.1, 6, at + Vector3(0.0, 0.0, 0.52), Palette.METAL_DARK, lying)
		kit.box(Vector3(0.12, 0.03, 0.03), Vector3(at.x, at.y + 0.05, at.z + 0.55), Palette.CAR_STRIPE)
		for strap_z: float in [-0.22, 0.2]:
			kit.cylinder(0.235, 0.235, 0.05, 8, at + Vector3(0.0, 0.0, strap_z), Palette.METAL_DARK, lying)
		kit.box(Vector3(0.12, 0.06, 0.5), Vector3(signf(at.x) * 0.95, at.y, at.z), Palette.METAL_DARK)
	if tier >= 5:
		var at := Vector3(-0.5, 1.2, -1.64)
		kit.cylinder(0.26, 0.26, 0.6, 8, at, Palette.NITRO_CYAN)
		kit.cylinder(0.1, 0.26, 0.1, 8, at + Vector3(0.0, 0.35, 0.0), Palette.NITRO_CYAN)
		kit.cylinder(0.08, 0.08, 0.1, 6, at + Vector3(0.0, 0.44, 0.0), Palette.METAL_DARK)
		kit.cylinder(0.285, 0.285, 0.05, 8, at + Vector3(0.0, 0.08, 0.0), Palette.METAL_DARK)
		kit.box(Vector3(0.36, 0.05, 0.36), Vector3(at.x, 0.89, at.z), Palette.METAL_DARK)


# A flared nozzle over each exhaust tip, where the nitro flames come out.
static func _afterburners(kit: ModelKit, tier: int) -> void:
	var bore := 0.2 + 0.03 * float(tier)
	var length := 0.22 + 0.06 * float(tier)
	var lying := Vector3(HALF_PI, 0.0, 0.0)
	var shroud := Palette.TEAL_DARK if tier >= 3 else Palette.METAL_DARK
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * CarModel.EXHAUST_HALF_SPAN, CarModel.EXHAUST_HEIGHT, -CarModel.EXHAUST_REAR - length * 0.5 + 0.06)
		kit.cylinder(bore * 0.78, bore, length, 8, at, shroud, lying)
		for ring in mini(tier, 3):
			kit.cylinder(bore + 0.03, bore + 0.03, 0.035, 8, at + Vector3(0.0, 0.0, length * (0.34 - 0.3 * float(ring))), Palette.NITRO_CYAN, lying)
		if tier >= 4:
			kit.cylinder(bore * 0.5, bore * 0.72, 0.04, 8, at + Vector3(0.0, 0.0, -length * 0.5 - 0.01), Palette.NITRO_CORE, lying)
		if tier >= 5:
			for petal in 4:
				var around := float(petal) / 4.0 * TAU + PI * 0.25
				kit.box(Vector3(0.12, 0.03, 0.16), at + Vector3(cos(around) * bore * 0.52, sin(around) * bore * 0.52, -length * 0.5 - 0.05), Palette.METAL, Vector3(0.0, 0.0, -around + HALF_PI))


# A horseshoe magnet over the nose, ahead of the net launcher's mount.
static func _magnet(kit: ModelKit, tier: int) -> void:
	var grown := 0.78 + 0.07 * float(tier)
	var apart := 0.22 * grown
	var length := 0.6 * grown
	var thick := 0.15 * grown
	var y := 0.93 + thick * 0.5
	var z := 1.99
	kit.box(Vector3(0.3 * grown, 0.05, 0.4 * grown), Vector3(0.0, 0.9, z - 0.1), Palette.METAL_DARK)
	kit.box(Vector3(apart * 2.0 + thick, thick, thick), Vector3(0.0, y, z - length * 0.5 - thick * 0.5), Palette.CAR_STRIPE)
	var windings: int = [1, 1, 2, 2, 3][tier - 1]
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(thick, thick, length), Vector3(side * apart, y, z), Palette.CAR_STRIPE)
		kit.box(Vector3(thick + 0.01, thick + 0.01, 0.16 * grown), Vector3(side * apart, y, z + length * 0.5 + 0.08 * grown), Palette.RAIDER_BONE)
		for winding in windings:
			kit.box(Vector3(thick + 0.06, thick + 0.06, 0.09), Vector3(side * apart, y, z - length * 0.32 + 0.14 * float(winding)), Palette.RUST_LIGHT)
		if tier >= 4:
			kit.box(Vector3(0.1, 0.1, 0.24), Vector3(side * 0.84, 0.5, 2.3), Palette.CAR_STRIPE)
			kit.box(Vector3(0.11, 0.11, 0.08), Vector3(side * 0.84, 0.5, 2.46), Palette.RAIDER_BONE)
		if tier >= 5:
			kit.blob(0.07, Vector3(side * apart, y, z + length * 0.5 + 0.2 * grown), Palette.NITRO_CYAN, Vector3.ONE, 0.1, 4)
