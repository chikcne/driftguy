class_name StreetGrid
extends RefCounted

# Questions about a rectangular street grid, as pure functions of position.
# `grid` is what Biome.streets() returns: (block along X, block along Z, half
# the width of a road with its verges). `origin` is a point two roads cross
# at (Biome.street_origin()). Avenues run north-south, one every grid.x
# metres of X; streets run east-west, one every grid.y metres of Z.


# (metres east of the nearest avenue's centre line, metres north of the
# nearest street's), each within half a block either way.
static func from_roads(grid: Vector3, origin: Vector2, x: float, z: float) -> Vector2:
	return Vector2(
		(fposmod((x - origin.x) / grid.x + 0.5, 1.0) - 0.5) * grid.x,
		(fposmod((z - origin.y) / grid.y + 0.5, 1.0) - 0.5) * grid.y,
	)


# True inside a block: off every road by more than `inset`.
static func in_block(grid: Vector3, origin: Vector2, x: float, z: float, inset: float = 0.0) -> bool:
	var off := from_roads(grid, origin, x, z)
	return absf(off.x) > grid.z + inset and absf(off.y) > grid.z + inset


# The road a point is on or nearest to: (1 for an avenue or 0 for a street,
# which one counting from the origin, metres along it from the origin).
static func road_at(grid: Vector3, origin: Vector2, x: float, z: float) -> Vector3:
	var off := from_roads(grid, origin, x, z)
	if absf(off.x) <= absf(off.y):
		return Vector3(1.0, roundf((x - origin.x) / grid.x), z - origin.y)
	return Vector3(0.0, roundf((z - origin.y) / grid.y), x - origin.x)


# The nearest point on a road's centre line.
static func to_road(grid: Vector3, origin: Vector2, x: float, z: float) -> Vector2:
	var off := from_roads(grid, origin, x, z)
	if absf(off.x) <= absf(off.y):
		return Vector2(x - off.x, z)
	return Vector2(x, z - off.y)


# The heading (0 north, PI/2 east) along the road a point is on that is
# nearest to `heading`.
static func heading_along(grid: Vector3, origin: Vector2, x: float, z: float, heading: float) -> float:
	var on := road_at(grid, origin, x, z)
	if on.x > 0.5:
		return 0.0 if cos(heading) >= 0.0 else PI
	return PI * 0.5 if sin(heading) >= 0.0 else -PI * 0.5
