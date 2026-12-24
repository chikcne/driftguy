extends Garage

# The Stilt House: an old forestry checkpoint on the Plains-Rainforest border,
# and the garage is the space underneath it. See design/biomes/rainforest.md,
# section 7.1.
#
# The car stands on a plank deck between two rows of four hardwood posts, with
# the house's joists overhead. There are no walls: each side is an open_side()
# hung with netting, blinds and Efraim's things, which dissolve as a wall's
# fittings do. The back (where the car comes in) and the back of the left side
# carry the rounds, a disc sawn from every stand he cruised. The house itself
# is the roof, and goes when the camera rises to its floor.

const HARDWOOD := Color("#4d372a")
const HARDWOOD_DARK := Color("#37271e")
const DECK := Color("#73604f")
const BAMBOO := Color("#c4aa66")
const BAMBOO_DARK := Color("#917b47")
const RATTAN := Color("#b08a45")
const TIN := Color("#8d5c3e")
const NETTING := Color("#e3ecd9")
const END_GRAIN := Color("#dcc59a")
const BRASS := Color("#dcae3e")
const EARTH := Color("#5c4029")
const WATER := Color("#7fb0a8")
const LAMP_WHITE := Color(1.0, 0.96, 0.86)
const ORCHIDS: Array[Color] = [Color("#d0489a"), Color("#f3e9ee"), Color("#9363cc"), Color("#f0c23e"), Color("#e9689b")]

const DECK_WIDTH := 8.6
const DECK_DEPTH := 11.4
const DECK_TOP := 0.18
const POST_X := 3.75
const POST_Z: Array[float] = [-4.8, -1.6, 1.6, 4.8]
const BEARER_Y := 3.0 # the middle of the two beams the posts carry
const HOUSE_FLOOR := 3.35
const RAMP_LENGTH := 1.7
const FOREST_AHEAD := 52.0 # where the path goes into the trees

var _sways: Array[Dictionary] = []
var _crank: Node3D
var _hook: Node3D
var _drop: Node3D
var _time := 0.0
var _winching: Tween


func _build() -> void:
	camera_home = {"yaw_deg": 36.0, "tilt_deg": 6.5, "distance": 8.3}
	camera_limits = {"min_distance": 5.6, "max_distance": 10.0, "min_tilt_deg": 3.0, "max_tilt_deg": 46.0}
	car_entry = Vector3(0.0, 0.0, -19.0)
	car_exit = Vector3(0.0, 0.0, 21.0)
	car_ramp = 12.0

	# Morning, the sun over the trees ahead and a little to the right: it comes
	# in under the house as far as the bonnet.
	outside("", {"sun_yaw_deg": 27.0, "sun_elevation_deg": 29.0})
	ambience(Color(0.25, 0.33, 0.27))

	floor_slab(Vector2.ZERO, Vector2(11.0, 14.4), EARTH, {"style": "plain", "thickness": 0.1})
	put(_deck(), Vector3.ZERO)
	put(_plank_ramp(), Vector3(0.0, 0.0, -DECK_DEPTH * 0.5 - RAMP_LENGTH))
	put(_plank_ramp(), Vector3(0.0, 0.0, DECK_DEPTH * 0.5 + RAMP_LENGTH), 180.0)
	put(_deck_litter(), Vector3(0.0, DECK_TOP, 0.0))
	park_at(Vector3(0.0, DECK_TOP, 0.0))

	var half_depth := DECK_DEPTH * 0.5
	walls["left"] = open_side(Vector2(-POST_X, -half_depth), Vector2(-POST_X, half_depth), BEARER_Y)
	walls["right"] = open_side(Vector2(POST_X, half_depth), Vector2(POST_X, -half_depth), BEARER_Y)
	walls["back"] = open_side(Vector2(POST_X, -5.4), Vector2(-POST_X, -5.4), BEARER_Y)
	walls["front"] = open_side(Vector2(-POST_X, 5.4), Vector2(POST_X, 5.4), BEARER_Y)
	_house_above()
	_left_side(walls["left"])
	_right_side(walls["right"])
	_back_side(walls["back"])
	_front_side(walls["front"])

	# The pressure lamp over the bonnet: the one lamp in the place.
	put(_pressure_lamp(), Vector3(0.0, 2.25, 1.7))
	lamp(Vector3(0.0, 2.1, 1.7), LAMP_WHITE, 1.7, 9.5)
	# Green daylight coming back in off the grass on either side.
	lamp(Vector3(-5.2, 0.9, -0.5), Color(0.62, 0.95, 0.6), 0.7, 7.5)
	lamp(Vector3(5.2, 0.9, 1.0), Color(0.7, 0.95, 0.62), 0.55, 7.5)

	_forest_ahead()
	_forest_sides()
	_grass_behind()
	_yard()


func stage_changed(stage: String) -> void:
	if _crank == null:
		return
	if _winching != null:
		_winching.kill()
	if stage == "paying":
		# Efraim's winch takes the weight as the weapons come off.
		_winching = create_tween().set_parallel(true)
		_winching.tween_property(_crank, "rotation:x", _crank.rotation.x - TAU * 5.0, 3.4).set_trans(Tween.TRANS_SINE)
		_winching.tween_property(_hook, "position:y", 0.55, 3.4).set_trans(Tween.TRANS_SINE)
	elif stage == "leaving":
		_winching = create_tween()
		_winching.tween_property(_hook, "position:y", 0.0, 1.2).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	super(delta)
	_time += delta
	for sway in _sways:
		var node: Node3D = sway["node"]
		var phase: float = sway["phase"]
		node.rotation.x = float(sway["reach"]) * (sin(_time * 0.9 + phase) + 0.45 * sin(_time * 2.3 + phase * 1.7))
	if _drop != null:
		# One drop off the bamboo spout, about every second and a half.
		var fall := fmod(_time, 1.5) / 0.42
		_drop.visible = fall < 1.0
		_drop.position.y = -0.95 * fall * fall


# --- The building -------------------------------------------------------

