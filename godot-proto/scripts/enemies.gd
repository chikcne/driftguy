class_name EnemySystem
extends Node3D

# The raiders: all 5 vehicle archetypes and the molotov bike, rider animations,
# smoke damage/blindness/compounds, skidding wrecks, enemy-enemy bumping and
# ramming, and the Spawner that fields them minute by minute. The monsters
# that join from the 12 minute mark (MonsterSystem) are enemies here too, so
# every weapon works on them; they only steer and draw themselves.

const MAX_ENEMIES := 200
# Off-screen enemies and wrecks are not drawn. The War Rig reaches 5.4 m from
# its centre and vehicles stand up to ~4 m tall, throwing ~0.93 m of shadow
# per metre of height.
const ENEMY_VIEW_PAD := 10.0
const SMOKE_THRESHOLD := 0.2
const SMOKE_FULL_DENSITY := 3.0
const SMOKE_DENSITY_CAP := 2.5
const KIND_SHARE_THRESHOLD := 0.25
const ASH_LINGER := 0.5
const EMBER_LINGER := 1.2
const TOXIC_LINGER := 3.0
const VAPOR_LINGER := 2.4
const COOLANT_LINGER := 1.6
const COOLANT_SEIZE_BUILDUP := 1.4
const FERRO_LINGER := 2.8
const BRIMSTONE_LINGER := 2.8
const RESIN_LINGER := 2.0
const PHOSPHORUS_FX_INTERVAL := 0.25
const STEAM_DPS := 14.0
const OIL_THRESHOLD := 0.14
const OIL_LINGER := 1.15
const OIL_SLIP_RISE := 8.5
const OIL_SLIP_FADE := 2.4
const OIL_MAX_SPIN := 5.6
const OIL_ACCEL_LOSS := 0.58
const OIL_SIDE_KICK := 11.5
const OIL_NO_AKIRA := 0.25
const OIL_SLIDE_ABORT := 0.35
const BURN_LINGER := 2.0
const FLASHOVER_COOLDOWN := 1.5
const BURN_FX_INTERVAL := 0.16
const HIT_COOLDOWN := 0.45
const BLINDED_SPEED_FACTOR := 0.72
const BLINDED_LINGER := 0.25
const NET_HOLD_DRAG := 14.0
const DUST_INTERVAL := 0.3
const DUST_VISIBLE_RANGE := 75.0
const STIR_RATE := 1.6

# Directional collision faces
const FACE_FRONT := 0
const FACE_SIDE := 1
const FACE_REAR := 2

# Enemy lifecycle (Enemy.life): which list an enemy is in, and why.
#
#   ACTIVE --hp gone while clear-sighted, or a monster--> GONE (blows up on the spot)
#   ACTIVE --hp gone while smoke-blinded--> WRECK --fuse spent, or a hard crash--> GONE
#   BURROWED --a sandworm breaches--> ACTIVE --it dives again--> BURROWED
#   ACTIVE --a scarab runs out of ground to cover--> GONE (it digs in; no kill, no scrap)
#
# ACTIVE enemies are in `active` and WRECK ones in `wrecks`; sweep_dead() and
# _update_wrecks() are the only places that move them. A BURROWED sandworm is
# in MonsterSystem.burrowed, out of reach of every weapon; MonsterSystem alone
# moves it in and out of `active`, and digs the scarabs in. A GONE enemy is in
# no list, but the spawner's waves and threats still hold it and check `life`.
const LIFE_ACTIVE := 0
const LIFE_WRECK := 1
const LIFE_GONE := 2
const LIFE_BURROWED := 3

# Maneuver AI (Enemy.ai_state, with ai_timer counting seconds in the state).
#
#   SETUP --lined up, or waited long enough--> CHARGE --passed the player, or timed out--> RECOVER --clear, or timed out--> SETUP
#
# Every transition goes through _enter_ai(), which restarts the timer. Two come
# from outside the steering code and both lead to RECOVER: a damaging collision
# with the player, and a biker letting go of a pipe.
const AI_SETUP := 0
const AI_CHARGE := 1
const AI_RECOVER := 2

# Biker pipe throw (Enemy.pipe_state, with pipe_timer counting the state down).
#
#   IDLE --in range while charging, reloaded--> WINDUP --PIPE_WINDUP_SECONDS--> FOLLOW --PIPE_FOLLOW_SECONDS--> IDLE
#
# IDLE includes the reload: pipe_cooldown runs from the throw, no windup starts
# until it is spent, and the rider draws the next pipe PIPE_REDRAW_SECONDS
# before that. Heavy smoke (BLIND_NO_THROW) or an Akira slide drops the arm
# back to IDLE at once.
const PIPE_IDLE := 0
const PIPE_WINDUP := 1
const PIPE_FOLLOW := 2
const PIPE_REDRAW_SECONDS := 0.45

# Which side a raider is passing an obstacle on (Enemy.avoid_state, with
# avoid_timer counting the commitment down and avoid_side holding the side).
#
#   FREE --obstacle seen ahead, or a wall struck--> COMMITTED --avoid_timer spent--> FREE
#
# Every commitment goes through _commit_avoid() and every tick through
# _tick_avoid(). While COMMITTED the raider is steered round obstacles on
# avoid_side (a fresh sighting may pick the other side, a wall contact keeps
# the one it has) and a biker will not start an Akira slide. avoid_side is
# only meaningful while COMMITTED: a clear-sighted raider zeroes it once
# FREE, a smoke-blinded one leaves the old side behind, and an Akira slide
# reads it as its preferred side either way.
const AVOID_FREE := 0
const AVOID_COMMITTED := 1
const AVOID_SIGHT_SECONDS := 0.65 # commitment from seeing an obstacle ahead
const AVOID_CONTACT_SECONDS := 0.75 # commitment from scraping along one

# Biker Akira slide (Enemy.akira_state, with akira_timer counting it down).
#
#   OFF --sharp turn at speed, cooldown spent, path clear--> SLIDING --timer spent--> OFF
#
# Every early exit goes through end_akira_slide(): an obstacle ahead or struck,
# too much smoke or reel, too little speed, a collision with the player, being
# recycled, or being wrecked. While SLIDING the slide steers the bike in place
# of the maneuver AI (ai_timer keeps running, so a maneuver can time out the
# moment the slide ends) and both hands are on the bars, which holds the pipe
# throw in PIPE_IDLE. The bike whips broadside until AKIRA_EXIT_AT of the way
# through, then straightens and throttles out; the lean, dust and sparks start
# to fade at AKIRA_FX_FADE_AT. akira_cooldown runs from the start of a slide.
const AKIRA_OFF := 0
const AKIRA_SLIDING := 1
const AKIRA_EXIT_AT := 0.78
const AKIRA_EXIT_SPAN := 0.22
const AKIRA_FX_FADE_AT := 0.80
const AKIRA_FX_FADE_SPAN := 0.20

# Smoke blindness. Enemy.blind (0..1) rises in smoke and fades outside it;
# these are the levels at which a raider's behaviour changes, mildest first.
const BLIND_WILD_THROW := 0.25 # A thrown pipe goes wide instead of leading the player
const BLIND_NO_AKIRA := 0.35 # Will not start an Akira slide; skid marks turn heavy
const BLIND_SLIDE_UNSIGHTED := 0.45 # Stops watching for obstacles during a slide
const BLIND_SLIDE_ABORT := 0.6 # Abandons a slide in progress
const BLIND_NO_THROW := 0.65 # Covers its face: cannot wind up or throw
const BLIND_SIGHT_LOSS := 1.6 # sight = 1 - blind * this; below SIGHT_MIN obstacles go unseen
const SIGHT_MIN := 0.05
const SIGHT_SHARP := 0.5 # Sees well enough to swerve hard around an obstacle
# Reel (0..1) is the stagger from a knock; the same idea, for the Akira slide.
const REEL_NO_AKIRA := 0.25 # Also turns skid marks heavy
const REEL_SLIDE_ABORT := 0.4

# A warning of something on its way (Threat.stage): a war party, a boss, a
# scarab swarm, the first dromedary, every sandworm.
#
#   WARNING --countdown spent, pack released--> INBOUND --pack dead, or within THREAT_ARRIVAL_DISTANCE--> dropped
#
# The HUD blinks a countdown for WARNING and tracks the pack's distance for INBOUND.
const THREAT_WARNING := 0
const THREAT_INBOUND := 1

# Player OBB & momentum collision tuning
const PLAYER_HALF_LENGTH := 2.15
const PLAYER_PLOW_EXTRA_LENGTH := 0.22
const PLAYER_HALF_WIDTH := 0.92
const PLAYER_MASS := 1.0
const COLLISION_MIN_SPEED := 5.0
const COLLISION_DAMAGE_PER_SPEED := 0.40
const FACE_VULN_FRONT := 1.0
const FACE_VULN_SIDE := 1.5
const FACE_VULN_REAR := 1.15
const BIKE_LETHAL_CRASH_SPEED := 9.0
const ENEMY_SOLID_MIN_SPEED := 30.0 / 3.6 # 30 km/h -> 0%
const ENEMY_SOLID_MID_SPEED := 80.0 / 3.6 # 80 km/h -> 50% (40 -> 10%, 60 -> 30%)
const ENEMY_SOLID_KILL_SPEED := 120.0 / 3.6 # 120 km/h -> 100% (instant kill)
const ENEMY_SOLID_MID_FRAC := 0.50
const ENEMY_WALL_HIT_COOLDOWN := 0.35

# Biker swoop & smoke-obscured pipe throw tuning
const PIPE_WINDUP_SECONDS := 0.36
const PIPE_FOLLOW_SECONDS := 0.28
const PIPE_COOLDOWN_SECONDS := 1.7
const PIPE_RANGE_MIN := 2.6
const PIPE_RANGE_MAX := 15.5
const PIPE_PASS_OFFSET := 4.0
const PIPE_THROW_SPEED := 34.0
const PIPE_DAMAGE := 3.5
# Molotov bikes ("firebike") do not swoop in like the pipe bikers: they draw
# level MOLOTOV_BIKE_STANDOFF out on the car's flank, a little ahead of it, and
# lob a molotov into its path from there, less often than a biker throws.
# The fire burns for MOLOTOV_BIKE_DAMAGE a second. A torch on the back of the
# bike marks it out from the others.
const MOLOTOV_BIKE_STANDOFF := 15.0
const MOLOTOV_BIKE_AHEAD := 7.0
const MOLOTOV_BIKE_PEEL := 9.0 # further out again while the next bottle is lit
const MOLOTOV_BIKE_HOLD_SECONDS := 4.0 # longest it rides alongside without a throw
const MOLOTOV_BIKE_PEEL_SECONDS := 1.6
const MOLOTOV_BIKE_TORCH_INTERVAL := 0.2
const MOLOTOV_BIKE_RANGE_MIN := 6.0
const MOLOTOV_BIKE_RANGE_MAX := 24.0
const MOLOTOV_BIKE_COOLDOWN_SECONDS := 3.4
const MOLOTOV_BIKE_DAMAGE := 5.0
const MOLOTOV_BIKE_LEAD_SPEED := 22.0 # for guessing the flight time when leading the car
const MOLOTOV_BIKE_SPREAD := 1.6 # metres off the mark with a clear view
const MOLOTOV_BIKE_BLIND_SPREAD := 9.0 # and thrown through smoke
const PIPE_SMOKE_LOS_THRESHOLD := 0.25
const PIPE_CLEAR_SPREAD := 0.04
const PIPE_OBSCURED_SPREAD := 0.68
const BLAST_KNOCK := 11.0
const KNOCK_FADE := 5.0
const BLIND_RISE := 4.0
const BLIND_FADE := 1.3
const REEL_FADE := 1.1
const REEL_STEER_LOSS := 0.85
const SPIN_FADE := 2.5
const SWAY_RATE_MIN := 5.0
const SWAY_RATE_MAX := 7.5
const SWAY_ANGLE := 0.6
const SWAY_KICK := 16.0
const SWAY_GRIP_LOSS := 0.82
const SWAY_FISHTAIL := 0.17
const BIKE_SWAY_ROLL := 0.3
const CAR_SWAY_ROLL := 0.11
const RIDER_WIGGLE_ROLL := 0.3
const RIDER_WIGGLE_YAW := 0.38
const RIDER_RECOIL := -0.24
const ARM_GRIP_YAW := 0.1
const ARM_GRIP_PITCH := 0.48
const ARM_GRIP_LENGTH := 1.12
const ARM_COVER_YAW := -0.86
const ARM_COVER_PITCH := -0.5
const ARM_COVER_LENGTH := 0.75
const ARM_RUB := 0.09
const WRECK_SECONDS_SPREAD := 0.25
const WRECK_SPIN_UP := 6.0
const WRECK_VEER := 1.1
const WRECK_VEER_FADE := 1.6
const WRECK_ROLL_DRAG := 0.45
const WRECK_SLIDE_DRAG := 1.2
const WRECK_TILT_PER_SLIP := 0.035
const WRECK_TILT_MAX := 0.42
const WRECK_CRASH_SPEED := 7.0
const WRECK_FX_INTERVAL := 0.05
const WRECK_FUSE := 0.35
const WRECK_FLASH_COUNT := 3
const WRECK_FLASH_ON := 0.095
const WRECK_FLASH_OFF := 0.080
const WRECK_FLASH_PERIOD := WRECK_FLASH_ON + WRECK_FLASH_OFF
const WRECK_FLASH_TOTAL := WRECK_FLASH_COUNT * WRECK_FLASH_ON + (WRECK_FLASH_COUNT - 1) * WRECK_FLASH_OFF
const WRECK_FLASH_SCALE_POP := 0.14
const BIKE_LAY_ANGLE := 1.38
const BIKE_LAY_RATE := 8.0
const BIKE_SPIN_FADE := 3.2
const BIKE_SLIDE_DRAG := 1.5
const BUMP_COOLDOWN := 0.5
const BUMP_DAMAGE := 0.3
const BUMP_SHOVE := 5.0
const BUMP_SPIN := 5.0

# Enemy drift tracks
const TRACK_VISIBLE_RANGE := 95.0
const ENEMY_TRACK_SLIP_SPEED := 3.0
const ENEMY_TRACK_SLIP_RATIO := 0.14
const ENEMY_TRACK_HEAVY_SLIP := 6.5

# Biker Akira slide tuning
const AKIRA_MIN_SPEED := 14.5
const AKIRA_MIN_TURN_ERR := 1.05
const AKIRA_VISIBLE_RANGE := 55.0
const AKIRA_DURATION_MIN := 0.72
const AKIRA_DURATION_MAX := 1.02
const AKIRA_COOLDOWN_MIN := 2.6
const AKIRA_COOLDOWN_MAX := 4.4
const AKIRA_SLIP_ANGLE := 1.42
const AKIRA_WHIP_RATE := 11.5
const AKIRA_ARC_RATE := 0.72
const AKIRA_BRAKE_DRAG := 2.05
const AKIRA_LEAN_ANGLE := 0.92
const AKIRA_DUST_INTERVAL := 0.045
const AKIRA_SPARK_INTERVAL := 0.065
const AKIRA_ABORT_SPEED := 4.5

# Broadphase grid over `active`, so separation, wreck bumps, bullets, mines and
# grenades look only at nearby enemies instead of every enemy. The 512 m window
# is centred on the player; anything beyond it lands in the border cells and is
# still found. Queries widen by GRID_SLACK because enemies get nudged a little
# between a rebuild and the lookups that follow it.
const GRID_CELL := 4.0
const GRID_SPAN := 128
const GRID_HALF := 64
const GRID_SLACK := 2.0


class EnemySpec:
	extends RefCounted
	var kind: String
	var id: String # key in `specs`, the spawn table and the model batches; the kind unless it is a variant
	var molotov := false # a bike that lobs molotovs instead of pipes
	var monster := false # steered and drawn by MonsterSystem; never skids out as a wreck
	var fragile := false # wrecked outright by any real collision with the car (bikes, scarabs)
	var recycles := true # brought back to the spawn ring when the car leaves it far behind
	var anchored := false # rooted to the spot: a collision moves the car, not this (a surfaced sandworm)
	var hit_scale := 1.0 # scales what a collision with it does to the car
	var radius: float
	var hp: float
	var speed: float
	var accel: float
	var turn: float
	var grip: float
	var damage: float
	var scrap: float
	var half_length: float
	var half_width: float
	var height: float
	var mass: float
	var sway: float
	var wreck_seconds: float
	var wreck_spin: float
	var front_armor: float
	var side_armor: float
	var rear_armor: float
	var front_bonus: float
	var side_bonus: float
	var rear_bonus: float
	var ram_arc: float

	func _init(
		p_kind: String, p_radius: float, p_hp: float, p_speed: float, p_accel: float,
		p_turn: float, p_grip: float, p_damage: float, p_scrap: float, p_hl: float,
		p_hw: float, p_mass: float, p_sway: float, p_wsec: float, p_wspin: float,
		p_front_armor: float = 0.0, p_side_armor: float = 0.0, p_rear_armor: float = 0.0,
		p_front_bonus: float = 0.0, p_side_bonus: float = 0.0, p_rear_bonus: float = 0.0,
		p_ram_arc: float = 14.0, p_height: float = 1.8,
	) -> void:
		kind = p_kind
		id = p_kind
		radius = p_radius
		hp = p_hp
		speed = p_speed
		accel = p_accel
		turn = p_turn
		grip = p_grip
		damage = p_damage
		scrap = p_scrap
		half_length = p_hl
		half_width = p_hw
		height = p_height
		mass = p_mass
		sway = p_sway
		wreck_seconds = p_wsec
		wreck_spin = p_wspin
		front_armor = p_front_armor
		side_armor = p_side_armor
		rear_armor = p_rear_armor
		front_bonus = p_front_bonus
		side_bonus = p_side_bonus
		rear_bonus = p_rear_bonus
		ram_arc = p_ram_arc

	func armor_for_face(face: int) -> float:
		match face:
			FACE_FRONT: return front_armor
			FACE_SIDE: return side_armor
			_: return rear_armor

	func bonus_for_face(face: int) -> float:
		match face:
			FACE_FRONT: return front_bonus
			FACE_SIDE: return side_bonus
			_: return rear_bonus


