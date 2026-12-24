class_name PlainsHerds
extends RefCounted

# Herds of rustback buffalo: the heart of the Plains (design/biomes/plains.md,
# section 4.1), kept in a form any biome can call. BiomePlains owns the one
# instance; reach it from another biome as `PlainsHerds.shared()`, which also
# makes sure it is built and running there:
#
#   var herds := PlainsHerds.shared(ctx)
#   var herd := herds.add_herd(ctx, x, z, 30, heading, PlainsHerds.GRAZE)
#   herds.spook_toward(herd, heading_to_run, ctx)
#
# and pass two of that biome's hooks on, or its herds neither bog the car down
# nor bolt from an explosion:
#
#   func on_player_hit(e, _damage, closing_speed, ctx): herds.player_hit(e, closing_speed, ctx)
#   func on_blast(x, z, _radius, _damage, ctx): herds.blast_at(x, z, ctx)
#
# A herd is one object: a centre, a heading and a list of slots, one per
# animal, each an offset in the herd's formation. An animal steers for its own
# slot and that is the whole of the flocking. Only the animals nearest the car
# are real enemies ("plains_buffalo", "plains_bull", "plains_nightbull"); the
# rest are ranks, drawn straight from the formation with no steering, no
# collision and no entry in the enemy list. A slot is promoted to a real enemy
# as the car nears it and demoted as it is left behind, carrying its health
# both ways.
#
# Herd states (Herd.state):
#
#   GRAZE --spooked--> ALERT (ALERT_SECONDS) --> STAMPEDE --run spent--> SPENT (SPENT_SECONDS) --> GRAZE
#   WALK  --spooked--> ALERT ...
#   BED   --spooked--> RISE (RISE_SECONDS) --> STAMPEDE
#   any   --SCATTER_SHARE of it killed within SCATTER_WINDOW--> SCATTER (SCATTER_SECONDS) --> removed
#   RIVER (the Crossing): committed. It never spooks, turns, bunches or scatters,
#         and is removed once it has run RIVER_RUN metres.
#
# Every transition goes through _set_state(), spook() or _scatter().
# Around a slowed car that has touched an animal, the real animals nearest it
# BUNCH (Enemy.mon_cooldown > 0): they walk in and ring it, and any bull in
# the ring gores. Smoke on a bunching animal sends it back for BACK_OFF_SECONDS
# (Enemy.mon_timer > 0 with mon_cooldown > 0).
#
# Per real animal the fields used are: data (its Herd), mon_state (its slot),
# mon_phase (gait), mon_cooldown (bunching, seconds left), mon_timer (shying or
# backing off, seconds left), ai_side (which way it shies), mon_x (a bull's
# gore cooldown), mon_z (a bull's gore wind-up, counting down), mon_anim (how
# far it is lying down).

const GRAZE := 0
const WALK := 1
const BED := 2
const ALERT := 3
const RISE := 4
const STAMPEDE := 5
const SPENT := 6
const SCATTER := 7
const RIVER := 8

const COW := 0
const BULL := 1
const NIGHT := 2
const KIND_IDS: Array[String] = ["plains_buffalo", "plains_bull", "plains_nightbull"]

const ALERT_SECONDS := 2.0
const RISE_SECONDS := 1.2
const SPENT_SECONDS := 6.0
const SCATTER_SECONDS := 8.0
const SCATTER_SHARE := 0.4
const SCATTER_WINDOW := 10.0
const STAMPEDE_SECONDS := Vector2(14.0, 20.0)
const STAMPEDE_METRES := 400.0
const RIVER_RUN := 900.0
const WALK_METRES := 240.0

const WALK_SPEED := 6.0
const RUN_SPEED := 14.0
const STAMPEDE_SPEED := 20.0
const SCATTER_SPEED := 22.0
const HERD_ACCEL := 9.0
const ANIMAL_ACCEL := 13.0
const SLOT_PULL := 1.8 # how hard an animal makes for its slot, per second

const GRAZE_SPREAD := 2.6 # disc radius is this times sqrt(n)
const BED_SPREAD := 1.9
const BLOCK_GAP := Vector2(3.6, 4.2) # across, along
const COLUMN_GAP := Vector2(5.0, 5.5)
const RIVER_GAP := Vector2(4.2, 8.0)
const RIVER_ABREAST := 8
const RIVER_BREAK := 12.0 # extra metres between pods
const BULL_SHARE := 0.125
const RANK_LOOSE := Vector2(0.9, 1.5) # how far out of its place in a rank an animal runs: across, along

const PROMOTE_RANGE := 70.0
const DEMOTE_RANGE := 85.0
const REAL_MIN := 20
const REAL_MAX := 36
const LEAD_SECONDS := 0.5
const ASSIGN_SECONDS := 0.1
const SENSE_SECONDS := 0.2
const TRAMPLE_SECONDS := 0.25
const TRAMPLE_AGAIN := 0.6

const SMOKE_SHY := 0.2 # the density that blinds a raider
const SHY_SECONDS := 1.5
const TURN_RATE := 0.7 # radians a second a herd swings away from smoke
const LOOK_AHEAD := [9.0, 20.0, 32.0, 44.0, 56.0]
const FRONT_SHY := 1.25 # it swings once smoke stands before this many of the five files of its front
const LOOK_STEP := 0.4 # radians between the headings tried

const HEAD_ON_KEEP := 0.55
const SPOOK_HIT_SPEED := 12.0
const BLAST_REACH := 60.0
const NITRO_REACH := 35.0

const PRESS_REACH := 5.2 # animals this close to the car are pressing on it
const PRESS_FULL := 4 # and this many of them is as hard as a herd presses
const PRESS_DRAG := 1.5 # the share of its speed the car loses a second in the press
const PRESS_ENGINE := 0.5 # and the share of its engine it keeps

const BUNCH_SPEED := 12.0 # the car bunches a herd below this
const BUNCH_RELEASE := 14.0
const BUNCH_NEAR := 14.0
const BUNCH_NEED := 6
const BUNCH_MOST := 10
const BUNCH_RING := 3.9 # an animal's centre from the car's: 2.2 m of hide from its flank
const BUNCH_WALK := 3.0
const BACK_OFF := 8.0
const BACK_OFF_SECONDS := 3.0
const GORE_WINDUP := 0.7
const GORE_EVERY := 3.0
const GORE_DAMAGE := 6.0
const GORE_SHOVE := 4.0

const LANE_METRES := 80.0
const LANE_SEGMENT := 10.0
const DUST_EDGE_ANIMALS := 6
const DUST_PER_SECOND := 4.0
const EYE_NEAR := 45.0
const EYE_FAR := 90.0

static var _shared: PlainsHerds


# The herds, built and running whatever biome the car is in.
static func shared(ctx: BiomeContext = null) -> PlainsHerds:
	if _shared == null:
		_shared = PlainsHerds.new()
	if ctx != null and _shared.host != null:
		ctx.director._build(_shared.host)
	return _shared


