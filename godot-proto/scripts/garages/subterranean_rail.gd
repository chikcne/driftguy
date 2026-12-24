extends Garage

# The Sump Yard: the foot of the freight shaft where wagons were once lowered
# into the mine, kept by Davy Marsh, onsetter and lampman.
# See design/biomes/subterranean.md, section 8.
#
# A chamber cut from slate, low and wide, whitewashed to shoulder height and
# black above, held up by timber cribbing and three steel arches. The car comes
# down the shaft on the lower deck of the wagon hoist and stands on it, under
# the one column of grey daylight in the room. The lamp room is along the north
# wall (the car's left); the stove, the dresser, the telephone and the canary
# are to the south. Ahead, east, is the blast door, half raised, and beyond it
# the main drift going down under its arches. When the car leaves the door
# lifts and it drives straight out.

const WHITEWASH := Color("#b9b5a4")
const SLATE := Color(0.17, 0.165, 0.2)
const SLATE_WET := Color(0.2, 0.2, 0.235)
const STEEL := Color("#31353c")
const STEEL_WORN := Color("#666d76")
const PLATE := Color("#454a52")
const RAIL_SHINE := Color(0.62, 0.64, 0.7)
const ARCH_YELLOW := Color(0.92, 0.72, 0.16)
const TIMBER := Color("#6f5a44")
const WOOD := Color("#5f4836")
const DRESSER := Color("#5d7f78") # kitchen paint, long ago
const BRASS := Color("#c9a049")
const TIN := Color("#a9aeb2")
const IRON := Color("#1e1d20")
const BAKELITE := Color("#19181a")
const ENAMEL := Color("#e6e1d2")
const LABEL := Color("#d9c79a")
const CANARY := Color(1.0, 0.86, 0.12)
const ORE := Color(0.35, 0.95, 0.88)
const WARM := Color(1.0, 0.86, 0.55)
const CARBIDE := Color(1.0, 0.8, 0.42)
const STOVE_FIRE := Color(1.0, 0.5, 0.2)
const DAYLIGHT := Color(0.78, 0.84, 0.95)
const HAZARD_BLACK := Color("#17171a")

const WIDTH := 15.0
const BACK := -4.6 # the west wall, behind the car
const FRONT := 7.6 # the east wall, with the door in it
const ROOF := 3.9
const WALL_DEPTH := 0.5
const WASH := 1.45 # how high the whitewash goes
const SHAFT := Vector2(2.2, 3.3) # half the shaft's width and half its length
const SHAFT_UP := 15.0
const DECK := Vector2(1.95, 3.1)
const DECK_TOP := 0.08
const UPPER_DECK := 2.75
const HOIST_TOP := 5.3
const HOIST_DROP := 11.0 # how far up the shaft the car is when it comes into sight
const DOOR := {"at": WIDTH * 0.5, "width": 4.6, "height": 3.3}
const DOOR_HALF := 1.95 # how high the door's bottom edge stands, half raised
const DOOR_OPEN := 3.35
const DRIFT_HALF := 2.6
const DRIFT_HEIGHT := 3.4
const DRIFT_BAY := 4.0
const DRIFT_BAYS := 16
const DRIFT_LEVEL := 3.0 # the drift runs level this far beyond the door, then goes down
const DRIFT_SLOPE := 0.07
const ARCHES: Array[float] = [-3.95, 3.95, 6.6]
const HALF_PI := PI * 0.5

var _hoist: Node3D
var _door: Node3D
var _door_tween: Tween
var _bird: Node3D
var _bird_rest := Vector3.ZERO
var _clock_here := 0.0


func _build() -> void:
	camera_home = {"yaw_deg": 212.0, "tilt_deg": 9.0, "distance": 9.4}
	camera_limits = {"min_distance": 6.0, "max_distance": 10.0, "min_tilt_deg": 3.0, "max_tilt_deg": 42.0}

	outside("subterranean", {"sealed": true})
	ambience(Color(0.21, 0.18, 0.16))

	var half_width := WIDTH * 0.5
	var depth := FRONT - BACK
	floor_slab(Vector2(0.0, (FRONT + BACK) * 0.5), Vector2(WIDTH + 1.0, depth + 1.0), SLATE_WET)
	walls["front"] = wall_from(_slate_wall(WIDTH, 1, [DOOR]), Vector2(-half_width, FRONT), Vector2(half_width, FRONT), ROOF)
	walls["right"] = wall_from(_slate_wall(depth, 2, []), Vector2(half_width, FRONT), Vector2(half_width, BACK), ROOF)
	walls["back"] = wall_from(_slate_wall(WIDTH, 3, []), Vector2(half_width, BACK), Vector2(-half_width, BACK), ROOF)
	walls["left"] = wall_from(_slate_wall(depth, 4, []), Vector2(-half_width, BACK), Vector2(-half_width, FRONT), ROOF)
	roof = piece(_rock_roof(), Vector3(0.0, ROOF, 0.0), Vector3.DOWN)
	_shaft()
	_arches()
	_cribbing()

	_hoist = _build_hoist()
	park_at(Vector3(0.0, DECK_TOP, 0.0))
	car_entry = car_spot + Vector3(0.0, HOIST_DROP, 0.0)
	car_exit = Vector3(0.0, 0.0, FRONT + 15.0)
	put(_floor_marks(), Vector3.ZERO)

	_blast_door(walls["front"])
	_drift()
	_lamp_room(walls["left"])
	_dresser(walls["right"])
	_telephone(walls["right"])
	_canary(walls["right"])
	_stove()
	_back_wall(walls["back"])

	# The one column of daylight, the dust in it and the drips down it.
	_spot(Vector3(0.0, ROOF + 11.0, 0.0), Vector3(0.0, 0.0, 0.0), DAYLIGHT, {"shadow": true}, 7.0, 24.0, 17.0)
	GarageAir.shaft(self, Vector3(0.0, ROOF + 5.0, 0.0), Vector3(SHAFT.x - 0.3, 0.0, 0.0), Vector3(0.0, 0.0, SHAFT.y - 0.3), Vector3.DOWN, {"color": DAYLIGHT, "strength": 0.05, "fade": 0.5, "dust": 30})
	for side: float in [-1.0, 1.0]:
		GarageAir.drips(self, Vector3(side * 1.55, ROOF + 4.0, 0.0), Vector2(0.5, SHAFT.y * 2.0 - 0.6), 7, {"color": DAYLIGHT})

	# Carbide lamps and the stove; the first lamp of the drift, through the door.
	lamp(Vector3(0.0, 2.3, -0.4), DAYLIGHT, 0.4, 5.0)
	lamp(Vector3(-6.1, 2.5, 2.2), CARBIDE, 1.3, 7.0)
	lamp(Vector3(6.4, 2.2, 3.4), CARBIDE, 1.3, 6.0)
	lamp(Vector3(-3.6, 3.0, ARCHES[2] - 0.3), CARBIDE, 1.1, 7.0)
	lamp(Vector3(0.0, 2.6, FRONT + 4.5), WARM, 1.7, 9.5)


func _process(delta: float) -> void:
	super(delta)
	_clock_here += delta
	if _bird != null:
		# Deputy: a hop now and then, and a look about.
		var beat := fmod(_clock_here, 3.4)
		_bird.position = _bird_rest + Vector3.UP * (0.035 * maxf(0.0, sin(beat * 9.0)) if beat < 0.7 else 0.0)
		_bird.rotation.y = 0.6 * sin(_clock_here * 0.8) + (0.5 if fmod(_clock_here, 5.3) < 0.5 else 0.0)


