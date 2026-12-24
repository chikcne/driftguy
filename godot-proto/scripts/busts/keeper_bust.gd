class_name KeeperBust
extends Node3D

# A keeper as a model: head, neck and shoulders, built in code like the cars,
# to have their portrait taken (KeeperStudio). The look is a drawn one in the
# round: smooth forms in two flat tones, an ink line round every part, and the
# lines of the face drawn on it. A keeper is one script in
# scripts/busts/<outpost_id>.gd that extends this class, sets the measurements
# and colours below and overrides _build() to call the pieces:
#
#   head_skin()   the head, from the `skull` sections and the `sculpt` pushes
#   eye(), brow(), nose(), mouth(), ear()
#   crease()      a line drawn on the face: a wrinkle, a scar
#   shell()       a cap over the skull from an edge of your own: hair, a scarf, a hood
#   neck(), neck_cord(), shoulders(), arm()
#   decal(), chest_line(), neck_line(), line_on()   flat shapes and lines laid on the skin, the clothes or a part of your own
#   on_face(), on_chest()   a point on the skin, for fixing anything else to it
#   add_part()    a mesh of your own (BustKit), on the head or on the body
#
# Everything is in metres. The chin is at the origin, +Y is up, +Z is where the
# keeper faces and +X is the keeper's left, the viewer's right. A side is -1.0
# for the keeper's right and 1.0 for their left. An angle round the head is in
# degrees: 0 straight ahead, 90 at the left ear, 180 behind, -90 the right ear.

const BUST_DIR := "res://scripts/busts/"
const PAINTED_SHADER := "res://shaders/look/keeper_painted.gdshader"
const INK_SHADER := "res://shaders/look/keeper_ink.gdshader"
const SHOWN_AT := 10.0 # times life size, where the game's shadow maps are tuned for a car
const BACK_SQUARENESS := 2.0
const HEAD_ROWS := 48
const HEAD_AROUND := 56
const BODY_ROWS := 26
const BODY_AROUND := 48
const LID_HALF_WIDTH_DEG := 64.0
const MARK_LIFT := 0.0007
const DECAL_FACET := 0.012 # a decal's facets are no longer than this, to follow the skin under it
const INK := Color("#3b1f14")

# --- How the portrait is lit and framed (read by KeeperStudio) -----------

var key_from := Vector3(-0.4, 0.62, 0.68) # toward the one light
var key_color := Color(1.0, 1.0, 1.0)
var shadow_light := Color(0.6, 0.5, 0.6) # what the shadow tone is lit by
var ground_behind_lit := Color("#35585a")
var ground_behind_shadow := Color("#3e6163")
var frame_middle := Vector3(0.0, 0.066, 0.0) # what the middle of the picture shows
var frame_height := 0.5 # metres of the keeper from top to bottom of the picture

# --- The sitter ----------------------------------------------------------

var turn_deg := 12.0 # the shoulders, away from square on
var head_turn_deg := 21.0 # the head, further than the shoulders
var head_nod_deg := 0.0 # chin down
var head_tilt_deg := 0.0 # toward the keeper's left shoulder
var head_pivot := Vector3(0.0, 0.03, -0.02)

var skin := Color("#a8673f")
var line := INK # the lines drawn on the skin
var eye_white := Color("#e9dccb")
var eye_radius := 0.0155
var lid_thick := 0.003 # the lid's edge, which is the dark line over the eye

