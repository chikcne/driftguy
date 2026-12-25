extends Garage

# Last Light: a hall in the ribcage of something colossal, half sunk in slag at
# the head of the Slag Road, kept by Glim, the Lamplighter.
# See design/biomes/hell.md, section 9.
#
# Twelve pairs of ribs are the rafters, closed with riveted sheet iron low down
# and stitched hide above. The car stands under the breastbone on a round plinth
# of truck leaf springs. About 120 hurricane lanterns hang from the ribs on
# chains, one for each driver who got here, a third of them gone out. On the
# car's left are the wick bench, the ladder on its rail and the pigeonholes; on
# its right the tallow forge, her chair and the spare glasses. Behind is the
# way in from the cold road, and its last pump, which is dead. Ahead the end of
# the hall stands open on the Slag Road going down a long slope, its lanterns
# shrinking to a point, and the red smudge of the Prime Mover's stack.
#
# The driver's own lamp hangs third chain from the door. It is dark as the car
# comes in, and is lit when Glim speaks. Every six seconds a Beat arrives from
# the east: the cracks outside flare and the lanterns swing in a wave.

const BONE := Color("#b9a27c")
const BONE_OLD := Color("#8a7350")
const BONE_DARK := Color("#4e3d2b")
const IRON := Color("#352c29")
const IRON_WORN := Color("#5b4a40")
const SPRING := Color("#454a50")
const RUSTED := Color("#6e3f27")
const HIDE := Color("#6b4a2f")
const HIDE_DARK := Color("#3e2a1d")
const THONG := Color("#c2a577")
const SLAG := Color("#33302f")
const WOOD := Color("#5d4029")
const TALLOW := Color("#e2cf97")
const WICK := Color("#dccba4")
const TIN := Color("#8d8472")
const GLASS := Color("#8f9a8c")
const SOOTED := Color("#2b2521")
const FLAME := Color(1.0, 0.5, 0.13)
const FLAME_CORE := Color(1.0, 0.8, 0.5)
const LAMPLIGHT := Color(1.0, 0.74, 0.44)
const EMBER := Color(1.0, 0.36, 0.1)
const ROAD_SLAG := Color(0.055, 0.045, 0.055)
const HALF_PI := PI * 0.5

const FRONT := 6.6
const BACK := -12.9
const RIBS := 12
const BAY := (FRONT - BACK) / float(RIBS - 1)
# One rib, from its foot in the slag up to the breastbone, across and up.
const RIB: Array[Vector2] = [
	Vector2(5.1, -0.4), Vector2(5.75, 1.2), Vector2(5.95, 2.7), Vector2(5.65, 4.3),
	Vector2(4.85, 5.8), Vector2(3.55, 7.1), Vector2(1.9, 8.05), Vector2(0.3, 8.5),
]
const RIB_STEPS := 12
const BANDS := 3 # each side dissolves in three lengths, foot, flank and crown
const SIDE_X := 5.15 # where furniture stands against the wall

const PLINTH_RADIUS := 2.6
const PLINTH_TOP := 0.34
const RAMP_FOOT := 4.15
const OWN_LAMP := Vector3(-2.75, 2.72, FRONT - 2.0 * BAY)
const LAMPS_PER_RIB: Array[int] = [4, 3, 4] # left, over the middle, right
const BEAT_SECONDS := 6.0
const BEAT_FLARE := 1.5
const SLOPE_FROM := FRONT + 1.0
const SLOPE_LONG := 140.0
const SLOPE_DROP := 4.6

var _bands := {-1: [], 1: []} # side -> its three GarageWalls, foot to crown
var _sides := {} # -1 (left) and 1 (right) -> GarageWall to mount furniture on
var _hanging: Array[Dictionary] = [] # "node", "wait" for the Beat, "phase"
var _own_lit: Node3D
var _own_dark: Node3D
var _own_light: OmniLight3D
var _own_tween: Tween
var _lit_lamps: Array[ArrayMesh] = []
var _dark_lamps: Array[ArrayMesh] = []
var _crack_glow := Vector3.ZERO
var _seconds := 0.0


func _build() -> void:
	camera_home = {"yaw_deg": 27.0, "tilt_deg": 5.0, "distance": 9.4}
	camera_limits = {"min_distance": 5.6, "max_distance": 10.0, "min_tilt_deg": 2.0, "max_tilt_deg": 52.0}

	outside("hell", {"sun_yaw_deg": 9.0, "sun_elevation_deg": 7.0})
	_light_the_basin()
	ambience(Color(0.105, 0.078, 0.09))

	_floor()
	for side: int in [-1, 1]:
		for band in BANDS:
			_bands[side].append(_flank(side, band))
	_sides[-1] = open_side(Vector2(-SIDE_X, BACK), Vector2(-SIDE_X, FRONT), 3.4)
	_sides[1] = open_side(Vector2(SIDE_X, FRONT), Vector2(SIDE_X, BACK), 3.4)
	_breastbone()
	_west_end()
	_east_end()
	_plinth()
	park_at(Vector3(0.0, PLINTH_TOP, 0.0))
	camera_centre.y = PLINTH_TOP + 1.05
	car_entry = Vector3(0.0, 0.0, BACK - 7.0)
	car_exit = Vector3(0.0, 0.0, FRONT + 14.0)

	for shape in 4:
		_lit_lamps.append(_lantern(shape, true))
		_dark_lamps.append(_lantern(shape, false))
	_hang_the_lanterns()
	_hang_own_lamp()
	_door_lamp()

	_wick_bench()
	_ladder()
	_pigeonholes(_sides[-1], -8.4, 1)
	_forge()
	_her_corner()
	_pigeonholes(_sides[1], -7.6, 2)
	_stores()

	_slag_road()
	_cold_road()

	# The cluster over the car, then what the rest of the lanterns make together.
	_spot(Vector3(0.7, 6.4, 1.4), Vector3(0.0, 0.0, -0.1), LAMPLIGHT, {"shadow": true}, 5.4, 13.0, 47.0)
	lamp(Vector3(-3.3, 2.9, -1.6), LAMPLIGHT, 2.0, 8.0)
	lamp(Vector3(3.5, 2.9, -1.0), LAMPLIGHT, 1.6, 8.0)
	lamp(Vector3(-0.6, 3.2, -7.2), LAMPLIGHT, 2.6, 8.5)
	lamp(Vector3(0.4, 3.0, -11.4), LAMPLIGHT, 1.8, 6.5)
	flicker(lamp(Vector3(4.0, 1.7, -3.4), EMBER, 1.7, 4.5))
	_own_light = lamp(OWN_LAMP + Vector3(0.25, -0.1, 0.1), LAMPLIGHT, 1.9, 6.5)

	GarageAir.dust(self, Vector3(0.0, 2.6, -1.5), Vector3(10.0, 4.5, 15.0), 60, {"color": Color(1.0, 0.7, 0.35), "size": 0.012, "drift": 0.1})
	_light_own_lamp(true, false)


func _process(delta: float) -> void:
	super(delta)
	_seconds += delta
	if ground == null:
		return
	var since := fmod(_seconds, BEAT_SECONDS)
	ground.set_shader_parameter("crack_glow", _crack_glow * (1.0 + BEAT_FLARE * exp(-since / 0.45)))
	for hung in _hanging:
		var felt: float = since - float(hung["wait"])
		var phase: float = hung["phase"]
		var sway := 0.004 * sin(_seconds * 0.9 + phase)
		if felt > 0.0:
			sway += 0.02 * exp(-felt / 1.3) * sin(felt * 5.2)
		var node: Node3D = hung["node"]
		node.rotation.x = sway
		node.rotation.z = 0.4 * sway * sin(phase * 3.0)


# The ramps are in two flights, so the car tips as each axle reaches them.
func car_moved(car: Node3D, at: Vector3) -> void:
	var front := _ground_at(at.z + CarBody.AXLE_FRONT)
	var rear := _ground_at(at.z - CarBody.AXLE_REAR)
	car.position.y = lerpf(rear, front, CarBody.AXLE_REAR / CarBody.WHEELBASE)
	car.rotation.x = atan2(front - rear, CarBody.WHEELBASE)


