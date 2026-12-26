class_name RunUi
extends RefCounted

# Shared pieces of the run screens (title menu, outpost picker, Knowledge,
# the stand-in outpost screen, the payout panel): buttons that keyboard and
# gamepad can reach, text styles, and the names shown for biomes and outposts.

const FOCUS_COLOR := Color("#e0f7ff")
const DIM_TEXT := Color(0.98, 0.94, 0.87, 0.74)
const PANEL_COLOR := Color(0.21, 0.145, 0.125, 0.94)
const SIDE_MARGIN := 68 # clears the notch on a landscape phone, as the HUD's screens do

static var _active_joypad := -1


static func note_joypad_event(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			_active_joypad = jb.device
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) > 0.35:
			_active_joypad = jm.device


static func active_joypad() -> int:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_active_joypad = -1
		return -1
	if _active_joypad >= 0 and pads.has(_active_joypad):
		return _active_joypad
	_active_joypad = pads[0]
	return _active_joypad


# Lets keyboard and gamepad land on a button, and shows where they are.
static func focusable(btn: Button) -> Button:
	btn.focus_mode = Control.FOCUS_ALL
	# A focused button keeps its own text colour; the ring is what shows.
	btn.add_theme_color_override("font_focus_color", btn.get_theme_color("font_color"))
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	ring.border_color = FOCUS_COLOR
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(10)
	ring.set_expand_margin_all(4.0)
	btn.add_theme_stylebox_override("focus", ring)
	return btn


# The big sand-coloured button for a screen's main action.
static func cta(label: String) -> Button:
	return focusable(GameHud._make_cta_button(label))


# A smaller button in the given colours.
static func pill(label: String, bg: Color, fg: Color, font_size: int = 13) -> Button:
	var btn := focusable(GameHud._make_pill_button(label, bg, fg))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.custom_minimum_size = Vector2(96.0, 44.0)
	var off: StyleBoxFlat = (btn.get_theme_stylebox("normal") as StyleBoxFlat).duplicate()
	off.bg_color = Color(bg.darkened(0.55), 0.6)
	btn.add_theme_stylebox_override("disabled", off)
	btn.add_theme_color_override("font_disabled_color", Color(fg, 0.45))
	return btn


static func back_button() -> Button:
	var btn := pill("BACK", Color("#4e2d20"), Palette.PAPER)
	btn.theme_type_variation = &"BackButton"
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return btn


static func heading(text: String, font_size: int = 30) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Palette.PAPER)
	label.add_theme_color_override("font_shadow_color", Palette.CAR_STRIPE)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label


static func note(text: String, font_size: int = 12, color: Color = DIM_TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# A dark card with a coloured edge down its left side.
static func panel(accent: Color) -> PanelContainer:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_width_left = 4
	style.border_color = accent
	style.set_corner_radius_all(7)
	style.content_margin_left = 12
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", style)
	return box


# Turns `root` into a full-screen dark backdrop with the screens' usual
# margins, hidden until opened, and returns the column its content goes in.
static func fill_screen(root: ColorRect, opacity: float = 1.0) -> VBoxContainer:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.color = Color(0.145, 0.098, 0.088, opacity)
	root.visible = false
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", SIDE_MARGIN)
	margin.add_theme_constant_override("margin_right", SIDE_MARGIN)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	root.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	margin.add_child(body)
	return body


# A heading on the left and room for buttons on the right.
static func title_bar(text: String) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	var label := heading(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(label)
	return bar


# Makes a button ask twice: the first press swaps its label for `question`,
# the second calls `confirmed`. Hiding it or moving focus off it forgets the
# first press.
static func ask_twice(btn: Button, question: String, confirmed: Callable) -> void:
	var label := btn.text
	var forget := func() -> void:
		btn.text = label
		btn.set_meta(&"asked", false)
	btn.pressed.connect(func() -> void:
		if btn.get_meta(&"asked", false):
			forget.call()
			confirmed.call()
		else:
			btn.set_meta(&"asked", true)
			btn.text = question
	)
	btn.visibility_changed.connect(forget)
	btn.focus_exited.connect(forget)


# Joins buttons that are not laid out in a line into one loop for keyboard and
# gamepad: any direction forward goes to the next, any direction back to the
# one before.
static func chain_focus(buttons: Array[Button]) -> void:
	for i in buttons.size():
		var here := buttons[i]
		var next := buttons[(i + 1) % buttons.size()].get_path()
		var before := buttons[(i - 1 + buttons.size()) % buttons.size()].get_path()
		here.focus_neighbor_bottom = next
		here.focus_neighbor_right = next
		here.focus_next = next
		here.focus_neighbor_top = before
		here.focus_neighbor_left = before
		here.focus_previous = before


static func biome_title(index: int) -> String:
	return Route.BIOME_ORDER[clampi(index, 0, Route.BIOME_ORDER.size() - 1)].capitalize()


static func kind_title(outpost_id: String) -> String:
	return "Railway" if Route.outpost_kind(outpost_id) == Route.KIND_RAIL else "Path"


# "Plains · Railway outpost".
static func outpost_title(outpost_id: String) -> String:
	return "%s · %s outpost" % [biome_title(Route.outpost_biome(outpost_id)), kind_title(outpost_id)]


# Godot's stock menu actions cover the d-pad and the stick but leave out the
# face buttons. A accepts and B goes back.
static func map_gamepad_buttons() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var event := InputEventJoypadButton.new()
		event.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], event):
			InputMap.action_add_event(pair[0], event)


# Whether an input is one that keyboard and gamepad move around menus with.
static func is_menu_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and (
			event.is_action("ui_accept") or event.is_action("ui_left") or event.is_action("ui_right")
			or event.is_action("ui_up") or event.is_action("ui_down") or event.is_action("ui_focus_next")
		)
	if event is InputEventJoypadButton:
		return event.pressed and (
			event.is_action("ui_accept") or event.is_action("ui_left") or event.is_action("ui_right")
			or event.is_action("ui_up") or event.is_action("ui_down")
		)
	if event is InputEventJoypadMotion:
		return absf(event.axis_value) > 0.5 and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y)
	return false