# The skull as level sections from under the chin to the crown:
# [height, where it is widest (z), front (z), back (z), half width, squareness of the front]
var skull: Array = [
	[-0.008, 0.052, 0.064, 0.040, 0.006, 2.0],
	[0.000, 0.050, 0.075, 0.034, 0.020, 2.2],
	[0.012, 0.042, 0.079, 0.018, 0.031, 2.3],
	[0.028, 0.030, 0.078, 0.000, 0.044, 2.4],
	[0.045, 0.015, 0.083, -0.028, 0.054, 2.4],
	[0.062, 0.010, 0.085, -0.060, 0.059, 2.4],
	[0.080, 0.010, 0.083, -0.086, 0.065, 2.4],
	[0.097, 0.015, 0.081, -0.099, 0.070, 2.4],
	[0.115, 0.005, 0.078, -0.105, 0.071, 2.4],
	[0.135, -0.005, 0.087, -0.106, 0.072, 2.4],
	[0.158, -0.012, 0.086, -0.103, 0.074, 2.3],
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
	{"at": Vector3(0.052, 0.093, 0.058), "reach": 0.02, "push": Vector3(0.005, 0.0, 0.007)}, # cheekbones
	{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
]

var eye_apart := 0.0315 # each eye from the middle line
var eye_height := 0.1165
var eye_depth := 0.0595 # the middle of the eyeball

# The body as level sections from below the picture to the root of the neck,
# in the same form as the skull's.
var chest: Array = [
	[-0.50, -0.02, 0.085, -0.105, 0.140, 2.6],
	[-0.32, -0.02, 0.095, -0.110, 0.146, 2.6],
	[-0.20, -0.02, 0.095, -0.112, 0.154, 2.6],
	[-0.135, -0.025, 0.080, -0.110, 0.160, 2.5],
	[-0.098, -0.03, 0.060, -0.100, 0.150, 2.4],
	[-0.072, -0.03, 0.045, -0.090, 0.112, 2.2],
	[-0.052, -0.03, 0.030, -0.080, 0.068, 2.0],
]

var head: Node3D
var material: ShaderMaterial # with the ink line round each part
var unlined: ShaderMaterial # the same without it, for what is laid flat on a part

var _face: BustKit # the head's skin, kept for laying marks on
var _body: BustKit
var _neck: BustKit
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
	unlined = ShaderMaterial.new()
	unlined.shader = load(PAINTED_SHADER)
	var ink := ShaderMaterial.new()
	ink.shader = load(INK_SHADER)
	ink.set_shader_parameter("ink", INK)
	material = unlined.duplicate()
	material.next_pass = ink
	head = Node3D.new()
	head.name = "Head"
	add_child(head)
	_marks = BustKit.new()
	_body_marks = BustKit.new()
	_build()
	# Set after _build(), which is where a keeper says how they are lit and held.
	rotation.y = deg_to_rad(turn_deg)
	var held := _head_held()
	head.transform = Transform3D(held, head_pivot - held * head_pivot)
	for painted: ShaderMaterial in [material, unlined]:
		painted.set_shader_parameter("shadow_light", shadow_light)
	if not _marks.is_empty():
		add_part(_marks, head, "Marks", 0.0)
	if not _body_marks.is_empty():
		add_part(_body_marks, self, "BodyMarks", 0.0)


# Shows what a kit has built, on the head (which turns) or on the body.
# `ink_weight` is how heavy the ink line round it is: 1 the usual, 0 none.
func add_part(kit: BustKit, on: Node3D = null, part_name: String = "Part", ink_weight: float = 1.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = kit.build()
	part.material_override = material if ink_weight > 0.0 else unlined
	if ink_weight > 0.0:
		part.set_instance_shader_parameter("weight", ink_weight)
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
	var rings: Array[PackedVector3Array] = []
	var foot: float = skull[0][0]
	var crown: float = skull[skull.size() - 1][0]
	for row in HEAD_ROWS + 1:
		var ring := PackedVector3Array()
		for step in HEAD_AROUND:
			ring.append(skull_at(lerpf(foot, crown, float(row) / float(HEAD_ROWS)), -180.0 + 360.0 * float(step) / float(HEAD_AROUND)))
		rings.append(ring)
	_face.loft(rings, skin_at)
	_face.cap(rings[rings.size() - 1], skull_top, skin_at)
	_face.cap(rings[0], Vector3(0.0, foot - 0.002, float(skull[0][1])), skin_at)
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
# off the line between the corners), "corner_in" and "corner_out" (degrees the
# corners stand above level), "lid" (the lids' colour).
func eye(side: float, opts: Dictionary = {}) -> void:
	var ball := BustKit.new()
	var centre := Vector3(side * eye_apart, eye_height, eye_depth)
	ball.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * eye_radius), centre), opts.get("white", eye_white), 3)
	var gaze: Vector3 = (opts.get("gaze", Vector3(0.0, 0.0, 1.0)) as Vector3).normalized()
	var iris: Color = opts.get("iris", Color("#4a2a18"))
	_ball_cap(ball, centre, gaze, eye_radius + 0.0004, 35.0, opts.get("iris_rim", INK))
	_ball_cap(ball, centre, gaze, eye_radius + 0.0007, 30.0, iris)
	var pupil: Variant = opts.get("pupil", Color("#160c0a"))
	if pupil is Color:
		_ball_cap(ball, centre, gaze, eye_radius + 0.001, 15.0, pupil)
	var glint_at := (gaze + Vector3(-0.28, 0.3, 0.0)).normalized()
	_ball_cap(ball, centre, glint_at, eye_radius + 0.0013, 6.0, opts.get("glint", Color(1.0, 0.98, 0.94, 0.0)))
	add_part(ball, head, "Eyeball", 0.0)

	var lids := BustKit.new()
	var forward := Vector3(side * 0.12, 0.0, 1.0).normalized()
	var right := Vector3.UP.cross(forward).normalized()
	var up := forward.cross(right)
	var lid: Color = opts.get("lid", skin)
	var corner_in: float = opts.get("corner_in", -6.0)
	var corner_out: float = opts.get("corner_out", -3.0)
	var reach := eye_radius + lid_thick
	for upper: bool in [true, false]:
		var opening: float = opts.get("open_upper", 20.0) if upper else -float(opts.get("open_lower", 15.0))
		var pole := 84.0 if upper else -84.0
		var margin := PackedVector3Array()
		var rings: Array[PackedVector3Array] = []
		for back: float in [0.0, 0.12, 0.3, 0.55, 0.8, 1.0]:
			var ring := PackedVector3Array()
			for step in 27:
				var across := -104.0 + 208.0 * float(step) / 26.0
				var along := clampf(side * across / LID_HALF_WIDTH_DEG, -1.0, 1.0) # 1 at the outer corner
				var edge := lerpf(corner_in, corner_out, (along + 1.0) * 0.5) + opening * pow(1.0 - along * along, 0.7)
				var rise := deg_to_rad(lerpf(edge, pole, back))
				var turn := deg_to_rad(across)
				var out := forward * cos(rise) * cos(turn) + right * cos(rise) * sin(turn) + up * sin(rise)
				ring.append(centre + out * reach)
				if back == 0.0:
					margin.append(centre + out * (eye_radius + 0.0002))
			rings.append(ring)
		lids.loft(rings, lid, false)
		# The edge of the lid, turned toward the eye: over the eye it is the
		# heavy line a pen would draw there.
		var edge_color: Color = INK if upper else skin.darkened(0.35)
		for step in margin.size() - 1:
			lids.quad(margin[step], margin[step + 1], rings[0][step + 1], rings[0][step], edge_color, -up if upper else up)
	add_part(lids, head, "Lids", 0.0)


