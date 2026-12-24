extends Garage

# The Cutting Shed: an iron engine shed at the mouth of the railway cut, built
# for locomotives and far too big for a car. See design/biomes/rainforest.md,
# section 7.2.
#
# The car stands on a deck of sleepers laid across the rails of the shed's one
# road. The north wall (the car's left) is Sema's whitewash drawing of the War
# Train; the south wall has the breakdown crane, her bench and the still; a
# strangler fig has come through the back wall. The light is daylight falling
# through the broken glass of the roof and two signal lanterns, green ahead of
# the car and red behind it. Nothing here is warm.

const RUST := Color("#8b4b35")
const IRON := Color("#3f3431")
const MOSS := Color("#48663a")
const GLASS := Color("#a4c2b4")
const CINDER := Color("#4c4743")
const CREOSOTE := Color("#3d2e25")
const WHITEWASH := Color("#ece9df")
const FIG_BARK := Color("#9a9080")
const SIGNAL_RED := Color("#ff3423")
const SIGNAL_GREEN := Color("#2bea8c")
const DAYLIGHT := Color(0.76, 0.92, 0.85)
const FLAGS: Array[Color] = [Color("#d8362a"), Color("#e9e4d4"), Color("#2f9e62"), Color("#e2b93a"), Color("#3b62a8")]

const WIDTH := 13.0
const DEPTH := 34.0
const HEIGHT := 11.0
const DOOR := Vector2(5.0, 6.4)
const DECK_TOP := 0.24
const DECK_LENGTH := 6.44
const BAY := DEPTH / 6.0 # between one iron column and the next
const CHORD := 8.9 # the underside of the roof trusses
const SUN_YAW := 62.0
const SUN_ELEVATION := 63.0
# Panes gone from the roof, in X and Z.
const BROKEN_PANES: Array[Rect2] = [
	Rect2(3.2, 1.6, 2.2, 2.6), Rect2(2.0, -6.6, 2.2, 2.6), Rect2(4.1, 8.0, 2.2, 2.6), Rect2(-1.2, 4.0, 2.2, 1.3),
	Rect2(0.5, -12.4, 2.2, 2.6), Rect2(-3.6, -3.2, 2.2, 2.6), Rect2(5.0, -1.6, 1.1, 2.6), Rect2(-5.6, 10.0, 2.2, 2.6),
	Rect2(1.4, 13.0, 2.2, 1.3), Rect2(-2.2, -15.0, 2.2, 2.6), Rect2(3.4, -11.0, 1.1, 1.3), Rect2(-4.9, -9.4, 1.1, 2.6),
]

var _handwheel: Node3D
var _hook: Node3D
var _cranking: Tween


func _build() -> void:
	camera_home = {"yaw_deg": 34.0, "tilt_deg": 8.0, "distance": 9.4}
	camera_limits = {"min_distance": 7.4, "max_distance": 10.4, "min_tilt_deg": 2.0, "max_tilt_deg": 42.0}
	car_ramp = 9.0

	# A high sun on the car's right, so what comes through the roof falls
	# across the shed and onto the painted wall.
	outside("", {"sun_yaw_deg": SUN_YAW, "sun_elevation_deg": SUN_ELEVATION})
	sun.light_color = DAYLIGHT
	sun.light_energy *= 1.15
	ambience(Color(0.22, 0.28, 0.27))
	# The cut runs a long way before the haze takes it.
	environment.fog_depth_begin = 60.0
	environment.fog_depth_end = 240.0
	shell(WIDTH, DEPTH, HEIGHT, {
		"wall": RUST, "dado": MOSS, "dado_height": 1.9, "style": "corrugated", "trim": IRON,
		"floor": CINDER, "floor_style": "slabs",
		"roof": Garage.glow(GLASS, 0.3), "roof_style": "panels", "rafters": IRON, "skylights": BROKEN_PANES,
		"doors": {"front": {"width": DOOR.x, "height": DOOR.y}, "back": {"width": DOOR.x, "height": DOOR.y}},
		"windows": {
			# Sheets gone from the iron, and the hole the fig made.
			"right": [{"at": 9.0, "width": 0.84, "height": 3.4, "sill": 6.2}, {"at": 22.6, "width": 1.26, "height": 2.4, "sill": 7.6}],
			"left": [{"at": 14.6, "width": 0.84, "height": 2.0, "sill": 8.4}],
			"back": [{"at": 11.0, "width": 1.7, "height": 2.4, "sill": 7.5}],
		},
	})
	_iron_frame()
	_road_and_deck()
	park_at(Vector3(0.0, DECK_TOP, 0.0))
	_daylight()
	_signal_lamps()

	_the_train(walls["left"])
	_south_wall(walls["right"])
	_fig(walls["back"])
	walls["front"].mount(signboard("ROAD 1", {"height": 0.5, "board": IRON, "ink": WHITEWASH}), WIDTH * 0.5, DOOR.y + 1.0, 0.05)
	_bunting()
	_the_cut()
	_plains_behind()


func stage_changed(stage: String) -> void:
	if _handwheel == null:
		return
	if _cranking != null:
		_cranking.kill()
	if stage == "paying":
		# The breakdown crane takes the weight as the weapons come off.
		_cranking = create_tween().set_parallel(true)
		_cranking.tween_property(_handwheel, "rotation:z", _handwheel.rotation.z + TAU * 4.0, 3.4).set_trans(Tween.TRANS_SINE)
		_cranking.tween_property(_hook, "position:y", 0.9, 3.4).set_trans(Tween.TRANS_SINE)
	elif stage == "leaving":
		_cranking = create_tween()
		_cranking.tween_property(_hook, "position:y", 0.0, 1.2).set_trans(Tween.TRANS_SINE)


# --- The building -------------------------------------------------------

# Riveted columns down both walls and a truss across the shed on each pair.
func _iron_frame() -> void:
	for i in 7:
		var along := clampf(BAY * float(i), 0.3, DEPTH - 0.3)
		walls["left"].mount(_column(), along, 0.0, 0.2)
		walls["right"].mount(_column(), DEPTH - along, 0.0, 0.2)
		put(_truss(), Vector3(0.0, CHORD, -DEPTH * 0.5 + along))
	# Moss where the floor meets the iron, and ferns in the damp corner.
	var creep := ModelKit.new()
	for i in 44:
		var side := -1.0 if i % 2 == 0 else 1.0
		var reach := 0.25 + 0.7 * SimMath.hash2(i, 3)
		creep.box(Vector3(reach, 0.012, 0.9 + 1.6 * SimMath.hash2(i, 5)), Vector3(side * (WIDTH * 0.5 - reach * 0.5), 0.006, -DEPTH * 0.5 + DEPTH * SimMath.hash2(i, 7)), MOSS.darkened(0.25 * SimMath.hash2(i, 9)))
	put(creep.build(), Vector3.ZERO)
	for wall_name: String in ["left", "right", "back", "front"]:
		var wall_node: GarageWall = walls[wall_name]
		var climb := ModelKit.new()
		for sheet in int(wall_node.length / 0.42):
			var u := 0.21 + 0.42 * float(sheet)
			var pick := sheet * 7 + wall_name.length() * 131
			if (wall_name == "back" or wall_name == "front") and absf(u - WIDTH * 0.5) < DOOR.x * 0.5 + 0.2:
				continue
			# Higher in patches, as it grows, and thin where the iron runs dry.
			var patch := 0.5 + 0.5 * sin(u * 0.9 + float(wall_name.length())) * sin(u * 0.37 + 1.0)
			# The painted wall she keeps scraped; the rest she lets go.
			var reach := (0.35 if wall_name == "left" else 1.4) * patch * patch + 0.3 * SimMath.hash2(pick, 3)
			climb.box(Vector3(0.4, reach, 0.03), Vector3(-u, 1.9 + reach * 0.5, 0.015 + 0.02 * float(sheet % 2)), MOSS.lerp(RUST, 0.3 + 0.4 * SimMath.hash2(pick, 7)))
		wall_node.mount(climb.build(), 0.0, 0.0, 0.03)
	var fern: Mesh = BiomeProps.meshes_for("rainforest")["shrub"]
	for at: Vector3 in [Vector3(-5.6, 0.0, -15.6), Vector3(-4.3, 0.0, -16.2), Vector3(-5.9, 0.0, -13.4), Vector3(5.7, 0.0, 15.9), Vector3(-5.8, 0.0, 16.0)]:
		put(fern, at, at.x * 71.0, 1.2 + 0.3 * sin(at.z))


