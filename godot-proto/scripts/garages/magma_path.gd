extends Garage

# The Headworks: the pump hall at the head of the Cold Road, Pump One of
# twelve, kept by Marit Kessel, Warden of the Main.
# See design/biomes/magma.md, section 8.
#
# A long hall cut square into basalt and lined to shoulder height with
# white-glazed brick gone grey. The car stands on a steel grating over the
# coolant sump, which lights the room from the floor through a knee-high mist.
# On the car's left the two coolant mains run down the hall and out through the
# far wall, with three flywheels turning between them, never quite in step. The
# tide board fills the wall behind, with the warden's desk and the one warm
# lamp under it. The twelve pump gauges are on the car's right. Ahead is the
# guillotine door, half raised, and the Cold Road running out into the glow.

const BASALT := Color(0.15, 0.16, 0.19)
const GLAZE := Color("#a9b0ae")
const GLAZE_EDGE := Color("#4a5f5c")
const FLOOR := Color(0.2, 0.22, 0.25)
const STEEL := Color("#4a525b")
const STEEL_DARK := Color("#262b32")
const GRATING := Color("#5b656f")
const LAGGING := Color("#a3adb5")
const RIME := Color("#dcecf5")
const BRASS := Color("#b07f4c")
const PUMP_GREEN := Color("#3d5751")
const WHEEL_RED := Color("#7c3b34")
const SLATE := Color(0.105, 0.12, 0.14)
const CHALK := Color(0.86, 0.9, 0.92)
const CHALK_OLD := Color(0.62, 0.62, 0.54) # her mother's hand
const DRUM_BLUE := Color("#2f5f8f")
const WOOD := Color("#5a4434")
const ENAMEL := Color("#d8dcd6")
const INK := Color("#1b1d21")
const COOLANT := Color(0.16, 0.62, 0.8)
const SUMP_LIGHT := Color(0.42, 0.86, 1.0)
const FILAMENT := Color(1.0, 0.7, 0.36)
const LAVA := Color(1.0, 0.36, 0.06)
const DOOR_GLOW := Color(1.0, 0.46, 0.16)
const FROST_ROAD := Color(0.2, 0.26, 0.32)
const HALF_PI := PI * 0.5

const LEFT := -8.8
const RIGHT := 5.2
const BACK := -6.8
const FRONT := 7.8
const ROOF := 5.4
const BRICK_TOP := 1.56
const WALL_DEPTH := 0.5
const SUMP := Rect2(-2.35, -4.1, 4.7, 8.2)
const SUMP_DEPTH := 1.5
const DOOR_WIDTH := 4.6
const DOOR_HEIGHT := 3.5
const DOOR_HALF := 2.05 # how high the guillotine's edge stands, half raised
const DOOR_OPEN := 3.0
const NEAR_MAIN := Vector2(-3.65, 0.34) # x and y of its middle
const FAR_MAIN := Vector2(-7.45, 1.3)
const MAIN_RADIUS := 0.95
const MAIN_FROM := -3.2
const WHEEL_X := -5.35
const WHEEL_Y := 1.78
const WHEEL_RADIUS := 1.6
const WHEELS: Array[float] = [-1.7, 2.1, 5.9]
const WHEEL_SPEEDS: Array[float] = [0.52, 0.5, 0.535] # radians a second
const BOARD_LEFT := -8.5 # the tide board, in X
const BOARD_RIGHT := -2.75
const GAUGES := 12

var _wheels: Array[Node3D] = []
var _plungers: Array[Node3D] = []
var _plunger_rest: Array[float] = []
var _float_gauge: Node3D
var _door: Node3D
var _door_tween: Tween
var _seconds := 0.0


func _build() -> void:
	camera_home = {"yaw_deg": 41.0, "tilt_deg": 8.0, "distance": 9.3}
	camera_limits = {"min_distance": 5.6, "max_distance": 10.0, "min_tilt_deg": 3.0, "max_tilt_deg": 50.0}

	outside("magma", {"sun_yaw_deg": 7.0, "sun_elevation_deg": 4.5})
	_light_the_cavern()
	ambience(Color(0.105, 0.145, 0.19))

	_floor()
	walls["front"] = wall_from(_hall_wall(RIGHT - LEFT, 1, [{"at": -LEFT, "width": DOOR_WIDTH, "height": DOOR_HEIGHT}]), Vector2(LEFT, FRONT), Vector2(RIGHT, FRONT), ROOF)
	walls["right"] = wall_from(_hall_wall(FRONT - BACK, 2, []), Vector2(RIGHT, FRONT), Vector2(RIGHT, BACK), ROOF)
	walls["back"] = wall_from(_hall_wall(RIGHT - LEFT, 3, [{"at": RIGHT, "width": 4.2, "height": 3.2}]), Vector2(RIGHT, BACK), Vector2(LEFT, BACK), ROOF)
	walls["left"] = wall_from(_hall_wall(FRONT - BACK, 4, []), Vector2(LEFT, BACK), Vector2(LEFT, FRONT), ROOF)
	roof = piece(_ceiling(), Vector3(0.0, ROOF, 0.0), Vector3.DOWN)
	car_entry = Vector3(0.0, 0.0, BACK - 10.5)
	car_exit = Vector3(0.0, 0.0, FRONT + 15.0)

	_mains()
	for i in WHEELS.size():
		_pump(i)
	_tide_board(walls["back"])
	_desk()
	_gauge_wall(walls["right"])
	_wrenches(walls["right"])
	_stores(walls["right"])
	_guillotine(walls["front"])
	_gallery()
	_cold_road()

	# Cold from below; one warm lamp; orange from the door.
	lamp(Vector3(0.0, -0.85, 1.4), SUMP_LIGHT, 3.4, 8.5)
	lamp(Vector3(0.0, -0.85, -2.2), SUMP_LIGHT, 3.0, 8.5)
	lamp(Vector3(WHEEL_X + 0.75, 0.25, 0.8), SUMP_LIGHT, 1.5, 7.0)
	lamp(Vector3(-4.75, 1.75, BACK + 0.95), FILAMENT, 2.3, 5.6)
	lamp(Vector3(0.0, 1.3, FRONT - 0.5), DOOR_GLOW, 1.5, 6.5)
	lamp(Vector3(2.2, 3.3, 2.6), Color(0.6, 0.82, 1.0), 1.25, 7.5)

	GarageAir.mist(self, Vector3(-0.6, 0.06, 0.2), Vector3(11.0, 0.62, 13.0), {"color": Color(0.42, 0.78, 0.95), "strength": 0.1, "sheets": 6})
	GarageAir.shaft(self, Vector3(0.0, 0.02, 0.0), Vector3(2.2, 0.0, 0.0), Vector3(0.0, 0.0, 3.9), Vector3.UP, {"color": SUMP_LIGHT, "strength": 0.05, "fade": 0.0, "reach": 1.5})
	GarageAir.dust(self, Vector3(0.0, 1.0, 0.0), Vector3(8.0, 2.0, 10.0), 34, {"color": Color(0.7, 0.92, 1.0)})


func _process(delta: float) -> void:
	super(delta)
	_seconds += delta
	for i in _wheels.size():
		var turn := _seconds * WHEEL_SPEEDS[i] + 1.3 * float(i)
		_wheels[i].rotation.x = -turn
		_plungers[i].position.y = _plunger_rest[i] + 0.2 * sin(turn)
	if _float_gauge != null:
		# It keeps time with the tide outside: a breath every 40 seconds.
		_float_gauge.position.y = 0.16 * sin(_seconds * TAU / 40.0)


