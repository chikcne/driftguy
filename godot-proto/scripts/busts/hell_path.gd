extends KeeperBust

# Glim the Lamplighter, the oldest of the fifteen: tiny and upright, her face
# creased with soot, under a soot-black knitted cap with wisps of white hair,
# her eyes made huge by thick round spectacles. Seen from a little above, for
# she is looking up, holding a lit lantern out beside her face to see who has
# come in. Its gold is the only light: the far side of her falls into umber.

const CAP := Color("#4a423e")
const HAIR := Color("#f1ebdc")
const COAT := Color("#553c28")
const WICK := Color("#e0d2a6")
const IRON := Color("#5b4a3e")
const RIM := Color("#2a211c")
const GLASS := Color(1.0, 0.8, 0.36, 0.3)
const FLAME := Color(1.0, 0.97, 0.78, 0.0)
const LENS_GOLD := Color(1.0, 0.82, 0.36, 0.35)
const CAP_SWELL := 0.075
const HAND_SIZE := 0.8
const LANTERN := Vector3(0.138, 0.14, 0.19) # the middle of its glass

const CAP_EDGE: Array = [
	[-180.0, 0.075], [-125.0, 0.092], [-90.0, 0.128], [-55.0, 0.15], [0.0, 0.159],
	[55.0, 0.15], [90.0, 0.128], [125.0, 0.092], [180.0, 0.075],
]


