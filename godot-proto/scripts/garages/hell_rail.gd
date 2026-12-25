extends Garage

# End of Block: a signal cabin on iron legs with a shed plated in under it, at
# the first set of points up the line from the Prime Mover, kept by Shunt.
# See design/biomes/hell.md, section 9.
#
# The walls are boiler plate cut from locomotives, the rivet lines still
# running in curves. The car stands on the shed road, a stub of cold black
# track switched out of the line, with its tail to the buffer stop: it is the
# one car in the fifteen garages that backs in. Over the buffers, up an iron
# stair, is the cabin floor, with twenty levers along its edge and the block
# instruments on their shelf above them. On the car's right are the window on
# the main line and the train board, every DOWN slot full and every UP slot
# empty; on its left the number plates, the clock with no hands, the stove and
# the shovel. Ahead the doors stand open on the main line, two white-hot rails
# running dead straight east, whose glare throws the car's shadow back up the
# shed. A Hearse Train crosses far off on the loop, and one small gold light
# burns across the way.
#
# Every so often a block bell rings and a needle answers. When the car leaves,
# a lever goes over and the little shed-road signal turns to let it out. The
# tall one stays at danger.

const PLATE := Color("#34383f")
const PLATE_DARK := Color("#22252b")
const PLATE_WORN := Color("#4b515a")
const RUST := Color("#5a3a2e")
const GREEN := Color("#2f4a40")
const MAROON := Color("#4a2329")
const STEEL := Color("#8d98a3")
const STEEL_OILED := Color("#5d6770")
const BRASS := Color("#a88a4e")
const ENAMEL := Color("#cdd6d8")
const INK := Color("#14161a")
const SIGNAL_RED := Color("#b3201f")
const LEVER_BLUE := Color("#2f5fa8")
const LEVER_YELLOW := Color("#c9a02c")
const LEVER_BLACK := Color("#17191d")
const WOOD := Color("#4a3d35")
const COAT := Color("#2a3140")
const LEATHER := Color("#5b4230")
const SLEEPER_BONE := Color("#a79f92")
const BALLAST := Color(0.045, 0.04, 0.047)
const ARC := Color(0.86, 0.93, 1.0)
const RAIL_WHITE := Color(1.0, 0.93, 0.86)
const LAMP_RED := Color(1.0, 0.06, 0.05)
const HALF_PI := PI * 0.5

const LEFT := -6.6
const RIGHT := 5.4
const BACK := -7.6
const FRONT := 6.4
const EAVES := 5.5
const RIDGE := 7.3
const MIDDLE := (LEFT + RIGHT) * 0.5
const DOOR := {"half": 3.0, "height": 4.1}
const WINDOW := {"at": 2.75, "width": 3.4, "sill": 1.0, "height": 1.55} # metres along the right wall
const CABIN_FLOOR := 2.85
const CABIN_EDGE := -4.75
const LEVERS := 20
const LEVER_STEP := 0.29
const LEVER_FROM := -3.75
const LEVER_KINDS: Array[int] = [0, 0, 3, 0, 1, 3, 3, 0, 2, 0, 1, 1, 0, 3, 0, 2, 0, 1, 0, 2] # red, blue, yellow, black
const SHED_LEVER := 5 # the one that lets the car out
const TRACK_AT := 0.72
const RAIL_TOP := 0.06
const MAIN_X := 7.7
const POINTS_FROM := 24.0
const POINTS_TO := 44.0
const BUFFERS := -3.75
const BELL_SECONDS := 13.0
const BELL_STROKES := 3
const TRAIN_SECONDS := 46.0
const TRAIN_CROSSES := 30.0

var _cabin: GarageWall # the floor over the buffers, and all that stands on it
var _shed_lever: Node3D
var _hammer: Node3D
var _needle: Node3D
var _shed_signal: Node3D
var _hearse: Node3D
var _arc: SpotLight3D
var _arc_energy := 0.0
var _thrown: Tween
var _seconds := 0.0


func _build() -> void:
	camera_home = {"yaw_deg": 327.0, "tilt_deg": 6.0, "distance": 9.3}
	camera_limits = {"min_distance": 5.6, "max_distance": 9.8, "min_tilt_deg": 3.0, "max_tilt_deg": 52.0}

	# The sun here is the glare off the main line's rails.
	outside("hell", {"sun_yaw_deg": 13.0, "sun_elevation_deg": 7.5})
	_light_the_line()
	ambience(Color(0.075, 0.09, 0.12))

	_floor()
	walls["front"] = wall_from(_plate_wall(RIGHT - LEFT, 1, [{"at": -LEFT, "width": DOOR["half"] * 2.0, "height": DOOR["height"]}], true), Vector2(LEFT, FRONT), Vector2(RIGHT, FRONT), EAVES)
	walls["right"] = wall_from(_plate_wall(FRONT - BACK, 2, [WINDOW], false), Vector2(RIGHT, FRONT), Vector2(RIGHT, BACK), EAVES)
	walls["back"] = wall_from(_plate_wall(RIGHT - LEFT, 3, [], true), Vector2(RIGHT, BACK), Vector2(LEFT, BACK), EAVES)
	walls["left"] = wall_from(_plate_wall(FRONT - BACK, 4, [], false), Vector2(LEFT, BACK), Vector2(LEFT, FRONT), EAVES)
	_roof()
	park_at(Vector3(0.0, RAIL_TOP, 0.0))
	camera_centre.y = 1.2
	# It backs in off the line and drives out the same way.
	car_entry = Vector3(0.0, 0.0, FRONT + 13.0)
	car_exit = Vector3(0.0, 0.0, FRONT + 14.0)

	_shed_road()
	_buffer_stop()
	_cabin_floor()
	_lever_frame()
	_block_shelf()
	_stair()
	_train_board(walls["right"])
	_window(walls["right"])
	_doors(walls["front"])
	_number_plates(walls["left"])
	_station_clock(walls["left"])
	_stove(walls["left"])
	_coat_rack(walls["left"])
	_oil_cans(walls["left"])
	_iron_store()
	_main_line()
	_signals()
	_far_off()

	# White from above and from the rails, one red lamp, and nothing warm.
	put(_arc_lamp(), Vector3(-1.5, 4.75, 1.7))
	_arc = _spot(Vector3(-1.5, 4.6, 1.7), Vector3(0.1, 0.4, -0.3), ARC, {"shadow": true}, 6.4, 13.0, 58.0)
	_arc_energy = _arc.light_energy
	lamp(Vector3(-0.6, 4.55, -3.5), ARC, 1.7, 6.0)
	lamp(Vector3(3.05, 4.1, -4.1), LAMP_RED, 2.6, 6.0)
	lamp(Vector3(4.3, 1.7, 3.5), RAIL_WHITE, 1.5, 5.5)
	lamp(Vector3(-4.7, 3.5, 0.4), ARC, 1.25, 6.5)
	lamp(Vector3(-2.0, 1.9, -6.0), Color(0.55, 0.7, 1.0), 0.8, 5.0)
	lamp(Vector3(1.2, 1.6, FRONT + 2.2), RAIL_WHITE, 1.3, 6.5)

	GarageAir.dust(self, Vector3(-0.6, 2.4, 0.6), Vector3(8.0, 4.0, 9.0), 40, {"color": Color(0.8, 0.88, 1.0), "size": 0.012, "drift": 0.09})
	for pane in 4:
		var z := FRONT - float(WINDOW["at"]) + (float(pane) - 1.5) * 0.83
		GarageAir.shaft(self, Vector3(RIGHT - 0.05, float(WINDOW["sill"]) + float(WINDOW["height"]) * 0.5, z), Vector3(0.0, 0.0, 0.36), Vector3(0.0, float(WINDOW["height"]) * 0.45, 0.0), Garage.to_godot(Vector3(-1.0, -0.42, -0.35)), {"color": RAIL_WHITE, "strength": 0.005, "fade": 0.0, "reach": 3.0})


func _process(delta: float) -> void:
	super(delta)
	_seconds += delta
	if _hearse == null:
		return
	# An arc lamp never burns quite steady.
	_arc.light_energy = _arc_energy * (0.97 + 0.03 * sin(_seconds * 31.0) * sin(_seconds * 7.3)) * (0.8 if fmod(_seconds, 9.7) < 0.07 else 1.0)
	# Some station up top, offering traffic; and the needle that gives Line Clear.
	var since := fmod(_seconds + 9.0, BELL_SECONDS)
	var stroke := fmod(since, 0.42)
	_hammer.rotation.z = -0.5 * exp(-stroke * 14.0) if since < 0.42 * float(BELL_STROKES) else 0.0
	var answered := clampf((since - 2.2) * 6.0, 0.0, 1.0) * clampf((8.5 - since) * 6.0, 0.0, 1.0)
	_needle.rotation.z = lerpf(-0.6, 0.6, answered) + 0.12 * exp(-maxf(since - 2.35, 0.0) * 3.0) * sin(since * 26.0) * answered
	# The Hearse Train, on the loop.
	var run := fmod(_seconds + 14.0, TRAIN_SECONDS) / TRAIN_CROSSES
	_hearse.visible = run < 1.0
	_hearse.position = to_godot(Vector3(lerpf(-120.0, 120.0, run), 0.0, 150.0))


func car_moved(car: Node3D, at: Vector3) -> void:
	car.position.y = RAIL_TOP * (1.0 - smoothstep(FRONT + 6.0, FRONT + 14.0, at.z) * 0.5)


