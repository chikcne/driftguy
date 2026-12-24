extends KeeperBust

# Shunt, the Pointsman of the cabin over the line: heavy in the shoulder,
# under the striped cap of a railway nobody remembers, the left side of his
# jaw and neck glazed by an old steam burn. Seen from a little below, as if
# from the cabin stair: his head is down and he looks out from under the peak,
# both hands on a lever at the bottom of the picture. Cold white light from
# above, and the red lamp down the scarred side.

const CAP := Color("#dfe3e8")
const CAP_STRIPE := Color("#44567a")
const CAP_BAND := Color("#2c3650")
const PEAK := Color("#232831")
const HAIR := Color("#3b3c42")
const STUBBLE := Color("#4c4c55")
const BURN := Color("#d9a08c")
const BURN_LINE := Color("#8e4a3c")
const JACKET := Color("#39434f")
const SHIRT := Color("#8e959d")
const LEATHER := Color("#77532f")
const STEEL := Color("#aab1ba")
const LEVER_RED := Color("#b3261e")
const CAP_SWELL := 0.06
const HAND_SIZE := 1.0
const PATCH_FACET := 0.006

const HAIRLINE: Array = [
	[-180.0, 0.05], [-128.0, 0.064], [-108.0, 0.09], [-84.0, 0.088], [-70.0, 0.13], [-55.0, 0.16], [0.0, 0.17],
	[55.0, 0.16], [70.0, 0.13], [84.0, 0.088], [108.0, 0.09], [128.0, 0.064], [180.0, 0.05],
]


func _build() -> void:
	skin = Color("#b47c5c")
	shadow_light = Color(0.34, 0.36, 0.5)
	key_from = Vector3(-0.3, 0.5, 0.8)
	key_color = Color(0.93, 0.97, 1.0)
	second_from = Vector3(0.85, 0.0, -0.55)
	second_color = Color(0.95, 0.13, 0.08)
	second_reach = 0.5
	ground_behind_lit = Color("#353d47")
	ground_behind_shadow = Color("#272c34")
	frame_middle = Vector3(0.0, 0.035, 0.0)
	frame_height = 0.52
	view_rise_deg = -9.0
	turn_deg = -8.0
	head_turn_deg = -13.0
	head_nod_deg = 11.0
	jaw_drop = 0.003
	# A square head: the jaw as wide as the cheekbones, a broad chin and a
	# heavy ridge over the eyes.
	skull = [
		[-0.008, 0.052, 0.066, 0.036, 0.016, 2.2],
		[0.000, 0.050, 0.080, 0.030, 0.033, 2.8],
		[0.012, 0.042, 0.084, 0.016, 0.045, 2.9],
		[0.028, 0.030, 0.082, 0.000, 0.057, 2.8],
		[0.045, 0.015, 0.085, -0.028, 0.064, 2.6],
		[0.062, 0.010, 0.086, -0.060, 0.067, 2.5],
		[0.080, 0.010, 0.084, -0.086, 0.069, 2.4],
		[0.097, 0.015, 0.082, -0.099, 0.072, 2.4],
		[0.115, 0.005, 0.080, -0.105, 0.073, 2.4],
		[0.135, -0.005, 0.090, -0.106, 0.074, 2.4],
		[0.158, -0.012, 0.087, -0.103, 0.075, 2.3],
		[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.032, 0.116, 0.078), "reach": 0.019, "push": Vector3(0.0, 0.0, -0.012)}, # eye sockets
		{"at": Vector3(0.03, 0.14, 0.086), "reach": 0.018, "push": Vector3(0.0, 0.0, 0.004)}, # the ridge over them
		{"at": Vector3(0.054, 0.094, 0.058), "reach": 0.02, "push": Vector3(0.005, 0.0, 0.007)}, # cheekbones
		{"at": Vector3(0.05, 0.062, 0.055), "reach": 0.022, "push": Vector3(-0.004, 0.0, -0.004)}, # the hollow under them
		{"at": Vector3(0.056, 0.03, 0.004), "reach": 0.022, "push": Vector3(0.005, -0.003, 0.0)}, # the corner of the jaw
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.008, 0.082), "reach": 0.02, "push": Vector3(0.0, 0.0, 0.006)}, # chin
	]
	eye_apart = 0.0325
	chest = [
		[-0.50, -0.02, 0.105, -0.115, 0.186, 2.6],
		[-0.32, -0.02, 0.115, -0.12, 0.196, 2.6],
		[-0.20, -0.02, 0.112, -0.122, 0.203, 2.6],
		[-0.135, -0.025, 0.092, -0.118, 0.205, 2.5],
		[-0.098, -0.03, 0.068, -0.108, 0.192, 2.4],
		[-0.07, -0.03, 0.05, -0.096, 0.146, 2.2],
		[-0.048, -0.03, 0.034, -0.085, 0.086, 2.0],
	]

	head_skin()
	_stubble()
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#3f3a3a"), "gaze": Vector3(0.36, 0.06, 1.0), "open_upper": 15.0, "open_lower": 9.0, "corner_in": -5.0, "corner_out": -3.0})
		brow(side, [[0.008, 0.136], [0.022, 0.1405], [0.04, 0.1415], [0.055, 0.1385], [0.065, 0.132]], {"thick": 0.0054, "color": Color("#2b2a2e")})
		ear(side, {"at": Vector3(side * 0.075, 0.104, -0.006), "size": Vector3(0.0075, 0.033, 0.02)})
	_glints(Vector3(0.36, 0.06, 1.0))
	nose({"top": 0.132, "tip": 0.072, "base": 0.067, "out": 0.031, "wide": 0.0215, "hump": 0.003, "bridge": 0.009})
	mouth({"height": 0.046, "wide": 0.0225, "droop": 0.0065, "open": 0.0075, "upper": 0.0018, "lower": 0.003, "color": skin.darkened(0.3),
		"teeth": 0.004, "lower_teeth": 0.0034, "tooth_lines": 2})
	_lines()
	_burn()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.022, HAIR, {"around": 96, "rows": 10, "hem": INK})
	add_part(hair, head, "Hair")
	_cap()

	neck([[0.07, 0.052, 0.056, -0.02], [0.0, 0.056, 0.058, -0.022], [-0.05, 0.064, 0.064, -0.03], [-0.1, 0.072, 0.07, -0.036]])
	neck_cord(-1.0, 0.007)
	neck_cord(1.0, 0.007)
	_burn_on_the_neck()
	shoulders(JACKET)
	arm(-1.0, {"at": Vector3(-0.192, -0.17, -0.03), "color": JACKET, "thick": 1.2, "to": Vector3(-0.215, -0.5, 0.07)})
	arm(1.0, {"at": Vector3(0.192, -0.17, -0.03), "color": JACKET, "thick": 1.2, "to": Vector3(0.215, -0.5, 0.07)})
	_jacket()
	_whistle()
	_lever()


