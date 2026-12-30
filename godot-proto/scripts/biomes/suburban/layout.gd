class_name SuburbLayout
extends RefCounted

# Sets the Suburban zone down, one 64 m chunk at a time, from SuburbPlan: the
# Highway's wreckage, the Toll Plaza, the exit and the Fallen Span, the Strip,
# and the street grid with its house rows, gaps, alleys and yards. Both
# BiomeSuburban and the BiomeHighway it opens on lay their chunks out here, so
# a chunk in the blend between them comes out the same whichever it is.
#
# Every set piece is rebuilt whole from its own seed by each chunk it reaches,
# and each chunk keeps the parts that fall inside it.

const WRECK_SCALE := 1.15
const SEGMENT := 200.0
const LANES: Array[float] = [-9.0, -5.4, -1.8, 1.8, 5.4, 9.0] # lane 1 is the left edge
const PIECE_CLEAR := 0
const PIECE_PILEUP := 1
const PIECE_TRUCK := 2
const PIECE_QUEUE := 3
const PIECE_TANKER := 4
const PIECE_TOLL := 5
const STRIP_SITES := [[2560.0, "gas"], [2730.0, "diner"], [2900.0, "yard"]]
const SPAN_REACH := 72.0

static var _pieces := PackedByteArray()
static var _pieces_seed := -1
# Where fuel has spilled, for the biome's spills: (bx, bz, heading, length).
static var spills: Array[Vector4] = []


static func lay_out(layout: ChunkLayout) -> void:
	if layout.biome_index != SuburbPlan.BIOME:
		return
	var at := SuburbPlan.local(layout.x0, layout.z0)
	var from := at.x
	var to := at.x + layout.size
	var site := Site.new(layout)
	if to > SuburbPlan.HIGHWAY_FROM - 40.0 and from < SuburbPlan.EXIT_AT + 40.0:
		_highway(site, from, to)
	if to > SuburbPlan.EXIT_AT - 80.0 and from < SuburbPlan.SPAN_AT + 40.0:
		_exit(site)
	if to > SuburbPlan.RAMP_TO and from < SuburbPlan.GRID_FROM:
		_strip(site, from, to)
	if to > SuburbPlan.GRID_FROM - SuburbPlan.EDGE:
		_grid(site, at)


# One chunk being laid out, with what it needs to ask only once.
class Site:
	extends RefCounted
	var layout: ChunkLayout
	var base: Vector2
	var by_track := false
	var by_outpost := false

	func _init(p_layout: ChunkLayout) -> void:
		layout = p_layout
		base = SuburbPlan.world(0.0, 0.0)
		var mid := layout.mid()
		by_track = Rails.near_track(mid.x, mid.y, 70.0) or Rails.near_depot(mid.x, mid.y, 70.0)
		by_outpost = Route.near_outpost(mid.x, mid.y, 60.0)

	# The round position of (bx, bz), or INF when it is outside the chunk or
	# `pad` metres from it is the railway's, a depot's or an outpost's.
	func at(bx: float, bz: float, pad: float) -> Vector2:
		var w := Vector2(bx + base.x, bz + base.y)
		if not layout.inside(w.x, w.y):
			return Vector2.INF
		if by_track and (Rails.near_track(w.x, w.y, pad + Rails.TRACK_CLEARANCE + 3.0) or Rails.near_depot(w.x, w.y, pad)):
			return Vector2.INF
		if by_outpost and Route.near_outpost(w.x, w.y, pad):
			return Vector2.INF
		return w

	func mesh(prop: String, bx: float, bz: float, yaw: float, pad: float = 2.0, scale := Vector3.ONE, sink: float = 0.12) -> bool:
		var w := at(bx, bz, pad)
		if w == Vector2.INF:
			return false
		# Sunk to the lowest ground under it, so no corner floats.
		var y := DesertTerrain.ground_height(w.x, w.y)
		if pad > 2.5:
			y = minf(y, minf(
				minf(DesertTerrain.ground_height(w.x - pad, w.y), DesertTerrain.ground_height(w.x + pad, w.y)),
				minf(DesertTerrain.ground_height(w.x, w.y - pad), DesertTerrain.ground_height(w.x, w.y + pad)),
			))
		layout.add_mesh(prop, SimMath.sim_transform(w.x, y - sink, w.y, yaw, 0.0, 0.0, scale.x, scale.y, scale.z))
		return true

	func solid(bx: float, bz: float, radius: float, gates: bool = false) -> void:
		var w := at(bx, bz, radius)
		if w != Vector2.INF:
			layout.add_collider(w.x, w.y, radius, true, gates)

	# A stock prop with its own collider, roots or loose body.
	func prop(name: String, bx: float, bz: float, yaw: float, scale: float = 1.0, pad: float = 2.0) -> void:
		var w := at(bx, bz, pad)
		if w != Vector2.INF:
			layout.set_down(name, w.x, w.y, yaw, scale)

	func wreck(bx: float, bz: float, yaw: float) -> void:
		prop("wreck", bx, bz, yaw, WRECK_SCALE, 3.0)

	func brush(bx: float, bz: float, scale: float, yaw: float) -> void:
		var w := at(bx, bz, 1.0)
		if w != Vector2.INF:
			layout.add_brush(w.x, w.y, scale, yaw)


