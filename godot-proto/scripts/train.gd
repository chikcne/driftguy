class_name TrainSystem
extends Node3D

# The War Train: petrol-burning bosses that run along the railway (Rails).
#
#   spawned when the player is near an unoccupied line --> HUNTING
#        (comes up from behind, running the way the player is heading)
#   HUNTING --overall health depleted or rammed by another train--> DYING
#        --cars blown in turn--> removed
#
# Trains despawn once the player stays more than DESPAWN_SCREENS away from the
# nearest car for DESPAWN_SECONDS. Multiple trains can be active at once on
# different lines (even intersecting ones). If two trains ram into each other at
# a crossing, both are completely destroyed.
#
# It looks like a steam locomotive but burns petrol. Its crew ride on top:
# turret gunners, molotov throwers and wrench throwers. They aim by sight, so
# tyre smoke between a crew member and the car makes them shoot at where they
# last saw it, wide and slow.
#
# Smoke does not hurt the train itself, but it does hurt the crew: each has a
# little health, smoke on them drains it fast, and one that drops is thrown
# off. A replacement climbs up to the same post DevTuning.train_crew_replace_seconds later.
#
# While the car is too far off for any of the crew to reach it, the
# locomotive's gun shells it instead. Each shell is announced by a target on
# the ground: a ring the size of the blast, and a second ring closing in on it
# that meets it as the shell lands.
#
# Each car has one weak point, drawn as a glowing band around the hull, and the
# train has an overall health pool. Ramming a band damages it and costs the
# player nothing; hitting the hull anywhere else hurts the player like a wall
# would, while still chipping away at the train's overall health. Explosions
# and bullets damage the train anywhere they hit, and deal DevTuning.train_weak_damage_mult
# times as much overall damage when they hit a live weak point. Completely
# destroying DevTuning.train_weak_kill_share of the weak points (e.g. 3 of 4) is enough to
# destroy the entire train, or less when other parts of the train are damaged
# too. A car whose band is destroyed loses its crew.

const ST_HUNTING := 1
const ST_DYING := 2
const NO_HIT := {}
const NO_EXCLUSIONS := []

const ROLE_GUN := 0
const ROLE_MOLOTOV := 1
const ROLE_WRENCH := 2

# A crew post (Crew.state).
#
#   FIGHTING --smoke drains its health--> DOWN (thrown off; the post stands empty)
#   DOWN --DevTuning.train_crew_replace_seconds--> CLIMBING (a replacement hauls itself up)
#   CLIMBING --CREW_CLIMB_SECONDS--> FIGHTING
#   CLIMBING --smoke drains its health--> DOWN
#
# Crew.timer counts down through DOWN and CLIMBING. A car losing its weak
# point leaves its crew in whatever state they were in; nothing looks at the
# crew of a wrecked car again except to throw clear the ones not DOWN.
const CREW_FIGHTING := 0
const CREW_DOWN := 1
const CREW_CLIMBING := 2

# An artillery shell (Shell.state), by the seconds left before it lands.
#
#   AIMED --ARTILLERY_WHISTLE_SECONDS left--> WHISTLING --ARTILLERY_FALL_SECONDS left--> FALLING
#   FALLING --lands--> removed
#
# The ground target is shown throughout; the shell itself is drawn only
# while FALLING.
const SHELL_AIMED := 0
const SHELL_WHISTLING := 1
const SHELL_FALLING := 2

# What collide_car() found (Hit.kind).
const HIT_NONE := 0
const HIT_HULL := 1 # the player is hurt as by a wall
const HIT_WEAK := 2 # struck a live weak point: the player takes no damage

# Damage source kinds reported through on_damaged and used to drive per-weapon
# visual/audio/haptic signatures on the damaged train models.
const DMG_RAM := 0
const DMG_SAW := 1
const DMG_BULLET := 2
const DMG_BLAST := 3
const DMG_SHOCK := 4
const DMG_FIRE := 5

# Scheduling
# How long the first train and the next take is the biome's: Biome.train_first_seconds, train_every.
const HOARD_REACH := -20.0 # the car is at a depot's hoard this far inside its grounds
const EXTRA_TRAIN_MIN := 120.0 # wait after a train spawns before another can spawn concurrently
const EXTRA_TRAIN_MAX := 180.0
const TRACK_COUNTDOWN_MARGIN := 5.0 # a seen track's timer counts down while on screen or within this many metres of it
const TRIGGER_RANGE := 240.0 # locate reach for finding track position (and debug send_now)
const HEADING_MIN_SPEED := 3.0 # slower than this along the line, the car's facing decides
const SPAWN_DISTANCE := 300.0
const DESPAWN_SCREENS := 2.5 # despawn once nearest car stays beyond this many screens...
const DESPAWN_SECONDS := 12.0 # ...for this many consecutive seconds

# Driving
# The train runs the player down at DevTuning.train_chase_speed, brakes early as it draws
# level, then holds the player's pace, up to DevTuning.train_max_speed. It can run backward
# as well as forward, but carries heavy inertia: throttle and brakes spool up
# gradually and reversing pauses briefly at a halt, so baiting it to stop
# opens a window to ram its weak points.
const REVERSE_SPEED := 34.0
const BRAKE_PLAN_SHARE := 8.0 / 10.5 # of the brakes, planned on for the approach curve (below 1 to avoid overshoot)
const ACCEL_RATE := 2.8 # how quickly throttle/brake force spools up (1/s)
const HALT_PAUSE := 0.55 # brief standstill pause when shifting between forward and reverse
# The engine roars when it has this much speed to gain and howls on its
# engine brake when it has this much to shed, repeating while that lasts.
const REV_SOUND_GAP := 9.0
const BRAKE_SOUND_GAP := 7.0
const REV_SOUND_SECONDS := 1.5
const BRAKE_SOUND_SECONDS := 1.15
const ENGAGE_RANGE := 75.0
const PACE_GAIN := 0.28
const CAR_GAP := 1.3
const SOUND_RANGE := 280.0

# Hull
const HALF_WIDTH := 1.55
const WEAK_HALF := 1.9 # half-length of a weak band along the car
const WEAK_HIT_PAD := 0.45 # generous weak-band margin for weapons (saws, bullets, fire)
const WEAK_MIN_IMPACT := 3.5
const WEAK_RAM_BASE := 8.0
const WEAK_RAM_PER_SPEED := 2.4
const WEAK_HIT_COOLDOWN := 0.3
const TRAIN_SAW_COOLDOWN := 0.11 # rapid rhythmic saw-tooth grind against steel
const TRAIN_SAW_DAMAGE_SCALE := 0.48 # balanced against Combat.SAW_HIT_COOLDOWN (0.3s)
const TRAIN_FIRE_FX_INTERVAL := 0.12 # rhythmic sizzle/blink/haptic ticks under sustained fire
const BLINK_HZ := 14.0 # high-contrast strobe cadence while a weak point or hull takes damage
const HULL_BOUNCE := 0.35
const WEAK_BOUNCE := 0.6
const ENEMY_SHOVE := 9.0
const ENEMY_CRUSH := 6.0
const DEATH_STEP := 0.24

# Crew
const SIGHT_INTERVAL := 0.2
const SIGHT_RANGE := 62.0
const SIGHT_BLOCKED := 0.25 # smoke along the line of sight above this blinds
const CHOKE_DENSITY := 0.6 # smoke on the crew member itself: throwers stop to cough
# Crew health. Smoke hurts them as it does raiders (the player's smoke damage
# times density), scaled up so a good cloud clears a post in a second or two.
const CREW_SMOKE_SCALE := 4.0
const CREW_CLIMB_SECONDS := 0.7 # the replacement hauls itself up before it fights
const CREW_CLIMB_DROP := 1.7
const GUN_RANGE := 48.0
const GUN_BURST := 4
const GUN_BURST_STEP := 0.11
const GUN_SPREAD := 0.035
const GUN_BLIND_SPREAD := 0.24
const SHOT_SPEED := 62.0
const SHOT_LIFE := 1.2
const SHOT_HIT_RADIUS := 1.5
const MAX_SHOTS := 160
const MOLOTOV_RANGE := 40.0
const MOLOTOV_MIN_RANGE := 6.0
const MOLOTOV_SPEED := 22.0
const MOLOTOV_GRAVITY := 30.0
const MAX_MOLOTOVS := 36
const FIRE_SECONDS := 3.6
const FIRE_RADIUS := 3.3
const FIRE_PUFFS_PER_SECOND := 13.0
const MAX_FIRES := 24
const WRENCH_RANGE := 32.0
const WRENCH_MIN_RANGE := 3.0
const WRENCH_SPEED := 34.0
const WRENCH_BLIND_SPREAD := 0.6
const BLIND_AIM_ERROR := 4.0 # metres, growing with how long the car has been unseen
const BLIND_AIM_ERROR_MAX := 14.0
const EXHAUST_RANGE := 150.0

# Artillery. It only fires while every car is further than ARTILLERY_MIN_RANGE
# from the player, which is beyond the crew's sight (SIGHT_RANGE).
const ARTILLERY_MIN_RANGE := 66.0
# The furthest it reaches is this many screens. A screen is the mean of the
# depth and the width of the ground the camera shows (about 100 m; the width
# is measured at its widest, the far edge), so it changes with zoom. The
# fallback is for when no view has been measured yet.
const ARTILLERY_MAX_SCREENS := 1.5
const ARTILLERY_SCREEN_FALLBACK := 100.0
const ARTILLERY_FIRST_DELAY := 1.2
const ARTILLERY_SCATTER := 5.0
const ARTILLERY_WHISTLE_SECONDS := 1.1
const ARTILLERY_FALL_SECONDS := 0.45 # the shell is drawn dropping in for this long
const ARTILLERY_FALL_HEIGHT := 70.0
const ARTILLERY_CLOSING_SCALE := 3.2 # the closing ring starts this many blast radii wide
const MAX_SHELLS := 12

# Car kinds: half-length, roof height (top of the weak band), weak band offset
# along the car, and crew as [role, x, y, z] in the car's frame.
const CAR_DEFS := {
	"loco": {
		"half": 7.4, "roof": 4.1, "weak": -1.2,
		"crew": [[ROLE_GUN, 0.0, 4.45, -3.9]],
	},
	"tanker": {
		"half": 4.7, "roof": 4.05, "weak": 0.0,
		"crew": [[ROLE_MOLOTOV, 0.0, 4.15, 2.7], [ROLE_MOLOTOV, 0.0, 4.15, -2.7]],
	},
	"guncar": {
		"half": 4.7, "roof": 3.85, "weak": 0.0,
		"crew": [[ROLE_GUN, 0.0, 3.85, 2.9], [ROLE_GUN, 0.0, 3.85, -2.9]],
	},
	"flatbed": {
		"half": 4.7, "roof": 2.5, "weak": 0.0,
		"crew": [[ROLE_WRENCH, 0.6, 1.55, 3.1], [ROLE_MOLOTOV, -0.5, 1.55, -3.2], [ROLE_WRENCH, 0.3, 1.55, -2.2]],
	},
	"caboose": {
		"half": 4.7, "roof": 3.7, "weak": -0.6,
		"crew": [[ROLE_GUN, 0.0, 4.55, -1.6], [ROLE_WRENCH, 0.0, 1.55, 3.9]],
	},
}
const CONSISTS := [
	["loco", "tanker", "flatbed", "caboose"],
	["loco", "tanker", "guncar", "flatbed", "caboose"],
	["loco", "tanker", "guncar", "flatbed", "guncar", "caboose"],
]


class Crew:
	extends RefCounted
	var role: int
	var lx: float
	var ly: float
	var lz: float
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var aim := 0.0
	var cooldown := 0.0
	var burst_left := 0
	var burst_timer := 0.0
	var sight_timer := 0.0
	var blind := false # smoke hides the car from this crew member
	var choking := false # standing in smoke
	var walled := false # a building stands between them (Biome.walls_block_sight)
	var seen_x := 0.0
	var seen_z := 0.0
	var seen_age := 99.0
	var anim := 0.0 # 1 just after firing or throwing, fading to 0
	var hp := 1.0
	var max_hp := 1.0
	var state := CREW_FIGHTING
	var timer := 0.0 # seconds left of DOWN or CLIMBING
	var bar: EnemySystem.Enemy # for the HUD health bars


class TrainCar:
	extends RefCounted
	var kind: String
	var half: float
	var roof: float
	var weak_f: float
	var offset: float # centre's distance behind the head of the train
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var heading := 0.0
	var pitch := 0.0
	var alive := true # weak point intact, crew fighting
	var weak_hp := 1.0
	var weak_max := 1.0
	var hit_cooldown := 0.0
	var saw_cooldown := 0.0
	var fire_fx_cooldown := 0.0
	var fire_accum := 0.0
	var fire_hx := 0.0
	var fire_hz := 0.0
	var fire_nx := 0.0
	var fire_nz := 0.0
	var fire_is_weak := false
	var weak_flash := 0.0
	var weak_blink_time := 0.0
	var weak_blink_phase := 0.0
	var weak_pop := 0.0
	var hull_flash := 0.0
	var hull_blink_time := 0.0
	var hull_blink_phase := 0.0
	var flash_mode := 0.5 # 0.0 fire orange, 0.5 white-gold hit, 1.0 electric cyan
	var jolt := 0.0
	var roll_kick := 0.0
	var roll_vel := 0.0
	var damage_fx_timer := 0.0
	var fx_timer := 0.0
	var crew: Array[Crew] = []
	var bar: EnemySystem.Enemy # stands in for the weak point on the HUD health bars


class Shot:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var vx: float
	var vy: float
	var vz: float
	var life: float
	var damage: float


class Molotov:
	extends RefCounted
	var x: float
	var y: float
	var z: float
	var vx: float
	var vy: float
	var vz: float
	var spin: float
	var trail: Trail3D = null
	var damage: float


class Fire:
	extends RefCounted
	var x: float
	var z: float
	var life: float
	var acc: float
	var damage: float


class Shell:
	extends RefCounted
	var x: float # where it lands
	var z: float
	var left: float # seconds until it does
	var damage: float
	var state := SHELL_AIMED
	var trail: Trail3D = null

	func height(ground: float) -> float:
		return ground + ARTILLERY_FALL_HEIGHT * maxf(left, 0.0) / ARTILLERY_FALL_SECONDS


