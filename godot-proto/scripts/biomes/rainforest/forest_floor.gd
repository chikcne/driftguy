class_name RainforestFloor
extends BiomeHazard

# What lies and flies on the forest floor: the leaves and the flattened stub
# a shredded bush leaves behind, latex pots in the air and the pools they
# burst into, and felled trunks. The biome, its raiders, the Rootwalkers and
# the Banyan all put things down through this one object.

const ForestProps := preload("res://scripts/biomes/rainforest/forest_props.gd")

const MAX_STUBS := 180
const MAX_LEAVES := 144
const LEAVES_PER_BURST := 6
const MAX_POTS := 12
const MAX_POOLS := 16
const MAX_LOGS := 6
const LEAF_GRAVITY := 16.0
const POT_GRAVITY := 22.0
const LOG_CRUSH := 110.0
const LATEX_ENGINE := 0.5
const LATEX_TOP_SPEED := 0.6
const LATEX := Color(0.93, 0.92, 0.82, 0.55)
const SAP := Color(1.0, 0.62, 0.12, 0.55)


class Leaf:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vy := 0.0
	var vz := 0.0
	var spin := 0.0
	var left := 0.0


class Pot:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vy := 0.0
	var vz := 0.0
	var left := 0.0
	var flight := 0.0
	var radius := 0.0
	var seconds := 0.0
	var damage := 0.0
	var per_second := 0.0
	var sap := false


class Pool:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var radius := 0.0
	var left := 0.0
	var per_second := 0.0
	var sap := false


class Felled:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var yaw := 0.0
	var length := 0.0
	var girth := 0.0
	var left := INF # seconds until it is cleared away
	var colliders := PackedInt32Array()


var _stubs := PackedVector3Array() # (x, z, scale), the oldest overwritten
var _stub_next := 0
var _leaves: Array[Leaf] = []
var _pots: Array[Pot] = []
var _pools: Array[Pool] = []
var _logs: Array[Felled] = []
var _stub_batch: SimMath.InstanceBatch
var _leaf_batch: SimMath.InstanceBatch
var _pot_batch: SimMath.InstanceBatch
var _sap_batch: SimMath.InstanceBatch
var _log_batch: SimMath.InstanceBatch
var _world: World
var in_latex := false # the car is in a pool this frame


func build(_ctx: BiomeContext) -> void:
	var stub := ModelKit.new().cylinder(1.7, 2.1, 0.2, 7, Vector3(0.0, 0.1, 0.0), ForestProps.LEAF_DEEP.darkened(0.25)).build()
	var leaf := ModelKit.new().box(Vector3(0.42, 0.04, 0.26), Vector3.ZERO, ForestProps.BUSH_LIGHT).build()
	var pot := ModelKit.new().blob(0.34, Vector3.ZERO, Color(0.95, 0.94, 0.86), Vector3.ONE, 0.2, 3, 0).build()
	var fig := ModelKit.new().blob(0.42, Vector3.ZERO, Color(1.0, 0.3, 0.14), Vector3.ONE, 0.2, 7, 0).build()
	_stub_batch = add_batch(stub, MAX_STUBS)
	_stub_batch.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leaf_batch = add_batch(leaf, MAX_LEAVES)
	_leaf_batch.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pot_batch = add_batch(pot, MAX_POTS, true)
	_sap_batch = add_batch(fig, MAX_POTS, true)
	_log_batch = add_batch(ForestProps.fallen_log(1.0, 1.0), MAX_LOGS)


func enter(ctx: BiomeContext) -> void:
	_world = ctx.world
	_clear()


func exit(_ctx: BiomeContext) -> void:
	_clear()


func _clear() -> void:
	_stubs.clear()
	_stub_next = 0
	_leaves.clear()
	_pots.clear()
	_pools.clear()
	for felled in _logs:
		_drop_colliders(felled)
	_logs.clear()
	in_latex = false


# --- shredded brush ---