# --- the Highway --------------------------------------------------------------

# A frame on the road at bx: where its centre line is, which way it runs and
# which way is right of it.
class Road:
	extends RefCounted
	var bx := 0.0
	var bz := 0.0
	var heading := 0.0
	var along := Vector2.ZERO
	var right := Vector2.ZERO

	func _init(p_bx: float) -> void:
		bx = p_bx
		bz = SuburbPlan.path_bz(bx)
		var slope := (SuburbPlan.path_bz(bx + 2.0) - SuburbPlan.path_bz(bx - 2.0)) / 4.0
		heading = atan2(1.0, slope)
		along = Vector2(sin(heading), cos(heading))
		right = Vector2(cos(heading), -sin(heading))

	# The point `ahead` metres along the road from here and `across` to the right.
	func point(ahead: float, across: float) -> Vector2:
		return Vector2(bx, bz) + along * ahead + right * across


# What each 200 m of highway holds, laid out once for the run.
static func _piece_of(segment: int) -> int:
	if _pieces_seed != Route.run_seed:
		_pieces_seed = Route.run_seed
		spills.clear()
		var rng := SimMath.SeededRng.new(Route.run_seed * 7 + 5200)
		var count := int((SuburbPlan.EXIT_AT - 100.0 - SuburbPlan.HIGHWAY_FROM) / SEGMENT)
		_pieces.resize(count)
		var last := PIECE_CLEAR
		var busy := 0
		for n in count:
			var bx := SuburbPlan.HIGHWAY_FROM + float(n) * SEGMENT
			var weights: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0]
			if bx >= SuburbPlan.TOLL_AT:
				weights = [1.0, 3.0, 3.0, 2.0, 1.0]
			elif bx >= 600.0:
				weights = [2.0, 3.0, 2.0, 1.0, 0.0]
			var piece := PIECE_CLEAR
			if absf(bx - 600.0) < 1.0:
				piece = PIECE_PILEUP
			elif absf(bx - SuburbPlan.TOLL_AT) < 1.0:
				piece = PIECE_TOLL
			elif busy >= 3 or absf(bx - 2000.0) < SEGMENT:
				# A breather after three in a row, and nothing at Parkway Halt.
				piece = PIECE_CLEAR
			else:
				weights[last if last < weights.size() else 0] = 0.0
				var total := 0.0
				for w in weights:
					total += w
				var roll := rng.next() * total
				for kind in weights.size():
					roll -= weights[kind]
					if roll < 0.0:
						piece = kind
						break
			_pieces[n] = piece
			busy = 0 if piece == PIECE_CLEAR else busy + 1
			last = piece
	if segment < 0 or segment >= _pieces.size():
		return PIECE_CLEAR
	return _pieces[segment]


