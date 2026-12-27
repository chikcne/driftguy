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

# Scrap and repair pickups.
#
#   LOOSE --the car comes within magnet range--> HOMING --reaches the car--> collected
#
# HOMING is one-way: a pickup keeps chasing even if the car outruns the magnet.
# Older extensions cannot inspect or remove an individual piece. Keep
# their fallback pool authoritative, including scatter and collection,
# so a partially collected drop can never leave a stale site behind.
class Pickup:
	var repair: bool
	var spawned: bool
	var x: float
	var z: float
	var vx := 0.0
	var vz := 0.0
	var value: float
	var phase: float
	var homing := false


var _drops: Array[Pickup] = []

const MAX_PICKUPS := 500
const ABANDON_DISTANCE := 200.0
const ABANDON_BUDGET := 400
const ABANDON_OUT_OF_SIGHT := 75.0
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
const SCRAP_XP_STANDARD := 3.0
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
	var train_ref: TrainSystem.Train = null
	var train_car: TrainSystem.TrainCar = null
	var last_dist: float = INF
	var retarget_timer: float = 0.0
	var trail: Trail3D = null
	var radius: float
	var damage: float
	var direct: float = 1.0
	var ignite: bool = false


# Only placed pickups have HUD arrows. Keep their x,z pairs in the format
# the projection pass consumes, grouped once per spawned pickup revision.
class PickupIndicators:
	var scrap := PackedFloat64Array()
	var repair := PackedFloat64Array()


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
var _struck_cars: Array = [] # train cars one coil discharge or rocket volley has already taken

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
var _bolt_sheath: SimMath.InstanceBatch
var _bolt_core: SimMath.InstanceBatch
var _bolt_starts := PackedVector3Array()
var _bolt_ends := PackedVector3Array()
var _bolt_radii := PackedFloat32Array()
var _bolt_colors := PackedColorArray()
var _struck_indices := PackedInt32Array()
var _nearest_index := -1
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

