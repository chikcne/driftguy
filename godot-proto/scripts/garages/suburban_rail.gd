extends Garage

# Vine End Motorail: the loading dock of a car-carrying holiday train, under an
# iron-and-glass canopy the forest has started on. See
# design/biomes/suburban.md, section 7.
#
# The dock is a raised brick platform, level with a wagon's deck. The car
# stands at its buffer-stop end, nose to a double-deck car carrier whose upper
# deck is let down as a ramp, and leaves by driving up it. The north side (the
# car's left) is a timber screen with the posters and, at the head of the dock,
# the announcer's booth; the south side is open to the siding and the scrub.

const CREAM := Color("#e8dcc0")
const MAROON := Color("#7a2f36")
const MAROON_DARK := Color("#4f1f26")
const IRON := Color("#3a3536")
const GALVANISED := Color("#a7b0b2")
const BRICK := Color("#9a5a44")
const WORN_BRICK := Color("#bb927f")
const MORTAR := Color("#5c463c")
const COPING := Color("#c9c0ae")
const AMBER := Color("#e6b055")
const VINE := Color(0.24, 0.48, 0.2)
const BRASS := Color("#d0a23c")
const RUSTED := Color("#8a4a30")
const HALF_PI := PI * 0.5

const DOCK := 1.15 # the platform stands this far above the rails' ground
const HALF_WIDTH := 6.0
const WEST_END := -17.0
const DOCK_END := 4.2
const CANOPY_EAST := 13.4
const EAVES := 4.6
const RIDGE := 7.0
const BAYS: Array[float] = [-17.0, -12.0, -7.0, -2.0, 3.0, 8.0, 13.0] # where the columns stand, along Z
const WEST_RAMP := 7.0 # the way up onto the dock from the forest
const FLAP_FOOT := 4.0
const FLAP_TOP := 10.4
const UPPER_DECK := 2.05
const WAGON_LENGTH := 20.0
const WAGON_HALF_WIDTH := 1.45
const BOOTH_FACE := -3.5 # the X of the booth's side toward the car
const BOOTH_FROM := 0.3
const BOOTH_TO := 4.0
const BOOTH_HEIGHT := 2.6

var _train: GarageWall # the wagons, which go when the camera is ahead of the car
var _south: GarageWall


func _build() -> void:
	# From behind and to the right: the car, the ramp ahead of it, the booth.
	camera_home = {"yaw_deg": 142.0, "tilt_deg": 9.0, "distance": 9.2}
	camera_limits = {"min_distance": 5.6, "max_distance": 11.5, "min_tilt_deg": 4.0, "max_tilt_deg": 55.0}
	car_entry = Vector3(0.0, 0.0, WEST_END - 17.0)
	car_exit = Vector3(0.0, 0.0, FLAP_FOOT + WAGON_LENGTH - 1.0)

	# The sun is up over the line, to the right: it comes down through the
	# glazing bars and lays their grid across the car.
	outside("highway", {"sun_yaw_deg": 62.0, "sun_elevation_deg": 47.0})
	sun.light_color = sun.light_color.lerp(AMBER, 0.3)
	(get_node("Land") as Node3D).position.y = -DOCK - GROUND_DROP
	ambience(Color(0.37, 0.31, 0.26))

	_platform()
	_canopy()
	_north_screen()
	_booth()
	_south_side()
	_train = open_side(Vector2(-HALF_WIDTH, 5.6), Vector2(HALF_WIDTH, 5.6), 4.0)
	_hold(_train, _wagons())
	_hold(_train, signboard("MOTORAIL", {"height": 0.3, "board": MAROON, "ink": CREAM}), Vector3(WAGON_HALF_WIDTH + 0.08, UPPER_DECK + 0.62, 12.6), 90.0)
	for z: float in [8.0, 13.0]:
		_hold(_train, _column(EAVES + DOCK), Vector3(-HALF_WIDTH, -DOCK, z))
	_lights()
	_line_east()
	_forest_west()


# The car follows the ground of the place: up the ramp from the forest, along
# the dock, and up the let-down deck onto the wagon.
func car_moved(car: Node3D, at: Vector3) -> void:
	var front := _ground_at(at.z + CarBody.AXLE_FRONT)
	var rear := _ground_at(at.z - CarBody.AXLE_REAR)
	car.position.y = lerpf(rear, front, CarBody.AXLE_REAR / CarBody.WHEELBASE)
	car.rotation.x = atan2(front - rear, CarBody.WHEELBASE)


func _ground_at(z: float) -> float:
	if z < WEST_END:
		return lerpf(0.0, -DOCK, clampf((WEST_END - z) / WEST_RAMP, 0.0, 1.0))
	return lerpf(0.0, UPPER_DECK, clampf((z - FLAP_FOOT) / (FLAP_TOP - FLAP_FOOT), 0.0, 1.0))


# Puts something of the garage's own making, built in garage space, in the
# keeping of a cutaway, so that it dissolves with it.
func _hold(keeper: GarageWall, thing: Variant, at: Vector3 = Vector3.ZERO, yaw_deg: float = 0.0) -> Node3D:
	var node := as_node(thing, interior)
	keeper.add_child(node)
	node.position = to_godot(at)
	node.rotation.y = -deg_to_rad(yaw_deg)
	keeper.adopt(node)
	return node


# --- The dock ---------------------------------------------------------------

# Herringbone brick, worn pale in two tracks by eighty years of tyres.
func _platform() -> void:
	var depth := DOCK_END - WEST_END
	var middle := (DOCK_END + WEST_END) * 0.5
	floor_slab(Vector2(0.0, middle), Vector2(HALF_WIDTH * 2.0 + 0.5, depth), MORTAR, {"thickness": DOCK + 0.3, "style": "plain"})
	var kit := ModelKit.new()
	var cell := 0.3
	var columns := int((HALF_WIDTH * 2.0 - 0.6) / cell)
	var rows := int((depth - 0.5) / cell)
	var corner := Vector3(-float(columns) * cell * 0.5, 0.0, WEST_END + 0.05)
	for row in rows:
		for column in columns:
			var bond := posmod(column - row, 4)
			if bond != 0 and bond != 3:
				continue
			var lying := bond == 0 # along X, two cells wide; the others run along Z
			if (lying and column + 1 >= columns) or (not lying and row + 1 >= rows):
				continue
			var at := corner + Vector3((float(column) + (1.0 if lying else 0.5)) * cell, 0.007, (float(row) + (0.5 if lying else 1.0)) * cell)
			var pick := row * 131 + column * 17
			var tone := BRICK.darkened(0.22 * SimMath.hash2(pick, 3)).lightened(0.1 * SimMath.hash2(pick, 5))
			var wear := 1.0 - clampf((absf(absf(at.x) - CarBody.HALF_TRACK) - 0.12) / 0.3, 0.0, 1.0)
			tone = tone.lerp(WORN_BRICK, wear * (0.55 + 0.35 * SimMath.hash2(pick, 7)))
			kit.box(Vector3(cell * 2.0 - 0.03, 0.014, cell - 0.03) if lying else Vector3(cell - 0.03, 0.014, cell * 2.0 - 0.03), at, tone)
	# The stone edge and its white line, along the open side and the dock end.
	kit.box(Vector3(0.55, 0.05, depth), Vector3(HALF_WIDTH - 0.02, 0.0, middle), COPING)
	kit.box(Vector3(0.12, 0.054, depth), Vector3(HALF_WIDTH - 0.42, 0.0, middle), Palette.PAPER)
	kit.box(Vector3(HALF_WIDTH * 2.0 + 0.5, 0.05, 0.5), Vector3(0.0, 0.0, DOCK_END - 0.2), COPING)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(2.6, 0.054, 0.14), Vector3(side * 3.6, 0.0, DOCK_END - 0.55), Palette.RAIDER_YELLOW)
	# The buffer beam on the dock's face, which is where the line stops.
	kit.box(Vector3(3.4, 0.5, 0.2), Vector3(0.0, -0.45, DOCK_END + 0.1), Palette.CAR_STRIPE.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.42, 0.42, 0.1, 9, Vector3(side * 0.95, -0.45, DOCK_END + 0.25), IRON, Vector3(HALF_PI, 0.0, 0.0))
	# The way up from the forest floor.
	var slope := atan2(DOCK, WEST_RAMP)
	var run := sqrt(WEST_RAMP * WEST_RAMP + DOCK * DOCK)
	kit.box(Vector3(5.4, 0.3, run), Vector3(0.0, -DOCK * 0.5 - 0.15, WEST_END - WEST_RAMP * 0.5), BRICK.darkened(0.2), Vector3(-slope, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 0.5, run), Vector3(side * 2.7, -DOCK * 0.5, WEST_END - WEST_RAMP * 0.5), COPING.darkened(0.15), Vector3(-slope, 0.0, 0.0))
	put(kit.build(), Vector3.ZERO)


