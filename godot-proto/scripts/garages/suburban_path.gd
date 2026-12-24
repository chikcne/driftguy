extends Garage

# Mile Zero Car Wash: the wash bay of a highway service station, where the
# forest stops and the tarmac starts. See design/biomes/suburban.md, section 7.
#
# A tiled tunnel with a roller door at each end. The car stands in the middle
# on the conveyor, between two roller brushes and under three spray gantries.
# The north wall (the car's left) has the price board, the neon and the board
# of loyalty cards; the south wall has the tyres, the squeegees and the vending
# machine. Ahead is the on-ramp and the highway; behind, the last of the trees.

const TILE := Color("#e6ecee")
const AQUA := Color("#4fbdb9")
const AQUA_DEEP := Color("#2b8d92")
const STEEL := Color("#b4bec6")
const STEEL_SHADE := Color("#76818a")
const WET := Color("#4d575f")
const GUIDE := Color("#f2c531")
const FELT := Color("#2c62c6")
const NEON := Color("#ff4aa0")
const BARE_WALL := Color("#8d9091")
const GROUT := Color("#a3adb2")
const CHAMOIS := Color("#d8b267")
const CORK := Color("#b58a55")
const ASPHALT := Color(0.24, 0.24, 0.27)
const LANE_PAINT := Color(0.92, 0.9, 0.82)
const CENTRE_PAINT := Color(0.95, 0.74, 0.2)
const SIGN_GREEN := Color("#2f7a52")
const WIDTH := 7.0
const DEPTH := 16.0
const HEIGHT := 5.0
const DOOR_WIDTH := 4.8
const DOOR_HEIGHT := 3.7
const GANTRY_HEIGHT := 4.15
const GANTRIES: Array[float] = [-6.0, -2.9, 3.1] # where the three arches stand, along Z
const BRUSH_Z := 1.0
const NEON_ENERGY := 1.0
const HALF_PI := PI * 0.5

var _curtain: Node3D
var _beams: Array[MeshInstance3D] = [] # the arches' cross beams, in the order of GANTRIES
var _beams_shown: Array[float] = []
var _neon_letter: Label3D
var _neon_lamp: OmniLight3D
var _neon_clock := 0.0


func _build() -> void:
	camera_home = {"yaw_deg": 36.0, "tilt_deg": 12.0, "distance": 8.4}
	camera_limits = {"min_distance": 5.4, "max_distance": 10.5, "min_tilt_deg": 4.0, "max_tilt_deg": 55.0}

	# Morning, the sun low and a little to the right of the exit door: it comes
	# down the tunnel as far as the car's nose.
	outside("highway", {"sun_yaw_deg": 14.0, "sun_elevation_deg": 21.0})
	ambience(Color(0.35, 0.4, 0.44))
	shell(WIDTH, DEPTH, HEIGHT, {
		"wall": TILE, "dado": AQUA, "dado_height": 1.5, "style": "tiles", "trim": STEEL_SHADE,
		"floor": WET, "roof": false,
		"doors": {"front": {"width": DOOR_WIDTH, "height": DOOR_HEIGHT}, "back": {"width": DOOR_WIDTH, "height": DOOR_HEIGHT}},
	})
	for side: String in walls:
		_grout(walls[side], side == "front" or side == "back")
	_roof_panels()
	_doors()
	_floor()
	_gantries()
	_north_wall(walls["left"])
	_south_wall(walls["right"])
	_lights()
	_highway_east()
	_forest_west()


func _process(delta: float) -> void:
	super(delta)
	# The N of OPEN stutters for a moment every few seconds.
	_neon_clock += delta
	var beat := fmod(_neon_clock, 3.7)
	var lit := beat < 3.0 or int(beat * 19.0) % 3 == 0
	if _neon_letter != null:
		_neon_letter.modulate = NEON if lit else NEON.darkened(0.78)
	if _neon_lamp != null:
		_neon_lamp.light_energy = NEON_ENERGY * (1.0 if lit else 0.8)


# A cross beam goes when the camera is above it and on its side of the car,
# where it would lie across the bonnet or the boot.
func show_from(camera_position: Vector3, delta: float = 0.0) -> void:
	super(camera_position, delta)
	var camera_z := -camera_position.z
	for i in _beams.size():
		var z := GANTRIES[i]
		var across := camera_position.y > GANTRY_HEIGHT + 0.2 and camera_z * z > 0.0 and absf(camera_z) > absf(z) * 0.5
		var wanted := 1.0 if across else 0.0
		var shown := wanted if delta <= 0.0 else move_toward(_beams_shown[i], wanted, delta / GarageWall.FADE_SECONDS)
		if not is_equal_approx(shown, _beams_shown[i]):
			_beams_shown[i] = shown
			_beams[i].set_instance_shader_parameter(&"cutaway", shown)


