class_name KeeperBust
extends Node3D

# A keeper as a model: head, neck and shoulders, built in code like the cars
# and lit like them, to have their portrait taken (KeeperStudio). A keeper is
# one script in scripts/busts/<outpost_id>.gd that extends this class, sets the
# measurements and colours below and overrides _build() to call the pieces:
#
#   head_skin()   the head, from the `skull` sections and the `sculpt` pushes
#   eye(), brow(), nose(), mouth(), ear()
#   crease()      a line drawn on the face: a wrinkle, a scar
#   shell()       a cap over the skull from an edge of your own: hair, a scarf, a hood
#   neck(), neck_cord(), shoulders(), arm()
#   decal(), chest_line(), line_on()   flat shapes and lines laid on the skin, the clothes or a part of your own
#   on_face(), on_chest()   a point on the skin, for fixing anything else to it
#   add_part()    a mesh of your own (BustKit), on the head or on the body
#
# Everything is in metres. The chin is at the origin, +Y is up, +Z is where the
# keeper faces and +X is the keeper's left, the viewer's right. A side is -1.0
# for the keeper's right and 1.0 for their left. An angle round the head is in
# degrees: 0 straight ahead, 90 at the left ear, 180 behind, -90 the right ear.

const BUST_DIR := "res://scripts/busts/"
const PAINTED_SHADER := "res://shaders/look/keeper_painted.gdshader"
const SHOWN_AT := 10.0 # times life size, where the game's shadows and ink line are tuned for a car
const BACK_SQUARENESS := 2.0
const HALF_RING: Array[float] = [13.0, 27.0, 42.0, 58.0, 75.0, 92.0, 112.0, 135.0, 158.0]
const EYE_RADIUS := 0.0135
const LID_THICKNESS := 0.0022
const LID_HALF_WIDTH_DEG := 64.0
const MARK_LIFT := 0.0007
const DECAL_FACET := 0.014 # a decal's facets are no longer than this, to follow the skin under it
const INK := Color("#3a2018")

# --- How the portrait is lit and framed (read by KeeperStudio) -----------

var key_from := Vector3(-0.62, 0.5, 0.6) # toward the one light
var key_color := Color(1.0, 0.96, 0.88)
var shadow_light := Color(0.5, 0.52, 0.66) # what the shadow side is lit by: the keeper's shadow colour
var rim_light := Color(0.0, 0.0, 0.0) # a second light on the far contour; black for none
var rim_from := Vector3(0.7, 0.25, -0.65)
var ground_behind_lit := Color("#1d3438")
var ground_behind_shadow := Color("#35585a")
var ground_marks: Array[PackedVector2Array] = [] # loose lines on the ground, in metres from the frame's middle
var ground_mark_color := Color(0.87, 0.84, 0.75, 0.3)
var ground_mark_width := 0.006
var frame_middle := Vector3(0.0, 0.066, 0.0) # what the middle of the picture shows
var frame_height := 0.5 # metres of the keeper from top to bottom of the picture

# --- The sitter ----------------------------------------------------------

var turn_deg := 12.0 # the shoulders, away from square on
var head_turn_deg := 21.0 # the head, further than the shoulders
var head_nod_deg := 0.0 # chin down
var head_tilt_deg := 0.0 # toward the keeper's left shoulder
var head_pivot := Vector3(0.0, 0.03, -0.02)

var skin := Color("#a8683f")
var eye_white := Color("#cdbfae")
var lid_edge := INK

