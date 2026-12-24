extends Garage

# The Tapping Floor: a casting house where the mine track leaves the mines,
# kept by Jubilee "Jube" Tamm, First Tapper and bookmaker.
# See design/biomes/magma.md, section 8.
#
# A round room of buff firebrick rising into a dome like the inside of a kiln,
# with an iron-ringed hole at the top for the smoke. The car stands in the
# middle on the casting bed, a disc of black sand, and a gutter of slag runs
# in a ring around it. A ladle hangs from the crane behind the car, swaying,
# and drops a spark now and then. Round the wall, clockwise from the way out:
# the weighbridge dial, the quench trough, the tote board and the telegraph,
# the moulds; the way in from the mine; then ingots, tongs and aprons, the
# mouth of the furnace next door, and the bell. While the car is paid for, the
# big mould beside it fills. Ahead the rails run out along the embankment,
# glowing, after a Ladle Train.

const FIREBRICK := Color(0.6, 0.47, 0.33)
const GLAZED := Color(0.36, 0.22, 0.14)
const SOOT := Color(0.09, 0.07, 0.065)
const IRON := Color(0.15, 0.14, 0.145)
const IRON_WORN := Color(0.31, 0.29, 0.29)
const PLATE := Color(0.19, 0.175, 0.17)
const SAND := Color(0.085, 0.078, 0.082)
const BRASS := Color("#b98a3e")
const LEATHER := Color("#6a4028")
const WOOD := Color("#54392a")
const BONE := Color("#d8c6a4")
const COBALT := Color(0.1, 0.24, 1.0)
const MOLTEN := Color(1.0, 0.45, 0.12)
const MOLTEN_CORE := Color(1.0, 0.74, 0.4)
const HOT_RED := Color(0.8, 0.2, 0.08)
const LADLE_LIGHT := Color(1.0, 0.66, 0.38)
const GUTTER_LIGHT := Color(1.0, 0.36, 0.1)
const HALF_PI := PI * 0.5

const SIDES := 16
const RADIUS := 8.0
const WALL_TOP := 4.4
const WALL_DEPTH := 0.45
const DOME_RISE := 3.7
const EYE_RADIUS := 1.5 # the hole the smoke goes out of
const TIERS := 9
const ARCH_HALF := 2.4
const ARCH_SPRING := 1.5
const BED_RADIUS := 3.5
const BED_TOP := 0.08
const GUTTER_OUT := 4.1
const LADLE := Vector3(1.9, 0.0, -2.9)
const CRANE_TOP := 6.0
const BIG_MOULD := Vector3(4.95, 0.0, 0.95)
const TRACK_AT := 0.72
const SPARK_EVERY := 3.7

var _side := {} # 1 to 7 and 9 to 15 -> GarageWall: the sides, clockwise from ahead
var _ladle: Node3D
var _spark: Node3D
var _slag: Node3D
var _fill: Node3D
var _scrap: Node3D
var _train: Node3D
var _pour: Tween
var _seconds := 0.0


func _build() -> void:
	camera_home = {"yaw_deg": 322.0, "tilt_deg": 7.5, "distance": 9.2}
	camera_limits = {"min_distance": 5.6, "max_distance": 9.8, "min_tilt_deg": 3.0, "max_tilt_deg": 50.0}

	outside("magma", {"sun_yaw_deg": 352.0, "sun_elevation_deg": 7.0})
	_light_the_lake()
	ambience(Color(0.1, 0.075, 0.095))

	_kiln()
	_bed()
	park_at(Vector3(0.0, BED_TOP, 0.0))
	car_entry = Vector3(0.0, 0.0, -18.5)
	car_exit = Vector3(0.0, 0.0, 22.5)

	_crane()
	_tote_board(_side[5])
	_quench(_side[4])
	_moulds()
	_big_mould()
	_weighbridge(_side[2])
	_ingots(_side[9])
	_tongs(_side[10])
	_furnace(_side[11])
	_bell(_side[13])
	_goggles(_side[6])
	_hoists()
	_mine_road()
	_embankment()

	# The ladle and the crane's glow from above, the gutter from below.
	_spot(Vector3(-2.6, 6.6, 3.4), Vector3(0.2, 0.3, 0.0), LADLE_LIGHT, {"shadow": true}, 7.0, 15.0, 42.0)
	lamp(LADLE + Vector3(0.0, 3.9, 0.2), LADLE_LIGHT, 2.3, 8.5)
	for around: float in [70.0, 185.0, 305.0]:
		lamp(_spot_at(around, 4.1, 0.45), GUTTER_LIGHT, 1.5, 5.2)
	flicker(lamp(_spot_at(258.75, 6.3, 1.5), Color(1.0, 0.45, 0.14), 2.2, 6.5))
	lamp(_spot_at(130.0, 6.0, 1.9), LADLE_LIGHT, 1.1, 4.8)

	GarageAir.shaft(self, Vector3(0.0, WALL_TOP + DOME_RISE + 0.3, 0.0), Vector3(EYE_RADIUS * 0.7, 0.0, 0.0), Vector3(0.0, 0.0, EYE_RADIUS * 0.7), Vector3.DOWN, {"color": Color(1.0, 0.5, 0.25), "strength": 0.02, "fade": 0.3})
	GarageAir.dust(self, Vector3(0.0, 2.2, 0.0), Vector3(10.0, 4.0, 10.0), 46, {"color": Color(1.0, 0.5, 0.18), "size": 0.022, "drift": 0.22})


func _process(delta: float) -> void:
	super(delta)
	_seconds += delta
	if _ladle == null:
		return
	_ladle.rotation.z = 0.022 * sin(_seconds * 1.15)
	_ladle.rotation.x = 0.015 * sin(_seconds * 0.87 + 1.0)
	_slag.rotation.y = -_seconds * 0.05
	# A spark off the lip, that dies on the sand.
	var beat := fmod(_seconds, SPARK_EVERY)
	var fallen := 2.55 - 4.9 * beat * beat
	_spark.visible = beat < 1.1
	_spark.position = to_godot(Vector3(LADLE.x - 0.6 - 0.15 * beat, maxf(fallen, BED_TOP + 0.02), LADLE.z + 0.55))
	_spark.scale = Vector3.ONE * (1.0 if fallen > BED_TOP else clampf((1.1 - beat) * 2.4, 0.01, 1.0))
	# The Ladle Train, getting smaller.
	_train.position = to_godot(Vector3(0.0, 0.0, minf(46.0 + _seconds * 1.6, 128.0)))


# The bed and the plates over the gutter stand a little proud of the ground.
func car_moved(car: Node3D, at: Vector3) -> void:
	car.position.y = BED_TOP * (1.0 - smoothstep(9.0, 12.0, absf(at.z)))


func stage_changed(stage: String) -> void:
	if _fill == null:
		return
	if stage == "paying":
		# What comes off the car goes into the mould and under.
		if _pour != null:
			_pour.kill()
		_pour = create_tween().set_parallel()
		_pour.tween_property(_fill, "position:y", 0.09, 2.6).set_trans(Tween.TRANS_SINE)
		_pour.tween_property(_scrap, "position:y", -0.75, 2.6).set_delay(0.7).set_trans(Tween.TRANS_SINE)
	elif stage == "arriving" or stage == "talking":
		_fill.position.y = -0.42
		_scrap.position.y = -0.12


# --- Helpers --------------------------------------------------------------

# A spot `out` metres from the middle of the room, at an angle as the camera's.
static func _spot_at(around_deg: float, out: float, up: float = 0.0) -> Vector3:
	return Vector3(sin(deg_to_rad(around_deg)) * out, up, cos(deg_to_rad(around_deg)) * out)


static func _corner(index: int) -> Vector2:
	var around := TAU * float(index) / float(SIDES)
	return Vector2(sin(around), cos(around)) * RADIUS


