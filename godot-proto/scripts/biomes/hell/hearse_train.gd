class_name HearseTrain
extends BiomeHazard

# What makes the War Train the Hearse Train in Hell: it hauls the surface's
# dead home. Brief: design/biomes/hell.md, section 8. The train itself is
# TrainSystem's; Biome.train_consist and its scales say what comes, and this
# adds what two of its cars do:
#
#   Stack car (the tanker)     quiet --VENT_EVERY--> glowing (VENT_WARN) --> venting Pall off both flanks (VENT_SECONDS) --> quiet
#   Wreck flat (the flatbed)   loaded --its weak band breaks--> four wrecks roll off on the car's side
#
# Near the Terminus a train still running leaves the car and is gone.

const VENT_EVERY := 14.0
const VENT_WARN := 1.2
const VENT_SECONDS := 5.0
const VENT_OUT := 9.0 # metres from the rails to the curtain
const VENT_RANGE := 110.0
const BLIND_AFTER := 4.0
const ROLL_COUNT := 4
const ROLL_SPEED := 13.0
const ROLL_SECONDS := 3.4
const ROLL_REST := 7.0 # lies there this long after
const ROLL_RADIUS := 1.7
const ROLL_DAMAGE := 5.0
const ROLL_ENEMY_DAMAGE := 40.0
const SPILL_SCRAP := 12.0
const LEAVES_WITHIN := 1500.0

var lights: HellLights
var pall: Pall
var vents := 0 # for the tools
var spills := 0

var _stacks := {} # {TrainCar: Stack}
var _loaded := {} # {TrainCar: true}
var _rollers: Array[Roller] = []
var _stack_mesh: SimMath.InstanceBatch
var _load_mesh: SimMath.InstanceBatch
var _wreck_mesh: SimMath.InstanceBatch


class Stack:
	extends RefCounted
	var left := VENT_EVERY * 0.4 # to the next vent, while quiet
	var venting := 0.0
	var laid := Vector2(INF, INF)
	var since := 99.0 # seconds since it last vented


class Roller:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vz := 0.0
	var vy := 0.0
	var spin := 0.0
	var roll := 0.0
	var heading := 0.0
	var age := 0.0
	var hit := false


func build(_ctx: BiomeContext) -> void:
	var iron := Color(0.16, 0.13, 0.14)
	var kit := ModelKit.new()
	kit.cylinder(1.9, 2.3, 1.1, 10, Vector3(0.0, 4.5, 0.0), iron)
	kit.cylinder(1.5, 1.7, 1.8, 10, Vector3(0.0, 5.7, 0.0), iron.lightened(0.05))
	kit.cylinder(2.1, 1.8, 0.4, 10, Vector3(0.0, 6.6, 0.0), Color(0.3, 0.2, 0.17))
	kit.cylinder(1.4, 1.4, 0.1, 10, Vector3(0.0, 6.8, 0.0), BiomeProps._self_lit(Color(1.0, 0.36, 0.08), 0.9))
	# A pipe out over each flank, for the curtain.
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.6, 2.6]:
			kit.cylinder(0.5, 0.7, 2.6, 8, Vector3(2.0 * side, 3.1, z), iron, Vector3(0.0, 0.0, -1.9 * side))
	_stack_mesh = add_batch(kit.build(), 4)
	var paint := [Color(0.34, 0.16, 0.12), Color(0.22, 0.27, 0.27), Color(0.36, 0.29, 0.17), Color(0.2, 0.17, 0.17)]
	var load := ModelKit.new()
	for n in 4:
		var at := Vector3(0.2 * (1.0 if n % 2 == 0 else -1.0), 2.05 + 0.85 * float(n / 2), 1.15 * (1.0 if n % 2 == 0 else -1.0))
		_crushed(load, at + Vector3(0.0, 0.0, 0.1), paint[n], 0.12 * float(n - 1))
	_load_mesh = add_batch(load.build(), 4)
	var one := ModelKit.new()
	_crushed(one, Vector3.ZERO, Color(0.34, 0.2, 0.15), 0.0)
	_wreck_mesh = add_batch(one.build(), ROLL_COUNT * 3)


# A car pressed flat: a body, what was its cabin, and two of its wheels.
static func _crushed(kit: ModelKit, at: Vector3, color: Color, turn: float) -> void:
	var rot := Vector3(0.0, turn, 0.03)
	kit.box(Vector3(2.0, 0.6, 3.6), at, color, rot)
	kit.box(Vector3(1.6, 0.34, 1.8), at + Vector3(0.0, 0.42, -0.2), color.darkened(0.35), rot)
	kit.box(Vector3(1.9, 0.2, 0.5), at + Vector3(0.0, 0.1, 1.75), Color(0.42, 0.38, 0.35), rot)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.75, 0.75, 0.3, 8, at + Vector3(1.05 * side, -0.05, 1.1 * side), Color(0.07, 0.06, 0.06), Vector3(0.0, 0.0, PI * 0.5))


