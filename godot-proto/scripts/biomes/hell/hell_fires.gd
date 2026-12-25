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

var lights: HellLights
var pall: Pall
var _fires: Array[Fire] = []
var _tongues: SimMath.InstanceBatch


class Fire:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var radius := 2.0
	var life := 0.0
	var damage := 0.0 # to the car, a second, before the clock
	var tag := "fire"
	var ignite := 0.0
	var light := 0.0
	var puffs := 0.0
	var seed_at := 0.0
	var flat := false # does not grow with the clock
	var y := 0.0
	var lies := Transform3D.IDENTITY # how its light lies on the ground


func add(x: float, z: float, radius: float, seconds: float, damage: float, tag: String = "fire", flat: bool = false) -> void:
	if _fires.size() >= MOST:
		_fires.pop_front()
	var fire := Fire.new()
	fire.x = x
	fire.z = z
	fire.radius = radius
	fire.life = seconds
	fire.damage = damage
	fire.tag = tag
	fire.flat = flat
	fire.seed_at = randf() * 9.0
	fire.y = DesertTerrain.ground_height(x, z)
	fire.lies = HellLights.lie(x, z, radius * 1.45)
	_fires.append(fire)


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
	_fires.clear()


func exit(_ctx: BiomeContext) -> void:
	_fires.clear()


func update(dt: float, ctx: BiomeContext) -> void:
	var worst: Fire = null
	for i in range(_fires.size() - 1, -1, -1):
		var fire := _fires[i]
		fire.life -= dt
		if fire.life <= 0.0:
			_fires.remove_at(i)
			continue
		fire.light -= dt
		if fire.light <= 0.0:
			fire.light = LIGHT_EVERY
			pall.light_at(fire.x, fire.z, fire.radius)
		fire.ignite -= dt
		if fire.ignite <= 0.0:
			fire.ignite = IGNITE_EVERY
			ctx.enemies.ignite_area(fire.x, fire.z, fire.radius, 1.2)
		if fire.damage > 0.0 and ctx.distance_to_car(fire.x, fire.z) < fire.radius + 0.6:
			if worst == null or fire.damage > worst.damage:
				worst = fire
		if SimMath.in_view(fire.x, fire.z, fire.radius + 3.0):
			fire.puffs += PUFFS_PER_SQUARE_METRE * PI * fire.radius * fire.radius * dt
			while fire.puffs >= 1.0:
				fire.puffs -= 1.0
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
	for fire in _fires:
		if not SimMath.in_view(fire.x, fire.z, fire.radius + 2.0):
			continue
		var share := SimMath.saturate(fire.life / 0.5)
		var flicker := 0.8 + 0.2 * sin(time_s * 17.0 + fire.seed_at * 5.0)
		lights.pool_on(fire.lies, Color(1.0, 0.36, 0.06) * (0.85 * flicker * share))
		var wide := fire.radius * 0.5
		var tall := share * (0.75 + 0.45 * absf(sin(time_s * 11.0 + fire.seed_at))) * clampf(wide, 0.7, 1.6)
		_tongues.push(fire.x, fire.y, fire.z, time_s * 1.6 + fire.seed_at, 0.09 * sin(time_s * 9.0 + fire.seed_at), 0.0, wide, tall, wide)