# The strip curtain swings up as the car comes through it.
func stage_changed(stage: String) -> void:
	if stage != "arriving" or _curtain == null:
		return
	var swing := create_tween()
	swing.tween_interval(0.3)
	swing.tween_property(_curtain, "rotation:x", -1.05, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	swing.tween_interval(0.25)
	for angle: float in [0.3, -0.16, 0.07, 0.0]:
		swing.tween_property(_curtain, "rotation:x", angle, 0.42).set_trans(Tween.TRANS_SINE)


# Translucent corrugated sheet: daylight comes through the middle of it, and
# the edges have gone green. Two sheets are missing.
func _roof_panels() -> void:
	var lit := Garage.glow(Color("#dcefe2"), 0.4)
	var mossy := Garage.glow(Color("#8fc398"), 0.2)
	roof = roof_slab(Vector2.ZERO, Vector2(4.4, DEPTH + 1.0), HEIGHT, lit, {
		"rafters": STEEL_SHADE, "skylights": [Rect2(-1.9, -6.6, 1.1, 2.4), Rect2(0.8, 3.6, 1.1, 2.6)],
	})
	for side: float in [-1.0, 1.0]:
		roof_slab(Vector2(side * 3.1, 0.0), Vector2(1.8, DEPTH + 1.0), HEIGHT, mossy, {"rafters": STEEL_SHADE})


func _doors() -> void:
	var front: GarageWall = walls["front"]
	var back: GarageWall = walls["back"]
	front.mount(GarageProps.roller_door(DOOR_WIDTH, DOOR_HEIGHT, 0.95, STEEL), WIDTH * 0.5, 0.0, 0.08)
	back.mount(GarageProps.roller_door(DOOR_WIDTH, DOOR_HEIGHT, 0.92, STEEL), WIDTH * 0.5, 0.0, 0.08)
	_curtain = back.mount(_strip_curtain(DOOR_WIDTH - 0.3), WIDTH * 0.5, DOOR_HEIGHT - 0.3, 0.7)
	back.mount(signboard("MILE ZERO CAR WASH", {"height": 0.3, "board": AQUA_DEEP, "ink": TILE}), WIDTH * 0.5, 4.56, 0.03)
	front.mount(signboard("THANK YOU  COME AGAIN", {"height": 0.26, "board": TILE.darkened(0.06), "ink": AQUA_DEEP}), WIDTH * 0.5, 4.56, 0.03)
	# The wash signal by each door, dead.
	front.mount(_signal_box(), 0.55, 2.7, 0.0)
	back.mount(_signal_box(), WIDTH - 0.55, 2.7, 0.0)
	put(_wet_floor_sign(), Vector3(2.75, 0.0, -6.9), 25.0)
	put(GarageProps.barrel(Color("#2f66a8"), Color("#1f4674")), Vector3(-2.95, 0.0, -7.2))
	put(GarageProps.barrel(Color("#3a78b6"), Color("#1f4674")), Vector3(-2.9, 0.0, -6.45))
	put(_bucket(GUIDE), Vector3(-2.75, 0.0, 6.9))
	put(_bucket(Palette.CAR_STRIPE), Vector3(-2.3, 0.0, 7.25))


# Rubber strips on a rail across the entry, hanging to about bonnet height.
# Its origin is the rail, so it swings from there.
func _strip_curtain(width: float) -> Node3D:
	var kit := ModelKit.new()
	kit.cylinder(0.07, 0.07, width + 0.3, 6, Vector3.ZERO, STEEL_SHADE, Vector3(0.0, 0.0, HALF_PI))
	var count := int(width / 0.19)
	for i in count:
		if i % 9 == 5:
			continue # torn off
		var x := -width * 0.5 + width * (float(i) + 0.5) / float(count)
		var fall := 1.75 + 0.45 * SimMath.hash2(i, 41)
		var tone := Palette.RUBBER.lightened(0.05 + 0.12 * SimMath.hash2(i, 43))
		kit.box(Vector3(0.16, fall, 0.02), Vector3(x, -fall * 0.5, 0.012 if i % 2 == 0 else -0.012), tone)
	var node := MeshInstance3D.new()
	node.mesh = kit.build()
	return node


func _floor() -> void:
	var kit := ModelKit.new()
	var pit := WET.darkened(0.5)
	# The conveyor under the left wheels: a channel of rollers between two
	# yellow guide rails that flare at the entry.
	var track := -CarBody.HALF_TRACK
	kit.box(Vector3(0.58, 0.008, DEPTH - 0.4), Vector3(track, 0.004, 0.0), pit)
	for i in 39:
		kit.box(Vector3(0.44, 0.012, 0.17), Vector3(track, 0.008, -7.6 + 0.4 * float(i)), STEEL_SHADE.darkened(0.25 if i % 2 == 0 else 0.4))
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.07, 0.07, 13.4, 6, Vector3(track + side * 0.36, 0.06, 0.9), GUIDE, Vector3(HALF_PI, 0.0, 0.0))
		kit.cylinder(0.07, 0.07, 1.9, 6, Vector3(track + side * 0.61, 0.06, -6.7), GUIDE, Vector3(HALF_PI, -side * 0.27, 0.0))
		for post in 9:
			kit.box(Vector3(0.05, 0.06, 0.05), Vector3(track + side * 0.36, 0.03, -5.6 + 1.6 * float(post)), GUIDE.darkened(0.3))
	# A kerb for the other pair, and the drain down the middle.
	kit.box(Vector3(0.1, 0.09, DEPTH - 3.4), Vector3(1.34, 0.045, 0.3), GUIDE.darkened(0.06))
	kit.box(Vector3(0.36, 0.006, DEPTH - 1.0), Vector3(0.0, 0.003, 0.0), pit.darkened(0.3))
	for i in 60:
		kit.box(Vector3(0.36, 0.01, 0.05), Vector3(0.0, 0.006, -7.4 + 0.25 * float(i)), STEEL_SHADE.darkened(0.15))
	put(kit.build(), Vector3.ZERO)
	for end: float in [-1.0, 1.0]:
		put(GarageProps.hazard_strip(DOOR_WIDTH, 0.26), Vector3(0.0, 0.0, end * (DEPTH * 0.5 - 0.2)))

	# Standing water: paler than the floor, and catching the roof's light.
	var water := ModelKit.new()
	var sheen := WET.lerp(Color("#a9c0cc"), 0.3)
	var puddles: Array[Vector3] = [
		Vector3(0.4, -0.2, 1.3), Vector3(2.2, -3.6, 0.9), Vector3(-2.3, 3.2, 0.8), Vector3(1.9, 5.4, 1.1),
		Vector3(-2.0, -6.2, 0.9), Vector3(2.4, 1.6, 0.6), Vector3(0.9, -5.6, 0.7),
	]
	for i in puddles.size():
		var puddle := puddles[i]
		var long := 1.3 + 0.8 * SimMath.hash2(i, 61)
		water.blob(puddle.z, Vector3(puddle.x, 0.003, puddle.y), sheen if i > 0 else WET.lerp(Color("#bcd2dc"), 0.42), Vector3(1.0 if i > 0 else 1.25, 0.004, long if i > 0 else 2.3), 0.2, i + 3)
	# The neon lies in the one under the sign.
	water.blob(0.7, Vector3(-2.55, 0.004, -1.5), WET.lerp(NEON, 0.3), Vector3(0.6, 0.004, 1.3), 0.25, 17)
	put(water.build(), Vector3.ZERO)


