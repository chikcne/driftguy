class_name World
extends Node3D

# Grown from a port of src/world.ts: infinite chunked terrain, deterministic
# ruins & wasteland props via MultiMeshInstance3D, breakable barrels,
# rooted swaying/uprootable cacti & trees, and loose rigid-body physics.
#
# Each 64 m chunk is laid out and dressed as the Biome that Route says lies
# there (ChunkData.zone): its scatter, its buildings on the lots between its
# streets, its solid ground, and the wrecks on its stretch of the path. The
# path, the railway, depots and outposts are kept clear by _fits().

const VIEW_RADIUS_CHUNKS := 2
const PREPARE_DISTANCE := 20.0
const SCENERY_PAD := DesertTerrain.CHUNK_SIZE * 0.72 + 32.0 # half diagonal plus shadow casters
const COLLIDER_CELL := 16.0
const SPAWN_CLEARING := 28.0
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
# strewn about wasteland features like ruins (5-6 scraps).
const PLAINFIELD_SCRAP_PIECES := 3
const FEATURE_SCRAP_MIN := 5
const FEATURE_SCRAP_MAX := 6
const RUINS_SCRAP_CHANCE := 0.65
const PLAINFIELD_SCRAP_CHANCE := 0.2092
const SCATTER_FEATURE_SCRAP_CHANCE := 0.0332
const PLAINFIELD_EDGE_MARGIN := 8.0
const PLAINFIELD_OBSTACLE_CLEARANCE := 11.5
const PLAINFIELD_CLUSTER_RADIUS := 2.4
const PLAINFIELD_ATTEMPTS := 24
const FEATURE_SCRAP_CLEARANCE := 3.0
const FEATURE_SCRAP_NEAR_DIST := 7.0
const RUINS_SCRAP_MIN_DIST := 7.2
const RUINS_SCRAP_MAX_DIST := 11.6
const RUINS_SCRAP_SPACING := 3.8
const FEATURE_SCRAP_SPACING := 3.0
const RUINS_CLEAR_RADIUS := 18.5

# Obstacles keep this far beyond the edge of the path.
const PATH_SHOULDER := 2.5
# Ground further than this from the path is not given path coordinates.
const PATH_PAINT_REACH := 30.0
# Solid ground is filled one wall prop to a cell this size, each behind a
# collider wide enough that neighbours leave no gap.
const WALL_ROUND_RADIUS := 0.72 # of a cell: a round collider that seals its square
const WALL_FLAT_RADIUS := 0.575 # of a cell: the round raiders steer by where the car meets a flat side
const FLAT_CELL := 8.0 # flat-sided walls are kept on a grid of these
const FLAT_SPAN := GRID_SPAN * 2
const BRUSH_ID_STRIDE := 1024
const BRUSH_CELLS := 4 # brush is sorted into this many cells per chunk side
const BRUSH_MAX_RADIUS := 4.0
const EXTRA_REBUILD_SECONDS := 0.25 # run-time colliders reach the grid at most this late
const WRECK_SCALE := 1.15

# Drift gates: paired obstacles with a car-sized gap that pay out EXP when the
# player drifts through. Rolled on their own RNG stream so the rest of the
# chunk layout is unaffected, and placed before scatter so props avoid them.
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
	var gates: bool # false for buildings and walls, which never make a drift gate
	var flat := false # a wall cell the car meets as a flat-sided square instead
	var id := 0 # of a collider added at run time

	func _init(px: float, pz: float, pr: float, p_hard: bool = true, p_owner: int = 0, p_gates: bool = true) -> void:
		x = px
		z = pz
		r = pr
		hard = p_hard
		owner = p_owner
		gates = p_gates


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
const HIDDEN_PLANT := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -9999.0, 0.0))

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


# A prop's chunk-local transforms, and their current start in the visible batch.
class SceneryPart:
	var buffer := PackedFloat32Array()
	var base := -1

	# MultiMesh stores the three rows of the affine matrix, including translation.
	func write(slot: int, xf: Transform3D) -> void:
		var i := slot * 12
		var b := xf.basis
		buffer[i] = b.x.x
		buffer[i + 1] = b.y.x
		buffer[i + 2] = b.z.x
		buffer[i + 3] = xf.origin.x
		buffer[i + 4] = b.x.y
		buffer[i + 5] = b.y.y
		buffer[i + 6] = b.z.y
		buffer[i + 7] = xf.origin.y
		buffer[i + 8] = b.x.z
		buffer[i + 9] = b.y.z
		buffer[i + 10] = b.z.z
		buffer[i + 11] = xf.origin.z


class ChunkData:
	extends RefCounted
	var cx: int
	var cz: int
	var zone: Biome # what the chunk is laid out and dressed as
	var path_clear := 0.0 # obstacles keep this far from the path's centre line here
	var solid_cells := 0 # bit (z * solid_side + x) set for each cell of solid ground
	var solid_side := 4 # cells per chunk side: 4 of 16 m, or 8 of 8 m
	var solid_flat := false # the car meets them as flat-sided squares
	var brush := PackedVector3Array() # (x, z, radius) of each plant of brush; radius < 0 once shredded
	var brush_slot := PackedInt32Array() # where each is drawn from in placements[brush_key]
	var brush_xform: Array[Transform3D] = []
	var brush_cells: Array[PackedInt32Array] = [] # brush indices by cell, row by row
	var brush_key := ""
	var brush_near := -1 # bit 0: the railway or a depot may reach the chunk; bit 1: the path or an outpost; -1 not asked yet
	var visible := false
	var parts: Dictionary = {} # prop key -> SceneryPart
	var grid_records: Array = [] # packed colliders, roots and their objects
	var ground: MeshInstance3D
	var placements: Dictionary = {} # String -> Array[Transform3D]
	var colliders: Array[Collider] = []
	var rooted: Array[Rooted] = []
	var cache_count: int = 0
	var prop_count: int = 0
	var reserved := PackedVector3Array() # (x, z, radius) kept clear of scatter
	var nodes: Array[Node3D] = [] # a biome's own, freed with the chunk (ChunkLayout.add_node)


# A staged layout owns its nodes until activation. Its callbacks replay in
# layout order, including scrap placed by biome features before scatter.
class PreparedLayout:
	extends ChunkLayout
	var actions: Array[Callable] = []
	var conditions: Array[Callable] = []
	var forest_row := 0
	var buildings: Array[Dictionary] = []
	var complete := false

	func add_node(node: Node3D) -> void:
		chunk.nodes.append(node)
		if world._preparing:
			actions.append(world._activate_node.bind(node, buildings))
		else:
			world.add_child(node)


var on_spawn_cache: Callable
# Called once per run for each train depot as it streams in: (Vector3(x, z, heading)).
var on_spawn_depot: Callable
# Called with (x, z) for each plant of brush that is shredded.
var on_brush_shredded: Callable
# A field of a biome's own for the ground shader: asked for every chunk of
# ground as it is built, as (first vertex ix, iz, vertices a side), and
# answered with three numbers for each corner, row by row, or an empty array
# for none. They reach the shader as CUSTOM0.xyz, blended across the terrain's
# own triangles. The Magma's lava uses it (Lava.field_for_chunk).
static var ground_field := Callable()

# Props by key: a plain name ("rockA") is the desert's, "plains/rockA" the same
# prop drawn with another biome's mesh (_dressed()).
var _props: Dictionary = {} # String -> Props.PropDef
var _own_props_listed: Dictionary = {} # biome id -> true once its own_props() are in _props
var _base_props: Array[String] = [] # the plain names
var _prop_meshes: Dictionary = {} # String -> MultiMeshInstance3D
var _loose_batches: Dictionary = {} # String -> SimMath.InstanceBatch
var _chunks: Dictionary = {} # Vector2i -> ChunkData
var _prepared_chunks: Dictionary = {} # Vector2i -> PreparedLayout
var _preparing: PreparedLayout
var _streamed_this_frame := false
var _dirty_props: Dictionary = {}
var _loaded: Array[ChunkData] = [] # same iteration order as _chunks, one visibility bit each
var _visible_mask := 0

# Broadphase grid over the loaded chunks, rebuilt whenever the chunk set changes.
# Stored as flat cell-sorted arrays (cell c owns entries start[c] .. start[c + 1])
# so the per-enemy queries below read packed floats instead of hashing Vector2i
# keys and walking object buckets. Entries keep the order the old dictionary
# buckets had, so collision results are unchanged.
var _fast: FastWorld = FastWorld.new()
var _has_build_ground_arrays := _fast.has_method("build_ground_arrays")
var _has_build_collider_grid := _fast.has_method("build_collider_grid")
var _has_pack_visible_scenery := _fast.has_method("pack_visible_scenery")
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
var _shredded: Dictionary = {} # brush id -> bool
var _extra: Dictionary = {} # id -> Collider added at run time
var _next_extra_id := 1
var _dyn_revision := 0
var _grid_dyn_revision := 0
var _extra_wait := 0.0
var _col_flat := PackedByteArray()
var _flat := PackedByteArray() # FLAT_SPAN x FLAT_SPAN: 1 where a flat-sided wall cell stands
var _flat_any := false
var _pusher: Biome = null # the biome loaded here that holds the car off its own walls (Biome.push_out)
var _gate_piece := false # true while a drift gate's own pieces are being placed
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
		_base_props.append(prop_name)
		_add_prop_batches(prop_name)
	# Each biome's own set dressing (Biome.decor_meshes): drawn, never hit.
	for biome in Biomes.all():
		var decor := biome.decor_meshes()
		for decor_name: String in decor:
			_props[decor_name] = Props.PropDef.new(decor_name, decor[decor_name], Props._no_colliders(), 1.0, 1.0, true, 0.0)
			_add_prop_batches(decor_name)


