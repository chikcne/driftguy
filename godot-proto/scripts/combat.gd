class_name Combat
extends Node3D

# GunSystem (spiral turret + bullets), Explosive weapons (proximity mines +
# physics-bouncing rear grenades), Capture Net launcher, Saw Blades, Static
# Coil, Seeker Rockets, and PickupSystem (scrap XP hexes + repair crates).

const MAX_BULLETS := 400
const BULLET_SPEED := 58.0
const BULLET_LIFE := 0.8
const BULLET_RADIUS := 0.35
const SPIRAL_STEP := 0.41
const MUZZLE_HEIGHT := 1.9
const MUZZLE_OFFSET := 1.2

const MAX_MINES := 96
const MINE_DROP_REAR := 2.45
const MINE_GRAVITY := 28.0
const MINE_GROUND_DRAG := 9.0
# Seeker Mines roll after a raider; against the ground drag this tops out
# near 10 m/s, so they cut raiders off rather than chase them down.
const MINE_SEEK_ACCEL := 90.0
const MINE_SEEK_INTERVAL := 0.15 # seconds between looks for a raider to roll at
const MINE_SEEK_SPIN := 9.0

const MAX_GRENADES := 192
const GRENADE_DROP_REAR := 2.25
const GRENADE_LAUNCH_HEIGHT := 1.15
const GRENADE_CLEARANCE := 0.36
const GRENADE_PHYS_RADIUS := 0.42
const GRENADE_COLLIDE_RADIUS := 0.55
const CLUSTER_PARENT_SCALE := 1.15
const CLUSTER_BOMBLET_SCALE := 0.62
const GRENADE_GRAVITY := 30.0
const GRENADE_AIR_DRAG := 0.25
const GRENADE_BOUNCE := 0.54
const GRENADE_BOUNCE_KEEP := 0.80
const GRENADE_SETTLE_SPEED := 2.4
const GRENADE_SLIDE_FRICTION := 2.2
const GRENADE_WALL_BOUNCE := 0.65
const GRENADE_KICK_COOLDOWN := 0.12
const GRENADE_PLAYER_GRACE := 0.28

const MAX_NETS := 32
const NET_GRID_R := 5 # Circular-clipped square rope net (ix^2 + iz^2 <= 25 -> 81 nodes)
const MAX_NET_CORD_INSTANCES := 4096
const NET_CAR_CLEARANCE := 1.45
const NET_LAUNCH_HEIGHT := 1.55
const NET_LAUNCH_FORWARD := 1.25
const NET_PELLET_SPEED := 26.0
const NET_PELLET_MIN_TIME := 0.16
const NET_PELLET_MAX_TIME := 0.28
const NET_PELLET_GRAVITY := 34.0
const NET_POP_FRAC := 0.45
const NET_EXPAND_MIN_TIME := 0.38
const NET_EXPAND_MAX_TIME := 0.48
const NET_GRAVITY := 34.0
const NET_LEAD_FACTOR := 0.50
const NET_MAX_LEAD := 5.0
const NET_SOLVER_ITERS := 3
const NET_MAX_NODE_SPEED := 95.0
const NET_FADE_SECONDS := 0.32
const NET_ROOF_CLEARANCE := 0.28
const NET_OBB_PAD := 0.28

const FLAME_MOUNT_REAR := 1.32
const FLAME_MOUNT_HEIGHT := 1.42
const FLAME_NOZZLE_OFFSET := 1.12
const FLAME_TURN_RATE := 9.0
const FLAME_FIRE_ALIGN := 0.65
const FLAME_PUFFS_PER_SECOND := 38.0
const FLAME_SPARK_INTERVAL := 0.13
const FLAME_OIL_IGNITE_STEPS := 5
const FLAME_OIL_IGNITE_RADIUS := 2.7
const FLAME_BURN_LINGER := 2.2

const MAX_SAWS := 16
const SAW_BLADE_RADIUS := 1.0
const SAW_HEIGHT := 0.95
const SAW_HIT_COOLDOWN := 0.3 # seconds before the blades can cut the same raider again
const SAW_KNOCK := 6.0
const SAW_STAGGER := 0.3
const SAW_OUTER_ORBIT := 1.7 # the Whirlwind ring's orbit, as a multiple of the inner one
const SAW_SPIN := 26.0 # how fast a blade turns on its own axis, for show

const COIL_MAST_HEIGHT := 2.3
const COIL_JUMP_SHARE := 0.55 # how far an arc jumps on, as a share of the coil's reach
const COIL_RETRY := 0.1 # of a charge to build again when nothing was in reach
const COIL_STORM_RANGE := 34.0
const COIL_STORM_HEIGHT := 16.0
const BOLT_SECONDS := 0.26
const BOLT_STEP := 2.2 # metres between kinks
const BOLT_JITTER := 0.75
const BOLT_THICKNESS := 0.76 # the blue sheath; the white core is BOLT_CORE of it
const BOLT_CORE := 0.48
const BOLT_SHEATH_COLOR := Color(0.08, 0.58, 1.0)
const BOLT_CORE_COLOR := Color(0.96, 0.99, 1.0)
const MAX_BOLT_SEGMENTS := 480

const MAX_ROCKETS := 48
const ROCKET_RANGE := 45.0
const ROCKET_LAUNCH_HEIGHT := 1.9
const ROCKET_LAUNCH_SPEED := 12.0
const ROCKET_TOP_SPEED := 46.0
const ROCKET_ACCEL := 70.0
const ROCKET_TURN_RATE := 7.5
const ROCKET_LIFE := 3.0
const ROCKET_HIT_PAD := 0.8
const ROCKET_CRUISE_HEIGHT := 1.3
const ROCKET_LOFT := 0.12 # metres of extra height for each metre still to fly
const ROCKET_LOFT_MAX := 4.5
const ROCKET_CLIMB_RATE := 5.0
const ROCKET_FAN := 0.5 # radians between the rockets of a volley as they leave the pod
const ROCKET_RETARGET_RANGE := 16.0
const ROCKET_RETARGET_INTERVAL := 0.15
const ROCKET_RETRY := 0.25 # seconds before looking again when nothing was in range
const ROCKET_BURN_SECONDS := 2.5 # Tankbuster: how long its blast leaves raiders burning

# Capture Net lifecycle (Net.mode):
#
#   PELLET --reaches pop point above enemies--> EXPAND --touches roofs/ground--> GROUND
const NET_MODE_PELLET := 0
const NET_MODE_EXPAND := 1
const NET_MODE_GROUND := 2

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
	var pierce: int = 0 # raiders it can still pass through
	var last_hit: EnemySystem.Enemy = null # so a piercing round hits each raider once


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
	var trigger: float
	var seek: float = 0.0 # Seeker Mines: how far off it notices a raider
	var seek_timer: float = 0.0
	var target: EnemySystem.Enemy = null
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
	var trail: Trail3D = null
	var is_submunition: bool = false
	var scale: float = 1.0
	var cluster_count: int = 0
	var cluster_radius: float = 0.0
	var cluster_damage: float = 0.0


class Net:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var start_x: float
	var start_y: float
	var start_z: float
	var target_x: float
	var target_y: float
	var target_z: float
	var pop_x: float
	var pop_y: float
	var pop_z: float
	var pellet_vx: float
	var pellet_vy: float
	var pellet_vz: float
	var pellet_yaw: float
	var pellet_pitch: float
	var pellet_roll: float
	var flight_time: float
	var flight_duration: float
	var expand_time: float
	var expand_duration: float
	var max_target_h: float
	var radius: float
	var live_radius: float
	var duration: float
	var hold_timer: float
	var max_hold: float
	var age: float
	var flutter_seed: float
	var mode: int = NET_MODE_PELLET
	var pos: PackedVector3Array
	var prev_pos: PackedVector3Array
	var vel: PackedVector3Array
	var on_ground: PackedByteArray
	var hit_mode: PackedByteArray # 0=none, 1=vehicle side, 2=vehicle roof
	var hit_vx: PackedFloat32Array
	var hit_vz: PackedFloat32Array
	var near_enemies: Array[EnemySystem.Enemy] = []


# One lightning arc: a kinked line that is drawn for BOLT_SECONDS.
class Bolt:
	extends RefCounted
	var points: PackedVector3Array
	var life: float


# A rocket flies at `target`, climbing over the raiders in between and coming
# down on it. It goes off on reaching it, on starting to fly past it inside
# its own blast radius, or when its motor burns out.
class Rocket:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var heading: float
	var pitch: float = 0.0
	var speed: float
	var life: float
	var target: EnemySystem.Enemy = null
	var last_dist: float = INF
	var retarget_timer: float = 0.0
	var trail: Trail3D = null
	var radius: float
	var damage: float
	var direct: float = 1.0
	var ignite: bool = false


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


# How fast weapons cycle this frame (1 = normal). Set by the caller before the
# update_* calls: Drift Dynamo raises it while the car slides.
var cycle_scale := 1.0
var turret_angle := 0.0
var net_aim_angle := 0.0
var flame_aim_angle := 0.0
var flame_firing := 0.0
var _shot_angle := 0.0
var _gun_cooldown := 0.0
var _mine_cooldown := 0.0
var _grenade_cooldown := 0.0
var _net_cooldown := 0.0
var _flame_puff_acc := 0.0
var _flame_spark_timer := 0.0
var _flame_target: EnemySystem.Enemy = null
var _saw_angle := 0.0
var _saw_x := PackedFloat32Array()
var _saw_z := PackedFloat32Array()
var _saw_live := 0 # blades placed this frame
var _saw_trails_active: Array[Trail3D] = []
var _saw_trails: TrailPool
var _rocket_trails: TrailPool
var _grenade_trails: TrailPool
var _coil_charge := 0.0 # 0..1; the coil discharges at 1
var _rocket_cooldown := 0.0
var _bolts: Array[Bolt] = []
var _rockets: Array[Rocket] = []
var _touched: Array[EnemySystem.Enemy] = [] # scratch list for area queries
var _struck: Array[EnemySystem.Enemy] = [] # raiders one discharge or volley has already taken

var _bullets: Array[Bullet] = []
var _mines: Array[Mine] = []
var _grenades: Array[Grenade] = []
var _nets: Array[Net] = []
var _contact := World.Contact.new()

var _bullet_batch: SimMath.InstanceBatch
var _mine_batch: SimMath.InstanceBatch
var _mine_beacon_batch: SimMath.InstanceBatch
var _mine_halo_batch: SimMath.InstanceBatch
var _grenade_batch: SimMath.InstanceBatch
var _grenade_spark_batch: SimMath.InstanceBatch
var _net_pellet_batch: SimMath.InstanceBatch
var _net_cord_batch: SimMath.InstanceBatch
var _net_weight_batch: SimMath.InstanceBatch
var _net_knot_batch: SimMath.InstanceBatch
var _saw_batch: SimMath.InstanceBatch
var _bolt_batch: SimMath.InstanceBatch
var _rocket_batch: SimMath.InstanceBatch
var _rocket_flame_batch: SimMath.InstanceBatch

