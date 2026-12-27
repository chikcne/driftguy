class_name SmokeSystem
extends Node3D

# Direct port of src/smoke.ts puff simulation + GPU cel-shaded clustered lump
# MultiMesh renderer tuned for 60-120 FPS on iOS Metal.
# Hot simulation & MultiMesh packing run in native C++ (FastSmoke / SimAccel).

const PUFF_WHITE := 0
const PUFF_STEAM := 10
# 1..9 and 11..16 are the coloured smokes (SmokeMixtures).
const SMOKE_DAMAGE_KINDS := SmokeMixtures.MIX_TOTAL_KINDS

const PUFF_OIL := 160
const PUFF_BURNING_OIL := 161
const PUFF_BLACK_ICE := 162
const PUFF_PITCH := 163
const DAMAGING_KINDS := 164 # All gameplay-sampled kinds stored in the spatial grid

const PUFF_DUST := 164
const PUFF_FIRE := 165
const PUFF_SOOT := 166
const PUFF_SPARK := 167
const PUFF_MIST := 168
const TOTAL_KINDS := 169

const OIL_SETTLE_SECONDS := 0.22
const OIL_MAX_RADIUS := 3.1
const OIL_GROWTH_TIME_CAP := 0.85
const OIL_AIR_DRAG := 7.5
const OIL_SINK_SPEED := -7.5
const OIL_SLICK_HEIGHT := 0.14
const OIL_SPREAD_DELAY := 0.055
const OIL_SPREAD_REACH := 2.1
const OIL_BURN_LIFE := 5.2
const OIL_FLAME_INTERVAL := 0.34
const OIL_FLAME_HEADROOM := 260

const MAX_PUFFS := 2200
const MAX_DENSE := 1800
const MAX_DUST := 600
const GRID_CELL := 4.0
const GRID_SPAN := 128
const GRID_HALF := 64
const MAX_RADIUS := 8.0
const SQUASH_RADIUS := 4.5
const AIR_DRAG := 2.2
const JET_DRAG := 0.35
const HEAT_FADE_SECONDS := 1.5
const HOT_RISE_SPEED := 2.4
const COOL_RISE_SPEED := 0.3
const LOFT_MIN := 0.6
const LOFT_SPREAD := 0.9
const CEILING_HEIGHT := 10.0
const GROUND_HUG := 0.55
const WAKE_PULL := 4.0
const WAKE_CARRY := 0.6
const WAKE_LEAD := 2.0
const WAKE_HALF_WIDTH := 1.8
const WAKE_FLARE := 0.22
const WAKE_INFLOW := 0.25
const BOW_PUSH := 0.35
const WAKE_UPWASH := 0.08
const WAKE_CHURN := 3.0
const VIGOR_FADE_SECONDS := 1.8
const VIGOR_MAX := 1.6
const BILLOW_WAVENUMBER := 0.85
const BILLOW_HEIGHT_WAVENUMBER := 0.57
const BILLOW_ROLL := BILLOW_HEIGHT_WAVENUMBER / BILLOW_WAVENUMBER
const BILLOW_CALM := 0.45
const BILLOW_GAIN := 2.6
const EDDY_WAVENUMBER := 2.2
const EDDY_SHEAR := 1.3
const EDDY_CALM := 0.2
const EDDY_GAIN := 1.8
const WAVE_SIZE := 4096
const WAVE_MASK := 4095
const WAVE_QUARTER := 1024
const WAVE_SCALE := float(WAVE_SIZE) / TAU
const DILUTION_EXPONENT := 0.8
const FLOOR_REFRESH_MASK := 3
const REACH_REFRESH_MASK := 31
const NOISE_RISE := 0.35
const VIEW_SLACK := 3.0


class SmokeSample:
	extends RefCounted
	var total: float = 0.0
	var oil: float = 0.0
	var burning_oil: float = 0.0
	var black_ice: float = 0.0
	var pitch: float = 0.0
	var steam: float = 0.0
	var dominant_kind: int = 0
	var dominant_strength: float = 0.0
	var pull_x: float = 0.0
	var pull_z: float = 0.0
	var by_comp: PackedFloat32Array = PackedFloat32Array()

	func _init() -> void:
		by_comp.resize(SmokeMixtures.COMP_COUNT)


