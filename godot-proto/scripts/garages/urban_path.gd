extends Garage

# Engine House 31: the appliance bay of an old fire station on the ring road,
# where the last suburban road meets the first block of the city, kept by
# Chief Imelda Brandt. See design/biomes/urban.md, section 7.1.
#
# Three bays of glazed brick, oxblood to the shoulder and cream above. The car
# stands in the middle bay, inside the worn outline of the engine that has been
# out on a call for twenty years. The east wall (ahead of the car) is three
# arched doorways, the middle one up, onto the first avenue; the north wall
# (the car's left) is the crew's lockers; the south wall has the run board by
# the door, the ladder and the hose; at the back are the brass pole and the
# stair. Two low tungsten lamps light it, and the day comes in at the door.

const OXBLOOD := Color("#6e2622")
const CREAM := Color("#e2d6b6")
const BLACK_GLAZE := Color("#2b1f1e")
const CLAY := Color("#8f5a40") # where the glaze has chipped off
const FLOOR_RED := Color("#74332b")
const FLOOR_WORN := Color("#a67868")
const BARE_CONCRETE := Color("#a59a8c")
const BRASS := Color("#d6a83c")
const BRASS_DULL := Color("#a07a2c")
const DOOR_WOOD := Color("#70402a")
const LOCKER_WOOD := Color("#8a5c38")
const IRON := Color("#2c2a2b")
const CANVAS := Color("#cbb98c")
const ENAMEL_BLUE := Color("#1b3156")
const ENAMEL_WHITE := Color("#eef0ea")
const ENGINE_RED := Color("#b42a21")
const TURNOUT := Color("#8f8a7c") # a turnout coat, tan gone grey
const LIME := Color("#c7de4f")
const TUNGSTEN := Color(1.0, 0.7, 0.4)
const STREET_CONCRETE := Color(0.63, 0.62, 0.6)
const WIDTH := 13.0
const DEPTH := 14.0
const HEIGHT := 5.6
const WALL_DEPTH := 0.4
const BRICK := Vector2(0.46, 0.2)
const DADO := 1.6
const BAY := 4.1 # from the middle of one doorway to the next
const ARCH_HALF := 1.7
const ARCH_SPRING := 3.2
const REAR_DOOR := Vector2(3.4, 3.3)
const POLE := Vector2(4.0, -4.9)
const STAIR_X := 4.6
const LOCKERS := 12
const LOCKER_WIDTH := 0.62
const RING_ROAD := 16.0 # the middle of the ring road, east of the car
const HALF_PI := PI * 0.5


func _build() -> void:
	camera_home = {"yaw_deg": 32.0, "tilt_deg": 11.0, "distance": 8.8}
	camera_limits = {"min_distance": 5.5, "max_distance": 10.5, "min_tilt_deg": 4.0, "max_tilt_deg": 52.0}

	# Morning: the sun is low and a little south of the avenue, so it comes in
	# at the open door as far as the car and through the three fanlights.
	outside("", {"sun_yaw_deg": 13.0, "sun_elevation_deg": 23.0})
	# The ring road runs across the door, and the avenue leaves it eastward.
	ground.set_shader_parameter("grid_origin_metres", Vector2(0.0, RING_ROAD))
	ambience(Color(0.26, 0.21, 0.19))

	var half_width := WIDTH * 0.5
	var half_depth := DEPTH * 0.5
	floor_slab(Vector2.ZERO, Vector2(WIDTH + 0.8, DEPTH + 0.8), FLOOR_RED, {"style": "slabs"})
	var arches: Array = []
	for bay in 3:
		arches.append({"at": half_width + BAY * float(bay - 1), "half": ARCH_HALF, "top": ARCH_SPRING, "arched": true})
	var rear := [
		{"at": half_width, "half": REAR_DOOR.x * 0.5, "top": REAR_DOOR.y, "arched": false},
		{"at": half_width - STAIR_X, "half": 0.6, "top": 2.3, "arched": false},
	]
	walls["front"] = wall_from(_front(arches), Vector2(-half_width, half_depth), Vector2(half_width, half_depth), HEIGHT)
	walls["right"] = wall_from(_brick_wall(DEPTH, [], 2).build(), Vector2(half_width, half_depth), Vector2(half_width, -half_depth), HEIGHT)
	walls["back"] = wall_from(_back(rear), Vector2(half_width, -half_depth), Vector2(-half_width, -half_depth), HEIGHT)
	walls["left"] = wall_from(_brick_wall(DEPTH, [], 4).build(), Vector2(-half_width, -half_depth), Vector2(-half_width, half_depth), HEIGHT)
	roof = roof_slab(Vector2.ZERO, Vector2(WIDTH + 1.0, DEPTH + 1.0), HEIGHT, CREAM.darkened(0.3), {
		"style": "panels", "rafters": DOOR_WOOD.darkened(0.45),
		"skylights": [Rect2(POLE.x - 0.45, POLE.y - 0.45, 0.9, 0.9)],
	})
	car_entry = Vector3(0.0, 0.0, -(half_depth + 11.0))
	car_exit = Vector3(0.0, 0.0, half_depth + 13.0)

	put(_floor_marks(), Vector3.ZERO)
	_pole_and_stair(walls["back"])
	_locker_wall(walls["left"])
	_board_wall(walls["right"])
	_back_wall(walls["back"])
	_ceiling_lamps()

	# The door light, and the dust in it.
	GarageAir.shaft(self, Vector3(0.0, 1.45, half_depth), Vector3(ARCH_HALF - 0.1, 0.0, 0.0), Vector3(0.0, 1.45, 0.0), Vector3.ZERO, {"strength": 0.016, "fade": 0.25, "dust": 44})
	for bay in 3:
		GarageAir.shaft(self, Vector3(BAY * float(bay - 1), ARCH_SPRING + 0.75, half_depth), Vector3(1.25, 0.0, 0.0), Vector3(0.0, 0.6, 0.0), Vector3.ZERO, {"strength": 0.026, "fade": 0.2, "dust": 8})

	# Two tungsten work lamps on short stands, low enough to throw the car's
	# shadow up the brick, and the daylight coming back off the floor.
	# The near one goes when the camera looks past it at the car.
	in_the_way(Vector2(4.4, 2.6), Vector2(4.4, 2.6), 3.1, 1.7).adopt(_low_lamp(Vector3(4.4, 0.0, 2.6), Vector3(-0.5, 1.0, -0.6), {"shadow": true, "energy": 5.6, "angle_deg": 50.0}))
	walls["left"].adopt(_low_lamp(Vector3(-4.8, 0.0, -2.3), Vector3(0.4, 0.9, -0.6), {"energy": 3.0}))
	lamp(Vector3(0.0, 1.2, 4.4), Color(0.86, 0.9, 1.0), 0.55, 7.5)
	lamp(Vector3(3.2, 3.0, -4.2), TUNGSTEN, 0.55, 5.5)

	_avenue_east()
	_road_west()


# --- The building -------------------------------------------------------

