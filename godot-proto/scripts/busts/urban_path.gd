extends KeeperBust

# Chief Brandt of Engine House 31: broad, square and upright, sun-darkened,
# her steel-grey hair scraped back into a short tail and a scar through her
# left eyebrow. Three-quarter view, chin up, eyes narrowed on the viewer, her
# right hand at the dead handset on her left shoulder with the thumb on its
# key. A warm lamp from low on one side; the lime band of her turnout coat is
# the brightest thing in the picture.

const HAIR := Color("#868b94")
const HAIR_LINE := Color("#4d5059")
const BROW := Color("#73767e")
const SOOT := Color("#2a1a14")
const SCAR := Color(0.93, 0.76, 0.66, 0.82)
const COAT := Color("#93897a")
const VEST := Color("#6d2320")
const LIME := Color(0.8, 0.95, 0.5, 0.76)
const SET := Color("#4b4d54")
const SET_TRIM := Color("#a9acb0")

const HAIRLINE: Array = [
	[-180.0, 0.052], [-128.0, 0.066], [-112.0, 0.126], [-90.0, 0.136], [-72.0, 0.142], [-54.0, 0.172], [-30.0, 0.189], [0.0, 0.179],
	[30.0, 0.189], [54.0, 0.172], [72.0, 0.142], [90.0, 0.136], [112.0, 0.126], [128.0, 0.066], [180.0, 0.052],
]


