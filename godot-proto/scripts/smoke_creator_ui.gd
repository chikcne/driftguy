class_name SmokeCreatorUi
extends CanvasLayer

signal compound_toggled(compound_id: String)
signal unlock_clashes_changed(unlocked: bool)
signal mix_selected(mask: int)
signal mix_field_changed(field: String, value: Variant)
signal mix_blend_color_requested
signal mix_auto_describe_requested
signal archetype_requested(archetype_id: String)
signal preview_levels_changed(levels: Dictionary)
signal emit_mode_changed(mode: int)
signal camera_preset_changed(preset: int)
signal time_scale_changed(scale_val: float)
signal pause_toggled(paused: bool)
signal tether_toggled(enabled: bool)
signal spawn_raiders_requested
signal clear_raiders_requested
signal heat_blast_requested
signal coil_arc_requested
signal oil_slick_requested
signal clear_smoke_requested
signal ab_store_requested
signal ab_toggle_requested(preview_a: bool)
signal save_requested
signal push_to_dev_requested
signal test_drive_requested
signal copy_snippet_requested(all_modified: bool)
signal reset_mix_requested
signal reset_all_requested
signal exit_requested
signal viewport_input(event: InputEvent)

const PANEL := Color("#2a1e1cf7")
const TILE := Color("#483330")
const EDGE := Color("#715046")
const MUTED := Color("#d9ba9c")
const TIMES: Array[float] = [0.25, 0.5, 1.0, 2.0]
const FILTERS: Array[String] = ["ALL", "1", "2", "3", "MOD", "CUST"]
const FX := {
	"Cinders": SmokeMixtures.FX_CINDERS, "Sparks": SmokeMixtures.FX_SPARKS,
	"Soot": SmokeMixtures.FX_SOOT, "Frost Mist": SmokeMixtures.FX_FROST_MIST,
	"Vortex Swirl": SmokeMixtures.FX_VORTEX_SWIRL, "Oil Droplets": SmokeMixtures.FX_OIL_DROPLETS,
}

var _root: Control
var _ui_theme: Theme
var _viewport_catcher: Control
var _telemetry_layer: _RaiderOverlay
var _chrome: Control
var _show_button: Button
var _toast: Label
var _toast_time := 0.0
var _telemetry: Label
var _emit_buttons: Array[Button]
var _camera_buttons: Array[Button]
var _time_buttons: Array[Button]
var _pause: Button
var _tether: Button
var _left_dock: PanelContainer
var _right_dock: PanelContainer
var _bottom_bar: PanelContainer
var _top_bar: PanelContainer
var _mobile_bar: PanelContainer
var _mob_mix_btn: Button
var _mob_edit_btn: Button
var _mob_stage_btn: Button
var _mob_emit_btn: Button
var _mob_cam_btn: Button
var _compact_mode := false
var _drawer_state := 0 # 0=closed, 1=left(mix), 2=right(edit)
var _stage_bar_open := false
var _cur_emit_mode := 0
var _cur_cam_preset := 0

var _syncing := false
var _swatch: _CreatorSwatch
var _title: Label
var _tier: Label
var _modified: Label
var _summary: Label
var _compounds: Dictionary = {}
var _unlock: CheckBox
var _levels: Dictionary = {}
var _snapshot: Button
var _compare: Button
var _search: LineEdit
var _filter := 0
var _catalog: VBoxContainer
var _catalog_rows: Dictionary = {}
var _mixes: Array[SmokeMixtures.MixDef] = []
var _mask := 0
var _notices: Array[Label] = []
var _edit_pages: Array[Control] = []
var _fields: Dictionary = {}
var _color_modes: Array[Button]
var _ambient: Dictionary = {}
var _rise: Label
var _stats: Label
var _save_status: Label
var _copy_one: Button
var _reset_one: Button


class _CreatorSwatch:
	extends Control
	var cloud := Palette.PAPER
	var glow := 0.0
	var ingredients: Array[Color] = []

	func _draw() -> void:
		var center := size * 0.5 - Vector2(0, 4)
		draw_circle(center, 26, Color(cloud, glow * 0.28))
		draw_circle(center, 22, Color(cloud, glow * 0.4))
		var puffs: Array[Vector2] = [Vector2(-10, 4), Vector2(10, 4), Vector2(0, 6),
			Vector2(-5, -5), Vector2(6, -4)]
		for offset in puffs:
			draw_circle(center + offset + Vector2(0, 2), 12, cloud.darkened(0.5))
		for offset in puffs:
			draw_circle(center + offset, 11, cloud.darkened(0.14))
		draw_circle(center + Vector2(-4, -5), 10, cloud)
		draw_circle(center + Vector2(5, -3), 8, cloud)
		draw_circle(center + Vector2(-6, -8), 5, cloud.lightened(0.32))
		for i in ingredients.size():
			var pos := center + Vector2((i - (ingredients.size() - 1) * 0.5) * 12, 24)
			draw_circle(pos, 5, Palette.INK)
			draw_circle(pos, 3.5, ingredients[i])