# What collide_car() found, for main to turn into damage, sparks and sound.
class Hit:
	extends RefCounted
	var kind := HIT_NONE
	var impact := 0.0 # closing speed along the contact normal
	var x := 0.0
	var z := 0.0
	var nx := 0.0
	var nz := 0.0


class Train:
	extends RefCounted
	var state := ST_HUNTING
	var cars: Array[TrainCar] = []
	var speed := 0.0
	var line := 0
	var dir := 1.0 # +1 runs the way the line's s increases
	var head_s := 0.0 # track position of the front of the train
	# Box around the whole train, for quick rejection.
	var min_x := 0.0
	var max_x := 0.0
	var min_z := 0.0
	var max_z := 0.0
	var length := 0.0
	var death_timer := 0.0
	var death_index := 0
	var exhaust_acc := 0.0
	var chuff := 0.0
	var rev_wait := 0.0
	var brake_wait := 0.0
	var accel := 0.0
	var halt_pause := 0.0
	var threat: EnemySystem.Threat = null
	var artillery_wait := 0.0
	var walled := false # none of its crew can see the car for buildings
	var weak_damage_mult := DevTuning.train_weak_damage_mult
	var hp := 1.0
	var max_hp := 1.0
	var far_timer := 0.0
	var leaving := false # a biome has sent it off: it runs on past the car and is gone
	var bar: EnemySystem.Enemy # stands in for overall train health on the HUD health bars


# Callbacks set by main.
var on_player_hit: Callable # (damage, kind: "shot" | "fire", x, z)
var on_sound: Callable # (name, x, z, strength)
var on_petrol: Callable # (x, z) -> bool: a petrol bomb has landed; true when it is dealt with
var on_damaged: Callable # (car: TrainCar, is_weak: bool, kind: int, damage: float, hx, hy, hz, nx, nz, hurt_frac)
var on_car_destroyed: Callable # (car: TrainCar, is_loco, train_speed)
var on_crew_killed: Callable # (member: Crew, car: TrainCar, train_speed)
var on_shell_landed: Callable # (x, z, radius, damage)
var on_train_destroyed: Callable # (x, z)
var on_throw_wrench: Callable # GibSystem.throw_pipe

var trains: Array[Train] = []
var threats: Array[EnemySystem.Threat] = []
var health_bars: Array[EnemySystem.Enemy] = []

var _line_seen: Array[bool] = []
var _hoard_reached := false # the car has been to a depot's hoard this round (Biome.train_waits_for_hoard)
var _hoard_look := 0.0
var _line_timers := PackedFloat32Array()
var _concurrent_timer := 0.0 # delays spawning another train while one is already active
var _trains_sent := 0
var _bar_spec: EnemySystem.EnemySpec
var _train_bar_spec: EnemySystem.EnemySpec
var _crew_bar_spec: EnemySystem.EnemySpec
var _shots: Array[Shot] = []
var _molotovs: Array[Molotov] = []
var _fires: Array[Fire] = []
var _shells: Array[Shell] = []
var _molotov_trails: TrailPool
var _shell_trails: TrailPool
var _force_train := false # debug: the next train comes at once

# Scratch results of _box_contact().
var _c_nx := 0.0
var _c_nz := 0.0
var _c_pen := 0.0
var _c_lf := 0.0
var _c_side := false

var _car_batches: Dictionary = {} # String -> SimMath.InstanceBatch
var _weak_batch: SimMath.InstanceBatch
var _crew_batch: SimMath.InstanceBatch
var _turret_batch: SimMath.InstanceBatch
var _empty_turret_batch: SimMath.InstanceBatch
var _shot_batch: SimMath.InstanceBatch
var _molotov_batch: SimMath.InstanceBatch
var _shell_batch: SimMath.InstanceBatch
# Two rings per shell: [blast-sized, closing]. Drawn over everything, smoke included.
var _target_rings: Array[MeshInstance3D] = []
var _target_mats: Array[StandardMaterial3D] = []
var _prewarm_active := false


func setup(base_material: StandardMaterial3D) -> void:
	# Same stencil + silhouette pass as the raiders, so the train shows through smoke.
	var hull_mat: StandardMaterial3D = base_material.duplicate()
	hull_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	hull_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	hull_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	hull_mat.stencil_reference = 1
	var sil_mat := ShaderMaterial.new()
	sil_mat.shader = load("res://shaders/enemy_silhouette.gdshader")
	sil_mat.render_priority = 2
	hull_mat.next_pass = sil_mat

	# Car hulls layer a crisp per-instance damage flash/scorch pass ahead of the
	# through-smoke silhouette, matching the enemy wreck flash pipeline.
	var car_hull_mat: StandardMaterial3D = base_material.duplicate()
	car_hull_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	car_hull_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	car_hull_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	car_hull_mat.stencil_reference = 1
	var car_flash_mat := ShaderMaterial.new()
	car_flash_mat.shader = load("res://shaders/train_damage_flash.gdshader")
	car_flash_mat.render_priority = 0
	var car_sil_mat := ShaderMaterial.new()
	car_sil_mat.shader = load("res://shaders/enemy_silhouette.gdshader")
	car_sil_mat.render_priority = 2
	car_flash_mat.next_pass = car_sil_mat
	car_hull_mat.next_pass = car_flash_mat

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.vertex_color_is_srgb = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Weak points write stencil=1 and carry a priority-1 through-smoke silhouette
	# so blinking weak bands stay unmistakably legible inside thick tyre smoke.
	var weak_mat: StandardMaterial3D = glow_mat.duplicate()
	weak_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	weak_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	weak_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	weak_mat.stencil_reference = 1
	var weak_sil_mat := ShaderMaterial.new()
	weak_sil_mat.shader = load("res://shaders/train_weak_silhouette.gdshader")
	weak_sil_mat.render_priority = 1
	weak_mat.next_pass = weak_sil_mat

	var shot_mat := StandardMaterial3D.new()
	shot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shot_mat.albedo_color = Color(1.0, 0.3, 0.16)

	var models := _build_models()
	for kind: String in CAR_DEFS.keys():
		_car_batches[kind] = SimMath.InstanceBatch.new(self, models[kind], car_hull_mat, 12, true, true, "Train_" + kind, true)
	_weak_batch = SimMath.InstanceBatch.new(self, models["weak"], weak_mat, 24, true, false, "TrainWeakPoints", true)
	_crew_batch = SimMath.InstanceBatch.new(self, models["crew"], hull_mat, 48, true, true, "TrainCrew")
	_turret_batch = SimMath.InstanceBatch.new(self, models["turret"], hull_mat, 32, false, true, "TrainTurrets")
	_shot_batch = SimMath.InstanceBatch.new(self, Models.build_bullet_model(), shot_mat, MAX_SHOTS, false, false, "TrainShots")
	_empty_turret_batch = SimMath.InstanceBatch.new(self, models["turret_empty"], hull_mat, 32, false, true, "TrainEmptyTurrets")
	_molotov_batch = SimMath.InstanceBatch.new(self, models["molotov"], glow_mat, MAX_MOLOTOVS, false, false, "TrainMolotovs")

	_shell_batch = SimMath.InstanceBatch.new(self, models["shell"], glow_mat, MAX_SHELLS, false, false, "TrainShells")
	_molotov_trails = TrailPool.new()
	_molotov_trails.setup(
		"MolotovTrails", 20, 0.36, 0.28, 0.22,
		TrailPool.make_gradient([0.0, 0.38, 1.0], [
			Color(1.0, 0.78, 0.18), Color(1.0, 0.24, 0.04, 0.84), Color(0.18, 0.13, 0.11, 0.0),
		]),
		TrailPool.make_taper_curve(1.0, 0.6, 0.0),
	)
	add_child(_molotov_trails)
	_shell_trails = TrailPool.new()
	_shell_trails.setup(
		"ShellTrails", MAX_SHELLS, 0.65, 0.26, 0.35,
		TrailPool.make_gradient([0.0, 0.34, 1.0], [
			Color(1.0, 0.98, 0.9), Color(1.0, 0.42, 0.06, 0.9), Color(0.21, 0.18, 0.16, 0.0),
		]),
		TrailPool.make_taper_curve(1.0, 0.65, 0.0),
	)
	add_child(_shell_trails)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.05
	torus.rings = 40
	torus.ring_segments = 6
	for i in MAX_SHELLS * 2:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = true
		mat.render_priority = 21
		var ring := MeshInstance3D.new()
		ring.name = "ShellTarget_%d" % i
		ring.mesh = torus
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_target_rings.append(ring)
		_target_mats.append(mat)

	_bar_spec = EnemySystem.EnemySpec.new("train", HALF_WIDTH, DevTuning.train_weak_hp, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 4.7, HALF_WIDTH, 10.0, 0.0, 1.0, 0.0)
	_train_bar_spec = EnemySystem.EnemySpec.new("train_overall", HALF_WIDTH, DevTuning.train_weak_hp, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 4.7, HALF_WIDTH, 10.0, 0.0, 1.0, 0.0)
	_crew_bar_spec = EnemySystem.EnemySpec.new("train_crew", 0.5, DevTuning.train_crew_hp, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.5, 1.0, 0.0, 1.0, 0.0)
	clear()


func set_trails_paused(paused: bool) -> void:
	_molotov_trails.set_paused(paused)
	_shell_trails.set_paused(paused)


func prewarm(sim_x: float, y: float, sim_z: float) -> void:
	_prewarm_active = true
	for batch: SimMath.InstanceBatch in [
		_car_batches["loco"], _weak_batch, _crew_batch, _turret_batch,
		_empty_turret_batch, _shot_batch, _molotov_batch, _shell_batch,
	]:
		batch.begin()
		batch.push(sim_x, y, sim_z, 0.0, 0.0, 0.0, 0.001, 0.001, 0.001)
		batch.tint(Color.WHITE)
		batch.set_custom(Color(1.0, 0.5, 0.0, 0.5))
		batch.commit()
	_target_rings[0].position = Vector3(sim_x, y, -sim_z)
	_target_rings[0].scale = Vector3.ONE * 0.001
	_target_rings[0].visible = true
	_molotov_trails.prewarm(sim_x, y, sim_z)
	_shell_trails.prewarm(sim_x, y, sim_z)


func end_prewarm() -> void:
	_molotov_trails.end_prewarm()
	_shell_trails.end_prewarm()
	_prewarm_active = false
	render(0.0)


func clear() -> void:
	_prewarm_active = false
	_molotov_trails.clear_all()
	_shell_trails.clear_all()
	trains.clear()
	health_bars.clear()
	threats.clear()
	_shots.clear()
	_molotovs.clear()
	_fires.clear()
	_shells.clear()
	_force_train = false
	_concurrent_timer = 0.0
	_trains_sent = 0
	_hoard_reached = false
	_hoard_look = 0.0
	_line_seen.clear()
	_line_timers.resize(Rails.LINE_COUNT)
	for k in Rails.LINE_COUNT:
		_line_seen.append(false)
		_line_timers[k] = 0.0
	render(0.0)


func _occupied_mask() -> int:
	var mask := 0
	for t in trains:
		mask |= 1 << t.line
	return mask


func _rebuild_hud_lists() -> void:
	threats.clear()
	health_bars.clear()
	for t in trains:
		if t.threat != null:
			threats.append(t.threat)
		if t.bar != null:
			health_bars.append(t.bar)
		for c in t.cars:
			health_bars.append(c.bar)
			for m in c.crew:
				health_bars.append(m.bar)


# --- simulation ------------------------------------------------------------

func update(
	dt: float,
	car: CarBody,
	smoke: SmokeSystem,
	gibs: GibSystem,
	enemies: EnemySystem,
	damage_scale: float,
	smoke_damage: float,
) -> void:
	_molotov_trails.step(dt)
	_shell_trails.step(dt)
	_update_shots(dt, car, smoke)
	_update_molotovs(dt, smoke)
	_update_fires(dt, car, smoke)
	_update_shells(dt)

	var occupied := _occupied_mask()
	var line_count := Rails.line_count()
	if _line_seen.size() < line_count:
		for _k in range(_line_seen.size(), line_count):
			_line_seen.append(false)
		_line_timers.resize(line_count)

	# Start a track's spawn timer the first time it appears on screen.
	var unseen_skip := 0
	for k in line_count:
		if _line_seen[k]:
			unseen_skip |= 1 << k
	var sheet := Biomes.at(car.x, car.z)
	var on_screen := 0 if _waits_for_hoard(sheet, dt, car) else Rails.visible_lines(0.0, unseen_skip)
	for k in line_count:
		if not _line_seen[k] and (on_screen & (1 << k)) != 0:
			_line_seen[k] = true
			_line_timers[k] = randf_range(sheet.train_first_seconds.x, sheet.train_first_seconds.y)

	if not trains.is_empty():
		_concurrent_timer = maxf(0.0, _concurrent_timer - dt * DevTuning.train_spawn_rate)
	else:
		_concurrent_timer = 0.0

	# Count down seen, unoccupied tracks while on screen or within 5m of it.
	# While a train is already active, hold off other tracks until the
	# concurrent-train timer has elapsed.
	if (trains.is_empty() or _concurrent_timer <= 0.0) and sheet.trains_run(car.x, car.z):
		var skip_countdown := occupied
		for k in line_count:
			if not _line_seen[k]:
				skip_countdown |= 1 << k
		var near_screen := Rails.visible_lines(TRACK_COUNTDOWN_MARGIN, skip_countdown)
		for k in line_count:
			if (near_screen & (1 << k)) == 0:
				continue
			if not trains.is_empty() and _concurrent_timer > 0.0:
				break
			_line_timers[k] -= dt * DevTuning.train_spawn_rate
			if _line_timers[k] <= 0.0:
				_spawn_train_on_line(k, car)
				occupied |= 1 << k

	if _force_train:
		var found := Rails.locate(car.x, car.z, TRIGGER_RANGE, occupied)
		if found.z < TRIGGER_RANGE:
			var k := int(found.x)
			_line_seen[k] = true
			_spawn_train_on_line(k, car, found.y)
			_force_train = false

	var screen := SimMath.view_half_u + SimMath.view_half_v if SimMath.view_active else ARTILLERY_SCREEN_FALLBACK
	var despawn_dist := screen * DESPAWN_SCREENS
	for i in range(trains.size() - 1, -1, -1):
		var t := trains[i]
		match t.state:
			ST_HUNTING:
				_drive(t, dt, car)
				_place_cars(t)
				if _nearest_car_distance(t, car) > (screen if t.leaving else despawn_dist):
					t.far_timer += dt
					if t.far_timer >= DESPAWN_SECONDS or t.leaving:
						trains.remove_at(i)
						_rebuild_hud_lists()
						continue
				else:
					t.far_timer = 0.0
				_update_threat(t, car)
				_update_car_reactions(t, dt, smoke, gibs)
				_update_crew(t, dt, car, smoke, damage_scale, smoke_damage)
				_update_artillery(t, dt, car, smoke, damage_scale)
				_shove_enemies(t, enemies)
				_exhaust(t, dt, car, smoke)
			ST_DYING:
				t.speed = move_toward(t.speed, 0.0, DevTuning.train_brake * dt)
				t.head_s = Rails.keep_on_line(t.line, t.head_s + t.dir * t.speed * dt, t.dir, t.length)
				_place_cars(t)
				_update_car_reactions(t, dt, smoke, gibs)
				_exhaust(t, dt, car, smoke)
				t.death_timer -= dt
				while t.death_timer <= 0.0 and t.state == ST_DYING:
					t.death_timer += DEATH_STEP
					if _blow_next_car(t, gibs):
						trains.remove_at(i)
						_rebuild_hud_lists()
						break

	if trains.size() >= 2:
		_collide_trains()


