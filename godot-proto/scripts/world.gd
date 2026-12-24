class_name World
extends Node3D

# Direct port of src/world.ts: infinite chunked desert terrain, deterministic
# outposts & wasteland props via MultiMeshInstance3D, breakable barrels,
# rooted swaying/uprootable cacti & trees, and loose rigid-body physics.

const VIEW_RADIUS_CHUNKS := 2
const COLLIDER_CELL := 16.0
const SPAWN_CLEARING := 28.0
const OUTPOST_CHANCE := 0.08
const PLACEMENT_ATTEMPTS := 5
const ROOTED_ID_STRIDE := 256
const LOOSE_CAPACITY := 64
const SWAY_CAPACITY := 8
# Loaded chunks span 20 collider cells; two spare cells each side cover props
# whose radius pokes past a chunk edge.
const GRID_MARGIN := 2
const GRID_SPAN := (VIEW_RADIUS_CHUNKS * 2 + 1) * 4 + GRID_MARGIN * 2
const STACK_MIN_SCALE := 1.0
const STACK_MAX_SCALE := 1.2
const STACK_SPACING := 1.5

# Scrap grouping distribution: keeps the original ~0.275 groupings/chunk rate,
# splitting 70% into open plainfields (3 scraps, clear of obstacles) and 30%
# strewn about wasteland features like abandoned outposts (5-6 scraps).
const PLAINFIELD_SCRAP_PIECES := 3
const FEATURE_SCRAP_MIN := 5
const FEATURE_SCRAP_MAX := 6
const OUTPOST_SCRAP_CHANCE := 0.65
const PLAINFIELD_SCRAP_CHANCE := 0.2092
const SCATTER_FEATURE_SCRAP_CHANCE := 0.0332
const PLAINFIELD_EDGE_MARGIN := 8.0
const PLAINFIELD_OBSTACLE_CLEARANCE := 11.5
const PLAINFIELD_CLUSTER_RADIUS := 2.4
const PLAINFIELD_ATTEMPTS := 24
const FEATURE_SCRAP_CLEARANCE := 3.0
const FEATURE_SCRAP_NEAR_DIST := 7.0
const OUTPOST_SCRAP_MIN_DIST := 7.2
const OUTPOST_SCRAP_MAX_DIST := 11.6
const OUTPOST_SCRAP_SPACING := 3.8
const FEATURE_SCRAP_SPACING := 3.0
const OUTPOST_CLEAR_RADIUS := 18.5

const SCATTER_TABLE := [
	["rockA", 5.0],
	["rockB", 4.0],
	["spire", 1.4],
	["wreck", 1.6],
	["tireStack", 1.0],
	["cactus", 3.0],
	["deadTree", 2.0],
	["pylon", 0.8],
	["wall", 0.7],
]
const SCATTER_TOTAL := 19.5
# Wasteland props per chunk; kept sparse so obstacles (and the drift gaps
# between them) stand out instead of cluttering the desert.
const SCATTER_MIN := 0
const SCATTER_MAX := 2

# Drift gates: paired obstacles with a car-sized gap that pay out EXP when the
# player drifts through. Rolled on their own RNG stream so the rest of the
# chunk layout is unaffected, and placed before scatter so props avoid them.
const GATE_CHANCE := 0.15
const GATE_ATTEMPTS := 4
const GATE_MARGIN := 12.0
const GATE_APPROACH_DIST := 9.0
const GATE_APPROACH_RADIUS := 4.5
const GATE_TABLE := [
	["rocks", 4.0],
	["walls", 2.5],
	["spire", 1.5],
	["wallRock", 1.5],
	["pylons", 1.5],
]
const GATE_TOTAL := 11.0
# Any two obstacles whose facing edges are this far apart form a drift gate,
# whether placed as a gate layout or scattered there by chance.
const GATE_GAP_MIN := 4.2
const GATE_GAP_MAX := 16.0
# Gaps wider than this still count but are "wide": dimmer line, smaller payout.
const GATE_WIDE_GAP := 10.0
const GATE_BUCKET := 28.0
const GATE_LINE_CLEARANCE := 0.9 # other obstacles must stay this far off the gap line
const GATE_SIDE_PROBE := 5.0 # and leave room to drive in/out on both sides
const GATE_SIDE_CLEARANCE := 1.6
const GATE_KEY_QUANT := 4.0


class Contact:
	extends RefCounted
	var hit: bool = false
	var nx: float = 0.0
	var nz: float = 0.0
	var hard: bool = false


class AvoidanceResult:
	extends RefCounted
	var heading: float = 0.0
	var speed_factor: float = 1.0
	var side_bias: float = 0.0
	var avoiding: bool = false


const AVOID_ANGLES := [
	0.0,
	0.22, -0.22,
	0.45, -0.45,
	0.72, -0.72,
	1.05, -1.05,
	1.45, -1.45,
	1.90, -1.90,
	2.35, -2.35,
]
const AVOID_MAX_OBS := 48


class Collider:
	extends RefCounted
	var x: float
	var z: float
	var r: float
	var hard: bool
	var owner: int # placed prop instance; a prop's own colliders never gate each other

	func _init(px: float, pz: float, pr: float, p_hard: bool = true, p_owner: int = 0) -> void:
		x = px
		z = pz
		r = pr
		hard = p_hard
		owner = p_owner


# A cactus or dead tree standing in the ground (Rooted.state).
#
#   ROOTED --struck, but its roots hold--> SWAYING --comes to rest, or pushed out by a newer sway--> ROOTED
#   ROOTED / SWAYING --struck harder than its roots hold, or shoved with no roots--> UPROOTED
#
# _bend(), _settle() and _uproot() are the only transitions. A SWAYING plant is
# in _swaying and drawn with the loose bodies; its place in the instance batch
# is parked in saved_xform. An UPROOTED plant has become a loose body, has no
# collider, and stays uprooted for the rest of the run (_uprooted remembers it
# across chunk reloads).
const PLANT_ROOTED := 0
const PLANT_SWAYING := 1
const PLANT_UPROOTED := 2

# _center_cx / _center_cz before the first update_around() of a world.
const NO_CENTER := 999999


class Rooted:
	extends RefCounted
	var id: int
	var prop_name: String
	var x: float
	var y: float
	var z: float
	var r: float
	var yaw: float
	var scale: float
	var scale_y: float
	var solid: bool
	var state: int = PLANT_ROOTED
	var list: Array # Array[Transform3D]
	var index: int
	var group: Array # Array[Rooted] or empty
	var chunk_key: Vector2i = Vector2i.ZERO
	var saved_xform: Variant = null # Transform3D while PLANT_SWAYING
	var hold: float = 0.0
	var tear: float = 0.0
	var lean_x: float = 0.0
	var lean_z: float = 0.0
	var sway_x: float = 0.0
	var sway_z: float = 0.0


class ChunkData:
	extends RefCounted
	var cx: int
	var cz: int
	var ground: MeshInstance3D
	var placements: Dictionary = {} # String -> Array[Transform3D]
	var colliders: Array[Collider] = []
	var rooted: Array[Rooted] = []
	var cache_count: int = 0
	var prop_count: int = 0
	var reserved := PackedVector3Array() # (x, z, radius) kept clear of scatter


var on_spawn_cache: Callable
# Called once per run for each train depot as it streams in: (Vector3(x, z, heading)).
var on_spawn_depot: Callable

var _props: Dictionary = {} # String -> Props.PropDef
var _prop_meshes: Dictionary = {} # String -> MultiMeshInstance3D
var _loose_batches: Dictionary = {} # String -> SimMath.InstanceBatch
var _chunks: Dictionary = {} # Vector2i -> ChunkData

# Broadphase grid over the loaded chunks, rebuilt whenever the chunk set changes.
# Stored as flat cell-sorted arrays (cell c owns entries start[c] .. start[c + 1])
# so the per-enemy queries below read packed floats instead of hashing Vector2i
# keys and walking object buckets. Entries keep the order the old dictionary
# buckets had, so collision results are unchanged.
var _fast: FastWorld = FastWorld.new()
var _loose_xs := PackedFloat64Array()
var _loose_zs := PackedFloat64Array()
var _loose_rs := PackedFloat64Array()
var _enemy_shove := LooseSystem.ShoveResult.new()
var _grid_ox := 0
var _grid_oz := 0
var _col_start := PackedInt32Array()
var _col_x := PackedFloat64Array()
var _col_z := PackedFloat64Array()
var _col_r := PackedFloat64Array()
var _col_hard := PackedByteArray()
var _root_start := PackedInt32Array()
var _root_x := PackedFloat64Array()
var _root_z := PackedFloat64Array()
var _root_r := PackedFloat64Array()
var _root_hold := PackedFloat64Array()
var _root_obj: Array[Rooted] = []
var _uprooted: Dictionary = {} # int -> bool
var _gates: Dictionary = {} # Vector2i key -> DriftGate
var _cleared_gates: Dictionary = {} # Vector2i key -> bool
var _fading_gates: Array[DriftGate] = []
# Set when streaming changed the chunks. The gates are refreshed by a later
# step_world() that has no ground mesh to build, so a chunk crossing spreads
# its work over several frames instead of landing it all on one.
var _gates_stale := false
var _spawned_caches: Dictionary = {} # String -> bool
var _loose := LooseSystem.new()
var _swaying: Array[Rooted] = []
var _sway_drawn := 0 # swaying plants in the loose batches as last drawn
var _strain := Roots.StrainResult.new()
var _loose_contact := Contact.new()
var _ground_heights := PackedFloat64Array() # scratch for _create_ground
# Chunks streamed in while driving get their ground mesh a frame or so later,
# one per frame, so crossing a chunk edge does not build a whole row of meshes
# at once. They sit two chunks out, beyond the camera's normal view.
var _pending_ground: Array[ChunkData] = []
var _material: Material
var _ground_material: Material
var _center_cx := NO_CENTER
var _center_cz := NO_CENTER
var _last_placed_footprint := 0.0
var _resolve_callable: Callable
var _avoid_obs_x := PackedFloat32Array()
var _avoid_obs_z := PackedFloat32Array()
var _avoid_obs_r := PackedFloat32Array()


