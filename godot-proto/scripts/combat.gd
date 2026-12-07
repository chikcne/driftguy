class_name Combat
extends Node3D

# GunSystem (spiral turret + bullets), Explosive weapons (proximity mines +
# physics-bouncing rear grenades), Capture Net launcher, and PickupSystem
# (scrap XP hexes + repair crates).

const MAX_BULLETS := 400
const BULLET_SPEED := 58.0
const BULLET_LIFE := 0.8
const BULLET_RADIUS := 0.35
const SPIRAL_STEP := 0.41
const MUZZLE_HEIGHT := 1.9
const MUZZLE_OFFSET := 1.2

const MAX_MINES := 96
const MINE_DROP_REAR := 2.45
const MINE_TRIGGER_RADIUS := 1.45
const MINE_GRAVITY := 28.0
const MINE_GROUND_DRAG := 9.0

const MAX_GRENADES := 96
const GRENADE_DROP_REAR := 2.25
const GRENADE_LAUNCH_HEIGHT := 1.15
const GRENADE_CLEARANCE := 0.36
const GRENADE_PHYS_RADIUS := 0.42
const GRENADE_COLLIDE_RADIUS := 0.55
const GRENADE_GRAVITY := 30.0
const GRENADE_AIR_DRAG := 0.25
const GRENADE_BOUNCE := 0.54
const GRENADE_BOUNCE_KEEP := 0.80
const GRENADE_SETTLE_SPEED := 2.4
const GRENADE_SLIDE_FRICTION := 2.2
const GRENADE_WALL_BOUNCE := 0.65
const GRENADE_KICK_COOLDOWN := 0.12
const GRENADE_PLAYER_GRACE := 0.28
const GRENADE_TRAIL_INTERVAL := 0.11

const MAX_NETS := 32
const NET_CAR_CLEARANCE := 1.45
const NET_LAUNCH_HEIGHT := 1.45
const NET_LAUNCH_FORWARD := 1.25
const NET_FLIGHT_SPEED := 34.0
const NET_MIN_FLIGHT := 0.14
const NET_MAX_FLIGHT := 0.46
const NET_LEAD_FACTOR := 0.50
const NET_MAX_LEAD := 4.5
const NET_CANOPY_HEIGHT := 1.85
const NET_FADE_SECONDS := 0.32

# Thrown ordnance (Mine.mode and Grenade.mode).
#
#   AIR --touches the ground--> GROUND
#
# A mine in the air falls; on the ground it slides to rest while its fuse runs.
# A grenade in the air arcs and on the ground bounces and rolls.
const MODE_AIR := 0
const MODE_GROUND := 1

# Scrap and repair pickups (Pickup.state).
#
#   LOOSE --the car comes within magnet range--> HOMING --reaches the car--> collected
#
# HOMING is one-way: a pickup keeps chasing even if the car outruns the magnet.
const PICKUP_LOOSE := 0
const PICKUP_HOMING := 1

const REPAIR_DROP_VALUE := 20.0
const REPAIR_CRATE_VALUE := 35.0
const MAX_PICKUPS := 500
# Off-screen pickups are not drawn. Halo and beacon reach about 2.5 m out, and
# the beacons cast no shadow, so this is generous.
const PICKUP_VIEW_PAD := 6.0
const COLLECT_RADIUS := 2.2
const MAGNET_ACCEL := 90.0
const MAGNET_TOP_SPEED := 55.0
const SCATTER_FRICTION := 3.5
const HOVER_HEIGHT := 0.7
const SCRAP_HOVER_HEIGHT := 1.4
const SCRAP_RENDER_SCALE := 2.1
const SCRAP_XP_MULTIPLIER := 3.0
const BARREL_SCRAP_PIECES := 4


class Bullet:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var vx: float
	var vz: float
	var life: float
	var damage: float


class Mine:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var vx: float
	var vy: float
	var vz: float
	var yaw: float
	var fuse: float
	var max_fuse: float
	var radius: float
	var damage: float
	var mode: int = MODE_AIR


class Grenade:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var vx: float
	var vy: float
	var vz: float
	var yaw: float
	var pitch: float
	var roll: float
	var spin_yaw: float
	var spin_pitch: float
	var spin_roll: float
	var mode: int
	var fuse: float
	var max_fuse: float
	var age: float
	var radius: float
	var damage: float
	var kick_cooldown: float
	var trail_timer: float


class Net:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var start_x: float
	var start_y: float
	var start_z: float
	var target_x: float
	var target_z: float
	var flight_time: float
	var flight_duration: float
	var arc_height: float
	var yaw: float
	var spin: float
	var radius: float
	var duration: float
	var hold_timer: float
	var max_hold: float
	var age: float
	var mode: int = MODE_AIR


class Pickup:
	extends RefCounted
	var kind: String # "scrap" or "repair"
	var x: float
	var z: float
	var vx: float
	var vz: float
	var value: float
	var phase: float
	var state: int = PICKUP_LOOSE
	var spawned: bool = false # Placed in the world rather than dropped; the HUD points at these


var turret_angle := 0.0
var net_aim_angle := 0.0
var _shot_angle := 0.0
var _gun_cooldown := 0.0
var _mine_cooldown := 0.0
var _grenade_cooldown := 0.0
var _net_cooldown := 0.0

var _bullets: Array[Bullet] = []
var _mines: Array[Mine] = []
var _grenades: Array[Grenade] = []
var _nets: Array[Net] = []
var _contact := World.Contact.new()

var _bullet_batch: SimMath.InstanceBatch
var _mine_batch: SimMath.InstanceBatch
var _mine_beacon_batch: SimMath.InstanceBatch
var _grenade_batch: SimMath.InstanceBatch
var _grenade_spark_batch: SimMath.InstanceBatch
var _net_batch: SimMath.InstanceBatch

