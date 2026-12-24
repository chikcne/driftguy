extends KeeperBust

# Tannoy of the Halt: short, round and upright, powdered pale, with a great
# deal of silver hair pinned up under a maroon pillbox cap with a gold band.
# Full face, leaning to the stalk microphone at the bottom of the picture, her
# eyes raised to the viewer over half-moon glasses on a bead chain, coral
# lips just open to speak.

const HAIR := Color("#d3d5dc")
const HAIR_LINE := Color("#8b8e9c")
const CAP := Color("#8e1f3b")
const GOLD := Color("#e2b548")
const JACKET := Color("#7d1d33")
const CARDIGAN := Color("#e8dcbd")
const BLOUSE := Color("#f4ecdc")
const CORAL := Color("#ea5f4c")
const BLUSH := Color("#e9a79b")
const PEARL := Color("#f6f0e4")
const MIC := Color("#4b4744")
const CHROME := Color("#b9b5ae")
const CAP_SWELL := 0.2
const HAIR_SWELL := 0.13

const HAIRLINE: Array = [
	[-180.0, 0.05], [-126.0, 0.062], [-106.0, 0.096], [-84.0, 0.112], [-62.0, 0.15], [-30.0, 0.169], [0.0, 0.166],
	[30.0, 0.169], [62.0, 0.15], [84.0, 0.112], [106.0, 0.096], [126.0, 0.062], [180.0, 0.05],
]