# Planks laid the way the car travels, butt-jointed, on bearers.
func _deck() -> ArrayMesh:
	var kit := ModelKit.new()
	var plank := 0.45
	var count := int(round(DECK_WIDTH / plank))
	var half_depth := DECK_DEPTH * 0.5
	for i in count:
		var x := -DECK_WIDTH * 0.5 + DECK_WIDTH * (float(i) + 0.5) / float(count)
		var joint := lerpf(-3.4, 3.4, SimMath.hash2(i, 41))
		for part in 2:
			var from := -half_depth if part == 0 else joint
			var to := joint if part == 0 else half_depth
			var wear := SimMath.hash2(i * 2 + part, 43)
			var tone := DECK.darkened(0.3 * wear) if wear < 0.6 else DECK.lightened(0.25 * (wear - 0.6))
			kit.box(Vector3(DECK_WIDTH / float(count) - 0.03, 0.07, to - from - 0.025), Vector3(x, DECK_TOP - 0.035 - 0.012 * SimMath.hash2(i + part * 7, 47), (from + to) * 0.5), tone)
	for z: float in [-5.3, -2.65, 0.0, 2.65, 5.3]:
		kit.cylinder(0.24, 0.24, DECK_WIDTH + 0.5, 7, Vector3(0.0, 0.03, z), HARDWOOD_DARK, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	return kit.build()


# What lies on the deck: the wet tracks the car came in on, a drip of oil, a
# rattan mat by the desk and leaves blown in under the netting.
func _deck_litter() -> ArrayMesh:
	var kit := ModelKit.new()
	var wet := DECK.darkened(0.4)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			kit.box(Vector3(0.28 - 0.04 * float(i), 0.004, 1.5), Vector3(side * CarBody.HALF_TRACK, 0.002, -4.9 + 1.5 * float(i)), wet.lerp(DECK, 0.25 + 0.22 * float(i)))
	kit.cylinder(0.5, 0.5, 0.004, 8, Vector3(0.25, 0.002, 0.9), Color(0.13, 0.1, 0.09))
	kit.cylinder(0.24, 0.24, 0.004, 7, Vector3(-0.1, 0.002, 1.3), Color(0.13, 0.1, 0.09))
	kit.box(Vector3(1.5, 0.012, 1.9), Vector3(-2.55, 0.006, -2.75), RATTAN.darkened(0.42))
	kit.box(Vector3(1.26, 0.016, 1.66), Vector3(-2.55, 0.008, -2.75), RATTAN.darkened(0.22))
	for stripe in 6:
		kit.box(Vector3(1.26, 0.018, 0.05), Vector3(-2.55, 0.009, -3.45 + 0.28 * float(stripe)), RATTAN.darkened(0.5))
	var leaves: Array[Color] = [Color(0.3, 0.5, 0.2), Color(0.46, 0.54, 0.22), Color(0.6, 0.5, 0.22), Color(0.2, 0.4, 0.2), Color(0.5, 0.34, 0.18)]
	for i in 24:
		var edge := -1.0 if i % 2 == 0 else 1.0
		var drift := pow(SimMath.hash2(i, 101), 2.0)
		var at := Vector3(edge * (4.1 - 2.6 * drift), 0.004, -5.2 + 10.4 * SimMath.hash2(i, 103))
		if i % 5 == 0:
			at = Vector3(-3.6 + 7.2 * SimMath.hash2(i, 105), 0.004, 5.4 - 1.6 * drift)
		kit.box(Vector3(0.16 + 0.1 * SimMath.hash2(i, 107), 0.006, 0.07), at, leaves[i % leaves.size()], Vector3(0.0, TAU * SimMath.hash2(i, 109), 0.0))
	return kit.build()


# Loose planks from the dirt up to the deck; the origin is its low edge.
func _plank_ramp() -> ArrayMesh:
	var kit := ModelKit.new()
	var slope := atan2(DECK_TOP, RAMP_LENGTH)
	var run := sqrt(RAMP_LENGTH * RAMP_LENGTH + DECK_TOP * DECK_TOP)
	for i in 7:
		var x := -1.56 + 0.52 * float(i)
		var tone := DECK.darkened(0.1 + 0.25 * SimMath.hash2(i, 53))
		kit.box(Vector3(0.49, 0.05, run + 0.12 * SimMath.hash2(i, 59)), Vector3(x, DECK_TOP * 0.5 - 0.025, RAMP_LENGTH * 0.5), tone, Vector3(-slope, (SimMath.hash2(i, 61) - 0.5) * 0.03, 0.0))
	return kit.build()


# The house: its bearers, joists and floor from below, and enough of the walls
# and the tin roof to throw the right shadow. It is the garage's roof, so it
# dissolves when the camera comes up to it.
func _house_above() -> void:
	roof = roof_slab(Vector2.ZERO, Vector2(9.6, 12.6), HOUSE_FLOOR, HARDWOOD.lightened(0.06), {"style": "planks", "rafters": false})
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 0.3, 12.9), Vector3(side * POST_X, BEARER_Y, 0.0), HARDWOOD_DARK)
	for i in 17:
		var z := -6.0 + 0.75 * float(i)
		kit.box(Vector3(9.8, 0.2, 0.11), Vector3(0.0, HOUSE_FLOOR - 0.1, z), HARDWOOD if i % 2 == 0 else HARDWOOD.darkened(0.14))
	# Plank walls, a shuttered window a side, and the tin roof with its eaves.
	var wall_y := HOUSE_FLOOR + 0.14 + 1.2
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 2.4, 12.0), Vector3(side * 4.5, wall_y, 0.0), HARDWOOD.lightened(0.1))
		kit.box(Vector3(9.0, 2.4, 0.14), Vector3(0.0, wall_y, side * 6.0), HARDWOOD.lightened(0.04))
		kit.box(Vector3(0.18, 1.0, 1.3), Vector3(side * 4.52, wall_y + 0.1, 1.2), BAMBOO_DARK)
		kit.box(Vector3(5.6, 0.1, 14.2), Vector3(side * 2.62, wall_y + 2.0, 0.0), TIN if side < 0.0 else TIN.darkened(0.12), Vector3(0.0, 0.0, side * 0.42))
		kit.box(Vector3(0.16, 0.12, 14.2), Vector3(side * 5.25, wall_y + 0.82, 0.0), TIN.lightened(0.18))
	_add_cutaway_mesh(roof, kit.build(), Transform3D.IDENTITY)


# A hardwood post with its footing stone, two rattan lashings and the braces
# up to the bearer. Its origin is at the ground.
func _post() -> ArrayMesh:
	var kit := ModelKit.new()
	var top := BEARER_Y - 0.15
	kit.cylinder(0.4, 0.46, top + 0.1, 8, Vector3(0.0, top * 0.5 - 0.05, 0.0), HARDWOOD)
	kit.blob(0.42, Vector3(0.0, 0.0, 0.0), Color(0.42, 0.44, 0.4), Vector3(1.2, 0.45, 1.2), 0.2, 3)
	for y: float in [0.62, 2.42]:
		kit.cylinder(0.47, 0.47, 0.13, 8, Vector3(0.0, y, 0.0), RATTAN)
	for along: float in [-1.0, 1.0]:
		kit.box(Vector3(1.05, 0.13, 0.13), Vector3(along * 0.42, top - 0.42, 0.0), HARDWOOD_DARK, Vector3(0.0, 0.0, -along * PI * 0.25))
	return kit.build()


func _posts(side: GarageWall) -> void:
	for z in POST_Z:
		side.mount(_post(), z + DECK_DEPTH * 0.5, 0.0)


# --- The four sides -----------------------------------------------------

