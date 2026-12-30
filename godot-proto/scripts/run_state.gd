class_name RunState
extends RefCounted

# One run: where it started, where it has got to, and the upgrade points and
# chassis tiers that last until it ends. Saved at every outpost. See
# design/PLAN.md. Owned by the run-spine-and-economy area.
#
#   begin() --> at an outpost --drive on--> in a round --arrive()--> at an outpost
#   in a round or at an outpost --finish(): destroyed, abandoned or won--> ended
#
# The save holds the run as it stood at the last outpost, so a run that is
# loaded is always at an outpost with a fresh round ahead of it.

const SAVE_PATH := "user://run_save.cfg"
const SECTION := "run"
const POINTS_PER_KNOWLEDGE := 10
const FIRST_ROUND_SHARE := 0.5 # of a round's points, for a run that ends before its first outpost
const MIDNIGHT_SECONDS := 13.0 * 60.0
const NEAR_DEAD_HEALTH := 0.25 # arriving with this share of the hull or less

# Why a run ended.
const END_DIED := "died"
const END_ABANDONED := "abandoned"
const END_WON := "won"

# Set to keep the run somewhere other than SAVE_PATH.
static var save_path := ""

var start_outpost_id := "desert_path"
var outpost_id := "desert_path" # the outpost the current round started from
var run_seed := 0 # lays out the route, so a resumed run meets the same world
var rounds_completed := 0
var points_earned := 0 # paid by outposts; converts to Knowledge when the run ends
var points_granted := 0 # given for starting past the Desert; does not convert
var points_spent := 0
var pending_bonus_points := 0 # from nemesis kills this round, paid at the next outpost
var chassis := {} # Chassis stat id -> tier, 0..Chassis.MAX_TIER
var levels := Upgrades.empty_levels() # upgrades carried between outposts this run
var level := 1 # player level carried between outposts this run
var scrap := 0.0 # XP toward the next level carried between outposts
var nemeses_killed: Array[String] = [] # biome ids, this run
var knowledge_bonus := 0 # Knowledge already banked in this run, by Hell's nemesis
# Totals over the rounds finished so far, for the game-over screen and career stats.
var seconds_driven := 0.0
var kills := 0
var best_level := 1
# A test drive: never saved, and worth nothing when it ends.
var transient := false
var ended := false


static func _clean_levels(raw: Dictionary) -> Dictionary:
	var out := Upgrades.empty_levels()
	for id: String in out:
		var lv := maxi(0, int(raw.get(id, 0)))
		if lv > 0:
			out[id] = lv
	return out


# A new run setting out from an outpost, with the grant for starting that far in.
static func begin(from_outpost_id: String) -> RunState:
	var run := RunState.new()
	run.start_outpost_id = from_outpost_id
	run.outpost_id = from_outpost_id
	run.run_seed = randi()
	run.points_granted = Chassis.start_grant(Route.outpost_biome(from_outpost_id))
	run.levels = Upgrades.empty_levels()
	run.level = 1
	run.scrap = 0.0
	return run


func biome_index() -> int:
	return Route.outpost_biome(outpost_id)


# The biome the current round is driven in.
func biome_id() -> String:
	return Route.BIOME_ORDER[clampi(biome_index(), 0, Route.BIOME_ORDER.size() - 1)]


func points_available() -> int:
	return points_earned + points_granted - points_spent


func chassis_tier(stat_id: String) -> int:
	return int(chassis.get(stat_id, 0))


# Upgrade points for the stat's next tier, or -1 when it is at the top.
func chassis_cost(stat_id: String) -> int:
	return Chassis.chassis_cost(chassis_tier(stat_id))


# Buys the stat's next tier and saves.
func buy_chassis(stat_id: String) -> bool:
	var cost := chassis_cost(stat_id)
	if cost < 0 or cost > points_available():
		return false
	points_spent += cost
	chassis[stat_id] = chassis_tier(stat_id) + 1
	save()
	return true


# Called by the nemesis schedule when one dies.
func note_nemesis_killed(biome_id: String) -> void:
	if not nemeses_killed.has(biome_id):
		nemeses_killed.append(biome_id)


