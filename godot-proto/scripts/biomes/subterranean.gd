class_name BiomeSubterranean
extends Biome

# The Subterranean zone: Pit Nine, a worked-out mine under the dead city.
# Brief: design/biomes/subterranean.md.
#
# The mine itself is in scripts/biomes/subterranean/: MinePlan is its plan
# (where there is floor and where rock), MineRock builds the walls a chunk at
# a time, Rockfall is the rock that comes down, MineShift is the round clock
# as the mine tells it (tremors, lamps, pit props) and Knocker is the nemesis.

# What a kill pays, by the second, as a share of its kind's scrap. Tuned with
# tools/census.gd so the round levels the car as the Desert's does.
const SCRAP_PACE := [[0.0, 0.32], [600.0, 0.32], [900.0, 0.47]]

const P := "subterranean_"
const PITBIKE := P + "pitbike"
const TUBBUGGY := P + "tubbuggy"
const ORETRUCK := P + "oretruck"
const SHAFTRUNNER := P + "shaftrunner"
const POWDERCART := P + "powdercart"
const GRUB := P + "grub"
const LAMPRIG := P + "lamprig"
const SHOTFIRER := P + "shotfirer"
const SKIP := P + "skip"
const ORERUNNER := P + "orerunner"
const CART := P + "cart"
const CRUSHER := P + "crusher"
const SEAMEATER := P + "seameater"

const CHALK := Color(0.86, 0.86, 0.8)
const HAZARD := Color(0.95, 0.76, 0.12)
const SOOT := Color(0.12, 0.12, 0.14)
const GRUB_HIDE := Color(0.8, 0.74, 0.68)
const ORE := Color(0.35, 0.95, 0.88)
const CAP_LAMP := Color(1.0, 0.95, 0.72)
const VIOLET := Color(0.62, 0.38, 1.0)

const FILE_GAP := 3.4 # metres nose to tail in a file
const SMOKE_LIFE := 1.45 # still air: tyre smoke lasts this much longer
const CART_DAMAGE := 8.0
const CART_SHOVE := 10.0

var rock := Rockfall.new()
var shift := MineShift.new()
var knocker: Knocker

var _powder := {} # live Powder Carts -> where each was last seen
var _throws := 0
var _file_time := -1.0
var _file_kind := ""
var _file_u := 0.0
var _file_d := 0.0
var _file_dir := 1.0
var _file_count := 0


func _init() -> void:
	id = "subterranean"
	title = "Subterranean"
	underground = true

	# The mine is not open ground: MinePlan says what is floor, and MineRock
	# builds the rock, its colliders and its faces chunk by chunk.
	solid_mask = true
	builds_own_walls = true
	wall_prop = ""
	open_half_width = 0.0
	scatter = []
	scatter_min = 0
	scatter_max = 0
	pebbles = 0
	shrubs = 0
	ruins_chance = 0.0
	gate_chance = 0.0
	gates_between_obstacles = false
	path_half_width = 6.0 # the path's paint is the 12 m running lane

	# Raiders come along the galleries, from just past the edge of the screen.
	places_spawns = true
	spawn_distance = Vector2(84.0, 112.0)
	covers_smoke = true


# --- Raiders, hazards and the nemesis ---

func scrap_pace(time_s: float) -> float:
	return paced(SCRAP_PACE, time_s)