# A bush has just been shredded at (x, z): leaves fly and a stub is left, so
# the lane the car cut stays readable.
func shred(x: float, z: float, vx: float, vz: float) -> void:
	var stub := Vector3(x, z, randf_range(0.8, 1.25))
	if _stubs.size() < MAX_STUBS:
		_stubs.append(stub)
	else:
		_stubs[_stub_next] = stub
		_stub_next = (_stub_next + 1) % MAX_STUBS
	var y := DesertTerrain.ground_height(x, z) + 0.7
	for _i in LEAVES_PER_BURST:
		if _leaves.size() >= MAX_LEAVES:
			break
		var leaf := Leaf.new()
		leaf.x = x + SimMath.rand_signed(0.7)
		leaf.y = y + randf_range(0.0, 0.6)
		leaf.z = z + SimMath.rand_signed(0.7)
		leaf.vx = vx * 0.35 + SimMath.rand_signed(4.5)
		leaf.vy = randf_range(3.5, 7.5)
		leaf.vz = vz * 0.35 + SimMath.rand_signed(4.5)
		leaf.spin = randf() * TAU
		leaf.left = randf_range(0.6, 1.0)
		_leaves.append(leaf)


# --- pots and pools ---

# Lobs a pot from (x, y, z) to land at (to_x, to_z) after `flight` seconds,
# where it bursts into a pool `radius` across lasting `seconds`. A car it
# lands on takes `damage`; a pool of sap also costs `per_second` to stand in.
# Both kinds of pool gum the car's engine.
func lob(x: float, y: float, z: float, to_x: float, to_z: float, flight: float, radius: float, seconds: float, damage: float, per_second: float = 0.0, sap: bool = false) -> void:
	if _pots.size() >= MAX_POTS:
		return
	var pot := Pot.new()
	pot.x = x
	pot.y = y
	pot.z = z
	pot.vx = (to_x - x) / flight
	pot.vz = (to_z - z) / flight
	pot.vy = (DesertTerrain.ground_height(to_x, to_z) - y) / flight + 0.5 * POT_GRAVITY * flight
	pot.left = flight
	pot.flight = flight
	pot.radius = radius
	pot.seconds = seconds
	pot.damage = damage
	pot.per_second = per_second
	pot.sap = sap
	_pots.append(pot)


func add_pool(x: float, z: float, radius: float, seconds: float, per_second: float, sap: bool) -> void:
	if _pools.size() >= MAX_POOLS:
		_pools.pop_front()
	var pool := Pool.new()
	pool.x = x
	pool.z = z
	pool.radius = radius
	pool.left = seconds
	pool.per_second = per_second
	pool.sap = sap
	_pools.append(pool)


# --- felled trunks ---

# Lays a trunk down with its middle at (x, z), lying along `yaw`. It is a row
# of hard colliders until it is the oldest of more than MAX_LOGS or its
# `seconds` are up, and it crushes any raider it lands on.
func fell(x: float, z: float, yaw: float, length: float, girth: float, ctx: BiomeContext, crush: bool = true, seconds: float = INF) -> void:
	if _logs.size() >= MAX_LOGS:
		# The oldest goes, one that will not last first.
		var oldest := 0
		for i in _logs.size():
			if _logs[i].left < INF:
				oldest = i
				break
		_drop_colliders(_logs[oldest])
		_logs.remove_at(oldest)
	var felled := Felled.new()
	felled.left = seconds
	felled.x = x
	felled.z = z
	felled.yaw = yaw
	felled.length = length
	felled.girth = girth
	var radius := maxf(0.6, girth * 0.55)
	var count := maxi(3, int(ceil(length / (radius * 3.4))))
	for i in count:
		var along := (float(i) / float(count - 1) - 0.5) * (length - radius * 2.0)
		var cx := x + sin(yaw) * along
		var cz := z + cos(yaw) * along
		if ctx.distance_to_car(cx, cz) > radius + 2.2:
			felled.colliders.append(ctx.world.add_collider(cx, cz, radius, true))
		if crush:
			ctx.hurt_enemies(cx, cz, radius + 1.2, LOG_CRUSH)
	_logs.append(felled)
	ctx.dust(x, z, length * 0.3, 8, 2.0)
	ctx.shake(0.25 * ctx.loudness(x, z))


