extends SceneTree

# godot --headless --path godot-proto -s res://tools/verify_keepers.gd
#
# Checks the keepers' dialogue rules (scripts/keepers.gd) and every keeper file
# in data/keepers/:
#   - each file is sound (Keepers.problems): the right number of conversations,
#     a line for every event, lines that fit the box, no unknown {words}
#   - the queue moves on one conversation a visit, and coming back to the same
#     stop of the same run is not a visit
#   - how far a keeper has got survives the profile being saved and loaded
#   - each event is remarked on once per run at most, two remarks a visit at
#     most, and a remark does not use up a conversation
#   - how the last run ended is remarked on once per run
#   - when the queue is used up the generic lines go round
#   - an outpost with no file gets the placeholder keeper
#
# It keeps its own profile file and deletes it.

const PROFILE_PATH := "user://verify_keepers_profile.cfg"
const REFERENCE := "desert_path"
const ARRIVAL_EVENTS: Array[String] = [
	OutpostScreen.EVENT_NEMESIS_KILLED, OutpostScreen.EVENT_NEAR_DEAD, OutpostScreen.EVENT_AFTER_MIDNIGHT,
	OutpostScreen.EVENT_SKIPPED_OUTPOST, OutpostScreen.EVENT_NEW_DRIVER,
]

var _failures := 0
var _stop := 0


func _initialize() -> void:
	Profile.save_path = PROFILE_PATH
	_delete_file()
	_check_files()
	_check_queue()
	_check_round_trip()
	_check_events()
	_check_last_run()
	_check_generic()
	_check_placeholder()
	_delete_file()
	print("verify_keepers: %s" % ("all checks passed" if _failures == 0 else "%d FAILED" % _failures))
	quit(0 if _failures == 0 else 1)


func _delete_file() -> void:
	if FileAccess.file_exists(PROFILE_PATH):
		DirAccess.remove_absolute(PROFILE_PATH)


func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		_failures += 1


# A profile on which no last-run trigger holds, so only what a check sets up speaks.
func _quiet_profile() -> Profile:
	var profile := Profile.new()
	profile.runs_ended = 3
	profile.last_run = {}
	return profile


# One visit at a stop of its own.
func _visit(outpost_id: String, profile: Profile, events: Array = [], arriving: bool = false) -> Dictionary:
	_stop += 1
	var visit := {"outpost_id": outpost_id, "arriving": arriving, "level": 7, "payout": 7, "bonus": 0, "events": events}
	return Keepers.begin_visit(outpost_id, profile, visit, "stop %d" % _stop)


func _said(lines: Array, exchange: Array, profile: Profile) -> bool:
	var words: Dictionary = Keepers._words(profile, {"level": 7, "payout": 7, "bonus": 0})
	for line: String in exchange:
		if not lines.has(line.format(words)):
			return false
	return true


# Whether any alternative of a trigger's line was said.
func _remarked(lines: Array, outpost_id: String, trigger: String, profile: Profile) -> bool:
	for exchange: Array in Keepers.keeper(outpost_id)["events"].get(trigger, []):
		if _said(lines, exchange, profile):
			return true
	return false


func _check_files() -> void:
	var with_file := 0
	for outpost_id in Route.all_outpost_ids():
		if not Keepers.has_file(outpost_id):
			continue
		with_file += 1
		var problems := Keepers.problems(outpost_id)
		for problem in problems:
			print("     %s: %s" % [outpost_id, problem])
		_check(problems.is_empty(), "data/keepers/%s.json is sound" % outpost_id)
	_check(Keepers.has_file(REFERENCE), "the reference keeper %s has a file" % REFERENCE)
	print("     %d of %d outposts have a keeper file" % [with_file, Route.all_outpost_ids().size()])
	for file in DirAccess.get_files_at(Keepers.DATA_DIR):
		if file.ends_with(".json"):
			_check(Route.all_outpost_ids().has(file.get_basename()), "%s is named after an outpost" % file)


