class_name SuburbRailway
extends BiomeHazard

# The commuter line (design/biomes/suburban.md, section 6): the bells and
# lamps of its level crossings, the riders the War Train sets down at one,
# and the halts it runs through in place of the Desert's engine sheds.

const BELL_RANGE := 300.0 # a train this near a crossing sets its bells going
const HEARD := 220.0 # crossings further than this from the car are left alone
const BELL_EVERY := 0.62
const SET_DOWN_RANGE := 150.0
const SET_DOWN_EVERY := 20.0
const SET_DOWN := 4
const POLL := 0.2
const POST_X := 6.4 # where SuburbLayout._junction() stands a crossing's posts
const POST_Z := 7.0

const RED := Color(1.0, 0.06, 0.03)

# For the tools.
var set_downs := 0

var _lamps: SimMath.InstanceBatch
var _ringing: Array[Vector2] = []
var _served := {} # avenues riders have been set down at
var _last_set_down := -1000.0
var _poll := 0.0
var _bell := 0.0


func build(_ctx: BiomeContext) -> void:
	_lamps = add_batch(ModelKit.new().cylinder(0.62, 0.62, 0.16, 8, Vector3.ZERO, Color(1.0, 1.0, 1.0), Vector3(PI * 0.5, 0.0, 0.0)).build(), 16, true, true)


func enter(_ctx: BiomeContext) -> void:
	_served.clear()
	_ringing.clear()
	_last_set_down = -1000.0
	set_downs = 0


func update(dt: float, ctx: BiomeContext) -> void:
	_bell -= dt
	_poll -= dt
	if _poll <= 0.0:
		_poll = POLL
		_look(ctx)
	if _bell <= 0.0 and not _ringing.is_empty():
		_bell = BELL_EVERY
		var loud := 0.0
		for at in _ringing:
			loud = maxf(loud, ctx.loudness(at.x, at.y))
		ctx.audio.drummer_beat(loud * 0.8)


func _look(ctx: BiomeContext) -> void:
	_ringing.clear()
	var trains: Array = ctx.main._train.trains
	if trains.is_empty() or absf(Route.rail_z_at(ctx.car.x) - ctx.car.z) > HEARD:
		return
	var middle := SuburbStreets.nearest_avenue(SuburbPlan.local(ctx.car.x, 0.0).x)
	for a in range(middle - 1, middle + 2):
		if a < 0 or a > SuburbPlan.LAST_BLOCK:
			continue
		var x := SuburbPlan.world(SuburbPlan.avenue_bx(a), 0.0).x
		var at := Vector2(x, Route.rail_z_at(x))
		var nearest := INF
		for train: TrainSystem.Train in trains:
			for car in train.cars:
				nearest = minf(nearest, Vector2(car.x, car.z).distance_to(at))
		if nearest > BELL_RANGE:
			continue
		_ringing.append(at)
		if nearest < 9.0 and not _served.has(a) and ctx.time - _last_set_down > SET_DOWN_EVERY and ctx.distance_to_car(at.x, at.y) < SET_DOWN_RANGE:
			_served[a] = true
			_last_set_down = ctx.time
			_set_down(at, ctx)


# Four Paperboys hop off the flatbed on the car's side of the track.
func _set_down(at: Vector2, ctx: BiomeContext) -> void:
	set_downs += 1
	var side := 1.0 if ctx.car.z > at.y else -1.0
	for n in SET_DOWN:
		ctx.spawn("paperboy", at.x + (float(n) - 1.5) * 1.8, at.y + side * (9.0 + float(n % 2) * 2.0))
	ctx.dust(at.x, at.y + side * 9.0, 4.0, 8, 2.5)


func draw(time_s: float, ctx: BiomeContext) -> void:
	for at in _ringing:
		var lit := fposmod(time_s, BELL_EVERY * 2.0) < BELL_EVERY
		for side: float in [-1.0, 1.0]:
			var x := at.x + side * POST_X
			var z := at.y - side * POST_Z
			var off := 0.36 if lit else -0.36
			_lamps.push(x + off, ctx.ground(x, z) + 2.45, z - 0.2)
			_lamps.tint(RED)
			ctx.mark_patch(x, z, 2.6, Color(1.0, 0.12, 0.06, 0.14))


# --- the halts ---

