class_name Effects
extends Node3D

# Direct port of src/effects.ts BlastPool and ShockRings.
# Batched into 2 MultiMeshInstance3Ds (up to 34 fewer draw calls under heavy blasts)
# with identical geometry, scale, alpha, and color curves.

const BLAST_POOL := 24
const BLAST_SECONDS := 0.38
const BLAST_HOT := Color(1.0, 0.9, 0.6)
const BLAST_COOL := Color(1.0, 0.35, 0.12)

const RING_POOL := 12
const RING_SECONDS := 0.5
const RING_LIFT := 0.7


class Blast:
	extends RefCounted
	var x: float = 0.0
	var y: float = 0.0
	var z: float = 0.0
	var age: float = 0.0
	var radius: float = 1.0
	var active: bool = false


class Ring:
	extends RefCounted
	var x: float = 0.0
	var y: float = 0.0
	var z: float = 0.0
	var age: float = 0.0
	var radius: float = 1.0
	var active: bool = false


var _blasts: Array[Blast] = []
var _blast_cursor := 0
var _rings: Array[Ring] = []
var _ring_cursor := 0
var _blast_batch: SimMath.InstanceBatch
var _ring_batch: SimMath.InstanceBatch
var _prewarm_active := false
var _prewarm_pos := Vector3.ZERO


func setup() -> void:
	var blast_mesh := ModelKit.new().blob(1.0, Vector3.ZERO, Color.WHITE, Vector3.ONE, 0.0, 1, 2).build()
	var blast_mat := StandardMaterial3D.new()
	blast_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blast_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blast_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	blast_mat.vertex_color_use_as_albedo = true
	blast_mat.vertex_color_is_srgb = true
	blast_mat.albedo_color = Color.WHITE
	blast_mat.no_depth_test = false
	blast_mat.render_priority = 20
	_blast_batch = SimMath.InstanceBatch.new(self, blast_mesh, blast_mat, BLAST_POOL, true, false, "Blasts")

	for _i in BLAST_POOL:
		_blasts.append(Blast.new())

	var torus := TorusMesh.new()
	torus.inner_radius = 0.91
	torus.outer_radius = 1.09
	torus.rings = 36
	torus.ring_segments = 12
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mat.vertex_color_use_as_albedo = true
	ring_mat.vertex_color_is_srgb = true
	ring_mat.albedo_color = Color.WHITE
	ring_mat.render_priority = 19
	_ring_batch = SimMath.InstanceBatch.new(self, torus, ring_mat, RING_POOL, true, false, "ShockRings")

	for _i in RING_POOL:
		_rings.append(Ring.new())


func clear() -> void:
	for b in _blasts:
		b.active = false
	for r in _rings:
		r.active = false
	_blast_batch.begin()
	_blast_batch.commit()
	_ring_batch.begin()
	_ring_batch.commit()


func prewarm(sim_x: float, y: float, sim_z: float) -> void:
	_prewarm_active = true
	_prewarm_pos = Vector3(sim_x, y, sim_z)
	_blast_batch.begin()
	_blast_batch.push(sim_x, y, sim_z, 0.0, 0.0, 0.0, 0.01, 0.01, 0.01)
	_blast_batch.tint(Color(1.0, 0.62, 0.22, 0.0))
	_blast_batch.commit()
	_ring_batch.begin()
	_ring_batch.push(sim_x, y, sim_z, 0.0, 0.0, 0.0, 0.01, 0.01, 0.01)
	_ring_batch.tint(Color(1.0, 0.82, 0.5, 0.0))
	_ring_batch.commit()


func end_prewarm() -> void:
	_prewarm_active = false
	update_effects(0.0)


func spawn_blast(sim_x: float, y: float, sim_z: float, radius: float) -> void:
	var b := _blasts[_blast_cursor]
	_blast_cursor = (_blast_cursor + 1) % BLAST_POOL
	b.x = sim_x
	b.y = y
	b.z = sim_z
	b.age = 0.0
	b.radius = radius
	b.active = true


func spawn_ring(sim_x: float, sim_z: float, radius: float) -> void:
	var r := _rings[_ring_cursor]
	_ring_cursor = (_ring_cursor + 1) % RING_POOL
	r.x = sim_x
	r.y = DesertTerrain.ground_height(sim_x, sim_z) + RING_LIFT
	r.z = sim_z
	r.age = 0.0
	r.radius = radius
	r.active = true


func update_effects(dt: float) -> void:
	_blast_batch.begin()
	for b in _blasts:
		if not b.active:
			continue
		b.age += dt
		var t := b.age / BLAST_SECONDS
		if t >= 1.0:
			b.active = false
			continue
		var eased := 1.0 - (1.0 - t) * (1.0 - t)
		var sc := b.radius * (0.25 + 0.75 * eased)
		var col := BLAST_HOT.lerp(BLAST_COOL, t)
		col.a = 0.85 * (1.0 - t)
		_blast_batch.push(b.x, b.y, b.z, 0.0, 0.0, 0.0, sc, sc, sc)
		_blast_batch.tint(col)
	if _prewarm_active and _blast_batch.count == 0:
		_blast_batch.push(_prewarm_pos.x, _prewarm_pos.y, _prewarm_pos.z, 0.0, 0.0, 0.0, 0.01, 0.01, 0.01)
		_blast_batch.tint(Color(1.0, 0.62, 0.22, 0.0))
	_blast_batch.commit()

	_ring_batch.begin()
	for r in _rings:
		if not r.active:
			continue
		r.age += dt
		var t := r.age / RING_SECONDS
		if t >= 1.0:
			r.active = false
			continue
		var eased := 1.0 - (1.0 - t) * (1.0 - t) * (1.0 - t)
		var reach := r.radius * (0.15 + 0.85 * eased)
		var col := BLAST_HOT.lerp(BLAST_COOL, t)
		col.a = 0.8 * (1.0 - t) * (1.0 - t)
		_ring_batch.push(r.x, r.y, r.z, 0.0, 0.0, 0.0, reach, 1.0 + 5.0 * (1.0 - t), reach)
		_ring_batch.tint(col)
	if _prewarm_active and _ring_batch.count == 0:
		_ring_batch.push(_prewarm_pos.x, _prewarm_pos.y, _prewarm_pos.z, 0.0, 0.0, 0.0, 0.01, 0.01, 0.01)
		_ring_batch.tint(Color(1.0, 0.82, 0.5, 0.0))
	_ring_batch.commit()