func _check_queue() -> void:
	var profile := _quiet_profile()
	var conversations: Array = Keepers.keeper(REFERENCE)["conversations"]
	var in_order := true
	var one_at_a_time := true
	var no_braces := true
	for i in conversations.size():
		var lines: Array = _visit(REFERENCE, profile)["lines"]
		in_order = in_order and _said(lines, conversations[i], profile) and lines.size() == conversations[i].size()
		one_at_a_time = one_at_a_time and int(profile.dialogue[REFERENCE]["next"]) == i + 1
		for line: String in lines:
			no_braces = no_braces and not line.contains("{")
	_check(in_order, "each visit says the next conversation of the queue, and nothing else")
	_check(one_at_a_time, "the queue moves on one conversation a visit")
	_check(no_braces, "every {word} in a line is filled in")

	profile = _quiet_profile()
	var run := RunState.new()
	run.rounds_completed = 2
	var stay := Keepers.stay_key(profile, run)
	var first: Array = Keepers.begin_visit(REFERENCE, profile, {"outpost_id": REFERENCE}, stay)["lines"]
	var again: Array = Keepers.begin_visit(REFERENCE, profile, {"outpost_id": REFERENCE}, stay)["lines"]
	_check(not first.is_empty() and again.is_empty() and int(profile.dialogue[REFERENCE]["next"]) == 1, "coming back to the same stop of the same run says nothing and keeps the queue")
	run.rounds_completed = 3
	var later: Array = Keepers.begin_visit(REFERENCE, profile, {"outpost_id": REFERENCE}, Keepers.stay_key(profile, run))["lines"]
	_check(_said(later, conversations[1], profile), "the next stop of the run is a new visit")

	profile = _quiet_profile()
	profile.runs_ended = 128
	var numbered: Array = _visit(REFERENCE, profile, [OutpostScreen.EVENT_NEW_DRIVER])["lines"]
	_check(" ".join(numbered).contains("129"), "{n} is the driver's number, the runs ended plus one")


func _check_round_trip() -> void:
	var profile := _quiet_profile()
	for i in 5:
		_visit(REFERENCE, profile, [OutpostScreen.EVENT_NEAR_DEAD] if i == 4 else [])
	_check(FileAccess.file_exists(PROFILE_PATH), "a visit saves the profile")
	var loaded := Profile.new()
	loaded.load_profile()
	_check(int(loaded.dialogue.get(REFERENCE, {}).get("next", -1)) == 5, "the place in the queue survives saving and loading the profile")
	var lines: Array = _visit(REFERENCE, loaded, [OutpostScreen.EVENT_NEAR_DEAD])["lines"]
	_check(_said(lines, Keepers.keeper(REFERENCE)["conversations"][5], loaded), "after loading, the next visit says the sixth conversation")
	_check(not _remarked(lines, REFERENCE, OutpostScreen.EVENT_NEAR_DEAD, loaded), "what was remarked on this run survives it too")


func _check_events() -> void:
	for event in ARRIVAL_EVENTS:
		var profile := _quiet_profile()
		var first: Array = _visit(REFERENCE, profile, [event])["lines"]
		var second: Array = _visit(REFERENCE, profile, [event])["lines"]
		var said_once := _remarked(first, REFERENCE, event, profile) and not _remarked(second, REFERENCE, event, profile)
		var queue_kept := int(profile.dialogue[REFERENCE]["next"]) == 2
		profile.note_run_ended(RunState.END_ABANDONED, "desert", 60.0, 0)
		profile.last_run = {}
		var next_run: Array = _visit(REFERENCE, profile, [event])["lines"]
		_check(said_once and queue_kept and _remarked(next_run, REFERENCE, event, profile), "%s is remarked on once a run, again the run after, and uses up no conversation" % event)

	var profile := _quiet_profile()
	var everything: Array = _visit(REFERENCE, profile, ARRIVAL_EVENTS)["lines"]
	var remarks := 0
	for event in ARRIVAL_EVENTS:
		remarks += int(_remarked(everything, REFERENCE, event, profile))
	_check(remarks == Keepers.MAX_EVENT_LINES, "when everything happened at once, %d things are remarked on" % Keepers.MAX_EVENT_LINES)
	_check(_remarked(everything, REFERENCE, Keepers.EVENT_ORDER[0], profile), "and the first of EVENT_ORDER is one of them")
	var rest: Array = _visit(REFERENCE, profile, ARRIVAL_EVENTS)["lines"]
	var later := 0
	for event in ARRIVAL_EVENTS:
		later += int(_remarked(rest, REFERENCE, event, profile) and not _remarked(everything, REFERENCE, event, profile))
	_check(later == Keepers.MAX_EVENT_LINES, "the rest are remarked on at the next visit")

	var paid: Dictionary = _visit(REFERENCE, _quiet_profile(), [], true)
	var unpaid: Dictionary = _visit(REFERENCE, _quiet_profile(), [], false)
	_check(str(paid["payout"]).contains("7") and str(unpaid["payout"]).is_empty(), "the payout line is said only when the visit pays")