# The hoist comes down with the car. On the way out the drift goes down under it.
func car_moved(car: Node3D, at: Vector3) -> void:
	if _hoist == null:
		return
	if absf(at.x - car_spot.x) < 0.1 and absf(at.z - car_spot.z) < 0.1:
		_hoist.position.y = at.y - car_spot.y
	else:
		_hoist.position.y = 0.0
		car.position.y = at.y - _down(at.z - FRONT)


func stage_changed(stage: String) -> void:
	if _door == null:
		return
	if _door_tween != null:
		_door_tween.kill()
	if stage == "leaving":
		_door_tween = create_tween()
		_door_tween.tween_property(_door, "position:y", DOOR_OPEN, 0.5).set_trans(Tween.TRANS_SINE)
	else:
		_door.position.y = DOOR_HALF


# --- Helpers --------------------------------------------------------------

static func _rod(kit: ModelKit, from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	_slab(kit, from, to, thickness, thickness, color)


# A box `across` wide and `tall` high running from one point to another.
static func _slab(kit: ModelKit, from: Vector3, to: Vector3, across: float, tall: float, color: Color) -> void:
	var way := to - from
	var length := way.length()
	kit.box(Vector3(across, tall, length), (from + to) * 0.5, color, Vector3(-asin(way.y / length), atan2(way.x, way.z), 0.0))


static func _varied(color: Color, pick: int, amount: float) -> Color:
	var shade := (SimMath.hash2(pick, 1) - 0.5) * 2.0 * amount
	var tone := color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
	tone.a = color.a
	return tone


static func _cuts_between(from: float, to: float, step: float) -> Array[float]:
	var cuts: Array[float] = []
	var count := maxi(1, int(round((to - from) / step)))
	for i in count:
		cuts.append(from + (to - from) * float(i) / float(count))
	return cuts


# How far the drift's floor has dropped, `beyond` metres past the door.
static func _down(beyond: float) -> float:
	return maxf(0.0, beyond - DRIFT_LEVEL) * DRIFT_SLOPE


# --- The chamber -----------------------------------------------------------

# A wall of the chamber in wall space (Garage.wall_from): slate left as it was
# cut, in rough courses, whitewashed to shoulder height and black above.
func _slate_wall(length: float, wall_seed: int, openings: Array) -> ArrayMesh:
	var kit := ModelKit.new()
	var y := 0.0
	var row := 0
	while y < ROOF - 0.01:
		var tall := 0.4 + 0.3 * SimMath.hash2(wall_seed * 31 + row, 1)
		if y < WASH and y + tall > WASH - 0.15:
			tall = WASH - y
		if ROOF - y - tall < 0.3:
			tall = ROOF - y
		var mid := y + tall * 0.5
		var x := -1.2 * SimMath.hash2(wall_seed * 53 + row, 2)
		var column := 0
		while x < length - 0.01:
			var pick := wall_seed * 7919 + row * 131 + column * 17
			var wide := 0.8 + 1.1 * SimMath.hash2(pick, 3)
			var low := maxf(x, 0.0)
			var high := minf(x + wide, length)
			x += wide
			column += 1
			for opening: Dictionary in openings:
				if mid > float(opening["height"]):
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
			var tone: Color
			if mid < WASH:
				# Damp at the foot, and flaked here and there.
				tone = _varied(WHITEWASH, pick, 0.06).darkened(0.3 * clampf(1.0 - mid / 0.6, 0.0, 1.0))
				if SimMath.hash2(pick, 5) < 0.07:
					tone = tone.lerp(SLATE, 0.6)
			else:
				tone = _varied(SLATE, pick, 0.16)
			var relief := 0.16 * SimMath.hash2(pick, 2)
			kit.box(Vector3(high - low, tall, WALL_DEPTH + relief), Vector3((low + high) * 0.5, mid, (WALL_DEPTH - relief) * 0.5), tone)
		y += tall
		row += 1
	for opening: Dictionary in openings:
		# The door's frame: guides either side, running up into the rock, and the lintel.
		var at: float = opening["at"]
		var width: float = opening["width"]
		var tall: float = opening["height"]
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.3, DOOR_OPEN + tall + 0.5, 0.5), Vector3(at + side * (width * 0.5 + 0.15), (DOOR_OPEN + tall + 0.5) * 0.5, 0.2), STEEL)
			kit.box(Vector3(0.1, tall, 0.12), Vector3(at + side * (width * 0.5 + 0.03), tall * 0.5, -0.07), STEEL_WORN)
			for stripe in 6:
				kit.box(Vector3(0.31, 0.22, 0.02), Vector3(at + side * (width * 0.5 + 0.15), 0.14 + 0.22 * float(stripe), -0.055), ARCH_YELLOW.darkened(0.1) if stripe % 2 == 0 else HAZARD_BLACK)
		kit.box(Vector3(width + 0.9, 0.36, 0.62), Vector3(at, tall + 0.18, 0.2), STEEL)
		kit.box(Vector3(width + 0.9, 0.3, 0.5), Vector3(at, DOOR_OPEN + tall + 0.35, 0.2), STEEL)
	return kit.build()


# The roof: the slate itself, black, with the mouth of the shaft cut in it.
func _rock_roof() -> ArrayMesh:
	var kit := ModelKit.new()
	var half_width := WIDTH * 0.5 + 0.6
	var across: Array[float] = _cuts_between(-half_width, -SHAFT.x, 1.3) + _cuts_between(-SHAFT.x, SHAFT.x, 1.3) + _cuts_between(SHAFT.x, half_width, 1.3)
	across.append(half_width)
	var along: Array[float] = _cuts_between(BACK - 0.6, -SHAFT.y, 1.3) + _cuts_between(-SHAFT.y, SHAFT.y, 1.3) + _cuts_between(SHAFT.y, FRONT + 0.6, 1.3)
	along.append(FRONT + 0.6)
	for i in across.size() - 1:
		for j in along.size() - 1:
			var centre := Vector2((across[i] + across[i + 1]) * 0.5, (along[j] + along[j + 1]) * 0.5)
			if absf(centre.x) < SHAFT.x and absf(centre.y) < SHAFT.y:
				continue
			var pick := i * 37 + j * 11
			var hang := 0.22 * SimMath.hash2(pick, 6)
			kit.box(Vector3(across[i + 1] - across[i], 0.5 + hang, along[j + 1] - along[j]), Vector3(centre.x, ROOF + 0.25 - hang * 0.5, centre.y), _varied(SLATE.darkened(0.25), pick, 0.2))
	# The steel collar round the mouth of the shaft.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.3, SHAFT.y * 2.0 + 0.28), Vector3(side * (SHAFT.x + 0.07), ROOF - 0.1, 0.0), STEEL)
		kit.box(Vector3(SHAFT.x * 2.0, 0.3, 0.14), Vector3(0.0, ROOF - 0.1, side * (SHAFT.y + 0.07)), STEEL)
	return kit.build()


