class_name SmokeSystem
extends Node3D

# Direct port of src/smoke.ts puff simulation + GPU cel-shaded clustered lump
# MultiMesh renderer tuned for 60-120 FPS on iOS Metal.

const PUFF_WHITE := 0
const PUFF_ASH := 1
const PUFF_EMBER := 2
const PUFF_TOXIC := 3
const PUFF_VAPOR := 4
const PUFF_STATIC := 5
const PUFF_COOLANT := 6
const PUFF_FERRO := 7
const PUFF_BRIMSTONE := 8
const PUFF_RESIN := 9
const PUFF_STEAM := 10
const PUFF_MIX_START := 11 # 11..62: 52 unique 2- and 3-compound amalgamations (SmokeMixtures)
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

const REACT_NONE := 0
const REACT_VAPOR_POP := 1
const REACT_STATIC_SURGE := 2
const REACT_SURGE_COOLDOWN := 3

const VAPOR_SPREAD_DELAY := 0.035
const VAPOR_SPREAD_REACH := 2.4
const STATIC_SPREAD_DELAY := 0.025
const STATIC_SPREAD_REACH := 2.6
const STATIC_SURGE_COOLDOWN := 0.55
const DRY_LIGHTNING_INTERVAL := 0.45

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
# Added to a puff's radius and height when deciding whether it (or the shadow
# it throws) can reach the screen.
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


var count := 0
var px := PackedFloat32Array()
var py := PackedFloat32Array()
var pz := PackedFloat32Array()
var vx := PackedFloat32Array()
var vy := PackedFloat32Array()
var vz := PackedFloat32Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var start_radius := PackedFloat32Array()
var growth := PackedFloat32Array()
var radius := PackedFloat32Array()
var density := PackedFloat32Array()
var strength := PackedFloat32Array()
var heat := PackedFloat32Array()
var vigor := PackedFloat32Array()
var floor_y := PackedFloat32Array()
var seed_arr := PackedFloat32Array()
var kind := PackedByteArray()
var _phase := PackedByteArray() # 0 or 1: which frames a puff runs its full update on
var _flow_x := PackedFloat32Array()
var _flow_y := PackedFloat32Array()
var _flow_z := PackedFloat32Array()
var _burn_age := PackedFloat32Array()
var _burn_spread := PackedByteArray()
var _burn_fx := PackedFloat32Array()
var _react_kind := PackedByteArray()
var _react_age := PackedFloat32Array()
var _slope_pitch := PackedFloat32Array()
var _slope_roll := PackedFloat32Array()

# World-space cloud reaction queues drained by main.gd each step
var vapor_blasts := PackedVector2Array()
var steam_flashes := PackedVector2Array()
var static_surges := PackedVector2Array()
var dry_lightning_bolts := PackedVector2Array()

var _mix_dry_lightning := false
var _mix_black_ice := false
var _mix_blister_cloud := false
var _mix_pitch_pit := false
var _dry_lightning_cd := 0.0
var _ambient_fx_cd := 0.0
var _oil_drop_cd := 0.0

var _wave := PackedFloat32Array()
var _grid_head := PackedInt32Array()
var _grid_next := PackedInt32Array()
var _grid_origin_x := 0
var _grid_origin_z := 0
# Upper bound on the radius any puff in the grid can have. A puff only reaches
# a point inside its radius, so sample() looks no further out than this. Raised
# as puffs are emitted and re-tightened every REACH_REFRESH_MASK + 1 frames.
var _grid_reach := 0.0
var _frame := 0
var _drift := Vector3.ZERO

var _dense_mm: MultiMesh
var _dense_mmi: MultiMeshInstance3D
var _dense_mat: ShaderMaterial
var _dust_mm: MultiMesh
var _dust_mmi: MultiMeshInstance3D
var _prewarm_active := false
var _prewarm_pos := Vector3.ZERO


func set_prewarm(active: bool, sim_x: float = 0.0, y: float = 0.0, sim_z: float = 0.0) -> void:
	_prewarm_active = active
	_prewarm_pos = Vector3(sim_x, y, -sim_z)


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
	# Clear deleted slots too, since puffs already in flight can still use them.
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
	# 1..9 base compounds, 11..62 amalgamated mixtures and 63..159 custom mixes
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


func setup(fog_color: Color, fog_start: float, fog_end: float, sun_dir_godot: Vector3) -> void:
	_init_kind_tables()
	px.resize(MAX_PUFFS)
	py.resize(MAX_PUFFS)
	pz.resize(MAX_PUFFS)
	vx.resize(MAX_PUFFS)
	vy.resize(MAX_PUFFS)
	vz.resize(MAX_PUFFS)
	age.resize(MAX_PUFFS)
	life.resize(MAX_PUFFS)
	start_radius.resize(MAX_PUFFS)
	growth.resize(MAX_PUFFS)
	radius.resize(MAX_PUFFS)
	density.resize(MAX_PUFFS)
	strength.resize(MAX_PUFFS)
	heat.resize(MAX_PUFFS)
	vigor.resize(MAX_PUFFS)
	floor_y.resize(MAX_PUFFS)
	seed_arr.resize(MAX_PUFFS)
	kind.resize(MAX_PUFFS)
	_phase.resize(MAX_PUFFS)
	_flow_x.resize(MAX_PUFFS)
	_flow_y.resize(MAX_PUFFS)
	_flow_z.resize(MAX_PUFFS)
	_burn_age.resize(MAX_PUFFS)
	_burn_spread.resize(MAX_PUFFS)
	_burn_fx.resize(MAX_PUFFS)
	_react_kind.resize(MAX_PUFFS)
	_react_age.resize(MAX_PUFFS)
	_slope_pitch.resize(MAX_PUFFS)
	_slope_roll.resize(MAX_PUFFS)

	_grid_head.resize(GRID_SPAN * GRID_SPAN)
	_grid_next.resize(MAX_PUFFS)

	_wave.resize(WAVE_SIZE)
	for i in WAVE_SIZE:
		_wave[i] = sin((float(i) / float(WAVE_SIZE)) * TAU)

	# Dense cel-shaded clustered smoke sphere mesh
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6

	var lump_shader: Shader = load("res://shaders/smoke_lump.gdshader")
	_dense_mat = ShaderMaterial.new()
	_dense_mat.shader = lump_shader
	var sunward := (-sun_dir_godot)
	sunward.y *= 0.75
	sunward = sunward.normalized()
	_dense_mat.set_shader_parameter("sun_dir", sunward)
	_dense_mat.set_shader_parameter("fog_color", fog_color)
	_dense_mat.set_shader_parameter("fog_range", Vector2(fog_start, fog_end))

	_dense_mm = MultiMesh.new()
	_dense_mm.transform_format = MultiMesh.TRANSFORM_3D
	_dense_mm.use_colors = true
	_dense_mm.use_custom_data = true
	_dense_mm.mesh = sphere
	_dense_mm.instance_count = MAX_DENSE
	_dense_mm.visible_instance_count = 0
	_dense_mm.custom_aabb = SimMath.HUGE_AABB

	_dense_mmi = MultiMeshInstance3D.new()
	_dense_mmi.name = "SmokeClouds"
	_dense_mmi.multimesh = _dense_mm
	_dense_mmi.material_override = _dense_mat
	_dense_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_dense_mmi.visible = false
	add_child(_dense_mmi)

	# Translucent ground dust puffs
	var dust_sphere := SphereMesh.new()
	dust_sphere.radius = 1.0
	dust_sphere.height = 2.0
	dust_sphere.radial_segments = 8
	dust_sphere.rings = 4

	var dust_shader: Shader = load("res://shaders/smoke_dust.gdshader")
	var dust_mat := ShaderMaterial.new()
	dust_mat.shader = dust_shader
	dust_mat.set_shader_parameter("fog_color", fog_color)
	dust_mat.set_shader_parameter("fog_range", Vector2(fog_start, fog_end))

	_dust_mm = MultiMesh.new()
	_dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	_dust_mm.use_colors = true
	_dust_mm.use_custom_data = true
	_dust_mm.mesh = dust_sphere
	_dust_mm.instance_count = MAX_DUST
	_dust_mm.visible_instance_count = 0
	_dust_mm.custom_aabb = SimMath.HUGE_AABB

	_dust_mmi = MultiMeshInstance3D.new()
	_dust_mmi.name = "SmokeDust"
	_dust_mmi.multimesh = _dust_mm
	_dust_mmi.material_override = dust_mat
	_dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_mmi.visible = false
	add_child(_dust_mmi)