func _check_last_run() -> void:
	var fresh := Profile.new()
	_check(Keepers.last_run_triggers(fresh) == ([Keepers.FIRST_RUN] as Array[String]), "on a new profile the only last-run trigger is first_run")
	_check(_remarked(_visit(REFERENCE, fresh)["lines"], REFERENCE, Keepers.FIRST_RUN, fresh), "the reference keeper remarks on a first run")

	var profile := Profile.new()
	profile.note_run_ended(RunState.END_DIED, "magma", RunState.MIDNIGHT_SECONDS + 5.0, 4)
	var found := Keepers.last_run_triggers(profile)
	_check(found.has("last_died_in_magma") and found.has(Keepers.LAST_DIED_AFTER_MIDNIGHT) and found.has("last_reached_urban") and found.has(Keepers.LAST_DIED)
		and not found.has(Keepers.LAST_DIED_FIRST_ROUND) and not found.has("last_reached_hell") and not found.has(Keepers.LAST_WON),
		"a death in the Magma after midnight sets the triggers it should")
	_check(found.find("last_died_in_magma") < found.find(Keepers.LAST_DIED), "the particular trigger comes before the general one")
	var first: Array = _visit(REFERENCE, profile)["lines"]
	var second: Array = _visit(REFERENCE, profile)["lines"]
	var once := 0
	var twice := 0
	for trigger in found:
		once += int(_remarked(first, REFERENCE, trigger, profile))
		twice += int(_remarked(second, REFERENCE, trigger, profile))
	_check(once == 1 and twice == 0, "how the last run ended is remarked on once, at the first visit of the run")

	profile.note_run_ended(RunState.END_WON, "hell", 300.0, 15)
	_check(Keepers.last_run_triggers(profile)[0] == Keepers.LAST_WON, "a win comes first of its triggers")
	_check(_remarked(_visit(REFERENCE, profile)["lines"], REFERENCE, Keepers.LAST_WON, profile), "and is remarked on in the run after")
	profile.note_run_ended(RunState.END_ABANDONED, "desert", 20.0, 0)
	_check(Keepers.last_run_triggers(profile) == ([Keepers.LAST_ABANDONED] as Array[String]), "an abandoned run in the Desert sets only last_abandoned")
	_check(Keepers.is_trigger("last_died_in_plains") and Keepers.is_trigger("last_reached_hell") and not Keepers.is_trigger("last_died_in_space") and not Keepers.is_trigger("midnight"),
		"is_trigger knows the triggers from what is not one")


func _check_generic() -> void:
	var profile := _quiet_profile()
	var who := Keepers.keeper(REFERENCE)
	for i in who["conversations"].size():
		_visit(REFERENCE, profile)
	var generic: Array = who["generic"]
	var round_and_round := true
	for i in generic.size() * 2 + 1:
		var lines: Array = _visit(REFERENCE, profile)["lines"]
		round_and_round = round_and_round and _said(lines, generic[i % generic.size()], profile) and lines.size() == generic[i % generic.size()].size()
	_check(round_and_round, "once the queue is used up the generic lines go round in order")
	_check(int(profile.dialogue[REFERENCE]["next"]) == who["conversations"].size(), "and the queue stays at its end")


func _check_placeholder() -> void:
	var without := ""
	for outpost_id in Route.all_outpost_ids():
		if not Keepers.has_file(outpost_id):
			without = outpost_id
			break
	if without.is_empty():
		print("     every outpost has a keeper file; the placeholder keeper is not in use")
		return
	var who := Keepers.keeper(without)
	var lines: Array = _visit(without, _quiet_profile(), [OutpostScreen.EVENT_NEAR_DEAD])["lines"]
	_check(who["placeholder"] and not str(who["name"]).is_empty() and lines.size() == 1, "%s has no file and gets the placeholder keeper, who has a line" % without)
