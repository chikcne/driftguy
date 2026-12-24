extends KeeperBust

# Dr. Quist of Station Nine: short and round, pale with pink in her cheeks, a
# great mass of frizzy dark hair going grey held down by a big pair of
# headphones. Nearly front on, her head cocked toward the ear that is covered
# and a hand pressing the cup to it, the other hand up with a finger raised
# for quiet and a stick of chalk in it. Her eyes are down and aside: she is
# listening, and smiling at what she hears. A green desk lamp lights her and
# the red cage lamp edges her other cheek.

const HAIR := Color("#3f3733")
const GREY := Color("#a9a59c")
const BLUSH := Color("#f08f8c")
const COAT := Color("#e6e3d3")
const QUILT := Color("#aeb1a0")
const SUIT := Color("#3c5863")
const PHONES := Color("#7d8a80")
const PHONE_PLATE := Color("#2c302f")
const CUSHION := Color("#6b4a3b")
const BRASS := Color(0.86, 0.68, 0.3, 0.85)
const CHALK := Color("#f4eedc")
const HAIR_SWELL := 0.3
const HAND_SIZE := 0.94
const COVERED_EAR := Vector3(0.094, 0.108, -0.004) # the middle of the cup on her left ear
const OTHER_CUP_AROUND := -118.0 # where the other cup sits, pushed back off her right ear

const HAIRLINE: Array = [
	[-180.0, 0.03], [-125.0, 0.04], [-104.0, 0.132], [-84.0, 0.136], [-70.0, 0.118], [-54.0, 0.158], [-26.0, 0.172], [0.0, 0.168],
	[26.0, 0.173], [54.0, 0.158], [70.0, 0.1], [90.0, 0.06], [125.0, 0.04], [180.0, 0.03],
]


func _build() -> void:
	skin = Color("#f3d2bf")
	shadow_light = Color(0.38, 0.52, 0.47)
	key_from = Vector3(-0.62, 0.45, 0.65)
	key_color = Color(0.9, 1.0, 0.9)
	second_from = Vector3(0.82, 0.08, -0.56)
	second_color = Color(0.9, 0.16, 0.12)
	second_reach = 0.5
	ground_behind_lit = Color("#587a68")
	ground_behind_shadow = Color("#3f5a4e")
	frame_middle = Vector3(0.0, 0.052, 0.0)
	frame_height = 0.5
	turn_deg = 3.0
	head_turn_deg = 5.0
	head_tilt_deg = 9.0
	head_nod_deg = 3.0
	jaw_drop = 0.003
	# A round face: full cheeks, a small chin, not much jaw.
	skull = [
		[-0.008, 0.050, 0.066, 0.032, 0.02, 2.0],
		[0.000, 0.048, 0.076, 0.028, 0.031, 2.2],
		[0.012, 0.042, 0.080, 0.016, 0.043, 2.2],
		[0.028, 0.030, 0.081, 0.000, 0.054, 2.3],
		[0.045, 0.015, 0.085, -0.028, 0.063, 2.3],
		[0.062, 0.010, 0.086, -0.060, 0.069, 2.3],
		[0.080, 0.010, 0.085, -0.086, 0.073, 2.3],
		[0.097, 0.015, 0.082, -0.099, 0.075, 2.3],
		[0.115, 0.005, 0.079, -0.105, 0.075, 2.4],
		[0.135, -0.005, 0.086, -0.106, 0.075, 2.4],
		[0.158, -0.012, 0.086, -0.103, 0.075, 2.3],
		[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.033, 0.115, 0.078), "reach": 0.019, "push": Vector3(0.0, 0.0, -0.008)}, # eye sockets
		{"at": Vector3(0.046, 0.082, 0.062), "reach": 0.026, "push": Vector3(0.004, 0.003, 0.01)}, # round cheeks, lifted by the smile
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.003)}, # the muzzle
		{"at": Vector3(0.0, 0.008, 0.078), "reach": 0.016, "push": Vector3(0.0, 0.0, 0.004)}, # a small chin
	]
	eye_apart = 0.033
	eye_height = 0.115
	eye_radius = 0.0175
	chest = [
		[-0.50, -0.02, 0.11, -0.115, 0.16, 2.6],
		[-0.32, -0.02, 0.118, -0.12, 0.168, 2.6],
		[-0.20, -0.02, 0.114, -0.12, 0.172, 2.6],
		[-0.13, -0.025, 0.094, -0.115, 0.17, 2.4],
		[-0.092, -0.03, 0.07, -0.105, 0.152, 2.3],
		[-0.064, -0.03, 0.05, -0.094, 0.112, 2.2],
		[-0.044, -0.03, 0.034, -0.084, 0.07, 2.0],
	]

	head_skin()
	var down_and_aside := Vector3(0.44, -0.36, 0.82)
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#5d4a36"), "gaze": down_and_aside, "open_upper": 29.0, "open_lower": 12.0, "corner_in": -4.0, "corner_out": -1.0})
		brow(side, [[0.011, 0.143], [0.024, 0.153], [0.04, 0.1565], [0.054, 0.152], [0.063, 0.143]], {"thick": 0.0032, "color": HAIR.lightened(0.12)})
	ear(-1.0, {"at": Vector3(-0.077, 0.104, -0.006)})
	nose({"top": 0.129, "tip": 0.081, "base": 0.075, "out": 0.024, "wide": 0.0165, "hump": 0.0, "bridge": 0.0068})
	mouth({"height": 0.053, "wide": 0.028, "droop": -0.0085, "open": 0.009, "upper": 0.0024, "lower": 0.0036, "color": Color("#cf6f72"), "teeth": 0.0055})
	_pleased()

	_hair()
	_headphones()

	neck([[0.07, 0.05, 0.054, -0.02], [0.0, 0.051, 0.054, -0.022], [-0.05, 0.057, 0.058, -0.03], [-0.1, 0.064, 0.064, -0.036]])
	shoulders(COAT)
	_coat()
	_hearing_aid()
	_quiet()
	_pressing_the_cup()


