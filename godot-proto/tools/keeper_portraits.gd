extends SceneTree

# Takes the keepers' portraits: seats each keeper's bust (scripts/busts/) in
# the studio and saves the picture where the game reads it,
# art/portraits/<outpost_id>.png, at Keepers.PORTRAIT_SIZE.
#
#   godot --path . -s res://tools/keeper_portraits.gd -- [keepers=all|id,id] [out=<dir>] [turns=deg,deg]
#
# It needs a window (not --headless) to draw anything. A temporary override.cfg
# with `[display] window/size/no_focus=true` keeps the window from taking the
# keyboard.
#
# out=<dir> saves somewhere else, to look at a portrait before it replaces the
# one in the game. turns=-60,60,180 saves the bust turned by those degrees as
# well, as <outpost_id>_turned_<deg>.png: the check that a bust holds up from
# the sides and is not only right from the front.
#
# Run `godot --headless --path . --import` afterwards, and commit the
# portrait's .import file with it.

const USAGE := "godot --path . -s res://tools/keeper_portraits.gd -- [keepers=all|id,id] [out=<dir>] [turns=deg,deg]"
const DRAWN_AT := 2 # times the portrait's size, then reduced: a smoother ink line
const SETTLE_FRAMES := 6
const SHADOW_MAP_SIZE := 4096 # the game's own is smaller; an edge of shadow on a face shows every texel

var _keepers: Array[String] = []
var _out_dir := ""
var _turns: Array[float] = []
var _studio: KeeperStudio
var _saved := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("keepers="):
			if value != "all":
				_keepers.assign(value.split(","))
		elif arg.begins_with("out="):
			_out_dir = value
		elif arg.begins_with("turns="):
			for turn: String in value.split(","):
				_turns.append(float(turn))
		else:
			print(USAGE)
			quit(1)
			return
	if _keepers.is_empty():
		for outpost_id in Route.all_outpost_ids():
			if KeeperBust.exists(outpost_id):
				_keepers.append(outpost_id)
	if _out_dir == "":
		_out_dir = ProjectSettings.globalize_path(Keepers.PORTRAIT_DIR)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP_SIZE, true)
	_studio = KeeperStudio.new()
	_studio.size = Keepers.PORTRAIT_SIZE * DRAWN_AT
	root.add_child(_studio)
	_take_all.call_deferred()


func _take_all() -> void:
	for outpost_id in _keepers:
		if not KeeperBust.exists(outpost_id):
			push_error("keeper_portraits: %s has no bust in %s." % [outpost_id, KeeperBust.BUST_DIR])
			continue
		await _take(outpost_id, 0.0, outpost_id)
		for turn in _turns:
			await _take(outpost_id, turn, "%s_turned_%d" % [outpost_id, int(turn)])
	print("keeper_portraits: %d pictures in %s" % [_saved, _out_dir])
	quit()


func _take(outpost_id: String, turned_deg: float, file_name: String) -> void:
	_studio.seat(outpost_id, turned_deg)
	for i in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := _studio.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(Keepers.PORTRAIT_SIZE.x, Keepers.PORTRAIT_SIZE.y, Image.INTERPOLATE_LANCZOS)
	var path := _out_dir.path_join(file_name + ".png")
	if picture.save_png(path) == OK:
		_saved += 1
		print("saved ", path)
	else:
		push_error("keeper_portraits: could not save %s." % path)
