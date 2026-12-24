extends Garage

# Longwire Halt: a locomotive roundhouse where the railway leaves the sand for
# the grass, kept by Pip, the telegraph boy. See design/biomes/plains.md,
# section 7.
#
# Twelve bays of soot-black brick round a turntable, every arch bricked up but
# the east one. The car comes in through that arch nose first and stops on the
# turntable, where an engine would; when the shop opens the table swings it
# round to face the way out. This is the only turntable in the fifteen
# garages. Right of the arch is the telegraph desk with the one warm lamp in
# the room, and above it the wire wall: a spike for each station down the
# line. On the next road to the left stands a dead shunting engine.
#
# The floor is on the railway's embankment, so the grass outside lies lower.

const SOOT := Color("#3a3a41") # the brick
const SOOT_DARK := Color("#26272d")
const INFILL := Color("#54484a") # the brick the arches were stopped with
const STONE := Color("#737278")
const IRON := Color("#2d3138")
const IRON_WORN := Color("#59626d")
const RAIL_BRIGHT := Color("#8d949e")
const SETT := Color("#48464b") # the floor
const BRASS := Color("#c9a24a")
const FORM := Color("#efe4c4") # message forms
const BAIZE := Color("#2f6b4a")
const DESK_WOOD := Color("#4b3729")
const LAMP_YELLOW := Color(1.0, 0.8, 0.34)
const SKYLIGHT := Color(0.74, 0.82, 0.92)
const COLD := Color(0.72, 0.82, 1.0)
const ENGINE_GREEN := Color("#263733")
const BUFFER_RED := Color("#7d3a2f")
const BALLAST := Color("#7b7166")
const SIDES := 12
const RADIUS := 9.6 # to the middle of a bay's inner face
const WALL_HEIGHT := 6.2
const WALL_DEPTH := 0.45
const BRICK := Vector2(0.64, 0.29)
const ARCH_HALF := 1.9
const ARCH_SPRING := 2.5
const PIT_RADIUS := 3.7
const PIT_DEPTH := 1.0
const RAIL_TOP := 0.06
const LANTERN_RADIUS := 1.8 # the vent at the top of the roof
const LANTERN_HEIGHT := 8.4
const EMBANKMENT := 1.2
const HOOK_UP := 3.9
const HOOK_DOWN := 2.7
const TURN_SECONDS := 2.6
const HALF_PI := PI * 0.5
const STATIONS: Array[String] = ["STOCK JN", "NO.1 YARD", "NO.2 YARD", "CUTTING SHED", "VINE END", "CARBARN", "SUMP YARD", "TAPPING FLOOR", "EB"]
const SHEAVES: Array[float] = [0.3, 0.26, 0.22, 0.36, 0.04, 0.15, 0.1, 0.08, 0.06]

var _bays: Array[GarageWall] = []
var _table: Node3D
var _hook: Node3D
var _hook_tween: Tween
var _turn_tween: Tween
var _turned := false


func _build() -> void:
	camera_home = {"yaw_deg": 190.0, "tilt_deg": 9.0, "distance": 9.8}
	camera_limits = {"min_distance": 6.5, "max_distance": 11.0, "min_tilt_deg": 4.0, "max_tilt_deg": 50.0}

	# Morning: the sun is low and nearly dead ahead of the arch, so it lies
	# along the open road as far as the turntable.
	outside("", {"sun_yaw_deg": 12.0, "sun_elevation_deg": 24.0})
	(get_node("Land") as Node3D).position.y = -EMBANKMENT - GROUND_DROP
	ambience(Color(0.23, 0.26, 0.33))

	for bay in SIDES:
		var middle := 360.0 / float(SIDES) * float(bay)
		var half := 180.0 / float(SIDES)
		var corner := RADIUS / cos(deg_to_rad(half))
		var from := _on_ring(middle - half, corner, 0.0)
		var to := _on_ring(middle + half, corner, 0.0)
		_bays.append(wall_from(_bay(bay), Vector2(from.x, from.z), Vector2(to.x, to.z), WALL_HEIGHT))
		var slope := atan2(LANTERN_HEIGHT - WALL_HEIGHT, RADIUS - LANTERN_RADIUS)
		var outward := _on_ring(middle, 1.0, 0.0)
		piece(_roof_sector(bay), _on_ring(middle, RADIUS, WALL_HEIGHT), -(outward * sin(slope) + Vector3.UP * cos(slope)))
	walls = {"front": _bays[0], "right": _bays[3], "back": _bays[6], "left": _bays[9]}
	roof = piece(_lantern_and_crane(), Vector3(0.0, 5.3, 0.0), Vector3.DOWN)

	put(_floor(), Vector3.ZERO)
	put(_pit(), Vector3.ZERO)
	put(_roads(), Vector3.ZERO)
	_table = put(_bridge(), Vector3.ZERO)
	# The car comes in from the east, nose first, and leaves the same way.
	park_at(Vector3(0.0, RAIL_TOP, 0.0), 180.0)
	car_entry = Vector3(0.0, RAIL_TOP, RADIUS + 11.0)
	car_exit = Vector3(0.0, RAIL_TOP, RADIUS + 13.0)

	_crane_hook()
	_telegraph_office()
	_wire_wall()
	_dead_engine()
	_stores()

	# The light of the skylights, standing in the soot.
	var pane := (RADIUS + LANTERN_RADIUS) * 0.5 + 0.25
	for bay in SIDES:
		if bay % 2 == 1:
			continue
		var middle := 360.0 / float(SIDES) * float(bay)
		GarageAir.shaft(self, _on_ring(middle, pane, _roof_height(pane) - 0.1), _on_ring(middle + 90.0, 1.0, 0.0), _on_ring(middle, 0.75, 0.0), Vector3(0.05, -1.0, -0.12), {"color": COLD, "strength": 0.035, "fade": 0.1, "reach": 8.0, "dust": 12})

	# Cold light from above, the day through the arch, and one warm lamp.
	var overhead := lamp(Vector3(0.0, 6.6, 0.4), COLD, 2.3, 13.0)
	overhead.shadow_enabled = true
	overhead.shadow_blur = 2.0
	for around: float in [80.0, 200.0, 320.0]:
		lamp(_on_ring(around, 5.6, 5.4), COLD, 1.1, 9.5)
	lamp(Vector3(-0.4, 1.4, 7.4), Color(1.0, 0.88, 0.7), 0.8, 7.0)
	lamp(Vector3(0.0, -0.45, -2.3), COLD, 0.7, 4.2)

	_line_east()
	_yard_west()