func stage_changed(stage: String) -> void:
	if _door == null:
		return
	if _door_tween != null:
		_door_tween.kill()
	if stage == "leaving":
		_door_tween = create_tween()
		_door_tween.tween_property(_door, "position:y", DOOR_OPEN, 0.6).set_trans(Tween.TRANS_SINE)
	else:
		_door.position.y = DOOR_HALF


# --- Helpers --------------------------------------------------------------

static func _varied(color: Color, pick: int, amount: float) -> Color:
	var shade := (SimMath.hash2(pick, 1) - 0.5) * 2.0 * amount
	var tone := color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
	tone.a = color.a
	return tone


static func _rod(kit: ModelKit, from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var way := to - from
	var length := way.length()
	kit.box(Vector3(thickness, thickness, length), (from + to) * 0.5, color, Vector3(-asin(way.y / length), atan2(way.x, way.z), 0.0))


# Lettering in chalk or paint with no board behind it, facing +Z.
func _lettering(text: String, height: float, ink: Color) -> Node3D:
	var node := Node3D.new()
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = height / 46.0
	label.outline_size = 0
	label.modulate = ink
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.line_spacing = -6.0
	label.rotation.y = PI
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(label)
	return node


# --- The hall ---------------------------------------------------------------

# A wall in wall space: glazed brick to shoulder height, a dark course to cap
# it, and basalt above cut back square, still showing its columns.
func _hall_wall(length: float, wall_seed: int, openings: Array) -> ArrayMesh:
	var kit := ModelKit.new()
	var course := 0.156
	for row in 10:
		var columns := _cuts(length, 0.42, 0.21 if row % 2 == 1 else 0.0, openings, "at", "width", true)
		for i in columns.size() - 1:
			var wide := columns[i + 1] - columns[i]
			var middle := Vector2((columns[i] + columns[i + 1]) * 0.5, course * (float(row) + 0.5))
			if wide < 0.02 or _in_opening(middle, openings):
				continue
			var pick := wall_seed * 7919 + row * 131 + i * 17
			if SimMath.hash2(pick, 6) < 0.025 and row > 1:
				continue # one gone, and the bed of it dark
			var tone := _varied(GLAZE, pick, 0.09).darkened(0.24 * clampf(1.0 - float(row) / 4.0, 0.0, 1.0))
			if row == 9:
				tone = _varied(GLAZE_EDGE, pick, 0.1)
			elif SimMath.hash2(pick, 9) < 0.06:
				tone = tone.lerp(RIME, 0.7)
			kit.box(Vector3(wide - 0.014, course - 0.014, 0.12), Vector3(middle.x, middle.y, 0.06 - 0.012 * SimMath.hash2(pick, 3)), tone)
	# The mortar behind the brick.
	for i in _cuts(length, length, 0.0, openings, "at", "width", true).size() - 1:
		var spans := _cuts(length, length, 0.0, openings, "at", "width", true)
		var middle := (spans[i] + spans[i + 1]) * 0.5
		if spans[i + 1] - spans[i] > 0.02 and not _in_opening(Vector2(middle, 0.5), openings):
			kit.box(Vector3(spans[i + 1] - spans[i], BRICK_TOP, WALL_DEPTH - 0.06), Vector3(middle, BRICK_TOP * 0.5, 0.06 + (WALL_DEPTH - 0.06) * 0.5), Color(0.19, 0.21, 0.22))
	var columns := _cuts(length, 0.62, 0.0, openings, "at", "width", true)
	for i in columns.size() - 1:
		var wide := columns[i + 1] - columns[i]
		if wide < 0.02:
			continue
		var y := BRICK_TOP
		var row := 0
		while y < ROOF - 0.01:
			var pick := wall_seed * 5003 + i * 37 + row * 11
			var tall := 0.75 + 0.9 * SimMath.hash2(pick, 4)
			var top := minf(y + tall, ROOF)
			for opening: Dictionary in openings:
				var lintel: float = opening["height"]
				if absf((columns[i] + columns[i + 1]) * 0.5 - float(opening["at"])) < float(opening["width"]) * 0.5:
					if y < lintel:
						y = lintel
						top = minf(y + tall, ROOF)
			var relief := 0.17 * SimMath.hash2(pick, 2)
			var tone := _varied(BASALT, pick, 0.2)
			if y < BRICK_TOP + 0.2 and SimMath.hash2(pick, 7) < 0.4:
				tone = tone.lerp(RIME, 0.18)
			kit.box(Vector3(wide - 0.01, top - y, WALL_DEPTH + relief), Vector3((columns[i] + columns[i + 1]) * 0.5, (y + top) * 0.5, (WALL_DEPTH - relief) * 0.5), tone)
			y = top
			row += 1
	for opening: Dictionary in openings:
		# A riveted steel frame, and the lintel.
		var at: float = opening["at"]
		var half := float(opening["width"]) * 0.5
		var tall: float = opening["height"]
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.34, tall + 0.34, 0.72), Vector3(at + side * (half + 0.17), (tall + 0.34) * 0.5, 0.2), STEEL_DARK.lightened(0.06))
			for rivet in 9:
				kit.box(Vector3(0.06, 0.06, 0.03), Vector3(at + side * (half + 0.17), 0.2 + 0.4 * float(rivet), -0.17), STEEL.lightened(0.1))
		kit.box(Vector3(half * 2.0 + 0.68, 0.36, 0.74), Vector3(at, tall + 0.18, 0.2), STEEL_DARK.lightened(0.06))
		for rivet in 11:
			kit.box(Vector3(0.06, 0.06, 0.03), Vector3(at - half + half * 2.0 * float(rivet) / 10.0, tall + 0.18, -0.18), STEEL.lightened(0.1))
	return kit.build()


func _ceiling() -> ArrayMesh:
	var kit := ModelKit.new()
	var step := 1.4
	var across := int(ceil((RIGHT - LEFT + 1.0) / step))
	var along := int(ceil((FRONT - BACK + 1.0) / step))
	for i in across:
		for j in along:
			var pick := i * 41 + j * 13
			var hang := 0.2 * SimMath.hash2(pick, 6)
			kit.box(Vector3(step, 0.4 + hang, step), Vector3(LEFT - 0.5 + step * (float(i) + 0.5), ROOF + 0.2 - hang * 0.5, BACK - 0.5 + step * (float(j) + 0.5)), _varied(BASALT.darkened(0.2), pick, 0.2))
	# Three steel beams across, and the runway of the hoist over the pumps.
	var middle := (LEFT + RIGHT) * 0.5
	for z: float in [-3.6, 0.2, 4.0]:
		kit.box(Vector3(RIGHT - LEFT, 0.06, 0.3), Vector3(middle, ROOF - 0.42, z), STEEL_DARK.lightened(0.08))
		kit.box(Vector3(RIGHT - LEFT, 0.3, 0.08), Vector3(middle, ROOF - 0.27, z), STEEL_DARK)
	kit.box(Vector3(0.24, 0.26, FRONT - BACK - 1.0), Vector3(WHEEL_X, ROOF - 0.58, 0.5), STEEL)
	kit.box(Vector3(0.36, 0.34, 0.5), Vector3(WHEEL_X, ROOF - 0.86, 0.3), BRASS.darkened(0.35))
	for link in 7:
		kit.box(Vector3(0.05, 0.11, 0.03) if link % 2 == 0 else Vector3(0.03, 0.11, 0.05), Vector3(WHEEL_X, ROOF - 1.08 - 0.1 * float(link), 0.3), STEEL.lightened(0.15))
	kit.box(Vector3(0.06, 0.2, 0.16), Vector3(WHEEL_X, ROOF - 1.84, 0.3), STEEL.lightened(0.1))
	return kit.build()


