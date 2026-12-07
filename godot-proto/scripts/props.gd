class_name Props
extends RefCounted

# Direct port of src/props.ts: all 16 procedural wasteland props,
# collider definitions, underground root meshes, loose physics specs, and tire stacks.

const HALF_PI := PI * 0.5
const TIRE_DIAMETER := 1.1
const TIRE_HEIGHT := 0.36
const TIRE_TREAD_POINTS := 8
const TIRE_STACK_FOOTPRINT := 1.75

const TIRE_STACK := [
	{ "name": "tire", "x": 0.0, "y": 0.0, "z": 0.0 },
	{ "name": "tireDark", "x": 0.08, "y": TIRE_HEIGHT + 0.01, "z": 0.05 },
	{ "name": "tire", "x": -0.05, "y": TIRE_HEIGHT * 2.0 + 0.02, "z": -0.04 },
	{ "name": "tire", "x": 1.15, "y": 0.0, "z": 0.4 },
]


class LocalCollider:
	extends RefCounted
	var x: float
	var z: float
	var r: float

	func _init(px: float, pz: float, pr: float) -> void:
		x = px
		z = pz
		r = pr


class LooseSpec:
	extends RefCounted
	var mass: float
	var radius: float
	var centre: float
	var points: Array[Vector4] # (x, y, z, radius)
	var uproot_spin: float

	func _init(p_mass: float, p_radius: float, p_centre: float, p_points: Array[Vector4], p_uproot_spin: float = LooseSystem.UPROOT_SPIN) -> void:
		mass = p_mass
		radius = p_radius
		centre = p_centre
		points = p_points
		uproot_spin = p_uproot_spin


class RootSpec:
	extends RefCounted
	var hold: float
	var tear: float

	func _init(p_hold: float, p_tear: float) -> void:
		hold = p_hold
		tear = p_tear


class PropDef:
	extends RefCounted
	var name: String
	var mesh: ArrayMesh
	var colliders: Array[LocalCollider]
	var casts_shadow: bool
	var min_scale: float
	var max_scale: float
	var sink: float
	var loose: LooseSpec # nullable
	var roots: RootSpec # nullable
	var hard: bool

	func _init(
		p_name: String,
		p_mesh: ArrayMesh,
		p_colliders: Array[LocalCollider],
		p_min_scale: float,
		p_max_scale: float,
		p_casts_shadow: bool = true,
		p_sink: float = 0.1,
		p_loose: LooseSpec = null,
		p_roots: RootSpec = null,
		p_hard: bool = true,
	) -> void:
		name = p_name
		mesh = p_mesh
		colliders = p_colliders
		min_scale = p_min_scale
		max_scale = p_max_scale
		casts_shadow = p_casts_shadow
		sink = p_sink
		loose = p_loose
		roots = p_roots
		hard = p_hard


static func _solid(r: float) -> Array[LocalCollider]:
	var arr: Array[LocalCollider] = [LocalCollider.new(0.0, 0.0, r)]
	return arr


static func _no_colliders() -> Array[LocalCollider]:
	var arr: Array[LocalCollider] = []
	return arr


static func _stalk(mass: float, height: float, radius: float, limbs: Array[Vector4] = []) -> LooseSpec:
	var pts: Array[Vector4] = []
	for i in 4:
		pts.append(Vector4(0.0, radius + ((height - radius * 2.0) * float(i)) / 3.0, 0.0, radius))
	for limb in limbs:
		pts.append(limb)
	return LooseSpec.new(mass, radius, height * 0.45, pts)


static func _tread(mass: float, diameter: float, height: float) -> LooseSpec:
	var half := height * 0.5
	var ring := diameter * 0.5 - half
	var pts: Array[Vector4] = []
	for i in TIRE_TREAD_POINTS:
		var angle := (float(i) / float(TIRE_TREAD_POINTS)) * TAU
		pts.append(Vector4(sin(angle) * ring, half, cos(angle) * ring, half))
	return LooseSpec.new(mass, diameter * 0.5, half, pts)