# One hard point of light in each eye, which is all the peak's shadow leaves.
func _glints(gaze: Vector3) -> void:
	var kit := BustKit.new()
	for side: float in [-1.0, 1.0]:
		var centre := Vector3(side * eye_apart, eye_height, eye_depth)
		_ball_cap(kit, centre, (gaze.normalized() + Vector3(-0.2, 0.06, 0.0)).normalized(), eye_radius + 0.0016, 9.0, Color(1.0, 1.0, 1.0, 0.0))
	add_part(kit, head, "Glints", 0.0)


# The grey-black stubble: one flat tone over the jaw, the chin and the lip.
func _stubble() -> void:
	var shade := skin.lerp(STUBBLE, 0.42)
	_patch(_marks, _face, [[-0.075, 0.074], [-0.05, 0.066], [-0.03, 0.071], [-0.013, 0.0655], [0.013, 0.0655], [0.03, 0.071], [0.05, 0.066], [0.075, 0.074], [0.075, -0.012], [-0.075, -0.012]], shade, 0.0, 0.0004)
	for side: float in [-1.0, 1.0]:
		_patch(_marks, _face, [[-0.006, 0.086], [0.02, 0.074], [0.09, 0.068], [0.09, -0.012], [0.0, -0.012], [-0.012, 0.03]], shade, side, 0.0004)