var _fast: FastCombat = FastCombat.new()
# Older platform binaries may expose only the original FastCombat API.
var _can_abandon := (
	_fast.has_method(&"take_pickup_at") and _fast.has_method(&"abandon_far_pickups")
	and _fast.has_method(&"get_live_pickups_near") and _fast.has_method(&"get_live_pickup_count")
)
var _can_pack_bolts := _fast.has_method(&"pack_bolt_segments")
var _can_find_unstruck := _fast.has_method(&"find_nearest_unstruck_f64")
var _can_select_rockets := _fast.has_method(&"select_rocket_targets_f64")
var _can_query_flame := _fast.has_method(&"query_flame_cone_f64")
var _prewarm_batches: Array[MultiMeshInstance3D] = []
var _batch_nodes_16: Array[MultiMeshInstance3D] = []
var _indicators := PickupIndicators.new()
var _spawned_cache_rev := -1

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

	var cord_mesh := Models.build_net_cord_model()
	_bolt_sheath = SimMath.InstanceBatch.new(self, cord_mesh, beacon_mat, MAX_BOLT_SEGMENTS, true, false, "CoilBolts")
	if _can_pack_bolts:
		_bolt_core = SimMath.InstanceBatch.new(self, cord_mesh, beacon_mat, MAX_BOLT_SEGMENTS, true, false, "CoilCores")
		_bolt_starts.resize(MAX_BOLT_SEGMENTS)
		_bolt_ends.resize(MAX_BOLT_SEGMENTS)
		_bolt_colors.resize(MAX_BOLT_SEGMENTS * 2)
		for i in MAX_BOLT_SEGMENTS:
			_bolt_colors[i * 2] = BOLT_SHEATH_COLOR
			_bolt_colors[i * 2 + 1] = BOLT_CORE_COLOR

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
		LineBase3D.MATERIAL_MODE_MIX, LineBase3D.MESH_ALIGNMENT_BILLBOARD, Color.WHITE, 32,
	)
	add_child(_rocket_trails)
	_grenade_trails = TrailPool.new()
	_grenade_trails.setup(
		"GrenadeTrails", 32, 0.24, 0.28, 0.22,
		TrailPool.make_gradient([0.0, 0.4, 1.0], [
			Color(1.0, 0.86, 0.32), Color(1.0, 0.32, 0.06, 0.82), Color(0.16, 0.12, 0.1, 0.0),
		]),
		TrailPool.make_taper_curve(1.0, 0.6, 0.0),
		LineBase3D.MATERIAL_MODE_MIX, LineBase3D.MESH_ALIGNMENT_BILLBOARD, Color.WHITE, 32,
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

	_batch_nodes_16 = [
		_bullet_batch.node,
		_mine_batch.node,
		_mine_beacon_batch.node,
		_mine_halo_batch.node,
		_grenade_batch.node,
		_grenade_spark_batch.node,
		_net_pellet_batch.node,
		_net_cord_batch.node,
		_net_weight_batch.node,
		_net_knot_batch.node,
		_scrap_batch.node,
		_scrap_halo_batch.node,
		_scrap_beacon_batch.node,
		_repair_batch.node,
		_repair_halo_batch.node,
		_repair_beacon_batch.node,
	]
	_fast.setup_batches(
		_bullet_batch.multimesh.get_rid(),
		_mine_batch.multimesh.get_rid(),
		_mine_beacon_batch.multimesh.get_rid(),
		_mine_halo_batch.multimesh.get_rid(),
		_grenade_batch.multimesh.get_rid(),
		_grenade_spark_batch.multimesh.get_rid(),
		_net_pellet_batch.multimesh.get_rid(),
		_net_cord_batch.multimesh.get_rid(),
		_net_weight_batch.multimesh.get_rid(),
		_net_knot_batch.multimesh.get_rid(),
		MAX_NETS * _net_weight_idx.size(),
		MAX_NETS * _net_interior_idx.size(),
		_scrap_batch.multimesh.get_rid(),
		_scrap_halo_batch.multimesh.get_rid(),
		_scrap_beacon_batch.multimesh.get_rid(),
		_repair_batch.multimesh.get_rid(),
		_repair_halo_batch.multimesh.get_rid(),
		_repair_beacon_batch.multimesh.get_rid(),
	)
	_fast.setup_net_topology(
		_net_node_count,
		_net_center_idx,
		_net_visible_cord_count,
		_net_eff_drag,
		_net_rest_xz,
		_net_inv_mass,
		_net_air_drag,
		_net_is_perim,
		_net_perim_idx,
		_net_interior_idx,
		_net_weight_idx,
		_net_weight_inner_idx,
		_net_cord_a,
		_net_cord_b,
		_net_cord_rest,
		_net_cord_kind,
	)


func pickup_indicators() -> PickupIndicators:
	if not _can_abandon:
		_indicators.scrap.clear()
		_indicators.repair.clear()
		for p in _drops:
			if p.spawned:
				var points := _indicators.repair if p.repair else _indicators.scrap
				points.append(p.x)
				points.append(p.z)
		return _indicators
	var rev := _fast.get_spawned_revision()
	if rev != _spawned_cache_rev:
		_spawned_cache_rev = rev
		_indicators.scrap.clear()
		_indicators.repair.clear()
		var packed := _fast.get_spawned_pickups_packed()
		for i in range(0, packed.size(), 3):
			var points := _indicators.repair if packed[i] > 0.5 else _indicators.scrap
			points.append(packed[i + 1])
			points.append(packed[i + 2])
	return _indicators


func set_trails_paused(paused: bool) -> void:
	_rocket_trails.set_paused(paused)
	_grenade_trails.set_paused(paused)
	_saw_trails.set_paused(paused)


func prewarm_trails(sim_x: float, y: float, sim_z: float) -> void:
	_rocket_trails.prewarm(sim_x, y, sim_z)
	_grenade_trails.prewarm(sim_x, y, sim_z)
	_saw_trails.prewarm(sim_x, y, sim_z)
	_prewarm_batches.assign(_batch_nodes_16)
	_prewarm_batches.append_array([_saw_batch.node, _bolt_sheath.node, _rocket_batch.node, _rocket_flame_batch.node])
	if _bolt_core != null:
		_prewarm_batches.append(_bolt_core.node)
	var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(sim_x, y, -sim_z))
	for node in _prewarm_batches:
		var mm := node.multimesh
		mm.set_instance_transform(0, xf)
		if mm.use_colors:
			mm.set_instance_color(0, Color.WHITE)
		mm.visible_instance_count = 1
		node.visible = true


func end_prewarm_trails() -> void:
	_rocket_trails.end_prewarm()
	_grenade_trails.end_prewarm()
	_saw_trails.end_prewarm()
	for node in _prewarm_batches:
		node.multimesh.visible_instance_count = 0
		node.visible = false
	_prewarm_batches.clear()


func clear() -> void:
	if not _prewarm_batches.is_empty():
		end_prewarm_trails()
	_drops.clear()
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
	_struck_cars.clear()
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
	_fast.clear()
	_spawned_cache_rev = -1
	render_all(0.0)


func update_gun(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_shot: Callable,
) -> void:
	turret_angle = _fast.update_gun(
		dt,
		cycle_scale,
		car.x,
		car.z,
		car.vx,
		car.vz,
		stats.gun_barrels,
		stats.gun_fire_rate,
		stats.gun_damage,
		stats.gun_pierce,
		0.0,
		false,
		enemies.active,
		enemies._fast,
		on_shot,
	)
	if enemies._fast.has_events():
		enemies._sync_events()


