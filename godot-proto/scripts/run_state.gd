class_name RunState
extends RefCounted

# One run: where it started, where it has got to, and the upgrade points and
# chassis tiers that last until it ends. Saved at every outpost. See
# design/PLAN.md. Owned by the run-spine-and-economy area.

const SAVE_PATH := "user://run_save.cfg"
const POINTS_PER_KNOWLEDGE := 10

var start_outpost_id := "desert_path"
var outpost_id := "desert_path" # the outpost the current round started from
var rounds_completed := 0
var points_earned := 0 # paid by outposts; converts to Knowledge when the run ends
var points_granted := 0 # given for starting past the Desert; does not convert
var points_spent := 0
var pending_bonus_points := 0 # from nemesis kills this round, paid at the next outpost
var chassis := {} # Chassis stat id -> tier, 0..Chassis.MAX_TIER
var nemeses_killed: Array[String] = [] # biome ids, this run


func biome_index() -> int:
	return Route.outpost_biome(outpost_id)


func points_available() -> int:
	return points_earned + points_granted - points_spent


func chassis_tier(stat_id: String) -> int:
	return int(chassis.get(stat_id, 0))


# Upgrade points for the stat's next tier, or -1 when it is at the top.
func chassis_cost(stat_id: String) -> int:
	var tier := chassis_tier(stat_id)
	return -1 if tier >= Chassis.MAX_TIER else 4 + tier * 4


func buy_chassis(stat_id: String) -> bool:
	var cost := chassis_cost(stat_id)
	if cost < 0 or cost > points_available():
		return false
	points_spent += cost
	chassis[stat_id] = chassis_tier(stat_id) + 1
	return true


# Called by the nemesis schedule when one dies.
func note_nemesis_killed(biome_id: String) -> void:
	if not nemeses_killed.has(biome_id):
		nemeses_killed.append(biome_id)


# What the run is worth in Knowledge if it ended now.
func knowledge_value() -> int:
	return points_earned / POINTS_PER_KNOWLEDGE
