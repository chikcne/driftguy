class_name KnowledgeScreen
extends ColorRect

# The Knowledge shop, opened from the title: the eight chassis stats bought
# for good with Knowledge, each tier a fifth of a chassis tier.

signal closed

var _profile: Profile
var _balance: Label
var _shop: StatShop
var _back_btn: Button


func _init() -> void:
	var body := RunUi.fill_screen(self)
	var bar := RunUi.title_bar("KNOWLEDGE")
	body.add_child(bar)
	_balance = RunUi.heading("", 22)
	_balance.add_theme_color_override("font_color", Palette.NITRO_CYAN)
	_balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_balance)
	_back_btn = RunUi.back_button()
	_back_btn.pressed.connect(close)
	bar.add_child(_back_btn)

	body.add_child(RunUi.note(
		"What each driver learns is taught to the next. When a run ends, every %d upgrade points its outposts paid become 1 Knowledge. A run that never reaches an outpost counts its levels at half. "
		% RunState.POINTS_PER_KNOWLEDGE
		+ "A tier here is a fifth of a chassis tier, and it is kept for good."
	))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	_shop = StatShop.new(StatShop.MODE_KNOWLEDGE)
	_shop.bought.connect(func(_stat_id: String) -> void: _show_balance())
	scroll.add_child(_shop)


func open(profile: Profile) -> void:
	_profile = profile
	_shop.show_for(null, profile)
	_show_balance()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func default_focus() -> Control:
	var buy := _shop.first_affordable()
	return buy if buy != null else _back_btn


func _show_balance() -> void:
	_balance.text = "%d TO SPEND" % _profile.knowledge


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
