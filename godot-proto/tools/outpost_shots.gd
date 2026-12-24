extends SceneTree

# Opens the outpost screen for one outpost, several or all 15, with a sample
# visit, and saves a screenshot of each stage. For checking a garage, a
# portrait or a keeper's lines as they will be seen.
#
#   godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/outpost_shots.gd -- <out_dir> [outposts=all|id,id] [shots=flow,orbit,start,parts] [size=1792x828] [visits=N] [views=yaw:tilt:distance,...]
#
# It needs a window (not --headless) to draw anything; with --headless it
# still runs every step, which is the check that nothing errors. A temporary
# override.cfg with `[display] window/size/no_focus=true` keeps the window from
# taking the keyboard.
#
# shots (default flow,orbit,start):
#   flow    an arrival: the car rolling in with weapons, the keeper's first and
#           last line, the weapons coming off, the payout, the shop before and
#           after buying, the car leaving
#   orbit   the garage from five sides, high and low
#   start   the screen as a run starts here: nothing paid, nothing stripped
#   parts   each chassis part at tiers 0, 3 and 5, and the whole car at 3 and 5
#
# views=... replaces the orbit shots' camera angles with your own, in degrees
# and metres, and hides the shop so the whole room shows: views=290:10:9,0:30:8
#
# visits=N makes N earlier visits first, to see a later conversation in the
# keeper's queue (N at or past the end of the queue shows a generic line).
#
# The run and profile are samples; nothing is read from or saved to user://.

const USAGE := "godot --path . --display-driver x11 --disable-vsync --fixed-fps 60 -s res://tools/outpost_shots.gd -- <out_dir> [outposts=all|id,id] [shots=flow,orbit,start,parts] [size=1792x828] [visits=N] [views=yaw:tilt:distance,...]"
const SAMPLE_LEVEL := 12
const SAMPLE_BONUS := 4
const SAMPLE_POINTS := 44
const SAMPLE_LOADOUT := {"gun": 4, "ram": 3, "mines": 2, "rockets": 2, "fan": 2, "ember": 2, "toxic": 1, "rich": 1, "linger": 2}
const BUY_ORDER: Array[String] = [
	Chassis.TOP_SPEED, Chassis.TOP_SPEED, Chassis.TOP_SPEED, Chassis.ACCELERATION, Chassis.ACCELERATION,
	Chassis.NITRO_TANKS, Chassis.NITRO_TANKS, Chassis.SCRAP_PULL, Chassis.MAX_HEALTH, Chassis.TYRE_HEAT,
]
const ORBIT_VIEWS: Array[Dictionary] = [
	{"yaw_deg": 35.0, "tilt_deg": 12.0, "distance": 8.6},
	{"yaw_deg": 125.0, "tilt_deg": 30.0, "distance": 11.0},
	{"yaw_deg": 215.0, "tilt_deg": 6.0, "distance": 6.0},
	{"yaw_deg": 290.0, "tilt_deg": 18.0, "distance": 9.0},
	{"yaw_deg": 330.0, "tilt_deg": 52.0, "distance": 10.0},
]
const SETTLE_FRAMES := 45
const PART_TIERS: Array[int] = [0, 3, 5]


class SampleProfile:
	extends Profile

	func load_profile() -> void:
		pass

	func save_profile() -> void:
		pass


