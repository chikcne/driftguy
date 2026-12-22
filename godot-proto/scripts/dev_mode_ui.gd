class_name DevModeUi
extends ColorRect

# Mobile- & desktop-friendly Dev Mode overlay with dedicated subscreens:
#   - Hub: entry cards for every Dev Mode subscreen
#   - One live parameter tuning subscreen per DevTuning section, with group tabs on the long ones
#   - Smoke Creator launcher (returns back here on exit)
#   - Run Debug launcher (returns back here on exit)
#   - Sync & Export over Tailscale HTTPS (push/pull directly to dev machine repo)

signal close_requested
signal resume_requested
signal smoke_creator_requested
signal run_debug_requested
signal sync_test_requested(url: String)
signal sync_push_requested(url: String)
signal sync_pull_requested(url: String)
signal tuning_changed

const SCREEN_HUB := "hub"
const SCREEN_SYNC := "sync"
const MAX_GROUPS_WITHOUT_TABS := 3

const BG_BACKDROP := Color(0.105, 0.072, 0.066, 0.96)
const BG_CARD := Color(0.185, 0.125, 0.11, 0.96)
const BG_CARD_HOVER := Color(0.245, 0.165, 0.14, 0.98)
const BG_CTRL := Color(0.26, 0.175, 0.15, 1.0)
const BORDER_SOFT := Color(0.44, 0.31, 0.27, 0.85)
const MUTED := Color(0.95, 0.88, 0.78, 0.72)

var _margin: MarginContainer
var _title_lbl: Label
var _badge_lbl: Label
var _hub_btn: Button
var _filter_btn: Button
var _reset_sec_btn: Button
var _drive_btn: Button
var _back_btn: Button
var _body: VBoxContainer
var _scroll: ScrollContainer

var _screen := SCREEN_HUB
var _last_subscreen := SCREEN_HUB
var _only_modified := false
var _group_by_screen := {}
var _in_run := false
var _sync_url := DevSyncClient.DEFAULT_URL
var _sync_busy := false
var _sync_status := "Ready. Run ./godot-proto/tools/start-dev-sync.sh on your dev Mac."
var _sync_status_accent := MUTED

# Live references for the currently rendered subscreen
var _url_edit: LineEdit
var _sync_status_lbl: Label
var _sync_buttons: Array[Button] = []
var _param_widgets: Dictionary = {} # id -> {slider, val_lbl, mod_lbl, reset_btn}
var _syncing_ui := false


func setup() -> void:
	color = BG_BACKDROP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 64)
	_margin.add_theme_constant_override("margin_right", 64)
	_margin.add_theme_constant_override("margin_top", 20)
	_margin.add_theme_constant_override("margin_bottom", 18)
	add_child(_margin)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 10)
	_margin.add_child(outer)

	# --- Header bar ---
	var top := HBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 8)
	outer.add_child(top)

	_hub_btn = _pill("‹ HUB", Color("#3c2823"), Palette.PAPER, Vector2(78.0, 40.0))
	_hub_btn.theme_type_variation = &"BackButton"
	_hub_btn.pressed.connect(func() -> void: navigate(SCREEN_HUB))
	top.add_child(_hub_btn)

	var title_box := HBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 8)
	top.add_child(title_box)

	_title_lbl = Label.new()
	_title_lbl.text = "DEV MODE"
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	_title_lbl.add_theme_color_override("font_shadow_color", Palette.INK)
	_title_lbl.add_theme_constant_override("shadow_offset_x", 2)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	title_box.add_child(_title_lbl)

	_badge_lbl = Label.new()
	_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_lbl.add_theme_font_size_override("font_size", 11)
	_badge_lbl.add_theme_color_override("font_color", Palette.SCRAP)
	title_box.add_child(_badge_lbl)

	_filter_btn = _pill("ALL", Color("#3c2823"), Palette.PAPER, Vector2(72.0, 40.0))
	_filter_btn.theme_type_variation = &"ToggleButton"
	_filter_btn.pressed.connect(func() -> void:
		_only_modified = not _only_modified
		_rebuild_body()
	)
	top.add_child(_filter_btn)

	_reset_sec_btn = _pill("RESET", Color("#5a241d"), Palette.PAPER, Vector2(78.0, 40.0))
	_reset_sec_btn.theme_type_variation = &"BackButton"
	_reset_sec_btn.pressed.connect(_on_reset_section)
	top.add_child(_reset_sec_btn)

	_drive_btn = _pill("RESUME", Palette.SCRAP, Palette.INK, Vector2(104.0, 40.0))
	_drive_btn.theme_type_variation = &"CtaButton"
	_drive_btn.pressed.connect(func() -> void: resume_requested.emit())
	top.add_child(_drive_btn)

	_back_btn = _pill("BACK", Color("#4e2d20"), Palette.PAPER, Vector2(82.0, 40.0))
	_back_btn.theme_type_variation = &"BackButton"
	_back_btn.pressed.connect(func() -> void: close_requested.emit())
	top.add_child(_back_btn)

	# --- Scrollable subscreen body ---
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(_scroll)

	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	_scroll.add_child(_body)


