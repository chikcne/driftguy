class_name Knocker
extends BiomeCreature

# The Subterranean zone's nemesis: a stone-plated rock-eater 47 m long that
# lives inside the rock. It cannot be touched there. It crosses the gallery
# the car is in (a lunge), knocks rock down on the car, and where there is
# room comes up through the floor and hammers. Only the soft bands between
# its plates take damage, and only while it is on the floor; a roof fall
# landed on it stuns it with every band open.
#
# One Enemy is one Knocker: its health pool. The body is drawn and collided
# from here. While it is in the rock the enemy is shielded.
#
# Brief: design/biomes/subterranean.md, section 6.

const ID := "subterranean_knocker"
const HEALTH := 180000.0 # twelve War Rigs' at 30:00, on this biome's baseline
const SEGMENTS := 9 # a head, seven of body and a tail
const SEGMENT := 5.2
const LENGTH := SEGMENT * float(SEGMENTS)
const HALF_WIDTH := 2.2
const HEIGHT := 4.0
const LANE_WIDTH := 6.0

const ROCK_SPEED := 30.0
const LUNGE_SPEED := 34.0
const LUNGE_WARNING := 1.5
const LUNGE_AHEAD := Vector2(26.0, 40.0)
const HEAD_DAMAGE := 40.0
const HEAD_THROW := 16.0
const FLANK_DAMAGE := 22.0
const FLANK_BOUNCE := 12.0
const CRUSH := 420.0 # what a raider in its way takes, times the clock's health scale
const KNOCK_GAP := 0.6
const RISE_WARNING := 1.6
const RISE_FIXED := 1.0
const RISE_DAMAGE := 30.0
const RISE_RADIUS := 5.5
const RISE_SECONDS := 5.0
const RISE_ROOM := 11.0 # metres to the nearest wall it needs to come up
const EAT_EVERY := 40.0
const BIG_ROCK := 0.08 # the share of its full health a roof fall takes
const SMALL_ROCK := 0.015
const STUN_SECONDS := 3.0
const STUN_REST := 6.0
const STEP_LUNGE := 0
const STEP_KNOCK := 1
const STEP_RISE := 2
const CYCLE: Array[int] = [STEP_LUNGE, STEP_KNOCK, STEP_LUNGE, STEP_KNOCK, STEP_RISE]
const BANDS: Array[Color] = [Color(1.0, 0.72, 0.32), Color(0.95, 0.97, 1.0), Color(0.68, 0.42, 1.0), Color(1.0, 0.25, 0.2)]

const TRAVEL := 0
const LUNGE_WARN := 1
const LUNGE := 2
const KNOCK := 3
const RISE_WARN := 4
const RISEN := 5

const SLATE := Color(0.3, 0.3, 0.36)
const SLATE_DARK := Color(0.17, 0.17, 0.22)
const ORE := Color(0.35, 0.95, 0.88)

var rock: Rockfall
var shift: MineShift
var alive := 0

var _minds: Array[Mind] = []
var _plates: SimMath.InstanceBatch
var _heads: SimMath.InstanceBatch
var _studs: SimMath.InstanceBatch
var _bands: SimMath.InstanceBatch
var _victims: Array[EnemySystem.Enemy] = []


class Mind:
	extends RefCounted
	var e: EnemySystem.Enemy
	var n := 0 # which copy it is, the first 0
	var mode := TRAVEL
	var timer := 3.0
	var step := 0
	var x := 0.0 # where it is in the rock
	var z := 0.0
	var sx := 0.0 # a lunge: where it leaves the wall, its way, how far to the far wall
	var sz := 0.0
	var dx := 0.0
	var dz := 1.0
	var reach := 0.0
	var head := 0.0 # metres its nose has come out
	var crossed_back := false
	var rx := 0.0 # where it rises
	var rz := 0.0
	var hammer := 0.0
	var rings := 0
	var knocks := 0
	var eat := EAT_EVERY
	var eat_glow := 0.0
	var ex := 0.0
	var ez := 0.0
	var stun := 0.0
	var stun_free := 0.0
	var exposed := 0 # bands on the floor this frame
	var last_hp := 0.0
	var crush := 0.0
	var show := 0
	var woken := false
	var fresh := true # it has not come through yet


func _init() -> void:
	id = ID
	title = "The Knocker"
	like = "camel"
	stats = {"hp": HEALTH, "speed": 0.0, "radius": 2.4, "mass": 80.0, "damage": 0.0, "scrap": 60.0}
	gibs = ""


