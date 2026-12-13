class_name Models
extends RefCounted

# Procedural models for enemies, bike riders, pickups, bullets, and gibs
# matching src/models.ts.

const HALF_PI := PI * 0.5
const WHEEL_AXIS := Vector3(0.0, 0.0, HALF_PI)
const RIDER_SEAT := Vector3(0.0, 0.9, -0.27)
const RIDER_SHOULDER := Vector3(0.29, 0.5, 0.17)
const RIDER_HIP := Vector3(0.25, -0.04, -0.02)


static func _wheel_pair(kit: ModelKit, x: float, z: float, diameter: float, width: float) -> void:
	kit.cylinder(diameter, diameter, width, 8, Vector3(x, diameter * 0.5, z), Palette.RUBBER, WHEEL_AXIS)
	kit.cylinder(diameter, diameter, width, 8, Vector3(-x, diameter * 0.5, z), Palette.RUBBER, WHEEL_AXIS)


static func _spike(kit: ModelKit, pos: Vector3, length: float) -> void:
	kit.cylinder(0.0, 0.16, length, 5, pos, Palette.RAIDER_BONE, Vector3(HALF_PI, 0.0, 0.0))


static func build_rider_models() -> Dictionary:
	var kit := ModelKit.new()
	var body := kit \
		.box(Vector3(0.46, 0.62, 0.32), Vector3(0.0, 0.3, 0.07), Palette.RAIDER_BLACK, Vector3(0.3, 0.0, 0.0)) \
		.box(Vector3(0.42, 0.18, 0.28), Vector3(0.0, -0.02, 0.0), Palette.RUST_DARK) \
		.blob(0.2, Vector3(0.0, 0.72, 0.25), Palette.RAIDER_BONE, Vector3.ONE, 0.05) \
		.build()

	var leg := kit \
		.box(Vector3(0.15, 0.2, 0.48), Vector3(0.0, 0.0, 0.22), Palette.RUST_DARK) \
		.box(Vector3(0.13, 0.42, 0.14), Vector3(0.0, -0.26, 0.40), Palette.RUST_DARK) \
		.box(Vector3(0.15, 0.12, 0.24), Vector3(0.0, -0.46, 0.45), Palette.RAIDER_BLACK) \
		.build()

	var arm := kit \
		.box(Vector3(0.12, 0.12, 0.66), Vector3(0.0, 0.0, 0.33), Palette.RAIDER_BLACK) \
		.box(Vector3(0.16, 0.16, 0.16), Vector3(0.0, 0.0, 0.72), Palette.RAIDER_BONE) \
		.build()

	# Weathered metal pipe held by biker before throwing (origin at grip, extends along +Z)
	kit \
		.cylinder(0.14, 0.14, 1.05, 7, Vector3(0.0, 0.0, 0.42), Palette.METAL, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.18, 0.18, 0.12, 7, Vector3(0.0, 0.0, 0.92), Palette.RUST_DARK, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.17, 0.17, 0.10, 7, Vector3(0.0, 0.0, -0.06), Palette.METAL_DARK, Vector3(HALF_PI, 0.0, 0.0))
	var pipe := kit.build()

	# Molotov held by a molotov biker: bottle, neck and a lit rag (same origin as the pipe)
	kit \
		.cylinder(0.17, 0.2, 0.42, 6, Vector3(0.0, 0.0, 0.2), Color(0.35, 0.75, 0.6), Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.09, 0.14, 0.2, 6, Vector3(0.0, 0.0, 0.5), Color(0.35, 0.75, 0.6), Vector3(HALF_PI, 0.0, 0.0)) \
		.blob(0.2, Vector3(0.0, 0.0, 0.74), Color(1.0, 0.72, 0.2), Vector3(1.0, 1.0, 1.3), 0.25, 3)
	var bottle := kit.build()

	return { "body": body, "leg": leg, "arm": arm, "pipe": pipe, "bottle": bottle }