func stage_changed(stage: String) -> void:
	if _shed_lever == null:
		return
	if _thrown != null:
		_thrown.kill()
	var arriving := stage == "arriving"
	if stage == "leaving":
		_thrown = create_tween()
		_thrown.tween_property(_shed_lever, "rotation:x", _lean(true), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_thrown.tween_property(_shed_signal, "rotation:z", -0.8, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		# It lies over while the car backs in, and goes home behind it.
		_shed_lever.rotation.x = _lean(arriving)
		_shed_signal.rotation.z = -0.8 if arriving else 0.0
		if stage == "talking":
			_shed_lever.rotation.x = _lean(true)
			_thrown = create_tween()
			_thrown.tween_property(_shed_lever, "rotation:x", _lean(false), 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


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


static func _wheel(kit: ModelKit, middle: Vector3, radius: float, depth: float, color: Color) -> void:
	kit.cylinder(radius * 2.0, radius * 2.0, depth, 18, middle, color, Vector3(HALF_PI, 0.0, 0.0))


# Painted or cast lettering with no board behind it, facing +Z.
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
	label.rotation.y = PI
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(label)
	return node


# --- The shed ---------------------------------------------------------------

# A wall in wall space: plates cut from boilers and hung in courses, each still
# holding some of its curve, with a seam of rivets down either side and on many
# an arc of them where it once met something round.
func _plate_wall(length: float, wall_seed: int, openings: Array, gabled: bool) -> ArrayMesh:
	var kit := ModelKit.new()
	var y := 0.0
	var row := 0
	while y < EAVES - 0.01:
		var tall := minf(1.25 + 0.5 * SimMath.hash2(wall_seed * 17 + row, 2), EAVES - y)
		if EAVES - y - tall < 0.6:
			tall = EAVES - y
		var x := -0.9 * SimMath.hash2(wall_seed * 23 + row, 3)
		var column := 0
		while x < length:
			var pick := wall_seed * 7919 + row * 131 + column * 17
			var wide := 1.5 + 1.0 * SimMath.hash2(pick, 4)
			_plate(kit, Rect2(x, y, wide, tall), length, pick, openings)
			x += wide
			column += 1
		y += tall
		row += 1
	# A skin behind them, so no light comes through the joints.
	var edges: Array[float] = [0.0, length]
	for opening: Dictionary in openings:
		edges.append(float(opening["at"]) - float(opening["width"]) * 0.5)
		edges.append(float(opening["at"]) + float(opening["width"]) * 0.5)
	edges.sort()
	for i in edges.size() - 1:
		for span in _beside_openings((edges[i] + edges[i + 1]) * 0.5, 0.0, EAVES, openings):
			kit.box(Vector3(edges[i + 1] - edges[i], span.y - span.x, 0.06), Vector3((edges[i] + edges[i + 1]) * 0.5, (span.x + span.y) * 0.5, 0.17), INK)
	if gabled:
		for course in 4:
			var low := EAVES + (RIDGE - EAVES) * float(course) / 4.0
			var high := EAVES + (RIDGE - EAVES) * float(course + 1) / 4.0
			var half_low := length * 0.5 * (1.0 - float(course) / 4.0)
			var half_high := length * 0.5 * (1.0 - float(course + 1) / 4.0)
			kit.slab([Vector3(length * 0.5 - half_low, low, 0.0), Vector3(length * 0.5 + half_low, low, 0.0), Vector3(length * 0.5 + half_high, high, 0.0), Vector3(length * 0.5 - half_high, high, 0.0)], Vector3(0.0, 0.0, 0.12), _varied(PLATE_DARK, course + wall_seed * 5, 0.2))
	for opening: Dictionary in openings:
		var at: float = opening["at"]
		var half := float(opening["width"]) * 0.5
		var sill: float = opening.get("sill", 0.0)
		var top := sill + float(opening["height"])
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.26, top - sill + 0.26, 0.5), Vector3(at + side * (half + 0.13), (sill + top) * 0.5 + 0.13, 0.05), GREEN)
			for bolt in int((top - sill) / 0.32) + 1:
				kit.box(Vector3(0.06, 0.06, 0.03), Vector3(at + side * (half + 0.13), sill + 0.12 + 0.32 * float(bolt), -0.21), GREEN.lightened(0.25))
			for chip in 4:
				kit.box(Vector3(0.1 + 0.1 * SimMath.hash2(chip, 7), 0.12, 0.02), Vector3(at + side * (half + 0.1), lerpf(sill, top, SimMath.hash2(chip + int(side) * 3, 8)), -0.205), RUST)
		kit.box(Vector3(half * 2.0 + 0.52, 0.28, 0.52), Vector3(at, top + 0.14, 0.05), GREEN)
		if sill > 0.0:
			kit.box(Vector3(half * 2.0 + 0.52, 0.12, 0.6), Vector3(at, sill - 0.06, 0.0), GREEN.lightened(0.06))
	return kit.build()


func _plate(kit: ModelKit, at: Rect2, length: float, pick: int, openings: Array) -> void:
	var tone := _varied(PLATE, pick, 0.28)
	var kind := SimMath.hash2(pick, 5)
	if kind < 0.13:
		tone = _varied(GREEN, pick, 0.15)
	elif kind < 0.2:
		tone = _varied(MAROON, pick, 0.15)
	elif kind < 0.36:
		tone = tone.lerp(RUST, 0.5)
	var bow := 0.05 + 0.1 * SimMath.hash2(pick, 6)
	var cuts: Array[float] = []
	for strip in 7:
		cuts.append(at.position.x + at.size.x * float(strip) / 6.0)
	for opening: Dictionary in openings:
		for edge: float in [-0.5, 0.5]:
			var cut := float(opening["at"]) + edge * float(opening["width"])
			if cut > at.position.x and cut < at.end.x:
				cuts.append(cut)
	cuts.sort()
	for strip in cuts.size() - 1:
		var from := maxf(cuts[strip], 0.0)
		var to := minf(cuts[strip + 1], length)
		if to - from < 0.004:
			continue
		var near := -bow * sin(PI * clampf((from - at.position.x) / at.size.x, 0.0, 1.0))
		var far := -bow * sin(PI * clampf((to - at.position.x) / at.size.x, 0.0, 1.0))
		for span in _beside_openings((from + to) * 0.5, at.position.y, at.end.y, openings):
			kit.slab([Vector3(from, span.x + 0.012, near), Vector3(to, span.x + 0.012, far), Vector3(to, span.y - 0.012, far), Vector3(from, span.y - 0.012, near)], Vector3(0.0, 0.0, 0.22), _varied(tone, pick * 3 + strip, 0.05))
	# Rivets: down each side, along the top, and the arc.
	var spots: Array[Vector2] = []
	var down := int(at.size.y / 0.17)
	for i in down:
		var y := at.position.y + (float(i) + 0.5) * at.size.y / float(down)
		spots.append(Vector2(at.position.x + 0.07, y))
		spots.append(Vector2(at.end.x - 0.07, y))
	if kind > 0.45:
		var middle := Vector2(at.position.x + at.size.x * SimMath.hash2(pick, 9), at.position.y - 0.2 + (at.size.y + 0.4) * float(kind > 0.72))
		var radius := 0.55 + 0.6 * SimMath.hash2(pick, 10)
		for i in 26:
			var around := TAU * float(i) / 26.0
			var spot := middle + Vector2(cos(around), sin(around)) * radius
			if at.grow(-0.08).has_point(spot):
				spots.append(spot)
	for spot in spots:
		if spot.x < 0.05 or spot.x > length - 0.05 or _over_opening(spot, openings):
			continue
		var out := bow * sin(PI * clampf((spot.x - at.position.x) / at.size.x, 0.0, 1.0))
		kit.box(Vector3(0.045, 0.045, 0.03), Vector3(spot.x, spot.y, -out - 0.012), tone.lightened(0.22))


# What is left of an upright strip of wall, `low` to `high`, at `along`.
static func _beside_openings(along: float, low: float, high: float, openings: Array) -> Array[Vector2]:
	var spans: Array[Vector2] = [Vector2(low, high)]
	for opening: Dictionary in openings:
		if absf(along - float(opening["at"])) > float(opening["width"]) * 0.5:
			continue
		var sill: float = opening.get("sill", 0.0)
		var top := sill + float(opening["height"])
		spans = []
		if low < sill:
			spans.append(Vector2(low, minf(high, sill)))
		if high > top:
			spans.append(Vector2(maxf(low, top), high))
	return spans


static func _over_opening(spot: Vector2, openings: Array) -> bool:
	for opening: Dictionary in openings:
		var sill: float = opening.get("sill", 0.0)
		if absf(spot.x - float(opening["at"])) < float(opening["width"]) * 0.5 + 0.05 and spot.y > sill - 0.05 and spot.y < sill + float(opening["height"]) + 0.05:
			return true
	return false


func _roof() -> void:
	var half := (RIGHT - LEFT) * 0.5
	for side: float in [-1.0, 1.0]:
		var kit := ModelKit.new()
		var sheets := 30
		for i in sheets:
			var from := BACK - 0.5 + (FRONT - BACK + 1.0) * float(i) / float(sheets)
			var to := from + (FRONT - BACK + 1.0) / float(sheets) + 0.01
			var lift := 0.05 * float(i % 2)
			kit.slab([Vector3(MIDDLE + side * (half + 0.5), EAVES - 0.15 + lift, from), Vector3(MIDDLE + side * (half + 0.5), EAVES - 0.15 + lift, to), Vector3(MIDDLE, RIDGE + lift, to), Vector3(MIDDLE, RIDGE + lift, from)], Vector3(0.0, 0.08, 0.0), _varied(PLATE_DARK.lerp(RUST, 0.4 * SimMath.hash2(i, 4)), i + int(side), 0.2))
		piece(kit.build(), Vector3(MIDDLE + side * half * 0.5, (EAVES + RIDGE) * 0.5 - 0.1, 0.0), Vector3(-side * (RIDGE - EAVES), -half, 0.0))
	# Trusses, in angle iron.
	var truss := ModelKit.new()
	for z: float in [-5.6, -2.0, 1.7, 5.3]:
		truss.box(Vector3(half * 2.0, 0.14, 0.12), Vector3(MIDDLE, EAVES - 0.05, z), GREEN)
		for side: float in [-1.0, 1.0]:
			_rod(truss, Vector3(MIDDLE + side * half, EAVES - 0.05, z), Vector3(MIDDLE, RIDGE - 0.12, z), 0.13, GREEN)
			_rod(truss, Vector3(MIDDLE + side * half * 0.5, EAVES, z), Vector3(MIDDLE + side * half * 0.5, (EAVES + RIDGE) * 0.5, z), 0.08, GREEN.darkened(0.15))
			_rod(truss, Vector3(MIDDLE, EAVES, z), Vector3(MIDDLE + side * half * 0.5, (EAVES + RIDGE) * 0.5, z), 0.08, GREEN.darkened(0.15))
			truss.box(Vector3(0.5, 0.42, 0.04), Vector3(MIDDLE + side * (half - 0.35), EAVES + 0.05, z - 0.07), GREEN.lightened(0.08))
		truss.box(Vector3(0.08, RIDGE - EAVES, 0.08), Vector3(MIDDLE, (EAVES + RIDGE) * 0.5, z), GREEN.darkened(0.15))
	piece(truss.build(), Vector3(0.0, EAVES - 0.35, 0.0), Vector3.DOWN)


# Tread plate, bolted down in odd sizes and worn bright where he walks.
func _floor() -> void:
	var kit := ModelKit.new()
	var z := BACK - 3.2
	var row := 0
	while z < FRONT + 0.6:
		var deep := minf(1.15 + 0.7 * SimMath.hash2(row, 12), FRONT + 0.62 - z)
		var x := LEFT - 3.4 + 0.8 * SimMath.hash2(row, 13)
		var column := 0
		while x < RIGHT + 0.5:
			var wide := minf(1.2 + 1.1 * SimMath.hash2(row * 37 + column, 14), RIGHT + 0.6 - x)
			var pick := row * 53 + column
			var middle := Vector3(x + wide * 0.5, 0.0, z + deep * 0.5)
			var walked := clampf(1.0 - absf(middle.x + 3.3) / 1.1, 0.0, 1.0) # up and down, up and down
			var tone := _varied(PLATE.lerp(PLATE_WORN, 0.2 + 0.7 * walked), pick, 0.2)
			if SimMath.hash2(pick, 15) < 0.14:
				tone = tone.lerp(RUST, 0.45)
			kit.box(Vector3(wide - 0.02, 0.2, deep - 0.02), middle + Vector3(0.0, -0.1 - 0.008 * SimMath.hash2(pick, 16), 0.0), tone)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				kit.box(Vector3(0.06, 0.02, 0.06), middle + Vector3(corner.x * (wide * 0.5 - 0.09), 0.004, corner.y * (deep * 0.5 - 0.09)), tone.lightened(0.2))
			if pick % 2 == 0 and absf(middle.x) > 1.2:
				# The tread, a lozenge at a time.
				for stud in int(wide / 0.3) * int(deep / 0.3):
					var across := stud % maxi(int(wide / 0.3), 1)
					var along := stud / maxi(int(wide / 0.3), 1)
					kit.box(Vector3(0.12, 0.012, 0.03), Vector3(x + 0.2 + 0.3 * float(across), 0.002, z + 0.18 + 0.3 * float(along)), tone.lightened(0.09), Vector3(0.0, 0.7 if (across + along) % 2 == 0 else -0.7, 0.0))
			x += wide
			column += 1
		z += deep
		row += 1
	kit.box(Vector3(RIGHT - LEFT + 4.2, 0.1, FRONT - BACK + 4.0), Vector3(MIDDLE - 1.6, -0.09, (FRONT + BACK) * 0.5 - 1.4), INK)
	var node := put(kit.build(), Vector3.ZERO)
	node.set("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


# The only cold rails in Hell, and beside them the rodding and wires that run
# from the frame out to the points and the signals.
func _shed_road() -> void:
	var kit := ModelKit.new()
	var long := FRONT - BUFFERS + 0.4
	var middle := (FRONT + BUFFERS) * 0.5
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, RAIL_TOP, long), Vector3(side * TRACK_AT, RAIL_TOP * 0.5, middle), Color("#1d2025"))
		kit.box(Vector3(0.05, 0.012, long), Vector3(side * TRACK_AT, RAIL_TOP + 0.004, middle), Color("#383e46"))
		for chair in 13:
			kit.box(Vector3(0.26, 0.04, 0.16), Vector3(side * TRACK_AT, 0.02, BUFFERS + 0.4 + 0.78 * float(chair)), PLATE_DARK)
	# Decking in the wheels' way, a hair under the rail.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.52, 0.035, 6.4), Vector3(side * 1.08, 0.017, -0.1), PLATE_WORN.darkened(0.12))
	for line in 6:
		var x := -2.3 - 0.13 * float(line)
		var rod := line < 3
		kit.box(Vector3(0.05 if rod else 0.022, 0.05 if rod else 0.022, FRONT - CABIN_EDGE + 1.0), Vector3(x, 0.09, (FRONT + CABIN_EDGE) * 0.5 + 0.4), STEEL_OILED.darkened(0.45) if rod else STEEL_OILED.darkened(0.2))
	for stool in 6:
		kit.box(Vector3(0.95, 0.07, 0.1), Vector3(-2.62, 0.035, CABIN_EDGE + 0.6 + 1.95 * float(stool)), PLATE_DARK)
		for roller in 6:
			kit.cylinder(0.07, 0.07, 0.05, 6, Vector3(-2.3 - 0.13 * float(roller), 0.06, CABIN_EDGE + 0.6 + 1.95 * float(stool)), PLATE_WORN, Vector3(0.0, 0.0, HALF_PI))
	put(kit.build(), Vector3.ZERO)
	put(GarageProps.oil_stain(0.75, 4), Vector3(0.1, 0.012, 0.5))
	put(GarageProps.oil_stain(0.5, 9), Vector3(-3.9, 0.012, -1.6))


