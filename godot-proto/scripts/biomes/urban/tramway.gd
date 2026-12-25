class_name UrbanTramway
extends BiomeHazard

# The Tramway's level crossings (design/biomes/urban.md, section 6): every
# cross street meets the track, and its bells and lamps go for three seconds
# before the War Train is on it.

const WARN_SECONDS := 3.0
const WARN_LEAST := 45.0
const HEARD := 150.0
const POLL := 0.1
const SWING := 0.5
const RED := Color(1.0, 0.06, 0.03)

var ringing: Array[Vector2] = [] # crossings that are closed now, in the world
var rung := 0 # for the tools

var _lamps: SimMath.InstanceBatch
var _poll := 0.0


func build(_ctx: BiomeContext) -> void:
	_lamps = add_batch(ModelKit.new().cylinder(0.72, 0.72, 0.18, 8, Vector3.ZERO, Color.WHITE, Vector3(PI * 0.5, 0.0, 0.0)).build(), 16, true, true)


func enter(_ctx: BiomeContext) -> void:
	ringing.clear()
	rung = 0


func update(dt: float, ctx: BiomeContext) -> void:
	_poll -= dt
	if _poll <= 0.0:
		_poll = POLL
		_look(ctx)
	var loud := 0.0
	for at in ringing:
		loud = maxf(loud, 1.0 - ctx.distance_to_car(at.x, at.y) / HEARD)
	if loud > 0.0:
		UrbanSound.loop("bells", loud * 0.7)


func _look(ctx: BiomeContext) -> void:
	var before := ringing.size()
	ringing.clear()
	var trains: Array = ctx.main._train.trains
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	if trains.is_empty() or absf(car.y) > HEARD:
		return
	var middle := UrbanPlan.column_near(car.x)
	for c in range(maxi(0, middle - 1), mini(UrbanPlan.COLUMNS - 1, middle + 1) + 1):
		var bx := UrbanPlan.column_bx(c)
		for train: TrainSystem.Train in trains:
			var from := INF
			var to := -INF
			for car_of in train.cars:
				var x := UrbanPlan.local(car_of.x, car_of.z).x
				from = minf(from, x - car_of.half)
				to = maxf(to, x + car_of.half)
			var warn := maxf(WARN_LEAST, absf(train.speed) * WARN_SECONDS)
			if bx > from - warn and bx < to + 14.0:
				ringing.append(UrbanPlan.world(bx, 0.0))
				break
	if ringing.size() > before:
		rung += 1


func draw(time_s: float, ctx: BiomeContext) -> void:
	for at in ringing:
		var lit := 0.36 if fposmod(time_s, SWING * 2.0) < SWING else -0.36
		# Where UrbanLayout stands the posts.
		for side: float in [-1.0, 1.0]:
			var x := at.x + side * (UrbanPlan.CROSS_HALF - 1.6)
			var z := at.y - side * 7.4
			_lamps.push(x + lit, ctx.ground(x, z) + 2.45, z - 0.2)
			_lamps.tint(RED)
			UrbanGlow.pool(x, z, 6.0, RED * 0.7)
