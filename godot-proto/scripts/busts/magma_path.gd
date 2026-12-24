extends KeeperBust

# Kessel, Warden of the Main: very tall and spare, pale as someone who has not
# seen a sun, her white plait wound round her head and rimed with frost. Three
# quarters, turned a little away. One lens of her wire spectacles is fogged
# to a flat white disc; through the other she looks straight out, level and
# incurious. The sump lights her cyan from below on the left, the desk lamp
# puts a little warmth on her right cheek, and the clear lens holds one
# stroke of orange: the only hot colour in the picture.

const HAIR := Color("#e6edf3")
const RIME := Color("#cfe4f1")
const COAT := Color("#8a929e")
const STITCH := Color("#59626f")
const WIRE := Color("#434d59")
const FOG := Color("#edf4f6")
const BRASS := Color("#c79a3c")
const DIAL := Color("#eceee6")
const PLAIT_SWELL := 0.1

const HAIRLINE: Array = [
	[-180.0, 0.05], [-128.0, 0.07], [-112.0, 0.128], [-90.0, 0.142], [-70.0, 0.168], [-36.0, 0.186], [0.0, 0.19],
	[36.0, 0.186], [70.0, 0.168], [90.0, 0.142], [112.0, 0.128], [128.0, 0.07], [180.0, 0.05],
]


func _build() -> void:
	skin = Color("#d9d1cc")
	shadow_light = Color(0.4, 0.44, 0.56)
	key_from = Vector3(-0.56, -0.38, 0.74)
	key_color = Color(0.74, 0.95, 1.0)
	# The desk lamp, on her right cheek.
	second_from = Vector3(0.84, 0.0, 0.54)
	second_color = Color(0.8, 0.44, 0.16)
	second_reach = 0.92
	ground_behind_lit = Color("#34444f")
	ground_behind_shadow = Color("#26323c")
	frame_middle = Vector3(0.0, 0.034, 0.0)
	frame_height = 0.54
	view_rise_deg = -3.0
	turn_deg = -8.0
	head_turn_deg = -12.0
	head_nod_deg = -2.0
	# A long-boned face: narrow in the jaw, high in the cheek, long in the nose.
	skull = [
		[-0.008, 0.052, 0.064, 0.040, 0.005, 2.0],
		[0.000, 0.050, 0.076, 0.034, 0.017, 2.3],
		[0.012, 0.044, 0.081, 0.018, 0.025, 2.4],
		[0.028, 0.032, 0.080, 0.000, 0.034, 2.4],
		[0.045, 0.016, 0.083, -0.028, 0.043, 2.4],
		[0.062, 0.010, 0.084, -0.060, 0.051, 2.4],
		[0.080, 0.010, 0.083, -0.086, 0.058, 2.4],
		[0.100, 0.015, 0.081, -0.099, 0.065, 2.4],
		[0.122, 0.005, 0.079, -0.105, 0.069, 2.4],
		[0.143, -0.005, 0.088, -0.106, 0.071, 2.4],
		[0.165, -0.012, 0.087, -0.103, 0.072, 2.3],
		[0.190, -0.015, 0.079, -0.092, 0.071, 2.2],
		[0.212, -0.018, 0.058, -0.072, 0.061, 2.1],
		[0.229, -0.018, 0.028, -0.048, 0.043, 2.0],
		[0.239, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	skull_top = Vector3(0.0, 0.243, -0.018)
	sculpt = [
		{"at": Vector3(0.032, 0.125, 0.077), "reach": 0.02, "push": Vector3(0.0, 0.0, -0.011)}, # eye sockets
		{"at": Vector3(0.05, 0.101, 0.06), "reach": 0.019, "push": Vector3(0.006, 0.0, 0.009)}, # cheekbones
		{"at": Vector3(0.046, 0.062, 0.05), "reach": 0.026, "push": Vector3(-0.008, 0.0, -0.008)}, # the hollow under them
		{"at": Vector3(0.066, 0.152, 0.035), "reach": 0.024, "push": Vector3(-0.004, 0.0, 0.0)}, # temples
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.024, "push": Vector3(0.0, 0.0, 0.003)}, # the muzzle
		{"at": Vector3(0.0, 0.008, 0.078), "reach": 0.016, "push": Vector3(0.0, 0.0, 0.006)}, # chin
	]
	eye_apart = 0.032
	eye_height = 0.125
	eye_radius = 0.0165
	eye_depth = 0.059
	# Narrow shoulders, a long way below the chin.
	chest = [
		[-0.508, -0.02, 0.078, -0.1, 0.122, 2.6],
		[-0.328, -0.02, 0.086, -0.104, 0.128, 2.6],
		[-0.208, -0.02, 0.086, -0.106, 0.134, 2.6],
		[-0.143, -0.025, 0.074, -0.104, 0.138, 2.5],
		[-0.106, -0.03, 0.056, -0.096, 0.13, 2.4],
		[-0.080, -0.03, 0.042, -0.086, 0.098, 2.2],
		[-0.060, -0.03, 0.03, -0.078, 0.06, 2.0],
	]

	head_skin()
	var at_the_viewer := Vector3(sin(deg_to_rad(20.0)), 0.02, cos(deg_to_rad(20.0)))
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#8ea4b2"), "iris_rim": Color("#3c4954"), "gaze": at_the_viewer, "open_upper": 17.0, "open_lower": 11.0, "corner_in": -3.0, "corner_out": -3.0})
		brow(side, [[0.009, 0.1445], [0.022, 0.148], [0.038, 0.149], [0.052, 0.1465], [0.062, 0.141]], {"thick": 0.0038, "color": Color("#b3c2cf")})
		ear(side, {"at": Vector3(side * 0.0715, 0.108, -0.008), "size": Vector3(0.007, 0.034, 0.02), "out_deg": 20.0})
	nose({"top": 0.141, "tip": 0.07, "base": 0.065, "out": 0.035, "wide": 0.0165, "hump": 0.0035, "bridge": 0.007})
	mouth({"height": 0.045, "wide": 0.0225, "droop": 0.0022, "upper": 0.0014, "lower": 0.0022, "color": Color("#b39591")})
	_lines()
	glasses({"shape": "round", "size": Vector2(0.021, 0.02), "stand": 0.009, "rim": WIRE, "wire": 0.0013,
		"lens": {-1.0: FOG},
		"marks": [{"side": 1.0, "outline": [[0.16, 0.72], [0.42, 0.6], [-0.06, -0.4], [-0.24, -0.28]], "color": Color(1.0, 0.5, 0.1, 0.45)}]})

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.02, HAIR, {"around": 96, "rows": 12, "hem": INK})
	_comb(hair)
	add_part(hair, head, "Hair")
	_plait()

	neck([[0.07, 0.042, 0.047, -0.02], [0.0, 0.041, 0.044, -0.022], [-0.055, 0.044, 0.047, -0.03], [-0.11, 0.052, 0.054, -0.036]])
	neck_cord(-1.0, 0.0055)
	neck_cord(1.0, 0.0055)
	shoulders(COAT)
	arm(-1.0, {"at": Vector3(-0.128, -0.174, -0.03), "color": COAT, "thick": 0.92})
	arm(1.0, {"at": Vector3(0.128, -0.174, -0.03), "color": COAT, "thick": 0.92})
	_coat()
	_gauge()


