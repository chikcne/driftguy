class_name GibSystem
extends Node3D

# Direct 1:1 port of src/gibs.ts: enemies burst into flying wreckage pieces
# (chassis plates, bouncing/rolling wheels, pipes, spikes, skulls, sparks, thrown riders)
# trailing soot & fire smoke before settling and fading.

const SHAPES := ["box", "wheel", "pipe", "spike", "skull", "spark", "rider"]
const BAKED_SHAPES := ["wheel", "spark", "rider"]
const RIDER_HEIGHT := 1.1
const RIDER_THICKNESS := 0.34
const MAX_GIBS := 640
# A big enough pile-up of kills in one frame spawns more pieces than the pool
# holds, and the ring buffer would overwrite the first explosions' debris
# before it is ever drawn. Past these shares of the pool, later bursts in the
# same frame keep every 2nd, then every 4th piece, so every explosion keeps
# some debris and the work stays bounded.
const THIN_HALF_AT := MAX_GIBS / 2
const THIN_QUARTER_AT := MAX_GIBS * 3 / 4
# Off-screen gibs are not drawn. Pieces are at most a couple of metres across,
# but they fly up to ~10 m high and their shadows fall ~0.93 m per metre.
const GIB_VIEW_PAD := 14.0
const GRAVITY := 30.0
const AIR_DRAG := 0.25
const BOUNCE := 0.36
const WHEEL_BOUNCE := 0.58
const BOUNCE_KEEP := 0.72
const SETTLE_SPEED := 3.0
const SLIDE_FRICTION := 4.5
const ROLL_FRICTION := 0.55
const TOPPLE_SPEED := 2.2
const TOPPLE_FRICTION := 3.0
const REST_SPEED := 0.5
const FADE_SECONDS := 0.6
const INHERIT := 0.45
const TRAIL_INTERVAL := 0.06
const TRAIL_SECONDS := 1.4
# Trails pause while the smoke system is this full. A pile-up of kills can
# leave a hundred trailing pieces, enough to fill the whole puff pool with
# soot, which then starts overwriting the player's smoke.
const TRAIL_SMOKE_CAP := 1200
const HALF_TURN := PI

# Where a piece is in its flight (Gib.mode).
#
#   THROWN --strikes the player's car, or touches the ground--> AIR
#   AIR --lands too softly to bounce again--> GROUND --slides or rolls to a stop--> REST
#
# THROWN is a pipe or wrench on its way to the player: it flies exactly as AIR
# does, and is the only mode that can hurt the car. Everything else starts in
# AIR. Whatever the mode, a piece is gone when its life runs out.
const MODE_AIR := 0
const MODE_GROUND := 1
const MODE_REST := 2
const MODE_THROWN := 3

const TRAIL_NONE := 0
const TRAIL_SOOT := 1
const TRAIL_FIRE := 2


class Part:
	extends RefCounted
	var shape: String
	var size: Vector3
	var at: Vector3
	var color: Color
	# Worked out once in setup() so burst() does not redo them per piece.
	var batch: SimMath.InstanceBatch = null
	var tinted: bool = false
	var heft: float = 1.0
	var rest_clearance: float = 0.0
	var clearance: float = 0.0

	func _init(p_shape: String, p_size: Vector3, p_at: Vector3, p_color: Color) -> void:
		shape = p_shape
		size = p_size
		at = p_at
		color = p_color


class Gib:
	extends RefCounted
	var live: bool = false
	var shape: String = "box"
	var mode: int = MODE_AIR
	var x: float = 0.0
	var y: float = 0.0
	var z: float = 0.0
	var vx: float = 0.0
	var vy: float = 0.0
	var vz: float = 0.0
	var yaw: float = 0.0
	var pitch: float = 0.0
	var roll: float = 0.0
	var spin_yaw: float = 0.0
	var spin_pitch: float = 0.0
	var spin_roll: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0
	var sz: float = 1.0
	var color: Color = Color.WHITE
	var clearance: float = 0.0
	var rest_clearance: float = 0.0
	var age: float = 0.0
	var life: float = 0.0
	var trail: int = TRAIL_NONE
	var trail_timer: float = 0.0
	# For a THROWN piece: what it does to the car, and who threw it.
	var damage: float = 0.0
	var source_enemy: Variant = null
	# Set by _take(): the batch this shape draws into and whether it is tinted.
	var batch: SimMath.InstanceBatch = null
	var tinted: bool = false
	# Set on coming to rest: the transform _render() would build until the gib
	# starts fading, which never changes while it lies still.
	var rest_xform: Transform3D


var _pool: Array[Gib] = []
var _batches: Dictionary = {} # String -> SimMath.InstanceBatch
var _recipes: Dictionary = {} # String -> Array[Part]
var _cursor := 0
var _live := 0
var _spawned_this_frame := 0
var _tinted_shapes: Dictionary = {} # String -> bool
var _drawn := false # batches still hold instances from the last _render()


static func _box(sz: Vector3, at: Vector3, col: Color) -> Part:
	return Part.new("box", sz, at, col)


static func _pipe(diam: float, length: float, at: Vector3, col: Color) -> Part:
	return Part.new("pipe", Vector3(diam, diam, length), at, col)


static func _spike(length: float, at: Vector3) -> Part:
	return Part.new("spike", Vector3(0.2, 0.2, length), at, Palette.RAIDER_BONE)


