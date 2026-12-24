class_name Chassis
extends RefCounted

# The eight stats bought with upgrade points at outposts (for the run) and
# with Knowledge on the title screen (for good, at a fifth of the strength),
# what they do to the car, and what they cost. See design/PLAN.md. Owned by
# the run-spine-and-economy area.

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

# id, title, what one chassis tier adds as a fraction of the base value, the
# words for that gain, and a line saying what the stat is for.
const STATS: Array[Dictionary] = [
	{"id": TOP_SPEED, "title": "Top Speed", "per_tier": 0.05, "gain": "top speed", "blurb": "The car runs faster flat out."},
	{"id": ACCELERATION, "title": "Acceleration", "per_tier": 0.06, "gain": "acceleration", "blurb": "The engine pulls harder."},
	{"id": HANDLING, "title": "Handling", "per_tier": 0.05, "gain": "steering response", "blurb": "The nose turns in quicker and holds a tighter line at speed."},
	{"id": MAX_HEALTH, "title": "Max Health", "per_tier": 0.12, "gain": "max hull", "blurb": "The hull takes more before it breaks."},
	{"id": TYRE_HEAT, "title": "Tyre Heat", "per_tier": 0.08, "gain": "tyre heat", "blurb": "Tyres soak up more heat in a long drift, and pour out more smoke."},
	{"id": NITRO_TANKS, "title": "Nitro Tanks", "per_tier": 0.2, "gain": "nitro tanks", "blurb": "More tanks carried, and more of them full when a round starts."},
	{"id": NITRO_BURN, "title": "Nitro Burn", "per_tier": 0.1, "gain": "nitro burn time", "blurb": "Each tank burns for longer."},
	{"id": SCRAP_PULL, "title": "Scrap Pull", "per_tier": 0.15, "gain": "scrap pull range", "blurb": "Scrap flies to the car from further away."},
]

# How much of a handling tier reaches front grip. The rest of it goes to the
# steering (lock at speed, steering speed, yaw response), which is what makes
# the car feel sharper without making it harder to break the tail loose.
const HANDLING_GRIP_SHARE := 0.5

# --- What the costs are built on. Change these, not the costs. ---

# The level a player who keeps to the path parks at after a 20-minute round.
# An outpost pays one upgrade point per level. On the Desert's wave sheet,
# tools/census.gd (a car that cannot die, picking upgrades at random) is at
# level 25 by 6:00, 26 from 10:00 to 16:00 and 28 by 18:00. A railway depot's
# hoard is worth far more: the one it reached at 19:00 took it to level 66.
const TYPICAL_LEVEL_PER_ROUND := 30
# A full run is eight rounds and seven payouts: Hell ends at the final boss,
# not at an outpost.
const PAYING_ROUNDS_PER_FULL_RUN := 7
# The share of the chassis tree a full run's payouts buy.
const TREE_SHARE_PER_FULL_RUN := 0.5
# Runs to max the Knowledge tree, and how many payouts an average one of those
# runs collects before it ends (most end long before Hell).
const RUNS_TO_MAX_KNOWLEDGE := 30.0
const TYPICAL_PAID_ROUNDS_PER_RUN := 4.0
# A run started past the Desert is granted this share of what a typical
# player would have been paid by then.
const START_GRANT_SHARE := 0.6
# How a stat's total cost is spread over its five tiers.
const CHASSIS_COST_SHAPE: Array[float] = [4.0, 7.0, 10.0, 13.0, 18.0]
const KNOWLEDGE_COST_SHAPE: Array[float] = [1.0, 2.0, 3.0, 4.0, 5.0]
# Killing a nemesis: upgrade points paid at the next outpost, more for each
# later copy. Hell's has no outposts to unlock and pays Knowledge at once.
const NEMESIS_BONUS_POINTS := 15
const NEMESIS_BONUS_PER_TIER := 5
const HELL_NEMESIS_KNOWLEDGE := 5
# Knowledge added for beating the final boss.
const WIN_KNOWLEDGE := 10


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


# The multiplier a car gets from a run's chassis and a profile's Knowledge.
# Either may be null.
static func multiplier_for(id: String, run: RunState, profile: Profile) -> float:
	return multiplier(
		id,
		run.chassis_tier(id) if run != null else 0,
		profile.knowledge_tier(id) if profile != null else 0,
	)


