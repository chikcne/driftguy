class_name UrbanLayout
extends RefCounted

# Sets the Urban zone down, one 64 m chunk at a time, from UrbanPlan: the
# blocks and their walls, the wreckage in the streets, what stands at the
# junctions, the Tramway's masts, and the Institute's blast wall. A block's
# mesh belongs to the chunk its middle is in; everything else to the chunk it
# stands in.

const WALL_ROUND := 5.0 # the circles raiders steer round a wall by
const WALL_STEP := 6.5
const WRECK_SCALE := 1.15
const LAMP_EVERY := 32.0
const WAITS_AT := 90.0 # metres from the middle of the ground that is loaded

static var _waiting: Array[Dictionary] = [] # blocks whose mesh is still to be built


static func lay_out(layout: ChunkLayout) -> void:
	if layout.biome_index != UrbanPlan.BIOME:
		return
	var site := Site.new(layout)
	var at := site.low
	var size := layout.size
	var c0 := int(floor((at.x - UrbanPlan.GRID_FROM) / UrbanPlan.PITCH_X))
	var c1 := int(floor((at.x + size - UrbanPlan.GRID_FROM) / UrbanPlan.PITCH_X))
	var r0 := int(floor(at.y / UrbanPlan.PITCH_Z))
	var r1 := int(floor((at.y + size) / UrbanPlan.PITCH_Z))
	for c in range(c0, c1 + 1):
		if UrbanPlan.has_block(c):
			for r in range(r0, r1 + 1):
				_block(site, UrbanPlan.block(c, r))
	for c in range(c0 - 1, c1 + 2):
		if c < 0 or c > UrbanPlan.COLUMNS:
			continue
		var x := UrbanPlan.column_bx(c)
		var by_x := x + 32.0 > at.x and x - 32.0 < at.x + size
		for r in range(r0 - 1, r1 + 2):
			# Only what reaches into the chunk: asking is what takes the time.
			var z := UrbanPlan.row_bz(r)
			var by_z := z + 32.0 > at.y and z - 32.0 < at.y + size
			if c < UrbanPlan.COLUMNS:
				if by_z and x < at.x + size and x + UrbanPlan.PITCH_X > at.x:
					_street(site, UrbanPlan.street(true, c, r))
				if by_x and z < at.y + size and z + UrbanPlan.PITCH_Z > at.y:
					_street(site, UrbanPlan.street(false, c, r))
			if by_x and by_z:
				_junction(site, c, r)
		var turn := UrbanPlan.path_turn(c)
		if turn.is_finite():
			_turn_signs(site, x, turn)
	if at.x < UrbanPlan.GRID_FROM:
		_ring_road(site, at, r0, r1)
	if at.x + size > UrbanPlan.WALL_AT - 4.0:
		_institute(site, at)


# One chunk being laid out, with what it needs to ask only once.
class Site:
	extends RefCounted
	var layout: ChunkLayout
	var low: Vector2
	var base: Vector2
	var by_depot := false
	var by_outpost := false

	func _init(p_layout: ChunkLayout) -> void:
		layout = p_layout
		low = UrbanPlan.local(layout.x0, layout.z0)
		base = UrbanPlan.world(0.0, 0.0)
		var mid := layout.mid()
		by_depot = Rails.near_depot(mid.x, mid.y, 60.0)
		by_outpost = Route.near_outpost(mid.x, mid.y, 60.0)

	# The plan's translation is fixed throughout layout of a chunk.
	func world(bx: float, bz: float) -> Vector2:
		return Vector2(bx + base.x, bz + base.y)

	# The round position of (bx, bz), or INF when it is outside the chunk or
	# within `pad` of a depot or an outpost.
	func at(bx: float, bz: float, pad: float) -> Vector2:
		var w := world(bx, bz)
		if not layout.inside(w.x, w.y):
			return Vector2.INF
		if by_depot and Rails.near_depot(w.x, w.y, pad):
			return Vector2.INF
		if by_outpost and Route.near_outpost(w.x, w.y, pad):
			return Vector2.INF
		return w

	func mesh(prop: String, bx: float, bz: float, yaw: float, up: float = 0.0, pad: float = 1.0, scale := Vector3.ONE) -> bool:
		var w := at(bx, bz, pad)
		if w == Vector2.INF:
			return false
		layout.add_mesh(prop, SimMath.sim_transform(w.x, DesertTerrain.ground_height(w.x, w.y) + up, w.y, yaw, 0.0, 0.0, scale.x, scale.y, scale.z))
		return true

	# Paint on the road: a flat mesh laid along the slope it is on.
	func paint(prop: String, bx: float, bz: float, heading: float, scale: float) -> void:
		var w := at(bx, bz, 1.0)
		if w == Vector2.INF:
			return
		var ahead := Vector2(sin(heading), cos(heading)) * 3.0
		var right := Vector2(cos(heading), -sin(heading)) * 3.0
		var pitch := atan2(DesertTerrain.ground_height(w.x + ahead.x, w.y + ahead.y) - DesertTerrain.ground_height(w.x - ahead.x, w.y - ahead.y), 6.0)
		var roll := atan2(DesertTerrain.ground_height(w.x + right.x, w.y + right.y) - DesertTerrain.ground_height(w.x - right.x, w.y - right.y), 6.0)
		layout.add_mesh(prop, SimMath.sim_transform(w.x, DesertTerrain.ground_height(w.x, w.y) + 0.12, w.y, heading, -pitch, roll, scale, 1.0, scale))

	func prop(name: String, bx: float, bz: float, yaw: float, scale: float = 1.0) -> void:
		var w := at(bx, bz, 1.0)
		if w != Vector2.INF:
			layout.set_down(name, w.x, w.y, yaw, scale)

	# Something long that lies on the ground, tilted to it, behind a row of
	# circles `apart` along it.
	func long_thing(prop: String, bx: float, bz: float, heading: float, circles: int, apart: float, radius: float, gate: bool) -> void:
		var w := at(bx, bz, 5.0)
		if w == Vector2.INF:
			return
		var along := Vector2(sin(heading), cos(heading))
		var reach := apart * float(circles - 1) * 0.5
		var front := w + along * reach
		var back := w - along * reach
		var front_y := DesertTerrain.ground_height(front.x, front.y)
		var back_y := DesertTerrain.ground_height(back.x, back.y)
		var rise := front_y - back_y
		var y := (front_y + back_y) * 0.5
		layout.add_mesh(prop, SimMath.sim_transform(w.x, y - 0.05, w.y, heading, -atan2(rise, maxf(0.1, reach * 2.0)), 0.0, 1.0, 1.0, 1.0))
		var solid := PackedVector3Array()
		for n in circles:
			var p := back.lerp(front, float(n) / float(maxi(1, circles - 1)))
			solid.append(Vector3(p.x, p.y, radius))
		layout.add_colliders(solid, true, gate)