func stage_changed(stage: String) -> void:
	match stage:
		"paying":
			_move_hook(HOOK_DOWN)
		"shopping":
			_move_hook(HOOK_UP)
			if not _turned:
				_turned = true
				_turn_tween = create_tween()
				_turn_tween.tween_method(_turn_to, 180.0, 360.0, TURN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		"leaving":
			if _turn_tween != null:
				_turn_tween.kill()
			_turn_to(360.0)


# Turns the table, and the car on it, to face `yaw_deg`.
func _turn_to(yaw_deg: float) -> void:
	car_yaw_deg = yaw_deg
	_table.rotation.y = -deg_to_rad(yaw_deg - 180.0)


func _move_hook(height: float) -> void:
	if _hook_tween != null:
		_hook_tween.kill()
	_hook_tween = create_tween()
	_hook_tween.tween_property(_hook, "position:y", height, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- Round the turntable -------------------------------------------------

# A point `radius` metres from the middle of the room toward `yaw_deg`.
static func _on_ring(yaw_deg: float, radius: float, height: float) -> Vector3:
	var yaw := deg_to_rad(yaw_deg)
	return Vector3(sin(yaw) * radius, height, cos(yaw) * radius)


# How high the roof is, `radius` metres from the middle.
static func _roof_height(radius: float) -> float:
	return lerpf(LANTERN_HEIGHT, WALL_HEIGHT, (radius - LANTERN_RADIUS) / (RADIUS - LANTERN_RADIUS))


# A box from `from` to `to`, for a wire, a rod or a beam at any angle.
static func _rod(kit: ModelKit, from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var way := to - from
	var length := way.length()
	kit.box(Vector3(thickness, thickness, length), (from + to) * 0.5, color, Vector3(-asin(way.y / length), atan2(way.x, way.z), 0.0))


static func _in_arch(across: float, up: float) -> bool:
	if up < ARCH_SPRING:
		return absf(across) < ARCH_HALF
	return across * across + (up - ARCH_SPRING) * (up - ARCH_SPRING) < ARCH_HALF * ARCH_HALF


# One bay of the wall in wall space (Garage.wall_from): brick in running bond
# with an arch in it, open for bay 0 and stopped with newer brick for the rest.
func _bay(bay: int) -> ArrayMesh:
	var kit := ModelKit.new()
	var length := 2.0 * RADIUS * tan(PI / float(SIDES))
	var middle := length * 0.5
	var open := bay == 0
	for row in int(ceil(WALL_HEIGHT / BRICK.y)):
		var y := BRICK.y * (float(row) + 0.5)
		var x := -BRICK.x * 0.5 if row % 2 == 1 else 0.0
		var column := 0
		while x < length - 0.01:
			var low := maxf(x, 0.0)
			var high := minf(x + BRICK.x, length)
			x += BRICK.x
			column += 1
			if high - low < 0.02:
				continue
			var at := (low + high) * 0.5
			var pick := bay * 7919 + row * 131 + column * 17
			var shade := (SimMath.hash2(pick, 1) - 0.5) * 0.26
			if _in_arch(at - middle, y):
				if not open:
					kit.box(Vector3(high - low, BRICK.y, 0.25), Vector3(at, y, 0.3), INFILL.lightened(shade) if shade > 0.0 else INFILL.darkened(-shade))
				continue
			var relief := 0.03 * SimMath.hash2(pick, 2)
			var tone := SOOT.lightened(shade) if shade > 0.0 else SOOT.darkened(-shade)
			if y > WALL_HEIGHT - 1.5:
				tone = tone.darkened(0.25) # where the smoke gathered
			kit.box(Vector3(high - low, BRICK.y, WALL_DEPTH + relief), Vector3(at, y, (WALL_DEPTH - relief) * 0.5), tone)
	# The arch ring and the jambs under it.
	var ring := ARCH_HALF + 0.14
	for stone in 13:
		var around := PI * float(stone) / 12.0
		kit.box(Vector3(0.38, 0.5, WALL_DEPTH + 0.08), Vector3(middle + cos(around) * ring, ARCH_SPRING + sin(around) * ring, WALL_DEPTH * 0.5 - 0.02), STONE.darkened(0.12 * float(stone % 2)), Vector3(0.0, 0.0, around))
	for side: float in [-1.0, 1.0]:
		for course in 5:
			kit.box(Vector3(0.38 if course % 2 == 0 else 0.3, 0.5, WALL_DEPTH + 0.08), Vector3(middle + side * ring, 0.25 + 0.5 * float(course), WALL_DEPTH * 0.5 - 0.02), STONE.darkened(0.12 * float(course % 2)))
		# The pier at each end of the bay, and the foot of the wall.
		kit.box(Vector3(0.5, WALL_HEIGHT, 0.24), Vector3(middle + side * (middle - 0.12), WALL_HEIGHT * 0.5, -0.08), SOOT_DARK)
		kit.box(Vector3(middle - ARCH_HALF - 0.3, 0.42, 0.1), Vector3(middle + side * (middle + ARCH_HALF + 0.3) * 0.5, 0.21, -0.04), SOOT_DARK)
	# The iron ring beam the roof stands on.
	kit.box(Vector3(length, 0.34, 0.26), Vector3(middle, WALL_HEIGHT - 0.17, -0.1), IRON)
	for rivet in 9:
		kit.box(Vector3(0.07, 0.07, 0.03), Vector3(length * (float(rivet) + 0.5) / 9.0, WALL_HEIGHT - 0.17, -0.24), IRON_WORN)
	return kit.build()


# One twelfth of the roof, in garage space: iron sheet rising to the lantern,
# with a sooty skylight in it and a riveted rafter down one edge.
func _roof_sector(bay: int) -> ArrayMesh:
	var kit := ModelKit.new()
	var middle := TAU / float(SIDES) * float(bay)
	var half := PI / float(SIDES)
	var slope := atan2(LANTERN_HEIGHT - WALL_HEIGHT, RADIUS - LANTERN_RADIUS)
	var bands := 10
	var outer_edge := RADIUS + 0.5
	var band := (outer_edge - LANTERN_RADIUS) / float(bands)
	var turn := Vector3(slope, middle, 0.0)
	for i in bands:
		var outer := outer_edge - band * float(i)
		var at := outer - band * 0.5
		var width := 2.0 * outer * tan(half) + 0.03
		var spot := _on_ring(rad_to_deg(middle), at, _roof_height(at))
		var sheet := IRON.darkened(0.12 + 0.18 * SimMath.hash2(bay * 31 + i, 3))
		if i == 4 or i == 5:
			# The skylight: glass gone grey, lit by the sky behind it.
			var glass := Garage.glow(SKYLIGHT.darkened(0.25 * SimMath.hash2(bay * 17 + i, 5)), 0.7)
			var across := Vector3(cos(middle), 0.0, -sin(middle))
			kit.box(Vector3(width * 0.66, 0.04, band / cos(slope)), spot, glass, turn)
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(width * 0.18, 0.08, band / cos(slope) + 0.01), spot + across * side * width * 0.42, sheet, turn)
				kit.box(Vector3(0.05, 0.1, band / cos(slope)), spot + across * side * width * 0.11 - Vector3(0.0, 0.03, 0.0), IRON, turn)
			if i == 4:
				kit.box(Vector3(width * 0.7, 0.1, 0.06), _on_ring(rad_to_deg(middle), outer - band, _roof_height(outer - band) - 0.03), IRON, turn)
		else:
			kit.box(Vector3(width, 0.08, band / cos(slope) + 0.01), spot, sheet, turn)
	# The rafter on this sector's right-hand edge, and the purlins across it.
	var edge := middle + half
	var from := _on_ring(rad_to_deg(edge), RADIUS / cos(half) - 0.1, WALL_HEIGHT - 0.2)
	var to := _on_ring(rad_to_deg(edge), LANTERN_RADIUS / cos(half), LANTERN_HEIGHT - 0.25)
	_rod(kit, from, to, 0.2, IRON)
	_rod(kit, from + Vector3(0.0, -0.14, 0.0), to + Vector3(0.0, -0.14, 0.0), 0.3, IRON.lightened(0.06))
	for plate in 7:
		var along := (float(plate) + 0.5) / 7.0
		kit.box(Vector3(0.34, 0.34, 0.34), from.lerp(to, along) + Vector3(0.0, -0.12, 0.0), IRON_WORN.darkened(0.3), Vector3(slope, edge, 0.0))
	for radius: float in [7.6, 4.2]:
		kit.box(Vector3(2.0 * radius * tan(half), 0.16, 0.16), _on_ring(rad_to_deg(middle), radius, _roof_height(radius) - 0.16), IRON.lightened(0.05), Vector3(0.0, middle, 0.0))
	# A strut from the wall up to the rafter.
	_rod(kit, _on_ring(rad_to_deg(edge), RADIUS / cos(half) - 0.15, WALL_HEIGHT - 1.3), from.lerp(to, 0.22) + Vector3(0.0, -0.2, 0.0), 0.12, IRON)
	return kit.build()


# The vent at the top of the roof and the travelling crane under the trusses.
func _lantern_and_crane() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(LANTERN_RADIUS * 2.0 + 0.5, LANTERN_RADIUS * 2.0 + 0.5, 0.3, SIDES, Vector3(0.0, LANTERN_HEIGHT - 0.2, 0.0), IRON)
	kit.cylinder(LANTERN_RADIUS * 1.5, LANTERN_RADIUS * 2.0, 0.9, SIDES, Vector3(0.0, LANTERN_HEIGHT + 0.4, 0.0), SOOT_DARK)
	kit.cylinder(LANTERN_RADIUS * 2.2, LANTERN_RADIUS * 2.2, 0.1, SIDES, Vector3(0.0, LANTERN_HEIGHT + 0.9, 0.0), IRON.darkened(0.2))
	# The crane: two girders across the room and the crab that runs on them.
	var span := RADIUS * 2.0 - 0.6
	for z: float in [-0.55, 0.55]:
		kit.box(Vector3(span, 0.42, 0.16), Vector3(0.0, 5.75, z), IRON.lightened(0.07))
		kit.box(Vector3(span, 0.06, 0.26), Vector3(0.0, 5.97, z), IRON_WORN.darkened(0.25))
		kit.box(Vector3(span, 0.06, 0.26), Vector3(0.0, 5.53, z), IRON)
		for stiffener in 15:
			kit.box(Vector3(0.05, 0.4, 0.2), Vector3(-span * 0.5 + span * (float(stiffener) + 0.5) / 15.0, 5.75, z), IRON)
	for x: float in [-span * 0.5 + 0.3, span * 0.5 - 0.3]:
		kit.box(Vector3(0.5, 0.5, 1.9), Vector3(x, 5.8, 0.0), IRON)
	kit.box(Vector3(1.1, 0.4, 1.5), Vector3(0.0, 6.15, 0.0), SOOT_DARK.lightened(0.1))
	kit.cylinder(0.5, 0.5, 0.9, 8, Vector3(0.0, 6.2, 0.0), IRON_WORN, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.3, 0.3, 0.3), Vector3(0.45, 6.45, 0.4), BRASS.darkened(0.2))
	return kit.build()


# The crane's chain and hook, over the car.
func _crane_hook() -> void:
	var kit := ModelKit.new()
	for link in 24:
		kit.box(Vector3(0.05, 0.1, 0.02) if link % 2 == 0 else Vector3(0.02, 0.1, 0.05), Vector3(0.0, 0.3 + 0.1 * float(link), 0.0), IRON_WORN)
	kit.box(Vector3(0.26, 0.3, 0.16), Vector3(0.0, 0.16, 0.0), IRON)
	kit.cylinder(0.24, 0.24, 0.06, 8, Vector3(0.0, 0.16, 0.0), BRASS.darkened(0.25), Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.05, 0.2, 0.05), Vector3(0.0, -0.08, 0.0), IRON_WORN)
	kit.box(Vector3(0.2, 0.05, 0.05), Vector3(0.07, -0.2, 0.0), IRON_WORN)
	kit.box(Vector3(0.05, 0.14, 0.05), Vector3(0.16, -0.14, 0.0), IRON_WORN)
	_hook = put(kit.build(), Vector3(0.0, HOOK_UP, 0.0))


