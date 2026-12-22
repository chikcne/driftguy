class_name UpgradeArt
extends RefCounted

# The small still symbols of the upgrades, for sockets, pips and recipes. The
# moving pictures on the cards are recordings: see UpgradeClip.

const EVOLUTION := Color("#ff7fb8")


static func _hexagon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(c + Vector2.from_angle(float(i) * PI / 3.0) * r)
	ci.draw_colored_polygon(pts, color)


static func star(ci: CanvasItem, c: Vector2, r: float, color: Color, filled := true) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(float(i) * PI / 5.0 - PI * 0.5) * (r if i % 2 == 0 else r * 0.45))
	if filled:
		ci.draw_colored_polygon(pts, color)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, color, maxf(1.2, r * 0.18), true)


static func _poly(ci: CanvasItem, c: Vector2, r: float, points: Array, color: Color) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in points:
		pts.append(c + p * r)
	ci.draw_colored_polygon(pts, color)


static func _strokes(ci: CanvasItem, c: Vector2, r: float, points: Array, color: Color, width := 0.24) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in points:
		pts.append(c + p * r)
	ci.draw_polyline(pts, color, r * width, true)


static func _lump(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_circle(c + Vector2(-0.48, 0.18) * r, r * 0.46, color)
	ci.draw_circle(c + Vector2(0.50, 0.20) * r, r * 0.44, color)
	ci.draw_circle(c + Vector2(-0.12, -0.26) * r, r * 0.54, color)
	ci.draw_circle(c + Vector2(0.24, 0.06) * r, r * 0.52, color)
	ci.draw_circle(c + Vector2(-0.08, 0.26) * r, r * 0.42, color)


static func _flame(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	_poly(ci, c, r, [
		Vector2(0.05, -1.0), Vector2(0.45, -0.35), Vector2(0.62, 0.2), Vector2(0.42, 0.72), Vector2(0.0, 0.9),
		Vector2(-0.42, 0.72), Vector2(-0.62, 0.2), Vector2(-0.38, -0.12), Vector2(-0.18, 0.05),
	], color)


static func _spark(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	_poly(ci, c, r, [Vector2(0.25, -1.0), Vector2(-0.55, 0.15), Vector2(-0.05, 0.15)], color)
	_poly(ci, c, r, [Vector2(-0.25, 1.0), Vector2(0.55, -0.15), Vector2(0.05, -0.15)], color)


# The still symbol of an upgrade, about `r` in radius. An evolution is drawn as
# the weapon it came from.
static func emblem(ci: CanvasItem, id: String, c: Vector2, r: float, color: Color) -> void:
	var ink := Palette.INK
	match id:
		"engine":
			for i in 2:
				_strokes(ci, c + Vector2(0.0, 0.42 * r * float(i * 2 - 1)), r, [Vector2(-0.7, 0.4), Vector2(0.0, -0.3), Vector2(0.7, 0.4)], color, 0.28)
		"gearing":
			ci.draw_arc(c + Vector2(0.0, 0.25 * r), r * 0.85, PI, TAU, 20, color, r * 0.22, true)
			ci.draw_line(c + Vector2(0.0, 0.25 * r), c + Vector2(0.5, -0.32) * r, color, r * 0.2, true)
			ci.draw_circle(c + Vector2(0.0, 0.25 * r), r * 0.18, color)
		"steering":
			ci.draw_arc(c, r * 0.8, 0.0, TAU, 26, color, r * 0.22, true)
			for a: float in [0.0, PI, PI * 0.5]:
				ci.draw_line(c, c + Vector2.from_angle(a) * r * 0.75, color, r * 0.2, true)
			ci.draw_circle(c, r * 0.24, color)
		"armor":
			_poly(ci, c, r, [Vector2(-0.75, -0.75), Vector2(0.75, -0.75), Vector2(0.75, 0.1), Vector2(0.0, 0.95), Vector2(-0.75, 0.1)], color)
			for x: float in [-0.45, 0.45]:
				ci.draw_circle(c + Vector2(x, -0.45) * r, r * 0.12, ink)
		"magnet":
			ci.draw_arc(c + Vector2(0.0, -0.1 * r), r * 0.55, PI, TAU, 16, color, r * 0.38, true)
			for x: float in [-0.55, 0.55]:
				ci.draw_rect(Rect2(c + Vector2(x - 0.19, -0.12) * r, Vector2(0.38, 0.5) * r), color)
				ci.draw_rect(Rect2(c + Vector2(x - 0.19, 0.44) * r, Vector2(0.38, 0.32) * r), Palette.PAPER)
		"sifter":
			_hexagon(ci, c + Vector2(-0.3, 0.2) * r, r * 0.6, color)
			ci.draw_circle(c + Vector2(-0.3, 0.2) * r, r * 0.24, ink)
			_strokes(ci, c, r, [Vector2(0.62, -0.85), Vector2(0.62, -0.15)], color)
			_strokes(ci, c, r, [Vector2(0.27, -0.5), Vector2(0.97, -0.5)], color)
		"overdrive":
			ci.draw_rect(Rect2(c + Vector2(-0.1, -0.42) * r, Vector2(0.95, 0.84) * r), color)
			_poly(ci, c, r, [Vector2(-0.2, -0.35), Vector2(-1.0, 0.0), Vector2(-0.2, 0.35)], Palette.NITRO_CYAN)
		"rich":
			_lump(ci, c + Vector2(0.18, -0.16) * r, r * 0.85, color.darkened(0.35))
			_lump(ci, c + Vector2(-0.12, 0.2) * r, r * 0.85, color)
		"fan":
			for i in 3:
				var a := float(i) * TAU / 3.0 - PI * 0.5
				ci.draw_circle(c + Vector2.from_angle(a) * r * 0.52, r * 0.38, color)
			ci.draw_circle(c, r * 0.26, color)
			ci.draw_circle(c, r * 0.13, ink)
		"linger":
			_lump(ci, c, r, color)
			ci.draw_arc(c, r * 0.42, 0.0, TAU, 18, ink, r * 0.13, true)
			_strokes(ci, c, r, [Vector2(0.0, -0.26), Vector2(0.0, 0.0), Vector2(0.2, 0.08)], ink, 0.13)
		"ember", "toxic", "static", "coolant":
			_lump(ci, c, r, SmokeMixtures.by_mask(SmokeMixtures.compound_bit(id)).color)
			match id:
				"ember": _flame(ci, c, r * 0.5, ink)
				"static": _spark(ci, c, r * 0.58, ink)
				"toxic":
					ci.draw_circle(c + Vector2(0.0, -0.1) * r, r * 0.34, ink)
					ci.draw_rect(Rect2(c + Vector2(-0.18, 0.1) * r, Vector2(0.36, 0.32) * r), ink)
					var hole := SmokeMixtures.by_mask(SmokeMixtures.BIT_TOXIC).color
					for x: float in [-0.13, 0.13]:
						ci.draw_circle(c + Vector2(x, -0.08) * r, r * 0.1, hole)
				"coolant":
					for i in 3:
						var d := Vector2.from_angle(float(i) * PI / 3.0 + PI * 0.5) * r * 0.48
						ci.draw_line(c - d, c + d, ink, r * 0.14, true)
		"hotloads":
			_poly(ci, c, r, [Vector2(-0.35, 0.9), Vector2(-0.35, -0.1), Vector2(0.0, -0.95), Vector2(0.35, -0.1), Vector2(0.35, 0.9)], color)
			ci.draw_rect(Rect2(c + Vector2(-0.35, 0.3) * r, Vector2(0.7, 0.14) * r), ink)
		"beltfeed":
			for i in 3:
				var x := -0.62 + 0.62 * float(i)
				_poly(ci, c, r, [Vector2(x - 0.2, 0.75), Vector2(x - 0.2, -0.25), Vector2(x, -0.75), Vector2(x + 0.2, -0.25), Vector2(x + 0.2, 0.75)], color)
			ci.draw_rect(Rect2(c + Vector2(-0.9, 0.18) * r, Vector2(1.8, 0.2) * r), ink)
		"overbore":
			ci.draw_circle(c, r * 0.3, color)
			ci.draw_arc(c, r * 0.8, 0.0, TAU, 26, color, r * 0.2, true)
		"dynamo":
			ci.draw_arc(c, r * 0.78, -0.4, PI * 1.35, 24, color, r * 0.2, true)
			_poly(ci, c + Vector2.from_angle(-0.4) * r * 0.78, r, [Vector2(-0.34, 0.05), Vector2(0.3, 0.14), Vector2(0.02, -0.42)], color)
			_spark(ci, c, r * 0.48, color)
		"salvo":
			for y: float in [-0.4, 0.4]:
				_strokes(ci, c, r, [Vector2(-0.85, y), Vector2(0.4, y)], color, 0.26)
				_poly(ci, c, r, [Vector2(0.3, y - 0.34), Vector2(0.95, y), Vector2(0.3, y + 0.34)], color)
		"gun":
			ci.draw_circle(c, r * 0.24, color)
			for i in 9:
				ci.draw_circle(c + Vector2.from_angle(float(i) * 0.75) * r * (0.36 + 0.065 * float(i)), r * (0.09 + 0.012 * float(i)), color)
		"ram":
			_poly(ci, c, r, [Vector2(-0.15, -0.95), Vector2(0.9, 0.0), Vector2(-0.15, 0.95), Vector2(-0.6, 0.95), Vector2(0.2, 0.0), Vector2(-0.6, -0.95)], color)
		"mines":
			for i in 8:
				var d := Vector2.from_angle(float(i) * PI * 0.25)
				ci.draw_line(c + d * r * 0.5, c + d * r * 0.98, color, r * 0.2, true)
			ci.draw_circle(c, r * 0.62, color)
			ci.draw_circle(c, r * 0.24, Palette.CAR_STRIPE)
		"grenades":
			ci.draw_circle(c + Vector2(0.0, 0.22) * r, r * 0.68, color)
			ci.draw_rect(Rect2(c + Vector2(-0.22, -0.75) * r, Vector2(0.44, 0.35) * r), color)
			_strokes(ci, c, r, [Vector2(0.1, -0.72), Vector2(0.72, -0.62), Vector2(0.86, -0.05)], color, 0.16)
			ci.draw_line(c + Vector2(-0.6, 0.22) * r, c + Vector2(0.6, 0.22) * r, ink, r * 0.1)
			ci.draw_line(c + Vector2(0.0, -0.4) * r, c + Vector2(0.0, 0.85) * r, ink, r * 0.1)
		"net":
			ci.draw_arc(c, r * 0.86, 0.0, TAU, 26, color, r * 0.16, true)
			for o: float in [-0.4, 0.0, 0.4]:
				var half := sqrt(0.74 - o * o)
				ci.draw_line(c + Vector2(o, -half) * r, c + Vector2(o, half) * r, color, r * 0.1, true)
				ci.draw_line(c + Vector2(-half, o) * r, c + Vector2(half, o) * r, color, r * 0.1, true)
		"oil":
			_poly(ci, c, r, [Vector2(0.0, -1.0), Vector2(0.42, -0.3), Vector2(-0.42, -0.3)], color)
			ci.draw_circle(c + Vector2(0.0, 0.25) * r, r * 0.66, color)
			ci.draw_arc(c + Vector2(0.0, 0.25) * r, r * 0.4, 0.4, 1.6, 8, ink, r * 0.12, true)
		"flamethrower":
			_flame(ci, c, r, color)
			_flame(ci, c + Vector2(0.0, 0.35) * r, r * 0.5, Palette.CAR_STRIPE)
		"saws":
			var pts: Array = []
			for i in 16:
				pts.append(Vector2.from_angle(float(i) / 16.0 * TAU) * (0.98 if i % 2 == 0 else 0.7))
			_poly(ci, c, r, pts, color)
			ci.draw_circle(c, r * 0.24, ink)
		"coil":
			_spark(ci, c, r, color)
		"rockets":
			_poly(ci, c, r, [Vector2(0.9, -0.9), Vector2(0.55, 0.05), Vector2(-0.25, 0.75), Vector2(-0.75, 0.25), Vector2(-0.05, -0.55)], color)
			_poly(ci, c, r, [Vector2(-0.55, 0.4), Vector2(-0.95, 0.95), Vector2(-0.4, 0.6)], Palette.CAR_STRIPE_ALT)
			ci.draw_circle(c + Vector2(0.32, -0.32) * r, r * 0.17, ink)
		"patch":
			ci.draw_rect(Rect2(c + Vector2(-0.25, -0.8) * r, Vector2(0.5, 1.6) * r), color)
			ci.draw_rect(Rect2(c + Vector2(-0.8, -0.25) * r, Vector2(1.6, 0.5) * r), color)
		"overtune":
			for i in 3:
				_strokes(ci, c + Vector2(0.0, 0.5 * r * float(i - 1)), r, [Vector2(-0.6, 0.25), Vector2(0.0, -0.25), Vector2(0.6, 0.25)], color, 0.2)