func _add_prop_batches(key: String) -> void:
	var prop: Props.PropDef = _props[key]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.mesh = prop.mesh
	mm.custom_aabb = SimMath.HUGE_AABB
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Prop_" + key.replace("/", "_")
	mmi.multimesh = mm
	mmi.material_override = _material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if prop.casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	add_child(mmi)
	_prop_meshes[key] = mmi

	if prop.loose != null:
		_loose_batches[key] = SimMath.InstanceBatch.new(
			self,
			prop.mesh,
			_material,
			LOOSE_CAPACITY,
			false,
			prop.casts_shadow,
			"Loose_" + key.replace("/", "_"),
		)


# The key of a prop as a biome draws it: the prop itself in the Desert and for
# props the biome has no mesh for, otherwise a copy with that biome's mesh,
# made the first time it is asked for.
func _dressed(zone: Biome, prop_name: String) -> String:
	if zone == null or zone.id == WorldLook.STARTING_BIOME:
		return prop_name
	var key := zone.id + "/" + prop_name
	if _props.has(key):
		return key
	if not _own_props_listed.has(zone.id):
		# The biome's own props (Biome.own_props) are taken on the first time
		# anything of it is dressed.
		_own_props_listed[zone.id] = true
		var own := zone.own_props()
		for own_name: String in own:
			_props[zone.id + "/" + own_name] = own[own_name]
		if _props.has(key):
			return key
	var meshes := BiomeProps.meshes_for(zone.id)
	if not meshes.has(prop_name):
		return prop_name
	if not _props.has(prop_name):
		# A mesh only this biome has, under a name of its own: it is drawn where
		# ChunkLayout.add_mesh() or brush puts it, and has no collider.
		var none: Array[Props.LocalCollider] = []
		_props[key] = Props.PropDef.new(key, meshes[prop_name], none, 1.0, 1.0, true, 0.0, null, null, false)
		return key
	var base: Props.PropDef = _props[prop_name]
	_props[key] = Props.PropDef.new(key, meshes[prop_name], base.colliders, base.min_scale, base.max_scale, base.casts_shadow, base.sink, base.loose, base.roots, base.hard)
	return key


# The material scenery is painted with, for a creature that must pass as it.
func scenery_material() -> Material:
	return _material


# Thins the scenery that stands between the camera and a point on the ground,
# so that tree crowns never hide the car: fragments more than `above` metres
# over the point whose line of sight lands within `radius` of it are dithered
# down to `kept` of their coverage. `at` is in sim coordinates (x, ground
# height, z). A radius of 0, the default, turns it off.
func set_cutaway(at: Vector3, radius: float, above: float = 4.5, kept: float = 0.3) -> void:
	var material := _material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("cutaway", Vector4(at.x, at.y, -at.z, radius))
		material.set_shader_parameter("cutaway_above", above)
		material.set_shader_parameter("cutaway_kept", kept)


# Draws every desert-dressed prop with another set of meshes. Only the Debug
# Menu's "Biome look" row uses this; chunks are dressed by biome as they are
# made.
func dress_props(meshes_by_prop: Dictionary) -> void:
	for prop_name in _base_props:
		var prop: Props.PropDef = _props[prop_name]
		var mesh: Mesh = meshes_by_prop.get(prop_name, prop.mesh)
		(_prop_meshes[prop_name] as MultiMeshInstance3D).multimesh.mesh = mesh
		if _loose_batches.has(prop_name):
			(_loose_batches[prop_name] as SimMath.InstanceBatch).multimesh.mesh = mesh


func reset_world() -> void:
	_clear_prepared()
	_streamed_this_frame = false
	_visible_mask = 0
	_dirty_props.clear()
	_loaded.clear()
	for mmi: MultiMeshInstance3D in _prop_meshes.values():
		mmi.visible = false
	_pending_ground.clear()
	_loose.clear()
	_uprooted.clear()
	_shredded.clear()
	_extra.clear()
	_dyn_revision = 0
	_grid_dyn_revision = 0
	_extra_wait = 0.0
	if _ground_material is ShaderMaterial:
		(_ground_material as ShaderMaterial).set_shader_parameter("grid_origin_metres", Biomes.at_index(Route.round_biome).street_origin())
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
	for node in chunk.nodes:
		if is_instance_valid(node):
			node.queue_free()
	chunk.nodes.clear()


func _discard_prepared(key: Vector2i) -> void:
	var layout: PreparedLayout = _prepared_chunks[key]
	for node in layout.chunk.nodes:
		node.free()
	layout.chunk.nodes.clear()
	_dispose_chunk(layout.chunk)
	_prepared_chunks.erase(key)


func _clear_prepared() -> void:
	for key: Vector2i in _prepared_chunks.keys():
		_discard_prepared(key)


func _exit_tree() -> void:
	_clear_prepared()
	_loaded.clear()
	for chunk: ChunkData in _chunks.values():
		for r in chunk.rooted:
			r.group.clear()
		chunk.rooted.clear()
	_chunks.clear()
	_pending_ground.clear()
	_swaying.clear()
	_clear_collider_grid()


func step_world(dt: float, focus_x: float, focus_z: float) -> void:
	if not _streamed_this_frame:
		if not _pending_ground.is_empty():
			_build_pending_ground()
		elif _gates_stale:
			_gates_stale = false
			_refresh_gates()
		elif _center_cx != NO_CENTER:
			_prepare_approaching(focus_x, focus_z)
		_update_scenery()
	for i in range(_fading_gates.size() - 1, -1, -1):
		if not _fading_gates[i].animate(dt):
			_fading_gates.remove_at(i)
	_extra_wait -= dt
	if _grid_dyn_revision != _dyn_revision and _extra_wait <= 0.0:
		refresh_colliders()
	_loose.step(dt, focus_x, focus_z, _resolve_callable, _fast)
	_sync_loose_bounds()
	for i in range(_swaying.size() - 1, -1, -1):
		var plant := _swaying[i]
		if not Roots.sway(plant, dt):
			_settle(plant)
	_render_loose()
	_streamed_this_frame = false


func get_loose_bodies() -> Array[LooseSystem.LooseBody]:
	return _loose.bodies


# Takes one body out of the world at once: eaten, burnt, carried off.
func take_loose(body: LooseSystem.LooseBody) -> void:
	body.state = LooseSystem.BODY_DEAD
	_loose._prune_dead()


# Sets a prop's loose body down somewhere, as if it had been knocked over
# there: a bale thrown into the road. The prop, one of the biome's own
# (Biome.own_props) or a stock one, must have a LooseSpec.
func drop_loose(prop_name: String, x: float, y: float, z: float, yaw: float = 0.0, scale: float = 1.0) -> LooseSystem.LooseBody:
	var kind := _dressed(Biomes.at(x, z), prop_name)
	if not _prop_meshes.has(kind):
		_add_prop_batches(kind)
	var body := _loose.spawn(kind, (_props[kind] as Props.PropDef).loose, x, y, z, yaw, scale, scale)
	_fast.add_loose_bound(body.x, body.z, body.reach)
	return body