# A slender cast-iron column with a collar and a spreading head. Its origin is
# its foot.
func _column(height: float) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.34, 0.5, 0.34), Vector3(0.0, 0.25, 0.0), MAROON_DARK)
	kit.cylinder(0.15, 0.2, height - 0.5, 8, Vector3(0.0, 0.25 + height * 0.5, 0.0), CREAM.darkened(0.08))
	kit.cylinder(0.26, 0.26, 0.08, 8, Vector3(0.0, 1.45, 0.0), MAROON)
	kit.cylinder(0.4, 0.17, 0.3, 8, Vector3(0.0, height - 0.17, 0.0), MAROON)
	# Where the paint has come off.
	kit.cylinder(0.172, 0.19, 0.6, 8, Vector3(0.0, 2.3, 0.0), IRON.lightened(0.15))
	return kit.build()


# The canopy: a rib on every pair of columns, purlins, glazing bars a metre
# apart, and the wired glass that is left. The iron keeps the sun off; the
# glass does not.
func _canopy() -> void:
	var iron := ModelKit.new()
	var slope := atan2(RIDGE - EAVES, HALF_WIDTH + 0.2)
	var rafter := sqrt(pow(HALF_WIDTH + 0.2, 2.0) + pow(RIDGE - EAVES, 2.0))
	var length := CANOPY_EAST - WEST_END + 1.0
	var middle := (CANOPY_EAST + WEST_END) * 0.5
	for z in BAYS:
		for side: float in [-1.0, 1.0]:
			iron.box(Vector3(rafter, 0.24, 0.16), Vector3(side * (HALF_WIDTH + 0.2) * 0.5, (EAVES + RIDGE) * 0.5 - 0.12, z), MAROON, Vector3(0.0, 0.0, -side * slope))
			# The bracket that carries it off the column, and the ring in its corner.
			iron.box(Vector3(1.9, 0.09, 0.09), Vector3(side * (HALF_WIDTH - 0.85), EAVES - 0.5, z), MAROON_DARK, Vector3(0.0, 0.0, -side * 0.75))
			iron.cylinder(0.46, 0.46, 0.06, 10, Vector3(side * (HALF_WIDTH - 0.55), EAVES - 0.12, z), CREAM.darkened(0.15), Vector3(HALF_PI, 0.0, 0.0))
		iron.box(Vector3(5.0, 0.08, 0.08), Vector3(0.0, RIDGE - 1.05, z), MAROON_DARK)
		iron.box(Vector3(0.08, 0.9, 0.08), Vector3(0.0, RIDGE - 0.6, z), MAROON_DARK)
	for side: float in [-1.0, 1.0]:
		iron.box(Vector3(0.24, 0.22, length), Vector3(side * (HALF_WIDTH + 0.2), EAVES, middle), MAROON)
		for purlin in 5:
			var along := float(purlin + 1) / 6.0
			iron.box(Vector3(0.16, 0.12, length), Vector3(side * (HALF_WIDTH + 0.2) * (1.0 - along), lerpf(EAVES, RIDGE, along) + 0.04, middle), CREAM.darkened(0.2))
		for bar in int(length):
			iron.box(Vector3(rafter, 0.09, 0.14), Vector3(side * (HALF_WIDTH + 0.2) * 0.5, (EAVES + RIDGE) * 0.5 + 0.06, WEST_END - 0.5 + float(bar) + 0.5), CREAM.darkened(0.2), Vector3(0.0, 0.0, -side * slope))
	iron.box(Vector3(0.2, 0.2, length), Vector3(0.0, RIDGE + 0.05, middle), MAROON)
	piece(iron.build(), Vector3(0.0, EAVES + 0.5, 0.0), Vector3.DOWN)

	# The panes: amber with age, fewer toward the west end.
	var glass := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		for bar in int(length):
			var z := WEST_END - 0.5 + float(bar) + 1.0
			var kept := lerpf(0.28, 0.72, clampf((z - WEST_END) / 12.0, 0.0, 1.0))
			for pane in 6:
				var pick := bar * 13 + pane * 7 + (0 if side < 0.0 else 500)
				if SimMath.hash2(pick, 21) > kept:
					continue
				var along := (float(pane) + 0.5) / 6.0
				var tone := AMBER.lerp(Color("#f3e2b4"), 0.6 * SimMath.hash2(pick, 23)).darkened(0.25 * SimMath.hash2(pick, 25))
				glass.box(Vector3(rafter / 6.0 - 0.12, 0.02, 0.87), Vector3(side * (HALF_WIDTH + 0.2) * (1.0 - along), lerpf(EAVES, RIDGE, along) + 0.1, z), Garage.glow(tone, 0.3 + 0.2 * SimMath.hash2(pick, 27)), Vector3(0.0, 0.0, -side * slope))
	# The panes let the sun through, so they are held by a plane with no mesh of
	# its own, which would keep a shadow.
	var panes := _hold(piece(null, Vector3(0.0, EAVES + 0.5, 0.0), Vector3.DOWN), glass.build())
	if panes is GeometryInstance3D:
		(panes as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# The vines: along the ribs of the west end, and down through the gaps.
	var vines := ModelKit.new()
	for i in 46:
		var z := WEST_END - 0.4 + 6.4 * SimMath.hash2(i, 31) * SimMath.hash2(i, 37)
		var x := (SimMath.hash2(i, 33) * 2.0 - 1.0) * (HALF_WIDTH - 0.2)
		var top := lerpf(RIDGE, EAVES, absf(x) / (HALF_WIDTH + 0.2)) - 0.05
		var fall := 0.6 + 3.0 * SimMath.hash2(i, 35) * (1.0 - (z - WEST_END) / 7.0)
		var tone := VINE.darkened(0.3 * SimMath.hash2(i, 39)).lightened(0.2 * SimMath.hash2(i, 41))
		vines.box(Vector3(0.05, fall, 0.05), Vector3(x, top - fall * 0.5, z), tone.darkened(0.2), Vector3((SimMath.hash2(i, 43) - 0.5) * 0.12, 0.0, (SimMath.hash2(i, 45) - 0.5) * 0.12))
		vines.blob(0.26, Vector3(x, top - fall, z), tone, Vector3(1.0, 1.25, 1.0), 0.4, i)
		vines.blob(0.34, Vector3(x + 0.2, top - 0.1, z + 0.15), tone.lightened(0.08), Vector3(1.5, 0.5, 1.4), 0.4, i + 60)
	for side: float in [-1.0, 1.0]:
		for z: float in [-17.0, -12.0]:
			vines.box(Vector3(rafter * 0.9, 0.1, 0.1), Vector3(side * (HALF_WIDTH + 0.2) * 0.5, (EAVES + RIDGE) * 0.5 - 0.3, z + 0.12), VINE.darkened(0.3), Vector3(0.0, 0.0, -side * slope))
	piece(vines.build(), Vector3(0.0, EAVES + 0.5, 0.0), Vector3.DOWN)


# --- The north side -----------------------------------------------------------

# A timber screen under the eaves: the posters in a row, the departures board,
# and the pegs for the chocks and straps.
func _north_screen() -> void:
	var screen := wall(Vector2(-HALF_WIDTH, WEST_END), Vector2(-HALF_WIDTH, DOCK_END), 3.3, CREAM, {
		"style": "planks", "dado": MAROON, "dado_height": 1.1, "trim": MAROON_DARK,
	})
	walls["left"] = screen
	for z in BAYS:
		if z < DOCK_END:
			screen.mount(_column(EAVES), z - WEST_END, 0.0, 0.2)
	screen.mount(ModelKit.new().box(Vector3(screen.length, 0.12, 0.2), Vector3(0.0, 0.0, 0.1), MAROON_DARK).build(), screen.length * 0.5, 3.3)
	for i in 4:
		screen.mount(_poster(i), 3.6 + 1.65 * float(i), 2.0, 0.02)
	screen.mount(_bench(), 11.4, 0.0, 0.32)
	screen.mount(_departures(), 13.3, 2.3, 0.03)
	screen.mount(_peg_rail(), 16.2, 1.75, 0.02)
	screen.mount(_trolley(true), 9.9, 0.0, 0.75, 8.0)
	screen.mount(_trolley(false), 2.2, 0.0, 0.8, -14.0)
	# The vine has the west end of it.
	var creeper := ModelKit.new()
	for i in 22:
		var u := 3.0 * SimMath.hash2(i, 51) * SimMath.hash2(i, 57)
		var v := 0.3 + 2.9 * SimMath.hash2(i, 53)
		creeper.blob(0.3, Vector3(-u, v, 0.08), VINE.darkened(0.25 * SimMath.hash2(i, 55)), Vector3(1.2, 1.0, 0.35), 0.4, i)
	screen.mount(creeper.build(), 0.0, 0.0)


# An enamel holiday poster, sun-bleached. Wall; 1.2 wide, 1.7 high.
func _poster(which: int) -> Node3D:
	var node := Node3D.new()
	var kit := ModelKit.new()
	var sky := Color("#bcd9e6")
	var sea := Color("#8fbfd2")
	var sand := Color("#ecd9b0")
	var pink := Color("#eeb9b4")
	kit.box(Vector3(1.2, 1.7, 0.03), Vector3(0.0, 0.0, 0.015), CREAM.lightened(0.2))
	for edge: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 1.76, 0.05), Vector3(edge * 0.6, 0.0, 0.025), MAROON_DARK)
		kit.box(Vector3(1.25, 0.05, 0.05), Vector3(0.0, edge * 0.85, 0.025), MAROON_DARK)
	var caption := ""
	match which:
		0: # a beach
			kit.box(Vector3(1.08, 0.7, 0.034), Vector3(0.0, 0.36, 0.017), sky)
			kit.box(Vector3(1.08, 0.3, 0.036), Vector3(0.0, -0.06, 0.018), sea)
			kit.box(Vector3(1.08, 0.34, 0.038), Vector3(0.0, -0.36, 0.019), sand)
			kit.cylinder(0.3, 0.3, 0.036, 12, Vector3(-0.25, 0.42, 0.02), Color("#f3d98a"), Vector3(HALF_PI, 0.0, 0.0))
			kit.box(Vector3(0.26, 0.1, 0.04), Vector3(0.2, -0.3, 0.02), pink)
			kit.box(Vector3(0.02, 0.26, 0.04), Vector3(0.2, -0.2, 0.02), MAROON)
			caption = "THE SANDS"
		1: # a pier
			kit.box(Vector3(1.08, 0.74, 0.034), Vector3(0.0, 0.34, 0.017), pink)
			kit.box(Vector3(1.08, 0.6, 0.036), Vector3(0.0, -0.24, 0.018), sea)
			kit.box(Vector3(0.9, 0.06, 0.04), Vector3(0.09, 0.0, 0.02), MAROON_DARK.lightened(0.2))
			for leg in 5:
				kit.box(Vector3(0.03, 0.3, 0.04), Vector3(0.45 - 0.2 * float(leg), -0.16, 0.02), MAROON_DARK.lightened(0.2))
			kit.box(Vector3(0.22, 0.16, 0.04), Vector3(-0.3, 0.1, 0.02), CREAM)
			caption = "THE PIER"
		2: # a lighthouse
			kit.box(Vector3(1.08, 1.34, 0.034), Vector3(0.0, 0.05, 0.017), sky.lerp(pink, 0.3))
			kit.box(Vector3(1.08, 0.3, 0.036), Vector3(0.0, -0.47, 0.018), sea)
			kit.box(Vector3(0.2, 0.86, 0.04), Vector3(-0.1, -0.02, 0.02), Color.WHITE)
			for band in 2:
				kit.box(Vector3(0.21, 0.16, 0.042), Vector3(-0.1, -0.2 + 0.36 * float(band), 0.021), Color("#d9817a"))
			kit.box(Vector3(0.14, 0.12, 0.042), Vector3(-0.1, 0.46, 0.021), Color("#f3d98a"))
			kit.box(Vector3(0.5, 0.14, 0.04), Vector3(-0.1, -0.44, 0.02), Color("#a69a8c"))
			caption = "THE LIGHT"
		_:
			kit.box(Vector3(1.08, 1.34, 0.034), Vector3(0.0, 0.05, 0.017), pink.lerp(CREAM, 0.4))
			kit.box(Vector3(0.9, 0.3, 0.04), Vector3(0.0, -0.3, 0.02), sea)
			kit.box(Vector3(0.5, 0.14, 0.044), Vector3(0.05, -0.2, 0.022), MAROON)
			node.add_child(_lettering("TAKE\nTHE CAR.", 0.17, MAROON, Vector3(0.0, 0.38, 0.045)))
			caption = "LEAVE THE DRIVING."
	var board := MeshInstance3D.new()
	board.mesh = kit.build()
	node.add_child(board)
	node.add_child(_lettering(caption, 0.1 if which < 3 else 0.075, MAROON_DARK, Vector3(0.0, -0.74, 0.04)))
	return node


