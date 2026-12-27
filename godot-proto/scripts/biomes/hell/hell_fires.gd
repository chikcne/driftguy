class_name HellFires
extends BiomeHazard

# Fire lying on Hell's ground: a cinder bike's wreck, a Backfire's nitro
# trail, a torch bike's molotov, pitch, slag, a Forerunner's burning tyres.
# It costs the car health while it stands in it, sets raiders alight, and
# lights any Pall it touches. The framework's own ground_fire() keeps 24;
# a pack of Backfires lays more than that by itself.

const MOST := 80
const IGNITE_EVERY := 0.4
const LIGHT_EVERY := 0.12
const PUFFS_PER_SQUARE_METRE := 0.12 # a second
const TONGUES := 3
const FIRE_STRIDE := 7 # x, z, radius, life, light timer, ignite timer, fractional puffs
const EXPIRED := 1
const LIGHT := 2
const IGNITE := 4
const TOUCHING := 8

var lights: HellLights
var pall: Pall
var _fires: Array[Fire] = []
var _timers := PackedFloat64Array()
var _fast := FastWorld.new()
var _can_step := _fast.has_method(&"step_ground_fires")
var _tongues: SimMath.InstanceBatch


class Fire:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var radius := 2.0
	var damage := 0.0 # to the car, a second, before the clock
	var tag := "fire"
	var seed_at := 0.0
	var flat := false # does not grow with the clock
	var y := 0.0
	var lies := Transform3D.IDENTITY # how its light lies on the ground


func add(x: float, z: float, radius: float, seconds: float, damage: float, tag: String = "fire", flat: bool = false) -> void:
	if _fires.size() >= MOST:
		_fires.pop_front()
		_timers = _timers.slice(FIRE_STRIDE)
	var fire := Fire.new()
	fire.x = x
	fire.z = z
	fire.radius = radius
	fire.damage = damage
	fire.tag = tag
	fire.flat = flat
	fire.seed_at = randf() * 9.0
	fire.y = DesertTerrain.ground_height(x, z)
	fire.lies = HellLights.lie(x, z, radius * 1.45)
	_fires.append(fire)
	_timers.append_array(PackedFloat64Array([x, z, radius, seconds, 0.0, 0.0, 0.0]))


# Whether anything burns within `pad` of a point; `tag` narrows it to one kind.
func at(x: float, z: float, pad: float = 0.0, tag: String = "") -> bool:
	for fire in _fires:
		var reach := fire.radius + pad
		if absf(fire.x - x) < reach and absf(fire.z - z) < reach and (tag.is_empty() or fire.tag == tag):
			if (fire.x - x) * (fire.x - x) + (fire.z - z) * (fire.z - z) < reach * reach:
				return true
	return false


func clear() -> void:
	_fires.clear()
	_timers.clear()


func build(_ctx: BiomeContext) -> void:
	var kit := ModelKit.new()
	# All of a fire's tongues in one mesh, for one of radius 2.
	for n in TONGUES:
		var a := TAU * float(n) / float(TONGUES)
		var at := Vector3(sin(a), 0.0, cos(a)) * (0.85 + 0.2 * float(n))
		var tall := 1.0 - 0.14 * float(n)
		kit.cylinder(0.0, 0.8 * tall, 1.5 * tall, 5, at + Vector3(0.0, 0.75 * tall, 0.0), Color(1.0, 0.36, 0.06), Vector3(0.1, 0.0, 0.08 * float(n - 1)))
		kit.cylinder(0.0, 0.45 * tall, 0.95 * tall, 5, at * 0.8 + Vector3(0.0, 0.5 * tall, 0.0), Color(1.0, 0.8, 0.3))
	_tongues = add_batch(kit.build(), MOST, true)


func enter(_ctx: BiomeContext) -> void:
	clear()


func exit(_ctx: BiomeContext) -> void:
	clear()