func raiders() -> void:
	# Tougher than the Urban zone before it, by the framework's own steps, but
	# no more numerous: they arrive concentrated in galleries, and the sheet's
	# head-counts are already set against the hundred that may be alive.
	baseline = default_baseline()
	baseline["damage"] = 1.4
	baseline["count"] = 1.0
	baseline["scrap"] = 1.0
	full_scrap_kinds = ["hoarder"]

	var white := {Palette.RAIDER_RED: CHALK, Palette.RUST: CHALK, Palette.RUST_DARK: Color(0.6, 0.6, 0.56), Palette.RAIDER_YELLOW: HAZARD}
	var tail := Color(1.0, 0.16, 0.1)
	variants = [
		{
			"id": PITBIKE, "of": "bike", "name": "Pit Bikes", "hp": 1.25, "speed": 0.9375,
			"colors": white,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.1, 0.1, 1.5), Vector3(0.32, 0.75, 0.2), HAZARD),
			"glows": [[Vector3(0.0, 1.55, 0.25), CAP_LAMP, 0.55], [Vector3(0.0, 0.7, -0.95), tail, 0.28]],
		},
		{
			"id": TUBBUGGY, "of": "buggy", "name": "Tub Buggies", "hp": 1.154, "front_armor": 1.333,
			"colors": white,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(1.7, 0.1, 0.1), Vector3(0.0, 1.75, 0.5), HAZARD)
				kit.box(Vector3(1.7, 0.1, 0.1), Vector3(0.0, 1.75, -0.7), HAZARD)
				kit.box(Vector3(0.1, 0.1, 1.3), Vector3(0.8, 1.75, -0.1), HAZARD)
				kit.box(Vector3(0.1, 0.1, 1.3), Vector3(-0.8, 1.75, -0.1), HAZARD),
			"glows": [[Vector3(0.0, 1.7, 0.4), CAP_LAMP, 0.6], [Vector3(0.0, 0.8, -1.6), tail, 0.32]],
		},
		{
			"id": ORETRUCK, "of": "truck", "name": "Ore Trucks", "hp": 1.18, "mass": 1.2, "speed": 0.94, "scrap": 1.286,
			"colors": white,
			"parts": func(kit: ModelKit) -> void:
				kit.blob(1.0, Vector3(0.0, 2.25, -1.2), Color(0.3, 0.3, 0.34), Vector3(1.4, 0.55, 1.8), 0.3, 41, 1)
				kit.box(Vector3(2.5, 0.16, 0.16), Vector3(0.0, 1.2, 2.55), HAZARD),
			"glows": [[Vector3(0.0, 2.5, 1.0), CAP_LAMP, 0.8], [Vector3(0.8, 1.0, -2.4), tail, 0.36], [Vector3(-0.8, 1.0, -2.4), tail, 0.36]],
		},
		{
			# Runs dark: no beam, tail glows and a violet stripe along its roof.
			"id": SHAFTRUNNER, "of": "interceptor", "name": "Shaft Runners", "hp": 0.867, "speed": 1.061,
			"tint": Color(0.3, 0.3, 0.34),
			"glows": [
				[Vector3(0.0, 1.25, 0.5), VIOLET, 0.5], [Vector3(0.0, 1.25, -0.5), VIOLET, 0.5],
				[Vector3(0.55, 0.7, -1.85), tail, 0.26], [Vector3(-0.55, 0.7, -1.85), tail, 0.26],
			],
		},
		{
			"id": POWDERCART, "of": "bomber", "name": "Powder Carts", "traits": {"blast_radius": 6.5},
			"tint": Color(0.95, 0.93, 0.85),
			"think": _think_powder,
		},
		{
			# Blind, pale, crystals along its back. It comes out of a wall.
			"id": GRUB, "of": "buggy", "name": "Ore Grubs", "hp": 1.692, "speed": 0.852, "turn": 1.143,
			"damage": 1.286, "scrap": 1.5, "front_armor": 0.0, "side_armor": 0.0, "rear_armor": 0.0,
			"tint": GRUB_HIDE,
			"parts": func(kit: ModelKit) -> void:
				kit.blob(1.2, Vector3(0.0, 0.95, 0.0), GRUB_HIDE, Vector3(0.95, 0.78, 1.55), 0.22, 31, 2)
				kit.blob(0.75, Vector3(0.0, 0.9, 1.55), Color(0.72, 0.62, 0.58), Vector3(1.0, 0.9, 0.9), 0.2, 33, 1)
				kit.box(Vector3(0.3, 0.95, 0.3), Vector3(0.25, 1.9, 0.3), ORE, Vector3(0.3, 0.0, 0.2))
				kit.box(Vector3(0.24, 0.8, 0.24), Vector3(-0.3, 1.8, -0.4), ORE, Vector3(-0.3, 0.0, -0.25))
				kit.box(Vector3(0.2, 0.6, 0.2), Vector3(0.1, 1.65, -1.1), ORE, Vector3(-0.2, 0.0, 0.3)),
			"glows": [[Vector3(0.2, 2.1, 0.3), ORE, 0.8], [Vector3(-0.3, 1.95, -0.5), ORE, 0.6]],
		},
		{
			"id": LAMPRIG, "of": "drummer", "name": "Lamp Rigs",
			"colors": white,
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(0.14, 1.8, 0.14), Vector3(0.0, 3.4, -0.4), HAZARD)
				kit.box(Vector3(1.6, 0.7, 0.3), Vector3(0.0, 4.4, -0.4), Color(0.95, 0.97, 1.0)),
			"glows": [[Vector3(0.0, 4.4, -0.2), Color(0.95, 0.97, 1.0), 2.2]],
		},
		{
			# A clansman on a blind white pit mule. What it throws is a satchel
			# charge for the roof: on_spit() below makes rock of it.
			"id": SHOTFIRER, "of": "camel", "name": "Shotfirers", "hp": 0.842,
			"tint": Color(0.92, 0.9, 0.86),
			"glows": [[Vector3(0.0, 3.3, 0.9), CAP_LAMP, 0.7]],
		},
		{
			"id": SKIP, "of": "pod", "name": "Skip Drops",
			"traits": {"hatches": PITBIKE, "hatch_count": 2.0},
			"tint": Color(0.75, 0.72, 0.62),
		},
		{
			"id": ORERUNNER, "of": "hoarder", "name": "Ore Runner",
			"tint": Color(0.75, 0.95, 0.92),
			"glows": [[Vector3(0.0, 1.9, -0.6), ORE, 1.5]],
			"think": _think_runner,
		},
		{
			# An unmanned ore tub loose on the cart track.
			"id": CART, "of": "scarab", "name": "Runaway carts", "hp": 4.44, "speed": 0.897, "mass": 4.8, "scrap": 5.0,
			"scale": 1.5,
			"tint": Color(0.45, 0.45, 0.5),
			"parts": func(kit: ModelKit) -> void:
				kit.box(Vector3(1.5, 1.0, 2.2), Vector3(0.0, 0.85, 0.0), Color(0.34, 0.33, 0.38))
				kit.box(Vector3(1.6, 0.14, 2.3), Vector3(0.0, 1.36, 0.0), HAZARD)
				kit.blob(0.7, Vector3(0.0, 1.5, 0.0), ORE, Vector3(0.9, 0.5, 1.3), 0.3, 51, 1),
			"glows": [[Vector3(0.0, 1.7, 0.0), ORE, 1.1]],
			"think": _think_cart,
		},
		{
			"id": CRUSHER, "of": "rig", "name": "Crusher Rig", "hp": 1.111, "front_armor": 1.2, "speed": 0.942,
			"colors": white,
			"parts": func(kit: ModelKit) -> void:
				kit.cylinder(2.0, 2.0, 5.6, 10, Vector3(0.0, 1.3, 6.3), Color(0.3, 0.3, 0.34), Vector3(0.0, 0.0, PI * 0.5))
				kit.box(Vector3(5.8, 0.3, 0.3), Vector3(0.0, 2.5, 5.6), HAZARD),
			"glows": [[Vector3(1.6, 2.9, 4.6), CAP_LAMP, 0.9], [Vector3(-1.6, 2.9, 4.6), CAP_LAMP, 0.9]],
			"think": _think_crusher,
		},
		{
			# An elder grub the size of a rig. It bursts into six grubs.
			"id": SEAMEATER, "of": "rig", "name": "Seam Eater", "hp": 1.222, "speed": 0.877,
			"front_armor": 0.0, "side_armor": 0.0, "rear_armor": 0.0,
			"tint": GRUB_HIDE,
			"parts": func(kit: ModelKit) -> void:
				kit.blob(2.9, Vector3(0.0, 2.1, -0.6), GRUB_HIDE, Vector3(1.0, 0.82, 2.2), 0.2, 61, 2)
				kit.blob(2.0, Vector3(0.0, 2.0, 5.0), Color(0.72, 0.62, 0.58), Vector3(1.0, 0.9, 1.0), 0.2, 63, 2)
				for n in 5:
					kit.box(Vector3(0.6, 2.0, 0.6), Vector3(0.7 - 0.35 * float(n % 3), 4.6, 3.0 - 2.1 * float(n)), ORE, Vector3(0.25 * float(n % 2), 0.0, 0.3 - 0.15 * float(n))),
			"glows": [[Vector3(0.4, 5.0, 2.6), ORE, 1.6], [Vector3(-0.3, 5.0, -1.4), ORE, 1.6], [Vector3(0.2, 5.0, -5.0), ORE, 1.4]],
		},
	]

	# One row a minute. Lower than the Desert's on purpose, with a dip
	# whenever something new arrives. Rows 16 to 19 repeat to midnight, and
	# after it the same four at 85%, which leaves room for the Knocker.
	waves = [
		[3, [[PITBIKE, 1.0]]],
		[10, [[PITBIKE, 4.0], [TUBBUGGY, 1.0]]],
		[18, [[PITBIKE, 3.0], [TUBBUGGY, 2.0], [POWDERCART, 0.6]]],
		[26, [[PITBIKE, 2.0], [TUBBUGGY, 3.0], [POWDERCART, 0.7]]],
		[34, [[PITBIKE, 4.0], [TUBBUGGY, 2.0], [ORETRUCK, 1.0], [POWDERCART, 0.7]]],
		[32, [[TUBBUGGY, 3.0], [ORETRUCK, 2.0], [POWDERCART, 0.6]]],
		[44, [[PITBIKE, 5.0], [TUBBUGGY, 1.0], [POWDERCART, 0.8]]],
		[50, [[PITBIKE, 3.0], [TUBBUGGY, 3.0], [ORETRUCK, 1.0]]],
		[56, [[PITBIKE, 4.0], [TUBBUGGY, 2.0], [POWDERCART, 0.8]]],
		[40, [[TUBBUGGY, 2.0], [ORETRUCK, 2.0]]],
		[58, [[PITBIKE, 5.0], [TUBBUGGY, 2.0], [POWDERCART, 1.0]]],
		[66, [[PITBIKE, 3.0], [TUBBUGGY, 2.0], [ORETRUCK, 1.0], [POWDERCART, 0.7]]],
		[52, [[PITBIKE, 3.0], [GRUB, 2.0]]],
		[62, [[PITBIKE, 3.0], [TUBBUGGY, 2.0], [GRUB, 1.5], [POWDERCART, 0.7]]],
		[44, [[SHAFTRUNNER, 2.0], [GRUB, 2.0]]],
		[60, [[PITBIKE, 4.0], [SHAFTRUNNER, 1.5], [POWDERCART, 0.8]]],
	]
	var late := [
		[72, [[PITBIKE, 4.0], [TUBBUGGY, 2.0], [GRUB, 2.0], [POWDERCART, 0.8]]],
		[64, [[ORETRUCK, 2.0], [SHAFTRUNNER, 2.0], [GRUB, 2.0]]],
		[80, [[PITBIKE, 5.0], [TUBBUGGY, 2.0], [POWDERCART, 1.0]]],
		[84, [[PITBIKE, 3.0], [GRUB, 2.0], [SHAFTRUNNER, 2.0], [POWDERCART, 0.8]]],
	]
	for minute in range(16, 30):
		waves.append(late[(minute - 16) % 4])
	for row: Array in [late[2], late[3], late[0], late[1]]: # minutes 30 to 33
		waves.append([int(round(float(row[0]) * 0.85)), row[1]])
	waves_loop = 4

	quotas = [
		{"kind": LAMPRIG, "from": 210.0, "count": [1, 2], "full_at": 840.0, "respawn": 20.0, "warn": "drummer"},
		# Counted in skips: they come down the borehole two at a time.
		{"kind": SKIP, "from": 330.0, "count": [2, 4], "full_at": 900.0, "respawn": 26.0, "warn": "carrier"},
		{"kind": SHOTFIRER, "from": 560.0, "count": [1, 4], "full_at": 1260.0, "respawn": 16.0, "warn": "herd"},
	]

	events = [
		# An Ore Runner to chase, as the Scrap Hauler.
		{"id": "ore_runner", "first": 105.0, "every": "hoarder_interval", "warn": 3.5, "packs": [
			{"icon": "hoarder", "kind": ORERUNNER, "only_one": true, "approach": "ahead", "distance": 92.0},
		]},
		# The war party's slot: a File of Pit Bikes down one gallery, a Powder
		# Run every third time from 2:00, a Dark Run another third from 14:15.
		{"id": "file", "first": 65.0, "every": "war_party_interval", "warn": 4.0, "packs": [
			{"icon": "party", "kind": PITBIKE, "size": [4, 18], "grow": 45.0},
			{"icon": "fire", "kind": POWDERCART, "from": 120.0, "size": [2, 4], "grow": 360.0, "grow_from": 120.0},
			{"icon": "pursuit", "kind": SHAFTRUNNER, "from": 855.0, "size": [3, 6], "grow": 195.0, "grow_from": 855.0},
		]},
		# A Hatch: grubs out of both walls beside the car.
		{"id": "hatch", "first": 1021.5, "every": 130.0, "warn": 1.5, "packs": [
			{"icon": "worm", "kind": GRUB, "size": [6, 12], "grow": 100.0, "grow_from": 1020.0},
		]},
		# The Crusher Rig, taking turns with the Seam Eater from 15:00.
		{"id": "boss", "first": 180.0, "every": "boss_interval", "warn": 6.0, "packs": [
			{"icon": "elder", "kind": SEAMEATER, "from": 900.0, "big": true},
			{"icon": "boss", "kind": CRUSHER, "big": true},
		]},
	]

	# The roof. Rock does nothing to what lives in it, half to what was built
	# against it, and a quarter to the Crusher.
	rock.rock_scale = {GRUB: 0.0, SEAMEATER: 0.0, TUBBUGGY: 0.5, CRUSHER: 0.25, CART: 0.0, SKIP: 0.0}
	rock.eats_rubble = {GRUB: true, SEAMEATER: true}
	rock.crushes = {CRUSHER: true}
	rock.clearance = MinePlan.depth
	rock.sheltered = shift.sheltered
	rock.boulder_fits = shift.boulder_fits
	rock.landed = _rock_landed
	shift.rock = rock
	shift.prefix = P
	knocker = Knocker.new()
	knocker.rock = rock
	knocker.shift = shift
	hazards = [rock, shift]
	creatures = [knocker]
	nemesis = {"kind": Knocker.ID, "tier_hp": 0.4, "tier_damage": 0.0, "tier_speed": 0.0}