class Herd:
	extends RefCounted
	var state := GRAZE
	var timer := 0.0
	var x := 0.0
	var z := 0.0
	var heading := 0.0
	var sin_h := 0.0
	var cos_h := 1.0
	var speed := 0.0
	var run_heading := 0.0
	var ran := 0.0
	var turn := 0.0 # radians a second it is swinging, signed
	var n := 0
	var alive := 0
	var reals := 0
	# Each slot's place in the formation, metres to the right of the centre and
	# ahead of it, and where it was in the formation before: `morph` runs 0 to
	# 1 as the herd re-forms.
	var ax := PackedFloat32Array()
	var al := PackedFloat32Array()
	var pax := PackedFloat32Array()
	var pal := PackedFloat32Array()
	var morph := 1.0
	var morph_rate := 0.7
	var hp := PackedFloat32Array()
	var kind := PackedByteArray()
	var live := PackedByteArray()
	var luck := PackedFloat32Array() # 0 to 1, fixed per animal
	var real: Array[EnemySystem.Enemy] = []
	# The formation's outline in the herd's frame, and its grid when it has one.
	var half_w := 0.0
	var front := 0.0
	var back := 0.0
	var cols := 0
	var rows := 0
	var gap := Vector2.ONE
	var grid := PackedInt32Array()
	var stagger := 0.0
	var row_al := PackedFloat32Array()
	var committed := false # a Crossing
	var night := false # the Night Herd
	var no_scrap := false
	var tag := ""
	var site := -1
	var deaths := PackedFloat32Array() # the clock at each death
	var smoke_proof := 0.0 # the clock until which it ignores smoke
	var frozen := 0.0 # the share of its real animals frozen
	var top_speed := 0.0 # this state's
	var lie := 0.0 # 0 standing, 1 bedded
	var removed := false
	var threat: EnemySystem.Threat
	var dust := 0.0
	var age := 0.0
	var abreast := 0 # how many run side by side; 0 for as its size has it
	var crescent := 0.0 # how far its wings run ahead of its middle, metres per metre across squared

	func moving() -> bool:
		return state == STAMPEDE or state == RIVER or state == WALK or state == SPENT or state == SCATTER

	func running() -> bool:
		return state == STAMPEDE or state == RIVER

	# Where slot `i` stands now, in the world.
	func slot_at(i: int) -> Vector2:
		var lx := lerpf(pax[i], ax[i], morph)
		var ll := lerpf(pal[i], al[i], morph)
		return Vector2(x + cos_h * lx + sin_h * ll, z - sin_h * lx + cos_h * ll)

	# The middle of its front edge.
	func front_point() -> Vector2:
		return Vector2(x + sin_h * front, z + cos_h * front)

	# A point as (metres to the right of the centre, metres ahead of it).
	func to_local(px: float, pz: float) -> Vector2:
		var dx := px - x
		var dz := pz - z
		return Vector2(dx * cos_h - dz * sin_h, dx * sin_h + dz * cos_h)

	func contains(px: float, pz: float, pad: float = 0.0) -> bool:
		var p := to_local(px, pz)
		return absf(p.x) < half_w + pad and p.y < front + pad and p.y > back - pad


var host: BiomeCreature # the creature whose update() and draw() run this
var herds: Array[Herd] = []
var real_count := 0
var real_limit := REAL_MAX # lowered while a nemesis needs the room
var reach_scale := 1.0 # 2 once the herds are restless
var touched_at := -100.0 # the clock when the car last touched an animal
var thunder := 0.0 # how loud the nearest running herd is, 0 to 1
var on_gore := Callable() # (enemy, ctx): a bull has gored the car
var press := 0.0 # how hard the animals round the car are pressing on it, 0 to 1
var press_ease := 1.0 # what a plough on the car's nose makes of that: 1 none, 0 it drives through
var trampled := 0 # raiders killed under hooves this round
var turned := 0 # times a stampede was turned by smoke this round

var _assign := 0.0
var _sense := 0.0
var _trample := 0.0
var _last_time := 0.0
var _nitro_was := 0.0
var _hit_until := {} # raider instance id -> the clock until which it cannot be trampled again
var _frame := 0
var _bodies: Array[SimMath.InstanceBatch] = []
var _eyes: SimMath.InstanceBatch
var _lanes: SimMath.InstanceBatch
var _dust_walls: SimMath.InstanceBatch
var _lamps := 0.0
var _candidates: Array = []


# --- building a herd -------------------------------------------------------

# A herd of `count` animals centred on (x, z), facing `heading`. `options`:
#   "bulls"      the share that are bulls (BULL_SHARE)
#   "kind"       every animal is this kind (NIGHT for the Night Herd)
#   "committed"  a Crossing: it never spooks, turns, bunches or scatters
#   "tag"        a name for whoever made it
#   "no_scrap"   its animals drop nothing
#   "abreast"    how many run side by side in a stampede
#   "crescent"   how far a stampede's wings run ahead of its middle
func add_herd(ctx: BiomeContext, x: float, z: float, count: int, heading: float, state: int = GRAZE, options: Dictionary = {}) -> Herd:
	begin_round(ctx)
	var h := Herd.new()
	h.x = x
	h.z = z
	h.n = count
	h.alive = count
	h.committed = options.get("committed", false)
	h.tag = options.get("tag", "")
	h.no_scrap = options.get("no_scrap", false)
	h.abreast = options.get("abreast", 0)
	h.crescent = options.get("crescent", 0.0)
	h.ax.resize(count)
	h.al.resize(count)
	h.pax.resize(count)
	h.pal.resize(count)
	h.hp.resize(count)
	h.kind.resize(count)
	h.live.resize(count)
	h.luck.resize(count)
	h.real.resize(count)
	var forced: int = options.get("kind", -1)
	h.night = forced == NIGHT
	var bulls: float = options.get("bulls", BULL_SHARE)
	for i in count:
		var kind := forced if forced >= 0 else (BULL if randf() < bulls else COW)
		h.kind[i] = kind
		h.hp[i] = (ctx.enemies.specs[KIND_IDS[kind]] as EnemySystem.EnemySpec).hp
		h.live[i] = 1
		h.luck[i] = randf()
	_face(h, heading)
	_form(h, state)
	for i in count:
		h.pax[i] = h.ax[i]
		h.pal[i] = h.al[i]
	h.morph = 1.0
	_set_state(h, state)
	if state == BED:
		h.lie = 1.0
	herds.append(h)
	return h


func remove_herd(h: Herd, ctx: BiomeContext) -> void:
	if h.removed:
		return
	h.removed = true
	for i in h.n:
		var e := h.real[i]
		if e != null:
			h.hp[i] = e.hp
			h.real[i] = null
			if e.life == EnemySystem.LIFE_ACTIVE:
				e.data = null
				ctx.dismiss(e)
			real_count -= 1
	h.reals = 0


# Forgets the last round's herds, the first time it is called in a round.
func begin_round(ctx: BiomeContext) -> void:
	if ctx.once("plains_herds_round"):
		clear(ctx)


func clear(ctx: BiomeContext) -> void:
	for h in herds:
		h.removed = true
	herds.clear()
	real_count = 0
	touched_at = -100.0
	trampled = 0
	turned = 0
	thunder = 0.0
	press = 0.0
	real_limit = REAL_MAX
	reach_scale = 1.0
	_hit_until.clear()
	# Whatever animals the round left behind are no longer anybody's.
	for e in ctx.enemies.active:
		if e.data is Herd:
			e.data = null


func nearest_herd(x: float, z: float, reach: float, standing_only: bool = false) -> Herd:
	var best: Herd = null
	var best_sq := reach * reach
	for h in herds:
		if h.removed or h.committed or h.state == SCATTER or (standing_only and h.state >= ALERT):
			continue
		var d := (h.x - x) * (h.x - x) + (h.z - z) * (h.z - z)
		if d < best_sq:
			best_sq = d
			best = h
	return best


static func _face(h: Herd, heading: float) -> void:
	h.heading = heading
	h.sin_h = sin(heading)
	h.cos_h = cos(heading)


# Turns the herd's frame to `heading` without moving any animal: each slot's
# present place becomes where it re-forms from.
func _reframe(h: Herd, heading: float) -> void:
	var places := PackedVector2Array()
	places.resize(h.n)
	for i in h.n:
		places[i] = h.slot_at(i)
	_face(h, heading)
	for i in h.n:
		var p := h.to_local(places[i].x, places[i].y)
		h.pax[i] = p.x
		h.pal[i] = p.y
		h.ax[i] = p.x
		h.al[i] = p.y
	h.morph = 0.0