# Flagstones round the sump, the sump itself with the coolant shining in it,
# and the steel grating over it that the car stands on.
func _floor() -> void:
	dig(SUMP)
	# The flags run on under the walls, so a camera outside them sees no lava.
	var from := Vector2(LEFT - 3.0, BACK - 3.0)
	var to := Vector2(RIGHT + 3.0, FRONT + 0.5)
	floor_slab(Vector2((from.x + SUMP.position.x) * 0.5, (from.y + to.y) * 0.5), Vector2(SUMP.position.x - from.x, to.y - from.y), FLOOR)
	floor_slab(Vector2((to.x + SUMP.end.x) * 0.5, (from.y + to.y) * 0.5), Vector2(to.x - SUMP.end.x, to.y - from.y), FLOOR)
	floor_slab(Vector2(0.0, (from.y + SUMP.position.y) * 0.5), Vector2(SUMP.size.x, SUMP.position.y - from.y), FLOOR)
	floor_slab(Vector2(0.0, (to.y + SUMP.end.y) * 0.5), Vector2(SUMP.size.x, to.y - SUMP.end.y), FLOOR)

	var half := SUMP.size * 0.5
	var pit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		pit.box(Vector3(0.3, SUMP_DEPTH + 0.3, SUMP.size.y + 0.6), Vector3(side * (half.x + 0.13), -SUMP_DEPTH * 0.5 - 0.2, 0.0), Color(0.3, 0.38, 0.42))
		pit.box(Vector3(SUMP.size.x, SUMP_DEPTH + 0.3, 0.3), Vector3(0.0, -SUMP_DEPTH * 0.5 - 0.2, side * (half.y + 0.13)), Color(0.28, 0.35, 0.4))
	pit.box(Vector3(SUMP.size.x, 0.1, SUMP.size.y), Vector3(0.0, -SUMP_DEPTH, 0.0), Garage.glow(COOLANT.darkened(0.25), 0.5))
	for i in 34:
		# Brighter and darker water, and rafts of ice at the edges.
		var at := Vector3((SimMath.hash2(i, 3) - 0.5) * (SUMP.size.x - 0.9), -SUMP_DEPTH + 0.055 + 0.002 * float(i % 5), (SimMath.hash2(i, 4) - 0.5) * (SUMP.size.y - 0.9))
		var wide := 0.4 + 0.9 * SimMath.hash2(i, 5)
		pit.cylinder(wide, wide, 0.012, 7, at, Garage.glow(COOLANT.lightened(0.35) if i % 3 == 0 else COOLANT, 0.65 if i % 3 == 0 else 0.45))
	put(pit.build(), Vector3.ZERO)

	var deck := ModelKit.new()
	var slats := 46
	for i in slats:
		var z := -half.y + SUMP.size.y * (float(i) + 0.5) / float(slats)
		deck.box(Vector3(SUMP.size.x, 0.05, 0.045), Vector3(0.0, -0.025, z), _varied(GRATING, i, 0.1))
	for i in 10:
		deck.box(Vector3(0.035, 0.06, SUMP.size.y), Vector3(-half.x + SUMP.size.x * (float(i) + 0.5) / 10.0, -0.032, 0.0), GRATING.darkened(0.12))
	for z: float in [-2.05, 0.0, 2.05]:
		deck.box(Vector3(SUMP.size.x, 0.2, 0.1), Vector3(0.0, -0.16, z), STEEL_DARK)
	for side: float in [-1.0, 1.0]:
		# The kerb of the sump, rimed.
		deck.box(Vector3(0.16, 0.07, SUMP.size.y + 0.32), Vector3(side * (half.x + 0.08), 0.0, 0.0), STEEL.lightened(0.12))
		deck.box(Vector3(SUMP.size.x, 0.07, 0.16), Vector3(0.0, 0.0, side * (half.y + 0.08)), STEEL.lightened(0.12))
	for i in 60:
		# Rime in patches along the kerb and out over the flags.
		var side := 1.0 if i % 2 == 0 else -1.0
		var out := 0.1 + 0.75 * SimMath.hash2(i, 12) * SimMath.hash2(i, 13)
		var at := Vector3(side * (half.x + out), 0.006 + 0.034 * float(out < 0.17), (SimMath.hash2(i, 11) - 0.5) * SUMP.size.y)
		if i % 4 >= 2:
			at = Vector3((SimMath.hash2(i, 11) - 0.5) * SUMP.size.x, at.y, side * (half.y + out))
		var wide := 0.1 + 0.27 * SimMath.hash2(i, 14)
		deck.cylinder(wide, wide, 0.01, 6, at, RIME.darkened(0.2 + 0.25 * SimMath.hash2(i, 15)))
	put(deck.build(), Vector3.ZERO)


# --- The machinery ------------------------------------------------------------

# One main from `from` to `to` along Z: lagging in lengths, strapped, a rimed
# flange every few metres and icicles under it.
func _main(kit: ModelKit, at: Vector2, from: float, to: float, main_seed: int) -> void:
	var lengths := maxi(1, int(round((to - from) / 0.72)))
	var step := (to - from) / float(lengths)
	for i in lengths:
		var pick := main_seed * 997 + i * 7
		var z := from + step * (float(i) + 0.5)
		var wide := MAIN_RADIUS * 2.0 - 0.07 * SimMath.hash2(pick, 2)
		kit.cylinder(wide, wide - 0.03, step + 0.01, 14, Vector3(at.x, at.y, z), _varied(LAGGING, pick, 0.13), Vector3(HALF_PI, 0.0, 0.0))
		kit.cylinder(wide + 0.035, wide + 0.035, 0.06, 14, Vector3(at.x, at.y, z - step * 0.5), LAGGING.darkened(0.38), Vector3(HALF_PI, 0.0, 0.0))
		# Rime where the cold comes through the cloth.
		for spot in 3:
			var around := TAU * SimMath.hash2(pick, 20 + spot)
			var radius := wide * 0.5 - 0.03
			kit.blob(0.09 + 0.13 * SimMath.hash2(pick, 30 + spot), Vector3(at.x + sin(around) * radius, at.y + cos(around) * radius, z + step * (SimMath.hash2(pick, 40 + spot) - 0.5)), RIME.darkened(0.08), Vector3(1.0, 1.0, 1.5), 0.25, pick + spot, 0)
	var joints := maxi(1, int((to - from) / 3.6))
	for i in joints + 1:
		var z := from + (to - from) * float(i) / float(joints)
		kit.cylinder(MAIN_RADIUS * 2.0 + 0.3, MAIN_RADIUS * 2.0 + 0.3, 0.2, 14, Vector3(at.x, at.y, z), STEEL, Vector3(HALF_PI, 0.0, 0.0))
		kit.cylinder(MAIN_RADIUS * 2.0 + 0.34, MAIN_RADIUS * 2.0 + 0.34, 0.05, 14, Vector3(at.x, at.y, z), RIME.darkened(0.12), Vector3(HALF_PI, 0.0, 0.0))
		for bolt in 12:
			var around := TAU * float(bolt) / 12.0
			kit.box(Vector3(0.08, 0.08, 0.3), Vector3(at.x + sin(around) * (MAIN_RADIUS + 0.07), at.y + cos(around) * (MAIN_RADIUS + 0.07), z), STEEL_DARK)
		for icicle in 5:
			var x := at.x + (float(icicle) - 2.0) * 0.2
			var foot := at.y - sqrt(maxf(0.0, (MAIN_RADIUS + 0.15) * (MAIN_RADIUS + 0.15) - (x - at.x) * (x - at.x)))
			var long := 0.12 + 0.22 * SimMath.hash2(main_seed + i * 5 + icicle, 3)
			kit.cylinder(0.05, 0.005, long, 5, Vector3(x, foot - long * 0.5, z), RIME)