# A brow along `path`: [distance from the middle line, height] pairs from the
# nose outward. Options: "thick" (half height at its thickest), "color".
func brow(side: float, path: Array, opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var spine := PackedVector3Array()
	for at: Array in path:
		spine.append(on_face(side * float(at[0]), float(at[1]), 0.0012)["point"])
	spine = BustKit.curve(spine, 5)
	var thick: float = opts.get("thick", 0.0045)
	var radii: Array = []
	for i in spine.size():
		var along := float(i) / float(spine.size() - 1)
		# Thickest a third of the way out, a point at the temple.
		var swell := lerpf(0.7, 1.0, smoothstep(0.0, 0.3, along)) * lerpf(1.0, 0.18, smoothstep(0.45, 1.0, along))
		radii.append(Vector2(0.0032, thick * swell))
	kit.tube(spine, radii, 10, opts.get("color", Color("#b7b4b6")))
	add_part(kit, head, "Brow", 0.75)


# Options: "top", "tip" and "base" (heights), "out" (how far the tip stands
# off the face), "wide" (half width at the wings), "hump" (of the bridge),
# "bridge" (its half width).
func nose(opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var top: float = opts.get("top", 0.130)
	var tip: float = opts.get("tip", 0.073)
	var base: float = opts.get("base", 0.068)
	var out: float = opts.get("out", 0.028)
	var wide: float = opts.get("wide", 0.018)
	var bridge: float = opts.get("bridge", 0.0075)
	var hump: float = opts.get("hump", 0.002)
	# Sections down the nose and round under its tip:
	# (height, half width, how far it stands off the face)
	var stations := BustKit.curve(PackedVector3Array([
		Vector3(top, bridge * 0.8, 0.0015),
		Vector3(lerpf(top, tip, 0.2), bridge * 0.9, out * 0.24),
		Vector3(lerpf(top, tip, 0.45), bridge, out * 0.45 + hump),
		Vector3(lerpf(top, tip, 0.68), bridge * 1.15, out * 0.66 + hump * 0.5),
		Vector3(lerpf(top, tip, 0.86), lerpf(bridge, wide, 0.55), out * 0.86),
		Vector3(tip + 0.0035, wide * 0.97, out),
		Vector3(tip, wide, out * 0.98),
		Vector3(lerpf(tip, base, 0.55), wide * 0.95, out * 0.72),
		Vector3(base, wide * 0.78, out * 0.36),
		Vector3(base - 0.0012, wide * 0.5, 0.002),
	]), 4)
	var rings: Array[PackedVector3Array] = []
	for i in stations.size():
		var station := stations[i]
		# A round ridge at the top; at the tip a narrow ball between flared wings.
		var pinch := lerpf(1.0, 1.7, smoothstep(0.3, 0.75, float(i) / float(stations.size() - 1)))
		var ring := PackedVector3Array()
		for step in 21:
			var turn := deg_to_rad(-90.0 + 180.0 * float(step) / 20.0)
			var x := station.y * sin(turn)
			var foot: float = on_face(x, station.x)["point"].z - 0.0025
			ring.append(Vector3(x, station.x, foot + station.z * pow(maxf(cos(turn), 0.0), pinch)))
		rings.append(ring)
	kit.loft(rings, skin, false)
	var base_z: float = on_face(0.0, base)["point"].z
	for side: float in [-1.0, 1.0]:
		kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0034, 0.002, 0.0044)), Vector3(side * wide * 0.42, base + 0.0012, base_z + out * 0.36)), INK, 2)
		# The curl of the wing.
		_draw_on(_marks, kit, [[side * wide * 0.4, tip + 0.0115], [side * wide * 0.68, tip + 0.0075], [side * wide * 0.9, tip + 0.001], [side * wide * 0.78, base + 0.0012]], 0.0024, line, 0.0)
	add_part(kit, head, "Nose")


