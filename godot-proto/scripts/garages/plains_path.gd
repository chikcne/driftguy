extends Garage

# Dray's Barn: a hay barn on the line where the sand ends and the grass
# starts, kept by Hester "Ma" Dray. See design/biomes/plains.md, section 7.
#
# The car stands on a threshing floor in the middle. The east wall (ahead of
# the car) is a pair of open doors onto the path and the grass, with a horned
# skull over them; the north wall (the car's left) has her table and range;
# the south wall has the tack. The morning comes in through the gaps between
# the boards. The camera opens looking out of the doors, past the car.

const SILVER := Color("#9c968a") # weathered boards
const SILVER_DARK := Color("#69645c")
const HONEY := Color("#c2924d") # wood that is still handled
const STRAW := Color("#e4c262")
const STRAW_DARK := Color("#b48f3c")
const EARTH := Color("#7b6047")
const IRON := Color("#3b3735")
const STOVE_BLACK := Color("#1e1c1e")
const CLOTH := Color("#efe6d0")
const LEATHER := Color("#7b4b2b")
const CROCK := Color("#d8cbb0")
const RUT := Color("#dcc592")
const HIDE := Color("#3d2c24")
const WIDTH := 11.0
const DEPTH := 14.0
const EAVE := 4.4
const KNEE_X := 3.0 # the gambrel's break, from the middle
const KNEE_Y := 6.9
const RIDGE := 8.0
const LOFT_Y := 3.0
const LOFT_EDGE := -3.4
const FRONT_DOOR := {"at": WIDTH * 0.5, "width": 4.6, "height": 3.1}
const BACK_DOOR := {"at": WIDTH * 0.5, "width": 4.4, "height": 2.75}
const HOOK_UP := 3.55
const HOOK_DOWN := 2.5
const HALF_PI := PI * 0.5

var _fan: Node3D
var _hook: Node3D
var _hook_tween: Tween


func _build() -> void:
	camera_home = {"yaw_deg": 197.0, "tilt_deg": 8.0, "distance": 9.0}
	camera_limits = {"min_distance": 6.0, "max_distance": 10.0, "min_tilt_deg": 4.0, "max_tilt_deg": 52.0}

	# Morning: the sun is low in the east-south-east, on the doors and on the
	# south wall, so it comes through their boards and across the floor.
	outside("", {"sun_yaw_deg": 52.0, "sun_elevation_deg": 19.0})
	# The gaps are narrow. Shadows are kept to the barn so they stay sharp.
	sun.directional_shadow_max_distance = 26.0
	ambience(Color(0.3, 0.25, 0.22))

	var half_width := WIDTH * 0.5
	var half_depth := DEPTH * 0.5
	floor_slab(Vector2.ZERO, Vector2(WIDTH + 0.8, DEPTH + 0.8), EARTH, {"style": "plain"})
	var front_gaps: Array = []
	var right_gaps: Array = []
	var unlit: Array = []
	walls["front"] = wall_from(_boards(WIDTH, 1, FRONT_DOOR, true, front_gaps), Vector2(-half_width, half_depth), Vector2(half_width, half_depth), EAVE)
	walls["right"] = wall_from(_boards(DEPTH, 2, {}, false, right_gaps), Vector2(half_width, half_depth), Vector2(half_width, -half_depth), EAVE)
	walls["back"] = wall_from(_boards(WIDTH, 3, BACK_DOOR, true, unlit), Vector2(half_width, -half_depth), Vector2(-half_width, -half_depth), EAVE)
	walls["left"] = wall_from(_boards(DEPTH, 4, {}, false, unlit), Vector2(-half_width, -half_depth), Vector2(-half_width, half_depth), EAVE)
	roof = piece(_gambrel(), Vector3(0.0, EAVE, 0.0), Vector3.DOWN)
	car_entry = Vector3(0.0, 0.0, -(half_depth + 11.0))
	car_exit = Vector3(0.0, 0.0, half_depth + 13.0)

	put(_threshing_floor(), Vector3.ZERO)
	park_at(Vector3(0.0, 0.06, 0.0))
	put(_loose_straw(), Vector3.ZERO)
	_loft()
	_tackle()
	_kitchen(walls["left"])
	_door_wall(walls["front"])
	_tack_wall(walls["right"])

	# The blades of light, where the widest gaps are, and the dust in them.
	for gap: Array in right_gaps:
		var z: float = half_depth - float(gap[0])
		if z > LOFT_EDGE + 0.6:
			GarageAir.shaft(self, Vector3(half_width, 2.3, z), Vector3(0.0, 0.0, float(gap[1]) * 0.5), Vector3(0.0, 1.9, 0.0), Vector3.ZERO, {"strength": 0.036, "fade": 0.3, "dust": 9})
	for gap: Array in front_gaps:
		GarageAir.shaft(self, Vector3(-half_width + float(gap[0]), 2.3, half_depth), Vector3(float(gap[1]) * 0.5, 0.0, 0.0), Vector3(0.0, 1.9, 0.0), Vector3.ZERO, {"strength": 0.036, "fade": 0.3, "dust": 9})
	GarageAir.shaft(self, Vector3(0.0, 1.8, half_depth), Vector3(2.2, 0.0, 0.0), Vector3(0.0, 1.6, 0.0), Vector3.ZERO, {"strength": 0.012, "fade": 0.2, "dust": 46})

	# Daylight coming back off the floor by the doors, the fire in the range,
	# and what the back door lets in under the loft. The jar lamps are for dusk.
	lamp(Vector3(-0.6, 1.0, 4.6), Color(1.0, 0.86, 0.6), 0.75, 8.0)
	flicker(lamp(Vector3(-4.2, 0.5, -1.9), Color(1.0, 0.5, 0.2), 1.3, 3.6))
	lamp(Vector3(0.0, 1.3, -5.6), Color(1.0, 0.8, 0.62), 0.5, 6.0)

	_grass_east(walls["front"])
	_sand_west()


func _process(delta: float) -> void:
	super(delta)
	if _fan != null:
		_fan.rotate_object_local(Vector3.FORWARD, delta * 1.1)