# Emit sparse triples (original index, actions, smoke count). All effects
# still run newest first, including the tie break for damage to the car.
func _step(dt: float, ctx: BiomeContext) -> PackedInt32Array:
	if _can_step:
		var result: Array = _fast.call(&"step_ground_fires", _timers, dt, LIGHT_EVERY, IGNITE_EVERY,
			PUFFS_PER_SQUARE_METRE * PI, ctx.car.x, ctx.car.z, SimMath.view_active, SimMath.view_cx,
			SimMath.view_cz, SimMath.view_ux, SimMath.view_uz, SimMath.view_half_u, SimMath.view_half_v)
		_timers = result[0]
		return result[1]
	var events := PackedInt32Array()
	var kept := 0
	for i in _fires.size():
		var fire := _fires[i]
		var row := i * FIRE_STRIDE
		var flags := 0
		var puffs := 0
		_timers[row + 3] -= dt
		if _timers[row + 3] <= 0.0:
			flags = EXPIRED
		else:
			_timers[row + 4] -= dt
			if _timers[row + 4] <= 0.0:
				_timers[row + 4] = LIGHT_EVERY
				flags |= LIGHT
			_timers[row + 5] -= dt
			if _timers[row + 5] <= 0.0:
				_timers[row + 5] = IGNITE_EVERY
				flags |= IGNITE
			if ctx.distance_to_car(fire.x, fire.z) < fire.radius + 0.6:
				flags |= TOUCHING
			if SimMath.in_view(fire.x, fire.z, fire.radius + 3.0):
				_timers[row + 6] += PUFFS_PER_SQUARE_METRE * PI * fire.radius * fire.radius * dt
				puffs = int(_timers[row + 6])
				_timers[row + 6] -= puffs
			if kept != i:
				for j in FIRE_STRIDE:
					_timers[kept * FIRE_STRIDE + j] = _timers[row + j]
			kept += 1
		if flags or puffs:
			events.append(i)
			events.append(flags)
			events.append(puffs)
	_timers.resize(kept * FIRE_STRIDE)
	return events


func update(dt: float, ctx: BiomeContext) -> void:
	if _fires.is_empty():
		return
	var events := _step(dt, ctx)
	var worst: Fire = null
	for j in range(events.size() - 3, -1, -3):
		var i := events[j]
		var flags := events[j + 1]
		if flags & EXPIRED:
			_fires.remove_at(i)
			continue
		var fire := _fires[i]
		if flags & LIGHT:
			pall.light_at(fire.x, fire.z, fire.radius)
		if flags & IGNITE:
			ctx.enemies.ignite_area(fire.x, fire.z, fire.radius, 1.2)
		if flags & TOUCHING and fire.damage > 0.0:
			if worst == null or fire.damage > worst.damage:
				worst = fire
		for _n in events[j + 2]:
			var a := randf() * TAU
			var r := sqrt(randf()) * fire.radius
			ctx.smoke.emit(
				SmokeSystem.PUFF_FIRE if randf() < 0.7 else SmokeSystem.PUFF_SOOT,
				fire.x + sin(a) * r, fire.y + 0.3, fire.z + cos(a) * r,
				SimMath.rand_signed(0.8), randf_range(0.8, 2.4), SimMath.rand_signed(0.8),
				randf_range(0.5, 0.85), 1.3, randf_range(0.4, 0.7), 0.85, 2.0,
			)
	if worst != null:
		ctx.burn_car(worst.damage * dt, worst.tag, worst.flat)


func draw(time_s: float, _ctx: BiomeContext) -> void:
	for i in _fires.size():
		var fire := _fires[i]
		if not SimMath.in_view(fire.x, fire.z, fire.radius + 2.0):
			continue
		var share := SimMath.saturate(_timers[i * FIRE_STRIDE + 3] / 0.5)
		var flicker := 0.8 + 0.2 * sin(time_s * 17.0 + fire.seed_at * 5.0)
		lights.pool_on(fire.lies, Color(1.0, 0.36, 0.06) * (0.85 * flicker * share))
		var wide := fire.radius * 0.5
		var tall := share * (0.75 + 0.45 * absf(sin(time_s * 11.0 + fire.seed_at))) * clampf(wide, 0.7, 1.6)
		_tongues.push(fire.x, fire.y, fire.z, time_s * 1.6 + fire.seed_at, 0.09 * sin(time_s * 9.0 + fire.seed_at), 0.0, wide, tall, wide)
