class_name CarModel
extends Node3D

# Procedural player car matching src/models.ts, including roof spiral gun,
# rear turbine fan, front ram plow, turning/rolling wheels, body lean, and nitrous flames.
# set_chassis() adds the visible chassis parts (ChassisParts).

const WHEEL_RADIUS := 0.37
const WHEEL_X := CarBody.HALF_TRACK + 0.08
const HALF_PI := PI * 0.5
const EXHAUST_HALF_SPAN := 0.98
const EXHAUST_HEIGHT := 0.5
const EXHAUST_REAR := 2.3
const PART_POP_SECONDS := 0.42
const PART_POP_FROM := 0.55

var lean: Node3D
var gun: MeshInstance3D
var fan: MeshInstance3D
var plow: MeshInstance3D
var mine_chute: MeshInstance3D
var grenade_rack: MeshInstance3D
var net_launcher: MeshInstance3D
var oil_tank: MeshInstance3D
var coil_mast: MeshInstance3D
var rocket_pod: MeshInstance3D
var flamethrower: Node3D
var steer_pivots: Array[Node3D] = []
var wheels: Array[MeshInstance3D] = []
var _flames: Array[Node3D] = []
var _exhaust_trails_root := Node3D.new()
var _exhaust_trails: Array[Trail3D] = []
var _exhaust_emitting := false
var _exhaust_fade_timer := 0.0
var _flame_jet: Node3D
var _prewarm_flames := false
var _prewarm_visibility := {}
var _jet_scale: Vector3
var _flame_scale: Vector3
var _trail_start: Vector3
var _trail_width: float
var _warming_trail := false
var _material: StandardMaterial3D
var _chassis := {} # Chassis stat id -> the tier on show
var _chassis_parts := {} # Chassis stat id -> MeshInstance3D
var _stock_wheel_mesh: ArrayMesh
var _wheel_sides: Array[float] = []