# Three stainless arches with spray bars. The legs go with the walls when the
# camera passes behind them.
func _gantries() -> void:
	var left: GarageWall = walls["left"]
	var right: GarageWall = walls["right"]
	for z in GANTRIES:
		left.mount(_gantry_leg(), z + DEPTH * 0.5)
		right.mount(_gantry_leg(), DEPTH * 0.5 - z)
		_beams.append(put(_gantry_bar(), Vector3(0.0, GANTRY_HEIGHT, z)))
		_beams_shown.append(0.0)
	left.mount(_brush(), BRUSH_Z + DEPTH * 0.5)
	right.mount(_brush(), DEPTH * 0.5 - BRUSH_Z)


func _gantry_leg() -> ArrayMesh:
	var kit := ModelKit.new()
	var out := 0.32
	kit.box(Vector3(0.14, GANTRY_HEIGHT, 0.14), Vector3(0.0, GANTRY_HEIGHT * 0.5, out), STEEL)
	kit.box(Vector3(0.32, 0.04, 0.32), Vector3(0.0, 0.02, out), STEEL_SHADE)
	kit.box(Vector3(0.15, 0.46, 0.15), Vector3(0.0, 0.33, out), GUIDE)
	kit.box(Vector3(0.155, 0.1, 0.155), Vector3(0.0, 0.33, out), Palette.RAIDER_BLACK)
	for y: float in [1.3, 3.1]:
		kit.box(Vector3(0.06, 0.06, out), Vector3(0.0, y, out * 0.5), STEEL_SHADE)
	kit.cylinder(0.05, 0.05, 2.7, 6, Vector3(0.0, 2.0, out + 0.12), AQUA_DEEP)
	for nozzle in 6:
		kit.box(Vector3(0.05, 0.05, 0.1), Vector3(0.0, 0.85 + 0.46 * float(nozzle), out + 0.19), GUIDE.darkened(0.15))
	return kit.build()


# The beam of an arch and its spray bar; the origin is the top middle.
func _gantry_bar() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(WIDTH - 0.5, 0.14, 0.14), Vector3.ZERO, STEEL)
	kit.cylinder(0.06, 0.06, WIDTH - 1.6, 6, Vector3(0.0, -0.3, 0.0), AQUA_DEEP, Vector3(0.0, 0.0, HALF_PI))
	for i in 9:
		var x := -2.4 + 0.6 * float(i)
		kit.cylinder(0.03, 0.06, 0.1, 5, Vector3(x, -0.37, 0.0), GUIDE.darkened(0.15))
		if i % 4 == 0:
			kit.box(Vector3(0.04, 0.3, 0.04), Vector3(x, -0.15, 0.0), STEEL_SHADE)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.7, 0.07, 0.07), Vector3(side * 2.9, -0.27, 0.0), STEEL_SHADE, Vector3(0.0, 0.0, -side * 0.8))
	# The feed hose, looped over the beam.
	kit.box(Vector3(1.4, 0.05, 0.05), Vector3(1.9, 0.1, 0.05), FELT.darkened(0.2))
	kit.box(Vector3(0.05, 0.42, 0.05), Vector3(1.2, -0.1, 0.05), FELT.darkened(0.2))
	return kit.build()


# A tall roller brush on an arm from the wall, its felt strips hanging still.
# Wall; the shaft stands 1.15 m out.
func _brush() -> ArrayMesh:
	var kit := ModelKit.new()
	var out := 1.15
	kit.box(Vector3(0.12, 0.12, out + 0.1), Vector3(0.0, 3.82, (out + 0.1) * 0.5), STEEL_SHADE)
	kit.box(Vector3(0.1, 0.1, out), Vector3(0.0, 0.1, out * 0.5), STEEL_SHADE)
	kit.box(Vector3(0.4, 0.5, 0.06), Vector3(0.0, 3.82, 0.03), STEEL)
	kit.cylinder(0.14, 0.14, 3.7, 8, Vector3(0.0, 1.9, out), STEEL)
	kit.box(Vector3(0.42, 0.3, 0.42), Vector3(0.0, 3.62, out), GUIDE)
	kit.cylinder(0.34, 0.4, 0.14, 8, Vector3(0.0, 0.12, out), STEEL_SHADE)
	var tones: Array[Color] = [FELT, FELT.lightened(0.14), FELT.darkened(0.14), FELT.lightened(0.05)]
	for tier in 5:
		var top := 3.42 - 0.62 * float(tier)
		for k in 13:
			var pick := tier * 13 + k
			var around := (float(k) + 0.5 * float(tier % 2)) / 13.0 * TAU
			var fall := 0.74 + 0.16 * SimMath.hash2(pick, 51)
			var reach := 0.3 + 0.07 * SimMath.hash2(pick, 53)
			var tone := tones[pick % tones.size()]
			if SimMath.hash2(pick, 55) < 0.12:
				tone = tone.lerp(BARE_WALL, 0.5) # one that has gone grey
			kit.box(Vector3(0.05, fall, 0.36), Vector3(sin(around) * reach, top - fall * 0.5, out + cos(around) * reach), tone, Vector3(0.0, around, 0.0))
	return kit.build()


# --- The north wall: what he wants a customer to read ----------------------

func _north_wall(wall_node: GarageWall) -> void:
	_damage(wall_node, 3)
	wall_node.mount(_tile_band(DEPTH), DEPTH * 0.5, 3.75)
	wall_node.mount(_price_board(), 3.55, 2.3, 0.02)
	wall_node.mount(_neon_sign(), 6.75, 2.98, 0.03)
	wall_node.mount(_card_board(), 6.75, 1.9, 0.02)
	wall_node.mount(_air_fresheners(), 10.15, 2.3, 0.02)
	wall_node.mount(_hose_reel(), 13.4, 1.7)
	wall_node.mount(GarageProps.pipe_run(3.2, STEEL), 13.6, 4.35)