static func build_enemy_models() -> Dictionary:
	var kit := ModelKit.new()

	# Bike
	kit \
		.cylinder(0.72, 0.72, 0.2, 8, Vector3(0.0, 0.36, 0.85), Palette.RUBBER, WHEEL_AXIS) \
		.cylinder(0.72, 0.72, 0.24, 8, Vector3(0.0, 0.36, -0.8), Palette.RUBBER, WHEEL_AXIS) \
		.box(Vector3(0.26, 0.34, 1.5), Vector3(0.0, 0.62, 0.0), Palette.RAIDER_RED) \
		.box(Vector3(0.34, 0.24, 0.5), Vector3(0.0, 0.82, 0.2), Palette.RAIDER_BLACK) \
		.box(Vector3(0.8, 0.07, 0.07), Vector3(0.0, 1.02, 0.62), Palette.METAL_DARK) \
		.box(Vector3(0.1, 0.5, 0.1), Vector3(0.0, 0.78, 0.74), Palette.METAL_DARK, Vector3(0.4, 0.0, 0.0)) \
		.box(Vector3(0.06, 1.5, 0.06), Vector3(0.0, 1.5, -0.85), Palette.METAL_DARK) \
		.box(Vector3(0.04, 0.34, 0.6), Vector3(0.0, 2.05, -1.15), Palette.RAIDER_RED)
	var bike := kit.build()

	# Molotov bike: the same machine in scorched yellow, a crate of bottles
	# over the back wheel, fuel cans slung either side and a flame pennant.
	kit \
		.cylinder(0.72, 0.72, 0.2, 8, Vector3(0.0, 0.36, 0.85), Palette.RUBBER, WHEEL_AXIS) \
		.cylinder(0.72, 0.72, 0.24, 8, Vector3(0.0, 0.36, -0.8), Palette.RUBBER, WHEEL_AXIS) \
		.box(Vector3(0.26, 0.34, 1.5), Vector3(0.0, 0.62, 0.0), Palette.RAIDER_YELLOW) \
		.box(Vector3(0.34, 0.24, 0.5), Vector3(0.0, 0.82, 0.2), Palette.RAIDER_BLACK) \
		.box(Vector3(0.8, 0.07, 0.07), Vector3(0.0, 1.02, 0.62), Palette.METAL_DARK) \
		.box(Vector3(0.1, 0.5, 0.1), Vector3(0.0, 0.78, 0.74), Palette.METAL_DARK, Vector3(0.4, 0.0, 0.0)) \
		.box(Vector3(0.5, 0.3, 0.44), Vector3(0.0, 0.98, -0.72), Palette.RUST_DARK) \
		.box(Vector3(0.18, 0.44, 0.4), Vector3(0.3, 0.6, -0.5), Palette.RAIDER_RED) \
		.box(Vector3(0.18, 0.44, 0.4), Vector3(-0.3, 0.6, -0.5), Palette.RAIDER_RED) \
		.box(Vector3(0.06, 1.5, 0.06), Vector3(0.0, 1.5, -0.85), Palette.METAL_DARK) \
		.box(Vector3(0.04, 0.34, 0.6), Vector3(0.0, 2.05, -1.15), Color(1.0, 0.6, 0.12))
	for bottle_x: float in [-0.14, 0.0, 0.14]:
		kit.cylinder(0.06, 0.06, 0.2, 5, Vector3(bottle_x, 1.22, -0.72), Color(0.35, 0.75, 0.6))
	var firebike := kit.build()

	# Buggy
	_wheel_pair(kit, 0.95, 1.05, 0.9, 0.36)
	_wheel_pair(kit, 1.0, -1.05, 1.0, 0.44)
	kit \
		.box(Vector3(1.5, 0.3, 3.0), Vector3(0.0, 0.6, 0.0), Palette.RUST) \
		.box(Vector3(1.2, 0.34, 1.0), Vector3(0.0, 0.86, 1.0), Palette.RAIDER_RED, Vector3(0.12, 0.0, 0.0)) \
		.box(Vector3(1.0, 0.5, 0.8), Vector3(0.0, 0.98, -1.05), Palette.METAL_DARK) \
		.cylinder(0.14, 0.14, 0.9, 5, Vector3(0.3, 1.5, -1.2), Palette.METAL) \
		.cylinder(0.14, 0.14, 0.9, 5, Vector3(-0.3, 1.5, -1.2), Palette.METAL) \
		.box(Vector3(0.08, 1.0, 0.08), Vector3(0.66, 1.25, 0.45), Palette.RAIDER_BLACK, Vector3(0.25, 0.0, 0.0)) \
		.box(Vector3(0.08, 1.0, 0.08), Vector3(-0.66, 1.25, 0.45), Palette.RAIDER_BLACK, Vector3(0.25, 0.0, 0.0)) \
		.box(Vector3(0.08, 1.0, 0.08), Vector3(0.66, 1.25, -0.5), Palette.RAIDER_BLACK, Vector3(-0.25, 0.0, 0.0)) \
		.box(Vector3(0.08, 1.0, 0.08), Vector3(-0.66, 1.25, -0.5), Palette.RAIDER_BLACK, Vector3(-0.25, 0.0, 0.0)) \
		.box(Vector3(1.4, 0.08, 1.0), Vector3(0.0, 1.72, -0.02), Palette.RAIDER_BLACK) \
		.blob(0.22, Vector3(0.0, 1.3, -0.05), Palette.RAIDER_BONE, Vector3.ONE, 0.05) \
		.box(Vector3(1.7, 0.16, 0.16), Vector3(0.0, 0.6, 1.58), Palette.METAL_DARK)
	_spike(kit, Vector3(0.6, 0.62, 1.86), 0.6)
	_spike(kit, Vector3(0.0, 0.62, 1.9), 0.7)
	_spike(kit, Vector3(-0.6, 0.62, 1.86), 0.6)
	var buggy := kit.build()

	# Truck
	_wheel_pair(kit, 1.2, 1.8, 1.2, 0.5)
	_wheel_pair(kit, 1.2, -0.9, 1.2, 0.5)
	_wheel_pair(kit, 1.2, -2.2, 1.2, 0.5)
	kit \
		.box(Vector3(2.2, 0.5, 5.6), Vector3(0.0, 0.95, -0.2), Palette.RAIDER_BLACK) \
		.box(Vector3(2.2, 1.3, 1.7), Vector3(0.0, 1.85, 1.5), Palette.RUST_DARK) \
		.box(Vector3(1.9, 0.5, 0.1), Vector3(0.0, 2.0, 2.37), Palette.GLASS) \
		.box(Vector3(2.3, 1.0, 3.3), Vector3(0.0, 1.7, -1.3), Palette.RUST) \
		.box(Vector3(2.36, 0.14, 3.36), Vector3(0.0, 2.26, -1.3), Palette.RUST_LIGHT) \
		.box(Vector3(1.5, 1.1, 0.14), Vector3(0.7, 0.85, 2.85), Palette.METAL, Vector3(0.2, 0.5, 0.0)) \
		.box(Vector3(1.5, 1.1, 0.14), Vector3(-0.7, 0.85, 2.85), Palette.METAL, Vector3(0.2, -0.5, 0.0)) \
		.cylinder(0.2, 0.2, 1.6, 6, Vector3(1.0, 3.0, 0.55), Palette.METAL) \
		.cylinder(0.2, 0.2, 1.6, 6, Vector3(-1.0, 3.0, 0.55), Palette.METAL) \
		.blob(0.34, Vector3(0.0, 1.5, 2.42), Palette.RAIDER_BONE, Vector3.ONE, 0.08) \
		.box(Vector3(0.08, 1.7, 0.08), Vector3(0.9, 3.1, -2.6), Palette.METAL_DARK) \
		.box(Vector3(0.05, 0.5, 0.8), Vector3(0.9, 3.7, -3.0), Palette.RAIDER_RED)
	var truck := kit.build()

	# Interceptor
	_wheel_pair(kit, 0.95, 1.3, 0.76, 0.34)
	_wheel_pair(kit, 1.0, -1.3, 0.86, 0.44)
	kit \
		.box(Vector3(1.86, 0.46, 4.4), Vector3(0.0, 0.6, 0.0), Palette.RAIDER_PURPLE) \
		.box(Vector3(1.5, 0.4, 1.7), Vector3(0.0, 1.0, -0.5), Palette.RAIDER_BLACK) \
		.box(Vector3(1.56, 0.08, 1.4), Vector3(0.0, 1.24, -0.55), Palette.RAIDER_PURPLE) \
		.box(Vector3(0.6, 0.42, 0.7), Vector3(0.0, 1.0, 1.15), Palette.METAL) \
		.box(Vector3(0.7, 0.16, 0.5), Vector3(0.0, 1.28, 1.2), Palette.RAIDER_YELLOW) \
		.box(Vector3(1.9, 0.08, 0.5), Vector3(0.0, 1.1, -2.1), Palette.RAIDER_BLACK, Vector3(-0.2, 0.0, 0.0)) \
		.box(Vector3(1.96, 0.2, 0.2), Vector3(0.0, 0.46, 2.26), Palette.METAL_DARK) \
		.cylinder(0.18, 0.18, 1.6, 6, Vector3(1.02, 0.5, -1.2), Palette.METAL, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.18, 0.18, 1.6, 6, Vector3(-1.02, 0.5, -1.2), Palette.METAL, Vector3(HALF_PI, 0.0, 0.0))
	_spike(kit, Vector3(0.7, 0.5, 2.6), 0.7)
	_spike(kit, Vector3(-0.7, 0.5, 2.6), 0.7)
	var interceptor := kit.build()

	# War Rig (Boss)
	for z_off in [3.6, 1.0, -0.3, -3.0, -4.3]:
		_wheel_pair(kit, 1.45, z_off, 1.4, 0.6)
	kit \
		.box(Vector3(2.7, 0.6, 10.6), Vector3(0.0, 1.15, -0.4), Palette.RAIDER_BLACK) \
		.box(Vector3(2.7, 1.7, 2.2), Vector3(0.0, 2.3, 3.4), Palette.RAIDER_RED) \
		.box(Vector3(2.3, 0.6, 0.1), Vector3(0.0, 2.6, 4.52), Palette.GLASS) \
		.box(Vector3(2.4, 1.0, 1.4), Vector3(0.0, 1.9, 5.0), Palette.RUST_DARK) \
		.cylinder(2.6, 2.6, 6.6, 10, Vector3(0.0, 2.75, -1.9), Palette.RUST, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(2.7, 2.7, 0.3, 10, Vector3(0.0, 2.75, 0.2), Palette.RUST_DARK, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(2.7, 2.7, 0.3, 10, Vector3(0.0, 2.75, -4.0), Palette.RUST_DARK, Vector3(HALF_PI, 0.0, 0.0)) \
		.box(Vector3(2.2, 1.5, 0.18), Vector3(0.95, 1.1, 5.95), Palette.METAL, Vector3(0.25, 0.55, 0.0)) \
		.box(Vector3(2.2, 1.5, 0.18), Vector3(-0.95, 1.1, 5.95), Palette.METAL, Vector3(0.25, -0.55, 0.0)) \
		.cylinder(0.26, 0.26, 2.4, 6, Vector3(1.2, 4.0, 2.5), Palette.METAL) \
		.cylinder(0.26, 0.26, 2.4, 6, Vector3(-1.2, 4.0, 2.5), Palette.METAL) \
		.blob(0.5, Vector3(0.0, 2.2, 5.75), Palette.RAIDER_BONE, Vector3.ONE, 0.08) \
		.box(Vector3(0.1, 2.4, 0.1), Vector3(1.2, 5.0, -4.6), Palette.METAL_DARK) \
		.box(Vector3(0.06, 0.8, 1.3), Vector3(1.2, 5.8, -5.3), Palette.RAIDER_YELLOW)
	for z_off in [-3.4, -2.0, -0.6]:
		kit.cylinder(0.0, 0.3, 0.9, 5, Vector3(0.0, 4.4, z_off), Palette.RAIDER_BONE)
	var rig := kit.build()

	return {
		"bike": bike,
		"firebike": firebike,
		"buggy": buggy,
		"truck": truck,
		"interceptor": interceptor,
		"rig": rig,
	}


static func build_scrap_model() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(1.05, 1.05, 0.56, 6, Vector3.ZERO, Palette.SCRAP_PICKUP, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.52, 0.52, 0.72, 6, Vector3.ZERO, Palette.SCRAP_CORE, Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


static func build_scrap_halo_model() -> PlaneMesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1.0, 1.0)
	return mesh


static func build_scrap_beacon_model() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	var r_bot := 0.5
	var r_top := 0.24
	for i in sides:
		var a0 := (float(i) / float(sides)) * TAU
		var a1 := (float(i + 1) / float(sides)) * TAU
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)
		var u0 := float(i) / float(sides)
		var u1 := float(i + 1) / float(sides)
		var n0 := Vector3(c0, 0.0, s0)
		var n1 := Vector3(c1, 0.0, s1)
		var b0 := Vector3(c0 * r_bot, 0.0, s0 * r_bot)
		var b1 := Vector3(c1 * r_bot, 0.0, s1 * r_bot)
		var t0 := Vector3(c0 * r_top, 1.0, s0 * r_top)
		var t1 := Vector3(c1 * r_top, 1.0, s1 * r_top)

		st.set_normal(n0)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(b0)
		st.set_normal(n1)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(b1)
		st.set_normal(n1)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(t1)

		st.set_normal(n0)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(b0)
		st.set_normal(n1)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(t1)
		st.set_normal(n0)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(t0)
	return st.commit()


static func build_repair_model() -> ArrayMesh:
	# Single watertight 12-corner extruded '+' prism with an inlaid bright core on
	# both faces so the inverted-hull outline expands cleanly with zero internal seams.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var a := 0.74
	var b := 0.27
	var ia := 0.46
	var ib := 0.13
	var d := 0.28

	var outer := PackedVector2Array([
		Vector2(-b, a), Vector2(b, a),
		Vector2(b, b), Vector2(a, b),
		Vector2(a, -b), Vector2(b, -b),
		Vector2(b, -a), Vector2(-b, -a),
		Vector2(-b, -b), Vector2(-a, -b),
		Vector2(-a, b), Vector2(-b, b),
	])
	var inner := PackedVector2Array([
		Vector2(-ib, ia), Vector2(ib, ia),
		Vector2(ib, ib), Vector2(ia, ib),
		Vector2(ia, -ib), Vector2(ib, -ib),
		Vector2(ib, -ia), Vector2(-ib, -ia),
		Vector2(-ib, -ib), Vector2(-ia, -ib),
		Vector2(-ia, ib), Vector2(-ib, ib),
	])
	var side_col := Color("#1bc952")

	# Helper closure to emit one flat-shaded triangle (Godot RH outward CCW winding)
	var emit_tri := func(p0: Vector3, p1: Vector3, p2: Vector3, col: Color) -> void:
		var n := (p2 - p0).cross(p1 - p0).normalized()
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(p2)

	# Front (+Z) and Back (-Z) caps: bright mint core '+' surrounded by vibrant green border
	for side in [1.0, -1.0]:
		var z: float = d * side
		var c0 := Vector3(0.0, 0.0, z)
		for i in 12:
			var j := (i + 1) % 12
			var oi := Vector3(outer[i].x, outer[i].y, z)
			var oj := Vector3(outer[j].x, outer[j].y, z)
			var ii := Vector3(inner[i].x, inner[i].y, z)
			var ij := Vector3(inner[j].x, inner[j].y, z)
			if side > 0.0:
				emit_tri.call(c0, ii, ij, Palette.REPAIR_CORE)
				emit_tri.call(ii, oi, oj, Palette.REPAIR)
				emit_tri.call(ii, oj, ij, Palette.REPAIR)
			else:
				emit_tri.call(c0, ij, ii, Palette.REPAIR_CORE)
				emit_tri.call(ii, oj, oi, Palette.REPAIR)
				emit_tri.call(ii, ij, oj, Palette.REPAIR)

	# 12 extruded side walls connecting front (+d) and back (-d)
	for i in 12:
		var j := (i + 1) % 12
		var f0 := Vector3(outer[i].x, outer[i].y, d)
		var f1 := Vector3(outer[j].x, outer[j].y, d)
		var b0 := Vector3(outer[i].x, outer[i].y, -d)
		var b1 := Vector3(outer[j].x, outer[j].y, -d)
		emit_tri.call(f0, b0, b1, side_col)
		emit_tri.call(f0, b1, f1, side_col)

	return st.commit()


static func build_bullet_model() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.14, 0.14, 1.4), Vector3.ZERO, Palette.HEADLIGHT) \
		.build()