func set_mix_flags(dry_lightning: bool, black_ice: bool, blister_cloud: bool, pitch_pit: bool) -> void:
	_mix_dry_lightning = dry_lightning
	_mix_black_ice = black_ice
	_mix_blister_cloud = blister_cloud
	_mix_pitch_pit = pitch_pit


static func _is_slick(k: int) -> bool:
	return k >= PUFF_OIL and k <= PUFF_PITCH


func clear() -> void:
	count = 0
	_grid_reach = 0.0
	_dry_lightning_cd = 0.0
	_ambient_fx_cd = 0.0
	_oil_drop_cd = 0.0
	vapor_blasts.clear()
	steam_flashes.clear()
	static_surges.clear()
	dry_lightning_bolts.clear()
	# A stale grid would chain through recycled puff slots, and sample() can
	# run before the next update() rebuilds it.
	_grid_head.fill(-1)
	if _dense_mmi != null:
		_dense_mm.visible_instance_count = 0
		_dense_mmi.visible = false
	if _dust_mmi != null:
		_dust_mm.visible_instance_count = 0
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
	var i := count
	if i >= MAX_PUFFS:
		i = randi() % MAX_PUFFS
	else:
		count += 1
	kind[i] = p_kind
	px[i] = x
	py[i] = y
	pz[i] = z
	vx[i] = p_vx
	vy[i] = p_vy
	vz[i] = p_vz
	age[i] = 0.0
	life[i] = p_life
	start_radius[i] = p_radius
	radius[i] = p_radius
	growth[i] = p_growth
	density[i] = p_density
	strength[i] = 0.0
	var r1 := randf()
	heat[i] = p_heat * (LOFT_MIN + LOFT_SPREAD * r1 * r1)
	vigor[i] = minf(VIGOR_MAX, 0.35 + sqrt(p_vx * p_vx + p_vy * p_vy + p_vz * p_vz) * 0.12)
	floor_y[i] = DesertTerrain.ground_height(x, z)
	seed_arr[i] = randf()
	_phase[i] = int(seed_arr[i] * 4096.0) & 1
	_burn_age[i] = 0.0
	_burn_spread[i] = 0
	_burn_fx[i] = randf() * OIL_FLAME_INTERVAL
	_react_kind[i] = REACT_NONE
	_react_age[i] = 0.0
	if _is_slick(p_kind):
		_refresh_oil_slope(i, x, z)
	else:
		_slope_pitch[i] = 0.0
		_slope_roll[i] = 0.0
	if p_kind < DAMAGING_KINDS:
		var max_r := OIL_MAX_RADIUS if _is_slick(p_kind) else MAX_RADIUS
		_grid_reach = maxf(_grid_reach, minf(max_r, p_radius + maxf(0.0, p_growth) * sqrt(p_life)))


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
	_frame += 1
	var prevailing_angle := t * 0.05
	var prevailing_x := cos(prevailing_angle) * 1.1
	var prevailing_z := sin(prevailing_angle) * 1.1
	_drift.x += prevailing_x * dt
	_drift.y += NOISE_RISE * dt
	_drift.z -= prevailing_z * dt

	var heat_keep := exp(-dt / HEAT_FADE_SECONDS)
	var vigor_keep := exp(-dt / VIGOR_FADE_SECONDS)

	var car_speed := sqrt(car_vx * car_vx + car_vz * car_vz)
	var moving := car_speed > 0.5
	var travel_x := car_vx / car_speed if moving else car_fx
	var travel_z := car_vz / car_speed if moving else car_fz
	var wake_gate := clampf(car_speed / 6.0, 0.0, 1.0)
	var wake_length := minf(12.0, 2.5 + car_speed * 0.4)
	var wake_reach := wake_length + WAKE_LEAD
	var wake_reach_sq := wake_reach * wake_reach if wake_gate > 0.0 else 0.0
	var fan_reach_sq := fan_range * fan_range if fan_power > 0.0 else 0.0
	var near_sq := maxf(wake_reach_sq, fan_reach_sq)

	var wind_p1_x := t * 0.25
	var wind_p1_z := -t * 0.21
	var wind_p2_x := -t * 0.6
	var wind_p2_z := t * 0.5
	var billow_px := t * 0.9
	var billow_pz := -t * 0.7
	var eddy_px := -t * 1.9
	var eddy_pz := t * 1.6

	var dense_count := 0
	var dust_count := 0
	var cull := SimMath.view_active
	var view_cx := SimMath.view_cx
	var view_cz := SimMath.view_cz
	var view_ux := SimMath.view_ux
	var view_uz := SimMath.view_uz
	var view_half_u := SimMath.view_half_u
	var view_half_v := SimMath.view_half_v

	var i := count - 1
	while i >= 0:
		var a := age[i] + dt
		var lf := life[i]
		if a >= lf:
			_remove_at(i)
			i -= 1
			continue
		age[i] = a
		var x := px[i]
		var z := pz[i]
		var fl := floor_y[i]
		var k := kind[i]
		var is_oil := _is_slick(k)
		var h := py[i] - fl
		var rad := minf(OIL_MAX_RADIUS, start_radius[i] + growth[i] * minf(sqrt(a), OIL_GROWTH_TIME_CAP)) if is_oil else minf(MAX_RADIUS, start_radius[i] + growth[i] * sqrt(a))
		var vig := vigor[i] * vigor_keep
		var warmth := heat[i] * heat_keep
		heat[i] = warmth

		# Dust, fire and soot are only ever looked at: nothing samples them. Off
		# screen they coast on their current velocity and skip the flow field,
		# wake and drawing, picking the full model back up once in view.
		var visual := k >= DAMAGING_KINDS
		if cull and visual:
			var reach := rad + h + VIEW_SLACK
			var vdx := x - view_cx
			var vdz := z - view_cz
			if absf(vdx * view_ux + vdz * view_uz) > view_half_u + reach or absf(vdx * view_uz - vdz * view_ux) > view_half_v + reach:
				vigor[i] = vig
				radius[i] = rad
				px[i] = x + vx[i] * dt
				pz[i] = z + vz[i] * dt
				py[i] = minf(py[i] + vy[i] * dt, fl + CEILING_HEIGHT)
				i -= 1
				continue

		var y: float
		var ph := rad / (1.0 + rad / SQUASH_RADIUS)
		var oil_settle := 0.0
		if is_oil:
			var st := clampf(a / OIL_SETTLE_SECONDS, 0.0, 1.0)
			oil_settle = st * st * (3.0 - 2.0 * st)
			if oil_settle < 0.999:
				var pvx := vx[i]
				var pvy := vy[i]
				var pvz := vz[i]
				var oil_drag := exp(-OIL_AIR_DRAG * dt)
				pvx *= oil_drag
				pvz *= oil_drag
				pvy = lerpf(pvy, OIL_SINK_SPEED, 1.0 - exp(-12.0 * dt))
				x += pvx * dt
				z += pvz * dt
				fl = DesertTerrain.ground_height(x, z)
				floor_y[i] = fl
				_refresh_oil_slope(i, x, z)
				y = py[i] + pvy * dt
				var oil_rest := fl + lerpf(0.22, 0.07, oil_settle)
				if y < oil_rest:
					y = oil_rest
					if pvy < 0.0:
						pvy = 0.0
				vx[i] = pvx
				vy[i] = pvy
				vz[i] = pvz
			else:
				vx[i] = 0.0
				vy[i] = 0.0
				vz[i] = 0.0
				y = fl + 0.07
			vigor[i] = 0.0
		else:
			# Each puff does its full update on alternate frames (fresh puffs on
			# every frame). Puffs that enemies can breathe keep their forces at the
			# full rate and only reuse the flow field, the costliest part, from the
			# frame before. Visual puffs apply a double step of forces on their full
			# frames and simply move on their velocity in between.
			var full := ((_phase[i] + _frame) & 1) == 0 or a <= dt * 2.0
			var fdt := dt
			if visual and not full:
				x += vx[i] * dt
				z += vz[i] * dt
				y = py[i] + vy[i] * dt
				var rest_c := fl + ph * GROUND_HUG
				if y < rest_c:
					y = rest_c
					if vy[i] < 0.0:
						vy[i] = 0.0
				vigor[i] = vig
			else:
				if visual and a > dt * 2.0:
					fdt = dt * 2.0
				var flow_x: float
				var flow_y: float
				var flow_z: float
				var dx := x - car_x
				var dz := z - car_z
				var dist_sq := dx * dx + dz * dz
				if full:
					var a1 := int((x * 0.07 + wind_p1_x) * WAVE_SCALE)
					var b1 := int((z * 0.07 + wind_p1_z) * WAVE_SCALE)
					var a2 := int((x * 0.23 + wind_p2_x) * WAVE_SCALE)
					var b2 := int((z * 0.23 + wind_p2_z) * WAVE_SCALE)
					flow_x = prevailing_x - _wave[a1 & WAVE_MASK] * _wave[b1 & WAVE_MASK] - 0.8 * _wave[a2 & WAVE_MASK] * _wave[b2 & WAVE_MASK]
					flow_z = prevailing_z - _wave[(a1 + WAVE_QUARTER) & WAVE_MASK] * _wave[(b1 + WAVE_QUARTER) & WAVE_MASK] - 0.8 * _wave[(a2 + WAVE_QUARTER) & WAVE_MASK] * _wave[(b2 + WAVE_QUARTER) & WAVE_MASK]

					var a3 := int((x * BILLOW_WAVENUMBER + billow_px) * WAVE_SCALE)
					var b3 := int((z * BILLOW_WAVENUMBER + billow_pz) * WAVE_SCALE)
					var c3 := int(h * BILLOW_HEIGHT_WAVENUMBER * WAVE_SCALE)
					var sin_a := _wave[a3 & WAVE_MASK]
					var cos_a := _wave[(a3 + WAVE_QUARTER) & WAVE_MASK]
					var sin_b := _wave[b3 & WAVE_MASK]
					var cos_b := _wave[(b3 + WAVE_QUARTER) & WAVE_MASK]
					var sin_c := _wave[c3 & WAVE_MASK]
					var cos_c := _wave[(c3 + WAVE_QUARTER) & WAVE_MASK]
					var turbulence := _kind_turbulence[k]
					var billow := (BILLOW_CALM + BILLOW_GAIN * vig) * turbulence
					flow_x += billow * (BILLOW_ROLL * cos_a * cos_c - sin_a * sin_b)
					flow_z += billow * (BILLOW_ROLL * sin_b * cos_c - cos_a * cos_b)
					flow_y = COOL_RISE_SPEED + HOT_RISE_SPEED * warmth + billow * (sin_a - cos_b) * sin_c

					var a4 := int((x * EDDY_WAVENUMBER + h * EDDY_SHEAR + eddy_px) * WAVE_SCALE)
					var b4 := int((z * EDDY_WAVENUMBER + eddy_pz) * WAVE_SCALE)
					var eddy := (EDDY_CALM + EDDY_GAIN * vig) / (1.0 + 0.35 * rad) * turbulence
					flow_x -= eddy * _wave[a4 & WAVE_MASK] * _wave[b4 & WAVE_MASK]
					flow_z -= eddy * _wave[(a4 + WAVE_QUARTER) & WAVE_MASK] * _wave[(b4 + WAVE_QUARTER) & WAVE_MASK]
					if (_kind_ambient_fx[k] & SmokeMixtures.FX_VORTEX_SWIRL) != 0 and _kind_ambient_fx_rate[k] > 0.01:
						var rate := _kind_ambient_fx_rate[k]
						var phase := int((t * rate * 2.0 + seed_arr[i] * TAU + h * 0.4) * WAVE_SCALE)
						var swirl := minf(rate, 2.0)
						flow_x += swirl * _wave[(phase + WAVE_QUARTER) & WAVE_MASK]
						flow_z += swirl * _wave[phase & WAVE_MASK]
						if dist_sq < 100.0:
							var local_swirl := 0.2 * swirl * (1.0 - dist_sq * 0.01)
							flow_x -= dz * local_swirl
							flow_z += dx * local_swirl
					_flow_x[i] = flow_x
					_flow_y[i] = flow_y
					_flow_z[i] = flow_z
				else:
					flow_x = _flow_x[i]
					flow_y = _flow_y[i]
					flow_z = _flow_z[i]

				var pvx := vx[i]
				var pvy := vy[i]
				var pvz := vz[i]
				var slip_x := flow_x - pvx
				var slip_y := flow_y - pvy
				var slip_z := flow_z - pvz
				var drag_step := (AIR_DRAG + JET_DRAG * sqrt(slip_x * slip_x + slip_y * slip_y + slip_z * slip_z)) * fdt
				var follow := drag_step / (1.0 + drag_step)
				pvx += slip_x * follow
				pvy += slip_y * follow
				pvz += slip_z * follow

				if dist_sq < near_sq:
					if dist_sq < wake_reach_sq:
						var behind := -(dx * travel_x + dz * travel_z)
						var across := dx * travel_z - dz * travel_x
						var half_w := WAKE_HALF_WIDTH + (behind * WAKE_FLARE if behind > 0.0 else 0.0)
						var offset := across / half_w
						var core := 1.0 - offset * offset
						var taper := (1.0 + behind / WAKE_LEAD) if behind < 0.0 else (1.0 - behind / wake_length)
						if core > 0.0 and taper > 0.0:
							var hold := wake_gate * core * taper
							var pull := minf(1.0, hold * WAKE_PULL * fdt)
							var side_coef := 0.0
							if behind < 0.0:
								side_coef = BOW_PUSH * (1.0 if across >= 0.0 else -1.0)
							elif behind > 1.0:
								side_coef = -WAKE_INFLOW * offset
							var sideways := side_coef * car_speed * pull
							pvx += (car_vx * WAKE_CARRY - pvx) * pull + travel_z * sideways
							pvz += (car_vz * WAKE_CARRY - pvz) * pull - travel_x * sideways
							pvy += car_speed * WAKE_UPWASH * pull
							vig = minf(VIGOR_MAX, vig + hold * WAKE_CHURN * fdt)
					if dist_sq < fan_reach_sq and dist_sq > 0.01:
						var dist := sqrt(dist_sq)
						var behind := clampf(0.3 - (dx * car_fx + dz * car_fz) / dist, 0.0, 1.0)
						var push := fan_power * (1.0 - dist / fan_range) * (0.4 + 0.6 * behind) * fdt
						pvx += (dx / dist) * push
						pvz += (dz / dist) * push

				x += pvx * dt
				z += pvz * dt
				if ((i + (_frame >> 1 if visual else _frame)) & (1 if visual else FLOOR_REFRESH_MASK)) == 0:
					fl = DesertTerrain.ground_height(x, z)
					floor_y[i] = fl
				y = py[i] + pvy * dt
				var ceiling := fl + CEILING_HEIGHT
				if y > ceiling:
					pvy -= (y - ceiling) * 3.0 * fdt
				var rest := fl + ph * GROUND_HUG
				if y < rest:
					y = rest
					if pvy < 0.0:
						pvy = 0.0
				vx[i] = pvx
				vy[i] = pvy
				vz[i] = pvz
				vigor[i] = vig

		var life_frac := a / lf
		var fade_in := clampf(a / 0.12, 0.0, 1.0)
		var fade_start := 0.74 if is_oil else 0.5
		var f_t := clampf((life_frac - fade_start) / (1.0 - fade_start), 0.0, 1.0)
		var fade_out := 1.0 - f_t * f_t * (3.0 - 2.0 * f_t)
		var dilution := pow(start_radius[i] / rad, 0.35 if is_oil else DILUTION_EXPONENT)
		var str_val := density[i] * dilution * fade_in * fade_out

		strength[i] = str_val
		radius[i] = rad
		px[i] = x
		py[i] = y
		pz[i] = z

		# Push visual instance to dense cel-shaded clouds or translucent dust,
		# unless neither the puff nor its shadow can reach the screen.
		if cull:
			var reach := rad + (y - fl) + VIEW_SLACK
			var vdx := x - view_cx
			var vdz := z - view_cz
			if absf(vdx * view_ux + vdz * view_uz) > view_half_u + reach or absf(vdx * view_uz - vdz * view_ux) > view_half_v + reach:
				i -= 1
				continue
		if k == PUFF_DUST:
			if dust_count < MAX_DUST and str_val > 0.02:
				var rx := rad * 0.85
				var ry := ph * 0.65
				var xform := Transform3D(Basis.from_scale(Vector3(rx, ry, rx)), Vector3(x, y, -z))
				_dust_mm.set_instance_transform(dust_count, xform)
				_dust_mm.set_instance_color(dust_count, _look_colors[k])
				_dust_mm.set_instance_custom_data(dust_count, Color(minf(0.42, str_val * 0.9), 0.0, 0.0, 1.0))
				dust_count += 1
		else:
			if dense_count < MAX_DENSE and str_val > 0.015:
				# Iso-surface style radius shrink on fade-in and fade-out
				var vis := clampf(str_val * 2.4, 0.0, 1.0)
				var s_vis := sqrt(vis)
				var yaw := seed_arr[i] * TAU
				var c_y := cos(yaw)
				var s_y := sin(yaw)
				if is_oil:
					var rx := rad * lerpf(0.72, 1.12, oil_settle) * s_vis
					var ry := lerpf(0.28, OIL_SLICK_HEIGHT, oil_settle) * s_vis
					var disc := Basis(Vector3(c_y * rx, 0.0, s_y * rx), Vector3(0.0, ry, 0.0), Vector3(-s_y * rx, 0.0, c_y * rx))
					var slope_b := Basis.from_euler(Vector3(-_slope_pitch[i] * oil_settle, 0.0, _slope_roll[i] * oil_settle), EULER_ORDER_YXZ)
					_dense_mm.set_instance_transform(dense_count, Transform3D(slope_b * disc, Vector3(x, y, -z)))
					_dense_mm.set_instance_color(dense_count, _look_colors[k])
					var glow_v: float = _look_glows[k] * (1.0 - life_frac * 0.25) if (k == PUFF_BURNING_OIL or k == PUFF_BLACK_ICE) else 0.0
					# INSTANCE_CUSTOM.a encodes (1.0 - slick_factor): < 1.0 signals dark glossy oil / burning oil in smoke_lump.gdshader
					var slick_code := 1.0 - (0.76 + 0.23 * oil_settle)
					_dense_mm.set_instance_custom_data(dense_count, Color(glow_v, life_frac, seed_arr[i], slick_code))
				else:
					var rx := rad * 0.92 * s_vis
					var ry := ph * 0.96 * s_vis
					var b := Basis(Vector3(c_y * rx, 0.0, s_y * rx), Vector3(0.0, ry, 0.0), Vector3(-s_y * rx, 0.0, c_y * rx))
					_dense_mm.set_instance_transform(dense_count, Transform3D(b, Vector3(x, y, -z)))
					var puff_col := _look_colors[k]
					if _look_secondary_mix[k] > 0.001:
						if _look_color_mode[k] == SmokeMixtures.COLOR_MODE_AGE_FADE:
							puff_col = puff_col.lerp(_look_secondary_colors[k], clampf(life_frac * _look_secondary_mix[k], 0.0, 1.0))
						elif _look_color_mode[k] == SmokeMixtures.COLOR_MODE_SWIRL:
							var sw := 0.5 + 0.5 * sin(seed_arr[i] * TAU * 3.0 + life_frac * 4.0)
							puff_col = puff_col.lerp(_look_secondary_colors[k], sw * _look_secondary_mix[k])
					_dense_mm.set_instance_color(dense_count, puff_col)
					var glow_v: float = _look_glows[k] * (1.0 - life_frac)
					_dense_mm.set_instance_custom_data(dense_count, Color(glow_v, life_frac, seed_arr[i], 1.0))
				dense_count += 1
		i -= 1

	if (_frame & REACH_REFRESH_MASK) == 0:
		_refresh_grid_reach()
	_rebuild_grid(car_x, car_z)
	_propagate_burning_oil(dt)
	_propagate_reactions(dt)

	if _prewarm_active:
		var tiny := Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), _prewarm_pos)
		if dense_count == 0:
			_dense_mm.set_instance_transform(0, tiny)
			_dense_mm.set_instance_color(0, _look_colors[PUFF_FIRE])
			_dense_mm.set_instance_custom_data(0, Color(0.0, 1.0, 0.0, 1.0))
			dense_count = 1
		if dust_count == 0:
			_dust_mm.set_instance_transform(0, tiny)
			_dust_mm.set_instance_color(0, Color(1.0, 1.0, 1.0, 0.0))
			dust_count = 1

	_dense_mat.set_shader_parameter("drift", _drift)
	_dense_mm.visible_instance_count = dense_count
	_dense_mmi.visible = dense_count > 0
	_dust_mm.visible_instance_count = dust_count
	_dust_mmi.visible = dust_count > 0