# A box from `from` to `to`, for a rod, a rail or a rope at any angle.
static func _rod(kit: ModelKit, from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var way := to - from
	var length := way.length()
	kit.box(Vector3(thickness, thickness, length), (from + to) * 0.5, color, Vector3(-asin(way.y / length), atan2(way.x, way.z), 0.0))


# How far an opening reaches to each side of its middle at height `up`.
static func _opening_half(opening: Dictionary, up: float) -> float:
	var half: float = opening["half"]
	var top: float = opening["top"]
	if up < top:
		return half
	if not opening["arched"] or up - top >= half:
		return 0.0
	return sqrt(half * half - (up - top) * (up - top))


# A wall of glazed brick in wall space (Garage.wall_from): oxblood to the
# shoulder, a black course, cream above, crazed and chipped, and sooty under
# the ceiling. `openings` are {"at", "half", "top", "arched"}.
func _brick_wall(length: float, openings: Array, wall_seed: int) -> ModelKit:
	var kit := ModelKit.new()
	for row in int(ceil(HEIGHT / BRICK.y)):
		var foot := BRICK.y * float(row)
		var y := foot + BRICK.y * 0.5
		var gaps: Array[Vector2] = []
		for opening: Dictionary in openings:
			var half := _opening_half(opening, foot)
			if half > 0.0:
				gaps.append(Vector2(float(opening["at"]) - half, float(opening["at"]) + half))
		var x := -BRICK.x * 0.5 if row % 2 == 1 else 0.0
		var column := 0
		while x < length - 0.01:
			var low := maxf(x, 0.0)
			var high := minf(x + BRICK.x, length)
			x += BRICK.x
			column += 1
			for gap in gaps:
				if low >= gap.x and high <= gap.y:
					high = low
				elif low < gap.x and high > gap.x:
					high = gap.x
				elif low < gap.y and high > gap.y:
					low = gap.y
			if high - low < 0.03:
				continue
			var pick := wall_seed * 7919 + row * 131 + column * 17
			var tone := CREAM
			var jitter := 0.2
			if foot < DADO - 0.01:
				tone = OXBLOOD
				jitter = 0.3
			elif foot < DADO + BRICK.y - 0.01:
				tone = BLACK_GLAZE
			var shade := (SimMath.hash2(pick, 1) - 0.5) * jitter
			tone = tone.lightened(shade) if shade > 0.0 else tone.darkened(-shade)
			var chance := SimMath.hash2(pick, 2)
			if chance < 0.014:
				tone = CLAY.darkened(0.2 * SimMath.hash2(pick, 3))
			elif chance < 0.06:
				tone = tone.darkened(0.16)
			if y > HEIGHT - 1.3:
				tone = tone.darkened(0.3 * (y - (HEIGHT - 1.3)) / 1.3) # sixty years of exhaust
			if row < 2:
				tone = tone.darkened(0.18)
			var relief := 0.022 * SimMath.hash2(pick, 4)
			kit.box(Vector3(high - low, BRICK.y, WALL_DEPTH + relief), Vector3((low + high) * 0.5, y, (WALL_DEPTH - relief) * 0.5), tone)
	return kit


# The east wall: three arched doorways with wooden roller doors and an open
# fanlight over each. The middle door is up.
func _front(arches: Array) -> ArrayMesh:
	var kit := _brick_wall(WIDTH, arches, 1)
	var mid := WALL_DEPTH * 0.5
	for bay in arches.size():
		var at: float = arches[bay]["at"]
		# The arch ring and the quoins down each side of the doorway.
		var ring := ARCH_HALF + 0.15
		for stone in 15:
			var around := PI * (float(stone) + 0.5) / 15.0
			kit.box(Vector3(0.34, 0.39, WALL_DEPTH + 0.1), Vector3(at + cos(around) * ring, ARCH_SPRING + sin(around) * ring, mid - 0.02), OXBLOOD.darkened(0.2 + 0.14 * float(stone % 2)), Vector3(0.0, 0.0, around))
		kit.box(Vector3(0.3, 0.5, WALL_DEPTH + 0.16), Vector3(at, ARCH_SPRING + ring + 0.03, mid - 0.03), BRASS_DULL)
		for side: float in [-1.0, 1.0]:
			for course in 8:
				kit.box(Vector3(0.34 if course % 2 == 0 else 0.26, 0.4, WALL_DEPTH + 0.1), Vector3(at + side * ring, 0.2 + 0.4 * float(course), mid - 0.02), OXBLOOD.darkened(0.2 + 0.14 * float(course % 2)))
			# The guides the door runs in.
			kit.box(Vector3(0.1, ARCH_SPRING, 0.16), Vector3(at + side * (ARCH_HALF - 0.05), ARCH_SPRING * 0.5, mid), IRON)
		# The transom, the drum the door rolls onto behind it, and the fanlight.
		kit.box(Vector3(ARCH_HALF * 2.0, 0.16, 0.22), Vector3(at, ARCH_SPRING + 0.08, mid), DOOR_WOOD.darkened(0.35))
		kit.cylinder(0.34, 0.34, ARCH_HALF * 2.0 - 0.2, 8, Vector3(at, ARCH_SPRING + 0.34, mid - 0.14), DOOR_WOOD.darkened(0.2), Vector3(0.0, 0.0, HALF_PI))
		var hub := Vector3(at, ARCH_SPRING + 0.16, mid)
		for spoke in 5:
			var around := PI * float(spoke + 1) / 6.0
			_rod(kit, hub, hub + Vector3(cos(around), sin(around), 0.0) * (ARCH_HALF - 0.06), 0.07, DOOR_WOOD.darkened(0.35))
		for segment in 6:
			var from := PI * float(segment) / 6.0
			var to := PI * float(segment + 1) / 6.0
			_rod(kit, hub + Vector3(cos(from), sin(from), 0.0) * 0.8, hub + Vector3(cos(to), sin(to), 0.0) * 0.8, 0.06, DOOR_WOOD.darkened(0.35))
		# The slats: all the way down on the side doors, rolled up in the middle.
		var up := bay == 1
		var bottom := ARCH_SPRING - 0.34 if up else 0.04
		var slats := int(round((ARCH_SPRING - bottom) / 0.2))
		for slat in slats:
			var tone := DOOR_WOOD.lightened(0.12 * SimMath.hash2(bay * 53 + slat, 5)).darkened(0.1 * float(slat % 2))
			kit.box(Vector3(ARCH_HALF * 2.0 - 0.12, (ARCH_SPRING - bottom) / float(slats) - 0.012, 0.06), Vector3(at, bottom + (ARCH_SPRING - bottom) * (float(slat) + 0.5) / float(slats), mid), tone)
		kit.box(Vector3(ARCH_HALF * 2.0 - 0.1, 0.09, 0.1), Vector3(at, bottom + 0.02, mid), BRASS_DULL)
		if not up:
			kit.box(Vector3(0.34, 0.05, 0.08), Vector3(at, 1.0, mid - 0.07), BRASS)
			# A number over each bay, in what brass the polish has left.
			for row in 3:
				kit.box(Vector3(0.5, 0.04, 0.02), Vector3(at, 0.42 + 0.04 * float(row), mid - 0.035), IRON.lightened(0.1))
	# A stone course over the arches.
	kit.box(Vector3(WIDTH, 0.2, 0.1), Vector3(WIDTH * 0.5, HEIGHT - 0.42, -0.04), CREAM.darkened(0.42))
	return kit.build()


# The west wall: the door the car comes in by, and the doorway to the stair.
func _back(openings: Array) -> ArrayMesh:
	var kit := _brick_wall(WIDTH, openings, 3)
	var mid := WALL_DEPTH * 0.5
	for opening: Dictionary in openings:
		var at: float = opening["at"]
		var half: float = opening["half"]
		var top: float = opening["top"]
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.2, top + 0.1, WALL_DEPTH + 0.1), Vector3(at + side * (half + 0.08), top * 0.5 + 0.05, mid - 0.02), OXBLOOD.darkened(0.3))
		kit.box(Vector3(half * 2.0 + 0.6, 0.3, WALL_DEPTH + 0.12), Vector3(at, top + 0.15, mid - 0.03), CREAM.darkened(0.42))
	return kit.build()


