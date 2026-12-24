extends SceneTree

# Screenshots of the run screens, for looking at after a change to any of
# them: the title, the outpost picker, the Knowledge shop, the outpost
# stand-in, the playing HUD's navigation, the pause screen and the game-over
# payout.
#
#   godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/run_shots.gd -- <out_dir> [size=1792x828]
#
# It needs a window (not --headless). It keeps its own save files and deletes
# them. A temporary override.cfg with `[display] window/size/no_focus=true`
# keeps it from taking the keyboard.

const RUN_PATH := "user://run_shots_save.cfg"
const PROFILE_PATH := "user://run_shots_profile.cfg"
const STATS_PATH := "user://run_shots_stats.cfg"
const SETTLE_FRAMES := 6

var _main: Node
var _out_dir := ""


func _initialize() -> void:
	var size := Vector2i(1792, 828)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("size="):
			var dims := arg.get_slice("=", 1).split("x")
			size = Vector2i(int(dims[0]), int(dims[1]))
		else:
			_out_dir = arg
	if _out_dir.is_empty():
		print("usage: -s res://tools/run_shots.gd -- <out_dir> [size=1792x828]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_size(size)
	Input.emulate_touch_from_mouse = false
	RunState.save_path = RUN_PATH
	Profile.save_path = PROFILE_PATH
	PlayerStats.save_path = STATS_PATH
	_delete_files()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_shoot_everything.call_deferred()


func _delete_files() -> void:
	for path: String in [RUN_PATH, PROFILE_PATH, STATS_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _play(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(shot_name: String) -> void:
	await _play(SETTLE_FRAMES)
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [_out_dir, shot_name]
	root.get_texture().get_image().save_png(path)
	print("saved ", path, " ", root.size)


func _hold(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _shoot_everything() -> void:
	await _play(20)
	var menus: RunMenus = _main._run_menus
	var profile: Profile = _main._profile
	await _save("01_title")

	menus._picker.open(profile, null)
	await _save("02_picker_first_time")
	menus._picker.close()

	# A profile some way in: three biomes' nemeses killed, some Knowledge bought.
	for id: String in ["plains_path", "plains_rail", "rainforest_path", "rainforest_rail", "suburban_path", "suburban_rail"]:
		profile.unlock_outpost(id)
	profile.knowledge = 23
	profile.knowledge_tiers = {Chassis.TOP_SPEED: 2, Chassis.MAX_HEALTH: 3, Chassis.SCRAP_PULL: 1, Chassis.NITRO_TANKS: 5}
	menus.show_title()
	menus._knowledge.open(profile)
	await _save("03_knowledge")
	menus._knowledge.default_focus().grab_focus()
	await _save("04_knowledge_keyboard_focus")
	menus._knowledge.close()

	menus._picker.open(profile, null)
	menus._picker.default_focus().grab_focus()
	await _save("05_picker_unlocked")

	_main._begin_run("rainforest_path")
	await _save("06_outpost_start_with_grant")
	_main._run.buy_chassis(Chassis.TOP_SPEED)
	_main._run.buy_chassis(Chassis.TOP_SPEED)
	_main._run.buy_chassis(Chassis.NITRO_TANKS)
	_main._drive_on()
	_hold(KEY_W, true)
	await _play(150)
	_hold(KEY_D, true)
	await _play(40)
	_hold(KEY_D, false)
	await _save("07_hud")

	# The path lies off screen to the south-east; the route itself is not asked.
	_main.nemesis_killed("rainforest", 1)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	menus._nav._point_at(Vector2(_main._car.x + 300.0, _main._car.z - 200.0), _main._car, _main._camera)
	await _save("08_hud_path_arrow_and_nemesis")
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	_hold(KEY_W, false)

	_main._set_phase(GamePhase.PAUSED)
	await _save("09_pause")
	_main._hud._resume_btn.grab_focus()
	await _save("10_pause_keyboard_focus")

	_main._set_phase(GamePhase.PLAYING)
	_main._level = 24
	_main._kills = 310
	_main._time = RunState.MIDNIGHT_SECONDS + 75.0
	_main._levels["gun"] = 4
	_main._forced_park = "suburban_path"
	await _play(3)
	await _save("11_outpost_arrive")

	_main._drive_on()
	await _play(30)
	_main._set_phase(GamePhase.PAUSED)
	_main._hud.quit_to_title_pressed.emit()
	await _save("12_title_continue")
	menus._picker.open(profile, RunState.load_saved())
	await _save("13_picker_over_saved_run")
	menus._picker.close()

	_main._continue_run()
	_main._drive_on()
	_hold(KEY_W, true)
	await _play(120)
	_hold(KEY_W, false)
	_main._level = 17
	_main._kills = 190
	_main._hp = 0.0
	await _play(140)
	await _save("14_gameover_wrecked")
	_main._return_to_title()

	_main._debug_begin_run("hell_path")
	_main._drive_on()
	await _play(60)
	_main.nemesis_killed("hell", 2)
	_main._level = 31
	_main._kills = 520
	_main._time = 1502.0
	_main.win_run()
	await _save("15_gameover_won")
	_main._return_to_title()

	_main._start_run()
	_main._set_phase(GamePhase.PAUSED)
	_main._hud.open_debug_screen(_main._levels)
	await _save("16_debug_menu")

	_delete_files()
	quit(0)
