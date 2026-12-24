class_name ArtStyle
extends Node

signal style_changed(style_name: String)

const SAVE_PATH := "user://art_style.cfg"
const SAVE_SECTION := "art_style"
const SAVE_KEY := "id"
const CLASSIC_ID := "classic"
const SHADER_DIR := "res://shaders/styles/"
const SCREEN_PASS_LAYER_BELOW_HUD := 5
const NEVER_CULLED_MARGIN := 16384.0
const TARGET_ENVIRONMENT := "environment"
const TARGET_SUN := "sun"
const TARGET_MATERIAL := "material"
const TARGETS: Array[String] = [TARGET_ENVIRONMENT, TARGET_SUN, TARGET_MATERIAL]

const STYLES: Array[Dictionary] = [
	{
		"id": CLASSIC_ID,
		"name": "Classic",
	},
	{
		"id": "ink",
		"name": "Ligne Claire",
		"scene_pass": "ink_scene",
		"screen_pass": "ink_screen",
		TARGET_ENVIRONMENT: {
			"tonemap_mode": Environment.TONE_MAPPER_LINEAR,
			"ambient_light_color": Color(0.62, 0.6, 0.95),
			"ambient_light_energy": 0.5,
			"background_color": Color("#a8ddd0"),
			"fog_light_color": Color("#a8ddd0"),
			"glow_enabled": false,
		},
		TARGET_SUN: {
			"light_color": Color(1.0, 0.97, 0.9),
		},
		TARGET_MATERIAL: {
			"diffuse_mode": BaseMaterial3D.DIFFUSE_TOON,
		},
	},
	{
		"id": "riso",
		"name": "Riso Print",
		"scene_pass": "outline_scene",
		"scene_params": {"line_color": Color(0.02, 0.03, 0.08), "crease_opacity": 0.35},
		"screen_pass": "riso_screen",
		TARGET_ENVIRONMENT: {
			"glow_enabled": false,
		},
	},
	{
		"id": "neon",
		"name": "Neon Night",
		"scene_pass": "neon_scene",
		"screen_pass": "neon_screen",
		TARGET_ENVIRONMENT: {
			"background_color": Color("#12062a"),
			"fog_light_color": Color("#12062a"),
			"ambient_light_color": Color(0.55, 0.5, 1.0),
			"ambient_light_energy": 0.7,
			"glow_enabled": true,
			"glow_intensity": 1.0,
			"glow_bloom": 0.1,
			"glow_blend_mode": Environment.GLOW_BLEND_MODE_ADDITIVE,
		},
		TARGET_SUN: {
			"light_color": Color(1.0, 0.75, 0.95),
		},
		"adopted_shader_params": {
			"dust": {"art_style_tint": Color(0.55, 0.3, 1.0, 0.45)},
			"player_skid": {"mark_color": Color(0.25, 1.6, 2.0, 0.9)},
			"enemy_skid": {"mark_color": Color(2.0, 0.25, 1.1, 0.6)},
		},
	},
	{
		"id": "paper",
		"name": "Papercraft",
		"scene_pass": "paper_scene",
		"screen_pass": "paper_screen",
		TARGET_ENVIRONMENT: {
			"tonemap_mode": Environment.TONE_MAPPER_LINEAR,
			"ambient_light_color": Color(1.0, 0.96, 0.94),
			"ambient_light_energy": 0.62,
			"glow_enabled": false,
		},
		TARGET_SUN: {
			"light_color": Color(1.0, 0.97, 0.92),
			"light_energy": 0.75,
			"shadow_blur": 2.5,
		},
	},
	{
		"id": "dither",
		"name": "Dust-Bit",
		"scene_pass": "dither_scene",
		"screen_pass": "dither_screen",
		TARGET_ENVIRONMENT: {
			"tonemap_mode": Environment.TONE_MAPPER_LINEAR,
			"ambient_light_energy": 0.45,
			"glow_enabled": false,
		},
		TARGET_SUN: {
			"light_energy": 1.25,
		},
	},
	{
		"id": "painted",
		"name": "Painted Desert",
		"scene_pass": "painted_scene",
		"screen_pass": "painted_screen",
		TARGET_ENVIRONMENT: {
			"ambient_light_color": Color(0.58, 0.55, 1.0),
			"ambient_light_energy": 0.7,
			"glow_intensity": 0.5,
		},
		TARGET_SUN: {
			"light_color": Color(1.0, 0.84, 0.6),
			"light_energy": 1.2,
		},
	},
]

static var ignore_saved_style := false

var _targets: Dictionary = {}
var _classic_values: Dictionary = {}
var _scene_quad: MeshInstance3D
var _screen_layer: CanvasLayer
var _screen_rect: ColorRect
var _materials: Dictionary = {}
var _adopted_materials: Dictionary = {}
var _adopted_classic_params: Dictionary = {}
var _index := 0


static func index_of(style_id: String) -> int:
	for i in STYLES.size():
		if STYLES[i]["id"] == style_id:
			return i
	return -1


func setup(camera: Camera3D, environment: Environment, sun: DirectionalLight3D, shared_material: StandardMaterial3D) -> void:
	_targets = {
		TARGET_ENVIRONMENT: environment,
		TARGET_SUN: sun,
		TARGET_MATERIAL: shared_material,
	}
	_remember_classic_values()

	_scene_quad = _make_scene_quad()
	camera.add_child(_scene_quad)

	_screen_layer = CanvasLayer.new()
	_screen_layer.name = "ArtStyleScreenPass"
	_screen_layer.layer = SCREEN_PASS_LAYER_BELOW_HUD
	add_child(_screen_layer)
	_screen_rect = ColorRect.new()
	_screen_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_layer.add_child(_screen_rect)

	set_style(_saved_id(), false)


