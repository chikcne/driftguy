class_name DevTuning
extends RefCounted

# Live-tunable game parameters for Dev Mode (mobile + desktop).
# Load order:
#   1. Built-in code defaults defined in _register_all()
#   2. res://data/dev_tuning.json (repo baseline packed in the build)
#   3. user://dev_tuning.json (local device edits saved by Dev Mode)
#
# All values are mirrored into fast static typed vars so physics (240 Hz) and
# rendering loops pay zero dictionary lookup overhead.

const RES_PATH := "res://data/dev_tuning.json"
const USER_PATH := "user://dev_tuning.json"

const SECTION_TYRE_SMOKE := "tyre_smoke"
const SECTION_CAR_DRIFT := "car_drift"
const SECTION_ABILITIES_INPUT := "abilities_input"
const SECTION_CAMERA_IMPACTS := "camera_impacts"
const SECTION_ENEMIES := "enemies"
const SECTION_TRAIN := "train"
const SECTION_WORLD := "world"

const SECTION_ORDER: Array[String] = [
	SECTION_TYRE_SMOKE,
	SECTION_CAR_DRIFT,
	SECTION_ABILITIES_INPUT,
	SECTION_CAMERA_IMPACTS,
	SECTION_ENEMIES,
	SECTION_TRAIN,
	SECTION_WORLD,
]

const SECTION_META := {
	SECTION_TYRE_SMOKE: {
		"title": "TYRE & SMOKE",
		"subtitle": "Tyre heat buildup, cooling, soak, and smoke puff scaling",
		"accent": Palette.SCRAP,
	},
	SECTION_CAR_DRIFT: {
		"title": "CAR & DRIFT",
		"subtitle": "Engine, grip, steering lock, handbrake, and arcade drift feel",
		"accent": Palette.CAR_STRIPE_ALT,
	},
	SECTION_ABILITIES_INPUT: {
		"title": "ABILITIES & INPUT",
		"subtitle": "Nitrous, reverse dash, swipe pad curve, brake, and gyro tilt",
		"accent": Palette.NITRO_CYAN,
	},
	SECTION_CAMERA_IMPACTS: {
		"title": "CAMERA & IMPACTS",
		"subtitle": "Chase distance, pitch, FOV, drift zoom, and wall collision damage",
		"accent": Palette.REPAIR,
	},
	SECTION_ENEMIES: {
		"title": "ENEMIES",
		"subtitle": "Health, damage, speed, armor and scrap of every raider and monster, plus wave pacing",
		"accent": Palette.CAR_STRIPE_ALT,
	},
	SECTION_TRAIN: {
		"title": "WAR TRAIN",
		"subtitle": "Weak points, crew, weapons, driving, arrival rate and drops",
		"accent": Palette.SCRAP,
	},
	SECTION_WORLD: {
		"title": "WORLD & PICKUPS",
		"subtitle": "Enemy drops, how often pickups appear, and what they are worth",
		"accent": Palette.REPAIR,
	},
}

const ENEMY_TITLES := {
	"bike": "PIPE BIKE",
	"firebike": "MOLOTOV BIKE",
	"buggy": "BUGGY",
	"bomber": "NITRO BOMBER",
	"hoarder": "SCRAP HAULER",
	"drummer": "WAR DRUMMER",
	"truck": "TRUCK",
	"carrier": "BIKE CARRIER",
	"pod": "DROP POD",
	"interceptor": "INTERCEPTOR",
	"rig": "WAR RIG",
	"camel": "DROMEDARY",
	"worm": "SANDWORM",
	"elderworm": "ELDER WORM",
	"scarab": "SCARAB",
}

const ENEMY_ATTACKS := {
	"bike": ["Pipe Damage", "Damage of each thrown pipe", "HP"],
	"firebike": ["Molotov Fire Damage", "Damage per second standing in its fire", "HP/s"],
	"bomber": ["Blast Damage", "Damage when its self-destruct catches you", "HP"],
	"camel": ["Spit Damage", "Damage when its spit lands on you", "HP"],
	"worm": ["Breach Damage", "Damage when it comes up under you", "HP"],
	"elderworm": ["Breach Damage", "Damage when it comes up under you", "HP"],
}

const SMALL_VALUE := 10.0
const LARGE_HEALTH := 100.0

# --- Fast static live mirrors (read directly by physics & game loop) ---

# Tyre heat & smoke
static var tyre_full_slip := 21.0
static var tyre_flash_share := 0.08
static var tyre_flash_rate := 6.0
static var tyre_bulk_heat_rate := 0.72
static var tyre_bulk_cool_rate := 1.5
static var tyre_smoke_temp := 0.3
static var tyre_smoke_scrub_slip := 1.5
static var tyre_burnout_slip := 28.0
static var tyre_max_heat := 1.8
static var tyre_soak_start := 0.55
static var tyre_soak_cap := 1.1
static var tyre_soak_rate := 0.32
static var tyre_soak_drive_max := 1.25
static var tyre_soak_cool_rate := 1.4

static var smoke_puffs_per_second := 22.0
static var smoke_life_seconds := 5.5
static var smoke_growth := 1.25
static var smoke_carry := 0.45
static var smoke_fling := 1.5
static var smoke_min_size_scale := 0.12
static var smoke_min_density_scale := 0.35
static var smoke_min_life_scale := 0.55
static var smoke_overheat_growth := 0.35

# Car handling & arcade drift
static var car_engine_accel := 13.0
static var car_top_speed := 33.0
static var car_grip_front := 12.5
static var car_grip_rear := 11.0
static var car_steer_lock_low := 0.6
static var car_steer_lock_high := 0.26
static var car_steer_speed := 4.2
static var car_yaw_response := 1.0
static var car_brake_decel := 17.0
static var car_engine_braking := 3.8

static var arcade_slide_rear_grip := 0.56
static var arcade_slide_in_rate := 11.0
static var arcade_slide_out_rate := 4.5
static var arcade_turn_in_yaw := 1.6
static var arcade_drift_hold_yaw := 3.6
static var arcade_countersteer_yaw := 7.2
static var arcade_handbrake_rear_grip := 0.28
static var arcade_handbrake_engine_keep := 0.78
static var arcade_handbrake_yaw := 7.8
static var arcade_drift_angle_limit_deg := 48.0
static var arcade_handbrake_angle_limit_deg := 58.0
static var arcade_drift_carve_low := 2.45
static var arcade_drift_carve_high := 1.65
static var arcade_drift_drive_bonus := 0.18
static var arcade_slide_scrub := 0.06

# Abilities & input
static var nitrous_thrust := 21.0
static var nitrous_top_speed := 0.45
static var nitrous_seconds := 1.2
static var nitrous_drift_seconds_per_tank := 4.0
static var nitrous_pullback := 24.0
static var reverse_dash_speed := 26.0
static var reverse_dash_cooldown := 2.0
static var reverse_dash_distance := 25.4
static var drift_pad_steer_full := 0.56
static var drift_pad_steer_expo := 1.15
static var drift_pad_lock := 0.94
static var gyro_pad_range_deg := 48.0
static var second_thumb_brake_min := 0.45
static var second_thumb_brake_ramp := 0.22

# Camera & impacts
static var camera_pitch_slow_deg := 53.5
static var camera_pitch_fast_deg := 50.5
static var camera_distance_slow := 78.0
static var camera_distance_fast := 102.0
static var camera_fov_slow_deg := 33.5
static var camera_fov_fast_deg := 35.5
static var camera_look_ahead := 0.36
static var camera_target_follow_rate := 5.0
static var camera_drift_zoom_extra := 7.0
static var wall_bounce := 0.3
static var solid_damage_min_kmh := 60.0
static var solid_damage_at_ref := 6.0
static var solid_damage_max := 25.0

static var enemy_health_scale := 1.0
static var enemy_damage_scale := 1.0
static var enemy_health_growth_seconds := 190.0
static var enemy_damage_growth_seconds := 540.0
static var enemy_field_scale := 1.0
static var enemy_wave_rate := 1.0
static var war_party_interval := 70.0
static var boss_interval := 180.0
static var hoarder_interval := 105.0
static var swarm_interval := 80.0