func stage_changed(stage: String) -> void:
	if _own_light == null:
		return
	if stage == "arriving":
		_light_own_lamp(false, false)
	elif stage == "talking" and not _own_lit.visible:
		_light_own_lamp(true, true)
	elif stage != "talking":
		_light_own_lamp(true, false)


func _light_own_lamp(lit: bool, slowly: bool) -> void:
	if _own_tween != null:
		_own_tween.kill()
	_own_lit.visible = lit
	_own_dark.visible = not lit
	_own_light.light_energy = 1.9 if lit else 0.0
	if slowly:
		_own_light.light_energy = 0.0
		_own_tween = create_tween()
		_own_tween.tween_property(_own_light, "light_energy", 2.6, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_own_tween.tween_property(_own_light, "light_energy", 1.9, 0.9).set_trans(Tween.TRANS_SINE)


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


static func _rib_z(index: int) -> float:
	return BACK + BAY * float(index)


# A point of the rib's curve, `share` of the way from its foot to the breastbone.
static func _rib_at(share: float) -> Vector2:
	var along := clampf(share, 0.0, 1.0) * float(RIB.size() - 1)
	var i := mini(int(along), RIB.size() - 2)
	return RIB[i].cubic_interpolate(RIB[i + 1], RIB[maxi(i - 1, 0)], RIB[mini(i + 2, RIB.size() - 1)], along - float(i))


# The way out of the hall, square to the rib, at that point.
static func _rib_out(share: float) -> Vector2:
	var way := (_rib_at(share + 0.03) - _rib_at(share - 0.03)).normalized()
	return Vector2(way.y, -way.x)


# How high the rib is over a spot `across` metres from the middle.
static func _vault(across: float) -> float:
	var high := 8.4
	for step in 25:
		var at := _rib_at(1.0 - 0.7 * float(step) / 24.0)
		if at.x >= absf(across):
			return at.y
		high = at.y
	return high


# How far from the middle the rib is at a height.
static func _half_width(up: float) -> float:
	for step in 41:
		var at := _rib_at(float(step) / 40.0)
		if at.y >= up:
			return at.x
	return 0.3


static func _ground_at(z: float) -> float:
	var out := absf(z)
	if out > PLINTH_RADIUS:
		return maxf(PLINTH_TOP * clampf((RAMP_FOOT - out) / (RAMP_FOOT - PLINTH_RADIUS), 0.0, 1.0), 0.0) + (_slope(0.0, z) if z > 0.0 else 0.0)
	return PLINTH_TOP


# The land outside: level round the hall, then the long slope east.
static func _slope(x: float, z: float) -> float:
	var down := clampf((z - SLOPE_FROM) / SLOPE_LONG, 0.0, 1.0)
	var fall := -SLOPE_DROP * down * down * (3.0 - 2.0 * down)
	var beside := clampf((absf(x - _road_x(z)) - 9.0) / 30.0, 0.0, 1.0)
	return fall + beside * clampf((z - SLOPE_FROM) / 30.0, 0.0, 1.0) * (2.2 * sin(x * 0.061 + z * 0.037) + 1.4 * sin(z * 0.083 - x * 0.021))


static func _road_x(z: float) -> float:
	var out := maxf(z - SLOPE_FROM, 0.0)
	return 7.0 * sin(out * 0.021) * clampf(out / 40.0, 0.0, 1.0)


# --- The hall ---------------------------------------------------------------

# One length of one side: that stretch of all twelve ribs, and what closes the
# bays between them: iron at the foot, hide above.
func _flank(side: int, band: int) -> GarageWall:
	var kit := ModelKit.new()
	var steps := RIB_STEPS / BANDS
	var first := band * steps
	for rib in RIBS:
		var points: Array[Vector3] = []
		var sizes: Array[Vector2] = []
		var tones: Array[Color] = []
		for i in steps + 1:
			var share := float(first + i) / float(RIB_STEPS)
			var at := _rib_at(share)
			points.append(Vector3(float(side) * at.x, at.y, _rib_z(rib)))
			var swell := 1.0 + 0.35 * absf(share - 0.45) * 2.0 * (1.0 if share < 0.45 else 0.3) + 0.07 * sin(share * 19.0 + float(rib) * 2.0)
			sizes.append(Vector2(0.27, 0.19) * swell)
			# Smoked where the lamps hang, dark with slag at the foot.
			var tone := BONE.lerp(BONE_OLD, 0.7 * SimMath.hash2(rib * 31 + first + i, side + 5))
			tones.append(tone.lerp(BONE_DARK, clampf(1.0 - at.y / 1.3, 0.0, 0.85)).darkened(0.3 * maxf(share - 0.5, 0.0)))
		kit.tube(points, sizes, Vector3(0.0, 0.0, 1.0), tones, 9)
	for bay in RIBS - 1:
		if band == 0:
			_iron(kit, side, bay, first, steps)
		else:
			_hide(kit, side, bay, first, steps, band)
	var low := _rib_at(float(first) / float(RIB_STEPS))
	var high := _rib_at(float(first + steps) / float(RIB_STEPS))
	var way := (high - low).normalized()
	var middle := _rib_at((float(first) + float(steps) * 0.5) / float(RIB_STEPS))
	return piece(kit.build(), Vector3(float(side) * middle.x, middle.y, 0.0), Vector3(-float(side) * way.y, way.x, 0.0))


func _iron(kit: ModelKit, side: int, bay: int, first: int, steps: int) -> void:
	var from := _rib_z(bay)
	for i in steps:
		var pick := bay * 47 + i * 7 + (side + 1) * 500
		var low := float(first + i) / float(RIB_STEPS) - 0.004
		var high := float(first + i + 1) / float(RIB_STEPS) + 0.012
		var tone := _varied(IRON.lerp(RUSTED, 0.75 * pow(SimMath.hash2(pick, 3), 2.0)), pick, 0.2)
		if SimMath.hash2(pick, 8) < 0.12:
			tone = _varied(Color("#4a5a4c"), pick, 0.2) # a panel off something that was painted
		var lap := 0.13 + 0.035 * float(i % 2)
		var corners: Array[Vector3] = []
		for corner: Vector2 in [Vector2(low, 0.0), Vector2(low, BAY), Vector2(high, BAY), Vector2(high, 0.0)]:
			corners.append(_on_flank(side, corner.x, from + corner.y, lap))
		kit.slab(corners, _outward(side, (low + high) * 0.5) * 0.05, tone)
		for rivet in 6:
			for edge: float in [low + 0.012, high - 0.012]:
				var spot := _on_flank(side, edge, from + 0.3 + (BAY - 0.6) * float(rivet) / 5.0, lap - 0.012)
				kit.box(Vector3.ONE * 0.05, spot, IRON_WORN.lightened(0.1))


func _hide(kit: ModelKit, side: int, bay: int, first: int, steps: int, band: int) -> void:
	var from := _rib_z(bay)
	var columns := 4
	# A bay is patched from two skins that meet in a crooked seam.
	var seam := 1 + int(SimMath.hash2(bay * 13 + band, side + 9) * 3.0)
	for i in steps:
		var low := float(first + i) / float(RIB_STEPS)
		var high := float(first + i + 1) / float(RIB_STEPS)
		for column in columns:
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(low, 0.0), Vector2(low, 1.0), Vector2(high, 1.0), Vector2(high, 0.0)]:
				var over := (float(column) + corner.y) / float(columns)
				var sag := 0.2 * sin(over * PI) * (0.7 + 0.6 * SimMath.hash2(bay * 5 + band, side + 3))
				corners.append(_on_flank(side, corner.x, from + BAY * over, 0.14 - sag))
			var skin := bay * 61 + band * 7 + (side + 1) * 300 + (1 if column >= seam else 0)
			var tone := _varied(HIDE.lerp(HIDE_DARK, SimMath.hash2(skin, 4)), skin, 0.12)
			kit.slab(corners, _outward(side, low) * 0.03, _varied(tone, skin * 3 + i * 5 + column, 0.05))
		var over := float(seam) / float(columns)
		var sag := 0.2 * sin(over * PI) * (0.7 + 0.6 * SimMath.hash2(bay * 5 + band, side + 3))
		for stitch in 4:
			var share := lerpf(low, high, (float(stitch) + 0.5) / 4.0)
			var at := _on_flank(side, share, from + BAY * over, 0.11 - sag)
			_rod(kit, at + Vector3(0.0, 0.03, -0.09), at + Vector3(0.0, -0.03, 0.09), 0.022, THONG)
		# Laced to the ribs at either edge.
		for edge: float in [0.3, BAY - 0.3]:
			var at := _on_flank(side, (low + high) * 0.5, from + edge, 0.02)
			_rod(kit, at + Vector3(0.0, 0.05, -0.1), at + Vector3(0.0, -0.05, 0.1), 0.028, THONG.darkened(0.25))