static func _tuft(mass: float, height: float, radius: float) -> LooseSpec:
	var pts: Array[Vector4] = [Vector4(0.0, height, 0.0, radius)]
	return LooseSpec.new(mass, radius, height, pts)


static func _hull(mass: float, radius: float, centre: float, points: Array[Vector4], uproot_spin: float = 0.0) -> LooseSpec:
	return LooseSpec.new(mass, radius, centre, points, uproot_spin)


static func _sink_roots(kit: ModelKit, count: int, length_base: float, girth: float, splay: float, tap: float, clod: float, color: Color) -> ModelKit:
	for i in count:
		var yaw := ((float(i) + 0.5) / float(count)) * TAU
		var length := length_base * (0.85 + 0.3 * float((i * 7) % count) / float(count))
		# Simulate BabylonJS RotationYawPitchRoll(yaw, 0, splay) applied to Down(0, -1, 0):
		# Roll around Z turns (0, -1, 0) -> (sin(splay), -cos(splay), 0);
		# Yaw around Y turns (rx, ry, 0) -> (rx*cos(yaw), ry, -rx*sin(yaw)) in BabylonJS LH
		var rx0 := sin(splay)
		var ry0 := -cos(splay)
		var reach := Vector3(rx0 * cos(yaw), ry0, -rx0 * sin(yaw)) * (length * 0.5)
		kit.cylinder(girth, girth * 0.25, length, 5, Vector3(reach.x, reach.y + 0.05, reach.z), color, Vector3(0.0, yaw, splay))
	kit.cylinder(girth * 1.6, girth * 0.3, tap, 5, Vector3(0.0, -tap * 0.5, 0.0), color)
	kit.blob(clod, Vector3(0.0, -clod * 0.8, 0.0), Palette.SAND_SHADOW, Vector3(1.0, 0.6, 1.0), 0.3, 17)
	return kit


