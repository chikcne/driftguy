class_name OutpostScreen
extends Control

# The screen shown while parked at an outpost: its garage with the car on
# show, the keeper's talking head, the payout, and the chassis shop. See
# design/PLAN.md. Owned by the garage-and-dialogue area; the run spine opens
# it and waits for drive_on_pressed.
#
# The 3D is GarageView, the garage a Garage script per outpost
# (scripts/garages/), the keeper's words Keepers, the shop ChassisShop.
#
# What is on screen is the stage:
#
#   CLOSED --open()--> ARRIVING
#   ARRIVING --the car has rolled in, or a tap--> TALKING
#   TALKING --the last line is passed, or Skip--> PAYING when the visit pays, else SHOPPING
#   PAYING --the weapons are off and the points counted, or a tap--> SHOPPING
#   SHOPPING --Drive On--> LEAVING
#   LEAVING --the car has rolled out--> emits drive_on_pressed and waits to be closed
#   any --close()--> CLOSED
#
# Input, all three ways:
#   touch   drag to orbit, pinch to zoom, tap to move the talk on, buttons for the rest
#   keys    A/D or left/right orbit, R/F tilt, Z/X zoom, W/S or up/down pick a
#           shop row, Enter or Space confirm, Tab jumps to Drive On, Esc skips the talk
#   pad     right stick orbits, triggers zoom, d-pad or left stick pick a row,
#           A confirms, B skips the talk, Y jumps to Drive On
#
# While it is open the game world behind it is not drawn.

signal drive_on_pressed

# Things that just happened, which a keeper may remark on. Passed in
# visit["events"].
const EVENT_NEW_DRIVER := "new_driver" # this driver's first outpost
const EVENT_AFTER_MIDNIGHT := "after_midnight"
const EVENT_NEMESIS_KILLED := "nemesis_killed"
const EVENT_NEAR_DEAD := "near_dead"
const EVENT_SKIPPED_OUTPOST := "skipped_outpost"

enum Stage { CLOSED, ARRIVING, TALKING, PAYING, SHOPPING, LEAVING }

const TYPE_CHARS_PER_SECOND := 58.0
const INPUT_GUARD_SECONDS := 0.35
const SETTLE_SECONDS := 0.45
const PAY_HOLD_SECONDS := 1.4
const POINT_TICK_GAP := 0.048
const FADE_SECONDS := 0.4
const TAP_MAX_PIXELS := 12.0
const TAP_MAX_SECONDS := 0.4
const DRAG_YAW_DEG_PER_PIXEL := 0.3
const DRAG_TILT_DEG_PER_PIXEL := 0.2
const HELD_YAW_DEG_PER_SECOND := 110.0
const HELD_TILT_DEG_PER_SECOND := 55.0
const HELD_ZOOM_PER_SECOND := 0.9
const STICK_DEAD_ZONE := 0.2
const SIDE_MARGIN := 22.0
const EDGE_MARGIN := 14.0
const BADGE_SIZE := Vector2(150.0, 50.0)
const TALK_HEIGHT := 172.0
const TALK_MAX_WIDTH := 760.0
const MINI_PORTRAIT := Vector2(72.0, 90.0)
# How far off-centre the car is drawn in each layout, as a share of the view.
const FRAME_TALKING := Vector2(0.05, 0.11)
const FRAME_SHOPPING := Vector2(-0.14, 0.02)

var view: GarageView
var shop: ChassisShop
var stage := Stage.CLOSED

var _run: RunState
var _profile: Profile
var _visit := {}
var _outpost_id := ""
var _arriving := false
var _lines: Array[String] = []
var _payout_line := ""
var _line := 0
var _revealed := 0.0
var _stage_left := 0.0 # seconds until the stage ends by itself; 0 when it waits for input
var _guard := 0.0
var _points_shown := 0.0
var _points_displayed := 0
var _last_point_tick := -1.0
var _points_tween: Tween
var _strip_levels := {}
var _touches := {} # finger index -> {"at": Vector2, "moved": float, "since": float}
var _clock := 0.0
var _has_orbited := false
var _pad_was := {}
var _world_was_hidden := false