# An I-section column with its base plate, a line of rivets and the bracket
# that takes the truss. Wall; its origin is at the floor.
func _column() -> ArrayMesh:
	var kit := ModelKit.new()
	var iron := RUST.darkened(0.42)
	kit.box(Vector3(0.36, CHORD, 0.08), Vector3(0.0, CHORD * 0.5, 0.17), iron)
	kit.box(Vector3(0.36, CHORD, 0.08), Vector3(0.0, CHORD * 0.5, -0.17), iron)
	kit.box(Vector3(0.08, CHORD, 0.3), Vector3(0.0, CHORD * 0.5, 0.0), iron.lightened(0.08))
	kit.box(Vector3(0.62, 0.08, 0.6), Vector3(0.0, 0.04, 0.0), IRON)
	kit.box(Vector3(0.36, 1.9, 0.085), Vector3(0.0, 0.95, 0.17), MOSS.darkened(0.2))
	for rivet in 22:
		var y := 2.1 + 0.3 * float(rivet)
		for x: float in [-0.12, 0.12]:
			kit.box(Vector3(0.045, 0.045, 0.02), Vector3(x, y, 0.22), iron.lightened(0.25))
	kit.box(Vector3(0.1, 1.5, 0.1), Vector3(0.0, CHORD - 0.6, 0.72), iron, Vector3(0.75, 0.0, 0.0))
	return kit.build()


# A girder across the shed: two chords and the bracing between them. Its
# origin is the middle of its lower chord.
func _truss() -> ArrayMesh:
	var kit := ModelKit.new()
	var rise := HEIGHT - CHORD - 0.2
	var span := WIDTH - 0.3
	kit.box(Vector3(span, 0.2, 0.16), Vector3.ZERO, IRON)
	kit.box(Vector3(span, 0.16, 0.16), Vector3(0.0, rise, 0.0), IRON)
	var panels := 8
	for i in panels:
		var from := -span * 0.5 + span * float(i) / float(panels)
		var to := from + span / float(panels)
		kit.box(Vector3(0.1, rise, 0.1), Vector3(from, rise * 0.5, 0.0), IRON.lightened(0.06))
		var low := Vector2(from, 0.0) if i < panels / 2 else Vector2(to, 0.0)
		var high := Vector2(to, rise) if i < panels / 2 else Vector2(from, rise)
		_bar(kit, low, high, 0.08, IRON.lightened(0.1), 0.0, 0.08)
	kit.box(Vector3(0.1, rise, 0.1), Vector3(span * 0.5, rise * 0.5, 0.0), IRON.lightened(0.06))
	return kit.build()


# The one road: rails let into the floor, and the sleepers laid across them
# for the car to stand on.
func _road_and_deck() -> void:
	put(GarageProps.rail_track(DEPTH + 1.0, Palette.METAL.lightened(0.12), CREOSOTE), Vector3(0.0, -0.1, -DEPTH * 0.5 - 0.5))
	put(ModelKit.new().box(Vector3(1.3, 0.008, DEPTH), Vector3(0.0, 0.004, 0.0), CINDER.darkened(0.3)).build(), Vector3.ZERO)
	var deck := ModelKit.new()
	var count := 14
	for i in count:
		var z := -DECK_LENGTH * 0.5 + DECK_LENGTH * (float(i) + 0.5) / float(count)
		var tone := CREOSOTE.lightened(0.14 * SimMath.hash2(i, 3)) if i % 3 != 0 else CREOSOTE.darkened(0.2)
		deck.box(Vector3(3.0 + 0.16 * (SimMath.hash2(i, 5) - 0.5), 0.2, DECK_LENGTH / float(count) - 0.03), Vector3((SimMath.hash2(i, 7) - 0.5) * 0.12, DECK_TOP - 0.1, z), tone)
		# The bolt plates where a rail once sat.
		for x: float in [-0.8, 0.8]:
			deck.box(Vector3(0.22, 0.01, 0.16), Vector3(x + (SimMath.hash2(i, 9) - 0.5) * 0.1, DECK_TOP + 0.005, z), Palette.METAL_DARK.lightened(0.1))
	# Two sleepers up to it at each end, one under each wheel.
	var slope := atan2(DECK_TOP - 0.04, 1.7)
	for end: float in [-1.0, 1.0]:
		for x: float in [-0.8, 0.8]:
			deck.box(Vector3(0.5, 0.14, 1.76), Vector3(x, DECK_TOP * 0.5 - 0.05, end * (DECK_LENGTH * 0.5 + 0.85)), CREOSOTE.lightened(0.1), Vector3(end * slope, 0.0, 0.0))
	put(deck.build(), Vector3.ZERO)
	put(GarageProps.oil_stain(0.6, 4), Vector3(2.4, 0.0, 1.2))
	put(GarageProps.oil_stain(0.5, 7), Vector3(-2.3, 0.0, -2.9))
	put(GarageProps.oil_stain(0.7, 2), Vector3(0.3, 0.0, 6.4))


# What comes through the broken roof: a shaft of grey-green light from every
# missing pane, hung with dust, and a puddle where it lands.
func _daylight() -> void:
	var yaw := deg_to_rad(SUN_YAW)
	var elevation := deg_to_rad(SUN_ELEVATION)
	var to_sun := Vector3(sin(yaw) * cos(elevation), sin(elevation), cos(yaw) * cos(elevation))
	var half_width := WIDTH * 0.5 - 0.2
	for i in BROKEN_PANES.size():
		var pane := BROKEN_PANES[i]
		var top := Vector3(pane.position.x + pane.size.x * 0.5, HEIGHT, pane.position.y + pane.size.y * 0.5)
		# How far down the shaft goes before it meets the floor or a side wall.
		var run := HEIGHT / to_sun.y
		if to_sun.x > 0.0:
			run = minf(run, (top.x + half_width) / to_sun.x)
		var foot := top - to_sun * run
		var across := (pane.size.x + pane.size.y) * 0.36
		# Three thin sheets of lit dust, not a block of it: the camera can stand
		# inside a shaft and still see the car.
		var sheets := ModelKit.new()
		for sheet in 3:
			sheets.box(Vector3(across, run, 0.02), Vector3(0.0, 0.0, across * 0.3 * float(sheet - 1)), Garage.glow(DAYLIGHT.darkened(0.25), 0.1))
		var shaft := MeshInstance3D.new()
		shaft.mesh = sheets.build()
		shaft.material_override = interior
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shaft)
		var up := Garage.to_godot(to_sun)
		var level := up.cross(Vector3.UP).normalized()
		shaft.transform = Transform3D(Basis(level, up, level.cross(up)), Garage.to_godot((top + foot) * 0.5))
		shaft.set_instance_shader_parameter(&"cutaway", 0.94)
		if foot.y < 0.05 and i % 2 == 0:
			put(ModelKit.new().cylinder(across * 1.5, across * 1.5, 0.006, 9, Vector3(0.0, 0.003, 0.0), Garage.glow(Color(0.55, 0.7, 0.66), 0.22)).build(), Vector3(foot.x + 0.4, 0.0, foot.z - 0.3))
	# Daylight coming in at the two doors.
	lamp(Vector3(0.0, 3.2, DEPTH * 0.5 - 3.0), DAYLIGHT, 1.2, 15.0)
	lamp(Vector3(0.0, 3.2, -DEPTH * 0.5 + 3.0), DAYLIGHT, 0.8, 13.0)