func sample(x: float, z: float, out: SmokeSample, stir_vx: float, stir_vz: float, stir_gain: float) -> SmokeSample:
	var by_comp := out.by_comp
	for c in SmokeMixtures.COMP_COUNT:
		by_comp[c] = 0.0
	var total := 0.0
	var oil := 0.0
	var burning_oil := 0.0
	var black_ice := 0.0
	var pitch := 0.0
	var steam := 0.0
	var dominant_kind := 0
	var dominant_strength := 0.0
	var pull_x := 0.0
	var pull_z := 0.0
	var pull_w := 0.0
	var reach := _grid_reach
	var min_x := maxi(0, int(floor((x - reach) / GRID_CELL)) - _grid_origin_x)
	var max_x := mini(GRID_SPAN - 1, int(floor((x + reach) / GRID_CELL)) - _grid_origin_x)
	var min_z := maxi(0, int(floor((z - reach) / GRID_CELL)) - _grid_origin_z)
	var max_z := mini(GRID_SPAN - 1, int(floor((z + reach) / GRID_CELL)) - _grid_origin_z)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var idx := _grid_head[row + gx]
			while idx >= 0:
				var dx := px[idx] - x
				var dz := pz[idx] - z
				var r := radius[idx]
				var dist_sq := dx * dx + dz * dz
				if dist_sq < r * r:
					var contribution := strength[idx] * (1.0 - dist_sq / (r * r))
					var k := kind[idx]
					if k < SMOKE_DAMAGE_KINDS:
						total += contribution
						var cm := _kind_mask[k]
						if cm != 0:
							for c in SmokeMixtures.COMP_COUNT:
								if (cm & (1 << c)) != 0:
									by_comp[c] += contribution
						if k == PUFF_STEAM:
							steam += contribution
						if contribution > dominant_strength and k != PUFF_WHITE:
							dominant_strength = contribution
							dominant_kind = k
						var pf := _kind_pull_force[k]
						if pf > 0.0 and dist_sq > 0.04:
							var inv_d := 1.0 / sqrt(dist_sq)
							var w := contribution * pf
							pull_x += dx * inv_d * w
							pull_z += dz * inv_d * w
							pull_w += contribution
						if stir_gain > 0.0:
							var dvx := stir_vx - vx[idx]
							var dvz := stir_vz - vz[idx]
							var churn := sqrt(dvx * dvx + dvz * dvz) * stir_gain
							vx[idx] += dvx * stir_gain
							vz[idx] += dvz * stir_gain
							vigor[idx] = minf(VIGOR_MAX, vigor[idx] + churn * 0.12)
					elif k == PUFF_OIL:
						oil += contribution
					elif k == PUFF_BURNING_OIL:
						burning_oil += contribution
					elif k == PUFF_BLACK_ICE:
						black_ice += contribution
					elif k == PUFF_PITCH:
						pitch += contribution
				idx = _grid_next[idx]
	out.total = total
	out.oil = oil
	out.burning_oil = burning_oil
	out.black_ice = black_ice
	out.pitch = pitch
	out.steam = steam
	out.dominant_kind = dominant_kind
	out.dominant_strength = dominant_strength
	if pull_w > 0.01:
		out.pull_x = pull_x / pull_w
		out.pull_z = pull_z / pull_w
	else:
		out.pull_x = 0.0
		out.pull_z = 0.0
	return out