# True while the biome keeps its trains back for a car that has not yet been
# to a hoard: taking their scrap is what brings the first one.
func _waits_for_hoard(sheet: Biome, dt: float, car: CarBody) -> bool:
	if _hoard_reached or not sheet.train_waits_for_hoard:
		return false
	_hoard_look -= dt
	if _hoard_look > 0.0:
		return true
	_hoard_look = 0.5
	var depot: Variant = Rails.depot_near(car.x, car.z, HOARD_REACH)
	if depot != null and not Rails.depot_is_empty(depot):
		_hoard_reached = true
	return not _hoard_reached


func _spawn_train_on_line(line: int, car: CarBody, known_s: float = NAN) -> void:
	var track_s := known_s
	if is_nan(track_s):
		var skip_others := ((1 << Rails.line_count()) - 1) & ~(1 << line)
		var found := Rails.locate(car.x, car.z, TRIGGER_RANGE, skip_others)
		if found.z >= TRIGGER_RANGE:
			return
		track_s = found.y
	var t := Train.new()
	t.line = line
	# The train always runs the way the player is heading along the line, so
	# it comes up from behind and stays with them all the way to a depot.
	var h := Rails.heading(t.line, track_s)
	var along := car.vx * sin(h) + car.vz * cos(h)
	if absf(along) < HEADING_MIN_SPEED:
		along = cos(car.heading - h)
	t.dir = 1.0 if along >= 0.0 else -1.0
	t.head_s = track_s - t.dir * SPAWN_DISTANCE
	t.speed = DevTuning.train_chase_speed
	t.artillery_wait = ARTILLERY_FIRST_DELAY
	var sheet := Biomes.at(car.x, car.z)
	var every := sheet.train_every
	_line_timers[line] = randf_range(every.x, every.y)
	_concurrent_timer = randf_range(EXTRA_TRAIN_MIN, EXTRA_TRAIN_MAX)

	var consist: Array = CONSISTS[mini(_trains_sent, CONSISTS.size() - 1)] if sheet.train_consist.is_empty() else sheet.train_consist
	var weak_hp := DevTuning.train_weak_hp + DevTuning.train_weak_hp_per_train * float(_trains_sent)
	var crew_hp := DevTuning.train_crew_hp + DevTuning.train_crew_hp_per_train * float(_trains_sent)
	weak_hp *= sheet.train_band_scale
	crew_hp *= sheet.train_crew_scale
	_trains_sent += 1
	var back := 0.0
	var total_weak_hp := 0.0
	for kind: String in consist:
		var def: Dictionary = CAR_DEFS[kind]
		var c := TrainCar.new()
		c.kind = kind
		c.half = def["half"]
		c.roof = def["roof"]
		c.weak_f = def["weak"]
		c.offset = back + c.half
		back += c.half * 2.0 + CAR_GAP
		c.weak_max = weak_hp
		c.weak_hp = c.weak_max
		total_weak_hp += c.weak_max
		for entry: Array in def["crew"]:
			var m := Crew.new()
			m.role = entry[0]
			m.lx = entry[1]
			m.ly = entry[2]
			m.lz = entry[3]
			m.cooldown = randf_range(0.4, 1.6)
			m.sight_timer = randf() * SIGHT_INTERVAL
			m.max_hp = crew_hp
			m.hp = crew_hp
			m.bar = EnemySystem.Enemy.new()
			m.bar.spec = _crew_bar_spec
			m.bar.hp = crew_hp
			m.bar.max_hp = crew_hp
			m.bar.bar_lift = m.ly + Rails.RAIL_TOP
			c.crew.append(m)
		c.bar = EnemySystem.Enemy.new()
		c.bar.spec = _bar_spec
		c.bar.hp = c.weak_hp
		c.bar.max_hp = c.weak_max
		t.cars.append(c)
	t.length = back - CAR_GAP
	t.max_hp = total_weak_hp * t.weak_damage_mult * DevTuning.train_weak_kill_share
	t.hp = t.max_hp
	t.bar = EnemySystem.Enemy.new()
	t.bar.spec = _train_bar_spec
	t.bar.hp = t.hp
	t.bar.max_hp = t.max_hp
	t.state = ST_HUNTING
	t.head_s = Rails.keep_on_line(t.line, t.head_s, t.dir, t.length)
	_place_cars(t)

	t.threat = EnemySystem.Threat.new()
	t.threat.kind = "train"
	t.threat.stage = EnemySystem.THREAT_WARNING
	t.threat.size = t.cars.size()
	trains.append(t)
	_rebuild_hud_lists()
	_update_threat(t, car)
	if on_sound.is_valid():
		on_sound.call("horn", car.x, car.z, 1.0)


func _update_threat(t: Train, car: CarBody) -> void:
	if t.threat == null:
		return
	var loco := t.cars[0]
	var dx := loco.x - car.x
	var dz := loco.z - car.z
	var dist := sqrt(dx * dx + dz * dz)
	t.threat.bearing = atan2(dx, dz)
	t.threat.distance = dist
	t.threat.countdown = maxf(0.0, (dist - 40.0) / maxf(8.0, absf(t.speed)))
	if dist < 70.0:
		t.threat = null
		_rebuild_hud_lists()


func _drive(t: Train, dt: float, car: CarBody) -> void:
	var mid := t.cars[t.cars.size() / 2]
	var fx := sin(mid.heading)
	var fz := cos(mid.heading)
	var dx := car.x - mid.x
	var dz := car.z - mid.z
	var ahead := dx * fx + dz * fz # how far the car is ahead of the train's middle
	var lateral := absf(dx * fz - dz * fx)
	var dist := sqrt(dx * dx + dz * dz)

	# The car's own pace along the line (when close enough to engage), plus a
	# closing speed capped by what the brakes can actually shed over the
	# remaining distance so the train settles smoothly instead of overshooting.
	var pace := (car.vx * fx + car.vz * fz) if lateral < ENGAGE_RANGE else 0.0
	var top := DevTuning.train_max_speed if (lateral < ENGAGE_RANGE and absf(ahead) < 30.0) else DevTuning.train_chase_speed
	var close_mag := minf(absf(ahead) * PACE_GAIN, sqrt(2.0 * DevTuning.train_brake * BRAKE_PLAN_SHARE * absf(ahead)))
	var close := close_mag if ahead >= 0.0 else -close_mag
	var target := clampf(pace + close, -REVERSE_SPEED, top)
	if t.leaving:
		target = DevTuning.train_chase_speed

	# Speeding up is anything that takes it further from a standstill.
	var gaining := absf(target) > absf(t.speed) and target * t.speed >= 0.0
	var gap := absf(target - t.speed)
	if t.halt_pause > 0.0:
		t.halt_pause = maxf(0.0, t.halt_pause - dt)
		t.accel = 0.0
	else:
		var limit := DevTuning.train_accel if gaining else DevTuning.train_brake
		var want_accel := clampf((target - t.speed) * 2.5, -limit, limit)
		t.accel += (want_accel - t.accel) * (1.0 - exp(-ACCEL_RATE * dt))
		var prev_speed := t.speed
		t.speed += t.accel * dt
		if (prev_speed > 0.0 and t.speed <= 0.0 and target < -1.0) or (prev_speed < 0.0 and t.speed >= 0.0 and target > 1.0):
			t.speed = 0.0
			t.accel = 0.0
			t.halt_pause = HALT_PAUSE
	t.head_s += t.dir * t.speed * dt

	# Keep the track laid ahead of a train that has roamed far from the player.
	if t.head_s > Rails.s_max(t.line) - 200.0 or t.head_s < Rails.s_min(t.line) + 200.0:
		Rails.ensure_around(t.cars[0].x, t.cars[0].z)
	# Where the line ends, so does the chase.
	var on_line := Rails.keep_on_line(t.line, t.head_s, t.dir, t.length)
	if on_line != t.head_s:
		t.head_s = on_line
		t.speed = 0.0
		t.accel = 0.0

	t.rev_wait -= dt
	t.brake_wait -= dt
	if on_sound.is_valid() and t.halt_pause <= 0.0 and dist < SOUND_RANGE:
		if gaining and gap > REV_SOUND_GAP and t.rev_wait <= 0.0:
			t.rev_wait = REV_SOUND_SECONDS
			on_sound.call("rev", t.cars[0].x, t.cars[0].z, SimMath.saturate(gap / 30.0))
		elif not gaining and gap > BRAKE_SOUND_GAP and t.brake_wait <= 0.0:
			t.brake_wait = BRAKE_SOUND_SECONDS
			on_sound.call("brake", t.cars[0].x, t.cars[0].z, SimMath.saturate(gap / 30.0))

	# Wheel-beat: faster with speed, heard from main by distance.
	t.chuff -= dt * (1.5 + absf(t.speed) * 0.22)
	if t.chuff <= 0.0:
		t.chuff += 1.0
		if on_sound.is_valid() and dist < SOUND_RANGE:
			on_sound.call("chuff", t.cars[0].x, t.cars[0].z, SimMath.saturate(absf(t.speed) / DevTuning.train_max_speed))


func _place_cars(t: Train) -> void:
	t.min_x = INF
	t.max_x = -INF
	t.min_z = INF
	t.max_z = -INF
	for c in t.cars:
		var s := t.head_s - t.dir * c.offset
		var at := Rails.point(t.line, s)
		c.x = at.x
		c.z = at.y
		c.heading = Rails.heading(t.line, s) + (0.0 if t.dir > 0.0 else PI)
		t.min_x = minf(t.min_x, c.x)
		t.max_x = maxf(t.max_x, c.x)
		t.min_z = minf(t.min_z, c.z)
		t.max_z = maxf(t.max_z, c.z)
		var fx := sin(c.heading)
		var fz := cos(c.heading)
		var reach := c.half * 0.7
		var front := DesertTerrain.ground_height(c.x + fx * reach, c.z + fz * reach)
		var rear := DesertTerrain.ground_height(c.x - fx * reach, c.z - fz * reach)
		c.y = (front + rear) * 0.5 + Rails.RAIL_TOP
		c.pitch = -atan2(front - rear, reach * 2.0)
		c.bar.x = c.x + fx * c.weak_f
		c.bar.z = c.z + fz * c.weak_f
		for m in c.crew:
			m.x = c.x + fx * m.lz + fz * m.lx
			m.z = c.z + fz * m.lz - fx * m.lx
			m.y = c.y + m.ly
			m.bar.x = m.x
			m.bar.z = m.z
	if t.bar != null and not t.cars.is_empty():
		var mid := t.cars[t.cars.size() / 2]
		t.bar.x = mid.x
		t.bar.z = mid.z


func _update_car_reactions(t: Train, dt: float, smoke: SmokeSystem, gibs: GibSystem) -> void:
	if t.bar != null:
		t.bar.flinch = maxf(0.0, t.bar.flinch - dt * 5.0)
	var visible_pad := 16.0
	for c in t.cars:
		c.bar.flinch = maxf(0.0, c.bar.flinch - dt * 5.0)
		for m in c.crew:
			m.bar.flinch = maxf(0.0, m.bar.flinch - dt * 5.0)
		c.saw_cooldown = maxf(0.0, c.saw_cooldown - dt)
		c.fire_fx_cooldown = maxf(0.0, c.fire_fx_cooldown - dt)
		c.weak_flash = maxf(0.0, c.weak_flash - dt * 9.0)
		c.weak_pop = maxf(0.0, c.weak_pop - dt * 10.0)
		c.hull_flash = maxf(0.0, c.hull_flash - dt * 8.5)
		c.jolt = maxf(0.0, c.jolt - dt * 6.5)

		if c.weak_blink_time > 0.0:
			c.weak_blink_time = maxf(0.0, c.weak_blink_time - dt)
			c.weak_blink_phase += dt * BLINK_HZ
		else:
			c.weak_blink_phase = 0.0
		if c.hull_blink_time > 0.0:
			c.hull_blink_time = maxf(0.0, c.hull_blink_time - dt)
			c.hull_blink_phase += dt * BLINK_HZ
		else:
			c.hull_blink_phase = 0.0

		# Damped chassis spring for directional impact roll recoil.
		if absf(c.roll_kick) > 0.0005 or absf(c.roll_vel) > 0.0005:
			var spring := -140.0 * c.roll_kick - 16.0 * c.roll_vel
			c.roll_vel += spring * dt
			c.roll_kick = clampf(c.roll_kick + c.roll_vel * dt, -0.24, 0.24)
		else:
			c.roll_kick = 0.0
			c.roll_vel = 0.0

		# Flush accumulated continuous fire damage as rhythmic crisp feedback ticks.
		if t.state == ST_HUNTING and c.fire_accum > 0.0 and c.fire_fx_cooldown <= 0.0:
			c.fire_fx_cooldown = TRAIN_FIRE_FX_INTERVAL
			var dmg := c.fire_accum
			c.fire_accum = 0.0
			_trigger_hit_feedback(
				t, c, dmg, c.fire_is_weak and c.alive, DMG_FIRE,
				c.fire_hx, c.fire_hz, c.fire_nx, c.fire_nz,
			)

		# Progressive damage telegraph on wounded live weak points: vent embers,
		# sparks, and dark smoke faster as the weak band nears rupture.
		if c.alive and t.state == ST_HUNTING:
			var hurt := 1.0 - c.weak_hp / maxf(1.0, c.weak_max)
			if hurt > 0.22 and SimMath.in_view(c.x, c.z, visible_pad):
				c.damage_fx_timer -= dt
				if c.damage_fx_timer <= 0.0:
					c.damage_fx_timer = lerpf(0.32, 0.075, SimMath.saturate((hurt - 0.22) / 0.78))
					var fx := sin(c.heading)
					var fz := cos(c.heading)
					var side := 1.0 if randf() < 0.5 else -1.0
					var wx := c.x + fx * (c.weak_f + SimMath.rand_signed(1.2)) + fz * side * (HALF_WIDTH + 0.25)
					var wz := c.z + fz * (c.weak_f + SimMath.rand_signed(1.2)) - fx * side * (HALF_WIDTH + 0.25)
					var wy := c.y + c.roof * randf_range(0.32, 0.85)
					var puff_kind := SmokeSystem.PUFF_FIRE if (hurt > 0.55 and randf() < hurt * 0.7) else SmokeSystem.PUFF_SOOT
					smoke.emit(
						puff_kind, wx, wy, wz,
						fx * t.speed * 0.45 + fz * side * randf_range(1.2, 3.0),
						randf_range(1.8, 4.2),
						fz * t.speed * 0.45 - fx * side * randf_range(1.2, 3.0),
						randf_range(0.35, 0.65), 1.35, randf_range(0.45, 0.85), 0.75, 2.0,
					)
					if hurt > 0.48 and randf() < 0.55:
						gibs.sparks(wx, wy, wz, 2 if hurt < 0.75 else 3, 10.0 + hurt * 7.0, fx * t.speed * 0.35 + fz * side * 4.0, fz * t.speed * 0.35 - fx * side * 4.0)