# A nemesis of `biome_id` is dead. Banks upgrade points for the next outpost
# and opens both outposts at the far end of that biome as places to start a
# run; Hell's has none beyond it and pays Knowledge at once. Returns what it
# was worth: {"points": int, "knowledge": int, "unlocked": Array[String]}.
func claim_nemesis(profile: Profile, biome_id: String, tier: int) -> Dictionary:
	note_nemesis_killed(biome_id)
	var reward := {"points": Chassis.nemesis_bonus(tier), "knowledge": 0, "unlocked": [] as Array[String]}
	pending_bonus_points += int(reward["points"])
	if transient:
		return reward
	var beyond := Route.BIOME_ORDER.find(biome_id) + 1
	if beyond <= 0:
		return reward
	if beyond >= Route.BIOME_ORDER.size():
		reward["knowledge"] = Chassis.HELL_NEMESIS_KNOWLEDGE
		knowledge_bonus += Chassis.HELL_NEMESIS_KNOWLEDGE
		profile.knowledge += Chassis.HELL_NEMESIS_KNOWLEDGE
	else:
		for kind: String in [Route.KIND_PATH, Route.KIND_RAIL]:
			var id := Route.outpost_id(beyond, kind)
			if not profile.is_unlocked(id):
				profile.unlock_outpost(id)
				reward["unlocked"].append(id)
	profile.save_profile()
	return reward


# The visit for the screen of the outpost a run sets out from or is resumed
# at: nothing is paid. See OutpostScreen.open().
func visit_without_arriving() -> Dictionary:
	var events: Array[String] = []
	if rounds_completed == 0:
		events.append(OutpostScreen.EVENT_NEW_DRIVER)
	return {"outpost_id": outpost_id, "arriving": false, "level": level, "levels_gained": 0, "payout": 0, "bonus": 0, "events": events, "levels": levels.duplicate()}


# The car has parked in `parked_id` at the end of a round. Pays one point per
# level gained this round (minimum 1) plus the nemesis bonus, keeps the car's
# upgrades, level and scrap, moves the run there, saves it, and returns the
# visit for OutpostScreen.open().
func arrive(parked_id: String, reached_level: int, round_seconds: float, round_kills: int, health_share: float, reached_levels: Dictionary = {}, reached_scrap: float = 0.0) -> Dictionary:
	var events: Array[String] = []
	if round_seconds >= MIDNIGHT_SECONDS:
		events.append(OutpostScreen.EVENT_AFTER_MIDNIGHT)
	if pending_bonus_points > 0:
		events.append(OutpostScreen.EVENT_NEMESIS_KILLED)
	if health_share <= NEAR_DEAD_HEALTH:
		events.append(OutpostScreen.EVENT_NEAR_DEAD)
	if Route.outpost_biome(parked_id) > biome_index() + 1:
		events.append(OutpostScreen.EVENT_SKIPPED_OUTPOST)
	var gained := maxi(1, reached_level - level)
	var payout := gained
	var bonus := pending_bonus_points
	points_earned += payout + bonus
	pending_bonus_points = 0
	level = maxi(1, reached_level)
	scrap = maxf(0.0, reached_scrap)
	if not reached_levels.is_empty():
		levels = _clean_levels(reached_levels)
	_bank_round(level, round_seconds, round_kills)
	rounds_completed += 1
	outpost_id = parked_id
	save()
	return {"outpost_id": parked_id, "arriving": true, "level": level, "levels_gained": gained, "payout": payout, "bonus": bonus, "events": events, "levels": levels.duplicate()}


# Ends the run. Every point an outpost paid, spent or not, becomes Knowledge
# at POINTS_PER_KNOWLEDGE to one; the grant for starting past the Desert does
# not count. Winning also pays the last round's gained levels and a bonus. A run
# that never reached an outpost is worth FIRST_ROUND_SHARE of what one would
# have paid for the round; later rounds that are lost pay nothing. The
# Knowledge goes to `profile`, which is saved, and the run's save is deleted.
# `reached_level`, `round_seconds` and `round_kills` are the round the run ended in.
# Returns what the game-over screen shows.
func finish(profile: Profile, reason: String, reached_level: int, round_seconds: float, round_kills: int) -> Dictionary:
	var gained := maxi(1, reached_level - level)
	var final_payout := 0
	if reason == END_WON:
		final_payout = gained + pending_bonus_points
		points_earned += final_payout
		pending_bonus_points = 0
		rounds_completed += 1
	var lost_points := 0
	if reason != END_WON and rounds_completed == 0:
		lost_points = int((gained + pending_bonus_points) * FIRST_ROUND_SHARE)
	_bank_round(reached_level, round_seconds, round_kills)
	var from_points := 0 if transient else (points_earned + lost_points) / POINTS_PER_KNOWLEDGE
	var win_bonus := Chassis.WIN_KNOWLEDGE if reason == END_WON and not transient else 0
	var result := {
		"reason": reason,
		"rounds": rounds_completed,
		"furthest_biome": biome_index(),
		"points_earned": points_earned,
		"points_granted": points_granted,
		"final_payout": final_payout,
		"lost_points": lost_points, # counted towards Knowledge, though no outpost paid them
		"knowledge_from_points": from_points,
		"win_bonus": win_bonus,
		"nemesis_knowledge": knowledge_bonus, # banked when the nemesis died
		"knowledge": from_points + win_bonus + knowledge_bonus,
		"seconds": seconds_driven,
		"kills": kills,
		"level": best_level,
	}
	ended = true
	if transient:
		result["knowledge_total"] = profile.knowledge
		return result
	profile.knowledge += from_points + win_bonus
	profile.note_run_ended(reason, biome_id(), round_seconds, rounds_completed)
	profile.save_profile()
	result["knowledge_total"] = profile.knowledge
	clear_save()
	return result


