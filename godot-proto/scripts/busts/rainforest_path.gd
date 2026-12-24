extends KeeperBust

# Efraim Rook of the Tally Gate: very tall, gaunt and stooped, a long leathery
# face with white stubble and heavy lids inside the hood of an oilskin cape
# the colour of wet bark. Three-quarter view facing the viewer's left, head
# cocked, eyes raised past the viewer into the canopy: listening. The lamp is
# white-warm on his near cheek and wet shoulder; the far side is cool green.

const CAPE := Color("#59463a")
const CAPE_INSIDE := Color("#2a201b")
const WHITE_HAIR := Color("#e2ded3")
const TAPE := Color("#e2cf82")
const BRASS := Color(0.86, 0.66, 0.26, 0.8)
const BEAD := Color(0.86, 0.92, 0.88, 0.72)
const HOOD_MIDDLE := -0.006 # how far back the hood's middle is
const HOOD_WALL := 0.006
const HOOD_AROUND := 40

# The hood by height: its half width, how far forward and how far back it
# reaches, and half the angle of the opening the face looks out of.
const HOOD_WIDE: Array = [[-0.08, 0.126], [-0.04, 0.112], [0.0, 0.101], [0.05, 0.097], [0.1, 0.099], [0.15, 0.1], [0.19, 0.096], [0.225, 0.084], [0.252, 0.062], [0.27, 0.03]]
const HOOD_FRONT: Array = [[-0.08, 0.086], [-0.04, 0.082], [0.0, 0.088], [0.05, 0.098], [0.1, 0.104], [0.15, 0.112], [0.19, 0.12], [0.225, 0.104], [0.252, 0.07], [0.27, 0.02]]
const HOOD_BACK: Array = [[-0.08, -0.128], [-0.04, -0.116], [0.0, -0.114], [0.05, -0.122], [0.1, -0.13], [0.15, -0.134], [0.19, -0.13], [0.225, -0.116], [0.252, -0.09], [0.27, -0.05]]
const HOOD_OPEN: Array = [[-0.08, 10.0], [-0.04, 22.0], [0.0, 40.0], [0.05, 51.0], [0.1, 53.0], [0.15, 51.0], [0.178, 40.0], [0.196, 20.0], [0.206, 1.0], [0.27, 1.0]]