func _update_crew(t: Train, dt: float, car: CarBody, smoke: SmokeSystem, damage_scale: float, smoke_damage: float) -> void:
	var car_y := DesertTerrain.ground_height(car.x, car.z) + 1.0
	var sheet := Biomes.at(car.x, car.z)
	var sighted := false
	var hidden := false
	for c in t.cars:
		c.hit_cooldown = maxf(0.0, c.hit_cooldown - dt)
		if not c.alive:
			_burn_wreck(t, c, dt, smoke)
			continue
		for m in c.crew:
			if m.state == CREW_DOWN:
				m.timer -= dt
				if m.timer <= 0.0:
					_replace_crew(m)
				continue
			if m.state == CREW_CLIMBING:
				m.timer = maxf(0.0, m.timer - dt)
				if m.timer <= 0.0:
					m.state = CREW_FIGHTING
			m.anim = maxf(0.0, m.anim - dt * 3.0)
			var dx := car.x - m.x
			var dz := car.z - m.z
			var dist := sqrt(dx * dx + dz * dz)
			m.sight_timer -= dt
			if m.sight_timer <= 0.0:
				m.sight_timer = SIGHT_INTERVAL
				var density := smoke.sample_density(m.x, m.z)
				m.choking = density >= CHOKE_DENSITY
				m.blind = dist < SIGHT_RANGE and smoke.obscuration_along_ray(m.x, m.z, car.x, car.z) >= SIGHT_BLOCKED
				m.walled = sheet.walls_block_sight and dist < SIGHT_RANGE and sheet.sight_blocked(m.x, m.z, car.x, car.z)
				if density > EnemySystem.SMOKE_THRESHOLD:
					var dose := minf(EnemySystem.SMOKE_DENSITY_CAP, density / EnemySystem.SMOKE_FULL_DENSITY)
					m.hp -= smoke_damage * CREW_SMOKE_SCALE * dose * SIGHT_INTERVAL
					m.bar.hp = m.hp
					m.bar.flinch = 1.0
					if m.hp <= 0.0:
						_kill_crew(t, m, c)
						continue
			sighted = sighted or not m.walled
			hidden = hidden or m.walled
			if m.walled:
				m.seen_age = 99.0
			elif m.blind or dist >= SIGHT_RANGE:
				m.seen_age += dt
			else:
				m.seen_x = car.x
				m.seen_z = car.z
				m.seen_age = 0.0
			if m.seen_age < 30.0:
				m.aim = SimMath.damp_angle(m.aim, atan2(m.seen_x - m.x, m.seen_z - m.z), 2.5 if m.blind else 9.0, dt)
			else:
				m.aim = SimMath.damp_angle(m.aim, c.heading, 2.0, dt)
			m.cooldown -= dt
			# A crew member that has not seen the car for a while stops wasting shots.
			if m.seen_age > 6.0 or m.state == CREW_CLIMBING:
				m.burst_left = 0
				continue
			match m.role:
				ROLE_GUN:
					_tick_gunner(m, dt, car, car_y, dist, damage_scale)
				ROLE_MOLOTOV:
					if m.cooldown <= 0.0 and dist < MOLOTOV_RANGE and dist > MOLOTOV_MIN_RANGE:
						if m.choking:
							m.cooldown = 1.0
						else:
							_throw_molotov(m, car, damage_scale)
				ROLE_WRENCH:
					if m.cooldown <= 0.0 and dist < WRENCH_RANGE and dist > WRENCH_MIN_RANGE:
						if m.choking:
							m.cooldown = 0.8
						else:
							_throw_wrench(m, car, car_y, damage_scale)
	t.walled = hidden and not sighted


# Debug menu: bring the next train at once. It still needs a line within
# TRIGGER_RANGE of the player, so it comes the moment one is.
func send_now() -> void:
	_force_train = true


func _nearest_car_distance(t: Train, car: CarBody) -> float:
	var nearest := INF
	for c in t.cars:
		var dx := c.x - car.x
		var dz := c.z - car.z
		nearest = minf(nearest, sqrt(dx * dx + dz * dz) - c.half)
	return nearest


# The locomotive's gun. Too far for the crew to see the car, so it is laid on
# where the car is going, with some scatter, and smoke does nothing to it.
func _update_artillery(t: Train, dt: float, car: CarBody, smoke: SmokeSystem, damage_scale: float) -> void:
	t.artillery_wait -= dt
	if t.artillery_wait > 0.0 or _shells.size() >= MAX_SHELLS:
		return
	var nearest := _nearest_car_distance(t, car)
	var screen := SimMath.view_half_u + SimMath.view_half_v if SimMath.view_active else ARTILLERY_SCREEN_FALLBACK
	if (nearest < ARTILLERY_MIN_RANGE and not t.walled) or nearest > screen * ARTILLERY_MAX_SCREENS:
		# Back in the crew's reach: the gun has to be laid afresh afterwards.
		t.artillery_wait = maxf(t.artillery_wait, 0.0)
		if nearest < ARTILLERY_MIN_RANGE:
			t.artillery_wait = ARTILLERY_FIRST_DELAY
		return
	t.artillery_wait = DevTuning.train_artillery_cooldown * randf_range(0.85, 1.2)
	var lead := DevTuning.train_artillery_warn_seconds * randf_range(0.55, 1.0)
	var shell := Shell.new()
	shell.x = car.x + car.vx * lead + SimMath.rand_signed(ARTILLERY_SCATTER)
	shell.z = car.z + car.vz * lead + SimMath.rand_signed(ARTILLERY_SCATTER)
	var spot := Biomes.at(car.x, car.z).shell_spot(shell.x, shell.z)
	shell.x = spot.x
	shell.z = spot.y
	shell.left = DevTuning.train_artillery_warn_seconds
	shell.damage = DevTuning.train_artillery_damage * damage_scale
	_shells.append(shell)
	var loco := t.cars[0]
	var fx := sin(loco.heading)
	var fz := cos(loco.heading)
	for _i in 6:
		smoke.emit(
			SmokeSystem.PUFF_SOOT, loco.x - fx * 2.0, loco.y + loco.roof + 1.0, loco.z - fz * 2.0,
			SimMath.rand_signed(3.0), randf_range(6.0, 12.0), SimMath.rand_signed(3.0),
			randf_range(0.9, 1.5), 2.4, randf_range(0.7, 1.2), 0.8, 2.0,
		)
	if on_sound.is_valid():
		on_sound.call("artillery", loco.x, loco.z, 1.0)


# Shells already in the air land whatever has become of the train.
func _update_shells(dt: float) -> void:
	for i in range(_shells.size() - 1, -1, -1):
		var shell := _shells[i]
		shell.left -= dt
		if shell.state == SHELL_AIMED and shell.left <= ARTILLERY_WHISTLE_SECONDS:
			shell.state = SHELL_WHISTLING
			if on_sound.is_valid():
				on_sound.call("whistle", shell.x, shell.z, 1.0)
		if shell.left < ARTILLERY_FALL_SECONDS:
			var y := shell.height(DesertTerrain.ground_height(shell.x, shell.z))
			if shell.state == SHELL_WHISTLING:
				shell.state = SHELL_FALLING
				shell.trail = _shell_trails.acquire(shell.x, y, shell.z)
			else:
				_shell_trails.move(shell.trail, shell.x, y, shell.z)
		if shell.left <= 0.0:
			_shell_trails.release(shell.trail)
			shell.trail = null
			_shells.remove_at(i)
			if on_shell_landed.is_valid():
				on_shell_landed.call(shell.x, shell.z, DevTuning.train_artillery_radius, shell.damage)


func _kill_crew(t: Train, m: Crew, c: TrainCar) -> void:
	m.hp = 0.0
	m.bar.hp = 0.0
	m.state = CREW_DOWN
	m.timer = DevTuning.train_crew_replace_seconds
	m.burst_left = 0
	m.choking = false
	if on_crew_killed.is_valid():
		on_crew_killed.call(m, c, t.speed)


# A fresh crew member takes over an empty post, with no idea where the car is.
func _replace_crew(m: Crew) -> void:
	m.hp = m.max_hp
	m.bar.hp = m.hp
	m.state = CREW_CLIMBING
	m.timer = CREW_CLIMB_SECONDS
	m.cooldown = randf_range(0.6, 1.4)
	m.sight_timer = randf() * SIGHT_INTERVAL
	m.blind = false
	m.seen_age = 99.0
	m.anim = 0.0


# Where a crew member aims: the car, led by `lead` seconds, while it can see
# it; otherwise somewhere around the place it last saw it.
func _aim_point(m: Crew, car: CarBody, lead: float, error: float) -> Vector2:
	if not m.blind:
		return Vector2(car.x + car.vx * lead + SimMath.rand_signed(error), car.z + car.vz * lead + SimMath.rand_signed(error))
	var lost := minf(BLIND_AIM_ERROR_MAX, BLIND_AIM_ERROR + m.seen_age * 6.0)
	return Vector2(m.seen_x + SimMath.rand_signed(lost), m.seen_z + SimMath.rand_signed(lost))


func _tick_gunner(m: Crew, dt: float, car: CarBody, car_y: float, dist: float, damage_scale: float) -> void:
	if m.burst_left <= 0:
		if m.cooldown > 0.0 or dist > GUN_RANGE:
			return
		m.burst_left = GUN_BURST
		m.burst_timer = 0.0
	m.burst_timer -= dt
	if m.burst_timer > 0.0:
		return
	m.burst_timer = GUN_BURST_STEP
	m.burst_left -= 1
	if m.burst_left <= 0:
		m.cooldown = DevTuning.train_gun_cooldown * randf_range(0.85, 1.2) * (1.6 if m.blind else 1.0)
	if _shots.size() >= MAX_SHOTS:
		return
	var flight := clampf(dist / SHOT_SPEED, 0.05, 1.0)
	var aim := _aim_point(m, car, flight * 0.9, 0.0)
	var yaw := atan2(aim.x - m.x, aim.y - m.z) + SimMath.rand_signed(GUN_BLIND_SPREAD if m.blind else GUN_SPREAD)
	var reach := maxf(4.0, sqrt((aim.x - m.x) * (aim.x - m.x) + (aim.y - m.z) * (aim.y - m.z)))
	var s := Shot.new()
	var muzzle_y := m.y + 0.75
	s.x = m.x + sin(yaw) * 1.6
	s.y = muzzle_y
	s.z = m.z + cos(yaw) * 1.6
	s.vx = sin(yaw) * SHOT_SPEED
	s.vz = cos(yaw) * SHOT_SPEED
	s.vy = (car_y - muzzle_y) / (reach / SHOT_SPEED)
	s.life = SHOT_LIFE
	s.damage = DevTuning.train_gun_damage * damage_scale
	_shots.append(s)
	m.aim = yaw
	m.anim = 1.0
	if on_sound.is_valid():
		on_sound.call("shot", m.x, m.z, 1.0)


func _throw_molotov(m: Crew, car: CarBody, damage_scale: float) -> void:
	m.cooldown = DevTuning.train_molotov_cooldown * randf_range(0.85, 1.2) * (1.5 if m.blind else 1.0)
	if _molotovs.size() >= MAX_MOLOTOVS:
		return
	var dx := car.x - m.x
	var dz := car.z - m.z
	var flight := clampf(sqrt(dx * dx + dz * dz) / MOLOTOV_SPEED, 0.7, 1.5)
	var aim := _aim_point(m, car, flight * 0.85, 1.5)
	var b := Molotov.new()
	b.x = m.x
	b.y = m.y + 1.9
	b.z = m.z
	b.vx = (aim.x - b.x) / flight
	b.vz = (aim.y - b.z) / flight
	b.vy = (DesertTerrain.ground_height(aim.x, aim.y) - b.y) / flight + 0.5 * MOLOTOV_GRAVITY * flight
	b.spin = randf() * TAU
	b.trail = _molotov_trails.acquire(b.x, b.y, b.z)
	b.damage = DevTuning.train_fire_damage * damage_scale
	_molotovs.append(b)
	m.aim = atan2(b.vx, b.vz)
	m.anim = 1.0
	if on_sound.is_valid():
		on_sound.call("throw", m.x, m.z, 1.0)