# The car's left (north). From the back: the rounds with the ledger in front
# of them, a bay of netting with the rain barrels beyond it, and the orchids.
func _left_side(side: GarageWall) -> void:
	_posts(side)
	var half_depth := DECK_DEPTH * 0.5
	side.mount(_rounds(2.75, 2.5, 17, 3), -3.2 + half_depth, 0.32, 0.02)
	side.mount(_ledger_desk(), -2.7 + half_depth, DECK_TOP, 0.85)
	side.mount(GarageProps.stool(HARDWOOD.lightened(0.2)), -1.5 + half_depth, DECK_TOP, 1.1, 30.0)
	# A round too big to hang, propped against the post.
	var propped := ModelKit.new()
	_round(propped, Vector3(0.0, 0.52, 0.12), 1.04, 77)
	side.mount(propped.build(), -4.3 + half_depth, DECK_TOP, 0.3).rotate_object_local(Vector3.RIGHT, -0.22)

	side.mount(_blind(2.75, 0.0), 0.0 + half_depth, 2.72, 0.0)
	_hang_net(side, 0.0 + half_depth, 2.7, 2.2, 0.3, 1.0)
	side.mount(_rain_barrels(), -0.2 + half_depth, 0.0, -1.15)
	side.mount(_gutter(10.6), half_depth, 2.66, -0.95)

	side.mount(_blind(2.75, 0.0), 3.2 + half_depth, 2.72, 0.0)
	side.mount(_orchid_rail(2.75), 3.2 + half_depth, 1.2, 0.0)
	_hang_net(side, 2.2 + half_depth, 0.5, 2.3, 0.28, 2.6)
	_hang_net(side, 4.3 + half_depth, 0.45, 2.3, 0.28, 4.1)


# The car's right (south). From the front: the hammock, the saw and machetes,
# and the winch under a blind let half down.
func _right_side(side: GarageWall) -> void:
	_posts(side)
	var half_depth := DECK_DEPTH * 0.5
	side.mount(_blind(2.75, 0.0), half_depth - 3.2, 2.72, 0.0)
	side.mount(_hammock(2.75), half_depth - 3.2, DECK_TOP, 0.42)
	_hang_net(side, half_depth - 4.35, 0.45, 2.3, 0.28, 5.2)

	side.mount(_blind(2.75, 0.0), half_depth, 2.72, 0.0)
	side.mount(_two_man_saw(), half_depth - 0.1, 1.95, 0.06)
	side.mount(_machete_rack(), half_depth - 1.6, 1.45, 0.25)
	_hang_net(side, half_depth + 0.9, 0.5, 2.3, 0.28, 6.4)
	side.mount(GarageProps.crate(0.62, HARDWOOD.lightened(0.22)), half_depth + 0.2, DECK_TOP, 0.5, 12.0)
	side.mount(_rope_coil(), half_depth + 0.2, DECK_TOP + 0.62, 0.5)

	side.mount(_blind(2.75, 1.25), half_depth + 3.2, 2.72, 0.0)
	side.mount(_winch(), half_depth + 3.0, DECK_TOP, 0.85)
	side.mount(GarageProps.jerrycan(Color("#5f7f52")), half_depth + 4.4, DECK_TOP, 0.55, -25.0)


# Behind the car: the rounds either side of the way in and along the beam
# over it.
func _back_side(side: GarageWall) -> void:
	for x: float in [-2.05, 2.05]:
		side.mount(ModelKit.new().cylinder(0.2, 0.24, BEARER_Y, 7, Vector3(0.0, BEARER_Y * 0.5, 0.0), HARDWOOD_DARK).build(), POST_X - x, 0.0)
	side.mount(ModelKit.new().box(Vector3(POST_X * 2.0, 0.22, 0.2), Vector3.ZERO, HARDWOOD_DARK).build(), POST_X, 2.62)
	side.mount(_rounds(1.42, 2.25, 9, 11, 0.7), POST_X - 2.88, 0.32, 0.02)
	side.mount(_rounds(1.42, 2.25, 9, 19, 0.74), POST_X + 2.88, 0.32, 0.02)
	side.mount(_rounds(3.8, 0.52, 7, 29, 0.46, false), POST_X, 2.42, 0.12)


# Ahead: open, with the netting tied back at the corners and the gate's board.
func _front_side(side: GarageWall) -> void:
	_hang_net(side, 0.75, 0.42, 2.3, 0.2, 7.7)
	_hang_net(side, POST_X * 2.0 - 0.75, 0.42, 2.3, 0.2, 8.9)
	side.mount(ModelKit.new().box(Vector3(POST_X * 2.0, 0.2, 0.18), Vector3.ZERO, HARDWOOD_DARK).build(), POST_X, 2.75)
	side.mount(signboard("FORESTRY GATE 3", {"height": 0.2, "board": HARDWOOD.lightened(0.12), "ink": Color("#d9cfae")}), POST_X, 2.42, 0.1)


# --- Efraim's things ----------------------------------------------------