class _RaiderOverlay:
	extends Control
	var raiders: Array[Dictionary] = []
	var pill := StyleBoxFlat.new()

	func _init() -> void:
		pill.bg_color = Color(Palette.INK, 0.93)
		pill.set_corner_radius_all(5)

	func _tag_color(tag: String) -> Color:
		match tag:
			"Ember", "Burning": return Palette.CAR_STRIPE_ALT
			"Chilled", "Seized", "Ice": return Palette.NITRO_CYAN
			"Toxic": return Palette.REPAIR
			"Charged", "Brimstone": return Palette.SCRAP
			"Slow", "Ferro": return Palette.RAIDER_BONE
			"Vapor": return Color("#dc94f7")
			"Resin", "Pitch", "Oil": return Palette.SAND_DARK
		return Palette.PAPER

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		for entry in raiders:
			var pos: Vector2 = entry["pos"]
			var hp := clampf(float(entry["hp_frac"]), 0.0, 1.0)
			var origin := pos.round() - Vector2(26, 10)
			draw_style_box(pill, Rect2(origin, Vector2(52, 19)))
			draw_rect(Rect2(origin + Vector2(3, 13), Vector2(46, 3)), Palette.RAIDER_RED)
			draw_rect(Rect2(origin + Vector2(3, 13), Vector2(46 * hp, 3)), Palette.REPAIR)
			draw_string(font, origin + Vector2(0, 11), "%.0f/s" % float(entry["dps"]),
				HORIZONTAL_ALIGNMENT_CENTER, 52, 10, Palette.PAPER)
			var tags: Array = entry["tags"]
			var y := origin.y - 15
			for start in range(0, tags.size(), 3):
				var line := tags.slice(start, start + 3)
				var width := 0.0
				for tag: String in line:
					width += font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 9
				var cursor := Vector2(origin.x + 26 - width * 0.5, y)
				for tag: String in line:
					var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 7
					draw_style_box(pill, Rect2(cursor, Vector2(w, 14)))
					draw_string(font, cursor + Vector2(3, 10), tag, HORIZONTAL_ALIGNMENT_LEFT,
						-1, 9, _tag_color(tag))
					cursor.x += w + 2
				y -= 15


func setup() -> void:
	layer = 20
	_syncing = true
	_root = Control.new()
	if _ui_theme != null:
		_root.theme = _ui_theme
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_catcher = Control.new()
	_root.add_child(_viewport_catcher)
	_viewport_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport_catcher.mouse_filter = Control.MOUSE_FILTER_PASS
	_viewport_catcher.gui_input.connect(_on_viewport_input)
	_telemetry_layer = _RaiderOverlay.new()
	_root.add_child(_telemetry_layer)
	_telemetry_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_telemetry_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome = Control.new()
	_root.add_child(_chrome)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_mobile_top()
	var left := _dock(false, ["MIXER", "CATALOG"])
	_build_mixer(left[0])
	_build_catalog(left[1])
	var right := _dock(true, ["LOOK", "PHYSICS", "EFFECTS", "SAVE"])
	for i in 3:
		var notice := _label(right[i], "Pick a compound to edit its smoke.", Palette.SCRAP)
		var page := _column(right[i], 5)
		_edit_pages.append(page)
		_notices.append(notice)
	_build_look(_edit_pages[0])
	_build_physics(_edit_pages[1])
	_build_effects(_edit_pages[2])
	_build_save(right[3])
	_build_bottom()
	_root.resized.connect(_fit_chrome)
	_fit_chrome()
	_show_button = _button(_root, "Show UI" if OS.has_feature("mobile") else "Show UI [Tab]", toggle_chrome_hidden)
	_show_button.custom_minimum_size = Vector2(96, 36) if OS.has_feature("mobile") else Vector2(0, 23)
	_show_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_show_button.position += Vector2(-14, 10)
	_show_button.hide()
	_toast = _label(_root, "", Palette.SCRAP, 12)
	_toast.add_theme_stylebox_override("normal", _style(PANEL, EDGE, 10, 6))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 44
	_toast.hide()
	_syncing = false
	set_creator_visible(false)


func apply_ui_theme(ui_theme: Theme) -> void:
	_ui_theme = ui_theme
	if _root != null:
		_root.theme = ui_theme


func _fit_chrome() -> void:
	if _root == null or _chrome == null:
		return
	var is_compact := OS.has_feature("mobile") or _root.size.x < 940.0
	var mode_changed := is_compact != _compact_mode
	_compact_mode = is_compact
	if _compact_mode:
		# Crisp 1:1 touch layout with single-drawer toggles so 60%+ stays open for 3D preview.
		_chrome.scale = Vector2.ONE
		_chrome.size = _root.size
	else:
		var factor := clampf(_root.size.x / 1060.0, 0.5, 1.0)
		_chrome.scale = Vector2.ONE * factor
		_chrome.size = _root.size / factor
	_apply_layout_mode(mode_changed)