var _fast: FastSmoke = FastSmoke.new()
static var mix_table_rev := 0

var count: int:
	get:
		return _fast.get_count()
var px: PackedFloat32Array:
	get:
		return _fast.get_px_array()
var py: PackedFloat32Array:
	get:
		return _fast.get_py_array()
var pz: PackedFloat32Array:
	get:
		return _fast.get_pz_array()
var kind: PackedByteArray:
	get:
		return _fast.get_kind_array()
var start_radius: PackedFloat32Array:
	get:
		return _fast.get_start_radius_array()
var density: PackedFloat32Array:
	get:
		return _fast.get_density_array()

var _look_colors := PackedColorArray()
var _look_glows := PackedFloat32Array()
var _look_secondary_colors := PackedColorArray()
var _look_secondary_mix := PackedFloat32Array()
var _look_color_mode := PackedByteArray()
var _kind_mask := PackedInt32Array()
var _kind_spark_interval := PackedFloat32Array()
var _kind_pull_force := PackedFloat32Array()
var _kind_turbulence := PackedFloat32Array()
var _kind_ambient_fx := PackedInt32Array()
var _kind_ambient_fx_rate := PackedFloat32Array()

# World-space cloud reaction queues drained by main.gd each step
var steam_flashes := PackedVector2Array()
var static_surges := PackedVector2Array()
var cloud_bolts := PackedVector2Array()

var _shadow_mesh: MultiMesh
var _sun: DirectionalLight3D
var _sun_shadows := true
var _can_shadow := _fast.has_method(&"set_dense_shadow_multimesh")
var _can_lod := _fast.has_method(&"set_dense_lod_multimesh")
var _dense_proxies: Array[MultiMesh] = []
var _prewarming := false
var _dense_mm: MultiMesh
var _dense_mmi: MultiMeshInstance3D
var _dense_mat: ShaderMaterial
var _dust_mm: MultiMesh
var _dust_mmi: MultiMeshInstance3D


func set_prewarm(active: bool, sim_x: float = 0.0, y: float = 0.0, sim_z: float = 0.0) -> void:
	sync_sun_shadows()
	var pos := Vector3(sim_x, y, -sim_z)
	_fast.set_prewarm(active, pos)
	_prewarming = active
	# FastSmoke toggles a flag for its next update. Hide the temporary
	# instances immediately if the title is paused before that update.
	if not active and count == 0 and _dense_mm != null:
		RenderingServer.multimesh_set_visible_instances(_dense_mm.get_rid(), 0)
		RenderingServer.multimesh_set_visible_instances(_dust_mm.get_rid(), 0)
		_dense_mmi.visible = false
		_dust_mmi.visible = false
	for mm in _dense_proxies:
		if mm == _shadow_mesh and not _sun_shadows:
			continue
		if active:
			mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), pos))
			mm.set_instance_color(0, Color.WHITE)
			mm.set_instance_custom_data(0, Color(0, 1, 0, 1))
		RenderingServer.multimesh_set_visible_instances(mm.get_rid(), 1 if active else 0)


