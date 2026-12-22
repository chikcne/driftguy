class_name SmokeCreatorStage
extends Node

# The creator borrows the live scene's systems. Only step() advances its clock.
const EMIT_DONUT := 0
const EMIT_PLUME := 1
const EMIT_PULSE := 2
const EMIT_DRIVE := 3

const CAM_GAME := 0
const CAM_HERO := 1
const CAM_TOP := 2
const CAM_CLOSE := 3

# Yaw and pitch in degrees, distance in metres, vertical field of view.
const PRESETS: Array[Vector4] = [
	Vector4(0.0, 53.5, 78.0, 33.5),
	Vector4(32.0, 22.0, 28.0, 38.0),
	Vector4(0.0, 78.0, 66.0, 35.0),
	Vector4(-24.0, 14.0, 16.0, 40.0),
]
const ORBIT_BUTTONS := MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE
const DONUT_RADIUS := 10.5
const DONUT_SPEED := 16.0
const PULSE_INTERVAL := 2.2
const TEST_KINDS: Array[String] = ["bike", "buggy", "interceptor", "truck"]


class PendingBlast:
	var pos: Vector2
	var damage: float
	var radius: float
	var burn: float
	var delay: float

	func _init(spot: Vector2, dmg: float, reach: float, seconds: float, wait: float) -> void:
		pos = spot
		damage = dmg
		radius = reach
		burn = seconds
		delay = wait


class RaiderSample:
	var hp: float
	var dps := 0.0
	var seized := false
	var burning := false

	func _init(enemy: EnemySystem.Enemy) -> void:
		hp = enemy.hp


var _smoke: SmokeSystem
var _car: CarBody
var _car_model: CarModel
var _enemies: EnemySystem
var _combat: Combat
var _effects: Effects
var _gibs: GibSystem
var _tracks: SkidTracks
var _enemy_tracks: SkidTracks
var _world: World
var _rails: Rails
var _camera: Camera3D
var _audio: GameAudio
var _spawn_cache: Callable
var _spawn_depot: Callable
var _levels: Dictionary
var _stats: Upgrades.Stats
var _mix: SmokeMixtures.MixDef

var _active := false
var _paused := false
var _time_scale := 1.0
var _sim_clock := 0.0
var _tether_raiders := true
var _emit_mode := EMIT_DONUT
var _donut_angle := 0.0
var _pulse_timer := 0.0
var _puff_acc := 0.0
var _rear_wheels := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
var _contact := World.Contact.new()
var _handbrake := false
var _nitro_down := false
var _nitro_left := 0.0
var _flame_acc := 0.0
var _dash_down := false
var _dash_left := 0.0
var _dash_distance := 0.0

var _preset := CAM_HERO
var _orbit_yaw := 0.0
var _orbit_pitch := 0.0
var _cam_dist := 28.0
var _cam_target := Vector3.ZERO
var _touches: Dictionary = {} # finger index -> last Vector2 position

var _pending_blasts: Array[PendingBlast] = []
var _samples: Dictionary = {} # Enemy -> RaiderSample, including this step's casualties
var _dps := 0.0
var _peak_density := 0.0
var _bolts := 0
var _blasts := 0
var _jolts := 0
var _seizes := 0
var _ignites := 0


func bind_systems(
	smoke: SmokeSystem,
	car: CarBody,
	car_model: CarModel,
	enemies: EnemySystem,
	combat: Combat,
	effects: Effects,
	gibs: GibSystem,
	tracks: SkidTracks,
	enemy_tracks: SkidTracks,
	world: World,
	rails: Rails,
	camera: Camera3D,
	audio: GameAudio,
) -> void:
	_smoke = smoke
	_car = car
	_car_model = car_model
	_enemies = enemies
	_combat = combat
	_effects = effects
	_gibs = gibs
	_tracks = tracks
	_enemy_tracks = enemy_tracks
	_world = world
	_rails = rails
	_camera = camera
	_audio = audio


func enter(levels: Dictionary, mix: SmokeMixtures.MixDef) -> void:
	if not _active:
		# Streaming the preview desert must not award scrap or advance depot progression.
		_spawn_cache = _world.on_spawn_cache
		_spawn_depot = _world.on_spawn_depot
		_world.on_spawn_cache = Callable()
		_world.on_spawn_depot = Callable()
	_active = true
	set_paused(false)
	_time_scale = 1.0
	_sim_clock = 0.0
	_bolts = 0
	_blasts = 0
	_jolts = 0
	_seizes = 0
	_ignites = 0
	_clear_systems()
	_car_model.visible = true
	set_active_design(levels, mix)
	Rails.generate()
	_world.reset_world()
	_rails.reset()
	_reset_emitter()
	reset_camera()