# Few lines, and all of them straight.
func _lines() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.02, 0.072], [side * 0.027, 0.058], [side * 0.027, 0.043]], 0.0024) # nose to mouth
		crease([[side * 0.017, 0.112], [side * 0.03, 0.108], [side * 0.045, 0.112]], 0.0022) # under the eye
		crease([[side * 0.046, 0.096], [side * 0.044, 0.074], [side * 0.036, 0.05]], 0.0026) # the hollow of the cheek
		crease([[side * 0.016, 0.138], [side * 0.031, 0.1425], [side * 0.048, 0.136]], 0.002) # the fold of the lid
		crease([[side * 0.0045, 0.146], [side * 0.004, 0.157]], 0.002) # between the brows
		crease([[side * 0.05, 0.1255], [side * 0.061, 0.129]], 0.0018) # at the corner of the eye
	crease([[-0.032, 0.166], [0.0, 0.169], [0.032, 0.166]], 0.002) # across the forehead
	crease([[-0.011, 0.031], [0.0, 0.0295], [0.011, 0.031]], 0.0022) # under the lip


# Her hair, drawn straight back off her forehead.
func _comb(hair: BustKit) -> void:
	var strand := HAIR.darkened(0.3)
	for side: float in [-1.0, 1.0]:
		line_on(hair, [[side * 0.014, 0.194], [side * 0.018, 0.212]], 0.0016, strand)
		line_on(hair, [[side * 0.04, 0.19], [side * 0.046, 0.206]], 0.0016, strand)
		line_on(hair, [[0.0, 0.172], [-0.03, 0.168], [-0.06, 0.156]], 0.0016, strand, side)
		line_on(hair, [[-0.02, 0.146], [-0.05, 0.138], [-0.075, 0.12]], 0.0016, strand, side)


func _plait_height(around: float) -> float:
	return 0.198 + 0.014 * cos(deg_to_rad(around))