static var bomber_fuse_seconds := 1.35
static var bomber_blast_radius := 7.5
static var bomber_enemy_damage := 65.0
static var bomber_prime_range := 11.5
static var bomber_hurt_prime_frac := 0.30
static var bomber_prime_speed_mult := 1.18
static var bomber_chain_fuse := 0.24
static var bomber_chain_pad := 2.5
static var bomber_burn_seconds := 1.8
static var bomber_player_kick := 11.0
static var bomber_wave_weight := 1.0
static var hoarder_escape_seconds := 32.0
static var hoarder_spot_range := 75.0
static var hoarder_despawn_range := 130.0
static var hoarder_escape_speed_mult := 1.42
static var hoarder_spill_step := 0.20
static var hoarder_spill_scrap := 4.0
static var hoarder_jackpot_repairs := 1.0
static var drummer_aura_radius := 18.0
static var drummer_speed_bonus := 0.28
static var drummer_heal_frac := 0.08
static var drummer_beat_seconds := 1.2
static var drummer_stagger_clear := 0.50
static var drummer_orbit_near := 18.0
static var drummer_orbit_far := 32.0
static var drummer_jam_blind := 0.35
static var drummer_max_count := 3.0
static var drummer_respawn_seconds := 18.0
static var carrier_deploy_cooldown := 9.0
static var carrier_deploy_seconds := 1.15
static var carrier_pod_count := 2.0
static var carrier_max_pods := 12.0
static var carrier_deploy_range := 54.0
static var carrier_orbit_near := 24.0
static var carrier_orbit_far := 38.0
static var carrier_jam_blind := 0.55
static var carrier_max_count := 2.0
static var carrier_respawn_seconds := 24.0
static var pod_hatch_seconds := 3.5
static var pod_hatch_bikes := 2.0
static var pod_buggy_chance := 0.45
static var pod_buggy_time := 420.0

static var camel_spit_cooldown := 3.4
static var worm_warn_seconds := 1.6
static var worm_up_seconds := 4.5

static var train_weak_hp := 70.0
static var train_weak_hp_per_train := 14.0
static var train_weak_damage_mult := 3.0
static var train_weak_kill_share := 0.75
static var train_ram_damage_taken := 1.0
static var train_crew_hp := 20.0
static var train_crew_hp_per_train := 3.0
static var train_crew_replace_seconds := 8.0
static var train_crash_damage := 1.0
static var train_gun_damage := 3.0
static var train_gun_cooldown := 1.7
static var train_fire_damage := 6.0
static var train_molotov_cooldown := 3.4
static var train_wrench_damage := 4.0
static var train_wrench_cooldown := 1.6
static var train_artillery_damage := 16.0
static var train_artillery_cooldown := 2.5
static var train_artillery_radius := 6.5
static var train_artillery_warn_seconds := 1.9
static var train_chase_speed := 58.0
static var train_max_speed := 48.0
static var train_accel := 7.5
static var train_brake := 10.5
static var train_spawn_rate := 1.0
static var train_car_scrap := 5.0
static var train_kill_scrap := 30.0
static var train_kill_repairs := 2.0

static var enemy_scrap_scale := 1.0
static var repair_drop_chance := 2.5
static var repair_drop_value := 20.0
static var repair_crate_interval := 65.0
static var scrap_cache_rate := 1.0
static var scrap_xp := 3.0
static var repair_crate_value := 35.0
static var scrap_cache_value := 1.0
static var wreck_scrap_value := 1.0
static var depot_hoard_reward := 3.0
static var gate_xp_reward := 1.0
static var pickup_radius := 15.0
static var music_volume_db := -8.0


class ParamDef:
	extends RefCounted
	var id: String
	var section: String
	var group: String
	var label: String
	var desc: String
	var default_val: float
	var min_val: float
	var max_val: float
	var step: float
	var unit: String
	var value: float

	func _init(
		p_id: String,
		p_section: String,
		p_group: String,
		p_label: String,
		p_desc: String,
		p_default: float,
		p_min: float,
		p_max: float,
		p_step: float,
		p_unit: String = "",
	) -> void:
		id = p_id
		section = p_section
		group = p_group
		label = p_label
		desc = p_desc
		default_val = p_default
		min_val = p_min
		max_val = p_max
		step = p_step
		unit = p_unit
		value = p_default

	func is_modified() -> bool:
		return absf(value - default_val) > maxf(0.0005, step * 0.1)

	func format_value(v: float = INF) -> String:
		var num := value if is_inf(v) else v
		var decimals := 0
		if not is_equal_approx(step * 10.0, roundf(step * 10.0)):
			decimals = 2
		elif not is_equal_approx(step, roundf(step)):
			decimals = 1
		var fmt := "%." + str(decimals) + "f"
		var txt := fmt % num
		return (txt + " " + unit) if unit != "" else txt


static var _initialized := false
static var _params: Array[ParamDef] = []
static var _by_id: Dictionary = {}
static var _by_section: Dictionary = {}
static var _listeners: Array[Callable] = []


static func ensure_init() -> void:
	if _initialized:
		return
	_initialized = true
	_params.clear()
	_by_id.clear()
	_by_section.clear()
	for sec in SECTION_ORDER:
		_by_section[sec] = []
	_register_all()
	load_overrides()


static func add_listener(cb: Callable) -> void:
	ensure_init()
	if not _listeners.has(cb):
		_listeners.append(cb)


static func remove_listener(cb: Callable) -> void:
	_listeners.erase(cb)


static func _notify(id: String) -> void:
	for i in range(_listeners.size() - 1, -1, -1):
		var cb: Callable = _listeners[i]
		if cb.is_valid():
			cb.call(id)
		else:
			_listeners.remove_at(i)


static func _reg(
	id: String,
	section: String,
	group: String,
	label: String,
	desc: String,
	default_val: float,
	min_val: float,
	max_val: float,
	step: float,
	unit: String = "",
) -> void:
	var p := ParamDef.new(id, section, group, label, desc, default_val, min_val, max_val, step, unit)
	_params.append(p)
	_by_id[id] = p
	(_by_section[section] as Array).append(p)
	_sync_static(id, default_val)