func exit() -> void:
	if not _active:
		return
	_active = false
	set_paused(false)
	_tether_raiders = true
	_time_scale = 1.0
	_clear_systems()
	_smoke.set_mix_flags(false, false, false, false)
	_world.on_spawn_cache = _spawn_cache
	_world.on_spawn_depot = _spawn_depot
	_reset_car()
	_car_model.sync_attachments(false, false, false)
	_update_car_visuals(0.0)


func _clear_systems() -> void:
	clear_smoke()
	clear_test_raiders()
	_combat.clear()
	_car_model.clear_trails()
	_effects.clear()
	_gibs.clear()
	_tracks.set_time(0.0)
	_enemy_tracks.set_time(0.0)


func _reset_car() -> void:
	_car.reset()
	_car_model.clear_trails()
	_tracks.clear_tracks()
	_handbrake = false
	_nitro_down = false
	_nitro_left = 0.0
	_flame_acc = 0.0
	_dash_down = false
	_dash_left = 0.0
	_dash_distance = 0.0


func set_active_design(levels: Dictionary, mix: SmokeMixtures.MixDef) -> void:
	_levels = levels.duplicate()
	_stats = Upgrades.derive_stats(_levels)
	Upgrades.apply_to_car(_car, _stats)
	_mix = mix
	_car_model.sync_attachments(false, int(_levels.get("fan", 0)) > 0, false)
	_smoke.sync_mix_tables()
	_smoke.set_mix_flags(
		_stats.dry_lightning,
		_stats.black_ice or (mix != null and (mix.mask & SmokeMixtures.BIT_COOLANT) != 0),
		_stats.blister_cloud,
		_stats.pitch_pit or (mix != null and (mix.mask & SmokeMixtures.BIT_RESIN) != 0),
	)


func set_emit_mode(mode: int) -> void:
	if mode == _emit_mode or mode < EMIT_DONUT or mode > EMIT_DRIVE:
		return
	_emit_mode = mode
	if _active:
		clear_smoke()
		_reset_emitter()
		_update_camera(0.0)


func get_emit_mode() -> int:
	return _emit_mode


func _reset_emitter() -> void:
	_reset_car()
	_donut_angle = 0.0
	_world.update_around(0.0, 0.0)
	_rails.update_around(0.0, 0.0)
	if _emit_mode == EMIT_PLUME:
		_car.burnout = 1.0
	elif _emit_mode == EMIT_PULSE:
		_emit_pulse()
		_update_smoke(0.0)
	for i in 2:
		_rear_wheels[i] = _wheel_pos(i)
	_update_car_visuals(0.0)


func set_camera_preset(preset: int) -> void:
	if preset >= CAM_GAME and preset <= CAM_CLOSE:
		_preset = preset
		reset_camera()


func get_camera_preset() -> int:
	return _preset


func reset_camera() -> void:
	var settings := PRESETS[_preset]
	_orbit_yaw = deg_to_rad(settings.x)
	_orbit_pitch = deg_to_rad(settings.y)
	_cam_dist = settings.z
	if _active:
		_update_camera(0.0)


func handle_viewport_input(event: InputEvent) -> bool:
	if not _active:
		return false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = touch.position
		else:
			_touches.erase(touch.index)
		return true
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		var prev_pos: Vector2 = _touches.get(drag.index, drag.position - drag.relative)
		if _touches.size() == 2:
			var other_pos := Vector2.ZERO
			for k: int in _touches.keys():
				if k != drag.index:
					other_pos = _touches[k]
					break
			var prev_dist: float = prev_pos.distance_to(other_pos)
			var cur_dist: float = drag.position.distance_to(other_pos)
			if prev_dist > 10.0 and cur_dist > 10.0:
				_cam_dist = clampf(_cam_dist * (prev_dist / cur_dist), 10.0, 130.0)
		else:
			_orbit_yaw -= drag.relative.x * 0.0065
			_orbit_pitch = clampf(_orbit_pitch + drag.relative.y * 0.0065, deg_to_rad(8.0), deg_to_rad(84.0))
		_touches[drag.index] = drag.position
		return true
	if event is InputEventMagnifyGesture:
		var mag := event as InputEventMagnifyGesture
		if mag.factor > 0.01:
			_cam_dist = clampf(_cam_dist / mag.factor, 10.0, 130.0)
		return true
	if event is InputEventMouseMotion:
		if (event.button_mask & ORBIT_BUTTONS) == 0:
			return false
		_orbit_yaw -= event.relative.x * 0.006
		_orbit_pitch = clampf(_orbit_pitch + event.relative.y * 0.006, deg_to_rad(8.0), deg_to_rad(84.0))
		return true
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				return true
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var factor := 0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.9
					_cam_dist = clampf(_cam_dist * factor, 10.0, 130.0)
				return true
	return false