func _init_kind_tables() -> void:
	_look_colors.resize(TOTAL_KINDS)
	_look_glows.resize(TOTAL_KINDS)
	_look_secondary_colors.resize(TOTAL_KINDS)
	_look_secondary_mix.resize(TOTAL_KINDS)
	_look_color_mode.resize(TOTAL_KINDS)
	_kind_mask.resize(TOTAL_KINDS)
	_kind_spark_interval.resize(TOTAL_KINDS)
	_kind_pull_force.resize(TOTAL_KINDS)
	_kind_turbulence.resize(TOTAL_KINDS)
	_kind_ambient_fx.resize(TOTAL_KINDS)
	_kind_ambient_fx_rate.resize(TOTAL_KINDS)
	_kind_turbulence.fill(1.0)
	_look_secondary_colors.fill(Color.WHITE)
	# 0 white, 10 scalding steam
	_look_colors[PUFF_WHITE] = Color(0.98, 0.97, 0.95)
	_look_colors[PUFF_STEAM] = Color(0.92, 0.98, 1.00)
	_look_glows[PUFF_STEAM] = 0.22
	# Slicks
	_look_colors[PUFF_OIL] = Color(0.04, 0.04, 0.06)
	_look_colors[PUFF_BURNING_OIL] = Color(1.00, 0.42, 0.08)
	_look_glows[PUFF_BURNING_OIL] = 0.95
	_look_colors[PUFF_BLACK_ICE] = Color(0.38, 0.76, 0.96)
	_look_glows[PUFF_BLACK_ICE] = 0.20
	_look_colors[PUFF_PITCH] = Color(0.24, 0.12, 0.06)
	# Visuals
	_look_colors[PUFF_DUST] = Color(0.98, 0.86, 0.70)
	_look_colors[PUFF_FIRE] = Color(1.00, 0.60, 0.18)
	_look_glows[PUFF_FIRE] = 0.95
	_look_colors[PUFF_SOOT] = Color(0.16, 0.14, 0.15)
	_look_colors[PUFF_SPARK] = Color(0.55, 0.88, 1.00)
	_look_glows[PUFF_SPARK] = 0.95
	_look_colors[PUFF_MIST] = Color(0.84, 0.96, 1.0)
	_look_glows[PUFF_MIST] = 0.14
	sync_mix_tables()


func sync_mix_tables() -> void:
	SmokeMixtures.ensure_init()
	if _look_colors.is_empty():
		_init_kind_tables()
		return
	for k in range(1, SMOKE_DAMAGE_KINDS):
		if k == PUFF_STEAM:
			continue
		_look_colors[k] = Color(0.98, 0.97, 0.95)
		_look_glows[k] = 0.0
		_look_secondary_colors[k] = Color.WHITE
		_look_secondary_mix[k] = 0.0
		_look_color_mode[k] = SmokeMixtures.COLOR_MODE_SOLID
		_kind_mask[k] = 0
		_kind_spark_interval[k] = 0.0
		_kind_pull_force[k] = 0.0
		_kind_turbulence[k] = 1.0
		_kind_ambient_fx[k] = SmokeMixtures.FX_NONE
		_kind_ambient_fx_rate[k] = 0.0
	for m in SmokeMixtures.all_mixes():
		var k := m.puff_kind
		_look_colors[k] = m.color
		_look_glows[k] = m.glow
		_look_secondary_colors[k] = m.secondary_color
		_look_secondary_mix[k] = m.secondary_mix
		_look_color_mode[k] = m.color_mode
		_kind_mask[k] = m.mask
		_kind_spark_interval[k] = m.spark_interval
		_kind_pull_force[k] = m.pull_force
		_kind_turbulence[k] = m.turbulence_mult
		_kind_ambient_fx[k] = m.ambient_fx
		_kind_ambient_fx_rate[k] = m.ambient_fx_rate
	_fast.set_kind_tables(
		_look_colors,
		_look_glows,
		_look_secondary_colors,
		_look_secondary_mix,
		_look_color_mode,
		_kind_mask,
		_kind_spark_interval,
		_kind_pull_force,
		_kind_turbulence,
		_kind_ambient_fx,
		_kind_ambient_fx_rate,
	)
	mix_table_rev += 1