# The one long plait, wound round her head like a crown and pinned, with frost
# on the end of it.
func _plait() -> void:
	var kit := BustKit.new()
	var round_it := PackedVector3Array()
	for step in 97:
		var around := -205.0 + 410.0 * float(step) / 96.0
		var wrapped := wrapf(around, -180.0, 180.0)
		# The last of it overlaps the first, a little lower.
		var lower := 0.012 * smoothstep(150.0, 205.0, around)
		round_it.append(skull_at(_plait_height(wrapped) - lower, wrapped, PLAIT_SWELL))
	kit.rope(round_it, 0.0105, HAIR, 0.021, 0.16, Vector3.UP, 0.45)
	add_part(kit, head, "Plait")
	# The rimed end, tucked under behind her left ear.
	var end := BustKit.new()
	var from := round_it[round_it.size() - 1]
	end.rope(BustKit.curve(PackedVector3Array([from, from + Vector3(0.006, -0.014, 0.004), from + Vector3(0.008, -0.03, 0.01)]), 8), 0.008, RIME, 0.016, 0.25, Vector3.BACK)
	add_part(end, head, "PlaitEnd", 0.8)
	# Rime: points of frost along the top of the plait.
	var frost := BustKit.new()
	for around: float in [-150.0, -118.0, -84.0, -57.0, -31.0, -8.0, 17.0, 44.0, 70.0, 101.0, 133.0, 162.0]:
		var at := skull_at(_plait_height(around) + 0.009 + 0.003 * sin(around), around, PLAIT_SWELL + 0.05)
		frost.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0034, 0.0022, 0.0034)), at), Color(1.0, 1.0, 1.0, 0.7), 1)
	add_part(frost, head, "Rime", 0.0)


# The coat cut from pipe lagging: quilted in squares, closed to the throat.
func _coat() -> void:
	var stand := collar({"color": COAT, "low": -0.105, "high": -0.03, "front": -0.046, "gap_deg": 7.0, "wide": Vector2(0.056, 0.056), "flare": 0.004, "thick": 0.006})
	add_part(stand, self, "Collar")
	chest_line([[0.0, -0.1], [0.002, -0.3]], 0.0026, INK, MARK_LIFT, false) # where it closes
	# The quilting: two sets of lines crossing.
	for lean: float in [-1.0, 1.0]:
		for row in 9:
			var start := -0.2 + 0.05 * float(row)
			var points: Array = []
			for step in 7:
				var x := -0.105 + 0.035 * float(step)
				var y := -0.215 + lean * (x - start * lean) * 1.0
				if y < -0.096 - 0.26 * absf(x) and y > -0.31:
					points.append([x, y])
			if points.size() >= 2:
				chest_line(points, 0.0016, STITCH, MARK_LIFT, false)
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.088, -0.118], [side * 0.104, -0.15], [side * 0.11, -0.2]], 0.0024, INK) # its pull from the shoulder


# The brass pressure gauge she wears on a cord and reads when she is thinking.
func _gauge() -> void:
	var middle := Vector2(-0.012, -0.178)
	var seat := on_chest(middle.x, middle.y, 0.0)
	var at: Vector3 = seat["point"]
	var out: Vector3 = (seat["normal"] as Vector3).normalized()
	var across := Vector3.UP.cross(out).normalized()
	var up := out.cross(across)
	var kit := BustKit.new()
	kit.crease_deg = 50.0
	var rings: Array[PackedVector3Array] = []
	for step: Array in [[0.0, 0.025], [0.009, 0.025], [0.009, 0.021]]:
		var ring := PackedVector3Array()
		for s in 24:
			var turn := TAU * float(s) / 24.0
			ring.append(at + out * float(step[0]) + (across * cos(turn) + up * sin(turn)) * float(step[1]))
		rings.append(ring)
	kit.loft(rings, BRASS)
	kit.tube(PackedVector3Array([at + up * 0.024 + out * 0.004, at + up * 0.033 + out * 0.004]), Vector2(0.004, 0.004), 8, BRASS) # the stem the cord goes through
	add_part(kit, self, "Gauge", 0.8)
	var dial := BustKit.new()
	dial.plate(rings[2], DIAL, out)
	var face := at + out * 0.0098
	for tick in 7:
		var turn := deg_to_rad(210.0 - 40.0 * float(tick))
		var way := across * cos(turn) + up * sin(turn)
		dial.plate(PackedVector3Array([face + way * 0.0145 + way.cross(out) * 0.0008, face + way * 0.019 + way.cross(out) * 0.0008, face + way * 0.019 - way.cross(out) * 0.0008, face + way * 0.0145 - way.cross(out) * 0.0008]), WIRE, out)
	# The needle, low: the pressure falls a little every year.
	var needle := (across * cos(deg_to_rad(165.0)) + up * sin(deg_to_rad(165.0)))
	dial.plate(PackedVector3Array([face + out * 0.0004 + needle * 0.0165, face + out * 0.0004 + needle.cross(out) * 0.0018, face + out * 0.0004 - needle * 0.004, face + out * 0.0004 - needle.cross(out) * 0.0018]), Color("#b0452c").darkened(0.45), out)
	add_part(dial, self, "Dial", 0.0)
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.036, -0.1], [side * 0.02, -0.125], [middle.x + side * 0.002, middle.y + 0.034]], 0.0022, WIRE.darkened(0.3), 0.002, false)