func _update_camera(dt: float) -> void:
	var target := Vector3(0.0, DesertTerrain.ground_height(0.0, 0.0) + 1.4, 0.0)
	if _emit_mode == EMIT_DRIVE:
		target = Vector3(_car.x, DesertTerrain.ground_height(_car.x, _car.z) + 1.0, -_car.z)
	_cam_target = _cam_target.lerp(target, 1.0 - exp(-9.0 * dt)) if dt > 0.0 else target
	var horizontal := cos(_orbit_pitch)
	var offset := Vector3(sin(_orbit_yaw) * horizontal, sin(_orbit_pitch), cos(_orbit_yaw) * horizontal)
	_camera.fov = PRESETS[_preset].w
	_camera.global_position = _cam_target + offset * _cam_dist
	_camera.look_at(_cam_target, Vector3.UP)
	SimMath.update_view(_camera)


func set_time_scale(scale_val: float) -> void:
	_time_scale = maxf(0.0, scale_val)


func get_time_scale() -> float:
	return _time_scale


func set_paused(paused: bool) -> void:
	_paused = paused
	_car_model.set_trails_paused(paused)
	_combat.set_trails_paused(paused)


func is_paused() -> bool:
	return _paused


func set_tether_raiders(enabled: bool) -> void:
	_tether_raiders = enabled


func is_tether_raiders() -> bool:
	return _tether_raiders


func clear_smoke() -> void:
	_smoke.clear()
	_pending_blasts.clear()
	_pulse_timer = 0.0
	_puff_acc = 0.0
	_peak_density = 0.0


func _smoke_center() -> Vector2:
	if _emit_mode == EMIT_DONUT:
		return Vector2.ZERO
	return Vector2(_car.x, _car.z) - Vector2(sin(_car.heading), cos(_car.heading)) * 3.2


func _wheel_pos(side: int) -> Vector2:
	var forward := Vector2(sin(_car.heading), cos(_car.heading))
	var right := Vector2(forward.y, -forward.x)
	var across := -CarBody.HALF_TRACK if side == 0 else CarBody.HALF_TRACK
	return Vector2(_car.x, _car.z) - forward * CarBody.AXLE_REAR + right * across


func _set_donut_pose() -> void:
	var radial := Vector2(cos(_donut_angle), sin(_donut_angle))
	var tangent := Vector2(-radial.y, radial.x)
	var drift := deg_to_rad(34.0)
	_car.x = radial.x * DONUT_RADIUS
	_car.z = radial.y * DONUT_RADIUS
	_car.heading = -_donut_angle - drift
	_car.vx = tangent.x * DONUT_SPEED
	_car.vz = tangent.y * DONUT_SPEED
	_car.speed = DONUT_SPEED
	_car.forward_speed = DONUT_SPEED * cos(drift)
	_car.lateral_speed = DONUT_SPEED * sin(drift)
	_car.yaw_rate = -DONUT_SPEED / DONUT_RADIUS
	_car.steer_angle = 0.32
	_car.burnout = 0.75
	_car.rear_slip_speed = _car.lateral_speed
	_car.lat_accel = _car.yaw_rate * _car.forward_speed


func _emit_tyres(dt: float, intensity: float) -> void:
	var forward := Vector2(sin(_car.heading), cos(_car.heading))
	var right := Vector2(forward.y, -forward.x)
	var fling := DevTuning.smoke_fling + _car.burnout * 5.0 + minf(4.0, _car.rear_slip_speed * 0.3)
	var velocity := Vector2(_car.vx, _car.vz) * DevTuning.smoke_carry - forward * fling
	var sliding := _car.rear_slip_speed > 2.5 or _car.burnout > 0.3
	if intensity > 0.04:
		_puff_acc += DevTuning.smoke_puffs_per_second * intensity * _stats.smoke_rate * dt
	var count := floori(_puff_acc)
	_puff_acc -= count
	for side in 2:
		var spot := _wheel_pos(side)
		var previous := _rear_wheels[side]
		_tracks.mark(2 + side, spot.x, spot.y, sliding)
		for i in count:
			var pos := previous.lerp(spot, (float(i) + randf()) / float(count))
			var spill := randf_range(0.2, 1.4) * (-1.0 if side == 0 else 1.0)
			_emit_puff(pos, velocity + right * spill, intensity, false)
		_rear_wheels[side] = spot


func _emit_pulse() -> void:
	var center := _smoke_center()
	for i in 18:
		var outward := Vector2.from_angle(TAU * float(i) / 18.0)
		_emit_puff(center + outward * 1.4, outward * 2.6, 1.0, true)
	_pulse_timer += PULSE_INTERVAL


