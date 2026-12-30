extends SceneTree

# godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_run.gd
#
# Plays the run spine end to end and checks it: a run opens in its starting
# outpost, parking pays out and saves, the next round starts fresh in the next
# biome, chassis and Knowledge tiers change the car, the save survives a
# restart of the game, quitting mid-round resumes at the outpost, and every
# way a run ends (destroyed, abandoned, won, replaced) pays its Knowledge.
#
# Rounds are ended by setting main.gd's _forced_park, which the game reads
# beside Route.outpost_parked_in(), so nothing here depends on the route's
# geometry. It keeps its own save files and deletes them.

const RUN_PATH := "user://verify_run_save.cfg"
const PROFILE_PATH := "user://verify_run_profile.cfg"
const STATS_PATH := "user://verify_run_stats.cfg"
const DEATH_FRAMES := 120

var _failures := 0
var _main: Node


func _initialize() -> void:
	RunState.save_path = RUN_PATH
	Profile.save_path = PROFILE_PATH
	PlayerStats.save_path = STATS_PATH
	_delete_files()
	_boot()
	_run.call_deferred()


func _boot() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _delete_files() -> void:
	for path: String in [RUN_PATH, PROFILE_PATH, STATS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		_failures += 1


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 0.0001 * maxf(1.0, absf(b))


func _play(frames: int) -> void:
	for i in frames:
		await process_frame


# Ends the round under way in `outpost_id`, as driving into it would.
func _park(outpost_id: String) -> void:
	_main._forced_park = outpost_id
	await _play(2)


func _run() -> void:
	await process_frame
	_check_costs()
	_check_run_state()
	await _check_first_round()
	await _check_second_round()
	await _check_quit_and_restart()
	await _check_death()
	await _check_win()
	await _check_abandon_and_replace()
	await _check_test_drive()
	_check_navigation()
	await _check_keyboard_and_gamepad()
	_delete_files()
	print("Run verification: ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)


func _check_costs() -> void:
	var costs: Array[int] = []
	var learn: Array[int] = []
	for tier in Chassis.MAX_TIER:
		costs.append(Chassis.chassis_cost(tier))
		learn.append(Chassis.knowledge_cost(tier))
	var run_points := Chassis.typical_full_run_points()
	var share := float(run_points) / float(Chassis.chassis_tree_cost())
	_check(absf(share - Chassis.TREE_SHARE_PER_FULL_RUN) < 0.05, "A full run's %d points buy %d%% of the chassis tree (%d points; tiers cost %s)" % [run_points, int(round(share * 100.0)), Chassis.chassis_tree_cost(), costs])
	var per_run := Chassis.TYPICAL_PAID_ROUNDS_PER_RUN * float(Chassis.TYPICAL_LEVEL_PER_ROUND) / float(RunState.POINTS_PER_KNOWLEDGE)
	var runs := float(Chassis.knowledge_tree_cost()) / per_run
	_check(absf(runs - Chassis.RUNS_TO_MAX_KNOWLEDGE) < 3.0, "Maxing Knowledge takes %.0f typical runs (%d Knowledge at %.0f a run; tiers cost %s)" % [runs, Chassis.knowledge_tree_cost(), per_run, learn])
	_check(Chassis.chassis_cost(Chassis.MAX_TIER) == -1 and Chassis.knowledge_cost(Chassis.MAX_TIER) == -1, "A stat at its top tier has no next cost")
	_check(Chassis.start_grant(0) == 0 and Chassis.start_grant(1) == 9 and Chassis.start_grant(7) == 63, "Starting grants are 60%% of typical earnings: %d in the Plains, %d in Hell" % [Chassis.start_grant(1), Chassis.start_grant(7)])
	var fifth := true
	for stat_id in Chassis.stat_ids():
		fifth = fifth and _near(Chassis.multiplier(stat_id, 1, 0), Chassis.multiplier(stat_id, 0, 5))
	_check(fifth, "Five Knowledge tiers are worth one chassis tier in every stat")
	_check(Chassis.STATS.size() == 8 and Chassis.MAX_TIER == 5, "There are eight stats of five tiers")


# RunState on its own, with no game around it.
func _check_run_state() -> void:
	var profile := Profile.new()
	var run := RunState.begin("desert_path")
	run.transient = true # keeps this one off the disk
	var visit := run.arrive("rainforest_path", 7, 100.0, 3, 1.0, {"gun": 2}, 4.5)
	_check((visit["events"] as Array).has(OutpostScreen.EVENT_SKIPPED_OUTPOST), "Parking two biomes on is reported as skipping an outpost")
	_check(visit["events"].size() == 1 and int(visit["payout"]) == 6 and int(visit["levels_gained"]) == 6, "A plain arrival pays levels gained (6) and reports nothing else")
	var visit2 := run.arrive("suburban_path", 10, 100.0, 5, 1.0)
	_check(int(visit2["payout"]) == 3 and run.level == 10 and int(run.levels["gun"]) == 2 and _near(run.scrap, 0.0), "A second arrival pays only new levels gained (3) and keeps carried upgrades")
	var reward := run.claim_nemesis(profile, "plains", 3)
	_check(int(reward["points"]) == Chassis.nemesis_bonus(3) and Chassis.nemesis_bonus(3) > Chassis.nemesis_bonus(1), "Later copies of a nemesis pay more (%d, then %d)" % [Chassis.nemesis_bonus(1), Chassis.nemesis_bonus(3)])
	_check(not profile.is_unlocked("rainforest_path"), "A test drive unlocks nothing")

	for reason: String in [RunState.END_DIED, RunState.END_ABANDONED]:
		var early := RunState.begin("desert_path")
		var before := profile.knowledge
		var result := early.finish(profile, reason, 45, 60.0, 0)
		_check(int(result["points_earned"]) == 0 and int(result["knowledge"]) == 2 and profile.knowledge == before + 2, "A run %s at level 45 before its first outpost counts half its levels: 2 Knowledge" % reason)
	_check(int(RunState.begin("desert_path").finish(profile, RunState.END_DIED, 19, 60.0, 0)["knowledge"]) == 0, "and at level 19 it is worth none")


func _check_first_round() -> void:
	_check(_main._phase == GamePhase.TITLE and _main._run == null, "The game opens on the title with no run")
	_check(not _main._hud.title_menu._continue_btn.visible, "Continue is hidden when no run is saved")
	_check(_main._profile.runs_ended == 0 and _main._profile.driver_number() == 1 and _main._profile.last_run.is_empty(), "Before any run has ended this is driver 1, with no run before it")

	_main._begin_run("desert_path")
	var visit: Dictionary = _main._run_menus.last_visit
	_check(_main._phase == GamePhase.OUTPOST and _main._run.outpost_id == "desert_path", "A new run opens in its starting outpost")
	_check(not visit["arriving"] and int(visit["payout"]) == 0 and (visit["events"] as Array).has(OutpostScreen.EVENT_NEW_DRIVER), "Nothing is paid there, and the keeper is told it is a new driver")
	_check(RunState.has_save(), "The run is saved as it begins")
	_check(_main._run_menus._outpost.visible and not _main._run_menus._fallback.visible, "The outpost screen is up, and its stand-in stays out of the way")

	_main._drive_on()
	_check(_main._phase == GamePhase.PLAYING and Route.round_biome == 0, "Drive On starts the round in the Desert")
	_check(_near(_main._time, 0.0) and _main._level == 1 and _near(_main._hp, _main._stats.max_hp), "It starts at 0:00, level 1, full health")
	_check(_main._nitro_tanks == Upgrades.BASE_NITROUS_START_TANKS and _near(_main._stats.magnet_radius, 15.0), "A bare car starts with %d nitro tanks and pulls scrap from 15 m" % _main._nitro_tanks)
	_check(not _main._run_menus._fallback.visible and not _main._run_menus._outpost.visible, "The outpost screen closes")

	await _play(30)
	_check(_main._time > 0.4, "The round clock runs")
	_main.nemesis_killed("desert", 1)
	_check(_main._run.pending_bonus_points == Chassis.nemesis_bonus(1) and _main._run.points_earned == 0, "Killing a nemesis banks %d points for the next outpost" % Chassis.nemesis_bonus(1))
	var reloaded := Profile.new()
	reloaded.load_profile()
	_check(reloaded.is_unlocked("plains_path") and reloaded.is_unlocked("plains_rail") and not reloaded.is_unlocked("rainforest_path"), "It unlocks both outposts at the end of that biome, saved in the profile")

	_main._level = 12
	_main._scrap = 5.5
	_main._time = RunState.MIDNIGHT_SECONDS + 100.0
	_main._kills = 40
	_main._hp = 10.0
	_main._levels["gun"] = 3
	await _park("plains_path")
	visit = _main._run_menus.last_visit
	var run: RunState = _main._run
	var expected_points := 11 + Chassis.nemesis_bonus(1)
	_check(_main._phase == GamePhase.OUTPOST and run.outpost_id == "plains_path" and run.rounds_completed == 1, "Parking ends the round at the outpost")
	_check(run.points_earned == expected_points and run.pending_bonus_points == 0, "It pays a point per level gained plus the nemesis bonus (%d)" % run.points_earned)
	_check(visit["arriving"] and int(visit["level"]) == 12 and int(visit["payout"]) == 11 and int(visit["bonus"]) == Chassis.nemesis_bonus(1), "The visit carries the level, the payout and the bonus")
	_check(int(visit["levels"]["gun"]) == 3, "The visit carries the upgrades the car arrived with")
	var events: Array = visit["events"]
	_check(
		events.has(OutpostScreen.EVENT_AFTER_MIDNIGHT) and events.has(OutpostScreen.EVENT_NEMESIS_KILLED)
		and events.has(OutpostScreen.EVENT_NEAR_DEAD) and not events.has(OutpostScreen.EVENT_SKIPPED_OUTPOST)
		and not events.has(OutpostScreen.EVENT_NEW_DRIVER),
		"The visit reports arriving after midnight, nearly dead, with a nemesis killed: %s" % [events],
	)

	var saved := RunState.load_saved()
	_check(
		saved != null and saved.outpost_id == "plains_path" and saved.start_outpost_id == "desert_path"
		and saved.points_earned == run.points_earned and saved.rounds_completed == 1 and saved.run_seed == run.run_seed
		and saved.kills == 40 and saved.best_level == 12 and saved.level == 12 and _near(saved.scrap, 5.5)
		and int(saved.levels["gun"]) == 3 and saved.nemeses_killed == run.nemeses_killed,
		"The save round-trips with carried upgrades, level and scrap",
	)


func _check_second_round() -> void:
	var run: RunState = _main._run
	var start_points := run.points_available()
	var bought := true
	for stat_id: String in [Chassis.TOP_SPEED, Chassis.MAX_HEALTH, Chassis.NITRO_TANKS, Chassis.NITRO_BURN, Chassis.SCRAP_PULL, Chassis.TYRE_HEAT]:
		bought = bought and run.buy_chassis(stat_id)
	_check(bought and run.points_available() == start_points - 6 * Chassis.chassis_cost(0), "Six first tiers cost %d points" % (6 * Chassis.chassis_cost(0)))
	var saved_spent := run.points_spent
	run.points_spent = run.points_earned + run.points_granted
	_check(not run.buy_chassis(Chassis.ACCELERATION) and run.chassis_tier(Chassis.ACCELERATION) == 0, "A tier that costs more than is left cannot be bought")
	run.points_spent = saved_spent
	_check(RunState.load_saved().chassis_tier(Chassis.TOP_SPEED) == 1, "Buying saves the run")

	_main._drive_on()
	var stats: Upgrades.Stats = _main._stats
	_check(_main._phase == GamePhase.PLAYING and Route.round_biome == 1, "The next round starts in the Plains")
	_check(_near(_main._time, 0.0) and _main._kills == 0, "The clock and kills are reset")
	_check(_main._level == 12 and int(_main._levels["gun"]) == 3 and _near(_main._scrap, 5.5) and _main._car_model.gun.visible, "Upgrades, level, scrap and weapon mount carry over")
	_check(_near(stats.max_hp, 112.0) and _near(_main._hp, 112.0), "Max Health tier 1: 112 hull, and the car starts full")
	_check(_near(stats.top_speed, DevTuning.car_top_speed * 1.05) and _near(_main._car.top_speed, stats.top_speed), "Top Speed tier 1: +5% on the car")
	_check(_near(stats.magnet_radius, 15.0 * 1.15), "Scrap Pull tier 1: %.2f m" % stats.magnet_radius)
	_check(_near(stats.nitro_seconds, DevTuning.nitrous_seconds * 1.1), "Nitro Burn tier 1: a tank burns %.2f s" % stats.nitro_seconds)
	_check(stats.nitro_max_tanks == 7 and _main._nitro_tanks == 2 and _near(_main._nitro_charge, 0.4), "Nitro Tanks tier 1: carries 7, starts with 2 and 40% of a third")
	_check(_near(_main._car.tyre_heat_capacity, 1.08), "Tyre Heat tier 1: the tyres hold 8% more heat")

	run.chassis[Chassis.ACCELERATION] = 2
	run.chassis[Chassis.HANDLING] = 2
	_main._derive_stats()
	stats = _main._stats
	_check(_near(stats.engine_accel, DevTuning.car_engine_accel * 1.12), "Acceleration tier 2: +12%")
	_check(_near(stats.steer_speed, DevTuning.car_steer_speed * 1.1) and _near(stats.grip_front, DevTuning.car_grip_front * 1.05), "Handling tier 2: +10% steering, +5% front grip")

	_main._levels["gearing"] = 1
	_main._levels["magnet"] = 1
	_main._derive_stats()
	stats = _main._stats
	_check(_near(stats.top_speed, DevTuning.car_top_speed * (1.0 + Upgrades.GEARING_SPEED) * 1.05), "Chassis tiers multiply on top of a round's mods")
	_check(_near(stats.magnet_radius, 15.0 * (1.0 + Upgrades.MAGNET_RANGE) * 1.15), "Scrap Magnet and Scrap Pull multiply (%.2f m)" % stats.magnet_radius)

	var profile: Profile = _main._profile
	profile.knowledge = 100
	var stat_k_cost := 0
	var learned := true
	for tier in Chassis.MAX_TIER:
		stat_k_cost += Chassis.knowledge_cost(tier)
		learned = learned and profile.buy_knowledge(Chassis.TOP_SPEED)
	_check(learned and profile.knowledge == 100 - stat_k_cost and not profile.buy_knowledge(Chassis.TOP_SPEED), "Five Knowledge tiers of one stat cost %d, and there is no sixth" % stat_k_cost)
	_main._levels["gearing"] = 0
	_main._derive_stats()
	_check(_near(_main._stats.top_speed, DevTuning.car_top_speed * 1.10), "Maxed Top Speed Knowledge adds a chassis tier's worth: +10% in all")
	profile.buy_knowledge(Chassis.MAX_HEALTH)
	_main._derive_stats()
	_check(_near(_main._stats.max_hp, roundf(100.0 * (1.0 + 0.12 * 1.2))), "One Knowledge tier of Max Health: %d hull" % int(_main._stats.max_hp))


func _check_quit_and_restart() -> void:
	await _play(20)
	_main._level = 16
	_main._levels["mines"] = 2
	_main._set_phase(GamePhase.PAUSED)
	_main._return_to_title()
	_check(_main._phase == GamePhase.TITLE and _main._run == null and RunState.has_save(), "Quitting to the title keeps the saved run")
	_check(_main._hud.title_menu._continue_btn.visible, "Continue is offered")

	# The game is closed and opened again.
	_main.queue_free()
	await _play(2)
	_boot()
	await _play(2)
	_check(_main._phase == GamePhase.TITLE and _main._hud.title_menu._continue_btn.visible, "After a restart of the game, Continue is still offered")
	var stat_k_cost := 0
	for tier in Chassis.MAX_TIER:
		stat_k_cost += Chassis.knowledge_cost(tier)
	_check(_main._profile.knowledge_tier(Chassis.TOP_SPEED) == 5 and _main._profile.is_unlocked("plains_rail") and _main._profile.knowledge == 100 - stat_k_cost - Chassis.knowledge_cost(0), "The profile comes back: Knowledge, its tiers and the unlocked outposts")

	_main._continue_run()
	var visit: Dictionary = _main._run_menus.last_visit
	var run: RunState = _main._run
	var expected_points := 11 + Chassis.nemesis_bonus(1)
	_check(_main._phase == GamePhase.OUTPOST and run.outpost_id == "plains_path" and not visit["arriving"], "Continue resumes at the last outpost, paying nothing")
	_check(run.points_earned == expected_points and run.points_spent == 6 * Chassis.chassis_cost(0) and run.chassis_tier(Chassis.SCRAP_PULL) == 1 and run.rounds_completed == 1, "Its points and chassis are as they were saved")
	_check(not (visit["events"] as Array).has(OutpostScreen.EVENT_NEW_DRIVER), "It is not a new driver")
	_main._drive_on()
	_check(_main._phase == GamePhase.PLAYING and _main._level == 12 and _near(_main._time, 0.0) and int(_main._levels["gun"]) == 3 and int(_main._levels["mines"]) == 0 and _near(_main._scrap, 5.5) and Route.round_biome == 1, "The round that was quit restarts from the outpost's saved upgrades")


func _check_death() -> void:
	await _play(10)
	var before: int = _main._profile.knowledge
	_main._level = 15
	_main._hp = 0.0
	await _play(2)
	_check(_main._phase == GamePhase.DYING, "A destroyed car is dying")
	await _play(DEATH_FRAMES)
	var result: Dictionary = _main._run_result
	_check(_main._phase == GamePhase.GAMEOVER and result["reason"] == RunState.END_DIED, "Then the run is over")
	_check(int(result["knowledge"]) == 2 and _main._profile.knowledge == before + 2, "Its 21 points become 2 Knowledge; the round it died in pays nothing")
	_check(not RunState.has_save(), "A finished run's save is deleted")
	var reloaded := Profile.new()
	reloaded.load_profile()
	_check(reloaded.knowledge == before + 2 and reloaded.runs_ended == 1, "The Knowledge is saved in the profile")
	_check(reloaded.driver_number() == 2 and _main._profile.driver_number() == 2, "The next driver is number 2, and the profile on disk says so")
	var last: Dictionary = reloaded.last_run
	_check(last.get("ending") == "died" and last.get("biome_id") == "plains" and int(last.get("rounds_completed", -1)) == 1, "The profile on disk remembers that the last run died in the Plains after 1 round")
	_check(float(last.get("round_seconds", -1.0)) > 0.0 and float(last["round_seconds"]) < 5.0 and float(last["round_seconds"]) < float(result["seconds"]), "It keeps that round's clock (%.2f s), not the run's whole time" % float(last.get("round_seconds", -1.0)))
	var career: Dictionary = _main._player_stats.all_time
	_check(_near(career["rounds"], 1.0) and _near(career["furthest_biome"], 2.0) and _near(career["knowledge_earned"], 2.0) and _near(career["best_level"], 15.0), "Career stats record the rounds, the furthest biome (%s) and the Knowledge" % PlayerStats.format_value(career["furthest_biome"], "biome"))
	_main._return_to_title()
	_check(_main._phase == GamePhase.TITLE and _main._run == null and not _main._hud.title_menu._continue_btn.visible, "Back on the title there is nothing to continue")


func _check_win() -> void:
	var profile: Profile = _main._profile
	_main._begin_run("plains_rail")
	var run: RunState = _main._run
	_check(run.points_granted == 9 and run.points_available() == 9 and run.points_earned == 0, "A run started in the Plains is granted 9 points to spend")
	_check(run.buy_chassis(Chassis.ACCELERATION), "The grant buys chassis in the starting outpost")
	_main._drive_on()
	_check(Route.round_biome == 1 and _near(_main._stats.engine_accel, DevTuning.car_engine_accel * 1.06), "Its first round is in the Plains, with what the grant bought")
	var before := profile.knowledge
	_main.nemesis_killed("hell", 1)
	_check(profile.knowledge == before + Chassis.HELL_NEMESIS_KNOWLEDGE, "Hell's nemesis pays %d Knowledge at once" % Chassis.HELL_NEMESIS_KNOWLEDGE)
	_main._level = 20
	await _park("rainforest_path")
	_check(run.points_earned == 19 + Chassis.nemesis_bonus(1), "The outpost pays levels gained plus bonus")
	_main._drive_on()
	await _play(5)
	_main._level = 28
	_main.win_run()
	var result: Dictionary = _main._run_result
	var earned := 19 + Chassis.nemesis_bonus(1) + 8
	_check(_main._phase == GamePhase.GAMEOVER and result["reason"] == RunState.END_WON, "win_run() ends the run")
	_check(int(result["points_earned"]) == earned and int(result["knowledge_from_points"]) == earned / 10, "The last round is paid too, and the 9 granted points do not count (%d points, %d Knowledge)" % [earned, earned / 10])
	_check(int(result["win_bonus"]) == Chassis.WIN_KNOWLEDGE and profile.knowledge == before + Chassis.HELL_NEMESIS_KNOWLEDGE + earned / 10 + Chassis.WIN_KNOWLEDGE, "Winning adds %d Knowledge" % Chassis.WIN_KNOWLEDGE)
	_check(not RunState.has_save() and _near(_main._player_stats.all_time["runs_won"], 1.0), "The save is deleted and the win is counted")
	_check(profile.runs_ended == 2 and profile.driver_number() == 3, "A won run counts as ended: the next driver is number 3")
	_check(profile.last_run["ending"] == "won" and profile.last_run["biome_id"] == "rainforest" and int(profile.last_run["rounds_completed"]) == 2, "The last run is remembered as won in the Rainforest after 2 rounds")
	_main._return_to_title()


func _check_abandon_and_replace() -> void:
	var profile: Profile = _main._profile
	_main._begin_run("desert_path")
	_main._drive_on()
	_main._level = 11
	await _park("plains_path")
	_main._drive_on()
	await _play(5)
	var before := profile.knowledge
	_main._set_phase(GamePhase.PAUSED)
	_main._hud.abandon_pressed.emit()
	_check(_main._phase == GamePhase.GAMEOVER and _main._run_result["reason"] == RunState.END_ABANDONED and profile.knowledge == before + 1, "Abandon Run ends the run and pays its Knowledge")
	_check(not RunState.has_save(), "An abandoned run's save is deleted")
	_check(profile.runs_ended == 3 and profile.last_run["ending"] == "abandoned" and profile.last_run["biome_id"] == "plains" and int(profile.last_run["rounds_completed"]) == 1 and float(profile.last_run["round_seconds"]) > 0.0, "It counts as ended, and is remembered as abandoned in the Plains after 1 round")
	_main._return_to_title()

	_main._begin_run("desert_path")
	_main._drive_on()
	_main._level = 31
	await _park("plains_path")
	_main._set_phase(GamePhase.PLAYING)
	_main._set_phase(GamePhase.PAUSED)
	_main._hud.quit_to_title_pressed.emit()
	before = profile.knowledge
	_main._begin_run("desert_path")
	_check(profile.knowledge == before + 3 and _main._run.points_earned == 0 and _main._run.rounds_completed == 0, "Starting a new run over a saved one pays the saved one's Knowledge first")
	_check(profile.runs_ended == 4 and profile.last_run["ending"] == "abandoned" and profile.last_run["biome_id"] == "plains" and _near(float(profile.last_run["round_seconds"]), 0.0), "The saved run counts as abandoned at its outpost, with the clock at zero")
	_main._hud.debug_run_requested.emit("hell_rail")
	_check(profile.knowledge == before + 3 and _main._run.outpost_id == "hell_rail" and _main._run.points_granted == Chassis.start_grant(7), "The Debug Menu starts a run at any outpost, locked or not")
	_check(profile.runs_ended == 5 and profile.last_run["biome_id"] == "desert" and int(profile.last_run["rounds_completed"]) == 0, "The run it replaced counts as ended too")
	_main._drive_on()
	_main._set_phase(GamePhase.PAUSED)
	_main._debug_park()
	_check(_main._phase == GamePhase.GAMEOVER and _main._run_result["reason"] == RunState.END_WON, "Its Park Now wins the run from Hell, where there is no outpost ahead")
	_check(profile.runs_ended == 6 and profile.last_run["ending"] == "won" and profile.last_run["biome_id"] == "hell", "That run is remembered as won in Hell")
	_main._return_to_title()
	_main._hud.debug_run_requested.emit("urban_path")
	_main._drive_on()
	_main._set_phase(GamePhase.PAUSED)
	_main._debug_park()
	await _play(2)
	_check(_main._phase == GamePhase.OUTPOST and _main._run.outpost_id == "subterranean_path", "Elsewhere it parks at the next path outpost")
	_main._set_phase(GamePhase.PLAYING)
	_main._finish_run(RunState.END_ABANDONED)
	_main._return_to_title()
	var reloaded := Profile.new()
	reloaded.load_profile()
	_check(reloaded.runs_ended == 7 and reloaded.driver_number() == 8, "Seven runs have ended, by every route, and the profile on disk agrees: driver 8 is next (%d ended)" % reloaded.runs_ended)
	var kept: Dictionary = reloaded.last_run
	var same: bool = kept.get("ending") == profile.last_run["ending"] and kept.get("biome_id") == profile.last_run["biome_id"] and int(kept.get("rounds_completed", -1)) == int(profile.last_run["rounds_completed"]) and _near(float(kept.get("round_seconds", -1.0)), float(profile.last_run["round_seconds"]))
	_check(same and kept.get("ending") == "abandoned" and kept.get("biome_id") == "subterranean" and int(kept.get("rounds_completed", -1)) == 1, "The last run's summary comes back from disk as it was written: %s" % [kept])


func _check_test_drive() -> void:
	var before: int = _main._profile.knowledge
	_main._start_run()
	_check(_main._phase == GamePhase.PLAYING and _main._run.transient and not RunState.has_save(), "_start_run() with no run is a throwaway round that saves nothing")
	_main._level = 40
	_main._hp = 0.0
	await _play(DEATH_FRAMES)
	_check(_main._phase == GamePhase.GAMEOVER and _main._profile.knowledge == before, "It pays nothing when it ends")
	_check(_main._profile.runs_ended == 7 and _main._profile.last_run["biome_id"] == "subterranean", "It is not counted as a run, and leaves the last run's summary alone")
	_main._return_to_title()


func _check_navigation() -> void:
	_check(NavHud.format_distance(21430.0) == "OUTPOST 21.4 KM" and NavHud.format_distance(644.0) == "OUTPOST 640 M", "The distance reads in kilometres, then in tens of metres")
	_main._start_run()
	_main._run_menus.show_route(_main._car, _main._camera)
	var nav: NavHud = _main._run_menus._nav
	_check(nav._distance.text == NavHud.format_distance(Route.distance_to_outpost(_main._car.x, _main._car.z)), "The HUD shows the distance to the next outpost (%s)" % nav._distance.text)
	var on_path := Route.nearest_path_point(_main._car.x, _main._car.z).distance_to(Vector2(_main._car.x, _main._car.z)) < 60.0
	_check(nav._path_on != on_path, "The path needle is %s while the path is %s" % ["hidden" if on_path else "shown", "under the car" if on_path else "off screen"])
	nav._point_at(Vector2(_main._car.x + 300.0, _main._car.z - 400.0), _main._car, _main._camera)
	_check(nav._path_on and nav._path_words == "PATH 500 M", "With the path 500 m off and out of sight, the needle shows and says so (%s)" % nav._path_words)
	nav._point_at(Vector2(_main._car.x + 8.0, _main._car.z + 6.0), _main._car, _main._camera)
	_check(not nav._path_on, "It hides again once the path is on screen")
	_main._set_phase(GamePhase.PAUSED)
	_check(not nav.visible and not _main._hud._timer_label.visible and not _main._hud._top_bar.visible, "Behind the pause screen the level, the clock and the navigation readouts are hidden")
	_main._set_phase(GamePhase.PLAYING)
	_check(nav.is_visible_in_tree() and _main._hud._timer_label.is_visible_in_tree() and _main._hud._top_bar.is_visible_in_tree(), "They come back when the round resumes")
	_main._return_to_title()
	_check(is_equal_approx(_main._run_menus._knowledge.color.a, 1.0) and is_equal_approx(_main._run_menus._picker.color.a, 1.0), "The Knowledge shop and the outpost picker cover the title completely")


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)
		await process_frame


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event)
		await process_frame


