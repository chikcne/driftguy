extends KeeperBust

# Davy Marsh of the Cage: short, broad and stooped, seventy, in a flat cap
# with a brass lamp on it. Front on and leaning in, half smiling, holding a
# steaming tin mug out to whoever has come down. The stove lights him warm
# from the right and the rest falls into brown-black; the old cuts in his
# face have healed blue, and the canary on his shoulder is the one pure
# yellow.

const CAP := Color("#75644f")
const BRASS := Color("#d6a23e")
const HAIR := Color("#e4ded2")
const SHIRT := Color("#a79f90")
const LEATHER := Color("#5e3d28")
const TIN := Color("#b4babd")
const TEA := Color("#3a2214")
const STEAM := Color("#d9d2c2")
const CANARY := Color("#ffd61c")
const SCAR := Color("#3b6fb4")
const PAPER := Color("#e9dfc6")
const CAP_SWELL := 0.075
const HAND_SIZE := 1.1

const HAIRLINE: Array = [
	[-180.0, 0.05], [-128.0, 0.064], [-106.0, 0.112], [-84.0, 0.124], [-62.0, 0.158], [0.0, 0.17],
	[62.0, 0.158], [84.0, 0.124], [106.0, 0.112], [128.0, 0.064], [180.0, 0.05],
]


func _build() -> void:
	skin = Color("#d9a27e")
	shadow_light = Color(0.38, 0.25, 0.23)
	key_from = Vector3(0.74, 0.08, 0.62)
	key_color = Color(1.0, 0.9, 0.72)
	# The grey daylight down the shaft, on the top of his cap and a shoulder.
	second_from = Vector3(-0.35, 1.0, 0.05)
	second_color = Color(0.34, 0.4, 0.47)
	second_reach = 0.62
	ground_behind_lit = Color("#3d2c20")
	ground_behind_shadow = Color("#241b17")
	frame_middle = Vector3(-0.01, 0.036, 0.0)
	frame_height = 0.5
	turn_deg = -3.0
	head_turn_deg = 5.0
	head_nod_deg = 3.0
	head_tilt_deg = 4.0
	rotation.x = deg_to_rad(5.0) # leaning in
	# A broad, short face: a square jaw, full cheeks and a heavy brow.
	skull = [
		[-0.008, 0.050, 0.066, 0.034, 0.016, 2.0],
		[0.000, 0.048, 0.078, 0.028, 0.031, 2.4],
		[0.012, 0.042, 0.083, 0.016, 0.044, 2.6],
		[0.028, 0.030, 0.082, 0.000, 0.056, 2.6],
		[0.045, 0.015, 0.085, -0.028, 0.064, 2.5],
		[0.062, 0.010, 0.086, -0.060, 0.068, 2.4],
		[0.080, 0.010, 0.084, -0.086, 0.071, 2.4],
		[0.097, 0.015, 0.082, -0.099, 0.073, 2.4],
		[0.115, 0.005, 0.080, -0.105, 0.074, 2.4],
		[0.135, -0.005, 0.090, -0.106, 0.074, 2.4],
		[0.158, -0.012, 0.087, -0.103, 0.075, 2.3],
		[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.031, 0.116, 0.08), "reach": 0.018, "push": Vector3(0.0, 0.0, -0.012)}, # eye sockets, deep
		{"at": Vector3(0.03, 0.14, 0.086), "reach": 0.018, "push": Vector3(0.0, 0.0, 0.004)}, # the brow over them
		{"at": Vector3(0.048, 0.088, 0.062), "reach": 0.023, "push": Vector3(0.005, 0.002, 0.011)}, # cheeks
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.008, 0.08), "reach": 0.02, "push": Vector3(0.0, 0.0, 0.006)}, # chin
		{"at": Vector3(0.05, 0.03, 0.02), "reach": 0.022, "push": Vector3(0.004, -0.003, 0.0)}, # the corner of the jaw
	]
	eye_apart = 0.031
	eye_height = 0.116
	eye_radius = 0.0145
	eye_depth = 0.0605
	chest = [
		[-0.50, -0.02, 0.112, -0.118, 0.172, 2.6],
		[-0.32, -0.02, 0.12, -0.122, 0.18, 2.6],
		[-0.20, -0.02, 0.116, -0.124, 0.184, 2.6],
		[-0.126, -0.025, 0.094, -0.12, 0.184, 2.5],
		[-0.086, -0.03, 0.07, -0.11, 0.17, 2.4],
		[-0.058, -0.03, 0.05, -0.098, 0.126, 2.2],
		[-0.038, -0.03, 0.034, -0.088, 0.076, 2.0],
	]

	head_skin()
	var out_at_us := Vector3(-0.05, 0.1, 1.0)
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color(0.55, 0.36, 0.17, 0.88), "iris_rim": Color("#4a2a14"), "gaze": out_at_us, "open_upper": 23.0, "open_lower": 9.0, "corner_in": -5.0, "corner_out": 1.0})
		brow(side, [[0.008, 0.139], [0.021, 0.1485], [0.039, 0.152], [0.055, 0.147], [0.067, 0.137]], {"thick": 0.0056, "color": HAIR})
		ear(side, {"at": Vector3(side * 0.077, 0.1, -0.006), "size": Vector3(0.008, 0.038, 0.022), "out_deg": 34.0})
	nose({"top": 0.131, "tip": 0.075, "base": 0.069, "out": 0.034, "wide": 0.025, "hump": 0.002, "bridge": 0.009})
	mouth({"height": 0.049, "wide": 0.03, "droop": -0.0045, "open": 0.006, "upper": 0.0018, "lower": 0.003, "color": Color("#9c5a42"), "teeth": 0.003})
	_weather()
	_scars()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.03, HAIR, {"around": 96, "rows": 10, "hem": INK})
	add_part(hair, head, "Hair")
	_cap()

	neck([[0.07, 0.052, 0.056, -0.02], [0.0, 0.055, 0.057, -0.022], [-0.05, 0.062, 0.062, -0.03], [-0.1, 0.07, 0.068, -0.036]])
	shoulders(LEATHER)
	arm(-1.0, {"at": Vector3(-0.172, -0.158, -0.03), "color": SHIRT, "thick": 1.1})
	arm(1.0, {"at": Vector3(0.172, -0.158, -0.03), "color": SHIRT, "thick": 1.1})
	_waistcoat()
	_canary()
	_mug()


