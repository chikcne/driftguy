extends Garage

# Station Nine, the Deep Survey: the old winding house at the top of Pit Nine's
# main shaft, on the eastern edge of the dead city, kept by Dr. Odile Quist.
# See design/biomes/subterranean.md, section 8.
#
# A tall brick hall, whitewashed to head height. The car comes in from the
# street through the roller shutter in the west wall (behind it) and stops on
# the cage deck over the shaft, between the legs of the headframe. Ahead of it
# is the winding drum. The north wall (the car's left) is her wall of drum
# seismographs and the cross-section of the mine; the south wall has the
# windows the morning comes through, the core racks and her desk.
#
# The car does not drive out. Its way out is straight down: when it leaves,
# the cage drops down the shaft with it.

const WHITEWASH := Color("#c9c8bd")
const BRICK_RED := Color("#8d4a3a")
const BRICK_BURNT := Color("#5c342c")
const OXIDE := Color("#a03c26") # the headframe
const STEEL := Color("#343941")
const STEEL_WORN := Color("#69717b")
const PLATE := Color("#474c55")
const RAIL_YELLOW := Color("#e3b52e")
const FLOOR := Color("#6e6d6b")
const SHEET := Color("#ebe6d3") # seismograph paper
const INK := Color("#27262e")
const PENCIL_RED := Color("#c53b2b")
const ORE := Color(0.35, 0.95, 0.88)
const LAMP_GREEN := Color(0.7, 1.0, 0.78)
const SHADE_GREEN := Color("#256b4a")
const CAGE_RED := Color(1.0, 0.2, 0.14)
const GREASE := Color("#141418")
const WOOD := Color("#6a523f")
const BRASS := Color("#c49a45")
const WARM := Color(1.0, 0.86, 0.55)
const ENAMEL := Color("#e8e4d8")
const BAKELITE := Color("#1c1a1c")
const CLOUDED := Color(0.8, 0.86, 0.84) # the plastic the windows are patched with
const MACHINE_GREEN := Color("#2f5a52")
const ASPHALT := Color(0.2, 0.2, 0.23)
const SPOIL := Color(0.24, 0.23, 0.27)

const WIDTH := 13.0
const DEPTH := 18.0
const HEIGHT := 7.5
const WALL_DEPTH := 0.4
const BRICK := Vector2(0.72, 0.3)
const WASH := 2.1 # how high the whitewash goes
const SHAFT := Vector2(2.1, 4.0) # half the shaft's width and half its length
const SHAFT_RINGS := 15
const SHAFT_RING := 3.6 # how deep the first ring of lining is
const SHAFT_TAPER := 0.9 # each ring is this much smaller than the one above, so the shaft looks deeper than it is built
const DECK := Vector2(1.9, 3.85)
const DECK_TOP := 0.06
const PLATE_END := 2.35 # the deck is chequer plate this far each way, and open mesh beyond
const CAGE_TOP := 3.3
const CAGE_DROP := 18.0
const TIE := 4.3 # the headframe's first ring of ties
const LEG_FOOT := Vector2(3.0, 4.8)
const LEG_HEAD := Vector2(2.5, 3.4)
const DRUM_AT := Vector3(0.0, 2.05, 6.75)
const DRUM_PLANE := 4.95
const CAGE_LAMP_ENERGY := 0.75
const HALF_PI := PI * 0.5
const WINDOW := {"width": 1.8, "height": 3.3, "sill": 3.0}
const RIGHT_WINDOWS: Array[float] = [4.0, 9.0, 14.0]
const LEFT_WINDOWS: Array[float] = [3.2, 7.4]
const FRONT_WINDOWS: Array[float] = [2.3, 10.7]
const BACK_DOOR := {"at": WIDTH * 0.5, "width": 4.8, "height": 3.6}
const BENCH_AT := 6.6 # the seismographs, along the north wall
const SECTION_AT := 12.6 # the cross-section
const SECTION_UP := 2.55
const CHART := Color("#e3d4a4") # the paper it is drawn on, gone yellow

var _cage: Node3D
var _drum: Node3D
var _cage_lamp: OmniLight3D
var _needles: Array[Node3D] = []
var _needle_rest: Array[Transform3D] = []
var _clock_here := 0.0
var _leaving: Tween
var _ends := {} # -1.0 and 1.0 -> the face of the headframe across that end of the shaft


func _build() -> void:
	camera_home = {"yaw_deg": 140.0, "tilt_deg": 13.0, "distance": 9.6}
	camera_limits = {"min_distance": 6.2, "max_distance": 10.5, "min_tilt_deg": 4.0, "max_tilt_deg": 62.0}

	# The station stands on the surface, in the last street of the city.
	# Morning: the sun is in the south-east, on the windows of the south wall.
	outside("urban", {"sun_yaw_deg": 62.0, "sun_elevation_deg": 31.0})
	_open_the_ground()
	ambience(Color(0.29, 0.31, 0.34))

	var half_width := WIDTH * 0.5
	var half_depth := DEPTH * 0.5
	var side_floor := half_width + 0.4 - SHAFT.x
	var end_floor := half_depth + 0.4 - SHAFT.y
	for side: float in [-1.0, 1.0]:
		floor_slab(Vector2(side * (SHAFT.x + side_floor * 0.5), 0.0), Vector2(side_floor, DEPTH + 0.8), FLOOR)
		floor_slab(Vector2(0.0, side * (SHAFT.y + end_floor * 0.5)), Vector2(SHAFT.x * 2.0, end_floor), FLOOR)
	walls["front"] = wall_from(_brick_wall(WIDTH, 1, _windows(FRONT_WINDOWS), 0.75), Vector2(-half_width, half_depth), Vector2(half_width, half_depth), HEIGHT)
	walls["right"] = wall_from(_brick_wall(DEPTH, 2, _windows(RIGHT_WINDOWS), 0.3), Vector2(half_width, half_depth), Vector2(half_width, -half_depth), HEIGHT)
	walls["back"] = wall_from(_brick_wall(WIDTH, 3, [BACK_DOOR], 0.0), Vector2(half_width, -half_depth), Vector2(-half_width, -half_depth), HEIGHT)
	walls["left"] = wall_from(_brick_wall(DEPTH, 4, _windows(LEFT_WINDOWS), 0.85), Vector2(-half_width, -half_depth), Vector2(-half_width, half_depth), HEIGHT)
	roof = roof_slab(Vector2.ZERO, Vector2(WIDTH + 1.0, DEPTH + 1.0), HEIGHT, Color("#3d3634"), {"style": "planks", "rafters": STEEL})
	walls["back"].mount(GarageProps.roller_door(float(BACK_DOOR["width"]), float(BACK_DOOR["height"]), 0.93, STEEL_WORN), WIDTH * 0.5, 0.0, 0.08)

	put(_shaft(), Vector3.ZERO)
	put(_collar(), Vector3.ZERO)
	_headframe()
	_cage = _build_cage()
	park_at(Vector3(0.0, DECK_TOP, 0.0))
	car_entry = Vector3(0.0, 0.0, -(half_depth + 11.0))
	car_exit = car_spot + Vector3(0.0, -CAGE_DROP, 0.0)

	_signs()
	_winder()
	_seismographs(walls["left"])
	_cross_section(walls["left"])
	_telephone(walls["left"])
	_south_wall(walls["right"])
	_west_wall(walls["back"])
	_trolley()
	_cables()

	# The morning through the south and east windows, and the dust in it.
	for along in RIGHT_WINDOWS:
		GarageAir.shaft(self, Vector3(half_width, 4.65, half_depth - along), Vector3(0.0, 0.0, 0.85), Vector3(0.0, 1.6, 0.0), Vector3.ZERO, {"color": Color(0.95, 0.96, 1.0), "strength": 0.024, "fade": 0.25, "dust": 16})
	for along in FRONT_WINDOWS:
		GarageAir.shaft(self, Vector3(-half_width + along, 4.65, half_depth), Vector3(0.85, 0.0, 0.0), Vector3(0.0, 1.6, 0.0), Vector3.ZERO, {"color": Color(0.95, 0.96, 1.0), "strength": 0.022, "fade": 0.25, "dust": 10})

	# Daylight off the floor by the door, and the lamps of the shaft from below.
	lamp(Vector3(0.0, 1.3, -6.6), Color(0.82, 0.9, 1.0), 0.6, 8.0)
	lamp(Vector3(0.0, -1.7, 0.0), WARM, 1.1, 5.0)

	_street_west()
	_tips_east()


func _process(delta: float) -> void:
	super(delta)
	_clock_here += delta
	# The needles: a steady tick, and now and then the signal.
	var signal_strength := maxf(0.0, sin(_clock_here * 0.9) - 0.72) * 3.2
	for i in _needles.size():
		var phase := float(i) * 1.7
		var swing := 0.035 * sin(_clock_here * (5.0 + 0.6 * float(i % 4)) + phase) + signal_strength * 0.3 * sin(_clock_here * 31.0 + phase)
		_needles[i].transform = _needle_rest[i] * Transform3D(Basis(Vector3.UP, swing), Vector3.ZERO)