func enter(_ctx: BiomeContext) -> void:
	MinePlan.ensure()
	_powder.clear()
	_throws = 0
	rock.max_warnings = 16


func update(_dt: float, ctx: BiomeContext) -> void:
	# A Powder Cart that has gone, however it went, went up: and its blast
	# always brings the roof down on the spot.
	for cart: EnemySystem.Enemy in _powder.keys():
		if cart.life == EnemySystem.LIFE_ACTIVE and not cart.gone:
			continue
		var at: Vector2 = _powder[cart]
		_powder.erase(cart)
		# One sent off out of sight to make room has not gone up.
		if ctx.distance_to_car(at.x, at.y) < 75.0 or (SimMath.view_active and ctx.in_view(at.x, at.y, 10.0)):
			rock.fall(at.x, at.y, true, {"forced": true, "wait": 0.4, "by_player": true})
	rock.max_warnings = 24 if knocker.alive > 0 else 16


func show_clock(ctx: BiomeContext) -> void:
	shift.show_clock(ctx)


func smoke_cover(_x: float, _z: float, out: SmokeCover) -> void:
	out.life = SMOKE_LIFE


func on_blast(x: float, z: float, radius: float, damage: float, ctx: BiomeContext) -> void:
	rock.on_blast(x, z, radius, damage, ctx)
	shift.shake_roof(x, z, radius, ctx)