var _pickups: Array[Pickup] = []
var _scrap_batch: SimMath.InstanceBatch
var _scrap_halo_batch: SimMath.InstanceBatch
var _scrap_beacon_batch: SimMath.InstanceBatch
var _repair_batch: SimMath.InstanceBatch
var _repair_halo_batch: SimMath.InstanceBatch
var _repair_beacon_batch: SimMath.InstanceBatch


func setup(shared_material: StandardMaterial3D) -> void:
	var bullet_mat := StandardMaterial3D.new()
	bullet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bullet_mat.albedo_color = Color(1.0, 0.86, 0.4)
	_bullet_batch = SimMath.InstanceBatch.new(self, Models.build_bullet_model(), bullet_mat, MAX_BULLETS, false, false, "Bullets")

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.vertex_color_use_as_albedo = true
	beacon_mat.vertex_color_is_srgb = true
	beacon_mat.albedo_color = Color.WHITE

	_mine_batch = SimMath.InstanceBatch.new(self, Models.build_mine_model(), shared_material, MAX_MINES, false, true, "Mines")
	_mine_beacon_batch = SimMath.InstanceBatch.new(self, Models.build_mine_beacon_model(), beacon_mat, MAX_MINES, true, false, "MineBeacons")
	_grenade_batch = SimMath.InstanceBatch.new(self, Models.build_grenade_model(), shared_material, MAX_GRENADES, false, true, "Grenades")
	_grenade_spark_batch = SimMath.InstanceBatch.new(self, Models.build_grenade_spark_model(), beacon_mat, MAX_GRENADES, true, false, "GrenadeSparks")
	_net_batch = SimMath.InstanceBatch.new(self, Models.build_net_model(), shared_material, MAX_NETS, false, true, "CaptureNets")

	var sil_shader: Shader = load("res://shaders/enemy_silhouette.gdshader")
	var outline_shader: Shader = load("res://shaders/scrap_outline.gdshader")
	var halo_shader: Shader = load("res://shaders/scrap_halo.gdshader")
	var beacon_shader: Shader = load("res://shaders/scrap_beacon.gdshader")

	var scrap_mat := StandardMaterial3D.new()
	scrap_mat.vertex_color_use_as_albedo = true
	scrap_mat.vertex_color_is_srgb = true
	scrap_mat.roughness = 0.75
	scrap_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	scrap_mat.emission_enabled = true
	scrap_mat.emission = Color("#ffb61c")
	scrap_mat.emission_energy_multiplier = 0.62
	scrap_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	scrap_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	scrap_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	scrap_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	scrap_mat.stencil_reference = 1
	var scrap_outline_mat := ShaderMaterial.new()
	scrap_outline_mat.shader = outline_shader
	scrap_outline_mat.set_shader_parameter("outline_color", Palette.INK)
	scrap_outline_mat.set_shader_parameter("outline_scale", 1.17)
	var scrap_sil_mat := ShaderMaterial.new()
	scrap_sil_mat.shader = sil_shader
	scrap_sil_mat.set_shader_parameter("veil_color", Color(1.0, 0.80, 0.24, 0.96))
	scrap_sil_mat.render_priority = 3
	scrap_outline_mat.next_pass = scrap_sil_mat
	scrap_mat.next_pass = scrap_outline_mat
	_scrap_batch = SimMath.InstanceBatch.new(self, Models.build_scrap_model(), scrap_mat, MAX_PICKUPS, false, true, "ScrapPickups")

	var scrap_halo_mesh := Models.build_scrap_halo_model()
	var scrap_beacon_mesh := Models.build_scrap_beacon_model()

	var scrap_halo_mat := ShaderMaterial.new()
	scrap_halo_mat.shader = halo_shader
	scrap_halo_mat.render_priority = 2
	_scrap_halo_batch = SimMath.InstanceBatch.new(self, scrap_halo_mesh, scrap_halo_mat, MAX_PICKUPS, true, false, "ScrapHalos")

	var scrap_beacon_mat := ShaderMaterial.new()
	scrap_beacon_mat.shader = beacon_shader
	scrap_beacon_mat.render_priority = 4
	_scrap_beacon_batch = SimMath.InstanceBatch.new(self, scrap_beacon_mesh, scrap_beacon_mat, MAX_PICKUPS, true, false, "ScrapBeacons")

	var repair_mat := StandardMaterial3D.new()
	repair_mat.vertex_color_use_as_albedo = true
	repair_mat.vertex_color_is_srgb = true
	repair_mat.roughness = 0.75
	repair_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	repair_mat.emission_enabled = true
	repair_mat.emission = Color("#18e058")
	repair_mat.emission_energy_multiplier = 0.95
	repair_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	repair_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	repair_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	repair_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	repair_mat.stencil_reference = 1
	var repair_outline_mat := ShaderMaterial.new()
	repair_outline_mat.shader = outline_shader
	repair_outline_mat.set_shader_parameter("outline_color", Palette.INK)
	repair_outline_mat.set_shader_parameter("outline_scale", 1.0)
	repair_outline_mat.set_shader_parameter("outline_pad", 0.095)
	var repair_sil_mat := ShaderMaterial.new()
	repair_sil_mat.shader = sil_shader
	repair_sil_mat.set_shader_parameter("veil_color", Color(0.18, 0.94, 0.42, 0.96))
	repair_sil_mat.render_priority = 2
	repair_outline_mat.next_pass = repair_sil_mat
	repair_mat.next_pass = repair_outline_mat
	_repair_batch = SimMath.InstanceBatch.new(self, Models.build_repair_model(), repair_mat, 64, false, true, "RepairPickups")

	var repair_halo_mat := ShaderMaterial.new()
	repair_halo_mat.shader = halo_shader
	repair_halo_mat.set_shader_parameter("ring_color", Color(0.08, 0.88, 0.34))
	repair_halo_mat.set_shader_parameter("core_color", Color(0.56, 1.0, 0.70))
	repair_halo_mat.render_priority = 2
	_repair_halo_batch = SimMath.InstanceBatch.new(self, scrap_halo_mesh, repair_halo_mat, 64, true, false, "RepairHalos")

	var repair_beacon_mat := ShaderMaterial.new()
	repair_beacon_mat.shader = beacon_shader
	repair_beacon_mat.set_shader_parameter("beam_color", Color(0.08, 0.86, 0.34))
	repair_beacon_mat.set_shader_parameter("core_color", Color(0.52, 1.0, 0.68))
	repair_beacon_mat.render_priority = 4
	_repair_beacon_batch = SimMath.InstanceBatch.new(self, scrap_beacon_mesh, repair_beacon_mat, 64, true, false, "RepairBeacons")


