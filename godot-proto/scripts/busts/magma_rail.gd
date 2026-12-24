extends KeeperBust

# Jube Tamm, First Tapper of the yard: short, broad and strong, her head
# shaved and sooty above the clean line her goggles leave, the cobalt goggles
# pushed up on her forehead, bare shoulders under a leather apron. Square on,
# chin up, grinning round the gold tooth she cast herself. Lit hard from above
# right in ladle orange, with a red rim down the left.

const SOOT := Color("#4a3026")
const BROW := Color("#2b1a14")
const LEATHER := Color("#6a4126")
const STRAP := Color("#3b261a")
const BRASS := Color("#b07a2e")
const COBALT := Color(0.1, 0.24, 0.95, 0.45)
const GLINT := Color(0.75, 0.9, 1.0, 0.0)
const SWEAT := Color(1.0, 0.86, 0.66, 0.55)
const GOGGLE_HEIGHT := 0.183
const GOGGLE_SWELL := 0.03

# Where the soot stops: the line the goggles leave across the brow.
const SOOT_LINE: Array = [
	[-180.0, 0.05], [-128.0, 0.07], [-106.0, 0.128], [-84.0, 0.138], [-55.0, 0.155], [0.0, 0.1585],
	[55.0, 0.155], [84.0, 0.138], [106.0, 0.128], [128.0, 0.07], [180.0, 0.05],
]


func _build() -> void:
	skin = Color("#c98f66")
	shadow_light = Color(0.46, 0.21, 0.17)
	key_from = Vector3(0.56, 0.5, 0.64)
	key_color = Color(1.0, 0.74, 0.46)
	second_from = Vector3(-0.95, 0.12, -0.3)
	second_color = Color(0.95, 0.12, 0.07)
	second_reach = 0.56
	ground_behind_lit = Color("#2b1512")
	ground_behind_shadow = Color("#160c0d")
	frame_middle = Vector3(0.0, 0.07, 0.0)
	frame_height = 0.5
	view_rise_deg = -2.0
	turn_deg = 0.0
	head_turn_deg = 3.0
	head_nod_deg = -6.0
	head_tilt_deg = 3.0
	jaw_drop = 0.009
	# A short, wide face on a square jaw.
	skull = [
		[-0.008, 0.050, 0.066, 0.034, 0.016, 2.0],
		[0.000, 0.048, 0.079, 0.028, 0.029, 2.4],
		[0.012, 0.042, 0.083, 0.014, 0.042, 2.5],
		[0.028, 0.030, 0.082, 0.000, 0.055, 2.5],
		[0.045, 0.015, 0.085, -0.028, 0.064, 2.5],
		[0.062, 0.010, 0.086, -0.060, 0.068, 2.4],
		[0.080, 0.010, 0.084, -0.086, 0.071, 2.4],
		[0.097, 0.015, 0.082, -0.099, 0.073, 2.4],
		[0.115, 0.005, 0.079, -0.105, 0.073, 2.4],
		[0.135, -0.005, 0.087, -0.106, 0.073, 2.4],
		[0.158, -0.012, 0.086, -0.103, 0.074, 2.3],
		[0.182, -0.015, 0.077, -0.092, 0.072, 2.2],
		[0.205, -0.018, 0.056, -0.072, 0.062, 2.1],
		[0.222, -0.018, 0.028, -0.048, 0.044, 2.0],
		[0.232, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	sculpt = [
		{"at": Vector3(0.032, 0.116, 0.078), "reach": 0.019, "push": Vector3(0.0, 0.0, -0.01)}, # eye sockets
		{"at": Vector3(0.05, 0.092, 0.062), "reach": 0.022, "push": Vector3(0.005, 0.002, 0.01)}, # cheeks, lifted by the grin
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.003)}, # the muzzle
		{"at": Vector3(0.0, 0.006, 0.08), "reach": 0.02, "push": Vector3(0.0, 0.0, 0.006)}, # chin
		{"at": Vector3(0.05, 0.026, 0.01), "reach": 0.022, "push": Vector3(0.005, -0.003, 0.0)}, # the corner of the jaw
	]
	eye_apart = 0.033
	eye_height = 0.117
	eye_radius = 0.0166
	chest = [
		[-0.488, -0.02, 0.105, -0.11, 0.165, 2.6],
		[-0.308, -0.02, 0.115, -0.115, 0.172, 2.6],
		[-0.188, -0.02, 0.112, -0.116, 0.182, 2.6],
		[-0.116, -0.025, 0.092, -0.114, 0.19, 2.5],
		[-0.078, -0.03, 0.068, -0.104, 0.178, 2.4],
		[-0.050, -0.03, 0.05, -0.094, 0.132, 2.2],
		[-0.030, -0.03, 0.034, -0.084, 0.078, 2.0],
	]

	head_skin()
	for side: float in [-1.0, 1.0]:
		eye(side, {"iris": Color("#5a3218"), "open_upper": 22.0, "open_lower": 9.0, "corner_in": -4.0, "corner_out": 2.0})
		brow(side, [[0.01, 0.139], [0.023, 0.1455], [0.04, 0.1495], [0.054, 0.146], [0.064, 0.138]], {"thick": 0.0037, "color": BROW})
		ear(side, {"at": Vector3(side * 0.076, 0.106, -0.006), "out_deg": 32.0, "size": Vector3(0.0075, 0.031, 0.019)})
	nose({"top": 0.131, "tip": 0.0785, "base": 0.0755, "out": 0.0225, "wide": 0.0195, "hump": 0.0, "bridge": 0.008})
	mouth({"height": 0.055, "wide": 0.035, "droop": -0.009, "open": 0.0175, "upper": 0.0026, "lower": 0.004, "color": Color("#a8463c"),
		"teeth": 0.0095, "tooth_lines": 3, "gold": 2, "tongue": Color("#b85a48")})
	_grin()

	var soot := shell(func(around: float) -> float: return round_the_head(SOOT_LINE, around), 0.008, SOOT, {"around": 96, "rows": 12, "hem": INK, "hem_drop": 0.001})
	add_part(soot, head, "Soot", 0.6)
	_goggles()

	neck([[0.07, 0.046, 0.051, -0.02], [0.0, 0.048, 0.052, -0.022], [-0.05, 0.057, 0.058, -0.03], [-0.1, 0.068, 0.066, -0.036]])
	neck_cord(-1.0, 0.007)
	neck_cord(1.0, 0.007)
	shoulders(skin)
	arm(-1.0, {"at": Vector3(-0.178, -0.165, -0.03), "thick": 1.16})
	arm(1.0, {"at": Vector3(0.178, -0.165, -0.03), "thick": 1.16})
	_apron()