func _focused() -> String:
	var held := root.gui_get_focus_owner()
	return (held as Button).text if held is Button else ""


# Every screen of the run, driven with keys and a gamepad alone.
func _check_keyboard_and_gamepad() -> void:
	var menus: RunMenus = _main._run_menus
	_check(_main._phase == GamePhase.TITLE and root.gui_get_focus_owner() == null, "Nothing is focused until a key or pad is used")
	await _key(KEY_DOWN)
	_check(_focused() == "NEW RUN", "The first key lands on the title's New Run")
	await _key(KEY_RIGHT)
	_check(_focused().begins_with("KNOWLEDGE"), "Right moves to Knowledge")
	await _key(KEY_ENTER)
	_check(menus._knowledge.visible, "Enter opens the Knowledge shop")
	await _key(KEY_DOWN)
	_check(menus._knowledge.is_ancestor_of(root.gui_get_focus_owner()), "Focus moves into it (%s)" % _focused())
	_main._profile.knowledge = 50
	menus._knowledge.open(_main._profile)
	await _key(KEY_ESCAPE)
	_check(not menus._knowledge.visible, "Escape closes it")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(_focused() == "NEW RUN", "A gamepad's d-pad lands on New Run too")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	_check(menus._knowledge.visible, "Right and A open the Knowledge shop")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var learn := root.gui_get_focus_owner() as Button
	_check(learn != null and learn.text.begins_with("LEARN"), "The pad lands on a stat to learn (%s)" % _focused())
	var total := 0
	for stat_id in Chassis.stat_ids():
		total += _main._profile.knowledge_tier(stat_id)
	await _pad(JOY_BUTTON_A)
	var after := 0
	for stat_id in Chassis.stat_ids():
		after += _main._profile.knowledge_tier(stat_id)
	_check(after == total + 1 and _main._profile.knowledge < 50, "A buys the tier")
	await _pad(JOY_BUTTON_B)
	_check(not menus._knowledge.visible, "B closes the shop")

	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	_check(_focused() == "NEW RUN", "Back on the title, focus returns to its buttons")
	await _key(KEY_ENTER)
	_check(menus._picker.visible, "Enter on New Run opens the outpost picker")
	await _key(KEY_RIGHT)
	_check(menus._picker.is_ancestor_of(root.gui_get_focus_owner()), "Focus moves into the picker (%s)" % _focused().replace("\n", " "))
	await _key(KEY_ESCAPE)
	_check(not menus._picker.visible, "Escape closes the picker")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check(_main._phase == GamePhase.OUTPOST and _main._run.outpost_id == "desert_path", "Enter twice more starts a run from the Desert")
	# The outpost screen: B passes the keeper's talk, Y jumps to Drive On, A
	# presses it, and the car takes a moment to roll out.
	await _play(30)
	await _pad(JOY_BUTTON_B)
	_check(menus._outpost.stage == OutpostScreen.Stage.SHOPPING, "B passes the keeper's talk and the shop opens")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_check(_main._run.chassis_tier(Chassis.stat_ids()[1]) == 0 and _main._phase == GamePhase.OUTPOST, "A on a stat the run cannot afford buys nothing")
	await _pad(JOY_BUTTON_Y)
	await _pad(JOY_BUTTON_A)
	await _play(150)
	_check(_main._phase == GamePhase.PLAYING, "Y then A drive on from the outpost")
	_check(root.gui_get_focus_owner() == null, "Nothing keeps focus during play")

	await _key(KEY_ESCAPE)
	_check(_main._phase == GamePhase.PAUSED, "Escape pauses")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "RESUME", "The pad lands on Resume")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "Quit to Title", "Down reaches Quit to Title")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focused() == "Abandon Run", "And then Abandon Run")
	await _pad(JOY_BUTTON_A)
	_check(_main._phase == GamePhase.PAUSED and _focused() != "Abandon Run", "Abandon Run asks first (%s)" % _focused())
	await _pad(JOY_BUTTON_A)
	_check(_main._phase == GamePhase.GAMEOVER and _main._run_result["reason"] == RunState.END_ABANDONED, "A second press abandons the run")
	await _key(KEY_ENTER)
	_check(_main._phase == GamePhase.TITLE, "Enter on the game-over screen returns to the title")