# The block and tackle comes down for the weapons and goes back up.
func stage_changed(stage: String) -> void:
	if _hook == null or (stage != "paying" and stage != "shopping"):
		return
	if _hook_tween != null:
		_hook_tween.kill()
	_hook_tween = create_tween()
	_hook_tween.tween_property(_hook, "position:y", HOOK_DOWN if stage == "paying" else HOOK_UP, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- The building -------------------------------------------------------

# How high the gambrel roof is, `across` metres from the middle of the barn.
func _roof_line(across: float) -> float:
	var out := absf(across)
	if out > KNEE_X:
		return lerpf(KNEE_Y, EAVE, (out - KNEE_X) / (WIDTH * 0.5 - KNEE_X))
	return lerpf(RIDGE, KNEE_Y, out / KNEE_X)


# A wall of weathered boards with gaps between them, on its posts and rails,
# in wall space (Garage.wall_from). `door` is {"at", "width", "height"} or
# empty; a `gabled` wall runs up to the roof line. The gaps wide enough to let
# a blade of sun through are added to `wide_gaps` as [middle, width].
func _boards(length: float, wall_seed: int, door: Dictionary, gabled: bool, wide_gaps: Array) -> ArrayMesh:
	var kit := ModelKit.new()
	var door_at: float = door.get("at", 0.0)
	var door_half: float = float(door.get("width", 0.0)) * 0.5
	var door_height: float = door.get("height", 0.0)
	var x := 0.0
	var index := 0
	var since_wide := 1
	while x < length - 0.06:
		var pick := wall_seed * 977 + index * 31
		var width := minf(0.22 + 0.14 * SimMath.hash2(pick, 1), length - x)
		var middle := x + width * 0.5
		var in_door := absf(middle - door_at) < door_half
		var top := _roof_line(middle - length * 0.5) if gabled else EAVE
		var foot := 0.0
		if in_door:
			foot = door_height
		elif SimMath.hash2(pick, 2) < 0.07:
			foot = 0.2 + 0.5 * SimMath.hash2(pick, 3) # rotted at the foot
		var shade := (SimMath.hash2(pick, 4) - 0.5) * 0.3
		var tone := SILVER.lightened(shade) if shade > 0.0 else SILVER.darkened(-shade)
		if SimMath.hash2(pick, 5) < 0.1:
			tone = HONEY.lerp(SILVER, 0.45) # a board that was replaced
		kit.box(Vector3(width, top - foot, 0.04), Vector3(middle, (top + foot) * 0.5, 0.02 + 0.014 * SimMath.hash2(pick, 6)), tone)
		x += width
		since_wide += 1
		var gap := 0.012 + 0.022 * SimMath.hash2(pick, 7)
		if since_wide >= 3 and (since_wide >= 5 or SimMath.hash2(pick, 8) < 0.5):
			gap = 0.1 + 0.07 * SimMath.hash2(pick, 9)
			since_wide = 0
			if not in_door and absf(x + gap * 0.5 - door_at) > door_half + 0.3:
				wide_gaps.append([x + gap * 0.5, gap])
		x += gap
		index += 1

	# The frame, on the inside: posts, two rails and the plate at the eaves.
	var posts := int(round(length / 3.5))
	for i in posts + 1:
		var at := clampf(length * float(i) / float(posts), 0.11, length - 0.11)
		if absf(at - door_at) < door_half:
			continue
		kit.box(Vector3(0.22, EAVE, 0.2), Vector3(at, EAVE * 0.5, -0.1), SILVER_DARK)
	for rail: float in [1.35, 2.95, EAVE - 0.1]:
		if door_half > 0.0 and rail < door_height:
			var side_length := door_at - door_half
			kit.box(Vector3(side_length, 0.14, 0.1), Vector3(side_length * 0.5, rail, -0.05), SILVER_DARK.lightened(0.08))
			kit.box(Vector3(side_length, 0.14, 0.1), Vector3(length - side_length * 0.5, rail, -0.05), SILVER_DARK.lightened(0.08))
		else:
			kit.box(Vector3(length, 0.16 if rail > 3.0 else 0.14, 0.1 if rail < 3.0 else 0.2), Vector3(length * 0.5, rail, -0.05 if rail < 3.0 else -0.1), SILVER_DARK.lightened(0.08))
	if door_half > 0.0:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.24, door_height, 0.26), Vector3(door_at + side * (door_half + 0.12), door_height * 0.5, -0.03), SILVER_DARK)
		kit.box(Vector3(door_half * 2.0 + 0.7, 0.26, 0.28), Vector3(door_at, door_height + 0.13, -0.03), SILVER_DARK)
	if gabled:
		# Studs up the gable, and the collar where the roof breaks.
		for across: float in [-KNEE_X, 0.0, KNEE_X]:
			var stud_top := _roof_line(across) - 0.1
			kit.box(Vector3(0.18, stud_top - EAVE, 0.16), Vector3(length * 0.5 + across, (stud_top + EAVE) * 0.5, -0.08), SILVER_DARK)
		kit.box(Vector3(KNEE_X * 2.0, 0.16, 0.14), Vector3(length * 0.5, KNEE_Y - 0.2, -0.07), SILVER_DARK.lightened(0.08))
	return kit.build()


# The gambrel roof, its tie beams and the hay track under the ridge, in garage
# space. One piece: it goes when the camera rises to the eaves.
func _gambrel() -> ArrayMesh:
	var kit := ModelKit.new()
	var half_width := WIDTH * 0.5
	var strips := 12
	var strip := (DEPTH + 1.2) / float(strips)
	var lower := Vector2(half_width + 0.45 - KNEE_X, KNEE_Y - (EAVE - 0.42))
	var upper := Vector2(KNEE_X, RIDGE - KNEE_Y)
	for side: float in [-1.0, 1.0]:
		for i in strips:
			var z := -(DEPTH + 1.2) * 0.5 + strip * (float(i) + 0.5)
			var shade := 0.12 * SimMath.hash2(i * 7 + int(side) * 3, 12)
			kit.box(Vector3(lower.length(), 0.07, strip + 0.01), Vector3(side * (KNEE_X + lower.x * 0.5), KNEE_Y - lower.y * 0.5, z), SILVER_DARK.darkened(shade), Vector3(0.0, 0.0, -side * lower.angle()))
			kit.box(Vector3(upper.length() + 0.1, 0.07, strip + 0.01), Vector3(side * upper.x * 0.5, KNEE_Y + upper.y * 0.5, z), SILVER_DARK.darkened(shade + 0.06), Vector3(0.0, 0.0, -side * upper.angle()))
		# Purlin at the break.
		kit.box(Vector3(0.2, 0.22, DEPTH), Vector3(side * (KNEE_X - 0.05), KNEE_Y - 0.16, 0.0), SILVER_DARK.lightened(0.1))
	for z: float in [-3.5, 0.0, 3.5]:
		kit.box(Vector3(WIDTH, 0.22, 0.22), Vector3(0.0, EAVE + 0.05, z), SILVER.darkened(0.25))
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.16, KNEE_Y - EAVE - 0.2, 0.16), Vector3(side * (KNEE_X - 0.05), (KNEE_Y + EAVE) * 0.5, z), SILVER.darkened(0.3))
	# The hay track, from the loft out over the floor.
	kit.box(Vector3(0.16, 0.2, 9.0), Vector3(0.0, 5.2, -2.3), IRON)
	for z: float in [-6.5, -3.5, 0.0, 2.0]:
		kit.box(Vector3(0.06, RIDGE - 5.3, 0.06), Vector3(0.0, (RIDGE + 5.3) * 0.5 - 0.05, z), IRON)
	kit.box(Vector3(0.3, 0.26, 0.4), Vector3(0.0, 5.02, 0.0), Palette.RUST)
	return kit.build()


# Worn timber under the car: boards running the way the car points.
func _threshing_floor() -> ArrayMesh:
	var kit := ModelKit.new()
	var boards := 15
	var board := 4.4 / float(boards)
	for i in boards:
		var x := -2.2 + board * (float(i) + 0.5)
		var worn := 0.1 if absf(absf(x) - CarBody.HALF_TRACK) < 0.3 else 0.0
		var tone := HONEY.lerp(SILVER, 0.35 + 0.3 * SimMath.hash2(i, 41)).lightened(worn)
		var short := 0.5 * SimMath.hash2(i, 42)
		kit.box(Vector3(board - 0.02, 0.06 + 0.006 * SimMath.hash2(i, 43), 7.6 - short), Vector3(x, 0.03, (SimMath.hash2(i, 44) - 0.5) * short), tone)
	for z: float in [-3.3, 0.0, 3.3]:
		for x: float in [-1.9, 1.9]:
			kit.box(Vector3(0.05, 0.012, 0.05), Vector3(x, 0.068, z), IRON)
	return kit.build()