static func _skull(diam: float, at: Vector3) -> Part:
	return Part.new("skull", Vector3(diam, diam, diam), at, Palette.RAIDER_BONE)


static func _wheel(diam: float, width: float, at: Vector3) -> Part:
	return Part.new("wheel", Vector3(width, diam, diam), at, Palette.RUBBER)


static func _add_axle(arr: Array[Part], x: float, z: float, diam: float, width: float) -> void:
	arr.append(_wheel(diam, width, Vector3(x, diam * 0.5, z)))
	arr.append(_wheel(diam, width, Vector3(-x, diam * 0.5, z)))


func _build_recipes() -> void:
	var bike: Array[Part] = [
		_wheel(0.72, 0.2, Vector3(0.0, 0.36, 0.85)),
		_wheel(0.72, 0.24, Vector3(0.0, 0.36, -0.8)),
		_box(Vector3(0.26, 0.34, 0.8), Vector3(0.0, 0.62, 0.4), Palette.RAIDER_RED),
		_box(Vector3(0.26, 0.34, 0.7), Vector3(0.0, 0.62, -0.4), Palette.RAIDER_RED),
		_box(Vector3(0.34, 0.24, 0.5), Vector3(0.0, 0.82, 0.2), Palette.RAIDER_BLACK),
		_box(Vector3(0.8, 0.07, 0.07), Vector3(0.0, 1.02, 0.62), Palette.METAL_DARK),
		_box(Vector3(0.06, 0.06, 1.5), Vector3(0.0, 1.5, -0.85), Palette.METAL_DARK),
		_box(Vector3(0.6, 0.04, 0.34), Vector3(0.0, 2.05, -1.15), Palette.RAIDER_RED),
	]

	var buggy: Array[Part] = []
	_add_axle(buggy, 0.95, 1.05, 0.9, 0.36)
	_add_axle(buggy, 1.0, -1.05, 1.0, 0.44)
	buggy.append_array([
		_box(Vector3(1.5, 0.3, 1.5), Vector3(0.0, 0.6, 0.75), Palette.RUST),
		_box(Vector3(1.5, 0.3, 1.5), Vector3(0.0, 0.6, -0.75), Palette.RUST),
		_box(Vector3(1.2, 0.34, 1.0), Vector3(0.0, 0.86, 1.0), Palette.RAIDER_RED),
		_box(Vector3(1.0, 0.5, 0.8), Vector3(0.0, 0.98, -1.05), Palette.METAL_DARK),
		_pipe(0.14, 0.9, Vector3(0.3, 1.5, -1.2), Palette.METAL),
		_pipe(0.14, 0.9, Vector3(-0.3, 1.5, -1.2), Palette.METAL),
		_box(Vector3(0.08, 0.08, 1.0), Vector3(0.66, 1.25, 0.45), Palette.RAIDER_BLACK),
		_box(Vector3(0.08, 0.08, 1.0), Vector3(-0.66, 1.25, 0.45), Palette.RAIDER_BLACK),
		_box(Vector3(0.08, 0.08, 1.0), Vector3(0.66, 1.25, -0.5), Palette.RAIDER_BLACK),
		_box(Vector3(0.08, 0.08, 1.0), Vector3(-0.66, 1.25, -0.5), Palette.RAIDER_BLACK),
		_box(Vector3(1.4, 0.08, 1.0), Vector3(0.0, 1.72, 0.0), Palette.RAIDER_BLACK),
		_skull(0.44, Vector3(0.0, 1.3, -0.05)),
		_box(Vector3(1.7, 0.16, 0.16), Vector3(0.0, 0.6, 1.58), Palette.METAL_DARK),
		_spike(0.6, Vector3(0.6, 0.62, 1.86)),
		_spike(0.7, Vector3(0.0, 0.62, 1.9)),
		_spike(0.6, Vector3(-0.6, 0.62, 1.86)),
	])

	var truck: Array[Part] = []
	_add_axle(truck, 1.2, 1.8, 1.2, 0.5)
	_add_axle(truck, 1.2, -0.9, 1.2, 0.5)
	_add_axle(truck, 1.2, -2.2, 1.2, 0.5)
	truck.append_array([
		_box(Vector3(2.2, 0.5, 2.8), Vector3(0.0, 0.95, 1.2), Palette.RAIDER_BLACK),
		_box(Vector3(2.2, 0.5, 2.8), Vector3(0.0, 0.95, -1.6), Palette.RAIDER_BLACK),
		_box(Vector3(2.2, 0.7, 1.7), Vector3(0.0, 1.55, 1.5), Palette.RUST_DARK),
		_box(Vector3(2.2, 0.12, 1.7), Vector3(0.0, 2.45, 1.5), Palette.RUST_DARK),
		_box(Vector3(1.9, 0.1, 0.5), Vector3(0.0, 2.0, 2.37), Palette.GLASS),
		_box(Vector3(2.3, 0.14, 1.6), Vector3(1.1, 1.7, -1.3), Palette.RUST),
		_box(Vector3(2.3, 0.14, 1.6), Vector3(-1.1, 1.7, -1.3), Palette.RUST),
		_box(Vector3(2.3, 0.14, 1.0), Vector3(0.0, 1.7, -2.9), Palette.RUST),
		_box(Vector3(2.36, 0.14, 3.36), Vector3(0.0, 2.26, -1.3), Palette.RUST_LIGHT),
		_box(Vector3(1.5, 0.14, 1.1), Vector3(0.7, 0.85, 2.85), Palette.METAL),
		_box(Vector3(1.5, 0.14, 1.1), Vector3(-0.7, 0.85, 2.85), Palette.METAL),
		_pipe(0.2, 1.6, Vector3(1.0, 3.0, 0.55), Palette.METAL),
		_pipe(0.2, 1.6, Vector3(-1.0, 3.0, 0.55), Palette.METAL),
		_skull(0.68, Vector3(0.0, 1.5, 2.42)),
		_box(Vector3(0.08, 0.08, 1.7), Vector3(0.9, 3.1, -2.6), Palette.METAL_DARK),
		_box(Vector3(0.8, 0.05, 0.5), Vector3(0.9, 3.7, -3.0), Palette.RAIDER_RED),
	])

	var interceptor: Array[Part] = []
	_add_axle(interceptor, 0.95, 1.3, 0.76, 0.34)
	_add_axle(interceptor, 1.0, -1.3, 0.86, 0.44)
	interceptor.append_array([
		_box(Vector3(1.86, 0.46, 2.2), Vector3(0.0, 0.6, 1.1), Palette.RAIDER_PURPLE),
		_box(Vector3(1.86, 0.46, 2.2), Vector3(0.0, 0.6, -1.1), Palette.RAIDER_PURPLE),
		_box(Vector3(1.5, 0.4, 1.7), Vector3(0.0, 1.0, -0.5), Palette.RAIDER_BLACK),
		_box(Vector3(1.56, 0.08, 1.4), Vector3(0.0, 1.24, -0.55), Palette.RAIDER_PURPLE),
		_box(Vector3(0.6, 0.42, 0.7), Vector3(0.0, 1.0, 1.15), Palette.METAL),
		_box(Vector3(0.7, 0.16, 0.5), Vector3(0.0, 1.28, 1.2), Palette.RAIDER_YELLOW),
		_box(Vector3(1.9, 0.08, 0.5), Vector3(0.0, 1.1, -2.1), Palette.RAIDER_BLACK),
		_box(Vector3(1.96, 0.2, 0.2), Vector3(0.0, 0.46, 2.26), Palette.METAL_DARK),
		_pipe(0.18, 1.6, Vector3(1.02, 0.5, -1.2), Palette.METAL),
		_pipe(0.18, 1.6, Vector3(-1.02, 0.5, -1.2), Palette.METAL),
		_spike(0.7, Vector3(0.7, 0.5, 2.6)),
		_spike(0.7, Vector3(-0.7, 0.5, 2.6)),
	])

	var rig: Array[Part] = []
	for z_off in [3.6, 1.0, -0.3, -3.0, -4.3]:
		_add_axle(rig, 1.45, z_off, 1.4, 0.6)
	rig.append_array([
		_box(Vector3(2.7, 0.6, 3.6), Vector3(0.0, 1.15, 3.1), Palette.RAIDER_BLACK),
		_box(Vector3(2.7, 0.6, 3.5), Vector3(0.0, 1.15, -0.4), Palette.RAIDER_BLACK),
		_box(Vector3(2.7, 0.6, 3.5), Vector3(0.0, 1.15, -3.9), Palette.RAIDER_BLACK),
		_box(Vector3(2.7, 0.9, 2.2), Vector3(0.0, 1.9, 3.4), Palette.RAIDER_RED),
		_box(Vector3(2.7, 0.16, 2.2), Vector3(0.0, 3.1, 3.4), Palette.RAIDER_RED),
		_box(Vector3(2.3, 0.1, 0.6), Vector3(0.0, 2.6, 4.52), Palette.GLASS),
		_box(Vector3(2.4, 1.0, 1.4), Vector3(0.0, 1.9, 5.0), Palette.RUST_DARK),
		_pipe(2.6, 2.2, Vector3(0.0, 2.75, 0.3), Palette.RUST),
		_pipe(2.6, 2.2, Vector3(0.0, 2.75, -1.9), Palette.RUST),
		_pipe(2.6, 2.2, Vector3(0.0, 2.75, -4.1), Palette.RUST),
		_pipe(2.7, 0.3, Vector3(0.0, 2.75, 0.2), Palette.RUST_DARK),
		_pipe(2.7, 0.3, Vector3(0.0, 2.75, -4.0), Palette.RUST_DARK),
		_box(Vector3(2.2, 0.18, 1.5), Vector3(0.95, 1.1, 5.95), Palette.METAL),
		_box(Vector3(2.2, 0.18, 1.5), Vector3(-0.95, 1.1, 5.95), Palette.METAL),
		_pipe(0.26, 2.4, Vector3(1.2, 4.0, 2.5), Palette.METAL),
		_pipe(0.26, 2.4, Vector3(-1.2, 4.0, 2.5), Palette.METAL),
		_skull(1.0, Vector3(0.0, 2.2, 5.75)),
		_spike(0.9, Vector3(0.0, 4.4, -3.4)),
		_spike(0.9, Vector3(0.0, 4.4, -2.0)),
		_spike(0.9, Vector3(0.0, 4.4, -0.6)),
		_box(Vector3(0.1, 0.1, 2.4), Vector3(1.2, 5.0, -4.6), Palette.METAL_DARK),
		_box(Vector3(1.3, 0.06, 0.8), Vector3(1.2, 5.8, -5.3), Palette.RAIDER_YELLOW),
	])

	var wreck_prop: Array[Part] = []
	_add_axle(wreck_prop, 1.14, -1.52, 0.98, 0.42)
	wreck_prop.append_array([
		_wheel(0.96, 0.40, Vector3(-1.16, 0.48, 1.48)),
		_box(Vector3(2.2, 0.56, 2.3), Vector3(0.0, 0.72, 1.2), Palette.RUST),
		_box(Vector3(2.2, 0.56, 2.3), Vector3(0.0, 0.72, -1.2), Palette.RUST_DARK),
		_box(Vector3(1.88, 0.16, 1.95), Vector3(0.08, 1.62, -0.38), Palette.RAIDER_YELLOW),
		_box(Vector3(1.98, 0.14, 1.45), Vector3(-0.06, 1.36, 1.48), Palette.RUST_LIGHT),
		_box(Vector3(0.14, 0.62, 1.15), Vector3(-1.42, 0.80, 0.15), Palette.RUST_LIGHT),
		_box(Vector3(2.35, 0.26, 0.28), Vector3(0.06, 0.52, 2.52), Palette.METAL_DARK),
		_box(Vector3(2.3, 0.26, 0.28), Vector3(0.0, 0.56, -2.52), Palette.METAL_DARK),
		_box(Vector3(0.78, 0.36, 0.85), Vector3(-0.08, 1.16, 1.45), Palette.SCRAP),
		_box(Vector3(0.65, 0.24, 0.65), Vector3(0.15, 1.22, -1.6), Palette.SCRAP),
		_pipe(0.16, 1.1, Vector3(-0.78, 0.38, -2.55), Palette.METAL),
	])

	# Monsters come apart in chunks of hide, bone and shell.
	var hide := Color("#c79a5e")
	var hide_dark := Color("#9c7242")
	var camel: Array[Part] = [
		_box(Vector3(1.6, 1.3, 1.6), Vector3(0.0, 3.2, 0.9), hide),
		_box(Vector3(1.6, 1.3, 1.6), Vector3(0.0, 3.2, -1.0), hide),
		_box(Vector3(1.2, 1.1, 1.3), Vector3(0.0, 4.2, -0.35), hide_dark),
		_box(Vector3(0.6, 0.6, 2.0), Vector3(0.0, 4.3, 2.3), hide),
		_box(Vector3(0.6, 0.6, 1.2), Vector3(0.0, 5.3, 3.3), hide),
		_box(Vector3(0.1, 1.1, 1.6), Vector3(1.04, 3.45, -0.3), Palette.RAIDER_RED),
		_box(Vector3(0.1, 1.1, 1.6), Vector3(-1.04, 3.45, -0.3), Palette.RAIDER_RED),
		_skull(0.6, Vector3(0.0, 6.4, -1.15)),
		_pipe(0.1, 1.7, Vector3(0.0, 5.5, -1.15), Palette.METAL_DARK),
	]
	for hip: Vector3 in [Vector3(0.62, 0.0, 1.4), Vector3(-0.62, 0.0, 1.4), Vector3(0.62, 0.0, -1.55), Vector3(-0.62, 0.0, -1.55)]:
		camel.append(_box(Vector3(0.4, 1.5, 0.45), Vector3(hip.x, 2.3, hip.z), hide))
		camel.append(_box(Vector3(0.3, 1.5, 0.32), Vector3(hip.x, 0.8, hip.z), hide_dark))

	var worm_hide := Color("#b98058")
	var worm_ridge := Color("#8a5438")
	var worm: Array[Part] = []
	for ring in 5:
		var ring_y := 1.0 + float(ring) * 1.7
		for quarter in 4:
			var a := (float(quarter) + 0.5 * float(ring % 2)) * PI * 0.5
			worm.append(_box(
				Vector3(1.7, 1.3, 1.7),
				Vector3(sin(a) * 1.3, ring_y, cos(a) * 1.3),
				worm_hide if (ring + quarter) % 2 == 0 else worm_ridge,
			))
	for tooth in 8:
		var a := float(tooth) / 8.0 * TAU
		worm.append(_spike(1.0, Vector3(sin(a) * 1.1, 9.4, cos(a) * 1.1)))

	var scarab: Array[Part] = [
		_box(Vector3(0.9, 0.5, 0.9), Vector3(0.0, 0.6, -0.5), Color("#2f5f63")),
		_box(Vector3(0.9, 0.5, 0.8), Vector3(0.0, 0.6, 0.3), Color("#2f5f63")),
		_box(Vector3(0.6, 0.4, 0.5), Vector3(0.0, 0.5, 0.85), Palette.RAIDER_BLACK),
		_spike(0.8, Vector3(0.0, 0.9, 1.2)),
	]

	_recipes = {
		"camel": camel,
		"worm": worm,
		"scarab": scarab,
		"bike": bike,
		"buggy": buggy,
		"truck": truck,
		"interceptor": interceptor,
		"rig": rig,
		"wreck": wreck_prop,
	}


