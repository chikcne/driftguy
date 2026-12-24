extends KeeperBust

# Suds of the car wash: tall, narrow and immaculate. A pressed white shirt with
# his name stitched over the pocket, a clip-on bow tie, hair parted with a
# ruler, a pencil moustache with one bead of water on it, and mirrored
# aviators that hold the pink neon as two bars. One yellow-gloved hand is
# raised mid-gesture with a chamois in it, and he is smiling with every tooth.

const HAIR := Color("#1b1718")
const HAIR_LINE := Color("#4b4347")
const SHIRT := Color("#f3f2ec")
const TIE := Color("#17555e")
const THREAD := Color("#1f9aa6")
const GLOVE := Color("#f6d51f")
const CHAMOIS := Color("#e9dfae")
const GOLD := Color("#d9c06a")
const MIRROR := Color("#b4c6d2")
const MIRROR_DEEP := Color("#6c8e9d")
const NEON := Color(1.0, 0.37, 0.66, 0.55)
const TOOTH := Color("#fbf8ee")
const LIP := Color("#46261f")

const HAIRLINE: Array = [
	[-180.0, 0.07], [-128.0, 0.082], [-112.0, 0.138], [-92.0, 0.146], [-74.0, 0.142], [-60.0, 0.176], [-30.0, 0.186], [0.0, 0.188],
	[30.0, 0.186], [60.0, 0.176], [74.0, 0.142], [92.0, 0.146], [112.0, 0.138], [128.0, 0.082], [180.0, 0.07],
]

# The strokes of a letter, in a box one wide and one high.
const LETTERS := {
	"S": [[0.95, 0.8], [0.5, 1.0], [0.06, 0.78], [0.5, 0.5], [0.94, 0.24], [0.5, 0.0], [0.05, 0.2]],
	"U": [[0.06, 1.0], [0.06, 0.3], [0.5, 0.0], [0.94, 0.3], [0.94, 1.0]],
	"D": [[0.1, 0.0], [0.1, 1.0], [0.58, 0.94], [0.95, 0.5], [0.58, 0.06], [0.1, 0.0]],
}


func _build() -> void:
	skin = Color("#6a4230")
	shadow_light = Color(0.5, 0.63, 0.7)
	key_from = Vector3(0.3, 0.55, 0.78)
	key_color = Color(0.97, 1.0, 1.0)
	second_from = Vector3(-0.85, 0.12, -0.3)
	second_color = Color(1.4, 0.45, 0.95)
	second_reach = 0.6
	ground_behind_lit = Color("#4fa5a4")
	ground_behind_shadow = Color("#3c8788")
	frame_middle = Vector3(-0.024, 0.062, 0.0)
	frame_height = 0.51
	turn_deg = 9.0
	head_turn_deg = 13.0
	head_tilt_deg = 4.0
	# A long narrow face under a high forehead.
	skull = [
		[-0.008, 0.052, 0.066, 0.040, 0.006, 2.0],
		[0.000, 0.050, 0.078, 0.034, 0.019, 2.3],
		[0.012, 0.044, 0.082, 0.018, 0.027, 2.4],
		[0.028, 0.032, 0.080, 0.000, 0.036, 2.4],
		[0.045, 0.016, 0.085, -0.028, 0.044, 2.4],
		[0.062, 0.010, 0.085, -0.060, 0.051, 2.4],
		[0.080, 0.010, 0.083, -0.086, 0.058, 2.4],
		[0.100, 0.015, 0.081, -0.099, 0.064, 2.4],
		[0.122, 0.005, 0.079, -0.105, 0.067, 2.4],
		[0.143, -0.005, 0.087, -0.106, 0.068, 2.4],
		[0.163, -0.012, 0.086, -0.103, 0.069, 2.3],
		[0.186, -0.015, 0.077, -0.092, 0.067, 2.2],
		[0.208, -0.018, 0.056, -0.072, 0.058, 2.1],
		[0.225, -0.018, 0.028, -0.048, 0.042, 2.0],
		[0.235, -0.018, 0.000, -0.034, 0.020, 2.0],
	]
	skull_top = Vector3(0.0, 0.239, -0.018)
	sculpt = [
		{"at": Vector3(0.031, 0.123, 0.077), "reach": 0.02, "push": Vector3(0.0, 0.0, -0.01)}, # eye sockets
		{"at": Vector3(0.048, 0.098, 0.06), "reach": 0.02, "push": Vector3(0.005, 0.0, 0.008)}, # cheekbones, lifted by the smile
		{"at": Vector3(0.045, 0.058, 0.05), "reach": 0.024, "push": Vector3(-0.006, 0.0, -0.005)}, # the hollow under them
		{"at": Vector3(0.0, 0.05, 0.085), "reach": 0.026, "push": Vector3(0.0, 0.0, 0.004)}, # the muzzle
		{"at": Vector3(0.0, 0.007, 0.08), "reach": 0.016, "push": Vector3(0.0, 0.0, 0.005)}, # chin
	]
	eye_apart = 0.031
	eye_height = 0.1235
	chest = [
		[-0.50, -0.02, 0.08, -0.1, 0.128, 2.6],
		[-0.322, -0.02, 0.088, -0.105, 0.134, 2.6],
		[-0.202, -0.02, 0.088, -0.107, 0.142, 2.6],
		[-0.139, -0.025, 0.076, -0.105, 0.146, 2.5],
		[-0.102, -0.03, 0.058, -0.096, 0.136, 2.4],
		[-0.076, -0.03, 0.044, -0.088, 0.102, 2.2],
		[-0.056, -0.03, 0.03, -0.08, 0.062, 2.0],
	]

	head_skin()
	for side: float in [-1.0, 1.0]:
		eye(side, {"open_upper": 14.0, "open_lower": 10.0})
		brow(side, [[0.01, 0.148], [0.024, 0.1535], [0.04, 0.155], [0.054, 0.151], [0.063, 0.145]], {"thick": 0.003, "color": HAIR})
		ear(side, {"at": Vector3(side * 0.07, 0.108, -0.006)})
	nose({"top": 0.139, "tip": 0.075, "base": 0.07, "out": 0.032, "wide": 0.019, "hump": 0.002, "bridge": 0.0072})
	mouth({"height": 0.051, "wide": 0.031, "droop": -0.0055, "open": 0.0125, "upper": 0.002, "lower": 0.003, "color": LIP,
		"teeth": 0.0066, "lower_teeth": 0.0056, "tooth_lines": 4, "tooth_color": TOOTH})
	_face_lines()
	_shades()
	_hair()

	neck([[0.07, 0.043, 0.047, -0.02], [0.0, 0.042, 0.045, -0.022], [-0.055, 0.045, 0.047, -0.03], [-0.115, 0.054, 0.055, -0.036]])
	neck_cord(-1.0, 0.0045)
	neck_cord(1.0, 0.0045)
	shoulders(SHIRT)
	arm(-1.0, {"at": Vector3(-0.136, -0.178, -0.03), "color": SHIRT, "thick": 0.94})
	arm(1.0, {"at": Vector3(0.136, -0.178, -0.03), "color": SHIRT, "thick": 0.94})
	_shirt()
	_gesture()