func setup(fog_color: Color, fog_start: float, fog_end: float, sun_dir_godot: Vector3, sun: DirectionalLight3D = null) -> void:
	_sun = sun
	_init_kind_tables()

	var lump_shader: Shader = load("res://shaders/smoke_lump.gdshader")
	_dense_mat = ShaderMaterial.new()
	_dense_mat.shader = lump_shader
	var sunward := (-sun_dir_godot)
	sunward.y *= 0.75
	sunward = sunward.normalized()
	_dense_mat.set_shader_parameter("sun_dir", sunward)
	_dense_mat.set_shader_parameter("fog_color", fog_color)
	_dense_mat.set_shader_parameter("fog_range", Vector2(fog_start, fog_end))

	_dense_mmi = _make_batch("SmokeClouds", _puff_mesh(12, 6), MAX_DENSE, _dense_mat)
	_dense_mm = _dense_mmi.multimesh
	_dense_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _can_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var dust_shader: Shader = load("res://shaders/smoke_dust.gdshader")
	var dust_mat := ShaderMaterial.new()
	dust_mat.shader = dust_shader
	dust_mat.set_shader_parameter("fog_color", fog_color)
	dust_mat.set_shader_parameter("fog_range", Vector2(fog_start, fog_end))

	var small_mesh := _puff_mesh(6, 4)
	_dust_mmi = _make_batch("SmokeDust", small_mesh, MAX_DUST, dust_mat)
	_dust_mm = _dust_mmi.multimesh
	_fast.setup(_dense_mm.get_rid(), _dust_mm.get_rid())

	# FastSmoke controls these visible instance counts independently of the
	# primary count. Both use the same animated deformation and drift uniform.
	if _can_shadow:
		var shadow := _make_batch("SmokeShadows", small_mesh, MAX_DENSE, _dense_mat)
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_fast.call(&"set_dense_shadow_multimesh", shadow.multimesh.get_rid())
		_shadow_mesh = shadow.multimesh
		_dense_proxies.append(_shadow_mesh)
		shadow.visible = true
	if _can_lod:
		var lod := _make_batch("SmokeSmall", _puff_mesh(8, 5), MAX_DENSE, _dense_mat)
		if not _can_shadow:
			lod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_fast.call(&"set_dense_lod_multimesh", lod.multimesh.get_rid(), 1.15)
		_dense_proxies.append(lod.multimesh)
		lod.visible = true