# `veil_when_hidden` is off in the garage, where props may stand in front of
# the car.
func build(shared_material: StandardMaterial3D, veil_when_hidden: bool = true) -> void:
	# Write stencil=1 on visible player car fragments, and render a flat golden
	# silhouette when the player car is occluded behind smoke or scenery.
	_material = shared_material.duplicate()
	_material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	_material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	_material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	_material.stencil_reference = 1
	if veil_when_hidden:
		var sil_shader: Shader = load("res://shaders/enemy_silhouette.gdshader")
		var sil_mat := ShaderMaterial.new()
		sil_mat.shader = sil_shader
		sil_mat.set_shader_parameter("veil_color", Color(0.86, 0.56, 0.12, 0.80))
		sil_mat.render_priority = 0
		_material.next_pass = sil_mat

	lean = Node3D.new()
	lean.name = "CarLean"
	add_child(lean)

	var body_instance := MeshInstance3D.new()
	body_instance.name = "CarBody"
	body_instance.mesh = _build_body_mesh()
	body_instance.material_override = _material
	lean.add_child(body_instance)

	var wheel_mesh := _build_wheel_mesh()
	_stock_wheel_mesh = wheel_mesh
	var wheel_spots := [
		Vector2(-WHEEL_X, CarBody.AXLE_FRONT),
		Vector2(WHEEL_X, CarBody.AXLE_FRONT),
		Vector2(-WHEEL_X, -CarBody.AXLE_REAR),
		Vector2(WHEEL_X, -CarBody.AXLE_REAR),
	]
	for i in wheel_spots.size():
		var spot: Vector2 = wheel_spots[i]
		var pivot := Node3D.new()
		pivot.name = "WheelPivot_%d" % i
		pivot.position = Vector3(spot.x, WHEEL_RADIUS, -spot.y)
		add_child(pivot)

		var wheel := MeshInstance3D.new()
		wheel.name = "Wheel_%d" % i
		wheel.mesh = wheel_mesh
		wheel.material_override = _material
		pivot.add_child(wheel)

		steer_pivots.append(pivot)
		wheels.append(wheel)
		_wheel_sides.append(signf(spot.x))

	# Upgrade attachments: Spiral Gun, Turbine Fan, Ram Plow
	gun = MeshInstance3D.new()
	gun.name = "SpiralGun"
	gun.mesh = _build_gun_mesh()
	gun.material_override = _material
	gun.position = Vector3(0.0, 1.42, 0.4) # sim z = -0.4 -> godot z = +0.4
	gun.visible = false
	lean.add_child(gun)

	fan = MeshInstance3D.new()
	fan.name = "TurbineFan"
	fan.mesh = _build_fan_mesh()
	fan.material_override = _material
	fan.position = Vector3(0.0, 1.25, 2.42) # sim z = -2.42 -> godot z = +2.42
	fan.visible = false
	lean.add_child(fan)

	plow = MeshInstance3D.new()
	plow.name = "RamPlow"
	plow.mesh = _build_plow_mesh()
	plow.material_override = _material
	plow.position = Vector3(0.0, 0.55, -2.28) # sim z = +2.28 -> godot z = -2.28
	plow.visible = false
	lean.add_child(plow)

	mine_chute = MeshInstance3D.new()
	mine_chute.name = "MineChute"
	mine_chute.mesh = _build_mine_chute_mesh()
	mine_chute.material_override = _material
	mine_chute.position = Vector3(0.0, 0.42, 2.28) # sim z = -2.28 -> godot z = +2.28
	mine_chute.visible = false
	lean.add_child(mine_chute)

	grenade_rack = MeshInstance3D.new()
	grenade_rack.name = "GrenadeRack"
	grenade_rack.mesh = _build_grenade_rack_mesh()
	grenade_rack.material_override = _material
	grenade_rack.position = Vector3(0.0, 1.02, 1.55) # sim z = -1.55 -> godot z = +1.55
	grenade_rack.visible = false
	lean.add_child(grenade_rack)

	net_launcher = MeshInstance3D.new()
	net_launcher.name = "NetLauncher"
	net_launcher.mesh = _build_net_launcher_mesh()
	net_launcher.material_override = _material
	net_launcher.position = Vector3(0.0, 0.92, -1.25) # sim z = +1.25 -> godot z = -1.25
	net_launcher.visible = false
	lean.add_child(net_launcher)

	oil_tank = MeshInstance3D.new()
	oil_tank.name = "OilTank"
	oil_tank.mesh = _build_oil_tank_mesh()
	oil_tank.material_override = _material
	oil_tank.position = Vector3(0.0, 0.74, 2.20) # sim z = -2.20 -> godot z = +2.20
	oil_tank.visible = false
	lean.add_child(oil_tank)

	coil_mast = MeshInstance3D.new()
	coil_mast.name = "CoilMast"
	coil_mast.mesh = _build_coil_mast_mesh()
	coil_mast.material_override = _material
	coil_mast.position = Vector3(-0.56, 1.42, 0.95) # sim z = -0.95 -> godot z = +0.95
	coil_mast.visible = false
	lean.add_child(coil_mast)

	rocket_pod = MeshInstance3D.new()
	rocket_pod.name = "RocketPod"
	rocket_pod.mesh = _build_rocket_pod_mesh()
	rocket_pod.material_override = _material
	rocket_pod.position = Vector3(0.56, 1.42, 0.85) # sim z = -0.85 -> godot z = +0.85
	rocket_pod.visible = false
	lean.add_child(rocket_pod)

	flamethrower = Node3D.new()
	flamethrower.name = "Flamethrower"
	flamethrower.position = Vector3(0.0, 1.06, 1.32) # sim z = -1.32 -> godot z = +1.32
	flamethrower.visible = false
	lean.add_child(flamethrower)

	var flame_turret := MeshInstance3D.new()
	flame_turret.name = "FlamethrowerBody"
	flame_turret.mesh = _build_flamethrower_mesh()
	flame_turret.material_override = _material
	flamethrower.add_child(flame_turret)

	_build_flamethrower_jet()
	_build_exhaust_flames()

	for stat_id in Chassis.stat_ids():
		if stat_id == Chassis.TYRE_HEAT:
			continue
		var part := MeshInstance3D.new()
		part.name = "Chassis_%s" % stat_id
		part.material_override = _material
		part.visible = false
		lean.add_child(part)
		_chassis_parts[stat_id] = part


# The weapon mounts by upgrade id, for the outpost to take off one by one.
func attachments() -> Dictionary:
	return {
		"gun": gun, "fan": fan, "ram": plow, "mines": mine_chute, "grenades": grenade_rack,
		"net": net_launcher, "flamethrower": flamethrower, "oil": oil_tank, "coil": coil_mast, "rockets": rocket_pod,
	}