# A tight jaw and a brow drawn down.
func _lines() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.021, 0.074], [side * 0.032, 0.061], [side * 0.034, 0.043]], 0.003) # nose to mouth
		crease([[side * 0.034, 0.04], [side * 0.036, 0.03]], 0.0022) # below the corner of the mouth
		crease([[side * 0.017, 0.107], [side * 0.031, 0.1025], [side * 0.046, 0.106]], 0.0024) # under the eye
		crease([[side * 0.05, 0.119], [side * 0.062, 0.123]], 0.002) # crow's feet
		crease([[side * 0.05, 0.115], [side * 0.062, 0.113]], 0.002)
		crease([[side * 0.052, 0.086], [side * 0.057, 0.066], [side * 0.053, 0.046]], 0.0026) # the muscle of the jaw, set
		crease([[side * 0.006, 0.136], [side * 0.0045, 0.149]], 0.0026) # between the brows
		crease([[side * 0.016, 0.1295], [side * 0.032, 0.1325], [side * 0.05, 0.127]], 0.002) # the fold of the lid
	crease([[0.0, 0.014], [0.0005, 0.003]], 0.0022) # the cleft of the chin
	crease([[-0.013, 0.027], [0.0, 0.0245], [0.013, 0.027]], 0.0024) # under the lip


# The steam burn down the left of his jaw: glazed, paler than the rest, and
# puckered at its edge.
func _burn() -> void:
	var edge: Array = [[-0.014, 0.07], [0.008, 0.079], [0.03, 0.066], [0.05, 0.05], [0.058, 0.028], [0.05, 0.012], [0.034, 0.01], [0.014, 0.026], [-0.008, 0.044], [-0.02, 0.054]]
	_patch(_marks, _face, edge, BURN, 1.0, 0.0011)
	for i in edge.size():
		var from: Array = edge[i]
		var to: Array = edge[(i + 1) % edge.size()]
		var bulge: Array = [(float(from[0]) + float(to[0])) * 0.5 + (float(to[1]) - float(from[1])) * 0.12, (float(from[1]) + float(to[1])) * 0.5 - (float(to[0]) - float(from[0])) * 0.12]
		_draw_on(_marks, _face, [from, bulge, to], 0.0022, BURN_LINE, 1.0, 0.0018)
	# The shine of it, and the skin drawn tight across it.
	_patch(_marks, _face, [[0.004, 0.066], [0.022, 0.062], [0.034, 0.046], [0.024, 0.04], [0.01, 0.052]], BURN.lightened(0.4), 1.0, 0.0016)
	_draw_on(_marks, _face, [[0.0, 0.046], [0.016, 0.036], [0.036, 0.034]], 0.0018, BURN_LINE, 1.0, 0.0018)
	_draw_on(_marks, _face, [[0.024, 0.024], [0.042, 0.02]], 0.0016, BURN_LINE, 1.0, 0.0018)


func _burn_on_the_neck() -> void:
	var edge: Array = [[-0.052, 0.0], [-0.02, 0.004], [0.006, -0.008], [0.014, -0.034], [0.002, -0.058], [-0.03, -0.066], [-0.056, -0.05], [-0.062, -0.022]]
	_patch(_body_marks, _neck, edge, BURN, 1.0, 0.0011)
	for i in edge.size() - 1:
		_draw_on(_body_marks, _neck, [edge[i + 1], edge[(i + 2) % edge.size()]], 0.0022, BURN_LINE, 1.0, 0.0018)
	_draw_on(_body_marks, _neck, [[-0.04, -0.02], [-0.02, -0.03], [-0.006, -0.028]], 0.0018, BURN_LINE, 1.0, 0.0018)


func _cap_edge(around: float) -> float:
	return 0.143 + 0.02 * cos(deg_to_rad(around))


# The striped cap: a soft crown fuller than its band, and a dark peak that
# keeps the light off his eyes.
func _cap() -> void:
	var top := crown(_cap_edge, CAP_SWELL, [[0.0, 0.0], [0.024, 0.002], [0.056, 0.013], [0.088, 0.013], [0.104, 0.0]], CAP,
		{"dome": 0.007, "hem": INK, "around": 72, "band": [0.0, 0.02, CAP_BAND]})
	_stripe(top)
	add_part(top, head, "Cap")
	var peak := brim(_cap_edge, CAP_SWELL, func(around: float) -> float: return 0.062 * smoothstep(66.0, 24.0, absf(around)), PEAK, {
		"under": PEAK.darkened(0.3), "droop": 0.016, "thick": 0.0045, "rise": 0.002,
	})
	add_part(peak, head, "Peak")