func get_pickups() -> Array[Pickup]:
	return _pickups


func clear() -> void:
	_bullets.clear()
	_mines.clear()
	_grenades.clear()
	_nets.clear()
	_gun_cooldown = 0.0
	_mine_cooldown = 0.0
	_grenade_cooldown = 0.0
	_net_cooldown = 0.0
	_shot_angle = 0.0
	turret_angle = 0.0
	net_aim_angle = 0.0
	_pickups.clear()
	render_all(0.0)


func update_gun(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_shot: Callable,
) -> void:
	if stats.gun_barrels > 0:
		var interval := 1.0 / stats.gun_fire_rate
		_gun_cooldown = minf(_gun_cooldown - dt, interval)
		while _gun_cooldown <= 0.0:
			_gun_cooldown += interval
			_shot_angle = fposmod(_shot_angle + SPIRAL_STEP, TAU)
			var base_h := DesertTerrain.ground_height(car.x, car.z) + MUZZLE_HEIGHT
			for barrel in stats.gun_barrels:
				if _bullets.size() >= MAX_BULLETS:
					break
				var direction := _shot_angle + (float(barrel) * TAU) / float(stats.gun_barrels)
				var dx := sin(direction)
				var dz := cos(direction)
				var b := Bullet.new()
				b.x = car.x + dx * MUZZLE_OFFSET
				b.y = base_h
				b.z = car.z + dz * MUZZLE_OFFSET
				b.vx = dx * BULLET_SPEED + car.vx * 0.5
				b.vz = dz * BULLET_SPEED + car.vz * 0.5
				b.life = BULLET_LIFE
				b.damage = stats.gun_damage
				_bullets.append(b)
			if on_shot.is_valid():
				on_shot.call()
		var progress := 1.0 - _gun_cooldown / interval
		turret_angle = _shot_angle + SPIRAL_STEP * progress

	for i in range(_bullets.size() - 1, -1, -1):
		var b := _bullets[i]
		b.life -= dt
		b.x += b.vx * dt
		b.z += b.vz * dt
		var spent := b.life <= 0.0
		if not spent:
			var enemy := enemies.first_within(b.x, b.z, BULLET_RADIUS)
			if enemy != null:
				enemies.hurt(enemy, b.damage)
				enemy.flinch = 1.0
				spent = true
		if spent:
			_bullets[i] = _bullets[_bullets.size() - 1]
			_bullets.pop_back()


func update_explosives(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	world: World,
	smoke: SmokeSystem,
	on_explode: Callable,
	on_mine_drop: Callable = Callable(),
	on_grenade_toss: Callable = Callable(),
	on_grenade_kick: Callable = Callable(),
) -> void:
	_update_mines(dt, car, stats, enemies, on_explode, on_mine_drop)
	_update_grenades(dt, car, stats, enemies, world, smoke, on_explode, on_grenade_toss, on_grenade_kick)


func _update_mines(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_explode: Callable,
	on_mine_drop: Callable,
) -> void:
	if stats.mine_interval > 0.0:
		_mine_cooldown = minf(_mine_cooldown - dt, stats.mine_interval)
		if _mine_cooldown <= 0.0:
			_mine_cooldown += stats.mine_interval
			_spawn_mines(car, stats)
			if on_mine_drop.is_valid():
				on_mine_drop.call()
	else:
		_mine_cooldown = 0.0

	var drag := exp(-MINE_GROUND_DRAG * dt)
	for i in range(_mines.size() - 1, -1, -1):
		var m := _mines[i]
		m.fuse -= dt

		if m.mode == MODE_AIR:
			m.vy -= MINE_GRAVITY * dt
			m.x += m.vx * dt
			m.y += m.vy * dt
			m.z += m.vz * dt
			var fl := DesertTerrain.ground_height(m.x, m.z)
			if m.y <= fl:
				m.y = fl
				m.vy = 0.0
				m.mode = MODE_GROUND
		else:
			m.vx *= drag
			m.vz *= drag
			m.x += m.vx * dt
			m.z += m.vz * dt
			m.y = DesertTerrain.ground_height(m.x, m.z)

		var triggered := m.fuse <= 0.0
		if not triggered:
			triggered = enemies.first_within(m.x, m.z, MINE_TRIGGER_RADIUS) != null

		if triggered:
			_mines[i] = _mines[_mines.size() - 1]
			_mines.pop_back()
			if on_explode.is_valid():
				on_explode.call(m.x, m.z, m.radius, m.damage)


