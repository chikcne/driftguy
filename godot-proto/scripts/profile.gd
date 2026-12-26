class_name Profile
extends RefCounted

# Everything that outlasts a run: Knowledge and what it has bought, which
# outposts a run may start from, and how far each keeper's conversations have
# got. See design/PLAN.md. Owned by the run-spine-and-economy area; the
# garage-and-dialogue area reads and advances `dialogue`, then calls
# save_profile().

const SAVE_PATH := "user://profile.cfg"
const SECTION := "profile"

# Set to keep the profile somewhere other than SAVE_PATH.
static var save_path := ""

var knowledge := 0 # unspent
var knowledge_tiers := {} # Chassis stat id -> tier, 0..Chassis.MAX_TIER
var unlocked_outposts: Array[String] = ["desert_path"]
var runs_ended := 0 # every run that has ended: destroyed, abandoned or won
# How the run before this one ended, for keepers who remark on it. Empty until
# a run has ended.
#   ending            RunState.END_DIED, END_ABANDONED or END_WON
#   biome_id          the biome of the round it ended in, as in Route.BIOME_ORDER
#   round_seconds     that round's clock when it ended
#   rounds_completed  the rounds it finished
var last_run := {}
var dialogue := {} # keeper id -> whatever the dialogue system keeps for them


func knowledge_tier(stat_id: String) -> int:
	return int(knowledge_tiers.get(stat_id, 0))


# Knowledge for the stat's next tier, or -1 when it is at the top.
func knowledge_cost(stat_id: String) -> int:
	return Chassis.knowledge_cost(knowledge_tier(stat_id))


# Buys the stat's next tier and saves.
func buy_knowledge(stat_id: String) -> bool:
	var cost := knowledge_cost(stat_id)
	if cost < 0 or cost > knowledge:
		return false
	knowledge -= cost
	knowledge_tiers[stat_id] = knowledge_tier(stat_id) + 1
	save_profile()
	return true


# The number of the driver at the wheel: 1 for the first run, one more for
# each run that has ended. Once a run ends it is the next driver's number.
func driver_number() -> int:
	return runs_ended + 1


# Counts a run that has ended and keeps how it went. RunState.finish() calls
# this, then saves.
func note_run_ended(ending: String, biome_id: String, round_seconds: float, rounds_completed: int) -> void:
	runs_ended += 1
	last_run = {
		"ending": ending,
		"biome_id": biome_id,
		"round_seconds": maxf(0.0, round_seconds),
		"rounds_completed": rounds_completed,
	}


func is_unlocked(outpost_id: String) -> bool:
	return unlocked_outposts.has(outpost_id)


func unlock_outpost(outpost_id: String) -> void:
	if not unlocked_outposts.has(outpost_id):
		unlocked_outposts.append(outpost_id)


func unlock_all_outposts() -> void:
	for id: String in Route.all_outpost_ids():
		unlock_outpost(id)


func lock_all_outposts() -> void:
	unlocked_outposts = [Route.all_outpost_ids()[0]]


func set_biome_outposts_unlocked(biome_index: int, unlocked: bool) -> void:
	if biome_index <= 0 or biome_index >= Route.BIOME_ORDER.size():
		return
	for kind: String in [Route.KIND_PATH, Route.KIND_RAIL]:
		var id := Route.outpost_id(biome_index, kind)
		if unlocked:
			unlock_outpost(id)
		else:
			unlocked_outposts.erase(id)


func total_knowledge_tiers() -> int:
	var total := 0
	for stat_id: String in Chassis.stat_ids():
		total += knowledge_tier(stat_id)
	return total


func furthest_unlocked_biome() -> int:
	var best := 0
	for id: String in unlocked_outposts:
		best = maxi(best, Route.outpost_biome(id))
	return best


func reset() -> void:
	knowledge = 0
	knowledge_tiers.clear()
	unlocked_outposts = [Route.all_outpost_ids()[0]]
	runs_ended = 0
	last_run.clear()
	dialogue.clear()


func read_from_config(cfg: ConfigFile, section: String = SECTION) -> void:
	knowledge = maxi(0, int(cfg.get_value(section, "knowledge", 0)))
	runs_ended = maxi(0, int(cfg.get_value(section, "runs_ended", 0)))
	last_run = {}
	var last: Dictionary = cfg.get_value(section, "last_run", {})
	if last.has("ending"):
		last_run = {
			"ending": str(last["ending"]),
			"biome_id": str(last.get("biome_id", Route.BIOME_ORDER[0])),
			"round_seconds": float(last.get("round_seconds", 0.0)),
			"rounds_completed": int(last.get("rounds_completed", 0)),
		}
	knowledge_tiers.clear()
	var tiers: Dictionary = cfg.get_value(section, "knowledge_tiers", {})
	for stat_id: String in Chassis.stat_ids():
		var tier := clampi(int(tiers.get(stat_id, 0)), 0, Chassis.MAX_TIER)
		if tier > 0:
			knowledge_tiers[stat_id] = tier
	var known := Route.all_outpost_ids()
	unlocked_outposts = [known[0]]
	for id: Variant in cfg.get_value(section, "unlocked_outposts", []):
		if known.has(id):
			unlock_outpost(id)
	dialogue = (cfg.get_value(section, "dialogue", {}) as Dictionary).duplicate(true)


func write_to_config(cfg: ConfigFile, section: String = SECTION) -> void:
	cfg.set_value(section, "knowledge", knowledge)
	cfg.set_value(section, "knowledge_tiers", knowledge_tiers)
	cfg.set_value(section, "unlocked_outposts", Array(unlocked_outposts))
	cfg.set_value(section, "runs_ended", runs_ended)
	cfg.set_value(section, "last_run", last_run)
	cfg.set_value(section, "dialogue", dialogue)


func load_profile() -> void:
	var path := resolve_path(save_path, SAVE_PATH)
	var cfg := ConfigFile.new()
	if path.is_empty() or cfg.load(path) != OK:
		return
	read_from_config(cfg, SECTION)


func save_profile() -> void:
	var cfg := ConfigFile.new()
	write_to_config(cfg, SECTION)
	write_config(cfg, resolve_path(save_path, SAVE_PATH))


# Where a save file lives, or "" for nowhere. A tool script (godot -s ...)
# plays with a blank profile and writes nothing, so a benchmark comes out the
# same on every machine and never touches the player's files. A tool that
# wants files sets save_path to its own.
static func resolve_path(chosen: String, default_path: String) -> String:
	if not chosen.is_empty():
		return chosen
	var loop := Engine.get_main_loop()
	return "" if loop != null and loop.get_script() != null else default_path


# Writes beside the file and swaps it in, so being killed mid-write leaves the
# old save rather than half of a new one.
static func write_config(cfg: ConfigFile, path: String) -> void:
	if path.is_empty():
		return
	var scratch := path + ".tmp"
	if cfg.save(scratch) != OK:
		return
	DirAccess.rename_absolute(scratch, path)
