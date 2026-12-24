class_name Upgrades
extends RefCounted

# Everything bolted on at a level-up, and the stats that come out of it.
#
#   Weapons      six tiers each. A tier changes one thing (count, rate, size or
#                damage) and the same thing never comes twice in a row.
#   Smokes       the four compounds that colour the tyre smoke (SmokeMixtures).
#   Mods         chassis, smoke and armory upgrades. Armory mods act on every
#                weapon at once.
#   Evolutions   one pick each, offered as soon as a weapon is at its top tier
#                and its partner is owned. They take no slot.
#   Overtune     the filler once nothing else is left to offer; it stacks
#                without limit. Field Repair fills what is still empty.
#
# A card shows a recording of the upgrade at work (UpgradeClip) and short,
# numbers-first stat lines from describe() (or describe_fitted() on the build
# screen). What the card already draws is not repeated in words: the tier is
# pips, weapon progress is gauges, an evolution's partner is an emblem, and the
# video shows the visual effect. World reactions (fire on oil, fire on frost,
# arcs through shock smoke or a net) happen where they can be seen and are
# listed nowhere.

const RARITY_COMMON := "common"
const RARITY_RARE := "rare"

const RARITY_WEIGHTS := {
	RARITY_COMMON: 1.0,
	RARITY_RARE: 0.30,
}

const WEAPON_SLOTS := 4
const SMOKE_SLOTS := SmokeMixtures.MAX_COMPOUNDS
const MOD_SLOTS := 6
const SLOT_NONE := ""
const SLOT_WEAPON := "weapon"
const SLOT_SMOKE := "smoke"
const SLOT_MOD := "mod"

# Level-up roll
const OWNED_WEIGHT := 2.5 # an upgrade already on the car comes up this much more often
const COMBO_WEIGHT := 1.5 # the partner an owned weapon is waiting on for its evolution
const MILESTONE_LEVELS := 5 # every such player level promises a rare card

# Compounds
const EMBER_DAMAGE := [0.0, 30.0, 50.0, 75.0]
const EMBER_RADIUS := [0.0, 6.0, 7.5, 9.0]
const TOXIC_DPS := [0.0, 5.0, 9.0, 14.0]
const STATIC_JOLT_DAMAGE := [0.0, 22.0, 32.0, 44.0]
const STATIC_CHARGE_RATE := [0.0, 1.0, 1.4, 1.9]
const COOLANT_CHILL := [0.0, 0.25, 0.25, 0.25]
const COOLANT_SEIZE_DURATION := [0.0, 0.9, 1.3, 1.8]
const STEAM_DAMAGE := 35.0 # fire flashing frost smoke into steam
const STEAM_RADIUS := 5.5
const SHATTER_DAMAGE := [0.0, 32.0, 50.0, 72.0] # a frozen raider taking a solid hit
const SHATTER_RADIUS := 4.5
const CLOUD_BOLT_RADIUS := 4.5 # bolts a cloud fires by itself (MixDef.spark_interval)

# Weapon tier tables. Index 0 is "not owned".
const WEAPON_TIERS := 6

const GUN_BARRELS := [0, 1, 2, 2, 2, 3, 3]
const GUN_FIRE_RATE := [0.0, 6.0, 6.0, 8.0, 8.0, 8.0, 10.0]
const GUN_DAMAGE := [0.0, 7.0, 7.0, 7.0, 10.0, 10.0, 10.0]
const GUN_PIERCE := [0, 0, 0, 0, 0, 0, 1]

const RAM_FRONT_ARMOR := [0.0, 16.0, 22.0, 22.0, 28.0, 28.0, 34.0]
const RAM_FRONT_BONUS := [0.0, 12.0, 12.0, 20.0, 20.0, 30.0, 40.0]
const RAM_PLOW_MASS := [1.0, 2.8, 2.8, 4.0, 4.0, 5.4, 7.0]
const RAM_PLOW_WEDGE := [0.0, 0.30, 0.30, 0.40, 0.40, 0.50, 0.60]
const RAM_PLOW_LIFT := [0.0, 0.08, 0.08, 0.12, 0.12, 0.16, 0.20]

const MINE_INTERVAL := [0.0, 3.0, 2.4, 2.4, 1.9, 1.9, 1.6]
const MINE_RADIUS := [0.0, 4.8, 4.8, 5.8, 5.8, 6.8, 6.8]
const MINE_DAMAGE := [0.0, 40.0, 40.0, 50.0, 50.0, 62.0, 62.0]
const MINE_TRIGGER := [0.0, 1.45, 1.45, 1.45, 1.45, 1.45, 2.4]
const MINE_FUSE := 4.0

const GRENADE_INTERVAL := [0.0, 2.5, 2.0, 2.0, 1.6, 1.6, 1.3]
const GRENADE_RADIUS := [0.0, 4.5, 4.5, 5.4, 5.4, 6.4, 6.4]
const GRENADE_DAMAGE := [0.0, 34.0, 34.0, 44.0, 44.0, 56.0, 56.0]
const GRENADE_FUSE := 1.5

const NET_INTERVAL := [0.0, 4.0, 4.0, 4.0, 3.3, 3.3, 3.3]
const NET_RADIUS := [0.0, 6.4, 8.0, 8.0, 8.0, 9.8, 9.8]
const NET_DURATION := [0.0, 2.2, 2.2, 3.0, 3.0, 3.0, 3.8]
const NET_VULN := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3]
const NET_MIN_RANGE := 2.0
const NET_MAX_RANGE := 15.0

const OIL_SLIP := [0.0, 0.80, 0.80, 0.88, 0.88, 0.96, 0.96]
const OIL_SPIN_TORQUE := [0.0, 7.0, 7.0, 10.5, 10.5, 14.5, 14.5]
const OIL_LIFE := [0.0, 7.5, 9.5, 9.5, 11.5, 11.5, 14.0]
const OIL_WIDTH := [0.0, 1.35, 1.35, 1.60, 1.60, 1.85, 2.10]
const BURNING_OIL_BASE_DPS := 24.0
const BURNING_OIL_PER_TIER := 4.0
const BURNING_OIL_FLAME_SHARE := 0.65

const FLAME_MIN_UPGRADES := 4
const FLAME_DPS := [0.0, 28.0, 38.0, 38.0, 50.0, 50.0, 64.0]
const FLAME_RANGE := [0.0, 12.5, 12.5, 15.0, 15.0, 17.5, 17.5]
const FLAME_ARC := [0.0, 0.42, 0.42, 0.42, 0.50, 0.50, 0.58]
const FLAME_BURN_DPS := [0.0, 9.0, 13.0, 13.0, 18.0, 18.0, 24.0]

const SAW_COUNT := [0, 2, 3, 3, 3, 4, 4]
const SAW_ORBIT := [0.0, 4.2, 4.2, 5.0, 5.0, 5.0, 5.6]
const SAW_SPEED := [0.0, 3.0, 3.0, 3.6, 3.6, 3.6, 4.2] # radians a second
const SAW_DAMAGE := [0.0, 12.0, 12.0, 12.0, 17.0, 17.0, 23.0]

const COIL_INTERVAL := [0.0, 2.4, 2.4, 2.0, 2.0, 1.7, 1.7]
const COIL_JUMPS := [0, 2, 3, 3, 4, 4, 5] # raiders struck by one discharge
const COIL_DAMAGE := [0.0, 22.0, 22.0, 30.0, 30.0, 40.0, 40.0]
const COIL_RANGE := [0.0, 16.0, 16.0, 16.0, 19.0, 19.0, 22.0]
const COIL_STAGGER := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9]
const COIL_DRIFT_BOOST := 1.5 # a full slide charges the coil this much faster again

const ROCKET_INTERVAL := [0.0, 3.2, 2.6, 2.6, 2.6, 2.1, 2.1]
const ROCKET_COUNT := [0, 1, 1, 2, 2, 2, 3]
const ROCKET_DAMAGE := [0.0, 45.0, 45.0, 45.0, 60.0, 60.0, 60.0]
const ROCKET_RADIUS := [0.0, 3.6, 3.6, 3.6, 4.4, 4.4, 4.4]