func _build() -> void:
	skin = Color("#efd3c1")
	shadow_light = Color(0.66, 0.5, 0.52)
	key_from = Vector3(0.82, 0.42, 0.42)
	key_color = Color(1.0, 0.93, 0.78)
	second_from = Vector3(-0.95, 0.26, -0.2)
	second_color = Color(0.55, 0.36, 0.14)
	second_reach = 0.45
	ground_behind_lit = Color("#a9834a")
	ground_behind_shadow = Color("#86633c")
	frame_middle = Vector3(0.0, 0.042, 0.0)
	frame_height = 0.52
	turn_deg = 2.0
	head_turn_deg = 3.0
	head_nod_deg = 8.0
	head_tilt_deg = 3.0
	jaw_drop = 0.003
	# A round face: full in the cheek, short in the chin, nothing square.
	skull = [
		[-0.008, 0.050, 0.064, 0.032, 0.018, 2.0],
		[0.000, 0.048, 0.074, 0.028, 0.030, 2.0],
		[0.012, 0.042, 0.079, 0.014, 0.044, 2.1],
		[0.028, 0.030, 0.081, 0.000, 0.057, 2.2],
		[0.045, 0.015, 0.084, -0.028, 0.066, 2.2],
		[0.062, 0.010, 0.085, -0.060, 0.072, 2.2],
		[0.080, 0.010, 0.084, -0.086, 0.076, 2.2],
		[0.097, 0.015, 0.082, -0.099, 0.077, 2.2],
		[0.115, 0.005, 0.079, -0.105, 0.076, 2.2],
		[0.135, -0.005, 0.085, -0.106, 0.075, 2.2],
		[0.158, -0.012, 0.085, -0.103, 0.074, 2.2],
		[0.182, -0.015, 0.077, -0.092, 0.071, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.032, 0.115, 0.078), "reach": 0.018, "push": Vector3(0.0, 0.0, -0.008)}, # eye sockets
		{"at": Vector3(0.046, 0.082, 0.064), "reach": 0.024, "push": Vector3(0.004, 0.0, 0.01)}, # the apples of her cheeks
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.024, "push": Vector3(0.0, 0.0, 0.003)}, # the muzzle
		{"at": Vector3(0.0, 0.01, 0.08), "reach": 0.016, "push": Vector3(0.0, 0.0, 0.006)}, # a small round chin
		{"at": Vector3(0.04, 0.012, 0.045), "reach": 0.022, "push": Vector3(0.004, -0.004, 0.004)}, # the jowl
	]
	eye_apart = 0.032
	eye_height = 0.115
	eye_radius = 0.016
	chest = [
		[-0.50, -0.02, 0.118, -0.115, 0.168, 2.5],
		[-0.32, -0.02, 0.126, -0.118, 0.174, 2.5],
		[-0.20, -0.02, 0.12, -0.118, 0.176, 2.5],
		[-0.13, -0.025, 0.098, -0.114, 0.174, 2.4],
		[-0.092, -0.03, 0.072, -0.104, 0.158, 2.3],
		[-0.066, -0.03, 0.05, -0.092, 0.116, 2.2],
		[-0.046, -0.03, 0.034, -0.082, 0.07, 2.0],
	]

	head_skin()
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#6c8ea6"), "iris_rim": Color("#31485a"), "gaze": Vector3(0.0, 0.3, 1.0), "open_upper": 29.0, "open_lower": 11.0, "corner_in": -4.0, "corner_out": -5.0})
		brow(side, [[0.011, 0.141], [0.024, 0.1505], [0.04, 0.1535], [0.054, 0.1485], [0.063, 0.14]], {"thick": 0.0024, "color": HAIR_LINE})
		ear(side, {"at": Vector3(side * 0.078, 0.102, -0.008), "size": Vector3(0.0065, 0.028, 0.017)})
		decal(_oval(Vector2(side * 0.047, 0.078), Vector2(0.015, 0.011)), skin.lerp(BLUSH, 0.7), 0.0016) # rouge
	nose({"top": 0.128, "tip": 0.081, "base": 0.076, "out": 0.025, "wide": 0.0165, "hump": 0.0, "bridge": 0.0066})
	mouth({"height": 0.053, "wide": 0.0195, "droop": 0.0005, "open": 0.0075, "upper": 0.0032, "lower": 0.0042, "color": CORAL, "teeth": 0.003, "line_width": 0.0018})
	_lines()
	_spectacles()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), HAIR_SWELL, HAIR, {"around": 96, "rows": 12, "hem": HAIR_LINE.darkened(0.25), "folds": _waves, "rim": 0.008})
	_pin_up(hair)
	add_part(hair, head, "Hair")
	_cap()
	var pearls := BustKit.new()
	for side: float in [-1.0, 1.0]:
		pearls.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0062), Vector3(side * 0.083, 0.078, -0.002)), PEARL, 2)
	add_part(pearls, head, "Pearls", 0.7)

	neck([[0.07, 0.05, 0.054, -0.02], [0.0, 0.052, 0.054, -0.022], [-0.05, 0.058, 0.058, -0.03], [-0.1, 0.066, 0.064, -0.036]])
	neck_line([[-0.03, -0.012], [0.0, -0.017], [0.03, -0.012]], 0.002)
	shoulders(JACKET)
	arm(-1.0, {"at": Vector3(-0.164, -0.165, -0.03), "color": JACKET, "thick": 1.08})
	arm(1.0, {"at": Vector3(0.164, -0.165, -0.03), "color": JACKET, "thick": 1.08})
	_uniform()
	_chain()
	_microphone()


func _oval(middle: Vector2, half: Vector2) -> Array:
	var outline: Array = []
	for step in 14:
		var turn := TAU * float(step) / 14.0
		outline.append([middle.x + cos(turn) * half.x, middle.y + sin(turn) * half.y])
	return outline


# Soft lines: she is sixty-three and has smiled at a great many trains.
func _lines() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.019, 0.08], [side * 0.03, 0.068], [side * 0.033, 0.052]], 0.0022) # nose to mouth
		crease([[side * 0.017, 0.106], [side * 0.03, 0.102], [side * 0.044, 0.106]], 0.0018) # under the eye
		crease([[side * 0.051, 0.119], [side * 0.061, 0.124]], 0.0016) # crow's feet
		crease([[side * 0.052, 0.115], [side * 0.063, 0.115]], 0.0016)
		crease([[side * 0.015, 0.134], [side * 0.032, 0.1395], [side * 0.05, 0.132]], 0.0018) # the fold of the lid
		crease([[side * 0.035, 0.016], [side * 0.043, 0.026], [side * 0.045, 0.04]], 0.002) # the jowl
	crease([[-0.022, 0.158], [0.0, 0.16], [0.022, 0.158]], 0.0016) # the brows are up
	crease([[-0.01, 0.031], [0.0, 0.0295], [0.01, 0.031]], 0.002) # under the lip
	crease([[-0.024, -0.002], [0.0, -0.006], [0.024, -0.002]], 0.002) # under the chin