# What sixty years of one engine left on the floor: the brass drain down the
# middle, the outline of where it stood, and the lines between the bays.
func _floor_marks() -> ArrayMesh:
	var kit := ModelKit.new()
	var length := DEPTH - 0.5
	kit.box(Vector3(0.1, 0.012, length), Vector3(0.0, 0.004, 0.0), Color(0.07, 0.06, 0.06))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.03, 0.016, length), Vector3(side * 0.065, 0.006, 0.0), BRASS_DULL.lightened(0.15))
	for bar in int(length / 0.9):
		kit.box(Vector3(0.1, 0.014, 0.05), Vector3(0.0, 0.007, -length * 0.5 + 0.9 * (float(bar) + 0.5)), BRASS_DULL)
	# The outline, worn through in places.
	var outline := Vector2(1.5, 4.1)
	for i in 36:
		var along := -outline.y + outline.y * 2.0 * (float(i) + 0.5) / 36.0
		if SimMath.hash2(i, 31) > 0.24:
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0.12, 0.01, outline.y * 2.0 / 36.0 + 0.01), Vector3(side * outline.x, 0.005, along), FLOOR_WORN.lightened(0.1 * SimMath.hash2(i + int(side), 32)))
	for i in 12:
		var across := -outline.x + outline.x * 2.0 * (float(i) + 0.5) / 12.0
		if absf(across) > 0.2 and SimMath.hash2(i, 33) > 0.2:
			for end: float in [-1.0, 1.0]:
				kit.box(Vector3(outline.x * 2.0 / 12.0 + 0.01, 0.01, 0.12), Vector3(across, 0.005, end * outline.y), FLOOR_WORN)
	# Where its wheels stood, down to the concrete, and what it dripped.
	for side: float in [-1.0, 1.0]:
		for axle: float in [-2.7, 2.5]:
			kit.box(Vector3(0.5, 0.008, 1.15), Vector3(side * 1.05, 0.004, axle), BARE_CONCRETE.darkened(0.08))
			kit.box(Vector3(0.36, 0.009, 0.8), Vector3(side * 1.05, 0.0045, axle + 0.05), BARE_CONCRETE.lightened(0.08))
	for stain in 5:
		kit.cylinder(0.5 + 0.5 * SimMath.hash2(stain, 34), 0.4, 0.008, 8, Vector3((SimMath.hash2(stain, 35) - 0.5) * 1.4, 0.004, -3.0 + 1.5 * float(stain)), Color(0.2, 0.09, 0.08))
	# Bay lines.
	for side: float in [-1.0, 1.0]:
		for i in 22:
			if SimMath.hash2(i + int(side) * 40, 36) > 0.3:
				kit.box(Vector3(0.1, 0.008, 0.52), Vector3(side * BAY * 0.5, 0.004, -DEPTH * 0.5 + 0.6 + 0.6 * float(i)), CREAM.darkened(0.12))
	return kit.build()


