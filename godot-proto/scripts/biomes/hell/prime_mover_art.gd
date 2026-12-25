class_name PrimeMoverArt
extends RefCounted

# The Prime Mover's meshes, in its own space: +Z is the way it faces, the
# middle of the block at the origin, 24 m long, 10 m wide, 12 m tall.

const IRON := Color(0.105, 0.085, 0.095)
const IRON_MID := Color(0.17, 0.14, 0.15)
const IRON_LIGHT := Color(0.29, 0.24, 0.24)
const BRASS := Color(0.55, 0.36, 0.18)
const BONE := Color(0.76, 0.66, 0.56)
const BONE_DARK := Color(0.52, 0.43, 0.37)
const SEAM := Color(1.0, 0.33, 0.06)
const ALONG := Vector3(PI * 0.5, 0.0, 0.0) # a cylinder laid along Z
const ACROSS := Vector3(0.0, 0.0, PI * 0.5) # and along X


static func block() -> ArrayMesh:
	var seam := BiomeProps._self_lit(SEAM, 0.85)
	var kit := ModelKit.new()
	# The bed, and what it stands on.
	kit.box(Vector3(9.0, 1.7, 22.6), Vector3(0.0, 1.5, -0.4), IRON)
	kit.box(Vector3(9.3, 0.22, 22.8), Vector3(0.0, 2.45, -0.4), seam)
	for side: float in [-1.0, 1.0]:
		for n in 5:
			kit.cylinder(3.0, 3.0, 0.9, 14, Vector3(4.15 * side, 1.5, -8.2 + 3.9 * float(n)), IRON_MID, ACROSS)
			kit.cylinder(1.2, 1.2, 1.1, 8, Vector3(4.2 * side, 1.5, -8.2 + 3.9 * float(n)), IRON_LIGHT, ACROSS)
		kit.box(Vector3(0.4, 0.55, 16.0), Vector3(4.75 * side, 1.3, -0.4), IRON_LIGHT)
	# The boiler, hooped.
	kit.cylinder(8.0, 8.0, 15.0, 16, Vector3(0.0, 6.0, 0.4), IRON, ALONG)
	for n in 5:
		kit.cylinder(8.4, 8.4, 0.5, 16, Vector3(0.0, 6.0, -5.6 + 3.1 * float(n)), IRON_LIGHT, ALONG)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 0.3, 14.0), Vector3(3.3 * side, 8.6, 0.4), seam)
		# The decks the crew works on.
		kit.box(Vector3(1.5, 0.3, 17.0), Vector3(4.3 * side, 6.3, 0.0), IRON_LIGHT)
		kit.box(Vector3(0.12, 1.0, 17.0), Vector3(4.95 * side, 7.0, 0.0), BRASS)
	# The firebox end.
	kit.box(Vector3(8.8, 8.4, 3.8), Vector3(0.0, 5.4, 9.2), IRON_MID)
	kit.box(Vector3(9.2, 0.9, 4.2), Vector3(0.0, 9.9, 9.2), IRON)
	kit.box(Vector3(6.6, 6.0, 0.5), Vector3(0.0, 5.0, 11.2), IRON)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.9, 6.6, 0.9), Vector3(3.5 * side, 5.0, 11.4), IRON_LIGHT)
	# The engine house behind.
	kit.box(Vector3(9.0, 8.6, 4.6), Vector3(0.0, 5.6, -9.2), IRON_MID)
	kit.box(Vector3(9.4, 0.8, 5.0), Vector3(0.0, 10.2, -9.2), IRON)
	for side: float in [-1.0, 1.0]:
		for n in 3:
			kit.box(Vector3(0.2, 1.6, 0.8), Vector3(4.55 * side, 7.4, -10.6 + 1.4 * float(n)), seam)
	# Eight stacks in two banks of four.
	for side: float in [-1.0, 1.0]:
		for n in 4:
			var z := 5.4 - 3.7 * float(n)
			kit.cylinder(1.3, 1.7, 3.0, 9, Vector3(1.75 * side, 10.6, z), IRON_MID)
			kit.cylinder(1.9, 1.4, 0.6, 9, Vector3(1.75 * side, 12.0, z), IRON_LIGHT)
			kit.cylinder(1.4, 1.4, 0.12, 9, Vector3(1.75 * side, 12.32, z), BiomeProps._self_lit(Color(0.9, 0.16, 0.04), 1.0))
	# The cowcatcher: ribs of something colossal.
	for n in 9:
		var across := (float(n) - 4.0) / 4.0
		var x := across * 4.7
		var out := 14.6 - 2.0 * absf(across)
		kit.tube(
			[Vector3(x * 0.75, 3.4, 11.4), Vector3(x * 0.95, 1.9, 12.7), Vector3(x * 1.05, 0.5, out)] as Array[Vector3],
			[Vector2(0.45, 0.45), Vector2(0.4, 0.4), Vector2(0.16, 0.16)] as Array[Vector2], Vector3(1.0, 0.0, 0.0), BONE if n % 2 == 0 else BONE_DARK, 6,
		)
	kit.box(Vector3(9.4, 0.5, 0.6), Vector3(0.0, 1.9, 12.5), IRON_LIGHT)
	# The four intake bells, low on the flanks: trumpets, mouths outward.
	for side: float in [-1.0, 1.0]:
		for z: float in [5.0, -5.0]:
			var turn := Vector3(0.0, 0.0, -PI * 0.5 * side) # the wide end out
			kit.cylinder(3.3, 1.5, 1.7, 14, Vector3(5.1 * side, 2.7, z), BRASS, turn)
			kit.cylinder(3.7, 3.3, 0.35, 14, Vector3(6.05 * side, 2.7, z), BONE, turn)
			kit.cylinder(2.9, 2.9, 0.1, 14, Vector3(6.2 * side, 2.7, z), Color(0.02, 0.012, 0.016), turn)
	return kit.build()


