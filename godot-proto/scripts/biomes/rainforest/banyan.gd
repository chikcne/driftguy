class_name RainforestBanyan
extends BiomeCreature

# The Old Banyan, the Rainforest's nemesis: a strangler fig that has become
# a walking grove. Five pale trunks stand in a ring with the Heart hanging
# in the middle, and only the Heart can be hurt. Brush regrows wherever She
# stands, She breathes the smoke away, and three attacks run on clocks of
# their own: a cage of root pillars round the car, runners that race out as
# furrows and erupt as thorn walls, and figs that burst into pools of sap.
#
# The Enemy is the Heart. Everything else here is drawn and collided with by
# this script: the trunks move with Her, which the world's colliders cannot.

const ForestProps := preload("res://scripts/biomes/rainforest/forest_props.gd")
const Cover := preload("res://scripts/biomes/rainforest/forest_cover.gd")

const UP := 0
const SINKING := 1
const RISING := 2

const TRUNKS := 5
const RING_RADIUS := 8.0
const TRUNK_RADIUS := 2.0
const CAR_RADIUS := 1.45
const HEART_HEIGHT := 2.5
const WALK_STOP := 20.0 # She stands once the car is this near
const LOSE_RANGE := 120.0
const SINK_SECONDS := 2.0
const RISE_SECONDS := 3.0
const RISE_AHEAD := 90.0
const RISE_RING := 10.0
const OUTPOST_SHY := 150.0
const HEAL_AFTER := 4.0
const HEAL_PER_SECOND := 0.015
const WAKE_RANGE := 90.0

const EXHALE_WARN := 1.5
const EXHALE_REACH := 45.0
const EXHALE_SPEED := 26.0
const EXHALE_PUSH := 6.0

const CAGE_EVERY := 9.0
const CAGE_RADIUS := 11.0
const CAGE_SLOTS := 15
const CAGE_WARN := 1.4
const CAGE_SLAM_AFTER := 1.2
const CAGE_SLAM_RADIUS := 8.0
const CAGE_SLAM_DAMAGE := 35.0
const CAGE_STANDS := 5.0

const RUNNERS_EVERY := 7.0
const RUNNER_SPACING := 7.0
const RUNNER_LENGTH := 60.0
const RUNNER_SPEED := 40.0
const RUNNER_ERUPTS_AFTER := 1.0
const RUNNER_WALL := 2.5
const RUNNER_WAVE := 18.0 # metres of thorns standing behind the front
const RUNNER_DAMAGE := 18.0
const RUNNER_HOLD := 1.0
const HOLD_DRAG := 14.0

const FIGS_EVERY := 11.0
const FIG_RING := 9.0
const FIG_FLIGHT := 1.2
const FIG_POOL := 2.8
const FIG_SECONDS := 6.0
const FIG_PER_SECOND := 4.0

const REGROW_RADIUS := 70.0
const REGROW_CELL := 6.5
const REGROW_SECONDS := 3.0
const REGROW_DRAG := 0.13 # of the car's speed, for each bush
const REGROW_BUSH_SCALE := 1.6
const REGROW_MOST := 520

const PALE := Color(0.72, 0.72, 0.68)
const PALE_DARK := Color(0.52, 0.53, 0.52)
const AMBER := Color(1.0, 0.66, 0.12)
const FIG_RED := Color(1.0, 0.2, 0.12)

var floor: RainforestFloor
var cover: RefCounted # RainforestCover, to leave thicket's own brush alone


class Mind:
	extends RefCounted
	var state := UP
	var clock := 0.0
	var yaw := 0.0 # how the ring of trunks is turned
	var last_hp := 0.0
	var quiet_for := 0.0
	var exhale_in := 12.0
	var cage_in := 5.0
	var runners_in := 3.0
	var figs_in := 8.0
	var wake_in := 0.0


class Cage:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var clock := 0.0
	var turn := 0.0
	var open := PackedByteArray() # 1 where a slot is a gap
	var pillar := 2.0
	var colliders := PackedInt32Array()
	var slammed := false