# The floor: setts laid in rings round the pit, with a stone coping.
func _floor() -> ArrayMesh:
	var kit := ModelKit.new()
	var course := 0.66
	for ring in 10:
		var inner := PIT_RADIUS + course * float(ring)
		var outer := inner + course
		var count := int(round(TAU * (inner + outer) * 0.5 / (0.8 if ring == 0 else 1.15)))
		for i in count:
			var around := (float(i) + 0.5 * float(ring % 2)) / float(count) * TAU
			var shade := (SimMath.hash2(ring * 211 + i * 13, 7) - 0.5) * 0.2
			var tone := STONE.darkened(0.1) if ring == 0 else SETT
			tone = tone.lightened(shade) if shade > 0.0 else tone.darkened(-shade)
			# Neighbours overlap a little; each lies at its own height so they do not flicker.
			var lift := 0.004 * float(i % 2) + 0.008 * float(ring % 2)
			kit.box(Vector3(TAU * outer / float(count) + 0.02, 0.3, course + 0.03), _on_ring(rad_to_deg(around), (inner + outer) * 0.5, -0.162 + lift), tone, Vector3(0.0, around, 0.0))
	# Old oil.
	for stain in 7:
		var around := SimMath.hash2(stain, 11) * TAU
		var out := 4.6 + 4.0 * SimMath.hash2(stain, 12)
		kit.cylinder(1.3 + SimMath.hash2(stain, 13), 1.0, 0.01, 9, _on_ring(rad_to_deg(around), out, 0.006), Color(0.1, 0.1, 0.12))
	return kit.build()