func _apply_layout_mode(reset_drawers: bool = false) -> void:
	if _top_bar == null or _mobile_bar == null or _left_dock == null or _right_dock == null or _bottom_bar == null:
		return
	var side_pad := 0.0
	if _compact_mode:
		var safe := DisplayServer.get_display_safe_area()
		var win := Vector2(DisplayServer.window_get_size())
		if win.x > 0.0 and safe.size.x > 0:
			var sx := _root.size.x / win.x
			var sl := maxf(0.0, float(safe.position.x) * sx)
			var sr := maxf(0.0, float(win.x - float(safe.position.x + safe.size.x)) * sx)
			side_pad = maxf(sl, sr)
		side_pad = maxf(side_pad, 10.0)
	_top_bar.visible = not _compact_mode
	_mobile_bar.visible = _compact_mode
	if _compact_mode:
		if reset_drawers:
			_drawer_state = 1
			_stage_bar_open = false
		_mobile_bar.offset_left = side_pad
		_mobile_bar.offset_right = -side_pad
		_mobile_bar.offset_top = 6
		_mobile_bar.offset_bottom = 46
		var drawer_w := clampf(_root.size.x * 0.42, 270.0, 355.0)
		var bottom_y := -52 if _stage_bar_open else -8
		_left_dock.offset_left = side_pad
		_left_dock.offset_right = side_pad + drawer_w
		_left_dock.offset_top = 50
		_left_dock.offset_bottom = bottom_y
		_right_dock.offset_left = -side_pad - drawer_w
		_right_dock.offset_right = -side_pad
		_right_dock.offset_top = 50
		_right_dock.offset_bottom = bottom_y
		_bottom_bar.offset_left = side_pad
		_bottom_bar.offset_right = -side_pad
		_bottom_bar.offset_top = -46
		_bottom_bar.offset_bottom = -6
		_left_dock.visible = _drawer_state == 1
		_right_dock.visible = _drawer_state == 2
		_bottom_bar.visible = _stage_bar_open
		_telemetry.visible = not _stage_bar_open and _drawer_state == 0
		if _mob_mix_btn != null:
			_mob_mix_btn.set_pressed_no_signal(_drawer_state == 1)
		if _mob_edit_btn != null:
			_mob_edit_btn.set_pressed_no_signal(_drawer_state == 2)
		if _mob_stage_btn != null:
			_mob_stage_btn.set_pressed_no_signal(_stage_bar_open)
	else:
		_left_dock.offset_left = 0
		_left_dock.offset_right = 246
		_left_dock.offset_top = 40
		_left_dock.offset_bottom = -6
		_right_dock.offset_left = -298
		_right_dock.offset_right = 0
		_right_dock.offset_top = 40
		_right_dock.offset_bottom = -6
		_bottom_bar.offset_left = 254
		_bottom_bar.offset_right = -306
		_bottom_bar.offset_top = -40
		_bottom_bar.offset_bottom = -6
		_left_dock.visible = true
		_right_dock.visible = true
		_bottom_bar.visible = true
		_telemetry.visible = true


func _set_mobile_drawer(state: int) -> void:
	_drawer_state = 0 if _drawer_state == state else state
	_apply_layout_mode(false)


func _toggle_mobile_stage_bar() -> void:
	_stage_bar_open = not _stage_bar_open
	_apply_layout_mode(false)


func _cycle_mobile_emit() -> void:
	var next := (_cur_emit_mode + 1) % 3 # Donut -> Plume -> Pulse (Drive via Test Drive)
	emit_mode_changed.emit(next)


func _cycle_mobile_cam() -> void:
	var next := (_cur_cam_preset + 1) % 4
	camera_preset_changed.emit(next)


func _on_viewport_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit:
			focus.release_focus()
	viewport_input.emit(event)


func set_creator_visible(show_ui: bool) -> void:
	visible = show_ui
	_root.visible = show_ui
	_chrome.show()
	_telemetry_layer.show()
	_show_button.hide()
	_toast.hide()
	_toast_time = 0.0
	if not show_ui:
		_telemetry_layer.raiders.clear()
		_telemetry_layer.queue_redraw()


func toggle_chrome_hidden() -> void:
	_chrome.visible = not _chrome.visible
	_telemetry_layer.visible = _chrome.visible
	_show_button.visible = not _chrome.visible


func is_chrome_hidden() -> bool:
	return not _chrome.visible


func show_toast(message: String, accent: Color = Palette.SCRAP) -> void:
	_toast.text = message
	_toast.reset_size()
	_toast.add_theme_color_override("font_color", accent)
	_toast_time = 2.5
	_toast.modulate.a = 1.0
	_toast.show()


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time / 0.45, 0.0, 1.0)
		_toast.visible = _toast_time > 0.0


func _style(bg: Color, border: Color, horizontal: int = 5, vertical: int = 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	return box


func _panel(parent: Control, bg: Color = PANEL) -> PanelContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _style(bg, EDGE, 6, 5))
	return panel


func _column(parent: Control, gap: int = 4) -> VBoxContainer:
	var col := VBoxContainer.new()
	parent.add_child(col)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", gap)
	return col


func _row(parent: Control, gap: int = 4) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_theme_constant_override("separation", gap)
	return row


func _grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	parent.add_child(grid)
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	return grid


func _label(parent: Control, caption: String, tint: Color = Palette.PAPER, points: int = 11) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", points)
	return label