# The split-flap board: one destination and no time.
func _departures() -> Node3D:
	var node := Node3D.new()
	var kit := ModelKit.new()
	var flap := Color("#1d1b1c")
	kit.box(Vector3(2.7, 1.45, 0.14), Vector3(0.0, 0.0, 0.07), IRON)
	kit.box(Vector3(2.9, 0.1, 0.3), Vector3(0.0, 0.77, 0.15), MAROON_DARK)
	for row in 4:
		var y := 0.3 - 0.3 * float(row)
		for column in 13:
			if column == 9:
				continue
			kit.box(Vector3(0.17, 0.24, 0.02), Vector3(1.14 - 0.19 * float(column), y, 0.15), flap.lightened(0.05 * SimMath.hash2(row * 13 + column, 61)))
			kit.box(Vector3(0.17, 0.008, 0.024), Vector3(1.14 - 0.19 * float(column), y, 0.15), IRON.lightened(0.1))
	var board := MeshInstance3D.new()
	board.mesh = kit.build()
	node.add_child(board)
	node.add_child(_lettering("DEPARTURES", 0.13, CREAM, Vector3(0.0, 0.58, 0.15)))
	var destination := "THE COAST"
	for i in destination.length():
		if destination[i] != " ":
			node.add_child(_lettering(destination[i], 0.19, CREAM, Vector3(1.14 - 0.19 * float(i), 0.3, 0.165)))
	return node