func sample_density(x: float, z: float) -> float:
	var total := 0.0
	var reach := _grid_reach
	var min_x := maxi(0, int(floor((x - reach) / GRID_CELL)) - _grid_origin_x)
	var max_x := mini(GRID_SPAN - 1, int(floor((x + reach) / GRID_CELL)) - _grid_origin_x)
	var min_z := maxi(0, int(floor((z - reach) / GRID_CELL)) - _grid_origin_z)
	var max_z := mini(GRID_SPAN - 1, int(floor((z + reach) / GRID_CELL)) - _grid_origin_z)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var idx := _grid_head[row + gx]
			while idx >= 0:
				if kind[idx] < SMOKE_DAMAGE_KINDS:
					var dx := px[idx] - x
					var dz := pz[idx] - z
					var r := radius[idx]
					var dist_sq := dx * dx + dz * dz
					if dist_sq < r * r:
						total += strength[idx] * (1.0 - dist_sq / (r * r))
				idx = _grid_next[idx]
	return total


func ignite_oil_at(x: float, z: float, reach_pad: float) -> int:
	return trigger_heat_at(x, z, reach_pad, false, false)


func trigger_heat_at(x: float, z: float, reach_pad: float, allow_vapor: bool, allow_steam: bool, allow_oil: bool = true) -> int:
	var ignited := 0
	var search := _grid_reach + reach_pad
	var min_x := maxi(0, int(floor((x - search) / GRID_CELL)) - _grid_origin_x)
	var max_x := mini(GRID_SPAN - 1, int(floor((x + search) / GRID_CELL)) - _grid_origin_x)
	var min_z := maxi(0, int(floor((z - search) / GRID_CELL)) - _grid_origin_z)
	var max_z := mini(GRID_SPAN - 1, int(floor((z + search) / GRID_CELL)) - _grid_origin_z)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var idx := _grid_head[row + gx]
			while idx >= 0:
				var k := kind[idx]
				if allow_oil and (k == PUFF_OIL or k == PUFF_PITCH):
					var dx := px[idx] - x
					var dz := pz[idx] - z
					var r := radius[idx] + reach_pad
					if dx * dx + dz * dz <= r * r:
						_ignite_puff(idx, k == PUFF_PITCH)
						ignited += 1
				elif allow_vapor and (_kind_mask[k] & SmokeMixtures.BIT_VAPOR) != 0 and _react_kind[idx] == REACT_NONE:
					var dx := px[idx] - x
					var dz := pz[idx] - z
					var r := radius[idx] + reach_pad
					if dx * dx + dz * dz <= r * r:
						_react_kind[idx] = REACT_VAPOR_POP
						_react_age[idx] = 0.0
				elif allow_steam and (_kind_mask[k] & SmokeMixtures.BIT_COOLANT) != 0:
					var dx := px[idx] - x
					var dz := pz[idx] - z
					var r := radius[idx] + reach_pad
					if dx * dx + dz * dz <= r * r:
						_flash_to_steam(idx)
				idx = _grid_next[idx]
	return ignited


