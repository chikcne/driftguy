extends Garage

# The Carbarn: the inspection road of a tram depot on the ring road, where the
# Tramway enters the city, kept by "Notch". See design/biomes/urban.md,
# section 7.2.
#
# Three roads under a saw-tooth roof on two rows of riveted columns. The car
# stands on the middle road, straddling the maintenance pit, with a lamp on a
# cable under it: the only pit in the fifteen garages. On the north road (the
# car's left) is the dead tram he lives in, its windows amber and its cab
# toward the door. On the south road a tower wagon has its platform swung out
# over the car, with a chain block hanging off it. Over the west door is the
# board: the whole Tramway as one white line, every lamp on it red. The east
# door is a sliding steel leaf, half open, with the track running out under it.

const STEEL := Color("#565d63") # the plate of the walls
const STEEL_DARK := Color("#33383d")
const GREASE := Color("#25282b")
const COLUMN_GREEN := Color("#4c6a58") # painted long ago
const RUST := Color("#7d4a33")
const RAIL_BRIGHT := Color("#a9b1b8")
const RAIL_DULL := Color("#5b5550")
const SETT := Color("#2b2b30") # oil-black
const PIT_TILE := Color("#c9c7ba")
const TRAM_GREEN := Color("#1f4a37")
const TRAM_CREAM := Color("#e6dbb8")
const TRAM_ROOF := Color("#3b4340")
const AMBER := Color(1.0, 0.6, 0.24)
const WINDOW := Color(0.96, 0.52, 0.2) # the tram's lit windows
const BRASS := Color("#d8ab3e")
const BOARD_BLACK := Color("#141416")
const BOARD_WHITE := Color("#ecebe4")
const LAMP_RED := Color(1.0, 0.13, 0.08)
const SOOT_GLASS := Color(0.66, 0.72, 0.76)
const WAGON_RED := Color("#7b3327")
const WOOD := Color("#7a5a40")
const COLD := Color(0.76, 0.86, 1.0)
const STREET_CONCRETE := Color(0.62, 0.61, 0.6)
const TOOTH := 4.2 # one tooth of the roof, and one road
const HALF_WIDTH := TOOTH * 1.5
const DEPTH := 17.0
const EAVE := 5.0
const RIDGE := 6.5
const WALL_DEPTH := 0.3
const PLATE := Vector2(1.4, 1.25)
const GLAZING := Vector2(2.55, 4.3) # the band of windows in the side walls
const BAY := 4.25 # from one column to the next
const RAIL_TOP := 0.02
const RAIL_X := 0.88
const PIT_HALF := 0.5
const PIT_END := 4.6
const PIT_DEPTH := 1.45
const FRONT_DOOR := Vector3(-1.8, 3.2, 4.3) # from, to (in X) and height
const BACK_DOOR := Vector3(-1.6, 1.6, 3.1)
const TRAM := Vector2(-TOOTH, -0.7)
const WAGON := Vector2(TOOTH, 1.2)
const JIB_TIP := Vector3(0.0, 3.72, 1.2)
const HOOK_UP := 1.15 # how far the chain block hangs below the jib
const HOOK_DOWN := 1.95
const SUN_YAW := 55.0
const SUN_ELEVATION := 56.0
const RING_ROAD_FAR := 46.5
const CITY := 52.0 # where the first block's street walls begin
const HALF_PI := PI * 0.5
# Sheets gone from the roof: [tooth, which sheet down the slope, z].
const HOLES: Array[Array] = [[2, 1, 2.8], [2, 2, -1.0], [2, 0, 6.5], [1, 2, 6.0], [1, 1, -3.0], [0, 2, -6.0], [0, 3, 1.5], [2, 3, -5.5]]

var _hook: Node3D
var _chain: Node3D
var _hook_tween: Tween
var _crossing_lamps: Array[Node3D] = []
var _blink := 0.0


func _build() -> void:
	camera_home = {"yaw_deg": 28.0, "tilt_deg": 9.0, "distance": 9.6}
	camera_limits = {"min_distance": 6.0, "max_distance": 11.0, "min_tilt_deg": 3.0, "max_tilt_deg": 50.0}

	# Late morning: the sun is high in the south-east, on the slopes of the
	# roof, and comes down through the holes in them.
	outside("", {"sun_yaw_deg": SUN_YAW, "sun_elevation_deg": SUN_ELEVATION})
	# The Tramway's avenue is 44 m wide, and so is the ring road it crosses.
	ground.set_shader_parameter("road_half_width_metres", 17.0)
	ground.set_shader_parameter("verge_metres", 5.0)
	ground.set_shader_parameter("block_metres", Vector2(400.0, 400.0))
	ground.set_shader_parameter("grid_origin_metres", Vector2(0.0, RING_ROAD_FAR - 17.0))
	dig(Rect2(-PIT_HALF - 0.08, -PIT_END - 0.08, PIT_HALF * 2.0 + 0.16, PIT_END * 2.0 + 0.16))
	ambience(Color(0.2, 0.23, 0.27))

	var half_depth := DEPTH * 0.5
	var front_door := {"from": FRONT_DOOR.x + HALF_WIDTH, "to": FRONT_DOOR.y + HALF_WIDTH, "top": FRONT_DOOR.z}
	var back_door := {"from": HALF_WIDTH - BACK_DOOR.y, "to": HALF_WIDTH - BACK_DOOR.x, "top": BACK_DOOR.z}
	walls["front"] = wall_from(_front(front_door), Vector2(-HALF_WIDTH, half_depth), Vector2(HALF_WIDTH, half_depth), EAVE)
	walls["right"] = wall_from(_steel_wall(DEPTH, 2, {}, true, 0).build(), Vector2(HALF_WIDTH, half_depth), Vector2(HALF_WIDTH, -half_depth), EAVE)
	walls["back"] = wall_from(_back(back_door), Vector2(HALF_WIDTH, -half_depth), Vector2(-HALF_WIDTH, -half_depth), EAVE)
	walls["left"] = wall_from(_steel_wall(DEPTH, 4, {}, true, 0).build(), Vector2(-HALF_WIDTH, -half_depth), Vector2(-HALF_WIDTH, half_depth), EAVE)
	_glaze(walls["right"], 2)
	_glaze(walls["left"], 4)
	roof = piece(_saw_tooth(), Vector3(0.0, EAVE, 0.0), Vector3.DOWN)
	var panes := put(_roof_glass(), Vector3.ZERO) as MeshInstance3D
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof.adopt(panes)
	roof.sheer(panes, 0.4)

	put(_setts(), Vector3.ZERO)
	put(_pit(), Vector3.ZERO)
	park_at(Vector3(0.0, RAIL_TOP, 0.0))
	car_entry = Vector3(0.0, RAIL_TOP, -(half_depth + 11.0))
	car_exit = Vector3(0.0, RAIL_TOP, half_depth + 13.0)

	_columns()
	_tram()
	_tower_wagon()
	_board(walls["back"])
	_stores()

	# The light that comes down through the roof, and the dust in it.
	for hole: Array in HOLES:
		var at := _sheet_middle(hole[0], hole[1], hole[2])
		GarageAir.shaft(self, at, Vector3(0.5, -0.18, 0.0), Vector3(0.0, 0.0, 0.47), Vector3.ZERO, {"color": COLD, "strength": 0.03, "fade": 0.35, "dust": 10})
	GarageAir.dust(self, Vector3(0.0, 2.6, 0.0), Vector3(9.0, 4.0, 13.0), 60, {"color": COLD})

	# The lamp in the pit, the tram's windows, the board's red and the cold
	# of the north lights.
	lamp(Vector3(0.0, -0.55, 0.4), Color(1.0, 0.8, 0.52), 2.6, 4.6)
	lamp(Vector3(TRAM.x + 0.3, 2.1, TRAM.y - 0.8), AMBER, 1.5, 5.5)
	lamp(Vector3(TRAM.x + 0.3, 2.0, TRAM.y + 3.6), AMBER, 0.9, 4.0)
	lamp(Vector3(0.0, 3.9, -half_depth + 1.1), LAMP_RED, 1.5, 7.5)
	var north_light := lamp(Vector3(-0.8, 5.6, 0.8), COLD, 1.5, 13.0)
	north_light.omni_attenuation = 0.9
	lamp(Vector3(0.0, 1.3, half_depth - 2.0), COLD, 0.6, 7.0)

	_tramway_east()
	_line_west()


func _process(delta: float) -> void:
	super(delta)
	if _crossing_lamps.is_empty():
		return
	# Left, right, left.
	_blink = fmod(_blink + delta, 1.3)
	for i in _crossing_lamps.size():
		_crossing_lamps[i].visible = (_blink < 0.65) == (i % 2 == 0)