# Pegs for the loading gear: wheel chocks, and ratchet straps in coils.
func _peg_rail() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(2.4, 0.1, 0.04), Vector3(0.0, 0.0, 0.02), MAROON_DARK)
	var straps: Array[Color] = [Palette.CAR_STRIPE_ALT, Color("#3f78a8"), Palette.CAR_STRIPE, Palette.CAR_STRIPE_ALT]
	for i in 8:
		var x := 1.05 - 0.3 * float(i)
		kit.box(Vector3(0.03, 0.03, 0.12), Vector3(x, 0.0, 0.08), IRON)
		if i < 4:
			# A chock: a wedge, near enough, on its rope.
			kit.box(Vector3(0.02, 0.22, 0.02), Vector3(x, -0.12, 0.1), Palette.ROPE)
			kit.box(Vector3(0.2, 0.2, 0.16), Vector3(x, -0.32, 0.1), Palette.RAIDER_YELLOW, Vector3(0.0, 0.0, PI * 0.25))
			kit.box(Vector3(0.3, 0.07, 0.17), Vector3(x, -0.44, 0.1), Palette.RAIDER_YELLOW.darkened(0.15))
		else:
			var strap := straps[i - 4]
			kit.cylinder(0.34, 0.34, 0.07, 10, Vector3(x, -0.2, 0.09), strap, Vector3(HALF_PI, 0.0, 0.0))
			kit.cylinder(0.16, 0.16, 0.08, 8, Vector3(x, -0.2, 0.09), MAROON_DARK, Vector3(HALF_PI, 0.0, 0.0))
			kit.box(Vector3(0.05, 0.4 + 0.2 * SimMath.hash2(i, 71), 0.015), Vector3(x + 0.12, -0.5, 0.09), strap.darkened(0.1))
			kit.box(Vector3(0.08, 0.1, 0.03), Vector3(x + 0.12, -0.74, 0.09), GALVANISED)
	return kit.build()


# A platform bench: slats on cast ends. 1.8 wide, 0.55 deep.
func _bench() -> ArrayMesh:
	var kit := ModelKit.new()
	for x: float in [-0.8, 0.8]:
		kit.box(Vector3(0.08, 0.45, 0.5), Vector3(x, 0.225, 0.0), MAROON_DARK)
		kit.box(Vector3(0.08, 0.5, 0.08), Vector3(x, 0.7, -0.22), MAROON_DARK)
	for slat in 4:
		kit.box(Vector3(1.8, 0.04, 0.1), Vector3(0.0, 0.47, -0.18 + 0.12 * float(slat)), CREAM.darkened(0.1 + 0.06 * float(slat % 2)))
	for slat in 2:
		kit.box(Vector3(1.8, 0.11, 0.035), Vector3(0.0, 0.68 + 0.15 * float(slat), -0.24), CREAM.darkened(0.12))
	return kit.build()


# A luggage trolley: a deck on four wheels with a hooped handle, and on one of
# them the cases nobody came back for. 1.5 long (along X), 0.8 wide.
func _trolley(loaded: bool) -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(1.5, 0.07, 0.8), Vector3(0.0, 0.36, 0.0), Palette.DEAD_WOOD.lightened(0.1))
	for x: float in [-0.55, 0.55]:
		for z: float in [-0.34, 0.34]:
			kit.cylinder(0.3, 0.3, 0.07, 9, Vector3(x, 0.15, z), IRON, Vector3(HALF_PI, 0.0, 0.0))
	for z: float in [-0.36, 0.36]:
		kit.box(Vector3(0.05, 0.85, 0.05), Vector3(-0.72, 0.8, z), MAROON)
	kit.box(Vector3(0.05, 0.05, 0.77), Vector3(-0.72, 1.22, 0.0), MAROON)
	if loaded:
		kit.box(Vector3(0.7, 0.42, 0.5), Vector3(-0.2, 0.61, 0.0), Color("#6b4a32"))
		kit.box(Vector3(0.72, 0.04, 0.52), Vector3(-0.2, 0.61, 0.0), BRASS.darkened(0.2))
		kit.box(Vector3(0.5, 0.3, 0.4), Vector3(-0.22, 0.97, 0.02), Color("#3f6f78"), Vector3(0.0, 0.2, 0.0))
		kit.box(Vector3(0.36, 0.5, 0.22), Vector3(0.42, 0.65, 0.1), MAROON.lightened(0.1), Vector3(0.0, -0.3, 0.0))
		kit.cylinder(0.3, 0.3, 0.2, 9, Vector3(0.4, 0.5, -0.22), CREAM) # a hat box
	return kit.build()