# The brass pole through its hole in the ceiling, and the dark stair behind.
func _pole_and_stair(back: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.cylinder(0.085, 0.085, HEIGHT + 1.2, 8, Vector3(0.0, (HEIGHT + 1.2) * 0.5, 0.0), BRASS)
	kit.cylinder(0.3, 0.34, 0.05, 10, Vector3(0.0, 0.055, 0.0), BRASS_DULL)
	kit.cylinder(1.5, 1.5, 0.03, 14, Vector3(0.0, 0.015, 0.0), Color(0.1, 0.09, 0.1))
	for band: float in [1.0, 1.9]:
		kit.cylinder(0.1, 0.1, 0.5, 8, Vector3(0.0, band, 0.0), BRASS.lightened(0.25)) # worn bright by hands
	# The collar round the hole, and the dark of the room above.
	for i in 12:
		var around := TAU * float(i) / 12.0
		kit.box(Vector3(0.32, 0.12, 0.24), Vector3(sin(around) * 0.55, HEIGHT - 0.05, cos(around) * 0.55), DOOR_WOOD.darkened(0.4), Vector3(0.0, around, 0.0))
	kit.box(Vector3(1.3, 1.5, 1.3), Vector3(0.0, HEIGHT + 0.92, 0.0), Color(0.05, 0.04, 0.05))
	roof.adopt(put(kit.build(), Vector3(POLE.x, 0.0, POLE.y)))

	# The stair: a well behind the wall, six steps up into the dark.
	var well := ModelKit.new()
	var dark := Color(0.09, 0.07, 0.07)
	var back_face := -DEPTH * 0.5 - WALL_DEPTH
	well.box(Vector3(1.5, 0.06, 2.6), Vector3(STAIR_X, 0.0, back_face - 1.3), FLOOR_RED.darkened(0.45))
	for step in 7:
		well.box(Vector3(1.3, 0.19 * float(step + 1), 0.27), Vector3(STAIR_X, 0.095 * float(step + 1), back_face - 0.55 - 0.27 * float(step)), OXBLOOD.darkened(0.25 + 0.07 * float(step)))
		well.box(Vector3(1.3, 0.03, 0.05), Vector3(STAIR_X, 0.19 * float(step + 1), back_face - 0.44 - 0.27 * float(step)), BRASS_DULL.darkened(0.1 * float(step)))
	for side: float in [-1.0, 1.0]:
		well.box(Vector3(0.12, 3.4, 2.7), Vector3(STAIR_X + side * 0.74, 1.7, back_face - 1.35), dark)
	well.box(Vector3(1.6, 3.4, 0.12), Vector3(STAIR_X, 1.7, back_face - 2.7), dark)
	well.box(Vector3(1.6, 0.12, 2.7), Vector3(STAIR_X, 3.4, back_face - 1.35), dark)
	_rod(well, Vector3(STAIR_X - 0.62, 0.95, back_face - 0.3), Vector3(STAIR_X - 0.62, 2.2, back_face - 2.2), 0.05, BRASS_DULL)
	back.adopt(put(well.build(), Vector3.ZERO))


# --- The walls ----------------------------------------------------------

# A helmet on a shelf, added to `kit`.
func _helmet(kit: ModelKit, at: Vector3, color: Color, pick: int) -> void:
	kit.cylinder(0.37, 0.39, 0.028, 10, at + Vector3(0.0, 0.014, 0.0), color)
	kit.blob(0.145, at + Vector3(0.0, 0.1, 0.0), color.lightened(0.05), Vector3(1.0, 0.9, 1.2), 0.02, pick + 3)
	kit.box(Vector3(0.03, 0.05, 0.34), at + Vector3(0.0, 0.215, 0.0), color.darkened(0.2))
	kit.box(Vector3(0.1, 0.11, 0.02), at + Vector3(0.0, 0.12, 0.175), BRASS)


# North wall: the crew's open lockers, a helmet on every shelf and a name on a
# strip of tape, most of them crossed through. The one nearest the door has
# fresh tape, and nothing in it.
func _locker_wall(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var bank := LOCKER_WIDTH * float(LOCKERS)
	var helmets: Array[Color] = [Color(0.1, 0.1, 0.11), Color(0.12, 0.1, 0.09), Color(0.75, 0.6, 0.16), Color(0.1, 0.1, 0.11), ENAMEL_WHITE.darkened(0.12)]
	for i in LOCKERS:
		# Kit X runs to the viewer's left, so the lockers are laid out from +X.
		var x := bank * 0.5 - LOCKER_WIDTH * (float(i) + 0.5)
		var probie := i == LOCKERS - 1
		var wood := LOCKER_WOOD.darkened(0.16 * SimMath.hash2(i, 41))
		kit.box(Vector3(LOCKER_WIDTH, 2.05, 0.03), Vector3(x, 1.025, 0.015), wood.darkened(0.3))
		kit.box(Vector3(0.035, 2.05, 0.5), Vector3(x + LOCKER_WIDTH * 0.5, 1.025, 0.25), wood)
		kit.box(Vector3(LOCKER_WIDTH, 0.04, 0.5), Vector3(x, 1.62, 0.25), wood.lightened(0.06))
		kit.box(Vector3(LOCKER_WIDTH, 0.05, 0.5), Vector3(x, 0.42, 0.25), wood.lightened(0.03))
		kit.box(Vector3(LOCKER_WIDTH, 0.11, 0.025), Vector3(x, 1.555, 0.5), wood.darkened(0.12))
		kit.box(Vector3(0.03, 0.03, 0.09), Vector3(x, 1.4, 0.07), IRON) # the coat hook
		if probie:
			continue
		# The tape, and the line through it.
		var crossed := SimMath.hash2(i, 42) < 0.74
		kit.box(Vector3(0.46, 0.075, 0.008), Vector3(x, 1.555, 0.516), CREAM.darkened(0.18 if crossed else 0.0))
		for stroke in 4 + int(3.0 * SimMath.hash2(i, 43)):
			kit.box(Vector3(0.035, 0.035, 0.004), Vector3(x + 0.17 - 0.06 * float(stroke), 1.555, 0.521), IRON.lightened(0.2))
		if crossed:
			kit.box(Vector3(0.5, 0.016, 0.006), Vector3(x, 1.555, 0.524), IRON, Vector3(0.0, 0.0, 0.05 * (SimMath.hash2(i, 44) - 0.5)))
		_helmet(kit, Vector3(x, 1.64, 0.26), helmets[i % helmets.size()], i)
		if SimMath.hash2(i, 45) < 0.45:
			# A turnout coat left on its hook.
			kit.box(Vector3(0.42, 0.9, 0.12), Vector3(x, 0.98, 0.13), TURNOUT.darkened(0.16 * SimMath.hash2(i, 46)))
			for band: float in [0.66, 1.16]:
				kit.box(Vector3(0.425, 0.055, 0.125), Vector3(x, band, 0.13), LIME.darkened(0.15))
		if SimMath.hash2(i, 47) < 0.6:
			for foot: float in [-0.09, 0.09]:
				kit.box(Vector3(0.11, 0.34, 0.26), Vector3(x + foot, 0.17, 0.26), Color(0.09, 0.08, 0.08))
	kit.box(Vector3(0.035, 2.05, 0.5), Vector3(-bank * 0.5, 1.025, 0.25), LOCKER_WOOD)
	kit.box(Vector3(bank + 0.08, 0.06, 0.54), Vector3(0.0, 2.08, 0.27), LOCKER_WOOD.darkened(0.2))
	var along := DEPTH - 0.9 - bank * 0.5
	wall_node.mount(kit.build(), along, 0.0, 0.0)
	var probie_at := along + bank * 0.5 - LOCKER_WIDTH * 0.5
	wall_node.mount(signboard("PROBIE", {"height": 0.085, "board": Color.WHITE, "ink": IRON, "pad": 0.03}), probie_at, 1.555, 0.5)

	# The hose cart in the corner, and the fire buckets over it.
	walls["back"].adopt(put(_hose_cart(), Vector3(-4.7, 0.0, -5.0), 28.0))
	var buckets := ModelKit.new()
	buckets.box(Vector3(2.9, 0.07, 0.07), Vector3(0.0, 0.0, 0.14), IRON)
	for i in 5:
		var x := 1.16 - 0.58 * float(i)
		buckets.box(Vector3(0.04, 0.04, 0.14), Vector3(x, 0.0, 0.07), IRON)
		buckets.cylinder(0.34, 0.24, 0.36, 9, Vector3(x, -0.3, 0.19), ENGINE_RED.darkened(0.12 * SimMath.hash2(i, 48)))
		buckets.cylinder(0.3, 0.3, 0.02, 9, Vector3(x, -0.125, 0.19), Color(0.75, 0.68, 0.5)) # sand
	wall_node.mount(buckets.build(), 2.5, 1.75, 0.0)


# A hose cart: two tall spoked wheels, a drum of flat hose between them and a
# draw bar.
func _hose_cart() -> ArrayMesh:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit.cylinder(1.36, 1.36, 0.07, 14, Vector3(side * 0.62, 0.68, 0.0), ENGINE_RED.darkened(0.1), Vector3(0.0, 0.0, HALF_PI))
		kit.cylinder(1.2, 1.2, 0.09, 14, Vector3(side * 0.62, 0.68, 0.0), Color(0.11, 0.09, 0.09), Vector3(0.0, 0.0, HALF_PI))
		for spoke in 6:
			kit.box(Vector3(0.1, 1.2, 0.07), Vector3(side * 0.62, 0.68, 0.0), ENGINE_RED, Vector3(PI * float(spoke) / 6.0, 0.0, 0.0))
		kit.cylinder(0.26, 0.26, 0.14, 8, Vector3(side * 0.64, 0.68, 0.0), BRASS, Vector3(0.0, 0.0, HALF_PI))
	kit.cylinder(0.9, 0.9, 1.0, 12, Vector3(0.0, 0.68, 0.0), CANVAS.darkened(0.08), Vector3(0.0, 0.0, HALF_PI))
	for wrap in 5:
		kit.cylinder(0.93, 0.93, 0.02, 12, Vector3(-0.4 + 0.2 * float(wrap), 0.68, 0.0), CANVAS.darkened(0.3), Vector3(0.0, 0.0, HALF_PI))
	kit.cylinder(0.08, 0.08, 1.3, 6, Vector3(0.0, 0.68, 0.0), IRON, Vector3(0.0, 0.0, HALF_PI))
	_rod(kit, Vector3(0.0, 0.68, 0.0), Vector3(0.0, 0.12, 1.75), 0.07, ENGINE_RED.darkened(0.15))
	kit.box(Vector3(0.6, 0.06, 0.06), Vector3(0.0, 0.14, 1.75), ENGINE_RED.darkened(0.15))
	kit.cylinder(0.1, 0.14, 0.4, 7, Vector3(0.3, 1.2, 0.2), BRASS, Vector3(0.9, 0.0, 0.0)) # the branch pipe
	return kit.build()


# South wall: by the door, the run board with the radio under it and the bell
# beside it; then the long ladder on its hooks and the hose under it.
func _board_wall(wall_node: GarageWall) -> void:
	var board_at := 2.45
	wall_node.mount(_run_board(), board_at, 2.5, 0.0)
	wall_node.mount(_radio_desk(), board_at, 0.0, 0.36)
	wall_node.mount(_bell(), 0.55, 2.35, 0.0)

	var ladder := ModelKit.new()
	var length := 8.2
	for rail: float in [-0.21, 0.21]:
		ladder.box(Vector3(length, 0.09, 0.055), Vector3(0.0, rail, 0.2), LOCKER_WOOD.lightened(0.15))
	for rung in int(length / 0.3):
		ladder.box(Vector3(0.04, 0.42, 0.04), Vector3(-length * 0.5 + 0.2 + 0.3 * float(rung), 0.0, 0.2), LOCKER_WOOD.lightened(0.05))
	for hook: float in [-3.3, -1.1, 1.1, 3.3]:
		ladder.box(Vector3(0.06, 0.06, 0.3), Vector3(hook, -0.3, 0.15), IRON)
		ladder.box(Vector3(0.06, 0.2, 0.06), Vector3(hook, -0.23, 0.29), IRON)
		ladder.box(Vector3(0.14, 0.2, 0.02), Vector3(hook, -0.3, 0.01), IRON)
	wall_node.mount(ladder.build(), 8.9, 3.9, 0.0)

	# Loops of flat canvas hose on pegs.
	var hose := ModelKit.new()
	for peg in 6:
		var x := 3.0 - 1.2 * float(peg)
		hose.cylinder(0.07, 0.07, 0.34, 6, Vector3(x, 0.0, 0.17), IRON, Vector3(HALF_PI, 0.0, 0.0))
		for loop in 3:
			var drop := 1.25 - 0.26 * float(loop) + 0.12 * SimMath.hash2(peg * 5 + loop, 51)
			var half := 0.26 - 0.07 * float(loop)
			var out := 0.08 + 0.055 * float(loop)
			var tone := CANVAS.darkened(0.08 * float(loop) + 0.14 * SimMath.hash2(peg, 52))
			for side: float in [-1.0, 1.0]:
				hose.box(Vector3(0.085, drop, 0.05), Vector3(x + side * half, 0.04 - drop * 0.5, out), tone)
			hose.box(Vector3(half * 2.0 + 0.085, 0.085, 0.05), Vector3(x, 0.04, out), tone.lightened(0.05))
			hose.box(Vector3(half * 2.0 + 0.085, 0.085, 0.05), Vector3(x, 0.04 - drop, out), tone.darkened(0.08))
		if peg % 2 == 0:
			hose.cylinder(0.11, 0.11, 0.14, 7, Vector3(x - 0.3, -1.1, 0.12), BRASS) # a coupling
	wall_node.mount(hose.build(), 8.9, 2.75, 0.0)

	# Under the hose: rolled lengths on a rack, two extinguishers and an axe.
	var rack := ModelKit.new()
	rack.box(Vector3(2.6, 0.06, 0.5), Vector3(0.0, 0.5, 0.25), LOCKER_WOOD.darkened(0.1))
	for x: float in [-1.2, 1.2]:
		rack.box(Vector3(0.07, 0.5, 0.46), Vector3(x, 0.25, 0.25), LOCKER_WOOD.darkened(0.2))
	for roll in 5:
		var x := 1.0 - 0.5 * float(roll)
		rack.cylinder(0.44, 0.44, 0.1, 12, Vector3(x, 0.76, 0.26), CANVAS.darkened(0.14 * SimMath.hash2(roll, 53)), Vector3(HALF_PI, 0.5 * (SimMath.hash2(roll, 54) - 0.5), 0.0))
		rack.cylinder(0.1, 0.1, 0.13, 7, Vector3(x, 0.76, 0.26), BRASS_DULL, Vector3(HALF_PI, 0.0, 0.0))
	for roll in 3:
		rack.cylinder(0.44, 0.44, 0.1, 12, Vector3(0.7 - 0.6 * float(roll), 0.2, 0.26), CANVAS.darkened(0.2), Vector3(0.0, 0.0, 0.0))
	wall_node.mount(rack.build(), 10.4, 0.0, 0.02)
	var kit := ModelKit.new()
	for i in 2:
		var x := 0.2 - 0.4 * float(i)
		kit.cylinder(0.2, 0.22, 0.6, 8, Vector3(x, 0.3, 0.16), BRASS.darkened(0.1 * float(i)))
		kit.cylinder(0.08, 0.2, 0.16, 8, Vector3(x, 0.68, 0.16), BRASS_DULL)
		kit.box(Vector3(0.16, 0.03, 0.03), Vector3(x, 0.78, 0.16), IRON)
	# The axe on two pegs.
	_rod(kit, Vector3(-1.1, 1.3, 0.05), Vector3(-0.3, 1.5, 0.05), 0.045, LOCKER_WOOD.lightened(0.2))
	kit.box(Vector3(0.24, 0.2, 0.035), Vector3(-0.3, 1.5, 0.05), ENGINE_RED, Vector3(0.0, 0.0, 0.25))
	kit.box(Vector3(0.07, 0.2, 0.04), Vector3(-0.19, 1.53, 0.05), Color(0.7, 0.7, 0.72), Vector3(0.0, 0.0, 0.25))
	wall_node.mount(kit.build(), 6.6, 0.0, 0.0)


# The run board: an enamelled street plan of the whole city, the grid in white
# on dark blue, with a brass peg in every block she knows to be shut and one
# red peg at the far east edge. East is toward the door.
func _run_board() -> ArrayMesh:
	var kit := ModelKit.new()
	var size := Vector2(2.6, 2.7)
	kit.box(Vector3(size.x + 0.16, size.y + 0.16, 0.05), Vector3(0.0, 0.0, 0.025), LOCKER_WOOD.darkened(0.35))
	kit.box(Vector3(size.x, size.y, 0.03), Vector3(0.0, 0.0, 0.055), ENAMEL_BLUE)
	var columns := 15
	var rows := 12
	var cell := Vector2((size.x - 0.2) / float(columns), (size.y - 0.2) / float(rows))
	var corner := Vector2(-(size.x - 0.2) * 0.5, -(size.y - 0.2) * 0.5)
	for column in columns + 1:
		kit.box(Vector3(0.012, size.y - 0.2, 0.006), Vector3(corner.x + cell.x * float(column), 0.0, 0.073), ENAMEL_WHITE)
	for row in rows + 1:
		var tramway := row == 4
		kit.box(Vector3(size.x - 0.2, 0.03 if tramway else 0.016, 0.006), Vector3(0.0, corner.y + cell.y * float(row), 0.074), ENAMEL_WHITE)
	# Kit X runs to the viewer's left, which on this wall is east. She knows
	# the near blocks best, so the pegs thin out toward the far edge.
	for column in columns:
		for row in rows:
			var east := 1.0 - float(column) / float(columns - 1)
			if SimMath.hash2(column * 37 + row, 61) < 0.62 - 0.5 * east:
				var at := Vector3(corner.x + cell.x * (float(column) + 0.5), corner.y + cell.y * (float(row) + 0.5), 0.0)
				kit.cylinder(0.05, 0.05, 0.05, 6, at + Vector3(0.0, 0.0, 0.095), BRASS, Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.075, 0.075, 0.07, 7, Vector3(-corner.x - cell.x * 0.5, corner.y + cell.y * 6.5, 0.105), Garage.glow(Color(1.0, 0.16, 0.1), 0.45), Vector3(HALF_PI, 0.0, 0.0))
	# The house itself, on the ring road at the near edge.
	kit.box(Vector3(0.07, 0.07, 0.012), Vector3(corner.x - 0.03, corner.y + cell.y * 7.5, 0.076), ENGINE_RED.lightened(0.15))
	# The tin of pegs on the ledge under it.
	kit.box(Vector3(size.x + 0.16, 0.04, 0.16), Vector3(0.0, -size.y * 0.5 - 0.1, 0.08), LOCKER_WOOD.darkened(0.3))
	kit.cylinder(0.16, 0.16, 0.12, 8, Vector3(0.9, -size.y * 0.5 - 0.02, 0.09), Color(0.5, 0.52, 0.5))
	return kit.build()


# The radio set with its dead dial, the desk microphone and the log.
func _radio_desk() -> ArrayMesh:
	var kit := ModelKit.new()
	var top := 0.8
	kit.box(Vector3(1.7, 0.05, 0.68), Vector3(0.0, top, 0.0), LOCKER_WOOD.lightened(0.05))
	for x: float in [-0.78, 0.78]:
		for z: float in [-0.28, 0.28]:
			kit.box(Vector3(0.07, top, 0.07), Vector3(x, top * 0.5, z), LOCKER_WOOD.darkened(0.25))
	kit.box(Vector3(1.56, 0.2, 0.03), Vector3(0.0, top - 0.14, 0.3), LOCKER_WOOD.darkened(0.15))
	# The set: a steel case, a dial that has not lit in twenty years, knobs.
	var set_at := Vector3(0.36, top + 0.245, -0.08)
	kit.box(Vector3(0.74, 0.44, 0.4), set_at, Color(0.24, 0.27, 0.25))
	kit.box(Vector3(0.36, 0.18, 0.02), set_at + Vector3(-0.12, 0.07, 0.21), Color(0.12, 0.11, 0.09))
	kit.box(Vector3(0.012, 0.15, 0.01), set_at + Vector3(-0.05, 0.07, 0.225), ENGINE_RED.darkened(0.3))
	for knob in 3:
		kit.cylinder(0.07, 0.07, 0.05, 7, set_at + Vector3(-0.24 + 0.13 * float(knob), -0.12, 0.225), IRON, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.2, 0.26, 0.02), set_at + Vector3(0.22, 0.0, 0.21), Color(0.16, 0.17, 0.16)) # the speaker cloth
	kit.box(Vector3(0.02, 0.9, 0.02), set_at + Vector3(0.3, 0.6, -0.15), IRON) # the aerial lead
	# The microphone on its stem, the handset cord, the log and a mug.
	kit.cylinder(0.2, 0.24, 0.04, 8, Vector3(-0.34, top + 0.045, 0.1), IRON)
	kit.cylinder(0.035, 0.035, 0.3, 6, Vector3(-0.34, top + 0.2, 0.1), Color(0.6, 0.6, 0.62))
	kit.cylinder(0.13, 0.13, 0.08, 8, Vector3(-0.34, top + 0.38, 0.12), Color(0.6, 0.6, 0.62), Vector3(HALF_PI - 0.3, 0.0, 0.0))
	kit.box(Vector3(0.34, 0.03, 0.44), Vector3(-0.02, top + 0.04, 0.12), CREAM, Vector3(0.0, 0.1, 0.0))
	kit.box(Vector3(0.02, 0.012, 0.44), Vector3(-0.02, top + 0.06, 0.12), ENGINE_RED.darkened(0.2), Vector3(0.0, 0.1, 0.0))
	kit.cylinder(0.1, 0.09, 0.11, 7, Vector3(-0.68, top + 0.08, 0.14), ENAMEL_WHITE.darkened(0.1))
	# Her chair, pushed back.
	kit.box(Vector3(0.44, 0.05, 0.44), Vector3(-0.2, 0.47, 0.8), LOCKER_WOOD, Vector3(0.0, 0.3, 0.0))
	for x: float in [-0.18, 0.18]:
		for z: float in [-0.18, 0.18]:
			kit.box(Vector3(0.04, 0.46, 0.04), Vector3(-0.2 + x * cos(0.3) + z * sin(0.3), 0.23, 0.8 - x * sin(0.3) + z * cos(0.3)), LOCKER_WOOD.darkened(0.2))
	kit.box(Vector3(0.44, 0.5, 0.04), Vector3(-0.14, 0.75, 1.0), LOCKER_WOOD.darkened(0.1), Vector3(0.0, 0.3, 0.0))
	return kit.build()


# The station's brass bell on its bracket, with the rope she rings it by.
func _bell() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.3, 0.5, 0.03), Vector3(0.0, 0.1, 0.015), IRON)
	kit.box(Vector3(0.06, 0.06, 0.5), Vector3(0.0, 0.3, 0.25), IRON)
	_rod(kit, Vector3(0.0, -0.1, 0.02), Vector3(0.0, 0.28, 0.42), 0.04, IRON)
	kit.cylinder(0.12, 0.4, 0.3, 10, Vector3(0.0, 0.1, 0.42), BRASS.lightened(0.1))
	kit.cylinder(0.4, 0.5, 0.1, 10, Vector3(0.0, -0.1, 0.42), BRASS.lightened(0.1))
	kit.cylinder(0.09, 0.09, 0.08, 6, Vector3(0.0, 0.27, 0.42), BRASS_DULL)
	kit.cylinder(0.09, 0.09, 0.09, 6, Vector3(0.0, -0.2, 0.42), IRON)
	kit.box(Vector3(0.025, 0.7, 0.025), Vector3(0.0, -0.58, 0.42), Palette.ROPE_LIGHT)
	kit.box(Vector3(0.06, 0.08, 0.06), Vector3(0.0, -0.95, 0.42), Palette.ROPE)
	return kit.build()