func _build() -> void:
	skin = Color("#bd8a60")
	shadow_light = Color(0.42, 0.26, 0.16)
	key_from = Vector3(0.48, 0.15, 0.85)
	key_color = Color(1.0, 0.83, 0.5)
	ground_behind_lit = Color("#3f2c1e")
	ground_behind_shadow = Color("#231810")
	frame_middle = Vector3(0.022, 0.066, 0.0)
	frame_height = 0.46
	view_rise_deg = 14.0
	turn_deg = -8.0
	head_turn_deg = -10.0
	head_nod_deg = -8.0
	head_tilt_deg = 4.0
	line = Color("#2f1a12")
	# A small, old face: a big brow over sunken cheeks and a little pointed chin.
	skull = [
		[-0.008, 0.052, 0.064, 0.040, 0.005, 2.0],
		[0.000, 0.050, 0.075, 0.034, 0.016, 2.1],
		[0.012, 0.042, 0.079, 0.018, 0.025, 2.2],
		[0.028, 0.030, 0.077, 0.000, 0.036, 2.3],
		[0.045, 0.015, 0.081, -0.028, 0.046, 2.4],
		[0.062, 0.010, 0.083, -0.060, 0.054, 2.4],
		[0.080, 0.010, 0.082, -0.086, 0.062, 2.4],
		[0.097, 0.015, 0.081, -0.099, 0.069, 2.4],
		[0.115, 0.005, 0.079, -0.105, 0.072, 2.4],
		[0.135, -0.005, 0.087, -0.106, 0.073, 2.4],
		[0.158, -0.012, 0.086, -0.103, 0.074, 2.3],
		[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.035, 0.113, 0.078), "reach": 0.024, "push": Vector3(0.0, 0.0, -0.013)}, # eye sockets
		{"at": Vector3(0.052, 0.086, 0.06), "reach": 0.018, "push": Vector3(0.005, 0.0, 0.008)}, # cheekbones
		{"at": Vector3(0.044, 0.052, 0.052), "reach": 0.022, "push": Vector3(-0.006, 0.0, -0.007)}, # the hollow under them
		{"at": Vector3(0.0, 0.05, 0.083), "reach": 0.024, "push": Vector3(0.0, 0.0, 0.003)}, # the muzzle
		{"at": Vector3(0.0, 0.006, 0.078), "reach": 0.016, "push": Vector3(0.0, 0.0, 0.006)}, # chin
	]
	eye_apart = 0.035
	eye_height = 0.113
	eye_radius = 0.0205
	eye_depth = 0.0525
	eye_white = Color("#f3e3bd")
	chest = [
		[-0.486, -0.02, 0.075, -0.095, 0.11, 2.4],
		[-0.306, -0.02, 0.082, -0.1, 0.116, 2.4],
		[-0.186, -0.02, 0.082, -0.1, 0.122, 2.4],
		[-0.121, -0.025, 0.07, -0.098, 0.124, 2.4],
		[-0.084, -0.03, 0.054, -0.09, 0.114, 2.3],
		[-0.058, -0.03, 0.042, -0.082, 0.09, 2.2],
		[-0.038, -0.03, 0.03, -0.074, 0.058, 2.0],
	]

	head_skin()
	for side: float in [-1.0, 1.0]:
		# Wide open and looking up at whoever it is, with the lantern in them.
		eye(side, {"iris": Color(0.78, 0.5, 0.16, 0.6), "iris_rim": Color("#4a2a12"), "gaze": Vector3(0.3, 0.1, 0.95),
			"open_upper": 27.0, "open_lower": 17.0, "corner_in": -3.0, "corner_out": -4.0, "glint": Color(1.0, 0.92, 0.6, 0.0)})
		brow(side, [[0.012, 0.1475], [0.026, 0.1545], [0.042, 0.157], [0.056, 0.152], [0.065, 0.1445]], {"thick": 0.003, "color": HAIR})
		ear(side, {"at": Vector3(side * 0.071, 0.098, -0.006), "size": Vector3(0.007, 0.032, 0.019)})
	nose({"top": 0.128, "tip": 0.075, "base": 0.07, "out": 0.031, "wide": 0.019, "hump": 0.003, "bridge": 0.0072})
	mouth({"height": 0.047, "wide": 0.021, "droop": -0.0032, "upper": 0.0012, "lower": 0.0022, "color": skin.darkened(0.3)})
	_creases()
	glasses({"shape": "round", "size": Vector2(0.0275, 0.0275), "height": 0.1125, "stand": 0.0085, "wire": 0.0021, "rim": RIM, "wrap_deg": 6.0, "marks": _lantern_in_the_lenses()})

	var cap := shell(func(around: float) -> float: return round_the_head(CAP_EDGE, around), CAP_SWELL, CAP, {"around": 96, "rows": 14, "rim": 0.022, "folds": _ribs, "hem": INK})
	_knit(cap)
	add_part(cap, head, "Cap")
	_wisps()

	neck([[0.07, 0.036, 0.04, -0.02], [0.0, 0.035, 0.038, -0.022], [-0.05, 0.04, 0.042, -0.03], [-0.1, 0.048, 0.05, -0.036]])
	neck_line([[-0.012, -0.004], [-0.016, -0.03], [-0.012, -0.055]], 0.0022)
	neck_line([[0.014, -0.006], [0.019, -0.03], [0.015, -0.052]], 0.0022)
	shoulders(COAT)
	arm(-1.0, {"at": Vector3(-0.112, -0.146, -0.03), "color": COAT, "thick": 0.8})
	_coat()
	_lantern()


# Eighty-four years of them, and the soot is in every one.
func _creases() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.019, 0.072], [side * 0.029, 0.058], [side * 0.03, 0.042], [side * 0.027, 0.03]], 0.0028) # nose to mouth
		crease([[side * 0.024, 0.04], [side * 0.026, 0.028], [side * 0.022, 0.018]], 0.0022) # below the corner of the mouth
		crease([[side * 0.046, 0.08], [side * 0.047, 0.064], [side * 0.04, 0.048]], 0.0024) # the hollow of the cheek
		crease([[side * 0.02, 0.082], [side * 0.036, 0.079], [side * 0.052, 0.085]], 0.0022) # under the spectacles
		crease([[side * 0.006, 0.147], [side * 0.0055, 0.157]], 0.0022) # between the brows
		crease([[side * 0.063, 0.118], [side * 0.069, 0.123]], 0.002) # past the rims, at the temple
		for pleat: float in [0.006, 0.013]: # the lips, drawn in
			crease([[side * pleat, 0.0525], [side * pleat * 1.1, 0.057]], 0.0016)
			crease([[side * pleat, 0.0405], [side * pleat * 1.15, 0.036]], 0.0016)
	crease([[-0.03, 0.1535], [0.0, 0.1565], [0.032, 0.1535]], 0.0022) # across the forehead, under the cap
	crease([[-0.011, 0.029], [0.0, 0.027], [0.011, 0.029]], 0.0022) # under the lip
	crease([[-0.006, 0.0125], [0.0, 0.011], [0.006, 0.0125]], 0.002) # the chin