# The only lamps: a green lantern ahead of the car and a red one behind it, on
# posts at the corners of the deck.
func _signal_lamps() -> void:
	var posts := {Vector3(-2.0, 0.0, DECK_LENGTH * 0.5 + 0.5): SIGNAL_GREEN, Vector3(2.0, 0.0, -DECK_LENGTH * 0.5 - 0.5): SIGNAL_RED}
	for at: Vector3 in posts:
		var color: Color = posts[at]
		var lit := Garage.glow(color, 0.95)
		put(ModelKit.new() \
			.cylinder(0.07, 0.09, 1.7, 6, Vector3(0.0, 0.85, 0.0), IRON) \
			.cylinder(0.4, 0.46, 0.06, 8, Vector3(0.0, 0.03, 0.0), IRON) \
			.box(Vector3(0.28, 0.36, 0.28), Vector3(0.0, 1.9, 0.0), Palette.METAL_DARK) \
			.cylinder(0.2, 0.3, 0.1, 6, Vector3(0.0, 2.13, 0.0), Palette.METAL_DARK) \
			.box(Vector3(0.02, 0.2, 0.2), Vector3(0.0, 2.25, 0.0), Palette.METAL) \
			.cylinder(0.24, 0.24, 0.3, 10, Vector3(0.0, 1.9, 0.0), lit, Vector3(GarageProps.HALF_PI, 0.0, 0.0)) \
			.cylinder(0.24, 0.24, 0.3, 10, Vector3(0.0, 1.9, 0.0), lit, Vector3(0.0, 0.0, GarageProps.HALF_PI)) \
			.build(), at)
		lamp(at + Vector3(0.0, 1.9, 0.0) - Vector3(at.x, 0.0, at.z).normalized() * 0.3, color, 1.9, 7.5)


# --- The north wall: the Train ------------------------------------------

# The War Train in whitewash, life size, nose to the west: locomotive, tanker,
# gun car, flatbed and caboose, the crew at their posts and Sema's notes on
# each. Drawn in the wall's own metres: along it, and up.
func _the_train(wall_node: GarageWall) -> void:
	var paint := Garage.glow(WHITEWASH, 0.16)
	var red := Garage.glow(SIGNAL_RED.darkened(0.1), 0.3)
	var kit := ModelKit.new()
	var rail := 0.42
	_bar(kit, Vector2(0.4, rail), Vector2(DEPTH - 0.4, rail), 0.07, paint)

	# Locomotive, 1.0 to 10.6.
	_shape(kit, [Vector2(1.0, rail + 0.1), Vector2(2.0, rail + 1.05), Vector2(2.0, rail + 0.1)], 0.07, paint, true)
	_box(kit, Vector2(2.0, 1.55), Vector2(7.3, 3.35), 0.08, paint)
	for band: float in [3.3, 4.6, 5.9]:
		_bar(kit, Vector2(band, 1.55), Vector2(band, 3.35), 0.05, paint)
	_shape(kit, [Vector2(2.35, 3.35), Vector2(2.35, 4.3), Vector2(2.15, 4.55), Vector2(3.15, 4.55), Vector2(2.95, 4.3), Vector2(2.95, 3.35)], 0.07, paint)
	_shape(kit, [Vector2(4.2, 3.35), Vector2(4.3, 3.85), Vector2(4.9, 3.85), Vector2(5.0, 3.35)], 0.06, paint)
	_box(kit, Vector2(7.3, 1.55), Vector2(9.5, 4.2), 0.08, paint)
	_box(kit, Vector2(7.7, 3.0), Vector2(8.8, 3.8), 0.06, paint)
	_bar(kit, Vector2(7.0, 4.28), Vector2(9.8, 4.28), 0.09, paint)
	_bar(kit, Vector2(1.8, 1.5), Vector2(9.5, 1.5), 0.07, paint)
	for wheel: float in [4.7, 6.5, 8.3]:
		_ring(kit, Vector2(wheel, rail + 0.84), 0.8, 0.08, paint, 4)
	_bar(kit, Vector2(4.7, rail + 0.5), Vector2(8.3, rail + 0.5), 0.07, paint)
	for wheel: float in [2.5, 3.4]:
		_ring(kit, Vector2(wheel, rail + 0.46), 0.42, 0.07, paint, 0)
	# Her smoke, blowing back along the train.
	for puff in 5:
		_ring(kit, Vector2(3.1 + 1.15 * float(puff), 5.2 + 0.3 * float(puff) + 0.2 * sin(float(puff) * 2.0)), 0.3 + 0.1 * float(puff), 0.05, paint, 0)
	# The gun on the cab roof, and the whistle, ringed in red.
	_bar(kit, Vector2(8.6, 4.35), Vector2(7.2, 5.25), 0.11, paint)
	_box(kit, Vector2(8.3, 4.3), Vector2(9.2, 4.7), 0.06, paint)
	_shape(kit, [Vector2(5.7, 3.35), Vector2(5.7, 3.8), Vector2(5.55, 3.95), Vector2(5.85, 3.95), Vector2(5.7, 3.8)], 0.05, paint)
	_ring(kit, Vector2(5.7, 3.72), 0.52, 0.07, red, 0)
	_bar(kit, Vector2(6.1, 4.1), Vector2(6.7, 4.75), 0.06, red)

	# Tanker, 11.2 to 17.0.
	_shape(kit, [Vector2(11.6, 1.55), Vector2(11.2, 2.1), Vector2(11.2, 2.9), Vector2(11.6, 3.45), Vector2(16.6, 3.45), Vector2(17.0, 2.9), Vector2(17.0, 2.1), Vector2(16.6, 1.55)], 0.08, paint, true)
	_box(kit, Vector2(13.7, 3.45), Vector2(14.5, 3.8), 0.06, paint)
	for rung in 6:
		_bar(kit, Vector2(15.6, 1.7 + 0.3 * float(rung)), Vector2(16.0, 1.7 + 0.3 * float(rung)), 0.04, paint)
	_car_wheels(kit, 11.2, 17.0, rail, paint)
	_crew(kit, Vector2(12.6, 3.45), 1.0, true, paint, red)

	# Gun car, 17.7 to 23.6: the turret and its three gunners. The third is
	# the left-hander.
	_box(kit, Vector2(17.7, 1.5), Vector2(23.6, 2.5), 0.08, paint)
	for bag in 11:
		_bar(kit, Vector2(17.9 + 0.52 * float(bag), 2.5), Vector2(18.3 + 0.52 * float(bag), 2.5), 0.16, paint)
	_shape(kit, [Vector2(19.9, 2.6), Vector2(20.0, 3.3), Vector2(20.5, 3.65), Vector2(21.1, 3.65), Vector2(21.6, 3.3), Vector2(21.7, 2.6)], 0.08, paint)
	_bar(kit, Vector2(20.5, 3.4), Vector2(18.9, 4.3), 0.12, paint)
	_car_wheels(kit, 17.7, 23.6, rail, paint)
	_crew(kit, Vector2(18.5, 2.6), -1.0, false, paint, red)
	_crew(kit, Vector2(22.3, 2.6), -1.0, false, paint, red)
	_crew(kit, Vector2(23.1, 2.6), 1.0, false, paint, red, true)

	# Flatbed, 24.3 to 29.7: the throwers.
	_box(kit, Vector2(24.3, 1.5), Vector2(29.7, 1.85), 0.08, paint)
	for stake: float in [24.4, 27.0, 29.6]:
		_bar(kit, Vector2(stake, 1.85), Vector2(stake, 2.7), 0.06, paint)
	_box(kit, Vector2(27.6, 1.85), Vector2(28.5, 2.5), 0.06, paint)
	_car_wheels(kit, 24.3, 29.7, rail, paint)
	_crew(kit, Vector2(25.2, 1.85), -1.0, true, paint, red)
	_crew(kit, Vector2(26.3, 1.85), 1.0, true, paint, red)
	_crew(kit, Vector2(29.0, 1.85), -1.0, true, paint, red)

	# Caboose, 30.2 to 33.6, with its tail lamp.
	_box(kit, Vector2(30.2, 1.5), Vector2(33.2, 3.5), 0.08, paint)
	_box(kit, Vector2(31.1, 3.5), Vector2(32.3, 4.05), 0.06, paint)
	_box(kit, Vector2(30.6, 2.5), Vector2(31.3, 3.1), 0.05, paint)
	_bar(kit, Vector2(33.2, 2.3), Vector2(33.65, 2.3), 0.05, paint)
	_bar(kit, Vector2(33.65, 1.5), Vector2(33.65, 2.3), 0.05, paint)
	_ring(kit, Vector2(33.45, 2.75), 0.16, 0.09, red, 0)
	_car_wheels(kit, 30.2, 33.4, rail, paint)
	for coupling: float in [10.6, 17.0, 23.6, 29.7]:
		_bar(kit, Vector2(coupling - 0.1, 1.3), Vector2(coupling + 0.75, 1.3), 0.07, paint)
	wall_node.mount(kit.build(), 0.0, 0.0, 0.05)
	# The sounder, on the column between the locomotive and the tanker, its wire
	# going up to the roof, and the last driver's goggles on a nail beside it.
	wall_node.mount(_sounder(), BAY * 2.0, 1.5, 0.42)
	wall_node.mount(_goggles(), BAY * 2.0 + 0.48, 1.62, 0.03)

	# Her notes, in a quick hand.
	var notes := {
		Vector2(6.9, 5.05): "THIS", Vector2(8.3, 5.75): "GUN: 1.9 s. KEEP MOVING",
		Vector2(14.3, 4.5): "BOTTLES. R. ARM\n40 m. MISSES LONG", Vector2(19.3, 4.85): "4 SHOTS,\nTHEN HE LOOKS",
		Vector2(22.9, 4.5): "L.H.!\n1 IN 3 WIDE", Vector2(26.6, 3.9): "WRENCHES. 32 m\nNEVER THE SAME ARM TWICE",
		Vector2(31.7, 4.6): "IF YOU SEE THIS\nSHE IS PAST",
	}
	for at: Vector2 in notes:
		wall_node.mount(_note(notes[at], 0.2), at.x, at.y, 0.07)