# Something too heavy to notice comes through: everything in a lane that can
# be knocked over is, and the brush is flattened. The lane starts at (x, z)
# and runs `length` metres along `heading`, `half_width` either side. Hard
# scenery stands. What was torn up is among get_loose_bodies() afterwards,
# at rest where it stood. Returns how many things went over.
func flatten_lane(x: float, z: float, heading: float, length: float, half_width: float) -> int:
	var fx := sin(heading)
	var fz := cos(heading)
	var mx := x + fx * length * 0.5
	var mz := z + fz * length * 0.5
	var reach := sqrt(length * length * 0.25 + half_width * half_width)
	var min_x := maxi(int(floor((mx - reach) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor((mx + reach) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor((mz - reach) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor((mz + reach) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
	var count := 0
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			for k in range(_root_start[row + gx], _root_start[row + gx + 1]):
				var plant := _root_obj[k]
				if plant.state == PLANT_UPROOTED:
					continue
				var dx := _root_x[k] - x
				var dz := _root_z[k] - z
				var along := dx * fx + dz * fz
				if along < 0.0 or along > length or absf(dx * fz - dz * fx) > half_width + _root_r[k] * 0.5:
					continue
				_uproot(plant)
				count += 1
	var steps := maxi(1, int(ceil(half_width * 2.0 / maxf(length, 1.0))))
	for n in steps:
		var across := ((float(n) + 0.5) / float(steps) - 0.5) * half_width * 2.0
		count += shred_brush(mx + fz * across, mz - fx * across, maxf(length, 1.0) * 0.6)
	return count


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
	if mover is CarBody:
		var home: ChunkData = _chunks.get(Vector2i(int(floor(mx / DesertTerrain.CHUNK_SIZE)), int(floor(mz / DesertTerrain.CHUNK_SIZE))))
		var shredded := shred_brush(mx + fx * plow_extend * 0.5, mz + fz * plow_extend * 0.5, radius + plow_extend * 0.5)
		if shredded > 0 and home != null:
			# Each plant takes a little of the car's speed; a plow halves that.
			var kept := pow(1.0 - home.zone.brush_drag * (0.5 if plow_extend > 0.0 else 1.0), float(shredded))
			mover.vx *= kept
			mover.vz *= kept
			out.torn += shredded
			if out.impulse <= 0.0:
				out.impulse = 0.01
				out.x = mx
				out.z = mz
				out.hit = true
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
				_streamed_this_frame = true
				var chunk := _create_chunk(key, defer_ground)
				_chunks[key] = chunk

	var to_remove: Array[Vector2i] = []
	for key: Vector2i in _chunks.keys():
		if not wanted.has(key):
			to_remove.append(key)
	for key in to_remove:
		var chunk: ChunkData = _chunks[key]
		if chunk.visible:
			_mark_dirty(chunk)
		_dispose_chunk(chunk)
		_chunks.erase(key)

	for key: Vector2i in _prepared_chunks.keys():
		if maxi(absi(key.x - cx), absi(key.y - cz)) > VIEW_RADIUS_CHUNKS + 1:
			_discard_prepared(key)

	for i in range(_swaying.size() - 1, -1, -1):
		var home_key := _swaying[i].chunk_key
		if not _chunks.has(home_key):
			_swaying.remove_at(i)

	_loaded.assign(_chunks.values())
	_update_scenery(true)
	_rebuild_collider_grid()
	if defer_ground:
		_gates_stale = true
	else:
		_refresh_gates()


# The middle of the chunk the loaded ground is centred on.
func view_centre() -> Vector2:
	return Vector2(float(_center_cx) + 0.5, float(_center_cz) + 0.5) * DesertTerrain.CHUNK_SIZE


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
				if dist_sq >= reach * reach or _col_flat[k] != 0:
					continue
				var dist := sqrt(dist_sq)
				if dist < 0.001:
					dist = 0.001
				var nx := dx / dist
				var nz := dz / dist
				bx = _col_x[k] + nx * reach
				bz = _col_z[k] + nz * reach
				if hit:
					# Nosed in between two of them: out of both at once. By the last
					# one alone, a car wedged there stands still at full speed.
					var sum_x := contact.nx + nx
					var sum_z := contact.nz + nz
					var sum := sqrt(sum_x * sum_x + sum_z * sum_z)
					if sum > 0.2:
						nx = sum_x / sum
						nz = sum_z / sum
				hit = true
				contact.nx = nx
				contact.nz = nz
				if _col_hard[k] != 0:
					contact.hard = true
	if hit:
		body.x = bx
		body.z = bz
		contact.hit = true
	if _flat_any and _resolve_flat(body, radius, contact):
		contact.hit = true
	if _pusher != null:
		var push := _pusher.push_out(body.x, body.z, radius)
		if push != Vector2.ZERO:
			body.x += push.x
			body.z += push.y
			var far := push.length()
			contact.nx = push.x / far
			contact.nz = push.y / far
			contact.hit = true
			contact.hard = true
	return contact


# Everything standing within `radius` of a point that a car would hit, as
# (x, z, radius): solid scenery, and the plants, wrecks and stacks that have
# not been knocked over. A thing that spans two grid cells is listed twice.
func obstacles_near(x: float, z: float, radius: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	var min_x := maxi(int(floor((x - radius) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor((x + radius) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor((z - radius) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor((z + radius) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			for k in range(_col_start[row + gx], _col_start[row + gx + 1]):
				found.append(Vector3(_col_x[k], _col_z[k], _col_r[k]))
			for k in range(_root_start[row + gx], _root_start[row + gx + 1]):
				if _root_obj[k].solid and _root_obj[k].state != PLANT_UPROOTED:
					found.append(Vector3(_root_x[k], _root_z[k], _root_r[k]))
	return found


# How far something fired along the ground from (x, z) gets before it meets
# hard scenery, `length` at most. What can be knocked over does not stop it.
func line_of_fire(x: float, z: float, heading: float, length: float) -> float:
	var fx := sin(heading)
	var fz := cos(heading)
	var best := length
	var x1 := x + fx * length
	var z1 := z + fz * length
	var min_x := maxi(int(floor(minf(x, x1) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor(maxf(x, x1) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor(minf(z, z1) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor(maxf(z, z1) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			for k in range(_col_start[row + gx], _col_start[row + gx + 1]):
				if _col_hard[k] == 0:
					continue
				var dx := _col_x[k] - x
				var dz := _col_z[k] - z
				var along := dx * fx + dz * fz
				var off := dx * fz - dz * fx
				var r := _col_r[k]
				if along <= 0.0 or absf(off) >= r:
					continue
				best = minf(best, maxf(0.0, along - sqrt(r * r - off * off)))
	return best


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


func _pick_scatter(table: Array, rng: SimMath.SeededRng) -> String:
	var total := 0.0
	for entry: Array in table:
		total += float(entry[1])
	var roll := rng.next() * total
	for entry: Array in table:
		roll -= float(entry[1])
		if roll <= 0.0:
			return entry[0]
	return table[0][0]


func _build_pending_ground() -> void:
	while not _pending_ground.is_empty():
		var chunk: ChunkData = _pending_ground.pop_front()
		# Skip chunks that were unloaded again before their turn came.
		if _chunks.get(Vector2i(chunk.cx, chunk.cz)) != chunk:
			continue
		chunk.ground = _create_ground(chunk.cx, chunk.cz)
		add_child(chunk.ground)
		return


# Only one layout on an otherwise idle streaming frame. The centre of a
# candidate row is prepared first, then its neighbours on either side.
func _prepare_approaching(x: float, z: float) -> void:
	var size := DesertTerrain.CHUNK_SIZE
	var dx := x - (_center_cx + 0.5) * size
	var dz := z - (_center_cz + 0.5) * size
	var threshold := size * 0.5 - PREPARE_DISTANCE
	var col := signi(int(dx)) if absf(dx) >= threshold else 0
	var row := signi(int(dz)) if absf(dz) >= threshold else 0
	if col == 0 and row == 0:
		return
	var centre := Vector2i(_center_cx, _center_cz)
	var outer := VIEW_RADIUS_CHUNKS + 1
	for offset: int in [0, -1, 1, -2, 2]:
		if col and _try_prepare(centre + Vector2i(col * outer, offset)):
			return
		if row and _try_prepare(centre + Vector2i(offset, row * outer)):
			return
	if col and row:
		_try_prepare(centre + Vector2i(col, row) * outer)


func _try_prepare(key: Vector2i) -> bool:
	var layout: PreparedLayout = _prepared_chunks.get(key)
	if layout != null:
		if layout.complete or not layout.zone is BiomeRainforest:
			return false
		_preparing = layout
		_finish_layout(layout, 4)
		_preparing = null
		return true
	layout = PreparedLayout.new()
	_preparing = layout
	_begin_layout(layout, key)
	# Mine props still register with MineShift synchronously at activation.
	if layout.zone.id == "urban":
		# UrbanLayout writes jobs immediately after add_node. Route them to a
		# private queue during this synchronous layout, leaving live jobs alone.
		var live := UrbanLayout._waiting
		UrbanLayout._waiting = layout.buildings
		_finish_layout(layout)
		UrbanLayout._waiting = live
	elif layout.zone.id in ["desert", "plains", "rainforest", "magma", "hell", "suburban", "highway"]:
		_finish_layout(layout, 4)
	_preparing = null
	_prepared_chunks[key] = layout
	return true


func _activate_node(node: Node3D, buildings: Array[Dictionary]) -> void:
	add_child(node)
	if buildings.is_empty() or buildings[0].node.get_ref() != node:
		return
	# Match UrbanLayout._raise using the centre at the actual crossing.
	var job: Dictionary = buildings.pop_front()
	var slab: UrbanPlan.Slab = job.slab
	if view_centre().distance_to(job.mid) - maxf(slab.hx, slab.hz) > UrbanLayout.WAITS_AT:
		UrbanLayout._waiting.append(job)
	else:
		UrbanLayout._build(job)


func _create_chunk(key: Vector2i, defer_ground: bool) -> ChunkData:
	var layout: PreparedLayout = _prepared_chunks.get(key)
	if layout != null:
		for condition in layout.conditions:
			if not condition.call():
				_discard_prepared(key)
				layout = null
				break
	if layout == null:
		layout = PreparedLayout.new()
		_begin_layout(layout, key)
	else:
		_prepared_chunks.erase(key)
		for action in layout.actions:
			action.call()
		# A mine prop can still be broken after its old chunk streamed out.
		# Read persistent state only now, before publishing the staged roots.
		if not _uprooted.is_empty():
			for plant in layout.chunk.rooted:
				if _uprooted.has(plant.id):
					plant.state = PLANT_UPROOTED
					plant.list[plant.index] = HIDDEN_PLANT
					if layout.complete and _has_pack_visible_scenery:
						(layout.chunk.parts[plant.prop_name] as SceneryPart).write(plant.index, HIDDEN_PLANT)
	var chunk := layout.chunk
	if defer_ground:
		_pending_ground.append(chunk)
	else:
		chunk.ground = _create_ground(key.x, key.y)
		add_child(chunk.ground)
	if not layout.complete:
		_finish_layout(layout)
	for prop_name: String in chunk.placements:
		if not _prop_meshes.has(prop_name):
			_add_prop_batches(prop_name)
	return chunk


func _begin_layout(layout: PreparedLayout, key: Vector2i) -> void:
	var cx := key.x
	var cz := key.y
	var chunk := ChunkData.new()
	chunk.cx = cx
	chunk.cz = cz
	var rng := SimMath.SeededRng.new(int(floor(SimMath.hash2(cx, cz) * 4294967296.0)))
	var origin_x := float(cx) * DesertTerrain.CHUNK_SIZE
	var origin_z := float(cz) * DesertTerrain.CHUNK_SIZE
	var mid_x := origin_x + DesertTerrain.CHUNK_SIZE * 0.5
	var zone := Route.zone_for_chunk(mid_x, origin_z + DesertTerrain.CHUNK_SIZE * 0.5, SimMath.hash2(cx * 7 + 3, cz * 13 + 1))
	chunk.zone = zone
	chunk.path_clear = Route.path_style_at(mid_x).x + PATH_SHOULDER

	layout.world = self
	layout.chunk = chunk
	layout.zone = zone
	layout.biome_index = zone.index() if zone.index() >= 0 else Route.biome_index_at(mid_x, origin_z)
	layout.rng = rng
	layout.x0 = origin_x
	layout.z0 = origin_z
	layout.size = DesertTerrain.CHUNK_SIZE
	var on_path := Route.path_locate(mid_x, origin_z + DesertTerrain.CHUNK_SIZE * 0.5)
	layout.along = on_path.x
	layout.across = on_path.y
	layout.into = maxf(0.0, on_path.x - Route.biome_along(layout.biome_index))
	layout.height = DesertTerrain.ground_height(mid_x, origin_z + DesertTerrain.CHUNK_SIZE * 0.5)
	layout.scatter = zone.scatter
	layout.scatter_min = zone.scatter_min
	layout.scatter_max = zone.scatter_max
	layout.pebbles = zone.pebbles
	layout.shrubs = zone.shrubs
	layout.brush = zone.brush
	layout.ruins_chance = zone.ruins_chance
	layout.gate_chance = zone.gate_chance

	_place_depot(chunk, origin_x, origin_z)
	_place_outposts(chunk, origin_x, origin_z)
	_place_solid_ground(chunk, origin_x, origin_z)
	_place_lot_buildings(chunk, origin_x, origin_z)
	_place_path_wrecks(chunk, origin_x, origin_z)


func _finish_layout(layout: PreparedLayout, rows: int = RainforestCover.SIDE) -> void:
	var chunk := layout.chunk
	var zone := layout.zone
	var rng := layout.rng
	var origin_x := layout.x0
	var origin_z := layout.z0
	if layout.forest_row == 0:
		_place_features(layout)
	if zone is BiomeRainforest:
		var end := mini(layout.forest_row + rows, RainforestCover.SIDE)
		(zone as BiomeRainforest).lay_out_rows(layout, layout.forest_row, end)
		layout.forest_row = end
		if end < RainforestCover.SIDE:
			return
	else:
		zone.lay_out_chunk(layout)

	var has_ruins := false
	var ruins_x := 0.0
	var ruins_z := 0.0
	var ruins_facing := 0.0
	if rng.next() < layout.ruins_chance:
		ruins_x = origin_x + lerpf(18.0, 46.0, rng.next())
		ruins_z = origin_z + lerpf(18.0, 46.0, rng.next())
		ruins_facing = rng.next() * TAU
		# Ruins are laid out as a ring; one that the railway, the path or an
		# outpost would cut is left out whole.
		if _ring_fits(chunk, ruins_x, ruins_z, RUINS_CLEAR_RADIUS) and _fits(chunk, ruins_x, ruins_z, RUINS_CLEAR_RADIUS * 0.5):
			has_ruins = _place_ruins(chunk, ruins_x, ruins_z, ruins_facing, rng)
	if not has_ruins:
		_place_drift_gate(chunk, origin_x, origin_z, layout.gate_chance)

	var features: Array[Dictionary] = []
	var scatter_count := layout.scatter_min + int(floor(rng.next() * float(layout.scatter_max - layout.scatter_min + 1)))
	for _i in scatter_count if not layout.scatter.is_empty() else 0:
		var scatter_name := _pick_scatter(layout.scatter, rng)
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

	_place_chunk_scraps(chunk, origin_x, origin_z, has_ruins, ruins_x, ruins_z, ruins_facing, features, rng)

	for _i in layout.pebbles:
		_place_decor(chunk, "pebble", origin_x + rng.next() * DesertTerrain.CHUNK_SIZE, origin_z + rng.next() * DesertTerrain.CHUNK_SIZE, rng.next() * TAU, rng)
	for _i in layout.shrubs:
		_place_decor(chunk, "shrub", origin_x + rng.next() * DesertTerrain.CHUNK_SIZE, origin_z + rng.next() * DesertTerrain.CHUNK_SIZE, rng.next() * TAU, rng)
	for _i in layout.brush:
		_add_brush(
			chunk, origin_x + rng.next() * DesertTerrain.CHUNK_SIZE, origin_z + rng.next() * DesertTerrain.CHUNK_SIZE,
			lerpf(zone.brush_scale.x, zone.brush_scale.y, rng.next()), rng.next() * TAU,
		)
	_sort_brush(chunk)
	for prop_name: String in chunk.placements:
		_pack_part(chunk, prop_name)
	if _has_build_collider_grid:
		_pack_grid_records(chunk)
	layout.complete = true


# Sets down the biome's features (Biome.features) that fall in a chunk: props
# at intervals or at chosen distances along the path or the track.
func _place_features(layout: ChunkLayout) -> void:
	var zone := layout.zone
	if zone.features.is_empty():
		return
	var border_x := Route.biome_x(layout.biome_index)
	for row: Dictionary in zone.features:
		var on_rail: bool = row.get("line", "path") == "rail"
		var base := Route.rail_along_at_x(border_x) if on_rail else Route.biome_along(layout.biome_index)
		var across: float = row.get("across", 0.0)
		var reach: float = row.get("reach", 0.0)
		var pad := absf(across) + reach + 1.0
		var low := (Route.rail_along_at_x(layout.x0 - pad) if on_rail else Route.path_along_at_x(layout.x0 - pad)) - base
		var high := (Route.rail_along_at_x(layout.x0 + layout.size + pad) if on_rail else Route.path_along_at_x(layout.x0 + layout.size + pad)) - base
		low = maxf(low, float(row.get("from", 0.0)))
		high = minf(high, float(row.get("to", INF)))
		if high < low:
			continue
		if row.has("at"):
			var spots: Array = row["at"]
			for n in spots.size():
				if float(spots[n]) >= low and float(spots[n]) <= high:
					_place_feature(layout, row, n, base + float(spots[n]), on_rail, across, reach)
		elif float(row.get("every", 0.0)) > 0.0:
			var every: float = row["every"]
			var first: float = row.get("first", 0.0)
			for n in range(maxi(0, int(ceil((low - first) / every))), int(floor((high - first) / every)) + 1):
				_place_feature(layout, row, n, base + first + float(n) * every, on_rail, across, reach)


func _place_feature(layout: ChunkLayout, row: Dictionary, count: int, along: float, on_rail: bool, across: float, reach: float) -> void:
	var on_line := Route.rail_at(along) if on_rail else Route.path_at(along)
	var heading := on_line.z
	if row.get("alternate", false) and count % 2 == 1:
		across = -across
	var x := on_line.x + cos(heading) * across
	var z := on_line.y - sin(heading) * across
	if x + reach < layout.x0 or x - reach >= layout.x0 + layout.size or z + reach < layout.z0 or z - reach >= layout.z0 + layout.size:
		return
	if row.has("call"):
		layout.zone.place_feature(layout, row, count, x, z, heading)
		return
	if x * x + z * z < SPAWN_CLEARING * SPAWN_CLEARING or Route.near_outpost(x, z, 2.0) or Rails.near_depot(x, z, 2.0):
		return
	layout.set_down(row["prop"], x, z, heading + float(row.get("turn", 0.0)), float(row.get("scale", 1.0)))


# Pebbles and shrubs have no collider, so _fits() never sees them; this keeps
# them off the railway and the path, and out of depot yards, outposts and
# solid ground.
func _place_decor(chunk: ChunkData, prop_name: String, x: float, z: float, yaw: float, rng: SimMath.SeededRng) -> void:
	if _near_infrastructure(chunk, x, z) or (chunk.solid_cells != 0 and _in_solid_cell(chunk, x, z)):
		return
	_place(chunk, prop_name, x, z, yaw, rng)


func _in_solid_cell(chunk: ChunkData, x: float, z: float) -> bool:
	var cell := DesertTerrain.CHUNK_SIZE / float(chunk.solid_side)
	var cell_x := clampi(int(floor((x - float(chunk.cx) * DesertTerrain.CHUNK_SIZE) / cell)), 0, chunk.solid_side - 1)
	var cell_z := clampi(int(floor((z - float(chunk.cz) * DesertTerrain.CHUNK_SIZE) / cell)), 0, chunk.solid_side - 1)
	return (chunk.solid_cells & (1 << (cell_z * chunk.solid_side + cell_x))) != 0


# True when a ring of obstacles `radius` across is clear of the railway, the
# path, depots and outposts.
func _ring_fits(chunk: ChunkData, x: float, z: float, radius: float) -> bool:
	if Rails.near_track(x, z, radius + Rails.TRACK_CLEARANCE) or Rails.near_depot(x, z, radius):
		return false
	return not Route.near_path(x, z, radius + chunk.path_clear) and not Route.near_outpost(x, z, radius)


# Adds the colliders of any outpost that reaches into this chunk. Outposts
# draws the buildings themselves.
func _place_outposts(chunk: ChunkData, origin_x: float, origin_z: float) -> void:
	var size := DesertTerrain.CHUNK_SIZE
	var reach := Route.OUTPOST_HALF_LENGTH + 22.0
	for outpost in Route.outposts():
		var centre := Route.outpost_centre(outpost)
		if centre.x + reach < origin_x or centre.x - reach >= origin_x + size or centre.y + reach < origin_z or centre.y - reach >= origin_z + size:
			continue
		var owner := chunk.prop_count
		chunk.prop_count += 1
		for local in Outposts.colliders(outpost["open"], outpost["kind"] == Route.KIND_RAIL, int(outpost["border"]) == UrbanPlan.BIOME):
			var x := centre.x + local.x
			var z := centre.y + local.y
			if x < origin_x or x >= origin_x + size or z < origin_z or z >= origin_z + size:
				continue
			chunk.colliders.append(Collider.new(x, z, local.z, true, owner, false))


# Marks the chunk's cells of solid ground (cave rock, a biome's own mask, the
# wall at the end of a world), gives each cell that borders open ground a
# collider, and draws the biome's wall prop over it.
func _place_solid_ground(chunk: ChunkData, origin_x: float, origin_z: float) -> void:
	if chunk.zone.builds_own_walls or not Route.solid_ground_near(origin_x, DesertTerrain.CHUNK_SIZE):
		return
	var zone := chunk.zone
	var side := 8 if zone.wall_cell <= 8.0 else 4
	var cell := DesertTerrain.CHUNK_SIZE / float(side)
	var radius := cell * (WALL_FLAT_RADIUS if zone.walls_flat else WALL_ROUND_RADIUS)
	chunk.solid_side = side
	for cell_z in side:
		for cell_x in side:
			var x := origin_x + (float(cell_x) + 0.5) * cell
			var z := origin_z + (float(cell_z) + 0.5) * cell
			if Route.blocked_at(x, z) and _ring_fits(chunk, x, z, radius):
				chunk.solid_cells |= 1 << (cell_z * side + cell_x)
	if chunk.solid_cells == 0:
		return
	chunk.solid_flat = zone.walls_flat
	# Nothing reaches a cell with solid ground on all four sides, so only the
	# face of the rock is given colliders.
	for cell_z in side:
		for cell_x in side:
			if (chunk.solid_cells & (1 << (cell_z * side + cell_x))) == 0:
				continue
			var x := origin_x + (float(cell_x) + 0.5) * cell
			var z := origin_z + (float(cell_z) + 0.5) * cell
			var buried := true
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := cell_x + step.x
				var nz := cell_z + step.y
				if nx >= 0 and nx < side and nz >= 0 and nz < side:
					if (chunk.solid_cells & (1 << (nz * side + nx))) == 0:
						buried = false
						break
				elif not Route.blocked_at(x + float(step.x) * cell, z + float(step.y) * cell):
					buried = false
					break
			if buried:
				continue
			var owner := chunk.prop_count
			chunk.prop_count += 1
			var wall := Collider.new(x, z, radius, true, owner, false)
			wall.flat = zone.walls_flat
			chunk.colliders.append(wall)
	if zone.wall_prop == "":
		return
	var key := _dressed(zone, zone.wall_prop)
	var prop: Props.PropDef = _props[key]
	for cell_z in side:
		for cell_x in side:
			if (chunk.solid_cells & (1 << (cell_z * side + cell_x))) == 0:
				continue
			var x := origin_x + (float(cell_x) + 0.5) * cell
			var z := origin_z + (float(cell_z) + 0.5) * cell
			var ix := chunk.cx * side + cell_x
			var iz := chunk.cz * side + cell_z
			var grow := lerpf(0.9, 1.2, SimMath.hash2(ix * 3 + 1, iz * 5 + 2))
			var jx := (SimMath.hash2(ix, iz * 7 + 5) - 0.5) * cell * 0.3
			var jz := (SimMath.hash2(ix * 11 + 3, iz) - 0.5) * cell * 0.3
			# Flat walls stand square on their cells; rock is tumbled.
			if zone.walls_flat:
				grow = 1.0
				jx = 0.0
				jz = 0.0
			var y := DesertTerrain.ground_height(x + jx, z + jz) - prop.sink * zone.wall_scale.y
			var yaw := float(int(floor(SimMath.hash2(ix * 13 + 7, iz * 17 + 1) * 4.0))) * PI * 0.5 if zone.walls_flat else SimMath.hash2(ix * 13 + 7, iz * 17 + 1) * TAU
			_add_instance(chunk, key, SimMath.sim_transform(
				x + jx, y, z + jz, yaw, 0.0, 0.0,
				zone.wall_scale.x * grow, zone.wall_scale.y * grow, zone.wall_scale.x * grow,
			))


# Stands the biome's buildings on the lots between the streets its look
# paints: each block is divided into plots, and the biome's share of them is
# built on.
func _place_lot_buildings(chunk: ChunkData, origin_x: float, origin_z: float) -> void:
	var zone := chunk.zone
	if zone.lot_buildings <= 0.0:
		return
	var grid := zone.streets()
	if grid == Vector3.ZERO:
		return
	var size := DesertTerrain.CHUNK_SIZE
	var lot := Vector2(grid.x - grid.z * 2.0, grid.y - grid.z * 2.0)
	if lot.x <= 0.0 or lot.y <= 0.0:
		return
	var plots_x := maxi(1, int(round(lot.x / zone.lot_plot_metres)))
	var plots_z := maxi(1, int(round(lot.y / zone.lot_plot_metres)))
	var plot := Vector2(lot.x / float(plots_x), lot.y / float(plots_z))
	var key := _dressed(zone, zone.lot_building_prop)
	var radius := zone.lot_building_radius
	# A plot with room to spare has its building set anywhere in it.
	var slack := Vector2(maxf(0.0, plot.x * 0.5 - radius - 1.0), maxf(0.0, plot.y * 0.5 - radius - 1.0))
	var corner := Biomes.at_index(Route.round_biome).street_origin()
	for block_z in range(int(floor((origin_z - corner.y) / grid.y)), int(floor((origin_z - corner.y + size) / grid.y)) + 1):
		for block_x in range(int(floor((origin_x - corner.x) / grid.x)), int(floor((origin_x - corner.x + size) / grid.x)) + 1):
			for plot_z in plots_z:
				for plot_x in plots_x:
					var ix := block_x * plots_x + plot_x
					var iz := block_z * plots_z + plot_z
					var x := corner.x + float(block_x) * grid.x + grid.z + (float(plot_x) + 0.5) * plot.x + (SimMath.hash2(ix * 5 + 1, iz * 3 + 2) * 2.0 - 1.0) * slack.x
					var z := corner.y + float(block_z) * grid.y + grid.z + (float(plot_z) + 0.5) * plot.y + (SimMath.hash2(ix * 7 + 4, iz * 11 + 6) * 2.0 - 1.0) * slack.y
					if x < origin_x or x >= origin_x + size or z < origin_z or z >= origin_z + size:
						continue
					if SimMath.hash2(ix, iz) >= zone.lot_buildings:
						continue
					if x * x + z * z < (SPAWN_CLEARING + radius) * (SPAWN_CLEARING + radius) or not _ring_fits(chunk, x, z, radius):
						continue
					if chunk.solid_cells != 0 and _in_solid_cell(chunk, x, z):
						continue
					var quarter_turns := int(floor(SimMath.hash2(ix * 17 + 9, iz * 13 + 3) * 4.0))
					var y := minf(
						minf(DesertTerrain.ground_height(x - radius, z), DesertTerrain.ground_height(x + radius, z)),
						minf(DesertTerrain.ground_height(x, z - radius), DesertTerrain.ground_height(x, z + radius)),
					) - 0.3
					_add_instance(chunk, key, SimMath.sim_transform(
						x, y, z, float(quarter_turns) * PI * 0.5, 0.0, 0.0,
						zone.lot_building_scale.x, zone.lot_building_scale.y, zone.lot_building_scale.x,
					))
					var owner := chunk.prop_count
					chunk.prop_count += 1
					chunk.colliders.append(Collider.new(x, z, radius, true, owner, false))


# Leaves wrecks on the stretch of path that crosses this chunk: one about
# every 1000 / wrecks-per-km metres of path, each to one side of the centre
# line so there is always a way past.
func _place_path_wrecks(chunk: ChunkData, origin_x: float, origin_z: float) -> void:
	var size := DesertTerrain.CHUNK_SIZE
	var per_km := Route.path_wrecks_per_km_at(origin_x + size * 0.5)
	if per_km <= 0.0:
		return
	var spacing := 1000.0 / per_km
	var from := Route.path_along_at_x(origin_x)
	var to := Route.path_along_at_x(origin_x + size)
	var half_width := chunk.path_clear - PATH_SHOULDER
	for n in range(int(ceil(from / spacing)) - 1, int(floor(to / spacing)) + 2):
		var length := (float(n) + (SimMath.hash2(n, 91) - 0.5) * 0.6) * spacing
		var on_path := Route.path_at(length)
		var heading := on_path.z
		var side := 1.0 if SimMath.hash2(n, 37) < 0.5 else -1.0
		var off := side * lerpf(0.3, 0.75, SimMath.hash2(n, 53)) * maxf(0.0, half_width - 1.4)
		var x := on_path.x + cos(heading) * off
		var z := on_path.y - sin(heading) * off
		if x < origin_x or x >= origin_x + size or z < origin_z or z >= origin_z + size:
			continue
		if x * x + z * z < (SPAWN_CLEARING + 30.0) * (SPAWN_CLEARING + 30.0) or Route.near_outpost(x, z, 6.0):
			continue
		if Rails.near_track(x, z, 4.0 + Rails.TRACK_CLEARANCE) or Rails.near_depot(x, z, 4.0):
			continue
		var rng := SimMath.SeededRng.new(int(floor(SimMath.hash2(n, 77) * 4294967296.0)))
		_place(chunk, "wreck", x, z, heading + (SimMath.hash2(n, 11) - 0.5) * 2.4, rng, false, 1.0, 0.0, [], WRECK_SCALE)


# --- brush: plants only the car meets ------------------------------------------

func _near_infrastructure(chunk: ChunkData, x: float, z: float) -> bool:
	# Most chunks are nowhere near the railway or the path: asked once of the
	# whole chunk, the answer spares every plant of it the question.
	if chunk.brush_near < 0:
		var mid_x := (float(chunk.cx) + 0.5) * DesertTerrain.CHUNK_SIZE
		var mid_z := (float(chunk.cz) + 0.5) * DesertTerrain.CHUNK_SIZE
		var reach := DesertTerrain.CHUNK_SIZE * 0.72
		chunk.brush_near = 0
		if Rails.near_track(mid_x, mid_z, Rails.TRACK_DECOR_CLEARANCE + reach) or Rails.near_depot(mid_x, mid_z, -8.0 + reach):
			chunk.brush_near |= 1
		if Route.near_path(mid_x, mid_z, chunk.path_clear - PATH_SHOULDER + 0.5 + reach) or Route.near_outpost(mid_x, mid_z, -8.0 + reach):
			chunk.brush_near |= 2
	if (chunk.brush_near & 1) != 0 and (Rails.near_track(x, z, Rails.TRACK_DECOR_CLEARANCE) or Rails.near_depot(x, z, -8.0)):
		return true
	return (chunk.brush_near & 2) != 0 and (Route.near_path(x, z, chunk.path_clear - PATH_SHOULDER + 0.5) or Route.near_outpost(x, z, -8.0))


func _add_brush(chunk: ChunkData, x: float, z: float, scale: float, yaw: float) -> void:
	var zone := chunk.zone
	if _near_infrastructure(chunk, x, z):
		return
	if x * x + z * z < SPAWN_CLEARING * SPAWN_CLEARING * 0.25 or (chunk.solid_cells != 0 and _in_solid_cell(chunk, x, z)):
		return
	if chunk.brush.size() >= BRUSH_ID_STRIDE:
		return
	if chunk.brush_key == "":
		chunk.brush_key = _dressed(zone, zone.brush_prop)
	var prop: Props.PropDef = _props[chunk.brush_key]
	var xform := SimMath.sim_transform(x, DesertTerrain.ground_height(x, z) - prop.sink * scale, z, yaw, 0.0, 0.0, scale, scale, scale)
	var radius := zone.brush_radius * scale
	if not chunk.placements.has(chunk.brush_key):
		chunk.placements[chunk.brush_key] = []
	var list: Array = chunk.placements[chunk.brush_key]
	var slot := list.size()
	# Reserve the slot even across reloads so regrowth is also a single patch.
	if _shredded.has(_brush_id(chunk, chunk.brush.size())):
		radius = -radius
		list.append(Transform3D(Basis.from_scale(Vector3.ZERO), xform.origin))
	else:
		list.append(xform)
	chunk.brush.append(Vector3(x, z, radius))
	chunk.brush_slot.append(slot)
	chunk.brush_xform.append(xform)


func _brush_id(chunk: ChunkData, index: int) -> int:
	return ((chunk.cx + 32768) * 65536 + (chunk.cz + 32768)) * BRUSH_ID_STRIDE + index


func _sort_brush(chunk: ChunkData) -> void:
	if chunk.brush.is_empty():
		return
	chunk.brush_cells.resize(BRUSH_CELLS * BRUSH_CELLS)
	for i in BRUSH_CELLS * BRUSH_CELLS:
		chunk.brush_cells[i] = PackedInt32Array()
	var cell := DesertTerrain.CHUNK_SIZE / float(BRUSH_CELLS)
	for i in chunk.brush.size():
		var at := chunk.brush[i]
		var cell_x := clampi(int(floor((at.x - float(chunk.cx) * DesertTerrain.CHUNK_SIZE) / cell)), 0, BRUSH_CELLS - 1)
		var cell_z := clampi(int(floor((at.y - float(chunk.cz) * DesertTerrain.CHUNK_SIZE) / cell)), 0, BRUSH_CELLS - 1)
		chunk.brush_cells[cell_z * BRUSH_CELLS + cell_x].append(i)


# Shreds the brush within `radius` of a point and returns how many plants
# went. The car does this as it drives; blasts and anything else that should
# clear undergrowth may call it too. `regrow` brings shredded brush back.
func shred_brush(x: float, z: float, radius: float, regrow: bool = false) -> int:
	var count := 0
	var reach := radius + BRUSH_MAX_RADIUS
	var size := DesertTerrain.CHUNK_SIZE
	var cell := size / float(BRUSH_CELLS)
	for cz in range(int(floor((z - reach) / size)), int(floor((z + reach) / size)) + 1):
		for cx in range(int(floor((x - reach) / size)), int(floor((x + reach) / size)) + 1):
			var chunk: ChunkData = _chunks.get(Vector2i(cx, cz))
			if chunk == null or chunk.brush_cells.is_empty():
				continue
			var min_x := clampi(int(floor((x - reach - float(cx) * size) / cell)), 0, BRUSH_CELLS - 1)
			var max_x := clampi(int(floor((x + reach - float(cx) * size) / cell)), 0, BRUSH_CELLS - 1)
			var min_z := clampi(int(floor((z - reach - float(cz) * size) / cell)), 0, BRUSH_CELLS - 1)
			var max_z := clampi(int(floor((z + reach - float(cz) * size) / cell)), 0, BRUSH_CELLS - 1)
			for cell_z in range(min_z, max_z + 1):
				for cell_x in range(min_x, max_x + 1):
					for i in chunk.brush_cells[cell_z * BRUSH_CELLS + cell_x]:
						var plant := chunk.brush[i]
						if (plant.z < 0.0) != regrow:
							continue
						var dx := plant.x - x
						var dz := plant.y - z
						var touch := radius + absf(plant.z)
						if dx * dx + dz * dz >= touch * touch:
							continue
						_set_brush(chunk, i, regrow)
						count += 1
	return count


func _set_brush(chunk: ChunkData, index: int, alive: bool) -> void:
	var plant := chunk.brush[index]
	chunk.brush[index] = Vector3(plant.x, plant.y, absf(plant.z) if alive else -absf(plant.z))
	var id := _brush_id(chunk, index)
	if alive:
		_shredded.erase(id)
	else:
		_shredded[id] = true
		if on_brush_shredded.is_valid():
			on_brush_shredded.call(plant.x, plant.y)
	var slot := chunk.brush_slot[index]
	var xform := chunk.brush_xform[index] if alive else Transform3D(Basis().scaled(Vector3.ZERO), chunk.brush_xform[index].origin)
	_patch_instance(chunk, chunk.brush_key, slot, xform)


# --- colliders added while playing ---------------------------------------------

# A round collider for something that arrives during play: fallen rock,
# rubble, a roadblock. Returns an id for remove_collider(). It reaches the
# car, raiders and loose bodies within EXTRA_REBUILD_SECONDS; call
# refresh_colliders() to have it at once. It makes no drift gates, and it
# lasts until removed or the world is reset.
func add_collider(x: float, z: float, radius: float, hard: bool = true) -> int:
	var col := Collider.new(x, z, radius, hard, 0, false)
	col.id = _next_extra_id
	_next_extra_id += 1
	_extra[col.id] = col
	_dyn_revision += 1
	return col.id


func remove_collider(id: int) -> void:
	if _extra.erase(id):
		_dyn_revision += 1


func refresh_colliders() -> void:
	if _grid_dyn_revision == _dyn_revision:
		return
	_extra_wait = EXTRA_REBUILD_SECONDS
	if _center_cx != NO_CENTER:
		_rebuild_collider_grid()


# --- flat-sided walls ----------------------------------------------------------

# Pushes a body out of the flat-sided wall cells it overlaps. Cells that
# touch are treated as one wall, so there is no seam to catch on.
func _resolve_flat(body: Variant, radius: float, contact: Contact) -> bool:
	var bx: float = body.x
	var bz: float = body.z
	var ox := _grid_ox * 2
	var oz := _grid_oz * 2
	var min_x := maxi(int(floor((bx - radius) / FLAT_CELL)) - ox, 0)
	var max_x := mini(int(floor((bx + radius) / FLAT_CELL)) - ox, FLAT_SPAN - 1)
	var min_z := maxi(int(floor((bz - radius) / FLAT_CELL)) - oz, 0)
	var max_z := mini(int(floor((bz + radius) / FLAT_CELL)) - oz, FLAT_SPAN - 1)
	var hit := false
	for gz in range(min_z, max_z + 1):
		for gx in range(min_x, max_x + 1):
			var at := gz * FLAT_SPAN + gx
			if _flat[at] == 0:
				continue
			var west := gx > 0 and _flat[at - 1] != 0
			var east := gx < FLAT_SPAN - 1 and _flat[at + 1] != 0
			var south := gz > 0 and _flat[at - FLAT_SPAN] != 0
			var north := gz < FLAT_SPAN - 1 and _flat[at + FLAT_SPAN] != 0
			var x_low := float(gx + ox) * FLAT_CELL
			var z_low := float(gz + oz) * FLAT_CELL
			var x_high := x_low + FLAT_CELL
			var z_high := z_low + FLAT_CELL
			# A side shared with more wall is no edge: the wall runs on past it.
			var px := clampf(bx, x_low - (FLAT_CELL if west else 0.0), x_high + (FLAT_CELL if east else 0.0))
			var pz := clampf(bz, z_low - (FLAT_CELL if south else 0.0), z_high + (FLAT_CELL if north else 0.0))
			var dx := bx - px
			var dz := bz - pz
			var dist_sq := dx * dx + dz * dz
			if dist_sq >= radius * radius:
				continue
			var nx := 0.0
			var nz := 0.0
			if dist_sq > 0.000001:
				var dist := sqrt(dist_sq)
				nx = dx / dist
				nz = dz / dist
				bx = px + nx * radius
				bz = pz + nz * radius
			else:
				# The centre is inside the wall: out through the nearest open face.
				var best := INF
				if not west and bx - x_low < best:
					best = bx - x_low
					nx = -1.0
					nz = 0.0
				if not east and x_high - bx < best:
					best = x_high - bx
					nx = 1.0
					nz = 0.0
				if not south and bz - z_low < best:
					best = bz - z_low
					nx = 0.0
					nz = -1.0
				if not north and z_high - bz < best:
					best = z_high - bz
					nx = 0.0
					nz = 1.0
				if best == INF:
					continue
				bx += nx * (best + radius)
				bz += nz * (best + radius)
			hit = true
			contact.nx = nx
			contact.nz = nz
			contact.hard = true
	if hit:
		body.x = bx
		body.z = bz
	return hit


func _add_instance(chunk: ChunkData, key: String, xform: Transform3D) -> void:
	if not chunk.placements.has(key):
		chunk.placements[key] = []
	(chunk.placements[key] as Array).append(xform)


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
	if _preparing:
		_preparing.actions.append(_announce_depot.bind(depot))
	else:
		_announce_depot(depot)


func _announce_depot(depot: Vector3) -> void:
	var depot_id := "depot:%d:%d" % [int(round(depot.x)), int(round(depot.y))]
	if not _spawned_caches.has(depot_id):
		_spawned_caches[depot_id] = true
		# A junction depot, and the one the Desert's line begins at, hold nothing.
		if on_spawn_depot.is_valid() and not Rails.depot_is_empty(depot):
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


func _place_drift_gate(chunk: ChunkData, origin_x: float, origin_z: float, chance: float) -> void:
	var rng := SimMath.SeededRng.new(int(floor(SimMath.hash2(chunk.cx * 31 + 7, chunk.cz * 17 - 3) * 4294967296.0)))
	if rng.next() >= chance:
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
		_gate_piece = true
		_place(chunk, near[0], nx, nz, theta - float(near[1]), rng, false, 1.0, 0.0, [], float(near[2]))
		_place(chunk, far[0], fx, fz, theta + PI - float(far[1]), rng, false, 1.0, 0.0, [], float(far[2]))
		_gate_piece = false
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
			if not col.gates:
				continue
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


func _place_ruins(chunk: ChunkData, x: float, z: float, facing: float, rng: SimMath.SeededRng) -> bool:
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
		chunk.reserved.append(Vector3(x, z, RUINS_CLEAR_RADIUS))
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
	has_ruins: bool,
	ruins_x: float,
	ruins_z: float,
	ruins_facing: float,
	features: Array[Dictionary],
	rng: SimMath.SeededRng,
) -> void:
	if has_ruins:
		if rng.next() < RUINS_SCRAP_CHANCE:
			_place_ruins_scraps(chunk, ruins_x, ruins_z, ruins_facing, rng)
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
		if chunk.zone.pushes_out and Route.blocked_at(px, pz):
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


func _place_ruins_scraps(
	chunk: ChunkData,
	ruins_x: float,
	ruins_z: float,
	ruins_facing: float,
	rng: SimMath.SeededRng,
) -> void:
	var count := FEATURE_SCRAP_MIN if rng.next() < 0.5 else FEATURE_SCRAP_MAX
	var positions := PackedVector2Array()
	var base_angle := ruins_facing + rng.next() * TAU
	for i in count:
		var sector_angle := base_angle + (float(i) / float(count)) * TAU
		var placed := false
		for _attempt in 16:
			var angle := sector_angle + lerpf(-0.48, 0.48, rng.next())
			var dist := lerpf(RUINS_SCRAP_MIN_DIST, RUINS_SCRAP_MAX_DIST, rng.next())
			var sx := ruins_x + sin(angle) * dist
			var sz := ruins_z + cos(angle) * dist
			if not _valid_feature_scrap_spot(chunk, sx, sz, positions, RUINS_SCRAP_SPACING, true):
				continue
			positions.append(Vector2(sx, sz))
			placed = true
			break
		if not placed:
			for _attempt in 12:
				var angle := rng.next() * TAU
				var dist := lerpf(RUINS_SCRAP_MIN_DIST, RUINS_SCRAP_MAX_DIST + 1.0, rng.next())
				var sx := ruins_x + sin(angle) * dist
				var sz := ruins_z + cos(angle) * dist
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
	if _preparing:
		_preparing.actions.append(_announce_cache.bind(cache_id, positions))
	else:
		_announce_cache(cache_id, positions)


func _announce_cache(cache_id: String, positions: PackedVector2Array) -> void:
	if not _spawned_caches.has(cache_id):
		_spawned_caches[cache_id] = true
		if on_spawn_cache.is_valid():
			on_spawn_cache.call(positions)


func _fits(chunk: ChunkData, x: float, z: float, footprint: float) -> bool:
	if sqrt(x * x + z * z) < SPAWN_CLEARING:
		return false
	if Rails.near_track(x, z, footprint + Rails.TRACK_CLEARANCE) or Rails.near_depot(x, z, footprint):
		return false
	if Route.near_path(x, z, footprint + chunk.path_clear) or Route.near_outpost(x, z, footprint):
		return false
	if chunk.solid_cells != 0 and (
		_in_solid_cell(chunk, x - footprint, z) or _in_solid_cell(chunk, x + footprint, z)
		or _in_solid_cell(chunk, x, z - footprint) or _in_solid_cell(chunk, x, z + footprint)
	):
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
	prop_name = _dressed(chunk.zone, prop_name)
	var prop: Props.PropDef = _props[prop_name]
	var scale := stack_scale if is_stack else (fixed_scale if fixed_scale > 0.0 else lerpf(prop.min_scale, prop.max_scale, rng.next()) * _scatter_scale(chunk, prop))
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
				_gate_piece or chunk.zone == null or chunk.zone.gates_between_obstacles,
			))

	var squash := 1.0 if is_stack else lerpf(0.85, 1.15, rng.next())
	var y := (stack_y if is_stack else DesertTerrain.ground_height(x, z)) - prop.sink * scale

	if prop.loose != null:
		var chunk_key_num := (chunk.cx + 32768) * 65536 + (chunk.cz + 32768)
		var rid := chunk_key_num * ROOTED_ID_STRIDE + chunk.rooted.size()
		var alive := _preparing != null or not _uprooted.has(rid)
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


# Solid scattered obstacles are sized by the biome; plants, tyres and wrecks
# keep the size their physics is tuned for.
func _scatter_scale(chunk: ChunkData, prop: Props.PropDef) -> float:
	if chunk.zone == null or prop.loose != null or prop.colliders.is_empty():
		return 1.0
	return chunk.zone.scatter_scale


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
		var chunk: ChunkData = _chunks.get(member.chunk_key)
		if chunk != null and is_same(chunk.placements.get(member.prop_name), member.list):
			_patch_instance(chunk, member.prop_name, member.index, HIDDEN_PLANT)
		var spawned := _loose.spawn(member.prop_name, prop.loose, member.x, member.y, member.z, member.yaw, member.scale, member.scale_y)
		_fast.add_loose_bound(spawned.x, spawned.z, spawned.reach)


func _bend(plant: Rooted) -> void:
	if plant.state != PLANT_ROOTED:
		return
	if _swaying.size() >= SWAY_CAPACITY:
		_settle(_swaying[0])
	plant.state = PLANT_SWAYING
	plant.saved_xform = plant.list[plant.index]
	_patch_instance(_chunks[plant.chunk_key], plant.prop_name, plant.index, HIDDEN_PLANT)
	_swaying.append(plant)


func _settle(plant: Rooted) -> void:
	_swaying.erase(plant)
	plant.lean_x = 0.0
	plant.lean_z = 0.0
	plant.sway_x = 0.0
	plant.sway_z = 0.0
	if plant.state != PLANT_SWAYING:
		return
	plant.state = PLANT_ROOTED
	_patch_instance(_chunks[plant.chunk_key], plant.prop_name, plant.index, plant.saved_xform)
	plant.saved_xform = null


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


func _pack_part(chunk: ChunkData, key: String) -> void:
	var part := SceneryPart.new()
	chunk.parts[key] = part
	if _has_pack_visible_scenery:
		var list: Array = chunk.placements[key]
		part.buffer.resize(list.size() * 12)
		for i in list.size():
			part.write(i, list[i])


func _patch_instance(chunk: ChunkData, key: String, slot: int, xf: Transform3D) -> void:
	chunk.placements[key][slot] = xf
	var part: SceneryPart = chunk.parts[key]
	if _has_pack_visible_scenery:
		part.write(slot, xf)
	if part.base >= 0:
		var mmi: MultiMeshInstance3D = _prop_meshes[key]
		mmi.multimesh.set_instance_transform(part.base + slot, xf)


func _mark_dirty(chunk: ChunkData) -> void:
	for key: String in chunk.parts:
		_dirty_props[key] = true


func _update_scenery(streamed: bool = false) -> void:
	var mask := 0
	for i in _loaded.size():
		var chunk := _loaded[i]
		if not SimMath.view_active or SimMath.in_view((chunk.cx + 0.5) * DesertTerrain.CHUNK_SIZE, (chunk.cz + 0.5) * DesertTerrain.CHUNK_SIZE, SCENERY_PAD):
			mask |= 1 << i
	if not streamed and mask == _visible_mask:
		return
	_visible_mask = mask
	# Streaming may have shifted the mask indices. Compare visibility on the
	# chunks themselves so retained, unchanged parts keep their existing slots.
	for i in _loaded.size():
		var chunk := _loaded[i]
		var shown := (mask & (1 << i)) != 0
		if chunk.visible != shown:
			chunk.visible = shown
			_mark_dirty(chunk)
	for key: String in _dirty_props:
		_rebuild_instances_of(key)
	_dirty_props.clear()


func _rebuild_instances_of(key: String) -> void:
	var mmi: MultiMeshInstance3D = _prop_meshes[key]
	var mm := mmi.multimesh
	var transforms := PackedFloat32Array()
	var offsets := PackedInt32Array()
	var counts := PackedInt32Array()
	var shown := PackedByteArray()
	var total := 0
	for chunk in _loaded:
		var part: SceneryPart = chunk.parts.get(key)
		if part == null:
			continue
		if not chunk.visible:
			part.base = -1
			continue
		var count := (chunk.placements[key] as Array).size()
		part.base = total
		total += count
		if _has_pack_visible_scenery:
			offsets.append(transforms.size() / 12)
			counts.append(count)
			shown.append(1)
			transforms.append_array(part.buffer)
	if total > mm.instance_count:
		mm.instance_count = maxi(total, maxi(8, mm.instance_count * 2))
	var packed := 0
	if total > 0 and _has_pack_visible_scenery:
		packed = _fast.call("pack_visible_scenery", transforms, offsets, counts, shown, mm.get_rid())
	# The dummy renderer exposes no capacity through the RID even after
	# instance_count is set. Keep resource counts and slots valid there too.
	if packed != total:
		var idx := 0
		for chunk in _loaded:
			if chunk.visible and chunk.placements.has(key):
				for xf: Transform3D in chunk.placements[key]:
					mm.set_instance_transform(idx, xf)
					idx += 1
	mm.visible_instance_count = total
	mmi.visible = total > 0


func _clear_collider_grid() -> void:
	_col_start.fill(0)
	_root_start.fill(0)
	_col_x.clear()
	_col_z.clear()
	_col_r.clear()
	_col_hard.clear()
	_col_flat.clear()
	_flat_any = false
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


func _pack_colliders(colliders: Array) -> PackedFloat64Array:
	var cols := PackedFloat64Array()
	cols.resize(colliders.size() * 5)
	var i := 0
	for col: Collider in colliders:
		cols[i] = col.x
		cols[i + 1] = col.z
		cols[i + 2] = col.r
		cols[i + 3] = float(col.hard)
		cols[i + 4] = float(col.flat)
		i += 5
	return cols


# Static records stay with the layout. FastWorld.mark_uprooted filters dead
# roots by ID on every rebuild, preserving alignment with the object list.
func _pack_grid_records(chunk: ChunkData) -> void:
	var roots := PackedFloat64Array()
	roots.resize(chunk.rooted.size() * 5)
	var i := 0
	for plant in chunk.rooted:
		roots[i] = plant.x
		roots[i + 1] = plant.z
		roots[i + 2] = plant.r
		roots[i + 3] = plant.hold
		roots[i + 4] = plant.id
		i += 5
	chunk.grid_records = [_pack_colliders(chunk.colliders), roots, chunk.rooted]


func _build_native_grid() -> void:
	var records := []
	for chunk in _loaded:
		records.append(chunk.grid_records)
	var dyn_cols := PackedFloat32Array()
	dyn_cols.resize(_extra.size() * 5)
	var i := 0
	for col: Collider in _extra.values():
		dyn_cols[i] = col.x
		dyn_cols[i + 1] = col.z
		dyn_cols[i + 2] = col.r
		# A rounded position or radius can even put a collider in another
		# cell. Keep the entire tail in order at double precision in that case.
		if dyn_cols[i] != col.x or dyn_cols[i + 1] != col.z or dyn_cols[i + 2] != col.r:
			records.append([_pack_colliders(_extra.values()), PackedFloat64Array()])
			dyn_cols.clear()
			break
		dyn_cols[i + 3] = float(col.hard)
		dyn_cols[i + 4] = float(col.flat)
		i += 5
	var result: Array = _fast.call("build_collider_grid", records, dyn_cols, _grid_ox, _grid_oz, GRID_SPAN, COLLIDER_CELL)
	if not _valid_grid(result):
		_build_script_grid()
		return
	_col_start = result[0]
	_col_x = result[1]
	_col_z = result[2]
	_col_r = result[3]
	_col_hard = result[4]
	_col_flat = result[5]
	_root_start = result[6]
	_root_x = result[7]
	_root_z = result[8]
	_root_r = result[9]
	_root_hold = result[10]
	_root_obj.assign(result[12])


static func _valid_grid(result: Array) -> bool:
	if result.size() != 13:
		return false
	for base: int in [0, 6]:
		if not result[base] is PackedInt32Array or result[base].size() != GRID_SPAN * GRID_SPAN + 1:
			return false
		var count: int = result[base][-1]
		for i in range(base + 1, 6 if base == 0 else 13):
			if result[i] == null or result[i].size() != count:
				return false
	return true


func _rebuild_collider_grid() -> void:
	_grid_ox = (_center_cx - VIEW_RADIUS_CHUNKS) * 4 - GRID_MARGIN
	_grid_oz = (_center_cz - VIEW_RADIUS_CHUNKS) * 4 - GRID_MARGIN

	if _has_build_collider_grid:
		_build_native_grid()
	else:
		_build_script_grid()
	_grid_dyn_revision = _dyn_revision

	# The squares the car meets flat-sided walls as.
	_flat_any = false
	_pusher = null
	for chunk: ChunkData in _chunks.values():
		if chunk.zone != null and chunk.zone.pushes_out:
			_pusher = chunk.zone
		if not chunk.solid_flat or chunk.solid_cells == 0:
			continue
		if not _flat_any:
			_flat_any = true
			_flat.resize(FLAT_SPAN * FLAT_SPAN)
			_flat.fill(0)
		var per_cell := 8 / chunk.solid_side # flat cells to one wall cell, along a side
		for cell_z in chunk.solid_side:
			for cell_x in chunk.solid_side:
				if (chunk.solid_cells & (1 << (cell_z * chunk.solid_side + cell_x))) == 0:
					continue
				for sub_z in per_cell:
					for sub_x in per_cell:
						var fx := chunk.cx * 8 + cell_x * per_cell + sub_x - _grid_ox * 2
						var fz := chunk.cz * 8 + cell_z * per_cell + sub_z - _grid_oz * 2
						if fx >= 0 and fx < FLAT_SPAN and fz >= 0 and fz < FLAT_SPAN:
							_flat[fz * FLAT_SPAN + fx] = 1


func _build_script_grid() -> void:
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
	for col: Collider in _extra.values():
		_tally_cells(col_fill, col.x, col.z, col.r)
	var col_total := _tallies_to_starts(col_fill, _col_start)
	var root_total := _tallies_to_starts(root_fill, _root_start)

	_col_x.resize(col_total)
	_col_z.resize(col_total)
	_col_r.resize(col_total)
	_col_hard.resize(col_total)
	_col_flat.resize(col_total)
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
			_fill_collider(col, col_fill)
	for col: Collider in _extra.values():
		_fill_collider(col, col_fill)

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


func _fill_collider(col: Collider, fill: PackedInt32Array) -> void:
	var min_x := maxi(int(floor((col.x - col.r) / COLLIDER_CELL)) - _grid_ox, 0)
	var max_x := mini(int(floor((col.x + col.r) / COLLIDER_CELL)) - _grid_ox, GRID_SPAN - 1)
	var min_z := maxi(int(floor((col.z - col.r) / COLLIDER_CELL)) - _grid_oz, 0)
	var max_z := mini(int(floor((col.z + col.r) / COLLIDER_CELL)) - _grid_oz, GRID_SPAN - 1)
	for gz in range(min_z, max_z + 1):
		for gx in range(min_x, max_x + 1):
			var cell := gz * GRID_SPAN + gx
			var k := fill[cell]
			fill[cell] = k + 1
			_col_x[k] = col.x
			_col_z[k] = col.z
			_col_r[k] = col.r
			_col_hard[k] = 1 if col.hard else 0
			_col_flat[k] = 1 if col.flat else 0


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
	var cells := DesertTerrain.CHUNK_CELLS
	var side := cells + 1
	var base_ix := cx * cells
	var base_iz := cz * cells
	# Route already applies the round origin. UV2 has just one style per column.
	var corners := Route.path_coords_grid(float(base_ix) * DesertTerrain.CELL_SIZE, float(base_iz) * DesertTerrain.CELL_SIZE, DesertTerrain.CELL_SIZE, side, PATH_PAINT_REACH)
	var on_path := not corners.is_empty()
	var styles := PackedVector2Array()
	if on_path:
		styles.resize(side)
		for local_x in side:
			styles[local_x] = Route.path_style_at(float(base_ix + local_x) * DesertTerrain.CELL_SIZE)

	# Three numbers of a biome's own at each corner, for the ground shader
	# (CUSTOM0): see ground_field.
	var field := PackedFloat32Array()
	if ground_field.is_valid():
		field = ground_field.call(base_ix, base_iz, side)
	var has_field := field.size() == side * side * 3
	var arrays: Array
	var flags := 0
	if _has_build_ground_arrays:
		if on_path:
			corners.append_array(styles)
		arrays = _fast.call("build_ground_arrays", base_ix, base_iz, side, DesertTerrain.CELL_SIZE, corners, field, has_field)
	var n := cells * cells * 6
	var valid := arrays.size() == Mesh.ARRAY_MAX
	if valid:
		for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if arrays[slot] == null or arrays[slot].size() != n:
				valid = false
				break
	if valid and has_field:
		valid = arrays[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array and arrays[Mesh.ARRAY_CUSTOM0].size() == n * 4
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if not valid:
		arrays = _script_ground_arrays(base_ix, base_iz, side, corners, styles, field, has_field)
		if has_field:
			flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var ground_mesh := ArrayMesh.new()
	ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var ground := MeshInstance3D.new()
	ground.name = "Ground_%d_%d" % [cx, cz]
	ground.mesh = ground_mesh
	ground.material_override = _ground_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ground


func _script_ground_arrays(
	base_ix: int, base_iz: int, side: int, corners: PackedVector2Array,
	styles: PackedVector2Array, field: PackedFloat32Array, has_field: bool,
) -> Array:
	var cells := side - 1
	var on_path := not corners.is_empty()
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

	# Where the path crosses the chunk, each corner carries where it lies on
	# it (UV: metres to the right of the centre line, metres along) and how
	# the path is made there (UV2: half width, paved), for the ground shader.
	var path_at := PackedVector2Array()
	var path_style := PackedVector2Array()
	path_at.resize(vertex_count)
	path_style.resize(vertex_count)
	if not on_path:
		path_at.fill(Vector2(Route.FAR_FROM_PATH, 0.0))
		path_style.fill(Vector2(1.0, 0.0))

	var custom := PackedFloat32Array()
	if has_field:
		custom.resize(vertex_count * 3)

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
			if on_path:
				var corner := row + local_x
				path_at[v] = corners[corner]
				path_at[v + 1] = corners[corner + side + 1]
				path_at[v + 2] = corners[corner + 1]
				path_at[v + 3] = corners[corner]
				path_at[v + 4] = corners[corner + side]
				path_at[v + 5] = corners[corner + side + 1]
				path_style[v] = styles[local_x]
				path_style[v + 1] = styles[local_x + 1]
				path_style[v + 2] = styles[local_x + 1]
				path_style[v + 3] = styles[local_x]
				path_style[v + 4] = styles[local_x]
				path_style[v + 5] = styles[local_x + 1]
			if has_field:
				var c00 := (row + local_x) * 3
				var c10 := c00 + 3
				var c01 := c00 + side * 3
				var c11 := c01 + 3
				var o := v * 3
				for n in 3:
					custom[o + n] = field[c00 + n]
					custom[o + 3 + n] = field[c11 + n]
					custom[o + 6 + n] = field[c10 + n]
					custom[o + 9 + n] = field[c00 + n]
					custom[o + 12 + n] = field[c01 + n]
					custom[o + 15 + n] = field[c11 + n]
			v += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = path_at
	arrays[Mesh.ARRAY_TEX_UV2] = path_style
	if has_field:
		arrays[Mesh.ARRAY_CUSTOM0] = custom
	return arrays
