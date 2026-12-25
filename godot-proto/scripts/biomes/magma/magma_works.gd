class_name MagmaWorks
extends BiomeHazard

# What the company left in the Magma: pump pads with their houses, gauge
# towers, coolant drums, ore tubs on the bank, and the pour houses at the
# depots. Also the ground's own vents, the fumaroles.
#
# Where they stand comes from Lava (pads, gauges) and from the chunk, so the
# same place looks the same every time. The meshes with colliders are laid
# with the chunks (lay_out, place); what moves is drawn from draw(): the
# lamps, the drums that can still be broken, the vents.
#
# Gauge towers. Six lamps in a column: one is lit from 0:00 and one more at
# each surge. The next to light flickers for its last minute. At 30:00 all six
# flash red. Count the lamps: that is the stage.
#
# A fumarole is live only while its own spot is hot ground or skin:
#
#   REST --VENT_CYCLE less the warning--> WARN (a ring closes) --VENT_WARN--> JET --VENT_JET--> REST
#
# all read off the round clock and the vent's own phase; no state is kept.

const P := "magma_"
const PUMP := P + "pump"
const DEAD_PUMP := P + "dead_pump"
const GAUGE := P + "gauge"
const PIPE := P + "pipe"
const TUB := P + "tub"
const POUR := P + "pour" # a pour house's casting floor

const STEEL := Color(0.36, 0.38, 0.42)
const STEEL_DARK := Color(0.2, 0.21, 0.24)
const LAGGING := Color(0.68, 0.72, 0.76)
const RIME := Color(0.8, 0.9, 0.96)
const RUST := Color(0.36, 0.19, 0.13)
const DRUM_BLUE := Color(0.16, 0.42, 0.75)
const LAMP_COLORS: Array[Color] = [
	Color(1.5, 1.6, 1.7), Color(1.5, 1.6, 1.7), Color(2.0, 1.1, 0.2), Color(2.0, 1.1, 0.2), Color(2.2, 0.25, 0.12), Color(2.2, 0.25, 0.12),
]
const LAMP_OUT := Color(0.09, 0.08, 0.09)
const STAGE_AT: Array[float] = [0.0, 540.0, 840.0, 1020.0, 1620.0, 1800.0]
const GAUGE_TOP := 6.9
const LAMP_GAP := 0.72

const PIPE_EVERY := 40.0
const CLEAR_OF_PATH := 12.0
const DRUM_REACH := 1.9
const DRUM_CLOUD := 5.0
const DRUM_SCRAP := 3.0

const VENT_CYCLE := 7.0
const VENT_WARN := 2.0
const VENT_JET := 2.5
const VENT_RADIUS := 4.0
const VENT_DAMAGE := 6.0
const VENT_RANGE := 90.0

var _lamps: SimMath.InstanceBatch
var _drum_batch: SimMath.InstanceBatch
var _vent_batch: SimMath.InstanceBatch
var _broken := {} # drums broken this round, by Vector2i of where they stood
var _vents: Array[Vector3] = [] # near the car: (x, z, phase)
var _drums: Array[Vector2] = []
var _look_again := 0.0
var _puffs := 0.0


static func meshes() -> Dictionary:
	return {
		PUMP: _pump(false), DEAD_PUMP: _pump(true), GAUGE: _gauge(), PIPE: _pipe(), TUB: _tub(), POUR: _pour(),
	}


# A squat pump house: a lagged main in and out, a flywheel, a vent of mist.
static func _pump(dead: bool) -> ArrayMesh:
	var wall := STEEL_DARK if dead else STEEL
	var lag := RUST if dead else LAGGING
	var frost := STEEL_DARK if dead else RIME
	var kit := ModelKit.new()
	kit.cylinder(7.0, 7.8, 3.2, 10, Vector3(0.0, 1.6, 0.0), wall)
	kit.cylinder(4.6, 7.2, 1.3, 10, Vector3(0.0, 3.8, 0.0), STEEL_DARK)
	kit.cylinder(1.5, 1.5, 9.4, 8, Vector3(0.0, 0.9, 0.0), lag, Vector3(0.0, 0.0, PI * 0.5))
	for side: float in [-1.0, 1.0]:
		kit.cylinder(1.9, 1.9, 0.5, 8, Vector3(3.9 * side, 0.9, 0.0), frost, Vector3(0.0, 0.0, PI * 0.5))
	kit.cylinder(3.2, 3.2, 0.35, 12, Vector3(0.0, 4.9, 0.2), STEEL)
	kit.cylinder(0.7, 0.7, 1.4, 6, Vector3(0.0, 4.9, 0.2), STEEL_DARK)
	kit.box(Vector3(1.6, 0.9, 0.12), Vector3(0.0, 2.2, -3.75), Color(0.12, 0.1, 0.1) if dead else BiomeProps._self_lit(Color(0.5, 0.85, 1.0), 0.6))
	return kit.build()