func _mains() -> void:
	var near := ModelKit.new()
	_main(near, NEAR_MAIN, MAIN_FROM, FRONT + 0.1, 1)
	# The blank end, with its boss, and the maker's plate.
	near.cylinder(MAIN_RADIUS * 1.7, MAIN_RADIUS * 2.0, 0.16, 14, Vector3(NEAR_MAIN.x, NEAR_MAIN.y, MAIN_FROM - 0.16), STEEL, Vector3(-HALF_PI, 0.0, 0.0))
	near.cylinder(0.5, 0.6, 0.12, 10, Vector3(NEAR_MAIN.x, NEAR_MAIN.y, MAIN_FROM - 0.28), BRASS.darkened(0.15), Vector3(-HALF_PI, 0.0, 0.0))
	# The stop valve on top of it, with a brass hand wheel.
	var valve := Vector3(NEAR_MAIN.x, NEAR_MAIN.y + MAIN_RADIUS, 0.15)
	near.cylinder(0.42, 0.56, 0.24, 10, valve + Vector3(0.0, 0.1, 0.0), STEEL)
	near.cylinder(0.09, 0.09, 0.34, 6, valve + Vector3(0.0, 0.34, 0.0), BRASS)
	for i in 12:
		var around := TAU * (float(i) + 0.5) / 12.0
		near.box(Vector3(0.055, 0.055, 0.17), valve + Vector3(sin(around) * 0.31, 0.46, cos(around) * 0.31), BRASS, Vector3(0.0, around + HALF_PI, 0.0))
	for spoke in 2:
		near.box(Vector3(0.05, 0.04, 0.6), valve + Vector3(0.0, 0.46, 0.0), BRASS.darkened(0.15), Vector3(0.0, HALF_PI * float(spoke) + 0.4, 0.0))
	in_the_way(Vector2(NEAR_MAIN.x, MAIN_FROM), Vector2(NEAR_MAIN.x, FRONT), 1.25, 2.1).adopt(put(near.build(), Vector3.ZERO))

	var far := ModelKit.new()
	_main(far, FAR_MAIN, MAIN_FROM, FRONT + 0.1, 2)
	far.cylinder(MAIN_RADIUS * 1.7, MAIN_RADIUS * 2.0, 0.16, 14, Vector3(FAR_MAIN.x, FAR_MAIN.y, MAIN_FROM - 0.16), STEEL, Vector3(-HALF_PI, 0.0, 0.0))
	for z: float in [-2.2, 1.0, 4.2, 7.0]:
		far.box(Vector3(1.7, 0.5, 0.4), Vector3(FAR_MAIN.x, 0.25, z), Color(0.27, 0.29, 0.31))
	in_the_way(Vector2(FAR_MAIN.x, MAIN_FROM), Vector2(FAR_MAIN.x, FRONT), 1.6, FAR_MAIN.y + MAIN_RADIUS + 0.2).adopt(put(far.build(), Vector3.ZERO))

	# Beyond the door they run on a little way and go down under the road.
	var beyond := ModelKit.new()
	for at: Vector2 in [NEAR_MAIN, FAR_MAIN]:
		beyond.cylinder(MAIN_RADIUS * 2.0, MAIN_RADIUS * 2.0, 3.0, 12, Vector3(at.x, at.y, FRONT + 1.9), LAGGING.darkened(0.6), Vector3(HALF_PI, 0.0, 0.0))
		beyond.cylinder(MAIN_RADIUS * 2.0, MAIN_RADIUS * 2.0, 3.6, 12, Vector3(at.x, at.y - 0.95, FRONT + 4.6), LAGGING.darkened(0.65), Vector3(HALF_PI + 0.6, 0.0, 0.0))
	(walls["front"] as GarageWall).adopt(put_outside(beyond.build(), Vector3.ZERO))


# One pump: the casing between the mains, its plunger, and the flywheel.
func _pump(index: int) -> void:
	var z := WHEELS[index]
	var kit := ModelKit.new()
	# The bed, the casing and its bands.
	kit.box(Vector3(1.5, 0.28, 2.9), Vector3(WHEEL_X - 0.05, 0.14, z), Color(0.27, 0.29, 0.31))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.16, 0.95, 0.5), Vector3(WHEEL_X + side * 0.38, 0.72, z), PUMP_GREEN)
		kit.box(Vector3(0.18, 0.6, 0.34), Vector3(WHEEL_X + side * 0.38, 1.45, z), PUMP_GREEN.lightened(0.05))
		kit.cylinder(0.36, 0.36, 0.2, 10, Vector3(WHEEL_X + side * 0.38, WHEEL_Y, z), BRASS, Vector3(0.0, 0.0, HALF_PI))
	kit.cylinder(0.76, 0.86, 1.5, 12, Vector3(WHEEL_X - 0.98, 1.0, z), PUMP_GREEN)
	kit.cylinder(0.9, 0.9, 0.09, 12, Vector3(WHEEL_X - 0.98, 0.42, z), STEEL)
	kit.cylinder(0.9, 0.9, 0.09, 12, Vector3(WHEEL_X - 0.98, 1.74, z), BRASS.darkened(0.1))
	# Delivery to both mains: over the top to the far one, through the floor to the near.
	kit.cylinder(0.34, 0.34, 0.9, 9, Vector3(WHEEL_X - 1.35, 1.45, z), LAGGING, Vector3(0.0, 0.0, HALF_PI))
	kit.cylinder(0.32, 0.32, 0.95, 9, Vector3(WHEEL_X + 0.85, 0.42, z + 0.9), LAGGING.darkened(0.1), Vector3(0.0, 0.0, HALF_PI))
	# Its number, on a brass plate.
	kit.box(Vector3(0.03, 0.26, 0.34), Vector3(WHEEL_X + 0.475, 1.05, z), BRASS.darkened(0.1))
	for bar in index + 1:
		kit.box(Vector3(0.012, 0.16, 0.03), Vector3(WHEEL_X + 0.495, 1.05, z + 0.07 * (float(bar) - float(index) * 0.5)), INK)
	var guard := in_the_way(Vector2(WHEEL_X, z - WHEEL_RADIUS), Vector2(WHEEL_X, z + WHEEL_RADIUS), 1.2, WHEEL_Y + WHEEL_RADIUS)
	guard.adopt(put(kit.build(), Vector3.ZERO))

	var plunger := ModelKit.new()
	plunger.cylinder(0.2, 0.2, 1.1, 8, Vector3.ZERO, STEEL.lightened(0.4))
	plunger.box(Vector3(0.34, 0.16, 0.22), Vector3(0.0, 0.55, 0.0), BRASS)
	plunger.box(Vector3(0.62, 0.08, 0.1), Vector3(0.36, 0.55, 0.0), STEEL.lightened(0.2))
	var plunger_node := put(plunger.build(), Vector3(WHEEL_X - 0.98, 2.1, z))
	guard.adopt(plunger_node)
	_plungers.append(plunger_node)
	_plunger_rest.append(plunger_node.position.y)

	# The wheel turns about its own middle, across the hall.
	var wheel := ModelKit.new()
	var rim := 28
	for i in rim:
		var around := TAU * float(i) / float(rim)
		var way := Vector3(0.0, cos(around), sin(around))
		var long := TAU * WHEEL_RADIUS / float(rim) + 0.02
		wheel.box(Vector3(0.3, 0.2, long), way * (WHEEL_RADIUS - 0.1), _varied(WHEEL_RED, i, 0.07), Vector3(around, 0.0, 0.0))
		wheel.box(Vector3(0.32, 0.03, long), way * (WHEEL_RADIUS - 0.005), STEEL.lightened(0.35 if i % 7 != 0 else 0.7), Vector3(around, 0.0, 0.0))
	for i in 6:
		var around := TAU * float(i) / 6.0
		var way := Vector3(0.0, cos(around), sin(around))
		wheel.box(Vector3(0.12, WHEEL_RADIUS - 0.3, 0.17), way * (WHEEL_RADIUS * 0.5), WHEEL_RED.lightened(0.06), Vector3(around, 0.0, 0.0))
	wheel.cylinder(0.52, 0.52, 0.36, 12, Vector3.ZERO, WHEEL_RED.darkened(0.2), Vector3(0.0, 0.0, HALF_PI))
	wheel.cylinder(0.2, 0.2, 1.1, 8, Vector3.ZERO, STEEL.lightened(0.3), Vector3(0.0, 0.0, HALF_PI))
	var wheel_node := put(wheel.build(), Vector3(WHEEL_X, WHEEL_Y, z))
	guard.adopt(wheel_node)
	_wheels.append(wheel_node)