var _place_plate: PanelContainer
var _place_label: Label
var _biome_label: Label
var _badge: PanelContainer
var _points_label: Label
var _pay_card: PanelContainer
var _pay_level: Label
var _pay_points: Label
var _pay_bonus: Label
var _pay_strip: LoadoutStrip
var _talk: Control
var _portrait: KeeperPortrait
var _name_label: Label
var _role_label: Label
var _skip: Button
var _text: RichTextLabel
var _more: Label
var _mini: Control
var _mini_portrait: KeeperPortrait
var _mini_name: Label
var _hint: Label
var _fade: ColorRect


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	resized.connect(_layout)


# visit:
#   "outpost_id": String
#   "arriving": bool           false when a run starts here, so nothing is paid
#   "level": int               the level the car reached this round
#   "payout": int              upgrade points for that level, already added to the run
#   "bonus": int               nemesis bonus points, already added to the run
#   "levels": Dictionary       the upgrade levels the car arrived with (Upgrades.empty_levels() shape)
#   "events": Array[String]    EVENT_* constants
# Opening at a new stop of the run is one visit: it moves the keeper's
# conversations on by one and saves the profile. Opening again at the same
# stop (a saved run continued) goes straight to the shop.
func open(run: RunState, profile: Profile, visit: Dictionary) -> void:
	_run = run
	_profile = profile
	_visit = visit
	_outpost_id = str(visit.get("outpost_id", run.outpost_id))
	_arriving = visit.get("arriving", false)
	visible = true
	_hide_world(true)

	var said := Keepers.begin_visit(_outpost_id, profile, visit, Keepers.stay_key(profile, run))
	_lines = said["lines"]
	_payout_line = said["payout"]
	var who := Keepers.keeper(_outpost_id)
	_place_label.text = str(who["place"]).to_upper()
	var biome: String = WorldLook.biome_named(Route.BIOME_ORDER[Route.outpost_biome(_outpost_id)])["title"]
	_biome_label.text = "%s  ·  %s OUTPOST" % [biome.to_upper(), "RAILWAY" if Route.outpost_kind(_outpost_id) == Route.KIND_RAIL else "PATH"]
	_name_label.text = str(who["name"]).to_upper()
	_role_label.text = who["role"]
	_mini_name.text = "%s\n%s" % [str(who["name"]).to_upper(), who["role"]]
	_portrait.show_keeper(_outpost_id)
	_mini_portrait.show_keeper(_outpost_id)

	view.show_garage(_outpost_id, profile)
	view.car.set_chassis(run.chassis)
	_strip_levels = (visit.get("levels", {}) as Dictionary).duplicate() if _arriving else {}
	view.car.wear(_strip_levels)
	var paid := int(visit.get("payout", 0)) + int(visit.get("bonus", 0)) if _arriving else 0
	_show_points(float(run.points_available() - paid))
	shop.setup(run, profile)

	_guard = INPUT_GUARD_SECONDS
	_has_orbited = false
	_touches.clear()
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, FADE_SECONDS)
	_set_stage(Stage.ARRIVING)


func close() -> void:
	visible = false
	if _points_tween != null:
		_points_tween.kill()
	view.clear()
	_hide_world(false)
	stage = Stage.CLOSED


func _exit_tree() -> void:
	_hide_world(false)


# The one place the stage changes: shows what each stage owns and starts it.
func _set_stage(next: Stage) -> void:
	stage = next
	_stage_left = 0.0
	_talk.visible = next == Stage.TALKING or (next == Stage.PAYING and _payout_line != "")
	_skip.visible = next == Stage.TALKING
	_pay_card.visible = next == Stage.PAYING
	shop.visible = next == Stage.SHOPPING
	_mini.visible = next == Stage.SHOPPING
	_hint.visible = next == Stage.SHOPPING and not _has_orbited
	match next:
		Stage.ARRIVING:
			view.frame_car(FRAME_TALKING)
			_stage_left = (view.roll_in() if _arriving else 0.0) + SETTLE_SECONDS
		Stage.TALKING:
			view.park_car()
			view.frame_car(FRAME_TALKING)
			_line = -1
			_next_line()
		Stage.PAYING:
			view.park_car()
			view.frame_car(FRAME_SHOPPING)
			_say(_payout_line)
			_start_payout()
		Stage.SHOPPING:
			if _points_tween != null:
				_points_tween.kill()
			view.bare_car()
			view.frame_car(FRAME_SHOPPING)
			_show_points(float(_run.points_available()))
			shop.select(0, false)
		Stage.LEAVING:
			view.frame_car(Vector2.ZERO)
			_stage_left = view.roll_out()
			create_tween().tween_property(_fade, "color:a", 1.0, _stage_left).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if view.garage != null:
		view.garage.stage_changed((Stage.keys()[next] as String).to_lower())
	_layout()


