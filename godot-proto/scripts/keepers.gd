class_name Keepers
extends RefCounted

# The keeper of each outpost and what they say. A keeper is one JSON file,
# data/keepers/<outpost_id>.json, and one portrait,
# art/portraits/<outpost_id>.png; design/KEEPER_GUIDE.md is the manual. An
# outpost with no file gets a placeholder keeper who only has generic lines.
#
# What a keeper says on a visit (begin_visit), in order:
#   1. at most MAX_EVENT_LINES one-off remarks, each trigger once per run at
#      most: on what happened on the way here (the EVENT_* constants of
#      OutpostScreen), and on how the run before this one ended (the LAST_*
#      triggers below, of which a keeper uses one per run)
#   2. the next conversation in their queue, or, once the queue is used up,
#      the next of their generic lines, which go round for ever
# and, when the visit pays out, a line about the payout. Coming back to the
# same stop of the same run (Continue from the title) is not a new visit: the
# keeper says nothing more and the queue stays where it is.
#
# How far each keeper has got is kept in Profile.dialogue under the outpost id:
#   "next"      index of the next conversation in the queue
#   "generic"   how many generic lines have been said
#   "run"       Profile.runs_ended when "events" was last cleared
#   "events"    the triggers remarked on in that run
#   "said"      trigger id -> how many times remarked on, to rotate the lines
#   "stay"      the stop of the run they last spoke at (see begin_visit)

const DATA_DIR := "res://data/keepers/"
const PORTRAIT_DIR := "res://art/portraits/"
const PORTRAIT_SIZE := Vector2i(640, 800)
const PATH_CONVERSATIONS := 12
const RAIL_CONVERSATIONS := 8
const MAX_EVENT_LINES := 2
const MAX_LINE_LENGTH := 150
const MAX_CONVERSATION_LINES := 5
const DEFAULT_ACCENT := Color("#e0a52e")

# What happened on the way here. When several did, the first of these is
# remarked on first. Every keeper has a line for each.
const EVENT_ORDER: Array[String] = [
	OutpostScreen.EVENT_NEMESIS_KILLED,
	OutpostScreen.EVENT_NEAR_DEAD,
	OutpostScreen.EVENT_AFTER_MIDNIGHT,
	OutpostScreen.EVENT_SKIPPED_OUTPOST,
	OutpostScreen.EVENT_NEW_DRIVER,
]

# How the run before this one ended, from Profile.last_run. A keeper may have
# a line for any of these and needs none. LAST_DIED_IN and LAST_REACHED take a
# biome id on the end: "last_died_in_magma", "last_reached_urban".
const FIRST_RUN := "first_run" # no run has ended on this profile
const LAST_WON := "last_won"
const LAST_ABANDONED := "last_abandoned"
const LAST_DIED := "last_died"
const LAST_DIED_AFTER_MIDNIGHT := "last_died_after_midnight" # in a round whose clock had passed midnight
const LAST_DIED_FIRST_ROUND := "last_died_first_round" # before reaching any outpost
const LAST_DIED_IN := "last_died_in_" # + the biome it died in
const LAST_REACHED := "last_reached_" # + a biome it got to, or got past
const LAST_RUN := "last_run" # how the one remark a run on the run before is remembered

const PLACEHOLDER_GENERIC: Array[String] = [
	"Bay's yours. Mind the oil.",
	"Road's still out there. It will keep.",
	"Take what you need off the wall. Put it back.",
	"Another one through the gate. Good.",
]
const PLACEHOLDER_PAYOUT: Array[String] = ["Level {level}. That is {points} to spend. The rest stays with me."]

static var _loaded := {}
static var _portraits := {}


# The keeper of an outpost, every key filled in:
#   "id", "name", "role", "place" (the outpost's name), "accent" (Color),
#   "conversations" (Array of Array of String), "events" ({event id: Array of
#   Array of String}), "generic" and "payout" (Array of Array of String),
#   "placeholder" (true when there is no file).
static func keeper(outpost_id: String) -> Dictionary:
	if not _loaded.has(outpost_id):
		_loaded[outpost_id] = _normalised(outpost_id, _read(outpost_id))
	return _loaded[outpost_id]