func update_flamethrower(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	smoke: SmokeSystem,
	gibs: GibSystem,
	on_oil_ignite: Callable = Callable(),
	train: TrainSystem = null,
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

	# Pick target: prioritize closest active enemy or train weak point in range
	# (with small hysteresis), otherwise target the nearest unlit oil slick.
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

	var train_aim := {}
	if train != null and not train.trains.is_empty():
		var hit := train.find_nearest_car(mx, mz, max_range)
		if not hit.is_empty():
			var t_dist := sqrt(float(hit["dist_sq"])) - (1.5 if hit["alive"] else 0.0)
			if t_dist < best_score:
				train_aim = hit
				best_enemy = null
	_flame_target = best_enemy

	var has_target := false
	var desired_angle := car.heading + PI
	if best_enemy != null:
		has_target = true
		var tx := best_enemy.x + best_enemy.vx * 0.14
		var tz := best_enemy.z + best_enemy.vz * 0.14
		desired_angle = atan2(tx - mx, tz - mz)
	elif not train_aim.is_empty():
		has_target = true
		desired_angle = atan2(float(train_aim["x"]) - mx, float(train_aim["z"]) - mz)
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
			var lit := smoke.trigger_heat_at(sx, sz, FLAME_OIL_IGNITE_RADIUS, stats.steam_damage > 0.0)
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

	# Keep damage and falloff in simulation precision for both query paths.
	var hits: PackedInt32Array
	if _can_query_flame:
		hits = _fast.call(&"query_flame_cone_f64", enemies._fast, mx, mz, flame_aim_angle, max_range, stats.flame_arc)
	else:
		hits = _flame_hits(enemies, mx, mz, max_range, stats.flame_arc)
	for i in hits:
		var enemy := enemies.active[i]
		var dx := enemy.x - mx
		var dz := enemy.z - mz
		var dist := sqrt(dx * dx + dz * dz)
		var falloff := lerpf(1.0, 0.72, clampf(dist / maxf(1.0, max_range), 0.0, 1.0))
		enemies.hurt(enemy, stats.flame_dps * falloff * dt)
		enemies.ignite_enemy(enemy, FLAME_BURN_LINGER)
		enemy.flinch = maxf(enemy.flinch, 0.55)
	if train != null:
		train.hurt_cone(mx, mz, flame_aim_angle, stats.flame_arc, max_range, stats.flame_dps * dt, TrainSystem.DMG_FIRE)


func _flame_hits(enemies: EnemySystem, mx: float, mz: float, max_range: float, arc: float) -> PackedInt32Array:
	var hits := PackedInt32Array()
	for i in enemies.active.size():
		var enemy := enemies.active[i]
		var dx := enemy.x - mx
		var dz := enemy.z - mz
		var reach := max_range + enemy.spec.radius
		var dist_sq := dx * dx + dz * dz
		if dist_sq > reach * reach:
			continue
		var dist := sqrt(dist_sq)
		var half_cone := arc + atan2(enemy.spec.radius, maxf(1.0, dist))
		if dist < 2.2 or absf(SimMath.wrap_angle(atan2(dx, dz) - flame_aim_angle)) <= half_cone:
			hits.append(i)
	return hits


func update_explosives(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	world: World,
	_smoke: SmokeSystem,
	on_explode: Callable,
	on_mine_drop: Callable = Callable(),
	on_grenade_toss: Callable = Callable(),
	on_grenade_kick: Callable = Callable(),
) -> void:
	_fast.update_mines(
		dt,
		cycle_scale,
		car.x,
		car.z,
		car.vx,
		car.vz,
		car.heading,
		stats.mine_interval,
		stats.explosive_count,
		stats.mine_radius,
		stats.mine_damage,
		stats.mine_trigger,
		stats.mine_seek_range,
		enemies.active,
		enemies._fast,
		on_explode,
		on_mine_drop,
	)
	_grenade_trails.step(dt)
	_fast.update_grenades(
		dt,
		cycle_scale,
		car.x,
		car.z,
		car.vx,
		car.vz,
		car.heading,
		stats.grenade_interval,
		stats.explosive_count,
		stats.grenade_radius,
		stats.grenade_damage,
		stats.cluster_count,
		stats.cluster_radius,
		stats.cluster_damage,
		enemies.active,
		enemies.wrecks,
		enemies._fast,
		world._fast if world != null else null,
		_grenade_trails,
		on_explode,
		on_grenade_toss,
		on_grenade_kick,
	)


# Saw Blades: stats.saw_count blades circle the car at stats.saw_orbit, and
# cut every raider and train car they pass through. Whirlwind adds a second ring
# further out, turning the other way.
func update_saws(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_saw_hit: Callable,
	train: TrainSystem = null,
) -> void:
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
				break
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
	if train != null and _saw_live > 0:
		train.hit_saws(_saw_x, _saw_z, _saw_live, SAW_BLADE_RADIUS, stats.saw_damage)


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
	train: TrainSystem = null,
) -> void:
	update_bolts(dt)
	if stats.coil_interval <= 0.0:
		_coil_charge = 0.0
		return
	_coil_charge += dt * cycle_scale * (1.0 + Upgrades.COIL_DRIFT_BOOST * slide) / stats.coil_interval
	if _coil_charge < 1.0:
		return

	_struck.clear()
	_struck_cars.clear()
	_struck_indices.clear()
	var raider := _nearest_unstruck(enemies, car.x, car.z, stats.coil_range)
	var train_hit := train.find_nearest_car(car.x, car.z, stats.coil_range, _struck_cars) if train != null else {}
	if raider == null and train_hit.is_empty():
		_coil_charge = 1.0 - COIL_RETRY
		return
	_coil_charge = 0.0
	var mast := Vector3(car.x, DesertTerrain.ground_height(car.x, car.z) + COIL_MAST_HEIGHT, car.z)
	var from := mast
	var cur_x := car.x
	var cur_z := car.z
	for jump in stats.coil_jumps:
		var reach := stats.coil_range if jump == 0 else stats.coil_range * COIL_JUMP_SHARE
		if jump > 0:
			raider = _nearest_unstruck(enemies, cur_x, cur_z, reach)
			train_hit = train.find_nearest_car(cur_x, cur_z, reach, _struck_cars) if train != null else {}
		if raider == null and train_hit.is_empty():
			break
		var pick_train := false
		if not train_hit.is_empty():
			if raider == null:
				pick_train = true
			else:
				var edx := raider.x - cur_x
				var edz := raider.z - cur_z
				pick_train = float(train_hit["dist_sq"]) < edx * edx + edz * edz
		if pick_train:
			var tc: TrainSystem.TrainCar = train_hit["car"]
			_struck_cars.append(tc)
			var at := Vector3(float(train_hit["x"]), float(train_hit["y"]), float(train_hit["z"]))
			_add_bolt(from, at)
			train.strike_car(train_hit["train"], tc, stats.coil_damage, TrainSystem.DMG_SHOCK, at.x, at.z)
			from = at
			cur_x = at.x
			cur_z = at.z
		else:
			if _can_find_unstruck:
				_struck_indices.append(_nearest_index)
			from = _strike(raider, from, stats, enemies, on_arc)
			cur_x = raider.x
			cur_z = raider.z

	# A net is a conductor, so every netted raider in reach is struck too.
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
	if _can_find_unstruck:
		_nearest_index = _fast.call(&"find_nearest_unstruck_f64", enemies._fast, x, z, reach, _struck_indices)
		return enemies.active[_nearest_index] if _nearest_index >= 0 else null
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
	train: TrainSystem = null,
) -> void:
	_rocket_trails.step(dt)
	if stats.rocket_interval > 0.0:
		_rocket_cooldown = minf(_rocket_cooldown - dt * cycle_scale, stats.rocket_interval)
		if _rocket_cooldown <= 0.0:
			if _launch_rockets(car, stats, enemies, train):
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
		var tcar := r.train_car
		if tcar != null and (r.train_ref == null or r.train_ref.state != TrainSystem.ST_HUNTING):
			tcar = null
			r.train_car = null
			r.train_ref = null
			r.last_dist = INF
		if raider == null and tcar == null:
			# Its target is gone: look for another one nearby, else fly on.
			r.retarget_timer -= dt
			if r.retarget_timer <= 0.0:
				r.retarget_timer = ROCKET_RETARGET_INTERVAL
				r.target = enemies.first_within(r.x, r.z, ROCKET_RETARGET_RANGE)
				raider = r.target
				if raider == null and train != null:
					var found := train.find_nearest_car(r.x, r.z, ROCKET_RETARGET_RANGE)
					if not found.is_empty():
						r.train_ref = found["train"]
						r.train_car = found["car"]
						tcar = r.train_car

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
		elif tcar != null:
			var tx := tcar.bar.x if tcar.alive else tcar.x
			var tz := tcar.bar.z if tcar.alive else tcar.z
			var dx := tx - r.x
			var dz := tz - r.z
			var dist := sqrt(dx * dx + dz * dz)
			var passing := dist > r.last_dist and dist < r.radius
			if dist <= TrainSystem.HALF_WIDTH + ROCKET_HIT_PAD or passing:
				blown = true
			r.last_dist = dist
			var turn := ROCKET_TURN_RATE * dt
			r.heading += clampf(SimMath.wrap_angle(atan2(dx, dz) - r.heading), -turn, turn)
			want_y = maxf(want_y, tcar.y + tcar.roof * 0.55) + minf(ROCKET_LOFT_MAX, dist * ROCKET_LOFT)

		if not blown and train != null:
			var hit := train.check_projectile_hit(r.x, r.z, ROCKET_HIT_PAD)
			if not hit.is_empty():
				r.train_ref = hit["train"]
				r.train_car = hit["car"]
				blown = true

		if blown:
			_rocket_trails.release(r.trail)
			r.trail = null
			_rockets[i] = _rockets[_rockets.size() - 1]
			_rockets.pop_back()
			_blow_rocket(r, enemies, on_explode, train)
			continue

		r.speed = move_toward(r.speed, ROCKET_TOP_SPEED, ROCKET_ACCEL * dt)
		var step := r.speed * dt
		var prev_y := r.y
		r.y = SimMath.damp(r.y, want_y, ROCKET_CLIMB_RATE, dt)
		r.x += sin(r.heading) * step
		r.z += cos(r.heading) * step
		r.pitch = atan2(r.y - prev_y, maxf(0.01, step))

		_rocket_trails.move(r.trail, r.x - sin(r.heading) * 1.15, r.y, r.z - cos(r.heading) * 1.15)