# Pale, with the pink of her cheeks kept.
func skin_at(point: Vector3) -> Color:
	var pink := 0.0
	for side: float in [-1.0, 1.0]:
		pink += exp(-point.distance_squared_to(Vector3(side * 0.047, 0.082, 0.072)) / (0.021 * 0.021))
	return skin.lerp(BLUSH, clampf(pink, 0.0, 1.0) * 0.8)


# A place on her head as a place on her body, and the other way.
func _from_head(at: Vector3) -> Vector3:
	return head_pivot + _head_held() * (at - head_pivot)


func _to_head(at: Vector3) -> Vector3:
	return head_pivot + _head_held().inverse() * (at - head_pivot)


# The lines of someone who smiles like this often.
func _pleased() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.021, 0.08], [side * 0.033, 0.072], [side * 0.039, 0.06], [side * 0.038, 0.05]], 0.0022) # nose to mouth
		crease([[side * 0.043, 0.062], [side * 0.045, 0.053]], 0.0018) # the dimple
		crease([[side * 0.019, 0.1035], [side * 0.032, 0.0995], [side * 0.046, 0.1035]], 0.002) # under the eye
		crease([[side * 0.017, 0.132], [side * 0.033, 0.1365], [side * 0.05, 0.13]], 0.0018) # the fold of the lid
		crease([[side * 0.052, 0.117], [side * 0.062, 0.121]], 0.0018) # at the corner of the eye
		crease([[side * 0.052, 0.113], [side * 0.062, 0.111]], 0.0018)
	crease([[-0.011, 0.024], [0.0, 0.0215], [0.011, 0.024]], 0.002) # under the lip
	crease([[-0.026, -0.002], [0.0, -0.006], [0.026, -0.002]], 0.0022) # the second chin


# How far her hair stands off her head: a cloud of it, lumpy with frizz,
# pressed flat where the band of the headphones crosses it.
func _frizz(around: float, up: float) -> float:
	var lumps := 0.06 * sin(deg_to_rad(around * 5.0 + up * 260.0)) * sin(deg_to_rad(around * 3.0 - up * 190.0 + 40.0)) + 0.03 * sin(deg_to_rad(around * 11.0 + up * 420.0))
	var under_band := maxf(exp(-pow((absf(around) - 92.0) / 14.0, 2.0)), smoothstep(0.66, 0.95, up))
	var over_brow := exp(-pow(around / 60.0, 2.0)) * (1.0 - up) * (1.0 - up)
	return (lumps + 0.03) * (1.0 - under_band) - (HAIR_SWELL - 0.1) * under_band - 0.17 * over_brow


