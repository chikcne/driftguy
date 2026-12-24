class_name GarageProps
extends RefCounted

# Meshes for furnishing an outpost garage. Each call builds a new mesh from
# ModelKit boxes, cylinders and blobs, so a garage may ask for its own sizes
# and colours. Stand one in the room with Garage.put() or fix it to a wall with
# GarageWall.mount().
#
# Axes are ModelKit's: +X right, +Y up, +Z the prop's front. A prop that stands
# on the floor has its origin at the middle of its footprint; one that hangs on
# a wall (marked "wall") has its origin at the middle of its back, so it mounts
# flush with `out` = 0. The depths given are front to back, for choosing `out`.

const HALF_PI := PI * 0.5
const CLUTTER: Array[Color] = [
	Palette.RUST, Palette.TEAL, Palette.RAIDER_YELLOW, Palette.CAR_STRIPE, Palette.METAL,
	Palette.ROPE_LIGHT, Palette.TEAL_DARK, Palette.CAR_STRIPE_ALT, Palette.RAIDER_BONE,
]


# A workbench with a back board, a vice and clutter. 0.72 deep, 1.45 high.
static func bench(length: float = 2.4, top: Color = Palette.DEAD_WOOD, frame: Color = Palette.METAL_DARK) -> ArrayMesh:
	var kit := ModelKit.new()
	var half := length * 0.5
	kit.box(Vector3(length, 0.09, 0.72), Vector3(0.0, 0.9, 0.0), top.lightened(0.14))
	kit.box(Vector3(length - 0.1, 0.05, 0.6), Vector3(0.0, 0.3, 0.0), top.darkened(0.15))
	kit.box(Vector3(length, 0.5, 0.05), Vector3(0.0, 1.2, -0.335), top.darkened(0.28))
	for x: float in [-half + 0.08, half - 0.08]:
		for z: float in [-0.28, 0.28]:
			kit.box(Vector3(0.09, 0.86, 0.09), Vector3(x, 0.43, z), frame)
	kit.box(Vector3(0.3, 0.18, 0.2), Vector3(-half + 0.35, 1.03, 0.2), Palette.METAL)
	kit.box(Vector3(0.1, 0.1, 0.34), Vector3(-half + 0.35, 1.13, 0.24), Palette.METAL_DARK)
	kit.box(Vector3(0.5, 0.22, 0.26), Vector3(half - 0.45, 1.05, -0.08), Palette.CAR_STRIPE)
	kit.box(Vector3(0.2, 0.04, 0.05), Vector3(half - 0.45, 1.18, -0.08), Palette.METAL_DARK)
	kit.cylinder(0.14, 0.14, 0.2, 7, Vector3(0.1, 1.04, -0.15), Palette.RAIDER_YELLOW)
	kit.cylinder(0.1, 0.1, 0.16, 6, Vector3(0.3, 1.02, 0.05), Palette.TEAL)
	kit.box(Vector3(0.42, 0.03, 0.07), Vector3(-0.2, 0.96, 0.12), Palette.METAL, Vector3(0.0, 0.5, 0.0))
	kit.box(Vector3(0.5, 0.34, 0.45), Vector3(-half + 0.5, 0.5, 0.0), Palette.RUST)
	kit.cylinder(0.3, 0.3, 0.36, 8, Vector3(half - 0.5, 0.51, 0.0), Palette.TEAL_DARK)
	return kit.build()


# Open shelving stacked with tins and boxes. 0.45 deep.
static func shelf(width: float = 1.6, height: float = 2.1, levels: int = 4, clutter_seed: int = 1) -> ArrayMesh:
	var kit := ModelKit.new()
	var half := width * 0.5
	for x: float in [-half + 0.03, half - 0.03]:
		for z: float in [-0.2, 0.2]:
			kit.box(Vector3(0.06, height, 0.06), Vector3(x, height * 0.5, z), Palette.METAL_DARK)
	for level in levels:
		var y := 0.14 + (height - 0.2) * float(level) / float(levels)
		kit.box(Vector3(width, 0.05, 0.45), Vector3(0.0, y, 0.0), Palette.DEAD_WOOD.darkened(0.1))
		var x := -half + 0.2
		var item := 0
		while x < half - 0.2:
			var pick := level * 13 + item * 7 + clutter_seed * 101
			var size := 0.16 + 0.18 * SimMath.hash2(pick, 1)
			var tall := 0.14 + 0.22 * SimMath.hash2(pick, 2)
			var color := CLUTTER[int(SimMath.hash2(pick, 3) * float(CLUTTER.size())) % CLUTTER.size()]
			if SimMath.hash2(pick, 4) < 0.45:
				kit.cylinder(size, size, tall, 7, Vector3(x + size * 0.5, y + 0.025 + tall * 0.5, 0.02), color)
			elif SimMath.hash2(pick, 4) < 0.9:
				kit.box(Vector3(size * 1.3, tall, 0.3), Vector3(x + size * 0.65, y + 0.025 + tall * 0.5, 0.0), color)
			x += size * 1.3 + 0.07 + 0.2 * SimMath.hash2(pick, 5)
			item += 1
	return kit.build()