func _spawn_mines(car: CarBody, stats: Upgrades.Stats) -> void:
	var fx := sin(car.heading)
	var fz := cos(car.heading)
	var rx := fz
	var rz := -fx
	var count := maxi(1, stats.explosive_count)
	var spread := 0.0 if count == 1 else (1.15 if count == 2 else 1.55)

	for i in count:
		if _mines.size() >= MAX_MINES:
			break
		var t := 0.0 if count == 1 else (float(i) / float(count - 1) * 2.0 - 1.0)
		var lateral := t * spread + SimMath.rand_signed(0.2)
		var rear := MINE_DROP_REAR + absf(t) * 0.35 + SimMath.rand_signed(0.15)
		var mx := car.x - fx * rear + rx * lateral
		var mz := car.z - fz * rear + rz * lateral
		var m := Mine.new()
		m.x = mx
		m.z = mz
		m.y = DesertTerrain.ground_height(mx, mz) + 0.45
		m.vx = car.vx * 0.14 + rx * t * 2.6
		m.vz = car.vz * 0.14 + rz * t * 2.6
		m.vy = 1.8
		m.yaw = randf() * TAU
		m.fuse = Upgrades.MINE_FUSE
		m.max_fuse = Upgrades.MINE_FUSE
		m.radius = stats.mine_radius
		m.damage = stats.mine_damage
		m.mode = MODE_AIR
		_mines.append(m)


func _update_grenades(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	world: World,
	smoke: SmokeSystem,
	on_explode: Callable,
	on_grenade_toss: Callable,
	on_grenade_kick: Callable,
) -> void:
	if stats.grenade_interval > 0.0:
		_grenade_cooldown = minf(_grenade_cooldown - dt, stats.grenade_interval)
		if _grenade_cooldown <= 0.0:
			_grenade_cooldown += stats.grenade_interval
			_spawn_grenades(car, stats)
			if on_grenade_toss.is_valid():
				on_grenade_toss.call()
	else:
		_grenade_cooldown = 0.0

	var air_drag := exp(-GRENADE_AIR_DRAG * dt)
	var ground_drag := exp(-GRENADE_SLIDE_FRICTION * dt)

	for i in range(_grenades.size() - 1, -1, -1):
		var g := _grenades[i]
		g.age += dt
		g.fuse -= dt
		g.kick_cooldown = maxf(0.0, g.kick_cooldown - dt)

		if g.mode == MODE_AIR:
			g.vy -= GRENADE_GRAVITY * dt
			g.vx *= air_drag
			g.vz *= air_drag
			g.x += g.vx * dt
			g.y += g.vy * dt
			g.z += g.vz * dt
			g.yaw += g.spin_yaw * dt
			g.pitch += g.spin_pitch * dt
			g.roll += g.spin_roll * dt

			var fl := DesertTerrain.ground_height(g.x, g.z) + GRENADE_CLEARANCE
			if g.y <= fl and g.vy <= 0.0:
				g.y = fl
				var impact := -g.vy
				var spd := sqrt(g.vx * g.vx + g.vz * g.vz)
				if impact > GRENADE_SETTLE_SPEED:
					g.vy = impact * GRENADE_BOUNCE
					g.vx *= GRENADE_BOUNCE_KEEP
					g.vz *= GRENADE_BOUNCE_KEEP
					var tumble := clampf(spd * 0.9 + impact * 0.6, 3.0, 16.0)
					g.spin_yaw = SimMath.rand_signed(tumble)
					g.spin_pitch = SimMath.rand_signed(tumble)
					g.spin_roll = SimMath.rand_signed(tumble)
				else:
					g.vy = 0.0
					g.mode = MODE_GROUND
		else:
			g.vx *= ground_drag
			g.vz *= ground_drag
			g.x += g.vx * dt
			g.z += g.vz * dt
			var spd := sqrt(g.vx * g.vx + g.vz * g.vz)
			if spd > 0.2:
				g.yaw += SimMath.wrap_angle(atan2(g.vx, g.vz) - g.yaw) * minf(1.0, 8.0 * dt)
				g.pitch += (spd / GRENADE_CLEARANCE) * dt
			else:
				g.spin_yaw *= exp(-4.0 * dt)
				g.yaw += g.spin_yaw * dt
			g.y = DesertTerrain.ground_height(g.x, g.z) + GRENADE_CLEARANCE

		if world != null and world.resolve(g, GRENADE_PHYS_RADIUS, _contact).hit:
			var into := g.vx * _contact.nx + g.vz * _contact.nz
			if into < 0.0:
				g.vx -= (1.0 + GRENADE_WALL_BOUNCE) * into * _contact.nx
				g.vz -= (1.0 + GRENADE_WALL_BOUNCE) * into * _contact.nz
				g.spin_yaw = SimMath.rand_signed(16.0)
				g.spin_pitch = SimMath.rand_signed(16.0)

		# Debris physics: enemies (and wrecks / player after brief grace) toss the grenade
		# around instead of triggering early detonation.
		if g.kick_cooldown <= 0.0:
			var gnd := DesertTerrain.ground_height(g.x, g.z)
			if g.y <= gnd + 2.3:
				var kicked := false
				var kicker := enemies.first_within(g.x, g.z, GRENADE_COLLIDE_RADIUS)
				if kicker != null:
					kicked = _try_kick_grenade_by_circle(g, kicker.x, kicker.z, kicker.vx, kicker.vz, kicker.spec.radius, on_grenade_kick)
				if not kicked:
					kicked = _try_kick_grenade_by_enemies(g, enemies.wrecks, on_grenade_kick)
				if not kicked and g.age > GRENADE_PLAYER_GRACE:
					_try_kick_grenade_by_circle(g, car.x, car.z, car.vx, car.vz, 1.45, on_grenade_kick)

		# Subtle fuse spark/soot trail so bouncing grenades stay readable
		if smoke != null:
			g.trail_timer -= dt
			if g.trail_timer <= 0.0:
				g.trail_timer = GRENADE_TRAIL_INTERVAL
				smoke.emit(
					SmokeSystem.PUFF_FIRE if g.fuse < 0.55 else SmokeSystem.PUFF_SOOT,
					g.x, g.y + 0.2, g.z,
					g.vx * 0.12, 1.2, g.vz * 0.12,
					0.24, 0.85, 0.35, 0.7, 1.4,
				)

		if g.fuse <= 0.0:
			_grenades[i] = _grenades[_grenades.size() - 1]
			_grenades.pop_back()
			if on_explode.is_valid():
				on_explode.call(g.x, g.z, g.radius, g.damage)


