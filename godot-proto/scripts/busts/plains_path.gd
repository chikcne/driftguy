extends KeeperBust

# Ma Dray of the Long Barn: short, broad and heavy, brown as a saddle, under a
# wide straw hat that puts her pale eyes in shadow. Seen from a little below,
# laughing, with a rope she is splicing in her hands at the bottom of the
# picture: the left one two fingers short.

const STRAW := Color("#dcb561")
const STRAW_UNDER := Color("#a9803c")
const BAND := Color("#5b3a22")
const HAIR := Color("#b9b4ac")
const COAT := Color("#a48c5c")
const APRON := Color("#ddd2b8")
const ROPE := Color("#cdb47c")
const HORN := Color("#eadfc4")
const HAT_SWELL := 0.075
const HAND_SIZE := 1.12

const HAIRLINE: Array = [
	[-180.0, 0.05], [-128.0, 0.066], [-104.0, 0.118], [-80.0, 0.128], [-58.0, 0.16], [0.0, 0.17],
	[58.0, 0.16], [80.0, 0.128], [104.0, 0.118], [128.0, 0.066], [180.0, 0.05],
]


func _build() -> void:
	skin = Color("#96592f")
	shadow_light = Color(0.5, 0.38, 0.4)
	key_from = Vector3(-0.5, 0.62, 0.62)
	key_color = Color(1.0, 0.95, 0.84)
	ground_behind_lit = Color("#6f6243")
	ground_behind_shadow = Color("#57503d")
	frame_middle = Vector3(0.0, 0.046, 0.0)
	frame_height = 0.57
	view_rise_deg = -8.0
	turn_deg = 12.0
	head_turn_deg = 16.0
	head_nod_deg = -7.0
	head_tilt_deg = -3.0
	jaw_drop = 0.012
	# A broad face: wide through the jaw and the cheeks, with a second chin.
	skull = [
		[-0.008, 0.050, 0.068, 0.030, 0.022, 2.0],
		[0.000, 0.048, 0.078, 0.026, 0.034, 2.2],
		[0.012, 0.042, 0.082, 0.014, 0.046, 2.3],
		[0.028, 0.030, 0.082, 0.000, 0.058, 2.4],
		[0.045, 0.015, 0.086, -0.028, 0.066, 2.4],
		[0.062, 0.010, 0.087, -0.060, 0.071, 2.4],
		[0.080, 0.010, 0.085, -0.086, 0.074, 2.4],
		[0.097, 0.015, 0.082, -0.099, 0.075, 2.4],
		[0.115, 0.005, 0.079, -0.105, 0.075, 2.4],
		[0.135, -0.005, 0.087, -0.106, 0.075, 2.4],
		[0.158, -0.012, 0.086, -0.103, 0.075, 2.3],
		[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.032, 0.116, 0.078), "reach": 0.019, "push": Vector3(0.0, 0.0, -0.01)}, # eye sockets
		{"at": Vector3(0.05, 0.09, 0.062), "reach": 0.024, "push": Vector3(0.005, 0.002, 0.011)}, # cheeks, pushed up by the laugh
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.003)}, # the muzzle
		{"at": Vector3(0.0, 0.006, 0.08), "reach": 0.02, "push": Vector3(0.0, 0.0, 0.005)}, # chin
	]
	eye_apart = 0.033
	eye_height = 0.117
	chest = [
		[-0.50, -0.02, 0.118, -0.118, 0.178, 2.6],
		[-0.32, -0.02, 0.128, -0.122, 0.186, 2.6],
		[-0.20, -0.02, 0.124, -0.122, 0.19, 2.6],
		[-0.128, -0.025, 0.1, -0.118, 0.19, 2.5],
		[-0.088, -0.03, 0.074, -0.108, 0.176, 2.4],
		[-0.06, -0.03, 0.052, -0.096, 0.13, 2.2],
		[-0.04, -0.03, 0.036, -0.086, 0.078, 2.0],
	]

	head_skin()
	for side: float in [-1.0, 1.0]:
		# Pale blue, and a little brighter than the shadow they sit in.
		eye(side, {"iris": Color(0.6, 0.83, 0.93, 0.7), "iris_rim": Color("#3f6077"), "open_upper": 13.0, "open_lower": 6.0, "corner_in": -4.0, "corner_out": 1.0})
		brow(side, [[0.01, 0.137], [0.024, 0.1445], [0.04, 0.1465], [0.054, 0.142], [0.064, 0.134]], {"thick": 0.004, "color": HAIR})
		ear(side, {"at": Vector3(side * 0.077, 0.104, -0.006)})
	nose({"top": 0.132, "tip": 0.076, "base": 0.071, "out": 0.029, "wide": 0.0225, "hump": 0.001, "bridge": 0.0085})
	mouth({"height": 0.053, "wide": 0.033, "droop": -0.007, "open": 0.024, "upper": 0.002, "lower": 0.0034, "color": Color("#7c3f2b"),
		"teeth": 0.0075, "tooth_lines": 3, "lower_teeth": 0.003, "tongue": Color("#b8584a")})
	_weather()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.03, HAIR, {"around": 96, "rows": 10, "hem": INK})
	add_part(hair, head, "Hair")
	_hat()

	neck([[0.07, 0.052, 0.056, -0.02], [0.0, 0.055, 0.057, -0.022], [-0.05, 0.062, 0.062, -0.03], [-0.1, 0.07, 0.068, -0.036]])
	shoulders(COAT)
	arm(-1.0, {"at": Vector3(-0.176, -0.16, -0.03), "color": COAT, "thick": 1.12})
	arm(1.0, {"at": Vector3(0.176, -0.16, -0.03), "color": COAT, "thick": 1.12})
	_coat()
	_plait()
	_splice()