# The lantern's gold, lying in the side of each lens that faces it.
func _lantern_in_the_lenses() -> Array:
	var marks: Array = []
	for side: float in [-1.0, 1.0]:
		var sliver: Array = []
		for step in 13:
			var turn := deg_to_rad(-52.0 + 104.0 * float(step) / 12.0 + 12.0)
			sliver.append([cos(turn) * 0.95, sin(turn) * 0.95])
		marks.append({"side": side, "outline": sliver, "color": LENS_GOLD})
		var spark: Array = []
		for step in 10:
			var turn := TAU * float(step) / 10.0
			spark.append([0.42 + cos(turn) * 0.1, 0.5 + sin(turn) * 0.1])
		marks.append({"side": side, "outline": spark, "color": FLAME})
	return marks


func _ribs(around: float, up: float) -> float:
	return 0.007 * sin(deg_to_rad(around * 15.0)) * (1.0 - up * 0.85)


# The ribs of the knitting, and the cuff turned up round its edge.
func _knit(cap: BustKit) -> void:
	var rib := CAP.lightened(0.16)
	for x: float in [-0.058, -0.038, -0.018, 0.002, 0.022, 0.042, 0.06]:
		line_on(cap, [[x, 0.183], [x * 0.86, 0.207], [x * 0.62, 0.225]], 0.0018, rib)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.07, -0.045, -0.02, 0.005, 0.03]:
			line_on(cap, [[z, 0.165 + 0.012 * absf(z + 0.02) / 0.05], [z * 0.85 - 0.003, 0.2], [z * 0.62 - 0.008, 0.221]], 0.0018, rib, side)
	var cuff := PackedVector3Array()
	for step in 72:
		var around := -180.0 + 360.0 * float(step) / 72.0
		cuff.append(skull_at(round_the_head(CAP_EDGE, around) + 0.011, around, CAP_SWELL + 0.03))
	cap.hoop(cuff, Vector2(0.0045, 0.0125), 8, CAP.lightened(0.07), Vector3.UP)