# Lobs a molotov from a point at a spot on the ground. The train's own
# throwers use _throw_molotov; this is for anyone else (molotov bikers).
func lob_molotov(x: float, y: float, z: float, aim_x: float, aim_z: float, damage: float) -> void:
	if _molotovs.size() >= MAX_MOLOTOVS:
		return
	var dx := aim_x - x
	var dz := aim_z - z
	var flight := clampf(sqrt(dx * dx + dz * dz) / MOLOTOV_SPEED, 0.55, 1.4)
	var b := Molotov.new()
	b.x = x
	b.y = y
	b.z = z
	b.vx = dx / flight
	b.vz = dz / flight
	b.vy = (DesertTerrain.ground_height(aim_x, aim_z) - y) / flight + 0.5 * MOLOTOV_GRAVITY * flight
	b.spin = randf() * TAU
	b.trail = _molotov_trails.acquire(b.x, b.y, b.z)
	b.damage = damage
	_molotovs.append(b)
	if on_sound.is_valid():
		on_sound.call("throw", x, z, 1.0)


func _throw_wrench(m: Crew, car: CarBody, car_y: float, damage_scale: float) -> void:
	m.cooldown = DevTuning.train_wrench_cooldown * randf_range(0.85, 1.25) * (1.5 if m.blind else 1.0)
	if not on_throw_wrench.is_valid():
		return
	var dx := car.x - m.x
	var dz := car.z - m.z
	var flight := clampf(sqrt(dx * dx + dz * dz) / WRENCH_SPEED, 0.12, 0.9)
	var aim := _aim_point(m, car, flight * 0.92, 0.0)
	var yaw := atan2(aim.x - m.x, aim.y - m.z)
	if m.blind:
		yaw += SimMath.rand_signed(WRENCH_BLIND_SPREAD)
	var reach := maxf(1.0, sqrt((aim.x - m.x) * (aim.x - m.x) + (aim.y - m.z) * (aim.y - m.z)))
	var hand_y := m.y + 1.8
	var horizontal := (reach / flight) * (1.0 + 0.12 * flight)
	on_throw_wrench.call(
		m.x, hand_y, m.z,
		sin(yaw) * horizontal,
		(car_y - hand_y) / flight + 0.5 * GibSystem.GRAVITY * flight,
		cos(yaw) * horizontal,
		yaw,
		DevTuning.train_wrench_damage * damage_scale,
		null,
	)
	m.aim = yaw
	m.anim = 1.0
	if on_sound.is_valid():
		on_sound.call("throw", m.x, m.z, 0.7)


func _update_shots(dt: float, car: CarBody, smoke: SmokeSystem) -> void:
	if _shots.is_empty():
		return
	var car_y := DesertTerrain.ground_height(car.x, car.z) + 1.0
	for i in range(_shots.size() - 1, -1, -1):
		var s := _shots[i]
		s.life -= dt
		s.x += s.vx * dt
		s.y += s.vy * dt
		s.z += s.vz * dt
		var spent := s.life <= 0.0
		if not spent:
			var dx := s.x - car.x
			var dz := s.z - car.z
			if dx * dx + dz * dz < SHOT_HIT_RADIUS * SHOT_HIT_RADIUS and absf(s.y - car_y) < 1.7:
				spent = true
				if on_player_hit.is_valid():
					on_player_hit.call(s.damage, "shot", s.x, s.z)
			elif s.y < DesertTerrain.ground_height(s.x, s.z) + 0.1:
				spent = true
				smoke.emit(SmokeSystem.PUFF_DUST, s.x, s.y + 0.2, s.z, s.vx * 0.05, 1.4, s.vz * 0.05, 0.3, 0.9, 0.4, 0.5, 0.2)
		if spent:
			_shots[i] = _shots[_shots.size() - 1]
			_shots.pop_back()


func _update_molotovs(dt: float, smoke: SmokeSystem) -> void:
	for i in range(_molotovs.size() - 1, -1, -1):
		var b := _molotovs[i]
		b.vy -= MOLOTOV_GRAVITY * dt
		b.x += b.vx * dt
		b.y += b.vy * dt
		b.z += b.vz * dt
		b.spin += dt * 11.0
		_molotov_trails.move(b.trail, b.x, b.y, b.z)
		var gnd := DesertTerrain.ground_height(b.x, b.z)
		if b.y > gnd + 0.2:
			continue
		_molotov_trails.release(b.trail)
		b.trail = null
		_molotovs[i] = _molotovs[_molotovs.size() - 1]
		_molotovs.pop_back()
		if on_petrol.is_valid() and on_petrol.call(b.x, b.z):
			continue # the biome has made something else of it
		if _fires.size() >= MAX_FIRES:
			_fires.pop_front()
		var f := Fire.new()
		f.x = b.x
		f.z = b.z
		f.life = FIRE_SECONDS
		f.acc = 6.0
		f.damage = b.damage
		_fires.append(f)
		# The player's own oil and frost smoke react too.
		smoke.trigger_heat_at(b.x, b.z, FIRE_RADIUS, true)
		if on_sound.is_valid():
			on_sound.call("molotov", b.x, b.z, 1.0)


func _update_fires(dt: float, car: CarBody, smoke: SmokeSystem) -> void:
	for i in range(_fires.size() - 1, -1, -1):
		var f := _fires[i]
		f.life -= dt
		if f.life <= 0.0:
			_fires.remove_at(i)
			continue
		var heat := SimMath.saturate(f.life / 0.8)
		f.acc += FIRE_PUFFS_PER_SECOND * heat * dt
		while f.acc >= 1.0:
			f.acc -= 1.0
			var a := randf() * TAU
			var r := sqrt(randf()) * FIRE_RADIUS
			var px := f.x + sin(a) * r
			var pz := f.z + cos(a) * r
			smoke.emit(
				SmokeSystem.PUFF_FIRE if randf() < 0.8 else SmokeSystem.PUFF_SOOT,
				px, DesertTerrain.ground_height(px, pz) + 0.3, pz,
				SimMath.rand_signed(0.8), randf_range(0.8, 2.4), SimMath.rand_signed(0.8),
				randf_range(0.55, 0.95), 1.3, randf_range(0.45, 0.8), 0.85, 2.2,
			)
		var dx := car.x - f.x
		var dz := car.z - f.z
		var reach := FIRE_RADIUS + 0.6
		if dx * dx + dz * dz < reach * reach and on_player_hit.is_valid():
			on_player_hit.call(f.damage, "fire", car.x, car.z)


func _burn_wreck(t: Train, c: TrainCar, dt: float, smoke: SmokeSystem) -> void:
	c.fx_timer -= dt
	if c.fx_timer > 0.0 or not SimMath.in_view(c.x, c.z, 12.0):
		return
	c.fx_timer = 0.09
	var fx := sin(c.heading)
	var fz := cos(c.heading)
	var along := SimMath.rand_signed(c.half * 0.8)
	smoke.emit(
		SmokeSystem.PUFF_FIRE if randf() < 0.4 else SmokeSystem.PUFF_SOOT,
		c.x + fx * along, c.y + c.roof * randf_range(0.5, 1.0), c.z + fz * along,
		fx * t.speed * 0.4 + SimMath.rand_signed(1.0), randf_range(2.0, 4.5), fz * t.speed * 0.4 + SimMath.rand_signed(1.0),
		randf_range(0.7, 1.2), 1.6, randf_range(0.8, 1.5), 0.85, 2.2,
	)


func _exhaust(t: Train, dt: float, car: CarBody, smoke: SmokeSystem) -> void:
	var loco := t.cars[0]
	var dx := loco.x - car.x
	var dz := loco.z - car.z
	if dx * dx + dz * dz > EXHAUST_RANGE * EXHAUST_RANGE:
		return
	t.exhaust_acc += (5.0 + absf(t.speed) * 0.35) * dt
	var fx := sin(loco.heading)
	var fz := cos(loco.heading)
	while t.exhaust_acc >= 1.0:
		t.exhaust_acc -= 1.0
		# Main stack up front, then the petrol exhausts along the boiler.
		var along := 4.6 if randf() < 0.6 else randf_range(-0.4, 2.2)
		var side := 0.0 if along > 4.0 else (1.4 if randf() < 0.5 else -1.4)
		var hot := randf() < 0.22
		smoke.emit(
			SmokeSystem.PUFF_FIRE if hot else SmokeSystem.PUFF_SOOT,
			loco.x + fx * along + fz * side, loco.y + (6.3 if side == 0.0 else 5.2), loco.z + fz * along - fx * side,
			fx * t.speed * 0.55 + SimMath.rand_signed(0.8), randf_range(3.0, 6.0), fz * t.speed * 0.55 + SimMath.rand_signed(0.8),
			randf_range(0.5, 0.9), 1.9, randf_range(0.5, 0.9) if hot else randf_range(1.4, 2.4), 0.85, 2.4,
		)


# --- collisions ------------------------------------------------------------

# Circle against one car's box. Fills the _c_* scratch fields and returns
# whether they overlap. _c_side is true when the contact is on a long side.
func _box_contact(c: TrainCar, px: float, pz: float, radius: float) -> bool:
	var fx := sin(c.heading)
	var fz := cos(c.heading)
	var dx := px - c.x
	var dz := pz - c.z
	var lf := dx * fx + dz * fz
	var lr := dx * fz - dz * fx
	if absf(lf) > c.half + radius or absf(lr) > HALF_WIDTH + radius:
		return false
	var cf := clampf(lf, -c.half, c.half)
	var cr := clampf(lr, -HALF_WIDTH, HALF_WIDTH)
	var nf := lf - cf
	var nr := lr - cr
	var dist_sq := nf * nf + nr * nr
	if dist_sq >= radius * radius:
		return false
	if dist_sq > 0.0001:
		var dist := sqrt(dist_sq)
		nf /= dist
		nr /= dist
		_c_pen = radius - dist
	else:
		# Centre inside the hull: leave by the nearer face.
		var pen_f := c.half - absf(lf)
		var pen_r := HALF_WIDTH - absf(lr)
		if pen_r <= pen_f:
			nf = 0.0
			nr = 1.0 if lr >= 0.0 else -1.0
			_c_pen = pen_r + radius
		else:
			nf = 1.0 if lf >= 0.0 else -1.0
			nr = 0.0
			_c_pen = pen_f + radius
	_c_nx = nf * fx + nr * fz
	_c_nz = nf * fz - nr * fx
	_c_lf = cf
	_c_side = absf(nr) > 0.7
	return true


# Pushes the player's car out of any train and bounces it. ram_scale multiplies
# the damage a weak point takes (ram plow, dash).
func collide_car(car: CarBody, radius: float, ram_scale: float, out: Hit) -> Hit:
	out.kind = HIT_NONE
	out.impact = 0.0
	if trains.is_empty():
		return out
	for t in trains:
		for c in t.cars:
			if not _box_contact(c, car.x, car.z, radius):
				continue
			car.x += _c_nx * _c_pen
			car.z += _c_nz * _c_pen
			var into := (car.vx - sin(c.heading) * t.speed) * _c_nx + (car.vz - cos(c.heading) * t.speed) * _c_nz
			if into >= 0.0:
				continue
			var impact := -into
			var weak := c.alive and t.state == ST_HUNTING and _c_side and absf(_c_lf - c.weak_f) < WEAK_HALF
			var bounce := WEAK_BOUNCE if weak else HULL_BOUNCE
			car.vx -= (1.0 + bounce) * into * _c_nx
			car.vz -= (1.0 + bounce) * into * _c_nz
			car.yaw_rate *= 0.7
			var hx := car.x - _c_nx * radius
			var hz := car.z - _c_nz * radius
			if impact > out.impact:
				out.kind = HIT_WEAK if weak else HIT_HULL
				out.impact = impact
				out.nx = _c_nx
				out.nz = _c_nz
				out.x = hx
				out.z = hz
			if t.state == ST_HUNTING and impact > WEAK_MIN_IMPACT and c.hit_cooldown <= 0.0:
				c.hit_cooldown = WEAK_HIT_COOLDOWN
				var ram_damage := (WEAK_RAM_BASE + impact * WEAK_RAM_PER_SPEED) * ram_scale * DevTuning.train_ram_damage_taken
				if weak:
					_hurt_weak(t, c, ram_damage, DMG_RAM, hx, hz, _c_nx, _c_nz)
				else:
					_hurt_train(t, ram_damage, c, DMG_RAM, hx, hz, _c_nx, _c_nz)
	return out


func _shove_enemies(t: Train, enemies: EnemySystem) -> void:
	if enemies.active.is_empty():
		return
	var pad := 12.0
	for e in enemies.active:
		if e.x < t.min_x - pad or e.x > t.max_x + pad or e.z < t.min_z - pad or e.z > t.max_z + pad:
			continue
		for c in t.cars:
			if not _box_contact(c, e.x, e.z, e.spec.radius):
				continue
			e.x += _c_nx * _c_pen
			e.z += _c_nz * _c_pen
			e.knock_x = _c_nx * ENEMY_SHOVE
			e.knock_z = _c_nz * ENEMY_SHOVE
			if absf(t.speed) > 5.0 and e.hit_cooldown <= 0.0:
				e.hit_cooldown = EnemySystem.HIT_COOLDOWN
				e.flinch = 1.0
				enemies.hurt(e, ENEMY_CRUSH)
			break


# Explosions (mines, grenades, rockets, ember blasts, shockwaves) deal
# amplified damage to any weak point they reach, and normal hull damage to
# other parts of the train.
func hurt_area(x: float, z: float, radius: float, damage: float, kind: int = DMG_BLAST) -> void:
	if trains.is_empty() or damage <= 0.0:
		return
	var reach := radius + HALF_WIDTH
	for t in trains:
		if t.state != ST_HUNTING:
			continue
		for c in t.cars:
			if c.alive:
				var dx := c.bar.x - x
				var dz := c.bar.z - z
				var d_sq := dx * dx + dz * dz
				if d_sq < reach * reach:
					var d := maxf(0.01, sqrt(d_sq))
					var nx := -dx / d
					var nz := -dz / d
					var hx := c.bar.x + nx * HALF_WIDTH
					var hz := c.bar.z + nz * HALF_WIDTH
					_hurt_weak(t, c, damage, kind, hx, hz, nx, nz)
					if t.state != ST_HUNTING:
						break
					continue
			if _box_contact(c, x, z, radius):
				var hx := x - _c_nx * maxf(0.0, radius - _c_pen)
				var hz := z - _c_nz * maxf(0.0, radius - _c_pen)
				_hurt_train(t, damage, c, kind, hx, hz, _c_nx, _c_nz)
				if t.state != ST_HUNTING:
					break


