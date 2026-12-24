extends KeeperBust

# Pip of the Halt: a small, thin, very dark boy in a stationmaster's coat two
# sizes too big and a peaked cap pushed back off his eyes. Straight on and a
# little too close, wide-eyed, in the middle of a word, the message pad held
# to his chest in ink-stained fingers. Cool light from overhead; the desk
# lamp, low on one side, warms his chin and the brass.

const COAT := Color("#45587a")
const COAT_DARK := Color("#2d3a55")
const CAP := Color("#3b4e72")
const PEAK := Color("#161a24")
const BRASS := Color(0.93, 0.72, 0.24, 0.86)
const HAIR := Color("#15110f")
const PAPER := Color("#f0e2b6")
const STAIN := Color("#23284a")
const PENCIL := Color("#d9a531")
const CAP_EDGE := 0.156
const CAP_SWELL := 0.17
const HAND_SIZE := 0.8
# hand()'s own fingers: [where on the knuckles, length, thickness, how it fans]
const FINGERS: Array = [[0.031, 0.07, 0.0088, 9.0], [0.0105, 0.079, 0.0092, 2.0], [-0.01, 0.073, 0.0087, -5.0], [-0.03, 0.057, 0.0077, -13.0]]

const HAIRLINE: Array = [
	[-180.0, 0.036], [-126.0, 0.05], [-108.0, 0.098], [-84.0, 0.108], [-60.0, 0.142], [0.0, 0.151],
	[60.0, 0.142], [84.0, 0.108], [108.0, 0.098], [126.0, 0.05], [180.0, 0.036],
]