# A rack of bamboo rails hung with discs sawn from trunks, `count` of them,
# the biggest `biggest` metres across. Wall; its origin is the middle of its
# foot.
func _rounds(width: float, height: float, count: int, rounds_seed: int, biggest: float = 0.95, rails: bool = true) -> ArrayMesh:
	var kit := ModelKit.new()
	if rails:
		for share: float in [0.16, 0.52, 0.9]:
			kit.cylinder(0.07, 0.07, width + 0.2, 6, Vector3(0.0, height * share, 0.0), BAMBOO_DARK, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	var hung: Array[Vector3] = [] # x, y, diameter
	for i in count:
		var diameter := lerpf(biggest, 0.17, pow(float(i) / float(maxi(count - 1, 1)), 0.55))
		for attempt in 80:
			var pick := rounds_seed * 977 + i * 61 + attempt * 7
			var at := Vector2((SimMath.hash2(pick, 1) - 0.5) * maxf(width - diameter, 0.0), diameter * 0.5 + SimMath.hash2(pick, 2) * maxf(height - diameter, 0.0))
			var clear := true
			for other in hung:
				if at.distance_to(Vector2(other.x, other.y)) < (diameter + other.z) * 0.5 + 0.035:
					clear = false
					break
			if clear:
				hung.append(Vector3(at.x, at.y, diameter))
				_round(kit, Vector3(at.x, at.y, 0.07 + 0.05 * SimMath.hash2(pick, 3)), diameter, pick)
				break
	return kit.build()


# One disc facing +Z: bark, pale end-grain, its growth rings a little off
# centre, and the brass tag nailed at its heart.
func _round(kit: ModelKit, at: Vector3, diameter: float, pick: int) -> void:
	var flat := Vector3(GarageProps.HALF_PI, 0.0, 0.0)
	var bark := HARDWOOD.lerp(Color(0.36, 0.33, 0.27), SimMath.hash2(pick, 11))
	var grain := END_GRAIN.lerp(Color("#c59f6c"), SimMath.hash2(pick, 12) * 0.8).lerp(Color("#ecdcbc"), SimMath.hash2(pick, 13) * 0.5)
	var heart := Vector2(SimMath.hash2(pick, 14) - 0.5, SimMath.hash2(pick, 15) - 0.5) * diameter * 0.22
	kit.cylinder(diameter, diameter, 0.08, 12, at, bark, flat)
	kit.cylinder(diameter * 0.9, diameter * 0.9, 0.09, 12, at, grain, flat)
	var rings := clampi(int(diameter / 0.13), 1, 6)
	for ring in rings:
		var inward := float(ring + 1) / float(rings + 1)
		var across := diameter * 0.9 * (1.0 - inward)
		var tone := grain.darkened(0.2) if ring % 2 == 0 else grain.lightened(0.04)
		kit.cylinder(across, across, 0.09 + 0.008 * float(ring + 1), 12, at + Vector3(heart.x * inward, heart.y * inward, 0.0), tone, flat)
	kit.box(Vector3(0.06, 0.042, 0.012), at + Vector3(heart.x, heart.y, 0.05 + 0.004 * float(rings + 1)), Garage.glow(BRASS, 0.12), Vector3(0.0, 0.0, (SimMath.hash2(pick, 16) - 0.5) * 0.6))


# The standing desk and the ledger, open, with the pen in its gutter. Its
# origin is the middle of its foot and it faces +Z.
func _ledger_desk() -> ArrayMesh:
	var kit := ModelKit.new()
	var tilt := Vector3(0.24, 0.0, 0.0)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.26, 0.26]:
			kit.box(Vector3(0.09, 1.1 if z < 0.0 else 0.98, 0.09), Vector3(x, 0.55 if z < 0.0 else 0.49, z), HARDWOOD_DARK)
	kit.box(Vector3(1.1, 0.05, 0.6), Vector3(0.0, 0.42, 0.0), HARDWOOD)
	kit.box(Vector3(1.24, 0.07, 0.82), Vector3(0.0, 1.07, 0.0), HARDWOOD.lightened(0.12), tilt)
	kit.box(Vector3(1.24, 0.07, 0.07), Vector3(0.0, 1.0, 0.4), HARDWOOD_DARK, tilt)
	# The book: boards, two blocks of pages, ruled lines, a ribbon, the pen.
	kit.box(Vector3(1.04, 0.035, 0.68), Vector3(0.0, 1.12, 0.0), Color("#5a2f25"), tilt)
	for half: float in [-1.0, 1.0]:
		kit.box(Vector3(0.48, 0.07, 0.62), Vector3(half * 0.25, 1.16, 0.0), Color("#eadfc2"), Vector3(0.24, 0.0, half * 0.05))
		for line in 7:
			var z := -0.24 + 0.075 * float(line)
			var written := 0.4 if half > 0.0 and line > 3 else (0.28 + 0.12 * SimMath.hash2(line, 71))
			if half > 0.0 and line > 4:
				continue
			kit.box(Vector3(written, 0.004, 0.018), Vector3(half * 0.25 - (0.4 - written) * 0.5 * half, 1.203 - z * 0.235, z), Color("#3b3550"), Vector3(0.24, 0.0, half * 0.05))
	kit.box(Vector3(0.04, 0.012, 0.74), Vector3(0.02, 1.2, 0.05), Color("#b03a2c"), tilt)
	kit.box(Vector3(0.022, 0.022, 0.3), Vector3(-0.01, 1.215, 0.12), Palette.INK, Vector3(0.24, 0.5, 0.0))
	kit.cylinder(0.09, 0.11, 0.1, 7, Vector3(0.52, 1.2, -0.28), Color("#2c3046"))
	# Tags that came back without a tree, in a tin.
	kit.cylinder(0.16, 0.16, 0.1, 8, Vector3(-0.5, 1.2, -0.27), Palette.METAL)
	kit.box(Vector3(0.07, 0.012, 0.05), Vector3(-0.48, 1.26, -0.27), Garage.glow(BRASS, 0.35), Vector3(0.3, 0.6, 0.0))
	# The girthing tape, hung over the corner.
	kit.box(Vector3(0.03, 0.5, 0.012), Vector3(0.63, 0.86, 0.3), Color("#e8d9a8"))
	return kit.build()