# Lays the herd's slots out for a state. The animals furthest forward now are
# given the places furthest forward, bulls first, so nobody has to cross the
# herd to reach a slot.
func _form(h: Herd, state: int) -> void:
	var order: Array = []
	for i in h.n:
		if h.live[i] == 1:
			order.append(i)
	var places := PackedVector2Array()
	var count := order.size()
	h.cols = 0
	h.rows = 0
	h.grid.clear()
	h.row_al.clear()
	h.stagger = 0.0
	match state:
		GRAZE, BED, ALERT, RISE:
			var spread := (BED_SPREAD if state == BED or state == RISE else GRAZE_SPREAD) * sqrt(float(maxi(1, count)))
			for k in count:
				var r := spread * sqrt((float(k) + 0.5) / float(count))
				var a := float(k) * 2.39996
				places.append(Vector2(sin(a) * r, cos(a) * r))
			h.half_w = spread + 2.0
			h.front = spread + 2.0
			h.back = -spread - 2.0
			# A disc has no front: whoever is nearest a place takes it.
			order.sort_custom(func(a: int, b: int) -> bool: return h.al[a] * h.al[a] + h.ax[a] * h.ax[a] < h.al[b] * h.al[b] + h.ax[b] * h.ax[b])
		_:
			var gap := BLOCK_GAP
			var abreast := clampi(roundi(sqrt(2.2 * float(count))), 6, 16)
			var breaks := 0
			if state == WALK:
				gap = COLUMN_GAP
				abreast = 5
			elif state == RIVER:
				gap = RIVER_GAP
				abreast = RIVER_ABREAST
				breaks = 3
				h.stagger = gap.x * 0.5
			elif h.abreast > 0:
				abreast = h.abreast
			abreast = mini(abreast, maxi(1, count))
			@warning_ignore("integer_division")
			var rows := (count + abreast - 1) / abreast
			var along := 0.0
			@warning_ignore("integer_division")
			var pod := maxi(4, rows / (breaks + 1))
			for row in rows:
				if breaks > 0 and row > 0 and row % pod == 0:
					along -= RIVER_BREAK
				h.row_al.append(along)
				along -= gap.y
			var length := -h.row_al[rows - 1]
			for row in rows:
				h.row_al[row] += length * 0.5
			h.cols = abreast
			h.rows = rows
			h.gap = gap
			h.grid.resize(abreast * rows)
			h.grid.fill(-1)
			for k in count:
				@warning_ignore("integer_division")
				var row := k / abreast
				var col := k % abreast
				var shift := h.stagger if row % 2 == 1 else 0.0
				var across := (float(col) - float(abreast - 1) * 0.5) * gap.x + shift
				# Nobody runs in step: each is a little out of its place, by its luck.
				var who: float = h.luck[order[k]]
				var loose := RANK_LOOSE if state != RIVER else RANK_LOOSE * 0.6
				places.append(Vector2(across + (who * 2.0 - 1.0) * loose.x, h.row_al[row] + h.crescent * across * across + (fmod(who * 7.3, 1.0) * 2.0 - 1.0) * loose.y))
			h.half_w = float(abreast) * gap.x * 0.5 + 1.0
			h.front = length * 0.5 + 2.0
			h.back = -length * 0.5 - 2.0
			# Front to back, bulls leading; then left to right within each rank.
			order.sort_custom(func(a: int, b: int) -> bool:
				var ka := h.al[a] + (1000.0 if h.kind[a] != COW and not h.night else 0.0)
				var kb := h.al[b] + (1000.0 if h.kind[b] != COW and not h.night else 0.0)
				return ka > kb)
			for row in rows:
				var from := row * abreast
				var rank := order.slice(from, mini(from + abreast, count))
				rank.sort_custom(func(a: int, b: int) -> bool: return h.ax[a] < h.ax[b])
				for c in rank.size():
					order[from + c] = rank[c]
					h.grid[from + c] = rank[c]
	for k in count:
		var slot: int = order[k]
		# Where it is now becomes where it comes from.
		var lx := lerpf(h.pax[slot], h.ax[slot], h.morph)
		var ll := lerpf(h.pal[slot], h.al[slot], h.morph)
		h.pax[slot] = lx
		h.pal[slot] = ll
		h.ax[slot] = places[k].x
		h.al[slot] = places[k].y
	h.morph = 0.0


func _set_state(h: Herd, state: int) -> void:
	h.state = state
	h.turn = 0.0
	match state:
		GRAZE:
			h.top_speed = 3.0
			h.morph_rate = 0.25
		BED:
			h.top_speed = 0.0
			h.morph_rate = 0.25
		WALK:
			h.top_speed = WALK_SPEED + 3.0
			h.morph_rate = 0.3
			h.ran = 0.0
		ALERT:
			h.top_speed = 0.0
			h.timer = ALERT_SECONDS
		RISE:
			h.top_speed = 0.0
			h.timer = RISE_SECONDS
		STAMPEDE:
			h.top_speed = STAMPEDE_SPEED + 4.0
			h.morph_rate = 0.55
			h.timer = randf_range(STAMPEDE_SECONDS.x, STAMPEDE_SECONDS.y)
			h.ran = 0.0
		SPENT:
			h.top_speed = WALK_SPEED + 3.0
			h.timer = SPENT_SECONDS
		SCATTER:
			h.top_speed = SCATTER_SPEED
			h.morph_rate = 1.0 / SCATTER_SECONDS
			h.timer = SCATTER_SECONDS
		RIVER:
			h.top_speed = RUN_SPEED + 4.0
			h.morph_rate = 0.5
			h.ran = 0.0


# --- spooking --------------------------------------------------------------

# Frightens a herd so that it runs directly away from a point.
func spook(h: Herd, from_x: float, from_z: float, ctx: BiomeContext) -> bool:
	var dx := h.x - from_x
	var dz := h.z - from_z
	if dx * dx + dz * dz < 0.01:
		dx = sin(h.heading)
		dz = cos(h.heading)
	return spook_toward(h, atan2(dx, dz), ctx)


# Frightens a herd so that it runs along `heading`. False when it is already
# running, or is not a herd that can be frightened.
func spook_toward(h: Herd, heading: float, ctx: BiomeContext) -> bool:
	if h.removed or h.committed or h.state >= ALERT:
		return false
	h.run_heading = heading
	var was_bedded := h.state == BED
	_set_state(h, RISE if was_bedded else ALERT)
	for i in h.n:
		var e := h.real[i]
		if e != null:
			e.mon_cooldown = 0.0
			e.mon_timer = 0.0
	if ctx.in_view(h.x, h.z, h.half_w + 10.0):
		# A ring of dust bursts from under it.
		for k in 14:
			var a := float(k) / 14.0 * TAU
			ctx.dust(h.x + sin(a) * h.half_w * 0.8, h.z + cos(a) * h.half_w * 0.8, 1.5, 1, 3.0)
	ctx.audio.monster_rumble(ctx.loudness(h.x, h.z) * 0.9)
	return true


# Every herd whose nearest edge is within `reach` of a point runs from it.
func spook_near(x: float, z: float, reach: float, ctx: BiomeContext) -> int:
	var count := 0
	for h in herds:
		if h.removed or h.committed or h.state >= ALERT:
			continue
		var d := sqrt((h.x - x) * (h.x - x) + (h.z - z) * (h.z - z)) - h.half_w
		if d < reach * reach_scale and spook(h, x, z, ctx):
			count += 1
	return count


# A standing herd lies down (BED) or gets up (GRAZE).
func settle(h: Herd, state: int) -> void:
	if h.removed or h.committed or h.state == state or (h.state != GRAZE and h.state != BED):
		return
	_form(h, state)
	_set_state(h, state)