# The moustache, the smile that stops short of the eyes, and the bead of water.
func _face_lines() -> void:
	for side: float in [-1.0, 1.0]:
		crease([[side * 0.003, 0.0635], [side * 0.013, 0.0635], [side * 0.026, 0.058]], 0.0044, HAIR) # the pencil moustache
		crease([[side * 0.02, 0.076], [side * 0.034, 0.067], [side * 0.041, 0.053], [side * 0.038, 0.039]], 0.0026) # nose to mouth
		crease([[side * 0.04, 0.062], [side * 0.0425, 0.05]], 0.002) # the dimple of the smile
	crease([[-0.011, 0.0265], [0.0, 0.0245], [0.011, 0.0265]], 0.0022) # under the lip
	var bead := BustKit.new()
	var at: Vector3 = on_face(-0.017, 0.0612, 0.0022)["point"]
	bead.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0023, 0.003, 0.0023)), at), Color(0.8, 0.97, 1.0, 0.45), 2)
	add_part(bead, head, "Bead", 0.0)


# Mirrored aviators, with the neon sign across the road in each lens.
func _shades() -> void:
	var marks: Array = []
	for side: float in [-1.0, 1.0]:
		marks.append({"side": side, "color": MIRROR_DEEP, "outline": [[-0.86, -0.3], [0.86 + side * 0.06, -0.3], [0.62 + side * 0.14, -0.86], [-0.62 + side * 0.14, -0.86]]})
		marks.append({"side": side, "color": NEON, "outline": [[-0.62, 0.42], [0.62, 0.42], [0.62, 0.2], [-0.62, 0.2]]})
		marks.append({"side": side, "color": NEON, "outline": [[-0.62, 0.04], [0.62, 0.04], [0.62, -0.18], [-0.62, -0.18]]})
	glasses({"shape": "aviator", "size": Vector2(0.0272, 0.0236), "height": eye_height - 0.004, "apart": 0.0335, "stand": 0.0095,
		"rim": GOLD, "wire": 0.0016, "ink": 0.55, "lens": MIRROR, "marks": marks})


# Parted with a ruler on his right, and combed flat away from the parting.
func _hair() -> void:
	var hair := shell(func(around: float) -> float: return round_the_head(HAIRLINE, around), 0.04, HAIR, {"around": 96, "rows": 12, "hem": HAIR})
	line_on(hair, [[-0.031, 0.1885], [-0.0325, 0.21], [-0.033, 0.229]], 0.0034, skin.darkened(0.25)) # the parting
	line_on(hair, [[-0.018, 0.196], [0.012, 0.203], [0.045, 0.196]], 0.002, HAIR_LINE) # the comb's lines
	line_on(hair, [[-0.02, 0.212], [0.012, 0.219], [0.046, 0.212]], 0.002, HAIR_LINE)
	line_on(hair, [[-0.019, 0.227], [0.01, 0.233], [0.04, 0.228]], 0.002, HAIR_LINE)
	line_on(hair, [[-0.045, 0.2], [-0.058, 0.19], [-0.064, 0.172]], 0.002, HAIR_LINE)
	add_part(hair, head, "Hair")