static func _varied(color: Color, pick: int, amount: float) -> Color:
	var shade := (SimMath.hash2(pick, 1) - 0.5) * 2.0 * amount
	var tone := color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
	tone.a = color.a
	return tone


static func _rod(kit: ModelKit, from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var way := to - from
	var length := way.length()
	kit.box(Vector3(thickness, thickness, length), (from + to) * 0.5, color, Vector3(-asin(way.y / length), atan2(way.x, way.z), 0.0))


static func _chain(kit: ModelKit, from: Vector3, length: float, color: Color) -> void:
	for link in int(length / 0.12):
		var wide := link % 2 == 0
		kit.box(Vector3(0.075 if wide else 0.03, 0.14, 0.03 if wide else 0.075), from - Vector3(0.0, 0.06 + 0.12 * float(link), 0.0), color)


# Molten or red-hot metal: a glow kept low enough to hold its colour, where a
# full one burns out to flat yellow or red.
static func _hot(color: Color, strength: float) -> Color:
	return Garage.glow(color, strength * (0.58 if color.g > 0.6 else 0.46))


# How hot metal looks as it cools: 0 just poured, 1 black.
static func _cooling(cold: float) -> Color:
	if cold < 0.5:
		return _hot(MOLTEN.lerp(HOT_RED, cold * 2.0), 0.95 - 0.5 * cold)
	return _hot(HOT_RED.lerp(IRON.lightened(0.06), (cold - 0.5) * 2.0), 0.7 * (1.0 - cold) * 2.0 * 0.7)


# --- The kiln -----------------------------------------------------------------

func _kiln() -> void:
	floor_slab(Vector2(0.0, 0.0), Vector2(RADIUS * 2.0 + 5.0, RADIUS * 2.0 + 1.0), PLATE)
	var chord := 2.0 * RADIUS * sin(PI / float(SIDES))
	for i in range(1, SIDES - 1):
		if i == 7 or i == 8:
			continue
		# Sides 1 to 6 are on the right and 9 to 14 on the left; the ways out
		# and in each take the place of two.
		var number := i
		_side[number] = wall_from(_brick_wall(chord, i, false), _corner(i), _corner(i + 1), WALL_TOP)
	var gate := 2.0 * RADIUS * sin(TAU / float(SIDES))
	walls["front"] = wall_from(_brick_wall(gate, 40, true), _corner(SIDES - 1), _corner(1), WALL_TOP)
	walls["back"] = wall_from(_brick_wall(gate, 41, true), _corner(7), _corner(9), WALL_TOP)

	# The dome, a gore to each side. A gore goes when the camera is outside it.
	for i in SIDES:
		var middle := TAU * (float(i) + 0.5) / float(SIDES)
		var kit := ModelKit.new()
		var way := Vector3(sin(middle), 0.0, cos(middle))
		var across := Vector3(cos(middle), 0.0, -sin(middle))
		for tier in TIERS:
			var low := _dome(float(tier) / float(TIERS))
			var high := _dome(float(tier + 1) / float(TIERS))
			var at := (low + high) * 0.5
			var slope := atan2(high.y - low.y, low.x - high.x)
			var tall := low.distance_to(high) + 0.02
			var wide := 2.0 * maxf(at.x, 0.2) * tan(PI / float(SIDES)) + 0.05
			var bricks := maxi(1, int(round(wide / 0.62)))
			for brick in bricks:
				var pick := i * 131 + tier * 17 + brick * 7
				var shade := float(tier) / float(TIERS)
				var tone := _varied(FIREBRICK.lerp(GLAZED, 0.25 + 0.5 * SimMath.hash2(pick, 3)).lerp(SOOT, 0.75 * shade * shade), pick, 0.12)
				var step := wide / float(bricks)
				var x := -wide * 0.5 + step * (float(brick) + 0.5)
				kit.box(Vector3(step - 0.015, tall - 0.015, 0.3 + 0.08 * SimMath.hash2(pick, 4)), way * (at.x + 0.15) + across * x + Vector3.UP * at.y, tone, Vector3(-(HALF_PI - slope), middle, 0.0))
		# An iron band round the foot of the dome.
		kit.box(Vector3(2.0 * RADIUS * tan(PI / float(SIDES)), 0.22, 0.16), way * (RADIUS * cos(PI / float(SIDES)) - 0.06) + Vector3.UP * WALL_TOP, IRON_WORN.darkened(0.2), Vector3(0.0, middle, 0.0))
		var foot := way * RADIUS + Vector3.UP * WALL_TOP
		piece(kit.build(), foot, Vector3(-way.x * DOME_RISE, -(RADIUS - EYE_RADIUS), -way.z * DOME_RISE))

	var ring := ModelKit.new()
	for i in 20:
		var around := TAU * float(i) / 20.0
		ring.box(Vector3(TAU * EYE_RADIUS / 20.0 + 0.05, 0.4, 0.16), Vector3(sin(around) * EYE_RADIUS, WALL_TOP + DOME_RISE + 0.05, cos(around) * EYE_RADIUS), IRON_WORN if i % 5 != 0 else IRON_WORN.lightened(0.2), Vector3(0.0, around, 0.0))
	piece(ring.build(), Vector3(0.0, WALL_TOP + DOME_RISE - 0.8, 0.0), Vector3.DOWN)


# Radius and height of the dome's inner face, from its foot (0) to its eye (1).
static func _dome(share: float) -> Vector2:
	var angle := share * HALF_PI
	return Vector2(EYE_RADIUS + (RADIUS * 1.0 - EYE_RADIUS) * cos(angle), WALL_TOP + DOME_RISE * sin(angle))


# One side, in wall space: courses of firebrick glazed brown in patches where
# the heat has got at them, sooted at the foot; with an arch in it for a gate.
func _brick_wall(length: float, wall_seed: int, arched: bool) -> ArrayMesh:
	var kit := ModelKit.new()
	var course := 0.244
	var rows := int(ceil(WALL_TOP / course))
	var at := length * 0.5
	for row in rows:
		var y := course * (float(row) + 0.5)
		var x := -0.29 if row % 2 == 1 else 0.0
		var column := 0
		# How wide the arch is at this course.
		var gap := 0.0
		if arched:
			gap = ARCH_HALF + 0.3
			if y > ARCH_SPRING:
				var up := y - ARCH_SPRING
				gap = sqrt(maxf(0.0, (ARCH_HALF + 0.3) * (ARCH_HALF + 0.3) - up * up))
		while x < length - 0.01:
			var low := maxf(x, 0.0)
			var high := minf(x + 0.58, length)
			var pick := wall_seed * 7919 + row * 131 + column * 17
			x += 0.58
			column += 1
			if gap > 0.0:
				if low >= at - gap and high <= at + gap:
					continue
				if low < at - gap and high > at - gap:
					high = at - gap
				elif low < at + gap and high > at + gap:
					low = at + gap
			if high - low < 0.03:
				continue
			var heat := SimMath.hash2(pick, 3) * 0.5 + 0.5 * SimMath.hash2(wall_seed * 11 + column / 3, 40 + row / 4)
			var tone := _varied(FIREBRICK.lerp(GLAZED, clampf(heat * 1.3 - 0.25, 0.0, 1.0)), pick, 0.1)
			tone = tone.lerp(SOOT, 0.55 * clampf(1.0 - y / 0.9, 0.0, 1.0))
			var relief := 0.05 * SimMath.hash2(pick, 2)
			kit.box(Vector3(high - low - 0.016, course - 0.016, 0.2 + relief), Vector3((low + high) * 0.5, y, (0.2 - relief) * 0.5), tone)
	if arched:
		# Jambs, then a ring of arch bricks with an iron lining.
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.12, ARCH_SPRING, WALL_DEPTH + 0.2), Vector3(at + side * (ARCH_HALF + 0.06), ARCH_SPRING * 0.5, WALL_DEPTH * 0.5 - 0.1), IRON_WORN)
			for row in 6:
				kit.box(Vector3(0.3, 0.235, WALL_DEPTH + 0.1), Vector3(at + side * (ARCH_HALF + 0.24), 0.125 + 0.25 * float(row), WALL_DEPTH * 0.5 - 0.06), _varied(GLAZED.lightened(0.08), row * 3 + int(side), 0.14))
		var stones := 21
		for i in stones:
			var around := PI * (float(i) + 0.5) / float(stones)
			var way := Vector3(cos(around), sin(around), 0.0)
			var middle := Vector3(at, ARCH_SPRING, 0.0)
			kit.box(Vector3(0.36, PI * (ARCH_HALF + 0.2) / float(stones) - 0.015, WALL_DEPTH + 0.12), middle + way * (ARCH_HALF + 0.24) + Vector3(0.0, 0.0, WALL_DEPTH * 0.5 - 0.06), _varied(GLAZED.lightened(0.08 if i != stones / 2 else 0.3), i, 0.14), Vector3(0.0, 0.0, around))
			kit.box(Vector3(0.1, PI * ARCH_HALF / float(stones) + 0.03, WALL_DEPTH + 0.2), middle + way * (ARCH_HALF + 0.03) + Vector3(0.0, 0.0, WALL_DEPTH * 0.5 - 0.1), IRON_WORN, Vector3(0.0, 0.0, around))
	else:
		# The skin behind the brick, and an iron buckstay at each end.
		kit.box(Vector3(length, WALL_TOP, WALL_DEPTH - 0.2), Vector3(at, WALL_TOP * 0.5, 0.2 + (WALL_DEPTH - 0.2) * 0.5), SOOT)
		kit.box(Vector3(0.2, WALL_TOP, 0.14), Vector3(0.0, WALL_TOP * 0.5, -0.03), IRON_WORN.darkened(0.25))
		for bolt in 5:
			kit.box(Vector3(0.09, 0.09, 0.04), Vector3(0.0, 0.5 + 0.8 * float(bolt), -0.11), IRON_WORN.lightened(0.1))
	return kit.build()