var _out_dir := ""
var _outposts: Array[String] = []
var _shots: Array[String] = ["flow", "orbit", "start"]
var _earlier_visits := 0
var _views: Array[Dictionary] = []
var _screen: OutpostScreen
var _saved := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("size="):
			DisplayServer.window_set_size(Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1))))
		elif arg.begins_with("outposts="):
			if value != "all":
				_outposts.assign(value.split(","))
		elif arg.begins_with("shots="):
			_shots.assign(value.split(","))
		elif arg.begins_with("visits="):
			_earlier_visits = int(value)
		elif arg.begins_with("views="):
			for view: String in value.split(","):
				_views.append({"yaw_deg": float(view.get_slice(":", 0)), "tilt_deg": float(view.get_slice(":", 1)), "distance": float(view.get_slice(":", 2))})
		else:
			_out_dir = arg
	if _out_dir == "":
		print(USAGE)
		quit(1)
		return
	if _outposts.is_empty():
		_outposts = Route.all_outpost_ids()
	DirAccess.make_dir_recursive_absolute(_out_dir)

	Input.emulate_touch_from_mouse = false
	root.gui_disable_input = true
	var layer := CanvasLayer.new()
	root.add_child(layer)
	_screen = OutpostScreen.new()
	layer.add_child(_screen)
	_run_all.call_deferred()


func _run_all() -> void:
	await _frames(4)
	for outpost_id in _outposts:
		if not Route.all_outpost_ids().has(outpost_id):
			push_error("outpost_shots: %s is not an outpost id." % outpost_id)
			continue
		if _shots.has("flow"):
			await _shoot_flow(outpost_id)
		if _shots.has("orbit"):
			await _shoot_orbit(outpost_id)
		if _shots.has("start"):
			await _shoot_start(outpost_id)
		if _shots.has("parts"):
			await _shoot_parts(outpost_id)
	print("outpost_shots: %d screenshots of %d outposts in %s" % [_saved, _outposts.size(), _out_dir])
	quit()


func _sample_run(outpost_id: String, chassis: Dictionary = {}) -> RunState:
	var run := RunState.new()
	run.outpost_id = outpost_id
	run.rounds_completed = Route.outpost_biome(outpost_id)
	run.points_earned = SAMPLE_POINTS + SAMPLE_LEVEL + SAMPLE_BONUS
	run.chassis = chassis.duplicate()
	return run


func _sample_profile(outpost_id: String) -> Profile:
	var profile := SampleProfile.new()
	profile.runs_ended = 3
	profile.last_run = {"ending": RunState.END_DIED, "biome_id": Route.BIOME_ORDER[0], "round_seconds": 540.0, "rounds_completed": 0}
	for i in _earlier_visits:
		Keepers.begin_visit(outpost_id, profile, {})
	return profile


func _arrival(outpost_id: String) -> Dictionary:
	var levels := Upgrades.empty_levels()
	for id: String in SAMPLE_LOADOUT:
		levels[id] = SAMPLE_LOADOUT[id]
	return {
		"outpost_id": outpost_id, "arriving": true, "level": SAMPLE_LEVEL, "payout": SAMPLE_LEVEL, "bonus": SAMPLE_BONUS,
		"levels": levels, "events": [OutpostScreen.EVENT_NEAR_DEAD],
	}


func _shoot_flow(outpost_id: String) -> void:
	_screen.open(_sample_run(outpost_id, {Chassis.HANDLING: 2, Chassis.NITRO_BURN: 1}), _sample_profile(outpost_id), _arrival(outpost_id))
	await _frames(70)
	await _save(outpost_id, "01_rolling_in")
	await _until(OutpostScreen.Stage.TALKING)
	_screen.advance() # shows the whole of the first line at once
	await _frames(SETTLE_FRAMES)
	await _save(outpost_id, "02_keeper_first_line")
	var last := 0
	while _screen.stage == OutpostScreen.Stage.TALKING and last < 40:
		last += 1
		if _screen.call("_on_last_line"):
			break
		_screen.advance()
		_screen.advance()
		await _frames(2)
	await _frames(20)
	await _save(outpost_id, "03_keeper_last_line")
	_screen.advance()
	await _until(OutpostScreen.Stage.PAYING)
	await _frames(34)
	await _save(outpost_id, "04_weapons_coming_off")
	await _frames(110)
	await _save(outpost_id, "05_paid")
	await _until(OutpostScreen.Stage.SHOPPING)
	await _frames(SETTLE_FRAMES)
	await _save(outpost_id, "06_shop")
	for stat_id in BUY_ORDER:
		_screen.shop.select(Chassis.stat_ids().find(stat_id))
		_screen.shop.confirm()
		await _frames(6)
	await _frames(SETTLE_FRAMES)
	await _save(outpost_id, "07_shop_after_buying")
	_screen.view.look_from(_screen.view.garage.camera_home)
	await _frames(SETTLE_FRAMES)
	await _save(outpost_id, "08_bought_from_home")
	_screen.drive_on()
	await _frames(50)
	await _save(outpost_id, "09_driving_on")
	await _frames(60)
	_screen.close()
	await _frames(2)


