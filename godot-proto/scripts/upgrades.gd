class_name Upgrades
extends RefCounted

# Everything bolted on at a level-up, and the stats that come out of it.
#
#   Weapons      six tiers each. A tier changes one thing (count, rate, size or
#                damage) and the same thing never comes twice in a row. A car
#                carries WEAPON_SLOTS of them.
#   Mods         chassis, smoke, compound and armory upgrades. Armory mods act
#                on every weapon at once. A car carries MOD_SLOTS of them.
#   Evolutions   one pick each, offered as soon as a weapon is at its top tier
#                and its partner mod is owned. They take no slot.
#   Synergies    named bonuses that switch on by themselves while two upgrades
#                are owned together. They are never picked.
#   Overtune     the filler once nothing else is left to offer; it stacks
#                without limit. Field Repair fills what is still empty.

const RARITY_COMMON := "common"
const RARITY_UNCOMMON := "uncommon"
const RARITY_RARE := "rare"

const RARITY_WEIGHTS := {
	RARITY_COMMON: 1.0,
	RARITY_UNCOMMON: 0.65,
	RARITY_RARE: 0.30,
}

const RARITY_LABELS := {
	RARITY_COMMON: "",
	RARITY_UNCOMMON: "UNCOMMON",
	RARITY_RARE: "RARE",
}

const WEAPON_SLOTS := 4
const MOD_SLOTS := 8
const SLOT_NONE := ""
const SLOT_WEAPON := "weapon"
const SLOT_MOD := "mod"

# Level-up roll
const OWNED_WEIGHT := 2.5 # an upgrade already on the car comes up this much more often
const COMBO_WEIGHT := 1.5 # one that would switch on a synergy or unlock an evolution
const MILESTONE_LEVELS := 5 # every such player level promises a rare card

# Compounds
const ASH_SLOW := [0.0, 0.35, 0.45, 0.55]
const EMBER_DAMAGE := [0.0, 30.0, 50.0, 75.0]
const EMBER_RADIUS := [0.0, 6.0, 7.5, 9.0]
const TOXIC_DPS := [0.0, 5.0, 9.0, 14.0]
const VAPOR_VULN := [0.0, 0.15, 0.25, 0.35]
const VAPOR_BLAST_DAMAGE := [0.0, 26.0, 40.0, 56.0]
const VAPOR_BLAST_RADIUS := [0.0, 4.2, 5.0, 5.8]
const STATIC_JOLT_DAMAGE := [0.0, 16.0, 26.0, 38.0]
const STATIC_CHARGE_RATE := [0.0, 0.55, 0.75, 1.00]
const COOLANT_CHILL := [0.0, 0.25, 0.35, 0.45]
const COOLANT_SEIZE_DURATION := [0.0, 0.9, 1.3, 1.8]
const FERRO_DRAG := [0.0, 0.18, 0.28, 0.38]
const FERRO_KNOCKBACK := [0.0, 0.25, 0.45, 0.65]
const BRIMSTONE_VULN := [0.0, 0.20, 0.30, 0.40]
const BRIMSTONE_SWAY := [0.0, 1.4, 1.8, 2.2]
const RESIN_DRAG := [0.0, 0.40, 0.55, 0.70]
const RESIN_SNAG_RADIUS := [0.0, 2.4, 3.0, 3.6]

# Weapon tier tables. Index 0 is "not owned"; TIER_NOTES names what each tier adds.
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

const TIER_NOTES := {
	"gun": [
		"Roof machine gun sweeping in a spiral",
		"+1 barrel",
		"Faster sweep",
		"Heavier rounds",
		"+1 barrel",
		"Faster sweep, and rounds punch through a raider",
	],
	"ram": [
		"Armoured plow: shrugs off head-on hits, rams harder, shoves wrecks and plants aside",
		"Thicker plating",
		"Heavier blade",
		"Thicker plating",
		"Heavier blade",
		"Dozer blade: the heaviest and the thickest",
	],
	"mines": [
		"Lays proximity mines behind the car",
		"Faster chute",
		"Bigger blast",
		"Faster chute",
		"Bigger blast",
		"Faster chute, and hair triggers set them off from further away",
	],
	"grenades": [
		"Tosses bouncing grenades off the rear",
		"Faster toss",
		"Bigger blast",
		"Faster toss",
		"Bigger blast",
		"Rapid toss",
	],
	"net": [
		"Fires a capture net over crowded raiders",
		"Wider net",
		"Longer hold",
		"Faster reload",
		"Wider net",
		"Longer hold, and netted raiders take +30% damage",
	],
	"oil": [
		"Leaks an oil slick behind the car: raiders lose grip and spin out",
		"Longer-lasting slick",
		"Wider and slicker",
		"Longer-lasting slick",
		"Wider and slicker",
		"Flood valve: the widest, longest slick",
	],
	"flamethrower": [
		"Auto-aiming flamethrower that sets raiders and oil slicks alight",
		"Hotter jet",
		"Longer reach",
		"Hotter jet, wider cone",
		"Longer reach",
		"Hotter jet, wider cone",
	],
	"saws": [
		"Saw blades orbit the car and rip into anything they touch",
		"+1 blade",
		"Wider, faster orbit",
		"Sharper teeth",
		"+1 blade",
		"Wider, faster orbit and sharper teeth",
	],
	"coil": [
		"Lightning arcs from raider to raider. Drifting charges it up to 2.5x faster",
		"+1 arc jump",
		"Faster charge, stronger arcs",
		"+1 arc jump, longer reach",
		"Faster charge, stronger arcs",
		"+1 arc jump, longer reach, and arcs stagger raiders",
	],
	"rockets": [
		"Homing rockets that hunt the toughest raider in range",
		"Faster reload",
		"+1 rocket",
		"Bigger warhead",
		"Faster reload",
		"+1 rocket",
	],
}