# Shows the mounts of the upgrades in `levels` (Upgrades.empty_levels() shape).
func wear(levels: Dictionary) -> void:
	var mounts := attachments()
	for id: String in mounts:
		mounts[id].visible = int(levels.get(id, 0)) > 0


# Shows the chassis on the car: {Chassis stat id: tier 0..Chassis.MAX_TIER}.
# Stats left out are tier 0.
func set_chassis(tiers: Dictionary) -> void:
	for stat_id in Chassis.stat_ids():
		var tier := clampi(int(tiers.get(stat_id, 0)), 0, Chassis.MAX_TIER)
		if int(_chassis.get(stat_id, 0)) == tier:
			continue
		_chassis[stat_id] = tier
		if stat_id == Chassis.TYRE_HEAT:
			for i in wheels.size():
				wheels[i].mesh = _stock_wheel_mesh if tier == 0 else ChassisParts.wheel_mesh(tier)
				wheels[i].position.x = _wheel_sides[i] * ChassisParts.wheel_outset(tier)
			continue
		var part: MeshInstance3D = _chassis_parts[stat_id]
		part.mesh = ChassisParts.mesh(stat_id, tier)
		part.visible = part.mesh != null


# The same from a RunState, or from nothing before a run exists.
func set_chassis_of(run: Variant) -> void:
	set_chassis(run.chassis if run is RunState else {})