static func _gauge() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(1.5, 1.9, 0.6, 6, Vector3(0.0, 0.3, 0.0), STEEL_DARK)
	kit.cylinder(0.34, 0.46, GAUGE_TOP + 0.4, 6, Vector3(0.0, (GAUGE_TOP + 0.4) * 0.5, 0.0), STEEL)
	kit.box(Vector3(0.95, LAMP_GAP * 6.0 + 0.4, 0.3), Vector3(0.0, GAUGE_TOP - LAMP_GAP * 2.5, 0.1), STEEL_DARK)
	kit.box(Vector3(1.3, 0.14, 1.0), Vector3(0.0, GAUGE_TOP + 0.62, -0.15), STEEL)
	return kit.build()


# The coolant main coming up through the shoulder of the road.
static func _pipe() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.75, 0.75, 5.0, 7, Vector3(0.0, 0.18, 0.0), LAGGING, Vector3(PI * 0.5, 0.0, 0.0))
	for at: float in [-2.0, 0.0, 2.0]:
		kit.cylinder(0.92, 0.92, 0.22, 7, Vector3(0.0, 0.18, at), RIME, Vector3(PI * 0.5, 0.0, 0.0))
	return kit.build()


static func _tub() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(1.7, 1.0, 2.5), Vector3(0.0, 1.0, 0.0), RUST)
	kit.box(Vector3(1.9, 0.16, 2.7), Vector3(0.0, 1.55, 0.0), STEEL_DARK)
	kit.blob(0.75, Vector3(0.0, 1.55, 0.0), Color(0.2, 0.18, 0.18), Vector3(1.0, 0.5, 1.5), 0.3, 71, 1)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.8, 0.8]:
			kit.cylinder(0.6, 0.6, 0.18, 8, Vector3(x, 0.32, z), STEEL_DARK, Vector3(0.0, 0.0, PI * 0.5))
	return kit.build()


# The casting floor of a pour house: rows of ingot moulds, the last few still
# glowing, and a stack of cold ingots.
static func _pour() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(7.0, 0.3, 5.0), Vector3(0.0, 0.15, 0.0), STEEL_DARK)
	for n in 5:
		var x := (float(n) - 2.0) * 1.3
		kit.box(Vector3(0.9, 0.5, 2.4), Vector3(x, 0.5, -0.9), RUST)
		kit.box(Vector3(0.6, 0.08, 2.0), Vector3(x, 0.76, -0.9), BiomeProps._self_lit(Color(1.0, 0.5, 0.12), 0.9 - 0.2 * float(n)))
	for n in 6:
		kit.box(Vector3(1.8, 0.4, 0.6), Vector3(-2.0 + 2.0 * float(n % 3), 0.5 + 0.42 * float(n / 3), 1.5), STEEL)
	return kit.build()


# A kiln hut, 6 m across: a beehive of brick with a dead mouth. It stands in
# for the ruins' shack (BiomeProps).
static func kiln(kit: ModelKit) -> ArrayMesh:
	var brick := Color(0.36, 0.27, 0.22)
	kit.cylinder(4.6, 6.4, 2.6, 9, Vector3(0.0, 1.3, 0.0), brick)
	kit.cylinder(1.7, 4.7, 2.0, 9, Vector3(0.0, 3.6, 0.0), brick.darkened(0.12))
	kit.cylinder(1.5, 1.5, 1.2, 7, Vector3(0.0, 5.0, 0.0), STEEL_DARK)
	kit.box(Vector3(1.7, 1.7, 0.5), Vector3(0.0, 1.0, 2.95), BiomeProps._self_lit(Color(0.9, 0.3, 0.08), 0.4))
	return kit.build()