class Runner:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var heading := 0.0
	var clock := 0.0
	var struck := false


var _hearts: Array[EnemySystem.Enemy] = []
var _cages: Array[Cage] = []
var _runners: Array[Runner] = []
var _held := 0.0
var _regrow_shredded := {} # Vector2i cell -> seconds until its bush is back
var _regrow_at := Vector2.INF # the Heart the bushes were last laid out round
var _regrow_wait := 0.0
var _regrow_mm: MultiMesh
var _regrow_node: MultiMeshInstance3D
var _regrow_cells := {} # Vector2i cell -> Vector3 (x, z, radius) of the bush standing there
var _world_regrow := 0.0

var _grove: SimMath.InstanceBatch
var _figs: SimMath.InstanceBatch
var _heart: SimMath.InstanceBatch
var _pillars: SimMath.InstanceBatch
var _thorns: SimMath.InstanceBatch
var _discs: SimMath.InstanceBatch
var _strips: SimMath.InstanceBatch


func _init() -> void:
	id = "rainforest_banyan"
	title = "The Old Banyan"
	like = "camel"
	gibs = ""
	stats = {
		"radius": 1.3, "hp": 60000.0, "speed": 14.0, "accel": 6.0, "turn": 1.0, "mass": 60.0,
		"damage": 0.0, "scrap": 0.0, "recycles": false,
	}


func build(ctx: BiomeContext) -> void:
	# The grove: five trunks in a ring, joined overhead by arching limbs hung
	# with aerial roots. No leaves, so nothing hides the car.
	var kit := ModelKit.new()
	for i in TRUNKS:
		var around := float(i) / float(TRUNKS) * TAU
		var tx := sin(around) * RING_RADIUS
		var tz := cos(around) * RING_RADIUS
		kit.cylinder(2.2, 3.9, 10.0, 7, Vector3(tx, 5.0, tz), PALE if i % 2 == 0 else PALE.darkened(0.08), Vector3(0.04 * cos(around), 0.0, 0.04 * sin(around)))
		for root in 3:
			var out := around + (float(root) - 1.0) * 0.9
			kit.box(Vector3(0.6, 2.6, 2.4), Vector3(tx + sin(out) * 2.0, 1.0, tz + cos(out) * 2.0), PALE_DARK, Vector3(-0.5, out, 0.0))
		# A limb arching in to the crown of the ring, and one to the next trunk.
		kit.cylinder(1.0, 1.9, 9.6, 6, Vector3(tx * 0.5, 11.6, tz * 0.5), PALE, Vector3(1.05, around + PI, 0.0))
		var next := around + TAU / float(TRUNKS)
		var mid := around + PI / float(TRUNKS)
		kit.cylinder(0.8, 0.8, 9.6, 5, Vector3(sin(mid) * RING_RADIUS * 0.82, 9.6, cos(mid) * RING_RADIUS * 0.82), PALE_DARK, Vector3(PI * 0.5, mid + PI * 0.5, 0.0))
		for strand in 3:
			var hang := lerpf(around, next, (float(strand) + 0.5) / 3.0)
			var drop := 3.0 + 1.4 * float((strand + i) % 3)
			kit.box(Vector3(0.14, drop, 0.14), Vector3(sin(hang) * RING_RADIUS * 0.84, 9.4 - drop * 0.5, cos(hang) * RING_RADIUS * 0.84), PALE_DARK)
	kit.blob(2.2, Vector3(0.0, 13.2, 0.0), PALE, Vector3(1.2, 0.5, 1.2), 0.3, 7, 0)
	kit.box(Vector3(0.2, 9.4, 0.2), Vector3(0.0, 8.2, 0.0), PALE_DARK)
	_grove = add_batch(kit.build(), 4)

	for i in TRUNKS * 3:
		var around := float(i) / float(TRUNKS * 3) * TAU + 0.2
		var out := RING_RADIUS * (0.84 if i % 3 != 0 else 0.45)
		kit.blob(0.42, Vector3(sin(around) * out, 8.6 - 1.1 * float(i % 3), cos(around) * out), Color.WHITE, Vector3.ONE, 0.2, i + 3, 0)
	_figs = add_batch(kit.build(), 4, true, true)
	_heart = add_batch(ModelKit.new().blob(1.0, Vector3.ZERO, Color.WHITE, Vector3(1.0, 1.15, 1.0), 0.25, 11, 1).build(), 4, true, true)

	kit.cylinder(1.3, 4.2, 5.2, 6, Vector3(0.0, 2.3, 0.0), ForestProps.BARK)
	kit.cylinder(0.2, 1.1, 2.6, 5, Vector3(0.5, 5.4, 0.2), ForestProps.BARK_DARK, Vector3(0.3, 0.4, 0.0))
	kit.cylinder(0.2, 0.9, 2.2, 5, Vector3(-0.6, 5.0, -0.3), ForestProps.BARK_DARK, Vector3(-0.35, 1.2, 0.0))
	_pillars = add_batch(kit.build(), 48)
	for i in 4:
		var lean := (float(i) - 1.5) * 0.3
		kit.cylinder(0.05, 0.55, 2.8 + 0.5 * float(i % 2), 4, Vector3(lean * 1.6, 1.3, (float(i % 2) - 0.5) * 1.2), ForestProps.BARK_DARK, Vector3(lean * 0.6, 0.0, lean))
	_thorns = add_batch(kit.build(), 72)

	var paint := BiomeDirector._ground_material(20)
	paint.vertex_color_use_as_albedo = true
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 20
	disc.rings = 1
	_discs = SimMath.InstanceBatch.new(_stage, disc, paint, 64, true, false, "banyan_discs")
	_batches.append(_discs)
	var strip := BoxMesh.new()
	strip.size = Vector3(1.0, 0.02, 1.0)
	_strips = SimMath.InstanceBatch.new(_stage, strip, paint, 24, true, false, "banyan_strips")
	_batches.append(_strips)

	# Regrowth: bushes of Her own, laid out round Her a few times a second.
	_regrow_mm = MultiMesh.new()
	_regrow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_regrow_mm.mesh = ForestProps.bush()
	_regrow_mm.instance_count = REGROW_MOST
	_regrow_mm.visible_instance_count = 0
	_regrow_mm.custom_aabb = SimMath.HUGE_AABB
	_regrow_node = MultiMeshInstance3D.new()
	_regrow_node.name = "banyan_regrowth"
	_regrow_node.multimesh = _regrow_mm
	_regrow_node.material_override = ctx.world.scenery_material()
	_regrow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_regrow_node.visible = false
	_stage.add_child(_regrow_node)


