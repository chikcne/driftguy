class_name PlayerStats
extends RefCounted

# Drift detection, per-run drift records, and persisted all-time stats.
#
# A "drift" is a continuous run of body slip >= DRIFT_MIN_ANGLE above
# DRIFT_MIN_SPEED. Short dips below the threshold (a manji crossover sweeping
# through 0 deg) are bridged by the manji hold timer: if the car is drifting
# again within DRIFT_HOLD_SECONDS the drift continues, and a resumption on the
# opposite side counts as a manji swing.

const SAVE_PATH := "user://player_stats.cfg"

const DRIFT_MIN_ANGLE := deg_to_rad(15.0)
const DRIFT_MIN_SPEED := 25.0 / 3.6
const DRIFT_HOLD_SECONDS := 0.5 # Manji hold timer: bridges crossovers / brief grip
const MANJI_MIN_SWINGS := 3 # left-right-left (2 direction changes)
const INPUT_GRACE_SECONDS := 0.35 # Drift-stick slider passes its deadzone mid-manji
const ANGLE_RECORD_MIN_SPEED := 40.0 / 3.6
const FAST_DRIFT_MIN_ANGLE := deg_to_rad(30.0)
const ANGLE_SMOOTH_RATE := 6.0 # Smooth peak angle so a single-frame spin spike doesn't count
const MAX_RECORD_ANGLE_DEG := 90.0

# Run/all-time record definitions: [key, label, mode, format]
# mode: "max" keeps the best value, "sum" accumulates across runs.
const DRIFT_RECORDS := [
	["longest_drift_s", "Longest drift", "max", "secs"],
	["longest_drift_m", "Longest drift distance", "max", "metres"],
	["longest_manji_s", "Longest manji", "max", "secs"],
	["most_manji_swings", "Most manji swings", "max", "count"],
	["longest_stick_drift_s", "Longest drift-stick drift", "max", "secs"],
	["longest_nitro_drift_s", "Longest nitro drift", "max", "secs"],
	["widest_angle_deg", "Widest drift angle", "max", "degrees"],
	["fastest_drift_kmh", "Fastest drift (30°+)", "max", "kmh"],
]
const DRIFT_TOTALS := [
	["drift_count", "Drifts", "sum", "count"],
	["manji_count", "Manjis", "sum", "count"],
	["total_drift_s", "Time drifting", "sum", "clock"],
	["total_drift_m", "Distance drifted", "sum", "km"],
]
const CAREER := [
	["runs", "Runs", "sum", "count"],
	["total_time_s", "Time driven", "sum", "clock"],
	["best_time_s", "Longest survival", "max", "clock"],
	["total_kills", "Raiders wrecked", "sum", "count"],
	["best_kills", "Most wrecked in a run", "max", "count"],
	["best_level", "Highest level", "max", "count"],
]

var run := {}
var all_time := {}
var new_records: Array[String] = [] # Keys where the last finished run beat the all-time best

var _active := false
var _drifting := false
var _drift_time := 0.0
var _drift_dist := 0.0
var _gap := 0.0
var _gap_dist := 0.0
var _side := 0
var _swings := 0
var _swing_start := 0.0
var _manji_start := -1.0
var _stick_time := 0.0
var _stick_gap := 0.0
var _nitro_time := 0.0
var _nitro_gap := 0.0
var _smooth_angle := 0.0


func _init() -> void:
	all_time = _empty()
	run = _empty()
	load_stats()


static func _all_defs() -> Array:
	return DRIFT_RECORDS + DRIFT_TOTALS + CAREER


static func _empty() -> Dictionary:
	var d := {}
	for def in _all_defs():
		d[def[0]] = 0.0
	return d


func load_stats() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for def in _all_defs():
		all_time[def[0]] = float(cfg.get_value("all_time", def[0], 0.0))


func save_stats() -> void:
	var cfg := ConfigFile.new()
	for def in _all_defs():
		cfg.set_value("all_time", def[0], all_time[def[0]])
	cfg.save(SAVE_PATH)


func begin_run() -> void:
	run = _empty()
	new_records.clear()
	_active = true
	_reset_drift()
	_smooth_angle = 0.0


func is_run_active() -> bool:
	return _active