# The skull as level sections from under the chin to the crown:
# [height, where it is widest (z), front (z), back (z), half width, squareness of the front]
var skull: Array = [
	[-0.006, 0.050, 0.062, 0.040, 0.008, 2.0],
	[0.000, 0.050, 0.074, 0.034, 0.020, 2.2],
	[0.012, 0.042, 0.079, 0.018, 0.031, 2.3],
	[0.028, 0.030, 0.078, 0.000, 0.044, 2.4],
	[0.045, 0.015, 0.083, -0.028, 0.054, 2.5],
	[0.062, 0.010, 0.085, -0.060, 0.059, 2.6],
	[0.080, 0.010, 0.083, -0.086, 0.065, 2.5],
	[0.097, 0.015, 0.081, -0.099, 0.070, 2.5],
	[0.115, 0.005, 0.078, -0.105, 0.071, 2.5],
	[0.135, -0.005, 0.087, -0.106, 0.072, 2.45],
	[0.158, -0.012, 0.086, -0.103, 0.074, 2.4],
	[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
	[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
	[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
	[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
]
var skull_top := Vector3(0.0, 0.236, -0.018)
var skull_middle := Vector3(0.0, 0.14, -0.01)
# Pushes that shape the skin after the sections: each moves what is within
# `reach` of `at` by `push`, and its mirror image does the same on the other
# side. One on the middle line (x = 0) is applied once.
var sculpt: Array[Dictionary] = [
	{"at": Vector3(0.032, 0.116, 0.076), "reach": 0.019, "push": Vector3(0.0, 0.0, -0.011)}, # eye sockets
	{"at": Vector3(0.052, 0.118, 0.06), "reach": 0.016, "push": Vector3(-0.004, 0.0, -0.005)}, # the outer corner of the socket
	{"at": Vector3(0.052, 0.093, 0.058), "reach": 0.02, "push": Vector3(0.005, 0.0, 0.007)}, # cheekbones
	{"at": Vector3(0.05, 0.055, 0.05), "reach": 0.024, "push": Vector3(-0.005, 0.0, -0.003)}, # the hollow under them
	{"at": Vector3(0.068, 0.14, 0.035), "reach": 0.024, "push": Vector3(-0.004, 0.0, 0.0)}, # temples
	{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
	{"at": Vector3(0.0, 0.006, 0.076), "reach": 0.016, "push": Vector3(0.0, 0.0, 0.004)}, # chin
]

var eye_apart := 0.0315 # each eye from the middle line
var eye_height := 0.1165
var eye_depth := 0.0605 # the middle of the eyeball

# The body as level sections from below the picture to the root of the neck,
# in the same form as the skull's.
var chest: Array = [
	[-0.50, -0.02, 0.085, -0.105, 0.140, 2.6],
	[-0.32, -0.02, 0.095, -0.110, 0.146, 2.6],
	[-0.20, -0.02, 0.095, -0.112, 0.154, 2.6],
	[-0.135, -0.025, 0.080, -0.110, 0.160, 2.5],
	[-0.098, -0.03, 0.060, -0.100, 0.156, 2.4],
	[-0.072, -0.03, 0.045, -0.090, 0.118, 2.2],
	[-0.052, -0.03, 0.030, -0.080, 0.068, 2.0],
]

var head: Node3D
var material: ShaderMaterial

var _face: BustKit # the head's skin, kept for laying marks on
var _body: BustKit
var _marks: BustKit
var _body_marks: BustKit


# Override this: set the measurements and colours, then call the pieces.
func _build() -> void:
	pass


static func exists(outpost_id: String) -> bool:
	return ResourceLoader.exists(BUST_DIR + outpost_id + ".gd")


# The bust of an outpost's keeper, not yet built, or null when there is none.
static func of(outpost_id: String) -> KeeperBust:
	if not exists(outpost_id):
		return null
	return (load(BUST_DIR + outpost_id + ".gd") as GDScript).new()


func build() -> void:
	scale = Vector3.ONE * SHOWN_AT
	material = ShaderMaterial.new()
	material.shader = load(PAINTED_SHADER)
	head = Node3D.new()
	head.name = "Head"
	add_child(head)
	_marks = BustKit.new()
	_marks.dabs = 0.0
	_body_marks = BustKit.new()
	_body_marks.dabs = 0.0
	_build()
	# Set after _build(), which is where a keeper says how they are lit and held.
	rotation.y = deg_to_rad(turn_deg)
	var held := Basis.from_euler(Vector3(deg_to_rad(head_nod_deg), deg_to_rad(head_turn_deg), deg_to_rad(-head_tilt_deg)), EULER_ORDER_YXZ)
	head.transform = Transform3D(held, head_pivot - held * head_pivot)
	material.set_shader_parameter("shadow_light", shadow_light)
	material.set_shader_parameter("rim_light", rim_light)
	material.set_shader_parameter("rim_from", rim_from)
	if not _marks.is_empty():
		add_part(_marks, head, "Marks")
	if not _body_marks.is_empty():
		add_part(_body_marks, self, "BodyMarks")


# Shows what a kit has built, on the head (which turns) or on the body.
func add_part(kit: BustKit, on: Node3D = null, part_name: String = "Part") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = kit.build()
	part.material_override = material
	(on if on != null else self).add_child(part)
	return part


# --- The head -------------------------------------------------------------

# A point on the skull's surface before any feature is put on it. `swell`
# moves it out from the middle of the skull by that share, for what is worn
# over it.
func skull_at(height: float, around_deg: float, swell: float = 0.0) -> Vector3:
	var point := _sculpted(_on_sections(skull, height, around_deg))
	return skull_middle + (point - skull_middle) * (1.0 + swell)


# The colour of the skin at a point of the head. Override it to shade a face.
func skin_at(_point: Vector3) -> Color:
	return skin


func head_skin() -> void:
	_face = BustKit.new()
	_face.dabs = 0.45
	var rings: Array[PackedVector3Array] = []
	for section: Array in skull:
		var ring := PackedVector3Array()
		for around in _ring_angles():
			ring.append(skull_at(float(section[0]), around))
		rings.append(ring)
	_face.loft(rings, skin_at)
	_face.cap(rings[rings.size() - 1], skull_top, skin_at)
	_face.cap(rings[0], rings[0][0] * Vector3(0.0, 1.0, 1.0) - Vector3(0.0, 0.002, 0.012), skin_at)
	add_part(_face, head, "Skin")


# Where a line from in front of the face at (x, height) meets the skin:
# {"point", "normal"}. `lift` raises the point off the skin. `seen_from` is
# 0 for from the front, or a side for from that side, where x is then how far
# forward (z).
func on_face(x: float, height: float, lift: float = 0.0, seen_from: float = 0.0) -> Dictionary:
	return _on(_face, x, height, lift, seen_from)


func on_chest(x: float, height: float, lift: float = 0.0) -> Dictionary:
	return _on(_body, x, height, lift, 0.0)


# One eye. Options: "iris", "iris_rim", "pupil" (a Color, or false for none),
# "gaze" (a direction), "open_upper" and "open_lower" (degrees the lids stand
# off the line between the corners), "lid" (the lids' colour).
func eye(side: float, opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	kit.dabs = 0.0
	var centre := Vector3(side * eye_apart, eye_height, eye_depth)
	kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * EYE_RADIUS), centre), opts.get("white", eye_white), 0.0, 1, 2)
	var gaze: Vector3 = (opts.get("gaze", Vector3(0.0, 0.0, 1.0)) as Vector3).normalized()
	var iris: Color = opts.get("iris", Color("#3b2418"))
	_ball_cap(kit, centre, gaze, EYE_RADIUS + 0.0005, 31.0, opts.get("iris_rim", iris.darkened(0.45)))
	_ball_cap(kit, centre, gaze, EYE_RADIUS + 0.0009, 25.0, iris)
	var pupil: Variant = opts.get("pupil", Color("#140c0a"))
	if pupil is Color:
		_ball_cap(kit, centre, gaze, EYE_RADIUS + 0.0013, 12.0, pupil)
	var glint_at := (gaze + Vector3(-0.2, 0.26, 0.0)).normalized()
	_ball_cap(kit, centre, glint_at, EYE_RADIUS + 0.0017, 4.5, opts.get("glint", Color(1.0, 0.97, 0.9, 0.0)))

	var forward := Vector3(side * 0.12, 0.0, 1.0).normalized()
	var right := Vector3.UP.cross(forward).normalized()
	var up := forward.cross(right)
	var lid: Color = opts.get("lid", skin.darkened(0.12))
	var corner_in := -8.0
	var corner_out := -4.0
	var reach := EYE_RADIUS + LID_THICKNESS
	for upper: bool in [true, false]:
		var opening: float = opts.get("open_upper", 19.0) if upper else -float(opts.get("open_lower", 15.0))
		var pole := 84.0 if upper else -84.0
		var margin := PackedVector3Array()
		var rings: Array[PackedVector3Array] = []
		for back: float in [0.0, 0.3, 0.65, 1.0]:
			var ring := PackedVector3Array()
			for step in 13:
				var across := -102.0 + 204.0 * float(step) / 12.0
				var along := clampf(side * across / LID_HALF_WIDTH_DEG, -1.0, 1.0) # 1 at the outer corner
				var edge := lerpf(corner_in, corner_out, (along + 1.0) * 0.5) + opening * pow(1.0 - along * along, 0.7)
				var rise := deg_to_rad(lerpf(edge, pole, back))
				var turn := deg_to_rad(across)
				var out := forward * cos(rise) * cos(turn) + right * cos(rise) * sin(turn) + up * sin(rise)
				ring.append(centre + out * reach)
				if back == 0.0:
					margin.append(centre + out * (EYE_RADIUS + 0.0003))
			rings.append(ring)
		kit.loft(rings, lid, false)
		# The edge of the lid, turned toward the eye: the lash line.
		for step in margin.size() - 1:
			kit.quad(margin[step], margin[step + 1], rings[0][step + 1], rings[0][step], lid_edge if upper else lid.darkened(0.25), -up if upper else up)
	add_part(kit, head, "Eye")


# A brow along `line`: [distance from the middle line, height] pairs from the
# nose outward. Options: "thick" (half height at the nose end), "color".
func brow(side: float, line: Array, opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	kit.dabs = 0.6
	var path := PackedVector3Array()
	for at: Array in line:
		path.append(on_face(side * float(at[0]), float(at[1]), 0.001)["point"])
	path = BustKit.curve(path, 3)
	var thick: float = opts.get("thick", 0.0036)
	var radii: Array = []
	for i in path.size():
		var along := float(i) / float(path.size() - 1)
		radii.append(Vector2(0.0028, lerpf(thick, thick * 0.3, along * along)))
	kit.tube(path, radii, 5, opts.get("color", Color("#8c8785")))
	add_part(kit, head, "Brow")


# Options: "top" and "tip" (heights), "out" (how far the tip stands off the
# face), "wide" (half width at the wings), "hump" (of the bridge).
func nose(opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var top: float = opts.get("top", 0.130)
	var tip_height: float = opts.get("tip", 0.0765)
	var base_height: float = opts.get("base", 0.0695)
	var out: float = opts.get("out", 0.027)
	var wide: float = opts.get("wide", 0.0185)
	var root_z: float = on_face(0.0, top)["point"].z + 0.002
	var base_z: float = on_face(0.0, base_height)["point"].z
	var tip := Vector3(0.0, tip_height, base_z + out)
	var middle_height := lerpf(top, tip_height, 0.5)
	var middle_z := lerpf(root_z, tip.z, 0.5) + float(opts.get("hump", 0.002))
	var inside := Vector3(0.0, lerpf(top, base_height, 0.6), base_z - 0.006)
	var under := Vector3(0.0, base_height + 0.0025, base_z + out * 0.82)
	var foot := Vector3(0.0, base_height, base_z + 0.004)
	var nostril := skin.darkened(0.28)
	for side: float in [-1.0, 1.0]:
		var root := Vector3(0.0, top, root_z)
		var root_edge := Vector3(side * 0.0045, top, root_z)
		var root_foot := Vector3(side * 0.0095, top - 0.004, root_z - 0.004)
		var middle := Vector3(0.0, middle_height, middle_z)
		var middle_edge := Vector3(side * 0.0058, middle_height, middle_z)
		var middle_foot := Vector3(side * 0.0125, middle_height - 0.004, 0.0)
		middle_foot.z = on_face(middle_foot.x, middle_foot.y)["point"].z - 0.002
		var tip_edge := Vector3(side * 0.008, tip_height + 0.005, tip.z - 0.003)
		var wing_top := Vector3(side * wide * 0.66, tip_height + 0.0075, base_z + out * 0.52)
		var wing := Vector3(side * wide, base_height + 0.0055, base_z + 0.005)
		var wing_back := Vector3(side * wide * 0.95, base_height + 0.001, base_z - 0.004)
		var parts: Array = [
			[root, root_edge, middle_edge, middle], [middle, middle_edge, tip_edge, tip], # the bridge
			[root_edge, root_foot, middle_foot, middle_edge], [middle_edge, middle_foot, wing_top, tip_edge], # its side
			[tip, tip_edge, wing_top], [tip, wing_top, under], # the tip
			[middle_foot, wing, wing_top], [middle_foot, wing_back, wing], [wing_top, wing, under], # the wing
		]
		for corners: Array in parts:
			var centre: Vector3 = (corners[0] + corners[1] + corners[2]) / 3.0
			if corners.size() == 4:
				kit.quad(corners[0], corners[1], corners[2], corners[3], skin_at(centre), centre - inside)
			else:
				kit.tri(corners[0], corners[1], corners[2], skin_at(centre), centre - inside)
		kit.quad(under, wing, wing_back, foot, nostril, Vector3.DOWN)
	add_part(kit, head, "Nose")


# Options: "height", "wide" (half width), "droop" (how far the corners hang),
# "upper" and "lower" (how full each lip is), "color", "line" (the colour of
# the line between them).
func mouth(opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	kit.dabs = 0.5
	var height: float = opts.get("height", 0.047)
	var wide: float = opts.get("wide", 0.024)
	var droop: float = opts.get("droop", 0.003)
	var fullness := {1.0: float(opts.get("upper", 0.0024)), -1.0: float(opts.get("lower", 0.0032))}
	var lip: Color = opts.get("color", skin.darkened(0.22))
	for which: float in [1.0, -1.0]:
		var path := PackedVector3Array()
		var radii: Array = []
		for step in 11:
			var along := -1.0 + 2.0 * float(step) / 10.0
			var full := 1.0 - along * along
			var half: float = fullness[which] * full
			path.append(on_face(along * wide, height - droop * along * along + which * half, 0.0004)["point"])
			radii.append(Vector2(0.0008 + 0.0026 * sqrt(full), 0.0003 + half))
		kit.tube(path, radii, 6, lip if which > 0.0 else lip.lightened(0.08))
	var line := PackedVector3Array()
	for step in 13:
		var along := -1.1 + 2.2 * float(step) / 12.0
		line.append(on_face(along * wide, height - droop * along * along, 0.0012)["point"])
	kit.tube(line, Vector2(0.002, 0.0008), 4, opts.get("line", INK))
	add_part(kit, head, "Mouth")


# Options: "at" (its middle), "out_deg" (how far it stands off the head),
# "size" (half thickness, half height, half depth).
func ear(side: float, opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var at: Vector3 = opts.get("at", Vector3(side * 0.074, 0.104, -0.006))
	var size: Vector3 = opts.get("size", Vector3(0.0065, 0.031, 0.0175))
	var stands := Basis.from_euler(Vector3(deg_to_rad(-12.0), -side * deg_to_rad(float(opts.get("out_deg", 24.0))), 0.0), EULER_ORDER_YXZ)
	kit.blob(Transform3D(stands.scaled_local(size), at), skin_at(at), 0.06, 3, 1)
	var bowl := at + stands * Vector3(side * size.x * 0.75, -size.y * 0.12, size.z * 0.3)
	kit.blob(Transform3D(stands.scaled_local(size * Vector3(0.55, 0.5, 0.42)), bowl), skin.darkened(0.3), 0.0, 4, 1)
	# The fold of the rim, drawn as seen from the side.
	var rim: Array = []
	for step: Array in [[0.5, -0.35], [0.35, 0.55], [-0.2, 0.78], [-0.62, 0.35], [-0.6, -0.3]]:
		rim.append([at.z + size.z * float(step[0]), at.y + size.y * float(step[1])])
	_draw_on(_marks, kit, rim, 0.0016, null, side)
	add_part(kit, head, "Ear")


# A line drawn on the face through `points`: [x, height] pairs as on_face()
# takes them. `width` is in metres, or one width for each point.
func crease(points: Array, width: float = 0.0014, color: Variant = null, seen_from: float = 0.0) -> void:
	_draw_on(_marks, _face, points, width, color, seen_from)


# A line drawn on a part of your own, such as the kit shell() returns, before
# it is added.
func line_on(part: BustKit, points: Array, width: float, color: Color, seen_from: float = 0.0) -> void:
	_draw_on(_marks, part, points, width, color, seen_from)


# The same on the chest. `lift` is how far off the cloth it lies, to draw on
# something already laid there, and `tapered` thins it to nothing at its ends.
func chest_line(points: Array, width: float = 0.0016, color: Variant = null, lift: float = MARK_LIFT, tapered: bool = true) -> void:
	_draw_on(_body_marks, _body, points, width, color, 0.0, lift, tapered)


# A flat shape laid on the face or the chest: `outline` is [x, height] pairs
# in order round it.
func decal(outline: Array, color: Color, lift: float = 0.002, on_the_chest: bool = false) -> void:
	var kit := _body_marks if on_the_chest else _marks
	var skin_kit := _body if on_the_chest else _face
	var flat := PackedVector2Array()
	for at: Array in outline:
		flat.append(Vector2(float(at[0]), float(at[1])))
	var corners := Geometry2D.triangulate_polygon(flat)
	for t in corners.size() / 3:
		_lay(kit, skin_kit, flat[corners[t * 3]], flat[corners[t * 3 + 1]], flat[corners[t * 3 + 2]], color, lift)


# A cap over the skull, from an edge that runs round the head up to the
# crown. `edge` takes an angle round the head and returns the height of the
# edge there. `swell` is how far it stands off the skull, as a share of the
# skull's size. Options: "rows", "around" (facets each way), "folds" (a
# Callable taking the angle and how far up, 0 to 1, and returning more swell),
# "rim" (extra swell at the edge, for a rolled hem), "dabs" (how much each
# facet's colour wanders, 1 being the usual).
func shell(edge: Callable, swell: float, color: Variant, opts: Dictionary = {}) -> BustKit:
	var kit := BustKit.new()
	kit.dabs = opts.get("dabs", 1.0)
	var rows: int = opts.get("rows", 6)
	var around: int = opts.get("around", 24)
	var folds: Callable = opts.get("folds", Callable())
	var rim: float = opts.get("rim", 0.0)
	var top: float = skull[skull.size() - 1][0]
	var rings: Array[PackedVector3Array] = []
	var tucked := PackedVector3Array()
	for a in around:
		var angle := -180.0 + 360.0 * float(a) / float(around)
		tucked.append(skull_at(float(edge.call(angle)) + 0.003, angle, swell * 0.2))
	rings.append(tucked)
	for row in rows + 1:
		var up := float(row) / float(rows)
		var ring := PackedVector3Array()
		for a in around:
			var angle := -180.0 + 360.0 * float(a) / float(around)
			var from: float = edge.call(angle)
			var more: float = folds.call(angle, up) if folds.is_valid() else 0.0
			ring.append(skull_at(lerpf(from, top, sin(up * PI * 0.5)), angle, swell + more + rim * maxf(0.0, 1.0 - up * float(rows))))
		rings.append(ring)
	kit.loft(rings, color)
	kit.cap(rings[rings.size() - 1], skull_middle + (skull_top - skull_middle) * (1.0 + swell), color)
	return kit


# --- The body -------------------------------------------------------------

# The neck: a column from inside the head to inside the shoulders. `widths`
# are [height, half width, half depth, how far back (z)] from the top down.
func neck(widths: Array = [[0.07, 0.044, 0.05, -0.02], [0.0, 0.042, 0.046, -0.022], [-0.05, 0.046, 0.05, -0.03], [-0.1, 0.056, 0.058, -0.036]]) -> void:
	var kit := BustKit.new()
	var path := PackedVector3Array()
	var radii: Array = []
	for at: Array in widths:
		path.append(Vector3(0.0, float(at[0]), float(at[3])))
		radii.append(Vector2(float(at[1]), float(at[2])))
	kit.tube(path, radii, 10, skin, Vector3.BACK, false)
	add_part(kit, self, "Neck")


# One of the cords of the neck, from behind an ear to the notch between the
# collarbones. It follows the head as it turns.
func neck_cord(side: float, thick: float = 0.0065) -> void:
	var kit := BustKit.new()
	var turned := Basis.from_euler(Vector3(deg_to_rad(head_nod_deg), deg_to_rad(head_turn_deg), deg_to_rad(-head_tilt_deg)), EULER_ORDER_YXZ)
	var behind_ear := head_pivot + turned * (Vector3(side * 0.04, 0.056, -0.028) - head_pivot)
	var notch := Vector3(side * 0.013, -0.088, 0.022)
	var path := BustKit.curve(PackedVector3Array([behind_ear, behind_ear.lerp(notch, 0.5) + Vector3(side * 0.008, 0.0, 0.012), notch]), 3)
	kit.tube(path, Vector2(thick, thick), 5, skin, Vector3.BACK)
	add_part(kit, self, "NeckCord")


# The body from the `chest` sections. `color` is a Color or a Callable that
# takes a point and returns one.
func shoulders(color: Variant) -> void:
	_body = BustKit.new()
	var rings: Array[PackedVector3Array] = []
	for section: Array in chest:
		var ring := PackedVector3Array()
		for around in _ring_angles():
			ring.append(_on_sections(chest, float(section[0]), around))
		rings.append(ring)
	_body.loft(rings, color)
	var last: Array = chest[chest.size() - 1]
	_body.cap(rings[rings.size() - 1], Vector3(0.0, float(last[0]) + 0.006, float(last[1])), color)
	add_part(_body, self, "Body")


# A bare arm hanging from the shoulder.
func arm(side: float, opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var shoulder: Vector3 = opts.get("at", Vector3(side * 0.148, -0.168, -0.03))
	kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.042, 0.06, 0.05)), shoulder), skin, 0.04, 7, 1)
	kit.tube(PackedVector3Array([shoulder + Vector3(side * 0.004, -0.02, 0.0), shoulder + Vector3(side * 0.022, -0.36, 0.01)]), Vector2(0.038, 0.044), 8, skin, Vector3.BACK)
	add_part(kit, self, "Arm")


# --- Working ---------------------------------------------------------------

# A height that changes round the head: `keys` are [angle, height] pairs in
# rising order of angle from -180 to 180, eased between.
static func round_the_head(keys: Array, around_deg: float) -> float:
	for i in keys.size() - 1:
		if around_deg <= float(keys[i + 1][0]):
			var share := smoothstep(float(keys[i][0]), float(keys[i + 1][0]), around_deg)
			return lerpf(keys[i][1], keys[i + 1][1], share)
	return keys[keys.size() - 1][1]


func _ring_angles() -> Array[float]:
	var angles: Array[float] = [0.0]
	angles.append_array(HALF_RING)
	angles.append(180.0)
	for i in range(HALF_RING.size() - 1, -1, -1):
		angles.append(-HALF_RING[i])
	return angles


func _on_sections(sections: Array, height: float, around_deg: float) -> Vector3:
	var last := sections.size() - 1
	var upper := 1
	while upper < last and height > float(sections[upper][0]):
		upper += 1
	var below: Array = sections[upper - 1]
	var above: Array = sections[upper]
	var share := clampf(inverse_lerp(float(below[0]), float(above[0]), height), 0.0, 1.0)
	var widest := lerpf(below[1], above[1], share)
	var front := lerpf(below[2], above[2], share)
	var back := lerpf(below[3], above[3], share)
	var half_width := lerpf(below[4], above[4], share)
	var turn := deg_to_rad(around_deg)
	var ahead := cos(turn)
	var aside := sin(turn)
	var power := 2.0 / (lerpf(below[5], above[5], share) if ahead > 0.0 else BACK_SQUARENESS)
	return Vector3(
		half_width * signf(aside) * pow(absf(aside), power),
		clampf(height, float(sections[0][0]), float(sections[last][0])),
		widest + (front - widest if ahead > 0.0 else widest - back) * signf(ahead) * pow(absf(ahead), power))


func _sculpted(point: Vector3) -> Vector3:
	var moved := point
	for push: Dictionary in sculpt:
		var at: Vector3 = push["at"]
		var by: Vector3 = push["push"]
		var reach: float = push["reach"]
		moved += by * exp(-point.distance_squared_to(at) / (reach * reach))
		if at.x != 0.0:
			var mirror := Vector3(-1.0, 1.0, 1.0)
			moved += by * mirror * exp(-point.distance_squared_to(at * mirror) / (reach * reach))
	return moved


func _on(kit: BustKit, x: float, height: float, lift: float, seen_from: float) -> Dictionary:
	var from := Vector3(x, height, 1.0) if seen_from == 0.0 else Vector3(seen_from, height, x)
	var toward := Vector3.FORWARD if seen_from == 0.0 else Vector3(-seen_from, 0.0, 0.0)
	var met := kit.hit(from, toward)
	if met.is_empty():
		push_warning("KeeperBust: nothing at (%.3f, %.3f) to stand on." % [x, height])
		return {"point": Vector3(x, height, 0.0) if seen_from == 0.0 else Vector3(0.0, height, x), "normal": -toward}
	met["point"] += met["normal"] * lift
	return met


# One triangle of a decal, cut into pieces small enough to follow the skin.
func _lay(kit: BustKit, skin_kit: BustKit, a: Vector2, b: Vector2, c: Vector2, color: Color, lift: float) -> void:
	if maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > DECAL_FACET:
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		_lay(kit, skin_kit, a, ab, ca, color, lift)
		_lay(kit, skin_kit, ab, b, bc, color, lift)
		_lay(kit, skin_kit, ca, bc, c, color, lift)
		_lay(kit, skin_kit, ab, bc, ca, color, lift)
		return
	var on_a := _on(skin_kit, a.x, a.y, lift, 0.0)
	var on_b := _on(skin_kit, b.x, b.y, lift, 0.0)
	var on_c := _on(skin_kit, c.x, c.y, lift, 0.0)
	kit.tri(on_a["point"], on_b["point"], on_c["point"], color, on_a["normal"] + on_b["normal"] + on_c["normal"])


func _draw_on(kit: BustKit, skin_kit: BustKit, points: Array, width: float, color: Variant, seen_from: float, lift: float = MARK_LIFT, tapered: bool = true) -> void:
	var rough := PackedVector3Array()
	for at: Array in points:
		rough.append(Vector3(float(at[0]), float(at[1]), 0.0))
	var path := PackedVector3Array()
	var normals := PackedVector3Array()
	var widths: Array = []
	var smooth := BustKit.curve(rough, 4)
	for i in smooth.size():
		var met := _on(skin_kit, smooth[i].x, smooth[i].y, lift, seen_from)
		path.append(met["point"])
		normals.append(met["normal"])
		# The line thins toward both ends, like a stroke of a brush.
		var along := float(i) / float(smooth.size() - 1)
		widths.append(width * (0.35 + 0.65 * sin(along * PI)) if tapered else width)
	kit.strip(path, normals, widths, color if color is Color else skin.darkened(0.38))


func _ball_cap(kit: BustKit, centre: Vector3, axis: Vector3, radius: float, half_angle_deg: float, color: Color) -> void:
	var across := axis.cross(Vector3.UP).normalized()
	var rise := across.cross(axis).normalized()
	var rings: Array[PackedVector3Array] = []
	for share: float in [0.5, 1.0]:
		var angle := deg_to_rad(half_angle_deg * share)
		var ring := PackedVector3Array()
		for step in 12:
			var turn := TAU * float(step) / 12.0
			ring.append(centre + (axis * cos(angle) + (across * cos(turn) + rise * sin(turn)) * sin(angle)) * radius)
		rings.append(ring)
	kit.cap(rings[0], centre + axis * radius, color)
	kit.loft([rings[1], rings[0]] as Array[PackedVector3Array], color)