# Armory mods (act on every weapon) and the other multi-weapon tables
const HOTLOADS_DAMAGE := 0.10
const BELTFEED_COOLDOWN := 0.07
const OVERBORE_AREA := 0.08
const DYNAMO_HASTE := 0.10
const SALVO_EXTRA := [0, 1, 2]
const SIFTER_XP := 0.10
const OVERTUNE_BONUS := 0.03
const PRESSURIZED_BONUS := [0.0, 0.20, 0.40]
const CATALYST_POWER := [1.0, 1.25, 1.50]
const CATALYST_LINGER := [1.0, 1.35, 1.70]
const OVERDRIVE_TANKS := [0, 1, 2]
const OVERDRIVE_CHARGE := [1.0, 1.25, 1.50]
const OVERDRIVE_SPEED := [0.0, 0.08, 0.16]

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

# Synergies
const FLASHOVER_DAMAGE := 28.0
const FLASHOVER_RADIUS := 4.5
const AFTERBURNER_DPS := 70.0
const SANDBLAST_BONUS := 0.5
const SMOKE_LEAD_BONUS := 0.5
const MAGNETIC_STORM_CHARGE := 0.12 # of a full coil charge, for each scrap collected
const TAR_PIT_LIFE := 1.5
const TAR_PIT_WIDTH := 1.2
const RAMMING_SPEED_BONUS := 5.0
const THERMAL_SHOCK_DAMAGE := 35.0
const THERMAL_SHOCK_RADIUS := 5.5
const SHATTER_DAMAGE := 32.0
const SHATTER_RADIUS := 4.5
const EM_IMPLOSION_RADIUS := 9.0
const EM_IMPLOSION_PULL := 18.0
const DRY_LIGHTNING_DAMAGE := 26.0
const DRY_LIGHTNING_RADIUS := 4.5
const BLISTER_DPS := 16.0
const TAR_ANCHOR_RADIUS := 4.0
const PHOSPHORUS_DURATION := 4.0

const BASE_NITROUS_MAX_TANKS := 6
const PATCH_HEAL := 35.0
const ARMOR_HP := 25.0

