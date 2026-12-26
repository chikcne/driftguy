class_name StatShop
extends GridContainer

# The eight chassis stats as rows to buy from: with upgrade points for the
# run (the stand-in outpost screen), or with Knowledge for good (the Knowledge
# screen). Each row shows the tiers owned, what the car gets now and what the
# next tier would make it.

signal bought(stat_id: String)

const MODE_CHASSIS := 0
const MODE_KNOWLEDGE := 1
const PIP_ON := Color("#f2b84b")
const PIP_OFF := Color(1.0, 1.0, 1.0, 0.16)

var _mode := MODE_KNOWLEDGE
var _run: RunState
var _profile: Profile
var _rows := {} # stat id -> {"pips": Array[ColorRect], "gain": Label, "buy": Button}


func _init(mode: int = MODE_KNOWLEDGE) -> void:
	_mode = mode
	columns = 2
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 8)
	for stat: Dictionary in Chassis.STATS:
		add_child(_make_row(stat))


# `run` may be null on the Knowledge screen, where no run is under way.
func show_for(run: RunState, profile: Profile) -> void:
	_run = run
	_profile = profile
	refresh()


func refresh() -> void:
	if _profile == null:
		return
	for stat_id: String in _rows:
		var row: Dictionary = _rows[stat_id]
		var chassis_tier := _run.chassis_tier(stat_id) if _run != null else 0
		var knowledge_tier := _profile.knowledge_tier(stat_id)
		var owned := chassis_tier if _mode == MODE_CHASSIS else knowledge_tier
		var cost := _cost(stat_id)
		var pips: Array = row["pips"]
		for i in pips.size():
			(pips[i] as ColorRect).color = PIP_ON if i < owned else PIP_OFF
		var now := Chassis.gain_text(stat_id, chassis_tier, knowledge_tier)
		var gain: Label = row["gain"]
		var buy: Button = row["buy"]
		if cost < 0:
			gain.text = now
			buy.text = "MAX"
			buy.disabled = true
		else:
			var next := Chassis.gain_text(
				stat_id,
				chassis_tier + (1 if _mode == MODE_CHASSIS else 0),
				knowledge_tier + (1 if _mode == MODE_KNOWLEDGE else 0),
			)
			gain.text = "%s  >  %s" % [now.get_slice(" ", 0), next]
			buy.text = "%s · %d" % ["FIT" if _mode == MODE_CHASSIS else "LEARN", cost]
			buy.disabled = cost > _funds()
		if _mode == MODE_CHASSIS:
			if cost < 0 or cost > _funds():
				buy.theme_type_variation = &"GarageLockedButton"
			elif owned >= Chassis.MAX_TIER - 1:
				buy.theme_type_variation = &"GarageMaxButton"
			else:
				buy.theme_type_variation = &"GarageSpendButton"
		# A button that cannot be pressed stays reachable, so the grid keeps
		# its shape under keyboard and gamepad.


# The first row's button that can be bought, or null when nothing can.
func first_affordable() -> Button:
	for stat_id: String in _rows:
		var buy: Button = _rows[stat_id]["buy"]
		if not buy.disabled:
			return buy
	return null


func _funds() -> int:
	if _mode == MODE_CHASSIS:
		return _run.points_available() if _run != null else 0
	return _profile.knowledge


func _cost(stat_id: String) -> int:
	if _mode == MODE_CHASSIS:
		return _run.chassis_cost(stat_id) if _run != null else -1
	return _profile.knowledge_cost(stat_id)


func _buy(stat_id: String) -> void:
	var done := false
	if _mode == MODE_CHASSIS:
		done = _run != null and _run.buy_chassis(stat_id)
	else:
		done = _profile != null and _profile.buy_knowledge(stat_id)
	if done:
		refresh()
		bought.emit(stat_id)


func _make_row(stat: Dictionary) -> PanelContainer:
	var stat_id: String = stat["id"]
	var row := RunUi.panel(Palette.NITRO_CYAN if _mode == MODE_KNOWLEDGE else Palette.SCRAP)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 1)
	line.add_child(text)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	text.add_child(head)
	var title := RunUi.note(String(stat["title"]).to_upper(), 13, Palette.PAPER)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(title)
	var pips: Array[ColorRect] = []
	var pip_row := HBoxContainer.new()
	pip_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_row.add_theme_constant_override("separation", 3)
	head.add_child(pip_row)
	for i in Chassis.MAX_TIER:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(14.0, 6.0)
		pip.color = PIP_OFF
		pip_row.add_child(pip)
		pips.append(pip)
	var gain := RunUi.note("", 12, Palette.SCRAP)
	gain.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.add_child(gain)
	text.add_child(RunUi.note(String(stat["blurb"]), 10))

	var buy := RunUi.pill("", Palette.SCRAP, Palette.INK)
	buy.custom_minimum_size = Vector2(112.0, 46.0)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(func() -> void: _buy(stat_id))
	line.add_child(buy)

	_rows[stat_id] = {"pips": pips, "gain": gain, "buy": buy}
	return row
