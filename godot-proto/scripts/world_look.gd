class_name WorldLook
extends Node

const GROUND_SHADER := "res://shaders/look/ground_painted.gdshader"
const SCENERY_SHADER := "res://shaders/look/scenery_painted.gdshader"
const MOVER_OUTLINE_SHADER := "res://shaders/look/mover_outline.gdshader"
const UNLIT_TINT_GLOBAL := &"look_unlit_tint"
const NEVER_CULLED_MARGIN := 16384.0
const MOVER_TOON_EDGE_SOFTNESS := 0.3
const CRISP_SHADOW_BLUR := 0.35
const SUN_DISTANCE := 60.0
const MIDNIGHT_SECONDS := 1800.0

const MOODS_BY_RUN_SECONDS: Array[Dictionary] = [
	{
		"name": "day",
		"at": 0.0,
		"sun_color": Color(1.0, 0.88, 0.7),
		"sun_energy": 1.0,
		"sun_elevation_deg": 47.0,
		"shadow_opacity": 1.0,
		"ambient_color": Color(0.8, 0.78, 1.0),
		"ambient_energy": 0.62,
		"haze": Color("#f3c9a0"),
		"ground_light": Color(1.0, 1.0, 1.0),
		"shadow_pigment": Color(0.33, 0.27, 0.62),
		"scenery_shadow_fill": Color(0.07, 0.05, 0.2),
		"unlit_tint": Color(1.0, 1.0, 1.0),
		"glow": 0.35,
		"lamps_on": 0.0,
	},
	{
		"name": "late day",
		"at": 540.0,
		"sun_color": Color(1.0, 0.88, 0.7),
		"sun_energy": 1.0,
		"sun_elevation_deg": 47.0,
		"shadow_opacity": 1.0,
		"ambient_color": Color(0.8, 0.78, 1.0),
		"ambient_energy": 0.62,
		"haze": Color("#f3c9a0"),
		"ground_light": Color(1.0, 1.0, 1.0),
		"shadow_pigment": Color(0.33, 0.27, 0.62),
		"scenery_shadow_fill": Color(0.07, 0.05, 0.2),
		"unlit_tint": Color(1.0, 1.0, 1.0),
		"glow": 0.35,
		"lamps_on": 0.0,
	},
	{
		"name": "golden hour",
		"at": 720.0,
		"sun_color": Color(1.0, 0.66, 0.4),
		"sun_energy": 1.15,
		"sun_elevation_deg": 19.0,
		"shadow_opacity": 1.0,
		"ambient_color": Color(0.86, 0.66, 0.82),
		"ambient_energy": 0.6,
		"haze": Color(0.98, 0.68, 0.52),
		"ground_light": Color(1.0, 0.72, 0.5),
		"shadow_pigment": Color(0.42, 0.2, 0.5),
		"scenery_shadow_fill": Color(0.12, 0.04, 0.2),
		"unlit_tint": Color(1.0, 0.84, 0.72),
		"glow": 0.45,
		"lamps_on": 0.0,
	},
	{
		"name": "twilight",
		"at": 840.0,
		"sun_color": Color(0.85, 0.55, 0.68),
		"sun_energy": 0.5,
		"sun_elevation_deg": 9.0,
		"shadow_opacity": 0.0,
		"ambient_color": Color(0.66, 0.6, 0.95),
		"ambient_energy": 0.8,
		"haze": Color(0.6, 0.5, 0.74),
		"ground_light": Color(0.46, 0.4, 0.66),
		"shadow_pigment": Color(0.3, 0.2, 0.52),
		"scenery_shadow_fill": Color(0.08, 0.05, 0.2),
		"unlit_tint": Color(0.74, 0.66, 0.9),
		"glow": 0.55,
		"lamps_on": 0.7,
	},
	{
		"name": "dusk",
		"at": 1020.0,
		"sun_color": Color(0.58, 0.7, 1.0),
		"sun_energy": 0.6,
		"sun_elevation_deg": 56.0,
		"shadow_opacity": 0.55,
		"ambient_color": Color(0.44, 0.54, 0.96),
		"ambient_energy": 0.85,
		"haze": Color(0.34, 0.42, 0.72),
		"ground_light": Color(0.15, 0.27, 0.68),
		"shadow_pigment": Color(0.13, 0.16, 0.44),
		"scenery_shadow_fill": Color(0.02, 0.04, 0.16),
		"unlit_tint": Color(0.5, 0.58, 0.92),
		"glow": 0.7,
		"lamps_on": 1.0,
	},
	{
		"name": "late dusk",
		"at": 1620.0,
		"sun_color": Color(0.5, 0.62, 1.0),
		"sun_energy": 0.5,
		"sun_elevation_deg": 58.0,
		"shadow_opacity": 0.5,
		"ambient_color": Color(0.36, 0.46, 0.92),
		"ambient_energy": 0.78,
		"haze": Color(0.22, 0.29, 0.58),
		"ground_light": Color(0.09, 0.17, 0.5),
		"shadow_pigment": Color(0.09, 0.11, 0.34),
		"scenery_shadow_fill": Color(0.015, 0.03, 0.13),
		"unlit_tint": Color(0.42, 0.5, 0.84),
		"glow": 0.75,
		"lamps_on": 1.0,
	},
	{
		"name": "midnight",
		"at": MIDNIGHT_SECONDS,
		"sun_color": Color(0.4, 0.5, 0.95),
		"sun_energy": 0.22,
		"sun_elevation_deg": 62.0,
		"shadow_opacity": 0.4,
		"ambient_color": Color(0.2, 0.25, 0.6),
		"ambient_energy": 0.5,
		"haze": Color(0.025, 0.03, 0.09),
		"ground_light": Color(0.022, 0.03, 0.085),
		"shadow_pigment": Color(0.02, 0.025, 0.09),
		"scenery_shadow_fill": Color(0.0, 0.005, 0.03),
		"unlit_tint": Color(0.2, 0.24, 0.46),
		"glow": 0.95,
		"lamps_on": 1.0,
	},
]

