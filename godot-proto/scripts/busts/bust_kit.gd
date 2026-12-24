class_name BustKit
extends RefCounted

# Builds the meshes of a keeper's bust (KeeperBust): flat-shaded and
# vertex-coloured like everything ModelKit makes, but out of the shapes a head
# needs: skins stretched over rings, tubes along a path, and marks laid on a
# surface already built. Positions are in metres in Godot's own axes: +Y up,
# +Z toward the viewer, +X to the viewer's right, which is the keeper's left.
#
# Each facet's colour wanders a little from the one asked for (`dabs`), so a
# skin of one colour reads as planes of paint and not as plastic.

const DAB_VALUE := 0.07
const DAB_WARMTH := 0.035
const RAY_REACH := 4.0

var dabs := 1.0

var _st := SurfaceTool.new()
var _corners := PackedVector3Array() # every triangle so far, for hit()
var _has_parts := false


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func is_empty() -> bool:
	return not _has_parts


func build() -> ArrayMesh:
	assert(_has_parts, "BustKit.build() called with no parts")
	return _st.commit()


# One facet. `out` is any direction that leaves the solid through it; the
# corners are put in the order that makes the facet face that way.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, out := Vector3.ZERO) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-16:
		return
	normal = normal.normalized()
	if out != Vector3.ZERO and normal.dot(out) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	_st.set_normal(normal)
	_st.set_color(_dabbed(color, (a + b + c) / 3.0))
	_st.add_vertex(a)
	_st.add_vertex(b)
	_st.add_vertex(c)
	_corners.append(a)
	_corners.append(b)
	_corners.append(c)
	_has_parts = true


# Four corners in order round the facet, split along the shorter diagonal.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, out := Vector3.ZERO) -> void:
	if a.distance_squared_to(c) <= b.distance_squared_to(d):
		tri(a, b, c, color, out)
		tri(a, c, d, color, out)
	else:
		tri(a, b, d, color, out)
		tri(b, c, d, color, out)


# A skin over a stack of rings, each with the same number of points in the
# same order. `color` is a Color, or a Callable that takes the middle of a
# facet and returns one. `closed` joins each ring's last point to its first.
func loft(rings: Array[PackedVector3Array], color: Variant, closed: bool = true) -> void:
	for i in rings.size() - 1:
		var lower := rings[i]
		var upper := rings[i + 1]
		var inside := (_middle(lower) + _middle(upper)) * 0.5
		var count := lower.size()
		for j in (count if closed else count - 1):
			var k := (j + 1) % count
			var centre := (lower[j] + lower[k] + upper[j] + upper[k]) * 0.25
			quad(lower[j], lower[k], upper[k], upper[j], _color_at(color, centre), centre - inside)


# Closes a ring with a fan of facets to `apex`.
func cap(ring: PackedVector3Array, apex: Vector3, color: Variant) -> void:
	var inside := _middle(ring)
	for j in ring.size():
		var k := (j + 1) % ring.size()
		var centre := (ring[j] + ring[k] + apex) / 3.0
		tri(ring[j], ring[k], apex, _color_at(color, centre), (centre - inside) + (apex - inside) * 2.0)


# A tube along `path`. `radii` is one Vector2 for the whole tube or one for
# each point of the path: x is the half width across `up`, y the half height
# along it. A ribbon is a tube with one of them small.
func tube(path: PackedVector3Array, radii: Variant, sides: int, color: Variant, up := Vector3.UP, capped: bool = true) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := up.cross(along)
		across = across.normalized() if across.length_squared() > 1e-8 else along.cross(Vector3.RIGHT).normalized()
		var rise := along.cross(across).normalized()
		var radius: Vector2 = radii[i] if radii is Array else radii
		var ring := PackedVector3Array()
		for s in sides:
			var turn := TAU * (float(s) + 0.5) / float(sides)
			ring.append(path[i] + across * cos(turn) * radius.x + rise * sin(turn) * radius.y)
		rings.append(ring)
	loft(rings, color)
	if capped:
		cap(rings[0], path[0], color)
		cap(rings[rings.size() - 1], path[path.size() - 1], color)