# A coolant branch pipe standing broken out of the rock: the biome's dead tree.
static func stanchion(kit: ModelKit) -> ArrayMesh:
	kit.cylinder(0.5, 0.6, 3.2, 6, Vector3(0.0, 1.4, 0.0), LAGGING.darkened(0.25), Vector3(0.0, 0.0, 0.06))
	for y: float in [0.5, 1.6, 2.7]:
		kit.cylinder(0.72, 0.72, 0.2, 6, Vector3(-0.02 * y, y, 0.0), STEEL_DARK)
	kit.cylinder(0.4, 0.5, 1.5, 6, Vector3(0.55, 2.8, 0.0), RUST, Vector3(0.0, 0.0, -1.2))
	kit.cylinder(0.32, 0.4, 1.2, 6, Vector3(-0.5, 2.1, 0.2), STEEL, Vector3(0.3, 0.0, 1.0))
	kit.cylinder(1.4, 1.8, 0.3, 7, Vector3(0.0, 0.05, 0.0), STEEL_DARK)
	return kit.build()


# --- laid with the chunks ---

static func lay_out(layout: ChunkLayout) -> void:
	Lava.ensure()
	layout.chunk.path_clear = CLEAR_OF_PATH
	# Late islands have cover and drift gates; lake beds are clear, so a lake
	# reads as a lake.
	if layout.height > 1.0:
		layout.scatter_min = 2
		layout.scatter_max = 5
	elif layout.height < -1.0:
		layout.scatter_min = 0
		layout.scatter_max = 1
		layout.gate_chance *= 0.3
	if layout.height < 1.5:
		layout.ruins_chance = 0.0
	for pad in Lava.pads:
		if absf(pad.x - layout.x0 - 32.0) > 90.0 or absf(pad.y - layout.z0 - 32.0) > 90.0:
			continue
		layout.reserve(pad.x, pad.y, Lava.PAD_RADIUS)
		# The house stands on the pad's far edge from the road.
		var at := pump_spot(pad)
		if layout.inside(at.x, at.y):
			layout.add_mesh(DEAD_PUMP if pad.z > 0.5 else PUMP, SimMath.sim_transform(at.x, DesertTerrain.ground_height(at.x, at.y) - 0.3, at.y, at.z))
			layout.add_collider(at.x, at.y, 4.0)
	for depot in Route.depot_sites():
		var floor_at := Vector2(depot.x, depot.y - 22.0)
		if layout.inside(floor_at.x, floor_at.y):
			layout.add_mesh(POUR, SimMath.sim_transform(floor_at.x, DesertTerrain.ground_height(floor_at.x, floor_at.y), floor_at.y, 0.0))
			layout.add_collider(floor_at.x, floor_at.y, 2.6)
	for gauge in Lava.gauges:
		if layout.inside(gauge.x, gauge.y):
			layout.add_mesh(GAUGE, SimMath.sim_transform(gauge.x, DesertTerrain.ground_height(gauge.x, gauge.y) - 0.2, gauge.y, PI))
			layout.add_collider(gauge.x, gauge.y, 0.7)
			layout.reserve(gauge.x, gauge.y, 3.0)


static func pump_spot(pad: Vector4) -> Vector3:
	var on := Route.path_at(pad.w)
	var ox := pad.x - on.x
	var oz := pad.y - on.y
	var length := maxf(0.1, sqrt(ox * ox + oz * oz))
	return Vector3(pad.x + ox / length * 12.0, pad.y + oz / length * 12.0, on.z + PI * 0.5)


# The drums on a pad: none to two of them, on the side away from the house.
static func _drums_on(pad: Vector4) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if pad.z > 0.5:
		return out
	var count := int(SimMath.hash2(int(pad.w), 17) * 3.0)
	for n in count:
		var angle := SimMath.hash2(int(pad.w), 31 + n) * TAU
		out.append(Vector2(pad.x + sin(angle) * 8.0, pad.y + cos(angle) * 8.0))
	return out


# --- what moves ---