# The end of the road: rails bent up into a frame, a beam, and two buffers.
func _buffer_stop() -> void:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		var x := side * TRACK_AT
		kit.tube([Vector3(x, 0.06, 1.1), Vector3(x, 0.14, 0.75), Vector3(x, 0.5, 0.42), Vector3(x, 1.25, 0.1)], [Vector2(0.06, 0.08), Vector2(0.06, 0.08), Vector2(0.06, 0.08), Vector2(0.06, 0.08)], Vector3.RIGHT, Color("#22262c"), 6)
		kit.tube([Vector3(x, 0.0, -1.15), Vector3(x, 0.6, -0.55), Vector3(x, 1.15, 0.0)], [Vector2(0.06, 0.08), Vector2(0.06, 0.08), Vector2(0.06, 0.08)], Vector3.RIGHT, Color("#22262c"), 6)
		# Casing, rod and head, all oiled.
		kit.cylinder(0.3, 0.36, 0.3, 12, Vector3(x * 1.05, 0.92, 0.22), PLATE_DARK, Vector3(HALF_PI, 0.0, 0.0))
		kit.cylinder(0.15, 0.15, 0.4, 10, Vector3(x * 1.05, 0.92, 0.5), STEEL, Vector3(HALF_PI, 0.0, 0.0))
		_wheel(kit, Vector3(x * 1.05, 0.92, 0.72), 0.27, 0.07, STEEL_OILED)
		_wheel(kit, Vector3(x * 1.05, 0.92, 0.765), 0.16, 0.03, STEEL)
	for stripe in 8:
		kit.box(Vector3(0.32, 0.36, 0.2), Vector3(-1.12 + 0.32 * float(stripe), 0.92, 0.04), _varied(SIGNAL_RED.darkened(0.25) if stripe % 2 == 0 else ENAMEL.darkened(0.2), stripe, 0.12))
	kit.box(Vector3(2.7, 0.05, 0.24), Vector3(0.0, 1.12, 0.04), PLATE_DARK)
	# Where something came back too hard, once.
	kit.box(Vector3(0.5, 0.2, 0.06), Vector3(0.35, 0.84, 0.13), PLATE_DARK, Vector3(0.25, 0.1, 0.15))
	var clear := in_the_way(Vector2(-1.2, BUFFERS), Vector2(1.2, BUFFERS), 0.7, 1.2)
	clear.adopt(put(kit.build(), Vector3(0.0, 0.0, BUFFERS - 0.35)))


# --- The cabin ---------------------------------------------------------------