# The chain block comes down for the weapons and goes back up.
func stage_changed(stage: String) -> void:
	if _hook == null or (stage != "paying" and stage != "shopping"):
		return
	if _hook_tween != null:
		_hook_tween.kill()
	_hook_tween = create_tween()
	_hook_tween.tween_method(_hang, _chain.scale.y, HOOK_DOWN if stage == "paying" else HOOK_UP, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# Lets the chain out to `drop` metres below the jib.
func _hang(drop: float) -> void:
	_chain.scale.y = drop
	_hook.position.y = JIB_TIP.y - drop


# --- The building -------------------------------------------------------

# A box from `from` to `to`, for a rod, a rail or a wire at any angle.
static func _rod(kit: ModelKit, from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var way := to - from
	var length := way.length()
	kit.box(Vector3(thickness, thickness, length), (from + to) * 0.5, color, Vector3(-asin(way.y / length), atan2(way.x, way.z), 0.0))


# How high the saw-tooth roof is at `x`: each tooth stands up on its north
# side, where its glass is, and slopes down to the south.
static func _roof_line(x: float) -> float:
	var into := fposmod(x + HALF_WIDTH, TOOTH)
	return lerpf(RIDGE, EAVE, into / TOOTH)


# The middle of one sheet of the roof: `sheet` counts down the slope from the
# ridge of `tooth`, four to a slope.
static func _sheet_middle(tooth: int, sheet: int, z: float) -> Vector3:
	var x := -HALF_WIDTH + TOOTH * float(tooth) + TOOTH * (float(sheet) + 0.5) / 4.0
	return Vector3(x, _roof_line(x), z)


# A wall of riveted steel plate in wall space (Garage.wall_from): greasy at
# the foot, rust under the seams. `door` is {"from", "to", "top"} or empty.
# `glazed` leaves a band open for windows; `gable` is 1 or -1 for a wall that
# runs up to the saw-tooth roof, by which way its length runs against X.
func _steel_wall(length: float, wall_seed: int, door: Dictionary, glazed: bool, gable: int) -> ModelKit:
	var kit := ModelKit.new()
	var plates := int(round(length / PLATE.x))
	var plate := length / float(plates)
	var courses: Array[Vector2] = []
	if glazed:
		courses = [Vector2(0.0, PLATE.y), Vector2(PLATE.y, GLAZING.x), Vector2(GLAZING.y, EAVE)]
	else:
		for course in 4:
			courses.append(Vector2(PLATE.y * float(course), PLATE.y * float(course + 1)))
	var door_from: float = door.get("from", -1.0)
	var door_to: float = door.get("to", -1.0)
	var door_top: float = door.get("top", 0.0)
	for course in courses.size():
		var foot := courses[course].x
		var top := courses[course].y
		for i in plates:
			var low := plate * float(i)
			var high := low + plate
			var pick := wall_seed * 977 + course * 61 + i * 13
			var tone := STEEL.darkened(0.3 * SimMath.hash2(pick, 1))
			if course == 0:
				tone = tone.lerp(GREASE, 0.55)
			if SimMath.hash2(pick, 2) < 0.12:
				tone = tone.lerp(RUST, 0.45)
			var relief := 0.02 * float((i + course) % 2)
			# A plate that the door cuts is built as what is left of it.
			var spans: Array[Vector4] = [Vector4(low, high, foot, top)]
			if door_to > door_from and foot < door_top and low < door_to and high > door_from:
				spans.clear()
				if low < door_from:
					spans.append(Vector4(low, door_from, foot, top))
				if high > door_to:
					spans.append(Vector4(door_to, high, foot, top))
				if top > door_top:
					spans.append(Vector4(maxf(low, door_from), minf(high, door_to), door_top, top))
			for span in spans:
				if span.y - span.x < 0.02 or span.w - span.z < 0.02:
					continue
				kit.box(Vector3(span.y - span.x - 0.012, span.w - span.z - 0.012, WALL_DEPTH + relief), Vector3((span.x + span.y) * 0.5, (span.z + span.w) * 0.5, (WALL_DEPTH - relief) * 0.5), tone)
			# The seam down its edge, and a streak of rust under a rivet.
			if low > 0.1 and not (low > door_from - 0.05 and low < door_to + 0.05 and foot < door_top):
				kit.box(Vector3(0.1, top - foot, 0.03), Vector3(low, (foot + top) * 0.5, -0.03), STEEL_DARK.lightened(0.05))
			if SimMath.hash2(pick, 3) < 0.3 and course > 0 and not (low < door_to and high > door_from):
				kit.box(Vector3(0.07, 0.3 + 0.5 * SimMath.hash2(pick, 4), 0.012), Vector3(low + plate * SimMath.hash2(pick, 5), top - 0.35, -0.028), RUST.darkened(0.15))
		# Rivets along the top of each course.
		var rivets := int(length / 0.36)
		for rivet in rivets:
			var x := length * (float(rivet) + 0.5) / float(rivets)
			if x > door_from - 0.1 and x < door_to + 0.1 and top <= door_top + 0.05:
				continue
			kit.box(Vector3(0.05, 0.05, 0.03), Vector3(x, top - 0.09, -0.035), STEEL.lightened(0.12))
	# The angle the wall stands on, and the plate at the eaves.
	kit.box(Vector3(length, 0.14, 0.1), Vector3(length * 0.5, EAVE - 0.07, -0.06), STEEL_DARK)
	if gable != 0:
		var strips := 36
		for i in strips:
			var x := length * (float(i) + 0.5) / float(strips)
			var top := _roof_line((x - length * 0.5) * float(gable))
			kit.box(Vector3(length / float(strips) + 0.005, top - EAVE, WALL_DEPTH), Vector3(x, (top + EAVE) * 0.5, WALL_DEPTH * 0.5), STEEL.darkened(0.25 + 0.12 * float(i % 2)))
	return kit


# The band of windows in a side wall: steel bars, and a pane in most of them.
# The panes are a mesh of their own, so they can be seen through.
func _glaze(wall_node: GarageWall, wall_seed: int) -> void:
	var bars := ModelKit.new()
	var glass := ModelKit.new()
	var columns := 24
	var rows := 3
	var pane := Vector2(DEPTH / float(columns), (GLAZING.y - GLAZING.x) / float(rows))
	for column in columns + 1:
		bars.box(Vector3(0.06, GLAZING.y - GLAZING.x, 0.1), Vector3(-DEPTH * 0.5 + pane.x * float(column), 0.0, 0.15), STEEL_DARK)
	for row in rows + 1:
		bars.box(Vector3(DEPTH, 0.07, 0.12), Vector3(0.0, -(GLAZING.y - GLAZING.x) * 0.5 + pane.y * float(row), 0.15), STEEL_DARK)
	for column in columns:
		for row in rows:
			var pick := wall_seed * 331 + column * 7 + row * 3
			if SimMath.hash2(pick, 11) < 0.42:
				continue # this one has gone
			var soot := 0.45 * SimMath.hash2(pick, 12)
			glass.box(Vector3(pane.x - 0.06, pane.y - 0.07, 0.02), Vector3(-DEPTH * 0.5 + pane.x * (float(column) + 0.5), -(GLAZING.y - GLAZING.x) * 0.5 + pane.y * (float(row) + 0.5), 0.15), Garage.glow(SOOT_GLASS.darkened(soot), 0.45))
	var middle := (GLAZING.x + GLAZING.y) * 0.5
	wall_node.mount(bars.build(), DEPTH * 0.5, middle, 0.0)
	var panes := wall_node.mount(glass.build(), DEPTH * 0.5, middle, 0.0) as MeshInstance3D
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall_node.sheer(panes, 0.45)


# The east wall: the tall sliding door, half open, on its rail.
func _front(door: Dictionary) -> ArrayMesh:
	var kit := _steel_wall(HALF_WIDTH * 2.0, 1, door, false, 1)
	var from: float = door["from"]
	var to: float = door["to"]
	var top: float = door["top"]
	# The frame.
	for x: float in [from - 0.09, to + 0.09]:
		kit.box(Vector3(0.18, top + 0.1, WALL_DEPTH + 0.1), Vector3(x, top * 0.5 + 0.05, WALL_DEPTH * 0.5 - 0.02), STEEL_DARK)
	kit.box(Vector3(to - from + 0.4, 0.22, WALL_DEPTH + 0.12), Vector3((from + to) * 0.5, top + 0.11, WALL_DEPTH * 0.5 - 0.03), STEEL_DARK)
	# The leaf, slid half across, and the rail it hangs from.
	var leaf_from := HALF_WIDTH + 1.35
	_leaf(kit, leaf_from, 2.95, top + 0.08, 7)
	kit.box(Vector3(6.9, 0.12, 0.12), Vector3(from + 3.35, top + 0.3, -0.16), STEEL_DARK.lightened(0.1))
	for bracket in 5:
		kit.box(Vector3(0.1, 0.2, 0.2), Vector3(from - 0.05 + 1.7 * float(bracket), top + 0.36, -0.08), STEEL_DARK)
	return kit.build()


# The west wall: the door the car comes in by, its leaf run right back.
func _back(door: Dictionary) -> ArrayMesh:
	var kit := _steel_wall(HALF_WIDTH * 2.0, 3, door, false, -1)
	var from: float = door["from"]
	var to: float = door["to"]
	var top: float = door["top"]
	for x: float in [from - 0.09, to + 0.09]:
		kit.box(Vector3(0.18, top + 0.1, WALL_DEPTH + 0.1), Vector3(x, top * 0.5 + 0.05, WALL_DEPTH * 0.5 - 0.02), STEEL_DARK)
	kit.box(Vector3(to - from + 0.4, 0.2, WALL_DEPTH + 0.12), Vector3((from + to) * 0.5, top + 0.1, WALL_DEPTH * 0.5 - 0.03), STEEL_DARK)
	_leaf(kit, from - 3.3, 3.2, top, 9)
	kit.box(Vector3(6.8, 0.1, 0.1), Vector3(from - 0.1, top + 0.12, -0.16), STEEL_DARK.lightened(0.1))
	return kit.build()


# One sliding leaf of riveted plate, cross-braced, added to a wall's `kit`
# standing proud of its inner face.
func _leaf(kit: ModelKit, from: float, width: float, height: float, pick: int) -> void:
	var z := -0.1
	for column in 2:
		for row in 3:
			var tone := STEEL.lerp(COLUMN_GREEN, 0.5).darkened(0.12 + 0.2 * SimMath.hash2(pick * 11 + column * 3 + row, 21))
			kit.box(Vector3(width * 0.5 - 0.01, height / 3.0 - 0.01, 0.05), Vector3(from + width * (0.25 + 0.5 * float(column)), height * (float(row) + 0.5) / 3.0, z), tone)
	for x: float in [from + 0.06, from + width * 0.5, from + width - 0.06]:
		kit.box(Vector3(0.12, height, 0.04), Vector3(x, height * 0.5, z - 0.04), STEEL_DARK)
	for y: float in [0.08, height / 3.0, height * 2.0 / 3.0, height - 0.08]:
		kit.box(Vector3(width, 0.12, 0.04), Vector3(from + width * 0.5, y, z - 0.04), STEEL_DARK)
		for rivet in 9:
			kit.box(Vector3(0.045, 0.045, 0.02), Vector3(from + width * (float(rivet) + 0.5) / 9.0, y, z - 0.07), STEEL.lightened(0.15))
	_rod(kit, Vector3(from + 0.1, 0.1, z - 0.04), Vector3(from + width - 0.1, height / 3.0, z - 0.04), 0.07, STEEL_DARK)
	_rod(kit, Vector3(from + 0.1, height / 3.0, z - 0.04), Vector3(from + width - 0.1, 0.1, z - 0.04), 0.07, STEEL_DARK)
	kit.box(Vector3(0.06, 0.5, 0.08), Vector3(from + 0.22, 1.3, z - 0.09), RAIL_BRIGHT.darkened(0.2)) # the pull
	for wheel: float in [0.4, width - 0.4]:
		kit.cylinder(0.26, 0.26, 0.07, 8, Vector3(from + wheel, height + 0.16, z - 0.03), STEEL_DARK.lightened(0.15), Vector3(HALF_PI, 0.0, 0.0))


# The saw-tooth roof in garage space: three slopes of iron sheet with holes in
# them, the frames of the north lights, and a lattice truss on each line of
# columns. One piece: it goes when the camera rises to the eaves.
func _saw_tooth() -> ArrayMesh:
	var kit := ModelKit.new()
	var slope := atan2(RIDGE - EAVE, TOOTH)
	var sheet := TOOTH / 4.0 / cos(slope)
	var runs := int(DEPTH + 1.0)
	for tooth in 3:
		var valley := -HALF_WIDTH + TOOTH * float(tooth)
		for down in 4:
			for run in runs:
				var z := -DEPTH * 0.5 - 0.5 + (DEPTH + 1.0) * (float(run) + 0.5) / float(runs)
				var gone := false
				for hole: Array in HOLES:
					if int(hole[0]) == tooth and int(hole[1]) == down and absf(float(hole[2]) - z) < 0.5:
						gone = true
				if gone:
					continue
				var at := _sheet_middle(tooth, down, z)
				var tone := STEEL_DARK.darkened(0.25 * SimMath.hash2(tooth * 71 + down * 19 + run, 31))
				if SimMath.hash2(tooth * 5 + down * 3 + run * 11, 32) < 0.14:
					tone = tone.lerp(RUST, 0.5)
				kit.box(Vector3(sheet + 0.02, 0.05, (DEPTH + 1.0) / float(runs) + 0.01), at + Vector3(0.0, 0.03, 0.0), tone, Vector3(0.0, 0.0, -slope))
		# The ridge, the gutter in the valley, and the frame of the north light.
		kit.box(Vector3(0.14, 0.14, DEPTH), Vector3(valley + 0.03, RIDGE - 0.04, 0.0), STEEL_DARK)
		kit.box(Vector3(0.36, 0.2, DEPTH), Vector3(valley, EAVE - 0.02, 0.0), COLUMN_GREEN.darkened(0.3))
		for bar in 21:
			kit.box(Vector3(0.06, RIDGE - EAVE, 0.06), Vector3(valley, (RIDGE + EAVE) * 0.5, -DEPTH * 0.5 + DEPTH * float(bar) / 20.0), STEEL_DARK)
		kit.box(Vector3(0.06, 0.06, DEPTH), Vector3(valley, (RIDGE + EAVE) * 0.5, 0.0), STEEL_DARK)
		# Purlins under the sheets.
		for down in 3:
			var x := valley + TOOTH * float(down + 1) / 4.0
			kit.box(Vector3(0.09, 0.12, DEPTH), Vector3(x, _roof_line(x) - 0.08, 0.0), COLUMN_GREEN.darkened(0.25))
		# The lattice trusses.
		for line in 5:
			var z := -DEPTH * 0.5 + BAY * float(line)
			z = clampf(z, -DEPTH * 0.5 + 0.2, DEPTH * 0.5 - 0.2)
			var steel := COLUMN_GREEN.darkened(0.12)
			_rod(kit, Vector3(valley, EAVE - 0.28, z), Vector3(valley + TOOTH, EAVE - 0.28, z), 0.1, steel)
			_rod(kit, Vector3(valley + 0.08, RIDGE - 0.2, z), Vector3(valley + TOOTH, EAVE - 0.16, z), 0.1, steel)
			for panel in 4:
				var x := valley + 0.08 + (TOOTH - 0.2) * float(panel) / 4.0
				var next := valley + 0.08 + (TOOTH - 0.2) * float(panel + 1) / 4.0
				_rod(kit, Vector3(x, EAVE - 0.28, z), Vector3(x, _roof_line(x) - 0.2, z), 0.07, steel)
				_rod(kit, Vector3(x, _roof_line(x) - 0.2, z), Vector3(next, EAVE - 0.28, z), 0.06, steel.darkened(0.1))
	return kit.build()


# What is left of the glass in the north lights, grey with soot.
func _roof_glass() -> ArrayMesh:
	var kit := ModelKit.new()
	var pane := DEPTH / 20.0
	for tooth in 3:
		var x := -HALF_WIDTH + TOOTH * float(tooth)
		for i in 20:
			for row in 2:
				var pick := tooth * 211 + i * 7 + row
				if SimMath.hash2(pick, 41) < 0.5:
					continue # half of it has gone
				kit.box(Vector3(0.02, (RIDGE - EAVE) * 0.5 - 0.07, pane - 0.07), Vector3(x, EAVE + (RIDGE - EAVE) * (0.25 + 0.5 * float(row)), -DEPTH * 0.5 + pane * (float(i) + 0.5)), Garage.glow(SOOT_GLASS.darkened(0.4 * SimMath.hash2(pick, 42)), 0.5))
	return kit.build()


# The floor: oil-black setts, and the rails of the three roads let into them.
func _setts() -> ArrayMesh:
	var kit := ModelKit.new()
	var sett := Vector2(0.56, 0.28)
	var half_x := HALF_WIDTH + 0.3
	var rows := int(ceil((DEPTH + 0.6) / sett.y))
	var edge := PIT_HALF + 0.12
	for row in rows:
		var z := -DEPTH * 0.5 - 0.3 + sett.y * (float(row) + 0.5)
		var zones: Array[Vector2] = [Vector2(-half_x, half_x)]
		if absf(z) < PIT_END + 0.12 + sett.y * 0.5:
			zones = [Vector2(-half_x, -edge), Vector2(edge, half_x)]
		for zone in zones:
			var x := zone.x - (sett.x * 0.5 if row % 2 == 1 else 0.0)
			var column := 0
			while x < zone.y - 0.01:
				var low := maxf(x, zone.x)
				var high := minf(x + sett.x, zone.y)
				x += sett.x
				column += 1
				if high - low < 0.03:
					continue
				var pick := row * 131 + column * 17 + int(zone.x * 10.0)
				var shade := SimMath.hash2(pick, 51)
				var tone := SETT.lightened(0.16 * shade)
				if SimMath.hash2(pick, 52) < 0.08:
					tone = SETT.darkened(0.28) # oil
				kit.box(Vector3(high - low - 0.014, 0.3, sett.y - 0.014), Vector3((low + high) * 0.5, -0.15 - 0.012 * SimMath.hash2(pick, 53), z), tone)
	# Mortar and muck under the gaps.
	kit.box(Vector3(half_x * 2.0, 0.1, PIT_END * 2.0 + 0.24), Vector3(-half_x * 0.5 - edge * 0.5, -0.2, 0.0), GREASE.darkened(0.3))
	kit.box(Vector3(half_x - edge, 0.1, PIT_END * 2.0 + 0.24), Vector3((half_x + edge) * 0.5, -0.2, 0.0), GREASE.darkened(0.3))
	kit.box(Vector3(half_x * 2.0, 0.1, DEPTH * 0.5 - PIT_END), Vector3(0.0, -0.2, (DEPTH * 0.5 + PIT_END) * 0.5 + 0.2), GREASE.darkened(0.3))
	kit.box(Vector3(half_x * 2.0, 0.1, DEPTH * 0.5 - PIT_END), Vector3(0.0, -0.2, -(DEPTH * 0.5 + PIT_END) * 0.5 - 0.2), GREASE.darkened(0.3))
	# The roads. Only the middle one is still run on.
	for road in 3:
		var middle := TOOTH * float(road - 1)
		for side: float in [-1.0, 1.0]:
			var steel := RAIL_BRIGHT if road == 1 else RAIL_DULL.lerp(RUST, 0.3 * float(road))
			kit.box(Vector3(0.075, 0.05, DEPTH + 0.5), Vector3(middle + side * RAIL_X, RAIL_TOP - 0.025, 0.0), steel)
			kit.box(Vector3(0.05, 0.03, DEPTH + 0.5), Vector3(middle + side * (RAIL_X - 0.08), RAIL_TOP - 0.03, 0.0), steel.darkened(0.45))
	return kit.build()


# The maintenance pit under the car: tiled sides gone grey, steps down at the
# west end, duckboards, and the lead lamp hung on its side.
func _pit() -> ArrayMesh:
	var kit := ModelKit.new()
	var courses := 5
	var panels := 12
	for course in courses:
		var y := -PIT_DEPTH * (float(course) + 0.5) / float(courses)
		for panel in panels:
			var z := -PIT_END + PIT_END * 2.0 * (float(panel) + 0.5) / float(panels)
			for side: float in [-1.0, 1.0]:
				var pick := course * 31 + panel * 7 + int(side) * 3
				var tone := PIT_TILE.darkened(0.08 + 0.3 * SimMath.hash2(pick, 61) + 0.1 * float(course))
				kit.box(Vector3(0.12, PIT_DEPTH / float(courses) - 0.01, PIT_END * 2.0 / float(panels) - 0.01), Vector3(side * (PIT_HALF + 0.06), y, z), tone)
		for end: float in [-1.0, 1.0]:
			kit.box(Vector3(PIT_HALF * 2.0 + 0.24, PIT_DEPTH / float(courses) - 0.01, 0.12), Vector3(0.0, y, end * (PIT_END + 0.06)), PIT_TILE.darkened(0.2 + 0.1 * float(course)))
	kit.box(Vector3(PIT_HALF * 2.0 + 0.24, 0.12, PIT_END * 2.0 + 0.24), Vector3(0.0, -PIT_DEPTH - 0.06, 0.0), GREASE.darkened(0.2))
	# The steel angle round its lip.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, 0.05, PIT_END * 2.0 + 0.24), Vector3(side * (PIT_HALF + 0.07), 0.0, 0.0), RAIL_BRIGHT.darkened(0.3))
		kit.box(Vector3(PIT_HALF * 2.0 + 0.04, 0.05, 0.1), Vector3(0.0, 0.0, side * (PIT_END + 0.07)), RAIL_BRIGHT.darkened(0.3))
	# Steps down from the west end.
	for step in 4:
		var top := -PIT_DEPTH + 0.29 * float(4 - step)
		kit.box(Vector3(PIT_HALF * 2.0, top + PIT_DEPTH, 0.3), Vector3(0.0, (top - PIT_DEPTH) * 0.5, -PIT_END + 0.15 + 0.3 * float(step)), PIT_TILE.darkened(0.35 + 0.05 * float(step)))
	# Duckboards, a drip tray and an oil can.
	for board in 14:
		kit.box(Vector3(PIT_HALF * 2.0 - 0.12, 0.04, 0.16), Vector3(0.0, -PIT_DEPTH + 0.03, -2.9 + 0.5 * float(board)), WOOD.darkened(0.3 + 0.2 * SimMath.hash2(board, 62)))
	kit.box(Vector3(0.6, 0.07, 0.5), Vector3(-0.05, -PIT_DEPTH + 0.09, 1.9), STEEL.darkened(0.2))
	kit.cylinder(0.14, 0.18, 0.2, 7, Vector3(0.25, -PIT_DEPTH + 0.15, 3.3), BRASS.darkened(0.2))
	# The lead lamp: a caged bulb on a hook, and its cable up over the lip.
	var bulb := Vector3(PIT_HALF - 0.1, -0.5, 0.4)
	kit.blob(0.075, bulb, Garage.glow(Color(1.0, 0.86, 0.6), 0.95), Vector3(1.0, 1.4, 1.0), 0.0, 1)
	for bar in 4:
		var around := HALF_PI * float(bar) + 0.4
		kit.box(Vector3(0.012, 0.26, 0.012), bulb + Vector3(cos(around) * 0.09, 0.0, sin(around) * 0.09), GREASE)
	kit.cylinder(0.1, 0.1, 0.1, 6, bulb + Vector3(0.0, 0.18, 0.0), GREASE)
	_rod(kit, bulb + Vector3(0.0, 0.22, 0.0), Vector3(PIT_HALF + 0.14, 0.035, 0.9), 0.025, GREASE)
	_rod(kit, Vector3(PIT_HALF + 0.14, 0.035, 0.9), Vector3(TOOTH * 0.5 - 0.1, 0.03, 0.15), 0.025, GREASE)
	return kit.build()


# --- What stands in the shed --------------------------------------------

# The two rows of riveted columns the roof's valleys stand on. Each goes only
# while it is between the camera and the car.
func _columns() -> void:
	for side: float in [-1.0, 1.0]:
		for line in 3:
			var z := -BAY + BAY * float(line)
			var kit := ModelKit.new()
			var paint := COLUMN_GREEN.darkened(0.1 * SimMath.hash2(line + int(side) * 5, 71))
			kit.box(Vector3(0.26, EAVE - 0.12, 0.04), Vector3(0.0, (EAVE - 0.12) * 0.5, 0.0), paint)
			for flange: float in [-1.0, 1.0]:
				kit.box(Vector3(0.05, EAVE - 0.12, 0.3), Vector3(flange * 0.13, (EAVE - 0.12) * 0.5, 0.0), paint.darkened(0.12))
				for rivet in 13:
					kit.box(Vector3(0.07, 0.05, 0.05), Vector3(flange * 0.13, 0.4 + 0.36 * float(rivet), 0.1 if rivet % 2 == 0 else -0.1), paint.lightened(0.1))
			kit.box(Vector3(0.6, 0.08, 0.6), Vector3(0.0, 0.04, 0.0), STEEL_DARK)
			kit.box(Vector3(0.4, 0.4, 0.34), Vector3(0.0, 0.26, 0.0), paint.lerp(GREASE, 0.6))
			kit.box(Vector3(0.5, 0.3, 0.44), Vector3(0.0, EAVE - 0.3, 0.0), paint.darkened(0.2))
			for brace: float in [-1.0, 1.0]:
				_rod(kit, Vector3(0.0, EAVE - 1.0, brace * 0.14), Vector3(0.0, EAVE - 0.3, brace * 0.9), 0.08, paint.darkened(0.15))
			# Where hands and oil have had the paint off.
			kit.box(Vector3(0.27, 0.9, 0.045), Vector3(0.0, 1.2, 0.0), paint.lerp(RUST, 0.5))
			var x := side * TOOTH * 0.5
			in_the_way(Vector2(x, z), Vector2(x, z), 0.7, EAVE).adopt(put(kit.build(), Vector3(x, 0.0, z)))


# The dead tram on the north road, where the keeper lives: cream above and
# dark green below, curtains in its lit windows, a stovepipe through the
# roof, its cab toward the door with the brass controller worn bright.
func _tram() -> void:
	var kit := ModelKit.new()
	var half := 4.3 # to the ends of the body
	var saloon := 3.0 # to the bulkheads
	var deck := 0.82
	var waist := 1.78
	var cantrail := 2.74
	# Trucks and wheels.
	for truck: float in [-2.5, 2.5]:
		kit.box(Vector3(1.9, 0.26, 1.9), Vector3(0.0, 0.42, truck), GREASE)
		for axle: float in [-0.6, 0.6]:
			for side: float in [-1.0, 1.0]:
				kit.cylinder(0.72, 0.72, 0.12, 12, Vector3(side * RAIL_X, 0.36 + RAIL_TOP, truck + axle), STEEL_DARK, Vector3(0.0, 0.0, HALF_PI))
				kit.cylinder(0.3, 0.3, 0.16, 8, Vector3(side * RAIL_X, 0.36 + RAIL_TOP, truck + axle), RAIL_DULL, Vector3(0.0, 0.0, HALF_PI))
	kit.box(Vector3(2.0, 0.2, half * 2.0), Vector3(0.0, deck - 0.12, 0.0), GREASE.lightened(0.05))
	# The body: green to the waist, then the cream pillars and the cantrail.
	kit.box(Vector3(2.2, waist - deck, saloon * 2.0), Vector3(0.0, (waist + deck) * 0.5, 0.0), TRAM_GREEN)
	kit.box(Vector3(2.26, 0.07, half * 2.0 + 0.04), Vector3(0.0, waist, 0.0), TRAM_CREAM.darkened(0.15))
	kit.box(Vector3(2.24, 0.06, half * 2.0), Vector3(0.0, deck + 0.05, 0.0), BRASS.darkened(0.45))
	for side: float in [-1.0, 1.0]:
		# Gold lining on the green.
		kit.box(Vector3(0.01, 0.03, saloon * 2.0 - 0.4), Vector3(side * 1.106, deck + 0.3, 0.0), BRASS.darkened(0.2))
		kit.box(Vector3(0.01, 0.03, saloon * 2.0 - 0.4), Vector3(side * 1.106, waist - 0.2, 0.0), BRASS.darkened(0.2))
		# What glows behind the curtains.
		kit.box(Vector3(0.02, cantrail - waist, saloon * 2.0), Vector3(side * 1.0, (cantrail + waist) * 0.5, 0.0), Garage.glow(WINDOW, 0.42))
		var bays := 8
		var bay := saloon * 2.0 / float(bays)
		for i in bays + 1:
			kit.box(Vector3(0.1, cantrail - waist, 0.14), Vector3(side * 1.06, (cantrail + waist) * 0.5, -saloon + bay * float(i)), TRAM_CREAM)
		for i in bays:
			var z := -saloon + bay * (float(i) + 0.5)
			var pick := i * 3 + int(side)
			# A curtain each side of the window, one of them half drawn.
			var drawn := 0.12 + 0.2 * SimMath.hash2(pick, 81)
			kit.box(Vector3(0.03, cantrail - waist - 0.08, drawn), Vector3(side * 1.03, (cantrail + waist) * 0.5, z - bay * 0.5 + 0.07 + drawn * 0.5), Garage.glow(Color(0.62, 0.26, 0.18), 0.22))
			kit.box(Vector3(0.03, cantrail - waist - 0.08, 0.1), Vector3(side * 1.03, (cantrail + waist) * 0.5, z + bay * 0.5 - 0.12), Garage.glow(Color(0.62, 0.26, 0.18), 0.22))
			kit.box(Vector3(0.04, 0.14, bay - 0.14), Vector3(side * 1.04, cantrail - 0.11, z), TRAM_CREAM.darkened(0.25))
	kit.box(Vector3(2.24, 0.26, half * 2.0), Vector3(0.0, cantrail + 0.13, 0.0), TRAM_CREAM.darkened(0.06))
	# The roof, its clerestory, the trolley pole tied down and the stovepipe.
	kit.box(Vector3(2.34, 0.1, half * 2.0 + 0.3), Vector3(0.0, cantrail + 0.31, 0.0), TRAM_ROOF)
	kit.box(Vector3(1.3, 0.22, half * 2.0 - 1.2), Vector3(0.0, cantrail + 0.47, 0.0), TRAM_CREAM.darkened(0.3))
	kit.box(Vector3(1.5, 0.07, half * 2.0 - 1.0), Vector3(0.0, cantrail + 0.61, 0.0), TRAM_ROOF.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.02, 0.12, half * 2.0 - 1.5), Vector3(side * 0.66, cantrail + 0.47, 0.0), Garage.glow(WINDOW, 0.35))
	kit.box(Vector3(0.5, 0.2, 0.5), Vector3(0.0, cantrail + 0.74, 0.4), GREASE)
	_rod(kit, Vector3(0.0, cantrail + 0.8, 0.4), Vector3(0.0, cantrail + 0.95, -3.7), 0.06, RAIL_DULL)
	kit.cylinder(0.14, 0.14, 0.08, 7, Vector3(0.0, cantrail + 0.97, -3.75), BRASS.darkened(0.3), Vector3(0.0, 0.0, HALF_PI))
	kit.box(Vector3(0.02, 0.36, 0.02), Vector3(0.0, cantrail + 0.8, -3.75), Palette.ROPE)
	var pipe := Vector3(0.55, cantrail + 0.6, -1.7)
	kit.cylinder(0.17, 0.17, 1.5, 7, pipe + Vector3(0.0, 0.75, 0.0), GREASE.darkened(0.2))
	kit.cylinder(0.08, 0.36, 0.16, 7, pipe + Vector3(0.0, 1.62, 0.0), GREASE)
	kit.cylinder(0.9, 0.9, 0.012, 8, pipe + Vector3(0.0, 0.055, 0.0), Color(0.07, 0.07, 0.08))
	# The two platforms. Each has a dash, four posts and a bulkhead behind.
	for end: float in [-1.0, 1.0]:
		var nose := end * half
		kit.box(Vector3(2.0, waist - deck, 0.08), Vector3(0.0, (waist + deck) * 0.5, nose), TRAM_GREEN.lightened(0.04))
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.08, waist - deck, 0.5), Vector3(side * 1.02, (waist + deck) * 0.5, nose - end * 0.26), TRAM_GREEN, Vector3(0.0, -side * end * 0.3, 0.0))
			kit.box(Vector3(0.09, cantrail - waist, 0.09), Vector3(side * 0.98, (cantrail + waist) * 0.5, nose - end * 0.04), TRAM_CREAM)
			kit.box(Vector3(0.08, cantrail - waist, 0.08), Vector3(side * 0.34, (cantrail + waist) * 0.5, nose), TRAM_CREAM)
			# The step up.
			kit.box(Vector3(0.34, 0.05, 0.9), Vector3(side * 1.24, 0.46, end * (saloon + 0.65)), GREASE.lightened(0.15))
			kit.box(Vector3(0.05, 1.5, 0.05), Vector3(side * 1.08, deck + 0.95, end * (saloon + 0.12)), BRASS) # the grab rail
		kit.box(Vector3(2.2, cantrail - deck, 0.08), Vector3(0.0, (cantrail + deck) * 0.5, end * saloon), TRAM_CREAM.darkened(0.12))
		kit.box(Vector3(0.7, 1.75, 0.03), Vector3(0.0, deck + 0.9, end * (saloon + 0.05)), TRAM_GREEN.darkened(0.15))
		kit.box(Vector3(0.44, 0.6, 0.03), Vector3(0.0, deck + 1.35, end * (saloon + 0.07)), Garage.glow(WINDOW, 0.42))
		# Headlamp, fender and coupler.
		kit.cylinder(0.3, 0.3, 0.14, 9, Vector3(0.0, deck + 0.45, nose + end * 0.09), BRASS.darkened(0.1), Vector3(HALF_PI, 0.0, 0.0))
		kit.cylinder(0.22, 0.22, 0.15, 9, Vector3(0.0, deck + 0.45, nose + end * 0.1), Color(0.16, 0.18, 0.2), Vector3(HALF_PI, 0.0, 0.0))
		kit.box(Vector3(2.1, 0.14, 0.2), Vector3(0.0, deck - 0.2, nose + end * 0.14), GREASE)
		for slat in 5:
			kit.box(Vector3(1.9, 0.04, 0.05), Vector3(0.0, 0.2 + 0.07 * float(slat), nose + end * (0.5 - 0.06 * float(slat))), WOOD.darkened(0.3))
		# The controller and the brake, in brass.
		kit.box(Vector3(0.3, 1.0, 0.3), Vector3(-0.56 * end, deck + 0.5, nose - end * 0.32), GREASE.darkened(0.1))
		kit.cylinder(0.32, 0.32, 0.06, 9, Vector3(-0.56 * end, deck + 1.03, nose - end * 0.32), BRASS)
		kit.box(Vector3(0.3, 0.035, 0.05), Vector3(-0.44 * end, deck + 1.08, nose - end * 0.36), BRASS.lightened(0.35 if end > 0.0 else 0.0), Vector3(0.0, 0.5, 0.0))
		kit.cylinder(0.07, 0.07, 0.09, 6, Vector3(-0.32 * end, deck + 1.12, nose - end * 0.42), BRASS.lightened(0.35 if end > 0.0 else 0.0))
		kit.cylinder(0.05, 0.05, 1.1, 6, Vector3(0.6 * end, deck + 0.55, nose - end * 0.3), GREASE)
		kit.cylinder(0.36, 0.36, 0.04, 10, Vector3(0.6 * end, deck + 1.12, nose - end * 0.3), BRASS.darkened(0.1))
	# The destination box over the cab that faces the door.
	kit.box(Vector3(1.3, 0.3, 0.16), Vector3(0.0, cantrail + 0.13, half + 0.06), GREASE.darkened(0.3))
	# Home: a doormat, geraniums on the step, a chair and a bucket.
	kit.box(Vector3(0.5, 0.02, 0.8), Vector3(1.75, 0.01, saloon + 0.65), Color(0.45, 0.3, 0.2))
	for pot in 3:
		var at := Vector3(1.24, 0.485, saloon + 0.35 + 0.28 * float(pot))
		kit.cylinder(0.16, 0.12, 0.14, 7, at + Vector3(0.0, 0.07, 0.0), Color(0.62, 0.34, 0.24))
		kit.blob(0.13, at + Vector3(0.0, 0.24, 0.0), Color(0.24, 0.45, 0.24), Vector3(1.0, 0.8, 1.0), 0.4, pot + 2)
		kit.blob(0.06, at + Vector3(0.03, 0.34, 0.02), Color(0.85, 0.16, 0.14), Vector3.ONE, 0.3, pot + 9)

	var thing := in_the_way(Vector2(TRAM.x, TRAM.y - half + 1.0), Vector2(TRAM.x, TRAM.y + half - 1.0), 2.1, 3.6)
	thing.adopt(put(kit.build(), Vector3(TRAM.x, 0.0, TRAM.y)))
	var blind := put(signboard("TERMINUS", {"height": 0.15, "board": BOARD_BLACK, "ink": TRAM_CREAM, "pad": 0.04}), Vector3(TRAM.x, cantrail + 0.13, TRAM.y + half + 0.15))
	thing.adopt(blind)
	var number := put(signboard("40", {"height": 0.24, "board": TRAM_GREEN, "ink": BRASS, "pad": 0.03}), Vector3(TRAM.x + 0.55, deck + 0.45, TRAM.y + half + 0.05))
	thing.adopt(number)

	# The washing, on a line from the tram to a column.
	var line := ModelKit.new()
	var from := Vector3(TRAM.x + 1.12, 2.7, TRAM.y - 3.0)
	var to := Vector3(-TOOTH * 0.5, 2.7, 0.0)
	var sag := 0.22
	var before := from
	var clothes: Array[Color] = [TRAM_CREAM, Color(0.36, 0.48, 0.6), TRAM_CREAM.darkened(0.15), Color(0.55, 0.3, 0.26), TRAM_GREEN.lightened(0.25), TRAM_CREAM, Color(0.3, 0.32, 0.36)]
	for i in 8:
		var share := float(i + 1) / 8.0
		var at := from.lerp(to, share) - Vector3(0.0, sag * 4.0 * share * (1.0 - share), 0.0)
		_rod(line, before, at, 0.02, Palette.ROPE_LIGHT)
		if i < 7:
			var turn := Vector3(0.0, atan2(to.x - from.x, to.z - from.z), 0.0)
			var hang := 0.34 + 0.3 * SimMath.hash2(i, 82)
			line.box(Vector3(0.03, hang, 0.3 + 0.12 * SimMath.hash2(i, 83)), (before + at) * 0.5 - Vector3(0.0, hang * 0.5 + 0.02, 0.0), clothes[i], turn)
		before = at
	thing.adopt(put(line.build(), Vector3.ZERO))