func build(_ctx: BiomeContext) -> void:
	var plate := ModelKit.new()
	plate.box(Vector3(4.2, 3.0, 4.5), Vector3(0.0, 1.8, 0.0), SLATE)
	plate.box(Vector3(3.3, 0.9, 4.1), Vector3(0.0, 3.6, 0.0), SLATE_DARK)
	plate.box(Vector3(4.6, 1.2, 3.6), Vector3(0.0, 0.9, 0.0), SLATE_DARK)
	_plates = add_batch(plate.build(), 40)
	# Four stone petals round a gullet.
	var head := ModelKit.new()
	head.box(Vector3(4.2, 3.0, 2.2), Vector3(0.0, 1.8, -1.3), SLATE)
	head.box(Vector3(1.7, 1.5, 3.4), Vector3(1.25, 2.9, 0.9), SLATE_DARK, Vector3(0.0, 0.25, 0.0))
	head.box(Vector3(1.7, 1.5, 3.4), Vector3(-1.25, 2.9, 0.9), SLATE_DARK, Vector3(0.0, -0.25, 0.0))
	head.box(Vector3(1.7, 1.4, 3.4), Vector3(1.25, 0.9, 0.9), SLATE, Vector3(0.0, 0.25, 0.0))
	head.box(Vector3(1.7, 1.4, 3.4), Vector3(-1.25, 0.9, 0.9), SLATE, Vector3(0.0, -0.25, 0.0))
	_heads = add_batch(head.build(), 4)
	# Ore crystals on every plate, self-lit, so its length shows in a blackout.
	var stud := ModelKit.new()
	stud.box(Vector3(0.5, 1.3, 0.5), Vector3(1.0, 4.3, 1.1), ORE, Vector3(0.3, 0.0, 0.25))
	stud.box(Vector3(0.42, 1.0, 0.42), Vector3(-1.1, 4.2, -0.6), ORE, Vector3(-0.25, 0.0, -0.3))
	stud.box(Vector3(0.34, 0.8, 0.34), Vector3(0.2, 4.1, -1.6), ORE, Vector3(0.2, 0.0, -0.2))
	stud.box(Vector3(0.3, 0.7, 0.3), Vector3(2.25, 2.4, 0.4), ORE, Vector3(0.0, 0.0, -0.9))
	stud.box(Vector3(0.3, 0.7, 0.3), Vector3(-2.25, 2.2, -0.8), ORE, Vector3(0.0, 0.0, 0.9))
	_studs = add_batch(stud.build(), 40, true)
	# The soft band between two plates: what can be hurt.
	var band := ModelKit.new()
	band.box(Vector3(3.9, 3.1, 0.8), Vector3(0.0, 1.75, 0.0), Color(1.0, 1.0, 1.0))
	_bands = add_batch(band.build(), 40, true, true)


func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	var m := Mind.new()
	m.e = e
	m.x = e.x
	m.z = e.z
	m.last_hp = e.hp
	e.data = m
	e.keep = true
	_minds.append(m)


func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var m: Mind = e.data
	_minds.erase(m)
	ctx.shake(1.0)
	for i in SEGMENTS:
		var at := _segment(m, i)
		if MinePlan.depth(at.x, at.y) > 0.5:
			ctx.dust(at.x, at.y, 3.0, 6, 4.0)
			rock.add_rubble(at.x, at.y)


func update(_dt: float, _ctx: BiomeContext) -> void:
	for i in range(_minds.size() - 1, -1, -1):
		var e := _minds[i].e
		if e.life != EnemySystem.LIFE_ACTIVE or e.gone:
			_minds.remove_at(i)
	alive = _minds.size()


# How many are lunging or about to, for the rule of two lanes at once.
func _lanes() -> int:
	var count := 0
	for m in _minds:
		if m.mode == LUNGE_WARN or m.mode == LUNGE:
			count += 1
	return count