# The cage goes with the car, whichever way it is going.
func car_moved(_car: Node3D, at: Vector3) -> void:
	if _cage != null and absf(at.x - car_spot.x) < 0.1 and absf(at.z - car_spot.z) < 0.1:
		_cage.position.y = at.y - car_spot.y
		if _drum != null:
			_drum.rotation.x = (at.y - car_spot.y) * 0.7


func stage_changed(stage: String) -> void:
	if _cage_lamp == null:
		return
	if _leaving != null:
		_leaving.kill()
	if stage == "leaving":
		# CAGE UP goes out as the cage goes down.
		_leaving = create_tween()
		_leaving.tween_property(_cage_lamp, "light_energy", 0.0, 0.25)
	else:
		_cage_lamp.light_energy = CAGE_LAMP_ENERGY


# --- The building -------------------------------------------------------

static func _rod(kit: ModelKit, from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var way := to - from
	var length := way.length()
	kit.box(Vector3(thickness, thickness, length), (from + to) * 0.5, color, Vector3(-asin(way.y / length), atan2(way.x, way.z), 0.0))


static func _varied(color: Color, pick: int, amount: float) -> Color:
	var shade := (SimMath.hash2(pick, 1) - 0.5) * 2.0 * amount
	var tone := color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
	tone.a = color.a
	return tone


func _windows(along: Array[float]) -> Array:
	var openings: Array = []
	for at in along:
		var window := WINDOW.duplicate()
		window["at"] = at
		openings.append(window)
	return openings


# The outdoor ground with the mouth of the shaft left out of it.
func _open_the_ground() -> void:
	get_node("Land").queue_free()
	var reach := GROUND_METRES * 0.5
	var hole := SHAFT + Vector2(0.3, 0.3)
	var strips: Array[Rect2] = [
		Rect2(-reach, -reach, reach - hole.x, reach * 2.0), Rect2(hole.x, -reach, reach - hole.x, reach * 2.0),
		Rect2(-hole.x, -reach, hole.x * 2.0, reach - hole.y), Rect2(-hole.x, hole.y, hole.x * 2.0, reach - hole.y),
	]
	for strip in strips:
		var plane := PlaneMesh.new()
		plane.size = strip.size
		var part := MeshInstance3D.new()
		part.mesh = plane
		part.material_override = ground
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		part.position = to_godot(Vector3(strip.position.x + strip.size.x * 0.5, -GROUND_DROP, strip.position.y + strip.size.y * 0.5))


# A wall of the hall in wall space (Garage.wall_from): brick in running bond,
# whitewashed to head height and bare above, darker toward the roof. Each
# opening with a sill is a steel-framed window, `patched` of whose panes are
# clouded plastic and the rest gone.
func _brick_wall(length: float, wall_seed: int, openings: Array, patched: float) -> ArrayMesh:
	var kit := ModelKit.new()
	for row in int(ceil(HEIGHT / BRICK.y)):
		var y := BRICK.y * (float(row) + 0.5)
		var x := -BRICK.x * 0.5 if row % 2 == 1 else 0.0
		var column := 0
		while x < length - 0.01:
			var low := maxf(x, 0.0)
			var high := minf(x + BRICK.x, length)
			x += BRICK.x
			column += 1
			for opening: Dictionary in openings:
				var sill: float = opening.get("sill", 0.0)
				if y < sill or y > sill + float(opening["height"]):
					continue
				var left: float = float(opening["at"]) - float(opening["width"]) * 0.5
				var right: float = left + float(opening["width"])
				if low >= left - 0.001 and high <= right + 0.001:
					high = low
				elif low < left and high > left:
					high = left
				elif low < right and high > right:
					low = right
			if high - low < 0.02:
				continue
			var pick := wall_seed * 7919 + row * 131 + column * 17
			var tone: Color
			if y < WASH or (y < WASH + BRICK.y and SimMath.hash2(pick, 4) < 0.4):
				tone = _varied(WHITEWASH, pick, 0.05).darkened(0.14 * clampf(1.0 - y / 0.7, 0.0, 1.0))
				if SimMath.hash2(pick, 5) < 0.04:
					tone = tone.lerp(BRICK_RED, 0.45) # where the wash has come off
			else:
				tone = _varied(BRICK_BURNT if SimMath.hash2(pick, 3) < 0.12 else BRICK_RED, pick, 0.13)
				tone = tone.darkened(0.45 * smoothstep(HEIGHT - 3.2, HEIGHT, y))
			var relief := 0.025 * SimMath.hash2(pick, 2)
			kit.box(Vector3(high - low, BRICK.y, WALL_DEPTH + relief), Vector3((low + high) * 0.5, y, (WALL_DEPTH - relief) * 0.5), tone)
	# Piers, and the steel the roof sits on.
	var piers := int(round(length / 4.4))
	for i in piers + 1:
		var at := clampf(length * float(i) / float(piers), 0.24, length - 0.24)
		var clear := true
		for opening: Dictionary in openings:
			if absf(at - float(opening["at"])) < float(opening["width"]) * 0.5 + 0.4:
				clear = false
		if clear:
			kit.box(Vector3(0.5, WASH, 0.14), Vector3(at, WASH * 0.5, -0.07), WHITEWASH.darkened(0.06))
			kit.box(Vector3(0.5, HEIGHT - WASH, 0.14), Vector3(at, (HEIGHT + WASH) * 0.5, -0.07), BRICK_RED.darkened(0.22))
	kit.box(Vector3(length, 0.3, 0.24), Vector3(length * 0.5, HEIGHT - 0.15, -0.1), STEEL)
	for opening: Dictionary in openings:
		var at: float = opening["at"]
		var width: float = opening["width"]
		var tall: float = opening["height"]
		if not opening.has("sill"):
			# The door: a steel lintel and two posts.
			kit.box(Vector3(width + 0.7, 0.3, WALL_DEPTH + 0.16), Vector3(at, tall + 0.15, WALL_DEPTH * 0.5), STEEL)
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0.16, tall, WALL_DEPTH + 0.1), Vector3(at + side * (width * 0.5 + 0.08), tall * 0.5, WALL_DEPTH * 0.5), STEEL)
			continue
		var sill: float = opening["sill"]
		kit.box(Vector3(width + 0.3, 0.14, WALL_DEPTH + 0.16), Vector3(at, sill - 0.07, WALL_DEPTH * 0.5 - 0.04), FLOOR.lightened(0.1))
		kit.box(Vector3(width + 0.3, 0.2, WALL_DEPTH + 0.06), Vector3(at, sill + tall + 0.1, WALL_DEPTH * 0.5), STEEL)
		var columns := 3
		var lights := 5
		var pane := Vector2(width / float(columns), tall / float(lights))
		for i in columns + 1:
			kit.box(Vector3(0.05, tall, 0.06), Vector3(at - width * 0.5 + pane.x * float(i), sill + tall * 0.5, WALL_DEPTH * 0.5), STEEL)
		for i in lights + 1:
			kit.box(Vector3(width, 0.05, 0.06), Vector3(at, sill + pane.y * float(i), WALL_DEPTH * 0.5), STEEL)
		for i in columns:
			for j in lights:
				var pick := wall_seed * 613 + int(at * 10.0) * 7 + i * 31 + j * 5
				if SimMath.hash2(pick, 6) < patched:
					var sheet := Garage.glow(_varied(CLOUDED, pick, 0.08), 0.32 + 0.14 * SimMath.hash2(pick, 7))
					kit.box(Vector3(pane.x - 0.04, pane.y - 0.04, 0.02), Vector3(at - width * 0.5 + pane.x * (float(i) + 0.5), sill + pane.y * (float(j) + 0.5), WALL_DEPTH * 0.5), sheet)
	return kit.build()