func trigger_arc_at(x: float, z: float, reach_pad: float, allow_conduit: bool, allow_spark_oil: bool) -> int:
	var oil_ignited := 0
	var search := _grid_reach + reach_pad
	var min_x := maxi(0, int(floor((x - search) / GRID_CELL)) - _grid_origin_x)
	var max_x := mini(GRID_SPAN - 1, int(floor((x + search) / GRID_CELL)) - _grid_origin_x)
	var min_z := maxi(0, int(floor((z - search) / GRID_CELL)) - _grid_origin_z)
	var max_z := mini(GRID_SPAN - 1, int(floor((z + search) / GRID_CELL)) - _grid_origin_z)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var idx := _grid_head[row + gx]
			while idx >= 0:
				var k := kind[idx]
				if allow_conduit and (_kind_mask[k] & SmokeMixtures.BIT_STATIC) != 0 and _react_kind[idx] == REACT_NONE:
					var dx := px[idx] - x
					var dz := pz[idx] - z
					var r := radius[idx] + reach_pad
					if dx * dx + dz * dz <= r * r:
						_react_kind[idx] = REACT_STATIC_SURGE
						_react_age[idx] = 0.0
				elif allow_spark_oil and (k == PUFF_OIL or k == PUFF_PITCH):
					var dx := px[idx] - x
					var dz := pz[idx] - z
					var r := radius[idx] + reach_pad
					if dx * dx + dz * dz <= r * r:
						_ignite_puff(idx, k == PUFF_PITCH)
						oil_ignited += 1
				idx = _grid_next[idx]
	return oil_ignited