func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var m: Mind = e.data
	if m == null:
		return
	MinePlan.ensure()
	m.n = maxi(0, e.tier - 1)
	var warn := maxf(0.7, 1.0 - 0.08 * float(m.n))
	# Every band on the floor is in the same smoke: what one took, all took.
	# Stunned, they are flared open and take double.
	if m.exposed > 0 and e.hp < m.last_hp and e.hp > 0.0:
		var times := float(m.exposed) * (2.0 if m.stun > 0.0 else 1.0)
		ctx.hurt_enemy(e, (m.last_hp - e.hp) * (times - 1.0))
	m.last_hp = e.hp
	m.exposed = 0
	e.vx = 0.0
	e.vz = 0.0
	e.spin = 0.0
	m.eat_glow = maxf(0.0, m.eat_glow - dt)
	if not m.woken:
		_wake(m, ctx)
	if m.stun > 0.0:
		m.stun -= dt
	match m.mode:
		TRAVEL:
			_travel(m, dt, warn, ctx)
		LUNGE_WARN:
			m.timer -= dt
			if randf() < dt * 12.0:
				ctx.dust(m.sx, m.sz, 1.8, 1, 1.6)
			if m.timer <= 0.0:
				m.mode = LUNGE
				m.head = 0.0
				ctx.shake(0.5)
				ctx.audio.monster_breach(1.0, ctx.loudness(m.sx, m.sz))
				ctx.dust(m.sx, m.sz, 3.0, 8, 3.5)
		LUNGE:
			_lunge(m, dt, ctx)
		KNOCK:
			m.timer -= dt
			if m.timer <= 0.0:
				m.timer = KNOCK_GAP
				m.knocks -= 1
				ctx.audio.thud(0.95)
				ctx.shake(0.28)
				ctx.dust(m.x, m.z, 2.5, 3, 1.5)
				if m.knocks <= 0:
					if m.fresh:
						# The three knocks it arrives with: then it comes through.
						m.fresh = false
						m.mode = TRAVEL
						m.timer = 0.3
						m.step = 0
					else:
						shift._pattern(ctx, true)
						_rest(m)
		RISE_WARN:
			m.timer -= dt
			if m.timer > RISE_FIXED * warn:
				m.rx = ctx.car.x + ctx.car.vx * 0.9
				m.rz = ctx.car.z + ctx.car.vz * 0.9
			if m.timer <= 0.0:
				_breach(m, ctx)
		RISEN:
			_risen(m, dt, ctx)
	# The enemy itself: on a band that is on the floor, or shut in the rock.
	if m.exposed > 0:
		ctx.shield(e, false)
	else:
		ctx.shield(e, true)
		e.x = m.x
		e.z = m.z


# Its first frame: it has been getting closer all round. The wall beside the
# path ahead of the car cracks, it knocks three times, and it comes through.
func _wake(m: Mind, ctx: BiomeContext) -> void:
	m.woken = true
	var stage := _staging(60.0, ctx)
	m.x = stage.x
	m.z = stage.y
	m.mode = KNOCK
	m.knocks = 3
	m.timer = 1.0
	m.step = 0
	m.eat = EAT_EVERY
	ctx.warn_of_place("worm", 3.0, m.x, m.z, true)


# A point just inside the rock beside the gallery the car is in, `ahead`
# metres on from it: where it waits to cross.
func _staging(ahead: float, ctx: BiomeContext) -> Vector2:
	var car := ctx.car
	var heading := shift._gallery_heading(ctx)
	var px := car.x + sin(heading) * ahead
	var pz := car.z + cos(heading) * ahead
	if MinePlan.depth(px, pz) < 1.0:
		px = car.x + sin(heading) * 12.0
		pz = car.z + cos(heading) * 12.0
	var side := 1.0 if randf() < 0.5 else -1.0
	var rx := cos(heading) * side
	var rz := -sin(heading) * side
	var out := 0.0
	while out < 60.0 and MinePlan.depth(px + rx * out, pz + rz * out) > -1.0:
		out += 2.0
	return Vector2(px + rx * out, pz + rz * out)


func _rest(m: Mind) -> void:
	m.mode = TRAVEL
	# It knocks every (9 - n) seconds of its cycle, never less than five.
	m.timer = maxf(5.0, 9.0 - float(m.n)) * 0.62
	m.step = (m.step + 1) % CYCLE.size()