static func _highway(site: Site, from: float, to: float) -> void:
	var first := int(floor((from - 60.0 - SuburbPlan.HIGHWAY_FROM) / SEGMENT))
	var last := int(floor((to + 60.0 - SuburbPlan.HIGHWAY_FROM) / SEGMENT))
	for n in range(maxi(0, first), last + 1):
		var start := SuburbPlan.HIGHWAY_FROM + float(n) * SEGMENT
		if start >= SuburbPlan.EXIT_AT - 100.0:
			break
		var rng := SimMath.SeededRng.new(Route.run_seed * 13 + n * 7919 + 3)
		var piece := _piece_of(n)
		var centre := start + lerpf(50.0, 150.0, rng.next())
		var late := start >= SuburbPlan.TOLL_AT
		match piece:
			PIECE_PILEUP:
				_pile_up(site, Road.new(centre), rng, 5.6 if late else 7.8, absf(start - 1000.0) < 1.0)
			PIECE_TRUCK, PIECE_TANKER:
				_truck(site, Road.new(centre), rng, piece == PIECE_TANKER)
			PIECE_QUEUE:
				_queue(site, Road.new(start + 55.0), rng, late)
			PIECE_TOLL:
				centre = start
				_toll(site, Road.new(start), rng)
		# Strays: single wrecks standing in a lane, clear of the set piece.
		var strays := 1 if start < 1000.0 else (2 if not late else 3)
		for s in strays:
			var bx := start + rng.next() * SEGMENT
			var lane := LANES[int(floor(rng.next() * 6.0))]
			var yaw := (rng.next() - 0.5) * 0.8 if rng.next() < 0.8 else lerpf(0.7, 1.57, rng.next())
			if piece != PIECE_CLEAR and absf(bx - centre) < (70.0 if piece == PIECE_QUEUE else 34.0):
				continue
			if bx < SuburbPlan.HIGHWAY_FROM + 40.0:
				continue
			var road := Road.new(bx)
			var p := road.point(0.0, lane)
			site.wreck(p.x, p.y, road.heading + yaw)


# Wrecks jammed across every lane and both shoulders, with one gap.
static func _pile_up(site: Site, road: Road, rng: SimMath.SeededRng, gap: float, centred: bool) -> void:
	var depth := lerpf(14.0, 20.0, rng.next())
	var gap_at := 0.0 if centred else (rng.next() * 2.0 - 1.0) * (10.8 - gap * 0.5 - 1.0)
	var across := -12.4
	var n := 0
	while across <= 12.5:
		if absf(across - gap_at) > gap * 0.5 + 1.7:
			var p := road.point((rng.next() - 0.5) * (depth - 6.0), across)
			site.wreck(p.x, p.y, road.heading + (rng.next() - 0.5) * 0.9)
			# Every third has another crumpled into the back of it.
			if n % 3 == 1:
				var q := road.point(-depth * 0.5 - 1.0 + rng.next() * 2.0, across + (rng.next() - 0.5) * 1.5)
				site.wreck(q.x, q.y, road.heading + PI * 0.5 + (rng.next() - 0.5) * 0.8)
			n += 1
		across += 3.1


# A jack-knifed semi lying across four lanes from one edge, with cars crumpled
# against its upstream side. A tanker's trailer leaks down the road.
static func _truck(site: Site, road: Road, rng: SimMath.SeededRng, tanker: bool) -> void:
	var side := 1.0 if rng.next() < 0.5 else -1.0
	var slew := deg_to_rad(lerpf(55.0, 75.0, rng.next()))
	# From the edge it lies toward the middle of the road and a little on.
	var lie := road.along * cos(slew) - road.right * (side * sin(slew))
	var tail := road.point(0.0, side * 9.4)
	var count := 5
	for k in count:
		var c := tail + lie * (SuburbProps.TRAILER_SPACING * float(k))
		site.solid(c.x, c.y, SuburbProps.TRAILER_RADIUS, k == count - 1)
	var middle := tail + lie * (SuburbProps.TRAILER_SPACING * 2.0)
	site.mesh("tanker" if tanker else "trailer", middle.x, middle.y, atan2(lie.x, lie.y), 2.0, Vector3.ONE, 0.05)
	var cab := tail - lie * 3.4 + road.along * 1.2
	site.solid(cab.x, cab.y, SuburbProps.CAB_RADIUS)
	site.mesh("cab", cab.x, cab.y, road.heading + side * 0.5)
	for k in 2 + int(floor(rng.next() * 3.0)):
		var hit := tail + lie * (2.0 + 3.2 * float(k)) - road.along * lerpf(3.6, 5.0, rng.next())
		site.wreck(hit.x, hit.y, road.heading + (rng.next() - 0.5) * 1.2)
	var stray := road.point(lerpf(20.0, 30.0, rng.next()), -side * lerpf(4.0, 9.0, rng.next()))
	site.wreck(stray.x, stray.y, road.heading + (rng.next() - 0.5) * 0.6)
	if tanker:
		var from := tail + lie * 4.0 + road.along * 3.0
		if _new_spill(from.x):
			# Only the first chunk consumes the length draw before placing
			# strays. Recheck the claim when a staged chunk becomes live.
			var spill := Vector4(from.x, from.y, road.heading, lerpf(18.0, 30.0, rng.next()))
			site.layout.on_activation(_add_spill.bind(spill), _new_spill.bind(from.x))


