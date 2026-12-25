class_name HellEchoes
extends BiomeHazard

# The dead of the earlier biomes, sent back up one at a time from 10:00.
# Brief: design/biomes/hell.md, section 4, "Echoes". Each is the other
# biome's own creature or hazard, borrowed:
#
#   every EVERY seconds, in turn:
#     the Bone Herd   one herd of the Plains's buffalo, stripped to bone, across the car's way
#     the Thorns      the Rainforest's walking trees, burning inside (from THORNS_FROM)
#   on every misfire of the Beat: the Subterranean zone's rock from the roof
#
# They hold off near the Terminus, and only one is out at a time.

const THORN := "hell_thorn"
const FROM := 600.0
const EVERY := 150.0
const THORNS_FROM := 1020.0
const THORNS_MORE := 1320.0
const HERD := 16
const HERD_FASTER := 1.25
const HERD_OUT := 125.0
const TERMINUS_CLEAR := 900.0
const THORNS_LAST := 75.0
const BONE := Color(0.78, 0.7, 0.62)

var lights: HellLights
var beat: HellBeat
var rock := Rockfall.new() # its own entry in Biome.hazards
var thorns := Rootwalker.walker(null) # its own entry in Biome.creatures
var herds_sent := 0 # for the tools
var thorns_sent := 0
var falls := 0

var _due := FROM
var _turn := 0
var _herd: PlainsHerds.Herd
var _trees: Array[EnemySystem.Enemy] = []
var _tree_time := 0.0
var _ribs: SimMath.InstanceBatch


func _init() -> void:
	thorns.id = THORN
	thorns.title = "Thorns"
	thorns.arrives_awake = true
	thorns.stats["scrap"] = 12.0
	thorns.fireflies_from = 1.0e9
	thorns.tree_mesh = _thorn_tree
	rock.tag = "roof_fall"


# A burnt trunk with the fire still in it, and thorns where its crown was.
static func _thorn_tree() -> ArrayMesh:
	var bark := Color(0.13, 0.1, 0.1)
	var fire := BiomeProps._self_lit(Color(1.0, 0.38, 0.07), 1.0)
	var kit := ModelKit.new()
	kit.cylinder(0.5, 0.95, 2.6, 7, Vector3(0.0, 1.3, 0.0), bark)
	kit.cylinder(0.3, 0.55, 1.5, 6, Vector3(0.12, 3.2, 0.0), bark, Vector3(0.0, 0.0, -0.14))
	for n in 5:
		var a := TAU * float(n) / 5.0
		kit.box(Vector3(0.13, 1.5, 0.16), Vector3(sin(a) * 0.37, 1.35 + 0.3 * float(n % 2), cos(a) * 0.37), fire, Vector3(0.0, a, 0.0))
	for n in 7:
		var a := TAU * float(n) / 7.0 + 0.3
		var up := 2.5 + 0.28 * float(n)
		var out := 1.35 - 0.09 * float(n)
		var tilt := Vector3(0.95, a, 0.0)
		kit.cylinder(0.07, 0.3, out * 1.7, 5, Vector3(sin(a) * out * 0.65, up + 0.45, cos(a) * out * 0.65), bark, tilt)
		for k in 2:
			var at := out * (0.7 + 0.45 * float(k))
			kit.cylinder(0.0, 0.22, 0.75, 4, Vector3(sin(a) * at, up + 0.6 + 0.4 * float(k), cos(a) * at), BONE, Vector3(-0.4, a + 0.6 * float(k), 0.0))
		kit.blob(0.16, Vector3(sin(a) * out * 1.3, up + 1.0, cos(a) * out * 1.3), fire)
	return kit.build()


func build(_ctx: BiomeContext) -> void:
	# What is left of a buffalo: a spine, ribs, a skull and its horns, worn
	# outside the hide.
	var kit := ModelKit.new()
	kit.box(Vector3(0.24, 0.24, 3.0), Vector3(0.0, 2.35, -0.2), BONE)
	for n in 6:
		var z := 0.95 - 0.42 * float(n)
		var wide := 1.95 - 0.07 * absf(float(n) - 1.5)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.16, 1.25, 0.2), Vector3(wide * 0.5 * side, 1.55, z), BONE, Vector3(0.0, 0.0, 0.14 * side))
			kit.box(Vector3(wide * 0.5, 0.16, 0.2), Vector3(wide * 0.25 * side, 2.2, z), BONE)
	kit.box(Vector3(0.8, 0.7, 1.0), Vector3(0.0, 1.75, 2.05), BONE)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.24, 0.2, 0.12), Vector3(0.22 * side, 1.85, 2.56), BiomeProps._self_lit(Color(1.0, 0.3, 0.06), 1.0))
		kit.box(Vector3(0.75, 0.2, 0.2), Vector3(0.7 * side, 2.1, 1.95), BONE, Vector3(0.0, 0.0, 0.5 * side))
	_ribs = add_batch(kit.build(), HERD + 4)


func enter(ctx: BiomeContext) -> void:
	# Its meshes take a third of a second: here, not when the first herd comes.
	PlainsHerds.shared(ctx)
	_due = FROM
	_turn = 0
	_herd = null
	_trees.clear()
	herds_sent = 0
	thorns_sent = 0
	falls = 0


func exit(ctx: BiomeContext) -> void:
	_end_herd(ctx)


func _end_herd(ctx: BiomeContext) -> void:
	if _herd != null and not _herd.removed:
		PlainsHerds.shared(ctx).remove_herd(_herd, ctx)
		PlainsHerds.shared(ctx).herds.erase(_herd)
	_herd = null


func _near_the_end(ctx: BiomeContext) -> bool:
	var pit := HellTerminus.centre()
	return ctx.distance_to_car(pit.x, pit.y) < TERMINUS_CLEAR


