class_name EnemySystem
extends Node3D

# The raiders: all 5 vehicle archetypes and the molotov bike, rider animations,
# smoke damage/blindness/compounds, skidding wrecks, enemy-enemy bumping and
# ramming, and the Spawner that fields them minute by minute. The monsters
# that join from the 12 minute mark (MonsterSystem) are enemies here too, so
# every weapon works on them; they only steer and draw themselves.

const MAX_ENEMIES := 200
const VEHICLE_SLOTS := 8 # FastEnemySystem::MAX_BATCHES: the looks native vehicles can wear at once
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


# Display names of the stock kinds, for the debug clock's readout. A biome's
# variants and creatures carry their own (Biome.kind_title()).
const TITLES := {
	"bike": "Bikers",
	"firebike": "Molotov bikes",
	"buggy": "Buggies",
	"truck": "Trucks",
	"interceptor": "Interceptors",
	"rig": "War Rig",
	"bomber": "Nitro Bombers",
	"hoarder": "Scrap Hauler",
	"drummer": "War Drummers",
	"carrier": "Bike Carriers",
	"pod": "Drop Pods",
	"camel": "Dromedaries",
	"worm": "Sandworms",
	"elderworm": "Elder Worm",
	"scarab": "Scarab swarms",
}


class EnemySpec:
	extends FastEnemySpec

	# The numbers Dev Mode tunes, and a variant scales.
	const TUNED: Array[String] = ["hp", "ram_scale", "damage", "front_armor", "speed", "accel", "turn", "scrap"]

	var ram_scale := 1.0
	var custom_raider := false
	var title := ""
	# `stock` is TUNED as the kind was built and `tuned` is the same after Dev
	# Mode, before the biome's speed baseline. A variant has no stock: it
	# takes its base's tuned numbers times `mults`, or the value in `fixed`.
	var stock := {}
	var tuned := {}
	var base: EnemySpec = null
	var mults := {}
	var fixed := {}
	# Numbers the kind's script reads in place of its own constants: see
	# EnemyVariants.TRAITS.
	var traits := {}
	# What it is drawn as. `look_root` names the stock model and `look` this
	# kind's version of it; they are the same unless a variant changes the
	# look, which `look_decl` then describes. `slot` is the native vehicle
	# batch it is bound to, or -1.
	var look_root := ""
	var look := ""
	var look_decl := {}
	var look_scale := 1.0
	var slot := -1
	# A biome's own enemy: steered, drawn and buried by this object.
	var driver: BiomeCreature = null
	# Called for every live one, every frame: (enemy, dt, ctx).
	var think := Callable()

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

	func trait_of(key: String, fallback: float) -> float:
		return float(traits.get(key, fallback))


class Enemy:
	extends FastEnemy
	var rally_owner: SpecialRaiders
	var rally_timer := 0.0:
		set(value):
			# Biome bosses can grant rally too, even with no drummer alive.
			if value > 0.0 and rally_timer <= 0.0 and rally_owner != null:
				rally_owner.note_rally(self)
			rally_timer = value
	var tier := 0 # a nemesis's tier, counted from 1; 0 for everything else
	var nemesis_of := "" # the id of the biome it is the nemesis of
	var final_boss := false
	var gone := false # a biome's creature has asked to leave: see BiomeContext.dismiss()
	var data: Variant = null # a creature's own state
	var flat := false # its damage does not grow with the clock or the biome's baseline (a nemesis)
	var no_scrap := false # drops nothing when it dies
	var keep := false # never brought round again or re-seated, however far it is left behind
	var shield := false # takes no damage while set: see BiomeContext.shield()
	var shield_hp := 0.0
	var stuck := 0.0 # seconds it has sat still, far from the car


class Threat:
	extends RefCounted
	var kind: String # the icon the HUD shows: a ThreatArt emblem
	var stage: int = THREAT_WARNING
	var bearing: float
	var countdown: float
	var distance: float
	var size: int
	var members: Array[Enemy] = []
	var enemy := "" # the enemy kind it releases; "" for a warning that releases nothing
	var spread := 0.0 # how far the pack spreads around its bearing
	var column := false # released as a file running straight across the car's path
	var big := false # a boss: the HUD and the warning sound make more of it
	var placed := false # a warning about a place (x, z) and not about a pack
	var x := 0.0
	var z := 0.0
	var on_release := Callable() # (threat), once the pack is out
	var hp_scale := -1.0 # the health scale its members get; under 0, the clock's
	var at := Vector2.INF # where it is released; INF, on the spawn ring at its bearing
	var role := "" # how its members are placed: see Biome.spawn_roles
	var always := false # it comes even when the field is full (a nemesis)