# Orbiting Saw Blades chew continuously into any train car or weak band they
# pass through, biting at TRAIN_SAW_COOLDOWN for rhythmic metallic feedback.
func hit_saws(saw_x: PackedFloat32Array, saw_z: PackedFloat32Array, saw_count: int, blade_radius: float, damage: float) -> void:
	if trains.is_empty() or saw_count <= 0 or damage <= 0.0:
		return
	var pad := 10.0 + blade_radius
	var tick_damage := damage * TRAIN_SAW_DAMAGE_SCALE
	for i in saw_count:
		var bx := saw_x[i]
		var bz := saw_z[i]
		for t in trains:
			if t.state != ST_HUNTING:
				continue
			if bx < t.min_x - pad or bx > t.max_x + pad or bz < t.min_z - pad or bz > t.max_z + pad:
				continue
			for c in t.cars:
				if c.saw_cooldown > 0.0:
					continue
				if not _box_contact(c, bx, bz, blade_radius):
					continue
				c.saw_cooldown = TRAIN_SAW_COOLDOWN
				var hx := bx - _c_nx * maxf(0.0, blade_radius - _c_pen)
				var hz := bz - _c_nz * maxf(0.0, blade_radius - _c_pen)
				if c.alive and absf(_c_lf - c.weak_f) < WEAK_HALF + WEAK_HIT_PAD:
					_hurt_weak(t, c, tick_damage, DMG_SAW, hx, hz, _c_nx, _c_nz)
				else:
					_hurt_train(t, tick_damage, c, DMG_SAW, hx, hz, _c_nx, _c_nz)
				if t.state != ST_HUNTING:
					break


# Continuous cone damage (Flamethrower, Afterburner) roasts train cars and weak
# points inside the arc, batching continuous hits into rhythmic damage pulses.
func hurt_cone(
	ox: float,
	oz: float,
	aim_angle: float,
	half_arc: float,
	max_range: float,
	damage: float,
	kind: int = DMG_FIRE,
) -> void:
	if trains.is_empty() or damage <= 0.0:
		return
	var pad := max_range + 10.0
	for t in trains:
		if t.state != ST_HUNTING:
			continue
		if ox < t.min_x - pad or ox > t.max_x + pad or oz < t.min_z - pad or oz > t.max_z + pad:
			continue
		for c in t.cars:
			var tx := c.bar.x if c.alive else c.x
			var tz := c.bar.z if c.alive else c.z
			var dx := tx - ox
			var dz := tz - oz
			var target_r := (WEAK_HALF if c.alive else c.half * 0.65) + HALF_WIDTH * 0.5
			var reach := max_range + target_r
			var dist_sq := dx * dx + dz * dz
			if dist_sq > reach * reach:
				continue
			var dist := sqrt(dist_sq)
			var in_cone := dist < 2.6 + HALF_WIDTH
			if not in_cone:
				var bearing := atan2(dx, dz)
				var span := half_arc + atan2(target_r, maxf(1.0, dist))
				in_cone = absf(SimMath.wrap_angle(bearing - aim_angle)) <= span
			if not in_cone:
				continue
			var falloff := lerpf(1.0, 0.72, SimMath.saturate(dist / maxf(1.0, max_range)))
			var dmg := damage * falloff
			var d := maxf(0.01, dist)
			var nx := -dx / d
			var nz := -dz / d
			var hx := tx + nx * HALF_WIDTH
			var hz := tz + nz * HALF_WIDTH
			if c.alive:
				_hurt_weak(t, c, dmg, kind, hx, hz, nx, nz)
			else:
				_hurt_train(t, dmg, c, kind, hx, hz, nx, nz)
			if t.state != ST_HUNTING:
				break


# Finds the closest hunting train car (aiming at its weak band while alive)
# within `max_range`, optionally skipping cars already struck by a discharge.
func find_nearest_car(x: float, z: float, max_range: float, exclude_cars: Array = NO_EXCLUSIONS) -> Dictionary:
	if trains.is_empty():
		return NO_HIT
	var best_t: Train = null
	var best_c: TrainCar = null
	var best_x := 0.0
	var best_y := 0.0
	var best_z := 0.0
	var best_sq := INF
	var pad := max_range + 12.0
	for t in trains:
		if t.state != ST_HUNTING:
			continue
		if x < t.min_x - pad or x > t.max_x + pad or z < t.min_z - pad or z > t.max_z + pad:
			continue
		for c in t.cars:
			if not exclude_cars.is_empty() and exclude_cars.has(c):
				continue
			var tx := c.bar.x if c.alive else c.x
			var tz := c.bar.z if c.alive else c.z
			var dx := tx - x
			var dz := tz - z
			var reach := max_range + HALF_WIDTH + 0.6
			var d_sq := dx * dx + dz * dz
			if d_sq > reach * reach or d_sq >= best_sq:
				continue
			best_sq = d_sq
			best_t = t
			best_c = c
			best_x = tx
			best_y = c.y + c.roof * 0.62
			best_z = tz
	if best_c == null:
		return NO_HIT
	return {
		"train": best_t,
		"car": best_c,
		"x": best_x,
		"y": best_y,
		"z": best_z,
		"dist_sq": best_sq,
		"alive": best_c.alive,
	}


# Direct strike against a specific train car (Static Coil arcs, Tankbuster direct hits).
func strike_car(t: Train, c: TrainCar, damage: float, kind: int, hx: float = NAN, hz: float = NAN) -> void:
	if t == null or c == null or t.state != ST_HUNTING or damage <= 0.0:
		return
	var tx := c.bar.x if c.alive else c.x
	var tz := c.bar.z if c.alive else c.z
	var px := tx if is_nan(hx) else hx
	var pz := tz if is_nan(hz) else hz
	var dx := px - tx
	var dz := pz - tz
	var d := sqrt(dx * dx + dz * dz)
	var nx := dx / d if d > 0.01 else cos(c.heading)
	var nz := dz / d if d > 0.01 else -sin(c.heading)
	if c.alive:
		_hurt_weak(t, c, damage, kind, px, pz, nx, nz)
	else:
		_hurt_train(t, damage, c, kind, px, pz, nx, nz)


# Checks if a moving projectile (e.g. Seeker Rocket) contacts any hunting train car.
func check_projectile_hit(x: float, z: float, radius: float) -> Dictionary:
	if trains.is_empty():
		return NO_HIT
	var pad := 10.0 + radius
	for t in trains:
		if t.state != ST_HUNTING:
			continue
		if x < t.min_x - pad or x > t.max_x + pad or z < t.min_z - pad or z > t.max_z + pad:
			continue
		for c in t.cars:
			if _box_contact(c, x, z, radius):
				return {
					"train": t,
					"car": c,
					"weak": c.alive and absf(_c_lf - c.weak_f) < WEAK_HALF + WEAK_HIT_PAD,
				}
	return NO_HIT


# The player's bullets stop at any train; hits on a live weak band deal
# amplified damage, and hits anywhere else still chip at overall train health.
func absorb_bullets(bullets_or_fast: Variant) -> void:
	if trains.is_empty():
		return
	var pad := 10.0
	if bullets_or_fast is FastCombat:
		var fc: FastCombat = bullets_or_fast
		var cnt := fc.get_bullet_count()
		for i in range(cnt - 1, -1, -1):
			var bx := fc.get_bullet_x(i)
			var bz := fc.get_bullet_z(i)
			var hit := false
			for t in trains:
				if t.state != ST_HUNTING:
					continue
				if bx < t.min_x - pad or bx > t.max_x + pad or bz < t.min_z - pad or bz > t.max_z + pad:
					continue
				for c in t.cars:
					if not _box_contact(c, bx, bz, 0.35):
						continue
					var bdmg := fc.get_bullet_damage(i)
					if c.alive and absf(_c_lf - c.weak_f) < WEAK_HALF + WEAK_HIT_PAD:
						_hurt_weak(t, c, bdmg, DMG_BULLET, bx, bz, _c_nx, _c_nz)
					else:
						_hurt_train(t, bdmg, c, DMG_BULLET, bx, bz, _c_nx, _c_nz)
					fc.remove_bullet(i)
					hit = true
					break
				if hit:
					break
		return
	var bullets: Array = bullets_or_fast
	if bullets.is_empty():
		return
	for i in range(bullets.size() - 1, -1, -1):
		var b: Combat.Bullet = bullets[i]
		var hit := false
		for t in trains:
			if t.state != ST_HUNTING:
				continue
			if b.x < t.min_x - pad or b.x > t.max_x + pad or b.z < t.min_z - pad or b.z > t.max_z + pad:
				continue
			for c in t.cars:
				if not _box_contact(c, b.x, b.z, 0.35):
					continue
				if c.alive and absf(_c_lf - c.weak_f) < WEAK_HALF + WEAK_HIT_PAD:
					_hurt_weak(t, c, b.damage, DMG_BULLET, b.x, b.z, _c_nx, _c_nz)
				else:
					_hurt_train(t, b.damage, c, DMG_BULLET, b.x, b.z, _c_nx, _c_nz)
				bullets[i] = bullets[bullets.size() - 1]
				bullets.pop_back()
				hit = true
				break
			if hit:
				break


# Exact 2D OBB-vs-OBB overlap test between two train cars in the XZ plane.
static func _cars_overlap(a: TrainCar, b: TrainCar) -> bool:
	var dx := b.x - a.x
	var dz := b.z - a.z
	var reach := a.half + b.half + HALF_WIDTH * 2.0
	if dx * dx + dz * dz > reach * reach:
		return false
	var fax := sin(a.heading)
	var faz := cos(a.heading)
	var rax := faz
	var raz := -fax
	var fbx := sin(b.heading)
	var fbz := cos(b.heading)
	var rbx := fbz
	var rbz := -fbx
	var ff := absf(fax * fbx + faz * fbz)
	var fr := absf(fax * rbx + faz * rbz)
	var rf := absf(rax * fbx + raz * fbz)
	var rr := absf(rax * rbx + raz * rbz)
	if absf(dx * fax + dz * faz) > a.half + b.half * ff + HALF_WIDTH * fr:
		return false
	if absf(dx * rax + dz * raz) > HALF_WIDTH + b.half * rf + HALF_WIDTH * rr:
		return false
	if absf(dx * fbx + dz * fbz) > b.half + a.half * ff + HALF_WIDTH * rf:
		return false
	if absf(dx * rbx + dz * rbz) > HALF_WIDTH + a.half * fr + HALF_WIDTH * rr:
		return false
	return true


# Checks every pair of active trains for a crossing collision. When two trains
# ram into each other, both are wrecked and chain-detonate completely.
func _collide_trains() -> void:
	var pad := 10.0
	var count := trains.size()
	for i in count:
		var a := trains[i]
		for j in range(i + 1, count):
			var b := trains[j]
			if a.state == ST_DYING and b.state == ST_DYING:
				continue
			if a.max_x + pad < b.min_x or b.max_x + pad < a.min_x or a.max_z + pad < b.min_z or b.max_z + pad < a.min_z:
				continue
			var collided := false
			for ca in a.cars:
				for cb in b.cars:
					if _cars_overlap(ca, cb):
						_crash_trains(a, ca, b, cb)
						collided = true
						break
				if collided:
					break


func _crash_trains(a: Train, ca: TrainCar, b: Train, cb: TrainCar) -> void:
	if ca.alive:
		_destroy_car(a, ca)
	if cb.alive:
		_destroy_car(b, cb)
	if on_sound.is_valid():
		on_sound.call("crash", (ca.x + cb.x) * 0.5, (ca.z + cb.z) * 0.5, 1.0)
	for t: Train in [a, b]:
		t.hp = 0.0
		if t.bar != null:
			t.bar.hp = 0.0
		if t.state != ST_DYING:
			t.state = ST_DYING
			t.death_timer = DEATH_STEP
			t.death_index = 0
			t.threat = null
		t.speed *= 0.12
		t.accel = 0.0
	_rebuild_hud_lists()


func _hurt_weak(
	t: Train,
	c: TrainCar,
	damage: float,
	kind: int = DMG_BLAST,
	hx: float = NAN,
	hz: float = NAN,
	nx: float = 0.0,
	nz: float = 0.0,
) -> void:
	if t.state != ST_HUNTING or damage <= 0.0:
		return
	if not c.alive:
		_hurt_train(t, damage, c, kind, hx, hz, nx, nz)
		return
	var px := c.bar.x if is_nan(hx) else hx
	var pz := c.bar.z if is_nan(hz) else hz
	var weak_dealt := minf(c.weak_hp, damage)
	var spillover := damage - weak_dealt
	c.weak_hp -= weak_dealt
	c.bar.hp = maxf(0.0, c.weak_hp)
	c.bar.flinch = 1.0
	if kind == DMG_FIRE:
		c.fire_accum += damage
		c.fire_hx = px
		c.fire_hz = pz
		c.fire_nx = nx
		c.fire_nz = nz
		c.fire_is_weak = true
		if c.weak_blink_time <= 0.0:
			c.weak_blink_phase = 0.0
		c.weak_blink_time = maxf(c.weak_blink_time, 0.22)
		c.flash_mode = 0.0
	else:
		_trigger_hit_feedback(t, c, damage, true, kind, px, pz, nx, nz)
	if c.weak_hp <= 0.0:
		_destroy_car(t, c)
	_hurt_train(t, weak_dealt * t.weak_damage_mult + spillover)


func _hurt_train(
	t: Train,
	damage: float,
	c: TrainCar = null,
	kind: int = DMG_BLAST,
	hx: float = NAN,
	hz: float = NAN,
	nx: float = 0.0,
	nz: float = 0.0,
) -> void:
	if t.state != ST_HUNTING or damage <= 0.0:
		return
	t.hp = maxf(0.0, t.hp - damage)
	if t.bar != null:
		t.bar.hp = t.hp
		t.bar.flinch = 1.0
	if c != null:
		var px := c.x if is_nan(hx) else hx
		var pz := c.z if is_nan(hz) else hz
		if kind == DMG_FIRE:
			c.fire_accum += damage
			c.fire_hx = px
			c.fire_hz = pz
			c.fire_nx = nx
			c.fire_nz = nz
			c.fire_is_weak = false
			if c.hull_blink_time <= 0.0:
				c.hull_blink_phase = 0.0
			c.hull_blink_time = maxf(c.hull_blink_time, 0.20)
			c.flash_mode = 0.0
		else:
			_trigger_hit_feedback(t, c, damage, false, kind, px, pz, nx, nz)
	if t.hp <= 0.0:
		_kill_train(t)