# The tower wagon on the south road: the tramway's ladder truck for the
# overhead wire, its tower wound up and its platform swung out over the car,
# with a jib and a chain block over the bonnet.
func _tower_wagon() -> void:
	var kit := ModelKit.new()
	var deck := 1.0
	var top := 3.4 # the platform's floor
	# Wheels, underframe, deck and draw bar.
	for side: float in [-1.0, 1.0]:
		for axle: float in [-1.05, 1.05]:
			kit.cylinder(0.98, 0.98, 0.08, 14, Vector3(side * 0.86, 0.49, axle), GREASE, Vector3(0.0, 0.0, HALF_PI))
			for spoke in 5:
				kit.box(Vector3(0.1, 0.88, 0.07), Vector3(side * 0.86, 0.49, axle), WAGON_RED.lightened(0.08), Vector3(PI * float(spoke) / 5.0, 0.0, 0.0))
			kit.cylinder(0.2, 0.2, 0.16, 7, Vector3(side * 0.88, 0.49, axle), GREASE.lightened(0.2), Vector3(0.0, 0.0, HALF_PI))
		kit.box(Vector3(0.1, 0.22, 3.3), Vector3(side * 0.6, deck - 0.18, 0.0), WAGON_RED.darkened(0.25))
	for plank in 6:
		kit.box(Vector3(1.6 / 6.0 - 0.012, 0.07, 3.4), Vector3(-0.8 + 1.6 * (float(plank) + 0.5) / 6.0, deck - 0.035, 0.0), WOOD.darkened(0.2 * SimMath.hash2(plank, 91)))
	_rod(kit, Vector3(0.0, deck - 0.2, -1.7), Vector3(0.0, 0.3, -3.2), 0.08, WAGON_RED.darkened(0.2))
	kit.box(Vector3(0.5, 0.06, 0.06), Vector3(0.0, 0.32, -3.2), WAGON_RED.darkened(0.2))
	# The tower: an outer frame, and the inner one wound up out of it.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.09, 1.75, 0.09), Vector3(x * 0.52, deck + 0.875, z * 0.52), WAGON_RED)
			kit.box(Vector3(0.07, 1.7, 0.07), Vector3(x * 0.4, top - 0.85, z * 0.4), WAGON_RED.lightened(0.1))
	for face in 4:
		var around := HALF_PI * float(face)
		var right := Vector3(cos(around), 0.0, -sin(around))
		var out := Vector3(sin(around), 0.0, cos(around))
		_rod(kit, out * 0.52 - right * 0.52 + Vector3(0.0, deck + 0.1, 0.0), out * 0.52 + right * 0.52 + Vector3(0.0, deck + 1.7, 0.0), 0.05, WAGON_RED.darkened(0.15))
		_rod(kit, out * 0.52 + right * 0.52 + Vector3(0.0, deck + 0.1, 0.0), out * 0.52 - right * 0.52 + Vector3(0.0, deck + 1.7, 0.0), 0.05, WAGON_RED.darkened(0.15))
		_rod(kit, out * 0.52 - right * 0.52 + Vector3(0.0, deck + 1.72, 0.0), out * 0.52 + right * 0.52 + Vector3(0.0, deck + 1.72, 0.0), 0.07, WAGON_RED)
		_rod(kit, out * 0.4 - right * 0.4 + Vector3(0.0, top - 1.2, 0.0), out * 0.4 + right * 0.4 + Vector3(0.0, top - 0.2, 0.0), 0.04, WAGON_RED)
	# The winding gear.
	kit.cylinder(0.3, 0.3, 0.5, 8, Vector3(0.0, deck + 0.3, -0.95), GREASE.lightened(0.1), Vector3(0.0, 0.0, HALF_PI))
	kit.cylinder(0.5, 0.5, 0.05, 10, Vector3(0.36, deck + 0.3, -0.95), STEEL.darkened(0.2), Vector3(0.0, 0.0, HALF_PI))
	_rod(kit, Vector3(0.4, deck + 0.3, -0.95), Vector3(0.62, deck + 0.52, -0.95), 0.04, RAIL_BRIGHT.darkened(0.2))
	# The platform, swung out to the north over the car's road, and its rails.
	var reach := Vector2(-3.25, 0.5) # from and to in X, from the wagon's middle
	var middle := (reach.x + reach.y) * 0.5
	var length := reach.y - reach.x
	kit.cylinder(1.0, 1.0, 0.1, 10, Vector3(0.0, top - 0.14, 0.0), GREASE.lightened(0.1))
	for beam: float in [-0.6, 0.6]:
		kit.box(Vector3(length, 0.14, 0.08), Vector3(middle, top - 0.07, beam), WAGON_RED.darkened(0.1))
	for plank in 12:
		kit.box(Vector3(length / 12.0 - 0.014, 0.05, 1.3), Vector3(reach.x + length * (float(plank) + 0.5) / 12.0, top + 0.025, 0.0), WOOD.lightened(0.05).darkened(0.22 * SimMath.hash2(plank, 92)))
	for z: float in [-0.63, 0.63]:
		for post in 4:
			kit.box(Vector3(0.05, 1.0, 0.05), Vector3(reach.x + 0.05 + (length - 0.1) * float(post) / 3.0, top + 0.5, z), WAGON_RED)
		kit.box(Vector3(length, 0.05, 0.05), Vector3(middle, top + 1.0, z), WAGON_RED.lightened(0.08))
		kit.box(Vector3(length, 0.04, 0.04), Vector3(middle, top + 0.52, z), WAGON_RED.darkened(0.1))
	kit.box(Vector3(0.05, 0.05, 1.26), Vector3(reach.y - 0.05, top + 1.0, 0.0), WAGON_RED.lightened(0.08))
	# The jib off its end, braced back to the rail.
	var tip := JIB_TIP - Vector3(WAGON.x, 0.0, WAGON.y)
	_rod(kit, Vector3(reach.x + 0.3, top + 0.12, 0.0), tip + Vector3(-0.15, 0.06, 0.0), 0.1, WAGON_RED.darkened(0.15))
	_rod(kit, Vector3(reach.x + 0.05, top + 1.0, 0.0), tip + Vector3(-0.05, 0.1, 0.0), 0.05, WAGON_RED.darkened(0.15))
	kit.cylinder(0.26, 0.26, 0.08, 8, tip + Vector3(0.0, 0.06, 0.0), GREASE.lightened(0.15), Vector3(HALF_PI, 0.0, 0.0))
	# A coil of wire and a ladder on the deck.
	kit.cylinder(0.7, 0.7, 0.16, 12, Vector3(0.1, deck + 0.08, 1.15), BRASS.darkened(0.45))
	kit.cylinder(0.4, 0.4, 0.17, 10, Vector3(0.1, deck + 0.085, 1.15), WOOD.darkened(0.4))
	in_the_way(Vector2(WAGON.x, WAGON.y - 1.2), Vector2(WAGON.x, WAGON.y + 1.4), 1.6, 2.9).adopt(put(kit.build(), Vector3(WAGON.x, 0.0, WAGON.y)))

	# The chain block: the chain is let out by stretching it.
	var chain := ModelKit.new()
	chain.box(Vector3(0.03, 1.0, 0.03), Vector3(0.0, -0.5, 0.0), RAIL_BRIGHT.darkened(0.35))
	chain.box(Vector3(0.02, 1.0, 0.02), Vector3(0.08, -0.5, 0.0), RAIL_BRIGHT.darkened(0.5))
	_chain = put(chain.build(), JIB_TIP)
	var block := ModelKit.new()
	block.box(Vector3(0.24, 0.3, 0.16), Vector3(0.03, -0.12, 0.0), WAGON_RED.darkened(0.2))
	block.cylinder(0.22, 0.22, 0.06, 8, Vector3(0.03, -0.12, 0.0), BRASS.darkened(0.25), Vector3(HALF_PI, 0.0, 0.0))
	block.box(Vector3(0.05, 0.2, 0.05), Vector3(0.03, -0.36, 0.0), RAIL_BRIGHT.darkened(0.2))
	block.box(Vector3(0.18, 0.05, 0.05), Vector3(0.09, -0.46, 0.0), RAIL_BRIGHT.darkened(0.2))
	block.box(Vector3(0.05, 0.13, 0.05), Vector3(0.17, -0.4, 0.0), RAIL_BRIGHT.darkened(0.2))
	_hook = put(block.build(), JIB_TIP)
	_hang(HOOK_UP)


