class_name RoadCheckpoint
extends BiomeHazard

# A barricade across a street with a crew on it: the Watch's checkpoint, and
# Urban's roadblock. Everything about one is in the dictionary it is raised
# with, so any biome can use it: see "Borrowing from another biome" in
# design/BIOME_GUIDE.md.
#
#     var _blocks := RoadCheckpoint.new()
#     hazards = [_blocks]              # in raiders(), with
#     creatures = [_blocks.wardens("urban_warden")]
#     _blocks.sites_near = func(ctx): return [...]     # fixed places, or
#     _blocks.raise({"key": "a", "x": x, "z": z, ...}, ctx)   # one, now
#
# A site's keys. Lengths are metres, across is measured from the road's
# centre line, positive to the right of `heading`:
#   "key"        its name, the same each time it is met in a round (required)
#   "x", "z"     where the road's centre line and the barricade cross (required)
#   "heading"    along the road, either way (required)
#   "half_road"  the carriageway: what the barricade itself spans (4.6)
#   "front"      how far out the wall or house front is each side (12.8): the
#                rest is filled with skips and rubble, but for the gate
#   "gate_side"  +1 or -1: which side the weak gate is on (1), or 0 for none
#   "gate"       how wide the gate is (5.6)
#   "bottles"    how many of the crew throw (2)
#   "siren"      whether one cranks a siren that calls raiders (false)
#   "cache"      pieces of scrap behind it (5)
#   "calls"      func(site, ctx) in place of the three raiders a siren brings
#
# The barricade and its fillings are hard, for the car and for raiders; the
# gate is open to raiders, so whatever is chasing comes through it. The car
# breaks its boards, for GATE_SPEED_COST of its speed and GATE_DAMAGE health.
# A Ram Plow breaks them free, and so does a slide on hot tyres, which is
# also paid as a drift gate is.
#
# The crew stand behind the barricade. They are ordinary enemies: smoke,
# weapons, scrap. They come when the car is within CREW_AT and are withdrawn,
# not killed, once it is LEAVE_AT off; those killed stay dead for the round.

const RAISE_AT := 200.0
const CREW_AT := 150.0
const LEAVE_AT := 260.0
const POLL_SECONDS := 0.4
const PIECE := 5.2 # a barricade piece's length
const HARD_RADIUS := 1.3
const FILL_RADIUS := 1.9
const GATE_SPEED_COST := 0.2
const GATE_DAMAGE := 4.0
const MARKER_SECONDS := 5.0
const BOTTLE_MIN := 8.0
const BOTTLE_RANGE := 34.0
const BOTTLE_EVERY := 3.2
const BOTTLE_LEAD := 0.8
const BOTTLE_DAMAGE := 5.0
const BOTTLE_SPREAD := 1.6
const BOTTLE_WILD := 9.0
const SIREN_RANGE := 70.0
const SIREN_CRANK := 1.5
const SIREN_EVERY := 8.0
const SIREN_MOST := 3
const SIREN_BRINGS := 3
const COUGHS := 0.65 # of blindness: cannot throw or crank
const AMBER := Color(1.0, 0.62, 0.1)
const SIREN_RED := Color(1.0, 0.18, 0.1)

const BOTTLE := 0
const SIREN := 1

# func(ctx: BiomeContext) -> Array of sites: asked every POLL_SECONDS for the
# fixed ones within RAISE_AT or so of the car.
var sites_near := Callable()
# How many more bottle throwers every crew has now: a night shift.
var extra_bottles := 0
var icon := "checkpoint"
var posts: Array[Post] = [] # those standing now
var crew_kind := ""

var _poll := 0.0
var _broken := {} # key -> true: gates broken this round
var _fallen := {} # key -> how many of the crew are dead
var _cached := {}
var _razed := {} # keys of the ones wrecked for good this round
var _told := {}
var _sirens := {} # key -> how many times it has been cranked
var _bars: SimMath.InstanceBatch
var _skips: SimMath.InstanceBatch
var _mounds: SimMath.InstanceBatch
var _boards: SimMath.InstanceBatch
var _drums: SimMath.InstanceBatch
var _lamps: SimMath.InstanceBatch
var _last := Vector2.INF