# Shared unit-radius rope net topology (circular-clipped square grid)
var _net_node_count := 0
var _net_center_idx := 0
var _net_visible_cord_count := 0
var _net_eff_drag := 0.9
var _net_rest_xz: PackedVector2Array
var _net_inv_mass: PackedFloat32Array
var _net_air_drag: PackedFloat32Array
var _net_is_perim: PackedByteArray
var _net_perim_idx: PackedInt32Array
var _net_interior_idx: PackedInt32Array
var _net_weight_idx: PackedInt32Array
var _net_weight_inner_idx: PackedInt32Array
var _net_cord_a: PackedInt32Array
var _net_cord_b: PackedInt32Array
var _net_cord_rest: PackedFloat32Array
var _net_cord_kind: PackedByteArray # 0=perimeter, 1=warp, 2=weft, 3=invisible shear
var _net_near_efx: PackedFloat32Array
var _net_near_efz: PackedFloat32Array
var _net_near_gnd: PackedFloat32Array
var _net_near_top_y: PackedFloat32Array
var _net_near_hl: PackedFloat32Array
var _net_near_hw: PackedFloat32Array
var _net_near_cr: PackedFloat32Array
var _net_near_ex: PackedFloat32Array
var _net_near_ez: PackedFloat32Array
var _cord_hit_t0: PackedFloat32Array = PackedFloat32Array()
var _cord_hit_t1: PackedFloat32Array = PackedFloat32Array()
var _cord_hit_y: PackedFloat32Array = PackedFloat32Array()
var _cord_breaks: PackedFloat32Array = PackedFloat32Array()

var _pickups: Array[Pickup] = []
var _scrap_batch: SimMath.InstanceBatch
var _scrap_halo_batch: SimMath.InstanceBatch
var _scrap_beacon_batch: SimMath.InstanceBatch
var _repair_batch: SimMath.InstanceBatch
var _repair_halo_batch: SimMath.InstanceBatch
var _repair_beacon_batch: SimMath.InstanceBatch