# Straw: stalks all over the earth floor, and drifts of it against the walls.
func _loose_straw() -> ArrayMesh:
	var kit := ModelKit.new()
	for i in 170:
		var at := Vector3((SimMath.hash2(i, 51) - 0.5) * (WIDTH - 0.6), 0.008, (SimMath.hash2(i, 52) - 0.5) * (DEPTH - 0.6))
		if absf(at.x) < 2.3 and absf(at.z) < 3.9 and i % 5 != 0:
			continue
		if absf(at.x) < 2.3:
			at.y = 0.07 if absf(at.z) < 3.8 else 0.008
		kit.box(Vector3(0.22 + 0.25 * SimMath.hash2(i, 53), 0.012, 0.022), at, STRAW if i % 3 != 0 else STRAW_DARK, Vector3(0.0, SimMath.hash2(i, 54) * TAU, 0.0))
	var straw_floor := STRAW.lerp(EARTH, 0.35)
	var drifts: Array[Vector3] = [
		Vector3(5.1, 0.0, 6.5), Vector3(4.6, 0.0, 6.1), Vector3(5.0, 0.0, 1.9), Vector3(-5.0, 0.0, 6.4), Vector3(3.3, 0.0, 6.7),
		Vector3(-5.0, 0.0, -6.5), Vector3(-3.2, 0.0, -4.4), Vector3(2.6, 0.0, -2.9), Vector3(5.1, 0.0, -2.2), Vector3(4.2, 0.0, 0.9),
		Vector3(-2.7, 0.0, 6.6), Vector3(5.0, 0.0, 4.9), Vector3(-5.1, 0.0, 4.6),
	]
	for i in drifts.size():
		var spread := 0.42 + 0.3 * SimMath.hash2(i, 55)
		kit.blob(spread, drifts[i], straw_floor.darkened(0.1 * float(i % 3)), Vector3(1.4, 0.2, 1.0), 0.35, i + 3, 1, Vector3(0.0, float(i) * 1.7, 0.0))
	return kit.build()


# One hay bale, 1.0 by 0.45 by 0.5, added to `kit` at `at` and turned by `yaw`.
func _bale(kit: ModelKit, at: Vector3, yaw: float, pick: int) -> void:
	var tone := STRAW.darkened(0.16 * SimMath.hash2(pick, 61))
	kit.box(Vector3(1.0, 0.45, 0.5), at + Vector3(0.0, 0.225, 0.0), tone, Vector3(0.0, yaw, 0.0))
	for band: float in [-0.28, 0.28]:
		kit.box(Vector3(0.03, 0.47, 0.52), at + Vector3(cos(yaw) * band, 0.225, -sin(yaw) * band), Palette.ROPE_DARK, Vector3(0.0, yaw, 0.0))


# The hay loft over the back of the barn, on its posts, with its bales and the
# ladder up to it. It goes when the camera comes round behind it.
func _loft() -> void:
	var kit := ModelKit.new()
	var depth := DEPTH * 0.5 + LOFT_EDGE
	var middle := (LOFT_EDGE - DEPTH * 0.5) * 0.5
	for i in 9:
		var x := -WIDTH * 0.5 + 0.2 + (WIDTH - 0.4) * (float(i) + 0.5) / 9.0
		kit.box(Vector3((WIDTH - 0.4) / 9.0 - 0.02, 0.07, depth), Vector3(x, LOFT_Y, middle), SILVER.darkened(0.08 + 0.14 * SimMath.hash2(i, 71)))
	for i in 7:
		var x := -WIDTH * 0.5 + 0.5 + (WIDTH - 1.0) * float(i) / 6.0
		kit.box(Vector3(0.1, 0.2, depth), Vector3(x, LOFT_Y - 0.13, middle), SILVER_DARK)
	kit.box(Vector3(WIDTH - 0.3, 0.26, 0.2), Vector3(0.0, LOFT_Y - 0.14, LOFT_EDGE + 0.1), SILVER_DARK.lightened(0.1))
	for x: float in [-2.75, 2.75]:
		kit.box(Vector3(0.24, LOFT_Y - 0.25, 0.24), Vector3(x, (LOFT_Y - 0.25) * 0.5, LOFT_EDGE + 0.1), SILVER_DARK)
		for brace: float in [-1.0, 1.0]:
			kit.box(Vector3(0.9, 0.1, 0.12), Vector3(x + brace * 0.32, LOFT_Y - 0.6, LOFT_EDGE + 0.1), SILVER_DARK.lightened(0.06), Vector3(0.0, 0.0, brace * 0.8))
	var top := LOFT_Y + 0.035
	var stack: Array[Vector3] = [
		Vector3(3.9, top, -6.2), Vector3(2.8, top, -6.3), Vector3(4.2, top, -5.3), Vector3(1.7, top, -6.2),
		Vector3(3.4, top + 0.45, -6.2), Vector3(2.3, top + 0.45, -6.3), Vector3(4.1, top + 0.45, -5.5),
		Vector3(2.9, top + 0.9, -6.25), Vector3(-3.6, top, -6.1), Vector3(-4.3, top, -4.9), Vector3(-3.7, top + 0.45, -6.0),
	]
	for i in stack.size():
		_bale(kit, stack[i], (SimMath.hash2(i, 72) - 0.5) * 0.3 + (HALF_PI if i == 2 or i == 9 else 0.0), i)
	# Loose hay, hanging over the edge.
	var heaps: Array[Vector3] = [Vector3(-1.2, top + 0.1, -4.0), Vector3(0.5, top + 0.05, -3.9), Vector3(-2.3, top + 0.2, -4.8), Vector3(-0.3, top + 0.25, -5.2), Vector3(-0.4, top + 0.05, -3.7), Vector3(1.2, top + 0.15, -4.7), Vector3(-1.9, top + 0.02, -3.8)]
	for i in heaps.size():
		kit.blob(0.62, heaps[i], STRAW.darkened(0.1 + 0.08 * float(i % 3)), Vector3(1.3, 0.45, 1.0), 0.35, i + 21, 1, Vector3(0.0, float(i) * 1.3, 0.0))
	for i in 9:
		kit.box(Vector3(0.02, 0.3 + 0.3 * SimMath.hash2(i, 73), 0.02), Vector3(-2.2 + 0.4 * float(i) + 0.2 * SimMath.hash2(i, 74), LOFT_Y - 0.2, LOFT_EDGE + 0.22), STRAW_DARK, Vector3(0.0, 0.0, (SimMath.hash2(i, 75) - 0.5) * 0.5))
	var loft := piece(kit.build(), Vector3(0.0, 0.0, LOFT_EDGE), Vector3(0.0, 0.0, 1.0))
	loft.adopt(put(GarageProps.ladder(3.15, SILVER.darkened(0.15)), Vector3(3.45, 0.0, LOFT_EDGE + 0.22)))
	# Under it, by the back door: feed bins, sacks and a fork.
	var store := ModelKit.new()
	store.box(Vector3(1.5, 0.9, 0.8), Vector3(-4.6, 0.45, -6.3), SILVER.darkened(0.2))
	store.box(Vector3(1.56, 0.07, 0.86), Vector3(-4.6, 0.93, -6.3), HONEY.lerp(SILVER, 0.5), Vector3(0.08, 0.0, 0.0))
	for i in 4:
		store.blob(0.38, Vector3(-3.3 - 0.16 * float(i % 2), 0.22 + 0.3 * float(i / 2), -6.3 + 0.5 * float(i % 2)), CLOTH.darkened(0.12 + 0.07 * float(i)), Vector3(1.25, 0.6, 0.9), 0.14, i + 31)
	store.box(Vector3(0.04, 1.7, 0.04), Vector3(-5.25, 0.85, -4.6), HONEY.darkened(0.2), Vector3(0.12, 0.0, 0.0))
	for tine: float in [-0.08, 0.0, 0.08]:
		store.box(Vector3(0.015, 0.3, 0.015), Vector3(-5.25 + tine, 1.82, -4.5), IRON, Vector3(0.12, 0.0, 0.0))
	loft.adopt(put(store.build(), Vector3.ZERO))