class Post:
	extends RefCounted
	var site := {}
	var x := 0.0
	var z := 0.0
	var fx := 0.0
	var fz := 1.0
	var colliders := PackedInt32Array()
	var bars := PackedFloat32Array() # across, of each barricade piece
	var bar_scale := 1.0
	var fills := PackedVector2Array() # (across, 0 skip or 1 mound)
	var gate_from := 0.0
	var gate_to := 0.0
	var gate_open := false
	var crew: Array[EnemySystem.Enemy] = []
	var crewed := false

	func point(ahead: float, across: float) -> Vector2:
		return Vector2(x + fx * ahead + fz * across, z + fz * ahead - fx * across)


static func register_icon() -> void:
	ThreatArt.register("checkpoint", func(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
		for n in 3:
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.9 + 0.62 * n, 0.15) * r, c + Vector2(-0.62 + 0.62 * n, 0.15) * r,
				c + Vector2(-0.38 + 0.62 * n, -0.45) * r, c + Vector2(-0.66 + 0.62 * n, -0.45) * r]), colour)
		ci.draw_rect(Rect2(c + Vector2(-0.7, 0.2) * r, Vector2(0.18, 0.6) * r), colour)
		ci.draw_rect(Rect2(c + Vector2(0.5, 0.2) * r, Vector2(0.18, 0.6) * r), colour))


# The crew's kind, for this biome's `creatures`. `kind` is its id.
func wardens(kind: String) -> Warden:
	crew_kind = kind
	var warden := Warden.new()
	warden.id = kind
	warden.owner = weakref(self)
	return warden


func build(_ctx: BiomeContext) -> void:
	_bars = add_batch(SuburbProps.barricade(), 24)
	_skips = add_batch(SuburbProps.skip(), 12)
	_mounds = add_batch(SuburbProps.mound(), 24)
	_boards = add_batch(SuburbProps.board(), 16)
	_drums = add_batch(SuburbProps.drum(), 16)
	_lamps = add_batch(ModelKit.new().box(Vector3(0.34, 0.34, 0.34), Vector3.ZERO, AMBER).build(), 24, true)


func enter(_ctx: BiomeContext) -> void:
	posts.clear()
	_broken.clear()
	_fallen.clear()
	_cached.clear()
	_razed.clear()
	_told.clear()
	_sirens.clear()
	_poll = 0.0
	_last = Vector2.INF


func exit(ctx: BiomeContext) -> void:
	for post in posts:
		_strike(post, ctx)
	posts.clear()


# --- raising and striking ------------------------------------------------------

func standing(key: String) -> Post:
	for post in posts:
		if post.site["key"] == key:
			return post
	return null


# Puts one up now, or returns the one already there.
func raise(site: Dictionary, ctx: BiomeContext) -> Post:
	var there := standing(site["key"])
	if there != null or _razed.has(site["key"]):
		return there
	var post := Post.new()
	post.site = site
	post.x = site["x"]
	post.z = site["z"]
	post.fx = sin(float(site["heading"]))
	post.fz = cos(float(site["heading"]))
	var half: float = site.get("half_road", 4.6)
	var front: float = site.get("front", 12.8)
	var side: float = site.get("gate_side", 1.0)
	var wide: float = site.get("gate", 5.6)
	post.gate_open = _broken.has(site["key"])
	# The gate starts where the carriageway ends, or is as far out as it fits.
	if side != 0.0:
		var from := minf(half + 0.3, front - wide)
		post.gate_from = from if side > 0.0 else -from - wide
		post.gate_to = post.gate_from + wide
	var low := -half if side >= 0.0 else maxf(-half, post.gate_to)
	var high := half if side <= 0.0 else minf(half, post.gate_from)
	var span := high - low
	var pieces := maxi(1, int(round(span / 6.4)))
	post.bar_scale = span / float(pieces) / PIECE
	for n in pieces:
		post.bars.append(low + (float(n) + 0.5) * span / float(pieces))
	var circles := maxi(2, int(ceil(span / 2.5)))
	for n in circles:
		_block(post, lerpf(low + HARD_RADIUS * 0.8, high - HARD_RADIUS * 0.8, float(n) / float(circles - 1)), HARD_RADIUS, ctx)
	_fill(post, high if side <= 0.0 else post.gate_to, front, ctx)
	_fill(post, -front, low if side >= 0.0 else post.gate_from, ctx)
	ctx.world.refresh_colliders()
	posts.append(post)
	return post


