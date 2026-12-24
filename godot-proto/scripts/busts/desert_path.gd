extends KeeperBust

# Tally of Last Pump: lean and weathered, an orange headscarf knotted behind
# her right ear, a stick of chalk tucked over it, her left eye clouded, a
# sleeveless work shirt with the number patch. Three-quarter view, facing the
# viewer's right, in warm morning light with the pump's teal wall behind.

const SCARF := Color("#ee6a22")
const HAIR := Color("#aaa9b0")
const SHIRT := Color("#8f8394")
const PATCH := Color("#ece0c4")
const PATCH_INK := Color("#4b4e62")
const CHALK := Color("#efe4cb")
const KNOT_AROUND_DEG := -146.0
const KNOT_HEIGHT := 0.09

const SCARF_EDGE: Array = [
	[-180.0, 0.078], [-130.0, 0.098], [-92.0, 0.141], [-55.0, 0.152], [0.0, 0.17], [55.0, 0.167], [92.0, 0.147], [130.0, 0.1], [180.0, 0.078],
]
const HAIRLINE: Array = [
	[-180.0, 0.055], [-128.0, 0.072], [-116.0, 0.13], [-92.0, 0.136], [-78.0, 0.11], [-62.0, 0.146], [-32.0, 0.159], [0.0, 0.162],
	[32.0, 0.159], [62.0, 0.146], [78.0, 0.11], [92.0, 0.136], [116.0, 0.13], [128.0, 0.072], [180.0, 0.055],
]


func _build() -> void:
	skin = Color("#a26442")
	key_color = Color(1.0, 0.97, 0.91)
	shadow_light = Color(0.42, 0.46, 0.62)
	rim_light = Color(0.95, 0.55, 0.25)
	ground_behind_lit = Color("#24403f")
	ground_behind_shadow = Color("#3e6264")
	_chalk_the_wall()
	# A lean face: the jaw narrower than the cheekbones, and hollow under them.
	for row: Array in [[1, 0.017], [2, 0.027], [3, 0.039], [4, 0.05], [5, 0.056]]:
		skull[row[0]][4] = row[1]
	sculpt[3]["push"] = Vector3(-0.008, 0.0, -0.004)

	head_skin()
	eye(-1.0, {"iris": Color("#4a2c1a"), "open_upper": 22.0, "open_lower": 16.0})
	eye(1.0, {"iris": Color("#e9dfcc"), "iris_rim": Color("#8a8478"), "pupil": Color("#cfc6b4"), "open_upper": 20.0, "open_lower": 16.0})
	for side: float in [-1.0, 1.0]:
		brow(side, [[0.009, 0.1305], [0.022, 0.1355], [0.038, 0.137], [0.051, 0.1335], [0.058, 0.1285]])
		ear(side)
	nose({"out": 0.028, "hump": 0.003})
	mouth({"droop": 0.0035, "upper": 0.002, "lower": 0.003})
	_weather()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.022, HAIR, {"around": 36, "rows": 5, "dabs": 2.0})
	_comb(hair)
	add_part(hair, head, "Hair")
	var scarf := shell(func(around: float) -> float: return round_the_head(SCARF_EDGE, around), 0.055, SCARF, {"around": 28, "rows": 6, "rim": 0.012, "folds": _scarf_folds})
	_knot(scarf)
	_crease_the_scarf(scarf)
	add_part(scarf, head, "Scarf")
	var chalk := BustKit.new()
	chalk.dabs = 0.4
	chalk.tube(PackedVector3Array([Vector3(-0.081, 0.127, -0.016), Vector3(-0.0775, 0.153, 0.03)]), Vector2(0.0038, 0.0038), 6, CHALK, Vector3.RIGHT)
	add_part(chalk, head, "Chalk")

	neck()
	neck_cord(-1.0)
	neck_cord(1.0)
	shoulders(SHIRT)
	arm(-1.0)
	arm(1.0)
	_shirt()


func skin_at(point: Vector3) -> Color:
	# Darker round the eyes, redder on the cheekbones.
	var socket := exp(-Vector2(absf(point.x) - eye_apart, point.y - eye_height).length_squared() / 0.0004) if point.z > 0.03 else 0.0
	var cheek := exp(-Vector2(absf(point.x) - 0.05, point.y - 0.09).length_squared() / 0.0005) if point.z > 0.02 else 0.0
	return skin.lerp(Color("#7c4630"), socket * 0.55).lerp(Color("#ad5c40"), cheek * 0.5)