var ground_material: ShaderMaterial
var scenery_material: ShaderMaterial
var mover_material: StandardMaterial3D
var lamps_on := 0.0

var _sun: DirectionalLight3D
var _environment: Environment
var _sun_heading := Vector2.RIGHT
var _shown_run_seconds := -1.0


static func mood_at(run_seconds: float) -> Dictionary:
	var moods := MOODS_BY_RUN_SECONDS
	var later := 1
	while later < moods.size() - 1 and float(moods[later]["at"]) < run_seconds:
		later += 1
	var from := moods[later - 1]
	var to := moods[later]
	var span := float(to["at"]) - float(from["at"])
	var progress := clampf((run_seconds - float(from["at"])) / span, 0.0, 1.0)
	var mood := {}
	for key: String in from:
		if key == "name":
			mood[key] = to[key] if progress > 0.5 else from[key]
		else:
			mood[key] = lerp(from[key], to[key], progress)
	return mood


func setup(camera: Camera3D, sun: DirectionalLight3D, environment: Environment, classic_material: StandardMaterial3D) -> void:
	_sun = sun
	_environment = environment
	_sun.shadow_blur = CRISP_SHADOW_BLUR
	var to_sun := _sun.global_transform.basis.z
	_sun_heading = Vector2(to_sun.x, to_sun.z).normalized()

	ground_material = _shader_material(GROUND_SHADER)
	scenery_material = _shader_material(SCENERY_SHADER)

	mover_material = classic_material.duplicate()
	mover_material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mover_material.roughness = MOVER_TOON_EDGE_SOFTNESS

	camera.add_child(_mover_outline_quad())
	show_run_time(0.0)


func show_run_time(run_seconds: float) -> void:
	if is_equal_approx(run_seconds, _shown_run_seconds):
		return
	_shown_run_seconds = run_seconds
	var mood := mood_at(run_seconds)
	lamps_on = mood["lamps_on"]

	var elevation := deg_to_rad(float(mood["sun_elevation_deg"]))
	var to_sun := Vector3(_sun_heading.x * cos(elevation), sin(elevation), _sun_heading.y * cos(elevation))
	_sun.look_at_from_position(to_sun * SUN_DISTANCE, Vector3.ZERO, Vector3.UP)
	_sun.light_color = mood["sun_color"]
	_sun.light_energy = mood["sun_energy"]
	_sun.shadow_opacity = mood["shadow_opacity"]

	_environment.ambient_light_color = mood["ambient_color"]
	_environment.ambient_light_energy = mood["ambient_energy"]
	_environment.background_color = mood["haze"]
	_environment.fog_light_color = mood["haze"]
	_environment.glow_intensity = mood["glow"]

	ground_material.set_shader_parameter("daylight", _as_multiplier(mood["ground_light"]))
	ground_material.set_shader_parameter("shadow_pigment", mood["shadow_pigment"])
	scenery_material.set_shader_parameter("shadow_fill", _as_multiplier(mood["scenery_shadow_fill"]))
	RenderingServer.global_shader_parameter_set(UNLIT_TINT_GLOBAL, _as_multiplier(mood["unlit_tint"]))


func _as_multiplier(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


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