func _append_spaced(arr: PackedVector2Array, x: float, z: float, min_dist: float) -> void:
	var min_sq := min_dist * min_dist
	for p in arr:
		var dx := p.x - x
		var dz := p.y - z
		if dx * dx + dz * dz < min_sq:
			return
	arr.append(Vector2(x, z))


func _flash_to_steam(idx: int) -> void:
	kind[idx] = PUFF_STEAM
	start_radius[idx] = minf(MAX_RADIUS * 0.75, radius[idx] * 1.45)
	growth[idx] = maxf(growth[idx], 2.2)
	density[idx] = minf(1.4, density[idx] * 1.35)
	life[idx] = maxf(life[idx], age[idx] + 3.4)
	vy[idx] = maxf(vy[idx], 2.6)
	_grid_reach = maxf(_grid_reach, minf(MAX_RADIUS, start_radius[idx] + growth[idx] * sqrt(life[idx])))
	_append_spaced(steam_flashes, px[idx], pz[idx], 3.2)


func find_nearest_oil(x: float, z: float, max_range: float) -> Vector3:
	var best_sq := max_range * max_range
	var best_x := 0.0
	var best_z := 0.0
	var found := false
	var search := max_range + _grid_reach
	var min_x := maxi(0, int(floor((x - search) / GRID_CELL)) - _grid_origin_x)
	var max_x := mini(GRID_SPAN - 1, int(floor((x + search) / GRID_CELL)) - _grid_origin_x)
	var min_z := maxi(0, int(floor((z - search) / GRID_CELL)) - _grid_origin_z)
	var max_z := mini(GRID_SPAN - 1, int(floor((z + search) / GRID_CELL)) - _grid_origin_z)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var idx := _grid_head[row + gx]
			while idx >= 0:
				if (kind[idx] == PUFF_OIL or kind[idx] == PUFF_PITCH) and strength[idx] > 0.12:
					var dx := px[idx] - x
					var dz := pz[idx] - z
					var d_sq := dx * dx + dz * dz
					if d_sq < best_sq:
						best_sq = d_sq
						best_x = px[idx]
						best_z = pz[idx]
						found = true
				idx = _grid_next[idx]
	if found:
		return Vector3(best_x, best_z, best_sq)
	return Vector3(0.0, 0.0, -1.0)


func _ignite_puff(idx: int, from_pitch: bool = false) -> void:
	kind[idx] = PUFF_BURNING_OIL
	_burn_age[idx] = 0.0
	_burn_spread[idx] = 0
	_burn_fx[idx] = randf_range(0.02, 0.12)
	var burn_mult := 1.35 if from_pitch else 1.0
	life[idx] = maxf(life[idx], age[idx] + OIL_BURN_LIFE * burn_mult * randf_range(0.88, 1.12))


func _propagate_burning_oil(dt: float) -> void:
	var n := count
	for i in n:
		if kind[i] != PUFF_BURNING_OIL:
			continue
		var ba := _burn_age[i] + dt
		_burn_age[i] = ba
		if _burn_spread[i] == 0 and ba >= OIL_SPREAD_DELAY:
			_burn_spread[i] = 1
			var x := px[i]
			var z := pz[i]
			var r_self := radius[i]
			var search := r_self + OIL_SPREAD_REACH + _grid_reach
			var min_x := maxi(0, int(floor((x - search) / GRID_CELL)) - _grid_origin_x)
			var max_x := mini(GRID_SPAN - 1, int(floor((x + search) / GRID_CELL)) - _grid_origin_x)
			var min_z := maxi(0, int(floor((z - search) / GRID_CELL)) - _grid_origin_z)
			var max_z := mini(GRID_SPAN - 1, int(floor((z + search) / GRID_CELL)) - _grid_origin_z)
			for gz in range(min_z, max_z + 1):
				var row := gz * GRID_SPAN
				for gx in range(min_x, max_x + 1):
					var j := _grid_head[row + gx]
					while j >= 0:
						if kind[j] == PUFF_OIL or kind[j] == PUFF_PITCH:
							var dx := px[j] - x
							var dz := pz[j] - z
							var bridge := r_self + radius[j] + OIL_SPREAD_REACH
							if dx * dx + dz * dz <= bridge * bridge:
								_ignite_puff(j, kind[j] == PUFF_PITCH)
						j = _grid_next[j]

		_burn_fx[i] -= dt
		if _burn_fx[i] <= 0.0:
			_burn_fx[i] = OIL_FLAME_INTERVAL * randf_range(0.75, 1.35)
			if count < MAX_PUFFS - OIL_FLAME_HEADROOM and SimMath.in_view(px[i], pz[i], radius[i] + 3.0):
				var fx_x := px[i] + SimMath.rand_signed(radius[i] * 0.45)
				var fx_z := pz[i] + SimMath.rand_signed(radius[i] * 0.45)
				var soot := randf() < 0.22
				emit(
					PUFF_SOOT if soot else PUFF_FIRE,
					fx_x,
					floor_y[i] + 0.35,
					fx_z,
					SimMath.rand_signed(1.2),
					randf_range(2.6, 5.2) if not soot else randf_range(3.2, 5.8),
					SimMath.rand_signed(1.2),
					randf_range(0.45, 0.85) if not soot else randf_range(0.5, 0.9),
					1.35 if not soot else 1.6,
					randf_range(0.32, 0.58) if not soot else randf_range(0.7, 1.25),
					0.85 if not soot else 0.6,
					2.4 if not soot else 1.6,
				)