# --- What a tap, a button or a key asks for --------------------------------

# Moves on: finishes the line being typed, or goes to the next, or ends the stage.
func advance() -> void:
	match stage:
		Stage.ARRIVING:
			_set_stage(Stage.TALKING)
		Stage.TALKING:
			if _text.visible_characters >= 0 and _text.visible_characters < _text.get_total_character_count():
				_reveal_all()
			else:
				_next_line()
		Stage.PAYING:
			finish_payout()


# Skips everything the keeper has to say this visit.
func skip_exchange() -> void:
	if stage == Stage.ARRIVING or stage == Stage.TALKING:
		_after_talk()
	elif stage == Stage.PAYING:
		finish_payout()


func finish_payout() -> void:
	if stage == Stage.PAYING:
		_set_stage(Stage.SHOPPING)


func drive_on() -> void:
	if stage == Stage.SHOPPING:
		_set_stage(Stage.LEAVING)


func _confirm() -> void:
	if stage == Stage.SHOPPING:
		shop.confirm()
	else:
		advance()


func _after_talk() -> void:
	_set_stage(Stage.PAYING if _arriving else Stage.SHOPPING)


# --- Talking ---------------------------------------------------------------

func _next_line() -> void:
	_line += 1
	if _line >= _lines.size():
		_after_talk()
		return
	_say(_lines[_line])


func _on_last_line() -> bool:
	return _line >= _lines.size() - 1


func _say(line: String) -> void:
	_text.text = line
	_text.visible_characters = 0
	_revealed = 0.0
	_more.visible = false


func _reveal_all() -> void:
	_text.visible_characters = -1
	_more.visible = stage == Stage.TALKING


func _type(delta: float) -> void:
	if _text.visible_characters < 0:
		return
	var before := int(_revealed)
	_revealed += TYPE_CHARS_PER_SECOND * delta
	if int(_revealed) >= _text.get_total_character_count():
		_reveal_all()
		return
	_text.visible_characters = int(_revealed)
	if int(_revealed) / 9 != before / 9:
		_portrait.nod()


# --- The payout ------------------------------------------------------------

func _start_payout() -> void:
	var level := int(_visit.get("level", 0))
	var points := int(_visit.get("payout", 0))
	var bonus := int(_visit.get("bonus", 0))
	_pay_level.text = "LEVEL %d" % level
	_pay_points.text = "+%d" % points
	_pay_bonus.text = "Nemesis bounty  +%d" % bonus
	_pay_bonus.visible = bonus > 0
	_pay_strip.set_levels(_strip_levels)

	# What has no mount on the car (smokes, mods, saws) leaves the strip on a beat of its own.
	var mounts := view.car.attachments()
	var unmounted: Array[String] = []
	for id: String in _strip_levels:
		if int(_strip_levels[id]) > 0 and not mounts.has(id):
			unmounted.append(id)
	var stripping := view.strip_weapons(_unfit, Callable())
	var beats := create_tween()
	beats.tween_interval(0.1)
	for id in unmounted:
		beats.tween_callback(_unfit.bind(id))
		beats.tween_interval(0.11)
	stripping = maxf(stripping, 0.1 + 0.11 * float(unmounted.size()))

	_last_point_tick = -1.0
	_animate_points(float(_run.points_available()), maxf(stripping, 0.6), true)
	_stage_left = maxf(stripping, 0.6) + PAY_HOLD_SECONDS


func _unfit(upgrade_id: String) -> void:
	_strip_levels[upgrade_id] = 0
	_pay_strip.set_levels(_strip_levels)
	if stage == Stage.PAYING:
		play_theme_sound(get_theme_sound(&"weapon_unfit_sound", &"OutpostScreen"))