# A board in the garage's own (viewer's) left and right: ModelKit's +X is the
# viewer's left on a wall prop, so everything on these boards is built with
# `-u` for a place `u` metres to the right of the middle.
func _price_board() -> Node3D:
	var node := Node3D.new()
	var kit := ModelKit.new()
	var enamel := Color("#f3f5f2")
	kit.box(Vector3(2.5, 1.8, 0.05), Vector3(0.0, 0.0, 0.025), enamel)
	kit.box(Vector3(2.5, 0.38, 0.06), Vector3(0.0, 0.71, 0.03), AQUA_DEEP)
	for edge: float in [-1.0, 1.0]:
		kit.box(Vector3(0.06, 1.9, 0.08), Vector3(edge * 1.25, 0.0, 0.04), STEEL_SHADE)
		kit.box(Vector3(2.56, 0.06, 0.08), Vector3(0.0, edge * 0.9, 0.04), STEEL_SHADE)
	var paint := Color("#c4cbcc")
	var names: Array[String] = ["BASIC", "DELUXE", "SUPREME", "THE WORKS"]
	for i in names.size():
		var y := 0.33 - 0.34 * float(i)
		kit.box(Vector3(2.3, 0.012, 0.052), Vector3(0.0, y - 0.17, 0.028), AQUA.lightened(0.3))
		# The price, painted out: two passes with a wide brush.
		kit.box(Vector3(0.62, 0.22, 0.056), Vector3(-0.78, y, 0.03), paint, Vector3(0.0, 0.0, (SimMath.hash2(i, 71) - 0.5) * 0.12))
		kit.box(Vector3(0.5, 0.15, 0.058), Vector3(-0.82, y + 0.03, 0.031), paint.darkened(0.08), Vector3(0.0, 0.0, (SimMath.hash2(i, 73) - 0.5) * 0.2))
		node.add_child(_lettering(names[i], 0.2, AQUA_DEEP.darkened(0.2), Vector3(1.1, y, 0.06), true))
	var board := MeshInstance3D.new()
	board.mesh = kit.build()
	node.add_child(board)
	node.add_child(_lettering("MILE ZERO", 0.24, enamel, Vector3(0.0, 0.71, 0.07)))
	return node


# OPEN in pink tube on a dark board. The N is kept, to flicker.
func _neon_sign() -> Node3D:
	var node := Node3D.new()
	var kit := ModelKit.new()
	var tube := Garage.glow(NEON, 0.85)
	kit.box(Vector3(2.4, 0.82, 0.05), Vector3(0.0, 0.0, 0.025), Color("#2a1830"))
	for edge: float in [-1.0, 1.0]:
		kit.box(Vector3(2.26, 0.035, 0.035), Vector3(0.0, edge * 0.34, 0.07), tube)
		kit.box(Vector3(0.035, 0.68, 0.035), Vector3(edge * 1.13, 0.0, 0.07), tube)
	kit.box(Vector3(0.04, 2.6, 0.04), Vector3(-1.12, -1.7, 0.03), Palette.RAIDER_BLACK) # its flex, down to the socket
	var board := MeshInstance3D.new()
	board.mesh = kit.build()
	node.add_child(board)
	var letters := "OPEN"
	for i in letters.length():
		var letter := _lettering(letters[i], 0.5, NEON, Vector3(0.75 - 0.5 * float(i), 0.0, 0.075))
		letter.shaded = false
		node.add_child(letter)
		if letters[i] == "N":
			_neon_letter = letter
	return node


# The cork board: every card he has ever given out, one stamp on each.
func _card_board() -> Node3D:
	var node := Node3D.new()
	var kit := ModelKit.new()
	kit.box(Vector3(1.9, 1.2, 0.04), Vector3(0.0, 0.0, 0.02), CORK)
	for edge: float in [-1.0, 1.0]:
		kit.box(Vector3(0.06, 1.28, 0.06), Vector3(edge * 0.95, 0.0, 0.03), Palette.DEAD_WOOD)
		kit.box(Vector3(1.96, 0.06, 0.06), Vector3(0.0, edge * 0.6, 0.03), Palette.DEAD_WOOD)
	kit.box(Vector3(1.3, 0.17, 0.045), Vector3(0.0, 0.46, 0.024), Palette.PAPER)
	var cards: Array[Color] = [Color("#f4ecd6"), Color("#d5ece8"), Color("#f6dbe4"), Color("#f3e9a8"), Color("#e9e4f2")]
	for row in 4:
		for column in 9:
			var pick := row * 9 + column
			if SimMath.hash2(pick, 81) < 0.08:
				continue
			var at := Vector3(-0.8 + 0.2 * float(column) + (SimMath.hash2(pick, 83) - 0.5) * 0.04, 0.24 - 0.21 * float(row) + (SimMath.hash2(pick, 85) - 0.5) * 0.04, 0.045)
			var lean := Vector3(0.0, 0.0, (SimMath.hash2(pick, 87) - 0.5) * 0.3)
			kit.box(Vector3(0.17, 0.11, 0.006), at, cards[pick % cards.size()], lean)
			# One stamp, in the first of ten boxes, and the pin.
			kit.box(Vector3(0.03, 0.03, 0.004), at + Vector3(0.055, -0.02, 0.004), NEON.darkened(0.1), lean)
			kit.box(Vector3(0.016, 0.016, 0.012), at + Vector3(0.0, 0.04, 0.008), Palette.CAR_STRIPE if pick % 3 == 0 else STEEL_SHADE)
	var board := MeshInstance3D.new()
	board.mesh = kit.build()
	node.add_child(board)
	node.add_child(_lettering("10TH WASH FREE", 0.1, AQUA_DEEP.darkened(0.25), Vector3(0.0, 0.46, 0.052)))
	return node


# A pegboard of little cardboard trees, bleached to pastels.
func _air_fresheners() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(1.5, 1.3, 0.03), Vector3(0.0, 0.0, 0.015), Color("#dcd6c6"))
	var faded: Array[Color] = [Color("#a9d3a6"), Color("#f0b9c8"), Color("#f2e3a0"), Color("#a8cfe6"), Color("#f1c9a0"), Color("#cdb9e4")]
	for row in 4:
		for column in 7:
			var pick := row * 7 + column
			if SimMath.hash2(pick, 91) < 0.14:
				continue
			var at := Vector3(-0.6 + 0.2 * float(column), 0.5 - 0.31 * float(row), 0.04)
			var tone := faded[(pick * 5 + row) % faded.size()].lerp(Color("#e8e4da"), 0.25 * SimMath.hash2(pick, 93))
			kit.box(Vector3(0.012, 0.06, 0.012), at + Vector3(0.0, 0.03, 0.0), Palette.RAIDER_BLACK)
			kit.box(Vector3(0.05, 0.05, 0.008), at + Vector3(0.0, -0.02, 0.0), tone, Vector3(0.0, 0.0, PI * 0.25))
			kit.box(Vector3(0.09, 0.06, 0.008), at + Vector3(0.0, -0.07, 0.0), tone)
			kit.box(Vector3(0.13, 0.06, 0.008), at + Vector3(0.0, -0.13, 0.0), tone)
			kit.box(Vector3(0.035, 0.04, 0.008), at + Vector3(0.0, -0.18, 0.0), tone.darkened(0.2))
	return kit.build()