# The announcer's box at the head of the dock: timber, a sliding window with a
# counter, the Lost Property shelves on the outside of it, and the horn
# loudspeaker on the roof. It goes when the camera comes round behind it.
func _booth() -> void:
	var corner := open_side(Vector2(-HALF_WIDTH - 0.2, BOOTH_FROM - 0.2), Vector2(BOOTH_FACE + 0.7, BOOTH_TO + 0.4), 3.6)
	var kit := ModelKit.new()
	var back := -HALF_WIDTH + 0.1
	var wide := BOOTH_FACE - back
	var deep := BOOTH_TO - BOOTH_FROM
	var x := (BOOTH_FACE + back) * 0.5
	var z := (BOOTH_TO + BOOTH_FROM) * 0.5
	var window_from := 2.45
	var window_to := 3.7
	var sill := 1.05
	var head := 2.1
	var dark := Color("#2c2220")
	# The room inside, which is all the window shows of it.
	kit.box(Vector3(wide - 0.1, BOOTH_HEIGHT - 0.1, deep - 0.1), Vector3(x, BOOTH_HEIGHT * 0.5, z), dark)
	# The side toward the car, in boards, round the window.
	var plank := 0.2
	for i in int(deep / plank):
		var at := BOOTH_FROM + plank * (float(i) + 0.5)
		var tone := 0.07 * float(i % 2) + 0.05 * SimMath.hash2(i, 81)
		var in_window := at > window_from and at < window_to
		kit.box(Vector3(0.06, sill, plank - 0.012), Vector3(BOOTH_FACE, sill * 0.5, at), MAROON.darkened(tone))
		kit.box(Vector3(0.06, BOOTH_HEIGHT - head, plank - 0.012), Vector3(BOOTH_FACE, (BOOTH_HEIGHT + head) * 0.5, at), CREAM.darkened(tone))
		if not in_window:
			kit.box(Vector3(0.06, head - sill, plank - 0.012), Vector3(BOOTH_FACE, (head + sill) * 0.5, at), CREAM.darkened(tone))
	for i in int(wide / plank):
		var at := back + plank * (float(i) + 0.5)
		var tone := 0.07 * float(i % 2) + 0.05 * SimMath.hash2(i, 83)
		for end: float in [BOOTH_FROM, BOOTH_TO]:
			kit.box(Vector3(plank - 0.012, 1.05, 0.06), Vector3(at, 0.525, end), MAROON.darkened(tone))
			kit.box(Vector3(plank - 0.012, BOOTH_HEIGHT - 1.05, 0.06), Vector3(at, (BOOTH_HEIGHT + 1.05) * 0.5, end), CREAM.darkened(tone))
	# The window frame, the sliding sash pushed half back, the counter.
	var middle := (window_from + window_to) * 0.5
	for edge: float in [window_from, window_to]:
		kit.box(Vector3(0.1, head - sill + 0.1, 0.08), Vector3(BOOTH_FACE + 0.02, (head + sill) * 0.5, edge), MAROON_DARK)
	kit.box(Vector3(0.1, 0.08, window_to - window_from + 0.1), Vector3(BOOTH_FACE + 0.02, head, middle), MAROON_DARK)
	kit.box(Vector3(0.03, head - sill, 0.6), Vector3(BOOTH_FACE - 0.03, (head + sill) * 0.5, window_to - 0.3), Garage.glow(Color("#f0d9a0"), 0.35))
	kit.box(Vector3(0.05, head - sill, 0.05), Vector3(BOOTH_FACE - 0.03, (head + sill) * 0.5, window_to - 0.6), MAROON_DARK)
	kit.box(Vector3(0.42, 0.06, window_to - window_from + 0.3), Vector3(BOOTH_FACE + 0.14, sill, middle), Palette.DEAD_WOOD.lightened(0.15))
	# Her bulb.
	kit.blob(0.09, Vector3(x + 0.3, 2.15, middle), Garage.glow(Color(1.0, 0.8, 0.5), 0.9), Vector3.ONE, 0.05, 2)
	kit.box(Vector3(0.015, 0.4, 0.015), Vector3(x + 0.3, 2.38, middle), dark)
	# On the counter: the stalk microphone, the hand bell, and the telegraph
	# sounder under its tea cosy with the wire coming out of the back.
	var counter := Vector3(BOOTH_FACE + 0.16, sill + 0.03, 0.0)
	kit.box(Vector3(0.16, 0.05, 0.16), counter + Vector3(0.04, 0.025, middle + 0.05), IRON)
	kit.box(Vector3(0.025, 0.3, 0.025), counter + Vector3(0.04, 0.2, middle + 0.05), GALVANISED)
	kit.box(Vector3(0.09, 0.11, 0.07), counter + Vector3(0.06, 0.38, middle + 0.05), GALVANISED.darkened(0.3))
	kit.cylinder(0.04, 0.15, 0.13, 8, counter + Vector3(0.06, 0.065, window_to - 0.2), BRASS)
	kit.box(Vector3(0.03, 0.11, 0.03), counter + Vector3(0.06, 0.18, window_to - 0.2), Palette.DEAD_WOOD.darkened(0.2))
	for band in 3:
		kit.blob(0.15 - 0.03 * float(band), counter + Vector3(0.0, 0.06 + 0.07 * float(band), window_from + 0.22), MAROON.lightened(0.1) if band % 2 == 0 else CREAM, Vector3(1.0, 0.6, 1.0), 0.12, band + 4)
	kit.blob(0.035, counter + Vector3(0.0, 0.25, window_from + 0.22), CREAM, Vector3.ONE, 0.1, 9)
	kit.box(Vector3(0.012, 0.012, 0.5), counter + Vector3(-0.05, 0.02, window_from - 0.05), dark)
	# The roof, and the horn on it, pointed down the platform.
	kit.box(Vector3(wide + 0.5, 0.12, deep + 0.5), Vector3(x + 0.1, BOOTH_HEIGHT + 0.06, z), MAROON_DARK)
	kit.box(Vector3(0.08, 0.34, deep + 0.4), Vector3(BOOTH_FACE + 0.32, BOOTH_HEIGHT - 0.1, z), MAROON)
	kit.box(Vector3(0.1, 0.5, 0.1), Vector3(x + 0.5, BOOTH_HEIGHT + 0.37, BOOTH_FROM + 0.5), IRON)
	kit.cylinder(0.14, 0.8, 0.75, 10, Vector3(x + 0.5, BOOTH_HEIGHT + 0.7, BOOTH_FROM + 0.2), Color("#8a9a8c"), Vector3(HALF_PI + 0.15, 0.0, 0.0))
	kit.cylinder(0.3, 0.14, 0.3, 8, Vector3(x + 0.5, BOOTH_HEIGHT + 0.63, BOOTH_FROM + 0.72), Color("#6f7d70"), Vector3(HALF_PI + 0.15, 0.0, 0.0))
	_lost_property(kit, BOOTH_FROM + 0.25, window_from - 0.3)
	_hold(corner, kit.build())
	_hold(corner, signboard("VINE END", {"height": 0.2, "board": MAROON, "ink": CREAM, "pad": 0.05}), Vector3(BOOTH_FACE + 0.37, BOOTH_HEIGHT - 0.1, middle - 0.2), 90.0)
	_hold(corner, signboard("LOST PROPERTY", {"height": 0.12, "board": CREAM.lightened(0.15), "ink": MAROON_DARK, "pad": 0.05}), Vector3(BOOTH_FACE + 0.04, 2.3, (BOOTH_FROM + window_from) * 0.5), 90.0)