func _build() -> void:
	skin = Color("#b17b5a")
	line = SOOT
	shadow_light = Color(0.45, 0.31, 0.31)
	key_from = Vector3(-0.8, 0.04, 0.6)
	key_color = Color(1.0, 0.93, 0.82)
	second_from = Vector3(-0.3, 0.85, -0.45)
	second_color = Color(0.2, 0.27, 0.34)
	second_reach = 0.55
	ground_behind_lit = Color("#586775")
	ground_behind_shadow = Color("#3f2723")
	frame_middle = Vector3(0.0, 0.044, 0.0)
	frame_height = 0.5
	turn_deg = 12.0
	head_turn_deg = 17.0
	head_nod_deg = -7.0
	# A square face: the jaw as wide as the cheekbones and cut off flat.
	skull = [
		[-0.008, 0.052, 0.066, 0.038, 0.016, 2.2],
		[0.000, 0.050, 0.080, 0.032, 0.032, 2.9],
		[0.012, 0.044, 0.084, 0.016, 0.045, 3.0],
		[0.028, 0.032, 0.083, 0.000, 0.056, 2.9],
		[0.045, 0.016, 0.085, -0.028, 0.062, 2.7],
		[0.062, 0.010, 0.086, -0.060, 0.065, 2.6],
		[0.080, 0.010, 0.084, -0.086, 0.068, 2.5],
		[0.097, 0.015, 0.082, -0.099, 0.071, 2.4],
		[0.115, 0.005, 0.079, -0.105, 0.072, 2.4],
		[0.135, -0.005, 0.089, -0.106, 0.073, 2.4],
		[0.158, -0.012, 0.087, -0.103, 0.074, 2.3],
		[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.032, 0.117, 0.078), "reach": 0.019, "push": Vector3(0.0, 0.0, -0.011)}, # eye sockets
		{"at": Vector3(0.03, 0.138, 0.084), "reach": 0.016, "push": Vector3(0.0, -0.001, 0.004)}, # the brow over them
		{"at": Vector3(0.054, 0.096, 0.058), "reach": 0.02, "push": Vector3(0.006, 0.0, 0.008)}, # cheekbones
		{"at": Vector3(0.048, 0.06, 0.052), "reach": 0.024, "push": Vector3(-0.004, 0.0, -0.004)}, # the flat of the cheek
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.008, 0.08), "reach": 0.02, "push": Vector3(0.0, 0.0, 0.006)}, # chin
		{"at": Vector3(0.052, 0.028, 0.012), "reach": 0.02, "push": Vector3(0.006, -0.004, 0.0)}, # the corner of the jaw
	]
	eye_apart = 0.032
	eye_height = 0.117
	chest = [
		[-0.50, -0.02, 0.1, -0.11, 0.166, 2.8],
		[-0.32, -0.02, 0.108, -0.115, 0.174, 2.8],
		[-0.20, -0.02, 0.106, -0.116, 0.182, 2.8],
		[-0.135, -0.025, 0.09, -0.114, 0.188, 2.8],
		[-0.098, -0.03, 0.068, -0.104, 0.18, 2.7],
		[-0.072, -0.03, 0.05, -0.094, 0.134, 2.4],
		[-0.052, -0.03, 0.034, -0.084, 0.076, 2.0],
	]

	head_skin()
	var on_you := Vector3(-0.56, -0.12, 1.0)
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#7a7257"), "gaze": on_you, "open_upper": 14.5, "open_lower": 8.0, "corner_in": -5.0, "corner_out": -1.0})
		ear(side, {"at": Vector3(side * 0.074, 0.104, -0.006), "size": Vector3(0.0075, 0.033, 0.02)})
	brow(-1.0, [[0.007, 0.1315], [0.021, 0.1385], [0.039, 0.1415], [0.054, 0.139], [0.065, 0.132]], {"thick": 0.0052, "color": BROW})
	# Her left brow, in two pieces either side of the scar.
	brow(1.0, [[0.007, 0.1315], [0.018, 0.1375], [0.029, 0.1405]], {"thick": 0.005, "color": BROW})
	brow(1.0, [[0.039, 0.1415], [0.054, 0.139], [0.065, 0.132]], {"thick": 0.0048, "color": BROW})
	nose({"top": 0.134, "tip": 0.072, "base": 0.067, "out": 0.033, "wide": 0.0195, "hump": 0.0025, "bridge": 0.0086})
	mouth({"height": 0.047, "wide": 0.027, "droop": 0.0042, "upper": 0.0016, "lower": 0.0027, "color": Color("#8f5440"), "line_width": 0.003})
	_marks_of_the_job()

	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.022, HAIR, {"around": 96, "rows": 10, "hem": INK})
	_scrape_back(hair)
	add_part(hair, head, "Hair")

	neck([[0.07, 0.049, 0.053, -0.02], [0.0, 0.05, 0.052, -0.022], [-0.05, 0.056, 0.056, -0.03], [-0.1, 0.066, 0.064, -0.036]])
	neck_cord(-1.0, 0.007)
	neck_cord(1.0, 0.007)
	shoulders(COAT)
	arm(-1.0, {"at": Vector3(-0.172, -0.165, -0.03), "color": COAT, "thick": 1.1})
	arm(1.0, {"at": Vector3(0.172, -0.165, -0.03), "color": COAT, "thick": 1.1})
	_turnout_coat()
	_handset()


# Soot worked into the lines round her eyes, and the scar through the brow.
func _marks_of_the_job() -> void:
	crease([[0.03, 0.162], [0.033, 0.148], [0.0345, 0.136], [0.039, 0.121]], 0.0044, SCAR)
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.021, 0.074], [side * 0.031, 0.06], [side * 0.033, 0.042]], 0.003) # nose to mouth
		crease([[side * 0.031, 0.04], [side * 0.034, 0.03]], 0.0022)
		crease([[side * 0.016, 0.108], [side * 0.03, 0.103], [side * 0.046, 0.107]], 0.0028) # under the eye
		crease([[side * 0.021, 0.101], [side * 0.033, 0.0975], [side * 0.044, 0.1]], 0.002)
		crease([[side * 0.05, 0.121], [side * 0.063, 0.127]], 0.0026) # crow's feet
		crease([[side * 0.051, 0.117], [side * 0.065, 0.118]], 0.0026)
		crease([[side * 0.05, 0.113], [side * 0.063, 0.108]], 0.0026)
		crease([[side * 0.015, 0.1285], [side * 0.032, 0.1315], [side * 0.05, 0.126]], 0.0022) # the fold of the lid
		crease([[side * 0.0045, 0.134], [side * 0.005, 0.147]], 0.0024) # between the brows
		crease([[side * 0.052, 0.09], [side * 0.055, 0.068], [side * 0.05, 0.046]], 0.0024) # down the cheek
	crease([[-0.034, 0.158], [0.0, 0.161], [0.026, 0.159]], 0.0022) # across the forehead
	crease([[-0.024, 0.167], [0.004, 0.1695], [0.034, 0.167]], 0.002)
	crease([[-0.013, 0.031], [0.0, 0.029], [0.013, 0.031]], 0.0026) # under the lip