func _emit_ambient_fx(i: int, flags: int, rate: float) -> void:
	var choices: Array[int] = []
	for flag: int in [SmokeMixtures.FX_CINDERS, SmokeMixtures.FX_SPARKS, SmokeMixtures.FX_SOOT,
			SmokeMixtures.FX_FROST_MIST, SmokeMixtures.FX_OIL_DROPLETS]:
		if flags & flag:
			choices.append(flag)
	if choices.is_empty():
		return
	var fx := choices[randi_range(0, choices.size() - 1)]
	if fx == SmokeMixtures.FX_OIL_DROPLETS and (_oil_drop_cd > 0.0 or py[i] - floor_y[i] >= 3.5):
		return
	var x := px[i] + SimMath.rand_signed(radius[i] * 0.55)
	var z := pz[i] + SimMath.rand_signed(radius[i] * 0.55)
	match fx:
		SmokeMixtures.FX_CINDERS:
			emit(PUFF_FIRE, x, py[i], z, SimMath.rand_signed(1.4), randf_range(3.5, 5.5),
				SimMath.rand_signed(1.4), 0.24, 0.42, 0.52, 0.9, 2.2)
		SmokeMixtures.FX_SPARKS:
			emit(PUFF_SPARK, x, py[i] + 0.3, z, SimMath.rand_signed(3.0), randf_range(2.5, 4.5),
				SimMath.rand_signed(3.0), 0.32, 0.85, 0.26, 1.0, 1.2)
		SmokeMixtures.FX_SOOT:
			emit(PUFF_SOOT, x, py[i], z, SimMath.rand_signed(1.2), randf_range(2.0, 3.8),
				SimMath.rand_signed(1.2), 0.48, 0.95, 1.15, 0.65, 1.4)
		SmokeMixtures.FX_FROST_MIST:
			emit(PUFF_MIST, x, floor_y[i] + 0.35, z, SimMath.rand_signed(1.6), 0.15,
				SimMath.rand_signed(1.6), 0.6, 1.15, 1.3, 0.55, 0.0)
		SmokeMixtures.FX_OIL_DROPLETS:
			_oil_drop_cd = maxf(0.25, 0.7 / rate)
			emit(PUFF_PITCH, x, py[i], z, SimMath.rand_signed(0.6), -4.0,
				SimMath.rand_signed(0.6), 0.65, 0.45, 2.6, 0.85, 0.0)


func _propagate_reactions(dt: float) -> void:
	_dry_lightning_cd = maxf(0.0, _dry_lightning_cd - dt)
	_ambient_fx_cd = maxf(0.0, _ambient_fx_cd - dt)
	_oil_drop_cd = maxf(0.0, _oil_drop_cd - dt)
	var n := count
	var phase_slice := _frame & 3
	for i in n:
		var rk := _react_kind[i]
		if rk == REACT_VAPOR_POP:
			var ra := _react_age[i] + dt
			_react_age[i] = ra
			if ra >= VAPOR_SPREAD_DELAY:
				var x := px[i]
				var z := pz[i]
				var r_self := radius[i]
				var search := r_self + VAPOR_SPREAD_REACH + _grid_reach
				var min_x := maxi(0, int(floor((x - search) / GRID_CELL)) - _grid_origin_x)
				var max_x := mini(GRID_SPAN - 1, int(floor((x + search) / GRID_CELL)) - _grid_origin_x)
				var min_z := maxi(0, int(floor((z - search) / GRID_CELL)) - _grid_origin_z)
				var max_z := mini(GRID_SPAN - 1, int(floor((z + search) / GRID_CELL)) - _grid_origin_z)
				for gz in range(min_z, max_z + 1):
					var row := gz * GRID_SPAN
					for gx in range(min_x, max_x + 1):
						var j := _grid_head[row + gx]
						while j >= 0:
							if (_kind_mask[kind[j]] & SmokeMixtures.BIT_VAPOR) != 0 and _react_kind[j] == REACT_NONE:
								var dx := px[j] - x
								var dz := pz[j] - z
								var bridge := r_self + radius[j] + VAPOR_SPREAD_REACH
								if dx * dx + dz * dz <= bridge * bridge:
									_react_kind[j] = REACT_VAPOR_POP
									_react_age[j] = 0.0
							j = _grid_next[j]
				_append_spaced(vapor_blasts, x, z, 2.8)
				if count < MAX_PUFFS - 60 and SimMath.in_view(x, z, r_self + 3.0):
					emit(
						PUFF_FIRE,
						x, py[i] + 0.3, z,
						SimMath.rand_signed(2.0), randf_range(3.0, 5.5), SimMath.rand_signed(2.0),
						maxf(0.8, r_self * 0.65), 2.2, 0.35, 1.0, 2.5,
					)
				_react_kind[i] = REACT_NONE
				age[i] = life[i]
		elif rk == REACT_STATIC_SURGE:
			var ra := _react_age[i] + dt
			_react_age[i] = ra
			if ra >= STATIC_SPREAD_DELAY:
				var x := px[i]
				var z := pz[i]
				var r_self := radius[i]
				var search := r_self + STATIC_SPREAD_REACH + _grid_reach
				var min_x := maxi(0, int(floor((x - search) / GRID_CELL)) - _grid_origin_x)
				var max_x := mini(GRID_SPAN - 1, int(floor((x + search) / GRID_CELL)) - _grid_origin_x)
				var min_z := maxi(0, int(floor((z - search) / GRID_CELL)) - _grid_origin_z)
				var max_z := mini(GRID_SPAN - 1, int(floor((z + search) / GRID_CELL)) - _grid_origin_z)
				for gz in range(min_z, max_z + 1):
					var row := gz * GRID_SPAN
					for gx in range(min_x, max_x + 1):
						var j := _grid_head[row + gx]
						while j >= 0:
							if (_kind_mask[kind[j]] & SmokeMixtures.BIT_STATIC) != 0 and _react_kind[j] == REACT_NONE:
								var dx := px[j] - x
								var dz := pz[j] - z
								var bridge := r_self + radius[j] + STATIC_SPREAD_REACH
								if dx * dx + dz * dz <= bridge * bridge:
									_react_kind[j] = REACT_STATIC_SURGE
									_react_age[j] = 0.0
							elif kind[j] == PUFF_OIL or kind[j] == PUFF_PITCH:
								var dx := px[j] - x
								var dz := pz[j] - z
								var bridge := r_self + radius[j] + 1.2
								if dx * dx + dz * dz <= bridge * bridge:
									_ignite_puff(j, kind[j] == PUFF_PITCH)
							j = _grid_next[j]
				_append_spaced(static_surges, x, z, 3.0)
				if count < MAX_PUFFS - 60 and SimMath.in_view(x, z, r_self + 3.0):
					emit(
						PUFF_SPARK,
						x, py[i] + 0.4, z,
						SimMath.rand_signed(2.5), randf_range(2.2, 4.4), SimMath.rand_signed(2.5),
						0.55, 1.4, 0.24, 1.0, 1.2,
					)
				_react_kind[i] = REACT_SURGE_COOLDOWN
				_react_age[i] = 0.0
		elif rk == REACT_SURGE_COOLDOWN:
			var ra := _react_age[i] + dt
			_react_age[i] = ra
			if ra >= STATIC_SURGE_COOLDOWN:
				_react_kind[i] = REACT_NONE

		# Passive cloud reactions & oil-slick mixes (1/4 of puffs per frame).
		if (i & 3) != phase_slice:
			continue
		var k := kind[i]
		# Spontaneous lightning bolts from storm/plasma mixtures (Dry Lightning, Pyroclastic Storm, etc.)
		var spark_int := _kind_spark_interval[k]
		if spark_int > 0.0 and _dry_lightning_cd <= 0.0 and strength[i] > 0.18:
			_dry_lightning_cd = spark_int
			_append_spaced(dry_lightning_bolts, px[i], pz[i], 3.5)
			if count < MAX_PUFFS - 60 and SimMath.in_view(px[i], pz[i], radius[i] + 3.0):
				emit(
					PUFF_SPARK,
					px[i], py[i] + 0.5, pz[i],
					SimMath.rand_signed(2.0), randf_range(2.5, 4.5), SimMath.rand_signed(2.0),
					0.65, 1.5, 0.26, 1.0, 1.2,
				)
		if k < SMOKE_DAMAGE_KINDS:
			var afx: int = _kind_ambient_fx[k]
			var afx_rate: float = _kind_ambient_fx_rate[k]
			if (afx & ~SmokeMixtures.FX_VORTEX_SWIRL) != 0 and afx_rate > 0.01 and _ambient_fx_cd <= 0.0 \
					and strength[i] > 0.18 and count < MAX_PUFFS - 140 and SimMath.in_view(px[i], pz[i], radius[i] + 3.0):
				_ambient_fx_cd = maxf(0.035, 0.16 / afx_rate)
				_emit_ambient_fx(i, afx, afx_rate)
		if not (_mix_black_ice or _mix_pitch_pit) or k != PUFF_OIL:
			continue
		var gx := int(floor(px[i] / GRID_CELL)) - _grid_origin_x
		var gz := int(floor(pz[i] / GRID_CELL)) - _grid_origin_z
		if gx < 0 or gz < 0 or gx >= GRID_SPAN or gz >= GRID_SPAN:
			continue
		var j := _grid_head[gz * GRID_SPAN + gx]
		while j >= 0:
			if j != i:
				var kj_mask := _kind_mask[kind[j]]
				if _mix_black_ice and (kj_mask & SmokeMixtures.BIT_COOLANT) != 0:
					var dx := px[j] - px[i]
					var dz := pz[j] - pz[i]
					var r := radius[i] + radius[j]
					if dx * dx + dz * dz <= r * r:
						kind[i] = PUFF_BLACK_ICE
						life[i] = maxf(life[i], age[i] + 6.5)
						break
				elif _mix_pitch_pit and (kj_mask & SmokeMixtures.BIT_RESIN) != 0:
					var dx := px[j] - px[i]
					var dz := pz[j] - pz[i]
					var r := radius[i] + radius[j]
					if dx * dx + dz * dz <= r * r:
						kind[i] = PUFF_PITCH
						life[i] = maxf(life[i], age[i] + 8.5)
						break
			j = _grid_next[j]