func setup(shared_material: StandardMaterial3D) -> void:
	_build_recipes()
	var models := Models.build_gib_models()

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.8, 0.36)

	for shape: String in SHAPES:
		var tinted := not BAKED_SHAPES.has(shape)
		var mat: Material = glow_mat if shape == "spark" else shared_material
		var casts := shape != "spark"
		_batches[shape] = SimMath.InstanceBatch.new(self, models[shape], mat, MAX_GIBS, tinted, casts, "Gib_" + shape)

	_pool.resize(MAX_GIBS)
	for i in MAX_GIBS:
		_pool[i] = Gib.new()

	for shape: String in SHAPES:
		_tinted_shapes[shape] = not BAKED_SHAPES.has(shape)
	for pieces: Array[Part] in _recipes.values():
		for piece in pieces:
			var largest := maxf(piece.size.x, maxf(piece.size.y, piece.size.z))
			piece.batch = _batches[piece.shape]
			piece.tinted = _tinted_shapes[piece.shape]
			piece.heft = 1.0 / (0.75 + largest * 0.22)
			piece.rest_clearance = piece.size.x * 0.5 if piece.shape == "wheel" else piece.size.y * 0.5
			piece.clearance = piece.size.y * 0.5 if piece.shape == "wheel" else maxf(piece.rest_clearance, minf(largest * 0.35, 0.9))