# Toughest first, including train weak points. Native selection cycles
# through a short list here, the fallback cycles when firing the volley.
func _rocket_targets(car: CarBody, stats: Upgrades.Stats, enemies: EnemySystem, train: TrainSystem) -> Array[Dictionary]:
	if _can_select_rockets:
		var extras := PackedFloat64Array()
		var cars: Array[Dictionary] = []
		if train != null:
			for t in train.trains:
				if t.state != TrainSystem.ST_HUNTING:
					continue
				for c in t.cars:
					var tx := c.bar.x if c.alive else c.x
					var tz := c.bar.z if c.alive else c.z
					extras.append(tx)
					extras.append(tz)
					extras.append(c.weak_hp * 2.2 if c.alive else t.hp * 0.35)
					cars.append({ "train": t, "car": c })
		var indices: PackedInt32Array = _fast.call(&"select_rocket_targets_f64", enemies._fast, car.x, car.z, ROCKET_RANGE, stats.rocket_count, extras)
		var selected: Array[Dictionary] = []
		for index in indices:
			selected.append({ "enemy": enemies.active[index] } if index >= 0 else cars[-1 - index])
		return selected

	_struck.clear()
	_struck_cars.clear()
	var targets: Array[Dictionary] = []
	for _n in stats.rocket_count:
		var best_score := -1.0
		var best_enemy: EnemySystem.Enemy = null
		var best_train: TrainSystem.Train = null
		var best_car: TrainSystem.TrainCar = null
		for enemy in enemies.active:
			if enemy.hp > best_score and _within(enemy, car.x, car.z, ROCKET_RANGE) and not _struck.has(enemy):
				best_score = enemy.hp
				best_enemy = enemy
		if train != null:
			var lock_r := ROCKET_RANGE + TrainSystem.HALF_WIDTH
			var lock_r_sq := lock_r * lock_r
			for t in train.trains:
				if t.state != TrainSystem.ST_HUNTING:
					continue
				for c in t.cars:
					if _struck_cars.has(c):
						continue
					var tx := c.bar.x if c.alive else c.x
					var tz := c.bar.z if c.alive else c.z
					var dx := tx - car.x
					var dz := tz - car.z
					if dx * dx + dz * dz > lock_r_sq:
						continue
					var score := (c.weak_hp * 2.2) if c.alive else (t.hp * 0.35)
					if score > best_score:
						best_score = score
						best_enemy = null
						best_train = t
						best_car = c
		if best_enemy != null:
			_struck.append(best_enemy)
			targets.append({ "enemy": best_enemy })
		elif best_car != null:
			_struck_cars.append(best_car)
			targets.append({ "train": best_train, "car": best_car })
		else:
			break
	return targets


