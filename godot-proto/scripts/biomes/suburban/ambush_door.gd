class_name AmbushDoor
extends BiomeCreature

# A door with raiders behind it: the Watch's garage ambush, and Urban's
# shutters. It is an enemy, as a Drop Pod is: break it with the car, smoke or
# a weapon before its ring closes and nothing comes out; leave it and it
# flies up and lets them go across the pavement. See "Borrowing from another
# biome" in design/BIOME_GUIDE.md.
#
#     var _doors := AmbushDoor.new("urban_shutter", my_shutter_mesh)
#     creatures = [_doors]                                  # in raiders()
#     _doors.doors_near = func(ctx): return [...]           # fixed doors, or
#     _doors.arm({"key": "b", "x": x, "z": z, "heading": out}, ctx)  # one, now
#
# A door's keys:
#   "key"      its name: it is armed once a round (required)
#   "x", "z"   the middle of the doorway, on the outside (required)
#   "heading"  the way out (required)
#   "kinds"    what comes out, in order (["wagon", "paperboy"])
#   "count"    how many (2)
#   "seconds"  from the first rattle to the door going up (3.0)
#
# The mesh is a door 3 m wide and 2.2 m high standing on its bottom edge,
# facing +Z; give your own for another size.

const ARM_AT := 45.0
const POLL_SECONDS := 0.3
const OUT_SPEED := 14.0
const OPEN_SECONDS := 3.5
const FULL_FIELD := 90 # not armed while this many are alive

var doors_near := Callable() # func(ctx: BiomeContext) -> Array of doors within ARM_AT or so
var from_time := 0.0 # seconds into the round before any is armed
var opened := 0 # this round, for the tools
var broken := 0
var door_mesh: Mesh

var _batch: SimMath.InstanceBatch
var _light: SimMath.InstanceBatch
var _done := {}
var _poll := 0.0
var _opening: Array[Dictionary] = [] # doors that have gone up: for their raiders, and to be drawn
var _shut: Array[Dictionary] = [] # those in sight that have not been armed, to be drawn shut


func _init(kind: String = "ambush_door", mesh: Mesh = null) -> void:
	id = kind
	title = "Garage ambushes"
	like = "camel"
	mechanical = true
	gibs = "pod"
	door_mesh = mesh
	stats = {
		"hp": 24.0, "speed": 0.0, "accel": 0.0, "turn": 0.0, "grip": 8.0, "damage": 0.0, "scrap": 5.0, "radius": 1.3,
		"half_length": 0.5, "half_width": 1.5, "height": 2.2, "mass": 0.3, "recycles": false,
	}


func build(_ctx: BiomeContext) -> void:
	_batch = add_batch(door_mesh if door_mesh != null else _garage_door(), 16)
	_light = add_batch(ModelKit.new().box(Vector3(2.8, 0.14, 0.3), Vector3.ZERO, Color(1.0, 0.8, 0.35)).build(), 8, true)


func enter(_ctx: BiomeContext) -> void:
	_done.clear()
	_opening.clear()
	_shut.clear()
	opened = 0
	broken = 0


func arm(door: Dictionary, ctx: BiomeContext) -> EnemySystem.Enemy:
	if _done.has(door["key"]) or ctx.alive() >= FULL_FIELD:
		return null
	var fx := sin(float(door["heading"]))
	var fz := cos(float(door["heading"]))
	var e := ctx.spawn(id, float(door["x"]) + fx * 0.6, float(door["z"]) + fz * 0.6, door["heading"], {"keep": true})
	if e == null:
		return null
	_done[door["key"]] = true
	e.data = door
	e.mon_timer = float(door.get("seconds", 3.0))
	e.mon_phase = e.mon_timer
	ctx.audio.drummer_beat(ctx.loudness(e.x, e.z))
	return e