func clear() -> void:
	for g in _pool:
		g.live = false
	_live = 0
	_drawn = true
	_render()


func prewarm(sim_x: float, y: float, sim_z: float) -> void:
	var spark_batch := _batches["spark"] as SimMath.InstanceBatch
	spark_batch.begin()
	spark_batch.push(sim_x, y, sim_z, 0.0, 0.0, 0.0, 0.001, 0.001, 0.001)
	spark_batch.commit()


func end_prewarm() -> void:
	if _live == 0:
		var spark_batch := _batches["spark"] as SimMath.InstanceBatch
		spark_batch.begin()
		spark_batch.commit()


func burst(
	kind: String,
	x: float,
	z: float,
	heading: float,
	vx: float,
	vz: float,
	push_x: float,
	push_z: float,
	power: float,
	burning: bool,
) -> void:
	var fx := sin(heading)
	var fz := cos(heading)
	var base := DesertTerrain.ground_height(x, z)
	var trail_chance := 0.5 if burning else 0.16
	var pieces: Array[Part] = _recipes[kind]
	var stride := _thinning_stride()
	var index := -1
	for piece in pieces:
		index += 1
		if index % stride != 0:
			continue
		var at := piece.at
		var size := piece.size
		var ox := at.x
		var oy := at.y
		var oz := at.z
		var off_x := oz * fx + ox * fz
		var off_z := oz * fz - ox * fx
		var reach := sqrt(off_x * off_x + off_z * off_z)
		var stray := randf() * TAU
		var dir_x := off_x / reach if reach > 0.25 else sin(stray)
		var dir_z := off_z / reach if reach > 0.25 else cos(stray)
		var heft := piece.heft
		var fling := randf_range(3.5, 10.0) * power * heft
		var g := _take_part(piece)
		g.mode = MODE_AIR
		g.x = x + off_x
		g.y = base + oy
		g.z = z + off_z
		g.vx = vx * INHERIT + push_x + dir_x * fling + (randf() * 2.0 - 1.0) * 2.5
		g.vz = vz * INHERIT + push_z + dir_z * fling + (randf() * 2.0 - 1.0) * 2.5
		g.vy = randf_range(7.0, 15.0) * sqrt(power) * heft + oy * 0.8
		g.yaw = heading
		g.pitch = 0.0
		g.roll = 0.0
		var spin := 15.0 * heft
		g.spin_yaw = (randf() * 2.0 - 1.0) * spin
		g.spin_pitch = (randf() * 2.0 - 1.0) * spin
		g.spin_roll = (randf() * 2.0 - 1.0) * spin
		g.sx = size.x
		g.sy = size.y
		g.sz = size.z
		var ch := randf_range(0.3, 0.7) if burning else randf_range(0.82, 1.0)
		var col := piece.color
		g.color = Color(col.r * ch, col.g * ch, col.b * ch, 1.0)
		g.rest_clearance = piece.rest_clearance
		g.clearance = piece.clearance
		g.age = 0.0
		g.life = randf_range(4.5, 7.5)
		if randf() < trail_chance:
			g.trail = TRAIL_FIRE if (burning and randf() < 0.6) else TRAIL_SOOT
		else:
			g.trail = TRAIL_NONE
		g.trail_timer = randf() * TRAIL_INTERVAL