func _cabin_floor() -> void:
	var kit := ModelKit.new()
	var deep := CABIN_EDGE - BACK
	var from := LEFT + 0.05
	var to := RIGHT - 1.15
	var wide := to - from
	for plank in 26:
		var x := from + wide * (float(plank) + 0.5) / 26.0
		kit.box(Vector3(wide / 26.0 - 0.012, 0.07, deep), Vector3(x, CABIN_FLOOR - 0.035, BACK + deep * 0.5), _varied(WOOD, plank, 0.2))
	# The head of the stair.
	kit.box(Vector3(1.15, 0.07, 1.3), Vector3(RIGHT - 0.6, CABIN_FLOOR - 0.035, BACK + 0.65), WOOD.darkened(0.1))
	# Girders, with web and flange, and rivets along them.
	for z: float in [CABIN_EDGE - 0.08, BACK + 1.2]:
		kit.box(Vector3(wide, 0.34, 0.06), Vector3((from + to) * 0.5, CABIN_FLOOR - 0.25, z), GREEN)
		for flange: float in [-0.08, -0.42]:
			kit.box(Vector3(wide, 0.05, 0.22), Vector3((from + to) * 0.5, CABIN_FLOOR + flange, z), GREEN.lightened(0.05))
	for rivet in 40:
		kit.box(Vector3(0.045, 0.045, 0.02), Vector3(from + 0.15 + (wide - 0.3) * float(rivet) / 39.0, CABIN_FLOOR - 0.16 - 0.18 * float(rivet % 2), CABIN_EDGE - 0.045), GREEN.lightened(0.3))
	for chip in 13:
		kit.box(Vector3(0.12 + 0.25 * SimMath.hash2(chip, 21), 0.08, 0.015), Vector3(from + wide * SimMath.hash2(chip, 22), CABIN_FLOOR - 0.18 - 0.18 * SimMath.hash2(chip, 23), CABIN_EDGE - 0.043), RUST)
	# Its legs, laced like a crane's.
	for x: float in [LEFT + 0.6, -2.35, 2.35, RIGHT - 1.35]:
		for side: float in [-0.13, 0.13]:
			kit.box(Vector3(0.06, CABIN_FLOOR - 0.4, 0.16), Vector3(x + side, (CABIN_FLOOR - 0.4) * 0.5, CABIN_EDGE - 0.12), GREEN)
		for lace in 7:
			var y := 0.2 + 0.33 * float(lace)
			_rod(kit, Vector3(x - 0.13, y, CABIN_EDGE - 0.06), Vector3(x + 0.13, y + 0.3, CABIN_EDGE - 0.06), 0.03, GREEN.lightened(0.1))
		kit.box(Vector3(0.46, 0.05, 0.4), Vector3(x, 0.025, CABIN_EDGE - 0.12), PLATE_DARK)
	# The rail at either end of the frame, and the one red lamp on it.
	for span: Vector2 in [Vector2(from + 0.1, LEVER_FROM - 0.35), Vector2(LEVER_FROM + LEVER_STEP * float(LEVERS) + 0.1, to)]:
		for rail: float in [0.55, 1.05]:
			kit.box(Vector3(span.y - span.x, 0.05, 0.05), Vector3((span.x + span.y) * 0.5, CABIN_FLOOR + rail, CABIN_EDGE - 0.1), GREEN.lightened(0.05))
		for post: float in [span.x, (span.x + span.y) * 0.5, span.y]:
			kit.box(Vector3(0.06, 1.05, 0.06), Vector3(post, CABIN_FLOOR + 0.52, CABIN_EDGE - 0.1), GREEN)
	var lamp_at := Vector3(3.05, CABIN_FLOOR + 1.08, CABIN_EDGE - 0.1)
	kit.box(Vector3(0.28, 0.07, 0.28), lamp_at + Vector3(0.0, 0.03, 0.0), INK)
	kit.box(Vector3(0.26, 0.34, 0.24), lamp_at + Vector3(0.0, 0.23, 0.0), PLATE_DARK)
	kit.cylinder(0.3, 0.16, 0.12, 8, lamp_at + Vector3(0.0, 0.46, 0.0), INK)
	kit.cylinder(0.2, 0.2, 0.06, 12, lamp_at + Vector3(0.0, 0.24, 0.14), Garage.glow(LAMP_RED, 0.95), Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.2, 0.2, 0.06, 12, lamp_at + Vector3(-0.15, 0.24, 0.0), Garage.glow(LAMP_RED, 0.8), Vector3(0.0, 0.0, HALF_PI))
	_cabin = piece(kit.build(), Vector3(0.0, 0.0, CABIN_EDGE), Vector3(0.0, 0.0, 1.0))


# How a lever leans, home or pulled over.
static func _lean(pulled: bool) -> float:
	return -0.42 if pulled else 0.2


func _lever_frame() -> void:
	var kit := ModelKit.new()
	var long := LEVER_STEP * float(LEVERS) + 0.3
	var middle := LEVER_FROM + long * 0.5 - 0.25
	var foot := Vector3(0.0, CABIN_FLOOR, CABIN_EDGE - 0.42)
	# The casting: a low curved hood with a slot to each lever.
	kit.box(Vector3(long, 0.2, 0.62), Vector3(middle, foot.y + 0.1, foot.z), PLATE_DARK)
	kit.box(Vector3(long, 0.1, 0.44), Vector3(middle, foot.y + 0.24, foot.z), PLATE.lightened(0.04))
	kit.box(Vector3(long + 0.06, 0.05, 0.05), Vector3(middle, foot.y + 0.2, foot.z + 0.31), BRASS.darkened(0.2))
	for i in LEVERS:
		var x := LEVER_FROM + LEVER_STEP * float(i)
		kit.box(Vector3(0.022, 0.12, 0.5), Vector3(x + LEVER_STEP * 0.5, foot.y + 0.29, foot.z), PLATE_WORN)
		# A number to each, on the edge of the floor.
		kit.cylinder(0.12, 0.12, 0.02, 10, Vector3(x, CABIN_FLOOR + 0.1, foot.z + 0.325), ENAMEL, Vector3(HALF_PI, 0.0, 0.0))
		kit.box(Vector3(0.025 + 0.03 * float(i % 3), 0.05, 0.01), Vector3(x, CABIN_FLOOR + 0.1, foot.z + 0.34), INK)
		# Down through the floor, every one of them joined to something.
		_rod(kit, Vector3(x, CABIN_FLOOR, foot.z + 0.05), Vector3(x, 2.02, foot.z + 0.05), 0.03, STEEL_OILED.darkened(0.3))
		kit.box(Vector3(0.05, 0.2, 0.07), Vector3(x, 1.96, foot.z + 0.02), PLATE_WORN)
		var pulled: bool = LEVER_KINDS[i] == 3 and i != SHED_LEVER or i == 7
		var node := put(_lever(LEVER_KINDS[i], i == SHED_LEVER), Vector3(x, foot.y + 0.2, foot.z))
		node.rotation.x = _lean(pulled)
		_cabin.adopt(node)
		if i == SHED_LEVER:
			_shed_lever = node
	# They crank one shaft, and what leaves it goes down the post to the floor.
	_rod(kit, Vector3(LEVER_FROM - 0.2, 1.9, foot.z), Vector3(LEVER_FROM + long - 0.3, 1.9, foot.z), 0.09, STEEL_OILED.darkened(0.35))
	for i in 5:
		_rod(kit, Vector3(-2.3 - 0.13 * float(i), 1.9, foot.z + 0.04), Vector3(-2.3 - 0.13 * float(i), 0.1, CABIN_EDGE - 0.25), 0.03, STEEL_OILED.darkened(0.35))
	_cabin.adopt(put(kit.build(), Vector3.ZERO))


# One lever, from its pivot up: painted by what it works, its handle bare steel
# where hands have been.
func _lever(kind: int, rag: bool) -> ArrayMesh:
	var paint: Color = [SIGNAL_RED, LEVER_BLUE, LEVER_YELLOW, LEVER_BLACK][kind]
	var kit := ModelKit.new()
	kit.box(Vector3(0.05, 0.95, 0.1), Vector3(0.0, 0.5, 0.0), paint)
	kit.box(Vector3(0.056, 0.1, 0.106), Vector3(0.0, 0.62, 0.0), ENAMEL if kind != 0 else paint.lightened(0.3))
	kit.box(Vector3(0.045, 0.16, 0.08), Vector3(0.0, 1.04, 0.0), STEEL_OILED)
	kit.cylinder(0.05, 0.055, 0.34, 8, Vector3(0.0, 1.28, 0.0), STEEL.lightened(0.2))
	kit.blob(0.035, Vector3(0.0, 1.46, 0.0), STEEL.lightened(0.25), Vector3.ONE, 0.0, 1, 1)
	# The catch handle behind it.
	_rod(kit, Vector3(0.0, 0.98, 0.075), Vector3(0.0, 1.38, 0.1), 0.026, BRASS)
	if rag:
		kit.box(Vector3(0.09, 0.2, 0.1), Vector3(0.0, 1.24, 0.0), Color("#8b8f88"))
		kit.box(Vector3(0.05, 0.2, 0.03), Vector3(0.05, 1.08, -0.03), Color("#9a9e96"), Vector3(0.1, 0.0, 0.2))
	return kit.build()