func _block(post: Post, across: float, radius: float, ctx: BiomeContext) -> void:
	var p := post.point(0.0, across)
	post.colliders.append(ctx.world.add_collider(p.x, p.y, radius, true))


# Skips and rubble from one offset across the road to another.
func _fill(post: Post, from: float, to: float, ctx: BiomeContext) -> void:
	var span := to - from
	if span < 1.6:
		return
	var count := maxi(1, int(round(span / 3.6)))
	for n in count:
		var across := from + (float(n) + 0.5) * span / float(count)
		post.fills.append(Vector2(across, 0.0 if n == 0 and span > 3.0 else 1.0))
		_block(post, across, minf(FILL_RADIUS, span / float(count) * 0.5 + 0.35), ctx)


func strike(key: String, ctx: BiomeContext) -> void:
	var post := standing(key)
	if post != null:
		_strike(post, ctx)
		posts.erase(post)


# Something far too heavy comes through: the checkpoint nearest (x, z) within
# `radius` is wrecked and is not raised again. Returns whether there was one.
func raze(x: float, z: float, radius: float, ctx: BiomeContext) -> bool:
	for post in posts:
		if (post.x - x) * (post.x - x) + (post.z - z) * (post.z - z) < radius * radius:
			_razed[post.site["key"]] = true
			_strike(post, ctx)
			posts.erase(post)
			return true
	return false


func _strike(post: Post, ctx: BiomeContext) -> void:
	for id in post.colliders:
		ctx.world.remove_collider(id)
	for e in post.crew:
		if e.life == EnemySystem.LIFE_ACTIVE:
			ctx.dismiss(e)
	post.crew.clear()


func update(dt: float, ctx: BiomeContext) -> void:
	_poll -= dt
	if _poll <= 0.0:
		_poll = POLL_SECONDS
		if sites_near.is_valid():
			for site: Dictionary in sites_near.call(ctx):
				if ctx.distance_to_car(site["x"], site["z"]) < RAISE_AT:
					raise(site, ctx)
		for i in range(posts.size() - 1, -1, -1):
			var post := posts[i]
			var off := ctx.distance_to_car(post.x, post.z)
			if off > LEAVE_AT:
				_strike(post, ctx)
				posts.remove_at(i)
			elif off < CREW_AT and not post.crewed:
				_man(post, ctx)
	var here := Vector2(ctx.car.x, ctx.car.z)
	if _last.is_finite() and here.distance_squared_to(_last) < 100.0:
		for post in posts:
			_try_gate(post, _last, here, ctx)
	_last = here


# --- the crew --------------------------------------------------------------------

func _man(post: Post, ctx: BiomeContext) -> void:
	post.crewed = true
	var site := post.site
	var key: String = site["key"]
	if not _told.has(key):
		_told[key] = true
		ctx.warn_of_place(icon, MARKER_SECONDS, post.x, post.z)
	if not _cached.has(key):
		_cached[key] = true
		var spots := PackedVector2Array()
		var back := _far_side(post, ctx)
		for n in int(site.get("cache", 5)):
			spots.append(post.point(back * (5.5 + float(n % 2) * 1.8), (float(n) - 2.0) * 1.5))
		ctx.main._on_spawn_cache(spots)
	if crew_kind.is_empty():
		return
	var roles: Array[int] = []
	for _n in int(site.get("bottles", 2)) + extra_bottles:
		roles.append(BOTTLE)
	if site.get("siren", false):
		roles.append(SIREN)
	var half: float = site.get("half_road", 4.6)
	for n in range(int(_fallen.get(key, 0)), roles.size()):
		var across := lerpf(-half * 0.7, half * 0.7, float(n) / maxf(1.0, float(roles.size() - 1)))
		var spot := post.point(_far_side(post, ctx) * 2.7, across)
		var e := ctx.spawn(crew_kind, spot.x, spot.y, NAN, {"keep": true})
		if e == null:
			continue
		e.data = {"post": post, "role": roles[n], "x": spot.x, "z": spot.y}
		e.mon_cooldown = 1.0 + 0.7 * float(n)
		post.crew.append(e)