func _button(parent: Control, caption: String, action: Callable, expand: bool = false) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.text = caption
	button.focus_mode = Control.FOCUS_CLICK
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.custom_minimum_size.y = 32 if OS.has_feature("mobile") else 23
	if expand:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_stylebox_override("normal", _style(TILE, EDGE))
	button.add_theme_stylebox_override("hover", _style(EDGE, MUTED))
	button.add_theme_stylebox_override("pressed", _style(Palette.SCRAP, Palette.SCRAP))
	button.add_theme_color_override("font_color", Palette.PAPER)
	button.add_theme_color_override("font_pressed_color", Palette.INK)
	button.add_theme_color_override("font_hover_pressed_color", Palette.INK)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _check(parent: Control, caption: String, action: Callable) -> CheckBox:
	var check := CheckBox.new()
	parent.add_child(check)
	check.text = caption
	check.focus_mode = Control.FOCUS_CLICK
	check.add_theme_font_size_override("font_size", 11)
	check.add_theme_color_override("font_color", Palette.PAPER)
	check.add_theme_color_override("font_pressed_color", Palette.SCRAP)
	check.toggled.connect(action)
	return check


func _pills(parent: Control, captions: Array[String], action: Callable, expand: bool = false) -> Array[Button]:
	var row := _row(parent, 2)
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	for i in captions.size():
		var button := _button(row, captions[i], action.bind(i), expand)
		button.theme_type_variation = &"ToggleButton"
		button.toggle_mode = true
		button.button_group = group
		buttons.append(button)
	buttons[0].button_pressed = true
	return buttons


func _dock(right: bool, tabs: Array[String]) -> Array[VBoxContainer]:
	var panel := _panel(_chrome)
	if right:
		_right_dock = panel
	else:
		_left_dock = panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE if right else Control.PRESET_LEFT_WIDE)
	panel.offset_left = -298 if right else 0
	panel.offset_right = 0 if right else 246
	panel.offset_top = 40
	panel.offset_bottom = -6
	var col := _column(panel, 6)
	var pages: Array[VBoxContainer] = []
	var scrolls: Array[ScrollContainer] = []
	var select_tab := func(index: int) -> void:
		for i in scrolls.size():
			scrolls[i].visible = i == index
	_pills(col, tabs, select_tab, true)
	for i in tabs.size():
		var scroll := ScrollContainer.new()
		col.add_child(scroll)
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.visible = i == 0
		scrolls.append(scroll)
		pages.append(_column(scroll, 5))
	return pages


func _build_top() -> void:
	var bar := _panel(_chrome)
	_top_bar = bar
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 36
	var row := _row(bar, 9)
	var badge := _label(row, "SMOKE CREATOR", Palette.INK, 12)
	badge.add_theme_stylebox_override("normal", _style(Palette.SCRAP, Palette.SCRAP))
	_emit_buttons = _pills(row, ["Donut", "Plume", "Pulse", "Drive"], emit_mode_changed.emit)
	row.add_spacer(false)
	_camera_buttons = _pills(row, ["Game", "Hero", "Top", "Close"], camera_preset_changed.emit)
	_time_buttons = _pills(row, ["0.25×", "0.5×", "1×", "2×"],
		func(i: int) -> void: time_scale_changed.emit(TIMES[i]))
	_pause = _button(row, "Pause", Callable())
	_pause.theme_type_variation = &"ToggleButton"
	_pause.toggle_mode = true
	_pause.toggled.connect(pause_toggled.emit)
	row.add_spacer(false)
	_button(row, "Hide UI [Tab]", toggle_chrome_hidden)
	_button(row, "Exit [Esc]", exit_requested.emit).theme_type_variation = &"BackButton"


func _build_mobile_top() -> void:
	var bar := _panel(_chrome)
	_mobile_bar = bar
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.visible = false
	var row := _row(bar, 6)
	var back := _button(row, "‹ DEV", exit_requested.emit)
	back.theme_type_variation = &"BackButton"
	back.custom_minimum_size = Vector2(64, 32)
	_mob_mix_btn = _button(row, "MIX", _set_mobile_drawer.bind(1))
	_mob_mix_btn.theme_type_variation = &"ToggleButton"
	_mob_mix_btn.toggle_mode = true
	_mob_mix_btn.custom_minimum_size = Vector2(62, 32)
	_mob_edit_btn = _button(row, "EDIT", _set_mobile_drawer.bind(2))
	_mob_edit_btn.theme_type_variation = &"ToggleButton"
	_mob_edit_btn.toggle_mode = true
	_mob_edit_btn.custom_minimum_size = Vector2(62, 32)
	_mob_stage_btn = _button(row, "STAGE", _toggle_mobile_stage_bar)
	_mob_stage_btn.theme_type_variation = &"ToggleButton"
	_mob_stage_btn.toggle_mode = true
	_mob_stage_btn.custom_minimum_size = Vector2(66, 32)
	row.add_spacer(false)
	_mob_emit_btn = _button(row, "Donut", _cycle_mobile_emit)
	_mob_emit_btn.custom_minimum_size = Vector2(64, 32)
	_mob_cam_btn = _button(row, "Hero", _cycle_mobile_cam)
	_mob_cam_btn.custom_minimum_size = Vector2(58, 32)
	var hide_btn := _button(row, "Hide", toggle_chrome_hidden)
	hide_btn.custom_minimum_size = Vector2(54, 32)