# The west wall: the house's name over the door the car came in by.
func _back_wall(wall_node: GarageWall) -> void:
	wall_node.mount(GarageProps.roller_door(REAR_DOOR.x, REAR_DOOR.y, 0.9, DOOR_WOOD.lightened(0.05)), WIDTH * 0.5, 0.0, 0.1)
	wall_node.mount(signboard("ENGINE HOUSE 31", {"height": 0.34, "board": OXBLOOD.darkened(0.35), "ink": BRASS}), WIDTH * 0.5, 4.25, 0.04)
	# The duty clock, stopped.
	var clock := ModelKit.new()
	clock.cylinder(0.7, 0.7, 0.08, 14, Vector3(0.0, 0.0, 0.04), BRASS_DULL, Vector3(HALF_PI, 0.0, 0.0))
	clock.cylinder(0.6, 0.6, 0.09, 14, Vector3(0.0, 0.0, 0.045), ENAMEL_WHITE.darkened(0.08), Vector3(HALF_PI, 0.0, 0.0))
	clock.box(Vector3(0.03, 0.22, 0.01), Vector3(-0.03, 0.09, 0.095), IRON, Vector3(0.0, 0.0, 0.3))
	clock.box(Vector3(0.02, 0.27, 0.01), Vector3(0.05, 0.11, 0.097), IRON, Vector3(0.0, 0.0, -0.4))
	wall_node.mount(clock.build(), WIDTH * 0.5 + 3.6, 3.3, 0.0)