func _shoot_orbit(outpost_id: String) -> void:
	_screen.open(_sample_run(outpost_id, {Chassis.TOP_SPEED: 2, Chassis.NITRO_TANKS: 2}), _sample_profile(outpost_id), {"outpost_id": outpost_id, "arriving": false})
	_screen.skip_exchange()
	await _until(OutpostScreen.Stage.SHOPPING)
	var views := ORBIT_VIEWS if _views.is_empty() else _views
	if not _views.is_empty():
		_screen.shop.visible = false
		_screen.view.frame_car(Vector2.ZERO)
	for i in views.size():
		_screen.view.look_from(views[i], true)
		await _frames(SETTLE_FRAMES)
		await _save(outpost_id, "1%d_orbit_yaw%03d" % [i, posmod(int(views[i]["yaw_deg"]), 360)])
	_screen.close()
	await _frames(2)


func _shoot_start(outpost_id: String) -> void:
	_screen.open(_sample_run(outpost_id), _sample_profile(outpost_id), {
		"outpost_id": outpost_id, "arriving": false, "events": [OutpostScreen.EVENT_NEW_DRIVER],
	})
	await _until(OutpostScreen.Stage.TALKING)
	_screen.advance()
	await _frames(SETTLE_FRAMES)
	await _save(outpost_id, "20_run_starts_here")
	_screen.close()
	await _frames(2)


func _shoot_parts(outpost_id: String) -> void:
	var run := _sample_run(outpost_id)
	_screen.open(run, _sample_profile(outpost_id), {"outpost_id": outpost_id, "arriving": false})
	_screen.skip_exchange()
	await _until(OutpostScreen.Stage.SHOPPING)
	for stat_id in Chassis.stat_ids():
		_screen.shop.select(Chassis.stat_ids().find(stat_id))
		for tier in PART_TIERS:
			run.chassis = {stat_id: tier}
			_screen.view.car.set_chassis(run.chassis)
			_screen.shop.refresh()
			_screen.view.look_from(ChassisParts.PARTS[stat_id]["view"], true, true)
			await _frames(12)
			await _save(outpost_id, "part_%s_t%d" % [stat_id, tier])
	for tier: int in [3, 5]:
		run.chassis = {}
		for stat_id in Chassis.stat_ids():
			run.chassis[stat_id] = tier
		_screen.view.car.set_chassis(run.chassis)
		_screen.shop.refresh()
		for yaw: float in [35.0, 150.0, -80.0]:
			_screen.view.look_from({"yaw_deg": yaw, "tilt_deg": 16.0, "distance": 7.2}, true, true)
			await _frames(12)
			await _save(outpost_id, "parts_all_t%d_yaw%03d" % [tier, int(posmod(int(yaw), 360))])
	_screen.close()
	await _frames(2)


func _until(stage: OutpostScreen.Stage) -> void:
	var waited := 0
	while _screen.stage != stage and waited < 900:
		waited += 1
		await process_frame
	if _screen.stage != stage:
		push_error("outpost_shots: the screen never reached stage %d." % stage)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _save(outpost_id: String, shot: String) -> void:
	await RenderingServer.frame_post_draw
	_saved += 1
	if DisplayServer.get_name() == "headless":
		return
	var path := "%s/%s_%s.png" % [_out_dir, outpost_id, shot]
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