# A split-bamboo blind on its roll, let down `drop` metres. Wall; the origin
# is the middle of the roll.
func _blind(width: float, drop: float) -> ArrayMesh:
	var kit := ModelKit.new()
	var slats := int(drop / 0.075)
	var rolled := 0.3 - 0.1 * clampf(drop / 2.4, 0.0, 1.0)
	kit.cylinder(rolled, rolled, width, 8, Vector3(0.0, -float(slats) * 0.075 if slats > 0 else 0.0, 0.0), BAMBOO, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	for i in slats:
		kit.box(Vector3(width, 0.066, 0.025), Vector3(0.0, -0.075 * float(i) + 0.04, 0.0), BAMBOO if i % 2 == 0 else BAMBOO_DARK.lightened(0.12))
	for x: float in [-width * 0.32, width * 0.32]:
		kit.box(Vector3(0.035, float(slats) * 0.075 + 0.36, 0.34), Vector3(x, -float(slats) * 0.0375 + 0.02, 0.0), RATTAN.darkened(0.2))
	return kit.build()


# Mosquito netting hung from a rail `along_m` along a side, `width` wide and
# `drop` long, which moves in the draught. A narrow one is a net tied back.
func _hang_net(side: GarageWall, along_m: float, width: float, drop: float, out: float, phase: float) -> void:
	var kit := ModelKit.new()
	var folds := maxi(2, int(width / 0.34))
	for i in folds:
		var x := -width * 0.5 + width * (float(i) + 0.5) / float(folds)
		var fall := drop * (0.97 + 0.03 * SimMath.hash2(i, int(phase * 10.0)))
		kit.box(Vector3(width / float(folds) + 0.01, fall, 0.02), Vector3(x, -fall * 0.5, 0.03 * float(i % 2)), NETTING if i % 2 == 0 else NETTING.darkened(0.08))
	if width < 0.8:
		kit.box(Vector3(width + 0.06, 0.07, 0.1), Vector3(0.0, -drop * 0.55, 0.015), RATTAN)
	var cloth := MeshInstance3D.new()
	cloth.mesh = kit.build()
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var swing := Node3D.new()
	swing.add_child(cloth)
	var hung := Node3D.new()
	hung.add_child(swing)
	side.mount(hung, along_m, 2.78, out)
	side.sheer(hung, 0.5)
	_sways.append({"node": swing, "phase": phase, "reach": 0.035 if width > 0.8 else 0.02})


# Orchids growing in cut tin cans along a bamboo beam. Wall; the origin is the
# middle of the beam.
func _orchid_rail(width: float) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(0.1, 0.1, width + 0.3, 7, Vector3.ZERO, BAMBOO, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	var tins: Array[Color] = [Palette.METAL, Palette.RUST, Color("#a33b2e"), Palette.TEAL, Palette.RAIDER_BONE, Palette.RUST_LIGHT, Palette.METAL]
	for i in tins.size():
		var x := -width * 0.5 + 0.3 + (width - 0.6) * float(i) / float(tins.size() - 1)
		var tall := 0.16 + 0.07 * SimMath.hash2(i, 81)
		kit.cylinder(0.15, 0.14, tall, 8, Vector3(x, 0.05 + tall * 0.5, 0.02), tins[i])
		for leaf in 3:
			var yaw := float(leaf) * 2.1 + float(i)
			kit.box(Vector3(0.07, 0.02, 0.34), Vector3(x + sin(yaw) * 0.12, 0.1 + tall + 0.06, 0.02 + cos(yaw) * 0.12), Color(0.24, 0.5, 0.22) if leaf % 2 == 0 else Color(0.36, 0.6, 0.26), Vector3(-0.5, yaw, 0.0))
		# The spike arches out over the deck and carries the flowers.
		var bloom := ORCHIDS[i % ORCHIDS.size()]
		var reach := 0.22 + 0.16 * SimMath.hash2(i, 83)
		kit.box(Vector3(0.02, 0.5, 0.02), Vector3(x, 0.3 + tall, 0.02 + reach * 0.5), Color(0.3, 0.46, 0.2), Vector3(0.75, 0.0, 0.0))
		for flower in 3:
			var hang := float(flower) * 0.11
			kit.blob(0.075, Vector3(x + (SimMath.hash2(i * 3 + flower, 85) - 0.5) * 0.08, 0.46 + tall - hang * 0.6, reach + 0.04 + hang), Garage.glow(bloom, 0.3), Vector3(1.0, 0.8, 0.7), 0.3, i * 3 + flower, 0)
	return kit.build()


# A hammock slung between two posts `span` apart, with a blanket in it. Its
# origin is the floor under its middle and it hangs along X.
func _hammock(span: float) -> ArrayMesh:
	var kit := ModelKit.new()
	var cloths: Array[Color] = [Color("#c9a55a"), Color("#e8dcb8"), Color("#b5482f"), Color("#e8dcb8"), Color("#c9a55a")]
	var parts := 11
	var bed := span - 0.9
	var before := Vector2(-bed * 0.5, 1.72)
	for i in parts:
		var share := (float(i) + 1.0) / float(parts)
		var here := Vector2(lerpf(-bed * 0.5, bed * 0.5, share), 1.2 + 0.52 * pow(absf(share - 0.5) * 2.0, 2.0))
		var middle := (before + here) * 0.5
		var slope := atan2(here.y - before.y, here.x - before.x)
		var across := 0.84 - 0.34 * pow(absf(share - 0.55) * 2.0, 2.0)
		for stripe in cloths.size():
			var z := across * ((float(stripe) + 0.5) / float(cloths.size()) - 0.5)
			kit.box(Vector3(before.distance_to(here) + 0.03, 0.03, across / float(cloths.size()) + 0.004), Vector3(middle.x, middle.y, z), cloths[stripe], Vector3(0.0, 0.0, -slope))
		before = here
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.05, 0.6), Vector3(end * bed * 0.5, 1.74, 0.0), HARDWOOD.lightened(0.25))
	for end: float in [-1.0, 1.0]:
		var from := Vector2(end * bed * 0.5, 1.72)
		var to := Vector2(end * (span * 0.5 + 0.2), 2.3)
		var rope := (from + to) * 0.5
		kit.box(Vector3(from.distance_to(to), 0.035, 0.035), Vector3(rope.x, rope.y, 0.0), Palette.ROPE_LIGHT, Vector3(0.0, 0.0, -atan2(to.y - from.y, to.x - from.x)))
	kit.blob(0.3, Vector3(0.45, 1.24, 0.0), Color("#5b6d4a"), Vector3(1.4, 0.45, 1.0), 0.2, 9)
	return kit.build()


# The two-man saw on its pegs. Wall; the origin is the middle of the blade.
func _two_man_saw() -> ArrayMesh:
	var kit := ModelKit.new()
	var steel := Color("#aab0ae")
	kit.box(Vector3(2.0, 0.17, 0.012), Vector3(0.0, 0.0, 0.03), steel, Vector3(0.0, 0.0, 0.03))
	for tooth in 26:
		var x := -0.96 + 1.92 * float(tooth) / 25.0
		kit.box(Vector3(0.05, 0.05, 0.012), Vector3(x, -0.105 + 0.03 * x, 0.03), steel.darkened(0.12), Vector3(0.0, 0.0, PI * 0.25))
	for end: float in [-1.0, 1.0]:
		kit.cylinder(0.05, 0.05, 0.42, 6, Vector3(end * 1.03, 0.12 + 0.03 * end, 0.03), HARDWOOD.lightened(0.25))
		kit.box(Vector3(0.03, 0.03, 0.14), Vector3(end * 0.7, 0.11, 0.0), Palette.METAL_DARK)
	return kit.build()


# Machetes on a board lashed to a post. Wall; the origin is the middle.
func _machete_rack() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.62, 0.95, 0.04), Vector3(0.0, 0.0, 0.02), HARDWOOD.lightened(0.14))
	for i in 4:
		var x := -0.21 + 0.14 * float(i)
		var lean := (SimMath.hash2(i, 91) - 0.5) * 0.14
		var blade := 0.5 + 0.1 * SimMath.hash2(i, 93)
		kit.box(Vector3(0.065, blade, 0.012), Vector3(x, 0.02 - blade * 0.5 + 0.22, 0.055), Color("#b6bbb7"), Vector3(0.0, 0.0, lean))
		kit.box(Vector3(0.05, 0.19, 0.035), Vector3(x, 0.34, 0.055), HARDWOOD_DARK if i % 2 == 0 else Palette.CAR_STRIPE.darkened(0.25), Vector3(0.0, 0.0, lean))
	kit.box(Vector3(0.66, 0.035, 0.06), Vector3(0.0, 0.22, 0.05), RATTAN)
	return kit.build()


func _rope_coil() -> ArrayMesh:
	var kit := ModelKit.new()
	for turn in 4:
		kit.cylinder(0.5 - 0.02 * float(turn), 0.5 - 0.02 * float(turn), 0.055, 10, Vector3(0.0, 0.03 + 0.05 * float(turn), 0.0), Palette.ROPE_LIGHT if turn % 2 == 0 else Palette.ROPE)
	kit.cylinder(0.26, 0.26, 0.21, 8, Vector3(0.0, 0.11, 0.0), HARDWOOD_DARK)
	return kit.build()