# Three shelves on the booth's side, between `from` and `to` along Z, full and
# tagged: a child's bucket, a thermos, single gloves, a steering-wheel cover,
# a pair of sunglasses.
func _lost_property(kit: ModelKit, from: float, to: float) -> void:
	var out := BOOTH_FACE + 0.19
	var tag := Palette.PAPER
	var shelves: Array[float] = [0.62, 1.15, 1.68]
	for y in shelves:
		kit.box(Vector3(0.34, 0.04, to - from), Vector3(out, y, (from + to) * 0.5), Palette.DEAD_WOOD.lightened(0.12))
	for end: float in [from, to]:
		kit.box(Vector3(0.34, 1.5, 0.04), Vector3(out, 1.2, end), Palette.DEAD_WOOD)
	var low := shelves[0] + 0.02
	var mid := shelves[1] + 0.02
	var high := shelves[2] + 0.02
	# Bottom: a suitcase, the bucket and spade, a folded rug.
	kit.box(Vector3(0.24, 0.36, 0.5), Vector3(out, low + 0.18, from + 0.35), Color("#5f7f6a"))
	kit.cylinder(0.26, 0.2, 0.22, 8, Vector3(out, low + 0.11, from + 0.9), Palette.CAR_STRIPE)
	kit.box(Vector3(0.03, 0.34, 0.03), Vector3(out + 0.02, low + 0.26, from + 0.92), Palette.RAIDER_YELLOW, Vector3(0.0, 0.0, 0.25))
	kit.box(Vector3(0.26, 0.14, 0.4), Vector3(out, low + 0.07, from + 1.42), Color("#a8663f"))
	kit.box(Vector3(0.265, 0.03, 0.4), Vector3(out, low + 0.07, from + 1.42), CREAM)
	# Middle: the thermos, three gloves that are not a pair, a camera, a bear.
	kit.cylinder(0.11, 0.11, 0.3, 8, Vector3(out, mid + 0.15, from + 0.2), Color("#3f6f78"))
	kit.cylinder(0.09, 0.11, 0.07, 8, Vector3(out, mid + 0.33, from + 0.2), GALVANISED)
	var gloves: Array[Color] = [Color("#c9473f"), Color("#3a3536"), Color("#e2c26a")]
	for i in gloves.size():
		kit.box(Vector3(0.2, 0.05, 0.11), Vector3(out + 0.02, mid + 0.025, from + 0.5 + 0.2 * float(i)), gloves[i], Vector3(0.0, 0.3 * float(i) - 0.3, 0.0))
	kit.box(Vector3(0.14, 0.12, 0.18), Vector3(out, mid + 0.06, from + 1.22), IRON)
	kit.cylinder(0.08, 0.08, 0.05, 7, Vector3(out + 0.09, mid + 0.06, from + 1.22), GALVANISED, Vector3(0.0, 0.0, HALF_PI))
	kit.blob(0.1, Vector3(out, mid + 0.1, from + 1.58), Color("#a9794a"), Vector3(1.0, 1.0, 1.0), 0.15, 6)
	kit.blob(0.07, Vector3(out, mid + 0.24, from + 1.58), Color("#a9794a"), Vector3.ONE, 0.15, 7)
	# Top: the steering-wheel cover, a hat, and at the end, the sunglasses.
	kit.cylinder(0.4, 0.4, 0.06, 12, Vector3(out - 0.05, high + 0.2, from + 0.3), Color("#b98a4a"), Vector3(0.0, 0.0, HALF_PI - 0.25))
	kit.cylinder(0.3, 0.3, 0.07, 10, Vector3(out - 0.05, high + 0.2, from + 0.3), Color("#2c2220"), Vector3(0.0, 0.0, HALF_PI - 0.25))
	kit.cylinder(0.34, 0.34, 0.02, 10, Vector3(out, high + 0.01, from + 0.85), Color("#e3d3a8"))
	kit.cylinder(0.18, 0.2, 0.11, 9, Vector3(out, high + 0.07, from + 0.85), Color("#e3d3a8"))
	kit.box(Vector3(0.03, 0.06, 0.1), Vector3(out + 0.1, high + 0.05, from + 1.4), IRON)
	kit.box(Vector3(0.03, 0.06, 0.1), Vector3(out + 0.1, high + 0.05, from + 1.53), IRON)
	kit.box(Vector3(0.03, 0.015, 0.05), Vector3(out + 0.1, high + 0.07, from + 1.465), BRASS)
	# A tag on a string on each.
	for i in 9:
		var y := shelves[i % 3]
		kit.box(Vector3(0.012, 0.11, 0.07), Vector3(out + 0.175, y - 0.08, from + 0.25 + (to - from - 0.5) * SimMath.hash2(i, 91)), tag)


# --- The south side -----------------------------------------------------------

# Open: columns, and a rail between them. They go when the camera is outside.
func _south_side() -> void:
	_south = open_side(Vector2(HALF_WIDTH, CANOPY_EAST), Vector2(HALF_WIDTH, WEST_END), EAVES)
	for z in BAYS:
		var on_dock := z < DOCK_END
		_hold(_south, _column(EAVES if on_dock else EAVES + DOCK), Vector3(HALF_WIDTH, 0.0 if on_dock else -DOCK, z))
	var rail := ModelKit.new()
	for bay in 4:
		var from := BAYS[bay] + 0.2
		var to := BAYS[bay + 1] - 0.2
		rail.box(Vector3(0.06, 0.06, to - from), Vector3(HALF_WIDTH, 1.0, (from + to) * 0.5), MAROON)
		rail.box(Vector3(0.05, 0.05, to - from), Vector3(HALF_WIDTH, 0.16, (from + to) * 0.5), MAROON)
		for bar in 12:
			rail.box(Vector3(0.03, 0.84, 0.03), Vector3(HALF_WIDTH, 0.58, lerpf(from, to, (float(bar) + 0.5) / 12.0)), CREAM.darkened(0.15))
	_hold(_south, rail.build())


# --- The train ----------------------------------------------------------------

# The car carrier at the dock with its upper deck let down, and a second
# coupled behind it.
func _wagons() -> ArrayMesh:
	var kit := ModelKit.new()
	_wagon(kit, FLAP_FOOT + 0.4, GALVANISED, MAROON, true)
	_wagon(kit, FLAP_FOOT + 0.4 + WAGON_LENGTH + 0.9, GALVANISED, MAROON, false)
	return kit.build()


# A double-deck car-carrying wagon standing on the rails, `from` being its
# west end. With `let_down`, the west end of its upper deck is a ramp to the dock.
func _wagon(kit: ModelKit, from: float, steel: Color, livery: Color, let_down: bool) -> void:
	var to := from + WAGON_LENGTH
	var middle := (from + to) * 0.5
	var upper_from := FLAP_TOP if let_down else from + 0.3
	# The underframe, the bogies and the buffers.
	kit.box(Vector3(2.5, 0.34, WAGON_LENGTH - 0.3), Vector3(0.0, -0.33, middle), IRON)
	kit.box(Vector3(WAGON_HALF_WIDTH * 2.0, 0.18, WAGON_LENGTH), Vector3(0.0, -0.11, middle), livery.darkened(0.15))
	for bogie: float in [from + 3.2, to - 3.2]:
		kit.box(Vector3(2.2, 0.3, 2.6), Vector3(0.0, -0.62, bogie), IRON.lightened(0.06))
		for axle: float in [-0.9, 0.9]:
			for side: float in [-1.0, 1.0]:
				kit.cylinder(0.84, 0.84, 0.14, 10, Vector3(side * CarBody.HALF_TRACK, -DOCK + 0.54, bogie + axle), IRON.darkened(0.2), Vector3(0.0, 0.0, HALF_PI))
	for end: float in [from - 0.12, to + 0.12]:
		for side: float in [-1.0, 1.0]:
			kit.cylinder(0.4, 0.4, 0.14, 9, Vector3(side * 0.95, -0.45, end), IRON.lightened(0.1), Vector3(HALF_PI, 0.0, 0.0))
	# The lower deck, in plates, level with the dock.
	var plates := 16
	for i in plates:
		var z := lerpf(from, to, (float(i) + 0.5) / float(plates))
		kit.box(Vector3(WAGON_HALF_WIDTH * 2.0 - 0.3, 0.03, WAGON_LENGTH / float(plates) - 0.03), Vector3(0.0, -0.015, z), steel.darkened(0.1 + 0.12 * SimMath.hash2(i, 101)))
	# The upper deck on its posts, with a rail along each side.
	for i in plates:
		var z := lerpf(from, to, (float(i) + 0.5) / float(plates))
		if z < upper_from:
			continue
		kit.box(Vector3(WAGON_HALF_WIDTH * 2.0 - 0.2, 0.1, WAGON_LENGTH / float(plates) - 0.03), Vector3(0.0, UPPER_DECK - 0.05, z), steel.lightened(0.1 * SimMath.hash2(i, 103)))
	for side: float in [-1.0, 1.0]:
		var x := side * (WAGON_HALF_WIDTH - 0.05)
		var posts := 9
		for i in posts:
			var z := lerpf(from + 0.25, to - 0.25, float(i) / float(posts - 1))
			kit.box(Vector3(0.1, UPPER_DECK + 0.55, 0.12), Vector3(x, (UPPER_DECK + 0.55) * 0.5, z), steel.darkened(0.2))
			if i < posts - 1 and i % 2 == 1:
				kit.box(Vector3(0.05, 0.05, 3.1), Vector3(x, UPPER_DECK * 0.5, z + 1.22), steel.darkened(0.3), Vector3(0.68 if i % 4 == 1 else -0.68, 0.0, 0.0))
		kit.box(Vector3(0.08, 0.1, to - upper_from), Vector3(x, UPPER_DECK + 0.5, (to + upper_from) * 0.5), livery)
		kit.box(Vector3(0.1, 0.16, to - upper_from), Vector3(x, UPPER_DECK + 0.02, (to + upper_from) * 0.5), livery.darkened(0.2))
		kit.box(Vector3(0.08, 0.14, WAGON_LENGTH), Vector3(x, 0.07, middle), livery)
	if not let_down:
		return
	# The let-down end of the upper deck: a plate with cleats, kerbs, and the
	# two chains it was lowered on.
	var rise := UPPER_DECK - 0.02
	var reach := FLAP_TOP - FLAP_FOOT
	var slope := atan2(rise, reach)
	var run := sqrt(reach * reach + rise * rise)
	var centre := Vector3(0.0, rise * 0.5 - 0.03, (FLAP_FOOT + FLAP_TOP) * 0.5)
	kit.box(Vector3(WAGON_HALF_WIDTH * 2.0 - 0.3, 0.09, run), centre, steel.lightened(0.05), Vector3(-slope, 0.0, 0.0))
	for cleat in 12:
		var along := (float(cleat) + 0.5) / 12.0
		kit.box(Vector3(WAGON_HALF_WIDTH * 2.0 - 0.6, 0.03, 0.06), Vector3(0.0, 0.03 + rise * along, FLAP_FOOT + reach * along), steel.darkened(0.25), Vector3(-slope, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, 0.16, run), centre + Vector3(side * (WAGON_HALF_WIDTH - 0.2), 0.1, 0.0), Palette.RAIDER_YELLOW, Vector3(-slope, 0.0, 0.0))
		var top := Vector3(side * (WAGON_HALF_WIDTH - 0.05), UPPER_DECK + 0.55, from + 2.7)
		var foot := Vector3(side * (WAGON_HALF_WIDTH - 0.2), 0.3, FLAP_FOOT + 0.9)
		var chain := top - foot
		var links := 16
		for link in links:
			kit.box(Vector3(0.04, 0.04, chain.length() / float(links) * 0.7), foot + chain * ((float(link) + 0.5) / float(links)), IRON.lightened(0.2), Vector3(-atan2(chain.y, chain.z), 0.0, 0.0))