# What a weapon's tiers move, as the gauges on its card: [gauge, table]. The
# INTERVAL tables count seconds between shots, so less is more.
const TIER_GAUGES := {
	"gun": [["count", GUN_BARRELS], ["rate", GUN_FIRE_RATE], ["damage", GUN_DAMAGE], ["pierce", GUN_PIERCE]],
	"ram": [["armor", RAM_FRONT_ARMOR], ["damage", RAM_FRONT_BONUS]],
	"mines": [["interval", MINE_INTERVAL], ["size", MINE_RADIUS], ["damage", MINE_DAMAGE], ["reach", MINE_TRIGGER]],
	"grenades": [["interval", GRENADE_INTERVAL], ["size", GRENADE_RADIUS], ["damage", GRENADE_DAMAGE]],
	"net": [["interval", NET_INTERVAL], ["size", NET_RADIUS], ["time", NET_DURATION], ["damage", NET_VULN]],
	"oil": [["time", OIL_LIFE], ["size", OIL_WIDTH]],
	"flamethrower": [["damage", FLAME_DPS], ["reach", FLAME_RANGE], ["size", FLAME_ARC]],
	"saws": [["count", SAW_COUNT], ["size", SAW_ORBIT], ["damage", SAW_DAMAGE]],
	"coil": [["interval", COIL_INTERVAL], ["count", COIL_JUMPS], ["damage", COIL_DAMAGE], ["reach", COIL_RANGE]],
	"rockets": [["interval", ROCKET_INTERVAL], ["count", ROCKET_COUNT], ["damage", ROCKET_DAMAGE], ["size", ROCKET_RADIUS]],
}

# Chassis, smoke and armory mod step constants (shared by derive_stats and card text).
const ENGINE_ACCEL := 0.12
const GEARING_SPEED := 0.08
const STEER_SPEED_BONUS := 0.15
const STEER_YAW_BONUS := 0.07
const MAGNET_RANGE := 0.40
const FAN_SPREAD := 0.16
const FAN_POWER_BASE := 6.0
const FAN_POWER_STEP := 3.5
const LINGER_LIFE := 0.25
const HOTLOADS_DAMAGE := 0.10
const BELTFEED_COOLDOWN := 0.07
const OVERBORE_AREA := 0.08
const DYNAMO_HASTE := 0.10
const SALVO_EXTRA := [0, 1, 2]
const SIFTER_XP := 0.10
const OVERTUNE_BONUS := 0.03
const RICH_VOLUME := 0.35
const RICH_DAMAGE := 0.25
const AFTERBURNER_TANKS := [0, 1, 2]
const AFTERBURNER_DPS := 70.0

# Evolutions
const LEAD_STORM_BARRELS := 2
const LEAD_STORM_PIERCE := 2
const LEAD_STORM_DAMAGE := 1.3
const SEEKER_MINE_RANGE := 10.0
const SEEKER_MINE_TRIGGER := 1.6
const SEEKER_MINE_DAMAGE := 1.25
const CLUSTER_COUNT := 6
const CLUSTER_RADIUS := 4.0
const CLUSTER_DAMAGE := 38.0
const CLUSTER_FUSE_MIN := 0.72
const CLUSTER_FUSE_MAX := 0.96
const ACID_WEB_DPS := 24.0
const ACID_WEB_HOLD := 1.0
const NAPALM_IGNITE_SECONDS := 0.3 # how often the trail behind the car is lit
const HELLMOUTH_REACH := 1.3
const HELLMOUTH_ARC := 1.3
const HELLMOUTH_BLAST_DAMAGE := 45.0
const HELLMOUTH_BLAST_RADIUS := 5.0
const JUGGERNAUT_SHOCK_DAMAGE := 30.0
const JUGGERNAUT_SHOCK_RADIUS := 5.5
const THUNDERHEAD_STRIKES := 5
const TANKBUSTER_DIRECT := 3.0

const BASE_NITROUS_MAX_TANKS := 6
const BASE_NITROUS_START_TANKS := 2
const PATCH_HEAL := 35.0
const ARMOR_HP := 25.0

const CATEGORY_COLORS := {
	"car": Color("#f2a03a"),
	"smoke": Color("#f4ecdc"),
	"compound": Color("#b48cff"),
	"armory": Color("#8fd0e6"),
	"weapon": Color("#ffd45e"),
	"evolution": Color("#ff7fb8"),
	"tune": Color("#8fd0e6"),
	"repair": Color("#6fe08a"),
}

const CATEGORY_LABELS := {
	"car": "CHASSIS",
	"smoke": "SMOKE",
	"compound": "COMPOUND",
	"armory": "ARMORY",
	"weapon": "WEAPON",
	"evolution": "EVOLUTION",
	"tune": "OVERTUNE",
	"repair": "REPAIR",
}

const HEAL_ON_PICK := {
	"armor": ARMOR_HP,
	"patch": PATCH_HEAL,
}

const WEAPON_IDS: Array[String] = ["gun", "ram", "mines", "grenades", "net", "oil", "flamethrower", "saws", "coil", "rockets"]

# [id, name, weapon, partner, what it does]
const EVOLUTIONS := [
	["evo_gun", "Lead Storm", "gun", "beltfeed", "+2 barrels · +30% dmg\n+2 pierce"],
	["evo_ram", "Juggernaut", "ram", "armor", "No front hull dmg\n30 dmg shockwave on ram"],
	["evo_mines", "Seeker Mines", "mines", "magnet", "Homing (10m) · +25% dmg\n+60% trigger range"],
	["evo_grenades", "Cluster Bombs", "grenades", "overbore", "Splits into 6 bomblets\n38 dmg each"],
	["evo_net", "Acid Web", "net", "toxic", "Netted take 24 dmg/s\n+1.0s hold time"],
	["evo_oil", "Napalm Trail", "oil", "ember", "Auto-ignites oil trail\n48+ burn dmg/s"],
	["evo_flamethrower", "Hellmouth", "flamethrower", "rich", "+30% reach & cone\nBurning kills explode (45 dmg)"],
	["evo_saws", "Whirlwind", "saws", "steering", "2× blades (outer ring)\n1.7× outer orbit"],
	["evo_coil", "Thunderhead", "coil", "static", "+5 bonus strikes\non raiders in smoke"],
	["evo_rockets", "Tankbuster", "rockets", "hotloads", "3× direct-hit dmg\nBlast ignites raiders"],
]