class Spawner:
	extends RefCounted
	const RECYCLE_DISTANCE := 215.0
	const FIELD_HEADROOM := 12 # the waves stop this far short of the biome's cap, for packs and specials
	static var _keep_kinds := PackedStringArray(["rig"])
	const EVICT_MIN_DISTANCE := 55.0 # a field raider nearer than this is never sent off to make room
	const CATCH_UP_FROM := 40.0 # metres astern at which a pursuer is given Biome.catch_up
	const CATCH_UP_ACCEL := 14.0
	const STUCK_SPEED := 1.5 # a vehicle slower than this, further than STUCK_RANGE from the car,
	const STUCK_RANGE := 45.0 # for STUCK_SECONDS and out of sight, is put back on the spawn ring
	const STUCK_SECONDS := 4.0
	const PLACE_TRIES := 4 # bearings tried when the biome refuses a spawn point
	const TEND_STRIDE := 4
	const WAVE_FIRST_DELAY := 0.6
	const WAVE_INTERVAL_START := 5.8
	const WAVE_INTERVAL_MIN := 3.2
	const WAVE_INTERVAL_RAMP := 360.0
	const WAVE_BURST_DURATION := 1.6
	const WAVE_MIN_STEP := 0.06
	const WAVE_MAX_STEP := 0.28
	const WAVE_STRAGGLER_CHANCE := 0.1
	const WAVE_FAR_START := 110.0
	const WAVE_FAR_FULL := 170.0
	const WAVE_FAR_SPEEDUP := 3.5
	const STRAY_INTERVAL_MIN := 7.0
	const STRAY_INTERVAL_MAX := 13.0
	const HOARDER_SPAWN_DISTANCE := 92.0
	const THREAT_ARRIVAL_DISTANCE := 42.0
	const QUOTA_WARNING := 4.0
	const QUOTA_CHECK_SECONDS := 0.5 # the head-counts are only taken this often
	const SWARM_FILE := 4 # abreast in a "column" pack
	const SWARM_GAP_ACROSS := 2.6
	const SWARM_GAP_ALONG := 3.4
	const SWARM_ETA_MAX := 6.0
	const BIOME_CHECK_SECONDS := 0.25
	const VIEW_PAD := 8.0 # nothing is spawned this close to what the camera shows
	const VIEW_STEP := 18.0

	# Where raiders come from. A round is a drive along a path, so they are
	# sent ahead of and beside the way the car is going, not in a ring.
	#
	# `travel` is that way: the corridor's heading (Route.travel_heading_at)
	# blended with the car's own velocity averaged over TRAVEL_SMOOTHING
	# seconds. `pace` is how fast it is really getting anywhere, 0 to 1. A car
	# that stops, or drifts in circles, has no net motion: its pace falls to
	# 0, `travel` falls back to the corridor's heading, and the formations
	# open out until it is being come at from every side.
	#
	# Every spawn is a point on a ring around where the car will be in
	# LEAD_SECONDS, at an angle taken from a formation:
	# [offset from `travel` when stopped, flat out, spread when stopped, flat out, weight when stopped, flat out]
	const TRAVEL_SMOOTHING := 2.5
	const PACE_FULL := 24.0 # net speed (m/s) that counts as flat out
	const MOTION_WEIGHT := 0.8 # how far the car's own motion overrides the corridor at full pace
	const LEAD_SECONDS := 1.5
	const FORM_AHEAD := 0
	const FORM_LEFT := 1
	const FORM_RIGHT := 2
	const FORM_BEHIND := 3
	const FORMATIONS := [
		[0.0, 0.0, 1.0, 0.45, 0.40, 0.50],
		[-PI * 0.5, -0.9, 0.5, 0.3, 0.20, 0.25],
		[PI * 0.5, 0.9, 0.5, 0.3, 0.20, 0.25],
		[PI, PI, 0.7, 0.7, 0.20, 0.0],
	]

	# What is fielded comes from the biome the car is in (Biome.waves, quotas
	# and events; scripts/biomes/desert.gd is the model):
	#
	# Waves. One row a minute, [field, [[kind, weight], ...]]: how many
	# enemies the waves keep alive, and what they are made of.
	#
	# Quotas. Specials are rationed, not rolled: each kind has a head-count
	# that grows over the round, and one more is sent whenever the field is
	# short of it, `respawn` seconds after the last.
	#   "kind"         the enemy kind
	#   "from"         seconds into the round it starts
	#   "count"        [head-count at first, head-count when full]
	#   "full_at"      seconds into the round the head-count is full
	#   "respawn"      seconds without one that losing one buys
	#   "warn"         the HUD icon to announce it with, or "" for none
	#   "warn_always"  announce every one, not only the first
	#
	# Events. Each runs on its own clock, and sends one of its packs each time.
	#   "id"     a name for the event
	#   "once"   it happens at "first" and never again: a scripted spawn
	#   "first"  seconds into the round of the first one
	#   "every"  seconds between them: a number, or the id of a DevTuning value
	#   "warn"   seconds of warning on the HUD before the pack is released
	#   "packs"  what it sends. They take turns; one that is not out yet
	#            ("from") gives its turn to the first in the list that is.
	# A pack:
	#   "icon"       the HUD icon: a ThreatArt emblem
	#   "kind"       the enemy kind
	#   "from"       seconds into the round it joins the rotation (0)
	#   "size"       [at first, at most]: one more for every "grow" seconds
	#                since "grow_from" (0). Left out, it is one enemy.
	#   "spread"     radians the pack spreads around its bearing (0)
	#   "big"        a boss: the warning is made more of
	#   "only_one"   skipped while one of the kind is alive or on its way
	#   "approach"   "ahead": from in front of the car; "path": ahead and on the
	#                dirt path; "across": from one side of its bows; "behind";
	#                left out, from any formation
	#   "column"     released as a file that runs straight across the car's
	#                path and on past it
	#   "distance"   metres out it is released (the spawn ring's, left out)
	#
	# The sheet is entered at the round's clock. A car that crosses into
	# another biome mid-round picks its sheet up at the current time: nothing
	# that fell due earlier is replayed.

	# Wave machine (_wave_state).
	#
	#   WAITING --_wave_timer spent and the field is short--> BURSTING --every angle spawned--> WAITING
	#
	# WAITING runs faster the further the player has outrun the last wave, and a
	# wave that would be too small is put off for half a second and asked again.
	# BURSTING spawns one raider per _wave_step from the angles left in _wave_angles.
	const WAVE_WAITING := 0
	const WAVE_BURSTING := 1

	# The biome whose sheet is in play and its baseline, for the static
	# readouts below. Set by whichever spawner last entered a biome.
	static var current: Biome = null
	static var base_hp := 1.0
	static var base_damage := 1.0
	static var base_count := 1.0
	static var base_scrap := 1.0

	var threats: Array[Threat] = []
	var on_threat: Callable = Callable()
	var biome: Biome = null # the biome the car is in
	# Waves, quotas and events are held while this is set: a sealed boss
	# fight. Warnings already counting down still release. See suspend().
	var suspended := false
	var travel := PI * 0.5 # the heading raiders are sent ahead of and beside
	var pace := 0.0 # 0 stopped or circling, 1 flat out
	# Where each spawn of the round arrived, by formation, for tools/census.gd.
	var formation_counts: Array[int] = [0, 0, 0, 0]
	var _tend_phase := 0
	var _drift_x := 0.0 # the car's velocity, averaged
	var _drift_z := 0.0
	var _biome_check := 0.0
	var _wave_state := WAVE_WAITING
	var _wave_form := FORM_AHEAD
	var _wave_bearing := PI * 0.5
	var _wave_spread := PI * 0.25
	var _wave_timer := WAVE_FIRST_DELAY
	var _wave_spawn_timer := 0.0
	var _wave_step := 0.2
	var _wave_total := 0
	var _wave_angles: Array[float] = []
	var _wave_members: Array[Enemy] = []
	var _stray_timer := 10.0
	var _event_next: Array[float] = []
	var _event_count: Array[int] = []
	var _quota_check := 0.0
	var _quota_timers: Array[float] = []
	var _quota_warned: Dictionary = {}

	func reset() -> void:
		threats.clear()
		biome = null
		suspended = false
		travel = PI * 0.5
		pace = 0.0
		formation_counts.fill(0)
		_drift_x = 0.0
		_drift_z = 0.0
		_biome_check = 0.0
		_wave_state = WAVE_WAITING
		_wave_form = FORM_AHEAD
		_wave_bearing = travel
		_wave_spread = FORMATIONS[FORM_AHEAD][2]
		_wave_timer = WAVE_FIRST_DELAY
		_wave_spawn_timer = 0.0
		_wave_step = 0.2
		_wave_total = 0
		_wave_angles.clear()
		_wave_members.clear()
		_stray_timer = randf_range(STRAY_INTERVAL_MIN, STRAY_INTERVAL_MAX)
		_event_next.clear()
		_event_count.clear()
		_quota_check = 0.0
		_quota_timers.clear()
		_quota_warned.clear()

	# The clock was moved on (debug): drop whatever fell due in the gap.
	func sync_to_time(time_s: float) -> void:
		if biome != null:
			for i in biome.events.size():
				_skip_event(i, time_s)
		if _wave_state == WAVE_WAITING:
			_wave_timer = minf(_wave_timer, WAVE_FIRST_DELAY)

	static func damage_scale_at(time_s: float) -> float:
		return DevTuning.enemy_damage_scale * base_damage * (1.0 + time_s / DevTuning.enemy_damage_growth_seconds)

	static func hp_scale_at(time_s: float) -> float:
		return DevTuning.enemy_health_scale * base_hp * (1.0 + time_s / DevTuning.enemy_health_growth_seconds)

	static func sheet() -> Biome:
		return current if current != null else Biomes.named("desert")

	# Everything that counts against Biome.alive_cap.
	static func alive(enemies: EnemySystem) -> int:
		return enemies.active.size() + enemies.monsters.burrowed.size()

	# Where the waves stop.
	static func field_max() -> int:
		return maxi(1, sheet().alive_cap - sheet().reserve - FIELD_HEADROOM)

	# Holds the waves, quotas and events, or lets them go again. Events that
	# fell due while they were held are dropped, not replayed.
	func suspend(on: bool, time_s: float) -> void:
		if suspended and not on:
			sync_to_time(time_s)
		suspended = on

	# How many enemies the waves work to keep alive.
	static func field_at(time_s: float) -> float:
		var minutes := maxf(0.0, time_s) / 60.0
		var minute := int(floor(minutes))
		var from: float = sheet().wave_row(minute)[0]
		var to: float = sheet().wave_row(minute + 1)[0]
		return minf(float(field_max()), lerpf(from, to, minutes - float(minute)) * DevTuning.enemy_field_scale * base_count * sheet().field_scale)

	# The debug clock's readout: what is in the waves now, and what comes next.
	static func describe(time_s: float) -> String:
		var names: PackedStringArray = []
		for entry: Array in sheet().wave_row(int(floor(maxf(0.0, time_s) / 60.0)))[1]:
			names.append(String(entry[0]))
		var text := "%s waves: %s · field %d" % [sheet().title, ", ".join(names), int(round(field_at(time_s)))]
		var nemesis_at := Biome.MIDNIGHT
		if time_s >= nemesis_at:
			nemesis_at += (floorf((time_s - Biome.MIDNIGHT) / Biome.NEMESIS_EVERY) + 1.0) * Biome.NEMESIS_EVERY
		for debut: Array in sheet().debuts():
			if time_s < float(debut[1]) and float(debut[1]) < nemesis_at:
				var at := int(debut[1])
				return "%s · Next: %s (%02d:%02d)" % [text, debut[0], at / 60, at % 60]
		return "%s · Next: Nemesis (%02d:%02d)" % [text, int(nemesis_at) / 60, int(nemesis_at) % 60]

	func update(dt: float, time_s: float, car: CarBody, enemies: EnemySystem) -> void:
		_update_travel(dt, car)
		_biome_check -= dt
		if biome == null or _biome_check <= 0.0:
			_biome_check = BIOME_CHECK_SECONDS
			var here := Biomes.at(car.x, car.z)
			if here != biome:
				_enter_biome(here, time_s, enemies)
		base_scrap = biome.baseline_of("scrap") * biome.scrap_pace(time_s)
		var hp_scale := hp_scale_at(time_s)
		var desired := field_at(time_s)

		_tend_pursuers(dt, car, enemies)
		if not suspended:
			_update_waves(dt, time_s, desired, car, enemies, hp_scale)
			_update_stragglers(dt, time_s, desired, car, enemies, hp_scale)
			_update_quotas(dt, time_s, car, enemies, hp_scale)
			_update_events(time_s, car, enemies)
		_update_threats(dt, car, enemies, hp_scale)

	# Looks after raiders the fight has left behind. One that has fallen out
	# of the RECYCLE_DISTANCE box, or more than Biome.recycle_behind astern of
	# a car that is getting somewhere, comes round again ahead or alongside.
	# A vehicle astern but still in the chase is given Biome.catch_up, and
	# one that has sat still out of sight for STUCK_SECONDS is put back on
	# the ring. Kinds that do not recycle (spec.recycles) and enemies marked
	# `keep` are left alone. Each raider is looked at every TEND_STRIDE frames.
	func _tend_pursuers(frame_dt: float, car: CarBody, enemies: EnemySystem) -> void:
		var fx := sin(travel)
		var fz := cos(travel)
		var behind := biome.recycle_behind if pace > 0.3 else 0.0
		var boost := biome.catch_up
		var dt := frame_dt * float(TEND_STRIDE)
		var active := enemies.active
		var car_x := car.x
		var car_z := car.z
		const NEAR := minf(RECYCLE_DISTANCE, minf(CATCH_UP_FROM, STUCK_RANGE)) - 0.01
		_tend_phase = (_tend_phase + 1) % TEND_STRIDE
		for index in range(_tend_phase, active.size(), TEND_STRIDE):
			var enemy := active[index]
			var dx := enemy.x - car_x
			var dz := enemy.z - car_z
			# Inside every threshold the only possible change is clearing
			# a previous stuck timer. Avoid reading the spec and velocity.
			var distance_sq := dx * dx + dz * dz
			if distance_sq < NEAR * NEAR and enemy.stuck == 0.0:
				continue
			var spec := enemy.spec
			if not spec.recycles or enemy.keep:
				continue
			var lost := absf(dx) >= RECYCLE_DISTANCE or absf(dz) >= RECYCLE_DISTANCE
			if not lost:
				var along := dx * fx + dz * fz
				if along < -CATCH_UP_FROM:
					if behind > 0.0 and along < -behind:
						lost = not SimMath.view_active or not SimMath.in_view(enemy.x, enemy.z, VIEW_PAD)
					elif boost > 1.0 and not spec.monster and enemy.net_timer <= 0.0 and enemy.seize_timer <= 0.0:
						var hx := sin(enemy.heading)
						var hz := cos(enemy.heading)
						if hx * dx + hz * dz < 0.0: # pointed at the car
							var forward := enemy.vx * hx + enemy.vz * hz
							var most: float = spec.speed * boost
							if forward < most:
								var step := minf(most - forward, CATCH_UP_ACCEL * dt)
								enemy.vx += hx * step
								enemy.vz += hz * step
				if not lost and not spec.monster:
					if (
						distance_sq > STUCK_RANGE * STUCK_RANGE
						and enemy.vx * enemy.vx + enemy.vz * enemy.vz < STUCK_SPEED * STUCK_SPEED
						and enemy.net_timer <= 0.0 and enemy.seize_timer <= 0.0
					):
						enemy.stuck += dt
						lost = enemy.stuck > STUCK_SECONDS and (not SimMath.view_active or not SimMath.in_view(enemy.x, enemy.z, VIEW_PAD))
					else:
						enemy.stuck = 0.0
			if not lost:
				continue
			var at := _place(car, enemies, spec.id, _pick_bearing(), -1.0, "")
			if not at.is_finite():
				continue
			reseat(enemy, at)

	# Brings a raider the fight has left behind round again: it stands at
	# (x, z, heading) as if it had just arrived, but for its wounds.
	func reseat(enemy: Enemy, at: Vector3) -> void:
		enemy.x = at.x
		enemy.z = at.y
		enemy.heading = at.z
		enemy.vx = 0.0
		enemy.vz = 0.0
		enemy.stuck = 0.0
		EnemySystem.end_akira_slide(enemy)
		enemy.akira_blend = 0.0
		enemy.net_timer = 0.0
		enemy.oil_timer = 0.0
		enemy.oil_slip = 0.0
		enemy.burn_timer = 0.0
		enemy.clear_tracks()

	# Takes up `here`'s sheet at the current time, and its baseline.
	func _enter_biome(here: Biome, time_s: float, enemies: EnemySystem) -> void:
		biome = here
		current = here
		if enemies.director == null:
			enemies.variants.warm_looks(here.id)
		base_hp = here.baseline_of("hp")
		base_damage = here.baseline_of("damage")
		base_count = here.baseline_of("count")
		base_scrap = here.baseline_of("scrap")
		enemies.set_speed_baseline(here.baseline_of("speed"))
		_event_next.resize(here.events.size())
		_event_count.resize(here.events.size())
		_event_count.fill(0)
		for i in here.events.size():
			_event_next[i] = float(here.events[i].get("first", 0.0))
			_skip_event(i, time_s)
		_quota_timers.resize(here.quotas.size())
		_quota_timers.fill(0.0)
		_quota_warned.clear()

	# --- where raiders come from ---

	func _update_travel(dt: float, car: CarBody) -> void:
		var k := 1.0 - exp(-dt / TRAVEL_SMOOTHING)
		_drift_x = lerpf(_drift_x, car.vx, k)
		_drift_z = lerpf(_drift_z, car.vz, k)
		var net := sqrt(_drift_x * _drift_x + _drift_z * _drift_z)
		pace = SimMath.saturate(net / PACE_FULL)
		var corridor := Route.travel_heading_at(car.x, car.z)
		var own := MOTION_WEIGHT * pace
		var dx := sin(corridor) * (1.0 - own)
		var dz := cos(corridor) * (1.0 - own)
		if net > 0.01:
			dx += _drift_x / net * own
			dz += _drift_z / net * own
		# Dead against the corridor the two can cancel out; keep the last heading then.
		if dx * dx + dz * dz > 0.0025:
			travel = atan2(dx, dz)

	# A point on the spawn ring: `distance` out at `angle` from where the car
	# will be in LEAD_SECONDS, pushed further out if the camera could see it.
	# Where one of `kind` goes: (x, z, heading), or Vector3.INF when the biome
	# refused every point tried. `angle` and `distance` are the caller's
	# place on the spawn ring; `role` is why it is there ("" for wherever the
	# wave or pack is going). The biome's spawn_roles override the angle for
	# a kind, and its place_spawn() can move or refuse the point.
	func _place(car: CarBody, enemies: EnemySystem, kind: String, angle: float, distance: float, role: String) -> Vector3:
		var want: String = biome.spawn_roles.get(kind, role)
		for attempt in PLACE_TRIES:
			var bearing := angle
			match want:
				"ahead", "path":
					if role != want or attempt > 0:
						bearing = travel + SimMath.rand_signed(0.5)
				"side":
					bearing = travel + (-1.0 if randf() < 0.5 else 1.0) * randf_range(0.8, 1.5)
				"behind":
					bearing = travel + PI + SimMath.rand_signed(0.5)
				_:
					if attempt > 0:
						bearing = angle + SimMath.rand_signed(0.7)
			var reach := distance if distance > 0.0 else randf_range(biome.spawn_distance.x, biome.spawn_distance.y)
			var at := _ring_point(car, bearing, reach)
			if want == "path":
				var on_path := Route.nearest_path_point(at.x, at.y)
				if not SimMath.view_active or not SimMath.in_view(on_path.x, on_path.y, VIEW_PAD):
					at = on_path
			if not biome.places_spawns:
				return Vector3(at.x, at.y, bearing + PI)
			var placed: Variant = biome.place_spawn(at.x, at.y, want if not want.is_empty() else "any", kind, enemies.director.ctx)
			if placed is Vector3:
				return placed
			if placed is Vector2:
				return Vector3(placed.x, placed.y, bearing + PI)
		return Vector3.INF

	# Makes sure `count` more can be alive under `limit`, sending off the
	# furthest field raiders (stock vehicles out of sight, never a boss) to
	# make the room. False when there is none to be had, unless `always`: what
	# must come (a nemesis) then goes over the limit.
	func make_room(enemies: EnemySystem, car: CarBody, count: int, limit: int, always: bool = false) -> bool:
		var over := alive(enemies) + count - limit
		if over > 0 and enemies._can_evict:
			enemies._sync_view()
			var indices: PackedInt32Array = enemies._fast.call("evict_farthest_for_room", over, car.x, car.z, _keep_kinds)
			for index in indices:
				enemies._dismiss_at(index)
			return always or indices.size() == over
		while over > 0:
			var furthest: Enemy = null
			var furthest_sq := EVICT_MIN_DISTANCE * EVICT_MIN_DISTANCE
			for enemy in enemies.active:
				var spec := enemy.spec
				if spec.monster or not spec.recycles or spec.kind == "rig" or enemy.keep or enemy.tier > 0 or enemy.final_boss:
					continue
				var dx := enemy.x - car.x
				var dz := enemy.z - car.z
				if dx * dx + dz * dz > furthest_sq and not (SimMath.view_active and SimMath.in_view(enemy.x, enemy.z, VIEW_PAD)):
					furthest_sq = dx * dx + dz * dz
					furthest = enemy
			if furthest == null:
				return always
			enemies.dismiss(furthest)
			over -= 1
		return true

	func _ring_point(car: CarBody, angle: float, distance: float) -> Vector2:
		var cx := car.x + _drift_x * LEAD_SECONDS
		var cz := car.z + _drift_z * LEAD_SECONDS
		var sx := sin(angle)
		var sz := cos(angle)
		for _i in 6:
			if not SimMath.view_active or not SimMath.in_view(cx + sx * distance, cz + sz * distance, VIEW_PAD):
				break
			distance += VIEW_STEP
		return Vector2(cx + sx * distance, cz + sz * distance)

	func _formation_offset(form: int) -> float:
		return lerpf(FORMATIONS[form][0], FORMATIONS[form][1], pace)

	func _formation_spread(form: int) -> float:
		return lerpf(FORMATIONS[form][2], FORMATIONS[form][3], pace)

	# One formation, by its weight at the present pace. `avoid` is not picked
	# again unless it is the way ahead.
	func _pick_formation(avoid: int = -1) -> int:
		var total := 0.0
		for form in FORMATIONS.size():
			if form != avoid or form == FORM_AHEAD:
				total += lerpf(FORMATIONS[form][4], FORMATIONS[form][5], pace)
		var roll := randf() * total
		for form in FORMATIONS.size():
			if form == avoid and form != FORM_AHEAD:
				continue
			roll -= lerpf(FORMATIONS[form][4], FORMATIONS[form][5], pace)
			if roll <= 0.0:
				return form
		return FORM_AHEAD

	# An angle on the spawn ring for one arrival: ahead of the car or beside
	# it, and behind only when it is hardly moving.
	func _pick_bearing() -> float:
		var form := _pick_formation()
		formation_counts[form] += 1
		return travel + _formation_offset(form) + SimMath.rand_signed(_formation_spread(form))

	# Where a pack comes from: see "approach" above.
	func _pack_bearing(approach: String) -> float:
		match approach:
			"ahead":
				formation_counts[FORM_AHEAD] += 1
				return travel + SimMath.rand_signed(0.75)
			"path":
				formation_counts[FORM_AHEAD] += 1
				return travel + SimMath.rand_signed(0.3)
			"across":
				formation_counts[FORM_LEFT] += 1
				return travel + (-1.0 if randf() < 0.5 else 1.0) * randf_range(0.45, 1.0)
			"behind":
				formation_counts[FORM_BEHIND] += 1
				return travel + PI + SimMath.rand_signed(0.5)
		return _pick_bearing()

	# A point `forward` metres along the way the car is going and `side`
	# metres to its right, for a biome placing something of its own.
	func point_ahead(car: CarBody, forward: float, side: float = 0.0) -> Vector2:
		var fx := sin(travel)
		var fz := cos(travel)
		return Vector2(car.x + fx * forward + fz * side, car.z + fz * forward - fx * side)

	# --- waves ---

	func _update_waves(dt: float, time_s: float, desired: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		if _wave_state == WAVE_BURSTING:
			_wave_spawn_timer -= dt
			while _wave_spawn_timer <= 0.0 and not _wave_angles.is_empty():
				_wave_spawn_timer += _wave_step
				var base_angle: float = _wave_angles.pop_back()
				if alive(enemies) >= field_max():
					continue
				var straggler := _wave_total >= 4 and randf() < WAVE_STRAGGLER_CHANCE
				var angle := _pick_straggler_angle() if straggler else base_angle
				if not straggler:
					formation_counts[_wave_form] += 1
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
		var soft_cap := minf(float(field_max()), ceil(desired * 1.35 + 4.0)) if drove_far else desired
		var deficit := int(ceil(soft_cap - float(enemies.active.size())))
		if deficit < min_wave and not enemies.active.is_empty():
			_wave_timer = 0.5
			return

		var room := field_max() - alive(enemies)
		if room <= 0:
			_wave_timer = 0.6
			return

		# A car that has outrun the last wave is met head on; otherwise the
		# waves move round it, never from the same side twice running.
		_wave_form = FORM_AHEAD if drove_far and pace > 0.35 else _pick_formation(_wave_form)
		_wave_bearing = travel + _formation_offset(_wave_form)
		_wave_spread = _formation_spread(_wave_form)
		_wave_members.clear()

		var target_wave := maxi(min_wave, mini(deficit, int(ceil(desired * 0.65 + 1.0))))
		var count := clampi(target_wave, 1, mini(22, room))
		_wave_total = count
		_wave_step = clampf(WAVE_BURST_DURATION / float(count), WAVE_MIN_STEP, WAVE_MAX_STEP)
		_wave_spawn_timer = 0.0

		# Stratify across the formation so the wave spans it cleanly, then shuffle arrival order.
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

	func _update_stragglers(dt: float, time_s: float, desired: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		_stray_timer -= dt
		if _stray_timer > 0.0:
			return
		_stray_timer = randf_range(STRAY_INTERVAL_MIN, STRAY_INTERVAL_MAX)
		if float(enemies.active.size()) >= desired or alive(enemies) >= field_max():
			return
		_spawn_at(enemies, _pick_kind(time_s, enemies), car, _pick_straggler_angle(), hp_scale)

	# A straggler comes from some formation other than the wave's.
	func _pick_straggler_angle() -> float:
		var form := _pick_formation(_wave_form)
		if form == _wave_form:
			form = FORM_LEFT if randf() < 0.5 else FORM_RIGHT
		formation_counts[form] += 1
		return travel + _formation_offset(form) + SimMath.rand_signed(_formation_spread(form))

	# --- quotas ---

	# Keeps each rationed special (Biome.quotas) up to its head-count. The
	# clock for the next one only runs while the field is short of it, so
	# losing one buys `respawn` seconds without it.
	func _update_quotas(dt: float, time_s: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		_quota_check -= dt
		if _quota_check > 0.0:
			return
		_quota_check += QUOTA_CHECK_SECONDS
		for i in biome.quotas.size():
			var quota: Dictionary = biome.quotas[i]
			var from_s := float(quota.get("from", 0.0))
			if time_s < from_s:
				continue
			var kind: String = quota["kind"]
			var warning: String = quota.get("warn", "")
			var heads: Array = quota.get("count", [1, 1])
			var min_head := float(heads[0])
			var max_head := float(heads[1])
			var respawn_s := float(quota.get("respawn", 20.0))
			# Dev Mode owns these two kinds' numbers.
			if kind == "drummer":
				max_head = DevTuning.drummer_max_count
				min_head = minf(min_head, max_head)
				respawn_s = DevTuning.drummer_respawn_seconds
			elif kind == "carrier":
				max_head = DevTuning.carrier_max_count
				min_head = minf(min_head, max_head)
				respawn_s = DevTuning.carrier_respawn_seconds
			var grown := clampf((time_s - from_s) / maxf(1.0, float(quota.get("full_at", from_s)) - from_s), 0.0, 1.0)
			var head_count := int(floor(lerpf(min_head, max_head, grown) + 0.001))
			if head_count <= 0 or enemies.count_kind(kind) + _warned_of(kind) >= head_count:
				continue
			_quota_timers[i] = minf(_quota_timers[i], respawn_s)
			_quota_timers[i] -= QUOTA_CHECK_SECONDS
			if _quota_timers[i] > 0.0:
				continue
			_quota_timers[i] = respawn_s
			if not warning.is_empty() and (quota.get("warn_always", false) or not _quota_warned.has(kind)):
				_quota_warned[kind] = true
				announce(warning, QUOTA_WARNING, kind, 1, car)
			else:
				_spawn_at(enemies, kind, car, _pick_bearing(), hp_scale)

	# How many enemies of this kind the warnings still counting down will release.
	func _warned_of(kind: String) -> int:
		var count := 0
		for threat in threats:
			if threat.enemy == kind and threat.stage == THREAT_WARNING:
				count += threat.size
		return count

	# --- events ---

	static func _event_every(event: Dictionary) -> float:
		var every: Variant = event.get("every", 60.0)
		if every is String:
			var param := DevTuning.find(every)
			return maxf(1.0, param.value) if param != null else 60.0
		return maxf(1.0, float(every))

	# Moves an event's clock past `time_s`, as if it had fired each time.
	func _skip_event(index: int, time_s: float) -> void:
		var every := _event_every(biome.events[index])
		if biome.events[index].get("once", false) and _event_next[index] < time_s:
			_event_next[index] = INF
		while _event_next[index] < time_s:
			_event_next[index] += every
			_event_count[index] += 1

	func _update_events(time_s: float, car: CarBody, enemies: EnemySystem) -> void:
		for i in biome.events.size():
			var event: Dictionary = biome.events[i]
			var warning := float(event.get("warn", 4.0))
			if time_s < _event_next[i] - warning:
				continue
			_event_next[i] = INF if event.get("once", false) else _event_next[i] + _event_every(event)
			_event_count[i] += 1
			var pack := _pick_pack(event, _event_count[i], time_s + warning)
			if pack.is_empty():
				continue
			var kind: String = pack["kind"]
			if pack.get("only_one", false) and enemies.count_kind(kind) + _warned_of(kind) > 0:
				continue
			var size := 1
			if pack.has("size"):
				var grown := int((time_s - float(pack.get("grow_from", 0.0))) / maxf(1.0, float(pack.get("grow", 60.0))))
				var most := int(pack["size"][1])
				size = clampi(int(round(float(int(pack["size"][0]) + grown) * base_count)), 1, most)
			var threat := announce(
				pack.get("icon", "party"), warning, kind, size, car, _pack_bearing(pack.get("approach", "")),
				{
					"spread": float(pack.get("spread", 0.0)), "big": bool(pack.get("big", false)),
					"column": bool(pack.get("column", false)), "distance": float(pack.get("distance", biome.spawn_distance.x)),
					"role": "path" if pack.get("approach", "") == "path" else "",
				},
			)
			threat.size = size

	# The pack whose turn it is: they rotate, and one that is not out yet
	# gives its turn to the first in the list that is.
	static func _pick_pack(event: Dictionary, count: int, time_s: float) -> Dictionary:
		var packs: Array = event.get("packs", [])
		if packs.is_empty():
			return {}
		var turn: Dictionary = packs[(count - 1) % packs.size()]
		if time_s >= float(turn.get("from", 0.0)):
			return turn
		for pack: Dictionary in packs:
			if time_s >= float(pack.get("from", 0.0)):
				return pack
		return {}

	# --- warnings ---

	# Puts a warning on the HUD that releases `size` of `enemy` when its
	# countdown is spent. `bearing` is where they come from; left out, one is
	# picked, ahead of the car or beside it. `options` may set the Threat's
	# "spread", "big", "column" and "distance".
	func announce(
		icon: String, warning: float, enemy: String, size: int, car: CarBody,
		bearing: float = NAN, options: Dictionary = {},
	) -> Threat:
		var threat := Threat.new()
		threat.kind = icon
		threat.enemy = enemy
		threat.bearing = _pick_bearing() if is_nan(bearing) else bearing
		threat.countdown = warning
		threat.distance = biome.spawn_distance.x
		threat.size = size
		for key: String in options:
			threat.set(key, options[key])
		threats.append(threat)
		if on_threat.is_valid():
			on_threat.call(threat)
		return threat

	# Puts a warning about a place on the HUD for `seconds`: a rockfall, a
	# geyser. Nothing is released; the biome does what it warned of.
	func warn_of_place(icon: String, seconds: float, x: float, z: float, car: CarBody, big: bool = false) -> Threat:
		var threat := Threat.new()
		threat.kind = icon
		threat.placed = true
		threat.x = x
		threat.z = z
		threat.big = big
		threat.countdown = seconds
		threat.size = 0
		threat.bearing = atan2(x - car.x, z - car.z)
		threat.distance = sqrt((x - car.x) * (x - car.x) + (z - car.z) * (z - car.z))
		threats.append(threat)
		if on_threat.is_valid():
			on_threat.call(threat)
		return threat

	func _update_threats(dt: float, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		for i in range(threats.size() - 1, -1, -1):
			var threat := threats[i]
			if threat.placed:
				threat.countdown -= dt
				threat.bearing = atan2(threat.x - car.x, threat.z - car.z)
				if threat.countdown <= 0.0:
					threats.remove_at(i)
				continue
			if threat.stage == THREAT_WARNING:
				threat.countdown -= dt
				if threat.countdown > 0.0:
					continue
				threat.stage = THREAT_INBOUND
				if threat.column:
					_release_column(threat, car, enemies, hp_scale)
				elif not threat.enemy.is_empty():
					_release(threat, car, enemies, hp_scale)
				if threat.on_release.is_valid():
					threat.on_release.call(threat)
			if not _track(threat, car):
				threats.remove_at(i)

	func _release(threat: Threat, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		var health := threat.hp_scale if threat.hp_scale >= 0.0 else hp_scale
		for _i in threat.size:
			var enemy: Enemy = null
			if threat.at.is_finite():
				if make_room(enemies, car, 1, biome.alive_cap - biome.reserve, threat.always):
					enemy = enemies.spawn(threat.enemy, threat.at.x + SimMath.rand_signed(threat.spread * 20.0), threat.at.y + SimMath.rand_signed(threat.spread * 20.0), health, atan2(car.x - threat.at.x, car.z - threat.at.y))
			else:
				enemy = _spawn_at(enemies, threat.enemy, car, threat.bearing + SimMath.rand_signed(threat.spread), health, threat.distance, threat.role, threat.always)
			if enemy != null:
				threat.members.append(enemy)

	# A column (the scarab swarm): a file that runs dead straight at where the
	# car will be when it gets there, and on past it. It never turns to follow.
	func _release_column(threat: Threat, car: CarBody, enemies: EnemySystem, hp_scale: float) -> void:
		var speed: float = (enemies.specs[threat.enemy] as EnemySpec).speed
		var reach := threat.distance
		var ox := car.x + sin(threat.bearing) * reach
		var oz := car.z + cos(threat.bearing) * reach
		# Seconds until one leaving now meets the car on its present course:
		# the smallest t with |car + v t - origin| = speed * t.
		var dx := car.x - ox
		var dz := car.z - oz
		var a := car.vx * car.vx + car.vz * car.vz - speed * speed
		var b := 2.0 * (dx * car.vx + dz * car.vz)
		var c := dx * dx + dz * dz
		var eta := reach / maxf(1.0, speed)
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
		make_room(enemies, car, threat.size, biome.alive_cap - biome.reserve)
		for i in mini(threat.size, biome.alive_cap - alive(enemies)):
			@warning_ignore("integer_division")
			var back := float(i / SWARM_FILE) * SWARM_GAP_ALONG + SimMath.rand_signed(0.9)
			var across := (float(i % SWARM_FILE) - float(SWARM_FILE - 1) * 0.5) * SWARM_GAP_ACROSS + SimMath.rand_signed(0.7)
			var enemy := enemies.spawn(threat.enemy, ox - fx * back + fz * across, oz - fz * back - fx * across, hp_scale, run)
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
	# `distance` is metres out on the spawn ring; left out, it is the ring's own.
	# `role` is why it is where it is (Biome.spawn_roles). Null when the cap is
	# full and nothing could be sent off (`always` comes all the same), or the
	# biome refused every point.
	func _spawn_at(enemies: EnemySystem, kind: String, car: CarBody, angle: float, hp_scale: float, distance: float = -1.0, role: String = "", always: bool = false) -> Enemy:
		if distance <= 0.0 or is_equal_approx(distance, biome.spawn_distance.x):
			distance = -1.0
		if not make_room(enemies, car, 1, biome.alive_cap - biome.reserve, always):
			return null
		var at := _place(car, enemies, kind, angle, distance, role)
		if not at.is_finite():
			return null
		if (enemies.specs[kind] as EnemySpec).anchored:
			return enemies.monsters.spawn_burrowed(kind, at.x, at.y, hp_scale)
		return enemies.spawn(kind, at.x, at.y, hp_scale, at.z)

	# One kind from this minute's roster, by weight.
	func _pick_kind(time_s: float, _enemies: EnemySystem = null) -> String:
		var roster: Array = sheet().wave_row(int(floor(maxf(0.0, time_s) / 60.0)))[1]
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
var director: BiomeDirector # set by main before the first spawn; runs the biomes' own creatures
var variants := EnemyVariants.new()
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
var _can_set_active := _fast.has_method("set_active")
var _can_evict := _can_set_active and _fast.has_method("evict_farthest_for_room")
var _can_brake := _fast.has_method("set_freeze_braking")
var _can_drive := _fast.has_method("drive_toward_one")
var _can_steer := ClassDB.class_has_method("FastWorld", "steer_around_obstacles_xy")
var _can_bomb := _fast.has_method("configure_bombers")
var _batch_nodes: Array[MultiMeshInstance3D] = []
var _wreck_batch_nodes: Array[MultiMeshInstance3D] = []
# The native renderer draws vehicles from VEHICLE_SLOTS mesh batches. Six
# hold the stock models; a variant with a look of its own takes a spare one
# the first time it is spawned, or the slot of a look nothing alive is using.
var _slot_looks: Array[String] = [] # the look each slot draws
var _slot_batches: Array = [] # [active InstanceBatch, wreck InstanceBatch] per slot
var _speed_baseline := 1.0
var _slots_warned := false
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
	if _can_set_active:
		_fast.call("set_active", active)
	if _can_brake:
		_fast.call("set_freeze_braking", FROZEN_BRAKE)
	_coats.setup(_fast if _can_set_active else null)
	specs = build_specs()
	variants.setup(self)
	for biome in Biomes.all():
		variants.declare_biome(biome)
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
	_slot_looks.clear()
	_slot_batches.clear()
	var stock_looks: Array = models.keys()
	for slot in VEHICLE_SLOTS:
		# Spare slots hold the first model until a variant's look is bound to them.
		var look: String = stock_looks[slot] if slot < stock_looks.size() else ""
		var mesh: Mesh = models[look] if not look.is_empty() else models[stock_looks[0]]
		var ab := SimMath.InstanceBatch.new(self, mesh, enemy_mat, MAX_ENEMIES, false, true, "Enemy_%d_%s" % [slot, look])
		var wb := SimMath.InstanceBatch.new(self, mesh, wreck_mat, MAX_ENEMIES, false, true, "EnemyWreck_%d_%s" % [slot, look], true)
		if not look.is_empty():
			_batches[look] = ab
			_wreck_batches[look] = wb
			variants.add_model(look, "body", mesh)
		_slot_looks.append(look)
		_slot_batches.append([ab, wb])
		_batch_nodes.append(ab.node)
		_wreck_batch_nodes.append(wb.node)
		_fast.setup_vehicle_batch(slot, ab.multimesh.get_rid(), wb.multimesh.get_rid(), specs.get(look))
		if not look.is_empty():
			(specs[look] as EnemySpec).slot = slot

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
	for id: String in built:
		var spec: EnemySpec = built[id]
		spec.title = TITLES.get(id, id.capitalize())
		# Vehicles are drawn from their own model; the rest from their kind's.
		spec.look_root = id if not spec.monster else spec.kind
		spec.look = spec.look_root
		note_stock(spec)
	return built


# Records the numbers a kind was built with, for apply_tuning() to start from.
static func note_stock(spec: EnemySpec) -> void:
	for stat in EnemySpec.TUNED:
		spec.stock[stat] = spec.get(stat)


# Sets every kind's numbers from Dev Mode: the stock kinds first, then the
# variants made from them, then the biome's speed baseline on top.
func apply_tuning() -> void:
	for want_variants: bool in [false, true]:
		for id: String in specs:
			var spec: EnemySpec = specs[id]
			if (spec.base != null) != want_variants:
				continue
			var hp_before := spec.hp
			for stat in EnemySpec.TUNED:
				var value: float
				if spec.base == null:
					value = DevTuning.enemy_stat(id, stat, spec.stock[stat])
				elif spec.fixed.has(stat):
					value = spec.fixed[stat]
				else:
					value = float(spec.base.tuned[stat]) * float(spec.mults.get(stat, 1.0))
				spec.tuned[stat] = value
				spec.set(stat, value)
			spec.speed *= _speed_baseline
			if hp_before > 0.0:
				_rescale_health(spec, spec.hp / hp_before)
	configure_bombers()


func configure_bombers() -> void:
	if not _can_bomb or specials == null:
		return
	var fuses := {}
	for id: String in specs:
		var spec: EnemySpec = specs[id]
		if spec.kind == "bomber" and spec.custom_raider and spec.driver == null:
			fuses[id] = spec.trait_of("fuse_seconds", DevTuning.bomber_fuse_seconds)
	_fast.call("configure_bombers", fuses, DevTuning.bomber_prime_range, DevTuning.bomber_hurt_prime_frac,
		DevTuning.bomber_prime_speed_mult, specials.on_fx)


# How much faster than stock everything moves in the biome the car is in.
func set_speed_baseline(scale: float) -> void:
	if is_equal_approx(scale, _speed_baseline):
		return
	_speed_baseline = scale
	# EnemySpec inherits the native speed property directly.
	for id: String in specs:
		var spec: EnemySpec = specs[id]
		spec.speed = float(spec.tuned["speed"]) * scale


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
	var driver := (enemy.spec as EnemySpec).driver
	if driver != null:
		director.steer(driver, enemy)
	elif (enemy.spec as EnemySpec).custom_raider:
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


# Gives a natively drawn kind the mesh batch that draws its look. Most kinds
# have one for good. A variant's look is given a spare slot the first time
# one is spawned, or the slot of a look that nothing alive is wearing. With
# all VEHICLE_SLOTS looks in use it is drawn as the kind it is a variant of.
func _bind_slot(spec: EnemySpec) -> void:
	if spec.slot >= 0 and _slot_looks[spec.slot] == spec.look:
		return
	var slot := _slot_looks.find(spec.look)
	if slot < 0:
		slot = _free_slot()
		if slot >= 0:
			var mesh := variants.look_mesh(spec, "body")
			for s: EnemySpec in specs.values():
				if s.slot == slot:
					s.slot = -1
			_slot_looks[slot] = spec.look
			(_slot_batches[slot][0] as SimMath.InstanceBatch).multimesh.mesh = mesh
			(_slot_batches[slot][1] as SimMath.InstanceBatch).multimesh.mesh = mesh
		else:
			slot = maxi(0, _slot_looks.find(spec.look_root))
			if not _slots_warned:
				_slots_warned = true
				push_warning("More than %d vehicle looks alive at once: '%s' is drawn as '%s'." % [VEHICLE_SLOTS, spec.id, _slot_looks[slot]])
	spec.slot = slot
	_fast.setup_vehicle_batch(
		slot,
		(_slot_batches[slot][0] as SimMath.InstanceBatch).multimesh.get_rid(),
		(_slot_batches[slot][1] as SimMath.InstanceBatch).multimesh.get_rid(),
		spec,
	)


# A slot whose look nothing alive or wrecked is wearing: an empty one first,
# then another variant's, then a stock model's.
func _free_slot() -> int:
	var worn := {}
	for list: Array in [active, wrecks]:
		for enemy: Enemy in list:
			worn[(enemy.spec as EnemySpec).slot] = true
	var best := -1
	var best_rank := 0
	for slot in VEHICLE_SLOTS:
		if worn.has(slot):
			continue
		var look := _slot_looks[slot]
		var rank := 3 if look.is_empty() else (1 if specs.has(look) and (specs[look] as EnemySpec).base == null else 2)
		if rank > best_rank:
			best_rank = rank
			best = slot
	return best


func clear() -> void:
	active.clear()
	wrecks.clear()
	monsters.clear()
	if specials != null:
		specials.clear()
	if director != null:
		director.clear_enemies()
	static_jolts.clear()
	shatters.clear()
	_fast.clear_state()
	if _can_set_active:
		_fast.call("set_active", active)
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
	if spec.driver != null:
		director.on_spawn(spec.driver, e)
	elif spec.custom_raider:
		if specials != null:
			specials.on_spawn(e)
	elif spec.monster:
		monsters.on_spawn(e)
	else:
		_bind_slot(spec)
	if spec.think.is_valid() and director != null:
		director.note_thinker(e)
	active.append(e)
	_grid_valid = false
	return e


# A new enemy that is in no list yet.
func make_enemy(kind: String, x: float, z: float, hp_scale: float, facing: float) -> Enemy:
	var spec: EnemySpec = specs[kind]
	var e := Enemy.new()
	e.rally_owner = specials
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
	if spots.is_empty() or active.is_empty():
		return
	# Reject enemies outside the steam bank once, keeping the original
	# Vector2 precision and active-order damage for overlapping flashes.
	var lo := spots[0]
	var hi := lo
	for spot in spots:
		lo = lo.min(spot)
		hi = hi.max(spot)
	for enemy in active:
		var pos := Vector2(enemy.x, enemy.z)
		var reach := radius + enemy.spec.radius
		var reach_sq := reach * reach
		if pos.distance_squared_to(pos.clamp(lo, hi)) > reach_sq:
			continue
		for spot in spots:
			if spot.distance_squared_to(pos) <= reach_sq:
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
	if active.is_empty():
		out.clear()
		return
	out.assign(_fast.all_within(active, x, z, pad))


func sweep_dead(on_wreck: Callable, on_kill: Callable) -> void:
	if director != null:
		director.before_sweep()
	_fast.sweep_dead(active, wrecks, on_wreck, on_kill)


# Takes an enemy out of the game at once and without a kill: no scrap, no
# wreck, no gibs. Not to be called while `active` is being walked.
func dismiss(enemy: Enemy) -> void:
	var index := active.find(enemy)
	if index >= 0:
		_dismiss_at(index)


func _dismiss_at(index: int) -> void:
	var enemy := active[index]
	active[index] = active[active.size() - 1]
	active.pop_back()
	enemy.life = LIFE_GONE
	enemy.gone = true
	_grid_valid = false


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
	var fire_scale := Spawner.sheet().fire_scale
	sa[10] = stats.burning_oil_dps * fire_scale
	sa[11] = stats.flame_burn_dps * fire_scale
	sa[12] = stats.flame_dps * fire_scale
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

	_sync_view()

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
	if not _can_brake:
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
	if _can_steer and world._fast != null:
		var result: PackedFloat64Array = world._fast.call("steer_around_obstacles_xy",
			enemy.x, enemy.z, enemy.heading, toward, spec.radius,
			maxf(speed, spec.speed * 0.6), spec.mass, spec.turn, INF, prev_side)
		_avoid.heading = result[0]
		_avoid.speed_factor = result[1]
		_avoid.side_bias = result[2]
		_avoid.avoiding = result[3] != 0.0
	else:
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
	if _can_drive and world != null and world._fast != null:
		_fast.call("drive_toward_one", enemy, target_x, target_z, INF, dt, world._fast, speed_mult, stats.coolant_chill, stats.oil_slip)
		return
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


func prewarm(x: float, y: float, z: float) -> void:
	var wreck: SimMath.InstanceBatch = _slot_batches[0][1]
	for batch: SimMath.InstanceBatch in [wreck, _coats._clumps, _coats._ice]:
		batch.begin()
		batch.push(x, y, z, 0.0, 0.0, 0.0, 0.001, 0.001, 0.001)
		batch.tint(Color.WHITE)
		batch.set_custom(Color.WHITE)
		batch.commit()


func end_prewarm() -> void:
	for batch: SimMath.InstanceBatch in [_slot_batches[0][1], _coats._clumps, _coats._ice]:
		batch.begin()
		batch.commit()


func _sync_view() -> void:
	_fast.set_view(
		SimMath.view_active,
		SimMath.view_cx,
		SimMath.view_cz,
		SimMath.view_ux,
		SimMath.view_uz,
		SimMath.view_half_u,
		SimMath.view_half_v,
	)


func render_all(time_s: float) -> void:
	_sync_view()
	_coats.render(active, time_s)
	var mask := _fast.render_enemies(active, wrecks, time_s, _monsters_draw)
	for s in VEHICLE_SLOTS:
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
	if director != null:
		director.begin_render()
	for enemy: Enemy in _monsters_draw:
		var spec := enemy.spec as EnemySpec
		if spec.driver != null:
			director.draw(spec.driver, enemy, time_s)
		elif spec.custom_raider:
			if specials != null:
				specials.draw(enemy, time_s)
		else:
			monsters.draw(enemy, time_s)
	monsters.finish_render(time_s)
	if specials != null:
		specials.finish_render(time_s)
	if director != null:
		director.finish_render(time_s)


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
