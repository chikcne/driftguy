class_name RunMenus
extends Node

# Owns the screens of the run spine and wires them to the HUD: the title's
# Continue / New Run / Knowledge, the outpost picker, the Knowledge shop, the
# outpost screen with its stand-in, and the playing HUD's navigation. main.gd
# decides what happens; this decides what is on screen.
#
# It also keeps keyboard and gamepad focus on whichever of those screens is
# in front. Nothing is focused until a key or pad is used, so touch players
# never see a focus ring.

signal continue_requested
signal new_run_requested(outpost_id: String)
signal drive_on_requested

var _hud: GameHud
var _profile: Profile
var _picker: OutpostPicker
var _knowledge: KnowledgeScreen
var _outpost: OutpostScreen
var _fallback: OutpostFallback
var _nav: NavHud
var last_visit := {} # the visit the outpost screen was last opened with


func setup(hud: GameHud, profile: Profile) -> void:
	_hud = hud
	_profile = profile
	RunUi.map_gamepad_buttons()

	_nav = NavHud.new()
	_nav.name = "NavHud"
	hud.add_hud_widget(_nav)

	_outpost = OutpostScreen.new()
	_outpost.name = "OutpostScreen"
	_outpost.set_anchors_preset(Control.PRESET_FULL_RECT)
	_outpost.visible = false
	_outpost.drive_on_pressed.connect(func() -> void: drive_on_requested.emit())
	hud.add_screen(_outpost)

	_fallback = OutpostFallback.new()
	_fallback.name = "OutpostFallback"
	_fallback.drive_on_pressed.connect(func() -> void: drive_on_requested.emit())
	hud.add_screen(_fallback)

	_picker = OutpostPicker.new()
	_picker.name = "OutpostPicker"
	_picker.picked.connect(func(outpost_id: String) -> void: new_run_requested.emit(outpost_id))
	hud.add_screen(_picker)

	_knowledge = KnowledgeScreen.new()
	_knowledge.name = "KnowledgeScreen"
	_knowledge.closed.connect(show_title)
	hud.add_screen(_knowledge)

	hud.title_menu.continue_pressed.connect(func() -> void: continue_requested.emit())
	hud.title_menu.new_run_pressed.connect(func() -> void: _picker.open(_profile, RunState.load_saved()))
	hud.title_menu.knowledge_pressed.connect(func() -> void: _knowledge.open(_profile))
	show_title()


# Brings the title's buttons up to date: whether a run is saved, and how much
# Knowledge there is to spend.
func show_title() -> void:
	_hud.title_menu.show_state(RunState.load_saved(), _profile)


# Follows main.gd's phase. The navigation readouts belong to a round under
# way, and would show through the game-over screen.
func show_phase(phase: int) -> void:
	_nav.visible = phase in [GamePhase.PLAYING, GamePhase.LEVELUP, GamePhase.PAUSED]
	if phase == GamePhase.TITLE:
		show_title()
	elif phase == GamePhase.OUTPOST or phase == GamePhase.GAMEOVER:
		_nav.clear_announcement()


# Closes the picker and the Knowledge shop, as a run begins.
func close_title_screens() -> void:
	_picker.visible = false
	_knowledge.visible = false


# Opens the outpost screen for a visit (see OutpostScreen.open). Until that
# screen draws something of its own, the stand-in is shown over it.
func open_outpost(run: RunState, visit: Dictionary) -> void:
	close_title_screens()
	last_visit = visit
	_outpost.open(run, _profile, visit)
	if _outpost.get_child_count() == 0:
		_fallback.open(run, _profile, visit)


func close_outpost() -> void:
	_outpost.close()
	_fallback.close()


func show_route(car: CarBody, camera: Camera3D) -> void:
	_nav.show_route(car, camera)


# A line across the top of the playing HUD for a few seconds.
func announce(text: String) -> void:
	_nav.announce(text)


# What killing a nemesis was worth (RunState.claim_nemesis), as that line.
static func nemesis_words(reward: Dictionary) -> String:
	var parts: Array[String] = ["NEMESIS DOWN", "+%d POINTS AT THE NEXT OUTPOST" % int(reward.get("points", 0))]
	if int(reward.get("knowledge", 0)) > 0:
		parts.append("+%d KNOWLEDGE" % int(reward["knowledge"]))
	var unlocked: Array = reward.get("unlocked", [])
	if not unlocked.is_empty():
		parts.append("%s OUTPOSTS UNLOCKED" % RunUi.biome_title(Route.outpost_biome(unlocked[0])).to_upper())
	return " · ".join(parts)


# The Debug Menu's row for starting a run at any of the 15 outposts, locked
# or not, and for ending the round under way at the next one.
static func make_debug_outposts_row(on_start: Callable, on_park: Callable) -> PanelContainer:
	var row := RunUi.panel(Palette.NITRO_CYAN)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(box)
	box.add_child(RunUi.note("RUN", 12, Palette.PAPER))
	box.add_child(RunUi.note(
		"Start a new run at any outpost, with that outpost's starting grant. The run under way is dropped and pays nothing. "
		+ "Park Now ends the round at the next path outpost, as driving into it would; in Hell, which has none, it wins the run.",
		10,
	))
	var choices := HFlowContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("h_separation", 5)
	choices.add_theme_constant_override("v_separation", 5)
	choices.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(choices)
	var park := GameHud._make_pill_button("PARK NOW", Palette.SCRAP, Palette.INK)
	park.custom_minimum_size = Vector2(96.0, 34.0)
	park.mouse_filter = Control.MOUSE_FILTER_PASS
	park.pressed.connect(on_park)
	choices.add_child(park)
	for outpost_id in Route.all_outpost_ids():
		var label := "%s %s" % [RunUi.biome_title(Route.outpost_biome(outpost_id)), RunUi.kind_title(outpost_id).to_lower()]
		var btn := GameHud._make_pill_button(label, Palette.NITRO_CYAN, Palette.INK)
		btn.custom_minimum_size = Vector2(96.0, 34.0)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.pressed.connect(on_start.bind(outpost_id))
		choices.add_child(btn)
	return row


# --- Keyboard and gamepad focus ---

# The screen in front, as the control that holds its buttons, and the button
# to start on. Both are null when the screen in front looks after itself.
func _focus_scope() -> Array:
	if _hud.is_overlay_open():
		return [null, null]
	if _picker.visible:
		return [_picker, _picker.default_focus()]
	if _knowledge.visible:
		return [_knowledge, _knowledge.default_focus()]
	if _fallback.visible:
		return [_fallback, _fallback.default_focus()]
	return _hud.focus_scope()


func _input(event: InputEvent) -> void:
	if _hud == null or not RunUi.is_menu_input(event):
		return
	var scope: Array = _focus_scope()
	var root: Control = scope[0]
	var start: Control = scope[1]
	if root == null or start == null:
		return
	var held := get_viewport().gui_get_focus_owner()
	if held != null and root.is_ancestor_of(held):
		return
	start.grab_focus()
	# Moving onto the screen is all a direction does the first time. Accept
	# goes through, and presses the button just focused.
	if not event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _hud == null:
		return
	# A button left focused under a screen that has since opened over it
	# would still answer Enter.
	var held := get_viewport().gui_get_focus_owner()
	if held == null or held is LineEdit:
		return
	var root: Control = _focus_scope()[0]
	if root == null or not root.is_ancestor_of(held):
		if _is_ours(held):
			held.release_focus()


func _is_ours(control: Control) -> bool:
	for root: Control in [_picker, _knowledge, _fallback, _hud.title_menu]:
		if root.is_ancestor_of(control):
			return true
	return _hud.owns_focus_of(control)