func _animate_points(target: float, duration: float, ease_out: bool = false) -> void:
	if _points_tween != null:
		_points_tween.kill()
	_points_tween = create_tween()
	var tweener := _points_tween.tween_method(_tick_points, _points_shown, target, duration)
	if ease_out:
		tweener.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _show_points(points: float) -> void:
	_points_shown = points
	_points_displayed = int(round(points))
	_points_label.text = str(_points_displayed)


func _tick_points(points: float) -> void:
	var before := _points_displayed
	_show_points(points)
	var after := _points_displayed
	if after == before or _clock - _last_point_tick < POINT_TICK_GAP:
		return
	_last_point_tick = _clock
	var sound_name := &"point_spend_sound" if after < before else &"point_gain_sound"
	play_theme_sound(get_theme_sound(sound_name, &"OutpostScreen"))


# --- The shop --------------------------------------------------------------

func _on_bought(stat_id: String) -> void:
	view.car.set_chassis(_run.chassis)
	view.car.pop_part(stat_id)
	view.look_from(ChassisParts.PARTS[stat_id]["view"], false, true)
	# Let the purchase sound's attack land before the counter ticks trail in.
	_last_point_tick = _clock
	_animate_points(float(_run.points_available()), 0.35)


func _on_picked(stat_id: String) -> void:
	view.look_from(ChassisParts.PARTS[stat_id]["view"], false, true)


# --- Every frame -----------------------------------------------------------

func _process(delta: float) -> void:
	if stage == Stage.CLOSED:
		return
	_clock += delta
	_guard = maxf(0.0, _guard - delta)
	if stage == Stage.TALKING or stage == Stage.PAYING:
		_type(delta)
	_more.modulate.a = 0.55 + 0.45 * sin(_clock * 5.0)
	if _stage_left > 0.0:
		_stage_left -= delta
		if _stage_left <= 0.0:
			match stage:
				Stage.ARRIVING:
					_set_stage(Stage.TALKING)
				Stage.PAYING:
					_set_stage(Stage.SHOPPING)
				Stage.LEAVING:
					drive_on_pressed.emit()
	if stage != Stage.LEAVING:
		_poll_held_keys(delta)
		_poll_pad(delta)


func _poll_held_keys(delta: float) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var yaw := float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var tilt := float(Input.is_key_pressed(KEY_R)) - float(Input.is_key_pressed(KEY_F))
	var zoom := float(Input.is_key_pressed(KEY_X)) - float(Input.is_key_pressed(KEY_Z))
	_turn_camera(yaw * HELD_YAW_DEG_PER_SECOND * delta, tilt * HELD_TILT_DEG_PER_SECOND * delta, zoom * delta)


func _poll_pad(delta: float) -> void:
	var pad := RunUi.active_joypad()
	if pad < 0:
		return
	var look := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	if look.length() < STICK_DEAD_ZONE:
		look = Vector2.ZERO
	var zoom := Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT)
	_turn_camera(look.x * HELD_YAW_DEG_PER_SECOND * delta, -look.y * HELD_TILT_DEG_PER_SECOND * delta, zoom * delta)

	# The buttons come as events (_input); the left stick is read here.
	var stick_y := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
	if stage == Stage.SHOPPING:
		if _pressed_now("down", stick_y > 0.5):
			shop.move_selection(1)
		if _pressed_now("up", stick_y < -0.5):
			shop.move_selection(-1)


func _pressed_now(button: String, held: bool) -> bool:
	var was: bool = _pad_was.get(button, true)
	_pad_was[button] = held
	return held and not was


func _turn_camera(yaw_deg: float, tilt_deg: float, zoom: float) -> void:
	if yaw_deg == 0.0 and tilt_deg == 0.0 and zoom == 0.0:
		return
	view.orbit(yaw_deg, tilt_deg)
	view.zoom(1.0 + zoom * HELD_ZOOM_PER_SECOND)
	_orbited()


func _orbited() -> void:
	_has_orbited = true
	_hint.visible = false


# --- Events ----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if stage == Stage.CLOSED or stage == Stage.LEAVING or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var used := false
	if event is InputEventKey and event.pressed:
		used = _key_pressed(event as InputEventKey)
	elif event is InputEventJoypadButton and event.pressed:
		used = _pad_pressed((event as InputEventJoypadButton).button_index)
	if used:
		get_viewport().set_input_as_handled()


