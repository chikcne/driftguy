class_name PlainsArt
extends RefCounted

# The HUD emblems the Plains adds (ThreatArt.register). Each is painted
# inside the circle of `r` round `c`, in one colour with ink for the cuts.


static func register() -> void:
	ThreatArt.register("stampede", func(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void: _head(ci, c, r, color, false))
	ThreatArt.register("herdbull", func(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void: _head(ci, c, r, color, true))
	ThreatArt.register("palebull", _pale_bull)
	ThreatArt.register("crossing", _crossing)
	ThreatArt.register("drover", _drover)
	ThreatArt.register("roper", _roper)
	ThreatArt.register("flock", _flock)


# A buffalo's head, face on: the horns are what reads at a glance.
static func _head(ci: CanvasItem, c: Vector2, r: float, color: Color, ringed: bool) -> void:
	for s: float in [-1.0, 1.0]:
		ThreatArt._strokes(ci, c, r, [Vector2(s * 0.3, -0.25), Vector2(s * 0.78, -0.3), Vector2(s * 0.9, -0.78)], color, 0.2)
	ThreatArt._poly(ci, c, r, [
		Vector2(-0.42, -0.42), Vector2(0.42, -0.42), Vector2(0.5, 0.1), Vector2(0.26, 0.8), Vector2(-0.26, 0.8), Vector2(-0.5, 0.1),
	], color)
	for s: float in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(s * 0.22, -0.06) * r, r * 0.09, Palette.INK)
		ci.draw_circle(c + Vector2(s * 0.12, 0.6) * r, r * 0.06, Palette.INK)
	if ringed:
		ci.draw_arc(c + Vector2(0.0, 0.84) * r, r * 0.16, 0.0, PI, 8, Palette.INK, r * 0.09, true)


# The Pale Bull: the same head as a skull, with a fire on each horn.
static func _pale_bull(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	_head(ci, c + Vector2(0.0, 0.12) * r, r * 0.86, color, false)
	for s: float in [-1.0, 1.0]:
		ThreatArt._poly(ci, c, r, [Vector2(s * 0.62, -0.5), Vector2(s * 0.78, -1.0), Vector2(s * 0.94, -0.5)], color)
	ci.draw_line(c + Vector2(0.0, 0.2) * r, c + Vector2(0.0, 0.62) * r, Palette.INK, r * 0.08, true)


# The Crossing: a herd in file, three backs seen from above, running one way.
static func _crossing(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	for k in 3:
		var at := c + Vector2(0.0, (float(k) - 1.0) * 0.56) * r
		ThreatArt._ellipse(ci, at, r * 0.62, r * 0.2, color)
		ThreatArt._poly(ci, at, r, [Vector2(0.5, -0.2), Vector2(0.92, 0.0), Vector2(0.5, 0.2)], color)


# A Drover: its flare, burning.
static func _drover(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_line(c + Vector2(-0.4, 0.85) * r, c + Vector2(0.1, -0.1) * r, color, r * 0.16, true)
	ci.draw_circle(c + Vector2(0.18, -0.3) * r, r * 0.3, color)
	for k in 6:
		var a := float(k) / 6.0 * TAU + 0.3
		ci.draw_line(c + (Vector2(0.18, -0.3) + Vector2.from_angle(a) * 0.42) * r, c + (Vector2(0.18, -0.3) + Vector2.from_angle(a) * 0.68) * r, color, r * 0.11, true)


# A Roper: the loop and the line.
static func _roper(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_arc(c + Vector2(0.12, -0.22) * r, r * 0.5, 0.0, TAU, 20, color, r * 0.16, true)
	ThreatArt._strokes(ci, c, r, [Vector2(-0.24, 0.14), Vector2(-0.5, 0.5), Vector2(-0.2, 0.9)], color, 0.16)


# A Strider: long legs under a small body.
static func _flock(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ThreatArt._ellipse(ci, c + Vector2(-0.05, -0.2) * r, r * 0.46, r * 0.3, color)
	ThreatArt._strokes(ci, c, r, [Vector2(0.3, -0.3), Vector2(0.56, -0.74), Vector2(0.82, -0.66)], color, 0.14)
	for s: float in [-1.0, 1.0]:
		ThreatArt._strokes(ci, c, r, [Vector2(s * 0.14, 0.0), Vector2(s * 0.3, 0.45), Vector2(s * 0.12, 0.9)], color, 0.13)