static func has_file(outpost_id: String) -> bool:
	return FileAccess.file_exists(DATA_DIR + outpost_id + ".json")


# Forgets what was loaded, for a tool that edits keeper files while running.
static func reload() -> void:
	_loaded.clear()
	_portraits.clear()


# The name of an outpost, for a title or a list.
static func place_name(outpost_id: String) -> String:
	return keeper(outpost_id)["place"]


# The keeper's portrait, or null when it has not been painted yet. It is
# given mipmaps here, whatever its import settings, because it is drawn at a
# third of its size and smaller.
static func portrait(outpost_id: String) -> Texture2D:
	if _portraits.has(outpost_id):
		return _portraits[outpost_id]
	var path: String = keeper(outpost_id)["portrait"]
	var image: Image = null
	if ResourceLoader.exists(path):
		var imported := load(path) as Texture2D
		image = imported.get_image() if imported != null else null
	elif FileAccess.file_exists(path):
		# Painted but not yet imported by the editor: read the file itself.
		image = Image.load_from_file(ProjectSettings.globalize_path(path))
	var texture: Texture2D = null
	if image != null and not image.is_empty():
		if image.is_compressed():
			image.decompress()
		image.generate_mipmaps()
		texture = ImageTexture.create_from_image(image)
	_portraits[outpost_id] = texture
	return texture


# Decides what the keeper says on this visit, moves their queue on, and saves
# the profile. `stay` names the stop: the outpost screen passes stay_key(), and
# a second call with the same one (a saved run continued at the outpost it was
# left in) says nothing and moves nothing. With no `stay`, every call is a
# visit. Returns:
#   "lines"     Array[String], said one at a time before anything else happens
#   "payout"    String, said while the payout is taken ("" when nothing is paid)
static func begin_visit(outpost_id: String, profile: Profile, visit: Dictionary, stay: String = "") -> Dictionary:
	var who := keeper(outpost_id)
	var memory: Dictionary = profile.dialogue.get(outpost_id, {}).duplicate(true)
	var lines: Array[String] = []
	if not stay.is_empty() and str(memory.get("stay", "")) == stay:
		return {"lines": lines, "payout": ""}
	var next := int(memory.get("next", 0))
	var generic_said := int(memory.get("generic", 0))
	var remarked: Array = memory.get("events", [])
	var said: Dictionary = memory.get("said", {})
	if int(memory.get("run", -1)) != profile.runs_ended:
		remarked = []

	var remarks := 0
	for trigger in triggers(profile, visit):
		var about_last_run := not EVENT_ORDER.has(trigger)
		var once: String = LAST_RUN if about_last_run else trigger
		var remarks_on: Array = who["events"].get(trigger, [])
		if remarks >= MAX_EVENT_LINES or remarked.has(once) or remarks_on.is_empty():
			continue
		lines.append_array(remarks_on[int(said.get(trigger, 0)) % remarks_on.size()])
		said[trigger] = int(said.get(trigger, 0)) + 1
		remarked.append(once)
		remarks += 1

	var conversations: Array = who["conversations"]
	var generic: Array = who["generic"]
	if next < conversations.size():
		lines.append_array(conversations[next])
		next += 1
	elif not generic.is_empty():
		lines.append_array(generic[generic_said % generic.size()])
		generic_said += 1

	var payout := ""
	var pays: Array = who["payout"]
	if visit.get("arriving", false) and not pays.is_empty():
		payout = " ".join(pays[int(visit.get("level", 0)) % pays.size()])

	profile.dialogue[outpost_id] = {
		"next": next, "generic": generic_said, "run": profile.runs_ended, "events": remarked, "said": said, "stay": stay,
	}
	profile.save_profile()

	var words := _words(profile, visit)
	for i in lines.size():
		lines[i] = lines[i].format(words)
	return {"lines": lines, "payout": payout.format(words)}