func update(dt: float, ctx: BiomeContext) -> void:
	_poll -= dt
	if _poll <= 0.0:
		_poll = POLL_SECONDS
		_shut.clear()
		if doors_near.is_valid():
			for door: Dictionary in doors_near.call(ctx):
				if _done.has(door["key"]):
					continue
				if ctx.time >= from_time and ctx.distance_to_car(door["x"], door["z"]) < ARM_AT and arm(door, ctx) != null:
					continue
				_shut.append(door)
	for i in range(_opening.size() - 1, -1, -1):
		var door := _opening[i]
		door["age"] = float(door["age"]) + dt
		var kinds: Array = door.get("kinds", ["wagon", "paperboy"])
		var out: int = door["out"]
		if out < int(door.get("count", 2)) and float(door["age"]) > 0.15 + 0.45 * float(out):
			door["out"] = out + 1
			var fx := sin(float(door["heading"]))
			var fz := cos(float(door["heading"]))
			var e := ctx.spawn(kinds[out % kinds.size()], float(door["x"]) + fx * 2.4, float(door["z"]) + fz * 2.4, door["heading"])
			if e != null:
				e.vx = fx * OUT_SPEED
				e.vz = fz * OUT_SPEED
			ctx.dust(door["x"], door["z"], 1.4, 4, 2.4)
		if float(door["age"]) > OPEN_SECONDS:
			_opening.remove_at(i)


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	e.vx = 0.0
	e.vz = 0.0
	if not (e.data is Dictionary):
		return
	var door: Dictionary = e.data
	e.heading = door["heading"]
	e.x = float(door["x"]) + sin(e.heading) * 0.6
	e.z = float(door["z"]) + cos(e.heading) * 0.6
	if e.seize_timer > 0.0:
		return # frozen shut
	e.mon_timer -= dt
	if e.mon_timer > 0.0 or e.gone:
		return
	door["age"] = 0.0
	door["out"] = 0
	_opening.append(door)
	opened += 1
	ctx.audio.pod_hatch(ctx.loudness(e.x, e.z))
	ctx.dismiss(e)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	broken += 1
	ctx.dust(e.x, e.z, 1.5, 6, 3.0)


func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
	var left := SimMath.saturate(e.mon_timer / maxf(0.1, e.mon_phase))
	var rattle := sin(time_s * 47.0) * lerpf(0.09, 0.03, left)
	var y := ctx.ground(e.x, e.z)
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	_batch.push(e.x - fx * 0.5 + fz * rattle, y, e.z - fz * 0.5 - fx * rattle, e.heading, rattle * 0.5)
	_light.push(e.x - fx * 0.2, y + 0.12, e.z - fz * 0.2, e.heading)
	ctx.mark(e.x + fx * 1.8, e.z + fz * 1.8, 3.2, left, Color(1.0, 0.62, 0.1))


func draw(_time_s: float, ctx: BiomeContext) -> void:
	for door in _shut:
		_batch.push(door["x"], ctx.ground(door["x"], door["z"]), door["z"], door["heading"])
	for door in _opening:
		# Flung up under the lintel.
		var up := SimMath.saturate(float(door["age"]) / 0.25)
		_batch.push(door["x"], ctx.ground(door["x"], door["z"]) + 2.1 * up, door["z"], door["heading"], 1.35 * up)


# An up-and-over garage door with a Watch sticker on it.
static func _garage_door() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(3.1, 2.25, 0.14), Vector3(0.0, 1.12, 0.0), SuburbProps.WHITE)
	for n in 4:
		kit.box(Vector3(3.0, 0.06, 0.18), Vector3(0.0, 0.36 + 0.5 * float(n), 0.0), Color(0.66, 0.66, 0.62))
	kit.box(Vector3(0.8, 0.8, 0.2), Vector3(0.0, 1.35, 0.0), SuburbProps.HIVIS, Vector3(0.0, 0.0, PI * 0.25))
	kit.box(Vector3(0.5, 0.14, 0.24), Vector3(0.0, 1.35, 0.0), SuburbProps.HIVIS_ORANGE)
	return kit.build()