# A pegboard hung with tools. Wall; 0.08 deep.
static func tool_board(width: float = 1.8, height: float = 1.1, board: Color = Palette.ROPE_LIGHT) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(width, height, 0.04), Vector3(0.0, 0.0, 0.02), board)
	kit.box(Vector3(width + 0.08, 0.06, 0.06), Vector3(0.0, height * 0.5, 0.03), board.darkened(0.4))
	kit.box(Vector3(width + 0.08, 0.06, 0.06), Vector3(0.0, -height * 0.5, 0.03), board.darkened(0.4))
	var count := int(width / 0.3)
	for i in count:
		var x := -width * 0.5 + 0.2 + (width - 0.4) * float(i) / float(maxi(count - 1, 1))
		var drop := height * (0.5 + 0.3 * SimMath.hash2(i, 9))
		var lean := (SimMath.hash2(i, 4) - 0.5) * 0.3
		match i % 4:
			0: # spanner
				kit.box(Vector3(0.05, drop, 0.03), Vector3(x, height * 0.42 - drop * 0.5, 0.06), Palette.METAL, Vector3(0.0, 0.0, lean))
				kit.box(Vector3(0.13, 0.1, 0.03), Vector3(x, height * 0.42, 0.06), Palette.METAL, Vector3(0.0, 0.0, lean))
			1: # hammer
				kit.box(Vector3(0.045, drop, 0.04), Vector3(x, height * 0.4 - drop * 0.5, 0.06), Palette.DEAD_WOOD, Vector3(0.0, 0.0, lean))
				kit.box(Vector3(0.24, 0.09, 0.08), Vector3(x, height * 0.4, 0.07), Palette.METAL_DARK, Vector3(0.0, 0.0, lean))
			2: # saw
				kit.box(Vector3(0.16, drop * 0.9, 0.02), Vector3(x, height * 0.3 - drop * 0.45, 0.055), Palette.RAIDER_BONE, Vector3(0.0, 0.0, lean * 0.5))
				kit.box(Vector3(0.2, 0.13, 0.04), Vector3(x, height * 0.34, 0.06), Palette.CAR_STRIPE)
			3: # snips
				kit.box(Vector3(0.04, drop * 0.7, 0.03), Vector3(x - 0.04, height * 0.38 - drop * 0.35, 0.06), Palette.CAR_STRIPE_ALT, Vector3(0.0, 0.0, 0.12))
				kit.box(Vector3(0.04, drop * 0.7, 0.03), Vector3(x + 0.04, height * 0.38 - drop * 0.35, 0.06), Palette.CAR_STRIPE_ALT, Vector3(0.0, 0.0, -0.12))
	return kit.build()


# A row of steel lockers. 0.5 deep, 1.9 high.
static func lockers(count: int = 2, color: Color = Palette.TEAL_DARK) -> ArrayMesh:
	var kit := ModelKit.new()
	var width := 0.52 * float(count)
	for i in count:
		var x := -width * 0.5 + 0.26 + 0.52 * float(i)
		var tone := color.lightened(0.08) if i % 2 == 0 else color
		kit.box(Vector3(0.5, 1.9, 0.5), Vector3(x, 0.95, 0.0), tone)
		kit.box(Vector3(0.42, 1.7, 0.03), Vector3(x, 0.97, 0.25), tone.darkened(0.16))
		for slit in 3:
			kit.box(Vector3(0.24, 0.025, 0.02), Vector3(x, 1.6 - 0.07 * float(slit), 0.27), Palette.METAL_DARK)
		kit.box(Vector3(0.04, 0.14, 0.04), Vector3(x + 0.15, 1.0, 0.28), Palette.RAIDER_BONE)
	return kit.build()


# An oil drum. 0.62 across, 0.92 high.
static func barrel(color: Color = Palette.RUST, band: Color = Palette.RUST_DARK) -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.6, 0.6, 0.92, 9, Vector3(0.0, 0.46, 0.0), color) \
		.cylinder(0.64, 0.64, 0.05, 9, Vector3(0.0, 0.3, 0.0), band) \
		.cylinder(0.64, 0.64, 0.05, 9, Vector3(0.0, 0.62, 0.0), band) \
		.cylinder(0.56, 0.56, 0.03, 9, Vector3(0.0, 0.93, 0.0), color.darkened(0.3)) \
		.cylinder(0.1, 0.1, 0.05, 6, Vector3(0.16, 0.95, 0.1), Palette.METAL_DARK) \
		.build()


# A slatted wooden crate, `size` on each side.
static func crate(size: float = 0.7, color: Color = Palette.DEAD_WOOD) -> ArrayMesh:
	var kit := ModelKit.new()
	var half := size * 0.5
	kit.box(Vector3(size, size, size), Vector3(0.0, half, 0.0), color)
	for x: float in [-half, half]:
		for z: float in [-half, half]:
			kit.box(Vector3(0.09, size + 0.04, 0.09), Vector3(x, half, z), color.darkened(0.25))
	kit.box(Vector3(size + 0.05, 0.09, size + 0.05), Vector3(0.0, size - 0.02, 0.0), color.lightened(0.1))
	kit.box(Vector3(size + 0.05, 0.09, size + 0.05), Vector3(0.0, 0.05, 0.0), color.darkened(0.2))
	return kit.build()


# Tyres laid flat in a stack. 0.82 across, 0.3 high each.
static func tyre_stack(count: int = 3) -> ArrayMesh:
	var kit := ModelKit.new()
	for i in count:
		var shift := Vector3((SimMath.hash2(i, 21) - 0.5) * 0.12, 0.15 + 0.3 * float(i), (SimMath.hash2(i, 22) - 0.5) * 0.12)
		kit.cylinder(0.8, 0.8, 0.28, 10, shift, Palette.RUBBER if i % 2 == 0 else Palette.RUBBER.lightened(0.07))
		kit.cylinder(0.42, 0.42, 0.3, 8, shift, Palette.METAL_DARK.darkened(0.3))
	return kit.build()