func _hose_reel() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.5, 0.5, 0.05), Vector3(0.0, 0.0, 0.025), STEEL_SHADE)
	kit.cylinder(0.72, 0.72, 0.05, 12, Vector3(0.0, 0.0, 0.07), AQUA_DEEP, Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.56, 0.56, 0.18, 12, Vector3(0.0, 0.0, 0.16), Palette.RUBBER.lightened(0.08), Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.72, 0.72, 0.05, 12, Vector3(0.0, 0.0, 0.26), AQUA_DEEP, Vector3(HALF_PI, 0.0, 0.0))
	kit.cylinder(0.16, 0.16, 0.08, 7, Vector3(0.0, 0.0, 0.3), GUIDE, Vector3(HALF_PI, 0.0, 0.0))
	kit.box(Vector3(0.05, 1.4, 0.05), Vector3(-0.3, -0.75, 0.16), Palette.RUBBER.lightened(0.08))
	kit.cylinder(0.5, 0.5, 0.06, 10, Vector3(-0.2, -1.66, 0.3), Palette.RUBBER.lightened(0.08))
	kit.cylinder(0.26, 0.26, 0.07, 8, Vector3(-0.2, -1.66, 0.3), WET.darkened(0.2))
	return kit.build()


# --- The south wall: what he works with ----------------------------------

func _south_wall(wall_node: GarageWall) -> void:
	_damage(wall_node, 7)
	wall_node.mount(_tile_band(DEPTH), DEPTH * 0.5, 3.75)
	wall_node.mount(_vending_machine(), 2.55, 0.0, 0.44)
	wall_node.mount(_squeegee_rail(), 9.15, 2.5, 0.02)
	wall_node.mount(_chamois_line(), 12.45, 3.35, 0.02)
	wall_node.mount(_tyre_rack(), 12.45, 0.0, 0.3)
	wall_node.mount(GarageProps.pipe_run(2.6, STEEL), 5.9, 4.35)
	put(_bucket(AQUA), Vector3(2.8, 0.0, -0.9))
	put(_bucket(Palette.CAR_STRIPE_ALT), Vector3(2.95, 0.0, -1.5))


# Front levered open and stripped. 1.0 wide, 0.8 deep, 1.95 high.
func _vending_machine() -> ArrayMesh:
	var kit := ModelKit.new()
	var shell_color := Color("#c9473f")
	kit.box(Vector3(1.0, 1.95, 0.8), Vector3(0.0, 0.975, 0.0), shell_color)
	kit.box(Vector3(0.84, 1.5, 0.05), Vector3(0.0, 1.1, 0.4), Palette.RAIDER_BLACK)
	kit.box(Vector3(1.02, 0.2, 0.82), Vector3(0.0, 0.1, 0.0), shell_color.darkened(0.4))
	for shelf in 4:
		kit.box(Vector3(0.8, 0.03, 0.06), Vector3(0.0, 0.55 + 0.34 * float(shelf), 0.41), STEEL_SHADE)
	kit.cylinder(0.07, 0.07, 0.13, 6, Vector3(0.22, 0.63, 0.43), AQUA)
	kit.cylinder(0.07, 0.07, 0.13, 6, Vector3(-0.1, 1.31, 0.43), GUIDE, Vector3(0.0, 0.0, HALF_PI))
	# The door, hanging open on the viewer's left with its lock torn out.
	var swing := 1.15
	var hinge := Vector3(0.5, 1.05, 0.42)
	var door := Vector3(-cos(swing), 0.0, sin(swing))
	kit.box(Vector3(0.94, 1.66, 0.06), hinge + door * 0.47, shell_color.lightened(0.1), Vector3(0.0, swing, 0.0))
	kit.box(Vector3(0.6, 1.0, 0.07), hinge + door * 0.5 + Vector3(0.0, 0.2, 0.0), Color("#f0e6d0"), Vector3(0.0, swing, 0.0))
	kit.box(Vector3(0.12, 0.2, 0.08), hinge + door * 0.86 + Vector3(0.0, -0.1, 0.0), Palette.RAIDER_BLACK, Vector3(0.0, swing, 0.0))
	# What did it.
	kit.box(Vector3(0.05, 0.04, 0.8), Vector3(-0.2, 0.02, 0.95), Palette.METAL_DARK, Vector3(0.0, 0.7, 0.0))
	return kit.build()


# Squeegees on hooks, two hooks empty. Wall; origin the middle of the rail.
func _squeegee_rail() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(2.3, 0.07, 0.04), Vector3(0.0, 0.0, 0.02), Palette.DEAD_WOOD.lightened(0.1))
	var handles: Array[Color] = [AQUA_DEEP, Palette.DEAD_WOOD.lightened(0.2), GUIDE, AQUA_DEEP, Palette.CAR_STRIPE, Palette.DEAD_WOOD.lightened(0.2)]
	for i in 8:
		var x := -1.0 + 2.0 * float(i) / 7.0
		kit.box(Vector3(0.03, 0.03, 0.09), Vector3(x, 0.0, 0.06), STEEL_SHADE)
		if i == 2 or i == 6:
			continue
		var head := 0.24 + 0.2 * SimMath.hash2(i, 101)
		var fall := 0.9 + 0.3 * SimMath.hash2(i, 103)
		kit.box(Vector3(0.045, fall, 0.045), Vector3(x, -fall * 0.5, 0.07), handles[i % handles.size()])
		kit.box(Vector3(head, 0.07, 0.06), Vector3(x, -fall, 0.07), STEEL)
		kit.box(Vector3(head, 0.045, 0.025), Vector3(x, -fall - 0.055, 0.07), Palette.RUBBER)
	return kit.build()