# --- The bed and the gutter ---------------------------------------------------

func _bed() -> void:
	var kit := ModelKit.new()
	kit.cylinder(BED_RADIUS * 2.0, BED_RADIUS * 2.0, BED_TOP, 40, Vector3(0.0, BED_TOP * 0.5, 0.0), SAND)
	# The sand, raked in rings, with the ghosts of old pours in it.
	for ring in 9:
		var out := 0.45 + 0.35 * float(ring)
		var parts := 14 + ring * 5
		for i in parts:
			var around := TAU * float(i) / float(parts)
			var pick := ring * 97 + i
			if SimMath.hash2(pick, 4) < 0.25:
				continue
			kit.box(Vector3(TAU * out / float(parts) * 0.96, 0.012, 0.12), Vector3(sin(around) * out, BED_TOP + 0.002, cos(around) * out), _varied(SAND.lightened(0.09), pick, 0.05), Vector3(0.0, around, 0.0))
	for i in 22:
		var spot := _spot_at(360.0 * SimMath.hash2(i, 21), 1.2 + 2.0 * SimMath.hash2(i, 22), BED_TOP + 0.012)
		var wide := 0.06 + 0.16 * SimMath.hash2(i, 23)
		kit.cylinder(wide, wide * 1.3, 0.02, 6, spot, IRON_WORN.lightened(0.05) if i % 5 != 0 else _hot(HOT_RED, 0.6))
	# The gutter's cast-iron kerbs.
	var parts := 44
	for i in parts:
		var around := TAU * float(i) / float(parts)
		for kerb: float in [BED_RADIUS + 0.05, GUTTER_OUT]:
			kit.box(Vector3(TAU * kerb / float(parts) + 0.02, 0.15, 0.13), Vector3(sin(around) * kerb, 0.06, cos(around) * kerb), _varied(IRON_WORN, i, 0.12), Vector3(0.0, around, 0.0))
		# What it throws on the plates either side.
		kit.box(Vector3(TAU * (GUTTER_OUT + 0.25) / float(parts) + 0.02, 0.006, 0.34), Vector3(sin(around) * (GUTTER_OUT + 0.24), 0.004, cos(around) * (GUTTER_OUT + 0.24)), Garage.glow(Color(0.24, 0.1, 0.055), 0.1), Vector3(0.0, around, 0.0))
	# Plates over it for the track, and the rails up to them.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(2.7, 0.05, 1.25), Vector3(0.0, BED_TOP - 0.004, side * 3.83), IRON_WORN.darkened(0.1))
		for stud in 14:
			kit.box(Vector3(0.12, 0.012, 0.04), Vector3(-1.2 + 0.4 * float(stud % 7), BED_TOP + 0.024, side * (3.6 + 0.45 * float(stud / 7))), IRON_WORN.lightened(0.14), Vector3(0.0, 0.7, 0.0))
		for rail: float in [-TRACK_AT, TRACK_AT]:
			kit.box(Vector3(0.09, 0.07, 4.2), Vector3(rail, 0.05, side * 6.5), IRON_WORN.lightened(0.25))
		for sleeper in 6:
			kit.box(Vector3(2.2, 0.03, 0.26), Vector3(0.0, 0.015, side * (4.75 + 0.68 * float(sleeper))), WOOD.darkened(0.3))
	put(kit.build(), Vector3.ZERO)

	# The slag itself, on its own node, going slowly round.
	var slag := ModelKit.new()
	for i in 56:
		var around := TAU * float(i) / 56.0
		var out := (BED_RADIUS + GUTTER_OUT) * 0.5
		var way := Vector3(sin(around), 0.0, cos(around))
		var pick := i * 3
		var long := TAU * out / 56.0 + 0.05
		slag.box(Vector3(long, 0.05, 0.52), way * out + Vector3.UP * 0.035, _hot(MOLTEN.lerp(HOT_RED, 0.35 * SimMath.hash2(pick, 5)), 0.85), Vector3(0.0, around, 0.0))
		slag.box(Vector3(long * 1.1, 0.05, 0.1 + 0.12 * SimMath.hash2(pick, 6)), way * (out + 0.1 * (SimMath.hash2(pick, 7) - 0.5)) + Vector3.UP * 0.041, _hot(MOLTEN_CORE, 0.95), Vector3(0.0, around, 0.0))
		if SimMath.hash2(pick, 8) < 0.45:
			slag.cylinder(0.24, 0.24, 0.05, 6, way * (out + 0.26 * (SimMath.hash2(pick, 9) - 0.5)) + Vector3.UP * 0.048, Garage.glow(Color(0.2, 0.05, 0.03), 0.35))
	_slag = put(slag.build(), Vector3.ZERO)


# --- The crane and the ladle -----------------------------------------------