# One tyre standing on its tread, leaning back 0.25 m. Wall; 0.4 deep.
static func leaning_tyre(rim: Color = Palette.CAR_STRIPE_ALT) -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.8, 0.8, 0.28, 10, Vector3(0.0, 0.4, 0.2), Palette.RUBBER, Vector3(HALF_PI - 0.3, 0.0, 0.0)) \
		.cylinder(0.44, 0.44, 0.3, 7, Vector3(0.0, 0.4, 0.2), rim, Vector3(HALF_PI - 0.3, 0.0, 0.0)) \
		.build()


# A fuel can. 0.34 wide, 0.5 high.
static func jerrycan(color: Color = Palette.CAR_STRIPE) -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.34, 0.44, 0.17), Vector3(0.0, 0.22, 0.0), color) \
		.box(Vector3(0.26, 0.03, 0.19), Vector3(0.0, 0.22, 0.0), color.darkened(0.25), Vector3(0.0, 0.0, 0.7)) \
		.box(Vector3(0.26, 0.03, 0.19), Vector3(0.0, 0.22, 0.0), color.darkened(0.25), Vector3(0.0, 0.0, -0.7)) \
		.box(Vector3(0.2, 0.04, 0.05), Vector3(-0.03, 0.5, 0.0), color.darkened(0.3)) \
		.cylinder(0.08, 0.08, 0.08, 6, Vector3(0.12, 0.47, 0.0), Palette.METAL_DARK) \
		.build()


# A mechanic's trolley of drawers. 0.8 wide, 0.45 deep, 0.95 high.
static func tool_cart(color: Color = Palette.CAR_STRIPE) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.8, 0.7, 0.45), Vector3(0.0, 0.5, 0.0), color)
	for drawer in 4:
		kit.box(Vector3(0.72, 0.13, 0.03), Vector3(0.0, 0.25 + 0.16 * float(drawer), 0.23), color.darkened(0.2))
		kit.box(Vector3(0.3, 0.025, 0.03), Vector3(0.0, 0.29 + 0.16 * float(drawer), 0.25), Palette.RAIDER_BONE)
	kit.box(Vector3(0.86, 0.04, 0.5), Vector3(0.0, 0.87, 0.0), Palette.METAL_DARK)
	kit.box(Vector3(0.3, 0.03, 0.06), Vector3(-0.15, 0.91, 0.05), Palette.METAL, Vector3(0.0, 0.4, 0.0))
	kit.cylinder(0.12, 0.12, 0.14, 6, Vector3(0.22, 0.96, -0.08), Palette.RAIDER_YELLOW)
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.17, 0.17]:
			kit.cylinder(0.13, 0.13, 0.06, 7, Vector3(x, 0.07, z), Palette.RUBBER, Vector3(0.0, 0.0, HALF_PI))
	return kit.build()


# A three-legged stool, 0.58 high.
static func stool(seat: Color = Palette.CAR_STRIPE_ALT) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.38, 0.38, 0.07, 9, Vector3(0.0, 0.56, 0.0), seat)
	for i in 3:
		var yaw := float(i) / 3.0 * TAU
		kit.box(Vector3(0.05, 0.56, 0.05), Vector3(sin(yaw) * 0.14, 0.27, cos(yaw) * 0.14), Palette.METAL_DARK, Vector3(cos(yaw) * 0.16, 0.0, -sin(yaw) * 0.16))
	return kit.build()


# A steel I-beam post on a base plate.
static func pillar(height: float = 4.0, size: float = 0.3, color: Color = Palette.METAL_DARK) -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(size, height, size * 0.25), Vector3(0.0, height * 0.5, size * 0.38), color) \
		.box(Vector3(size, height, size * 0.25), Vector3(0.0, height * 0.5, -size * 0.38), color) \
		.box(Vector3(size * 0.25, height, size * 0.6), Vector3(0.0, height * 0.5, 0.0), color.lightened(0.08)) \
		.box(Vector3(size * 1.7, 0.06, size * 1.7), Vector3(0.0, 0.03, 0.0), color.darkened(0.2)) \
		.build()


# A heap of salvage, about `size` metres across.
static func scrap_pile(size: float = 1.4, pile_seed: int = 1) -> ArrayMesh:
	var kit := ModelKit.new()
	var tones: Array[Color] = [Palette.RUST, Palette.RUST_DARK, Palette.METAL, Palette.METAL_DARK, Palette.RUST_LIGHT, Palette.SCRAP]
	for i in 14:
		var pick := i * 17 + pile_seed * 53
		var out := SimMath.hash2(pick, 1) * size * 0.5
		var yaw := SimMath.hash2(pick, 2) * TAU
		var at := Vector3(sin(yaw) * out, 0.12 + (1.0 - out / (size * 0.5)) * size * 0.32 * SimMath.hash2(pick, 3), cos(yaw) * out)
		var turn := Vector3(SimMath.hash2(pick, 4) - 0.5, yaw, SimMath.hash2(pick, 5) - 0.5) * 1.6
		var color := tones[int(SimMath.hash2(pick, 6) * float(tones.size())) % tones.size()]
		if i % 3 == 0:
			kit.cylinder(0.24, 0.3, 0.12 + 0.3 * SimMath.hash2(pick, 7), 7, at, color, turn)
		else:
			kit.box(Vector3(0.2 + 0.5 * SimMath.hash2(pick, 7), 0.05 + 0.18 * SimMath.hash2(pick, 8), 0.2 + 0.4 * SimMath.hash2(pick, 9)), at, color, turn)
	return kit.build()


