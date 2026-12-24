extends KeeperBust

# Tally of Last Pump, after her drawing: a long, lean, weathered face with a
# strong nose and heavy grey brows, an orange headscarf knotted behind her
# right ear with a stick of chalk tucked over it, her left eye clouded, and a
# sleeveless work shirt with the number patch. Three-quarter view, facing the
# viewer's right.

const SCARF := Color("#f0691f")
const HAIR := Color("#b9b8bc")
const BROW := Color("#b3b0b2")
const SHIRT := Color("#8d8090")
const PATCH := Color("#ece0c4")
const PATCH_INK := Color("#4b4e62")
const CHALK := Color("#f0e6cf")
const KNOT_AROUND_DEG := -146.0
const KNOT_HEIGHT := 0.092

const SCARF_EDGE: Array = [
	[-180.0, 0.08], [-130.0, 0.1], [-92.0, 0.146], [-55.0, 0.158], [0.0, 0.176], [55.0, 0.172], [92.0, 0.152], [130.0, 0.102], [180.0, 0.08],
]
const HAIRLINE: Array = [
	[-180.0, 0.055], [-128.0, 0.072], [-116.0, 0.134], [-92.0, 0.14], [-78.0, 0.112], [-62.0, 0.15], [-32.0, 0.164], [0.0, 0.168],
	[32.0, 0.164], [62.0, 0.15], [78.0, 0.112], [92.0, 0.14], [116.0, 0.134], [128.0, 0.072], [180.0, 0.055],
]


func _build() -> void:
	skin = Color("#a8673f")
	shadow_light = Color(0.56, 0.43, 0.5)
	key_from = Vector3(-0.12, 0.55, 0.83)
	ground_behind_lit = Color("#38595c")
	ground_behind_shadow = Color("#416466")
	# A long face: the eyes high, a long way down the nose, the jaw lean and
	# the chin strong.
	skull = [
		[-0.008, 0.052, 0.066, 0.040, 0.006, 2.0],
		[0.000, 0.050, 0.079, 0.034, 0.021, 2.4],
		[0.012, 0.044, 0.083, 0.018, 0.029, 2.5],
		[0.028, 0.032, 0.080, 0.000, 0.038, 2.4],
		[0.045, 0.016, 0.084, -0.028, 0.047, 2.4],
		[0.062, 0.010, 0.085, -0.060, 0.054, 2.4],
		[0.080, 0.010, 0.083, -0.086, 0.061, 2.4],
		[0.100, 0.015, 0.081, -0.099, 0.068, 2.4],
		[0.122, 0.005, 0.079, -0.105, 0.071, 2.4],
		[0.143, -0.005, 0.089, -0.106, 0.072, 2.4],
		[0.163, -0.012, 0.087, -0.103, 0.074, 2.3],
		[0.186, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.208, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.225, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.235, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	skull_top = Vector3(0.0, 0.239, -0.018)
	sculpt = [
		{"at": Vector3(0.033, 0.123, 0.077), "reach": 0.021, "push": Vector3(0.0, 0.0, -0.011)}, # eye sockets
		{"at": Vector3(0.055, 0.125, 0.06), "reach": 0.016, "push": Vector3(-0.004, 0.0, -0.005)}, # their outer corners
		{"at": Vector3(0.052, 0.099, 0.06), "reach": 0.02, "push": Vector3(0.007, 0.0, 0.009)}, # cheekbones
		{"at": Vector3(0.05, 0.06, 0.05), "reach": 0.026, "push": Vector3(-0.009, 0.0, -0.007)}, # the hollow under them
		{"at": Vector3(0.068, 0.15, 0.035), "reach": 0.024, "push": Vector3(-0.004, 0.0, 0.0)}, # temples
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.008, 0.08), "reach": 0.018, "push": Vector3(0.0, 0.0, 0.006)}, # chin
		{"at": Vector3(0.047, 0.034, 0.005), "reach": 0.02, "push": Vector3(0.003, -0.003, 0.0)}, # the corner of the jaw
	]
	eye_apart = 0.033
	eye_height = 0.1235
	eye_radius = 0.0172
	eye_depth = 0.0595

	head_skin()
	eye(-1.0, {"open_upper": 23.0, "open_lower": 16.0, "corner_in": -3.0, "corner_out": -6.0})
	eye(1.0, {"iris": Color("#e9e2d2"), "iris_rim": Color("#8a8478"), "pupil": Color("#d2cab8"), "open_upper": 21.0, "open_lower": 16.0, "corner_in": -3.0, "corner_out": -6.0})
	for side: float in [-1.0, 1.0]:
		brow(side, [[0.008, 0.142], [0.02, 0.15], [0.037, 0.1525], [0.052, 0.148], [0.062, 0.1395]], {"thick": 0.0044, "color": BROW})
		ear(side, {"at": Vector3(side * 0.074, 0.108, -0.006), "size": Vector3(0.0075, 0.035, 0.021)})
	nose({"top": 0.139, "tip": 0.068, "base": 0.063, "out": 0.036, "wide": 0.0195, "hump": 0.004, "bridge": 0.0082})
	mouth({"height": 0.044, "wide": 0.026, "droop": 0.0045, "upper": 0.0022, "lower": 0.0032, "color": Color("#8a4c35")})
	_weather()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.022, HAIR, {"around": 96, "rows": 10, "hem": INK})
	_comb(hair)
	add_part(hair, head, "Hair")
	var scarf := shell(func(around: float) -> float: return round_the_head(SCARF_EDGE, around), 0.06, SCARF, {"rim": 0.014, "folds": _scarf_folds, "hem": INK, "hem_drop": 0.0015})
	_crease_the_scarf(scarf)
	_knot(scarf)
	add_part(scarf, head, "Scarf")
	var chalk := BustKit.new()
	chalk.tube(PackedVector3Array([Vector3(-0.081, 0.131, -0.016), Vector3(-0.0775, 0.158, 0.03)]), Vector2(0.004, 0.004), 10, CHALK, Vector3.RIGHT)
	add_part(chalk, head, "Chalk", 0.8)

	neck()
	neck_cord(-1.0)
	neck_cord(1.0)
	neck_line([[0.004, -0.018], [0.008, -0.036], [0.006, -0.052]], 0.002)
	shoulders(SHIRT)
	arm(-1.0)
	arm(1.0)
	_shirt()


