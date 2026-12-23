class_name EnemySystem
extends Node3D

# The raiders: all 5 vehicle archetypes and the molotov bike, rider animations,
# smoke damage/blindness/compounds, skidding wrecks, enemy-enemy bumping and
# ramming, and the Spawner that fields them minute by minute. The monsters
# that join from the 12 minute mark (MonsterSystem) are enemies here too, so
# every weapon works on them; they only steer and draw themselves.

const MAX_ENEMIES := 200
const FROZEN_BRAKE := 5.0 # how fast frost smoke stops the raider it has frozen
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
	extends FastEnemySpec

	var ram_scale := 1.0
	var custom_raider := false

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


class Enemy:
	extends FastEnemy
	var rally_timer := 0.0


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
	const WAR_PARTY_WARNING := 4.0
	const WAR_PARTY_SPREAD := 0.22
	const FIRE_PARTY_TIME := 150.0 # every third war party from here is molotov bikes
	const PURSUIT_TIME := 420.0 # and another third are interceptor packs from here
	const BOSS_FIRST_TIME := 180.0
	const BOSS_WARNING := 6.0
	const HOARDER_FIRST_TIME := 105.0
	const HOARDER_WARNING := 3.5
	const HOARDER_SPAWN_DISTANCE := 92.0
	const THREAT_ARRIVAL_DISTANCE := 42.0
	const AHEAD_BIAS := 0.55
	# The 12 minute mark. Everything monstrous is timed from here: dromedaries
	# and sandworms join the specials, scarab swarms start crossing, and every
	# other boss is an Elder Worm instead of a War Rig.
	const MONSTER_TIME := 720.0
	const QUOTA_WARNING := 4.0
	const QUOTA_CHECK_SECONDS := 0.5 # the head-counts are only taken this often
	const SWARM_FIRST_TIME := MONSTER_TIME + 45.0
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
		[22, [["bike", 3.0], ["buggy", 2.0], ["bomber", 0.7]]],
		[34, [["bike", 2.0], ["buggy", 3.0], ["bomber", 0.8]]],
		[46, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["bomber", 0.8]]],
		[44, [["buggy", 3.0], ["truck", 2.0], ["bomber", 0.7]]],
		[66, [["bike", 5.0], ["buggy", 1.0], ["bomber", 0.9]]],
		[80, [["bike", 3.0], ["interceptor", 2.0], ["bomber", 0.7]]],
		[96, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
		[84, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
		[124, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[146, [["bike", 3.0], ["buggy", 2.0], ["truck", 1.0], ["interceptor", 1.0]]],
		[100, [["bike", 3.0], ["buggy", 2.0], ["bomber", 0.7]]],
		[116, [["bike", 3.0], ["interceptor", 2.0], ["bomber", 0.7]]],
		[130, [["bike", 4.0], ["buggy", 2.0], ["truck", 1.0], ["bomber", 0.8]]],
		[112, [["buggy", 2.0], ["truck", 2.0], ["interceptor", 2.0]]],
		[150, [["bike", 5.5], ["buggy", 2.0], ["bomber", 1.1]]],
		[160, [["bike", 3.0], ["buggy", 2.0], ["interceptor", 2.0], ["bomber", 0.8]]],
		[150, [["buggy", 3.0], ["truck", 2.0], ["interceptor", 1.0], ["bomber", 0.7]]],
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
		["drummer", 210.0, 1, 3, 720.0, 18.0, "drummer", false],
		["carrier", 330.0, 1, 2, 660.0, 24.0, "carrier", false],
		["camel", MONSTER_TIME, 1, 4, 1080.0, 16.0, "herd", false],
		["worm", MONSTER_TIME + 20.0, 1, 3, 1200.0, 22.0, "worm", true],
	]

	# What each warning (Threat.kind) releases: [enemy kind, how far the pack spreads around its bearing].
	const THREATS := {
		"party": ["bike", WAR_PARTY_SPREAD],
		"fire": ["firebike", WAR_PARTY_SPREAD],
		"pursuit": ["interceptor", WAR_PARTY_SPREAD],
		"boss": ["rig", 0.0],
		"hoarder": ["hoarder", 0.0],
		"drummer": ["drummer", 0.0],
		"carrier": ["carrier", 0.0],
		"herd": ["camel", 0.12],
		"worm": ["worm", 0.0],
		"elder": ["elderworm", 0.0],
		"swarm": ["scarab", 0.0],
	}

	# When each thing is first met, for the debug clock's readout.
	const DEBUTS := [
		["Buggies", 60.0],
		["Scrap Hauler", HOARDER_FIRST_TIME],
		["Nitro Bombers", 120.0],
		["Molotov bikes", 150.0],
		["War Rig", BOSS_FIRST_TIME],
		["War Drummers", 210.0],
		["Trucks", 240.0],
		["Bike Carriers", 330.0],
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
	var _next_war_party := DevTuning.war_party_interval
	var _party_count := 0
	var _next_boss := BOSS_FIRST_TIME
	var _next_hoarder := HOARDER_FIRST_TIME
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
		_next_war_party = DevTuning.war_party_interval
		_party_count = 0
		_next_boss = BOSS_FIRST_TIME
		_next_hoarder = HOARDER_FIRST_TIME
		_elder_next = true
		_next_swarm = SWARM_FIRST_TIME
		_quota_check = 0.0
		_quota_timers.resize(QUOTAS.size())
		_quota_timers.fill(0.0)
		_quota_warned.clear()

	# The clock was moved on (debug): drop whatever fell due in the gap.
	func sync_to_time(time_s: float) -> void:
		while _next_war_party < time_s:
			_next_war_party += DevTuning.war_party_interval
			_party_count += 1
		while _next_boss < time_s:
			_next_boss += DevTuning.boss_interval
		while _next_hoarder < time_s:
			_next_hoarder += DevTuning.hoarder_interval
		while _next_swarm < time_s:
			_next_swarm += DevTuning.swarm_interval
		if _wave_state == WAVE_WAITING:
			_wave_timer = minf(_wave_timer, WAVE_FIRST_DELAY)

	static func damage_scale_at(time_s: float) -> float:
		return DevTuning.enemy_damage_scale * (1.0 + time_s / DevTuning.enemy_damage_growth_seconds)

	static func hp_scale_at(time_s: float) -> float:
		return DevTuning.enemy_health_scale * (1.0 + time_s / DevTuning.enemy_health_growth_seconds)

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
		return minf(float(FIELD_MAX), lerpf(from, to, minutes - float(minute)) * DevTuning.enemy_field_scale)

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
			enemy.clear_tracks()

		_update_waves(dt, time_s, desired, car, enemies, hp_scale)
		_update_stragglers(dt, time_s, desired, car, enemies, hp_scale)
		_update_quotas(dt, time_s, car, enemies, hp_scale)

		if time_s >= _next_war_party - WAR_PARTY_WARNING:
			_next_war_party += DevTuning.war_party_interval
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
			_next_boss += DevTuning.boss_interval
			var elder := time_s >= MONSTER_TIME - BOSS_WARNING and _elder_next
			if time_s >= MONSTER_TIME - BOSS_WARNING:
				_elder_next = not _elder_next
			_announce("elder" if elder else "boss", BOSS_WARNING, 1, car)
		if time_s >= _next_hoarder - HOARDER_WARNING:
			_next_hoarder += DevTuning.hoarder_interval
			if enemies.count_kind("hoarder") + _warned_of("hoarder") == 0:
				var h_bearing := _pick_wave_angle(car)
				if car.speed > 8.0:
					h_bearing = atan2(car.vx, car.vz) + SimMath.rand_signed(0.75)
				_announce("hoarder", HOARDER_WARNING, 1, car, h_bearing)
		if time_s >= _next_swarm - SWARM_WARNING:
			_next_swarm += DevTuning.swarm_interval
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
		_wave_timer = lerpf(WAVE_INTERVAL_START, WAVE_INTERVAL_MIN, ramp) / DevTuning.enemy_wave_rate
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
			var min_head := float(quota[2])
			var max_head := float(quota[3])
			var respawn_s := float(quota[5])
			if kind == "drummer":
				max_head = DevTuning.drummer_max_count
				min_head = minf(min_head, max_head)
				respawn_s = DevTuning.drummer_respawn_seconds
			elif kind == "carrier":
				max_head = DevTuning.carrier_max_count
				min_head = minf(min_head, max_head)
				respawn_s = DevTuning.carrier_respawn_seconds
			var grown := clampf((time_s - from_s) / (float(quota[4]) - from_s), 0.0, 1.0)
			var head_count := int(floor(lerpf(min_head, max_head, grown) + 0.001))
			if head_count <= 0 or enemies.count_kind(kind) + _warned_of(warning) >= head_count:
				continue
			_quota_timers[i] = minf(_quota_timers[i], respawn_s)
			_quota_timers[i] -= QUOTA_CHECK_SECONDS
			if _quota_timers[i] > 0.0:
				continue
			_quota_timers[i] = respawn_s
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
		threat.distance = SWARM_DISTANCE if kind == "swarm" else (HOARDER_SPAWN_DISTANCE if kind == "hoarder" else SPAWN_RING_MIN)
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
		var distance := HOARDER_SPAWN_DISTANCE if kind == "hoarder" else randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)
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
			var w := float(entry[1])
			if entry[0] == "bomber":
				w *= DevTuning.bomber_wave_weight
			total += w
		if total <= 0.0:
			return roster[0][0]
		var roll := randf() * total
		for entry: Array in roster:
			var w := float(entry[1])
			if entry[0] == "bomber":
				w *= DevTuning.bomber_wave_weight
			roll -= w
			if roll <= 0.0:
				return entry[0]
		return roster[0][0]


var specs: Dictionary = {} # String -> EnemySpec
var _coats := RaiderCoats.new()
var active: Array[Enemy] = []
var wrecks: Array[Enemy] = []
var monsters: MonsterSystem # set by main before the first spawn
var specials: SpecialRaiders # set by main before the first spawn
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
var _shatter_damage := 0.0
# Where a charged raider jolted and where a frozen one broke this frame: x, z
# pairs for the caller to resolve and clear.
var static_jolts := PackedVector2Array()
var shatters := PackedVector2Array()
var _frame := 0
var _spawn_serial := 0
var _grid_head := PackedInt32Array()
var _grid_next := PackedInt32Array()
var _grid_ox := -GRID_HALF
var _grid_oz := -GRID_HALF
var _fast: FastEnemySystem = FastEnemySystem.new()
var _batch_nodes: Array[MultiMeshInstance3D] = []
var _wreck_batch_nodes: Array[MultiMeshInstance3D] = []
var _stats_buf := PackedFloat64Array()
var _monsters_draw := []
var _mix_rev := -1
var _cb_monster_steer: Callable
var _mon_dt := 0.0
var _mon_car: CarBody
var _mon_stats: Upgrades.Stats
var _mon_world: World
var _mon_smoke: SmokeSystem
var _mon_damage_scale := 1.0
var _grid_valid: bool = false:
	set(v):
		_grid_valid = v
		if not v:
			_fast.invalidate_grid()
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
	_coats.name = "RaiderCoats"
	add_child(_coats)
	_coats.setup()
	specs = build_specs()
	apply_tuning()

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
	_batch_nodes.clear()
	_wreck_batch_nodes.clear()
	var slot := 0
	for kind: String in models.keys():
		var ab := SimMath.InstanceBatch.new(self, models[kind], enemy_mat, MAX_ENEMIES, false, true, "Enemy_" + kind)
		var wb := SimMath.InstanceBatch.new(self, models[kind], wreck_mat, MAX_ENEMIES, false, true, "EnemyWreck_" + kind, true)
		_batches[kind] = ab
		_wreck_batches[kind] = wb
		_batch_nodes.append(ab.node)
		_wreck_batch_nodes.append(wb.node)
		_fast.setup_vehicle_batch(slot, ab.multimesh.get_rid(), wb.multimesh.get_rid(), specs[kind])
		slot += 1

	var rider_models := Models.build_rider_models()
	_riders = SimMath.InstanceBatch.new(self, rider_models["body"], enemy_mat, MAX_ENEMIES, false, true, "EnemyRiders")
	_legs = SimMath.InstanceBatch.new(self, rider_models["leg"], enemy_mat, MAX_ENEMIES * 2, false, true, "EnemyRiderLegs")
	_arms = SimMath.InstanceBatch.new(self, rider_models["arm"], enemy_mat, MAX_ENEMIES * 2, false, true, "EnemyRiderArms")
	_pipes = SimMath.InstanceBatch.new(self, rider_models["pipe"], enemy_mat, MAX_ENEMIES, false, true, "EnemyRiderPipes")
	_bottles = SimMath.InstanceBatch.new(self, rider_models["bottle"], enemy_mat, MAX_ENEMIES, false, true, "EnemyRiderBottles")
	_fast.setup_rider_batches(
		_riders.multimesh.get_rid(),
		_legs.multimesh.get_rid(),
		_arms.multimesh.get_rid(),
		_pipes.multimesh.get_rid(),
		_bottles.multimesh.get_rid(),
	)
	_stats_buf.resize(44)
	_cb_monster_steer = Callable(self, "_steer_monster_trampoline")
	_sync_mix_table()


static func build_specs() -> Dictionary:
	# Positional args: kind, radius, hp, speed, accel, turn, grip, damage, scrap, half_length, half_width, mass, sway, wreck_seconds, wreck_spin,
	#                  front_armor, side_armor, rear_armor, front_bonus, side_bonus, rear_bonus, ram_arc
	var built := {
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
	built["firebike"] = firebike
	for bike_id: String in ["bike", "firebike"]:
		(built[bike_id] as EnemySpec).fragile = true

	# Specialist raiders (SpecialRaiders): routed through the custom GDScript
	# steer/render path (monster = true, custom_raider = true) while remaining
	# mechanical vehicles for blasts, sparks and metal gibs.
	var bomber := EnemySpec.new("bomber", 1.5, 22.0, 21.5, 14.0, 2.4, 2.8, 18.0, 3.0, 1.45, 0.95, 0.55, 0.9, 1.1, 4.0, 0.0, 0.0, 0.0, 6.0, 0.0, 0.0, 12.0, 1.9)
	var hoarder := EnemySpec.new("hoarder", 1.7, 65.0, 26.5, 16.0, 2.5, 3.2, 0.0, 35.0, 1.75, 1.05, 0.65, 0.8, 1.1, 4.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 14.0, 2.2)
	hoarder.recycles = false
	hoarder.hit_scale = 0.25
	hoarder.ram_scale = 0.25
	var drummer := EnemySpec.new("drummer", 2.2, 130.0, 15.5, 9.0, 1.6, 2.3, 10.0, 14.0, 2.4, 1.15, 1.35, 0.45, 1.4, 2.2, 14.0, 4.0, 0.0, 10.0, 0.0, 0.0, 18.0, 3.1)
	var carrier := EnemySpec.new("carrier", 2.5, 160.0, 14.0, 7.5, 1.25, 2.1, 12.0, 22.0, 2.85, 1.25, 1.7, 0.4, 1.6, 2.0, 22.0, 6.0, 0.0, 12.0, 0.0, 0.0, 22.0, 2.8)
	var pod := EnemySpec.new("pod", 1.15, 18.0, 0.0, 0.0, 0.0, 8.0, 0.0, 3.0, 1.1, 0.95, 0.28, 0.0, 0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 10.0, 1.4)
	pod.fragile = true
	pod.recycles = false
	pod.hit_scale = 0.15
	pod.ram_scale = 0.20
	for special: EnemySpec in [bomber, hoarder, drummer, carrier, pod]:
		special.monster = true
		special.custom_raider = true
		built[special.id] = special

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
		built[monster.id] = monster
	for burrower: EnemySpec in [worm, elderworm]:
		burrower.anchored = true
		burrower.recycles = false
	return built


func apply_tuning() -> void:
	for kind: String in specs:
		var spec: EnemySpec = specs[kind]
		var health := DevTuning.enemy_stat(kind, "hp", spec.hp)
		_rescale_health(spec, health / spec.hp)
		spec.hp = health
		spec.ram_scale = DevTuning.enemy_stat(kind, "ram_scale", spec.ram_scale)
		spec.damage = DevTuning.enemy_stat(kind, "damage", spec.damage)
		spec.front_armor = DevTuning.enemy_stat(kind, "front_armor", spec.front_armor)
		spec.speed = DevTuning.enemy_stat(kind, "speed", spec.speed)
		spec.accel = DevTuning.enemy_stat(kind, "accel", spec.accel)
		spec.turn = DevTuning.enemy_stat(kind, "turn", spec.turn)
		spec.scrap = DevTuning.enemy_stat(kind, "scrap", spec.scrap)


func _rescale_health(spec: EnemySpec, ratio: float) -> void:
	if is_equal_approx(ratio, 1.0):
		return
	var living: Array[Enemy] = active.duplicate()
	if monsters != null:
		living.append_array(monsters.burrowed)
	for enemy in living:
		if enemy.spec == spec:
			enemy.hp *= ratio
			enemy.max_hp *= ratio


func _sync_mix_table() -> void:
	SmokeMixtures.ensure_init()
	var n := SmokeSystem.SMOKE_DAMAGE_KINDS
	var valid := PackedByteArray()
	var damage_mult := PackedFloat32Array()
	var linger_mult := PackedFloat32Array()
	var blind_mult := PackedFloat32Array()
	var charge_rate_mult := PackedFloat32Array()
	var seize_rate_mult := PackedFloat32Array()
	var bonus_dps := PackedFloat32Array()
	var ignite := PackedByteArray()
	var drag_bonus := PackedFloat32Array()
	var vuln_bonus := PackedFloat32Array()
	var sway_bonus := PackedFloat32Array()
	valid.resize(n)
	damage_mult.resize(n)
	linger_mult.resize(n)
	blind_mult.resize(n)
	charge_rate_mult.resize(n)
	seize_rate_mult.resize(n)
	bonus_dps.resize(n)
	ignite.resize(n)
	drag_bonus.resize(n)
	vuln_bonus.resize(n)
	sway_bonus.resize(n)
	damage_mult.fill(1.0)
	linger_mult.fill(1.0)
	blind_mult.fill(1.0)
	charge_rate_mult.fill(1.0)
	seize_rate_mult.fill(1.0)
	for m in SmokeMixtures.all_mixes():
		var k := m.puff_kind
		if k < 0 or k >= n:
			continue
		valid[k] = 1
		damage_mult[k] = m.damage_mult
		linger_mult[k] = m.linger_mult
		blind_mult[k] = m.blind_mult
		charge_rate_mult[k] = m.charge_rate_mult
		seize_rate_mult[k] = m.seize_rate_mult
		bonus_dps[k] = m.bonus_dps
		ignite[k] = 1 if m.ignite else 0
		drag_bonus[k] = m.drag_bonus
		vuln_bonus[k] = m.vuln_bonus
		sway_bonus[k] = m.sway_bonus
	_fast.set_mix_table(
		valid, damage_mult, linger_mult, blind_mult,
		charge_rate_mult, seize_rate_mult, bonus_dps,
		ignite, drag_bonus, vuln_bonus, sway_bonus,
	)
	_mix_rev = SmokeSystem.mix_table_rev


func _steer_monster_trampoline(enemy: Enemy) -> void:
	if (enemy.spec as EnemySpec).custom_raider:
		if specials != null:
			specials.steer(enemy, _mon_dt, _mon_car, _mon_stats, _mon_world, _mon_smoke, _mon_damage_scale)
	else:
		monsters.steer(enemy, _mon_dt, _mon_car, _mon_stats, _mon_world, _mon_smoke, _mon_damage_scale)


func _sync_events() -> void:
	if not _fast.has_events():
		return
	var sj := _fast.drain_static_jolts()
	if not sj.is_empty():
		static_jolts.append_array(sj)
	var sh := _fast.drain_shatters()
	if not sh.is_empty():
		shatters.append_array(sh)


func clear() -> void:
	active.clear()
	wrecks.clear()
	monsters.clear()
	if specials != null:
		specials.clear()
	static_jolts.clear()
	shatters.clear()
	_fast.clear_state()
	_grid_valid = false
	render_all(0.0)


func hurt(enemy: Enemy, amount: float, is_impact: bool = false) -> void:
	_fast.hurt_enemy(enemy, amount, is_impact)
	if _fast.has_events():
		_sync_events()


func spawn(kind: String, x: float, z: float, hp_scale: float, facing: float) -> Enemy:
	if active.size() >= MAX_ENEMIES:
		return null
	var e := make_enemy(kind, x, z, hp_scale, facing)
	var spec := e.spec as EnemySpec
	e.vx = sin(facing) * spec.speed * 0.7
	e.vz = cos(facing) * spec.speed * 0.7
	if spec.custom_raider:
		if specials != null:
			specials.on_spawn(e)
	elif spec.monster:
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
	_fast.hurt_area(active, x, z, radius, damage)
	if _fast.has_events():
		_sync_events()


# Damages every raider within `radius` of any of the spots, each of them once.
func hurt_once_near(spots: PackedVector2Array, radius: float, damage: float) -> void:
	for enemy in active:
		var reach := radius + enemy.spec.radius
		for spot in spots:
			if spot.distance_squared_to(Vector2(enemy.x, enemy.z)) <= reach * reach:
				hurt(enemy, damage)
				break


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
	_fast.ignite_area(active, x, z, radius, duration)


# Knocks a raider off its line: it loses most of its steering for a moment
# and `strength` of its speed.
func stagger(enemy: Enemy, strength: float) -> void:
	enemy.reel = maxf(enemy.reel, strength)
	enemy.vx *= 1.0 - 0.5 * strength
	enemy.vz *= 1.0 - 0.5 * strength
	enemy.flinch = 1.0
	end_akira_slide(enemy)


func snare_area(x: float, z: float, radius: float, duration: float, initial_impact: bool = false) -> int:
	return _fast.snare_area(active, x, z, radius, duration, initial_impact)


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
	return _fast.first_within(active, x, z, pad)


# Fills `out` with every active enemy whose body circle, grown by `pad`,
# covers the point, in `active` order.
func all_within(x: float, z: float, pad: float, out: Array[Enemy]) -> void:
	out.clear()
	if active.is_empty():
		return
	var hits := _fast.all_within(active, x, z, pad)
	for h in hits:
		out.append(h)


func sweep_dead(on_wreck: Callable, on_kill: Callable) -> void:
	_fast.sweep_dead(active, wrecks, on_wreck, on_kill)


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
	if _mix_rev != SmokeSystem.mix_table_rev:
		_sync_mix_table()
	_net_vuln = stats.net_vuln
	_shatter_damage = stats.shatter_damage
	_frame += 1

	var sa := _stats_buf
	# The native layout still has places for compounds and combos that are gone
	# (7, 13, 15, 17-21, 26, 28, 29, 31, 33, 34); they stay 0, which is off.
	sa[0] = stats.smoke_damage
	sa[1] = 1.0
	sa[2] = 1.0
	sa[3] = stats.static_charge_rate
	sa[4] = stats.static_jolt_damage
	sa[5] = stats.coolant_chill
	sa[6] = stats.coolant_seize_duration
	sa[8] = stats.oil_spin_torque
	sa[9] = stats.oil_slip
	sa[10] = stats.burning_oil_dps
	sa[11] = stats.flame_burn_dps
	sa[12] = stats.flame_dps
	sa[14] = stats.toxic_dps
	sa[16] = stats.net_dps
	sa[22] = stats.ram_front_armor
	sa[23] = stats.ram_front_bonus
	sa[24] = stats.ram_plow_mass
	sa[25] = stats.ram_plow_wedge
	sa[27] = stats.net_vuln
	sa[30] = stats.shatter_damage
	sa[32] = 1.0 if stats.steam_damage > 0.0 else 0.0
	sa[35] = 1.0 if stats.ram_immune else 0.0
	sa[36] = car.x
	sa[37] = car.z
	sa[38] = car.vx
	sa[39] = car.vz
	sa[40] = car.heading
	sa[41] = car.speed
	sa[42] = car.yaw_rate
	sa[43] = 1.0 if car.has_dash_momentum() else 0.0

	_mon_dt = dt
	_mon_car = car
	_mon_stats = stats
	_mon_world = world
	_mon_smoke = smoke
	_mon_damage_scale = damage_scale

	_fast.set_view(
		SimMath.view_active,
		SimMath.view_cx,
		SimMath.view_cz,
		SimMath.view_ux,
		SimMath.view_uz,
		SimMath.view_half_u,
		SimMath.view_half_v,
	)

	var car_dirty := _fast.update_enemies(
		dt,
		active,
		wrecks,
		car,
		sa,
		world,
		world._fast if world != null else null,
		smoke._fast if smoke != null else null,
		damage_scale,
		on_player_hit,
		on_wreck,
		on_bump,
		on_scrape,
		on_kill,
		on_throw_pipe,
		on_akira,
		on_throw_molotov,
		_cb_monster_steer,
		tracks != null,
		tracks.min_step if tracks != null else 0.35,
		track_time,
	)
	if car_dirty:
		car.x = _fast.get_car_x()
		car.z = _fast.get_car_z()
		car.vx = _fast.get_car_vx()
		car.vz = _fast.get_car_vz()
		car.yaw_rate = _fast.get_car_yaw_rate()
	_hold_frozen(dt)
	_sync_events()
	if smoke != null:
		smoke._sync_reactions()
	if tracks != null:
		var segs := _fast.drain_track_segments()
		if not segs.is_empty():
			tracks.add_segments_batch(segs)


# Frozen raiders slide to a dead stop. The frost starts from nothing once they
# thaw, so standing in the smoke cannot hold one for good.
func _hold_frozen(dt: float) -> void:
	var hold := exp(-FROZEN_BRAKE * dt)
	for enemy in active:
		if enemy.seize_timer > 0.0 and not enemy.spec.anchored:
			enemy.chill_buildup = 0.0
			enemy.vx *= hold
			enemy.vz *= hold


static func _commit_avoid(enemy: Enemy, seconds: float) -> void:
	enemy.avoid_state = AVOID_COMMITTED
	enemy.avoid_timer = seconds


static func _tick_avoid(enemy: Enemy, dt: float) -> void:
	enemy.avoid_timer = maxf(0.0, enemy.avoid_timer - dt)
	if enemy.avoid_timer <= 0.0:
		enemy.avoid_state = AVOID_FREE


func _look_for_obstacles(enemy: Enemy, toward: float, world: World) -> void:
	if enemy.avoid_cached and ((enemy.avoid_phase + _frame) & 1) != 0:
		return
	var spec := enemy.spec
	var speed := sqrt(enemy.vx * enemy.vx + enemy.vz * enemy.vz)
	var prev_side := enemy.avoid_side if enemy.avoid_state == AVOID_COMMITTED else 0.0
	world.steer_around_obstacles(
		enemy.x, enemy.z, enemy.heading, toward, spec.radius,
		maxf(speed, spec.speed * 0.6), spec.mass, spec.turn, INF, prev_side, _avoid,
	)
	enemy.avoid_cached = true
	enemy.avoid_hit = _avoid.avoiding
	enemy.avoid_delta = SimMath.wrap_angle(_avoid.heading - toward)
	enemy.avoid_speed = _avoid.speed_factor
	enemy.avoid_bias = _avoid.side_bias


func drive_toward(enemy: Enemy, dt: float, target_x: float, target_z: float, stats: Upgrades.Stats, world: World, speed_mult: float) -> void:
	var spec := enemy.spec
	var loose := maxf(enemy.blind, enemy.reel) * spec.sway
	var toward := atan2(target_x - enemy.x, target_z - enemy.z)
	var avoid_speed := 1.0
	var turn_boost := 1.0
	var sight := clampf(1.0 - enemy.blind * BLIND_SIGHT_LOSS, 0.0, 1.0)
	if sight > SIGHT_MIN:
		_look_for_obstacles(enemy, toward, world)
	else:
		enemy.avoid_cached = false
	if sight > SIGHT_MIN and enemy.avoid_hit:
		toward = SimMath.wrap_angle(toward + enemy.avoid_delta * sight)
		avoid_speed = lerpf(1.0, enemy.avoid_speed, sight)
		turn_boost = 1.25 if sight > SIGHT_SHARP else 1.0
		enemy.avoid_side = enemy.avoid_bias
		_commit_avoid(enemy, AVOID_SIGHT_SECONDS)
	else:
		_tick_avoid(enemy, dt)
		if sight > SIGHT_MIN and enemy.avoid_state == AVOID_FREE:
			enemy.avoid_side = 0.0

	var desired := toward + sin(enemy.sway_phase) * SWAY_ANGLE * loose
	if enemy.mix_timer > 0.0:
		desired += sin(enemy.sway_phase * 2.3) * 0.36 * enemy.mix_sway
	var err := SimMath.wrap_angle(desired - enemy.heading)
	var chill_factor := 1.0 - stats.coolant_chill if enemy.chill_timer > 0.0 else 1.0
	var turn := spec.turn * turn_boost * dt * (1.0 - REEL_STEER_LOSS * enemy.reel) * (1.0 - 0.55 * enemy.oil_slip) * chill_factor
	if enemy.seize_timer > 0.0:
		turn = 0.0
	enemy.heading += clampf(err, -turn, turn)

	var cap := spec.speed * speed_mult * avoid_speed
	if enemy.blind_timer > 0.0:
		cap *= BLINDED_SPEED_FACTOR
	if enemy.mix_timer > 0.0:
		cap *= 1.0 - clampf(enemy.mix_drag, 0.0, 0.45)
	if enemy.pitch_timer > 0.0:
		cap *= 0.45
	if absf(err) > 1.2:
		cap *= 0.65
	var accel := spec.accel * (1.0 - OIL_ACCEL_LOSS * enemy.oil_slip) * chill_factor
	if enemy.seize_timer > 0.0:
		accel *= 0.15

	var fx := sin(enemy.heading)
	var fz := cos(enemy.heading)
	var forward := move_toward(enemy.vx * fx + enemy.vz * fz, cap, accel * dt)
	var grip := spec.grip * (1.0 - SWAY_GRIP_LOSS * loose) * (1.0 - maxf(stats.oil_slip, 0.8) * enemy.oil_slip)
	var kick := cos(enemy.sway_phase) * SWAY_KICK * loose + enemy.oil_spin_dir * OIL_SIDE_KICK * enemy.oil_slip * (0.4 + 0.6 * spec.sway)
	var side_slip := (enemy.vx * fz - enemy.vz * fx + kick * dt) * exp(-grip * dt)
	enemy.vx = fx * forward + fz * side_slip
	enemy.vz = fz * forward - fx * side_slip


func render_all(time_s: float) -> void:
	_coats.render(active, time_s)
	_fast.set_view(
		SimMath.view_active,
		SimMath.view_cx,
		SimMath.view_cz,
		SimMath.view_ux,
		SimMath.view_uz,
		SimMath.view_half_u,
		SimMath.view_half_v,
	)
	var mask := _fast.render_enemies(active, wrecks, time_s, _monsters_draw)
	for s in _batch_nodes.size():
		_batch_nodes[s].visible = (mask & (1 << s)) != 0
		_wreck_batch_nodes[s].visible = (mask & (1 << (8 + s))) != 0
	_riders.node.visible = (mask & (1 << 16)) != 0
	_legs.node.visible = (mask & (1 << 17)) != 0
	_arms.node.visible = (mask & (1 << 18)) != 0
	_pipes.node.visible = (mask & (1 << 19)) != 0
	_bottles.node.visible = (mask & (1 << 20)) != 0
	monsters.begin_render()
	if specials != null:
		specials.begin_render()
	for enemy: Enemy in _monsters_draw:
		if (enemy.spec as EnemySpec).custom_raider:
			if specials != null:
				specials.draw(enemy, time_s)
		else:
			monsters.draw(enemy, time_s)
	monsters.finish_render(time_s)
	if specials != null:
		specials.finish_render(time_s)


static func end_akira_slide(enemy: Enemy) -> void:
	enemy.akira_state = AKIRA_OFF
	enemy.akira_timer = 0.0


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
