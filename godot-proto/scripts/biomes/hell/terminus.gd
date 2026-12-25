class_name HellTerminus
extends BiomeHazard

# The Terminus: the round pit the Slag Road and the railway both end in, where
# the Prime Mover stands (prime_mover.gd). An iron floor, painted by the ground
# shader (`iron_plate`), inside a roundhouse: a ring of engine stalls with iron
# doors that raiders are rolled out of, a West Gate of two tusks for the road
# and a portal for the line. When the fight starts a portcullis of ribs drops
# across both.
#
# The buildings and their colliders are laid with the chunks. This hazard
# draws what moves: the stall doors and the portcullises.

const FACE := 92.0 # metres from the middle to the inside of the wall
const TURNTABLE := 16.0
const SLOTS := 24 # panels round the wall; the odd ones are stalls
const SLOT := TAU / float(SLOTS)
const GATE_SLOT := 18 # due west
const OPENING := 0.115 # radians either side of a way in that hold no wall
const WALL := "hell_wall"
const STALL := "hell_stall"
const TUSKS := "hell_tusks"
const PORTAL := "hell_portal"
const DOOR_WIDTH := 11.0
const DOOR_HEIGHT := 7.0
const DOOR_SECONDS := 0.7
const DROP_SECONDS := 0.6

const IRON := Color(0.15, 0.125, 0.135)
const IRON_LIGHT := Color(0.26, 0.21, 0.21)
const BRICK := Color(0.27, 0.12, 0.1)

var lights: HellLights
var sealed := false

var _doors: SimMath.InstanceBatch
var _ribs: SimMath.InstanceBatch
var _open := {} # stall slot -> seconds it is still to stand open
var _raised := {} # stall slot -> how far up its door is, 0 to 1
var _dropped := 0.0
var _bars: Array[int] = []


static func centre() -> Vector2:
	var pit := Route.terminus()
	return Vector2(pit.x, pit.y)


# The heading from the middle of the pit to where the railway comes in.
static func rail_heading() -> float:
	var pit := centre()
	var stop := Route.rail_at(Route.rail_length())
	return atan2(stop.x - pit.x, stop.y - pit.y)


static func _way_in(heading: float) -> bool:
	return absf(SimMath.wrap_angle(heading + PI * 0.5)) < OPENING or absf(SimMath.wrap_angle(heading - rail_heading())) < OPENING


# Slots that hold a stall: the odd ones, but for the one the line comes in by.
static func stalls() -> Array[int]:
	var out: Array[int] = []
	var rail := rail_heading()
	for n in range(1, SLOTS, 2):
		if absf(SimMath.wrap_angle(float(n) * SLOT - rail)) > SLOT * 0.8:
			out.append(n)
	return out


# In front of a stall's door, facing out of it: (x, z, heading).
static func stall_mouth(slot: int, out_by: float = 5.0) -> Vector3:
	var pit := centre()
	var a := float(slot) * SLOT
	return Vector3(pit.x + sin(a) * (FACE - out_by), pit.y + cos(a) * (FACE - out_by), SimMath.wrap_angle(a + PI))


static func meshes() -> Dictionary:
	return {WALL: _wall_mesh(), STALL: _stall_mesh(), TUSKS: _tusk_mesh(), PORTAL: _portal_mesh()}


# Every panel is built with its face at z = 0, looking along +Z at the middle.
static func _wall_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	kit.box(Vector3(24.6, 7.0, 2.4), Vector3(0.0, 2.4, -1.4), BRICK)
	kit.box(Vector3(24.8, 0.8, 3.2), Vector3(0.0, 6.1, -1.4), IRON)
	kit.box(Vector3(24.6, 1.2, 0.5), Vector3(0.0, 0.5, 0.0), IRON_LIGHT)
	for n in 4:
		kit.box(Vector3(1.0, 7.4, 1.0), Vector3(-9.3 + 6.2 * float(n), 2.6, 0.0), IRON)
	for n in 3:
		kit.box(Vector3(2.6, 1.1, 0.3), Vector3(-6.2 + 6.2 * float(n), 3.7, -0.2), BiomeProps._self_lit(Color(0.7, 0.14, 0.05), 0.6))
	return kit.build()