func enter(_ctx: BiomeContext) -> void:
	_stacks.clear()
	_loaded.clear()
	_rollers.clear()
	vents = 0
	spills = 0


func update(dt: float, ctx: BiomeContext) -> void:
	var pit := HellTerminus.centre()
	var leaves := ctx.distance_to_car(pit.x, pit.y) < LEAVES_WITHIN
	var stacks := {}
	var loaded := {}
	for train: TrainSystem.Train in ctx.main._train.trains:
		if leaves:
			train.leaving = true
		var smoked := false
		for c in train.cars:
			if c.kind == "tanker" and c.alive and train.state == TrainSystem.ST_HUNTING:
				var stack: Stack = _stacks[c] if _stacks.has(c) else Stack.new()
				stacks[c] = stack
				_run_stack(stack, c, dt, ctx)
				smoked = smoked or stack.since < BLIND_AFTER
			elif c.kind == "flatbed":
				if c.alive:
					loaded[c] = true
				elif _loaded.has(c):
					_spill(c, ctx)
		if smoked:
			_blind(train, ctx)
	_stacks = stacks
	_loaded = loaded
	_roll(dt, ctx)


func _run_stack(stack: Stack, c: TrainSystem.TrainCar, dt: float, ctx: BiomeContext) -> void:
	stack.since += dt
	if stack.venting <= 0.0:
		stack.left -= dt
		if stack.left > 0.0:
			return
		stack.left = 0.0
		if ctx.distance_to_car(c.x, c.z) > VENT_RANGE:
			return
		stack.left = VENT_EVERY - VENT_SECONDS
		stack.venting = VENT_SECONDS
		stack.laid = Vector2(INF, INF)
		vents += 1
		ctx.audio.play(HellSounds.HISS, ctx.loudness(c.x, c.z), 0.7)
	stack.venting -= dt
	stack.since = 0.0
	if Vector2(c.x, c.z).distance_to(stack.laid) < Pall.SPACING * 1.35 and stack.laid.is_finite():
		return
	stack.laid = Vector2(c.x, c.z)
	var rx := cos(c.heading)
	var rz := -sin(c.heading)
	for side: float in [-1.0, 1.0]:
		var x := c.x + rx * side * VENT_OUT
		var z := c.z + rz * side * VENT_OUT
		pall.lay(x, z)
		for n in 2:
			ctx.smoke.emit(SmokeSystem.PUFF_SOOT, c.x + rx * side * 3.0, c.y + 3.0, c.z + rz * side * 3.0, rx * side * 14.0, 1.0, rz * side * 14.0, 0.7, 1.2, 1.6, 0.8, 1.0)


# The curtain hides the car from the crew behind it, as it hides them from it.
func _blind(train: TrainSystem.Train, ctx: BiomeContext) -> void:
	for c in train.cars:
		var across := (ctx.car.x - c.x) * cos(c.heading) - (ctx.car.z - c.z) * sin(c.heading)
		if absf(across) < VENT_OUT:
			continue
		for member in c.crew:
			member.blind = true
			member.sight_timer = maxf(member.sight_timer, 0.1)


# --- the load ---

func _spill(c: TrainSystem.TrainCar, ctx: BiomeContext) -> void:
	spills += 1
	var rx := cos(c.heading)
	var rz := -sin(c.heading)
	var fx := sin(c.heading)
	var fz := cos(c.heading)
	var side := 1.0 if (ctx.car.x - c.x) * rx + (ctx.car.z - c.z) * rz >= 0.0 else -1.0
	for n in ROLL_COUNT:
		var r := Roller.new()
		var along := (float(n) - 1.5) * 2.6
		r.x = c.x + fx * along + rx * side * 2.2
		r.z = c.z + fz * along + rz * side * 2.2
		r.y = ctx.ground(r.x, r.z) + 2.5
		var speed := ROLL_SPEED * randf_range(0.75, 1.2)
		var fan := (float(n) - 1.5) * 0.22
		r.vx = (rx * side + fx * fan) * speed + fx * 5.0
		r.vz = (rz * side + fz * fan) * speed + fz * 5.0
		r.vy = 3.0
		r.heading = c.heading + randf_range(-0.2, 0.2)
		r.spin = -side
		_rollers.append(r)
	ctx.drop_scrap(c.x + rx * side * 6.0, c.z + rz * side * 6.0, 6, SPILL_SCRAP)
	ctx.audio.play(HellSounds.BAND, ctx.loudness(c.x, c.z), 0.8)
	ctx.shake(0.4)