const CATEGORY_COLORS := {
	"car": Color("#f2a03a"),
	"smoke": Color("#f4ecdc"),
	"compound": Color("#e2452f"),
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

# [id, name, weapon, partner mod, what it does]
const EVOLUTIONS := [
	["evo_gun", "Lead Storm", "gun", "beltfeed", "+2 barrels. Rounds hit 30% harder and punch through 2 more raiders"],
	["evo_ram", "Juggernaut", "ram", "armor", "Plow hits cost no hull, and each one throws out a shockwave"],
	["evo_mines", "Seeker Mines", "mines", "magnet", "Mines roll after raiders within 10 m, go off from further away and hit 25% harder"],
	["evo_grenades", "Cluster Bombs", "grenades", "overbore", "Every blast splits into 6 bomblets"],
	["evo_net", "Acid Web", "net", "caustic", "Netted raiders dissolve for 24 damage a second, and nets hold 1 s longer"],
	["evo_oil", "Napalm Trail", "oil", "ember", "The slick lights itself as it is laid"],
	["evo_flamethrower", "Hellmouth", "flamethrower", "rich", "Wider, longer jet. Raiders that die burning burst into a fireball"],
	["evo_saws", "Whirlwind", "saws", "steering", "A second ring of blades, further out and spinning the other way"],
	["evo_coil", "Thunderhead", "coil", "fan", "Each discharge also strikes up to 5 raiders standing in your smoke"],
	["evo_rockets", "Tankbuster", "rockets", "hotloads", "A direct hit deals triple damage and sets the blast alight"],
]

# [id, name, any of these, with any of these, what it does]
const SYNERGIES := [
	["flash_fire", "Flash Fire", ["oil"], ["mines", "grenades", "rockets", "coil"], "Blasts and arcs set oil slicks alight"],
	["flashover", "Flashover", ["toxic"], ["flamethrower", "oil", "ember"], "Corroding raiders that catch fire blow up"],
	["hot_shrapnel", "Hot Shrapnel", ["ember"], ["mines", "grenades", "rockets"], "Blasts set raiders alight"],
	["afterburner", "Afterburner", ["engine"], ["flamethrower", "ember"], "Nitrous exhaust torches raiders behind you"],
	["sandblast", "Sandblast", ["ash"], ["ram", "saws"], "Ash-slowed raiders take +50% ram and saw damage"],
	["smoke_lead", "Smoke & Lead", ["rich"], ["gun"], "Bullets hit raiders blinded by smoke 50% harder"],
	["lightning_rod", "Lightning Rod", ["net"], ["coil"], "Arcs also strike every netted raider in reach"],
	["magnetic_storm", "Magnetic Storm", ["magnet"], ["coil"], "Every scrap you collect charges the coil"],
	["tar_pit", "Tar Pit", ["linger"], ["oil"], "Oil slicks last 50% longer and spread 20% wider"],
	["ramming_speed", "Ramming Speed", ["gearing"], ["ram"], "+5 ram damage for each tier of Long Gears"],
	["fuel_air", "Fuel-Air Blast", ["vapor"], ["flamethrower", "ember", "mines", "grenades", "rockets"], "Fire and blasts chain-detonate Octane Vapor clouds"],
	["arc_conduit", "Arc Conduit", ["static"], ["coil"], "Coil arcs surge through connected Static Dust clouds"],
	["dry_lightning", "Dry Lightning", ["static"], ["ash"], "Overlapping Ash and Static clouds spark lightning bolts"],
	["thermal_shock", "Thermal Shock", ["coolant"], ["flamethrower", "oil"], "Fire flashes Coolant clouds into scalding, blinding steam"],
	["black_ice", "Black Ice", ["coolant"], ["oil"], "Coolant freezes Oil Slicks into zero-grip black ice"],
	["shatter", "Brittle Shatter", ["coolant"], ["ram", "saws", "gun"], "Seized raiders shatter into shrapnel on heavy hits or death"],
	["em_implosion", "EM Implosion", ["ferro"], ["coil"], "Coil arcs yank nearby Ferro-coated raiders together"],
	["magnetized", "Magnetized", ["ferro"], ["gun", "rockets"], "Bullets curve toward Ferro-coated raiders; rockets lock further"],
	["slag_coat", "Slag Coat", ["ferro"], ["ash"], "Ash + Ferro strips heavy raider mass against the Ram Plow"],
	["white_phosphorus", "White Phosphorus", ["brimstone"], ["flamethrower", "ember"], "Ignited Brimstone clings to raiders, shedding fire that lights slicks"],
	["blister_cloud", "Blister Cloud", ["brimstone"], ["toxic"], "Brimstone and Toxic fuse into a long-lasting blister haze"],
	["pitch_pit", "Pitch Pit", ["resin"], ["oil"], "Resin thickens Oil Slicks so spinning raiders bog down in place"],
	["tar_anchor", "Tar Anchor", ["resin"], ["net"], "Netting a Resin-coated raider yanks nearby raiders into the net"],
]


class SynergyDef:
	extends RefCounted
	var id: String
	var name: String
	var any_a: Array
	var any_b: Array
	var text: String

	func is_active(levels: Dictionary) -> bool:
		return Upgrades.owns_any(levels, any_a) and Upgrades.owns_any(levels, any_b)

	# Whether taking the first tier of `upgrade_id` would switch this synergy on.
	func completed_by(upgrade_id: String, levels: Dictionary) -> bool:
		if is_active(levels):
			return false
		if any_a.has(upgrade_id) and Upgrades.owns_any(levels, any_b):
			return true
		return any_b.has(upgrade_id) and Upgrades.owns_any(levels, any_a)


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
	var partner := "" # evolutions: the mod that has to be owned as well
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
			"car", "smoke", "compound", "armory": return SLOT_MOD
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
		if owned == 0 and category == "compound" and SmokeMixtures.is_compound(id):
			if not SmokeMixtures.can_add_compound(id, levels):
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

	func describe(next_level: int) -> String:
		if is_evolution():
			return evolution_text
		if TIER_NOTES.has(id):
			var tier := clampi(next_level, 1, WEAPON_TIERS)
			return "%s\n%s" % [TIER_NOTES[id][tier - 1], Upgrades.weapon_stat_line(id, tier)]
		match id:
			"engine": return "+12% acceleration"
			"gearing": return "+8% top speed"
			"steering": return "Sharper steering and faster rotation"
			"armor": return "+%d max hull, repairs %d" % [int(ARMOR_HP), int(ARMOR_HP)]
			"magnet": return "+40% scrap pickup range"
			"sifter": return "+%d%% scrap from everything you collect" % int(round(SIFTER_XP * 100.0))
			"overdrive":
				return "+%d max nitrous tank%s, +%d%% nitrous charge, +%d%% accel & speed" % [
					int(OVERDRIVE_TANKS[next_level]),
					"s" if int(OVERDRIVE_TANKS[next_level]) > 1 else "",
					int(round((float(OVERDRIVE_CHARGE[next_level]) - 1.0) * 100.0)),
					int(round(float(OVERDRIVE_SPEED[next_level]) * 100.0)),
				]
			"rich": return "+35% smoke volume"
			"fan":
				if next_level == 1:
					return "Rear fan blows smoke outward, clouds spread 16% wider"
				return "Stronger fan, clouds spread 16% wider"
			"linger": return "Smoke lingers 25% longer"
			"caustic": return "+25% smoke damage"
			"pressurized":
				var pct: int = int(round(float(PRESSURIZED_BONUS[next_level]) * 100.0))
				return "+%d%% smoke volume, spread, duration, and damage" % pct
			"ash": return "Grey smoke slows raiders by %d%%" % int(round(float(ASH_SLOW[next_level]) * 100.0))
			"ember": return "Raiders killed in red smoke combust for %d damage and set the ones around them alight" % int(EMBER_DAMAGE[next_level])
			"toxic": return "Green smoke corrodes for %d damage per second after exposure" % int(TOXIC_DPS[next_level])
			"vapor": return "Violet fuel mist weakens accel, adds +%d%% blast/ram damage taken, and detonates on fire (%d dmg)" % [int(round(float(VAPOR_VULN[next_level]) * 100.0)), int(VAPOR_BLAST_DAMAGE[next_level])]
			"static": return "Blue smoke charges raiders until they jolt for %d damage, stagger, and arc to a neighbour" % int(STATIC_JOLT_DAMAGE[next_level])
			"coolant": return "Cyan coolant chills raiders by %d%% and seizes engines for %.1fs after sustained exposure" % [int(round(float(COOLANT_CHILL[next_level]) * 100.0)), float(COOLANT_SEIZE_DURATION[next_level])]
			"ferro": return "Indigo iron dust weighs raiders down %d%% and adds +%d%% knockback taken" % [int(round(float(FERRO_DRAG[next_level]) * 100.0)), int(round(float(FERRO_KNOCKBACK[next_level]) * 100.0))]
			"brimstone": return "Yellow sulphur marks raiders for +%d%% damage from all sources and makes them swerve" % int(round(float(BRIMSTONE_VULN[next_level]) * 100.0))
			"resin": return "Brown resin gums up raider tyres (%d%% escape drag) and snags colliding raiders" % int(round(float(RESIN_DRAG[next_level]) * 100.0))
			"catalyst":
				var p_pct: int = int(round((float(CATALYST_POWER[next_level]) - 1.0) * 100.0))
				var l_pct: int = int(round((float(CATALYST_LINGER[next_level]) - 1.0) * 100.0))
				return "All smoke compounds +%d%% potency and +%d%% linger duration" % [p_pct, l_pct]
			"hotloads": return "+%d%% damage on every weapon" % int(round(HOTLOADS_DAMAGE * 100.0))
			"beltfeed": return "Every weapon reloads %d%% faster" % int(round(BELTFEED_COOLDOWN * 100.0))
			"overbore": return "+%d%% blast radius, net size and weapon reach" % int(round(OVERBORE_AREA * 100.0))
			"dynamo": return "Weapons cycle up to %d%% faster while the car is sliding" % int(round(DYNAMO_HASTE * 100.0 * float(next_level)))
			"salvo":
				return "+%d on every weapon that counts: barrels, mines, grenades, rockets, saw blades and arc jumps" % int(SALVO_EXTRA[mini(next_level, 2)])
			"overtune": return "+%d%% weapon and smoke damage. Stacks without limit" % int(round(OVERTUNE_BONUS * 100.0))
			"patch": return "Repair %d hull" % int(PATCH_HEAL)
		return ""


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
	var magnet_radius: float = 9.0
	var xp_scale: float = 1.0
	var smoke_rate: float = 1.0
	var smoke_spread: float = 1.0
	var smoke_life: float = 1.0
	var smoke_damage: float = 20.0
	var fan_power: float = 0.0
	var fan_range: float = 0.0
	var ash_slow: float = 0.0
	var ember_damage: float = 0.0
	var ember_radius: float = 0.0
	var toxic_dps: float = 0.0
	var vapor_vuln: float = 0.0
	var vapor_blast_damage: float = 0.0
	var vapor_blast_radius: float = 0.0
	var static_jolt_damage: float = 0.0
	var static_charge_rate: float = 0.0
	var coolant_chill: float = 0.0
	var coolant_seize_duration: float = 0.0
	var ferro_drag: float = 0.0
	var ferro_knockback: float = 0.0
	var brimstone_vuln: float = 0.0
	var brimstone_sway: float = 0.0
	var resin_drag: float = 0.0
	var resin_snag_radius: float = 0.0
	var compound_power: float = 1.0
	var compound_linger_scale: float = 1.0
	var nitro_max_tanks: int = BASE_NITROUS_MAX_TANKS
	var nitro_charge_scale: float = 1.0

	# How much faster every weapon cycles at full slide (Drift Dynamo).
	var drift_haste: float = 0.0

	var gun_barrels: int = 0
	var gun_fire_rate: float = 0.0
	var gun_damage: float = 0.0
	var gun_pierce: int = 0
	var gun_blind_bonus: float = 0.0 # Smoke & Lead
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

	# Synergies
	var flash_fire: bool = false
	var hot_shrapnel: bool = false
	var lightning_rod: bool = false
	var flashover_damage: float = 0.0
	var flashover_radius: float = 0.0
	var afterburner_dps: float = 0.0
	var sandblast: float = 0.0
	var coil_scrap_charge: float = 0.0 # Magnetic Storm
	var fuel_air: bool = false
	var arc_conduit: bool = false
	var dry_lightning: bool = false
	var dry_lightning_damage: float = 0.0
	var thermal_shock: bool = false
	var thermal_shock_damage: float = 0.0
	var black_ice: bool = false
	var shatter_damage: float = 0.0
	var em_implosion: bool = false
	var magnetized: bool = false
	var slag_coat: bool = false
	var white_phosphorus: bool = false
	var blister_cloud: bool = false
	var blister_dps: float = 0.0
	var pitch_pit: bool = false
	var tar_anchor: bool = false


static var _all_cache: Array[UpgradeDef] = []
static var _by_id: Dictionary = {} # String -> UpgradeDef
static var _synergy_cache: Array[SynergyDef] = []
static var _patch_cache: UpgradeDef = null
static var _overtune_cache: UpgradeDef = null


static func all_upgrades() -> Array[UpgradeDef]:
	if _all_cache.is_empty():
		_all_cache = [
			# Chassis
			UpgradeDef.new("engine", "Blower Kit", "car", "▲", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("gearing", "Long Gears", "car", "»", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("steering", "Quick Rack", "car", "↺", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("armor", "Scrap Plating", "car", "■", 5, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("magnet", "Scrap Magnet", "car", "◎", 4, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("sifter", "Scrap Sifter", "car", "▤", 4, RARITY_COMMON, [], ["car"]),
			UpgradeDef.new("overdrive", "Nitrous Manifold", "car", "◈", 2, RARITY_RARE, ["engine", "gearing", "steering"], ["car", "synergy"]),

			# Smoke
			UpgradeDef.new("rich", "Rich Mixture", "smoke", "☁", 5, RARITY_COMMON, [], ["smoke"]),
			UpgradeDef.new("fan", "Turbine Fan", "smoke", "✣", 5, RARITY_COMMON, [], ["smoke"]),
			UpgradeDef.new("linger", "Heavy Oil", "smoke", "≋", 4, RARITY_COMMON, [], ["smoke"]),
			UpgradeDef.new("caustic", "Caustic Blend", "smoke", "☠", 5, RARITY_COMMON, [], ["smoke"]),
			UpgradeDef.new("pressurized", "Pressurized Exhaust", "smoke", "❖", 2, RARITY_RARE, ["rich", "fan", "linger", "caustic"], ["smoke", "synergy"]),

			# Compounds
			UpgradeDef.new("ash", "Ash Compound", "compound", "●", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("ember", "Ember Compound", "compound", "✹", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("toxic", "Toxic Compound", "compound", "☣", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("vapor", "Octane Vapor", "compound", "◬", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("static", "Static Dust", "compound", "☈", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("coolant", "Coolant Mist", "compound", "❄", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("ferro", "Ferro Dust", "compound", "⬡", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("brimstone", "Brimstone", "compound", "☀", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("resin", "Slag Resin", "compound", "⬢", 3, RARITY_COMMON, [], ["compound"]),
			UpgradeDef.new("catalyst", "Volatile Catalyst", "compound", "✦", 2, RARITY_RARE, ["ash", "ember", "toxic", "vapor", "static", "coolant", "ferro", "brimstone", "resin"], ["compound", "synergy"]),

			# Armory: mods that act on every weapon, so they need one to act on
			UpgradeDef.new("hotloads", "Hot Loads", "armory", "✸", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("beltfeed", "Belt Feed", "armory", "≡", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("overbore", "Overbore Kit", "armory", "◯", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("dynamo", "Drift Dynamo", "armory", "↻", 5, RARITY_COMMON, WEAPON_IDS, ["armory"]),
			UpgradeDef.new("salvo", "Twin Mounts", "armory", "⇶", 2, RARITY_RARE, ["gun", "mines", "grenades", "saws", "coil", "rockets"], ["armory", "synergy"]),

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


static func all_synergies() -> Array[SynergyDef]:
	if _synergy_cache.is_empty():
		for row: Array in SYNERGIES:
			var s := SynergyDef.new()
			s.id = row[0]
			s.name = row[1]
			s.any_a = row[2]
			s.any_b = row[3]
			s.text = row[4]
			_synergy_cache.append(s)
	return _synergy_cache


static func active_synergies(levels: Dictionary) -> Array[SynergyDef]:
	var out: Array[SynergyDef] = []
	for s in all_synergies():
		if s.is_active(levels):
			out.append(s)
	return out


static func synergy_active(levels: Dictionary, id: String) -> bool:
	for s in all_synergies():
		if s.id == id:
			return s.is_active(levels)
	return false


# The evolution of a weapon, or null.
static func evolution_of(weapon_id: String) -> UpgradeDef:
	for u in all_upgrades():
		if u.evolves == weapon_id:
			return u
	return null


# Whether a first tier of this upgrade would switch on a synergy, or is the
# partner mod an owned weapon is waiting on for its evolution.
static func completes_combo(upgrade: UpgradeDef, levels: Dictionary) -> bool:
	if int(levels.get(upgrade.id, 0)) > 0:
		return false
	for s in all_synergies():
		if s.completed_by(upgrade.id, levels):
			return true
	for u in all_upgrades():
		if u.partner == upgrade.id and int(levels.get(u.evolves, 0)) > 0 and int(levels.get(u.id, 0)) == 0:
			return true
	return false


# What a level-up card adds under the description: the synergies the pick
# would switch on, and what it evolves with. At most `limit` lines.
static func card_hints(upgrade: UpgradeDef, levels: Dictionary, limit: int = 2) -> Array[String]:
	var hints: Array[String] = []
	if upgrade.is_evolution() or int(levels.get(upgrade.id, 0)) >= upgrade.max_level:
		return hints
	if int(levels.get(upgrade.id, 0)) == 0:
		if upgrade.category == "compound" and SmokeMixtures.is_compound(upgrade.id) and SmokeMixtures.owned_count(levels) > 0:
			var mix := SmokeMixtures.preview_mix_with(upgrade.id, levels)
			if mix != null:
				hints.append("MIXTURE · %s: %s" % [mix.name.to_upper(), mix.effect_text])
		for s in all_synergies():
			if s.completed_by(upgrade.id, levels):
				hints.append("SYNERGY · %s: %s" % [s.name.to_upper(), s.text])
	var evo := evolution_of(upgrade.id)
	if evo != null and int(levels.get(evo.id, 0)) == 0:
		hints.append("EVOLVES at tier %d with %s" % [upgrade.max_level, find(evo.partner).name])
	for u in all_upgrades():
		if u.partner == upgrade.id and int(levels.get(u.evolves, 0)) > 0 and int(levels.get(u.id, 0)) == 0:
			hints.append("EVOLVES %s at tier %d" % [find(u.evolves).name, WEAPON_TIERS])
	if hints.size() > limit:
		hints.resize(limit)
	return hints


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
	return WEAPON_SLOTS if slot_kind == SLOT_WEAPON else MOD_SLOTS


static func slots_used(levels: Dictionary, slot_kind: String) -> int:
	var used := 0
	for u in all_upgrades():
		if u.slot() == slot_kind and int(levels.get(u.id, 0)) > 0:
			used += 1
	return used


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


# The numbers behind a weapon tier, before any mod touches them.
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
	var caustic: int = int(levels.get("caustic", 0))
	var pressurized: int = int(levels.get("pressurized", 0))
	var ash: int = int(levels.get("ash", 0))
	var ember: int = int(levels.get("ember", 0))
	var toxic: int = int(levels.get("toxic", 0))
	var vapor: int = int(levels.get("vapor", 0))
	var static_c: int = int(levels.get("static", 0))
	var coolant: int = int(levels.get("coolant", 0))
	var ferro: int = int(levels.get("ferro", 0))
	var brimstone: int = int(levels.get("brimstone", 0))
	var resin: int = int(levels.get("resin", 0))
	var catalyst: int = int(levels.get("catalyst", 0))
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

	var speed_mult: float = 1.0 + float(OVERDRIVE_SPEED[overdrive])
	var smoke_mult: float = 1.0 + float(PRESSURIZED_BONUS[pressurized])
	var comp_power: float = float(CATALYST_POWER[catalyst])
	var tune: float = 1.0 + OVERTUNE_BONUS * float(overtune)
	# The armory: one multiplier each for every weapon's damage, reload and size.
	var might: float = (1.0 + HOTLOADS_DAMAGE * float(int(levels.get("hotloads", 0)))) * tune
	var reload: float = 1.0 - BELTFEED_COOLDOWN * float(int(levels.get("beltfeed", 0)))
	var area: float = 1.0 + OVERBORE_AREA * float(int(levels.get("overbore", 0)))
	var extra: int = SALVO_EXTRA[int(levels.get("salvo", 0))]

	s.engine_accel = DevTuning.car_engine_accel * (1.0 + 0.12 * float(eng)) * speed_mult
	s.top_speed = DevTuning.car_top_speed * (1.0 + 0.08 * float(gear)) * speed_mult
	s.grip_front = DevTuning.car_grip_front * (1.0 + 0.05 * float(steering))
	s.grip_rear = DevTuning.car_grip_rear
	s.steer_lock_low = DevTuning.car_steer_lock_low * (1.0 + 0.06 * float(steering))
	s.steer_lock_high = DevTuning.car_steer_lock_high * (1.0 + 0.1 * float(steering))
	s.steer_speed = DevTuning.car_steer_speed * (1.0 + 0.15 * float(steering))
	s.yaw_response = DevTuning.car_yaw_response * (1.0 + 0.07 * float(steering))

	s.max_hp = 100.0 + ARMOR_HP * float(arm)
	s.magnet_radius = 9.0 * (1.0 + 0.4 * float(mag))
	s.xp_scale = 1.0 + SIFTER_XP * float(sifter)
	s.nitro_max_tanks = BASE_NITROUS_MAX_TANKS + OVERDRIVE_TANKS[overdrive]
	s.nitro_charge_scale = OVERDRIVE_CHARGE[overdrive]

	s.smoke_rate = (1.0 + 0.35 * float(rich)) * smoke_mult
	s.smoke_spread = (1.0 + 0.16 * float(fan)) * smoke_mult
	s.smoke_life = (1.0 + 0.25 * float(linger)) * smoke_mult
	s.smoke_damage = 20.0 * (1.0 + 0.25 * float(caustic)) * smoke_mult * tune
	s.fan_power = (6.0 + 3.5 * float(fan)) * smoke_mult if fan > 0 else 0.0
	s.fan_range = (7.0 + 1.6 * float(fan)) * smoke_mult if fan > 0 else 0.0

	s.ash_slow = minf(0.75, ASH_SLOW[ash] * comp_power) if ash > 0 else 0.0
	s.ember_damage = EMBER_DAMAGE[ember] * comp_power
	s.ember_radius = EMBER_RADIUS[ember] * (1.0 + (comp_power - 1.0) * 0.5) if ember > 0 else 0.0
	s.toxic_dps = TOXIC_DPS[toxic] * comp_power
	s.vapor_vuln = minf(0.65, VAPOR_VULN[vapor] * comp_power) if vapor > 0 else 0.0
	s.vapor_blast_damage = VAPOR_BLAST_DAMAGE[vapor] * comp_power
	s.vapor_blast_radius = VAPOR_BLAST_RADIUS[vapor] * (1.0 + (comp_power - 1.0) * 0.35) if vapor > 0 else 0.0
	s.static_jolt_damage = STATIC_JOLT_DAMAGE[static_c] * comp_power
	s.static_charge_rate = STATIC_CHARGE_RATE[static_c] * comp_power
	s.coolant_chill = minf(0.70, COOLANT_CHILL[coolant] * comp_power) if coolant > 0 else 0.0
	s.coolant_seize_duration = COOLANT_SEIZE_DURATION[coolant] * comp_power
	s.ferro_drag = minf(0.60, FERRO_DRAG[ferro] * comp_power) if ferro > 0 else 0.0
	s.ferro_knockback = FERRO_KNOCKBACK[ferro] * comp_power
	s.brimstone_vuln = minf(0.75, BRIMSTONE_VULN[brimstone] * comp_power) if brimstone > 0 else 0.0
	s.brimstone_sway = BRIMSTONE_SWAY[brimstone] * comp_power
	s.resin_drag = minf(0.85, RESIN_DRAG[resin] * comp_power) if resin > 0 else 0.0
	s.resin_snag_radius = RESIN_SNAG_RADIUS[resin] * (1.0 + (comp_power - 1.0) * 0.3) if resin > 0 else 0.0
	s.compound_power = comp_power
	s.compound_linger_scale = CATALYST_LINGER[catalyst]

	s.drift_haste = DYNAMO_HASTE * float(int(levels.get("dynamo", 0)))

	var lead_storm := gun > 0 and int(levels.get("evo_gun", 0)) > 0
	s.gun_barrels = GUN_BARRELS[gun] + ((extra + (LEAD_STORM_BARRELS if lead_storm else 0)) if gun > 0 else 0)
	s.gun_fire_rate = GUN_FIRE_RATE[gun] / reload
	s.gun_damage = GUN_DAMAGE[gun] * might * (LEAD_STORM_DAMAGE if lead_storm else 1.0)
	s.gun_pierce = GUN_PIERCE[gun] + (LEAD_STORM_PIERCE if lead_storm else 0)
	s.gun_blind_bonus = SMOKE_LEAD_BONUS if synergy_active(levels, "smoke_lead") else 0.0

	var juggernaut := ram > 0 and int(levels.get("evo_ram", 0)) > 0
	s.ram_front_armor = RAM_FRONT_ARMOR[ram]
	s.ram_front_bonus = RAM_FRONT_BONUS[ram] * might
	if synergy_active(levels, "ramming_speed"):
		s.ram_front_bonus += RAMMING_SPEED_BONUS * float(gear)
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

	var tar_pit := synergy_active(levels, "tar_pit")
	s.oil_slip = OIL_SLIP[oil]
	s.oil_spin_torque = OIL_SPIN_TORQUE[oil]
	s.oil_life = OIL_LIFE[oil] * (TAR_PIT_LIFE if tar_pit else 1.0)
	s.oil_width = OIL_WIDTH[oil] * area * (TAR_PIT_WIDTH if tar_pit else 1.0)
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
		s.burning_oil_dps = (BURNING_OIL_BASE_DPS + BURNING_OIL_PER_TIER * float(oil) + FLAME_DPS[flamethrower] * BURNING_OIL_FLAME_SHARE) * comp_power * might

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

	s.flash_fire = synergy_active(levels, "flash_fire")
	s.hot_shrapnel = synergy_active(levels, "hot_shrapnel")
	s.lightning_rod = synergy_active(levels, "lightning_rod")
	if synergy_active(levels, "flashover"):
		s.flashover_damage = FLASHOVER_DAMAGE * comp_power
		s.flashover_radius = FLASHOVER_RADIUS
	if synergy_active(levels, "afterburner"):
		s.afterburner_dps = (AFTERBURNER_DPS + FLAME_DPS[flamethrower]) * might
	s.sandblast = SANDBLAST_BONUS if synergy_active(levels, "sandblast") else 0.0
	s.coil_scrap_charge = MAGNETIC_STORM_CHARGE if synergy_active(levels, "magnetic_storm") else 0.0
	s.fuel_air = synergy_active(levels, "fuel_air")
	s.arc_conduit = synergy_active(levels, "arc_conduit")
	s.dry_lightning = synergy_active(levels, "dry_lightning")
	if s.dry_lightning:
		s.dry_lightning_damage = DRY_LIGHTNING_DAMAGE * comp_power
	s.thermal_shock = synergy_active(levels, "thermal_shock")
	if s.thermal_shock:
		s.thermal_shock_damage = THERMAL_SHOCK_DAMAGE * comp_power
	s.black_ice = synergy_active(levels, "black_ice")
	if synergy_active(levels, "shatter"):
		s.shatter_damage = SHATTER_DAMAGE * comp_power
	s.em_implosion = synergy_active(levels, "em_implosion")
	s.magnetized = synergy_active(levels, "magnetized")
	s.slag_coat = synergy_active(levels, "slag_coat")
	s.white_phosphorus = synergy_active(levels, "white_phosphorus")
	s.blister_cloud = synergy_active(levels, "blister_cloud")
	if s.blister_cloud:
		s.blister_dps = BLISTER_DPS * comp_power
	s.pitch_pit = synergy_active(levels, "pitch_pit")
	s.tar_anchor = synergy_active(levels, "tar_anchor")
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