class UpgradeDef:
	extends RefCounted
	var id: String
	var name: String
	var category: String
	var glyph: String
	var max_level: int # 9999 for the ones that stack without limit (patch, overtune)
	var rarity: String
	var min_upgrades: int
	var requires_any: Array[String]
	var tags: Array[String]
	var evolves := "" # evolutions: the weapon this is the evolved form of
	var partner := "" # evolutions: the upgrade that has to be owned as well
	var evolution_text := ""

	func _init(
		p_id: String,
		p_name: String,
		p_cat: String,
		p_glyph: String,
		p_max: int,
		p_rarity: String = RARITY_COMMON,
		p_requires_any: Array[String] = [],
		p_tags: Array[String] = [],
		p_min_upgrades: int = 0,
	) -> void:
		id = p_id
		name = p_name
		category = p_cat
		glyph = p_glyph
		max_level = p_max
		rarity = p_rarity
		min_upgrades = p_min_upgrades
		requires_any = p_requires_any
		tags = p_tags

	func slot() -> String:
		match category:
			"weapon": return SLOT_WEAPON
			"compound": return SLOT_SMOKE
			"car", "smoke", "armory": return SLOT_MOD
		return SLOT_NONE

	func is_evolution() -> bool:
		return category == "evolution"

	func is_unlocked(levels: Dictionary) -> bool:
		if is_evolution():
			return int(levels.get(evolves, 0)) >= WEAPON_TIERS and int(levels.get(partner, 0)) > 0
		if min_upgrades > 0 and Upgrades.total_upgrades_acquired(levels) < min_upgrades:
			return false
		return requires_any.is_empty() or Upgrades.owns_any(levels, requires_any)

	# Whether a level-up may put this on a card: not maxed, unlocked, and
	# either already on the car or with a free slot to go into.
	func can_offer(levels: Dictionary) -> bool:
		var owned: int = int(levels.get(id, 0))
		if owned >= max_level or not is_unlocked(levels):
			return false
		var kind := slot()
		if owned > 0 or kind == SLOT_NONE:
			return true
		return Upgrades.slots_used(levels, kind) < Upgrades.slot_limit(kind)

	func roll_weight(levels: Dictionary) -> float:
		var weight: float = float(RARITY_WEIGHTS.get(rarity, 1.0))
		if int(levels.get(id, 0)) > 0:
			return weight * OWNED_WEIGHT
		if Upgrades.completes_combo(self, levels):
			weight *= COMBO_WEIGHT
		return weight

	# What picking this level adds, kept short and numbers-first (the clip shows
	# the visual effect, and pips/emblems/gauges carry tier and recipe info).
	func describe(next_level: int) -> String:
		if is_evolution():
			return evolution_text
		if category == "weapon":
			return Upgrades.describe_weapon_tier(id, clampi(next_level, 1, WEAPON_TIERS))
		var lv := maxi(1, next_level)
		match id:
			"engine":
				return "+%d%% acceleration" % int(round(ENGINE_ACCEL * 100.0))
			"gearing":
				return "+%d%% top speed" % int(round(GEARING_SPEED * 100.0))
			"steering":
				return "+%d%% steer speed\n+%d%% turn rate" % [int(round(STEER_SPEED_BONUS * 100.0)), int(round(STEER_YAW_BONUS * 100.0))]
			"armor":
				return "+%d max hull\nRepair +%d hull" % [int(ARMOR_HP), int(ARMOR_HP)]
			"magnet":
				return "+%d%% pickup range" % int(round(MAGNET_RANGE * 100.0))
			"sifter":
				return "+%d%% scrap XP" % int(round(SIFTER_XP * 100.0))
			"overdrive":
				var added := int(AFTERBURNER_TANKS[mini(lv, 2)]) - int(AFTERBURNER_TANKS[mini(lv - 1, 2)])
				var tank_word := "tank" if added == 1 else "tanks"
				if lv == 1:
					return "+%d nitrous %s\nNitrous burn: %d dmg/s" % [added, tank_word, int(AFTERBURNER_DPS)]
				return "+%d nitrous %s" % [added, tank_word]
			"rich":
				return "+%d%% smoke volume\n+%d%% smoke dmg" % [int(round(RICH_VOLUME * 100.0)), int(round(RICH_DAMAGE * 100.0))]
			"fan":
				var spread := int(round(FAN_SPREAD * 100.0))
				if lv == 1:
					return "+%d%% smoke spread\nPushes smoke outward" % spread
				var prev_power := FAN_POWER_BASE + FAN_POWER_STEP * float(lv - 1)
				var next_power := FAN_POWER_BASE + FAN_POWER_STEP * float(lv)
				return "+%d%% smoke spread\n+%d%% fan push" % [spread, Upgrades._pct_up(prev_power, next_power)]
			"linger":
				return "+%d%% smoke duration" % int(round(LINGER_LIFE * 100.0))
			"ember":
				var ci := clampi(lv, 1, EMBER_DAMAGE.size() - 1)
				if ci == 1:
					return "Explode on death: %d dmg" % int(EMBER_DAMAGE[1])
				return "Death blast: %d → %d dmg\n+%d%% blast radius" % [
					int(EMBER_DAMAGE[ci - 1]),
					int(EMBER_DAMAGE[ci]),
					Upgrades._pct_up(EMBER_RADIUS[ci - 1], EMBER_RADIUS[ci]),
				]
			"toxic":
				var ci := clampi(lv, 1, TOXIC_DPS.size() - 1)
				if ci == 1:
					return "Clings 3s: %d dmg/s" % int(TOXIC_DPS[1])
				return "Clings 3s: %d → %d dmg/s" % [int(TOXIC_DPS[ci - 1]), int(TOXIC_DPS[ci])]
			"static":
				var ci := clampi(lv, 1, STATIC_JOLT_DAMAGE.size() - 1)
				if ci == 1:
					return "Jolts & arcs: %d dmg" % int(STATIC_JOLT_DAMAGE[1])
				return "Jolt: %d → %d dmg\n+%d%% charge rate" % [
					int(STATIC_JOLT_DAMAGE[ci - 1]),
					int(STATIC_JOLT_DAMAGE[ci]),
					Upgrades._pct_up(STATIC_CHARGE_RATE[ci - 1], STATIC_CHARGE_RATE[ci]),
				]
			"coolant":
				var ci := clampi(lv, 1, COOLANT_SEIZE_DURATION.size() - 1)
				if ci == 1:
					return "Slows %d%%, freezes %.1fs\nHit to shatter: %d dmg" % [
						int(round(COOLANT_CHILL[1] * 100.0)),
						float(COOLANT_SEIZE_DURATION[1]),
						int(SHATTER_DAMAGE[1]),
					]
				return "Freeze: %.1f → %.1fs\nShatter: %d → %d dmg" % [
					float(COOLANT_SEIZE_DURATION[ci - 1]),
					float(COOLANT_SEIZE_DURATION[ci]),
					int(SHATTER_DAMAGE[ci - 1]),
					int(SHATTER_DAMAGE[ci]),
				]
			"hotloads":
				return "+%d%% all weapon dmg" % int(round(HOTLOADS_DAMAGE * 100.0))
			"beltfeed":
				return "-%d%% all weapon cooldowns" % int(round(BELTFEED_COOLDOWN * 100.0))
			"overbore":
				return "+%d%% weapon area & reach" % int(round(OVERBORE_AREA * 100.0))
			"dynamo":
				var step := int(round(DYNAMO_HASTE * 100.0))
				if lv == 1:
					return "+%d%% fire rate\nwhile drifting" % step
				return "Drift fire rate:\n+%d%% → +%d%%" % [step * (lv - 1), step * lv]
			"salvo":
				return "+1 barrel, mine, grenade,\nrocket, blade & arc"
			"overtune":
				return "+%d%% weapon & smoke dmg" % int(round(OVERTUNE_BONUS * 100.0))
			"patch":
				return "Repair +%d hull" % int(PATCH_HEAL)
		return ""

	# Current cumulative power of a fitted upgrade, for the build screen tiles.
	func describe_fitted(owned_level: int) -> String:
		if is_evolution():
			return evolution_text
		var lv := maxi(1, owned_level)
		if category == "weapon":
			return Upgrades.describe_weapon_fitted(id, clampi(lv, 1, WEAPON_TIERS))
		match id:
			"engine":
				return "+%d%% acceleration" % int(round(ENGINE_ACCEL * 100.0 * float(lv)))
			"gearing":
				return "+%d%% top speed" % int(round(GEARING_SPEED * 100.0 * float(lv)))
			"steering":
				return "+%d%% steer speed\n+%d%% turn rate" % [
					int(round(STEER_SPEED_BONUS * 100.0 * float(lv))),
					int(round(STEER_YAW_BONUS * 100.0 * float(lv))),
				]
			"armor":
				return "+%d max hull" % int(ARMOR_HP * float(lv))
			"magnet":
				return "+%d%% pickup range" % int(round(MAGNET_RANGE * 100.0 * float(lv)))
			"sifter":
				return "+%d%% scrap XP" % int(round(SIFTER_XP * 100.0 * float(lv)))
			"overdrive":
				var tanks := int(AFTERBURNER_TANKS[mini(lv, 2)])
				return "+%d nitrous %s\nNitrous burn: %d dmg/s" % [tanks, "tank" if tanks == 1 else "tanks", int(AFTERBURNER_DPS)]
			"rich":
				return "+%d%% smoke volume\n+%d%% smoke dmg" % [
					int(round(RICH_VOLUME * 100.0 * float(lv))),
					int(round(RICH_DAMAGE * 100.0 * float(lv))),
				]
			"fan":
				return "+%d%% smoke spread\nPushes smoke outward" % int(round(FAN_SPREAD * 100.0 * float(lv)))
			"linger":
				return "+%d%% smoke duration" % int(round(LINGER_LIFE * 100.0 * float(lv)))
			"ember":
				var ci := clampi(lv, 1, EMBER_DAMAGE.size() - 1)
				return "Death blast: %d dmg\n%.1fm radius" % [int(EMBER_DAMAGE[ci]), float(EMBER_RADIUS[ci])]
			"toxic":
				var ci := clampi(lv, 1, TOXIC_DPS.size() - 1)
				return "Clings 3s: %d dmg/s" % int(TOXIC_DPS[ci])
			"static":
				var ci := clampi(lv, 1, STATIC_JOLT_DAMAGE.size() - 1)
				if ci == 1:
					return "Jolts & arcs: %d dmg" % int(STATIC_JOLT_DAMAGE[1])
				return "Jolt: %d dmg\n%.1f× charge rate" % [int(STATIC_JOLT_DAMAGE[ci]), float(STATIC_CHARGE_RATE[ci])]
			"coolant":
				var ci := clampi(lv, 1, COOLANT_SEIZE_DURATION.size() - 1)
				return "%d%% slow · %.1fs freeze\nShatter: %d dmg" % [
					int(round(COOLANT_CHILL[ci] * 100.0)),
					float(COOLANT_SEIZE_DURATION[ci]),
					int(SHATTER_DAMAGE[ci]),
				]
			"hotloads":
				return "+%d%% all weapon dmg" % int(round(HOTLOADS_DAMAGE * 100.0 * float(lv)))
			"beltfeed":
				return "-%d%% all weapon cooldowns" % int(round(BELTFEED_COOLDOWN * 100.0 * float(lv)))
			"overbore":
				return "+%d%% weapon area & reach" % int(round(OVERBORE_AREA * 100.0 * float(lv)))
			"dynamo":
				return "Up to +%d%% fire rate\nwhile drifting" % int(round(DYNAMO_HASTE * 100.0 * float(lv)))
			"salvo":
				var bonus := int(SALVO_EXTRA[mini(lv, 2)])
				if bonus == 1:
					return "+1 barrel, mine, grenade,\nrocket, blade & arc"
				return "+%d barrels, mines, grenades,\nrockets, blades & arcs" % bonus
			"overtune":
				return "+%d%% weapon & smoke dmg" % int(round(OVERTUNE_BONUS * 100.0 * float(lv)))
		return describe(lv)