static func build_player_bullet_model() -> ArrayMesh:
	# Bright incandescent tracer core + vivid orange tail; paired with a comic-ink outline
	# so spiral-gun rounds pop off both pale desert sand and dark smoke.
	return ModelKit.new() \
		.box(Vector3(0.32, 0.32, 1.35), Vector3(0.0, 0.0, 0.55), Color(1.0, 0.98, 0.78)) \
		.box(Vector3(0.24, 0.24, 1.75), Vector3(0.0, 0.0, -0.55), Color(1.0, 0.48, 0.08)) \
		.build()


static func build_mine_model() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(1.26, 1.46, 0.28, 8, Vector3(0.0, 0.14, 0.0), Palette.METAL_DARK) \
		.cylinder(0.96, 1.08, 0.14, 8, Vector3(0.0, 0.32, 0.0), Palette.METAL) \
		.box(Vector3(1.16, 0.08, 0.24), Vector3(0.0, 0.39, 0.0), Color("#ffcb2e")) \
		.box(Vector3(0.24, 0.08, 1.16), Vector3(0.0, 0.39, 0.0), Color("#ffcb2e")) \
		.build()


# A circular saw lying flat, spinning about its vertical axis.
static func build_saw_model() -> ArrayMesh:
	var blade_steel := Color("#eef4f8")
	var blade_rim := Palette.METAL_DARK
	var kit := ModelKit.new() \
		.cylinder(1.76, 1.76, 0.08, 12, Vector3.ZERO, blade_rim) \
		.cylinder(1.38, 1.38, 0.10, 12, Vector3.ZERO, blade_steel) \
		.cylinder(0.68, 0.68, 0.15, 8, Vector3.ZERO, Palette.CAR_STRIPE) \
		.cylinder(0.24, 0.24, 0.22, 6, Vector3.ZERO, Palette.METAL_DARK)
	for k in 8:
		var angle := TAU * float(k) / 8.0
		kit.box(
			Vector3(0.34, 0.08, 0.48),
			Vector3(sin(angle) * 0.94, 0.0, cos(angle) * 0.94),
			blade_steel,
			Vector3(0.0, angle + 0.6, 0.0),
		)
	return kit.build()