# The block and tackle on the hay track, over the car.
func _tackle() -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(0.035, 4.6, 0.035), Vector3(0.0, 2.55, 0.0), Palette.ROPE_LIGHT)
	kit.box(Vector3(0.03, 4.6, 0.03), Vector3(0.09, 2.55, 0.0), Palette.ROPE)
	kit.box(Vector3(0.2, 0.3, 0.12), Vector3(0.045, 0.2, 0.0), HONEY.darkened(0.25))
	kit.cylinder(0.2, 0.2, 0.05, 8, Vector3(0.045, 0.2, 0.0), IRON, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.04, 0.22, 0.04), Vector3(0.045, -0.04, 0.0), IRON)
	kit.box(Vector3(0.16, 0.04, 0.04), Vector3(0.1, -0.15, 0.0), IRON)
	kit.box(Vector3(0.04, 0.12, 0.04), Vector3(0.17, -0.1, 0.0), IRON)
	_hook = put(kit.build(), Vector3(0.0, HOOK_UP, 0.0))


# --- The walls ----------------------------------------------------------

# North wall: the range with the stockpot on it, the firewood, the long table
# laid for one, and the shelf of preserves over it.
func _kitchen(wall_node: GarageWall) -> void:
	var soot := STOVE_BLACK
	var range_kit := ModelKit.new()
	range_kit.box(Vector3(1.35, 0.62, 0.7), Vector3(0.0, 0.53, 0.0), soot)
	range_kit.box(Vector3(1.45, 0.06, 0.78), Vector3(0.0, 0.87, 0.0), soot.lightened(0.1))
	for x: float in [-0.58, 0.58]:
		for z: float in [-0.27, 0.27]:
			range_kit.box(Vector3(0.09, 0.22, 0.09), Vector3(x, 0.11, z), soot)
	range_kit.box(Vector3(0.56, 0.4, 0.03), Vector3(0.32, 0.52, 0.36), soot.lightened(0.07))
	range_kit.box(Vector3(0.3, 0.03, 0.04), Vector3(0.32, 0.66, 0.39), Palette.METAL)
	range_kit.box(Vector3(0.44, 0.3, 0.03), Vector3(-0.36, 0.56, 0.36), soot.lightened(0.07))
	var ember := Garage.glow(Color(0.95, 0.36, 0.1), 0.55)
	for slit in 4:
		range_kit.box(Vector3(0.03, 0.12, 0.02), Vector3(-0.5 + 0.09 * float(slit), 0.58, 0.38), ember)
	range_kit.box(Vector3(1.45, 0.5, 0.05), Vector3(0.0, 1.15, -0.34), soot.lightened(0.05))
	range_kit.box(Vector3(1.45, 0.05, 0.24), Vector3(0.0, 1.42, -0.24), soot.lightened(0.1))
	range_kit.cylinder(0.2, 0.2, EAVE - 1.3, 8, Vector3(0.42, (EAVE + 1.5) * 0.5, -0.2), soot.lightened(0.04))
	range_kit.cylinder(0.24, 0.24, 0.08, 8, Vector3(0.42, 2.6, -0.2), IRON)
	# The stockpot, and the kettle.
	range_kit.cylinder(0.5, 0.46, 0.4, 10, Vector3(-0.3, 1.1, 0.02), Color("#5d6f78"))
	range_kit.cylinder(0.53, 0.53, 0.04, 10, Vector3(-0.3, 1.32, 0.02), Color("#4a5a62"))
	range_kit.cylinder(0.08, 0.08, 0.05, 6, Vector3(-0.3, 1.36, 0.02), IRON)
	for x: float in [-0.58, -0.02]:
		range_kit.box(Vector3(0.06, 0.04, 0.14), Vector3(x, 1.22, 0.02), IRON)
	range_kit.cylinder(0.14, 0.26, 0.2, 8, Vector3(0.4, 1.0, 0.1), Palette.RUST_LIGHT.darkened(0.2))
	range_kit.box(Vector3(0.2, 0.04, 0.04), Vector3(0.56, 1.04, 0.1), Palette.RUST_LIGHT.darkened(0.2), Vector3(0.0, 0.0, 0.5))
	wall_node.mount(range_kit.build(), 5.1, 0.0, 0.5)
	var logs := ModelKit.new()
	for i in 9:
		var row := 0 if i < 4 else (1 if i < 7 else 2)
		var column := i if i < 4 else (i - 4 if i < 7 else i - 7)
		logs.cylinder(0.17, 0.17, 0.55, 6, Vector3(-0.3 + 0.19 * float(column) + 0.09 * float(row), 0.09 + 0.155 * float(row), 0.0), Palette.DEAD_WOOD.lightened(0.18 * SimMath.hash2(i, 81)), Vector3(HALF_PI, 0.0, 0.0))
	wall_node.mount(logs.build(), 3.7, 0.0, 0.42)

	var table := ModelKit.new()
	for plank in 3:
		table.box(Vector3(3.5, 0.06, 0.29), Vector3(0.0, 0.79, -0.3 + 0.3 * float(plank)), HONEY.lerp(SILVER, 0.15 + 0.12 * float(plank % 2)))
	for x: float in [-1.35, 1.35]:
		for lean: float in [-1.0, 1.0]:
			table.box(Vector3(0.09, 0.84, 0.09), Vector3(x, 0.39, lean * 0.24), HONEY.darkened(0.3), Vector3(-lean * 0.28, 0.0, 0.0))
		table.box(Vector3(0.07, 0.07, 0.7), Vector3(x, 0.3, 0.0), HONEY.darkened(0.3))
	table.box(Vector3(2.7, 0.07, 0.07), Vector3(0.0, 0.3, 0.0), HONEY.darkened(0.3))
	# The bench, on the room's side.
	table.box(Vector3(3.1, 0.06, 0.3), Vector3(0.0, 0.47, 0.82), HONEY.lerp(SILVER, 0.3))
	for x: float in [-1.3, 1.3]:
		table.box(Vector3(0.07, 0.45, 0.26), Vector3(x, 0.225, 0.82), HONEY.darkened(0.3))
	# Laid for one: a plate, a spoon, a mug.
	table.cylinder(0.3, 0.26, 0.025, 10, Vector3(-0.55, 0.835, 0.18), CLOTH)
	table.cylinder(0.2, 0.18, 0.012, 10, Vector3(-0.55, 0.852, 0.18), CROCK.darkened(0.12))
	table.box(Vector3(0.03, 0.012, 0.2), Vector3(-0.32, 0.828, 0.18), Palette.METAL)
	table.cylinder(0.1, 0.09, 0.12, 8, Vector3(-0.82, 0.88, 0.02), Color("#8fa3ad"))
	# The bread crock, the loaf, the ham under its cloth, the jug and a jar lamp.
	table.cylinder(0.36, 0.32, 0.36, 10, Vector3(1.3, 1.0, -0.12), CROCK)
	table.cylinder(0.37, 0.37, 0.05, 10, Vector3(1.3, 0.95, -0.12), Color("#5a6f86"))
	table.cylinder(0.3, 0.38, 0.05, 10, Vector3(1.3, 1.2, -0.12), CROCK.darkened(0.15))
	table.cylinder(0.07, 0.07, 0.05, 6, Vector3(1.3, 1.25, -0.12), CROCK.darkened(0.3))
	table.blob(0.2, Vector3(0.78, 0.92, 0.12), Color("#b87a3d"), Vector3(1.4, 0.65, 0.9), 0.12, 5)
	table.box(Vector3(0.7, 0.012, 0.55), Vector3(0.05, 0.828, -0.05), CLOTH.darkened(0.06), Vector3(0.0, 0.25, 0.0))
	table.blob(0.25, Vector3(0.05, 0.97, -0.05), CLOTH, Vector3(1.35, 0.75, 1.0), 0.1, 8, 1, Vector3(0.0, 0.25, 0.0))
	table.cylinder(0.06, 0.09, 0.2, 6, Vector3(0.42, 0.93, -0.14), Palette.RAIDER_BONE, Vector3(0.0, 0.25, 1.3))
	table.cylinder(0.12, 0.2, 0.3, 8, Vector3(-1.3, 0.97, -0.1), Color("#8fa3ad"))
	table.box(Vector3(0.04, 0.16, 0.03), Vector3(-1.43, 1.0, -0.1), Color("#8fa3ad"))
	_jar_lamp(table, Vector3(-0.1, 0.82, 0.3))
	wall_node.mount(table.build(), 9.3, 0.0, 0.58)

	var shelf := ModelKit.new()
	shelf.box(Vector3(2.8, 0.05, 0.26), Vector3(0.0, 0.0, 0.13), HONEY.lerp(SILVER, 0.4))
	for x: float in [-1.2, 1.2]:
		shelf.box(Vector3(0.05, 0.26, 0.22), Vector3(x, -0.13, 0.11), SILVER_DARK, Vector3(0.5, 0.0, 0.0))
	var preserves: Array[Color] = [Color("#b5482c"), Color("#d99a2f"), Color("#6f8d3c"), Color("#8a2f3a"), Color("#e0c07a"), Color("#c26a2a"), Color("#56703a")]
	for i in 10:
		var tall := 0.2 + 0.1 * SimMath.hash2(i, 91)
		var x := -1.25 + 0.27 * float(i) + 0.03 * SimMath.hash2(i, 92)
		shelf.cylinder(0.15, 0.15, tall, 7, Vector3(x, 0.025 + tall * 0.5, 0.13), preserves[i % preserves.size()])
		shelf.cylinder(0.13, 0.13, 0.03, 7, Vector3(x, 0.04 + tall, 0.13), Palette.RAIDER_YELLOW.darkened(0.25))
	wall_node.mount(shelf.build(), 9.3, 1.85, 0.0)
	# A second jar lamp on a nail, and the broom.
	var hung := ModelKit.new()
	_jar_lamp(hung, Vector3(0.0, -0.32, 0.12))
	hung.box(Vector3(0.02, 0.14, 0.02), Vector3(0.0, -0.05, 0.12), IRON)
	hung.box(Vector3(0.03, 0.03, 0.14), Vector3(0.0, 0.0, 0.07), IRON)
	wall_node.mount(hung.build(), 7.05, 2.3, 0.0)
	var broom := ModelKit.new()
	broom.box(Vector3(0.035, 1.5, 0.035), Vector3(0.0, 0.85, 0.12), HONEY.darkened(0.15), Vector3(-0.1, 0.0, 0.05))
	broom.box(Vector3(0.3, 0.26, 0.07), Vector3(0.0, 0.13, 0.2), STRAW_DARK)
	wall_node.mount(broom.build(), 12.3, 0.0, 0.0)
	var sacks := ModelKit.new()
	for i in 3:
		sacks.blob(0.36, Vector3(0.36 * float(i) - 0.3, 0.28 + (0.3 if i == 1 else 0.0), 0.02 * float(i)), CLOTH.darkened(0.1 + 0.08 * float(i)), Vector3(0.85, 1.0 if i != 1 else 0.6, 0.7), 0.12, i + 41)
	wall_node.mount(sacks.build(), 13.1, 0.0, 0.4)