func _launch_rockets(car: CarBody, stats: Upgrades.Stats, enemies: EnemySystem, train: TrainSystem = null) -> bool:
	var targets := _rocket_targets(car, stats, enemies, train)
	if targets.is_empty():
		return false

	var count := stats.rocket_count
	var base_y := DesertTerrain.ground_height(car.x, car.z) + ROCKET_LAUNCH_HEIGHT
	for n in count:
		if _rockets.size() >= MAX_ROCKETS:
			break
		var entry: Dictionary = targets[n % targets.size()]
		var fan := 0.0 if count == 1 else (float(n) / float(count - 1) - 0.5) * ROCKET_FAN * float(count - 1)
		var r := Rocket.new()
		r.x = car.x
		r.y = base_y
		r.z = car.z
		if entry.has("enemy"):
			var raider: EnemySystem.Enemy = entry["enemy"]
			r.target = raider
			r.heading = atan2(raider.x - car.x, raider.z - car.z) + fan
		else:
			var tc: TrainSystem.TrainCar = entry["car"]
			r.train_ref = entry["train"]
			r.train_car = tc
			var tx := tc.bar.x if tc.alive else tc.x
			var tz := tc.bar.z if tc.alive else tc.z
			r.heading = atan2(tx - car.x, tz - car.z) + fan
		r.speed = ROCKET_LAUNCH_SPEED + car.speed * 0.5
		r.life = ROCKET_LIFE
		r.trail = _rocket_trails.acquire(r.x - sin(r.heading) * 1.15, r.y, r.z - cos(r.heading) * 1.15)
		r.radius = stats.rocket_radius
		r.damage = stats.rocket_damage
		r.direct = stats.rocket_direct
		r.ignite = stats.rocket_ignite
		_rockets.append(r)
	return true


