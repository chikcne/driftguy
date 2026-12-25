class_name Rootwalker
extends BiomeCreature

# A tree that walks. Asleep it is drawn as scenery is and stands where a
# tree might; awake it is a creature that stalks the car on its roots,
# lashes at it up close, sends a root under the ground after it from afar,
# and stamps tyre smoke off itself.
#
# One object drives every tree of its kind. Rootwalker.walker() is the
# Rainforest's, and Rootwalker.grandfather() its boss, the giant tree. Another
# biome can field them too: make one, give it an id that starts with that
# biome's own, add it to Biome.creatures and name it in a sheet or spawn it
# with ctx.spawn(). `floor` is optional: without one a dead tree leaves no log.
#
#   var echo := Rootwalker.walker(null)
#   echo.id = "hell_rootwalker"
#   echo.arrives_awake = true

const ForestProps := preload("res://scripts/biomes/rainforest/forest_props.gd")

const DORMANT := 0
const WAKING := 1
const STALK := 2
const LASH_WINDUP := 3
const RECOVER := 4
const PLANT := 5
const STAMP_WINDUP := 6
const CHOKE := 7

const EYES_RANGE := 45.0
const WAKE_RANGE := 18.0
const WAKE_NEIGHBOURS := 40.0
const WAKE_AFTER_EYES := 25.0
const WAKE_SECONDS := 0.9
const WAKE_RING := 5.0
const DORMANT_DAMAGE := 0.25
const FORGET_RANGE := 280.0 # one left this far behind goes back to being a tree somewhere else
const LASH_ARC := deg_to_rad(60.0) # either side of where it faces
const LASH_KICK := 12.0
const LASH_SPIN := 2.4
const ROOT_NEAR := 12.0
const ROOT_FAR := 40.0
const ROOT_PATIENCE := 3.0
const PLANT_SECONDS := 0.5
const ROOT_SPEED := 30.0
const ROOT_RUN_MOST := 1.7
const ROOT_LOCK := 1.3
const ROOT_FIXED := 0.8
const ROOT_RING := 3.0
const ROOT_DAMAGE := 12.0
const ROOT_HOLD := 1.2
const ROOT_HOLD_DRAG := 14.0
const ROOT_STANDS := 3.0
const ROOT_COLLIDER := 2.2
const ROOT_RECOVER := 2.0
const SMOKE_TO_STAMP := 1.5
const SMOKE_TO_CHOKE := 3.0
const STAMP_WINDUP_SECONDS := 0.5
const STAMP_PUSH_RANGE := 6.0
const STAMP_PUSH := 5.0
const CHOKE_SECONDS := 1.6
const FALL_SECONDS := 1.2
const FIREFLIES := 6
const AMBER := Color(1.0, 0.66, 0.12)
const EYE := Color(0.86, 1.0, 0.42)

# What one kind of walking tree is. Set these before the game is set up.
var size := 1.5 # the tree mesh is drawn this many times its size
var giant := false # the giant tree's mesh, on five roots, and not the canopy tree's on four
var legs := 4
var arrives_awake := false
var lash_radius := 9.0
var lash_windup := 0.7
var lash_damage := 22.0
var lash_recover := 2.6
var roots_sent := 1
var root_gap := 0.4
var stamp_reach := 12.0
var stamp_speed := 18.0
var stamp_cooldown := 6.0
var log_length := 7.0
var log_girth := 0.9
var most_alive := 12
var fireflies_from := 720.0 # the round clock at which fireflies start to circle them
var floor: RainforestFloor


class Mind:
	extends RefCounted
	var anchor := Vector2.ZERO # where it is rooted while it sleeps
	var eyes := 0.0 # how far open, 0 to 1
	var eyes_for := -1.0 # seconds since they first opened
	var shiver := 0.0
	var smoke_for := 0.0
	var far_for := 0.0
	var last_hp := 0.0
	var rise := 0.0 # 0 rooted, 1 up on its roots
	var swing := 0.0 # the lash, 1 at the blow and falling away


class Root:
	extends RefCounted
	var x := 0.0 # the mound running under the ground
	var z := 0.0
	var ring_x := 0.0
	var ring_z := 0.0
	var delay := 0.0
	var stage := 0 # 0 running, 1 locking, 2 up
	var clock := 0.0
	var collider := 0
	var scale := 1.0


class Falling:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var toward := 0.0
	var clock := 0.0