# `from_y` starts the rider higher than saddle height (thrown from a train roof).
func throw_rider(x: float, z: float, heading: float, vx: float, vy: float, vz: float, from_y := -INF) -> void:
	var g := _take("rider")
	g.mode = MODE_AIR
	g.x = x
	g.y = maxf(DesertTerrain.ground_height(x, z) + RIDER_HEIGHT, from_y)
	g.z = z
	g.vx = vx
	g.vy = vy
	g.vz = vz
	g.yaw = heading
	g.pitch = -HALF_TURN * 0.5
	g.roll = 0.0
	g.spin_yaw = SimMath.rand_signed(4.0)
	g.spin_pitch = randf_range(5.0, 9.0) * (-1.0 if randf() < 0.7 else 1.0)
	g.spin_roll = SimMath.rand_signed(5.0)
	g.sx = 1.0
	g.sy = 1.0
	g.sz = 1.0
	g.clearance = 0.45
	g.rest_clearance = RIDER_THICKNESS * 0.5
	g.age = 0.0
	g.life = randf_range(4.5, 6.5)
	g.trail = TRAIL_NONE


func throw_pipe(
	x: float,
	y: float,
	z: float,
	vx: float,
	vy: float,
	vz: float,
	yaw: float,
	damage: float,
	source_enemy: Variant = null,
) -> Gib:
	var g := _take("pipe")
	g.mode = MODE_THROWN
	g.x = x
	g.y = y
	g.z = z
	g.vx = vx
	g.vy = vy
	g.vz = vz
	g.yaw = yaw
	g.pitch = 0.0
	g.roll = 0.0
	g.spin_yaw = SimMath.rand_signed(6.0)
	g.spin_pitch = randf_range(12.0, 18.0)
	g.spin_roll = SimMath.rand_signed(8.0)
	g.sx = 0.16
	g.sy = 0.16
	g.sz = 1.1
	g.color = Palette.METAL
	g.clearance = 0.16
	g.rest_clearance = 0.09
	g.age = 0.0
	g.life = randf_range(4.0, 5.5)
	g.trail = TRAIL_NONE
	g.damage = damage
	g.source_enemy = source_enemy
	return g