func _spawn_grenades(car: CarBody, stats: Upgrades.Stats) -> void:
	var fx := sin(car.heading)
	var fz := cos(car.heading)
	var count := maxi(1, stats.explosive_count)
	var max_fan := 0.0 if count == 1 else (0.36 if count == 2 else 0.52)

	for i in count:
		if _grenades.size() >= MAX_GRENADES:
			break
		var t := 0.0 if count == 1 else (float(i) / float(count - 1) * 2.0 - 1.0)
		var angle := car.heading + PI + t * max_fan + SimMath.rand_signed(0.12)
		var throw_spd := randf_range(9.5, 13.5)
		var gx := car.x - fx * GRENADE_DROP_REAR + fz * t * 0.55
		var gz := car.z - fz * GRENADE_DROP_REAR - fx * t * 0.55
		var g := Grenade.new()
		g.x = gx
		g.z = gz
		g.y = DesertTerrain.ground_height(gx, gz) + GRENADE_LAUNCH_HEIGHT
		g.vx = car.vx * 0.42 + sin(angle) * throw_spd
		g.vz = car.vz * 0.42 + cos(angle) * throw_spd
		g.vy = randf_range(7.0, 10.5)
		g.yaw = angle
		g.pitch = randf() * TAU
		g.roll = randf() * TAU
		g.spin_yaw = SimMath.rand_signed(12.0)
		g.spin_pitch = randf_range(9.0, 16.0) * (-1.0 if randf() < 0.5 else 1.0)
		g.spin_roll = SimMath.rand_signed(12.0)
		g.mode = MODE_AIR
		g.fuse = Upgrades.GRENADE_FUSE
		g.max_fuse = Upgrades.GRENADE_FUSE
		g.age = 0.0
		g.radius = stats.grenade_radius
		g.damage = stats.grenade_damage
		g.kick_cooldown = 0.0
		g.trail_timer = randf() * GRENADE_TRAIL_INTERVAL
		_grenades.append(g)


func _try_kick_grenade_by_enemies(g: Grenade, list: Array[EnemySystem.Enemy], on_kick: Callable) -> bool:
	for enemy in list:
		if _try_kick_grenade_by_circle(g, enemy.x, enemy.z, enemy.vx, enemy.vz, enemy.spec.radius, on_kick):
			return true
	return false


func _try_kick_grenade_by_circle(
	g: Grenade,
	cx: float,
	cz: float,
	cvx: float,
	cvz: float,
	c_radius: float,
	on_kick: Callable,
) -> bool:
	var reach := c_radius + GRENADE_COLLIDE_RADIUS
	var dx := g.x - cx
	var dz := g.z - cz
	var dist_sq := dx * dx + dz * dz
	if dist_sq > reach * reach:
		return false
	var dist := sqrt(dist_sq)
	var nx := 0.0
	var nz := 0.0
	if dist > 0.01:
		nx = dx / dist
		nz = dz / dist
	else:
		var a := randf() * TAU
		nx = sin(a)
		nz = cos(a)

	# Push out of overlap and launch like debris
	g.x = cx + nx * (reach + 0.18)
	g.z = cz + nz * (reach + 0.18)
	var cspd := sqrt(cvx * cvx + cvz * cvz)
	var punt := maxf(8.5, cspd * 0.7) + randf_range(3.0, 7.0)
	g.vx = cvx * 0.85 + nx * punt + SimMath.rand_signed(2.5)
	g.vz = cvz * 0.85 + nz * punt + SimMath.rand_signed(2.5)
	g.vy = maxf(g.vy, randf_range(6.5, 11.5) + minf(4.5, cspd * 0.16))
	g.mode = MODE_AIR
	g.spin_yaw = SimMath.rand_signed(20.0)
	g.spin_pitch = SimMath.rand_signed(22.0)
	g.spin_roll = SimMath.rand_signed(20.0)
	g.kick_cooldown = GRENADE_KICK_COOLDOWN
	if on_kick.is_valid():
		on_kick.call(g.x, g.y, g.z, g.vx, g.vz)
	return true


func update_nets(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_net_launch: Callable = Callable(),
	on_net_land: Callable = Callable(),
) -> void:
	if stats.net_interval > 0.0 and stats.net_radius > 0.0:
		_net_cooldown = maxf(0.0, _net_cooldown - dt)
		if _net_cooldown <= 0.0:
			var launched := _try_launch_net(car, stats, enemies)
			if launched != null:
				_net_cooldown = stats.net_interval
				if on_net_launch.is_valid():
					on_net_launch.call(launched.start_x, launched.start_z)
	else:
		_net_cooldown = 0.0

	for i in range(_nets.size() - 1, -1, -1):
		var n := _nets[i]
		if n.mode == MODE_AIR:
			n.flight_time += dt
			var t := clampf(n.flight_time / maxf(0.01, n.flight_duration), 0.0, 1.0)
			n.x = lerpf(n.start_x, n.target_x, t)
			n.z = lerpf(n.start_z, n.target_z, t)
			var end_y := DesertTerrain.ground_height(n.target_x, n.target_z)
			n.y = lerpf(n.start_y, end_y, t) + 4.0 * n.arc_height * t * (1.0 - t)
			n.yaw += n.spin * dt
			if t >= 1.0:
				n.mode = MODE_GROUND
				n.x = n.target_x
				n.z = n.target_z
				n.y = end_y
				n.age = 0.0
				n.hold_timer = n.duration
				n.max_hold = n.duration
				var caught := enemies.snare_area(n.x, n.z, n.radius, n.hold_timer, true)
				if on_net_land.is_valid():
					on_net_land.call(n.x, n.z, n.radius, caught)
		else:
			n.age += dt
			n.hold_timer -= dt
			if n.hold_timer > 0.0:
				enemies.snare_area(n.x, n.z, n.radius, n.hold_timer, false)
			else:
				_nets[i] = _nets[_nets.size() - 1]
				_nets.pop_back()