# The stripes down the crown, one every few degrees round the head, from
# above the band to where the top turns over.
func _stripe(top: BustKit) -> void:
	for step in 48:
		var around := 360.0 * float(step) / 48.0
		var out := Vector3(sin(deg_to_rad(around)), 0.0, cos(deg_to_rad(around)))
		var foot := skull_middle.y + (_cap_edge(around) - skull_middle.y) * (1.0 + CAP_SWELL) + 0.023
		var path := PackedVector3Array()
		var normals := PackedVector3Array()
		for rung in 9:
			var height := lerpf(foot, 0.243, float(rung) / 8.0)
			var met := top.hit(Vector3(skull_middle.x, height, skull_middle.z) + out * 0.5, -out)
			if met.is_empty():
				continue
			path.append((met["point"] as Vector3) + (met["normal"] as Vector3) * MARK_LIFT)
			normals.append(met["normal"])
		if path.size() >= 2:
			_marks.strip(path, normals, 0.0036, CAP_STRIPE)


# A dark work jacket, open at the neck over a grey shirt.
func _jacket() -> void:
	var up := collar({"color": JACKET.lightened(0.07), "low": -0.092, "high": -0.022, "front": -0.058, "gap_deg": 36.0, "wide": Vector2(0.08, 0.076), "flare": 0.02})
	add_part(up, self, "Collar")
	decal([[-0.05, -0.062], [0.05, -0.062], [0.03, -0.12], [0.0, -0.17], [-0.03, -0.12]], SHIRT, 0.002, true)
	for side: float in [-1.0, 1.0]:
		decal([[side * 0.05, -0.064], [side * 0.092, -0.078], [side * 0.1, -0.142], [side * 0.05, -0.132], [side * 0.004, -0.172]], JACKET.lightened(0.09), 0.0052, true, 0.0026) # lapels
		chest_line([[side * 0.126, -0.094], [side * 0.142, -0.13], [side * 0.148, -0.18]], 0.0028, INK) # the pull of the cloth from the shoulder
		chest_line([[side * 0.07, -0.16], [side * 0.095, -0.182], [side * 0.108, -0.21]], 0.0024, INK)
	chest_line([[0.0, -0.174], [0.002, -0.24]], 0.0026, INK, MARK_LIFT, false)


# The whistle on its chain, where the light finds it.
func _whistle() -> void:
	var hung := on_chest(0.09, -0.116, 0.009)["point"] as Vector3
	var chain := BustKit.new()
	for from: Array in [[-0.064, -0.06], [0.066, -0.062]]:
		var rough := PackedVector3Array([on_chest(from[0], from[1], 0.006)["point"]])
		for share: float in [0.35, 0.7]:
			var x := lerpf(from[0], 0.09, share)
			var y := lerpf(from[1], -0.116, pow(share, 0.75))
			rough.append(on_chest(x, y, 0.008)["point"])
		rough.append(hung)
		chain.rope(BustKit.curve(rough, 8), 0.0021, STEEL, 0.0062, 0.36, Vector3.BACK)
	add_part(chain, self, "Chain", 0.0)
	var whistle := BustKit.new()
	whistle.crease_deg = 50.0
	var bright := Color(0.86, 0.9, 0.95, 0.72)
	var lies := Vector3(-0.3, -0.94, 0.1).normalized()
	whistle.tube(PackedVector3Array([hung + Vector3(0.0, 0.002, 0.003), hung + lies * 0.036 + Vector3(0.0, 0.0, 0.003)]), Vector2(0.0072, 0.0072), 12, bright, Vector3.BACK)
	whistle.tube(PackedVector3Array([hung + lies * 0.036 + Vector3(0.0, 0.0, 0.003), hung + lies * 0.05 + Vector3(0.0, 0.0, 0.003)]), Vector2(0.0058, 0.0036), 10, STEEL, Vector3.BACK)
	add_part(whistle, self, "Whistle", 0.7)