# The shaft going up over the hoist: four walls of lining, each of which goes
# when the camera is outside it, paler toward the daylight.
func _shaft() -> void:
	var rings := 6
	var ring := SHAFT_UP / float(rings)
	for face in 4:
		var kit := ModelKit.new()
		var along_x := face < 2
		var side := -1.0 if face % 2 == 0 else 1.0
		for i in rings:
			var y := ROOF + ring * (float(i) + 0.5)
			var lit := float(i) / float(rings - 1)
			var tone := Color(0.2, 0.2, 0.24).lerp(Color(0.5, 0.54, 0.6), lit * lit)
			tone = Garage.glow(tone, 0.55 * lit)
			if along_x:
				kit.box(Vector3(0.5, ring, SHAFT.y * 2.0 + 1.0), Vector3(side * (SHAFT.x + 0.25), y, 0.0), tone)
				# The hoist's guides, and a bunton across at each ring.
				kit.box(Vector3(0.1, 0.22, SHAFT.y * 2.0), Vector3(side * (SHAFT.x - 0.05), y - ring * 0.5, 0.0), TIMBER.darkened(0.3))
			else:
				kit.box(Vector3(SHAFT.x * 2.0, ring, 0.5), Vector3(0.0, y, side * (SHAFT.y + 0.25)), tone.darkened(0.12))
		if along_x:
			for z: float in [-1.6, 1.6]:
				kit.box(Vector3(0.1, SHAFT_UP, 0.14), Vector3(side * (SHAFT.x - 0.1), ROOF + SHAFT_UP * 0.5, z), STEEL_WORN.darkened(0.2))
			piece(kit.build(), Vector3(side * SHAFT.x, ROOF, 0.0), Vector3(-side, 0.0, 0.0))
		else:
			piece(kit.build(), Vector3(0.0, ROOF, side * SHAFT.y), Vector3(0.0, 0.0, -side))


# Three steel arches across the chamber: the legs go with the side walls and
# the crowns with the roof.
func _arches() -> void:
	var half_width := WIDTH * 0.5
	var crowns := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		var legs := ModelKit.new()
		for z in ARCHES:
			var pick := int(z * 10.0) + int(side) * 3
			var paint := _varied(ARCH_YELLOW.darkened(0.18), pick, 0.08)
			var foot := Vector3(side * (half_width - 0.22), 0.0, z)
			var knee := Vector3(side * (half_width - 0.22), 2.55, z)
			var shoulder := Vector3(side * (half_width - 1.9), ROOF - 0.3, z)
			_rod(legs, foot, knee, 0.2, paint)
			_rod(legs, knee, shoulder, 0.2, paint.darkened(0.08))
			legs.box(Vector3(0.5, 0.08, 0.5), foot + Vector3(0.0, 0.04, 0.0), STEEL)
			legs.box(Vector3(0.3, 0.3, 0.06), knee + Vector3(0.0, 0.0, -0.12), paint.darkened(0.3))
			# Rust, where the wet gets at it.
			legs.box(Vector3(0.21, 0.5, 0.21), foot + Vector3(0.0, 0.33, 0.0), Color("#7a4426"))
		var wall_node: GarageWall = walls["right"] if side > 0.0 else walls["left"]
		wall_node.adopt(put(legs.build(), Vector3.ZERO))
	for z in ARCHES:
		crowns.box(Vector3(WIDTH - 3.7, 0.2, 0.2), Vector3(0.0, ROOF - 0.3, z), ARCH_YELLOW.darkened(0.24))
	# A carbide lamp hung from the arch by the door.
	crowns.box(Vector3(0.02, 0.5, 0.02), Vector3(-3.6, ROOF - 0.6, ARCHES[2]), BAKELITE)
	crowns.cylinder(0.16, 0.22, 0.26, 8, Vector3(-3.6, ROOF - 0.95, ARCHES[2]), BRASS.darkened(0.2))
	crowns.cylinder(0.3, 0.3, 0.03, 8, Vector3(-3.6, ROOF - 1.1, ARCHES[2]), Garage.glow(CARBIDE, 0.95))
	roof.adopt(put(crowns.build(), Vector3.ZERO))


# A crib: timbers laid crosswise in pairs, floor to roof.
static func _crib(kit: ModelKit, at: Vector2, size: float, pick: int) -> void:
	var layer := 0.19
	var layers := int(ceil(ROOF / layer))
	for i in layers:
		var y := layer * (float(i) + 0.5)
		for side: float in [-1.0, 1.0]:
			var tone := _varied(TIMBER, pick + i * 7 + int(side), 0.14)
			if i % 2 == 0:
				kit.box(Vector3(size + 0.16, layer - 0.015, 0.2), Vector3(at.x, y, at.y + side * (size * 0.5 - 0.1)), tone)
			else:
				kit.box(Vector3(0.2, layer - 0.015, size + 0.16), Vector3(at.x + side * (size * 0.5 - 0.1), y, at.y), tone)


func _cribbing() -> void:
	var half_width := WIDTH * 0.5
	var back := ModelKit.new()
	_crib(back, Vector2(-half_width + 0.9, BACK + 0.9), 1.2, 1)
	_crib(back, Vector2(half_width - 0.9, BACK + 0.9), 1.2, 2)
	_crib(back, Vector2(-3.6, BACK + 0.75), 1.0, 3)
	(walls["back"] as GarageWall).adopt(put(back.build(), Vector3.ZERO))
	var front := ModelKit.new()
	_crib(front, Vector2(half_width - 0.9, FRONT - 0.9), 1.2, 4)
	_crib(front, Vector2(-half_width + 0.9, FRONT - 0.9), 1.2, 5)
	(walls["front"] as GarageWall).adopt(put(front.build(), Vector3.ZERO))


# --- The hoist -------------------------------------------------------------