func _build() -> void:
	skin = Color("#80492a")
	shadow_light = Color(0.3, 0.45, 0.36)
	key_from = Vector3(0.5, 0.3, 0.8)
	key_color = Color(1.0, 0.95, 0.83)
	second_from = Vector3(-0.9, 0.25, -0.05)
	second_color = Color(0.1, 0.3, 0.17)
	second_reach = 0.3
	ground_behind_lit = Color("#234231")
	ground_behind_shadow = Color("#1a3325")
	frame_middle = Vector3(-0.012, 0.066, 0.0)
	frame_height = 0.47
	turn_deg = -14.0
	head_turn_deg = -22.0
	head_tilt_deg = 7.0
	head_nod_deg = -4.0
	jaw_drop = 0.004
	lid_thick = 0.004
	# A long face: high eyes over a long nose, hollow cheeks and a narrow jaw.
	skull = [
		[-0.008, 0.052, 0.066, 0.040, 0.006, 2.0],
		[0.000, 0.050, 0.078, 0.034, 0.019, 2.4],
		[0.012, 0.044, 0.083, 0.018, 0.027, 2.5],
		[0.030, 0.032, 0.081, 0.000, 0.036, 2.4],
		[0.048, 0.016, 0.084, -0.028, 0.044, 2.4],
		[0.066, 0.010, 0.085, -0.060, 0.051, 2.4],
		[0.085, 0.010, 0.083, -0.086, 0.058, 2.4],
		[0.106, 0.015, 0.081, -0.099, 0.065, 2.4],
		[0.128, 0.005, 0.079, -0.105, 0.069, 2.4],
		[0.150, -0.005, 0.090, -0.106, 0.070, 2.4],
		[0.170, -0.012, 0.088, -0.103, 0.072, 2.3],
		[0.192, -0.015, 0.078, -0.092, 0.070, 2.2],
		[0.213, -0.018, 0.056, -0.072, 0.060, 2.1],
		[0.230, -0.018, 0.028, -0.048, 0.043, 2.0],
		[0.240, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	skull_top = Vector3(0.0, 0.244, -0.018)
	skull_middle = Vector3(0.0, 0.145, -0.01)
	sculpt = [
		{"at": Vector3(0.033, 0.13, 0.078), "reach": 0.021, "push": Vector3(0.0, 0.0, -0.013)}, # eye sockets
		{"at": Vector3(0.03, 0.153, 0.086), "reach": 0.018, "push": Vector3(0.0, 0.0, 0.004)}, # the brow over them
		{"at": Vector3(0.051, 0.105, 0.06), "reach": 0.02, "push": Vector3(0.007, 0.0, 0.009)}, # cheekbones
		{"at": Vector3(0.046, 0.064, 0.05), "reach": 0.028, "push": Vector3(-0.011, 0.0, -0.008)}, # the hollow under them
		{"at": Vector3(0.066, 0.155, 0.035), "reach": 0.024, "push": Vector3(-0.005, 0.0, 0.0)}, # temples
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.008, 0.08), "reach": 0.018, "push": Vector3(0.0, 0.0, 0.005)}, # chin
	]
	eye_apart = 0.0325
	eye_height = 0.13
	eye_radius = 0.0168
	eye_depth = 0.059
	# Sloping shoulders under the cape, set back: he carries his head forward.
	chest = [
		[-0.50, -0.04, 0.085, -0.13, 0.2, 2.5],
		[-0.32, -0.04, 0.09, -0.13, 0.182, 2.5],
		[-0.20, -0.04, 0.086, -0.13, 0.166, 2.5],
		[-0.135, -0.045, 0.072, -0.128, 0.16, 2.4],
		[-0.098, -0.05, 0.056, -0.122, 0.146, 2.3],
		[-0.072, -0.05, 0.04, -0.112, 0.118, 2.2],
		[-0.052, -0.05, 0.024, -0.098, 0.08, 2.0],
	]

	head_skin()
	var raised := Vector3(0.3, 0.36, 1.0)
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#6b4420"), "gaze": raised, "white": Color("#f3ead6"), "open_upper": 19.0, "open_lower": 12.0, "corner_in": -5.0, "corner_out": -9.0})
		brow(side, [[0.008, 0.152], [0.021, 0.1585], [0.038, 0.16], [0.053, 0.155], [0.063, 0.146]], {"thick": 0.005, "color": WHITE_HAIR})
		ear(side, {"at": Vector3(side * 0.072, 0.112, -0.006), "size": Vector3(0.0075, 0.036, 0.021)})
	nose({"top": 0.146, "tip": 0.07, "base": 0.065, "out": 0.037, "wide": 0.0195, "hump": 0.005, "bridge": 0.0085})
	mouth({"height": 0.045, "wide": 0.025, "droop": 0.004, "open": 0.0075, "upper": 0.0018, "lower": 0.003, "color": Color("#65382a"), "lower_teeth": 0.0022, "tooth_color": Color("#d9cfb4")})
	_age()
	_stubble()
	_hood()

	neck([[0.07, 0.04, 0.046, -0.022], [0.0, 0.039, 0.043, -0.026], [-0.05, 0.043, 0.046, -0.04], [-0.1, 0.05, 0.052, -0.052]])
	neck_cord(-1.0, 0.006)
	neck_cord(1.0, 0.006)
	shoulders(CAPE)
	_cape()


# Seventy-eight years, most of them outdoors.
func _age() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.016, 0.1445], [side * 0.032, 0.1495], [side * 0.05, 0.142]], 0.0026) # the heavy lid's fold
		crease([[side * 0.016, 0.1165], [side * 0.031, 0.1115], [side * 0.048, 0.116]], 0.0026) # the bag under the eye
		crease([[side * 0.021, 0.109], [side * 0.033, 0.1055], [side * 0.044, 0.109]], 0.0018)
		crease([[side * 0.05, 0.132], [side * 0.061, 0.1385]], 0.002) # crow's feet
		crease([[side * 0.051, 0.128], [side * 0.062, 0.128]], 0.002)
		crease([[side * 0.05, 0.124], [side * 0.059, 0.118]], 0.002)
		crease([[side * 0.021, 0.074], [side * 0.03, 0.058], [side * 0.03, 0.04]], 0.003) # nose to mouth
		crease([[side * 0.046, 0.098], [side * 0.047, 0.072], [side * 0.038, 0.046]], 0.0028) # down the hollow cheek
		crease([[side * 0.03, 0.038], [side * 0.03, 0.026]], 0.002) # below the corner of the mouth
		crease([[side * 0.005, 0.153], [side * 0.0045, 0.164]], 0.0022) # between the brows
	crease([[-0.034, 0.17], [0.0, 0.1735], [0.036, 0.17]], 0.0024) # across the forehead
	crease([[-0.024, 0.179], [0.006, 0.1815], [0.034, 0.179]], 0.002)
	crease([[-0.012, 0.027], [0.0, 0.025], [0.012, 0.027]], 0.0022) # under the lip