# Options: "height", "wide" (half width), "droop" (how far the corners hang),
# "upper" and "lower" (how full each lip is), "color", "line" (the colour of
# the line between them).
func mouth(opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var height: float = opts.get("height", 0.047)
	var wide: float = opts.get("wide", 0.024)
	var droop: float = opts.get("droop", 0.003)
	var fullness := {1.0: float(opts.get("upper", 0.0024)), -1.0: float(opts.get("lower", 0.0032))}
	var lip: Color = opts.get("color", skin.darkened(0.2))
	for which: float in [1.0, -1.0]:
		var path := PackedVector3Array()
		var radii: Array = []
		for step in 17:
			var along := -1.0 + 2.0 * float(step) / 16.0
			var full := 1.0 - along * along
			var half: float = fullness[which] * full
			path.append(on_face(along * wide, height - droop * along * along + which * half, 0.0004)["point"])
			radii.append(Vector2(0.0008 + 0.0026 * sqrt(full), 0.0003 + half))
		kit.tube(path, radii, 8, lip)
	add_part(kit, head, "Lips", 0.0)
	var between: Array = []
	for step in 9:
		var along := -1.12 + 2.24 * float(step) / 8.0
		between.append([along * wide, height - droop * along * along])
	_draw_on(_marks, _face, between, float(opts.get("line_width", 0.0026)), opts.get("line", INK), 0.0, 0.0036)


# Options: "at" (its middle), "out_deg" (how far it stands off the head),
# "size" (half thickness, half height, half depth).
func ear(side: float, opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var at: Vector3 = opts.get("at", Vector3(side * 0.074, 0.104, -0.006))
	var size: Vector3 = opts.get("size", Vector3(0.007, 0.032, 0.019))
	var stands := Basis.from_euler(Vector3(deg_to_rad(-12.0), -side * deg_to_rad(float(opts.get("out_deg", 26.0))), 0.0), EULER_ORDER_YXZ)
	kit.blob(Transform3D(stands.scaled_local(size), at), skin, 3)
	# The lobe hangs a little forward of the rest.
	kit.blob(Transform3D(stands.scaled_local(size * Vector3(0.9, 0.34, 0.5)), at + stands * Vector3(0.0, -size.y * 0.72, size.z * 0.22)), skin, 2)
	# The folds inside it, drawn as seen from the side.
	var folds: Array = [
		[[0.55, -0.3], [0.5, 0.45], [0.05, 0.78], [-0.5, 0.5], [-0.62, -0.1], [-0.3, -0.5]], # the rim
		[[0.2, 0.35], [-0.15, 0.3], [-0.25, -0.05], [0.0, -0.3]], # the inner ridge
		[[0.45, -0.05], [0.15, -0.12]], # the notch in front
	]
	for fold: Array in folds:
		var path: Array = []
		for step: Array in fold:
			path.append([at.z + size.z * float(step[0]), at.y + size.y * float(step[1])])
		_draw_on(_marks, kit, path, 0.0022, line, side)
	add_part(kit, head, "Ear")


# A line drawn on the face through `points`: [x, height] pairs as on_face()
# takes them. `width` is in metres at its widest: it thins toward both ends.
func crease(points: Array, width: float = 0.002, color: Variant = null, seen_from: float = 0.0) -> void:
	_draw_on(_marks, _face, points, width, color, seen_from)


# A line drawn on a part of your own, such as the kit shell() returns, before
# it is added to the head.
func line_on(part: BustKit, points: Array, width: float, color: Color, seen_from: float = 0.0) -> void:
	_draw_on(_marks, part, points, width, color, seen_from)


# The same on the chest. `lift` is how far off the cloth it lies, to draw on
# something already laid there, and `tapered` thins it toward its ends.
func chest_line(points: Array, width: float = 0.002, color: Variant = null, lift: float = MARK_LIFT, tapered: bool = true) -> void:
	_draw_on(_body_marks, _body, points, width, color, 0.0, lift, tapered)


# And on the neck, seen from the front.
func neck_line(points: Array, width: float = 0.002, color: Variant = null) -> void:
	_draw_on(_body_marks, _neck, points, width, color, 0.0)


# A flat shape laid on the face or the chest: `outline` is [x, height] pairs
# in order round it. `edge` is the width of an ink line round it, 0 for none.
func decal(outline: Array, color: Color, lift: float = 0.002, on_the_chest: bool = false, edge: float = 0.0) -> void:
	var kit := _body_marks if on_the_chest else _marks
	var skin_kit := _body if on_the_chest else _face
	var flat := PackedVector2Array()
	for at: Array in outline:
		flat.append(Vector2(float(at[0]), float(at[1])))
	var corners := Geometry2D.triangulate_polygon(flat)
	for t in corners.size() / 3:
		_lay(kit, skin_kit, flat[corners[t * 3]], flat[corners[t * 3 + 1]], flat[corners[t * 3 + 2]], color, lift)
	if edge > 0.0:
		for i in outline.size():
			_draw_on(kit, skin_kit, [outline[i], outline[(i + 1) % outline.size()]], edge, INK, 0.0, lift + 0.0008, false, 6)


# A cap over the skull, from an edge that runs round the head up to the
# crown. `edge` takes an angle round the head and returns the height of the
# edge there. `swell` is how far it stands off the skull, as a share of the
# skull's size. Options: "rows", "around" (facets each way), "folds" (a
# Callable taking the angle and how far up, 0 to 1, and returning more swell),
# "rim" (extra swell at the edge, for a rolled hem), "hem" (the colour of the
# edge's underside, which shows as a line along it), "hem_drop" (how far below
# the edge it meets the skin).
func shell(edge: Callable, swell: float, color: Variant, opts: Dictionary = {}) -> BustKit:
	var kit := BustKit.new()
	var rows: int = opts.get("rows", 14)
	var around: int = opts.get("around", 56)
	var folds: Callable = opts.get("folds", Callable())
	var rim: float = opts.get("rim", 0.0)
	var top: float = skull[skull.size() - 1][0]
	var rings: Array[PackedVector3Array] = []
	var tucked := PackedVector3Array()
	for a in around:
		var angle := -180.0 + 360.0 * float(a) / float(around)
		tucked.append(skull_at(float(edge.call(angle)) - float(opts.get("hem_drop", 0.0018)), angle, swell * 0.1))
	for row in rows + 1:
		var up := float(row) / float(rows)
		var ring := PackedVector3Array()
		for a in around:
			var angle := -180.0 + 360.0 * float(a) / float(around)
			var from: float = edge.call(angle)
			var more: float = folds.call(angle, up) if folds.is_valid() else 0.0
			ring.append(skull_at(lerpf(from, top, sin(up * PI * 0.5)), angle, swell + more + rim * maxf(0.0, 1.0 - up * float(rows) * 0.5)))
		rings.append(ring)
	kit.loft([tucked, rings[0]] as Array[PackedVector3Array], opts.get("hem", color))
	kit.loft(rings, color)
	kit.cap(rings[rings.size() - 1], skull_middle + (skull_top - skull_middle) * (1.0 + swell), color)
	return kit


# --- The body -------------------------------------------------------------

# The neck: a column from inside the head to inside the shoulders. `widths`
# are [height, half width, half depth, how far back (z)] from the top down.
func neck(widths: Array = [[0.07, 0.046, 0.05, -0.02], [0.0, 0.045, 0.047, -0.022], [-0.05, 0.049, 0.05, -0.03], [-0.1, 0.058, 0.058, -0.036]]) -> void:
	_neck = BustKit.new()
	var spine := PackedVector3Array()
	var rough: Array = []
	for at: Array in widths:
		spine.append(Vector3(0.0, float(at[0]), float(at[3])))
		rough.append(Vector3(float(at[1]), float(at[2]), 0.0))
	var path := BustKit.curve(spine, 4)
	var widened := BustKit.curve(PackedVector3Array(rough), 4)
	var radii: Array = []
	for radius in widened:
		radii.append(Vector2(radius.x, radius.y))
	_neck.tube(path, radii, 28, skin, Vector3.BACK, false)
	add_part(_neck, self, "Neck")


# One of the cords of the neck, from behind an ear to the notch between the
# collarbones. It follows the head as it turns.
func neck_cord(side: float, thick: float = 0.0065) -> void:
	var kit := BustKit.new()
	var turned := _head_held()
	var behind_ear := head_pivot + turned * (Vector3(side * 0.04, 0.056, -0.028) - head_pivot)
	var notch := Vector3(side * 0.013, -0.088, 0.022)
	var path := BustKit.curve(PackedVector3Array([behind_ear, behind_ear.lerp(notch, 0.5) + Vector3(side * 0.008, 0.0, 0.012), notch]), 6)
	kit.tube(path, Vector2(thick, thick), 10, skin, Vector3.BACK)
	add_part(kit, self, "NeckCord", 0.8)


# The body from the `chest` sections. `color` is a Color or a Callable that
# takes a point and returns one.
func shoulders(color: Variant) -> void:
	_body = BustKit.new()
	var rings: Array[PackedVector3Array] = []
	var foot: float = chest[0][0]
	var root: float = chest[chest.size() - 1][0]
	for row in BODY_ROWS + 1:
		var ring := PackedVector3Array()
		# More rows toward the shoulders, where the body turns over.
		var up := 1.0 - pow(1.0 - float(row) / float(BODY_ROWS), 2.0)
		for step in BODY_AROUND:
			ring.append(_on_sections(chest, lerpf(foot, root, up), -180.0 + 360.0 * float(step) / float(BODY_AROUND)))
		rings.append(ring)
	_body.loft(rings, color)
	_body.cap(rings[rings.size() - 1], Vector3(0.0, root + 0.006, float(chest[chest.size() - 1][1])), color)
	add_part(_body, self, "Body")


# A bare arm hanging from the shoulder.
func arm(side: float, opts: Dictionary = {}) -> void:
	var kit := BustKit.new()
	var shoulder: Vector3 = opts.get("at", Vector3(side * 0.148, -0.168, -0.03))
	kit.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.042, 0.06, 0.05)), shoulder), skin, 3)
	kit.tube(PackedVector3Array([shoulder + Vector3(side * 0.004, -0.02, 0.0), shoulder + Vector3(side * 0.022, -0.36, 0.01)]), Vector2(0.038, 0.044), 20, skin, Vector3.BACK)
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