# The lever, with its red band under the knob, and both hands on it: the
# left in the fireman's gauntlet he does not take off.
func _lever() -> void:
	var top := Vector3(0.012, -0.088, 0.262)
	var foot := Vector3(0.016, -0.6, 0.31)
	var bar := BustKit.new()
	bar.crease_deg = 50.0
	bar.tube(PackedVector3Array([top, foot]), Vector2(0.0115, 0.0115), 12, STEEL, Vector3.BACK)
	bar.tube(PackedVector3Array([top.lerp(foot, 0.034), top.lerp(foot, 0.078)]), Vector2(0.0136, 0.0136), 12, LEVER_RED, Vector3.BACK) # its band
	bar.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.015, 0.012, 0.015)), top), STEEL, 2)
	add_part(bar, self, "Lever", 0.9)

	var right_grip := top.lerp(foot, 0.15)
	var right_wrist := _grip({"at": right_grip, "toward": Vector3(0.3, 0.16, 1.0), "palm": Vector3(1.0, 0.0, -0.25), "curl": [0.7, 0.86, 0.88, 0.9, 0.92], "size": HAND_SIZE, "spread": 0.1})
	limb([Vector3(-0.23, -0.34, 0.06), right_wrist], [0.052, 0.037], JACKET, self, "Sleeve")
	var left_grip := top.lerp(foot, 0.258)
	var left_wrist := _grip({"at": left_grip, "toward": Vector3(-0.3, 0.16, 1.0), "palm": Vector3(-1.0, 0.0, -0.25), "left": true, "curl": [0.7, 0.86, 0.88, 0.9, 0.92], "size": HAND_SIZE * 1.08, "spread": 0.1, "color": LEATHER})
	limb([Vector3(0.24, -0.36, 0.06), left_wrist.lerp(Vector3(0.24, -0.36, 0.06), 0.22), left_wrist], [0.064, 0.056, 0.043], LEATHER, self, "Gauntlet")


# --- Working ---------------------------------------------------------------

# A hand closed on something: hand(), but placed by "at", the middle of what
# it holds, in place of "wrist". Returns where the wrist came to be.
func _grip(opts: Dictionary) -> Vector3:
	var size: float = opts.get("size", 1.0)
	var along: Vector3 = (opts["toward"] as Vector3).normalized()
	var palm: Vector3 = (opts["palm"] as Vector3).normalized()
	var across := along.cross(palm).normalized()
	palm = across.cross(along).normalized()
	var wrist: Vector3 = (opts["at"] as Vector3) - (along * 0.1 + palm * 0.03) * size
	var placed := opts.duplicate()
	placed["wrist"] = wrist
	hand(placed)
	return wrist


# A flat shape laid on a skin as it is seen from the front (`seen_from` 0) or
# from one side: `outline` is [x, height] pairs, x being how far forward (z)
# from a side. Where the shape runs off the skin it simply stops, so it can
# be drawn larger than the face and left to end at the face's own edge.
func _patch(marks: BustKit, skin_kit: BustKit, outline: Array, color: Color, seen_from: float, lift: float) -> void:
	var flat := PackedVector2Array()
	for at: Array in outline:
		flat.append(Vector2(float(at[0]), float(at[1])))
	var corners := Geometry2D.triangulate_polygon(flat)
	for t in corners.size() / 3:
		_patch_piece(marks, skin_kit, flat[corners[t * 3]], flat[corners[t * 3 + 1]], flat[corners[t * 3 + 2]], color, seen_from, lift)


func _patch_piece(marks: BustKit, skin_kit: BustKit, a: Vector2, b: Vector2, c: Vector2, color: Color, seen_from: float, lift: float) -> void:
	if maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > PATCH_FACET:
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		_patch_piece(marks, skin_kit, a, ab, ca, color, seen_from, lift)
		_patch_piece(marks, skin_kit, ab, b, bc, color, seen_from, lift)
		_patch_piece(marks, skin_kit, ca, bc, c, color, seen_from, lift)
		_patch_piece(marks, skin_kit, ab, bc, ca, color, seen_from, lift)
		return
	var points := PackedVector3Array()
	var facing := Vector3.ZERO
	for at: Vector2 in [a, b, c]:
		var from := Vector3(at.x, at.y, 1.0) if seen_from == 0.0 else Vector3(seen_from, at.y, at.x)
		var met := skin_kit.hit(from, Vector3.FORWARD if seen_from == 0.0 else Vector3(-seen_from, 0.0, 0.0))
		if met.is_empty():
			return
		points.append((met["point"] as Vector3) + (met["normal"] as Vector3) * lift)
		facing += met["normal"]
	marks.tri(points[0], points[1], points[2], color, facing)