func _hair() -> void:
	var hairline := func(around: float) -> float: return round_the_head(HAIRLINE, around)
	var hair := shell(hairline, HAIR_SWELL, HAIR, {"around": 96, "rows": 16, "hem": INK, "folds": _frizz})
	# The frizz: curls all over it, close enough to be one mass with a
	# scalloped edge, and none where the band presses it down.
	var count := 0
	for height: float in [0.03, 0.062, 0.094, 0.126, 0.158, 0.188, 0.214]:
		var step := 15.0 if height < 0.2 else 22.0
		var around := -180.0 + fmod(height * 2300.0, step)
		while around < 180.0:
			count += 1
			var chance := absf(fmod(sin(float(count) * 12.9898) * 43758.5453, 1.0))
			var at_band := absf(absf(around) - 92.0) < 12.0 and height > 0.1
			var on_face := height < float(hairline.call(around)) + 0.012 or (absf(around) < 24.0 and height > 0.172)
			var under_cup := (around > 60.0 and around < 122.0 and height < 0.15) or (absf(around - OTHER_CUP_AROUND) < 24.0 and height > 0.08 and height < 0.17)
			if not at_band and not on_face and not under_cup:
				var size := 0.021 + 0.008 * chance
				var color := HAIR.lerp(GREY, 0.28) if count % 4 == 0 else HAIR
				hair.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), skull_at(height, around, HAIR_SWELL + 0.04 + 0.06 * chance)), color, 2)
			around += step * (0.85 + 0.3 * chance)
	add_part(hair, head, "Hair")


# The headphones: a cup pressed over her left ear, the other pushed back
# behind her right, and the band between them over the top of her head.
func _headphones() -> void:
	var kit := BustKit.new()
	kit.crease_deg = 50.0
	var pushed_back := skull_at(0.136, OTHER_CUP_AROUND, 0.42)
	var faces: Array = [Vector3.RIGHT, Vector3(pushed_back.x - skull_middle.x, 0.0, pushed_back.z - skull_middle.z).normalized()]
	var middles: Array = [COVERED_EAR, pushed_back]
	for i in 2:
		var out: Vector3 = faces[i]
		var middle: Vector3 = middles[i]
		kit.tube(PackedVector3Array([middle - out * 0.012, middle + out * 0.014, middle + out * 0.021]), [Vector2(0.046, 0.046), Vector2(0.046, 0.046), Vector2(0.037, 0.037)], 24, PHONES, Vector3.UP)
		kit.tube(PackedVector3Array([middle + out * 0.02, middle + out * 0.0245]), Vector2(0.024, 0.024), 16, PHONE_PLATE, Vector3.UP)
		kit.tube(PackedVector3Array([middle - out * 0.022, middle - out * 0.01]), Vector2(0.041, 0.041), 20, CUSHION, Vector3.UP)
	add_part(kit, head, "Headphones")
	var band := BustKit.new()
	var over := BustKit.curve(PackedVector3Array([
		COVERED_EAR + Vector3(0.006, 0.04, 0.0), skull_at(0.205, 90.0, 0.34), skull_top + Vector3(0.0, 0.05, 0.004), skull_at(0.205, -94.0, 0.34), pushed_back + Vector3(-0.004, 0.04, 0.0),
	]), 8)
	band.tube(over, Vector2(0.006, 0.013), 8, PHONES, Vector3.BACK)
	add_part(band, head, "HeadphoneBand")
	# The lead, down from the cup she is listening to.
	var lead := BustKit.new()
	var foot := COVERED_EAR + Vector3(0.006, -0.04, 0.0)
	lead.tube(BustKit.curve(PackedVector3Array([foot, foot + Vector3(0.012, -0.05, 0.01), foot + Vector3(0.0, -0.11, 0.03), foot + Vector3(0.02, -0.2, 0.04), foot + Vector3(0.01, -0.34, 0.04)]), 6), Vector2(0.0026, 0.0026), 6, PHONE_PLATE)
	add_part(lead, head, "HeadphoneLead", 0.0)