class Enemy:
	extends RefCounted
	var spec: EnemySpec
	var x: float = 0.0
	var z: float = 0.0
	var bar_lift: float = 0.0 # extra height of the health bar (War Train crew ride high)
	var heading: float = 0.0
	var vx: float = 0.0
	var vz: float = 0.0
	var hp: float = 10.0
	var max_hp: float = 10.0
	var life: int = LIFE_ACTIVE
	var hit_cooldown: float = 0.0
	var blind_timer: float = 0.0
	var slow_timer: float = 0.0
	var ember_timer: float = 0.0
	var toxic_timer: float = 0.0
	var vapor_timer: float = 0.0
	var static_charge: float = 0.0
	var chill_timer: float = 0.0
	var chill_buildup: float = 0.0
	var seize_timer: float = 0.0
	var ferro_timer: float = 0.0
	var brimstone_timer: float = 0.0
	var phosphorus_timer: float = 0.0
	var phosphorus_fx_timer: float = 0.0
	var resin_timer: float = 0.0
	var mix_timer: float = 0.0
	var mix_drag: float = 0.0
	var mix_vuln: float = 0.0
	var mix_sway: float = 0.0
	var black_ice_timer: float = 0.0
	var pitch_timer: float = 0.0
	var oil_timer: float = 0.0
	var oil_slip: float = 0.0
	var oil_spin_dir: float = 1.0
	var burn_timer: float = 0.0
	var burn_fx_timer: float = 0.0
	var net_timer: float = 0.0
	var saw_cooldown: float = 0.0 # until a saw blade can cut this raider again
	var flash_cooldown: float = 0.0 # until this raider can flash over again
	var flinch: float = 0.0
	var dust_timer: float = 0.0
	var flank: float = 0.0
	var knock_x: float = 0.0
	var knock_z: float = 0.0
	var blind: float = 0.0
	var reel: float = 0.0
	var spin: float = 0.0
	var sway_phase: float = 0.0
	var sway_rate: float = 6.0
	var bump_cooldown: float = 0.0
	var wall_hit_cooldown: float = 0.0
	var wreck: float = 0.0
	var wreck_age: float = 0.0
	var wreck_side: float = 1.0
	var tilt: float = 0.0
	var fx_timer: float = 0.0
	var ai_state: int = AI_SETUP
	var ai_timer: float = 0.0
	var ai_side: float = 1.0
	var avoid_state: int = AVOID_FREE
	var avoid_side: float = 0.0
	var avoid_timer: float = 0.0
	var pipe_state: int = PIPE_IDLE
	var pipe_timer: float = 0.0
	var pipe_cooldown: float = 0.0
	var pipe_side: float = 1.0
	var akira_state: int = AKIRA_OFF
	var akira_timer: float = 0.0
	var akira_duration: float = 0.85
	var akira_dir: float = 1.0
	var akira_blend: float = 0.0
	var akira_cooldown: float = 0.0
	var akira_dust_timer: float = 0.0
	var akira_spark_timer: float = 0.0
	var track_heads: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var track_times: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var track_intensities: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var track_active: PackedByteArray = PackedByteArray([0, 0, 0, 0])
	var track_any: bool = false # some slot in track_active may be set
	# Obstacle avoidance is re-run on alternate frames (avoid_phase picks
	# which) and its answer reused in between, as an offset from the goal.
	var avoid_phase: int = 0
	var avoid_cached: bool = false
	var avoid_hit: bool = false
	var avoid_delta: float = 0.0
	var avoid_speed: float = 1.0
	var avoid_bias: float = 0.0
	var torch_timer: float = 0.0 # a molotov bike's next torch flame
	# Monsters only (MonsterSystem): what it is doing, the clock for that, the
	# wait before its next attack, the spot it is attacking or rooted to, how
	# far it has risen or reared (0..1), and its gait.
	var mon_state: int = 0
	var mon_timer: float = 0.0
	var mon_cooldown: float = 0.0
	var mon_x: float = 0.0
	var mon_z: float = 0.0
	var mon_anim: float = 0.0
	var mon_phase: float = 0.0


class Threat:
	extends RefCounted
	var kind: String # a key of Spawner.THREATS
	var stage: int = THREAT_WARNING
	var bearing: float
	var countdown: float
	var distance: float
	var size: int
	var members: Array[Enemy] = []