func apply_margins(side: int, top: int, bottom: int) -> void:
	if _margin == null:
		return
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)
	_margin.add_theme_constant_override("margin_top", maxi(top, 18))
	_margin.add_theme_constant_override("margin_bottom", maxi(bottom, 16))


func set_sync_url(url: String) -> void:
	_sync_url = url
	if _url_edit != null and is_instance_valid(_url_edit) and not _url_edit.has_focus():
		_url_edit.text = url


func set_sync_busy(busy: bool, message: String = "") -> void:
	_sync_busy = busy
	if message != "":
		_sync_status = message
		_sync_status_accent = Palette.NITRO_CYAN if busy else Palette.PAPER
	_refresh_sync_ui()


func show_sync_result(ok: bool, message: String, data: Dictionary = {}) -> void:
	_sync_busy = false
	var extra := ""
	var diff_stat := str(data.get("git_diff_stat", "")).strip_edges()
	if diff_stat != "":
		extra = "\n" + diff_stat
	_sync_status = message + extra
	_sync_status_accent = Palette.REPAIR if ok else Palette.CAR_STRIPE_ALT
	_refresh_header_badge()
	if _screen == SCREEN_SYNC or _screen == SCREEN_HUB:
		_rebuild_body()
	else:
		_refresh_param_widgets()


func open(in_run: bool, target_screen: String = "") -> void:
	DevTuning.ensure_init()
	SmokeMixtures.ensure_init()
	_in_run = in_run
	_drive_btn.text = "RESUME" if in_run else "DRIVE"
	var next := target_screen if target_screen != "" else _last_subscreen
	if next == "":
		next = SCREEN_HUB
	navigate(next)


func navigate(screen_id: String) -> void:
	_screen = screen_id
	_last_subscreen = screen_id
	_only_modified = false
	_rebuild_body()
	if _scroll != null:
		_scroll.scroll_vertical = 0


func handle_back() -> bool:
	if _screen != SCREEN_HUB:
		navigate(SCREEN_HUB)
		return true
	return false


func refresh() -> void:
	if visible:
		_rebuild_body()


func _refresh_header_badge() -> void:
	var mod_params := DevTuning.modified_params().size()
	var mod_mixes := SmokeMixtures.modified_mixes().size()
	var parts: Array[String] = []
	if mod_params > 0:
		parts.append("%d PARAM%s" % [mod_params, "" if mod_params == 1 else "S"])
	if mod_mixes > 0:
		parts.append("%d MIX%s" % [mod_mixes, "" if mod_mixes == 1 else "ES"])
	_badge_lbl.text = ("· " + " + ".join(parts) + " MODIFIED") if not parts.is_empty() else ""