# Call once per playing frame after the car has stepped.
func tick(dt: float, car: CarBody, moved: float, tail_drifting: bool, nitro: bool) -> void:
	if not _active or dt <= 0.0:
		return
	var angle := car.get_drift_angle()
	var abs_angle := absf(angle)
	var sliding := abs_angle >= DRIFT_MIN_ANGLE and car.speed >= DRIFT_MIN_SPEED and car.forward_speed > 0.0

	if sliding:
		var side := 1 if angle > 0.0 else -1
		if not _drifting:
			_drifting = true
			_drift_time = 0.0
			_drift_dist = 0.0
			_swings = 1
			_side = side
			_swing_start = 0.0
			_manji_start = -1.0
		elif _gap > 0.0:
			# Bridged a dip: the hold time and distance count toward this drift.
			_drift_time += _gap
			_drift_dist += _gap_dist
		if side != _side:
			_swings += 1
			if _manji_start < 0.0:
				_manji_start = _swing_start
			_swing_start = _drift_time
			_side = side
		_gap = 0.0
		_gap_dist = 0.0
		_drift_time += dt
		_drift_dist += moved
		_tick_sub(dt, tail_drifting, true)
		_tick_sub_nitro(dt, nitro, true)

		_smooth_angle = SimMath.damp(_smooth_angle, abs_angle, ANGLE_SMOOTH_RATE, dt)
		if car.speed >= ANGLE_RECORD_MIN_SPEED:
			_max("widest_angle_deg", minf(MAX_RECORD_ANGLE_DEG, rad_to_deg(_smooth_angle)))
		if abs_angle >= FAST_DRIFT_MIN_ANGLE:
			_max("fastest_drift_kmh", car.speed * 3.6)
	elif _drifting:
		_gap += dt
		_gap_dist += moved
		_smooth_angle = SimMath.damp(_smooth_angle, 0.0, ANGLE_SMOOTH_RATE, dt)
		_tick_sub(dt, false, false)
		_tick_sub_nitro(dt, false, false)
		if _gap > DRIFT_HOLD_SECONDS:
			_finish_drift()
	else:
		_smooth_angle = 0.0


func _tick_sub(dt: float, held: bool, drifting: bool) -> void:
	if drifting and held:
		_stick_time += _stick_gap + dt
		_stick_gap = 0.0
	elif _stick_time > 0.0:
		_stick_gap += dt
		if _stick_gap > INPUT_GRACE_SECONDS:
			_max("longest_stick_drift_s", _stick_time)
			_stick_time = 0.0
			_stick_gap = 0.0


func _tick_sub_nitro(dt: float, held: bool, drifting: bool) -> void:
	if drifting and held:
		_nitro_time += _nitro_gap + dt
		_nitro_gap = 0.0
	elif _nitro_time > 0.0:
		_nitro_gap += dt
		if _nitro_gap > INPUT_GRACE_SECONDS:
			_max("longest_nitro_drift_s", _nitro_time)
			_nitro_time = 0.0
			_nitro_gap = 0.0


func _finish_drift() -> void:
	if _drifting and _drift_time > 0.0:
		run["drift_count"] += 1.0
		run["total_drift_s"] += _drift_time
		run["total_drift_m"] += _drift_dist
		_max("longest_drift_s", _drift_time)
		_max("longest_drift_m", _drift_dist)
		if _swings >= MANJI_MIN_SWINGS:
			run["manji_count"] += 1.0
			_max("longest_manji_s", _drift_time - maxf(0.0, _manji_start))
			_max("most_manji_swings", float(_swings))
	if _stick_time > 0.0:
		_max("longest_stick_drift_s", _stick_time)
	if _nitro_time > 0.0:
		_max("longest_nitro_drift_s", _nitro_time)
	_reset_drift()


func _reset_drift() -> void:
	_drifting = false
	_drift_time = 0.0
	_drift_dist = 0.0
	_gap = 0.0
	_gap_dist = 0.0
	_side = 0
	_swings = 0
	_swing_start = 0.0
	_manji_start = -1.0
	_stick_time = 0.0
	_stick_gap = 0.0
	_nitro_time = 0.0
	_nitro_gap = 0.0


func _max(key: String, v: float) -> void:
	if v > run[key]:
		run[key] = v


# Close the run (death or restart), merge into all-time and save.
func end_run(seconds: float, kills: int, level: int) -> void:
	if not _active:
		return
	_finish_drift()
	_active = false
	run["runs"] = 1.0
	run["total_time_s"] = seconds
	run["best_time_s"] = seconds
	run["total_kills"] = float(kills)
	run["best_kills"] = float(kills)
	run["best_level"] = float(level)
	new_records.clear()
	var had_runs: bool = all_time["runs"] > 0.0 # First-ever run sets records without "new best" noise
	for def in _all_defs():
		var key: String = def[0]
		if def[2] == "sum":
			all_time[key] += run[key]
		elif run[key] > all_time[key]:
			if had_runs:
				new_records.append(key)
			all_time[key] = run[key]
	save_stats()


static func format_value(v: float, fmt: String) -> String:
	match fmt:
		"secs":
			return "%.1fs" % v
		"metres":
			return "%d m" % int(round(v))
		"km":
			return "%.2f km" % (v / 1000.0)
		"degrees":
			return "%d°" % int(round(v))
		"kmh":
			return "%d km/h" % int(round(v))
		"clock":
			if v < 60.0:
				return "%.1fs" % v
			var whole := int(floor(v))
			if whole >= 3600:
				return "%d:%02d:%02d" % [whole / 3600, (whole / 60) % 60, whole % 60]
			return "%02d:%02d" % [whole / 60, whole % 60]
		_:
			return str(int(round(v)))