# The hand-cranked winch that takes the weapons' weight: a timber frame, a
# drum of rope, the crank, and its line up over a block on the joists to a
# hook. It faces +Z; the origin is the middle of its foot.
func _winch() -> Node3D:
	var node := Node3D.new()
	var frame := ModelKit.new()
	for x: float in [-0.48, 0.48]:
		for lean: float in [-1.0, 1.0]:
			frame.box(Vector3(0.1, 1.12, 0.1), Vector3(x, 0.52, lean * 0.2), HARDWOOD, Vector3(lean * 0.36, 0.0, 0.0))
		frame.box(Vector3(0.12, 0.1, 0.95), Vector3(x, 0.05, 0.0), HARDWOOD_DARK)
	frame.box(Vector3(1.1, 0.09, 0.09), Vector3(0.0, 0.2, -0.36), HARDWOOD_DARK)
	frame.box(Vector3(1.1, 0.09, 0.09), Vector3(0.0, 0.2, 0.36), HARDWOOD_DARK)
	# The line: up from the drum to a block under the joists, and down to the hook.
	var block := Vector3(0.0, 2.72 - DECK_TOP, 1.55)
	var drum := Vector3(0.0, 0.95, 0.0)
	var line := (block + drum) * 0.5
	frame.box(Vector3(0.03, drum.distance_to(block), 0.03), line, Palette.ROPE_LIGHT, Vector3(atan2(block.z - drum.z, block.y - drum.y), 0.0, 0.0))
	frame.box(Vector3(0.16, 0.24, 0.14), block, HARDWOOD_DARK)
	frame.cylinder(0.2, 0.2, 0.06, 8, block + Vector3(0.0, -0.02, 0.0), Palette.METAL, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	frame.box(Vector3(0.03, 0.4, 0.03), block + Vector3(0.0, 0.3, 0.0), Palette.ROPE)
	var body := MeshInstance3D.new()
	body.mesh = frame.build()
	node.add_child(body)

	_crank = Node3D.new()
	_crank.position = Garage.to_godot(drum)
	var turning := MeshInstance3D.new()
	turning.mesh = ModelKit.new() \
		.cylinder(0.34, 0.34, 0.78, 9, Vector3.ZERO, Palette.ROPE, Vector3(0.0, 0.0, GarageProps.HALF_PI)) \
		.cylinder(0.46, 0.46, 0.05, 10, Vector3(-0.4, 0.0, 0.0), HARDWOOD_DARK, Vector3(0.0, 0.0, GarageProps.HALF_PI)) \
		.cylinder(0.46, 0.46, 0.05, 10, Vector3(0.4, 0.0, 0.0), HARDWOOD_DARK, Vector3(0.0, 0.0, GarageProps.HALF_PI)) \
		.box(Vector3(0.05, 0.44, 0.06), Vector3(-0.62, 0.2, 0.0), Palette.METAL) \
		.box(Vector3(0.3, 0.05, 0.05), Vector3(-0.52, 0.0, 0.0), Palette.METAL) \
		.cylinder(0.07, 0.07, 0.26, 6, Vector3(-0.74, 0.4, 0.0), HARDWOOD.lightened(0.3), Vector3(0.0, 0.0, GarageProps.HALF_PI)) \
		.build()
	_crank.add_child(turning)
	node.add_child(_crank)

	_hook = Node3D.new()
	var hanging := MeshInstance3D.new()
	hanging.mesh = ModelKit.new() \
		.box(Vector3(0.03, 0.9, 0.03), block + Vector3(0.0, -0.57, 0.06), Palette.ROPE_LIGHT) \
		.box(Vector3(0.1, 0.16, 0.08), block + Vector3(0.0, -1.08, 0.06), Palette.METAL_DARK) \
		.box(Vector3(0.16, 0.045, 0.05), block + Vector3(0.04, -1.2, 0.06), Palette.METAL) \
		.build()
	_hook.add_child(hanging)
	node.add_child(_hook)
	return node


# Two rain barrels under the bamboo spout, and the drop falling from it. The
# origin is the ground between them; the spout comes down from +Z.
func _rain_barrels() -> Node3D:
	var node := Node3D.new()
	var kit := ModelKit.new()
	var staves := Color("#5f4a38")
	for x: float in [-0.45, 0.42]:
		var tall := 0.98 if x < 0.0 else 0.8
		kit.cylinder(0.7, 0.62, tall, 10, Vector3(x, tall * 0.5, 0.0), staves if x < 0.0 else staves.lightened(0.1))
		for band: float in [0.22, 0.72]:
			kit.cylinder(0.72, 0.7, 0.05, 10, Vector3(x, tall * band, 0.0), Palette.METAL_DARK)
		kit.cylinder(0.6, 0.6, 0.02, 10, Vector3(x, tall - 0.03, 0.0), Garage.glow(WATER, 0.25))
	# The spout: split bamboo coming down off the gutter.
	kit.cylinder(0.1, 0.1, 1.5, 6, Vector3(-0.45, 2.2, 0.35), BAMBOO, Vector3(0.55, 0.0, 0.0))
	kit.cylinder(0.11, 0.11, 0.05, 6, Vector3(-0.45, 1.6, -0.02), BAMBOO_DARK, Vector3(0.55, 0.0, 0.0))
	var body := MeshInstance3D.new()
	body.mesh = kit.build()
	node.add_child(body)
	var falling := Node3D.new()
	falling.position = Garage.to_godot(Vector3(-0.45, 1.56, -0.06))
	_drop = MeshInstance3D.new()
	(_drop as MeshInstance3D).mesh = ModelKit.new().box(Vector3(0.03, 0.1, 0.03), Vector3.ZERO, Garage.glow(Color(0.85, 0.95, 0.92), 0.5)).build()
	falling.add_child(_drop)
	node.add_child(falling)
	return node


# The rusted tin gutter under the eave, falling toward the barrels. Wall; the
# origin is its middle.
func _gutter(length: float) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(length, 0.035, 0.2), Vector3(0.0, 0.0, 0.0), TIN.lightened(0.1), Vector3(0.0, 0.0, 0.012))
	kit.box(Vector3(length, 0.12, 0.03), Vector3(0.0, 0.05, 0.1), TIN, Vector3(0.0, 0.0, 0.012))
	kit.box(Vector3(length, 0.12, 0.03), Vector3(0.0, 0.05, -0.1), TIN.darkened(0.15), Vector3(0.0, 0.0, 0.012))
	for i in 5:
		var x := -length * 0.5 + length * (float(i) + 0.5) / 5.0
		kit.box(Vector3(0.04, 0.3, 0.04), Vector3(x, 0.2, -0.02), Palette.METAL_DARK)
	return kit.build()