func _blow_rocket(r: Rocket, enemies: EnemySystem, on_explode: Callable, train: TrainSystem = null) -> void:
	var raider := r.target
	# Tankbuster: the target it was sent at takes the warhead itself as well as the blast.
	if r.direct > 1.0 and raider != null and raider.life == EnemySystem.LIFE_ACTIVE and _within(raider, r.x, r.z, r.radius):
		enemies.hurt(raider, r.damage * (r.direct - 1.0))
	elif r.direct > 1.0 and train != null and r.train_car != null and r.train_ref != null and r.train_ref.state == TrainSystem.ST_HUNTING:
		train.strike_car(r.train_ref, r.train_car, r.damage * (r.direct - 1.0), TrainSystem.DMG_BLAST, r.x, r.z)
	# Lit before the blast lands, so what the blast kills dies burning.
	if r.ignite:
		enemies.ignite_area(r.x, r.z, r.radius, ROCKET_BURN_SECONDS)
	if on_explode.is_valid():
		on_explode.call(r.x, r.z, r.radius, r.damage)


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


func update_nets(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	enemies: EnemySystem,
	on_net_launch: Callable = Callable(),
	on_net_land: Callable = Callable(),
	on_net_pop: Callable = Callable(),
) -> void:
	net_aim_angle = _fast.update_nets(
		dt,
		cycle_scale,
		car.x,
		car.z,
		car.heading,
		stats.net_interval,
		stats.net_radius,
		stats.net_duration,
		enemies.active,
		enemies.wrecks,
		enemies._fast,
		on_net_launch,
		on_net_land,
		on_net_pop,
	)


func drop_pickup(kind: String, x: float, z: float, pieces: int, value_each: float) -> void:
	if _can_abandon:
		_fast.drop_pickup(kind != "scrap", x, z, pieces, value_each)
		return
	for i in pieces:
		if _drops.size() >= MAX_PICKUPS:
			for p in _drops:
				if p.repair == (kind != "scrap"):
					p.value += value_each
					break
			continue
		var angle := randf() * TAU
		var speed := randf_range(2.0, 9.0)
		place_pickup(kind, x, z, value_each, false)
		_drops[-1].vx = sin(angle) * speed
		_drops[-1].vz = cos(angle) * speed


func place_pickup(kind: String, x: float, z: float, value: float, spawned: bool = true) -> void:
	if _can_abandon:
		_fast.place_pickup(kind != "scrap", x, z, value, spawned)
		return
	if _drops.size() < MAX_PICKUPS:
		var p := Pickup.new()
		p.repair = kind != "scrap"
		p.spawned = spawned
		p.x = x
		p.z = z
		p.value = value
		p.phase = randf() * TAU
		_drops.append(p)


func place_pickup_cluster(kind: String, x: float, z: float, pieces: int, value_each: float) -> void:
	if _can_abandon:
		_fast.place_pickup_cluster(kind != "scrap", x, z, pieces, value_each)
	elif pieces <= 1:
		place_pickup(kind, x, z, value_each)
	else:
		var base := randf() * TAU
		for i in pieces:
			var angle := base + float(i) / pieces * TAU + randf_range(-0.2, 0.2)
			var dist := 2.45 * randf_range(0.8, 1.15)
			place_pickup(kind, x + sin(angle) * dist, z + cos(angle) * dist, value_each)