# --- the Heart ---

func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	var mind := Mind.new()
	mind.yaw = randf() * TAU
	mind.last_hp = e.hp
	mind.state = RISING
	mind.clock = RISE_SECONDS
	var tier := maxi(1, e.tier)
	mind.exhale_in = _exhale_every(tier)
	e.data = mind
	e.keep = true
	_hearts.append(e)


static func _exhale_every(tier: int) -> float:
	return 12.0 if tier <= 1 else (10.0 if tier == 2 else 8.0)


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var mind: Mind = e.data
	if mind == null:
		return
	var car := ctx.car
	var tier := maxi(1, e.tier)
	var range_now := ctx.distance_to_car(e.x, e.z)
	e.blind = 0.0
	e.reel = 0.0
	e.net_timer = 0.0

	match mind.state:
		SINKING:
			e.vx = 0.0
			e.vz = 0.0
			mind.clock -= dt
			if mind.clock <= 0.0:
				var ahead := ctx.point_ahead(RISE_AHEAD)
				e.x = ahead.x
				e.z = ahead.y
				mind.state = RISING
				mind.clock = RISE_SECONDS
				ctx.audio.monster_rumble(1.0)
			return
		RISING:
			e.vx = 0.0
			e.vz = 0.0
			mind.clock -= dt
			if mind.clock <= 0.0:
				mind.state = UP
				ctx.shield(e, false)
				ctx.shake(0.5 * ctx.loudness(e.x, e.z))
				ctx.dust(e.x, e.z, RING_RADIUS, 12, 4.0)
				ctx.audio.monster_breach(1.0, ctx.loudness(e.x, e.z))
			return

	# She cannot be outrun: left behind, She goes under and comes up ahead.
	# But not within reach of an open outpost, so parking still ends the round.
	if range_now > LOSE_RANGE:
		var ahead := ctx.point_ahead(RISE_AHEAD)
		if Route.distance_to_outpost(ahead.x, ahead.y) > OUTPOST_SHY and not Route.near_outpost(ahead.x, ahead.y, 60.0):
			mind.state = SINKING
			mind.clock = SINK_SECONDS
			ctx.shield(e, true)
			ctx.dust(e.x, e.z, RING_RADIUS, 12, 3.0)
			return
	if range_now > WALK_STOP:
		ctx.drive_toward(e, car.x, car.z)
	else:
		var keep := exp(-4.0 * dt)
		e.vx *= keep
		e.vz *= keep

	# The Heart heals once it has been left alone, faster for every copy alive.
	if e.hp < mind.last_hp - 0.001:
		mind.quiet_for = 0.0
	else:
		mind.quiet_for += dt
		if mind.quiet_for > HEAL_AFTER and e.hp < e.max_hp:
			e.hp = minf(e.max_hp, e.hp + e.max_hp * HEAL_PER_SECOND * float(_hearts.size()) * dt)
	mind.last_hp = e.hp

	mind.wake_in -= dt
	if mind.wake_in <= 0.0:
		mind.wake_in = 1.0
		for other: EnemySystem.Enemy in ctx.enemies.active:
			if other.spec.driver is Rootwalker and other.mon_state == Rootwalker.DORMANT:
				var dx := other.x - e.x
				var dz := other.z - e.z
				if dx * dx + dz * dz < WAKE_RANGE * WAKE_RANGE:
					(other.spec.driver as Rootwalker).wake(other, ctx, false)

	# She breathes out, and every puff of smoke for 45 m goes with it.
	mind.exhale_in -= dt
	if mind.exhale_in <= 0.0:
		mind.exhale_in = _exhale_every(tier)
		ctx.smoke.shockwave(e.x, e.z, EXHALE_REACH, EXHALE_SPEED)
		ctx.ring(e.x, e.z, EXHALE_REACH * 0.5)
		ctx.shake(0.4 * ctx.loudness(e.x, e.z))
		ctx.audio.monster_breach(0.7, ctx.loudness(e.x, e.z))
		if range_now < EXHALE_REACH and range_now > 0.5:
			ctx.shove_car(car.x - e.x, car.z - e.z, EXHALE_PUSH)

	if range_now > 95.0:
		return
	mind.cage_in -= dt
	if mind.cage_in <= 0.0:
		mind.cage_in = CAGE_EVERY
		_cage(tier, ctx)
	mind.runners_in -= dt
	if mind.runners_in <= 0.0:
		mind.runners_in = RUNNERS_EVERY
		_send_runners(e, tier, ctx)
	mind.figs_in -= dt
	if mind.figs_in <= 0.0:
		mind.figs_in = FIGS_EVERY
		_throw_figs(e, ctx)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	_hearts.erase(e)
	ctx.dust(e.x, e.z, RING_RADIUS, 16, 5.0)
	ctx.shake(0.8)
	ctx.audio.monster_breach(1.0, 1.0)


