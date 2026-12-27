class_name GibSystem
extends Node3D

# Direct 1:1 port of src/gibs.ts: enemies burst into flying wreckage pieces
# (chassis plates, bouncing/rolling wheels, pipes, spikes, skulls, sparks, thrown riders)
# trailing soot & fire smoke before settling and fading.
# Simulation and MultiMesh packing run in native C++ (FastGibs / SimAccel).

const SHAPES := ["box", "wheel", "pipe", "spike", "skull", "spark", "rider"]
const BAKED_SHAPES := ["wheel", "spark", "rider"]
const RIDER_HEIGHT := 1.1
const RIDER_THICKNESS := 0.34
const MAX_GIBS := 640
const THIN_HALF_AT := MAX_GIBS / 2
const THIN_QUARTER_AT := MAX_GIBS * 3 / 4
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
const TRAIL_SMOKE_CAP := 1200
const HALF_TURN := PI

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


var _fast: FastGibs = FastGibs.new()
var _batches: Dictionary = {} # String -> SimMath.InstanceBatch
var _batch_nodes: Array[MultiMeshInstance3D] = []
var _recipes: Dictionary = {} # String -> Array[Part]
var _aliases: Dictionary = {} # enemy kind -> the recipe it borrows
var _live: int:
	get:
		return _fast.get_live_count()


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

	var bomber: Array[Part] = []
	_add_axle(bomber, 0.92, 0.95, 0.88, 0.38)
	_add_axle(bomber, 0.98, -0.95, 1.0, 0.46)
	bomber.append_array([
		_box(Vector3(1.55, 0.30, 1.45), Vector3(0.0, 0.56, 0.72), Palette.RAIDER_BLACK),
		_box(Vector3(1.55, 0.30, 1.40), Vector3(0.0, 0.56, -0.72), Palette.RAIDER_BLACK),
		_box(Vector3(1.25, 0.34, 0.95), Vector3(0.0, 0.84, 0.92), Palette.RUST_DARK),
		_pipe(0.84, 1.65, Vector3(0.46, 1.24, -0.45), SpecialRaiders.BOMBER_ORANGE),
		_pipe(0.84, 1.65, Vector3(-0.46, 1.24, -0.45), SpecialRaiders.BOMBER_ORANGE),
		_box(Vector3(0.42, 0.42, 0.42), Vector3(0.0, 1.45, -0.35), SpecialRaiders.BOMBER_STRIPE),
		_spike(0.62, Vector3(0.55, 0.60, 1.82)),
		_spike(0.62, Vector3(-0.55, 0.60, 1.82)),
	])

	var hoarder: Array[Part] = []
	_add_axle(hoarder, 1.02, 1.15, 0.92, 0.42)
	_add_axle(hoarder, 1.08, -1.15, 1.02, 0.48)
	hoarder.append_array([
		_box(Vector3(1.82, 0.34, 1.75), Vector3(0.0, 0.62, 0.88), Palette.METAL_DARK),
		_box(Vector3(1.82, 0.34, 1.70), Vector3(0.0, 0.62, -0.88), Palette.METAL_DARK),
		_box(Vector3(1.66, 0.42, 1.25), Vector3(0.0, 0.96, 1.05), SpecialRaiders.HOARDER_GOLD),
		_box(Vector3(1.48, 0.56, 1.10), Vector3(0.0, 1.38, 0.20), SpecialRaiders.HOARDER_TRIM),
		_box(Vector3(0.75, 0.38, 0.75), Vector3(0.36, 1.44, -0.78), Palette.SCRAP),
		_box(Vector3(0.75, 0.38, 0.75), Vector3(-0.34, 1.48, -0.92), Palette.SCRAP_CORE),
		_box(Vector3(0.95, 0.36, 0.44), Vector3(0.0, 1.42, -1.52), Palette.REPAIR),
		_box(Vector3(0.92, 0.06, 0.52), Vector3(0.75, 2.75, -1.92), SpecialRaiders.HOARDER_GOLD),
	])

	var drummer: Array[Part] = []
	_add_axle(drummer, 1.18, 1.55, 1.15, 0.50)
	_add_axle(drummer, 1.22, -1.25, 1.25, 0.54)
	drummer.append_array([
		_box(Vector3(2.15, 0.46, 2.40), Vector3(0.0, 0.88, 1.18), Palette.RAIDER_BLACK),
		_box(Vector3(2.15, 0.46, 2.35), Vector3(0.0, 0.88, -1.18), Palette.RAIDER_BLACK),
		_box(Vector3(2.05, 1.05, 1.65), Vector3(0.0, 1.58, 1.35), SpecialRaiders.DRUMMER_CRIMSON),
		_box(Vector3(2.22, 1.15, 1.75), Vector3(0.0, 1.92, -0.95), Palette.RAIDER_BLACK),
		_pipe(0.86, 0.65, Vector3(0.0, 2.38, -0.02), SpecialRaiders.DRUMMER_AMP),
		_pipe(0.68, 0.55, Vector3(0.74, 2.12, -0.04), SpecialRaiders.DRUMMER_CRIMSON),
		_pipe(0.68, 0.55, Vector3(-0.74, 2.12, -0.04), SpecialRaiders.DRUMMER_CRIMSON),
		_pipe(0.22, 2.1, Vector3(1.06, 2.75, 0.35), Palette.METAL),
		_pipe(0.22, 2.1, Vector3(-1.06, 2.75, 0.35), Palette.METAL),
	])

	var carrier: Array[Part] = []
	_add_axle(carrier, 1.24, 1.85, 1.22, 0.50)
	_add_axle(carrier, 1.24, -0.75, 1.22, 0.50)
	_add_axle(carrier, 1.24, -2.15, 1.22, 0.50)
	carrier.append_array([
		_box(Vector3(2.32, 0.48, 2.85), Vector3(0.0, 0.94, 1.28), Palette.RAIDER_BLACK),
		_box(Vector3(2.32, 0.48, 2.85), Vector3(0.0, 0.94, -1.58), Palette.RAIDER_BLACK),
		_box(Vector3(2.26, 1.32, 1.65), Vector3(0.0, 1.84, 1.68), SpecialRaiders.CARRIER_TEAL),
		_box(Vector3(0.18, 1.36, 3.45), Vector3(1.14, 1.86, -1.18), SpecialRaiders.CARRIER_DARK),
		_box(Vector3(0.18, 1.36, 3.45), Vector3(-1.14, 1.86, -1.18), SpecialRaiders.CARRIER_DARK),
		_box(Vector3(2.42, 0.20, 3.55), Vector3(0.0, 2.60, -1.18), SpecialRaiders.CARRIER_TEAL),
		_box(Vector3(2.10, 0.14, 1.25), Vector3(0.0, 0.85, -3.10), Palette.METAL),
		_pipe(0.18, 1.5, Vector3(1.06, 2.95, 0.72), Palette.METAL),
		_pipe(0.18, 1.5, Vector3(-1.06, 2.95, 0.72), Palette.METAL),
	])

	var pod: Array[Part] = [
		_box(Vector3(1.75, 0.56, 1.95), Vector3(0.0, 0.42, 0.0), SpecialRaiders.CARRIER_DARK),
		_box(Vector3(1.86, 0.22, 2.06), Vector3(0.0, 0.74, 0.0), SpecialRaiders.BOMBER_STRIPE),
		_box(Vector3(1.82, 0.18, 2.02), Vector3(0.0, 1.22, 0.0), SpecialRaiders.CARRIER_TEAL),
		_box(Vector3(0.22, 1.22, 0.22), Vector3(0.84, 0.66, 0.92), Palette.METAL),
		_box(Vector3(0.22, 1.22, 0.22), Vector3(-0.84, 0.66, -0.92), Palette.METAL),
	]

	_recipes = {
		"camel": camel,
		"worm": worm,
		"scarab": scarab,
		"bomber": bomber,
		"hoarder": hoarder,
		"drummer": drummer,
		"carrier": carrier,
		"pod": pod,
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

	var shape_to_id := {}
	_batch_nodes.clear()
	for s_idx in SHAPES.size():
		var shape: String = SHAPES[s_idx]
		shape_to_id[shape] = s_idx
		var tinted := not BAKED_SHAPES.has(shape)
		var mat: Material = glow_mat if shape == "spark" else shared_material
		var casts := shape != "spark"
		var batch := SimMath.InstanceBatch.new(self, models[shape], mat, MAX_GIBS, tinted, casts, "Gib_" + shape)
		_batches[shape] = batch
		_batch_nodes.append(batch.node)
		_fast.setup_batch(s_idx, batch.multimesh.get_rid(), tinted)

	for kind_name: String in _recipes.keys():
		var pieces: Array[Part] = _recipes[kind_name]
		var n := pieces.size()
		var shape_ids := PackedInt32Array()
		var sizes := PackedVector3Array()
		var ats := PackedVector3Array()
		var colors := PackedColorArray()
		var hefts := PackedFloat32Array()
		var clearances := PackedFloat32Array()
		var rest_clearances := PackedFloat32Array()
		shape_ids.resize(n)
		sizes.resize(n)
		ats.resize(n)
		colors.resize(n)
		hefts.resize(n)
		clearances.resize(n)
		rest_clearances.resize(n)
		for i in n:
			var piece := pieces[i]
			var largest := maxf(piece.size.x, maxf(piece.size.y, piece.size.z))
			piece.batch = _batches[piece.shape]
			piece.tinted = not BAKED_SHAPES.has(piece.shape)
			piece.heft = 1.0 / (0.75 + largest * 0.22)
			piece.rest_clearance = piece.size.x * 0.5 if piece.shape == "wheel" else piece.size.y * 0.5
			piece.clearance = piece.size.y * 0.5 if piece.shape == "wheel" else maxf(piece.rest_clearance, minf(largest * 0.35, 0.9))
			shape_ids[i] = int(shape_to_id[piece.shape])
			sizes[i] = piece.size
			ats[i] = piece.at
			colors[i] = piece.color
			hefts[i] = piece.heft
			clearances[i] = piece.clearance
			rest_clearances[i] = piece.rest_clearance
		_fast.register_recipe(kind_name, shape_ids, sizes, ats, colors, hefts, clearances, rest_clearances)


func _apply_visibility(mask: int) -> void:
	for s_idx in _batch_nodes.size():
		_batch_nodes[s_idx].visible = (mask & (1 << s_idx)) != 0


func clear() -> void:
	_fast.clear()
	_apply_visibility(0)


func prewarm(sim_x: float, y: float, sim_z: float) -> void:
	for batch: SimMath.InstanceBatch in _batches.values():
		batch.begin()
		batch.push(sim_x, y, sim_z, 0.0, 0.0, 0.0, 0.001, 0.001, 0.001)
		batch.tint(Color.WHITE)
		batch.commit()


func end_prewarm() -> void:
	for batch: SimMath.InstanceBatch in _batches.values():
		batch.begin()
		batch.commit()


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
	_fast.burst(_aliases.get(kind, kind), x, z, heading, vx, vz, push_x, push_z, power, burning)


# Makes burst(kind) throw the wreckage of `recipe`, one of the kinds above,
# for an enemy kind that has none of its own. An empty recipe throws nothing.
func set_alias(kind: String, recipe: String) -> void:
	_aliases[kind] = recipe


func throw_rider(x: float, z: float, heading: float, vx: float, vy: float, vz: float, from_y := -INF) -> void:
	_fast.throw_rider(x, z, heading, vx, vy, vz, from_y)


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
) -> void:
	_fast.throw_pipe(x, y, z, vx, vy, vz, yaw, damage, source_enemy)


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
	_fast.throw_wrench(x, y, z, vx, vy, vz, yaw, damage, source_enemy)


func sparks(x: float, y: float, z: float, count: int, spd: float, vx: float, vz: float) -> void:
	_fast.sparks(x, y, z, count, spd, vx, vz)


func update_gibs(dt: float, smoke: SmokeSystem, car: CarBody = null, on_pipe_hit: Callable = Callable()) -> void:
	_fast.set_view(
		SimMath.view_active,
		SimMath.view_cx,
		SimMath.view_cz,
		SimMath.view_ux,
		SimMath.view_uz,
		SimMath.view_half_u,
		SimMath.view_half_v,
	)
	var smoke_fast: Object = smoke._fast if smoke != null else null
	var hits: Array = _fast.update_gibs(
		dt,
		smoke_fast,
		car != null,
		car.x if car != null else 0.0,
		car.z if car != null else 0.0,
		car.vx if car != null else 0.0,
		car.vz if car != null else 0.0,
		car.heading if car != null else 0.0,
	)
	_apply_visibility(_fast.get_visible_mask())
	if not hits.is_empty() and on_pipe_hit.is_valid():
		for ev: Array in hits:
			on_pipe_hit.call(ev[0], ev[1], ev[2], ev[3], ev[4], ev[5])
