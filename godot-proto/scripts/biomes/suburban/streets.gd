class_name SuburbStreets
extends RefCounted

# Street questions the Watch ask: which road a point is on, which way to turn
# for somewhere else, and where to put a raider so that it arrives by road.
# The grid is regular, so each is arithmetic. Points are in SuburbPlan's own
# coordinates (bx, bz) unless a name says otherwise.

const ON_ROAD := 9.0 # within this of a centre line counts as being on that road
const JUNCTION_LEAD := 85.0 # a side-street ambush goes in when the car is this far short of the junction
const AMBUSH_BACK := 42.0 # metres down the avenue it starts from
const AMBUSH_WAIT := 9.0 # seconds an ambush is held for a car that has not come
const FILE_GAP := 2.6
const VIEW_PAD := 7.0

# How far from a street the back yards begin: level with the middle of a house.
const YARD_DEPTH := 17.5


static func nearest_avenue(bx: float) -> int:
	return int(round((bx - SuburbPlan.GRID_FROM) / SuburbPlan.BLOCK_X))


static func nearest_street(bz: float) -> int:
	return int(round(bz / SuburbPlan.BLOCK_Z))


# How far a point is from the centre line of the nearest street (x) and of
# the nearest avenue (y).
static func off_roads(bx: float, bz: float) -> Vector2:
	return Vector2(
		absf(bz - float(nearest_street(bz)) * SuburbPlan.BLOCK_Z),
		absf(bx - SuburbPlan.avenue_bx(nearest_avenue(bx))),
	)


# Where to drive now to get back to a road from in among the houses, or
# Vector2.INF on a road or beside one. In front of a row that is the street; from
# the yards behind it, the alley and along it to an avenue, since the gaps in the
# row may be filled. Biome-local, like all here.
static func way_out(bx: float, bz: float) -> Vector2:
	var off := off_roads(bx, bz)
	if not SuburbPlan.in_grid(bx) or off.x <= SuburbPlan.EDGE + 3.0 or off.y <= SuburbPlan.EDGE + 3.0:
		return Vector2.INF
	if off.x < YARD_DEPTH:
		return Vector2(bx, float(nearest_street(bz)) * SuburbPlan.BLOCK_Z)
	var i := int(floor((bx - SuburbPlan.GRID_FROM) / SuburbPlan.BLOCK_X))
	var j := int(floor(bz / SuburbPlan.BLOCK_Z))
	var alley := float(j) * SuburbPlan.BLOCK_Z + SuburbPlan.EDGE + SuburbPlan.ALLEY_V
	var side := -1.0 if bx < SuburbPlan.avenue_bx(i) + SuburbPlan.BLOCK_X * 0.5 else 1.0
	var ruin := SuburbPlan.alley_ruin_bx(i, j)
	if is_finite(ruin) and (ruin - bx) * side > 0.0:
		side = -side
	if absf(bz - alley) > SuburbPlan.ALLEY_HALF + 1.0:
		return Vector2(bx + side * 5.0, alley)
	return Vector2(SuburbPlan.avenue_bx(i if side < 0.0 else i + 1), alley)


# Where to drive now to get from one point to another by road: straight there
# when both are on one road, and otherwise the junction to turn at.
static func steer_point(from: Vector2, to: Vector2) -> Vector2:
	if not SuburbPlan.in_grid(from.x) or not SuburbPlan.in_grid(to.x):
		return to
	var street := nearest_street(from.y)
	var avenue := nearest_avenue(from.x)
	var off := off_roads(from.x, from.y)
	var street_bz := float(street) * SuburbPlan.BLOCK_Z
	var avenue_bx := SuburbPlan.avenue_bx(avenue)
	if off.x <= ON_ROAD and absf(to.y - street_bz) < 16.0:
		return to
	if off.y <= ON_ROAD and absf(to.x - avenue_bx) < 16.0:
		return to
	if off.x <= ON_ROAD and off.y <= ON_ROAD:
		# In a junction: take whichever road gains more.
		if absf(to.x - from.x) > absf(to.y - from.y):
			return Vector2(avenue_bx + signf(to.x - from.x) * SuburbPlan.BLOCK_X * 0.4, street_bz)
		return Vector2(avenue_bx, street_bz + signf(to.y - from.y) * SuburbPlan.BLOCK_Z * 0.4)
	if off.x <= off.y:
		# On a street: to the junction with the avenue the target is nearest,
		# and never back past the target.
		var turn := SuburbPlan.avenue_bx(nearest_avenue(to.x))
		if absf(turn - from.x) < 1.0:
			turn += SuburbPlan.BLOCK_X
		return Vector2(turn, street_bz)
	return Vector2(avenue_bx, float(nearest_street(to.y)) * SuburbPlan.BLOCK_Z)


# --- spawn points ----------------------------------------------------------------

# Biome.place_spawn() for the whole zone: on the road, whatever the ring said.
static func place(x: float, z: float, role: String, kind: String, ctx: BiomeContext) -> Variant:
	var at := SuburbPlan.local(x, z)
	var car := SuburbPlan.local(ctx.car.x, ctx.car.z)
	if at.x < SuburbPlan.HIGHWAY_FROM * 0.5 or at.x > SuburbPlan.GRID_TO + 300.0:
		return Vector2(x, z)
	if at.x < SuburbPlan.GRID_FROM - 20.0:
		return _on_highway(at, car, role, kind, ctx)
	return _on_grid(at, car, ctx)