class Spawner:
	extends RefCounted
	const SPAWN_RING_MIN := 115.0
	const SPAWN_RING_MAX := 140.0
	const RECYCLE_DISTANCE := 215.0
	const FIELD_MAX := MAX_ENEMIES - 20 # waves stop here; packs, swarms and monsters may fill the rest
	const WAVE_FIRST_DELAY := 0.6
	const WAVE_INTERVAL_START := 5.8
	const WAVE_INTERVAL_MIN := 3.2
	const WAVE_INTERVAL_RAMP := 360.0
	const WAVE_BURST_DURATION := 1.6
	const WAVE_MIN_STEP := 0.06
	const WAVE_MAX_STEP := 0.28
	const WAVE_TWO_SIDE_SHARE := 0.75
	const WAVE_STRAGGLER_CHANCE := 0.1
	const WAVE_MIN_SHIFT := 0.7
	const WAVE_FAR_START := 110.0
	const WAVE_FAR_FULL := 170.0
	const WAVE_FAR_SPEEDUP := 3.5
	const STRAY_INTERVAL_MIN := 7.0
	const STRAY_INTERVAL_MAX := 13.0
	const WAR_PARTY_INTERVAL := 65.0
	const WAR_PARTY_WARNING := 4.0
	const WAR_PARTY_SPREAD := 0.22
	const FIRE_PARTY_TIME := 150.0 # every third war party from here is molotov bikes
	const PURSUIT_TIME := 420.0 # and another third are interceptor packs from here
	const BOSS_FIRST_TIME := 180.0
	const BOSS_INTERVAL := 165.0
	const BOSS_WARNING := 6.0
	const THREAT_ARRIVAL_DISTANCE := 42.0
	const AHEAD_BIAS := 0.55
	const HP_GROWTH_SECONDS := 190.0
	const DAMAGE_GROWTH_SECONDS := 540.0
	# The 12 minute mark. Everything monstrous is timed from here: dromedaries
	# and sandworms join the specials, scarab swarms start crossing, and every
	# other boss is an Elder Worm instead of a War Rig.
	const MONSTER_TIME := 720.0
	const QUOTA_WARNING := 4.0
	const QUOTA_CHECK_SECONDS := 0.5 # the head-counts are only taken this often
	const SWARM_FIRST_TIME := MONSTER_TIME + 45.0
	const SWARM_INTERVAL := 70.0
	const SWARM_WARNING := 3.5
	const SWARM_SIZE_MIN := 14
	const SWARM_SIZE_MAX := 28
	const SWARM_GROWTH_SECONDS := 30.0 # one more scarab for each of these past SWARM_FIRST_TIME
	const SWARM_DISTANCE := 95.0
	const SWARM_FILE := 4 # scarabs abreast
	const SWARM_GAP_ACROSS := 2.6
	const SWARM_GAP_ALONG := 3.4
	const SWARM_ETA_MAX := 6.0

	# Corner sectors span two adjacent sides plus the corner between them (e.g. bottom, bottom-left, left).
	const CORNER_SECTORS := [
		[PI * 0.25, PI * 0.25],
		[PI * 0.75, PI * 0.25],
		[-PI * 0.75, PI * 0.25],
		[-PI * 0.25, PI * 0.25],
	]

	# Single-side sectors focus a wave onto one edge of the screen.
	const SIDE_SECTORS := [
		[0.0, 0.42],
		[PI * 0.5, 0.42],
		[PI, 0.42],
		[-PI * 0.5, 0.42],
	]

	# The run, one row a minute, the way Vampire Survivors lays a stage out:
	# [field, roster]. `field` is how many enemies the waves work to keep alive
	# at the start of that minute, sliding to the next row's by its end; the
	# roster is what those waves are made of, as [kind, weight]. A roster holds
	# one to four kinds and they rotate, rather than every kind unlocked so far
	# piling in together. The field dips whenever something tougher arrives
	# (heavies at 5:00 and 9:00, the monsters at 12:00) and surges on fodder in
	# between. Past the last row the final WAVES_LOOP rows repeat.
	const WAVES := [
		[3, [["bike", 1.0]]],
		[12, [["bike", 4.0], ["buggy", 1.0]]],
		[22, [["bike", 3.0], ["buggy", 2.0]]],
		[34, [["bike", 2.0], ["buggy", 3.0]]],
		[46, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0]]],
		[44, [["buggy", 3.0], ["truck", 2.0]]],
		[66, [["bike", 5.0], ["buggy", 1.0]]],
		[80, [["bike", 3.0], ["interceptor", 2.0]]],
		[96, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 1.0]]],
		[84, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
		[124, [["bike", 6.0], ["buggy", 2.0]]],
		[146, [["bike", 3.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
		[100, [["bike", 3.0], ["buggy", 2.0]]],
		[116, [["bike", 3.0], ["interceptor", 2.0]]],
		[130, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0]]],
		[112, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
		[150, [["bike", 6.0], ["buggy", 2.0]]],
		[160, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0]]],
		[150, [["buggy", 3.0], ["truck", 2.0], ["interceptor", 1.0]]],
		[170, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
	]
	const WAVES_LOOP := 4

	# Specials are rationed, not rolled: each kind has a head-count that grows
	# over the run, and one more is sent whenever the field is short of it,
	# `respawn` seconds after the last. This keeps them a small, steady share of
	# the field whatever the waves are doing.
	# [kind, from, head-count at first, head-count when full, full at, respawn, warning ("" for none), warn every time]
	const QUOTAS := [
		["firebike", 150.0, 2, 8, 720.0, 5.0, "", false],
		["camel", MONSTER_TIME, 1, 4, 1080.0, 16.0, "herd", false],
		["worm", MONSTER_TIME + 20.0, 1, 3, 1200.0, 22.0, "worm", true],
	]

	# What each warning (Threat.kind) releases: [enemy kind, how far the pack spreads around its bearing].
	const THREATS := {
		"party": ["bike", WAR_PARTY_SPREAD],
		"fire": ["firebike", WAR_PARTY_SPREAD],
		"pursuit": ["interceptor", WAR_PARTY_SPREAD],
		"boss": ["rig", 0.0],
		"herd": ["camel", 0.12],
		"worm": ["worm", 0.0],
		"elder": ["elderworm", 0.0],
		"swarm": ["scarab", 0.0],
	}

	# When each thing is first met, for the debug clock's readout.
	const DEBUTS := [
		["Buggies", 60.0],
		["Molotov bikes", 150.0],
		["War Rig", BOSS_FIRST_TIME],
		["Trucks", 240.0],
		["Interceptors", 420.0],
		["Dromedaries", MONSTER_TIME],
		["Sandworms", MONSTER_TIME + 20.0],
		["Scarab swarms", SWARM_FIRST_TIME],
		["Elder Worm", 840.0],
	]

	# Wave machine (_wave_state).
	#
	#   WAITING --_wave_timer spent and the field is short--> BURSTING --every angle spawned--> WAITING
	#
	# WAITING runs faster the further the player has outrun the last wave, and a
	# wave that would be too small is put off for half a second and asked again.
	# BURSTING spawns one raider per _wave_step from the angles left in _wave_angles.
	const WAVE_WAITING := 0
	const WAVE_BURSTING := 1

	var threats: Array[Threat] = []
	var on_threat: Callable = Callable()
	var _wave_state := WAVE_WAITING
	var _wave_bearing := PI * 0.25
	var _wave_spread := PI * 0.25
	var _wave_timer := WAVE_FIRST_DELAY
	var _wave_spawn_timer := 0.0
	var _wave_step := 0.2
	var _wave_total := 0
	var _wave_angles: Array[float] = []
	var _wave_members: Array[Enemy] = []
	var _stray_timer := 10.0
	var _next_war_party := WAR_PARTY_INTERVAL
	var _party_count := 0
	var _next_boss := BOSS_FIRST_TIME
	var _elder_next := true # the next boss after MONSTER_TIME is an Elder Worm; they alternate with War Rigs
	var _next_swarm := SWARM_FIRST_TIME
	var _quota_check := 0.0
	var _quota_timers: Array[float] = []
	var _quota_warned: Dictionary = {}

	func reset() -> void:
		threats.clear()
		var initial: Array = CORNER_SECTORS[randi() % CORNER_SECTORS.size()]
		_wave_state = WAVE_WAITING
		_wave_bearing = initial[0]
		_wave_spread = initial[1]
		_wave_timer = WAVE_FIRST_DELAY
		_wave_spawn_timer = 0.0
		_wave_step = 0.2
		_wave_total = 0
		_wave_angles.clear()
		_wave_members.clear()
		_stray_timer = randf_range(STRAY_INTERVAL_MIN, STRAY_INTERVAL_MAX)
		_next_war_party = WAR_PARTY_INTERVAL
		_party_count = 0
		_next_boss = BOSS_FIRST_TIME
		_elder_next = true
		_next_swarm = SWARM_FIRST_TIME
		_quota_check = 0.0
		_quota_timers.resize(QUOTAS.size())
		_quota_timers.fill(0.0)
		_quota_warned.clear()

	# The clock was moved on (debug): drop whatever fell due in the gap.
	func sync_to_time(time_s: float) -> void:
		while _next_war_party < time_s:
			_next_war_party += WAR_PARTY_INTERVAL
			_party_count += 1
		while _next_boss < time_s:
			_next_boss += BOSS_INTERVAL
		while _next_swarm < time_s:
			_next_swarm += SWARM_INTERVAL
		if _wave_state == WAVE_WAITING:
			_wave_timer = minf(_wave_timer, WAVE_FIRST_DELAY)

	func damage_scale(time_s: float) -> float:
		return 1.0 + time_s / DAMAGE_GROWTH_SECONDS

	static func hp_scale_at(time_s: float) -> float:
		return 1.0 + time_s / HP_GROWTH_SECONDS

	static func _wave_row(minute: int) -> Array:
		if minute < WAVES.size():
			return WAVES[minute]
		return WAVES[WAVES.size() - WAVES_LOOP + (minute - WAVES.size()) % WAVES_LOOP]

	# How many enemies the waves work to keep alive.
	static func field_at(time_s: float) -> float:
		var minutes := maxf(0.0, time_s) / 60.0
		var minute := int(floor(minutes))
		var from: float = _wave_row(minute)[0]
		var to: float = _wave_row(minute + 1)[0]
		return minf(float(FIELD_MAX), lerpf(from, to, minutes - float(minute)))

	# The debug clock's readout: what is in the waves now, and what comes next.
	static func describe(time_s: float) -> String:
		var names: PackedStringArray = []
		for entry: Array in _wave_row(int(floor(maxf(0.0, time_s) / 60.0)))[1]:
			names.append(String(entry[0]))
		var text := "Waves: %s · field %d" % [", ".join(names), int(round(field_at(time_s)))]
		for debut: Array in DEBUTS:
			if time_s < float(debut[1]):
				var at := int(debut[1])
				return "%s · Next: %s (%02d:%02d)" % [text, debut[0], at / 60, at % 60]
		return text + " · Everything is out"

	func update(dt: float, time_s: float, car: CarBody, enemies: EnemySystem) -> void:
		var hp_scale := hp_scale_at(time_s)
		var desired := field_at(time_s)

		for enemy in enemies.active:
			if absf(enemy.x - car.x) < RECYCLE_DISTANCE and absf(enemy.z - car.z) < RECYCLE_DISTANCE:
				continue
			if not enemy.spec.recycles:
				continue
			var angle := _wave_bearing + SimMath.rand_signed(_wave_spread)
			var distance := randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)
			enemy.x = car.x + sin(angle) * distance
			enemy.z = car.z + cos(angle) * distance
			enemy.heading = angle + PI
			EnemySystem.end_akira_slide(enemy)
			enemy.akira_blend = 0.0
			enemy.net_timer = 0.0
			enemy.oil_timer = 0.0
			enemy.oil_slip = 0.0
			enemy.burn_timer = 0.0
			enemy.track_active.fill(0)

		_update_waves(dt, time_s, desired, car, enemies, hp_scale)
		_update_stragglers(dt, time_s, desired, car, enemies, hp_scale)
		_update_quotas(dt, time_s, car, enemies, hp_scale)

		if time_s >= _next_war_party - WAR_PARTY_WARNING:
			_next_war_party += WAR_PARTY_INTERVAL
			_party_count += 1
			# Two war parties in three are bikers; the rest are molotov bikes
			# and, later, interceptors, in smaller packs.
			if time_s >= FIRE_PARTY_TIME and _party_count % 3 == 0:
				_announce("fire", WAR_PARTY_WARNING, clampi(3 + int(time_s / 240.0), 3, 8), car)
			elif time_s >= PURSUIT_TIME and _party_count % 3 == 2:
				_announce("pursuit", WAR_PARTY_WARNING, clampi(2 + int(time_s / 180.0), 3, 8), car)
			else:
				_announce("party", WAR_PARTY_WARNING, mini(24, 4 + int(floor(time_s / 35.0))), car)
		if time_s >= _next_boss - BOSS_WARNING:
			_next_boss += BOSS_INTERVAL
			var elder := time_s >= MONSTER_TIME - BOSS_WARNING and _elder_next
			if time_s >= MONSTER_TIME - BOSS_WARNING:
				_elder_next = not _elder_next
			_announce("elder" if elder else "boss", BOSS_WARNING, 1, car)
		if time_s >= _next_swarm - SWARM_WARNING:
			_next_swarm += SWARM_INTERVAL
			var size := clampi(SWARM_SIZE_MIN + int((time_s - SWARM_FIRST_TIME) / SWARM_GROWTH_SECONDS), SWARM_SIZE_MIN, SWARM_SIZE_MAX)
			# A swarm comes in across the car's bows, never from behind, where it could not catch up.
			var bearing := randf() * TAU
			if car.speed > 8.0:
				bearing = atan2(car.vx, car.vz) + (-1.0 if randf() < 0.5 else 1.0) * randf_range(0.45, 1.0)
			_announce("swarm", SWARM_WARNING, size, car, bearing)

		_update_threats(dt, car, enemies, hp_scale)

	func _update_waves(dt: float, time_s: float, desired: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		if _wave_state == WAVE_BURSTING:
			_wave_spawn_timer -= dt
			while _wave_spawn_timer <= 0.0 and not _wave_angles.is_empty():
				_wave_spawn_timer += _wave_step
				var base_angle: float = _wave_angles.pop_back()
				if enemies.active.size() >= MAX_ENEMIES - 15:
					continue
				var straggler := _wave_total >= 4 and randf() < WAVE_STRAGGLER_CHANCE
				var angle := _pick_straggler_angle() if straggler else base_angle
				var spawned := _spawn_at(enemies, _pick_kind(time_s, enemies), car, angle, hp_scale)
				if spawned != null and not straggler:
					_wave_members.append(spawned)
			if _wave_angles.is_empty():
				_wave_state = WAVE_WAITING
			return

		var wave_dist := _nearest_wave_distance(car)
		var far_factor := clampf((wave_dist - WAVE_FAR_START) / (WAVE_FAR_FULL - WAVE_FAR_START), 0.0, 1.0) if wave_dist > WAVE_FAR_START else 0.0
		_wave_timer -= dt * (1.0 + far_factor * WAVE_FAR_SPEEDUP)
		if enemies.active.size() <= maxi(1, int(floor(desired * 0.2))):
			_wave_timer = minf(_wave_timer, 1.0)
		if _wave_timer > 0.0:
			return

		var drove_far := far_factor > 0.0
		var min_wave := mini(3, int(ceil(desired)))
		var soft_cap := minf(float(FIELD_MAX), ceil(desired * 1.35 + 4.0)) if drove_far else desired
		var deficit := int(ceil(soft_cap - float(enemies.active.size())))
		if deficit < min_wave and not enemies.active.is_empty():
			_wave_timer = 0.5
			return

		var room := FIELD_MAX - enemies.active.size()
		if room <= 0:
			_wave_timer = 0.6
			return

		var sector := _pick_ahead_sector(car) if drove_far and car.speed > 8.0 else _pick_next_sector()
		_wave_bearing = sector[0]
		_wave_spread = sector[1]
		_wave_members.clear()

		var target_wave := maxi(min_wave, mini(deficit, int(ceil(desired * 0.65 + 1.0))))
		var count := clampi(target_wave, 1, mini(22, room))
		_wave_total = count
		_wave_step = clampf(WAVE_BURST_DURATION / float(count), WAVE_MIN_STEP, WAVE_MAX_STEP)
		_wave_spawn_timer = 0.0

		# Stratify across the 1-2 side sector so the wave spans its edges cleanly, then shuffle arrival order.
		_wave_angles.clear()
		var jitter := 0.5 / float(count)
		for i in count:
			var slot := clampf(((float(i) + 0.5) / float(count)) * 2.0 - 1.0 + SimMath.rand_signed(jitter), -1.0, 1.0)
			_wave_angles.append(_wave_bearing + slot * _wave_spread)
		for i in range(_wave_angles.size() - 1, 0, -1):
			var j := randi() % (i + 1)
			var tmp := _wave_angles[i]
			_wave_angles[i] = _wave_angles[j]
			_wave_angles[j] = tmp

		var ramp := clampf(time_s / WAVE_INTERVAL_RAMP, 0.0, 1.0)
		_wave_timer = lerpf(WAVE_INTERVAL_START, WAVE_INTERVAL_MIN, ramp)
		_wave_state = WAVE_BURSTING

	func _nearest_wave_distance(car: CarBody) -> float:
		var best_sq := INF
		for enemy in _wave_members:
			if enemy.life != LIFE_ACTIVE:
				continue
			var dx := enemy.x - car.x
			var dz := enemy.z - car.z
			var dist_sq := dx * dx + dz * dz
			if dist_sq < best_sq:
				best_sq = dist_sq
		return sqrt(best_sq) if best_sq < INF else -1.0

	func _pick_ahead_sector(car: CarBody) -> Array:
		var travel := atan2(car.vx, car.vz)
		var pool: Array = CORNER_SECTORS if randf() < WAVE_TWO_SIDE_SHARE else SIDE_SECTORS
		var best: Array = pool[0]
		var best_diff := INF
		for sector in pool:
			var diff := absf(SimMath.wrap_angle(sector[0] - travel))
			if diff < best_diff:
				best_diff = diff
				best = sector
		return best

	func _update_stragglers(dt: float, time_s: float, desired: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		_stray_timer -= dt
		if _stray_timer > 0.0:
			return
		_stray_timer = randf_range(STRAY_INTERVAL_MIN, STRAY_INTERVAL_MAX)
		if float(enemies.active.size()) >= desired:
			return
		_spawn_at(enemies, _pick_kind(time_s, enemies), car, _pick_straggler_angle(), hp_scale)

	# Keeps each rationed special (QUOTAS) up to its head-count. The clock for
	# the next one only runs while the field is short of it, so losing one buys
	# `respawn` seconds without it.
	func _update_quotas(dt: float, time_s: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		_quota_check -= dt
		if _quota_check > 0.0:
			return
		_quota_check += QUOTA_CHECK_SECONDS
		for i in QUOTAS.size():
			var quota: Array = QUOTAS[i]
			var from_s: float = quota[1]
			if time_s < from_s:
				continue
			var kind: String = quota[0]
			var warning: String = quota[6]
			var grown := clampf((time_s - from_s) / (float(quota[4]) - from_s), 0.0, 1.0)
			var head_count := int(floor(lerpf(float(quota[2]), float(quota[3]), grown) + 0.001))
			if enemies.count_kind(kind) + _warned_of(warning) >= head_count:
				continue
			_quota_timers[i] -= QUOTA_CHECK_SECONDS
			if _quota_timers[i] > 0.0:
				continue
			_quota_timers[i] = quota[5]
			if not warning.is_empty() and (quota[7] or not _quota_warned.has(kind)):
				_quota_warned[kind] = true
				_announce(warning, QUOTA_WARNING, 1, car)
			else:
				_spawn_at(enemies, kind, car, _pick_wave_angle(car), hp_scale)

	# How many enemies the warnings of this kind still counting down will release.
	func _warned_of(kind: String) -> int:
		var count := 0
		for threat in threats:
			if threat.kind == kind and threat.stage == THREAT_WARNING:
				count += threat.size
		return count

	func _pick_next_sector() -> Array:
		var pool: Array = CORNER_SECTORS if randf() < WAVE_TWO_SIDE_SHARE else SIDE_SECTORS
		var fresh: Array = []
		for sector in pool:
			if absf(SimMath.wrap_angle(sector[0] - _wave_bearing)) > WAVE_MIN_SHIFT:
				fresh.append(sector)
		var list: Array = fresh if not fresh.is_empty() else pool
		return list[randi() % list.size()]

	func _pick_straggler_angle() -> float:
		var clear_half := _wave_spread + 0.65
		var span := maxf(0.4, TAU - clear_half * 2.0)
		return SimMath.wrap_angle(_wave_bearing + clear_half + randf() * span)

	# `bearing` is where it comes from; left out, one is picked, ahead of the car as often as not.
	func _announce(kind: String, warning: float, size: int, car: CarBody, bearing: float = NAN) -> void:
		var threat := Threat.new()
		threat.kind = kind
		threat.bearing = _pick_wave_angle(car) if is_nan(bearing) else bearing
		threat.countdown = warning
		threat.distance = SWARM_DISTANCE if kind == "swarm" else SPAWN_RING_MIN
		threat.size = size
		threats.append(threat)
		if on_threat.is_valid():
			on_threat.call(threat)

	func _update_threats(dt: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		for i in range(threats.size() - 1, -1, -1):
			var threat := threats[i]
			if threat.stage == THREAT_WARNING:
				threat.countdown -= dt
				if threat.countdown > 0.0:
					continue
				threat.stage = THREAT_INBOUND
				if threat.kind == "swarm":
					_release_swarm(threat, car, enemies, hp_scale)
				else:
					_release(threat, car, enemies, hp_scale)
			if not _track(threat, car):
				threats.remove_at(i)

	func _release(threat: Threat, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		var entry: Array = THREATS[threat.kind]
		var spread: float = entry[1]
		for _i in threat.size:
			var enemy := _spawn_at(enemies, entry[0], car, threat.bearing + SimMath.rand_signed(spread), hp_scale)
			if enemy != null:
				threat.members.append(enemy)

	# A scarab swarm: a column that runs dead straight at where the car will
	# be when it gets there, and on past it. It never turns to follow.
	func _release_swarm(threat: Threat, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		var speed: float = (enemies.specs["scarab"] as EnemySpec).speed
		var ox := car.x + sin(threat.bearing) * SWARM_DISTANCE
		var oz := car.z + cos(threat.bearing) * SWARM_DISTANCE
		# Seconds until a scarab leaving now meets the car on its present course:
		# the smallest t with |car + v t - origin| = speed * t.
		var dx := car.x - ox
		var dz := car.z - oz
		var a := car.vx * car.vx + car.vz * car.vz - speed * speed
		var b := 2.0 * (dx * car.vx + dz * car.vz)
		var c := dx * dx + dz * dz
		var eta := SWARM_DISTANCE / speed
		var disc := b * b - 4.0 * a * c
		if absf(a) > 0.01 and disc >= 0.0:
			var root := sqrt(disc)
			var first := (-b - root) / (2.0 * a)
			var second := (-b + root) / (2.0 * a)
			var soonest := minf(first, second) if minf(first, second) > 0.0 else maxf(first, second)
			if soonest > 0.0:
				eta = soonest
		eta = minf(eta, SWARM_ETA_MAX)
		var run := atan2(car.x + car.vx * eta - ox, car.z + car.vz * eta - oz)
		var fx := sin(run)
		var fz := cos(run)
		for i in threat.size:
			@warning_ignore("integer_division")
			var back := float(i / SWARM_FILE) * SWARM_GAP_ALONG + SimMath.rand_signed(0.9)
			var across := (float(i % SWARM_FILE) - float(SWARM_FILE - 1) * 0.5) * SWARM_GAP_ACROSS + SimMath.rand_signed(0.7)
			var enemy := enemies.spawn("scarab", ox - fx * back + fz * across, oz - fz * back - fx * across, hp_scale, run)
			if enemy != null:
				threat.members.append(enemy)

	func _track(threat: Threat, car: CarBody) -> bool:
		var tx := 0.0
		var tz := 0.0
		var alive := 0
		for enemy in threat.members:
			if enemy.life != LIFE_ACTIVE and enemy.life != LIFE_BURROWED:
				continue
			tx += enemy.x - car.x
			tz += enemy.z - car.z
			alive += 1
		if alive == 0:
			return false
		tx /= float(alive)
		tz /= float(alive)
		threat.distance = sqrt(tx * tx + tz * tz)
		if threat.distance < THREAT_ARRIVAL_DISTANCE:
			return false
		threat.bearing = atan2(tx, tz)
		return true

	# Sandworms arrive under the sand; everything else drives or walks in.
	func _spawn_at(enemies: EnemySystem, kind: String, car: CarBody, angle: float, hp_scale: float) -> Enemy:
		var distance := randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)
		var x := car.x + sin(angle) * distance
		var z := car.z + cos(angle) * distance
		if (enemies.specs[kind] as EnemySpec).anchored:
			return enemies.monsters.spawn_burrowed(kind, x, z, hp_scale)
		return enemies.spawn(kind, x, z, hp_scale, angle + PI)

	func _pick_wave_angle(car: CarBody) -> float:
		if car.speed > 8.0 and randf() < AHEAD_BIAS:
			return atan2(car.vx, car.vz) + SimMath.rand_signed(1.0)
		return randf() * TAU

	# One kind from this minute's roster, by weight.
	func _pick_kind(time_s: float, _enemies: EnemySystem = null) -> String:
		var roster: Array = _wave_row(int(floor(maxf(0.0, time_s) / 60.0)))[1]
		var total := 0.0
		for entry: Array in roster:
			total += float(entry[1])
		var roll := randf() * total
		for entry: Array in roster:
			roll -= float(entry[1])
			if roll <= 0.0:
				return entry[0]
		return roster[0][0]


var specs: Dictionary = {} # String -> EnemySpec
var active: Array[Enemy] = []
var wrecks: Array[Enemy] = []
var monsters: MonsterSystem # set by main before the first spawn
var enemy_material: StandardMaterial3D # shared with MonsterSystem, so monsters show through smoke the same way
var _batches: Dictionary = {} # String -> SimMath.InstanceBatch
var _wreck_batches: Dictionary = {} # String -> SimMath.InstanceBatch
var _riders: SimMath.InstanceBatch
var _legs: SimMath.InstanceBatch
var _arms: SimMath.InstanceBatch
var _pipes: SimMath.InstanceBatch
var _bottles: SimMath.InstanceBatch
var _sample := SmokeSystem.SmokeSample.new()
var _contact := World.Contact.new()
var _avoid := World.AvoidanceResult.new()
var _shove := LooseSystem.ShoveResult.new()
var _net_vuln := 0.0 # extra damage a netted raider takes, from this frame's stats
var _brimstone_vuln := 0.0
var _vapor_vuln := 0.0
var _shatter_damage := 0.0
# Where corroding raiders caught fire this frame (Flashover): x, z pairs for
# the caller to detonate and clear.
var flashovers := PackedVector2Array()
var static_jolts := PackedVector2Array()
var shatters := PackedVector2Array()
var _frame := 0
var _spawn_serial := 0
var _grid_head := PackedInt32Array()
var _grid_next := PackedInt32Array()
var _grid_ox := -GRID_HALF
var _grid_oz := -GRID_HALF
var _grid_valid := false
var _grid_max_radius := 0.0
var _near := PackedInt32Array()
# Positions, radii and masses copied out of `active` for the separation pass,
# which reads them far more often than once per enemy.
var _sep_x := PackedFloat64Array()
var _sep_z := PackedFloat64Array()
var _sep_r := PackedFloat64Array()
var _sep_m := PackedFloat64Array()
var _on_throw_molotov: Callable # this frame's update_enemies(on_throw_molotov)


func setup(base_material: StandardMaterial3D) -> void:
	# Positional args: kind, radius, hp, speed, accel, turn, grip, damage, scrap, half_length, half_width, mass, sway, wreck_seconds, wreck_spin,
	#                  front_armor, side_armor, rear_armor, front_bonus, side_bonus, rear_bonus, ram_arc
	specs = {
		"bike": EnemySpec.new("bike", 0.95, 8.0, 24.0, 16.0, 2.8, 3.6, PIPE_DAMAGE, 1.0, 0.9, 0.4, 0.2, 1.0, 0.9, 4.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 11.0, 1.75),
		"buggy": EnemySpec.new("buggy", 1.55, 26.0, 18.2, 12.0, 2.1, 2.6, 7.0, 2.0, 1.5, 0.95, 0.6, 0.85, 1.25, 4.6, 18.0, 0.0, 0.0, 10.0, 0.0, 0.0, 14.0, 1.78),
		"truck": EnemySpec.new("truck", 2.4, 110.0, 13.3, 7.0, 1.2, 2.0, 18.0, 7.0, 2.8, 1.2, 1.5, 0.5, 1.6, 2.4, 28.0, 6.0, 0.0, 16.0, 2.0, 0.0, 22.0, 2.45),
		"interceptor": EnemySpec.new("interceptor", 1.7, 60.0, 24.5, 15.0, 1.9, 2.2, 14.0, 4.0, 2.2, 1.0, 0.9, 0.75, 1.35, 4.0, 20.0, 0.0, 0.0, 14.0, 0.0, 0.0, 16.0, 1.35),
		"rig": EnemySpec.new("rig", 3.6, 900.0, 15.4, 6.0, 0.85, 1.8, 30.0, 45.0, 5.4, 1.5, 4.0, 0.25, 2.0, 1.1, 40.0, 10.0, 0.0, 22.0, 4.0, 0.0, 30.0, 3.95),
	}
	# A variant of the bike: everything that asks for kind "bike" treats it as one.
	var firebike := EnemySpec.new("bike", 0.95, 14.0, 22.5, 15.0, 2.6, 3.6, MOLOTOV_BIKE_DAMAGE, 2.0, 0.9, 0.4, 0.22, 1.0, 0.9, 4.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 11.0, 1.75)
	firebike.id = "firebike"
	firebike.molotov = true
	specs["firebike"] = firebike
	for bike_id: String in ["bike", "firebike"]:
		(specs[bike_id] as EnemySpec).fragile = true

	# The monsters of MonsterSystem. `damage` is a dromedary's spit and a
	# sandworm's breach; a scarab only has its collision. A sandworm's `speed`
	# is how fast it tunnels.
	var camel := EnemySpec.new("camel", 2.1, 190.0, 15.0, 9.0, 1.5, 5.0, 9.0, 16.0, 2.5, 1.05, 2.4, 0.35, 1.0, 0.0, 0.0, 0.0, 0.0, 5.0, 0.0, 0.0, 14.0, 4.8)
	var worm := EnemySpec.new("worm", 2.6, 300.0, 36.0, 0.0, 0.0, 0.0, 14.0, 30.0, 2.6, 2.6, 8.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 14.0, 9.0)
	var elderworm := EnemySpec.new("worm", 4.2, 950.0, 36.0, 0.0, 0.0, 0.0, 20.0, 90.0, 4.2, 4.2, 14.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 14.0, 14.0)
	elderworm.id = "elderworm"
	var scarab := EnemySpec.new("scarab", 0.95, 9.0, 29.0, 30.0, 0.0, 6.0, 0.0, 0.6, 0.95, 0.6, 0.25, 0.5, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 14.0, 1.0)
	scarab.fragile = true
	scarab.hit_scale = 0.5
	scarab.recycles = false
	for monster: EnemySpec in [camel, worm, elderworm, scarab]:
		monster.monster = true
		specs[monster.id] = monster
	for burrower: EnemySpec in [worm, elderworm]:
		burrower.anchored = true
		burrower.recycles = false

	# Duplicate base material: write stencil=1 on visible enemy fragments so the
	# occluded silhouette next_pass never self-occludes or stacks alpha layers.
	var enemy_mat: StandardMaterial3D = base_material.duplicate()
	enemy_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	enemy_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	enemy_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	enemy_mat.stencil_reference = 1
	var sil_shader: Shader = load("res://shaders/enemy_silhouette.gdshader")
	var sil_mat := ShaderMaterial.new()
	sil_mat.shader = sil_shader
	sil_mat.render_priority = 2
	enemy_mat.next_pass = sil_mat
	enemy_material = enemy_mat

	# Neutralised wrecks use their own batches so they can triple-flash both on
	# the visible vehicle body and on the occluded through-smoke silhouette,
	# drawing silhouette priority ahead of live enemies (1 < 2) while staying
	# behind the player car silhouette (0).
	var wreck_mat: StandardMaterial3D = base_material.duplicate()
	wreck_mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	wreck_mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	wreck_mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	wreck_mat.stencil_reference = 1
	var wreck_flash_shader: Shader = load("res://shaders/enemy_wreck_flash.gdshader")
	var wreck_flash_mat := ShaderMaterial.new()
	wreck_flash_mat.shader = wreck_flash_shader
	wreck_flash_mat.render_priority = 0
	var wreck_sil_shader: Shader = load("res://shaders/enemy_wreck_silhouette.gdshader")
	var wreck_sil_mat := ShaderMaterial.new()
	wreck_sil_mat.shader = wreck_sil_shader
	wreck_sil_mat.render_priority = 1
	wreck_flash_mat.next_pass = wreck_sil_mat
	wreck_mat.next_pass = wreck_flash_mat

	var models := Models.build_enemy_models()
	for kind: String in models.keys():
		_batches[kind] = SimMath.InstanceBatch.new(self, models[kind], enemy_mat, MAX_ENEMIES, false, true, "Enemy_" + kind)
		_wreck_batches[kind] = SimMath.InstanceBatch.new(self, models[kind], wreck_mat, MAX_ENEMIES, false, true, "EnemyWreck_" + kind, true)

	var rider_models := Models.build_rider_models()
	_riders = SimMath.InstanceBatch.new(self, rider_models["body"], enemy_mat, MAX_ENEMIES, false, true, "EnemyRiders")
	_legs = SimMath.InstanceBatch.new(self, rider_models["leg"], enemy_mat, MAX_ENEMIES * 2, false, true, "EnemyRiderLegs")
	_arms = SimMath.InstanceBatch.new(self, rider_models["arm"], enemy_mat, MAX_ENEMIES * 2, false, true, "EnemyRiderArms")
	_pipes = SimMath.InstanceBatch.new(self, rider_models["pipe"], enemy_mat, MAX_ENEMIES, false, true, "EnemyRiderPipes")
	_bottles = SimMath.InstanceBatch.new(self, rider_models["bottle"], enemy_mat, MAX_ENEMIES, false, true, "EnemyRiderBottles")


func clear() -> void:
	active.clear()
	wrecks.clear()
	monsters.clear()
	flashovers.clear()
	static_jolts.clear()
	shatters.clear()
	_grid_valid = false
	render_all(0.0)


func hurt(enemy: Enemy, amount: float, is_impact: bool = false) -> void:
	if enemy.net_timer > 0.0:
		amount *= 1.0 + _net_vuln
	if enemy.brimstone_timer > 0.0 and _brimstone_vuln > 0.0:
		amount *= 1.0 + _brimstone_vuln
	if enemy.mix_timer > 0.0 and enemy.mix_vuln > 0.0:
		amount *= 1.0 + enemy.mix_vuln
	if is_impact and enemy.vapor_timer > 0.0 and _vapor_vuln > 0.0:
		amount *= 1.0 + _vapor_vuln
	var landed := minf(amount, enemy.hp)
	if landed <= 0.0:
		return
	enemy.hp -= amount
	if enemy.seize_timer > 0.0 and _shatter_damage > 0.0 and (amount >= 20.0 or enemy.hp <= 0.0):
		enemy.seize_timer = 0.0
		shatters.append(Vector2(enemy.x, enemy.z))


func spawn(kind: String, x: float, z: float, hp_scale: float, facing: float) -> Enemy:
	if active.size() >= MAX_ENEMIES:
		return null
	var e := make_enemy(kind, x, z, hp_scale, facing)
	var spec := e.spec
	e.vx = sin(facing) * spec.speed * 0.7
	e.vz = cos(facing) * spec.speed * 0.7
	if spec.monster:
		monsters.on_spawn(e)
	active.append(e)
	_grid_valid = false
	return e


# A new enemy that is in no list yet.
func make_enemy(kind: String, x: float, z: float, hp_scale: float, facing: float) -> Enemy:
	var spec: EnemySpec = specs[kind]
	var e := Enemy.new()
	e.spec = spec
	e.x = x
	e.z = z
	e.heading = facing
	e.hp = spec.hp * hp_scale
	e.max_hp = spec.hp * hp_scale
	e.dust_timer = randf() * DUST_INTERVAL
	e.flank = SimMath.rand_signed(1.0)
	e.ai_side = -1.0 if randf() < 0.5 else 1.0
	e.pipe_side = -e.ai_side
	e.sway_phase = randf() * TAU
	e.sway_rate = randf_range(SWAY_RATE_MIN, SWAY_RATE_MAX)
	e.avoid_phase = _spawn_serial & 1
	_spawn_serial += 1
	return e


# Every enemy of this kind (EnemySpec.id) in play, sandworms under the sand included.
func count_kind(id: String) -> int:
	var count := monsters.count_burrowed(id)
	for enemy in active:
		if enemy.spec.id == id:
			count += 1
	return count


func hurt_area(x: float, z: float, radius: float, damage: float) -> void:
	for enemy in active:
		var reach := radius + enemy.spec.radius
		var dx := enemy.x - x
		var dz := enemy.z - z
		var dist_sq := dx * dx + dz * dz
		if dist_sq > reach * reach:
			continue
		hurt(enemy, damage, true)
		enemy.flinch = 1.0
		var dist := sqrt(dist_sq)
		if dist < 0.001:
			dist = 1.0
		var knock := BLAST_KNOCK * (1.0 - (0.6 * dist) / reach)
		if enemy.ferro_timer > 0.0:
			knock *= 1.45
		enemy.knock_x = (dx / dist) * knock
		enemy.knock_z = (dz / dist) * knock


func snare_enemy(enemy: Enemy, duration: float, initial_impact: bool = false) -> bool:
	if duration <= 0.0 or enemy.life != LIFE_ACTIVE:
		return false
	var was_free := enemy.net_timer <= 0.0
	enemy.net_timer = maxf(enemy.net_timer, duration)
	end_akira_slide(enemy)
	if initial_impact or was_free:
		enemy.vx *= 0.25
		enemy.vz *= 0.25
		enemy.spin *= 0.25
		enemy.flinch = maxf(enemy.flinch, 0.75)
		return true
	return false


func ignite_enemy(enemy: Enemy, duration: float) -> void:
	if duration <= 0.0 or enemy.life != LIFE_ACTIVE:
		return
	enemy.burn_timer = maxf(enemy.burn_timer, duration)


func ignite_area(x: float, z: float, radius: float, duration: float) -> void:
	for enemy in active:
		var reach := radius + enemy.spec.radius
		var dx := enemy.x - x
		var dz := enemy.z - z
		if dx * dx + dz * dz <= reach * reach:
			ignite_enemy(enemy, duration)


# Knocks a raider off its line: it loses most of its steering for a moment
# and `strength` of its speed.
func stagger(enemy: Enemy, strength: float) -> void:
	enemy.reel = maxf(enemy.reel, strength)
	enemy.vx *= 1.0 - 0.5 * strength
	enemy.vz *= 1.0 - 0.5 * strength
	enemy.flinch = 1.0
	end_akira_slide(enemy)


func snare_area(x: float, z: float, radius: float, duration: float, initial_impact: bool = false) -> int:
	if duration <= 0.0:
		return 0
	var caught := 0
	for enemy in active:
		var reach := radius + enemy.spec.radius
		var dx := enemy.x - x
		var dz := enemy.z - z
		if dx * dx + dz * dz > reach * reach:
			continue
		if snare_enemy(enemy, duration, initial_impact):
			caught += 1
	return caught


func _rebuild_grid(center_x: float, center_z: float) -> void:
	if _grid_head.is_empty():
		_grid_head.resize(GRID_SPAN * GRID_SPAN)
		_grid_next.resize(MAX_ENEMIES)
	_grid_head.fill(-1)
	_grid_ox = int(floor(center_x / GRID_CELL)) - GRID_HALF
	_grid_oz = int(floor(center_z / GRID_CELL)) - GRID_HALF
	_grid_max_radius = 0.0
	for i in active.size():
		var enemy := active[i]
		var gx := clampi(int(floor(enemy.x / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
		var gz := clampi(int(floor(enemy.z / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
		var cell := gz * GRID_SPAN + gx
		_grid_next[i] = _grid_head[cell]
		_grid_head[cell] = i
		var radius := enemy.spec.radius
		if radius > _grid_max_radius:
			_grid_max_radius = radius
	_grid_valid = true


func _gather_near(x: float, z: float, reach: float) -> void:
	# Fills _near with the indices of every active enemy binned within `reach`
	# of the point, lowest index first.
	_near.clear()
	var pad := reach + GRID_SLACK
	var min_x := clampi(int(floor((x - pad) / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
	var max_x := clampi(int(floor((x + pad) / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
	var min_z := clampi(int(floor((z - pad) / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
	var max_z := clampi(int(floor((z + pad) / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var index := _grid_head[row + gx]
			while index >= 0:
				_near.append(index)
				index = _grid_next[index]
	if _near.size() > 1:
		_near.sort()


func first_within(x: float, z: float, pad: float) -> Enemy:
	# The first enemy in `active` whose body circle, grown by `pad`, covers the
	# point. Same enemy a front-to-back scan of `active` would pick.
	if active.is_empty():
		return null
	if not _grid_valid:
		_rebuild_grid(x, z)
	_gather_near(x, z, pad + _grid_max_radius)
	for index in _near:
		var enemy := active[index]
		var reach := enemy.spec.radius + pad
		var dx := enemy.x - x
		var dz := enemy.z - z
		if dx * dx + dz * dz <= reach * reach:
			return enemy
	return null


# Fills `out` with every active enemy whose body circle, grown by `pad`,
# covers the point, in `active` order.
func all_within(x: float, z: float, pad: float, out: Array[Enemy]) -> void:
	out.clear()
	if active.is_empty():
		return
	if not _grid_valid:
		_rebuild_grid(x, z)
	_gather_near(x, z, pad + _grid_max_radius)
	for index in _near:
		var enemy := active[index]
		var reach := enemy.spec.radius + pad
		var dx := enemy.x - x
		var dz := enemy.z - z
		if dx * dx + dz * dz <= reach * reach:
			out.append(enemy)


func sweep_dead(on_wreck: Callable, on_kill: Callable) -> void:
	for i in range(active.size() - 1, -1, -1):
		var enemy := active[i]
		if enemy.hp > 0.0:
			continue
		active[i] = active[active.size() - 1]
		active.pop_back()
		_grid_valid = false
		# Only a raider that dies blinded by smoke (or spinning out on oil) loses
		# control and skids out as a wreck; a clear-sighted one blows up on the spot.
		# Monsters have nothing to skid out in.
		if enemy.spec.monster or (enemy.blind_timer <= 0.0 and enemy.oil_slip < 0.4):
			enemy.life = LIFE_GONE
			on_kill.call(enemy)
			continue
		enemy.life = LIFE_WRECK
		_begin_wreck(enemy)
		wrecks.append(enemy)
		on_wreck.call(enemy)


func _begin_wreck(enemy: Enemy) -> void:
	var spec := enemy.spec
	var swing := enemy.spin + sin(enemy.sway_phase) * maxf(enemy.blind, maxf(enemy.reel, enemy.oil_slip))
	if absf(swing) > 0.2:
		enemy.wreck_side = signf(swing)
	else:
		enemy.wreck_side = -1.0 if randf() < 0.5 else 1.0
	enemy.wreck = spec.wreck_seconds * (1.0 + SimMath.rand_signed(WRECK_SECONDS_SPREAD))
	enemy.wreck_age = 0.0
	enemy.fx_timer = 0.0
	enemy.flinch = 1.0
	enemy.net_timer = 0.0
	end_akira_slide(enemy)
	enemy.akira_blend = 0.0


func update_enemies(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
	smoke: SmokeSystem,
	damage_scale: float,
	on_player_hit: Callable,
	on_wreck: Callable,
	on_bump: Callable,
	on_scrape: Callable,
	on_kill: Callable,
	on_throw_pipe: Callable = Callable(),
	tracks: SkidTracks = null,
	track_time: float = 0.0,
	on_akira: Callable = Callable(),
	on_throw_molotov: Callable = Callable(), # TrainSystem.lob_molotov
) -> void:
	_on_throw_molotov = on_throw_molotov
	_net_vuln = stats.net_vuln
	_brimstone_vuln = stats.brimstone_vuln
	_vapor_vuln = stats.vapor_vuln
	_shatter_damage = stats.shatter_damage
	_frame += 1
	var stir := minf(1.0, STIR_RATE * dt)
	var knock_fade := exp(-KNOCK_FADE * dt)
	var spin_fade := exp(-SPIN_FADE * dt)
	var net_drag := exp(-NET_HOLD_DRAG * dt)

	for enemy in active:
		var spec := enemy.spec
		enemy.knock_x *= knock_fade
		enemy.knock_z *= knock_fade
		enemy.hit_cooldown -= dt
		enemy.blind_timer -= dt
		enemy.slow_timer -= dt
		enemy.ember_timer -= dt
		enemy.toxic_timer -= dt
		enemy.vapor_timer = maxf(0.0, enemy.vapor_timer - dt)
		enemy.chill_timer = maxf(0.0, enemy.chill_timer - dt)
		enemy.seize_timer = maxf(0.0, enemy.seize_timer - dt)
		enemy.ferro_timer = maxf(0.0, enemy.ferro_timer - dt)
		enemy.brimstone_timer = maxf(0.0, enemy.brimstone_timer - dt)
		enemy.phosphorus_timer = maxf(0.0, enemy.phosphorus_timer - dt)
		enemy.resin_timer = maxf(0.0, enemy.resin_timer - dt)
		if enemy.mix_timer > 0.0:
			enemy.mix_timer = maxf(0.0, enemy.mix_timer - dt)
			if enemy.mix_timer <= 0.0:
				enemy.mix_drag = 0.0
				enemy.mix_vuln = 0.0
				enemy.mix_sway = 0.0
		enemy.black_ice_timer = maxf(0.0, enemy.black_ice_timer - dt)
		enemy.pitch_timer = maxf(0.0, enemy.pitch_timer - dt)
		enemy.oil_timer = maxf(0.0, enemy.oil_timer - dt)
		enemy.burn_timer = maxf(0.0, enemy.burn_timer - dt)
		enemy.net_timer = maxf(0.0, enemy.net_timer - dt)
		enemy.saw_cooldown -= dt
		enemy.flash_cooldown -= dt
		enemy.flinch = maxf(0.0, enemy.flinch - dt * 4.0)
		enemy.bump_cooldown -= dt
		enemy.wall_hit_cooldown -= dt
		enemy.reel = maxf(0.0, enemy.reel - REEL_FADE * dt)
		var eff_spin_fade := exp(-SPIN_FADE * (1.0 - 0.72 * enemy.oil_slip) * dt) if enemy.oil_slip > 0.01 else spin_fade
		enemy.spin *= eff_spin_fade
		enemy.heading += enemy.spin * dt
		enemy.sway_phase += enemy.sway_rate * dt
		enemy.akira_cooldown = maxf(0.0, enemy.akira_cooldown - dt)

		var in_static := false
		var in_coolant := false
		var cloud := smoke.sample(enemy.x, enemy.z, _sample, enemy.vx, enemy.vz, stir)
		if cloud.total > SMOKE_THRESHOLD:
			var density := minf(SMOKE_DENSITY_CAP, cloud.total / SMOKE_FULL_DENSITY)
			var mix: SmokeMixtures.MixDef = SmokeMixtures.by_puff_kind(cloud.dominant_kind)
			var mix_dmg_mult := mix.damage_mult if mix != null else 1.0
			var mix_linger := (mix.linger_mult if mix != null else 1.0) * stats.compound_linger_scale
			var mix_blind := mix.blind_mult if mix != null else 1.0
			hurt(enemy, stats.smoke_damage * mix_dmg_mult * density * dt)
			enemy.flinch = maxf(enemy.flinch, 0.6)
			enemy.blind_timer = maxf(enemy.blind_timer, BLINDED_LINGER * mix_blind)
			var share := cloud.total * KIND_SHARE_THRESHOLD
			if cloud.by_comp[SmokeMixtures.COMP_ASH] > share:
				enemy.slow_timer = maxf(enemy.slow_timer, ASH_LINGER * mix_linger)
			if cloud.by_comp[SmokeMixtures.COMP_EMBER] > share:
				enemy.ember_timer = maxf(enemy.ember_timer, EMBER_LINGER * mix_linger)
			if cloud.by_comp[SmokeMixtures.COMP_TOXIC] > share:
				enemy.toxic_timer = maxf(enemy.toxic_timer, TOXIC_LINGER * mix_linger)
			if cloud.by_comp[SmokeMixtures.COMP_VAPOR] > share:
				enemy.vapor_timer = maxf(enemy.vapor_timer, VAPOR_LINGER * mix_linger)
			if cloud.by_comp[SmokeMixtures.COMP_STATIC] > share and stats.static_charge_rate > 0.0:
				in_static = true
				var charge_mult := mix.charge_rate_mult if mix != null else 1.0
				enemy.static_charge += stats.static_charge_rate * charge_mult * dt
			if cloud.by_comp[SmokeMixtures.COMP_COOLANT] > share and stats.coolant_chill > 0.0:
				in_coolant = true
				enemy.chill_timer = maxf(enemy.chill_timer, COOLANT_LINGER * mix_linger)
				var seize_mult := mix.seize_rate_mult if mix != null else 1.0
				enemy.chill_buildup += dt * seize_mult
				if enemy.chill_buildup >= COOLANT_SEIZE_BUILDUP and enemy.seize_timer <= 0.0:
					enemy.chill_buildup = 0.0
					enemy.seize_timer = stats.coolant_seize_duration * mix_linger
			if cloud.by_comp[SmokeMixtures.COMP_FERRO] > share:
				enemy.ferro_timer = maxf(enemy.ferro_timer, FERRO_LINGER * mix_linger)
			if cloud.by_comp[SmokeMixtures.COMP_BRIMSTONE] > share:
				enemy.brimstone_timer = maxf(enemy.brimstone_timer, BRIMSTONE_LINGER * mix_linger)
			if cloud.by_comp[SmokeMixtures.COMP_RESIN] > share:
				enemy.resin_timer = maxf(enemy.resin_timer, RESIN_LINGER * mix_linger)
			if cloud.steam > share:
				enemy.blind_timer = maxf(enemy.blind_timer, BLINDED_LINGER * 2.0)
				hurt(enemy, STEAM_DPS * dt)
			if mix != null and mix.tier >= 2:
				if mix.bonus_dps > 0.0:
					hurt(enemy, mix.bonus_dps * stats.compound_power * density * dt)
				if mix.ignite:
					enemy.burn_timer = maxf(enemy.burn_timer, BURN_LINGER * mix_linger)
				if mix.drag_bonus > 0.0 or mix.vuln_bonus > 0.0 or mix.sway_bonus > 0.0:
					enemy.mix_timer = maxf(enemy.mix_timer, 2.0 * mix_linger)
					enemy.mix_drag = maxf(enemy.mix_drag, mix.drag_bonus)
					enemy.mix_vuln = maxf(enemy.mix_vuln, mix.vuln_bonus)
					enemy.mix_sway = maxf(enemy.mix_sway, mix.sway_bonus)
				if cloud.pull_x != 0.0 or cloud.pull_z != 0.0:
					var inv_mass := 1.0 / maxf(0.5, spec.mass)
					enemy.vx += cloud.pull_x * inv_mass * dt
					enemy.vz += cloud.pull_z * inv_mass * dt
			if stats.blister_dps > 0.0 and cloud.by_comp[SmokeMixtures.COMP_TOXIC] > share and cloud.by_comp[SmokeMixtures.COMP_BRIMSTONE] > share:
				hurt(enemy, stats.blister_dps * dt)
		if not in_static:
			enemy.static_charge = maxf(0.0, enemy.static_charge - 0.35 * dt)
		elif enemy.static_charge >= 1.0:
			enemy.static_charge = 0.0
			hurt(enemy, stats.static_jolt_damage)
			enemy.reel = maxf(enemy.reel, 0.7)
			enemy.flinch = 1.0
			static_jolts.append(Vector2(enemy.x, enemy.z))
			smoke.ignite_oil_at(enemy.x, enemy.z, spec.radius + 1.5)
		if not in_coolant:
			enemy.chill_buildup = maxf(0.0, enemy.chill_buildup - 0.5 * dt)
		if cloud.black_ice > OIL_THRESHOLD:
			enemy.black_ice_timer = OIL_LINGER * stats.compound_linger_scale
			enemy.oil_slip = 1.0
		if cloud.pitch > OIL_THRESHOLD:
			enemy.pitch_timer = OIL_LINGER * stats.compound_linger_scale
		if cloud.oil + cloud.burning_oil + cloud.black_ice + cloud.pitch > OIL_THRESHOLD:
			if enemy.oil_timer <= 0.0:
				var cur_side := enemy.vx * cos(enemy.heading) - enemy.vz * sin(enemy.heading)
				if absf(enemy.spin) > 0.4:
					enemy.oil_spin_dir = signf(enemy.spin)
				elif absf(cur_side) > 0.8:
					enemy.oil_spin_dir = signf(cur_side)
				else:
					enemy.oil_spin_dir = -1.0 if randf() < 0.5 else 1.0
			enemy.oil_timer = OIL_LINGER * stats.compound_linger_scale
			if enemy.burn_timer > 0.0 and (cloud.oil > OIL_THRESHOLD or cloud.pitch > OIL_THRESHOLD):
				smoke.trigger_heat_at(enemy.x, enemy.z, spec.radius + 1.4, stats.fuel_air or stats.flame_dps > 0.0, stats.thermal_shock)
		if enemy.oil_timer > 0.0:
			enemy.oil_slip = minf(1.0, enemy.oil_slip + OIL_SLIP_RISE * dt)
		else:
			enemy.oil_slip = maxf(0.0, enemy.oil_slip - OIL_SLIP_FADE * dt)
		if enemy.oil_slip > 0.05 and enemy.net_timer <= 0.0:
			var cur_spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
			if cur_spd > 3.5:
				var torque := maxf(stats.oil_spin_torque, 7.0) * enemy.oil_slip * clampf(cur_spd / 14.0, 0.35, 1.35) * (0.45 + 0.55 * spec.sway)
				var max_s := OIL_MAX_SPIN * (0.45 + 0.55 * spec.sway)
				enemy.spin = clampf(enemy.spin + enemy.oil_spin_dir * torque * dt, -max_s, max_s)
		if cloud.burning_oil > OIL_THRESHOLD and stats.burning_oil_dps > 0.0:
			var burn_density := clampf(cloud.burning_oil / 1.1, 0.6, 1.5)
			hurt(enemy, stats.burning_oil_dps * burn_density * dt)
			enemy.burn_timer = maxf(enemy.burn_timer, BURN_LINGER * stats.compound_linger_scale)
			enemy.flinch = maxf(enemy.flinch, 0.7)
		if enemy.burn_timer > 0.0:
			hurt(enemy, maxf(stats.flame_burn_dps, 8.0) * dt)
			if stats.white_phosphorus and enemy.brimstone_timer > 0.0:
				enemy.phosphorus_timer = maxf(enemy.phosphorus_timer, Upgrades.PHOSPHORUS_DURATION * stats.compound_linger_scale)
			enemy.burn_fx_timer -= dt
			if enemy.burn_fx_timer <= 0.0:
				enemy.burn_fx_timer = BURN_FX_INTERVAL * randf_range(0.75, 1.3)
				if absf(enemy.x - car.x) < DUST_VISIBLE_RANGE and absf(enemy.z - car.z) < DUST_VISIBLE_RANGE:
					var gnd_b := DesertTerrain.ground_height(enemy.x, enemy.z)
					smoke.emit(
						SmokeSystem.PUFF_FIRE,
						enemy.x + SimMath.rand_signed(spec.half_width * 0.7),
						gnd_b + 0.75 + spec.radius * 0.25,
						enemy.z + SimMath.rand_signed(spec.half_width * 0.7),
						enemy.vx * 0.35 + SimMath.rand_signed(1.0),
						randf_range(2.0, 3.8),
						enemy.vz * 0.35 + SimMath.rand_signed(1.0),
						0.32 + spec.radius * 0.14,
						1.05,
						randf_range(0.22, 0.38),
						0.85,
						2.0,
					)
		if enemy.phosphorus_timer > 0.0:
			hurt(enemy, maxf(stats.flame_burn_dps * 0.75, 10.0) * dt)
			enemy.phosphorus_fx_timer -= dt
			if enemy.phosphorus_fx_timer <= 0.0:
				enemy.phosphorus_fx_timer = PHOSPHORUS_FX_INTERVAL
				smoke.trigger_heat_at(enemy.x, enemy.z, spec.radius + 1.8, stats.fuel_air or stats.vapor_blast_damage > 0.0, stats.thermal_shock)
				if absf(enemy.x - car.x) < DUST_VISIBLE_RANGE and absf(enemy.z - car.z) < DUST_VISIBLE_RANGE:
					var gnd_p := DesertTerrain.ground_height(enemy.x, enemy.z)
					smoke.emit(
						SmokeSystem.PUFF_FIRE,
						enemy.x, gnd_p + 0.55, enemy.z,
						SimMath.rand_signed(0.8), randf_range(1.8, 3.2), SimMath.rand_signed(0.8),
						0.55, 1.1, 0.55, 0.9, 1.8,
					)
		if enemy.toxic_timer > 0.0:
			hurt(enemy, stats.toxic_dps * dt)
			if enemy.burn_timer > 0.0 and stats.flashover_damage > 0.0 and enemy.flash_cooldown <= 0.0:
				enemy.flash_cooldown = FLASHOVER_COOLDOWN
				flashovers.append(Vector2(enemy.x, enemy.z))
		if enemy.net_timer > 0.0 and stats.net_dps > 0.0:
			hurt(enemy, stats.net_dps * dt)
		if enemy.blind_timer > 0.0:
			enemy.blind = minf(1.0, enemy.blind + BLIND_RISE * dt)
		else:
			enemy.blind = maxf(0.0, enemy.blind - BLIND_FADE * dt)

		if enemy.net_timer > 0.0:
			end_akira_slide(enemy)
			enemy.vx *= net_drag
			enemy.vz *= net_drag
			enemy.spin *= net_drag
		elif spec.monster:
			monsters.steer(enemy, dt, car, stats, world, smoke, damage_scale)
		else:
			_steer(enemy, dt, car, stats, world, on_akira)
		enemy.x += enemy.vx * dt
		enemy.z += enemy.vz * dt

		if world.resolve(enemy, spec.radius, _contact).hit:
			var fx := sin(enemy.heading)
			var fz := cos(enemy.heading)
			var into := enemy.vx * _contact.nx + enemy.vz * _contact.nz
			if into < 0.0:
				var impact := -into
				enemy.vx -= into * _contact.nx * 1.2
				enemy.vz -= into * _contact.nz * 1.2
				if enemy.akira_state == AKIRA_SLIDING:
					end_akira_slide(enemy)
				if _contact.hard and enemy.wall_hit_cooldown <= 0.0 and impact > ENEMY_SOLID_MIN_SPEED:
					var hit_face := classify_face(-_contact.nx, -_contact.nz, fx, fz, fz, -fx)
					var frac := enemy_solid_damage_fraction(impact) * face_vuln(hit_face)
					if frac > 0.0:
						enemy.wall_hit_cooldown = ENEMY_WALL_HIT_COOLDOWN
						var dmg := enemy.max_hp * frac
						if frac >= 1.0:
							dmg = maxf(dmg, enemy.hp)
						hurt(enemy, dmg)
						enemy.flinch = 1.0
						enemy.reel = maxf(enemy.reel, clampf(frac, 0.2, 0.9))
						if on_bump.is_valid():
							on_bump.call(enemy, clampf(frac, 0.25, 1.0))
			# Commit to sliding around the obstacle tangent so enemies never stall nose-first on walls
			var cross := _contact.nx * fz - _contact.nz * fx
			var slide_side := -1.0 if cross >= 0.0 else 1.0
			if enemy.avoid_state == AVOID_FREE:
				enemy.avoid_side = slide_side
			_commit_avoid(enemy, maxf(enemy.avoid_timer, AVOID_CONTACT_SECONDS))
			var tx := -_contact.nz * enemy.avoid_side
			var tz := _contact.nx * enemy.avoid_side
			enemy.vx += tx * 1.6
			enemy.vz += tz * 1.6
		world.shove(enemy, spec.radius, spec.mass, _shove)
		_collide_with_car(enemy, car, stats, damage_scale, on_player_hit, on_bump, false)
		if spec.kind == "bike":
			_update_biker_pipe(enemy, dt, car, smoke, damage_scale, on_throw_pipe)
			_update_akira_fx(enemy, dt, car, smoke, on_scrape)
			if spec.molotov:
				_update_torch(enemy, dt, smoke)

		if tracks != null and not spec.monster:
			_update_enemy_tracks(enemy, car, tracks, track_time, false)

		enemy.dust_timer -= dt
		if enemy.dust_timer <= 0.0:
			enemy.dust_timer = DUST_INTERVAL
			var spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
			if spd > 6.0 and absf(enemy.x - car.x) < DUST_VISIBLE_RANGE and absf(enemy.z - car.z) < DUST_VISIBLE_RANGE:
				var back := spec.half_length
				var dx := enemy.x - sin(enemy.heading) * back + SimMath.rand_signed(spec.half_width)
				var dz := enemy.z - cos(enemy.heading) * back + SimMath.rand_signed(spec.half_width)
				smoke.emit(
					SmokeSystem.PUFF_DUST,
					dx,
					DesertTerrain.ground_height(dx, dz) + 0.3,
					dz,
					enemy.vx * 0.2,
					0.8,
					enemy.vz * 0.2,
					0.5 + spec.radius * 0.25,
					0.9,
					1.3,
					0.4,
					0.2,
				)

	_rebuild_grid(car.x, car.z)
	_separate()
	sweep_dead(on_wreck, on_kill)
	if not _grid_valid:
		_rebuild_grid(car.x, car.z)
	_update_wrecks(dt, car, stats, world, smoke, damage_scale, on_player_hit, on_bump, on_scrape, on_kill, tracks, track_time)


func _update_wrecks(
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
	smoke: SmokeSystem,
	damage_scale: float,
	on_player_hit: Callable,
	on_bump: Callable,
	on_scrape: Callable,
	on_kill: Callable,
	tracks: SkidTracks = null,
	track_time: float = 0.0,
) -> void:
	for i in range(wrecks.size() - 1, -1, -1):
		var enemy := wrecks[i]
		var spec := enemy.spec
		var is_bike := spec.kind == "bike"
		enemy.wreck -= dt
		enemy.wreck_age += dt
		enemy.hit_cooldown -= dt
		enemy.flinch = maxf(maxf(0.0, enemy.flinch - dt * 4.0), 1.0 - enemy.wreck / WRECK_FUSE)

		var spin_target := enemy.wreck_side * spec.wreck_spin * (exp(-BIKE_SPIN_FADE * enemy.wreck_age) if is_bike else 1.0)
		enemy.spin = SimMath.damp(enemy.spin, spin_target, WRECK_SPIN_UP, dt)
		enemy.heading += enemy.spin * dt

		var veer := enemy.wreck_side * WRECK_VEER * exp(-WRECK_VEER_FADE * enemy.wreck_age) * dt
		var c := cos(veer)
		var s := sin(veer)
		var nvx := enemy.vx * c + enemy.vz * s
		var nvz := enemy.vz * c - enemy.vx * s
		var fx := sin(enemy.heading)
		var fz := cos(enemy.heading)
		var forward := (nvx * fx + nvz * fz) * exp(-(BIKE_SLIDE_DRAG if is_bike else WRECK_ROLL_DRAG) * dt)
		var slip := (nvx * fz - nvz * fx) * exp(-(BIKE_SLIDE_DRAG if is_bike else WRECK_SLIDE_DRAG) * dt)
		enemy.vx = fx * forward + fz * slip
		enemy.vz = fz * forward - fx * slip
		enemy.x += enemy.vx * dt
		enemy.z += enemy.vz * dt
		if is_bike:
			enemy.tilt = SimMath.damp(enemy.tilt, enemy.wreck_side * BIKE_LAY_ANGLE, BIKE_LAY_RATE, dt)
		else:
			enemy.tilt = SimMath.damp(enemy.tilt, clampf(-slip * WRECK_TILT_PER_SLIP, -WRECK_TILT_MAX, WRECK_TILT_MAX), 9.0, dt)

		if world.resolve(enemy, spec.radius, _contact).hit:
			var into := enemy.vx * _contact.nx + enemy.vz * _contact.nz
			if into < 0.0:
				enemy.vx -= into * _contact.nx * 1.2
				enemy.vz -= into * _contact.nz * 1.2
				if into < -WRECK_CRASH_SPEED:
					enemy.wreck = 0.0
		world.shove(enemy, spec.radius, spec.mass, _shove)
		_collide_with_car(enemy, car, stats, damage_scale, on_player_hit, on_bump, true)
		_bump_into(enemy, on_bump)
		if tracks != null:
			_update_enemy_tracks(enemy, car, tracks, track_time, true)

		enemy.fx_timer -= dt
		if enemy.fx_timer <= 0.0:
			enemy.fx_timer = WRECK_FX_INTERVAL
			if absf(enemy.x - car.x) < DUST_VISIBLE_RANGE and absf(enemy.z - car.z) < DUST_VISIBLE_RANGE:
				var spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
				var sx := enemy.x + SimMath.rand_signed(spec.half_length) * fx + SimMath.rand_signed(spec.half_width) * fz
				var sz := enemy.z + SimMath.rand_signed(spec.half_length) * fz - SimMath.rand_signed(spec.half_width) * fx
				var gnd := DesertTerrain.ground_height(sx, sz)
				if spd > 4.0:
					smoke.emit(
						SmokeSystem.PUFF_DUST,
						sx, gnd + 0.3, sz,
						enemy.vx * 0.15, 1.0, enemy.vz * 0.15,
						0.5 + spec.radius * 0.3, 1.1, randf_range(0.9, 1.5), 0.5, 0.2,
					)
				var cooked := enemy.wreck_age / maxf(0.001, enemy.wreck_age + maxf(0.0, enemy.wreck))
				if randf() < cooked:
					var burning := enemy.wreck < WRECK_FUSE or randf() < cooked * 0.3
					smoke.emit(
						SmokeSystem.PUFF_FIRE if burning else SmokeSystem.PUFF_SOOT,
						enemy.x, gnd + 0.6 + spec.radius * 0.3, enemy.z,
						enemy.vx * 0.3, randf_range(1.5, 3.5), enemy.vz * 0.3,
						0.3 + spec.radius * 0.18, 1.2,
						randf_range(0.25, 0.45) if burning else randf_range(0.6, 1.0),
						0.8, 1.5 if burning else 0.8,
					)
				if is_bike and spd > 3.0:
					on_scrape.call(enemy)

		if enemy.wreck > 0.0:
			continue
		wrecks[i] = wrecks[wrecks.size() - 1]
		wrecks.pop_back()
		enemy.life = LIFE_GONE
		on_kill.call(enemy)


func _bump_into(wreck: Enemy, on_bump: Callable) -> void:
	_gather_near(wreck.x, wreck.z, (wreck.spec.radius + _grid_max_radius) * 0.9)
	for index in _near:
		var other := active[index]
		var reach := (wreck.spec.radius + other.spec.radius) * 0.9
		var dx := other.x - wreck.x
		if dx > reach or dx < -reach:
			continue
		var dz := other.z - wreck.z
		var dist_sq := dx * dx + dz * dz
		if dist_sq >= reach * reach:
			continue
		var dist := sqrt(dist_sq)
		if dist < 0.001:
			dist = 0.001
		var nx := dx / dist
		var nz := dz / dist
		var share := wreck.spec.mass / (wreck.spec.mass + other.spec.mass)
		var overlap := reach - dist
		other.x += nx * overlap * share
		other.z += nz * overlap * share
		wreck.x -= nx * overlap * (1.0 - share)
		wreck.z -= nz * overlap * (1.0 - share)
		if other.bump_cooldown > 0.0:
			continue
		other.bump_cooldown = BUMP_COOLDOWN
		var closing := maxf(0.0, (wreck.vx - other.vx) * nx + (wreck.vz - other.vz) * nz)
		var str_val := minf(1.0, share * 2.0)
		var kick := (BUMP_SHOVE + closing) * str_val
		other.vx += nx * kick
		other.vz += nz * kick
		wreck.vx -= nx * closing * (1.0 - share)
		wreck.vz -= nz * closing * (1.0 - share)
		var side := signf(nx * cos(other.heading) - nz * sin(other.heading))
		if side == 0.0:
			side = 1.0
		other.spin = clampf(other.spin + side * BUMP_SPIN * str_val, -BUMP_SPIN, BUMP_SPIN)
		other.reel = maxf(other.reel, str_val)
		other.flinch = 1.0
		hurt(other, wreck.spec.damage * BUMP_DAMAGE)
		on_bump.call(other, str_val)


func render_all(time_s: float) -> void:
	for batch: SimMath.InstanceBatch in _batches.values():
		batch.begin()
	for batch: SimMath.InstanceBatch in _wreck_batches.values():
		batch.begin()
	_riders.begin()
	_legs.begin()
	_arms.begin()
	_pipes.begin()
	_bottles.begin()
	monsters.begin_render()
	var cull := SimMath.view_active
	var view_cx := SimMath.view_cx
	var view_cz := SimMath.view_cz
	var view_ux := SimMath.view_ux
	var view_uz := SimMath.view_uz
	var reach_u := SimMath.view_half_u + ENEMY_VIEW_PAD
	var reach_v := SimMath.view_half_v + ENEMY_VIEW_PAD
	for enemy in active:
		if cull:
			var dx := enemy.x - view_cx
			var dz := enemy.z - view_cz
			if absf(dx * view_ux + dz * view_uz) > reach_u or absf(dx * view_uz - dz * view_ux) > reach_v:
				continue
		if enemy.spec.monster:
			monsters.draw(enemy, time_s)
		else:
			_draw_enemy(enemy, time_s)
	# Push actively flashing wrecks ahead of post-flash wrecks so a freshly
	# neutralised enemy's triple flash wins stencil over overlapping older wrecks.
	for pass_flashing: bool in [true, false]:
		for enemy in wrecks:
			if (enemy.wreck_age < WRECK_FLASH_TOTAL) != pass_flashing:
				continue
			if cull:
				var dx := enemy.x - view_cx
				var dz := enemy.z - view_cz
				if absf(dx * view_ux + dz * view_uz) > reach_u or absf(dx * view_uz - dz * view_ux) > reach_v:
					continue
			_draw_wreck(enemy, time_s)
	for batch: SimMath.InstanceBatch in _batches.values():
		batch.commit()
	for batch: SimMath.InstanceBatch in _wreck_batches.values():
		batch.commit()
	_riders.commit()
	_legs.commit()
	_arms.commit()
	_pipes.commit()
	_bottles.commit()
	monsters.finish_render(time_s)


func _draw_enemy(enemy: Enemy, time_s: float) -> void:
	var spec := enemy.spec
	var is_bike := spec.kind == "bike"
	var loose := maxf(maxf(enemy.blind, enemy.reel), enemy.oil_slip * 0.9) * spec.sway
	var yaw := enemy.heading + sin(enemy.sway_phase + 1.3) * SWAY_FISHTAIL * loose
	var slope := DesertTerrain.sample_slope(enemy.x, enemy.z, yaw, spec.half_length, spec.half_width)
	var net_struggle := 0.035 * sin(time_s * 38.0 + enemy.flank * 13.0) if enemy.net_timer > 0.0 else 0.0
	var shake := enemy.flinch * 0.07 * sin(time_s * 55.0 + enemy.flank * 9.0) + net_struggle
	var lean := clampf((enemy.vx * cos(enemy.heading) - enemy.vz * sin(enemy.heading)) * 0.02, -0.3, 0.3)
	var sway := sin(enemy.sway_phase) * (BIKE_SWAY_ROLL if is_bike else CAR_SWAY_ROLL) * loose
	var akira := enemy.akira_blend if is_bike else 0.0
	var akira_roll := -enemy.akira_dir * AKIRA_LEAN_ANGLE * akira
	var effective_lean := lerpf(lean, akira_roll, akira)
	var roll := slope.z + effective_lean + sway + shake
	var bike_lift := 0.08 * akira
	(_batches[spec.id] as SimMath.InstanceBatch).push(
		enemy.x, slope.x + bike_lift, enemy.z, yaw, slope.y, roll, 1.0 + shake, 1.0 - shake, 1.0 + shake
	)
	if not is_bike:
		return

	var blind := SimMath.smoothstep_f(0.0, 1.0, enemy.blind)
	var wiggle := time_s * 11.0 + enemy.flank * 9.0
	var mount := SimMath.sim_transform(enemy.x, slope.x + bike_lift, enemy.z, yaw, slope.y, roll, 1.0, 1.0, 1.0)
	var seat_yaw := sin(wiggle * 0.73) * RIDER_WIGGLE_YAW * blind
	var seat_pitch := RIDER_RECOIL * blind
	var seat_roll := sin(wiggle) * RIDER_WIGGLE_ROLL * blind

	# Akira slide rider posture: reclined back, looking into the slide direction, braced against the lean
	if akira > 0.001:
		seat_yaw += -enemy.akira_dir * 0.44 * akira
		seat_pitch += -0.32 * akira
		seat_roll += enemy.akira_dir * 0.28 * akira

	var weapon_side := enemy.pipe_side
	var choking := enemy.blind >= BLIND_NO_THROW
	if not choking and akira < 0.35:
		match enemy.pipe_state:
			PIPE_WINDUP:
				var u := SimMath.smoothstep_f(0.0, 1.0, 1.0 - clampf(enemy.pipe_timer / PIPE_WINDUP_SECONDS, 0.0, 1.0))
				seat_yaw -= weapon_side * 0.32 * u
				seat_pitch -= 0.14 * u
			PIPE_FOLLOW:
				var f := clampf(enemy.pipe_timer / PIPE_FOLLOW_SECONDS, 0.0, 1.0)
				seat_yaw += weapon_side * 0.35 * f
				seat_roll += weapon_side * 0.14 * f

	var seat := _riders.push_under(
		mount,
		Models.RIDER_SEAT.x, Models.RIDER_SEAT.y, Models.RIDER_SEAT.z,
		seat_yaw, seat_pitch, seat_roll,
		1.0, 1.0, 1.0,
	)

	for side: float in [-1.0, 1.0]:
		var leg_yaw := 0.0
		var leg_pitch := 0.0
		var leg_roll := 0.0
		var leg_sz := 1.0
		if akira > 0.001:
			if side * enemy.akira_dir > 0.0:
				# Inside leg kicks out and extends down to plant the boot on the desert floor
				leg_yaw = side * 0.78 * akira
				leg_pitch = 0.44 * akira
				leg_roll = -side * 0.42 * akira
				leg_sz = lerpf(1.0, 1.22, akira)
			else:
				# Outside leg braces tight against the bike frame
				leg_pitch = -0.10 * akira
		_legs.push_under(
			seat,
			side * Models.RIDER_HIP.x, Models.RIDER_HIP.y, Models.RIDER_HIP.z,
			leg_yaw, leg_pitch, leg_roll,
			1.0, 1.0, leg_sz,
		)

	var has_pipe_in_hand := (not choking) and (akira < 0.35) and (enemy.pipe_state == PIPE_WINDUP or (enemy.pipe_state == PIPE_IDLE and enemy.pipe_cooldown <= PIPE_REDRAW_SECONDS))
	for side: float in [-1.0, 1.0]:
		var arm_yaw := side * lerpf(ARM_GRIP_YAW, ARM_COVER_YAW, blind)
		var arm_pitch := lerpf(ARM_GRIP_PITCH, ARM_COVER_PITCH, blind) + (sin(wiggle * 1.7 + side) * ARM_RUB - side * 0.07) * blind
		var arm_len := lerpf(ARM_GRIP_LENGTH, ARM_COVER_LENGTH, blind)
		var is_throw_arm := (side * weapon_side > 0.0) and not choking and akira < 0.35

		var pipe_yaw := 0.0
		var pipe_pitch := 0.0

		if is_throw_arm:
			match enemy.pipe_state:
				PIPE_IDLE:
					if has_pipe_in_hand:
						# Hold a metal pipe ready off the grip
						arm_yaw = side * 0.45
						arm_pitch = 0.30
						arm_len = 1.0
						pipe_yaw = side * 0.2
						pipe_pitch = -0.65
				PIPE_WINDUP:
					# Cock throwing arm high and back behind shoulder to hurl the pipe
					var u := SimMath.smoothstep_f(0.0, 1.0, 1.0 - clampf(enemy.pipe_timer / PIPE_WINDUP_SECONDS, 0.0, 1.0))
					arm_yaw = side * lerpf(0.45, 2.05, u)
					arm_pitch = lerpf(0.30, -1.05, u)
					arm_len = 1.08
					pipe_yaw = side * lerpf(0.2, 0.35, u)
					pipe_pitch = lerpf(-0.65, 0.35, u)
				PIPE_FOLLOW:
					# Whipped forward after release (empty-handed while pipe flies)
					var f := clampf(enemy.pipe_timer / PIPE_FOLLOW_SECONDS, 0.0, 1.0)
					arm_yaw = side * lerpf(ARM_GRIP_YAW, 1.15, f)
					arm_pitch = lerpf(ARM_GRIP_PITCH, -0.05, f)
					arm_len = lerpf(ARM_GRIP_LENGTH, 1.18, f)

		if akira > 0.001 and not choking:
			# Both hands locked hard on the handlebars while leaning back into the slide
			arm_yaw = lerpf(arm_yaw, side * 0.16 + enemy.akira_dir * 0.22, akira)
			arm_pitch = lerpf(arm_pitch, 0.56, akira)
			arm_len = lerpf(arm_len, 1.24, akira)

		var arm_xform := _arms.push_under(
			seat,
			side * Models.RIDER_SHOULDER.x, Models.RIDER_SHOULDER.y, Models.RIDER_SHOULDER.z,
			arm_yaw, arm_pitch, 0.0,
			1.0, 1.0, arm_len,
		)

		if is_throw_arm and has_pipe_in_hand:
			(_bottles if spec.molotov else _pipes).push_under(arm_xform, 0.0, 0.0, 0.72, pipe_yaw, pipe_pitch, 0.0, 1.0, 1.0, 1.0)


static func _wreck_flash_custom(wreck_age: float) -> Color:
	if wreck_age < WRECK_FLASH_TOTAL:
		var cycle_t := fmod(maxf(0.0, wreck_age), WRECK_FLASH_PERIOD)
		if cycle_t < WRECK_FLASH_ON:
			var u := cycle_t / WRECK_FLASH_ON
			var flash := 1.0 - SimMath.smoothstep_f(0.75, 1.0, u) * 0.15
			var white_core := 1.0 - SimMath.smoothstep_f(0.18, 0.50, u)
			return Color(flash, white_core, 0.0, 0.0)
		return Color(0.0, 0.0, 1.0, 0.0)
	return Color(0.0, 0.0, 0.0, 1.0)


func _draw_wreck(enemy: Enemy, time_s: float) -> void:
	var spec := enemy.spec
	var slope := DesertTerrain.sample_slope(enemy.x, enemy.z, enemy.heading, spec.half_length, spec.half_width)
	var shake := enemy.flinch * 0.07 * sin(time_s * 55.0 + enemy.flank * 9.0)
	var lift := spec.half_width * absf(sin(enemy.tilt))
	var custom := _wreck_flash_custom(enemy.wreck_age)
	var pop := 1.0 + WRECK_FLASH_SCALE_POP * custom.r
	var batch := _wreck_batches[spec.id] as SimMath.InstanceBatch
	batch.push(
		enemy.x, slope.x + lift, enemy.z, enemy.heading, slope.y, slope.z + enemy.tilt + shake,
		(1.0 + shake) * pop, (1.0 - shake) * pop, (1.0 + shake) * pop,
	)
	batch.set_custom(custom)


# Every maneuver transition restarts the state's clock.
static func _enter_ai(enemy: Enemy, state: int) -> void:
	enemy.ai_state = state
	enemy.ai_timer = 0.0


func _steer(enemy: Enemy, dt: float, car: CarBody, stats: Upgrades.Stats, world: World, on_akira: Callable = Callable()) -> void:
	if enemy.spec.kind == "bike":
		_steer_bike(enemy, dt, car, stats, world, on_akira)
	else:
		_steer_car(enemy, dt, car, stats, world)


func _steer_car(enemy: Enemy, dt: float, car: CarBody, stats: Upgrades.Stats, world: World) -> void:
	var spec := enemy.spec
	enemy.ai_timer += dt

	var pfx := sin(car.heading)
	var pfz := cos(car.heading)
	var prx := pfz
	var prz := -pfx

	var rel_x := enemy.x - car.x
	var rel_z := enemy.z - car.z
	var distance := sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001
	var along := rel_x * pfx + rel_z * pfz
	var across := rel_x * prx + rel_z * prz
	var arc := spec.ram_arc

	var lead := clampf(distance / maxf(14.0, spec.speed), 0.08, 0.75)
	var pred_x := car.x + car.vx * lead
	var pred_z := car.z + car.vz * lead

	var target_x := pred_x
	var target_z := pred_z
	var speed_mult := 1.0

	match enemy.ai_state:
		AI_SETUP:
			# Choose the flank we are already closer to if clearly to one side
			if absf(across) > 3.5:
				enemy.ai_side = signf(across)
			# Stage off the player's chosen flank slightly ahead so we can turn in perpendicular to T-bone
			var stage_out := arc * 0.95
			var stage_ahead := arc * 0.45
			target_x = pred_x + prx * (enemy.ai_side * stage_out) + pfx * stage_ahead
			target_z = pred_z + prz * (enemy.ai_side * stage_out) + pfz * stage_ahead

			var in_flank_band := absf(across) > 5.0 and absf(along) < arc * 1.15 and distance < arc * 1.65
			var to_player_x := -rel_x / distance
			var to_player_z := -rel_z / distance
			var fx := sin(enemy.heading)
			var fz := cos(enemy.heading)
			var facing_player := fx * to_player_x + fz * to_player_z
			if (in_flank_band and facing_player > 0.25) or (distance < arc * 1.1 and enemy.ai_timer > 1.2) or enemy.ai_timer > 4.5:
				_enter_ai(enemy, AI_CHARGE)

		AI_CHARGE:
			# Full-speed frontal ram aimed at the player's center/flank
			var charge_lead := clampf(distance / maxf(16.0, spec.speed * 1.1), 0.04, 0.55)
			target_x = car.x + car.vx * charge_lead
			target_z = car.z + car.vz * charge_lead
			speed_mult = 1.12

			var fx := sin(enemy.heading)
			var fz := cos(enemy.heading)
			var passed := ((-rel_x) * fx + (-rel_z) * fz) < -2.5 and distance < arc
			if passed or enemy.ai_timer > 3.2:
				_enter_ai(enemy, AI_RECOVER)

		AI_RECOVER:
			# Swing wide away from the player to build speed and line up a fresh flank run
			var recover_time := 1.1 + (arc - 12.0) * 0.045
			var out_x := rel_x / distance
			var out_z := rel_z / distance
			var fx := sin(enemy.heading)
			var fz := cos(enemy.heading)
			target_x = enemy.x + (out_x * 0.75 + fx * 0.65) * arc
			target_z = enemy.z + (out_z * 0.75 + fz * 0.65) * arc
			if enemy.ai_timer >= recover_time or distance > arc * 1.45:
				_enter_ai(enemy, AI_SETUP)
				if absf(across) > 2.5:
					enemy.ai_side = signf(across)
				else:
					enemy.ai_side = -enemy.ai_side

	_drive_toward(enemy, dt, target_x, target_z, stats, world, speed_mult, enemy.ai_state == AI_CHARGE)


func _steer_bike(enemy: Enemy, dt: float, car: CarBody, stats: Upgrades.Stats, world: World, on_akira: Callable = Callable()) -> void:
	var spec := enemy.spec
	enemy.ai_timer += dt

	if enemy.akira_state == AKIRA_SLIDING:
		var spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
		if spd > 4.0 and enemy.blind < BLIND_SLIDE_UNSIGHTED:
			var vel_angle := atan2(enemy.vx, enemy.vz)
			world.steer_around_obstacles(
				enemy.x, enemy.z, vel_angle, vel_angle, spec.radius,
				spd, spec.mass, spec.turn, 10.0, enemy.avoid_side, _avoid,
			)
			if _avoid.avoiding:
				# Abort the slide early if sliding toward an obstacle so the bike can swerve clear
				end_akira_slide(enemy)
		if enemy.akira_state == AKIRA_SLIDING:
			_step_akira_slide(enemy, dt, stats)
			return

	var pfx := sin(car.heading)
	var pfz := cos(car.heading)
	var prx := pfz
	var prz := -pfx

	var rel_x := enemy.x - car.x
	var rel_z := enemy.z - car.z
	var distance := sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001
	var along := rel_x * pfx + rel_z * pfz
	var across := rel_x * prx + rel_z * prz

	var lead := clampf(distance / maxf(16.0, spec.speed), 0.05, 0.55)
	var pred_x := car.x + car.vx * lead
	var pred_z := car.z + car.vz * lead

	var target_x := pred_x
	var target_z := pred_z
	var speed_mult := 1.0
	var just_peeled := false

	match enemy.ai_state:
		AI_SETUP:
			if absf(across) > 2.5:
				enemy.ai_side = signf(across)
			if spec.molotov:
				# Make for the stand-off line out on the flank; within throwing range is close enough
				target_x = pred_x + prx * (enemy.ai_side * MOLOTOV_BIKE_STANDOFF) + pfx * MOLOTOV_BIKE_AHEAD
				target_z = pred_z + prz * (enemy.ai_side * MOLOTOV_BIKE_STANDOFF) + pfz * MOLOTOV_BIKE_AHEAD
				if distance < MOLOTOV_BIKE_RANGE_MAX - 2.0 or enemy.ai_timer > 3.5:
					_enter_ai(enemy, AI_CHARGE)
			else:
				# Stage behind and offset from the player's flank to swoop in close for a pipe throw
				target_x = pred_x + prx * (enemy.ai_side * 7.5) - pfx * 5.5
				target_z = pred_z + prz * (enemy.ai_side * 7.5) - pfz * 5.5
				if distance < 16.5 or enemy.ai_timer > 3.5:
					_enter_ai(enemy, AI_CHARGE)

		AI_CHARGE:
			if spec.molotov:
				# Ride that line at the car's pace until the bottle is away (the throw itself moves on to RECOVER)
				target_x = pred_x + prx * (enemy.ai_side * MOLOTOV_BIKE_STANDOFF) + pfx * (MOLOTOV_BIKE_AHEAD + 3.0)
				target_z = pred_z + prz * (enemy.ai_side * MOLOTOV_BIKE_STANDOFF) + pfz * (MOLOTOV_BIKE_AHEAD + 3.0)
				speed_mult = clampf(maxf(spec.speed * 0.85, car.speed + 3.0) / spec.speed, 0.8, 1.12)
				if enemy.ai_timer > MOLOTOV_BIKE_HOLD_SECONDS:
					_enter_ai(enemy, AI_RECOVER)
					just_peeled = true
			else:
				# Swoop close alongside the player's flank (close-quarters melee-like skirmish feel)
				target_x = pred_x + prx * (enemy.ai_side * PIPE_PASS_OFFSET) + pfx * 6.0
				target_z = pred_z + prz * (enemy.ai_side * PIPE_PASS_OFFSET) + pfz * 6.0
				var desired_spd := maxf(spec.speed * 0.9, car.speed + 6.0)
				speed_mult = clampf(desired_spd / spec.speed, 0.8, 1.12)
				if along > 6.5 or enemy.ai_timer > 2.8:
					_enter_ai(enemy, AI_RECOVER)
					just_peeled = true

		AI_RECOVER:
			if enemy.ai_timer <= dt * 1.6:
				just_peeled = true
			if spec.molotov:
				# Swing wider still while the next bottle is lit, then come back to the line
				var peel := MOLOTOV_BIKE_STANDOFF + MOLOTOV_BIKE_PEEL
				target_x = car.x + prx * (enemy.ai_side * peel) + pfx * MOLOTOV_BIKE_AHEAD
				target_z = car.z + prz * (enemy.ai_side * peel) + pfz * MOLOTOV_BIKE_AHEAD
				if enemy.ai_timer >= MOLOTOV_BIKE_PEEL_SECONDS:
					_enter_ai(enemy, AI_SETUP)
			else:
				# Peel outward away from the player before looping back for another pass
				target_x = car.x + prx * (enemy.ai_side * 15.0) + pfx * 11.0
				target_z = car.z + prz * (enemy.ai_side * 15.0) + pfz * 11.0
				if enemy.ai_timer >= 1.45 or distance > 16.5:
					_enter_ai(enemy, AI_SETUP)
					if randf() < 0.35:
						enemy.ai_side = -enemy.ai_side

	# Active nose-avoidance: if bike is right in front of the player's bumper, swerve outward
	if along > 0.5 and along < 12.5 and absf(across) < 4.2:
		var dodge_side := signf(across) if absf(across) > 0.4 else enemy.ai_side
		target_x += prx * (dodge_side * 10.0)
		target_z += prz * (dodge_side * 10.0)

	# Stylish Akira slide trigger: whip broadside on sharp reversals, dodges, or post-pass peel-outs
	# Only trigger when not actively weaving around an obstacle
	if enemy.akira_cooldown <= 0.0 and enemy.avoid_state == AVOID_FREE and enemy.blind < BLIND_NO_AKIRA and enemy.reel < REEL_NO_AKIRA and enemy.oil_slip < OIL_NO_AKIRA and enemy.pipe_state != PIPE_WINDUP and distance < AKIRA_VISIBLE_RANGE:
		var spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
		if spd >= AKIRA_MIN_SPEED:
			var vel_angle := atan2(enemy.vx, enemy.vz)
			var desired := atan2(target_x - enemy.x, target_z - enemy.z)
			var turn_err := SimMath.wrap_angle(desired - vel_angle)
			var can_slide := absf(turn_err) >= AKIRA_MIN_TURN_ERR or (just_peeled and spd >= 16.0 and randf() < 0.62)
			if can_slide:
				# Verify clear space ahead before committing to a broadside slide
				world.steer_around_obstacles(
					enemy.x, enemy.z, vel_angle, vel_angle, spec.radius,
					spd, spec.mass, spec.turn, 12.0, 0.0, _avoid,
				)
				if not _avoid.avoiding:
					if absf(turn_err) >= AKIRA_MIN_TURN_ERR:
						_begin_akira_slide(enemy, signf(turn_err), on_akira)
					else:
						var peel_dir := enemy.ai_side if (distance < 8.5 and along > 0.0) else (signf(turn_err) if absf(turn_err) > 0.25 else enemy.ai_side)
						_begin_akira_slide(enemy, peel_dir, on_akira)
					_step_akira_slide(enemy, dt, stats)
					return

	_drive_toward(enemy, dt, target_x, target_z, stats, world, speed_mult, false)


func _begin_akira_slide(enemy: Enemy, dir: float, on_akira: Callable) -> void:
	enemy.akira_dir = 1.0 if dir >= 0.0 else -1.0
	enemy.akira_duration = randf_range(AKIRA_DURATION_MIN, AKIRA_DURATION_MAX)
	enemy.akira_state = AKIRA_SLIDING
	enemy.akira_timer = enemy.akira_duration
	enemy.akira_cooldown = randf_range(AKIRA_COOLDOWN_MIN, AKIRA_COOLDOWN_MAX)
	enemy.akira_dust_timer = 0.0
	enemy.akira_spark_timer = 0.0
	if on_akira.is_valid():
		on_akira.call(enemy)


# The single way out of a slide before its timer runs down.
static func end_akira_slide(enemy: Enemy) -> void:
	enemy.akira_state = AKIRA_OFF
	enemy.akira_timer = 0.0


func _step_akira_slide(enemy: Enemy, dt: float, stats: Upgrades.Stats) -> void:
	var spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
	if enemy.blind >= BLIND_SLIDE_ABORT or enemy.reel >= REEL_SLIDE_ABORT or enemy.oil_slip >= OIL_SLIDE_ABORT or spd < AKIRA_ABORT_SPEED:
		end_akira_slide(enemy)
		return

	enemy.akira_timer = maxf(0.0, enemy.akira_timer - dt)
	if enemy.akira_timer <= 0.0:
		# Ran its course. This last step still plays out, at full progress.
		enemy.akira_state = AKIRA_OFF
	var prog := 1.0 - enemy.akira_timer / maxf(0.01, enemy.akira_duration)

	# Curve velocity smoothly along the turn arc while scrubbing speed broadside
	var vel_angle := atan2(enemy.vx, enemy.vz)
	var arc_delta := enemy.akira_dir * AKIRA_ARC_RATE * (1.0 - 0.35 * prog) * dt
	vel_angle += arc_delta

	var drag := AKIRA_BRAKE_DRAG * (1.15 if enemy.slow_timer > 0.0 else 1.0)
	var new_spd := spd * exp(-drag * dt)
	enemy.vx = sin(vel_angle) * new_spd
	enemy.vz = cos(vel_angle) * new_spd

	# Whip bike broadside (~81 deg) to the velocity vector, then straighten on exit
	var target_slip := AKIRA_SLIP_ANGLE * (1.0 if prog < AKIRA_EXIT_AT else lerpf(1.0, 0.25, (prog - AKIRA_EXIT_AT) / AKIRA_EXIT_SPAN))
	var target_heading := vel_angle + enemy.akira_dir * target_slip
	var h_err := SimMath.wrap_angle(target_heading - enemy.heading)
	enemy.heading += clampf(h_err, -AKIRA_WHIP_RATE * dt, AKIRA_WHIP_RATE * dt)

	# Kick throttle on the tail end of the slide so the bike snaps out cleanly
	if prog > AKIRA_EXIT_AT:
		var exit_push := ((prog - AKIRA_EXIT_AT) / AKIRA_EXIT_SPAN) * enemy.spec.accel * 1.15 * dt
		if enemy.slow_timer > 0.0:
			exit_push *= 1.0 - stats.ash_slow
		enemy.vx += sin(enemy.heading) * exit_push
		enemy.vz += cos(enemy.heading) * exit_push


func _update_akira_fx(enemy: Enemy, dt: float, car: CarBody, smoke: SmokeSystem, on_scrape: Callable) -> void:
	if enemy.akira_state == AKIRA_SLIDING:
		var prog := 1.0 - enemy.akira_timer / maxf(0.01, enemy.akira_duration)
		var target_blend := 1.0 if prog < AKIRA_FX_FADE_AT else clampf((1.0 - prog) / AKIRA_FX_FADE_SPAN, 0.0, 1.0)
		enemy.akira_blend = SimMath.damp(enemy.akira_blend, target_blend, 18.0 if target_blend > enemy.akira_blend else 10.0, dt)
	else:
		enemy.akira_blend = SimMath.damp(enemy.akira_blend, 0.0, 10.0, dt)
		return

	if absf(enemy.x - car.x) > DUST_VISIBLE_RANGE or absf(enemy.z - car.z) > DUST_VISIBLE_RANGE:
		return

	var spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
	if spd < 5.0:
		return

	var fx := sin(enemy.heading)
	var fz := cos(enemy.heading)
	var rx := fz
	var rz := -fx

	# Stylized dust/tire plumes blasting off both front and rear tires opposite the slide
	enemy.akira_dust_timer -= dt
	if enemy.akira_dust_timer <= 0.0:
		enemy.akira_dust_timer = AKIRA_DUST_INTERVAL
		for wheel_z: float in [0.85, -0.80]:
			var wx := enemy.x + fx * wheel_z
			var wz := enemy.z + fz * wheel_z
			smoke.emit(
				SmokeSystem.PUFF_DUST,
				wx + SimMath.rand_signed(0.18),
				DesertTerrain.ground_height(wx, wz) + 0.28,
				wz + SimMath.rand_signed(0.18),
				enemy.vx * 0.15 + rx * (enemy.akira_dir * 2.2) + SimMath.rand_signed(0.9),
				randf_range(1.1, 2.3),
				enemy.vz * 0.15 + rz * (enemy.akira_dir * 2.2) + SimMath.rand_signed(0.9),
				randf_range(0.55, 0.85),
				1.25,
				randf_range(0.85, 1.35),
				0.68,
				0.35,
			)

	# Sparks spraying from the dragging boot / low footpeg
	enemy.akira_spark_timer -= dt
	if enemy.akira_spark_timer <= 0.0 and spd > 8.5:
		enemy.akira_spark_timer = AKIRA_SPARK_INTERVAL
		if on_scrape.is_valid():
			on_scrape.call(enemy)


func _update_enemy_tracks(enemy: Enemy, car: CarBody, tracks: SkidTracks, track_time: float, wrecked: bool) -> void:
	if absf(enemy.x - car.x) > TRACK_VISIBLE_RANGE or absf(enemy.z - car.z) > TRACK_VISIBLE_RANGE:
		_stop_enemy_tracks(enemy)
		return

	var spec := enemy.spec
	var is_bike := spec.kind == "bike"
	var spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
	var side_slip := absf(enemy.vx * cos(enemy.heading) - enemy.vz * sin(enemy.heading))
	var slip_ratio := side_slip / (spd + 1.0)

	var is_akira := is_bike and not wrecked and enemy.akira_blend > 0.25 and spd > 4.0
	var drifting := false
	var heavy := false
	var intensity := 0.0

	if wrecked:
		drifting = spd > 3.5
		heavy = spd > 5.5
		intensity = clampf(spd / 12.0, 0.35, 1.0)
	elif is_akira:
		drifting = true
		heavy = true
		intensity = lerpf(0.75, 1.3, enemy.akira_blend) * clampf(spd / 12.0, 0.5, 1.0)
	else:
		drifting = (spd > 5.0 and side_slip > ENEMY_TRACK_SLIP_SPEED and slip_ratio > ENEMY_TRACK_SLIP_RATIO) or (enemy.oil_slip > 0.25 and spd > 4.0)
		heavy = drifting and (side_slip > ENEMY_TRACK_HEAVY_SLIP or enemy.blind > BLIND_NO_AKIRA or enemy.reel > REEL_NO_AKIRA or enemy.oil_slip > 0.25)
		intensity = clampf((side_slip - ENEMY_TRACK_SLIP_SPEED) / 8.0, 0.28, 1.0)
		if enemy.oil_slip > 0.25:
			intensity = maxf(intensity, 0.55 + 0.45 * enemy.oil_slip)

	if not drifting:
		_stop_enemy_tracks(enemy)
		return

	# Most enemies are not sliding on any given frame, so the wheel frame is
	# only worked out once we know there is a mark to lay.
	var loose := maxf(enemy.blind, enemy.reel) * spec.sway
	var yaw := enemy.heading + (0.0 if wrecked else sin(enemy.sway_phase + 1.3) * SWAY_FISHTAIL * loose)
	var fx := sin(yaw)
	var fz := cos(yaw)
	enemy.track_any = true

	if is_bike:
		# Slot 0: rear wheel, Slot 1: front wheel (Akira/heavy/wreck), Slot 2: dragging boot (Akira)
		_mark_enemy_wheel(enemy, 0, enemy.x - fx * 0.80, enemy.z - fz * 0.80, 0.12, true, intensity, tracks, track_time)
		_mark_enemy_wheel(enemy, 1, enemy.x + fx * 0.85, enemy.z + fz * 0.85, 0.10, heavy, intensity * 0.92, tracks, track_time)
		var boot_on := is_akira and enemy.akira_blend > 0.42
		var boot_across := enemy.akira_dir * 0.68
		_mark_enemy_wheel(enemy, 2, enemy.x + fx * 0.05 + fz * boot_across, enemy.z + fz * 0.05 - fx * boot_across, 0.07, boot_on, intensity * 0.65, tracks, track_time)
		enemy.track_active[3] = 0
		return

	var rear_x := 1.0
	var rear_z := -1.05
	var front_x := 0.95
	var front_z := 1.05
	var half_w := 0.16
	match spec.kind:
		"interceptor":
			rear_x = 1.0
			rear_z = -1.30
			front_x = 0.95
			front_z = 1.30
			half_w = 0.16
		"truck":
			rear_x = 1.2
			rear_z = -2.2
			front_x = 1.2
			front_z = 1.8
			half_w = 0.21
		"rig":
			rear_x = 1.45
			rear_z = -4.3
			front_x = 1.45
			front_z = 3.6
			half_w = 0.25

	# Rear axle (always marks while drifting)
	_mark_enemy_wheel(enemy, 0, enemy.x + fx * rear_z - fz * rear_x, enemy.z + fz * rear_z + fx * rear_x, half_w, true, intensity, tracks, track_time)
	_mark_enemy_wheel(enemy, 1, enemy.x + fx * rear_z + fz * rear_x, enemy.z + fz * rear_z - fx * rear_x, half_w, true, intensity, tracks, track_time)
	# Front axle (marks on heavy drifts, smoke fishtails, and spinning wrecks)
	_mark_enemy_wheel(enemy, 2, enemy.x + fx * front_z - fz * front_x, enemy.z + fz * front_z + fx * front_x, half_w * 0.88, heavy, intensity * 0.78, tracks, track_time)
	_mark_enemy_wheel(enemy, 3, enemy.x + fx * front_z + fz * front_x, enemy.z + fz * front_z - fx * front_x, half_w * 0.88, heavy, intensity * 0.78, tracks, track_time)


func _stop_enemy_tracks(enemy: Enemy) -> void:
	if enemy.track_any:
		enemy.track_active.fill(0)
		enemy.track_any = false


func _mark_enemy_wheel(
	enemy: Enemy,
	slot: int,
	wx: float,
	wz: float,
	half_width: float,
	sliding: bool,
	intensity: float,
	tracks: SkidTracks,
	track_time: float,
) -> void:
	if not sliding:
		enemy.track_active[slot] = 0
		return
	if enemy.track_active[slot] == 0:
		enemy.track_heads[slot] = Vector2(wx, wz)
		enemy.track_times[slot] = track_time
		enemy.track_intensities[slot] = intensity
		enemy.track_active[slot] = 1
		return
	var prev := enemy.track_heads[slot]
	var dx := wx - prev.x
	var dz := wz - prev.y
	if dx * dx + dz * dz < tracks.min_step * tracks.min_step:
		return
	tracks.add_segment(prev.x, prev.y, wx, wz, half_width, enemy.track_times[slot], track_time, enemy.track_intensities[slot], intensity)
	enemy.track_heads[slot] = Vector2(wx, wz)
	enemy.track_times[slot] = track_time
	enemy.track_intensities[slot] = intensity


func _drive_toward(
	enemy: Enemy,
	dt: float,
	target_x: float,
	target_z: float,
	stats: Upgrades.Stats,
	world: World,
	speed_mult: float,
	charging_target: bool,
) -> void:
	var spec := enemy.spec
	var loose := maxf(enemy.blind, enemy.reel) * spec.sway
	var tdx := target_x - enemy.x
	var tdz := target_z - enemy.z
	var target_dist := sqrt(tdx * tdx + tdz * tdz)
	var base_desired := atan2(tdx, tdz)
	var avoid_speed := 1.0
	var is_avoiding := false

	# Clear-sighted enemies actively steer around rocks, walls, outposts, barrels, and sturdy trees;
	# smoke-blinded enemies lose obstacle awareness and can crash into terrain
	var sight := clampf(1.0 - enemy.blind * BLIND_SIGHT_LOSS, 0.0, 1.0)
	if sight > SIGHT_MIN:
		var cur_spd := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
		var look_cap := target_dist + 1.0 if charging_target else 999.0
		if not enemy.avoid_cached or ((enemy.avoid_phase + _frame) & 1) == 0:
			var prev_side := enemy.avoid_side if enemy.avoid_state == AVOID_COMMITTED else 0.0
			world.steer_around_obstacles(
				enemy.x,
				enemy.z,
				enemy.heading,
				base_desired,
				spec.radius,
				maxf(cur_spd, spec.speed * 0.6),
				spec.mass,
				spec.turn,
				look_cap,
				prev_side,
				_avoid,
			)
			enemy.avoid_cached = true
			enemy.avoid_hit = _avoid.avoiding
			enemy.avoid_delta = SimMath.wrap_angle(_avoid.heading - base_desired)
			enemy.avoid_speed = _avoid.speed_factor
			enemy.avoid_bias = _avoid.side_bias
		if enemy.avoid_hit:
			is_avoiding = true
			base_desired = SimMath.wrap_angle(base_desired + enemy.avoid_delta * sight)
			avoid_speed = lerpf(1.0, enemy.avoid_speed, sight)
			enemy.avoid_side = enemy.avoid_bias
			_commit_avoid(enemy, AVOID_SIGHT_SECONDS)
		else:
			_tick_avoid(enemy, dt)
			if enemy.avoid_state == AVOID_FREE:
				enemy.avoid_side = 0.0
	else:
		_tick_avoid(enemy, dt)
		enemy.avoid_cached = false

	var desired := base_desired + sin(enemy.sway_phase) * SWAY_ANGLE * loose
	if enemy.brimstone_timer > 0.0 and stats.brimstone_sway > 0.0:
		desired += sin(enemy.sway_phase * 1.9) * 0.42 * stats.brimstone_sway
	if enemy.mix_timer > 0.0 and enemy.mix_sway > 0.0:
		desired += sin(enemy.sway_phase * 2.3) * 0.36 * enemy.mix_sway
	var err := SimMath.wrap_angle(desired - enemy.heading)
	var turn_boost := 1.25 if is_avoiding and sight > SIGHT_SHARP else 1.0
	var chill_factor := (1.0 - stats.coolant_chill) if enemy.chill_timer > 0.0 else 1.0
	var turn := 0.0 if enemy.seize_timer > 0.0 else spec.turn * turn_boost * dt * (1.0 - REEL_STEER_LOSS * enemy.reel) * (1.0 - 0.55 * enemy.oil_slip) * chill_factor
	enemy.heading += clampf(err, -turn, turn)

	var fx := sin(enemy.heading)
	var fz := cos(enemy.heading)
	var cap := spec.speed * speed_mult * avoid_speed
	if enemy.blind_timer > 0.0:
		cap *= BLINDED_SPEED_FACTOR
	if enemy.slow_timer > 0.0:
		cap *= 1.0 - stats.ash_slow
	if enemy.ferro_timer > 0.0:
		cap *= 1.0 - stats.ferro_drag
	if enemy.mix_timer > 0.0 and enemy.mix_drag > 0.0:
		cap *= 1.0 - minf(0.45, enemy.mix_drag)
	if enemy.pitch_timer > 0.0:
		cap *= 0.45
	if absf(err) > 1.2:
		cap *= 0.65
	var eff_accel := spec.accel * (1.0 - OIL_ACCEL_LOSS * enemy.oil_slip) * chill_factor
	if enemy.vapor_timer > 0.0:
		eff_accel *= 0.75
	if enemy.resin_timer > 0.0:
		eff_accel *= 1.0 - stats.resin_drag
	if enemy.seize_timer > 0.0:
		eff_accel *= 0.15
	var forward := move_toward(enemy.vx * fx + enemy.vz * fz, cap, eff_accel * dt)
	var oil_grip_loss := 0.96 if enemy.black_ice_timer > 0.0 else maxf(stats.oil_slip, 0.8) * enemy.oil_slip
	var grip := spec.grip * (1.0 - SWAY_GRIP_LOSS * loose) * (1.0 - oil_grip_loss)
	var oil_kick := enemy.oil_spin_dir * OIL_SIDE_KICK * enemy.oil_slip * (0.4 + 0.6 * spec.sway) * dt
	var side_slip := (enemy.vx * fz - enemy.vz * fx + cos(enemy.sway_phase) * SWAY_KICK * loose * dt + oil_kick) * exp(-grip * dt)
	enemy.vx = fx * forward + fz * side_slip
	enemy.vz = fz * forward - fx * side_slip


func _dist_to_player_obb(px: float, pz: float, car: CarBody, stats: Upgrades.Stats) -> float:
	var pfx := sin(car.heading)
	var pfz := cos(car.heading)
	var prx := pfz
	var prz := -pfx
	var hl := PLAYER_HALF_LENGTH + (PLAYER_PLOW_EXTRA_LENGTH if stats.ram_front_armor > 0.0 else 0.0)
	var hw := PLAYER_HALF_WIDTH
	var dx := px - car.x
	var dz := pz - car.z
	var local_f := dx * pfx + dz * pfz
	var local_r := dx * prx + dz * prz
	var clamped_f := clampf(local_f, -hl, hl)
	var clamped_r := clampf(local_r, -hw, hw)
	var df := local_f - clamped_f
	var dr := local_r - clamped_r
	return sqrt(df * df + dr * dr)


static func _commit_avoid(enemy: Enemy, seconds: float) -> void:
	enemy.avoid_state = AVOID_COMMITTED
	enemy.avoid_timer = seconds


static func _tick_avoid(enemy: Enemy, dt: float) -> void:
	enemy.avoid_timer = maxf(0.0, enemy.avoid_timer - dt)
	if enemy.avoid_timer <= 0.0:
		enemy.avoid_state = AVOID_FREE


func _update_biker_pipe(
	enemy: Enemy,
	dt: float,
	car: CarBody,
	smoke: SmokeSystem,
	damage_scale: float,
	on_throw_pipe: Callable,
) -> void:
	enemy.pipe_cooldown = maxf(0.0, enemy.pipe_cooldown - dt)
	# Heavy smoke directly on the biker (or holding both bars during an Akira slide, or snared in a net) prevents throwing
	if enemy.blind >= BLIND_NO_THROW or enemy.akira_state == AKIRA_SLIDING or enemy.net_timer > 0.0:
		enemy.pipe_state = PIPE_IDLE
		enemy.pipe_timer = 0.0
		return

	var bfx := sin(enemy.heading)
	var bfz := cos(enemy.heading)
	var brx := bfz
	var brz := -bfx
	var to_car_x := car.x - enemy.x
	var to_car_z := car.z - enemy.z
	var dist := sqrt(to_car_x * to_car_x + to_car_z * to_car_z)

	match enemy.pipe_state:
		PIPE_IDLE:
			var side_dot := to_car_x * brx + to_car_z * brz
			if absf(side_dot) > 0.25:
				enemy.pipe_side = signf(side_dot)
			if enemy.pipe_cooldown > 0.0 or enemy.ai_state == AI_RECOVER:
				return
			var range_min := MOLOTOV_BIKE_RANGE_MIN if enemy.spec.molotov else PIPE_RANGE_MIN
			var range_max := MOLOTOV_BIKE_RANGE_MAX if enemy.spec.molotov else PIPE_RANGE_MAX
			if dist >= range_min and dist <= range_max and enemy.ai_state == AI_CHARGE:
				enemy.pipe_side = signf(side_dot) if absf(side_dot) > 0.1 else -enemy.ai_side
				enemy.pipe_state = PIPE_WINDUP
				enemy.pipe_timer = PIPE_WINDUP_SECONDS

		PIPE_WINDUP:
			enemy.pipe_timer -= dt
			if enemy.pipe_timer <= 0.0:
				_release_biker_pipe(enemy, car, smoke, damage_scale, on_throw_pipe)
				enemy.pipe_state = PIPE_FOLLOW
				enemy.pipe_timer = PIPE_FOLLOW_SECONDS
				enemy.pipe_cooldown = MOLOTOV_BIKE_COOLDOWN_SECONDS if enemy.spec.molotov else PIPE_COOLDOWN_SECONDS
				# Peel away after hurling the pipe during the drive-by pass
				_enter_ai(enemy, AI_RECOVER)

		PIPE_FOLLOW:
			enemy.pipe_timer -= dt
			if enemy.pipe_timer <= 0.0:
				enemy.pipe_state = PIPE_IDLE


# The torch a molotov bike carries on its pennant pole.
func _update_torch(enemy: Enemy, dt: float, smoke: SmokeSystem) -> void:
	enemy.torch_timer -= dt
	if enemy.torch_timer > 0.0:
		return
	enemy.torch_timer = MOLOTOV_BIKE_TORCH_INTERVAL * randf_range(0.8, 1.25)
	if not SimMath.in_view(enemy.x, enemy.z, 4.0):
		return
	var tx := enemy.x - sin(enemy.heading) * 1.1
	var tz := enemy.z - cos(enemy.heading) * 1.1
	smoke.emit(
		SmokeSystem.PUFF_FIRE,
		tx, DesertTerrain.ground_height(tx, tz) + 2.25, tz,
		enemy.vx * 0.55, randf_range(0.8, 1.6), enemy.vz * 0.55,
		0.3, 0.55, randf_range(0.24, 0.36), 0.8, 1.6,
	)


func _release_biker_pipe(
	enemy: Enemy,
	car: CarBody,
	smoke: SmokeSystem,
	damage_scale: float,
	on_throw_pipe: Callable,
) -> void:
	if enemy.spec.molotov:
		_release_biker_molotov(enemy, car, smoke, damage_scale)
		return
	if not on_throw_pipe.is_valid():
		return
	var bfx := sin(enemy.heading)
	var bfz := cos(enemy.heading)
	var brx := bfz
	var brz := -bfx

	var hx := enemy.x + brx * (enemy.pipe_side * 0.55) + bfx * 0.35
	var hz := enemy.z + brz * (enemy.pipe_side * 0.55) + bfz * 0.35
	var hy := DesertTerrain.ground_height(hx, hz) + 1.55

	var dx := car.x - hx
	var dz := car.z - hz
	var dist := maxf(0.5, sqrt(dx * dx + dz * dz))

	# Check whether drift smoke obscures line of sight between biker and player
	var obscuration := smoke.obscuration_along_ray(enemy.x, enemy.z, car.x, car.z)
	var obscured := obscuration >= PIPE_SMOKE_LOS_THRESHOLD or enemy.blind >= BLIND_WILD_THROW or enemy.oil_slip >= 0.35

	var pvx := 0.0
	var pvy := 0.0
	var pvz := 0.0
	var throw_yaw := atan2(dx, dz)

	if not obscured:
		# Clear line of sight: lead the player's car cleanly with tight accuracy
		var est_t := clampf(dist / PIPE_THROW_SPEED, 0.08, 0.7)
		var aim_x := car.x + car.vx * est_t * 0.92
		var aim_z := car.z + car.vz * est_t * 0.92
		var adx := aim_x - hx
		var adz := aim_z - hz
		var aim_dist := maxf(0.5, sqrt(adx * adx + adz * adz))
		var flight_t := clampf(aim_dist / PIPE_THROW_SPEED, 0.08, 0.72)
		throw_yaw = atan2(adx, adz) + SimMath.rand_signed(PIPE_CLEAR_SPREAD)
		var horiz_spd := clampf((aim_dist / flight_t) * (1.0 + 0.12 * flight_t), 14.0, 56.0)
		pvx = sin(throw_yaw) * horiz_spd
		pvz = cos(throw_yaw) * horiz_spd
		var target_y := DesertTerrain.ground_height(aim_x, aim_z) + 0.95
		pvy = (target_y - hy) / flight_t + 0.5 * GibSystem.GRAVITY * flight_t
	else:
		# Obscured by drift smoke: throw blindly into a wide cone toward the vague direction
		# (misses the vast majority of the time at range, but gets deadlier up close as the cone narrows)
		var spread := SimMath.rand_signed(PIPE_OBSCURED_SPREAD)
		throw_yaw = atan2(dx, dz) + spread
		var flight_t := clampf(dist / PIPE_THROW_SPEED, 0.1, 0.72)
		var horiz_spd := clampf((dist / flight_t) * randf_range(0.84, 1.16), 14.0, 48.0)
		pvx = sin(throw_yaw) * horiz_spd
		pvz = cos(throw_yaw) * horiz_spd
		var target_y := DesertTerrain.ground_height(car.x, car.z) + 0.95
		pvy = (target_y - hy) / flight_t + 0.5 * GibSystem.GRAVITY * flight_t + SimMath.rand_signed(1.6)

	on_throw_pipe.call(hx, hy, hz, pvx, pvy, pvz, throw_yaw, enemy.spec.damage * damage_scale, enemy)


# A molotov biker lets go: at where the car will be with a clear view, and
# somewhere around it when smoke is in the way.
func _release_biker_molotov(enemy: Enemy, car: CarBody, smoke: SmokeSystem, damage_scale: float) -> void:
	if not _on_throw_molotov.is_valid():
		return
	var bfx := sin(enemy.heading)
	var bfz := cos(enemy.heading)
	var hx := enemy.x + bfz * (enemy.pipe_side * 0.55) + bfx * 0.35
	var hz := enemy.z - bfx * (enemy.pipe_side * 0.55) + bfz * 0.35
	var hy := DesertTerrain.ground_height(hx, hz) + 1.75
	var dx := car.x - hx
	var dz := car.z - hz
	var obscured := (
		smoke.obscuration_along_ray(enemy.x, enemy.z, car.x, car.z) >= PIPE_SMOKE_LOS_THRESHOLD
		or enemy.blind >= BLIND_WILD_THROW
		or enemy.oil_slip >= 0.35
	)
	var aim_x := car.x
	var aim_z := car.z
	var spread := MOLOTOV_BIKE_BLIND_SPREAD
	if not obscured:
		var lead := clampf(sqrt(dx * dx + dz * dz) / MOLOTOV_BIKE_LEAD_SPEED, 0.55, 1.4) * 0.85
		aim_x += car.vx * lead
		aim_z += car.vz * lead
		spread = MOLOTOV_BIKE_SPREAD
	aim_x += SimMath.rand_signed(spread)
	aim_z += SimMath.rand_signed(spread)
	_on_throw_molotov.call(hx, hy, hz, aim_x, aim_z, enemy.spec.damage * damage_scale)


static func face_vuln(face: int) -> float:
	match face:
		FACE_SIDE: return FACE_VULN_SIDE
		FACE_REAR: return FACE_VULN_REAR
		_: return FACE_VULN_FRONT


static func classify_face(nx: float, nz: float, fx: float, fz: float, rx: float, rz: float) -> int:
	var fwd := nx * fx + nz * fz
	var side := absf(nx * rx + nz * rz)
	if absf(fwd) >= side:
		return FACE_FRONT if fwd > 0.0 else FACE_REAR
	return FACE_SIDE


static func enemy_solid_damage_fraction(impact_speed: float) -> float:
	if impact_speed <= ENEMY_SOLID_MIN_SPEED:
		return 0.0
	if impact_speed <= ENEMY_SOLID_MID_SPEED:
		return ENEMY_SOLID_MID_FRAC * (impact_speed - ENEMY_SOLID_MIN_SPEED) / (ENEMY_SOLID_MID_SPEED - ENEMY_SOLID_MIN_SPEED)
	return ENEMY_SOLID_MID_FRAC + (1.0 - ENEMY_SOLID_MID_FRAC) * (impact_speed - ENEMY_SOLID_MID_SPEED) / (ENEMY_SOLID_KILL_SPEED - ENEMY_SOLID_MID_SPEED)


func _collide_with_car(
	enemy: Enemy,
	car: CarBody,
	stats: Upgrades.Stats,
	damage_scale: float,
	on_player_hit: Callable,
	on_bump: Callable,
	wrecked: bool,
) -> void:
	var spec := enemy.spec
	var p_hl := PLAYER_HALF_LENGTH + (PLAYER_PLOW_EXTRA_LENGTH if stats.ram_front_armor > 0.0 else 0.0)
	var p_hw := PLAYER_HALF_WIDTH
	var e_hl := spec.half_length
	var e_hw := spec.half_width

	# Fast broadphase bounding-circle reject
	var dx := enemy.x - car.x
	var dz := enemy.z - car.z
	var broad := sqrt(p_hl * p_hl + p_hw * p_hw) + sqrt(e_hl * e_hl + e_hw * e_hw)
	if dx * dx + dz * dz >= broad * broad:
		return

	# 2D OBB Separating Axis Theorem (4 candidate axes)
	var pfx := sin(car.heading)
	var pfz := cos(car.heading)
	var prx := pfz
	var prz := -pfx

	var efx := sin(enemy.heading)
	var efz := cos(enemy.heading)
	var erx := efz
	var erz := -efx

	var best_depth := INF
	var nx := 0.0
	var nz := 0.0

	var axes := [
		[pfx, pfz],
		[prx, prz],
		[efx, efz],
		[erx, erz],
	]
	for axis in axes:
		var ax: float = axis[0]
		var az: float = axis[1]
		var center_dist := dx * ax + dz * az
		var proj_p := p_hl * absf(pfx * ax + pfz * az) + p_hw * absf(prx * ax + prz * az)
		var proj_e := e_hl * absf(efx * ax + efz * az) + e_hw * absf(erx * ax + erz * az)
		var overlap := proj_p + proj_e - absf(center_dist)
		if overlap <= 0.0:
			return
		if overlap < best_depth:
			best_depth = overlap
			var s := 1.0 if center_dist >= 0.0 else -1.0
			nx = ax * s
			nz = az * s

	# Separate enemy out of player OBB along MTV normal (points from player -> enemy)
	var closing := maxf(0.0, (car.vx - enemy.vx) * nx + (car.vz - enemy.vz) * nz)
	if spec.anchored:
		# A surfaced sandworm does not give way: the car is pushed out and stopped short.
		car.x -= nx * best_depth
		car.z -= nz * best_depth
		car.vx -= nx * closing * 0.9
		car.vz -= nz * closing * 0.9
	else:
		enemy.x += nx * best_depth
		enemy.z += nz * best_depth

	var mass_total := PLAYER_MASS + spec.mass
	var dash_hit := car.has_dash_momentum()
	if dash_hit:
		# Reverse dash knocks enemy vehicles out of the way while keeping the player car on line
		var dash_mass_scale := clampf(1.55 / (0.55 + spec.mass), 0.38, 1.2)
		var push_mag := minf(42.0, (14.0 + minf(closing, 60.0) * 0.42) * dash_mass_scale)
		var side_sign := signf(dx * prx + dz * prz)
		if side_sign == 0.0:
			side_sign = -1.0 if randf() < 0.5 else 1.0
		var rear_align := maxf(0.0, -(nx * pfx + nz * pfz))
		var kx := nx + prx * side_sign * rear_align * 0.65
		var kz := nz + prz * side_sign * rear_align * 0.65
		var klen := maxf(0.001, sqrt(kx * kx + kz * kz))
		kx /= klen
		kz /= klen
		var along_k := enemy.vx * kx + enemy.vz * kz
		if along_k < push_mag:
			var dv := push_mag - along_k
			enemy.vx += kx * dv
			enemy.vz += kz * dv
		enemy.knock_x = kx * push_mag * 0.45
		enemy.knock_z = kz * push_mag * 0.45
		enemy.spin = clampf(enemy.spin + side_sign * BUMP_SPIN * dash_mass_scale, -BUMP_SPIN * 1.4, BUMP_SPIN * 1.4)
		enemy.reel = maxf(enemy.reel, clampf(0.55 + dash_mass_scale * 0.35, 0.55, 1.0))
		enemy.flinch = 1.0
		var shove := minf(closing * 0.08, 2.0) * (spec.mass / mass_total)
		car.vx -= nx * shove
		car.vz -= nz * shove
		car.yaw_rate += (nx * pfz - nz * pfx) * shove * 0.03
	else:
		var plow_blend := 0.0
		if wrecked and stats.ram_plow_mass > 1.0:
			plow_blend = SimMath.smoothstep_f(-0.25, 0.25, nx * pfx + nz * pfz)
		var eff_player_mass := PLAYER_MASS * lerpf(1.0, stats.ram_plow_mass, plow_blend)
		var eff_enemy_mass := spec.mass * (0.45 if (stats.slag_coat and enemy.ferro_timer > 0.0 and enemy.slow_timer > 0.0) else 1.0)
		var eff_mass_total := eff_player_mass + eff_enemy_mass
		var ferro_kb := (1.0 + stats.ferro_knockback) if enemy.ferro_timer > 0.0 else 1.0
		var enemy_push := (2.5 + closing * 0.65) * (eff_player_mass / eff_mass_total) * 1.4 * ferro_kb
		if plow_blend > 0.001:
			var spd := sqrt(car.vx * car.vx + car.vz * car.vz)
			var dir_x := car.vx / spd if spd > 1.0 else pfx
			var dir_z := car.vz / spd if spd > 1.0 else pfz
			var perp_x := dir_z
			var perp_z := -dir_x
			var side_sign := 1.0 if (dx * perp_x + dz * perp_z) >= 0.0 else -1.0
			var wedge := enemy_push * stats.ram_plow_wedge * plow_blend
			enemy.vx += nx * enemy_push + side_sign * perp_x * wedge
			enemy.vz += nz * enemy_push + side_sign * perp_z * wedge
			enemy.spin = clampf(enemy.spin + side_sign * BUMP_SPIN * 0.45 * plow_blend, -BUMP_SPIN * 1.4, BUMP_SPIN * 1.4)
		else:
			enemy.vx += nx * enemy_push
			enemy.vz += nz * enemy_push
		var shove := minf(closing * 0.3, 6.5) * (spec.mass / eff_mass_total) * 1.4
		car.vx -= nx * shove
		car.vz -= nz * shove
		car.yaw_rate += (nx * pfz - nz * pfx) * shove * 0.09

	if wrecked:
		return

	# Slow scrapes / gentle pushes deal zero damage
	if closing <= COLLISION_MIN_SPEED:
		return
	if enemy.hit_cooldown > 0.0:
		return
	enemy.hit_cooldown = HIT_COOLDOWN

	var player_face := classify_face(nx, nz, pfx, pfz, prx, prz)
	var enemy_face := classify_face(-nx, -nz, efx, efz, erx, erz)

	var fragile := spec.fragile
	var enemy_mass_mult := (0.45 if fragile else clampf(sqrt(spec.mass / PLAYER_MASS), 0.75, 2.2)) * spec.hit_scale
	var player_mass_mult := 2.4 if fragile else clampf(sqrt(PLAYER_MASS / spec.mass), 0.5, 1.35)

	var eff := closing - COLLISION_MIN_SPEED
	var base_impact := eff * COLLISION_DAMAGE_PER_SPEED

	var p_armor := stats.ram_front_armor if player_face == FACE_FRONT else 0.0
	var p_bonus := stats.ram_front_bonus if player_face == FACE_FRONT else 0.0
	var e_armor := spec.armor_for_face(enemy_face)
	var e_bonus := spec.bonus_for_face(enemy_face)

	var plow_hit := player_face == FACE_FRONT and stats.ram_front_armor > 0.0
	var raw_to_player := (base_impact * enemy_mass_mult + e_bonus) * face_vuln(player_face) * damage_scale
	var dmg_to_player := maxf(0.0, raw_to_player - p_armor)
	if dash_hit:
		dmg_to_player *= 0.5
	if plow_hit and stats.ram_immune:
		dmg_to_player = 0.0

	var raw_to_enemy := (base_impact * player_mass_mult + p_bonus) * face_vuln(enemy_face)
	var dmg_to_enemy := maxf(0.0, raw_to_enemy - e_armor)
	if plow_hit and enemy.slow_timer > 0.0:
		dmg_to_enemy *= 1.0 + stats.sandblast

	# Bikes and scarabs are fragile: any real collision with the player car wrecks them in one hit
	if fragile and closing >= BIKE_LETHAL_CRASH_SPEED:
		dmg_to_enemy = maxf(dmg_to_enemy, enemy.max_hp)

	if dmg_to_enemy > 0.0:
		hurt(enemy, dmg_to_enemy, true)
		enemy.flinch = 1.0
		if enemy_face == FACE_SIDE:
			var spin_dir := signf(nx * efz - nz * efx)
			if spin_dir == 0.0:
				spin_dir = 1.0
			enemy.spin = clampf(enemy.spin + spin_dir * minf(eff * 0.25, BUMP_SPIN), -BUMP_SPIN, BUMP_SPIN)
			enemy.reel = maxf(enemy.reel, clampf(eff / 22.0, 0.25, 1.0))

	if not plow_hit and on_bump.is_valid():
		on_bump.call(enemy, clampf(eff / 25.0, 0.25, 1.0))
	on_player_hit.call(enemy, dmg_to_player, closing, plow_hit)

	# After an impact, peel off and loop around for a fresh ramming/swoop run
	end_akira_slide(enemy)
	_enter_ai(enemy, AI_RECOVER)


func _separate() -> void:
	# Pairs are resolved in the same order as a plain i < j double loop, since
	# every push moves both enemies and so feeds into the pairs after it.
	var n := active.size()
	if n < 2:
		return
	_sep_x.resize(n)
	_sep_z.resize(n)
	_sep_r.resize(n)
	_sep_m.resize(n)
	for i in n:
		var enemy := active[i]
		_sep_x[i] = enemy.x
		_sep_z[i] = enemy.z
		_sep_r[i] = enemy.spec.radius
		_sep_m[i] = enemy.spec.mass

	var moved := false
	for i in n - 1:
		var ax := _sep_x[i]
		var az := _sep_z[i]
		var ar := _sep_r[i]
		var pad := (ar + _grid_max_radius) * 0.9 + GRID_SLACK
		var min_x := clampi(int(floor((ax - pad) / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
		var max_x := clampi(int(floor((ax + pad) / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
		var min_z := clampi(int(floor((az - pad) / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
		var max_z := clampi(int(floor((az + pad) / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
		_near.clear()
		for gz in range(min_z, max_z + 1):
			var row := gz * GRID_SPAN
			for gx in range(min_x, max_x + 1):
				var j := _grid_head[row + gx]
				while j >= 0:
					if j > i:
						_near.append(j)
					j = _grid_next[j]
		if _near.is_empty():
			continue
		if _near.size() > 1:
			_near.sort()
		var am := _sep_m[i]
		var a_moved := false
		for j in _near:
			var reach := (ar + _sep_r[j]) * 0.9
			var dx := _sep_x[j] - ax
			if dx > reach or dx < -reach:
				continue
			var dz := _sep_z[j] - az
			var dist_sq := dx * dx + dz * dz
			if dist_sq >= reach * reach:
				continue
			var dist := sqrt(dist_sq)
			if dist < 0.001:
				dist = 0.001
			var overlap := (reach - dist) * 0.5
			var bm := _sep_m[j]
			var total := am + bm
			var nx := dx / dist
			var nz := dz / dist
			ax -= nx * overlap * (bm / total) * 2.0
			az -= nz * overlap * (bm / total) * 2.0
			_sep_x[j] += nx * overlap * (am / total) * 2.0
			_sep_z[j] += nz * overlap * (am / total) * 2.0
			var ea := active[i]
			var eb := active[j]
			if ea.resin_timer > 0.0 or eb.resin_timer > 0.0:
				var avg_vx := (ea.vx + eb.vx) * 0.5
				var avg_vz := (ea.vz + eb.vz) * 0.5
				ea.vx = lerpf(ea.vx, avg_vx, 0.35)
				ea.vz = lerpf(ea.vz, avg_vz, 0.35)
				eb.vx = lerpf(eb.vx, avg_vx, 0.35)
				eb.vz = lerpf(eb.vz, avg_vz, 0.35)
			a_moved = true
		if a_moved:
			_sep_x[i] = ax
			_sep_z[i] = az
			moved = true

	if moved:
		for i in n:
			var enemy := active[i]
			enemy.x = _sep_x[i]
			enemy.z = _sep_z[i]
