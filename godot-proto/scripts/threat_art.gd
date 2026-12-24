class_name ThreatArt
extends RefCounted

# Small crisp vector symbols for the border threat arrows, one per
# EnemySystem.Threat.kind. Drawn at radius `r` around `c` in `color` with
# Palette.INK cutouts and Palette.PAPER highlights, matching UpgradeArt.


static func _poly(ci: CanvasItem, c: Vector2, r: float, points: Array, color: Color) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in points:
		pts.append(c + p * r)
	ci.draw_colored_polygon(pts, color)


static func _strokes(ci: CanvasItem, c: Vector2, r: float, points: Array, color: Color, width := 0.18) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in points:
		pts.append(c + p * r)
	ci.draw_polyline(pts, color, r * width, true)


static func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, color: Color, segs := 16) -> void:
	var pts := PackedVector2Array()
	for i in segs:
		var a := float(i) * TAU / float(segs)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)


static func _hexagon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(c + Vector2.from_angle(float(i) * PI / 3.0) * r)
	ci.draw_colored_polygon(pts, color)


# Emblems a biome has added: name -> Callable(ci, centre, radius, colour).
static var custom := {}


# Adds an emblem, or replaces a stock one. `draw` is called as
# draw(ci: CanvasItem, centre: Vector2, radius: float, colour: Color) and
# paints with ci.draw_circle(), draw_colored_polygon() and the rest: keep to
# the circle of `radius` round `centre`. Call it from Biome.raiders().
static func register(name: String, draw: Callable) -> void:
	custom[name] = draw