# A Shotfirer's satchel charge has gone up into the roof: rock comes down
# where the bile would have landed. From 17:00 every third throw is three
# charges in a line across the gallery.
func on_spit(kind: String, x: float, z: float, _radius: float, ctx: BiomeContext) -> bool:
	if kind != SHOTFIRER:
		return false
	_throws += 1
	rock.fall(x, z, false, {"forced": true, "warning": 0.35})
	if ctx.time >= MineShift.DUSK and _throws % 3 == 0:
		var heading := Route.travel_heading_at(x, z)
		if MinePlan.in_workings(x, z):
			heading = MinePlan.point(MinePlan.last_u).z
		for side: float in [-9.0, 9.0]:
			rock.fall(x + cos(heading) * side, z - sin(heading) * side, false, {"forced": true, "warning": 0.75})
	return true


func on_enemy_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if e.spec.id != SEAMEATER:
		return
	for n in 6:
		var angle := TAU * float(n) / 6.0
		var x := e.x + sin(angle) * 4.0
		var z := e.z + cos(angle) * 4.0
		if MinePlan.depth(x, z) > 1.5 and ctx.alive() < MineShift.ALIVE_LIMIT:
			ctx.spawn(GRUB, x, z, angle)
	ctx.dust(e.x, e.z, 4.0, 10, 3.0)