# The lines a grin that wide makes, the soot that never quite comes off, and
# the sweat.
func _grin() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.024, 0.078], [side * 0.039, 0.069], [side * 0.0455, 0.056], [side * 0.044, 0.046]], 0.0026) # nose to mouth
		crease([[side * 0.02, 0.1065], [side * 0.033, 0.1025], [side * 0.046, 0.106]], 0.002) # the cheek pushed up under the eye
		crease([[side * 0.047, 0.1185], [side * 0.055, 0.1215], [side * 0.062, 0.1275]], 0.0034, INK) # lashes, swept out at the corner
		crease([[side * 0.016, 0.1295], [side * 0.032, 0.1335], [side * 0.05, 0.1275]], 0.002) # the fold of the lid
	crease([[-0.013, 0.0165], [0.0, 0.014], [0.013, 0.0165]], 0.0024) # under the lip
	crease([[-0.008, 0.005], [0.0, 0.0035], [0.008, 0.005]], 0.002) # the chin
	# Soot, wiped across a cheek and the jaw with the back of a glove.
	var smudge := skin.darkened(0.4)
	crease([[0.034, 0.083], [0.047, 0.09], [0.062, 0.094]], 0.0075, smudge)
	crease([[0.04, 0.078], [0.052, 0.083], [0.061, 0.085]], 0.004, smudge)
	crease([[-0.052, 0.03], [-0.04, 0.035], [-0.027, 0.037]], 0.0065, smudge)
	crease([[-0.016, 0.147], [-0.002, 0.15], [0.012, 0.148]], 0.005, smudge)
	var beads := BustKit.new()
	for at: Array in [[0.059, 0.128], [0.063, 0.116], [-0.057, 0.133], [0.05, 0.07]]:
		var on_skin := on_face(float(at[0]), float(at[1]), 0.0006)
		beads.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0019, 0.0026, 0.0015)), on_skin["point"]), SWEAT, 1)
	add_part(beads, head, "Sweat", 0.0)