# Returns whether the key was the screen's, so the game underneath does not get it.
func _key_pressed(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not event.echo and _guard <= 0.0:
				_confirm()
		KEY_ESCAPE, KEY_BACKSPACE:
			# In the shop Esc is left for the game's own menus.
			if stage == Stage.SHOPPING:
				return false
			if not event.echo:
				_skip.play_theme_sound(_skip.get_theme_sound(&"pressed_sound", &"BackButton"))
				skip_exchange()
		KEY_W, KEY_UP:
			if stage == Stage.SHOPPING:
				shop.move_selection(-1)
		KEY_S, KEY_DOWN:
			if stage == Stage.SHOPPING:
				shop.move_selection(1)
		KEY_TAB:
			if stage == Stage.SHOPPING:
				shop.select_drive_on()
		KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, KEY_R, KEY_F, KEY_Z, KEY_X:
			pass # held keys, read in _poll_held_keys; kept from the game underneath
		_:
			return false
	return true


func _pad_pressed(button: JoyButton) -> bool:
	match button:
		JOY_BUTTON_A:
			if _guard <= 0.0:
				_confirm()
		JOY_BUTTON_B:
			# In the shop B is left for the game's own menus, as Esc is.
			if stage == Stage.SHOPPING:
				return false
			if _guard <= 0.0:
				_skip.play_theme_sound(_skip.get_theme_sound(&"pressed_sound", &"BackButton"))
				skip_exchange()
		JOY_BUTTON_Y:
			if stage == Stage.SHOPPING:
				shop.select_drive_on()
		JOY_BUTTON_DPAD_UP:
			if stage == Stage.SHOPPING:
				shop.move_selection(-1)
		JOY_BUTTON_DPAD_DOWN:
			if stage == Stage.SHOPPING:
				shop.move_selection(1)
		_:
			return false
	return true


func _gui_input(event: InputEvent) -> void:
	if stage == Stage.CLOSED or stage == Stage.LEAVING:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = {"at": touch.position, "moved": 0.0, "since": _clock}
		elif _touches.has(touch.index):
			var finger: Dictionary = _touches[touch.index]
			_touches.erase(touch.index)
			if _touches.is_empty() and float(finger["moved"]) < TAP_MAX_PIXELS and _clock - float(finger["since"]) < TAP_MAX_SECONDS and _guard <= 0.0:
				advance()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _touches.has(drag.index):
			return
		var finger: Dictionary = _touches[drag.index]
		if _touches.size() >= 2:
			var other := _other_finger(drag.index)
			var before := (finger["at"] as Vector2).distance_to(other)
			var after := drag.position.distance_to(other)
			if before > 1.0 and after > 1.0:
				view.zoom(before / after)
		else:
			view.orbit(-drag.relative.x * DRAG_YAW_DEG_PER_PIXEL, drag.relative.y * DRAG_TILT_DEG_PER_PIXEL)
		finger["at"] = drag.position
		finger["moved"] = float(finger["moved"]) + drag.relative.length()
		if float(finger["moved"]) >= TAP_MAX_PIXELS:
			_orbited()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			view.zoom(0.92)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.zoom(1.08)
	elif event is InputEventMagnifyGesture:
		view.zoom(1.0 / maxf(event.factor, 0.01))


func _other_finger(index: int) -> Vector2:
	for other: int in _touches:
		if other != index:
			return _touches[other]["at"]
	return Vector2.ZERO


# The game world is not drawn while the screen covers it.
func _hide_world(hidden: bool) -> void:
	if not is_inside_tree() or hidden == _world_was_hidden:
		return
	_world_was_hidden = hidden
	get_tree().root.disable_3d = hidden


# --- Building and laying out ------------------------------------------------

func _build_ui() -> void:
	view = GarageView.new()
	view.name = "GarageView"
	add_child(view)

	_place_plate = PanelContainer.new()
	_place_plate.add_theme_stylebox_override("panel", OutpostUi.panel_style(10, 10))
	_place_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var place := VBoxContainer.new()
	place.add_theme_constant_override("separation", -2)
	_place_label = OutpostUi.label("", 20)
	_biome_label = OutpostUi.label("", 10, OutpostUi.MUTED)
	place.add_child(_place_label)
	place.add_child(_biome_label)
	_place_plate.add_child(place)
	add_child(_place_plate)

	_badge = PanelContainer.new()
	_badge.add_theme_stylebox_override("panel", OutpostUi.panel_style(10, 8))
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 8)
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.add_child(OutpostUi.gem_mark(24.0))
	_points_label = OutpostUi.label("0", 26, Palette.SCRAP)
	badge_row.add_child(_points_label)
	var badge_caption := OutpostUi.label("UPGRADE\nPOINTS", 9, OutpostUi.MUTED)
	badge_caption.add_theme_constant_override("line_spacing", -2)
	badge_row.add_child(badge_caption)
	_badge.add_child(badge_row)
	add_child(_badge)

	_build_pay_card()
	_build_talk()

	shop = ChassisShop.new()
	shop.name = "Shop"
	shop.picked.connect(_on_picked)
	shop.bought.connect(_on_bought)
	shop.drive_on_pressed.connect(drive_on)
	add_child(shop)

	_mini = Control.new()
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_portrait = KeeperPortrait.new()
	_mini_portrait.size = MINI_PORTRAIT
	_mini.add_child(_mini_portrait)
	_mini_name = OutpostUi.label("", 11)
	_mini_name.position = Vector2(MINI_PORTRAIT.x + 8.0, MINI_PORTRAIT.y - 34.0)
	_mini_name.add_theme_color_override("font_shadow_color", Color(Palette.INK, 0.8))
	_outline(_mini_name)
	_mini_name.add_theme_constant_override("shadow_offset_y", 1)
	_mini.add_child(_mini_name)
	add_child(_mini)

	_hint = OutpostUi.label("Drag to look around  ·  pinch to zoom", 11)
	_hint.add_theme_color_override("font_shadow_color", Color(Palette.INK, 0.8))
	_outline(_hint)
	_hint.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_hint)

	_fade = ColorRect.new()
	_fade.color = Color(Palette.INK, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func _build_pay_card() -> void:
	_pay_card = PanelContainer.new()
	_pay_card.add_theme_stylebox_override("panel", OutpostUi.panel_style(12, 12))
	_pay_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_pay_card.add_child(column)
	column.add_child(OutpostUi.label("PAID FOR THE ROUND", 10, OutpostUi.MUTED))
	var sum := HBoxContainer.new()
	_pay_level = OutpostUi.label("", 24)
	_pay_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum.add_child(_pay_level)
	_pay_points = OutpostUi.label("", 28, Palette.SCRAP)
	sum.add_child(_pay_points)
	sum.add_child(OutpostUi.gem_mark(22.0))
	column.add_child(sum)
	_pay_bonus = OutpostUi.label("", 13, Palette.SCRAP)
	_pay_bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_pay_bonus)
	column.add_child(OutpostUi.label("FITTED THIS ROUND, TAKEN AS PAYMENT", 10, OutpostUi.MUTED))
	# The strip draws itself smaller to fit the width it is given, but still
	# asks for its full width, so it is held outside the card's containers.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0.0, 36.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pay_strip = LoadoutStrip.new()
	holder.add_child(_pay_strip)
	holder.resized.connect(func() -> void:
		var fit := minf(1.0, holder.size.x / _pay_strip.custom_minimum_size.x)
		_pay_strip.position = Vector2.ZERO
		_pay_strip.size = _pay_strip.custom_minimum_size
		_pay_strip.scale = Vector2(fit, fit)
		holder.custom_minimum_size.y = LoadoutStrip.HEIGHT * fit)
	column.add_child(holder)
	add_child(_pay_card)