# SphereMesh submits a collapsed triangle per segment at each pole. Drop
# those once at setup, keeping exactly 2 * segments * rings faces per puff.
static func _puff_mesh(segments: int, rings: int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = segments
	sphere.rings = rings
	var arrays := sphere.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		if (b - a).cross(c - a).length_squared() > 1e-10:
			faces.append(indices[i])
			faces.append(indices[i + 1])
			faces.append(indices[i + 2])
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _make_batch(label: String, mesh: Mesh, capacity: int, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	mm.custom_aabb = SimMath.HUGE_AABB
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


static func _is_slick(k: int) -> bool:
	return k >= PUFF_OIL and k <= PUFF_PITCH


func clear() -> void:
	reset()


func reset() -> void:
	if _prewarming:
		set_prewarm(false)
	_fast.clear() # Also resets both optional native batches.
	steam_flashes.clear()
	static_surges.clear()
	cloud_bolts.clear()
	if _dense_mmi != null:
		_dense_mmi.visible = false
	if _dust_mmi != null:
		_dust_mmi.visible = false


static func puff_height(r: float) -> float:
	return r / (1.0 + r / SQUASH_RADIUS)


func emit(
	p_kind: int,
	x: float,
	y: float,
	z: float,
	p_vx: float,
	p_vy: float,
	p_vz: float,
	p_radius: float,
	p_growth: float,
	p_life: float,
	p_density: float,
	p_heat: float,
) -> void:
	_fast.emit(p_kind, x, y, z, p_vx, p_vy, p_vz, p_radius, p_growth, p_life, p_density, p_heat)


func emit_fireball_puffs(x: float, y: float, z: float, radius: float) -> void:
	_fast.emit_fireball_puffs(x, y, z, radius)


func emit_kill_puffs(x: float, y: float, z: float, vx: float, vz: float, radius: float, puff_count: int) -> void:
	_fast.emit_kill_puffs(x, y, z, vx, vz, radius, puff_count)


func _sync_reactions() -> void:
	if not _fast.has_reactions():
		return
	var sf := _fast.drain_steam_flashes()
	if not sf.is_empty():
		steam_flashes.append_array(sf)
	var ss := _fast.drain_static_surges()
	if not ss.is_empty():
		static_surges.append_array(ss)
	var dl := _fast.drain_dry_lightning_bolts()
	if not dl.is_empty():
		cloud_bolts.append_array(dl)


func sync_sun_shadows() -> void:
	if _shadow_mesh == null or _sun == null:
		return
	var enabled := _sun.shadow_enabled and _sun.shadow_opacity > WorldLook.SHADOW_CUTOFF and _sun.is_visible_in_tree()
	if _sun_shadows == enabled:
		return
	_sun_shadows = enabled
	# Detaching clears the old RID once. Without a proxy older builds use
	# the regular dense meshes, which the renderer culls with the light.
	_fast.call(&"set_dense_shadow_multimesh", _shadow_mesh.get_rid() if enabled else RID())


func update_smoke(
	dt: float,
	t: float,
	car_x: float,
	car_z: float,
	car_vx: float,
	car_vz: float,
	car_fx: float,
	car_fz: float,
	fan_power: float,
	fan_range: float,
) -> void:
	# Both the game and the smoke creator drive this system.
	sync_sun_shadows()
	_fast.set_view(
		SimMath.view_active,
		SimMath.view_cx,
		SimMath.view_cz,
		SimMath.view_ux,
		SimMath.view_uz,
		SimMath.view_half_u,
		SimMath.view_half_v,
	)
	var counts := _fast.update_smoke(dt, t, car_x, car_z, car_vx, car_vz, car_fx, car_fz, fan_power, fan_range)
	_sync_reactions()
	_dense_mat.set_shader_parameter("drift", _fast.get_drift())
	if _prewarming:
		# The native update resets empty proxy counts on each title frame.
		for mm in _dense_proxies:
			if mm == _shadow_mesh and not _sun_shadows:
				continue
			RenderingServer.multimesh_set_visible_instances(mm.get_rid(), 1)
	_dense_mmi.visible = counts.x > 0
	_dust_mmi.visible = counts.y > 0


func sample(x: float, z: float, out: SmokeSample, stir_vx: float, stir_vz: float, stir_gain: float) -> SmokeSample:
	var r := _fast.sample_to_packed(x, z, stir_vx, stir_vz, stir_gain)
	out.total = r[0]
	out.oil = r[1]
	out.burning_oil = r[2]
	out.black_ice = r[3]
	out.pitch = r[4]
	out.steam = r[5]
	out.dominant_kind = int(r[6])
	out.dominant_strength = r[7]
	out.pull_x = r[8]
	out.pull_z = r[9]
	var by_comp := out.by_comp
	for c in SmokeMixtures.COMP_COUNT:
		by_comp[c] = r[10 + c]
	return out


func sample_density(x: float, z: float) -> float:
	return _fast.sample_density(x, z)


func ignite_oil_at(x: float, z: float, reach_pad: float) -> int:
	return trigger_heat_at(x, z, reach_pad, false)


# Fire at a point: lights oil slicks and, with allow_steam, flashes frost smoke
# into steam. Returns how many slicks it lit.
func trigger_heat_at(x: float, z: float, reach_pad: float, allow_steam: bool) -> int:
	var ignited := _fast.trigger_heat_at(x, z, reach_pad, false, allow_steam, true)
	_sync_reactions()
	return ignited


# Lightning at a point: with allow_conduit it surges on through shock smoke,
# with allow_spark_oil it lights oil slicks. Returns how many slicks it lit.
func trigger_arc_at(x: float, z: float, reach_pad: float, allow_conduit: bool, allow_spark_oil: bool) -> int:
	return _fast.trigger_arc_at(x, z, reach_pad, allow_conduit, allow_spark_oil)


func find_nearest_oil(x: float, z: float, max_range: float) -> Vector3:
	return _fast.find_nearest_oil(x, z, max_range)


func obscuration_along_ray(x0: float, z0: float, x1: float, z1: float) -> float:
	return _fast.obscuration_along_ray(x0, z0, x1, z1)


func shockwave(x: float, z: float, reach: float, spd: float) -> void:
	_fast.shockwave(x, z, reach, spd)
