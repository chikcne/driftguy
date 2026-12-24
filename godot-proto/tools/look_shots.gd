extends SceneTree

const USAGE := "godot --path . --disable-vsync --fixed-fps 60 -s res://tools/look_shots.gd -- <out_dir> [size=WxH] [frames=560,1300] [start=420] [seed=1234] [clocks=0,720,1020,1800] [biomes=desert,plains,...]"
const DRIVE_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_D, KEY_SPACE, KEY_E]
const MID_GAME_LOADOUT: Array[String] = ["rich", "fan", "linger", "ember", "toxic", "gun", "mines", "grenades"]
const MID_GAME_LEVEL := 3
const DRIVE_CYCLE_SECONDS := 7.0
const SETTLE_FRAMES := 4

var _main: Node
var _out_dir := ""
var _shot_frames: Array[int] = [560]
var _start_seconds := 420.0
var _seed := 1234
var _frame := 0
var _run_started := false
var _clocks: Array[float] = []
var _biomes: Array[String] = []
var _views: Array[Dictionary] = []
var _view_cursor := -1
var _settle := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("size="):
			DisplayServer.window_set_size(Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1))))
		elif arg.begins_with("frames="):
			_shot_frames.clear()
			for part in value.split(","):
				_shot_frames.append(int(part))
		elif arg.begins_with("start="):
			_start_seconds = float(value)
		elif arg.begins_with("clocks="):
			for part in value.split(","):
				_clocks.append(float(part))
		elif arg.begins_with("biomes="):
			for part in value.split(","):
				_biomes.append(part)
		elif arg.begins_with("seed="):
			_seed = int(value)
		else:
			_out_dir = arg
	if _out_dir == "":
		print(USAGE)
		quit(1)
		return
	_shot_frames.sort()
	DirAccess.make_dir_recursive_absolute(_out_dir)

	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _start_mid_game_run() -> void:
	seed(_seed)
	_main._start_run()
	seed(_seed)
	var levels: Dictionary = _main._levels
	for id in MID_GAME_LOADOUT:
		levels[id] = MID_GAME_LEVEL
	levels["salvo"] = 1
	_main._stats = Upgrades.derive_stats(levels)
	Upgrades.apply_to_car(_main._car, _main._stats)
	_main._sync_car_attachments()
	_main._time = _start_seconds


func _hold_key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _drive() -> void:
	_main._hp = _main._stats.max_hp
	_main._scrap = 0.0
	if _main._phase != GamePhase.PLAYING:
		_main._set_phase(GamePhase.PLAYING)
	var t := fmod(float(_frame) / 60.0, DRIVE_CYCLE_SECONDS)
	var drifting := t > 3.2
	_hold_key(KEY_W, true)
	_hold_key(KEY_D, drifting and t < 5.6)
	_hold_key(KEY_A, (not drifting and t > 1.2 and t < 1.9) or t >= 5.6)
	_hold_key(KEY_SPACE, drifting and fmod(t, 1.2) < 0.75)
	_hold_key(KEY_E, t > 0.2 and t < 0.3)
	Input.flush_buffered_events()


func _process(_delta: float) -> bool:
	if _view_cursor >= 0:
		return _shoot_next_view()
	if not _run_started:
		_start_mid_game_run()
		_run_started = true
	_frame += 1
	_drive()
	if _frame != _shot_frames[0]:
		return false
	if _clocks.is_empty() and _biomes.is_empty():
		_save("frame_%04d" % _frame)
		_shot_frames.pop_front()
		return _shot_frames.is_empty()
	_views = _views_of_this_frame()
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_view_cursor = 0
	_settle = 0
	_show_view(_views[0])
	return false


func _views_of_this_frame() -> Array[Dictionary]:
	var biomes := _biomes if not _biomes.is_empty() else [_main._look.biome_id] as Array[String]
	var clocks := _clocks if not _clocks.is_empty() else [_main._time] as Array[float]
	var views: Array[Dictionary] = []
	for biome in biomes:
		for clock in clocks:
			views.append({"biome": biome, "clock": clock})
	return views


func _show_view(view: Dictionary) -> void:
	_main._look.show_biome(view["biome"], 0.0)
	_main._look.show_run_time(view["clock"])
	_main._vehicle_lights.show_lamps(_main._look.lamps_on, _main._car, _main._enemies.active)


func _shoot_next_view() -> bool:
	_settle += 1
	if _settle < SETTLE_FRAMES:
		return false
	var view := _views[_view_cursor]
	_save("frame_%04d_%s_clock_%04d" % [_frame, view["biome"], int(view["clock"])])
	_view_cursor += 1
	_settle = 0
	if _view_cursor < _views.size():
		_show_view(_views[_view_cursor])
		return false
	_shot_frames.pop_front()
	if _shot_frames.is_empty():
		return true
	_view_cursor = -1
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	return false


func _save(shot_name: String) -> void:
	var path := "%s/%s.png" % [_out_dir, shot_name]
	root.get_texture().get_image().save_png(path)
	print("saved ", path, " ", root.size)