static func _new_spill(x: float) -> bool:
	for spill in spills:
		if absf(spill.x - x) < 1.0:
			return false
	return true


static func _add_spill(spill: Vector4) -> void:
	spills.append(spill)


# Ninety metres of stopped traffic: three lanes full, a gap, the other three.
static func _queue(site: Site, road: Road, rng: SimMath.SeededRng, late: bool) -> void:
	var first: Array[int] = [0, 1, 2]
	var second: Array[int] = [3, 4, 5]
	if not late:
		second = [0, 4, 5]
	for half in 2:
		var lanes := first if half == 0 else second
		for lane in lanes:
			for k in 4:
				var p := road.point(-45.0 + float(half) * 60.0 + 3.75 + float(k) * 7.5, LANES[lane] + (rng.next() - 0.5) * 0.5)
				site.wreck(p.x, p.y, road.heading + (rng.next() - 0.5) * 0.16)


# Four islands across the road: three gates and one on each shoulder, a
# barrier arm in each, a wreck in one. The toll pays the driver now.
static func _toll(site: Site, road: Road, rng: SimMath.SeededRng) -> void:
	for k in 4:
		var p := road.point(0.0, -10.8 + 7.2 * float(k))
		site.solid(p.x, p.y, SuburbProps.TOLL_RADIUS, true)
		site.mesh("tollIsland", p.x, p.y, road.heading, 2.0, Vector3.ONE, 0.05)
	for side: float in [-1.0, 1.0]:
		var p := road.point(0.0, side * 16.4)
		site.solid(p.x, p.y, SuburbProps.MOUND_RADIUS)
		site.mesh("mound", p.x, p.y, rng.next() * TAU)
	for k in 3:
		var p := road.point(0.6, -7.2 + 7.2 * float(k))
		site.brush(p.x, p.y, 1.0, road.heading)
	var blocked := int(floor(rng.next() * 3.0))
	var p := road.point(7.0, -7.2 + 7.2 * float(blocked))
	site.wreck(p.x, p.y, road.heading + (rng.next() - 0.5) * 0.5)
	for side: float in [-1.0, 1.0]:
		var sign := road.point(-60.0, side * 17.0)
		site.prop("cactus", sign.x, sign.y, road.heading)


# The exit: a gantry sign, arrows on the road, and the Fallen Span across the
# highway's old line where the ramp has left it.
static func _exit(site: Site) -> void:
	var away := SuburbPlan.exit_side()
	var sign := Road.new(SuburbPlan.EXIT_AT - 40.0)
	var at := sign.point(0.0, -away * (SuburbPlan.HIGHWAY_HALF + 7.0))
	site.mesh("gantry", at.x, at.y, sign.heading + PI, 2.0, Vector3.ONE, 0.3)
	for back: float in [20.0, 70.0]:
		var arrow := Road.new(SuburbPlan.EXIT_AT - back).point(0.0, -away * 5.4)
		site.mesh("turnArrowL" if away > 0.0 else "turnArrow", arrow.x, arrow.y, PI * 0.5, 1.0, Vector3(1.6, 1.0, 1.6), -0.06)
	# The span: rubble shoulder to shoulder and well out to either side, short
	# only where the ramp runs past its end.
	var rng := SimMath.SeededRng.new(Route.run_seed * 17 + 5200)
	var across := -SPAN_REACH
	while across <= SPAN_REACH:
		var bz := across
		var room := absf(bz - SuburbPlan.path_bz(SuburbPlan.SPAN_AT)) - 20.0
		if room > 0.0:
			var bx := SuburbPlan.SPAN_AT + (rng.next() - 0.5) * 3.0
			site.solid(bx, bz, 4.4)
			if absf(across) < 34.0:
				site.mesh("deck", bx, bz, PI * 0.5 + (rng.next() - 0.5) * 0.5, 4.0, Vector3.ONE, 0.3)
			else:
				site.mesh("ruin", bx, bz, rng.next() * TAU, 4.0, Vector3(0.95, 1.2, 0.95), 0.2)
		else:
			rng.next()
			rng.next()
		across += 7.4
	for side: float in [-1.0, 1.0]:
		var board := SuburbPlan.SPAN_AT - 26.0
		site.mesh("chevrons", board, side * 6.0, PI * 0.5 + (PI if away > 0.0 else 0.0), 1.0, Vector3(1.3, 1.3, 1.3), 0.0)