func _crane() -> void:
	var kit := ModelKit.new()
	for side: float in [-0.45, 0.45]:
		kit.box(Vector3(14.2, 0.42, 0.14), Vector3(0.0, CRANE_TOP, LADLE.z + side), IRON_WORN.darkened(0.15))
		kit.box(Vector3(14.2, 0.07, 0.3), Vector3(0.0, CRANE_TOP - 0.21, LADLE.z + side), IRON_WORN)
	for i in 14:
		kit.box(Vector3(0.09, 0.09, 0.95), Vector3(-6.5 + float(i), CRANE_TOP, LADLE.z), IRON_WORN.darkened(0.25))
	kit.box(Vector3(1.3, 0.4, 1.25), Vector3(LADLE.x, CRANE_TOP + 0.38, LADLE.z), Color("#8a2f1e"))
	kit.cylinder(0.5, 0.5, 0.9, 10, Vector3(LADLE.x, CRANE_TOP + 0.62, LADLE.z), IRON_WORN, Vector3(HALF_PI, 0.0, 0.0))
	var above := piece(null, Vector3(0.0, CRANE_TOP - 0.7, 0.0), Vector3.DOWN)
	above.adopt(put(kit.build(), Vector3.ZERO))

	# The ladle, hung from the trolley: its node is where it swings from.
	var pot := ModelKit.new()
	var middle := -2.75
	for side: float in [-1.0, 1.0]:
		_chain(pot, Vector3(side * 0.16, 0.0, 0.0), 1.15, IRON_WORN.lightened(0.1))
		_rod(pot, Vector3(0.0, -1.25, 0.0), Vector3(side * 0.86, -1.5, 0.0), 0.13, IRON_WORN)
		pot.box(Vector3(0.13, 1.35, 0.17), Vector3(side * 0.88, -2.1, 0.0), IRON_WORN)
		pot.cylinder(0.3, 0.3, 0.26, 10, Vector3(side * 0.86, middle + 0.05, 0.0), BRASS.darkened(0.25), Vector3(0.0, 0.0, HALF_PI))
	pot.box(Vector3(0.36, 0.3, 0.24), Vector3(0.0, -1.22, 0.0), IRON_WORN.lightened(0.1))
	pot.cylinder(1.5, 1.42, 0.34, 14, Vector3(0.0, middle + 0.42, 0.0), IRON.lightened(0.05))
	pot.cylinder(1.42, 1.26, 0.42, 14, Vector3(0.0, middle + 0.05, 0.0), Garage.glow(Color(0.3, 0.1, 0.06), 0.12))
	pot.cylinder(1.26, 1.0, 0.4, 14, Vector3(0.0, middle - 0.35, 0.0), Garage.glow(Color(0.5, 0.14, 0.06), 0.26))
	pot.cylinder(1.0, 0.7, 0.12, 14, Vector3(0.0, middle - 0.6, 0.0), Garage.glow(Color(0.75, 0.24, 0.08), 0.38))
	for rib in 10:
		var around := TAU * float(rib) / 10.0
		pot.box(Vector3(0.09, 0.95, 0.05), Vector3(sin(around) * 0.6, middle - 0.18, cos(around) * 0.6), IRON.lightened(0.05), Vector3(0.26, around, 0.0))
		pot.box(Vector3(0.07, 0.04, 0.45), Vector3(sin(around) * 0.25, middle - 0.665, cos(around) * 0.25), Color(0.25, 0.07, 0.04), Vector3(0.0, around, 0.0))
	for band: float in [0.24, -0.16]:
		pot.cylinder(1.5, 1.48, 0.08, 14, Vector3(0.0, middle + band, 0.0), IRON_WORN)
	pot.cylinder(1.34, 1.34, 0.05, 14, Vector3(0.0, middle + 0.59, 0.0), _hot(MOLTEN_CORE, 1.0))
	# The lip, and the run that is always on it.
	pot.box(Vector3(0.3, 0.14, 0.42), Vector3(-0.56, middle + 0.55, 0.56), IRON_WORN, Vector3(0.0, -0.785, 0.0))
	pot.box(Vector3(0.14, 0.03, 0.44), Vector3(-0.56, middle + 0.635, 0.56), _hot(MOLTEN, 0.95), Vector3(0.0, -0.785, 0.0))
	pot.box(Vector3(0.1, 0.55, 0.03), Vector3(-0.6, middle + 0.3, 0.6), _hot(MOLTEN.lerp(HOT_RED, 0.4), 0.8), Vector3(0.0, -0.785, 0.0))
	# The tipping wheel.
	for i in 10:
		var around := TAU * float(i) / 10.0
		pot.box(Vector3(0.05, 0.2, 0.05), Vector3(1.12, middle + 0.05 + cos(around) * 0.3, sin(around) * 0.3), BRASS.darkened(0.1), Vector3(around + HALF_PI, 0.0, 0.0))
	_ladle = put(pot.build(), Vector3(LADLE.x, CRANE_TOP - 0.1, LADLE.z))
	in_the_way(Vector2(LADLE.x, LADLE.z), Vector2(LADLE.x, LADLE.z), 1.5, CRANE_TOP).adopt(_ladle)

	_spark = put(ModelKit.new() \
		.box(Vector3(0.05, 0.16, 0.05), Vector3.ZERO, _hot(MOLTEN_CORE, 1.0)) \
		.box(Vector3(0.03, 0.05, 0.03), Vector3(0.12, 0.1, 0.05), _hot(MOLTEN, 1.0)) \
		.box(Vector3(0.03, 0.05, 0.03), Vector3(-0.08, 0.24, -0.06), _hot(MOLTEN, 1.0)).build(), Vector3.ZERO)


# --- Round the wall --------------------------------------------------------------

# The tote board: boiler plate, with the odds on this one hung on it in iron
# numerals; and on its shelf the telegraph sounder the bets come in on.
func _tote_board(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(2.75, 2.1, 0.07), Vector3(0.0, 2.45, 0.09), Color(0.1, 0.095, 0.1))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.09, 2.2, 0.12), Vector3(side * 1.38, 2.45, 0.1), IRON_WORN)
		kit.box(Vector3(2.85, 0.09, 0.12), Vector3(0.0, 2.45 + side * 1.06, 0.1), IRON_WORN)
	for i in 28:
		var x := -1.3 + 2.6 * float(i % 14) / 13.0
		kit.box(Vector3(0.05, 0.05, 0.03), Vector3(x, 3.42 if i < 14 else 1.48, 0.135), IRON_WORN.lightened(0.2))
	for row in 4:
		for hook in 4:
			kit.box(Vector3(0.025, 0.05, 0.07), Vector3(-1.12 + 0.24 * float(hook), 3.13 - 0.4 * float(row), 0.15), BRASS)
		kit.box(Vector3(2.5, 0.015, 0.02), Vector3(0.0, 2.79 - 0.4 * float(row), 0.13), IRON_WORN.darkened(0.1))
	# The sounder on its shelf, a pad and a tin of stakes.
	kit.box(Vector3(1.1, 0.05, 0.34), Vector3(-0.7, 1.18, 0.2), WOOD.lightened(0.1))
	for bracket: float in [-1.1, -0.3]:
		_rod(kit, Vector3(bracket, 0.92, 0.06), Vector3(bracket, 1.15, 0.32), 0.04, IRON_WORN)
	kit.box(Vector3(0.36, 0.04, 0.2), Vector3(-0.75, 1.225, 0.2), WOOD.darkened(0.2))
	for coil: float in [-0.06, 0.06]:
		kit.cylinder(0.08, 0.08, 0.12, 8, Vector3(-0.75 + coil, 1.3, 0.18), Color("#3b5a3a"))
	kit.box(Vector3(0.28, 0.025, 0.035), Vector3(-0.75, 1.385, 0.2), BRASS.lightened(0.1))
	kit.box(Vector3(0.018, 1.0, 0.018), Vector3(-0.98, 1.7, 0.16), IRON)
	kit.cylinder(0.14, 0.14, 0.17, 9, Vector3(-0.32, 1.29, 0.2), Color("#a33a22"))
	kit.box(Vector3(0.18, 0.02, 0.24), Vector3(-1.08, 1.215, 0.2), BONE, Vector3(0.0, 0.2, 0.0))
	wall_node.mount(kit.build(), wall_node.length * 0.5)
	wall_node.mount(_iron_text("THIS ONE", 0.27, Color("#e8a04a")), wall_node.length * 0.5, 3.29, 0.16)
	var odds := [["JUNCTION", "2-1"], ["POUR HOUSE", "5-1"], ["LADLE CAR", "40-1"], ["END OF LINE", "99-1"]]
	for row in odds.size():
		var y := 2.95 - 0.4 * float(row)
		wall_node.mount(_iron_text(odds[row][0], 0.19, BONE.darkened(0.15)), wall_node.length * 0.5 - 0.5, y, 0.15)
		wall_node.mount(_iron_text(odds[row][1], 0.3, Color(0.92, 0.86, 0.78)), wall_node.length * 0.5 + 0.78, y, 0.18)