func _build_bottom() -> void:
	var bar := _panel(_chrome)
	_bottom_bar = bar
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 254
	bar.offset_right = -306
	bar.offset_top = -40
	bar.offset_bottom = -6
	var row := _row(bar, 3)
	_button(row, "+ Raiders", spawn_raiders_requested.emit, true)
	_button(row, "Clear Raiders", clear_raiders_requested.emit, true).theme_type_variation = &"BackButton"
	_tether = _button(row, "Tether", Callable(), true)
	_tether.theme_type_variation = &"ToggleButton"
	_tether.toggle_mode = true
	_tether.toggled.connect(tether_toggled.emit)
	_button(row, "Heat/Blast", heat_blast_requested.emit, true)
	_button(row, "Coil Arc", coil_arc_requested.emit, true)
	_button(row, "Lay Oil", oil_slick_requested.emit, true)
	_button(row, "Clear Smoke", clear_smoke_requested.emit, true).theme_type_variation = &"BackButton"
	_telemetry = _label(_chrome, "", Palette.PAPER)
	_telemetry.add_theme_stylebox_override("normal", _style(PANEL, EDGE, 9, 4))
	_telemetry.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_telemetry.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_telemetry.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_telemetry.offset_bottom = -44
	_telemetry.offset_top = -68
	_telemetry.offset_left = -26
	_telemetry.offset_right = -26


func _build_mixer(parent: Control) -> void:
	var card := _column(_panel(parent, Palette.INK), 1)
	var hero := _row(card, 6)
	_swatch = _CreatorSwatch.new()
	hero.add_child(_swatch)
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swatch.custom_minimum_size = Vector2(54, 54)
	var info := _column(hero, 0)
	_title = _label(info, "", Palette.PAPER, 15)
	_title.mouse_filter = Control.MOUSE_FILTER_PASS
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tier = _label(info, "", Palette.SCRAP, 10)
	_modified = _label(info, "* MODIFIED", Palette.NITRO_CYAN, 10)
	_summary = _label(card, "", MUTED)
	_summary.mouse_filter = Control.MOUSE_FILTER_PASS
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.max_lines_visible = 2
	_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var grid := _grid(parent, 3)
	for cid in SmokeMixtures.COMPOUND_IDS:
		var button := _button(grid, "", compound_toggled.emit.bind(cid), true)
		button.theme_type_variation = &"ToggleButton"
		button.custom_minimum_size.y = 39
		var content := _column(button, 0)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icons := _row(content, 3)
		icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		var dot := _label(icons, "●")
		_label(icons, Upgrades.find(cid).glyph, Palette.PAPER)
		var clash := _label(icons, "CLASH", Palette.SAND_DARK, 8)
		var name_label := _label(content, cid.capitalize(), Palette.PAPER, 10)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_compounds[cid] = [button, dot, clash, name_label]
	_unlock = _check(parent, "Unlock Clashes (Custom Mix)", unlock_clashes_changed.emit)
	_label(parent, "PREVIEW BUILD SCALING", Palette.SCRAP, 10)
	_level(parent, "compound_tier", "Compound Tier", 1, 3)
	_level(parent, "catalyst", "Catalyst", 0, 2)
	_level(parent, "rich", "Rich", 0, 5)
	_level(parent, "fan", "Fan", 0, 5)
	_level(parent, "linger", "Linger", 0, 4)
	_level(parent, "caustic", "Caustic", 0, 5)
	_label(parent, "A/B COMPARE", Palette.SCRAP, 10)
	var compare := _row(parent)
	_snapshot = _button(compare, "Snapshot A", ab_store_requested.emit, true)
	_compare = _button(compare, "Preview A", Callable(), true)
	_compare.theme_type_variation = &"ToggleButton"
	_compare.toggle_mode = true
	_compare.toggled.connect(ab_toggle_requested.emit)


func _level(parent: Control, key: String, caption: String, low: int, high: int) -> void:
	var row := _row(parent)
	_label(row, caption).custom_minimum_size.x = 91
	var slider := _slider(row, low, high, 1.0)
	var amount := _label(row, "", Palette.SCRAP)
	amount.custom_minimum_size.x = 14
	_levels[key] = slider
	slider.value_changed.connect(func(value: float) -> void:
		amount.text = str(int(value))
		if not _syncing:
			var levels := {}
			for field: String in _levels:
				var control: HSlider = _levels[field]
				levels[field] = int(control.value)
			preview_levels_changed.emit(levels)
	)
	amount.text = str(low)


func _line(parent: Control) -> LineEdit:
	var line := LineEdit.new()
	parent.add_child(line)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_font_size_override("font_size", 12)
	line.add_theme_stylebox_override("normal", _style(Palette.INK, EDGE, 6, 4))
	line.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Palette.SCRAP))
	line.text_submitted.connect(func(_text: String) -> void: line.release_focus())
	return line


func _build_catalog(parent: Control) -> void:
	_search = _line(parent)
	_search.placeholder_text = "Search mixes or ingredients"
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String) -> void: _sync_catalog())
	_pills(parent, FILTERS, func(i: int) -> void:
		_filter = i
		_sync_catalog()
	, true)
	_catalog = _column(parent, 3)
	_catalog.visibility_changed.connect(_sync_catalog)