static func _on_highway(at: Vector2, car: Vector2, role: String, kind: String, ctx: BiomeContext) -> Variant:
	var road_bz := SuburbPlan.path_bz(at.x)
	if absf(car.y - SuburbPlan.path_bz(car.x)) > 90.0:
		return SuburbPlan.world(at.x, at.y) # the car is off across country
	var half := SuburbPlan.HIGHWAY_HALF - 1.5 if at.x < SuburbPlan.EXIT_AT else SuburbPlan.PARKWAY_HALF - 1.0
	# Cars quick enough to catch a car flat out come up the lanes behind it.
	if (role == "any" and kind == "cruiser" and randf() < 0.6) or role == "behind":
		at.x = car.x - signf(ctx.car.vx if absf(ctx.car.vx) > 2.0 else 1.0) * randf_range(95.0, 120.0)
		road_bz = SuburbPlan.path_bz(at.x)
	elif role == "any" and randf() < 0.3:
		half += 14.0 # out on the verge
	var bz := road_bz + randf_range(-half, half)
	var spot := SuburbPlan.world(at.x, bz)
	if SimMath.view_active and ctx.in_view(spot.x, spot.y, VIEW_PAD):
		return null
	return Vector3(spot.x, spot.y, PI * 0.5 if car.x > at.x else -PI * 0.5)


static func _on_grid(at: Vector2, car: Vector2, ctx: BiomeContext) -> Variant:
	var road := SuburbPlan.to_road(at.x, at.y, car.x, car.y)
	var bx := road.x
	var bz := road.y
	# Off centre, so a wave does not stack nose to tail.
	if absf(cos(road.z)) > 0.5:
		bx += randf_range(-2.6, 2.6)
	else:
		bz += randf_range(-2.6, 2.6)
	var spot := SuburbPlan.world(bx, bz)
	if SimMath.view_active and ctx.in_view(spot.x, spot.y, VIEW_PAD):
		return null
	return Vector3(spot.x, spot.y, road.z)


# --- side-street ambushes ----------------------------------------------------------

# Turns a party's warning into an ambush: it points at the next junction on
# the car's street, is let go when the car is JUNCTION_LEAD short of it, and
# the pack comes up the avenue in file. A car that is on an avenue is come at
# along the next street in the same way. Called every frame for each warning
# still counting down (BiomeSuburban.update).
static func hold_ambush(threat: EnemySystem.Threat, ctx: BiomeContext, back: float = AMBUSH_BACK, lead: float = JUNCTION_LEAD) -> void:
	var car := SuburbPlan.local(ctx.car.x, ctx.car.z)
	if not SuburbPlan.in_grid(car.x) or not SuburbPlan.in_grid(car.x + 200.0):
		return
	if not threat.has_meta("held"):
		threat.set_meta("held", 0.0)
		threat.set_meta("side", 1.0 if randf() < 0.5 else -1.0)
		threat.on_release = _file_up.bind(ctx)
		threat.column = false
		threat.spread = 0.0
	var speed := sqrt(ctx.car.vx * ctx.car.vx + ctx.car.vz * ctx.car.vz)
	if threat.countdown > 1.0:
		return
	var off := off_roads(car.x, car.y)
	var side: float = threat.get_meta("side")
	var junction := Vector2.ZERO
	var from := Vector2.ZERO
	var short := 0.0
	if off.x <= off.y or absf(ctx.car.vx) > absf(ctx.car.vz):
		var dir := 1.0 if ctx.car.vx >= 0.0 else -1.0
		var next := (car.x - SuburbPlan.GRID_FROM) / SuburbPlan.BLOCK_X
		var a := int(ceil(next + 0.5)) if dir > 0.0 else int(floor(next - 0.5))
		junction = Vector2(SuburbPlan.avenue_bx(a), float(nearest_street(car.y)) * SuburbPlan.BLOCK_Z)
		from = junction + Vector2(0.0, side * back)
		short = absf(junction.x - car.x)
	else:
		var dir := 1.0 if ctx.car.vz >= 0.0 else -1.0
		var next := car.y / SuburbPlan.BLOCK_Z
		var s := int(ceil(next + 0.5)) if dir > 0.0 else int(floor(next - 0.5))
		junction = Vector2(SuburbPlan.avenue_bx(nearest_avenue(car.x)), float(s) * SuburbPlan.BLOCK_Z)
		from = junction + Vector2(side * maxf(back, 72.0), 0.0)
		short = absf(junction.y - car.y)
	var spot := SuburbPlan.world(from.x, from.y)
	threat.at = spot
	threat.set_meta("run", atan2(junction.x - from.x, junction.y - from.y))
	threat.bearing = atan2(spot.x - ctx.car.x, spot.y - ctx.car.z)
	var held: float = threat.get_meta("held") + ctx.dt
	threat.set_meta("held", held)
	var due := short <= maxf(lead, 30.0) and speed > 8.0 and not (SimMath.view_active and ctx.in_view(spot.x, spot.y, 2.0))
	if not due and held < AMBUSH_WAIT:
		threat.countdown = maxf(threat.countdown, 0.12)


# The pack stands in file down the road it comes by, two abreast.
static func _file_up(threat: EnemySystem.Threat, ctx: BiomeContext) -> void:
	if not threat.has_meta("run") or not threat.at.is_finite():
		return
	var run: float = threat.get_meta("run")
	var abreast: int = threat.get_meta("abreast", 2)
	var fx := sin(run)
	var fz := cos(run)
	for n in threat.members.size():
		var e := threat.members[n]
		@warning_ignore("integer_division")
		var back := float(n / abreast) * FILE_GAP * (1.4 if abreast > 2 else 1.0)
		var across := (float(n % abreast) - float(abreast - 1) * 0.5) * 2.4
		e.x = threat.at.x - fx * back + fz * across
		e.z = threat.at.y - fz * back - fx * across
		e.heading = run
		e.vx = fx * e.spec.speed * 0.8
		e.vz = fz * e.spec.speed * 0.8
	ctx.enemies._grid_valid = false