func _build_talk() -> void:
	_talk = Control.new()
	_talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_talk)

	_portrait = KeeperPortrait.new()
	_talk.add_child(_portrait)

	_name_label = OutpostUi.label("", 17)
	_name_label.add_theme_color_override("font_shadow_color", Color(Palette.INK, 0.85))
	_outline(_name_label)
	_name_label.add_theme_constant_override("shadow_offset_y", 2)
	_talk.add_child(_name_label)
	_role_label = OutpostUi.label("", 11, Palette.SCRAP)
	_role_label.add_theme_color_override("font_shadow_color", Color(Palette.INK, 0.85))
	_outline(_role_label)
	_role_label.add_theme_constant_override("shadow_offset_y", 1)
	_talk.add_child(_role_label)

	var panel := Panel.new()
	panel.name = "Speech"
	panel.add_theme_stylebox_override("panel", OutpostUi.panel_style(12, 0))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_talk.add_child(panel)
	_text = OutpostUi.rich(18)
	_text.bbcode_enabled = false
	_text.add_theme_constant_override("line_separation", 3)
	_talk.add_child(_text)
	_more = OutpostUi.label("TAP", 10, Palette.SCRAP)
	_talk.add_child(_more)

	_skip = Button.new()
	_skip.theme_type_variation = &"BackButton"
	_skip.text = "SKIP"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", 11)
	_skip.add_theme_color_override("font_color", Palette.PAPER)
	var pill := OutpostUi.panel_style(8, 8)
	pill.content_margin_left = 14.0
	pill.content_margin_right = 14.0
	for state: String in ["normal", "hover", "pressed"]:
		_skip.add_theme_stylebox_override(state, pill)
	_skip.pressed.connect(skip_exchange)
	_talk.add_child(_skip)