# A bogie's worth of small wheels under each end of a car.
func _car_wheels(kit: ModelKit, from: float, to: float, rail: float, paint: Color) -> void:
	for wheel: float in [from + 0.7, from + 1.55, to - 1.55, to - 0.7]:
		_ring(kit, Vector2(wheel, rail + 0.42), 0.38, 0.07, paint, 0)
	_bar(kit, Vector2(from, 1.3), Vector2(to, 1.3), 0.06, paint)


# One of the crew, standing at `feet`: a head, a body, two legs and two arms,
# the working arm thrown up toward `facing`. `special` is the left-hander,
# whose arm she drew twice as long and went over in red.
func _crew(kit: ModelKit, feet: Vector2, facing: float, throwing: bool, paint: Color, red: Color, special: bool = false) -> void:
	var hip := feet + Vector2(0.0, 0.75)
	var neck := feet + Vector2(0.0, 1.35)
	_bar(kit, feet + Vector2(-0.2, 0.0), hip, 0.06, paint)
	_bar(kit, feet + Vector2(0.2, 0.0), hip, 0.06, paint)
	_bar(kit, hip, neck, 0.07, paint)
	_ring(kit, neck + Vector2(0.0, 0.24), 0.17, 0.06, paint, 0)
	_bar(kit, neck + Vector2(0.0, -0.05), neck + Vector2(-facing * 0.35, -0.45), 0.05, paint)
	var reach := 0.95 if special else 0.6
	var hand := neck + Vector2(facing * reach * 0.75, reach * (0.7 if throwing or special else 0.05))
	_bar(kit, neck + Vector2(0.0, -0.05), hand, 0.09 if special else 0.05, red if special else paint)
	if throwing:
		_bar(kit, hand, hand + Vector2(facing * 0.1, 0.24), 0.09, red)
	elif not special:
		_bar(kit, hand, hand + Vector2(facing * 0.45, 0.02), 0.08, paint)


# --- Drawing on a wall --------------------------------------------------
# A wall-mounted mesh has its +X to the viewer's left, so these take points in
# the wall's own metres (along it left to right, and up) and turn them round.

# A straight stroke from one point to another.
func _bar(kit: ModelKit, from: Vector2, to: Vector2, width: float, color: Color, out: float = 0.0, depth: float = 0.012) -> void:
	var a := Vector2(-from.x, from.y)
	var b := Vector2(-to.x, to.y)
	var middle := (a + b) * 0.5
	kit.box(Vector3(a.distance_to(b) + width * 0.6, width, depth), Vector3(middle.x, middle.y, out + depth * 0.5), color, Vector3(0.0, 0.0, -atan2(b.y - a.y, b.x - a.x)))


func _shape(kit: ModelKit, points: Array, width: float, color: Color, closed: bool = false, out: float = 0.0, depth: float = 0.012) -> void:
	for i in points.size() - (0 if closed else 1):
		_bar(kit, points[i], points[(i + 1) % points.size()], width, color, out, depth)


func _box(kit: ModelKit, low: Vector2, high: Vector2, width: float, color: Color) -> void:
	_shape(kit, [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)], width, color, true)


# A circle in strokes, with `spokes` across it.
func _ring(kit: ModelKit, centre: Vector2, radius: float, width: float, color: Color, spokes: int) -> void:
	var sides := 12 if radius > 0.3 else 8
	var points: Array = []
	for i in sides:
		var around := float(i) / float(sides) * TAU
		points.append(centre + Vector2(cos(around), sin(around)) * radius)
	_shape(kit, points, width, color, true)
	for spoke in spokes / 2:
		var around := float(spoke) / float(spokes) * TAU + 0.3
		_bar(kit, centre - Vector2(cos(around), sin(around)) * radius, centre + Vector2(cos(around), sin(around)) * radius, width * 0.7, color)


