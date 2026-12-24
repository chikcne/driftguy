extends KeeperBust

# Notch of the Carbarn: tall, thin, all elbows, with a long neck, big ears and
# a motorman's cap worn dead square. Seen from a little behind, looking back
# over his right shoulder with a wide open grin, one hand at his collar
# holding the tram's reverser key up to show it. The amber of the tram's
# windows is behind him and comes through his ears.

const JACKET := Color("#1f4d3c")
const CAP := Color("#225542")
const CREAM := Color("#eadfbe")
const SOOT := Color("#26211e")
const BRASS := Color(0.93, 0.7, 0.24, 0.8)
const HAIR := Color("#70482a")
const GLOVE := Color("#3a3431")
const LACE := Color("#2c2420")
const LIT_EAR := Color(0.98, 0.5, 0.3, 0.55) # the light behind him, coming through
const CAP_SWELL := 0.05
const HAND_SIZE := 1.0

const HAIRLINE: Array = [
	[-180.0, 0.046], [-128.0, 0.06], [-112.0, 0.118], [-92.0, 0.142], [-80.0, 0.1], [-66.0, 0.15], [-40.0, 0.166], [0.0, 0.17],
	[40.0, 0.166], [66.0, 0.15], [80.0, 0.1], [92.0, 0.142], [112.0, 0.118], [128.0, 0.06], [180.0, 0.046],
]


func _build() -> void:
	skin = Color("#e2a97f")
	shadow_light = Color(0.56, 0.42, 0.36)
	key_from = Vector3(0.38, 0.46, 0.8)
	key_color = Color(0.9, 0.95, 1.0)
	second_from = Vector3(-0.62, 0.12, -0.78)
	second_color = Color(1.0, 0.56, 0.12)
	second_reach = 0.22
	ground_behind_lit = Color("#b27528")
	ground_behind_shadow = Color("#8a5320")
	frame_middle = Vector3(0.03, 0.045, 0.0)
	frame_height = 0.53
	view_rise_deg = -4.0
	turn_deg = 120.0
	head_turn_deg = -83.0
	head_tilt_deg = 4.0
	head_nod_deg = -3.0
	jaw_drop = 0.006
	# A long, narrow young face with a pointed chin.
	skull = [
		[-0.008, 0.052, 0.064, 0.040, 0.006, 2.0],
		[0.000, 0.050, 0.077, 0.034, 0.017, 2.2],
		[0.012, 0.044, 0.082, 0.018, 0.026, 2.3],
		[0.028, 0.032, 0.081, 0.000, 0.037, 2.4],
		[0.045, 0.016, 0.084, -0.028, 0.047, 2.4],
		[0.062, 0.010, 0.085, -0.060, 0.054, 2.4],
		[0.080, 0.010, 0.083, -0.086, 0.060, 2.4],
		[0.100, 0.015, 0.081, -0.099, 0.066, 2.4],
		[0.120, 0.005, 0.079, -0.105, 0.069, 2.4],
		[0.140, -0.005, 0.087, -0.106, 0.070, 2.4],
		[0.160, -0.012, 0.086, -0.103, 0.072, 2.3],
		[0.184, -0.015, 0.077, -0.092, 0.070, 2.2],
		[0.206, -0.018, 0.056, -0.072, 0.060, 2.1],
		[0.223, -0.018, 0.028, -0.048, 0.043, 2.0],
		[0.233, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	skull_top = Vector3(0.0, 0.237, -0.018)
	sculpt = [
		{"at": Vector3(0.032, 0.12, 0.077), "reach": 0.02, "push": Vector3(0.0, 0.0, -0.01)}, # eye sockets
		{"at": Vector3(0.048, 0.092, 0.06), "reach": 0.021, "push": Vector3(0.005, 0.003, 0.01)}, # cheeks, lifted by the grin
		{"at": Vector3(0.046, 0.05, 0.05), "reach": 0.024, "push": Vector3(-0.005, 0.0, -0.004)}, # the hollow under them
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.006, 0.08), "reach": 0.017, "push": Vector3(0.0, 0.0, 0.005)}, # chin
	]
	eye_apart = 0.032
	eye_height = 0.12
	eye_radius = 0.0168
	chest = [
		[-0.54, -0.02, 0.075, -0.095, 0.125, 2.6],
		[-0.36, -0.02, 0.082, -0.1, 0.132, 2.6],
		[-0.235, -0.02, 0.082, -0.1, 0.142, 2.6],
		[-0.17, -0.025, 0.07, -0.098, 0.148, 2.5],
		[-0.133, -0.03, 0.052, -0.09, 0.138, 2.4],
		[-0.107, -0.03, 0.04, -0.08, 0.1, 2.2],
		[-0.087, -0.03, 0.028, -0.07, 0.06, 2.0],
	]

	head_skin()
	var back_at_you := Vector3(-0.52, 0.0, 0.85)
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#6f8a4e"), "iris_rim": Color("#3a4a2a"), "gaze": back_at_you, "open_upper": 31.0, "open_lower": 15.0, "corner_in": -4.0, "corner_out": -1.0})
		brow(side, [[0.009, 0.148], [0.022, 0.157], [0.038, 0.16], [0.052, 0.156], [0.061, 0.148]], {"thick": 0.0036, "color": HAIR})
	_ears()
	nose({"top": 0.137, "tip": 0.077, "base": 0.0705, "out": 0.031, "wide": 0.0165, "hump": 0.0, "bridge": 0.007})
	mouth({"height": 0.052, "wide": 0.032, "droop": -0.0105, "open": 0.019, "upper": 0.0018, "lower": 0.003, "color": Color("#b9634e"),
		"teeth": 0.0085, "tooth_lines": 4, "lower_teeth": 0.0025, "tongue": Color("#c8685a")})
	_grin()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.022, HAIR, {"around": 96, "rows": 10, "hem": INK})
	add_part(hair, head, "Hair")
	_cap()

	neck([[0.07, 0.04, 0.045, -0.02], [0.0, 0.038, 0.041, -0.022], [-0.07, 0.04, 0.042, -0.03], [-0.15, 0.05, 0.05, -0.036]])
	_throat()
	neck_cord(-1.0, 0.006)
	shoulders(JACKET)
	arm(1.0, {"at": Vector3(0.136, -0.2, -0.03), "color": JACKET, "thick": 0.86})
	_jacket()
	_key_held_up()