func _build() -> void:
	skin = Color("#6a3f27")
	line = Color("#22110b")
	eye_white = Color("#f1e9dc")
	shadow_light = Color(0.46, 0.5, 0.68)
	key_from = Vector3(0.2, 0.5, 0.85)
	key_color = Color(0.9, 0.95, 1.0)
	second_from = Vector3(-0.45, -0.85, 0.25)
	second_color = Color(0.85, 0.58, 0.16)
	second_reach = 0.72
	ground_behind_lit = Color("#222b3a")
	ground_behind_shadow = Color("#1a212d")
	frame_middle = Vector3(0.0, 0.064, 0.0)
	frame_height = 0.49
	turn_deg = 0.0
	head_turn_deg = 3.0
	head_tilt_deg = 2.0
	jaw_drop = 0.005
	# A child's head: a big round cranium over a short face and a small jaw.
	skull = [
		[-0.006, 0.046, 0.056, 0.034, 0.006, 2.0],
		[0.000, 0.044, 0.066, 0.028, 0.02, 2.1],
		[0.010, 0.038, 0.073, 0.014, 0.034, 2.2],
		[0.023, 0.028, 0.077, -0.004, 0.048, 2.3],
		[0.038, 0.016, 0.08, -0.03, 0.058, 2.3],
		[0.054, 0.010, 0.081, -0.06, 0.064, 2.3],
		[0.070, 0.010, 0.080, -0.084, 0.068, 2.3],
		[0.086, 0.012, 0.079, -0.098, 0.071, 2.3],
		[0.104, 0.005, 0.082, -0.106, 0.074, 2.3],
		[0.124, -0.005, 0.089, -0.109, 0.077, 2.3],
		[0.148, -0.012, 0.089, -0.107, 0.079, 2.25],
		[0.172, -0.015, 0.081, -0.097, 0.077, 2.2],
		[0.195, -0.018, 0.06, -0.077, 0.067, 2.1],
		[0.212, -0.018, 0.031, -0.052, 0.048, 2.0],
		[0.222, -0.018, 0.000, -0.036, 0.021, 2.0],
	]
	skull_top = Vector3(0.0, 0.226, -0.018)
	skull_middle = Vector3(0.0, 0.128, -0.01)
	sculpt = [
		{"at": Vector3(0.035, 0.084, 0.08), "reach": 0.02, "push": Vector3(0.0, 0.0, -0.008)}, # eye sockets
		{"at": Vector3(0.042, 0.046, 0.064), "reach": 0.026, "push": Vector3(0.006, 0.0, 0.008)}, # round cheeks
		{"at": Vector3(0.0, 0.034, 0.083), "reach": 0.022, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.004, 0.07), "reach": 0.014, "push": Vector3(0.0, 0.0, 0.003)}, # a small chin
	]
	eye_apart = 0.035
	eye_height = 0.084
	eye_radius = 0.02
	eye_depth = 0.057
	# Thin shoulders in a coat cut for a grown man.
	chest = [
		[-0.48, -0.02, 0.086, -0.1, 0.134, 2.6],
		[-0.30, -0.02, 0.09, -0.103, 0.14, 2.6],
		[-0.18, -0.02, 0.088, -0.103, 0.146, 2.7],
		[-0.115, -0.025, 0.076, -0.1, 0.15, 2.7],
		[-0.08, -0.03, 0.058, -0.094, 0.14, 2.6],
		[-0.056, -0.03, 0.042, -0.086, 0.098, 2.2],
		[-0.038, -0.03, 0.03, -0.076, 0.056, 2.0],
	]

	head_skin()
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#3a2114"), "iris_rim": Color("#120a07"), "open_upper": 32.0, "open_lower": 22.0, "corner_in": -4.0, "corner_out": -1.0})
		brow(side, [[0.014, 0.117], [0.027, 0.1235], [0.041, 0.1245], [0.053, 0.119]], {"thick": 0.0026, "color": HAIR})
		ear(side, {"at": Vector3(side * 0.076, 0.08, -0.002), "out_deg": 44.0, "size": Vector3(0.007, 0.03, 0.021)})
		crease([[side * 0.019, 0.05], [side * 0.025, 0.042]], 0.0016) # nose to mouth, barely
	nose({"top": 0.094, "tip": 0.056, "base": 0.0525, "out": 0.0175, "wide": 0.0155, "hump": 0.0, "bridge": 0.0078})
	mouth({"height": 0.034, "wide": 0.017, "droop": 0.0015, "open": 0.012, "upper": 0.0026, "lower": 0.0036, "color": Color("#4a2620"),
		"teeth": 0.004, "tongue": Color("#9c4a44")})
	crease([[-0.008, 0.01], [0.0, 0.0088], [0.008, 0.01]], 0.0016) # under the lip

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.022, HAIR, {"around": 96, "rows": 10})
	add_part(hair, head, "Hair")
	_cap()

	neck([[0.06, 0.035, 0.039, -0.018], [0.0, 0.034, 0.037, -0.02], [-0.04, 0.037, 0.039, -0.028], [-0.09, 0.045, 0.045, -0.034]])
	shoulders(COAT)
	arm(-1.0, {"at": Vector3(-0.138, -0.15, -0.03), "color": COAT})
	arm(1.0, {"at": Vector3(0.138, -0.15, -0.03), "color": COAT})
	_coat()
	_pad()


# The cap: too big, and pushed back so it does not come down over his eyes.
func _cap() -> void:
	var back := Node3D.new()
	back.name = "Cap"
	var pivot := Vector3(0.0, 0.13, -0.02)
	var tipped := Basis(Vector3.RIGHT, deg_to_rad(-27.0))
	back.transform = Transform3D(tipped, pivot - tipped * pivot + Vector3(0.0, 0.004, -0.004))
	head.add_child(back)
	var level := func(_around: float) -> float: return CAP_EDGE
	var top := crown(level, CAP_SWELL, [[0.0, 0.0], [0.026, 0.002], [0.046, 0.028], [0.06, 0.03], [0.066, 0.014]], CAP,
		{"dome": 0.005, "hem": Color("#1b2231"), "crease_deg": 60.0, "band": [0.003, 0.021, COAT_DARK], "lean": Vector3(0.0, 0.0, 0.006)})
	add_part(top, back, "CapCrown")
	var peak := brim(level, CAP_SWELL, func(around: float) -> float: return 0.056 * smoothstep(66.0, 24.0, absf(around)), PEAK,
		{"droop": 0.012, "thick": 0.004, "rise": 0.002, "under": Color("#39445f")})
	add_part(peak, back, "CapPeak")
	var badge := BustKit.new()
	var front := skull_at(CAP_EDGE, 0.0, CAP_SWELL) + Vector3(0.0, 0.03, 0.006)
	badge.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.011, 0.0135, 0.004)), front), BRASS, 2)
	add_part(badge, back, "CapBadge", 0.6)