func _roll(dt: float, ctx: BiomeContext) -> void:
	for i in range(_rollers.size() - 1, -1, -1):
		var r := _rollers[i]
		r.age += dt
		if r.age > ROLL_SECONDS + ROLL_REST:
			ctx.dust(r.x, r.z, 1.5, 6, 2.0)
			_rollers.remove_at(i)
			continue
		var speed := sqrt(r.vx * r.vx + r.vz * r.vz)
		if r.age > ROLL_SECONDS * 0.6:
			var keep := exp(-2.6 * dt)
			r.vx *= keep
			r.vz *= keep
		r.x += r.vx * dt
		r.z += r.vz * dt
		r.vy -= 24.0 * dt
		r.y += r.vy * dt
		var floor_y := ctx.ground(r.x, r.z) + 0.6
		if r.y < floor_y:
			r.y = floor_y
			if r.vy < -3.0 and speed > 3.0:
				ctx.dust(r.x, r.z, 1.2, 4, 2.5)
			r.vy = absf(r.vy) * 0.35 if speed > 3.0 else 0.0
		if speed > 1.0:
			r.roll += r.spin * speed / 1.3 * dt
		else:
			r.roll = lerp_angle(r.roll, roundf(r.roll / PI) * PI, 1.0 - exp(-8.0 * dt))
		if speed > 5.0:
			ctx.hurt_enemies(r.x, r.z, ROLL_RADIUS, ROLL_ENEMY_DAMAGE * dt * 4.0)
		_meet_car(r, speed, ctx)


func _meet_car(r: Roller, speed: float, ctx: BiomeContext) -> void:
	var dx := ctx.car.x - r.x
	var dz := ctx.car.z - r.z
	var gap := sqrt(dx * dx + dz * dz)
	var reach := ROLL_RADIUS + 1.1
	if gap >= reach or gap < 0.01:
		return
	dx /= gap
	dz /= gap
	ctx.car.x += dx * (reach - gap)
	ctx.car.z += dz * (reach - gap)
	var closing := (r.vx - ctx.car.vx) * dx + (r.vz - ctx.car.vz) * dz
	if closing <= 0.0:
		return
	ctx.car.vx += dx * closing * 0.7
	ctx.car.vz += dz * closing * 0.7
	r.vx -= dx * closing * 0.5
	r.vz -= dz * closing * 0.5
	if speed > 5.0 and not r.hit:
		r.hit = true
		ctx.hurt_car(ROLL_DAMAGE, "hearse_wreck", r.x, r.z)


# --- drawing ---

func draw(time_s: float, ctx: BiomeContext) -> void:
	for c: TrainSystem.TrainCar in _stacks:
		if not SimMath.in_view(c.x, c.z, 12.0):
			continue
		var stack: Stack = _stacks[c]
		_stack_mesh.push(c.x, c.y, c.z, c.heading, c.pitch, c.roll_kick)
		# The mouth brightens in the last moments before it vents.
		var hot := 1.0 if stack.venting > 0.0 else clampf(1.0 - stack.left / VENT_WARN, 0.0, 1.0)
		var flicker := 0.85 + 0.15 * sin(time_s * 17.0)
		lights.glow(c.x, c.y + 7.0, c.z, Color(1.0, 0.36, 0.08) * (0.4 + 1.3 * hot) * flicker, 3.0 + 4.0 * hot)
	for c: TrainSystem.TrainCar in _loaded:
		if SimMath.in_view(c.x, c.z, 8.0):
			_load_mesh.push(c.x, c.y, c.z, c.heading, c.pitch, c.roll_kick)
	for train: TrainSystem.Train in ctx.main._train.trains:
		if train.state != TrainSystem.ST_HUNTING:
			continue
		var loco := train.cars[0]
		if SimMath.in_view(loco.x, loco.z, 30.0):
			lights.glow(loco.x + sin(loco.heading) * 7.2, loco.y + 3.0, loco.z + cos(loco.heading) * 7.2, Color(1.0, 0.4, 0.1), 4.5)
			lights.pool(loco.x + sin(loco.heading) * 14.0, loco.z + cos(loco.heading) * 14.0, 9.0, Color(0.7, 0.24, 0.07))
	for r in _rollers:
		if SimMath.in_view(r.x, r.z, 4.0):
			_wreck_mesh.push(r.x, r.y, r.z, r.heading, 0.0, r.roll)