# --- blocks ----------------------------------------------------------------------

static func _block(site: Site, b: UrbanPlan.Block) -> void:
	for slab in b.slabs:
		_wall_colliders(site, slab)
		var mid := site.world(slab.bx, slab.bz)
		if not site.layout.inside(mid.x, mid.y):
			continue
		var blank := UrbanPlan.is_approach(b.c, b.r) or UrbanPlan.is_approach(b.c, b.r + 1)
		_raise(site, slab, mid, b.c, b.r, blank)
		_on_the_roof(site, slab, b.c, b.r, blank)
	match b.kind:
		UrbanPlan.SQUARE:
			_square(site, b)
		UrbanPlan.CAR_PARK:
			_car_park(site, b)
		UrbanPlan.COLLAPSED:
			_rubble(site, b)
		UrbanPlan.PLAZA:
			_plaza(site, b)


# A block's mesh takes a few milliseconds to build and its chunk comes in long
# before the camera sees it, so those that are far off wait their turn: one a
# frame (build_one(), from BiomeUrban.update()).
static func _raise(site: Site, slab: UrbanPlan.Slab, mid: Vector2, a: int, b: int, blank: bool) -> void:
	var node := MeshInstance3D.new()
	node.material_override = site.layout.world.scenery_material()
	node.position = Vector3(mid.x, 0.0, -mid.y)
	site.layout.add_node(node)
	var work := {"node": weakref(node), "slab": slab, "mid": mid, "a": a, "b": b, "blank": blank}
	if site.layout.world.view_centre().distance_to(mid) - maxf(slab.hx, slab.hz) > WAITS_AT:
		_waiting.append(work)
	else:
		_build(work)


static func build_one() -> void:
	while not _waiting.is_empty():
		if _build(_waiting.pop_front()):
			return


static func _build(work: Dictionary) -> bool:
	var node: MeshInstance3D = (work["node"] as WeakRef).get_ref()
	if node == null or node.is_queued_for_deletion():
		return false
	node.mesh = UrbanMasonry.new().build(work["slab"], work["mid"], work["a"], work["b"], work["blank"])
	return true


# Circles round the inside of a slab's walls, for raiders to steer by.
static func _wall_colliders(site: Site, slab: UrbanPlan.Slab) -> void:
	var layout := site.layout
	var low := site.low
	var radius := minf(WALL_ROUND, minf(slab.hx, slab.hz))
	if slab.bx + slab.hx < low.x or slab.bx - slab.hx > low.x + layout.size or slab.bz + slab.hz < low.y or slab.bz - slab.hz > low.y + layout.size:
		return
	var step := radius * WALL_STEP / WALL_ROUND
	var line := UrbanMasonry._outline(slab, radius)
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var length := a.distance_to(b)
		if length < 0.6:
			continue
		var count := maxi(1, int(ceil(length / step)))
		for n in count:
			var p := a.lerp(b, float(n) / float(count))
			var w := site.world(slab.bx + p.x, slab.bz + p.y)
			layout.add_wall_collider(w.x, w.y, radius)