# An engine on a stand, pulled for work. 0.9 wide, 0.7 deep, 1.25 high.
static func engine_stand() -> ArrayMesh:
	var kit := ModelKit.new()
	for x: float in [-0.36, 0.36]:
		kit.box(Vector3(0.07, 0.6, 0.07), Vector3(x, 0.3, 0.0), Palette.METAL_DARK)
		kit.box(Vector3(0.07, 0.06, 0.74), Vector3(x, 0.03, 0.0), Palette.METAL_DARK)
	kit.box(Vector3(0.8, 0.07, 0.07), Vector3(0.0, 0.6, 0.0), Palette.METAL_DARK)
	kit.box(Vector3(0.52, 0.4, 0.62), Vector3(0.0, 0.84, 0.0), Palette.METAL)
	kit.box(Vector3(0.2, 0.12, 0.6), Vector3(-0.19, 1.08, 0.0), Palette.CAR_STRIPE_ALT, Vector3(0.0, 0.0, 0.5))
	kit.box(Vector3(0.2, 0.12, 0.6), Vector3(0.19, 1.08, 0.0), Palette.CAR_STRIPE_ALT, Vector3(0.0, 0.0, -0.5))
	for pipe in 3:
		var z := -0.2 + 0.2 * float(pipe)
		kit.cylinder(0.07, 0.07, 0.34, 6, Vector3(0.36, 0.86, z), Palette.RUST_LIGHT, Vector3(0.0, 0.0, 0.9))
		kit.cylinder(0.07, 0.07, 0.34, 6, Vector3(-0.36, 0.86, z), Palette.RUST_LIGHT, Vector3(0.0, 0.0, -0.9))
	kit.cylinder(0.3, 0.3, 0.06, 9, Vector3(0.0, 0.84, 0.35), Palette.METAL_DARK, Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.14, 0.14, 0.2, 7, Vector3(0.0, 1.2, -0.1), Palette.TEAL)
	return kit.build()


# A chain hoist hanging `drop` metres from its origin, which goes at the roof.
static func chain_hoist(drop: float = 2.2) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.34, 0.2, 0.26), Vector3(0.0, -0.1, 0.0), Palette.RAIDER_YELLOW)
	var links := int(drop / 0.12)
	for i in links:
		var y := -0.25 - 0.12 * float(i)
		kit.box(Vector3(0.05, 0.1, 0.02) if i % 2 == 0 else Vector3(0.02, 0.1, 0.05), Vector3(0.0, y, 0.0), Palette.METAL)
	kit.box(Vector3(0.12, 0.14, 0.08), Vector3(0.0, -drop - 0.28, 0.0), Palette.METAL_DARK)
	kit.box(Vector3(0.2, 0.05, 0.06), Vector3(0.05, -drop - 0.4, 0.0), Palette.CAR_STRIPE)
	return kit.build()


# A roller shutter for a door `width` by `height`: guide rails, the drum above
# and the slats let down as far as `open` (0 shut, 1 fully up) leaves. Wall:
# mount it at the middle of the door, at the floor, with `out` 0.08.
static func roller_door(width: float, height: float, open: float = 0.85, color: Color = Palette.METAL) -> ArrayMesh:
	var kit := ModelKit.new()
	for x: float in [-width * 0.5 - 0.02, width * 0.5 + 0.02]:
		kit.box(Vector3(0.12, height, 0.12), Vector3(x, height * 0.5, 0.06), Palette.METAL_DARK)
	kit.box(Vector3(width + 0.36, 0.46, 0.46), Vector3(0.0, height + 0.2, 0.2), color.darkened(0.25))
	var hanging := height * (1.0 - open)
	var slats := int(ceil(hanging / 0.22))
	for i in slats:
		var tone := color.lightened(0.06) if i % 2 == 0 else color.darkened(0.08)
		kit.box(Vector3(width, 0.21, 0.05 if i % 2 == 0 else 0.07), Vector3(0.0, height - 0.11 - 0.22 * float(i), 0.06), tone)
	if slats > 0:
		kit.box(Vector3(width, 0.08, 0.1), Vector3(0.0, height - 0.22 * float(slats) - 0.02, 0.06), Palette.RAIDER_YELLOW)
	return kit.build()


# A cloth banner hung from a pole, with a band of a second colour. Wall; its
# origin is the middle of the pole.
static func banner(width: float = 1.2, height: float = 1.9, color: Color = Palette.CAR_STRIPE, band: Color = Palette.PAPER) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.06, 0.06, width + 0.3, 6, Vector3(0.0, 0.0, 0.08), Palette.DEAD_WOOD, Vector3(0.0, 0.0, HALF_PI))
	var folds := 4
	for i in folds:
		var x := -width * 0.5 + width * (float(i) + 0.5) / float(folds)
		var fall := height * (0.9 + 0.1 * SimMath.hash2(i, 31))
		var tone := color if i % 2 == 0 else color.darkened(0.1)
		kit.box(Vector3(width / float(folds) + 0.01, fall, 0.03), Vector3(x, -fall * 0.5, 0.07 + 0.02 * float(i % 2)), tone)
		kit.box(Vector3(width / float(folds) + 0.012, height * 0.16, 0.034), Vector3(x, -height * 0.34, 0.07 + 0.02 * float(i % 2)), band)
	return kit.build()