# The tapping goggles, pushed up: two brass cups of cobalt glass on a strap.
func _goggles() -> void:
	var strap := BustKit.new()
	var round := PackedVector3Array()
	for step in 64:
		var around := -180.0 + 360.0 * float(step) / 64.0
		round.append(skull_at(GOGGLE_HEIGHT - 0.028 * (1.0 - cos(deg_to_rad(around))) * 0.5, around, GOGGLE_SWELL))
	strap.hoop(round, Vector2(0.0022, 0.0085), 8, STRAP, Vector3.UP)
	add_part(strap, head, "GoggleStrap", 0.7)

	var cups := BustKit.new()
	cups.crease_deg = 50.0
	var glass := BustKit.new()
	for side: float in [-1.0, 1.0]:
		var around := side * 21.0
		var seat := skull_at(GOGGLE_HEIGHT, around, GOGGLE_SWELL)
		var axis := Vector3(sin(deg_to_rad(around * 0.9)), 0.34, cos(deg_to_rad(around * 0.9))).normalized()
		var rim := seat + axis * 0.021
		cups.tube(PackedVector3Array([seat - axis * 0.008, seat + axis * 0.012, rim]), [Vector2(0.0235, 0.0235), Vector2(0.0225, 0.0225), Vector2(0.0215, 0.0215)], 24, BRASS, Vector3.UP)
		var across := Vector3.UP.cross(axis).normalized()
		var rise := axis.cross(across)
		glass.plate(_disc(rim + axis * 0.0006, across, rise, 0.0178), COBALT, axis)
		# The ladle, small and bright in the glass.
		glass.plate(_disc(rim + axis * 0.0012 + across * 0.006 + rise * 0.0065, across, rise, 0.0048), GLINT, axis)
		glass.plate(_disc(rim + axis * 0.0012 + across * 0.0005 + rise * 0.0015, across, rise, 0.002), GLINT, axis)
	add_part(cups, head, "GoggleCups", 0.8)
	add_part(glass, head, "GoggleGlass", 0.0)
	# The bridge between the cups.
	var bridge := BustKit.new()
	bridge.tube(PackedVector3Array([skull_at(GOGGLE_HEIGHT, -6.0, GOGGLE_SWELL + 0.09), skull_at(GOGGLE_HEIGHT, 6.0, GOGGLE_SWELL + 0.09)]), Vector2(0.003, 0.005), 8, STRAP)
	add_part(bridge, head, "GoggleBridge", 0.6)


func _disc(middle: Vector3, across: Vector3, rise: Vector3, radius: float) -> PackedVector3Array:
	var edge := PackedVector3Array()
	for step in 24:
		var turn := TAU * float(step) / 24.0
		edge.append(middle + (across * cos(turn) + rise * sin(turn)) * radius)
	return edge


# The leather apron over bare shoulders, and the old spatter burns.
func _apron() -> void:
	chest_line([[-0.05, -0.07], [-0.024, -0.079], [-0.006, -0.076]], 0.0028) # collarbones
	chest_line([[0.05, -0.07], [0.024, -0.079], [0.006, -0.076]], 0.0028)
	for side: float in [-1.0, 1.0]:
		# A strap from the bib over each shoulder.
		decal([[side * 0.06, -0.128], [side * 0.082, -0.128], [side * 0.073, -0.062], [side * 0.055, -0.056]], LEATHER, 0.003, true, 0.0026)
		chest_line([[side * 0.128, -0.086], [side * 0.142, -0.12], [side * 0.146, -0.165]], 0.0028) # the shoulder's muscle
	decal([[-0.086, -0.124], [0.086, -0.124], [0.098, -0.3], [-0.098, -0.3]], LEATHER, 0.0042, true, 0.003)
	chest_line([[-0.076, -0.134], [0.076, -0.134]], 0.0022, LEATHER.lightened(0.3), 0.0056, false) # its stitched hem
	for side: float in [-1.0, 1.0]:
		chest_line([[side * 0.0705, -0.133], [side * 0.0715, -0.139]], 0.006, BRASS, 0.006, false) # a rivet under each strap
	# Spatter burns, pale on the shoulders.
	var burn := skin.lightened(0.38)
	for at: Array in [[-0.125, -0.1], [-0.138, -0.118], [-0.112, -0.118], [0.122, -0.098], [0.136, -0.125], [0.11, -0.11], [-0.03, -0.098], [0.036, -0.104]]:
		chest_line([[float(at[0]), float(at[1]) + 0.003], [float(at[0]) + 0.001, float(at[1]) - 0.003]], 0.0042, burn, 0.001)