# The shaft under the cage: rings of lining, each smaller and darker than the
# one above, a lamp on each, and the cage guides running down to the dark.
func _shaft() -> ArrayMesh:
	var kit := ModelKit.new()
	var lining := Color(0.37, 0.34, 0.32)
	var top := 0.0
	var thick := 0.5
	var half := SHAFT
	for ring in SHAFT_RINGS:
		var shrink := pow(SHAFT_TAPER, float(ring))
		var drop := SHAFT_RING * shrink
		half = SHAFT * shrink
		var y := top - drop * 0.5
		var dark := pow(0.8, float(ring))
		var tone := Color(lining.r * dark, lining.g * dark, lining.b * dark)
		kit.box(Vector3(half.x * 2.0 + thick * 2.0, drop, thick), Vector3(0.0, y, half.y + thick * 0.5), tone)
		kit.box(Vector3(half.x * 2.0 + thick * 2.0, drop, thick), Vector3(0.0, y, -half.y - thick * 0.5), tone.darkened(0.12))
		kit.box(Vector3(thick, drop, half.y * 2.0), Vector3(half.x + thick * 0.5, y, 0.0), tone.darkened(0.06))
		kit.box(Vector3(thick, drop, half.y * 2.0), Vector3(-half.x - thick * 0.5, y, 0.0), tone.darkened(0.18))
		# The lamp of this ring, and its light on the lining.
		# The lamps of this ring, one at each end where the mesh of the deck
		# shows them, and their light on the lining.
		for end: float in [-1.0, 1.0]:
			var lamp_x := end * half.x * 0.35
			kit.box(Vector3(1.6 * shrink, 1.4 * shrink, 0.02), Vector3(lamp_x, top - drop * 0.42, end * (half.y - 0.012)), Garage.glow(Color(0.4 * dark, 0.33 * dark, 0.24 * dark), 0.3))
			kit.box(Vector3(0.22, 0.3, 0.12) * shrink, Vector3(lamp_x, top - drop * 0.36, end * (half.y - 0.08 * shrink)), Garage.glow(WARM, 0.95))
		top -= drop
	kit.box(Vector3(half.x * 2.0 + 1.0, 0.2, half.y * 2.0 + 1.0), Vector3(0.0, top - 0.1, 0.0), Color(0.01, 0.01, 0.015))
	# The lit landing at the bottom.
	kit.box(Vector3(half.x * 1.3, 0.05, half.y * 1.1), Vector3(0.0, top + 0.03, 0.0), Garage.glow(WARM.darkened(0.25), 0.7))
	var foot := pow(SHAFT_TAPER, float(SHAFT_RINGS))
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var guide := Vector3(side * (SHAFT.x - 0.07), 0.0, end * 1.7)
			_rod(kit, guide + Vector3(0.0, 0.3, 0.0), Vector3(guide.x * foot, top, guide.z * foot), 0.09, Color(0.2, 0.21, 0.24))
	return kit.build()


# The kerb round the mouth of the shaft and the warning paint outside it.
func _collar() -> ArrayMesh:
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 0.05, SHAFT.y * 2.0 + 0.24), Vector3(side * (SHAFT.x + 0.06), 0.025, 0.0), STEEL_WORN)
		kit.box(Vector3(SHAFT.x * 2.0, 0.05, 0.12), Vector3(0.0, 0.025, side * (SHAFT.y + 0.06)), STEEL_WORN)
		var blocks := 20
		for i in blocks:
			var paint := RAIL_YELLOW.darkened(0.08) if i % 2 == 0 else BAKELITE
			kit.box(Vector3(0.34, 0.012, SHAFT.y * 2.0 / float(blocks)), Vector3(side * (SHAFT.x + 0.32), 0.006, -SHAFT.y + SHAFT.y * 2.0 * (float(i) + 0.5) / float(blocks)), paint)
		for i in 10:
			var paint := RAIL_YELLOW.darkened(0.08) if i % 2 == 0 else BAKELITE
			kit.box(Vector3((SHAFT.x * 2.0 + 1.0) / 10.0, 0.012, 0.34), Vector3(-SHAFT.x - 0.5 + (SHAFT.x * 2.0 + 1.0) * (float(i) + 0.5) / 10.0, 0.006, side * (SHAFT.y + 0.32)), paint)
	# Wheel tracks from the door, worn pale.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.36, 0.008, 4.6), Vector3(side * CarBody.HALF_TRACK, 0.004, -6.6), FLOOR.lightened(0.12))
	return kit.build()


# Where a leg of the headframe is at `height`. `side` and `end` are -1 or 1.
static func _leg(side: float, end: float, height: float) -> Vector3:
	var foot := Vector3(side * LEG_FOOT.x, 0.0, end * LEG_FOOT.y)
	var head := Vector3(side * LEG_HEAD.x, HEIGHT + 0.6, end * LEG_HEAD.y)
	return foot.lerp(head, height / (HEIGHT + 0.6))


# The four legs of the headframe, coming down through the roof to their
# footings, and the ties and bracing between them above the car. Each leg and
# each face of the frame goes when the camera comes round outside it.
func _headframe() -> void:
	var upper := 6.5
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var kit := ModelKit.new()
			_rod(kit, _leg(side, end, 0.0), _leg(side, end, HEIGHT + 0.6), 0.3, OXIDE)
			_rod(kit, _leg(side, end, 0.0) + Vector3(side * 0.17, 0.0, 0.0), _leg(side, end, HEIGHT + 0.6) + Vector3(side * 0.17, 0.0, 0.0), 0.08, OXIDE.lightened(0.12))
			var foot := _leg(side, end, 0.0)
			kit.box(Vector3(1.0, 0.3, 1.0), foot + Vector3(0.0, 0.15, 0.0), FLOOR.darkened(0.2))
			kit.box(Vector3(0.7, 0.06, 0.7), foot + Vector3(0.0, 0.33, 0.0), OXIDE.darkened(0.3))
			for bolt_x: float in [-0.26, 0.26]:
				for bolt_z: float in [-0.26, 0.26]:
					kit.box(Vector3(0.07, 0.06, 0.07), foot + Vector3(bolt_x, 0.38, bolt_z), STEEL_WORN)
			for height: float in [TIE, upper]:
				kit.box(Vector3(0.5, 0.5, 0.05), _leg(side, end, height) + Vector3(0.0, 0.0, -end * 0.17), OXIDE.darkened(0.25))
			piece(kit.build(), _leg(side, end, TIE), -Vector3(side * LEG_FOOT.x, 0.0, end * LEG_FOOT.y))
	for way: float in [-1.0, 1.0]:
		# The face along one side of the shaft, then the face across one end.
		var along := ModelKit.new()
		var across := ModelKit.new()
		for height: float in [TIE, upper]:
			_rod(along, _leg(way, -1.0, height), _leg(way, 1.0, height), 0.2, OXIDE.darkened(0.12))
			_rod(across, _leg(-1.0, way, height), _leg(1.0, way, height), 0.2, OXIDE.darkened(0.12))
		_rod(along, _leg(way, -1.0, TIE), _leg(way, 1.0, upper), 0.1, OXIDE.darkened(0.2))
		_rod(along, _leg(way, 1.0, TIE), _leg(way, -1.0, upper), 0.1, OXIDE.darkened(0.2))
		_rod(across, _leg(-1.0, way, TIE), _leg(1.0, way, upper), 0.1, OXIDE.darkened(0.2))
		_rod(across, _leg(1.0, way, TIE), _leg(-1.0, way, upper), 0.1, OXIDE.darkened(0.2))
		piece(along.build(), _leg(way, 0.0, TIE), Vector3(-way, 0.0, 0.0))
		_ends[way] = piece(across.build(), _leg(0.0, way, TIE), Vector3(0.0, 0.0, -way))


# The cage: a chequer-plate deck with open mesh at each end, yellow rails down
# its sides, and the frame over it that the winding rope holds. Built about
# the floor; the node goes up and down with the car. A side's rails and posts
# go when the camera is on that side.
func _build_cage() -> Node3D:
	var kit := ModelKit.new()
	var plates := 5
	for i in plates:
		var z := -PLATE_END + PLATE_END * 2.0 * (float(i) + 0.5) / float(plates)
		kit.box(Vector3(DECK.x * 2.0, 0.06, PLATE_END * 2.0 / float(plates) - 0.015), Vector3(0.0, DECK_TOP - 0.03, z), _varied(PLATE, i, 0.07))
	# The tread of the plate.
	for i in 15:
		for j in 20:
			var at := Vector3(-DECK.x + DECK.x * 2.0 * (float(i) + 0.5) / 15.0, DECK_TOP + 0.004, -PLATE_END + PLATE_END * 2.0 * (float(j) + 0.5) / 20.0)
			kit.box(Vector3(0.11, 0.01, 0.028), at, PLATE.lightened(0.17), Vector3(0.0, 0.785 if (i + j) % 2 == 0 else -0.785, 0.0))
	for end: float in [-1.0, 1.0]:
		var span := DECK.y - PLATE_END
		for bar in 10:
			kit.box(Vector3(DECK.x * 2.0, 0.045, 0.03), Vector3(0.0, DECK_TOP - 0.022, end * (PLATE_END + span * (float(bar) + 0.5) / 10.0)), STEEL_WORN.darkened(0.15))
		for x: float in [-1.84, -0.62, 0.62, 1.84]:
			kit.box(Vector3(0.05, 0.05, span), Vector3(x, DECK_TOP - 0.03, end * (PLATE_END + span * 0.5)), STEEL)
		kit.box(Vector3(DECK.x * 2.0, 0.12, 0.08), Vector3(0.0, DECK_TOP - 0.06, end * (DECK.y - 0.04)), STEEL)
		kit.box(Vector3(DECK.x * 2.0, 0.26, 0.14), Vector3(0.0, -0.16, end * PLATE_END), STEEL)
		kit.box(Vector3(DECK.x * 2.0, 0.14, 0.12), Vector3(0.0, CAGE_TOP, end * (DECK.y - 0.06)), STEEL_WORN)
		kit.box(Vector3(DECK.x * 2.0, 0.16, 0.14), Vector3(0.0, CAGE_TOP, end * 1.3), STEEL_WORN.darkened(0.1))
		for side: float in [-1.0, 1.0]:
			_rod(kit, Vector3(side * 1.25, CAGE_TOP + 0.05, end * 1.3), Vector3(0.0, CAGE_TOP + 1.25, 0.0), 0.05, GREASE.lightened(0.15))
	kit.box(Vector3(DECK.x * 2.0, 0.26, 0.14), Vector3(0.0, -0.16, 0.0), STEEL)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.34, DECK.y * 2.0), Vector3(side * 1.55, -0.17, 0.0), STEEL)
		kit.box(Vector3(0.12, 0.14, DECK.y * 2.0), Vector3(side * (DECK.x - 0.05), CAGE_TOP, 0.0), STEEL_WORN)
	# The rope's socket and the rope, which is long enough to see the cage down.
	kit.cylinder(0.22, 0.3, 0.4, 8, Vector3(0.0, CAGE_TOP + 1.35, 0.0), STEEL)
	kit.cylinder(0.075, 0.075, 44.0, 6, Vector3(0.0, CAGE_TOP + 1.5 + 22.0, 0.0), GREASE.lightened(0.08))
	var cage := put(kit.build(), Vector3.ZERO)

	for side: float in [-1.0, 1.0]:
		var rails := ModelKit.new()
		var x := side * (DECK.x - 0.05)
		for z: float in [-3.7, -1.85, 0.0, 1.85, 3.7]:
			rails.box(Vector3(0.06, 0.9, 0.06), Vector3(x, DECK_TOP + 0.45, z), RAIL_YELLOW)
		rails.box(Vector3(0.07, 0.07, 7.46), Vector3(x, DECK_TOP + 0.9, 0.0), RAIL_YELLOW)
		rails.box(Vector3(0.05, 0.05, 7.46), Vector3(x, DECK_TOP + 0.48, 0.0), RAIL_YELLOW.darkened(0.12))
		rails.box(Vector3(0.03, 0.14, 7.46), Vector3(x, DECK_TOP + 0.07, 0.0), PLATE.darkened(0.2))
		for end: float in [-1.0, 1.0]:
			rails.box(Vector3(0.12, CAGE_TOP, 0.12), Vector3(x, CAGE_TOP * 0.5, end * (DECK.y - 0.06)), STEEL_WORN)
			_rod(rails, Vector3(x, CAGE_TOP, end * (DECK.y - 0.1)), Vector3(x, CAGE_TOP - 0.7, end * (DECK.y - 0.8)), 0.07, STEEL_WORN.darkened(0.1))
		var rail_node := as_node(rails.build(), interior)
		cage.add_child(rail_node)
		piece(null, Vector3(side * DECK.x, 0.0, 0.0), Vector3(-side, 0.0, 0.0)).adopt(rail_node)
	return cage