func _iron_text(text: String, height: float, ink: Color) -> Node3D:
	var node := Node3D.new()
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = height / 52.0
	label.outline_size = 0
	label.modulate = ink
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.rotation.y = PI
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(label)
	return node


# The quench trough, long and iron, with steam standing on it.
func _quench(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(2.7, 0.62, 0.09), Vector3(0.0, 0.46, 1.0), IRON_WORN.darkened(0.1))
	kit.box(Vector3(2.7, 0.62, 0.09), Vector3(0.0, 0.46, 0.25), IRON_WORN.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.09, 0.62, 0.84), Vector3(side * 1.32, 0.46, 0.62), IRON_WORN)
		kit.box(Vector3(0.22, 0.2, 0.9), Vector3(side * 1.0, 0.1, 0.62), GLAZED)
	kit.box(Vector3(2.6, 0.03, 0.7), Vector3(0.0, 0.66, 0.62), Color(0.05, 0.06, 0.07))
	for glint in 6:
		kit.box(Vector3(0.24, 0.006, 0.03), Vector3(-1.0 + 0.4 * float(glint), 0.678, 0.45 + 0.35 * SimMath.hash2(glint, 31)), Garage.glow(Color(0.6, 0.28, 0.1), 0.4))
	# An ingot half in, and the tongs still on it.
	kit.box(Vector3(0.18, 0.4, 0.18), Vector3(-0.35, 0.74, 0.6), _hot(HOT_RED, 0.75), Vector3(0.3, 0.2, 0.25))
	_rod(kit, Vector3(-0.35, 0.92, 0.62), Vector3(-0.15, 1.35, 1.35), 0.04, IRON_WORN.lightened(0.15))
	_rod(kit, Vector3(-0.28, 0.92, 0.55), Vector3(-0.32, 1.33, 1.38), 0.04, IRON_WORN.lightened(0.15))
	# The water pipe down the wall to it, and its cock.
	kit.cylinder(0.12, 0.12, 2.4, 8, Vector3(0.9, 1.95, 0.14), Color(0.3, 0.33, 0.34))
	kit.cylinder(0.1, 0.1, 0.4, 8, Vector3(0.9, 0.85, 0.32), Color(0.3, 0.33, 0.34), Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.26, 0.04, 0.04), Vector3(0.9, 1.3, 0.24), BRASS)
	# Shovels and a rake against the wall.
	for tool in 3:
		var x := -0.35 - 0.36 * float(tool)
		_rod(kit, Vector3(x, 0.1, 0.22), Vector3(x + 0.06, 1.95, 0.08), 0.045, WOOD.lightened(0.15))
		kit.box(Vector3(0.24, 0.3, 0.03), Vector3(x + 0.07, 2.05, 0.09), IRON_WORN.lightened(0.08))
	wall_node.mount(kit.build(), wall_node.length * 0.5)
	var steam := GarageAir.mist(self, _spot_at(101.25, 7.15, 0.72), Vector3(1.4, 0.8, 1.4), {"color": Color(0.9, 0.62, 0.45), "strength": 0.2, "sheets": 6, "patch": 0.5, "drift": 0.5, "edge": 0.35})
	steam.rotation.y = -deg_to_rad(101.25)


# Rows of ingot moulds round the back of the room, cooling from orange through
# dull red to black as they go toward the door.
func _moulds() -> void:
	for run in 2:
		var from: float = [112.0, 232.0][run]
		var to: float = [158.0, 208.0][run]
		var kits: Array[ModelKit] = [ModelKit.new(), ModelKit.new()]
		var count := 11 if run == 0 else 6
		for i in count:
			var share := float(i) / float(count - 1)
			var around := lerpf(from, to, share)
			var yaw := deg_to_rad(around)
			for row in 2:
				var at := _spot_at(around, 5.55 + 0.85 * float(row), 0.0)
				var kit := kits[0]
				var cold := clampf(share * 1.05 + 0.16 * float(row) + (0.0 if run == 0 else 0.25), 0.0, 1.0)
				kit.box(Vector3(0.36, 0.26, 0.74), at + Vector3(0.0, 0.13, 0.0), _varied(IRON.lightened(0.08), i * 5 + row, 0.2), Vector3(0.0, yaw, 0.0))
				kit.box(Vector3(0.24, 0.02, 0.6), at + Vector3(0.0, 0.262, 0.0), _cooling(cold), Vector3(0.0, yaw, 0.0))
		put(kits[0].build(), Vector3.ZERO)


# The big mould beside the bed, with the last car's iron standing in it. It
# fills while this one is paid for (stage_changed).
func _big_mould() -> void:
	var yaw := rad_to_deg(atan2(BIG_MOULD.x, BIG_MOULD.z)) + 90.0
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.16, 0.62, 1.9), Vector3(side * 0.52, 0.31, 0.0), IRON_WORN.darkened(0.2))
		kit.box(Vector3(1.2, 0.62, 0.16), Vector3(0.0, 0.31, side * 0.95), IRON_WORN.darkened(0.1))
		for lug: float in [-0.5, 0.5]:
			kit.box(Vector3(0.12, 0.14, 0.2), Vector3(side * 0.64, 0.44, lug), IRON_WORN)
	kit.box(Vector3(1.0, 0.06, 1.8), Vector3(0.0, 0.03, 0.0), Garage.glow(Color(0.3, 0.05, 0.02), 0.4))
	var clear := in_the_way(Vector2(BIG_MOULD.x, BIG_MOULD.z), Vector2(BIG_MOULD.x, BIG_MOULD.z), 1.3, 1.1)
	clear.adopt(put(kit.build(), BIG_MOULD, yaw))
	var fill := ModelKit.new()
	fill.box(Vector3(0.9, 0.04, 1.76), Vector3(0.0, 0.52, 0.0), _hot(MOLTEN, 0.9))
	for i in 8:
		fill.box(Vector3(0.16 + 0.2 * SimMath.hash2(i, 33), 0.012, 0.3), Vector3(0.6 * (SimMath.hash2(i, 34) - 0.5), 0.545, -0.75 + 0.21 * float(i)), _hot(MOLTEN_CORE, 1.0), Vector3(0.0, SimMath.hash2(i, 35), 0.0))
	_fill = put(fill.build(), BIG_MOULD, yaw)
	clear.adopt(_fill)
	_fill.position.y = -0.42
	var scrap := ModelKit.new()
	scrap.cylinder(0.16, 0.16, 0.8, 8, Vector3(0.1, 0.62, 0.35), IRON_WORN.lightened(0.1), Vector3(0.5, 0.0, 0.35))
	scrap.box(Vector3(0.5, 0.06, 0.34), Vector3(-0.08, 0.6, -0.3), Color("#8a3a22"), Vector3(0.6, 0.3, 0.5))
	scrap.box(Vector3(0.1, 0.7, 0.1), Vector3(-0.2, 0.62, 0.6), IRON_WORN, Vector3(0.3, 0.0, -0.4))
	scrap.cylinder(0.42, 0.42, 0.12, 9, Vector3(0.14, 0.6, -0.55), IRON.lightened(0.12), Vector3(1.1, 0.0, 0.4))
	_scrap = put(scrap.build(), BIG_MOULD, yaw)
	clear.adopt(_scrap)
	_scrap.position.y = -0.12