# The wagon hoist: two decks in a steel frame, rail stubs in each. The car is
# on the lower one. Built about the floor; the node comes down with the car.
# A side's posts go when the camera is on that side, and the upper deck goes
# with the roof.
func _build_hoist() -> Node3D:
	var kit := ModelKit.new()
	var plates := 5
	for i in plates:
		var z := -DECK.y + DECK.y * 2.0 * (float(i) + 0.5) / float(plates)
		kit.box(Vector3(DECK.x * 2.0, DECK_TOP, DECK.y * 2.0 / float(plates) - 0.015), Vector3(0.0, DECK_TOP * 0.5, z), _varied(PLATE, i, 0.07))
	for side: float in [-1.0, 1.0]:
		# The rail stubs under the wheels, worn bright.
		kit.box(Vector3(0.08, 0.025, DECK.y * 2.0), Vector3(side * CarBody.HALF_TRACK, DECK_TOP + 0.008, 0.0), Garage.glow(RAIL_SHINE, 0.12))
		kit.box(Vector3(0.2, 0.008, DECK.y * 2.0), Vector3(side * CarBody.HALF_TRACK, DECK_TOP + 0.002, 0.0), PLATE.darkened(0.3))
		kit.box(Vector3(0.16, 0.3, DECK.y * 2.0), Vector3(side * (DECK.x - 0.08), 0.15, 0.0), STEEL)
		kit.box(Vector3(DECK.x * 2.0, 0.2, 0.14), Vector3(0.0, 0.14, side * (DECK.y - 0.07)), ARCH_YELLOW.darkened(0.15))
	for i in 12:
		for j in 16:
			var at := Vector3(-DECK.x + 0.2 + (DECK.x * 2.0 - 0.4) * (float(i) + 0.5) / 12.0, DECK_TOP + 0.004, -DECK.y + DECK.y * 2.0 * (float(j) + 0.5) / 16.0)
			if absf(absf(at.x) - CarBody.HALF_TRACK) > 0.14:
				kit.box(Vector3(0.11, 0.01, 0.028), at, PLATE.lightened(0.15), Vector3(0.0, 0.785 if (i + j) % 2 == 0 else -0.785, 0.0))
	var hoist := put(kit.build(), Vector3.ZERO)

	for side: float in [-1.0, 1.0]:
		var posts := ModelKit.new()
		var x := side * (DECK.x - 0.07)
		for end: float in [-1.0, 1.0]:
			posts.box(Vector3(0.14, HOIST_TOP, 0.14), Vector3(x, HOIST_TOP * 0.5, end * (DECK.y - 0.07)), STEEL_WORN)
			_rod(posts, Vector3(x, UPPER_DECK - 0.1, end * (DECK.y - 0.1)), Vector3(x, UPPER_DECK - 0.8, end * (DECK.y - 0.8)), 0.07, STEEL_WORN.darkened(0.1))
			# The guide shoes that run on the shaft's guides.
			posts.box(Vector3(0.2, 0.3, 0.3), Vector3(side * (DECK.x + 0.05), 0.5, end * 1.6), STEEL)
		posts.box(Vector3(0.06, 0.06, DECK.y * 2.0 - 0.2), Vector3(x, 0.55, 0.0), ARCH_YELLOW.darkened(0.1))
		for z: float in [-1.55, 0.0, 1.55]:
			posts.box(Vector3(0.05, 0.5, 0.05), Vector3(x, 0.3, z), ARCH_YELLOW.darkened(0.1))
		var post_node := as_node(posts.build(), interior)
		hoist.add_child(post_node)
		piece(null, Vector3(side * DECK.x, 0.0, 0.0), Vector3(-side, 0.0, 0.0)).adopt(post_node)

	var upper := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		upper.box(Vector3(0.14, 0.2, DECK.y * 2.0), Vector3(side * (DECK.x - 0.07), UPPER_DECK, 0.0), STEEL_WORN)
		upper.box(Vector3(0.07, 0.09, DECK.y * 2.0), Vector3(side * CarBody.HALF_TRACK, UPPER_DECK + 0.1, 0.0), RAIL_SHINE.darkened(0.35))
		upper.box(Vector3(0.14, 0.16, DECK.y * 2.0), Vector3(side * (DECK.x - 0.07), HOIST_TOP, 0.0), STEEL_WORN)
		upper.box(Vector3(DECK.x * 2.0, 0.16, 0.14), Vector3(0.0, HOIST_TOP, side * (DECK.y - 0.07)), STEEL_WORN)
		upper.box(Vector3(DECK.x * 2.0, 0.2, 0.16), Vector3(0.0, HOIST_TOP, side * 1.2), STEEL_WORN.darkened(0.1))
		for end: float in [-1.0, 1.0]:
			_rod(upper, Vector3(side * 1.2, HOIST_TOP + 0.05, end * 1.2), Vector3(0.0, HOIST_TOP + 1.2, 0.0), 0.05, IRON.lightened(0.15))
	for z: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		upper.box(Vector3(DECK.x * 2.0, 0.14, 0.12), Vector3(0.0, UPPER_DECK - 0.02, z), STEEL)
	upper.cylinder(0.22, 0.3, 0.4, 8, Vector3(0.0, HOIST_TOP + 1.3, 0.0), STEEL)
	upper.cylinder(0.075, 0.075, 40.0, 6, Vector3(0.0, HOIST_TOP + 1.45 + 20.0, 0.0), IRON.lightened(0.1))
	var upper_node := as_node(upper.build(), interior)
	hoist.add_child(upper_node)
	roof.adopt(upper_node)
	return hoist


# What is on the floor: the landing the hoist comes down onto, the rails out
# to the door, the standing water and what it reflects.
func _floor_marks() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(DECK.x * 2.0 + 0.5, 0.012, DECK.y * 2.0 + 0.5), Vector3(0.0, 0.006, 0.0), Color(0.09, 0.09, 0.105))
	for z: float in [-2.2, 2.2]:
		kit.box(Vector3(DECK.x * 2.0 + 0.3, 0.05, 0.3), Vector3(0.0, 0.025, z), TIMBER.darkened(0.35))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.08, 0.05, FRONT - DECK.y), Vector3(side * CarBody.HALF_TRACK, 0.025, (FRONT + DECK.y) * 0.5), Garage.glow(RAIL_SHINE, 0.1))
		for i in 12:
			var paint := ARCH_YELLOW.darkened(0.2) if i % 2 == 0 else HAZARD_BLACK
			kit.box(Vector3(0.3, 0.012, DECK.y * 2.0 / 12.0), Vector3(side * (DECK.x + 0.42), 0.007, -DECK.y + DECK.y * 2.0 * (float(i) + 0.5) / 12.0), paint)
	for i in 8:
		kit.box(Vector3(2.3, 0.03, 0.24), Vector3(0.0, 0.015, DECK.y + 0.4 + 0.55 * float(i)), TIMBER.darkened(0.45))
	# Puddles: x, z, how wide, and what they hold the light of.
	var puddles: Array = [
		[Vector3(-4.6, 0.0, 2.6), 1.7, CARBIDE, Vector3(-6.1, 0.0, 2.2)], [Vector3(-3.0, 0.0, 5.6), 1.5, CARBIDE, Vector3(-3.6, 0.0, 6.3)],
		[Vector3(4.2, 0.0, 2.2), 1.4, STOVE_FIRE, Vector3(5.0, 0.0, 0.5)], [Vector3(2.9, 0.0, -1.4), 1.2, DAYLIGHT, Vector3(0.0, 0.0, -1.0)],
		[Vector3(-2.9, 0.0, -2.2), 1.5, DAYLIGHT, Vector3(0.0, 0.0, -1.0)], [Vector3(1.6, 0.0, 5.4), 1.6, WARM, Vector3(0.0, 0.0, FRONT + 4.0)],
		[Vector3(-0.9, 0.0, 6.5), 1.1, WARM, Vector3(0.0, 0.0, FRONT + 4.0)], [Vector3(5.6, 0.0, 5.2), 1.3, CARBIDE, Vector3(6.4, 0.0, 3.4)],
		[Vector3(-5.6, 0.0, -2.4), 1.2, CARBIDE, Vector3(-6.1, 0.0, 2.2)],
	]
	for i in puddles.size():
		var at: Vector3 = puddles[i][0]
		var wide: float = puddles[i][1]
		var light: Color = puddles[i][2]
		var toward: Vector3 = puddles[i][3] - at
		var turn := atan2(toward.x, toward.z)
		kit.cylinder(wide, wide, 0.01, 10, at + Vector3(0.0, 0.006, 0.0), Color(0.07, 0.072, 0.09))
		kit.cylinder(wide * 0.6, wide * 0.6, 0.01, 8, at + Vector3(wide * 0.35 * SimMath.hash2(i, 3), 0.007, wide * 0.3), Color(0.07, 0.072, 0.09))
		kit.box(Vector3(wide * 0.16, 0.006, wide * 0.62), at + Vector3(0.0, 0.0135, 0.0), Garage.glow(Color(light.r * 0.3, light.g * 0.3, light.b * 0.3), 0.3), Vector3(0.0, turn, 0.0))
		kit.box(Vector3(wide * 0.34, 0.006, wide * 0.8), at + Vector3(0.0, 0.0125, 0.0), Garage.glow(Color(light.r * 0.17, light.g * 0.17, light.b * 0.17), 0.25), Vector3(0.0, turn, 0.0))
	# The Knocker's crust, on a tin plate by the north wall.
	kit.cylinder(0.24, 0.2, 0.02, 9, Vector3(-6.75, 0.01, 6.0), TIN)
	kit.box(Vector3(0.12, 0.05, 0.08), Vector3(-6.75, 0.045, 6.0), Color("#b98a4e"), Vector3(0.0, 0.5, 0.0))
	return kit.build()


# --- The door and the drift -------------------------------------------------