# A quilted lab coat over a boiler suit.
func _coat() -> void:
	decal([[-0.04, -0.05], [0.0, -0.048], [0.04, -0.05], [0.02, -0.1], [0.0, -0.135], [-0.02, -0.1]], SUIT, 0.002, true)
	for side: float in [-1.0, 1.0]:
		decal([[side * 0.041, -0.048], [side * 0.078, -0.058], [side * 0.09, -0.125], [side * 0.046, -0.118], [side * 0.002, -0.14]], COAT.lightened(0.25), 0.0052, true, 0.0026) # the lapel
	# The quilting, in squares set on their corners.
	for lean: float in [-1.0, 1.0]:
		for row in 9:
			var top := Vector2(-0.2 + 0.05 * float(row), -0.1)
			var line: Array = []
			for step in 7:
				var at := top + Vector2(lean * 0.15, -0.16) * (float(step) / 6.0)
				if absf(at.x) <= 0.128:
					line.append([at.x, at.y])
			if line.size() >= 2:
				chest_line(line, 0.0016, QUILT, MARK_LIFT, false)
	chest_line([[0.0, -0.14], [0.002, -0.24]], 0.0026, INK, MARK_LIFT, false) # where it buttons
	var up := collar({"color": COAT, "low": -0.086, "high": -0.022, "front": -0.052, "gap_deg": 38.0, "wide": Vector2(0.07, 0.066), "flare": 0.016})
	add_part(up, self, "Collar")


# The hearing aid she built from a geophone, in the ear the headphones leave
# uncovered, and its wire into her collar.
func _hearing_aid() -> void:
	var kit := BustKit.new()
	var in_ear := _from_head(Vector3(-0.086, 0.103, 0.002))
	kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.006, 0.0085, 0.0075)), in_ear), BRASS, 2)
	add_part(kit, self, "HearingAid", 0.6)
	var wire := BustKit.new()
	wire.tube(BustKit.curve(PackedVector3Array([in_ear + Vector3(0.0, -0.006, 0.0), in_ear + Vector3(-0.006, -0.05, 0.006), Vector3(-0.07, -0.02, 0.03), Vector3(-0.056, -0.06, 0.04)]), 6), Vector2(0.0016, 0.0016), 6, Color("#8a3a2c"))
	add_part(wire, self, "HearingAidWire", 0.0)


# Her right hand, up beside her face: one finger raised for quiet, and the
# chalk she was writing with still between the next two.
func _quiet() -> void:
	var shoulder := Vector3(-0.156, -0.15, -0.03)
	var elbow := Vector3(-0.215, -0.3, 0.1)
	var wrist := Vector3(-0.158, -0.085, 0.14)
	var sleeve := BustKit.new()
	sleeve.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.046, 0.058, 0.052)), shoulder), COAT, 3)
	add_part(sleeve, self, "Shoulder")
	limb([shoulder, elbow], [0.047, 0.043], COAT, self, "UpperArm")
	limb([elbow, wrist + Vector3(-0.006, -0.02, -0.004)], [0.043, 0.034], COAT, self, "Sleeve")
	var up := hand({"wrist": wrist, "toward": Vector3(0.1, 1.0, -0.06), "palm": Vector3(0.25, 0.0, 1.0), "curl": [0.7, 0.03, 0.8, 0.9, 0.92], "size": HAND_SIZE, "spread": 0.15})
	var chalk := BustKit.new()
	chalk.crease_deg = 50.0
	var held := up * (Vector3(-0.004, 0.104, 0.03) * HAND_SIZE)
	var along := (up.basis * Vector3(-0.75, 0.5, 0.35)).normalized()
	chalk.tube(PackedVector3Array([held - along * 0.02, held + along * 0.052]), Vector2(0.0052, 0.0052), 10, CHALK, up.basis.z)
	add_part(chalk, self, "Chalk", 0.8)


# Her left hand, pressing the cup to her ear. It goes with her head.
func _pressing_the_cup() -> void:
	var shoulder := Vector3(0.156, -0.15, -0.03)
	var elbow := Vector3(0.25, -0.17, 0.13)
	var wrist := COVERED_EAR + Vector3(0.062, -0.07, 0.012)
	var sleeve := BustKit.new()
	sleeve.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.046, 0.058, 0.052)), shoulder), COAT, 3)
	add_part(sleeve, self, "Shoulder")
	limb([shoulder, elbow], [0.047, 0.043], COAT, self, "UpperArm")
	limb([_to_head(elbow), wrist + Vector3(0.012, -0.02, 0.004)], [0.043, 0.034], COAT, head, "Sleeve")
	hand({"wrist": wrist, "toward": Vector3(-0.28, 1.0, -0.06), "palm": Vector3(-0.8, -0.12, -0.58), "left": true, "curl": [0.3, 0.3, 0.34, 0.38, 0.42], "size": HAND_SIZE, "spread": 0.55, "on": head})