func setup(scenery_material: Material, ground_material: Material) -> void:
	_material = scenery_material
	_ground_material = ground_material
	_props = Props.build_props()
	_resolve_callable = Callable(self, "_resolve_obstruction")
	_avoid_obs_x.resize(AVOID_MAX_OBS)
	_avoid_obs_z.resize(AVOID_MAX_OBS)
	_avoid_obs_r.resize(AVOID_MAX_OBS)
	_col_start.resize(GRID_SPAN * GRID_SPAN + 1)
	_root_start.resize(GRID_SPAN * GRID_SPAN + 1)

	for prop_name: String in _props.keys():
		var prop: Props.PropDef = _props[prop_name]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = prop.mesh
		mm.custom_aabb = SimMath.HUGE_AABB
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Prop_" + prop_name
		mmi.multimesh = mm
		mmi.material_override = _material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if prop.casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visible = false
		add_child(mmi)
		_prop_meshes[prop_name] = mmi

		if prop.loose != null:
			_loose_batches[prop_name] = SimMath.InstanceBatch.new(
				self,
				prop.mesh,
				_material,
				LOOSE_CAPACITY,
				false,
				prop.casts_shadow,
				"Loose_" + prop_name,
			)


func dress_props(meshes_by_prop: Dictionary) -> void:
	for prop_name: String in _props:
		var prop: Props.PropDef = _props[prop_name]
		var mesh: Mesh = meshes_by_prop.get(prop_name, prop.mesh)
		(_prop_meshes[prop_name] as MultiMeshInstance3D).multimesh.mesh = mesh
		if _loose_batches.has(prop_name):
			(_loose_batches[prop_name] as SimMath.InstanceBatch).multimesh.mesh = mesh


func reset_world() -> void:
	_pending_ground.clear()
	_loose.clear()
	_uprooted.clear()
	_fast.reset_uprooted()
	_fast.clear_loose_bounds()
	_cleared_gates.clear()
	_fading_gates.clear()
	for gate: DriftGate in _gates.values():
		gate.dispose()
	_gates.clear()
	_spawned_caches.clear()
	_swaying.clear()
	for chunk: ChunkData in _chunks.values():
		_dispose_chunk(chunk)
	_chunks.clear()
	_clear_collider_grid()
	_gates_stale = false
	_center_cx = NO_CENTER
	_center_cz = NO_CENTER
	_render_loose()


func _dispose_chunk(chunk: ChunkData) -> void:
	for r in chunk.rooted:
		r.group.clear()
	chunk.rooted.clear()
	chunk.colliders.clear()
	chunk.placements.clear()
	if is_instance_valid(chunk.ground):
		chunk.ground.queue_free()


func _exit_tree() -> void:
	for chunk: ChunkData in _chunks.values():
		for r in chunk.rooted:
			r.group.clear()
		chunk.rooted.clear()
	_chunks.clear()
	_pending_ground.clear()
	_swaying.clear()
	_clear_collider_grid()


func step_world(dt: float, focus_x: float, focus_z: float) -> void:
	if not _pending_ground.is_empty():
		_build_pending_ground()
	elif _gates_stale:
		_gates_stale = false
		_refresh_gates()
	for i in range(_fading_gates.size() - 1, -1, -1):
		if not _fading_gates[i].animate(dt):
			_fading_gates.remove_at(i)
	_loose.step(dt, focus_x, focus_z, _resolve_callable, _fast)
	_sync_loose_bounds()
	for i in range(_swaying.size() - 1, -1, -1):
		var plant := _swaying[i]
		if not Roots.sway(plant, dt):
			_settle(plant)
	_render_loose()


func get_loose_bodies() -> Array[LooseSystem.LooseBody]:
	return _loose.bodies


func drain_wreck_events() -> Array[LooseSystem.WreckHitEvent]:
	if _loose.wreck_events.is_empty():
		return []
	var out: Array[LooseSystem.WreckHitEvent] = _loose.wreck_events.duplicate()
	_loose.wreck_events.clear()
	return out