var _asleep: SimMath.InstanceBatch
var _awake: SimMath.InstanceBatch
var _legs: SimMath.InstanceBatch
var _glow: SimMath.InstanceBatch
var _wedge: SimMath.InstanceBatch
var _mound: SimMath.InstanceBatch
var _spikes: SimMath.InstanceBatch
var _roots: Array[Root] = []
var _falling: Array[Falling] = []
var _held := 0.0
var _trunk := 0.34 # the trunk's radius where the eyes sit, at size 1
var _eye_height := 2.4
var _crown_height := 4.4
# Another biome's tree: () -> ArrayMesh, the same height. Unset, the forest's own.
var tree_mesh := Callable()
var _crown_radius := 1.7


static func walker(on_floor: RainforestFloor) -> Rootwalker:
	var tree := Rootwalker.new()
	tree.id = "rainforest_rootwalker"
	tree.title = "Rootwalkers"
	tree.floor = on_floor
	tree.stats = {
		"radius": 1.5, "hp": 280.0, "speed": 17.0, "accel": 8.0, "turn": 1.1, "mass": 3.0,
		"damage": 9.0, "scrap": 22.0, "recycles": false,
	}
	return tree


static func grandfather(on_floor: RainforestFloor) -> Rootwalker:
	var tree := Rootwalker.new()
	tree.id = "rainforest_grandfather"
	tree.title = "Grandfather"
	tree.floor = on_floor
	tree.giant = true
	tree.size = 1.0
	tree.legs = 5
	tree.arrives_awake = true
	tree.lash_radius = 14.0
	tree.lash_windup = 0.9
	tree.lash_damage = 34.0
	tree.roots_sent = 3
	tree.stamp_reach = 20.0
	tree.stamp_speed = 22.0
	tree.stamp_cooldown = 8.0
	tree.log_length = 20.0
	tree.log_girth = 2.2
	tree.most_alive = 2
	tree._trunk = 1.75
	tree._eye_height = 5.2
	tree._crown_height = 11.4
	tree._crown_radius = 4.6
	tree.stats = {
		"radius": 3.4, "hp": 1100.0, "speed": 12.0, "accel": 6.0, "turn": 0.7, "mass": 9.0,
		"damage": 14.0, "scrap": 90.0, "recycles": false,
	}
	return tree


func _init() -> void:
	like = "camel"
	gibs = ""
	mechanical = false


func build(ctx: BiomeContext) -> void:
	var tree: ArrayMesh = BiomeProps.meshes_for("rainforest")["spire"] if giant else ForestProps.walker_tree()
	if tree_mesh.is_valid():
		tree = tree_mesh.call()
	# Asleep it wears the scenery's paint; awake, the raiders' ink. The change
	# from one to the other is what tells the player it was never a tree.
	_asleep = SimMath.InstanceBatch.new(_stage, tree, ctx.world.scenery_material(), most_alive + 8, false, true, "%s_asleep" % id)
	_batches.append(_asleep)
	_awake = add_batch(tree, most_alive + 8)
	var girth := 2.6 if giant else 1.0
	var leg := ModelKit.new() \
		.cylinder(0.3 * girth, 0.4 * girth, 1.0 * girth, 5, Vector3(0.0, 0.17, 0.45) * girth, ForestProps.BARK, Vector3(1.2, 0.0, 0.0)) \
		.cylinder(0.14 * girth, 0.3 * girth, 1.9 * girth, 5, Vector3(0.0, -0.5, 1.3) * girth, ForestProps.BARK_DARK, Vector3(-0.44, 0.0, 0.0)) \
		.build()
	_legs = add_batch(leg, (most_alive + 4) * legs)
	var speck := ModelKit.new().blob(1.0, Vector3.ZERO, Color.WHITE, Vector3.ONE, 0.0, 1, 0).build()
	_glow = add_batch(speck, (most_alive + 4) * (FIREFLIES + 2), true, true)
	_mound = add_batch(ModelKit.new().blob(1.0, Vector3(0.0, 0.1, 0.0), Color(0.3, 0.2, 0.13), Vector3(1.0, 0.45, 1.3), 0.3, 5, 0).build(), 8)
	var kit := ModelKit.new()
	for i in 6:
		var yaw := float(i) / 6.0 * TAU
		kit.cylinder(0.06, 0.5, 2.6 + 0.5 * float(i % 2), 4, Vector3(sin(yaw) * 0.9, 1.2, cos(yaw) * 0.9), ForestProps.BARK_DARK, Vector3(0.38, yaw + PI, 0.0))
	kit.cylinder(0.1, 0.7, 3.4, 5, Vector3(0.0, 1.6, 0.0), ForestProps.BARK)
	_spikes = add_batch(kit.build(), 8)

	# The wedge a lash will sweep: a fan of 120 degrees, one metre deep.
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 10
	for i in steps:
		var a := -LASH_ARC + 2.0 * LASH_ARC * float(i) / float(steps)
		var b := -LASH_ARC + 2.0 * LASH_ARC * float(i + 1) / float(steps)
		fan.add_vertex(Vector3.ZERO)
		fan.add_vertex(Vector3(sin(a), 0.0, -cos(a)))
		fan.add_vertex(Vector3(sin(b), 0.0, -cos(b)))
	var paint := BiomeDirector._ground_material(21)
	paint.vertex_color_use_as_albedo = true
	_wedge = SimMath.InstanceBatch.new(_stage, fan.commit(), paint, 6, true, false, "%s_wedge" % id)
	_batches.append(_wedge)


