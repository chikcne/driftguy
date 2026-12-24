class_name WorldLook
extends Node

const GROUND_SHADER := "res://shaders/look/ground_painted.gdshader"
const SCENERY_SHADER := "res://shaders/look/scenery_painted.gdshader"
const MOVER_OUTLINE_SHADER := "res://shaders/look/mover_outline.gdshader"
const NEVER_CULLED_MARGIN := 16384.0
const MOVER_TOON_EDGE_SOFTNESS := 0.3
const CRISP_SHADOW_BLUR := 0.35

var ground_material: ShaderMaterial
var scenery_material: ShaderMaterial
var mover_material: StandardMaterial3D


func setup(camera: Camera3D, sun: DirectionalLight3D, classic_material: StandardMaterial3D) -> void:
	sun.shadow_blur = CRISP_SHADOW_BLUR
	ground_material = _shader_material(GROUND_SHADER)
	scenery_material = _shader_material(SCENERY_SHADER)

	mover_material = classic_material.duplicate()
	mover_material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mover_material.roughness = MOVER_TOON_EDGE_SOFTNESS

	camera.add_child(_mover_outline_quad())


func _shader_material(shader_path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(shader_path)
	return material


func _mover_outline_quad() -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	mesh.flip_faces = true
	var outline_material := _shader_material(MOVER_OUTLINE_SHADER)
	outline_material.render_priority = RenderingServer.MATERIAL_RENDER_PRIORITY_MIN
	var quad := MeshInstance3D.new()
	quad.name = "MoverOutline"
	quad.mesh = mesh
	quad.material_override = outline_material
	quad.extra_cull_margin = NEVER_CULLED_MARGIN
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return quad
