class_name LadleTrain
extends BiomeHazard

# What makes the War Train the Ladle Train in the Magma: its tank cars carry
# open slag. Brief: design/biomes/magma.md, section 7. The train itself is
# TrainSystem's; this watches its tank cars and adds to them.
#
#   carrying --its weak band breaks--> tipping (a ring, TIP_WARN) --> a slag flood on the car's side; the ladle is empty
#   carrying --Frost smoke on it--> chilled: its throwers have nothing to throw for CHILL_SECONDS
#
# Its throwers' pots come to BiomeMagma.on_petrol, its shells to on_shell.

const TIP_WARN := 1.0
const FLOOD_RADIUS := 10.0
const FLOOD_SECONDS := 8.0
const FLOOD_OUT := 9.0 # metres from the rails to the middle of the flood
const CHILL_SECONDS := 6.0
const CHILL_AT := 0.3 # density of Frost smoke
const LOOK_EVERY := 0.2

var tips := 0
var chills := 0

var _full := {} # ladle cars that still carry: {TrainCar: true}
var _tipping: Array[Vector3] = [] # (x, z, seconds left)
var _chill := {} # {TrainCar: seconds left}
var _wait := 0.0
var _sample := SmokeSystem.SmokeSample.new()
var _slag: SimMath.InstanceBatch


func build(_ctx: BiomeContext) -> void:
	var kit := ModelKit.new()
	kit.blob(1.0, Vector3.ZERO, Color.WHITE, Vector3(1.0, 0.5, 1.0), 0.14, 23, 1)
	_slag = add_batch(kit.build(), 24, true, true)


func enter(_ctx: BiomeContext) -> void:
	_full.clear()
	_tipping.clear()
	_chill.clear()


func update(dt: float, ctx: BiomeContext) -> void:
	for i in range(_tipping.size() - 1, -1, -1):
		var tip := _tipping[i]
		tip.z -= dt
		_tipping[i] = tip
		if tip.z <= 0.0:
			_tipping.remove_at(i)
			_pour(tip.x, tip.y, ctx)
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = LOOK_EVERY
	var still := {}
	for train: TrainSystem.Train in ctx.main._train.trains:
		for c in train.cars:
			if c.kind != "tanker":
				continue
			if c.alive:
				still[c] = true
				_frost(c, ctx)
			elif _full.has(c):
				_tip(c, ctx)
	_full = still
	for c: TrainSystem.TrainCar in _chill.keys():
		_chill[c] -= LOOK_EVERY
		if _chill[c] <= 0.0 or not c.alive:
			_chill.erase(c)


func _tip(c: TrainSystem.TrainCar, ctx: BiomeContext) -> void:
	tips += 1
	var rx := cos(c.heading)
	var rz := -sin(c.heading)
	var side := 1.0 if (ctx.car.x - c.x) * rx + (ctx.car.z - c.z) * rz >= 0.0 else -1.0
	_tipping.append(Vector3(c.x + rx * side * FLOOD_OUT, c.z + rz * side * FLOOD_OUT, TIP_WARN))
	ctx.audio.monster_rumble(ctx.loudness(c.x, c.z))


# One disc would lie flat across the bank, so the flood is poured as seven.
func _pour(x: float, z: float, ctx: BiomeContext) -> void:
	Lava.add_slag(x, z, FLOOD_RADIUS * 0.5, FLOOD_SECONDS, "ladle")
	for n in 6:
		var a := TAU * float(n) / 6.0
		Lava.add_slag(x + sin(a) * FLOOD_RADIUS * 0.6, z + cos(a) * FLOOD_RADIUS * 0.6, FLOOD_RADIUS * 0.42, FLOOD_SECONDS, "ladle")
	ctx.audio.monster_splat(ctx.loudness(x, z))
	ctx.shake(0.4)


func _frost(c: TrainSystem.TrainCar, ctx: BiomeContext) -> void:
	if not _chill.has(c):
		var cold: float = ctx.smoke.sample(c.x, c.z, _sample, 0.0, 0.0, 0.0).by_comp[SmokeMixtures.COMP_COOLANT]
		if cold < CHILL_AT:
			return
		chills += 1
		_chill[c] = CHILL_SECONDS
		ctx.ring(c.x, c.z, 4.0)
	for member in c.crew:
		member.cooldown = maxf(member.cooldown, LOOK_EVERY * 2.0)


func draw(time_s: float, ctx: BiomeContext) -> void:
	for tip in _tipping:
		ctx.mark(tip.x, tip.y, FLOOD_RADIUS, tip.z / TIP_WARN, Color(1.0, 0.95, 0.85))
	for c: TrainSystem.TrainCar in _full:
		if not c.alive or not SimMath.in_view(c.x, c.z, 10.0):
			continue
		# The slag stands open along the top of the tank.
		var glow := Color(0.5, 0.62, 0.72) if _chill.has(c) else Color(2.5, 0.95, 0.14) * (0.88 + 0.12 * sin(time_s * 7.0 + c.offset))
		for n in 3:
			var along := (float(n) - 1.0) * 2.3
			_slag.push(c.x + sin(c.heading) * along, c.y + 3.42, c.z + cos(c.heading) * along, c.heading, 0.0, 0.0, 1.55, 1.0, 1.35)
			_slag.tint(glow)