func enter(_ctx: BiomeContext) -> void:
	pass


# --- one tree ---

func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	var mind := Mind.new()
	mind.anchor = Vector2(e.x, e.z)
	mind.last_hp = e.hp
	e.data = mind
	e.mon_cooldown = 0.0
	e.mon_timer = 0.0
	e.mon_phase = randf() * TAU
	if arrives_awake:
		e.mon_state = STALK
		mind.rise = 1.0
	else:
		e.mon_state = DORMANT


# Wakes one that is asleep. Safe to call on one that is not.
func wake(e: EnemySystem.Enemy, ctx: BiomeContext, spread: bool = true) -> void:
	if e.mon_state != DORMANT:
		return
	e.mon_state = WAKING
	e.mon_timer = WAKE_SECONDS
	ctx.dust(e.x, e.z, 2.0 * size, 8, 3.0)
	var loud := ctx.loudness(e.x, e.z)
	ctx.audio.monster_rumble(loud)
	ctx.shake(0.3 * loud)
	if not spread:
		return
	# The ones standing near it wake with it.
	for other: EnemySystem.Enemy in ctx.enemies.active:
		if other != e and other.spec.driver is Rootwalker and other.mon_state == DORMANT:
			var dx := other.x - e.x
			var dz := other.z - e.z
			if dx * dx + dz * dz < WAKE_NEIGHBOURS * WAKE_NEIGHBOURS:
				(other.spec.driver as Rootwalker).wake(other, ctx, false)


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var mind: Mind = e.data
	if mind == null:
		return
	var car := ctx.car
	var dx := car.x - e.x
	var dz := car.z - e.z
	var range_now := sqrt(dx * dx + dz * dz)
	var smoke := ctx.smoke.sample_density(e.x, e.z) > EnemySystem.SMOKE_THRESHOLD
	# It does not see, so smoke does not blind it, and a net holds it half as long.
	e.blind = 0.0
	e.reel = 0.0
	if e.net_timer > 0.0:
		e.net_timer = maxf(0.0, e.net_timer - dt)
	e.mon_cooldown = maxf(0.0, e.mon_cooldown - dt)
	mind.shiver = maxf(0.0, mind.shiver - dt)
	mind.swing = maxf(0.0, mind.swing - dt * 2.5)

	if range_now > FORGET_RANGE:
		ctx.dismiss(e)
		return

	if e.mon_state == DORMANT:
		e.x = mind.anchor.x
		e.z = mind.anchor.y
		e.vx = 0.0
		e.vz = 0.0
		if e.hp < mind.last_hp - 0.001:
			# Bark turns most of it.
			e.hp = minf(e.max_hp, e.hp + (mind.last_hp - e.hp) * (1.0 - DORMANT_DAMAGE))
			wake(e, ctx)
		mind.last_hp = e.hp
		if smoke and mind.shiver <= 0.0:
			mind.shiver = 0.6
			if mind.eyes_for < 0.0:
				mind.eyes_for = 0.0
		if range_now < EYES_RANGE and mind.eyes_for < 0.0:
			mind.eyes_for = 0.0
		if mind.eyes_for >= 0.0:
			mind.eyes_for += dt
		var open := range_now < EYES_RANGE or mind.shiver > 0.0
		mind.eyes = move_toward(mind.eyes, 1.0 if open else 0.0, dt / 0.5)
		if range_now < WAKE_RANGE or mind.eyes_for > WAKE_AFTER_EYES:
			wake(e, ctx)
		return

	mind.eyes = move_toward(mind.eyes, 1.0, dt * 4.0)
	mind.smoke_for = mind.smoke_for + dt if smoke else maxf(0.0, mind.smoke_for - dt * 2.0)
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	e.mon_phase += dt * (2.0 + speed * 0.55)

	match e.mon_state:
		WAKING:
			_stand_still(e, dt)
			mind.rise = 1.0 - e.mon_timer / WAKE_SECONDS
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				mind.rise = 1.0
				e.mon_state = STALK
		STALK:
			ctx.drive_toward(e, car.x, car.z)
			if range_now < lash_radius:
				e.mon_state = LASH_WINDUP
				e.mon_timer = lash_windup
			elif mind.smoke_for > SMOKE_TO_STAMP and e.mon_cooldown <= 0.0 and e.seize_timer <= 0.0:
				e.mon_state = STAMP_WINDUP
				e.mon_timer = STAMP_WINDUP_SECONDS
			elif mind.smoke_for > SMOKE_TO_CHOKE:
				e.mon_state = CHOKE
				e.mon_timer = CHOKE_SECONDS
			else:
				mind.far_for = mind.far_for + dt if range_now > ROOT_NEAR and range_now < ROOT_FAR else 0.0
				if mind.far_for > ROOT_PATIENCE and _roots.size() + roots_sent <= 8:
					mind.far_for = 0.0
					e.mon_state = PLANT
					e.mon_timer = PLANT_SECONDS
		LASH_WINDUP:
			_stand_still(e, dt)
			_turn_toward(e, atan2(dx, dz), dt)
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				_lash(e, mind, range_now, atan2(dx, dz), ctx)
				e.mon_state = RECOVER
				e.mon_timer = lash_recover
		PLANT:
			_stand_still(e, dt)
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				for i in roots_sent:
					var root := Root.new()
					root.x = e.x
					root.z = e.z
					root.delay = float(i) * root_gap
					root.scale = 1.0
					_roots.append(root)
				ctx.audio.monster_rumble(ctx.loudness(e.x, e.z) * 0.7)
				e.mon_state = RECOVER
				e.mon_timer = ROOT_RUN_MOST * 0.5 + ROOT_LOCK + ROOT_RECOVER + float(roots_sent - 1) * root_gap
		STAMP_WINDUP:
			_stand_still(e, dt)
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				_stamp(e, mind, range_now, dx, dz, ctx)
				e.mon_state = STALK
		RECOVER, CHOKE:
			_stand_still(e, dt)
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				if e.mon_state == CHOKE:
					mind.smoke_for = 0.0
				e.mon_state = STALK