# Words written on a wall, their letters `height` metres tall.
func _note(text: String, height: float, ink: Color = WHITEWASH) -> Node3D:
	var node := Node3D.new()
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = height / 70.0
	label.outline_size = 0
	label.modulate = ink
	label.shaded = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.line_spacing = -14.0
	label.rotation.y = PI
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(label)
	return node


# --- The south wall and the back ----------------------------------------

# The car's right. From the front door: her bench of lamp parts and the board
# of times, the breakdown crane on its own two lengths of rail, and at the
# back the stacked sleepers and the boiler she made into a still.
func _south_wall(wall_node: GarageWall) -> void:
	wall_node.mount(_lamp_bench(), 3.9, 0.0, 0.42)
	wall_node.mount(GarageProps.shelf(1.5, 2.2, 4, 6), 6.4, 0.0, 0.3)
	wall_node.mount(signboard("LAST PASS   06:12\nBEST GAP   +19 MIN\nWORST GAP   -4 MIN", {"height": 0.17, "board": Color("#22282a"), "ink": WHITEWASH}), 3.9, 2.75, 0.04)
	wall_node.mount(GarageProps.stool(CREOSOTE.lightened(0.2)), 2.6, 0.0, 1.2, 40.0)
	wall_node.mount(_crane(), DEPTH * 0.5 + 1.5, 0.0, 1.15)
	wall_node.mount(_sleeper_stack(5, 4), 29.2, 0.0, 0.75)
	wall_node.mount(_sleeper_stack(3, 3), 26.2, 0.0, 0.62)
	wall_node.mount(_still(), 31.6, 0.0, 0.0)


# A bench of lantern parts: lenses, burners, a lantern in pieces. 0.72 deep.
func _lamp_bench() -> ArrayMesh:
	var kit := ModelKit.new()
	var length := 2.8
	kit.box(Vector3(length, 0.09, 0.72), Vector3(0.0, 0.9, 0.0), CREOSOTE.lightened(0.25))
	kit.box(Vector3(length - 0.1, 0.05, 0.6), Vector3(0.0, 0.32, 0.0), CREOSOTE)
	for x: float in [-length * 0.5 + 0.08, length * 0.5 - 0.08]:
		for z: float in [-0.28, 0.28]:
			kit.box(Vector3(0.09, 0.86, 0.09), Vector3(x, 0.43, z), IRON)
	var lenses: Array[Color] = [SIGNAL_RED, SIGNAL_GREEN, Color("#f2b53a"), SIGNAL_GREEN, SIGNAL_RED, Color("#e8f1f0")]
	for i in lenses.size():
		var x := -1.15 + 0.46 * float(i)
		kit.cylinder(0.2, 0.2, 0.05, 9, Vector3(x, 1.0 + 0.1 * float(i % 2), 0.05 * float(i % 3)), Garage.glow(lenses[i], 0.45), Vector3(1.2 if i % 2 == 0 else GarageProps.HALF_PI, 0.3 * float(i), 0.0))
	kit.box(Vector3(0.26, 0.34, 0.26), Vector3(1.05, 1.12, -0.12), Palette.METAL_DARK)
	kit.cylinder(0.2, 0.28, 0.1, 6, Vector3(1.05, 1.34, -0.12), Palette.METAL_DARK)
	kit.cylinder(0.16, 0.16, 0.14, 7, Vector3(-0.3, 1.02, -0.22), Palette.METAL)
	kit.box(Vector3(0.4, 0.03, 0.06), Vector3(0.45, 0.96, 0.2), Palette.METAL, Vector3(0.0, 0.5, 0.0))
	kit.cylinder(0.3, 0.3, 0.4, 8, Vector3(-0.9, 0.55, 0.0), Color("#35556b"))
	kit.box(Vector3(0.5, 0.36, 0.44), Vector3(0.7, 0.53, 0.0), RUST)
	return kit.build()