# CAGE UP in red over the cage, and the pit's board.
func _signs() -> void:
	var front_tie := _leg(0.0, 1.0, TIE)
	var back_tie := _leg(0.0, -1.0, TIE)
	(_ends[1.0] as GarageWall).adopt(put(signboard("CAGE UP", {"height": 0.25, "board": BAKELITE, "ink": CAGE_RED, "glow": 0.9}), front_tie + Vector3(0.0, -0.42, -0.14), 180.0))
	var bulb := ModelKit.new()
	bulb.box(Vector3(0.3, 0.08, 0.3), Vector3(0.0, 0.04, 0.0), BAKELITE)
	bulb.cylinder(0.2, 0.2, 0.26, 8, Vector3(0.0, 0.21, 0.0), Garage.glow(CAGE_RED, 0.95))
	for i in 4:
		var around := float(i) / 4.0 * TAU + 0.4
		bulb.box(Vector3(0.02, 0.3, 0.02), Vector3(sin(around) * 0.13, 0.21, cos(around) * 0.13), STEEL)
	bulb.box(Vector3(0.3, 0.03, 0.3), Vector3(0.0, 0.36, 0.0), STEEL)
	(_ends[1.0] as GarageWall).adopt(put(bulb.build(), front_tie + Vector3(0.0, 0.1, 0.0)))
	_cage_lamp = lamp(front_tie + Vector3(0.0, 0.2, -0.5), CAGE_RED, CAGE_LAMP_ENERGY, 4.4)
	(_ends[-1.0] as GarageWall).adopt(put(signboard("PIT NINE\nMAIN SHAFT  410 M", {"height": 0.17, "board": ENAMEL.darkened(0.08), "ink": INK}), back_tie + Vector3(0.0, -0.45, -0.14), 180.0))


# The winder: a drum taller than the car on its bed ahead of the shaft, its
# motor, its brake, the driver's stand, and the rope going up to the sheave.
# It goes when the camera comes round in front of it.
func _winder() -> void:
	var kit := ModelKit.new()
	var bed := Vector3(DRUM_AT.x, 0.0, DRUM_AT.z)
	kit.box(Vector3(6.6, 0.36, 3.3), bed + Vector3(-0.6, 0.18, 0.0), FLOOR.darkened(0.25))
	for x: float in [-1.8, 1.8]:
		for z: float in [-1.0, 1.0]:
			_rod(kit, bed + Vector3(x, 0.36, z * 1.15), DRUM_AT + Vector3(x, 0.0, z * 0.12), 0.26, MACHINE_GREEN)
		kit.box(Vector3(0.42, 0.44, 0.7), DRUM_AT + Vector3(x, 0.0, 0.0), MACHINE_GREEN.darkened(0.2))
		kit.box(Vector3(0.3, 0.1, 0.5), DRUM_AT + Vector3(x, 0.27, 0.0), BRASS.darkened(0.15))
	kit.cylinder(0.24, 0.24, 6.4, 8, DRUM_AT + Vector3(-0.9, 0.0, 0.0), STEEL_WORN, Vector3(0.0, 0.0, HALF_PI))
	# Brake blocks either side of the brake path, and their rod.
	for z: float in [-1.0, 1.0]:
		kit.box(Vector3(0.24, 1.5, 0.2), DRUM_AT + Vector3(1.5, -0.1, z * 1.78), WOOD.lightened(0.1))
		kit.box(Vector3(0.14, 2.3, 0.12), DRUM_AT + Vector3(1.5, -0.55, z * 1.92), STEEL)
	kit.box(Vector3(0.1, 0.1, 3.9), bed + Vector3(1.5, 0.5, 0.0), STEEL)
	# Gearbox and motor.
	kit.box(Vector3(1.3, 1.5, 1.7), bed + Vector3(-2.85, 1.1, 0.0), MACHINE_GREEN)
	kit.box(Vector3(1.36, 0.1, 1.76), bed + Vector3(-2.85, 1.3, 0.0), MACHINE_GREEN.darkened(0.25))
	kit.cylinder(1.05, 1.05, 1.5, 12, bed + Vector3(-4.15, 1.2, 0.0), MACHINE_GREEN.darkened(0.12), Vector3(0.0, 0.0, HALF_PI))
	for fin in 7:
		kit.cylinder(1.14, 1.14, 0.05, 12, bed + Vector3(-4.75 + 0.2 * float(fin), 1.2, 0.0), MACHINE_GREEN.darkened(0.3), Vector3(0.0, 0.0, HALF_PI))
	kit.box(Vector3(1.3, 0.7, 1.0), bed + Vector3(-4.15, 0.55, 0.0), STEEL)
	kit.box(Vector3(0.3, 0.2, 0.02), bed + Vector3(-4.15, 1.2, -0.54), BRASS)
	# The driver's stand: two levers and the depth indicator.
	var stand := bed + Vector3(3.6, 0.0, -0.7)
	kit.box(Vector3(1.5, 0.16, 1.5), stand + Vector3(0.0, 0.08, 0.0), PLATE)
	for lever: float in [-0.3, 0.3]:
		_rod(kit, stand + Vector3(lever, 0.16, 0.2), stand + Vector3(lever, 1.25, -0.1 + lever * 0.6), 0.05, STEEL_WORN)
		kit.cylinder(0.09, 0.09, 0.14, 6, stand + Vector3(lever, 1.3, -0.1 + lever * 0.6), CAGE_RED.darkened(0.3) if lever < 0.0 else BAKELITE)
	kit.box(Vector3(0.7, 0.3, 0.3), stand + Vector3(0.0, 0.3, 0.2), STEEL)
	kit.box(Vector3(0.16, 2.1, 0.16), stand + Vector3(-0.55, 1.2, 0.55), MACHINE_GREEN.darkened(0.2))
	kit.cylinder(0.84, 0.84, 0.08, 14, stand + Vector3(-0.55, 2.25, 0.5), BRASS.darkened(0.2), Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.74, 0.74, 0.09, 14, stand + Vector3(-0.55, 2.25, 0.49), ENAMEL, Vector3(HALF_PI, 0.0, 0.0))
	for tick in 9:
		var around := deg_to_rad(-120.0 + 30.0 * float(tick))
		kit.box(Vector3(0.02, 0.08, 0.02), stand + Vector3(-0.55 + sin(around) * 0.3, 2.25 + cos(around) * 0.3, 0.44), INK, Vector3(0.0, 0.0, -around))
	kit.box(Vector3(0.025, 0.3, 0.02), stand + Vector3(-0.47, 2.36, 0.43), PENCIL_RED, Vector3(0.0, 0.0, -0.6))
	# A rail between the drum and the shaft.
	for x: float in [-2.6, -0.87, 0.87, 2.6]:
		kit.box(Vector3(0.06, 1.0, 0.06), Vector3(x, 0.5, DRUM_PLANE + 0.12), RAIL_YELLOW.darkened(0.1))
	kit.box(Vector3(5.3, 0.06, 0.06), Vector3(0.0, 1.0, DRUM_PLANE + 0.12), RAIL_YELLOW.darkened(0.1))
	kit.box(Vector3(5.3, 0.05, 0.05), Vector3(0.0, 0.55, DRUM_PLANE + 0.12), RAIL_YELLOW.darkened(0.2))
	# The rope, up from the drum to the sheave over the shaft.
	_rod(kit, DRUM_AT + Vector3(0.25, 1.48, -0.2), Vector3(0.25, HEIGHT + 1.2, 1.3), 0.075, GREASE.lightened(0.08))
	# Grease, where it has dripped for years.
	kit.cylinder(1.5, 1.2, 0.012, 9, bed + Vector3(0.2, 0.366, -0.3), GREASE)

	var drum := ModelKit.new()
	drum.cylinder(2.9, 2.9, 2.5, 18, Vector3.ZERO, WOOD.darkened(0.25), Vector3(0.0, 0.0, HALF_PI))
	drum.cylinder(3.0, 3.0, 1.7, 18, Vector3(-0.2, 0.0, 0.0), GREASE.lightened(0.1), Vector3(0.0, 0.0, HALF_PI))
	for coil in 11:
		drum.cylinder(3.05, 3.05, 0.05, 18, Vector3(-1.0 + 0.16 * float(coil), 0.0, 0.0), GREASE, Vector3(0.0, 0.0, HALF_PI))
	for side: float in [-1.0, 1.0]:
		drum.cylinder(3.6, 3.6, 0.1, 18, Vector3(side * 1.3, 0.0, 0.0), OXIDE.darkened(0.3), Vector3(0.0, 0.0, HALF_PI))
		drum.cylinder(0.7, 0.7, 0.16, 10, Vector3(side * 1.38, 0.0, 0.0), STEEL_WORN, Vector3(0.0, 0.0, HALF_PI))
		for spoke in 3:
			drum.box(Vector3(0.05, 3.4, 0.2), Vector3(side * 1.37, 0.0, 0.0), OXIDE.darkened(0.12), Vector3(float(spoke) * PI / 3.0, 0.0, 0.0))
	drum.cylinder(3.3, 3.3, 0.22, 18, Vector3(1.5, 0.0, 0.0), STEEL_WORN.darkened(0.1), Vector3(0.0, 0.0, HALF_PI))

	var winder := piece(null, Vector3(0.0, 0.0, DRUM_PLANE), Vector3(0.0, 0.0, -1.0))
	winder.adopt(put(kit.build(), Vector3.ZERO))
	_drum = put(drum.build(), DRUM_AT)
	winder.adopt(_drum)