func _layout() -> void:
	if size.x <= 0.0:
		return
	var side := SIDE_MARGIN
	if is_inside_tree():
		var safe := DisplayServer.get_display_safe_area()
		var window := Vector2(DisplayServer.window_get_size())
		if window.x > 0.0 and safe.size.x > 0:
			var notch := maxf(float(safe.position.x), window.x - float(safe.position.x + safe.size.x)) * size.x / window.x
			side = maxf(side, notch + 10.0)

	_place_plate.reset_size()
	_place_plate.position = Vector2(side, EDGE_MARGIN)
	_badge.size = BADGE_SIZE
	_badge.position = Vector2(size.x - side - BADGE_SIZE.x, EDGE_MARGIN)

	var column_width := minf(ChassisShop.WIDTH, size.x * 0.44)
	var column_top := EDGE_MARGIN + BADGE_SIZE.y + 8.0
	shop.position = Vector2(size.x - side - column_width, column_top)
	shop.size = Vector2(column_width, size.y - column_top - EDGE_MARGIN)
	_pay_card.size = Vector2(column_width, 0.0)
	_pay_card.reset_size()
	_pay_card.size.x = column_width
	_pay_card.position = Vector2(size.x - side - column_width, column_top)
	_badge.position.x = size.x - side - BADGE_SIZE.x

	# The talk box: portrait on the left, name above the speech panel.
	var talk_width := minf(TALK_MAX_WIDTH, size.x - side * 2.0)
	if stage == Stage.PAYING:
		talk_width = minf(talk_width, maxf(300.0, size.x - side * 2.0 - column_width - 12.0))
	_talk.position = Vector2(side, size.y - EDGE_MARGIN - TALK_HEIGHT)
	_talk.size = Vector2(talk_width, TALK_HEIGHT)
	var portrait_size := Vector2(TALK_HEIGHT * KeeperPortrait.ASPECT, TALK_HEIGHT)
	_portrait.position = Vector2.ZERO
	_portrait.size = portrait_size
	var left := portrait_size.x + 10.0
	var panel: Panel = _talk.get_node("Speech")
	panel.position = Vector2(left, 30.0)
	panel.size = Vector2(talk_width - left, TALK_HEIGHT - 30.0)
	_name_label.position = Vector2(left + 4.0, 1.0)
	_role_label.position = Vector2(left + 4.0 + _name_label.get_minimum_size().x + 10.0, 8.0)
	_text.position = panel.position + Vector2(16.0, 12.0)
	_text.size = panel.size - Vector2(32.0, 30.0)
	_more.position = panel.position + panel.size - Vector2(40.0, 22.0)
	_skip.reset_size()
	_skip.position = Vector2(talk_width - _skip.size.x, 0.0)

	_mini.position = Vector2(side, size.y - EDGE_MARGIN - MINI_PORTRAIT.y)
	_hint.reset_size()
	_hint.position = Vector2((size.x - column_width - side - _hint.size.x) * 0.5, size.y - EDGE_MARGIN - _hint.size.y)


# For words that lie on the garage itself, which may be as bright as they are.
func _outline(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", Color(Palette.INK, 0.9))
	label.add_theme_constant_override("outline_size", 5)