func shove(
	mover: Variant,
	radius: float,
	mass: float,
	out: LooseSystem.ShoveResult,
	plow_mass: float = 0.0,
	plow_wedge: float = 0.0,
	plow_lift: float = 0.0,
	plow_extend: float = 0.0,
	heading: float = 0.0,
) -> LooseSystem.ShoveResult:
	var mx: float = mover.x
	var mz: float = mover.z
	var fx := sin(heading) if plow_extend > 0.0 else 0.0
	var fz := cos(heading) if plow_extend > 0.0 else 0.0
	var query_r := radius + plow_extend
	var min_x := maxi(int(floor((mx - query_r) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor((mx + query_r) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor((mz - query_r) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor((mz + query_r) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
	var torn := 0
	var grip := 0.0
	var grip_recoil := 0.0
	var grip_x := 0.0
	var grip_z := 0.0

	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			for k in range(_root_start[row + gx], _root_start[row + gx + 1]):
				var reach := radius + _root_r[k]
				var cx := mx
				var cz := mz
				if plow_extend > 0.0:
					var t := clampf((_root_x[k] - mx) * fx + (_root_z[k] - mz) * fz, 0.0, plow_extend)
					cx = mx + fx * t
					cz = mz + fz * t
				var dx := _root_x[k] - cx
				var dz := _root_z[k] - cz
				if dx * dx + dz * dz >= reach * reach:
					continue
				var plant := _root_obj[k]
				if plant.state == PLANT_UPROOTED:
					continue
				if plant.hold > 0.0:
					var outcome := Roots.strain(plant, mover, radius, mass, _strain, plow_mass, plow_extend, heading)
					# A plant that holds pushes the mover back out of itself.
					mx = mover.x
					mz = mover.z
					grip += _strain.impulse
					grip_recoil += _strain.recoil
					grip_x += _strain.x * _strain.impulse
					grip_z += _strain.z * _strain.impulse
					if outcome != Roots.OUTCOME_TORN:
						if _strain.impulse > 0.0:
							_bend(plant)
						continue
					torn += 1
				elif plant.group.is_empty():
					var prop: Props.PropDef = _props[plant.prop_name]
					if prop.loose != null and prop.loose.points.size() > 1 and not _hits_loose_points(plant, prop.loose, mx, mz, radius, plow_extend, fx, fz):
						continue
				_uproot(plant)

	_loose.shove(mover, radius, mass, out, plow_mass, plow_wedge, plow_lift, plow_extend, heading)
	out.torn = torn
	if grip > 0.0:
		var total := out.impulse + grip
		out.x = (out.x * out.impulse + grip_x) / total
		out.z = (out.z * out.impulse + grip_z) / total
		out.impulse = total
		out.recoil += grip_recoil
		out.hit = true
	return out


func update_around(sim_x: float, sim_z: float) -> void:
	var cx := int(floor(sim_x / DesertTerrain.CHUNK_SIZE))
	var cz := int(floor(sim_z / DesertTerrain.CHUNK_SIZE))
	if cx == _center_cx and cz == _center_cz:
		return
	# A fresh world has to be fully drawn on its first frame.
	var defer_ground := _center_cx != NO_CENTER
	_center_cx = cx
	_center_cz = cz

	var wanted: Dictionary = {}
	for dz in range(-VIEW_RADIUS_CHUNKS, VIEW_RADIUS_CHUNKS + 1):
		for dx in range(-VIEW_RADIUS_CHUNKS, VIEW_RADIUS_CHUNKS + 1):
			var key := Vector2i(cx + dx, cz + dz)
			wanted[key] = true
			if not _chunks.has(key):
				_chunks[key] = _create_chunk(cx + dx, cz + dz, defer_ground)

	var to_remove: Array[Vector2i] = []
	for key: Vector2i in _chunks.keys():
		if not wanted.has(key):
			to_remove.append(key)
	for key in to_remove:
		var chunk: ChunkData = _chunks[key]
		_dispose_chunk(chunk)
		_chunks.erase(key)

	for i in range(_swaying.size() - 1, -1, -1):
		var home_key := _swaying[i].chunk_key
		if not _chunks.has(home_key):
			_swaying.remove_at(i)

	_rebuild_all_instances()
	_rebuild_collider_grid()
	if defer_ground:
		_gates_stale = true
	else:
		_refresh_gates()


func resolve(body: Variant, radius: float, contact: Contact) -> Contact:
	contact.hit = false
	contact.hard = false
	var bx: float = body.x
	var bz: float = body.z
	var min_x := maxi(int(floor((bx - radius) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor((bx + radius) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor((bz - radius) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor((bz + radius) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
	var hit := false
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			for k in range(_col_start[row + gx], _col_start[row + gx + 1]):
				var dx := bx - _col_x[k]
				var dz := bz - _col_z[k]
				var reach := radius + _col_r[k]
				var dist_sq := dx * dx + dz * dz
				if dist_sq >= reach * reach:
					continue
				var dist := sqrt(dist_sq)
				if dist < 0.001:
					dist = 0.001
				var nx := dx / dist
				var nz := dz / dist
				bx = _col_x[k] + nx * reach
				bz = _col_z[k] + nz * reach
				hit = true
				contact.nx = nx
				contact.nz = nz
				if _col_hard[k] != 0:
					contact.hard = true
	if hit:
		body.x = bx
		body.z = bz
		contact.hit = true
	return contact


func _resolve_obstruction(body: LooseSystem.LooseBody, radius: float, out: LooseSystem.Obstruction) -> void:
	var c := _loose_contact
	resolve(body, radius, c)
	out.hit = c.hit
	out.nx = c.nx
	out.nz = c.nz


func steer_around_obstacles(
	x: float,
	z: float,
	heading: float,
	desired_heading: float,
	radius: float,
	speed: float,
	mass: float,
	turn_rate: float,
	target_dist: float,
	prev_side: float,
	out: AvoidanceResult,
) -> AvoidanceResult:
	out.heading = desired_heading
	out.speed_factor = 1.0
	out.side_bias = prev_side
	out.avoiding = false

	var turn_pad := clampf(speed / maxf(0.6, turn_rate) * 0.25, 0.0, 7.0)
	var base_look := clampf(radius * 2.5 + speed * 0.5 + turn_pad, 9.0, 26.0)
	var lookahead := minf(base_look, maxf(radius + 1.5, target_dist))

	var dfx := sin(desired_heading)
	var dfz := cos(desired_heading)
	var cfx := sin(heading)
	var cfz := cos(heading)

	var end_x1 := x + dfx * lookahead
	var end_z1 := z + dfz * lookahead
	var end_x2 := x + cfx * (lookahead * 0.75)
	var end_z2 := z + cfz * (lookahead * 0.75)
	var pad := radius + 5.0
	var min_x := maxi(int(floor((minf(x, minf(end_x1, end_x2)) - pad) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor((maxf(x, maxf(end_x1, end_x2)) + pad) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor((minf(z, minf(end_z1, end_z2)) - pad) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor((maxf(z, maxf(end_z1, end_z2)) + pad) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)

	var obs_count := 0
	var root_hold_limit := mass * maxf(speed, 12.0) * 0.58
	var max_range_sq := (lookahead + pad) * (lookahead + pad)

	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var cell := row + gx
			for k in range(_col_start[cell], _col_start[cell + 1]):
				var rx := _col_x[k] - x
				var rz := _col_z[k] - z
				if rx * rx + rz * rz > max_range_sq:
					continue
				if obs_count < AVOID_MAX_OBS:
					_avoid_obs_x[obs_count] = rx
					_avoid_obs_z[obs_count] = rz
					_avoid_obs_r[obs_count] = _col_r[k] + radius + 0.9
					obs_count += 1
			for k in range(_root_start[cell], _root_start[cell + 1]):
				# Heavy vehicles plow through weak plants; lighter ones steer around trees/cacti that bounce them
				var hold := _root_hold[k]
				if hold <= 0.0 or hold < root_hold_limit:
					continue
				var rx := _root_x[k] - x
				var rz := _root_z[k] - z
				if rx * rx + rz * rz > max_range_sq:
					continue
				if _root_obj[k].state == PLANT_UPROOTED:
					continue
				if obs_count < AVOID_MAX_OBS:
					_avoid_obs_x[obs_count] = rx
					_avoid_obs_z[obs_count] = rz
					_avoid_obs_r[obs_count] = _root_r[k] + radius + 0.75
					obs_count += 1

	if obs_count == 0:
		return out

	# Fast path: if both the desired heading and immediate current heading are completely clear, keep going
	var desired_free := _ray_free_dist(dfx, dfz, lookahead, obs_count)
	var current_free := _ray_free_dist(cfx, cfz, lookahead * 0.65, obs_count)
	if desired_free >= lookahead - 0.01 and current_free >= lookahead * 0.65 - 0.01:
		return out

	out.avoiding = true

	var best_heading := desired_heading
	var best_score := -INF
	var best_free := 0.0
	var best_offset := 0.0

	for offset: float in AVOID_ANGLES:
		var cand := SimMath.wrap_angle(desired_heading + offset)
		var ux := sin(cand)
		var uz := cos(cand)
		var free_d := _ray_free_dist(ux, uz, lookahead, obs_count)
		var clear_ratio := free_d / lookahead
		var goal_align := cos(offset)
		var turn_diff := absf(SimMath.wrap_angle(cand - heading))
		var heading_align := cos(turn_diff)

		var side_bonus := 0.0
		if prev_side != 0.0 and offset != 0.0 and (offset * prev_side > 0.0):
			side_bonus = 0.28

		# Strongly prioritize unobstructed rays; among clear rays pick the one closest to the goal & current heading
		var score := clear_ratio * 3.6 + goal_align * 1.15 + heading_align * 0.55 + side_bonus
		if free_d >= lookahead - 0.01:
			score += 0.9
		if score > best_score:
			best_score = score
			best_heading = cand
			best_free = free_d
			best_offset = offset

	out.heading = best_heading
	if absf(best_offset) > 0.05:
		out.side_bias = signf(best_offset)
	elif prev_side == 0.0:
		out.side_bias = 1.0 if SimMath.wrap_angle(best_heading - heading) >= 0.0 else -1.0

	# Slow down smoothly when forced into a sharp turn or close to an obstacle
	var turn_need := absf(SimMath.wrap_angle(best_heading - heading))
	var tight := clampf(best_free / maxf(4.0, lookahead * 0.55), 0.35, 1.0)
	var turn_slow := clampf(1.0 - maxf(0.0, turn_need - 0.55) * 0.38, 0.45, 1.0)
	out.speed_factor = minf(tight, turn_slow)
	return out


func _ray_free_dist(ux: float, uz: float, max_dist: float, obs_count: int) -> float:
	var best := max_dist
	for i in obs_count:
		var rx := _avoid_obs_x[i]
		var rz := _avoid_obs_z[i]
		var r := _avoid_obs_r[i]
		var r_sq := r * r
		var dist_sq := rx * rx + rz * rz
		var proj := rx * ux + rz * uz
		if dist_sq < r_sq:
			# Already inside safety margin: block rays heading deeper into the obstacle, allow escape rays
			if proj > -0.15:
				return 0.0
			continue
		if proj <= 0.0 or proj - r >= best:
			continue
		var perp_sq := dist_sq - proj * proj
		if perp_sq >= r_sq:
			continue
		var hit_d := proj - sqrt(r_sq - perp_sq)
		if hit_d < best:
			best = maxf(0.0, hit_d)
	return best


func _pick_scatter(rng: SimMath.SeededRng) -> String:
	var roll := rng.next() * SCATTER_TOTAL
	for entry in SCATTER_TABLE:
		roll -= entry[1]
		if roll <= 0.0:
			return entry[0]
	return "rockA"


func _build_pending_ground() -> void:
	while not _pending_ground.is_empty():
		var chunk: ChunkData = _pending_ground.pop_front()
		# Skip chunks that were unloaded again before their turn came.
		if _chunks.get(Vector2i(chunk.cx, chunk.cz)) != chunk:
			continue
		chunk.ground = _create_ground(chunk.cx, chunk.cz)
		add_child(chunk.ground)
		return


func _create_chunk(cx: int, cz: int, defer_ground: bool = false) -> ChunkData:
	var chunk := ChunkData.new()
	chunk.cx = cx
	chunk.cz = cz
	if defer_ground:
		_pending_ground.append(chunk)
	else:
		chunk.ground = _create_ground(cx, cz)
		add_child(chunk.ground)

	var rng := SimMath.SeededRng.new(int(floor(SimMath.hash2(cx, cz) * 4294967296.0)))
	var origin_x := float(cx) * DesertTerrain.CHUNK_SIZE
	var origin_z := float(cz) * DesertTerrain.CHUNK_SIZE

	_place_depot(chunk, origin_x, origin_z)

	var has_outpost := false
	var outpost_x := 0.0
	var outpost_z := 0.0
	var outpost_facing := 0.0
	if rng.next() < OUTPOST_CHANCE:
		outpost_x = origin_x + lerpf(18.0, 46.0, rng.next())
		outpost_z = origin_z + lerpf(18.0, 46.0, rng.next())
		outpost_facing = rng.next() * TAU
		# An outpost is laid out as a ring; one cut by the railway is left out whole.
		if not Rails.near_track(outpost_x, outpost_z, OUTPOST_CLEAR_RADIUS + Rails.TRACK_CLEARANCE) and not Rails.near_depot(outpost_x, outpost_z, OUTPOST_CLEAR_RADIUS):
			has_outpost = _place_outpost(chunk, outpost_x, outpost_z, outpost_facing, rng)
	if not has_outpost:
		_place_drift_gate(chunk, origin_x, origin_z)

	var features: Array[Dictionary] = []
	var scatter_count := SCATTER_MIN + int(floor(rng.next() * float(SCATTER_MAX - SCATTER_MIN + 1)))
	for _i in scatter_count:
		var scatter_name := _pick_scatter(rng)
		for _attempt in PLACEMENT_ATTEMPTS:
			var px := origin_x + rng.next() * DesertTerrain.CHUNK_SIZE
			var pz := origin_z + rng.next() * DesertTerrain.CHUNK_SIZE
			var yaw := rng.next() * TAU
			var placed := false
			if scatter_name == "tireStack":
				placed = _place_stack(chunk, Props.TIRE_STACK, Props.TIRE_STACK_FOOTPRINT, px, pz, yaw, rng)
			else:
				placed = _place(chunk, scatter_name, px, pz, yaw, rng)
			if placed:
				features.append({
					"name": scatter_name,
					"x": px,
					"z": pz,
					"footprint": _last_placed_footprint,
					"priority": _feature_priority(scatter_name),
					"solid": _is_solid_obstacle_prop(scatter_name),
				})
				break

	_place_chunk_scraps(chunk, origin_x, origin_z, has_outpost, outpost_x, outpost_z, outpost_facing, features, rng)

	for _i in 16:
		_place_decor(chunk, "pebble", origin_x + rng.next() * DesertTerrain.CHUNK_SIZE, origin_z + rng.next() * DesertTerrain.CHUNK_SIZE, rng.next() * TAU, rng)
	for _i in 9:
		_place_decor(chunk, "shrub", origin_x + rng.next() * DesertTerrain.CHUNK_SIZE, origin_z + rng.next() * DesertTerrain.CHUNK_SIZE, rng.next() * TAU, rng)

	return chunk


# Pebbles and shrubs have no collider, so _fits() never sees them; this keeps
# them off the railway and out of depot yards.
func _place_decor(chunk: ChunkData, prop_name: String, x: float, z: float, yaw: float, rng: SimMath.SeededRng) -> void:
	if Rails.near_track(x, z, Rails.TRACK_DECOR_CLEARANCE) or Rails.near_depot(x, z, -8.0):
		return
	_place(chunk, prop_name, x, z, yaw, rng)


# Adds the colliders of any train depot that reaches into this chunk (the
# buildings themselves are drawn by Rails), and announces a depot whose centre
# is here the first time it streams in.
func _place_depot(chunk: ChunkData, origin_x: float, origin_z: float) -> void:
	var mid_x := origin_x + DesertTerrain.CHUNK_SIZE * 0.5
	var mid_z := origin_z + DesertTerrain.CHUNK_SIZE * 0.5
	var found: Variant = Rails.depot_near(mid_x, mid_z, DesertTerrain.CHUNK_SIZE * 0.75)
	if found == null:
		return
	var depot: Vector3 = found
	var owner := chunk.prop_count
	chunk.prop_count += 1
	for local: Vector3 in Rails.DEPOT_COLLIDERS:
		var at := Rails.depot_point(depot, local.x, local.y)
		if at.x < origin_x or at.x >= origin_x + DesertTerrain.CHUNK_SIZE or at.y < origin_z or at.y >= origin_z + DesertTerrain.CHUNK_SIZE:
			continue
		chunk.colliders.append(Collider.new(at.x, at.y, local.z, true, owner))
	if depot.x < origin_x or depot.x >= origin_x + DesertTerrain.CHUNK_SIZE or depot.y < origin_z or depot.y >= origin_z + DesertTerrain.CHUNK_SIZE:
		return
	var depot_id := "depot:%d:%d" % [int(round(depot.x)), int(round(depot.y))]
	if not _spawned_caches.has(depot_id):
		_spawned_caches[depot_id] = true
		if on_spawn_depot.is_valid():
			on_spawn_depot.call(depot)


# Returns the first live gate the move (x0,z0)->(x1,z1) crosses, or null.
func find_gate_crossing(x0: float, z0: float, x1: float, z1: float) -> DriftGate:
	for gate: DriftGate in _gates.values():
		if gate.state == DriftGate.LIVE and gate.crossed_by(x0, z0, x1, z1):
			return gate
	return null


func clear_gate(gate: DriftGate) -> void:
	if gate.state != DriftGate.LIVE:
		return
	gate.mark_cleared()
	_cleared_gates[gate.key] = true
	_fading_gates.append(gate)


func _pick_gate_kind(rng: SimMath.SeededRng) -> String:
	var roll := rng.next() * GATE_TOTAL
	for entry in GATE_TABLE:
		roll -= entry[1]
		if roll <= 0.0:
			return entry[0]
	return "rocks"


# Gate pieces are laid out along the gap axis u = (sin theta, cos theta).
# Each piece: [prop, centre distance from gate centre (signed), local angle
# of the prop's gap-facing direction, scale, inner reach from its centre].
func _gate_pieces(kind: String, rng: SimMath.SeededRng) -> Dictionary:
	var gap := 7.0
	var near: Array = [] # piece on the -u side, facing +u
	var far: Array = [] # piece on the +u side, facing -u
	match kind:
		"rocks":
			gap = lerpf(6.6, 8.4, rng.next())
			var big := lerpf(2.6, 3.3, rng.next())
			var small := lerpf(1.5, 1.9, rng.next())
			near = ["rockA", rng.next() * TAU, big, 1.05 * big]
			far = ["rockB", rng.next() * TAU, small, 1.25 * small]
		"walls":
			gap = lerpf(6.6, 8.0, rng.next())
			var s := lerpf(1.08, 1.25, rng.next())
			near = ["wall", PI * 0.5, s, 4.8 * s]
			far = ["wall", PI * 0.5, s, 4.8 * s]
		"spire":
			gap = lerpf(7.2, 9.0, rng.next())
			var s := lerpf(0.95, 1.12, rng.next())
			var rock := lerpf(2.2, 2.8, rng.next())
			# Spire's skirt boulders sit roughly along local (0.9, 0.45); keep
			# its clean flank (-0.5, 0.87) facing the gap.
			near = ["spire", atan2(-0.5, 0.87), s, 3.45 * s]
			far = ["rockA", rng.next() * TAU, rock, 1.05 * rock]
		"wallRock":
			gap = lerpf(6.8, 8.2, rng.next())
			var s := lerpf(1.08, 1.25, rng.next())
			var rock := lerpf(2.4, 3.1, rng.next())
			near = ["wall", PI * 0.5, s, 4.8 * s]
			far = ["rockA", rng.next() * TAU, rock, 1.05 * rock]
		"pylons":
			gap = lerpf(6.2, 7.4, rng.next())
			var s := lerpf(1.1, 1.25, rng.next())
			near = ["pylon", 0.0, s, 0.55 * s]
			far = ["pylon", 0.0, s, 0.55 * s]
	if rng.next() < 0.5:
		var swap := near
		near = far
		far = swap
	return { "gap": gap, "near": near, "far": far }


func _prop_footprint(prop_name: String, scale: float) -> float:
	var prop: Props.PropDef = _props[prop_name]
	var footprint := 0.0
	for c in prop.colliders:
		footprint = maxf(footprint, sqrt(c.x * c.x + c.z * c.z) + c.r)
	return footprint * scale


func _place_drift_gate(chunk: ChunkData, origin_x: float, origin_z: float) -> void:
	var rng := SimMath.SeededRng.new(int(floor(SimMath.hash2(chunk.cx * 31 + 7, chunk.cz * 17 - 3) * 4294967296.0)))
	if rng.next() >= GATE_CHANCE:
		return
	var kind := _pick_gate_kind(rng)
	var layout := _gate_pieces(kind, rng)
	var gap: float = layout["gap"]
	var near: Array = layout["near"]
	var far: Array = layout["far"]
	var span := DesertTerrain.CHUNK_SIZE - GATE_MARGIN * 2.0
	for _attempt in GATE_ATTEMPTS:
		var gx := origin_x + GATE_MARGIN + rng.next() * span
		var gz := origin_z + GATE_MARGIN + rng.next() * span
		var theta := rng.next() * TAU
		var ux := sin(theta)
		var uz := cos(theta)
		var near_d := -(gap * 0.5 + float(near[3]))
		var far_d := gap * 0.5 + float(far[3])
		var nx := gx + ux * near_d
		var nz := gz + uz * near_d
		var fx := gx + ux * far_d
		var fz := gz + uz * far_d
		if not _fits(chunk, nx, nz, _prop_footprint(near[0], near[2])):
			continue
		if not _fits(chunk, fx, fz, _prop_footprint(far[0], far[2])):
			continue
		# Keep the run-up and exit on both sides of the gap open.
		var px := uz
		var pz := -ux
		var approach_ok := true
		for side in [-1.0, 0.0, 1.0]:
			if not _fits(chunk, gx + px * GATE_APPROACH_DIST * side, gz + pz * GATE_APPROACH_DIST * side, GATE_APPROACH_RADIUS):
				approach_ok = false
				break
		if not approach_ok:
			continue

		# Yaw that turns the prop's gap-facing local angle onto the world axis.
		_place(chunk, near[0], nx, nz, theta - float(near[1]), rng, false, 1.0, 0.0, [], float(near[2]))
		_place(chunk, far[0], fx, fz, theta + PI - float(far[1]), rng, false, 1.0, 0.0, [], float(far[2]))
		for side in [-1.0, 0.0, 1.0]:
			chunk.reserved.append(Vector3(gx + px * GATE_APPROACH_DIST * side, gz + pz * GATE_APPROACH_DIST * side, GATE_APPROACH_RADIUS))
		return


# Finds every car-sized gap between two obstacles in the loaded world and keeps
# one DriftGate per gap. Gates already built are kept as-is; gates whose
# obstacles unloaded are dropped.
func _refresh_gates() -> void:
	var xs := PackedFloat64Array()
	var zs := PackedFloat64Array()
	var rs := PackedFloat64Array()
	var owners := PackedInt64Array()
	var buckets: Dictionary = {} # Vector2i -> PackedInt32Array
	# Each owner also gets a small serial number, so a pair of owners makes a
	# plain integer key below.
	var serials := PackedInt32Array()
	var serial_of: Dictionary = {} # owner -> serial
	for chunk: ChunkData in _chunks.values():
		var chunk_key_num := (chunk.cx + 32768) * 65536 + (chunk.cz + 32768)
		for col in chunk.colliders:
			var i := xs.size()
			xs.append(col.x)
			zs.append(col.z)
			rs.append(col.r)
			var owner := chunk_key_num * 4096 + col.owner
			owners.append(owner)
			if not serial_of.has(owner):
				serial_of[owner] = serial_of.size()
			serials.append(serial_of[owner])
			var b := Vector2i(int(floor(col.x / GATE_BUCKET)), int(floor(col.z / GATE_BUCKET)))
			if not buckets.has(b):
				buckets[b] = PackedInt32Array()
			var arr: PackedInt32Array = buckets[b]
			arr.append(i)
			buckets[b] = arr

	# Closest collider pair for each pair of nearby props; range-checked after,
	# so a prop's nearer collider can't be skipped in favour of one behind it.
	var best: Dictionary = {} # owner serial pair -> Vector3(gap, i, j)
	for b: Vector2i in buckets.keys():
		var mine: PackedInt32Array = buckets[b]
		for oz in range(-1, 2):
			for ox in range(-1, 2):
				var nb := Vector2i(b.x + ox, b.y + oz)
				if not buckets.has(nb):
					continue
				var theirs: PackedInt32Array = buckets[nb]
				for i in mine:
					for j in theirs:
						if j <= i or owners[i] == owners[j]:
							continue
						var dx := xs[j] - xs[i]
						var dz := zs[j] - zs[i]
						var reach := rs[i] + rs[j] + GATE_GAP_MAX
						if dx * dx + dz * dz > reach * reach:
							continue
						var gap := sqrt(dx * dx + dz * dz) - rs[i] - rs[j]
						var pair_key := mini(serials[i], serials[j]) * 1048576 + maxi(serials[i], serials[j])
						var prev: Variant = best.get(pair_key)
						if prev == null or gap < (prev as Vector3).x:
							best[pair_key] = Vector3(gap, i, j)

	# Narrowest first; a wider gap whose line would cross an accepted one is
	# dropped so clusters don't turn into a tangle of overlapping lines.
	var cands: Array = best.values()
	cands.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.x < q.x)
	var accepted := PackedFloat64Array() # ax, az, bx, bz per accepted gate
	# Props that already have a narrow gap; they get no extra wide-gap lines, so
	# clusters show their best gaps instead of a web. Narrow gaps sort first.
	var narrow_owners: Dictionary = {}
	var wanted: Dictionary = {}
	for cand: Vector3 in cands:
		if cand.x < GATE_GAP_MIN or cand.x > GATE_GAP_MAX:
			continue
		var i := int(cand.y)
		var j := int(cand.z)
		var is_wide := cand.x > GATE_WIDE_GAP
		if is_wide and (narrow_owners.has(owners[i]) or narrow_owners.has(owners[j])):
			continue
		var d := sqrt((xs[j] - xs[i]) ** 2 + (zs[j] - zs[i]) ** 2)
		var ux := (xs[j] - xs[i]) / d
		var uz := (zs[j] - zs[i]) / d
		var ax := xs[i] + ux * rs[i]
		var az := zs[i] + uz * rs[i]
		var bx := xs[j] - ux * rs[j]
		var bz := zs[j] - uz * rs[j]
		var mx := (ax + bx) * 0.5
		var mz := (az + bz) * 0.5
		if not _gate_is_open(xs, zs, rs, buckets, i, j, ax, az, bx, bz, uz, -ux):
			continue
		var crosses := false
		for n in range(0, accepted.size(), 4):
			if _segments_cross(ax, az, bx, bz, accepted[n], accepted[n + 1], accepted[n + 2], accepted[n + 3]):
				crosses = true
				break
		if crosses:
			continue
		var key := Vector2i(int(round(mx * GATE_KEY_QUANT)), int(round(mz * GATE_KEY_QUANT)))
		if wanted.has(key):
			continue
		wanted[key] = true
		accepted.append_array([ax, az, bx, bz])
		if not is_wide:
			narrow_owners[owners[i]] = true
			narrow_owners[owners[j]] = true
		if _gates.has(key):
			continue
		var gate := DriftGate.new(key, ax, az, bx, bz, is_wide)
		if _cleared_gates.has(key):
			gate.mark_spent()
		gate.build_mesh(self)
		_gates[key] = gate

	for key: Vector2i in _gates.keys():
		if not wanted.has(key):
			var gate: DriftGate = _gates[key]
			_fading_gates.erase(gate)
			gate.dispose()
			_gates.erase(key)


static func _segments_cross(ax: float, az: float, bx: float, bz: float, cx: float, cz: float, dx: float, dz: float) -> bool:
	var d1 := (bx - ax) * (cz - az) - (bz - az) * (cx - ax)
	var d2 := (bx - ax) * (dz - az) - (bz - az) * (dx - ax)
	var d3 := (dx - cx) * (az - cz) - (dz - cz) * (ax - cx)
	var d4 := (dx - cx) * (bz - cz) - (dz - cz) * (bx - cx)
	return d1 * d2 < 0.0 and d3 * d4 < 0.0


# The gap line must not pass through a third obstacle, and both sides of the
# gap need room to drive through (otherwise it's a dead-end pocket).
func _gate_is_open(
	xs: PackedFloat64Array,
	zs: PackedFloat64Array,
	rs: PackedFloat64Array,
	buckets: Dictionary,
	edge_a: int,
	edge_b: int,
	ax: float,
	az: float,
	bx: float,
	bz: float,
	px: float,
	pz: float,
) -> bool:
	var mx := (ax + bx) * 0.5
	var mz := (az + bz) * 0.5
	var b := Vector2i(int(floor(mx / GATE_BUCKET)), int(floor(mz / GATE_BUCKET)))
	var sx := bx - ax
	var sz := bz - az
	var len_sq := sx * sx + sz * sz
	for oz in range(-1, 2):
		for ox in range(-1, 2):
			var nb := Vector2i(b.x + ox, b.y + oz)
			if not buckets.has(nb):
				continue
			for k: int in buckets[nb]:
				if k != edge_a and k != edge_b:
					var t := clampf(((xs[k] - ax) * sx + (zs[k] - az) * sz) / len_sq, 0.0, 1.0)
					var qx := ax + sx * t - xs[k]
					var qz := az + sz * t - zs[k]
					var lim := rs[k] + GATE_LINE_CLEARANCE
					if qx * qx + qz * qz < lim * lim:
						return false
				# Drive-through probes either side of the gap centre.
				for side: float in [-1.0, 1.0]:
					var qx := mx + px * GATE_SIDE_PROBE * side - xs[k]
					var qz := mz + pz * GATE_SIDE_PROBE * side - zs[k]
					var lim := rs[k] + GATE_SIDE_CLEARANCE
					if qx * qx + qz * qz < lim * lim:
						return false
	return true


func _place_outpost(chunk: ChunkData, x: float, z: float, facing: float, rng: SimMath.SeededRng) -> bool:
	# Space outer structures into a perimeter ring around the central shack with
	# ~7-9.5m edge-to-edge drift lanes both around the shack and between perimeter
	# props. Walls use yaw = angle so their length runs tangentially around the
	# yard instead of poking radially inward toward the shack.
	var placed_any := _place(chunk, "shack", x, z, facing, rng)
	placed_any = _place(chunk, "tower", x + sin(facing + 2.25) * 15.0, z + cos(facing + 2.25) * 15.0, rng.next() * TAU, rng) or placed_any
	placed_any = _place(chunk, "wall", x + sin(facing + 0.2) * 14.5, z + cos(facing + 0.2) * 14.5, facing + 0.2, rng) or placed_any
	placed_any = _place(chunk, "wall", x + sin(facing + 3.45) * 15.5, z + cos(facing + 3.45) * 15.5, facing + 3.45, rng) or placed_any
	placed_any = _place(chunk, "wreck", x + sin(facing + 4.55) * 14.5, z + cos(facing + 4.55) * 14.5, rng.next() * TAU, rng) or placed_any
	placed_any = _place_stack(chunk, Props.TIRE_STACK, Props.TIRE_STACK_FOOTPRINT, x + sin(facing + 1.25) * 13.0, z + cos(facing + 1.25) * 13.0, rng.next() * TAU, rng) or placed_any
	placed_any = _place(chunk, "pylon", x + sin(facing + 5.45) * 13.5, z + cos(facing + 5.45) * 13.5, facing, rng) or placed_any
	if placed_any:
		chunk.reserved.append(Vector3(x, z, OUTPOST_CLEAR_RADIUS))
	return placed_any


func _is_solid_obstacle_prop(prop_name: String) -> bool:
	if not _props.has(prop_name):
		return false
	var prop: Props.PropDef = _props[prop_name]
	return prop.loose == null and not prop.colliders.is_empty()


static func _feature_priority(prop_name: String) -> int:
	if prop_name == "wall" or prop_name == "spire":
		return 2
	return 1


func _place_chunk_scraps(
	chunk: ChunkData,
	origin_x: float,
	origin_z: float,
	has_outpost: bool,
	outpost_x: float,
	outpost_z: float,
	outpost_facing: float,
	features: Array[Dictionary],
	rng: SimMath.SeededRng,
) -> void:
	if has_outpost:
		if rng.next() < OUTPOST_SCRAP_CHANCE:
			_place_outpost_scraps(chunk, outpost_x, outpost_z, outpost_facing, rng)
		return

	var roll := rng.next()
	if roll < PLAINFIELD_SCRAP_CHANCE:
		_place_plainfield_scraps(chunk, origin_x, origin_z, features, rng)
	elif roll < PLAINFIELD_SCRAP_CHANCE + SCATTER_FEATURE_SCRAP_CHANCE:
		_place_feature_scraps(chunk, features, rng)


func _place_plainfield_scraps(
	chunk: ChunkData,
	origin_x: float,
	origin_z: float,
	features: Array[Dictionary],
	rng: SimMath.SeededRng,
) -> void:
	var span := DesertTerrain.CHUNK_SIZE - PLAINFIELD_EDGE_MARGIN * 2.0
	for _attempt in PLAINFIELD_ATTEMPTS:
		var px := origin_x + PLAINFIELD_EDGE_MARGIN + rng.next() * span
		var pz := origin_z + PLAINFIELD_EDGE_MARGIN + rng.next() * span
		if sqrt(px * px + pz * pz) < SPAWN_CLEARING:
			continue
		if not _is_clear_of_obstacles(chunk, px, pz, PLAINFIELD_OBSTACLE_CLEARANCE):
			continue
		var clear_features := true
		for f in features:
			var fx: float = f["x"]
			var fz: float = f["z"]
			var fp: float = f["footprint"]
			var dx := fx - px
			var dz := fz - pz
			var limit := fp + PLAINFIELD_OBSTACLE_CLEARANCE
			if dx * dx + dz * dz < limit * limit:
				clear_features = false
				break
		if not clear_features:
			continue

		var positions := PackedVector2Array()
		var base_angle := rng.next() * TAU
		for i in PLAINFIELD_SCRAP_PIECES:
			var angle := base_angle + (float(i) / float(PLAINFIELD_SCRAP_PIECES)) * TAU + lerpf(-0.22, 0.22, rng.next())
			var dist := PLAINFIELD_CLUSTER_RADIUS * lerpf(0.85, 1.15, rng.next())
			positions.append(Vector2(px + sin(angle) * dist, pz + cos(angle) * dist))
		_emit_scrap_group(chunk, positions)
		return


func _place_outpost_scraps(
	chunk: ChunkData,
	outpost_x: float,
	outpost_z: float,
	outpost_facing: float,
	rng: SimMath.SeededRng,
) -> void:
	var count := FEATURE_SCRAP_MIN if rng.next() < 0.5 else FEATURE_SCRAP_MAX
	var positions := PackedVector2Array()
	var base_angle := outpost_facing + rng.next() * TAU
	for i in count:
		var sector_angle := base_angle + (float(i) / float(count)) * TAU
		var placed := false
		for _attempt in 16:
			var angle := sector_angle + lerpf(-0.48, 0.48, rng.next())
			var dist := lerpf(OUTPOST_SCRAP_MIN_DIST, OUTPOST_SCRAP_MAX_DIST, rng.next())
			var sx := outpost_x + sin(angle) * dist
			var sz := outpost_z + cos(angle) * dist
			if not _valid_feature_scrap_spot(chunk, sx, sz, positions, OUTPOST_SCRAP_SPACING, true):
				continue
			positions.append(Vector2(sx, sz))
			placed = true
			break
		if not placed:
			for _attempt in 12:
				var angle := rng.next() * TAU
				var dist := lerpf(OUTPOST_SCRAP_MIN_DIST, OUTPOST_SCRAP_MAX_DIST + 1.0, rng.next())
				var sx := outpost_x + sin(angle) * dist
				var sz := outpost_z + cos(angle) * dist
				if not _valid_feature_scrap_spot(chunk, sx, sz, positions, FEATURE_SCRAP_SPACING, true):
					continue
				positions.append(Vector2(sx, sz))
				break
	_emit_scrap_group(chunk, positions)


func _place_feature_scraps(chunk: ChunkData, features: Array[Dictionary], rng: SimMath.SeededRng) -> void:
	var best_prio := 0
	for f in features:
		if not bool(f["solid"]):
			continue
		best_prio = maxi(best_prio, int(f["priority"]))
	if best_prio == 0:
		return
	var candidates: Array[Dictionary] = []
	for f in features:
		if bool(f["solid"]) and int(f["priority"]) == best_prio:
			candidates.append(f)
	var chosen: Dictionary = candidates[int(floor(rng.next() * float(candidates.size()))) % candidates.size()]
	var fx: float = chosen["x"]
	var fz: float = chosen["z"]
	var fp: float = chosen["footprint"]

	var count := FEATURE_SCRAP_MIN if rng.next() < 0.5 else FEATURE_SCRAP_MAX
	var positions := PackedVector2Array()
	var base_angle := rng.next() * TAU
	for i in count:
		var sector_angle := base_angle + (float(i) / float(count)) * TAU
		for _attempt in 14:
			var angle := sector_angle + lerpf(-0.35, 0.35, rng.next())
			var dist := (fp + lerpf(3.2, 5.8, rng.next())) if fp > 0.0 else lerpf(3.2, 6.0, rng.next())
			var sx := fx + sin(angle) * dist
			var sz := fz + cos(angle) * dist
			if not _valid_feature_scrap_spot(chunk, sx, sz, positions, FEATURE_SCRAP_SPACING, false):
				continue
			positions.append(Vector2(sx, sz))
			break
	_emit_scrap_group(chunk, positions)


func _valid_feature_scrap_spot(
	chunk: ChunkData,
	sx: float,
	sz: float,
	existing: PackedVector2Array,
	min_spacing: float,
	require_near_obstacle: bool,
) -> bool:
	if sqrt(sx * sx + sz * sz) < SPAWN_CLEARING:
		return false
	if not _is_clear_of_obstacles(chunk, sx, sz, FEATURE_SCRAP_CLEARANCE):
		return false
	if require_near_obstacle and not _is_near_solid_obstacle(chunk, sx, sz, FEATURE_SCRAP_NEAR_DIST):
		return false
	var min_sq := min_spacing * min_spacing
	for p in existing:
		var dx := p.x - sx
		var dz := p.y - sz
		if dx * dx + dz * dz < min_sq:
			return false
	return true


func _is_clear_of_obstacles(chunk: ChunkData, x: float, z: float, clearance: float) -> bool:
	for other in chunk.colliders:
		var dx := other.x - x
		var dz := other.z - z
		var limit := other.r + clearance
		if dx * dx + dz * dz < limit * limit:
			return false
	for other in chunk.rooted:
		if other.solid:
			var dx := other.x - x
			var dz := other.z - z
			var limit := other.r + clearance
			if dx * dx + dz * dz < limit * limit:
				return false
	return true


func _is_near_solid_obstacle(chunk: ChunkData, x: float, z: float, max_dist: float) -> bool:
	for other in chunk.colliders:
		var dx := other.x - x
		var dz := other.z - z
		var limit := other.r + max_dist
		if dx * dx + dz * dz <= limit * limit:
			return true
	return false


func _emit_scrap_group(chunk: ChunkData, positions: PackedVector2Array) -> void:
	if positions.is_empty():
		return
	var cache_id := "%d:%d:%d" % [chunk.cx, chunk.cz, chunk.cache_count]
	chunk.cache_count += 1
	if not _spawned_caches.has(cache_id):
		_spawned_caches[cache_id] = true
		if on_spawn_cache.is_valid():
			on_spawn_cache.call(positions)


func _fits(chunk: ChunkData, x: float, z: float, footprint: float) -> bool:
	if sqrt(x * x + z * z) < SPAWN_CLEARING:
		return false
	if Rails.near_track(x, z, footprint + Rails.TRACK_CLEARANCE) or Rails.near_depot(x, z, footprint):
		return false
	for other in chunk.colliders:
		var d := sqrt((other.x - x) * (other.x - x) + (other.z - z) * (other.z - z))
		if d < other.r + footprint + STACK_SPACING:
			return false
	for other in chunk.rooted:
		if other.solid:
			var d := sqrt((other.x - x) * (other.x - x) + (other.z - z) * (other.z - z))
			if d < other.r + footprint + STACK_SPACING:
				return false
	for zone in chunk.reserved:
		var dx := zone.x - x
		var dz := zone.y - z
		var limit := zone.z + footprint
		if dx * dx + dz * dz < limit * limit:
			return false
	return true


func _place_stack(chunk: ChunkData, parts: Array, footprint: float, x: float, z: float, yaw: float, rng: SimMath.SeededRng) -> bool:
	var scale := lerpf(STACK_MIN_SCALE, STACK_MAX_SCALE, rng.next())
	if not _fits(chunk, x, z, footprint * scale):
		return false
	_last_placed_footprint = footprint * scale
	var s := sin(yaw)
	var c := cos(yaw)
	var base := DesertTerrain.ground_height(x, z)
	var group: Array = []
	for part in parts:
		var part_x: float = part["x"]
		var part_y: float = part["y"]
		var part_z: float = part["z"]
		var px := x + (part_x * c + part_z * s) * scale
		var pz := z + (-part_x * s + part_z * c) * scale
		var ground := base if part_y > 0.0 else DesertTerrain.ground_height(px, pz)
		_place(chunk, part["name"], px, pz, yaw + rng.next() * TAU, rng, true, scale, ground + part_y * scale, group)
	return true


func _place(
	chunk: ChunkData,
	prop_name: String,
	x: float,
	z: float,
	yaw: float,
	rng: SimMath.SeededRng,
	is_stack: bool = false,
	stack_scale: float = 1.0,
	stack_y: float = 0.0,
	stack_group: Array = [],
	fixed_scale: float = 0.0,
) -> bool:
	var prop: Props.PropDef = _props[prop_name]
	var scale := stack_scale if is_stack else (fixed_scale if fixed_scale > 0.0 else lerpf(prop.min_scale, prop.max_scale, rng.next()))
	var footprint := 0.0
	if not is_stack and prop.colliders.size() > 0:
		for c in prop.colliders:
			footprint = maxf(footprint, sqrt(c.x * c.x + c.z * c.z) + c.r)
		footprint *= scale
		# Fixed-scale pieces (drift gates) were already checked as a set.
		if fixed_scale <= 0.0 and not _fits(chunk, x, z, footprint):
			return false
	if not is_stack:
		_last_placed_footprint = footprint

	var list: Array
	if chunk.placements.has(prop_name):
		list = chunk.placements[prop_name]
	else:
		list = []
		chunk.placements[prop_name] = list

	var slot_index := list.size()
	var owner := chunk.prop_count
	chunk.prop_count += 1

	var s := sin(yaw)
	var c := cos(yaw)
	if prop.loose == null:
		for local in prop.colliders:
			chunk.colliders.append(Collider.new(
				x + (local.x * c + local.z * s) * scale,
				z + (-local.x * s + local.z * c) * scale,
				local.r * scale,
				prop.hard,
				owner,
			))

	var squash := 1.0 if is_stack else lerpf(0.85, 1.15, rng.next())
	var y := (stack_y if is_stack else DesertTerrain.ground_height(x, z)) - prop.sink * scale

	if prop.loose != null:
		var chunk_key_num := (chunk.cx + 32768) * 65536 + (chunk.cz + 32768)
		var rid := chunk_key_num * ROOTED_ID_STRIDE + chunk.rooted.size()
		var alive := not _uprooted.has(rid)
		var rooted := Rooted.new()
		rooted.id = rid
		rooted.prop_name = prop_name
		rooted.x = x
		rooted.y = y
		rooted.z = z
		var wake_r := prop.loose.radius * scale
		if prop.roots == null:
			for p: Vector4 in prop.loose.points:
				if (p.y - p.w) * scale * squash <= LooseSystem.SHOVE_CLEARANCE:
					wake_r = maxf(wake_r, (sqrt(p.x * p.x + p.z * p.z) + p.w) * scale)
		rooted.r = wake_r
		rooted.yaw = yaw
		rooted.scale = scale
		rooted.scale_y = scale * squash
		rooted.solid = prop.colliders.size() > 0
		rooted.state = PLANT_ROOTED if alive else PLANT_UPROOTED
		rooted.list = list
		rooted.index = slot_index
		rooted.group = stack_group
		rooted.chunk_key = Vector2i(chunk.cx, chunk.cz)
		if not is_stack and prop.roots != null:
			rooted.hold = prop.roots.hold * scale * scale
			rooted.tear = prop.roots.tear * scale * scale
		chunk.rooted.append(rooted)
		if is_stack:
			stack_group.append(rooted)
		if not alive:
			return true

	var xform := SimMath.sim_transform(x, y, z, yaw, 0.0, 0.0, scale, scale * squash, scale)
	list.append(xform)
	return true


func _hits_loose_points(
	plant: Rooted,
	spec: Props.LooseSpec,
	mx: float,
	mz: float,
	radius: float,
	plow_extend: float = 0.0,
	fx: float = 0.0,
	fz: float = 0.0,
) -> bool:
	var c := cos(plant.yaw)
	var s := sin(plant.yaw)
	var sc := plant.scale
	var sy := plant.scale_y
	for p: Vector4 in spec.points:
		if (p.y - p.w) * sy > LooseSystem.SHOVE_CLEARANCE:
			continue
		var lx := p.x * sc
		var lz := p.z * sc
		var px := plant.x + lx * c + lz * s
		var pz := plant.z - lx * s + lz * c
		var cx := mx
		var cz := mz
		if plow_extend > 0.0:
			var t := clampf((px - mx) * fx + (pz - mz) * fz, 0.0, plow_extend)
			cx = mx + fx * t
			cz = mz + fz * t
		var limit := radius + p.w * sc
		var dx := px - cx
		var dz := pz - cz
		if dx * dx + dz * dz < limit * limit:
			return true
	return false


func _uproot(plant: Rooted) -> void:
	var members: Array = plant.group if plant.group.size() > 0 else [plant]
	var touched: Dictionary = {}
	for member: Rooted in members:
		var prop: Props.PropDef = _props[member.prop_name]
		if prop.loose == null or member.state == PLANT_UPROOTED:
			continue
		if member.state == PLANT_SWAYING:
			member.saved_xform = null
			_swaying.erase(member)
		member.state = PLANT_UPROOTED
		_uprooted[member.id] = true
		_fast.mark_uprooted(member.id)
		member.list[member.index] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -9999.0, 0.0))
		touched[member.prop_name] = true
		var spawned := _loose.spawn(member.prop_name, prop.loose, member.x, member.y, member.z, member.yaw, member.scale, member.scale_y)
		_fast.add_loose_bound(spawned.x, spawned.z, spawned.reach)
	for prop_name: String in touched.keys():
		_rebuild_instances_of(prop_name)


func _bend(plant: Rooted) -> void:
	if plant.state != PLANT_ROOTED:
		return
	if _swaying.size() >= SWAY_CAPACITY:
		_settle(_swaying[0])
	plant.state = PLANT_SWAYING
	plant.saved_xform = plant.list[plant.index]
	plant.list[plant.index] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -9999.0, 0.0))
	_swaying.append(plant)
	_rebuild_instances_of(plant.prop_name)


func _settle(plant: Rooted) -> void:
	_swaying.erase(plant)
	plant.lean_x = 0.0
	plant.lean_z = 0.0
	plant.sway_x = 0.0
	plant.sway_z = 0.0
	if plant.state != PLANT_SWAYING:
		return
	plant.state = PLANT_ROOTED
	plant.list[plant.index] = plant.saved_xform
	plant.saved_xform = null
	_rebuild_instances_of(plant.prop_name)


func _render_loose() -> void:
	# Sleeping debris and settled plants keep last frame's instances: redraw only
	# when a body moved, or a plant is swaying (or just stopped).
	if not _loose.dirty and _swaying.is_empty() and _sway_drawn == 0:
		return
	_loose.dirty = false
	_sway_drawn = _swaying.size()
	for batch: SimMath.InstanceBatch in _loose_batches.values():
		batch.begin()
	for body in _loose.bodies:
		(_loose_batches[body.kind] as SimMath.InstanceBatch).push_transform(SimMath.sim_quat_transform(
			body.x,
			body.y,
			body.z,
			body.qx,
			body.qy,
			body.qz,
			body.qw,
			body.scale,
			body.scale_y,
			body.origin,
		))
	for plant in _swaying:
		(_loose_batches[plant.prop_name] as SimMath.InstanceBatch).push_transform(
			Roots.lean_transform(plant, plant.y, plant.yaw, plant.scale, plant.scale_y)
		)
	for batch: SimMath.InstanceBatch in _loose_batches.values():
		batch.commit()


func _rebuild_all_instances() -> void:
	for prop_name: String in _props.keys():
		_rebuild_instances_of(prop_name)


func _rebuild_instances_of(prop_name: String) -> void:
	var mmi: MultiMeshInstance3D = _prop_meshes[prop_name]
	var total := 0
	for chunk: ChunkData in _chunks.values():
		if chunk.placements.has(prop_name):
			total += (chunk.placements[prop_name] as Array).size()
	if total == 0:
		mmi.visible = false
		return
	var mm := mmi.multimesh
	if mm.instance_count < total:
		mm.instance_count = total
	var idx := 0
	for chunk: ChunkData in _chunks.values():
		if not chunk.placements.has(prop_name):
			continue
		var list: Array = chunk.placements[prop_name]
		for xform: Transform3D in list:
			mm.set_instance_transform(idx, xform)
			idx += 1
	mm.visible_instance_count = idx
	mmi.visible = idx > 0


func _clear_collider_grid() -> void:
	_col_start.fill(0)
	_root_start.fill(0)
	_col_x.clear()
	_col_z.clear()
	_col_r.clear()
	_col_hard.clear()
	_root_x.clear()
	_root_z.clear()
	_root_r.clear()
	_root_hold.clear()
	_root_obj.clear()
	_fast.clear_grid()


func _sync_loose_bounds() -> void:
	var bodies := _loose.bodies
	var n := bodies.size()
	if n == 0:
		_fast.clear_loose_bounds()
		return
	_loose_xs.resize(n)
	_loose_zs.resize(n)
	_loose_rs.resize(n)
	for i in n:
		var b := bodies[i]
		_loose_xs[i] = b.x
		_loose_zs[i] = b.z
		_loose_rs[i] = b.reach
	_fast.sync_loose_bounds(_loose_xs, _loose_zs, _loose_rs)


func shove_enemy(enemy: Variant, radius: float, mass: float) -> void:
	shove(enemy, radius, mass, _enemy_shove)


func _rebuild_collider_grid() -> void:
	_grid_ox = (_center_cx - VIEW_RADIUS_CHUNKS) * 4 - GRID_MARGIN
	_grid_oz = (_center_cz - VIEW_RADIUS_CHUNKS) * 4 - GRID_MARGIN

	# Counting sort: tally each cell's entries, turn the tallies into start
	# offsets, then drop every entry into its cell in the original order.
	var col_fill := PackedInt32Array()
	var root_fill := PackedInt32Array()
	col_fill.resize(GRID_SPAN * GRID_SPAN + 1)
	root_fill.resize(GRID_SPAN * GRID_SPAN + 1)
	for chunk: ChunkData in _chunks.values():
		for plant in chunk.rooted:
			if plant.state != PLANT_UPROOTED:
				_tally_cells(root_fill, plant.x, plant.z, plant.r)
		for col in chunk.colliders:
			_tally_cells(col_fill, col.x, col.z, col.r)
	var col_total := _tallies_to_starts(col_fill, _col_start)
	var root_total := _tallies_to_starts(root_fill, _root_start)

	_col_x.resize(col_total)
	_col_z.resize(col_total)
	_col_r.resize(col_total)
	_col_hard.resize(col_total)
	_root_x.resize(root_total)
	_root_z.resize(root_total)
	_root_r.resize(root_total)
	_root_hold.resize(root_total)
	_root_obj.resize(root_total)

	for chunk: ChunkData in _chunks.values():
		for plant in chunk.rooted:
			if plant.state == PLANT_UPROOTED:
				continue
			var min_x := maxi(int(floor((plant.x - plant.r) / COLLIDER_CELL)) - _grid_ox, 0)
			var max_x := mini(int(floor((plant.x + plant.r) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
			var min_z := maxi(int(floor((plant.z - plant.r) / COLLIDER_CELL)) - _grid_oz, 0)
			var max_z := mini(int(floor((plant.z + plant.r) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
			for gz in range(min_z, max_z + 1):
				for gx in range(min_x, max_x + 1):
					var cell := gz * GRID_SPAN + gx
					var k := root_fill[cell]
					root_fill[cell] = k + 1
					_root_x[k] = plant.x
					_root_z[k] = plant.z
					_root_r[k] = plant.r
					_root_hold[k] = plant.hold
					_root_obj[k] = plant
		for col in chunk.colliders:
			var min_x := maxi(int(floor((col.x - col.r) / COLLIDER_CELL)) - _grid_ox, 0)
			var max_x := mini(int(floor((col.x + col.r) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
			var min_z := maxi(int(floor((col.z - col.r) / COLLIDER_CELL)) - _grid_oz, 0)
			var max_z := mini(int(floor((col.z + col.r) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
			for gz in range(min_z, max_z + 1):
				for gx in range(min_x, max_x + 1):
					var cell := gz * GRID_SPAN + gx
					var k := col_fill[cell]
					col_fill[cell] = k + 1
					_col_x[k] = col.x
					_col_z[k] = col.z
					_col_r[k] = col.r
					_col_hard[k] = 1 if col.hard else 0

	var root_ids := PackedInt64Array()
	root_ids.resize(root_total)
	for i in root_total:
		root_ids[i] = _root_obj[i].id
	_fast.sync_grid(
		_grid_ox,
		_grid_oz,
		_col_start,
		_col_x,
		_col_z,
		_col_r,
		_col_hard,
		_root_start,
		_root_x,
		_root_z,
		_root_r,
		_root_hold,
		root_ids,
	)


func _tally_cells(tally: PackedInt32Array, x: float, z: float, r: float) -> void:
	var min_x := maxi(int(floor((x - r) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor((x + r) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor((z - r) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor((z + r) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
	for gz in range(min_z, max_z + 1):
		for gx in range(min_x, max_x + 1):
			tally[gz * GRID_SPAN + gx] += 1


static func _tallies_to_starts(tally: PackedInt32Array, starts: PackedInt32Array) -> int:
	# Leaves `tally` holding each cell's first free slot, ready for the fill pass.
	var total := 0
	for cell in GRID_SPAN * GRID_SPAN:
		var n := tally[cell]
		starts[cell] = total
		tally[cell] = total
		total += n
	starts[GRID_SPAN * GRID_SPAN] = total
	return total


func _create_ground(cx: int, cz: int) -> MeshInstance3D:
	# Runs for a whole row of chunks whenever the car crosses a chunk edge, so
	# it writes the vertex arrays directly rather than going through
	# SurfaceTool one call per vertex, and samples each grid corner once.
	var cells := DesertTerrain.CHUNK_CELLS
	var side := cells + 1
	var base_ix := cx * cells
	var base_iz := cz * cells

	var heights := _ground_heights
	heights.resize(side * side)
	for local_z in side:
		for local_x in side:
			heights[local_z * side + local_x] = DesertTerrain.vertex_height(base_ix + local_x, base_iz + local_z)

	var vertex_count := cells * cells * 6
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(vertex_count)
	normals.resize(vertex_count)
	colors.resize(vertex_count)

	var v := 0
	for local_z in cells:
		var row := local_z * side
		for local_x in cells:
			var ix := base_ix + local_x
			var iz := base_iz + local_z
			var x0 := float(ix) * DesertTerrain.CELL_SIZE
			var x1 := x0 + DesertTerrain.CELL_SIZE
			var z0 := float(iz) * DesertTerrain.CELL_SIZE
			var z1 := z0 + DesertTerrain.CELL_SIZE

			var h00 := heights[row + local_x]
			var h10 := heights[row + local_x + 1]
			var h01 := heights[row + side + local_x]
			var h11 := heights[row + side + local_x + 1]

			var p00 := Vector3(x0, h00, -z0)
			var p10 := Vector3(x1, h10, -z0)
			var p01 := Vector3(x0, h01, -z1)
			var p11 := Vector3(x1, h11, -z1)

			# Sand colour of the two triangles; they share the per-cell patch term.
			var patch := 0.5 + 0.5 * sin(float(ix) * 0.19 + 1.7) * cos(float(iz) * 0.23 - 0.6)
			var grain1 := SimMath.hash2(ix * 2, iz)
			var c1 := Palette.SAND_LIGHT.lerp(Palette.SAND_DARK, clampf(0.55 - ((h00 + h10 + h11) / 3.0) * 0.09 + (grain1 - 0.5) * 0.3 + (patch - 0.5) * 0.35, 0.0, 1.0))
			if patch > 0.9 and grain1 > 0.5:
				c1 = c1.lerp(Palette.SAND_SHADOW, 0.5)
			var n1 := (p10 - p00).cross(p11 - p00).normalized()
			if n1.y < 0.0:
				n1 = -n1
			verts[v] = p00
			verts[v + 1] = p11
			verts[v + 2] = p10
			normals[v] = n1
			normals[v + 1] = n1
			normals[v + 2] = n1
			colors[v] = c1
			colors[v + 1] = c1
			colors[v + 2] = c1

			var grain2 := SimMath.hash2(ix * 2 + 1, iz)
			var c2 := Palette.SAND_LIGHT.lerp(Palette.SAND_DARK, clampf(0.55 - ((h00 + h11 + h01) / 3.0) * 0.09 + (grain2 - 0.5) * 0.3 + (patch - 0.5) * 0.35, 0.0, 1.0))
			if patch > 0.9 and grain2 > 0.5:
				c2 = c2.lerp(Palette.SAND_SHADOW, 0.5)
			var n2 := (p11 - p00).cross(p01 - p00).normalized()
			if n2.y < 0.0:
				n2 = -n2
			verts[v + 3] = p00
			verts[v + 4] = p01
			verts[v + 5] = p11
			normals[v + 3] = n2
			normals[v + 4] = n2
			normals[v + 5] = n2
			colors[v + 3] = c2
			colors[v + 4] = c2
			colors[v + 5] = c2
			v += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var ground_mesh := ArrayMesh.new()
	ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var ground := MeshInstance3D.new()
	ground.name = "Ground_%d_%d" % [cx, cz]
	ground.mesh = ground_mesh
	ground.material_override = _ground_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ground