# A lump: a ball of facets, shaped and placed by `xform`, its corners pushed in
# and out by up to `roughness` of its radius.
func blob(xform: Transform3D, color: Color, roughness: float = 0.0, seed_val: int = 1, detail: int = 1) -> void:
	var corners := ModelKit.icosphere(1.0, detail)
	for i in corners.size():
		var v := corners[i]
		var key := (int(round(v.x * 1000.0)) * 73856093) ^ (int(round(v.y * 1000.0)) * 19349663) ^ (int(round(v.z * 1000.0)) * 83492791)
		corners[i] = xform * (v * (1.0 + (SimMath.hash2(key & 0xFFFFFFFF, seed_val) * 2.0 - 1.0) * roughness))
	for t in corners.size() / 3:
		var centre := (corners[t * 3] + corners[t * 3 + 1] + corners[t * 3 + 2]) / 3.0
		tri(corners[t * 3], corners[t * 3 + 1], corners[t * 3 + 2], color, centre - xform.origin)


# A flat shape with its corners in order, facing `out`. It need not be convex.
func patch(outline: PackedVector3Array, color: Color, out: Vector3) -> void:
	var across := out.cross(Vector3.UP)
	across = across.normalized() if across.length_squared() > 1e-8 else Vector3.RIGHT
	var rise := across.cross(out).normalized()
	var flat := PackedVector2Array()
	for point in outline:
		flat.append(Vector2(point.dot(across), point.dot(rise)))
	var corners := Geometry2D.triangulate_polygon(flat)
	for t in corners.size() / 3:
		tri(outline[corners[t * 3]], outline[corners[t * 3 + 1]], outline[corners[t * 3 + 2]], color, out)


# A flat strip along `path`, lying on a surface whose normals at the path's
# points are `normals`. `width` is a float or one float for each point.
func strip(path: PackedVector3Array, normals: PackedVector3Array, width: Variant, color: Color) -> void:
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var half: float = (width[i] if width is Array else width) * 0.5
		var across := along.cross(normals[i]).normalized() * half
		left.append(path[i] - across)
		right.append(path[i] + across)
	for i in path.size() - 1:
		quad(left[i], right[i], right[i + 1], left[i + 1], color, normals[i] + normals[i + 1])


# Where a ray first meets what has been built so far: {"point", "normal"}, or
# an empty dictionary when it misses.
func hit(from: Vector3, toward: Vector3) -> Dictionary:
	var nearest := INF
	var found := {}
	toward = toward.normalized()
	for t in _corners.size() / 3:
		var a := _corners[t * 3]
		var b := _corners[t * 3 + 1]
		var c := _corners[t * 3 + 2]
		var met: Variant = Geometry3D.ray_intersects_triangle(from, toward * RAY_REACH, a, b, c)
		if met == null:
			continue
		var distance := from.distance_squared_to(met)
		if distance < nearest:
			nearest = distance
			var normal := (c - a).cross(b - a).normalized()
			found = {"point": met, "normal": normal if normal.dot(toward) < 0.0 else -normal}
	return found


# A smooth curve through `points`, with `steps` pieces between each pair.
static func curve(points: PackedVector3Array, steps: int = 4) -> PackedVector3Array:
	var smooth := PackedVector3Array()
	var last := points.size() - 1
	for i in last:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, last)]
		for s in steps:
			var t := float(s) / float(steps)
			smooth.append(points[i].cubic_interpolate(points[i + 1], before, after, t))
	smooth.append(points[last])
	return smooth


func _color_at(color: Variant, centre: Vector3) -> Color:
	return color.call(centre) if color is Callable else color


func _middle(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in ring:
		sum += point
	return sum / float(ring.size())


func _dabbed(color: Color, at: Vector3) -> Color:
	if dabs <= 0.0:
		return color
	var cell := Vector3i((at * 1500.0).round())
	var key := ((cell.x * 73856093) ^ (cell.y * 19349663) ^ (cell.z * 83492791)) & 0xFFFFFFFF
	var value := 1.0 + (SimMath.hash2(key, 5) - 0.5) * 2.0 * DAB_VALUE * dabs
	var warmth := (SimMath.hash2(key, 11) - 0.5) * 2.0 * DAB_WARMTH * dabs
	return Color(
		clampf(color.r * value * (1.0 + warmth), 0.0, 1.0),
		clampf(color.g * value, 0.0, 1.0),
		clampf(color.b * value * (1.0 - warmth * 1.6), 0.0, 1.0),
		color.a)