# --- The north wall -----------------------------------------------------

# One drum seismograph, a metre wide, added to `kit` standing at `at`.
func _recorder(kit: ModelKit, at: Vector3, pick: int) -> void:
	kit.box(Vector3(1.0, 0.07, 0.5), at + Vector3(0.0, 0.035, 0.0), STEEL)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.36, 0.26), at + Vector3(side * 0.44, 0.25, 0.0), BRASS.darkened(0.25))
	kit.cylinder(0.3, 0.3, 0.8, 12, at + Vector3(0.0, 0.29, 0.0), SHEET, Vector3(0.0, 0.0, HALF_PI))
	for line in 6:
		kit.cylinder(0.304, 0.304, 0.01, 12, at + Vector3(-0.33 + 0.12 * float(line) + 0.03 * SimMath.hash2(pick, line), 0.29, 0.0), INK.lightened(0.3), Vector3(0.0, 0.0, HALF_PI))
	kit.box(Vector3(0.14, 0.2, 0.16), at + Vector3(0.36, 0.17, -0.2), BAKELITE)
	kit.box(Vector3(0.9, 0.04, 0.04), at + Vector3(0.0, 0.46, -0.24), BRASS.darkened(0.1))


# Her wall of drum seismographs: five on the bench and five on the shelf over
# it, each with a needle that twitches, and a green lamp to read them by.
func _seismographs(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(6.3, 0.08, 0.8), Vector3(0.0, 0.86, 0.4), WOOD.lightened(0.12))
	for x: float in [-3.0, -1.0, 1.0, 3.0]:
		kit.box(Vector3(0.09, 0.82, 0.7), Vector3(x, 0.41, 0.4), STEEL)
	kit.box(Vector3(6.1, 0.05, 0.66), Vector3(0.0, 0.26, 0.4), WOOD.darkened(0.15))
	kit.box(Vector3(6.3, 0.06, 0.52), Vector3(0.0, 1.78, 0.26), WOOD.lightened(0.05))
	for x: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		_rod(kit, Vector3(x, 1.75, 0.5), Vector3(x, 1.35, 0.02), 0.05, STEEL)
	for i in 5:
		var x := -2.4 + 1.2 * float(i)
		_recorder(kit, Vector3(x, 0.9, 0.42), i)
		_recorder(kit, Vector3(x, 1.81, 0.27), i + 5)
	# A strip of trace run off the nearest drum, and a basket of older ones.
	kit.box(Vector3(0.5, 0.01, 0.5), Vector3(-2.4, 0.91, 0.72), SHEET)
	_rod(kit, Vector3(-2.4, 0.9, 0.8), Vector3(-2.5, 0.02, 1.15), 0.01, SHEET)
	kit.box(Vector3(0.5, 0.012, 0.9), Vector3(-2.55, 0.01, 1.5), SHEET, Vector3(0.0, 0.3, 0.0))
	kit.cylinder(0.5, 0.36, 0.5, 8, Vector3(3.5, 0.25, 0.5), STEEL_WORN.darkened(0.2))
	for scrap in 5:
		kit.box(Vector3(0.3, 0.3, 0.012), Vector3(3.5 + 0.1 * (SimMath.hash2(scrap, 3) - 0.5), 0.5 + 0.05 * float(scrap), 0.5), SHEET.darkened(0.05 * float(scrap % 3)), Vector3(0.6 * SimMath.hash2(scrap, 4), float(scrap), 0.5))
	# Rolls of paper under the bench, and boxes of them.
	for roll in 7:
		kit.cylinder(0.2, 0.2, 0.7, 8, Vector3(-2.6 + 0.26 * float(roll), 0.39, 0.4), SHEET.darkened(0.06 * float(roll % 2)), Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.8, 0.4, 0.5), Vector3(0.6, 0.49, 0.4), Color("#9a7550"))
	kit.box(Vector3(0.7, 0.34, 0.5), Vector3(1.6, 0.46, 0.4), Color("#9a7550").darkened(0.12))
	kit.box(Vector3(0.2, 0.12, 0.01), Vector3(0.6, 0.5, 0.655), SHEET)
	# The desk lamp at the end of the bench.
	_desk_lamp(kit, Vector3(2.95, 0.9, 0.5), -0.5)
	wall_node.mount(kit.build(), BENCH_AT, 0.0, 0.0)
	lamp(Garage.to_godot(wall_node.point(BENCH_AT - 2.7, 1.5, 0.85)), LAMP_GREEN, 1.7, 5.2)
	put(GarageProps.stool(SHADE_GREEN.darkened(0.2)), Garage.to_godot(wall_node.point(BENCH_AT + 0.4, 0.0, 1.45)), 30.0)

	var needle := ModelKit.new()
	needle.box(Vector3(0.012, 0.012, 0.3), Vector3(0.0, 0.0, 0.15), INK)
	needle.box(Vector3(0.05, 0.05, 0.05), Vector3(0.0, 0.0, 0.0), BRASS)
	var needle_mesh := needle.build()
	for i in 10:
		var x := -2.4 + 1.2 * float(i % 5)
		var on_shelf := i >= 5
		var node := wall_node.mount(needle_mesh, BENCH_AT - x, (1.81 if on_shelf else 0.9) + 0.46, (0.27 if on_shelf else 0.42) - 0.24)
		_needles.append(node)
		_needle_rest.append(node.transform)


# A desk lamp with a green shade, added to `kit` standing at `at`, its arm
# leaning `lean` metres along X.
func _desk_lamp(kit: ModelKit, at: Vector3, lean: float) -> void:
	kit.cylinder(0.2, 0.24, 0.04, 8, at + Vector3(0.0, 0.02, 0.0), BRASS.darkened(0.2))
	_rod(kit, at + Vector3(0.0, 0.04, 0.0), at + Vector3(lean * 0.5, 0.42, 0.0), 0.03, BRASS)
	kit.cylinder(0.14, 0.42, 0.16, 9, at + Vector3(lean * 0.5, 0.48, 0.0), SHADE_GREEN)
	kit.cylinder(0.36, 0.36, 0.02, 9, at + Vector3(lean * 0.5, 0.405, 0.0), Garage.glow(LAMP_GREEN, 0.9))