# The pressure lamp on its wire; the origin is the mantle.
func _pressure_lamp() -> ArrayMesh:
	var lit := Garage.glow(LAMP_WHITE, 0.95)
	return ModelKit.new() \
		.box(Vector3(0.015, 0.75, 0.015), Vector3(0.0, 0.62, 0.0), Palette.METAL_DARK) \
		.cylinder(0.3, 0.12, 0.08, 8, Vector3(0.0, 0.24, 0.0), Palette.METAL_DARK) \
		.cylinder(0.2, 0.26, 0.1, 8, Vector3(0.0, 0.16, 0.0), Palette.METAL) \
		.cylinder(0.2, 0.2, 0.24, 8, Vector3(0.0, 0.0, 0.0), lit) \
		.blob(0.1, Vector3.ZERO, Garage.glow(Color.WHITE, 0.97), Vector3.ONE, 0.05, 2, 0) \
		.cylinder(0.24, 0.3, 0.17, 8, Vector3(0.0, -0.2, 0.0), BRASS.darkened(0.25)) \
		.cylinder(0.05, 0.05, 0.14, 5, Vector3(0.17, -0.18, 0.0), Palette.METAL_DARK, Vector3(0.0, 0.0, 1.0)) \
		.build()


# --- The land -----------------------------------------------------------