# The coat: a collar that stands away from his neck, lapels, and the brass
# buttons he polishes. The pencil hangs on its string in front of it.
func _coat() -> void:
	var up := collar({"color": COAT.lightened(0.07), "low": -0.074, "high": -0.004, "front": -0.032, "gap_deg": 30.0, "wide": Vector2(0.062, 0.058), "flare": 0.022, "thick": 0.006})
	add_part(up, self, "Collar")
	decal([[-0.03, -0.042], [0.03, -0.042], [0.0, -0.098]], COAT_DARK, 0.002, true) # the dark of the coat's opening
	for side: float in [-1.0, 1.0]:
		decal([[side * 0.03, -0.042], [side * 0.07, -0.052], [side * 0.078, -0.094], [side * 0.04, -0.086], [side * 0.002, -0.102]], COAT.lightened(0.07), 0.0045, true, 0.0026)
		chest_line([[side * 0.1, -0.07], [side * 0.114, -0.106], [side * 0.118, -0.15]], 0.0026, INK) # the cloth hanging off his shoulder
	chest_line([[0.004, -0.102], [0.007, -0.18]], 0.0026, INK, MARK_LIFT, false) # where it buttons over
	var buttons := BustKit.new()
	for at: Array in [[-0.05, -0.104], [0.056, -0.102]]:
		var on := on_chest(float(at[0]), float(at[1]), 0.002)
		buttons.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0105, 0.0105, 0.005)), on["point"]), BRASS, 2)
	add_part(buttons, self, "Buttons", 0.75)

	var string := BustKit.new()
	var knot: Vector3 = on_chest(0.016, -0.094, 0.007)["point"]
	string.tube(BustKit.curve(PackedVector3Array([Vector3(-0.034, -0.03, 0.02), on_chest(-0.018, -0.07, 0.006)["point"], knot]), 5), Vector2(0.0013, 0.0013), 6, PAPER)
	string.tube(BustKit.curve(PackedVector3Array([Vector3(0.034, -0.03, 0.02), on_chest(0.03, -0.07, 0.006)["point"], knot]), 5), Vector2(0.0013, 0.0013), 6, PAPER)
	add_part(string, self, "String", 0.0)
	var pencil := BustKit.new()
	var tip: Vector3 = on_chest(0.024, -0.128, 0.008)["point"]
	pencil.tube(PackedVector3Array([knot, knot.lerp(tip, 0.82)]), Vector2(0.0036, 0.0036), 6, PENCIL)
	pencil.tube(PackedVector3Array([knot.lerp(tip, 0.82), tip]), [Vector2(0.0036, 0.0036), Vector2(0.0006, 0.0006)], 6, PAPER.darkened(0.15))
	add_part(pencil, self, "Pencil", 0.6)


