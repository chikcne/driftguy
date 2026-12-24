extends Garage

# Last Pump: the workshop of a dead fuel station at the west end of the road,
# at the start of a morning. Every Desert run starts here. See
# design/biomes/desert.md, section 7; this is the reference garage that
# design/GARAGE_GUIDE.md walks through.
#
# The car stands on a turntable in the middle. The east wall (ahead of the car)
# is one open roll-up door onto the gate and the road; the north wall (the
# car's left) is Tally's wall of chalk marks; the south wall has her bench.

const CREAM := Color("#d9c9a3")
const FADED_TEAL := Color("#6f9a94")
const TIN := Color("#8a6a55")
const STAINED_CONCRETE := Color("#8a8580")
const CHALK := Color("#f2ecdf")
const WATER_BLUE := Color("#3f78a8")
const OLD_MARKS := 940 # drivers before this profile's first
const WIDTH := 9.0
const DEPTH := 12.0
const HEIGHT := 4.5


func _build() -> void:
	camera_home = {"yaw_deg": 40.0, "tilt_deg": 14.0, "distance": 8.2}
	camera_limits = {"min_distance": 6.0, "max_distance": 9.0, "min_tilt_deg": 5.0, "max_tilt_deg": 50.0}

	# Morning: the sun is low, ahead of the car and to the right of the door,
	# so its light rakes in across the floor.
	outside("", {"sun_yaw_deg": 24.0, "sun_elevation_deg": 23.0})
	ambience(Color(0.31, 0.28, 0.33))
	shell(WIDTH, DEPTH, HEIGHT, {
		"wall": FADED_TEAL, "dado": CREAM, "dado_height": 1.5, "style": "blocks", "trim": Palette.CONCRETE_DARK,
		"floor": STAINED_CONCRETE, "roof": TIN, "rafters": Palette.RUST_DARK,
		"doors": {"front": {"width": 8.0, "height": 3.9}, "back": {"width": 3.8, "height": 3.1}},
		# Sheets missing from the tin roof.
		"skylights": [Rect2(-3.4, -3.6, 1.3, 2.2), Rect2(1.6, 0.6, 1.1, 2.6), Rect2(-1.0, -5.4, 2.0, 0.9)],
	})
	walls["front"].mount(GarageProps.roller_door(8.0, 3.9, 0.97, TIN.lightened(0.15)), WIDTH * 0.5, 0.0, 0.08)
	walls["back"].mount(GarageProps.roller_door(3.8, 3.1, 0.88, TIN.lightened(0.15)), WIDTH * 0.5, 0.0, 0.08)

	put(GarageProps.turntable(5.0, Palette.METAL_DARK, Palette.RAIDER_YELLOW.darkened(0.2)), Vector3.ZERO)
	park_at(Vector3(0.0, 0.04, 0.0))
	put(GarageProps.oil_stain(0.6, 3), Vector3(-2.9, 0.0, 3.4))
	put(GarageProps.oil_stain(0.45, 5), Vector3(3.0, 0.0, -1.2))
	put(GarageProps.oil_stain(0.5, 8), Vector3(0.6, 0.0, -4.6))

	_tally_wall(walls["left"])
	_bench_wall(walls["right"])

	# By the door: the old hand pump brought indoors, and the water drum.
	put(GarageProps.fuel_pump(Palette.CAR_STRIPE.darkened(0.15), Color(0.95, 0.9, 0.75)), Vector3(-3.7, 0.0, 4.7), 115.0)
	put(GarageProps.barrel(WATER_BLUE, WATER_BLUE.darkened(0.3)), Vector3(3.75, 0.0, 5.0))
	put(ModelKit.new().cylinder(0.11, 0.09, 0.1, 7, Vector3(0.0, 0.05, 0.0), Palette.METAL).build(), Vector3(3.6, 1.07, 4.85))
	put(GarageProps.jerrycan(), Vector3(-3.9, 0.0, 3.7), 30.0)

	# The daylight coming back off the floor by the door. Her lamp is off.
	lamp(Vector3(0.0, 1.2, 3.6), Color(1.0, 0.84, 0.62), 0.55, 8.0)

	_road_east()
	_yard_west()


# North wall: chalk marks in fives from the floor to the trusses, the old ones
# ghosted. The freshest block, by the chalk on its string, is this profile's
# drivers.
func _tally_wall(wall_node: GarageWall) -> void:
	wall_node.mount(GarageProps.tally_marks(10.6, 3.3, OLD_MARKS, CHALK, 4), DEPTH * 0.5, 2.05, 0.03)
	var runs := profile.runs_ended if profile != null else 0
	if runs > 0:
		wall_node.mount(GarageProps.tally_marks(2.5, 1.2, mini(runs, 100), Garage.glow(Color.WHITE, 0.25), 9, false), DEPTH - 2.2, 1.45, 0.04)
	var chalk_on_string := ModelKit.new() \
		.box(Vector3(0.012, 0.9, 0.012), Vector3(0.0, -0.45, 0.02), Palette.ROPE) \
		.box(Vector3(0.05, 0.12, 0.05), Vector3(0.0, -0.95, 0.03), Color.WHITE) \
		.box(Vector3(0.05, 0.05, 0.06), Vector3(0.0, 0.0, 0.03), Palette.METAL_DARK) \
		.build()
	wall_node.mount(chalk_on_string, DEPTH - 0.7, 2.3)