# The board over the west door: a black panel with the whole Tramway on it as
# one white line, a lamp at every crossing and a larger one at the far end.
# Every lamp on it is red.
func _board(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var size := Vector2(11.4, 1.5)
	var line := 5.1 # to each end of the line, from the middle
	kit.box(Vector3(size.x, size.y, 0.07), Vector3(0.0, 0.0, 0.035), BOARD_BLACK)
	for edge: float in [-1.0, 1.0]:
		kit.box(Vector3(size.x + 0.14, 0.08, 0.11), Vector3(0.0, edge * size.y * 0.5, 0.055), COLUMN_GREEN.darkened(0.35))
		kit.box(Vector3(0.08, size.y + 0.14, 0.11), Vector3(edge * size.x * 0.5, 0.0, 0.055), COLUMN_GREEN.darkened(0.35))
	kit.box(Vector3(line * 2.0, 0.045, 0.012), Vector3(0.0, -0.22, 0.076), BOARD_WHITE)
	# Kit X runs to the viewer's left: the Terminus is at that end, the
	# Carbarn at the other.
	var crossings := 21
	for i in crossings:
		var x := -line + 0.55 + (line * 2.0 - 1.3) * float(i) / float(crossings - 1)
		kit.box(Vector3(0.02, 0.3, 0.012), Vector3(x, -0.22, 0.076), BOARD_WHITE.darkened(0.2))
		kit.cylinder(0.15, 0.15, 0.04, 9, Vector3(x, 0.05, 0.09), BRASS.darkened(0.5), Vector3(HALF_PI, 0.0, 0.0))
		kit.cylinder(0.1, 0.1, 0.05, 8, Vector3(x, 0.05, 0.1), Garage.glow(LAMP_RED, 0.88), Vector3(HALF_PI, 0.0, 0.0))
		# A stop every third crossing, drawn as a white block on the line.
		if i % 3 == 1:
			kit.box(Vector3(0.14, 0.1, 0.012), Vector3(x, -0.22, 0.078), BOARD_WHITE)
	kit.cylinder(0.4, 0.4, 0.05, 12, Vector3(line, -0.22, 0.095), BRASS.darkened(0.4), Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.29, 0.29, 0.06, 12, Vector3(line, -0.22, 0.105), Garage.glow(LAMP_RED, 0.92), Vector3(HALF_PI, 0.0, 0.0))
	# The depot at the near end: three short roads off the line.
	for road in 3:
		_rod(kit, Vector3(-line + 0.3, -0.22, 0.078), Vector3(-line - 0.1, -0.22 + 0.2 * float(road - 1), 0.078), 0.035, BOARD_WHITE)
	# The conduit down from it to the switch box by the door.
	kit.box(Vector3(0.05, 2.2, 0.05), Vector3(-2.4, -size.y * 0.5 - 1.1, 0.03), STEEL_DARK)
	kit.box(Vector3(0.36, 0.5, 0.16), Vector3(-2.4, -size.y * 0.5 - 2.3, 0.08), STEEL_DARK.lightened(0.1))
	kit.box(Vector3(0.05, 0.16, 0.08), Vector3(-2.4, -size.y * 0.5 - 2.25, 0.2), BRASS.darkened(0.2))
	var along := HALF_WIDTH
	var height := 4.1
	wall_node.mount(kit.build(), along, height, 0.0)
	var terminus := signboard("TERMINUS", {"height": 0.2, "board": BOARD_BLACK, "ink": BOARD_WHITE, "pad": 0.03})
	(terminus.get_child(0) as Node3D).visible = false
	wall_node.mount(terminus, along - line + 0.55, height + 0.42, 0.06)
	var carbarn := signboard("CARBARN", {"height": 0.12, "board": BOARD_BLACK, "ink": BOARD_WHITE.darkened(0.2), "pad": 0.03})
	(carbarn.get_child(0) as Node3D).visible = false
	wall_node.mount(carbarn, along + line - 0.5, height + 0.42, 0.06)


# Along the walls: a bench with the bulbs on it, drums of oil, spare wheels,
# a rack of trolley poles and the sand bins.
func _stores() -> void:
	var right: GarageWall = walls["right"]
	var left: GarageWall = walls["left"]
	# The bench by the door, on the south wall, with the box of green bulbs.
	var bench := ModelKit.new()
	bench.box(Vector3(2.6, 0.08, 0.7), Vector3(0.0, 0.9, 0.35), WOOD.lightened(0.08))
	for x: float in [-1.2, 1.2]:
		bench.box(Vector3(0.09, 0.86, 0.6), Vector3(x, 0.43, 0.35), STEEL_DARK)
	bench.box(Vector3(2.5, 0.05, 0.6), Vector3(0.0, 0.3, 0.35), WOOD.darkened(0.2))
	bench.box(Vector3(0.3, 0.2, 0.2), Vector3(0.9, 1.04, 0.5), STEEL.darkened(0.1))
	bench.box(Vector3(0.1, 0.1, 0.36), Vector3(0.9, 1.15, 0.54), STEEL_DARK)
	bench.box(Vector3(0.5, 0.16, 0.34), Vector3(-0.5, 1.02, 0.36), Color(0.66, 0.5, 0.32))
	bench.box(Vector3(0.2, 0.1, 0.01), Vector3(-0.5, 1.02, 0.535), TRAM_CREAM) # the Lost Property label
	for bulb in 6:
		bench.blob(0.05, Vector3(-0.66 + 0.11 * float(bulb % 3), 1.13, 0.28 + 0.14 * float(bulb / 3)), Color(0.2, 0.62, 0.36), Vector3(1.0, 1.3, 1.0), 0.0, 1)
	bench.cylinder(0.14, 0.16, 0.22, 7, Vector3(0.2, 1.05, 0.3), BRASS.darkened(0.15)) # the polish
	bench.box(Vector3(0.3, 0.02, 0.24), Vector3(-1.0, 0.95, 0.4), TRAM_CREAM.darkened(0.1), Vector3(0.0, 0.3, 0.0))
	right.mount(bench.build(), 3.2, 0.0, 0.0)
	right.mount(GarageProps.tool_board(2.0, 0.9, STEEL_DARK.lightened(0.12)), 3.2, 1.75, 0.02)
	# Oil drums and spare wheel sets further along it.
	for i in 3:
		right.mount(GarageProps.barrel(COLUMN_GREEN.darkened(0.15 * float(i)), GREASE), 9.8 + 0.74 * float(i), 0.0, 0.42 + 0.15 * float(i % 2))
	var wheels := ModelKit.new()
	for set_of in 3:
		var x := 1.1 - 1.1 * float(set_of)
		for side: float in [-1.0, 1.0]:
			wheels.cylinder(0.72, 0.72, 0.12, 12, Vector3(x, 0.36, 0.45 + side * RAIL_X * 0.72), RAIL_DULL.lerp(RUST, 0.35), Vector3(HALF_PI, 0.0, 0.0))
		wheels.cylinder(0.16, 0.16, 1.5, 7, Vector3(x, 0.36, 0.45), RAIL_DULL, Vector3(HALF_PI, 0.0, 0.0))
	right.mount(wheels.build(), 14.2, 0.0, 0.5, 90.0)
	# On the north wall, behind the tram: trolley poles on brackets and sand.
	var poles := ModelKit.new()
	for pole in 4:
		poles.box(Vector3(5.6, 0.06, 0.06), Vector3(0.0, 0.2 * float(pole), 0.2), RAIL_DULL.lightened(0.1 * float(pole % 2)))
	for bracket: float in [-2.2, 0.0, 2.2]:
		poles.box(Vector3(0.06, 0.9, 0.06), Vector3(bracket, 0.25, 0.04), STEEL_DARK)
		poles.box(Vector3(0.06, 0.06, 0.3), Vector3(bracket, -0.1, 0.15), STEEL_DARK)
	left.mount(poles.build(), 8.5, 1.4, 0.0)
	var sand := ModelKit.new()
	sand.box(Vector3(1.5, 0.9, 0.8), Vector3(0.0, 0.45, 0.4), WOOD.darkened(0.25))
	sand.box(Vector3(1.56, 0.06, 0.86), Vector3(0.0, 0.95, 0.4), WOOD.darkened(0.1), Vector3(0.14, 0.0, 0.0))
	sand.cylinder(0.3, 0.24, 0.3, 8, Vector3(1.1, 0.15, 0.5), STEEL.darkened(0.1))
	left.mount(sand.build(), 14.9, 0.0, 0.0)
	left.mount(signboard("NO CAR TO PASS A RED LAMP", {"height": 0.15, "board": TRAM_CREAM.darkened(0.2), "ink": WAGON_RED.darkened(0.2)}), 14.2, 1.95, 0.03)
	# By the west door, a hand lamp and the timetable case.
	var case := ModelKit.new()
	case.box(Vector3(1.1, 1.4, 0.08), Vector3(0.0, 0.0, 0.04), WOOD.darkened(0.3))
	case.box(Vector3(0.94, 1.24, 0.02), Vector3(0.0, 0.0, 0.085), TRAM_CREAM.darkened(0.18))
	for row in 9:
		case.box(Vector3(0.8, 0.02, 0.01), Vector3(0.0, 0.5 - 0.12 * float(row), 0.097), GREASE.lightened(0.3))
	walls["back"].mount(case.build(), HALF_WIDTH + 3.4, 1.7, 0.0)


# --- The land outside ---------------------------------------------------

# A mast of the old overhead line, leaning, with its bracket arm.
func _mast(kit: ModelKit, foot: Vector3, lean: float, pick: int) -> Vector3:
	var top := foot + Vector3(sin(lean) * 7.4, cos(lean) * 7.4, 0.0)
	_rod(kit, foot, top, 0.24, STEEL_DARK.lightened(0.1))
	kit.box(Vector3(0.6, 0.5, 0.6), foot + Vector3(0.0, 0.25, 0.0), STREET_CONCRETE.darkened(0.3))
	var arm := top + Vector3(3.4 * cos(lean), -3.4 * sin(lean) - 0.6, 0.0)
	_rod(kit, foot.lerp(top, 0.86), arm, 0.1, STEEL_DARK.lightened(0.1))
	_rod(kit, top, foot.lerp(top, 0.86).lerp(arm, 0.7), 0.05, STEEL_DARK)
	if pick % 2 == 0:
		# What is left of the wire, hanging.
		_rod(kit, arm, arm + Vector3(0.3, -3.0 - 1.5 * SimMath.hash2(pick, 95), 1.2), 0.04, GREASE)
	return arm


# One block of the city's street wall along the Tramway, added to `kit`.
func _block(kit: ModelKit, side: float, from: float, to: float, height: float, pick: int) -> void:
	var face := 22.2
	var deep := 22.0
	var length := to - from
	var tone := STREET_CONCRETE.darkened(0.16 * SimMath.hash2(pick, 96))
	kit.box(Vector3(deep, height, length), Vector3(side * (face + deep * 0.5), height * 0.5, (from + to) * 0.5), tone)
	kit.box(Vector3(deep + 0.3, 0.3, length + 0.3), Vector3(side * (face + deep * 0.5), height + 0.15, (from + to) * 0.5), Color(0.2, 0.2, 0.23))
	var shutters := int(length / 7.0)
	for i in shutters:
		var z := from + length * (float(i) + 0.5) / float(shutters)
		var kind := SimMath.hash2(pick * 13 + i, 97)
		if kind < 0.6:
			kit.box(Vector3(0.12, 2.3, 3.4), Vector3(side * (face - 0.03), 1.15, z), Color(0.34, 0.36, 0.4).darkened(0.25 * kind))
		else:
			kit.box(Vector3(0.12, 1.3, 2.8), Vector3(side * (face - 0.03), 1.8, z), Color(0.14, 0.17, 0.21))
		if kind > 0.4 and kind < 0.52:
			kit.box(Vector3(0.14, 0.34, 3.4), Vector3(side * (face - 0.05), 1.3, z), Palette.RAIDER_YELLOW)
	for i in 3:
		kit.box(Vector3(3.0, 2.2, 0.12), Vector3(side * (face + 3.5 + 6.5 * float(i)), 1.1, from - 0.03), Color(0.3, 0.32, 0.35))


# Through the door: the yard, the ring road, and the Tramway going east down
# the middle of its avenue, with the crossing lamps blinking at the far kerb.
func _tramway_east() -> void:
	var door := DEPTH * 0.5
	var kit := ModelKit.new()
	# The yard in front of the shed, and the three roads running out into it.
	kit.box(Vector3(HALF_WIDTH * 2.0 + 6.0, 0.05, 4.4), Vector3(0.0, -0.04, door + 2.2), SETT.lightened(0.12))
	for road in 3:
		var middle := TOOTH * float(road - 1)
		var run := 170.0 if road == 1 else 3.6
		for side: float in [-1.0, 1.0]:
			var steel := Garage.glow(RAIL_BRIGHT.lightened(0.15), 0.12) if road == 1 else RAIL_DULL.lerp(RUST, 0.4)
			kit.box(Vector3(0.075, 0.05, run), Vector3(middle + side * RAIL_X, RAIL_TOP - 0.03, door + 0.2 + run * 0.5), steel)
		if road != 1:
			kit.box(Vector3(2.3, 0.4, 0.3), Vector3(middle, 0.2, door + 3.9), WOOD.darkened(0.3))
	# The reserve the track runs on, once the avenue's walls begin.
	kit.box(Vector3(10.0, 0.05, 170.0 - CITY), Vector3(0.0, -0.045, (170.0 + CITY) * 0.5), Color(0.33, 0.32, 0.33))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 0.12, 170.0 - CITY), Vector3(side * 5.0, -0.01, (170.0 + CITY) * 0.5), STREET_CONCRETE.darkened(0.2))
	# Street walls, one cross street in.
	var blocks := [[CITY, 96.0, 3.2], [112.0, 168.0, 4.2]]
	for i in blocks.size():
		for side: float in [-1.0, 1.0]:
			_block(kit, side, blocks[i][0], blocks[i][1], blocks[i][2], i * 2 + int(side) + 5)
	kit.box(Vector3(60.0, 0.03, 12.0), Vector3(-35.0, -0.045, 104.0), Color(0.19, 0.19, 0.22))
	kit.box(Vector3(60.0, 0.03, 12.0), Vector3(35.0, -0.045, 104.0), Color(0.19, 0.19, 0.22))
	# The masts of the overhead line, every 32 m, and what wire still hangs.
	var arms: Array[Vector3] = []
	for i in 4:
		arms.append(_mast(kit, Vector3(-3.6, 0.0, CITY + 5.0 + 32.0 * float(i)), 0.06 + 0.16 * SimMath.hash2(i, 98) * (1.0 if i % 2 == 0 else -0.5), i))
	_rod(kit, arms[0], arms[1] + Vector3(0.0, -0.5, 0.0), 0.04, GREASE)
	_rod(kit, arms[2], arms[3], 0.04, GREASE)
	_mast(kit, Vector3(-3.6, 0.0, door + 3.4), -0.05, 1)
	put_outside(kit.build(), Vector3.ZERO)

	# The crossing: a post each side of the track at the far kerb of the ring
	# road, and their lamps.
	var posts := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 3.3, 0.0, RING_ROAD_FAR + 1.6)
		posts.cylinder(0.14, 0.2, 3.6, 6, foot + Vector3(0.0, 1.8, 0.0), STEEL_DARK)
		posts.box(Vector3(0.5, 0.6, 0.5), foot + Vector3(0.0, 0.3, 0.0), STREET_CONCRETE.darkened(0.3))
		for arm: float in [-1.0, 1.0]:
			posts.box(Vector3(1.5, 0.2, 0.05), foot + Vector3(0.0, 3.2, -0.1), BOARD_WHITE.darkened(0.1), Vector3(0.0, 0.0, arm * 0.6))
		posts.box(Vector3(1.3, 0.5, 0.16), foot + Vector3(0.0, 2.3, -0.1), BOARD_BLACK)
		posts.cylinder(0.4, 0.5, 0.3, 8, foot + Vector3(0.0, 3.75, 0.0), BRASS.darkened(0.4)) # the bell
		for lens: float in [-1.0, 1.0]:
			posts.cylinder(0.4, 0.4, 0.06, 9, foot + Vector3(lens * 0.38, 2.3, -0.19), Color(0.2, 0.05, 0.05), Vector3(HALF_PI, 0.0, 0.0))
	put_outside(posts.build(), Vector3.ZERO)
	for lens: float in [-1.0, 1.0]:
		var lit := ModelKit.new()
		for side: float in [-1.0, 1.0]:
			lit.cylinder(0.44, 0.44, 0.08, 9, Vector3(side * 3.3 + lens * 0.38, 2.3, RING_ROAD_FAR + 1.4), Garage.glow(LAMP_RED, 0.97), Vector3(HALF_PI, 0.0, 0.0))
		_crossing_lamps.append(put_outside(lit.build(), Vector3.ZERO))

	scenery("wreck", Vector3(-11.0, 0.0, 61.0), 30.0)
	scenery("wreck", Vector3(13.5, 0.0, 70.0), 200.0)
	scenery("wreck", Vector3(-15.0, 0.0, 84.0), 110.0)
	scenery("wreck", Vector3(9.0, 0.0, 93.0), 340.0)
	scenery("wreck", Vector3(16.0, 0.0, 36.0), 70.0)
	scenery("wreck", Vector3(-19.0, 0.0, 28.0), 250.0)
	scenery("wreck", Vector3(-9.5, 0.0, 121.0), 10.0)
	for i in 4:
		for side: float in [-1.0, 1.0]:
			scenery("deadTree", Vector3(side * 20.0, 0.0, CITY + 6.0 + 30.0 * float(i)), 90.0 - 90.0 * side)
	scenery("cactus", Vector3(20.5, 0.0, CITY - 1.5), 180.0)
	scenery("cactus", Vector3(-20.5, 0.0, 97.5), 0.0)
	scenery("spire", Vector3(34.0, 3.2, 76.0), 20.0, 1.3)
	scenery("spire", Vector3(-35.0, 4.2, 132.0), 200.0, 1.6)
	scenery("rockA", Vector3(-27.0, 0.0, 14.0), 0.0, 0.8)
	scenery("deadTree", Vector3(-12.0, 0.0, 11.0), 90.0)
	scenery("deadTree", Vector3(14.0, 0.0, 11.0), 270.0)