func update(_dt: float, ctx: BiomeContext) -> void:
	if beat.misfired and beat.struck and not _near_the_end(ctx):
		roof_falls(ctx)
	_run_herd(ctx)
	_run_thorns(ctx)
	if ctx.time < _due:
		return
	# A clock put forward by a test drive does not bring them all at once.
	while _due <= ctx.time:
		_due += EVERY
	if _near_the_end(ctx) or _herd != null or not _trees.is_empty():
		return
	_turn += 1
	if _turn % 2 == 0 and ctx.time >= THORNS_FROM:
		send_thorns(ctx)
	else:
		send_herd(ctx)


# Three to five rocks round where the car is going.
func roof_falls(ctx: BiomeContext) -> void:
	var car := ctx.car
	falls += 1
	rock.scatter(car.x + car.vx * 1.2, car.z + car.vz * 1.2, 3 + randi() % 3, 20.0, 5.0)


# From one side, to cross the car's way as the car gets there.
func send_herd(ctx: BiomeContext) -> void:
	var car := ctx.car
	var seconds := HERD_OUT / (PlainsHerds.STAMPEDE_SPEED * HERD_FASTER)
	var way := atan2(car.vx, car.vz) if car.speed > 4.0 else car.heading
	var side := 1.0 if randf() < 0.5 else -1.0
	var from := way + side * PI * randf_range(0.36, 0.5)
	var meet := Vector2(car.x + car.vx * seconds, car.z + car.vz * seconds)
	var at := meet + Vector2(sin(from), cos(from)) * HERD_OUT
	herds_sent += 1
	var herds := PlainsHerds.shared(ctx)
	_herd = herds.add_herd(ctx, at.x, at.y, HERD, from + PI, PlainsHerds.STAMPEDE, {"no_scrap": true, "bulls": 0.0, "abreast": 8, "tag": "hell_echo"})
	_herd.top_speed *= HERD_FASTER
	ctx.audio.play(HellSounds.DRONE, 0.5, 0.7)


func _run_herd(ctx: BiomeContext) -> void:
	if _herd == null:
		return
	var away := ctx.distance_to_car(_herd.x, _herd.z)
	var over := _herd.state == PlainsHerds.SPENT or _herd.state == PlainsHerds.GRAZE or _herd.age > 5.0 and away > 170.0
	if _herd.removed or _herd.alive <= 0 or over:
		for i in _herd.n:
			var e := _herd.real[i]
			if e != null:
				ctx.dust(e.x, e.z, 1.5, 6, 2.0)
		_end_herd(ctx)
		return
	if _herd.state == PlainsHerds.STAMPEDE:
		_herd.top_speed = PlainsHerds.STAMPEDE_SPEED * HERD_FASTER


func send_thorns(ctx: BiomeContext) -> void:
	var count := 4 if ctx.time >= THORNS_MORE else 2
	_tree_time = ctx.time
	thorns_sent += count
	for n in count:
		var at := ctx.point_ahead(75.0 + 14.0 * float(n), (24.0 + 6.0 * float(n / 2)) * (1.0 if n % 2 == 0 else -1.0))
		if Lava.depth(at.x, at.y) > 0.0:
			continue
		var e := ctx.spawn(THORN, at.x, at.y)
		if e != null:
			_trees.append(e)
			ctx.ring(at.x, at.y, 5.0)
			ctx.dust(at.x, at.y, 2.0, 10, 4.0)


func _run_thorns(ctx: BiomeContext) -> void:
	for n in range(_trees.size() - 1, -1, -1):
		var e := _trees[n]
		if e.life != EnemySystem.LIFE_ACTIVE:
			_trees.remove_at(n)
		elif ctx.distance_to_car(e.x, e.z) > 150.0 or ctx.time - _tree_time > THORNS_LAST:
			ctx.dust(e.x, e.z, 2.0, 8, 3.0)
			ctx.dismiss(e)
			_trees.remove_at(n)


func draw_rolls_dice() -> bool:
	return true


func draw(time_s: float, ctx: BiomeContext) -> void:
	for e in _trees:
		if e.life == EnemySystem.LIFE_ACTIVE and SimMath.in_view(e.x, e.z, 8.0):
			var y := ctx.ground(e.x, e.z)
			var flicker := 0.8 + 0.25 * sin(time_s * 9.0 + e.sway_phase)
			lights.glow(e.x, y + 2.4, e.z, Color(1.0, 0.34, 0.07) * flicker, 5.0)
			lights.pool(e.x, e.z, 7.0, Color(0.8, 0.2, 0.05) * (0.5 * flicker))
	if _herd == null or _herd.removed:
		return
	for i in _herd.n:
		if _herd.live[i] == 0:
			continue
		var at := _herd.slot_at(i)
		var heading := _herd.heading
		var phase := _herd.luck[i] * TAU + _herd.age * 9.0
		var e := _herd.real[i]
		if e != null:
			at = Vector2(e.x, e.z)
			heading = e.heading
			phase = e.mon_phase
		if not SimMath.in_view(at.x, at.y, 4.0):
			continue
		var y := ctx.ground(at.x, at.y)
		_ribs.push(at.x, y + absf(sin(phase)) * 0.28, at.y, heading, sin(phase * 2.0 + 0.6) * 0.1, sin(phase) * 0.04)
		lights.glow(at.x, y + 1.5, at.y, Color(1.0, 0.3, 0.06) * 0.5, 2.8)
		if randf() < 0.12:
			ctx.smoke.emit(SmokeSystem.PUFF_DUST, at.x, y + 0.5, at.y, 0.0, 1.2, 0.0, 0.7, 1.4, 0.8, 0.6, 0.1)