# The cross-section of the mine: seismograph paper taped sheet to sheet, three
# metres of it, inked with the shaft and the levels, depth marks down the
# side, and at the bottom a ring drawn round a question mark.
func _cross_section(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var size := Vector2(2.9, 3.5)
	var columns := 3
	var rows := 5
	var sheet := Vector2(size.x / float(columns), size.y / float(rows))
	for i in columns:
		for j in rows:
			var pick := i * 7 + j * 13
			var at := Vector3(-size.x * 0.5 + sheet.x * (float(i) + 0.5), -size.y * 0.5 + sheet.y * (float(j) + 0.5), 0.008 + 0.004 * float((i + j) % 2))
			kit.box(Vector3(sheet.x + 0.02, sheet.y + 0.02, 0.006), at, _varied(CHART, pick, 0.05), Vector3(0.0, 0.0, (SimMath.hash2(pick, 2) - 0.5) * 0.03))
			kit.box(Vector3(0.1, 0.035, 0.004), at + Vector3(sheet.x * 0.5, sheet.y * 0.5, 0.008), Color("#c9b26a"), Vector3(0.0, 0.0, 0.7))
	var z := 0.02
	var shaft_x := 0.55
	var top := size.y * 0.5 - 0.3
	# The ground, the headframe over the shaft, and the shaft.
	kit.box(Vector3(size.x - 0.3, 0.04, 0.004), Vector3(0.0, top, z), INK)
	for batten: float in [-1.0, 1.0]:
		kit.box(Vector3(size.x + 0.16, 0.07, 0.04), Vector3(0.0, batten * (size.y * 0.5 + 0.02), 0.02), WOOD.darkened(0.2))
	_rod(kit, Vector3(shaft_x - 0.14, top, z), Vector3(shaft_x, top + 0.2, z), 0.014, INK)
	_rod(kit, Vector3(shaft_x + 0.14, top, z), Vector3(shaft_x, top + 0.2, z), 0.014, INK)
	var level_four := top - 1.9
	for side: float in [-0.035, 0.035]:
		kit.box(Vector3(0.022, top - level_four, 0.004), Vector3(shaft_x + side * 1.4, (top + level_four) * 0.5, z), INK)
	# The levels: a gallery each, running off east, with its workings.
	for level in 4:
		var y := top - 0.5 - 0.467 * float(level)
		var reach := 1.5 - 0.22 * float(level)
		kit.box(Vector3(reach, 0.034, 0.004), Vector3(shaft_x - reach * 0.5, y, z), INK)
		for stall in int(reach / 0.22):
			kit.box(Vector3(0.1, 0.07, 0.004), Vector3(shaft_x - 0.28 - 0.22 * float(stall), y - 0.045, z), INK.lightened(0.35))
		if level > 0:
			kit.box(Vector3(0.09, 0.09, 0.004), Vector3(shaft_x - reach - 0.08, y, z), Garage.glow(ORE, 0.6))
	# Strata, in pencil.
	for bed in 7:
		_rod(kit, Vector3(-size.x * 0.5 + 0.3, top - 0.3 - 0.36 * float(bed), z - 0.004), Vector3(size.x * 0.5 - 0.15, top - 0.18 - 0.36 * float(bed), z - 0.004), 0.006, INK.lightened(0.55))
	# Depth marks down the side.
	var margin := size.x * 0.5 - 0.14
	kit.box(Vector3(0.012, size.y - 0.5, 0.004), Vector3(margin, -0.05, z), INK)
	for mark in 17:
		kit.box(Vector3(0.1 if mark % 4 == 0 else 0.05, 0.012, 0.004), Vector3(margin - (0.05 if mark % 4 == 0 else 0.025), top - 0.17 * float(mark), z), INK)
	# Below Level 4 she has only dots, and the ring.
	var mystery := Vector3(-0.1, -size.y * 0.5 + 0.55, z)
	for dot in 6:
		var along := (float(dot) + 0.5) / 6.0
		kit.box(Vector3(0.022, 0.022, 0.004), Vector3(shaft_x, level_four, z).lerp(mystery + Vector3(0.2, 0.3, 0.0), along), INK)
	for i in 22:
		var around := float(i) / 22.0 * TAU
		kit.box(Vector3(0.12, 0.035, 0.004), mystery + Vector3(cos(around) * 0.4, sin(around) * 0.37, 0.002), PENCIL_RED, Vector3(0.0, 0.0, -(around + HALF_PI)))
	for i in 9:
		var around := 0.5 + float(i) / 9.0 * 2.2
		kit.box(Vector3(0.07, 0.012, 0.004), mystery + Vector3(cos(around) * 0.56, sin(around) * 0.5, 0.0), PENCIL_RED.lightened(0.3), Vector3(0.0, 0.0, -(around + HALF_PI)))
	wall_node.mount(kit.build(), SECTION_AT, SECTION_UP, 0.0)
	var question := signboard("?", {"height": 0.44, "ink": INK})
	(question.get_child(0) as Node3D).visible = false
	wall_node.mount(question, SECTION_AT - mystery.x, SECTION_UP + mystery.y, -0.04)
	var title := signboard("PIT NINE  E-W", {"height": 0.09, "ink": INK})
	(title.get_child(0) as Node3D).visible = false
	wall_node.mount(title, SECTION_AT + 0.55, SECTION_UP + size.y * 0.5 - 0.13, -0.04)


# The shaft telephone, by the cross-section: the line to the Sump Yard.
func _telephone(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.34, 0.5, 0.16), Vector3(0.0, 0.0, 0.08), WOOD.darkened(0.1))
	for bell: float in [-0.08, 0.08]:
		kit.cylinder(0.11, 0.11, 0.05, 8, Vector3(bell, 0.16, 0.18), BRASS, Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.09, 0.05, 0.12, 7, Vector3(0.0, -0.02, 0.2), BAKELITE, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.06, 0.04, 0.1), Vector3(-0.2, 0.02, 0.1), BRASS.darkened(0.2))
	kit.cylinder(0.07, 0.09, 0.2, 7, Vector3(-0.24, -0.08, 0.14), BAKELITE)
	kit.box(Vector3(0.03, 0.03, 0.1), Vector3(0.19, -0.05, 0.1), STEEL)
	_rod(kit, Vector3(0.19, -0.05, 0.15), Vector3(0.25, -0.05, 0.15), 0.025, BAKELITE)
	# Its wire, down the wall to the floor.
	kit.box(Vector3(0.02, 1.3, 0.02), Vector3(0.1, -0.9, 0.01), BAKELITE)
	wall_node.mount(kit.build(), SECTION_AT + 2.0, 1.55, 0.0)
	var label := signboard("SUMP YARD", {"height": 0.07, "board": ENAMEL, "ink": INK, "pad": 0.03})
	wall_node.mount(label, SECTION_AT + 2.0, 1.92, 0.01)


# --- The south and west walls --------------------------------------------