# The pit: its wall, its floor, the ring rail the table's ends run on and the
# pier it turns about.
func _pit() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.cylinder(PIT_RADIUS * 2.0 + 0.3, PIT_RADIUS * 2.0 + 0.3, 0.1, 24, Vector3(0.0, -PIT_DEPTH - 0.05, 0.0), Color(0.11, 0.11, 0.13))
	for i in 24:
		var around := float(i) / 24.0 * TAU
		var shade := 0.18 * SimMath.hash2(i, 21)
		kit.box(Vector3(2.0 * (PIT_RADIUS + 0.3) * tan(PI / 24.0) + 0.02, PIT_DEPTH, 0.3), _on_ring(rad_to_deg(around), PIT_RADIUS + 0.15, -PIT_DEPTH * 0.5 - 0.01), SOOT.darkened(0.1 + shade), Vector3(0.0, around, 0.0))
		kit.box(Vector3(0.9, 0.1, 0.1), _on_ring(rad_to_deg(around), 3.25, -PIT_DEPTH + 0.05), RAIL_BRIGHT.darkened(0.3), Vector3(0.0, around, 0.0))
	kit.cylinder(1.3, 1.6, 0.5, 10, Vector3(0.0, -PIT_DEPTH + 0.25, 0.0), STONE.darkened(0.3))
	kit.cylinder(0.6, 0.6, 0.22, 8, Vector3(0.0, -PIT_DEPTH + 0.6, 0.0), IRON_WORN)
	kit.cylinder(2.2, 1.8, 0.012, 9, Vector3(1.2, -PIT_DEPTH + 0.008, -1.5), Color(0.05, 0.05, 0.07))
	return kit.build()


# The twelve roads: rails let into the floor from the pit to each arch, bright
# on the one road still used, with a baulk across the end of each of the rest.
func _roads() -> ArrayMesh:
	var kit := ModelKit.new()
	var from := PIT_RADIUS + 0.02
	var to := RADIUS + WALL_DEPTH
	for road in SIDES:
		var around := TAU / float(SIDES) * float(road)
		var across := Vector3(cos(around), 0.0, -sin(around))
		var steel := RAIL_BRIGHT if road == 0 else IRON_WORN.lerp(Palette.RUST_DARK, 0.25 + 0.3 * SimMath.hash2(road, 31)).darkened(0.25)
		var end := to if road == 0 else RADIUS - 0.6
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.08, RAIL_TOP, end - from), _on_ring(rad_to_deg(around), (from + end) * 0.5, RAIL_TOP * 0.5) + across * side * CarBody.HALF_TRACK, steel, Vector3(0.0, around, 0.0))
		if road != 0:
			kit.box(Vector3(2.3, 0.36, 0.3), _on_ring(rad_to_deg(around), RADIUS - 0.45, 0.2), DESK_WOOD.lightened(0.1), Vector3(0.0, around, 0.0))
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0.16, 0.5, 0.5), _on_ring(rad_to_deg(around), RADIUS - 0.7, 0.25) + across * side * CarBody.HALF_TRACK, IRON, Vector3(0.0, around, 0.0))
	return kit.build()


# The turntable: a girder bridge across the pit, with the road's two rails on
# its deck. Built along Z about the middle of the room; the node turns.
func _bridge() -> ArrayMesh:
	var kit := ModelKit.new()
	var length := PIT_RADIUS * 2.0 - 0.1
	var plates := 8
	for plate in plates:
		var z := -length * 0.5 + length * (float(plate) + 0.5) / float(plates)
		kit.box(Vector3(2.9, 0.1, length / float(plates) - 0.02), Vector3(0.0, -0.02, z), IRON.lightened(0.05 + 0.1 * SimMath.hash2(plate, 41)))
		for x: float in [-1.2, 0.0, 1.2]:
			kit.box(Vector3(0.05, 0.02, 0.05), Vector3(x, 0.035, z - 0.3), IRON_WORN)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.08, 0.03, length), Vector3(side * CarBody.HALF_TRACK, RAIL_TOP - 0.015, 0.0), RAIL_BRIGHT)
		# The plate girder, deepest in the middle, and its stiffeners.
		kit.box(Vector3(0.16, 0.7, length), Vector3(side * 1.53, -0.24, 0.0), IRON)
		kit.box(Vector3(0.14, 0.34, length * 0.55), Vector3(side * 1.53, -0.72, 0.0), IRON)
		kit.box(Vector3(0.32, 0.06, length), Vector3(side * 1.53, 0.1, 0.0), IRON_WORN)
		for rib in 9:
			kit.box(Vector3(0.06, 0.66, 0.06), Vector3(side * 1.63, -0.22, -length * 0.5 + length * (float(rib) + 0.5) / 9.0), IRON.lightened(0.1))
		# The wheels at each end, on the ring rail.
		for end: float in [-1.0, 1.0]:
			kit.cylinder(0.5, 0.5, 0.14, 10, Vector3(side * 1.1, -PIT_DEPTH + 0.35, end * 3.06), IRON_WORN, Vector3(0.0, 0.0, HALF_PI))
			kit.box(Vector3(0.3, 0.5, 0.4), Vector3(side * 1.1, -0.35, end * 3.06), IRON)
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(3.2, 0.5, 0.24), Vector3(0.0, -0.22, end * (length * 0.5 - 0.12)), IRON.lightened(0.04))
		# The bolt that locks it to a road, and its lever.
		kit.box(Vector3(0.3, 0.1, 0.5), Vector3(end * 1.15, 0.08, end * (length * 0.5 - 0.3)), IRON_WORN.darkened(0.2))
		_rod(kit, Vector3(end * 1.15, 0.1, end * (length * 0.5 - 0.5)), Vector3(end * 1.15, 0.75, end * (length * 0.5 - 0.95)), 0.05, IRON_WORN)
	kit.box(Vector3(1.1, 0.5, 1.1), Vector3(0.0, -0.3, 0.0), IRON)
	return kit.build()


# --- By the open arch ---------------------------------------------------