# --- the Strip ----------------------------------------------------------------

# Open ground either side of the Parkway between the ramp and the streets:
# wrecks left in rows where the car parks were, a gas station, a diner, a
# hardware yard, and the Watch's first sign.
static func _strip(site: Site, from: float, to: float) -> void:
	var road_bz := SuburbPlan.exit_side() * SuburbPlan.BLOCK_Z
	var strip_start := SuburbPlan.RAMP_TO + 10.0
	var first := int(floor((from - strip_start) / 16.0))
	var last := int(floor((to - strip_start) / 16.0))
	for column in range(maxi(0, first), last + 1):
		var bx := strip_start + float(column) * 16.0 + 8.0
		if bx > SuburbPlan.STRIP_TO - 30.0:
			break
		if _near_strip_site(bx, 34.0):
			continue
		for side: float in [-1.0, 1.0]:
			for rank in 3:
				var roll := SimMath.hash2(column * 31 + rank * 7 + Route.run_seed, int(side) * 13 + 5)
				var bz := road_bz + side * (22.0 + float(rank) * 13.0)
				if roll < 0.35:
					site.wreck(bx, bz, (roll * 40.0 - 0.5) * 0.3)
				elif roll > 0.93:
					site.prop("trolley", bx + 3.0, bz, roll * 50.0, 1.0, 1.0)
				elif roll > 0.87 and rank == 0:
					site.prop("lamp", bx, bz - side * 6.0, 0.0 if side > 0.0 else PI)
	for n in STRIP_SITES.size():
		var bx: float = STRIP_SITES[n][0]
		var side := 1.0 if n % 2 == 0 else -1.0
		var bz := road_bz + side * 30.0
		match String(STRIP_SITES[n][1]):
			"gas":
				for k in 4:
					var px := bx - 9.0 + 6.0 * float(k)
					site.solid(px, bz - side * 8.0, SuburbProps.PUMP_RADIUS, true)
					site.mesh("pump", px, bz - side * 8.0, PI * 0.5)
				site.solid(bx, bz + side * 4.0, SuburbProps.RUIN_RADIUS)
				site.mesh("ruin", bx, bz + side * 4.0, 0.4, 4.0, Vector3(1.0, 1.3, 1.0))
			"diner":
				for k in 3:
					site.solid(bx - 3.4 + 3.4 * float(k), bz, 3.6)
				site.mesh("shell", bx, bz, 0.0 if side < 0.0 else PI, 5.0, Vector3(1.15, 0.9, 1.0))
			"yard":
				site.solid(bx - 5.0, bz, SuburbProps.GARAGE_RADIUS)
				site.mesh("lockup", bx - 5.0, bz, 0.0 if side < 0.0 else PI)
				site.solid(bx + 4.0, bz + side * 2.0, SuburbProps.SHED_RADIUS)
				site.mesh("shed", bx + 4.0, bz + side * 2.0, 0.3)
				site.solid(bx + 9.0, bz - side * 1.0, SuburbProps.SKIP_RADIUS)
				site.mesh("skip", bx + 9.0, bz - side * 1.0, 1.2)
	site.mesh("watchSign", SuburbPlan.STRIP_CHECKPOINT - 60.0, road_bz - 13.0, PI * 0.5, 1.0, Vector3(1.5, 1.5, 1.5), 0.0)


static func _near_strip_site(bx: float, reach: float) -> bool:
	for entry: Array in STRIP_SITES:
		if absf(bx - float(entry[0])) < reach:
			return true
	return absf(bx - SuburbPlan.STRIP_CHECKPOINT) < 26.0


# --- the streets ----------------------------------------------------------------

static func _grid(site: Site, at: Vector2) -> void:
	var size := site.layout.size
	var first_i := int(floor((at.x - SuburbPlan.GRID_FROM - 12.0) / SuburbPlan.BLOCK_X))
	var last_i := int(floor((at.x + size - SuburbPlan.GRID_FROM + 12.0) / SuburbPlan.BLOCK_X))
	var first_j := int(floor((at.y - 12.0) / SuburbPlan.BLOCK_Z))
	var last_j := int(floor((at.y + size + 12.0) / SuburbPlan.BLOCK_Z))
	for i in range(first_i, last_i + 1):
		if not SuburbPlan.has_block(i):
			continue
		for j in range(first_j, last_j + 1):
			for row in 2:
				_row(site, SuburbPlan.row_of(i, j, row), at, size)
			_block(site, i, j)
			_junction(site, i, j)
	for jog in SuburbPlan.jogs():
		var bx := SuburbPlan.avenue_bx(jog.x)
		if bx > at.x - 130.0 and bx < at.x + size + 130.0:
			_corner_signs(site, jog)