# Two pipes on brackets with a valve wheel. Wall; 0.2 deep; origin the middle.
static func pipe_run(length: float = 3.0, color: Color = Palette.METAL) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.11, 0.11, length, 6, Vector3(0.0, 0.1, 0.1), color, Vector3(0.0, 0.0, HALF_PI))
	kit.cylinder(0.07, 0.07, length, 6, Vector3(0.0, -0.1, 0.08), Palette.RUST_LIGHT, Vector3(0.0, 0.0, HALF_PI))
	var brackets := maxi(2, int(length / 1.2))
	for i in brackets:
		var x := -length * 0.5 + length * (float(i) + 0.5) / float(brackets)
		kit.box(Vector3(0.06, 0.4, 0.16), Vector3(x, 0.0, 0.08), Palette.METAL_DARK)
	kit.cylinder(0.22, 0.22, 0.04, 8, Vector3(length * 0.2, 0.1, 0.2), Palette.CAR_STRIPE, Vector3(HALF_PI, 0.0, 0.0))
	return kit.build()


# An extractor fan in its housing. Wall; 0.2 deep; origin the middle.
static func vent_fan(diameter: float = 0.9) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(diameter + 0.16, diameter + 0.16, 0.12), Vector3(0.0, 0.0, 0.06), Palette.METAL_DARK)
	kit.cylinder(diameter, diameter, 0.14, 12, Vector3(0.0, 0.0, 0.08), Palette.RAIDER_BLACK, Vector3(HALF_PI, 0.0, 0.0))
	for i in 4:
		kit.box(Vector3(diameter * 0.86, 0.12, 0.03), Vector3(0.0, 0.0, 0.16), Palette.METAL, Vector3(0.0, 0.0, 0.3 + float(i) * PI * 0.25))
	kit.cylinder(0.2, 0.2, 0.1, 8, Vector3(0.0, 0.0, 0.18), Palette.RAIDER_YELLOW, Vector3(HALF_PI, 0.0, 0.0))
	return kit.build()


# A fuel pump with a lit globe. 0.5 wide, 0.36 deep, 1.9 high.
static func fuel_pump(color: Color = Palette.CAR_STRIPE, globe: Color = Color(1.0, 0.9, 0.6, 0.3)) -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.6, 0.12, 0.44), Vector3(0.0, 0.06, 0.0), Palette.CONCRETE_DARK) \
		.box(Vector3(0.5, 1.4, 0.36), Vector3(0.0, 0.82, 0.0), color) \
		.box(Vector3(0.36, 0.34, 0.03), Vector3(0.0, 1.2, 0.185), Palette.PAPER) \
		.box(Vector3(0.03, 0.14, 0.03), Vector3(0.0, 1.22, 0.2), Palette.INK, Vector3(0.0, 0.0, 0.7)) \
		.box(Vector3(0.52, 0.1, 0.38), Vector3(0.0, 0.5, 0.0), color.darkened(0.3)) \
		.cylinder(0.3, 0.3, 0.12, 8, Vector3(0.0, 1.58, 0.0), color.darkened(0.3)) \
		.blob(0.2, Vector3(0.0, 1.8, 0.0), globe, Vector3.ONE, 0.05, 3) \
		.box(Vector3(0.05, 0.9, 0.05), Vector3(0.3, 0.95, 0.0), Palette.RUBBER) \
		.box(Vector3(0.09, 0.2, 0.12), Vector3(0.3, 1.36, 0.06), Palette.METAL) \
		.build()


# A wall of sandbags `length` metres long and `rows` bags high. 0.5 deep.
static func sandbags(length: float = 2.4, rows: int = 2, color: Color = Palette.SHRUB) -> ArrayMesh:
	var kit := ModelKit.new()
	for row in rows:
		var bags := int(length / 0.6) - row % 2
		for i in bags:
			var x := -length * 0.5 + 0.3 + 0.6 * float(i) + (0.3 if row % 2 == 1 else 0.0)
			var tone := color.darkened(0.12 * SimMath.hash2(i + row * 9, 3))
			kit.blob(0.3, Vector3(x, 0.14 + 0.25 * float(row), 0.0), tone, Vector3(1.05, 0.5, 0.75), 0.12, i * 3 + row)
	return kit.build()


# A ladder leaning back 0.5 m. Wall; origin at its feet.
static func ladder(height: float = 3.0, color: Color = Palette.DEAD_WOOD) -> ArrayMesh:
	var kit := ModelKit.new()
	var lean := atan2(0.5, height)
	var rail := sqrt(height * height + 0.25)
	for x: float in [-0.22, 0.22]:
		kit.box(Vector3(0.05, rail, 0.07), Vector3(x, height * 0.5, 0.25), color, Vector3(-lean, 0.0, 0.0))
	for rung in int(height / 0.3):
		var up := 0.25 + 0.3 * float(rung)
		kit.box(Vector3(0.44, 0.035, 0.05), Vector3(0.0, up, 0.5 - 0.5 * up / height), color.lightened(0.12))
	return kit.build()


# --- Flat things on the floor -------------------------------------------

