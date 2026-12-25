class_name UrbanGlow
extends BiomeHazard

# Light and paint laid on the city's streets, for everything in the zone that
# needs some: lamp pools, the searchlight, a Longshot's line, a strafing run's
# lanes. Each is thrown on whatever is there, so it lies on the slope of the
# road and over the wrecks, and reads in the dark. Call the static functions
# from draw(), every frame the thing shows.

const PIECE := 14.0 # a long strip is laid in pieces this long, each at its own ground
const POOLS := 40
const MARKS := 160

static var _pools: SimMath.InstanceBatch
static var _marks: SimMath.InstanceBatch


func build(_ctx: BiomeContext) -> void:
	var round := CylinderMesh.new()
	round.top_radius = 1.0
	round.bottom_radius = 1.0
	round.height = 1.0
	round.radial_segments = 14
	round.rings = 1
	_pools = _batch(round, "res://shaders/look/city_light.gdshader", POOLS, false)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_marks = _batch(box, "res://shaders/look/city_paint.gdshader", MARKS, true)


# Another biome may have one of these too: the calls go to the one that is here.
func enter(_ctx: BiomeContext) -> void:
	if _batches.size() == 2:
		_pools = _batches[0]
		_marks = _batches[1]


func _batch(mesh: Mesh, shader: String, most: int, custom: bool) -> SimMath.InstanceBatch:
	var material := ShaderMaterial.new()
	material.shader = load(shader)
	material.render_priority = 1 if custom else 0
	var batch := SimMath.InstanceBatch.new(_stage, mesh, material, most, true, false, "UrbanGlow_%d" % _batches.size(), custom)
	_batches.append(batch)
	return batch


# A pool of light. `edge` runs from 0, a lamp's soft one, to 1, a beam's.
static func pool(x: float, z: float, radius: float, color: Color, edge: float = 0.0) -> void:
	if _pools == null or not SimMath.in_view(x, z, radius):
		return
	_pools.push(x, DesertTerrain.ground_height(x, z) + 2.0, z, 0.0, 0.0, 0.0, radius, 9.0, radius)
	_pools.tint(Color(color.r, color.g, color.b, edge))


# A strip on the ground from (x, z) along `heading`. `dash` is metres from one
# dash to the next, 0 for a whole line; `run` slides them along. `over` draws
# it over smoke and all.
static func strip(x: float, z: float, heading: float, length: float, width: float, color: Color, dash: float = 0.0, run: float = 0.0, over: bool = false) -> void:
	if _marks == null or length < 0.1:
		return
	var fx := sin(heading)
	var fz := cos(heading)
	var count := maxi(1, int(ceil(length / PIECE)))
	var each := length / float(count)
	for n in count:
		var u := (float(n) + 0.5) * each
		var cx := x + fx * u
		var cz := z + fz * u
		if not SimMath.in_view(cx, cz, each):
			continue
		_mark(cx, cz, heading, width, each, color, Color(2.0 if over else 0.0, dash, float(n) * each - run, 0.0))


# A ring on the ground, its line `thick` metres wide; or `lift` metres above
# it, for one that lies on a roof.
static func ring(x: float, z: float, radius: float, color: Color, thick: float = 0.5, dash: float = 0.0, run: float = 0.0, lift: float = 0.0, over: bool = false) -> void:
	if _marks != null and SimMath.in_view(x, z, radius):
		_mark(x, z, 0.0, radius * 2.0, radius * 2.0, color, Color(3.0 if over else 1.0, dash, run, thick), lift)


static func _mark(x: float, z: float, heading: float, width: float, length: float, color: Color, custom: Color, lift: float = 0.0) -> void:
	if _marks.count >= _marks.capacity:
		return
	_marks.push(x, DesertTerrain.ground_height(x, z) + lift, z, heading, 0.0, 0.0, width, 10.0, length)
	_marks.tint(color)
	_marks.set_custom(custom)