class Stats:
	extends RefCounted
	var engine_accel: float = 13.0
	var top_speed: float = 33.0
	var grip_front: float = 12.5
	var grip_rear: float = 11.0
	var steer_lock_low: float = 0.6
	var steer_lock_high: float = 0.26
	var steer_speed: float = 4.2
	var yaw_response: float = 1.0

	var max_hp: float = 100.0
	var magnet_radius: float = 15.0
	var xp_scale: float = 1.0
	var smoke_rate: float = 1.0
	var smoke_spread: float = 1.0
	var smoke_life: float = 1.0
	var smoke_damage: float = 20.0
	var fan_power: float = 0.0
	var fan_range: float = 0.0
	var ember_damage: float = 0.0
	var ember_radius: float = 0.0
	var toxic_dps: float = 0.0
	var static_jolt_damage: float = 0.0
	var static_charge_rate: float = 0.0
	var coolant_chill: float = 0.0
	var coolant_seize_duration: float = 0.0
	var steam_damage: float = 0.0
	var shatter_damage: float = 0.0
	var nitro_max_tanks: int = BASE_NITROUS_MAX_TANKS
	# Tanks a round starts with. The fraction is charge already in the next one.
	var nitro_start_tanks: float = float(BASE_NITROUS_START_TANKS)
	var nitro_seconds: float = 1.2 # how long one tank burns
	var tyre_heat_capacity: float = 1.0 # scales how much heat the tyres hold (CarBody.tyre_heat_capacity)
	var afterburner_dps: float = 0.0

	# How much faster every weapon cycles at full slide (Drift Dynamo).
	var drift_haste: float = 0.0

	var gun_barrels: int = 0
	var gun_fire_rate: float = 0.0
	var gun_damage: float = 0.0
	var gun_pierce: int = 0
	var ram_front_armor: float = 0.0
	var ram_front_bonus: float = 0.0
	var ram_plow_mass: float = 1.0
	var ram_plow_wedge: float = 0.0
	var ram_plow_lift: float = 0.0
	var ram_immune: bool = false # Juggernaut
	var ram_shock_damage: float = 0.0
	var ram_shock_radius: float = 0.0
	var explosive_count: int = 1
	var mine_interval: float = 0.0
	var mine_radius: float = 0.0
	var mine_damage: float = 0.0
	var mine_trigger: float = 0.0
	var mine_seek_range: float = 0.0 # Seeker Mines
	var grenade_interval: float = 0.0
	var grenade_radius: float = 0.0
	var grenade_damage: float = 0.0
	var cluster_count: int = 0 # Cluster Bombs
	var cluster_radius: float = 0.0
	var cluster_damage: float = 0.0
	var net_interval: float = 0.0
	var net_radius: float = 0.0
	var net_duration: float = 0.0
	var net_vuln: float = 0.0
	var net_dps: float = 0.0 # Acid Web
	var oil_slip: float = 0.0
	var oil_spin_torque: float = 0.0
	var oil_life: float = 0.0
	var oil_width: float = 0.0
	var oil_self_ignite: bool = false # Napalm Trail
	var burning_oil_dps: float = 0.0
	var flame_dps: float = 0.0
	var flame_range: float = 0.0
	var flame_arc: float = 0.0
	var flame_burn_dps: float = 0.0
	var burn_blast_damage: float = 0.0 # Hellmouth
	var burn_blast_radius: float = 0.0
	var saw_count: int = 0
	var saw_orbit: float = 0.0
	var saw_speed: float = 0.0
	var saw_damage: float = 0.0
	var saw_outer_ring: bool = false # Whirlwind
	var coil_interval: float = 0.0
	var coil_jumps: int = 0
	var coil_damage: float = 0.0
	var coil_range: float = 0.0
	var coil_stagger: float = 0.0
	var coil_storm_strikes: int = 0 # Thunderhead
	var rocket_interval: float = 0.0
	var rocket_count: int = 0
	var rocket_damage: float = 0.0
	var rocket_radius: float = 0.0
	var rocket_direct: float = 1.0 # Tankbuster
	var rocket_ignite: bool = false


static var _all_cache: Array[UpgradeDef] = []
static var _by_id: Dictionary = {} # String -> UpgradeDef
static var _patch_cache: UpgradeDef = null
static var _overtune_cache: UpgradeDef = null