func build(_ctx: BiomeContext) -> void:
	var lamp := SphereMesh.new()
	lamp.radius = 0.3
	lamp.height = 0.6
	lamp.radial_segments = 8
	lamp.rings = 4
	_lamps = add_batch(LavaTide._white(lamp), 96, true, true)
	var kit := ModelKit.new()
	kit.cylinder(1.15, 1.15, 1.5, 9, Vector3(0.0, 0.75, 0.0), DRUM_BLUE)
	kit.cylinder(1.22, 1.22, 0.14, 9, Vector3(0.0, 0.45, 0.0), RIME)
	kit.cylinder(1.22, 1.22, 0.14, 9, Vector3(0.0, 1.05, 0.0), RIME)
	_drum_batch = add_batch(kit.build(), 12)
	kit = ModelKit.new()
	kit.cylinder(1.3, 2.6, 0.7, 7, Vector3(0.0, 0.25, 0.0), Color(0.24, 0.2, 0.2))
	kit.cylinder(0.8, 0.8, 0.1, 7, Vector3(0.0, 0.62, 0.0), Color(0.95, 0.45, 0.14))
	_vent_batch = add_batch(kit.build(), 24)


func enter(ctx: BiomeContext) -> void:
	if ctx.time < 1.0:
		_broken.clear()
	_look_again = 0.0


func update(dt: float, ctx: BiomeContext) -> void:
	_look_again -= dt
	if _look_again <= 0.0:
		_look_again = 0.5
		_look_round(ctx)
	for drum in _drums:
		var hit := ctx.distance_to_car(drum.x, drum.y) < DRUM_REACH
		if not hit and ctx.car.speed > 0.0:
			hit = ctx.enemies.first_within(drum.x, drum.y, 0.2) != null
		if hit:
			break_drum(drum, ctx)
			break
	_update_vents(dt, ctx)


func _look_round(ctx: BiomeContext) -> void:
	_drums.clear()
	_vents.clear()
	var car := ctx.car
	for pad in Lava.pads:
		if absf(pad.x - car.x) < 110.0 and absf(pad.y - car.z) < 110.0:
			for drum in _drums_on(pad):
				if not _broken.has(Vector2i(drum)):
					_drums.append(drum)
	for depot in Route.depot_sites():
		if absf(depot.x - car.x) < 110.0 and absf(depot.y - car.z) < 110.0:
			for n in 2:
				var at := Vector2(depot.x - 16.0 + 32.0 * float(n), depot.y - 15.0)
				if not _broken.has(Vector2i(at)):
					_drums.append(at)
	# One vent for about every three chunks, on ground the shore reaches late.
	var size := DesertTerrain.CHUNK_SIZE
	var cx := int(floor(car.x / size))
	var cz := int(floor(car.z / size))
	var origin := Route.round_origin()
	for ix in range(cx - 2, cx + 3):
		for iz in range(cz - 2, cz + 3):
			var hx := ix + int(origin.x / size)
			if SimMath.hash2(hx * 5 + 2, iz * 3 + 7) > 0.42:
				continue
			var x := (float(ix) + 0.15 + 0.7 * SimMath.hash2(hx, iz * 11 + 5)) * size
			var z := (float(iz) + 0.15 + 0.7 * SimMath.hash2(hx * 13 + 1, iz)) * size
			var h := DesertTerrain.ground_height(x, z)
			if h < -1.5 or h > 0.5 or Route.path_distance(x, z) < 14.0 or ctx.distance_to_car(x, z) > VENT_RANGE:
				continue
			if Route.near_outpost(x, z, 10.0) or Rails.near_track(x, z, 9.0) or Rails.near_depot(x, z, 6.0):
				continue
			_vents.append(Vector3(x, z, SimMath.hash2(hx * 3, iz * 17) * VENT_CYCLE))


# A coolant drum goes up: its scrap, and a cloud of Frost smoke for four seconds.
func break_drum(drum: Vector2, ctx: BiomeContext) -> void:
	_broken[Vector2i(drum)] = true
	_drums.erase(drum)
	ctx.ring(drum.x, drum.y, DRUM_CLOUD)
	ctx.audio.crunch(0.5, ctx.loudness(drum.x, drum.y))
	ctx.drop_scrap(drum.x, drum.y, 2, DRUM_SCRAP)
	for i in 26:
		var a := randf() * TAU
		var r := sqrt(randf()) * DRUM_CLOUD * 0.7
		var x := drum.x + sin(a) * r
		var z := drum.y + cos(a) * r
		ctx.smoke.emit(
			SmokeMixtures.COMP_COOLANT + 1, x, ctx.ground(x, z) + 0.6, z, sin(a) * 2.0, randf_range(0.5, 1.6), cos(a) * 2.0,
			1.3, 1.1, randf_range(3.2, 4.4), 0.9, 0.0,
		)
	for n in 6:
		var a := TAU * float(n) / 6.0
		Lava.add_frost(drum.x + sin(a) * 3.0, drum.y + cos(a) * 3.0, 3.0, 5.0)