# The lines sixty years of sun have put on her.
func _weather() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.021, 0.073], [side * 0.028, 0.058], [side * 0.0275, 0.042]], 0.0026) # nose to mouth
		crease([[side * 0.017, 0.105], [side * 0.03, 0.1005], [side * 0.044, 0.1045]], 0.002) # under the eye
		crease([[side * 0.047, 0.118], [side * 0.057, 0.1235]], 0.0016) # crow's feet
		crease([[side * 0.048, 0.115], [side * 0.059, 0.1155]], 0.0016)
		crease([[side * 0.047, 0.112], [side * 0.056, 0.107]], 0.0016)
		crease([[side * 0.048, 0.09], [side * 0.051, 0.066], [side * 0.045, 0.042]], 0.0022) # down the cheek
		crease([[side * 0.005, 0.1335], [side * 0.0045, 0.1425]], 0.0018) # between the brows
		crease([[side * 0.017, 0.1265], [side * 0.031, 0.1295], [side * 0.046, 0.1245]], 0.0016) # the fold of the lid
	crease([[-0.034, 0.1515], [0.0, 0.155], [0.034, 0.1515]], 0.002)
	crease([[-0.013, 0.0335], [0.0, 0.0315], [0.013, 0.0335]], 0.002)


# Strands, where her hair shows under the scarf: across the forehead and down
# in front of each ear.
func _comb(hair: BustKit) -> void:
	var strand := HAIR.darkened(0.35)
	for side: float in [-1.0, 1.0]:
		line_on(hair, [[0.03, 0.148], [0.024, 0.136], [0.02, 0.126]], 0.0016, strand, side)
		line_on(hair, [[0.016, 0.15], [0.012, 0.14], [0.011, 0.131]], 0.0016, strand, side)
		line_on(hair, [[side * 0.012, 0.166], [side * 0.03, 0.163], [side * 0.046, 0.157]], 0.0014, strand)


func _scarf_folds(around: float, up: float) -> float:
	return 0.016 * sin(deg_to_rad(around * 3.0 + up * 200.0)) * (1.0 - up * 0.6)


# The hem across the forehead, and the folds pulled back toward the knot.
func _crease_the_scarf(scarf: BustKit) -> void:
	var fold := SCARF.darkened(0.3)
	line_on(scarf, [[-0.058, 0.166], [-0.03, 0.18], [0.0, 0.185], [0.03, 0.183], [0.058, 0.176]], 0.0018, fold)
	for side: float in [-1.0, 1.0]:
		line_on(scarf, [[0.052, 0.171], [0.0, 0.159], [-0.04, 0.142], [-0.066, 0.12]], 0.002, fold, side)
		line_on(scarf, [[0.035, 0.194], [-0.025, 0.165], [-0.07, 0.122]], 0.002, fold, side)
		line_on(scarf, [[-0.005, 0.214], [-0.05, 0.182], [-0.085, 0.135]], 0.002, fold, side)


# The knot behind her right ear and the two ends hanging from it.
func _knot(scarf: BustKit) -> void:
	var out := Vector3(sin(deg_to_rad(KNOT_AROUND_DEG)), 0.0, cos(deg_to_rad(KNOT_AROUND_DEG)))
	var at := skull_at(KNOT_HEIGHT, KNOT_AROUND_DEG, 0.13)
	scarf.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.024, 0.019, 0.024)), at), SCARF.darkened(0.08), 0.18, 2, 1)
	var along := out.cross(Vector3.DOWN)
	var ends: Array = [
		[at, at + Vector3(0.0, -0.035, 0.0) + out * 0.012 + along * 0.008, at + Vector3(0.0, -0.08, 0.0) + out * 0.012 + along * 0.014, at + Vector3(0.0, -0.128, 0.0) + out * 0.004 + along * 0.012],
		[at, at + Vector3(0.0, -0.03, 0.0) + out * 0.016 - along * 0.014, at + Vector3(0.0, -0.07, 0.0) + out * 0.024 - along * 0.026, at + Vector3(0.0, -0.108, 0.0) + out * 0.02 - along * 0.034],
	]
	for end: Array in ends:
		var path := BustKit.curve(PackedVector3Array(end), 2)
		var radii: Array = []
		for i in path.size():
			radii.append(Vector2(lerpf(0.011, 0.031, float(i) / float(path.size() - 1)), 0.004))
		scarf.tube(path, radii, 6, SCARF.darkened(0.04), out)