# --- The tide board and the desk ----------------------------------------------

# A slate the height of the room: thirty years of levels and dates in two
# hands, the older one yellowed, and the brass float gauge creeping up it.
func _tide_board(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var wide := BOARD_RIGHT - BOARD_LEFT
	var middle := (BOARD_LEFT + BOARD_RIGHT) * 0.5
	var foot := 0.95
	var top := ROOF - 0.12
	var face := BACK + 0.24
	kit.box(Vector3(wide, top - foot, 0.1), Vector3(middle, (top + foot) * 0.5, face - 0.05), SLATE)
	for i in 3:
		# The joints between the slates.
		kit.box(Vector3(0.015, top - foot, 0.008), Vector3(BOARD_LEFT + wide * float(i + 1) / 4.0, (top + foot) * 0.5, face + 0.001), SLATE.darkened(0.5))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, top - foot + 0.2, 0.18), Vector3(middle + side * (wide * 0.5 + 0.05), (top + foot) * 0.5, face - 0.03), WOOD)
	kit.box(Vector3(wide + 0.3, 0.12, 0.2), Vector3(middle, foot - 0.06, face), WOOD.lightened(0.08))
	kit.box(Vector3(wide + 0.3, 0.12, 0.18), Vector3(middle, top + 0.03, face - 0.02), WOOD)
	# Rubbed-out years: ghosts of chalk.
	for i in 22:
		var at := Vector3(BOARD_LEFT + 0.5 + (wide - 1.0) * SimMath.hash2(i, 51), foot + 0.4 + (top - foot - 0.8) * SimMath.hash2(i, 52), face + 0.0015)
		kit.box(Vector3(0.4 + 0.7 * SimMath.hash2(i, 53), 0.12 + 0.2 * SimMath.hash2(i, 54), 0.002), at, SLATE.lightened(0.045), Vector3(0.0, 0.0, 0.3 * (SimMath.hash2(i, 55) - 0.5)))
	# The tide of one round, over and over: a curve that climbs to the kerb.
	var kerb := top - 0.55
	kit.box(Vector3(wide - 0.4, 0.02, 0.004), Vector3(middle, kerb, face + 0.004), Color("#a8503c"))
	for year in 5:
		var ink := CHALK_OLD if year < 2 else CHALK
		var points := 26
		var last := Vector3.ZERO
		for i in points:
			var along := float(i) / float(points - 1)
			var level := 0.16 * along + 0.22 * smoothstep(0.25, 0.6, along) + 0.62 * pow(along, 5.0)
			var point := Vector3(BOARD_RIGHT - 0.55 - (wide - 1.5) * along, foot + 2.0 + 0.09 * float(year) + (kerb - foot - 2.0 - 0.09 * float(year)) * level, face + 0.005)
			if i > 0:
				_rod(kit, last, point, 0.013, ink.darkened(0.12 * float(4 - year)))
			last = point
	# The scale and the brass rail the float runs on.
	var rail := BOARD_LEFT + 0.42
	kit.box(Vector3(0.05, top - foot - 0.3, 0.05), Vector3(rail, (top + foot) * 0.5, face + 0.05), BRASS.darkened(0.2))
	for i in 31:
		var y := foot + 0.3 + (top - foot - 0.6) * float(i) / 30.0
		kit.box(Vector3(0.24 if i % 5 == 0 else 0.13, 0.014, 0.006), Vector3(rail + 0.2, y, face + 0.005), CHALK)
	for x: float in [rail - 0.1, rail + 0.1]:
		kit.cylinder(0.18, 0.18, 0.05, 9, Vector3(x, top - 0.1, face + 0.1), BRASS, Vector3(HALF_PI, 0.0, 0.0))
	for link in 30:
		kit.box(Vector3(0.035, 0.09, 0.02), Vector3(rail - 0.13, top - 0.2 - 0.12 * float(link), face + 0.08), BRASS.darkened(0.1 if link % 2 == 0 else 0.3))
	wall_node.adopt(put(kit.build(), Vector3.ZERO))

	var gauge := ModelKit.new()
	var y := foot + 1.35
	gauge.cylinder(0.34, 0.34, 0.12, 12, Vector3(rail, y, face + 0.12), BRASS, Vector3(HALF_PI, 0.0, 0.0))
	gauge.cylinder(0.26, 0.26, 0.02, 12, Vector3(rail, y, face + 0.19), ENAMEL, Vector3(HALF_PI, 0.0, 0.0))
	gauge.box(Vector3(0.03, 0.16, 0.02), Vector3(rail + 0.02, y + 0.03, face + 0.205), INK, Vector3(0.0, 0.0, -0.5))
	gauge.box(Vector3(0.62, 0.05, 0.03), Vector3(rail + 0.4, y, face + 0.06), BRASS.lightened(0.15))
	gauge.box(Vector3(0.1, 0.12, 0.03), Vector3(rail + 0.72, y, face + 0.06), Color("#a8503c"), Vector3(0.0, 0.0, HALF_PI * 0.5))
	_float_gauge = put(gauge.build(), Vector3.ZERO)
	wall_node.adopt(_float_gauge)

	# The figures. Her mother's, then hers.
	var columns := 6
	for column in columns:
		var mothers := column < 2
		var lines := PackedStringArray()
		var rows := 6
		for row in rows:
			var pick := column * 29 + row * 7
			var day := 1 + int(SimMath.hash2(pick, 61) * 27.0)
			var month := 1 + (column * 5 + row) % 12
			lines.append("%02d.%02d  +0.%d" % [day, month, 5 if SimMath.hash2(pick, 62) < 0.8 else 4])
		var text := _lettering("\n".join(lines), 0.1, CHALK_OLD if mothers else CHALK)
		text.rotation.z = 0.0
		text.position = Vector3.ZERO
		var x := BOARD_RIGHT - 0.52 - 0.8 * float(column)
		wall_node.adopt(_place(as_node(text, interior), Vector3(x, foot + 0.72, face + 0.012), 0.0, 1.0))
	var heading := [["THE TIDE", 0.3, BOARD_RIGHT - 1.05, top - 0.28, CHALK], ["A. KESSEL", 0.12, BOARD_RIGHT - 0.95, foot + 1.72, CHALK_OLD], ["M. KESSEL", 0.12, BOARD_RIGHT - 3.0, foot + 1.72, CHALK], ["KERB", 0.12, BOARD_RIGHT - 2.4, kerb + 0.11, Color("#c4705a")]]
	for entry: Array in heading:
		wall_node.adopt(_place(as_node(_lettering(entry[0], entry[1], entry[4]), interior), Vector3(entry[2], entry[3], face + 0.012), 0.0, 1.0))