# A lamp made from a preserving jar, unlit: its foot is at `at`.
func _jar_lamp(kit: ModelKit, at: Vector3) -> void:
	kit.cylinder(0.13, 0.13, 0.2, 7, at + Vector3(0.0, 0.1, 0.0), Color("#a9c2b4"))
	kit.cylinder(0.14, 0.14, 0.03, 7, at + Vector3(0.0, 0.215, 0.0), IRON)
	kit.cylinder(0.03, 0.03, 0.09, 5, at + Vector3(0.0, 0.07, 0.0), CLOTH.darkened(0.3))


# East wall, either side of the doors: the branding irons with one hook empty,
# the skull over the doors and the coils of fence wire.
func _door_wall(wall_node: GarageWall) -> void:
	var irons := ModelKit.new()
	irons.box(Vector3(2.1, 0.1, 0.06), Vector3(0.0, 0.0, 0.03), SILVER_DARK)
	for i in 6:
		var x := -0.85 + 0.34 * float(i)
		irons.box(Vector3(0.03, 0.03, 0.1), Vector3(x, -0.02, 0.09), IRON)
		irons.box(Vector3(0.03, 0.07, 0.03), Vector3(x, 0.0, 0.14), IRON)
		if i == 3:
			continue # the Dray iron is not on its hook
		var reach := 0.85 + 0.12 * SimMath.hash2(i, 101)
		irons.box(Vector3(0.026, reach, 0.026), Vector3(x, -0.06 - reach * 0.5, 0.12), IRON)
		irons.box(Vector3(0.09, 0.09, 0.02), Vector3(x, -0.07, 0.12), IRON)
		var head := Vector3(x, -0.1 - reach, 0.12)
		match i:
			0:
				irons.box(Vector3(0.2, 0.03, 0.05), head, Palette.RUST)
				irons.box(Vector3(0.03, 0.16, 0.05), head + Vector3(0.0, -0.07, 0.0), Palette.RUST)
			1:
				irons.cylinder(0.2, 0.2, 0.05, 8, head + Vector3(0.0, -0.06, 0.0), Palette.RUST, Vector3(HALF_PI, 0.0, 0.0))
				irons.cylinder(0.13, 0.13, 0.06, 8, head + Vector3(0.0, -0.06, 0.0), SILVER_DARK.darkened(0.3), Vector3(HALF_PI, 0.0, 0.0))
			2:
				irons.box(Vector3(0.2, 0.03, 0.05), head + Vector3(0.0, -0.06, 0.0), Palette.RUST, Vector3(0.0, 0.0, 0.8))
				irons.box(Vector3(0.2, 0.03, 0.05), head + Vector3(0.0, -0.06, 0.0), Palette.RUST, Vector3(0.0, 0.0, -0.8))
			4:
				for bar: float in [-0.06, 0.0, 0.06]:
					irons.box(Vector3(0.03, 0.18, 0.05), head + Vector3(bar, -0.07, 0.0), Palette.RUST)
			5:
				irons.box(Vector3(0.2, 0.03, 0.05), head, Palette.RUST)
				irons.box(Vector3(0.2, 0.03, 0.05), head + Vector3(0.0, -0.14, 0.0), Palette.RUST)
				irons.box(Vector3(0.03, 0.16, 0.05), head + Vector3(-0.08, -0.07, 0.0), Palette.RUST)
	wall_node.mount(irons.build(), 1.6, 2.75, 0.0)

	# The skull: as wide as the car, horn tip to horn tip.
	var skull := ModelKit.new()
	var bone := Palette.RAIDER_BONE
	skull.blob(0.3, Vector3(0.0, 0.0, 0.22), bone, Vector3(1.05, 0.95, 0.7), 0.1, 3)
	skull.blob(0.22, Vector3(0.0, -0.36, 0.2), bone.darkened(0.06), Vector3(0.75, 1.2, 0.6), 0.1, 6)
	skull.box(Vector3(0.24, 0.14, 0.12), Vector3(0.0, -0.62, 0.2), bone.darkened(0.12))
	for side: float in [-1.0, 1.0]:
		skull.blob(0.085, Vector3(side * 0.17, -0.05, 0.4), Color("#2a211d"), Vector3(1.0, 0.8, 0.5), 0.05, 2)
		skull.box(Vector3(0.03, 0.09, 0.03), Vector3(side * 0.05, -0.62, 0.27), Color("#2a211d"))
		var at := Vector3(side * 0.24, 0.12, 0.2)
		var lift := 0.1
		for segment in 5:
			var size := 0.17 - 0.03 * float(segment)
			var step := Vector3(side * 0.24 * cos(lift), 0.24 * sin(lift), 0.0)
			skull.cylinder(size - 0.03, size, 0.26, 6, at + step * 0.5, bone.lightened(0.05 * float(segment)) if segment < 4 else Color("#4a3a30"), Vector3(0.0, 0.0, side * (lift - HALF_PI)))
			at += step
			lift += 0.3
	wall_node.mount(skull.build(), WIDTH * 0.5, 3.95, 0.06)

	var coils := ModelKit.new()
	var hangs: Array[Vector2] = [Vector2(-0.55, 0.3), Vector2(0.2, -0.05), Vector2(0.75, 0.42)]
	for i in hangs.size():
		var size := 0.62 - 0.07 * float(i)
		var at := Vector3(hangs[i].x, hangs[i].y, 0.1)
		coils.cylinder(size, size, 0.12 + 0.03 * float(i), 10, at, Palette.RUST.lerp(Palette.METAL, 0.35 * float(i)), Vector3(HALF_PI, 0.0, 0.0))
		coils.cylinder(size * 0.6, size * 0.6, 0.16 + 0.03 * float(i), 8, at, SILVER_DARK.darkened(0.45), Vector3(HALF_PI, 0.0, 0.0))
		coils.box(Vector3(0.04, 0.04, 0.26), at + Vector3(0.0, size * 0.42, 0.02), IRON)
	wall_node.mount(coils.build(), 9.5, 1.95, 0.0)
	# Two milk churns in the corner.
	for i in 2:
		var churn := ModelKit.new() \
			.cylinder(0.36, 0.4, 0.6, 9, Vector3(0.0, 0.3, 0.0), Palette.METAL.lightened(0.15)) \
			.cylinder(0.22, 0.36, 0.16, 9, Vector3(0.0, 0.68, 0.0), Palette.METAL.lightened(0.1)) \
			.cylinder(0.26, 0.26, 0.05, 9, Vector3(0.0, 0.78, 0.0), Palette.METAL.darkened(0.1)) \
			.build()
		wall_node.mount(churn, 10.35 - 0.5 * float(i), 0.0, 0.35 + 0.25 * float(i))