func _sync_catalog() -> void:
	if not _catalog.is_visible_in_tree():
		return
	var query := _search.text.strip_edges().to_lower()
	var live := {}
	for mix in _mixes:
		live[mix.mask] = true
		var modified := SmokeMixtures.is_mix_modified(mix)
		if not _catalog_rows.has(mix.mask):
			var button := _button(_catalog, "", mix_selected.emit.bind(mix.mask))
			button.custom_minimum_size.y = 29
			var row := _row(button)
			row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			row.offset_left = 6
			row.offset_right = -6
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var dot := _label(row, "●")
			var caption := _label(row, "")
			caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var glyphs := ""
			for cid in SmokeMixtures.mask_to_compound_ids(mix.mask):
				glyphs += Upgrades.find(cid).glyph
			_label(row, "%d  %s" % [mix.tier, glyphs], MUTED, 10)
			_catalog_rows[mix.mask] = [button, dot, caption]
		var parts: Array = _catalog_rows[mix.mask]
		var item: Button = parts[0]
		item.visible = (_filter == 0 or _filter == mix.tier or (_filter == 4 and modified)
			or (_filter == 5 and mix.is_custom)) and (query.is_empty()
			or query in mix.name.to_lower() or query in mix.id.to_lower())
		if item.visible:
			var color_dot: Label = parts[1]
			var title: Label = parts[2]
			color_dot.add_theme_color_override("font_color", mix.color)
			title.text = ("* " if modified else "") + mix.name
			title.add_theme_color_override("font_color", Palette.SCRAP if mix.mask == _mask else Palette.PAPER)
			item.tooltip_text = mix.name + "\n" + mix.effect_text
	for mask: int in _catalog_rows.keys():
		if not live.has(mask):
			var stale: Button = _catalog_rows[mask][0]
			stale.queue_free()
			_catalog_rows.erase(mask)


func _slider(parent: Control, low: float, high: float, increment: float) -> HSlider:
	var slider := HSlider.new()
	parent.add_child(slider)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 26 if OS.has_feature("mobile") else 18
	slider.min_value = low
	slider.max_value = high
	slider.step = increment
	slider.scrollable = false
	slider.add_theme_stylebox_override("slider", _style(Palette.INK, EDGE, 2, 2))
	slider.add_theme_stylebox_override("grabber_area", _style(Palette.SCRAP, Palette.SCRAP, 2, 2))
	return slider


func _number(parent: Control, field: String, caption: String, low: float, high: float, increment: float = 0.01) -> void:
	var row := _row(parent)
	_label(row, caption).custom_minimum_size.x = 109
	var slider := _slider(row, low, high, increment)
	var amount := _label(row, "", Palette.SCRAP)
	amount.custom_minimum_size.x = 39
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fields[field] = slider
	slider.value_changed.connect(func(value: float) -> void:
		amount.text = "OFF" if field == "spark_interval" and value == 0.0 else "%.2f" % value
		_change(value, field)
	)
	slider.value_changed.emit(slider.value)


func _change(value: Variant, field: String) -> void:
	if not _syncing:
		mix_field_changed.emit(field, value)


func _build_look(parent: Control) -> void:
	for field: String in ["name", "effect_text"]:
		_label(parent, "NAME" if field == "name" else "EFFECT DESCRIPTION", MUTED, 10)
		var row := _row(parent)
		var line := _line(row)
		line.text_changed.connect(_change.bind(field))
		_fields[field] = line
		if field == "effect_text":
			_button(row, "Auto", mix_auto_describe_requested.emit)
	for field: String in ["color", "secondary_color"]:
		var row := _row(parent)
		_label(row, "Primary" if field == "color" else "Secondary").custom_minimum_size.x = 84
		var picker := ColorPickerButton.new()
		row.add_child(picker)
		picker.edit_alpha = false
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.custom_minimum_size.y = 23
		picker.color_changed.connect(_change.bind(field))
		_fields[field] = picker
		if field == "color":
			_button(row, "Blend", mix_blend_color_requested.emit)
	_color_modes = _pills(parent, ["Solid", "Age Fade", "Swirl"], _change.bind("color_mode"), true)
	_number(parent, "secondary_mix", "Secondary Mix", 0, 1)
	_number(parent, "glow", "Glow", 0, 1)
	_number(parent, "scale_mult", "Puff Scale", 0.5, 2)
	_number(parent, "density_mult", "Density", 0.4, 1.6)
	_label(parent, "AMBIENT FX", Palette.SCRAP, 10)
	var grid := _grid(parent, 2)
	for caption: String in FX:
		_ambient[FX[caption]] = _check(grid, caption, _ambient_changed)
	_number(parent, "ambient_fx_rate", "FX Rate", 0, 2)


func _ambient_changed(_enabled: bool) -> void:
	var flags := 0
	for bit: int in _ambient:
		var check: CheckBox = _ambient[bit]
		if check.button_pressed:
			flags |= bit
	_change(flags, "ambient_fx")