# The blast door: a steel slab in its guides, half raised. It goes up on its
# own when the car leaves (stage_changed).
func _blast_door(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var width: float = float(DOOR["width"]) + 0.2
	var tall: float = float(DOOR["height"]) + 0.1
	kit.box(Vector3(width, tall, 0.14), Vector3(0.0, tall * 0.5, -0.2), Color("#4a4f57"))
	for rib in 5:
		kit.box(Vector3(width, 0.12, 0.08), Vector3(0.0, 0.42 + 0.66 * float(rib), -0.1), Color("#3a3e45"))
	for x: float in [-1.5, 0.0, 1.5]:
		kit.box(Vector3(0.12, tall, 0.06), Vector3(x, tall * 0.5, -0.12), Color("#3a3e45"))
	var blocks := 12
	for i in blocks:
		kit.box(Vector3(width / float(blocks), 0.26, 0.17), Vector3(-width * 0.5 + width * (float(i) + 0.5) / float(blocks), 0.13, -0.2), ARCH_YELLOW.darkened(0.08) if i % 2 == 0 else HAZARD_BLACK)
	# Rust runs, and the chains that lift it.
	for i in 7:
		kit.box(Vector3(0.06, 0.5 + 0.6 * SimMath.hash2(i, 8), 0.01), Vector3(-2.0 + 0.66 * float(i) + 0.2 * SimMath.hash2(i, 9), 2.4, -0.125), Color("#6b3f27"))
	for x: float in [-1.9, 1.9]:
		kit.box(Vector3(0.05, 3.0, 0.05), Vector3(x, tall + 1.5, -0.2), IRON.lightened(0.1))
	_door = wall_node.mount(kit.build(), float(DOOR["at"]), DOOR_HALF, 0.0)
	wall_node.mount(signboard("MAIN DRIFT", {"height": 0.2, "board": ENAMEL.darkened(0.12), "ink": HAZARD_BLACK}), float(DOOR["at"]), float(DOOR["height"]) + 0.2, 0.34)


# The main drift, beyond the door: level for a few metres and then down, under
# a yellow arch and a lamp every four metres, the track shining, and ore in
# the foot of the walls. Each wall and the roof go when the camera is outside.
func _drift() -> void:
	var ground := ModelKit.new()
	var roofing := ModelKit.new()
	var sides := {-1.0: ModelKit.new(), 1.0: ModelKit.new()}
	for bay in DRIFT_BAYS:
		var from := WALL_DEPTH + DRIFT_BAY * float(bay)
		var to := from + DRIFT_BAY
		var a := Vector3(0.0, -_down(from), FRONT + from)
		var b := Vector3(0.0, -_down(to), FRONT + to)
		var mid := (a + b) * 0.5
		_slab(ground, a + Vector3(0.0, -0.15, 0.0), b + Vector3(0.0, -0.15, 0.0), DRIFT_HALF * 2.0 + 1.2, 0.3, _varied(SLATE_WET.darkened(0.15), bay, 0.08))
		_slab(roofing, a + Vector3(0.0, DRIFT_HEIGHT + 0.25, 0.0), b + Vector3(0.0, DRIFT_HEIGHT + 0.25, 0.0), DRIFT_HALF * 2.0 + 1.6, 0.5, SLATE.darkened(0.4))
		# The pool of lamplight on the floor, and the sleepers and rails over it.
		ground.box(Vector3(DRIFT_HALF * 1.5, 0.012, 2.4), mid + Vector3(0.0, 0.008, 0.0), Garage.glow(Color(0.42, 0.33, 0.2), 0.4))
		for i in 5:
			ground.box(Vector3(2.3, 0.04, 0.24), a.lerp(b, (float(i) + 0.5) / 5.0) + Vector3(0.0, 0.02, 0.0), TIMBER.darkened(0.45))
		roofing.box(Vector3(DRIFT_HALF * 2.0, 0.18, 0.18), mid + Vector3(0.0, DRIFT_HEIGHT - 0.09, 0.0), Garage.glow(ARCH_YELLOW.darkened(0.35), 0.2))
		# The lamp of this bay.
		ground.box(Vector3(0.03, 0.4, 0.03), mid + Vector3(0.0, DRIFT_HEIGHT - 0.38, 0.0), BAKELITE)
		ground.box(Vector3(0.24, 0.28, 0.24), mid + Vector3(0.0, DRIFT_HEIGHT - 0.7, 0.0), Garage.glow(WARM, 0.97))
		for side: float in [-1.0, 1.0]:
			_rod(ground, a + Vector3(side * CarBody.HALF_TRACK, 0.045, 0.0), b + Vector3(side * CarBody.HALF_TRACK, 0.045, 0.0), 0.08, Garage.glow(RAIL_SHINE, 0.22))
			var kit: ModelKit = sides[side]
			for half in 2:
				var pick := bay * 13 + half * 5 + int(side) * 3
				var start := a.lerp(b, float(half) * 0.5)
				var end := a.lerp(b, float(half) * 0.5 + 0.5)
				var relief := 0.25 * SimMath.hash2(pick, 4)
				# The half of the bay by the lamp is lit by it.
				var tone := _varied(Color(0.2, 0.19, 0.22), pick, 0.12)
				if half == 0 or bay == 0:
					tone = Garage.glow(_varied(Color(0.36, 0.3, 0.24), pick, 0.1), 0.38)
				var out := Vector3(side * (DRIFT_HALF + 0.5 + relief * 0.5), DRIFT_HEIGHT * 0.5, 0.0)
				_slab(kit, start + out, end + out, 1.0 - relief, DRIFT_HEIGHT + 0.6, tone)
				if SimMath.hash2(pick, 7) < 0.45:
					var seam := start.lerp(end, 0.5) + Vector3(side * (DRIFT_HALF - 0.01 + relief), 0.25 + 0.5 * SimMath.hash2(pick, 8), 0.0)
					kit.box(Vector3(0.05, 0.1 + 0.12 * SimMath.hash2(pick, 9), 0.5 + 0.9 * SimMath.hash2(pick, 10)), seam, Garage.glow(ORE, 0.9))
			kit.box(Vector3(0.18, DRIFT_HEIGHT, 0.18), mid + Vector3(side * (DRIFT_HALF - 0.12), DRIFT_HEIGHT * 0.5, 0.0), Garage.glow(ARCH_YELLOW.darkened(0.35), 0.2))
	var far := FRONT + WALL_DEPTH + DRIFT_BAY * float(DRIFT_BAYS)
	ground.box(Vector3(DRIFT_HALF * 2.0 + 2.0, DRIFT_HEIGHT + 2.0, 0.4), Vector3(0.0, DRIFT_HEIGHT * 0.5 - _down(far - FRONT), far + 0.2), Color(0.01, 0.01, 0.015))
	put(ground.build(), Vector3.ZERO)
	piece(roofing.build(), Vector3(0.0, DRIFT_HEIGHT, FRONT + 2.0), Vector3.DOWN)
	for side: float in [-1.0, 1.0]:
		piece((sides[side] as ModelKit).build(), Vector3(side * DRIFT_HALF, 0.0, FRONT + 2.0), Vector3(-side, 0.0, 0.0))


# --- The north wall: the lamp room -------------------------------------------

# Racks of cap lamps on charge, a few hundred of them and most of them dark,
# each with its brass tally under it; the issuing counter at the end.
func _lamp_room(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var columns := 40
	var rows := 6
	var width := 7.4
	var pitch := width / float(columns)
	for upright in 6:
		kit.box(Vector3(0.06, 2.3, 0.26), Vector3(-width * 0.5 + width * float(upright) / 5.0, 1.25, 0.13), STEEL)
	kit.box(Vector3(width + 0.2, 0.05, 0.3), Vector3(0.0, 2.42, 0.15), STEEL)
	for row in rows:
		var y := 0.42 + 0.33 * float(row)
		kit.box(Vector3(width, 0.03, 0.24), Vector3(0.0, y, 0.13), WOOD.lightened(0.08))
		kit.box(Vector3(width, 0.05, 0.03), Vector3(0.0, y + 0.25, 0.03), BAKELITE)
		for column in columns:
			var pick := row * 101 + column * 7
			var x := -width * 0.5 + pitch * (float(column) + 0.5)
			if SimMath.hash2(pick, 11) < 0.1:
				# Never handed back.
				kit.box(Vector3(0.05, 0.035, 0.006), Vector3(x, y - 0.045, 0.255), BRASS.darkened(0.2))
				continue
			kit.box(Vector3(0.11, 0.15, 0.1), Vector3(x, y + 0.09, 0.14), _varied(Color("#2b2d31"), pick, 0.2))
			kit.box(Vector3(0.07, 0.03, 0.07), Vector3(x, y + 0.18, 0.14), BRASS.darkened(0.35))
			var burning := SimMath.hash2(pick, 12) < 0.055
			kit.cylinder(0.085, 0.085, 0.03, 7, Vector3(x, y + 0.1, 0.2), Garage.glow(CARBIDE, 0.95) if burning else Color(0.2, 0.2, 0.19), Vector3(HALF_PI, 0.0, 0.0))
			if SimMath.hash2(pick, 13) < 0.1:
				kit.box(Vector3(0.02, 0.02, 0.01), Vector3(x + 0.04, y + 0.17, 0.2), Garage.glow(Color(0.4, 1.0, 0.5), 0.9))
			kit.box(Vector3(0.04, 0.035, 0.006), Vector3(x, y - 0.045, 0.255), BRASS)
	# The charging board: a slate panel, a knife switch, a dial, cable to the racks.
	kit.box(Vector3(0.8, 1.0, 0.06), Vector3(width * 0.5 + 0.7, 1.7, 0.03), Color(0.12, 0.12, 0.14))
	kit.box(Vector3(0.06, 0.34, 0.05), Vector3(width * 0.5 + 0.55, 1.75, 0.09), BRASS, Vector3(0.0, 0.0, 0.3))
	kit.cylinder(0.26, 0.26, 0.05, 10, Vector3(width * 0.5 + 0.88, 1.9, 0.08), ENAMEL, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.015, 0.1, 0.01), Vector3(width * 0.5 + 0.86, 1.93, 0.11), Color("#b5382a"), Vector3(0.0, 0.0, 0.6))
	kit.box(Vector3(0.9, 0.04, 0.04), Vector3(width * 0.5 + 0.2, 2.44, 0.06), BAKELITE)
	# The counter where they were handed out, with the book.
	kit.box(Vector3(1.3, 0.06, 0.6), Vector3(-width * 0.5 - 0.85, 0.98, 0.3), WOOD.lightened(0.15))
	kit.box(Vector3(1.2, 0.95, 0.5), Vector3(-width * 0.5 - 0.85, 0.475, 0.27), WOOD.darkened(0.1))
	kit.box(Vector3(0.4, 0.04, 0.3), Vector3(-width * 0.5 - 0.7, 1.03, 0.3), Color("#4a2f2a"), Vector3(0.0, 0.2, 0.0))
	kit.box(Vector3(0.36, 0.012, 0.27), Vector3(-width * 0.5 - 0.7, 1.056, 0.3), ENAMEL, Vector3(0.0, 0.2, 0.0))
	# The carbide lamp he reads them by, on its hook.
	kit.box(Vector3(0.03, 0.03, 0.34), Vector3(-width * 0.5 - 0.5, 2.62, 0.17), IRON)
	kit.cylinder(0.14, 0.2, 0.24, 8, Vector3(-width * 0.5 - 0.5, 2.44, 0.3), BRASS)
	kit.cylinder(0.2, 0.2, 0.04, 8, Vector3(-width * 0.5 - 0.5, 2.44, 0.4), Garage.glow(CARBIDE, 0.95), Vector3(HALF_PI, 0.0, 0.0))
	wall_node.mount(kit.build(), 6.3, 0.0, 0.0)
	wall_node.mount(signboard("LAMP ROOM", {"height": 0.2, "board": ENAMEL.darkened(0.1), "ink": HAZARD_BLACK}), 6.3, 2.85, 0.02)


# --- The south wall ------------------------------------------------------

# The dresser: a kitchen dresser with its plates gone, and on its shelves what
# has come down the hoist from up the line.
func _dresser(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(1.8, 0.9, 0.55), Vector3(0.0, 0.45, 0.275), DRESSER)
	kit.box(Vector3(1.9, 0.05, 0.62), Vector3(0.0, 0.925, 0.3), WOOD.lightened(0.2))
	for x: float in [-0.45, 0.45]:
		kit.box(Vector3(0.78, 0.5, 0.02), Vector3(x, 0.36, 0.555), DRESSER.darkened(0.12))
		kit.box(Vector3(0.78, 0.16, 0.02), Vector3(x, 0.76, 0.555), DRESSER.darkened(0.12))
		kit.cylinder(0.05, 0.05, 0.04, 6, Vector3(x, 0.76, 0.58), BRASS, Vector3(HALF_PI, 0.0, 0.0))
		kit.cylinder(0.05, 0.05, 0.04, 6, Vector3(x * 0.25, 0.4, 0.58), BRASS, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(1.8, 1.25, 0.04), Vector3(0.0, 1.57, 0.02), DRESSER.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 1.25, 0.26), Vector3(side * 0.875, 1.57, 0.13), DRESSER)
	for shelf: float in [1.42, 1.86]:
		kit.box(Vector3(1.8, 0.035, 0.26), Vector3(0.0, shelf, 0.13), DRESSER.lightened(0.06))
		kit.box(Vector3(1.8, 0.03, 0.015), Vector3(0.0, shelf + 0.07, 0.24), DRESSER.darkened(0.1))
	kit.box(Vector3(1.94, 0.09, 0.32), Vector3(0.0, 2.24, 0.15), DRESSER.darkened(0.1))
	# On the top: a jar of clear spirit, stoppered with a scrap of signal flag.
	kit.cylinder(0.2, 0.2, 0.3, 9, Vector3(-0.6, 1.1, 0.32), Color(0.72, 0.84, 0.86))
	kit.cylinder(0.17, 0.17, 0.2, 8, Vector3(-0.6, 1.07, 0.32), Garage.glow(Color(0.8, 0.9, 0.92), 0.25))
	kit.cylinder(0.1, 0.12, 0.07, 7, Vector3(-0.6, 1.28, 0.32), Color("#c9342a"))
	kit.box(Vector3(0.1, 0.012, 0.13), Vector3(-0.56, 1.32, 0.36), Color("#e8d23a"), Vector3(0.5, 0.4, 0.3))
	# A loaf wrapped in a cloth, and an ingot with a foundry mark.
	kit.blob(0.12, Vector3(0.05, 1.04, 0.34), ENAMEL.darkened(0.05), Vector3(1.5, 0.85, 1.0))
	kit.box(Vector3(0.14, 0.03, 0.12), Vector3(0.17, 1.1, 0.34), Color("#b98a4e"), Vector3(0.0, 0.3, 0.2))
	kit.box(Vector3(0.34, 0.09, 0.14), Vector3(0.6, 0.995, 0.36), Color("#8f8376"), Vector3(0.0, -0.3, 0.0))
	kit.box(Vector3(0.26, 0.02, 0.1), Vector3(0.6, 1.05, 0.36), Color("#a59a8c"), Vector3(0.0, -0.3, 0.0))
	kit.box(Vector3(0.08, 0.005, 0.05), Vector3(0.6, 1.062, 0.36), Garage.glow(Color(1.0, 0.45, 0.15), 0.5), Vector3(0.0, -0.3, 0.0))
	# The lower shelf: a thermos and a child's tin bucket, each with its label.
	kit.cylinder(0.13, 0.13, 0.3, 8, Vector3(-0.5, 1.59, 0.13), Color("#3d5f8a"))
	kit.cylinder(0.11, 0.13, 0.07, 8, Vector3(-0.5, 1.77, 0.13), TIN)
	kit.cylinder(0.24, 0.17, 0.2, 9, Vector3(0.05, 1.54, 0.13), Color("#d6492f"))
	kit.cylinder(0.25, 0.25, 0.015, 9, Vector3(0.05, 1.645, 0.13), Color("#e8d23a"))
	kit.box(Vector3(0.24, 0.012, 0.012), Vector3(0.05, 1.7, 0.13), TIN)
	for x: float in [-0.38, 0.2]:
		kit.box(Vector3(0.11, 0.07, 0.004), Vector3(x, 1.5, 0.25), LABEL, Vector3(0.0, 0.0, 0.15))
		kit.box(Vector3(0.006, 0.1, 0.004), Vector3(x - 0.03, 1.56, 0.245), WOOD, Vector3(0.0, 0.0, 0.4))
	kit.box(Vector3(0.22, 0.16, 0.14), Vector3(0.6, 1.52, 0.13), Color("#7a5a3a"))
	# The upper shelf: letters in bundles, a tram bell, somebody's goggles.
	for bundle in 4:
		kit.box(Vector3(0.16, 0.05 + 0.03 * float(bundle % 2), 0.11), Vector3(-0.65 + 0.2 * float(bundle), 1.91 + 0.015 * float(bundle % 2), 0.13), LABEL.darkened(0.08 * float(bundle % 3)), Vector3(0.0, 0.2 * float(bundle) - 0.3, 0.0))
	kit.cylinder(0.08, 0.2, 0.14, 8, Vector3(0.3, 1.95, 0.13), BRASS)
	kit.box(Vector3(0.2, 0.06, 0.06), Vector3(0.65, 1.91, 0.14), Color("#3a2f2a"))
	# The carbide lamp on the top of it.
	kit.cylinder(0.14, 0.18, 0.2, 8, Vector3(0.55, 2.39, 0.16), BRASS)
	kit.cylinder(0.2, 0.2, 0.04, 8, Vector3(0.55, 2.4, 0.27), Garage.glow(CARBIDE, 0.95), Vector3(HALF_PI, 0.0, 0.0))
	wall_node.mount(kit.build(), FRONT - 3.2, 0.0, 0.0)


