extends SceneTree

const USAGE := "godot --path . --disable-vsync --fixed-fps 60 -s res://tools/art_style_shots.gd -- <out_dir> [size=WxH] [frames=300,720] [start=420] [seed=1234] [styles=ink,riso] [probe=120]"
const SETTLE_FRAMES_PER_STYLE := 4
const DRIVE_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_D, KEY_SPACE, KEY_E]
const MID_GAME_LOADOUT: Array[String] = ["rich", "fan", "linger", "ember", "toxic", "gun", "mines", "grenades"]
const MID_GAME_LEVEL := 3
const DRIVE_CYCLE_SECONDS := 7.0

var _main: Node
var _out_dir := ""
var _shot_frames: Array[int] = [300]
var _start_seconds := 420.0
var _seed := 1234
var _style_ids: Array[String] = []
var _frame := 0
var _run_started := false
var _shooting := false
var _style_cursor := 0
var _settle := 0
var _probe_frames := 0


func _initialize() -> void:
	var size := Vector2i.ZERO
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("size="):
			size = Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1)))
		elif arg.begins_with("frames="):
			_shot_frames.clear()
			for part in value.split(","):
				_shot_frames.append(int(part))
		elif arg.begins_with("start="):
			_start_seconds = float(value)
		elif arg.begins_with("seed="):
			_seed = int(value)
		elif arg.begins_with("probe="):
			_probe_frames = int(value)
		elif arg.begins_with("styles="):
			_style_ids.assign(value.split(","))
		else:
			_out_dir = arg
	if _out_dir == "":
		print(USAGE)
		quit(1)
		return
	if _style_ids.is_empty():
		for style in ArtStyle.STYLES:
			_style_ids.append(style["id"])
	_shot_frames.sort()
	DirAccess.make_dir_recursive_absolute(_out_dir)

	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	if size != Vector2i.ZERO:
		DisplayServer.window_set_size(size)
	ArtStyle.ignore_saved_style = true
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
	if _shooting:
		return _shoot_next_style()
	if not _run_started:
		_start_mid_game_run()
		_run_started = true
	_frame += 1
	_drive()
	if _frame == _shot_frames[0]:
		_main.process_mode = Node.PROCESS_MODE_DISABLED
		_shooting = true
		_style_cursor = 0
		_settle = 0
		_main._art_style.set_style(_style_ids[0], false)
	return false


func _milliseconds_per_frozen_frame() -> float:
	for i in 10:
		RenderingServer.force_draw(false)
	var start := Time.get_ticks_usec()
	for i in _probe_frames:
		RenderingServer.force_draw(false)
	return float(Time.get_ticks_usec() - start) / 1000.0 / _probe_frames


func _shoot_next_style() -> bool:
	_settle += 1
	if _settle < SETTLE_FRAMES_PER_STYLE:
		return false
	var style_id := _style_ids[_style_cursor]
	var path := "%s/%s_%04d.png" % [_out_dir, style_id, _shot_frames[0]]
	root.get_texture().get_image().save_png(path)
	print("saved ", path, " ", root.size)
	if _probe_frames > 0:
		print("  %s: %.2f ms per frozen frame" % [style_id, _milliseconds_per_frozen_frame()])
	_style_cursor += 1
	_settle = 0
	if _style_cursor < _style_ids.size():
		_main._art_style.set_style(_style_ids[_style_cursor], false)
		return false
	_shot_frames.pop_front()
	if _shot_frames.is_empty():
		return true
	_main._art_style.set_style(ArtStyle.CLASSIC_ID, false)
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	_shooting = false
	return false
