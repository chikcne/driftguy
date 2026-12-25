class_name UrbanMasonry
extends RefCounted

# Builds the city's blocks: one mesh for each UrbanPlan.Slab, a wall with
# shopfronts and a flat dark roof with a number painted on it. The ground
# rolls a few metres under the city, so walls and roof follow it: every
# corner of the mesh stands the same height over the ground below it.

const BAY := 6.4 # metres of wall to a shopfront
const RIM := 0.7
const PIER := 0.13 # of a bay

const WALLS: Array[Color] = [
	Color(0.7, 0.68, 0.64), Color(0.62, 0.61, 0.62), Color(0.66, 0.56, 0.49),
	Color(0.56, 0.58, 0.62), Color(0.72, 0.66, 0.56),
]
const SIGNS: Array[Color] = [
	Color(0.5, 0.22, 0.18), Color(0.2, 0.38, 0.42), Color(0.55, 0.45, 0.2),
	Color(0.3, 0.32, 0.36), Color(0.36, 0.42, 0.3),
]
const SHUTTER := Color(0.42, 0.43, 0.45)
const DARK := Color(0.1, 0.11, 0.14)
const BOARD := Color(0.48, 0.38, 0.27)
const PAINT := Color(0.8, 0.8, 0.77)
# The seven strokes of a digit: across the top, down the right, ...
const STROKES: Array[int] = [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f]
const DIGIT_HIGH := 12.0
const DIGIT_WIDE := 6.4
const DIGIT_BOLD := 1.7

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _mid := Vector2.ZERO # round position of the slab's middle


# The mesh of a slab whose middle is at `mid` in round coordinates, built round
# that point on the ground's zero level.
func build(slab: UrbanPlan.Slab, mid: Vector2, seed_a: int, seed_b: int, blank: bool) -> ArrayMesh:
	_verts.clear()
	_normals.clear()
	_colors.clear()
	_mid = mid
	var wall := WALLS[int(UrbanPlan.dice(seed_a, seed_b, 81) * float(WALLS.size()))]
	if blank:
		wall = Color(0.66, 0.67, 0.68)
	var outline := _outline(slab, 0.0)
	var inner := _outline(slab, RIM)
	var roof := UrbanProps.ROOF.lerp(UrbanProps.ROOF_DARK, UrbanPlan.dice(seed_a, seed_b, 82))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var run := b - a
		var length := run.length()
		if length < 0.05:
			continue
		var out := Vector2(run.y, -run.x) / length # the way the wall faces, in (x, z)
		var ia := inner[i]
		var ib := inner[(i + 1) % inner.size()]
		var bays := maxi(1, int(round(length / BAY)))
		for n in bays:
			var t0 := float(n) / float(bays)
			var t1 := float(n + 1) / float(bays)
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var h0 := _height(p0)
			var h1 := _height(p1)
			var shade := wall
			if blank:
				_strip(p0, p1, h0, h1, -1.0, 1.1, out, UrbanProps.HAZARD if n % 2 == 0 else UrbanProps.INK)
				_strip(p0, p1, h0, h1, 1.1, slab.high, out, shade)
			elif out.y < -0.3:
				# The side the camera sees: a shopfront to each bay.
				var roll := UrbanPlan.dice(seed_a * 31 + n, seed_b * 17 + i, 83)
				var front := SHUTTER if roll < 0.42 else (DARK if roll < 0.8 else BOARD)
				var pier := p0.lerp(p1, PIER)
				var hp := lerpf(h0, h1, PIER)
				_strip(p0, pier, h0, hp, -1.0, slab.high, out, shade.lightened(0.08))
				_strip(pier, p1, hp, h1, -1.0, 0.45, out, shade.darkened(0.35))
				_strip(pier, p1, hp, h1, 0.45, slab.high * 0.6, out, front)
				_strip(pier, p1, hp, h1, slab.high * 0.6, slab.high * 0.76, out, SIGNS[int(roll * 97.0) % SIGNS.size()])
				_strip(pier, p1, hp, h1, slab.high * 0.76, slab.high, out, shade)
			else:
				_strip(p0, p1, h0, h1, -1.0, slab.high * 0.6, out, shade.darkened(0.3 if n % 2 == 0 else 0.42))
				_strip(p0, p1, h0, h1, slab.high * 0.6, slab.high, out, shade)
			# The parapet: a pale line round every roof, so the edge of the
			# street is plain from above.
			_top(p0, p1, ia.lerp(ib, t0), ia.lerp(ib, t1), slab.high + 0.12, shade.lightened(0.24))
	_roof(slab, roof)
	if slab.number > 0:
		_number(slab, roof)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _height(p: Vector2) -> float:
	return DesertTerrain.ground_height(_mid.x + p.x, _mid.y + p.y)


# The slab's corners round from the south-west, about its middle.
static func _outline(slab: UrbanPlan.Slab, inset: float) -> PackedVector2Array:
	var hx := slab.hx - inset
	var hz := slab.hz - inset
	var out := PackedVector2Array()
	var trim := inset * 0.586
	var sw := maxf(0.0, slab.cut.x - trim)
	var se := maxf(0.0, slab.cut.y - trim)
	var ne := maxf(0.0, slab.cut.z - trim)
	var nw := maxf(0.0, slab.cut.w - trim)
	out.append(Vector2(-hx + sw, -hz))
	out.append(Vector2(hx - se, -hz))
	out.append(Vector2(hx, -hz + se))
	out.append(Vector2(hx, hz - ne))
	out.append(Vector2(hx - ne, hz))
	out.append(Vector2(-hx + nw, hz))
	out.append(Vector2(-hx, hz - nw))
	out.append(Vector2(-hx, -hz + sw))
	return out


