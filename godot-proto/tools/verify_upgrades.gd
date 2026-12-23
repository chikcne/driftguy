extends SceneTree

# godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_upgrades.gd
#
# Checks that the upgrade tables hang together and that every card can explain
# itself: each upgrade has a recording, a sentence and an emblem, the sentence
# fits its card, and each weapon tier moves a gauge.

const DEALS := 300 # simulated runs of level-up picks
const PICKS := 70
const LONGEST := 60 # concise stat lines, never prose paragraphs
const MAX_LINES := 2 # at most two explicit lines on any card

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		_failures += 1


func _run() -> void:
	seed(1)
	var art := FileAccess.get_file_as_string("res://scripts/upgrade_art.gd")
	var emblems := art.get_slice("static func emblem(", 1)
	var everything := Upgrades.all_upgrades().duplicate()
	everything.append(Upgrades.patch_upgrade())
	everything.append(Upgrades.overtune_upgrade())

	var unseen: Array[String] = []
	var wordless: Array[String] = []
	var wordy: Array[String] = []
	var fitted_bad: Array[String] = []
	var bbcode_bad: Array[String] = []
	var silent: Array[String] = []
	var orphans: Array[String] = []
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	for u in everything:
		var id: String = u.evolves if u.is_evolution() else u.id
		var clip := load(UpgradeClip.path_of(u.id)) as VideoStream
		if clip == null or not emblems.contains('"%s"' % id):
			unseen.append(u.id)
		for level in range(1, mini(u.max_level, Upgrades.WEAPON_TIERS) + 1):
			var says: String = u.describe(level)
			if says.is_empty():
				wordless.append("%s %d" % [u.id, level])
			elif says.length() > LONGEST or says.split("\n").size() > MAX_LINES:
				wordy.append("%s %d" % [u.id, level])
			rtl.text = UpgradeCard.format_description(says)
			if rtl.get_parsed_text() != says:
				bbcode_bad.append("%s %d" % [u.id, level])
			var fitted: String = u.describe_fitted(level)
			if fitted.is_empty() or fitted.length() > LONGEST or fitted.split("\n").size() > MAX_LINES:
				fitted_bad.append("%s %d" % [u.id, level])
			rtl.text = UpgradeCard.format_description(fitted)
			if rtl.get_parsed_text() != fitted:
				bbcode_bad.append("%s fitted %d" % [u.id, level])
		if u.category == "weapon":
			for tier in range(2, Upgrades.WEAPON_TIERS + 1):
				var tier_clip := load(UpgradeClip.tier_path_of(u.id, tier)) as VideoStream
				if tier_clip == null:
					unseen.append("%s_t%d" % [u.id, tier])
				if Upgrades.tier_changes(u.id, tier).is_empty():
					silent.append("%s %d" % [u.id, tier])
		if u.is_evolution() and (Upgrades.find(u.evolves) == null or Upgrades.find(u.partner) == null):
			orphans.append(u.id)
	rtl.free()
	_check(unseen.is_empty(), "Every upgrade has a recording and an emblem. Missing: %s" % [unseen])
	_check(wordless.is_empty(), "Every level says what it does. Silent: %s" % [wordless])
	_check(wordy.is_empty(), "Every offer description is concise. Too long: %s" % [wordy])
	_check(fitted_bad.is_empty(), "Every fitted description is concise. Bad: %s" % [fitted_bad])
	_check(bbcode_bad.is_empty(), "Every description formats cleanly to BBCode. Bad: %s" % [bbcode_bad])
	_check(silent.is_empty(), "Every weapon tier moves a gauge. Silent: %s" % [silent])
	_check(orphans.is_empty(), "Every evolution has its weapon and partner. Orphans: %s" % [orphans])

	var over := 0
	var short := 0
	var evolved := 0
	for run in DEALS:
		var levels := Upgrades.empty_levels()
		for pick in PICKS:
			var choices := Upgrades.roll_choices(levels, 3, pick + 2)
			short += int(choices.size() < 2)
			var u := choices[randi() % choices.size()]
			levels[u.id] = int(levels.get(u.id, 0)) + 1
			evolved += int(u.is_evolution())
			Upgrades.derive_stats(levels)
		for kind: String in LoadoutStrip.GROUPS:
			over += int(Upgrades.slots_used(levels, kind) > Upgrades.slot_limit(kind))
	_check(over == 0, "No run overfills its sockets")
	_check(short == 0, "Every level-up has a choice")
	_check(evolved > DEALS / 2, "Evolutions come up (%d in %d runs)" % [evolved, DEALS])
	print("Upgrade verification: ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)