# Seventy years of smiling at people coming out of the cage.
func _weather() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.022, 0.078], [side * 0.036, 0.066], [side * 0.041, 0.05], [side * 0.038, 0.036]], 0.003) # nose to mouth
		crease([[side * 0.016, 0.106], [side * 0.03, 0.1015], [side * 0.046, 0.106]], 0.0026) # the bag under the eye
		crease([[side * 0.022, 0.099], [side * 0.033, 0.096], [side * 0.043, 0.099]], 0.0018)
		crease([[side * 0.048, 0.12], [side * 0.061, 0.127]], 0.0022) # crow's feet
		crease([[side * 0.049, 0.116], [side * 0.064, 0.1175]], 0.0022)
		crease([[side * 0.048, 0.112], [side * 0.062, 0.107]], 0.0022)
		crease([[side * 0.015, 0.1285], [side * 0.03, 0.1325], [side * 0.047, 0.127]], 0.002) # the fold of the lid
		crease([[side * 0.05, 0.062], [side * 0.054, 0.046], [side * 0.049, 0.03]], 0.0022) # down the cheek
	crease([[-0.03, 0.158], [0.0, 0.1605], [0.03, 0.158]], 0.0022) # across the forehead, under the cap
	crease([[-0.013, 0.027], [0.0, 0.0245], [0.013, 0.027]], 0.0024) # under the lip


# Old cuts, healed blue with the dust that was in them.
func _scars() -> void:
	crease([[0.03, 0.094], [0.041, 0.083], [0.047, 0.07]], 0.0034, SCAR)
	crease([[-0.05, 0.09], [-0.04, 0.081]], 0.003, SCAR)
	crease([[-0.02, 0.022], [-0.008, 0.012]], 0.003, SCAR)
	crease([[0.036, 0.142], [0.046, 0.158]], 0.003, SCAR) # through the end of a brow
	crease([[-0.03, 0.045], [-0.04, 0.034]], 0.0026, SCAR)


func _cap_edge(around: float) -> float:
	return 0.16 + 0.014 * cos(deg_to_rad(around))