# A painted line `length` metres long, running along X.
static func floor_stripe(length: float, width: float = 0.12, color: Color = Palette.PAPER) -> ArrayMesh:
	return ModelKit.new().box(Vector3(length, 0.012, width), Vector3(0.0, 0.006, 0.0), color).build()


# Yellow and black warning chevrons, running along X.
static func hazard_strip(length: float, width: float = 0.3) -> ArrayMesh:
	var kit := ModelKit.new()
	var blocks := maxi(2, int(length / 0.4))
	for i in blocks:
		var x := -length * 0.5 + length * (float(i) + 0.5) / float(blocks)
		kit.box(Vector3(length / float(blocks), 0.012, width), Vector3(x, 0.006, 0.0), Palette.RAIDER_YELLOW if i % 2 == 0 else Palette.RAIDER_BLACK)
	return kit.build()


# The corners of a parking bay around the origin.
static func bay_marks(width: float = 3.4, depth: float = 6.2, color: Color = Palette.PAPER) -> ArrayMesh:
	var kit := ModelKit.new()
	for x: float in [-width * 0.5, width * 0.5]:
		for z: float in [-depth * 0.5, depth * 0.5]:
			kit.box(Vector3(0.12, 0.012, 1.3), Vector3(x, 0.006, z - signf(z) * 0.65), color)
			kit.box(Vector3(1.0, 0.012, 0.12), Vector3(x - signf(x) * 0.5, 0.006, z), color)
	return kit.build()


# A worn rug with a border.
static func rug(width: float = 2.0, depth: float = 1.4, color: Color = Palette.RAIDER_RED, border: Color = Palette.RAIDER_BONE) -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(width, 0.02, depth), Vector3(0.0, 0.01, 0.0), border) \
		.box(Vector3(width - 0.24, 0.024, depth - 0.24), Vector3(0.0, 0.012, 0.0), color) \
		.box(Vector3(width - 0.7, 0.028, depth - 0.7), Vector3(0.0, 0.014, 0.0), color.darkened(0.2)) \
		.build()


# A dark spill, `radius` metres across at its widest.
static func oil_stain(radius: float = 0.7, stain_seed: int = 1) -> ArrayMesh:
	var kit := ModelKit.new()
	var dark := Color(0.14, 0.11, 0.11)
	kit.cylinder(radius * 1.4, radius * 1.4, 0.008, 9, Vector3(0.0, 0.004, 0.0), dark)
	for i in 3:
		var yaw := SimMath.hash2(i, stain_seed) * TAU
		kit.cylinder(radius * 0.8, radius * 0.8, 0.008, 7, Vector3(sin(yaw) * radius * 0.6, 0.004, cos(yaw) * radius * 0.6), dark)
	return kit.build()


# --- What the car stands on ---------------------------------------------

# A turntable deck set in the floor, `diameter` across: a steel disc with two
# rails across it (running along Z, under the car's wheels) and a painted ring.
# Its top is `rise` above the floor; park the car that high (Garage.park_at).
static func turntable(diameter: float = 5.0, deck: Color = Palette.METAL_DARK, ring: Color = Palette.RAIDER_YELLOW, rise: float = 0.04) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(diameter + 0.5, diameter + 0.5, 0.012, 28, Vector3(0.0, 0.006, 0.0), ring)
	kit.cylinder(diameter + 0.16, diameter + 0.16, 0.02, 28, Vector3(0.0, 0.01, 0.0), deck.darkened(0.45))
	kit.cylinder(diameter, diameter, rise, 28, Vector3(0.0, rise * 0.5, 0.0), deck)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, 0.03, diameter * 0.96), Vector3(side * CarBody.HALF_TRACK, rise + 0.015, 0.0), deck.lightened(0.22))
	for plate in 6:
		var around := float(plate) / 6.0 * TAU + 0.3
		kit.box(Vector3(0.5, 0.012, 0.5), Vector3(sin(around) * diameter * 0.36, rise + 0.006, cos(around) * diameter * 0.36), deck.lightened(0.06), Vector3(0.0, around, 0.0))
	kit.cylinder(0.5, 0.5, 0.02, 10, Vector3(0.0, rise + 0.01, 0.0), deck.darkened(0.3))
	return kit.build()


# A raised deck, `size` wide, high and deep, with a warning edge: a lift, a
# plinth, a loading dock. Its top is at `size.y`; park the car that high.
static func platform(size: Vector3 = Vector3(3.2, 0.3, 5.6), deck: Color = Palette.METAL_DARK, edge: Color = Palette.RAIDER_YELLOW) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(size, Vector3(0.0, size.y * 0.5, 0.0), deck)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.014, size.z), Vector3(side * (size.x * 0.5 - 0.07), size.y + 0.007, 0.0), edge)
		kit.box(Vector3(size.x, 0.014, 0.14), Vector3(0.0, size.y + 0.007, side * (size.z * 0.5 - 0.07)), edge)
	var plates := maxi(1, int(size.z / 1.4))
	for i in plates:
		var z := -size.z * 0.5 + size.z * (float(i) + 0.5) / float(plates)
		kit.box(Vector3(size.x - 0.5, 0.01, size.z / float(plates) - 0.1), Vector3(0.0, size.y + 0.005, z), deck.lightened(0.05 if i % 2 == 0 else 0.1))
	return kit.build()