static func _row(site: Site, plan: SuburbPlan.Row, at: Vector2, size: float) -> void:
	# Only rows the chunk can reach.
	if plan.house_bz < at.y - 26.0 or plan.house_bz > at.y + size + 26.0:
		return
	var street_bz := float(plan.street) * SuburbPlan.BLOCK_Z
	var on_parkway := plan.setback > 0.0
	var edge := SuburbPlan.PARKWAY_EDGE if on_parkway else SuburbPlan.EDGE
	var half_road := SuburbPlan.PARKWAY_HALF if on_parkway else SuburbPlan.ROAD_HALF
	var yaw := 0.0 if plan.facing > 0.0 else PI
	var kerb := street_bz - plan.facing * (edge - 0.7)
	var yard := plan.house_bz - plan.facing * (SuburbPlan.HOUSE_DEEP * 0.5 + 9.0)
	var alley := float(plan.j) * SuburbPlan.BLOCK_Z + SuburbPlan.EDGE + SuburbPlan.ALLEY_V
	var mix: Dictionary = SuburbPlan.MIX[plan.district]
	for k in SuburbPlan.LOTS:
		var bx := plan.lot_bx(k)
		if bx < at.x - 14.0 or bx > at.x + size + 14.0:
			continue
		var kind := plan.kinds[k]
		var roll := SuburbPlan._dice(plan.i, plan.j, plan.row, k, 11)
		match kind:
			SuburbPlan.LOT_HOUSE, SuburbPlan.LOT_SHELL:
				var model := "shell"
				if kind == SuburbPlan.LOT_HOUSE:
					model = "houseC" if plan.garage == k else ("houseA" if roll < 0.45 else ("houseB" if roll < 0.85 else "houseC"))
				# Both halves of a house stand or neither does.
				if site.by_track or site.by_outpost:
					var whole := Vector2(bx + site.base.x, plan.house_bz + site.base.y)
					if site.by_track and Rails.near_track(whole.x, whole.y, 12.0 + Rails.TRACK_CLEARANCE):
						continue
					if site.by_outpost and Route.near_outpost(whole.x, whole.y, 8.0):
						continue
				site.mesh(model, bx, plan.house_bz, yaw, 5.0)
				site.solid(bx - SuburbProps.HOUSE_SPREAD, plan.house_bz, SuburbProps.HOUSE_RADIUS)
				site.solid(bx + SuburbProps.HOUSE_SPREAD, plan.house_bz, SuburbProps.HOUSE_RADIUS)
			SuburbPlan.LOT_RUIN:
				if site.mesh("ruin", bx, plan.house_bz, roll * TAU, 4.0):
					site.solid(bx, plan.house_bz, SuburbProps.RUIN_RADIUS)
			SuburbPlan.LOT_EMPTY:
				site.mesh("slab", bx, plan.house_bz, yaw, 4.0)
			SuburbPlan.LOT_OPEN:
				# A hedge marks the back of a kept-clear lot: it stops nothing.
				site.mesh("hedgeRow", bx, plan.house_bz - plan.facing * 5.0, 0.0, 1.0, Vector3(1.9, 1.0, 1.0))
		if kind == SuburbPlan.LOT_OPEN:
			continue
		# Street furniture along the lot's front.
		if SuburbPlan._dice(plan.i, plan.j, plan.row, k, 12) < 0.6:
			site.brush(bx + 6.4, kerb, 1.0, yaw)
		if plan.solid(k) and SuburbPlan._dice(plan.i, plan.j, plan.row, k, 13) < 0.25 and not SuburbPlan._forced_lots.has(SuburbPlan.lot_key(plan.i, plan.j, plan.row, k)):
			# A wreck left at the kerb: something to feed the mower, later.
			site.wreck(bx + (roll - 0.5) * 6.0, street_bz - plan.facing * (half_road - 1.5), PI * 0.5 + (roll - 0.5) * 0.24)
		if SuburbPlan._dice(plan.i, plan.j, plan.row, k, 14) < 0.3:
			site.prop("bin", bx - 6.6, kerb, roll * TAU, 1.0, 1.0)
		if SuburbPlan._dice(plan.i, plan.j, plan.row, k, 15) < 0.25 and plan.garage != k:
			site.mesh("hedgeRow", bx, street_bz - plan.facing * (edge + 1.4), 0.0, 1.0, Vector3(1.0, 0.8, 1.0))
		if (k + plan.row + plan.i) % 2 == 0 and plan.facing < 0.0:
			# Street trees stand on the north side only, where they hide nothing.
			site.prop("deadTree", bx - 7.6, street_bz - plan.facing * (edge + 2.6), roll * TAU, 1.0, 1.0)
		# The back yard.
		var yard_roll := SuburbPlan._dice(plan.i, plan.j, plan.row, k, 16)
		if yard_roll < 0.5:
			var shed_bz := alley + plan.facing * (SuburbPlan.ALLEY_HALF + 2.0)
			if site.mesh("shed", bx + 4.6, shed_bz, yaw):
				site.solid(bx + 4.6, shed_bz, SuburbProps.SHED_RADIUS)
		# What is left of the garden fences: along the alley, and between yards.
		var fence_roll := SuburbPlan._dice(plan.i, plan.j, plan.row, k, 17)
		if fence_roll < 0.6:
			site.prop("fence", bx - 3.4, alley + plan.facing * (SuburbPlan.ALLEY_HALF + 0.3), 0.0)
		if fence_roll > 0.35 and k > 0:
			site.prop("fence", bx - SuburbPlan.LOT * 0.5, yard + plan.facing * 1.5, PI * 0.5)
		if yard_roll >= 0.5 and yard_roll < 0.83 and plan.facing > 0.0:
			site.prop("deadTree", bx - 3.0, yard, roll * TAU, 1.0, 1.0)
	# What stands in the gaps between neighbours.
	for g in SuburbPlan.LOTS - 1:
		var bx := plan.gap_bx(g)
		if bx < at.x - 6.0 or bx > at.x + size + 6.0 or not plan.solid(g) or not plan.solid(g + 1):
			continue
		var roll := SuburbPlan._dice(plan.i, plan.j, plan.row, g, 21)
		match plan.gaps[g]:
			SuburbPlan.GAP_SOFT:
				site.wreck(bx, plan.house_bz + plan.facing * 1.0, (roll - 0.5) * 0.3)
			SuburbPlan.GAP_HARD:
				if plan.district == SuburbPlan.INNER and plan.kinds[g] != SuburbPlan.LOT_RUIN and plan.kinds[g + 1] != SuburbPlan.LOT_RUIN:
					if site.mesh("lockup", bx, plan.house_bz + plan.facing * 0.6, yaw, 3.0):
						site.solid(bx, plan.house_bz, SuburbProps.GARAGE_RADIUS)
				elif roll < 0.6:
					if site.mesh("mound", bx, plan.house_bz + plan.facing * 2.0, roll * 40.0, 2.0, Vector3(1.15, 1.0, 1.15)):
						site.solid(bx, plan.house_bz + plan.facing * 2.0, SuburbProps.MOUND_RADIUS + 0.2)
				else:
					if site.mesh("shed", bx, plan.house_bz, yaw, 2.0, Vector3(1.2, 1.0, 1.4)):
						site.solid(bx, plan.house_bz, SuburbProps.SHED_RADIUS + 0.3)
	# A pinch: rubble spilled onto the carriageway, mid-block. Never on the
	# Parkway, which has its checkpoints.
	if plan.row == 0 and not on_parkway and SuburbPlan._dice(plan.i, plan.j, 0, 0, 31) < float(mix["pinch"]):
		var side := 1.0 if SuburbPlan._dice(plan.i, plan.j, 0, 0, 32) < 0.5 else -1.0
		var bx := plan.lot_bx(2 if side > 0.0 else 3)
		var bz := street_bz + side * 3.3
		if site.mesh("mound", bx, bz, bx, 2.0, Vector3(0.9, 0.8, 0.9)):
			site.solid(bx, bz, 1.5, true)
			site.solid(bx + 1.0, bz + side * 3.0, 1.5)
			site.mesh("mound", bx + 1.0, bz + side * 3.2, bx * 0.3, 2.0, Vector3(1.0, 1.0, 1.0))