func _rock_landed(f: Rockfall.Fall, ctx: BiomeContext) -> void:
	shift.rock_landed(f, ctx)
	knocker.rock_landed(f, ctx)


# --- one changed habit each ---

func _think_powder(e: EnemySystem.Enemy, _dt: float, _ctx: BiomeContext) -> void:
	_powder[e] = Vector2(e.x, e.z)


# The Ore Runner clips any pit prop within four metres of its line, and so
# drops the roof behind itself.
func _think_runner(e: EnemySystem.Enemy, _dt: float, ctx: BiomeContext) -> void:
	for prop in MineShift.props:
		if not prop.done and (prop.x - e.x) * (prop.x - e.x) + (prop.z - e.z) * (prop.z - e.z) < 16.0:
			shift.snap(prop, ctx)


# The Crusher's drum takes pit props as it takes boulders.
func _think_crusher(e: EnemySystem.Enemy, _dt: float, ctx: BiomeContext) -> void:
	for prop in MineShift.props:
		if not prop.done and (prop.x - e.x) * (prop.x - e.x) + (prop.z - e.z) * (prop.z - e.z) < 30.0:
			shift.snap(prop, ctx)


# A runaway cart keeps to the cart track, westward, where a scarab would run
# straight; and it hits like a cart.
func _think_cart(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	if e.data == null:
		e.data = {"u": MinePlan.locate(e.x, e.z).x}
	var u: float = e.data["u"]
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	u -= speed * dt
	e.data["u"] = u
	var ahead := u - 7.0
	var to := MinePlan.point(ahead, MinePlan.cart_side(ahead) * 7.0)
	e.heading = SimMath.damp_angle(e.heading, atan2(to.x - e.x, to.y - e.z), 6.0, dt)
	e.blind_timer = 0.0 # nobody is driving it: smoke blinds no one
	var car := ctx.car
	var dx := car.x - e.x
	var dz := car.z - e.z
	var reach := e.spec.radius + 1.6
	if dx * dx + dz * dz < reach * reach and speed > 6.0:
		if ctx.hurt_car(CART_DAMAGE, "cart", e.x, e.z, true):
			ctx.shove_car(e.vx, e.vz, CART_SHOVE, SimMath.rand_signed(1.5))
		ctx.hurt_enemy(e, e.hp + 1.0)


# --- where raiders come from ---

# Along the galleries, from past the edge of the screen: never on a ring
# through the rock. Files come nose to tail down one gallery. What lives in
# the walls or comes down a borehole is handed to MineShift and refused here.
func place_spawn(x: float, z: float, role: String, kind: String, ctx: BiomeContext) -> Variant:
	MinePlan.ensure()
	if not MinePlan.valid:
		return Vector2(x, z)
	match kind:
		GRUB:
			shift.queue_arrival(kind, 1.2, false, ctx)
			return null
		SEAMEATER:
			shift.queue_arrival(kind, 3.0, false, ctx)
			return null
		SKIP:
			shift.queue_arrival(kind, 1.4, true, ctx)
			return null
	var car := ctx.car
	if not MinePlan.in_workings(car.x, car.z):
		return _place_off_the_path(x, z, role, ctx)
	var car_u := MinePlan.last_u
	var car_d := MinePlan.last_d
	# The next of a file follows the last one.
	if is_equal_approx(_file_time, ctx.time) and _file_kind == kind and _file_count < 24:
		_file_count += 1
		var next_u := _file_u + _file_dir * FILE_GAP * float(_file_count)
		var follow := MinePlan.open_point(next_u, _file_d, 1.5)
		if follow.is_finite():
			return Vector3(follow.x, follow.y, follow.z + (PI if _file_dir > 0.0 else 0.0))
	var dir := 1.0
	match role:
		"ahead", "path":
			dir = 1.0
		"behind":
			dir = -1.0
		_:
			var du := MinePlan.locate(x, z).x - car_u
			dir = signf(du) if absf(du) > 30.0 else (1.0 if randf() < 0.65 else -1.0)
	# "Ahead" is the way the car is going, when it is going west.
	var heading := MinePlan.point(car_u).z
	if car.vx * sin(heading) + car.vz * cos(heading) < -6.0 and role != "":
		dir = -dir
	var reach := randf_range(spawn_distance.x, spawn_distance.y)
	for attempt in 4:
		var u := car_u + dir * (reach + 18.0 * float(attempt))
		var lanes := MinePlan.lanes_at(u)
		var d := 0.0
		if role != "path" and lanes.size() > 1:
			# The gallery the car is in, more often than not.
			d = lanes[randi() % lanes.size()]
			if randf() < 0.5:
				for lane in lanes:
					if absf(lane - car_d) < absf(d - car_d):
						d = lane
		var at := MinePlan.open_point(u, d + SimMath.rand_signed(2.5), 2.5)
		if not at.is_finite():
			at = MinePlan.open_point(u, d, 2.0)
		if not at.is_finite() or (SimMath.view_active and SimMath.in_view(at.x, at.y, 8.0)):
			continue
		_file_time = ctx.time
		_file_kind = kind
		_file_u = u
		_file_d = d
		_file_dir = dir
		_file_count = 0
		return Vector3(at.x, at.y, at.z + (PI if dir > 0.0 else 0.0))
	return null


# The car is in the railway's tunnel or a room: floor out of sight to the east
# or west of it, at the spawner's distance.
func _place_off_the_path(x: float, z: float, role: String, ctx: BiomeContext) -> Variant:
	var car := ctx.car
	var dir := signf(x - car.x) if absf(x - car.x) > 30.0 else 1.0
	if role == "behind":
		dir = -1.0
	for attempt in 12:
		var out := randf_range(spawn_distance.x, spawn_distance.y) + 6.0 * float(attempt)
		var px := car.x + dir * out
		var pz := car.z + SimMath.rand_signed(8.0 + 6.0 * float(attempt))
		if MinePlan.depth(px, pz) < 3.0:
			continue
		if SimMath.view_active and SimMath.in_view(px, pz, 8.0):
			continue
		return Vector3(px, pz, -PI * 0.5 if dir > 0.0 else PI * 0.5)
	return null


# --- Scenery, obstacles and roads ---

func solid_at(x: float, z: float) -> bool:
	MinePlan.ensure()
	return MinePlan.depth(x, z) < 0.0


func lay_out_chunk(layout: ChunkLayout) -> void:
	MineRock.lay_out(layout)
	if not MinePlan.valid:
		return
	# Bad roof: one to three pit props on a chevroned floor. Knock one out
	# and the roof it held comes down.
	var from_u := MinePlan.u_at_x(layout.x0) - 40.0
	var to_u := MinePlan.u_at_x(layout.x0 + layout.size) + 40.0
	for patch in MinePlan.bad_roof_between(from_u, to_u):
		for n in int(patch.z):
			var at := MinePlan.point(patch.x + 7.0 * float(n), patch.y)
			if not layout.inside(at.x, at.y) or MinePlan.depth(at.x, at.y) < 2.2 or shift.sheltered(at.x, at.y):
				continue
			var before := layout.chunk.rooted.size()
			layout.set_down("deadTree", at.x, at.y, layout.rng.next() * TAU, 0.95)
			if layout.chunk.rooted.size() > before:
				MineShift.note_prop(layout.chunk.rooted.back())
	# Dressing, all of it against the walls: ore crystals to break for scrap,
	# mushrooms, and loose rock at the edges of the open places.
	for _try in 16:
		var x := layout.x0 + layout.rng.next() * layout.size
		var z := layout.z0 + layout.rng.next() * layout.size
		var depth := MinePlan.depth(x, z)
		if depth < 1.3 or depth > 6.0:
			continue
		var roomy := MinePlan.last_seg >= 0 and (MinePlan.segment_type(MinePlan.last_seg) == MinePlan.CAVERN or MinePlan.segment_type(MinePlan.last_seg) == MinePlan.HALL)
		var dice := layout.rng.next()
		if dice < 0.3 and depth < 3.5:
			layout.place("cactus", x, z, layout.rng.next() * TAU)
		elif dice < 0.45 and roomy and depth > 2.6:
			layout.place("rockB", x, z, layout.rng.next() * TAU, 0.45 + layout.rng.next() * 0.3)
		elif dice < 0.8:
			layout.add_mesh("shrub", SimMath.sim_transform(x, DesertTerrain.ground_height(x, z), z, layout.rng.next() * TAU))
		else:
			layout.add_mesh("pebble", SimMath.sim_transform(x, DesertTerrain.ground_height(x, z), z, layout.rng.next() * TAU))