func _emit_puff(pos: Vector2, velocity: Vector2, intensity: float, pulse: bool) -> void:
	var max_int := DevTuning.smoke_max_intensity()
	var max_size := DevTuning.smoke_max_size_scale()
	var amount := minf(intensity, 1.0) if pulse else clampf(intensity / max_int, 0.0, 1.0)
	var size := lerpf(DevTuning.smoke_min_size_scale, 1.0 if pulse else max_size, amount * sqrt(amount))
	var density := 0.9 * lerpf(DevTuning.smoke_min_density_scale, 1.0, amount)
	var growth := DevTuning.smoke_growth * size * _stats.smoke_spread
	var lifetime := _stats.smoke_life * lerpf(DevTuning.smoke_min_life_scale, 1.0, amount)
	var heat := 1.0
	var kind := SmokeSystem.PUFF_WHITE
	if _mix != null:
		kind = _mix.puff_kind
		size *= _mix.scale_mult
		growth *= _mix.scale_mult * _mix.spread_mult
		density *= _mix.density_mult
		lifetime *= _mix.life_mult
		heat = _mix.heat_mult
	var rise := 1.5
	if pulse:
		# Fit a complete fade into one interval, even with long-lived designs.
		lifetime = minf(PULSE_INTERVAL - 0.05, 1.9 * lifetime)
	else:
		size *= randf_range(0.7, 1.0)
		growth *= randf_range(0.85, 1.15)
		lifetime *= DevTuning.smoke_life_seconds * randf_range(0.8, 1.2)
		rise = randf_range(1.0, 2.6)
	_smoke.emit(kind, pos.x, DesertTerrain.ground_height(pos.x, pos.y) + 0.35, pos.y,
		velocity.x, rise, velocity.y, size, growth, lifetime, density, heat)


func _drive(dt: float) -> void:
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	_handbrake = false
	var dash := false
	var nitro := false
	if not typing:
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			brake = 1.0
		elif Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			throttle = 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			steer += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			steer -= 1.0
		_handbrake = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)
		dash = Input.is_key_pressed(KEY_X) or Input.is_key_pressed(KEY_C)
		nitro = Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_F)
	if dash and not _dash_down and not _car.has_dash_momentum():
		_car.start_reverse_dash()
		_dash_left = 1.25
		_dash_distance = 0.0
		_nitro_left = 0.0
		_effects.spawn_ring(_car.x, _car.z, 5.5)
		_smoke.shockwave(_car.x, _car.z, 7.0, 5.5)
	elif nitro and not _nitro_down and not _car.has_dash_momentum():
		_nitro_left = 1.2
	_dash_down = dash
	_nitro_down = nitro
	var previous := Vector2(_car.x, _car.z)
	_car.step(dt, throttle, brake, steer, _handbrake, minf(1.0, _nitro_left / 0.25))
	if _world.resolve(_car, 1.45, _contact).hit:
		var into := _car.vx * _contact.nx + _car.vz * _contact.nz
		if into < 0.0:
			_car.vx -= 1.3 * into * _contact.nx
			_car.vz -= 1.3 * into * _contact.nz
			_car.yaw_rate *= 0.6
			if into < -8.0:
				_car.end_reverse_dash()
	if _dash_left > 0.0:
		_dash_left -= dt
		_dash_distance += previous.distance_to(Vector2(_car.x, _car.z))
		if _dash_left <= 0.0 or _dash_distance >= 25.4:
			_car.end_reverse_dash()
			_dash_left = 0.0
	_world.update_around(_car.x, _car.z)
	_rails.update_around(_car.x, _car.z)
	_emit_tyres(dt, _car.smoke_intensity())
	if _nitro_left > 0.0:
		var burn_time := minf(dt, _nitro_left)
		_nitro_left = maxf(0.0, _nitro_left - dt)
		if _stats.afterburner_dps <= 0.0:
			return
		_flame_acc += 36.0 * burn_time
		var forward := Vector2(sin(_car.heading), cos(_car.heading))
		var right := Vector2(forward.y, -forward.x)
		while _flame_acc >= 1.0:
			_flame_acc -= 1.0
			var side := -CarModel.EXHAUST_HALF_SPAN if randf() < 0.5 else CarModel.EXHAUST_HALF_SPAN
			var pos := Vector2(_car.x, _car.z) - forward * (CarModel.EXHAUST_REAR + randf_range(0.4, 1.6)) + right * side
			_smoke.emit(SmokeSystem.PUFF_FIRE, pos.x, DesertTerrain.ground_height(pos.x, pos.y) + CarModel.EXHAUST_HEIGHT, pos.y,
				_car.vx * 0.55 - forward.x * 6.0, 0.8, _car.vz * 0.55 - forward.y * 6.0,
				0.4, 1.4, randf_range(0.22, 0.42), 0.8, 2.5)