# South wall: the bench and its tools, the station's sign above them, the
# board of driver tags, the tyres and the hoist.
func _bench_wall(wall_node: GarageWall) -> void:
	wall_node.mount(GarageProps.bench(2.8), 6.4, 0.0, 0.4)
	wall_node.mount(GarageProps.tool_board(2.2, 1.0), 6.4, 2.25, 0.02)
	wall_node.mount(GarageProps.bulkhead_lamp(Palette.METAL_DARK), 6.4, 2.95)
	wall_node.mount(signboard("LAST PUM", {"height": 0.42, "board": Palette.RUST_DARK, "ink": Palette.PAPER}), 6.2, 3.75, 0.05)
	# The second P hangs by one bolt.
	var loose := wall_node.mount(signboard("P", {"height": 0.42, "board": Palette.RUST_DARK, "ink": Palette.PAPER}), 8.02, 3.6, 0.06)
	loose.rotate_object_local(Vector3.BACK, deg_to_rad(-17.0))
	wall_node.mount(GarageProps.tag_board(10, 5, 0.28), 9.8, 1.75, 0.02)
	put(GarageProps.tyre_stack(4), Vector3(3.75, 0.0, -5.0))
	put(GarageProps.leaning_tyre(), Vector3(4.3, 0.0, 2.6), -90.0)
	put(GarageProps.chain_hoist(2.3), Vector3(2.7, HEIGHT - 0.05, -2.6))
	put(GarageProps.stool(), Vector3(3.35, 0.0, 1.5), 20.0)


# Through the door: the gate and its two towers, then the road running east
# between its poles until the dunes take it.
func _road_east() -> void:
	var door := DEPTH * 0.5
	put_outside(GarageProps.road(190.0, 5.2, Palette.SAND_DARK.darkened(0.12)), Vector3(0.0, 0.0, door + 0.4))
	put_outside(GarageProps.boom_gate(6.4, 0.82), Vector3(0.0, 0.0, door + 17.0))
	for side: float in [-1.0, 1.0]:
		scenery("tower", Vector3(side * 6.2, 0.0, door + 17.5), 90.0 * side)
		for i in 3:
			scenery("wall", Vector3(side * (10.5 + 5.6 * float(i)), 0.0, door + 17.0 - 1.4 * float(i)), 8.0 * side * float(i))
		for i in 7:
			scenery("pylon", Vector3(side * 4.4, 0.0, door + 30.0 + 17.0 * float(i)), 90.0)
	# The canopy over the two dead pumps, just outside to the right.
	var canopy := ModelKit.new().box(Vector3(5.0, 0.3, 6.0), Vector3(0.0, 3.6, 0.0), CREAM.darkened(0.1))
	for x: float in [-2.2, 2.2]:
		for z: float in [-2.6, 2.6]:
			canopy.box(Vector3(0.22, 3.5, 0.22), Vector3(x, 1.75, z), Palette.METAL_DARK)
	put_outside(canopy.build(), Vector3(8.6, 0.0, door + 6.5))
	for z: float in [5.4, 7.6]:
		put_outside(GarageProps.fuel_pump(Palette.RUST, Palette.RAIDER_BONE), Vector3(8.6, 0.0, door + z), -90.0)
	scenery("rockB", Vector3(-13.0, 0.0, door + 34.0), 40.0, 1.4)
	scenery("cactus", Vector3(-8.5, 0.0, door + 26.0), 10.0)
	scenery("cactus", Vector3(11.0, 0.0, door + 44.0), 80.0, 1.2)
	scenery("spire", Vector3(26.0, 0.0, door + 90.0), 20.0, 1.6)
	scenery("rockA", Vector3(-30.0, 0.0, door + 70.0), 130.0, 2.0)


# Behind the car: the yard, as much of it as the back door shows.
func _yard_west() -> void:
	var door := -DEPTH * 0.5
	scenery("tire", Vector3(2.9, 0.0, door - 5.0), 0.0)
	scenery("shrub", Vector3(-3.6, 0.0, door - 9.0), 0.0)
	scenery("deadTree", Vector3(-5.5, 0.0, door - 20.0), 20.0)
	scenery("rockA", Vector3(9.0, 0.0, door - 30.0), 200.0, 1.5)