# White stubble: short strokes over the jaw, the chin and the upper lip.
func _stubble() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 78
	var placed := 0
	while placed < 110:
		var height := dice.randf_range(0.001, 0.064)
		var x := dice.randf_range(-0.04, 0.04)
		# Inside the jaw's outline as the front sees it, and off the lips.
		var jaw := lerpf(0.014, 0.036, smoothstep(0.0, 0.05, height))
		if absf(x) > jaw:
			continue
		if absf(x) < 0.029 and height > 0.03 and height < 0.05:
			continue
		if height > 0.05 and absf(x) < 0.02 and height > 0.058:
			continue
		if height > 0.034 and absf(x) < 0.03 and absf(x) > 0.024:
			continue
		placed += 1
		var lean := dice.randf_range(-0.0012, 0.0012)
		crease([[x, height + 0.0018], [x + lean, height - 0.0018]], 0.0015, WHITE_HAIR)
	for side: float in [-1.0, 1.0]:
		for i in 26:
			var height := dice.randf_range(0.012, 0.058)
			var forward := dice.randf_range(maxf(0.008, 0.046 - height * 1.2), 0.056)
			var lean := dice.randf_range(-0.0012, 0.0012)
			crease([[forward, height + 0.0018], [forward + lean, height - 0.0018]], 0.0015, WHITE_HAIR, side)


# One measurement of the hood at a height, on a smooth curve through its keys.
func _hood_key(keys: Array, height: float) -> float:
	var last := keys.size() - 1
	var i := 0
	while i < last - 1 and height > float(keys[i + 1][0]):
		i += 1
	var share := clampf((height - float(keys[i][0])) / (float(keys[i + 1][0]) - float(keys[i][0])), 0.0, 1.0)
	return cubic_interpolate(float(keys[i][1]), float(keys[i + 1][1]), float(keys[maxi(i - 1, 0)][1]), float(keys[mini(i + 2, last)][1]), share)


# A point of the hood at a height and an angle round the head. `inset` brings
# it in from the outside of the cloth.
func _hood_at(height: float, around_deg: float, inset: float = 0.0) -> Vector3:
	var turn := deg_to_rad(around_deg)
	var ahead := cos(turn)
	var aside := sin(turn)
	var wide := _hood_key(HOOD_WIDE, height) - inset
	var deep := (_hood_key(HOOD_FRONT, height) - inset * 0.6 - HOOD_MIDDLE) if ahead > 0.0 else (HOOD_MIDDLE - _hood_key(HOOD_BACK, height) - inset)
	return Vector3(wide * signf(aside) * pow(absf(aside), 0.85), height, HOOD_MIDDLE + deep * signf(ahead) * pow(absf(ahead), 0.85))


# The hood: a wall of cloth with a thickness, open round the face. It is the
# silhouette: no other keeper wears one.
func _hood() -> void:
	var kit := BustKit.new()
	var outside: Array[PackedVector3Array] = []
	var lining: Array[PackedVector3Array] = []
	var rows := 44
	for row in rows + 1:
		var height := lerpf(-0.08, 0.27, float(row) / float(rows))
		var open := maxf(_hood_key(HOOD_OPEN, height), 1.0)
		var outer := PackedVector3Array()
		var inner := PackedVector3Array()
		for step in HOOD_AROUND + 1:
			var around := lerpf(open, 360.0 - open, float(step) / float(HOOD_AROUND))
			outer.append(_hood_at(height, around))
			inner.append(_hood_at(height, around, HOOD_WALL))
		outside.append(outer)
		lining.append(inner)
	kit.loft(outside, CAPE, false)
	kit.loft(lining, CAPE_INSIDE, false)
	# The edge of the cloth round the opening, which joins the two.
	for row in rows:
		for end: int in [0, HOOD_AROUND]:
			kit.quad(outside[row][end], lining[row][end], lining[row + 1][end], outside[row + 1][end], CAPE, Vector3(0.0, 0.0, 1.0))
	kit.cap(outside[rows], Vector3(0.0, 0.276, -0.03), CAPE)
	# The folds the hood hangs in, drawn from each side.
	var fold := CAPE.darkened(0.5)
	for side: float in [-1.0, 1.0]:
		line_on(kit, [[0.03, 0.235], [-0.01, 0.18], [-0.03, 0.11], [-0.035, 0.03]], 0.0028, fold, side)
		line_on(kit, [[-0.03, 0.24], [-0.07, 0.18], [-0.085, 0.1], [-0.08, 0.02]], 0.0026, fold, side)
		line_on(kit, [[0.055, 0.19], [0.04, 0.13], [0.036, 0.07]], 0.0024, fold, side)
	# The wet of it, where the lamp is: a pale streak or two down the near side.
	var sheen := CAPE.lightened(0.22)
	line_on(kit, [[0.012, 0.225], [-0.018, 0.17], [-0.03, 0.12]], 0.007, sheen, 1.0)
	line_on(kit, [[-0.052, 0.19], [-0.064, 0.13], [-0.062, 0.08]], 0.005, sheen, 1.0)
	add_part(kit, head, "Hood")
	# Water beading on the oilskin.
	var wet := BustKit.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 16:
		var at := _hood_at(dice.randf_range(0.0, 0.25), dice.randf_range(45.0, 140.0), -0.0006)
		wet.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 1.5, 1.0) * dice.randf_range(0.0012, 0.002)), at), BEAD, 1)
	add_part(wet, head, "HoodBeads", 0.0)