func _head_held() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(head_nod_deg), deg_to_rad(head_turn_deg), deg_to_rad(-head_tilt_deg)), EULER_ORDER_YXZ)


func _on_sections(sections: Array, height: float, around_deg: float) -> Vector3:
	var last := sections.size() - 1
	var upper := 1
	while upper < last and height > float(sections[upper][0]):
		upper += 1
	var widest := _between(sections, upper, 1, height)
	var front := _between(sections, upper, 2, height)
	var back := _between(sections, upper, 3, height)
	var half_width := maxf(_between(sections, upper, 4, height), 0.001)
	var turn := deg_to_rad(around_deg)
	var ahead := cos(turn)
	var aside := sin(turn)
	var power := 2.0 / (_between(sections, upper, 5, height) if ahead > 0.0 else BACK_SQUARENESS)
	return Vector3(
		half_width * signf(aside) * pow(absf(aside), power),
		clampf(height, float(sections[0][0]), float(sections[last][0])),
		widest + (front - widest if ahead > 0.0 else widest - back) * signf(ahead) * pow(absf(ahead), power))


# One measurement of the sections at a height between two of them, on a smooth
# curve through them all, so the skin has no crease at a section.
func _between(sections: Array, upper: int, column: int, height: float) -> float:
	var below: Array = sections[upper - 1]
	var above: Array = sections[upper]
	var span := float(above[0]) - float(below[0])
	var share := clampf((height - float(below[0])) / span, 0.0, 1.0)
	var from: float = below[column]
	var to: float = above[column]
	var slope_from := (to - from) / span
	var slope_to := slope_from
	if upper >= 2:
		var before: Array = sections[upper - 2]
		slope_from = (to - float(before[column])) / (float(above[0]) - float(before[0]))
	if upper + 1 < sections.size():
		var after: Array = sections[upper + 1]
		slope_to = (float(after[column]) - from) / (float(after[0]) - float(below[0]))
	var s2 := share * share
	var s3 := s2 * share
	return (2.0 * s3 - 3.0 * s2 + 1.0) * from + (s3 - 2.0 * s2 + share) * span * slope_from + (-2.0 * s3 + 3.0 * s2) * to + (s3 - s2) * span * slope_to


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