# Lines that all run the way a squint into the wind runs, and the ones a
# laugh puts round the mouth.
func _weather() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.02, 0.078], [side * 0.036, 0.068], [side * 0.043, 0.05], [side * 0.04, 0.034]], 0.003) # nose to mouth
		crease([[side * 0.046, 0.06], [side * 0.052, 0.046], [side * 0.048, 0.03]], 0.0022) # the cheek folded by the laugh
		crease([[side * 0.018, 0.108], [side * 0.032, 0.1035], [side * 0.048, 0.108]], 0.0024) # under the eye
		crease([[side * 0.05, 0.121], [side * 0.063, 0.128]], 0.0022) # crow's feet
		crease([[side * 0.051, 0.1175], [side * 0.066, 0.119]], 0.0022)
		crease([[side * 0.05, 0.114], [side * 0.064, 0.109]], 0.0022)
		crease([[side * 0.049, 0.1105], [side * 0.06, 0.101]], 0.002)
		crease([[side * 0.016, 0.129], [side * 0.032, 0.133], [side * 0.05, 0.127]], 0.002) # the fold of the lid
	crease([[-0.014, 0.012], [0.0, 0.0095], [0.014, 0.012]], 0.0024) # under the lip
	crease([[-0.03, -0.004], [0.0, -0.0085], [0.03, -0.004]], 0.0024, null) # the second chin


func _hat_edge(around: float) -> float:
	return 0.158 + 0.012 * cos(deg_to_rad(around))


# The straw hat: a low crown with a band, a wide brim that dips and rises as
# it goes round, and the cord with its horn toggle.
func _hat() -> void:
	var top := crown(_hat_edge, HAT_SWELL, [[0.0, 0.0], [0.02, 0.004], [0.055, 0.002], [0.078, -0.008], [0.088, -0.024]], STRAW,
		{"dome": 0.006, "hem": INK, "band": [0.006, 0.024, BAND]})
	add_part(top, head, "HatCrown")
	var edge := brim(_hat_edge, HAT_SWELL, func(around: float) -> float: return 0.088 + 0.012 * cos(deg_to_rad(around * 2.0)), STRAW, {
		"under": STRAW_UNDER, "thick": 0.005,
		"droop": func(around: float) -> float: return 0.012 + 0.008 * sin(deg_to_rad(around * 2.0 + 40.0)),
	})
	add_part(edge, head, "HatBrim")
	var cord := BustKit.new()
	var toggle := Vector3(0.004, -0.03, 0.082)
	for side: float in [-1.0, 1.0]:
		var path := BustKit.curve(PackedVector3Array([skull_at(_hat_edge(side * 98.0), side * 98.0, HAT_SWELL), Vector3(side * 0.084, 0.06, -0.004), Vector3(side * 0.058, -0.004, 0.05), toggle]), 6)
		cord.tube(path, Vector2(0.0017, 0.0017), 6, BAND)
	add_part(cord, head, "HatCord", 0.0)
	var horn := BustKit.new()
	horn.tube(PackedVector3Array([toggle + Vector3(0.0, 0.008, 0.0), toggle + Vector3(0.001, -0.006, 0.002), toggle + Vector3(0.004, -0.022, 0.004)]), [Vector2(0.0058, 0.0058), Vector2(0.005, 0.005), Vector2(0.0012, 0.0012)], 8, HORN)
	add_part(horn, head, "Toggle", 0.7)