func _build_physics(parent: Control) -> void:
	_label(parent, "CLOUD PHYSICS", Palette.SCRAP, 10)
	_number(parent, "life_mult", "Duration", 0.4, 2.5)
	_number(parent, "spread_mult", "Spread", 0.5, 2.2)
	_number(parent, "heat_mult", "Buoyancy / Rise", 0, 2.5)
	_rise = _label(parent, "", Palette.NITRO_CYAN, 10)
	_rise.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_number(parent, "turbulence_mult", "Turbulence", 0.2, 2.5)
	var card := _column(_panel(parent, Palette.INK))
	_label(card, "EFFECTIVE LIVE STATS", Palette.SCRAP, 10)
	_stats = _label(card, "", Palette.PAPER, 12)
	_label(card, "DPS at full density, before status effects", MUTED, 10)


func _build_effects(parent: Control) -> void:
	_label(parent, "QUICK ARCHETYPES", Palette.SCRAP, 10)
	var grid := _grid(parent, 3)
	for id: String in ["storm", "vortex", "napalm", "cryo", "blister", "clear_fx"]:
		var caption := "Clear FX" if id == "clear_fx" else "+ " + id.capitalize()
		_button(grid, caption, archetype_requested.emit.bind(id), true)
	_number(parent, "damage_mult", "Damage Mult", 0.5, 2.5)
	_number(parent, "bonus_dps", "Bonus DPS", 0, 40, 0.1)
	_fields["ignite"] = _check(parent, "Ignite on Contact", _change.bind("ignite"))
	_number(parent, "spark_interval", "Auto-Bolt Interval", 0, 2)
	_number(parent, "spark_damage", "Auto-Bolt Damage", 0, 60, 0.1)
	_number(parent, "pull_force", "Vortex Pull Force", 0, 25, 0.1)
	_number(parent, "blast_radius_mult", "Blast Radius Mult", 0.5, 2)
	_number(parent, "drag_bonus", "Extra Drag", 0, 0.5)
	_number(parent, "vuln_bonus", "Extra Vuln", 0, 0.5)
	_number(parent, "sway_bonus", "Wild Swerve", 0, 3)
	_number(parent, "blind_mult", "Blind Mult", 0.5, 3)
	_number(parent, "linger_mult", "Linger Mult", 0.5, 2.5)
	_number(parent, "seize_rate_mult", "Seize Rate", 0.5, 2.5)
	_number(parent, "charge_rate_mult", "Charge Rate", 0.5, 2.5)


