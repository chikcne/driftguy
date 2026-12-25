class_name HellLights
extends BiomeHazard

# Hell's small lights: soft points that face the camera, and pools of light
# lying on the ground. Whatever wants one calls glow() or pool() from its own
# draw(), every frame it shows. Also the ash that falls from 14:00.

const FLAKES := 80
const FLAKE_BOX := Vector3(96.0, 26.0, 84.0)

var _glows: SimMath.InstanceBatch
var _pools: SimMath.InstanceBatch
var _flakes: SimMath.InstanceBatch


func build(_ctx: BiomeContext) -> void:
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/look/lamp_glow.gdshader")
	glow.set_shader_parameter("brightness", 1.0)
	_glows = SimMath.InstanceBatch.new(_stage, QuadMesh.new(), glow, 260, true, false, "HellGlows")
	_batches.append(_glows)
	_pools = SimMath.InstanceBatch.new(_stage, _fading_disc(18), light_material(), 120, true, false, "HellPools")
	_batches.append(_pools)
	var kit := ModelKit.new()
	kit.box(Vector3(0.16, 0.03, 0.12), Vector3.ZERO, Color(0.66, 0.6, 0.62))
	_flakes = add_batch(kit.build(), FLAKES, true)


# Light laid over whatever is there: a mesh's colours are what it adds.
static func light_material() -> StandardMaterial3D:
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	light.vertex_color_use_as_albedo = true
	light.disable_fog = true
	return light


# A flat disc, white in the middle and black at the rim, in three rings.
static func _fading_disc(sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 1.0], [0.35, 0.62], [0.7, 0.2], [1.0, 0.0]]
	for ring in rings.size() - 1:
		for side in sides:
			var a := TAU * float(side) / float(sides)
			var b := TAU * float(side + 1) / float(sides)
			var near: Array = rings[ring]
			var far: Array = rings[ring + 1]
			for corner: Array in [[near, a], [far, a], [far, b], [near, a], [far, b], [near, b]]:
				var shade: float = corner[0][1]
				st.set_color(Color(shade, shade, shade))
				st.add_vertex(Vector3(sin(corner[1]) * corner[0][0], 0.0, cos(corner[1]) * corner[0][0]))
	return st.commit()


# A soft point of light `metres` across at a height above the ground.
func glow(x: float, y: float, z: float, color: Color, metres: float) -> void:
	if _glows == null or not SimMath.in_view(x, z, metres + 4.0):
		return
	_glows.push(x, y, z, 0.0, 0.0, 0.0, metres, metres, 1.0)
	_glows.tint(color)


# Light lying on the ground, brightest in the middle.
func pool(x: float, z: float, radius: float, color: Color) -> void:
	if _pools == null or not SimMath.in_view(x, z, radius):
		return
	pool_on(lie(x, z, radius), color)


# The same for light that stays where it is: ask lie() once and keep it.
func pool_on(lies: Transform3D, color: Color) -> void:
	if _pools == null:
		return
	_pools.push_transform(lies)
	_pools.tint(color)


# How a pool of light lies on the slope of the ground there.
static func lie(x: float, z: float, radius: float) -> Transform3D:
	var y := DesertTerrain.ground_height(x, z)
	var run := maxf(1.0, radius * 0.6)
	var east := DesertTerrain.ground_height(x + run, z) - DesertTerrain.ground_height(x - run, z)
	var north := DesertTerrain.ground_height(x, z + run) - DesertTerrain.ground_height(x, z - run)
	return Transform3D(
		Basis.from_euler(Vector3(atan2(north, run * 2.0), 0.0, atan2(east, run * 2.0)), EULER_ORDER_YXZ).scaled_local(Vector3(radius, 1.0, radius)),
		Vector3(x, y + 0.2 + radius * 0.035, -z),
	)


# Ash drifting down round the camera's view: `share` of all the flakes there are.
func fall_ash(share: float, time_s: float, ctx: BiomeContext) -> void:
	var count := int(share * float(FLAKES))
	var car := ctx.car
	var floor_y := DesertTerrain.ground_height(car.x, car.z)
	for n in count:
		var a := SimMath.hash2(n, 3)
		var b := SimMath.hash2(n, 71)
		var c := SimMath.hash2(n, 157)
		var x := fposmod(a * FLAKE_BOX.x + time_s * (0.8 + b) - car.x, FLAKE_BOX.x) - FLAKE_BOX.x * 0.5
		var z := fposmod(b * FLAKE_BOX.z + sin(time_s * 0.4 + c * 9.0) * 2.0 - car.z, FLAKE_BOX.z) - FLAKE_BOX.z * 0.5
		var y := fposmod(c * FLAKE_BOX.y - time_s * (2.2 + a * 1.6), FLAKE_BOX.y)
		var at_x := car.x + x
		var at_z := car.z + z
		_flakes.push(at_x, floor_y + y, at_z, time_s * (1.0 + a * 2.0) + c * 6.0, sin(time_s * 2.0 + b * 6.0), a * 3.0, 1.0 + b, 1.0, 1.0 + a)
