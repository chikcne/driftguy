class_name Profile
extends RefCounted

# Everything that outlasts a run: Knowledge and what it has bought, which
# outposts a run may start from, and how far each keeper's conversations have
# got. See design/PLAN.md. Owned by the run-spine-and-economy area; the
# garage-and-dialogue area reads and advances `dialogue`.

const SAVE_PATH := "user://profile.cfg"

var knowledge := 0 # unspent
var knowledge_tiers := {} # Chassis stat id -> tier, 0..Chassis.MAX_TIER
var unlocked_outposts: Array[String] = ["desert_path"]
var runs_ended := 0
var dialogue := {} # keeper id -> whatever the dialogue system keeps for them


func knowledge_tier(stat_id: String) -> int:
	return int(knowledge_tiers.get(stat_id, 0))


# Knowledge for the stat's next tier, or -1 when it is at the top.
func knowledge_cost(stat_id: String) -> int:
	var tier := knowledge_tier(stat_id)
	return -1 if tier >= Chassis.MAX_TIER else 3 + tier * 3


func buy_knowledge(stat_id: String) -> bool:
	var cost := knowledge_cost(stat_id)
	if cost < 0 or cost > knowledge:
		return false
	knowledge -= cost
	knowledge_tiers[stat_id] = knowledge_tier(stat_id) + 1
	return true


func is_unlocked(outpost_id: String) -> bool:
	return unlocked_outposts.has(outpost_id)


func unlock_outpost(outpost_id: String) -> void:
	if not unlocked_outposts.has(outpost_id):
		unlocked_outposts.append(outpost_id)


func load_profile() -> void:
	pass


func save_profile() -> void:
	pass
