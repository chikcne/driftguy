extends SceneTree

# godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_dev_progression.gd
#
# Verifies the Dev Mode Progression & Saves tools end-to-end:
#   - granting / clearing Knowledge points
#   - unlocking all outposts, toggling biomes, locking to Desert
#   - saving multiple meta progression snapshots as separate .cfg files
#   - switching between snapshots (Profile + PlayerStats + clearing active run)
#   - updating and deleting snapshots
#   - resetting all progress without deleting saved snapshots

const RUN_PATH := "user://verify_dev_prog_run.cfg"
const PROFILE_PATH := "user://verify_dev_prog_profile.cfg"
const STATS_PATH := "user://verify_dev_prog_stats.cfg"
const SNAP_DIR := "user://verify_dev_prog_snapshots"

var _failures := 0
var _main: Node


func _initialize() -> void:
	RunState.save_path = RUN_PATH
	Profile.save_path = PROFILE_PATH
	PlayerStats.save_path = STATS_PATH
	MetaSnapshots.snapshots_dir = SNAP_DIR
	_cleanup()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _cleanup() -> void:
	for path: String in [RUN_PATH, PROFILE_PATH, STATS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(SNAP_DIR):
		var da := DirAccess.open(SNAP_DIR)
		if da != null:
			da.list_dir_begin()
			while true:
				var f := da.get_next()
				if f.is_empty():
					break
				if not da.current_is_dir():
					DirAccess.remove_absolute(SNAP_DIR.path_join(f))
			da.list_dir_end()
		DirAccess.remove_absolute(SNAP_DIR)


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		_failures += 1


func _run() -> void:
	await process_frame
	var hud: GameHud = _main._hud
	var ui: DevModeUi = hud._dev_mode_ui
	var profile: Profile = _main._profile
	var stats: PlayerStats = _main._player_stats

	hud.open_dev_mode_screen(DevModeUi.SCREEN_HUB)
	_check(hud.is_dev_mode_open(), "Dev Mode hub opens")
	ui.navigate(DevModeUi.SCREEN_PROGRESSION)
	_check(ui._screen == DevModeUi.SCREEN_PROGRESSION, "Progression & Saves subscreen opens")

	# --- Knowledge points ---
	ui.progress_knowledge_add_requested.emit(50)
	ui.progress_knowledge_add_requested.emit(100)
	_check(profile.knowledge == 150, "Granting +50 and +100 Knowledge reaches 150")
	_check(hud.title_menu._knowledge_btn.text == "KNOWLEDGE · 150", "Title menu Knowledge button updates live")
	var reloaded := Profile.new()
	reloaded.load_profile()
	_check(reloaded.knowledge == 150, "Granted Knowledge persists to profile.cfg")

	ui.progress_knowledge_add_requested.emit(-10)
	_check(profile.knowledge == 140, "Subtracting 10 Knowledge gives 140")
	ui.progress_knowledge_clear_requested.emit()
	_check(profile.knowledge == 0, "Clearing Knowledge sets it to 0")

	# --- Outpost unlocks ---
	ui.progress_toggle_biome_outposts_requested.emit(3) # Suburban
	_check(profile.is_unlocked("suburban_path") and profile.is_unlocked("suburban_rail") and not profile.is_unlocked("urban_path"), "Toggling Suburban unlocks both Suburban outposts")
	ui.progress_toggle_biome_outposts_requested.emit(3)
	_check(not profile.is_unlocked("suburban_path") and not profile.is_unlocked("suburban_rail"), "Toggling Suburban again locks both")

	ui.progress_unlock_all_outposts_requested.emit()
	_check(profile.unlocked_outposts.size() == Route.all_outpost_ids().size(), "Unlock All Outposts unlocks all %d outposts" % Route.all_outpost_ids().size())
	reloaded = Profile.new()
	reloaded.load_profile()
	_check(reloaded.unlocked_outposts.size() == Route.all_outpost_ids().size(), "Unlocked outposts persist to profile.cfg")

	ui.progress_lock_outposts_requested.emit()
	_check(profile.unlocked_outposts == ["desert_path"], "Lock to Desert Only leaves only desert_path")

	# --- Snapshots: Stage A (Early Plains) ---
	ui.progress_knowledge_add_requested.emit(30)
	_check(profile.buy_knowledge(Chassis.TOP_SPEED), "Bought 1 Knowledge tier of Top Speed")
	var stage_a_knowledge := profile.knowledge
	ui.progress_toggle_biome_outposts_requested.emit(1) # Plains
	profile.runs_ended = 2
	profile.last_run = {"ending": RunState.END_DIED, "biome_id": "plains", "round_seconds": 420.0, "rounds_completed": 1}
	profile.dialogue["desert_path"] = {"next": 2, "generic": 0}
	profile.save_profile()
	stats.all_time["runs"] = 2.0
	stats.all_time["total_kills"] = 42.0
	stats.save_stats()

	ui.progress_snapshot_save_requested.emit("Early Plains", "")
	_check(FileAccess.file_exists(SNAP_DIR.path_join("early_plains.cfg")), "Early Plains snapshot stored as its own file early_plains.cfg")

	# Saving another snapshot with the same name creates a distinct file instead of overwriting.
	ui.progress_snapshot_save_requested.emit("Early Plains", "")
	_check(FileAccess.file_exists(SNAP_DIR.path_join("early_plains_2.cfg")), "Duplicate snapshot name creates a separate file early_plains_2.cfg")
	ui.progress_snapshot_delete_requested.emit("early_plains_2")
	_check(not FileAccess.file_exists(SNAP_DIR.path_join("early_plains_2.cfg")), "Deleting snapshot removes its file")

	# --- Snapshots: Stage B (Late Hell) ---
	ui.progress_knowledge_add_requested.emit(500)
	_check(profile.buy_knowledge(Chassis.MAX_HEALTH), "Bought Max Health tier for Late Hell")
	_check(profile.buy_knowledge(Chassis.MAX_HEALTH), "Bought second Max Health tier for Late Hell")
	var stage_b_knowledge := profile.knowledge
	ui.progress_unlock_all_outposts_requested.emit()
	profile.runs_ended = 12
	profile.last_run = {"ending": RunState.END_WON, "biome_id": "hell", "round_seconds": 1500.0, "rounds_completed": 8}
	profile.dialogue["hell_path"] = {"next": 5, "generic": 1}
	profile.save_profile()
	stats.all_time["runs"] = 12.0
	stats.all_time["total_kills"] = 999.0
	stats.save_stats()

	ui.progress_snapshot_save_requested.emit("Late Hell", "")
	_check(FileAccess.file_exists(SNAP_DIR.path_join("late_hell.cfg")), "Late Hell snapshot stored as its own file late_hell.cfg")

	var snaps := MetaSnapshots.list_snapshots()
	_check(snaps.size() == 2, "list_snapshots() finds both separate save files")

	# Start a run, pause it, open Dev Mode, and load Early Plains snapshot.
	hud.close_dev_mode_screen()
	_main._begin_run("hell_path")
	_main._drive_on()
	_main._set_phase(GamePhase.PAUSED)
	hud.open_dev_mode_screen(DevModeUi.SCREEN_PROGRESSION)
	_check(RunState.has_save() and _main._phase == GamePhase.PAUSED, "Active run saved and paused before loading snapshot")

	ui.progress_snapshot_load_requested.emit("early_plains")
	_check(_main._phase == GamePhase.TITLE and _main._run == null, "Loading a snapshot mid-run cleanly returns to Title")
	_check(hud.is_dev_mode_open() and not ui._in_run, "Dev Mode stays open and updates to out-of-run state")
	_check(not RunState.has_save(), "Loading a snapshot clears the mismatched saved run")
	_check(profile.knowledge == stage_a_knowledge and profile.knowledge_tier(Chassis.TOP_SPEED) == 1 and profile.knowledge_tier(Chassis.MAX_HEALTH) == 0, "Early Plains Knowledge and tiers restored")
	_check(profile.unlocked_outposts.size() == 3 and profile.is_unlocked("plains_path") and not profile.is_unlocked("hell_path"), "Early Plains unlocked outposts restored")
	_check(profile.runs_ended == 2 and int(profile.dialogue.get("desert_path", {}).get("next", 0)) == 2 and not profile.dialogue.has("hell_path"), "Early Plains driver count and keeper dialogue restored")
	_check(is_equal_approx(stats.all_time["total_kills"], 42.0) and is_equal_approx(stats.all_time["runs"], 2.0), "Early Plains career stats restored")

	# Switch to Late Hell snapshot.
	ui.progress_snapshot_load_requested.emit("late_hell")
	_check(profile.knowledge == stage_b_knowledge and profile.knowledge_tier(Chassis.MAX_HEALTH) == 2, "Switching to Late Hell restores its Knowledge and tiers")
	_check(profile.unlocked_outposts.size() == Route.all_outpost_ids().size(), "Switching to Late Hell restores all 15 outposts")
	_check(profile.runs_ended == 12 and int(profile.dialogue.get("hell_path", {}).get("next", 0)) == 5, "Switching to Late Hell restores its runs_ended and dialogue")
	_check(is_equal_approx(stats.all_time["total_kills"], 999.0), "Switching to Late Hell restores its career stats")

	# Update Late Hell snapshot in place.
	ui.progress_knowledge_add_requested.emit(10)
	ui.progress_snapshot_save_requested.emit("Late Hell", "late_hell")
	_check(MetaSnapshots.list_snapshots().size() == 2, "Updating an existing snapshot overwrites in place without duplicating")

	# --- Reset All Progress (while paused in a run) ---
	hud.close_dev_mode_screen()
	_main._begin_run("magma_path")
	_main._drive_on()
	_main._set_phase(GamePhase.PAUSED)
	hud.open_dev_mode_screen(DevModeUi.SCREEN_PROGRESSION)

	ui.progress_reset_all_requested.emit()
	_check(_main._phase == GamePhase.TITLE and _main._run == null and not RunState.has_save(), "Reset All Progress ends active run and clears run save")
	_check(profile.knowledge == 0 and profile.knowledge_tiers.is_empty(), "Reset All Progress wipes Knowledge and bought tiers")
	_check(profile.unlocked_outposts == ["desert_path"], "Reset All Progress locks all outposts back to desert_path")
	_check(profile.runs_ended == 0 and profile.last_run.is_empty() and profile.dialogue.is_empty(), "Reset All Progress wipes runs_ended, last_run and keeper dialogue")
	_check(is_equal_approx(stats.all_time["runs"], 0.0) and is_equal_approx(stats.all_time["total_kills"], 0.0), "Reset All Progress wipes career stats")
	_check(not hud.title_menu._continue_btn.visible and hud.title_menu._knowledge_btn.text == "KNOWLEDGE", "Title menu reflects fresh reset state")
	_check(MetaSnapshots.list_snapshots().size() == 2, "Reset All Progress preserves saved snapshots")

	# Load Late Hell back after reset and confirm the updated +10 Knowledge survived!
	ui.progress_snapshot_load_requested.emit("late_hell")
	_check(profile.knowledge == stage_b_knowledge + 10 and profile.unlocked_outposts.size() == Route.all_outpost_ids().size(), "Reloading updated Late Hell snapshot after full reset works")

	_cleanup()
	print("Dev progression verification: ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)