func update_pickups(dt: float, car: CarBody, magnet_radius: float, on_collect: Callable) -> void:
	if _can_abandon:
		_fast.update_pickups(dt, car.x, car.z, car.speed, magnet_radius, on_collect)
	else:
		_step_script_pickups(dt, car, magnet_radius, on_collect)
	_abandon_drops(car)


func _step_script_pickups(dt: float, car: CarBody, magnet_radius: float, on_collect: Callable) -> void:
	var friction := exp(-SCATTER_FRICTION * dt)
	var steer := minf(1.0, 6.0 * dt)
	var top := MAGNET_TOP_SPEED + car.speed
	for i in range(_drops.size() - 1, -1, -1):
		var p := _drops[i]
		var dx := car.x - p.x
		var dz := car.z - p.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist < COLLECT_RADIUS:
			take_drop(i)
			if on_collect.is_valid():
				on_collect.call("repair" if p.repair else "scrap", p.value)
			continue
		p.homing = p.homing or dist < magnet_radius
		if p.homing:
			var inv := 1.0 / dist
			var nx := dx * inv
			var nz := dz * inv
			p.vx += nx * MAGNET_ACCEL * dt
			p.vz += nz * MAGNET_ACCEL * dt
			var speed := sqrt(p.vx * p.vx + p.vz * p.vz)
			var target := maxf((p.vx * dx + p.vz * dz) * inv, speed)
			p.vx += (nx * target - p.vx) * steer
			p.vz += (nz * target - p.vz) * steer
			if speed > top:
				p.vx *= top / speed
				p.vz *= top / speed
		else:
			p.vx *= friction
			p.vz *= friction
		p.x += p.vx * dt
		p.z += p.vz * dt


func _abandon_drops(car: CarBody) -> void:
	if _can_abandon:
		_fast.call(&"abandon_far_pickups", car.x, car.z, ABANDON_DISTANCE, ABANDON_OUT_OF_SIGHT, ABANDON_BUDGET)
		return
	for i in range(_drops.size() - 1, -1, -1):
		var p := _drops[i]
		if maxf(absf(p.x - car.x), absf(p.z - car.z)) >= ABANDON_DISTANCE:
			take_drop(i)
	for i in range(_drops.size() - 1, -1, -1):
		if _drops.size() <= ABANDON_BUDGET:
			break
		var p := _drops[i]
		if not p.spawned and maxf(absf(p.x - car.x), absf(p.z - car.z)) >= ABANDON_OUT_OF_SIGHT:
			take_drop(i)


# Ascending (x, z, slot) triples. Consume in reverse when removing pieces.
func live_drops_near(x: float, z: float, radius: float) -> PackedFloat32Array:
	if _can_abandon:
		return _fast.call(&"get_live_pickups_near", x, z, radius)
	var near := PackedFloat32Array()
	for i in _drops.size():
		var dx := _drops[i].x - x
		var dz := _drops[i].z - z
		if dx * dx + dz * dz <= radius * radius:
			near.append(_drops[i].x)
			near.append(_drops[i].z)
			near.append(i)
	return near


func drop_count() -> int:
	return _fast.call(&"get_live_pickup_count") if _can_abandon else _drops.size()


func drop_at(index: int) -> Vector2:
	var live := live_drops_near(0.0, 0.0, INF)
	return Vector2(live[index * 3], live[index * 3 + 1])


func take_drop(index: int) -> void:
	if _can_abandon:
		_fast.call(&"take_pickup_at", index)
	elif index >= 0 and index < _drops.size():
		_drops[index] = _drops[-1]
		_drops.pop_back()