# The buildings of a halt, over the same colliders as a Desert depot's. In
# each the track is toward -X.
static func halt_meshes() -> Dictionary:
	var brick := SuburbProps.BRICK
	var cream := SuburbProps.SIDING_CREAM
	var kit := ModelKit.new()
	# The station: a platform, a brick hall under a pitched roof, a canopy.
	kit.box(Vector3(10.4, 2.6, 21.4), Vector3(0.0, -0.4, 0.0), SuburbProps.CONCRETE)
	kit.box(Vector3(0.35, 0.1, 21.4), Vector3(-4.9, 0.93, 0.0), SuburbProps.HIVIS)
	kit.box(Vector3(5.6, 3.6, 17.0), Vector3(1.9, 2.6, 0.0), brick)
	kit.box(Vector3(3.6, 0.3, 17.8), Vector3(0.4, 5.1, 0.0), SuburbProps.SHINGLE_GREY, Vector3(0.0, 0.0, 0.42))
	kit.box(Vector3(3.6, 0.3, 17.8), Vector3(3.5, 5.1, 0.0), SuburbProps.SHINGLE_GREY.darkened(0.15), Vector3(0.0, 0.0, -0.42))
	kit.box(Vector3(3.2, 0.2, 18.6), Vector3(-2.5, 3.9, 0.0), Color(0.5, 0.2, 0.22), Vector3(0.0, 0.0, 0.08))
	for z: float in [-8.0, -2.7, 2.7, 8.0]:
		kit.box(Vector3(0.22, 3.0, 0.22), Vector3(-3.7, 2.4, z), SuburbProps.WHITE)
	for z: float in [-5.4, 0.0, 5.4]:
		kit.box(Vector3(0.12, 1.5, 2.0), Vector3(-0.95, 2.7, z), Palette.GLASS)
	kit.box(Vector3(0.2, 1.0, 6.4), Vector3(-4.1, 4.6, 0.0), SuburbProps.SIGN_GREEN)
	kit.box(Vector3(0.22, 0.24, 5.0), Vector3(-4.12, 4.6, 0.0), SuburbProps.WHITE)
	kit.box(Vector3(0.9, 1.6, 0.9), Vector3(3.6, 5.9, -5.0), brick.darkened(0.2))
	var station := kit.build()
	# A water tank on legs, a clock on its side.
	for leg: Vector2 in [Vector2(1.5, 1.5), Vector2(-1.5, 1.5), Vector2(1.5, -1.5), Vector2(-1.5, -1.5)]:
		kit.box(Vector3(0.36, 7.6, 0.36), Vector3(leg.x, 3.0, leg.y), SuburbProps.STEEL)
	kit.cylinder(4.8, 4.4, 3.0, 10, Vector3(0.0, 8.0, 0.0), cream)
	kit.cylinder(0.4, 5.1, 1.5, 10, Vector3(0.0, 10.2, 0.0), SuburbProps.SHINGLE)
	kit.box(Vector3(0.2, 1.5, 3.2), Vector3(-2.35, 8.0, 0.0), SuburbProps.SIGN_GREEN)
	var tower := kit.build()
	# A commuter coach left on the siding.
	kit.box(Vector3(3.4, 2.7, 10.2), Vector3(0.0, 2.2, 0.0), Color(0.42, 0.5, 0.56))
	kit.box(Vector3(3.5, 0.9, 9.4), Vector3(0.0, 2.6, 0.0), Palette.GLASS)
	kit.box(Vector3(3.5, 0.34, 10.3), Vector3(0.0, 1.5, 0.0), SuburbProps.HIVIS_ORANGE)
	kit.box(Vector3(3.0, 0.4, 9.8), Vector3(0.0, 3.7, 0.0), SuburbProps.STEEL)
	kit.box(Vector3(2.6, 1.0, 8.6), Vector3(0.0, 0.5, 0.0), SuburbProps.STEEL_DARK)
	var coach := kit.build()
	# A two-lamp signal.
	kit.cylinder(0.24, 0.36, 6.4, 6, Vector3(0.0, 3.1, 0.0), SuburbProps.STEEL)
	kit.box(Vector3(0.9, 2.0, 0.6), Vector3(0.0, 6.4, 0.0), SuburbProps.STEEL_DARK)
	kit.cylinder(0.5, 0.5, 0.1, 8, Vector3(0.0, 6.9, -0.32), Color(1.0, 0.2, 0.15, 0.3), Vector3(PI * 0.5, 0.0, 0.0))
	return {"shed": station, "fuel_tower": tower, "tank": coach, "mast": kit.build()}