# The telegraph office, which is a desk: key and sounder on green baize, a
# message pad, a tall stool, and the only warm lamp in the room.
func _telegraph_office() -> void:
	var bay := _bays[1]
	var desk := ModelKit.new()
	desk.box(Vector3(1.8, 0.06, 0.82), Vector3(0.0, 0.95, 0.0), DESK_WOOD.lightened(0.12))
	desk.box(Vector3(1.56, 0.014, 0.62), Vector3(0.0, 0.985, 0.04), BAIZE)
	for x: float in [-0.62, 0.62]:
		desk.box(Vector3(0.5, 0.92, 0.74), Vector3(x, 0.46, 0.0), DESK_WOOD)
		for drawer in 3:
			desk.box(Vector3(0.42, 0.24, 0.02), Vector3(x, 0.2 + 0.28 * float(drawer), 0.375), DESK_WOOD.lightened(0.1))
			desk.box(Vector3(0.05, 0.04, 0.04), Vector3(x, 0.2 + 0.28 * float(drawer), 0.39), BRASS)
	# Pigeonholes along the back, with forms in them.
	desk.box(Vector3(1.8, 0.56, 0.24), Vector3(0.0, 1.26, -0.29), DESK_WOOD.darkened(0.15))
	for hole in 6:
		var x := -0.75 + 0.3 * float(hole)
		desk.box(Vector3(0.25, 0.2, 0.02), Vector3(x, 1.38, -0.165), SOOT_DARK)
		desk.box(Vector3(0.25, 0.2, 0.02), Vector3(x, 1.13, -0.165), SOOT_DARK)
		if hole % 3 != 1:
			desk.box(Vector3(0.2, 0.05 + 0.08 * SimMath.hash2(hole, 51), 0.1), Vector3(x, 1.07, -0.12), FORM)
		if hole % 2 == 0:
			desk.box(Vector3(0.2, 0.04 + 0.06 * SimMath.hash2(hole, 52), 0.1), Vector3(x, 1.31, -0.12), FORM.darkened(0.08))
	# The key, the sounder in its hood, the pad and a pencil.
	desk.box(Vector3(0.2, 0.02, 0.11), Vector3(0.32, 1.0, 0.16), DESK_WOOD.darkened(0.3))
	desk.box(Vector3(0.17, 0.015, 0.025), Vector3(0.32, 1.035, 0.16), BRASS)
	desk.cylinder(0.05, 0.05, 0.03, 7, Vector3(0.4, 1.055, 0.16), SOOT_DARK)
	desk.cylinder(0.03, 0.03, 0.03, 6, Vector3(0.25, 1.02, 0.16), BRASS)
	desk.box(Vector3(0.24, 0.2, 0.16), Vector3(-0.2, 1.09, -0.04), DESK_WOOD.lightened(0.05))
	desk.box(Vector3(0.18, 0.14, 0.02), Vector3(-0.2, 1.08, 0.045), SOOT_DARK)
	desk.cylinder(0.05, 0.05, 0.08, 6, Vector3(-0.24, 1.05, 0.07), BRASS)
	desk.cylinder(0.05, 0.05, 0.08, 6, Vector3(-0.16, 1.05, 0.07), BRASS)
	desk.box(Vector3(0.24, 0.035, 0.32), Vector3(0.02, 1.01, 0.2), FORM, Vector3(0.0, 0.12, 0.0))
	desk.box(Vector3(0.012, 0.012, 0.16), Vector3(0.13, 1.035, 0.24), LAMP_YELLOW.darkened(0.2), Vector3(0.0, 0.7, 0.0))
	# The oil lamp.
	desk.cylinder(0.12, 0.17, 0.06, 8, Vector3(-0.66, 1.02, 0.1), BRASS)
	desk.cylinder(0.14, 0.14, 0.08, 8, Vector3(-0.66, 1.09, 0.1), BRASS.darkened(0.1))
	desk.cylinder(0.07, 0.11, 0.24, 7, Vector3(-0.66, 1.25, 0.1), Garage.glow(LAMP_YELLOW, 0.92))
	desk.cylinder(0.05, 0.07, 0.04, 6, Vector3(-0.66, 1.38, 0.1), BRASS.darkened(0.3))
	# The stool.
	desk.cylinder(0.36, 0.36, 0.06, 9, Vector3(0.1, 0.8, 0.85), DESK_WOOD.lightened(0.2))
	for leg in 4:
		var around := float(leg) / 4.0 * TAU + 0.6
		desk.box(Vector3(0.045, 0.8, 0.045), Vector3(0.1 + sin(around) * 0.17, 0.39, 0.85 + cos(around) * 0.17), DESK_WOOD, Vector3(-cos(around) * 0.12, 0.0, sin(around) * 0.12))
	desk.cylinder(0.5, 0.5, 0.03, 9, Vector3(0.1, 0.3, 0.85), IRON_WORN)
	var along := bay.length * 0.5 - 0.2
	bay.mount(desk.build(), along, 0.0, 0.66)
	# Kit X runs to the viewer's left, so the lamp at -0.66 is that much further along.
	var flame := lamp(Garage.to_godot(bay.point(along + 0.66, 1.3, 0.78)), LAMP_YELLOW, 2.4, 6.0)
	flicker(flame)
	flame.omni_attenuation = 1.0

	# The wire: up the wall from the desk, to an insulator over the arch.
	var wire := ModelKit.new()
	wire.box(Vector3(0.025, 4.0, 0.025), Vector3(0.0, 2.0, 0.02), SOOT_DARK)
	for clip in 5:
		wire.box(Vector3(0.07, 0.03, 0.04), Vector3(0.0, 0.4 + 0.8 * float(clip), 0.02), IRON_WORN)
	bay.mount(wire.build(), along - 0.7, 1.3, 0.0)
	var insulator := ModelKit.new()
	insulator.box(Vector3(0.5, 0.06, 0.3), Vector3(0.0, 0.0, 0.15), IRON)
	for x: float in [-0.16, 0.16]:
		insulator.cylinder(0.08, 0.11, 0.14, 7, Vector3(x, 0.1, 0.24), FORM)
	_bays[0].mount(insulator.build(), _bays[0].length * 0.5 + 1.2, 5.25, 0.0)
	bay.mount(signboard("LONGWIRE HALT", {"height": 0.24, "board": SOOT_DARK.darkened(0.2), "ink": FORM}), bay.length * 0.5, 3.45, 0.02)
	var run := ModelKit.new()
	_rod(run, Garage.to_godot(bay.point(along - 0.7, 5.3, 0.03)), Garage.to_godot(_bays[0].point(_bays[0].length * 0.5 + 1.2, 5.42, 0.24)), 0.025, SOOT_DARK)
	bay.adopt(put(run.build(), Vector3.ZERO))


# The wire wall: a spike for each station down the line, its name painted over
# it, and what that station has sent stuck on it. The last has only a call sign.
func _wire_wall() -> void:
	var bay_degrees := 360.0 / float(SIDES)
	for station in STATIONS.size():
		var around := 20.0 + 12.0 * float(station)
		var bay := int(round(around / bay_degrees))
		var on := _bays[bay]
		var along := on.length * 0.5 + RADIUS * tan(deg_to_rad(around - bay_degrees * float(bay)))
		var thick: float = SHEAVES[station]
		var kit := ModelKit.new()
		kit.box(Vector3(0.14, 0.14, 0.02), Vector3(0.0, 0.0, 0.01), IRON)
		kit.box(Vector3(0.022, 0.022, 0.52), Vector3(0.0, 0.0, 0.26), IRON_WORN)
		var sheets := maxi(1, int(thick / 0.05))
		for sheet in sheets:
			var tilt := (SimMath.hash2(station * 13 + sheet, 61) - 0.5) * 0.5
			kit.box(Vector3(0.2, 0.27, thick / float(sheets) - 0.004), Vector3(0.0, -0.05, 0.05 + thick * (float(sheet) + 0.5) / float(sheets)), FORM.darkened(0.14 * SimMath.hash2(station * 7 + sheet, 62)), Vector3(0.0, 0.0, tilt))
		on.mount(kit.build(), along, 2.15, 0.0)
		var last := station == STATIONS.size() - 1
		var board := signboard(STATIONS[station], {"height": 0.2 if last else 0.11, "board": SOOT_DARK.darkened(0.25), "ink": FORM, "pad": 0.05})
		(board.get_child(0) as Node3D).visible = not last
		on.mount(board, along, 2.62 if not last else 2.7, 0.02)