# The weighbridge: a dial as tall as a child on an iron post, and a plate.
func _weighbridge(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.6, 0.24, 0.6), Vector3(0.0, 0.12, 0.6), IRON_WORN.darkened(0.2))
	kit.box(Vector3(0.26, 1.35, 0.22), Vector3(0.0, 0.85, 0.55), Color("#7a2a1c"))
	kit.cylinder(1.5, 1.5, 0.24, 20, Vector3(0.0, 2.2, 0.55), Color("#7a2a1c"), Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(1.3, 1.3, 0.03, 20, Vector3(0.0, 2.2, 0.68), Garage.glow(BONE, 0.1), Vector3(HALF_PI, 0.0, 0.0))
	for tick in 24:
		var around := TAU * float(tick) / 24.0
		kit.box(Vector3(0.03, 0.14 if tick % 3 == 0 else 0.07, 0.01), Vector3(sin(around) * 0.55, 2.2 + cos(around) * 0.55, 0.7), SOOT, Vector3(0.0, 0.0, -around))
	kit.box(Vector3(0.05, 0.66, 0.012), Vector3(0.16, 2.36, 0.715), Color("#b0301c"), Vector3(0.0, 0.0, -0.8))
	kit.cylinder(0.14, 0.14, 0.04, 9, Vector3(0.0, 2.2, 0.72), BRASS, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(2.2, 0.06, 1.3), Vector3(0.0, 0.03, 1.7), IRON_WORN.darkened(0.05))
	for edge: float in [-1.0, 1.0]:
		kit.box(Vector3(2.3, 0.075, 0.08), Vector3(0.0, 0.035, 1.7 + edge * 0.66), Color("#b98a2e"))
	wall_node.mount(kit.build(), wall_node.length * 0.5)
	wall_node.mount(signboard("BY WEIGHT", {"height": 0.17, "board": Color("#7a2a1c"), "ink": Color(0.7, 0.55, 0.38), "glow": 0.5}), wall_node.length * 0.5, 3.4, 0.05)


# Ingots, stacked crosswise, each with the yard's mark: a T in a ring.
func _ingots(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	for stack in 2:
		var middle := Vector3(-0.65 + 1.35 * float(stack), 0.0, 0.72)
		for layer in 6 - stack * 2:
			for i in 4:
				var pick := stack * 100 + layer * 10 + i
				var y := 0.09 + 0.17 * float(layer)
				var off := (float(i) - 1.5) * 0.26
				var tone := _varied(Color(0.36, 0.32, 0.3), pick, 0.18)
				if layer % 2 == 0:
					kit.box(Vector3(0.21, 0.155, 1.0), middle + Vector3(off, y, 0.0), tone)
					kit.cylinder(0.13, 0.13, 0.008, 9, middle + Vector3(off, y, 0.502), tone.lightened(0.25), Vector3(HALF_PI, 0.0, 0.0))
					kit.box(Vector3(0.07, 0.018, 0.01), middle + Vector3(off, y + 0.025, 0.506), SOOT)
					kit.box(Vector3(0.018, 0.07, 0.01), middle + Vector3(off, y - 0.005, 0.506), SOOT)
				else:
					kit.box(Vector3(1.0, 0.155, 0.21), middle + Vector3(0.0, y, off), tone)
	wall_node.mount(kit.build(), wall_node.length * 0.5)
	wall_node.mount(signboard("TAPPING FLOOR", {"height": 0.2, "pad": 0.3, "board": SOOT.lightened(0.06), "ink": Color(0.72, 0.42, 0.16), "glow": 0.5}), wall_node.length * 0.5, 2.9, 0.06)


# Tongs in order of length, and leather aprons on hooks.
func _tongs(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(2.8, 0.12, 0.08), Vector3(0.0, 2.75, 0.05), WOOD)
	for i in 6:
		var x := 1.25 - 0.21 * float(i)
		var long := 1.9 - 0.2 * float(i)
		var tone := IRON_WORN.lightened(0.14 if i % 2 == 0 else 0.0)
		for leg: float in [-1.0, 1.0]:
			_rod(kit, Vector3(x + leg * 0.05, 2.72, 0.12), Vector3(x - leg * 0.03, 2.72 - long * 0.78, 0.12), 0.035, tone)
			_rod(kit, Vector3(x - leg * 0.03, 2.72 - long * 0.78, 0.12), Vector3(x + leg * 0.07, 2.72 - long, 0.12), 0.05, tone)
	for i in 3:
		var x := -0.2 - 0.46 * float(i)
		var tone := _varied(LEATHER, i * 3, 0.2)
		kit.box(Vector3(0.06, 0.06, 0.14), Vector3(x, 2.66, 0.12), IRON_WORN)
		kit.box(Vector3(0.24, 0.42, 0.06), Vector3(x, 2.42, 0.13), tone)
		kit.box(Vector3(0.42, 0.95, 0.07), Vector3(x, 1.76, 0.14), tone.darkened(0.06))
		kit.box(Vector3(0.24, 0.2, 0.02), Vector3(x + 0.03, 1.8, 0.185), tone.darkened(0.25))
		kit.box(Vector3(0.4, 0.03, 0.02), Vector3(x, 2.18, 0.18), tone.lightened(0.2))
		for burn in 4:
			kit.box(Vector3(0.05, 0.04, 0.006), Vector3(x + 0.3 * (SimMath.hash2(i * 7 + burn, 41) - 0.5), 1.4 + 0.7 * SimMath.hash2(i * 7 + burn, 42), 0.198 if burn % 2 == 0 else 0.178), SOOT)
	wall_node.mount(kit.build(), wall_node.length * 0.5)


# The mouth of the furnace next door, in an iron frame, its door half down.
func _furnace(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(2.0, 1.7, 0.2), Vector3(0.0, 1.45, 0.08), IRON_WORN.darkened(0.25))
	kit.box(Vector3(1.4, 1.1, 0.06), Vector3(0.0, 1.3, 0.17), _hot(MOLTEN, 0.85))
	kit.box(Vector3(1.0, 0.55, 0.06), Vector3(0.0, 1.05, 0.185), _hot(MOLTEN_CORE, 1.0))
	for lump in 9:
		kit.blob(0.11, Vector3(-0.6 + 0.15 * float(lump), 0.84 + 0.08 * SimMath.hash2(lump, 43), 0.24), Garage.glow(Color(0.4, 0.1, 0.05), 0.3), Vector3.ONE, 0.25, lump, 0)
	kit.box(Vector3(1.5, 0.62, 0.12), Vector3(0.0, 1.72, 0.26), IRON.lightened(0.07))
	for rib in 4:
		kit.box(Vector3(0.08, 0.62, 0.05), Vector3(-0.54 + 0.36 * float(rib), 1.72, 0.34), IRON_WORN)
	kit.box(Vector3(1.5, 0.05, 0.13), Vector3(0.0, 1.42, 0.26), _hot(HOT_RED, 0.7))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 1.9, 0.3), Vector3(side * 0.86, 1.5, 0.16), IRON_WORN)
		_chain(kit, Vector3(side * 0.55, 3.5, 0.28), 1.45, IRON_WORN.lightened(0.08))
	kit.box(Vector3(1.9, 0.12, 0.7), Vector3(0.0, 0.66, 0.35), IRON_WORN)
	kit.box(Vector3(1.7, 0.6, 0.6), Vector3(0.0, 0.3, 0.3), GLAZED.darkened(0.15))
	# The runner from it down into the gutter.
	kit.box(Vector3(0.5, 0.16, 2.9), Vector3(0.0, 0.08, 2.1), IRON_WORN.darkened(0.15))
	kit.box(Vector3(0.26, 0.03, 2.9), Vector3(0.0, 0.165, 2.1), _hot(MOLTEN, 0.85))
	kit.box(Vector3(0.1, 0.03, 2.9), Vector3(0.02, 0.172, 2.1), _hot(MOLTEN_CORE, 1.0))
	kit.box(Vector3(0.26, 0.5, 0.03), Vector3(0.0, 0.42, 0.66), _hot(MOLTEN, 0.9))
	wall_node.mount(kit.build(), wall_node.length * 0.5)


