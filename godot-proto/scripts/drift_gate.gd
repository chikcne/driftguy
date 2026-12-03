class_name DriftGate
extends RefCounted

# A gap between two solid obstacles that pays out EXP when the player drifts
# through it. The gate itself is just the line segment across the gap (sim
# coordinates, collider edge to collider edge) plus its glowing marker mesh.

const RIBBON_WIDTH := 3.4
const RIBBON_LIFT := 0.12
const CURTAIN_HEIGHT := 2.4
const EDGE_OVERLAP := 0.35 # tuck the line ends just inside each obstacle
const SEGMENTS := 20
const FADE_SECONDS := 0.55
const FLASH_SECONDS := 0.45

static var _material: ShaderMaterial

var key: Vector2i # quantised gap midpoint: stable across chunk reloads
var wide := false # an easy, wide gap: dimmer marker and a smaller reward
var ax: float
var az: float
var bx: float
var bz: float
var width: float

# Gate life (state).
#
#   LIVE --the player drifts through it--> FADING --flash and glow run out--> SPENT
#
# Only a LIVE gate can be crossed. A gate rebuilt when its chunk streams back
# in after being cleared starts out SPENT. FADING gates are the ones the world
# keeps animating.
const LIVE := 0
const FADING := 1
const SPENT := 2
var state := LIVE
var fade := 1.0 # 1 live -> 0 spent
var flash := 0.0
var mesh: MeshInstance3D


func _init(p_key: Vector2i, p_ax: float, p_az: float, p_bx: float, p_bz: float, p_wide: bool = false) -> void:
	key = p_key
	wide = p_wide
	ax = p_ax
	az = p_az
	bx = p_bx
	bz = p_bz
	width = sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))


# True when the move (x0,z0)->(x1,z1) crosses the gate segment.
func crossed_by(x0: float, z0: float, x1: float, z1: float) -> bool:
	var rx := x1 - x0
	var rz := z1 - z0
	var sx := bx - ax
	var sz := bz - az
	var denom := rx * sz - rz * sx
	if absf(denom) < 1e-9:
		return false
	var qx := ax - x0
	var qz := az - z0
	var t := (qx * sz - qz * sx) / denom
	var u := (qx * rz - qz * rx) / denom
	return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0


func mark_cleared() -> void:
	state = FADING
	flash = 1.0


# For a gate cleared earlier in the run whose chunk has streamed back in.
# Call before build_mesh().
func mark_spent() -> void:
	state = SPENT
	fade = 0.0


# Returns false once the gate has fully faded and no longer needs updates.
func animate(dt: float) -> bool:
	if state != FADING:
		return false
	flash = maxf(0.0, flash - dt / FLASH_SECONDS)
	fade = maxf(0.0, fade - dt / FADE_SECONDS)
	var spent := fade <= 0.0 and flash <= 0.0
	if is_instance_valid(mesh):
		mesh.set_instance_shader_parameter("live", fade)
		mesh.set_instance_shader_parameter("flash", flash)
		if spent:
			mesh.visible = false
	if spent:
		state = SPENT
	return not spent


func build_mesh(parent: Node) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/drift_gate.gdshader")
		_material.render_priority = 3

	var ux := (bx - ax) / maxf(width, 0.001)
	var uz := (bz - az) / maxf(width, 0.001)
	# Perpendicular in sim space (direction of travel through the gap).
	var px := uz
	var pz := -ux
	var x0 := ax - ux * EDGE_OVERLAP
	var z0 := az - uz * EDGE_OVERLAP
	var span := width + EDGE_OVERLAP * 2.0
	var half_w := RIBBON_WIDTH * (0.36 if wide else 0.5)
	var glow_scale := 0.55 if wide else 1.0

	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	# Ground ribbon: two rows hugging the terrain.
	for i in SEGMENTS + 1:
		var f := float(i) / float(SEGMENTS)
		var cx := x0 + ux * span * f
		var cz := z0 + uz * span * f
		for side in 2:
			var s := -1.0 if side == 0 else 1.0
			var vx := cx + px * half_w * s
			var vz := cz + pz * half_w * s
			verts.append(Vector3(vx, DesertTerrain.ground_height(vx, vz) + RIBBON_LIFT, -vz))
			uvs.append(Vector2(f, float(side)))
			cols.append(Color(0.0, glow_scale, 0.0, 1.0))
	for i in SEGMENTS:
		var a := i * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])

	# Vertical light curtain standing on the centre line.
	var base := verts.size()
	for i in SEGMENTS + 1:
		var f := float(i) / float(SEGMENTS)
		var cx := x0 + ux * span * f
		var cz := z0 + uz * span * f
		var gy := DesertTerrain.ground_height(cx, cz) + RIBBON_LIFT
		verts.append(Vector3(cx, gy, -cz))
		uvs.append(Vector2(f, 0.0))
		cols.append(Color(1.0, glow_scale, 0.0, 1.0))
		verts.append(Vector3(cx, gy + CURTAIN_HEIGHT, -cz))
		uvs.append(Vector2(f, 1.0))
		cols.append(Color(1.0, glow_scale, 0.0, 1.0))
	for i in SEGMENTS:
		var a := base + i * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	mesh = MeshInstance3D.new()
	mesh.name = "DriftGate_%d_%d" % [key.x, key.y]
	mesh.mesh = arr_mesh
	mesh.material_override = _material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.set_instance_shader_parameter("live", fade)
	mesh.set_instance_shader_parameter("flash", flash)
	mesh.visible = state == LIVE
	parent.add_child(mesh)


func dispose() -> void:
	if is_instance_valid(mesh):
		mesh.queue_free()
	mesh = null