# The lines sixty years of sun have put on her.
func _weather() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.022, 0.07], [side * 0.03, 0.056], [side * 0.03, 0.04]], 0.0028) # nose to mouth
		crease([[side * 0.03, 0.04], [side * 0.031, 0.031]], 0.002) # below the corner of the mouth
		crease([[side * 0.017, 0.111], [side * 0.031, 0.1065], [side * 0.047, 0.111]], 0.0024) # under the eye
		crease([[side * 0.022, 0.104], [side * 0.034, 0.101], [side * 0.045, 0.104]], 0.0018)
		crease([[side * 0.05, 0.126], [side * 0.061, 0.1325]], 0.002) # crow's feet
		crease([[side * 0.051, 0.1225], [side * 0.063, 0.1235]], 0.002)
		crease([[side * 0.05, 0.119], [side * 0.06, 0.114]], 0.002)
		crease([[side * 0.05, 0.094], [side * 0.054, 0.07], [side * 0.047, 0.044]], 0.0026) # down the cheek
		crease([[side * 0.005, 0.144], [side * 0.0045, 0.155]], 0.0022) # between the brows
		crease([[side * 0.016, 0.137], [side * 0.032, 0.1415], [side * 0.05, 0.134]], 0.002) # the fold of the lid
	crease([[-0.036, 0.161], [0.0, 0.1645], [0.038, 0.161]], 0.0024) # across the forehead
	crease([[-0.022, 0.1685], [0.008, 0.171], [0.04, 0.1685]], 0.002)
	crease([[-0.013, 0.031], [0.0, 0.029], [0.013, 0.031]], 0.0024) # under the lip


# Strands, where her hair shows under the scarf: across the forehead and down
# in front of each ear.
func _comb(hair: BustKit) -> void:
	var strand := HAIR.darkened(0.45)
	for side: float in [-1.0, 1.0]:
		line_on(hair, [[0.03, 0.152], [0.024, 0.14], [0.02, 0.129]], 0.002, strand, side)
		line_on(hair, [[0.016, 0.154], [0.012, 0.144], [0.011, 0.135]], 0.002, strand, side)
		line_on(hair, [[side * 0.012, 0.172], [side * 0.03, 0.169], [side * 0.046, 0.163]], 0.0018, strand)


func _scarf_folds(around: float, up: float) -> float:
	return 0.01 * sin(deg_to_rad(around * 3.0 + up * 200.0)) * (1.0 - up * 0.6)