# The brass bell, rung for a pour and for a winner: it was a valve wheel once.
func _bell(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.14, 0.14, 0.8), Vector3(0.0, 2.9, 0.4), WOOD)
	_rod(kit, Vector3(0.0, 2.4, 0.05), Vector3(0.0, 2.85, 0.55), 0.09, WOOD)
	kit.cylinder(0.12, 0.12, 0.12, 8, Vector3(0.0, 2.78, 0.68), BRASS)
	kit.cylinder(0.22, 0.42, 0.34, 12, Vector3(0.0, 2.56, 0.68), BRASS.lightened(0.08))
	kit.cylinder(0.42, 0.6, 0.12, 12, Vector3(0.0, 2.33, 0.68), BRASS.lightened(0.16))
	kit.box(Vector3(0.025, 0.7, 0.025), Vector3(0.0, 1.98, 0.68), BONE.darkened(0.2))
	kit.box(Vector3(0.08, 0.1, 0.08), Vector3(0.0, 1.62, 0.68), Color("#a33a22"))
	# A bench under it, for whoever is laughing.
	kit.box(Vector3(1.9, 0.08, 0.4), Vector3(0.0, 0.48, 0.4), WOOD.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, 0.46, 0.36), Vector3(side * 0.75, 0.23, 0.4), IRON_WORN)
	for mug: float in [-0.5, 0.25]:
		kit.cylinder(0.12, 0.11, 0.13, 8, Vector3(mug, 0.585, 0.42), IRON_WORN.lightened(0.3))
	kit.box(Vector3(0.16, 0.03, 0.1), Vector3(-0.1, 0.535, 0.44), BONE, Vector3(0.0, 0.4, 0.0))
	wall_node.mount(kit.build(), wall_node.length * 0.5)


# Tapping goggles on a hook by the door: the one cold colour in the room.
func _goggles(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.9, 0.12, 0.06), Vector3(0.0, 2.2, 0.05), WOOD)
	for pair in 2:
		var x := -0.24 + 0.48 * float(pair)
		var y := 1.86 - 0.05 * float(pair)
		kit.box(Vector3(0.04, 0.05, 0.12), Vector3(x, 2.18, 0.12), BRASS)
		for side: float in [-1.0, 1.0]:
			_rod(kit, Vector3(x, 2.16, 0.12), Vector3(x + side * 0.17, y, 0.12), 0.025, LEATHER)
			kit.cylinder(0.21, 0.21, 0.09, 12, Vector3(x + side * 0.115, y, 0.13), BRASS.darkened(0.2), Vector3(HALF_PI, 0.0, 0.0))
			kit.cylinder(0.165, 0.165, 0.02, 12, Vector3(x + side * 0.115, y, 0.182), Garage.glow(COBALT, 0.6), Vector3(HALF_PI, 0.0, 0.0))
			kit.box(Vector3(0.05, 0.03, 0.01), Vector3(x + side * 0.115 + 0.03, y + 0.035, 0.195), Garage.glow(Color(0.5, 0.65, 1.0), 0.8))
	# Her slag shovel, and a stack of crucibles on the floor.
	for i in 5:
		var at: Vector3 = [Vector3(-0.8, 0.0, 0.45), Vector3(-0.35, 0.0, 0.42), Vector3(0.1, 0.0, 0.48), Vector3(-0.58, 0.42, 0.44), Vector3(-0.12, 0.42, 0.45)][i]
		kit.cylinder(0.42, 0.28, 0.42, 10, at + Vector3(0.0, 0.21, 0.0), _varied(Color(0.3, 0.26, 0.25), i, 0.15))
		kit.cylinder(0.34, 0.34, 0.02, 10, at + Vector3(0.0, 0.415, 0.0), SOOT if i != 4 else _hot(HOT_RED, 0.6))
	wall_node.mount(kit.build(), wall_node.length * 0.5)


# Chain hoists hung from the foot of the dome, each going with its wall.
func _hoists() -> void:
	for number: int in [1, 3, 6, 12, 14]:
		var wall_node: GarageWall = _side[number]
		var kit := ModelKit.new()
		_rod(kit, Vector3(0.0, 4.3, 0.0), Vector3(0.0, 4.15, 1.2), 0.12, IRON_WORN)
		kit.box(Vector3(0.24, 0.3, 0.24), Vector3(0.0, 3.92, 1.1), Color("#8a2f1e") if number % 2 == 1 else IRON_WORN)
		_chain(kit, Vector3(-0.07, 3.8, 1.1), 1.0 + 0.3 * float(number % 3), IRON_WORN.lightened(0.1))
		_chain(kit, Vector3(0.07, 3.8, 1.1), 0.7, IRON_WORN.lightened(0.1))
		kit.box(Vector3(0.07, 0.22, 0.16), Vector3(-0.07, 2.72 - 0.3 * float(number % 3), 1.1), IRON_WORN.lightened(0.2))
		wall_node.mount(kit.build(), wall_node.length * 0.5)
	for number: int in [1, 3, 14]:
		var wall_node: GarageWall = _side[number]
		var kit := ModelKit.new()
		if number == 1:
			# Coke in a heap, and a barrow.
			for lump in 26:
				var out := SimMath.hash2(lump, 45)
				kit.blob(0.16 + 0.08 * SimMath.hash2(lump, 46), Vector3(1.7 * (SimMath.hash2(lump, 47) - 0.5), 0.12 + 0.5 * (1.0 - out) * SimMath.hash2(lump, 48), 0.35 + 0.8 * out), _varied(SOOT, lump, 0.3), Vector3.ONE, 0.3, lump, 0)
		elif number == 3:
			# Pig iron leaning in a row.
			for bar in 9:
				kit.box(Vector3(0.14, 1.5 + 0.2 * SimMath.hash2(bar, 49), 0.12), Vector3(-1.1 + 0.27 * float(bar), 0.76, 0.32), _varied(Color(0.34, 0.27, 0.25), bar, 0.2), Vector3(-0.16, 0.0, 0.05 * (SimMath.hash2(bar, 50) - 0.5)))
		else:
			# Pattern boxes.
			kit.box(Vector3(1.0, 0.5, 0.6), Vector3(-0.3, 0.25, 0.5), WOOD.lightened(0.08))
			kit.box(Vector3(0.8, 0.4, 0.55), Vector3(-0.2, 0.7, 0.5), WOOD, Vector3(0.0, 0.12, 0.0))
			kit.box(Vector3(0.5, 0.44, 0.5), Vector3(0.75, 0.22, 0.45), WOOD.darkened(0.1), Vector3(0.0, -0.2, 0.0))
		wall_node.mount(kit.build(), wall_node.length * 0.5)


# --- The ways in and out -------------------------------------------------------