func _update_car_visuals(dt: float) -> void:
	var slope := DesertTerrain.sample_slope(_car.x, _car.z, _car.heading, CarBody.AXLE_FRONT, CarBody.HALF_TRACK)
	_car_model.update_visuals(_car, slope.x, slope.y, slope.z, _handbrake,
		minf(1.0, _nitro_left / 0.25), 0.0, _sim_clock, dt)
	# CarModel normally derives all wheel rotation from forward speed.
	if _emit_mode == EMIT_PLUME:
		for i in range(2, 4):
			_car_model.wheels[i].rotation.x -= 16.0 * dt / CarModel.WHEEL_RADIUS


func spawn_test_raiders(count: int = 4) -> void:
	var center := _smoke_center()
	var offset := _enemies.active.size()
	for i in count:
		var angle := TAU * (float(i) + 0.5) / float(count) + float(offset) * 0.37
		var pos := center + Vector2.from_angle(angle) * randf_range(7.0, 12.0)
		var kind := TEST_KINDS[(offset + i) % TEST_KINDS.size()]
		var enemy := _enemies.spawn(kind, pos.x, pos.y, 3.0, atan2(center.x - pos.x, center.y - pos.y))
		if enemy == null:
			break
		_samples[enemy] = RaiderSample.new(enemy)
	_enemies.render_all(_sim_clock)


func clear_test_raiders() -> void:
	_enemies.clear()
	_enemy_tracks.clear_tracks()
	_samples.clear()
	_dps = 0.0


func _update_raiders(dt: float) -> void:
	if _tether_raiders:
		var center := _smoke_center()
		for enemy in _enemies.active:
			var delta := center - Vector2(enemy.x, enemy.z)
			if delta.length_squared() <= 18.0 * 18.0:
				continue
			var inbound := delta.normalized() * enemy.spec.speed
			enemy.heading = SimMath.damp_angle(enemy.heading, atan2(delta.x, delta.y), 2.0, dt)
			enemy.vx = SimMath.damp(enemy.vx, inbound.x, 1.8, dt)
			enemy.vz = SimMath.damp(enemy.vz, inbound.y, 1.8, dt)
	# Dummy collisions can push the drive car. Scripted emitters stay on their paths.
	var velocity := Vector2(_car.vx, _car.vz)
	var yaw_rate := _car.yaw_rate
	_enemies.update_enemies(dt, _car, _stats, _world, _smoke, 0.0,
		_ignore_hit, _ignore_enemy, _ignore_bump, _ignore_enemy, _on_kill,
		Callable(), _enemy_tracks, _sim_clock)
	if _emit_mode != EMIT_DRIVE:
		_car.vx = velocity.x
		_car.vz = velocity.y
		_car.yaw_rate = yaw_rate


func _ignore_hit(_enemy: EnemySystem.Enemy, _damage: float, _closing: float, _plow: bool) -> void:
	pass


func _ignore_bump(_enemy: EnemySystem.Enemy, _strength: float) -> void:
	pass


func _ignore_enemy(_enemy: EnemySystem.Enemy) -> void:
	pass


func _on_kill(enemy: EnemySystem.Enemy) -> void:
	var pos := Vector2(enemy.x, enemy.z)
	var ember := enemy.ember_timer > 0.0 and _stats.ember_damage > 0.0
	_gibs.burst(enemy.spec.kind, enemy.x, enemy.z, enemy.heading, enemy.vx, enemy.vz,
		enemy.knock_x, enemy.knock_z, 1.0, ember)
	_effects.spawn_blast(enemy.x, DesertTerrain.ground_height(enemy.x, enemy.z) + 1.0, enemy.z, enemy.spec.radius * 1.6)
	if ember:
		_pending_blasts.append(PendingBlast.new(pos, _stats.ember_damage, _stats.ember_radius, 2.0, 0.09))
	elif enemy.burn_timer > 0.0 and _stats.burn_blast_damage > 0.0:
		_pending_blasts.append(PendingBlast.new(pos, _stats.burn_blast_damage, _stats.burn_blast_radius, 2.5, 0.09))


func trigger_heat_blast() -> void:
	var center := _smoke_center()
	_smoke.trigger_heat_at(center.x, center.y, 12.0, true, true, true)
	_fireball(center, 6.0)


func _fireball(pos: Vector2, radius: float) -> void:
	var y := DesertTerrain.ground_height(pos.x, pos.y) + 1.2
	_effects.spawn_blast(pos.x, y, pos.y, radius)
	_effects.spawn_ring(pos.x, pos.y, radius * 1.7)
	_gibs.sparks(pos.x, y, pos.y, 16, 30.0, 0.0, 0.0)
	_smoke.shockwave(pos.x, pos.y, radius * 2.4, 16.0)
	_blasts += 1
	if _audio != null:
		_audio.explosion(0.65, 0.25)