# South wall: two saddles nobody has used, the bales, the anvil, and the cattle
# crush in the corner that is used as a workbench.
func _tack_wall(wall_node: GarageWall) -> void:
	var rack := ModelKit.new()
	rack.box(Vector3(2.3, 0.1, 0.12), Vector3(0.0, 1.02, 0.0), SILVER_DARK.lightened(0.1))
	for x: float in [-1.0, 1.0]:
		for lean: float in [-1.0, 1.0]:
			rack.box(Vector3(0.07, 1.08, 0.07), Vector3(x, 0.5, lean * 0.2), SILVER_DARK, Vector3(-lean * 0.38, 0.0, 0.0))
	for i in 2:
		var x := -0.52 + 1.04 * float(i)
		var hide := LEATHER if i == 0 else LEATHER.darkened(0.25)
		rack.blob(0.3, Vector3(x, 1.2, 0.0), hide, Vector3(1.25, 0.42, 0.95), 0.08, i + 51)
		rack.blob(0.14, Vector3(x - 0.3, 1.34, 0.0), hide.lightened(0.1), Vector3(0.7, 1.0, 1.4), 0.08, i + 53)
		rack.cylinder(0.06, 0.09, 0.16, 6, Vector3(x + 0.33, 1.36, 0.0), hide.lightened(0.16))
		for side: float in [-1.0, 1.0]:
			rack.box(Vector3(0.5, 0.42, 0.03), Vector3(x, 0.98, side * 0.2), hide.darkened(0.15), Vector3(-side * 0.22, 0.0, 0.0))
			rack.box(Vector3(0.04, 0.5, 0.02), Vector3(x + 0.05, 0.62, side * 0.28), hide.darkened(0.3))
			rack.box(Vector3(0.13, 0.11, 0.04), Vector3(x + 0.05, 0.34, side * 0.28), Palette.METAL)
		rack.box(Vector3(0.62, 0.02, 0.6), Vector3(x, 1.09, 0.0), Color("#9b3a2c") if i == 0 else Color("#3f6a73"))
	wall_node.mount(rack.build(), 3.3, 0.0, 0.5)

	var bales := ModelKit.new()
	var stack: Array[Vector3] = [Vector3(-0.55, 0.0, 0.0), Vector3(0.55, 0.0, 0.05), Vector3(0.0, 0.45, 0.0), Vector3(-0.5, 0.0, 0.62), Vector3(1.75, 0.0, 0.1)]
	for i in stack.size():
		_bale(bales, stack[i], (SimMath.hash2(i, 111) - 0.5) * 0.2, i + 20)
	wall_node.mount(bales.build(), 6.6, 0.0, 0.34)

	var anvil := ModelKit.new()
	anvil.cylinder(0.56, 0.6, 0.52, 9, Vector3(0.0, 0.26, 0.0), HONEY.lerp(SILVER, 0.5))
	anvil.box(Vector3(0.34, 0.1, 0.24), Vector3(0.0, 0.57, 0.0), IRON)
	anvil.box(Vector3(0.18, 0.16, 0.14), Vector3(0.0, 0.7, 0.0), IRON)
	anvil.box(Vector3(0.48, 0.11, 0.2), Vector3(-0.04, 0.83, 0.0), IRON.lightened(0.12))
	anvil.cylinder(0.02, 0.16, 0.3, 6, Vector3(0.34, 0.83, 0.0), IRON.lightened(0.12), Vector3(0.0, 0.0, -HALF_PI))
	anvil.box(Vector3(0.04, 0.035, 0.34), Vector3(-0.08, 0.905, 0.02), HONEY.darkened(0.2), Vector3(0.0, 0.5, 0.0))
	anvil.box(Vector3(0.12, 0.07, 0.07), Vector3(-0.17, 0.915, 0.16), IRON, Vector3(0.0, 0.5, 0.0))
	put(anvil.build(), Vector3(3.9, 0.0, -1.6), 25.0)

	# The crush: a race of steel rails with a head gate, boarded over at bench
	# height and covered in her work.
	var crush := ModelKit.new()
	var steel := Color("#5f7178")
	for x: float in [-1.2, 1.2]:
		for z: float in [-0.45, 0.45]:
			crush.box(Vector3(0.09, 1.9, 0.09), Vector3(x, 0.95, z), steel.darkened(0.12))
		crush.box(Vector3(0.09, 0.09, 0.99), Vector3(x, 1.9, 0.0), steel.darkened(0.12))
	for z: float in [-0.45, 0.45]:
		for rail: float in [0.42, 0.9, 1.45]:
			crush.cylinder(0.06, 0.06, 2.4, 6, Vector3(0.0, rail, z), steel if rail < 1.0 else Palette.RUST.lerp(steel, 0.5), Vector3(0.0, 0.0, HALF_PI))
	for lean: float in [-1.0, 1.0]:
		crush.box(Vector3(0.07, 1.75, 0.07), Vector3(1.28, 0.95, lean * 0.2), Palette.RUST, Vector3(lean * 0.12, 0.0, 0.0))
	crush.box(Vector3(0.05, 1.1, 0.05), Vector3(1.3, 1.9, -0.52), steel, Vector3(0.0, 0.0, -0.5))
	crush.cylinder(0.09, 0.09, 0.16, 6, Vector3(1.57, 2.38, -0.52), Color("#9b3a2c"))
	for plank in 3:
		crush.box(Vector3(2.3, 0.05, 0.3), Vector3(0.0, 0.985, -0.3 + 0.3 * float(plank)), HONEY.lerp(SILVER, 0.3 + 0.15 * float(plank % 2)))
	crush.box(Vector3(0.3, 0.18, 0.2), Vector3(-0.85, 1.1, 0.25), Palette.METAL)
	crush.box(Vector3(0.1, 0.1, 0.34), Vector3(-0.85, 1.2, 0.29), IRON)
	crush.cylinder(0.34, 0.34, 0.09, 9, Vector3(0.1, 1.06, 0.1), Palette.ROPE_LIGHT)
	crush.cylinder(0.18, 0.18, 0.1, 7, Vector3(0.1, 1.07, 0.1), Palette.ROPE_DARK)
	crush.box(Vector3(0.5, 0.025, 0.035), Vector3(0.1, 1.03, -0.22), Palette.ROPE_LIGHT, Vector3(0.0, 0.3, 0.0))
	crush.box(Vector3(0.34, 0.03, 0.05), Vector3(0.75, 1.03, 0.2), Palette.METAL, Vector3(0.0, -0.4, 0.0))
	crush.cylinder(0.13, 0.13, 0.15, 7, Vector3(0.72, 1.09, -0.2), Palette.RUST_LIGHT)
	_jar_lamp(crush, Vector3(-0.3, 1.01, -0.25))
	crush.box(Vector3(0.7, 0.5, 0.6), Vector3(-0.5, 0.25, 0.0), SILVER.darkened(0.25))
	wall_node.mount(crush.build(), 12.35, 0.0, 0.62)
	# Spare irons and a coil of rope on the wall over it.
	var pegs := ModelKit.new()
	pegs.box(Vector3(1.6, 0.08, 0.05), Vector3(0.0, 0.0, 0.025), SILVER_DARK)
	pegs.cylinder(0.5, 0.5, 0.1, 9, Vector3(-0.45, -0.3, 0.09), Palette.ROPE_LIGHT, Vector3(HALF_PI, 0.0, 0.0))
	pegs.cylinder(0.3, 0.3, 0.12, 8, Vector3(-0.45, -0.3, 0.09), SILVER_DARK.darkened(0.4), Vector3(HALF_PI, 0.0, 0.0))
	pegs.box(Vector3(0.05, 0.8, 0.03), Vector3(0.25, -0.42, 0.06), Palette.METAL)
	pegs.box(Vector3(0.2, 0.34, 0.02), Vector3(0.6, -0.22, 0.05), Palette.RAIDER_BONE, Vector3(0.0, 0.0, 0.2))
	wall_node.mount(pegs.build(), 12.4, 2.6, 0.0)