func _rebuild_body() -> void:
	_param_widgets.clear()
	_sync_buttons.clear()
	_url_edit = null
	_sync_status_lbl = null
	for child in _body.get_children():
		child.queue_free()

	var is_param_screen := _screen in DevTuning.SECTION_ORDER
	_hub_btn.visible = _screen != SCREEN_HUB
	_filter_btn.visible = is_param_screen
	_reset_sec_btn.visible = is_param_screen
	_filter_btn.text = "MODIFIED" if _only_modified else "ALL"
	_refresh_header_badge()

	if _screen == SCREEN_HUB:
		_title_lbl.text = "DEV MODE"
		_title_lbl.add_theme_color_override("font_color", Palette.NITRO_CYAN)
		_build_hub()
	elif _screen == SCREEN_SYNC:
		_title_lbl.text = "SYNC & EXPORT"
		_title_lbl.add_theme_color_override("font_color", Palette.NITRO_CYAN)
		_build_sync_screen()
	elif is_param_screen:
		var meta: Dictionary = DevTuning.SECTION_META[_screen]
		_title_lbl.text = str(meta["title"])
		_title_lbl.add_theme_color_override("font_color", meta["accent"])
		_build_param_screen(_screen, meta["accent"])


func _build_hub() -> void:
	var sub := Label.new()
	sub.text = "Live-tune physics, smoke, camera, enemies, pickups, or launch studios. All edits apply immediately and save locally; export over Tailscale to commit."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", MUTED)
	_body.add_child(sub)

	var cap1 := _section_caption("PARAMETER TUNING", Palette.SCRAP)
	_body.add_child(cap1)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_body.add_child(grid)

	for sec_id in DevTuning.SECTION_ORDER:
		var meta: Dictionary = DevTuning.SECTION_META[sec_id]
		var total := DevTuning.params_in_section(sec_id).size()
		var mods := DevTuning.modified_params(sec_id).size()
		var tag := "%d params · %d modified" % [total, mods] if mods > 0 else "%d params" % total
		grid.add_child(_hub_card(
			str(meta["title"]),
			str(meta["subtitle"]),
			tag,
			meta["accent"],
			func() -> void: navigate(sec_id),
		))

	var cap2 := _section_caption("STUDIOS, DEBUG & EXPORT", Palette.NITRO_CYAN)
	_body.add_child(cap2)

	var tools_grid := GridContainer.new()
	tools_grid.columns = 2
	tools_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools_grid.add_theme_constant_override("h_separation", 10)
	tools_grid.add_theme_constant_override("v_separation", 10)
	_body.add_child(tools_grid)

	var mix_mods := SmokeMixtures.modified_mixes().size()
	var creator_tag := "%d modified mixes" % mix_mods if mix_mods > 0 else "3D mobile studio"
	tools_grid.add_child(_hub_card(
		"SMOKE CREATOR",
		"Design compound smoke colors, buoyancy, ambient FX & combat stats in 3D",
		creator_tag,
		Palette.NITRO_CYAN,
		func() -> void: smoke_creator_requested.emit(),
	))

	var debug_desc := "Fast-forward clock, summon War Train, and adjust upgrade levels" if _in_run else "Available while paused in a run (clock, War Train, upgrades)"
	var debug_card := _hub_card(
		"RUN DEBUG",
		debug_desc,
		"In-run tools" if _in_run else "Start a run first",
		Palette.CAR_STRIPE_ALT,
		func() -> void:
			if _in_run:
				run_debug_requested.emit(),
	)
	if not _in_run:
		debug_card.modulate.a = 0.55
	tools_grid.add_child(debug_card)

	var total_mods := DevTuning.modified_params().size() + mix_mods
	var sync_tag := "%d pending changes" % total_mods if total_mods > 0 else "Tailscale HTTPS"
	tools_grid.add_child(_hub_card(
		"SYNC & EXPORT",
		"Push/pull dev_tuning.json & smoke mixes to your dev Mac over Tailscale",
		sync_tag,
		Palette.REPAIR,
		func() -> void: navigate(SCREEN_SYNC),
	))