# Chamois leathers pegged on a line, the largest first.
func _chamois_line() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(2.5, 0.012, 0.012), Vector3(0.0, 0.0, 0.05), Palette.ROPE_LIGHT)
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(0.04, 0.04, 0.08), Vector3(end * 1.25, 0.0, 0.04), STEEL_SHADE)
	var u := -1.12
	for i in 8:
		var size := 0.52 - 0.05 * float(i)
		var tone := CHAMOIS.darkened(0.1 * SimMath.hash2(i, 111)).lightened(0.08 * SimMath.hash2(i, 113))
		kit.box(Vector3(size * 0.82, size, 0.012), Vector3(-(u + size * 0.41), -size * 0.5, 0.05), tone, Vector3(0.0, 0.0, (SimMath.hash2(i, 115) - 0.5) * 0.06))
		kit.box(Vector3(0.025, 0.06, 0.025), Vector3(-(u + size * 0.41), 0.0, 0.05), Palette.DEAD_WOOD)
		u += size * 0.82 + 0.06
	return kit.build()


# Two tiers of tyres stood on their treads, no two a pair. 2.3 wide, 0.5 deep.
func _tyre_rack() -> ArrayMesh:
	var kit := ModelKit.new()
	for x: float in [-1.12, 1.12]:
		for z: float in [-0.2, 0.2]:
			kit.box(Vector3(0.06, 2.0, 0.06), Vector3(x, 1.0, z), STEEL_SHADE)
	var rims: Array[Color] = [Palette.CAR_STRIPE_ALT, STEEL, Palette.RAIDER_RED, TILE, Palette.TEAL, Palette.RAIDER_YELLOW, STEEL_SHADE, Palette.CAR_STRIPE, AQUA]
	for tier in 2:
		var shelf := 0.14 + 0.98 * float(tier)
		kit.box(Vector3(2.3, 0.05, 0.08), Vector3(0.0, shelf, -0.2), STEEL_SHADE)
		kit.box(Vector3(2.3, 0.05, 0.08), Vector3(0.0, shelf, 0.2), STEEL_SHADE)
		var x := -1.0
		var i := 0
		while x < 0.95:
			var pick := tier * 7 + i
			var across := 0.62 + 0.26 * SimMath.hash2(pick, 121)
			var thick := 0.2 + 0.12 * SimMath.hash2(pick, 123)
			var at := Vector3(x + thick * 0.5, shelf + 0.03 + across * 0.5, 0.0)
			kit.cylinder(across, across, thick, 10, at, Palette.RUBBER.lightened(0.08 * SimMath.hash2(pick, 125)), Vector3(0.0, 0.0, HALF_PI))
			kit.cylinder(across * 0.56, across * 0.56, thick + 0.02, 7, at, rims[pick % rims.size()], Vector3(0.0, 0.0, HALF_PI))
			x += thick + 0.07
			i += 1
	return kit.build()


# --- Small things ---------------------------------------------------------

# A row of aqua tiles along a wall, `length` metres. Wall; flat.
func _tile_band(length: float) -> ArrayMesh:
	var kit := ModelKit.new()
	var count := int(length / 0.5)
	for i in count:
		var tone := AQUA.darkened(0.12 * SimMath.hash2(i, 131)).lightened(0.08 * SimMath.hash2(i, 133))
		kit.box(Vector3(0.49, 0.24, 0.03), Vector3(-length * 0.5 + 0.5 * (float(i) + 0.5), 0.0, 0.015), tone)
	return kit.build()


# The lines between the tiles, which is what makes them tiles. An end wall's
# stop at its door.
func _grout(wall_node: GarageWall, has_door: bool) -> void:
	var kit := ModelKit.new()
	var length := wall_node.length
	var door_from := length * 0.5 - DOOR_WIDTH * 0.5 - 0.1
	var door_to := length * 0.5 + DOOR_WIDTH * 0.5 + 0.1
	var lintel := DOOR_HEIGHT + 0.2
	for column in int(length / 0.5) - 1:
		var x := 0.5 * float(column + 1)
		var foot := lintel if has_door and x > door_from and x < door_to else 0.3
		kit.box(Vector3(0.022, HEIGHT - foot, 0.016), Vector3(x, (HEIGHT + foot) * 0.5, 0.008), GROUT)
	for row in int(HEIGHT / 0.5) - 1:
		var y := 0.5 * float(row + 1)
		if has_door and y < lintel:
			kit.box(Vector3(door_from, 0.022, 0.016), Vector3(door_from * 0.5, y, 0.008), GROUT)
			kit.box(Vector3(length - door_to, 0.022, 0.016), Vector3((length + door_to) * 0.5, y, 0.008), GROUT)
		else:
			kit.box(Vector3(length, 0.022, 0.016), Vector3(length * 0.5, y, 0.008), GROUT)
	wall_node.mount(kit.build(), length, 0.0)


# Missing squares showing the wall behind, cracks across others, and the
# streak under each where the water runs.
func _damage(wall_node: GarageWall, damage_seed: int) -> void:
	var kit := ModelKit.new()
	for i in 15:
		var column := int(SimMath.hash2(i, damage_seed) * 31.0)
		var row := int(SimMath.hash2(i, damage_seed + 1) * 9.0)
		var at := Vector3(0.25 + 0.5 * float(column), 0.25 + 0.5 * float(row), 0.011)
		if i % 3 == 0:
			kit.box(Vector3(0.5, 0.012, 0.012), at + Vector3(0.0, 0.0, 0.006), BARE_WALL.darkened(0.35), Vector3(0.0, 0.0, 0.5 + SimMath.hash2(i, damage_seed + 2)))
			continue
		kit.box(Vector3(0.5, 0.5, 0.022), at, BARE_WALL.darkened(0.2 * SimMath.hash2(i, damage_seed + 3)))
		kit.box(Vector3(0.1, 0.5 + 0.9 * SimMath.hash2(i, damage_seed + 4), 0.018), at + Vector3((SimMath.hash2(i, damage_seed + 5) - 0.5) * 0.3, -0.5, -0.002), BARE_WALL.lightened(0.25))
	wall_node.mount(kit.build(), wall_node.length, 0.0)


func _signal_box() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.34, 0.74, 0.16), Vector3(0.0, 0.0, 0.08), Palette.METAL_DARK) \
		.box(Vector3(0.4, 0.05, 0.26), Vector3(0.0, 0.38, 0.13), Palette.METAL_DARK) \
		.cylinder(0.22, 0.22, 0.04, 9, Vector3(0.0, 0.17, 0.17), Color("#6a2a2a"), Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.22, 0.22, 0.04, 9, Vector3(0.0, -0.17, 0.17), Color("#2c5a3c"), Vector3(HALF_PI, 0.0, 0.0)) \
		.build()