# The shelf over the levers: block instruments in wooden cases with brass
# bezels, their bells beside them, and lamps for what is on the line.
func _block_shelf() -> void:
	var kit := ModelKit.new()
	var shelf := Vector3(-0.95, CABIN_FLOOR + 1.76, CABIN_EDGE - 0.75)
	kit.box(Vector3(5.7, 0.06, 0.4), shelf, WOOD.lightened(0.12))
	kit.box(Vector3(5.7, 0.08, 0.03), shelf + Vector3(0.0, -0.01, 0.21), BRASS.darkened(0.15))
	for hanger in 5:
		_rod(kit, shelf + Vector3(-2.6 + 1.3 * float(hanger), 0.0, -0.16), shelf + Vector3(-2.6 + 1.3 * float(hanger), 0.95, -0.16), 0.035, GREEN)
	for i in 6:
		var at := shelf + Vector3(-2.35 + 0.94 * float(i), 0.03, 0.0)
		if i % 2 == 0:
			# An instrument: arched case, dial, needle.
			kit.box(Vector3(0.44, 0.5, 0.26), at + Vector3(0.0, 0.25, 0.0), _varied(Color("#5a3b2b"), i, 0.15))
			kit.cylinder(0.44, 0.44, 0.26, 14, at + Vector3(0.0, 0.5, 0.0), _varied(Color("#5a3b2b"), i, 0.15), Vector3(HALF_PI, 0.0, 0.0))
			_wheel(kit, at + Vector3(0.0, 0.46, 0.14), 0.18, 0.03, BRASS)
			_wheel(kit, at + Vector3(0.0, 0.46, 0.155), 0.15, 0.03, Garage.glow(ENAMEL, 0.12))
			kit.box(Vector3(0.1, 0.07, 0.008), at + Vector3(-0.07, 0.53, 0.174), SIGNAL_RED)
			kit.box(Vector3(0.1, 0.07, 0.008), at + Vector3(0.07, 0.53, 0.174), Color("#3d7a55"))
			kit.box(Vector3(0.12, 0.05, 0.05), at + Vector3(0.0, 0.14, 0.15), BRASS)
			if i != 2:
				kit.box(Vector3(0.016, 0.17, 0.01), at + Vector3(-0.045, 0.5, 0.18), INK, Vector3(0.0, 0.0, 0.6))
		else:
			# A bell: brass dome on a box.
			kit.box(Vector3(0.36, 0.2, 0.26), at + Vector3(0.0, 0.1, 0.0), _varied(Color("#5a3b2b"), i, 0.15))
			kit.cylinder(0.1, 0.3, 0.11, 12, at + Vector3(0.0, 0.38, 0.0), BRASS.lightened(0.2))
			kit.cylinder(0.3, 0.33, 0.07, 12, at + Vector3(0.0, 0.29, 0.0), BRASS.lightened(0.08))
			kit.box(Vector3(0.04, 0.08, 0.04), at + Vector3(0.0, 0.23, 0.0), PLATE_DARK)
			if i != 3:
				_rod(kit, at + Vector3(0.24, 0.2, 0.05), at + Vector3(0.21, 0.36, 0.05), 0.022, STEEL)
	_cabin.adopt(put(kit.build(), Vector3.ZERO))
	_hammer = put(ModelKit.new().box(Vector3(0.022, 0.18, 0.022), Vector3(0.0, 0.09, 0.0), STEEL).blob(0.035, Vector3(0.0, 0.18, 0.0), BRASS.lightened(0.3), Vector3.ONE, 0.0, 1, 0).build(), shelf + Vector3(-2.35 + 0.94 * 3.0 + 0.25, 0.2, 0.05))
	_cabin.adopt(_hammer)
	_needle = put(ModelKit.new().box(Vector3(0.018, 0.17, 0.01), Vector3(0.0, 0.05, 0.0), INK).build(), shelf + Vector3(-2.35 + 0.94 * 2.0, 0.49, 0.182))
	_cabin.adopt(_needle)
	# On the wall behind: the diagram of the line, which has one end.
	var diagram := ModelKit.new()
	diagram.box(Vector3(3.6, 0.95, 0.05), Vector3.ZERO, WOOD.lightened(0.1))
	diagram.box(Vector3(3.44, 0.8, 0.05), Vector3(0.0, 0.0, 0.01), Garage.glow(ENAMEL.darkened(0.1), 0.06))
	diagram.box(Vector3(3.0, 0.03, 0.01), Vector3(0.0, 0.08, 0.04), INK)
	diagram.box(Vector3(0.5, 0.03, 0.01), Vector3(-0.35, -0.08, 0.04), INK, Vector3(0.0, 0.0, 0.7))
	diagram.box(Vector3(0.9, 0.03, 0.01), Vector3(-0.95, -0.24, 0.04), INK)
	for mark in 7:
		diagram.box(Vector3(0.03, 0.14, 0.01), Vector3(-1.3 + 0.4 * float(mark), 0.17, 0.04), SIGNAL_RED)
	_wheel(diagram, Vector3(1.5, 0.08, 0.04), 0.13, 0.02, INK)
	var on_wall := walls["back"] as GarageWall
	on_wall.mount(diagram.build(), RIGHT + 1.0, CABIN_FLOOR + 1.35, 0.14)


# The iron stair, up the right-hand wall to the back of the cabin.
func _stair() -> void:
	var kit := ModelKit.new()
	var x := RIGHT - 0.72
	var foot := -1.9
	var head := BACK + 1.25
	var steps := 13
	for step in steps:
		var share := (float(step) + 1.0) / float(steps)
		var at := Vector3(x, CABIN_FLOOR * share, lerpf(foot, head, share - 0.5 / float(steps)))
		kit.box(Vector3(0.84, 0.035, 0.3), at, _varied(PLATE_WORN, step, 0.14))
		kit.box(Vector3(0.84, 0.05, 0.03), at + Vector3(0.0, -0.01, 0.15), STEEL)
	for side: float in [-0.44, 0.44]:
		kit.slab([Vector3(x + side, -0.02, foot + 0.12), Vector3(x + side, 0.26, foot + 0.12), Vector3(x + side, CABIN_FLOOR + 0.06, head), Vector3(x + side, CABIN_FLOOR - 0.24, head)], Vector3(0.05, 0.0, 0.0), GREEN)
	# One handrail, worn bright.
	var rail := x - 0.44
	_rod(kit, Vector3(rail, 1.0, foot + 0.1), Vector3(rail, CABIN_FLOOR + 0.98, head), 0.05, STEEL)
	for post in 5:
		var share := float(post) / 4.0
		kit.box(Vector3(0.045, 0.95, 0.045), Vector3(rail, CABIN_FLOOR * share + 0.5, lerpf(foot + 0.1, head, share)), GREEN)
	_cabin.adopt(put(kit.build(), Vector3.ZERO))


# --- The right-hand wall --------------------------------------------------------

# The train board: enamel, with slots for tin plates. Every DOWN slot is full
# and every UP slot is empty.
func _train_board(on: GarageWall) -> void:
	var kit := ModelKit.new()
	var along := FRONT + 0.55
	kit.box(Vector3(2.7, 2.3, 0.06), Vector3(0.0, 2.2, 0.17), INK)
	kit.box(Vector3(2.58, 2.18, 0.05), Vector3(0.0, 2.2, 0.185), Garage.glow(ENAMEL.darkened(0.12), 0.05))
	kit.box(Vector3(0.05, 2.18, 0.03), Vector3(0.0, 2.2, 0.21), INK)
	kit.box(Vector3(2.58, 0.05, 0.03), Vector3(0.0, 2.88, 0.21), INK)
	for row in 9:
		var y := 2.72 - 0.185 * float(row)
		for column in 2:
			var x := -0.65 + 1.3 * float(column)
			kit.box(Vector3(1.12, 0.145, 0.012), Vector3(x, y, 0.212), Color("#262a31"))
			kit.box(Vector3(1.14, 0.02, 0.03), Vector3(x, y - 0.075, 0.22), STEEL_OILED)
			if column == 1: # on the left as it is read
				var pick := row * 5
				kit.box(Vector3(1.08, 0.125, 0.012), Vector3(x + 0.012 * (SimMath.hash2(pick, 31) - 0.5), y, 0.222), _varied(STEEL.lightened(0.12), pick, 0.16), Vector3(0.0, 0.0, 0.03 * (SimMath.hash2(pick, 32) - 0.5)))
				for word in 3:
					var wide := 0.1 + 0.16 * SimMath.hash2(pick + word, 33)
					kit.box(Vector3(wide, 0.05, 0.006), Vector3(x - 0.36 + 0.33 * float(word), y, 0.231), INK)
	# The box of plates under it, still a good many to go.
	kit.box(Vector3(1.2, 0.3, 0.3), Vector3(-0.5, 0.75, 0.3), GREEN.darkened(0.1))
	for plate in 12:
		kit.box(Vector3(0.05, 0.2, 0.24), Vector3(-1.0 + 0.085 * float(plate), 0.94, 0.3), _varied(STEEL, plate, 0.2), Vector3(0.0, 0.0, 0.12 * (SimMath.hash2(plate, 34) - 0.5)))
	on.mount(kit.build(), along)
	on.mount(_lettering("DOWN", 0.22, INK), along - 0.65, 3.08, 0.225)
	on.mount(_lettering("UP", 0.22, INK), along + 0.65, 3.08, 0.225)


# Glazing bars in the window over the main line, and a telescope on the sill.
func _window(on: GarageWall) -> void:
	var kit := ModelKit.new()
	var wide: float = WINDOW["width"]
	var tall: float = WINDOW["height"]
	var sill: float = WINDOW["sill"]
	for bar in 3:
		kit.box(Vector3(0.05, tall, 0.06), Vector3(-wide * 0.25 + wide * 0.25 * float(bar), sill + tall * 0.5, -0.08), GREEN.darkened(0.2))
	kit.box(Vector3(wide, 0.05, 0.06), Vector3(0.0, sill + tall * 0.62, -0.08), GREEN.darkened(0.2))
	kit.cylinder(0.08, 0.1, 0.36, 10, Vector3(-0.9, sill + 0.09, 0.1), BRASS, Vector3(HALF_PI, 1.2, 0.0))
	kit.cylinder(0.06, 0.07, 0.24, 10, Vector3(-0.65, sill + 0.09, 0.2), BRASS.lightened(0.2), Vector3(HALF_PI, 1.2, 0.0))
	kit.cylinder(0.11, 0.09, 0.12, 8, Vector3(0.55, sill + 0.09, 0.12), ENAMEL)
	kit.cylinder(0.11, 0.09, 0.12, 8, Vector3(0.72, sill + 0.09, 0.08), ENAMEL.darkened(0.2))
	# Detonators in a tin, and flags rolled on a hook below: only red ones.
	kit.box(Vector3(0.4, 0.12, 0.2), Vector3(1.15, sill + 0.09, 0.1), SIGNAL_RED.darkened(0.3))
	for flag in 3:
		_rod(kit, Vector3(0.9 + 0.12 * float(flag), 0.82, 0.12), Vector3(0.95 + 0.16 * float(flag), 0.1, 0.24), 0.025, WOOD.lightened(0.2))
		_rod(kit, Vector3(0.905 + 0.125 * float(flag), 0.74, 0.13), Vector3(0.93 + 0.145 * float(flag), 0.38, 0.19), 0.06, SIGNAL_RED)
	on.mount(kit.build(), WINDOW["at"])