# Nose along +Z (sim forward).
static func build_rocket_model() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.42, 0.42, 1.45, 6, Vector3.ZERO, Palette.PAPER, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.0, 0.44, 0.65, 6, Vector3(0.0, 0.0, 1.05), Palette.CAR_STRIPE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.45, 0.45, 0.24, 6, Vector3(0.0, 0.0, 0.22), Palette.CAR_STRIPE_ALT, Vector3(HALF_PI, 0.0, 0.0)) \
		.box(Vector3(1.12, 0.08, 0.52), Vector3(0.0, 0.0, -0.56), Palette.METAL_DARK) \
		.box(Vector3(0.08, 1.12, 0.52), Vector3(0.0, 0.0, -0.56), Palette.METAL_DARK) \
		.build()


static func build_rocket_flame_model() -> ArrayMesh:
	# Glowing unshaded exhaust plume trailing behind the rocket along -Z.
	return ModelKit.new() \
		.cylinder(0.34, 0.0, 1.45, 6, Vector3(0.0, 0.0, -1.45), Color.WHITE, Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


static func build_mine_beacon_model() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.48, 0.54, 0.22, 8, Vector3(0.0, 0.50, 0.0), Color.WHITE) \
		.build()


static func build_grenade_model() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.70, 0.70, 0.88, 8, Vector3.ZERO, Palette.CACTUS_DARK) \
		.cylinder(0.76, 0.76, 0.20, 8, Vector3(0.0, 0.0, 0.0), Color("#ffbb22")) \
		.cylinder(0.74, 0.74, 0.14, 8, Vector3(0.0, 0.26, 0.0), Palette.METAL_DARK) \
		.cylinder(0.74, 0.74, 0.14, 8, Vector3(0.0, -0.26, 0.0), Palette.METAL_DARK) \
		.cylinder(0.32, 0.38, 0.26, 6, Vector3(0.0, 0.54, 0.0), Color("#ffcb2e")) \
		.box(Vector3(0.12, 0.56, 0.20), Vector3(0.36, 0.22, 0.0), Palette.METAL) \
		.build()