# The comb's lines, straight back from her forehead, and the short tail,
# which stands out stiffly behind her right ear.
func _scrape_back(hair: BustKit) -> void:
	for at: float in [-0.044, -0.024, -0.006, 0.014, 0.034, 0.05]:
		line_on(hair, [[at, 0.186 - absf(at) * 0.2], [at * 1.06, 0.2], [at * 1.08, 0.214 - absf(at) * 0.16]], 0.002, HAIR_LINE)
	for side: float in [-1.0, 1.0]:
		line_on(hair, [[0.045, 0.172], [0.0, 0.176], [-0.05, 0.158], [-0.085, 0.118]], 0.002, HAIR_LINE, side)
		line_on(hair, [[0.03, 0.15], [-0.01, 0.153], [-0.055, 0.132], [-0.082, 0.1]], 0.002, HAIR_LINE, side)
		line_on(hair, [[0.045, 0.197], [-0.01, 0.2], [-0.07, 0.172]], 0.002, HAIR_LINE, side)
	var out := Vector3(sin(deg_to_rad(-162.0)), 0.0, cos(deg_to_rad(-162.0)))
	var knot := skull_at(0.1, -162.0, 0.03)
	hair.blob(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0105), knot), HAIR_LINE, 2) # the band
	var path := BustKit.curve(PackedVector3Array([knot, knot + out * 0.016 + Vector3(0.0, -0.002, 0.0), knot + out * 0.03 + Vector3(0.0, -0.014, 0.0), knot + out * 0.036 + Vector3(0.0, -0.034, 0.0)]), 5)
	var radii: Array = []
	for i in path.size():
		var along := float(i) / float(path.size() - 1)
		var thick := 0.008 + 0.005 * sin(along * PI) - 0.0065 * along
		radii.append(Vector2(thick, thick))
	hair.tube(path, radii, 10, HAIR, Vector3.UP)


# The turnout coat, tan gone grey, open over an oxblood vest with its collar
# up, and the one band of lime across the chest.
func _turnout_coat() -> void:
	var up := collar({"color": COAT.lightened(0.06), "low": -0.092, "high": -0.004, "front": -0.036, "gap_deg": 36.0, "wide": Vector2(0.074, 0.072), "flare": 0.022, "thick": 0.007})
	add_part(up, self, "Collar")
	decal([[-0.046, -0.058], [0.046, -0.058], [0.06, -0.3], [-0.06, -0.3]], VEST, 0.002, true)
	decal([[-0.03, -0.058], [0.03, -0.058], [0.0, -0.098]], skin, 0.003, true)
	chest_line([[-0.03, -0.059], [0.0, -0.099], [0.03, -0.059]], 0.0024, INK, 0.0038, false) # the vest's neck
	chest_line([[-0.036, -0.074], [-0.016, -0.08], [-0.004, -0.078]], 0.0022, SOOT, 0.0038) # collarbones
	chest_line([[0.036, -0.074], [0.016, -0.08], [0.004, -0.078]], 0.0022, SOOT, 0.0038)
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.047, -0.06], [side * 0.054, -0.14], [side * 0.062, -0.29]], 0.0032, INK, 0.0036, false) # the coat's edge
		chest_line([[side * 0.118, -0.086], [side * 0.134, -0.122], [side * 0.14, -0.16]], 0.0026, INK) # its pull from the shoulder
		decal([[side * 0.057, -0.138], [side * 0.168, -0.146], [side * 0.168, -0.18], [side * 0.059, -0.172]], LIME, 0.0034, true, 0.0022)