func _trigger_hit_feedback(
	_t: Train,
	c: TrainCar,
	damage: float,
	is_weak: bool,
	kind: int,
	hx: float,
	hz: float,
	nx: float,
	nz: float,
) -> void:
	var weight := SimMath.saturate(damage / 28.0)
	match kind:
		DMG_SHOCK:
			c.flash_mode = 1.0
		DMG_FIRE:
			c.flash_mode = 0.0
		_:
			c.flash_mode = 0.5

	var blink_dur := 0.24
	match kind:
		DMG_BULLET:
			blink_dur = 0.18
		DMG_SAW:
			blink_dur = 0.26
		DMG_FIRE:
			blink_dur = 0.24
		DMG_SHOCK:
			blink_dur = 0.34
		DMG_RAM, DMG_BLAST:
			blink_dur = 0.36

	if is_weak:
		if c.weak_blink_time <= 0.0:
			c.weak_blink_phase = 0.0
		c.weak_blink_time = maxf(c.weak_blink_time, blink_dur)
		c.weak_flash = 1.0
		c.weak_pop = maxf(c.weak_pop, lerpf(0.20, 0.42, weight))
		c.hull_flash = maxf(c.hull_flash, lerpf(0.38, 0.72, weight))
		c.jolt = maxf(c.jolt, lerpf(0.45, 1.0, weight))
	else:
		if c.hull_blink_time <= 0.0:
			c.hull_blink_phase = 0.0
		c.hull_blink_time = maxf(c.hull_blink_time, blink_dur * 0.8)
		c.hull_flash = maxf(c.hull_flash, lerpf(0.50, 0.88, weight))
		c.jolt = maxf(c.jolt, lerpf(0.28, 0.78, weight))

	# Directional chassis roll recoil away from the struck flank.
	var fx := sin(c.heading)
	var fz := cos(c.heading)
	var rx := fz
	var rz := -fx
	var side_push := nx * rx + nz * rz
	if absf(side_push) < 0.15:
		side_push = signf((hx - c.x) * rx + (hz - c.z) * rz)
	var kick_strength := lerpf(0.45, 1.65, weight) * (1.25 if is_weak else 0.75)
	if kind == DMG_BULLET or kind == DMG_FIRE:
		kick_strength *= 0.45
	elif kind == DMG_SAW:
		kick_strength *= 0.65
	c.roll_vel += side_push * kick_strength

	# Startle crew on top of the struck car.
	for m in c.crew:
		if m.state == CREW_FIGHTING:
			m.anim = maxf(m.anim, 0.35 + weight * 0.35)

	if on_damaged.is_valid():
		var hy := c.y + c.roof * (0.45 if is_weak else 0.55)
		var hurt_frac := 1.0 - c.weak_hp / maxf(1.0, c.weak_max)
		on_damaged.call(c, is_weak, kind, damage, hx, hy, hz, nx, nz, hurt_frac)


func _kill_train(t: Train) -> void:
	if t.state == ST_DYING:
		return
	t.hp = 0.0
	if t.bar != null:
		t.bar.hp = 0.0
	t.state = ST_DYING
	t.death_timer = DEATH_STEP
	t.death_index = 0
	t.threat = null
	_rebuild_hud_lists()


func _destroy_car(t: Train, c: TrainCar) -> void:
	c.alive = false
	c.weak_hp = 0.0
	c.bar.hp = 0.0
	c.weak_blink_time = 0.0
	c.fire_accum = 0.0
	c.hull_flash = 1.0
	c.jolt = 1.0
	if on_car_destroyed.is_valid():
		on_car_destroyed.call(c, c.kind == "loco", t.speed)
	for m in c.crew:
		m.hp = 0.0
		m.bar.hp = 0.0


# Advances a dying train's chain detonation; returns true when the train is finished.
func _blow_next_car(t: Train, gibs: GibSystem) -> bool:
	while t.death_index < t.cars.size():
		var c := t.cars[t.death_index]
		t.death_index += 1
		if c.alive:
			_destroy_car(t, c)
			return false
		elif on_sound.is_valid():
			on_sound.call("molotov", c.x, c.z, 1.0)
			return false
	# Every car has gone up: the hulks break apart.
	var loco := t.cars[0]
	for c in t.cars:
		gibs.burst("rig", c.x, c.z, c.heading, sin(c.heading) * t.speed, cos(c.heading) * t.speed, 0.0, 0.0, 1.5, true)
	var lx := loco.x
	var lz := loco.z
	if on_train_destroyed.is_valid():
		on_train_destroyed.call(lx, lz)
	return true


# --- drawing ---------------------------------------------------------------

func render(time_s: float) -> void:
	if _prewarm_active:
		return
	for batch: SimMath.InstanceBatch in _car_batches.values():
		batch.begin()
	_weak_batch.begin()
	_crew_batch.begin()
	_turret_batch.begin()
	_empty_turret_batch.begin()
	var charred := Color(0.3, 0.26, 0.24)
	for t in trains:
		for c in t.cars:
			if not SimMath.in_view(c.x, c.z, c.half + 12.0):
				continue
			var batch: SimMath.InstanceBatch = _car_batches[c.kind]
			var fx := sin(c.heading)
			var fz := cos(c.heading)
			var hurt := 1.0 - c.weak_hp / maxf(1.0, c.weak_max)

			# Chassis recoil: directional spring roll + high-frequency rattle on impact.
			var rattle := c.jolt * 0.045 * sin(time_s * 68.0 + c.offset * 1.7)
			var car_roll := c.roll_kick + rattle
			var punch := c.jolt * 0.024
			var car_sx := 1.0 + punch + rattle * 0.35
			var car_sy := 1.0 - punch * 0.55
			var car_sz := 1.0 + punch * 0.45

			var hull_flash := c.hull_flash
			var hull_trough := 0.0
			if c.hull_blink_time > 0.0:
				var frac := fposmod(c.hull_blink_phase, 1.0)
				if frac < 0.52:
					hull_flash = maxf(hull_flash, 0.72)
				else:
					hull_flash = 0.0
					hull_trough = 0.85
			elif c.weak_blink_time > 0.0:
				var wfrac := fposmod(c.weak_blink_phase, 1.0)
				if wfrac < 0.52:
					hull_flash = maxf(hull_flash, 0.36)
			var scorch := 0.55 if not c.alive else (hurt * hurt * 0.45)

			batch.push(c.x, c.y, c.z, c.heading, c.pitch, car_roll, car_sx, car_sy, car_sz)
			batch.tint(Color.WHITE if c.alive else charred)
			batch.set_custom(Color(hull_flash, c.flash_mode, hull_trough, scorch))

			if not c.alive:
				continue

			# Weak band: idle warm pulse when untouched, switching to an unmistakable
			# high-contrast strobe blink (white-hot HDR peak <-> deep crimson trough)
			# with synchronized outward scale pop while actively taking damage.
			var pulse := 0.5 + 0.5 * sin(time_s * lerpf(5.0, 16.0, hurt))
			var weak_sx := 1.0
			var weak_sz := 1.0
			var weak_col: Color
			var sil_custom: Color
			if c.weak_blink_time > 0.0:
				var bfrac := fposmod(c.weak_blink_phase, 1.0)
				var blink_on := bfrac < 0.52
				if blink_on:
					var hot_col := Color(1.05, 1.85, 2.25) if c.flash_mode > 0.75 else Color(1.85, 1.78, 1.48)
					weak_col = hot_col
					var pop := 0.14 + c.weak_pop * 0.38
					weak_sx = 1.0 + pop
					weak_sz = 1.0 + pop * 0.65
					sil_custom = Color(1.0, c.flash_mode, 0.0, pulse)
				else:
					weak_col = Color(0.36, 0.04, 0.02)
					weak_sx = 0.98
					weak_sz = 0.98
					sil_custom = Color(0.0, c.flash_mode, 1.0, pulse)
			else:
				var idle_t := maxf(pulse * 0.75, c.weak_flash)
				weak_col = Color(1.0, 0.42, 0.08).lerp(Color(1.0, 0.92, 0.45), idle_t)
				if c.weak_pop > 0.01:
					weak_sx = 1.0 + c.weak_pop * 0.32
					weak_sz = 1.0 + c.weak_pop * 0.20
				sil_custom = Color(c.weak_flash, c.flash_mode, 0.0, pulse)

			var weak_rattle := c.jolt * 0.06 * sin(time_s * 76.0 + c.offset * 2.3)
			_weak_batch.push(
				c.x + fx * c.weak_f, c.y, c.z + fz * c.weak_f,
				c.heading, c.pitch, car_roll + weak_rattle,
				weak_sx, c.roof, weak_sz,
			)
			_weak_batch.tint(weak_col)
			_weak_batch.set_custom(sil_custom)

			for m in c.crew:
				if m.role == ROLE_GUN:
					# The turret stays put; only its gunner comes and goes.
					if m.state == CREW_FIGHTING:
						_turret_batch.push(m.x, m.y, m.z, m.aim, -0.12 * m.anim, 0.0, 1.0, 1.0, 1.0)
					else:
						_empty_turret_batch.push(m.x, m.y, m.z, m.aim, 0.0, 0.0, 1.0, 1.0, 1.0)
				elif m.state != CREW_DOWN:
					var cough := 0.35 if m.choking else 0.0
					var rise := m.timer / CREW_CLIMB_SECONDS if m.state == CREW_CLIMBING else 0.0
					_crew_batch.push(m.x, m.y - rise * rise * CREW_CLIMB_DROP, m.z, m.aim, 0.5 * m.anim + cough + 0.5 * rise, 0.0, 1.3, 1.3, 1.3)
					_crew_batch.tint(Color(1.0, 0.72, 0.45) if m.role == ROLE_MOLOTOV else Color.WHITE)
	for batch: SimMath.InstanceBatch in _car_batches.values():
		batch.commit()
	_weak_batch.commit()
	_crew_batch.commit()
	_turret_batch.commit()
	_empty_turret_batch.commit()

	_shot_batch.begin()
	for s in _shots:
		_shot_batch.push(s.x, s.y, s.z, atan2(s.vx, s.vz), 0.0, 0.0, 1.4, 1.4, 1.4)
	_shot_batch.commit()
	_molotov_batch.begin()
	for b in _molotovs:
		_molotov_batch.push(b.x, b.y, b.z, b.spin, b.spin * 0.7, 0.0, 1.7, 1.7, 1.7)
	_molotov_batch.commit()

	_shell_batch.begin()
	for i in MAX_SHELLS:
		var blast_ring := _target_rings[i * 2]
		var closing_ring := _target_rings[i * 2 + 1]
		if i >= _shells.size():
			blast_ring.visible = false
			closing_ring.visible = false
			continue
		var shell := _shells[i]
		var ground := DesertTerrain.ground_height(shell.x, shell.z)
		var u := SimMath.saturate(shell.left / DevTuning.train_artillery_warn_seconds) # 1 just fired, 0 landing
		# Flashes faster as the shell comes in.
		var flash := 0.5 + 0.5 * sin(time_s * lerpf(34.0, 10.0, u))
		var at := Vector3(shell.x, ground + 0.45, -shell.z)
		blast_ring.visible = true
		blast_ring.position = at
		blast_ring.scale = Vector3(DevTuning.train_artillery_radius, 0.6, DevTuning.train_artillery_radius)
		_target_mats[i * 2].albedo_color = Color(1.0, 0.16 + 0.3 * flash, 0.08, 0.85)
		var closing := DevTuning.train_artillery_radius * lerpf(1.0, ARTILLERY_CLOSING_SCALE, u)
		closing_ring.visible = true
		closing_ring.position = at
		closing_ring.scale = Vector3(closing, 0.6, closing)
		_target_mats[i * 2 + 1].albedo_color = Color(1.0, 0.85, 0.3, lerpf(0.95, 0.35, u))
		if shell.state == SHELL_FALLING:
			_shell_batch.push(shell.x, shell.height(ground), shell.z, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0)
	_shell_batch.commit()


# --- models ----------------------------------------------------------------
# Car models sit with their origin on the rail head, +z toward the front.

static func _rail_wheels(kit: ModelKit, z: float, diameter: float, hub: Color) -> void:
	for side: float in [-1.0, 1.0]:
		kit.cylinder(diameter, diameter, 0.34, 10, Vector3(side * 1.05, diameter * 0.5, z), Palette.RAIDER_BLACK, Models.WHEEL_AXIS)
		kit.cylinder(diameter * 0.5, diameter * 0.5, 0.4, 8, Vector3(side * 1.05, diameter * 0.5, z), hub, Models.WHEEL_AXIS)


static func _wagon_base(kit: ModelKit, length: float) -> void:
	kit.box(Vector3(2.7, 0.45, length), Vector3(0.0, 1.1, 0.0), Palette.RAIDER_BLACK)
	kit.box(Vector3(0.5, 0.4, 0.9), Vector3(0.0, 1.0, length * 0.5 + 0.3), Palette.METAL_DARK)
	kit.box(Vector3(0.5, 0.4, 0.9), Vector3(0.0, 1.0, -length * 0.5 - 0.3), Palette.METAL_DARK)
	for z: float in [length * 0.5 - 1.2, length * 0.5 - 2.4, -length * 0.5 + 1.2, -length * 0.5 + 2.4]:
		_rail_wheels(kit, z, 1.0, Palette.RUST)