# What a block holds that is not a lot's: the alley, and what blocks it.
static func _block(site: Site, i: int, j: int) -> void:
	var plan := SuburbPlan.row_of(i, j, 0)
	var bx := SuburbPlan.alley_ruin_bx(i, j)
	if is_finite(bx):
		var bz := float(j) * SuburbPlan.BLOCK_Z + SuburbPlan.EDGE + SuburbPlan.ALLEY_V
		if site.mesh("ruin", bx, bz, bx, 3.0, Vector3(0.72, 0.9, 0.72)):
			site.solid(bx, bz, 3.1)
	elif SuburbPlan._dice(i, j, 0, 0, 43) < 0.3:
		# Scrap left in an alley that is open end to end.
		var w := site.at(plan.west + SuburbPlan.BLOCK_WIDE * 0.5, float(j) * SuburbPlan.BLOCK_Z + SuburbPlan.EDGE + SuburbPlan.ALLEY_V, 3.0)
		if w != Vector2.INF:
			site.layout.add_scrap(PackedVector2Array([w, w + Vector2(3.0, 0.5), w + Vector2(-3.0, -0.5), w + Vector2(6.0, 0.0)]))


# The junction at the south-west corner of block (i, j): a stop sign on each
# corner that is not the Parkway's, and a lamp.
static func _junction(site: Site, i: int, j: int) -> void:
	var bx := SuburbPlan.avenue_bx(i)
	var bz := float(j) * SuburbPlan.BLOCK_Z
	var wide := SuburbPlan.on_parkway(bx, bz, 2.0) or SuburbPlan.on_parkway(bx + 20.0, bz, 2.0) or SuburbPlan.on_parkway(bx - 20.0, bz, 2.0)
	var out := (SuburbPlan.PARKWAY_EDGE + 4.4) if wide else (SuburbPlan.EDGE + 0.9)
	if not wide:
		site.prop("cactus", bx + out, bz + out, PI, 1.0, 1.0)
		site.prop("cactus", bx - out, bz - out, 0.0, 1.0, 1.0)
	if (i + j) % 2 == 0 or wide:
		site.prop("lamp", bx - out, bz + out, PI * 0.5, 1.0, 1.0)
	# Where an avenue meets the railway: a level crossing's posts.
	if site.by_track:
		var w := SuburbPlan.world(bx, 0.0)
		var track_z := Route.rail_z_at(w.x)
		if track_z >= site.layout.z0 and track_z < site.layout.z0 + site.layout.size and site.layout.inside(w.x, track_z) and j == int(floor((SuburbPlan.local(w.x, track_z).y) / SuburbPlan.BLOCK_Z)):
			for side: float in [-1.0, 1.0]:
				var px := w.x + side * 6.4
				var pz := track_z - side * 7.0
				if site.layout.inside(px, pz):
					site.layout.add_mesh("crossing", SimMath.sim_transform(px, DesertTerrain.ground_height(px, pz), pz, 0.0 if side < 0.0 else PI))


