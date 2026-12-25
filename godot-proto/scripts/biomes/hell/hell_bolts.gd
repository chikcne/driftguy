class_name HellBolts
extends BiomeHazard

# What Hell's bosses throw: tracers that fly level, and slugs that come down
# on a ringed spot. The Prime Mover's crew and stacks and the Forerunners'
# guns share them.

const MOST := 160
const FALL_FROM := 46.0
const FALL_SECONDS := 0.55
const HIT := 1.5

var hits := 0
var _shots: Array[Shot] = []
var _drops: Array[Drop] = []
var _tracers: SimMath.InstanceBatch
var _slugs: SimMath.InstanceBatch
var lights: HellLights


class Shot:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var vx := 0.0
	var vz := 0.0
	var life := 1.0
	var damage := 5.0
	var tag := "shot"
	var flat := false
	var color := Color(1.0, 0.7, 0.3)


class Drop:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var radius := 6.0
	var left := 1.0
	var warn := 1.0
	var land := Callable() # (x, z)


func shoot(x: float, z: float, heading: float, speed: float, life: float, damage: float, tag: String, flat: bool = false, color: Color = Color(1.0, 0.7, 0.3)) -> void:
	if _shots.size() >= MOST:
		_shots.pop_front()
	var shot := Shot.new()
	shot.x = x
	shot.z = z
	shot.vx = sin(heading) * speed
	shot.vz = cos(heading) * speed
	shot.life = life
	shot.damage = damage
	shot.tag = tag
	shot.flat = flat
	shot.color = color
	_shots.append(shot)


# Something comes down at a point in `warn` seconds: a ring of its size shows
# until it does, and then `land` is called.
func drop(x: float, z: float, radius: float, warn: float, land: Callable) -> void:
	var it := Drop.new()
	it.x = x
	it.z = z
	it.radius = radius
	it.left = warn
	it.warn = warn
	it.land = land
	_drops.append(it)


func clear() -> void:
	_shots.clear()
	_drops.clear()


func build(_ctx: BiomeContext) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.24, 0.24, 1.5), Vector3.ZERO, Color.WHITE)
	_tracers = add_batch(kit.build(), MOST, true, true)
	kit = ModelKit.new()
	kit.blob(1.1, Vector3.ZERO, Color(1.0, 0.5, 0.12), Vector3(0.8, 1.6, 0.8), 0.2, 9)
	_slugs = add_batch(kit.build(), 24, true)


func enter(_ctx: BiomeContext) -> void:
	clear()
	hits = 0


func exit(_ctx: BiomeContext) -> void:
	clear()


func update(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	for i in range(_shots.size() - 1, -1, -1):
		var shot := _shots[i]
		shot.life -= dt
		# The nearest the car comes to this frame's stretch of its flight.
		var rx := car.x - shot.x
		var rz := car.z - shot.z
		var stretch := maxf(0.0001, (shot.vx * shot.vx + shot.vz * shot.vz) * dt)
		var t := clampf((rx * shot.vx + rz * shot.vz) / stretch, 0.0, 1.0)
		var nx := rx - shot.vx * dt * t
		var nz := rz - shot.vz * dt * t
		shot.x += shot.vx * dt
		shot.z += shot.vz * dt
		if nx * nx + nz * nz < HIT * HIT:
			hits += 1
			ctx.hurt_car(shot.damage, shot.tag, car.x, car.z, shot.flat)
			_shots.remove_at(i)
		elif shot.life <= 0.0:
			_shots.remove_at(i)
	for i in range(_drops.size() - 1, -1, -1):
		var it := _drops[i]
		it.left -= dt
		if it.left <= 0.0:
			_drops.remove_at(i)
			it.land.call(it.x, it.z)


func draw(_time_s: float, ctx: BiomeContext) -> void:
	for shot in _shots:
		if SimMath.in_view(shot.x, shot.z, 2.0):
			_tracers.push(shot.x, ctx.ground(shot.x, shot.z) + 1.1, shot.z, atan2(shot.vx, shot.vz))
			_tracers.tint(shot.color)
	for it in _drops:
		if not SimMath.in_view(it.x, it.z, it.radius * 2.0):
			continue
		ctx.mark(it.x, it.z, it.radius, it.left / it.warn, Color(1.0, 0.3, 0.08))
		if it.left < FALL_SECONDS:
			var y := ctx.ground(it.x, it.z) + FALL_FROM * it.left / FALL_SECONDS
			_slugs.push(it.x, y, it.z)
			lights.glow(it.x, y, it.z, Color(1.0, 0.5, 0.15), 5.0)