static func _build_models() -> Dictionary:
	var kit := ModelKit.new()
	var half_pi := PI * 0.5
	var lengthwise := Vector3(half_pi, 0.0, 0.0)

	# Locomotive: steam-engine silhouette (boiler, stack, cab, cowcatcher)
	# dressed as a petrol burner: drum tanks, a row of exhaust stacks, spikes.
	kit.box(Vector3(2.7, 0.55, 14.2), Vector3(0.0, 1.15, 0.0), Palette.RAIDER_BLACK)
	for z: float in [2.9, 0.9, -1.1]:
		_rail_wheels(kit, z, 1.8, Palette.RAIDER_RED)
	_rail_wheels(kit, 5.0, 1.0, Palette.RUST)
	_rail_wheels(kit, 6.1, 1.0, Palette.RUST)
	_rail_wheels(kit, -4.6, 1.1, Palette.RUST)
	_rail_wheels(kit, -6.0, 1.1, Palette.RUST)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 0.2, 4.6), Vector3(side * 1.3, 0.75, 0.9), Palette.METAL)
		kit.box(Vector3(0.5, 0.7, 1.5), Vector3(side * 1.25, 1.15, 4.9), Palette.METAL_DARK)
		# Petrol exhaust stacks along the boiler.
		for z: float in [2.2, 1.1, 0.0]:
			kit.cylinder(0.3, 0.3, 2.6, 6, Vector3(side * 1.4, 4.0, z), Palette.METAL, Vector3(0.0, 0.0, side * -0.12))
		kit.box(Vector3(0.12, 0.9, 1.3), Vector3(side * 1.45, 3.3, -3.9), Palette.GLASS)
	kit \
		.cylinder(2.5, 2.5, 7.6, 12, Vector3(0.0, 2.85, 2.0), Palette.RUST, lengthwise) \
		.cylinder(2.64, 2.64, 0.4, 12, Vector3(0.0, 2.85, 4.2), Palette.RUST_DARK, lengthwise) \
		.cylinder(2.64, 2.64, 0.4, 12, Vector3(0.0, 2.85, 2.0), Palette.RAIDER_YELLOW, lengthwise) \
		.cylinder(2.64, 2.64, 0.4, 12, Vector3(0.0, 2.85, -0.2), Palette.RUST_DARK, lengthwise) \
		.cylinder(2.7, 2.7, 0.7, 12, Vector3(0.0, 2.85, 6.0), Palette.METAL_DARK, lengthwise) \
		.blob(0.62, Vector3(0.0, 2.85, 6.5), Palette.RAIDER_BONE, Vector3.ONE, 0.08) \
		.cylinder(1.5, 0.9, 2.4, 9, Vector3(0.0, 5.1, 4.6), Palette.METAL_DARK) \
		.cylinder(1.7, 1.7, 0.3, 9, Vector3(0.0, 6.2, 4.6), Palette.RAIDER_RED) \
		.blob(0.75, Vector3(0.0, 4.2, 1.6), Palette.RAIDER_YELLOW, Vector3(1.0, 0.8, 1.0), 0.05) \
		.box(Vector3(2.9, 2.7, 3.0), Vector3(0.0, 2.9, -3.9), Palette.RAIDER_RED) \
		.box(Vector3(3.2, 0.22, 3.5), Vector3(0.0, 4.34, -3.9), Palette.RAIDER_BLACK) \
		.box(Vector3(2.7, 1.9, 1.9), Vector3(0.0, 2.35, -6.3), Palette.RUST_DARK) \
		.cylinder(1.0, 1.0, 2.4, 8, Vector3(0.0, 3.6, -6.3), Palette.TEAL_DARK, Vector3(0.0, 0.0, half_pi)) \
		.box(Vector3(2.5, 1.7, 0.2), Vector3(0.95, 1.0, 7.6), Palette.METAL, Vector3(0.3, 0.6, 0.0)) \
		.box(Vector3(2.5, 1.7, 0.2), Vector3(-0.95, 1.0, 7.6), Palette.METAL, Vector3(0.3, -0.6, 0.0)) \
		.box(Vector3(0.1, 2.2, 0.1), Vector3(1.3, 5.4, -5.2), Palette.METAL_DARK) \
		.box(Vector3(0.06, 0.8, 1.4), Vector3(1.3, 6.1, -5.95), Palette.RAIDER_YELLOW)
	for x: float in [-0.8, 0.0, 0.8]:
		kit.cylinder(0.0, 0.22, 1.0, 5, Vector3(x, 0.9, 8.3 - absf(x) * 0.6), Palette.RAIDER_BONE, lengthwise)
	for z: float in [3.2, 1.2, -0.8]:
		kit.cylinder(0.0, 0.3, 0.8, 5, Vector3(0.0, 4.45, z + 0.4), Palette.RAIDER_BONE)
	var loco := kit.build()

	# Tanker: petrol tank with a catwalk for the bottle throwers.
	_wagon_base(kit, 9.4)
	kit \
		.cylinder(2.6, 2.6, 8.4, 12, Vector3(0.0, 2.65, 0.0), Palette.RAIDER_BLACK, lengthwise) \
		.cylinder(2.74, 2.74, 0.5, 12, Vector3(0.0, 2.65, 3.2), Palette.RAIDER_YELLOW, lengthwise) \
		.cylinder(2.74, 2.74, 0.5, 12, Vector3(0.0, 2.65, -3.2), Palette.RAIDER_YELLOW, lengthwise) \
		.box(Vector3(1.5, 0.14, 8.0), Vector3(0.0, 4.05, 0.0), Palette.METAL) \
		.cylinder(0.9, 0.9, 0.5, 8, Vector3(0.0, 4.2, 0.0), Palette.RAIDER_RED) \
		.box(Vector3(2.5, 0.9, 0.5), Vector3(0.0, 1.75, 4.3), Palette.RUST_DARK) \
		.box(Vector3(2.5, 0.9, 0.5), Vector3(0.0, 1.75, -4.3), Palette.RUST_DARK)
	for z: float in [3.8, 1.3, -1.3, -3.8]:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.08, 0.9, 0.08), Vector3(side * 0.72, 4.55, z), Palette.METAL_DARK)
	var tanker := kit.build()

	# Gun car: armoured boxcar with two turret rings on the roof.
	_wagon_base(kit, 9.4)
	kit \
		.box(Vector3(2.9, 2.5, 8.8), Vector3(0.0, 2.55, 0.0), Palette.RUST_DARK) \
		.box(Vector3(3.0, 1.1, 3.2), Vector3(0.0, 2.2, 2.6), Palette.METAL, Vector3(0.0, 0.0, 0.03)) \
		.box(Vector3(3.0, 1.3, 2.6), Vector3(0.0, 2.9, -2.7), Palette.RUST, Vector3(0.0, 0.0, -0.03)) \
		.box(Vector3(3.04, 0.3, 8.8), Vector3(0.0, 1.55, 0.0), Palette.RAIDER_YELLOW) \
		.box(Vector3(3.0, 0.16, 9.0), Vector3(0.0, 3.85, 0.0), Palette.RAIDER_BLACK) \
		.cylinder(2.0, 2.2, 0.4, 10, Vector3(0.0, 3.95, 2.9), Palette.METAL_DARK) \
		.cylinder(2.0, 2.2, 0.4, 10, Vector3(0.0, 3.95, -2.9), Palette.METAL_DARK)
	for z: float in [3.9, -3.9]:
		for side: float in [-1.0, 1.0]:
			kit.cylinder(0.0, 0.2, 0.7, 5, Vector3(side * 1.75, 2.9, z), Palette.RAIDER_BONE, Vector3(0.0, 0.0, -side * half_pi))
	var guncar := kit.build()

	# Flatbed: open deck with scrap barricades for the throwers.
	_wagon_base(kit, 9.4)
	kit \
		.box(Vector3(2.9, 0.25, 9.2), Vector3(0.0, 1.42, 0.0), Palette.DEAD_WOOD) \
		.box(Vector3(0.2, 1.0, 2.6), Vector3(1.4, 2.0, 3.0), Palette.RUST, Vector3(0.0, 0.0, 0.08)) \
		.box(Vector3(0.2, 0.8, 2.2), Vector3(-1.4, 1.9, 3.2), Palette.METAL, Vector3(0.0, 0.0, -0.06)) \
		.box(Vector3(0.2, 0.9, 2.4), Vector3(1.4, 1.95, -3.1), Palette.METAL, Vector3(0.0, 0.0, 0.05)) \
		.box(Vector3(0.2, 1.1, 2.8), Vector3(-1.4, 2.05, -2.9), Palette.RUST_LIGHT, Vector3(0.0, 0.0, -0.08)) \
		.box(Vector3(1.2, 1.0, 1.2), Vector3(-0.6, 2.05, 1.9), Palette.RUST_LIGHT, Vector3(0.0, 0.4, 0.0)) \
		.cylinder(0.8, 0.8, 1.1, 8, Vector3(0.75, 2.1, -4.0), Palette.RAIDER_RED) \
		.cylinder(0.8, 0.8, 1.1, 8, Vector3(-0.2, 2.1, -4.1), Palette.TEAL) \
		.cylinder(0.8, 0.8, 1.1, 8, Vector3(0.8, 2.1, 4.1), Palette.RAIDER_RED)
	var flatbed := kit.build()

	# Caboose: red war wagon with a lookout cupola and a rear fighting platform.
	_wagon_base(kit, 9.4)
	kit \
		.box(Vector3(2.8, 2.3, 6.4), Vector3(0.0, 2.45, -1.4), Palette.RAIDER_RED) \
		.box(Vector3(3.1, 0.2, 6.9), Vector3(0.0, 3.7, -1.4), Palette.RAIDER_BLACK) \
		.box(Vector3(1.9, 0.75, 2.0), Vector3(0.0, 4.15, -1.6), Palette.RUST_DARK) \
		.box(Vector3(2.86, 0.7, 1.2), Vector3(0.0, 2.7, -3.0), Palette.GLASS) \
		.box(Vector3(2.86, 0.3, 6.4), Vector3(0.0, 1.55, -1.4), Palette.RAIDER_YELLOW) \
		.box(Vector3(2.9, 0.2, 2.8), Vector3(0.0, 1.42, 3.3), Palette.DEAD_WOOD) \
		.box(Vector3(0.14, 0.9, 2.6), Vector3(1.4, 1.95, 3.3), Palette.METAL) \
		.box(Vector3(0.14, 0.9, 2.6), Vector3(-1.4, 1.95, 3.3), Palette.METAL) \
		.box(Vector3(0.1, 2.6, 0.1), Vector3(1.2, 5.0, -4.3), Palette.METAL_DARK) \
		.box(Vector3(0.06, 0.8, 1.4), Vector3(1.2, 5.9, -5.05), Palette.RAIDER_YELLOW)
	var caboose := kit.build()

	# Weak band, one unit tall so the instance's y scale sets the roof height:
	# an arch over the hull with fuel drums hung low on both flanks.
	kit \
		.box(Vector3(3.5, 0.08, 1.5), Vector3(0.0, 1.02, 0.0), Color(1.0, 1.0, 1.0)) \
		.box(Vector3(0.3, 0.76, 1.5), Vector3(1.66, 0.62, 0.0), Color(1.0, 1.0, 1.0)) \
		.box(Vector3(0.3, 0.76, 1.5), Vector3(-1.66, 0.62, 0.0), Color(1.0, 1.0, 1.0)) \
		.box(Vector3(0.9, 0.24, 3.4), Vector3(1.85, 0.36, 0.0), Color(1.0, 0.85, 0.7)) \
		.box(Vector3(0.9, 0.24, 3.4), Vector3(-1.85, 0.36, 0.0), Color(1.0, 0.85, 0.7))
	var weak := kit.build()

	# Thrower: stands with one arm cocked back.
	kit \
		.box(Vector3(0.42, 0.8, 0.3), Vector3(0.0, 0.4, 0.0), Palette.RUST_DARK) \
		.box(Vector3(0.52, 0.7, 0.34), Vector3(0.0, 1.15, 0.0), Palette.RAIDER_BLACK) \
		.blob(0.22, Vector3(0.0, 1.72, 0.04), Palette.RAIDER_BONE, Vector3.ONE, 0.05) \
		.box(Vector3(0.14, 0.14, 0.75), Vector3(0.34, 1.62, -0.1), Palette.RAIDER_BLACK, Vector3(0.9, 0.0, 0.0)) \
		.box(Vector3(0.2, 0.2, 0.3), Vector3(0.34, 1.95, -0.3), Palette.RAIDER_BONE) \
		.box(Vector3(0.14, 0.14, 0.6), Vector3(-0.34, 1.25, 0.25), Palette.RAIDER_BLACK)
	var crew := kit.build()

	# Twin-barrel turret with its gunner tucked behind the shield.
	kit \
		.cylinder(1.5, 1.7, 0.5, 9, Vector3(0.0, 0.25, 0.0), Palette.METAL_DARK) \
		.box(Vector3(1.5, 1.0, 0.2), Vector3(0.0, 0.9, 0.6), Palette.RUST, Vector3(-0.2, 0.0, 0.0)) \
		.box(Vector3(0.18, 0.18, 2.0), Vector3(0.24, 0.8, 1.5), Palette.METAL) \
		.box(Vector3(0.18, 0.18, 2.0), Vector3(-0.24, 0.8, 1.5), Palette.METAL) \
		.box(Vector3(0.5, 0.6, 0.34), Vector3(0.0, 0.8, -0.1), Palette.RAIDER_BLACK) \
		.blob(0.22, Vector3(0.0, 1.3, -0.08), Palette.RAIDER_BONE, Vector3.ONE, 0.05)
	var turret := kit.build()

	# The same turret with nobody at it.
	kit \
		.cylinder(1.5, 1.7, 0.5, 9, Vector3(0.0, 0.25, 0.0), Palette.METAL_DARK) \
		.box(Vector3(1.5, 1.0, 0.2), Vector3(0.0, 0.9, 0.6), Palette.RUST, Vector3(-0.2, 0.0, 0.0)) \
		.box(Vector3(0.18, 0.18, 2.0), Vector3(0.24, 0.8, 1.5), Palette.METAL) \
		.box(Vector3(0.18, 0.18, 2.0), Vector3(-0.24, 0.8, 1.5), Palette.METAL)
	var turret_empty := kit.build()

	# Molotov: bottle with a burning rag.
	kit \
		.cylinder(0.22, 0.3, 0.5, 6, Vector3(0.0, 0.0, 0.0), Color(0.35, 0.75, 0.6)) \
		.cylinder(0.12, 0.2, 0.22, 6, Vector3(0.0, 0.34, 0.0), Color(0.35, 0.75, 0.6)) \
		.blob(0.24, Vector3(0.0, 0.6, 0.0), Color(1.0, 0.75, 0.25), Vector3(1.0, 1.4, 1.0), 0.25, 3)
	var molotov := kit.build()

	return {
		"loco": loco,
		"tanker": tanker,
		"guncar": guncar,
		"flatbed": flatbed,
		"caboose": caboose,
		"weak": weak,
		"crew": crew,
		"turret": turret,
		"turret_empty": turret_empty,
		"shell": kit.cylinder(0.0, 0.45, 1.0, 6, Vector3(0.0, 0.5, 0.0), Color(0.2, 0.18, 0.16)).cylinder(0.45, 0.45, 1.6, 6, Vector3(0.0, 1.8, 0.0), Color(0.2, 0.18, 0.16)).cylinder(0.3, 0.05, 7.0, 6, Vector3(0.0, 6.1, 0.0), Color(1.0, 0.7, 0.25)).build(),
		"molotov": molotov,
	}