# Each corner of the Parkway is told twice: arrows painted on the road before
# it and a board of chevrons on the far side of it.
static func _corner_signs(site: Site, jog: Vector3i) -> void:
	var bx := SuburbPlan.avenue_bx(jog.x)
	var dir := float(signi(jog.z - jog.y))
	var from_bz := float(jog.y) * SuburbPlan.BLOCK_Z
	var to_bz := float(jog.z) * SuburbPlan.BLOCK_Z
	# Turning off the street: boards across the junction, in the car's face.
	for off: float in [-3.4, 3.4]:
		site.mesh("chevronsL" if dir > 0.0 else "chevrons", bx + SuburbPlan.PARKWAY_EDGE + 3.0, from_bz + off * 1.2, PI * 0.5, 1.0, Vector3(1.5, 1.5, 1.5), 0.0)
	for back: float in [34.0, 74.0]:
		site.mesh("turnArrowL" if dir > 0.0 else "turnArrow", bx - back, from_bz - 3.6, PI * 0.5, 1.0, Vector3(1.5, 1.0, 1.5), -0.06)
	# Turning back east: boards beyond the next street, always leaning toward
	# the camera, which looks north whichever way the car comes.
	for off: float in [-3.4, 3.4]:
		site.mesh("chevrons", bx + off * 1.2, to_bz + dir * (SuburbPlan.PARKWAY_EDGE + 3.0), 0.0, 1.0, Vector3(1.5, 1.5, 1.5), 0.0)
	site.mesh("turnArrow" if dir > 0.0 else "turnArrowL", bx + dir * 2.4, to_bz - dir * 34.0, 0.0 if dir > 0.0 else PI, 1.0, Vector3(1.5, 1.0, 1.5), -0.06)