# Names one stop of one run, so that coming back to it is not a second visit.
static func stay_key(profile: Profile, run: RunState) -> String:
	return "%d:%d" % [profile.runs_ended, run.rounds_completed] if run != null else ""


# Every trigger that holds on this visit, the one to remark on first at the
# front: what happened on the way, then how the last run ended, most particular
# first, then the new driver.
static func triggers(profile: Profile, visit: Dictionary) -> Array[String]:
	var happened: Array = visit.get("events", [])
	var found: Array[String] = []
	for event in EVENT_ORDER:
		if happened.has(event) and event != OutpostScreen.EVENT_NEW_DRIVER:
			found.append(event)
	found.append_array(last_run_triggers(profile))
	if happened.has(OutpostScreen.EVENT_NEW_DRIVER):
		found.append(OutpostScreen.EVENT_NEW_DRIVER)
	return found


static func last_run_triggers(profile: Profile) -> Array[String]:
	var found: Array[String] = []
	if profile.runs_ended <= 0:
		found.append(FIRST_RUN)
		return found
	var last := profile.last_run
	if not last.has("ending"):
		return found
	var ending := str(last["ending"])
	var biome := maxi(0, Route.BIOME_ORDER.find(str(last.get("biome_id", ""))))
	if ending == RunState.END_WON:
		found.append(LAST_WON)
	elif ending == RunState.END_DIED:
		found.append(LAST_DIED_IN + Route.BIOME_ORDER[biome])
		if float(last.get("round_seconds", 0.0)) >= RunState.MIDNIGHT_SECONDS:
			found.append(LAST_DIED_AFTER_MIDNIGHT)
		if int(last.get("rounds_completed", 0)) == 0:
			found.append(LAST_DIED_FIRST_ROUND)
	for reached in range(biome, 0, -1):
		found.append(LAST_REACHED + Route.BIOME_ORDER[reached])
	if ending == RunState.END_DIED:
		found.append(LAST_DIED)
	elif ending == RunState.END_ABANDONED:
		found.append(LAST_ABANDONED)
	return found


static func is_trigger(id: String) -> bool:
	if EVENT_ORDER.has(id) or [FIRST_RUN, LAST_WON, LAST_ABANDONED, LAST_DIED, LAST_DIED_AFTER_MIDNIGHT, LAST_DIED_FIRST_ROUND].has(id):
		return true
	for family: String in [LAST_DIED_IN, LAST_REACHED]:
		if id.begins_with(family) and Route.BIOME_ORDER.has(id.trim_prefix(family)):
			return true
	return false


# What may stand in a line in braces.
static func _words(profile: Profile, visit: Dictionary) -> Dictionary:
	var points := int(visit.get("payout", 0))
	var bonus := int(visit.get("bonus", 0))
	return {
		"level": int(visit.get("level", 0)),
		"points": points,
		"bonus": bonus,
		"total": points + bonus,
		"n": profile.driver_number(),
		"nth": _ordinal(profile.driver_number()),
		"drivers": profile.runs_ended,
	}


static func _ordinal(number: int) -> String:
	var suffix := "th"
	if number % 100 < 11 or number % 100 > 13:
		suffix = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][number % 10]
	return "%d%s" % [number, suffix]


