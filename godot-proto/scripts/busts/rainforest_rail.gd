extends KeeperBust

# Sema of the shed: the cast's only profile. She faces down the cut, to the
# viewer's right, chin up, with her eyes cut sideways to the viewer and a
# smirk that shows the chipped tooth. A green signal lantern held up ahead of
# her lights the profile; the danger lamp behind puts a red rim down the back
# of her head and shoulder. A dozen short braids wired back off her face, and
# the red flag knotted at her neck.

const HAIR := Color("#1c1618")
const HAIR_LINE := Color("#51434a")
const WIRE := Color("#b9743a")
const FLAG := Color(0.88, 0.12, 0.08, 0.62) # it glows a little: the strongest colour in the picture, whatever lamp is on it
const SINGLET := Color("#3a3232")
const DUST := Color("#22140f")
const IRON := Color("#2b2424")
const LAMP_GLASS := Color(0.35, 1.0, 0.55, 0.3)
const LIP := Color("#6c382d")

const HAIRLINE: Array = [
	[-180.0, 0.058], [-128.0, 0.075], [-112.0, 0.13], [-90.0, 0.14], [-70.0, 0.146], [-52.0, 0.162], [-30.0, 0.171], [0.0, 0.173],
	[30.0, 0.171], [52.0, 0.162], [70.0, 0.146], [90.0, 0.14], [112.0, 0.13], [128.0, 0.075], [180.0, 0.058],
]

var _stage: Node3D # turned back to face the viewer: +X is the picture's right, +Z toward the viewer


func _build() -> void:
	skin = Color("#93593a")
	line = DUST
	shadow_light = Color(0.34, 0.2, 0.2)
	key_from = Vector3(0.97, 0.18, 0.11)
	key_color = Color(0.77, 1.16, 0.82)
	second_from = Vector3(-0.8, 0.3, -0.5)
	second_color = Color(1.0, 0.16, 0.1)
	second_reach = 0.56
	ground_behind_lit = Color("#5c3425")
	ground_behind_shadow = Color("#3f261e")
	frame_middle = Vector3(0.035, 0.066, 0.0)
	frame_height = 0.56
	turn_deg = 62.0
	head_turn_deg = 14.0
	head_nod_deg = -9.0
	# A lean face with a strong chin and a mouth that leads.
	skull = [
		[-0.008, 0.052, 0.066, 0.040, 0.006, 2.0],
		[0.000, 0.050, 0.083, 0.034, 0.021, 2.3],
		[0.012, 0.044, 0.088, 0.018, 0.031, 2.4],
		[0.028, 0.032, 0.083, 0.000, 0.041, 2.4],
		[0.045, 0.016, 0.087, -0.028, 0.050, 2.4],
		[0.062, 0.010, 0.087, -0.060, 0.056, 2.4],
		[0.080, 0.010, 0.084, -0.086, 0.062, 2.4],
		[0.097, 0.015, 0.081, -0.099, 0.068, 2.4],
		[0.115, 0.005, 0.079, -0.105, 0.070, 2.4],
		[0.135, -0.005, 0.088, -0.106, 0.071, 2.4],
		[0.158, -0.012, 0.085, -0.103, 0.073, 2.3],
		[0.182, -0.015, 0.073, -0.092, 0.071, 2.2],
		[0.205, -0.018, 0.053, -0.072, 0.061, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.032, 0.117, 0.077), "reach": 0.019, "push": Vector3(0.0, 0.0, -0.011)}, # eye sockets
		{"at": Vector3(0.053, 0.095, 0.058), "reach": 0.02, "push": Vector3(0.006, 0.0, 0.008)}, # cheekbones
		{"at": Vector3(0.05, 0.06, 0.05), "reach": 0.024, "push": Vector3(-0.006, 0.0, -0.005)}, # the hollow under them
		{"at": Vector3(0.0, 0.05, 0.087), "reach": 0.024, "push": Vector3(0.0, 0.0, 0.006)}, # the muzzle
		{"at": Vector3(0.0, 0.007, 0.082), "reach": 0.017, "push": Vector3(0.0, 0.0, 0.006)}, # chin
		{"at": Vector3(0.046, 0.032, 0.006), "reach": 0.02, "push": Vector3(0.003, -0.003, 0.0)}, # the corner of the jaw
	]
	chest = [
		[-0.50, -0.02, 0.085, -0.105, 0.150, 2.6],
		[-0.32, -0.02, 0.095, -0.110, 0.158, 2.6],
		[-0.20, -0.02, 0.095, -0.112, 0.168, 2.6],
		[-0.135, -0.025, 0.080, -0.110, 0.174, 2.5],
		[-0.098, -0.03, 0.060, -0.100, 0.162, 2.4],
		[-0.072, -0.03, 0.045, -0.090, 0.118, 2.2],
		[-0.052, -0.03, 0.030, -0.080, 0.068, 2.0],
	]
	eye_radius = 0.0168
	_stage = Node3D.new()
	_stage.name = "Stage"
	_stage.rotation.y = -deg_to_rad(turn_deg)
	add_child(_stage)

	head_skin()
	# Cut sideways to the viewer, who is off her right shoulder.
	var cut := Vector3(-0.74, 0.02, 0.67)
	for side: float in [-1.0, 1.0]:
		eye(side, {"gaze": cut, "iris": Color("#4b2a16"), "open_upper": 22.0, "open_lower": 13.0, "corner_in": -5.0, "corner_out": 3.0})
		brow(side, [[0.009, 0.139], [0.022, 0.1455], [0.038, 0.148], [0.053, 0.145], [0.064, 0.1375]], {"thick": 0.0042, "color": HAIR})
		ear(side, {"at": Vector3(side * 0.073, 0.104, -0.006)})
	nose({"top": 0.132, "tip": 0.074, "base": 0.069, "out": 0.035, "wide": 0.021, "hump": 0.002, "bridge": 0.008})
	mouth({"height": 0.05, "wide": 0.026, "droop": -0.0045, "open": 0.0085, "upper": 0.0034, "lower": 0.0044, "color": LIP,
		"teeth": 0.0058, "tooth_lines": 3, "chipped": -2})
	_dust()
	_hair()

	neck()
	neck_cord(-1.0)
	shoulders(SINGLET)
	arm(-1.0, {"at": Vector3(-0.162, -0.165, -0.03), "thick": 1.1})
	_singlet()
	_flag()
	_lantern()