# A place in the picture (x to the viewer's right, z toward the viewer) as a
# place on his body, which is turned away.
func _seen(at: Vector3) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(-turn_deg)) * at


# Big ears, standing well off his head, with the light behind them.
func _ears() -> void:
	var own := skin
	skin = LIT_EAR
	for side: float in [-1.0, 1.0]:
		ear(side, {"at": Vector3(side * 0.073, 0.108, -0.01), "size": Vector3(0.008, 0.041, 0.027), "out_deg": 50.0})
	skin = own


# What a grin that wide does to a young face, and his freckles.
func _grin() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.024, 0.076], [side * 0.036, 0.068], [side * 0.042, 0.056], [side * 0.041, 0.047]], 0.0022) # nose to mouth
		crease([[side * 0.045, 0.062], [side * 0.0465, 0.054]], 0.0018) # the dimple
		crease([[side * 0.018, 0.109], [side * 0.031, 0.1055], [side * 0.045, 0.109]], 0.002) # under the eye
		crease([[side * 0.016, 0.136], [side * 0.032, 0.1405], [side * 0.049, 0.134]], 0.0018) # the fold of the lid
		crease([[side * 0.051, 0.122], [side * 0.06, 0.126]], 0.0018) # where the eye creases
		crease([[side * 0.051, 0.118], [side * 0.061, 0.117]], 0.0018)
		for spot: Array in [[0.018, 0.099], [0.027, 0.094], [0.036, 0.099], [0.044, 0.092], [0.03, 0.086], [0.021, 0.089], [0.04, 0.084]]:
			_freckle(side * float(spot[0]), float(spot[1]))
	_freckle(0.004, 0.106)
	crease([[-0.011, 0.019], [0.0, 0.0165], [0.011, 0.019]], 0.0022) # under the lip