# The hem across the forehead, and the folds pulled back toward the knot.
func _crease_the_scarf(scarf: BustKit) -> void:
	var fold := SCARF.darkened(0.55)
	line_on(scarf, [[-0.058, 0.172], [-0.03, 0.186], [0.0, 0.191], [0.03, 0.189], [0.058, 0.182]], 0.0022, fold)
	for side: float in [-1.0, 1.0]:
		line_on(scarf, [[0.052, 0.177], [0.0, 0.165], [-0.04, 0.148], [-0.066, 0.124]], 0.0024, fold, side)
		line_on(scarf, [[0.035, 0.2], [-0.025, 0.171], [-0.07, 0.126]], 0.0024, fold, side)
		line_on(scarf, [[-0.005, 0.22], [-0.05, 0.188], [-0.085, 0.14]], 0.0024, fold, side)


# The knot behind her right ear and the two ends hanging from it.
func _knot(scarf: BustKit) -> void:
	var out := Vector3(sin(deg_to_rad(KNOT_AROUND_DEG)), 0.0, cos(deg_to_rad(KNOT_AROUND_DEG)))
	var at := skull_at(KNOT_HEIGHT, KNOT_AROUND_DEG, 0.13)
	scarf.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.024, 0.019, 0.024)), at), SCARF, 3)
	var along := out.cross(Vector3.DOWN)
	var ends: Array = [
		[at, at + Vector3(0.0, -0.035, 0.0) + out * 0.012 + along * 0.008, at + Vector3(0.0, -0.08, 0.0) + out * 0.012 + along * 0.014, at + Vector3(0.0, -0.128, 0.0) + out * 0.004 + along * 0.012],
		[at, at + Vector3(0.0, -0.03, 0.0) + out * 0.016 - along * 0.014, at + Vector3(0.0, -0.07, 0.0) + out * 0.024 - along * 0.026, at + Vector3(0.0, -0.108, 0.0) + out * 0.02 - along * 0.034],
	]
	for end: Array in ends:
		var path := BustKit.curve(PackedVector3Array(end), 5)
		var radii: Array = []
		for i in path.size():
			radii.append(Vector2(lerpf(0.011, 0.032, float(i) / float(path.size() - 1)), 0.0045))
		scarf.tube(path, radii, 12, SCARF, out)


# The open collar, the bare skin in it, and the patch with her own number.
func _shirt() -> void:
	decal([[-0.046, -0.06], [0.0, -0.058], [0.046, -0.06], [0.024, -0.1], [0.0, -0.138], [-0.024, -0.1]], skin, 0.002, true)
	chest_line([[-0.042, -0.073], [-0.02, -0.081], [-0.005, -0.078]], 0.0026, null, 0.0028) # collarbones
	chest_line([[0.042, -0.073], [0.02, -0.081], [0.005, -0.078]], 0.0026, null, 0.0028)
	for side: float in [-1.0, 1.0]:
		decal([[side * 0.047, -0.058], [side * 0.082, -0.066], [side * 0.094, -0.122], [side * 0.05, -0.112], [side * 0.002, -0.14]], SHIRT.lightened(0.06), 0.0055, true, 0.0026)
		chest_line([[side * 0.104, -0.088], [side * 0.12, -0.125], [side * 0.124, -0.17]], 0.0026, INK) # the pull of the cloth from the shoulder
		chest_line([[side * 0.06, -0.152], [side * 0.085, -0.172], [side * 0.1, -0.2]], 0.0024, INK)
	chest_line([[0.0, -0.142], [0.002, -0.2]], 0.0024, INK, MARK_LIFT, false)

	var middle := Vector2(0.08, -0.13)
	var lean := deg_to_rad(-4.0)
	var corners: Array = []
	for corner: Vector2 in [Vector2(-0.03, -0.019), Vector2(0.03, -0.019), Vector2(0.03, 0.019), Vector2(-0.03, 0.019)]:
		var at := middle + corner.rotated(lean)
		corners.append([at.x, at.y])
		var inward := middle + (corner * 0.8).rotated(lean)
		var outward := middle + (corner * 1.14).rotated(lean)
		chest_line([[inward.x, inward.y], [outward.x, outward.y]], 0.0024, INK, 0.006, false) # a stitch
	decal(corners, PATCH, 0.004, true, 0.002)
	for digit: float in [-1.0, 1.0]:
		var nought: Array = []
		for step in 13:
			var turn := TAU * float(step) / 12.0
			var at := middle + Vector2(digit * 0.0118 + cos(turn) * 0.0068, sin(turn) * 0.0105).rotated(lean)
			nought.append([at.x, at.y])
		chest_line(nought, 0.0034, PATCH_INK, 0.0052, false)