# The collar and its bow tie, the buttons, and SUDS stitched over the pocket.
func _shirt() -> void:
	var stand := collar({"color": SHIRT, "low": -0.108, "high": -0.05, "front": -0.064, "gap_deg": 15.0, "wide": Vector2(0.052, 0.054), "flare": 0.005, "thick": 0.004})
	add_part(stand, self, "Collar")
	for side: float in [-1.0, 1.0]:
		decal([[side * 0.008, -0.078], [side * 0.05, -0.07], [side * 0.062, -0.112], [side * 0.03, -0.122]], SHIRT, 0.0045, true, 0.0024) # the collar's points
		chest_line([[side * 0.1, -0.1], [side * 0.112, -0.14], [side * 0.114, -0.19]], 0.0024, INK) # the pull of the cloth from the shoulder
	chest_line([[0.0, -0.118], [0.001, -0.26]], 0.0022, INK, MARK_LIFT, false) # the placket
	for button in 3:
		var height := -0.14 - 0.036 * float(button)
		var round: Array = []
		for step in 10:
			var turn := TAU * float(step) / 10.0
			round.append([-0.007 + cos(turn) * 0.0036, height + sin(turn) * 0.0036])
		decal(round, SHIRT.darkened(0.18), 0.0016, true, 0.0012)

	var tie := BustKit.new()
	var knot: Vector3 = on_chest(0.0, -0.103, 0.009)["point"]
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array([knot, knot + Vector3(side * 0.018, 0.001, -0.001), knot + Vector3(side * 0.043, 0.002, -0.007)])
		tie.tube(path, [Vector2(0.0065, 0.0045), Vector2(0.013, 0.005), Vector2(0.0195, 0.0045)], 10, TIE, Vector3.BACK)
	tie.blob(Transform3D(Basis.IDENTITY.scaled(Vector3(0.0075, 0.009, 0.007)), knot + Vector3(0.0, 0.0, 0.002)), TIE.lightened(0.12), 2)
	add_part(tie, self, "BowTie", 0.8)

	# His name, in the wash's own thread.
	var corner := Vector2(0.046, -0.168)
	var lean := deg_to_rad(-3.0)
	var size := Vector2(0.0108, 0.0165)
	var letter_at := 0
	for letter: String in ["S", "U", "D", "S"]:
		var strokes: Array = []
		for point: Array in LETTERS[letter]:
			var at := corner + (Vector2(float(letter_at) * 0.0148, 0.0) + Vector2(point[0], point[1]) * size).rotated(lean)
			strokes.append([at.x, at.y])
		chest_line(strokes, 0.0024, THREAD, 0.0014, false)
		letter_at += 1
	var hem: Array = []
	for point: Vector2 in [Vector2(-0.004, -0.03), Vector2(-0.004, -0.008), Vector2(0.064, -0.008), Vector2(0.064, -0.03)]:
		var at := corner + point.rotated(lean)
		hem.append([at.x, at.y])
	chest_line(hem, 0.0022, INK, MARK_LIFT, false) # the top of the pocket


# The gloved hand, raised with the chamois pinched in it.
func _gesture() -> void:
	var wrist := Vector3(-0.148, -0.152, 0.12)
	var held := hand({"wrist": wrist, "toward": Vector3(-0.12, 1.0, 0.1), "palm": Vector3(0.25, 0.05, 1.0), "curl": [0.62, 0.55, 0.16, 0.08, 0.02], "spread": 0.85, "color": GLOVE, "size": 1.04})
	limb([Vector3(-0.12, -0.42, 0.06), wrist + Vector3(0.0, 0.008, 0.0)], [0.042, 0.033], GLOVE, self, "Glove")
	var cloth := BustKit.new()
	var pinch := held * Vector3(0.03, 0.112, 0.04)
	var falls: Array = [
		[pinch, pinch + Vector3(0.012, -0.03, 0.012), pinch + Vector3(0.02, -0.075, 0.016), pinch + Vector3(0.016, -0.125, 0.012)],
		[pinch, pinch + Vector3(0.03, -0.018, 0.004), pinch + Vector3(0.052, -0.05, 0.002), pinch + Vector3(0.058, -0.094, 0.0)],
	]
	for fall: Array in falls:
		var path := BustKit.curve(PackedVector3Array(fall), 5)
		var radii: Array = []
		for i in path.size():
			radii.append(Vector2(lerpf(0.007, 0.03, float(i) / float(path.size() - 1)), 0.004))
		cloth.tube(path, radii, 12, CHAMOIS, Vector3.BACK)
	add_part(cloth, self, "Chamois", 0.9)