# White hair that the cap does not hold: thin at the temples and the nape,
# with wisps of it adrift.
func _wisps() -> void:
	var under: Array = [[-180.0, 0.05], [-125.0, 0.064], [-104.0, 0.1], [-80.0, 0.112], [-62.0, 0.146], [0.0, 0.158], [62.0, 0.146], [80.0, 0.112], [104.0, 0.1], [125.0, 0.064], [180.0, 0.05]]
	var hair := shell(func(around: float) -> float: return round_the_head(under, around), 0.026, HAIR, {"around": 96, "rows": 8, "hem": INK})
	add_part(hair, head, "Hair", 0.7)
	var kit := BustKit.new()
	var strands: Array = [
		[-60.0, 0.146, Vector3(-0.008, -0.014, 0.008), Vector3(-0.02, -0.022, 0.006), Vector3(-0.022, -0.036, 0.0)],
		[-76.0, 0.12, Vector3(-0.014, -0.012, 0.004), Vector3(-0.022, -0.03, 0.01), Vector3(-0.016, -0.046, 0.016)],
		[-112.0, 0.09, Vector3(-0.016, -0.014, -0.006), Vector3(-0.03, -0.022, -0.004), Vector3(-0.036, -0.012, 0.0)],
		[-30.0, 0.157, Vector3(-0.004, -0.008, 0.008), Vector3(-0.012, -0.012, 0.008), Vector3(-0.018, -0.008, 0.006)],
		[64.0, 0.144, Vector3(0.01, -0.014, 0.008), Vector3(0.022, -0.024, 0.004), Vector3(0.026, -0.04, 0.0)],
		[80.0, 0.118, Vector3(0.014, -0.012, 0.002), Vector3(0.024, -0.03, 0.008), Vector3(0.02, -0.048, 0.014)],
		[114.0, 0.088, Vector3(0.016, -0.014, -0.008), Vector3(0.03, -0.02, -0.006), Vector3(0.038, -0.01, 0.0)],
		[24.0, 0.157, Vector3(0.006, -0.008, 0.008), Vector3(0.016, -0.01, 0.008), Vector3(0.022, -0.004, 0.006)],
	]
	for strand: Array in strands:
		var root := skull_at(float(strand[1]) + 0.004, float(strand[0]), 0.035)
		var path := BustKit.curve(PackedVector3Array([root, root + (strand[2] as Vector3), root + (strand[3] as Vector3), root + (strand[4] as Vector3)]), 6)
		var radii: Array = []
		for i in path.size():
			var along := float(i) / float(path.size() - 1)
			radii.append(Vector2(lerpf(0.0028, 0.0005, along), 0.0016))
		var out := Vector3(root.x - skull_middle.x, 0.0, root.z - skull_middle.z).normalized()
		kit.tube(path, radii, 6, HAIR, out)
	add_part(kit, head, "Wisps", 0.0)


# The long coat, its collar up, sewn all over with lamp wicks like a fringe.
func _coat() -> void:
	var up := collar({"color": COAT.lightened(0.07), "low": -0.08, "high": -0.008, "front": -0.046, "gap_deg": 30.0, "wide": Vector2(0.054, 0.054), "flare": 0.016, "middle": -0.03})
	add_part(up, self, "Collar")
	chest_line([[0.0, -0.085], [0.002, -0.16], [0.0, -0.3]], 0.0028, INK, MARK_LIFT, false) # where it closes
	for row in 6:
		var height := -0.088 - 0.034 * float(row)
		var reach := 0.07 + 0.012 * float(mini(row, 3))
		var count := 7 + mini(row, 2)
		for i in count:
			var x := lerpf(-reach, reach, (float(i) + (0.5 if row % 2 == 1 else 0.25)) / float(count))
			if absf(x) < 0.007:
				continue
			var sway := 0.005 * sin(float(row * 7 + i * 5))
			chest_line([[x, height], [x + sway * 0.5, height - 0.015], [x + sway, height - 0.031]], 0.0044, WICK, 0.0014)
			chest_line([[x - 0.0035, height + 0.001], [x + 0.0035, height - 0.001]], 0.002, INK, 0.0022, false) # the stitch that holds it