# The open collar, the bare skin in it, and the patch with her own number.
func _shirt() -> void:
	decal([[-0.046, -0.06], [0.0, -0.058], [0.046, -0.06], [0.024, -0.1], [0.0, -0.138], [-0.024, -0.1]], skin, 0.002, true)
	chest_line([[-0.04, -0.074], [-0.02, -0.081], [-0.006, -0.079]], 0.002, null, 0.0028) # collarbones
	chest_line([[0.04, -0.074], [0.02, -0.081], [0.006, -0.079]], 0.002, null, 0.0028)
	for side: float in [-1.0, 1.0]:
		var lapel: Array = [[side * 0.047, -0.058], [side * 0.08, -0.066], [side * 0.09, -0.12], [side * 0.05, -0.115], [side * 0.002, -0.14]]
		decal(lapel, SHIRT.darkened(0.3), 0.0035, true)
		decal(lapel, SHIRT.lightened(0.1), 0.006, true)
	chest_line([[0.0, -0.142], [0.002, -0.2]], 0.002, SHIRT.darkened(0.4), MARK_LIFT, false)
	for side: float in [-1.0, 1.0]: # the pull of the cloth from the shoulders
		chest_line([[side * 0.1, -0.09], [side * 0.118, -0.125], [side * 0.122, -0.165]], 0.0022, SHIRT.darkened(0.3))
		chest_line([[side * 0.06, -0.15], [side * 0.085, -0.17], [side * 0.1, -0.2]], 0.0022, SHIRT.darkened(0.3))

	var middle := Vector2(0.08, -0.13)
	var lean := deg_to_rad(-4.0)
	var corners: Array = []
	for corner: Vector2 in [Vector2(-0.03, -0.019), Vector2(0.03, -0.019), Vector2(0.03, 0.019), Vector2(-0.03, 0.019)]:
		var at := middle + corner.rotated(lean)
		corners.append([at.x, at.y])
		var inward := middle + (corner * 0.82).rotated(lean)
		var outward := middle + (corner * 1.12).rotated(lean)
		chest_line([[inward.x, inward.y], [outward.x, outward.y]], 0.0022, PATCH_INK.darkened(0.3), 0.0052, false) # a stitch
	decal(corners, PATCH, 0.004, true)
	for digit: float in [-1.0, 1.0]:
		var nought: Array = []
		for step in 13:
			var turn := TAU * float(step) / 12.0
			var at := middle + Vector2(digit * 0.0118 + cos(turn) * 0.0068, sin(turn) * 0.0105).rotated(lean)
			nought.append([at.x, at.y])
		chest_line(nought, 0.0034, PATCH_INK, 0.0048, false)


# Tally marks on the wall behind her, as on the wall of her garage.
func _chalk_the_wall() -> void:
	ground_mark_width = 0.006
	ground_mark_color = Color(0.87, 0.84, 0.75, 0.2)
	var groups: Array[Vector2] = [
		Vector2(-0.235, 0.235), Vector2(-0.14, 0.25), Vector2(-0.245, 0.11), Vector2(0.15, 0.25), Vector2(0.245, 0.24),
		Vector2(0.2, 0.125), Vector2(0.255, 0.01), Vector2(-0.255, -0.02),
	]
	for i in groups.size():
		var at := groups[i]
		var strokes := 4 if i % 3 != 1 else 3
		for stroke in strokes:
			var x := at.x + (float(stroke) - 1.5) * 0.017
			var slant := (SimMath.hash2(i, stroke) - 0.5) * 0.012
			ground_marks.append(PackedVector2Array([Vector2(x + slant, at.y + 0.032), Vector2(x - slant, at.y - 0.032)]))
		if strokes == 4:
			ground_marks.append(PackedVector2Array([Vector2(at.x - 0.04, at.y - 0.016), Vector2(at.x + 0.04, at.y + 0.018)]))