func _try_launch_net(car: CarBody, stats: Upgrades.Stats, enemies: EnemySystem) -> Net:
	var min_range := NET_CAR_CLEARANCE + Upgrades.NET_MIN_RANGE
	var max_range := NET_CAR_CLEARANCE + Upgrades.NET_MAX_RANGE
	var min_sq := min_range * min_range
	var candidates: Array[EnemySystem.Enemy] = []
	for enemy in enemies.active:
		var max_reach := max_range + enemy.spec.radius
		var dx := enemy.x - car.x
		var dz := enemy.z - car.z
		var dist_sq := dx * dx + dz * dz
		if dist_sq >= min_sq and dist_sq <= max_reach * max_reach:
			candidates.append(enemy)
	if candidates.is_empty():
		return null

	var best: EnemySystem.Enemy = null
	var best_total := -1
	var best_fresh := -1
	var best_dist_sq := INF
	var net_r := stats.net_radius

	for c in candidates:
		var total := 0
		var fresh := 0
		for other in enemies.active:
			var reach := net_r + other.spec.radius
			var dx := other.x - c.x
			var dz := other.z - c.z
			if dx * dx + dz * dz <= reach * reach:
				total += 1
				if other.net_timer <= 0.35:
					fresh += 1
		var cdx := c.x - car.x
		var cdz := c.z - car.z
		var dist_sq := cdx * cdx + cdz * cdz
		if (
			total > best_total
			or (total == best_total and fresh > best_fresh)
			or (total == best_total and fresh == best_fresh and dist_sq < best_dist_sq)
		):
			best = c
			best_total = total
			best_fresh = fresh
			best_dist_sq = dist_sq

	if best == null:
		return null

	# Compute cluster centroid and average velocity of un-netted enemies in the group
	var sum_x := 0.0
	var sum_z := 0.0
	var cluster_count := 0
	var free_vx := 0.0
	var free_vz := 0.0
	var free_count := 0
	for other in enemies.active:
		var reach := net_r + other.spec.radius
		var dx := other.x - best.x
		var dz := other.z - best.z
		if dx * dx + dz * dz <= reach * reach:
			sum_x += other.x
			sum_z += other.z
			cluster_count += 1
			if other.net_timer <= 0.0:
				free_vx += other.vx
				free_vz += other.vz
				free_count += 1

	var aim_x := best.x
	var aim_z := best.z
	if cluster_count > 1:
		var cx := sum_x / float(cluster_count)
		var cz := sum_z / float(cluster_count)
		var centroid_count := 0
		for other in enemies.active:
			var reach := net_r + other.spec.radius
			var dx := other.x - cx
			var dz := other.z - cz
			if dx * dx + dz * dz <= reach * reach:
				centroid_count += 1
		if centroid_count >= best_total:
			aim_x = cx
			aim_z = cz

	var fx := sin(car.heading)
	var fz := cos(car.heading)
	var sx := car.x + fx * NET_LAUNCH_FORWARD
	var sz := car.z + fz * NET_LAUNCH_FORWARD
	var sy := DesertTerrain.ground_height(sx, sz) + NET_LAUNCH_HEIGHT

	var to_x := aim_x - sx
	var to_z := aim_z - sz
	var dist := sqrt(to_x * to_x + to_z * to_z)
	var flight_t := clampf(dist / NET_FLIGHT_SPEED, NET_MIN_FLIGHT, NET_MAX_FLIGHT)

	var lead_x := 0.0
	var lead_z := 0.0
	if free_count > 0:
		lead_x = (free_vx / float(free_count)) * flight_t * NET_LEAD_FACTOR
		lead_z = (free_vz / float(free_count)) * flight_t * NET_LEAD_FACTOR
		var lead_len := sqrt(lead_x * lead_x + lead_z * lead_z)
		if lead_len > NET_MAX_LEAD:
			lead_x *= NET_MAX_LEAD / lead_len
			lead_z *= NET_MAX_LEAD / lead_len

	var tx := aim_x + lead_x
	var tz := aim_z + lead_z
	# Keep landing point cleanly within the 2m..15m band outside the car body
	var from_car_x := tx - car.x
	var from_car_z := tz - car.z
	var from_car_dist := sqrt(from_car_x * from_car_x + from_car_z * from_car_z)
	if from_car_dist < 0.001:
		tx = car.x + fx * min_range
		tz = car.z + fz * min_range
	elif from_car_dist < min_range:
		tx = car.x + (from_car_x / from_car_dist) * min_range
		tz = car.z + (from_car_z / from_car_dist) * min_range
	elif from_car_dist > max_range:
		tx = car.x + (from_car_x / from_car_dist) * max_range
		tz = car.z + (from_car_z / from_car_dist) * max_range

	var flight_dx := tx - sx
	var flight_dz := tz - sz
	var flight_dist := sqrt(flight_dx * flight_dx + flight_dz * flight_dz)
	flight_t = clampf(flight_dist / NET_FLIGHT_SPEED, NET_MIN_FLIGHT, NET_MAX_FLIGHT)
	net_aim_angle = atan2(flight_dx, flight_dz)

	var n := Net.new()
	n.start_x = sx
	n.start_y = sy
	n.start_z = sz
	n.x = sx
	n.y = sy
	n.z = sz
	n.target_x = tx
	n.target_z = tz
	n.flight_time = 0.0
	n.flight_duration = flight_t
	n.arc_height = clampf(flight_dist * 0.24 + 1.4, 1.8, 5.2)
	n.yaw = net_aim_angle
	n.spin = 7.5 if randf() < 0.5 else -7.5
	n.radius = stats.net_radius
	n.duration = stats.net_duration
	n.hold_timer = 0.0
	n.max_hold = stats.net_duration
	n.age = 0.0
	n.mode = MODE_AIR

	if _nets.size() >= MAX_NETS:
		_nets.remove_at(0)
	_nets.append(n)
	return n


