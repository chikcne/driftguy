class_name OutpostFallback
extends ColorRect

# A plain stand-in for the outpost screen: what the outpost paid, the chassis
# stats to spend it on, and Drive On. RunMenus shows it only while
# OutpostScreen has nothing of its own on screen, so the run can be played
# end to end before the garage is built, and it steps aside once it is.

signal drive_on_pressed

var _title: Label
var _summary: Label
var _points: Label
var _shop: StatShop
var _drive_btn: Button
var _run: RunState


func _init() -> void:
	var body := RunUi.fill_screen(self, 0.9)
	var bar := RunUi.title_bar("")
	_title = bar.get_child(0) as Label
	body.add_child(bar)
	_points = RunUi.heading("", 22)
	_points.add_theme_color_override("font_color", Palette.SCRAP)
	_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_points)
	_drive_btn = RunUi.cta("DRIVE ON")
	_drive_btn.pressed.connect(func() -> void: drive_on_pressed.emit())
	bar.add_child(_drive_btn)

	_summary = RunUi.note("", 13, Palette.PAPER)
	body.add_child(_summary)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	_shop = StatShop.new(StatShop.MODE_CHASSIS)
	_shop.bought.connect(func(_stat_id: String) -> void: _show_points())
	scroll.add_child(_shop)


func open(run: RunState, profile: Profile, visit: Dictionary) -> void:
	_run = run
	_title.text = RunUi.outpost_title(String(visit.get("outpost_id", run.outpost_id))).to_upper()
	_summary.text = _describe(run, visit)
	_shop.show_for(run, profile)
	_show_points()
	visible = true


func close() -> void:
	visible = false


func default_focus() -> Control:
	return _drive_btn


func _show_points() -> void:
	_points.text = "%d POINTS" % _run.points_available()


static func _describe(run: RunState, visit: Dictionary) -> String:
	var lines: Array[String] = []
	if visit.get("arriving", false):
		var paid := "The outpost pays %d points for %d level(s) gained (now level %d)." % [int(visit["payout"]), int(visit.get("levels_gained", visit["payout"])), int(visit["level"])]
		if int(visit.get("bonus", 0)) > 0:
			paid += " The nemesis is worth %d more." % int(visit["bonus"])
		lines.append(paid)
	elif run.rounds_completed == 0:
		var setting_out := "A new driver sets out."
		if run.points_granted > 0:
			setting_out += " Starting this far in comes with %d points." % run.points_granted
		lines.append(setting_out)
	else:
		lines.append("Back at the outpost. Your fitted upgrades carry over into the next round.")
	lines.append(
		"Round %d, %s. Chassis parts last for the run and multiply whatever is picked up in a round."
		% [run.rounds_completed + 1, RunUi.biome_title(run.biome_index())]
	)
	return "\n".join(lines)