# The cape on his shoulders, the tape hung round his neck like a tailor's and
# the brass tree tag on its cord.
func _cape() -> void:
	var fold := CAPE.darkened(0.5)
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.07, -0.1], [side * 0.1, -0.15], [side * 0.118, -0.24]], 0.003, fold)
		chest_line([[side * 0.022, -0.12], [side * 0.03, -0.18], [side * 0.03, -0.26]], 0.0026, fold)
	chest_line([[0.002, -0.1], [0.0, -0.27]], 0.003, INK, MARK_LIFT, false) # where the cape closes
	# The girthing tape, a strap down each side of his chest, marked off.
	for side: float in [-1.0, 1.0]:
		var inner := side * 0.036
		var outer := side * 0.052
		decal([[inner, -0.092], [outer, -0.094], [outer + side * 0.012, -0.27], [inner + side * 0.012, -0.27]], TAPE, 0.0034, true, 0.002)
		for mark in 9:
			var down := -0.104 - 0.018 * float(mark)
			var drift := side * 0.012 * (down + 0.092) / -0.178
			chest_line([[inner + drift, down], [lerpf(inner, outer, 0.6 if mark % 2 == 0 else 0.35) + drift, down - 0.0004]], 0.0018, INK, 0.0046, false)
	# The tag: brass, stamped with a number, and catching the lamp.
	var cord := BustKit.new()
	var hang: Vector3 = on_chest(0.012, -0.118, 0.008)["point"]
	for side: float in [-1.0, 1.0]:
		cord.tube(BustKit.curve(PackedVector3Array([Vector3(side * 0.03, -0.07, 0.0), on_chest(side * 0.018 + 0.006, -0.1, 0.006)["point"], hang]), 5), Vector2(0.0014, 0.0014), 6, INK)
	add_part(cord, self, "Cord", 0.0)
	var tag := BustKit.new()
	tag.crease_deg = 50.0
	var hung := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-12.0), 0.0, deg_to_rad(-9.0))), hang + Vector3(0.001, -0.014, 0.002))
	var edge := PackedVector3Array()
	var back := PackedVector3Array()
	for step in 20:
		var turn := TAU * float(step) / 20.0
		edge.append(hung * Vector3(cos(turn) * 0.0155, sin(turn) * 0.0155, 0.0012))
		back.append(hung * Vector3(cos(turn) * 0.0155, sin(turn) * 0.0155, -0.0012))
	tag.loft([back, edge] as Array[PackedVector3Array], BRASS)
	tag.plate(edge, BRASS, hung.basis.z)
	add_part(tag, self, "Tag", 0.7)
	var stamp := BustKit.new()
	stamp.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0022, 0.0022, 0.0006)), hung * Vector3(0.0, 0.0105, 0.0014)), INK, 1) # the hole for the cord
	for digit: float in [-1.0, 0.0, 1.0]:
		stamp.box(hung * Transform3D(Basis.IDENTITY.scaled(Vector3(0.0009, 0.004, 0.0003)), Vector3(digit * 0.0052, -0.002, 0.0014)), INK.lightened(0.15))
	add_part(stamp, self, "Stamp", 0.0)
	# Beads of water on the near shoulder.
	var wet := BustKit.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for i in 12:
		var on := on_chest(dice.randf_range(0.06, 0.15), dice.randf_range(-0.2, -0.105), 0.0012)
		wet.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * dice.randf_range(0.0012, 0.002)), on["point"]), BEAD, 1)
	add_part(wet, self, "Beads", 0.0)