# A wrench flung from the War Train: flies and hits like a thrown pipe, but is
# a short, flat, rusty bar.
func throw_wrench(
	x: float,
	y: float,
	z: float,
	vx: float,
	vy: float,
	vz: float,
	yaw: float,
	damage: float,
	source_enemy: Variant = null,
) -> void:
	var g := throw_pipe(x, y, z, vx, vy, vz, yaw, damage, source_enemy)
	g.sx = 0.42
	g.sy = 0.14
	g.sz = 0.85
	g.color = Palette.RUST_LIGHT


func sparks(x: float, y: float, z: float, count: int, spd: float, vx: float, vz: float) -> void:
	var stride := _thinning_stride()
	if stride > 1:
		count = (count + stride - 1) / stride
	for _i in count:
		var angle := randf() * TAU
		var out := randf_range(0.3, 1.0) * spd
		var sz := randf_range(0.12, 0.26)
		var g := _take("spark")
		g.mode = MODE_AIR
		g.x = x
		g.y = y
		g.z = z
		g.vx = vx * INHERIT + sin(angle) * out
		g.vz = vz * INHERIT + cos(angle) * out
		g.vy = randf_range(0.3, 1.0) * spd
		g.yaw = angle
		g.pitch = 0.0
		g.roll = 0.0
		g.spin_yaw = (randf() * 2.0 - 1.0) * 20.0
		g.spin_pitch = (randf() * 2.0 - 1.0) * 20.0
		g.spin_roll = (randf() * 2.0 - 1.0) * 20.0
		g.sx = sz
		g.sy = sz
		g.sz = sz * randf_range(1.0, 2.5)
		g.clearance = sz * 0.5
		g.rest_clearance = sz * 0.5
		g.age = 0.0
		g.life = randf_range(0.35, 0.9)
		g.trail = TRAIL_NONE


func update_gibs(dt: float, smoke: SmokeSystem, car: CarBody = null, on_pipe_hit: Callable = Callable()) -> void:
	_spawned_this_frame = 0
	if _live == 0 and not _drawn:
		return
	# Each gib is drawn right after it moves: one pass over the pool, not two.
	for shape: String in SHAPES:
		(_batches[shape] as SimMath.InstanceBatch).begin()
	var cull := SimMath.view_active
	var view_cx := SimMath.view_cx
	var view_cz := SimMath.view_cz
	var view_ux := SimMath.view_ux
	var view_uz := SimMath.view_uz
	var reach_u := SimMath.view_half_u + GIB_VIEW_PAD
	var reach_v := SimMath.view_half_v + GIB_VIEW_PAD
	for g in _pool:
		if not g.live:
			continue
		var age := g.age + dt
		g.age = age
		var life := g.life
		if age >= life:
			g.live = false
			_live -= 1
			continue
		var mode := g.mode
		if mode == MODE_AIR or mode == MODE_THROWN:
			var prev_x := g.x
			var prev_y := g.y
			var prev_z := g.z
			_fly(g, dt, smoke)
			# Still THROWN after the step: it has not touched the ground.
			if g.mode == MODE_THROWN and car != null:
				_check_pipe_hit_car(g, prev_x, prev_y, prev_z, car, on_pipe_hit)
		elif mode == MODE_GROUND:
			_settle(g, dt)
		if cull:
			var dx := g.x - view_cx
			var dz := g.z - view_cz
			if absf(dx * view_ux + dz * view_uz) > reach_u or absf(dx * view_uz - dz * view_ux) > reach_v:
				continue
		var batch := g.batch
		var fade := minf(1.0, (life - age) / FADE_SECONDS)
		if fade >= 1.0:
			if g.mode == MODE_REST:
				batch.push_transform(g.rest_xform)
			else:
				batch.push(g.x, g.y, g.z, g.yaw, g.pitch, g.roll, g.sx, g.sy, g.sz)
		else:
			var sink := 0.0 if g.mode == MODE_AIR or g.mode == MODE_THROWN else g.clearance * (1.0 - fade)
			batch.push(g.x, g.y - sink, g.z, g.yaw, g.pitch, g.roll, g.sx * fade, g.sy * fade, g.sz * fade)
		if g.tinted:
			batch.tint(g.color)
	for shape: String in SHAPES:
		(_batches[shape] as SimMath.InstanceBatch).commit()
	_drawn = _live > 0