# --- The left-hand wall ----------------------------------------------------------

# Number plates off locomotives, no two alike.
func _number_plates(on: GarageWall) -> void:
	var numbers := ["4406", "31", "1187", "750", "8", "2214", "5563", "17", "612", "3301", "90", "448", "1029"]
	var spots := [
		Vector2(-1.5, 3.55), Vector2(-0.62, 3.62), Vector2(0.28, 3.5), Vector2(1.2, 3.6),
		Vector2(-1.2, 2.95), Vector2(-0.2, 2.92), Vector2(0.72, 3.0), Vector2(1.55, 2.95),
		Vector2(-1.55, 2.38), Vector2(-0.68, 2.3), Vector2(0.2, 2.4), Vector2(1.1, 2.33), Vector2(-0.3, 1.78),
	]
	var fields: Array[Color] = [SIGNAL_RED.darkened(0.35), INK, GREEN.darkened(0.1), INK, LEVER_BLUE.darkened(0.45), MAROON]
	var kit := ModelKit.new()
	for i in numbers.size():
		var spot: Vector2 = spots[i]
		var wide := 0.2 + 0.125 * float((numbers[i] as String).length())
		var tilt := 0.06 * (SimMath.hash2(i, 41) - 0.5)
		if i % 3 == 1:
			kit.cylinder(0.54, 0.54, 0.05, 16, Vector3(spot.x, spot.y, 0.15), BRASS, Vector3(HALF_PI, 0.0, 0.0))
			kit.cylinder(0.47, 0.47, 0.03, 16, Vector3(spot.x, spot.y, 0.17), fields[i % 6], Vector3(HALF_PI, 0.0, 0.0))
		else:
			kit.box(Vector3(wide + 0.1, 0.4, 0.05), Vector3(spot.x, spot.y, 0.15), _varied(BRASS, i, 0.12), Vector3(0.0, 0.0, tilt))
			kit.box(Vector3(wide + 0.04, 0.34, 0.03), Vector3(spot.x, spot.y, 0.17), fields[i % 6], Vector3(0.0, 0.0, tilt))
	on.mount(kit.build(), -1.75 - BACK)
	for i in numbers.size():
		var spot: Vector2 = spots[i]
		on.mount(_lettering(numbers[i], 0.2 if i % 3 != 1 else 0.16, BRASS.lightened(0.35)), -1.75 - BACK - spot.x, spot.y, 0.195)


# A big station clock. He took the hands off.
func _station_clock(on: GarageWall) -> void:
	var kit := ModelKit.new()
	_wheel(kit, Vector3(0.0, 0.0, 0.16), 0.66, 0.16, INK)
	_wheel(kit, Vector3(0.0, 0.0, 0.22), 0.6, 0.08, BRASS.darkened(0.25))
	_wheel(kit, Vector3(0.0, 0.0, 0.235), 0.54, 0.08, Garage.glow(ENAMEL, 0.14))
	for hour in 12:
		var around := TAU * float(hour) / 12.0
		kit.box(Vector3(0.045 if hour % 3 == 0 else 0.03, 0.13 if hour % 3 == 0 else 0.08, 0.01), Vector3(sin(around) * 0.44, cos(around) * 0.44, 0.28), INK, Vector3(0.0, 0.0, -around))
	_wheel(kit, Vector3(0.0, 0.0, 0.285), 0.035, 0.03, BRASS)
	on.mount(kit.build(), 1.35 - BACK, 3.25)


# The stove, made from a locomotive buffer stood on end, banked low; and by
# itself on the plate above it, his shovel.
func _stove(on: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.95, 0.06, 0.95), Vector3(0.0, 0.03, 0.75), PLATE_DARK)
	for leg: float in [-0.25, 0.25]:
		kit.box(Vector3(0.08, 0.16, 0.5), Vector3(leg, 0.12, 0.75), PLATE_DARK)
	kit.cylinder(0.52, 0.66, 0.75, 12, Vector3(0.0, 0.55, 0.75), PLATE.darkened(0.2))
	kit.cylinder(0.72, 0.72, 0.09, 14, Vector3(0.0, 0.96, 0.75), STEEL_OILED)
	kit.cylinder(0.68, 0.68, 0.06, 12, Vector3(0.0, 0.22, 0.75), PLATE_WORN)
	kit.box(Vector3(0.3, 0.24, 0.05), Vector3(0.0, 0.42, 1.06), PLATE_WORN)
	for slit in 3:
		kit.box(Vector3(0.2, 0.018, 0.02), Vector3(0.0, 0.36 + 0.06 * float(slit), 1.09), Garage.glow(Color(0.6, 0.07, 0.03), 0.4))
	kit.tube([Vector3(0.0, 0.95, 0.55), Vector3(0.0, 1.6, 0.45), Vector3(0.0, 2.0, 0.2), Vector3(0.0, 2.1, -0.2)], [Vector2(0.09, 0.09), Vector2(0.09, 0.09), Vector2(0.09, 0.09), Vector2(0.09, 0.09)], Vector3.RIGHT, PLATE_WORN, 9)
	# A kettle that has boiled dry, and a coal bucket.
	kit.cylinder(0.24, 0.28, 0.2, 10, Vector3(0.05, 1.1, 0.8), INK.lightened(0.12))
	kit.box(Vector3(0.2, 0.03, 0.03), Vector3(0.05, 1.28, 0.8), INK.lightened(0.2))
	kit.cylinder(0.42, 0.3, 0.38, 10, Vector3(0.72, 0.19, 0.6), PLATE_WORN)
	for lump in 8:
		kit.blob(0.1, Vector3(0.62 + 0.2 * SimMath.hash2(lump, 45), 0.4, 0.5 + 0.2 * SimMath.hash2(lump, 46)), INK, Vector3.ONE, 0.3, lump, 0)
	on.mount(kit.build(), 1.35 - BACK)
	var shovel := ModelKit.new()
	for hook: float in [-0.35, 0.45]:
		shovel.box(Vector3(0.05, 0.08, 0.16), Vector3(hook, -0.04, 0.16), STEEL_OILED)
	_rod(shovel, Vector3(-0.95, 0.02, 0.2), Vector3(0.35, 0.02, 0.2), 0.055, WOOD.lightened(0.35))
	shovel.box(Vector3(0.05, 0.22, 0.05), Vector3(-0.97, 0.02, 0.2), WOOD.lightened(0.3))
	shovel.box(Vector3(0.52, 0.36, 0.03), Vector3(0.62, 0.02, 0.2), STEEL.lightened(0.15))
	for edge: float in [-1.0, 1.0]:
		shovel.box(Vector3(0.5, 0.03, 0.09), Vector3(0.62, 0.02 + edge * 0.18, 0.23), STEEL)
	on.mount(shovel.build(), 3.35 - BACK, 2.75)


# A semaphore arm, bolted up for a coat rack; and a chair, hung out of the way.
func _coat_rack(on: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(1.7, 0.27, 0.05), Vector3(0.05, 2.05, 0.17), SIGNAL_RED)
	kit.box(Vector3(0.18, 0.275, 0.055), Vector3(0.55, 2.05, 0.171), ENAMEL)
	kit.box(Vector3(0.34, 0.4, 0.06), Vector3(-0.92, 2.05, 0.16), PLATE_DARK)
	for lens in 2:
		_wheel(kit, Vector3(-0.92, 2.15 - 0.2 * float(lens), 0.2), 0.075, 0.03, Color("#6b1716") if lens == 0 else Color("#1c4a3d"))
	for hook in 4:
		var x := -0.5 + 0.38 * float(hook)
		kit.box(Vector3(0.035, 0.035, 0.16), Vector3(x, 2.0, 0.26), STEEL)
	# A greatcoat with no company's buttons, and a satchel.
	kit.slab([Vector3(-0.72, 1.95, 0.24), Vector3(-0.28, 1.95, 0.24), Vector3(-0.2, 0.75, 0.24), Vector3(-0.8, 0.75, 0.24)], Vector3(0.0, 0.0, 0.14), COAT)
	kit.slab([Vector3(-0.82, 1.88, 0.26), Vector3(-0.68, 1.92, 0.26), Vector3(-0.72, 1.15, 0.26), Vector3(-0.88, 1.15, 0.26)], Vector3(0.0, 0.0, 0.12), COAT.lightened(0.07))
	kit.slab([Vector3(-0.32, 1.92, 0.26), Vector3(-0.18, 1.88, 0.26), Vector3(-0.12, 1.15, 0.26), Vector3(-0.28, 1.15, 0.26)], Vector3(0.0, 0.0, 0.12), COAT.lightened(0.07))
	for button in 4:
		kit.box(Vector3(0.035, 0.035, 0.01), Vector3(-0.46, 1.78 - 0.2 * float(button), 0.385), STEEL)
	_rod(kit, Vector3(0.26, 2.0, 0.28), Vector3(0.12, 1.3, 0.26), 0.03, LEATHER)
	_rod(kit, Vector3(0.26, 2.0, 0.28), Vector3(0.4, 1.3, 0.26), 0.03, LEATHER)
	kit.box(Vector3(0.36, 0.3, 0.12), Vector3(0.26, 1.18, 0.27), LEATHER)
	on.mount(kit.build(), 5.0 - BACK)
	var chair := ModelKit.new()
	chair.box(Vector3(0.45, 0.05, 0.42), Vector3(0.0, 0.0, 0.32), WOOD.lightened(0.15))
	for x: float in [-0.19, 0.19]:
		chair.box(Vector3(0.045, 0.45, 0.045), Vector3(x, 0.23, 0.15), WOOD.lightened(0.1))
		chair.box(Vector3(0.045, 0.45, 0.045), Vector3(x, 0.23, 0.48), WOOD.lightened(0.1))
		chair.box(Vector3(0.045, 0.5, 0.045), Vector3(x, -0.26, 0.15), WOOD.lightened(0.1))
	for slat in 3:
		chair.box(Vector3(0.38, 0.05, 0.03), Vector3(0.0, -0.18 - 0.14 * float(slat), 0.14), WOOD.lightened(0.18))
	on.mount(chair.build(), 5.3 - BACK, 3.45)