# The south wall: racks of rock cores in labelled trays, her desk under the
# middle window, and the tea urn.
func _south_wall(wall_node: GarageWall) -> void:
	var rack := ModelKit.new()
	var rock: Array[Color] = [Color(0.36, 0.35, 0.4), Color(0.5, 0.47, 0.46), Color(0.27, 0.26, 0.31), Color(0.58, 0.52, 0.45)]
	for x: float in [-1.75, 0.0, 1.75]:
		for z: float in [0.05, 0.55]:
			rack.box(Vector3(0.06, 2.3, 0.06), Vector3(x, 1.15, z), STEEL)
	for shelf in 5:
		var y := 0.2 + 0.46 * float(shelf)
		rack.box(Vector3(3.56, 0.04, 0.56), Vector3(0.0, y, 0.3), STEEL_WORN.darkened(0.2))
		for tray in 3:
			var pick := shelf * 11 + tray * 5
			if SimMath.hash2(pick, 9) < 0.12:
				continue
			var x := -1.15 + 1.15 * float(tray)
			rack.box(Vector3(1.04, 0.05, 0.5), Vector3(x, y + 0.045, 0.3), WOOD.lightened(0.15))
			rack.box(Vector3(1.04, 0.1, 0.03), Vector3(x, y + 0.07, 0.55), WOOD)
			rack.box(Vector3(0.26, 0.07, 0.01), Vector3(x - 0.25, y + 0.07, 0.57), SHEET)
			for core in 4:
				var tone := rock[int(SimMath.hash2(pick + core, 10) * 4.0) % 4]
				var z := 0.12 + 0.105 * float(core)
				var broken := 0.3 + 0.4 * SimMath.hash2(pick + core, 11)
				rack.cylinder(0.085, 0.085, 0.98 * broken - 0.02, 7, Vector3(x - 0.49 + 0.49 * broken, y + 0.115, z), tone, Vector3(0.0, 0.0, HALF_PI))
				rack.cylinder(0.085, 0.085, 0.98 * (1.0 - broken) - 0.02, 7, Vector3(x + 0.49 * broken, y + 0.115, z), tone.darkened(0.12), Vector3(0.0, 0.0, HALF_PI))
				if SimMath.hash2(pick + core, 12) < 0.2:
					rack.cylinder(0.09, 0.09, 0.05, 7, Vector3(x - 0.3 + 0.6 * SimMath.hash2(pick + core, 13), y + 0.115, z), Garage.glow(ORE, 0.6), Vector3(0.0, 0.0, HALF_PI))
	wall_node.mount(rack.build(), 14.6, 0.0, 0.0)

	# The desk, under the middle window: a tray being logged, her notebook.
	var desk := ModelKit.new()
	desk.box(Vector3(2.4, 0.07, 0.9), Vector3(0.0, 0.84, 0.5), WOOD.lightened(0.16))
	for x: float in [-0.8, 0.8]:
		desk.box(Vector3(0.62, 0.8, 0.8), Vector3(x, 0.4, 0.5), WOOD)
		for drawer in 3:
			desk.box(Vector3(0.52, 0.2, 0.02), Vector3(x, 0.18 + 0.25 * float(drawer), 0.91), WOOD.lightened(0.08))
			desk.box(Vector3(0.1, 0.03, 0.03), Vector3(x, 0.18 + 0.25 * float(drawer), 0.93), BRASS)
	desk.box(Vector3(1.04, 0.05, 0.5), Vector3(0.25, 0.9, 0.5), WOOD.lightened(0.05), Vector3(0.0, 0.12, 0.0))
	for core in 4:
		desk.cylinder(0.085, 0.085, 0.92, 7, Vector3(0.25, 0.965, 0.33 + 0.11 * float(core)), rock[core], Vector3(0.0, 0.12, HALF_PI))
	desk.box(Vector3(0.34, 0.03, 0.46), Vector3(-0.72, 0.89, 0.55), SHEET, Vector3(0.0, -0.2, 0.0))
	desk.box(Vector3(0.34, 0.035, 0.24), Vector3(-0.72, 0.9, 0.5), Color("#2f4a6a"), Vector3(0.0, -0.2, 0.0))
	desk.box(Vector3(0.012, 0.012, 0.18), Vector3(-0.45, 0.89, 0.6), PENCIL_RED, Vector3(0.0, 0.8, 0.0))
	desk.cylinder(0.1, 0.1, 0.03, 8, Vector3(-0.3, 0.89, 0.75), BRASS)
	desk.box(Vector3(0.1, 0.02, 0.03), Vector3(-0.19, 0.885, 0.75), BAKELITE)
	_desk_lamp(desk, Vector3(1.0, 0.875, 0.32), -0.6)
	# A chair, pushed back.
	desk.box(Vector3(0.5, 0.06, 0.5), Vector3(-0.1, 0.5, 1.5), SHADE_GREEN.darkened(0.25), Vector3(0.0, 0.3, 0.0))
	desk.box(Vector3(0.5, 0.5, 0.05), Vector3(-0.03, 0.85, 1.74), WOOD.darkened(0.1), Vector3(0.1, 0.3, 0.0))
	for leg in 4:
		var around := float(leg) / 4.0 * TAU + 1.1
		desk.box(Vector3(0.04, 0.48, 0.04), Vector3(-0.1 + sin(around) * 0.3, 0.24, 1.5 + cos(around) * 0.3), STEEL)
	wall_node.mount(desk.build(), 9.0, 0.0, 0.0)
	lamp(Garage.to_godot(wall_node.point(9.0 - 0.7, 1.45, 0.75)), LAMP_GREEN, 1.6, 4.8)

	# The tea urn and its mugs, on a table of their own.
	var tea := ModelKit.new()
	tea.box(Vector3(1.1, 0.05, 0.6), Vector3(0.0, 0.8, 0.35), ENAMEL.darkened(0.1))
	for x: float in [-0.5, 0.5]:
		for z: float in [0.1, 0.6]:
			tea.box(Vector3(0.05, 0.78, 0.05), Vector3(x, 0.39, z), STEEL)
	tea.cylinder(0.36, 0.36, 0.5, 10, Vector3(-0.2, 1.12, 0.32), STEEL_WORN.lightened(0.2))
	tea.cylinder(0.3, 0.38, 0.06, 10, Vector3(-0.2, 1.4, 0.32), STEEL_WORN)
	tea.cylinder(0.08, 0.08, 0.05, 6, Vector3(-0.2, 1.45, 0.32), BAKELITE)
	tea.cylinder(0.32, 0.4, 0.07, 10, Vector3(-0.2, 0.86, 0.32), BAKELITE)
	tea.box(Vector3(0.04, 0.04, 0.12), Vector3(-0.2, 0.98, 0.55), BRASS)
	tea.box(Vector3(0.03, 0.08, 0.03), Vector3(-0.2, 1.03, 0.6), BAKELITE)
	for mug in 3:
		tea.cylinder(0.1, 0.09, 0.11, 7, Vector3(0.18 + 0.14 * float(mug), 0.88, 0.25 + 0.16 * float(mug % 2)), ENAMEL if mug != 1 else Color("#3f6f9a"))
	tea.box(Vector3(0.2, 0.14, 0.14), Vector3(0.32, 0.9, 0.52), PENCIL_RED.darkened(0.2))
	wall_node.mount(tea.build(), 4.3, 0.0, 0.0)
	wall_node.mount(GarageProps.pipe_run(3.4, STEEL_WORN), 11.6, 2.55, 0.0)


# The west wall, either side of the shutter: lockers, and the shelf of ore in
# jars, which gives its own light.
func _west_wall(wall_node: GarageWall) -> void:
	wall_node.mount(signboard("STATION NINE\nDEEP SURVEY", {"height": 0.3, "board": Color("#22304a"), "ink": ENAMEL}), WIDTH * 0.5, 4.75, 0.05)
	wall_node.mount(GarageProps.lockers(3, STEEL_WORN.lerp(SHADE_GREEN, 0.35)), 1.9, 0.0, 0.3)
	var shelf := ModelKit.new()
	for x: float in [-0.95, 0.95]:
		shelf.box(Vector3(0.06, 2.0, 0.36), Vector3(x, 1.0, 0.18), STEEL)
	for level in 4:
		var y := 0.4 + 0.46 * float(level)
		shelf.box(Vector3(1.9, 0.04, 0.36), Vector3(0.0, y, 0.18), WOOD.lightened(0.1))
		if level == 0:
			shelf.box(Vector3(0.7, 0.3, 0.3), Vector3(-0.45, y + 0.17, 0.18), Color("#9a7550"))
			shelf.box(Vector3(0.5, 0.22, 0.3), Vector3(0.45, y + 0.13, 0.18), STEEL_WORN)
			continue
		for jar in 6:
			var pick := level * 17 + jar * 3
			if SimMath.hash2(pick, 14) < 0.15:
				continue
			var x := -0.75 + 0.3 * float(jar)
			var tall := 0.2 + 0.1 * SimMath.hash2(pick, 15)
			shelf.cylinder(0.19, 0.19, tall, 8, Vector3(x, y + 0.02 + tall * 0.5, 0.18), Color(0.5, 0.62, 0.62))
			shelf.cylinder(0.15, 0.17, tall * (0.4 + 0.4 * SimMath.hash2(pick, 16)), 7, Vector3(x, y + 0.03 + tall * 0.3, 0.18), Garage.glow(ORE, 0.75 + 0.2 * SimMath.hash2(pick, 17)))
			shelf.cylinder(0.2, 0.2, 0.03, 8, Vector3(x, y + 0.035 + tall, 0.18), BRASS.darkened(0.3))
			shelf.box(Vector3(0.1, 0.06, 0.004), Vector3(x, y + 0.08, 0.277), SHEET)
	wall_node.mount(shelf.build(), 10.7, 0.0, 0.0)
	lamp(Garage.to_godot(wall_node.point(10.7, 1.5, 0.9)), ORE, 0.95, 4.6)
	wall_node.mount(GarageProps.crate(0.7, WOOD), 12.2, 0.0, 0.5)


# --- Round the cage -------------------------------------------------------