# The dead shunting engine on the next road, smokebox open, which gives up its
# parts a piece at a time. Its front is toward the turntable.
func _dead_engine() -> void:
	var kit := ModelKit.new()
	var steel := IRON_WORN
	kit.box(Vector3(1.9, 0.3, 5.3), Vector3(0.0, 1.0, 0.0), IRON)
	for axle in 3:
		var z := -1.55 + 1.55 * float(axle)
		for side: float in [-1.0, 1.0]:
			if axle == 2 and side < 0.0:
				continue # this wheel went to another engine
			kit.cylinder(1.1, 1.1, 0.14, 12, Vector3(side * CarBody.HALF_TRACK, RAIL_TOP + 0.55, z), IRON.lightened(0.05), Vector3(0.0, 0.0, HALF_PI))
			kit.cylinder(0.36, 0.36, 0.2, 8, Vector3(side * CarBody.HALF_TRACK, RAIL_TOP + 0.55, z), steel, Vector3(0.0, 0.0, HALF_PI))
	# Timber packing where the wheel was.
	for block in 4:
		kit.box(Vector3(0.9, 0.2, 0.26) if block % 2 == 0 else Vector3(0.26, 0.2, 0.9), Vector3(-0.8, 0.1 + 0.2 * float(block), 1.55), DESK_WOOD.lightened(0.12 * float(block % 2)))
	# Boiler, bands, smokebox with its door swung open, chimney and dome.
	kit.cylinder(1.45, 1.45, 3.3, 12, Vector3(0.0, 2.05, 0.75), ENGINE_GREEN, Vector3(HALF_PI, 0.0, 0.0))
	for band: float in [0.0, 1.1]:
		kit.cylinder(1.49, 1.49, 0.06, 12, Vector3(0.0, 2.05, band), BRASS.darkened(0.35), Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(1.56, 1.56, 0.6, 12, Vector3(0.0, 2.05, 2.62), SOOT_DARK, Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(1.26, 1.26, 0.03, 12, Vector3(0.0, 2.05, 2.93), Color(0.04, 0.04, 0.05), Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(1.34, 1.34, 0.08, 12, Vector3(-0.9, 2.05, 3.58), SOOT_DARK.lightened(0.08), Vector3(HALF_PI, deg_to_rad(-105.0), 0.0))
	kit.cylinder(0.2, 0.2, 0.12, 7, Vector3(-0.96, 2.05, 3.6), BRASS.darkened(0.2), Vector3(HALF_PI, deg_to_rad(-105.0), 0.0))
	kit.cylinder(0.52, 0.42, 0.85, 8, Vector3(0.0, 3.2, 2.6), SOOT_DARK)
	kit.cylinder(0.62, 0.62, 0.08, 8, Vector3(0.0, 3.64, 2.6), IRON)
	kit.cylinder(0.56, 0.7, 0.3, 10, Vector3(0.0, 2.9, 1.0), BRASS)
	kit.blob(0.31, Vector3(0.0, 3.08, 1.0), BRASS, Vector3(1.0, 0.75, 1.0), 0.03, 4)
	kit.cylinder(0.14, 0.18, 0.3, 6, Vector3(0.0, 2.92, 0.0), BRASS.darkened(0.15))
	# One side tank still on; the other is off, and the boiler shows.
	kit.box(Vector3(0.44, 1.0, 2.7), Vector3(0.9, 1.95, 0.8), ENGINE_GREEN.lightened(0.05))
	kit.box(Vector3(0.46, 0.06, 2.74), Vector3(0.9, 2.46, 0.8), IRON)
	for bracket: float in [-0.2, 1.8]:
		kit.box(Vector3(0.4, 0.08, 0.08), Vector3(-0.88, 1.5, bracket), Palette.RUST)
	# Cab, bunker, and the buffer beams in what is left of their red.
	kit.box(Vector3(2.0, 1.8, 1.4), Vector3(0.0, 2.3, -1.7), ENGINE_GREEN)
	kit.box(Vector3(2.24, 0.08, 1.7), Vector3(0.0, 3.25, -1.7), IRON)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.03, 0.62, 0.66), Vector3(side * 1.01, 2.72, -1.7), Color(0.05, 0.05, 0.06))
		kit.cylinder(0.42, 0.42, 0.03, 9, Vector3(side * 0.55, 2.9, -0.99), Color(0.05, 0.05, 0.06), Vector3(HALF_PI, 0.0, 0.0))
		kit.box(Vector3(0.4, 0.46, 0.85), Vector3(side * 0.95, 0.78, 2.15), IRON.lightened(0.08))
	kit.box(Vector3(0.02, 0.2, 0.42), Vector3(1.02, 2.0, -1.7), BRASS)
	kit.box(Vector3(1.9, 1.0, 0.7), Vector3(0.0, 1.7, -2.72), ENGINE_GREEN.darkened(0.1))
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(2.2, 0.44, 0.14), Vector3(0.0, 1.0, end * 2.72 - (0.35 if end < 0.0 else 0.0)), BUFFER_RED)
		for side: float in [-1.0, 1.0]:
			kit.cylinder(0.26, 0.26, 0.4, 7, Vector3(side * 0.75, 1.0, end * 2.98 - (0.35 if end < 0.0 else 0.0)), IRON, Vector3(HALF_PI, 0.0, 0.0))
			kit.cylinder(0.46, 0.46, 0.06, 9, Vector3(side * 0.75, 1.0, end * 3.2 - (0.35 if end < 0.0 else 0.0)), steel, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.07, 0.12, 3.2), Vector3(0.94, RAIL_TOP + 0.4, 0.0), steel)
	# Rust, where the weather came in under the skylight.
	for streak in 6:
		kit.box(Vector3(0.05, 0.3 + 0.3 * SimMath.hash2(streak, 71), 0.24), Vector3(0.735 * (1.0 if streak % 2 == 0 else -1.0), 2.05, -0.4 + 0.45 * float(streak)), Palette.RUST.darkened(0.2))
	# It stands as tall as the camera orbits, so it goes when the camera comes round.
	piece(null, _on_ring(330.0, 5.3, 0.0), -_on_ring(330.0, 1.0, 0.0)).adopt(put(kit.build(), _on_ring(330.0, 6.75, 0.0), 150.0))

	# What has come off it, on the floor beside the road.
	var parts := ModelKit.new()
	parts.cylinder(1.1, 1.1, 0.14, 12, Vector3(0.0, 0.55, 0.14), IRON.lightened(0.05), Vector3(HALF_PI - 0.22, 0.0, 0.0))
	parts.cylinder(0.36, 0.36, 0.2, 8, Vector3(0.0, 0.55, 0.14), steel, Vector3(HALF_PI - 0.22, 0.0, 0.0))
	for trestle: float in [0.9, 2.5]:
		parts.box(Vector3(0.12, 0.5, 0.5), Vector3(trestle, 0.25, 0.5), DESK_WOOD.lightened(0.1))
	parts.box(Vector3(2.3, 0.1, 0.07), Vector3(1.7, 0.56, 0.5), steel)
	parts.box(Vector3(2.0, 0.07, 0.07), Vector3(1.7, 0.56, 0.62), Palette.RUST.lerp(IRON, 0.4))
	_bays[10].mount(parts.build(), _bays[10].length * 0.5 + 0.8, 0.0, 0.0)