# What the run is worth in Knowledge if it ended now.
func knowledge_value() -> int:
	return points_earned / POINTS_PER_KNOWLEDGE


func _bank_round(level: int, round_seconds: float, round_kills: int) -> void:
	seconds_driven += maxf(0.0, round_seconds)
	kills += maxi(0, round_kills)
	best_level = maxi(best_level, level)


# --- The save file ---

func save() -> void:
	if transient or ended:
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "start_outpost_id", start_outpost_id)
	cfg.set_value(SECTION, "outpost_id", outpost_id)
	cfg.set_value(SECTION, "run_seed", run_seed)
	cfg.set_value(SECTION, "rounds_completed", rounds_completed)
	cfg.set_value(SECTION, "points_earned", points_earned)
	cfg.set_value(SECTION, "points_granted", points_granted)
	cfg.set_value(SECTION, "points_spent", points_spent)
	cfg.set_value(SECTION, "chassis", chassis)
	var saved_levels := {}
	for id: String in levels:
		if int(levels[id]) > 0:
			saved_levels[id] = int(levels[id])
	cfg.set_value(SECTION, "levels", saved_levels)
	cfg.set_value(SECTION, "level", level)
	cfg.set_value(SECTION, "scrap", scrap)
	cfg.set_value(SECTION, "nemeses_killed", Array(nemeses_killed))
	cfg.set_value(SECTION, "knowledge_bonus", knowledge_bonus)
	cfg.set_value(SECTION, "seconds_driven", seconds_driven)
	cfg.set_value(SECTION, "kills", kills)
	cfg.set_value(SECTION, "best_level", best_level)
	Profile.write_config(cfg, Profile.resolve_path(save_path, SAVE_PATH))


static func has_save() -> bool:
	var path := Profile.resolve_path(save_path, SAVE_PATH)
	return not path.is_empty() and FileAccess.file_exists(path)


# The saved run, at the outpost it was saved in, or null when there is none.
# Nemesis points still owed when the game was quit went with the round.
static func load_saved() -> RunState:
	var path := Profile.resolve_path(save_path, SAVE_PATH)
	var cfg := ConfigFile.new()
	if path.is_empty() or cfg.load(path) != OK:
		return null
	var known := Route.all_outpost_ids()
	var run := RunState.new()
	run.start_outpost_id = String(cfg.get_value(SECTION, "start_outpost_id", known[0]))
	run.outpost_id = String(cfg.get_value(SECTION, "outpost_id", run.start_outpost_id))
	if not known.has(run.start_outpost_id) or not known.has(run.outpost_id):
		return null
	run.run_seed = int(cfg.get_value(SECTION, "run_seed", 0))
	run.rounds_completed = int(cfg.get_value(SECTION, "rounds_completed", 0))
	run.points_earned = int(cfg.get_value(SECTION, "points_earned", 0))
	run.points_granted = int(cfg.get_value(SECTION, "points_granted", 0))
	run.points_spent = int(cfg.get_value(SECTION, "points_spent", 0))
	var tiers: Dictionary = cfg.get_value(SECTION, "chassis", {})
	for stat_id: String in Chassis.stat_ids():
		var tier := clampi(int(tiers.get(stat_id, 0)), 0, Chassis.MAX_TIER)
		if tier > 0:
			run.chassis[stat_id] = tier
	var raw_levels: Variant = cfg.get_value(SECTION, "levels", {})
	run.levels = _clean_levels(raw_levels if raw_levels is Dictionary else {})
	run.level = maxi(1, int(cfg.get_value(SECTION, "level", 1)))
	run.scrap = maxf(0.0, float(cfg.get_value(SECTION, "scrap", 0.0)))
	for biome_id: Variant in cfg.get_value(SECTION, "nemeses_killed", []):
		run.note_nemesis_killed(String(biome_id))
	run.knowledge_bonus = int(cfg.get_value(SECTION, "knowledge_bonus", 0))
	run.seconds_driven = float(cfg.get_value(SECTION, "seconds_driven", 0.0))
	run.kills = int(cfg.get_value(SECTION, "kills", 0))
	run.best_level = int(cfg.get_value(SECTION, "best_level", 1))
	return run


static func clear_save() -> void:
	var path := Profile.resolve_path(save_path, SAVE_PATH)
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