# --- The land outside ---------------------------------------------------

# Through the doors: the path as two pale ruts, a fence that goes with it for
# a way and gives up, a windpump turning, and far out a herd.
func _grass_east(front: GarageWall) -> void:
	var door := DEPTH * 0.5
	var leaf := ModelKit.new()
	var leaf_height: float = FRONT_DOOR["height"]
	for i in 7:
		leaf.box(Vector3(0.31, leaf_height - 0.1, 0.04), Vector3(0.17 + 0.33 * float(i), leaf_height * 0.5, 0.0), SILVER.darkened(0.2 * SimMath.hash2(i, 121)))
	for rail: float in [0.4, 3.0]:
		leaf.box(Vector3(2.3, 0.16, 0.05), Vector3(1.15, rail, 0.045), SILVER_DARK)
	leaf.box(Vector3(3.4, 0.16, 0.05), Vector3(1.15, 1.7, 0.045), SILVER_DARK, Vector3(0.0, 0.0, 0.86))
	var leaf_mesh := leaf.build()
	# The leaves stand open where the camera can come round, so they go with the wall.
	front.adopt(put_outside(leaf_mesh, Vector3(2.36, 0.0, door + 0.12), -70.0))
	front.adopt(put_outside(leaf_mesh, Vector3(-2.36, 0.0, door + 0.12), 250.0))

	var path := ModelKit.new()
	path.box(Vector3(1.9, 0.02, 190.0), Vector3(0.0, -0.035, 95.0), Color("#9a8246"))
	for side: float in [-1.0, 1.0]:
		path.box(Vector3(0.85, 0.02, 190.0), Vector3(side * 1.3, -0.03, 95.0), RUT)
	put_outside(path.build(), Vector3(0.0, 0.0, door - 0.4))

	# The fence: straight for six posts, then leaning, then down in the grass.
	var fence := ModelKit.new()
	var post_grey := Color("#8d887d")
	var lean := 0.0
	for i in 11:
		var z := 4.0 + 4.6 * float(i)
		if i > 5:
			lean += 0.13 * float(i - 5)
		if i == 8:
			continue
		var down := lean > 1.0
		fence.box(Vector3(0.14, 1.35, 0.14), Vector3(sin(lean) * 0.6, 0.675 * cos(lean) if not down else 0.1, z), post_grey.darkened(0.15 * SimMath.hash2(i, 131)), Vector3(0.0, 0.0, -lean if not down else -HALF_PI))
		if i < 7:
			for wire: float in [0.45, 0.8, 1.15]:
				fence.box(Vector3(0.025, 0.025, 4.6), Vector3(sin(lean) * wire * 0.5, wire * cos(lean), z + 2.3), IRON.lightened(0.2))
	put_outside(fence.build(), Vector3(4.6, 0.0, door))

	_windpump(Vector3(17.0, 0.0, door + 70.0))
	# A mile cairn with its rag.
	var cairn := ModelKit.new()
	var granite := Color(0.62, 0.56, 0.5)
	cairn.blob(0.34, Vector3(0.0, 0.18, 0.0), granite, Vector3(1.2, 0.6, 1.0), 0.2, 3)
	cairn.blob(0.25, Vector3(0.03, 0.42, 0.0), granite.lightened(0.1), Vector3(1.1, 0.6, 1.0), 0.2, 5)
	cairn.blob(0.17, Vector3(-0.02, 0.6, 0.02), granite.darkened(0.1), Vector3(1.0, 0.7, 1.0), 0.2, 7)
	cairn.box(Vector3(0.03, 0.8, 0.03), Vector3(0.0, 1.0, 0.0), Palette.DEAD_WOOD)
	cairn.box(Vector3(0.36, 0.2, 0.015), Vector3(0.19, 1.26, 0.0), Color("#c2452f"), Vector3(0.0, 0.0, -0.15))
	put_outside(cairn.build(), Vector3(-3.4, 0.0, door + 16.0), 20.0)

	# The herd, a long way out: dark backs with a pale stripe.
	var herd := ModelKit.new()
	for i in 17:
		var at := Vector3((SimMath.hash2(i, 141) - 0.5) * 30.0, 0.0, (SimMath.hash2(i, 142) - 0.5) * 13.0)
		var yaw := (SimMath.hash2(i, 143) - 0.5) * 1.6 + HALF_PI
		var big := 1.25 if i % 8 == 0 else 1.0
		herd.blob(1.15 * big, at + Vector3(0.0, 1.3 * big, 0.0), HIDE, Vector3(0.75, 0.95, 1.6), 0.12, i + 61, 1, Vector3(0.0, yaw, 0.0))
		herd.blob(0.7 * big, at + Vector3(sin(yaw) * 0.9 * big, 1.9 * big, cos(yaw) * 0.9 * big), Color("#7a3b26"), Vector3(0.8, 0.8, 1.0), 0.15, i + 63)
		herd.blob(0.45 * big, at + Vector3(sin(yaw) * 2.0 * big, 1.15 * big, cos(yaw) * 2.0 * big), HIDE.darkened(0.2), Vector3(0.8, 0.9, 1.0), 0.1, i + 65)
		herd.box(Vector3(0.22 * big, 0.06, 2.2 * big), at + Vector3(-sin(yaw) * 0.3 * big, 2.38 * big, -cos(yaw) * 0.3 * big), Color("#e3d6b4"), Vector3(0.0, yaw, 0.0))
		for leg: float in [-0.9, 0.9]:
			herd.box(Vector3(0.9 * big, 1.0 * big, 0.28), at + Vector3(sin(yaw) * leg * big, 0.5 * big, cos(yaw) * leg * big), HIDE.darkened(0.25), Vector3(0.0, yaw, 0.0))
	put_outside(herd.build(), Vector3(9.0, 0.0, door + 84.0))

	scenery("shrub", Vector3(3.6, 0.0, door + 3.0), 0.0, 1.2)
	scenery("shrub", Vector3(-3.9, 0.0, door + 6.0), 80.0)
	scenery("shrub", Vector3(6.4, 0.0, door + 11.0), 40.0, 1.3)
	scenery("shrub", Vector3(-6.0, 0.0, door + 24.0), 10.0, 1.4)
	scenery("shrub", Vector3(3.4, 0.0, door + 31.0), 130.0)
	scenery("cactus", Vector3(-7.5, 0.0, door + 13.0), 30.0)
	scenery("cactus", Vector3(10.5, 0.0, door + 34.0), 200.0, 1.2)
	scenery("deadTree", Vector3(9.5, 0.0, door + 46.0), 60.0, 1.3)
	scenery("deadTree", Vector3(-30.0, 0.0, door + 96.0), 10.0, 1.5)
	scenery("rockB", Vector3(-26.0, 0.0, door + 70.0), 40.0, 1.8)
	scenery("spire", Vector3(-30.0, 0.0, door + 74.0), 10.0, 1.3)
	scenery("pebble", Vector3(2.9, 0.0, door + 8.0), 0.0)