# The flat cap, pulled forward over its peak, and the brass lamp on its front.
func _cap() -> void:
	# The cloth lies close over the skull and is pulled forward, slack, onto the peak.
	var top := shell(_cap_edge, CAP_SWELL, CAP, {"around": 72, "rows": 14, "rim": 0.02, "hem": INK,
		"folds": func(around: float, up: float) -> float: return (0.05 + 0.06 * smoothstep(80.0, 0.0, absf(around))) * pow(1.0 - up, 1.6) - 0.03 * up})
	add_part(top, head, "Cap")
	var peak := brim(_cap_edge, CAP_SWELL, func(around: float) -> float: return 0.034 * smoothstep(70.0, 22.0, absf(around)), CAP.darkened(0.18),
		{"droop": 0.005, "thick": 0.004})
	add_part(peak, head, "CapPeak")

	var lamp := BustKit.new()
	lamp.crease_deg = 50.0
	var at := skull_at(0.203, 0.0, CAP_SWELL + 0.05) - Vector3(0.0, 0.0, 0.006)
	var ahead := Vector3(0.0, 0.12, 1.0).normalized()
	var rings: Array[PackedVector3Array] = []
	for step: Array in [[0.0, 0.011], [0.012, 0.012], [0.014, 0.016], [0.022, 0.018]]:
		var ring := PackedVector3Array()
		for s in 20:
			var turn := TAU * float(s) / 20.0
			ring.append(at + ahead * float(step[0]) + (Vector3.RIGHT * cos(turn) + ahead.cross(Vector3.RIGHT) * sin(turn)) * float(step[1]))
		rings.append(ring)
	lamp.loft(rings, BRASS)
	lamp.cap(rings[0], at - ahead * 0.002, BRASS)
	lamp.tube(PackedVector3Array([at + Vector3(0.0, 0.01, 0.004), at + Vector3(0.0, 0.026, 0.002)]), Vector2(0.006, 0.006), 8, BRASS) # the water pot's cap
	add_part(lamp, head, "CapLamp", 0.8)
	# The reflector: bright, as brass is that someone polishes.
	var glass := BustKit.new()
	glass.plate(rings[3], Color(1.0, 0.93, 0.7, 0.8), ahead)
	var hub := PackedVector3Array()
	for s in 10:
		var turn := TAU * float(s) / 10.0
		hub.append(at + ahead * 0.0225 + (Vector3.RIGHT * cos(turn) + ahead.cross(Vector3.RIGHT) * sin(turn)) * 0.005)
	glass.plate(hub, BRASS.darkened(0.3), ahead)
	add_part(glass, head, "Reflector", 0.0)


# A leather waistcoat over a collarless shirt, a pocket full of other
# people's letters.
func _waistcoat() -> void:
	var band := collar({"color": SHIRT.lightened(0.1), "low": -0.075, "high": -0.036, "front": -0.05, "gap_deg": 8.0, "wide": Vector2(0.071, 0.068), "flare": 0.003, "thick": 0.004})
	add_part(band, self, "NeckBand")
	decal([[-0.04, -0.052], [0.04, -0.052], [0.05, -0.085], [0.0, -0.21], [-0.05, -0.085]], SHIRT, 0.002, true) # the shirt in the waistcoat's opening
	chest_line([[0.0, -0.06], [0.0, -0.2]], 0.002, INK, 0.003, false) # its placket
	for button: float in [-0.085, -0.118, -0.151]:
		decal(_round(Vector2(0.006, button), 0.0042), PAPER, 0.0034, true, 0.0012)
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.041, -0.05], [side * 0.051, -0.086], [side * 0.002, -0.212]], 0.003, INK, 0.003, false) # the waistcoat's edge
		chest_line([[side * 0.11, -0.085], [side * 0.126, -0.12], [side * 0.134, -0.165]], 0.0026, INK)
	# The pocket on his left, and what is in it.
	decal([[0.07, -0.118], [0.098, -0.106], [0.106, -0.14], [0.078, -0.15]], PAPER, 0.003, true, 0.0018)
	decal([[0.086, -0.112], [0.117, -0.108], [0.118, -0.142], [0.09, -0.146]], PAPER.darkened(0.08), 0.0042, true, 0.0018)
	decal([[0.062, -0.146], [0.128, -0.136], [0.13, -0.2], [0.066, -0.21]], LEATHER.lightened(0.07), 0.0054, true, 0.0024)