static func all_upgrades() -> Array[UpgradeDef]:
	if _all_cache.is_empty():
		_all_cache = [
			# Chassis
			UpgradeDef.new("engine", "Supercharger", "car", "▲", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("gearing", "Top Gear", "car", "»", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("steering", "Quick Steering", "car", "↺", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("armor", "Scrap Plating", "car", "■", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("magnet", "Scrap Magnet", "car", "◎", 4, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("sifter", "Scrap Sifter", "car", "▤", 4, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("overdrive", "Afterburner", "car", "◈", 2, RARITY_RARE, [], ["car"]),

			# Smoke
			UpgradeDef.new("rich", "Thick Smoke", "smoke", "☁", 5, RARITY_COMMON, [], ["smoke"]),
			UpgradeDef.new("fan", "Turbine Fan", "smoke", "✣", 5, RARITY_COMMON, [], ["smoke"]),
			UpgradeDef.new("linger", "Lasting Smoke", "smoke", "≋", 4, RARITY_COMMON, [], ["smoke"]),

			# Compounds
			UpgradeDef.new("ember", "Ember Smoke", "compound", "✹", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("toxic", "Toxic Smoke", "compound", "☣", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("static", "Shock Smoke", "compound", "☈", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("coolant", "Frost Smoke", "compound", "❄", 3, RARITY_COMMON, [], ["compound"]),

			# Armory: mods that act on every weapon, so they need one to act on
			UpgradeDef.new("hotloads", "Hot Loads", "armory", "✸", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("beltfeed", "Belt Feed", "armory", "≡", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("overbore", "Big Bore", "armory", "◯", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("dynamo", "Drift Dynamo", "armory", "↻", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("salvo", "Twin Mounts", "armory", "⇶", 2, RARITY_RARE, ["gun", "mines", "grenades", "saws", "coil", "rockets"], ["armory"]),

			# Weapons
			UpgradeDef.new("gun", "Spiral Gun", "weapon", "✺", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "ballistic"]),
			UpgradeDef.new("ram", "Ram Plow", "weapon", "◢", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "melee"]),
			UpgradeDef.new("mines", "Road Mines", "weapon", "◉", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "explosive"]),
			UpgradeDef.new("grenades", "Frag Grenades", "weapon", "❂", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "explosive"]),
			UpgradeDef.new("net", "Capture Net", "weapon", "▦", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "control"]),
			UpgradeDef.new("oil", "Oil Slick", "weapon", "◆", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "control", "oil"]),
			UpgradeDef.new("flamethrower", "Flamethrower", "weapon", "✶", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "fire"], FLAME_MIN_UPGRADES),
			UpgradeDef.new("saws", "Saw Blades", "weapon", "❋", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "melee"]),
			UpgradeDef.new("coil", "Static Coil", "weapon", "↯", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "shock"]),
			UpgradeDef.new("rockets", "Seeker Rockets", "weapon", "➶", WEAPON_TIERS, RARITY_COMMON, [], ["weapon", "explosive"]),
		]
		for u in _all_cache:
			_by_id[u.id] = u
		for row: Array in EVOLUTIONS:
			var weapon: UpgradeDef = _by_id[row[2]]
			var evo := UpgradeDef.new(row[0], row[1], "evolution", weapon.glyph, 1, RARITY_COMMON, [], ["evolution"])
			evo.evolves = row[2]
			evo.partner = row[3]
			evo.evolution_text = row[4]
			_all_cache.append(evo)
			_by_id[evo.id] = evo
	return _all_cache


static func find(id: String) -> UpgradeDef:
	all_upgrades()
	return _by_id.get(id, null)


# The evolution of a weapon, or null.
static func evolution_of(weapon_id: String) -> UpgradeDef:
	for u in all_upgrades():
		if u.evolves == weapon_id:
			return u
	return null


# Whether this is the partner an owned weapon is waiting on for its evolution.
static func completes_combo(upgrade: UpgradeDef, levels: Dictionary) -> bool:
	return int(levels.get(upgrade.id, 0)) == 0 and not weapons_waiting_on(upgrade.id, levels).is_empty()


# Owned weapons, not evolved yet, whose evolution needs this upgrade.
static func weapons_waiting_on(upgrade_id: String, levels: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for u in all_upgrades():
		if u.partner == upgrade_id and int(levels.get(u.evolves, 0)) > 0 and int(levels.get(u.id, 0)) == 0:
			out.append(u.evolves)
	return out


# What a weapon's next tier moves, for the gauges on its card:
# [gauge, share before, share after], the shares out of the weapon's best tier.
static func tier_changes(id: String, tier: int) -> Array:
	var out := []
	if tier <= 1 or tier > WEAPON_TIERS or not TIER_GAUGES.has(id):
		return out
	for row: Array in TIER_GAUGES[id]:
		var table: Array = row[1]
		var before := float(table[tier - 1])
		var after := float(table[tier])
		var best := float(table[WEAPON_TIERS])
		if is_equal_approx(before, after):
			continue
		if row[0] == "interval":
			out.append(["rate", best / before, best / after])
		else:
			out.append([row[0], before / best, after / best])
	return out


static func patch_upgrade() -> UpgradeDef:
	if _patch_cache == null:
		_patch_cache = UpgradeDef.new("patch", "Field Repair", "repair", "✚", 9999)
	return _patch_cache


static func overtune_upgrade() -> UpgradeDef:
	if _overtune_cache == null:
		_overtune_cache = UpgradeDef.new("overtune", "Overtune", "tune", "∞", 9999)
	return _overtune_cache


static func owns_any(levels: Dictionary, ids: Array) -> bool:
	for id: String in ids:
		if int(levels.get(id, 0)) > 0:
			return true
	return false


static func slot_limit(slot_kind: String) -> int:
	match slot_kind:
		SLOT_WEAPON: return WEAPON_SLOTS
		SLOT_SMOKE: return SMOKE_SLOTS
	return MOD_SLOTS


# What sits in the slots of a kind, in slot order.
static func fitted(levels: Dictionary, slot_kind: String) -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	for u in all_upgrades():
		if u.slot() == slot_kind and int(levels.get(u.id, 0)) > 0:
			out.append(u)
	return out


static func slots_used(levels: Dictionary, slot_kind: String) -> int:
	return fitted(levels, slot_kind).size()


static func total_upgrades_acquired(levels: Dictionary) -> int:
	var total := 0
	for k in levels.keys():
		if k == "patch" or k == "overtune":
			continue
		total += int(levels[k])
	return total


static func empty_levels() -> Dictionary:
	var levels := { "patch": 0, "overtune": 0 }
	for u in all_upgrades():
		levels[u.id] = 0
	return levels


static func _pct_up(before: float, after: float) -> int:
	return int(round((after / before - 1.0) * 100.0))


static func _rate_up(before_interval: float, after_interval: float) -> int:
	return int(round((before_interval / after_interval - 1.0) * 100.0))


# Concise, numbers-first description for picking a weapon at `tier` (1..WEAPON_TIERS).
static func describe_weapon_tier(id: String, tier: int) -> String:
	var t := clampi(tier, 1, WEAPON_TIERS)
	if t == 1:
		match id:
			"gun":
				return "Sweeps 360°\n%d shots/s · %d dmg" % [int(GUN_FIRE_RATE[1]), int(GUN_DAMAGE[1])]
			"ram":
				return "%d armor · +%d ram dmg\nShoves wrecks & plants" % [int(RAM_FRONT_ARMOR[1]), int(RAM_FRONT_BONUS[1])]
			"mines":
				return "%d blast dmg · every %.1fs" % [int(MINE_DAMAGE[1]), MINE_INTERVAL[1]]
			"grenades":
				return "%d blast dmg · every %.1fs" % [int(GRENADE_DAMAGE[1]), GRENADE_INTERVAL[1]]
			"net":
				return "Traps crowds for %.1fs\nEvery %.1fs" % [NET_DURATION[1], NET_INTERVAL[1]]
			"oil":
				return "Raiders lose %d%% grip\nLasts %.1fs" % [int(round(float(OIL_SLIP[1]) * 100.0)), OIL_LIFE[1]]
			"flamethrower":
				return "Auto-aims nearest\n%d dmg/s · +%d burn/s" % [int(FLAME_DPS[1]), int(FLAME_BURN_DPS[1])]
			"saws":
				return "%d blades · %d dmg/hit" % [SAW_COUNT[1], int(SAW_DAMAGE[1])]
			"coil":
				return "%d arcs · %d dmg · %.1fs\n%.1f× charge drifting" % [COIL_JUMPS[1], int(COIL_DAMAGE[1]), COIL_INTERVAL[1], 1.0 + COIL_DRIFT_BOOST]
			"rockets":
				return "Hunts toughest raider\n%d dmg · every %.1fs" % [int(ROCKET_DAMAGE[1]), ROCKET_INTERVAL[1]]
		return ""
	var p := t - 1
	var lines: Array[String] = []
	match id:
		"gun":
			if GUN_BARRELS[t] > GUN_BARRELS[p]:
				lines.append("+%d barrel" % (GUN_BARRELS[t] - GUN_BARRELS[p]))
			if GUN_FIRE_RATE[t] > GUN_FIRE_RATE[p]:
				lines.append("+%d%% fire rate" % _pct_up(GUN_FIRE_RATE[p], GUN_FIRE_RATE[t]))
			if GUN_DAMAGE[t] > GUN_DAMAGE[p]:
				lines.append("+%d%% damage" % _pct_up(GUN_DAMAGE[p], GUN_DAMAGE[t]))
			if GUN_PIERCE[t] > GUN_PIERCE[p]:
				lines.append("+%d pierce" % (GUN_PIERCE[t] - GUN_PIERCE[p]))
		"ram":
			var armor_up := int(RAM_FRONT_ARMOR[t] - RAM_FRONT_ARMOR[p])
			var dmg_up := _pct_up(RAM_FRONT_BONUS[p], RAM_FRONT_BONUS[t]) if RAM_FRONT_BONUS[t] > RAM_FRONT_BONUS[p] else 0
			if armor_up > 0 and dmg_up > 0:
				lines.append("+%d armor · +%d%% ram dmg" % [armor_up, dmg_up])
			elif armor_up > 0:
				lines.append("+%d front armor" % armor_up)
			elif dmg_up > 0:
				lines.append("+%d%% ram dmg" % dmg_up)
			if RAM_PLOW_MASS[t] > RAM_PLOW_MASS[p]:
				lines.append("+%d%% plow force" % _pct_up(RAM_PLOW_MASS[p], RAM_PLOW_MASS[t]))
		"mines":
			if MINE_INTERVAL[t] < MINE_INTERVAL[p]:
				lines.append("+%d%% drop rate" % _rate_up(MINE_INTERVAL[p], MINE_INTERVAL[t]))
			if MINE_DAMAGE[t] > MINE_DAMAGE[p]:
				lines.append("+%d%% damage" % _pct_up(MINE_DAMAGE[p], MINE_DAMAGE[t]))
			if MINE_RADIUS[t] > MINE_RADIUS[p]:
				lines.append("+%d%% blast radius" % _pct_up(MINE_RADIUS[p], MINE_RADIUS[t]))
			if MINE_TRIGGER[t] > MINE_TRIGGER[p]:
				lines.append("+%d%% trigger range" % _pct_up(MINE_TRIGGER[p], MINE_TRIGGER[t]))
		"grenades":
			if GRENADE_INTERVAL[t] < GRENADE_INTERVAL[p]:
				lines.append("+%d%% throw rate" % _rate_up(GRENADE_INTERVAL[p], GRENADE_INTERVAL[t]))
			if GRENADE_DAMAGE[t] > GRENADE_DAMAGE[p]:
				lines.append("+%d%% damage" % _pct_up(GRENADE_DAMAGE[p], GRENADE_DAMAGE[t]))
			if GRENADE_RADIUS[t] > GRENADE_RADIUS[p]:
				lines.append("+%d%% blast radius" % _pct_up(GRENADE_RADIUS[p], GRENADE_RADIUS[t]))
		"net":
			if NET_RADIUS[t] > NET_RADIUS[p]:
				lines.append("+%d%% net radius" % _pct_up(NET_RADIUS[p], NET_RADIUS[t]))
			if NET_DURATION[t] > NET_DURATION[p]:
				lines.append("+%.1fs hold time" % (NET_DURATION[t] - NET_DURATION[p]))
			if NET_INTERVAL[t] < NET_INTERVAL[p]:
				lines.append("+%d%% fire rate" % _rate_up(NET_INTERVAL[p], NET_INTERVAL[t]))
			if NET_VULN[t] > NET_VULN[p]:
				lines.append("Netted take +%d%% dmg" % int(round((NET_VULN[t] - NET_VULN[p]) * 100.0)))
		"oil":
			if OIL_LIFE[t] > OIL_LIFE[p]:
				lines.append("+%.1fs duration" % (OIL_LIFE[t] - OIL_LIFE[p]))
			if OIL_WIDTH[t] > OIL_WIDTH[p]:
				lines.append("+%d%% width" % _pct_up(OIL_WIDTH[p], OIL_WIDTH[t]))
			if OIL_SPIN_TORQUE[t] > OIL_SPIN_TORQUE[p]:
				lines.append("+%d%% spin force" % _pct_up(OIL_SPIN_TORQUE[p], OIL_SPIN_TORQUE[t]))
		"flamethrower":
			var jet_up := _pct_up(FLAME_DPS[p], FLAME_DPS[t]) if FLAME_DPS[t] > FLAME_DPS[p] else 0
			var cone_up := _pct_up(FLAME_ARC[p], FLAME_ARC[t]) if FLAME_ARC[t] > FLAME_ARC[p] else 0
			if jet_up > 0 and cone_up > 0:
				lines.append("+%d%% dmg · +%d%% cone" % [jet_up, cone_up])
			elif jet_up > 0:
				lines.append("+%d%% jet dmg" % jet_up)
			if FLAME_BURN_DPS[t] > FLAME_BURN_DPS[p]:
				lines.append("+%d%% burn dmg" % _pct_up(FLAME_BURN_DPS[p], FLAME_BURN_DPS[t]))
			if FLAME_RANGE[t] > FLAME_RANGE[p]:
				lines.append("+%d%% reach" % _pct_up(FLAME_RANGE[p], FLAME_RANGE[t]))
		"saws":
			if SAW_COUNT[t] > SAW_COUNT[p]:
				lines.append("+%d blade" % (SAW_COUNT[t] - SAW_COUNT[p]))
			if SAW_DAMAGE[t] > SAW_DAMAGE[p]:
				lines.append("+%d%% damage" % _pct_up(SAW_DAMAGE[p], SAW_DAMAGE[t]))
			if SAW_ORBIT[t] > SAW_ORBIT[p] and SAW_SPEED[t] > SAW_SPEED[p]:
				lines.append("+%d%% orbit · +%d%% speed" % [_pct_up(SAW_ORBIT[p], SAW_ORBIT[t]), _pct_up(SAW_SPEED[p], SAW_SPEED[t])])
			elif SAW_ORBIT[t] > SAW_ORBIT[p]:
				lines.append("+%d%% orbit" % _pct_up(SAW_ORBIT[p], SAW_ORBIT[t]))
		"coil":
			var jumps_up := int(COIL_JUMPS[t]) - int(COIL_JUMPS[p])
			var reach_up := _pct_up(COIL_RANGE[p], COIL_RANGE[t]) if COIL_RANGE[t] > COIL_RANGE[p] else 0
			if COIL_DAMAGE[t] > COIL_DAMAGE[p]:
				lines.append("+%d%% damage" % _pct_up(COIL_DAMAGE[p], COIL_DAMAGE[t]))
			if COIL_INTERVAL[t] < COIL_INTERVAL[p]:
				lines.append("+%d%% charge rate" % _rate_up(COIL_INTERVAL[p], COIL_INTERVAL[t]))
			if jumps_up > 0 and reach_up > 0 and COIL_STAGGER[t] > COIL_STAGGER[p]:
				lines.append("+%d arc · +%d%% reach" % [jumps_up, reach_up])
			elif jumps_up > 0:
				lines.append("+%d arc jump" % jumps_up)
				if reach_up > 0:
					lines.append("+%d%% reach" % reach_up)
			elif reach_up > 0:
				lines.append("+%d%% reach" % reach_up)
			if COIL_STAGGER[t] > COIL_STAGGER[p]:
				lines.append("%.1fs stagger" % COIL_STAGGER[t])
		"rockets":
			if ROCKET_INTERVAL[t] < ROCKET_INTERVAL[p]:
				lines.append("+%d%% fire rate" % _rate_up(ROCKET_INTERVAL[p], ROCKET_INTERVAL[t]))
			if ROCKET_COUNT[t] > ROCKET_COUNT[p]:
				lines.append("+%d rocket" % (ROCKET_COUNT[t] - ROCKET_COUNT[p]))
			if ROCKET_DAMAGE[t] > ROCKET_DAMAGE[p]:
				lines.append("+%d%% damage" % _pct_up(ROCKET_DAMAGE[p], ROCKET_DAMAGE[t]))
			if ROCKET_RADIUS[t] > ROCKET_RADIUS[p]:
				lines.append("+%d%% blast radius" % _pct_up(ROCKET_RADIUS[p], ROCKET_RADIUS[t]))
	return "\n".join(lines)


# Current base stats of a fitted weapon at `tier`, for the build screen tiles.
static func describe_weapon_fitted(id: String, tier: int) -> String:
	var t := clampi(tier, 1, WEAPON_TIERS)
	match id:
		"gun":
			var base := "%d %s · %d/s · %d dmg" % [GUN_BARRELS[t], "barrel" if GUN_BARRELS[t] == 1 else "barrels", int(GUN_FIRE_RATE[t]), int(GUN_DAMAGE[t])]
			return "%s\n+%d pierce" % [base, GUN_PIERCE[t]] if GUN_PIERCE[t] > 0 else base
		"ram":
			return "%d armor · +%d ram dmg" % [int(RAM_FRONT_ARMOR[t]), int(RAM_FRONT_BONUS[t])]
		"mines":
			return "%d dmg · every %.1fs\n%.1fm blast" % [int(MINE_DAMAGE[t]), MINE_INTERVAL[t], MINE_RADIUS[t]]
		"grenades":
			return "%d dmg · every %.1fs\n%.1fm blast" % [int(GRENADE_DAMAGE[t]), GRENADE_INTERVAL[t], GRENADE_RADIUS[t]]
		"net":
			var base := "%.1fs hold · every %.1fs" % [NET_DURATION[t], NET_INTERVAL[t]]
			return "%s\nNetted +%d%% dmg" % [base, int(round(NET_VULN[t] * 100.0))] if NET_VULN[t] > 0.0 else base
		"oil":
			return "Raiders lose %d%% grip\nLasts %.1fs" % [int(round(float(OIL_SLIP[t]) * 100.0)), OIL_LIFE[t]]
		"flamethrower":
			return "%d dmg/s · +%d burn/s\n%.1fm reach" % [int(FLAME_DPS[t]), int(FLAME_BURN_DPS[t]), FLAME_RANGE[t]]
		"saws":
			return "%d blades · %d dmg/hit" % [SAW_COUNT[t], int(SAW_DAMAGE[t])]
		"coil":
			var base := "%d arcs · %d dmg · %.1fs" % [COIL_JUMPS[t], int(COIL_DAMAGE[t]), COIL_INTERVAL[t]]
			return "%s\n%.1fs stagger" % [base, COIL_STAGGER[t]] if COIL_STAGGER[t] > 0.0 else base
		"rockets":
			return "%d %s · %d dmg\nEvery %.1fs" % [ROCKET_COUNT[t], "rocket" if ROCKET_COUNT[t] == 1 else "rockets", int(ROCKET_DAMAGE[t]), ROCKET_INTERVAL[t]]
	return ""


# The numbers behind a weapon tier, before any mod touches them. For the
# designer's debug menu; a card shows them as gauges.
static func weapon_stat_line(id: String, tier: int) -> String:
	match id:
		"gun":
			return "%d barrel%s · %d sweeps/s · %d dmg" % [GUN_BARRELS[tier], "" if GUN_BARRELS[tier] == 1 else "s", int(GUN_FIRE_RATE[tier]), int(GUN_DAMAGE[tier])]
		"ram":
			return "%d front armour · +%d ram dmg" % [int(RAM_FRONT_ARMOR[tier]), int(RAM_FRONT_BONUS[tier])]
		"mines":
			return "every %.1fs · %.1fm blast · %d dmg" % [MINE_INTERVAL[tier], MINE_RADIUS[tier], int(MINE_DAMAGE[tier])]
		"grenades":
			return "every %.1fs · %.1fm blast · %d dmg" % [GRENADE_INTERVAL[tier], GRENADE_RADIUS[tier], int(GRENADE_DAMAGE[tier])]
		"net":
			return "every %.1fs · %.1fm net · %.1fs hold" % [NET_INTERVAL[tier], NET_RADIUS[tier], NET_DURATION[tier]]
		"oil":
			return "%.1fm wide · lasts %.1fs · -%d%% grip" % [OIL_WIDTH[tier] * 2.0, OIL_LIFE[tier], int(round(float(OIL_SLIP[tier]) * 100.0))]
		"flamethrower":
			return "%d dps · %.1fm reach · %d burn dps" % [int(FLAME_DPS[tier]), FLAME_RANGE[tier], int(FLAME_BURN_DPS[tier])]
		"saws":
			return "%d blades · %.1fm orbit · %d dmg" % [SAW_COUNT[tier], SAW_ORBIT[tier], int(SAW_DAMAGE[tier])]
		"coil":
			return "every %.1fs · %d raiders · %d dmg" % [COIL_INTERVAL[tier], COIL_JUMPS[tier], int(COIL_DAMAGE[tier])]
		"rockets":
			return "%d every %.1fs · %d dmg · %.1fm blast" % [ROCKET_COUNT[tier], ROCKET_INTERVAL[tier], int(ROCKET_DAMAGE[tier]), ROCKET_RADIUS[tier]]
	return ""


static func derive_stats(levels: Dictionary) -> Stats:
	var s := Stats.new()
	var steering: int = int(levels.get("steering", 0))
	var eng: int = int(levels.get("engine", 0))
	var gear: int = int(levels.get("gearing", 0))
	var arm: int = int(levels.get("armor", 0))
	var mag: int = int(levels.get("magnet", 0))
	var sifter: int = int(levels.get("sifter", 0))
	var overdrive: int = int(levels.get("overdrive", 0))
	var rich: int = int(levels.get("rich", 0))
	var fan: int = int(levels.get("fan", 0))
	var linger: int = int(levels.get("linger", 0))
	var ember: int = int(levels.get("ember", 0))
	var toxic: int = int(levels.get("toxic", 0))
	var static_c: int = int(levels.get("static", 0))
	var coolant: int = int(levels.get("coolant", 0))
	var gun: int = int(levels.get("gun", 0))
	var ram: int = int(levels.get("ram", 0))
	var mines: int = int(levels.get("mines", 0))
	var grenades: int = int(levels.get("grenades", 0))
	var net: int = int(levels.get("net", 0))
	var oil: int = int(levels.get("oil", 0))
	var flamethrower: int = int(levels.get("flamethrower", 0))
	var saws: int = int(levels.get("saws", 0))
	var coil: int = int(levels.get("coil", 0))
	var rockets: int = int(levels.get("rockets", 0))
	var overtune: int = int(levels.get("overtune", 0))

	var tune: float = 1.0 + OVERTUNE_BONUS * float(overtune)
	# The armory: one multiplier each for every weapon's damage, reload and size.
	var might: float = (1.0 + HOTLOADS_DAMAGE * float(int(levels.get("hotloads", 0)))) * tune
	var reload: float = 1.0 - BELTFEED_COOLDOWN * float(int(levels.get("beltfeed", 0)))
	var area: float = 1.0 + OVERBORE_AREA * float(int(levels.get("overbore", 0)))
	var extra: int = SALVO_EXTRA[int(levels.get("salvo", 0))]

	s.engine_accel = DevTuning.car_engine_accel * (1.0 + ENGINE_ACCEL * float(eng))
	s.top_speed = DevTuning.car_top_speed * (1.0 + GEARING_SPEED * float(gear))
	s.grip_front = DevTuning.car_grip_front * (1.0 + 0.05 * float(steering))
	s.grip_rear = DevTuning.car_grip_rear
	s.steer_lock_low = DevTuning.car_steer_lock_low * (1.0 + 0.06 * float(steering))
	s.steer_lock_high = DevTuning.car_steer_lock_high * (1.0 + 0.1 * float(steering))
	s.steer_speed = DevTuning.car_steer_speed * (1.0 + STEER_SPEED_BONUS * float(steering))
	s.yaw_response = DevTuning.car_yaw_response * (1.0 + STEER_YAW_BONUS * float(steering))

	s.max_hp = 100.0 + ARMOR_HP * float(arm)
	s.magnet_radius = DevTuning.pickup_radius * (1.0 + MAGNET_RANGE * float(mag))
	s.xp_scale = 1.0 + SIFTER_XP * float(sifter)
	s.nitro_max_tanks = BASE_NITROUS_MAX_TANKS + AFTERBURNER_TANKS[overdrive]
	s.nitro_seconds = DevTuning.nitrous_seconds
	s.afterburner_dps = AFTERBURNER_DPS * might if overdrive > 0 else 0.0

	s.smoke_rate = 1.0 + RICH_VOLUME * float(rich)
	s.smoke_spread = 1.0 + FAN_SPREAD * float(fan)
	s.smoke_life = 1.0 + LINGER_LIFE * float(linger)
	s.smoke_damage = 20.0 * (1.0 + RICH_DAMAGE * float(rich)) * tune
	s.fan_power = FAN_POWER_BASE + FAN_POWER_STEP * float(fan) if fan > 0 else 0.0
	s.fan_range = 7.0 + 1.6 * float(fan) if fan > 0 else 0.0

	s.ember_damage = EMBER_DAMAGE[ember]
	s.ember_radius = EMBER_RADIUS[ember]
	s.toxic_dps = TOXIC_DPS[toxic]
	s.static_jolt_damage = STATIC_JOLT_DAMAGE[static_c]
	s.static_charge_rate = STATIC_CHARGE_RATE[static_c]
	s.coolant_chill = COOLANT_CHILL[coolant]
	s.coolant_seize_duration = COOLANT_SEIZE_DURATION[coolant]
	s.steam_damage = STEAM_DAMAGE if coolant > 0 else 0.0
	s.shatter_damage = SHATTER_DAMAGE[coolant]

	s.drift_haste = DYNAMO_HASTE * float(int(levels.get("dynamo", 0)))

	var lead_storm := gun > 0 and int(levels.get("evo_gun", 0)) > 0
	s.gun_barrels = GUN_BARRELS[gun] + ((extra + (LEAD_STORM_BARRELS if lead_storm else 0)) if gun > 0 else 0)
	s.gun_fire_rate = GUN_FIRE_RATE[gun] / reload
	s.gun_damage = GUN_DAMAGE[gun] * might * (LEAD_STORM_DAMAGE if lead_storm else 1.0)
	s.gun_pierce = GUN_PIERCE[gun] + (LEAD_STORM_PIERCE if lead_storm else 0)

	var juggernaut := ram > 0 and int(levels.get("evo_ram", 0)) > 0
	s.ram_front_armor = RAM_FRONT_ARMOR[ram]
	s.ram_front_bonus = RAM_FRONT_BONUS[ram] * might
	s.ram_plow_mass = RAM_PLOW_MASS[ram]
	s.ram_plow_wedge = RAM_PLOW_WEDGE[ram]
	s.ram_plow_lift = RAM_PLOW_LIFT[ram]
	s.ram_immune = juggernaut
	if juggernaut:
		s.ram_shock_damage = JUGGERNAUT_SHOCK_DAMAGE * might
		s.ram_shock_radius = JUGGERNAUT_SHOCK_RADIUS * area

	var seeker := mines > 0 and int(levels.get("evo_mines", 0)) > 0
	s.explosive_count = 1 + extra
	s.mine_interval = MINE_INTERVAL[mines] * reload
	s.mine_radius = MINE_RADIUS[mines] * area
	s.mine_damage = MINE_DAMAGE[mines] * might * (SEEKER_MINE_DAMAGE if seeker else 1.0)
	s.mine_trigger = MINE_TRIGGER[mines] * (SEEKER_MINE_TRIGGER if seeker else 1.0)
	s.mine_seek_range = SEEKER_MINE_RANGE if seeker else 0.0

	s.grenade_interval = GRENADE_INTERVAL[grenades] * reload
	s.grenade_radius = GRENADE_RADIUS[grenades] * area
	s.grenade_damage = GRENADE_DAMAGE[grenades] * might
	if grenades > 0 and int(levels.get("evo_grenades", 0)) > 0:
		s.cluster_count = CLUSTER_COUNT
		s.cluster_radius = CLUSTER_RADIUS * area
		s.cluster_damage = CLUSTER_DAMAGE * might

	var acid_web := net > 0 and int(levels.get("evo_net", 0)) > 0
	s.net_interval = NET_INTERVAL[net] * reload
	s.net_radius = NET_RADIUS[net] * area
	s.net_duration = NET_DURATION[net] + (ACID_WEB_HOLD if acid_web else 0.0)
	s.net_vuln = NET_VULN[net]
	s.net_dps = ACID_WEB_DPS * might if acid_web else 0.0

	s.oil_slip = OIL_SLIP[oil]
	s.oil_spin_torque = OIL_SPIN_TORQUE[oil]
	s.oil_life = OIL_LIFE[oil]
	s.oil_width = OIL_WIDTH[oil] * area
	s.oil_self_ignite = oil > 0 and int(levels.get("evo_oil", 0)) > 0

	var hellmouth := flamethrower > 0 and int(levels.get("evo_flamethrower", 0)) > 0
	s.flame_dps = FLAME_DPS[flamethrower] * might
	s.flame_range = FLAME_RANGE[flamethrower] * area * (HELLMOUTH_REACH if hellmouth else 1.0)
	s.flame_arc = FLAME_ARC[flamethrower] * (HELLMOUTH_ARC if hellmouth else 1.0)
	s.flame_burn_dps = FLAME_BURN_DPS[flamethrower] * might
	if hellmouth:
		s.burn_blast_damage = HELLMOUTH_BLAST_DAMAGE * might
		s.burn_blast_radius = HELLMOUTH_BLAST_RADIUS * area
	if oil > 0 or flamethrower > 0:
		s.burning_oil_dps = (BURNING_OIL_BASE_DPS + BURNING_OIL_PER_TIER * float(oil) + FLAME_DPS[flamethrower] * BURNING_OIL_FLAME_SHARE) * might

	s.saw_count = SAW_COUNT[saws] + (extra if saws > 0 else 0)
	s.saw_orbit = SAW_ORBIT[saws] * area
	s.saw_speed = SAW_SPEED[saws]
	s.saw_damage = SAW_DAMAGE[saws] * might
	s.saw_outer_ring = saws > 0 and int(levels.get("evo_saws", 0)) > 0

	s.coil_interval = COIL_INTERVAL[coil] * reload
	s.coil_jumps = COIL_JUMPS[coil] + (extra if coil > 0 else 0)
	s.coil_damage = COIL_DAMAGE[coil] * might
	s.coil_range = COIL_RANGE[coil] * area
	s.coil_stagger = COIL_STAGGER[coil]
	s.coil_storm_strikes = THUNDERHEAD_STRIKES if coil > 0 and int(levels.get("evo_coil", 0)) > 0 else 0

	var tankbuster := rockets > 0 and int(levels.get("evo_rockets", 0)) > 0
	s.rocket_interval = ROCKET_INTERVAL[rockets] * reload
	s.rocket_count = ROCKET_COUNT[rockets] + (extra if rockets > 0 else 0)
	s.rocket_damage = ROCKET_DAMAGE[rockets] * might
	s.rocket_radius = ROCKET_RADIUS[rockets] * area
	s.rocket_direct = TANKBUSTER_DIRECT if tankbuster else 1.0
	s.rocket_ignite = tankbuster
	return s


static func apply_to_car(car: CarBody, stats: Stats) -> void:
	car.engine_accel = stats.engine_accel
	car.top_speed = stats.top_speed
	car.grip_front = stats.grip_front
	car.grip_rear = stats.grip_rear
	car.steer_lock_low = stats.steer_lock_low
	car.steer_lock_high = stats.steer_lock_high
	car.steer_speed = stats.steer_speed
	car.yaw_response = stats.yaw_response
	car.tyre_heat_capacity = stats.tyre_heat_capacity


# The cards for one level-up.
#
#   1. Every evolution that is ready. They are the reward for finishing a
#      weapon, so they are never left to chance.
#   2. On a milestone level, one rare upgrade if any can be offered.
#   3. Weighted picks from everything else that can be offered.
#   4. With cards still empty: Overtune, then Field Repair.
static func roll_choices(levels: Dictionary, count: int, player_level: int = 1) -> Array[UpgradeDef]:
	var picks: Array[UpgradeDef] = []
	var pool: Array[UpgradeDef] = []
	for u in all_upgrades():
		if not u.can_offer(levels):
			continue
		if u.is_evolution():
			if picks.size() < count:
				picks.append(u)
		else:
			pool.append(u)

	if player_level % MILESTONE_LEVELS == 0 and picks.size() < count:
		var rares: Array[UpgradeDef] = []
		for u in pool:
			if u.rarity == RARITY_RARE:
				rares.append(u)
		if not rares.is_empty():
			var rare := _take_weighted(rares, levels)
			pool.erase(rare)
			picks.append(rare)

	# An unarmed car is always offered a weapon.
	if slots_used(levels, SLOT_WEAPON) == 0 and picks.size() < count:
		var weapons: Array[UpgradeDef] = []
		for u in pool:
			if u.slot() == SLOT_WEAPON:
				weapons.append(u)
		var armed := false
		for u in picks:
			armed = armed or u.slot() == SLOT_WEAPON
		if not armed and not weapons.is_empty():
			var weapon := _take_weighted(weapons, levels)
			pool.erase(weapon)
			picks.append(weapon)

	while picks.size() < count and not pool.is_empty():
		picks.append(_take_weighted(pool, levels))
	if picks.size() < count:
		picks.append(overtune_upgrade())
	if picks.size() < count:
		picks.append(patch_upgrade())
	return picks


# Removes one upgrade from the pool, chosen by roll weight, and returns it.
static func _take_weighted(pool: Array[UpgradeDef], levels: Dictionary) -> UpgradeDef:
	var total := 0.0
	var weights: Array[float] = []
	for u in pool:
		var w := u.roll_weight(levels)
		weights.append(w)
		total += w
	var roll := randf() * total
	var idx := 0
	while idx < pool.size() - 1 and roll > weights[idx]:
		roll -= weights[idx]
		idx += 1
	var picked := pool[idx]
	pool.remove_at(idx)
	return picked


static func scrap_needed(level: int) -> float:
	return floor(3.0 + float(level) * 3.0 + pow(float(level), 1.7))