# A windpump: a lattice tower with a fan that turns, and its tank.
func _windpump(at: Vector3) -> void:
	var kit := ModelKit.new()
	var steel := Color("#8f8c86")
	var tall := 9.0
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.12, tall + 0.1, 0.12), Vector3(x * 0.8, tall * 0.5, z * 0.8), steel, Vector3(-z * 0.135, 0.0, x * 0.135))
	for level in 4:
		var y := 1.2 + 2.0 * float(level)
		var half := 1.4 * (1.0 - y / tall) + 0.2 * (y / tall)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(half * 2.0, 0.07, 0.07), Vector3(0.0, y, side * half), steel.darkened(0.1))
			kit.box(Vector3(0.07, 0.07, half * 2.0), Vector3(side * half, y, 0.0), steel.darkened(0.1))
			kit.box(Vector3(half * 2.6, 0.05, 0.05), Vector3(0.0, y + 1.0, side * (half - 0.1)), steel.darkened(0.2), Vector3(0.0, 0.0, side * 0.75))
	kit.box(Vector3(0.9, 0.08, 0.9), Vector3(0.0, tall - 0.5, 0.0), steel.darkened(0.25))
	kit.box(Vector3(0.1, 0.1, 2.4), Vector3(0.0, tall + 0.05, -1.0), steel)
	kit.box(Vector3(0.04, 1.0, 1.2), Vector3(0.0, tall + 0.05, -2.3), Color("#b5482c"))
	kit.box(Vector3(0.06, tall - 1.0, 0.06), Vector3(0.0, tall * 0.5, 0.0), IRON)
	# The tank.
	kit.cylinder(5.0, 5.0, 1.4, 14, Vector3(-4.6, 0.7, -2.0), Palette.RUST.lerp(steel, 0.45))
	kit.cylinder(5.1, 5.1, 0.1, 14, Vector3(-4.6, 1.38, -2.0), steel.darkened(0.2))
	kit.cylinder(4.7, 4.7, 0.04, 14, Vector3(-4.6, 1.2, -2.0), Color("#4d6a70"))
	kit.cylinder(0.1, 0.1, 4.2, 6, Vector3(-2.2, 1.5, -1.0), steel, Vector3(0.0, 1.1, HALF_PI))
	# The lantern it carries for the night, unlit.
	kit.box(Vector3(0.16, 0.24, 0.16), Vector3(0.9, 2.9, 0.9), Color("#a9c2b4"))
	put_outside(kit.build(), at, 196.0, 0.88)

	var fan := ModelKit.new()
	fan.cylinder(0.4, 0.4, 0.2, 8, Vector3.ZERO, IRON, Vector3(HALF_PI, 0.0, 0.0))
	for i in 14:
		var around := float(i) / 14.0 * TAU
		fan.box(Vector3(0.36, 1.25, 0.03), Vector3(sin(around) * 0.95, cos(around) * 0.95, 0.0), steel.lightened(0.12 if i % 2 == 0 else 0.0), Vector3(0.0, 0.35, -around))
	fan.cylinder(3.2, 3.2, 0.04, 14, Vector3.ZERO, steel.darkened(0.3), Vector3(HALF_PI, 0.0, 0.0))
	_fan = put_outside(fan.build(), at + Vector3(0.0, (tall + 0.05) * 0.88, 0.0), 196.0, 0.88)
	_fan.translate_object_local(Vector3(0.0, 0.0, -0.45))


# Behind the car, through the back door: the last of the sand it came over.
func _sand_west() -> void:
	var door := -DEPTH * 0.5
	put_outside(GarageProps.road(120.0, 4.4, Palette.SAND_DARK.darkened(0.1)), Vector3(0.0, 0.0, door + 0.4), 180.0)
	var trough := ModelKit.new()
	trough.box(Vector3(2.4, 0.5, 0.7), Vector3(0.0, 0.4, 0.0), Palette.RUST.lerp(Palette.METAL, 0.5))
	trough.box(Vector3(2.2, 0.04, 0.5), Vector3(0.0, 0.6, 0.0), Color("#4d6a70"))
	for x: float in [-1.0, 1.0]:
		trough.box(Vector3(0.1, 0.3, 0.7), Vector3(x, 0.15, 0.0), IRON)
	put_outside(trough.build(), Vector3(4.6, 0.0, door - 4.0), 12.0)
	var rail := ModelKit.new()
	rail.cylinder(0.1, 0.1, 3.0, 6, Vector3(0.0, 1.05, 0.0), SILVER, Vector3(0.0, 0.0, HALF_PI))
	for x: float in [-1.3, 1.3]:
		rail.box(Vector3(0.14, 1.2, 0.14), Vector3(x, 0.6, 0.0), SILVER.darkened(0.15))
	put_outside(rail.build(), Vector3(-4.8, 0.0, door - 3.2), -8.0)
	scenery("cactus", Vector3(-7.5, 0.0, door - 12.0), 0.0, 1.0, "desert")
	scenery("cactus", Vector3(6.0, 0.0, door - 22.0), 70.0, 1.2, "desert")
	scenery("rockA", Vector3(-12.0, 0.0, door - 27.0), 30.0, 1.5, "desert")
	scenery("rockB", Vector3(11.0, 0.0, door - 40.0), 200.0, 1.4, "desert")
	scenery("deadTree", Vector3(-4.6, 0.0, door - 34.0), 20.0, 1.0, "desert")
	scenery("spire", Vector3(22.0, 0.0, door - 70.0), 0.0, 1.5, "desert")