# --- Light --------------------------------------------------------------------

func _lights() -> void:
	# The bulb in the booth, the green under the vines, the glass overhead, and
	# the sky coming in at the open side.
	lamp(Vector3(-4.3, 2.05, 3.1), Color(1.0, 0.76, 0.46), 1.7, 5.5)
	lamp(Vector3(0.0, 3.0, -13.0), Color(0.45, 0.85, 0.4), 1.5, 9.5)
	lamp(Vector3(0.0, 5.2, -1.0), AMBER, 0.9, 10.0)
	lamp(Vector3(4.6, 1.6, -1.5), Color(0.75, 0.86, 1.0), 0.55, 8.0)


# --- Outside -------------------------------------------------------------------

# East: the line, dead straight over scrub to a level crossing, with the
# signal off and a water tower. South: the siding, and what was left on it.
func _line_east() -> void:
	var ground := -DOCK
	var kit := ModelKit.new()
	var ballast := Color(0.5, 0.47, 0.44)
	for track: float in [0.0, 10.0]:
		var from := DOCK_END if track == 0.0 else -12.0
		kit.box(Vector3(3.6, 0.08, 170.0 - from), Vector3(track, ground - 0.01, (170.0 + from) * 0.5), ballast)
	# The siding's buffer stop.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 1.1, 0.14), Vector3(10.0 + side * 0.8, ground + 0.55, -11.2), IRON)
		kit.box(Vector3(0.12, 1.5, 0.12), Vector3(10.0 + side * 0.8, ground + 0.5, -11.9), IRON, Vector3(-0.7, 0.0, 0.0))
	kit.box(Vector3(2.2, 0.34, 0.2), Vector3(10.0, ground + 0.95, -11.1), Palette.CAR_STRIPE.darkened(0.1))
	# The level crossing: a road over the line, the gates up, the lamps dark.
	var crossing := 78.0
	kit.box(Vector3(90.0, 0.1, 7.0), Vector3(0.0, ground + 0.02, crossing), Color(0.24, 0.24, 0.27))
	kit.box(Vector3(90.0, 0.11, 0.16), Vector3(0.0, ground + 0.022, crossing), Color(0.95, 0.74, 0.2))
	for side: float in [-1.0, 1.0]:
		var x := side * 4.4
		kit.box(Vector3(0.3, 1.3, 0.3), Vector3(x, ground + 0.65, crossing - 4.2 * side), Palette.CONCRETE_DARK)
		for stripe in 7:
			kit.box(Vector3(0.14, 0.75, 0.1), Vector3(x, ground + 1.5 + 0.72 * float(stripe), crossing - 4.2 * side), Palette.CAR_STRIPE if stripe % 2 == 0 else Palette.PAPER)
		kit.box(Vector3(0.12, 3.4, 0.12), Vector3(x + side * 1.4, ground + 1.7, crossing - 4.6 * side), GALVANISED.darkened(0.3))
		kit.box(Vector3(1.5, 0.2, 0.06), Vector3(x + side * 1.4, ground + 3.1, crossing - 4.7 * side), Palette.PAPER, Vector3(0.0, 0.0, 0.5))
		kit.box(Vector3(1.5, 0.2, 0.06), Vector3(x + side * 1.4, ground + 3.1, crossing - 4.72 * side), Palette.PAPER, Vector3(0.0, 0.0, -0.5))
		for lens: float in [-0.3, 0.3]:
			kit.cylinder(0.3, 0.3, 0.1, 9, Vector3(x + side * 1.4 + lens, ground + 2.4, crossing - 4.7 * side), Color("#7a2a26"), Vector3(HALF_PI, 0.0, 0.0))
	# The semaphore: a lattice post, a ladder, and the arm raised.
	var post := Vector3(3.4, ground, 40.0)
	for leg: float in [-0.16, 0.16]:
		kit.box(Vector3(0.07, 7.2, 0.07), post + Vector3(leg, 3.6, 0.0), CREAM.darkened(0.15))
	for rung in 14:
		kit.box(Vector3(0.44, 0.04, 0.04), post + Vector3(0.0, 0.5 + 0.5 * float(rung), 0.0), CREAM.darkened(0.25), Vector3(0.0, 0.0, 0.6 if rung % 2 == 0 else -0.6))
	kit.box(Vector3(0.3, 0.5, 0.3), post + Vector3(0.0, 7.3, 0.0), IRON)
	kit.box(Vector3(1.7, 0.3, 0.06), post + Vector3(-0.75, 7.05, -0.15), Palette.CAR_STRIPE, Vector3(0.0, 0.0, -0.7))
	kit.box(Vector3(0.24, 0.32, 0.07), post + Vector3(-1.2, 7.44, -0.16), Palette.PAPER, Vector3(0.0, 0.0, -0.7))
	kit.cylinder(0.26, 0.26, 0.1, 8, post + Vector3(0.3, 6.7, -0.15), Color("#3f9a5a", 0.4), Vector3(HALF_PI, 0.0, 0.0))
	# The water tower.
	var tower := Vector3(-11.0, ground, 108.0)
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.6, 1.6]:
			kit.box(Vector3(0.24, 8.0, 0.24), tower + Vector3(x, 4.0, z), IRON.lightened(0.15))
	kit.cylinder(5.4, 5.4, 3.6, 12, tower + Vector3(0.0, 9.8, 0.0), RUSTED.lightened(0.15))
	kit.cylinder(0.6, 5.6, 1.0, 12, tower + Vector3(0.0, 12.1, 0.0), RUSTED.darkened(0.1))
	kit.box(Vector3(0.14, 6.0, 0.14), tower + Vector3(2.3, 5.0, 0.0), IRON.lightened(0.15))
	# The carriers left on the siding, gone to rust.
	_wagon_at_rest(kit, 10.0, -9.6)
	_wagon_at_rest(kit, 10.0, 11.6)
	put_outside(kit.build(), Vector3.ZERO)
	put_outside(GarageProps.rail_track(166.0, GALVANISED.darkened(0.25)), Vector3(0.0, ground + 0.02, DOCK_END))
	put_outside(GarageProps.rail_track(170.0, RUSTED, Palette.DEAD_WOOD.darkened(0.15)), Vector3(10.0, ground + 0.02, -11.0))

	scenery("spire", Vector3(16.0, ground, 138.0), 190.0, 1.0, "highway")
	scenery("deadTree", Vector3(-6.0, ground, 74.0), 0.0, 1.0, "suburban")
	scenery("spire", Vector3(-30.0, ground, 96.0), 80.0, 1.0, "suburban")
	scenery("spire", Vector3(26.0, ground, 92.0), 265.0, 1.0, "suburban")
	scenery("shrub", Vector3(4.2, ground, 22.0), 0.0, 1.2)
	scenery("shrub", Vector3(-5.0, ground, 31.0), 90.0, 1.4)
	scenery("shrub", Vector3(15.5, ground, 9.0), 40.0, 1.3)
	scenery("shrub", Vector3(7.6, ground, -4.0), 200.0, 1.1)
	scenery("shrub", Vector3(19.0, ground, -12.0), 120.0, 1.5)
	scenery("rockA", Vector3(17.0, ground, 2.0), 30.0, 1.1)
	scenery("rockB", Vector3(24.0, ground, 20.0), 140.0, 1.4)
	scenery("rockA", Vector3(-9.5, ground, 52.0), 250.0, 1.6)
	scenery("cactus", Vector3(6.0, ground, 70.0), 180.0)
	scenery("deadTree", Vector3(22.0, ground, -6.0), 90.0)