# --- the three patterns ---

func _cage(tier: int, ctx: BiomeContext) -> void:
	if _cages.size() >= 3:
		return
	var car := ctx.car
	var cage := Cage.new()
	cage.x = car.x + car.vx * CAGE_WARN
	cage.z = car.z + car.vz * CAGE_WARN
	cage.turn = randf() * TAU
	cage.pillar = 2.0 if tier < 3 else 2.5
	cage.open.resize(CAGE_SLOTS)
	var gaps := 3 if tier <= 1 else 2
	var first := randi() % CAGE_SLOTS
	for i in gaps:
		cage.open[(first + i * (CAGE_SLOTS / gaps)) % CAGE_SLOTS] = 1
	_cages.append(cage)
	ctx.audio.monster_rumble(0.8)


func _send_runners(e: EnemySystem.Enemy, tier: int, ctx: BiomeContext) -> void:
	var car := ctx.car
	var toward := atan2(car.x - e.x, car.z - e.z)
	var count := 3 if tier <= 1 else 5
	for i in count:
		_add_runner(e.x, e.z, toward, (float(i) - float(count - 1) * 0.5) * RUNNER_SPACING, 0.0)
	if tier >= 3:
		# A second set across the first, half a second behind it.
		var across := toward + PI * 0.5
		var from_x := car.x - sin(across) * RUNNER_LENGTH * 0.5
		var from_z := car.z - cos(across) * RUNNER_LENGTH * 0.5
		for i in 3:
			_add_runner(from_x, from_z, across, (float(i) - 1.0) * RUNNER_SPACING, -0.5)
	ctx.audio.monster_rumble(0.7)