func _check_pipe_hit_car(g: Gib, prev_x: float, prev_y: float, prev_z: float, car: CarBody, on_pipe_hit: Callable) -> void:
	var gnd := DesertTerrain.ground_height(car.x, car.z)
	var pfx := sin(car.heading)
	var pfz := cos(car.heading)
	var prx := pfz
	var prz := -pfx
	var hit_hl := 2.35
	var hit_hw := 1.15

	var hit := false
	var hx := g.x
	var hy := g.y
	var hz := g.z
	var local_f := 0.0
	var local_r := 0.0
	for frac: float in [0.5, 1.0]:
		var sx := lerpf(prev_x, g.x, frac)
		var sy := lerpf(prev_y, g.y, frac)
		var sz := lerpf(prev_z, g.z, frac)
		if sy < gnd - 0.1 or sy > gnd + 2.25:
			continue
		var dx := sx - car.x
		var dz := sz - car.z
		var lf := dx * pfx + dz * pfz
		var lr := dx * prx + dz * prz
		if absf(lf) <= hit_hl and absf(lr) <= hit_hw:
			hit = true
			hx = sx
			hy = sy
			hz = sz
			local_f = lf
			local_r = lr
			break
	if not hit:
		return

	# Pipe struck the player vehicle: ricochet it off with debris physics
	g.mode = MODE_AIR
	g.x = hx
	g.y = hy
	g.z = hz
	var pen_f := hit_hl - absf(local_f)
	var pen_r := hit_hw - absf(local_r)
	var nx := 0.0
	var nz := 0.0
	if pen_f < pen_r:
		var s := 1.0 if local_f >= 0.0 else -1.0
		nx = pfx * s
		nz = pfz * s
	else:
		var s := 1.0 if local_r >= 0.0 else -1.0
		nx = prx * s
		nz = prz * s

	var rvx := g.vx - car.vx
	var rvz := g.vz - car.vz
	var impact_spd := sqrt(rvx * rvx + rvz * rvz)
	var vn := rvx * nx + rvz * nz
	if vn < 0.0:
		g.vx -= 1.45 * vn * nx
		g.vz -= 1.45 * vn * nz
	g.vx = g.vx * 0.45 + car.vx * 0.35 + nx * randf_range(4.0, 8.0)
	g.vz = g.vz * 0.45 + car.vz * 0.35 + nz * randf_range(4.0, 8.0)
	g.vy = randf_range(5.5, 9.5)
	g.spin_yaw = SimMath.rand_signed(18.0)
	g.spin_pitch = SimMath.rand_signed(20.0)
	g.spin_roll = SimMath.rand_signed(18.0)
	sparks(g.x, g.y, g.z, 6, 12.0, car.vx, car.vz)
	if on_pipe_hit.is_valid():
		on_pipe_hit.call(g.source_enemy, g.damage, impact_spd, g.x, g.y, g.z)


func _take(shape: String) -> Gib:
	var g := _pool[_cursor]
	_cursor = (_cursor + 1) % MAX_GIBS
	_spawned_this_frame += 1
	if not g.live:
		_live += 1
	g.live = true
	g.shape = shape
	g.batch = _batches[shape]
	g.tinted = _tinted_shapes[shape]
	g.damage = 0.0
	g.source_enemy = null
	return g


func _take_part(piece: Part) -> Gib:
	var g := _pool[_cursor]
	_cursor = (_cursor + 1) % MAX_GIBS
	_spawned_this_frame += 1
	if not g.live:
		_live += 1
	g.live = true
	g.shape = piece.shape
	g.batch = piece.batch
	g.tinted = piece.tinted
	g.damage = 0.0
	g.source_enemy = null
	return g


func _thinning_stride() -> int:
	if _spawned_this_frame < THIN_HALF_AT:
		return 1
	if _spawned_this_frame < THIN_QUARTER_AT:
		return 2
	return 4


static func _nearest_half_turn(angle: float) -> float:
	return round(angle / HALF_TURN) * HALF_TURN


func _fly(g: Gib, dt: float, smoke: SmokeSystem) -> void:
	var drag := exp(-AIR_DRAG * dt)
	g.vy -= GRAVITY * dt
	g.vx *= drag
	g.vz *= drag
	g.x += g.vx * dt
	g.y += g.vy * dt
	g.z += g.vz * dt
	g.yaw += g.spin_yaw * dt
	g.pitch += g.spin_pitch * dt
	g.roll += g.spin_roll * dt

	if g.trail != TRAIL_NONE and g.age < TRAIL_SECONDS:
		g.trail_timer -= dt
		if g.trail_timer <= 0.0 and smoke.count < TRAIL_SMOKE_CAP:
			g.trail_timer = TRAIL_INTERVAL
			var fire := g.trail == TRAIL_FIRE and g.age < TRAIL_SECONDS * 0.6
			smoke.emit(
				SmokeSystem.PUFF_FIRE if fire else SmokeSystem.PUFF_SOOT,
				g.x, g.y, g.z,
				g.vx * 0.15, 1.0, g.vz * 0.15,
				randf_range(0.3, 0.5), 1.1,
				randf_range(0.3, 0.5) if fire else randf_range(0.5, 0.9),
				0.7, 1.2 if fire else 0.5,
			)

	var fl := DesertTerrain.ground_height(g.x, g.z) + g.clearance
	if g.y > fl or g.vy > 0.0:
		return
	# Touched down: a THROWN piece is spent, and from here on is plain debris.
	g.mode = MODE_AIR
	g.y = fl
	var impact := -g.vy
	var spd := sqrt(g.vx * g.vx + g.vz * g.vz)
	if g.shape == "spark":
		g.life = minf(g.life, g.age + 0.12)
	if impact > SETTLE_SPEED:
		g.vy = impact * (WHEEL_BOUNCE if g.shape == "wheel" else BOUNCE)
		g.vx *= BOUNCE_KEEP
		g.vz *= BOUNCE_KEEP
		var tumble := clampf(spd * 0.9 + impact * 0.5, 2.0, 14.0)
		g.spin_yaw = SimMath.rand_signed(tumble)
		g.spin_pitch = SimMath.rand_signed(tumble)
		g.spin_roll = SimMath.rand_signed(tumble)
		return
	g.vy = 0.0
	g.mode = MODE_GROUND


