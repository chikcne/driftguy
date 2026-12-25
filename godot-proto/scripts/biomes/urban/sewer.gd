class_name UrbanSewer
extends BiomeHazard

# What lives under the city. The Culvert Worm runs beneath the streets and can
# only come up through a grate, so each grate it passes rattles and jets steam:
# a run of steam down the street is where it is and which way it is going. The
# Trunk is the old one, and only the covers in the middle of junctions are wide
# enough for it. Rats come out in a tide when either is about. The worms'
# steering is the sandworm's (MonsterSystem); this says where they may come up.

const CULVERT := "urban_culvert"
const TRUNK := "urban_trunk"
const RAT := "urban_rat"

const GRATE_REACH := 24.0 # how far from where it wants to be it will take a grate
const COVER_REACH := 46.0
const STEAM_AGAIN := 1.6
const STEAM_NEAR := 15.0
const PALE := Color(0.95, 0.98, 1.05)
const SICKLY := Color(0.5, 1.0, 0.62)

# Jets that are up now: grate -> seconds left.
static var _jets := {}
static var _puffs: Array[Vector3] = [] # (x, z, how hard) of steam to be let go this frame

var _glow: SimMath.InstanceBatch


static func culvert() -> Dictionary:
	return {
		"id": CULVERT, "of": "worm", "name": "Culvert Worm", "tint": PALE,
		"glows": [[Vector3(0.0, 2.0, 0.0), SICKLY, 2.4]],
		"traits": {"warn_seconds": 1.3, "strike_point": nearest_grate, "furrow": _pass_under, "breached": _burst.bind(1.0)},
	}


static func trunk() -> Dictionary:
	return {
		"id": TRUNK, "of": "elderworm", "name": "The Trunk", "tint": Color(0.8, 0.88, 0.92),
		"glows": [[Vector3(0.0, 3.0, 0.0), SICKLY, 5.0]],
		"traits": {"warn_seconds": 1.7, "strike_range": 48.0, "strike_point": nearest_cover, "furrow": _pass_under, "breached": _burst.bind(2.0)},
	}


# --- where they may come up ---

static func nearest_grate(x: float, z: float) -> Vector2:
	var at := UrbanPlan.local(x, z)
	return _nearest(at, _grates_round(at), GRATE_REACH)


static func nearest_cover(x: float, z: float) -> Vector2:
	var at := UrbanPlan.local(x, z)
	var c := UrbanPlan.column_near(at.x)
	var r := UrbanPlan.row_near(at.y)
	if c < 1 or c >= UrbanPlan.COLUMNS or r == 0 or UrbanPlan.is_circus(c, r):
		return Vector2.INF
	return _nearest(at, PackedVector2Array([Vector2(UrbanPlan.column_bx(c), UrbanPlan.row_bz(r))]), COVER_REACH)