# Beside the dresser: the candlestick telephone on its bracket, the shaft line
# to Station Nine, and the telegraph sounder he cannot read.
func _telephone(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.5, 0.04, 0.3), Vector3(0.0, 0.0, 0.15), WOOD)
	_rod(kit, Vector3(0.0, -0.3, 0.02), Vector3(0.0, -0.02, 0.26), 0.04, IRON)
	kit.cylinder(0.2, 0.24, 0.05, 9, Vector3(0.1, 0.045, 0.16), BAKELITE)
	kit.cylinder(0.05, 0.05, 0.34, 7, Vector3(0.1, 0.23, 0.16), BAKELITE)
	kit.cylinder(0.12, 0.07, 0.09, 8, Vector3(0.1, 0.42, 0.2), BAKELITE, Vector3(1.1, 0.0, 0.0))
	kit.box(Vector3(0.1, 0.02, 0.03), Vector3(0.17, 0.3, 0.16), BRASS)
	kit.cylinder(0.07, 0.1, 0.2, 7, Vector3(0.24, 0.24, 0.16), BAKELITE)
	kit.box(Vector3(0.02, 1.9, 0.02), Vector3(-0.2, 0.95, 0.01), BAKELITE)
	# The sounder, on a shelf of its own lower down.
	kit.box(Vector3(0.4, 0.035, 0.24), Vector3(-0.75, -0.3, 0.12), WOOD)
	kit.box(Vector3(0.28, 0.03, 0.16), Vector3(-0.75, -0.27, 0.12), WOOD.darkened(0.3))
	for coil: float in [-0.05, 0.05]:
		kit.cylinder(0.07, 0.07, 0.1, 7, Vector3(-0.75 + coil, -0.2, 0.1), Color("#254a3a"))
	kit.box(Vector3(0.22, 0.02, 0.03), Vector3(-0.75, -0.13, 0.12), BRASS)
	kit.box(Vector3(0.03, 0.1, 0.03), Vector3(-0.64, -0.2, 0.16), BRASS)
	wall_node.mount(kit.build(), FRONT - 5.0, 1.35, 0.0)
	wall_node.mount(signboard("STATION 9", {"height": 0.07, "board": ENAMEL, "ink": HAZARD_BLACK, "pad": 0.03}), FRONT - 5.1, 2.05, 0.01)