# The dead set on her left shoulder with its coiled cord, and the hand on it.
func _handset() -> void:
	var met := on_chest(0.096, -0.1)
	var out: Vector3 = met["normal"]
	var lean := Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(12.0), deg_to_rad(-8.0)))
	var middle: Vector3 = met["point"] + out * 0.013
	var set := BustKit.new()
	set.crease_deg = 50.0
	set.box(Transform3D(lean.scaled_local(Vector3(0.021, 0.046, 0.013)), middle), SET)
	set.box(Transform3D(lean.scaled_local(Vector3(0.014, 0.01, 0.002)), middle + lean * Vector3(0.0, 0.03, 0.0135)), SET_TRIM) # the grille
	set.tube(PackedVector3Array([middle + lean * Vector3(0.012, 0.044, 0.0), middle + lean * Vector3(0.012, 0.086, 0.0)]), Vector2(0.0028, 0.0028), 6, SET) # the aerial
	add_part(set, self, "Handset", 0.9)
	var key := BustKit.new()
	key.box(Transform3D(lean.scaled_local(Vector3(0.004, 0.011, 0.007)), middle + lean * Vector3(-0.0235, 0.03, 0.003)), Color("#c0372c"))
	add_part(key, self, "Key", 0.6)
	var cord := BustKit.new()
	var from := middle + lean * Vector3(0.0, -0.046, 0.0)
	var down := PackedVector3Array([from, from + Vector3(0.006, -0.03, 0.004)])
	for at: Array in [[0.112, -0.21, 0.007], [0.102, -0.27, 0.007], [0.092, -0.34, 0.007]]:
		down.append(on_chest(float(at[0]), float(at[1]), float(at[2]))["point"])
	cord.rope(BustKit.curve(down, 10), 0.0046, SET, 0.0095, 0.3, Vector3.BACK)
	add_part(cord, self, "Cord", 0.7)

	_grip(Transform3D(lean, middle))


# Her right hand, come across to the set and holding it as a set is held: the
# heel of the hand and the thumb up its near side, on the key, and the four
# fingers round the back of it with their tips on its far edge. `held` is the
# set's own place and lean.
func _grip(held: Transform3D) -> void:
	var kit := BustKit.new()
	var wrist := Vector3(-0.07, -0.098, 0.006)
	# The four fingers, from behind the set round its edge onto its face.
	for i in 4:
		var at := 0.012 - 0.0185 * float(i)
		var long := [0.0, 0.004, 0.001, -0.006][i] as float
		var joints := PackedVector3Array([Vector3(0.02, at + 0.004, -0.014), Vector3(0.031, at + 0.002, -0.004), Vector3(0.03, at, 0.012), Vector3(0.016 - long, at - 0.003, 0.02), Vector3(0.004 - long, at - 0.005, 0.0195)])
		_digit(kit, held, joints, 0.0086 - 0.0005 * float(i))
	# The thumb, up the near edge to the key.
	_digit(kit, held, PackedVector3Array([Vector3(-0.044, -0.05, 0.004), Vector3(-0.036, -0.022, 0.013), Vector3(-0.029, 0.006, 0.014), Vector3(-0.022, 0.028, 0.011)]), 0.0108)
	# The heel of the hand and the back of it, going down to the wrist.
	kit.blob(held * Transform3D(Basis.IDENTITY.scaled(Vector3(0.026, 0.036, 0.02)), Vector3(-0.042, -0.058, -0.002)), Color.WHITE, 3)
	kit.blob(held * Transform3D(Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(-36.0))).scaled_local(Vector3(0.03, 0.044, 0.019)), Vector3(-0.022, -0.07, -0.012)), Color.WHITE, 3)
	for i in kit._colors.size():
		kit._colors[i] = skin
	add_part(kit, self, "Hand", 0.8)
	var from: Vector3 = held * wrist
	limb([Vector3(-0.17, -0.38, 0.1), from + Vector3(-0.04, -0.06, 0.0), from + Vector3(0.012, 0.018, 0.0)], [0.05, 0.041, 0.034], COAT, self, "Sleeve")