static func build_grenade_spark_model() -> ArrayMesh:
	return ModelKit.new() \
		.blob(0.36, Vector3(0.0, 0.74, 0.0), Color.WHITE, Vector3.ONE, 0.08) \
		.build()


static func build_net_pellet_model() -> ArrayMesh:
	# Compact rope-wrapped net canister/pellet with dark-iron end weights that pops open over targets.
	var lengthwise := Vector3(HALF_PI, 0.0, 0.0)
	return ModelKit.new() \
		.cylinder(0.68, 0.68, 0.90, 8, Vector3.ZERO, Palette.ROPE, lengthwise) \
		.cylinder(0.75, 0.75, 0.16, 8, Vector3(0.0, 0.0, 0.20), Palette.TEAL, lengthwise) \
		.cylinder(0.75, 0.75, 0.16, 8, Vector3(0.0, 0.0, -0.20), Palette.TEAL, lengthwise) \
		.cylinder(0.50, 0.58, 0.24, 6, Vector3(0.0, 0.0, 0.52), Palette.METAL_DARK, lengthwise) \
		.cylinder(0.50, 0.58, 0.24, 6, Vector3(0.0, 0.0, -0.52), Palette.METAL_DARK, lengthwise) \
		.cylinder(0.72, 0.72, 0.14, 8, Vector3.ZERO, Palette.PAPER, lengthwise) \
		.build()