# The brass cage on its hook, and Deputy in it: the one bright colour here.
func _canary(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	_rod(kit, Vector3(0.0, 0.55, 0.0), Vector3(0.0, 0.62, 0.5), 0.035, IRON)
	kit.box(Vector3(0.02, 0.16, 0.02), Vector3(0.0, 0.52, 0.5), BRASS)
	kit.cylinder(0.08, 0.44, 0.14, 10, Vector3(0.0, 0.4, 0.5), BRASS)
	kit.cylinder(0.46, 0.46, 0.04, 10, Vector3(0.0, -0.1, 0.5), BRASS.darkened(0.15))
	kit.cylinder(0.44, 0.44, 0.025, 10, Vector3(0.0, 0.33, 0.5), BRASS)
	for bar in 12:
		var around := float(bar) / 12.0 * TAU
		kit.box(Vector3(0.012, 0.44, 0.012), Vector3(sin(around) * 0.215, 0.12, 0.5 + cos(around) * 0.215), BRASS.lightened(0.1))
	kit.box(Vector3(0.36, 0.015, 0.015), Vector3(0.0, 0.04, 0.5), WOOD)
	wall_node.mount(kit.build(), FRONT - 1.4, 1.6, 0.0)
	var bird := ModelKit.new()
	bird.blob(0.055, Vector3(0.0, 0.06, 0.0), Garage.glow(CANARY, 0.55), Vector3(1.0, 1.0, 1.35))
	bird.blob(0.04, Vector3(0.0, 0.13, 0.05), Garage.glow(CANARY, 0.6))
	bird.box(Vector3(0.02, 0.015, 0.03), Vector3(0.0, 0.125, 0.095), Color("#e08a2a"))
	bird.box(Vector3(0.05, 0.015, 0.1), Vector3(0.0, 0.05, -0.1), CANARY.darkened(0.15), Vector3(0.3, 0.0, 0.0))
	_bird = wall_node.mount(bird.build(), FRONT - 1.4, 1.65, 0.5)
	_bird_rest = _bird.position


# --- In the room -----------------------------------------------------------

# The pot-bellied stove with the kettle on it, its pipe up into the rock, ore
# tubs turned over for seats and two tin mugs set out.
func _stove() -> void:
	var kit := ModelKit.new()
	var at := Vector3(5.0, 0.0, 0.5)
	kit.box(Vector3(1.1, 0.04, 1.1), at + Vector3(0.0, 0.02, 0.0), STEEL)
	for leg in 3:
		var around := float(leg) / 3.0 * TAU
		kit.box(Vector3(0.07, 0.22, 0.07), at + Vector3(sin(around) * 0.26, 0.13, cos(around) * 0.26), IRON)
	kit.cylinder(0.5, 0.62, 0.3, 10, at + Vector3(0.0, 0.37, 0.0), IRON.lightened(0.05))
	kit.cylinder(0.72, 0.5, 0.36, 10, at + Vector3(0.0, 0.7, 0.0), IRON.lightened(0.08))
	kit.cylinder(0.52, 0.72, 0.3, 10, at + Vector3(0.0, 1.03, 0.0), IRON.lightened(0.05))
	kit.cylinder(0.58, 0.58, 0.05, 10, at + Vector3(0.0, 1.2, 0.0), IRON.lightened(0.14))
	# The fire door, toward the car, with the fire showing through it.
	kit.box(Vector3(0.05, 0.22, 0.26), at + Vector3(-0.34, 0.7, 0.0), IRON.lightened(0.16))
	for slot in 3:
		kit.box(Vector3(0.06, 0.035, 0.2), at + Vector3(-0.345, 0.64 + 0.06 * float(slot), 0.0), Garage.glow(STOVE_FIRE, 0.95))
	kit.box(Vector3(0.05, 0.05, 0.3), at + Vector3(-0.3, 0.33, 0.0), Garage.glow(STOVE_FIRE.darkened(0.2), 0.8))
	# The pipe.
	kit.cylinder(0.16, 0.16, ROOF - 1.6, 8, at + Vector3(0.14, 1.22 + (ROOF - 1.6) * 0.5, 0.0), IRON.lightened(0.1))
	kit.cylinder(0.2, 0.2, 0.06, 8, at + Vector3(0.14, 2.4, 0.0), IRON.lightened(0.2))
	# The kettle.
	kit.cylinder(0.2, 0.28, 0.18, 9, at + Vector3(-0.1, 1.31, 0.05), Color("#3f4a52"))
	kit.cylinder(0.08, 0.08, 0.03, 6, at + Vector3(-0.1, 1.41, 0.05), IRON)
	_rod(kit, at + Vector3(-0.2, 1.33, 0.05), at + Vector3(-0.34, 1.42, 0.05), 0.035, Color("#3f4a52"))
	for arc in 5:
		var around := float(arc) / 4.0 * PI
		kit.box(Vector3(0.015, 0.015, 0.07), at + Vector3(-0.1, 1.42 + sin(around) * 0.11, 0.05 - cos(around) * 0.11), IRON, Vector3(-around + HALF_PI, 0.0, 0.0))
	# Steam, a few pale wisps.
	for wisp in 3:
		kit.box(Vector3(0.03, 0.12, 0.03), at + Vector3(-0.36 - 0.03 * float(wisp), 1.52 + 0.14 * float(wisp), 0.05 + 0.03 * float(wisp % 2)), Garage.glow(Color(0.5, 0.5, 0.5), 0.3))
	# Coal in a tub, and the shovel.
	_tub(kit, at + Vector3(0.9, 0.0, 0.9), 20.0, false)
	for lump in 7:
		kit.box(Vector3(0.14, 0.1, 0.12), at + Vector3(0.9 + 0.3 * (SimMath.hash2(lump, 3) - 0.5), 0.56, 0.9 + 0.4 * (SimMath.hash2(lump, 4) - 0.5)), Color(0.06, 0.06, 0.07), Vector3(float(lump), float(lump) * 2.0, 0.0))
	# Seats: ore tubs turned over, and one for a table with the two mugs on it.
	_tub(kit, at + Vector3(-1.2, 0.0, 1.25), -25.0, true)
	_tub(kit, at + Vector3(0.2, 0.0, -1.5), 60.0, true)
	_tub(kit, at + Vector3(-1.25, 0.0, -0.75), 8.0, true)
	for mug: float in [-0.12, 0.14]:
		var on := at + Vector3(-1.25 + mug, 0.61, -0.75 + mug * 0.7)
		kit.cylinder(0.11, 0.1, 0.11, 8, on, TIN)
		kit.cylinder(0.09, 0.09, 0.012, 8, on + Vector3(0.0, 0.05, 0.0), Color("#5a3a22"))
		kit.box(Vector3(0.015, 0.06, 0.05), on + Vector3(0.0, 0.0, 0.075), TIN.darkened(0.15))
	kit.box(Vector3(0.4, 0.03, 0.3), at + Vector3(-1.2, 0.565, 1.25), Color("#7a4a3a"), Vector3(0.0, -0.4, 0.0))
	# It stands between the car and the south wall, so it goes when it is in the way.
	in_the_way(Vector2(at.x, at.z), Vector2(at.x, at.z), 1.5, ROOF).adopt(put(kit.build(), Vector3.ZERO))
	flicker(lamp(at + Vector3(-0.7, 0.75, 0.0), STOVE_FIRE, 1.7, 6.0))


# An ore tub off its wheels, added to `kit` at `at`: upside down for a seat,
# or the right way up.
static func _tub(kit: ModelKit, at: Vector3, yaw_deg: float, upturned: bool) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var rust := Color("#6a4a38")
	if upturned:
		kit.box(Vector3(0.8, 0.5, 1.0), at + Vector3(0.0, 0.25, 0.0), rust, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.66, 0.06, 0.86), at + Vector3(0.0, 0.52, 0.0), rust.darkened(0.2), Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.86, 0.06, 1.06), at + Vector3(0.0, 0.04, 0.0), rust.darkened(0.3), Vector3(0.0, yaw, 0.0))
	else:
		kit.box(Vector3(0.8, 0.5, 1.0), at + Vector3(0.0, 0.25, 0.0), rust, Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.86, 0.06, 1.06), at + Vector3(0.0, 0.5, 0.0), rust.darkened(0.3), Vector3(0.0, yaw, 0.0))
		kit.box(Vector3(0.7, 0.02, 0.9), at + Vector3(0.0, 0.51, 0.0), Color(0.05, 0.05, 0.06), Vector3(0.0, yaw, 0.0))