func _bucket(color: Color) -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.34, 0.26, 0.3, 9, Vector3(0.0, 0.15, 0.0), color) \
		.cylinder(0.36, 0.36, 0.03, 9, Vector3(0.0, 0.3, 0.0), color.darkened(0.25)) \
		.cylinder(0.3, 0.3, 0.01, 9, Vector3(0.0, 0.26, 0.0), Color("#9fb6c2")) \
		.build()


func _wet_floor_sign() -> ArrayMesh:
	return ModelKit.new() \
		.box(Vector3(0.34, 0.66, 0.02), Vector3(0.0, 0.32, 0.1), GUIDE, Vector3(0.3, 0.0, 0.0)) \
		.box(Vector3(0.34, 0.66, 0.02), Vector3(0.0, 0.32, -0.1), GUIDE.darkened(0.1), Vector3(-0.3, 0.0, 0.0)) \
		.box(Vector3(0.2, 0.2, 0.024), Vector3(0.0, 0.36, 0.1), Palette.RAIDER_BLACK, Vector3(0.3, 0.0, 0.0)) \
		.build()


# Lettering for a board of the garage's own: `at` is in the board's axes, with
# +X the viewer's left. `from_left` starts the text there instead of centring it.
func _lettering(text: String, letter_height: float, ink: Color, at: Vector3, from_left: bool = false) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = letter_height / 70.0
	label.outline_size = 0
	label.modulate = ink
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	if from_left:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.position = Vector3(at.x, at.y, -at.z)
	label.rotation.y = PI
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label


# Only the neon is powered. The rest is daylight: down through the roof, in at
# each door, and back off the tiles.
func _lights() -> void:
	_neon_lamp = lamp(Vector3(-2.3, 3.5, -1.3), NEON, NEON_ENERGY, 6.0)
	_spot(Vector3(0.7, 4.85, 0.9), Vector3(0.0, 0.0, 0.1), Color(0.86, 0.95, 1.0), {"shadow": true}, 3.4, 9.0, 58.0)
	lamp(Vector3(0.3, 1.0, 5.4), Color(1.0, 0.86, 0.66), 0.7, 7.0)
	lamp(Vector3(0.0, 1.5, -6.2), Color(0.62, 0.92, 0.66), 0.6, 6.0)
	lamp(Vector3(2.9, 2.3, 2.8), Color(0.8, 0.95, 1.0), 0.7, 7.0)


# --- Outside ----------------------------------------------------------------

# Through the exit: the apron, the slip lane, and the highway it joins, with
# its first wreck standing in lane two straight ahead.
func _highway_east() -> void:
	var door := DEPTH * 0.5
	var highway := 5.4 # its centre line; lane two is then dead ahead
	var start := door + 42.0
	var length := 175.0
	var kit := ModelKit.new()
	var kerb := Palette.CONCRETE.lightened(0.1)
	kit.box(Vector3(13.0, 0.05, 6.4), Vector3(0.0, -0.036, door + 3.5), kerb)
	kit.box(Vector3(5.4, 0.04, 38.0), Vector3(0.0, -0.034, door + 6.0 + 19.0), ASPHALT)
	kit.box(Vector3(25.2, 0.04, length), Vector3(highway, -0.03, start + length * 0.5), ASPHALT)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(2.4, 0.03, length), Vector3(highway + side * 13.8, -0.04, start + length * 0.5), Color(0.56, 0.52, 0.45))
		kit.box(Vector3(0.16, 0.012, length), Vector3(highway + side * 10.8, -0.008, start + length * 0.5), LANE_PAINT)
		kit.box(Vector3(0.14, 0.012, length), Vector3(highway + side * 0.16, -0.008, start + length * 0.5), CENTRE_PAINT)
		kit.box(Vector3(0.14, 0.012, 34.0), Vector3(side * 2.4, -0.012, door + 8.0 + 17.0), LANE_PAINT)
		for lane: float in [3.6, 7.2]:
			for dash in 19:
				kit.box(Vector3(0.14, 0.012, 3.0), Vector3(highway + side * lane, -0.008, start + 4.0 + 9.0 * float(dash)), LANE_PAINT)
	# Arrows up the slip lane.
	for i in 3:
		var z := door + 12.0 + 9.0 * float(i)
		kit.box(Vector3(0.22, 0.012, 2.0), Vector3(0.0, -0.012, z), LANE_PAINT)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.22, 0.012, 1.0), Vector3(side * 0.3, -0.012, z + 0.75), LANE_PAINT, Vector3(0.0, -side * 0.7, 0.0))
	# The crash barrier down its right side.
	for post in 12:
		kit.box(Vector3(0.1, 0.7, 0.1), Vector3(3.3, 0.3, door + 9.0 + 3.0 * float(post)), STEEL_SHADE)
	kit.box(Vector3(0.06, 0.3, 34.0), Vector3(3.24, 0.52, door + 8.5 + 17.0), STEEL)
	# Where the highway was never carried on west: boards across the stub.
	for i in 4:
		var x := highway + 1.0 + 3.4 * float(i)
		kit.box(Vector3(2.8, 0.5, 0.08), Vector3(x, 0.9, start + 0.6), Palette.CAR_STRIPE if i % 2 == 0 else Palette.PAPER)
		for leg: float in [-1.1, 1.1]:
			kit.box(Vector3(0.1, 1.2, 0.5), Vector3(x + leg, 0.55, start + 0.6), STEEL_SHADE)
	put_outside(kit.build(), Vector3.ZERO)

	# The gantry over the first lanes.
	var gantry := ModelKit.new()
	var span := start + 44.0
	for x: float in [highway - 14.6, highway + 14.6]:
		gantry.box(Vector3(0.5, 8.2, 0.5), Vector3(x, 4.1, span), STEEL_SHADE)
	gantry.box(Vector3(29.8, 0.5, 0.6), Vector3(highway, 8.2, span), STEEL_SHADE)
	gantry.box(Vector3(29.8, 0.16, 0.16), Vector3(highway, 7.2, span), STEEL_SHADE)
	put_outside(gantry.build(), Vector3.ZERO)
	put_outside(signboard("EAST\nFAIRVIEW  5", {"height": 0.8, "board": SIGN_GREEN, "ink": Color.WHITE}), Vector3(0.2, 6.5, span - 0.4), 180.0)
	put_outside(_mile_post(), Vector3(-3.5, 0.0, door + 7.5), 180.0)

	scenery("wreck", Vector3(0.4, 0.0, start + 21.0), 18.0)
	scenery("wreck", Vector3(highway + 6.2, 0.0, start + 74.0), 70.0)
	scenery("wreck", Vector3(highway - 7.4, 0.0, start + 118.0), -12.0)
	scenery("spire", Vector3(-17.0, 0.0, start + 26.0), 160.0)
	scenery("spire", Vector3(34.0, 0.0, start + 96.0), 205.0)
	for i in 4:
		scenery("deadTree", Vector3(highway - 13.6, 0.0, start + 6.0 + 34.0 * float(i)), 0.0)
		scenery("deadTree", Vector3(highway + 13.6, 0.0, start + 23.0 + 34.0 * float(i)), 180.0)
	scenery("cactus", Vector3(-4.6, 0.0, door + 30.0), 180.0)
	scenery("rockA", Vector3(-9.0, 0.0, door + 20.0), 40.0, 1.2)
	scenery("rockB", Vector3(9.5, 0.0, door + 26.0), 110.0, 1.3)
	scenery("shrub", Vector3(-5.0, 0.0, door + 13.0))
	scenery("shrub", Vector3(5.2, 0.0, door + 17.0), 80.0)
	scenery("shrub", Vector3(-7.5, 0.0, door + 38.0), 30.0, 1.3)
	scenery("rockA", Vector3(-24.0, 0.0, start + 70.0), 200.0, 2.2)