static func emblem(ci: CanvasItem, kind: String, c: Vector2, r: float, color: Color) -> void:
	if custom.has(kind):
		custom[kind].call(ci, c, r, color)
		return
	var ink := Palette.INK
	var paper := Palette.PAPER
	match kind:
		"party":
			# Raider skull: cranium + jaw with dark eyes, nose and teeth slits.
			ci.draw_circle(c + Vector2(0.0, -0.22) * r, r * 0.68, color)
			_poly(ci, c, r, [
				Vector2(-0.54, 0.04), Vector2(0.54, 0.04),
				Vector2(0.42, 0.78), Vector2(-0.42, 0.78),
			], color)
			ci.draw_circle(c + Vector2(-0.26, -0.14) * r, r * 0.19, ink)
			ci.draw_circle(c + Vector2(0.26, -0.14) * r, r * 0.19, ink)
			_poly(ci, c, r, [Vector2(0.0, 0.06), Vector2(-0.12, 0.30), Vector2(0.12, 0.30)], ink)
			for x: float in [-0.20, 0.0, 0.20]:
				ci.draw_line(c + Vector2(x, 0.48) * r, c + Vector2(x, 0.80) * r, ink, r * 0.11, true)
		"fire":
			# Flickering flame with bright inner core.
			_poly(ci, c, r, [
				Vector2(0.04, -0.98), Vector2(0.42, -0.36), Vector2(0.70, 0.10),
				Vector2(0.56, 0.64), Vector2(0.20, 0.92), Vector2(-0.22, 0.92),
				Vector2(-0.58, 0.62), Vector2(-0.68, 0.08), Vector2(-0.40, -0.28),
				Vector2(-0.22, 0.02),
			], color)
			_poly(ci, c, r, [
				Vector2(0.02, -0.22), Vector2(0.28, 0.22), Vector2(0.24, 0.64),
				Vector2(0.0, 0.78), Vector2(-0.24, 0.64), Vector2(-0.28, 0.22),
			], paper)
		"pursuit":
			# High-speed interceptor lightning bolt.
			_poly(ci, c, r, [Vector2(0.24, -0.98), Vector2(-0.62, 0.12), Vector2(0.12, 0.12)], color)
			_poly(ci, c, r, [Vector2(-0.24, 0.98), Vector2(0.62, -0.12), Vector2(-0.12, -0.12)], color)
		"boss":
			# War Rig: armored cab, twin smokestacks, slatted grille, spiked bullbar.
			ci.draw_rect(Rect2(c + Vector2(-0.82, -0.92) * r, Vector2(0.22, 0.72) * r), color)
			ci.draw_rect(Rect2(c + Vector2(0.60, -0.92) * r, Vector2(0.22, 0.72) * r), color)
			_poly(ci, c, r, [
				Vector2(-0.56, -0.82), Vector2(0.56, -0.82),
				Vector2(0.68, -0.20), Vector2(-0.68, -0.20),
			], color)
			ci.draw_rect(Rect2(c + Vector2(-0.46, -0.66) * r, Vector2(0.92, 0.28) * r), ink)
			ci.draw_rect(Rect2(c + Vector2(-0.05, -0.68) * r, Vector2(0.10, 0.32) * r), color)
			ci.draw_rect(Rect2(c + Vector2(-0.86, -0.22) * r, Vector2(1.72, 0.82) * r), color)
			for x: float in [-0.24, 0.0, 0.24]:
				ci.draw_line(c + Vector2(x, -0.06) * r, c + Vector2(x, 0.46) * r, ink, r * 0.11, true)
			ci.draw_circle(c + Vector2(-0.62, 0.18) * r, r * 0.15, paper)
			ci.draw_circle(c + Vector2(0.62, 0.18) * r, r * 0.15, paper)
			for x: float in [-0.54, 0.0, 0.54]:
				_poly(ci, c, r, [Vector2(x - 0.18, 0.58), Vector2(x + 0.18, 0.58), Vector2(x, 0.94)], color)
		"train":
			# War Train: locomotive front with smokestack, headlamp, cowcatcher and rails.
			ci.draw_line(c + Vector2(-0.42, 0.54) * r, c + Vector2(-0.86, 0.96) * r, color, r * 0.14, true)
			ci.draw_line(c + Vector2(0.42, 0.54) * r, c + Vector2(0.86, 0.96) * r, color, r * 0.14, true)
			ci.draw_line(c + Vector2(-0.68, 0.82) * r, c + Vector2(0.68, 0.82) * r, color, r * 0.10, true)
			_poly(ci, c, r, [
				Vector2(-0.24, -0.96), Vector2(0.24, -0.96),
				Vector2(0.14, -0.50), Vector2(-0.14, -0.50),
			], color)
			ci.draw_rect(Rect2(c + Vector2(-0.64, -0.44) * r, Vector2(1.28, 0.68) * r), color)
			ci.draw_circle(c + Vector2(0.0, -0.06) * r, r * 0.56, color)
			ci.draw_arc(c + Vector2(0.0, -0.06) * r, r * 0.54, 0.0, TAU, 24, ink, r * 0.10, true)
			ci.draw_circle(c + Vector2(0.0, -0.14) * r, r * 0.22, paper)
			_poly(ci, c, r, [
				Vector2(-0.60, 0.28), Vector2(0.60, 0.28),
				Vector2(0.76, 0.66), Vector2(-0.76, 0.66),
			], color)
			for x: float in [-0.28, 0.0, 0.28]:
				ci.draw_line(c + Vector2(x, 0.34) * r, c + Vector2(x * 1.15, 0.62) * r, ink, r * 0.10, true)
		"hoarder":
			# Scrap Hauler: bold scrap hex-nut with a bright 4-point treasure glint.
			var nut_c := c + Vector2(-0.14, 0.14) * r
			_hexagon(ci, nut_c, r * 0.74, color)
			ci.draw_circle(nut_c, r * 0.28, ink)
			var glint_c := c + Vector2(0.56, -0.54) * r
			_poly(ci, glint_c, r * 0.44, [
				Vector2(0.0, -1.0), Vector2(0.24, -0.24), Vector2(1.0, 0.0),
				Vector2(0.24, 0.24), Vector2(0.0, 1.0), Vector2(-0.24, 0.24),
				Vector2(-1.0, 0.0), Vector2(-0.24, -0.24),
			], paper)
		"drummer":
			# War Drummer: Doof-Wagon horn speaker blasting curved sound waves.
			ci.draw_rect(Rect2(c + Vector2(-0.92, -0.30) * r, Vector2(0.36, 0.60) * r), color)
			_poly(ci, c, r, [
				Vector2(-0.58, -0.30), Vector2(0.14, -0.78),
				Vector2(0.14, 0.78), Vector2(-0.58, 0.30),
			], color)
			ci.draw_line(c + Vector2(0.06, -0.50) * r, c + Vector2(0.06, 0.50) * r, ink, r * 0.12, true)
			ci.draw_arc(c + Vector2(0.10, 0.0) * r, r * 0.44, -0.85, 0.85, 14, paper, r * 0.15, true)
			ci.draw_arc(c + Vector2(0.10, 0.0) * r, r * 0.80, -0.92, 0.92, 16, color, r * 0.15, true)
		"carrier":
			# Bike Carrier: armored launch bay ejecting twin mini-bikes.
			ci.draw_rect(Rect2(c + Vector2(-0.92, -0.68) * r, Vector2(0.40, 1.36) * r), color)
			ci.draw_rect(Rect2(c + Vector2(-0.56, -0.68) * r, Vector2(0.72, 0.30) * r), color)
			ci.draw_rect(Rect2(c + Vector2(-0.56, 0.38) * r, Vector2(0.72, 0.30) * r), color)
			ci.draw_circle(c + Vector2(-0.66, 0.82) * r, r * 0.16, color)
			ci.draw_circle(c + Vector2(-0.10, 0.82) * r, r * 0.16, color)
			_poly(ci, c, r, [Vector2(0.18, -0.46), Vector2(0.90, -0.22), Vector2(0.18, 0.02)], paper)
			_poly(ci, c, r, [Vector2(0.18, 0.04), Vector2(0.90, 0.28), Vector2(0.18, 0.52)], paper)
		"herd":
			# Dromedary: single-hump desert camel silhouette.
			ci.draw_circle(c + Vector2(-0.14, -0.24) * r, r * 0.38, color)
			_poly(ci, c, r, [
				Vector2(-0.64, -0.14), Vector2(0.34, -0.14),
				Vector2(0.28, 0.28), Vector2(-0.62, 0.26),
			], color)
			_strokes(ci, c, r, [
				Vector2(0.20, 0.06), Vector2(0.48, 0.12),
				Vector2(0.64, -0.28), Vector2(0.72, -0.58),
			], color, 0.24)
			_poly(ci, c, r, [
				Vector2(0.56, -0.72), Vector2(0.96, -0.58),
				Vector2(0.94, -0.42), Vector2(0.62, -0.44),
			], color)
			ci.draw_line(c + Vector2(-0.60, 0.02) * r, c + Vector2(-0.84, 0.32) * r, color, r * 0.11, true)
			ci.draw_line(c + Vector2(-0.54, 0.20) * r, c + Vector2(-0.64, 0.86) * r, color, r * 0.13, true)
			ci.draw_line(c + Vector2(-0.34, 0.22) * r, c + Vector2(-0.30, 0.86) * r, color, r * 0.13, true)
			ci.draw_line(c + Vector2(0.06, 0.22) * r, c + Vector2(0.02, 0.86) * r, color, r * 0.13, true)
			ci.draw_line(c + Vector2(0.24, 0.22) * r, c + Vector2(0.34, 0.86) * r, color, r * 0.13, true)
		"worm":
			# Sandworm: arched segmented body rising from sand with open fanged mouth.
			_strokes(ci, c, r, [
				Vector2(-0.66, 0.78), Vector2(-0.74, 0.22), Vector2(-0.56, -0.34),
				Vector2(-0.14, -0.66), Vector2(0.32, -0.52), Vector2(0.56, -0.10),
			], color, 0.44)
			ci.draw_line(c + Vector2(-0.88, 0.18) * r, c + Vector2(-0.48, 0.12) * r, ink, r * 0.10, true)
			ci.draw_line(c + Vector2(-0.64, -0.46) * r, c + Vector2(-0.32, -0.22) * r, ink, r * 0.10, true)
			ci.draw_line(c + Vector2(0.02, -0.82) * r, c + Vector2(-0.04, -0.44) * r, ink, r * 0.10, true)
			var maw := c + Vector2(0.60, 0.0) * r
			ci.draw_circle(maw, r * 0.34, color)
			ci.draw_circle(maw, r * 0.21, ink)
			for i in 4:
				var a := float(i) * PI * 0.5 + PI * 0.25
				var d := Vector2.from_angle(a)
				var t := Vector2(-d.y, d.x)
				ci.draw_colored_polygon(PackedVector2Array([
					maw + (d * 0.23 + t * 0.08) * r,
					maw + (d * 0.23 - t * 0.08) * r,
					maw + d * 0.06 * r,
				]), paper)
			ci.draw_line(c + Vector2(-0.92, 0.84) * r, c + Vector2(0.24, 0.84) * r, color, r * 0.13, true)
		"elder":
			# Elder Worm: giant front-facing fanged maw topped with a 3-point crown.
			ci.draw_rect(Rect2(c + Vector2(-0.52, -0.72) * r, Vector2(1.04, 0.22) * r), color)
			_poly(ci, c, r, [Vector2(-0.52, -0.70), Vector2(-0.44, -1.00), Vector2(-0.18, -0.70)], color)
			_poly(ci, c, r, [Vector2(-0.20, -0.70), Vector2(0.0, -1.04), Vector2(0.20, -0.70)], color)
			_poly(ci, c, r, [Vector2(0.18, -0.70), Vector2(0.44, -1.00), Vector2(0.52, -0.70)], color)
			var maw := c + Vector2(0.0, 0.22) * r
			ci.draw_circle(maw, r * 0.72, color)
			ci.draw_circle(maw, r * 0.48, ink)
			for i in 6:
				var a := float(i) * TAU / 6.0
				var d := Vector2.from_angle(a)
				var t := Vector2(-d.y, d.x)
				ci.draw_colored_polygon(PackedVector2Array([
					maw + (d * 0.52 + t * 0.13) * r,
					maw + (d * 0.52 - t * 0.13) * r,
					maw + d * 0.18 * r,
				]), paper)
		"swarm":
			# Scarab Swarm: top-down armored beetle with 6 legs and mandibles.
			for s: float in [-1.0, 1.0]:
				ci.draw_line(c + Vector2(s * 0.34, -0.22) * r, c + Vector2(s * 0.80, -0.44) * r, color, r * 0.13, true)
				ci.draw_line(c + Vector2(s * 0.46, 0.08) * r, c + Vector2(s * 0.90, 0.08) * r, color, r * 0.13, true)
				ci.draw_line(c + Vector2(s * 0.40, 0.40) * r, c + Vector2(s * 0.82, 0.68) * r, color, r * 0.13, true)
				_strokes(ci, c, r, [
					Vector2(s * 0.16, -0.62), Vector2(s * 0.32, -0.88), Vector2(s * 0.12, -0.96),
				], color, 0.13)
			_ellipse(ci, c + Vector2(0.0, 0.16) * r, r * 0.50, r * 0.64, color)
			ci.draw_circle(c + Vector2(0.0, -0.46) * r, r * 0.28, color)
			ci.draw_line(c + Vector2(0.0, -0.18) * r, c + Vector2(0.0, 0.78) * r, ink, r * 0.10, true)
			ci.draw_line(c + Vector2(-0.46, -0.18) * r, c + Vector2(0.46, -0.18) * r, ink, r * 0.10, true)
		"nemesis", "final":
			# The nemesis: a horned skull under a crown of three spikes. The
			# final boss wears the same mark.
			_poly(ci, c, r, [
				Vector2(-0.62, -0.50), Vector2(-0.94, -0.98), Vector2(-0.30, -0.66),
			], color)
			_poly(ci, c, r, [
				Vector2(0.62, -0.50), Vector2(0.94, -0.98), Vector2(0.30, -0.66),
			], color)
			_poly(ci, c, r, [Vector2(-0.16, -0.70), Vector2(0.0, -1.0), Vector2(0.16, -0.70)], color)
			ci.draw_circle(c + Vector2(0.0, -0.12) * r, r * 0.64, color)
			_poly(ci, c, r, [
				Vector2(-0.46, 0.10), Vector2(0.46, 0.10),
				Vector2(0.34, 0.86), Vector2(-0.34, 0.86),
			], color)
			_poly(ci, c, r, [Vector2(-0.46, -0.24), Vector2(-0.10, -0.10), Vector2(-0.30, 0.10)], ink)
			_poly(ci, c, r, [Vector2(0.46, -0.24), Vector2(0.10, -0.10), Vector2(0.30, 0.10)], ink)
			for x: float in [-0.18, 0.0, 0.18]:
				ci.draw_line(c + Vector2(x, 0.52) * r, c + Vector2(x, 0.88) * r, ink, r * 0.10, true)
		"hazard":
			# Something in the world, not a raider: a warning triangle.
			_poly(ci, c, r, [Vector2(0.0, -0.92), Vector2(0.92, 0.72), Vector2(-0.92, 0.72)], color)
			ci.draw_line(c + Vector2(0.0, -0.42) * r, c + Vector2(0.0, 0.18) * r, ink, r * 0.20, true)
			ci.draw_circle(c + Vector2(0.0, 0.46) * r, r * 0.12, ink)
		_:
			# Fallback warning diamond.
			_poly(ci, c, r, [Vector2(0.0, -0.85), Vector2(0.85, 0.0), Vector2(0.0, 0.85), Vector2(-0.85, 0.0)], color)