# Three dead pendants down the middle of the ceiling, their globes dark.
func _ceiling_lamps() -> void:
	var kit := ModelKit.new()
	for z: float in [-4.0, 0.0, 4.0]:
		for x: float in [-BAY, 0.0, BAY]:
			if x == POLE.x - 0.1 or (x > 0.0 and z < -3.0):
				continue
			kit.box(Vector3(0.03, 0.9, 0.03), Vector3(x, HEIGHT - 0.45, z), IRON)
			kit.cylinder(0.5, 0.12, 0.16, 10, Vector3(x, HEIGHT - 0.95, z), Color(0.2, 0.27, 0.24))
			kit.blob(0.11, Vector3(x, HEIGHT - 1.06, z), Color(0.5, 0.48, 0.42), Vector3.ONE, 0.0, 1)
	roof.adopt(put(kit.build(), Vector3.ZERO))


# A tungsten floodlight on a short stand, tipped back to look up at the car.
func _low_lamp(position_m: Vector3, aim_at: Vector3, opts: Dictionary = {}) -> Node3D:
	var to_aim := aim_at - position_m
	var kit := ModelKit.new()
	for i in 3:
		var yaw := float(i) / 3.0 * TAU
		kit.box(Vector3(0.04, 0.46, 0.04), Vector3(sin(yaw) * 0.18, 0.2, cos(yaw) * 0.18), IRON, Vector3(cos(yaw) * 0.7, 0.0, -sin(yaw) * 0.7))
	kit.box(Vector3(0.05, 0.2, 0.05), Vector3(0.0, 0.45, 0.0), IRON.lightened(0.15))
	kit.box(Vector3(0.52, 0.4, 0.2), Vector3(0.0, 0.68, 0.02), Color(0.2, 0.23, 0.22), Vector3(-0.2, 0.0, 0.0))
	kit.box(Vector3(0.44, 0.32, 0.03), Vector3(0.0, 0.7, 0.125), Garage.glow(TUNGSTEN, 0.92), Vector3(-0.2, 0.0, 0.0))
	var stand := put(kit.build(), position_m, rad_to_deg(atan2(to_aim.x, to_aim.z)))
	# Its flex, off across the floor.
	var flex := ModelKit.new()
	_rod(flex, position_m + Vector3(0.0, 0.012, 0.0), Vector3(signf(position_m.x) * (WIDTH * 0.5 - 0.1), 0.012, position_m.z - 1.4), 0.03, Color(0.08, 0.07, 0.07))
	put(flex.build(), Vector3.ZERO).reparent(stand)
	_spot(position_m + Vector3(0.0, 0.7, 0.0), aim_at, TUNGSTEN, opts, 4.0, 15.0, 44.0)
	return stand