func adopt_shader_material(adopted_name: String, material: ShaderMaterial) -> void:
	_adopted_materials[adopted_name] = material
	var remembered := {}
	for style in STYLES:
		var params: Dictionary = (style.get("adopted_shader_params", {}) as Dictionary).get(adopted_name, {})
		for uniform_name: String in params:
			remembered[uniform_name] = material.get_shader_parameter(uniform_name)
	_adopted_classic_params[adopted_name] = remembered
	_apply_adopted_params(STYLES[_index])


func style_id() -> String:
	return STYLES[_index]["id"]


func style_name() -> String:
	return STYLES[_index]["name"]


func cycle(step: int = 1) -> void:
	set_style(STYLES[posmod(_index + step, STYLES.size())]["id"])


func set_style(style_id_wanted: String, remember: bool = true) -> void:
	var wanted := index_of(style_id_wanted)
	_index = wanted if wanted >= 0 else 0
	var style := STYLES[_index]

	_restore_classic_values()
	for target_key in TARGETS:
		var overrides: Dictionary = style.get(target_key, {})
		for property: String in overrides:
			_targets[target_key].set(property, overrides[property])

	_apply_adopted_params(style)

	_scene_quad.visible = style.has("scene_pass")
	if _scene_quad.visible:
		var scene_material := _pass_material(style, "scene_pass", "scene_params")
		scene_material.render_priority = RenderingServer.MATERIAL_RENDER_PRIORITY_MIN
		_describe_lighting_to(scene_material)
		_scene_quad.material_override = scene_material

	_screen_layer.visible = style.has("screen_pass")
	if _screen_layer.visible:
		_screen_rect.material = _pass_material(style, "screen_pass", "screen_params")

	if remember:
		_save_id()
	style_changed.emit(style_name())


func _apply_adopted_params(style: Dictionary) -> void:
	var overrides: Dictionary = style.get("adopted_shader_params", {})
	for adopted_name: String in _adopted_materials:
		var material: ShaderMaterial = _adopted_materials[adopted_name]
		var remembered: Dictionary = _adopted_classic_params[adopted_name]
		for uniform_name: String in remembered:
			material.set_shader_parameter(uniform_name, remembered[uniform_name])
		var params: Dictionary = overrides.get(adopted_name, {})
		for uniform_name: String in params:
			material.set_shader_parameter(uniform_name, params[uniform_name])


func _pass_material(style: Dictionary, shader_key: String, params_key: String) -> ShaderMaterial:
	var cache_key := "%s/%s" % [style["id"], shader_key]
	if not _materials.has(cache_key):
		var material := ShaderMaterial.new()
		material.shader = load("%s%s.gdshader" % [SHADER_DIR, style[shader_key]])
		var params: Dictionary = style.get(params_key, {})
		for uniform_name: String in params:
			material.set_shader_parameter(uniform_name, params[uniform_name])
		_materials[cache_key] = material
	return _materials[cache_key]


func _describe_lighting_to(scene_material: ShaderMaterial) -> void:
	var sun: DirectionalLight3D = _targets[TARGET_SUN]
	var environment: Environment = _targets[TARGET_ENVIRONMENT]
	var material: StandardMaterial3D = _targets[TARGET_MATERIAL]
	var direction_to_sun := sun.global_transform.basis.z
	var ambient := environment.ambient_light_color.srgb_to_linear().get_luminance() * environment.ambient_light_energy
	var sunlight := sun.light_color.srgb_to_linear().get_luminance() * sun.light_energy
	var flat_ground_facing := 1.0 if material.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON else direction_to_sun.y
	scene_material.set_shader_parameter("direction_to_sun", direction_to_sun)
	scene_material.set_shader_parameter("sand_brightness_in_shadow", ambient)
	scene_material.set_shader_parameter("sand_brightness_in_sun", ambient + sunlight * flat_ground_facing)


func _make_scene_quad() -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	mesh.flip_faces = true
	var quad := MeshInstance3D.new()
	quad.name = "ArtStyleScenePass"
	quad.mesh = mesh
	quad.extra_cull_margin = NEVER_CULLED_MARGIN
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.visible = false
	return quad


func _remember_classic_values() -> void:
	for target_key in TARGETS:
		var remembered := {}
		for style in STYLES:
			var overrides: Dictionary = style.get(target_key, {})
			for property: String in overrides:
				remembered[property] = _targets[target_key].get(property)
		_classic_values[target_key] = remembered


func _restore_classic_values() -> void:
	for target_key in TARGETS:
		var remembered: Dictionary = _classic_values[target_key]
		for property: String in remembered:
			_targets[target_key].set(property, remembered[property])


func _saved_id() -> String:
	var config := ConfigFile.new()
	if ignore_saved_style or config.load(SAVE_PATH) != OK:
		return CLASSIC_ID
	return str(config.get_value(SAVE_SECTION, SAVE_KEY, CLASSIC_ID))


func _save_id() -> void:
	if ignore_saved_style:
		return
	var config := ConfigFile.new()
	config.set_value(SAVE_SECTION, SAVE_KEY, style_id())
	config.save(SAVE_PATH)