# Half-moons in gold wire, worn low on the nose to be looked over.
func _spectacles() -> void:
	glasses({"shape": "half", "size": Vector2(0.0215, 0.015), "height": 0.098, "apart": 0.0285, "stand": 0.017, "wrap_deg": 6.0, "rim": GOLD, "wire": 0.0013, "ink": 0.4, "arms": false})
	var arms := BustKit.new()
	for side: float in [-1.0, 1.0]:
		arms.tube(PackedVector3Array([Vector3(side * 0.049, 0.099, 0.088), _over_ear(side)]), Vector2(0.0012, 0.0012), 6, GOLD, Vector3.UP)
	add_part(arms, head, "SpectacleArms", 0.4)


func _over_ear(side: float) -> Vector3:
	return Vector3(side * 0.081, 0.119, 0.002)


func _waves(around: float, up: float) -> float:
	return 0.01 * sin(deg_to_rad(around * 4.0 + up * 160.0)) * (1.0 - up * 0.5) + 0.035 * sin(up * PI)


# Rolls of hair pinned at each side and the knot behind, and the comb's lines
# sweeping up from her forehead under the cap.
func _pin_up(hair: BustKit) -> void:
	for side: float in [-1.0, 1.0]:
		hair.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.03, 0.036, 0.04)), Vector3(side * 0.08, 0.156, 0.008)), HAIR, 3)
		hair.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.026, 0.03, 0.034)), Vector3(side * 0.088, 0.122, -0.03)), HAIR, 3)
	hair.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.05, 0.045, 0.04)), Vector3(0.0, 0.15, -0.115)), HAIR, 3)
	for side: float in [-1.0, 1.0]:
		for sweep: Array in [[0.006, 0.174, 0.016, 0.205], [0.022, 0.176, 0.04, 0.204], [0.04, 0.174, 0.06, 0.198], [0.054, 0.167, 0.074, 0.188]]:
			line_on(hair, [[side * float(sweep[0]), sweep[1]], [side * lerpf(sweep[0], sweep[2], 0.4), lerpf(sweep[1], sweep[3], 0.62)], [side * float(sweep[2]), sweep[3]]], 0.0018, HAIR_LINE)
		# The curl of each roll.
		line_on(hair, [[side * 0.066, 0.158], [side * 0.078, 0.172], [side * 0.096, 0.168], [side * 0.103, 0.15], [side * 0.094, 0.134], [side * 0.08, 0.14], [side * 0.082, 0.152]], 0.0018, HAIR_LINE)
		line_on(hair, [[side * 0.078, 0.128], [side * 0.092, 0.126], [side * 0.104, 0.116], [side * 0.1, 0.102]], 0.0016, HAIR_LINE)


func _cap_edge(around: float) -> float:
	return 0.199 + 0.004 * cos(deg_to_rad(around))


# The pillbox: straight sides, a flat top, a gold band.
func _cap() -> void:
	var cap := crown(_cap_edge, CAP_SWELL, [[0.0, 0.0], [0.003, 0.003], [0.05, 0.003]], CAP, {"crease_deg": 50.0, "hem": INK, "dome": 0.002, "band": [0.005, 0.02, Color(GOLD.r, GOLD.g, GOLD.b, 0.85)]})
	add_part(cap, head, "Cap")
	var button := BustKit.new()
	var front := skull_at(_cap_edge(0.0), 0.0, CAP_SWELL)
	button.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.007, 0.007, 0.004)), front + Vector3(0.0, 0.033, 0.004)), GOLD, 2)
	add_part(button, head, "CapBadge", 0.6)