# The desk under the board, squared off as everything here is: the ledger, the
# one warm lamp, chalks, spectacles case, and the kettle on a pipe flange.
func _desk() -> void:
	var kit := ModelKit.new()
	var at := Vector3(-4.95, 0.0, BACK + 0.75)
	kit.box(Vector3(2.1, 0.07, 0.8), at + Vector3(0.0, 0.8, 0.0), WOOD.lightened(0.14))
	kit.box(Vector3(2.0, 0.1, 0.7), at + Vector3(0.0, 0.72, 0.0), WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.5, 0.68, 0.68), at + Vector3(side * 0.74, 0.34, 0.0), WOOD.darkened(0.05))
		for drawer in 3:
			kit.box(Vector3(0.42, 0.17, 0.02), at + Vector3(side * 0.74, 0.16 + 0.21 * float(drawer), 0.35), WOOD.lightened(0.1))
			kit.box(Vector3(0.1, 0.025, 0.03), at + Vector3(side * 0.74, 0.17 + 0.21 * float(drawer), 0.37), BRASS)
	# The ledger, open, and those of other years.
	for page: float in [-1.0, 1.0]:
		kit.box(Vector3(0.27, 0.035, 0.36), at + Vector3(0.05 + page * 0.135, 0.855, 0.12), Color("#e6dcc4"), Vector3(0.0, 0.0, page * 0.07))
		for line in 7:
			kit.box(Vector3(0.2, 0.002, 0.008), at + Vector3(0.05 + page * 0.135, 0.878, 0.0 + 0.036 * float(line)), Color("#5b5f6d"), Vector3(0.0, 0.0, page * 0.07))
	kit.box(Vector3(0.6, 0.02, 0.4), at + Vector3(0.05, 0.842, 0.12), Color("#3c2b2c"))
	for book in 7:
		var tall := 0.3 + 0.04 * float(book % 3)
		kit.box(Vector3(0.065, tall, 0.24), at + Vector3(-0.92 + 0.07 * float(book), 0.835 + tall * 0.5, -0.24), [Color("#3c2b2c"), Color("#2f4245"), Color("#4a3f2d")][book % 3])
	# The lamp: a brass stem and a green-black shade with the filament under it.
	var stem := at + Vector3(0.62, 0.84, -0.12)
	kit.cylinder(0.2, 0.26, 0.05, 10, stem + Vector3(0.0, 0.025, 0.0), BRASS)
	kit.cylinder(0.04, 0.04, 0.5, 6, stem + Vector3(0.0, 0.28, 0.0), BRASS)
	_rod(kit, stem + Vector3(0.0, 0.52, 0.0), stem + Vector3(-0.22, 0.62, 0.12), 0.035, BRASS)
	kit.cylinder(0.1, 0.36, 0.17, 10, stem + Vector3(-0.24, 0.58, 0.13), PUMP_GREEN.darkened(0.2))
	kit.cylinder(0.31, 0.31, 0.02, 10, stem + Vector3(-0.24, 0.495, 0.13), Garage.glow(FILAMENT, 0.95))
	kit.blob(0.055, stem + Vector3(-0.24, 0.46, 0.13), Garage.glow(Color(1.0, 0.86, 0.6), 1.0))
	# The pool it makes on the desk.
	kit.cylinder(0.75, 0.75, 0.003, 12, stem + Vector3(-0.26, -0.002, 0.16), Garage.glow(Color(0.62, 0.38, 0.18), 0.2))
	for chalk in 3:
		kit.box(Vector3(0.02, 0.02, 0.09), at + Vector3(0.45, 0.85, 0.2 + 0.05 * float(chalk)), CHALK, Vector3(0.0, 1.4, 0.0))
	# A straight-backed chair, pushed in, with a folded square of lagging on it.
	var chair := at + Vector3(-0.05, 0.0, 0.62)
	kit.box(Vector3(0.44, 0.05, 0.42), chair + Vector3(0.0, 0.46, 0.0), WOOD.lightened(0.05))
	kit.box(Vector3(0.4, 0.05, 0.38), chair + Vector3(0.0, 0.505, 0.0), LAGGING)
	for x: float in [-0.19, 0.19]:
		kit.box(Vector3(0.045, 0.46, 0.045), chair + Vector3(x, 0.23, -0.17), WOOD)
		kit.box(Vector3(0.045, 1.02, 0.045), chair + Vector3(x, 0.51, 0.19), WOOD)
	for slat in 3:
		kit.box(Vector3(0.38, 0.07, 0.025), chair + Vector3(0.0, 0.66 + 0.15 * float(slat), 0.19), WOOD.lightened(0.05))
	# The kettle on its flange: a stub of steam pipe standing out of the floor.
	var stub := Vector3(-3.25, 0.0, BACK + 0.72)
	kit.cylinder(0.2, 0.2, 0.8, 9, stub + Vector3(0.0, 0.4, 0.0), LAGGING.darkened(0.2))
	kit.cylinder(0.42, 0.42, 0.06, 10, stub + Vector3(0.0, 0.8, 0.0), STEEL.lightened(0.1))
	kit.cylinder(0.2, 0.32, 0.22, 10, stub + Vector3(0.0, 0.94, 0.0), Color("#7f8f97"))
	kit.cylinder(0.06, 0.06, 0.04, 6, stub + Vector3(0.0, 1.07, 0.0), INK)
	_rod(kit, stub + Vector3(0.13, 0.94, 0.0), stub + Vector3(0.28, 1.06, 0.0), 0.04, Color("#7f8f97"))
	for arc in 5:
		var around := float(arc) / 4.0 * PI
		kit.box(Vector3(0.07, 0.018, 0.018), stub + Vector3(-cos(around) * 0.13, 1.06 + sin(around) * 0.13, 0.0), INK, Vector3(0.0, 0.0, HALF_PI - around))
	(walls["back"] as GarageWall).adopt(put(kit.build(), Vector3.ZERO))


# --- The right wall --------------------------------------------------------