# +1 or -1: the side of the barricade the car is not on.
static func _far_side(post: Post, ctx: BiomeContext) -> float:
	return -1.0 if (ctx.car.x - post.x) * post.fx + (ctx.car.z - post.z) * post.fz > 0.0 else 1.0


func _on_warden_killed(e: EnemySystem.Enemy) -> void:
	if e.data is Dictionary:
		var key: String = (e.data["post"] as Post).site["key"]
		_fallen[key] = int(_fallen.get(key, 0)) + 1


func _siren_sounds(post: Post, ctx: BiomeContext) -> void:
	var key: String = post.site["key"]
	_sirens[key] = int(_sirens.get(key, 0)) + 1
	if post.site.has("calls"):
		(post.site["calls"] as Callable).call(post.site, ctx)
		return
	for _n in SIREN_BRINGS:
		ctx.spawn_offscreen(ctx.spawner._pick_kind(ctx.time), {"role": "ahead"})


# --- the gate -------------------------------------------------------------------------

func _try_gate(post: Post, a: Vector2, b: Vector2, ctx: BiomeContext) -> void:
	if post.gate_open or is_equal_approx(post.gate_from, post.gate_to):
		return
	var along_a := (a.x - post.x) * post.fx + (a.y - post.z) * post.fz
	var along_b := (b.x - post.x) * post.fx + (b.y - post.z) * post.fz
	# The nose breaks the boards, not the middle of the car.
	var reach := 1.6 * signf(along_b - along_a)
	along_a += reach
	along_b += reach
	if along_a == along_b or signf(along_a) == signf(along_b):
		return
	var p := a.lerp(b, along_a / (along_a - along_b))
	var across := (p.x - post.x) * post.fz - (p.y - post.z) * post.fx
	if across < post.gate_from - 0.6 or across > post.gate_to + 0.6:
		return
	post.gate_open = true
	_broken[post.site["key"]] = true
	var at := post.point(0.0, (post.gate_from + post.gate_to) * 0.5)
	ctx.dust(at.x, at.y, 2.0, 8, 4.0)
	ctx.audio.crunch(0.8, 1.0)
	ctx.shake(0.25)
	if ctx.main.pay_drift_gate(post.gate_to - post.gate_from) > 0:
		return
	if ctx.stats.ram_plow_mass > 1.0:
		return
	ctx.car.vx *= 1.0 - GATE_SPEED_COST
	ctx.car.vz *= 1.0 - GATE_SPEED_COST
	ctx.hurt_car(GATE_DAMAGE, "boards", at.x, at.y, true)


# Biome.way_round() for a road with posts on it: through the weak gate.
func way_through(from: Vector2, target: Vector2) -> Vector2:
	var toward := target - from
	for post in posts:
		if is_equal_approx(post.gate_from, post.gate_to):
			continue
		var along := (from.x - post.x) * post.fx + (from.y - post.z) * post.fz
		var dir := 1.0 if toward.x * post.fx + toward.y * post.fz >= 0.0 else -1.0
		var short := -along * dir
		var across := (from.x - post.x) * post.fz - (from.y - post.z) * post.fx
		if short > 65.0 or short < -7.0 or absf(across) > float(post.site.get("front", 12.8)) + 6.0:
			continue
		var gate := (post.gate_from + post.gate_to) * 0.5
		if short > 0.5 and short <= 13.0 and absf(across - gate) > 3.2:
			# Up against the barricade beside its gate: back off first.
			return post.point(-dir * 17.0, gate)
		return post.point(-dir * 9.0 if short > 13.0 else dir * 12.0, gate)
	return target


# --- drawing -----------------------------------------------------------------------------

func draw_rolls_dice() -> bool:
	return true