static func build_net_cord_model() -> ArrayMesh:
	# Unit 1x1x1 white rope segment tinted per-instance by Combat._net_cord_batch.
	return ModelKit.new() \
		.box(Vector3(1.0, 1.0, 1.0), Vector3.ZERO, Color.WHITE) \
		.build()


static func build_net_weight_model() -> ArrayMesh:
	# Weighted dark-iron perimeter anchor with natural rope lashing collar.
	return ModelKit.new() \
		.cylinder(0.34, 0.40, 0.34, 6, Vector3(0.0, 0.0, 0.0), Palette.METAL_DARK) \
		.cylinder(0.28, 0.30, 0.14, 6, Vector3(0.0, 0.20, 0.0), Palette.ROPE_LIGHT) \
		.build()


static func build_net_knot_model() -> ArrayMesh:
	# Compact braided rope knot at net intersections.
	return ModelKit.new() \
		.cylinder(0.22, 0.24, 0.16, 6, Vector3.ZERO, Palette.ROPE_DARK) \
		.cylinder(0.15, 0.17, 0.10, 6, Vector3(0.0, 0.09, 0.0), Palette.ROPE_LIGHT) \
		.build()


static func build_gib_models() -> Dictionary:
	var kit := ModelKit.new()
	var white := Color.WHITE
	var lengthwise := Vector3(HALF_PI, 0.0, 0.0)
	return {
		"box": kit.box(Vector3.ONE, Vector3.ZERO, white).build(),
		"wheel": kit \
			.cylinder(1.0, 1.0, 1.0, 8, Vector3.ZERO, Palette.RUBBER, WHEEL_AXIS) \
			.cylinder(0.5, 0.5, 1.06, 6, Vector3.ZERO, Palette.METAL, WHEEL_AXIS) \
			.build(),
		"pipe": kit.cylinder(1.0, 1.0, 1.0, 8, Vector3.ZERO, white, lengthwise).build(),
		"spike": kit.cylinder(0.0, 1.0, 1.0, 5, Vector3.ZERO, white, lengthwise).build(),
		"skull": kit.blob(0.5, Vector3.ZERO, white, Vector3.ONE, 0.05).build(),
		"spark": kit.box(Vector3.ONE, Vector3.ZERO, white).build(),
		"rider": kit \
			.box(Vector3(0.46, 0.3, 0.62), Vector3(0.0, 0.0, 0.1), Palette.RAIDER_BLACK) \
			.blob(0.2, Vector3(0.0, 0.02, 0.6), Palette.RAIDER_BONE, Vector3.ONE, 0.05) \
			.box(Vector3(0.12, 0.12, 0.7), Vector3(0.42, -0.04, 0.42), Palette.RAIDER_BLACK, Vector3(0.0, 0.5, 0.0)) \
			.box(Vector3(0.12, 0.12, 0.7), Vector3(-0.4, -0.04, 0.1), Palette.RAIDER_BLACK, Vector3(0.0, 1.2, 0.0)) \
			.box(Vector3(0.15, 0.16, 0.8), Vector3(0.2, -0.04, -0.6), Palette.RUST_DARK, Vector3(0.0, 0.22, 0.0)) \
			.box(Vector3(0.15, 0.16, 0.8), Vector3(-0.2, -0.04, -0.6), Palette.RUST_DARK, Vector3(0.0, -0.3, 0.0)) \
			.build(),
	}