func _hub_card(title: String, desc: String, tag: String, accent: Color, on_press: Callable) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 86.0)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := _card_style(BG_CARD, accent, 4)
	var st_h := _card_style(BG_CARD_HOVER, accent, 4)
	var st_p := _card_style(BG_CARD_HOVER.lightened(0.08), accent, 4)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st_h)
	btn.add_theme_stylebox_override("pressed", st_p)
	btn.pressed.connect(on_press)
	panel.add_child(btn)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(pad)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	pad.add_child(col)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)

	var lbl := Label.new()
	lbl.text = title
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", accent)
	head.add_child(lbl)

	var chev := Label.new()
	chev.text = "›"
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chev.add_theme_font_size_override("font_size", 18)
	chev.add_theme_color_override("font_color", accent)
	head.add_child(chev)

	var d := Label.new()
	d.text = desc
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", 11)
	d.add_theme_color_override("font_color", Palette.PAPER)
	col.add_child(d)

	var t := Label.new()
	t.text = tag.to_upper()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_size_override("font_size", 10)
	t.add_theme_color_override("font_color", MUTED)
	col.add_child(t)

	return panel


func _build_param_screen(section: String, accent: Color) -> void:
	var params := DevTuning.params_in_section(section)
	var open_group := _open_group()
	if open_group != "":
		_body.add_child(_make_group_tabs(section, open_group, accent))
	var shown := 0
	var current_group := ""
	for p in params:
		if _only_modified and not p.is_modified():
			continue
		if open_group != "" and p.group != open_group:
			continue
		if p.group != current_group:
			current_group = p.group
			_body.add_child(_section_caption(current_group, accent))
		_body.add_child(_make_param_row(p, accent))
		shown += 1

	if shown == 0:
		var empty := Label.new()
		empty.text = "No modified parameters in this section. Tap ALL to view every parameter."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 13)
		empty.add_theme_color_override("font_color", MUTED)
		_body.add_child(empty)


func _open_group() -> String:
	if _only_modified or _screen not in DevTuning.SECTION_ORDER:
		return ""
	var groups := DevTuning.groups_in_section(_screen)
	if groups.size() <= MAX_GROUPS_WITHOUT_TABS:
		return ""
	return _group_by_screen.get(_screen, groups[0])


func _make_group_tabs(section: String, open_group: String, accent: Color) -> HFlowContainer:
	var modified_groups := {}
	for p in DevTuning.modified_params(section):
		modified_groups[p.group] = true
	var tabs := HFlowContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	for group in DevTuning.groups_in_section(section):
		var is_open := group == open_group
		var caption := group + " •" if modified_groups.has(group) else group
		var tab := _pill(caption, accent if is_open else BG_CTRL, Palette.INK if is_open else Palette.PAPER, Vector2(0.0, 38.0))
		tab.mouse_filter = Control.MOUSE_FILTER_PASS
		tab.pressed.connect(func() -> void:
			_group_by_screen[section] = group
			_rebuild_body()
			_scroll.scroll_vertical = 0
		)
		tabs.add_child(tab)
	return tabs