# Oil cans in a row by size on a plate shelf, and a bench under them.
func _oil_cans(on: GarageWall) -> void:
	var kit := ModelKit.new()
	var at := -4.3 - BACK
	kit.box(Vector3(2.0, 0.05, 0.32), Vector3(0.0, 1.62, 0.28), PLATE_WORN)
	for can in 7:
		var x := -0.85 + 0.28 * float(can)
		var size := 0.72 + 0.09 * float(can)
		var tone: Color = _varied([GREEN.lightened(0.12), STEEL_OILED, SIGNAL_RED.darkened(0.2)][can % 3], can, 0.12)
		kit.cylinder(0.16 * size, 0.2 * size, 0.24 * size, 10, Vector3(x, 1.65 + 0.12 * size, 0.28), tone)
		kit.cylinder(0.04 * size, 0.15 * size, 0.08 * size, 10, Vector3(x, 1.65 + 0.28 * size, 0.28), tone.lightened(0.1))
		_rod(kit, Vector3(x, 1.65 + 0.3 * size, 0.28), Vector3(x + 0.03, 1.65 + 0.52 * size, 0.28 + 0.16 * size), 0.022, BRASS)
	kit.box(Vector3(2.3, 0.09, 0.7), Vector3(0.0, 0.88, 0.5), PLATE_WORN)
	for x: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 0.84, 0.6), Vector3(x, 0.42, 0.5), GREEN)
	kit.box(Vector3(0.3, 0.2, 0.22), Vector3(-0.75, 1.02, 0.55), GREEN.lightened(0.1))
	kit.box(Vector3(0.1, 0.1, 0.36), Vector3(-0.75, 1.13, 0.58), STEEL_OILED)
	_wheel(kit, Vector3(0.3, 0.98, 0.5), 0.16, 0.08, BRASS)
	_rod(kit, Vector3(0.55, 0.95, 0.35), Vector3(1.0, 0.95, 0.7), 0.05, STEEL)
	_rod(kit, Vector3(0.75, 0.95, 0.3), Vector3(1.05, 0.95, 0.5), 0.05, STEEL_OILED)
	on.mount(kit.build(), at)


# Under the cabin floor: driving wheels off something, boiler tube, plate.
func _iron_store() -> void:
	var kit := ModelKit.new()
	for wheel in 2:
		var middle := Vector3(-4.7 + 0.35 * float(wheel), 0.95, BACK + 0.55 + 0.3 * float(wheel))
		for part in 20:
			var around := TAU * float(part) / 20.0
			kit.box(Vector3(0.31, 0.13, 0.14), middle + Vector3(sin(around) * 0.88, cos(around) * 0.88, 0.0), _varied(STEEL_OILED, part, 0.12), Vector3(0.0, 0.0, -around))
		for spoke in 10:
			var around := TAU * float(spoke) / 10.0
			kit.box(Vector3(0.07, 0.72, 0.08), middle + Vector3(sin(around) * 0.5, cos(around) * 0.5, 0.0), SIGNAL_RED.darkened(0.45), Vector3(0.0, 0.0, -around))
		_wheel(kit, middle, 0.2, 0.2, PLATE_DARK)
	for pipe in 9:
		var x := 2.9 + 0.17 * float(pipe % 5) + 0.08 * float(pipe / 5)
		kit.cylinder(0.14, 0.14, 2.3, 8, Vector3(x, 1.16, BACK + 0.45 + 0.13 * float(pipe / 5)), _varied(RUST.lerp(PLATE_WORN, 0.5), pipe, 0.2), Vector3(-0.09, 0.0, 0.03 * (float(pipe % 3) - 1.0)))
	for sheet in 6:
		kit.box(Vector3(1.7, 0.05, 1.0), Vector3(-1.2, 0.05 + 0.055 * float(sheet), BACK + 0.95), _varied(PLATE_WORN, sheet, 0.25), Vector3(0.0, 0.09 * (SimMath.hash2(sheet, 48) - 0.5) * 4.0, 0.0))
	_cabin.adopt(put(kit.build(), Vector3.ZERO))


# The sliding doors, run back on their rail to either side.
func _doors(on: GarageWall) -> void:
	var kit := ModelKit.new()
	var middle := -LEFT
	kit.box(Vector3(RIGHT - LEFT - 0.3, 0.12, 0.09), Vector3(MIDDLE, 4.42, 0.24), STEEL_OILED)
	for side: float in [-1.0, 1.0]:
		var wide := 2.1 if side > 0.0 else 3.0
		var x := side * (3.18 + wide * 0.5)
		for board in 6:
			kit.box(Vector3(wide / 6.0 - 0.01, 4.1, 0.06 + 0.03 * float(board % 2)), Vector3(x - wide * 0.5 + wide * (float(board) + 0.5) / 6.0, 2.15, 0.22), _varied(GREEN.lerp(RUST, 0.55 * SimMath.hash2(board + int(side) * 9, 51)), board, 0.14))
		for brace: float in [0.5, 2.1, 3.8]:
			kit.box(Vector3(wide, 0.16, 0.05), Vector3(x, brace, 0.29), GREEN.darkened(0.15))
		for hanger: float in [-0.35, 0.35]:
			kit.box(Vector3(0.09, 0.4, 0.05), Vector3(x + hanger * wide, 4.3, 0.3), PLATE_DARK)
			_wheel(kit, Vector3(x + hanger * wide, 4.5, 0.27), 0.1, 0.06, STEEL)
	on.mount(kit.build(), middle)
	# One word, on the way out.
	on.mount(signboard("END OF BLOCK", {"height": 0.27, "pad": 0.34, "board": INK, "ink": ENAMEL.darkened(0.25), "glow": 0.5}), middle, 4.95, 0.12)


func _arc_lamp() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.03, 0.75, 0.03), Vector3(0.0, 0.62, 0.0), PLATE_WORN)
	kit.cylinder(0.24, 0.24, 0.34, 12, Vector3(0.0, 0.22, 0.0), GREEN)
	kit.cylinder(0.26, 0.9, 0.13, 16, Vector3(0.0, 0.05, 0.0), ENAMEL)
	kit.blob(0.15, Vector3(0.0, -0.08, 0.0), Garage.glow(ARC, 1.0), Vector3.ONE, 0.0, 1, 1)
	for bar in 3:
		var around := TAU * float(bar) / 3.0
		_rod(kit, Vector3(sin(around) * 0.2, 0.0, cos(around) * 0.2), Vector3(0.0, -0.28, 0.0), 0.016, PLATE_DARK)
	return kit.build()


# --- Outside -------------------------------------------------------------------

func _light_the_line() -> void:
	environment.fog_light_color = Color(0.075, 0.012, 0.018)
	environment.fog_depth_begin = 34.0
	environment.fog_depth_end = 260.0
	var sky := environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("horizon", Color(0.115, 0.018, 0.024))
	sky.set_shader_parameter("zenith", Color(0.02, 0.008, 0.022))
	sun.light_color = RAIL_WHITE
	sun.light_energy = 1.6
	# Cooler ground than the road's: the glare drowns the cracks here.
	ground.set_shader_parameter("daylight", Vector3(0.5, 0.42, 0.46))


static func _shed_road_x(z: float) -> float:
	var over := clampf((z - POINTS_FROM) / (POINTS_TO - POINTS_FROM), 0.0, 1.0)
	return MAIN_X * over * over * (3.0 - 2.0 * over)


# Two white-hot rails, dead straight, on sleepers of long bones; and the shed
# road running out cold to join them.
func _main_line() -> void:
	var bed := ModelKit.new()
	for i in 80:
		var z := -36.0 + 3.0 * float(i)
		var wide := 4.4
		bed.box(Vector3(wide + 0.5 * SimMath.hash2(i, 61), 0.1, 3.02), Vector3(MAIN_X, -0.03, z), _varied(BALLAST, i, 0.2))
		if z > FRONT and z < POINTS_TO:
			bed.box(Vector3(3.9, 0.1, 3.02), Vector3(_shed_road_x(z), -0.035, z), _varied(BALLAST, i + 90, 0.2))
	# The apron before the doors.
	bed.box(Vector3(13.5, 0.1, 5.6), Vector3(1.6, -0.03, FRONT + 3.0), BALLAST.lightened(0.05))
	for i in 150:
		var z := -30.0 + 0.95 * float(i)
		var pick := i * 3
		# Lit from above by the rails that lie on them.
		var lit := Garage.glow(SLEEPER_BONE.lerp(RAIL_WHITE, 0.15), 0.11)
		_long_bone(bed, Vector3(MAIN_X + 0.1 * (SimMath.hash2(pick, 62) - 0.5), 0.045, z), 1.36, lit, 0.1 * (SimMath.hash2(pick, 63) - 0.5))
		if z > FRONT + 0.6 and z < POINTS_TO - 7.0:
			_long_bone(bed, Vector3(_shed_road_x(z), 0.025, z), 1.3, SLEEPER_BONE.darkened(0.45), 0.08 * (SimMath.hash2(pick, 64) - 0.5))
	put_outside(bed.build(), Vector3.ZERO)

	var rails := ModelKit.new()
	for side: float in [-TRACK_AT, TRACK_AT]:
		rails.box(Vector3(0.1, 0.12, 250.0), Vector3(MAIN_X + side, 0.12, 88.0), Garage.glow(RAIL_WHITE, 1.0))
		rails.box(Vector3(0.36, 0.02, 250.0), Vector3(MAIN_X + side, 0.055, 88.0), Garage.glow(Color(0.7, 0.42, 0.36), 0.16))
		# The cold road, to its points; the last of it has begun to take the heat.
		var z := FRONT
		while z < POINTS_TO:
			var next := z + 2.0
			var from := Vector3(_shed_road_x(z) + side, 0.08, z)
			var to := Vector3(_shed_road_x(next) + side, 0.08, next)
			var hot := clampf((z - POINTS_FROM - 8.0) / 12.0, 0.0, 1.0)
			_rod(rails, from, to, 0.085, Color("#23272d") if hot <= 0.0 else Garage.glow(Color("#23272d").lerp(RAIL_WHITE, hot), 0.9 * hot))
			z = next
	put_outside(rails.build(), Vector3.ZERO)

	# Rodding out to the points.
	var rods := ModelKit.new()
	for line in 3:
		rods.box(Vector3(0.05, 0.05, POINTS_FROM - FRONT), Vector3(-2.3 - 0.13 * float(line), 0.09, (POINTS_FROM + FRONT) * 0.5), STEEL_OILED.darkened(0.2))
	put_outside(rods.build(), Vector3.ZERO)