func draw(time_s: float, ctx: BiomeContext) -> void:
	for post in posts:
		if not ctx.in_view(post.x, post.z, 24.0):
			continue
		var heading := atan2(post.fx, post.fz)
		var across_yaw := heading + PI * 0.5
		for n in post.bars.size():
			var p := post.point(0.0, post.bars[n])
			_bars.push(p.x, ctx.ground(p.x, p.y), p.y, across_yaw, 0.0, 0.0, 1.0, 1.0, post.bar_scale)
			var lamp := post.point(0.0, post.bars[n] + PIECE * post.bar_scale * 0.36)
			if fmod(time_s * 1.6 + float(n) * 0.5, 1.0) < 0.55:
				_lamps.push(lamp.x, ctx.ground(lamp.x, lamp.y) + 2.25, lamp.y, time_s)
		for fill in post.fills:
			var p := post.point(0.0, fill.x)
			(_skips if fill.y < 0.5 else _mounds).push(p.x, ctx.ground(p.x, p.y), p.y, heading + fill.x)
		if is_equal_approx(post.gate_from, post.gate_to):
			continue
		for edge: float in [post.gate_from + 0.5, post.gate_to - 0.5]:
			var p := post.point(1.1, edge)
			var y := ctx.ground(p.x, p.y)
			_drums.push(p.x, y, p.y, edge)
			ctx.mark_patch(p.x, p.y, 2.1 + 0.2 * sin(time_s * 13.0 + edge), Color(1.0, 0.5, 0.12, 0.16))
			if randf() < 0.05:
				ctx.dust(p.x, p.y, 0.2, 1, 2.0)
		if not post.gate_open:
			for n in 2:
				var p := post.point(0.0, lerpf(post.gate_from, post.gate_to, 0.27 + 0.46 * float(n)))
				_boards.push(p.x, ctx.ground(p.x, p.y), p.y, heading, 0.0, 0.0, 0.92)


