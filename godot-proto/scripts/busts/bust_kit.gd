class_name BustKit
extends RefCounted

# Builds the meshes of a keeper's bust (KeeperBust): vertex-coloured like
# everything ModelKit makes, but out of the shapes a head needs: skins
# stretched over rings, tubes along a path, and marks laid on a surface
# already built. Positions are in metres in Godot's own axes: +Y up, +Z toward
# the viewer, +X to the viewer's right, which is the keeper's left.
#
# The shading is rounded over the facets (`smooth`), so the light falls across
# a cheek in one clean edge and not facet by facet.

const RAY_REACH := 1000.0 # long, or the engine takes a ray past a facet this small for one that runs along it
const WELD_PER_METRE := 50000.0 # corners closer than a fiftieth of a millimetre are one
const BUCKET_METRES := 0.012

var smooth := true

var _points := PackedVector3Array() # three corners to a facet
var _colors := PackedColorArray()
var _buckets := {} # which facets lie where, seen from the front and from the side
var _bucketed := -1


func is_empty() -> bool:
	return _points.is_empty()


func build() -> ArrayMesh:
	assert(not _points.is_empty(), "BustKit.build() called with no parts")
	var normals := PackedVector3Array()
	normals.resize(_points.size())
	var shared := {}
	for t in _points.size() / 3:
		# As long as twice the facet's area, so large facets count for more.
		var facing := (_points[t * 3 + 2] - _points[t * 3]).cross(_points[t * 3 + 1] - _points[t * 3])
		for corner in 3:
			if smooth:
				var key := _weld(_points[t * 3 + corner])
				shared[key] = shared.get(key, Vector3.ZERO) + facing
			else:
				normals[t * 3 + corner] = facing.normalized()
	if smooth:
		for i in _points.size():
			normals[i] = (shared[_weld(_points[i])] as Vector3).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# One facet. `color` is a Color, or three of them in an Array, one for each
# corner. `out` is any direction that leaves the solid through the facet; the
# corners are put in the order that makes it face that way.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Variant, out := Vector3.ZERO) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-20:
		return
	var colors: Array = color if color is Array else [color, color, color]
	if out != Vector3.ZERO and normal.dot(out) < 0.0:
		_points.append_array(PackedVector3Array([a, c, b]))
		_colors.append_array(PackedColorArray([colors[0], colors[2], colors[1]]))
	else:
		_points.append_array(PackedVector3Array([a, b, c]))
		_colors.append_array(PackedColorArray([colors[0], colors[1], colors[2]]))


# Four corners in order round the facet, split along the shorter diagonal.
# `color` is a Color, or four of them in an Array.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Variant, out := Vector3.ZERO) -> void:
	var colors: Array = color if color is Array else [color, color, color, color]
	if a.distance_squared_to(c) <= b.distance_squared_to(d):
		tri(a, b, c, [colors[0], colors[1], colors[2]], out)
		tri(a, c, d, [colors[0], colors[2], colors[3]], out)
	else:
		tri(a, b, d, [colors[0], colors[1], colors[3]], out)
		tri(b, c, d, [colors[1], colors[2], colors[3]], out)


# A skin over a stack of rings, each with the same number of points in the
# same order. `color` is a Color, or a Callable that takes a point and returns
# one. `closed` joins each ring's last point to its first.
func loft(rings: Array[PackedVector3Array], color: Variant, closed: bool = true) -> void:
	for i in rings.size() - 1:
		var lower := rings[i]
		var upper := rings[i + 1]
		var inside := (_middle(lower) + _middle(upper)) * 0.5
		var count := lower.size()
		for j in (count if closed else count - 1):
			var k := (j + 1) % count
			var centre := (lower[j] + lower[k] + upper[j] + upper[k]) * 0.25
			var colors: Variant = color
			if color is Callable:
				colors = [color.call(lower[j]), color.call(lower[k]), color.call(upper[k]), color.call(upper[j])]
			quad(lower[j], lower[k], upper[k], upper[j], colors, centre - inside)


# Closes a ring with a fan of facets to `apex`.
func cap(ring: PackedVector3Array, apex: Vector3, color: Variant) -> void:
	var inside := _middle(ring)
	for j in ring.size():
		var k := (j + 1) % ring.size()
		var centre := (ring[j] + ring[k] + apex) / 3.0
		var colors: Variant = color
		if color is Callable:
			colors = [color.call(ring[j]), color.call(ring[k]), color.call(apex)]
		tri(ring[j], ring[k], apex, colors, (centre - inside) + (apex - inside) * 2.0)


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


# A ball, shaped and placed by `xform`. `detail` is how finely it is faceted.
func blob(xform: Transform3D, color: Color, detail: int = 2) -> void:
	var corners := ModelKit.icosphere(1.0, detail)
	for t in corners.size() / 3:
		var a := xform * corners[t * 3]
		var b := xform * corners[t * 3 + 1]
		var c := xform * corners[t * 3 + 2]
		tri(a, b, c, color, (a + b + c) / 3.0 - xform.origin)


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
	toward = toward.normalized()
	var nearest := INF
	var found := {}
	for t in _facets_along(from, toward):
		var a := _points[t * 3]
		var b := _points[t * 3 + 1]
		var c := _points[t * 3 + 2]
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
	var smoothed := PackedVector3Array()
	var last := points.size() - 1
	for i in last:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, last)]
		for s in steps:
			var t := float(s) / float(steps)
			smoothed.append(points[i].cubic_interpolate(points[i + 1], before, after, t))
	smoothed.append(points[last])
	return smoothed


func _middle(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in ring:
		sum += point
	return sum / float(ring.size())


func _weld(point: Vector3) -> Vector3i:
	return Vector3i((point * WELD_PER_METRE).round())


# The facets a ray could meet. A ray straight along Z or X, which is how marks
# are laid on a face, only looks at the facets filed under where it passes.
func _facets_along(from: Vector3, toward: Vector3) -> Variant:
	var view := 0 if absf(toward.z) > 0.9999 else (1 if absf(toward.x) > 0.9999 else -1)
	if view < 0:
		return _points.size() / 3
	if _bucketed != _points.size():
		_file_facets()
	var across := from.x if view == 0 else from.z
	var cell := Vector3i(view, floori(across / BUCKET_METRES), floori(from.y / BUCKET_METRES))
	return _buckets.get(cell, [])


func _file_facets() -> void:
	_buckets.clear()
	_bucketed = _points.size()
	for t in _points.size() / 3:
		var a := _points[t * 3]
		var b := _points[t * 3 + 1]
		var c := _points[t * 3 + 2]
		var low := a.min(b).min(c)
		var high := a.max(b).max(c)
		for view in 2:
			var from := floori((low.x if view == 0 else low.z) / BUCKET_METRES)
			var to := floori((high.x if view == 0 else high.z) / BUCKET_METRES)
			for across in range(from, to + 1):
				for up in range(floori(low.y / BUCKET_METRES), floori(high.y / BUCKET_METRES) + 1):
					var cell := Vector3i(view, across, up)
					if not _buckets.has(cell):
						_buckets[cell] = []
					(_buckets[cell] as Array).append(t)