# Deputy, on his left shoulder.
func _canary() -> void:
	var bird := BustKit.new()
	var at := Vector3(0.128, -0.034, -0.012)
	var leans := Basis.from_euler(Vector3(deg_to_rad(-28.0), deg_to_rad(-30.0), 0.0))
	bird.blob(Transform3D(leans.scaled_local(Vector3(0.019, 0.021, 0.028)), at), CANARY, 3)
	var its_head := at + leans * Vector3(0.0, 0.016, 0.026)
	bird.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0145), its_head), CANARY, 3)
	bird.tube(PackedVector3Array([at + leans * Vector3(0.0, -0.004, -0.02), at + leans * Vector3(0.0, -0.01, -0.06)]), [Vector2(0.009, 0.005), Vector2(0.006, 0.003)], 8, CANARY.darkened(0.12), Vector3.UP) # tail
	bird.blob(Transform3D(leans.scaled_local(Vector3(0.006, 0.014, 0.022)), at + leans * Vector3(0.017, 0.002, -0.006)), CANARY.darkened(0.12), 2) # wing
	add_part(bird, self, "Canary", 0.8)
	var bits := BustKit.new()
	var faces := (leans * Vector3(0.35, 0.0, 1.0)).normalized()
	bits.tube(PackedVector3Array([its_head + faces * 0.012, its_head + faces * 0.024]), [Vector2(0.0045, 0.004), Vector2(0.0008, 0.0008)], 8, Color("#e8862a"))
	for eye_side: float in [-1.0, 1.0]:
		bits.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0026), its_head + leans * Vector3(eye_side * 0.011, 0.004, 0.009)), Color("#1a100c"), 1)
	add_part(bits, self, "CanaryFace", 0.0)


# The tin mug he holds out, the hand round it and the steam off it.
func _mug() -> void:
	var wrist := Vector3(-0.125, -0.1, 0.19)
	var held := hand({"wrist": wrist, "toward": Vector3(0.22, 0.06, 1.0), "palm": Vector3(1.0, 0.0, -0.22), "curl": [0.35, 0.44, 0.46, 0.5, 0.54], "size": HAND_SIZE, "spread": 0.15})
	limb([Vector3(-0.23, -0.3, 0.02), wrist + Vector3(-0.012, -0.012, -0.04), wrist], [0.05, 0.041, 0.034], skin, self, "Forearm")

	var mug := BustKit.new()
	mug.crease_deg = 50.0
	var middle := held * (Vector3(0.004, 0.078, 0.06) * HAND_SIZE)
	var up := held.basis.x.normalized()
	var radius := 0.041
	var half := 0.046
	var across := up.cross(Vector3.BACK).normalized()
	var toward := across.cross(up).normalized()
	var rings: Array[PackedVector3Array] = []
	for step: Array in [[-half, radius * 0.96], [half, radius], [half, radius - 0.004], [half - 0.012, radius - 0.004]]:
		var ring := PackedVector3Array()
		for s in 28:
			var turn := TAU * float(s) / 28.0
			ring.append(middle + up * float(step[0]) + (across * cos(turn) + toward * sin(turn)) * float(step[1]))
		rings.append(ring)
	mug.loft([rings[0], rings[1]] as Array[PackedVector3Array], TIN)
	mug.loft([rings[1], rings[2]] as Array[PackedVector3Array], TIN.lightened(0.2)) # the rolled rim
	mug.loft([rings[2], rings[3]] as Array[PackedVector3Array], TIN.darkened(0.3))
	mug.plate(rings[0], TIN.darkened(0.2), -up)
	mug.plate(rings[3], TEA, up)
	# The handle, on the side away from his hand.
	var out := (held.basis.z.normalized() * 0.55 + toward * 0.84).normalized()
	mug.tube(BustKit.curve(PackedVector3Array([middle + up * 0.03 + out * (radius - 0.003), middle + up * 0.03 + out * (radius + 0.026), middle - up * 0.018 + out * (radius + 0.026), middle - up * 0.024 + out * (radius - 0.003)]), 5), Vector2(0.0045, 0.007), 8, TIN, out)
	add_part(mug, self, "Mug")

	var steam := BustKit.new()
	var rises: Array = [[-0.014, 0.0, 0.012, 0.11], [0.012, 0.006, -0.011, 0.085]]
	for wisp: Array in rises:
		var from := middle + up * half + across * float(wisp[0]) + toward * float(wisp[1])
		var rough := PackedVector3Array()
		for step in 6:
			var along := float(step) / 5.0
			rough.append(from + Vector3(float(wisp[2]) * sin(along * 7.0), float(wisp[3]) * along, 0.0))
		var path := BustKit.curve(rough, 5)
		var radii: Array = []
		for i in path.size():
			var share := float(i) / float(path.size() - 1)
			radii.append(Vector2(0.0042 * sin(share * PI) + 0.001, 0.0014))
		steam.tube(path, radii, 6, STEAM, Vector3.BACK)
	add_part(steam, self, "Steam", 0.0)


# A round outline, for a button.
func _round(at: Vector2, radius: float) -> Array:
	var outline: Array = []
	for step in 10:
		var turn := TAU * float(step) / 10.0
		outline.append([at.x + cos(turn) * radius, at.y + sin(turn) * radius])
	return outline