static func build_props() -> Dictionary:
	var kit := ModelKit.new()

	var rock_a := kit \
		.blob(1.1, Vector3(0.0, 0.72, 0.0), Palette.ROCK_MID, Vector3(1.3, 1.35, 1.08), 0.28, 3) \
		.build()

	var rock_b := kit \
		.blob(1.08, Vector3(-0.3, 0.75, 0.0), Palette.ROCK_LIGHT, Vector3(1.05, 1.45, 1.15), 0.3, 7) \
		.blob(0.78, Vector3(0.8, 0.48, 0.38), Palette.ROCK_MID, Vector3(1.05, 1.25, 1.05), 0.3, 11) \
		.blob(0.52, Vector3(0.22, 0.32, -1.0), Palette.ROCK_DARK, Vector3(1.05, 1.2, 1.05), 0.3, 13) \
		.build()

	var spire := kit \
		.cylinder(5.5, 6.9, 5.4, 7, Vector3(0.0, 2.5, 0.0), Palette.ROCK_DARK) \
		.cylinder(4.8, 5.3, 1.4, 7, Vector3(0.1, 5.9, 0.0), Palette.ROCK_PALE, Vector3(0.0, 0.4, 0.0)) \
		.cylinder(4.2, 4.9, 4.3, 7, Vector3(0.15, 8.7, 0.1), Palette.ROCK_MID, Vector3(0.0, 0.2, 0.0)) \
		.cylinder(3.8, 4.4, 1.1, 7, Vector3(0.2, 11.4, 0.1), Palette.ROCK_PALE, Vector3(0.0, 0.9, 0.0)) \
		.cylinder(2.5, 3.9, 2.9, 6, Vector3(0.3, 13.3, 0.2), Palette.ROCK_LIGHT, Vector3(0.0, 0.5, 0.0)) \
		.blob(1.75, Vector3(3.0, 0.65, 1.25), Palette.ROCK_MID, Vector3(1.2, 0.9, 1.0), 0.3, 5) \
		.blob(1.25, Vector3(-2.7, 0.5, -1.85), Palette.ROCK_DARK, Vector3(1.0, 0.95, 1.2), 0.3, 9) \
		.build()

	var wreck := kit \
		# Dark heavy chassis frame / undercarriage (grounds the silhouette & reads well if flipped)
		.box(Vector3(1.95, 0.32, 4.7), Vector3(0.0, 0.34, 0.0), Palette.METAL_DARK, Vector3(0.03, 0.0, 0.08)) \
		# Main battered rusted car hull, faded yellow-gold salvage side stripes, & crumpled rear deck
		.box(Vector3(2.2, 0.62, 4.9), Vector3(0.0, 0.72, 0.0), Palette.RUST, Vector3(0.03, 0.0, 0.08)) \
		.box(Vector3(2.26, 0.16, 4.2), Vector3(0.0, 0.82, 0.05), Palette.RAIDER_YELLOW, Vector3(0.03, 0.0, 0.08)) \
		.box(Vector3(2.05, 0.16, 1.35), Vector3(-0.04, 1.08, -1.7), Palette.RUST_DARK, Vector3(0.14, 0.06, 0.1)) \
		# Crushed cabin: dark broken glass interior, salvage-yellow caved-in roof, and A/C pillars
		.box(Vector3(1.78, 0.56, 2.05), Vector3(0.04, 1.28, -0.35), Palette.GLASS, Vector3(0.04, 0.0, 0.1)) \
		.box(Vector3(1.88, 0.16, 1.95), Vector3(0.08, 1.62, -0.38), Palette.RAIDER_YELLOW, Vector3(0.08, -0.04, 0.14)) \
		.box(Vector3(0.16, 0.65, 0.16), Vector3(-0.82, 1.30, 0.58), Palette.RUST, Vector3(0.42, 0.0, 0.1)) \
		.box(Vector3(0.16, 0.62, 0.16), Vector3(0.76, 1.26, 0.55), Palette.RUST, Vector3(0.45, 0.0, 0.24)) \
		.box(Vector3(0.18, 0.62, 0.22), Vector3(-0.84, 1.28, -1.32), Palette.RUST_DARK, Vector3(-0.32, 0.0, 0.08)) \
		.box(Vector3(0.18, 0.62, 0.22), Vector3(0.84, 1.25, -1.32), Palette.RUST_DARK, Vector3(-0.32, 0.0, 0.12)) \
		# Twisted roof cross-bar & gleaming gold scrap loot strapped to roof (signals smashable pinata)
		.box(Vector3(1.95, 0.12, 0.14), Vector3(0.08, 1.74, -0.95), Palette.METAL, Vector3(0.0, 0.18, 0.16)) \
		.cylinder(0.88, 0.88, 0.34, 6, Vector3(0.14, 1.84, -0.36), Palette.SCRAP, Vector3(0.12, 0.4, 0.18)) \
		.cylinder(0.44, 0.44, 0.42, 6, Vector3(0.14, 1.84, -0.36), Palette.SCRAP_CORE, Vector3(0.12, 0.4, 0.18)) \
		# Charred open engine bay, gleaming gold salvage core, and buckled popped-open hood with gold stripe
		.box(Vector3(1.5, 0.45, 1.25), Vector3(0.0, 0.95, 1.55), Palette.METAL_DARK, Vector3(0.03, 0.0, 0.08)) \
		.cylinder(0.78, 0.78, 0.36, 6, Vector3(0.24, 1.18, 1.58), Palette.SCRAP, Vector3(0.35, -0.3, -0.4)) \
		.cylinder(0.38, 0.38, 0.44, 6, Vector3(0.24, 1.18, 1.58), Palette.SCRAP_CORE, Vector3(0.35, -0.3, -0.4)) \
		.box(Vector3(1.98, 0.14, 1.45), Vector3(-0.06, 1.36, 1.48), Palette.RUST_LIGHT, Vector3(-0.38, -0.08, 0.14)) \
		.box(Vector3(0.44, 0.16, 1.38), Vector3(-0.06, 1.38, 1.48), Palette.RAIDER_YELLOW, Vector3(-0.38, -0.08, 0.14)) \
		# Gold scrap spilling out of the crumpled rear trunk
		.cylinder(0.76, 0.76, 0.32, 6, Vector3(-0.22, 1.26, -1.78), Palette.SCRAP, Vector3(0.42, 0.5, 0.25)) \
		.cylinder(0.36, 0.36, 0.40, 6, Vector3(-0.22, 1.26, -1.78), Palette.SCRAP_CORE, Vector3(0.42, 0.5, 0.25)) \
		# Sprung left front door hanging open
		.box(Vector3(0.14, 0.62, 1.15), Vector3(-1.42, 0.80, 0.15), Palette.RUST_LIGHT, Vector3(0.06, 0.58, 0.18)) \
		# Heavy bent bumpers with yellow salvage corners, radiator grille, and jutting exhaust
		.box(Vector3(2.35, 0.26, 0.28), Vector3(0.06, 0.52, 2.52), Palette.METAL_DARK, Vector3(0.05, 0.12, -0.06)) \
		.box(Vector3(0.42, 0.28, 0.30), Vector3(-0.98, 0.55, 2.40), Palette.RAIDER_YELLOW, Vector3(0.05, 0.12, -0.06)) \
		.box(Vector3(0.42, 0.28, 0.30), Vector3(1.06, 0.48, 2.62), Palette.RAIDER_YELLOW, Vector3(0.05, 0.12, -0.06)) \
		.box(Vector3(1.65, 0.34, 0.12), Vector3(0.0, 0.80, 2.46), Palette.METAL, Vector3(0.03, 0.0, 0.08)) \
		.box(Vector3(2.3, 0.26, 0.28), Vector3(0.0, 0.56, -2.52), Palette.METAL_DARK, Vector3(0.02, -0.06, 0.1)) \
		.cylinder(0.16, 0.16, 1.1, 6, Vector3(-0.78, 0.38, -2.55), Palette.METAL, Vector3(HALF_PI - 0.15, -0.22, 0.0)) \
		# Three chunky remaining wheels (buckled front-left, rear pair) + collapsed front-right axle hub
		.cylinder(0.96, 0.96, 0.40, 8, Vector3(-1.16, 0.48, 1.48), Palette.RUBBER, Vector3(0.0, 0.25, HALF_PI + 0.16)) \
		.cylinder(0.46, 0.46, 0.44, 6, Vector3(-1.16, 0.48, 1.48), Palette.METAL, Vector3(0.0, 0.25, HALF_PI + 0.16)) \
		.cylinder(0.42, 0.42, 0.35, 6, Vector3(1.02, 0.30, 1.48), Palette.METAL_DARK, Vector3(0.0, 0.0, HALF_PI)) \
		.cylinder(0.98, 0.98, 0.42, 8, Vector3(-1.14, 0.50, -1.52), Palette.RUBBER, Vector3(0.0, 0.0, HALF_PI + 0.08)) \
		.cylinder(0.48, 0.48, 0.46, 6, Vector3(-1.14, 0.50, -1.52), Palette.METAL, Vector3(0.0, 0.0, HALF_PI + 0.08)) \
		.cylinder(0.98, 0.98, 0.42, 8, Vector3(1.14, 0.46, -1.52), Palette.RUBBER, Vector3(0.0, -0.1, HALF_PI - 0.14)) \
		.cylinder(0.48, 0.48, 0.46, 6, Vector3(1.14, 0.46, -1.52), Palette.METAL, Vector3(0.0, -0.1, HALF_PI - 0.14)) \
		.build()

	var tire := kit.cylinder(TIRE_DIAMETER, TIRE_DIAMETER, TIRE_HEIGHT, 9, Vector3(0.0, TIRE_HEIGHT * 0.5, 0.0), Palette.RUBBER).build()
	var tire_dark := kit.cylinder(TIRE_DIAMETER, TIRE_DIAMETER, TIRE_HEIGHT, 9, Vector3(0.0, TIRE_HEIGHT * 0.5, 0.0), Palette.METAL_DARK).build()

	var shack := kit \
		.box(Vector3(5.5, 3.6, 4.4), Vector3(0.0, 1.8, 0.0), Palette.TEAL) \
		.box(Vector3(6.4, 0.22, 5.4), Vector3(0.0, 3.9, 0.0), Palette.RUST, Vector3(0.0, 0.0, 0.09)) \
		.box(Vector3(1.15, 2.4, 0.14), Vector3(-1.2, 1.2, 2.22), Palette.RUST_DARK) \
		.box(Vector3(1.45, 1.0, 0.14), Vector3(1.3, 2.25, 2.22), Palette.GLASS) \
		.box(Vector3(5.65, 0.7, 4.55), Vector3(0.0, 0.35, 0.0), Palette.TEAL_DARK) \
		.cylinder(0.36, 0.36, 2.2, 6, Vector3(1.75, 4.9, -1.2), Palette.METAL_DARK) \
		.box(Vector3(1.8, 1.35, 1.05), Vector3(3.6, 0.68, -0.85), Palette.RUST_LIGHT, Vector3(0.0, 0.3, 0.0)) \
		.build()

	var tower := kit \
		.box(Vector3(0.36, 7.6, 0.36), Vector3(1.45, 3.8, 1.45), Palette.METAL_DARK, Vector3(0.06, 0.0, -0.06)) \
		.box(Vector3(0.36, 7.6, 0.36), Vector3(-1.45, 3.8, 1.45), Palette.METAL_DARK, Vector3(0.06, 0.0, 0.06)) \
		.box(Vector3(0.36, 7.6, 0.36), Vector3(1.45, 3.8, -1.45), Palette.METAL_DARK, Vector3(-0.06, 0.0, -0.06)) \
		.box(Vector3(0.36, 7.6, 0.36), Vector3(-1.45, 3.8, -1.45), Palette.METAL_DARK, Vector3(-0.06, 0.0, 0.06)) \
		.box(Vector3(3.4, 0.2, 0.2), Vector3(0.0, 3.0, 1.54), Palette.METAL, Vector3(0.0, 0.0, 0.5)) \
		.box(Vector3(3.4, 0.2, 0.2), Vector3(0.0, 3.0, -1.54), Palette.METAL, Vector3(0.0, 0.0, -0.5)) \
		.box(Vector3(0.2, 0.2, 3.4), Vector3(1.54, 4.7, 0.0), Palette.METAL, Vector3(0.5, 0.0, 0.0)) \
		.box(Vector3(0.2, 0.2, 3.4), Vector3(-1.54, 4.7, 0.0), Palette.METAL, Vector3(-0.5, 0.0, 0.0)) \
		.cylinder(4.1, 4.1, 3.2, 9, Vector3(0.0, 9.1, 0.0), Palette.RUST_LIGHT) \
		.cylinder(4.25, 4.25, 0.38, 9, Vector3(0.0, 8.6, 0.0), Palette.RUST_DARK) \
		.cylinder(0.25, 4.4, 1.4, 9, Vector3(0.0, 11.35, 0.0), Palette.RUST) \
		.build()

	var wall := kit \
		.box(Vector3(3.2, 3.9, 1.15), Vector3(-3.2, 1.95, 0.1), Palette.CONCRETE, Vector3(0.0, 0.06, 0.02)) \
		.box(Vector3(3.3, 3.3, 1.15), Vector3(0.0, 1.65, -0.1), Palette.CONCRETE_DARK, Vector3(0.04, -0.05, 0.0)) \
		.box(Vector3(3.1, 2.35, 1.15), Vector3(3.2, 1.175, 0.05), Palette.CONCRETE, Vector3(0.0, 0.04, -0.05)) \
		.box(Vector3(0.16, 1.85, 0.16), Vector3(3.75, 2.95, 0.05), Palette.RUST_DARK, Vector3(0.0, 0.0, 0.2)) \
		.box(Vector3(0.16, 1.55, 0.16), Vector3(2.8, 2.8, 0.05), Palette.RUST_DARK, Vector3(0.0, 0.0, -0.15)) \
		.box(Vector3(1.5, 0.85, 1.15), Vector3(1.45, 0.425, 1.05), Palette.CONCRETE_DARK, Vector3(0.0, 0.5, 0.0)) \
		.build()

	var cactus := _sink_roots(kit, 5, 1.0, 0.2, 1.0, 0.7, 0.45, Palette.ROOT) \
		.cylinder(0.42, 0.5, 3.2, 6, Vector3(0.0, 1.6, 0.0), Palette.CACTUS) \
		.cylinder(0.3, 0.3, 0.9, 6, Vector3(0.55, 1.5, 0.0), Palette.CACTUS_DARK, Vector3(0.0, 0.0, HALF_PI)) \
		.cylinder(0.26, 0.3, 1.2, 6, Vector3(0.95, 2.0, 0.0), Palette.CACTUS) \
		.cylinder(0.28, 0.28, 0.7, 6, Vector3(-0.45, 2.0, 0.0), Palette.CACTUS_DARK, Vector3(0.0, 0.0, HALF_PI)) \
		.cylinder(0.24, 0.28, 0.9, 6, Vector3(-0.75, 2.4, 0.0), Palette.CACTUS) \
		.build()

	var dead_tree := _sink_roots(kit, 4, 1.1, 0.26, 0.8, 0.9, 0.42, Palette.DEAD_WOOD) \
		.cylinder(0.2, 0.42, 3.4, 5, Vector3(0.0, 1.7, 0.0), Palette.DEAD_WOOD, Vector3(0.0, 0.0, 0.08)) \
		.cylinder(0.08, 0.18, 1.8, 5, Vector3(0.55, 3.0, 0.0), Palette.DEAD_WOOD, Vector3(0.0, 0.0, -0.8)) \
		.cylinder(0.07, 0.16, 1.5, 5, Vector3(-0.55, 3.4, 0.2), Palette.DEAD_WOOD, Vector3(0.3, 0.0, 0.9)) \
		.cylinder(0.06, 0.14, 1.3, 5, Vector3(0.0, 3.8, -0.4), Palette.DEAD_WOOD, Vector3(-0.7, 0.0, 0.0)) \
		.build()

	var pylon := kit \
		.cylinder(0.82, 1.05, 0.95, 6, Vector3(0.0, 0.475, 0.0), Palette.CONCRETE_DARK) \
		.cylinder(0.34, 0.56, 9.4, 6, Vector3(0.0, 4.7, 0.0), Palette.DEAD_WOOD, Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(3.2, 0.24, 0.24), Vector3(0.2, 8.3, 0.0), Palette.DEAD_WOOD) \
		.box(Vector3(2.1, 0.2, 0.2), Vector3(0.16, 7.3, 0.0), Palette.DEAD_WOOD) \
		.box(Vector3(0.16, 0.4, 0.16), Vector3(1.45, 8.56, 0.0), Palette.TEAL) \
		.box(Vector3(0.16, 0.4, 0.16), Vector3(-1.05, 8.56, 0.0), Palette.TEAL) \
		.build()

	var pebble := kit.blob(0.3, Vector3(0.0, 0.05, 0.0), Palette.ROCK_LIGHT, Vector3(1.2, 0.6, 1.0), 0.3, 21).build()

	var shrub := kit \
		.box(Vector3(0.08, 0.9, 0.08), Vector3(0.0, 0.4, 0.0), Palette.SHRUB, Vector3(0.5, 0.0, 0.3)) \
		.box(Vector3(0.08, 0.8, 0.08), Vector3(0.1, 0.35, 0.0), Palette.SHRUB, Vector3(-0.4, 0.0, -0.5)) \
		.box(Vector3(0.08, 0.7, 0.08), Vector3(-0.1, 0.3, 0.1), Palette.SHRUB, Vector3(0.2, 0.0, 0.7)) \
		.box(Vector3(0.08, 0.75, 0.08), Vector3(0.0, 0.3, -0.1), Palette.SHRUB, Vector3(-0.6, 0.0, 0.1)) \
		.blob(0.3, Vector3(0.0, 0.12, 0.0), Palette.CACTUS_DARK, Vector3(1.3, 0.5, 1.3), 0.4, 4) \
		.build()

	var wreck_cols: Array[LocalCollider] = [
		LocalCollider.new(0.0, -1.35, 1.3),
		LocalCollider.new(0.0, 0.0, 1.3),
		LocalCollider.new(0.0, 1.35, 1.3),
	]
	var wreck_points: Array[Vector4] = [
		Vector4(-0.65, 0.65, 1.75, 0.65),
		Vector4(0.65, 0.65, 1.75, 0.65),
		Vector4(-0.65, 0.65, 0.0, 0.65),
		Vector4(0.65, 0.65, 0.0, 0.65),
		Vector4(-0.65, 0.65, -1.75, 0.65),
		Vector4(0.65, 0.65, -1.75, 0.65),
		Vector4(0.0, 1.25, 0.25, 0.55),
		Vector4(0.0, 1.25, -0.95, 0.55),
	]
	var wall_cols: Array[LocalCollider] = [
		LocalCollider.new(-3.2, 0.0, 1.6),
		LocalCollider.new(0.0, 0.0, 1.6),
		LocalCollider.new(3.2, 0.0, 1.6),
	]
	var cactus_limbs: Array[Vector4] = [
		Vector4(0.0, -0.3, 0.0, 0.4),
		Vector4(0.95, 2.4, 0.0, 0.3),
		Vector4(-0.75, 2.65, 0.0, 0.28),
	]
	var tree_limbs: Array[Vector4] = [
		Vector4(0.0, -0.3, 0.0, 0.38),
		Vector4(1.15, 3.55, 0.0, 0.14),
		Vector4(-1.1, 3.85, 0.3, 0.14),
		Vector4(0.0, 4.2, -0.8, 0.14),
	]

	return {
		"rockA": PropDef.new("rockA", rock_a, _solid(1.05), 1.45, 3.85, true, 0.2),
		"rockB": PropDef.new("rockB", rock_b, _solid(1.25), 1.4, 3.4, true, 0.2),
		"spire": PropDef.new("spire", spire, _solid(3.45), 0.92, 1.62, true, 0.6),
		"wreck": PropDef.new("wreck", wreck, wreck_cols, 1.08, 1.24, true, 0.06, _hull(1.0, 1.35, 0.72, wreck_points, 0.0)),
		"tire": PropDef.new("tire", tire, _solid(TIRE_DIAMETER * 0.5), 1.0, 1.2, true, 0.02, _tread(0.07, TIRE_DIAMETER, TIRE_HEIGHT)),
		"tireDark": PropDef.new("tireDark", tire_dark, _solid(TIRE_DIAMETER * 0.5), 1.0, 1.2, true, 0.02, _tread(0.07, TIRE_DIAMETER, TIRE_HEIGHT)),
		"shack": PropDef.new("shack", shack, _solid(3.25), 1.05, 1.25),
		"tower": PropDef.new("tower", tower, _solid(2.2), 1.05, 1.3),
		"wall": PropDef.new("wall", wall, wall_cols, 1.08, 1.38),
		"cactus": PropDef.new("cactus", cactus, _solid(0.45), 0.8, 1.5, true, 0.1, _stalk(0.2, 3.2, 0.45, cactus_limbs), RootSpec.new(9.0, 4.5)),
		"deadTree": PropDef.new("deadTree", dead_tree, _solid(0.4), 0.9, 1.6, true, 0.1, _stalk(0.15, 3.4, 0.32, tree_limbs), RootSpec.new(10.0, 5.0)),
		"pylon": PropDef.new("pylon", pylon, _solid(0.55), 1.05, 1.28, true, 0.1, null, null, false),
		"pebble": PropDef.new("pebble", pebble, _no_colliders(), 0.5, 1.6, false, 0.0),
		"shrub": PropDef.new("shrub", shrub, _no_colliders(), 0.8, 1.8, false, 0.0, _tuft(0.012, 0.32, 0.36)),
	}