# A maroon uniform jacket with brass buttons, over a cardigan she knitted.
func _uniform() -> void:
	decal([[-0.044, -0.056], [0.0, -0.054], [0.044, -0.056], [0.03, -0.11], [0.0, -0.2], [-0.03, -0.11]], CARDIGAN, 0.002, true)
	decal([[-0.034, -0.056], [0.0, -0.054], [0.034, -0.056], [0.0, -0.112]], BLOUSE, 0.003, true)
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.036, -0.057], [side * 0.018, -0.086], [0.0, -0.114]], 0.0022, INK, 0.0038, false) # the blouse's neck
		for rib in 4: # the knit
			var out := 0.0085 + 0.0065 * float(rib)
			chest_line([[side * out, -0.126 - 0.004 * float(rib)], [side * out * 0.6, -0.186]], 0.0014, CARDIGAN.darkened(0.3), 0.003, false)
		# The lapel.
		decal([[side * 0.046, -0.054], [side * 0.084, -0.064], [side * 0.094, -0.13], [side * 0.046, -0.15], [side * 0.004, -0.21]], JACKET.lightened(0.07), 0.0055, true, 0.0026)
		chest_line([[side * 0.116, -0.086], [side * 0.132, -0.124], [side * 0.136, -0.17]], 0.0026, INK) # the pull from the shoulder
	chest_line([[0.0, -0.212], [0.002, -0.3]], 0.0024, INK, MARK_LIFT, false)
	var buttons := BustKit.new()
	for at: Array in [[-0.074, -0.176], [0.074, -0.176], [-0.07, -0.214], [0.07, -0.214]]:
		buttons.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0085, 0.0085, 0.004)), on_chest(at[0], at[1], 0.003)["point"]), GOLD, 2)
	add_part(buttons, self, "Buttons", 0.7)


# The bead chain her glasses hang on, from each ear round behind her neck.
func _chain() -> void:
	var kit := BustKit.new()
	var turned := _head_held()
	for side: float in [-1.0, 1.0]:
		var from := head_pivot + turned * (_over_ear(side) - head_pivot)
		var path := BustKit.curve(PackedVector3Array([from, Vector3(side * 0.093, 0.045, 0.004), Vector3(side * 0.086, -0.025, -0.012), Vector3(side * 0.06, -0.058, -0.06)]), 10)
		kit.rope(path, 0.0019, GOLD, 0.0058, 0.4, Vector3.BACK)
	add_part(kit, self, "Chain", 0.5)


# The old stalk microphone, at the bottom of the picture.
func _microphone() -> void:
	var stalk := BustKit.new()
	var top := Vector3(-0.012, -0.142, 0.2)
	stalk.tube(BustKit.curve(PackedVector3Array([Vector3(0.03, -0.36, 0.2), Vector3(0.022, -0.25, 0.205), Vector3(-0.002, -0.19, 0.205), top]), 6), Vector2(0.0058, 0.0058), 10, CHROME, Vector3.BACK)
	add_part(stalk, self, "MicStalk", 0.8)
	var mic := BustKit.new()
	mic.crease_deg = 50.0
	# A drum on its side, facing her, with a grille.
	var rings: Array[PackedVector3Array] = []
	var tilt := Basis.from_euler(Vector3(deg_to_rad(-28.0), deg_to_rad(8.0), 0.0))
	for step: Array in [[-0.016, 0.024], [-0.012, 0.03], [0.012, 0.03], [0.016, 0.024]]:
		var ring := PackedVector3Array()
		for a in 24:
			var turn := TAU * float(a) / 24.0
			ring.append(top + Vector3(0.0, 0.03, 0.0) + tilt * Vector3(cos(turn) * float(step[1]), sin(turn) * float(step[1]), step[0]))
		rings.append(ring)
	mic.loft(rings, MIC)
	mic.plate(rings[3], CHROME, tilt * Vector3.BACK)
	mic.plate(rings[0], MIC, tilt * Vector3.FORWARD)
	for bar in 5:
		var across := -0.016 + 0.008 * float(bar)
		var half := sqrt(maxf(0.022 * 0.022 - across * across, 0.0))
		mic.tube(PackedVector3Array([top + Vector3(0.0, 0.03, 0.0) + tilt * Vector3(-half, across, 0.0168), top + Vector3(0.0, 0.03, 0.0) + tilt * Vector3(half, across, 0.0168)]), Vector2(0.0012, 0.0012), 4, MIC)
	add_part(mic, self, "Microphone", 0.9)