static func _grates_round(at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var off := UrbanLanes.off_streets(at.x, at.y)
	var row := UrbanPlan.row_near(at.y)
	var column := UrbanPlan.column_near(at.x)
	var avenue := Vector2i(1, row)
	var cross := Vector2i(0, column)
	if off.x < 30.0:
		var n := UrbanLanes.stretch(avenue, at.x)
		for m in [n - 1, n, n + 1]:
			if UrbanLanes.exists(avenue, m):
				out.append_array(UrbanLayout.grates_of(UrbanLanes.street_of(avenue, m)))
	if off.y < 30.0:
		var n := UrbanLanes.stretch(cross, at.y)
		if UrbanLanes.exists(cross, n):
			out.append_array(UrbanLayout.grates_of(UrbanLanes.street_of(cross, n)))
	return out


static func _nearest(at: Vector2, from: PackedVector2Array, reach: float) -> Vector2:
	var best := reach * reach
	var found := Vector2.INF
	for p in from:
		var far := p.distance_squared_to(at)
		if far < best:
			best = far
			found = UrbanPlan.world_of(p)
	return found


# --- steam ---

static func _pass_under(x: float, z: float) -> void:
	if not SimMath.in_view(x, z, 20.0):
		return
	var at := UrbanPlan.local(x, z)
	var grate := _nearest(at, _grates_round(at), STEAM_NEAR)
	if not grate.is_finite():
		grate = nearest_cover(x, z)
		if not grate.is_finite() or grate.distance_to(Vector2(x, z)) > STEAM_NEAR:
			return
	var key := Vector2i(grate)
	if _jets.has(key):
		return
	_jets[key] = STEAM_AGAIN
	_puffs.append(Vector3(grate.x, grate.y, 1.0))


static func _burst(worm: EnemySystem.Enemy, size: float) -> void:
	for n in int(4.0 * size):
		var a := TAU * float(n) / (4.0 * size)
		_puffs.append(Vector3(worm.x + sin(a) * 2.4 * size, worm.z + cos(a) * 2.4 * size, 1.5))


func build(_ctx: BiomeContext) -> void:
	_glow = add_batch(ModelKit.new().box(Vector3(2.2, 0.08, 2.2), Vector3.ZERO, SICKLY).build(), 12, true)


func enter(_ctx: BiomeContext) -> void:
	_jets.clear()
	_puffs.clear()


func update(dt: float, ctx: BiomeContext) -> void:
	for key: Vector2i in _jets.keys():
		_jets[key] = float(_jets[key]) - dt
		if float(_jets[key]) <= 0.0:
			_jets.erase(key)
	for puff in _puffs:
		if not ctx.in_view(puff.x, puff.y, 8.0):
			continue
		for _n in int(5.0 * puff.z):
			ctx.smoke.emit(
				SmokeSystem.PUFF_MIST, puff.x + SimMath.rand_signed(0.6), ctx.ground(puff.x, puff.y) + 0.3, puff.y + SimMath.rand_signed(0.6),
				SimMath.rand_signed(0.9), randf_range(5.0, 10.0) * puff.z, SimMath.rand_signed(0.9),
				0.7, 1.7, randf_range(0.7, 1.1), 0.7, 0.3,
			)
		ctx.audio.monster_spit(ctx.loudness(puff.x, puff.y) * 0.4)
	_puffs.clear()


func draw(time_s: float, ctx: BiomeContext) -> void:
	for key: Vector2i in _jets:
		var left := float(_jets[key]) - STEAM_AGAIN + 0.6
		if left > 0.0:
			_glow.push(float(key.x), ctx.ground(key.x, key.y) + 0.16 + 0.05 * sin(time_s * 60.0), float(key.y))
			UrbanGlow.pool(key.x, key.y, 4.5, SICKLY * (0.8 * left / 0.6))


# --- rats ---

# The tide's release: out of the arm of the next junction and across the
# avenue in front of the car, three abreast. Three times in ten they come up
# the avenue at it instead.
static func loose_rats(threat: EnemySystem.Threat, ctx: BiomeContext) -> void:
	var from := Vector3.INF
	if randf() < 0.7:
		from = UrbanLanes.side_arm(ctx, 1.0 if randf() < 0.5 else -1.0, 0.0)
	if from == Vector3.INF:
		from = UrbanLanes.down_street(ctx, 1.0, 100.0, 0.0)
	if from == Vector3.INF:
		return
	UrbanLanes.stand_in_file(threat.members, Vector2(from.x, from.y), from.z, 3, 2.0, 1.7, ctx)


static func rat(kit: ModelKit) -> void:
	var fur := Color(0.45, 0.38, 0.36)
	var skin := Color(0.95, 0.6, 0.6)
	kit \
		.blob(0.5, Vector3(0.0, 0.5, -0.1), fur, Vector3(0.75, 0.75, 1.5), 0.08) \
		.blob(0.3, Vector3(0.0, 0.52, 0.72), fur, Vector3(0.8, 0.8, 1.3), 0.05) \
		.box(Vector3(0.12, 0.12, 0.16), Vector3(0.0, 0.48, 1.1), skin) \
		.box(Vector3(0.1, 0.1, 1.1), Vector3(0.0, 0.4, -1.2), skin, Vector3(0.12, 0.2, 0.0)) \
		.box(Vector3(0.1, 0.1, 0.06), Vector3(0.14, 0.66, 0.9), Color(1.0, 0.25, 0.15, 0.3)) \
		.box(Vector3(0.1, 0.1, 0.06), Vector3(-0.14, 0.66, 0.9), Color(1.0, 0.25, 0.15, 0.3))
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.26, 0.26, 0.06, 6, Vector3(0.2 * side, 0.8, 0.55), skin, Vector3(PI * 0.5, 0.0, 0.0))
		for z: float in [0.35, -0.5]:
			kit.box(Vector3(0.12, 0.3, 0.3), Vector3(0.32 * side, 0.15, z), skin)
