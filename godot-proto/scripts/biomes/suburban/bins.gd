class_name SuburbBins
extends BiomeCreature

# Bin Day: wheelie bins and shopping trolleys sent rolling in a file, four
# abreast, down the avenue the car is about to cross. Like the scarabs they
# stand in for they never turn, do no damage and pay scrap; what they cost is
# the line through the junction.

const KIND := "bin_day"
const RUN_SECONDS := 13.0
const LEASH := 170.0

var _bins: SimMath.InstanceBatch
var _trolleys: SimMath.InstanceBatch


func _init() -> void:
	id = KIND
	title = "Bin Day"
	like = "scarab"
	mechanical = true
	gibs = "pod"
	stats = {"hp": 7.0, "speed": 20.0, "accel": 16.0, "mass": 0.22, "height": 1.3, "recycles": false}


func build(_ctx: BiomeContext) -> void:
	_bins = add_batch(SuburbProps.bin(), 40)
	_trolleys = add_batch(SuburbProps.trolley(), 24)


func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	e.mon_timer = RUN_SECONDS
	e.mon_phase = randf() * TAU
	e.mon_state = 1 if randf() < 0.3 else 0


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	e.mon_timer -= dt
	e.mon_phase += dt * 17.0
	if e.mon_timer <= 0.0 or absf(e.x - ctx.car.x) > LEASH or absf(e.z - ctx.car.z) > LEASH:
		if not ctx.in_view(e.x, e.z):
			ctx.dismiss(e)
			return
		if e.mon_timer <= -4.0:
			ctx.hurt_enemy(e, e.hp + 1.0)
			return
	# Rolling: it keeps its heading, and slows once its run is spent.
	var cap := e.spec.speed * (1.0 if e.mon_timer > 0.0 else 0.3)
	if e.chill_timer > 0.0:
		cap *= 0.6
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var forward := move_toward(e.vx * fx + e.vz * fz, cap, e.spec.accel * dt)
	var side := (e.vx * fz - e.vz * fx) * exp(-3.0 * dt)
	e.vx = fx * forward + fz * side
	e.vz = fz * forward - fx * side


func draw_one(e: EnemySystem.Enemy, _time_s: float, ctx: BiomeContext) -> void:
	var batch := _trolleys if e.mon_state == 1 else _bins
	batch.push(e.x, ctx.ground(e.x, e.z) + 0.05 + absf(sin(e.mon_phase)) * 0.1, e.z, e.heading, 0.12 * sin(e.mon_phase), 0.1 * sin(e.mon_phase * 0.7))