# --- The land outside ---------------------------------------------------

# One block of the city's street wall, added to `kit`: a podium with shutters
# and a parapet, `from` and `to` its near corners along the avenue. `side` is
# which side of the avenue it stands on.
func _block(kit: ModelKit, side: float, from: float, to: float, height: float, pick: int) -> void:
	var face := 10.6
	var deep := 22.0
	var length := to - from
	var tone := STREET_CONCRETE.darkened(0.14 * SimMath.hash2(pick, 71))
	kit.box(Vector3(deep, height, length), Vector3(side * (face + deep * 0.5), height * 0.5, (from + to) * 0.5), tone)
	kit.box(Vector3(deep + 0.3, 0.3, length + 0.3), Vector3(side * (face + deep * 0.5), height + 0.15, (from + to) * 0.5), Color(0.2, 0.2, 0.23))
	kit.box(Vector3(0.1, 0.5, length), Vector3(side * (face - 0.05), 0.25, (from + to) * 0.5), tone.darkened(0.25))
	var shutters := 5
	for i in shutters:
		var z := from + length * (float(i) + 0.5) / float(shutters)
		var kind := SimMath.hash2(pick * 13 + i, 72)
		if kind < 0.65:
			kit.box(Vector3(0.12, 2.3, 3.2), Vector3(side * (face - 0.03), 1.15, z), Color(0.36, 0.38, 0.4).darkened(0.2 * kind))
			for slat in 6:
				kit.box(Vector3(0.14, 0.04, 3.2), Vector3(side * (face - 0.04), 0.3 + 0.36 * float(slat), z), Color(0.22, 0.23, 0.26))
		else:
			kit.box(Vector3(0.12, 1.3, 2.6), Vector3(side * (face - 0.03), 1.75, z), Color(0.14, 0.17, 0.21))
		if kind > 0.4 and kind < 0.5:
			# A Tollmen stripe sprayed across one.
			kit.box(Vector3(0.14, 0.34, 3.2), Vector3(side * (face - 0.05), 1.3, z), Palette.RAIDER_YELLOW)
	# The end that faces the cross street.
	for end: float in [-1.0, 1.0]:
		for i in 3:
			kit.box(Vector3(3.0, 2.2, 0.12), Vector3(side * (face + 3.5 + 6.5 * float(i)), 1.1, (from if end < 0.0 else to) + end * 0.03), Color(0.3, 0.32, 0.35))


