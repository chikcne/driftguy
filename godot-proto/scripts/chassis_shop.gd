class_name ChassisShop
extends PanelContainer

# The chassis shop of the outpost screen: one row per stat with its tier, what
# the next tier gives and what it costs, and Drive On underneath. Touching a
# row picks it (the garage camera swings to its part); its price button buys.
# With a pad or keys, move_selection() walks the rows and Drive On, and
# confirm() buys or leaves.

signal picked(stat_id: String)
signal bought(stat_id: String)
signal refused(stat_id: String)
signal drive_on_pressed

const WIDTH := 362.0
const ROW_HEIGHT := 47.0
const PIP := 4.0
const PIP_STEP := 12.0
const LASTS := "lasts the run"

var _run: RunState
var _profile: Profile
var _rows: Array[Row] = []
var _drive_on: Button
var _selected := 0
var _clock := 0.0
var _note: Label


func _init() -> void:
	add_theme_stylebox_override("panel", OutpostUi.panel_style(12, 10))
	mouse_filter = Control.MOUSE_FILTER_STOP

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)

	var heading := HBoxContainer.new()
	heading.add_child(OutpostUi.label("CHASSIS", 15))
	_note = OutpostUi.label(LASTS, 10, OutpostUi.MUTED)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.size_flags_vertical = Control.SIZE_SHRINK_END
	heading.add_child(_note)
	column.add_child(heading)

	for stat: Dictionary in Chassis.STATS:
		var row := Row.new()
		row.build(stat["id"], stat["title"])
		var index := _rows.size()
		row.pressed.connect(func() -> void: select(index))
		row.buy.pressed.connect(func() -> void:
			select(index, false)
			_attempt_buy(false))
		column.add_child(row)
		_rows.append(row)

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(gap)

	_drive_on = Button.new()
	_drive_on.theme_type_variation = &"CtaButton"
	_drive_on.text = "DRIVE ON"
	_drive_on.focus_mode = Control.FOCUS_NONE
	_drive_on.custom_minimum_size = Vector2(0.0, 46.0)
	_drive_on.add_theme_font_size_override("font_size", 17)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_drive_on.add_theme_color_override(state, Palette.INK)
	_drive_on.pressed.connect(func() -> void: drive_on_pressed.emit())
	column.add_child(_drive_on)


func setup(run: RunState, profile: Profile) -> void:
	_run = run
	_profile = profile
	_selected = 0
	# A run that starts past the Desert is given points to start with.
	var granted := run.points_granted > 0 and run.rounds_completed == 0
	_note.text = "%d points to start this far in  ·  %s" % [run.points_granted, LASTS] if granted else LASTS
	refresh()


func selected_stat() -> String:
	return _rows[_selected].stat_id if _selected < _rows.size() else ""


func on_drive_on() -> bool:
	return _selected == _rows.size()


# Picks a row (or Drive On, the index after the last row).
func select(index: int, announce: bool = true) -> void:
	_selected = clampi(index, 0, _rows.size())
	refresh()
	if announce and _selected < _rows.size():
		picked.emit(_rows[_selected].stat_id)


func select_drive_on() -> void:
	if not on_drive_on():
		select(_rows.size(), false)
		_drive_on.play_theme_sound(_drive_on.get_theme_sound(&"focus_sound"))


func move_selection(direction: int) -> void:
	var next := posmod(_selected + direction, _rows.size() + 1)
	select(next)
	var chosen: Button = _drive_on if on_drive_on() else _rows[_selected]
	chosen.play_theme_sound(chosen.get_theme_sound(&"focus_sound"))


# Buys the next tier of the picked stat, or drives on.
func confirm() -> void:
	if on_drive_on():
		_drive_on.play_theme_sound(_drive_on.get_theme_sound(&"pressed_sound", &"CtaButton"))
		drive_on_pressed.emit()
		return
	_attempt_buy(true)


func _attempt_buy(play_sound: bool) -> void:
	var row := _rows[_selected]
	# Read before refresh() updates the button's variation for the next tier.
	var spend_sound := row.buy.get_theme_sound(&"pressed_sound") if play_sound else null
	if _run.buy_chassis(row.stat_id):
		if spend_sound != null:
			row.buy.play_theme_sound(spend_sound)
		refresh()
		row.celebrate()
		bought.emit(row.stat_id)
	else:
		row.refuse(play_sound)
		refused.emit(row.stat_id)


func refresh() -> void:
	if _run == null:
		return
	for i in _rows.size():
		var row := _rows[i]
		var id := row.stat_id
		var tier := _run.chassis_tier(id)
		var cost := _run.chassis_cost(id)
		row.show_tier(tier, cost, cost >= 0 and cost <= _run.points_available(), _effect_text(id, tier), i == _selected)
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.PAPER if on_drive_on() else Palette.SCRAP
	style.set_corner_radius_all(9)
	style.set_border_width_all(3 if on_drive_on() else 0)
	style.border_color = Palette.CAR_STRIPE
	for state: String in ["normal", "hover", "pressed"]:
		_drive_on.add_theme_stylebox_override(state, style)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	var beat := 1.0 + 0.02 * sin(_clock * 4.0)
	_drive_on.pivot_offset = _drive_on.size * 0.5
	_drive_on.scale = Vector2(beat, beat) if on_drive_on() else Vector2.ONE