# The west wall, behind the hoist: the yard's board, the shaft signals, and
# what has been stacked there.
func _back_wall(wall_node: GarageWall) -> void:
	wall_node.mount(signboard("SUMP YARD\nFREIGHT SHAFT  NO MEN TO RIDE", {"height": 0.17, "board": ENAMEL.darkened(0.1), "ink": HAZARD_BLACK}), WIDTH * 0.5, 2.6, 0.02)
	var kit := ModelKit.new()
	# The signal bell and its code.
	kit.box(Vector3(0.5, 0.7, 0.05), Vector3(0.0, 0.0, 0.025), WOOD.darkened(0.1))
	kit.cylinder(0.3, 0.3, 0.08, 10, Vector3(0.0, 0.14, 0.09), BRASS, Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.06, 0.06, 0.1, 6, Vector3(0.0, 0.14, 0.13), BRASS.darkened(0.3), Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.03, 0.9, 0.03), Vector3(0.18, -0.6, 0.05), IRON)
	kit.box(Vector3(0.12, 0.05, 0.05), Vector3(0.18, -1.05, 0.05), Color("#b5382a"))
	wall_node.mount(kit.build(), 3.6, 1.9, 0.0)
	wall_node.mount(signboard("1 STOP\n2 LOWER\n3 RAISE", {"height": 0.08, "board": ENAMEL, "ink": HAZARD_BLACK, "pad": 0.04}), 2.9, 1.85, 0.01)
	wall_node.mount(GarageProps.pipe_run(4.0, STEEL_WORN), 11.0, 2.9, 0.0)
	wall_node.mount(GarageProps.barrel(Color("#3d4a52"), STEEL), 4.4, 0.0, 0.55)
	wall_node.mount(GarageProps.crate(0.8, TIMBER), 12.6, 0.0, 0.6)
	wall_node.mount(GarageProps.crate(0.55, TIMBER.darkened(0.15)), 12.5, 0.8, 0.6, 20.0)
