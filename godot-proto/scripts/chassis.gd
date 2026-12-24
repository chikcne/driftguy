class_name Chassis
extends RefCounted

# The eight stats bought with upgrade points at outposts (for the run) and
# with Knowledge on the title screen (for good, at a fifth of the strength).
# See design/PLAN.md. Owned by the run-spine-and-economy area, which sets the
# numbers and applies them to the car.

const MAX_TIER := 5
const KNOWLEDGE_SHARE := 0.2 # a Knowledge tier is worth this much of a chassis tier

const TOP_SPEED := "top_speed"
const ACCELERATION := "acceleration"
const HANDLING := "handling"
const MAX_HEALTH := "max_health"
const TYRE_HEAT := "tyre_heat"
const NITRO_TANKS := "nitro_tanks"
const NITRO_BURN := "nitro_burn"
const SCRAP_PULL := "scrap_pull"

# id, title, and what one chassis tier adds as a fraction of the base value.
const STATS: Array[Dictionary] = [
	{"id": TOP_SPEED, "title": "Top Speed", "per_tier": 0.05},
	{"id": ACCELERATION, "title": "Acceleration", "per_tier": 0.06},
	{"id": HANDLING, "title": "Handling", "per_tier": 0.05},
	{"id": MAX_HEALTH, "title": "Max Health", "per_tier": 0.12},
	{"id": TYRE_HEAT, "title": "Tyre Heat", "per_tier": 0.08},
	{"id": NITRO_TANKS, "title": "Nitro Tanks", "per_tier": 0.2},
	{"id": NITRO_BURN, "title": "Nitro Burn", "per_tier": 0.1},
	{"id": SCRAP_PULL, "title": "Scrap Pull", "per_tier": 0.15},
]


static func stat_ids() -> Array[String]:
	var ids: Array[String] = []
	for stat in STATS:
		ids.append(stat["id"])
	return ids


static func stat(id: String) -> Dictionary:
	for entry in STATS:
		if entry["id"] == id:
			return entry
	return {}


# What a stat's base value is multiplied by, given its chassis tier this run
# and its permanent Knowledge tier.
static func multiplier(id: String, chassis_tier: int, knowledge_tier: int) -> float:
	var per_tier: float = stat(id).get("per_tier", 0.0)
	return 1.0 + per_tier * (float(chassis_tier) + KNOWLEDGE_SHARE * float(knowledge_tier))