# One of the siding's wagons: the same carrier, both decks up, rusted through.
func _wagon_at_rest(kit: ModelKit, track: float, from: float) -> void:
	var to := from + WAGON_LENGTH
	var middle := (from + to) * 0.5
	var ground := -DOCK
	kit.box(Vector3(2.9, 0.5, WAGON_LENGTH), Vector3(track, ground + 0.95, middle), RUSTED.darkened(0.2))
	kit.box(Vector3(2.7, 0.1, WAGON_LENGTH - 0.6), Vector3(track, ground + 3.2, middle), RUSTED.lightened(0.08))
	for bogie: float in [from + 3.2, to - 3.2]:
		for axle: float in [-0.9, 0.9]:
			for side: float in [-1.0, 1.0]:
				kit.cylinder(0.84, 0.84, 0.14, 9, Vector3(track + side * CarBody.HALF_TRACK, ground + 0.54, bogie + axle), IRON, Vector3(0.0, 0.0, HALF_PI))
	for side: float in [-1.0, 1.0]:
		for i in 9:
			kit.box(Vector3(0.1, 2.7, 0.12), Vector3(track + side * 1.4, ground + 2.4, lerpf(from + 0.25, to - 0.25, float(i) / 8.0)), RUSTED.darkened(0.1 + 0.2 * SimMath.hash2(i, 111)))
		kit.box(Vector3(0.08, 0.1, WAGON_LENGTH), Vector3(track + side * 1.4, ground + 3.7, middle), RUSTED)


# West: the forest, close round the end of the canopy, and the way in through it.
func _forest_west() -> void:
	var ground := -DOCK
	var forest := "rainforest"
	put_outside(GarageProps.road(60.0, 4.6, Color(0.36, 0.25, 0.16)), Vector3(0.0, ground + 0.04, WEST_END - WEST_RAMP + 0.4), 180.0)
	scenery("spire", Vector3(-10.5, ground, WEST_END - 14.0), 40.0, 1.0, forest)
	scenery("spire", Vector3(10.0, ground, WEST_END - 19.0), 160.0, 1.1, forest)
	scenery("spire", Vector3(-4.0, ground, WEST_END - 34.0), 250.0, 1.2, forest)
	scenery("deadTree", Vector3(5.0, ground, WEST_END - 3.0), 0.0, 1.1, forest)
	scenery("deadTree", Vector3(-10.5, ground, WEST_END + 4.0), 100.0, 1.2, forest)
	scenery("deadTree", Vector3(12.5, ground, WEST_END + 2.0), 220.0, 1.0, forest)
	scenery("deadTree", Vector3(-14.0, ground, WEST_END - 12.0), 60.0, 1.3, forest)
	scenery("deadTree", Vector3(15.0, ground, WEST_END - 16.0), 300.0, 1.3, forest)
	scenery("deadTree", Vector3(6.5, ground, WEST_END - 22.0), 130.0, 1.2, forest)
	scenery("cactus", Vector3(-4.2, ground, WEST_END - 4.5), 20.0, 1.0, forest)
	scenery("cactus", Vector3(4.0, ground, WEST_END - 8.0), 200.0, 1.0, forest)
	scenery("cactus", Vector3(8.8, ground, WEST_END + 1.5), 80.0, 0.9, forest)
	scenery("shrub", Vector3(3.6, ground, WEST_END - 1.6), 0.0, 1.2, forest)
	scenery("shrub", Vector3(-3.8, ground, WEST_END - 2.2), 140.0, 1.3, forest)
	scenery("shrub", Vector3(7.6, ground, WEST_END - 2.6), 250.0, 1.2, forest)
	scenery("rockA", Vector3(-7.8, ground, WEST_END - 1.0), 70.0, 1.0, forest)
	# Ferns that have made it up onto the bricks.
	put(BiomeProps.meshes_for(forest)["shrub"], Vector3(-4.9, 0.0, WEST_END + 0.9), 30.0, 0.8)
	put(BiomeProps.meshes_for(forest)["shrub"], Vector3(4.6, 0.0, WEST_END + 0.5), 200.0, 0.7)
	put(BiomeProps.meshes_for(forest)["shrub"], Vector3(5.2, 0.0, WEST_END + 2.4), 110.0, 0.5)


# Lettering for a board of the garage's own: `at` is in the board's axes, with
# +X the viewer's left.
func _lettering(text: String, letter_height: float, ink: Color, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = letter_height / 70.0
	label.outline_size = 0
	label.modulate = ink
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.line_spacing = -18.0
	label.position = Vector3(at.x, at.y, -at.z)
	label.rotation.y = PI
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label