func _refresh_oil_slope(i: int, x: float, z: float) -> void:
	var front := DesertTerrain.ground_height(x, z + 1.2)
	var back := DesertTerrain.ground_height(x, z - 1.2)
	var right := DesertTerrain.ground_height(x + 1.2, z)
	var left := DesertTerrain.ground_height(x - 1.2, z)
	_slope_pitch[i] = -atan2(front - back, 2.4)
	_slope_roll[i] = atan2(right - left, 2.4)


func obscuration_along_ray(x0: float, z0: float, x1: float, z1: float) -> float:
	var dx := x1 - x0
	var dz := z1 - z0
	var dist := sqrt(dx * dx + dz * dz)
	if dist < 0.01:
		return sample_density(x0, z0)
	var steps := clampi(int(ceil(dist / 2.5)), 2, 12)
	var peak := 0.0
	var accum := 0.0
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var d := sample_density(x0 + dx * t, z0 + dz * t)
		if d > peak:
			peak = d
		accum += d
	return maxf(peak, accum / float(steps + 1) * 1.6)


func shockwave(x: float, z: float, reach: float, spd: float) -> void:
	var reach_sq := reach * reach
	for i in count:
		if _is_slick(kind[i]) and age[i] >= OIL_SETTLE_SECONDS * 0.6:
			continue
		var dx := px[i] - x
		var dz := pz[i] - z
		var dist_sq := dx * dx + dz * dz
		if dist_sq > reach_sq or dist_sq < 0.01:
			continue
		var dist := sqrt(dist_sq)
		var kick := spd * (1.0 - dist / reach)
		vx[i] += (dx / dist) * kick
		vz[i] += (dz / dist) * kick
		vy[i] += kick * 0.25
		vigor[i] = VIGOR_MAX


func _refresh_grid_reach() -> void:
	var reach := 0.0
	for i in count:
		if kind[i] < DAMAGING_KINDS:
			reach = maxf(reach, minf(MAX_RADIUS, start_radius[i] + maxf(0.0, growth[i]) * sqrt(life[i])))
	_grid_reach = reach


func _remove_at(i: int) -> void:
	count -= 1
	var last := count
	if i == last:
		return
	px[i] = px[last]
	py[i] = py[last]
	pz[i] = pz[last]
	vx[i] = vx[last]
	vy[i] = vy[last]
	vz[i] = vz[last]
	age[i] = age[last]
	life[i] = life[last]
	start_radius[i] = start_radius[last]
	growth[i] = growth[last]
	radius[i] = radius[last]
	density[i] = density[last]
	strength[i] = strength[last]
	heat[i] = heat[last]
	vigor[i] = vigor[last]
	floor_y[i] = floor_y[last]
	seed_arr[i] = seed_arr[last]
	kind[i] = kind[last]
	_phase[i] = _phase[last]
	_flow_x[i] = _flow_x[last]
	_flow_y[i] = _flow_y[last]
	_flow_z[i] = _flow_z[last]
	_burn_age[i] = _burn_age[last]
	_burn_spread[i] = _burn_spread[last]
	_burn_fx[i] = _burn_fx[last]
	_react_kind[i] = _react_kind[last]
	_react_age[i] = _react_age[last]
	_slope_pitch[i] = _slope_pitch[last]
	_slope_roll[i] = _slope_roll[last]


func _rebuild_grid(center_x: float, center_z: float) -> void:
	_grid_head.fill(-1)
	_grid_origin_x = int(floor(center_x / GRID_CELL)) - GRID_HALF
	_grid_origin_z = int(floor(center_z / GRID_CELL)) - GRID_HALF
	for i in count:
		if kind[i] >= DAMAGING_KINDS:
			continue
		var gx := int(floor(px[i] / GRID_CELL)) - _grid_origin_x
		var gz := int(floor(pz[i] / GRID_CELL)) - _grid_origin_z
		if gx < 0 or gz < 0 or gx >= GRID_SPAN or gz >= GRID_SPAN:
			continue
		var cell := gz * GRID_SPAN + gx
		_grid_next[i] = _grid_head[cell]
		_grid_head[cell] = i