static func _on_flank(side: int, share: float, z: float, out: float) -> Vector3:
	var at := _rib_at(share) + _rib_out(share) * out
	return Vector3(float(side) * at.x, at.y, z)


static func _outward(side: int, share: float) -> Vector3:
	var out := _rib_out(share)
	return Vector3(float(side) * out.x, out.y, 0.0)


# The breastbone, where the ribs meet: a keel of plates down the hall.
func _breastbone() -> void:
	var kit := ModelKit.new()
	for i in RIBS * 2 - 1:
		var z := BACK + BAY * 0.5 * float(i)
		kit.blob(0.55, Vector3(0.0, 8.62, z), _varied(BONE_OLD, i, 0.14).darkened(0.2), Vector3(1.3, 0.55, 1.0), 0.16, i, 1)
	piece(kit.build(), Vector3(0.0, 7.9, 0.0), Vector3.DOWN)


# Flagstones of slag, broken and laid by hand, swept but never flat.
func _floor() -> void:
	var kit := ModelKit.new()
	var z := BACK - 4.0
	var row := 0
	while z < FRONT + 2.6:
		var deep := 0.75 + 0.5 * SimMath.hash2(row, 2)
		var x := -9.5 - SimMath.hash2(row, 4)
		var column := 0
		while x < 9.5:
			var wide := 0.7 + 0.95 * SimMath.hash2(row * 37 + column, 3)
			var pick := row * 53 + column
			var tone := _varied(SLAG, pick, 0.22)
			if SimMath.hash2(pick, 6) < 0.16:
				tone = tone.lerp(Color("#4c5058"), 0.55) # the glassy ones
			elif SimMath.hash2(pick, 7) < 0.1:
				tone = tone.lerp(RUSTED, 0.4)
			kit.box(Vector3(wide - 0.045, 0.3, deep - 0.045), Vector3(x + wide * 0.5, -0.15 - 0.022 * SimMath.hash2(pick, 5), z + deep * 0.5), tone, Vector3(0.0, 0.03 * (SimMath.hash2(pick, 9) - 0.5), 0.0))
			x += wide
			column += 1
		z += deep
		row += 1
	kit.box(Vector3(19.5, 0.1, FRONT - BACK + 6.8), Vector3(0.0, -0.085, (FRONT + BACK) * 0.5 - 0.7), Color("#1c1415"))
	var node := put(kit.build(), Vector3.ZERO)
	node.set("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


# The plinth: truck leaf springs, laid in packs round a drum and fanned over
# the top, with two flights of them for ramps.
func _plinth() -> void:
	var kit := ModelKit.new()
	kit.cylinder(PLINTH_RADIUS * 2.0 - 0.3, PLINTH_RADIUS * 2.0 - 0.3, PLINTH_TOP - 0.05, 32, Vector3(0.0, (PLINTH_TOP - 0.05) * 0.5, 0.0), IRON.darkened(0.3))
	var packs := 26
	for pack in packs:
		var around := TAU * (float(pack) + 0.5) / float(packs)
		for leaf in 5:
			var pick := pack * 7 + leaf
			var long := TAU * PLINTH_RADIUS / float(packs) * (1.12 - 0.13 * float(leaf))
			var out := PLINTH_RADIUS - 0.09 + 0.03 * SimMath.hash2(pick, 2)
			var tone := _varied(SPRING.lerp(RUSTED, 0.6 * SimMath.hash2(pick, 3)), pick, 0.2)
			kit.box(Vector3(long, 0.048, 0.22), Vector3(sin(around) * out, PLINTH_TOP - 0.05 - 0.062 * float(leaf), cos(around) * out), tone, Vector3(0.0, around, 0.0))
		kit.box(Vector3(0.1, PLINTH_TOP - 0.04, 0.26), Vector3(sin(around) * (PLINTH_RADIUS - 0.08), PLINTH_TOP * 0.5 - 0.02, cos(around) * (PLINTH_RADIUS - 0.08)), IRON_WORN.lightened(0.08), Vector3(0.0, around, 0.0))
	# The deck: leaves side by side, each slightly bowed, so it is ribbed too.
	var rows := 30
	for i in rows:
		var z := -PLINTH_RADIUS + 0.12 + (2.0 * PLINTH_RADIUS - 0.24) * (float(i) + 0.5) / float(rows)
		var half := sqrt(maxf(PLINTH_RADIUS * PLINTH_RADIUS - z * z, 0.0)) - 0.12
		var pick := i * 11
		var tone := _varied(SPRING.lerp(RUSTED, 0.3 * SimMath.hash2(pick, 4)), pick, 0.2)
		kit.box(Vector3(half * 2.0, 0.05, 0.155), Vector3(0.0, PLINTH_TOP - 0.027 - 0.008 * float(i % 2), z), tone)
	for side: float in [-1.0, 1.0]:
		for slat in 9:
			var x := -1.2 + 0.3 * float(slat)
			var tone := _varied(SPRING.lerp(RUSTED, 0.45 * SimMath.hash2(slat, 5)), slat * 3 + int(side), 0.2)
			_rod(kit, Vector3(x, 0.0, side * RAMP_FOOT), Vector3(x, PLINTH_TOP - 0.05, side * (PLINTH_RADIUS - 0.35)), 0.075, tone)
			_rod(kit, Vector3(x + 0.15, -0.02, side * RAMP_FOOT), Vector3(x + 0.15, PLINTH_TOP - 0.08, side * (PLINTH_RADIUS - 0.35)), 0.075, tone.darkened(0.25))
		kit.box(Vector3(2.75, 0.06, 0.12), Vector3(0.0, 0.1, side * (RAMP_FOOT - 0.45)), IRON_WORN.lightened(0.05))
	put(kit.build(), Vector3.ZERO)


# The far end, closed with iron and hide, and the doorway from the cold road.
func _west_end() -> void:
	var kit := ModelKit.new()
	var middle := 6.4
	var row_high := 0.72
	var rows := int(ceil(8.5 / row_high))
	for row in rows:
		var low := row_high * float(row)
		var high := low + row_high
		var reach := minf(_half_width(low + 0.05), _half_width(high)) + 0.15
		var columns := 10
		for column in columns:
			var from := -reach + 2.0 * reach * float(column) / float(columns)
			var to := -reach + 2.0 * reach * float(column + 1) / float(columns)
			if low < 3.4 and absf((from + to) * 0.5) < 2.3:
				continue
			var pick := row * 31 + column
			var iron := row < 5
			var tone := _varied(IRON.lerp(RUSTED, 0.7 * pow(SimMath.hash2(pick, 3), 2.0)), pick, 0.2) if iron else _varied(HIDE.lerp(HIDE_DARK, SimMath.hash2(row / 2 * 9 + column / 2, 4)), pick, 0.07)
			var lap := 0.03 * float((row + column) % 2)
			kit.box(Vector3(to - from + 0.03, row_high + 0.03, 0.06), Vector3(middle + (from + to) * 0.5, (low + high) * 0.5, 0.05 + lap), tone)
			for stud in 4:
				if iron:
					kit.box(Vector3.ONE * 0.05, Vector3(middle + lerpf(from, to, (float(stud) + 0.5) / 4.0), high - 0.07, lap), IRON_WORN.lightened(0.1))
				elif column % 2 == 1:
					kit.box(Vector3(0.18, 0.022, 0.022), Vector3(middle + from, low + 0.1 + 0.17 * float(stud), lap), THONG.darkened(0.1), Vector3(0.0, 0.0, 0.2))
	# The doorway: two leg bones and a third across them.
	for side: float in [-1.0, 1.0]:
		kit.tube([Vector3(middle + side * 2.45, -0.1, -0.1), Vector3(middle + side * 2.36, 0.5, -0.1), Vector3(middle + side * 2.38, 1.9, -0.1), Vector3(middle + side * 2.4, 3.1, -0.1), Vector3(middle + side * 2.46, 3.7, -0.1)], [Vector2(0.33, 0.3), Vector2(0.2, 0.2), Vector2(0.17, 0.17), Vector2(0.21, 0.2), Vector2(0.32, 0.28)], Vector3.RIGHT, BONE_OLD, 9)
	kit.tube([Vector3(middle - 3.0, 3.62, -0.16), Vector3(middle - 2.2, 3.7, -0.16), Vector3(middle, 3.76, -0.16), Vector3(middle + 2.2, 3.7, -0.16), Vector3(middle + 3.0, 3.62, -0.16)], [Vector2(0.3, 0.3), Vector2(0.2, 0.2), Vector2(0.17, 0.17), Vector2(0.2, 0.2), Vector2(0.3, 0.3)], Vector3.UP, BONE, 9)
	# Hides drawn back to either side of it.
	for side: float in [-1.0, 1.0]:
		for fold in 5:
			var x := middle + side * (2.12 - 0.17 * float(fold))
			var tone := _varied(HIDE, fold + 20, 0.22)
			kit.slab([Vector3(x - 0.1, 3.5, 0.1), Vector3(x + 0.1, 3.5, 0.02), Vector3(x + 0.1 + side * 0.09 * float(fold), 0.12, 0.02), Vector3(x - 0.1 + side * 0.09 * float(fold), 0.12, 0.1)], Vector3(0.0, 0.0, 0.05), tone)
	walls["back"] = wall_from(kit.build(), Vector2(6.4, BACK - 0.1), Vector2(-6.4, BACK - 0.1), 8.6)


# The end that stands open on the road: a hide drawn back on either hand.
func _east_end() -> void:
	walls["front"] = open_side(Vector2(-6.0, FRONT + 0.1), Vector2(6.0, FRONT + 0.1), 5.0)
	for side: float in [-1.0, 1.0]:
		var kit := ModelKit.new()
		for fold in 9:
			var share := float(fold) / 8.0
			var top := 4.9 + 0.35 * sin(share * PI)
			var x := side * lerpf(5.75, 4.05, share)
			var foot := side * lerpf(5.6, 4.9, share)
			var tone := _varied(HIDE.lerp(HIDE_DARK, 0.4), fold * 3 + int(side), 0.2)
			var back := 0.13 * float(fold % 2)
			var waist := (x + foot * 1.6) / 2.6
			kit.slab([Vector3(x - 0.13, top, back), Vector3(x + 0.13, top, 0.13 - back), Vector3(waist + 0.09, 1.9, 0.13 - back), Vector3(waist - 0.09, 1.9, back)], Vector3(0.0, 0.0, 0.04), tone)
			kit.slab([Vector3(waist - 0.09, 1.9, back), Vector3(waist + 0.09, 1.9, 0.13 - back), Vector3(foot + 0.12, 0.05, 0.13 - back), Vector3(foot - 0.12, 0.05, back)], Vector3(0.0, 0.0, 0.04), tone.darkened(0.08))
		_rod(kit, Vector3(side * 5.75, 1.95, -0.06), Vector3(side * 4.6, 1.85, -0.06), 0.07, THONG)
		kit.tube([Vector3(side * 6.0, 4.9, 0.05), Vector3(side * 5.0, 5.2, 0.05), Vector3(side * 3.8, 5.05, 0.05)], [Vector2(0.1, 0.1), Vector2(0.07, 0.07), Vector2(0.1, 0.1)], Vector3.UP, BONE_OLD, 7)
		walls["front"].adopt(put(kit.build(), Vector3(0.0, 0.0, FRONT + 0.05)))


# --- The lanterns ----------------------------------------------------------------

# A hurricane lantern hung from its origin, about half a metre from bail to
# base, with its punched tin tag. Four shapes, lit or gone out.
func _lantern(shape: int, lit: bool) -> ArrayMesh:
	var kit := ModelKit.new()
	var metal: Color = [IRON_WORN, Color("#6d5a34"), Color("#47504a"), Color("#6b3a26")][shape]
	var fat: float = [1.0, 0.8, 1.15, 0.92][shape]
	var tall: float = [0.2, 0.27, 0.17, 0.23][shape]
	var base := -0.34 - tall
	kit.cylinder(0.17 * fat, 0.23 * fat, 0.07, 8, Vector3(0.0, base - 0.03, 0.0), metal)
	kit.cylinder(0.25 * fat, 0.25 * fat, 0.035, 8, Vector3(0.0, base - 0.08, 0.0), metal.darkened(0.2))
	var glass := Garage.glow(FLAME, 0.62) if lit else SOOTED.lerp(GLASS, 0.18)
	# Brightest round its waist, where the flame stands.
	kit.cylinder(0.205 * fat, 0.14 * fat, tall * 0.34, 8, Vector3(0.0, base + tall * 0.17, 0.0), glass)
	kit.cylinder(0.215 * fat, 0.205 * fat, tall * 0.3, 8, Vector3(0.0, base + tall * 0.49, 0.0), Garage.glow(FLAME_CORE, 0.85) if lit else glass)
	kit.cylinder(0.12 * fat, 0.215 * fat, tall * 0.36, 8, Vector3(0.0, base + tall * 0.82, 0.0), glass if lit else glass.darkened(0.3))
	kit.cylinder(0.1 * fat, 0.21 * fat, 0.06, 8, Vector3(0.0, -0.31, 0.0), metal)
	kit.cylinder(0.12 * fat, 0.1 * fat, 0.05, 8, Vector3(0.0, -0.26, 0.0), metal.lightened(0.08))
	for side: float in [-1.0, 1.0]:
		_rod(kit, Vector3(side * 0.12 * fat, base - 0.02, 0.0), Vector3(side * 0.155 * fat, base + tall * 0.5, 0.0), 0.022, metal.lightened(0.06))
		_rod(kit, Vector3(side * 0.155 * fat, base + tall * 0.5, 0.0), Vector3(side * 0.08 * fat, -0.27, 0.0), 0.022, metal.lightened(0.06))
		_rod(kit, Vector3(side * 0.12 * fat, -0.28, 0.0), Vector3(0.0, 0.0, 0.0), 0.014, metal.lightened(0.15))
	# The tag, turned a little, with its own pattern of holes.
	var tag := Vector3(0.06, base - 0.22, 0.03)
	kit.box(Vector3(0.008, 0.09, 0.008), tag + Vector3(0.0, 0.1, 0.0), TIN)
	kit.box(Vector3(0.1, 0.13, 0.008), tag, TIN.lightened(0.15), Vector3(0.0, 0.5, 0.05))
	for hole in 3 + shape:
		kit.box(Vector3(0.018, 0.018, 0.012), tag + Vector3((SimMath.hash2(shape * 9 + hole, 71) - 0.5) * 0.06, (SimMath.hash2(shape * 9 + hole, 72) - 0.5) * 0.09, 0.0), Color("#1b1612"), Vector3(0.0, 0.5, 0.0))
	return kit.build()


func _chain(kit: ModelKit, from: Vector3, length: float) -> void:
	kit.box(Vector3(0.014, length, 0.014), from - Vector3(0.0, length * 0.5, 0.0), IRON_WORN.darkened(0.2))
	for link in int(length / 0.22):
		var wide := link % 2 == 0
		kit.box(Vector3(0.05 if wide else 0.02, 0.13, 0.02 if wide else 0.05), from - Vector3(0.0, 0.11 + 0.22 * float(link), 0.0), IRON_WORN)


# Hung in clumps, one to a rib on each hand and one over the middle, so that a
# clump swings together and goes together when it would hide the car.
func _hang_the_lanterns() -> void:
	for rib in RIBS:
		for column in 3:
			var hand := column - 1 # -1 left, 0 middle, 1 right
			var count: int = LAMPS_PER_RIB[column]
			var over_car := hand == 0 and absf(_rib_z(rib)) < 2.8
			if over_car:
				count += 3
			var middle := Vector3(4.2 * float(hand), 0.0, _rib_z(rib))
			var spots: Array[Vector3] = []
			var lowest := 9.0
			for i in count:
				var pick := rib * 101 + column * 29 + i * 7
				var x := (float(i) + 0.15 + 0.7 * SimMath.hash2(pick, 11)) / float(count) # each its own slot, so none touch
				var at := Vector3((x - 0.5) * 4.6 if hand == 0 else float(hand) * (2.9 + 2.5 * x), 0.0, middle.z + 0.5 * (SimMath.hash2(pick, 12) - 0.5))
				var floor_of := 3.55 if hand == 0 else (2.75 if absf(at.x) < 4.3 else 2.45)
				if over_car:
					floor_of = 3.7
				at.y = minf(floor_of + 2.7 * pow(SimMath.hash2(pick, 13), 1.4), _vault(at.x) - 0.5)
				if at.distance_to(OWN_LAMP) < 0.9:
					continue
				spots.append(at)
				lowest = minf(lowest, at.y - 0.75)
			var kit := ModelKit.new()
			for i in spots.size():
				var at := spots[i]
				var pick := rib * 101 + column * 29 + i * 7
				var top := _vault(at.x) - 0.15
				var hook := Vector3(at.x - middle.x, 0.0, at.z - middle.z)
				_chain(kit, hook + Vector3(0.0, top - 7.0, 0.0), top - at.y)
				# Fewer burn toward the way in, where the oldest hang.
				var out := SimMath.hash2(pick, 14) < 0.44 - 0.02 * float(rib) - (0.15 if over_car else 0.0)
				var shapes := _dark_lamps if out else _lit_lamps
				kit.add(shapes[int(SimMath.hash2(pick, 15) * 3.99)], hook + Vector3(0.0, at.y - 7.0, 0.0), Vector3(0.0, TAU * SimMath.hash2(pick, 16), 0.0), 1.18)
			var clump := put(kit.build(), Vector3(middle.x, 7.0, middle.z))
			var reach := 2.1 if hand == 0 else 1.0
			clump.set("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var clear := in_the_way(Vector2(middle.x - reach, middle.z), Vector2(middle.x + reach, middle.z), 1.25, 9.0)
			clear.foot = lowest
			if hand != 0:
				clear.goes_with = _bands[hand][0]
			clear.adopt(clump)
			_hanging.append({"node": clump, "wait": 0.12 + (FRONT - middle.z) * 0.045, "phase": float(rib) * 1.7 + float(column) * 2.3})


# The driver's own: third chain from the door, the glass with the chip.
func _hang_own_lamp() -> void:
	var holder := Node3D.new()
	var kit := ModelKit.new()
	var top := _vault(OWN_LAMP.x) - 0.15
	_chain(kit, Vector3(0.0, top - 7.0, 0.0), top - OWN_LAMP.y)
	holder.add_child(as_node(kit.build(), interior))
	for lit: bool in [true, false]:
		var shape := ModelKit.new()
		shape.add(_lit_lamps[0] if lit else _dark_lamps[0], Vector3.ZERO, Vector3(0.0, 0.7, 0.0), 1.45)
		shape.box(Vector3(0.05, 0.05, 0.03), Vector3(0.09, -0.56, 0.11), Color("#120d0a"), Vector3(0.0, 0.7, 0.6)) # the chip
		var node := as_node(shape.build(), interior)
		node.position.y = OWN_LAMP.y - 7.0
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(node)
		if lit:
			_own_lit = node
		else:
			_own_dark = node
	put(holder, Vector3(OWN_LAMP.x, 7.0, OWN_LAMP.z))
	var clear := in_the_way(Vector2(OWN_LAMP.x, OWN_LAMP.z), Vector2(OWN_LAMP.x, OWN_LAMP.z), 0.6, 9.0)
	clear.foot = OWN_LAMP.y - 0.8
	clear.goes_with = _bands[-1][0]
	clear.adopt(holder)
	_hanging.append({"node": holder, "wait": 0.12 + (FRONT - OWN_LAMP.z) * 0.045, "phase": 0.4})


# By itself beside the door, lit, with no tag: the one for whoever comes back.
func _door_lamp() -> void:
	var kit := ModelKit.new()
	var at := Vector3(3.55, 0.0, 0.0)
	kit.tube([at + Vector3(0.0, -0.1, 0.0), at + Vector3(0.05, 1.4, 0.0), at + Vector3(0.0, 2.5, 0.0), at + Vector3(-0.2, 2.95, 0.0), at + Vector3(-0.55, 3.05, 0.0)], [Vector2(0.13, 0.13), Vector2(0.08, 0.08), Vector2(0.075, 0.075), Vector2(0.07, 0.07), Vector2(0.05, 0.05)], Vector3(0.0, 0.0, 1.0), BONE, 8)
	for stone in 7:
		var around := TAU * float(stone) / 7.0
		kit.blob(0.17, at + Vector3(sin(around) * 0.24, 0.07, cos(around) * 0.24), _varied(SLAG, stone, 0.2), Vector3.ONE, 0.3, stone, 0)
	_chain(kit, at + Vector3(-0.52, 3.02, 0.0), 0.5)
	kit.add(_lit_lamps[2], at + Vector3(-0.52, 2.52, 0.0), Vector3(0.0, 0.2, 0.0), 1.4)
	walls["front"].adopt(put(kit.build(), Vector3(0.0, 0.0, FRONT - 0.25)))


# --- Round the walls --------------------------------------------------------------

# The bench of wicks, tallow and glass, the height of a very small woman.
func _wick_bench() -> void:
	var kit := ModelKit.new()
	for plank in 3:
		kit.box(Vector3(3.3, 0.07, 0.25), Vector3(0.0, 0.76, 0.12 + 0.26 * float(plank)), _varied(WOOD, plank, 0.16))
	for x: float in [-1.45, 1.45]:
		for z: float in [0.1, 0.66]:
			kit.tube([Vector3(x, 0.0, z), Vector3(x * 0.98, 0.35, z), Vector3(x, 0.74, z)], [Vector2(0.08, 0.08), Vector2(0.045, 0.045), Vector2(0.08, 0.08)], Vector3.RIGHT, BONE_OLD, 7)
	# Tins of tallow, some with a lid.
	for i in 6:
		var at := Vector3(-1.4 + 0.24 * float(i), 0.795, 0.2 + 0.1 * float(i % 2))
		kit.cylinder(0.18, 0.18, 0.16, 10, at + Vector3(0.0, 0.08, 0.0), _varied(TIN, i, 0.2))
		kit.cylinder(0.155, 0.155, 0.01, 10, at + Vector3(0.0, 0.162, 0.0), TALLOW if i % 3 != 1 else TIN.darkened(0.2))
	# Glass chimneys stood in a row, the light catching their edges.
	for i in 7:
		var at := Vector3(0.2 + 0.19 * float(i), 0.795, 0.22 + 0.07 * float(i % 2))
		kit.cylinder(0.12, 0.085, 0.1, 8, at + Vector3(0.0, 0.05, 0.0), Garage.glow(GLASS, 0.05))
		kit.cylinder(0.07, 0.12, 0.17, 8, at + Vector3(0.0, 0.185, 0.0), Garage.glow(GLASS.lightened(0.2), 0.06))
	# A lantern in pieces, her shears, a rag, a coil of wick.
	kit.add(_dark_lamps[1], Vector3(-0.1, 1.42, 0.58), Vector3(0.0, 0.6, 0.0), 1.0)
	_rod(kit, Vector3(0.32, 0.81, 0.62), Vector3(0.62, 0.81, 0.5), 0.03, IRON_WORN.lightened(0.3))
	_rod(kit, Vector3(0.36, 0.81, 0.48), Vector3(0.62, 0.815, 0.62), 0.03, IRON_WORN.lightened(0.3))
	kit.box(Vector3(0.34, 0.03, 0.24), Vector3(1.05, 0.81, 0.6), Color("#7d4a33"), Vector3(0.0, 0.4, 0.0))
	for ring in 4:
		kit.cylinder(0.26 - 0.04 * float(ring), 0.26 - 0.04 * float(ring), 0.03, 10, Vector3(-0.72, 0.81 + 0.028 * float(ring), 0.6), WICK.darkened(0.08 * float(ring % 2)))
	# Wicks hung to dry on a cord above, thick as a fringe.
	kit.box(Vector3(3.2, 0.05, 0.05), Vector3(0.0, 1.98, 0.1), BONE_OLD)
	for i in 44:
		if SimMath.hash2(i, 21) < 0.14:
			continue
		var long := 0.34 + 0.2 * SimMath.hash2(i, 22)
		kit.box(Vector3(0.035, long, 0.03), Vector3(-1.55 + 0.072 * float(i), 1.96 - long * 0.5, 0.11), _varied(WICK, i, 0.14), Vector3(0.0, 0.0, 0.05 * (SimMath.hash2(i, 23) - 0.5)))
	# Drawers, and a box to stand on.
	for drawer in 3:
		kit.box(Vector3(0.62, 0.2, 0.5), Vector3(-0.75, 0.13 + 0.22 * float(drawer), 0.36), _varied(WOOD.darkened(0.15), drawer + 5, 0.12))
		kit.box(Vector3(0.12, 0.03, 0.04), Vector3(-0.75, 0.15 + 0.22 * float(drawer), 0.63), TIN)
	kit.box(Vector3(0.75, 0.2, 0.45), Vector3(0.65, 0.1, 1.12), WOOD.lightened(0.08))
	_sides[-1].mount(kit.build(), -1.1 - BACK, 0.0, 0.0)


# A ladder on a trolley, that runs on a rail down the left side.
func _ladder() -> void:
	var rail := ModelKit.new()
	rail.box(Vector3(FRONT - BACK - 1.2, 0.08, 0.05), Vector3(0.0, 3.3, 0.02), IRON_WORN.lightened(0.12))
	rail.box(Vector3(FRONT - BACK - 1.2, 0.04, 0.1), Vector3(0.0, 0.02, 0.95), IRON_WORN.lightened(0.05))
	for rib in RIBS:
		rail.box(Vector3(0.1, 0.16, 0.5), Vector3(-(FRONT - BACK) * 0.5 + BAY * float(rib), 3.3, -0.24), IRON_WORN)
	_sides[-1].mount(rail.build(), (FRONT - BACK) * 0.5, 0.0, 0.0)
	var kit := ModelKit.new()
	for side: float in [-1.0, 1.0]:
		_rod(kit, Vector3(side * 0.27, 0.22, 0.95), Vector3(side * 0.24, 4.0, -0.03), 0.07, WOOD.lightened(0.12))
		kit.cylinder(0.24, 0.24, 0.06, 10, Vector3(side * 0.32, 0.14, 0.95), IRON_WORN, Vector3(0.0, 0.0, HALF_PI))
		kit.cylinder(0.14, 0.14, 0.05, 8, Vector3(side * 0.3, 3.38, 0.1), IRON_WORN.lightened(0.1), Vector3(0.0, 0.0, HALF_PI))
	for rung in 11:
		var share := (float(rung) + 0.6) / 11.5
		kit.box(Vector3(0.52, 0.045, 0.06), Vector3(0.0, lerpf(0.22, 4.0, share), lerpf(0.95, -0.03, share)), _varied(WOOD.lightened(0.2), rung, 0.12))
	# A hook for the lamp she is carrying up.
	kit.add(_lit_lamps[3], Vector3(0.36, 1.95, 0.62), Vector3(0.0, 0.4, 0.0), 1.1)
	_rod(kit, Vector3(0.24, 1.98, 0.5), Vector3(0.4, 1.98, 0.64), 0.03, IRON_WORN)
	_sides[-1].mount(kit.build(), -4.55 - BACK, 0.0, 0.0)


# Pigeonholes of spare lamp glasses, a good many empty.
func _pigeonholes(on: GarageWall, z: float, hole_seed: int) -> void:
	var kit := ModelKit.new()
	var across := 8
	var up := 6
	var cell := 0.39
	var wide := cell * float(across)
	kit.box(Vector3(wide + 0.1, cell * float(up) + 0.1, 0.04), Vector3(0.0, 0.3 + cell * float(up) * 0.5, 0.02), WOOD.darkened(0.55))
	for i in across + 1:
		kit.box(Vector3(0.04, cell * float(up) + 0.08, 0.36), Vector3(-wide * 0.5 + cell * float(i), 0.3 + cell * float(up) * 0.5, 0.2), _varied(WOOD, i, 0.14))
	for i in up + 1:
		kit.box(Vector3(wide + 0.08, 0.04, 0.38), Vector3(0.0, 0.3 + cell * float(i), 0.2), _varied(WOOD.lightened(0.05), i + 20, 0.14))
	kit.box(Vector3(wide + 0.2, 0.3, 0.34), Vector3(0.0, 0.15, 0.2), WOOD.darkened(0.3))
	for row in up:
		for column in across:
			var pick := hole_seed * 400 + row * 17 + column
			if SimMath.hash2(pick, 31) < 0.34:
				continue
			var at := Vector3(-wide * 0.5 + cell * (float(column) + 0.5), 0.32 + cell * float(row), 0.2)
			var tone := Garage.glow(GLASS.lightened(0.25 * SimMath.hash2(pick, 32)).lerp(TALLOW, 0.4 * SimMath.hash2(pick, 33)), 0.05)
			kit.cylinder(0.19, 0.13, 0.12, 8, at + Vector3(0.0, 0.07, 0.0), tone)
			kit.cylinder(0.1, 0.19, 0.16, 8, at + Vector3(0.0, 0.21, 0.0), tone)
	# What did not fit, along the top, and one lamp to see by.
	for i in 5:
		var at := Vector3(-1.2 + 0.42 * float(i), 0.36 + cell * float(up), 0.2)
		if i % 2 == 0:
			kit.cylinder(0.2, 0.2, 0.2, 10, at + Vector3(0.0, 0.08, 0.0), _varied(TIN, i + hole_seed, 0.25))
		else:
			kit.box(Vector3(0.3, 0.2, 0.26), at + Vector3(0.0, 0.08, 0.0), _varied(WOOD, i + hole_seed, 0.25), Vector3(0.0, 0.2, 0.0))
	kit.add(_lit_lamps[hole_seed], Vector3(1.1, 0.36 + cell * float(up) + 0.68, 0.2), Vector3(0.0, 1.0, 0.0), 1.1)
	on.mount(kit.build(), z - BACK if on == _sides[-1] else FRONT - z, 0.0, 0.0)


# The small forge, and the pan of tallow rendering on it.
func _forge() -> void:
	var kit := ModelKit.new()
	for course in 5:
		for brick in 6:
			var pick := course * 11 + brick
			kit.box(Vector3(0.29, 0.145, 0.95), Vector3(-0.75 + 0.3 * float(brick) + (0.08 if course % 2 == 0 else 0.0) - 0.04, 0.075 + 0.152 * float(course), 0.55), _varied(SLAG.lerp(RUSTED, 0.35), pick, 0.22))
	kit.box(Vector3(1.75, 0.07, 1.1), Vector3(0.0, 0.79, 0.55), IRON_WORN)
	# The fire's mouth, and the coals round the pan.
	kit.box(Vector3(0.72, 0.36, 0.05), Vector3(0.1, 0.36, 1.02), Color("#150c0a"))
	kit.box(Vector3(0.6, 0.16, 0.05), Vector3(0.1, 0.28, 1.035), Garage.glow(EMBER, 0.6))
	for bar in 5:
		kit.box(Vector3(0.03, 0.36, 0.04), Vector3(-0.16 + 0.13 * float(bar), 0.36, 1.06), IRON_WORN)
	for lump in 26:
		var around := TAU * float(lump) / 26.0
		var hot := SimMath.hash2(lump, 41)
		kit.blob(0.075, Vector3(sin(around) * 0.53, 0.85, 0.55 + cos(around) * 0.42), Garage.glow(EMBER.lerp(Color(0.6, 0.12, 0.05), hot), 0.55) if hot < 0.75 else Color("#231a18"), Vector3.ONE, 0.3, lump, 0)
	kit.cylinder(1.0, 0.82, 0.24, 16, Vector3(0.0, 1.0, 0.55), IRON_WORN.darkened(0.15))
	kit.cylinder(0.92, 0.92, 0.02, 16, Vector3(0.0, 1.115, 0.55), Garage.glow(TALLOW, 0.08))
	for i in 5:
		kit.cylinder(0.16, 0.16, 0.02, 7, Vector3(-0.28 + 0.14 * float(i), 1.122, 0.4 + 0.28 * SimMath.hash2(i, 42)), TALLOW.lightened(0.4))
	_rod(kit, Vector3(0.2, 1.1, 0.6), Vector3(0.72, 1.62, 0.9), 0.04, WOOD.lightened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 0.05, 0.2), Vector3(side * 0.55, 1.07, 0.55), IRON_WORN.lightened(0.1))
	# The hood, and its pipe up through the hide.
	kit.slab([Vector3(-0.8, 1.95, 1.05), Vector3(0.8, 1.95, 1.05), Vector3(0.25, 2.7, 0.45), Vector3(-0.25, 2.7, 0.45)], Vector3(0.0, 0.0, -0.05), IRON_WORN.darkened(0.2))
	kit.slab([Vector3(-0.8, 1.95, 1.05), Vector3(-0.8, 1.95, 0.05), Vector3(-0.25, 2.7, 0.1), Vector3(-0.25, 2.7, 0.45)], Vector3(0.05, 0.0, 0.0), IRON.lightened(0.02))
	kit.slab([Vector3(0.8, 1.95, 1.05), Vector3(0.8, 1.95, 0.05), Vector3(0.25, 2.7, 0.1), Vector3(0.25, 2.7, 0.45)], Vector3(-0.05, 0.0, 0.0), IRON.lightened(0.02))
	kit.box(Vector3(1.7, 0.07, 0.07), Vector3(0.0, 1.95, 1.06), IRON_WORN.lightened(0.1))
	kit.tube([Vector3(0.0, 2.65, 0.28), Vector3(0.0, 3.4, 0.2), Vector3(0.05, 3.9, -0.3), Vector3(0.05, 4.1, -0.8)], [Vector2(0.14, 0.14), Vector2(0.14, 0.14), Vector2(0.14, 0.14), Vector2(0.14, 0.14)], Vector3.RIGHT, IRON_WORN, 9)
	# Ladles on the hood, and a bucket of rendered cakes.
	for ladle in 3:
		var x := -0.5 + 0.22 * float(ladle)
		kit.box(Vector3(0.025, 0.42, 0.02), Vector3(x, 1.72, 1.1), TIN)
		kit.cylinder(0.1, 0.06, 0.06, 8, Vector3(x, 1.49, 1.12), TIN.darkened(0.1))
	kit.cylinder(0.36, 0.28, 0.34, 10, Vector3(1.2, 0.17, 0.7), TIN.darkened(0.25))
	for cake in 4:
		kit.cylinder(0.15, 0.15, 0.08, 8, Vector3(1.14 + 0.1 * float(cake % 2), 0.36 + 0.04 * float(cake), 0.64 + 0.1 * float(cake / 2)), TALLOW, Vector3(0.3, 0.0, 0.2))
	_sides[1].mount(kit.build(), FRONT + 2.9, 0.0, 0.0)


# Where she sits: a low chair with a back of ribs, a hide on the floor, a
# kettle, and her long pole for the lamps outside.
func _her_corner() -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(1.9, 0.02, 1.4), Vector3(0.0, 0.012, 0.95), HIDE.lightened(0.08), Vector3(0.0, 0.12, 0.0))
	kit.box(Vector3(1.5, 0.02, 1.05), Vector3(0.0, 0.022, 0.95), HIDE.lightened(0.2), Vector3(0.0, 0.12, 0.0))
	kit.box(Vector3(0.62, 0.07, 0.52), Vector3(-0.15, 0.34, 0.7), WOOD.lightened(0.1))
	kit.box(Vector3(0.56, 0.09, 0.46), Vector3(-0.15, 0.41, 0.71), Color("#7d4a33"))
	for x: float in [-0.42, 0.12]:
		for z: float in [0.48, 0.92]:
			kit.box(Vector3(0.05, 0.33, 0.05), Vector3(x, 0.165, z), WOOD)
	for rib in 5:
		var x := -0.43 + 0.14 * float(rib)
		kit.tube([Vector3(x, 0.36, 0.46), Vector3(x * 1.12 + 0.02, 0.75, 0.33), Vector3(x * 1.05, 1.1, 0.36)], [Vector2(0.035, 0.035), Vector2(0.028, 0.028), Vector2(0.02, 0.02)], Vector3.RIGHT, BONE, 6)
	# A shawl over it.
	kit.slab([Vector3(-0.5, 1.02, 0.4), Vector3(0.0, 1.06, 0.4), Vector3(0.02, 0.6, 0.46), Vector3(-0.46, 0.52, 0.5)], Vector3(0.0, 0.0, 0.03), Color("#3b3f3a"))
	kit.cylinder(0.3, 0.26, 0.42, 10, Vector3(0.62, 0.21, 0.62), TIN.darkened(0.35))
	kit.blob(0.15, Vector3(0.62, 0.56, 0.62), Color("#4d3a2e"), Vector3(1.0, 0.85, 1.0), 0.06, 3)
	_rod(kit, Vector3(0.72, 0.58, 0.68), Vector3(0.86, 0.68, 0.76), 0.035, Color("#4d3a2e"))
	kit.cylinder(0.1, 0.08, 0.1, 8, Vector3(0.45, 0.09, 1.2), BONE.lightened(0.1))
	_sides[1].mount(kit.build(), FRONT - 1.7, 0.0, 0.0, -18.0)
	var pole := ModelKit.new()
	_rod(pole, Vector3(0.0, 0.0, 0.55), Vector3(0.25, 3.35, 0.0), 0.05, WOOD.lightened(0.15))
	_rod(pole, Vector3(0.25, 3.35, 0.0), Vector3(0.3, 3.6, 0.12), 0.03, IRON_WORN.lightened(0.2))
	pole.box(Vector3(0.05, 0.05, 0.05), Vector3(0.24, 3.3, 0.02), Garage.glow(EMBER, 0.8))
	_sides[1].mount(pole.build(), FRONT - 3.7, 0.0, 0.0)