func drop_pickup(kind: String, x: float, z: float, pieces: int, value_each: float) -> void:
	for _i in pieces:
		if _pickups.size() >= MAX_PICKUPS:
			for item in _pickups:
				if item.kind == kind:
					item.value += value_each
					break
			continue
		var angle := randf() * TAU
		var spd := randf_range(2.0, 9.0)
		var p := Pickup.new()
		p.kind = kind
		p.x = x
		p.z = z
		p.vx = sin(angle) * spd
		p.vz = cos(angle) * spd
		p.value = value_each
		p.phase = randf() * TAU
		p.state = PICKUP_LOOSE
		p.spawned = false
		_pickups.append(p)


func place_pickup(kind: String, x: float, z: float, value: float, spawned: bool = true) -> void:
	if _pickups.size() >= MAX_PICKUPS:
		return
	var p := Pickup.new()
	p.kind = kind
	p.x = x
	p.z = z
	p.vx = 0.0
	p.vz = 0.0
	p.value = value
	p.phase = randf() * TAU
	p.state = PICKUP_LOOSE
	p.spawned = spawned
	_pickups.append(p)


func place_pickup_cluster(kind: String, x: float, z: float, pieces: int, value_each: float) -> void:
	if pieces <= 1:
		place_pickup(kind, x, z, value_each, true)
		return
	var base_angle := randf() * TAU
	var ring_r := 2.45
	for i in pieces:
		var angle := base_angle + (float(i) / float(pieces)) * TAU + randf_range(-0.2, 0.2)
		var dist := ring_r * randf_range(0.8, 1.15)
		place_pickup(kind, x + sin(angle) * dist, z + cos(angle) * dist, value_each, true)


func update_pickups(dt: float, car: CarBody, magnet_radius: float, on_collect: Callable) -> void:
	var friction := exp(-SCATTER_FRICTION * dt)
	for i in range(_pickups.size() - 1, -1, -1):
		var item := _pickups[i]
		var dx := car.x - item.x
		var dz := car.z - item.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist < 0.001:
			dist = 0.001
		if dist < COLLECT_RADIUS:
			on_collect.call(item.kind, item.value)
			_pickups[i] = _pickups[_pickups.size() - 1]
			_pickups.pop_back()
			continue
		if dist < magnet_radius:
			item.state = PICKUP_HOMING
		if item.state == PICKUP_HOMING:
			item.vx += (dx / dist) * MAGNET_ACCEL * dt
			item.vz += (dz / dist) * MAGNET_ACCEL * dt
			var spd := sqrt(item.vx * item.vx + item.vz * item.vz)
			var along := (item.vx * dx + item.vz * dz) / dist
			var steer_to_car := minf(1.0, 6.0 * dt)
			item.vx += ((dx / dist) * maxf(along, spd) - item.vx) * steer_to_car
			item.vz += ((dz / dist) * maxf(along, spd) - item.vz) * steer_to_car
			var top := MAGNET_TOP_SPEED + car.speed
			if spd > top:
				item.vx *= top / spd
				item.vz *= top / spd
		else:
			item.vx *= friction
			item.vz *= friction
		item.x += item.vx * dt
		item.z += item.vz * dt