static func _make_outlined_material(
	base: StandardMaterial3D,
	outline_shader: Shader,
	outline_scale: float,
	outline_pad: float,
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = base.duplicate()
	mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	mat.stencil_reference = 1
	var outline := ShaderMaterial.new()
	outline.shader = outline_shader
	outline.set_shader_parameter("outline_color", Palette.INK)
	outline.set_shader_parameter("outline_scale", outline_scale)
	outline.set_shader_parameter("outline_pad", outline_pad)
	mat.next_pass = outline
	return mat


func setup(shared_material: StandardMaterial3D) -> void:
	var sil_shader: Shader = load("res://shaders/enemy_silhouette.gdshader")
	var outline_shader: Shader = load("res://shaders/scrap_outline.gdshader")
	var halo_shader: Shader = load("res://shaders/scrap_halo.gdshader")
	var beacon_shader: Shader = load("res://shaders/scrap_beacon.gdshader")
	var scrap_halo_mesh := Models.build_scrap_halo_model()
	var scrap_beacon_mesh := Models.build_scrap_beacon_model()

	var bullet_mat := StandardMaterial3D.new()
	bullet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bullet_mat.vertex_color_use_as_albedo = true
	bullet_mat.vertex_color_is_srgb = true
	bullet_mat.albedo_color = Color.WHITE
	bullet_mat = _make_outlined_material(bullet_mat, outline_shader, 1.0, 0.09)
	_bullet_batch = SimMath.InstanceBatch.new(self, Models.build_player_bullet_model(), bullet_mat, MAX_BULLETS, false, false, "Bullets")

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.vertex_color_use_as_albedo = true
	beacon_mat.vertex_color_is_srgb = true
	beacon_mat.albedo_color = Color.WHITE

	var mine_mat := _make_outlined_material(shared_material, outline_shader, 1.06, 0.06)
	_mine_batch = SimMath.InstanceBatch.new(self, Models.build_mine_model(), mine_mat, MAX_MINES, false, true, "Mines")
	_mine_beacon_batch = SimMath.InstanceBatch.new(self, Models.build_mine_beacon_model(), beacon_mat, MAX_MINES, true, false, "MineBeacons")
	var mine_halo_mat := ShaderMaterial.new()
	mine_halo_mat.shader = halo_shader
	mine_halo_mat.set_shader_parameter("ring_color", Color(1.0, 0.22, 0.10))
	mine_halo_mat.set_shader_parameter("core_color", Color(1.0, 0.68, 0.30))
	mine_halo_mat.render_priority = 2
	_mine_halo_batch = SimMath.InstanceBatch.new(self, scrap_halo_mesh, mine_halo_mat, MAX_MINES, true, false, "MineHalos")

	var grenade_mat := _make_outlined_material(shared_material, outline_shader, 1.0, 0.085)
	_grenade_batch = SimMath.InstanceBatch.new(self, Models.build_grenade_model(), grenade_mat, MAX_GRENADES, false, true, "Grenades")
	_grenade_spark_batch = SimMath.InstanceBatch.new(self, Models.build_grenade_spark_model(), beacon_mat, MAX_GRENADES, true, false, "GrenadeSparks")

	_saw_x.resize(MAX_SAWS)
	_saw_z.resize(MAX_SAWS)
	_saw_trails_active.resize(MAX_SAWS)
	var saw_mat := _make_outlined_material(shared_material, outline_shader, 1.05, 0.05)
	saw_mat.emission_enabled = true
	saw_mat.emission = Color(0.75, 0.85, 0.95)
	saw_mat.emission_energy_multiplier = 0.22
	_saw_batch = SimMath.InstanceBatch.new(self, Models.build_saw_model(), saw_mat, MAX_SAWS, false, true, "SawBlades")

	_bolt_batch = SimMath.InstanceBatch.new(self, Models.build_net_cord_model(), beacon_mat, MAX_BOLT_SEGMENTS, true, false, "CoilBolts")

	var rocket_mat := _make_outlined_material(shared_material, outline_shader, 1.0, 0.08)
	_rocket_batch = SimMath.InstanceBatch.new(self, Models.build_rocket_model(), rocket_mat, MAX_ROCKETS, false, true, "Rockets")
	_rocket_flame_batch = SimMath.InstanceBatch.new(self, Models.build_rocket_flame_model(), beacon_mat, MAX_ROCKETS, true, false, "RocketFlames")

	_rocket_trails = TrailPool.new()
	_rocket_trails.setup(
		"RocketTrails", 32, 0.52, 0.36, 0.25,
		TrailPool.make_gradient([0.0, 0.32, 0.72, 1.0], [
			Color(1.0, 0.98, 0.76), Color(1.0, 0.46, 0.08, 0.92),
			Color(0.43, 0.34, 0.29, 0.38), Color(0.28, 0.26, 0.25, 0.0),
		]),
		TrailPool.make_taper_curve(1.0, 0.65, 0.0),
	)
	add_child(_rocket_trails)
	_grenade_trails = TrailPool.new()
	_grenade_trails.setup(
		"GrenadeTrails", 32, 0.24, 0.28, 0.22,
		TrailPool.make_gradient([0.0, 0.4, 1.0], [
			Color(1.0, 0.86, 0.32), Color(1.0, 0.32, 0.06, 0.82), Color(0.16, 0.12, 0.1, 0.0),
		]),
		TrailPool.make_taper_curve(1.0, 0.6, 0.0),
	)
	add_child(_grenade_trails)
	_saw_trails = TrailPool.new()
	_saw_trails.setup(
		"SawTrails", MAX_SAWS, 0.55, 0.14, 0.20,
		TrailPool.make_gradient([0.0, 0.42, 1.0], [
			Color(0.89, 0.96, 1.0, 0.9), Color(1.0, 0.8, 0.36, 0.58), Color(1.0, 0.5, 0.08, 0.0),
		]),
		TrailPool.make_taper_curve(0.95, 0.7, 0.0), LineBase3D.MATERIAL_MODE_ADD,
	)
	add_child(_saw_trails)

	_init_net_topology()
	# Write stencil=1 on rope net geometry so enemy occlusion silhouettes never bleed over draped cords.
	var net_mat: StandardMaterial3D = shared_material.duplicate()
	net_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	net_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	net_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	net_mat.stencil_reference = 1
	var net_pellet_mat := _make_outlined_material(net_mat, outline_shader, 1.0, 0.09)
	_net_pellet_batch = SimMath.InstanceBatch.new(self, Models.build_net_pellet_model(), net_pellet_mat, MAX_NETS, false, true, "CaptureNetPellets")
	_net_cord_batch = SimMath.InstanceBatch.new(self, Models.build_net_cord_model(), net_mat, MAX_NET_CORD_INSTANCES, true, true, "CaptureNetCords")
	_net_weight_batch = SimMath.InstanceBatch.new(self, Models.build_net_weight_model(), net_mat, MAX_NETS * _net_weight_idx.size(), false, true, "CaptureNetWeights")
	_net_knot_batch = SimMath.InstanceBatch.new(self, Models.build_net_knot_model(), net_mat, MAX_NETS * _net_interior_idx.size(), false, true, "CaptureNetKnots")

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


func set_trails_paused(paused: bool) -> void:
	_rocket_trails.set_paused(paused)
	_grenade_trails.set_paused(paused)
	_saw_trails.set_paused(paused)


func prewarm_trails(sim_x: float, y: float, sim_z: float) -> void:
	_rocket_trails.prewarm(sim_x, y, sim_z)
	_grenade_trails.prewarm(sim_x, y, sim_z)
	_saw_trails.prewarm(sim_x, y, sim_z)


func end_prewarm_trails() -> void:
	_rocket_trails.end_prewarm()
	_grenade_trails.end_prewarm()
	_saw_trails.end_prewarm()


func clear() -> void:
	_rocket_trails.clear_all()
	_grenade_trails.clear_all()
	_saw_trails.clear_all()
	_saw_trails_active.fill(null)
	_bullets.clear()
	_mines.clear()
	_grenades.clear()
	_nets.clear()
	_bolts.clear()
	_rockets.clear()
	_touched.clear()
	_struck.clear()
	cycle_scale = 1.0
	_saw_angle = 0.0
	_saw_live = 0
	_coil_charge = 0.0
	_rocket_cooldown = 0.0
	_gun_cooldown = 0.0
	_mine_cooldown = 0.0
	_grenade_cooldown = 0.0
	_net_cooldown = 0.0
	_flame_puff_acc = 0.0
	_flame_spark_timer = 0.0
	_flame_target = null
	_shot_angle = 0.0
	turret_angle = 0.0
	net_aim_angle = 0.0
	flame_aim_angle = 0.0
	flame_firing = 0.0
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
		_gun_cooldown = minf(_gun_cooldown - dt * cycle_scale, interval)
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
				b.pierce = stats.gun_pierce
				_bullets.append(b)
			if on_shot.is_valid():
				on_shot.call()
		var progress := 1.0 - _gun_cooldown / interval
		turret_angle = _shot_angle + SPIRAL_STEP * progress

	for i in range(_bullets.size() - 1, -1, -1):
		var b := _bullets[i]
		b.life -= dt
		if stats.magnetized:
			var best_e: EnemySystem.Enemy = null
			var best_sq := 100.0 # 10m homing pull toward Ferro-coated raiders
			for e in enemies.active:
				if e.ferro_timer <= 0.0 or e == b.last_hit:
					continue
				var edx := e.x - b.x
				var edz := e.z - b.z
				var d_sq := edx * edx + edz * edz
				if d_sq < best_sq:
					best_sq = d_sq
					best_e = e
			if best_e != null:
				var spd := sqrt(b.vx * b.vx + b.vz * b.vz)
				if spd > 1.0:
					var cur_a := atan2(b.vx, b.vz)
					var want_a := atan2(best_e.x - b.x, best_e.z - b.z)
					var next_a := cur_a + clampf(SimMath.wrap_angle(want_a - cur_a), -2.6 * dt, 2.6 * dt)
					b.vx = sin(next_a) * spd
					b.vz = cos(next_a) * spd
		b.x += b.vx * dt
		b.z += b.vz * dt
		var spent := b.life <= 0.0
		if not spent:
			var enemy := enemies.first_within(b.x, b.z, BULLET_RADIUS)
			if enemy != null and enemy != b.last_hit:
				var damage := b.damage
				if enemy.blind_timer > 0.0:
					damage *= 1.0 + stats.gun_blind_bonus
				enemies.hurt(enemy, damage)
				enemy.flinch = 1.0
				b.last_hit = enemy
				b.pierce -= 1
				spent = b.pierce < 0
		if spent:
			_bullets[i] = _bullets[_bullets.size() - 1]
			_bullets.pop_back()


func update_flamethrower(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	smoke: SmokeSystem,
	gibs: GibSystem,
	on_oil_ignite: Callable = Callable(),
) -> void:
	if stats.flame_dps <= 0.0:
		flame_firing = 0.0
		flame_aim_angle = car.heading + PI
		_flame_target = null
		_flame_puff_acc = 0.0
		return

	var cfx := sin(car.heading)
	var cfz := cos(car.heading)
	var mx := car.x - cfx * FLAME_MOUNT_REAR
	var mz := car.z - cfz * FLAME_MOUNT_REAR
	var max_range := stats.flame_range

	# Pick target: prioritize closest active enemy in range (with small hysteresis),
	# otherwise target the nearest unlit oil slick within flame reach to ignite slick lines.
	var best_enemy: EnemySystem.Enemy = null
	var best_score := INF
	for enemy in enemies.active:
		var dx := enemy.x - mx
		var dz := enemy.z - mz
		var reach := max_range + enemy.spec.radius
		var dist_sq := dx * dx + dz * dz
		if dist_sq > reach * reach:
			continue
		var score := sqrt(dist_sq) - (2.0 if enemy == _flame_target else 0.0)
		if score < best_score:
			best_score = score
			best_enemy = enemy
	_flame_target = best_enemy

	var has_target := false
	var desired_angle := car.heading + PI
	if best_enemy != null:
		has_target = true
		var tx := best_enemy.x + best_enemy.vx * 0.14
		var tz := best_enemy.z + best_enemy.vz * 0.14
		desired_angle = atan2(tx - mx, tz - mz)
	elif smoke != null:
		var oil_hit := smoke.find_nearest_oil(mx, mz, max_range + 1.5)
		if oil_hit.z >= 0.0:
			has_target = true
			desired_angle = atan2(oil_hit.x - mx, oil_hit.y - mz)

	var angle_err := SimMath.wrap_angle(desired_angle - flame_aim_angle)
	var max_turn := FLAME_TURN_RATE * dt
	flame_aim_angle = SimMath.wrap_angle(flame_aim_angle + clampf(angle_err, -max_turn, max_turn))

	var aligned := absf(SimMath.wrap_angle(desired_angle - flame_aim_angle)) <= FLAME_FIRE_ALIGN
	var firing := has_target and aligned
	flame_firing = SimMath.damp(flame_firing, 1.0 if firing else 0.0, 14.0 if firing else 9.0, dt)

	if not firing:
		_flame_puff_acc = 0.0
		return

	var aim_x := sin(flame_aim_angle)
	var aim_z := cos(flame_aim_angle)
	var nx := mx + aim_x * FLAME_NOZZLE_OFFSET
	var nz := mz + aim_z * FLAME_NOZZLE_OFFSET
	var ny := DesertTerrain.ground_height(nx, nz) + FLAME_MOUNT_HEIGHT

	# Stream fiery puffs along the flame cone
	if smoke != null:
		_flame_puff_acc += FLAME_PUFFS_PER_SECOND * dt
		var jet_spd := max_range * 2.15
		while _flame_puff_acc >= 1.0:
			_flame_puff_acc -= 1.0
			var spread := SimMath.rand_signed(stats.flame_arc * 0.45)
			var dir := flame_aim_angle + spread
			var dx := sin(dir)
			var dz := cos(dir)
			var spd := jet_spd * randf_range(0.84, 1.15)
			smoke.emit(
				SmokeSystem.PUFF_FIRE,
				nx + dx * randf_range(0.0, 0.7),
				ny + SimMath.rand_signed(0.12),
				nz + dz * randf_range(0.0, 0.7),
				car.vx * 0.45 + dx * spd,
				randf_range(-0.6, 1.1),
				car.vz * 0.45 + dz * spd,
				randf_range(0.35, 0.58),
				2.35,
				randf_range(0.28, 0.46),
				0.9,
				2.6,
			)

		# Ignite any oil slick along the flame stream
		var total_ignited := 0
		var ignite_x := nx
		var ignite_z := nz
		for s_idx in FLAME_OIL_IGNITE_STEPS:
			var frac := float(s_idx + 1) / float(FLAME_OIL_IGNITE_STEPS)
			var dist_s := lerpf(2.0, max_range, frac)
			var sx := mx + aim_x * dist_s
			var sz := mz + aim_z * dist_s
			var lit := smoke.trigger_heat_at(sx, sz, FLAME_OIL_IGNITE_RADIUS, stats.vapor_blast_damage > 0.0, stats.thermal_shock)
			if lit > 0:
				if total_ignited == 0:
					ignite_x = sx
					ignite_z = sz
				total_ignited += lit
		if total_ignited > 0 and on_oil_ignite.is_valid():
			on_oil_ignite.call(ignite_x, ignite_z)

	# Occasional glowing ember sparks flying out of the burner
	if gibs != null:
		_flame_spark_timer -= dt
		if _flame_spark_timer <= 0.0:
			_flame_spark_timer = FLAME_SPARK_INTERVAL
			gibs.sparks(nx, ny, nz, 2, 14.0, car.vx * 0.5 + aim_x * 16.0, car.vz * 0.5 + aim_z * 16.0)

	# Roast & ignite all enemies inside the flame cone
	for enemy in enemies.active:
		var dx := enemy.x - mx
		var dz := enemy.z - mz
		var reach := max_range + enemy.spec.radius
		var dist_sq := dx * dx + dz * dz
		if dist_sq > reach * reach:
			continue
		var dist := sqrt(dist_sq)
		var in_cone := dist < 2.2
		if not in_cone:
			var bearing := atan2(dx, dz)
			var half_cone := stats.flame_arc + atan2(enemy.spec.radius, maxf(1.0, dist))
			in_cone = absf(SimMath.wrap_angle(bearing - flame_aim_angle)) <= half_cone
		if not in_cone:
			continue
		var falloff := lerpf(1.0, 0.72, clampf(dist / maxf(1.0, max_range), 0.0, 1.0))
		enemies.hurt(enemy, stats.flame_dps * falloff * dt)
		enemies.ignite_enemy(enemy, FLAME_BURN_LINGER * stats.compound_linger_scale)
		enemy.flinch = maxf(enemy.flinch, 0.55)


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


# Saw Blades: stats.saw_count blades circle the car at stats.saw_orbit, and
# cut every raider they pass through. Whirlwind adds a second ring further
# out, turning the other way.
func update_saws(dt: float, car: CarBody, stats: Upgrades.Stats, enemies: EnemySystem, on_saw_hit: Callable) -> void:
	_saw_trails.step(dt)
	var rings := 2 if stats.saw_outer_ring else 1
	var next_live := clampi(stats.saw_count * rings, 0, MAX_SAWS)
	for i in range(next_live, _saw_live):
		_saw_trails.release(_saw_trails_active[i])
		_saw_trails_active[i] = null
	_saw_live = 0
	if stats.saw_count <= 0:
		return
	_saw_angle = fposmod(_saw_angle + stats.saw_speed * cycle_scale * dt, TAU)
	var step := TAU / float(stats.saw_count)
	for ring in rings:
		var orbit := stats.saw_orbit * (SAW_OUTER_ORBIT if ring == 1 else 1.0)
		var base := step * 0.5 - _saw_angle if ring == 1 else _saw_angle
		for k in stats.saw_count:
			if _saw_live >= MAX_SAWS:
				return
			var angle := base + step * float(k)
			var bx := car.x + sin(angle) * orbit
			var bz := car.z + cos(angle) * orbit
			_saw_x[_saw_live] = bx
			_saw_z[_saw_live] = bz
			var by := DesertTerrain.ground_height(bx, bz) + SAW_HEIGHT
			if _saw_trails_active[_saw_live] == null:
				_saw_trails_active[_saw_live] = _saw_trails.acquire(bx, by, bz)
			else:
				_saw_trails.move(_saw_trails_active[_saw_live], bx, by, bz)
			_saw_live += 1
			enemies.all_within(bx, bz, SAW_BLADE_RADIUS, _touched)
			for enemy in _touched:
				if enemy.saw_cooldown > 0.0:
					continue
				enemy.saw_cooldown = SAW_HIT_COOLDOWN
				var damage := stats.saw_damage
				if enemy.slow_timer > 0.0:
					damage *= 1.0 + stats.sandblast
				enemies.hurt(enemy, damage)
				enemies.stagger(enemy, SAW_STAGGER)
				# Thrown outward, away from the car.
				var out_x := enemy.x - car.x
				var out_z := enemy.z - car.z
				var out_len := maxf(0.1, sqrt(out_x * out_x + out_z * out_z))
				enemy.vx += (out_x / out_len) * SAW_KNOCK
				enemy.vz += (out_z / out_len) * SAW_KNOCK
				enemy.knock_x = (out_x / out_len) * SAW_KNOCK
				enemy.knock_z = (out_z / out_len) * SAW_KNOCK
				if on_saw_hit.is_valid():
					on_saw_hit.call(enemy, bx, bz)


# Magnetic Storm: scrap collected tops the coil up.
func add_coil_charge(amount: float) -> void:
	_coil_charge = minf(1.0, _coil_charge + amount)


func update_bolts(dt: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		_bolts[i].life -= dt
		if _bolts[i].life <= 0.0:
			_bolts.remove_at(i)


# Static Coil: charges over stats.coil_interval, faster the harder the car is
# sliding (`slide`, 0..1), then arcs to the nearest raider and on from raider
# to raider for stats.coil_jumps strikes. on_arc(x, y, z) is called for each
# raider struck.
func update_coil(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	slide: float,
	on_arc: Callable,
) -> void:
	update_bolts(dt)
	if stats.coil_interval <= 0.0:
		_coil_charge = 0.0
		return
	_coil_charge += dt * cycle_scale * (1.0 + Upgrades.COIL_DRIFT_BOOST * slide) / stats.coil_interval
	if _coil_charge < 1.0:
		return

	_struck.clear()
	var raider := _nearest_unstruck(enemies, car.x, car.z, stats.coil_range)
	if raider == null:
		_coil_charge = 1.0 - COIL_RETRY
		return
	_coil_charge = 0.0
	var mast := Vector3(car.x, DesertTerrain.ground_height(car.x, car.z) + COIL_MAST_HEIGHT, car.z)
	var from := mast
	for _jump in stats.coil_jumps:
		from = _strike(raider, from, stats, enemies, on_arc)
		raider = _nearest_unstruck(enemies, raider.x, raider.z, stats.coil_range * COIL_JUMP_SHARE)
		if raider == null:
			break

	# Lightning Rod: a net is a conductor, so every netted raider in reach is struck too.
	if stats.lightning_rod:
		for enemy in enemies.active:
			if enemy.net_timer > 0.0 and not _struck.has(enemy) and _within(enemy, car.x, car.z, stats.coil_range):
				_strike(enemy, mast, stats, enemies, on_arc)

	# Thunderhead: bolts out of the sky onto raiders standing in the smoke.
	var storm := stats.coil_storm_strikes
	if storm > 0:
		for enemy in enemies.active:
			if enemy.blind_timer <= 0.0 or _struck.has(enemy) or not _within(enemy, car.x, car.z, COIL_STORM_RANGE):
				continue
			var sky := Vector3(
				enemy.x + SimMath.rand_signed(3.0),
				DesertTerrain.ground_height(enemy.x, enemy.z) + COIL_STORM_HEIGHT,
				enemy.z + SimMath.rand_signed(3.0),
			)
			_strike(enemy, sky, stats, enemies, on_arc)
			storm -= 1
			if storm <= 0:
				break


static func _within(enemy: EnemySystem.Enemy, x: float, z: float, reach: float) -> bool:
	var dx := enemy.x - x
	var dz := enemy.z - z
	var r := reach + enemy.spec.radius
	return dx * dx + dz * dz <= r * r


# The closest active enemy within `reach` of the point that is not in _struck.
func _nearest_unstruck(enemies: EnemySystem, x: float, z: float, reach: float) -> EnemySystem.Enemy:
	var best: EnemySystem.Enemy = null
	var best_sq := INF
	for enemy in enemies.active:
		var dx := enemy.x - x
		var dz := enemy.z - z
		var dist_sq := dx * dx + dz * dz
		var r := reach + enemy.spec.radius
		if dist_sq >= best_sq or dist_sq > r * r or _struck.has(enemy):
			continue
		best_sq = dist_sq
		best = enemy
	return best


# One arc from `from` onto a raider. Returns the point it landed on, where the next jump starts.
func _strike(
	enemy: EnemySystem.Enemy,
	from: Vector3,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_arc: Callable,
) -> Vector3:
	_struck.append(enemy)
	var at := Vector3(enemy.x, DesertTerrain.ground_height(enemy.x, enemy.z) + enemy.spec.height * 0.6, enemy.z)
	_add_bolt(from, at)
	if stats.em_implosion:
		var pull_r_sq := Upgrades.EM_IMPLOSION_RADIUS * Upgrades.EM_IMPLOSION_RADIUS
		for other in enemies.active:
			if other == enemy or other.ferro_timer <= 0.0:
				continue
			var pdx := enemy.x - other.x
			var pdz := enemy.z - other.z
			var pd_sq := pdx * pdx + pdz * pdz
			if pd_sq > 0.5 and pd_sq <= pull_r_sq:
				var pd := sqrt(pd_sq)
				var pull := Upgrades.EM_IMPLOSION_PULL * (1.0 - pd / Upgrades.EM_IMPLOSION_RADIUS)
				other.vx += (pdx / pd) * pull
				other.vz += (pdz / pd) * pull
				other.reel = maxf(other.reel, 0.5)
	enemies.hurt(enemy, stats.coil_damage)
	enemy.flinch = 1.0
	if stats.coil_stagger > 0.0:
		enemies.stagger(enemy, stats.coil_stagger)
	if on_arc.is_valid():
		on_arc.call(at.x, at.y, at.z)
	return at


func spawn_bolt(from: Vector3, to: Vector3) -> void:
	_add_bolt(from, to)


func _add_bolt(from: Vector3, to: Vector3) -> void:
	var bolt := Bolt.new()
	var kinks := clampi(int(ceil(from.distance_to(to) / BOLT_STEP)), 2, 9)
	bolt.points = PackedVector3Array()
	bolt.points.append(from)
	for k in range(1, kinks):
		var p := from.lerp(to, float(k) / float(kinks))
		p.x += SimMath.rand_signed(BOLT_JITTER)
		p.y += SimMath.rand_signed(BOLT_JITTER)
		p.z += SimMath.rand_signed(BOLT_JITTER)
		bolt.points.append(p)
	bolt.points.append(to)
	bolt.life = BOLT_SECONDS
	_bolts.append(bolt)


# Seeker Rockets: every stats.rocket_interval a volley leaves the roof pod,
# one rocket for each of the toughest raiders in range.
func update_rockets(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	smoke: SmokeSystem,
	on_explode: Callable,
	on_launch: Callable,
) -> void:
	_rocket_trails.step(dt)
	if stats.rocket_interval > 0.0:
		_rocket_cooldown = minf(_rocket_cooldown - dt * cycle_scale, stats.rocket_interval)
		if _rocket_cooldown <= 0.0:
			if _launch_rockets(car, stats, enemies):
				_rocket_cooldown += stats.rocket_interval
				if on_launch.is_valid():
					on_launch.call()
			else:
				_rocket_cooldown = ROCKET_RETRY
	else:
		_rocket_cooldown = 0.0

	for i in range(_rockets.size() - 1, -1, -1):
		var r := _rockets[i]
		r.life -= dt
		var blown := r.life <= 0.0
		var raider := r.target
		if raider != null and raider.life != EnemySystem.LIFE_ACTIVE:
			raider = null
			r.target = null
			r.last_dist = INF
		if raider == null:
			# Its raider is gone: look for another one nearby, else fly on.
			r.retarget_timer -= dt
			if r.retarget_timer <= 0.0:
				r.retarget_timer = ROCKET_RETARGET_INTERVAL
				r.target = enemies.first_within(r.x, r.z, ROCKET_RETARGET_RANGE)
				raider = r.target

		var want_y := DesertTerrain.ground_height(r.x, r.z) + ROCKET_CRUISE_HEIGHT
		if raider != null:
			var dx := raider.x - r.x
			var dz := raider.z - r.z
			var dist := sqrt(dx * dx + dz * dz)
			var passing := dist > r.last_dist and dist < r.radius
			if dist <= raider.spec.radius + ROCKET_HIT_PAD or passing:
				blown = true
			r.last_dist = dist
			var turn := ROCKET_TURN_RATE * dt
			r.heading += clampf(SimMath.wrap_angle(atan2(dx, dz) - r.heading), -turn, turn)
			want_y += minf(ROCKET_LOFT_MAX, dist * ROCKET_LOFT)

		if blown:
			_rocket_trails.release(r.trail)
			r.trail = null
			_rockets[i] = _rockets[_rockets.size() - 1]
			_rockets.pop_back()
			_blow_rocket(r, enemies, on_explode)
			continue

		r.speed = move_toward(r.speed, ROCKET_TOP_SPEED, ROCKET_ACCEL * dt)
		var step := r.speed * dt
		var prev_y := r.y
		r.y = SimMath.damp(r.y, want_y, ROCKET_CLIMB_RATE, dt)
		r.x += sin(r.heading) * step
		r.z += cos(r.heading) * step
		r.pitch = atan2(r.y - prev_y, maxf(0.01, step))

		_rocket_trails.move(r.trail, r.x - sin(r.heading) * 1.15, r.y, r.z - cos(r.heading) * 1.15)


# Picks a raider for each rocket of the volley, toughest first, and fires.
# Returns false, firing nothing, when no raider is in range.
func _launch_rockets(car: CarBody, stats: Upgrades.Stats, enemies: EnemySystem) -> bool:
	_struck.clear()
	for _n in stats.rocket_count:
		var best: EnemySystem.Enemy = null
		for enemy in enemies.active:
			var lock_range := ROCKET_RANGE * 1.4 if (stats.magnetized and enemy.ferro_timer > 0.0) else ROCKET_RANGE
			if (best == null or enemy.hp > best.hp) and _within(enemy, car.x, car.z, lock_range) and not _struck.has(enemy):
				best = enemy
		if best == null:
			break
		_struck.append(best)
	if _struck.is_empty():
		return false

	var count := stats.rocket_count
	var base_y := DesertTerrain.ground_height(car.x, car.z) + ROCKET_LAUNCH_HEIGHT
	for n in count:
		if _rockets.size() >= MAX_ROCKETS:
			break
		var raider := _struck[n % _struck.size()]
		var fan := 0.0 if count == 1 else (float(n) / float(count - 1) - 0.5) * ROCKET_FAN * float(count - 1)
		var r := Rocket.new()
		r.x = car.x
		r.y = base_y
		r.z = car.z
		r.heading = atan2(raider.x - car.x, raider.z - car.z) + fan
		r.speed = ROCKET_LAUNCH_SPEED + car.speed * 0.5
		r.life = ROCKET_LIFE
		r.target = raider
		r.trail = _rocket_trails.acquire(r.x - sin(r.heading) * 1.15, r.y, r.z - cos(r.heading) * 1.15)
		r.radius = stats.rocket_radius
		r.damage = stats.rocket_damage
		r.direct = stats.rocket_direct
		r.ignite = stats.rocket_ignite
		_rockets.append(r)
	return true


func _blow_rocket(r: Rocket, enemies: EnemySystem, on_explode: Callable) -> void:
	var raider := r.target
	# Tankbuster: the raider it was sent at takes the warhead itself as well as the blast.
	if r.direct > 1.0 and raider != null and raider.life == EnemySystem.LIFE_ACTIVE and _within(raider, r.x, r.z, r.radius):
		enemies.hurt(raider, r.damage * (r.direct - 1.0))
	# Lit before the blast lands, so what the blast kills dies burning.
	if r.ignite:
		enemies.ignite_area(r.x, r.z, r.radius, ROCKET_BURN_SECONDS)
	if on_explode.is_valid():
		on_explode.call(r.x, r.z, r.radius, r.damage)


func _update_mines(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_explode: Callable,
	on_mine_drop: Callable,
) -> void:
	if stats.mine_interval > 0.0:
		_mine_cooldown = minf(_mine_cooldown - dt * cycle_scale, stats.mine_interval)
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
			if m.seek > 0.0:
				_roll_mine_at_raider(m, dt, enemies)
			m.vx *= drag
			m.vz *= drag
			m.x += m.vx * dt
			m.z += m.vz * dt
			m.y = DesertTerrain.ground_height(m.x, m.z)

		var triggered := m.fuse <= 0.0
		if not triggered:
			triggered = enemies.first_within(m.x, m.z, m.trigger) != null

		if triggered:
			_mines[i] = _mines[_mines.size() - 1]
			_mines.pop_back()
			if on_explode.is_valid():
				on_explode.call(m.x, m.z, m.radius, m.damage)


func _roll_mine_at_raider(m: Mine, dt: float, enemies: EnemySystem) -> void:
	m.seek_timer -= dt
	if m.seek_timer <= 0.0:
		m.seek_timer = MINE_SEEK_INTERVAL
		m.target = enemies.first_within(m.x, m.z, m.seek)
	var raider := m.target
	if raider == null or raider.life != EnemySystem.LIFE_ACTIVE:
		return
	var dx := raider.x - m.x
	var dz := raider.z - m.z
	var dist := sqrt(dx * dx + dz * dz)
	if dist < 0.1:
		return
	m.vx += (dx / dist) * MINE_SEEK_ACCEL * dt
	m.vz += (dz / dist) * MINE_SEEK_ACCEL * dt
	m.yaw += MINE_SEEK_SPIN * dt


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
		m.trigger = stats.mine_trigger
		m.seek = stats.mine_seek_range
		m.seek_timer = randf() * MINE_SEEK_INTERVAL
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
	_grenade_trails.step(dt)
	if stats.grenade_interval > 0.0:
		_grenade_cooldown = minf(_grenade_cooldown - dt * cycle_scale, stats.grenade_interval)
		if _grenade_cooldown <= 0.0:
			_grenade_cooldown += stats.grenade_interval
			_spawn_grenades(car, stats)
			if on_grenade_toss.is_valid():
				on_grenade_toss.call()
	else:
		_grenade_cooldown = 0.0

	var air_drag := exp(-GRENADE_AIR_DRAG * dt)
	var ground_drag := exp(-GRENADE_SLIDE_FRICTION * dt)
	var pending_clusters: Array[Grenade] = []

	for i in range(_grenades.size() - 1, -1, -1):
		var g := _grenades[i]
		var clearance := GRENADE_CLEARANCE * g.scale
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

			var fl := DesertTerrain.ground_height(g.x, g.z) + clearance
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
				g.pitch += (spd / clearance) * dt
			else:
				g.spin_yaw *= exp(-4.0 * dt)
				g.yaw += g.spin_yaw * dt
			g.y = DesertTerrain.ground_height(g.x, g.z) + clearance

		if world != null and world.resolve(g, GRENADE_PHYS_RADIUS * g.scale, _contact).hit:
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
				var collide_r := GRENADE_COLLIDE_RADIUS * g.scale
				var kicked := false
				var kicker := enemies.first_within(g.x, g.z, collide_r)
				if kicker != null:
					kicked = _try_kick_grenade_by_circle(g, kicker.x, kicker.z, kicker.vx, kicker.vz, kicker.spec.radius, on_grenade_kick)
				if not kicked:
					kicked = _try_kick_grenade_by_enemies(g, enemies.wrecks, on_grenade_kick)
				if not kicked and g.age > GRENADE_PLAYER_GRACE:
					_try_kick_grenade_by_circle(g, car.x, car.z, car.vx, car.vz, 1.45, on_grenade_kick)

		_grenade_trails.move(g.trail, g.x, g.y + 0.25 * g.scale, g.z)
		if g.fuse <= 0.0:
			_grenade_trails.release(g.trail)
			g.trail = null
			_grenades[i] = _grenades[_grenades.size() - 1]
			_grenades.pop_back()
			if on_explode.is_valid():
				on_explode.call(g.x, g.z, g.radius, g.damage)
			if not g.is_submunition and g.cluster_count > 0:
				pending_clusters.append(g)

	for parent in pending_clusters:
		_spawn_cluster_bomblets(parent)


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
		g.is_submunition = false
		g.cluster_count = stats.cluster_count
		g.cluster_radius = stats.cluster_radius
		g.cluster_damage = stats.cluster_damage
		g.scale = CLUSTER_PARENT_SCALE if stats.cluster_count > 0 else 1.0
		g.trail = _grenade_trails.acquire(g.x, g.y + 0.25 * g.scale, g.z, g.scale)
		_grenades.append(g)


func _spawn_cluster_bomblets(parent: Grenade) -> void:
	var count := parent.cluster_count
	var base_angle := randf() * TAU
	var gnd := DesertTerrain.ground_height(parent.x, parent.z)
	var launch_y := maxf(parent.y, gnd + 0.55)
	for k in count:
		if _grenades.size() >= MAX_GRENADES:
			break
		var angle := base_angle + (float(k) / float(count)) * TAU + SimMath.rand_signed(0.28)
		var out_spd := randf_range(6.8, 10.8)
		var b := Grenade.new()
		b.x = parent.x + sin(angle) * 0.45
		b.z = parent.z + cos(angle) * 0.45
		b.y = launch_y
		b.vx = parent.vx * 0.18 + sin(angle) * out_spd
		b.vz = parent.vz * 0.18 + cos(angle) * out_spd
		b.vy = randf_range(7.2, 10.6)
		b.yaw = angle
		b.pitch = randf() * TAU
		b.roll = randf() * TAU
		b.spin_yaw = SimMath.rand_signed(18.0)
		b.spin_pitch = randf_range(12.0, 20.0) * (-1.0 if randf() < 0.5 else 1.0)
		b.spin_roll = SimMath.rand_signed(18.0)
		b.mode = MODE_AIR
		var fuse := randf_range(Upgrades.CLUSTER_FUSE_MIN, Upgrades.CLUSTER_FUSE_MAX)
		b.fuse = fuse
		b.max_fuse = fuse
		b.age = 0.0
		b.radius = parent.cluster_radius
		b.damage = parent.cluster_damage
		b.kick_cooldown = 0.14
		b.is_submunition = true
		b.scale = CLUSTER_BOMBLET_SCALE
		b.trail = _grenade_trails.acquire(b.x, b.y + 0.25 * b.scale, b.z, b.scale)
		b.cluster_count = 0
		b.cluster_radius = 0.0
		b.cluster_damage = 0.0
		_grenades.append(b)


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
	var reach := c_radius + GRENADE_COLLIDE_RADIUS * g.scale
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


func _init_net_topology() -> void:
	# Circular-clipped square rope net (ix^2 + iz^2 <= NET_GRID_R^2 -> 81 nodes):
	# 53 interior square-grid intersections + 28 perimeter nodes projected onto r = 1.0,
	# with 12 symmetric weighted iron anchors around the circular border rope.
	var grid_id: Dictionary = {}
	var coords: Array[Vector2i] = []
	var r_sq := NET_GRID_R * NET_GRID_R
	for iz in range(-NET_GRID_R, NET_GRID_R + 1):
		for ix in range(-NET_GRID_R, NET_GRID_R + 1):
			if ix * ix + iz * iz <= r_sq:
				var cell := Vector2i(ix, iz)
				grid_id[cell] = coords.size()
				coords.append(cell)

	_net_node_count = coords.size()
	_net_center_idx = int(grid_id[Vector2i.ZERO])
	_net_rest_xz = PackedVector2Array()
	_net_rest_xz.resize(_net_node_count)
	_net_inv_mass = PackedFloat32Array()
	_net_inv_mass.resize(_net_node_count)
	_net_air_drag = PackedFloat32Array()
	_net_air_drag.resize(_net_node_count)
	_net_is_perim = PackedByteArray()
	_net_is_perim.resize(_net_node_count)

	var perim_pairs: Array[Array] = []
	var interior_list: Array[int] = []
	var weight_list: Array[int] = []
	var step := 1.0 / float(NET_GRID_R)
	var total_mass := 0.0
	var total_mass_drag := 0.0

	for j in _net_node_count:
		var cell := coords[j]
		var ix := cell.x
		var iz := cell.y
		var on_perim := (
			not grid_id.has(Vector2i(ix + 1, iz))
			or not grid_id.has(Vector2i(ix - 1, iz))
			or not grid_id.has(Vector2i(ix, iz + 1))
			or not grid_id.has(Vector2i(ix, iz - 1))
		)
		var is_weight := (
			absi(ix) == NET_GRID_R
			or absi(iz) == NET_GRID_R
			or (absi(ix) == 4 and absi(iz) == 2)
			or (absi(ix) == 2 and absi(iz) == 4)
		)
		var mass := 0.65
		var drag := 1.55
		if on_perim:
			var pos := Vector2(float(ix), float(iz)).normalized()
			_net_rest_xz[j] = pos
			_net_is_perim[j] = 1
			mass = 2.40 if is_weight else 1.85
			drag = 0.45
			perim_pairs.append([atan2(pos.x, pos.y), j])
			if is_weight:
				weight_list.append(j)
		else:
			_net_rest_xz[j] = Vector2(float(ix) * step, float(iz) * step)
			_net_is_perim[j] = 0
			interior_list.append(j)
		_net_inv_mass[j] = 1.0 / mass
		_net_air_drag[j] = drag
		total_mass += mass
		total_mass_drag += mass * drag

	_net_eff_drag = total_mass_drag / maxf(0.001, total_mass)

	perim_pairs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_net_perim_idx = PackedInt32Array()
	for pair in perim_pairs:
		_net_perim_idx.append(int(pair[1]))

	_net_interior_idx = PackedInt32Array()
	for idx in interior_list:
		_net_interior_idx.append(idx)

	_net_weight_idx = PackedInt32Array()
	_net_weight_inner_idx = PackedInt32Array()
	for w_idx in weight_list:
		_net_weight_idx.append(w_idx)
		var w_pos := _net_rest_xz[w_idx]
		var best_in := _net_center_idx
		var best_d_sq := INF
		for in_idx in interior_list:
			var d_sq := w_pos.distance_squared_to(_net_rest_xz[in_idx])
			if d_sq < best_d_sq:
				best_d_sq = d_sq
				best_in = in_idx
		_net_weight_inner_idx.append(best_in)

	_net_cord_a = PackedInt32Array()
	_net_cord_b = PackedInt32Array()
	_net_cord_rest = PackedFloat32Array()
	_net_cord_kind = PackedByteArray()

	var added: Dictionary = {}
	var pcount := _net_perim_idx.size()
	for k in pcount:
		var a := _net_perim_idx[k]
		var b := _net_perim_idx[(k + 1) % pcount]
		var key := mini(a, b) * 512 + maxi(a, b)
		if not added.has(key):
			added[key] = true
			_add_net_cord(a, b, 0) # heavy braided outer perimeter rope

	for j in _net_node_count:
		var cell := coords[j]
		var right_cell := Vector2i(cell.x + 1, cell.y)
		if grid_id.has(right_cell):
			var b := int(grid_id[right_cell])
			var key := mini(j, b) * 512 + maxi(j, b)
			if not added.has(key):
				added[key] = true
				_add_net_cord(j, b, 1) # warp rope
		var fwd_cell := Vector2i(cell.x, cell.y + 1)
		if grid_id.has(fwd_cell):
			var b := int(grid_id[fwd_cell])
			var key := mini(j, b) * 512 + maxi(j, b)
			if not added.has(key):
				added[key] = true
				_add_net_cord(j, b, 2) # weft rope

	_net_visible_cord_count = _net_cord_a.size()

	# Stretch-only invisible shear diagonals across interior squares keep the woven grid circular in flight
	# while allowing the ropes to fold freely over 3D vehicles on landing.
	for j in _net_node_count:
		var cell := coords[j]
		var c10 := Vector2i(cell.x + 1, cell.y)
		var c01 := Vector2i(cell.x, cell.y + 1)
		var c11 := Vector2i(cell.x + 1, cell.y + 1)
		if grid_id.has(c10) and grid_id.has(c01) and grid_id.has(c11):
			var a: int
			var b: int
			if ((cell.x + cell.y) & 1) == 0:
				a = j
				b = int(grid_id[c11])
			else:
				a = int(grid_id[c10])
				b = int(grid_id[c01])
			var key := mini(a, b) * 512 + maxi(a, b)
			if not added.has(key):
				added[key] = true
				_add_net_cord(a, b, 3)


func _add_net_cord(a: int, b: int, kind: int) -> void:
	_net_cord_a.append(a)
	_net_cord_b.append(b)
	_net_cord_rest.append(_net_rest_xz[a].distance_to(_net_rest_xz[b]))
	_net_cord_kind.append(kind)


func _point_in_net_polygon(n: Net, px: float, pz: float) -> bool:
	var count := _net_perim_idx.size()
	if count < 3:
		return false
	var inside := false
	var prev := n.pos[_net_perim_idx[count - 1]]
	for k in count:
		var curr := n.pos[_net_perim_idx[k]]
		if (curr.z > pz) != (prev.z > pz):
			var x_int := (prev.x - curr.x) * (pz - curr.z) / (prev.z - curr.z) + curr.x
			if px < x_int:
				inside = not inside
		prev = curr
	return inside


func _enemy_under_net(n: Net, e: EnemySystem.Enemy) -> bool:
	var dx := e.x - n.x
	var dz := e.z - n.z
	var max_r := n.live_radius + e.spec.half_length
	if dx * dx + dz * dz > max_r * max_r:
		return false
	if _point_in_net_polygon(n, e.x, e.z):
		return true
	if e.spec.half_length > 1.0:
		var efx := sin(e.heading)
		var efz := cos(e.heading)
		var probe := e.spec.half_length * 0.55
		if _point_in_net_polygon(n, e.x + efx * probe, e.z + efz * probe):
			return true
		if _point_in_net_polygon(n, e.x - efx * probe, e.z - efz * probe):
			return true
	return false


func _snare_enemies_under_net(n: Net, enemies: EnemySystem, initial_impact: bool) -> int:
	if n.hold_timer <= 0.0:
		return 0
	var caught := 0
	for e in n.near_enemies:
		if e.life != EnemySystem.LIFE_ACTIVE:
			continue
		if _enemy_under_net(n, e):
			if enemies.snare_enemy(e, n.hold_timer, initial_impact):
				caught += 1
	return caught


func update_nets(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_net_launch: Callable = Callable(),
	on_net_land: Callable = Callable(),
	on_net_pop: Callable = Callable(),
) -> void:
	if stats.net_interval > 0.0 and stats.net_radius > 0.0:
		_net_cooldown = maxf(0.0, _net_cooldown - dt * cycle_scale)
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
		n.age += dt

		if n.mode == NET_MODE_PELLET:
			n.flight_time += dt
			var step_t := minf(n.flight_time, n.flight_duration)
			var vx := n.pellet_vx
			var vz := n.pellet_vz
			var vy := n.pellet_vy - NET_PELLET_GRAVITY * step_t
			n.x = n.start_x + vx * step_t
			n.y = n.start_y + n.pellet_vy * step_t - 0.5 * NET_PELLET_GRAVITY * step_t * step_t
			n.z = n.start_z + vz * step_t
			var hspd := sqrt(vx * vx + vz * vz)
			n.pellet_yaw = atan2(vx, vz)
			n.pellet_pitch = -atan2(vy, maxf(0.1, hspd)) + n.age * 4.5
			n.pellet_roll = n.age * 11.0 + n.flutter_seed
			if n.flight_time >= n.flight_duration:
				var rem_dt := n.flight_time - n.flight_duration
				n.x = n.pop_x
				n.y = n.pop_y
				n.z = n.pop_z
				n.pellet_vy = vy
				n.mode = NET_MODE_EXPAND
				n.expand_time = 0.0
				_deploy_net_from_pellet(n)
				if on_net_pop.is_valid():
					on_net_pop.call(n.x, n.y, n.z)
				if rem_dt > 0.0001:
					n.expand_time += rem_dt
					_step_net_physics(n, rem_dt, enemies)
			continue

		var touch := _step_net_physics(n, dt, enemies)
		var veh_hits: int = touch.x
		var ground_hits: int = touch.y

		if n.mode == NET_MODE_EXPAND:
			n.expand_time += dt
			if (
				(n.expand_time >= n.expand_duration * 0.62 and n.live_radius >= n.radius * 0.78 and (veh_hits >= 2 or ground_hits >= 8))
				or (n.expand_time >= n.expand_duration * 0.85 and (veh_hits >= 1 or ground_hits >= 6))
				or n.expand_time >= n.expand_duration + 0.30
			):
				n.mode = NET_MODE_GROUND
				n.hold_timer = n.duration
				n.max_hold = n.duration
				var caught := _snare_enemies_under_net(n, enemies, true)
				if on_net_land.is_valid():
					on_net_land.call(n.x, n.z, maxf(1.5, n.live_radius), caught)
		else:
			n.hold_timer -= dt
			if n.hold_timer > 0.0:
				_snare_enemies_under_net(n, enemies, false)
			else:
				_nets[i] = _nets[_nets.size() - 1]
				_nets.pop_back()


func _step_net_physics(n: Net, dt: float, enemies: EnemySystem) -> Vector2i:
	if dt <= 0.0001:
		return Vector2i.ZERO

	# Gather nearby vehicles (active raiders + wrecks) once per net for fast 3D OBB draping & rendering
	n.near_enemies.clear()
	_net_near_efx.clear()
	_net_near_efz.clear()
	_net_near_gnd.clear()
	_net_near_top_y.clear()
	_net_near_hl.clear()
	_net_near_hw.clear()
	_net_near_cr.clear()
	var broad_r := n.radius + 7.5
	var broad_sq := broad_r * broad_r
	for list in [enemies.active, enemies.wrecks]:
		for e: EnemySystem.Enemy in list:
			var dx := e.x - n.x
			var dz := e.z - n.z
			if dx * dx + dz * dz <= broad_sq:
				var spec := e.spec
				var gnd := DesertTerrain.ground_height(e.x, e.z)
				var veh_h := 0.75 if (e.life == EnemySystem.LIFE_WRECK and spec.kind == "bike") else spec.height
				var hl := spec.half_length + NET_OBB_PAD
				var hw := spec.half_width + NET_OBB_PAD
				n.near_enemies.append(e)
				_net_near_efx.append(sin(e.heading))
				_net_near_efz.append(cos(e.heading))
				_net_near_gnd.append(gnd)
				_net_near_top_y.append(gnd + veh_h + NET_ROOF_CLEARANCE)
				_net_near_hl.append(hl)
				_net_near_hw.append(hw)
				_net_near_cr.append(sqrt(hl * hl + hw * hw))

	var steps := 2 if dt > 0.024 else 1
	var sub_dt := dt / float(steps)
	var ground_damp := exp(-12.0 * sub_dt)
	var settled_damp := exp(-8.5 * sub_dt)
	var airborne := n.mode == NET_MODE_EXPAND
	var near_count := n.near_enemies.size()
	var collide_vehicles := n.mode == NET_MODE_GROUND or n.expand_time >= n.expand_duration * 0.35
	var cord_count := _net_cord_a.size()
	var vis_cord_count := _net_visible_cord_count
	var node_count := _net_node_count

	var total_veh_hits := 0
	var total_ground_hits := 0

	for _step in steps:
		# 1. Integrate forces & predict joint positions
		for j in node_count:
			var v := n.vel[j]
			v.y -= NET_GRAVITY * sub_dt
			if airborne:
				v *= exp(-_net_air_drag[j] * sub_dt)
				# Subtle aerodynamic ripple on lightweight interior rope webbing
				if _net_is_perim[j] == 0:
					var ph := n.age * 13.0 + float(j) * 1.15 + n.flutter_seed
					v.x += sin(ph) * 3.2 * sub_dt
					v.z += cos(ph * 0.87) * 3.2 * sub_dt
					v.y += sin(ph * 1.31) * 2.4 * sub_dt
			else:
				# Damp horizontal drift once landed while letting nodes keep collapsing onto roofs & sand
				v.x *= settled_damp
				v.z *= settled_damp
				v.y *= exp(-0.85 * sub_dt)
			n.prev_pos[j] = n.pos[j]
			n.pos[j] += v * sub_dt
			n.on_ground[j] = 0
			n.hit_mode[j] = 0
			n.hit_vx[j] = 0.0
			n.hit_vz[j] = 0.0

		# 2. Position-Based Dynamics constraint iterations (stretch-only ropes + 3D vehicle & terrain collisions)
		for _iter in NET_SOLVER_ITERS:
			for c in cord_count:
				var a := _net_cord_a[c]
				var b := _net_cord_b[c]
				var pa := n.pos[a]
				var pb := n.pos[b]
				var delta := pb - pa
				var d_sq := delta.length_squared()
				var rest := _net_cord_rest[c] * n.radius
				var max_sq := rest * rest
				if d_sq > max_sq:
					var d := sqrt(d_sq)
					var wa := _net_inv_mass[a]
					var wb := _net_inv_mass[b]
					var corr := (d - rest) / (d * (wa + wb))
					n.pos[a] = pa + delta * (corr * wa)
					n.pos[b] = pb - delta * (corr * wb)
				elif c < vis_cord_count:
					var min_d := rest * 0.18
					if d_sq < min_d * min_d and d_sq > 0.000001:
						var d := sqrt(d_sq)
						var wa := _net_inv_mass[a]
						var wb := _net_inv_mass[b]
						var corr := (min_d - d) * 0.18 / (d * (wa + wb))
						n.pos[a] = pa - delta * (corr * wa)
						n.pos[b] = pb + delta * (corr * wb)

			# Collide every joint against 3D enemy vehicle hulls (roof-first draping) and desert terrain
			for j in node_count:
				var p := n.pos[j]
				var prev_y := n.prev_pos[j].y
				var is_perim := _net_is_perim[j] == 1
				if collide_vehicles:
					for ei in near_count:
						var e := n.near_enemies[ei]
						var dx := p.x - e.x
						var dz := p.z - e.z
						var cr := _net_near_cr[ei]
						if dx * dx + dz * dz > cr * cr:
							continue
						var efx := _net_near_efx[ei]
						var efz := _net_near_efz[ei]
						var local_f := dx * efx + dz * efz
						var local_r := dx * efz - dz * efx
						var hl := _net_near_hl[ei]
						var hw := _net_near_hw[ei]
						if absf(local_f) >= hl or absf(local_r) >= hw:
							continue
						var top_y := _net_near_top_y[ei]
						if p.y >= top_y:
							continue
						var pen_top := top_y - p.y
						var pen_f := hl - absf(local_f)
						var pen_r := hw - absf(local_r)
						# Interior rope webbing always lifts OVER the vehicle roof so the net covers caught raiders;
						# heavy outer rim nodes drape over roofs too unless clearly falling along an outer flank.
						if not is_perim or prev_y >= top_y - 0.85 or pen_top <= minf(pen_f, pen_r) * 1.65:
							p.y = top_y
							n.hit_mode[j] = 2
							n.hit_vx[j] = e.vx
							n.hit_vz[j] = e.vz
						else:
							if pen_f < pen_r:
								local_f = hl if local_f >= 0.0 else -hl
							else:
								local_r = hw if local_r >= 0.0 else -hw
							p.x = e.x + local_f * efx + local_r * efz
							p.z = e.z + local_f * efz - local_r * efx
							if n.hit_mode[j] == 0:
								n.hit_mode[j] = 1
								n.hit_vx[j] = e.vx
								n.hit_vz[j] = e.vz

				var gnd_y := DesertTerrain.ground_height(p.x, p.z) + (0.16 if is_perim else 0.10)
				if p.y < gnd_y:
					p.y = gnd_y
					n.on_ground[j] = 1
				n.pos[j] = p

		# 3. Derive velocities with strong roof-snag friction on vehicles & sand friction on terrain
		total_veh_hits = 0
		total_ground_hits = 0
		for j in node_count:
			var v := (n.pos[j] - n.prev_pos[j]) / sub_dt
			var spd_sq := v.length_squared()
			if spd_sq > NET_MAX_NODE_SPEED * NET_MAX_NODE_SPEED:
				v *= NET_MAX_NODE_SPEED / sqrt(spd_sq)
			var hm := n.hit_mode[j]
			if hm == 2:
				total_veh_hits += 1
				v.x = lerpf(v.x, n.hit_vx[j], 0.85)
				v.z = lerpf(v.z, n.hit_vz[j], 0.85)
				v.y = minf(v.y, 0.0)
			elif hm == 1:
				total_veh_hits += 1
				v.x = lerpf(v.x, n.hit_vx[j], 0.45)
				v.z = lerpf(v.z, n.hit_vz[j], 0.45)
			if n.on_ground[j] == 1:
				total_ground_hits += 1
				v.x *= ground_damp
				v.z *= ground_damp
				v.y = maxf(0.0, v.y) * 0.05
			n.vel[j] = v

	# Update live centroid and actual outer perimeter radius
	var sum := Vector3.ZERO
	for j in node_count:
		sum += n.pos[j]
	var center := sum / float(node_count)
	n.x = center.x
	n.y = center.y
	n.z = center.z
	var max_r_sq := 0.0
	for k in _net_perim_idx.size():
		var pp := n.pos[_net_perim_idx[k]]
		var rdx := pp.x - center.x
		var rdz := pp.z - center.z
		var d_sq := rdx * rdx + rdz * rdz
		if d_sq > max_r_sq:
			max_r_sq = d_sq
	n.live_radius = sqrt(max_r_sq)
	return Vector2i(total_veh_hits, total_ground_hits)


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

	# Compute cluster centroid, tallest target roof, and average velocity of un-netted enemies in the group
	var sum_x := 0.0
	var sum_z := 0.0
	var cluster_count := 0
	var free_vx := 0.0
	var free_vz := 0.0
	var free_count := 0
	var max_target_h := best.spec.height
	for other in enemies.active:
		var reach := net_r + other.spec.radius
		var dx := other.x - best.x
		var dz := other.z - best.z
		if dx * dx + dz * dz <= reach * reach:
			sum_x += other.x
			sum_z += other.z
			cluster_count += 1
			max_target_h = maxf(max_target_h, other.spec.height)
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
	var pellet_t := clampf((dist * NET_POP_FRAC) / NET_PELLET_SPEED, NET_PELLET_MIN_TIME, NET_PELLET_MAX_TIME)
	var expand_t := clampf(NET_EXPAND_MIN_TIME + dist * 0.006, NET_EXPAND_MIN_TIME, NET_EXPAND_MAX_TIME)
	var lead_t := pellet_t + expand_t

	var lead_x := 0.0
	var lead_z := 0.0
	if free_count > 0:
		lead_x = (free_vx / float(free_count)) * lead_t * NET_LEAD_FACTOR
		lead_z = (free_vz / float(free_count)) * lead_t * NET_LEAD_FACTOR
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
	pellet_t = clampf((flight_dist * NET_POP_FRAC) / NET_PELLET_SPEED, NET_PELLET_MIN_TIME, NET_PELLET_MAX_TIME)
	expand_t = clampf(NET_EXPAND_MIN_TIME + flight_dist * 0.006, NET_EXPAND_MIN_TIME, NET_EXPAND_MAX_TIME)
	if max_target_h > 2.2:
		expand_t = minf(NET_EXPAND_MAX_TIME + 0.06, expand_t + (max_target_h - 2.2) * 0.03)
	net_aim_angle = atan2(flight_dx, flight_dz)

	# Pop mid-arc (45% of the way to target) so the net visibly blossoms & glides onto the enemies.
	var origin_y := sy + 0.35
	var px := lerpf(sx, tx, NET_POP_FRAC)
	var pz := lerpf(sz, tz, NET_POP_FRAC)
	var land_y := DesertTerrain.ground_height(tx, tz) + 0.35 + maxf(0.0, max_target_h - 2.6) * 0.35
	var pop_ground := maxf(DesertTerrain.ground_height(px, pz), DesertTerrain.ground_height(tx, tz))
	var py := maxf(origin_y + 1.15, pop_ground + maxf(3.25, max_target_h + 1.35))
	var pvx := (px - sx) / maxf(0.05, pellet_t)
	var pvz := (pz - sz) / maxf(0.05, pellet_t)
	var pvy := ((py - origin_y) + 0.5 * NET_PELLET_GRAVITY * pellet_t * pellet_t) / maxf(0.05, pellet_t)

	var n := Net.new()
	n.start_x = sx
	n.start_y = origin_y
	n.start_z = sz
	n.x = sx
	n.y = origin_y
	n.z = sz
	n.target_x = tx
	n.target_y = land_y
	n.target_z = tz
	n.pop_x = px
	n.pop_y = py
	n.pop_z = pz
	n.pellet_vx = pvx
	n.pellet_vy = pvy
	n.pellet_vz = pvz
	n.pellet_yaw = net_aim_angle
	n.pellet_pitch = -atan2(pvy, maxf(0.1, sqrt(pvx * pvx + pvz * pvz)))
	n.pellet_roll = 0.0
	n.flight_time = 0.0
	n.flight_duration = pellet_t
	n.expand_time = 0.0
	n.expand_duration = expand_t
	n.max_target_h = max_target_h
	n.radius = stats.net_radius
	n.live_radius = 0.52
	n.duration = stats.net_duration
	n.hold_timer = 0.0
	n.max_hold = stats.net_duration
	n.age = 0.0
	n.flutter_seed = randf() * TAU
	n.mode = NET_MODE_PELLET

	if _nets.size() >= MAX_NETS:
		_nets.remove_at(0)
	_nets.append(n)
	return n


func _deploy_net_from_pellet(n: Net) -> void:
	var node_count := _net_node_count
	n.pos = PackedVector3Array()
	n.pos.resize(node_count)
	n.prev_pos = PackedVector3Array()
	n.prev_pos.resize(node_count)
	n.vel = PackedVector3Array()
	n.vel.resize(node_count)
	n.on_ground = PackedByteArray()
	n.on_ground.resize(node_count)
	n.hit_mode = PackedByteArray()
	n.hit_mode.resize(node_count)
	n.hit_vx = PackedFloat32Array()
	n.hit_vx.resize(node_count)
	n.hit_vz = PackedFloat32Array()
	n.hit_vz.resize(node_count)

	# Compute exact drag-compensated glide velocity from the mid-air pop point to the target landing point
	# so the blossoming canopy sails smoothly forward and drops dead-center over the enemies.
	var k := _net_eff_drag
	var expand_t := maxf(0.25, n.expand_duration)
	var df := (1.0 - exp(-k * expand_t)) / k
	var g_over_k := NET_GRAVITY / k
	var base_vx := (n.target_x - n.x) / maxf(0.05, df)
	var base_vz := (n.target_z - n.z) / maxf(0.05, df)
	var base_vy := ((n.target_y - n.y) + g_over_k * expand_t) / maxf(0.05, df) - g_over_k
	var base_vel := Vector3(base_vx, base_vy, base_vz)

	# Unfurl gracefully over ~84% of the glide so the woven rope canopy clearly opens in mid-air.
	var bundle_r := 0.52
	var exp_t := expand_t * 0.84
	var exp_drag := (1.0 - exp(-k * exp_t)) / k
	var expand_rate := (n.radius - bundle_r) * 1.02 / maxf(0.14, exp_drag)

	# Present the net face slightly banked into the arc with organic spin so the weave reads cleanly.
	var pop_basis := Basis.from_euler(Vector3(
		-0.14 + randf_range(-0.05, 0.05),
		n.pellet_yaw + randf_range(-0.55, 0.55),
		randf_range(-0.10, 0.10),
	), EULER_ORDER_YXZ)
	var spin_sign := 1.0 if randf() < 0.5 else -1.0
	var omega := Vector3(
		randf_range(-0.12, 0.12),
		spin_sign,
		randf_range(-0.12, 0.12),
	).normalized() * randf_range(2.2, 3.3)
	var origin := Vector3(n.x, n.y, n.z)

	for j in node_count:
		var rest := _net_rest_xz[j]
		var r_norm := minf(1.0, rest.length())
		var dir3 := pop_basis * Vector3(rest.x, 0.0, rest.y)
		var p := origin + dir3 * bundle_r
		# Graceful parachute billow: interior webbing domes gently upward while heavy iron weights lead slightly down.
		var billow_y := lerpf(0.95, -0.35, r_norm * r_norm)
		p.y += lerpf(0.14, -0.04, r_norm)
		var expand_v := dir3 * expand_rate
		var spin_v := omega.cross(dir3 * (n.radius * 0.24))
		var v := base_vel + expand_v + spin_v + Vector3(0.0, billow_y, 0.0)
		v += Vector3(SimMath.rand_signed(0.45), SimMath.rand_signed(0.55), SimMath.rand_signed(0.45))
		n.pos[j] = p
		n.prev_pos[j] = p
		n.vel[j] = v
	n.live_radius = bundle_r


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
	_mine_halo_batch.begin()
	for m in _mines:
		_mine_batch.push(m.x, m.y, m.z, m.yaw, 0.0, 0.0, 1.0, 1.0, 1.0)
		var urgency := 1.0 - clampf(m.fuse / maxf(0.01, m.max_fuse), 0.0, 1.0)
		var rate := lerpf(4.0, 22.0, urgency * urgency)
		var blink := 0.5 + 0.5 * sin(time_s * rate * PI)
		var sc := 0.95 + 0.65 * blink
		_mine_beacon_batch.push(m.x, m.y, m.z, m.yaw, 0.0, 0.0, sc, sc, sc)
		var col := Color(0.65, 0.10, 0.06).lerp(Color(1.0, 0.58, 0.22), blink)
		_mine_beacon_batch.tint(col)
		var halo_diam := maxf(2.6, m.trigger * 1.45)
		var halo_intensity := 0.92 if m.mode == MODE_GROUND else 0.45
		var halo_y := DesertTerrain.ground_height(m.x, m.z) + 0.34
		_mine_halo_batch.push(m.x, halo_y, m.z, 0.0, 0.0, 0.0, halo_diam, 1.0, halo_diam)
		_mine_halo_batch.tint(Color(fposmod(m.yaw / TAU, 1.0), halo_intensity, 0.0, 1.0))
	_mine_batch.commit()
	_mine_beacon_batch.commit()
	_mine_halo_batch.commit()

	_grenade_batch.begin()
	_grenade_spark_batch.begin()
	for g in _grenades:
		var gs := g.scale
		_grenade_batch.push(g.x, g.y, g.z, g.yaw, g.pitch, g.roll, gs, gs, gs)
		var urgency := 1.0 - clampf(g.fuse / maxf(0.01, g.max_fuse), 0.0, 1.0)
		var flash := 0.5 + 0.5 * sin(time_s * lerpf(10.0, 34.0, urgency) * PI)
		var sc := (0.9 + 0.95 * flash) * gs
		_grenade_spark_batch.push(g.x, g.y, g.z, g.yaw, g.pitch, g.roll, sc, sc, sc)
		var base_col := Color(1.0, 0.28, 0.08) if g.is_submunition else Color(1.0, 0.45, 0.12)
		var col := base_col.lerp(Color(1.0, 0.98, 0.78), flash)
		_grenade_spark_batch.tint(col)
	_grenade_batch.commit()
	_grenade_spark_batch.commit()

	_net_pellet_batch.begin()
	_net_cord_batch.begin()
	_net_weight_batch.begin()
	_net_knot_batch.begin()
	var vis_cord_count := _net_visible_cord_count
	var interior_count := _net_interior_idx.size()
	var weight_count := _net_weight_idx.size()
	for n in _nets:
		if n.mode == NET_MODE_PELLET:
			_net_pellet_batch.push(n.x, n.y, n.z, n.pellet_yaw, n.pellet_pitch, n.pellet_roll, 1.40, 1.40, 1.40)
			continue

		var scale_f := 1.0
		if n.mode == NET_MODE_GROUND and n.hold_timer < NET_FADE_SECONDS:
			var fade := clampf(n.hold_timer / NET_FADE_SECONDS, 0.0, 1.0)
			scale_f = fade * fade * (3.0 - 2.0 * fade)
		if scale_f <= 0.01:
			continue

		# Smoothly ramp rope/knot thickness as the net emerges from the pellet so the initial
		# tightly-packed bundle looks crisp instead of clumping into a solid block.
		var unfurl_scale := 1.0
		if n.mode == NET_MODE_EXPAND and n.expand_time < 0.16:
			unfurl_scale = lerpf(0.45, 1.0, SimMath.smoothstep_f(0.0, 0.16, n.expand_time))
		var cord_scale := scale_f * unfurl_scale

		# Build live vehicle OBB cache for cord-over-vehicle draping (skipping enemies destroyed since physics).
		var drape_active := n.mode == NET_MODE_GROUND or n.expand_time >= n.expand_duration * 0.35
		_net_near_ex.clear()
		_net_near_ez.clear()
		_net_near_efx.clear()
		_net_near_efz.clear()
		_net_near_hl.clear()
		_net_near_hw.clear()
		_net_near_top_y.clear()
		_net_near_cr.clear()
		var max_top_y := -INF
		if drape_active:
			for e in n.near_enemies:
				if e.life == EnemySystem.LIFE_GONE:
					continue
				var spec := e.spec
				var gnd := DesertTerrain.ground_height(e.x, e.z)
				var veh_h := 0.75 if (e.life == EnemySystem.LIFE_WRECK and spec.kind == "bike") else spec.height
				var top_y := gnd + veh_h + NET_ROOF_CLEARANCE
				var hl := spec.half_length + NET_OBB_PAD
				var hw := spec.half_width + NET_OBB_PAD
				_net_near_ex.append(e.x)
				_net_near_ez.append(e.z)
				_net_near_efx.append(sin(e.heading))
				_net_near_efz.append(cos(e.heading))
				_net_near_hl.append(hl)
				_net_near_hw.append(hw)
				_net_near_top_y.append(top_y)
				_net_near_cr.append(sqrt(hl * hl + hw * hw))
				if top_y > max_top_y:
					max_top_y = top_y
		var veh_count := _net_near_ex.size()

		for c in vis_cord_count:
			var p0 := n.pos[_net_cord_a[c]]
			var p1 := n.pos[_net_cord_b[c]]
			var kind := _net_cord_kind[c]
			var thick := (0.24 if kind == 0 else (0.165 if kind == 1 else 0.15)) * cord_scale
			var col := Palette.ROPE_DARK if kind == 0 else (Palette.ROPE if kind == 1 else Palette.ROPE_LIGHT)
			if veh_count == 0 or (p0.y >= max_top_y and p1.y >= max_top_y):
				_push_net_cord_seg(p0, p1, thick, col)
			else:
				_push_draped_net_cord(p0, p1, thick, col, veh_count)

		for k in interior_count:
			var j := _net_interior_idx[k]
			var p := n.pos[j]
			var k_sc := (1.15 if j == _net_center_idx else 0.85) * cord_scale
			_net_knot_batch.push(p.x, p.y, p.z, 0.0, 0.0, 0.0, k_sc, k_sc, k_sc)

		for i in weight_count:
			var out_idx := _net_weight_idx[i]
			var in_idx := _net_weight_inner_idx[i]
			var p_out := n.pos[out_idx]
			var spoke := p_out - n.pos[in_idx]
			var wyaw := atan2(spoke.x, spoke.z)
			var wh := sqrt(spoke.x * spoke.x + spoke.z * spoke.z)
			var wpitch := -atan2(spoke.y, maxf(0.01, wh)) * 0.45
			var w_sc := 1.25 * lerpf(0.75, 1.0, unfurl_scale) * scale_f
			_net_weight_batch.push(p_out.x, p_out.y, p_out.z, wyaw, wpitch, 0.0, w_sc, w_sc, w_sc)

	_net_pellet_batch.commit()
	_net_cord_batch.commit()
	_net_weight_batch.commit()
	_net_knot_batch.commit()

	_saw_batch.begin()
	for i in _saw_live:
		var saw_y := DesertTerrain.ground_height(_saw_x[i], _saw_z[i]) + SAW_HEIGHT
		_saw_batch.push(_saw_x[i], saw_y, _saw_z[i], time_s * SAW_SPIN + float(i) * 1.3, 0.0, 0.0, 1.0, 1.0, 1.0)
	_saw_batch.commit()

	_bolt_batch.begin()
	for bolt in _bolts:
		# A saturated sheath with a white core inside it, so the arc shows against pale sand.
		var thick := BOLT_THICKNESS * (0.3 + 0.7 * clampf(bolt.life / BOLT_SECONDS, 0.0, 1.0))
		for k in bolt.points.size() - 1:
			_push_cord_seg(_bolt_batch, bolt.points[k], bolt.points[k + 1], thick, BOLT_SHEATH_COLOR)
			_push_cord_seg(_bolt_batch, bolt.points[k], bolt.points[k + 1], thick * BOLT_CORE, BOLT_CORE_COLOR)
	_bolt_batch.commit()

	_rocket_batch.begin()
	_rocket_flame_batch.begin()
	for i in _rockets.size():
		var r := _rockets[i]
		_rocket_batch.push(r.x, r.y, r.z, r.heading, r.pitch, 0.0, 1.0, 1.0, 1.0)
		var flicker := 0.5 + 0.5 * sin(time_s * 46.0 + float(i) * 2.3)
		var flame_len := 0.85 + 0.55 * flicker
		var flame_w := 0.9 + 0.25 * flicker
		_rocket_flame_batch.push(r.x, r.y, r.z, r.heading, r.pitch, 0.0, flame_w, flame_w, flame_len)
		_rocket_flame_batch.tint(Color(1.0, 0.48, 0.10).lerp(Color(1.0, 0.98, 0.72), flicker))
	_rocket_batch.commit()
	_rocket_flame_batch.commit()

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


func _push_net_cord_seg(p0: Vector3, p1: Vector3, thick: float, col: Color) -> void:
	_push_cord_seg(_net_cord_batch, p0, p1, thick, col)


# A unit box stretched from p0 to p1: a net cord, or one kink of a lightning arc.
static func _push_cord_seg(batch: SimMath.InstanceBatch, p0: Vector3, p1: Vector3, thick: float, col: Color) -> void:
	var delta := p1 - p0
	var length := delta.length()
	if length < 0.01:
		return
	var mid := (p0 + p1) * 0.5
	var horiz := sqrt(delta.x * delta.x + delta.z * delta.z)
	var yaw := atan2(delta.x, delta.z)
	var pitch := -atan2(delta.y, horiz)
	batch.push(mid.x, mid.y, mid.z, yaw, pitch, 0.0, thick, thick, length)
	batch.tint(col)


func _push_draped_net_cord(p0: Vector3, p1: Vector3, thick: float, col: Color, veh_count: int) -> void:
	var min_x := minf(p0.x, p1.x)
	var max_x := maxf(p0.x, p1.x)
	var min_z := minf(p0.z, p1.z)
	var max_z := maxf(p0.z, p1.z)

	_cord_hit_t0.clear()
	_cord_hit_t1.clear()
	_cord_hit_y.clear()

	for vi in veh_count:
		var top_y := _net_near_top_y[vi]
		if p0.y >= top_y and p1.y >= top_y:
			continue
		var ex := _net_near_ex[vi]
		var ez := _net_near_ez[vi]
		var cr := _net_near_cr[vi]
		if ex + cr < min_x or ex - cr > max_x or ez + cr < min_z or ez - cr > max_z:
			continue

		var efx := _net_near_efx[vi]
		var efz := _net_near_efz[vi]
		var dx0 := p0.x - ex
		var dz0 := p0.z - ez
		var f0 := dx0 * efx + dz0 * efz
		var r0 := dx0 * efz - dz0 * efx
		var dx1 := p1.x - ex
		var dz1 := p1.z - ez
		var f1 := dx1 * efx + dz1 * efz
		var r1 := dx1 * efz - dz1 * efx
		var hl := _net_near_hl[vi]
		var hw := _net_near_hw[vi]

		var t0 := 0.0
		var t1 := 1.0
		var df := f1 - f0
		if absf(df) < 0.0001:
			if absf(f0) >= hl:
				continue
		else:
			var inv_df := 1.0 / df
			var ta := (-hl - f0) * inv_df
			var tb := (hl - f0) * inv_df
			if ta > tb:
				var tmp := ta
				ta = tb
				tb = tmp
			t0 = maxf(t0, ta)
			t1 = minf(t1, tb)
			if t0 >= t1:
				continue

		var dr := r1 - r0
		if absf(dr) < 0.0001:
			if absf(r0) >= hw:
				continue
		else:
			var inv_dr := 1.0 / dr
			var ta := (-hw - r0) * inv_dr
			var tb := (hw - r0) * inv_dr
			if ta > tb:
				var tmp := ta
				ta = tb
				tb = tmp
			t0 = maxf(t0, ta)
			t1 = minf(t1, tb)
			if t0 >= t1:
				continue

		var y_enter := lerpf(p0.y, p1.y, t0)
		var y_exit := lerpf(p0.y, p1.y, t1)
		if y_enter >= top_y and y_exit >= top_y:
			continue

		_cord_hit_t0.append(t0)
		_cord_hit_t1.append(t1)
		_cord_hit_y.append(top_y)

	var hits := _cord_hit_t0.size()
	if hits == 0:
		_push_net_cord_seg(p0, p1, thick, col)
		return

	if hits == 1:
		var t0 := _cord_hit_t0[0]
		var t1 := _cord_hit_t1[0]
		var ty := _cord_hit_y[0]
		var prev := p0
		if t0 <= 0.02:
			prev.y = maxf(prev.y, ty)
		else:
			var q0 := p0.lerp(p1, t0)
			q0.y = maxf(q0.y, ty)
			_push_net_cord_seg(prev, q0, thick, col)
			prev = q0
		if t1 >= 0.98:
			var q_end := p1
			q_end.y = maxf(q_end.y, ty)
			_push_net_cord_seg(prev, q_end, thick, col)
		else:
			var q1 := p0.lerp(p1, t1)
			q1.y = maxf(q1.y, ty)
			if t1 - t0 > 0.04:
				_push_net_cord_seg(prev, q1, thick, col)
				prev = q1
			_push_net_cord_seg(prev, p1, thick, col)
		return

	# Cord spans 2+ adjacent vehicles: sort breakpoints and lift each point over every covering roof.
	_cord_breaks.clear()
	_cord_breaks.append(0.0)
	_cord_breaks.append(1.0)
	for h in hits:
		var t0 := _cord_hit_t0[h]
		var t1 := _cord_hit_t1[h]
		if t0 > 0.02 and t0 < 0.98:
			_cord_breaks.append(t0)
		if t1 > 0.02 and t1 < 0.98:
			_cord_breaks.append(t1)
	var bcount := _cord_breaks.size()
	for a in range(1, bcount):
		var key := _cord_breaks[a]
		var b := a - 1
		while b >= 0 and _cord_breaks[b] > key:
			_cord_breaks[b + 1] = _cord_breaks[b]
			b -= 1
		_cord_breaks[b + 1] = key

	var prev_t := _cord_breaks[0]
	var prev_pt := p0
	for h in hits:
		if prev_t >= _cord_hit_t0[h] - 0.025 and prev_t <= _cord_hit_t1[h] + 0.025:
			prev_pt.y = maxf(prev_pt.y, _cord_hit_y[h])

	for bi in range(1, bcount):
		var t := _cord_breaks[bi]
		if t - prev_t < 0.02 and bi < bcount - 1:
			continue
		var pt := p0.lerp(p1, t)
		for h in hits:
			if t >= _cord_hit_t0[h] - 0.025 and t <= _cord_hit_t1[h] + 0.025:
				pt.y = maxf(pt.y, _cord_hit_y[h])
		_push_net_cord_seg(prev_pt, pt, thick, col)
		prev_t = t
		prev_pt = pt