# A canvas coat, open over a floury apron and mended in three threads.
func _coat() -> void:
	var up := collar({"color": COAT.lightened(0.08), "low": -0.085, "high": 0.004, "front": -0.045, "gap_deg": 34.0, "wide": Vector2(0.074, 0.07), "flare": 0.024})
	add_part(up, self, "Collar")
	decal([[-0.05, -0.066], [0.05, -0.066], [0.084, -0.3], [-0.084, -0.3]], APRON, 0.002, true) # the bib
	decal([[-0.02, -0.14], [0.012, -0.132], [0.03, -0.165], [0.004, -0.19], [-0.026, -0.172]], APRON.lightened(0.5), 0.0034, true) # flour
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.054, -0.064], [side * 0.068, -0.14], [side * 0.084, -0.26]], 0.003, INK, 0.0036, false) # the coat's edge
		chest_line([[side * 0.118, -0.082], [side * 0.134, -0.12], [side * 0.14, -0.17]], 0.0026, INK) # its pull from the shoulder
	# The mends: a row of stitches in each thread.
	var mends: Array = [[Vector2(-0.115, -0.105), 14.0, Color("#b4502c")], [Vector2(0.105, -0.1), -22.0, Color("#56708a")], [Vector2(0.128, -0.152), 70.0, Color("#efe4c8")]]
	for mend: Array in mends:
		var along := Vector2.RIGHT.rotated(deg_to_rad(mend[1]))
		for stitch in 5:
			var at: Vector2 = (mend[0] as Vector2) + along * 0.0085 * float(stitch - 2)
			var across := along.orthogonal() * 0.006
			chest_line([[at.x - across.x, at.y - across.y], [at.x + across.x, at.y + across.y]], 0.002, mend[2], 0.0012, false)


# The grey plait, as thick as a rope: round her neck and down over her right
# shoulder, where it can be seen.
func _plait() -> void:
	var kit := BustKit.new()
	var rough := PackedVector3Array([Vector3(-0.02, 0.03, -0.1), Vector3(-0.07, -0.01, -0.075), Vector3(-0.098, -0.05, -0.02)])
	for at: Array in [[-0.106, -0.085, 0.01], [-0.1, -0.13, 0.014], [-0.094, -0.19, 0.016], [-0.09, -0.26, 0.016]]:
		rough.append(on_chest(float(at[0]), float(at[1]), float(at[2]))["point"])
	kit.rope(BustKit.curve(rough, 12), 0.0145, HAIR, 0.03, 0.16, Vector3.BACK, 0.5)
	add_part(kit, self, "Plait")


# The rope she is splicing and the hands on it, at the bottom of the picture.
func _splice() -> void:
	# Her right hand, closed on the rope.
	var right_wrist := Vector3(-0.112, -0.232, 0.165)
	var fist := hand({"wrist": right_wrist, "toward": Vector3(0.12, 1.0, 0.12), "palm": Vector3(0.0, 0.2, 1.0), "curl": [0.75, 0.86, 0.88, 0.9, 0.92], "size": HAND_SIZE, "spread": 0.1})
	limb([Vector3(-0.2, -0.42, 0.1), right_wrist + Vector3(0.0, 0.008, 0.0)], [0.046, 0.038], COAT, self, "Sleeve")
	# Her left, two fingers short, open under the strands she is working in.
	var left_wrist := Vector3(0.118, -0.238, 0.165)
	var open_hand := hand({"wrist": left_wrist, "toward": Vector3(-0.1, 1.0, 0.1), "palm": Vector3(0.0, 0.2, 1.0), "left": true, "curl": [0.55, 0.22, 0.3, 0.0, 0.0], "missing": [3, 4], "size": HAND_SIZE, "spread": 0.7})
	limb([Vector3(0.2, -0.42, 0.1), left_wrist + Vector3(0.0, 0.008, 0.0)], [0.046, 0.038], COAT, self, "Sleeve")

	var rope := BustKit.new()
	var gripped := fist * (Vector3(0.0, 0.102, 0.03) * HAND_SIZE)
	var laid := open_hand * (Vector3(0.006, 0.058, 0.03) * HAND_SIZE)
	var meet := gripped.lerp(laid, 0.52) + Vector3(0.0, 0.012, 0.008)
	rope.rope(BustKit.curve(PackedVector3Array([Vector3(-0.32, -0.22, 0.14), gripped + Vector3(-0.07, -0.012, -0.01), gripped, meet, laid, laid + Vector3(0.08, -0.03, -0.01), Vector3(0.32, -0.24, 0.12)]), 8), 0.0105, ROPE, 0.017, 0.07, Vector3.BACK)
	# The strands she has opened out of the lay.
	for strand: Array in [[-0.022, 0.044, 0.008], [0.02, 0.05, 0.004], [0.03, -0.034, 0.01]]:
		var tip := meet + Vector3(strand[0], strand[1], strand[2])
		rope.tube(BustKit.curve(PackedVector3Array([meet, meet.lerp(tip, 0.5) + Vector3(strand[0] * 0.3, 0.0, 0.005), tip]), 5), [Vector2(0.0036, 0.0036)] + _thinning(10), 6, ROPE.lightened(0.15), Vector3.BACK)
	add_part(rope, self, "Rope", 0.8)


func _thinning(count: int) -> Array:
	var radii: Array = []
	for i in count:
		var radius := lerpf(0.0036, 0.0012, float(i + 1) / float(count))
		radii.append(Vector2(radius, radius))
	return radii