# What is wrong with a keeper file, as sentences; empty when it is sound.
static func problems(outpost_id: String) -> Array[String]:
	var found: Array[String] = []
	if not has_file(outpost_id):
		return found
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR + outpost_id + ".json"))
	if not raw is Dictionary:
		found.append("the file is not a JSON object")
		return found
	for key: String in ["name", "role", "place"]:
		if str(raw.get(key, "")).strip_edges().is_empty():
			found.append('"%s" is missing' % key)
	var who := _normalised(outpost_id, raw)
	var wanted := PATH_CONVERSATIONS if Route.outpost_kind(outpost_id) == Route.KIND_PATH else RAIL_CONVERSATIONS
	if who["conversations"].size() != wanted:
		found.append("%d conversations, wanted %d" % [who["conversations"].size(), wanted])
	if who["generic"].size() < 3:
		found.append("fewer than 3 generic lines")
	if who["payout"].is_empty():
		found.append("no payout line")
	for event in EVENT_ORDER:
		if who["events"].get(event, []).is_empty():
			found.append('no line for the "%s" event' % event)
	for event: String in who["events"]:
		if not is_trigger(event):
			found.append('"%s" is not a trigger' % event)
	var sample := {"level": 12, "points": 12, "bonus": 30, "total": 42, "n": 129, "nth": "129th", "drivers": 128}
	var spoken := {"conversations": who["conversations"], "generic": who["generic"], "payout": who["payout"]}
	for event: String in who["events"]:
		spoken["events/" + event] = who["events"][event]
	for part: String in spoken:
		var exchanges: Array = spoken[part]
		for i in exchanges.size():
			var exchange: Array = exchanges[i]
			if exchange.is_empty() or exchange.size() > MAX_CONVERSATION_LINES:
				found.append("%s %d has %d lines; 1 to %d fit" % [part, i + 1, exchange.size(), MAX_CONVERSATION_LINES])
			for line: String in exchange:
				var shown := line.format(sample)
				if shown.strip_edges().is_empty():
					found.append("%s %d has an empty line" % [part, i + 1])
				elif shown.length() > MAX_LINE_LENGTH:
					found.append('%s %d: "%s..." is %d characters; %d fit' % [part, i + 1, shown.left(28), shown.length(), MAX_LINE_LENGTH])
				elif shown.contains("{") or shown.contains("}"):
					found.append('%s %d: "%s..." has a word in braces that is not known' % [part, i + 1, shown.left(28)])
	return found


static func _read(outpost_id: String) -> Dictionary:
	var path := DATA_DIR + outpost_id + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if raw is Dictionary:
		return raw
	push_warning("Keeper file %s is not a JSON object; using the placeholder keeper." % path)
	return {}


static func _normalised(outpost_id: String, raw: Dictionary) -> Dictionary:
	var biome: String = WorldLook.biome_named(Route.BIOME_ORDER[Route.outpost_biome(outpost_id)])["title"]
	var on_rail := Route.outpost_kind(outpost_id) == Route.KIND_RAIL
	var events := {}
	var raw_events: Variant = raw.get("events", {})
	if raw_events is Dictionary:
		for event: String in raw_events:
			events[event] = _exchanges(raw_events[event])
	return {
		"id": outpost_id,
		"placeholder": raw.is_empty(),
		"name": str(raw.get("name", "The Keeper")),
		"role": str(raw.get("role", "Railway keeper" if on_rail else "Path keeper")),
		"place": str(raw.get("place", "%s %s Outpost" % [biome, "Railway" if on_rail else "Path"])),
		"accent": Color.from_string(str(raw.get("accent", "")), DEFAULT_ACCENT),
		"portrait": PORTRAIT_DIR + str(raw.get("portrait", outpost_id + ".png")),
		"conversations": _exchanges(raw.get("conversations", [])),
		"events": events,
		"generic": _exchanges(raw.get("generic", PLACEHOLDER_GENERIC)),
		"payout": _exchanges(raw.get("payout", PLACEHOLDER_PAYOUT)),
	}


# A list whose entries are each one line or a list of lines, as lists of lines.
static func _exchanges(raw: Variant) -> Array:
	var exchanges: Array = []
	if not raw is Array:
		return exchanges
	for entry: Variant in raw:
		var lines: Array[String] = []
		if entry is Array:
			for line: Variant in entry:
				lines.append(str(line))
		else:
			lines.append(str(entry))
		exchanges.append(lines)
	return exchanges