func _stand_still(e: EnemySystem.Enemy, dt: float) -> void:
	var keep := exp(-8.0 * dt)
	e.vx *= keep
	e.vz *= keep


func _turn_toward(e: EnemySystem.Enemy, bearing: float, dt: float) -> void:
	var most: float = e.spec.turn * dt
	e.heading += clampf(SimMath.wrap_angle(bearing - e.heading), -most, most)


func _lash(e: EnemySystem.Enemy, mind: Mind, range_now: float, bearing: float, ctx: BiomeContext) -> void:
	mind.swing = 1.0
	var loud := ctx.loudness(e.x, e.z)
	ctx.audio.crunch(0.8 * loud, 0.7)
	ctx.dust(e.x + sin(e.heading) * lash_radius * 0.5, e.z + cos(e.heading) * lash_radius * 0.5, lash_radius * 0.3, 6, 2.0)
	if range_now > lash_radius + 1.0 or absf(SimMath.wrap_angle(bearing - e.heading)) > LASH_ARC:
		return
	var car := ctx.car
	if ctx.hurt_car(lash_damage, id, car.x, car.z, false, true):
		# Thrown sideways, off the way the blow was going.
		var side := 1.0 if SimMath.wrap_angle(bearing - e.heading) >= 0.0 else -1.0
		ctx.shove_car(cos(e.heading) * side + sin(e.heading) * 0.4, -sin(e.heading) * side + cos(e.heading) * 0.4, LASH_KICK, LASH_SPIN * side)