func _settle(g: Gib, dt: float) -> void:
	var spd := sqrt(g.vx * g.vx + g.vz * g.vz)
	var friction := SLIDE_FRICTION
	var done := spd < REST_SPEED
	if g.shape == "wheel":
		if spd > TOPPLE_SPEED:
			friction = ROLL_FRICTION
			g.yaw += SimMath.wrap_angle(atan2(g.vx, g.vz) - g.yaw) * minf(1.0, 12.0 * dt)
			g.pitch += (spd / maxf(0.05, g.clearance)) * dt
			g.roll = SimMath.damp(g.roll, _nearest_half_turn(g.roll), 12.0, dt)
			done = false
		else:
			friction = TOPPLE_FRICTION
			var lying := _nearest_half_turn(g.roll - HALF_TURN * 0.5) + HALF_TURN * 0.5
			g.roll = SimMath.damp(g.roll, lying, 8.0, dt)
			g.pitch = SimMath.damp(g.pitch, _nearest_half_turn(g.pitch), 8.0, dt)
			g.clearance = SimMath.damp(g.clearance, g.rest_clearance, 8.0, dt)
			done = done and absf(g.roll - lying) < 0.04
	else:
		var flat_p := _nearest_half_turn(g.pitch)
		var flat_r := _nearest_half_turn(g.roll)
		g.pitch = SimMath.damp(g.pitch, flat_p, 14.0, dt)
		g.roll = SimMath.damp(g.roll, flat_r, 14.0, dt)
		g.spin_yaw *= exp(-3.0 * dt)
		g.yaw += g.spin_yaw * dt
		g.clearance = SimMath.damp(g.clearance, g.rest_clearance, 14.0, dt)
		done = done and absf(g.pitch - flat_p) + absf(g.roll - flat_r) < 0.04

	var slow := exp(-friction * dt)
	g.vx *= slow
	g.vz *= slow
	g.x += g.vx * dt
	g.z += g.vz * dt
	g.y = DesertTerrain.ground_height(g.x, g.z) + g.clearance
	if not done:
		return
	g.mode = MODE_REST
	g.clearance = g.rest_clearance
	g.y = DesertTerrain.ground_height(g.x, g.z) + g.clearance
	g.rest_xform = Transform3D(
		Basis.from_euler(Vector3(-g.pitch, -g.yaw, g.roll), EULER_ORDER_YXZ).scaled_local(Vector3(g.sx, g.sy, g.sz)),
		Vector3(g.x, g.y, -g.z),
	)


func _render() -> void:
	for shape: String in SHAPES:
		(_batches[shape] as SimMath.InstanceBatch).begin()
	var cull := SimMath.view_active
	var view_cx := SimMath.view_cx
	var view_cz := SimMath.view_cz
	var view_ux := SimMath.view_ux
	var view_uz := SimMath.view_uz
	var reach_u := SimMath.view_half_u + GIB_VIEW_PAD
	var reach_v := SimMath.view_half_v + GIB_VIEW_PAD
	for g in _pool:
		if g.live:
			_draw(g, cull, view_cx, view_cz, view_ux, view_uz, reach_u, reach_v)
	for shape: String in SHAPES:
		(_batches[shape] as SimMath.InstanceBatch).commit()
	_drawn = _live > 0


func _draw(
	g: Gib,
	cull: bool,
	view_cx: float,
	view_cz: float,
	view_ux: float,
	view_uz: float,
	reach_u: float,
	reach_v: float,
) -> void:
	if cull:
		var dx := g.x - view_cx
		var dz := g.z - view_cz
		if absf(dx * view_ux + dz * view_uz) > reach_u or absf(dx * view_uz - dz * view_ux) > reach_v:
			return
	var batch := g.batch
	var fade := minf(1.0, (g.life - g.age) / FADE_SECONDS)
	if g.mode == MODE_REST and fade >= 1.0:
		batch.push_transform(g.rest_xform)
	else:
		var sink := 0.0 if g.mode == MODE_AIR or g.mode == MODE_THROWN else g.clearance * (1.0 - fade)
		batch.push(g.x, g.y - sink, g.z, g.yaw, g.pitch, g.roll, g.sx * fade, g.sy * fade, g.sz * fade)
	if g.tinted:
		batch.tint(g.color)
