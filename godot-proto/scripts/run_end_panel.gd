class_name RunEndPanel
extends PanelContainer

# The card on the game-over screen that says what a finished run earned: the
# upgrade points its outposts paid, and the Knowledge they became.

const HEADINGS := {
	RunState.END_DIED: ["THE WASTELAND TAKES ITS DUE", "WRECKED"],
	RunState.END_ABANDONED: ["THE DRIVER WALKS AWAY", "RUN ABANDONED"],
	RunState.END_WON: ["THE ROAD ENDS HERE", "HELL IS BEATEN"],
}

var _grid: GridContainer
var _total: Label
var _hint: Label


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = RunUi.PANEL_COLOR
	style.border_width_top = 3
	style.border_color = Palette.NITRO_CYAN
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12.0)
	add_theme_stylebox_override("panel", style)
	custom_minimum_size = Vector2(320.0, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	box.add_child(RunUi.note("THIS RUN · KNOWLEDGE", 11, Palette.NITRO_CYAN))
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 3)
	box.add_child(_grid)
	_total = RunUi.heading("", 20)
	_total.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	box.add_child(_total)
	_hint = RunUi.note("This run never reached an outpost, so its levels count for half.", 10)
	box.add_child(_hint)


# The eyebrow and heading for how a run ended.
static func heading_for(result: Dictionary) -> Array:
	return HEADINGS.get(result.get("reason", RunState.END_DIED), HEADINGS[RunState.END_DIED])


# `result` is what RunState.finish() returned.
func show_result(result: Dictionary) -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_add_row("Rounds completed", str(int(result.get("rounds", 0))))
	_add_row("Reached", RunUi.biome_title(int(result.get("furthest_biome", 0))))
	var earned := int(result.get("points_earned", 0))
	_add_row("Upgrade points paid by outposts", str(earned))
	if int(result.get("lost_points", 0)) > 0:
		_add_row("First round, at half pay", str(int(result["lost_points"])))
	if int(result.get("points_granted", 0)) > 0:
		_add_row("Starting grant (does not count)", str(int(result["points_granted"])))
	_add_row("Knowledge, at %d points each" % RunState.POINTS_PER_KNOWLEDGE, "+%d" % int(result.get("knowledge_from_points", 0)))
	if int(result.get("win_bonus", 0)) > 0:
		_add_row("Final boss beaten", "+%d" % int(result["win_bonus"]))
	if int(result.get("nemesis_knowledge", 0)) > 0:
		_add_row("Hell's nemesis killed", "+%d" % int(result["nemesis_knowledge"]))
	_total.text = "+%d KNOWLEDGE · %d TO SPEND" % [int(result.get("knowledge", 0)), int(result.get("knowledge_total", 0))]
	_hint.visible = earned == 0


func _add_row(label: String, value: String) -> void:
	var key := RunUi.note(label, 12)
	key.autowrap_mode = TextServer.AUTOWRAP_OFF
	_grid.add_child(key)
	var val := RunUi.note(value, 12, Palette.PAPER)
	val.autowrap_mode = TextServer.AUTOWRAP_OFF
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(val)