# 6 m across, its axle along Z, on the rear face.
static func flywheel() -> ArrayMesh:
	var kit := ModelKit.new()
	for n in 16:
		var a := TAU * float(n) / 16.0
		kit.box(Vector3(1.3, 0.8, 1.0), Vector3(sin(a) * 2.7, cos(a) * 2.7, 0.0), IRON_LIGHT if n % 4 != 0 else BRASS, Vector3(0.0, 0.0, -a))
	for n in 3:
		kit.box(Vector3(0.6, 5.2, 0.5), Vector3.ZERO, IRON_MID, Vector3(0.0, 0.0, PI * float(n) / 3.0))
	kit.cylinder(1.5, 1.5, 1.3, 10, Vector3.ZERO, BRASS, ALONG)
	return kit.build()


# The fire behind the grille. White, to be tinted.
static func door() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(5.8, 5.2, 0.2), Vector3(0.0, 0.0, 0.0), Color.WHITE)
	return kit.build()


static func grille() -> ArrayMesh:
	var kit := ModelKit.new()
	for n in 6:
		kit.box(Vector3(0.34, 5.6, 0.34), Vector3(-2.5 + float(n), 0.0, 0.3), IRON)
	for n in 3:
		kit.box(Vector3(6.0, 0.34, 0.3), Vector3(0.0, -1.8 + 1.8 * float(n), 0.36), IRON)
	return kit.build()


# An armoured shutter over a band, its face at +Z.
static func shutter() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(3.6, 3.4, 0.5), Vector3.ZERO, IRON_LIGHT)
	kit.box(Vector3(3.0, 0.3, 0.6), Vector3(0.0, 0.9, 0.05), IRON)
	kit.box(Vector3(3.0, 0.3, 0.6), Vector3(0.0, -0.9, 0.05), IRON)
	kit.cylinder(0.9, 0.9, 0.3, 8, Vector3(0.0, 0.0, 0.3), BRASS, ALONG)
	return kit.build()


# The band under it: a hub of hot metal. White, to be tinted.
static func band() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(3.3, 3.0, 1.1, 12, Vector3(0.0, 0.0, 0.1), Color.WHITE, ALONG)
	kit.cylinder(1.5, 1.8, 0.7, 10, Vector3(0.0, 0.0, 0.8), Color.WHITE, ALONG)
	return kit.build()


