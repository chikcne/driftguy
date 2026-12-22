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

const SECTION_ORDER: Array[String] = [
	SECTION_TYRE_SMOKE,
	SECTION_CAR_DRIFT,
	SECTION_ABILITIES_INPUT,
	SECTION_CAMERA_IMPACTS,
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
}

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
		if step < 0.05:
			decimals = 2
		elif step < 0.5:
			decimals = 1
		elif step < 1.0:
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


static func reset_section(section: String, persist: bool = true) -> void:
	ensure_init()
	var changed := false
	for p: ParamDef in _by_section.get(section, []):
		if p.is_modified():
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