static func _register_all() -> void:
	# --- TYRE HEAT & SMOKE ---
	_reg("tyre_full_slip", SECTION_TYRE_SMOKE, "TYRE HEAT", "Full-Heat Slip Speed", "Rear sliding speed whose equilibrium surface temp = 1.0", 21.0, 10.0, 40.0, 0.5, "m/s")
	_reg("tyre_flash_share", SECTION_TYRE_SMOKE, "TYRE HEAT", "Flash Layer Share", "Instant thin-skin share of surface temperature", 0.08, 0.0, 0.5, 0.01)
	_reg("tyre_flash_rate", SECTION_TYRE_SMOKE, "TYRE HEAT", "Flash Layer Rate", "How quickly the thin surface skin warms/cools", 6.0, 1.0, 24.0, 0.5, "1/s")
	_reg("tyre_bulk_heat_rate", SECTION_TYRE_SMOKE, "TYRE HEAT", "Bulk Heat Rate", "How quickly the tyre carcass warms up while drifting", 0.72, 0.1, 4.0, 0.02, "1/s")
	_reg("tyre_bulk_cool_rate", SECTION_TYRE_SMOKE, "TYRE HEAT", "Bulk Cool Rate", "How aggressively the carcass cools when driving straight", 1.5, 0.05, 4.0, 0.05, "1/s")
	_reg("tyre_smoke_temp", SECTION_TYRE_SMOKE, "TYRE HEAT", "Smoke Threshold Temp", "Normalised heat where tyres begin emitting smoke", 0.30, 0.05, 0.80, 0.02)
	_reg("tyre_smoke_scrub_slip", SECTION_TYRE_SMOKE, "TYRE HEAT", "Smoke Scrub Slip", "Minimum sliding speed to shed vapour at full rate", 1.5, 0.2, 6.0, 0.1, "m/s")
	_reg("tyre_burnout_slip", SECTION_TYRE_SMOKE, "TYRE HEAT", "Burnout Wheelspin", "Equivalent sliding speed during stationary burnout", 28.0, 10.0, 45.0, 0.5, "m/s")
	_reg("tyre_max_heat", SECTION_TYRE_SMOKE, "TYRE HEAT", "Max Stored Heat", "Ceiling for surface + soak heat (1.0 = baseline smoke)", 1.8, 1.0, 3.0, 0.05)
	_reg("tyre_soak_start", SECTION_TYRE_SMOKE, "TYRE HEAT", "Soak Start Input", "Normalised slip input above which carcass heat soaks in", 0.55, 0.2, 1.2, 0.02)
	_reg("tyre_soak_cap", SECTION_TYRE_SMOKE, "TYRE HEAT", "Soak Cap", "Maximum extra heat that can soak into the carcass", 1.1, 0.2, 2.0, 0.05)
	_reg("tyre_soak_rate", SECTION_TYRE_SMOKE, "TYRE HEAT", "Soak Gain Rate", "Carcass soak buildup per second at full slip", 0.32, 0.02, 1.0, 0.01, "1/s")
	_reg("tyre_soak_drive_max", SECTION_TYRE_SMOKE, "TYRE HEAT", "Soak Overdrive Cap", "Cap on nitrous/burnout overdrive multiplier for soak", 1.25, 0.5, 3.0, 0.05, "x")
	_reg("tyre_soak_cool_rate", SECTION_TYRE_SMOKE, "TYRE HEAT", "Soak Cool Rate", "Straight-line soak decay rate (scaled down on crossovers)", 1.4, 0.05, 4.0, 0.05, "1/s")

	_reg("smoke_puffs_per_second", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Puffs / Sec (Base)", "Emission rate per rear wheel at intensity 1.0", 22.0, 6.0, 50.0, 1.0, "/s")
	_reg("smoke_life_seconds", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Puff Lifetime", "Base cloud lifetime before upgrades and mix scaling", 5.5, 1.5, 12.0, 0.25, "s")
	_reg("smoke_growth", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Puff Growth Speed", "Radius expansion speed of each smoke puff", 1.25, 0.3, 3.0, 0.05, "m/s")
	_reg("smoke_carry", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Velocity Carry", "Fraction of car velocity inherited by emitted puffs", 0.45, 0.0, 1.0, 0.05)
	_reg("smoke_fling", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Rear Fling Speed", "Backward ejection speed behind the rear tyres", 1.5, 0.0, 6.0, 0.1, "m/s")
	_reg("smoke_min_size_scale", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Min Puff Size", "Size multiplier for weak starter wisps", 0.12, 0.04, 0.6, 0.02, "x")
	_reg("smoke_min_density_scale", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Min Puff Density", "Opacity/density multiplier for weak starter wisps", 0.35, 0.1, 0.9, 0.05, "x")
	_reg("smoke_min_life_scale", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Min Puff Life", "Lifetime multiplier for weak starter wisps", 0.55, 0.15, 1.0, 0.05, "x")
	_reg("smoke_overheat_growth", SECTION_TYRE_SMOKE, "SMOKE VOLUME", "Overheat Size Bonus", "Extra puff size per unit of intensity above 1.0", 0.35, 0.0, 1.2, 0.05)

	# --- CAR & DRIFT PHYSICS ---
	_reg("car_engine_accel", SECTION_CAR_DRIFT, "BASE CAR", "Engine Accel", "Base forward acceleration before upgrades", 13.0, 6.0, 25.0, 0.5, "m/s²")
	_reg("car_top_speed", SECTION_CAR_DRIFT, "BASE CAR", "Top Speed", "Base cruise top speed before upgrades", 33.0, 18.0, 55.0, 0.5, "m/s")
	_reg("car_grip_front", SECTION_CAR_DRIFT, "BASE CAR", "Front Grip", "Front axle lateral traction", 12.5, 6.0, 22.0, 0.25)
	_reg("car_grip_rear", SECTION_CAR_DRIFT, "BASE CAR", "Rear Grip", "Rear axle baseline lateral traction", 11.0, 5.0, 20.0, 0.25)
	_reg("car_steer_lock_low", SECTION_CAR_DRIFT, "BASE CAR", "Steer Lock (Low Spd)", "Max front wheel angle at low speed", 0.60, 0.30, 1.00, 0.02, "rad")
	_reg("car_steer_lock_high", SECTION_CAR_DRIFT, "BASE CAR", "Steer Lock (High Spd)", "Max front wheel angle at top speed", 0.26, 0.10, 0.60, 0.01, "rad")
	_reg("car_steer_speed", SECTION_CAR_DRIFT, "BASE CAR", "Steering Speed", "How fast front wheels sweep to target angle", 4.2, 1.5, 9.0, 0.1, "1/s")
	_reg("car_yaw_response", SECTION_CAR_DRIFT, "BASE CAR", "Yaw Response", "Overall rotational responsiveness multiplier", 1.0, 0.5, 2.0, 0.05, "x")
	_reg("car_brake_decel", SECTION_CAR_DRIFT, "BASE CAR", "Brake Decel", "Foot brake stopping power", 17.0, 8.0, 32.0, 0.5, "m/s²")
	_reg("car_engine_braking", SECTION_CAR_DRIFT, "BASE CAR", "Engine Braking", "Coast deceleration when off throttle", 3.8, 0.5, 10.0, 0.2, "m/s²")

	_reg("arcade_slide_rear_grip", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Slide Rear Grip", "Rear grip multiplier once the tail breaks loose", 0.56, 0.20, 0.95, 0.02, "x")
	_reg("arcade_slide_in_rate", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Slide Entry Rate", "How fast rear grip drops when entering a drift", 11.0, 2.0, 24.0, 0.5, "1/s")
	_reg("arcade_slide_out_rate", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Slide Recovery Rate", "How fast rear grip returns when straightening out", 4.5, 1.0, 15.0, 0.25, "1/s")
	_reg("arcade_turn_in_yaw", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Turn-In Yaw Assist", "Extra yaw kick on initial turn-in", 1.6, 0.0, 6.0, 0.1)
	_reg("arcade_drift_hold_yaw", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Drift Hold Yaw", "Yaw authority while steering into an active drift", 3.6, 0.0, 10.0, 0.2)
	_reg("arcade_countersteer_yaw", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Countersteer Yaw", "Yaw authority when countersteering to catch a slide", 7.2, 1.0, 14.0, 0.2)
	_reg("arcade_handbrake_rear_grip", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Handbrake Rear Grip", "Rear grip multiplier at full handbrake", 0.28, 0.08, 0.70, 0.02, "x")
	_reg("arcade_handbrake_engine_keep", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Handbrake Drive Keep", "Engine drive kept while handbrake is held", 0.78, 0.20, 1.00, 0.02, "x")
	_reg("arcade_handbrake_yaw", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Handbrake Yaw Kick", "Rotational torque applied by progressive handbrake", 7.8, 2.0, 15.0, 0.2)
	_reg("arcade_drift_angle_limit_deg", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Drift Angle Limit", "Soft catch angle during throttle drifts", 48.0, 25.0, 75.0, 1.0, "°")
	_reg("arcade_handbrake_angle_limit_deg", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Handbrake Angle Limit", "Soft catch angle during full handbrake drifts", 58.0, 30.0, 80.0, 1.0, "°")
	_reg("arcade_drift_carve_low", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Velocity Carve (Low)", "Velocity-vector carve rate at low speed (donuts)", 2.45, 0.8, 4.5, 0.05, "rad/s")
	_reg("arcade_drift_carve_high", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Velocity Carve (High)", "Velocity-vector carve rate at top speed (sweeps)", 1.65, 0.5, 3.5, 0.05, "rad/s")
	_reg("arcade_drift_drive_bonus", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Drift Drive Bonus", "Extra forward drive kept during deep throttle drifts", 0.18, 0.0, 0.60, 0.02)
	_reg("arcade_slide_scrub", SECTION_CAR_DRIFT, "ARCADE DRIFT", "Drift Speed Scrub", "Speed lost to lateral sliding drag", 0.06, 0.0, 0.30, 0.01)

	# --- ABILITIES & INPUT ---
	_reg("nitrous_thrust", SECTION_ABILITIES_INPUT, "NITROUS", "Nitrous Thrust", "Extra forward acceleration while boosting", 21.0, 8.0, 40.0, 0.5, "m/s²")
	_reg("nitrous_top_speed", SECTION_ABILITIES_INPUT, "NITROUS", "Nitrous Top Speed +", "Fractional top-speed bonus during nitrous", 0.45, 0.10, 1.00, 0.05, "x")
	_reg("nitrous_seconds", SECTION_ABILITIES_INPUT, "NITROUS", "Nitrous Burn Time", "Duration of one nitrous tank", 1.2, 0.4, 3.5, 0.05, "s")
	_reg("nitrous_drift_seconds_per_tank", SECTION_ABILITIES_INPUT, "NITROUS", "Drift Secs / Tank", "Full-drift seconds needed to charge one tank", 4.0, 1.0, 10.0, 0.25, "s")
	_reg("nitrous_pullback", SECTION_ABILITIES_INPUT, "NITROUS", "Nitrous Cam Pullback", "Extra camera zoom-out while boosting", 24.0, 0.0, 45.0, 1.0, "m")

	_reg("reverse_dash_speed", SECTION_ABILITIES_INPUT, "REVERSE DASH", "Dash Speed", "Target reverse speed during powered back-dash", 26.0, 12.0, 45.0, 0.5, "m/s")
	_reg("reverse_dash_cooldown", SECTION_ABILITIES_INPUT, "REVERSE DASH", "Dash Cooldown", "Seconds before back-dash is ready again", 2.0, 0.5, 6.0, 0.1, "s")
	_reg("reverse_dash_distance", SECTION_ABILITIES_INPUT, "REVERSE DASH", "Dash Distance", "Powered travel distance before arrest skid", 25.4, 10.0, 45.0, 0.5, "m")

	_reg("drift_pad_steer_full", SECTION_ABILITIES_INPUT, "TOUCH & GYRO", "Swipe Full-Steer Edge", "Pad travel fraction that reaches 100% steering", 0.56, 0.25, 0.90, 0.02)
	_reg("drift_pad_steer_expo", SECTION_ABILITIES_INPUT, "TOUCH & GYRO", "Swipe Steer Expo", "Exponent shaping inner-zone steering precision", 1.15, 0.60, 2.20, 0.05)
	_reg("drift_pad_lock", SECTION_ABILITIES_INPUT, "TOUCH & GYRO", "Drift Lock Edge", "Pad/gyro fraction where handbrake reaches 100%", 0.94, 0.65, 1.00, 0.02)
	_reg("gyro_pad_range_deg", SECTION_ABILITIES_INPUT, "TOUCH & GYRO", "Gyro Full Tilt", "Phone roll angle that maps to full drift bar width", 48.0, 20.0, 80.0, 1.0, "°")
	_reg("second_thumb_brake_min", SECTION_ABILITIES_INPUT, "TOUCH & GYRO", "Tap Brake Floor", "Initial brake force on tap before progressive ramp", 0.45, 0.10, 1.00, 0.05)
	_reg("second_thumb_brake_ramp", SECTION_ABILITIES_INPUT, "TOUCH & GYRO", "Brake Ramp Time", "Seconds held to ramp foot brake to 100%", 0.22, 0.05, 0.80, 0.02, "s")

	# --- CAMERA & IMPACTS ---
	_reg("camera_pitch_slow_deg", SECTION_CAMERA_IMPACTS, "CAMERA", "Pitch (Slow)", "Camera pitch angle at low speed", 53.5, 30.0, 75.0, 0.5, "°")
	_reg("camera_pitch_fast_deg", SECTION_CAMERA_IMPACTS, "CAMERA", "Pitch (Fast)", "Camera pitch angle at high speed", 50.5, 30.0, 75.0, 0.5, "°")
	_reg("camera_distance_slow", SECTION_CAMERA_IMPACTS, "CAMERA", "Distance (Slow)", "Camera distance at low speed", 78.0, 45.0, 130.0, 1.0, "m")
	_reg("camera_distance_fast", SECTION_CAMERA_IMPACTS, "CAMERA", "Distance (Fast)", "Camera distance at high speed", 102.0, 60.0, 160.0, 1.0, "m")
	_reg("camera_fov_slow_deg", SECTION_CAMERA_IMPACTS, "CAMERA", "FOV (Slow)", "Camera vertical FOV at low speed", 33.5, 22.0, 55.0, 0.5, "°")
	_reg("camera_fov_fast_deg", SECTION_CAMERA_IMPACTS, "CAMERA", "FOV (Fast)", "Camera vertical FOV at high speed", 35.5, 22.0, 55.0, 0.5, "°")
	_reg("camera_look_ahead", SECTION_CAMERA_IMPACTS, "CAMERA", "Look-Ahead Time", "Velocity lead seconds for camera target", 0.36, 0.0, 0.80, 0.02, "s")
	_reg("camera_target_follow_rate", SECTION_CAMERA_IMPACTS, "CAMERA", "Follow Damping", "How tightly camera target tracks velocity lead", 5.0, 1.5, 12.0, 0.25, "1/s")
	_reg("camera_drift_zoom_extra", SECTION_CAMERA_IMPACTS, "CAMERA", "Drift Zoom Out", "Extra camera pullback while sliding sideways", 7.0, 0.0, 25.0, 0.5, "m")

	_reg("wall_bounce", SECTION_CAMERA_IMPACTS, "IMPACTS", "Wall Bounce", "Restitution factor when bouncing off solid obstacles", 0.30, 0.0, 0.90, 0.05)
	_reg("solid_damage_min_kmh", SECTION_CAMERA_IMPACTS, "IMPACTS", "Safe Impact Speed", "Normal impact speed below which walls deal 0 damage", 60.0, 10.0, 120.0, 2.0, "km/h")
	_reg("solid_damage_at_ref", SECTION_CAMERA_IMPACTS, "IMPACTS", "100 km/h Impact Dmg", "Hull damage dealt by a head-on 100 km/h wall hit", 6.0, 1.0, 20.0, 0.5, "HP")
	_reg("solid_damage_max", SECTION_CAMERA_IMPACTS, "IMPACTS", "Max Wall Damage", "Cap on single wall-collision damage", 25.0, 5.0, 60.0, 1.0, "HP")

	_register_enemies()
	_register_train()
	_register_world()


static func _register_enemies() -> void:
	_reg("enemy_health_scale", SECTION_ENEMIES, "ALL ENEMIES", "Health", "Health of everything spawned from now on, the War Train aside", 1.0, 0.1, 5.0, 0.05, "x")
	_reg("enemy_damage_scale", SECTION_ENEMIES, "ALL ENEMIES", "Damage", "All damage dealt to you by enemies and the War Train's weapons", 1.0, 0.0, 5.0, 0.05, "x")
	_reg("enemy_health_growth_seconds", SECTION_ENEMIES, "ALL ENEMIES", "Health Growth Time", "Run time that adds another +100% enemy health; lower ramps faster", 190.0, 30.0, 900.0, 10.0, "s")
	_reg("enemy_damage_growth_seconds", SECTION_ENEMIES, "ALL ENEMIES", "Damage Growth Time", "Run time that adds another +100% enemy damage; lower ramps faster", 540.0, 60.0, 1800.0, 10.0, "s")
	_reg("enemy_field_scale", SECTION_ENEMIES, "ALL ENEMIES", "Enemy Count", "How many enemies the waves work to keep alive", 1.0, 0.1, 4.0, 0.05, "x")
	_reg("enemy_wave_rate", SECTION_ENEMIES, "ALL ENEMIES", "Wave Rate", "How often waves arrive while the field is short", 1.0, 0.25, 4.0, 0.05, "x")
	_reg("war_party_interval", SECTION_ENEMIES, "ALL ENEMIES", "War Party Every", "Time between war parties, from the next one on", 70.0, 15.0, 300.0, 5.0, "s")
	_reg("boss_interval", SECTION_ENEMIES, "ALL ENEMIES", "Boss Every", "Time between bosses after the first at 5:00", 180.0, 30.0, 600.0, 5.0, "s")
	_reg("hoarder_interval", SECTION_ENEMIES, "ALL ENEMIES", "Scrap Hauler Every", "Time between Scrap Hauler chases after the first at 1:30", 105.0, 30.0, 300.0, 5.0, "s")
	_reg("swarm_interval", SECTION_ENEMIES, "ALL ENEMIES", "Scarab Swarm Every", "Time between scarab swarms, once they start", 80.0, 15.0, 300.0, 5.0, "s")

	var specs := EnemySystem.build_specs()
	for kind: String in ENEMY_TITLES:
		_register_enemy_stats(kind, specs[kind])
		match kind:
			"bomber":
				_reg("bomber_fuse_seconds", SECTION_ENEMIES, "NITRO BOMBER", "Fuse Time", "Warning time before a primed Nitro Bomber blows", 1.35, 0.5, 3.0, 0.05, "s")
				_reg("bomber_prime_range", SECTION_ENEMIES, "NITRO BOMBER", "Prime Distance", "Distance from your car that lights its fuse", 11.5, 4.0, 25.0, 0.5, "m")
				_reg("bomber_hurt_prime_frac", SECTION_ENEMIES, "NITRO BOMBER", "Panic Prime Health", "Health share below which a wounded bomber primes early while nearby", 0.30, 0.0, 0.90, 0.05, "x")
				_reg("bomber_prime_speed_mult", SECTION_ENEMIES, "NITRO BOMBER", "Primed Surge Speed", "Speed multiplier while rushing in with a lit fuse", 1.18, 0.60, 2.00, 0.02, "x")
				_reg("bomber_blast_radius", SECTION_ENEMIES, "NITRO BOMBER", "Blast Radius", "Reach of its volatile detonation", 7.5, 3.0, 15.0, 0.5, "m")
				_reg("bomber_enemy_damage", SECTION_ENEMIES, "NITRO BOMBER", "Friendly-Fire Dmg", "Damage its blast deals to nearby raiders", 65.0, 10.0, 200.0, 5.0, "HP")
				_reg("bomber_burn_seconds", SECTION_ENEMIES, "NITRO BOMBER", "Blast Burn Time", "Fire duration left on raiders caught in the blast", 1.8, 0.0, 6.0, 0.2, "s")
				_reg("bomber_player_kick", SECTION_ENEMIES, "NITRO BOMBER", "Blast Knockback", "Push applied to your car if caught inside the detonation", 11.0, 0.0, 28.0, 0.5, "m/s")
				_reg("bomber_chain_fuse", SECTION_ENEMIES, "NITRO BOMBER", "Chain Fuse Time", "Shortened fuse when another bomber's blast sets it off", 0.24, 0.08, 1.50, 0.02, "s")
				_reg("bomber_chain_pad", SECTION_ENEMIES, "NITRO BOMBER", "Chain Reach Bonus", "Extra reach past blast radius that chain-primes nearby bombers", 2.5, 0.0, 10.0, 0.5, "m")
				_reg("bomber_wave_weight", SECTION_ENEMIES, "NITRO BOMBER", "Wave Share", "Multiplies how often Nitro Bombers roll in regular waves", 1.0, 0.0, 4.0, 0.1, "x")
			"hoarder":
				_reg("hoarder_spot_range", SECTION_ENEMIES, "SCRAP HAULER", "Spook Distance", "Distance where it spots you and starts fleeing", 75.0, 25.0, 130.0, 5.0, "m")
				_reg("hoarder_escape_seconds", SECTION_ENEMIES, "SCRAP HAULER", "Escape Timer", "Time before a spotted Scrap Hauler bolts into the haze", 32.0, 10.0, 90.0, 2.0, "s")
				_reg("hoarder_despawn_range", SECTION_ENEMIES, "SCRAP HAULER", "Outrun Escape Range", "Distance past which a fleeing Scrap Hauler gets away", 130.0, 70.0, 220.0, 5.0, "m")
				_reg("hoarder_escape_speed_mult", SECTION_ENEMIES, "SCRAP HAULER", "Bolt Speed Boost", "Speed multiplier during its final escape sprint", 1.42, 1.00, 2.20, 0.02, "x")
				_reg("hoarder_spill_step", SECTION_ENEMIES, "SCRAP HAULER", "Spill Health Step", "Health share lost between pinata scrap spills", 0.20, 0.05, 0.50, 0.05, "x")
				_reg("hoarder_spill_scrap", SECTION_ENEMIES, "SCRAP HAULER", "Scrap Per Spill", "Scrap spilled each time a pinata health threshold breaks", 4.0, 0.0, 20.0, 0.5)
				_reg("hoarder_jackpot_repairs", SECTION_ENEMIES, "SCRAP HAULER", "Jackpot Repairs", "Repair pickups dropped when you take down a Scrap Hauler", 1.0, 0.0, 5.0, 1.0)
			"drummer":
				_reg("drummer_aura_radius", SECTION_ENEMIES, "WAR DRUMMER", "Rally Radius", "Reach of its speed and repair aura", 18.0, 8.0, 36.0, 1.0, "m")
				_reg("drummer_speed_bonus", SECTION_ENEMIES, "WAR DRUMMER", "Ally Speed Bonus", "Extra top speed given to rallied allies", 0.28, 0.0, 0.8, 0.04, "x")
				_reg("drummer_beat_seconds", SECTION_ENEMIES, "WAR DRUMMER", "Beat Interval", "Seconds between war-drum repair and stagger-clear beats", 1.2, 0.4, 4.0, 0.1, "s")
				_reg("drummer_heal_frac", SECTION_ENEMIES, "WAR DRUMMER", "Beat Repair Share", "Share of max HP restored to damaged allies on each beat", 0.08, 0.0, 0.3, 0.02, "x")
				_reg("drummer_stagger_clear", SECTION_ENEMIES, "WAR DRUMMER", "Beat Stagger Clear", "Share of stagger wiped from rallied allies on each beat", 0.50, 0.0, 1.0, 0.05, "x")
				_reg("drummer_orbit_near", SECTION_ENEMIES, "WAR DRUMMER", "Min Orbit Range", "Closest distance it keeps before peeling away from you", 18.0, 8.0, 40.0, 1.0, "m")
				_reg("drummer_orbit_far", SECTION_ENEMIES, "WAR DRUMMER", "Max Orbit Range", "Distance beyond which it closes back in toward you", 32.0, 16.0, 60.0, 1.0, "m")
				_reg("drummer_jam_blind", SECTION_ENEMIES, "WAR DRUMMER", "Smoke Jam Threshold", "Tyre-smoke blindness needed to mute its speakers", 0.35, 0.10, 1.00, 0.05)
				_reg("drummer_max_count", SECTION_ENEMIES, "WAR DRUMMER", "Max Active", "Peak simultaneous War Drummers on the field late in a run", 3.0, 0.0, 8.0, 1.0)
				_reg("drummer_respawn_seconds", SECTION_ENEMIES, "WAR DRUMMER", "Respawn Delay", "Seconds before a destroyed War Drummer is replaced", 18.0, 4.0, 60.0, 2.0, "s")
			"carrier":
				_reg("carrier_deploy_cooldown", SECTION_ENEMIES, "BIKE CARRIER", "Pod Drop Cooldown", "Seconds between Drop Pod deployments", 9.0, 3.0, 25.0, 0.5, "s")
				_reg("carrier_deploy_seconds", SECTION_ENEMIES, "BIKE CARRIER", "Ramp Drop Time", "Seconds it brakes with the rear ramp open to release pods", 1.15, 0.40, 3.00, 0.05, "s")
				_reg("carrier_pod_count", SECTION_ENEMIES, "BIKE CARRIER", "Pods Per Drop", "Drop Pods released on each ramp deployment", 2.0, 1.0, 4.0, 1.0)
				_reg("carrier_max_pods", SECTION_ENEMIES, "BIKE CARRIER", "Max Field Pods", "Cap on simultaneous active Drop Pods on the field", 12.0, 2.0, 24.0, 1.0)
				_reg("carrier_deploy_range", SECTION_ENEMIES, "BIKE CARRIER", "Max Drop Range", "Farthest distance from your car where it stops to drop pods", 54.0, 24.0, 94.0, 2.0, "m")
				_reg("carrier_orbit_near", SECTION_ENEMIES, "BIKE CARRIER", "Min Orbit Range", "Closest distance it keeps before peeling away from you", 24.0, 12.0, 46.0, 2.0, "m")
				_reg("carrier_orbit_far", SECTION_ENEMIES, "BIKE CARRIER", "Max Orbit Range", "Distance beyond which it closes back in toward you", 38.0, 20.0, 70.0, 2.0, "m")
				_reg("carrier_jam_blind", SECTION_ENEMIES, "BIKE CARRIER", "Smoke Jam Threshold", "Tyre-smoke blindness that blocks pod deployment", 0.55, 0.10, 1.00, 0.05)
				_reg("carrier_max_count", SECTION_ENEMIES, "BIKE CARRIER", "Max Active", "Peak simultaneous Bike Carriers on the field late in a run", 2.0, 0.0, 6.0, 1.0)
				_reg("carrier_respawn_seconds", SECTION_ENEMIES, "BIKE CARRIER", "Respawn Delay", "Seconds before a destroyed Bike Carrier is replaced", 24.0, 6.0, 60.0, 2.0, "s")
			"pod":
				_reg("pod_hatch_seconds", SECTION_ENEMIES, "DROP POD", "Hatch Timer", "Time to smash a Drop Pod before raiders spill out", 3.5, 1.5, 10.0, 0.25, "s")
				_reg("pod_hatch_bikes", SECTION_ENEMIES, "DROP POD", "Bikes On Hatch", "Pipe Bikes released when a pod finishes hatching", 2.0, 1.0, 5.0, 1.0)
				_reg("pod_buggy_chance", SECTION_ENEMIES, "DROP POD", "Late Buggy Chance", "Chance a hatching pod drops a Buggy instead of Pipe Bikes", 0.45, 0.0, 1.0, 0.05, "x")
				_reg("pod_buggy_time", SECTION_ENEMIES, "DROP POD", "Buggy Hatch Unlock", "Run time when Drop Pods can start hatching Buggies", 420.0, 0.0, 900.0, 30.0, "s")
			"camel":
				_reg("camel_spit_cooldown", SECTION_ENEMIES, "DROMEDARY", "Spit Cooldown", "Time between spits", 3.4, 0.4, 12.0, 0.1, "s")
			"worm":
				_reg("worm_warn_seconds", SECTION_ENEMIES, "SANDWORM", "Breach Warning", "Time the ring shows before a breach (Elder Worms too)", 1.6, 1.0, 4.0, 0.1, "s")
				_reg("worm_up_seconds", SECTION_ENEMIES, "SANDWORM", "Time Surfaced", "How long it stays up and can be hurt (Elder Worms too)", 4.5, 1.0, 15.0, 0.5, "s")


static func _register_enemy_stats(kind: String, spec: EnemySystem.EnemySpec) -> void:
	_reg_enemy(kind, "hp", "Health", "Health at the start of a run", spec.hp, 0.1, 5.0, 1.0 if spec.hp < LARGE_HEALTH else 10.0, "HP")
	_reg_enemy(kind, "ram_scale", "Crash Damage", "Damage to you when you collide with it", spec.ram_scale, 0.0, 5.0, 0.05, "x")
	if ENEMY_ATTACKS.has(kind):
		var attack: Array = ENEMY_ATTACKS[kind]
		_reg_enemy(kind, "damage", attack[0], attack[1], spec.damage, 0.0, 5.0, 0.5, attack[2])
	if spec.front_armor > 0.0:
		_reg_enemy(kind, "front_armor", "Front Armor", "Damage its front shrugs off when you ram it", spec.front_armor, 0.0, 3.0, 1.0, "HP")
	if spec.speed > 0.0:
		_reg_enemy(kind, "speed", "Tunnel Speed" if spec.anchored else "Top Speed", "How fast it travels", spec.speed, 0.3, 2.0, 0.1, "m/s")
	if spec.accel > 0.0:
		_reg_enemy(kind, "accel", "Acceleration", "How hard it speeds up", spec.accel, 0.3, 3.0, 0.5, "m/s²")
	if spec.turn > 0.0:
		_reg_enemy(kind, "turn", "Turn Rate", "How sharply it steers", spec.turn, 0.3, 3.0, 0.05, "rad/s")
	_reg_enemy(kind, "scrap", "Scrap Dropped", "Scrap it leaves when killed", spec.scrap, 0.0, 5.0, 0.2 if spec.scrap < SMALL_VALUE else 1.0)


static func enemy_param_id(kind: String, stat: String) -> String:
	return "enemy_%s_%s" % [kind, stat]


static func enemy_stat(kind: String, stat: String, fallback: float) -> float:
	var p := find(enemy_param_id(kind, stat))
	return p.value if p != null else fallback


static func _reg_enemy(
	kind: String,
	stat: String,
	label: String,
	desc: String,
	default_val: float,
	min_share: float,
	max_share: float,
	step: float,
	unit: String = "",
) -> void:
	var lowest := snappedf(default_val * min_share, step)
	if min_share > 0.0:
		lowest = maxf(step, lowest)
	_reg(enemy_param_id(kind, stat), SECTION_ENEMIES, ENEMY_TITLES[kind], label, desc, default_val, lowest, snappedf(default_val * max_share, step), step, unit)


static func _register_train() -> void:
	_reg("train_weak_hp", SECTION_TRAIN, "HEALTH", "Weak Point Health", "Health of each car's weak point, from the next train on", 70.0, 10.0, 500.0, 5.0, "HP")
	_reg("train_weak_hp_per_train", SECTION_TRAIN, "HEALTH", "Weak Point Growth", "Extra weak point health for each train already met", 14.0, 0.0, 100.0, 1.0, "HP")
	_reg("train_weak_damage_mult", SECTION_TRAIN, "HEALTH", "Hull Toughness", "Overall health per point of weak point health, from the next train on. Higher makes hull hits count for less", 3.0, 1.0, 8.0, 0.25, "x")
	_reg("train_weak_kill_share", SECTION_TRAIN, "HEALTH", "Weak Points To Kill", "Share of the weak points to destroy to kill it, from the next train on", 0.75, 0.2, 1.0, 0.05)
	_reg("train_ram_damage_taken", SECTION_TRAIN, "HEALTH", "Ram Damage Taken", "Damage it takes from being rammed by your car", 1.0, 0.0, 5.0, 0.05, "x")
	_reg("train_crew_hp", SECTION_TRAIN, "HEALTH", "Crew Health", "Health of each crew member, from the next train on", 20.0, 2.0, 200.0, 1.0, "HP")
	_reg("train_crew_hp_per_train", SECTION_TRAIN, "HEALTH", "Crew Health Growth", "Extra crew health for each train already met", 3.0, 0.0, 30.0, 0.5, "HP")
	_reg("train_crew_replace_seconds", SECTION_TRAIN, "HEALTH", "Crew Replacement Time", "Time an emptied post stays empty", 8.0, 1.0, 60.0, 0.5, "s")
	_reg("train_crash_damage", SECTION_TRAIN, "WEAPONS & DAMAGE", "Crash Damage", "Damage to you from hitting its hull", 1.0, 0.0, 5.0, 0.05, "x")
	_reg("train_gun_damage", SECTION_TRAIN, "WEAPONS & DAMAGE", "Gun Damage", "Damage of each bullet", 3.0, 0.0, 20.0, 0.5, "HP")
	_reg("train_gun_cooldown", SECTION_TRAIN, "WEAPONS & DAMAGE", "Gun Cooldown", "Time between a gunner's bursts", 1.7, 0.2, 8.0, 0.1, "s")
	_reg("train_fire_damage", SECTION_TRAIN, "WEAPONS & DAMAGE", "Molotov Fire Damage", "Damage per second standing in a crew molotov's fire", 6.0, 0.0, 40.0, 0.5, "HP/s")
	_reg("train_molotov_cooldown", SECTION_TRAIN, "WEAPONS & DAMAGE", "Molotov Cooldown", "Time between a thrower's molotovs", 3.4, 0.4, 12.0, 0.1, "s")
	_reg("train_wrench_damage", SECTION_TRAIN, "WEAPONS & DAMAGE", "Wrench Damage", "Damage of each thrown wrench", 4.0, 0.0, 30.0, 0.5, "HP")
	_reg("train_wrench_cooldown", SECTION_TRAIN, "WEAPONS & DAMAGE", "Wrench Cooldown", "Time between a thrower's wrenches", 1.6, 0.2, 8.0, 0.1, "s")
	_reg("train_artillery_damage", SECTION_TRAIN, "WEAPONS & DAMAGE", "Artillery Damage", "Damage of each long-range shell", 16.0, 0.0, 80.0, 1.0, "HP")
	_reg("train_artillery_cooldown", SECTION_TRAIN, "WEAPONS & DAMAGE", "Artillery Cooldown", "Time between shells", 2.5, 0.5, 12.0, 0.1, "s")
	_reg("train_artillery_radius", SECTION_TRAIN, "WEAPONS & DAMAGE", "Artillery Blast Radius", "Size of each shell's blast", 6.5, 2.0, 15.0, 0.5, "m")
	_reg("train_artillery_warn_seconds", SECTION_TRAIN, "WEAPONS & DAMAGE", "Artillery Warning", "Time from the target appearing to the shell landing", 1.9, 1.2, 5.0, 0.1, "s")
	_reg("train_chase_speed", SECTION_TRAIN, "DRIVING", "Catch-Up Speed", "Top speed while it is far from you", 58.0, 20.0, 100.0, 1.0, "m/s")
	_reg("train_max_speed", SECTION_TRAIN, "DRIVING", "Alongside Speed", "Top speed while it is level with you", 48.0, 15.0, 80.0, 1.0, "m/s")
	_reg("train_accel", SECTION_TRAIN, "DRIVING", "Acceleration", "How hard it speeds up", 7.5, 1.0, 25.0, 0.5, "m/s²")
	_reg("train_brake", SECTION_TRAIN, "DRIVING", "Braking", "How hard it slows down", 10.5, 2.0, 30.0, 0.5, "m/s²")
	_reg("train_spawn_rate", SECTION_TRAIN, "ARRIVAL & DROPS", "Arrival Rate", "How fast the timers for the next train run", 1.0, 0.0, 8.0, 0.1, "x")
	_reg("train_car_scrap", SECTION_TRAIN, "ARRIVAL & DROPS", "Scrap Per Car", "Scrap dropped by each destroyed car", 5.0, 0.0, 50.0, 0.5)
	_reg("train_kill_scrap", SECTION_TRAIN, "ARRIVAL & DROPS", "Scrap On Kill", "Scrap dropped when the whole train dies", 30.0, 0.0, 200.0, 1.0)
	_reg("train_kill_repairs", SECTION_TRAIN, "ARRIVAL & DROPS", "Repairs On Kill", "Repair pickups dropped when the whole train dies", 2.0, 0.0, 10.0, 1.0)


static func _register_world() -> void:
	_reg("enemy_scrap_scale", SECTION_WORLD, "ENEMY DROPS", "Scrap Dropped", "Multiplies the scrap left by every raider and monster", 1.0, 0.0, 5.0, 0.05, "x")
	_reg("repair_drop_chance", SECTION_WORLD, "ENEMY DROPS", "Repair Drop Chance", "Chance a light enemy leaves a repair; heavier ones leave them more often", 2.5, 0.0, 50.0, 0.5, "%")
	_reg("repair_drop_value", SECTION_WORLD, "ENEMY DROPS", "Dropped Repair Heals", "Health from a repair dropped by an enemy or the War Train", 20.0, 1.0, 100.0, 1.0, "HP")
	_reg("repair_crate_interval", SECTION_WORLD, "PICKUP RATES", "Repair Crate Every", "Average time between repair crates appearing near you", 65.0, 5.0, 300.0, 5.0, "s")
	_reg("scrap_cache_rate", SECTION_WORLD, "PICKUP RATES", "Scrap Lying Around", "How much scrap is laid out in ground you have not reached yet", 1.0, 0.0, 5.0, 0.1, "x")
	_reg("scrap_xp", SECTION_WORLD, "PICKUP BONUSES", "XP Per Scrap", "XP for each unit of scrap collected, before upgrades", 3.0, 0.5, 15.0, 0.1, "XP")
	_reg("repair_crate_value", SECTION_WORLD, "PICKUP BONUSES", "Repair Crate Heals", "Health from a repair crate, depot ones included", 35.0, 1.0, 200.0, 1.0, "HP")
	_reg("scrap_cache_value", SECTION_WORLD, "PICKUP BONUSES", "Lying Scrap Value", "Scrap in each piece found lying around", 1.0, 0.0, 10.0, 0.1)
	_reg("wreck_scrap_value", SECTION_WORLD, "PICKUP BONUSES", "Wreck Scrap Value", "Scrap in each piece knocked out of a wreck in the desert", 1.0, 0.0, 10.0, 0.1)
	_reg("depot_hoard_reward", SECTION_WORLD, "PICKUP BONUSES", "Depot Hoard", "Size of the scrap hoard at a train depot", 3.0, 0.25, 10.0, 0.25, "x")
	_reg("gate_xp_reward", SECTION_WORLD, "PICKUP BONUSES", "Drift Gate XP", "Levels' worth of XP a perfect drift gate pays", 1.0, 0.0, 5.0, 0.05, "lvl")
	_reg("pickup_radius", SECTION_WORLD, "PICKUP BONUSES", "Pickup Range", "Distance scrap and crates fly to you from, before Scrap Magnet and the Scrap Pull chassis stat", 15.0, 2.0, 40.0, 0.5, "m")
	_reg("music_volume_db", SECTION_WORLD, "MUSIC", "Music Volume", "Level of the soundtrack against the engine and effects", -8.0, -40.0, 6.0, 0.5, "dB")


static func _sync_static(id: String, val: float) -> void:
	match id:
		"tyre_full_slip": tyre_full_slip = val
		"tyre_flash_share": tyre_flash_share = val
		"tyre_flash_rate": tyre_flash_rate = val
		"tyre_bulk_heat_rate": tyre_bulk_heat_rate = val
		"tyre_bulk_cool_rate": tyre_bulk_cool_rate = val
		"tyre_smoke_temp": tyre_smoke_temp = val
		"tyre_smoke_scrub_slip": tyre_smoke_scrub_slip = val
		"tyre_burnout_slip": tyre_burnout_slip = val
		"tyre_max_heat": tyre_max_heat = val
		"tyre_soak_start": tyre_soak_start = val
		"tyre_soak_cap": tyre_soak_cap = val
		"tyre_soak_rate": tyre_soak_rate = val
		"tyre_soak_drive_max": tyre_soak_drive_max = val
		"tyre_soak_cool_rate": tyre_soak_cool_rate = val
		"smoke_puffs_per_second": smoke_puffs_per_second = val
		"smoke_life_seconds": smoke_life_seconds = val
		"smoke_growth": smoke_growth = val
		"smoke_carry": smoke_carry = val
		"smoke_fling": smoke_fling = val
		"smoke_min_size_scale": smoke_min_size_scale = val
		"smoke_min_density_scale": smoke_min_density_scale = val
		"smoke_min_life_scale": smoke_min_life_scale = val
		"smoke_overheat_growth": smoke_overheat_growth = val
		"car_engine_accel": car_engine_accel = val
		"car_top_speed": car_top_speed = val
		"car_grip_front": car_grip_front = val
		"car_grip_rear": car_grip_rear = val
		"car_steer_lock_low": car_steer_lock_low = val
		"car_steer_lock_high": car_steer_lock_high = val
		"car_steer_speed": car_steer_speed = val
		"car_yaw_response": car_yaw_response = val
		"car_brake_decel": car_brake_decel = val
		"car_engine_braking": car_engine_braking = val
		"arcade_slide_rear_grip": arcade_slide_rear_grip = val
		"arcade_slide_in_rate": arcade_slide_in_rate = val
		"arcade_slide_out_rate": arcade_slide_out_rate = val
		"arcade_turn_in_yaw": arcade_turn_in_yaw = val
		"arcade_drift_hold_yaw": arcade_drift_hold_yaw = val
		"arcade_countersteer_yaw": arcade_countersteer_yaw = val
		"arcade_handbrake_rear_grip": arcade_handbrake_rear_grip = val
		"arcade_handbrake_engine_keep": arcade_handbrake_engine_keep = val
		"arcade_handbrake_yaw": arcade_handbrake_yaw = val
		"arcade_drift_angle_limit_deg": arcade_drift_angle_limit_deg = val
		"arcade_handbrake_angle_limit_deg": arcade_handbrake_angle_limit_deg = val
		"arcade_drift_carve_low": arcade_drift_carve_low = val
		"arcade_drift_carve_high": arcade_drift_carve_high = val
		"arcade_drift_drive_bonus": arcade_drift_drive_bonus = val
		"arcade_slide_scrub": arcade_slide_scrub = val
		"nitrous_thrust": nitrous_thrust = val
		"nitrous_top_speed": nitrous_top_speed = val
		"nitrous_seconds": nitrous_seconds = val
		"nitrous_drift_seconds_per_tank": nitrous_drift_seconds_per_tank = val
		"nitrous_pullback": nitrous_pullback = val
		"reverse_dash_speed": reverse_dash_speed = val
		"reverse_dash_cooldown": reverse_dash_cooldown = val
		"reverse_dash_distance": reverse_dash_distance = val
		"drift_pad_steer_full": drift_pad_steer_full = val
		"drift_pad_steer_expo": drift_pad_steer_expo = val
		"drift_pad_lock": drift_pad_lock = val
		"gyro_pad_range_deg": gyro_pad_range_deg = val
		"second_thumb_brake_min": second_thumb_brake_min = val
		"second_thumb_brake_ramp": second_thumb_brake_ramp = val
		"camera_pitch_slow_deg": camera_pitch_slow_deg = val
		"camera_pitch_fast_deg": camera_pitch_fast_deg = val
		"camera_distance_slow": camera_distance_slow = val
		"camera_distance_fast": camera_distance_fast = val
		"camera_fov_slow_deg": camera_fov_slow_deg = val
		"camera_fov_fast_deg": camera_fov_fast_deg = val
		"camera_look_ahead": camera_look_ahead = val
		"camera_target_follow_rate": camera_target_follow_rate = val
		"camera_drift_zoom_extra": camera_drift_zoom_extra = val
		"wall_bounce": wall_bounce = val
		"solid_damage_min_kmh": solid_damage_min_kmh = val
		"solid_damage_at_ref": solid_damage_at_ref = val
		"solid_damage_max": solid_damage_max = val
		"enemy_health_scale": enemy_health_scale = val
		"enemy_damage_scale": enemy_damage_scale = val
		"enemy_health_growth_seconds": enemy_health_growth_seconds = val
		"enemy_damage_growth_seconds": enemy_damage_growth_seconds = val
		"enemy_field_scale": enemy_field_scale = val
		"enemy_wave_rate": enemy_wave_rate = val
		"war_party_interval": war_party_interval = val
		"boss_interval": boss_interval = val
		"hoarder_interval": hoarder_interval = val
		"swarm_interval": swarm_interval = val
		"bomber_fuse_seconds": bomber_fuse_seconds = val
		"bomber_blast_radius": bomber_blast_radius = val
		"bomber_enemy_damage": bomber_enemy_damage = val
		"bomber_prime_range": bomber_prime_range = val
		"bomber_hurt_prime_frac": bomber_hurt_prime_frac = val
		"bomber_prime_speed_mult": bomber_prime_speed_mult = val
		"bomber_chain_fuse": bomber_chain_fuse = val
		"bomber_chain_pad": bomber_chain_pad = val
		"bomber_burn_seconds": bomber_burn_seconds = val
		"bomber_player_kick": bomber_player_kick = val
		"bomber_wave_weight": bomber_wave_weight = val
		"hoarder_escape_seconds": hoarder_escape_seconds = val
		"hoarder_spot_range": hoarder_spot_range = val
		"hoarder_despawn_range": hoarder_despawn_range = val
		"hoarder_escape_speed_mult": hoarder_escape_speed_mult = val
		"hoarder_spill_step": hoarder_spill_step = val
		"hoarder_spill_scrap": hoarder_spill_scrap = val
		"hoarder_jackpot_repairs": hoarder_jackpot_repairs = val
		"drummer_aura_radius": drummer_aura_radius = val
		"drummer_speed_bonus": drummer_speed_bonus = val
		"drummer_heal_frac": drummer_heal_frac = val
		"drummer_beat_seconds": drummer_beat_seconds = val
		"drummer_stagger_clear": drummer_stagger_clear = val
		"drummer_orbit_near": drummer_orbit_near = val
		"drummer_orbit_far": drummer_orbit_far = val
		"drummer_jam_blind": drummer_jam_blind = val
		"drummer_max_count": drummer_max_count = val
		"drummer_respawn_seconds": drummer_respawn_seconds = val
		"carrier_deploy_cooldown": carrier_deploy_cooldown = val
		"carrier_deploy_seconds": carrier_deploy_seconds = val
		"carrier_pod_count": carrier_pod_count = val
		"carrier_max_pods": carrier_max_pods = val
		"carrier_deploy_range": carrier_deploy_range = val
		"carrier_orbit_near": carrier_orbit_near = val
		"carrier_orbit_far": carrier_orbit_far = val
		"carrier_jam_blind": carrier_jam_blind = val
		"carrier_max_count": carrier_max_count = val
		"carrier_respawn_seconds": carrier_respawn_seconds = val
		"pod_hatch_seconds": pod_hatch_seconds = val
		"pod_hatch_bikes": pod_hatch_bikes = val
		"pod_buggy_chance": pod_buggy_chance = val
		"pod_buggy_time": pod_buggy_time = val
		"camel_spit_cooldown": camel_spit_cooldown = val
		"worm_warn_seconds": worm_warn_seconds = val
		"worm_up_seconds": worm_up_seconds = val
		"train_weak_hp": train_weak_hp = val
		"train_weak_hp_per_train": train_weak_hp_per_train = val
		"train_weak_damage_mult": train_weak_damage_mult = val
		"train_weak_kill_share": train_weak_kill_share = val
		"train_ram_damage_taken": train_ram_damage_taken = val
		"train_crew_hp": train_crew_hp = val
		"train_crew_hp_per_train": train_crew_hp_per_train = val
		"train_crew_replace_seconds": train_crew_replace_seconds = val
		"train_crash_damage": train_crash_damage = val
		"train_gun_damage": train_gun_damage = val
		"train_gun_cooldown": train_gun_cooldown = val
		"train_fire_damage": train_fire_damage = val
		"train_molotov_cooldown": train_molotov_cooldown = val
		"train_wrench_damage": train_wrench_damage = val
		"train_wrench_cooldown": train_wrench_cooldown = val
		"train_artillery_damage": train_artillery_damage = val
		"train_artillery_cooldown": train_artillery_cooldown = val
		"train_artillery_radius": train_artillery_radius = val
		"train_artillery_warn_seconds": train_artillery_warn_seconds = val
		"train_chase_speed": train_chase_speed = val
		"train_max_speed": train_max_speed = val
		"train_accel": train_accel = val
		"train_brake": train_brake = val
		"train_spawn_rate": train_spawn_rate = val
		"train_car_scrap": train_car_scrap = val
		"train_kill_scrap": train_kill_scrap = val
		"train_kill_repairs": train_kill_repairs = val
		"enemy_scrap_scale": enemy_scrap_scale = val
		"repair_drop_chance": repair_drop_chance = val
		"repair_drop_value": repair_drop_value = val
		"repair_crate_interval": repair_crate_interval = val
		"scrap_cache_rate": scrap_cache_rate = val
		"scrap_xp": scrap_xp = val
		"repair_crate_value": repair_crate_value = val
		"scrap_cache_value": scrap_cache_value = val
		"wreck_scrap_value": wreck_scrap_value = val
		"depot_hoard_reward": depot_hoard_reward = val
		"gate_xp_reward": gate_xp_reward = val
		"pickup_radius": pickup_radius = val
		"music_volume_db": music_volume_db = val


static func smoke_max_intensity() -> float:
	var denom := maxf(0.05, 1.0 - tyre_smoke_temp)
	return maxf(0.1, (tyre_max_heat - tyre_smoke_temp) / denom)


static func smoke_max_size_scale() -> float:
	return 1.0 + maxf(0.0, smoke_max_intensity() - 1.0) * smoke_overheat_growth


static func all_params() -> Array[ParamDef]:
	ensure_init()
	return _params


static func params_in_section(section: String) -> Array[ParamDef]:
	ensure_init()
	var result: Array[ParamDef] = []
	for p: ParamDef in _by_section.get(section, []):
		result.append(p)
	return result


static func groups_in_section(section: String) -> Array[String]:
	var groups: Array[String] = []
	for p in params_in_section(section):
		if not groups.has(p.group):
			groups.append(p.group)
	return groups


static func find(id: String) -> ParamDef:
	ensure_init()
	return _by_id.get(id, null)


static func set_value(id: String, val: float, persist: bool = true) -> void:
	ensure_init()
	var p: ParamDef = _by_id.get(id, null)
	if p == null:
		return
	var clamped := clampf(val, p.min_val, p.max_val)
	if absf(clamped - p.value) < 0.00001:
		return
	p.value = clamped
	_sync_static(id, clamped)
	if persist:
		save_local_overrides()
	_notify(id)


static func reset_param(id: String, persist: bool = true) -> void:
	ensure_init()
	var p: ParamDef = _by_id.get(id, null)
	if p == null:
		return
	set_value(id, p.default_val, persist)


static func reset_section(section: String, persist: bool = true, group: String = "") -> void:
	ensure_init()
	var changed := false
	for p: ParamDef in _by_section.get(section, []):
		if p.is_modified() and (group == "" or p.group == group):
			p.value = p.default_val
			_sync_static(p.id, p.default_val)
			changed = true
	if changed:
		if persist:
			save_local_overrides()
		_notify("*")


static func reset_all(delete_user_file: bool = true) -> void:
	ensure_init()
	for p in _params:
		p.value = p.default_val
		_sync_static(p.id, p.default_val)
	if delete_user_file and FileAccess.file_exists(USER_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_PATH))
	_notify("*")


static func modified_params(section: String = "") -> Array[ParamDef]:
	ensure_init()
	var out: Array[ParamDef] = []
	var src: Array = _by_section.get(section, []) if section != "" else _params
	for p: ParamDef in src:
		if p.is_modified():
			out.append(p)
	return out


static func to_export_dict(include_all: bool = true) -> Dictionary:
	ensure_init()
	var values := {}
	for p in _params:
		if include_all or p.is_modified():
			values[p.id] = snappedf(p.value, 0.0001)
	return {
		"version": 1,
		"values": values,
	}


static func apply_dict(data: Dictionary, persist: bool = false) -> int:
	ensure_init()
	var values: Variant = data.get("values", data)
	if not values is Dictionary:
		return 0
	var count := 0
	for k: Variant in (values as Dictionary).keys():
		var id := str(k)
		var p: ParamDef = _by_id.get(id, null)
		if p == null:
			continue
		var raw: Variant = (values as Dictionary)[k]
		if raw is float or raw is int:
			var clamped := clampf(float(raw), p.min_val, p.max_val)
			p.value = clamped
			_sync_static(id, clamped)
			count += 1
	if persist:
		save_local_overrides()
	_notify("*")
	return count


static func save_local_overrides() -> Dictionary:
	ensure_init()
	var payload := JSON.stringify(to_export_dict(false), "\t") + "\n"
	var file := FileAccess.open(USER_PATH, FileAccess.WRITE)
	var err := FileAccess.get_open_error()
	if file != null:
		file.store_string(payload)
		file.flush()
		err = file.get_error()
		file.close()
	return {"ok": err == OK, "path": USER_PATH, "count": modified_params().size()}


static func save_to_repo_file() -> Dictionary:
	ensure_init()
	var dir := RES_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var payload := JSON.stringify(to_export_dict(true), "\t") + "\n"
	var file := FileAccess.open(RES_PATH, FileAccess.WRITE)
	var err := FileAccess.get_open_error()
	if file != null:
		file.store_string(payload)
		file.flush()
		err = file.get_error()
		file.close()
	return {"ok": err == OK, "path": RES_PATH, "count": _params.size()}


static func load_overrides() -> void:
	# 1. Committed repo baseline (updates both default_val and live value).
	if FileAccess.file_exists(RES_PATH):
		var file := FileAccess.open(RES_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				var values: Variant = parsed.get("values", parsed)
				if values is Dictionary:
					for k: Variant in (values as Dictionary).keys():
						var id := str(k)
						var p: ParamDef = _by_id.get(id, null)
						var raw: Variant = (values as Dictionary)[k]
						if p != null and (raw is float or raw is int):
							var clamped := clampf(float(raw), p.min_val, p.max_val)
							p.default_val = clamped
							p.value = clamped
							_sync_static(id, clamped)
	# 2. Local device overrides (layered on top of repo baseline).
	if FileAccess.file_exists(USER_PATH):
		var file := FileAccess.open(USER_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				apply_dict(parsed, false)
