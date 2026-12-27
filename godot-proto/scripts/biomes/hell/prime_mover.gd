class_name PrimeMover
extends BiomeCreature

# The Prime Mover: the end of the game. A locomotive the size of a house on
# the Terminus's turntable. Brief: design/biomes/hell.md, section 7.
#
# Nothing hurts it while it runs. Choke it, then break it: smoke laid where
# its four intake bells sweep fills the Choke gauge; full, the engine stalls
# and its bands open; rams (and weapons) break them. All the bands of a phase
# broken, it vents and goes into the next:
#
#   WAITING --the car crosses onto the plate--> RUNNING --gauge full--> STALLED --time up--> RUNNING
#   STALLED --the phase's last band breaks--> VENTING --> RUNNING, a phase on
#   STALLED --the flywheel breaks--> DYING --> DAYLIGHT --parked in it, or tired of waiting--> LIFTING --> won
#
# In phases 1 and 2 it stands on the turntable and turns to face the car. In
# phase 3 it runs along the track through the pit (`_track`):
#
#   HALT --> WINDUP --> CHARGE --> BRAKE --> HALT
#
# One Enemy stands for it, so that the framework's final boss and the
# player's weapons work: the "core". While the engine runs the core is out of
# reach outside the wall, and shielded. In a stall it sits in the open band
# nearest the car, and what it loses comes off that band. Killing it is the
# last thing that happens, when the lift goes up: that is what wins the run.

const ID := "hell_prime_mover"
const TITLE := "The Prime Mover"
const CORE_HP := 4000000.0

const HALF_LENGTH := 12.0
const HALF_WIDTH := 5.0
const CAR_PAD := 1.7
const START_AT := 80.0
const LEAN := 0.4
const LEAN_MOST := 11.0
const LEFT_BEHIND := 86.0 # raiders further from the middle than this are shut out

const WAITING := 0
const RUNNING := 1
const STALLED := 2
const VENTING := 3
const DYING := 4
const DAYLIGHT := 5
const LIFTING := 6
const WON := 7

const HALT := 0
const WINDUP := 1
const CHARGE := 2
const BRAKE := 3

# By phase, 1 to 3.
const GAUGE: Array[float] = [0.0, 500.0, 680.0, 530.0]
const STALL: Array[float] = [0.0, 8.0, 7.5, 7.0]
const TURN: Array[float] = [0.0, 0.45, 0.6, 0.0]
const BEAT: Array[float] = [0.0, 3.5, 2.8, 2.2]
const BREATH: Array[float] = [0.0, 3.0, 4.0, 0.0]
const PHASE_NAMES: Array[String] = ["", "CHOKE IT: drift close, smoke its intakes", "UNDER LOAD", "RUNAWAY: smoke along the rails"]

const BELLS: Array[Vector2] = [Vector2(5.0, 5.0), Vector2(5.0, -5.0), Vector2(-5.0, 5.0), Vector2(-5.0, -5.0)]
const BELL_REACH: Array[float] = [3.5, 7.5, 11.5] # metres out from a mouth it draws from
const BELL_DENSITY := 2.5
const BELL_GAIN := 0.5
const DRINKING := 0.12
const DRAIN_AFTER: Array[float] = [0.0, 2.0, 2.0, 5.0] # by phase: on the rails it is out of the smoke half the time
const DRAIN := 0.03
const PALL_DRAIN := 0.1
const COUGH_GAIN := 0.15
const COUGH_EVERY := 2.0

const BAND_REACH := 4.3
const BAND_HP := 500.0
const RAM_FULL := 22.0
const RAM_LEAST := 8.0
const RAM_TAKES := 34.0
const RAM_TAKES_LEAST := 12.0
const DASH_TAKES := 40.0
const PLOW_ADDS := 0.5
const JUGGERNAUT_ADDS := 0.8
const RAM_GAP := 0.35
const WALL_SPEED := 11.0
const WALL_DAMAGE := 0.55
const WALL_MOST := 16.0
const EMBER_TAKES := 20.0
const FROST_ADDS := 1.5

const BREATH_EVERY := 9.0
const BREATH_TELL := 1.3
const BREATH_LENGTH := 50.0
const BREATH_HALF := deg_to_rad(8.0)
const BREATH_DAMAGE := 26.0
const CLUNK := 0.6
const STOMP_RADIUS := 6.0
const STOMP_DAMAGE := 18.0
const STOMP_EVERY := 6.0
const SLAG_DAMAGE := 4.0
const CREW_HP := 34.0
const CREW_BACK := 8.0
const MOULD_EVERY: Array[float] = [0.0, 22.0, 18.0, 16.0]
const MOST_ALIVE := 28
const RINGS := [[30.0, 8], [50.0, 12], [72.0, 16]]
const STACK_PALL_EVERY := 10.0
const VENT_SECONDS := 1.5
const VENT_REACH := 60.0
const VENT_KICK := 16.0

const HALT_SECONDS := 3.0
const WINDUP_SECONDS := 1.5
const CHARGE_ACCEL := 12.0
const CHARGE_SPEED := 28.0
const TRACK_END := 60.0 # its middle goes no further from the pit's
const PAST_CAR := 4.0 # it stops alongside whoever stays by the rails, in their smoke
const CHARGE_DAMAGE := 45.0
const LANE_HALF := 4.5
const WAKE_RADIUS := 5.0
const WAKE_BLACK := 9.0

const DEATH_SLOW := 0.4
const DEATH_SLOW_SECONDS := 1.2
const APART_SECONDS := 3.4
const DAYLIGHT_AT := 6.0
const SHAFT_RADIUS := 11.0
const PARK_SPEED := 6.0
const PARK_WAIT := 20.0
const LIFT_SECONDS := 3.0

const HOT := Color(1.0, 0.36, 0.07)
const WHITE_HOT := Color(1.0, 0.93, 0.74)
const CHOKED := Color(0.62, 0.9, 1.0)

var lights: HellLights
var beat: HellBeat
var pall: Pall
var fires: HellFires
var flues: Flues
var bolts: HellBolts
var terminus: HellTerminus

var _fast := FastWorld.new()
var _can_check_box := _fast.has_method(&"any_enemy_in_box")
var mode := WAITING
var phase := 1
var x := 0.0
var z := 0.0
var heading := -PI * 0.5
var speed := 0.0
var choke := 0.0
var bands: Array[Band] = []
var core: EnemySystem.Enemy
var clock := 0.0 # seconds since the gate dropped
var stalls := 0 # for the tools
var rams := 0
var journal: Array[String] = []

var _timer := 0.0
var _band_hp := 1000.0
var _core_left := 0.0
var _dry := 0.0
var _drink: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _ember := 0.0
var _toxic := 0.0
var _shock := 0.0
var _frost := 0.0
var _cough := 0.0
var _breath := 0.0 # under 0 the tell, over 0 burning, counting to the end of either
var _breathing := 0 # 0 no, 1 tell, 2 burning
var _breath_wait := 6.0
var _reversed := false
var _sweep := 0.0
var _stomp_wait := 5.0
var _mould_wait := 10.0
var _moulds_sent := 0
var _moulds_broken := 0
var _spoke_wait := 5.0
var _ring_step := 0
var _rings := []
var _crew: Array[Fitter] = []
var _track := HALT
var _track_timer := 0.0
var _goal := 0.0
var _wake := 0.0
var _struck_car := 0.0
var _hull_wait := 0.0
var _chuff := 0.0
var _wheel_turn := 0.0
var _shake := 0.0
var _rollout: Array[EnemySystem.Enemy] = [] # Forerunners shut outside, on their way through a stall
var _rollout_wait := 0.0
var _wreckage: Array[Wreckage] = []
var _wheel_x := 0.0
var _wheel_z := 0.0
var _wheel_way := 0.0
var _wheel_gone := 0.0
var _parked := 0.0
var _hp_held := 0.0
var _white: ColorRect

var _blocks: SimMath.InstanceBatch
var _wheels: SimMath.InstanceBatch
var _doors: SimMath.InstanceBatch
var _grilles: SimMath.InstanceBatch
var _shutters: SimMath.InstanceBatch
var _hubs: SimMath.InstanceBatch
var _holes: SimMath.InstanceBatch
var _men: SimMath.InstanceBatch
var _scraps: Array[SimMath.InstanceBatch] = []
var _cones: SimMath.InstanceBatch
var _shafts: SimMath.InstanceBatch


class Band:
	extends RefCounted
	var title := ""
	var at := Vector3.ZERO # in the block's space: right, up, forward
	var faces := 0.0 # the way it faces, from the block's own front
	var integrity := 100.0
	var open := false
	var last := false # opens only when the others are broken
	var wait := 0.0
	var flash := 0.0


class Fitter:
	extends RefCounted
	var at := Vector2.ZERO # right and forward
	var role := 0 # 0 gun, 1 wrench, 2 molotov
	var hp := CREW_HP
	var away := 0.0
	var reload := 2.0
	var burst := 0
	var hop := 0.0


class Wreckage:
	extends RefCounted
	var kind := 0
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vy := 0.0
	var vz := 0.0
	var pitch := 0.0
	var roll := 0.0
	var yaw := 0.0
	var spin := 0.0
	var down := false