func _add_runner(x: float, z: float, heading: float, across: float, clock: float) -> void:
	if _runners.size() >= 16:
		return
	var runner := Runner.new()
	runner.x = x + cos(heading) * across
	runner.z = z - sin(heading) * across
	runner.heading = heading
	runner.clock = clock
	_runners.append(runner)


func _throw_figs(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if floor == null:
		return
	var car := ctx.car
	var mid_x := car.x + car.vx * FIG_FLIGHT * 0.8
	var mid_z := car.z + car.vz * FIG_FLIGHT * 0.8
	var left_out := randi() % 6
	var turn := randf() * TAU
	for i in 6:
		if i == left_out:
			continue
		var around := turn + float(i) / 6.0 * TAU
		floor.lob(e.x, ctx.ground(e.x, e.z) + 8.0, e.z, mid_x + sin(around) * FIG_RING, mid_z + cos(around) * FIG_RING, FIG_FLIGHT, FIG_POOL, FIG_SECONDS, 0.0, FIG_PER_SECOND, true)
	ctx.audio.monster_spit(ctx.loudness(e.x, e.z))


# --- every frame ---

func update(dt: float, ctx: BiomeContext) -> void:
	for i in range(_hearts.size() - 1, -1, -1):
		if _hearts[i].gone or _hearts[i].life != EnemySystem.LIFE_ACTIVE or _hearts[i].data == null:
			_hearts.remove_at(i)
	var car := ctx.car
	if _held > 0.0:
		_held -= dt
		if ctx.nitro > 0.15:
			_held = 0.0
		else:
			ctx.slow_car(HOLD_DRAG, 1.5)

	# The trunks stand in the car's way wherever She has walked to.
	var nearest: EnemySystem.Enemy = null
	var nearest_range := INF
	for e in _hearts:
		var mind: Mind = e.data
		if mind.state != UP:
			continue
		var range_now := ctx.distance_to_car(e.x, e.z)
		if range_now < nearest_range:
			nearest_range = range_now
			nearest = e
		if range_now > RING_RADIUS + TRUNK_RADIUS + CAR_RADIUS + 1.0:
			continue
		for k in TRUNKS:
			var around := mind.yaw + float(k) / float(TRUNKS) * TAU
			var tx := e.x + sin(around) * RING_RADIUS
			var tz := e.z + cos(around) * RING_RADIUS
			var dx := car.x - tx
			var dz := car.z - tz
			var gap := sqrt(dx * dx + dz * dz)
			var reach := TRUNK_RADIUS + CAR_RADIUS
			if gap >= reach or gap < 0.01:
				continue
			dx /= gap
			dz /= gap
			car.x = tx + dx * reach
			car.z = tz + dz * reach
			var closing := -(car.vx * dx + car.vz * dz)
			if closing > 0.0:
				car.vx += dx * closing * 1.25
				car.vz += dz * closing * 1.25
				if closing > 10.0:
					ctx.hurt_car(closing * 0.5, id, tx, tz, false, true)

	_update_cages(dt, ctx)
	_update_runners(dt, ctx)
	_update_regrowth(dt, nearest, ctx)


func _update_cages(dt: float, ctx: BiomeContext) -> void:
	for i in range(_cages.size() - 1, -1, -1):
		var cage := _cages[i]
		var before := cage.clock
		cage.clock += dt
		if before < CAGE_WARN and cage.clock >= CAGE_WARN:
			# The pillars come up. None comes up through the car.
			for slot in CAGE_SLOTS:
				if cage.open[slot] == 1:
					continue
				var around := cage.turn + float(slot) / float(CAGE_SLOTS) * TAU
				var px := cage.x + sin(around) * CAGE_RADIUS
				var pz := cage.z + cos(around) * CAGE_RADIUS
				if ctx.distance_to_car(px, pz) > cage.pillar + CAR_RADIUS + 0.8:
					cage.colliders.append(ctx.world.add_collider(px, pz, cage.pillar, true))
			ctx.world.refresh_colliders()
			ctx.dust(cage.x, cage.z, CAGE_RADIUS, 10, 4.0)
			ctx.shake(0.4)
			ctx.audio.monster_breach(0.8, 1.0)
		if not cage.slammed and cage.clock >= CAGE_WARN + CAGE_SLAM_AFTER:
			cage.slammed = true
			ctx.ring(cage.x, cage.z, CAGE_SLAM_RADIUS)
			ctx.dust(cage.x, cage.z, CAGE_SLAM_RADIUS * 0.6, 10, 3.0)
			ctx.shake(0.6)
			ctx.audio.thud(1.0)
			if ctx.distance_to_car(cage.x, cage.z) < CAGE_SLAM_RADIUS + 0.8:
				ctx.hurt_car(CAGE_SLAM_DAMAGE, id, cage.x, cage.z, false, true)
		if cage.clock >= CAGE_WARN + CAGE_STANDS:
			for collider in cage.colliders:
				ctx.world.remove_collider(collider)
			_cages.remove_at(i)


func _update_runners(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	for i in range(_runners.size() - 1, -1, -1):
		var runner := _runners[i]
		runner.clock += dt
		var front := (runner.clock - RUNNER_ERUPTS_AFTER) * RUNNER_SPEED
		if front - RUNNER_WAVE > RUNNER_LENGTH:
			_runners.remove_at(i)
			continue
		if runner.struck or front <= 0.0:
			continue
		var fx := sin(runner.heading)
		var fz := cos(runner.heading)
		var along := (car.x - runner.x) * fx + (car.z - runner.z) * fz
		var across := absf((car.x - runner.x) * fz - (car.z - runner.z) * fx)
		if across < RUNNER_WALL * 0.5 + 1.0 and along < minf(front, RUNNER_LENGTH) and along > maxf(0.0, front - RUNNER_WAVE):
			runner.struck = true
			if ctx.hurt_car(RUNNER_DAMAGE, id, car.x, car.z):
				_held = RUNNER_HOLD


# Brush grows wherever She stands, the path included, and what the car
# shreds there is back in three seconds.
func _update_regrowth(dt: float, heart: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	for cell: Vector2i in _regrow_shredded.keys():
		var left: float = _regrow_shredded[cell] - dt
		if left <= 0.0:
			_regrow_shredded.erase(cell)
			_regrow_at = Vector2.INF
		else:
			_regrow_shredded[cell] = left
	if heart == null:
		if _regrow_node != null and _regrow_node.visible:
			_regrow_node.visible = false
			_regrow_cells.clear()
			_regrow_at = Vector2.INF
		return

	_world_regrow -= dt
	if _world_regrow <= 0.0:
		_world_regrow = REGROW_SECONDS
		ctx.world.shred_brush(heart.x, heart.z, REGROW_RADIUS, true)

	_regrow_wait -= dt
	if _regrow_wait <= 0.0 and (_regrow_at == Vector2.INF or _regrow_at.distance_to(Vector2(heart.x, heart.z)) > REGROW_CELL):
		_regrow_wait = 0.4
		_lay_regrowth(heart.x, heart.z)

	# The car ploughs through Her bushes as through any others.
	var car := ctx.car
	var cx := int(floor(car.x / REGROW_CELL))
	var cz := int(floor(car.z / REGROW_CELL))
	var shredded := 0
	for oz in range(-1, 2):
		for ox in range(-1, 2):
			var cell := Vector2i(cx + ox, cz + oz)
			if not _regrow_cells.has(cell):
				continue
			var bush: Vector3 = _regrow_cells[cell]
			var dx := bush.x - car.x
			var dz := bush.y - car.z
			var reach := bush.z + CAR_RADIUS
			if dx * dx + dz * dz < reach * reach:
				_regrow_cells.erase(cell)
				_regrow_shredded[cell] = REGROW_SECONDS
				_regrow_at = Vector2.INF
				shredded += 1
				if floor != null:
					floor.shred(bush.x, bush.y, car.vx, car.vz)
	if shredded > 0:
		var plow := 0.5 if ctx.stats.ram_plow_mass > 1.0 else 1.0
		var keep := pow(1.0 - REGROW_DRAG * plow, float(shredded))
		car.vx *= keep
		car.vz *= keep
		ctx.audio.crunch(0.5, 0.8)


func _lay_regrowth(x: float, z: float) -> void:
	_regrow_at = Vector2(x, z)
	_regrow_cells.clear()
	var count := 0
	var span := int(ceil(REGROW_RADIUS / REGROW_CELL))
	var mid_x := int(floor(x / REGROW_CELL))
	var mid_z := int(floor(z / REGROW_CELL))
	for oz in range(-span, span + 1):
		for ox in range(-span, span + 1):
			if ox * ox + oz * oz > span * span or count >= REGROW_MOST:
				continue
			var cell := Vector2i(mid_x + ox, mid_z + oz)
			if _regrow_shredded.has(cell):
				continue
			var bx := (float(cell.x) + 0.2 + 0.6 * SimMath.hash2(cell.x * 3 + 1, cell.y)) * REGROW_CELL
			var bz := (float(cell.y) + 0.2 + 0.6 * SimMath.hash2(cell.x, cell.y * 5 + 2)) * REGROW_CELL
			# Thicket has brush of its own, which the world regrows.
			if cover != null and cover.at(bx, bz) == Cover.THICKET:
				continue
			var size := REGROW_BUSH_SCALE * (0.85 + 0.3 * SimMath.hash2(cell.x + 7, cell.y - 3))
			_regrow_cells[cell] = Vector3(bx, bz, ForestProps.BUSH_HIT_RADIUS * size)
			_regrow_mm.set_instance_transform(count, SimMath.sim_transform(bx, DesertTerrain.ground_height(bx, bz), bz, bx * 0.7, 0.0, 0.0, size, size, size))
			count += 1
	_regrow_mm.visible_instance_count = count
	_regrow_node.visible = count > 0


func exit(ctx: BiomeContext) -> void:
	for cage in _cages:
		for collider in cage.colliders:
			ctx.world.remove_collider(collider)
	_cages.clear()
	_runners.clear()
	_regrow_shredded.clear()
	_regrow_cells.clear()
	_regrow_at = Vector2.INF
	_held = 0.0
	if _regrow_node != null:
		_regrow_node.visible = false


# --- drawing ---

func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var mind: Mind = e.data
	if mind == null:
		return
	var ground := DesertTerrain.ground_height(e.x, e.z)
	var up := 1.0
	if mind.state == SINKING:
		up = mind.clock / SINK_SECONDS
	elif mind.state == RISING:
		up = 1.0 - mind.clock / RISE_SECONDS
		ctx.mark(e.x, e.z, RISE_RING, mind.clock / RISE_SECONDS, AMBER)
	var sunk := (1.0 - up) * 15.0
	var tremble := sin(time_s * 31.0) * 0.012 * (1.0 if mind.state != UP else e.flinch)
	_grove.push(e.x, ground - sunk, e.z, mind.yaw, tremble, tremble, 1.0, 1.0, 1.0)
	# The figs dim before She breathes out: the window for smoke opens after.
	var dim := 1.0
	if mind.state == UP and mind.exhale_in < EXHALE_WARN:
		dim = 0.25 + 0.2 * sin(time_s * 30.0)
	_figs.push(e.x, ground - sunk, e.z, mind.yaw)
	_figs.tint(Color(FIG_RED.r * dim, FIG_RED.g * dim, FIG_RED.b * dim))
	var beat := 1.0 + 0.08 * sin(time_s * 5.0) + 0.25 * e.flinch
	var share := e.hp / maxf(1.0, e.max_hp)
	_heart.push(e.x, ground + HEART_HEIGHT - sunk, e.z, time_s * 0.6, 0.0, 0.0, beat, beat, beat)
	_heart.tint(Color(1.0, lerpf(0.35, 0.72, share), lerpf(0.05, 0.2, share)))


func draw(time_s: float, _ctx: BiomeContext) -> void:
	for cage in _cages:
		var up := cage.clock >= CAGE_WARN
		var rise := clampf((cage.clock - CAGE_WARN) / 0.18, 0.0, 1.0) * clampf((CAGE_WARN + CAGE_STANDS - cage.clock) / 0.4, 0.0, 1.0)
		for slot in CAGE_SLOTS:
			if cage.open[slot] == 1:
				continue
			var around := cage.turn + float(slot) / float(CAGE_SLOTS) * TAU
			var px := cage.x + sin(around) * CAGE_RADIUS
			var pz := cage.z + cos(around) * CAGE_RADIUS
			var ground := DesertTerrain.ground_height(px, pz)
			if up:
				_pillars.push(px, ground - 0.3, pz, around * 3.0, 0.0, 0.0, cage.pillar / 2.0, maxf(0.02, rise), cage.pillar / 2.0)
			else:
				# Amber cracks where each pillar will come up; the gaps stay dark.
				_discs.push(px, ground + 0.4, pz, 0.0, 0.0, 0.0, cage.pillar * 0.8, 1.0, cage.pillar * 0.8)
				_discs.tint(Color(AMBER.r, AMBER.g, AMBER.b, 0.2 + 0.35 * cage.clock / CAGE_WARN))
		if not cage.slammed and up:
			var left := 1.0 - (cage.clock - CAGE_WARN) / CAGE_SLAM_AFTER
			_discs.push(cage.x, DesertTerrain.ground_height(cage.x, cage.z) + 0.38, cage.z, 0.0, 0.0, 0.0, CAGE_SLAM_RADIUS, 1.0, CAGE_SLAM_RADIUS)
			_discs.tint(Color(1.0, 0.3, 0.1, lerpf(0.4, 0.1, left) + 0.06 * sin(time_s * 28.0)))
	for runner in _runners:
		if runner.clock <= 0.0:
			continue
		var fx := sin(runner.heading)
		var fz := cos(runner.heading)
		var drawn := minf(RUNNER_LENGTH, runner.clock * RUNNER_SPEED)
		var front := (runner.clock - RUNNER_ERUPTS_AFTER) * RUNNER_SPEED
		var from := clampf(front, 0.0, RUNNER_LENGTH)
		if drawn > from + 0.5:
			var mid := (from + drawn) * 0.5
			var mx := runner.x + fx * mid
			var mz := runner.z + fz * mid
			_strips.push(mx, DesertTerrain.ground_height(mx, mz) + 0.4, mz, runner.heading, 0.0, 0.0, RUNNER_WALL, 1.0, drawn - from)
			_strips.tint(Color(AMBER.r, AMBER.g, AMBER.b, 0.6))
		var at := maxf(0.0, front - RUNNER_WAVE)
		while at < minf(front, RUNNER_LENGTH):
			var tx := runner.x + fx * at
			var tz := runner.z + fz * at
			var fresh := clampf((front - at) / RUNNER_WAVE, 0.0, 1.0)
			_thorns.push(tx, DesertTerrain.ground_height(tx, tz) - 0.2, tz, runner.heading + at, 0.0, 0.0, 1.0, maxf(0.05, sin(fresh * PI)), 1.0)
			at += 3.2