# Coal dust in every crease.
func _dust() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.021, 0.074], [side * 0.032, 0.063], [side * 0.036, 0.05], [side * 0.033, 0.04]], 0.0028) # nose to mouth, deep on a smirk
		crease([[side * 0.018, 0.108], [side * 0.031, 0.1045], [side * 0.045, 0.108]], 0.0022) # under the eye
		crease([[side * 0.016, 0.1325], [side * 0.032, 0.1365], [side * 0.05, 0.1305]], 0.002) # the fold of the lid
		crease([[side * 0.051, 0.12], [side * 0.062, 0.125]], 0.002) # the corner of the eye
		crease([[side * 0.051, 0.115], [side * 0.063, 0.113]], 0.002)
		crease([[0.045, 0.09], [0.03, 0.072], [0.024, 0.05]], 0.0026, null, side) # under the cheekbone, seen from the side
		crease([[0.03, 0.022], [0.012, 0.027], [-0.004, 0.038]], 0.0022, null, side) # the line of the jaw
	crease([[-0.012, 0.0285], [0.0, 0.0265], [0.012, 0.0285]], 0.0022) # under the lip


# Rows plaited tight to the scalp, and the dozen short braids they end in,
# wired so they stand out behind her.
func _hair() -> void:
	var scalp := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.024, HAIR, {"around": 96, "rows": 12, "hem": HAIR})
	for side: float in [-1.0, 1.0]:
		line_on(scalp, [[0.062, 0.166], [0.02, 0.183], [-0.03, 0.186], [-0.075, 0.172]], 0.0022, HAIR_LINE, side)
		line_on(scalp, [[0.05, 0.19], [0.0, 0.207], [-0.045, 0.207], [-0.08, 0.193]], 0.0022, HAIR_LINE, side)
		line_on(scalp, [[0.03, 0.146], [0.0, 0.158], [-0.04, 0.163], [-0.085, 0.152]], 0.0022, HAIR_LINE, side)
		line_on(scalp, [[-0.048, 0.131], [-0.068, 0.134], [-0.09, 0.128]], 0.0022, HAIR_LINE, side)
	add_part(scalp, head, "Scalp")
	# [angle round the head, height, how far it climbs, length]
	var braids: Array = [
		[-178.0, 0.205, 0.5, 0.07], [-150.0, 0.185, 0.34, 0.075], [150.0, 0.185, 0.34, 0.07],
		[-172.0, 0.168, 0.16, 0.085], [-140.0, 0.152, 0.08, 0.075], [140.0, 0.152, 0.08, 0.07],
		[-176.0, 0.128, -0.06, 0.085], [-146.0, 0.115, -0.14, 0.075], [146.0, 0.115, -0.14, 0.07],
		[-168.0, 0.092, -0.3, 0.075], [-136.0, 0.085, -0.4, 0.06], [165.0, 0.085, -0.36, 0.065],
	]
	var kit := BustKit.new()
	var tips := BustKit.new()
	for braid: Array in braids:
		var root := skull_at(braid[1], braid[0], 0.0)
		var turn := deg_to_rad(float(braid[0]))
		var out := Vector3(sin(turn) * 0.75, float(braid[2]), cos(turn) * 0.75 - 0.5).normalized()
		var long: float = braid[3]
		var path := BustKit.curve(PackedVector3Array([root, root + out * long * 0.5 + Vector3(0.0, 0.004, 0.0), root + out * long]), 8)
		kit.rope(path, 0.008, HAIR, 0.019, 0.18, Vector3.RIGHT)
		tips.tube(PackedVector3Array([root + out * (long - 0.004), root + out * (long + 0.007)]), Vector2(0.0055, 0.0055), 6, WIRE, Vector3.RIGHT)
	add_part(kit, head, "Braids", 0.9)
	add_part(tips, head, "BraidWire", 0.6)