# The trolley beside the car: the geophone in its padded case, and the spanner.
func _trolley() -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.9, 0.04, 0.56), Vector3(0.0, 0.8, 0.0), STEEL_WORN)
	kit.box(Vector3(0.9, 0.04, 0.56), Vector3(0.0, 0.25, 0.0), STEEL_WORN.darkened(0.15))
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.25, 0.25]:
			kit.box(Vector3(0.04, 0.8, 0.04), Vector3(x, 0.42, z), STEEL)
			kit.cylinder(0.1, 0.1, 0.04, 7, Vector3(x, 0.05, z), BAKELITE, Vector3(0.0, 0.0, HALF_PI))
	kit.box(Vector3(0.05, 0.3, 0.5), Vector3(0.47, 0.95, 0.0), STEEL)
	# The case, open, with the geophone in its padding.
	kit.box(Vector3(0.42, 0.12, 0.32), Vector3(-0.15, 0.88, 0.0), Color("#3a2f2a"))
	kit.box(Vector3(0.36, 0.03, 0.26), Vector3(-0.15, 0.935, 0.0), PENCIL_RED.darkened(0.45))
	kit.box(Vector3(0.42, 0.32, 0.03), Vector3(-0.15, 1.05, -0.19), Color("#3a2f2a"), Vector3(-0.3, 0.0, 0.0))
	kit.cylinder(0.11, 0.11, 0.1, 8, Vector3(-0.15, 0.99, 0.0), BRASS)
	kit.cylinder(0.02, 0.05, 0.08, 6, Vector3(-0.15, 1.07, 0.0), STEEL_WORN)
	kit.cylinder(0.2, 0.2, 0.04, 8, Vector3(-0.2, 0.29, 0.05), RAIL_YELLOW.darkened(0.15))
	kit.box(Vector3(0.26, 0.016, 0.05), Vector3(0.22, 0.83, 0.1), STEEL_WORN.lightened(0.25), Vector3(0.0, 0.5, 0.0))
	kit.box(Vector3(0.07, 0.016, 0.08), Vector3(0.33, 0.83, 0.04), STEEL_WORN.lightened(0.25), Vector3(0.0, 0.5, 0.0))
	put(kit.build(), Vector3(3.35, 0.0, 3.0), -70.0)


# Bundled geophone cables, from the seismographs over the lip of the shaft.
func _cables() -> void:
	var kit := ModelKit.new()
	var colours: Array[Color] = [BAKELITE, RAIL_YELLOW.darkened(0.2), BAKELITE.lightened(0.1), PENCIL_RED.darkened(0.3)]
	var foot := pow(SHAFT_TAPER, float(SHAFT_RINGS))
	for i in colours.size():
		var off := 0.05 * float(i)
		var run: Array[Vector3] = [
			Vector3(-6.0, 0.02, 1.0 + off), Vector3(-4.3, 0.02, 0.3 + off * 2.0), Vector3(-3.1, 0.02, -1.6 + off),
			Vector3(-2.12, 0.07, -1.9 + off), Vector3(-2.0, -0.4, -1.9 + off), Vector3(-2.0 * foot, -24.0, (-1.9 + off) * foot),
		]
		for j in run.size() - 1:
			_rod(kit, run[j], run[j + 1], 0.03, colours[i] if j < 4 else colours[i].darkened(0.4))
	# The roller they run over.
	kit.cylinder(0.12, 0.12, 0.4, 8, Vector3(-2.12, 0.06, -1.82), STEEL_WORN, Vector3(HALF_PI, 0.0, 0.0))
	for z: float in [-2.05, -1.6]:
		kit.box(Vector3(0.1, 0.16, 0.04), Vector3(-2.12, 0.08, z), STEEL)
	put(kit.build(), Vector3.ZERO)


# --- The land outside ---------------------------------------------------

# Through the shutter: the street the car came in by, the gate with its guns,
# and what is left of the city's skyline.
func _street_west() -> void:
	var door := -DEPTH * 0.5
	put_outside(GarageProps.road(170.0, 7.0, ASPHALT), Vector3(0.0, 0.0, door - 0.3), 180.0)
	put_outside(GarageProps.boom_gate(8.6, 0.85), Vector3(0.0, 0.0, door - 19.0))
	var gun := ModelKit.new()
	gun.box(Vector3(0.9, 0.5, 0.9), Vector3(0.0, 0.25, 0.0), FLOOR.darkened(0.15))
	gun.box(Vector3(0.36, 3.4, 0.36), Vector3(0.0, 2.2, 0.0), STEEL)
	gun.box(Vector3(1.3, 0.12, 1.3), Vector3(0.0, 3.9, 0.0), STEEL_WORN)
	gun.box(Vector3(0.9, 0.6, 1.0), Vector3(0.0, 4.3, 0.0), MACHINE_GREEN.darkened(0.2))
	for barrel: float in [-0.2, 0.2]:
		gun.cylinder(0.11, 0.11, 1.6, 6, Vector3(barrel, 4.35, -1.1), STEEL, Vector3(HALF_PI + 0.12, 0.0, 0.0))
	gun.box(Vector3(0.16, 0.16, 0.16), Vector3(0.0, 4.72, 0.3), Garage.glow(Color(0.3, 1.0, 0.45), 0.9))
	var gun_mesh := gun.build()
	for side: float in [-1.0, 1.0]:
		put_outside(gun_mesh, Vector3(side * 5.6, 0.0, door - 19.5), side * 9.0)
		for i in 3:
			scenery("wall", Vector3(side * (9.6 + 5.6 * float(i)), 0.0, door - 19.5 + 1.0 * float(i)), 6.0 * side * float(i))
		for i in 4:
			scenery("deadTree", Vector3(side * 6.4, 0.0, door - 8.0 - 26.0 * float(i)), 90.0 * side)
	scenery("cactus", Vector3(5.6, 0.0, door - 42.0), 180.0)
	scenery("rockA", Vector3(-12.0, 0.0, door - 12.0), 40.0, 0.8)
	scenery("rockB", Vector3(13.0, 0.0, door - 31.0), 120.0)
	scenery("wreck", Vector3(-4.6, 0.0, door - 36.0), 20.0)
	scenery("wreck", Vector3(8.0, 0.0, door - 58.0), 200.0)
	var towers: Array[Vector3] = [
		Vector3(-17.0, 1.6, -46.0), Vector3(16.0, 2.2, -58.0), Vector3(-36.0, 2.6, -74.0), Vector3(34.0, 3.0, -88.0), Vector3(-9.0, 3.4, -112.0),
		Vector3(12.0, 2.8, -124.0), Vector3(-62.0, 2.4, -58.0), Vector3(58.0, 2.0, -50.0), Vector3(-50.0, 3.2, -118.0), Vector3(66.0, 3.0, -104.0),
		Vector3(-30.0, 1.4, -30.0), Vector3(30.0, 1.5, -22.0),
	]
	for i in towers.size():
		scenery("spire", Vector3(towers[i].x, 0.0, towers[i].z), 37.0 * float(i), towers[i].y)


# East of the station the city stops: the pit's spoil tips, the conveyor that
# built them, and open ground.
func _tips_east() -> void:
	var tips := ModelKit.new()
	var heaps: Array[Vector3] = [Vector3(-22.0, 13.0, 62.0), Vector3(26.0, 17.0, 84.0), Vector3(-58.0, 15.0, 104.0), Vector3(70.0, 12.0, 60.0), Vector3(4.0, 20.0, 128.0)]
	for i in heaps.size():
		var tall := heaps[i].y
		tips.cylinder(tall * 0.12, tall * 3.1, tall, 10, Vector3(heaps[i].x, tall * 0.5 - 0.1, heaps[i].z), _varied(SPOIL, i, 0.08))
		tips.cylinder(tall * 1.5, tall * 4.4, tall * 0.3, 9, Vector3(heaps[i].x + tall * 0.4, tall * 0.15 - 0.1, heaps[i].z - tall * 0.3), _varied(SPOIL, i + 9, 0.08).darkened(0.1))
	# The conveyor up the nearest tip, on its trestles.
	var foot := Vector3(-9.0, 1.2, 22.0)
	var head := Vector3(-21.0, 12.6, 58.0)
	_rod(tips, foot, head, 0.9, STEEL_WORN.darkened(0.2))
	for trestle in 4:
		var at := foot.lerp(head, (float(trestle) + 0.5) / 4.0)
		for side: float in [-1.0, 1.0]:
			_rod(tips, Vector3(at.x + side * 1.6, 0.0, at.z), at, 0.22, OXIDE.darkened(0.3))
	tips.box(Vector3(3.0, 2.4, 4.0), Vector3(-8.4, 1.2, 19.5), BRICK_RED.darkened(0.2))
	tips.box(Vector3(3.3, 0.2, 4.3), Vector3(-8.4, 2.5, 19.5), STEEL)
	put_outside(tips.build(), Vector3.ZERO)
	scenery("rockA", Vector3(11.0, 0.0, 17.0), 10.0, 0.7)
	scenery("rockB", Vector3(17.0, 0.0, 30.0), 200.0, 0.9)
	scenery("shrub", Vector3(9.5, 0.0, 12.5), 0.0)
	scenery("shrub", Vector3(-10.5, 0.0, 14.0), 80.0)
	scenery("wreck", Vector3(14.0, 0.0, 9.0), 110.0)
	# Either side: the last of the city to the north and south.
	scenery("spire", Vector3(-34.0, 0.0, 4.0), 20.0, 1.8)
	scenery("spire", Vector3(36.0, 0.0, 16.0), 140.0, 2.1)
	scenery("spire", Vector3(-60.0, 0.0, 30.0), 80.0, 2.6)
	scenery("spire", Vector3(62.0, 0.0, -8.0), 250.0, 2.4)
	scenery("rockB", Vector3(-15.0, 0.0, -2.0), 0.0)
	scenery("rockA", Vector3(15.0, 0.0, -3.0), 90.0, 0.9)
	scenery("deadTree", Vector3(-11.0, 0.0, 6.0), 200.0)
	scenery("deadTree", Vector3(11.5, 0.0, -6.0), 20.0)