func _freckle(x: float, height: float) -> void:
	var r := 0.0017
	decal([[x - r, height], [x, height - r], [x + r, height], [x, height + r]], skin.darkened(0.28), 0.0008)


func _cap_edge(around: float) -> float:
	return 0.16 + 0.006 * cos(deg_to_rad(around))


# The motorman's cap: a flat-topped crown with a cream band and a brass
# badge, and a short black peak.
func _cap() -> void:
	var top := crown(_cap_edge, CAP_SWELL, [[0.0, 0.0], [0.034, 0.002], [0.074, 0.011], [0.086, 0.005]], CAP,
		{"hem": INK, "crease_deg": 55.0, "dome": 0.005, "band": [0.005, 0.027, CREAM]})
	add_part(top, head, "CapCrown")
	var peak := brim(_cap_edge, CAP_SWELL, func(around: float) -> float: return 0.036 * smoothstep(64.0, 26.0, absf(around)), SOOT,
		{"droop": 0.006, "thick": 0.004, "rise": 0.003})
	add_part(peak, head, "CapPeak")
	var badge := BustKit.new()
	var front := skull_at(_cap_edge(0.0), 0.0, CAP_SWELL) + Vector3(0.0, 0.05, 0.008)
	badge.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.009, 0.011, 0.003)), front), BRASS, 2)
	add_part(badge, head, "CapBadge", 0.6)


# The knot in a long thin throat.
func _throat() -> void:
	var kit := BustKit.new()
	kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.01, 0.014, 0.009)), Vector3(0.0, -0.04, 0.014)), skin, 2)
	add_part(kit, self, "Throat", 0.8)


# The jacket he has grown out of, from behind: its collar, the seams of its
# back, and a strap on the near shoulder with one of the buttons he polishes.
func _jacket() -> void:
	var up := collar({"color": JACKET.lightened(0.07), "low": -0.13, "high": -0.048, "front": -0.078, "gap_deg": 26.0, "wide": Vector2(0.045, 0.047), "flare": 0.007, "middle": -0.032})
	add_part(up, self, "Collar")
	_back_line([[0.0, -0.1], [0.002, -0.2], [0.0, -0.36]], 0.0026) # down the middle of the back
	for side: float in [-1.0, 1.0]:
		_back_line([[side * 0.006, -0.176], [side * 0.06, -0.164], [side * 0.118, -0.176]], 0.0024) # the yoke
		_back_line([[side * 0.12, -0.15], [side * 0.126, -0.2], [side * 0.122, -0.27]], 0.0024) # where the sleeve is set in
	var strap := BustKit.new()
	strap.tube(PackedVector3Array([Vector3(-0.064, -0.098, -0.03), Vector3(-0.095, -0.107, -0.03), Vector3(-0.128, -0.127, -0.03)]), Vector2(0.013, 0.003), 8, JACKET.lightened(0.1), Vector3.UP)
	strap.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0068, 0.004, 0.0068)), Vector3(-0.076, -0.098, -0.03)), BRASS, 2)
	add_part(strap, self, "ShoulderStrap", 0.7)


# A line drawn on the back of the body: [x, height] pairs as chest_line()
# takes them, but met from behind.
func _back_line(points: Array, width: float, color: Color = INK) -> void:
	var rough := PackedVector3Array()
	for at: Array in points:
		rough.append(Vector3(float(at[0]), float(at[1]), 0.0))
	var smoothed := BustKit.curve(rough, 5)
	var path := PackedVector3Array()
	var normals := PackedVector3Array()
	var widths: Array = []
	for i in smoothed.size():
		var met := _body.hit(Vector3(smoothed[i].x, smoothed[i].y, -1.0), Vector3.BACK)
		if met.is_empty():
			push_warning("Notch: nothing behind (%.3f, %.3f) to draw on." % [smoothed[i].x, smoothed[i].y])
			return
		path.append(met["point"] + met["normal"] * MARK_LIFT)
		normals.append(met["normal"])
		widths.append(width * (0.3 + 0.7 * pow(sin(float(i) / float(smoothed.size() - 1) * PI), 0.6)))
	_body_marks.strip(path, normals, widths, color)