func _draw_script_pickups(t: float) -> void:
	var batches := [_scrap_batch, _scrap_halo_batch, _scrap_beacon_batch, _repair_batch, _repair_halo_batch, _repair_beacon_batch]
	for batch: SimMath.InstanceBatch in batches:
		batch.begin()
	for p in _drops:
		if SimMath.view_active and not SimMath.in_view(p.x, p.z, PICKUP_VIEW_PAD):
			continue
		var ground := DesertTerrain.ground_height(p.x, p.z)
		var body := _repair_batch if p.repair else _scrap_batch
		var halo := _repair_halo_batch if p.repair else _scrap_halo_batch
		var beam := _repair_beacon_batch if p.repair else _scrap_beacon_batch
		if body.count >= body.capacity:
			continue
		var base := SCRAP_RENDER_SCALE * (1.55 if p.value >= 5.0 else 1.25 if p.value >= 2.0 else 1.0)
		var height := 9.2 if p.value >= 5.0 else 7.0 if p.value >= 2.0 else 5.4
		var intensity := 1.0 if p.value >= 5.0 else 0.9 if p.value >= 2.0 else 0.82
		var y := SCRAP_HOVER_HEIGHT + sin(t * 3.6 + p.phase) * 0.24
		var spin := 7.2 if p.homing else 2.6
		var tilt := 0.44 + 0.16 * sin(t * 2.8 + p.phase)
		var size := base * (1.0 + 0.08 * sin(t * 5.2 + p.phase)) * (1.12 if p.homing else 1.0)
		if p.repair:
			var crate := p.value > 20.0
			base = 2.0 if crate else 1.35
			height = 8.8 if crate else 6.2
			intensity = 0.96 if crate else 0.84
			y = HOVER_HEIGHT + 0.55 * base + sin(t * 3.2 + p.phase) * 0.20
			spin = 6.5 if p.homing else 2.4
			tilt = 0.40 + 0.14 * sin(t * 2.4 + p.phase)
			size = base * (1.0 + 0.07 * sin(t * 4.6 + p.phase)) * (1.10 if p.homing else 1.0)
		body.push(p.x, ground + y, p.z, t * spin + p.phase, tilt, 0.0, size, size, size)
		var diam := base * (2.85 if p.repair else 2.45)
		halo.push(p.x, ground + 0.36, p.z, 0.0, 0.0, 0.0, diam, 1.0, diam)
		halo.tint(Color(p.phase / TAU, 0.45 if p.homing else 1.0, 0.0))
		var width := base * (0.82 if p.repair else 0.72)
		beam.push(p.x, ground + 0.35, p.z, 0.0, 0.0, 0.0, width, height * (0.45 if p.homing else 1.0), width)
		beam.tint(Color(p.phase / TAU, 0.22 if p.homing else intensity, 0.0))
	for batch: SimMath.InstanceBatch in batches:
		batch.commit()


func render_all(time_s: float) -> void:
	# Title frames still call render_all. Preserve the warmup instances until
	# end_prewarm_trails() so they actually reach the renderer.
	if not _prewarm_batches.is_empty():
		return
	_fast.set_view(
		SimMath.view_active,
		SimMath.view_cx,
		SimMath.view_cz,
		SimMath.view_ux,
		SimMath.view_uz,
		SimMath.view_half_u,
		SimMath.view_half_v,
	)
	var mask := _fast.render_all(time_s)
	for idx in _batch_nodes_16.size():
		_batch_nodes_16[idx].visible = (mask & (1 << idx)) != 0

	if not _can_abandon:
		_draw_script_pickups(time_s)

	_saw_batch.begin()
	for i in _saw_live:
		var saw_y := DesertTerrain.ground_height(_saw_x[i], _saw_z[i]) + SAW_HEIGHT
		_saw_batch.push(_saw_x[i], saw_y, _saw_z[i], time_s * SAW_SPIN + float(i) * 1.3, 0.0, 0.0, 1.0, 1.0, 1.0)
	_saw_batch.commit()

	if _can_pack_bolts:
		_pack_bolts()
	else:
		_bolt_sheath.begin()
		for bolt in _bolts:
			var thick := _bolt_thickness(bolt)
			for k in bolt.points.size() - 1:
				_push_cord_seg(_bolt_sheath, bolt.points[k], bolt.points[k + 1], thick, BOLT_SHEATH_COLOR)
				_push_cord_seg(_bolt_sheath, bolt.points[k], bolt.points[k + 1], thick * BOLT_CORE, BOLT_CORE_COLOR)
		_bolt_sheath.commit()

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


static func _bolt_thickness(bolt: Bolt) -> float:
	return BOLT_THICKNESS * (0.3 + 0.7 * clampf(bolt.life / BOLT_SECONDS, 0.0, 1.0))


func _pack_bolts() -> void:
	if _bolts.is_empty() and not _bolt_sheath.node.visible:
		return
	# Native code reads the shortest array. Only radii need to change size
	# when a bolt appears or expires. Points and colours retain capacity.
	var count := 0
	for bolt in _bolts:
		count += bolt.points.size() - 1
	count = mini(count, MAX_BOLT_SEGMENTS)
	if _bolt_radii.size() != count:
		_bolt_radii.resize(count)
	var i := 0
	for bolt in _bolts:
		var thick := _bolt_thickness(bolt)
		for k in mini(bolt.points.size() - 1, count - i):
			_bolt_starts[i] = bolt.points[k]
			_bolt_ends[i] = bolt.points[k + 1]
			_bolt_radii[i] = thick
			i += 1
	_fast.call(&"pack_bolt_segments", _bolt_starts, _bolt_ends, _bolt_radii, _bolt_colors,
		_bolt_sheath.multimesh.get_rid(), _bolt_core.multimesh.get_rid())
	_bolt_sheath.node.visible = count > 0
	_bolt_core.node.visible = count > 0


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