func on_blast(x: float, z: float, radius: float, ctx: BiomeContext) -> void:
	for drum: Vector2 in _drums.duplicate():
		if (drum.x - x) * (drum.x - x) + (drum.y - z) * (drum.y - z) < (radius + 1.0) * (radius + 1.0):
			break_drum(drum, ctx)


# Where a vent is in its cycle: under 0 it rests, 0 to 1 it warns, over 1 it jets.
static func _vent_phase(vent: Vector3, time_s: float) -> float:
	var t := fposmod(time_s + vent.z, VENT_CYCLE)
	if t < VENT_WARN:
		return t / VENT_WARN
	if t < VENT_WARN + VENT_JET:
		return 1.0 + (t - VENT_WARN) / VENT_JET
	return -1.0


# Every vent on screen goes off at once in a surge.
var all_at_once := 0.0


func _update_vents(dt: float, ctx: BiomeContext) -> void:
	all_at_once = maxf(0.0, all_at_once - dt)
	_puffs += dt * 18.0
	var puffs := int(_puffs)
	_puffs -= float(puffs)
	for vent in _vents:
		var band := Lava.band(vent.x, vent.y)
		if band != Lava.HOT and band != Lava.SKIN:
			continue
		var phase := _vent_phase(vent, ctx.time)
		if all_at_once > 0.0:
			phase = 1.5
		if phase < 1.0:
			continue
		if ctx.distance_to_car(vent.x, vent.y) < VENT_RADIUS:
			ctx.burn_car(VENT_DAMAGE * dt, "steam", true)
		if not SimMath.in_view(vent.x, vent.y, 12.0):
			continue
		for _n in puffs:
			var a := randf() * TAU
			var r := randf() * VENT_RADIUS * 0.6
			var x := vent.x + sin(a) * r
			var z := vent.y + cos(a) * r
			ctx.smoke.emit(
				SmokeSystem.PUFF_STEAM, x, ctx.ground(x, z) + 0.4, z, sin(a) * 2.4, randf_range(5.0, 10.0), cos(a) * 2.4,
				0.9, 1.5, randf_range(3.0, 5.0), 0.7, 0.8,
			)


func draw(time_s: float, ctx: BiomeContext) -> void:
	var stage := Lava.stage(ctx.time)
	var next := STAGE_AT[stage] - ctx.time if stage < STAGE_AT.size() else INF
	for gauge in Lava.gauges:
		if not SimMath.in_view(gauge.x, gauge.y, 10.0):
			continue
		var ground := ctx.ground(gauge.x, gauge.y) - 0.2
		for n in 6:
			var lit := n < stage
			if n == stage and next < 60.0:
				lit = sin(time_s * (7.0 + 9.0 * (1.0 - next / 60.0)) + gauge.x) > 0.1
			var color := LAMP_COLORS[n]
			if stage >= 6:
				lit = sin(time_s * 8.0) > 0.0
				color = LAMP_COLORS[5]
			# From the bottom up, on the face the camera sees.
			_lamps.push(gauge.x, ground + GAUGE_TOP - LAMP_GAP * float(5 - n), gauge.y - 0.34)
			_lamps.tint(color if lit else LAMP_OUT)
	for drum in _drums:
		if SimMath.in_view(drum.x, drum.y, 4.0):
			_drum_batch.push(drum.x, ctx.ground(drum.x, drum.y), drum.y)
	for vent in _vents:
		if not SimMath.in_view(vent.x, vent.y, 6.0):
			continue
		var band := Lava.band(vent.x, vent.y)
		if band == Lava.OPEN:
			continue
		_vent_batch.push(vent.x, ctx.ground(vent.x, vent.y), vent.y)
		if band == Lava.COOL:
			continue
		var phase := _vent_phase(vent, ctx.time)
		if phase >= 0.0 and phase < 1.0:
			ctx.mark(vent.x, vent.y, VENT_RADIUS, 1.0 - phase, Color(0.95, 0.97, 1.0))