func _draw_on(kit: BustKit, skin_kit: BustKit, points: Array, width: float, color: Variant, seen_from: float, lift: float = MARK_LIFT, tapered: bool = true, steps: int = 5) -> void:
	var rough := PackedVector3Array()
	for at: Array in points:
		rough.append(Vector3(float(at[0]), float(at[1]), 0.0))
	var path := PackedVector3Array()
	var normals := PackedVector3Array()
	var widths: Array = []
	var smoothed := BustKit.curve(rough, steps)
	for i in smoothed.size():
		var met := _on(skin_kit, smoothed[i].x, smoothed[i].y, lift, seen_from)
		path.append(met["point"])
		normals.append(met["normal"])
		# The line thins toward both ends, like a stroke of a pen.
		var along := float(i) / float(smoothed.size() - 1)
		widths.append(width * (0.25 + 0.75 * pow(sin(along * PI), 0.6)) if tapered else width)
	kit.strip(path, normals, widths, color if color is Color else line)


func _ball_cap(kit: BustKit, centre: Vector3, axis: Vector3, radius: float, half_angle_deg: float, color: Color) -> void:
	var across := axis.cross(Vector3.UP).normalized()
	var rise := across.cross(axis).normalized()
	var rings: Array[PackedVector3Array] = []
	for share: float in [1.0, 0.67, 0.34]:
		var angle := deg_to_rad(half_angle_deg * share)
		var ring := PackedVector3Array()
		for step in 24:
			var turn := TAU * float(step) / 24.0
			ring.append(centre + (axis * cos(angle) + (across * cos(turn) + rise * sin(turn)) * sin(angle)) * radius)
		rings.append(ring)
	kit.loft(rings, color)
	kit.cap(rings[2], centre + axis * radius, color)