# One of the crew: rooted, facing the car. Two throw bottles; one, later in
# the round, cranks a siren.
class Warden:
	extends BiomeCreature

	var owner: WeakRef # the RoadCheckpoint whose crew it is
	var throws := 0 # this round, for the tools
	var _bodies: SimMath.InstanceBatch
	var _horns: SimMath.InstanceBatch
	var _calls: Array[Post] = []

	func _init() -> void:
		title = "Wardens"
		like = "camel"
		gibs = ""
		stats = {
			"hp": 26.0, "speed": 0.0, "accel": 0.0, "turn": 0.0, "grip": 8.0, "damage": 0.0, "scrap": 3.0,
			"radius": 0.9, "half_length": 0.5, "half_width": 0.5, "height": 1.9, "mass": 0.1, "recycles": false,
		}

	func build(_ctx: BiomeContext) -> void:
		var hivis := SuburbProps.HIVIS
		var kit := ModelKit.new()
		kit \
			.box(Vector3(0.22, 0.8, 0.26), Vector3(-0.17, 0.4, 0.0), Palette.INK) \
			.box(Vector3(0.22, 0.8, 0.26), Vector3(0.17, 0.4, 0.0), Palette.INK) \
			.box(Vector3(0.72, 0.8, 0.42), Vector3(0.0, 1.2, 0.0), hivis) \
			.box(Vector3(0.74, 0.14, 0.44), Vector3(0.0, 1.1, 0.0), SuburbProps.WHITE) \
			.box(Vector3(0.2, 0.75, 0.2), Vector3(-0.46, 1.25, 0.1), hivis, Vector3(-0.4, 0.0, 0.0)) \
			.box(Vector3(0.2, 0.8, 0.2), Vector3(0.46, 1.65, 0.0), hivis, Vector3(0.4, 0.0, 0.0)) \
			.blob(0.24, Vector3(0.0, 1.85, 0.0), Palette.RAIDER_BONE, Vector3.ONE, 0.05) \
			.cylinder(0.3, 0.56, 0.24, 8, Vector3(0.0, 2.04, 0.0), SuburbProps.HIVIS_ORANGE)
		_bodies = add_batch(kit.build(), 24)
		kit \
			.cylinder(0.8, 0.3, 0.6, 8, Vector3(0.0, 1.3, 0.7), SIREN_RED, Vector3(PI * 0.5, 0.0, 0.0)) \
			.cylinder(0.12, 0.12, 1.2, 5, Vector3(0.0, 0.6, 0.6), Palette.METAL_DARK)
		_horns = add_batch(kit.build(), 8)

	func enter(_ctx: BiomeContext) -> void:
		throws = 0
		_calls.clear()

	# Raiders a siren has called: nothing may be spawned from steer().
	func update(_dt: float, ctx: BiomeContext) -> void:
		for post in _calls:
			var held: RoadCheckpoint = owner.get_ref()
			if held != null:
				held._siren_sounds(post, ctx)
		_calls.clear()

	func on_killed(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
		var held: RoadCheckpoint = owner.get_ref()
		if held != null:
			held._on_warden_killed(e)

	func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
		e.vx = 0.0
		e.vz = 0.0
		var car := ctx.car
		var dx := car.x - e.x
		var dz := car.z - e.z
		var dist := sqrt(dx * dx + dz * dz) + 0.001
		e.heading += clampf(SimMath.wrap_angle(atan2(dx, dz) - e.heading), -5.0 * dt, 5.0 * dt)
		e.mon_anim = SimMath.damp(e.mon_anim, 0.0, 5.0, dt)
		if not (e.data is Dictionary):
			return
		e.x = SimMath.damp(e.x, e.data["x"], 6.0, dt)
		e.z = SimMath.damp(e.z, e.data["z"], 6.0, dt)
		if dist < 1.0 + 1.6 and car.speed > 5.0:
			ctx.hurt_enemy(e, e.hp + 1.0) # any ram is the end of one
			return
		if e.data["role"] == SIREN:
			_crank(e, dist, dt, ctx)
		else:
			_throw(e, dist, dt, ctx)

	func _throw(e: EnemySystem.Enemy, dist: float, dt: float, ctx: BiomeContext) -> void:
		if dist > BOTTLE_RANGE * 1.4:
			return
		e.mon_cooldown -= dt
		if e.mon_cooldown > 0.0 or dist < BOTTLE_MIN or dist > BOTTLE_RANGE:
			return
		if e.blind >= COUGHS or e.seize_timer > 0.0 or e.net_timer > 0.0:
			e.mon_cooldown = 0.5
			return
		e.mon_cooldown = BOTTLE_EVERY * randf_range(0.9, 1.15)
		e.mon_anim = 1.0
		throws += 1
		var car := ctx.car
		var spread := BOTTLE_WILD if ctx.smoke.obscuration_along_ray(e.x, e.z, car.x, car.z) > 0.25 else BOTTLE_SPREAD
		ctx.main._train.lob_molotov(
			e.x, ctx.ground(e.x, e.z) + 2.1, e.z,
			car.x + car.vx * BOTTLE_LEAD + SimMath.rand_signed(spread), car.z + car.vz * BOTTLE_LEAD + SimMath.rand_signed(spread),
			BOTTLE_DAMAGE * ctx.damage_scale,
		)

	func _crank(e: EnemySystem.Enemy, dist: float, dt: float, ctx: BiomeContext) -> void:
		var post: Post = e.data["post"]
		var held: RoadCheckpoint = owner.get_ref()
		if held == null or int(held._sirens.get(post.site["key"], 0)) >= SIREN_MOST:
			e.mon_state = 0
			return
		if e.mon_state == 1:
			e.mon_anim = 1.0
			if e.blind >= COUGHS or e.seize_timer > 0.0:
				e.mon_state = 0
				e.mon_cooldown = 1.5
				return
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				e.mon_state = 0
				e.mon_cooldown = SIREN_EVERY - SIREN_CRANK
				_calls.append(post)
			return
		e.mon_cooldown -= dt
		if e.mon_cooldown <= 0.0 and dist < SIREN_RANGE and e.blind < COUGHS and ctx.smoke.obscuration_along_ray(e.x, e.z, ctx.car.x, ctx.car.z) < 0.4:
			e.mon_state = 1
			e.mon_timer = SIREN_CRANK
			ctx.audio.hoarder_alert()

	func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
		var siren: bool = e.data is Dictionary and e.data["role"] == SIREN
		var lean := -0.35 * e.mon_anim + 0.16 * e.blind * sin(time_s * 14.0)
		(_horns if siren else _bodies).push(e.x, ctx.ground(e.x, e.z) + absf(sin(time_s * 3.0 + e.x)) * 0.05, e.z, e.heading, lean)
		if siren and e.mon_state == 1:
			ctx.mark(e.x, e.z, 6.0 + 3.0 * absf(sin(time_s * 8.0)), SimMath.saturate(e.mon_timer / SIREN_CRANK), SIREN_RED)