func _drop_colliders(felled: Felled) -> void:
	if _world == null:
		return
	for id in felled.colliders:
		_world.remove_collider(id)
	felled.colliders.clear()


# --- every frame ---

func update(dt: float, ctx: BiomeContext) -> void:
	for i in range(_leaves.size() - 1, -1, -1):
		var leaf := _leaves[i]
		leaf.left -= dt
		if leaf.left <= 0.0:
			_leaves[i] = _leaves[_leaves.size() - 1]
			_leaves.pop_back()
			continue
		leaf.vy -= LEAF_GRAVITY * dt
		leaf.x += leaf.vx * dt
		leaf.y += leaf.vy * dt
		leaf.z += leaf.vz * dt
		leaf.spin += 9.0 * dt

	for i in range(_pots.size() - 1, -1, -1):
		var pot := _pots[i]
		pot.left -= dt
		pot.vy -= POT_GRAVITY * dt
		pot.x += pot.vx * dt
		pot.y += pot.vy * dt
		pot.z += pot.vz * dt
		if pot.left <= 0.0:
			_pots.remove_at(i)
			add_pool(pot.x, pot.z, pot.radius, pot.seconds, pot.per_second, pot.sap)
			ctx.dust(pot.x, pot.z, pot.radius * 0.5, 4, 2.0)
			if ctx.distance_to_car(pot.x, pot.z) < pot.radius + 0.8:
				ctx.hurt_car(pot.damage, "sap" if pot.sap else "latex", pot.x, pot.z)

	in_latex = false
	for i in range(_pools.size() - 1, -1, -1):
		var pool := _pools[i]
		pool.left -= dt
		if pool.left <= 0.0:
			_pools.remove_at(i)
			continue
		if ctx.distance_to_car(pool.x, pool.z) < pool.radius + 0.6:
			in_latex = true
			if pool.per_second > 0.0:
				ctx.burn_car(pool.per_second * dt, "sap")
	if in_latex:
		ctx.car_mods.scale_engine(LATEX_ENGINE)
		ctx.car_mods.scale_top_speed(LATEX_TOP_SPEED)

	# A trunk far behind the car is no use to anyone: free its colliders.
	for i in range(_logs.size() - 1, -1, -1):
		_logs[i].left -= dt
		if _logs[i].left <= 0.0 or ctx.distance_to_car(_logs[i].x, _logs[i].z) > 260.0:
			_drop_colliders(_logs[i])
			_logs.remove_at(i)


func draw(_time_s: float, ctx: BiomeContext) -> void:
	for stub in _stubs:
		if ctx.in_view(stub.x, stub.y, 3.0):
			_stub_batch.push(stub.x, DesertTerrain.ground_height(stub.x, stub.y), stub.y, stub.x * 1.7, 0.0, 0.0, stub.z, 1.0, stub.z)
	for leaf in _leaves:
		_leaf_batch.push(leaf.x, leaf.y, leaf.z, leaf.spin, leaf.spin * 0.7, leaf.spin * 1.3)
	for pot in _pots:
		(_sap_batch if pot.sap else _pot_batch).push(pot.x, pot.y, pot.z, pot.left * 7.0, pot.left * 5.0)
		ctx.mark(pot.x + pot.vx * pot.left, pot.z + pot.vz * pot.left, pot.radius, pot.left / maxf(0.1, pot.flight), SAP if pot.sap else LATEX)
	for pool in _pools:
		var color := SAP if pool.sap else LATEX
		color.a *= clampf(pool.left / 0.8, 0.0, 1.0)
		ctx.mark_patch(pool.x, pool.z, pool.radius, color)
	for felled in _logs:
		var sunk := 1.0 - clampf(felled.left / 1.5, 0.0, 1.0)
		_log_batch.push(felled.x, DesertTerrain.ground_height(felled.x, felled.z) - sunk * felled.girth, felled.z, felled.yaw, 0.0, 0.0, felled.girth, felled.girth, felled.length)