# The message pad, held to his chest like a shield, and the hands on it.
func _pad() -> void:
	var middle: Vector3 = on_chest(0.0, -0.178, 0.0)["point"] + Vector3(-0.004, 0.0, 0.03)
	var held := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-9.0), deg_to_rad(3.0), deg_to_rad(-4.0))), middle)
	var pad := BustKit.new()
	pad.crease_deg = 50.0
	pad.box(held * Transform3D(Basis.IDENTITY.scaled(Vector3(0.078, 0.058, 0.006)), Vector3.ZERO), PAPER)
	pad.box(held * Transform3D(Basis.IDENTITY.scaled(Vector3(0.079, 0.006, 0.0068)), Vector3(0.0, 0.053, 0.0)), COAT_DARK) # where the sheets are bound
	add_part(pad, self, "Pad")
	var writing := BustKit.new()
	for row in 3:
		var at := Vector3(-0.012 + 0.006 * float(row), 0.03 - 0.016 * float(row), 0.0066)
		writing.box(held * Transform3D(Basis.IDENTITY.scaled(Vector3(0.046 - 0.01 * float(row), 0.0013, 0.0004)), at), STAIN)
	add_part(writing, self, "Writing", 0.0)

	# One hand over each side of it, the fingers lying across the front.
	for side: float in [-1.0, 1.0]:
		var left := side > 0.0
		var wrist := held * Vector3(side * 0.155, 0.0 + side * 0.006, 0.023)
		var curls: Array = [0.85, 0.1, 0.13, 0.16, 0.2]
		var grip := hand({"wrist": wrist, "toward": held.basis * Vector3(-side, 0.2, -0.06), "palm": held.basis * Vector3(0.0, -0.1, -1.0), "left": left,
			"curl": curls, "spread": 0.45, "size": HAND_SIZE})
		_ink_the_fingers(grip, left, curls, 0.45)
		limb([Vector3(side * 0.2, -0.36, 0.04), wrist + Vector3(side * 0.03, -0.035, -0.004), wrist], [0.05, 0.043, 0.04], COAT, self, "Sleeve")
		# The sleeve, rolled four times.
		var roll := BustKit.new()
		var from := wrist + Vector3(side * 0.02, -0.026, -0.004)
		roll.tube(PackedVector3Array([from, wrist + Vector3(side * 0.002, -0.002, 0.0)]), Vector2(0.036, 0.036), 14, COAT.lightened(0.07), Vector3.BACK)
		add_part(roll, self, "Cuff")


# Ink to the second knuckle: the last two joints of each finger of a hand that
# hand() has made, drawn again a little thicker in the ink's colour.
func _ink_the_fingers(held: Transform3D, left: bool, curls: Array, spread: float) -> void:
	var kit := BustKit.new()
	var thumb_side := -1.0 if left else 1.0
	for i in 4:
		var finger: Array = FINGERS[i]
		var fan := deg_to_rad(float(finger[3]) * spread) * thumb_side
		var root := Vector3(float(finger[0]) * thumb_side, 0.09 - absf(float(finger[0]) + 0.004) * 0.35, 0.0) * HAND_SIZE
		var bend := 0.0
		var joints := PackedVector3Array([root - Vector3(sin(fan), cos(fan), 0.0) * 0.012 * HAND_SIZE, root])
		for bone: Array in [[0.46, 80.0], [0.3, 95.0], [0.24, 60.0]]:
			bend += deg_to_rad(float(bone[1]) * float(curls[i + 1]))
			var way := Vector3(sin(fan) * cos(bend), cos(fan) * cos(bend), sin(bend))
			joints.append(joints[joints.size() - 1] + way * float(finger[1]) * HAND_SIZE * float(bone[0]))
		var whole := BustKit.curve(joints, 3)
		var thick := float(finger[2]) * HAND_SIZE
		var path := PackedVector3Array()
		var radii: Array = []
		for step in range(7, whole.size()): # from a little past the first knuckle
			path.append(held * whole[step])
			var radius := thick * lerpf(1.0, 0.8, float(step) / float(whole.size() - 1)) + 0.0006
			radii.append(Vector2(radius, radius))
		kit.tube(path, radii, 8, STAIN, held.basis.z, false)
		kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (thick * 0.8 + 0.0006)), path[path.size() - 1]), STAIN, 1)
	add_part(kit, self, "InkStains", 0.0)