# Multiplies the chassis and Knowledge tiers into stats already derived from
# the round's upgrades, so they stack on top of whatever mods are fitted.
static func apply(stats: Upgrades.Stats, run: RunState, profile: Profile) -> void:
	stats.top_speed *= multiplier_for(TOP_SPEED, run, profile)
	stats.engine_accel *= multiplier_for(ACCELERATION, run, profile)
	var handling := multiplier_for(HANDLING, run, profile)
	stats.grip_front *= 1.0 + (handling - 1.0) * HANDLING_GRIP_SHARE
	stats.steer_lock_high *= handling
	stats.steer_speed *= handling
	stats.yaw_response *= handling
	stats.max_hp = roundf(stats.max_hp * multiplier_for(MAX_HEALTH, run, profile))
	stats.tyre_heat_capacity *= multiplier_for(TYRE_HEAT, run, profile)
	# Tanks come whole. What is left over of the tanks started with is charge
	# already in the next one, so every tier shows, Knowledge tiers included.
	var tanks := multiplier_for(NITRO_TANKS, run, profile)
	stats.nitro_max_tanks = int(floor(float(stats.nitro_max_tanks) * tanks + 0.0001))
	stats.nitro_start_tanks *= tanks
	stats.nitro_seconds *= multiplier_for(NITRO_BURN, run, profile)
	stats.magnet_radius *= multiplier_for(SCRAP_PULL, run, profile)


# "+15% top speed", for a stat at the given tiers. A tier counts as a fifth
# when it is a Knowledge tier.
static func gain_text(id: String, chassis_tier: int, knowledge_tier: int) -> String:
	var percent := (multiplier(id, chassis_tier, knowledge_tier) - 1.0) * 100.0
	var number := "%d" % int(round(percent)) if is_equal_approx(percent, round(percent)) else "%.1f" % percent
	return "+%s%% %s" % [number, stat(id).get("gain", "")]


# --- Costs ---

static func typical_full_run_points() -> int:
	return TYPICAL_LEVEL_PER_ROUND * PAYING_ROUNDS_PER_FULL_RUN


# Upgrade points to take a chassis stat from `tier` to the next, or -1 at the top.
static func chassis_cost(tier: int) -> int:
	var per_stat := float(typical_full_run_points()) / TREE_SHARE_PER_FULL_RUN / float(STATS.size())
	return _shaped_cost(CHASSIS_COST_SHAPE, tier, per_stat)


# Knowledge to take a Knowledge stat from `tier` to the next, or -1 at the top.
static func knowledge_cost(tier: int) -> int:
	var per_run := TYPICAL_PAID_ROUNDS_PER_RUN * float(TYPICAL_LEVEL_PER_ROUND) / float(RunState.POINTS_PER_KNOWLEDGE)
	return _shaped_cost(KNOWLEDGE_COST_SHAPE, tier, RUNS_TO_MAX_KNOWLEDGE * per_run / float(STATS.size()))


static func chassis_tree_cost() -> int:
	var total := 0
	for tier in MAX_TIER:
		total += chassis_cost(tier)
	return total * STATS.size()


static func knowledge_tree_cost() -> int:
	var total := 0
	for tier in MAX_TIER:
		total += knowledge_cost(tier)
	return total * STATS.size()


static func _shaped_cost(shape: Array[float], tier: int, per_stat_total: float) -> int:
	if tier < 0 or tier >= MAX_TIER:
		return -1
	var weight := 0.0
	for share in shape:
		weight += share
	return maxi(1, roundi(per_stat_total * shape[tier] / weight))


# Upgrade points granted to a run that starts in the given biome.
static func start_grant(biome_index: int) -> int:
	return roundi(START_GRANT_SHARE * float(maxi(0, biome_index) * TYPICAL_LEVEL_PER_ROUND))


# Upgrade points for killing a nemesis. `tier` counts the copies: 1 is the one
# that arrives at midnight.
static func nemesis_bonus(tier: int) -> int:
	return NEMESIS_BONUS_POINTS + NEMESIS_BONUS_PER_TIER * maxi(0, tier - 1)