# A ramp `rise` high at its far (+Z) end, `length` long, for the way up onto a
# platform. Its origin is the middle of its low edge.
static func ramp(width: float = 3.2, length: float = 3.0, rise: float = 0.3, color: Color = Palette.METAL_DARK) -> ArrayMesh:
	var kit := ModelKit.new()
	var slope := atan2(rise, length)
	var run := sqrt(length * length + rise * rise)
	kit.box(Vector3(width, 0.06, run), Vector3(0.0, rise * 0.5 - 0.03, length * 0.5), color, Vector3(-slope, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, 0.07, run), Vector3(side * (width * 0.5 - 0.05), rise * 0.5 - 0.02, length * 0.5), Palette.RAIDER_YELLOW, Vector3(-slope, 0.0, 0.0))
	return kit.build()


# --- Things for a wall ---------------------------------------------------

# Chalk tally marks in five-bar gates covering `width` by `height`, filled
# from the bottom row up; the older (lower) rows are ghosted unless `ghosted`
# is false. Wall; flat. `marks` is how many strokes to draw.
static func tally_marks(width: float = 4.0, height: float = 2.4, marks: int = 300, chalk: Color = Palette.PAPER, tally_seed: int = 1, ghosted: bool = true) -> ArrayMesh:
	var kit := ModelKit.new()
	var gate := 0.34 # width of five strokes
	var row_height := 0.3
	var columns := maxi(1, int(width / (gate + 0.16)))
	var rows := maxi(1, int(height / row_height))
	var drawn := 0
	for row in rows:
		var y := -height * 0.5 + row_height * (float(row) + 0.5)
		var age := 1.0 - float(row) / float(maxi(rows - 1, 1)) # 1 at the bottom, the oldest
		var tone := Color(chalk.r, chalk.g, chalk.b, chalk.a).darkened(0.55 * age if ghosted else 0.0)
		for column in columns:
			var x := -width * 0.5 + (gate + 0.16) * (float(column) + 0.5)
			var cell := row * 131 + column * 17 + tally_seed
			var wobble := (SimMath.hash2(cell, 3) - 0.5) * 0.05
			for stroke in 4:
				if drawn >= marks:
					return kit.build()
				var lean := (SimMath.hash2(cell + stroke, 7) - 0.5) * 0.16
				kit.box(Vector3(0.022, row_height * 0.66, 0.006), Vector3(x - gate * 0.5 + 0.05 + 0.075 * float(stroke), y + wobble, 0.004), tone, Vector3(0.0, 0.0, lean))
				drawn += 1
			if drawn >= marks:
				return kit.build()
			kit.box(Vector3(0.022, gate * 1.12, 0.007), Vector3(x - gate * 0.5 + 0.16, y + wobble, 0.005), tone, Vector3(0.0, 0.0, 1.05))
			drawn += 1
	return kit.build()


# A board of numbered tags on nails, `columns` by `rows`, most of the nails
# empty. Wall; 0.05 deep. `filled` is the share of nails that still hold a tag.
static func tag_board(columns: int = 8, rows: int = 4, filled: float = 0.3, tag: Color = Palette.SCRAP, board: Color = Palette.DEAD_WOOD, tag_seed: int = 1) -> ArrayMesh:
	var kit := ModelKit.new()
	var step := 0.17
	var width := step * float(columns) + 0.12
	var height := step * float(rows) + 0.12
	kit.box(Vector3(width, height, 0.03), Vector3(0.0, 0.0, 0.015), board)
	kit.box(Vector3(width + 0.06, 0.05, 0.045), Vector3(0.0, height * 0.5, 0.022), board.darkened(0.35))
	for row in rows:
		for column in columns:
			var at := Vector3(-width * 0.5 + 0.06 + step * (float(column) + 0.5), height * 0.5 - 0.06 - step * (float(row) + 0.35), 0.0)
			kit.box(Vector3(0.016, 0.016, 0.03), at + Vector3(0.0, 0.0, 0.04), Palette.METAL_DARK)
			if SimMath.hash2(row * 53 + column * 11, tag_seed) < filled:
				kit.cylinder(0.085, 0.085, 0.012, 8, at + Vector3(0.0, -0.05, 0.042), tag, Vector3(HALF_PI, 0.0, 0.0))
	return kit.build()


# --- For the land outside (Garage.put_outside) ---------------------------

# A strip of road `length` metres long running along Z from the origin, with
# worn edges. Lay it from a door toward the horizon.
static func road(length: float = 120.0, width: float = 5.0, color: Color = Palette.SAND_DARK) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(width, 0.02, length), Vector3(0.0, -0.03, length * 0.5), color)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.5, 0.02, length), Vector3(side * (width * 0.5 + 0.1), -0.035, length * 0.5), color.lightened(0.12))
		kit.box(Vector3(0.22, 0.022, length), Vector3(side * 0.82, -0.028, length * 0.5), color.darkened(0.14))
	return kit.build()


# Two rails on sleepers, `length` metres along Z from the origin.
static func rail_track(length: float = 120.0, rail: Color = Palette.METAL, sleeper: Color = Palette.DEAD_WOOD) -> ArrayMesh:
	var kit := ModelKit.new()
	var count := int(length / 1.1)
	for i in count:
		kit.box(Vector3(2.4, 0.08, 0.32), Vector3(0.0, 0.0, 0.55 + 1.1 * float(i)), sleeper)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, 0.12, length), Vector3(side * CarBody.HALF_TRACK, 0.08, length * 0.5), rail)
	return kit.build()