# Behind: the end of the mine, its track and a string of tubs, by lamplight.
func _mine_road() -> void:
	var kit := ModelKit.new()
	var from := -RADIUS + 0.2
	for bay in 9:
		var z := from - 0.6 - 1.5 * (float(bay) + 0.5)
		for side: float in [-1.0, 1.0]:
			var pick := bay * 7 + int(side)
			kit.box(Vector3(0.9 + 0.3 * SimMath.hash2(pick, 2), 4.3, 1.52), Vector3(side * 3.05, 2.15, z), _varied(Color(0.13, 0.115, 0.13), pick, 0.2))
			if bay % 3 == 1:
				kit.box(Vector3(0.24, 3.9, 0.24), Vector3(side * 2.45, 1.95, z), WOOD.darkened(0.15))
		kit.box(Vector3(2.2, 0.03, 0.26), Vector3(0.0, 0.015, z), WOOD.darkened(0.35))
		kit.box(Vector3(2.2, 0.03, 0.26), Vector3(0.0, 0.015, z - 0.75), WOOD.darkened(0.35))
		if bay % 3 == 1:
			kit.box(Vector3(5.2, 0.26, 0.26), Vector3(0.0, 3.85, z), WOOD.darkened(0.1))
			kit.box(Vector3(0.22, 0.26, 0.22), Vector3(1.9, 3.5, z), Garage.glow(Color(1.0, 0.72, 0.45), 0.55))
	var long := 14.0
	kit.box(Vector3(7.0, 0.5, long), Vector3(0.0, 4.25, from - 0.6 - long * 0.5), Color(0.08, 0.07, 0.08))
	kit.box(Vector3(6.0, 0.3, long), Vector3(0.0, -0.15, from - 0.6 - long * 0.5), PLATE.darkened(0.3))
	kit.box(Vector3(7.0, 4.6, 0.3), Vector3(0.0, 2.2, from - 0.7 - long), Color(0.012, 0.01, 0.012))
	for rail: float in [-TRACK_AT, TRACK_AT]:
		kit.box(Vector3(0.09, 0.07, long), Vector3(rail, 0.05, from - 0.6 - long * 0.5), IRON_WORN.lightened(0.2))
	piece(kit.build(), Vector3(0.0, 0.0, from), Vector3(0.0, 0.0, 1.0))


func _light_the_lake() -> void:
	environment.fog_light_color = Color(0.5, 0.13, 0.03)
	environment.fog_depth_begin = 30.0
	environment.fog_depth_end = 170.0
	var sky := environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("horizon", Color(0.78, 0.24, 0.05))
	sky.set_shader_parameter("zenith", Color(0.09, 0.022, 0.018))
	sun.light_color = Color(1.0, 0.42, 0.14)
	sun.light_energy = 1.0


# Ahead: the embankment of black clinker with the lake on either side of it,
# the rails going dull red where they run out over it, and a Ladle Train
# getting smaller along them.
func _embankment() -> void:
	var from := RADIUS - 0.3
	var bank := ModelKit.new()
	for i in 38:
		var z := from + 4.0 * (float(i) + 0.5)
		var pick := i * 3
		bank.box(Vector3(9.0 + 0.8 * SimMath.hash2(pick, 2), 0.12, 4.0), Vector3(0.0, -0.03, z), _varied(Color(0.075, 0.062, 0.062), pick, 0.16))
		for side: float in [-1.0, 1.0]:
			# The edge, lit by what is under it.
			bank.box(Vector3(0.7, 0.07, 3.6), Vector3(side * (4.9 + 0.4 * SimMath.hash2(pick, 3)), -0.02, z), Garage.glow(Color(0.45, 0.13, 0.05), 0.25), Vector3(0.0, 0.1 * side, 0.0))
		for sleeper in 5:
			bank.box(Vector3(2.2, 0.05, 0.3), Vector3(0.0, 0.045, z - 1.6 + 0.8 * float(sleeper)), Color(0.05, 0.04, 0.04))
		var hot := clampf(float(i) / 7.0, 0.0, 1.0)
		for rail: float in [-TRACK_AT, TRACK_AT]:
			bank.box(Vector3(0.1, 0.1, 4.02), Vector3(rail, 0.1, z), Garage.glow(Color(0.35, 0.3, 0.29).lerp(Color(0.75, 0.17, 0.07), hot), 0.08 + 0.32 * hot))
		for lump in 3:
			var at := Vector3((SimMath.hash2(pick, 5 + lump) - 0.5) * 8.4, 0.04, z + 3.6 * (SimMath.hash2(pick, 9 + lump) - 0.5))
			if absf(at.x) > 1.5:
				bank.blob(0.14 + 0.16 * SimMath.hash2(pick, 13 + lump), at, _varied(Color(0.1, 0.08, 0.08), pick + lump, 0.2), Vector3(1.0, 0.7, 1.0), 0.3, pick + lump, 0)
	put_outside(bank.build(), Vector3.ZERO)

	var lake := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		lake.box(Vector3(120.0, 0.06, 150.0), Vector3(side * 64.6, -0.05, from + 77.0), Garage.glow(Color(0.86, 0.29, 0.08), 0.34))
		for i in 46:
			var pick := i * 5 + int(side)
			var out := pow(SimMath.hash2(pick, 51), 1.6)
			var at := Vector3(side * (6.8 + 58.0 * out), -0.015, from + 3.0 + 118.0 * SimMath.hash2(pick, 52))
			var wide := 1.2 + 4.2 * SimMath.hash2(pick, 53)
			if i % 3 == 0:
				lake.cylinder(wide, wide, 0.03, 8, at, _hot(MOLTEN, 0.9))
			else:
				# Plates of crust.
				lake.cylinder(wide, wide * 1.1, 0.06, 7, at, Garage.glow(Color(0.13, 0.03, 0.02), 0.2))
	put_outside(lake.build(), Vector3.ZERO)

	var rock := ModelKit.new()
	for i in 22:
		var side := 1.0 if i % 2 == 0 else -1.0
		var far := float(i / 2) / 10.0
		var x := side * (17.0 + 34.0 * SimMath.hash2(i, 61))
		var z := from + 12.0 + 112.0 * far
		for column in 5:
			var share: float = [0.55, 1.0, 0.7, 0.3, 0.42][column]
			var tall := (2.5 + 11.0 * far) * share * (0.75 + 0.5 * SimMath.hash2(i * 7 + column, 62))
			var wide := 1.3 + 2.4 * far
			rock.cylinder(wide * 0.55, wide * 1.25, tall, 6, Vector3(x + wide * 0.85 * float(column % 3), tall * 0.5, z + wide * 0.8 * float(column / 3)), _varied(Color(0.07, 0.045, 0.045), i * 7 + column, 0.2))
	# The stage lamps, as at the head of the road: one lit of six.
	rock.box(Vector3(0.3, 7.0, 0.3), Vector3(-6.0, 3.5, from + 15.0), IRON_WORN.darkened(0.3))
	rock.box(Vector3(0.8, 3.4, 0.2), Vector3(-6.0, 5.2, from + 14.9), IRON)
	for i in 6:
		rock.cylinder(0.46, 0.46, 0.08, 9, Vector3(-6.0, 3.8 + 0.57 * float(i), from + 14.76), Garage.glow(Color(0.9, 0.95, 1.0), 0.95) if i == 0 else Color(0.2, 0.08, 0.05), Vector3(HALF_PI, 0.0, 0.0))
	put_outside(rock.build(), Vector3.ZERO)

	# The train seen from behind: a black wagon, the glow of the ladle over it,
	# firelight under the wheels, and its tail lamp.
	var train := ModelKit.new()
	train.box(Vector3(2.7, 1.9, 6.0), Vector3(0.0, 1.5, 3.0), Color(0.03, 0.022, 0.022))
	train.box(Vector3(2.3, 0.7, 5.0), Vector3(0.0, 2.7, 4.0), Color(0.04, 0.026, 0.024))
	train.box(Vector3(1.9, 0.16, 4.0), Vector3(0.0, 3.1, 4.0), _hot(MOLTEN, 0.95))
	train.box(Vector3(2.2, 0.25, 5.6), Vector3(0.0, 0.35, 3.0), Garage.glow(Color(0.7, 0.12, 0.02), 0.6))
	train.cylinder(0.42, 0.42, 0.12, 9, Vector3(0.0, 1.7, -0.1), Garage.glow(Color(1.0, 0.07, 0.04), 1.0), Vector3(HALF_PI, 0.0, 0.0))
	for wagon in 3:
		train.box(Vector3(2.7, 2.5 + 0.4 * float(wagon % 2), 6.4), Vector3(0.0, 1.8, 10.0 + 7.4 * float(wagon)), Color(0.03, 0.022, 0.022))
	_train = put_outside(train.build(), Vector3(0.0, 0.0, 46.0))
