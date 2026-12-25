extends "res://tools/drive_route.gd"

# One whole run, from the Desert to the lift out of Hell, with every step the
# game's own: the car is driven to each outpost and parked in it, a chassis
# tier is bought there, and the next round is driven from it. The run is quit
# in the middle of the second round and continued, and quit again with the
# game closed and opened, so it also crosses the save twice.
#
#   godot --path . --headless --fixed-fps 60 -s res://tools/full_run.gd -- [seed=N] [from=<outpost>] [minutes=N]
#
# There are no raiders and the car cannot die; the final boss is called and
# then killed outright (hell_fight.gd fights it). It is a check that a run
# holds together, not of whether one can be survived. It uses save files of
# its own and deletes them. minutes= is for each round (default 30). Exits 1
# if a round gets stuck or anything did not carry over.

const RUN_PATH := "user://full_run_run.json"
const PROFILE_PATH := "user://full_run_profile.json"
const STATS_PATH := "user://full_run_stats.json"
const LEVEL := 30 # what the car is taken to have reached in each round
const QUIT_AFTER := 60.0 # seconds into the round that is left halfway
const BOSS_WAIT := 40.0 # seconds the final boss has to show itself in
const LIFT_WAIT := 90.0 # and the run to be won once it is dead

var _rounds := 0
var _quits := 0
var _failures := 0
var _boss_clock := -1.0
var _boss_dead := false
var _waiting := 0


func _initialize() -> void:
	RunState.save_path = RUN_PATH
	Profile.save_path = PROFILE_PATH
	PlayerStats.save_path = STATS_PATH
	_delete_files()
	super()


func _delete_files() -> void:
	for path: String in [RUN_PATH, PROFILE_PATH, STATS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failures += int(not ok)


func _setup_run() -> void:
	seed(_seed)
	DevTuning.train_spawn_rate = 0.0
	_main._begin_run(_from)
	_main._run.run_seed = _seed
	_main._run.save()
	_drive_on()


func _drive_on() -> void:
	_main._drive_on()
	RoundHarness.draw_only_if_seen(_main, _draw)
	_main.autopilot = Callable(self, "_pilot")
	var car: CarBody = _main._car
	_start_time = _main._time
	_last_at = Vector2(car.x, car.z)
	_stuck_left = _left(car)
	_stuck_clock = 0.0
	_junction_x = INF
	_trail.clear()
	_minute = 0
	_driven = 0.0
	_hits = 0
	print("full_run: round %d, from %s, %.1f km to %s" % [_rounds + 1, _main._run.outpost_id, _stuck_left / 1000.0, _goal_name(car)])


func _process(delta: float) -> bool:
	if _main == null or _done:
		return _main == null
	if _waiting > 0:
		# The game has just been opened again: the title, then Continue.
		_waiting -= 1
		if _waiting == 0:
			_continue()
		return false
	if not _started:
		return super(delta)
	if _main._run == null:
		return _finish("the run is gone")
	if _main._run.ended:
		_check(_main._run_result.get("reason", "") == RunState.END_WON, "The run is won: %s" % [_main._run_result])
		_check(not RunState.has_save(), "and its save is gone")
		_check(_main._profile.knowledge > 0, "It paid %d Knowledge" % _main._profile.knowledge)
		return _finish("done")
	if _main._phase == GamePhase.OUTPOST:
		return _at_outpost()
	_main._level = LEVEL
	_main._invulnerable = 1.0 # one ram can take more than a full hull
	var elapsed: float = _main._time - _start_time
	if _rounds == 1 and _quits < 2 and elapsed > QUIT_AFTER:
		_quit_round()
		return false
	if _main._run.biome_index() == Route.BIOME_ORDER.size() - 1 and _left(_main._car) <= TERMINUS_REACHED:
		_final_boss()
		return false
	return super(delta)


func _at_outpost() -> bool:
	var run: RunState = _main._run
	_rounds += 1
	_check(run.rounds_completed == _rounds, "Parked at %s after %.1f km, %d hits, %.0f s; %d points earned" % [run.outpost_id, _driven / 1000.0, _hits, float(_main._time), run.points_earned])
	var saved := RunState.load_saved()
	_check(saved != null and saved.outpost_id == run.outpost_id and saved.points_earned == run.points_earned, "and it is saved there")
	# Nothing that changes how it drives: the autopilot does not brake for
	# corners, and a faster car runs wide of Suburban's and loses the path.
	for stat_id: String in [Chassis.MAX_HEALTH, Chassis.SCRAP_PULL]:
		if run.buy_chassis(stat_id):
			break
	_drive_on()
	return false


# Leaves the round for the title. The second time the game is closed as well.
func _quit_round() -> void:
	_quits += 1
	_main._set_phase(GamePhase.PAUSED)
	_main._return_to_title()
	_check(_main._phase == GamePhase.TITLE and RunState.has_save(), "Quitting mid-round keeps the save")
	if _quits == 2:
		_main.queue_free()
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
	_waiting = 5


func _continue() -> void:
	_main._continue_run()
	var run: RunState = _main._run
	_check(run != null and run.rounds_completed == _rounds and run.run_seed == _seed and run.points_spent > 0, "Continue comes back to %s with what was bought" % run.outpost_id)
	_drive_on()


func _final_boss() -> void:
	_main._hp = _main._stats.max_hp
	if _main._phase != GamePhase.PLAYING:
		_main._set_phase(GamePhase.PLAYING)
	if _boss_clock < 0.0:
		_boss_clock = _main._time
		print("full_run: in the Terminus after %.1f km, %d hits, %.0f s" % [_driven / 1000.0, _hits, float(_main._time)])
	var waited: float = _main._time - _boss_clock
	if not _boss_dead:
		for e: EnemySystem.Enemy in _main._enemies.active:
			if e.final_boss and e.life == EnemySystem.LIFE_ACTIVE and waited > 10.0:
				_main._enemies.hurt(e, 1e9)
				_boss_dead = true
				_boss_clock = _main._time
				_check(true, "The final boss came, and is killed")
				return
		if waited > BOSS_WAIT:
			_check(false, "The final boss came")
			_finish("no boss")
	elif waited > LIFT_WAIT:
		_check(false, "The run is won once the boss is dead")
		_finish("no win")


func _finish(how: String) -> bool:
	print("full_run: %s; %d rounds driven, %d failure(s)" % [how, _rounds + 1, _failures])
	_delete_files()
	_done = true
	quit(1 if _failures > 0 else 0)
	return false