func _make_param_row(p: DevTuning.ParamDef, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := _card_style(BG_CARD, accent if p.is_modified() else BORDER_SOFT, 3)
	st.content_margin_left = 12
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", st)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 5)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(col)

	var top := HBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)

	var lbl := Label.new()
	lbl.text = p.label
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Palette.PAPER)
	top.add_child(lbl)

	var mod_lbl := Label.new()
	mod_lbl.text = "MOD"
	mod_lbl.visible = p.is_modified()
	mod_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mod_lbl.add_theme_font_size_override("font_size", 10)
	mod_lbl.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	top.add_child(mod_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)

	var val_lbl := Label.new()
	val_lbl.text = p.format_value()
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_lbl.add_theme_font_size_override("font_size", 14)
	val_lbl.add_theme_color_override("font_color", Palette.NITRO_CYAN if p.is_modified() else Palette.SCRAP)
	top.add_child(val_lbl)

	var desc := Label.new()
	desc.text = "%s  (default: %s)" % [p.desc, p.format_value(p.default_val)]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", MUTED)
	col.add_child(desc)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("separation", 6)
	col.add_child(ctrl_row)

	var minus_btn := _pill("−", BG_CTRL, Palette.PAPER, Vector2(40.0, 34.0))
	minus_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	ctrl_row.add_child(minus_btn)

	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 28.0
	slider.min_value = p.min_val
	slider.max_value = p.max_val
	slider.step = p.step
	slider.value = p.value
	slider.scrollable = false
	var s_bg := StyleBoxFlat.new()
	s_bg.bg_color = Palette.INK
	s_bg.set_corner_radius_all(4)
	s_bg.content_margin_top = 4
	s_bg.content_margin_bottom = 4
	var s_fill := StyleBoxFlat.new()
	s_fill.bg_color = accent
	s_fill.set_corner_radius_all(4)
	s_fill.content_margin_top = 4
	s_fill.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", s_bg)
	slider.add_theme_stylebox_override("grabber_area", s_fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", s_fill)
	ctrl_row.add_child(slider)

	var plus_btn := _pill("+", BG_CTRL, Palette.PAPER, Vector2(40.0, 34.0))
	plus_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	ctrl_row.add_child(plus_btn)

	var reset_btn := _pill("↺", Color("#4e2d20"), Palette.PAPER, Vector2(40.0, 34.0))
	reset_btn.theme_type_variation = &"BackButton"
	reset_btn.disabled = not p.is_modified()
	reset_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	ctrl_row.add_child(reset_btn)

	var apply_val := func(new_val: float) -> void:
		DevTuning.set_value(p.id, new_val, true)
		_update_single_widget(p.id, accent)
		_refresh_header_badge()
		tuning_changed.emit()

	slider.value_changed.connect(func(v: float) -> void:
		if not _syncing_ui:
			apply_val.call(v)
	)
	minus_btn.pressed.connect(func() -> void:
		apply_val.call(snappedf(p.value - p.step, p.step))
	)
	plus_btn.pressed.connect(func() -> void:
		apply_val.call(snappedf(p.value + p.step, p.step))
	)
	reset_btn.pressed.connect(func() -> void:
		DevTuning.reset_param(p.id, true)
		_update_single_widget(p.id, accent)
		_refresh_header_badge()
		tuning_changed.emit()
	)

	_param_widgets[p.id] = {
		"panel": panel,
		"slider": slider,
		"val_lbl": val_lbl,
		"mod_lbl": mod_lbl,
		"reset_btn": reset_btn,
		"accent": accent,
	}
	return panel


func _update_single_widget(id: String, accent: Color) -> void:
	if not _param_widgets.has(id):
		return
	var p := DevTuning.find(id)
	if p == null:
		return
	var w: Dictionary = _param_widgets[id]
	var mod := p.is_modified()
	_syncing_ui = true
	(w["slider"] as HSlider).value = p.value
	_syncing_ui = false
	var val_lbl: Label = w["val_lbl"]
	val_lbl.text = p.format_value()
	val_lbl.add_theme_color_override("font_color", Palette.NITRO_CYAN if mod else Palette.SCRAP)
	(w["mod_lbl"] as Label).visible = mod
	(w["reset_btn"] as Button).disabled = not mod
	var panel: PanelContainer = w["panel"]
	var st := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if st != null:
		st.border_color = accent if mod else BORDER_SOFT


func _refresh_param_widgets() -> void:
	for id: String in _param_widgets.keys():
		var w: Dictionary = _param_widgets[id]
		_update_single_widget(id, w["accent"])


func _on_reset_section() -> void:
	if _screen in DevTuning.SECTION_ORDER:
		DevTuning.reset_section(_screen, true, _open_group())
		_rebuild_body()
		tuning_changed.emit()


func _build_sync_screen() -> void:
	var intro := Label.new()
	intro.text = "Export your mobile tuning & Smoke Creator overrides over Tailscale HTTPS directly into godot-proto/data/ on your dev machine for git commit."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 12)
	intro.add_theme_color_override("font_color", MUTED)
	_body.add_child(intro)

	# --- Endpoint card ---
	var ep_panel := PanelContainer.new()
	ep_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ep_panel.add_theme_stylebox_override("panel", _card_style(BG_CARD, Palette.NITRO_CYAN, 4))
	_body.add_child(ep_panel)

	var ep_col := VBoxContainer.new()
	ep_col.add_theme_constant_override("separation", 8)
	ep_panel.add_child(ep_col)

	ep_col.add_child(_section_caption("TAILSCALE DEV SERVER URL", Palette.NITRO_CYAN))

	var url_row := HBoxContainer.new()
	url_row.add_theme_constant_override("separation", 8)
	ep_col.add_child(url_row)

	_url_edit = LineEdit.new()
	_url_edit.text = _sync_url
	_url_edit.placeholder_text = DevSyncClient.DEFAULT_URL
	_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_edit.custom_minimum_size.y = 40.0
	_url_edit.add_theme_font_size_override("font_size", 13)
	var le_st := StyleBoxFlat.new()
	le_st.bg_color = Palette.INK
	le_st.border_color = BORDER_SOFT
	le_st.set_border_width_all(1)
	le_st.set_corner_radius_all(6)
	le_st.content_margin_left = 10
	le_st.content_margin_right = 10
	_url_edit.add_theme_stylebox_override("normal", le_st)
	var le_foc: StyleBoxFlat = le_st.duplicate()
	le_foc.border_color = Palette.NITRO_CYAN
	_url_edit.add_theme_stylebox_override("focus", le_foc)
	_url_edit.text_submitted.connect(func(_t: String) -> void:
		_sync_url = _url_edit.text.strip_edges()
		_url_edit.release_focus()
	)
	url_row.add_child(_url_edit)

	var test_btn := _pill("TEST", Color("#213f47"), Palette.NITRO_CYAN, Vector2(84.0, 40.0))
	test_btn.pressed.connect(func() -> void:
		_sync_url = _url_edit.text.strip_edges()
		sync_test_requested.emit(_sync_url)
	)
	url_row.add_child(test_btn)
	_sync_buttons.append(test_btn)

	# --- Action buttons ---
	var actions := HBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 10)
	ep_col.add_child(actions)

	var push_btn := _pill("PUSH TO DEV MAC", Palette.SCRAP, Palette.INK, Vector2(0.0, 48.0))
	push_btn.theme_type_variation = &"CtaButton"
	push_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	push_btn.add_theme_font_size_override("font_size", 14)
	push_btn.pressed.connect(func() -> void:
		_sync_url = _url_edit.text.strip_edges()
		sync_push_requested.emit(_sync_url)
	)
	actions.add_child(push_btn)
	_sync_buttons.append(push_btn)

	var pull_btn := _pill("PULL FROM DEV MAC", Color("#1f4550"), Palette.NITRO_CYAN, Vector2(0.0, 48.0))
	pull_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pull_btn.add_theme_font_size_override("font_size", 13)
	pull_btn.pressed.connect(func() -> void:
		_sync_url = _url_edit.text.strip_edges()
		sync_pull_requested.emit(_sync_url)
	)
	actions.add_child(pull_btn)
	_sync_buttons.append(pull_btn)

	_sync_status_lbl = Label.new()
	_sync_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sync_status_lbl.add_theme_font_size_override("font_size", 12)
	ep_col.add_child(_sync_status_lbl)
	_refresh_sync_ui()

	# --- Pending changes summary ---
	var diff_panel := PanelContainer.new()
	diff_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_panel.add_theme_stylebox_override("panel", _card_style(BG_CARD, Palette.SCRAP, 4))
	_body.add_child(diff_panel)

	var diff_col := VBoxContainer.new()
	diff_col.add_theme_constant_override("separation", 6)
	diff_panel.add_child(diff_col)

	var mod_params := DevTuning.modified_params()
	var mod_mixes := SmokeMixtures.modified_mixes()
	diff_col.add_child(_section_caption(
		"LOCAL CHANGES (%d PARAMS · %d SMOKE MIXES)" % [mod_params.size(), mod_mixes.size()],
		Palette.SCRAP,
	))

	if mod_params.is_empty() and mod_mixes.is_empty():
		var none := Label.new()
		none.text = "Matches the committed repo baseline. You can still push or pull at any time."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.add_theme_font_size_override("font_size", 11)
		none.add_theme_color_override("font_color", MUTED)
		diff_col.add_child(none)
	else:
		var lines: Array[String] = []
		for p in mod_params:
			lines.append("• %s: %s → %s" % [p.label, p.format_value(p.default_val), p.format_value()])
		for m in mod_mixes:
			lines.append("• Smoke Mix: %s" % m.name)
		var list_lbl := Label.new()
		list_lbl.text = "\n".join(lines)
		list_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_lbl.add_theme_font_size_override("font_size", 11)
		list_lbl.add_theme_color_override("font_color", Palette.PAPER)
		diff_col.add_child(list_lbl)

	var reset_row := HBoxContainer.new()
	reset_row.add_theme_constant_override("separation", 10)
	_body.add_child(reset_row)

	var reset_all_btn := _pill("RESET ALL TUNING PARAMS", Color("#5a241d"), Palette.PAPER, Vector2(0.0, 42.0))
	reset_all_btn.theme_type_variation = &"BackButton"
	reset_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_all_btn.disabled = mod_params.is_empty()
	reset_all_btn.pressed.connect(func() -> void:
		DevTuning.reset_all(true)
		tuning_changed.emit()
		_rebuild_body()
	)
	reset_row.add_child(reset_all_btn)

	var reset_mix_btn := _pill("RESET ALL SMOKE MIXES", Color("#5a241d"), Palette.PAPER, Vector2(0.0, 42.0))
	reset_mix_btn.theme_type_variation = &"BackButton"
	reset_mix_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_mix_btn.disabled = mod_mixes.is_empty()
	reset_mix_btn.pressed.connect(func() -> void:
		SmokeMixtures.reset_all_overrides(true)
		tuning_changed.emit()
		_rebuild_body()
	)
	reset_row.add_child(reset_mix_btn)