func _build_save(parent: Control) -> void:
	var card := _column(_panel(parent, Palette.INK))
	_label(card, "GAME OVERRIDES", Palette.SCRAP, 10)
	_save_status = _label(card, "")
	_save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var save := _button(parent, "SAVE TO GAME", save_requested.emit)
	save.theme_type_variation = &"CtaButton"
	save.custom_minimum_size.y = 36
	save.add_theme_stylebox_override("normal", _style(Palette.SCRAP, Palette.SCRAP))
	save.add_theme_color_override("font_color", Palette.INK)
	var push_btn := _button(parent, "PUSH TO DEV MAC (TAILSCALE)", push_to_dev_requested.emit)
	push_btn.custom_minimum_size.y = 36
	push_btn.add_theme_stylebox_override("normal", _style(Color("#1f4550"), Palette.NITRO_CYAN))
	push_btn.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	_button(parent, "TEST DRIVE IN GAME", test_drive_requested.emit).theme_type_variation = &"CtaButton"
	_label(parent, "EXPORT", MUTED, 10)
	_copy_one = _button(parent, "COPY MIX GDSCRIPT", copy_snippet_requested.emit.bind(false))
	_button(parent, "COPY ALL MODIFIED", copy_snippet_requested.emit.bind(true))
	_label(parent, "RESET", MUTED, 10)
	_reset_one = _button(parent, "RESET THIS MIX", reset_mix_requested.emit)
	_reset_one.theme_type_variation = &"BackButton"
	_button(parent, "RESET ALL OVERRIDES", reset_all_requested.emit).theme_type_variation = &"BackButton"
	var tip := _label(parent, "Reset removes custom mixes. Save to Game writes the current changes to disk.", MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func sync_state(mix: SmokeMixtures.MixDef, active_mask: int, unlock_clashes: bool,
		preview_levels: Dictionary, all_mixes: Array[SmokeMixtures.MixDef],
		has_ab_snapshot: bool, previewing_a: bool) -> void:
	_syncing = true
	_mask = active_mask
	_mixes = all_mixes
	_unlock.set_pressed_no_signal(unlock_clashes)
	_snapshot.disabled = mix == null or previewing_a
	_compare.disabled = mix == null or not has_ab_snapshot
	_compare.set_pressed_no_signal(previewing_a)
	_copy_one.disabled = mix == null
	_reset_one.disabled = mix == null
	_title.text = mix.name if mix != null else "White Tyre Smoke"
	_title.tooltip_text = _title.text
	_tier.text = "WHITE SMOKE"
	if mix != null:
		_tier.text = "BASE COMPOUND" if mix.tier == 1 else "%d-MIX" % mix.tier
		if mix.is_custom:
			_tier.text = "CUSTOM"
	_modified.visible = previewing_a or SmokeMixtures.is_mix_modified(mix)
	_modified.text = "PREVIEWING A" if previewing_a else "* MODIFIED"
	_summary.text = mix.effect_text if mix != null else "Pick a compound to start mixing."
	_summary.tooltip_text = _summary.text
	_swatch.cloud = mix.color if mix != null else Palette.PAPER
	_swatch.glow = mix.glow if mix != null else 0.0
	_swatch.ingredients.clear()
	var tier := int(preview_levels.get("compound_tier", 1))
	for cid in SmokeMixtures.COMPOUND_IDS:
		var bit := SmokeMixtures.compound_bit(cid)
		var tint := SmokeMixtures.by_mask(bit).color
		var selected := (active_mask & bit) != 0
		if selected:
			_swatch.ingredients.append(tint)
			tier = int(preview_levels.get(cid, tier))
		var blocked := not selected and not unlock_clashes and SmokeMixtures.mask_has_default_clash(
			active_mask | bit) and SmokeMixtures.by_mask(active_mask | bit) == null
		var parts: Array = _compounds[cid]
		var button: Button = parts[0]
		var dot: Label = parts[1]
		var clash: Label = parts[2]
		var caption: Label = parts[3]
		dot.add_theme_color_override("font_color", tint)
		clash.visible = blocked
		caption.modulate.a = 0.5 if blocked else 1.0
		var normal := _style(TILE.lerp(tint, 0.24) if selected else TILE, tint if selected else EDGE)
		if selected:
			normal.set_border_width_all(2)
		button.add_theme_stylebox_override("normal", normal)
	_swatch.queue_redraw()
	for key: String in _levels:
		var slider: HSlider = _levels[key]
		slider.value = tier if key == "compound_tier" else int(preview_levels.get(key, 0))
	for i in _edit_pages.size():
		_edit_pages[i].visible = mix != null
		_notices[i].visible = mix == null
	if mix != null:
		_sync_editor(mix, preview_levels)
	var custom := 0
	for item in all_mixes:
		if item.is_custom:
			custom += 1
	_save_status.text = "%d modified   ·   %d custom\n%s\nFallback: %s" % [
		SmokeMixtures.modified_mixes().size(), custom,
		SmokeMixtures.OVERRIDES_RES_PATH, SmokeMixtures.OVERRIDES_USER_PATH]
	_sync_catalog()
	_syncing = false


func _sync_editor(mix: SmokeMixtures.MixDef, levels: Dictionary) -> void:
	for field: String in _fields:
		var control: Control = _fields[field]
		if control is LineEdit:
			if not control.has_focus():
				control.text = str(mix.get(field))
		elif control is ColorPickerButton:
			var color: Color = mix.get(field)
			if control.color != color:
				control.color = color
		elif control is CheckBox:
			control.set_pressed_no_signal(bool(mix.get(field)))
		elif control is HSlider:
			control.value = float(mix.get(field))
	_color_modes[clampi(mix.color_mode, 0, 2)].button_pressed = true
	for bit: int in _ambient:
		var check: CheckBox = _ambient[bit]
		check.set_pressed_no_signal((mix.ambient_fx & bit) != 0)
	var heat := mix.heat_mult
	var tag := "HEAVY"
	if heat >= 1.8:
		tag = "TOWERING"
	elif heat >= 1.35:
		tag = "RISING"
	elif heat >= 1.05:
		tag = "WARM"
	elif heat >= 0.75:
		tag = "STEADY"
	elif heat >= 0.45:
		tag = "LOW"
	_rise.text = tag
	var stats := Upgrades.derive_stats(levels)
	var dps := stats.smoke_damage * mix.damage_mult + stats.compound_power * mix.bonus_dps
	_stats.text = "Eff Life     %.2f×      Eff Spread    %.2f×\nEff DPS    %.1f/s     Rise    %s" % [
		stats.smoke_life * mix.life_mult, stats.smoke_spread * mix.spread_mult, dps, tag]


func sync_stage_controls(emit_mode: int, cam_preset: int, time_scale: float, paused: bool, tethered: bool) -> void:
	_cur_emit_mode = emit_mode
	_cur_cam_preset = cam_preset
	_emit_buttons[emit_mode].button_pressed = true
	_camera_buttons[cam_preset].button_pressed = true
	if _mob_emit_btn != null:
		const EMIT_NAMES := ["Donut", "Plume", "Pulse", "Drive"]
		_mob_emit_btn.text = EMIT_NAMES[clampi(emit_mode, 0, EMIT_NAMES.size() - 1)]
	if _mob_cam_btn != null:
		const CAM_NAMES := ["Game", "Hero", "Top", "Close"]
		_mob_cam_btn.text = CAM_NAMES[clampi(cam_preset, 0, CAM_NAMES.size() - 1)]
	for i in TIMES.size():
		if is_equal_approx(TIMES[i], time_scale):
			_time_buttons[i].button_pressed = true
	_pause.set_pressed_no_signal(paused)
	_tether.set_pressed_no_signal(tethered)


func update_telemetry(stats: Dictionary, raider_overlays: Array[Dictionary]) -> void:
	_telemetry.text = "Puffs %d    ·    Raiders %d    ·    DPS %.1f    ·    Bolts/Blasts %d/%d" % [
		int(stats.get("puffs", 0)), int(stats.get("raiders", 0)), float(stats.get("dps", 0)),
		int(stats.get("bolts", 0)), int(stats.get("blasts", 0))]
	_telemetry_layer.raiders = raider_overlays
	_telemetry_layer.queue_redraw()