# And what is left when it has gone.
static func hole() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.blob(1.5, Vector3.ZERO, Color(0.03, 0.02, 0.025), Vector3(1.0, 1.0, 0.5), 0.3, 21, 1)
	for n in 6:
		var a := TAU * float(n) / 6.0
		kit.box(Vector3(0.35, 1.3, 0.2), Vector3(sin(a) * 1.5, cos(a) * 1.5, 0.45), IRON_LIGHT, Vector3(0.5, 0.0, -a))
	return kit.build()


# A fitter: a welder's mask on two legs.
static func fitter() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.75, 1.0, 0.5), Vector3(0.0, 1.05, 0.0), Color(0.3, 0.2, 0.18))
	kit.box(Vector3(0.6, 0.6, 0.6), Vector3(0.0, 1.85, 0.0), IRON)
	kit.box(Vector3(0.44, 0.16, 0.1), Vector3(0.0, 1.9, 0.32), BiomeProps._self_lit(Color(1.0, 0.7, 0.3), 1.0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.25, 0.7, 0.3), Vector3(0.2 * side, 0.3, 0.0), IRON_MID)
		kit.box(Vector3(0.22, 0.24, 1.0), Vector3(0.44 * side, 1.25, 0.4), Color(0.3, 0.2, 0.18))
	kit.box(Vector3(0.18, 0.18, 1.4), Vector3(0.3, 1.3, 0.8), IRON_LIGHT)
	return kit.build()


# A cone of light along +Z from the origin, one metre long and one wide at
# its far end, bright at the mouth and black at the rim.
static func cone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near := Color(1.0, 0.75, 0.4)
	var far := Color(0.75, 0.2, 0.04)
	for strip in 8:
		var a := float(strip) / 4.0 - 1.0
		var b := float(strip + 1) / 4.0 - 1.0
		var ca := 1.0 - a * a
		var cb := 1.0 - b * b
		# Along it: full to two thirds of the way, and gone at the end.
		for part: Array in [[0.0, 0.62, near, far], [0.62, 1.0, far, far * 0.12]]:
			var wa := lerpf(0.16, 1.0, part[0])
			var wb := lerpf(0.16, 1.0, part[1])
			for corner: Array in [[a * wa, part[0], part[2] * ca], [a * wb, part[1], part[3] * ca], [b * wb, part[1], part[3] * cb], [a * wa, part[0], part[2] * ca], [b * wb, part[1], part[3] * cb], [b * wa, part[0], part[2] * cb]]:
				st.set_color(corner[2])
				st.add_vertex(Vector3(corner[0], 0.0, -float(corner[1])))
	return st.commit()


# Daylight coming down a shaft: an open tube, one metre across and one tall,
# fading out toward the top.
static func shaft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 0.16], [0.3, 0.3], [1.0, 0.0]]
	for ring in 2:
		var low: Array = rings[ring]
		var high: Array = rings[ring + 1]
		for n in 32:
			var a := TAU * float(n) / 32.0
			var b := TAU * float(n + 1) / 32.0
			for corner: Array in [[low, a], [high, a], [high, b], [low, a], [high, b], [low, b]]:
				var shade: float = corner[0][1]
				st.set_color(Color(shade, shade * 0.94, shade * 0.8))
				st.add_vertex(Vector3(sin(corner[1]) * 0.5, corner[0][0], cos(corner[1]) * 0.5))
	return st.commit()


# What it comes apart into.
static func scraps() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var kit := ModelKit.new()
	kit.box(Vector3(4.0, 0.8, 5.2), Vector3.ZERO, IRON_MID)
	kit.box(Vector3(3.2, 1.2, 1.4), Vector3(0.4, 0.4, 1.0), IRON_LIGHT)
	out.append(kit.build())
	kit = ModelKit.new()
	kit.cylinder(3.0, 3.0, 0.9, 14, Vector3.ZERO, IRON_MID)
	kit.cylinder(1.2, 1.2, 1.1, 8, Vector3.ZERO, IRON_LIGHT)
	out.append(kit.build())
	kit = ModelKit.new()
	kit.cylinder(1.6, 1.9, 4.4, 9, Vector3.ZERO, IRON_MID, ALONG)
	kit.cylinder(2.2, 2.2, 0.5, 9, Vector3(0.0, 0.0, 2.2), BRASS, ALONG)
	out.append(kit.build())
	return out