func _bolt(from: Vector3, to: Vector3) -> void:
	_combat.spawn_bolt(from, to)
	_bolts += 1


func _strike(from: Vector3, enemy: EnemySystem.Enemy, damage: float) -> void:
	var y := DesertTerrain.ground_height(enemy.x, enemy.z) + enemy.spec.height * 0.6
	_bolt(from, Vector3(enemy.x, y, enemy.z))
	_enemies.hurt(enemy, damage)
	enemy.flinch = 1.0


func trigger_arc_coil() -> void:
	var center := _smoke_center()
	_smoke.trigger_arc_at(center.x, center.y, 12.0, true, true)
	var mast := Vector3(_car.x, DesertTerrain.ground_height(_car.x, _car.z) + Combat.COIL_MAST_HEIGHT, _car.z)
	var initial := _bolts
	for enemy in _enemies.active:
		if center.distance_squared_to(Vector2(enemy.x, enemy.z)) <= 144.0:
			_strike(mast, enemy, 6.0)
	# Pick distinct parts of the cloud instead of drawing several identical arcs.
	var targets := PackedVector2Array()
	for i in _smoke.count:
		if targets.size() >= 3:
			break
		if _smoke.kind[i] >= SmokeSystem.SMOKE_DAMAGE_KINDS:
			continue
		var pos := Vector2(_smoke.px[i], _smoke.pz[i])
		if pos.distance_squared_to(center) > 144.0:
			continue
		var nearby := false
		for target in targets:
			if target.distance_squared_to(pos) < 4.0:
				nearby = true
				break
		if not nearby:
			targets.append(pos)
			_bolt(mast, Vector3(pos.x, _smoke.py[i], pos.y))
	var y := DesertTerrain.ground_height(center.x, center.y) + 0.7
	if initial == _bolts:
		_bolt(mast, Vector3(center.x, y, center.y))
	_gibs.sparks(center.x, y, center.y, 10, 16.0, 0.0, 0.0)
	if _audio != null:
		_audio.zap(0.3)


func lay_oil_patch() -> void:
	var center := _smoke_center()
	var radius := DONUT_RADIUS if _emit_mode == EMIT_DONUT else 1.8
	var count := 32 if _emit_mode == EMIT_DONUT else 12
	var width := maxf(1.65, _stats.oil_width)
	for i in count:
		var pos := center + Vector2.from_angle(TAU * float(i) / float(count)) * radius
		_smoke.emit(SmokeSystem.PUFF_OIL, pos.x, DesertTerrain.ground_height(pos.x, pos.y) + 0.28, pos.y,
			0.0, -0.6, 0.0, width * 0.7, width * 0.5, maxf(10.0, _stats.oil_life), 0.96, 0.0)
	# Publish new slicks to the spatial grid before another manual trigger can run.
	_update_smoke(0.0)


func _update_smoke(dt: float) -> void:
	_smoke.update_smoke(dt, _sim_clock, _car.x, _car.z, _car.vx, _car.vz,
		sin(_car.heading), cos(_car.heading), _stats.fan_power, _stats.fan_range)