# The top of the boiler suit is tied round her waist: a singlet is what shows.
func _singlet() -> void:
	decal([[-0.06, -0.058], [0.0, -0.056], [0.06, -0.058], [0.052, -0.1], [0.03, -0.128], [0.0, -0.136], [-0.03, -0.128], [-0.052, -0.1]], skin, 0.002, true, 0.0024)
	chest_line([[-0.044, -0.076], [-0.02, -0.084], [-0.005, -0.081]], 0.0026, null, 0.0028) # collarbones
	chest_line([[0.044, -0.076], [0.02, -0.084], [0.005, -0.081]], 0.0026, null, 0.0028)


# The red signal flag, knotted at her throat with its ends hanging.
func _flag() -> void:
	var band := collar({"color": FLAG, "low": -0.074, "high": -0.014, "front": -0.03, "gap_deg": 4.0, "wide": Vector2(0.051, 0.053), "flare": 0.001, "thick": 0.011, "middle": -0.027})
	add_part(band, self, "Flag")
	var kit := BustKit.new()
	var knot := Vector3(0.004, -0.062, 0.04)
	kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.017, 0.014, 0.014)), knot), FLAG, 3)
	var ends: Array = [
		[knot, knot + Vector3(-0.016, -0.03, 0.016), knot + Vector3(-0.034, -0.07, 0.03), knot + Vector3(-0.04, -0.115, 0.04)],
		[knot, knot + Vector3(0.012, -0.03, 0.02), knot + Vector3(0.016, -0.066, 0.038), knot + Vector3(0.008, -0.1, 0.05)],
	]
	for end: Array in ends:
		var path := BustKit.curve(PackedVector3Array(end), 5)
		var radii: Array = []
		for i in path.size():
			radii.append(Vector2(lerpf(0.009, 0.03, float(i) / float(path.size() - 1)), 0.0042))
		kit.tube(path, radii, 12, FLAG, Vector3.BACK)
	add_part(kit, self, "FlagKnot")


# A point of the body, where the stage has it.
func _staged(on_body: Vector3) -> Vector3:
	return on_body.rotated(Vector3.UP, deg_to_rad(turn_deg))


