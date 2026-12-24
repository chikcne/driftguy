class_name OutpostPicker
extends ColorRect

# Where a new run sets out from: the eight biomes west to east, each with the
# path and railway outposts that open into it. Only unlocked ones can be
# picked. The Debug Menu's row of all 15 is RunMenus.make_debug_outposts_row().

signal picked(outpost_id: String)

var _warning: Label
var _columns: HBoxContainer
var _back_btn: Button
var _first_btn: Button


func _init() -> void:
	var body := RunUi.fill_screen(self)
	var bar := RunUi.title_bar("NEW RUN")
	body.add_child(bar)
	_back_btn = RunUi.back_button()
	_back_btn.pressed.connect(close)
	bar.add_child(_back_btn)

	body.add_child(RunUi.note(
		"Choose the outpost to set out from. Killing a biome's nemesis opens the two outposts beyond it for good. "
		+ "A run started past the Desert gets upgrade points to spend before the first round."
	))
	_warning = RunUi.note("", 12, Palette.SCRAP)
	body.add_child(_warning)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	body.add_child(scroll)
	_columns = HBoxContainer.new()
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_columns.alignment = BoxContainer.ALIGNMENT_CENTER
	_columns.add_theme_constant_override("separation", 8)
	scroll.add_child(_columns)


# `saved` is the run a new one would replace, or null.
func open(profile: Profile, saved: RunState) -> void:
	_warning.visible = saved != null
	if saved != null:
		_warning.text = "The run saved at %s ends when a new one starts. It pays %d Knowledge." % [
			RunUi.outpost_title(saved.outpost_id),
			saved.knowledge_value(),
		]
	for child in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	_first_btn = null
	for biome in Route.BIOME_ORDER.size():
		_columns.add_child(_make_column(biome, profile))
	visible = true


func close() -> void:
	visible = false


func default_focus() -> Control:
	return _first_btn if _first_btn != null else _back_btn


func _make_column(biome: int, profile: Profile) -> PanelContainer:
	var ids: Array[String] = [Route.outpost_id(biome, Route.KIND_PATH)]
	if biome > 0:
		ids.append(Route.outpost_id(biome, Route.KIND_RAIL))
	var any_open := false
	for id in ids:
		any_open = any_open or profile.is_unlocked(id)

	var column := RunUi.panel(Palette.SCRAP if any_open else Color(0.5, 0.42, 0.38, 0.7))
	column.custom_minimum_size = Vector2(128.0, 0.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	column.add_child(box)
	box.add_child(RunUi.note("ROUND %d" % (biome + 1), 10, Palette.SCRAP if any_open else RunUi.DIM_TEXT))
	var title := RunUi.note(RunUi.biome_title(biome).to_upper(), 13, Palette.PAPER if any_open else RunUi.DIM_TEXT)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	box.add_child(title)

	var grant := Chassis.start_grant(biome)
	for id in ids:
		var open_here := profile.is_unlocked(id)
		var label := RunUi.kind_title(id).to_upper()
		var btn := RunUi.pill(label, Palette.SCRAP, Palette.INK)
		btn.custom_minimum_size = Vector2(0.0, 54.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if open_here:
			btn.text = "%s\n+%d points" % [label, grant] if grant > 0 else label
			btn.pressed.connect(func() -> void: picked.emit(id))
			if _first_btn == null:
				_first_btn = btn
		else:
			btn.text = "%s\nLocked" % label
			btn.disabled = true
			btn.focus_mode = Control.FOCUS_NONE
		box.add_child(btn)
	if not any_open:
		box.add_child(RunUi.note("Kill the %s nemesis" % RunUi.biome_title(biome - 1), 10))
	return column


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