static func _stall_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	var side := (24.6 - DOOR_WIDTH) * 0.5
	for hand: float in [-1.0, 1.0]:
		kit.box(Vector3(side, 9.0, 3.0), Vector3((DOOR_WIDTH + side) * 0.5 * hand, 3.4, -1.7), BRICK)
		kit.box(Vector3(1.1, 9.4, 1.0), Vector3((DOOR_WIDTH * 0.5 + 0.5) * hand, 3.6, 0.0), IRON_LIGHT)
		kit.cylinder(1.7, 2.1, 4.0, 8, Vector3(9.0 * hand, 9.6, -3.6), IRON)
	kit.box(Vector3(24.8, 1.7, 3.6), Vector3(0.0, 8.2, -1.7), IRON)
	kit.box(Vector3(DOOR_WIDTH + 1.6, 0.4, 0.5), Vector3(0.0, 7.5, 0.3), BiomeProps._self_lit(Color(1.0, 0.36, 0.1), 0.7))
	kit.box(Vector3(24.8, 0.8, 10.0), Vector3(0.0, 8.6, -7.0), IRON, Vector3(0.05, 0.0, 0.0))
	# What the door hides: the dark, and an engine nobody finished.
	kit.box(Vector3(DOOR_WIDTH, 9.0, 0.4), Vector3(0.0, 3.4, -9.0), Color(0.02, 0.012, 0.015))
	kit.cylinder(4.2, 4.2, 3.0, 10, Vector3(0.0, 3.4, -7.0), IRON, Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(3.8, 1.4, 1.4), Vector3(0.0, 0.9, -5.8), IRON_LIGHT)
	kit.cylinder(1.4, 1.4, 0.3, 8, Vector3(0.0, 4.1, -5.4), BiomeProps._self_lit(Color(0.8, 0.12, 0.05), 0.8), Vector3(PI * 0.5, 0.0, 0.0))
	return kit.build()


# The West Gate: two tusks 20 m tall, hung with lanterns.
static func _tusk_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	for hand: float in [-1.0, 1.0]:
		var at := func(x: float, y: float) -> Vector3: return Vector3(x * hand, y, -2.0)
		kit.tube([at.call(11.4, -2.0), at.call(12.6, 5.0), at.call(11.6, 11.0), at.call(8.0, 16.4), at.call(2.6, 19.6)] as Array[Vector3], [Vector2(1.9, 1.9), Vector2(1.7, 1.7), Vector2(1.35, 1.35), Vector2(0.9, 0.9), Vector2(0.2, 0.2)] as Array[Vector2], Vector3(0.0, 0.0, 1.0), [SlagRoad.BONE_DARK, SlagRoad.OLD_BONE, SlagRoad.OLD_BONE, SlagRoad.OLD_BONE], 8)
		kit.box(Vector3(3.6, 8.4, 3.2), Vector3(12.6 * hand, 2.6, -2.2), IRON)
		for n in 3:
			var hung: Vector3 = [Vector3(11.0, 8.8, -1.0), Vector3(9.4, 12.2, -1.0), Vector3(6.4, 14.8, -1.0)][n]
			kit.box(Vector3(0.08, 1.4, 0.08), Vector3(hung.x * hand, hung.y + 0.9, hung.z), IRON)
			kit.cylinder(0.8, 0.9, 0.9, 7, Vector3(hung.x * hand, hung.y, hung.z), BiomeProps._self_lit(SlagRoad.LAMP, 1.0))
	return kit.build()