# The part's name, what the stat stands at and what the next tier makes it.
func _effect_text(stat_id: String, tier: int) -> String:
	var now := _percent(stat_id, tier)
	var part := ChassisParts.part_name(stat_id)
	if tier >= Chassis.MAX_TIER:
		return "%s  [color=%s]+%d%%[/color]" % [part, UpgradeCard.STAT_HEX, now]
	var next := _percent(stat_id, tier + 1)
	if now == 0:
		return "%s  [color=%s]+%d%%[/color]" % [part, UpgradeCard.STAT_HEX, next]
	return "%s  [color=%s]+%d%% >[/color] [color=%s]+%d%%[/color]" % [part, UpgradeCard.PREV_HEX, now, UpgradeCard.STAT_HEX, next]


func _percent(stat_id: String, tier: int) -> int:
	var knowledge := _profile.knowledge_tier(stat_id) if _profile != null else 0
	return int(round((Chassis.multiplier(stat_id, tier, knowledge) - 1.0) * 100.0))


# One stat: emblem, title, tier pips, effect, and the button that buys.
class Row:
	extends Button

	var stat_id := ""
	var buy: Button
	var _title: Label
	var _effect: RichTextLabel
	var _tier := 0
	var _flash := 0.0
	var _shake := 0.0

	func build(id: String, title: String) -> void:
		stat_id = id
		theme_type_variation = &"GarageRow"
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
		clip_contents = true

		var across := HBoxContainer.new()
		across.set_anchors_preset(Control.PRESET_FULL_RECT)
		across.offset_left = 46.0
		across.offset_right = -6.0
		across.add_theme_constant_override("separation", 6)
		across.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(across)

		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -1)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		across.add_child(words)
		_title = OutpostUi.label(title.to_upper(), 13)
		words.add_child(_title)
		_effect = OutpostUi.rich(11)
		_effect.fit_content = true
		_effect.autowrap_mode = TextServer.AUTOWRAP_OFF
		_effect.add_theme_color_override("default_color", OutpostUi.MUTED)
		words.add_child(_effect)

		buy = Button.new()
		buy.theme_type_variation = &"GarageSpendButton"
		buy.focus_mode = Control.FOCUS_NONE
		buy.custom_minimum_size = Vector2(62.0, 32.0)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.icon = OutpostUi.gem()
		buy.expand_icon = true
		buy.add_theme_constant_override("icon_max_width", 13)
		buy.add_theme_constant_override("h_separation", 3)
		buy.add_theme_font_size_override("font_size", 15)
		across.add_child(buy)

	func show_tier(tier: int, cost: int, affordable: bool, effect: String, selected: bool) -> void:
		_tier = tier
		_effect.text = effect
		var maxed := cost < 0
		buy.text = "MAX" if maxed else str(cost)
		buy.icon = null if maxed else OutpostUi.gem()
		buy.disabled = maxed
		if maxed or not affordable:
			buy.theme_type_variation = &"GarageLockedButton"
		elif tier >= Chassis.MAX_TIER - 1:
			buy.theme_type_variation = &"GarageMaxButton"
		else:
			buy.theme_type_variation = &"GarageSpendButton"
		var chip := StyleBoxFlat.new()
		chip.set_corner_radius_all(7)
		chip.set_content_margin_all(4)
		chip.bg_color = Color(0.0, 0.0, 0.0, 0.0) if maxed else (Palette.SCRAP if affordable else Color(0.34, 0.27, 0.25))
		var ink := Palette.SCRAP if maxed else (Palette.INK if affordable else Color(Palette.PAPER, 0.5))
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			buy.add_theme_stylebox_override(state, chip)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			buy.add_theme_color_override(state, ink)
		buy.modulate = Color.WHITE if affordable or maxed else Color(1.0, 1.0, 1.0, 0.8)

		var back := StyleBoxFlat.new()
		back.bg_color = OutpostUi.PANEL_LIFTED if selected else Color(0.0, 0.0, 0.0, 0.22)
		back.set_corner_radius_all(8)
		back.set_border_width_all(2 if selected else 0)
		back.border_color = Palette.SCRAP
		for state: String in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(state, back)
		queue_redraw()

	func celebrate() -> void:
		_flash = 1.0

	func refuse(play_sound: bool = true) -> void:
		_shake = 1.0
		if play_sound:
			buy.play_theme_sound(buy.get_theme_sound(&"pressed_disabled_sound"))

	func _process(delta: float) -> void:
		if _flash <= 0.0 and _shake <= 0.0:
			return
		_flash = maxf(0.0, _flash - delta * 2.2)
		_shake = maxf(0.0, _shake - delta * 3.5)
		buy.self_modulate = Color.WHITE.lerp(Color(1.0, 0.4, 0.34), _shake)
		queue_redraw()

	func _draw() -> void:
		var emblem_at := Vector2(24.0, size.y * 0.5)
		draw_circle(emblem_at, 17.0, Color(0.0, 0.0, 0.0, 0.3))
		_emblem(emblem_at, Palette.PAPER if _tier > 0 else OutpostUi.MUTED)
		# Tier pips sit to the right of the title.
		var first := Vector2(_title.get_minimum_size().x + 46.0 + 12.0, size.y * 0.5 - 9.0)
		for pip in Chassis.MAX_TIER:
			var at := first + Vector2(PIP_STEP * float(pip), 0.0)
			if pip < _tier:
				var fresh := pip == _tier - 1 and _flash > 0.0
				if fresh:
					draw_circle(at, PIP + 5.0 * _flash, Color(Color.WHITE, 0.5 * _flash))
				draw_circle(at, PIP, Color.WHITE if fresh else Palette.SCRAP)
			else:
				draw_arc(at, PIP - 0.8, 0.0, TAU, 12, UpgradeCard.EMPTY, 1.6, true)
		if _flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.95, 0.7, 0.22 * _flash))

	# A mark for each stat, drawn in a 26 px box around `c`.
	func _emblem(c: Vector2, ink: Color) -> void:
		match stat_id:
			Chassis.TOP_SPEED: # a wing on its posts
				draw_line(c + Vector2(-11.0, -5.0), c + Vector2(11.0, -8.0), ink, 3.5)
				draw_line(c + Vector2(-6.0, -4.0), c + Vector2(-6.0, 6.0), ink, 2.0)
				draw_line(c + Vector2(6.0, -5.0), c + Vector2(6.0, 6.0), ink, 2.0)
				draw_line(c + Vector2(-10.0, 7.0), c + Vector2(10.0, 7.0), ink, 2.0)
			Chassis.ACCELERATION: # three raked pipes
				for pipe in 3:
					var foot := c + Vector2(-8.0 + 7.0 * float(pipe), 8.0)
					draw_line(foot, foot + Vector2(5.0, -15.0), ink, 3.2)
				draw_line(c + Vector2(-11.0, 9.0), c + Vector2(8.0, 9.0), ink, 2.0)
			Chassis.HANDLING: # a coil spring
				var coil := PackedVector2Array()
				for turn in 7:
					coil.append(c + Vector2(-6.0 if turn % 2 == 0 else 6.0, -9.0 + 3.0 * float(turn)))
				draw_polyline(coil, ink, 2.4, true)
				draw_line(c + Vector2(-8.0, -10.0), c + Vector2(8.0, -10.0), ink, 2.4)
				draw_line(c + Vector2(-8.0, 10.0), c + Vector2(8.0, 10.0), ink, 2.4)
			Chassis.MAX_HEALTH: # a riveted plate
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-9.0, -9.0), c + Vector2(9.0, -9.0), c + Vector2(9.0, 2.0), c + Vector2(0.0, 11.0), c + Vector2(-9.0, 2.0),
				]), ink)
				for rivet: Vector2 in [Vector2(-5.0, -5.0), Vector2(5.0, -5.0), Vector2(0.0, 4.0)]:
					draw_circle(c + rivet, 1.6, OutpostUi.PANEL)
			Chassis.TYRE_HEAT: # a tyre
				draw_arc(c, 9.0, 0.0, TAU, 20, ink, 4.5, true)
				draw_circle(c, 2.6, ink)
			Chassis.NITRO_TANKS: # a bottle
				draw_rect(Rect2(c + Vector2(-5.0, -5.0), Vector2(10.0, 16.0)), ink)
				draw_rect(Rect2(c + Vector2(-2.0, -10.0), Vector2(4.0, 5.0)), ink)
				draw_line(c + Vector2(-5.0, -10.5), c + Vector2(5.0, -10.5), ink, 2.0)
			Chassis.NITRO_BURN: # a nozzle and its flame
				draw_colored_polygon(PackedVector2Array([c + Vector2(-11.0, -4.0), c + Vector2(-3.0, -7.0), c + Vector2(-3.0, 7.0), c + Vector2(-11.0, 4.0)]), ink)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-1.0, -5.0), c + Vector2(12.0, 0.0), c + Vector2(-1.0, 5.0)]), ink)
			Chassis.SCRAP_PULL: # a horseshoe magnet
				draw_arc(c + Vector2(0.0, -1.0), 7.0, PI, TAU, 14, ink, 4.5)
				draw_line(c + Vector2(-7.0, -1.0), c + Vector2(-7.0, 9.0), ink, 4.5)
				draw_line(c + Vector2(7.0, -1.0), c + Vector2(7.0, 9.0), ink, 4.5)
				draw_line(c + Vector2(-9.5, 7.0), c + Vector2(-4.5, 7.0), OutpostUi.PANEL, 1.6)
				draw_line(c + Vector2(4.5, 7.0), c + Vector2(9.5, 7.0), OutpostUi.PANEL, 1.6)