# Behind the car: the line coming in from the suburbs.
func _line_west() -> void:
	var door := -DEPTH * 0.5
	var kit := ModelKit.new()
	kit.box(Vector3(HALF_WIDTH * 2.0 + 4.0, 0.05, 3.6), Vector3(0.0, -0.04, door - 1.8), SETT.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.075, 0.05, 150.0), Vector3(side * RAIL_X, RAIL_TOP - 0.03, door - 75.0), RAIL_BRIGHT.darkened(0.1))
	kit.box(Vector3(3.2, 0.04, 146.0), Vector3(0.0, -0.045, door - 76.6), Color(0.36, 0.34, 0.33))
	_mast(kit, Vector3(3.4, 0.0, door - 9.0), -0.08, 3)
	_mast(kit, Vector3(3.4, 0.0, door - 41.0), 0.12, 4)
	put_outside(kit.build(), Vector3.ZERO)
	scenery("spire", Vector3(-27.0, 0.0, door - 30.0), 120.0, 1.0, "suburban")
	scenery("spire", Vector3(29.0, 0.0, door - 48.0), 250.0, 1.0, "suburban")
	scenery("deadTree", Vector3(-24.0, 0.0, door - 12.0), 0.0, 1.0, "suburban")
	scenery("deadTree", Vector3(25.0, 0.0, door - 22.0), 90.0, 1.1, "suburban")
	scenery("shrub", Vector3(8.0, 0.0, door - 7.0), 0.0, 1.2, "suburban")
	scenery("shrub", Vector3(-9.0, 0.0, door - 16.0), 0.0, 1.4, "suburban")
	scenery("wreck", Vector3(7.5, 0.0, door - 19.0), 200.0)