func _resolve_reactions(dt: float) -> void:
	for spot in _enemies.flashovers:
		_pending_blasts.append(PendingBlast.new(spot, _stats.flashover_damage, _stats.flashover_radius, 0.0, 0.0))
	_enemies.flashovers.clear()

	var blast_scale := _mix.blast_radius_mult if _mix != null else 1.0
	for spot in _smoke.vapor_blasts:
		_pending_blasts.append(PendingBlast.new(spot, maxf(_stats.vapor_blast_damage, 26.0),
			maxf(_stats.vapor_blast_radius, 4.2) * blast_scale, 1.5, 0.0))
	_smoke.vapor_blasts.clear()
	# Heat can queue steam immediately. Resolve it after all due blasts.
	for i in range(_pending_blasts.size() - 1, -1, -1):
		var blast := _pending_blasts[i]
		blast.delay -= dt
		if blast.delay > 0.0:
			continue
		_pending_blasts.remove_at(i)
		var spot := blast.pos
		if blast.burn > 0.0:
			_enemies.ignite_area(spot.x, spot.y, blast.radius, blast.burn)
			_smoke.trigger_heat_at(spot.x, spot.y, blast.radius, true, true, true)
		_fireball(spot, blast.radius)
		_enemies.hurt_area(spot.x, spot.y, blast.radius, blast.damage)

	for spot in _smoke.steam_flashes:
		_effects.spawn_ring(spot.x, spot.y, Upgrades.THERMAL_SHOCK_RADIUS * 1.3)
		_gibs.sparks(spot.x, DesertTerrain.ground_height(spot.x, spot.y) + 0.9, spot.y, 4, 12.0, 0.0, 0.0)
		if _stats.thermal_shock_damage > 0.0:
			_enemies.hurt_area(spot.x, spot.y, Upgrades.THERMAL_SHOCK_RADIUS, _stats.thermal_shock_damage)
	_smoke.steam_flashes.clear()

	for spot in _smoke.static_surges:
		var y := DesertTerrain.ground_height(spot.x, spot.y) + 1.1
		var source := Vector3(spot.x, y, spot.y)
		for enemy in _enemies.active:
			if spot.distance_to(Vector2(enemy.x, enemy.z)) <= 4.5 + enemy.spec.radius:
				_strike(source, enemy, maxf(_stats.coil_damage * 0.65, _stats.static_jolt_damage))
		_gibs.sparks(spot.x, y, spot.y, 5, 16.0, 0.0, 0.0)
	_smoke.static_surges.clear()

	var spark_damage := _mix.spark_damage * _stats.compound_power if _mix != null else 0.0
	var damage := maxf(_stats.dry_lightning_damage, spark_damage)
	for spot in _smoke.dry_lightning_bolts:
		var y := DesertTerrain.ground_height(spot.x, spot.y) + 0.8
		var sky := Vector3(spot.x + SimMath.rand_signed(2.0), y + 10.2, spot.y + SimMath.rand_signed(2.0))
		_bolt(sky, Vector3(spot.x, y, spot.y))
		_effects.spawn_ring(spot.x, spot.y, Upgrades.DRY_LIGHTNING_RADIUS)
		_gibs.sparks(spot.x, y, spot.y, 6, 18.0, 0.0, 0.0)
		if damage > 0.0:
			_enemies.hurt_area(spot.x, spot.y, Upgrades.DRY_LIGHTNING_RADIUS, damage)
		_smoke.ignite_oil_at(spot.x, spot.y, 2.2)
	_smoke.dry_lightning_bolts.clear()

	for spot in _enemies.static_jolts:
		_jolts += 1
		var y := DesertTerrain.ground_height(spot.x, spot.y) + 1.0
		_gibs.sparks(spot.x, y, spot.y, 5, 15.0, 0.0, 0.0)
		var best: EnemySystem.Enemy = null
		var best_sq := 6.5 * 6.5
		for enemy in _enemies.active:
			var dist_sq := spot.distance_squared_to(Vector2(enemy.x, enemy.z))
			if dist_sq > 0.25 and dist_sq < best_sq:
				best = enemy
				best_sq = dist_sq
		if best != null:
			_strike(Vector3(spot.x, y, spot.y), best, _stats.static_jolt_damage * 0.75)
	_enemies.static_jolts.clear()

	# Each shatter clears its source's seize timer, and may shatter a neighbour.
	while not _enemies.shatters.is_empty():
		var last := _enemies.shatters.size() - 1
		var spot := _enemies.shatters[last]
		_enemies.shatters.remove_at(last)
		_effects.spawn_ring(spot.x, spot.y, Upgrades.SHATTER_RADIUS)
		_gibs.sparks(spot.x, DesertTerrain.ground_height(spot.x, spot.y) + 0.9, spot.y, 10, 22.0, 0.0, 0.0)
		_enemies.hurt_area(spot.x, spot.y, Upgrades.SHATTER_RADIUS, _stats.shatter_damage)
	_enemies.sweep_dead(_ignore_enemy, _on_kill)


@warning_ignore("unused_parameter")
func step(dt: float, clock: float) -> void:
	if not _active:
		return
	var sim_dt := 0.0 if _paused else dt * _time_scale
	if sim_dt > 0.0:
		# CarBody caps each integration at 50 ms. Subdivide fast playback accordingly.
		var steps := maxi(1, ceili(sim_dt / 0.05))
		for i in steps:
			_simulate(sim_dt / float(steps))
		_update_car_visuals(sim_dt)
		_tracks.flush()
		_enemy_tracks.flush()
	_update_camera(dt)
	_enemies.render_all(_sim_clock)
	_combat.render_all(_sim_clock)