# Twelve gauges in a row, one for each pump down the road, on a long pipe. All
# of them read a little low, and the twelfth reads nothing.
func _gauge_wall(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var face := RIGHT - 0.12
	var pitch := 0.8
	var from := FRONT - 2.0 # number one is nearest the door the road goes out of
	var y := 2.5
	var long := pitch * float(GAUGES - 1)
	kit.box(Vector3(0.08, 1.05, long + 0.9), Vector3(face - 0.02, y, from - long * 0.5), PUMP_GREEN.darkened(0.25))
	kit.box(Vector3(0.12, 0.06, long + 1.0), Vector3(face - 0.03, y + 0.54, from - long * 0.5), BRASS.darkened(0.3))
	kit.box(Vector3(0.12, 0.06, long + 1.0), Vector3(face - 0.03, y - 0.54, from - long * 0.5), BRASS.darkened(0.3))
	kit.cylinder(0.13, 0.13, long + 1.6, 8, Vector3(face - 0.12, y - 0.72, from - long * 0.5), LAGGING.darkened(0.15), Vector3(HALF_PI, 0.0, 0.0))
	for i in GAUGES:
		var z := from - pitch * float(i)
		var dead := i == GAUGES - 1
		var at := Vector3(face - 0.1, y + 0.08, z)
		kit.box(Vector3(0.05, 0.5, 0.05), at + Vector3(0.0, -0.52, 0.0), BRASS.darkened(0.15))
		kit.cylinder(0.62, 0.62, 0.12, 16, at, BRASS.darkened(0.45) if dead else BRASS, Vector3(0.0, 0.0, HALF_PI))
		kit.cylinder(0.51, 0.51, 0.02, 16, at + Vector3(-0.065, 0.0, 0.0), Color("#6d7471") if dead else Garage.glow(ENAMEL, 0.12), Vector3(0.0, 0.0, HALF_PI))
		for tick in 9:
			var around := deg_to_rad(-120.0 + 30.0 * float(tick))
			kit.box(Vector3(0.006, 0.045, 0.014), at + Vector3(-0.078, cos(around) * 0.2, sin(around) * 0.2), INK if tick != 6 else Color("#2c6f8a"), Vector3(around, 0.0, 0.0))
		# Upright would be right: they stand short of it. The last lies on its pin.
		var reading := deg_to_rad(-120.0) if dead else deg_to_rad(22.0 - 5.0 * float(i) - 8.0 * SimMath.hash2(i, 71))
		kit.box(Vector3(0.01, 0.23, 0.022), at + Vector3(-0.086, cos(reading) * 0.08, sin(reading) * 0.08), Color("#a03a2c"), Vector3(reading, 0.0, 0.0))
		kit.cylinder(0.06, 0.06, 0.02, 7, at + Vector3(-0.09, 0.0, 0.0), INK, Vector3(0.0, 0.0, HALF_PI))
		wall_node.adopt(_place(as_node(_lettering(str(i + 1), 0.13, ENAMEL if not dead else Color("#7d8583")), interior), Vector3(face - 0.08, y + 0.455, z), -90.0, 1.0))
	wall_node.adopt(put(kit.build(), Vector3.ZERO))
	wall_node.adopt(put(signboard("THE MAIN", {"height": 0.24, "board": PUMP_GREEN.darkened(0.3), "ink": ENAMEL}), Vector3(face - 0.02, y + 0.95, from - long * 0.5), -90.0))


# The shadow board: a white outline for each pipe wrench, and the wrench in it.
func _wrenches(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var face := RIGHT - 0.1
	var middle := 3.9
	kit.box(Vector3(0.06, 1.1, 3.2), Vector3(face, 1.08, middle), STEEL_DARK.lightened(0.05))
	for i in 7:
		var z := middle + 1.32 - 0.44 * float(i)
		var long := 0.95 - 0.1 * float(i)
		var missing := i == 4
		for layer in 2:
			if layer == 1 and missing:
				continue
			var grow := 0.05 if layer == 0 else 0.0
			var x := face - 0.035 - 0.03 * float(layer)
			var tone := ENAMEL if layer == 0 else Color("#8b3a30").lerp(STEEL.lightened(0.2), 0.0 if i % 2 == 0 else 1.0)
			kit.box(Vector3(0.012 + 0.03 * float(layer), long + grow, 0.075 + grow), Vector3(x, 1.52 - long * 0.5, z), tone)
			kit.box(Vector3(0.012 + 0.03 * float(layer), 0.17 + grow, 0.19 + grow), Vector3(x, 1.5, z), tone)
			if layer == 1:
				kit.box(Vector3(0.05, 0.08, 0.1), Vector3(x, 1.61, z - 0.05), STEEL.lightened(0.35))
	wall_node.adopt(put(kit.build(), Vector3.ZERO))


# Rolls of lagging in a rack, and the blue drums of coolant.
func _stores(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var x := RIGHT - 0.55
	for upright: float in [-3.05, -0.95]:
		for edge: float in [-0.36, 0.36]:
			kit.box(Vector3(0.07, 1.5, 0.07), Vector3(x + edge, 0.75, upright), STEEL)
	for shelf: float in [0.12, 0.8]:
		kit.box(Vector3(0.85, 0.05, 2.2), Vector3(x, shelf, -2.0), STEEL.lightened(0.06))
		for i in 4:
			var pick := i + int(shelf * 10.0) * 7
			var z := -2.75 + 0.5 * float(i)
			kit.cylinder(0.46, 0.46, 0.76, 11, Vector3(x, shelf + 0.255, z), _varied(LAGGING, pick, 0.12), Vector3(0.0, 0.0, HALF_PI))
			for ring: float in [0.32, 0.18]:
				kit.cylinder(ring, ring, 0.78, 9, Vector3(x, shelf + 0.255, z), LAGGING.darkened(0.45 if ring > 0.2 else 0.15), Vector3(0.0, 0.0, HALF_PI))
	wall_node.adopt(put(kit.build(), Vector3.ZERO))
	for i in 4:
		var at: Vector3 = [Vector3(4.6, 0.0, -4.1), Vector3(4.55, 0.0, -4.85), Vector3(3.9, 0.0, -5.55), Vector3(4.65, 0.0, -5.65)][i]
		wall_node.adopt(put(GarageProps.barrel(DRUM_BLUE, DRUM_BLUE.lightened(0.25)), at, 40.0 * float(i)))
		wall_node.adopt(put(ModelKit.new().cylinder(0.5, 0.52, 0.02, 10, Vector3.ZERO, RIME.darkened(0.1)).build(), at + Vector3(0.0, 0.93, 0.0)))


# --- The door and the road ---------------------------------------------------

# A guillotine blast door, half raised, with its counterweights on chains.
func _guillotine(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var z := FRONT + 0.22
	var wide := DOOR_WIDTH + 0.1
	kit.box(Vector3(wide, DOOR_HEIGHT, 0.2), Vector3(0.0, DOOR_HEIGHT * 0.5, z), Color("#3b434b"))
	for band in 4:
		kit.box(Vector3(wide, 0.16, 0.3), Vector3(0.0, 0.2 + 1.0 * float(band), z), STEEL)
		for rivet in 12:
			kit.box(Vector3(0.07, 0.07, 0.34), Vector3(-wide * 0.5 + wide * (float(rivet) + 0.5) / 12.0, 0.2 + 1.0 * float(band), z), STEEL.lightened(0.15))
	# The edge: a blade of bright steel, rimed on this side.
	kit.box(Vector3(wide, 0.14, 0.26), Vector3(0.0, 0.07, z), STEEL.lightened(0.35))
	for i in 18:
		var long := 0.08 + 0.2 * SimMath.hash2(i, 81)
		kit.cylinder(0.05, 0.005, long, 5, Vector3(-wide * 0.5 + 0.15 + 0.265 * float(i), -long * 0.5, z - 0.1), RIME)
	_door = put(kit.build(), Vector3(0.0, DOOR_HALF, 0.0))
	wall_node.adopt(_door)
	# It keeps the light out even while it is dissolved.
	var shade := MeshInstance3D.new()
	shade.mesh = (_door as MeshInstance3D).mesh
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_door.add_child(shade)
	wall_node.adopt(put(signboard("THE COLD ROAD", {"height": 0.24, "board": PUMP_GREEN.darkened(0.3), "ink": ENAMEL}), Vector3(0.0, DOOR_HEIGHT + 0.72, FRONT - 0.24), 180.0))
	var weights := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		var x := side * (DOOR_WIDTH * 0.5 + 0.62)
		weights.box(Vector3(0.36, 0.8, 0.26), Vector3(x, 2.1, FRONT - 0.28), STEEL_DARK.lightened(0.1))
		weights.box(Vector3(0.38, 0.1, 0.28), Vector3(x, 2.1, FRONT - 0.28), BRASS.darkened(0.2))
		for link in 20:
			weights.box(Vector3(0.05, 0.12, 0.03), Vector3(x, 2.58 + 0.135 * float(link), FRONT - 0.28), STEEL.lightened(0.1 if link % 2 == 0 else -0.0))
	wall_node.adopt(put(weights.build(), Vector3.ZERO))


# The way in: the end of the last gallery of the mine, dark, with two pale
# lamps in it. It goes with the back wall.
func _gallery() -> void:
	var kit := ModelKit.new()
	var long := 13.0
	for side: float in [-1.0, 1.0]:
		for bay in 8:
			var pick := bay * 5 + int(side)
			kit.box(Vector3(0.6 + 0.2 * SimMath.hash2(pick, 2), 3.8, long / 8.0), Vector3(side * 2.5, 1.9, BACK - 0.5 - long * (float(bay) + 0.5) / 8.0), _varied(BASALT, pick, 0.2))
	kit.box(Vector3(6.0, 0.5, long), Vector3(0.0, 3.65, BACK - 0.5 - long * 0.5), BASALT.darkened(0.35))
	kit.box(Vector3(5.0, 0.3, long), Vector3(0.0, -0.15, BACK - 0.5 - long * 0.5), FLOOR.darkened(0.2))
	kit.box(Vector3(6.0, 4.0, 0.3), Vector3(0.0, 2.0, BACK - 0.6 - long), Color(0.01, 0.012, 0.016))
	for bay in 2:
		var z := BACK - 3.4 - 5.0 * float(bay)
		kit.box(Vector3(0.5, 0.08, 0.3), Vector3(0.0, 3.33, z), STEEL)
		kit.box(Vector3(0.42, 0.06, 0.22), Vector3(0.0, 3.27, z), Garage.glow(Color(0.66, 0.84, 1.0), 0.9 - 0.3 * float(bay)))
		kit.box(Vector3(2.6, 0.01, 2.2), Vector3(0.0, 0.01, z), Garage.glow(Color(0.13, 0.17, 0.2), 0.3))
	piece(kit.build(), Vector3(0.0, 0.0, BACK), Vector3(0.0, 0.0, 1.0))


# The haze of the cavern, lifted from near black: it is going orange out there.
func _light_the_cavern() -> void:
	var haze := Color(0.4, 0.115, 0.035)
	environment.fog_light_color = haze
	environment.fog_depth_begin = 25.0
	var sky := environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("horizon", Color(0.62, 0.2, 0.06))
	sky.set_shader_parameter("zenith", Color(0.05, 0.02, 0.022))
	sun.light_color = Color(1.0, 0.5, 0.2)
	sun.light_energy = 1.5


# The Cold Road, dead straight and frost-grey, with veins of lava either side
# of it and the first gauge tower, lit to the stage the round starts at.
func _cold_road() -> void:
	var road := ModelKit.new()
	var from := FRONT + 0.5
	for i in 40:
		var step := 4.0
		var fade := float(i) / 40.0
		var z := from + step * (float(i) + 0.5)
		road.box(Vector3(7.6, 0.1, step), Vector3(0.0, 0.0, z), Garage.glow(_varied(FROST_ROAD, i, 0.1), 0.62 + 0.2 * fade))
		for side: float in [-1.0, 1.0]:
			road.box(Vector3(0.5, 0.16, step - 0.12), Vector3(side * 3.9, 0.04, z), Garage.glow(RIME.darkened(0.45), 0.4))
			if i % 2 == 0:
				road.box(Vector3(0.12, 0.9, 0.12), Vector3(side * 4.5, 0.45, z), STEEL_DARK)
				road.box(Vector3(0.14, 0.12, 0.14), Vector3(side * 4.5, 0.86, z), Garage.glow(SUMP_LIGHT, 0.8))
	put_outside(road.build(), Vector3.ZERO)

	var lava := ModelKit.new()
	for vein in 9:
		var side := 1.0 if vein % 2 == 0 else -1.0
		var x := side * (8.0 + 5.0 * float(vein / 2) + 2.0 * SimMath.hash2(vein, 91))
		var z := from + 5.0 + 4.0 * SimMath.hash2(vein, 92)
		for i in 26:
			var next := Vector2(x + side * (SimMath.hash2(vein * 31 + i, 93) - 0.42) * 3.4, z + 2.4 + 3.6 * SimMath.hash2(vein * 31 + i, 94))
			next.x = side * maxf(absf(next.x), 6.6)
			var wide := 0.3 + 0.9 * SimMath.hash2(vein * 31 + i, 95) + 0.02 * z
			var way := next - Vector2(x, z)
			var turn := atan2(way.x, way.y)
			var middle := Vector3((x + next.x) * 0.5, 0.0, (z + next.y) * 0.5)
			lava.box(Vector3(wide + 0.5, 0.03, way.length() + 0.5), middle + Vector3(0.0, -0.03, 0.0), Garage.glow(Color(0.55, 0.09, 0.02), 0.5), Vector3(0.0, turn, 0.0))
			lava.box(Vector3(wide, 0.03, way.length() + 0.3), middle, Garage.glow(LAVA, 0.75), Vector3(0.0, turn, 0.0))
			lava.box(Vector3(wide * 0.35, 0.03, way.length() + 0.2), middle + Vector3(0.0, 0.012, 0.0), Garage.glow(Color(1.0, 0.72, 0.26), 0.9), Vector3(0.0, turn, 0.0))
			x = next.x
			z = next.y
	put_outside(lava.build(), Vector3.ZERO)

	put_outside(_gauge_tower(), Vector3(5.4, 0.0, FRONT + 13.0), 180.0)
	put_outside(_gauge_tower(), Vector3(5.4, 0.0, FRONT + 95.0), 180.0)

	# Basalt either side: near stacks, and the cavern's shoulders far off.
	var rock := ModelKit.new()
	for i in 34:
		var side := 1.0 if i % 2 == 0 else -1.0
		var far := float(i / 2) / 16.0
		var z := FRONT + 9.0 + 118.0 * far
		var x := side * (11.0 + 30.0 * far + 9.0 * SimMath.hash2(i, 96))
		for column in 6:
			var tall := (1.4 + 9.0 * far) * (0.5 + SimMath.hash2(i * 7 + column, 97))
			var wide := 1.0 + 2.6 * far
			rock.cylinder(wide, wide * 1.05, tall, 6, Vector3(x + wide * 0.85 * (float(column % 3) - 1.0), tall * 0.5, z + wide * 0.8 * float(column / 3)), _varied(Color(0.1, 0.08, 0.085), i * 7 + column, 0.2))
	put_outside(rock.build(), Vector3.ZERO)


# A 7 m post with six lamps in a column: white, white, amber, amber, red, red.
# One is lit, for the first stage of the round.
func _gauge_tower() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(1.3, 0.4, 1.3), Vector3(0.0, 0.2, 0.0), Color(0.3, 0.32, 0.34))
	kit.box(Vector3(0.34, 7.0, 0.34), Vector3(0.0, 3.5, 0.0), STEEL)
	kit.box(Vector3(0.9, 3.5, 0.2), Vector3(0.0, 5.2, 0.1), STEEL_DARK)
	for i in 6:
		var y := 3.75 + 0.58 * float(i)
		var tone: Color = [Color(0.85, 0.94, 1.0), Color(0.85, 0.94, 1.0), Color(1.0, 0.66, 0.16), Color(1.0, 0.66, 0.16), Color(1.0, 0.2, 0.12), Color(1.0, 0.2, 0.12)][i]
		kit.cylinder(0.5, 0.5, 0.1, 10, Vector3(0.0, y, 0.24), Garage.glow(tone, 0.95) if i == 0 else tone.darkened(0.72), Vector3(HALF_PI, 0.0, 0.0))
		kit.box(Vector3(0.62, 0.05, 0.3), Vector3(0.0, y + 0.28, 0.3), STEEL_DARK.lightened(0.05))
	for rung in 9:
		kit.box(Vector3(0.5, 0.05, 0.05), Vector3(0.0, 0.7 + 0.34 * float(rung), 0.22), STEEL.lightened(0.1))
	return kit.build()