static func _portal_mesh() -> ArrayMesh:
	var kit := ModelKit.new()
	for hand: float in [-1.0, 1.0]:
		kit.box(Vector3(3.4, 10.0, 3.6), Vector3(11.6 * hand, 3.6, -2.0), BRICK)
		kit.box(Vector3(1.2, 10.4, 1.2), Vector3(10.0 * hand, 3.8, 0.0), IRON_LIGHT)
	kit.box(Vector3(26.6, 2.2, 4.0), Vector3(0.0, 9.6, -2.0), IRON)
	for hand: float in [-1.0, 1.0]:
		kit.cylinder(1.2, 1.2, 0.5, 9, Vector3(4.0 * hand, 9.6, 0.2), BiomeProps._self_lit(Color(1.0, 0.1, 0.06), 1.0), Vector3(PI * 0.5, 0.0, 0.0))
	return kit.build()


# --- laid with the chunks ---

static func lay_out(layout: ChunkLayout) -> void:
	var pit := centre()
	var mid := layout.mid()
	if pit == Vector2.ZERO or mid.distance_to(pit) > FACE + 70.0:
		return
	var rail := rail_heading()
	for n in SLOTS:
		var heading := float(n) * SLOT
		if n == GATE_SLOT:
			_stand(layout, TUSKS, -PI * 0.5)
		elif absf(SimMath.wrap_angle(heading - rail)) > SLOT * 0.8:
			_stand(layout, STALL if n % 2 == 1 else WALL, heading)
	_stand(layout, PORTAL, rail)
	for n in 96:
		var heading := TAU * float(n) / 96.0
		if not _way_in(heading):
			layout.add_collider(pit.x + sin(heading) * (FACE + 4.4), pit.y + cos(heading) * (FACE + 4.4), 4.6)
	for way: float in [-PI * 0.5, rail]:
		for hand: float in [-1.0, 1.0]:
			var a := way + (OPENING + 0.02) * hand
			layout.add_collider(pit.x + sin(a) * (FACE + 2.0), pit.y + cos(a) * (FACE + 2.0), 2.2)


static func _stand(layout: ChunkLayout, mesh: String, heading: float) -> void:
	var pit := centre()
	var x := pit.x + sin(heading) * FACE
	var z := pit.y + cos(heading) * FACE
	if layout.inside(x, z):
		layout.add_mesh(mesh, SimMath.sim_transform(x, _footing(heading), z, heading + PI))


# The lowest ground under a panel, so that none of it hangs in the air.
static func _footing(heading: float) -> float:
	var pit := centre()
	var low := INF
	for off: float in [-0.12, 0.0, 0.12]:
		low = minf(low, DesertTerrain.ground_height(pit.x + sin(heading + off) * FACE, pit.y + cos(heading + off) * FACE))
	return low


# --- what moves ---

func build(ctx: BiomeContext) -> void:
	var kit := ModelKit.new()
	kit.box(Vector3(DOOR_WIDTH, DOOR_HEIGHT + 1.0, 0.5), Vector3(0.0, (DOOR_HEIGHT - 1.0) * 0.5, -0.9), IRON_LIGHT)
	for n in 5:
		kit.box(Vector3(DOOR_WIDTH - 0.4, 0.3, 0.3), Vector3(0.0, 0.3 + 1.5 * float(n), -0.6), IRON)
	kit.box(Vector3(0.3, DOOR_HEIGHT, 0.3), Vector3(0.0, 3.3, -0.6), IRON)
	_doors = add_batch(kit.build(), 12)
	_doors.node.material_override = ctx.world.scenery_material()
	kit = ModelKit.new()
	for n in 9:
		var x := (float(n) - 4.0) * 2.5
		kit.tube([Vector3(x, -0.6, 0.0), Vector3(x + 0.2, 4.0, 0.25), Vector3(x, 8.4, 0.0)], [Vector2(0.16, 0.16), Vector2(0.4, 0.4), Vector2(0.5, 0.5)], Vector3(1.0, 0.0, 0.0), SlagRoad.OLD_BONE if n % 2 == 0 else SlagRoad.BONE_DARK, 6)
	kit.box(Vector3(22.0, 0.5, 0.4), Vector3(0.0, 2.4, 0.3), IRON)
	kit.box(Vector3(22.0, 0.5, 0.4), Vector3(0.0, 5.6, 0.3), IRON)
	_ribs = add_batch(kit.build(), 2)
	_ribs.node.material_override = ctx.world.scenery_material()