# Swells a chassis part into place, for the moment it is bought.
func pop_part(stat_id: String) -> void:
	var targets: Array[Node3D] = []
	var anchor: Vector3 = ChassisParts.PARTS[stat_id]["anchor"]
	if stat_id == Chassis.TYRE_HEAT:
		targets.assign(wheels)
	else:
		targets.append(_chassis_parts[stat_id])
	for target in targets:
		var rest := target.position if stat_id == Chassis.TYRE_HEAT else Vector3.ZERO
		var pivot := Vector3.ZERO if stat_id == Chassis.TYRE_HEAT else Vector3(anchor.x, anchor.y, -anchor.z)
		var swell := func(size: float) -> void:
			target.transform = Transform3D(Basis.from_euler(target.rotation).scaled(Vector3.ONE * size), rest + pivot * (1.0 - size))
		var tween := target.create_tween()
		tween.tween_method(swell, PART_POP_FROM, 1.0, PART_POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func sync_attachments(
	has_gun: bool,
	has_fan: bool,
	has_plow: bool,
	has_mines: bool = false,
	has_grenades: bool = false,
	has_net: bool = false,
	has_flamethrower: bool = false,
	has_oil: bool = false,
	has_coil: bool = false,
	has_rockets: bool = false,
) -> void:
	gun.visible = has_gun
	fan.visible = has_fan
	plow.visible = has_plow
	mine_chute.visible = has_mines
	grenade_rack.visible = has_grenades
	net_launcher.visible = has_net
	flamethrower.visible = has_flamethrower
	oil_tank.visible = has_oil
	coil_mast.visible = has_coil
	rocket_pod.visible = has_rockets


func update_visuals(
	car: CarBody,
	slope_height: float,
	slope_pitch: float,
	slope_roll: float,
	handbrake: bool,
	nitro_level: float,
	turret_angle: float,
	clock: float,
	dt: float,
	net_aim_angle: float = 0.0,
	flame_aim_angle: float = 0.0,
	flame_firing: float = 0.0,
	flame_range: float = 12.0,
) -> void:
	position = Vector3(car.x, slope_height, -car.z)
	rotation_order = EULER_ORDER_YXZ
	rotation = Vector3(-slope_pitch, -car.heading, slope_roll)

	var blend := 1.0 - exp(-10.0 * dt)
	lean.rotation.z = lerpf(lean.rotation.z, clampf(car.lat_accel * 0.011, -0.16, 0.16), blend)
	lean.rotation.x = lerpf(lean.rotation.x, clampf(car.long_accel * 0.006, -0.08, 0.08), blend)

	var steer := clampf(car.steer_angle, -0.62, 0.62)
	steer_pivots[0].rotation.y = -steer
	steer_pivots[1].rotation.y = -steer

	var rolling := (car.forward_speed / WHEEL_RADIUS) * dt
	var rear_spin := 0.0 if handbrake else rolling * (1.0 + car.burnout * 3.0)
	wheels[0].rotation.x -= rolling
	wheels[1].rotation.x -= rolling
	wheels[2].rotation.x -= rear_spin
	wheels[3].rotation.x -= rear_spin

	if gun.visible:
		gun.rotation.y = -(turret_angle - car.heading)
	if net_launcher.visible:
		net_launcher.rotation.y = -(net_aim_angle - car.heading)
	if flamethrower.visible and not _prewarm_flames:
		flamethrower.rotation.y = -(flame_aim_angle - car.heading)
		if _flame_jet != null:
			var jet_lit := flame_firing > 0.03
			_flame_jet.visible = jet_lit
			if jet_lit:
				var f_flicker := 0.86 + 0.14 * sin(clock * 63.0) + 0.08 * sin(clock * 149.0)
				var j_len := clampf(flame_range * 0.42, 3.5, 7.5) * flame_firing * f_flicker
				var j_wid := (0.95 + 0.25 * flame_firing) * (0.9 + 0.1 * sin(clock * 89.0))
				_flame_jet.scale = Vector3(j_wid, j_wid, j_len)
	elif _flame_jet != null and not _prewarm_flames:
		_flame_jet.visible = false
	if fan.visible:
		fan.rotation.z += 26.0 * dt

	var lit := nitro_level > 0.02
	_update_exhaust_trails(nitro_level, dt)
	for i in _flames.size():
		var flame := _flames[i]
		if not lit and _prewarm_flames and i == 0:
			flame.visible = true
			flame.scale = Vector3(0.001, 0.001, 0.001)
			continue
		flame.visible = lit
		if lit:
			var phase := -1.7 if i == 0 else 1.7
			var flicker := 0.82 + 0.18 * sin(clock * 71.0 + phase) + 0.1 * sin(clock * 173.0 + phase * 3.0)
			var length := 3.6 * nitro_level * flicker
			var width := 0.62 * (0.6 + 0.4 * nitro_level)
			flame.scale = Vector3(width, width, length)


func _update_exhaust_trails(nitro_level: float, dt: float) -> void:
	if _prewarm_flames or _exhaust_trails_root.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if nitro_level > 0.05:
		if not _exhaust_emitting:
			_exhaust_emitting = true
			_exhaust_fade_timer = 0.0
			for trail in _exhaust_trails:
				trail.visible = true
				trail.process_mode = Node.PROCESS_MODE_INHERIT
				trail.emitting = false
				trail.clear()
				trail.emitting = true
		return
	if _exhaust_emitting:
		_exhaust_emitting = false
		_exhaust_fade_timer = 0.28
		for trail in _exhaust_trails:
			trail.emitting = false
	if _exhaust_fade_timer > 0.0:
		_exhaust_fade_timer -= dt
		if _exhaust_fade_timer <= 0.0:
			clear_trails()


func clear_trails() -> void:
	_exhaust_emitting = false
	_exhaust_fade_timer = 0.0
	for trail in _exhaust_trails:
		trail.emitting = false
		trail.clear()
		trail.visible = false
		trail.process_mode = Node.PROCESS_MODE_DISABLED


func set_trails_paused(paused: bool) -> void:
	_exhaust_trails_root.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func set_prewarm_flames(active: bool) -> void:
	if active == _prewarm_flames:
		return
	_prewarm_flames = active
	var trail := _exhaust_trails[0]
	if active:
		var turret := flamethrower.get_node("FlamethrowerBody") as MeshInstance3D
		for part: Node3D in [flamethrower, turret, _flame_jet, _flames[0]]:
			_prewarm_visibility[part] = part.visible
		_jet_scale = _flame_jet.scale
		_flame_scale = _flames[0].scale
		if not flamethrower.visible:
			turret.visible = false
		flamethrower.visible = true
		_flame_jet.visible = true
		_flame_jet.scale = Vector3.ONE * 0.001
		_flames[0].visible = true
		_flames[0].scale = Vector3.ONE * 0.001
		# An already active or fading trail has its own sections to keep.
		_warming_trail = not trail.visible
		if not _warming_trail:
			return
		_trail_start = trail.position
		_trail_width = trail.width
		trail.width = 0.001
		trail.visible = true
		trail.process_mode = Node.PROCESS_MODE_INHERIT
		trail.emitting = true
		RenderingServer.frame_post_draw.connect(_advance_prewarm_trail, CONNECT_ONE_SHOT)
	else:
		if RenderingServer.frame_post_draw.is_connected(_advance_prewarm_trail):
			RenderingServer.frame_post_draw.disconnect(_advance_prewarm_trail)
		for part: Node3D in _prewarm_visibility:
			part.visible = _prewarm_visibility[part]
		_prewarm_visibility.clear()
		_flame_jet.scale = _jet_scale
		_flames[0].scale = _flame_scale
		if _warming_trail:
			trail.emitting = false
			trail.clear()
			trail.visible = false
			trail.process_mode = Node.PROCESS_MODE_DISABLED
			trail.position = _trail_start
			trail.width = _trail_width
			_warming_trail = false


func _advance_prewarm_trail() -> void:
	# Create a section even with the car stationary on the title screen.
	var trail := _exhaust_trails[0]
	trail.position.z += trail.min_section_length + 0.01


func _build_body_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.box(Vector3(1.8, 0.5, 4.2), Vector3(0.0, 0.62, 0.0), Palette.CAR_BODY) \
		.box(Vector3(1.84, 0.16, 4.24), Vector3(0.0, 0.42, 0.0), Palette.CAR_STRIPE) \
		.box(Vector3(0.46, 0.03, 1.5), Vector3(-0.2, 0.885, 1.32), Palette.CAR_STRIPE) \
		.box(Vector3(0.16, 0.03, 1.5), Vector3(0.24, 0.885, 1.32), Palette.CAR_STRIPE_ALT) \
		.box(Vector3(1.56, 0.46, 1.9), Vector3(0.0, 1.08, -0.3), Palette.GLASS) \
		.box(Vector3(1.62, 0.1, 1.7), Vector3(0.0, 1.36, -0.32), Palette.CAR_BODY) \
		.box(Vector3(0.46, 0.03, 1.7), Vector3(-0.2, 1.42, -0.32), Palette.CAR_STRIPE) \
		.box(Vector3(0.16, 0.03, 1.7), Vector3(0.24, 1.42, -0.32), Palette.CAR_STRIPE_ALT) \
		.box(Vector3(0.14, 0.5, 0.14), Vector3(0.74, 1.08, 0.6), Palette.CAR_BODY, Vector3(0.5, 0.0, 0.0)) \
		.box(Vector3(0.14, 0.5, 0.14), Vector3(-0.74, 1.08, 0.6), Palette.CAR_BODY, Vector3(0.5, 0.0, 0.0)) \
		.box(Vector3(0.46, 0.03, 0.9), Vector3(-0.2, 0.885, -1.65), Palette.CAR_STRIPE) \
		.box(Vector3(0.16, 0.03, 0.9), Vector3(0.24, 0.885, -1.65), Palette.CAR_STRIPE_ALT) \
		.box(Vector3(1.92, 0.2, 0.22), Vector3(0.0, 0.44, 2.16), Palette.METAL_DARK) \
		.box(Vector3(1.92, 0.2, 0.22), Vector3(0.0, 0.44, -2.16), Palette.METAL_DARK) \
		.box(Vector3(1.3, 0.34, 0.1), Vector3(0.0, 0.7, 2.24), Palette.METAL) \
		.box(Vector3(0.36, 0.16, 0.06), Vector3(0.62, 0.7, 2.11), Palette.HEADLIGHT) \
		.box(Vector3(0.36, 0.16, 0.06), Vector3(-0.62, 0.7, 2.11), Palette.HEADLIGHT) \
		.box(Vector3(0.4, 0.14, 0.06), Vector3(0.62, 0.72, -2.11), Palette.TAIL_LIGHT) \
		.box(Vector3(0.4, 0.14, 0.06), Vector3(-0.62, 0.72, -2.11), Palette.TAIL_LIGHT) \
		.box(Vector3(0.2, 0.18, 0.14), Vector3(0.45, 1.5, 0.42), Palette.HEADLIGHT) \
		.box(Vector3(0.2, 0.18, 0.14), Vector3(0.15, 1.5, 0.42), Palette.HEADLIGHT) \
		.box(Vector3(0.2, 0.18, 0.14), Vector3(-0.15, 1.5, 0.42), Palette.HEADLIGHT) \
		.box(Vector3(0.2, 0.18, 0.14), Vector3(-0.45, 1.5, 0.42), Palette.HEADLIGHT) \
		.box(Vector3(1.76, 0.07, 0.42), Vector3(0.0, 1.28, -2.02), Palette.CAR_STRIPE, Vector3(-0.12, 0.0, 0.0)) \
		.box(Vector3(0.1, 0.36, 0.3), Vector3(0.7, 1.06, -1.98), Palette.METAL_DARK) \
		.box(Vector3(0.1, 0.36, 0.3), Vector3(-0.7, 1.06, -1.98), Palette.METAL_DARK) \
		.box(Vector3(0.16, 0.36, 1.0), Vector3(0.94, 0.6, CarBody.AXLE_FRONT), Palette.METAL_DARK) \
		.box(Vector3(0.16, 0.36, 1.0), Vector3(-0.94, 0.6, CarBody.AXLE_FRONT), Palette.METAL_DARK) \
		.box(Vector3(0.16, 0.36, 1.0), Vector3(0.94, 0.6, -CarBody.AXLE_REAR), Palette.METAL_DARK) \
		.box(Vector3(0.16, 0.36, 1.0), Vector3(-0.94, 0.6, -CarBody.AXLE_REAR), Palette.METAL_DARK) \
		.cylinder(0.16, 0.16, 0.8, 6, Vector3(0.98, 0.5, -1.9), Palette.METAL, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.16, 0.16, 0.8, 6, Vector3(-0.98, 0.5, -1.9), Palette.METAL, Vector3(HALF_PI, 0.0, 0.0)) \
		.box(Vector3(0.5, 0.36, 0.3), Vector3(0.45, 1.06, -1.55), Palette.RAIDER_RED) \
		.build()


func _build_wheel_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.cylinder(WHEEL_RADIUS * 2.0, WHEEL_RADIUS * 2.0, 0.32, 10, Vector3.ZERO, Palette.RUBBER, Vector3(0.0, 0.0, HALF_PI)) \
		.cylinder(0.4, 0.4, 0.34, 6, Vector3.ZERO, Palette.CAR_STRIPE_ALT, Vector3(0.0, 0.0, HALF_PI)) \
		.box(Vector3(0.36, 0.1, 0.5), Vector3.ZERO, Palette.METAL_DARK) \
		.build()


func _build_gun_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.cylinder(0.5, 0.62, 0.24, 8, Vector3(0.0, 0.12, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.34, 0.3, 0.6), Vector3(0.0, 0.36, 0.0), Palette.METAL) \
		.box(Vector3(0.1, 0.1, 1.2), Vector3(0.09, 0.4, 0.8), Palette.METAL_DARK) \
		.box(Vector3(0.1, 0.1, 1.2), Vector3(-0.09, 0.4, 0.8), Palette.METAL_DARK) \
		.box(Vector3(0.26, 0.2, 0.3), Vector3(0.28, 0.34, -0.05), Palette.RAIDER_YELLOW) \
		.build()


func _build_fan_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.box(Vector3(1.5, 0.16, 0.06), Vector3.ZERO, Palette.METAL) \
		.box(Vector3(0.16, 1.5, 0.06), Vector3.ZERO, Palette.METAL) \
		.box(Vector3(1.1, 0.14, 0.06), Vector3.ZERO, Palette.METAL_DARK, Vector3(0.0, 0.0, PI * 0.25)) \
		.box(Vector3(0.14, 1.1, 0.06), Vector3.ZERO, Palette.METAL_DARK, Vector3(0.0, 0.0, PI * 0.25)) \
		.cylinder(0.34, 0.34, 0.2, 8, Vector3.ZERO, Palette.CAR_STRIPE_ALT, Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


func _build_plow_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.box(Vector3(1.1, 0.7, 0.12), Vector3(0.5, 0.0, 0.12), Palette.METAL, Vector3(0.25, 0.45, 0.0)) \
		.box(Vector3(1.1, 0.7, 0.12), Vector3(-0.5, 0.0, 0.12), Palette.METAL, Vector3(0.25, -0.45, 0.0)) \
		.box(Vector3(0.16, 0.5, 0.5), Vector3(0.0, 0.05, 0.38), Palette.RAIDER_YELLOW) \
		.cylinder(0.0, 0.18, 0.5, 5, Vector3(0.6, 0.1, 0.42), Palette.METAL_DARK, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.0, 0.18, 0.5, 5, Vector3(-0.6, 0.1, 0.42), Palette.METAL_DARK, Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


func _build_mine_chute_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.box(Vector3(0.95, 0.24, 0.52), Vector3(0.0, 0.0, -0.14), Palette.METAL_DARK) \
		.box(Vector3(0.76, 0.08, 0.42), Vector3(0.0, 0.14, -0.12), Palette.RAIDER_YELLOW) \
		.box(Vector3(0.14, 0.28, 0.18), Vector3(0.46, 0.02, -0.22), Palette.METAL) \
		.box(Vector3(0.14, 0.28, 0.18), Vector3(-0.46, 0.02, -0.22), Palette.METAL) \
		.build()


func _build_grenade_rack_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.cylinder(0.24, 0.26, 0.65, 7, Vector3(0.68, 0.12, -0.15), Palette.CACTUS_DARK, Vector3(0.65, 0.0, 0.0)) \
		.cylinder(0.24, 0.26, 0.65, 7, Vector3(-0.68, 0.12, -0.15), Palette.CACTUS_DARK, Vector3(0.65, 0.0, 0.0)) \
		.box(Vector3(1.48, 0.12, 0.18), Vector3(0.0, -0.02, 0.0), Palette.METAL_DARK) \
		.build()


func _build_net_launcher_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.cylinder(0.46, 0.56, 0.16, 8, Vector3(0.0, 0.06, 0.0), Palette.METAL_DARK) \
		.cylinder(0.38, 0.38, 0.26, 8, Vector3(0.0, 0.22, -0.04), Palette.ROPE) \
		.cylinder(0.14, 0.16, 0.56, 6, Vector3(0.20, 0.34, 0.24), Palette.METAL_DARK, Vector3(0.95, 0.22, 0.0)) \
		.cylinder(0.14, 0.16, 0.56, 6, Vector3(-0.20, 0.34, 0.24), Palette.METAL_DARK, Vector3(0.95, -0.22, 0.0)) \
		.cylinder(0.16, 0.16, 0.10, 6, Vector3(0.26, 0.48, 0.44), Palette.ROPE_LIGHT, Vector3(0.95, 0.22, 0.0)) \
		.cylinder(0.16, 0.16, 0.10, 6, Vector3(-0.26, 0.48, 0.44), Palette.ROPE_LIGHT, Vector3(0.95, -0.22, 0.0)) \
		.build()


func _build_oil_tank_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.cylinder(0.38, 0.38, 0.76, 8, Vector3(0.0, 0.06, -0.08), Palette.RUBBER, Vector3(0.0, 0.0, HALF_PI)) \
		.cylinder(0.41, 0.41, 0.14, 8, Vector3(0.0, 0.06, -0.08), Palette.RAIDER_YELLOW, Vector3(0.0, 0.0, HALF_PI)) \
		.cylinder(0.10, 0.08, 0.28, 6, Vector3(0.18, -0.14, -0.10), Palette.METAL_DARK) \
		.cylinder(0.10, 0.08, 0.28, 6, Vector3(-0.18, -0.14, -0.10), Palette.METAL_DARK) \
		.build()


func _build_coil_mast_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.cylinder(0.34, 0.42, 0.14, 8, Vector3(0.0, 0.07, 0.0), Palette.METAL_DARK) \
		.cylinder(0.1, 0.14, 0.72, 6, Vector3(0.0, 0.48, 0.0), Palette.METAL) \
		.cylinder(0.34, 0.34, 0.07, 8, Vector3(0.0, 0.34, 0.0), Palette.RUST_LIGHT) \
		.cylinder(0.3, 0.3, 0.07, 8, Vector3(0.0, 0.5, 0.0), Palette.RUST_LIGHT) \
		.cylinder(0.26, 0.26, 0.07, 8, Vector3(0.0, 0.66, 0.0), Palette.RUST_LIGHT) \
		.blob(0.2, Vector3(0.0, 0.94, 0.0), Palette.NITRO_CYAN) \
		.build()


func _build_rocket_pod_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.box(Vector3(0.12, 0.2, 0.3), Vector3(0.0, 0.1, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.46, 0.4, 0.9), Vector3(0.0, 0.38, 0.0), Palette.METAL, Vector3(-0.22, 0.0, 0.0)) \
		.box(Vector3(0.5, 0.1, 0.3), Vector3(0.0, 0.38, 0.0), Palette.RAIDER_YELLOW, Vector3(-0.22, 0.0, 0.0)) \
		.cylinder(0.15, 0.15, 0.08, 6, Vector3(0.11, 0.57, 0.43), Palette.CAR_STRIPE, Vector3(HALF_PI - 0.22, 0.0, 0.0)) \
		.cylinder(0.15, 0.15, 0.08, 6, Vector3(-0.11, 0.57, 0.43), Palette.CAR_STRIPE, Vector3(HALF_PI - 0.22, 0.0, 0.0)) \
		.cylinder(0.15, 0.15, 0.08, 6, Vector3(0.11, 0.39, 0.47), Palette.CAR_STRIPE, Vector3(HALF_PI - 0.22, 0.0, 0.0)) \
		.cylinder(0.15, 0.15, 0.08, 6, Vector3(-0.11, 0.39, 0.47), Palette.CAR_STRIPE, Vector3(HALF_PI - 0.22, 0.0, 0.0)) \
		.build()


func _build_flamethrower_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	return kit \
		.cylinder(0.48, 0.58, 0.20, 8, Vector3(0.0, 0.10, 0.0), Palette.METAL_DARK) \
		.box(Vector3(0.38, 0.28, 0.52), Vector3(0.0, 0.32, 0.02), Palette.METAL) \
		.cylinder(0.28, 0.28, 0.58, 8, Vector3(0.24, 0.34, -0.26), Palette.CAR_STRIPE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.28, 0.28, 0.58, 8, Vector3(-0.24, 0.34, -0.26), Palette.CAR_STRIPE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.16, 0.18, 0.92, 8, Vector3(0.0, 0.36, 0.58), Palette.METAL_DARK, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.24, 0.18, 0.22, 8, Vector3(0.0, 0.36, 1.04), Palette.CAR_STRIPE_ALT, Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


func _build_flamethrower_jet() -> void:
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.albedo_color = Color(1.0, 0.42, 0.08, 0.72)
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.92, 0.52, 0.92)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 0.85
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1

	_flame_jet = Node3D.new()
	_flame_jet.name = "FlameJet"
	_flame_jet.position = Vector3(0.0, 0.36, -1.12) # sim z = +1.12 -> godot z = -1.12 (nozzle tip)
	_flame_jet.visible = false
	flamethrower.add_child(_flame_jet)

	var outer := MeshInstance3D.new()
	outer.mesh = cone
	outer.material_override = outer_mat
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outer.rotation.x = -HALF_PI
	outer.position.z = -0.5
	_flame_jet.add_child(outer)

	var core := MeshInstance3D.new()
	core.mesh = cone
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.rotation.x = -HALF_PI
	core.position.z = -0.32
	core.scale = Vector3(0.55, 0.64, 0.55)
	_flame_jet.add_child(core)


func _build_exhaust_flames() -> void:
	_exhaust_trails_root.name = "ExhaustTrails"
	lean.add_child(_exhaust_trails_root)
	var taper := TrailPool.make_taper_curve(1.0, 0.55, 0.0)
	var gradient := TrailPool.make_gradient([0.0, 0.4, 1.0], [
		Palette.NITRO_CORE, Palette.NITRO_GLOW, Color(Palette.NITRO_GLOW, 0.0),
	])

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Palette.NITRO_GLOW
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Palette.NITRO_CORE

	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1

	for side in [-1.0, 1.0]:
		var trail := Trail3D.new()
		trail.position = Vector3(side * EXHAUST_HALF_SPAN, EXHAUST_HEIGHT, EXHAUST_REAR + 0.35)
		trail.material_mode = LineBase3D.MATERIAL_MODE_ADD
		trail.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
		trail.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
		trail.lifetime = 0.24
		trail.width = 0.56
		trail.min_section_length = 0.25
		trail.width_curve = taper
		trail.color_gradient = gradient
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.emitting = false
		trail.visible = false
		trail.process_mode = Node.PROCESS_MODE_DISABLED
		_exhaust_trails_root.add_child(trail)
		_exhaust_trails.append(trail)

		var holder := Node3D.new()
		holder.position = Vector3(side * EXHAUST_HALF_SPAN, EXHAUST_HEIGHT, EXHAUST_REAR)
		holder.visible = false
		lean.add_child(holder)

		var glow := MeshInstance3D.new()
		glow.mesh = cone
		glow.material_override = glow_mat
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.rotation.x = HALF_PI
		glow.position.z = 0.5
		holder.add_child(glow)

		var core := MeshInstance3D.new()
		core.mesh = cone
		core.material_override = core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.rotation.x = HALF_PI
		core.position.z = 0.275
		core.scale = Vector3(0.55, 0.55, 0.55)
		holder.add_child(core)

		_flames.append(holder)