func _mile_post() -> Node3D:
	var node := Node3D.new()
	var post := MeshInstance3D.new()
	post.mesh = ModelKit.new().box(Vector3(0.1, 1.5, 0.08), Vector3(0.0, 0.75, -0.05), STEEL_SHADE).build()
	node.add_child(post)
	var plate := signboard("MILE\n0", {"height": 0.24, "board": SIGN_GREEN, "ink": Color.WHITE})
	plate.position = Vector3(0.0, 1.55, 0.0)
	node.add_child(plate)
	return node


# Through the entry: the last trees of the rainforest, the track the car came
# down, and a vine that has got across the kerb.
func _forest_west() -> void:
	var door := -DEPTH * 0.5
	var forest := "rainforest"
	var kit := ModelKit.new()
	var kerb := Palette.CONCRETE.lightened(0.1)
	kit.box(Vector3(13.0, 0.05, 5.4), Vector3(0.0, -0.036, door - 3.0), kerb)
	kit.box(Vector3(13.4, 0.2, 0.34), Vector3(0.0, 0.0, door - 5.8), kerb.darkened(0.12))
	kit.box(Vector3(DOOR_WIDTH, 0.21, 0.36), Vector3(0.0, -0.09, door - 5.8), kerb.darkened(0.2)) # dropped, for the way in
	# The vine: from the trees, over the kerb, and a hand's width onto the apron.
	var leaf := Color(0.26, 0.5, 0.2)
	var stem: Array[Vector3] = [
		Vector3(-6.4, 0.03, door - 11.5), Vector3(-5.6, 0.04, door - 9.6), Vector3(-4.7, 0.05, door - 8.0), Vector3(-4.4, 0.06, door - 6.5),
		Vector3(-4.0, 0.13, door - 5.8), Vector3(-3.5, 0.03, door - 5.1), Vector3(-3.3, 0.03, door - 4.0), Vector3(-2.6, 0.03, door - 3.1),
		Vector3(-2.5, 0.03, door - 2.0), Vector3(-1.9, 0.03, door - 1.1),
	]
	for i in stem.size() - 1:
		var from := stem[i]
		var to := stem[i + 1]
		var run := to - from
		kit.box(Vector3(0.09, 0.07, Vector2(run.x, run.z).length() + 0.08), (from + to) * 0.5, leaf.darkened(0.25), Vector3(0.0, atan2(run.x, run.z), 0.0))
		kit.blob(0.2, to + Vector3(0.14 if i % 2 == 0 else -0.14, 0.03, 0.0), leaf if i % 2 == 0 else leaf.lightened(0.18), Vector3(1.0, 0.25, 0.7), 0.3, i + 5)
	put_outside(kit.build(), Vector3.ZERO)
	put_outside(GarageProps.road(70.0, 4.4, Color(0.36, 0.25, 0.16)), Vector3(0.0, 0.0, door - 5.9), 180.0)

	scenery("spire", Vector3(-9.5, 0.0, door - 24.0), 30.0, 1.0, forest)
	scenery("spire", Vector3(8.5, 0.0, door - 32.0), 140.0, 1.1, forest)
	scenery("spire", Vector3(-3.5, 0.0, door - 58.0), 220.0, 1.2, forest)
	scenery("deadTree", Vector3(5.2, 0.0, door - 14.0), 0.0, 1.0, forest)
	scenery("deadTree", Vector3(-6.0, 0.0, door - 15.5), 90.0, 1.1, forest)
	scenery("deadTree", Vector3(12.0, 0.0, door - 20.0), 200.0, 1.2, forest)
	scenery("deadTree", Vector3(-14.0, 0.0, door - 16.0), 60.0, 1.0, forest)
	scenery("deadTree", Vector3(4.6, 0.0, door - 40.0), 300.0, 1.3, forest)
	scenery("cactus", Vector3(-6.8, 0.0, door - 10.5), 20.0, 1.0, forest)
	scenery("cactus", Vector3(3.6, 0.0, door - 9.0), 200.0, 0.9, forest)
	scenery("shrub", Vector3(3.2, 0.0, door - 6.6), 0.0, 1.0, forest)
	scenery("shrub", Vector3(-3.4, 0.0, door - 7.2), 120.0, 1.2, forest)
	scenery("shrub", Vector3(-7.5, 0.0, door - 8.4), 240.0, 1.1, forest)
	scenery("rockA", Vector3(7.4, 0.0, door - 9.4), 60.0, 1.0, forest)