func enter(ctx: BiomeContext) -> void:
	_open.clear()
	_raised.clear()
	unseal(ctx)
	_dropped = 0.0
	var pit := Route.terminus()
	ctx.main._look.ground_material.set_shader_parameter("iron_plate", Vector4(pit.x, -pit.y, FACE + 1.0 if pit.z > 0.0 else 0.0, TURNTABLE))


func exit(ctx: BiomeContext) -> void:
	unseal(ctx)
	ctx.main._look.ground_material.set_shader_parameter("iron_plate", Vector4.ZERO)


# Drops the ribs across both ways in.
func seal(ctx: BiomeContext) -> void:
	if sealed:
		return
	sealed = true
	_dropped = 0.0
	var pit := centre()
	for way: float in [-PI * 0.5, rail_heading()]:
		for n in 6:
			var a := way + (float(n) - 2.5) * 0.043
			_bars.append(ctx.world.add_collider(pit.x + sin(a) * (FACE + 2.4), pit.y + cos(a) * (FACE + 2.4), 2.6))
	ctx.world.refresh_colliders()
	ctx.audio.play(HellSounds.BAND, 0.9, 0.7)
	ctx.shake(0.7)


func unseal(ctx: BiomeContext) -> void:
	sealed = false
	for id in _bars:
		ctx.world.remove_collider(id)
	_bars.clear()


func open_stall(slot: int, seconds: float) -> void:
	_open[slot] = maxf(float(_open.get(slot, 0.0)), seconds)


func update(dt: float, _ctx: BiomeContext) -> void:
	if sealed:
		_dropped = minf(1.0, _dropped + dt / DROP_SECONDS)
	for slot: int in _open.keys():
		_open[slot] = float(_open[slot]) - dt
		if float(_open[slot]) <= 0.0:
			_open.erase(slot)
		else:
			_raised[slot] = minf(1.0, float(_raised.get(slot, 0.0)) + dt / DOOR_SECONDS)
	for slot: int in _raised.keys():
		if not _open.has(slot):
			_raised[slot] = float(_raised[slot]) - dt / DOOR_SECONDS
			if float(_raised[slot]) <= 0.0:
				_raised.erase(slot)


func draw(time_s: float, ctx: BiomeContext) -> void:
	var pit := centre()
	if ctx.distance_to_car(pit.x, pit.y) > 260.0:
		return
	for slot in stalls():
		var a := float(slot) * SLOT
		var up := float(_raised.get(slot, 0.0))
		var x := pit.x + sin(a) * FACE
		var z := pit.y + cos(a) * FACE
		if SimMath.in_view(x, z, 14.0):
			_doors.push(x, _footing(a) + up * (DOOR_HEIGHT - 0.6), z, a + PI)
			if up > 0.0:
				lights.glow(x - sin(a) * 1.5, _footing(a) + 3.0, z - cos(a) * 1.5, Color(1.0, 0.4, 0.14) * up, 9.0)
	for way: float in [-PI * 0.5, rail_heading()]:
		var x := pit.x + sin(way) * (FACE + 1.0)
		var z := pit.y + cos(way) * (FACE + 1.0)
		if sealed and SimMath.in_view(x, z, 14.0):
			_ribs.push(x, _footing(way) + 9.0 * (1.0 - _dropped * _dropped), z, way + PI)
	# The gate's own lamps.
	for hand: float in [-1.0, 1.0]:
		for n in 3:
			var hung: Vector2 = [Vector2(11.0, 8.8), Vector2(9.4, 12.2), Vector2(6.4, 14.8)][n]
			var strength := 0.8 + 0.2 * sin(time_s * 5.0 + float(n) * 2.0 + hand)
			lights.glow(pit.x - FACE - 1.0, _footing(-PI * 0.5) + hung.y, pit.y + hung.x * hand, SlagRoad.LAMP * (0.7 * strength), 4.2)
	lights.pool(pit.x - FACE, pit.y, 16.0, Color(0.3, 0.15, 0.05))
