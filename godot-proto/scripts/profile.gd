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
var runs_ended := 0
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


func is_unlocked(outpost_id: String) -> bool:
	return unlocked_outposts.has(outpost_id)


func unlock_outpost(outpost_id: String) -> void:
	if not unlocked_outposts.has(outpost_id):
		unlocked_outposts.append(outpost_id)


func load_profile() -> void:
	var path := resolve_path(save_path, SAVE_PATH)
	var cfg := ConfigFile.new()
	if path.is_empty() or cfg.load(path) != OK:
		return
	knowledge = maxi(0, int(cfg.get_value(SECTION, "knowledge", 0)))
	runs_ended = int(cfg.get_value(SECTION, "runs_ended", 0))
	knowledge_tiers.clear()
	var tiers: Dictionary = cfg.get_value(SECTION, "knowledge_tiers", {})
	for stat_id: String in Chassis.stat_ids():
		var tier := clampi(int(tiers.get(stat_id, 0)), 0, Chassis.MAX_TIER)
		if tier > 0:
			knowledge_tiers[stat_id] = tier
	var known := Route.all_outpost_ids()
	unlocked_outposts = [known[0]]
	for id: Variant in cfg.get_value(SECTION, "unlocked_outposts", []):
		if known.has(id):
			unlock_outpost(id)
	dialogue = (cfg.get_value(SECTION, "dialogue", {}) as Dictionary).duplicate(true)


func save_profile() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "knowledge", knowledge)
	cfg.set_value(SECTION, "knowledge_tiers", knowledge_tiers)
	cfg.set_value(SECTION, "unlocked_outposts", Array(unlocked_outposts))
	cfg.set_value(SECTION, "runs_ended", runs_ended)
	cfg.set_value(SECTION, "dialogue", dialogue)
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