func render_all(time_s: float) -> void:
	_bullet_batch.begin()
	for b in _bullets:
		_bullet_batch.push(b.x, b.y, b.z, atan2(b.vx, b.vz), 0.0, 0.0, 1.0, 1.0, 1.0)
	_bullet_batch.commit()

	_mine_batch.begin()
	_mine_beacon_batch.begin()
	for m in _mines:
		_mine_batch.push(m.x, m.y, m.z, m.yaw, 0.0, 0.0, 1.0, 1.0, 1.0)
		var urgency := 1.0 - clampf(m.fuse / maxf(0.01, m.max_fuse), 0.0, 1.0)
		var rate := lerpf(4.0, 22.0, urgency * urgency)
		var blink := 0.5 + 0.5 * sin(time_s * rate * PI)
		var sc := 0.85 + 0.45 * blink
		_mine_beacon_batch.push(m.x, m.y, m.z, m.yaw, 0.0, 0.0, sc, sc, sc)
		var col := Color(0.42, 0.08, 0.06).lerp(Color(1.0, 0.22, 0.14), blink)
		_mine_beacon_batch.tint(col)
	_mine_batch.commit()
	_mine_beacon_batch.commit()

	_grenade_batch.begin()
	_grenade_spark_batch.begin()
	for g in _grenades:
		_grenade_batch.push(g.x, g.y, g.z, g.yaw, g.pitch, g.roll, 1.0, 1.0, 1.0)
		var urgency := 1.0 - clampf(g.fuse / maxf(0.01, g.max_fuse), 0.0, 1.0)
		var flash := 0.5 + 0.5 * sin(time_s * lerpf(10.0, 34.0, urgency) * PI)
		var sc := 0.7 + 0.8 * flash
		_grenade_spark_batch.push(g.x, g.y, g.z, g.yaw, g.pitch, g.roll, sc, sc, sc)
		var col := Color(1.0, 0.42, 0.12).lerp(Color(1.0, 0.96, 0.65), flash)
		_grenade_spark_batch.tint(col)
	_grenade_batch.commit()
	_grenade_spark_batch.commit()

	_net_batch.begin()
	for n in _nets:
		if n.mode == MODE_AIR:
			var t := clampf(n.flight_time / maxf(0.01, n.flight_duration), 0.0, 1.0)
			var open := 1.0 - (1.0 - t) * (1.0 - t)
			var r := n.radius * lerpf(0.28, 1.0, open)
			var h := maxf(0.4, lerpf(0.55, NET_CANOPY_HEIGHT * 0.9, sin(t * PI)))
			_net_batch.push(n.x, n.y, n.z, n.yaw, 0.0, 0.0, r, h, r)
		else:
			var slope := DesertTerrain.sample_slope(n.x, n.z, n.yaw, n.radius * 0.65, n.radius * 0.65)
			var settle := clampf(n.age / 0.14, 0.0, 1.0)
			var pop := (1.0 - settle) * (1.0 - settle)
			var fade := clampf(n.hold_timer / NET_FADE_SECONDS, 0.0, 1.0)
			var fade_ease := fade * fade * (3.0 - 2.0 * fade)
			var pulse := 1.0 + 0.025 * sin(time_s * 14.0 + n.yaw)
			var r := n.radius * (1.0 + 0.07 * pop) * lerpf(0.84, 1.0, fade_ease) * pulse
			var h := NET_CANOPY_HEIGHT * (1.0 + 0.25 * pop) * lerpf(0.08, 1.0, fade_ease)
			_net_batch.push(n.x, slope.x, n.z, n.yaw, slope.y, slope.z, r, h, r)
	_net_batch.commit()

	_scrap_batch.begin()
	_scrap_halo_batch.begin()
	_scrap_beacon_batch.begin()
	_repair_batch.begin()
	_repair_halo_batch.begin()
	_repair_beacon_batch.begin()
	var cull := SimMath.view_active
	var view_cx := SimMath.view_cx
	var view_cz := SimMath.view_cz
	var view_ux := SimMath.view_ux
	var view_uz := SimMath.view_uz
	var reach_u := SimMath.view_half_u + PICKUP_VIEW_PAD
	var reach_v := SimMath.view_half_v + PICKUP_VIEW_PAD
	for item in _pickups:
		if cull:
			var dx := item.x - view_cx
			var dz := item.z - view_cz
			if absf(dx * view_ux + dz * view_uz) > reach_u or absf(dx * view_uz - dz * view_ux) > reach_v:
				continue
		var homing := item.state == PICKUP_HOMING
		var ground_h := DesertTerrain.ground_height(item.x, item.z)
		var phase_01 := fposmod(item.phase / TAU, 1.0)
		if item.kind == "scrap":
			var tier_sz := 1.55 if item.value >= 5.0 else (1.25 if item.value >= 2.0 else 1.0)
			var base_sz := tier_sz * SCRAP_RENDER_SCALE
			var pulse := 1.0 + 0.08 * sin(time_s * 5.2 + item.phase)
			var sz := base_sz * pulse * (1.12 if homing else 1.0)
			var spin_rate := 7.2 if homing else 2.6
			var spin := time_s * spin_rate + item.phase
			var tilt := 0.44 + 0.16 * sin(time_s * 2.8 + item.phase)
			var y := ground_h + SCRAP_HOVER_HEIGHT + sin(time_s * 3.6 + item.phase) * 0.24
			_scrap_batch.push(item.x, y, item.z, spin, tilt, 0.0, sz, sz, sz)

			var halo_diam := base_sz * 2.45
			var halo_intensity := 0.45 if homing else 1.0
			_scrap_halo_batch.push(item.x, ground_h + 0.36, item.z, 0.0, 0.0, 0.0, halo_diam, 1.0, halo_diam)
			_scrap_halo_batch.tint(Color(phase_01, halo_intensity, 0.0, 1.0))

			var beam_h := (9.2 if item.value >= 5.0 else (7.0 if item.value >= 2.0 else 5.4)) * (0.45 if homing else 1.0)
			var beam_w := base_sz * 0.72
			var beam_intensity := 0.22 if homing else (1.0 if item.value >= 5.0 else (0.9 if item.value >= 2.0 else 0.82))
			_scrap_beacon_batch.push(item.x, ground_h + 0.35, item.z, 0.0, 0.0, 0.0, beam_w, beam_h, beam_w)
			_scrap_beacon_batch.tint(Color(phase_01, beam_intensity, 0.0, 1.0))
		else:
			var is_crate := item.value > REPAIR_DROP_VALUE
			var base_sz := 2.0 if is_crate else 1.35
			var pulse := 1.0 + 0.07 * sin(time_s * 4.6 + item.phase)
			var sz := base_sz * pulse * (1.10 if homing else 1.0)
			var spin_rate := 6.5 if homing else 2.4
			var spin := time_s * spin_rate + item.phase
			var tilt := 0.40 + 0.14 * sin(time_s * 2.4 + item.phase)
			var y := ground_h + HOVER_HEIGHT + 0.55 * base_sz + sin(time_s * 3.2 + item.phase) * 0.20
			_repair_batch.push(item.x, y, item.z, spin, tilt, 0.0, sz, sz, sz)

			var halo_diam := base_sz * 2.85
			var halo_intensity := 0.45 if homing else 1.0
			_repair_halo_batch.push(item.x, ground_h + 0.36, item.z, 0.0, 0.0, 0.0, halo_diam, 1.0, halo_diam)
			_repair_halo_batch.tint(Color(phase_01, halo_intensity, 0.0, 1.0))

			var beam_h := (8.8 if is_crate else 6.2) * (0.45 if homing else 1.0)
			var beam_w := base_sz * 0.82
			var beam_intensity := 0.22 if homing else (0.96 if is_crate else 0.84)
			_repair_beacon_batch.push(item.x, ground_h + 0.35, item.z, 0.0, 0.0, 0.0, beam_w, beam_h, beam_w)
			_repair_beacon_batch.tint(Color(phase_01, beam_intensity, 0.0, 1.0))
	_scrap_batch.commit()
	_scrap_halo_batch.commit()
	_scrap_beacon_batch.commit()
	_repair_batch.commit()
	_repair_halo_batch.commit()
	_repair_beacon_batch.commit()