# Through the middle door: the ring road, then the first avenue running dead
# straight east between its street walls until the haze closes it.
func _avenue_east() -> void:
	var door := DEPTH * 0.5
	var city := ModelKit.new()
	var blocks := [[27.0, 58.0, 3.1], [79.0, 110.0, 3.7], [131.0, 162.0, 4.4]]
	for i in blocks.size():
		for side: float in [-1.0, 1.0]:
			_block(city, side, blocks[i][0], blocks[i][1], blocks[i][2], i * 2 + int(side) + 3)
	# The apron in front of the doors, and a kerb each side of it.
	city.box(Vector3(WIDTH + 1.0, 0.04, 2.6), Vector3(0.0, -0.035, door + 1.6), BARE_CONCRETE.darkened(0.1))
	for bay in 3:
		for stripe in 5:
			city.box(Vector3(0.16, 0.012, 1.9), Vector3(BAY * float(bay - 1) - 1.4 + 0.7 * float(stripe), -0.012, door + 1.6), Palette.RAIDER_YELLOW.darkened(0.15), Vector3(0.0, 0.6, 0.0))
	# A long way down, something across the street with a yellow X on it.
	var far := 121.0
	city.box(Vector3(11.0, 2.9, 2.6), Vector3(-3.4, 1.45, far), Color(0.55, 0.4, 0.3), Vector3(0.0, 0.16, 0.0))
	city.box(Vector3(10.6, 0.8, 2.64), Vector3(-3.4, 2.0, far), Color(0.16, 0.18, 0.22), Vector3(0.0, 0.16, 0.0))
	for arm: float in [-1.0, 1.0]:
		city.box(Vector3(3.6, 0.5, 0.1), Vector3(-3.0, 1.5, far - 1.5), Garage.glow(Color(1.0, 0.82, 0.1), 0.35), Vector3(0.0, 0.16, arm * 0.7))
	put_outside(city.build(), Vector3.ZERO)

	# The hydrant across the road, leaking, and the green round it.
	var hydrant := ModelKit.new()
	hydrant.cylinder(4.6, 4.6, 0.012, 12, Vector3(0.3, 0.0, 0.4), Color(0.2, 0.36, 0.2))
	hydrant.cylinder(2.6, 2.6, 0.014, 10, Vector3(0.0, 0.002, 0.0), Color(0.3, 0.5, 0.26))
	hydrant.cylinder(1.5, 1.2, 0.016, 9, Vector3(0.4, 0.004, 0.3), Garage.glow(Color(0.55, 0.75, 0.8), 0.2))
	hydrant.cylinder(0.3, 0.36, 0.7, 8, Vector3(0.0, 0.35, 0.0), ENGINE_RED)
	hydrant.cylinder(0.12, 0.3, 0.16, 8, Vector3(0.0, 0.78, 0.0), ENGINE_RED.lightened(0.1))
	hydrant.cylinder(0.14, 0.14, 0.5, 6, Vector3(0.0, 0.5, 0.0), ENGINE_RED.darkened(0.15), Vector3(0.0, 0.0, HALF_PI))
	for tuft in 7:
		var around := TAU * float(tuft) / 7.0
		hydrant.blob(0.3, Vector3(cos(around) * 1.3, 0.1, sin(around) * 1.1), Color(0.33, 0.52, 0.25), Vector3(1.0, 0.7, 1.0), 0.4, tuft + 2)
	put_outside(hydrant.build(), Vector3(-2.7, 0.0, RING_ROAD + 9.6))

	# The first wrecks, the lamps down the pavements, and the dead signals.
	scenery("wreck", Vector3(3.1, 0.0, 36.0), 24.0)
	scenery("wreck", Vector3(-4.6, 0.0, 49.0), 190.0)
	scenery("wreck", Vector3(1.4, 0.0, 71.0), 100.0)
	scenery("wreck", Vector3(5.2, 0.0, 88.0), 8.0)
	scenery("wreck", Vector3(-2.2, 0.0, 99.0), 170.0)
	scenery("tire", Vector3(2.0, 0.0, 13.0), 0.0)
	for i in 5:
		for side: float in [-1.0, 1.0]:
			var z := 30.0 + 26.0 * float(i)
			if absf(fmod(z - RING_ROAD, 52.0) - 0.0) < 12.0 or absf(fmod(z - RING_ROAD, 52.0) - 52.0) < 12.0:
				continue
			scenery("deadTree", Vector3(side * 9.3, 0.0, z), 90.0 - 90.0 * side)
	for cross: float in [RING_ROAD + 52.0, RING_ROAD + 104.0]:
		scenery("cactus", Vector3(9.4, 0.0, cross - 11.5), 180.0)
		scenery("cactus", Vector3(-9.4, 0.0, cross + 11.5), 0.0)
	scenery("cactus", Vector3(9.4, 0.0, RING_ROAD + 11.0), 180.0)
	scenery("spire", Vector3(23.0, 3.1, 43.0), 20.0, 1.2)
	scenery("spire", Vector3(-24.0, 3.7, 93.0), 200.0, 1.5)
	scenery("spire", Vector3(25.0, 4.4, 146.0), 90.0, 1.6)
	scenery("rockB", Vector3(-7.0, 0.0, 30.5), 40.0, 0.7)
	# Along the ring road, north and south of the house.
	scenery("deadTree", Vector3(-17.0, 0.0, RING_ROAD - 9.5), 0.0)
	scenery("deadTree", Vector3(19.0, 0.0, RING_ROAD + 9.5), 180.0)
	scenery("wreck", Vector3(-15.0, 0.0, RING_ROAD + 3.0), 80.0)
	scenery("wreck", Vector3(21.0, 0.0, RING_ROAD - 2.0), 280.0)
	scenery("rockA", Vector3(-22.0, 0.0, 30.0), 0.0, 0.8)


# Behind the car: the last suburban road, as much as the back door shows.
func _road_west() -> void:
	var door := -DEPTH * 0.5
	scenery("spire", Vector3(-15.0, 0.0, door - 24.0), 120.0, 1.0, "suburban")
	scenery("spire", Vector3(16.0, 0.0, door - 40.0), 250.0, 1.0, "suburban")
	scenery("deadTree", Vector3(-10.5, 0.0, door - 14.0), 0.0, 1.0, "suburban")
	scenery("deadTree", Vector3(11.0, 0.0, door - 27.0), 90.0, 1.1, "suburban")
	scenery("shrub", Vector3(10.2, 0.0, door - 9.0), 0.0, 1.2, "suburban")
	scenery("shrub", Vector3(-10.4, 0.0, door - 30.0), 0.0, 1.4, "suburban")
	scenery("cactus", Vector3(-9.6, 0.0, door - 6.0), 90.0, 1.0, "suburban")
	scenery("wreck", Vector3(2.6, 0.0, door - 19.0), 200.0)
	scenery("wreck", Vector3(-3.2, 0.0, door - 33.0), 20.0)