# Round the rest of the wall: the oil cans racked by size, parcels sent on
# from down the line, coal, sleepers and a ladder.
func _stores() -> void:
	var rack := ModelKit.new()
	for shelf in 3:
		var y := 0.42 + 0.5 * float(shelf)
		rack.box(Vector3(1.9, 0.04, 0.3), Vector3(0.0, y, 0.15), IRON_WORN.darkened(0.2))
		var cans := 6 + shelf * 2
		for can in cans:
			var size := (0.26 - 0.07 * float(shelf)) * (1.0 - 0.45 * float(can) / float(cans))
			var x := 0.85 - 1.7 * (float(can) + 0.5) / float(cans)
			var tin := BRASS.darkened(0.15) if (can + shelf) % 3 == 0 else IRON_WORN.lightened(0.12)
			rack.cylinder(size * 0.9, size, size * 1.1, 7, Vector3(x, y + 0.02 + size * 0.55, 0.15), tin)
			rack.cylinder(0.01, size * 0.35, size * 0.9, 5, Vector3(x + size * 0.3, y + 0.02 + size * 1.25, 0.15), tin, Vector3(0.0, 0.0, -0.7))
	for x: float in [-0.95, 0.95]:
		rack.box(Vector3(0.05, 1.75, 0.3), Vector3(x, 0.875, 0.15), IRON)
	_bays[2].mount(rack.build(), _bays[2].length * 0.5 + 0.6, 0.0, 0.3)

	# A sack truck of parcels in brown paper, each with a label in a neat hand.
	var truck := ModelKit.new()
	truck.box(Vector3(0.7, 0.06, 0.5), Vector3(0.0, 0.2, 0.0), IRON_WORN)
	for x: float in [-0.3, 0.3]:
		truck.box(Vector3(0.05, 1.3, 0.05), Vector3(x, 0.8, -0.26), IRON_WORN, Vector3(0.14, 0.0, 0.0))
		truck.cylinder(0.26, 0.26, 0.07, 8, Vector3(x * 1.2, 0.13, -0.2), IRON, Vector3(0.0, 0.0, HALF_PI))
	var paper := Color("#9a7550")
	var parcels: Array[Vector3] = [Vector3(0.0, 0.43, 0.02), Vector3(-0.08, 0.78, 0.0), Vector3(0.12, 1.05, -0.02)]
	for i in parcels.size():
		var size := Vector3(0.6 - 0.12 * float(i), 0.38 - 0.06 * float(i), 0.42 - 0.06 * float(i))
		truck.box(size, parcels[i], paper.darkened(0.1 * float(i % 2)), Vector3(0.0, 0.2 * float(i) - 0.1, 0.0))
		truck.box(Vector3(size.x + 0.01, 0.02, size.z + 0.01), parcels[i], Palette.ROPE_DARK, Vector3(0.0, 0.2 * float(i) - 0.1, 0.0))
		truck.box(Vector3(0.16, 0.1, 0.01), parcels[i] + Vector3(0.05, 0.03, size.z * 0.5 + 0.005), FORM, Vector3(0.0, 0.2 * float(i) - 0.1, 0.0))
	_bays[2].mount(truck.build(), _bays[2].length * 0.5 - 1.3, 0.0, 0.7, 25.0)

	# Coal, with the shovel left in it.
	var coal := ModelKit.new()
	for lump in 9:
		var out := 0.9 * SimMath.hash2(lump, 81)
		var around := SimMath.hash2(lump, 82) * PI
		coal.blob(0.5 + 0.3 * SimMath.hash2(lump, 83), Vector3(cos(around) * out, 0.15 + 0.25 * (1.0 - out), 0.25 + sin(around) * out * 0.6), Color(0.07, 0.07, 0.08).lightened(0.06 * float(lump % 3)), Vector3(1.0, 0.6, 1.0), 0.35, lump + 3)
	coal.box(Vector3(0.04, 1.2, 0.04), Vector3(0.5, 0.9, 0.5), DESK_WOOD.lightened(0.2), Vector3(-0.35, 0.0, 0.2))
	coal.box(Vector3(0.26, 0.3, 0.03), Vector3(0.4, 0.35, 0.72), IRON_WORN, Vector3(-0.35, 0.0, 0.2))
	_bays[4].mount(coal.build(), _bays[4].length * 0.5, 0.0, 0.2)

	# Sleepers stacked, and rail chairs on top.
	var sleepers := ModelKit.new()
	for layer in 3:
		for i in 4 - layer:
			var across := layer % 2 == 1
			sleepers.box(Vector3(0.26, 0.14, 2.4) if across else Vector3(2.4, 0.14, 0.26), Vector3((-0.75 + 0.5 * float(i) + 0.25 * float(layer)) if across else 0.0, 0.07 + 0.14 * float(layer), 0.6 if across else (0.15 + 0.3 * float(i) + 0.15 * float(layer))), DESK_WOOD.darkened(0.1 + 0.2 * SimMath.hash2(layer * 5 + i, 91)))
	for chair in 3:
		sleepers.box(Vector3(0.3, 0.12, 0.2), Vector3(-0.6 + 0.6 * float(chair), 0.48, 0.5), Palette.RUST.lerp(IRON, 0.4))
	_bays[8].mount(sleepers.build(), _bays[8].length * 0.5, 0.0, 0.2)
	_bays[9].mount(GarageProps.ladder(4.6, DESK_WOOD.lightened(0.15)), _bays[9].length * 0.5 + 1.2, 0.0, 0.25)
	# A bench with a vice, in the room's colours.
	var bench := ModelKit.new()
	bench.box(Vector3(2.4, 0.09, 0.7), Vector3(0.0, 0.9, 0.0), DESK_WOOD.lightened(0.15))
	for x: float in [-1.1, 1.1]:
		for z: float in [-0.27, 0.27]:
			bench.box(Vector3(0.09, 0.86, 0.09), Vector3(x, 0.43, z), IRON)
	bench.box(Vector3(2.3, 0.05, 0.6), Vector3(0.0, 0.3, 0.0), DESK_WOOD.darkened(0.1))
	bench.box(Vector3(0.3, 0.18, 0.2), Vector3(-0.8, 1.03, 0.2), IRON_WORN)
	bench.box(Vector3(0.1, 0.1, 0.34), Vector3(-0.8, 1.13, 0.24), IRON)
	bench.cylinder(0.2, 0.24, 0.26, 7, Vector3(0.5, 1.07, -0.1), BRASS.darkened(0.2))
	bench.box(Vector3(0.5, 0.03, 0.06), Vector3(0.0, 0.96, 0.15), IRON_WORN, Vector3(0.0, 0.4, 0.0))
	bench.box(Vector3(0.6, 0.4, 0.45), Vector3(0.6, 0.53, 0.0), SOOT.lightened(0.1))
	_bays[5].mount(bench.build(), _bays[5].length * 0.5, 0.0, 0.5)
	# Two drums and a bucket of sand by the engine.
	for i in 2:
		_bays[11].mount(GarageProps.barrel(SOOT.lightened(0.08), IRON), 0.7 + 0.72 * float(i), 0.0, 0.5 + 0.2 * float(i))


