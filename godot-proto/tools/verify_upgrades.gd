extends SceneTree

# godot --headless --path godot-proto --fixed-fps 60 -s res://tools/verify_upgrades.gd
#
# Checks that the upgrade tables hang together and that every card can explain
# itself: each upgrade has a picture and an emblem, and each weapon tier moves
# a gauge.

const DEALS := 300 # simulated runs of level-up picks
const PICKS := 70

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
	var pictures := art.get_slice("# --- Primitives", 0)
	var emblems := art.get_slice("static func emblem(", 1)
	var everything := Upgrades.all_upgrades().duplicate()
	everything.append(Upgrades.patch_upgrade())
	everything.append(Upgrades.overtune_upgrade())

	var unseen: Array[String] = []
	var silent: Array[String] = []
	var orphans: Array[String] = []
	for u in everything:
		var id: String = u.evolves if u.is_evolution() else u.id
		if not pictures.contains('"%s": _draw_' % id) or not emblems.contains('"%s"' % id):
			unseen.append(u.id)
		if u.category == "weapon":
			for tier in range(2, Upgrades.WEAPON_TIERS + 1):
				if Upgrades.tier_changes(u.id, tier).is_empty():
					silent.append("%s %d" % [u.id, tier])
		if u.is_evolution() and (Upgrades.find(u.evolves) == null or Upgrades.find(u.partner) == null):
			orphans.append(u.id)
	_check(unseen.is_empty(), "Every upgrade has a picture and an emblem. Missing: %s" % [unseen])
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