# A boom gate across a road `width` wide: two posts and a striped arm, raised
# by `open` (0 shut, 1 straight up).
static func boom_gate(width: float = 6.0, open: float = 0.75) -> ArrayMesh:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 1.2, 0.3), Vector3(side * width * 0.5, 0.6, 0.0), Palette.CONCRETE_DARK)
	var swing := open * HALF_PI
	var pivot := Vector3(-width * 0.5, 1.1, 0.0)
	var stripes := 8
	for i in stripes:
		var along := width * (float(i) + 0.5) / float(stripes)
		kit.box(Vector3(width / float(stripes), 0.14, 0.1), pivot + Vector3(cos(swing) * along, sin(swing) * along, 0.0), Palette.CAR_STRIPE if i % 2 == 0 else Palette.PAPER, Vector3(0.0, 0.0, -swing))
	kit.box(Vector3(0.5, 0.36, 0.36), pivot + Vector3(-0.2, 0.0, 0.0), Palette.METAL_DARK)
	return kit.build()


# --- Lamp fittings (Garage adds the light) ------------------------------

# The shade, cord and bulb of a hanging lamp; the origin is the bulb.
static func lamp_shade(drop: float, shade: Color, bulb: Color) -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.025, drop, 0.025), Vector3(0.0, 0.2 + drop * 0.5, 0.0), Palette.RAIDER_BLACK) \
		.cylinder(0.14, 0.66, 0.26, 10, Vector3(0.0, 0.1, 0.0), shade) \
		.cylinder(0.1, 0.16, 0.1, 7, Vector3(0.0, 0.26, 0.0), Palette.METAL_DARK) \
		.cylinder(0.5, 0.5, 0.02, 10, Vector3(0.0, -0.02, 0.0), bulb) \
		.blob(0.09, Vector3(0.0, -0.06, 0.0), bulb, Vector3.ONE, 0.05, 2) \
		.build()


# A caged lamp. Wall; 0.24 deep.
static func bulkhead_lamp(bulb: Color) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.26, 0.34, 0.06), Vector3(0.0, 0.0, 0.03), Palette.METAL_DARK)
	kit.cylinder(0.16, 0.16, 0.24, 8, Vector3(0.0, 0.0, 0.14), bulb)
	for i in 4:
		var yaw := float(i) / 4.0 * TAU + PI * 0.25
		kit.box(Vector3(0.02, 0.28, 0.02), Vector3(cos(yaw) * 0.1, 0.0, 0.14 + sin(yaw) * 0.1), Palette.METAL_DARK)
	kit.box(Vector3(0.24, 0.03, 0.24), Vector3(0.0, 0.14, 0.14), Palette.METAL_DARK)
	return kit.build()


# A fluorescent tube in its housing on two chains; the origin is the tube.
static func tube_light(length: float, tube: Color) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(length + 0.1, 0.06, 0.18), Vector3(0.0, 0.07, 0.0), Palette.METAL_DARK)
	kit.cylinder(0.07, 0.07, length, 6, Vector3.ZERO, tube, Vector3(0.0, 0.0, HALF_PI))
	for x: float in [-length * 0.35, length * 0.35]:
		kit.box(Vector3(0.02, 0.6, 0.02), Vector3(x, 0.4, 0.0), Palette.METAL)
	return kit.build()


# A floodlight on a tripod, its lamp 1.75 m up and facing +Z.
static func work_light(face: Color) -> ArrayMesh:
	var kit := ModelKit.new()
	for i in 3:
		var yaw := float(i) / 3.0 * TAU
		kit.box(Vector3(0.04, 1.0, 0.04), Vector3(sin(yaw) * 0.26, 0.46, cos(yaw) * 0.26), Palette.METAL_DARK, Vector3(cos(yaw) * 0.52, 0.0, -sin(yaw) * 0.52))
	kit.box(Vector3(0.05, 1.0, 0.05), Vector3(0.0, 1.25, 0.0), Palette.METAL)
	kit.box(Vector3(0.5, 0.34, 0.16), Vector3(0.0, 1.78, 0.02), Palette.RAIDER_YELLOW)
	kit.box(Vector3(0.42, 0.26, 0.03), Vector3(0.0, 1.78, 0.115), face)
	return kit.build()


# An oil drum with a fire burning in it.
static func fire_barrel(flame: Color) -> ArrayMesh:
	var kit := ModelKit.new()
	var soot := Color(0.2, 0.15, 0.14)
	kit.cylinder(0.6, 0.56, 0.9, 9, Vector3(0.0, 0.45, 0.0), soot)
	kit.cylinder(0.64, 0.64, 0.05, 9, Vector3(0.0, 0.62, 0.0), Palette.RUST_DARK)
	for i in 5:
		var yaw := float(i) / 5.0 * TAU
		kit.box(Vector3(0.1, 0.1, 0.02), Vector3(sin(yaw) * 0.29, 0.3 + 0.12 * float(i % 2), cos(yaw) * 0.29), flame, Vector3(0.0, yaw, 0.0))
	var bright := Color(1.0, 0.86, 0.45, flame.a)
	kit.cylinder(0.0, 0.42, 0.62, 6, Vector3(0.0, 1.1, 0.0), flame)
	kit.cylinder(0.0, 0.26, 0.44, 5, Vector3(0.08, 1.04, 0.05), bright)
	kit.cylinder(0.0, 0.2, 0.5, 5, Vector3(-0.12, 1.08, -0.06), flame)
	return kit.build()