# His right arm, elbow out, and the hand at his collar with the reverser key
# standing up out of it on its bootlace.
func _key_held_up() -> void:
	var shoulder := Vector3(-0.136, -0.2, -0.03)
	var elbow := _seen(Vector3(0.285, -0.2, -0.1))
	var cuff := _seen(Vector3(0.24, -0.13, 0.0))
	var wrist := _seen(Vector3(0.216, -0.108, 0.02))
	var sleeve := BustKit.new()
	sleeve.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.04, 0.052, 0.046)), shoulder), JACKET, 3)
	add_part(sleeve, self, "Shoulder")
	limb([shoulder, shoulder.lerp(elbow, 0.5) + Vector3(0.0, -0.012, 0.0), elbow], [0.04, 0.036, 0.034], JACKET, self, "UpperArm")
	limb([elbow, cuff], [0.034, 0.03], JACKET, self, "Sleeve")
	limb([cuff, wrist], [0.02, 0.019], skin, self, "Wrist", 0.8) # the cuff stops well short of it

	var fist := hand({"wrist": wrist, "toward": _seen(Vector3(-1.0, 0.06, 0.1)), "palm": _seen(Vector3(0.0, 0.0, 1.0)), "curl": [0.7, 0.86, 0.88, 0.9, 0.9], "size": HAND_SIZE, "spread": 0.1})
	# The glove, which stops at the knuckles.
	var glove := BustKit.new()
	var rings: Array[PackedVector3Array] = []
	for section: Array in [[-0.03, 0.028, 0.021], [0.0, 0.034, 0.0225], [0.04, 0.0435, 0.022], [0.07, 0.046, 0.0195], [0.082, 0.045, 0.017]]:
		var ring := PackedVector3Array()
		for step in 18:
			var turn := TAU * float(step) / 18.0
			ring.append(fist * (Vector3(signf(cos(turn)) * pow(absf(cos(turn)), 0.7) * float(section[1]), section[0], signf(sin(turn)) * pow(absf(sin(turn)), 0.7) * float(section[2])) * HAND_SIZE))
		rings.append(ring)
	glove.loft(rings, GLOVE)
	add_part(glove, self, "Glove", 0.8)

	# The key: a brass handle with a square socket at its foot and an eye for
	# the lace at its top.
	var key := BustKit.new()
	key.crease_deg = 50.0
	var grip := fist * (Vector3(0.0, 0.1, 0.031) * HAND_SIZE)
	var up := fist.basis.x.normalized()
	var facing := fist.basis.z.normalized()
	key.tube(PackedVector3Array([grip - up * 0.05, grip + up * 0.066]), Vector2(0.0078, 0.0078), 10, BRASS, facing)
	key.box(Transform3D(Basis(fist.basis.y.normalized() * 0.012, up * 0.014, facing * 0.012), grip - up * 0.056), BRASS)
	var eye_middle := grip + up * 0.082
	var loop := PackedVector3Array()
	for step in 20:
		var turn := TAU * float(step) / 20.0
		loop.append(eye_middle + (up * cos(turn) + fist.basis.y.normalized() * sin(turn)) * 0.017)
	key.hoop(loop, 0.0055, 8, BRASS, facing)
	add_part(key, self, "ReverserKey", 0.8)

	# The bootlace, from the eye of the key back round his neck.
	var lace := BustKit.new()
	var round_neck := PackedVector3Array()
	for step in 24:
		var turn := TAU * float(step) / 24.0
		round_neck.append(Vector3(sin(turn) * 0.047, -0.1 - 0.012 * cos(turn), -0.03 + cos(turn) * 0.048))
	lace.hoop(round_neck, 0.0022, 6, LACE, Vector3.UP)
	var from_throat := Vector3(0.0, -0.112, 0.018)
	lace.tube(BustKit.curve(PackedVector3Array([from_throat, from_throat.lerp(eye_middle, 0.5) + Vector3(0.0, -0.03, 0.0), eye_middle - up * 0.017]), 8), Vector2(0.0022, 0.0022), 6, LACE)
	add_part(lace, self, "Bootlace", 0.0)