func _travel(m: Mind, dt: float, warn: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var away := ctx.distance_to_car(m.x, m.z)
	var speed := minf(42.0, ROCK_SPEED + 3.0 * float(m.n))
	# Left far behind, it is simply there: nobody saw it travel.
	if away > 170.0:
		var near := _staging(70.0, ctx)
		m.x = near.x
		m.z = near.y
	else:
		# Shadowing the car along the wall: through the rock, never over floor.
		var nx := m.x + clampf(car.x + car.vx * 1.2 - m.x, -speed * dt, speed * dt)
		var depth := MinePlan.depth(nx, m.z)
		if depth > -0.5:
			_sink(m, nx)
		else:
			m.x = nx
			if depth < -5.0:
				m.z += clampf(car.z - m.z, -speed * dt, speed * dt)
	if randf() < dt * 6.0 and MinePlan.depth(m.x, m.z) > -6.0:
		ctx.dust(m.x, m.z, 2.0, 1, 1.0)
	m.eat -= dt
	if m.eat <= 0.0:
		m.eat = EAT_EVERY
		_eat(m, ctx)
	m.timer -= dt
	if m.timer > 0.0:
		return
	match CYCLE[m.step]:
		STEP_KNOCK:
			m.mode = KNOCK
			m.knocks = 3
			m.timer = KNOCK_GAP
		STEP_RISE:
			var px := car.x + car.vx * 0.9
			var pz := car.z + car.vz * 0.9
			if MinePlan.depth(px, pz) > RISE_ROOM and not MinePlan.under_steel(px, pz):
				m.mode = RISE_WARN
				m.timer = RISE_WARNING * warn
				m.rx = px
				m.rz = pz
				ctx.warn_of_place("worm", m.timer, px, pz, true)
			else:
				_start_lunge(m, warn, ctx)
		_:
			_start_lunge(m, warn, ctx)


# Moved to x, it has come out onto floor: go north or south to the nearest rock.
func _sink(m: Mind, x: float) -> void:
	for out in range(2, 60, 2):
		for side: float in [-1.0, 1.0]:
			if MinePlan.depth(x, m.z + side * float(out)) < -0.5:
				m.x = x
				m.z += side * float(out)
				return


func _start_lunge(m: Mind, warn: float, ctx: BiomeContext) -> void:
	if _lanes() >= 2:
		m.timer = 0.8
		return
	# Far enough on that a car at speed is still short of the lane when it opens.
	var car := ctx.car
	var lead := sqrt(car.vx * car.vx + car.vz * car.vz) * LUNGE_WARNING * warn * 0.5
	var stage := _staging(randf_range(LUNGE_AHEAD.x, LUNGE_AHEAD.y) + lead, ctx)
	if not _aim(m, stage.x, stage.y, 0.0 if m.n < 2 else (0.5 if randf() < 0.5 else -0.5)):
		m.timer = 0.8
		return
	m.crossed_back = false
	m.mode = LUNGE_WARN
	m.timer = LUNGE_WARNING * warn
	ctx.warn_of_place("worm", m.timer, m.sx, m.sz, true)


# Sets a lunge up from a point in the rock: out of the nearest face, across
# the floor (turned by `slant`) to the next rock. False where there is no
# gallery to cross.
func _aim(m: Mind, x: float, z: float, slant: float) -> bool:
	var gx := MinePlan.depth(x + 1.5, z) - MinePlan.depth(x - 1.5, z)
	var gz := MinePlan.depth(x, z + 1.5) - MinePlan.depth(x, z - 1.5)
	var length := sqrt(gx * gx + gz * gz)
	if length < 0.2:
		return false
	var heading := atan2(gx, gz) + slant
	var dx := sin(heading)
	var dz := cos(heading)
	# Back into the rock a little, then out until the floor ends.
	var start := 0.0
	while start < 12.0 and MinePlan.depth(x + dx * start, z + dz * start) < 0.0:
		start += 1.0
	var reach := 0.0
	while reach < 90.0 and MinePlan.depth(x + dx * (start + reach + 1.0), z + dz * (start + reach + 1.0)) > 0.0:
		reach += 1.0
	if reach < 8.0 or reach >= 90.0:
		return false
	m.sx = x + dx * (start - 1.0)
	m.sz = z + dz * (start - 1.0)
	m.dx = dx
	m.dz = dz
	m.reach = reach + 2.0
	m.x = m.sx
	m.z = m.sz
	return true


# Where the middle of segment `i` is, as (x, z), with how far along its
# crossing in the third place. The head is 0.
func _segment(m: Mind, i: int) -> Vector3:
	if m.mode == RISEN:
		return Vector3(m.rx, m.rz, 1.0)
	var along := m.head - SEGMENT * (float(i) + 0.5)
	return Vector3(m.sx + m.dx * along, m.sz + m.dz * along, along)


func _lunge(m: Mind, dt: float, ctx: BiomeContext) -> void:
	if m.stun <= 0.0:
		m.head += LUNGE_SPEED * dt
	var tail := m.head - LENGTH
	# What is on the floor of it.
	var from := maxf(0.0, tail)
	var to := minf(m.reach, m.head)
	var first := -1
	for i in SEGMENTS:
		var along := m.head - SEGMENT * (float(i) + 0.5)
		if along > 0.0 and along < m.reach:
			m.exposed += 1
			if first < 0:
				first = i
	m.exposed = mini(m.exposed, 8)
	if m.exposed > 0:
		m.show = (m.show + 1) % m.exposed
		var at := _segment(m, first + m.show)
		m.e.x = at.x
		m.e.z = at.y
	# The car: the head throws it, the flank bounces it like a wall.
	var car := ctx.car
	var cx := car.x - m.sx
	var cz := car.z - m.sz
	var along_car := cx * m.dx + cz * m.dz
	var across := cx * m.dz - cz * m.dx
	var touch := HALF_WIDTH + 1.3
	if to > from and along_car > from - 1.0 and along_car < to + 1.5 and absf(across) < touch:
		var side := signf(across) if absf(across) > 0.05 else 1.0
		var px := m.dz * side
		var pz := -m.dx * side
		car.x += px * (touch - absf(across))
		car.z += pz * (touch - absf(across))
		if m.stun > 0.0:
			var into := car.vx * px + car.vz * pz
			if into < 0.0:
				car.vx -= px * into * 1.3
				car.vz -= pz * into * 1.3
		elif along_car > m.head - SEGMENT:
			if ctx.hurt_car(HEAD_DAMAGE, "knocker", car.x, car.z, true, true):
				ctx.shove_car(m.dx, m.dz, HEAD_THROW, SimMath.rand_signed(2.0))
		elif ctx.hurt_car(FLANK_DAMAGE, "knocker", car.x, car.z, true, true):
			ctx.shove_car(px, pz, FLANK_BOUNCE)
	# Raiders in its way are run down.
	m.crush -= dt
	if m.crush <= 0.0 and m.stun <= 0.0 and to > from:
		m.crush = 0.12
		_victims.clear()
		for other in ctx.enemies.active:
			if other.spec.driver == self:
				continue
			var ox := other.x - m.sx
			var oz := other.z - m.sz
			var along := ox * m.dx + oz * m.dz
			if along > from and along < to and absf(ox * m.dz - oz * m.dx) < HALF_WIDTH + other.spec.radius * 0.6:
				_victims.append(other)
		for other in _victims:
			ctx.hurt_enemy(other, CRUSH * ctx.hp_scale)
		_victims.clear()
	if randf() < dt * 20.0:
		ctx.dust(m.sx + m.dx * to, m.sz + m.dz * to, 2.0, 1, 2.0)
	if tail < m.reach:
		return
	# Through. It is in the far wall now.
	m.x = m.sx + m.dx * (m.reach + 3.0)
	m.z = m.sz + m.dz * (m.reach + 3.0)
	if m.n >= 1 and not m.crossed_back and _lanes() <= 2:
		# From the second copy on it turns in the rock and crosses back,
		# twelve metres further along.
		var heading := shift._gallery_heading(ctx)
		if _aim(m, m.x + sin(heading) * 12.0, m.z + cos(heading) * 12.0, 0.0):
			m.crossed_back = true
			m.mode = LUNGE_WARN
			m.timer = 1.2
			return
	_rest(m)


func _breach(m: Mind, ctx: BiomeContext) -> void:
	m.mode = RISEN
	m.timer = RISE_SECONDS
	m.hammer = 1.0
	m.rings = 0
	m.x = m.rx
	m.z = m.rz
	ctx.shake(0.75)
	ctx.audio.monster_breach(1.0, ctx.loudness(m.rx, m.rz))
	ctx.dust(m.rx, m.rz, 4.0, 12, 4.5)
	if ctx.distance_to_car(m.rx, m.rz) < RISE_RADIUS + 1.0:
		if ctx.hurt_car(RISE_DAMAGE, "knocker", m.rx, m.rz, true, true):
			ctx.shove_car(ctx.car.x - m.rx, ctx.car.z - m.rz, 12.0)


# Up through the floor: its head and three segments stand as a tower, and
# once a second it hammers a ring of eight rockfalls further out.
func _risen(m: Mind, dt: float, ctx: BiomeContext) -> void:
	m.exposed = 4
	m.e.x = m.rx
	m.e.z = m.rz
	var car := ctx.car
	var dx := car.x - m.rx
	var dz := car.z - m.rz
	var away := sqrt(dx * dx + dz * dz)
	if away < 4.2 and away > 0.01:
		car.x = m.rx + dx / away * 4.2
		car.z = m.rz + dz / away * 4.2
	if m.stun > 0.0:
		return
	m.timer -= dt
	m.hammer -= dt
	var most := 4 if m.n >= 3 else 3
	if m.hammer <= 0.0 and m.rings < most:
		m.hammer = 1.0
		rock.ring(m.rx, m.rz, 10.0 + 8.0 * float(m.rings), deg_to_rad(22.5) * float(m.rings), false, 8)
		m.rings += 1
		ctx.shake(0.35)
		ctx.audio.thud(0.9)
	if m.timer <= 0.0:
		ctx.dust(m.rx, m.rz, 3.5, 8, 3.0)
		_rest(m)


# It passes through rock near the car and the roof there follows it down:
# three boulders' worth, and more rock from then on.
func _eat(m: Mind, ctx: BiomeContext) -> void:
	var car := ctx.car
	for _try in 12:
		var angle := randf() * TAU
		var out := randf_range(30.0, 75.0)
		var x := car.x + sin(angle) * out
		var z := car.z + cos(angle) * out
		var depth := MinePlan.depth(x, z)
		if depth < 3.0 or depth > 8.0 or MinePlan.under_steel(x, z):
			continue
		m.ex = x
		m.ez = z
		m.eat_glow = 3.0
		for n in 3:
			var turn := TAU * float(n) / 3.0
			rock.fall(x + sin(turn) * 9.0, z + cos(turn) * 9.0, true, {"forced": true, "warning": 3.0 + 0.3 * float(n)})
		shift.roof_rate = minf(2.0, shift.roof_rate + 0.2)
		ctx.audio.monster_rumble(ctx.loudness(x, z))
		return


# Rock has landed. On a Knocker that is on the floor a rockfall takes a
# little, and a roof fall takes 8% and stuns it.
func rock_landed(f: Rockfall.Fall, ctx: BiomeContext) -> void:
	for m in _minds:
		if m.mode != LUNGE and m.mode != RISEN:
			continue
		var struck := false
		if m.mode == RISEN:
			struck = (m.rx - f.x) * (m.rx - f.x) + (m.rz - f.z) * (m.rz - f.z) < (f.radius + 3.0) * (f.radius + 3.0)
		else:
			for i in SEGMENTS:
				var at := _segment(m, i)
				if at.z <= 0.0 or at.z >= m.reach:
					continue
				if (at.x - f.x) * (at.x - f.x) + (at.y - f.z) * (at.y - f.z) < (f.radius + 2.6) * (f.radius + 2.6):
					struck = true
					break
		if not struck:
			continue
		# A roof fall counts in full only when it stuns: one that lands while
		# it is still reeling from the last, or cannot be stunned yet, is rock.
		var stuns := f.big and ctx.time >= m.stun_free
		ctx.shield(m.e, false)
		ctx.hurt_enemy(m.e, m.e.max_hp * (BIG_ROCK if stuns else SMALL_ROCK))
		m.last_hp = m.e.hp
		if stuns:
			m.stun = STUN_SECONDS
			m.stun_free = ctx.time + STUN_SECONDS + STUN_REST
			ctx.banner("KNOCKER STUNNED")


func draw(time_s: float, ctx: BiomeContext) -> void:
	for m in _minds:
		var band := BANDS[mini(m.n, BANDS.size() - 1)]
		var pulse := 0.5 + 0.5 * sin(time_s * 14.0)
		if m.eat_glow > 0.0:
			ctx.mark_patch(m.ex, m.ez, 6.0, Color(band.r, band.g, band.b, 0.18 + 0.2 * pulse))
		match m.mode:
			TRAVEL, KNOCK:
				# Glowing cracks sliding along the wall.
				if SimMath.in_view(m.x, m.z, 8.0) and MinePlan.depth(m.x, m.z) > -8.0:
					ctx.mark_patch(m.x, m.z, 3.4 if m.mode == TRAVEL else 4.4, Color(band.r, band.g, band.b, 0.25 + 0.3 * pulse))
			LUNGE_WARN:
				var warned := LUNGE_WARNING if not m.crossed_back else 1.2
				ctx.mark_lane(m.sx, m.sz, atan2(m.dx, m.dz), m.reach, LANE_WIDTH, m.timer / warned, band)
				ctx.mark_patch(m.sx, m.sz, 4.0, Color(band.r, band.g, band.b, 0.4 + 0.4 * pulse))
				# The arrow: which way it will come.
				for n in 3:
					var at := m.reach * (0.25 + 0.25 * float(n))
					ctx.mark_patch(m.sx + m.dx * at, m.sz + m.dz * at, 1.1 - 0.25 * float(n), Color(1.0, 1.0, 1.0, 0.75))
			LUNGE:
				_draw_crossing(m, band, time_s, ctx)
			RISE_WARN:
				ctx.mark(m.rx, m.rz, RISE_RADIUS, m.timer / RISE_WARNING, band)
				ctx.mark_patch(m.rx, m.rz, RISE_RADIUS * (1.0 - 0.6 * m.timer / RISE_WARNING), Color(0.0, 0.0, 0.0, 0.5))
			RISEN:
				_draw_tower(m, band, time_s, ctx)


func _draw_crossing(m: Mind, band: Color, time_s: float, ctx: BiomeContext) -> void:
	var yaw := atan2(m.dx, m.dz)
	var flare := 1.0
	var lit := band
	if m.stun > 0.0:
		flare = 1.35 + 0.1 * sin(time_s * 20.0)
		lit = band.lerp(Color(1.0, 1.0, 1.0), 0.5)
	for i in SEGMENTS:
		var at := _segment(m, i)
		if at.z < -1.0 or at.z > m.reach + 1.0:
			continue
		var y := ctx.ground(at.x, at.y) - 0.3
		var wave := sin(time_s * 9.0 - float(i) * 0.9) * 0.25 if m.stun <= 0.0 else 0.0
		if i == 0:
			_heads.push(at.x, y + wave, at.y, yaw)
		else:
			_plates.push(at.x, y + wave, at.y, yaw, 0.0, 0.0, 1.0 - 0.04 * float(i), 1.0, 1.0)
		_studs.push(at.x, y + wave, at.y, yaw + float(i) * 2.1)
		# The band behind this plate.
		var bx := at.x - m.dx * SEGMENT * 0.5
		var bz := at.y - m.dz * SEGMENT * 0.5
		if at.z - SEGMENT * 0.5 > 0.0 and i < SEGMENTS - 1:
			_bands.push(bx, y, bz, yaw, 0.0, 0.0, flare, flare, 1.0 + (flare - 1.0) * 2.0)
			_bands.tint(lit)


func _draw_tower(m: Mind, band: Color, time_s: float, ctx: BiomeContext) -> void:
	var y := ctx.ground(m.rx, m.rz)
	var sway := sin(time_s * 2.0) * 0.12 if m.stun <= 0.0 else 0.0
	var yaw := atan2(ctx.car.x - m.rx, ctx.car.z - m.rz)
	var up := SimMath.saturate((RISE_SECONDS - m.timer) / 0.35) * SimMath.saturate(m.timer / 0.5 + 0.2)
	var lit := band if m.stun <= 0.0 else band.lerp(Color(1.0, 1.0, 1.0), 0.5)
	var flare := 1.0 if m.stun <= 0.0 else 1.35
	for i in 4:
		# Stood on end: the plate's length runs up.
		var height := y + (float(3 - i) * SEGMENT + SEGMENT * 0.5) * up - 2.0
		var xform := Transform3D(
			Basis.from_euler(Vector3(PI * 0.5 + sway, -yaw, 0.0), EULER_ORDER_YXZ),
			Vector3(m.rx, height, -m.rz),
		)
		xform = xform.translated_local(Vector3(0.0, -2.0, 0.0))
		if i == 0:
			_heads.push_transform(xform)
		else:
			_plates.push_transform(xform)
		_studs.push_transform(xform)
		if i > 0:
			_bands.push(m.rx, height + SEGMENT * 0.5 - 1.6, m.rz, yaw, 0.0, 0.0, flare * 0.82, 0.26, flare * 4.0)
			_bands.tint(lit)