# Barrels of tallow, and lamps that have come down for a new glass.
func _stores() -> void:
	var kit := ModelKit.new()
	for i in 4:
		var at: Vector3 = [Vector3(-0.8, 0.0, 0.5), Vector3(-0.05, 0.0, 0.42), Vector3(-0.42, 0.0, 1.1), Vector3(0.75, 0.0, 0.5)][i]
		kit.cylinder(0.62, 0.54, 0.42, 12, at + Vector3(0.0, 0.21, 0.0), _varied(WOOD, i, 0.16), Vector3(PI, 0.0, 0.0))
		kit.cylinder(0.54, 0.62, 0.42, 12, at + Vector3(0.0, 0.63, 0.0), _varied(WOOD, i, 0.16), Vector3(PI, 0.0, 0.0))
		for band: float in [0.12, 0.42, 0.72]:
			kit.cylinder(0.64, 0.64, 0.045, 12, at + Vector3(0.0, band, 0.0), IRON_WORN)
		kit.cylinder(0.5, 0.5, 0.03, 12, at + Vector3(0.0, 0.85, 0.0), TALLOW.darkened(0.1) if i != 1 else WOOD.lightened(0.1))
	kit.add(_dark_lamps[2], Vector3(-0.05, 1.52, 0.42), Vector3.ZERO, 1.05)
	_sides[1].mount(kit.build(), FRONT + 11.2, 0.0, 0.0)
	var row := ModelKit.new()
	for i in 6:
		row.add(_dark_lamps[i % 4], Vector3(-0.9 + 0.36 * float(i), 0.75, 0.35 + 0.16 * SimMath.hash2(i, 51)), Vector3(0.0, SimMath.hash2(i, 52) * 3.0, 0.0), 1.1)
	_sides[-1].mount(row.build(), 3.4 - BACK, 0.0, 0.0)
	var bales := ModelKit.new()
	for i in 4:
		# Hides, rolled and tied.
		var at: Vector3 = [Vector3(0.0, 0.22, 0.3), Vector3(0.0, 0.22, 0.75), Vector3(0.0, 0.58, 0.52), Vector3(1.35, 0.2, 0.45)][i]
		bales.cylinder(0.42, 0.42, 1.1, 9, at, _varied(HIDE, i + 7, 0.2), Vector3(0.0, 0.1 * float(i), HALF_PI))
		for tie: float in [-0.3, 0.3]:
			bales.cylinder(0.44, 0.44, 0.04, 9, at + Vector3(tie, 0.0, 0.0), THONG, Vector3(0.0, 0.1 * float(i), HALF_PI))
	_sides[-1].mount(bales.build(), -11.5 - BACK, 0.0, 0.0)