# --- The land outside ---------------------------------------------------

# Through the arch: the embankment and the rails running dead straight east,
# the telegraph poles going with them, and a water tower.
func _line_east() -> void:
	var ground := -EMBANKMENT
	var bank := ModelKit.new()
	# The bank the roundhouse stands on: a ring, so the pit stays open.
	for i in 24:
		var around := float(i) / 24.0 * TAU
		bank.box(Vector3(2.0 * (RADIUS + 3.2) * tan(PI / 24.0) + 0.05, EMBANKMENT, 3.0), _on_ring(rad_to_deg(around), RADIUS + 1.7, ground * 0.5 - 0.03), BALLAST.darkened(0.08), Vector3(0.0, around, 0.0))
	bank.box(Vector3(5.4, EMBANKMENT * 0.5, 200.0), Vector3(0.0, ground * 0.25 - 0.045, 100.0), BALLAST)
	bank.box(Vector3(7.6, EMBANKMENT * 0.5, 200.0), Vector3(0.0, ground * 0.75 - 0.04, 100.0), BALLAST.darkened(0.12))
	put_outside(bank.build(), Vector3.ZERO)
	put_outside(GarageProps.rail_track(190.0, RAIL_BRIGHT, DESK_WOOD), Vector3(0.0, RAIL_TOP - 0.14, RADIUS + WALL_DEPTH))

	var poles := ModelKit.new()
	var tops: Array[Vector3] = []
	for i in 6:
		var foot := Vector3(4.7, ground, 15.0 + 27.0 * float(i))
		poles.cylinder(0.16, 0.24, 7.6, 6, foot + Vector3(0.0, 3.8, 0.0), DESK_WOOD.lightened(0.1))
		poles.box(Vector3(1.7, 0.1, 0.1), foot + Vector3(0.0, 6.9, 0.0), DESK_WOOD)
		for x: float in [-0.7, -0.3, 0.3, 0.7]:
			poles.cylinder(0.07, 0.1, 0.14, 6, foot + Vector3(x, 7.02, 0.0), FORM)
		tops.append(foot + Vector3(-0.3, 7.08, 0.0))
	var arch_top := Garage.to_godot(_bays[0].point(_bays[0].length * 0.5 + 1.2, 5.42, -WALL_DEPTH - 0.1))
	_rod(poles, arch_top, tops[0], 0.03, SOOT_DARK)
	for i in tops.size() - 1:
		_rod(poles, tops[i], tops[i + 1], 0.03, SOOT_DARK)
		_rod(poles, tops[i] + Vector3(0.6, 0.0, 0.0), tops[i + 1] + Vector3(0.6, 0.0, 0.0), 0.03, SOOT_DARK)
	put_outside(poles.build(), Vector3.ZERO)

	# The water tower, on the north side of the line.
	var tower := ModelKit.new()
	var tank := Palette.RUST.lerp(IRON_WORN, 0.5)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			tower.box(Vector3(0.22, 6.0, 0.22), Vector3(x * 1.7, 3.0, z * 1.7), DESK_WOOD.lightened(0.05), Vector3(-z * 0.07, 0.0, x * 0.07))
	for brace in 2:
		var y := 1.6 + 2.4 * float(brace)
		for side: float in [-1.0, 1.0]:
			tower.box(Vector3(3.8, 0.12, 0.12), Vector3(0.0, y, side * 1.75), DESK_WOOD, Vector3(0.0, 0.0, side * 0.5))
			tower.box(Vector3(0.12, 0.12, 3.8), Vector3(side * 1.75, y, 0.0), DESK_WOOD, Vector3(side * 0.5, 0.0, 0.0))
	tower.box(Vector3(4.2, 0.2, 4.2), Vector3(0.0, 6.0, 0.0), DESK_WOOD.darkened(0.1))
	tower.cylinder(4.4, 4.4, 3.0, 12, Vector3(0.0, 7.6, 0.0), tank)
	for hoop: float in [6.5, 7.6, 8.7]:
		tower.cylinder(4.5, 4.5, 0.1, 12, Vector3(0.0, hoop, 0.0), IRON)
	tower.cylinder(0.4, 4.8, 1.1, 12, Vector3(0.0, 9.65, 0.0), IRON.lightened(0.1))
	_rod(tower, Vector3(2.0, 6.6, 0.0), Vector3(5.2, 5.2, 0.0), 0.22, IRON_WORN)
	tower.box(Vector3(0.1, 1.6, 0.1), Vector3(5.2, 4.4, 0.0), Palette.ROPE)
	put_outside(tower.build(), Vector3(-8.6, ground, 44.0))

	for tuft: Vector3 in [Vector3(5.5, 0.0, 12.0), Vector3(-5.8, 0.0, 17.0), Vector3(6.4, 0.0, 26.0), Vector3(-6.0, 0.0, 31.0), Vector3(5.6, 0.0, 44.0), Vector3(-7.5, 0.0, 58.0), Vector3(9.0, 0.0, 70.0)]:
		scenery("shrub", Vector3(tuft.x, ground, tuft.z), tuft.x * 31.0, 1.2)
	scenery("cactus", Vector3(11.0, ground, 34.0), 40.0)
	scenery("cactus", Vector3(-15.0, ground, 62.0), 140.0, 1.2)
	scenery("deadTree", Vector3(17.0, ground, 58.0), 30.0, 1.3)
	scenery("deadTree", Vector3(-26.0, ground, 95.0), 200.0, 1.5)
	scenery("rockB", Vector3(24.0, ground, 88.0), 60.0, 1.7)


# The blind side of the roundhouse: sand, a coal stage and what lies about.
func _yard_west() -> void:
	var ground := -EMBANKMENT
	scenery("rockA", Vector3(-17.0, ground, -14.0), 30.0, 1.5, "desert")
	scenery("cactus", Vector3(15.0, ground, -17.0), 0.0, 1.1, "desert")
	scenery("cactus", Vector3(-9.0, ground, -24.0), 90.0, 1.0, "desert")
	scenery("spire", Vector3(26.0, ground, -40.0), 0.0, 1.5, "desert")
	scenery("rockB", Vector3(-30.0, ground, -6.0), 200.0, 1.6, "desert")
	scenery("deadTree", Vector3(19.0, ground, 6.0), 20.0, 1.2)
	scenery("wreck", Vector3(-18.0, ground, 12.0), 60.0)