static func _on_the_roof(site: Site, slab: UrbanPlan.Slab, c: int, r: int, blank: bool = false) -> void:
	if slab.tower > 0:
		# Shift towers slightly south on full solid blocks so their dramatic crowns
		# and long shadows reach into the avenue view while staying well clear of
		# the north street wall.
		var tz := -5.0 if slab.hz >= 28.0 else 0.0
		var w := site.world(slab.bx, slab.bz + tz)
		var elev := UrbanMasonry.roof_elevation_at(slab, 0.0, tz, c, r, blank)
		var turned := PI if UrbanPlan.dice(c, r, 61) < 0.5 else 0.0
		site.layout.add_mesh("tower%d" % slab.tower, SimMath.sim_transform(w.x, DesertTerrain.ground_height(w.x, w.y) + slab.high + elev, w.y, turned))
	if slab.hx < 14.0 or slab.hz < 12.0:
		return

	# Bold retro-urban rooftop billboard mounted just behind the south parapet
	# (faces south toward the avenue & camera; clamped inside chamfers so it never overhangs).
	if not blank and slab.hx >= 20.0 and UrbanPlan.dice(c, r, 69) < 0.62:
		var bz_off := -slab.hz + 2.7
		var sb := UrbanMasonry.safe_x_bounds(slab, bz_off - 1.2, bz_off + 2.4, 7.2)
		if sb.y >= sb.x:
			var side := -1.0 if UrbanPlan.dice(c, r, 70) < 0.5 else 1.0
			var bx_off := clampf(side * slab.hx * 0.44, sb.x, sb.y)
			var bw := site.world(slab.bx + bx_off, slab.bz + bz_off)
			var variant := int(UrbanPlan.dice(c, r, 73) * 3.0) % 3
			site.layout.add_mesh("billboard%d" % variant, SimMath.sim_transform(bw.x, DesertTerrain.ground_height(bw.x, bw.y) + slab.high + 0.3, bw.y, 0.0))

	# Curated rooftop landmarks & mechanical clusters placed across the visible
	# perimeter zones at the exact stepped roof height (never clipping skylights).
	var slots := 10 if slab.hx >= 34.0 else 6
	for n in slots:
		var roll := UrbanPlan.dice(c * 12 + n, r, 62)
		var lx := (UrbanPlan.dice(c * 12 + n, r, 63) * 2.0 - 1.0) * (slab.hx - 7.5)
		var lz: float
		if n < 3:
			# Visible north perimeter belt (low-profile equipment only so sightlines stay clear).
			lz = slab.hz - 5.2 - UrbanPlan.dice(c * 12 + n, r, 64) * 5.2
		elif n < 6:
			# Visible south perimeter belt (stairheads, water towers, dishes, HVAC).
			lz = -slab.hz + 5.5 + UrbanPlan.dice(c * 12 + n, r, 64) * 9.5
		else:
			lz = (UrbanPlan.dice(c * 12 + n, r, 64) * 2.0 - 1.0) * (slab.hz - 7.5)
		# Keep clear of chamfer corners, central tower, painted sector number, and sawtooths/atriums.
		if absf(lx) + absf(lz) > slab.hx + slab.hz - maxf(slab.cut.x, maxf(slab.cut.y, maxf(slab.cut.z, slab.cut.w))) - 4.5:
			continue
		if slab.tower > 0 and absf(lx) < 13.5 and absf(lz + (5.0 if slab.hz >= 28.0 else 0.0)) < 11.0:
			continue
		if absf(lz) < 8.5 and absf(lx + (slab.hx * 0.56 if slab.tower > 0 else 0.0)) < 13.0:
			continue
		if UrbanMasonry.roof_prop_blocked(slab, lx, lz, c, r, blank):
			continue
		var near_north := lz > slab.hz - 12.0
		var prop_name: String
		if near_north:
			prop_name = "vent" if roll < 0.62 else "skylight"
		elif roll < 0.30:
			prop_name = "vent"
		elif roll < 0.52:
			prop_name = "roofTank"
		elif roll < 0.72:
			prop_name = "stairhead"
		elif roll < 0.88:
			prop_name = "dish"
		else:
			prop_name = "skylight"
		var elev := UrbanMasonry.roof_elevation_at(slab, lx, lz, c, r, blank)
		var w := site.world(slab.bx + lx, slab.bz + lz)
		var yaw := PI * 0.5 if (prop_name in ["vent", "skylight"] and (roll * 10.0 - floorf(roll * 10.0) < 0.5)) else 0.0
		site.layout.add_mesh(prop_name, SimMath.sim_transform(w.x, DesertTerrain.ground_height(w.x, w.y) + slab.high + elev, w.y, yaw))