# --- Outside -------------------------------------------------------------------

func _light_the_basin() -> void:
	environment.fog_light_color = Color(0.15, 0.024, 0.024)
	environment.fog_depth_begin = 40.0
	environment.fog_depth_end = 330.0
	var sky := environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("horizon", Color(0.27, 0.04, 0.035))
	sky.set_shader_parameter("zenith", Color(0.03, 0.007, 0.02))
	sun.light_color = Color(1.0, 0.2, 0.1)
	sun.light_energy = 0.8
	_crack_glow = ground.get_shader_parameter("crack_glow")
	shape_land(_slope)


func _slag_road() -> void:
	var road := ModelKit.new()
	var z := FRONT + 2.3
	var part := 0
	while z < 246.0:
		var step := 2.0 if z < 60.0 else 4.0
		var next := z + step
		for lane in 3:
			var from := -3.6 + 2.4 * float(lane)
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(from, z), Vector2(from + 2.4, z), Vector2(from + 2.4, next), Vector2(from, next)]:
				corners.append(Vector3(_road_x(corner.y) + corner.x, _slope(_road_x(corner.y), corner.y) + 0.03, corner.y))
			road.slab(corners, Vector3(0.0, -0.3, 0.0), _varied(ROAD_SLAG.lerp(Color(0.13, 0.12, 0.15), 0.6 * SimMath.hash2(part * 3 + lane, 61)), part * 3 + lane, 0.2))
		# Lumps raked to the edges.
		for side: float in [-1.0, 1.0]:
			if z < 90.0:
				var at := Vector3(_road_x(z) + side * (3.8 + 0.4 * SimMath.hash2(part, 62)), _slope(_road_x(z), z) + 0.05, z + step * SimMath.hash2(part, 63))
				road.blob(0.2 + 0.2 * SimMath.hash2(part, 64), at, _varied(ROAD_SLAG.lightened(0.05), part, 0.3), Vector3(1.3, 0.7, 1.0), 0.3, part, 0)
		z = next
		part += 1
	put_outside(road.build(), Vector3.ZERO)

	# Her lanterns on their bone poles, one side and then the other. The far
	# ones are drawn larger, or the line would be lost before the horizon.
	for i in 19:
		var at_z := FRONT + 5.5 + 12.2 * float(i)
		var side := 1.0 if i % 2 == 0 else -1.0
		var kit := ModelKit.new()
		var swell := 1.0 + 0.11 * float(i)
		kit.tube([Vector3(0.0, -0.3, 0.0), Vector3(side * 0.08, 1.3, 0.0), Vector3(0.0, 2.5, 0.0), Vector3(-side * 0.3, 2.95, 0.0), Vector3(-side * 0.7, 3.0, 0.0)], [Vector2(0.14, 0.14), Vector2(0.09, 0.09), Vector2(0.08, 0.08), Vector2(0.07, 0.07), Vector2(0.05, 0.05)], Vector3(0.0, 0.0, 1.0), BONE.darkened(0.25), 6)
		kit.add(_lit_lamps[i % 4], Vector3(-side * 0.66, 2.98, 0.0), Vector3.ZERO, 1.5 * swell)
		var x := _road_x(at_z) + side * 5.0
		put_outside(kit.build(), Vector3(x, _slope(x, at_z), at_z))

	# The Boneyard, off either side.
	var standing := [
		["rockA", 13.0, 22.0, 1.4], ["cactus", -11.5, 24.0, 1.5], ["rockB", -20.0, 38.0, 2.0], ["deadTree", 12.0, 40.0, 1.3],
		["spire", 44.0, 70.0, 1.0], ["cactus", 15.0, 63.0, 2.2], ["spire", -64.0, 104.0, 1.2], ["rockA", -14.0, 70.0, 2.0],
		["wreck", -11.0, 48.0, 1.0], ["spire", 46.0, 128.0, 1.4], ["rockB", 21.0, 112.0, 2.6], ["spire", -52.0, 150.0, 1.5],
		["cactus", -19.0, 118.0, 3.4], ["spire", 27.0, 190.0, 1.1],
	]
	for i in standing.size():
		var x: float = standing[i][1]
		var at_z: float = standing[i][2]
		scenery(standing[i][0], Vector3(x, _slope(x, at_z) - 0.1, at_z), 57.0 * float(i), standing[i][3])

	# The Prime Mover's stack on the horizon, and the red it stands in.
	var stack := ModelKit.new()
	var foot := Vector3(-6.0, -SLOPE_DROP - 1.0, 248.0)
	stack.box(Vector3(34.0, 9.0, 6.0), foot + Vector3(0.0, 4.5, 0.0), Color(0.03, 0.008, 0.01))
	stack.box(Vector3(18.0, 15.0, 6.0), foot + Vector3(3.0, 7.5, 0.0), Color(0.03, 0.008, 0.01))
	stack.cylinder(5.0, 7.0, 34.0, 8, foot + Vector3(0.0, 17.0, 0.0), Color(0.035, 0.01, 0.012))
	stack.cylinder(6.2, 5.4, 2.0, 8, foot + Vector3(0.0, 34.0, 0.0), Color(0.03, 0.008, 0.01))
	stack.cylinder(4.6, 4.6, 0.6, 8, foot + Vector3(0.0, 35.2, 0.0), Garage.glow(Color(1.0, 0.2, 0.06), 0.9))
	for vent in 7:
		stack.box(Vector3(1.4, 1.2, 0.4), foot + Vector3(-10.0 + 3.4 * float(vent), 3.4, -3.2), Garage.glow(Color(1.0, 0.16, 0.05), 0.7))
	put_outside(stack.build(), Vector3.ZERO)
	GarageAir.shaft(self, foot + Vector3(0.0, 1.0, -8.0), Vector3(48.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3.UP, {"color": Color(1.0, 0.12, 0.05), "strength": 0.05, "fade": 0.0, "reach": 46.0})


# Behind: the last of the cold road, gone warm, and Pump Twelve, not reporting.
func _cold_road() -> void:
	var kit := ModelKit.new()
	for i in 24:
		var z := BACK - 1.0 - 3.0 * (float(i) + 0.5)
		for lane in 2:
			kit.box(Vector3(2.3, 0.1, 2.94), Vector3(-1.17 + 2.34 * float(lane), -0.03, z), _varied(Color(0.16, 0.16, 0.18), i * 2 + lane, 0.2))
		for side: float in [-1.0, 1.0]:
			var tall := 1.6 + 4.5 * SimMath.hash2(i, 81) + 0.12 * float(i)
			kit.cylinder(1.5, 2.3, tall, 6, Vector3(side * (6.6 + 2.8 * SimMath.hash2(i * 2 + int(side), 82)), tall * 0.5 - 0.1, z), _varied(Color(0.09, 0.075, 0.085), i * 2 + int(side), 0.2))
	# The gauge tower: six lamps in a column, none lit.
	var tower := Vector3(-3.6, 0.0, BACK - 15.0)
	kit.box(Vector3(2.4, 0.3, 2.4), tower + Vector3(0.0, 0.15, 0.0), Color(0.2, 0.21, 0.23))
	kit.cylinder(1.3, 1.5, 1.9, 10, tower + Vector3(0.0, 1.2, 0.0), Color(0.17, 0.22, 0.22))
	kit.box(Vector3(0.24, 6.4, 0.24), tower + Vector3(0.0, 3.2, 0.0), Color(0.2, 0.2, 0.21))
	kit.box(Vector3(0.66, 3.3, 0.16), tower + Vector3(0.0, 4.6, 0.16), Color(0.12, 0.12, 0.13))
	for i in 6:
		kit.cylinder(0.38, 0.38, 0.08, 9, tower + Vector3(0.0, 3.25 + 0.54 * float(i), 0.27), Color(0.27, 0.27, 0.27), Vector3(HALF_PI, 0.0, 0.0))
	put_outside(kit.build(), Vector3.ZERO)
	# The lava they have left, low behind it all.
	GarageAir.shaft(self, Vector3(0.0, -0.5, BACK - 74.0), Vector3(40.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.5), Vector3.UP, {"color": Color(1.0, 0.3, 0.08), "strength": 0.12, "fade": 0.0, "reach": 12.0})