func _stamp(e: EnemySystem.Enemy, mind: Mind, range_now: float, dx: float, dz: float, ctx: BiomeContext) -> void:
	ctx.smoke.shockwave(e.x, e.z, stamp_reach, stamp_speed)
	ctx.ring(e.x, e.z, stamp_reach * 0.5)
	ctx.dust(e.x, e.z, stamp_reach * 0.3, 8, 2.0)
	var loud := ctx.loudness(e.x, e.z)
	ctx.audio.thud(loud)
	ctx.shake(0.35 * loud)
	e.mon_cooldown = stamp_cooldown
	mind.smoke_for = 0.0
	if range_now < STAMP_PUSH_RANGE + e.spec.radius:
		ctx.shove_car(dx, dz, STAMP_PUSH)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var fall := Falling.new()
	fall.x = e.x
	fall.z = e.z
	fall.toward = atan2(e.x - ctx.car.x, e.z - ctx.car.z)
	_falling.append(fall)
	ctx.audio.monster_rumble(ctx.loudness(e.x, e.z))


# --- roots under the ground, trees coming down, the car held ---

func update(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	if _held > 0.0:
		_held -= dt
		# Nitrous tears the car free.
		if ctx.nitro > 0.15:
			_held = 0.0
		else:
			ctx.slow_car(ROOT_HOLD_DRAG, 1.5)

	for i in range(_roots.size() - 1, -1, -1):
		var root := _roots[i]
		if root.delay > 0.0:
			root.delay -= dt
			continue
		root.clock += dt
		var aim_x := car.x + car.vx * 0.45
		var aim_z := car.z + car.vz * 0.45
		match root.stage:
			0:
				var dx := aim_x - root.x
				var dz := aim_z - root.z
				var gap := sqrt(dx * dx + dz * dz)
				var step := ROOT_SPEED * dt
				if gap <= maxf(step, 3.5) or root.clock > ROOT_RUN_MOST:
					root.stage = 1
					root.clock = 0.0
					root.ring_x = aim_x
					root.ring_z = aim_z
				else:
					root.x += dx / gap * step
					root.z += dz / gap * step
					if randf() < 0.3:
						ctx.dust(root.x, root.z, 0.5, 1, 1.5)
			1:
				if root.clock < ROOT_LOCK - ROOT_FIXED:
					root.ring_x = aim_x
					root.ring_z = aim_z
				elif root.clock >= ROOT_LOCK:
					_erupt(root, ctx)
			2:
				if root.clock > ROOT_STANDS:
					if root.collider != 0:
						ctx.world.remove_collider(root.collider)
					_roots.remove_at(i)

	for i in range(_falling.size() - 1, -1, -1):
		var fall := _falling[i]
		fall.clock += dt
		if fall.clock >= FALL_SECONDS:
			_falling.remove_at(i)
			if floor != null:
				var half := log_length * 0.5 + 0.8
				floor.fell(fall.x + sin(fall.toward) * half, fall.z + cos(fall.toward) * half, fall.toward, log_length, log_girth, ctx)
			else:
				ctx.dust(fall.x, fall.z, 3.0, 8, 2.0)


func _erupt(root: Root, ctx: BiomeContext) -> void:
	root.stage = 2
	root.clock = 0.0
	root.x = root.ring_x
	root.z = root.ring_z
	var loud := ctx.loudness(root.x, root.z)
	ctx.audio.monster_breach(0.5, loud)
	ctx.dust(root.x, root.z, ROOT_RING * 0.6, 8, 4.0)
	ctx.shake(0.3 * loud)
	var reach := ctx.distance_to_car(root.x, root.z)
	if reach < ROOT_RING + 0.9:
		if ctx.hurt_car(ROOT_DAMAGE, id, root.x, root.z):
			_held = ROOT_HOLD
	elif reach > ROOT_COLLIDER + 2.4:
		root.collider = ctx.world.add_collider(root.x, root.z, ROOT_COLLIDER, true)


func exit(ctx: BiomeContext) -> void:
	for root in _roots:
		if root.collider != 0:
			ctx.world.remove_collider(root.collider)
	_roots.clear()
	_falling.clear()
	_held = 0.0


# --- drawing ---

func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var mind: Mind = e.data
	if mind == null:
		return
	var ground := DesertTerrain.ground_height(e.x, e.z)
	var lift := mind.rise * 0.95 * (2.4 if giant else 1.0)
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	var stride := SimMath.saturate(speed / maxf(1.0, e.spec.speed))
	var shake := (mind.shiver * 0.07 + e.flinch * 0.04) * sin(time_s * 47.0 + e.mon_phase)
	var pitch := sin(e.mon_phase) * 0.04 * stride
	match e.mon_state:
		LASH_WINDUP:
			pitch = -0.26 * (1.0 - e.mon_timer / lash_windup)
		STAMP_WINDUP:
			pitch = -0.12
		WAKING:
			shake += 0.05 * sin(time_s * 38.0)
	pitch += mind.swing * 0.42
	var asleep := e.mon_state == DORMANT or e.mon_state == WAKING
	(_asleep if asleep else _awake).push(
		e.x, ground + lift - 0.1 * size, e.z, e.heading, pitch, sin(e.mon_phase * 0.5) * 0.05 * stride + shake,
		size, size, size,
	)
	if mind.rise > 0.02:
		var hip := (1.9 if giant else 0.45) * size
		for i in legs:
			var around := e.heading + (float(i) + 0.5) / float(legs) * TAU
			var swing := sin(e.mon_phase + float(i) * PI) * 0.38 * stride
			if e.mon_state == STAMP_WINDUP and i == 0:
				swing = -0.9
			_legs.push(
				e.x + sin(around) * hip, ground + lift, e.z + cos(around) * hip, around, swing, 0.0,
				size / 1.5, mind.rise * size / 1.5, size / 1.5,
			)

	# Two knots on the trunk that open as eyes, turned to the car.
	if mind.eyes > 0.02:
		var bearing := atan2(ctx.car.x - e.x, ctx.car.z - e.z)
		var flare := 1.0 + (0.8 if e.mon_state == WAKING else 0.0)
		for side: float in [-0.32, 0.32]:
			var out := _trunk * size * 1.05
			_glow.push(
				e.x + sin(bearing + side) * out, ground + lift + _eye_height * size / 1.5 * (1.5 if not giant else 1.0), e.z + cos(bearing + side) * out,
				0.0, 0.0, 0.0, 0.24 * size * mind.eyes * flare, 0.15 * size * mind.eyes * flare, 0.24 * size * mind.eyes * flare,
			)
			_glow.tint(EYE)
	# Fireflies keep to them after dusk, asleep or awake, and to no other tree.
	if ctx.time >= fireflies_from:
		for i in FIREFLIES:
			var turn := time_s * (0.7 + 0.13 * float(i)) + float(i) * 1.9 + e.mon_x
			var out := _crown_radius * size * (0.8 + 0.3 * sin(turn * 0.6 + float(i)))
			_glow.push(
				e.x + sin(turn) * out, ground + lift + (_crown_height + 0.8 * sin(turn * 1.7 + float(i))) * size, e.z + cos(turn) * out,
				0.0, 0.0, 0.0, 0.11, 0.11, 0.11,
			)
			_glow.tint(Color(1.0, 0.92, 0.45))

	if e.mon_state == LASH_WINDUP:
		var left := e.mon_timer / lash_windup
		_wedge.push(e.x, ground + 0.4, e.z, e.heading, 0.0, 0.0, lash_radius, 1.0, lash_radius)
		_wedge.tint(Color(AMBER.r, AMBER.g, AMBER.b, lerpf(0.75, 0.3, left)))
	elif e.mon_state == WAKING:
		ctx.mark(e.x, e.z, WAKE_RING, e.mon_timer / WAKE_SECONDS, AMBER)
	elif e.mon_state == STAMP_WINDUP:
		ctx.mark(e.x, e.z, STAMP_PUSH_RANGE + e.spec.radius, e.mon_timer / STAMP_WINDUP_SECONDS, Color(0.8, 0.9, 1.0))


func draw(_time_s: float, ctx: BiomeContext) -> void:
	for root in _roots:
		if root.delay > 0.0:
			continue
		match root.stage:
			0:
				_mound.push(root.x, DesertTerrain.ground_height(root.x, root.z), root.z, atan2(ctx.car.x - root.x, ctx.car.z - root.z))
			1:
				ctx.mark(root.ring_x, root.ring_z, ROOT_RING, 1.0 - root.clock / ROOT_LOCK, AMBER)
			2:
				var up := minf(1.0, root.clock / 0.15) * minf(1.0, (ROOT_STANDS - root.clock) / 0.4)
				_spikes.push(root.x, DesertTerrain.ground_height(root.x, root.z) - 0.2, root.z, root.x, 0.0, 0.0, 1.0, maxf(0.02, up), 1.0)
	for fall in _falling:
		var over := pow(fall.clock / FALL_SECONDS, 2.0) * 1.5
		_awake.push(fall.x, DesertTerrain.ground_height(fall.x, fall.z) + 0.3, fall.z, fall.toward, over, 0.0, size, size, size)