func _init() -> void:
	id = ID
	title = TITLE
	like = "rig"
	stats = {
		"hp": CORE_HP, "speed": 0.0, "accel": 0.0, "turn": 0.0, "grip": 0.0, "damage": 0.0, "scrap": 0.0, "mass": 4000.0,
		"radius": 2.2, "half_length": 0.05, "half_width": 0.05, "height": 6.0, "sway": 0.0,
		"front_armor": 0.0, "side_armor": 0.0, "rear_armor": 0.0, "front_bonus": 0.0, "side_bonus": 0.0, "rear_bonus": 0.0,
		"recycles": false, "anchored": false,
	}
	mechanical = true
	gibs = ""


func build(ctx: BiomeContext) -> void:
	HellSounds.add_to(ctx.audio)
	var iron := ctx.world.scenery_material()
	_blocks = add_batch(PrimeMoverArt.block(), 1)
	_wheels = add_batch(PrimeMoverArt.flywheel(), 1)
	_grilles = add_batch(PrimeMoverArt.grille(), 1)
	_shutters = add_batch(PrimeMoverArt.shutter(), 4)
	_holes = add_batch(PrimeMoverArt.hole(), 6)
	_men = add_batch(PrimeMoverArt.fitter(), 6)
	for mesh in PrimeMoverArt.scraps():
		_scraps.append(add_batch(mesh, 14))
	for batch: SimMath.InstanceBatch in [_blocks, _wheels, _grilles, _shutters, _holes, _men] + _scraps:
		batch.node.material_override = iron
	_doors = add_batch(PrimeMoverArt.door(), 1, true, true)
	_hubs = add_batch(PrimeMoverArt.band(), 4, true, true)
	var light := HellLights.light_material()
	_cones = SimMath.InstanceBatch.new(_stage, PrimeMoverArt.cone(), light, 6, true, false, "PrimeMoverCones")
	_shafts = SimMath.InstanceBatch.new(_stage, PrimeMoverArt.shaft(), light, 2, true, false, "Daylight")
	_batches.append(_cones)
	_batches.append(_shafts)
	var layer := CanvasLayer.new()
	layer.name = "LiftWhite"
	layer.layer = 5
	_white = ColorRect.new()
	_white.color = Color(1.0, 0.98, 0.94, 0.0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.visible = false
	layer.add_child(_white)
	_stage.add_child(layer)


# --- coming and going ---

# A round has begun in Hell, or ended.
func reset(ctx: BiomeContext) -> void:
	var pit := HellTerminus.centre()
	x = pit.x
	z = pit.y
	heading = -PI * 0.5
	speed = 0.0
	mode = WAITING
	phase = 1
	choke = 0.0
	clock = 0.0
	stalls = 0
	rams = 0
	core = null
	journal.clear()
	_rings.clear()
	_crew.clear()
	_wreckage.clear()
	_rollout.clear()
	_wheel_gone = 0.0
	_shake = 0.0
	_breathing = 0
	bands.clear()
	Engine.time_scale = 1.0
	beat.held_period = 0.0
	ctx.camera_back = 1.0
	ctx.camera_lean = Vector2.ZERO
	if _white != null:
		_white.visible = false
	_man(2, 2, 0)


# Biome.spawn_final_boss(): the framework says the car is close.
func arrive(ctx: BiomeContext) -> EnemySystem.Enemy:
	if core != null and core.life == EnemySystem.LIFE_ACTIVE:
		return core
	var out := _out_of_reach()
	return ctx.spawn(ID, out.x, out.y, 0.0, {"hp_scale": 1.0, "no_scrap": true, "keep": true, "always": true})


func on_spawn(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	core = e
	_core_left = e.hp
	ctx.shield(e, true)


static func _out_of_reach() -> Vector2:
	return HellTerminus.centre() + Vector2(0.0, 300.0)


# Out of the way of everything, or in a band: where it stands is up to
# _hold_core(), and nothing the native update does to it lasts.
func steer(e: EnemySystem.Enemy, _dt: float, _ctx: BiomeContext) -> void:
	e.vx = 0.0
	e.vz = 0.0
	e.net_timer = 0.0
	e.seize_timer = 0.0


func on_killed(_e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	mode = WON
	_say("won")
	ctx.suspend_spawns(false)
	ctx.camera_back = 1.0
	ctx.camera_lean = Vector2.ZERO
	Engine.time_scale = 1.0


func fighting() -> bool:
	return mode == RUNNING or mode == STALLED or mode == VENTING


func _say(what: String) -> void:
	journal.append("%6.1f  %s" % [clock, what])


# --- the block's own space ---

func at_local(right: float, forward: float) -> Vector2:
	var fx := sin(heading)
	var fz := cos(heading)
	return Vector2(x + right * fz + forward * fx, z - right * fx + forward * fz)


func to_local(px: float, pz: float) -> Vector2:
	var fx := sin(heading)
	var fz := cos(heading)
	return Vector2((px - x) * fz - (pz - z) * fx, (px - x) * fx + (pz - z) * fz)


func _bands_of(which: int) -> Array[Band]:
	var rows := []
	match which:
		1: rows = [["the left cylinder head", Vector3(-5.0, 4.2, 9.0), -PI * 0.5], ["the right cylinder head", Vector3(5.0, 4.2, 9.0), PI * 0.5]]
		2: rows = [["the left bearing", Vector3(-5.0, 4.4, 0.0), -PI * 0.5], ["the right bearing", Vector3(5.0, 4.4, 0.0), PI * 0.5], ["the firebox door", Vector3(0.0, 5.0, 11.6), 0.0]]
		3: rows = [["the firebox", Vector3(0.0, 5.0, 11.6), 0.0], ["the left flank", Vector3(-5.0, 4.4, 0.0), -PI * 0.5], ["the right flank", Vector3(5.0, 4.4, 0.0), PI * 0.5], ["the flywheel", Vector3(0.0, 4.4, -12.4), PI]]
	var out: Array[Band] = []
	for row: Array in rows:
		var band := Band.new()
		band.title = row[0]
		band.at = row[1]
		band.faces = row[2]
		band.last = band.title == "the flywheel"
		out.append(band)
	return out


# What is left of it all, 1 to 0, over the bands of three phases.
func health() -> float:
	var left := 0.0
	for band in bands:
		left += band.integrity
	left += 100.0 * (7.0 if phase == 1 else (4.0 if phase == 2 else 0.0))
	return left / 900.0


# --- every frame ---

func update(dt: float, ctx: BiomeContext) -> void:
	if ctx.biome.id != "hell" or bands.is_empty() and mode != WAITING:
		return
	_shake = maxf(0.0, _shake - dt)
	_struck_car = maxf(0.0, _struck_car - dt)
	_hull_wait = maxf(0.0, _hull_wait - dt)
	var pit := HellTerminus.centre()
	match mode:
		WAITING:
			_wheel_turn += dt * 1.2
			if core != null and ctx.distance_to_car(pit.x, pit.y) < START_AT:
				_begin(ctx)
			elif core != null and ctx.distance_to_car(pit.x, pit.y) < 175.0 and ctx.once("terminus_banner"):
				ctx.banner("THE TERMINUS: no way back")
		RUNNING:
			_wheel_turn += dt * (5.0 + 3.0 * float(phase))
			_run(dt, ctx)
		STALLED:
			_wheel_turn += dt * 0.4
			_stalled(dt, ctx)
		VENTING:
			_vent(dt, ctx)
		DYING, DAYLIGHT, LIFTING:
			_end(dt, ctx)
	if mode != WAITING:
		# Both of them on the screen, the block clear of the boss bar.
		var focus := Vector2(x, z) if mode < DYING else pit
		ctx.camera_lean = ((focus - Vector2(ctx.car.x, ctx.car.z)) * LEAN).limit_length(LEAN_MOST)
	if mode != WAITING and mode < DYING:
		clock += dt
		_roll_out(dt, ctx)
		ctx.boss_bar(TITLE, health(), _stall_left() if mode == STALLED else choke / GAUGE[phase], PackedFloat32Array([4.0 / 9.0, 7.0 / 9.0]))
	elif mode >= DYING and mode != WON:
		ctx.boss_bar(TITLE, 0.0)
	if mode < DYING:
		_keep_clear(dt, ctx)
	_hold_core(ctx)


func _stall_left() -> float:
	return SimMath.saturate(_timer / STALL[phase])


func _begin(ctx: BiomeContext) -> void:
	mode = RUNNING
	clock = 0.0
	_band_hp = BAND_HP * ctx.hp_scale
	bands = _bands_of(1)
	_rings = flues.add_rings(HellTerminus.centre(), RINGS)
	_breath_wait = 7.0
	_stomp_wait = 6.0
	_mould_wait = 12.0
	_say("the gate drops, band health %d" % int(_band_hp))
	terminus.seal(ctx)
	ctx.suspend_spawns(true)
	ctx.spawner.threats = ctx.spawner.threats.filter(func(threat: EnemySystem.Threat) -> bool: return threat.kind == "nemesis")
	ctx.camera_back = 1.15
	beat.held_period = BEAT[1]
	ctx.banner(PHASE_NAMES[1])
	ctx.audio.train_horn()
	# Whatever was chasing is on the other side of the ribs. The Forerunners
	# find a way round, through the stalls.
	var pit := HellTerminus.centre()
	for e in ctx.enemies.active:
		if e == core or (e.x - pit.x) * (e.x - pit.x) + (e.z - pit.y) * (e.z - pit.y) < LEFT_BEHIND * LEFT_BEHIND:
			continue
		if e.tier > 0:
			_rollout.append(e)
		else:
			ctx.dismiss(e)
	_rollout_wait = 6.0


# Forerunners shut out by the ribs come in through a stall, one at a time.
func _roll_out(dt: float, ctx: BiomeContext) -> void:
	if _rollout.is_empty():
		return
	var pit := HellTerminus.centre()
	for e in _rollout:
		if e.x < pit.x - LEFT_BEHIND:
			e.vx = 0.0
			e.vz = 0.0
	_rollout_wait -= dt
	if _rollout_wait > 0.0:
		return
	_rollout_wait = 2.0
	var e: EnemySystem.Enemy = _rollout.pop_front()
	if e.life != EnemySystem.LIFE_ACTIVE:
		return
	var mouth := stall_away_from(ctx.car.x, ctx.car.z)
	terminus.open_stall(int(mouth.w), 5.0)
	e.x = mouth.x
	e.z = mouth.y
	e.heading = mouth.z
	e.vx = sin(mouth.z) * 14.0
	e.vz = cos(mouth.z) * 14.0


# A stall's mouth well away from a point: (x, z, heading, slot).
func stall_away_from(px: float, pz: float, least: float = 60.0) -> Vector4:
	var best := Vector4.ZERO
	var score := -INF
	for slot in HellTerminus.stalls():
		var mouth := HellTerminus.stall_mouth(slot, 7.0)
		var away := sqrt((mouth.x - px) * (mouth.x - px) + (mouth.y - pz) * (mouth.y - pz))
		var worth := minf(away, least) + randf() * 25.0
		if worth > score:
			score = worth
			best = Vector4(mouth.x, mouth.y, mouth.z, float(slot))
	return best


# --- running ---

func _run(dt: float, ctx: BiomeContext) -> void:
	_drink_smoke(dt, ctx)
	if choke >= GAUGE[phase]:
		_stall(ctx)
		return
	if phase < 3:
		_turn(dt, ctx)
		_breathe(dt, ctx)
	else:
		_shuttle(dt, ctx)
	_fire_flues()
	_stomp_wait -= dt
	if _stomp_wait <= 0.0 and phase < 3:
		_stomp_wait = STOMP_EVERY
		_stomp(ctx)
	_mould_wait -= dt
	if _mould_wait <= 0.0:
		_mould_wait = MOULD_EVERY[phase]
		_roll_moulds(ctx)
	if phase == 2:
		_spoke_wait -= dt
		if _spoke_wait <= 0.0:
			_spoke_wait = STACK_PALL_EVERY
			_lay_spoke(ctx)
	_crew_work(dt, ctx)
	_chuff -= dt
	if _chuff <= 0.0:
		_chuff = 0.5 / float(phase)
		ctx.audio.train_chuff(0.7, ctx.loudness(x, z) * 0.5)
		if SimMath.in_view(x, z, 20.0):
			for n in 2:
				var at := at_local(1.75 if n == 0 else -1.75, 5.4 - 3.7 * float(randi() % 4))
				ctx.smoke.emit(SmokeSystem.PUFF_SOOT, at.x, ctx.ground(x, z) + 12.6, at.y, SimMath.rand_signed(1.0), 5.0, SimMath.rand_signed(1.0), 1.0, 2.4, 1.2, 0.9, 0.6)


# The bells: each draws smoke in from a strip in front of its mouth.
func _drink_smoke(dt: float, ctx: BiomeContext) -> void:
	var gain := 0.0
	var black := 0
	_ember = maxf(0.0, _ember - dt)
	_toxic = maxf(0.0, _toxic - dt)
	_shock = maxf(0.0, _shock - dt)
	_frost = maxf(0.0, _frost - dt)
	for n in BELLS.size():
		var bell := BELLS[n]
		var side := signf(bell.x)
		var thick := 0.0
		var drowned := false
		for reach in BELL_REACH:
			var at := at_local(bell.x + side * reach, bell.y)
			var sample := ctx.smoke.sample(at.x, at.y, _sample, 0.0, 0.0, 0.0)
			thick = maxf(thick, sample.total)
			if sample.total > DRINKING:
				var by := sample.by_comp
				_ember = 3.0 if by[SmokeMixtures.COMP_EMBER] > 0.1 else _ember
				_toxic = 3.0 if by[SmokeMixtures.COMP_TOXIC] > 0.1 else _toxic
				_shock = 3.0 if by[SmokeMixtures.COMP_STATIC] > 0.1 else _shock
				_frost = 3.0 if by[SmokeMixtures.COMP_COOLANT] > 0.1 else _frost
			if pall.black_at(at.x, at.y) != null:
				drowned = true
		if drowned:
			black += 1
		# Thin smoke is worth more than its weight, thick no more than BELL_DENSITY.
		var drinks := BELL_DENSITY * (1.0 - exp(-thick / 1.4)) if thick > DRINKING else 0.0
		gain += drinks
		_drink[n] = SimMath.damp(_drink[n], drinks / BELL_DENSITY, 6.0, dt)
	_dry = 0.0 if gain > 0.0 else _dry + dt
	choke += gain * ctx.stats.smoke_damage * BELL_GAIN * dt
	if _dry > DRAIN_AFTER[phase] and _toxic <= 0.0:
		choke -= GAUGE[phase] * DRAIN * dt
	choke -= GAUGE[phase] * PALL_DRAIN * float(black) * dt
	choke = clampf(choke, 0.0, GAUGE[phase])


var _sample := SmokeSystem.SmokeSample.new()


# Flame has run up a spoke of its own Pall to the stacks: Pall.on_burnt.
func pall_burnt(segment: Pall.Segment, ctx: BiomeContext) -> void:
	if segment.tag != "spoke" or mode != RUNNING or clock < _cough:
		return
	if (segment.x - x) * (segment.x - x) + (segment.z - z) * (segment.z - z) > 24.0 * 24.0:
		return
	_cough = clock + COUGH_EVERY
	choke = minf(GAUGE[phase], choke + GAUGE[phase] * COUGH_GAIN)
	_shake = 0.6
	_say("coughs on its own Pall")
	ctx.banner("ITS OWN SMOKE CHOKES IT")
	ctx.audio.play(HellSounds.COUGH, 1.0, 0.6)


func _turn(dt: float, ctx: BiomeContext) -> void:
	var most := TURN[phase] * dt
	if _breathing == 2 and phase == 2:
		# Halfway through a burn the turntable clunks, stops, and goes back.
		var gone := BREATH[2] - _breath
		if not _reversed and gone > BREATH[2] * 0.45:
			_reversed = true
			ctx.audio.play(HellSounds.BAND, 0.7, 0.7)
			ctx.shake(0.3)
		if _reversed:
			if gone > BREATH[2] * 0.45 + CLUNK:
				heading = SimMath.wrap_angle(heading - _sweep * most)
			return
	var want := SimMath.wrap_angle(atan2(ctx.car.x - x, ctx.car.z - z) - heading)
	if absf(want) > 0.02:
		_sweep = signf(want)
	heading = SimMath.wrap_angle(heading + clampf(want, -most, most))


# --- its attacks ---

func _breathe(dt: float, ctx: BiomeContext) -> void:
	match _breathing:
		0:
			_breath_wait -= dt
			if _breath_wait <= 0.0:
				_breathing = 1
				_breath = BREATH_TELL
				ctx.audio.play(HellSounds.HISS, 0.8, 0.7)
		1:
			_breath -= dt
			if _breath <= 0.0:
				_breathing = 2
				_breath = BREATH[phase]
				_reversed = false
				ctx.audio.play(HellSounds.ROAR, 0.9, 0.7)
		2:
			_breath -= dt
			_burn_ahead(dt, ctx, BREATH_LENGTH)
			if _breath <= 0.0:
				_breathing = 0
				_breath_wait = BREATH_EVERY - BREATH[phase]


# The cone in front of the door.
func _burn_ahead(dt: float, ctx: BiomeContext, length: float) -> void:
	var mouth := at_local(0.0, 11.0)
	var car := ctx.car
	var to := Vector2(car.x - mouth.x, car.z - mouth.y)
	var far := to.length()
	var wide := BREATH_HALF + atan2(1.4 + 2.2 * (1.0 - SimMath.saturate(far / 12.0)), maxf(2.0, far))
	if far < length and absf(SimMath.wrap_angle(atan2(to.x, to.y) - heading)) < wide:
		ctx.burn_car(BREATH_DAMAGE * dt, "breath", true)
	pall.light_in_cone(mouth.x, mouth.y, heading, BREATH_HALF, length)
	for e in ctx.enemies.active:
		var dx := e.x - mouth.x
		var dz := e.z - mouth.y
		var out := sqrt(dx * dx + dz * dz)
		if e != core and out < length and absf(SimMath.wrap_angle(atan2(dx, dz) - heading)) < BREATH_HALF + atan2(e.spec.radius, maxf(1.0, out)):
			ctx.hurt_enemy(e, e.max_hp * (0.5 if e.tier == 0 else 0.01) * dt)
			ctx.enemies.ignite_enemy(e, 1.0)
	if SimMath.in_view(x, z, 60.0):
		for _n in 3:
			var a := heading + SimMath.rand_signed(BREATH_HALF * 0.8)
			var push := randf_range(48.0, 74.0)
			ctx.smoke.emit(
				SmokeSystem.PUFF_FIRE, mouth.x + SimMath.rand_signed(1.6), ctx.ground(x, z) + randf_range(1.5, 4.0), mouth.y + SimMath.rand_signed(1.6),
				sin(a) * push, randf_range(-3.0, 1.0), cos(a) * push, 1.6, 4.2, randf_range(0.6, 0.85), 0.95, 2.6,
			)


func _stomp(ctx: BiomeContext) -> void:
	var car := ctx.car
	var land := func(lx: float, lz: float) -> void: _slug_lands(lx, lz, ctx)
	ctx.audio.train_artillery(0.8)
	match phase:
		1:
			var warn := 1.9
			var mid := Vector2(car.x + car.vx * warn * 0.8, car.z + car.vz * warn * 0.8)
			var way := atan2(car.vx, car.vz) if car.speed > 3.0 else car.heading
			for n in 3:
				var off := 12.0 * float(n - 1)
				_aim(mid.x + sin(way) * off, mid.y + cos(way) * off, warn + 0.12 * float(n), land)
		2:
			var way := atan2(car.x + car.vx - x, car.z + car.vz - z)
			var away := maxf(52.0, ctx.distance_to_car(x, z) + 14.0)
			for n in 5:
				var out := lerpf(16.0, away, float(n) / 4.0)
				_aim(x + sin(way) * out, z + cos(way) * out, 1.6 + 0.25 * float(n), land)
		3:
			for n in 7:
				var a := TAU * (float(n) + randf()) / 7.0
				var out := sqrt(randf()) * 25.0
				_aim(car.x + car.vx * 0.9 + sin(a) * out, car.z + car.vz * 0.9 + cos(a) * out, 1.4 + 0.08 * float(n), land)


func _aim(tx: float, tz: float, warn: float, land: Callable) -> void:
	# Never outside the wall.
	var pit := HellTerminus.centre()
	var off := Vector2(tx - pit.x, tz - pit.y).limit_length(86.0)
	bolts.drop(pit.x + off.x, pit.y + off.y, STOMP_RADIUS, warn, land)


func _slug_lands(lx: float, lz: float, ctx: BiomeContext) -> void:
	ctx.blast(lx, lz, STOMP_RADIUS, 0.0)
	fires.add(lx, lz, STOMP_RADIUS * 0.6, 3.0, SLAG_DAMAGE, "slag", true)
	for e in ctx.enemies.active:
		if e != core and e.tier == 0 and (e.x - lx) * (e.x - lx) + (e.z - lz) * (e.z - lz) < STOMP_RADIUS * STOMP_RADIUS:
			ctx.hurt_enemy(e, e.max_hp * 0.6)
	var away := ctx.distance_to_car(lx, lz)
	if away < STOMP_RADIUS + 0.8 and fighting():
		if ctx.hurt_car(STOMP_DAMAGE, "stomp", lx, lz, true, true):
			ctx.shove_car(ctx.car.x - lx, ctx.car.z - lz, 7.0)


func _roll_moulds(ctx: BiomeContext) -> void:
	_moulds_sent += 1
	var alive := 0
	for e in ctx.enemies.active:
		if e != core and e.tier == 0:
			alive += 1
	var load := []
	match phase:
		1: load = [Clinkers.PIT_MOULD, Clinkers.PIT_MOULD]
		2: load = [Clinkers.PIT_MOULD_BUGGY, Stoker.ID if _moulds_sent % 3 == 0 else Clinkers.PIT_MOULD_BUGGY]
		3: load = [Clinkers.PIT_MOULD_PAIR, Clinkers.PIT_MOULD_BACKFIRE, Clinkers.PIT_MOULD_PAIR]
	for kind: String in load:
		alive += 3
		if alive > MOST_ALIVE:
			return
		var mouth := stall_away_from(ctx.car.x, ctx.car.z, 90.0)
		terminus.open_stall(int(mouth.w), 2.6)
		var e := ctx.spawn(kind, mouth.x, mouth.y, mouth.z, {"always": true})
		if e != null:
			var push := randf_range(26.0, 40.0) * (6.5 if kind != Stoker.ID else 0.5)
			e.vx = sin(mouth.z) * push
			e.vz = cos(mouth.z) * push
		ctx.audio.carrier_drop(ctx.loudness(mouth.x, mouth.y))


# A casting mould was smashed before it hatched: Biome.on_enemy_killed.
func mould_broken(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	_moulds_broken += 1
	if _moulds_broken % 4 == 0:
		ctx.combat.drop_pickup("repair", e.x, e.z, 1, DevTuning.repair_crate_value)


# On its own Beat it calls a part of the rings to fire on the next.
func _fire_flues() -> void:
	if not beat.struck or _rings.is_empty():
		return
	if flues.skips > 0:
		flues.skips -= 1
		return
	_ring_step += 1
	var lead := beat.left
	match phase:
		1:
			var ring: Array = _rings[1]
			for n in 3:
				flues.fire_in(ring[(_ring_step * 2 + n) % ring.size()], lead)
		2:
			for flue: Flues.Flue in _rings[0 if _ring_step % 2 == 0 else 2]:
				flues.fire_in(flue, lead)
		3:
			for flue: Flues.Flue in _rings[_ring_step % 3]:
				# Not under itself.
				if absf(to_local(flue.x, flue.z).x) > 7.0 or absf(to_local(flue.x, flue.z).y) > 14.0:
					flues.fire_in(flue, lead)


func _lay_spoke(ctx: BiomeContext) -> void:
	ctx.audio.play(HellSounds.CHUFF, 0.9, 0.6)
	_shake = 0.3
	var out := 16.0
	while out < 80.0:
		var at := at_local(0.0, -out)
		var segment := pall.lay(at.x, at.y, null, Pall.RADIUS + 0.5, 8.0)
		segment.tag = "spoke"
		segment.timer = Pall.SETTLE_SECONDS + (out - 16.0) / 64.0 * 0.7
		out += Pall.SPACING


# --- the crew ---

func _man(guns: int, wrenches: int, molotovs: int) -> void:
	_crew.clear()
	var roles: Array[int] = []
	for n in guns:
		roles.append(0)
	for n in wrenches:
		roles.append(1)
	for n in molotovs:
		roles.append(2)
	var places: Array[Vector2] = [Vector2(4.4, 6.0), Vector2(-4.4, 6.0), Vector2(4.4, -5.0), Vector2(-4.4, -5.0), Vector2(4.4, 0.6), Vector2(-4.4, 0.6)]
	for n in roles.size():
		var man := Fitter.new()
		man.at = places[n]
		man.role = roles[n]
		man.reload = randf_range(2.0, 4.0)
		_crew.append(man)


func _crew_work(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	for man in _crew:
		man.hop = maxf(0.0, man.hop - dt * 3.0)
		if man.away > 0.0:
			man.away -= dt
			if man.away <= 0.0:
				man.hp = CREW_HP
				man.reload = 1.5
			continue
		var at := at_local(man.at.x, man.at.y)
		var out := at_local(man.at.x + signf(man.at.x) * 3.0, man.at.y)
		var thick := ctx.smoke.sample_density(out.x, out.y)
		if thick > 0.3:
			man.hp -= thick * ctx.stats.smoke_damage * dt
			if man.hp <= 0.0:
				_throw_off(man, ctx)
				continue
		man.reload -= dt
		if man.reload > 0.0 or thick > 0.6:
			continue
		var dx := car.x - at.x
		var dz := car.z - at.y
		var far := sqrt(dx * dx + dz * dz)
		var blind := ctx.smoke.obscuration_along_ray(at.x, at.y, car.x, car.z) > 0.25
		var flight := far / 60.0
		var aim := atan2(dx + car.vx * flight, dz + car.vz * flight)
		var loud := ctx.loudness(at.x, at.y)
		match man.role:
			0:
				if far > 52.0:
					continue
				bolts.shoot(at.x, at.y, aim + SimMath.rand_signed(0.24 if blind else 0.05), 60.0, 1.1, 5.0, "fitter", true)
				ctx.audio.train_shot(loud * 0.7)
				man.burst += 1
				man.reload = 0.11
				if man.burst >= 4:
					man.burst = 0
					man.reload = randf_range(2.2, 3.4)
				man.hop = 0.3
			1:
				if far > 36.0:
					continue
				bolts.shoot(at.x, at.y, aim + SimMath.rand_signed(0.6 if blind else 0.08), 34.0, 1.3, 8.0, "fitter", true, Color(0.85, 0.8, 0.8))
				ctx.audio.train_throw(0.6, loud)
				man.reload = randf_range(2.6, 3.8)
				man.hop = 1.0
			2:
				if far > 42.0:
					continue
				var miss := 7.0 if blind else 2.0
				var warn := clampf(far / 22.0, 0.7, 1.6)
				bolts.drop(
					car.x + car.vx * warn * 0.7 + SimMath.rand_signed(miss), car.z + car.vz * warn * 0.7 + SimMath.rand_signed(miss), 3.2, warn,
					func(lx: float, lz: float) -> void: fires.add(lx, lz, 3.2, 3.6, 7.0, "molotov", true),
				)
				ctx.audio.train_throw(0.8, loud)
				man.reload = randf_range(4.0, 5.5)
				man.hop = 1.0


func _throw_off(man: Fitter, ctx: BiomeContext) -> void:
	man.away = CREW_BACK
	man.burst = 0
	var at := at_local(man.at.x, man.at.y)
	var side := signf(man.at.x)
	ctx.gibs.throw_rider(at.x, at.y, heading, cos(heading) * 9.0 * side, 6.0, -sin(heading) * 9.0 * side, ctx.ground(x, z) + 6.5)


# --- the runaway ---

func _shuttle(dt: float, ctx: BiomeContext) -> void:
	var pit := HellTerminus.centre()
	var way := 1.0 if sin(heading) > 0.0 else -1.0
	_track_timer -= dt
	var before := x
	match _track:
		HALT:
			# It swings to face the end the car is at; it can only do that standing.
			var want := PI * 0.5 if ctx.car.x > x else -PI * 0.5
			if absf(ctx.car.x - x) < 6.0:
				want = heading if absf(absf(heading) - PI * 0.5) < 0.05 else PI * 0.5 * way
			heading = SimMath.wrap_angle(heading + clampf(SimMath.wrap_angle(want - heading), -2.0 * dt, 2.0 * dt))
			if _track_timer <= 0.0 and absf(SimMath.wrap_angle(want - heading)) < 0.05:
				heading = want
				_track = WINDUP
				_track_timer = WINDUP_SECONDS
				way = 1.0 if want > 0.0 else -1.0
				_goal = clampf(ctx.car.x - pit.x + way * PAST_CAR, -TRACK_END, TRACK_END)
				if (_goal - (x - pit.x)) * way < 14.0:
					_goal = way * TRACK_END
				ctx.audio.train_horn()
		WINDUP:
			_shake = 0.1
			if _track_timer <= 0.0:
				if (_goal - (x - pit.x)) * way < 6.0:
					# Hard against the buffer already, with the car behind the cowcatcher.
					_halt(ctx)
				else:
					_track = CHARGE
					ctx.audio.train_rev(1.0, 1.0)
		CHARGE:
			speed = minf(CHARGE_SPEED, speed + CHARGE_ACCEL * dt)
			var left := (_goal - (x - pit.x)) * way
			_burn_ahead(dt, ctx, 26.0)
			if left <= speed * speed / (2.0 * 26.0):
				_track = BRAKE
				ctx.audio.train_brake(1.0, 1.0)
		BRAKE:
			speed = maxf(0.0, speed - 26.0 * dt)
			if speed <= 0.0:
				_halt(ctx)
	x += speed * way * dt
	z = pit.y
	_wake += absf(x - before)
	if _wake > 5.0:
		_wake = 0.0
		var rear := at_local(0.0, -HALF_LENGTH - 2.0)
		pall.lay(rear.x, rear.y, null, WAKE_RADIUS, WAKE_BLACK).tag = "wake"
		var front := at_local(0.0, HALF_LENGTH + 7.0)
		if _track == CHARGE:
			for side: float in [-1.0, 1.0]:
				fires.add(front.x, front.y + side * 2.6, 2.4, 2.5, 7.0, "breath", true)


func _halt(ctx: BiomeContext) -> void:
	_track = HALT
	_track_timer = HALT_SECONDS
	speed = 0.0
	ctx.shake(0.4)
	_stomp(ctx)


# --- choked ---

func _stall(ctx: BiomeContext) -> void:
	mode = STALLED
	stalls += 1
	_timer = STALL[phase] + (FROST_ADDS if _frost > 0.0 else 0.0)
	_breathing = 0
	_breath_wait = 4.0
	choke = 0.0
	_shake = 1.0
	_open_bands()
	_say("stall %d, phase %d" % [stalls, phase])
	ctx.audio.play(HellSounds.STALL, 1.0, 1.0)
	ctx.shake(0.5)
	if stalls <= 2 or phase == 3 and ctx.once("flywheel_banner"):
		ctx.banner("STALLED: ram what glows")
	if _ember > 0.0:
		ctx.audio.play(HellSounds.BACKFIRE, 0.8, 1.2)
		for band in bands.duplicate():
			if band.open:
				_hurt_band(band, EMBER_TAKES, ctx)
	if _shock > 0.0:
		flues.skips = maxi(flues.skips, 1)
		for man in _crew:
			if man.away <= 0.0:
				_throw_off(man, ctx)


func _open_bands() -> void:
	var others := 0
	for band in bands:
		if not band.last and band.integrity > 0.0:
			others += 1
	for band in bands:
		band.open = band.integrity > 0.0 and (not band.last or others == 0)


func _stalled(dt: float, ctx: BiomeContext) -> void:
	_timer -= dt
	if speed > 0.0:
		speed = maxf(0.0, speed - 22.0 * dt)
		x += speed * (1.0 if sin(heading) > 0.0 else -1.0) * dt
	for band in bands:
		band.wait = maxf(0.0, band.wait - dt)
		band.flash = maxf(0.0, band.flash - dt * 4.0)
	if SimMath.in_view(x, z, 20.0) and randf() < 0.5:
		var at := at_local(1.75 if randf() < 0.5 else -1.75, 5.4 - 3.7 * float(randi() % 4))
		ctx.smoke.emit(SmokeSystem.PUFF_SOOT, at.x, ctx.ground(x, z) + 12.5, at.y, SimMath.rand_signed(2.0), 3.0, SimMath.rand_signed(2.0), 1.4, 3.0, 1.6, 0.95, 0.3)
	if _timer <= 0.0:
		mode = RUNNING
		for band in bands:
			band.open = false
		if phase == 3:
			_track = HALT
			_track_timer = HALT_SECONDS * 0.6
		_dry = 0.0
		_mould_wait = maxf(_mould_wait, 3.0)
		_stomp_wait = maxf(_stomp_wait, 2.5)
		ctx.audio.train_rev(1.0, 1.0)
		ctx.shake(0.35)


func _hurt_band(band: Band, takes: float, ctx: BiomeContext) -> void:
	if not band.open or band.integrity <= 0.0:
		return
	band.integrity = maxf(0.0, band.integrity - takes)
	band.flash = 1.0
	if band.integrity > 0.0:
		return
	band.open = false
	_say("%s breaks" % band.title)
	var at := at_local(band.at.x * 1.1, band.at.z * 1.05)
	ctx.audio.play(HellSounds.BAND, 1.0, 1.0)
	ctx.audio.explosion(0.8, 1.0)
	ctx.shake(0.8)
	ctx.ring(at.x, at.y, 9.0)
	ctx.gibs.sparks(at.x, ctx.ground(x, z) + band.at.y, at.y, 26, 24.0, 0.0, 0.0)
	for n in 6:
		ctx.smoke.emit(SmokeSystem.PUFF_FIRE, at.x + SimMath.rand_signed(1.5), ctx.ground(x, z) + band.at.y, at.y + SimMath.rand_signed(1.5), SimMath.rand_signed(6.0), randf_range(1.0, 6.0), SimMath.rand_signed(6.0), 1.2, 2.6, 0.7, 0.95, 2.6)
	var left := 0
	for other in bands:
		if other.integrity > 0.0:
			left += 1
	if left == 0:
		if phase == 3:
			_die(ctx)
		else:
			mode = VENTING
			_timer = VENT_SECONDS
			ctx.audio.play(HellSounds.WHISTLE, 1.0, 1.0)
	elif left == 1 and phase == 3:
		ctx.banner("THE FLYWHEEL: ram it from behind")
		_open_bands()


# --- between phases ---

func _vent(dt: float, ctx: BiomeContext) -> void:
	_timer -= dt
	_shake = 0.3
	if _timer > 0.0:
		return
	phase += 1
	bands = _bands_of(phase)
	choke = 0.0
	mode = RUNNING
	_say("vents; phase %d" % phase)
	ctx.audio.play(HellSounds.BACKFIRE, 1.0, 0.8)
	ctx.shake(1.0)
	ctx.ring(x, z, 40.0)
	ctx.ring(x, z, VENT_REACH)
	ctx.smoke.shockwave(x, z, VENT_REACH, 46.0)
	pall.clear_at(x, z, 90.0)
	var away := ctx.distance_to_car(x, z)
	if away < VENT_REACH:
		ctx.shove_car(ctx.car.x - x, ctx.car.z - z, VENT_KICK, 1.2)
	for e in ctx.enemies.active:
		if e != core and e.tier == 0:
			ctx.hurt_enemy(e, e.max_hp * 3.0)
	beat.held_period = BEAT[phase]
	beat.left = minf(beat.left, BEAT[phase])
	_man(2, 2, 2)
	_breathing = 0
	_breath_wait = 5.0
	_stomp_wait = 4.0
	_mould_wait = 6.0
	_spoke_wait = 3.0
	ctx.banner(PHASE_NAMES[phase])
	if phase == 3:
		_track = HALT
		_track_timer = HALT_SECONDS
		ctx.audio.train_horn()


# --- the body in the way ---

# Holds the car and the raiders out of the block, and finds the rams.
func _keep_clear(_dt: float, ctx: BiomeContext) -> void:
	# While waiting at the Terminus the block is usually kilometres away.
	# Check the actual raider positions, since some can be far from the car.
	var car := ctx.car
	var car_near := absf(car.x - x) <= 17.0 and absf(car.z - z) <= 17.0
	if not car_near and _can_check_box and not _fast.call(&"any_enemy_in_box", ctx.enemies.active, x, z, 16.0):
		return
	for e in ctx.enemies.active:
		if e == core or absf(e.x - x) > 16.0 or absf(e.z - z) > 16.0:
			continue
		var out := _push_out(e.x, e.z, e.spec.radius * 0.8)
		if out != Vector2.INF:
			e.x = out.x
			e.z = out.y
	if not car_near:
		return
	var local := to_local(car.x, car.z)
	var side := absf(local.x) - (HALF_WIDTH + CAR_PAD)
	var end := absf(local.y) - (HALF_LENGTH + CAR_PAD)
	if side >= 0.0 or end >= 0.0:
		return
	var normal := Vector2(signf(local.x), 0.0) if side > end else Vector2(0.0, signf(local.y))
	var to := Vector2(local.x - normal.x * side, local.y - normal.y * end)
	var touch := Vector2(clampf(local.x, -HALF_WIDTH, HALF_WIDTH), clampf(local.y, -HALF_LENGTH, HALF_LENGTH))
	var fx := sin(heading)
	var fz := cos(heading)
	var nx := normal.x * fz + normal.y * fx
	var nz := -normal.x * fx + normal.y * fz
	var at := at_local(to.x, to.y)
	var own := speed * (1.0 if sin(heading) > 0.0 else -1.0)
	var closing := -((car.vx - own) * nx + car.vz * nz)
	car.x = at.x
	car.z = at.y
	if closing <= 0.0:
		return
	# In front of it while it runs down the track.
	if phase == 3 and mode == RUNNING and speed > 6.0 and normal.y > 0.5:
		car.vx += (closing * 1.1) * nx
		car.vz += (closing * 1.1) * nz
		if _struck_car <= 0.0:
			_struck_car = 1.0
			ctx.hurt_car(CHARGE_DAMAGE, "charge", car.x, car.z, true, true)
			# Out to the side it is nearer, and ahead: never pinned under it.
			var aside := signf(local.x) if absf(local.x) > 0.2 else 1.0
			ctx.shove_car(fx * 0.5 + fz * aside, fz * 0.5 - fx * aside, 24.0, 3.0 * aside)
		return
	var hit: Band = null
	for band in bands:
		if band.open and Vector2(touch.x - band.at.x, touch.y - band.at.z).length() < BAND_REACH:
			hit = band
	var going := maxf(closing, car.speed * 0.8 if closing > 5.0 else 0.0)
	var bounce := 0.45 if hit != null else 0.25
	car.vx += closing * (1.0 + bounce) * nx
	car.vz += closing * (1.0 + bounce) * nz
	if hit != null:
		if hit.wait <= 0.0 and going >= RAM_LEAST:
			hit.wait = RAM_GAP
			_ram(hit, going, touch, ctx)
		return
	if closing > 5.0:
		ctx.audio.thud(closing / 25.0)
		ctx.shake(SimMath.saturate(closing / 30.0) * 0.6)
	if closing > WALL_SPEED and _hull_wait <= 0.0:
		_hull_wait = 0.6
		ctx.hurt_car(minf(WALL_MOST, 3.0 + (closing - WALL_SPEED) * WALL_DAMAGE), "prime_hull", at_local(touch.x, touch.y).x, at_local(touch.x, touch.y).y, true)


func _ram(band: Band, going: float, touch: Vector2, ctx: BiomeContext) -> void:
	rams += 1
	var car := ctx.car
	var takes := lerpf(RAM_TAKES_LEAST, RAM_TAKES, SimMath.saturate((going - RAM_LEAST) / (RAM_FULL - RAM_LEAST)))
	if car.has_dash_momentum():
		takes = maxf(takes, DASH_TAKES)
	if ctx.stats.ram_immune:
		takes *= 1.0 + JUGGERNAUT_ADDS
	elif ctx.stats.ram_plow_mass > 1.0:
		takes *= 1.0 + PLOW_ADDS * SimMath.saturate((ctx.stats.ram_plow_mass - 1.0) / 6.0)
	_say("ram at %.0f m/s takes %.0f off %s" % [going, takes, band.title])
	var at := at_local(touch.x, touch.y)
	ctx.audio.ram_smash(SimMath.saturate(going / 26.0), 1.0)
	ctx.audio.train_weak_hit(SimMath.saturate(going / 26.0), 1.0 - band.integrity / 100.0, 1.0)
	ctx.shake(0.45)
	ctx.gibs.sparks(at.x, ctx.ground(x, z) + 1.4, at.y, 18, 20.0, 0.0, 0.0)
	ctx.main._haptic(160)
	_hurt_band(band, takes, ctx)


# A point inside the block, moved to just outside it; Vector2.INF if it was not.
func _push_out(px: float, pz: float, pad: float) -> Vector2:
	var local := to_local(px, pz)
	var side := absf(local.x) - (HALF_WIDTH + pad)
	var end := absf(local.y) - (HALF_LENGTH + pad)
	if side >= 0.0 or end >= 0.0:
		return Vector2.INF
	if side > end:
		local.x -= signf(local.x) * side
	else:
		local.y -= signf(local.y) * end
	return at_local(local.x, local.y)


# --- the core ---

func _hold_core(ctx: BiomeContext) -> void:
	if core == null or core.life != EnemySystem.LIFE_ACTIVE:
		return
	var open: Band = null
	if mode == STALLED:
		var best := INF
		for band in bands:
			if band.open:
				var at := at_local(band.at.x, band.at.z)
				var far := ctx.distance_to_car(at.x, at.y)
				if far < best:
					best = far
					open = band
	core.toxic_timer = 0.0
	core.burn_timer = 0.0
	if open == null:
		var out := _out_of_reach()
		core.x = out.x
		core.z = out.y
		if mode < LIFTING:
			if not core.shield:
				core.hp = _core_left
			ctx.shield(core, true)
		return
	if core.shield:
		ctx.shield(core, false)
	elif core.hp < _core_left:
		var lost := (_core_left - core.hp) / _band_hp * 100.0
		core.hp = _core_left
		_hurt_band(open, lost, ctx)
	core.hp = _core_left
	# A little inside, where the car cannot touch it but a bullet can.
	var seat := at_local(open.at.x * 0.8, open.at.z * 0.93)
	core.x = seat.x
	core.z = seat.y


# --- the end ---

func _die(ctx: BiomeContext) -> void:
	mode = DYING
	_timer = 0.0
	_say("dies")
	_hp_held = ctx.main._hp
	Engine.time_scale = DEATH_SLOW
	beat.stop()
	bolts.clear()
	flues.drop_rings()
	_wheel_gone = 0.001
	var rear := at_local(0.0, -12.6)
	_wheel_x = rear.x
	_wheel_z = rear.y
	var pit := HellTerminus.centre()
	_wheel_way = atan2(pit.x - rear.x, pit.y - rear.y) + SimMath.rand_signed(1.2)
	for man in _crew:
		if man.away <= 0.0:
			_throw_off(man, ctx)
	ctx.shake(1.0)
	ctx.audio.play(HellSounds.STALL, 1.0, 0.7)
	ctx.banner("THE PRIME MOVER STOPS")


func _end(dt: float, ctx: BiomeContext) -> void:
	var before := _timer
	_timer += dt
	ctx.main._invulnerable = maxf(ctx.main._invulnerable, 0.5)
	ctx.main._hp = maxf(ctx.main._hp, _hp_held)
	if _timer > DEATH_SLOW_SECONDS * DEATH_SLOW and Engine.time_scale < 1.0:
		Engine.time_scale = 1.0
	# The flywheel rolls away and falls over.
	if _wheel_gone > 0.0:
		_wheel_gone += dt
		var pace := maxf(0.0, 22.0 - 4.0 * _wheel_gone)
		_wheel_x += sin(_wheel_way) * pace * dt
		_wheel_z += cos(_wheel_way) * pace * dt
	_fly(dt, ctx)
	if mode == DYING:
		_crumble(dt, ctx)
		var step := APART_SECONDS / 9.0
		if _timer < APART_SECONDS and int(_timer / step) != int(before / step):
			var at := at_local(SimMath.rand_signed(4.0), 10.0 - 20.0 * _timer / APART_SECONDS)
			ctx.blast(at.x, at.y, randf_range(6.0, 9.0), 0.0)
			_fling(at.x, at.y, 3, ctx)
			_shake = 1.0
		if before < APART_SECONDS and _timer >= APART_SECONDS:
			ctx.blast(x, z, 13.0, 0.0)
			ctx.ring(x, z, 40.0)
			ctx.shake(1.0)
			_fling(x, z, 12, ctx)
		if _timer >= DAYLIGHT_AT:
			mode = DAYLIGHT
			_timer = 0.0
			_say("daylight")
			ctx.banner("DAYLIGHT: park in it")
			ctx.audio.level_up()
		return
	var pit := HellTerminus.centre()
	var car := ctx.car
	if mode == DAYLIGHT:
		var inside := ctx.distance_to_car(pit.x, pit.y) < SHAFT_RADIUS
		_parked = _parked + dt if inside and car.speed < PARK_SPEED else 0.0
		if _parked > 0.5 or _timer > PARK_WAIT:
			mode = LIFTING
			_timer = 0.0
			_say("the lift rises")
			ctx.audio.play(HellSounds.WHISTLE, 0.7, 0.8)
		return
	var up := SimMath.saturate(_timer / LIFT_SECONDS)
	_white.visible = true
	_white.color.a = smoothstep(0.15, 1.0, up)
	if ctx.distance_to_car(pit.x, pit.y) < SHAFT_RADIUS + 3.0:
		ctx.slow_car(3.0, 0.0)
	if up >= 1.0 and core != null and core.life == EnemySystem.LIFE_ACTIVE:
		_white.visible = false
		ctx.shield(core, false)
		core.hp = 0.0


# Nothing here ran on its own: every clinker and Forerunner in the pit coasts
# to a stop and falls in on itself.
func _crumble(dt: float, ctx: BiomeContext) -> void:
	var stop := exp(-1.6 * dt)
	for e in ctx.enemies.active:
		if e == core:
			continue
		e.vx *= stop
		e.vz *= stop
		e.no_scrap = true
		if _timer > 1.4 and randf() < dt * 1.2 or _timer > 4.6:
			ctx.gibs.burst((e.spec as EnemySystem.EnemySpec).kind, e.x, e.z, e.heading, e.vx, e.vz, 0.0, 0.0, 0.3, false)
			ctx.dust(e.x, e.z, e.spec.radius, 7, 2.0)
			ctx.dismiss(e)


func _fling(fx: float, fz: float, count: int, ctx: BiomeContext) -> void:
	var pit := HellTerminus.centre()
	for _n in count:
		if _wreckage.size() >= 36:
			return
		var bit := Wreckage.new()
		bit.kind = randi() % 3
		bit.x = fx + SimMath.rand_signed(3.0)
		bit.z = fz + SimMath.rand_signed(3.0)
		bit.y = ctx.ground(fx, fz) + randf_range(2.0, 9.0)
		# Out past the turntable, so that the light falls on bare plate.
		var a := randf() * TAU
		var to := Vector2(pit.x + sin(a) * randf_range(24.0, 62.0), pit.y + cos(a) * randf_range(24.0, 62.0))
		bit.vy = randf_range(12.0, 22.0)
		var air := 2.0 * bit.vy / 26.0
		bit.vx = (to.x - bit.x) / air
		bit.vz = (to.y - bit.z) / air
		bit.spin = SimMath.rand_signed(6.0)
		bit.yaw = a
		_wreckage.append(bit)


func _fly(dt: float, ctx: BiomeContext) -> void:
	for bit in _wreckage:
		if bit.down:
			continue
		bit.vy -= 26.0 * dt
		bit.x += bit.vx * dt
		bit.y += bit.vy * dt
		bit.z += bit.vz * dt
		bit.pitch += bit.spin * dt
		bit.roll += bit.spin * 0.7 * dt
		var floor_y := ctx.ground(bit.x, bit.z) + 0.4
		if bit.y < floor_y:
			bit.y = floor_y
			bit.down = true
			bit.pitch = SimMath.rand_signed(0.25)
			bit.roll = SimMath.rand_signed(0.25)
			ctx.dust(bit.x, bit.z, 1.5, 4, 2.0)
			ctx.audio.thud(0.5 * ctx.loudness(bit.x, bit.z))


# --- drawing ---

func draw(time_s: float, ctx: BiomeContext) -> void:
	if ctx.biome.id != "hell" or mode == WON:
		return
	var pit := HellTerminus.centre()
	if ctx.distance_to_car(pit.x, pit.y) > 230.0:
		return
	var y := ctx.ground(x, z)
	if mode < DYING or mode == DYING and _timer < APART_SECONDS:
		_draw_block(time_s, y, ctx)
	if _wheel_gone > 0.0:
		var fall := SimMath.saturate((_wheel_gone - 4.2) / 0.7)
		var gy := ctx.ground(_wheel_x, _wheel_z)
		# Rolling on its rim, then flat.
		_wheels.push_transform(SimMath.sim_transform(_wheel_x, gy + lerpf(2.9, 0.5, fall * fall), _wheel_z, _wheel_way + PI * 0.5, lerpf(0.0, PI * 0.5, fall * fall), _wheel_gone * 7.0 * (1.0 - fall)))
	for bit in _wreckage:
		_scraps[bit.kind].push(bit.x, bit.y, bit.z, bit.yaw, bit.pitch, bit.roll)
	if mode == DAYLIGHT or mode == LIFTING:
		_draw_daylight(time_s, ctx)
	elif mode < DYING:
		_draw_gauge(time_s, ctx)


func _push(batch: SimMath.InstanceBatch, at: Vector3, faces: float, y: float, lift: float = 0.0, size: float = 1.0) -> void:
	var spot := at_local(at.x, at.z)
	batch.push(spot.x, y + at.y + lift, spot.y, heading + faces, 0.0, 0.0, size, size, size)


func _draw_block(time_s: float, y: float, ctx: BiomeContext) -> void:
	var rattle := 0.03 * sin(time_s * 31.0) * (1.0 if mode == RUNNING else 0.0) + 0.14 * _shake * sin(time_s * 47.0)
	var rock := 0.012 * sin(time_s * 27.0) * (1.0 if mode == RUNNING else 0.0) + 0.02 * _shake * sin(time_s * 39.0)
	_blocks.push(x, y + rattle, z, heading, rock, rock * 0.6)
	if _wheel_gone <= 0.0:
		var hub := at_local(0.0, -12.3)
		_wheels.push(hub.x, y + 4.4, hub.y, heading, 0.0, _wheel_turn)
	_push(_grilles, Vector3(0.0, 5.0, 11.5), 0.0, y)
	# The fire behind the door.
	var fire := 0.55 + 0.1 * sin(time_s * 11.0)
	if mode == STALLED or mode >= DYING:
		fire = 0.08
	elif _breathing == 1:
		fire = lerpf(0.6, 1.6, 1.0 - _breath / BREATH_TELL)
	elif _breathing == 2 or phase == 3 and _track == CHARGE:
		fire = 1.5
	elif phase == 3 and _track == WINDUP:
		fire = 1.2
	var door := Color(0.25, 0.02, 0.01).lerp(HOT, SimMath.saturate(fire)).lerp(WHITE_HOT, SimMath.saturate(fire - 0.7))
	for band in bands:
		if band.at.z > 11.0:
			if band.open:
				door = _band_color(band, time_s)
			elif band.integrity <= 0.0:
				door = Color(0.05, 0.02, 0.02)
	var mouth := at_local(0.0, 11.4)
	_doors.push(mouth.x, y + 5.0, mouth.y, heading)
	_doors.tint(door)
	lights.glow(mouth.x, y + 5.0, mouth.y, Color(door.r, door.g * 0.8, door.b * 0.6) * (0.5 * fire + 0.15), 10.0 + 6.0 * fire)
	var ahead := at_local(0.0, 18.0)
	lights.pool(ahead.x, ahead.y, 11.0, Color(1.0, 0.3, 0.07) * (0.45 * fire))
	for side: float in [-1.0, 1.0]:
		var by := at_local(8.0 * side, 0.0)
		lights.pool(by.x, by.y, 13.0, Color(0.9, 0.2, 0.05) * (0.22 if mode != STALLED else 0.1))
	for n in 8:
		var top := at_local(1.75 if n % 2 == 0 else -1.75, 5.4 - 3.7 * float(n / 2))
		var puff := 0.35 + 0.3 * absf(sin(time_s * 5.0 + float(n) * 1.3))
		if mode == RUNNING:
			lights.glow(top.x, y + 12.8, top.y, HOT * puff, 3.0)
	_draw_bands(time_s, y, ctx)
	_draw_bells(time_s, y, ctx)
	for man in _crew:
		if man.away <= 0.0:
			var at := at_local(man.at.x, man.at.y)
			var toward := atan2(ctx.car.x - at.x, ctx.car.z - at.y)
			var bent := 0.9 + 0.2 * sin(time_s * 9.0 + man.at.y) if mode == STALLED else -0.3 * man.hop
			_men.push(at.x, y + 6.45 + 0.5 * man.hop * (1.0 - man.hop), at.y, toward, -bent if mode == STALLED else bent)
	_draw_breath(time_s, y, ctx)


func _band_color(band: Band, time_s: float) -> Color:
	var left := band.integrity / 100.0
	var pulse := 0.5 + 0.5 * sin(time_s * 12.0)
	var color := HOT.lerp(WHITE_HOT, 0.25 + 0.6 * pulse) if left > 0.4 else HOT.lerp(Color(1.0, 0.1, 0.04), pulse)
	return color.lerp(Color.WHITE, band.flash)


func _draw_bands(time_s: float, y: float, ctx: BiomeContext) -> void:
	for band in bands:
		if band.integrity <= 0.0:
			_push(_holes, band.at, band.faces, y)
			if randf() < 0.25 and SimMath.in_view(x, z, 14.0):
				var hole := at_local(band.at.x * 1.1, band.at.z * 1.05)
				ctx.smoke.emit(SmokeSystem.PUFF_SOOT, hole.x, y + band.at.y + 1.0, hole.y, SimMath.rand_signed(0.6), 3.0, SimMath.rand_signed(0.6), 0.8, 2.0, 1.1, 0.9, 0.9)
			continue
		if band.last:
			if not band.open:
				continue
		elif band.at.z <= 11.0:
			# The shutter slides up off it.
			_push(_shutters, band.at + Vector3(signf(band.at.x) * 0.25, 0.0, 0.0), band.faces, y, 3.2 if band.open else 0.0)
		if not band.open:
			continue
		var color := _band_color(band, time_s)
		var beat_size := 1.0 + 0.1 * sin(time_s * 12.0)
		if band.at.z <= 11.0:
			_push(_hubs, band.at + Vector3(0.0, 0.0, -1.0 if band.last else 0.0), band.faces, y, 0.0, beat_size)
			_hubs.tint(color)
		var out := 5.5
		var ox := sin(band.faces)
		var oz := cos(band.faces)
		var near := at_local(band.at.x + ox * 1.2, band.at.z + oz * 1.2)
		lights.glow(near.x, y + band.at.y, near.y, Color(color.r, color.g * 0.8, color.b * 0.5) * 0.9, 7.0 * beat_size)
		# Where to come from: a ring at its foot, which shows through the block,
		# and light running in along the way.
		var foot := at_local(band.at.x + ox * out, band.at.z + oz * out)
		ctx.mark(foot.x, foot.y, 3.4, fmod(time_s * 1.4, 1.0) * 0.6, Color(1.0, 0.75, 0.25))
		for n in 3:
			var far := out + 4.0 + 4.0 * float(n) - fmod(time_s * 9.0, 4.0)
			var step := at_local(band.at.x + ox * far, band.at.z + oz * far)
			lights.pool(step.x, step.y, 2.6, Color(1.0, 0.62, 0.2) * (0.8 - 0.2 * float(n)))


# Each mouth breathes in light while it is dry, and white streamers while it
# drinks; the ground in front of it says where the smoke has to lie.
func _draw_bells(time_s: float, y: float, ctx: BiomeContext) -> void:
	if mode != RUNNING:
		return
	for n in BELLS.size():
		var bell := BELLS[n]
		var side := signf(bell.x)
		var drink := _drink[n]
		var color := HOT.lerp(CHOKED, SimMath.saturate(drink * 2.0))
		for step in 3:
			var out := 1.5 + 3.8 * (float(step) + 1.0 - fmod(time_s * 0.9, 1.0))
			var at := at_local(bell.x + side * out, bell.y)
			lights.pool(at.x, at.y, 1.6 + 0.13 * out, color * ((0.34 + 0.6 * drink) * (1.0 - out / 14.0)))
		var mouth := at_local(bell.x + side * 1.3, bell.y)
		lights.glow(mouth.x, y + 2.7, mouth.y, color * (0.35 + 0.8 * drink), 3.4 + 2.0 * drink)
		if drink > 0.08 and randf() < 0.5 and SimMath.in_view(mouth.x, mouth.y, 8.0):
			var from := at_local(bell.x + side * randf_range(5.0, 11.0), bell.y + SimMath.rand_signed(2.0))
			var way := (mouth - from) * 1.9
			ctx.smoke.emit(SmokeSystem.PUFF_DUST, from.x, y + randf_range(0.6, 1.6), from.y, way.x, 1.2, way.y, 0.5, 0.9, 0.5, 0.7, 0.1)


func _draw_breath(time_s: float, y: float, _c: BiomeContext) -> void:
	var length := 0.0
	var strength := 0.0
	if _breathing == 1:
		length = BREATH_LENGTH
		strength = 0.16 + 0.22 * (1.0 - _breath / BREATH_TELL) + 0.06 * sin(time_s * 40.0)
	elif _breathing == 2:
		length = BREATH_LENGTH
		strength = 1.0 + 0.15 * sin(time_s * 33.0)
	elif phase == 3 and mode == RUNNING and _track == CHARGE:
		length = 26.0
		strength = 0.9
	if length <= 0.0:
		return
	var mouth := at_local(0.0, 10.5)
	var half := length * tan(BREATH_HALF) + 1.5
	for n in 2 if _breathing != 1 else 1:
		_cones.push(mouth.x, y + 0.5 + 1.4 * float(n), mouth.y, heading, 0.0, 0.0, half * (1.0 - 0.3 * float(n)), 1.0, length)
		_cones.tint(Color(strength, strength, strength))


# The Choke gauge in the world: lamps round the turntable's rim, or, once it
# has left it, down both sides of the track.
func _draw_gauge(time_s: float, ctx: BiomeContext) -> void:
	var pit := HellTerminus.centre()
	var share := 0.0
	var color := CHOKED
	if mode == RUNNING:
		share = choke / GAUGE[phase]
	elif mode == STALLED:
		share = _stall_left()
		color = Color(1.0, 0.7, 0.25)
	elif mode == VENTING:
		var t := 1.0 - _timer / VENT_SECONDS
		ctx.mark(x, z, VENT_REACH * t, 0.0, Color(1.0, 0.9, 0.7))
	var lamps := 40
	for n in lamps:
		var lit := float(n) < share * float(lamps)
		var at := Vector2.ZERO
		if phase < 3:
			var a := TAU * float(n) / float(lamps)
			at = Vector2(pit.x + sin(a) * 16.4, pit.y + cos(a) * 16.4)
		else:
			var side := 1.0 if n % 2 == 0 else -1.0
			at = Vector2(pit.x - 76.0 + 152.0 * float(n / 2) / 19.0, pit.y + 3.6 * side)
		var glow := color * (1.1 + 0.25 * sin(time_s * 8.0 + float(n))) if lit else Color(0.4, 0.1, 0.05) * 0.5
		lights.glow(at.x, ctx.ground(at.x, at.y) + 0.35, at.y, glow, 2.1 if lit else 1.1)
	if phase == 3 and mode == RUNNING and _track == WINDUP:
		# The rails ahead glow, and the lane it is about to take.
		var way := 1.0 if sin(heading) > 0.0 else -1.0
		var nose := at_local(0.0, HALF_LENGTH)
		ctx.mark_lane(nose.x, nose.y, PI * 0.5 * way, maxf(4.0, absf(_goal - (x - pit.x))) + 2.0, LANE_HALF * 2.0, _track_timer / WINDUP_SECONDS, Color(1.0, 0.45, 0.12))


func _draw_daylight(time_s: float, ctx: BiomeContext) -> void:
	var pit := HellTerminus.centre()
	var y := ctx.ground(pit.x, pit.y)
	var open := SimMath.saturate(_timer / 1.6) if mode == DAYLIGHT else 1.0
	var lift := SimMath.saturate(_timer / LIFT_SECONDS) if mode == LIFTING else 0.0
	var day := Color(1.0, 0.95, 0.82) * (open * (1.0 + 1.5 * lift))
	var wide := SHAFT_RADIUS * 2.0 * lerpf(0.3, 1.0, open)
	_shafts.push(pit.x, y, pit.y, 0.0, 0.0, 0.0, wide, 46.0, wide)
	_shafts.tint(day)
	_shafts.push(pit.x, y, pit.y, 0.0, 0.0, 0.0, wide * 0.82, 46.0, wide * 0.82)
	_shafts.tint(day * 0.8)
	lights.pool(pit.x, pit.y, wide * 0.5, day * 0.9)
	lights.pool(pit.x, pit.y, wide * 0.72, day * 0.55)
	# Ash drifting through it.
	for n in 26:
		var a := SimMath.hash2(n, 5) * TAU + time_s * 0.12
		var out := sqrt(SimMath.hash2(n, 17)) * wide * 0.47
		var up := fposmod(SimMath.hash2(n, 29) * 20.0 - time_s * (0.7 - 9.0 * lift), 20.0)
		lights.glow(pit.x + sin(a) * out, y + up, pit.y + cos(a) * out, day * 0.5, 0.55)