func _refresh_sync_ui() -> void:
	for btn in _sync_buttons:
		if is_instance_valid(btn):
			btn.disabled = _sync_busy
	if _sync_status_lbl != null and is_instance_valid(_sync_status_lbl):
		_sync_status_lbl.text = _sync_status
		_sync_status_lbl.add_theme_color_override("font_color", _sync_status_accent)


func _section_caption(text: String, accent: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", accent)
	return lbl


func _card_style(bg: Color, border: Color, left_w: int = 3) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.border_width_left = left_w
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.set_corner_radius_all(8)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	return st


func _pill(caption: String, bg: Color, fg: Color, min_sz: Vector2) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = min_sz
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(fg, 0.4))
	var norm := StyleBoxFlat.new()
	norm.bg_color = bg
	norm.set_corner_radius_all(8)
	norm.content_margin_left = 10
	norm.content_margin_right = 10
	norm.content_margin_top = 6
	norm.content_margin_bottom = 6
	var hov: StyleBoxFlat = norm.duplicate()
	hov.bg_color = bg.lightened(0.12)
	var prs: StyleBoxFlat = norm.duplicate()
	prs.bg_color = bg.darkened(0.12)
	var dis: StyleBoxFlat = norm.duplicate()
	dis.bg_color = Color(bg, 0.45)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("disabled", dis)
	return btn