static func _long_bone(kit: ModelKit, middle: Vector3, half: float, color: Color, yaw: float) -> void:
	kit.box(Vector3(half * 1.8, 0.07, 0.15), middle, color, Vector3(0.0, yaw, 0.0))
	for side: float in [-1.0, 1.0]:
		var end := Vector3(cos(yaw) * half * side * 0.95, 0.0, -sin(yaw) * half * side * 0.95)
		kit.box(Vector3(0.22, 0.1, 0.27), middle + end, color, Vector3(0.0, yaw, 0.0))


# The tall signal at danger, the cabin's outer legs over the line, and the
# little disc for the shed road.
func _signals() -> void:
	var kit := ModelKit.new()
	var post := Vector3(4.35, 0.0, 19.5)
	for side: float in [-0.16, 0.16]:
		for deep: float in [-0.16, 0.16]:
			kit.box(Vector3(0.07, 8.0, 0.07), post + Vector3(side, 4.0, deep), PLATE_WORN)
	for lace in 16:
		var y := 0.25 + 0.48 * float(lace)
		var way := 1.0 if lace % 2 == 0 else -1.0
		_rod(kit, post + Vector3(-0.16 * way, y, -0.17), post + Vector3(0.16 * way, y + 0.46, -0.17), 0.035, PLATE_WORN)
	kit.cylinder(0.05, 0.4, 0.6, 6, post + Vector3(0.0, 8.3, 0.0), SIGNAL_RED.darkened(0.2))
	# The arm level, and no wire on it: it has been bolted there.
	kit.box(Vector3(1.9, 0.36, 0.06), post + Vector3(-1.1, 7.2, -0.26), Garage.glow(SIGNAL_RED, 0.25))
	kit.box(Vector3(0.24, 0.365, 0.065), post + Vector3(-1.65, 7.2, -0.262), Garage.glow(ENAMEL, 0.1))
	kit.box(Vector3(0.4, 0.6, 0.1), post + Vector3(0.25, 7.1, -0.24), INK)
	kit.cylinder(0.34, 0.34, 0.1, 12, post + Vector3(0.25, 7.22, -0.3), Garage.glow(LAMP_RED, 1.0), Vector3(HALF_PI, 0.0, 0.0))
	for rung in 18:
		kit.box(Vector3(0.36, 0.03, 0.03), post + Vector3(0.0, 0.5 + 0.38 * float(rung), 0.3), PLATE_WORN)
	# The gantry: the cabin's other pair of legs, on the far side of the line.
	for x: float in [RIGHT + 0.35, MAIN_X + 2.7]:
		kit.box(Vector3(0.34, 6.2, 0.34), Vector3(x, 3.1, FRONT + 4.6), GREEN.darkened(0.2))
		for lace in 8:
			_rod(kit, Vector3(x - 0.18, 0.4 + 0.7 * float(lace), FRONT + 4.4), Vector3(x + 0.18, 1.0 + 0.7 * float(lace), FRONT + 4.4), 0.05, GREEN)
	kit.box(Vector3(5.4, 0.5, 0.3), Vector3(MAIN_X + 0.05, 6.1, FRONT + 4.6), GREEN.darkened(0.2))
	# Coal, and a dead lamp hut.
	for lump in 26:
		var out := SimMath.hash2(lump, 66)
		var around := TAU * SimMath.hash2(lump, 67)
		kit.blob(0.32, Vector3(-6.4 + sin(around) * 1.9 * out, 0.2 + 0.7 * (1.0 - out), 13.5 + cos(around) * 1.6 * out), _varied(Color(0.05, 0.045, 0.055), lump, 0.3), Vector3.ONE, 0.3, lump, 0)
	# Its shadows would stripe the car.
	put_outside(kit.build(), Vector3.ZERO).set("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var stand := Vector3(-3.7, 0.0, 11.0)
	put_outside(ModelKit.new().box(Vector3(0.5, 0.12, 0.4), Vector3(0.0, 0.06, 0.0), PLATE_DARK).box(Vector3(0.12, 0.7, 0.12), Vector3(0.0, 0.45, 0.0), PLATE_WORN).build(), stand)
	var disc := ModelKit.new()
	_wheel(disc, Vector3.ZERO, 0.33, 0.05, Garage.glow(ENAMEL, 0.14))
	disc.box(Vector3(0.62, 0.13, 0.07), Vector3(0.0, 0.0, -0.005), Garage.glow(SIGNAL_RED, 0.4))
	_shed_signal = put_outside(disc.build(), stand + Vector3(0.0, 0.95, -0.08))


# The red dark east: horned stacks, the Hearse Train crossing on the loop, and
# across the way one small gold light, which he does not look at.
func _far_off() -> void:
	var standing := [
		["spire", 24.0, 74.0, 1.0], ["spire", -34.0, 96.0, 1.3], ["rockB", -21.0, 42.0, 1.7], ["cactus", 16.0, 30.0, 1.4],
		["rockA", 13.0, 92.0, 1.8], ["deadTree", 15.5, 50.0, 1.3], ["wreck", -11.0, 22.0, 1.0], ["spire", 52.0, 130.0, 1.6],
		["cactus", -9.0, 62.0, 1.5], ["rockB", 44.0, 22.0, 1.8], ["spire", 74.0, -46.0, 1.1], ["rockA", 62.0, -8.0, 1.3],
	]
	for i in standing.size():
		scenery(standing[i][0], Vector3(standing[i][1], -0.1, standing[i][2]), 73.0 * float(i), standing[i][3])

	var train := ModelKit.new()
	var black := Color(0.02, 0.01, 0.014)
	train.box(Vector3(9.0, 3.6, 2.6), Vector3(26.0, 2.3, 0.0), black)
	train.cylinder(0.9, 1.3, 2.0, 7, Vector3(28.6, 4.9, 0.0), black)
	train.box(Vector3(0.5, 0.8, 0.8), Vector3(30.7, 3.0, -0.6), Garage.glow(RAIL_WHITE, 1.0))
	for wagon in 5:
		var x := 15.5 - 10.4 * float(wagon)
		train.box(Vector3(9.4, 3.2 + 0.7 * float(wagon % 2), 2.6), Vector3(x, 2.1 + 0.35 * float(wagon % 2), 0.0), black)
		for pane in 6:
			if wagon == 2 and pane != 1:
				continue
			train.box(Vector3(0.8, 0.75, 0.1), Vector3(x - 3.6 + 1.44 * float(pane), 2.9, -1.35), Garage.glow(Color(0.95, 0.86, 0.72), 0.7))
	train.box(Vector3(62.0, 0.16, 0.4), Vector3(0.0, 0.3, -0.6), Garage.glow(RAIL_WHITE, 0.8))
	_hearse = put_outside(train.build(), Vector3(0.0, 0.0, 150.0))

	var hall := ModelKit.new()
	for rib in 6:
		for side: float in [-1.0, 1.0]:
			var x := -5.0 + 2.0 * float(rib)
			hall.tube([Vector3(x, 0.0, side * 3.4), Vector3(x, 3.2, side * 3.8), Vector3(x, 6.4, side * 2.2), Vector3(x, 7.4, 0.0)], [Vector2(0.4, 0.3), Vector2(0.4, 0.3), Vector2(0.35, 0.25), Vector2(0.3, 0.2)], Vector3.RIGHT, Color(0.1, 0.07, 0.06), 5)
	for lit in 9:
		hall.box(Vector3.ONE * 0.24, Vector3(-4.6 + 9.2 * SimMath.hash2(lit, 71), 1.6 + 3.6 * SimMath.hash2(lit, 72), -3.0 + 2.0 * SimMath.hash2(lit, 73)), Garage.glow(Color(1.0, 0.55, 0.16), 0.9))
	hall.box(Vector3.ONE * 0.6, Vector3(6.6, 2.4, -3.0), Garage.glow(Color(1.0, 0.68, 0.3), 1.0))
	put_outside(hall.build(), Vector3(-23.0, 0.0, 128.0), 12.0)
	GarageAir.shaft(self, Vector3(-4.0, 0.0, 236.0), Vector3(60.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3.UP, {"color": Color(1.0, 0.1, 0.06), "strength": 0.035, "fade": 0.0, "reach": 34.0})