func _simulate(sim_dt: float) -> void:
	_sim_clock += sim_dt
	_tracks.set_time(_sim_clock)
	_enemy_tracks.set_time(_sim_clock)
	match _emit_mode:
		EMIT_DONUT:
			if _donut_angle == 0.0:
				_set_donut_pose()
				for i in 2:
					_rear_wheels[i] = _wheel_pos(i)
			_donut_angle += sim_dt * DONUT_SPEED / DONUT_RADIUS
			_set_donut_pose()
			_emit_tyres(sim_dt, 1.0)
		EMIT_PLUME:
			_emit_tyres(sim_dt, 1.0)
		EMIT_PULSE:
			_pulse_timer -= sim_dt
			if _pulse_timer <= 0.000001:
				_emit_pulse()
		EMIT_DRIVE:
			_drive(sim_dt)
	_world.step_world(sim_dt, _car.x, _car.z)
	_world.drain_wreck_events()
	if _combat.has_method("update_bolts"):
		_combat.call("update_bolts", sim_dt)
	_effects.update_effects(sim_dt)
	_gibs.update_gibs(sim_dt, _smoke)
	_update_smoke(sim_dt)
	_update_raiders(sim_dt)
	# A blast may shatter a newly seized enemy before the end of this step.
	for enemy: EnemySystem.Enemy in _samples:
		_count_status(enemy, _samples[enemy])
	_resolve_reactions(sim_dt)
	_update_telemetry(sim_dt)


func _count_status(enemy: EnemySystem.Enemy, sample: RaiderSample) -> void:
	if enemy.seize_timer > 0.0 and not sample.seized:
		_seizes += 1
	if enemy.burn_timer > 0.0 and not sample.burning:
		_ignites += 1
	sample.seized = enemy.seize_timer > 0.0
	sample.burning = enemy.burn_timer > 0.0


func _update_telemetry(dt: float) -> void:
	var total := 0.0
	var blend := 1.0 - exp(-4.0 * dt)
	for enemy: EnemySystem.Enemy in _samples.keys():
		var sample: RaiderSample = _samples[enemy]
		_count_status(enemy, sample)
		var hp := maxf(0.0, enemy.hp)
		var dealt := maxf(0.0, sample.hp - hp)
		sample.hp = hp
		sample.dps = lerpf(sample.dps, dealt / dt, blend)
		total += dealt
		if enemy.life != EnemySystem.LIFE_ACTIVE:
			_samples.erase(enemy)
	_dps = lerpf(_dps, total / dt, blend)

	# Measure combined cloud density at a bounded sample of current puff centres.
	var center := _smoke_center()
	_peak_density = _smoke.sample_density(center.x, center.y)
	var stride := maxi(1, ceili(float(_smoke.count) / 24.0))
	for i in range(0, _smoke.count, stride):
		if _smoke.kind[i] < SmokeSystem.SMOKE_DAMAGE_KINDS:
			_peak_density = maxf(_peak_density, _smoke.sample_density(_smoke.px[i], _smoke.pz[i]))


func get_telemetry() -> Dictionary:
	return {
		"puffs": _smoke.count, "raiders": _enemies.active.size(), "dps": _dps,
		"peak_density": _peak_density, "bolts": _bolts, "blasts": _blasts,
		"jolts": _jolts, "seizes": _seizes, "ignites": _ignites,
	}


func get_raider_overlays() -> Array[Dictionary]:
	var overlays: Array[Dictionary] = []
	var inverse := _camera.global_transform.affine_inverse()
	for enemy in _enemies.active:
		var height := DesertTerrain.ground_height(enemy.x, enemy.z) + enemy.spec.height + 1.0
		var world_pos := Vector3(enemy.x, height, -enemy.z)
		var cam_local := inverse * world_pos
		if cam_local.z >= -0.5:
			continue
		var sample: RaiderSample = _samples.get(enemy)
		var tags: Array[String] = []
		if enemy.blind_timer > 0.0:
			tags.append("Blind")
		if enemy.slow_timer > 0.0:
			tags.append("Slow")
		if enemy.ember_timer > 0.0:
			tags.append("Ember")
		if enemy.toxic_timer > 0.0:
			tags.append("Toxic")
		if enemy.vapor_timer > 0.0:
			tags.append("Vapor")
		if enemy.static_charge > 0.0:
			tags.append("Charged")
		if enemy.seize_timer > 0.0:
			tags.append("Seized")
		elif enemy.chill_timer > 0.0:
			tags.append("Chill")
		if enemy.ferro_timer > 0.0:
			tags.append("Ferro")
		if enemy.brimstone_timer > 0.0:
			tags.append("Brimstone")
		if enemy.resin_timer > 0.0:
			tags.append("Resin")
		if enemy.black_ice_timer > 0.0:
			tags.append("Ice")
		elif enemy.pitch_timer > 0.0:
			tags.append("Pitch")
		elif enemy.oil_timer > 0.0:
			tags.append("Oil")
		if enemy.burn_timer > 0.0:
			tags.append("Burning")
		overlays.append({
			"pos": _camera.unproject_position(world_pos),
			"hp_frac": clampf(enemy.hp / enemy.max_hp, 0.0, 1.0),
			"dps": sample.dps if sample != null else 0.0,
			"tags": tags, "kind": enemy.spec.kind,
		})
	return overlays