# The green lantern, hung from the fingers of her left hand ahead of her face.
func _lantern() -> void:
	var wrist := Vector3(0.196, 0.092, -0.01)
	var held := hand({"wrist": wrist, "toward": Vector3(0.1, 1.0, 0.0), "palm": Vector3(-0.15, 0.1, 1.0), "left": true, "curl": [0.7, 0.86, 0.88, 0.9, 0.92], "spread": 0.1, "on": _stage})
	_no_shadow()
	var elbow := Vector3(0.1, -0.17, -0.1)
	limb([_staged(Vector3(0.15, -0.15, -0.03)), elbow], [0.044, 0.04], skin, _stage, "UpperArm")
	_no_shadow()
	limb([elbow, wrist + Vector3(0.0, 0.006, 0.0)], [0.04, 0.03], skin, _stage, "Forearm")
	_no_shadow()
	# The stopwatch on its bootlace, below the lantern where it can be seen.
	var watch := BustKit.new()
	var along := (wrist - elbow).normalized()
	var worn := elbow.lerp(wrist, 0.56)
	var across := along.cross(Vector3.BACK).normalized()
	var toward_viewer := across.cross(along).normalized()
	var lace := PackedVector3Array()
	for step in 16:
		var turn := TAU * float(step) / 16.0
		lace.append(worn + (across * cos(turn) + toward_viewer * sin(turn)) * 0.037)
	watch.hoop(lace, 0.0024, 6, IRON, along)
	watch.blob(Transform3D(Basis(along, toward_viewer.cross(along), toward_viewer).scaled_local(Vector3(0.014, 0.014, 0.005)), worn + toward_viewer * 0.039), Color("#e4decb"), 2)
	_shown(watch, "Stopwatch", 0.7)

	var lamp := BustKit.new()
	lamp.crease_deg = 50.0
	var grip := held * Vector3(0.0, 0.102, 0.03)
	var top := grip + Vector3(0.0, -0.052, 0.0)
	# The bail, over the hook of her fingers.
	var bail := PackedVector3Array()
	for step in 13:
		var turn := PI * float(step) / 12.0
		bail.append(top + Vector3(cos(turn) * 0.03, sin(turn) * 0.052, 0.0))
	lamp.tube(bail, Vector2(0.0022, 0.0022), 6, IRON, Vector3.BACK, false)
	# From the top down: the vent, the cap, the glass in its cage, the font.
	lamp.tube(PackedVector3Array([top + Vector3(0.0, 0.006, 0.0), top + Vector3(0.0, -0.012, 0.0)]), Vector2(0.012, 0.012), 12, IRON, Vector3.BACK)
	lamp.tube(PackedVector3Array([top + Vector3(0.0, -0.01, 0.0), top + Vector3(0.0, -0.034, 0.0)]), [Vector2(0.016, 0.016), Vector2(0.038, 0.038)], 16, IRON, Vector3.BACK)
	lamp.tube(PackedVector3Array([top + Vector3(0.0, -0.102, 0.0), top + Vector3(0.0, -0.128, 0.0)]), [Vector2(0.038, 0.038), Vector2(0.034, 0.034)], 16, IRON, Vector3.BACK)
	for bar in 6:
		var turn := TAU * (float(bar) + 0.25) / 6.0
		var out := Vector3(cos(turn), 0.0, sin(turn)) * 0.034
		lamp.tube(PackedVector3Array([top + out + Vector3(0.0, -0.032, 0.0), top + out + Vector3(0.0, -0.104, 0.0)]), Vector2(0.002, 0.002), 5, IRON, Vector3.BACK, false)
	_shown(lamp, "Lantern", 0.9)
	var glass := BustKit.new()
	glass.tube(PackedVector3Array([top + Vector3(0.0, -0.033, 0.0), top + Vector3(0.0, -0.068, 0.0), top + Vector3(0.0, -0.103, 0.0)]), [Vector2(0.027, 0.027), Vector2(0.031, 0.031), Vector2(0.027, 0.027)], 16, LAMP_GLASS, Vector3.BACK, false)
	_shown(glass, "LanternGlass", 0.0)


func _shown(kit: BustKit, part_name: String, ink_weight: float) -> void:
	add_part(kit, _stage, part_name, ink_weight)
	_no_shadow()


# What she holds up is between the light and her face: it throws no shadow.
func _no_shadow() -> void:
	(_stage.get_child(_stage.get_child_count() - 1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