# Open paving inside a ring of bollards, with a dry fountain to circle and
# corner civic planters & transit shelters keeping the wide drift arena open.
static func _square(site: Site, b: UrbanPlan.Block) -> void:
	var mid := Vector2((b.west + b.east) * 0.5, (b.south + b.north) * 0.5)
	if site.mesh("fountain", mid.x, mid.y, 0.0):
		var w := site.world(mid.x, mid.y)
		site.layout.add_collider(w.x, w.y, 5.1)
	var wide := b.east - b.west
	var deep := b.north - b.south
	for n in 11:
		var x := b.west + (float(n) + 0.5) * wide / 11.0
		site.prop("bollard", x, b.south + 0.8, 0.0)
		site.prop("bollard", x, b.north - 0.8, 0.0)
	for n in 7:
		var z := b.south + (float(n) + 0.5) * deep / 7.0
		site.prop("bollard", b.west + 0.8, z, 0.0)
		site.prop("bollard", b.east - 0.8, z, 0.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			site.prop("lamp", mid.x + sx * 24.0, mid.y + sz * 15.0, PI if sx > 0.0 else 0.0)
			# Corner civic planters & waiting shelters tucked cleanly into the outer quadrants.
			var px := mid.x + sx * (wide * 0.34)
			var pz := mid.y + sz * (deep * 0.30)
			if sz > 0.0 and sx < 0.0:
				if site.mesh("shelter", px, pz, 0.0, 0.0, 4.0):
					var sw := site.world(px, pz)
					site.layout.add_collider(sw.x - 2.0, sw.y, 1.5)
					site.layout.add_collider(sw.x + 2.0, sw.y, 1.5)
			else:
				if site.mesh("planter", px, pz, 0.0, 0.0, 3.5):
					var pw := site.world(px, pz)
					site.layout.add_collider(pw.x - 1.5, pw.y, 1.7)
					site.layout.add_collider(pw.x + 1.5, pw.y, 1.7)
	_scrap(site, mid.x + 8.5, mid.y + 6.0, 5)


# Commuter rail station forecourt beside a Tramway depot: waiting shelters,
# civic planters, lit station lamps, perimeter kerbs, and tucked north-edge parking.
static func _plaza(site: Site, b: UrbanPlan.Block) -> void:
	var wide := b.east - b.west
	var mid := Vector2((b.west + b.east) * 0.5, (b.south + b.north) * 0.5)
	var is_north := b.r == 0
	var far_z := b.north - 1.2 if is_north else b.south + 1.2
	var far_in := -1.0 if is_north else 1.0
	# Concourse row sits cleanly past the 32 m station path line AND outside the depot circle,
	# right in frame behind the depot shed!
	var concourse_z := b.south + 25.5 if is_north else b.north - 25.5
	# Perimeter low kerb walls along the outer edge (leaving corners & middle open).
	for x in _park_walls(b.west, b.east):
		_park_wall(site, x, far_z, 0.0)
	for n in 9:
		var x := b.west + (float(n) + 0.5) * wide / 9.0
		site.prop("bollard", x, b.south + 1.0 if is_north else b.north - 1.0, 0.0)
	# Station lamps, mid-century waiting shelters, and civic planters along the visible concourse!
	for sx: float in [-1.0, 1.0]:
		site.prop("lampLit", mid.x + sx * (wide * 0.36), concourse_z - far_in * 4.0, PI if sx > 0.0 else 0.0)
		site.prop("lampLit", mid.x + sx * (wide * 0.36), far_z + far_in * 4.5, PI if sx > 0.0 else 0.0)
		var sx_pos := mid.x + sx * 19.0
		if site.mesh("shelter", sx_pos, concourse_z, 0.0 if is_north else PI, 0.0, 4.0):
			var sw := site.world(sx_pos, concourse_z)
			site.layout.add_collider(sw.x - 2.0, sw.y, 1.5)
			site.layout.add_collider(sw.x + 2.0, sw.y, 1.5)
		var px_pos := mid.x + sx * 35.0
		if site.mesh("planter", px_pos, concourse_z, 0.0, 0.0, 3.5):
			var pw := site.world(px_pos, concourse_z)
			site.layout.add_collider(pw.x - 1.5, pw.y, 1.7)
			site.layout.add_collider(pw.x + 1.5, pw.y, 1.7)
	# Central station clock/plinth island & neatly parked commuter husks behind the concourse!
	if site.mesh("planter", mid.x, concourse_z, 0.0, 0.0, 3.5):
		var cw := site.world(mid.x, concourse_z)
		site.layout.add_collider(cw.x - 1.5, cw.y, 1.7)
		site.layout.add_collider(cw.x + 1.5, cw.y, 1.7)
	for n in 6:
		var roll := UrbanPlan.dice(b.c * 17 + n, b.r * 13 + 3, 76)
		var hx := mid.x + (float(n) - 2.5) * 9.0
		var hz := far_z + far_in * 7.5
		if roll < 0.78:
			_husk(site, hx, hz, (roll - 0.5) * 0.16, roll * 19.0, false, 1)
	site.prop("crate", mid.x - 27.0, concourse_z - far_in * 2.5, 0.4)
	site.prop("crate", mid.x - 25.6, concourse_z - far_in * 2.0, 0.9)
	site.prop("crate", mid.x + 27.0, concourse_z - far_in * 2.5, 1.2)
	_scrap(site, mid.x, concourse_z + far_in * 7.5, 4)


# Rows of husks behind a low wall, open at every corner, so that no two walls
# make a pocket to drive into, and in the middle of its long sides.
static func _car_park(site: Site, b: UrbanPlan.Block) -> void:
	for side: float in [-1.0, 1.0]:
		for x in _park_walls(b.west, b.east):
			var z := b.south + 0.6 if side < 0.0 else b.north - 0.6
			_park_wall(site, x, z, 0.0)
		for z in _park_walls(b.south, b.north):
			var x := b.west + 0.6 if side < 0.0 else b.east - 0.6
			_park_wall(site, x, z, PI * 0.5)
	var rows := 4
	var deep := b.north - b.south - 18.0
	for row in rows:
		var z := b.south + 9.0 + deep * (float(row) + 0.5) / float(rows)
		var count := int((b.east - b.west - 24.0) / 3.6)
		for n in count:
			var roll := UrbanPlan.dice(b.c * 64 + n, b.r * 8 + row, 65)
			if roll > 0.5 or n % 9 == 4 or n % 9 == 5:
				continue
			var x := b.west + 12.0 + (float(n) + 0.5) * 3.6
			if roll < 0.05:
				site.prop("wreck", x, z, roll * 4.0, WRECK_SCALE)
			else:
				_husk(site, x, z, roll * 0.3, roll * 20.0, false, 1)
	# The cache, in the corner furthest from the path.
	var near := UrbanPlan.path_bz((b.west + b.east) * 0.5)
	_scrap(site, b.west + 7.0 if UrbanPlan.dice(b.c, b.r, 66) < 0.5 else b.east - 7.0, b.north - 6.0 if near < b.south + 20.0 else b.south + 6.0, 6)


# Where the ten-metre pieces of a car park's wall stand along one side of it:
# not at the corners, nor in the middle of a long side.
static func _park_walls(from: float, to: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var length := to - from
	var count := 7 if length > 90.0 else 4
	for n in count:
		if n == 0 or n == count - 1 or count == 7 and n == 3:
			continue
		out.append(from + length * (float(n) + 0.5) / float(count))
	return out


static func _park_wall(site: Site, bx: float, bz: float, yaw: float) -> void:
	var w := site.at(bx, bz, 2.0)
	if w == Vector2.INF:
		return
	site.mesh("kerbwall", bx, bz, yaw)
	var circles := PackedVector3Array()
	for n in 5:
		var off := (float(n) - 2.0) * 2.3
		circles.append(Vector3(w.x + cos(yaw) * off, w.y - sin(yaw) * off, 0.85))
	site.layout.add_colliders(circles)


# What is left where a tower came down: mounds with room to drive between.
static func _rubble(site: Site, b: UrbanPlan.Block) -> void:
	for n in 5:
		for m in 3:
			var roll := UrbanPlan.dice(b.c * 8 + n, b.r * 8 + m, 67)
			var x := b.west + 19.0 + float(n) * 17.4 + (roll - 0.5) * 3.0
			var z := b.south + (b.north - b.south) * (float(m) + 0.5) / 3.0 + (UrbanPlan.dice(b.c * 8 + n, b.r * 8 + m, 68) - 0.5) * 4.0
			if roll > 0.8 or z > b.north - 15.0 or x > b.east - 15.0 or x < b.west + 15.0:
				continue
			site.prop("rockA" if roll < 0.4 else "rockB", x, z, roll * 40.0, 2.2 + roll)
	_scrap(site, (b.west + b.east) * 0.5 + 8.7, (b.south + b.north) * 0.5, 4)


static func _scrap(site: Site, bx: float, bz: float, count: int) -> void:
	var w := site.at(bx, bz, 3.0)
	if w == Vector2.INF:
		return
	var points := PackedVector2Array()
	for n in count:
		var angle := TAU * float(n) / float(count)
		points.append(w + Vector2(sin(angle), cos(angle)) * (1.4 + 0.5 * float(n % 2)))
	site.layout.add_scrap(points)


# --- streets -----------------------------------------------------------------------

static func _husk(site: Site, bx: float, bz: float, heading: float, look: float, gate: bool, circles: int = 2) -> void:
	site.long_thing("husk%d" % (int(look * 17.0) % UrbanProps.HUSK_LOOKS), bx, bz, heading, circles, UrbanProps.HUSK_SPREAD * 2.0, UrbanProps.HUSK_RADIUS if circles > 1 else 1.55, gate)


static func _street(site: Site, s: UrbanPlan.Street) -> void:
	if s.closed:
		_closed_street(site, s)
		return
	var heading := s.heading()
	for piece in s.pieces:
		var p := s.at(piece.u, piece.v)
		match piece.kind:
			UrbanPlan.HUSK:
				_husk(site, p.x, p.y, heading + piece.yaw, piece.look, piece.gate, 1 if s.program == UrbanPlan.JAM and not piece.gate else 2)
			UrbanPlan.WRECK:
				site.prop("wreck", p.x, p.y, heading + piece.yaw, WRECK_SCALE)
			UrbanPlan.BUS:
				site.long_thing("bus", p.x, p.y, heading + piece.yaw, 5, UrbanProps.BUS_SPACING, UrbanProps.BUS_RADIUS, piece.gate)
			UrbanPlan.TRAILER:
				site.long_thing("trailer", p.x, p.y, heading + piece.yaw, 5, UrbanProps.BUS_SPACING, UrbanProps.BUS_RADIUS, piece.gate)
	if s.c >= UrbanPlan.COLUMNS or s.c == 0 and not s.avenue:
		return
	if s.avenue and UrbanPlan.is_approach(s.c, s.r):
		for n in 4:
			for side: float in [-1.0, 1.0]:
				var p := s.at(16.0 + 32.0 * float(n), side * 19.5)
				if site.mesh("floodlight", p.x, p.y, PI * 0.5 if side > 0.0 else -PI * 0.5):
					var w := site.world(p.x, p.y)
					site.layout.add_collider(w.x, w.y, 0.5)
		return
	for lamp in lamps_of(s):
		site.prop("lampLit" if s.on_path else "lamp", lamp.x, lamp.y, lamp.z)
	if s.avenue and s.r == 0:
		for n in 4:
			var p := s.at(16.0 + 32.0 * float(n), 3.6)
			if site.mesh("catenary", p.x, p.y, 0.0, 0.0, 2.0):
				var w := site.world(p.x, p.y)
				site.layout.add_collider(w.x, w.y, 0.4, false)
		return
	# Crates and scrap left on the pavement, and the culvert's grates.
	var edge := s.half - 2.4
	for n in 3:
		var roll := UrbanPlan.dice(s.c * 4 + n, s.r * 2 + (1 if s.avenue else 0), 51)
		if roll < 0.34:
			var p := s.at(lerpf(s.from_u() + 10.0, s.to_u() - 10.0, roll / 0.34), edge if n % 2 == 0 else -edge)
			site.prop("crate", p.x, p.y, roll * 30.0)
			if roll < 0.12:
				site.prop("crate", p.x + 1.3, p.y + 0.4, roll * 50.0)
	if UrbanPlan.dice(s.c, s.r, 53 if s.avenue else 54) < 0.1:
		var u := lerpf(s.from_u() + 12.0, s.to_u() - 12.0, UrbanPlan.dice(s.c, s.r, 55))
		var p := s.at(u, s.lane_at(u))
		_scrap(site, p.x, p.y, 3)
	for grate in grates_of(s):
		site.mesh("grate", grate.x, grate.y, 0.0, 0.05, 1.0)


# Where a street's lamps stand, as (bx, bz, the way they face): every 32 m,
# on alternate pavements.
static func lamps_of(s: UrbanPlan.Street) -> PackedVector3Array:
	var out := PackedVector3Array()
	if s.closed or (s.avenue and UrbanPlan.is_approach(s.c, s.r)):
		return out
	var kerb := (UrbanPlan.WIDE_ROAD if s.avenue and s.r == 0 else (UrbanPlan.AVE_ROAD if s.avenue else UrbanPlan.CROSS_ROAD)) + 1.0
	var count := 3
	var gap := LAMP_EVERY if s.avenue else 22.0
	for n in count:
		var u := s.length * 0.5 + (float(n) - 1.0) * gap
		var side := 1.0 if (n + s.c) % 2 == 0 else -1.0
		var p := s.at(u, side * kerb)
		var yaw := (PI * 0.5 if side > 0.0 else -PI * 0.5) if s.avenue else (PI if side > 0.0 else 0.0)
		out.append(Vector3(p.x, p.y, yaw))
	return out


# The culvert's grates along a street. None on the Tramway or near a depot.
static func grates_of(s: UrbanPlan.Street) -> PackedVector2Array:
	var out := PackedVector2Array()
	if s.closed or (s.avenue and (s.r == 0 or UrbanPlan.is_approach(s.c, s.r))):
		return out
	if s.avenue:
		for u: float in [37.0, 64.0, 91.0]:
			out.append(s.at(u, 0.0))
	else:
		out.append(s.at(UrbanPlan.PITCH_Z * 0.5, 0.0))
	return out


# A street filled in: buses across both mouths and rubble between.
static func _closed_street(site: Site, s: UrbanPlan.Street) -> void:
	var slab := UrbanPlan.closure(s.avenue, s.c, s.r)
	if slab == null:
		return
	_wall_colliders(site, slab)
	var across := 2.6 if s.avenue else 1.8
	var from := s.from_u()
	var to := s.to_u()
	for n in 3 if s.avenue else 2:
		var v := (float(n) - (1.0 if s.avenue else 0.5)) * (s.half * 2.0 - 0.6) / (3.0 if s.avenue else 2.0)
		for end in 2:
			var p := s.at((from + 1.6) if end == 0 else (to - 1.6), v)
			# Lengthwise across the street, its stripes outward.
			var yaw := (-PI * 0.5 if end == 0 else PI * 0.5) if s.avenue else (PI if end == 0 else 0.0)
			site.mesh("stack", p.x, p.y, yaw, 0.0, 3.0, Vector3(0.82 if s.avenue else 0.87, 1.0, 1.0))
	var u := from + 9.0
	var n := 0
	while u < to - 7.0:
		var roll := UrbanPlan.dice(s.c * 16 + n, s.r, 57)
		var p := s.at(u, (roll - 0.5) * 3.0)
		site.mesh("berm", p.x, p.y, roll * TAU, -0.2, 3.0, Vector3(across, 1.0, across * 0.8))
		if s.avenue:
			var q := s.at(u + 3.0, s.half * (0.62 if n % 2 == 0 else -0.62))
			site.mesh("berm", q.x, q.y, roll * 9.0, -0.4, 3.0, Vector3(1.3, 0.9, 1.3))
		u += 9.0
		n += 1


static func _junction(site: Site, c: int, r: int) -> void:
	var bx := UrbanPlan.column_bx(c)
	var bz := UrbanPlan.row_bz(r)
	if c < 1 or c >= UrbanPlan.COLUMNS:
		return
	if UrbanPlan.is_circus(c, r):
		if site.mesh("plinth", bx, bz, UrbanPlan.dice(c, r, 58) * TAU):
			var w := site.world(bx, bz)
			site.layout.add_collider(w.x, w.y, UrbanPlan.ISLAND, true, true)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var p := Vector2(bx + sx * (UrbanPlan.CROSS_HALF + 8.0), bz + sz * (UrbanPlan.AVE_HALF + 8.0))
				site.prop("bollard", p.x - sx * 2.6, p.y + sz * 0.2, 0.0)
				site.prop("bollard", p.x + sx * 0.2, p.y - sz * 2.6, 0.0)
		return
	if r == 0:
		# A level crossing: a post on each side of the track.
		for side: float in [-1.0, 1.0]:
			site.mesh("crossing", bx + side * (UrbanPlan.CROSS_HALF - 1.6), side * -7.4, 0.0 if side < 0.0 else PI)
		return
	if UrbanPlan.is_approach(c, r):
		return
	# Dead signals on two corners, over the stop lines.
	var half := UrbanPlan.half_of(c, r, true)
	if UrbanPlan.dice(c, r, 59) < 0.7:
		site.prop("signal", bx + UrbanPlan.CROSS_HALF - 1.4, bz + half - 1.2, PI)
	if UrbanPlan.dice(c, r, 60) < 0.7:
		site.prop("signal", bx - UrbanPlan.CROSS_HALF + 1.4, bz - half + 1.2, 0.0)
	site.mesh("cover", bx, bz, 0.0, 0.05)
	if UrbanPlan.dice(c, r, 56) < 0.16:
		site.mesh("stair", bx + UrbanPlan.CROSS_HALF + 9.0, bz - half + 2.6, PI * 0.5)


# Each turn of the path is told twice: arrows painted on the road before it,
# and boards of chevrons on the far side of it.
static func _turn_signs(site: Site, bx: float, turn: Vector2) -> void:
	var up := 1.0 if turn.y > turn.x else -1.0
	var large := Vector3(1.25, 1.25, 1.25)
	# Every board leans toward the camera, which looks north whichever way the
	# car comes, so a turn north or south is told by chevrons up or down it.
	for v: float in [-11.5, 11.5]:
		site.mesh("chevronsUp" if up > 0.0 else "chevronsDown", bx + UrbanPlan.CROSS_HALF + 6.0, turn.x + v, 0.0, 0.0, 1.0, large)
	for back: float in [30.0, 62.0]:
		site.paint("arrowL" if up > 0.0 else "arrow", bx - back, turn.x - 2.5, PI * 0.5, 1.9)
	site.mesh("chevrons", bx - 1.0, turn.y + up * (UrbanPlan.AVE_HALF + (5.0 if up > 0.0 else 2.0)), 0.0, 0.0, 1.0, large)
	site.paint("arrow" if up > 0.0 else "arrowL", bx + up * 2.0, turn.y - up * 34.0, 0.0 if up > 0.0 else PI, 1.9)


# --- the Ring Road (west of Cross Street 0, framing both Urban outposts) ---

static func _ring_road(site: Site, at: Vector2, r0: int, r1: int) -> void:
	var ring_x := 54.0 # centre of the 4-lane North-South Ring Road boulevard
	var start_bz := UrbanPlan.start_bz()
	# 1) Tramway continuation west across the ring road (bz = 0): catenary masts,
	#    level-crossing posts at the boulevard, and lit lamps along the carriageways.
	if at.y < 32.0 and at.y + site.layout.size > -32.0:
		for bx: float in [-16.0, 16.0, 82.0]:
			if site.mesh("catenary", bx, 3.6, 0.0, 0.0, 2.0):
				var cw := site.world(bx, 3.6)
				site.layout.add_collider(cw.x, cw.y, 0.4, false)
		for side: float in [-1.0, 1.0]:
			site.mesh("crossing", ring_x + side * 13.5, side * -7.4, 0.0 if side < 0.0 else PI, 0.0, 1.5)
			for bx: float in [24.0, 80.0]:
				site.prop("lampLit", bx, side * 18.2, PI * 0.5 if side > 0.0 else -PI * 0.5)

	# 2) Per-row Ring Road boulevard furniture & esplanade staging islands (bx = 16..88).
	for r in range(r0 - 1, r1 + 2):
		var row_z := UrbanPlan.row_bz(r)
		var is_tram := r == 0
		var half := UrbanPlan.WIDE_HALF if is_tram else UrbanPlan.AVE_HALF
		# Intersection traffic signals & street lamps flanking the Ring Road crossings.
		if not is_tram:
			site.prop("signal", ring_x + 12.8, row_z + half - 1.4, PI)
			site.prop("signal", ring_x - 12.8, row_z - half + 1.4, 0.0)
		for n in 2:
			var lz := row_z + 32.0 + float(n) * 32.0
			site.prop("lampLit", ring_x - 13.0, lz, 0.0)
			site.prop("lampLit", ring_x + 13.0, lz, PI)

		# Staging esplanade between the Ring Road (bx = 69) and Cross Street 0 (bx = 89.5),
		# between avenues: transit shelters, planters, bollards, crates & parked husks.
		var mid_z := row_z + UrbanPlan.PITCH_Z * 0.5
		var clear_path := absf(mid_z - start_bz) < 16.0
		var es_x := 79.0
		if not clear_path:
			for dz: float in [-18.0, 18.0]:
				var pz := mid_z + dz
				if site.mesh("planter", es_x, pz, PI * 0.5, 0.0, 4.0):
					var pw := site.world(es_x, pz)
					site.layout.add_collider(pw.x, pw.y - 1.5, 1.7)
					site.layout.add_collider(pw.x, pw.y + 1.5, 1.7)
			if site.mesh("shelter", es_x, mid_z, -PI * 0.5, 0.0, 5.0):
				var sw := site.world(es_x, mid_z)
				site.layout.add_collider(sw.x, sw.y - 2.0, 1.5)
				site.layout.add_collider(sw.x, sw.y + 2.0, 1.5)
			site.prop("bollard", es_x - 6.0, mid_z - 9.0, 0.0)
			site.prop("bollard", es_x - 6.0, mid_z + 9.0, 0.0)
			site.prop("bollard", es_x + 6.0, mid_z - 9.0, 0.0)
			site.prop("bollard", es_x + 6.0, mid_z + 9.0, 0.0)
			site.prop("crate", es_x + 3.6, mid_z + 6.0, 0.3)
			site.prop("crate", es_x + 4.8, mid_z + 6.6, 0.8)

		# West staging bays (bx = 16..37, between the outposts and the Ring Road!):
		# keep the rail-outpost launch lane (bz ~ 30) and path-outpost launch lane wide open.
		for bay in 2:
			var bz_bay := row_z + (28.0 if bay == 0 else 68.0)
			if absf(bz_bay - 30.0) < 15.0 or absf(bz_bay - start_bz) < 16.0:
				# Along the launch corridors themselves, place only clean flanking bollard/barrier guides
				# well off to the outer sides (leaving a generous 24 m runway).
				continue
			var roll := UrbanPlan.dice(r * 7 + bay, 19, 91)
			if roll < 0.38:
				_husk(site, 28.0, bz_bay - 2.5, PI * 0.5 + (roll - 0.2) * 0.25, roll * 21.0, false, 1)
				_husk(site, 28.0, bz_bay + 3.2, PI * 0.5 + (roll - 0.1) * 0.2, roll * 37.0, false, 1)
				site.prop("crate", 22.0, bz_bay, roll * 10.0)
			elif roll < 0.72:
				if site.mesh("planter", 29.0, bz_bay, 0.0, 0.0, 4.0):
					var pw := site.world(29.0, bz_bay)
					site.layout.add_collider(pw.x - 1.5, pw.y, 1.7)
					site.layout.add_collider(pw.x + 1.5, pw.y, 1.7)
				site.prop("bollard", 23.0, bz_bay - 3.0, 0.0)
				site.prop("bollard", 23.0, bz_bay + 3.0, 0.0)
			else:
				site.long_thing("bus" if roll < 0.86 else "trailer", 28.0, bz_bay, 0.0, 5, UrbanProps.BUS_SPACING, UrbanProps.BUS_RADIUS, false)
			_park_wall(site, 36.5, bz_bay, PI * 0.5)
		# Staging bay framing immediately north of the Rail Outpost apron (r == 0),
		# strictly on the concrete apron (never on the Tramway asphalt lane).
		if is_tram:
			for sz: float in [49.0, 59.0]:
				if absf(sz - start_bz) > 16.0:
					_husk(site, 24.0, sz, PI * 0.5, sz * 0.7, false, 1)
			_park_wall(site, 24.0, 44.5, 0.0)
			site.prop("crate", 17.5, 46.5, 0.4)
			site.prop("crate", 19.0, 47.0, 1.1)
			if site.mesh("planter", 31.0, 48.0, 0.0, 0.0, 3.0):
				var pw := site.world(31.0, 48.0)
				site.layout.add_collider(pw.x - 1.5, pw.y, 1.7)
				site.layout.add_collider(pw.x + 1.5, pw.y, 1.7)


# --- the Institute -----------------------------------------------------------------

# The blast wall, its two gates, and the walled yards behind them where the
# outposts stand — dressed with floodlights, security barriers, and staging convoys.
static func _institute(site: Site, at: Vector2) -> void:
	var size := site.layout.size
	var slabs: Array[UrbanPlan.Slab] = []
	UrbanPlan._end_slabs(at.x + size * 0.5, at.y + size * 0.5, size, slabs)
	for slab in slabs:
		_wall_colliders(site, slab)
	var x := UrbanPlan.WALL_AT + 1.4
	var yards := UrbanPlan.yards()
	for n in range(int(floor(at.y / 16.0)), int(floor((at.y + size) / 16.0)) + 1):
		var bz := (float(n) + 0.5) * 16.0
		var gap := false
		for yard in yards:
			gap = gap or absf(bz - yard.z) < UrbanPlan.GATE_HALF + 8.0
		if not gap:
			site.mesh("panel", x, bz, -PI * 0.5)
	for yard in yards:
		site.mesh("gatehouse", x, yard.z, -PI * 0.5)
		for side: float in [-1.0, 1.0]:
			site.mesh("panel", x, yard.z + side * (UrbanPlan.GATE_HALF + 9.6), -PI * 0.5, 0.0, 1.0, Vector3(1.0, 1.0, 1.0))
		for n in range(int(floor((at.x - x) / 16.0)), int(floor((at.x + size - x) / 16.0)) + 1):
			var bx := x + (float(n) + 0.5) * 16.0
			if n < 0 or bx > UrbanPlan.YARD_TO:
				continue
			site.mesh("panel", bx, yard.x - 1.0, 0.0)
			site.mesh("panel", bx, yard.y + 1.0, 0.0)
			# Interior yard lighting, security barriers & neatly staged convoy bays
			# along the north/south walls (leaving a wide central drive corridor clear).
			if bx > x + 14.0 and bx < UrbanPlan.YARD_TO - 14.0:
				if n % 2 == 1:
					if site.mesh("floodlight", bx, yard.z + 18.0, PI * 0.5, 0.0, 3.0):
						var w0 := site.world(bx, yard.z + 18.0)
						site.layout.add_collider(w0.x, w0.y, 0.5)
					if site.mesh("floodlight", bx, yard.z - 18.0, -PI * 0.5, 0.0, 3.0):
						var w1 := site.world(bx, yard.z - 18.0)
						site.layout.add_collider(w1.x, w1.y, 0.5)
				if n % 2 == 0:
					site.prop("bollard", bx, yard.z - 13.5, 0.0)
					site.prop("bollard", bx, yard.z + 13.5, 0.0)
				if n % 2 == 1 and n >= 1:
					var north_bay := yard.z + 25.0
					if north_bay < yard.y - 6.0:
						if n % 4 == 1:
							site.long_thing("trailer" if n % 3 == 0 else "bus", bx, north_bay, PI * 0.5, 5, UrbanProps.BUS_SPACING, UrbanProps.BUS_RADIUS, false)
						else:
							_husk(site, bx - 3.0, north_bay, 0.0, float(n) * 3.1, false, 1)
							_husk(site, bx + 3.0, north_bay, 0.0, float(n) * 5.7, false, 1)
						site.prop("crate", bx - 6.0, north_bay - 4.0, 0.4)
						site.prop("crate", bx + 6.0, north_bay - 4.0, 1.0)
				if n % 3 == 1:
					if site.mesh("barrier", bx, yard.z + 15.5, 0.0, 0.0, 2.5):
						var b0 := site.world(bx, yard.z + 15.5)
						site.layout.add_collider(b0.x - 1.2, b0.y, 0.9)
						site.layout.add_collider(b0.x + 1.2, b0.y, 0.9)
					if site.mesh("barrier", bx, yard.z - 15.5, 0.0, 0.0, 2.5):
						var b1 := site.world(bx, yard.z - 15.5)
						site.layout.add_collider(b1.x - 1.2, b1.y, 0.9)
						site.layout.add_collider(b1.x + 1.2, b1.y, 0.9)
		for n in int((yard.y - yard.x) / 16.0):
			site.mesh("panel", UrbanPlan.YARD_TO + 1.0, yard.x + (float(n) + 0.5) * 16.0, PI * 0.5)