# Puts a herd somewhere else, as it stands. Its real animals go back to the
# ranks first, so do it out of sight.
func move_herd(h: Herd, x: float, z: float, ctx: BiomeContext) -> void:
	for i in h.n:
		if h.real[i] != null:
			_demote(h, i, ctx)
	h.x = x
	h.z = z


# Turns a running herd by up to `most` radians towards a point: a drover's goad.
func goad(h: Herd, x: float, z: float, most: float) -> void:
	if h.state != STAMPEDE:
		return
	var want := atan2(x - h.x, z - h.z)
	_reframe(h, h.heading + clampf(SimMath.wrap_angle(want - h.heading), -most, most))
	_form(h, STAMPEDE)


func _run(h: Herd) -> void:
	_reframe(h, h.run_heading)
	_form(h, STAMPEDE)
	_set_state(h, STAMPEDE)


func _scatter(h: Herd, ctx: BiomeContext) -> void:
	var away := atan2(h.x - ctx.car.x, h.z - ctx.car.z)
	_reframe(h, away)
	for i in h.n:
		# Every animal on its own heading, within 60 degrees of away.
		var a := (h.luck[i] * 2.0 - 1.0) * PI / 3.0
		var reach := SCATTER_SPEED * SCATTER_SECONDS * (0.7 + 0.3 * fmod(h.luck[i] * 7.0, 1.0))
		h.ax[i] = h.pax[i] + sin(a) * reach
		h.al[i] = h.pal[i] + cos(a) * reach
	h.morph = 0.0
	h.half_w = SCATTER_SPEED * SCATTER_SECONDS
	h.front = h.half_w
	h.back = -h.half_w
	h.cols = 0
	h.grid.clear()
	_set_state(h, SCATTER)
	for i in h.n:
		var e := h.real[i]
		if e != null:
			e.mon_cooldown = 0.0


# The whole of what a car hitting a herd animal does, for a biome's
# on_player_hit(): returns false if `e` is not one of a herd's. Ram Plow parts
# the herd a little; the Juggernaut nearly drives through.
func player_hit(e: EnemySystem.Enemy, closing_speed: float, ctx: BiomeContext) -> bool:
	var driver: BiomeCreature = (e.spec as EnemySystem.EnemySpec).driver
	if driver == null or driver.get("is_herd_animal") != true:
		return false
	var keep := HEAD_ON_KEEP
	if ctx.stats.ram_immune:
		keep = 0.9
		e.seize_timer = maxf(e.seize_timer, 1.2) # its shockwave staggers the animal
	elif ctx.stats.ram_front_armor >= Upgrades.RAM_FRONT_ARMOR[4]:
		keep = 0.8
	elif ctx.stats.ram_front_armor > 0.0:
		keep = 0.7
	car_hit(e, closing_speed, keep, ctx)
	ctx.audio.bellow(0.5)
	return true


# --- notices from the biome ------------------------------------------------