func _tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	var turned := (b - a).cross(c - a).dot(normal) > 0.0 # front faces wind clockwise
	_verts.append(a)
	_verts.append(c if turned else b)
	_verts.append(b if turned else c)
	for _i in 3:
		_normals.append(normal)
		_colors.append(color)


# A stretch of wall between two heights over the ground.
func _strip(p0: Vector2, p1: Vector2, h0: float, h1: float, low: float, high: float, out: Vector2, color: Color) -> void:
	var a := Vector3(p0.x, h0 + low, -p0.y)
	var b := Vector3(p1.x, h1 + low, -p1.y)
	var c := Vector3(p1.x, h1 + high, -p1.y)
	var d := Vector3(p0.x, h0 + high, -p0.y)
	var normal := Vector3(out.x, 0.0, -out.y)
	_tri(a, b, c, normal, color)
	_tri(a, c, d, normal, color)


func _top(p0: Vector2, p1: Vector2, q1: Vector2, q0: Vector2, high: float, color: Color) -> void:
	# (q1 is inside p0 and q0 inside p1.)
	var a := Vector3(p0.x, _height(p0) + high, -p0.y)
	var b := Vector3(p1.x, _height(p1) + high, -p1.y)
	var c := Vector3(q0.x, _height(q0) + high, -q0.y)
	var d := Vector3(q1.x, _height(q1) + high, -q1.y)
	_tri(a, b, c, Vector3.UP, color)
	_tri(a, c, d, Vector3.UP, color)


func _roof(slab: UrbanPlan.Slab, color: Color) -> void:
	var hx := slab.hx - 0.3
	var hz := slab.hz - 0.3
	var rows := PackedFloat64Array()
	var count := maxi(1, int(ceil(hz * 2.0 / 9.0)))
	for n in count + 1:
		rows.append(-hz + hz * 2.0 * float(n) / float(count))
	for cut: float in [slab.cut.x, slab.cut.y]:
		if cut > 0.5:
			rows.append(-hz + cut)
	for cut: float in [slab.cut.z, slab.cut.w]:
		if cut > 0.5:
			rows.append(hz - cut)
	rows.sort()
	var columns := maxi(1, int(ceil(hx * 2.0 / 9.0)))
	var before := PackedVector3Array()
	for z in rows:
		var south := z + hz
		var north := hz - z
		var west := -hx + maxf(0.0, maxf(slab.cut.x - south, slab.cut.w - north))
		var east := hx - maxf(0.0, maxf(slab.cut.y - south, slab.cut.z - north))
		var line := PackedVector3Array()
		for n in columns + 1:
			var p := Vector2(lerpf(west, east, float(n) / float(columns)), z)
			line.append(Vector3(p.x, _height(p) + slab.high, -p.y))
		if not before.is_empty():
			for n in columns:
				_tri(before[n], before[n + 1], line[n + 1], Vector3.UP, color)
				_tri(before[n], line[n + 1], line[n], Vector3.UP, color)
		before = line


# The sector's number, twelve metres tall, upright to the camera.
func _number(slab: UrbanPlan.Slab, roof: Color) -> void:
	if slab.hx < 20.0 or slab.hz < 12.0:
		return
	var text := str(slab.number)
	var step := DIGIT_WIDE + 2.4
	var middle := -slab.hx * 0.56 if slab.tower > 0 else 0.0
	var color := roof.lerp(PAINT, 0.62)
	for n in text.length():
		var x := middle + (float(n) - float(text.length() - 1) * 0.5) * step
		var strokes := STROKES[int(text[n])]
		var w := DIGIT_WIDE * 0.5
		var h := DIGIT_HIGH * 0.5
		var b := DIGIT_BOLD
		var gap := 0.22 # the bridges of a stencil
		var bars: Array[Rect2] = [
			Rect2(x - w + b, h - b, w * 2.0 - b * 2.0, b),
			Rect2(x + w - b, gap, b, h - gap),
			Rect2(x + w - b, -h, b, h - gap),
			Rect2(x - w + b, -h, w * 2.0 - b * 2.0, b),
			Rect2(x - w, -h, b, h - gap),
			Rect2(x - w, gap, b, h - gap),
			Rect2(x - w + b, -b * 0.5, w * 2.0 - b * 2.0, b),
		]
		for bar in 7:
			if strokes & (1 << bar):
				_painted(bars[bar], slab.high + 0.3, color)


func _painted(bar: Rect2, high: float, color: Color) -> void:
	var a := bar.position
	var c := bar.end
	var corners: Array[Vector2] = [a, Vector2(c.x, a.y), c, Vector2(a.x, c.y)]
	var up := PackedVector3Array()
	for p in corners:
		up.append(Vector3(p.x, _height(p) + high, -p.y))
	_tri(up[0], up[1], up[2], Vector3.UP, color)
	_tri(up[0], up[2], up[3], Vector3.UP, color)