# The lantern, held out at the stretch of her left arm, and the hand on it.
func _lantern() -> void:
	var grip := LANTERN + Vector3(0.0, 0.088, 0.0)
	var toward := Vector3(-0.78, 0.62, 0.0).normalized()
	var palm := Vector3(0.1, 0.1, 1.0)
	var across := toward.cross(palm.normalized()).normalized()
	var faces := across.cross(toward)
	var wrist := grip - toward * 0.1 * HAND_SIZE - faces * 0.03 * HAND_SIZE
	var fist := hand({"wrist": wrist, "toward": toward, "palm": palm, "left": true, "curl": [0.75, 0.88, 0.9, 0.92, 0.94], "size": HAND_SIZE, "spread": 0.1})
	limb([Vector3(0.118, -0.121, -0.02), Vector3(0.3, 0.0, 0.07), wrist - toward * 0.01], [0.04, 0.034, 0.027], COAT, self, "LanternSleeve")
	# Old burns, shiny where the knuckles catch the flame.
	var shine := BustKit.new()
	for knuckle: Array in [[-0.031, 0.07], [-0.0105, 0.079], [0.01, 0.073], [0.03, 0.057]]:
		var long: float = knuckle[1]
		var at := Vector3(knuckle[0], 0.09 - absf(-float(knuckle[0]) + 0.004) * 0.35 + long * 0.46 * 0.3 + 0.003, long * 0.46 * 0.95 + 0.0075) * HAND_SIZE
		shine.blob(Transform3D(fist.basis.scaled_local(Vector3(0.0034, 0.0026, 0.0018)), fist * at), Color(1.0, 0.9, 0.7, 0.55), 1)
	var shines := add_part(shine, self, "BurnShine", 0.0)

	var lamp := BustKit.new()
	lamp.crease_deg = 50.0
	var down := Vector3.DOWN
	lamp.tube(PackedVector3Array([LANTERN + down * 0.034, LANTERN + down * 0.042, LANTERN + down * 0.062]), [Vector2(0.021, 0.021), Vector2(0.03, 0.03), Vector2(0.031, 0.031)], 20, IRON, Vector3.BACK) # the font
	lamp.tube(PackedVector3Array([LANTERN - down * 0.034, LANTERN - down * 0.044, LANTERN - down * 0.052, LANTERN - down * 0.066]), [Vector2(0.021, 0.021), Vector2(0.024, 0.024), Vector2(0.013, 0.013), Vector2(0.011, 0.011)], 20, IRON, Vector3.BACK) # the cap and its chimney
	for side: float in [-1.0, 1.0]:
		# The guard wires, and the bail up to her hand.
		lamp.tube(BustKit.curve(PackedVector3Array([LANTERN + Vector3(side * 0.029, -0.04, 0.0), LANTERN + Vector3(side * 0.037, 0.0, 0.0), LANTERN + Vector3(side * 0.024, 0.042, 0.0)]), 6), Vector2(0.0019, 0.0019), 6, IRON, Vector3.BACK)
		lamp.tube(BustKit.curve(PackedVector3Array([LANTERN + Vector3(side * 0.024, 0.042, 0.0), LANTERN + Vector3(side * 0.03, 0.066, 0.0), grip]), 6), Vector2(0.0017, 0.0017), 6, IRON, Vector3.BACK)
	var lamp_part := add_part(lamp, self, "Lantern", 0.75)
	var glass := BustKit.new()
	glass.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.03, 0.037, 0.03)), LANTERN), GLASS, 3)
	var glass_part := add_part(glass, self, "LanternGlass", 0.7)
	# The flame, the brightest thing in the picture.
	var flame := BustKit.new()
	var to_viewer := Vector3(0.0, 0.25, 1.0).normalized()
	var flat_rise := Vector3.UP - to_viewer * to_viewer.y
	var tongue := PackedVector3Array()
	for step in 20:
		var turn := TAU * float(step) / 20.0
		var tall := 0.021 if sin(turn) > 0.0 else 0.009
		tongue.append(LANTERN + to_viewer * 0.0315 + Vector3.RIGHT * cos(turn) * 0.0085 * (1.0 - 0.55 * maxf(sin(turn), 0.0)) + flat_rise.normalized() * (sin(turn) * tall - 0.004))
	flame.plate(tongue, FLAME, to_viewer)
	var flame_part := add_part(flame, self, "Flame", 0.0)
	# The lantern is the light: nothing about it throws a shadow on her, and
	# nor do the rims of her spectacles into her eyes.
	for part: Node in [shines, lamp_part, glass_part, flame_part, get_node("Hand"), get_node("LanternSleeve"), head.get_node("Spectacles"), head.get_node("Lenses")]:
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