# An animal has met the car at `closing` m/s: bleeds the car's speed when the
# hit is head-on (it is the way the car is going that counts, not where its
# nose points) and frightens the herd the way the car was travelling.
func car_hit(e: EnemySystem.Enemy, closing: float, keep: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	touched_at = ctx.time
	var speed := sqrt(car.vx * car.vx + car.vz * car.vz)
	var dx := e.x - car.x
	var dz := e.z - car.z
	var dist := sqrt(dx * dx + dz * dz)
	if speed > 1.0 and dist > 0.1:
		var facing := (car.vx * dx + car.vz * dz) / (speed * dist)
		var head_on := SimMath.smoothstep_f(0.55, 0.9, facing) * clampf((closing - 10.0) / 15.0, 0.0, 1.0)
		if head_on > 0.0:
			var share := lerpf(1.0, keep, head_on)
			car.vx *= share
			car.vz *= share
			ctx.shake(0.25 + 0.4 * head_on)
			ctx.dust(e.x, e.z, 2.0, 5, 3.5)
	var h := e.data as Herd
	if h != null and closing >= SPOOK_HIT_SPEED and speed > 1.0:
		spook_toward(h, atan2(car.vx, car.vz), ctx)


func blast_at(x: float, z: float, ctx: BiomeContext) -> void:
	spook_near(x, z, BLAST_REACH, ctx)


# An animal of a herd has been killed.
func animal_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	var h := e.data as Herd
	if h == null or h.removed:
		return
	var i := e.mon_state
	if i < 0 or i >= h.n or h.real[i] != e:
		return
	h.real[i] = null
	h.live[i] = 0
	h.alive -= 1
	h.reals -= 1
	real_count -= 1
	h.deaths.append(ctx.time)
	for c in h.grid.size():
		if h.grid[c] == i:
			h.grid[c] = -1
			break


# --- the frame -------------------------------------------------------------

func update(dt: float, ctx: BiomeContext) -> void:
	begin_round(ctx)
	_last_time = ctx.time
	_frame += 1
	if herds.is_empty():
		press = 0.0
		thunder = SimMath.damp(thunder, 0.0, 3.0, dt)
		_nitro_was = ctx.nitro
		return

	# Nitro igniting frightens whatever is close.
	if ctx.nitro > 0.2 and _nitro_was <= 0.2:
		for h in herds:
			if not h.removed and not h.committed and h.state < ALERT:
				var d := sqrt((h.x - ctx.car.x) * (h.x - ctx.car.x) + (h.z - ctx.car.z) * (h.z - ctx.car.z)) - h.half_w
				if d < NITRO_REACH * reach_scale:
					spook(h, ctx.car.x, ctx.car.z, ctx)
	_nitro_was = ctx.nitro

	var loudest := 0.0
	for h in herds:
		_update_herd(h, dt, ctx)
		if h.running() or h.state == SCATTER:
			loudest = maxf(loudest, SimMath.saturate(1.2 - ctx.distance_to_car(h.x, h.z) / 160.0) * SimMath.saturate(float(h.alive) / 24.0 + 0.3))
	thunder = SimMath.damp(thunder, loudest, 4.0, dt)

	# In among them the car is wading: it is held back for as long as it is
	# shoulder to shoulder with animals, whichever way it points.
	if press > 0.0:
		ctx.car_mods.add_drag(PRESS_DRAG * press * press_ease)
		ctx.car_mods.scale_engine(1.0 - (1.0 - PRESS_ENGINE) * press * press_ease)

	_assign -= dt
	if _assign <= 0.0:
		_assign = ASSIGN_SECONDS
		_assign_reals(ctx)
		_update_bunch(ctx)
	_sense -= dt
	if _sense <= 0.0:
		_sense = SENSE_SECONDS
		for h in herds:
			_sense_smoke(h, ctx)
	_trample -= dt
	if _trample <= 0.0:
		_trample = TRAMPLE_SECONDS
		for h in herds:
			_trample_raiders(h, ctx)
			_warn(h, ctx)
	_update_gores(dt, ctx)

	for i in range(herds.size() - 1, -1, -1):
		if herds[i].removed:
			herds.remove_at(i)


func _update_herd(h: Herd, dt: float, ctx: BiomeContext) -> void:
	if h.removed:
		return
	h.age += dt
	h.morph = minf(1.0, h.morph + h.morph_rate * dt)
	var want := 0.0
	match h.state:
		WALK:
			want = WALK_SPEED
			h.ran += h.speed * dt
			if h.ran > WALK_METRES:
				_form(h, GRAZE)
				_set_state(h, GRAZE)
		ALERT, RISE:
			h.timer -= dt
			if h.timer <= 0.0:
				_run(h)
		STAMPEDE:
			want = STAMPEDE_SPEED * (0.9 if h.night else 1.0)
			h.timer -= dt
			h.ran += h.speed * dt
			if h.turn != 0.0:
				_face(h, h.heading + h.turn * dt)
			if h.timer <= 0.0 or h.ran > STAMPEDE_METRES:
				_set_state(h, SPENT)
		SPENT:
			want = WALK_SPEED
			h.timer -= dt
			if h.timer <= 0.0:
				_form(h, GRAZE)
				_set_state(h, GRAZE)
		SCATTER:
			h.timer -= dt
			if h.timer <= 0.0:
				remove_herd(h, ctx)
				return
		RIVER:
			want = RUN_SPEED
			h.ran += h.speed * dt
			if h.ran > RIVER_RUN:
				remove_herd(h, ctx)
				return
	want *= 1.0 - SimMath.saturate(h.frozen * 3.0)
	h.speed = move_toward(h.speed, want, HERD_ACCEL * dt)
	h.x += h.sin_h * h.speed * dt
	h.z += h.cos_h * h.speed * dt
	h.lie = move_toward(h.lie, 1.0 if h.state == BED else 0.0, dt / (RISE_SECONDS if h.state != BED else 3.0))

	# It breaks when too much of it dies too fast.
	if not h.deaths.is_empty() and not h.committed and h.state != SCATTER:
		while not h.deaths.is_empty() and h.deaths[0] < ctx.time - SCATTER_WINDOW:
			h.deaths.remove_at(0)
		if float(h.deaths.size()) >= SCATTER_SHARE * float(h.alive + h.deaths.size()) and h.deaths.size() >= 3:
			_scatter(h, ctx)
	if h.alive <= 0:
		remove_herd(h, ctx)
		return

	# Dust from under the hooves of a few animals on its edges.
	if h.speed > 4.0 and ctx.in_view(h.x, h.z, h.half_w + maxf(h.front, -h.back)):
		h.dust += dt * DUST_PER_SECOND * float(DUST_EDGE_ANIMALS) * SimMath.saturate(h.speed / RUN_SPEED)
		while h.dust >= 1.0:
			h.dust -= 1.0
			var i := randi() % h.n
			if h.live[i] == 1:
				var p := h.slot_at(i)
				if SimMath.in_view(p.x, p.y, 6.0):
					ctx.smoke.emit(
						SmokeSystem.PUFF_DUST, p.x, DesertTerrain.ground_height(p.x, p.y) + 0.4, p.y,
						h.sin_h * h.speed * 0.3, randf_range(1.0, 2.6), h.cos_h * h.speed * 0.3,
						randf_range(1.0, 1.7), 1.6, randf_range(1.2, 2.2), 0.55, 0.2,
					)


# Makes real enemies of the slots nearest the car and ranks of the rest.
func _assign_reals(ctx: BiomeContext) -> void:
	var car := ctx.car
	var fx := car.x + car.vx * LEAD_SECONDS
	var fz := car.z + car.vz * LEAD_SECONDS
	# Raiders come first: the herds have what the cap leaves, within their own limits.
	var others := ctx.alive() - real_count
	var limit := clampi(ctx.biome.alive_cap - others - 2, mini(REAL_MIN, real_limit), real_limit)
	var promote_sq := PROMOTE_RANGE * PROMOTE_RANGE
	var demote_sq := DEMOTE_RANGE * DEMOTE_RANGE
	_candidates.clear()
	var pressing := 0
	var furthest: EnemySystem.Enemy = null
	var furthest_sq := 0.0
	for h in herds:
		if h.removed:
			continue
		var reach := PROMOTE_RANGE + h.half_w + maxf(h.front, -h.back)
		if absf(h.x - fx) > reach or absf(h.z - fz) > reach:
			# Nowhere near: whatever of it is real goes back to the ranks.
			if h.reals > 0:
				for i in h.n:
					if h.real[i] != null:
						_demote(h, i, ctx)
			continue
		var frozen := 0
		for i in h.n:
			if h.live[i] == 0:
				continue
			var e := h.real[i]
			if e != null:
				if e.life != EnemySystem.LIFE_ACTIVE or e.gone:
					# Taken out by something other than a kill (a round reset).
					h.real[i] = null
					h.reals -= 1
					real_count -= 1
					continue
				if e.seize_timer > 0.0:
					frozen += 1
				if (e.x - car.x) * (e.x - car.x) + (e.z - car.z) * (e.z - car.z) < PRESS_REACH * PRESS_REACH:
					pressing += 1
				var d := (e.x - fx) * (e.x - fx) + (e.z - fz) * (e.z - fz)
				if d > demote_sq:
					_demote(h, i, ctx)
				elif d > furthest_sq and e.mon_cooldown <= 0.0:
					furthest_sq = d
					furthest = e
				continue
			var lx := lerpf(h.pax[i], h.ax[i], h.morph)
			var ll := lerpf(h.pal[i], h.al[i], h.morph)
			var px := h.x + h.cos_h * lx + h.sin_h * ll - fx
			var pz := h.z - h.sin_h * lx + h.cos_h * ll - fz
			var d2 := px * px + pz * pz
			if d2 < promote_sq:
				_candidates.append([d2, h, i])
		h.frozen = float(frozen) / float(maxi(1, h.reals))
	press = SimMath.saturate(float(pressing - 1) / float(PRESS_FULL - 1))
	if _candidates.is_empty():
		return
	_candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var swaps := 3
	for entry: Array in _candidates:
		if real_count >= limit:
			# Full: a rank much nearer than the furthest real animal takes its place.
			var near: bool = entry[0] < 14.0 * 14.0
			if swaps <= 0 or furthest == null or (not near and entry[0] > furthest_sq * 0.6):
				break
			swaps -= 1
			var fh := furthest.data as Herd
			if fh != null:
				_demote(fh, furthest.mon_state, ctx)
			furthest = null
		if not _promote(entry[1], entry[2], ctx):
			break


func _promote(h: Herd, i: int, ctx: BiomeContext) -> bool:
	var p := h.slot_at(i)
	var facing := h.heading if h.state != GRAZE and h.state != BED else h.heading + h.luck[i] * TAU
	var e := ctx.spawn(KIND_IDS[h.kind[i]], p.x, p.y, facing, {"hp_scale": 1.0, "keep": true, "no_scrap": h.no_scrap})
	if e == null:
		return false
	e.hp = h.hp[i]
	e.data = h
	e.mon_state = i
	e.vx = h.sin_h * h.speed
	e.vz = h.cos_h * h.speed
	e.mon_phase = h.luck[i] * TAU + h.age * _gait(h.speed)
	e.mon_anim = h.lie
	e.mon_cooldown = 0.0
	e.mon_timer = 0.0
	e.mon_x = randf_range(0.5, GORE_EVERY)
	e.mon_z = 0.0
	h.real[i] = e
	h.reals += 1
	real_count += 1
	return true


func _demote(h: Herd, i: int, ctx: BiomeContext) -> void:
	var e := h.real[i]
	if e == null:
		return
	h.hp[i] = e.hp
	h.real[i] = null
	h.reals -= 1
	real_count -= 1
	e.data = null
	ctx.dismiss(e)


static func _gait(speed: float) -> float:
	return 2.0 + speed * 0.55


# Steers one real animal: called for each, every frame.
func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	var h := e.data as Herd
	if h == null or h.removed:
		# Nobody's: it stands where it is.
		e.vx = move_toward(e.vx, 0.0, ANIMAL_ACCEL * dt)
		e.vz = move_toward(e.vz, 0.0, ANIMAL_ACCEL * dt)
		return
	var i := e.mon_state
	var lx := lerpf(h.pax[i], h.ax[i], h.morph)
	var ll := lerpf(h.pal[i], h.al[i], h.morph)
	var top := h.top_speed
	var hvx := h.sin_h * h.speed
	var hvz := h.cos_h * h.speed
	if e.mon_timer > 0.0:
		e.mon_timer -= dt
	var tx: float
	var tz: float
	if e.mon_cooldown > 0.0:
		# Bunching: walk in and stand shoulder to shoulder round the car, or
		# back off from its smoke.
		e.mon_cooldown -= dt
		var car := ctx.car
		var ox := e.x - car.x
		var oz := e.z - car.z
		var od := maxf(0.5, sqrt(ox * ox + oz * oz))
		var ring := BUNCH_RING + (BACK_OFF if e.mon_timer > 0.0 else 0.0)
		tx = car.x + ox / od * ring
		tz = car.z + oz / od * ring
		top = BACK_OFF if e.mon_timer > 0.0 else (BUNCH_WALK if od < ring + 4.0 else WALK_SPEED)
		hvx = car.vx
		hvz = car.vz
	else:
		if e.mon_timer > 0.0:
			lx += e.ai_side * 7.0 # shying out of line
		tx = h.x + h.cos_h * lx + h.sin_h * ll
		tz = h.z - h.sin_h * lx + h.cos_h * ll
		# A look at the smoke ahead of its nose, five times a second.
		if ((_frame + i) % 12) == 0 and ctx.time >= h.smoke_proof and h.state != BED:
			var nx := e.x + sin(e.heading) * 3.7
			var nz := e.z + cos(e.heading) * 3.7
			if ctx.smoke.sample_density(nx, nz) > SMOKE_SHY:
				var rx := cos(e.heading) * 3.0
				var rz := -sin(e.heading) * 3.0
				e.ai_side = -1.0 if ctx.smoke.sample_density(nx + rx, nz + rz) > ctx.smoke.sample_density(nx - rx, nz - rz) else 1.0
				e.mon_timer = SHY_SECONDS
	var wvx := hvx + (tx - e.x) * SLOT_PULL
	var wvz := hvz + (tz - e.z) * SLOT_PULL
	var ws := sqrt(wvx * wvx + wvz * wvz)
	if ws > top:
		wvx *= top / maxf(ws, 0.001)
		wvz *= top / maxf(ws, 0.001)
	if e.seize_timer > 0.0:
		wvx = 0.0
		wvz = 0.0
	var accel := ANIMAL_ACCEL * dt
	if e.oil_slip > 0.4:
		accel *= 0.12 # down on the oil and sliding
	e.vx = move_toward(e.vx, wvx, accel)
	e.vz = move_toward(e.vz, wvz, accel)
	var sp := e.vx * e.vx + e.vz * e.vz
	var face := e.heading
	if e.mon_cooldown > 0.0 and e.mon_timer <= 0.0:
		face = atan2(ctx.car.x - e.x, ctx.car.z - e.z)
	elif sp > 2.25:
		face = atan2(e.vx, e.vz)
	elif h.state == ALERT or h.state == RISE:
		face = h.run_heading
	e.heading += clampf(SimMath.wrap_angle(face - e.heading), -4.0 * dt, 4.0 * dt)
	e.mon_phase += dt * _gait(sqrt(sp))
	e.mon_anim = h.lie


# Looks at the smoke a herd is in, or running at, five times a second. A
# standing herd with smoke on a fifth of it runs from the middle of the
# smoke; a running one swings away from smoke across its front, towards
# whichever heading has least of it, so it ends up running along the line.
func _sense_smoke(h: Herd, ctx: BiomeContext) -> void:
	if h.removed or h.committed or ctx.time < h.smoke_proof:
		h.turn = 0.0
		return
	var smoke := ctx.smoke
	if absf(h.x - ctx.car.x) > 260.0 or absf(h.z - ctx.car.z) > 260.0:
		h.turn = 0.0
		return
	if h.state < ALERT:
		var step := maxi(1, h.n / 16)
		var seen := 0
		var hit := 0
		var sx := 0.0
		var sz := 0.0
		for i in range(0, h.n, step):
			if h.live[i] == 0:
				continue
			seen += 1
			var p := h.slot_at(i)
			if smoke.sample_density(p.x, p.y) > SMOKE_SHY:
				hit += 1
				sx += p.x
				sz += p.y
		if seen > 0 and hit * 5 >= seen and hit >= 2:
			spook(h, sx / float(hit), sz / float(hit), ctx)
		return
	if h.state != STAMPEDE:
		return
	var f := h.front_point()
	var here := _smoke_along(smoke, f, h.heading, h.half_w)
	if here <= FRONT_SHY:
		h.turn = 0.0
		return
	var best := here
	var best_k := 0
	for k: int in [-1, 1, -2, 2, -3, 3]:
		var d := _smoke_along(smoke, f, h.heading + float(k) * LOOK_STEP, h.half_w) + 0.12 * absf(float(k))
		# Keep swinging the way it already is unless the other way is much clearer.
		if h.turn != 0.0 and signf(float(k)) != signf(h.turn):
			d += 1.0
		if d < best - 0.05:
			best = d
			best_k = k
	if best_k == 0:
		h.turn = 0.0
		return
	if h.turn == 0.0:
		turned += 1
	h.turn = TURN_RATE * signf(float(best_k))
	# The herd keeps its shape as it swings: the slots are fixed in its frame.


# How much of a herd's front has smoke ahead of it on a heading: five files
# across the front, each counted by the thickest smoke in its way, so a thin
# line drawn right across scores as much as a cloud. 0 to 5.
static func _smoke_along(smoke: SmokeSystem, from: Vector2, heading: float, half_w: float) -> float:
	var fx := sin(heading)
	var fz := cos(heading)
	var total := 0.0
	for side: float in [-0.8, -0.4, 0.0, 0.4, 0.8]:
		var ox := fz * side * half_w
		var oz := -fx * side * half_w
		var thickest := 0.0
		for reach: float in LOOK_AHEAD:
			thickest = maxf(thickest, smoke.sample_density(from.x + fx * reach + ox, from.y + fz * reach + oz))
		total += minf(1.0, thickest / SMOKE_SHY) if thickest > SMOKE_SHY * 0.5 else 0.0
	return total


# What a running herd does to raiders it catches: bikes are killed outright,
# everything else loses a share of its health. A raider among the ranks of any
# herd is held to the herd's pace. Four times a second.
func _trample_raiders(h: Herd, ctx: BiomeContext) -> void:
	if h.removed or h.cols <= 0:
		return
	var running := h.running() and h.speed > 8.0
	var reach := h.half_w + maxf(h.front, -h.back) + 6.0
	var most := h.speed + 4.0
	for e in ctx.enemies.active:
		var spec := e.spec as EnemySystem.EnemySpec
		if spec.driver != null and spec.driver.get("is_herd_animal") == true:
			continue
		if absf(e.x - h.x) > reach or absf(e.z - h.z) > reach or e.tier > 0 or e.final_boss:
			continue
		var p := h.to_local(e.x, e.z)
		# Which slot of the grid it is in, if any.
		var row := -1
		for r in h.rows:
			if absf(p.y - h.row_al[r]) < h.gap.y * 0.5:
				row = r
				break
		if row < 0:
			continue
		var shift := h.stagger if row % 2 == 1 else 0.0
		var col := roundi((p.x - shift) / h.gap.x + float(h.cols - 1) * 0.5)
		if col < 0 or col >= h.cols:
			continue
		var slot := h.grid[row * h.cols + col]
		if slot < 0 or h.live[slot] == 0:
			continue
		# In among the animals: it goes at their pace.
		var sp := sqrt(e.vx * e.vx + e.vz * e.vz)
		if sp > most and h.real[slot] == null:
			e.vx *= most / sp
			e.vz *= most / sp
		if not running:
			continue
		var id := e.get_instance_id()
		if float(_hit_until.get(id, 0.0)) > ctx.time:
			continue
		_hit_until[id] = ctx.time + TRAMPLE_AGAIN
		var share := 0.02
		if spec.fragile:
			share = 2.0
		elif spec.kind == "buggy" or spec.custom_raider:
			share = 0.6
		elif spec.kind == "interceptor":
			share = 0.35
		elif spec.kind == "truck":
			share = 0.1
		elif spec.mass < 1.0:
			share = 0.6
		if spec.mass >= 3.5:
			share = 0.02
		var before := e.hp
		ctx.hurt_enemy(e, e.max_hp * share)
		if before > 0.0 and e.hp <= 0.0:
			trampled += 1
		e.vx += h.sin_h * 6.0
		e.vz += h.cos_h * 6.0
		e.reel = maxf(e.reel, 0.6)
		e.flinch = 1.0
		if ctx.in_view(e.x, e.z):
			ctx.dust(e.x, e.z, 1.5, 3, 3.0)
	if _hit_until.size() > 160:
		_hit_until.clear()


# The HUD marker and the rumble: shown while a running herd's lane will cross
# near where the car will be in the next six seconds.
func _warn(h: Herd, ctx: BiomeContext) -> void:
	if h.removed or not (h.running() or h.state == ALERT or h.state == RISE):
		return
	var car := ctx.car
	var heading := h.heading if h.running() else h.run_heading
	var fx := sin(heading)
	var fz := cos(heading)
	var speed := STAMPEDE_SPEED if not h.running() else maxf(h.speed, 8.0)
	var danger := false
	var eta := 6.0
	var reach := h.half_w + 30.0
	if h.state == RIVER:
		reach = h.half_w + 10.0
	for step in 13:
		var t := float(step) * 0.5
		var lead := maxf(0.0, t - (h.timer if not h.running() else 0.0))
		var cx := car.x + car.vx * t - (h.x + fx * speed * lead)
		var cz := car.z + car.vz * t - (h.z + fz * speed * lead)
		var across := cx * fz - cz * fx
		var along := cx * fx + cz * fz
		if absf(across) < reach and along < h.front + 12.0 and along > h.back - 6.0:
			danger = true
			eta = t
			break
	if not danger:
		return
	var f := h.front_point()
	if h.threat == null or h.threat.countdown <= 0.0:
		h.threat = ctx.warn_of_place("crossing" if h.state == RIVER else "stampede", 0.6, f.x, f.y)
	h.threat.countdown = 0.6
	h.threat.x = f.x
	h.threat.z = f.y
	h.threat.distance = ctx.distance_to_car(f.x, f.y)
	ctx.shake(lerpf(0.2, 0.05, SimMath.saturate(eta / 6.0)))


# --- bunching and goring ---------------------------------------------------

func _update_bunch(ctx: BiomeContext) -> void:
	var car := ctx.car
	var speed := sqrt(car.vx * car.vx + car.vz * car.vz)
	if speed > BUNCH_RELEASE:
		touched_at = -100.0
		return
	if speed > BUNCH_SPEED or ctx.time - touched_at > 2.5:
		return
	var near: Array = []
	for h in herds:
		if h.removed or h.committed or h.reals == 0 or h.state == SCATTER or h.state == ALERT or h.state == RISE or h.state == STAMPEDE:
			continue
		if not h.contains(car.x, car.z, BUNCH_NEAR):
			continue
		for i in h.n:
			var e := h.real[i]
			if e == null or e.seize_timer > 0.0 or e.net_timer > 0.0:
				continue
			var d := (e.x - car.x) * (e.x - car.x) + (e.z - car.z) * (e.z - car.z)
			if d < BUNCH_NEAR * BUNCH_NEAR:
				near.append([d, e])
	if near.size() < BUNCH_NEED:
		return
	touched_at = ctx.time # it holds for as long as the car stays slow among them
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in mini(BUNCH_MOST, near.size()):
		var e: EnemySystem.Enemy = near[k][1]
		e.mon_cooldown = 1.0
		# Smoke on it sends it back.
		if e.blind_timer > 0.0 and e.mon_timer <= 0.0:
			e.mon_timer = BACK_OFF_SECONDS


func _update_gores(dt: float, ctx: BiomeContext) -> void:
	if ctx.time - touched_at > 3.0:
		return
	var car := ctx.car
	for h in herds:
		if h.removed or h.reals == 0:
			continue
		for i in h.n:
			var e := h.real[i]
			if e == null or h.kind[i] == COW:
				continue
			if e.mon_z > 0.0:
				e.mon_z -= dt
				if e.mon_z <= 0.0:
					var dx := car.x - e.x
					var dz := car.z - e.z
					if dx * dx + dz * dz < 6.5 * 6.5 and e.seize_timer <= 0.0:
						# A toss of the horns, sideways out of the ring.
						var side := 1.0 if dx * cos(car.heading) - dz * sin(car.heading) >= 0.0 else -1.0
						if ctx.hurt_car(GORE_DAMAGE, "gore", e.x, e.z):
							ctx.shove_car(cos(car.heading) * side, -sin(car.heading) * side, GORE_SHOVE, 0.9 * side)
						if on_gore.is_valid():
							on_gore.call(e, ctx)
				continue
			e.mon_x -= dt
			if e.mon_x <= 0.0 and e.mon_cooldown > 0.0 and e.mon_timer <= 0.0:
				var d := (car.x - e.x) * (car.x - e.x) + (car.z - e.z) * (car.z - e.z)
				if d < 6.0 * 6.0:
					e.mon_x = GORE_EVERY
					e.mon_z = GORE_WINDUP


# --- drawing ---------------------------------------------------------------

# Called once, from the host creature's build().
func build(creature: BiomeCreature, meshes: Array[Mesh], most: Array[int]) -> void:
	host = creature
	for k in meshes.size():
		_bodies.append(creature.add_batch(meshes[k], most[k]))
	var eye := SphereMesh.new()
	eye.radius = 0.5
	eye.height = 1.0
	eye.radial_segments = 6
	eye.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	_eyes = SimMath.InstanceBatch.new(creature._stage, eye, glow, 400, true, false, "PlainsHerdEyes")
	creature._batches.append(_eyes)
	var strip := PlaneMesh.new()
	strip.size = Vector2(1.0, 1.0)
	var lane_material := ShaderMaterial.new()
	lane_material.shader = load("res://shaders/plains_lane.gdshader")
	lane_material.render_priority = 19
	_lanes = SimMath.InstanceBatch.new(creature._stage, strip, lane_material, 96, true, false, "PlainsHerdLanes", true)
	creature._batches.append(_lanes)
	var dome := SphereMesh.new()
	dome.radius = 0.5
	dome.height = 1.0
	dome.radial_segments = 12
	dome.rings = 6
	var dust_material := ShaderMaterial.new()
	dust_material.shader = load("res://shaders/plains_dust_wall.gdshader")
	_dust_walls = SimMath.InstanceBatch.new(creature._stage, dome, dust_material, 24, false, false, "PlainsHerdDust", true)
	creature._batches.append(_dust_walls)


# One real animal.
func draw_one(e: EnemySystem.Enemy, time_s: float) -> void:
	var h := e.data as Herd
	var kind := KIND_IDS.find((e.spec as EnemySystem.EnemySpec).id)
	if kind < 0:
		kind = COW
	var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
	_push_animal(kind, e.x, e.z, e.heading, e.mon_phase, speed, e.mon_anim, e.flinch, h != null and h.state == ALERT, time_s)
	if e.mon_z > 0.0:
		# Horns flashing white before a gore.
		var y := DesertTerrain.ground_height(e.x, e.z) + 2.6
		var flash := 0.6 + 0.4 * sin(time_s * 40.0)
		_eyes.push(e.x + sin(e.heading) * 2.0, y, e.z + cos(e.heading) * 2.0, 0.0, 0.0, 0.0, 2.6 * flash, 0.5, 2.6 * flash)
		_eyes.tint(Color(1.0, 1.0, 0.95))
	if _lamps > 0.05 or kind == NIGHT:
		_push_eyes(kind, e.x, e.z, e.heading, h)


func _push_animal(kind: int, x: float, z: float, heading: float, phase: float, speed: float, lie: float, flinch: float, alert: bool, time_s: float) -> void:
	var stride := SimMath.saturate(speed / RUN_SPEED)
	var y := DesertTerrain.ground_height(x, z)
	var hop := absf(sin(phase)) * 0.28 * stride
	var pitch := sin(phase * 2.0 + 0.6) * 0.1 * stride
	if alert:
		pitch -= 0.1 # heads up
	var shake := flinch * 0.05 * sin(time_s * 55.0 + phase)
	var squat := 1.0 - 0.48 * lie
	_bodies[kind].push(x, y + hop - 0.25 * lie, z, heading, pitch, sin(phase) * 0.04 * stride + shake, 1.0 + shake, squat, 1.0 + shake)


func _push_eyes(kind: int, x: float, z: float, heading: float, h: Herd) -> void:
	var size := 1.25 if kind != COW else 1.0
	var fx := sin(heading)
	var fz := cos(heading)
	var lie := h.lie if h != null else 0.0
	var y := DesertTerrain.ground_height(x, z) + (1.75 - 0.8 * lie) * size
	var color := Color(0.75, 1.0, 0.7) * _lamps
	var across := 0.24 * size
	var eye := 0.22
	if kind == NIGHT:
		color = Color(1.0, 1.0, 1.0) if h != null and _last_time < h.smoke_proof else Color(1.0, 0.28, 0.1)
		eye = 0.3
	for side: float in [-1.0, 1.0]:
		_eyes.push(x + fx * 1.75 * size + fz * across * side, y, z + fz * 1.75 * size - fx * across * side, 0.0, 0.0, 0.0, eye, eye, eye)
		_eyes.tint(color)


# Everything that is not one real animal: the ranks, eyeshine, the lanes and
# the dust walls.
func draw(time_s: float, ctx: BiomeContext) -> void:
	if herds.is_empty():
		return
	_lamps = SimMath.smoothstep_f(780.0, 900.0, ctx.time) if not ctx.biome.underground else 1.0
	var car := ctx.car
	var beam_x := sin(car.heading)
	var beam_z := cos(car.heading)
	for h in herds:
		if h.removed:
			continue
		var span := h.half_w + maxf(h.front, -h.back)
		if not SimMath.in_view(h.x, h.z, span + LANE_METRES):
			continue
		_draw_lane(h, time_s)
		if h.alive == h.reals or not SimMath.in_view(h.x, h.z, span + 6.0):
			continue
		var grazing := h.state == GRAZE or h.state == BED
		var alert := h.state == ALERT
		var gait := h.age * _gait(h.speed)
		var m := h.morph
		# Slots that are still re-forming move at up to the herd's top speed.
		var pace := h.speed
		if m < 1.0 and h.state != GRAZE and h.state != BED:
			pace = maxf(pace, h.top_speed * 0.7)
		var eyes := _lamps > 0.05 or h.night
		for i in h.n:
			if h.live[i] == 0 or h.real[i] != null:
				continue
			var lx := lerpf(h.pax[i], h.ax[i], m)
			var ll := lerpf(h.pal[i], h.al[i], m)
			var x := h.x + h.cos_h * lx + h.sin_h * ll
			var z := h.z - h.sin_h * lx + h.cos_h * ll
			if not SimMath.in_view(x, z, 5.0):
				continue
			var heading := h.heading + h.luck[i] * TAU if grazing else (h.run_heading if alert else h.heading)
			if h.state == SCATTER:
				heading = h.heading + (h.luck[i] * 2.0 - 1.0) * PI / 3.0
			var kind := h.kind[i]
			_push_animal(kind, x, z, heading, h.luck[i] * TAU + gait, pace, h.lie, 0.0, alert, time_s)
			if eyes:
				if kind == NIGHT:
					_push_eyes(kind, x, z, heading, h)
				else:
					var dx := x - car.x
					var dz := z - car.z
					var d := dx * dx + dz * dz
					if d < EYE_NEAR * EYE_NEAR or (d < EYE_FAR * EYE_FAR and dx * beam_x + dz * beam_z > 0.8 * sqrt(d)):
						_push_eyes(kind, x, z, heading, h)
		_draw_dust_wall(h)


# The lane: a strip of chevrons on the ground ahead of the front, as wide as
# the front, running the way the herd is going. It shows from ALERT on.
func _draw_lane(h: Herd, _time_s: float) -> void:
	if not (h.state == ALERT or h.state == RISE or h.state == STAMPEDE or h.state == RIVER):
		return
	var heading := h.heading
	var width := h.half_w * 2.0
	var from := h.front_point()
	var strength := 1.0
	if h.state == ALERT or h.state == RISE:
		heading = h.run_heading
		var abreast := clampi(roundi(sqrt(2.2 * float(h.alive))), 6, 16)
		width = float(abreast) * BLOCK_GAP.x + 2.0
		from = Vector2(h.x + sin(heading) * h.half_w * 0.6, h.z + cos(heading) * h.half_w * 0.6)
		strength = 1.0 - 0.6 * (h.timer / ALERT_SECONDS)
	var fx := sin(heading)
	var fz := cos(heading)
	var segments := int(LANE_METRES / LANE_SEGMENT)
	var color := Color(1.0, 0.86, 0.5) if not h.night else Color(1.0, 0.45, 0.3)
	# Each length is laid from the ground at one end to the ground at the
	# other, so that they join up over rolling ground.
	var near_y := DesertTerrain.ground_height(from.x, from.y)
	for s in segments:
		var mid := (float(s) + 0.5) * LANE_SEGMENT
		var x := from.x + fx * mid
		var z := from.y + fz * mid
		var far_y := DesertTerrain.ground_height(x + fx * LANE_SEGMENT * 0.5, z + fz * LANE_SEGMENT * 0.5)
		_lanes.push(x, (near_y + far_y) * 0.5 + 0.35, z, heading, -atan2(far_y - near_y, LANE_SEGMENT), 0.0, width, 1.0, LANE_SEGMENT)
		near_y = far_y
		_lanes.tint(color)
		_lanes.set_custom(Color(float(s) * LANE_SEGMENT, LANE_SEGMENT, width, strength * (1.0 - float(s) / float(segments) * 0.75)))


# A wall of dust standing behind a running herd, so it shows from further off
# than the animals do.
func _draw_dust_wall(h: Herd) -> void:
	if h.speed < 5.0:
		return
	var strength := SimMath.saturate((h.speed - 5.0) / 9.0)
	var width := h.half_w * 2.4
	var count := 1 if h.state != RIVER else 4
	for k in count:
		var along := h.back - 4.0 if count == 1 else lerpf(h.front - 20.0, h.back - 4.0, float(k) / float(count - 1))
		var x := h.x + h.sin_h * along
		var z := h.z + h.cos_h * along
		if not SimMath.in_view(x, z, width):
			continue
		_dust_walls.push(x, DesertTerrain.ground_height(x, z) + 0.5, z, h.heading, 0.0, 0.0, width, 18.0, 22.0)
		_dust_walls.set_custom(Color(strength, float(k) * 3.7 + h.x * 0.01, 0.0, 0.0))
