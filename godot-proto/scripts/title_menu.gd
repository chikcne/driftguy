class_name TitleMenu
extends HBoxContainer

# The title screen's three ways in: Continue (when a run is saved), New Run
# and Knowledge. GameHud places it; RunMenus listens to it.

signal continue_pressed
signal new_run_pressed
signal knowledge_pressed

var _continue_btn: Button
var _new_run_btn: Button
var _knowledge_btn: Button
var _pulse := 0.0


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 14)
	_continue_btn = RunUi.cta("CONTINUE")
	_continue_btn.pressed.connect(func() -> void: continue_pressed.emit())
	add_child(_continue_btn)
	_new_run_btn = RunUi.cta("NEW RUN")
	_new_run_btn.pressed.connect(func() -> void: new_run_pressed.emit())
	add_child(_new_run_btn)
	_knowledge_btn = RunUi.pill("KNOWLEDGE", Color("#1f4550"), Palette.NITRO_CYAN, 15)
	_knowledge_btn.custom_minimum_size = Vector2(150.0, 52.0)
	_knowledge_btn.pressed.connect(func() -> void: knowledge_pressed.emit())
	add_child(_knowledge_btn)
	for btn: Button in [_continue_btn, _new_run_btn, _knowledge_btn]:
		btn.mouse_filter = Control.MOUSE_FILTER_PASS # the title scrolls under a dragging thumb
	show_state(null, null)


# `saved` is the run Continue would resume, or null.
func show_state(saved: RunState, profile: Profile) -> void:
	_continue_btn.visible = saved != null
	if saved != null:
		_continue_btn.text = "CONTINUE · %s, ROUND %d" % [
			RunUi.biome_title(saved.biome_index()).to_upper(),
			saved.rounds_completed + 1,
		]
	var unspent := profile.knowledge if profile != null else 0
	_knowledge_btn.text = "KNOWLEDGE · %d" % unspent if unspent > 0 else "KNOWLEDGE"


# The button keyboard and gamepad start on.
func default_button() -> Button:
	return _continue_btn if _continue_btn.visible else _new_run_btn


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_pulse += delta
	var beat := 1.0 + 0.025 * sin(_pulse * 4.0)
	var lead := default_button()
	lead.pivot_offset = lead.size * 0.5
	lead.scale = Vector2(beat, beat)
	var other := _new_run_btn if lead == _continue_btn else _continue_btn
	other.scale = Vector2.ONE