# The hand-cranked breakdown crane on its wagon, on two lengths of rail of its
# own. It faces +Z, its jib out over the road; the origin is the floor under
# the middle of the wagon.
func _crane() -> Node3D:
	var node := Node3D.new()
	var kit := ModelKit.new()
	var yellow := Color("#b8892c")
	for z: float in [-0.72, 0.72]:
		kit.box(Vector3(5.0, 0.1, 0.09), Vector3(0.0, 0.11, z), Palette.METAL)
	for tie in 7:
		kit.box(Vector3(0.26, 0.07, 1.9), Vector3(-2.1 + 0.7 * float(tie), 0.035, 0.0), CREOSOTE)
	for x: float in [-1.15, 1.15]:
		for z: float in [-0.72, 0.72]:
			kit.cylinder(0.72, 0.72, 0.12, 10, Vector3(x, 0.52, z), IRON.lightened(0.15), Vector3(GarageProps.HALF_PI, 0.0, 0.0))
		kit.box(Vector3(0.2, 0.2, 0.2), Vector3(x * 1.6, 0.95, 0.0), IRON)
	kit.box(Vector3(3.5, 0.26, 1.7), Vector3(0.0, 0.98, 0.0), RUST.darkened(0.25))
	kit.box(Vector3(3.5, 0.06, 1.74), Vector3(0.0, 1.14, 0.0), CREOSOTE.lightened(0.15))
	# The post, its stays, the gear case and the weight at the back.
	kit.box(Vector3(0.3, 2.3, 0.3), Vector3(0.0, 2.3, 0.2), yellow.darkened(0.2))
	kit.box(Vector3(1.1, 0.8, 0.7), Vector3(0.0, 1.57, -0.45), IRON.lightened(0.1))
	kit.box(Vector3(0.9, 0.5, 0.5), Vector3(0.0, 1.42, -0.62), Palette.METAL_DARK)
	_strut(kit, Vector3(-0.6, 1.2, -0.7), Vector3(0.0, 3.4, 0.2), 0.08, IRON)
	_strut(kit, Vector3(0.6, 1.2, -0.7), Vector3(0.0, 3.4, 0.2), 0.08, IRON)
	# The jib: two rails and the lacing between them, and the stay back from its head.
	var foot := Vector3(0.0, 2.0, 0.4)
	var head := Vector3(0.0, 4.75, 4.2)
	for x: float in [-0.16, 0.16]:
		_strut(kit, foot + Vector3(x * 1.6, 0.0, 0.0), head + Vector3(x * 0.6, 0.0, 0.0), 0.09, yellow)
	for lace in 9:
		var share := (float(lace) + 0.5) / 9.0
		var at := foot.lerp(head, share)
		kit.box(Vector3(0.5 - 0.3 * share, 0.05, 0.05), at, yellow.darkened(0.15))
	_strut(kit, Vector3(0.0, 3.4, 0.2), head, 0.035, Palette.METAL)
	kit.cylinder(0.3, 0.3, 0.1, 8, head, Palette.METAL_DARK, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	kit.box(Vector3(0.5, 0.1, 0.1), Vector3(0.75, 1.6, -0.1), Palette.METAL_DARK)
	kit.box(Vector3(0.6, 0.05, 0.12), Vector3(0.0, 1.2, 0.86), Palette.RAIDER_YELLOW.darkened(0.25))
	var body := MeshInstance3D.new()
	body.mesh = kit.build()
	node.add_child(body)

	# The handwheel she winds it by, on the side of the gear case.
	_handwheel = Node3D.new()
	_handwheel.position = Garage.to_godot(Vector3(0.98, 1.6, 0.0))
	var wheel := ModelKit.new()
	for i in 10:
		var around := float(i) / 10.0 * TAU
		wheel.box(Vector3(0.3, 0.06, 0.06), Vector3(cos(around) * 0.45, sin(around) * 0.45, 0.0), Palette.METAL, Vector3(0.0, 0.0, -(around + GarageProps.HALF_PI)))
	for spoke in 3:
		wheel.box(Vector3(0.9, 0.05, 0.05), Vector3.ZERO, Palette.METAL_DARK, Vector3(0.0, 0.0, float(spoke) / 3.0 * PI))
	wheel.cylinder(0.07, 0.07, 0.22, 6, Vector3(0.42, 0.0, 0.12), CREOSOTE.lightened(0.3), Vector3(GarageProps.HALF_PI, 0.0, 0.0))
	var turning := MeshInstance3D.new()
	turning.mesh = wheel.build()
	_handwheel.add_child(turning)
	node.add_child(_handwheel)

	# The chain and hook off the head of the jib.
	_hook = Node3D.new()
	var chain := ModelKit.new()
	for link in 14:
		chain.box(Vector3(0.06, 0.12, 0.025) if link % 2 == 0 else Vector3(0.025, 0.12, 0.06), head + Vector3(0.0, -0.22 - 0.13 * float(link), 0.0), Palette.METAL)
	chain.box(Vector3(0.16, 0.2, 0.12), head + Vector3(0.0, -2.12, 0.0), Palette.METAL_DARK)
	chain.box(Vector3(0.05, 0.05, 0.26), head + Vector3(0.0, -2.3, -0.06), Palette.RAIDER_YELLOW.darkened(0.2))
	var hanging := MeshInstance3D.new()
	hanging.mesh = chain.build()
	_hook.add_child(hanging)
	node.add_child(_hook)
	return node


# A straight bar between two points in a prop's own space.
func _strut(kit: ModelKit, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	var along := to - from
	var flat := Vector2(along.x, along.z).length()
	kit.box(Vector3(thick, along.length(), thick), (from + to) * 0.5, color, Vector3(atan2(flat, along.y), atan2(along.x, along.z), 0.0))


# Sleepers stacked crosswise, `across` to a layer.
func _sleeper_stack(layers: int, across: int) -> ArrayMesh:
	var kit := ModelKit.new()
	for layer in layers:
		for i in across:
			var slide := -0.5 * float(across - 1) * 0.34 + 0.34 * float(i)
			var tone := CREOSOTE.lightened(0.16 * SimMath.hash2(layer * 7 + i, 3))
			if layer % 2 == 0:
				kit.box(Vector3(2.6, 0.18, 0.3), Vector3((SimMath.hash2(layer + i, 5) - 0.5) * 0.14, 0.09 + 0.19 * float(layer), slide), tone)
			else:
				kit.box(Vector3(0.3, 0.18, 1.3), Vector3(slide * 2.4, 0.09 + 0.19 * float(layer), 0.0), tone)
	return kit.build()


# A locomotive boiler on cradles, turned into a still: a firebox door, a
# copper worm coming off the dome into a drum, and a blue spirit flame under
# it. Wall; it lies along the wall and its origin is the floor at its back.
func _still() -> ArrayMesh:
	var kit := ModelKit.new()
	var plate := Color("#32393a")
	var copper := Color("#b0683a")
	kit.cylinder(1.5, 1.5, 4.2, 12, Vector3(0.0, 1.25, 0.95), plate, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	for band: float in [-1.6, -0.55, 0.55, 1.6]:
		kit.cylinder(1.56, 1.56, 0.1, 12, Vector3(band, 1.25, 0.95), IRON.lightened(0.2), Vector3(0.0, 0.0, GarageProps.HALF_PI))
	kit.cylinder(1.0, 1.0, 0.08, 10, Vector3(-2.12, 1.25, 0.95), RUST, Vector3(0.0, 0.0, GarageProps.HALF_PI))
	for x: float in [-1.3, 1.3]:
		kit.box(Vector3(0.3, 0.5, 1.5), Vector3(x, 0.25, 0.95), CREOSOTE)
	kit.cylinder(0.6, 0.7, 0.5, 9, Vector3(0.6, 2.2, 0.95), plate.lightened(0.1))
	# The worm: up off the dome, across, and down in turns into the drum.
	_strut(kit, Vector3(0.6, 2.4, 0.95), Vector3(0.6, 3.0, 0.95), 0.07, copper)
	_strut(kit, Vector3(0.6, 3.0, 0.95), Vector3(2.75, 2.4, 0.95), 0.07, copper)
	for turn in 5:
		kit.cylinder(0.5, 0.5, 0.06, 9, Vector3(2.75, 2.25 - 0.2 * float(turn), 0.95), copper.lightened(0.08 * float(turn % 2)))
	kit.cylinder(0.7, 0.7, 1.0, 9, Vector3(2.75, 0.5, 0.95), Color("#4b5f66"))
	kit.cylinder(0.14, 0.14, 0.2, 6, Vector3(2.3, 0.1, 1.5), Palette.RAIDER_BONE)
	kit.cylinder(0.0, 0.3, 0.34, 5, Vector3(0.0, 0.33, 0.95), Garage.glow(Color(0.35, 0.6, 1.0), 0.9))
	kit.cylinder(0.5, 0.5, 0.12, 8, Vector3(0.0, 0.1, 0.95), IRON)
	return kit.build()


# The telegraph sounder on its board, and the wire up the column to the roof.
func _sounder() -> ArrayMesh:
	var kit := ModelKit.new()
	var brass := Color("#c79a3c")
	kit.box(Vector3(0.36, 0.5, 0.04), Vector3(0.0, 0.0, 0.02), CREOSOTE.lightened(0.3))
	kit.box(Vector3(0.2, 0.06, 0.14), Vector3(0.0, -0.08, 0.1), brass)
	kit.cylinder(0.08, 0.08, 0.12, 7, Vector3(-0.05, 0.02, 0.1), brass.darkened(0.2))
	kit.cylinder(0.08, 0.08, 0.12, 7, Vector3(0.06, 0.02, 0.1), brass.darkened(0.2))
	kit.box(Vector3(0.24, 0.025, 0.03), Vector3(0.0, 0.11, 0.12), brass.lightened(0.15))
	kit.box(Vector3(0.016, CHORD - 1.7, 0.016), Vector3(0.14, (CHORD - 1.7) * 0.5 + 0.2, 0.03), Palette.RAIDER_BLACK)
	return kit.build()


# The last driver's goggles, on a nail.
func _goggles() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.02, 0.02, 0.06), Vector3(0.0, 0.14, 0.03), Palette.METAL)
	kit.box(Vector3(0.3, 0.03, 0.02), Vector3(0.0, 0.07, 0.03), Color("#4a3a2c"), Vector3(0.0, 0.0, 0.2))
	for x: float in [-0.065, 0.065]:
		kit.cylinder(0.11, 0.11, 0.05, 8, Vector3(x, 0.0, 0.05), Color("#6b4a2e"), Vector3(GarageProps.HALF_PI, 0.0, 0.0))
		kit.cylinder(0.08, 0.08, 0.055, 8, Vector3(x, 0.0, 0.052), Garage.glow(Color(0.55, 0.8, 0.75), 0.25), Vector3(GarageProps.HALF_PI, 0.0, 0.0))
	return kit.build()


# The strangler fig that has come through the back wall: its roots run down
# the iron like pipes, over the door and out across the floor.
func _fig(wall_node: GarageWall) -> void:
	var kit := ModelKit.new()
	var breach := Vector2(11.0, 8.7)
	for root in 17:
		var pick := root * 37 + 5
		var thick := 0.13 + 0.2 * SimMath.hash2(pick, 1)
		var at := breach + Vector2((SimMath.hash2(pick, 2) - 0.5) * 1.4, (SimMath.hash2(pick, 3) - 0.5) * 1.6)
		# Most go straight down the wall; a few cross above the door first.
		var over_door := root % 5 == 0
		var foot_at := 9.4 + 3.4 * SimMath.hash2(pick, 4) if not over_door else 3.7 - 2.6 * SimMath.hash2(pick, 4)
		if over_door:
			var turn := Vector2(foot_at + 0.4, DOOR.y + 0.5 + 1.2 * SimMath.hash2(pick, 5))
			_bar(kit, at, turn, thick, FIG_BARK.darkened(0.1), 0.0, thick)
			at = turn
		var steps := 5
		for step in steps:
			var share := (float(step) + 1.0) / float(steps)
			var next := Vector2(lerpf(at.x, foot_at, 1.0 / float(steps - step)) + (SimMath.hash2(pick + step, 6) - 0.5) * 0.5, at.y * (1.0 - 1.0 / float(steps - step)))
			var tone := FIG_BARK.darkened(0.25 * SimMath.hash2(pick + step, 7)).lerp(MOSS, 0.35 * share)
			_bar(kit, at, next, thick * (1.0 + 0.5 * share), tone, 0.0, thick * (1.0 + 0.6 * share))
			at = next
		# And out across the floor a little way.
		kit.box(Vector3(thick * 1.4, thick, 0.8 + 1.6 * SimMath.hash2(pick, 8)), Vector3(-at.x, thick * 0.4, 0.5 + 0.6 * SimMath.hash2(pick, 8)), FIG_BARK.lerp(MOSS, 0.4), Vector3(0.0, (SimMath.hash2(pick, 9) - 0.5) * 0.9, 0.0))
	var leaves: Array[Color] = [Color(0.16, 0.4, 0.2), Color(0.28, 0.56, 0.24), Color(0.1, 0.3, 0.18)]
	for i in 9:
		kit.blob(0.7 + 0.5 * SimMath.hash2(i, 11), Vector3(-breach.x + (SimMath.hash2(i, 12) - 0.5) * 3.4, breach.y + 0.2 + (SimMath.hash2(i, 13) - 0.3) * 2.2, 0.4 + 1.4 * SimMath.hash2(i, 14)), leaves[i % leaves.size()], Vector3(1.2, 0.7, 1.0), 0.3, i, 1)
	# A limb reaching in under the roof, hung with air roots.
	_strut(kit, Vector3(-breach.x, breach.y, 0.0), Vector3(-breach.x + 1.4, breach.y + 1.0, 3.6), 0.3, FIG_BARK.darkened(0.15))
	for hang in 6:
		var share := 0.3 + 0.12 * float(hang)
		var from := Vector3(-breach.x, breach.y, 0.0).lerp(Vector3(-breach.x + 1.4, breach.y + 1.0, 3.6), share)
		kit.box(Vector3(0.035, 1.6 + 2.6 * SimMath.hash2(hang, 15), 0.035), from - Vector3(0.0, 0.8 + 1.3 * SimMath.hash2(hang, 15), 0.0), FIG_BARK.lightened(0.1))
	wall_node.mount(kit.build(), 0.0, 0.0, 0.02)


# Signal flags strung like bunting: down each wall from column to column, and
# across the shed under the trusses.
func _bunting() -> void:
	for wall_name: String in ["left", "right"]:
		var kit := ModelKit.new()
		for bay in 6:
			var high := 7.0 if wall_name == "left" else 5.5
			_flags(kit, Vector2(BAY * float(bay) + 0.3, high), Vector2(BAY * float(bay + 1) - 0.3, high), 0.9, bay * 5 + (0 if wall_name == "left" else 3))
		walls[wall_name].mount(kit.build(), 0.0, 0.0, 0.62)
	for z: float in [-BAY * 2.0, BAY, BAY * 2.0]:
		var kit := ModelKit.new()
		_flags(kit, Vector2(-WIDTH * 0.5 + 0.7, CHORD - 0.1), Vector2(WIDTH * 0.5 - 0.7, CHORD - 0.1), 1.5, int(z * 3.0) + 40)
		put(kit.build(), Vector3(0.0, 0.0, z + 0.4), 180.0)


# A sagging line of flags from one point to another, in a wall's metres.
func _flags(kit: ModelKit, from: Vector2, to: Vector2, sag: float, flag_seed: int) -> void:
	var count := int(from.distance_to(to) / 0.62)
	var before := from
	for i in count:
		var share := (float(i) + 1.0) / float(count)
		var here := from.lerp(to, share) - Vector2(0.0, sag * (1.0 - pow(share * 2.0 - 1.0, 2.0)))
		_bar(kit, before, here, 0.02, Palette.ROPE_DARK, 0.0, 0.02)
		var middle := (before + here) * 0.5
		var pick := flag_seed + i
		var cloth := FLAGS[int(SimMath.hash2(pick, 3) * float(FLAGS.size())) % FLAGS.size()]
		kit.box(Vector3(0.4, 0.34, 0.015), Vector3(-middle.x, middle.y - 0.19, 0.0), cloth, Vector3(0.0, (SimMath.hash2(pick, 5) - 0.5) * 0.7, (SimMath.hash2(pick, 7) - 0.5) * 0.2))
		if SimMath.hash2(pick, 9) < 0.35:
			kit.box(Vector3(0.2, 0.17, 0.02), Vector3(-middle.x + 0.1, middle.y - 0.1, 0.0), FLAGS[(i + 1) % FLAGS.size()], Vector3(0.0, (SimMath.hash2(pick, 5) - 0.5) * 0.7, (SimMath.hash2(pick, 7) - 0.5) * 0.2))
		before = here


# --- The land -----------------------------------------------------------

# Through the east door: the rails dead straight down the cut between two
# walls of forest, wet and shining, a semaphore beside them at danger.
func _the_cut() -> void:
	var door := DEPTH * 0.5
	put_outside(GarageProps.road(175.0, 4.0, Color(0.34, 0.35, 0.33)), Vector3(0.0, -0.02, door))
	put_outside(GarageProps.rail_track(175.0, Garage.glow(Color(0.7, 0.8, 0.78), 0.12), CREOSOTE), Vector3(0.0, -0.06, door))
	put_outside(_semaphore(), Vector3(3.3, 0.0, door + 11.0), 180.0)
	for side: float in [-1.0, 1.0]:
		_forest_wall(Vector2(side * 14.5, door + 5.0), Vector2(side * 14.5, door + 150.0), 11 if side < 0.0 else 17)
		_forest_wall(Vector2(side * 14.5, door + 5.0), Vector2(side * 46.0, door - 6.0), 23 if side < 0.0 else 29)
		# Stumps along the edge of the cut, and the brush coming back.
		for i in 8:
			var z := door + 8.0 + 17.0 * float(i) + 6.0 * SimMath.hash2(i, int(side) + 5)
			put_outside(_stump(), Vector3(side * (10.5 + 2.5 * SimMath.hash2(i, 7)), 0.0, z), 40.0 * float(i))
			scenery("shrub", Vector3(side * (7.0 + 5.0 * SimMath.hash2(i, 9)), 0.0, z + 6.0), 70.0 * float(i), 1.3 + 0.6 * SimMath.hash2(i, 11))
	# Young trees coming back into the cut, closer to the rails the further off
	# they are, so the two green walls run together at the vanishing point.
	for side: float in [-1.0, 1.0]:
		var screen := ModelKit.new()
		for i in 22:
			var z := 26.0 + 9.0 * float(i)
			var out := 4.6 + 7.5 * exp(-float(i) / 6.0) + 1.2 * SimMath.hash2(i, int(side) + 41)
			scenery("deadTree", Vector3(side * out, 0.0, door + z), 97.0 * float(i), 1.5 + 0.9 * SimMath.hash2(i, int(side) + 43))
			screen.blob(4.0, Vector3(side * (out + 4.5), 4.0 + 2.0 * SimMath.hash2(i, 45), z), Color(0.08, 0.2, 0.12).lerp(Color(0.14, 0.32, 0.17), SimMath.hash2(i, 47)), Vector3(0.9, 1.5, 1.3), 0.25, i, 1)
		put_outside(screen.build(), Vector3(0.0, 0.0, door))
	# Mist where the rails meet.
	for i in 6:
		var mist := put_outside(ModelKit.new().blob(1.0, Vector3.ZERO, Garage.glow(Color(0.84, 0.94, 0.9), 0.3), Vector3(3.4, 0.5, 2.0), 0.2, i, 1).build(), Vector3(-9.0 + 3.6 * float(i), 0.8, door + 120.0 + 30.0 * SimMath.hash2(i, 3)), 0.0, 1.8)
		(mist as MeshInstance3D).set_instance_shader_parameter(&"cutaway", 0.4)
		(mist as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# A stretch of the forest's edge: a dark mass with great trees standing in
# front of it and smaller ones in front of those.
func _forest_wall(from: Vector2, to: Vector2, wall_seed: int) -> void:
	var length := from.distance_to(to)
	var along := (to - from) / length
	var away := Vector2(-along.y, along.x)
	if away.dot((from + to) * 0.5) < 0.0:
		# Run it the other way, so that the mass's own +Z is away from the shed.
		from = to
		along = -along
		away = -away
	var steps := int(length / 7.5)
	var mass := ModelKit.new()
	for i in steps:
		var share := (float(i) + 0.5) / float(steps)
		var pick := wall_seed * 211 + i * 13
		var at := from + along * length * share
		var front := at + away * (1.5 * SimMath.hash2(pick, 1))
		scenery("spire", Vector3(front.x, 0.0, front.y), 360.0 * SimMath.hash2(pick, 2), 1.0 + 0.4 * SimMath.hash2(pick, 3))
		if i % 2 == 0:
			var near := at - away * (1.5 + 2.0 * SimMath.hash2(pick, 7)) + along * 3.5
			scenery("deadTree", Vector3(near.x, 0.0, near.y), 360.0 * SimMath.hash2(pick, 8), 1.4 + 0.6 * SimMath.hash2(pick, 9))
		var deep := Color(0.07, 0.19, 0.12).lerp(Color(0.13, 0.31, 0.16), SimMath.hash2(pick, 13))
		mass.blob(5.6, Vector3(length * share, 5.0 + 2.5 * SimMath.hash2(pick, 14), 6.0), deep, Vector3(1.0, 1.25, 0.8), 0.25, pick, 1)
		mass.blob(4.8, Vector3(length * share + 3.6, 11.5 + 2.0 * SimMath.hash2(pick, 15), 9.0), deep.lightened(0.1), Vector3(1.1, 0.9, 0.8), 0.25, pick + 5, 1)
	if steps > 0:
		mass.box(Vector3(length, 5.0, 2.0), Vector3(length * 0.5, 2.5, 7.0), Color(0.04, 0.09, 0.07))
		put_outside(mass.build(), Vector3(from.x, 0.0, from.y), rad_to_deg(atan2(away.x, away.y)))


func _stump() -> ArrayMesh:
	return ModelKit.new() \
		.cylinder(0.9, 1.1, 0.5, 8, Vector3(0.0, 0.25, 0.0), Color(0.34, 0.25, 0.18)) \
		.cylinder(0.84, 0.84, 0.02, 8, Vector3(0.0, 0.505, 0.0), Color(0.8, 0.7, 0.5)) \
		.build()


# A semaphore signal, its arm level: danger. It faces +Z and its arm is to
# the viewer's left.
func _semaphore() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(0.24, 6.4, 0.24), Vector3(0.0, 3.2, 0.0), WHITEWASH.darkened(0.25))
	kit.box(Vector3(0.26, 1.2, 0.26), Vector3(0.0, 0.6, 0.0), IRON)
	kit.box(Vector3(1.9, 0.34, 0.06), Vector3(0.85, 5.9, 0.14), Color("#c7352a"))
	kit.box(Vector3(0.26, 0.36, 0.07), Vector3(1.35, 5.9, 0.15), WHITEWASH)
	kit.box(Vector3(0.5, 0.44, 0.08), Vector3(-0.3, 5.9, 0.14), IRON)
	kit.cylinder(0.26, 0.26, 0.1, 8, Vector3(-0.32, 5.9, 0.16), Garage.glow(SIGNAL_RED, 0.9), Vector3(GarageProps.HALF_PI, 0.0, 0.0))
	kit.cylinder(0.3, 0.3, 0.14, 4, Vector3(0.0, 6.47, 0.0), IRON)
	for rung in 12:
		kit.box(Vector3(0.36, 0.03, 0.03), Vector3(0.0, 0.5 + 0.42 * float(rung), -0.16), IRON)
	return kit.build()


# Through the back door: the line coming in off the Plains.
func _plains_behind() -> void:
	var door := -DEPTH * 0.5
	put_outside(GarageProps.road(190.0, 4.0, Color(0.36, 0.36, 0.33)), Vector3(0.0, -0.02, door), 180.0)
	put_outside(GarageProps.rail_track(190.0, Palette.METAL.lightened(0.15), CREOSOTE), Vector3(0.0, -0.06, door), 180.0)
	for i in 18:
		var side := -1.0 if i % 2 == 0 else 1.0
		scenery("shrub", Vector3(side * (4.0 + 20.0 * SimMath.hash2(i, 31)), 0.0, door - 6.0 - 70.0 * SimMath.hash2(i, 33)), 360.0 * SimMath.hash2(i, 35), 1.0 + 0.6 * SimMath.hash2(i, 37), "plains")
	scenery("deadTree", Vector3(-11.0, 0.0, door - 38.0), 30.0, 1.6, "plains")
	scenery("deadTree", Vector3(16.0, 0.0, door - 66.0), 200.0, 1.9, "plains")
	scenery("rockB", Vector3(8.5, 0.0, door - 22.0), 70.0, 1.2, "plains")
	scenery("pylon", Vector3(-5.0, 0.0, door - 16.0), 90.0)
	scenery("pylon", Vector3(-5.0, 0.0, door - 52.0), 90.0)