# Ahead (east): the path across the cut grass and into the black archway in
# the forest wall, a trail marker either side of it and mist lying in it.
func _forest_ahead() -> void:
	var deck_end := DECK_DEPTH * 0.5 + RAMP_LENGTH
	put_outside(GarageProps.road(FOREST_AHEAD - deck_end + 14.0, 4.6, WorldLook.biome_ground(biome_id)["path_dirt"]), Vector3(0.0, 0.0, deck_end - 0.3))
	put_outside(_barrier(), Vector3(0.0, 0.0, 13.2))

	# The archway: a hole of black between two great trunks, limbs meeting over it.
	var dark := Color(0.025, 0.05, 0.04)
	put_outside(ModelKit.new() \
		.box(Vector3(9.4, 9.0, 5.0), Vector3(0.0, 4.5, 3.4), dark) \
		.box(Vector3(12.0, 1.2, 1.2), Vector3(0.6, 9.0, 0.6), Color(0.3, 0.23, 0.17), Vector3(0.0, 0.0, 0.1)) \
		.blob(4.4, Vector3(-1.5, 11.2, 1.0), Color(0.13, 0.33, 0.18), Vector3(1.6, 0.55, 1.0), 0.25, 3) \
		.blob(3.6, Vector3(3.6, 10.6, 0.6), Color(0.2, 0.44, 0.2), Vector3(1.4, 0.55, 1.0), 0.25, 7) \
		.build(), Vector3(0.0, 0.0, FOREST_AHEAD))
	for side: float in [-1.0, 1.0]:
		scenery("spire", Vector3(side * 7.4, 0.0, FOREST_AHEAD + 0.6), 40.0 + 70.0 * side, 1.12)
		put_outside(_trail_marker(), Vector3(side * 3.1, 0.0, FOREST_AHEAD - 5.0), -14.0 * side)
		scenery("shrub", Vector3(side * 4.4, 0.0, FOREST_AHEAD - 2.5), 30.0 * side, 1.6)
	for i in 7:
		var mist := put_outside(ModelKit.new().blob(1.0, Vector3.ZERO, Garage.glow(Color(0.86, 0.95, 0.9), 0.3), Vector3(2.6, 0.4, 1.3), 0.2, i, 1).build(), Vector3(-7.5 + 2.6 * float(i), 0.5 + 0.25 * SimMath.hash2(i, 5), FOREST_AHEAD - 3.5 + 2.0 * SimMath.hash2(i, 6)), 0.0, 1.0 + 0.5 * SimMath.hash2(i, 7))
		(mist as MeshInstance3D).set_instance_shader_parameter(&"cutaway", 0.45)
		(mist as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree_line(Vector2(-58.0, FOREST_AHEAD + 2.0), Vector2(-8.5, FOREST_AHEAD + 2.0), 1)
	_tree_line(Vector2(8.5, FOREST_AHEAD + 2.0), Vector2(58.0, FOREST_AHEAD + 2.0), 2)


# The forest wall coming round on both sides, so every side of the deck looks
# out on green. It falls back behind the house, where the grassland starts.
func _forest_sides() -> void:
	for side: float in [-1.0, 1.0]:
		_tree_line(Vector2(side * 58.0, FOREST_AHEAD + 2.0), Vector2(side * 37.0, 26.0), 3 if side < 0.0 else 5)
		_tree_line(Vector2(side * 37.0, 26.0), Vector2(side * 35.0, -14.0), 4 if side < 0.0 else 6)
		_tree_line(Vector2(side * 35.0, -14.0), Vector2(side * 62.0, -48.0), 7 if side < 0.0 else 8)


# A stretch of forest edge: a dark mass, great trees standing in front of it
# two deep, smaller ones in front of those and ferns at the foot.
func _tree_line(from: Vector2, to: Vector2, line_seed: int) -> void:
	var length := from.distance_to(to)
	var along := (to - from) / length
	var away := Vector2(-along.y, along.x)
	if away.dot((from + to) * 0.5) < 0.0:
		# Run it the other way, so that the mass's own +Z is away from the house.
		from = to
		along = -along
		away = -away
	var steps := int(length / 6.8)
	var mass := ModelKit.new()
	for i in steps:
		var share := (float(i) + 0.5) / float(steps)
		var pick := line_seed * 211 + i * 13
		var at := from + along * length * share
		var front := at + away * (1.5 * SimMath.hash2(pick, 1))
		scenery("spire", Vector3(front.x, 0.0, front.y), 360.0 * SimMath.hash2(pick, 2), 0.95 + 0.4 * SimMath.hash2(pick, 3))
		var behind := at + along * 3.4 + away * (8.0 + 3.0 * SimMath.hash2(pick, 4))
		scenery("spire", Vector3(behind.x, 0.0, behind.y), 360.0 * SimMath.hash2(pick, 5), 1.15 + 0.4 * SimMath.hash2(pick, 6))
		if i % 2 == 0:
			var near := at - away * (3.5 + 3.0 * SimMath.hash2(pick, 7)) + along * 2.0
			scenery("deadTree", Vector3(near.x, 0.0, near.y), 360.0 * SimMath.hash2(pick, 8), 1.3 + 0.6 * SimMath.hash2(pick, 9))
		else:
			var foot := at - away * (4.5 + 2.5 * SimMath.hash2(pick, 10))
			scenery("cactus" if i % 4 == 1 else "shrub", Vector3(foot.x, 0.0, foot.y), 360.0 * SimMath.hash2(pick, 11), 1.5 + 0.8 * SimMath.hash2(pick, 12))
		# The mass behind, in the line's own space (X along it, Z away).
		var deep := Color(0.07, 0.19, 0.12).lerp(Color(0.13, 0.31, 0.16), SimMath.hash2(pick, 13))
		mass.blob(5.4, Vector3(length * share, 5.0 + 2.5 * SimMath.hash2(pick, 14), 6.0), deep, Vector3(1.0, 1.25, 0.8), 0.25, pick, 1)
		mass.blob(4.6, Vector3(length * share + 3.4, 11.5 + 2.0 * SimMath.hash2(pick, 15), 9.0), deep.lightened(0.1), Vector3(1.1, 0.9, 0.8), 0.25, pick + 5, 1)
	if steps > 0:
		mass.box(Vector3(length, 5.0, 2.0), Vector3(length * 0.5, 2.5, 7.0), Color(0.04, 0.09, 0.07))
		put_outside(mass.build(), Vector3(from.x, 0.0, from.y), rad_to_deg(atan2(away.x, away.y)))


# Behind (west): the path coming in off the Plains.
func _grass_behind() -> void:
	var deck_end := DECK_DEPTH * 0.5 + RAMP_LENGTH
	put_outside(GarageProps.road(190.0, 4.6, WorldLook.biome_ground(biome_id)["path_dirt"]), Vector3(0.0, 0.0, -deck_end + 0.3), 180.0)
	for i in 16:
		var side := -1.0 if i % 2 == 0 else 1.0
		var out := 5.0 + 22.0 * SimMath.hash2(i, 31)
		scenery("shrub", Vector3(side * out, 0.0, -16.0 - 62.0 * SimMath.hash2(i, 33)), 360.0 * SimMath.hash2(i, 35), 1.0 + 0.6 * SimMath.hash2(i, 37), "plains")
	scenery("deadTree", Vector3(-14.0, 0.0, -44.0), 30.0, 1.5, "plains")
	scenery("deadTree", Vector3(19.0, 0.0, -70.0), 200.0, 1.8, "plains")
	scenery("rockB", Vector3(11.0, 0.0, -30.0), 70.0, 1.2, "plains")
	scenery("cactus", Vector3(-24.0, 0.0, -62.0), 0.0, 1.3, "plains")


# Round the house, beyond where the camera goes: the woodpile, a chopping
# stump, young trees and ferns.
func _yard() -> void:
	var logs := ModelKit.new()
	for row in 3:
		for i in 5 - row:
			var tone := HARDWOOD.lightened(0.1 + 0.2 * SimMath.hash2(row * 7 + i, 3))
			logs.cylinder(0.5, 0.5, 2.6, 7, Vector3(-1.0 + 0.5 * float(i) + 0.25 * float(row), 0.25 + 0.44 * float(row), 0.0), tone, Vector3(GarageProps.HALF_PI, 0.0, 0.0))
			logs.cylinder(0.42, 0.42, 2.62, 7, Vector3(-1.0 + 0.5 * float(i) + 0.25 * float(row), 0.25 + 0.44 * float(row), 0.0), END_GRAIN.darkened(0.1), Vector3(GarageProps.HALF_PI, 0.0, 0.0))
	put_outside(logs.build(), Vector3(-11.5, 0.0, 4.0), 12.0)
	put_outside(ModelKit.new() \
		.cylinder(0.9, 1.05, 0.55, 9, Vector3(0.0, 0.27, 0.0), HARDWOOD.lightened(0.15)) \
		.cylinder(0.82, 0.82, 0.02, 9, Vector3(0.0, 0.555, 0.0), END_GRAIN) \
		.box(Vector3(0.05, 0.7, 0.05), Vector3(0.1, 0.9, 0.0), HARDWOOD.lightened(0.3), Vector3(0.0, 0.0, 0.5)) \
		.box(Vector3(0.22, 0.14, 0.04), Vector3(-0.08, 0.62, 0.0), Palette.METAL, Vector3(0.0, 0.0, 0.5)) \
		.build(), Vector3(-11.8, 0.0, 0.2))
	scenery("deadTree", Vector3(-13.5, 0.0, -9.0), 40.0, 1.5)
	scenery("deadTree", Vector3(14.5, 0.0, 6.5), 130.0, 1.7)
	scenery("deadTree", Vector3(17.0, 0.0, -12.0), 250.0, 1.35)
	scenery("deadTree", Vector3(-19.0, 0.0, 15.0), 310.0, 1.9)
	for i in 14:
		var around := float(i) / 14.0 * TAU + 0.4
		var out := 11.5 + 5.0 * SimMath.hash2(i, 21)
		scenery("shrub" if i % 3 != 0 else "cactus", Vector3(sin(around) * out * 0.95, 0.0, cos(around) * out), 360.0 * SimMath.hash2(i, 23), 1.2 + 0.7 * SimMath.hash2(i, 25))
	scenery("rockA", Vector3(12.5, 0.0, -3.0), 20.0, 0.9)


# The checkpoint's bar: a bamboo pole on a post, weighted with a basket of
# stones and standing open.
func _barrier() -> ArrayMesh:
	var kit := ModelKit.new()
	var swing := 1.05
	var pivot := Vector3(-3.6, 1.15, 0.0)
	for z: float in [-0.14, 0.14]:
		kit.box(Vector3(0.14, 1.4, 0.1), Vector3(pivot.x, 0.7, z), HARDWOOD)
	kit.cylinder(0.11, 0.15, 7.4, 6, pivot + Vector3(cos(swing), sin(swing), 0.0) * 2.9, BAMBOO, Vector3(0.0, 0.0, GarageProps.HALF_PI - swing))
	kit.box(Vector3(0.5, 0.45, 0.5), pivot - Vector3(cos(swing), sin(swing), 0.0) * 0.75, RATTAN.darkened(0.2), Vector3(0.0, 0.0, -swing))
	kit.box(Vector3(0.05, 0.5, 0.36), pivot + Vector3(cos(swing), sin(swing), 0.0) * 6.3 + Vector3(0.0, -0.3, 0.0), Color("#c7392b"))
	kit.box(Vector3(0.14, 1.0, 0.14), Vector3(3.6, 0.5, 0.0), HARDWOOD)
	kit.box(Vector3(0.3, 0.06, 0.2), Vector3(3.6, 1.02, 0.0), HARDWOOD_DARK)
	return kit.build()


# A stake with a strip of pale tin, as stands every 40 m along the path.
func _trail_marker() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.1, 1.7, 0.1), Vector3(0.0, 0.85, 0.0), HARDWOOD.lightened(0.2), Vector3(0.0, 0.0, 0.04)) \
		.box(Vector3(0.14, 0.42, 0.02), Vector3(0.03, 1.42, 0.06), Color("#dfe3d6")) \
		.build()
