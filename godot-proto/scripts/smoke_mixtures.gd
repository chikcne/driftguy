class_name SmokeMixtures
extends RefCounted

# Unique amalgamated smoke mixtures for 1, 2, or 3 non-contradictory compounds.
# Instead of alternating bands of individual compounds, the player's owned
# compounds fuse into a single unique smoke type with its own look, cloud
# physics profile, and emergent combat effect.

const MAX_COMPOUNDS := 3
const COMP_COUNT := 9

const COMP_ASH := 0
const COMP_EMBER := 1
const COMP_TOXIC := 2
const COMP_VAPOR := 3
const COMP_STATIC := 4
const COMP_COOLANT := 5
const COMP_FERRO := 6
const COMP_BRIMSTONE := 7
const COMP_RESIN := 8

const BIT_ASH := 1 << COMP_ASH
const BIT_EMBER := 1 << COMP_EMBER
const BIT_TOXIC := 1 << COMP_TOXIC
const BIT_VAPOR := 1 << COMP_VAPOR
const BIT_STATIC := 1 << COMP_STATIC
const BIT_COOLANT := 1 << COMP_COOLANT
const BIT_FERRO := 1 << COMP_FERRO
const BIT_BRIMSTONE := 1 << COMP_BRIMSTONE
const BIT_RESIN := 1 << COMP_RESIN

const COMPOUND_IDS: Array[String] = [
	"ash",
	"ember",
	"toxic",
	"vapor",
	"static",
	"coolant",
	"ferro",
	"brimstone",
	"resin",
]

# Contradictory compound pairs that cannot be mixed:
#   Thermal:    ember <-> coolant, brimstone <-> coolant
#   Volatility: vapor <-> coolant, vapor <-> ash, vapor <-> resin, vapor <-> ferro
#   Dry Static: static <-> coolant, static <-> resin, static <-> toxic
#   Acid/Metal: toxic <-> ferro
#   Dry/Sticky: ash <-> resin
#
# This leaves 9 base compounds + 25 valid pairs + 27 valid triples = 61 unique smoke types.
const CONTRADICTS_MASK: Array[int] = [
	BIT_VAPOR | BIT_RESIN,                           # ash
	BIT_COOLANT,                                     # ember
	BIT_STATIC | BIT_FERRO,                          # toxic
	BIT_ASH | BIT_COOLANT | BIT_FERRO | BIT_RESIN,   # vapor
	BIT_TOXIC | BIT_COOLANT | BIT_RESIN,             # static
	BIT_EMBER | BIT_VAPOR | BIT_STATIC | BIT_BRIMSTONE, # coolant
	BIT_TOXIC | BIT_VAPOR,                           # ferro
	BIT_COOLANT,                                     # brimstone
	BIT_ASH | BIT_VAPOR | BIT_STATIC,                # resin
]

const MIX_START_KIND := 11 # 0=white, 1..9=base compounds, 10=steam, 11..62=52 mixtures
const CUSTOM_START_KIND := 63
const MIX_TOTAL_KINDS := 160 # Exclusive upper bound for airborne damaging kinds

const FX_NONE := 0
const FX_CINDERS := 1 << 0
const FX_SPARKS := 1 << 1
const FX_SOOT := 1 << 2
const FX_FROST_MIST := 1 << 3
const FX_VORTEX_SWIRL := 1 << 4
const FX_OIL_DROPLETS := 1 << 5

const COLOR_MODE_SOLID := 0
const COLOR_MODE_AGE_FADE := 1
const COLOR_MODE_SWIRL := 2

const OVERRIDES_RES_PATH := "res://data/smoke_mixtures_overrides.json"
const OVERRIDES_USER_PATH := "user://smoke_mixtures_overrides.json"


class MixDef:
	extends RefCounted
	var puff_kind: int
	var mask: int
	var tier: int # 1, 2, or 3 compounds
	var id: String
	var name: String
	var effect_text: String
	var color: Color
	var glow: float
	var life_mult: float = 1.0
	var spread_mult: float = 1.0
	var heat_mult: float = 1.0
	var damage_mult: float = 1.0
	# Emergent amalgamation mechanics
	var bonus_dps: float = 0.0
	var ignite: bool = false
	var spark_interval: float = 0.0
	var spark_damage: float = 0.0
	var drag_bonus: float = 0.0
	var vuln_bonus: float = 0.0
	var seize_rate_mult: float = 1.0
	var charge_rate_mult: float = 1.0
	var linger_mult: float = 1.0
	var blind_mult: float = 1.0
	var sway_bonus: float = 0.0
	var pull_force: float = 0.0
	var blast_radius_mult: float = 1.0
	var secondary_color: Color = Color(1.0, 1.0, 1.0)
	var secondary_mix: float = 0.0
	var color_mode: int = COLOR_MODE_SOLID
	var scale_mult: float = 1.0
	var density_mult: float = 1.0
	var turbulence_mult: float = 1.0
	var ambient_fx: int = FX_NONE
	var ambient_fx_rate: float = 0.0
	var is_custom: bool = false

	# Keep the editable numeric fields in sync across copy, persistence and comparison.
	const FLOAT_FIELDS: Array[String] = [
		"glow", "secondary_mix", "scale_mult", "density_mult", "turbulence_mult",
		"ambient_fx_rate", "life_mult", "spread_mult", "heat_mult", "damage_mult",
		"bonus_dps", "spark_interval", "spark_damage", "drag_bonus", "vuln_bonus",
		"seize_rate_mult", "charge_rate_mult", "linger_mult", "blind_mult",
		"sway_bonus", "pull_force", "blast_radius_mult",
	]

	func clone() -> MixDef:
		var result := MixDef.new()
		result.puff_kind = puff_kind
		result.mask = mask
		result.tier = tier
		result.id = id
		result.is_custom = is_custom
		result.copy_from(self)
		return result

	func copy_from(other: MixDef) -> void:
		name = other.name
		effect_text = other.effect_text
		color = other.color
		secondary_color = other.secondary_color
		color_mode = other.color_mode
		ambient_fx = other.ambient_fx
		ignite = other.ignite
		for field in FLOAT_FIELDS:
			set(field, float(other.get(field)))

	func to_dict() -> Dictionary:
		var data := {
			"mask": mask, "id": id, "is_custom": is_custom,
			"name": name, "effect_text": effect_text,
			"color": [color.r, color.g, color.b],
			"secondary_color": [secondary_color.r, secondary_color.g, secondary_color.b],
			"color_mode": color_mode, "ambient_fx": ambient_fx, "ignite": ignite,
		}
		for field in FLOAT_FIELDS:
			data[field] = float(get(field))
		return data

	static func _number(value: Variant, fallback: float) -> float:
		if value is float or value is int or (value is String and str(value).is_valid_float()):
			var number := float(value)
			if is_finite(number):
				return number
		return fallback

	static func _read_color(value: Variant, fallback: Color) -> Color:
		if not value is Array or value.size() < 3:
			return fallback
		return Color(_number(value[0], fallback.r), _number(value[1], fallback.g), _number(value[2], fallback.b))

	func apply_dict(d: Dictionary) -> void:
		# Only detached definitions can take their identity from a file. Registered
		# definitions must retain their slot, mask and built-in/custom status.
		if puff_kind == 0:
			mask = maxi(0, int(_number(d.get("mask"), mask)))
			tier = SmokeMixtures._popcount(mask)
			id = str(d.get("id", id))
			if d.get("is_custom") is bool:
				is_custom = bool(d["is_custom"])
		name = str(d.get("name", name))
		effect_text = str(d.get("effect_text", effect_text))
		color = _read_color(d.get("color"), color)
		secondary_color = _read_color(d.get("secondary_color"), secondary_color)
		color_mode = int(_number(d.get("color_mode"), color_mode))
		ambient_fx = int(_number(d.get("ambient_fx"), ambient_fx))
		if d.get("ignite") is bool:
			ignite = bool(d["ignite"])
		for field in FLOAT_FIELDS:
			if d.has(field):
				set(field, _number(d[field], float(get(field))))

	static func _colors_equal(a: Color, b: Color) -> bool:
		return absf(a.r - b.r) <= 0.002 and absf(a.g - b.g) <= 0.002 and absf(a.b - b.b) <= 0.002

	func equals_values(other: MixDef) -> bool:
		if other == null or name != other.name or effect_text != other.effect_text:
			return false
		if color_mode != other.color_mode or ambient_fx != other.ambient_fx or ignite != other.ignite:
			return false
		if not _colors_equal(color, other.color) or not _colors_equal(secondary_color, other.secondary_color):
			return false
		for field in FLOAT_FIELDS:
			if absf(float(get(field)) - float(other.get(field))) > 0.001:
				return false
		return true


static var _initialized := false
static var _all: Array[MixDef] = []
static var _by_mask: Dictionary = {} # int mask -> MixDef
static var _by_kind: Array[MixDef] = [] # indexed by puff_kind
static var _defaults_by_mask: Dictionary = {}
static var _effective_contradicts: Array[int] = []
static var _id_to_index: Dictionary = {
	"ash": COMP_ASH,
	"ember": COMP_EMBER,
	"toxic": COMP_TOXIC,
	"vapor": COMP_VAPOR,
	"static": COMP_STATIC,
	"coolant": COMP_COOLANT,
	"ferro": COMP_FERRO,
	"brimstone": COMP_BRIMSTONE,
	"resin": COMP_RESIN,
}


static func ensure_init() -> void:
	if _initialized:
		return
	_initialized = true
	_by_kind.resize(MIX_TOTAL_KINDS)
	for i in MIX_TOTAL_KINDS:
		_by_kind[i] = null

	# --- 9 Base Single-Compound Smokes (puff_kind 1..9) ---
	_reg(1, BIT_ASH, "ash", "Ash Smoke", "Grey choking ash slows raiders", Color(0.50, 0.51, 0.55), 0.00, 1.0, 1.0, 1.0, 1.0)
	_reg(2, BIT_EMBER, "ember", "Ember Smoke", "Red cinder cloud detonates dying raiders", Color(0.95, 0.34, 0.24), 0.18, 1.0, 1.0, 1.0, 1.0)
	_reg(3, BIT_TOXIC, "toxic", "Toxic Smoke", "Green acid fume corrodes raiders over time", Color(0.58, 0.86, 0.36), 0.12, 1.0, 1.0, 1.0, 1.0)
	_reg(4, BIT_VAPOR, "vapor", "Octane Vapor", "Violet fuel mist weakens accel and detonates on fire", Color(0.76, 0.28, 0.88), 0.10, 1.0, 1.0, 1.0, 1.0)
	_reg(5, BIT_STATIC, "static", "Static Dust", "Electric blue dust charges raiders until they jolt", Color(0.24, 0.72, 1.00), 0.24, 1.0, 1.0, 1.0, 1.0)
	_reg(6, BIT_COOLANT, "coolant", "Coolant Mist", "Icy cyan mist chills and seizes raider engines", Color(0.70, 0.94, 1.00), 0.12, 1.0, 1.0, 1.0, 1.0)
	_reg(7, BIT_FERRO, "ferro", "Ferro Dust", "Indigo iron filings weigh raiders down and boost knockback", Color(0.32, 0.28, 0.56), 0.06, 1.0, 1.0, 1.0, 1.0)
	_reg(8, BIT_BRIMSTONE, "brimstone", "Brimstone", "Acid yellow sulfur marks raiders and forces swerving", Color(0.96, 0.88, 0.22), 0.16, 1.0, 1.0, 1.0, 1.0)
	_reg(9, BIT_RESIN, "resin", "Slag Resin", "Rusty amber tar gums tyres and snags raiders", Color(0.62, 0.34, 0.14), 0.00, 1.0, 1.0, 1.0, 1.0)

	# --- 25 Two-Compound Amalgamations (puff_kind 11..35) ---
	var m: MixDef

	# 1. ash + ember
	m = _reg(11, BIT_ASH | BIT_EMBER, "ash_ember", "Cinderstorm", "Pyroclastic cinder clouds ignite raiders and double blindness", Color(0.78, 0.38, 0.26), 0.22, 1.15, 1.12, 1.25, 1.20)
	m.ignite = true
	m.blind_mult = 1.8

	# 2. ash + toxic
	m = _reg(12, BIT_ASH | BIT_TOXIC, "ash_toxic", "Blight Smog", "Heavy ground-hugging smog lingers longer and deepens blindness", Color(0.54, 0.68, 0.40), 0.08, 1.25, 1.08, 0.55, 1.15)
	m.linger_mult = 1.25
	m.blind_mult = 1.6
	m.bonus_dps = 6.0

	# 3. ash + static
	m = _reg(13, BIT_ASH | BIT_STATIC, "ash_static", "Dry Lightning", "Charged ash clouds spontaneously arc volcanic lightning bolts", Color(0.42, 0.64, 0.86), 0.26, 1.05, 1.15, 1.10, 1.15)
	m.spark_interval = 0.48
	m.spark_damage = 26.0

	# 4. ash + coolant
	m = _reg(14, BIT_ASH | BIT_COOLANT, "ash_coolant", "Permafrost Haze", "Freezes ash onto engines, seizing them 35% faster with +15% drag", Color(0.66, 0.80, 0.86), 0.10, 1.20, 1.05, 0.45, 1.10)
	m.seize_rate_mult = 1.35
	m.drag_bonus = 0.15

	# 5. ash + ferro
	m = _reg(15, BIT_ASH | BIT_FERRO, "ash_ferro", "Slag Grit", "Heavy metallic grit adds +18% drag and deep choking blindness", Color(0.44, 0.43, 0.56), 0.04, 1.20, 0.95, 0.40, 1.15)
	m.drag_bonus = 0.18
	m.blind_mult = 1.5

	# 6. ash + brimstone
	m = _reg(16, BIT_ASH | BIT_BRIMSTONE, "ash_brimstone", "Volcanic Plume", "Wide ash-sulfur fallout doubles blindness and adds +12% vulnerability", Color(0.76, 0.70, 0.34), 0.14, 1.18, 1.18, 1.20, 1.15)
	m.blind_mult = 2.0
	m.vuln_bonus = 0.12

	# 7. ember + toxic
	m = _reg(17, BIT_EMBER | BIT_TOXIC, "ember_toxic", "Flashover Fume", "Ignites corroding raiders on contact for +10 caustic burn DPS", Color(0.84, 0.62, 0.22), 0.26, 1.00, 1.10, 1.30, 1.25)
	m.ignite = true
	m.bonus_dps = 10.0

	# 8. ember + vapor
	m = _reg(18, BIT_EMBER | BIT_VAPOR, "ember_vapor", "Fuel-Air Haze", "Wide hyper-flammable haze expands fuel blasts by +25%", Color(0.94, 0.26, 0.54), 0.30, 0.92, 1.22, 1.35, 1.20)
	m.blast_radius_mult = 1.25
	m.bonus_dps = 8.0

	# 9. ember + static
	m = _reg(19, BIT_EMBER | BIT_STATIC, "ember_static", "Plasma Exhaust", "Superheated plasma charges jolts 35% faster and scorches on contact", Color(0.82, 0.46, 0.92), 0.34, 0.95, 1.12, 1.40, 1.25)
	m.charge_rate_mult = 1.35
	m.ignite = true

	# 10. ember + ferro
	m = _reg(20, BIT_EMBER | BIT_FERRO, "ember_ferro", "Thermite Cloud", "White-hot iron sparks ignite raiders and sear armor (+14 DPS)", Color(0.96, 0.52, 0.30), 0.32, 1.05, 0.95, 1.20, 1.35)
	m.ignite = true
	m.bonus_dps = 14.0

	# 11. ember + brimstone
	m = _reg(21, BIT_EMBER | BIT_BRIMSTONE, "ember_brimstone", "Hellfire Haze", "Clinging volcanic fire ignites raiders and adds +15% vulnerability", Color(1.00, 0.64, 0.14), 0.34, 1.08, 1.14, 1.45, 1.30)
	m.ignite = true
	m.vuln_bonus = 0.15

	# 12. ember + resin
	m = _reg(22, BIT_EMBER | BIT_RESIN, "ember_resin", "Napalm Tar", "Sticky flaming clouds linger 30% longer, ignite raiders, and bog them down", Color(0.86, 0.32, 0.12), 0.26, 1.30, 0.96, 0.65, 1.25)
	m.ignite = true
	m.linger_mult = 1.30
	m.drag_bonus = 0.12

	# 13. toxic + vapor
	m = _reg(23, BIT_TOXIC | BIT_VAPOR, "toxic_vapor", "Nerve Mist", "Wide neuro-corrosive fuel mist adds +12% vulnerability and heavy swerve", Color(0.68, 0.62, 0.72), 0.20, 1.05, 1.20, 0.95, 1.20)
	m.vuln_bonus = 0.12
	m.sway_bonus = 1.4

	# 14. toxic + coolant
	m = _reg(24, BIT_TOXIC | BIT_COOLANT, "toxic_coolant", "Cryo-Blight", "Frostbite rot corrodes chilled engines (+8 DPS) and lingers 30% longer", Color(0.52, 0.94, 0.74), 0.18, 1.18, 1.06, 0.50, 1.15)
	m.bonus_dps = 8.0
	m.linger_mult = 1.30

	# 15. toxic + brimstone
	m = _reg(25, BIT_TOXIC | BIT_BRIMSTONE, "toxic_brimstone", "Blister Haze", "Dense chemical haze lingers 35% longer and burns for +12 blister DPS", Color(0.78, 0.92, 0.20), 0.20, 1.35, 1.10, 0.45, 1.25)
	m.bonus_dps = 12.0
	m.linger_mult = 1.35

	# 16. toxic + resin
	m = _reg(26, BIT_TOXIC | BIT_RESIN, "toxic_resin", "Acidic Slime", "Heavy clinging mire lingers 32% longer and dissolves trapped raiders (+10 DPS)", Color(0.52, 0.64, 0.20), 0.12, 1.32, 0.92, 0.35, 1.20)
	m.bonus_dps = 10.0
	m.linger_mult = 1.32

	# 17. vapor + static
	m = _reg(27, BIT_VAPOR | BIT_STATIC, "vapor_static", "Ionized Fuel", "Charges jolts 30% faster and sparks bolts across volatile fuel clouds", Color(0.58, 0.48, 0.98), 0.30, 0.95, 1.18, 1.15, 1.20)
	m.charge_rate_mult = 1.30
	m.spark_interval = 0.62
	m.spark_damage = 22.0

	# 18. vapor + brimstone
	m = _reg(28, BIT_VAPOR | BIT_BRIMSTONE, "vapor_brimstone", "Firedamp", "Vast explosive mine gas adds +15% vulnerability and wild swerving", Color(0.90, 0.56, 0.52), 0.24, 1.02, 1.22, 1.10, 1.20)
	m.vuln_bonus = 0.15
	m.sway_bonus = 1.2
	m.blast_radius_mult = 1.20

	# 19. static + ferro
	m = _reg(29, BIT_STATIC | BIT_FERRO, "static_ferro", "Gauss Dust", "Magnetized iron cloud pulls raiders inward and charges jolts 25% faster", Color(0.26, 0.54, 0.94), 0.26, 1.10, 1.00, 0.80, 1.20)
	m.pull_force = 9.5
	m.charge_rate_mult = 1.25

	# 20. static + brimstone
	m = _reg(30, BIT_STATIC | BIT_BRIMSTONE, "static_brimstone", "Fulminate Haze", "Crackling sulfur-static arcs strike nearby raiders and add +14% vuln", Color(0.66, 0.88, 0.56), 0.28, 1.05, 1.14, 1.15, 1.22)
	m.spark_interval = 0.58
	m.spark_damage = 24.0
	m.vuln_bonus = 0.14

	# 21. coolant + ferro
	m = _reg(31, BIT_COOLANT | BIT_FERRO, "coolant_ferro", "Cryo-Iron", "Frozen iron coating seizes engines 30% faster and adds +12% vulnerability", Color(0.50, 0.68, 0.88), 0.14, 1.18, 0.96, 0.45, 1.15)
	m.seize_rate_mult = 1.30
	m.vuln_bonus = 0.12

	# 22. coolant + resin
	m = _reg(32, BIT_COOLANT | BIT_RESIN, "coolant_resin", "Glacial Tar", "Flash-frozen resin adds +20% drag and lingers 30% longer", Color(0.48, 0.66, 0.64), 0.10, 1.32, 0.92, 0.35, 1.12)
	m.drag_bonus = 0.20
	m.linger_mult = 1.30

	# 23. ferro + brimstone
	m = _reg(33, BIT_FERRO | BIT_BRIMSTONE, "ferro_brimstone", "Pyrite Dust", "Heavy metallic sulfur marks raiders (+14% vuln) and drags them down", Color(0.74, 0.62, 0.32), 0.18, 1.15, 1.02, 0.85, 1.20)
	m.vuln_bonus = 0.14
	m.drag_bonus = 0.14

	# 24. ferro + resin
	m = _reg(34, BIT_FERRO | BIT_RESIN, "ferro_resin", "Ferrous Slag", "Thick magnetic tar pulls raiders inward and adds +20% drag", Color(0.44, 0.30, 0.34), 0.06, 1.30, 0.90, 0.35, 1.15)
	m.pull_force = 10.5
	m.drag_bonus = 0.20

	# 25. brimstone + resin
	m = _reg(35, BIT_BRIMSTONE | BIT_RESIN, "brimstone_resin", "Pitchfire Gum", "Sticky sulfur tar lingers 28% longer, adds +14% vuln and heavy swerve", Color(0.82, 0.60, 0.16), 0.16, 1.28, 0.98, 0.60, 1.22)
	m.linger_mult = 1.28
	m.vuln_bonus = 0.14
	m.sway_bonus = 1.2

	# --- 27 Three-Compound Ultimate Amalgamations (puff_kind 36..62) ---

	# 26. ash + ember + toxic
	m = _reg(36, BIT_ASH | BIT_EMBER | BIT_TOXIC, "ash_ember_toxic", "Fallout Smog", "Irradiated smog ignites and corrodes (+14 DPS) with deep blindness", Color(0.76, 0.56, 0.28), 0.26, 1.25, 1.16, 1.00, 1.40)
	m.ignite = true
	m.bonus_dps = 14.0
	m.blind_mult = 1.9

	# 27. ash + ember + static
	m = _reg(37, BIT_ASH | BIT_EMBER | BIT_STATIC, "ash_ember_static", "Pyroclastic Storm", "Supercell eruption ignites raiders while firing frequent lightning bolts", Color(0.72, 0.44, 0.64), 0.36, 1.12, 1.22, 1.35, 1.38)
	m.ignite = true
	m.spark_interval = 0.38
	m.spark_damage = 32.0

	# 28. ash + ember + ferro
	m = _reg(38, BIT_ASH | BIT_EMBER | BIT_FERRO, "ash_ember_ferro", "Forge Blast", "Superheated iron-ash ignites raiders, sears for +16 DPS, and drags hard", Color(0.84, 0.44, 0.32), 0.32, 1.18, 1.02, 1.05, 1.42)
	m.ignite = true
	m.bonus_dps = 16.0
	m.drag_bonus = 0.18

	# 29. ash + ember + brimstone
	m = _reg(39, BIT_ASH | BIT_EMBER | BIT_BRIMSTONE, "ash_ember_brimstone", "Caldera Cloud", "Massive blinding plume ignites raiders and stacks +18% vulnerability", Color(0.94, 0.58, 0.20), 0.36, 1.22, 1.24, 1.40, 1.40)
	m.ignite = true
	m.blind_mult = 2.0
	m.vuln_bonus = 0.18

	# 30. ash + toxic + coolant
	m = _reg(40, BIT_ASH | BIT_TOXIC | BIT_COOLANT, "ash_toxic_coolant", "Winter Blight", "Freezing necrotic smog seizes engines 40% faster while corroding (+12 DPS)", Color(0.58, 0.84, 0.72), 0.18, 1.30, 1.10, 0.40, 1.32)
	m.seize_rate_mult = 1.40
	m.bonus_dps = 12.0
	m.linger_mult = 1.30

	# 31. ash + toxic + brimstone
	m = _reg(41, BIT_ASH | BIT_TOXIC | BIT_BRIMSTONE, "ash_toxic_brimstone", "Mustard Fallout", "Long-lasting trench gas (+16 blister DPS, double blindness, +15% vuln)", Color(0.72, 0.78, 0.28), 0.22, 1.38, 1.16, 0.45, 1.38)
	m.bonus_dps = 16.0
	m.blind_mult = 2.0
	m.vuln_bonus = 0.15
	m.linger_mult = 1.35

	# 32. ash + static + ferro
	m = _reg(42, BIT_ASH | BIT_STATIC | BIT_FERRO, "ash_static_ferro", "Magneto-Storm", "EMP dustbowl pulls raiders inward while striking them with lightning", Color(0.36, 0.56, 0.82), 0.30, 1.16, 1.10, 0.85, 1.35)
	m.pull_force = 11.0
	m.spark_interval = 0.42
	m.spark_damage = 30.0

	# 33. ash + static + brimstone
	m = _reg(43, BIT_ASH | BIT_STATIC | BIT_BRIMSTONE, "ash_static_brimstone", "Tempest Ash", "Blinding thunderhead fires lightning bolts and marks for +16% vuln", Color(0.64, 0.76, 0.56), 0.32, 1.18, 1.20, 1.15, 1.36)
	m.spark_interval = 0.44
	m.spark_damage = 30.0
	m.vuln_bonus = 0.16
	m.blind_mult = 1.7

	# 34. ash + coolant + ferro
	m = _reg(44, BIT_ASH | BIT_COOLANT | BIT_FERRO, "ash_coolant_ferro", "Sleet Shrapnel", "Frozen ballast adds +22% drag, seizes 40% faster, and weakens armor", Color(0.52, 0.72, 0.84), 0.16, 1.25, 1.02, 0.40, 1.30)
	m.drag_bonus = 0.22
	m.seize_rate_mult = 1.40
	m.vuln_bonus = 0.14

	# 35. ash + ferro + brimstone
	m = _reg(45, BIT_ASH | BIT_FERRO | BIT_BRIMSTONE, "ash_ferro_brimstone", "Smelter Smog", "Choking foundry fumes double blindness, add +18% vuln and +18% drag", Color(0.66, 0.56, 0.38), 0.18, 1.24, 1.08, 0.75, 1.34)
	m.blind_mult = 2.0
	m.vuln_bonus = 0.18
	m.drag_bonus = 0.18

	# 36. ember + toxic + vapor
	m = _reg(46, BIT_EMBER | BIT_TOXIC | BIT_VAPOR, "ember_toxic_vapor", "Agent Wildfire", "Bio-napalm ignites raiders (+16 DPS) with +30% wider fuel blasts", Color(0.88, 0.46, 0.48), 0.36, 1.00, 1.24, 1.35, 1.45)
	m.ignite = true
	m.bonus_dps = 16.0
	m.blast_radius_mult = 1.30

	# 37. ember + toxic + brimstone
	m = _reg(47, BIT_EMBER | BIT_TOXIC | BIT_BRIMSTONE, "ember_toxic_brimstone", "Brimstone Blight", "Scorched earth ignites raiders for +18 blister DPS and +18% vuln", Color(0.92, 0.76, 0.16), 0.36, 1.22, 1.16, 1.25, 1.48)
	m.ignite = true
	m.bonus_dps = 18.0
	m.vuln_bonus = 0.18

	# 38. ember + toxic + resin
	m = _reg(48, BIT_EMBER | BIT_TOXIC | BIT_RESIN, "ember_toxic_resin", "Vitriol Pitch", "Clinging burning acid tar lingers 36% longer, ignites, and melts (+14 DPS)", Color(0.76, 0.50, 0.14), 0.28, 1.36, 0.98, 0.55, 1.40)
	m.ignite = true
	m.bonus_dps = 14.0
	m.linger_mult = 1.36

	# 39. ember + vapor + static
	m = _reg(49, BIT_EMBER | BIT_VAPOR | BIT_STATIC, "ember_vapor_static", "Arc-Firestorm", "Ball lightning ignites raiders, fires plasma bolts, and charges 45% faster", Color(0.86, 0.42, 0.96), 0.42, 0.95, 1.25, 1.50, 1.45)
	m.ignite = true
	m.spark_interval = 0.40
	m.spark_damage = 34.0
	m.charge_rate_mult = 1.45

	# 40. ember + vapor + brimstone
	m = _reg(50, BIT_EMBER | BIT_VAPOR | BIT_BRIMSTONE, "ember_vapor_brimstone", "Fuel-Air Hellfire", "Thermobaric haze ignites raiders with +20% vuln and +35% blast radius", Color(1.00, 0.50, 0.36), 0.40, 1.00, 1.28, 1.50, 1.45)
	m.ignite = true
	m.vuln_bonus = 0.20
	m.blast_radius_mult = 1.35

	# 41. ember + static + ferro
	m = _reg(51, BIT_EMBER | BIT_STATIC | BIT_FERRO, "ember_static_ferro", "Railgun Slag", "Electromagnetic furnace pulls raiders into molten arcs (+14 DPS, ignites)", Color(0.68, 0.54, 0.86), 0.36, 1.08, 1.05, 1.20, 1.42)
	m.pull_force = 11.0
	m.ignite = true
	m.bonus_dps = 14.0
	m.charge_rate_mult = 1.35

	# 42. ember + static + brimstone
	m = _reg(52, BIT_EMBER | BIT_STATIC | BIT_BRIMSTONE, "ember_static_brimstone", "Solar Flare", "Corona discharge ignites raiders, fires bolts, and adds +18% vulnerability", Color(1.00, 0.82, 0.46), 0.42, 1.06, 1.20, 1.45, 1.45)
	m.ignite = true
	m.spark_interval = 0.40
	m.spark_damage = 34.0
	m.vuln_bonus = 0.18

	# 43. ember + ferro + brimstone
	m = _reg(53, BIT_EMBER | BIT_FERRO | BIT_BRIMSTONE, "ember_ferro_brimstone", "Crucible Fume", "Molten iron-sulfur ignites raiders (+16 DPS, +16% vuln, +15% drag)", Color(0.96, 0.62, 0.22), 0.34, 1.15, 1.04, 1.20, 1.44)
	m.ignite = true
	m.bonus_dps = 16.0
	m.vuln_bonus = 0.16
	m.drag_bonus = 0.15

	# 44. ember + ferro + resin
	m = _reg(54, BIT_EMBER | BIT_FERRO | BIT_RESIN, "ember_ferro_resin", "Lava Slag", "Heavy magma anchor pulls raiders in, ignites them, and lingers 35% longer", Color(0.82, 0.30, 0.22), 0.30, 1.35, 0.94, 0.55, 1.38)
	m.pull_force = 11.5
	m.ignite = true
	m.linger_mult = 1.35

	# 45. ember + brimstone + resin
	m = _reg(55, BIT_EMBER | BIT_BRIMSTONE | BIT_RESIN, "ember_brimstone_resin", "Hell-Pitch", "Infernal glue ignites raiders, lingers 34% longer, +16% vuln and swerve", Color(0.94, 0.48, 0.12), 0.32, 1.34, 1.02, 0.75, 1.42)
	m.ignite = true
	m.linger_mult = 1.34
	m.vuln_bonus = 0.16
	m.sway_bonus = 1.5

	# 46. toxic + vapor + brimstone
	m = _reg(56, BIT_TOXIC | BIT_VAPOR | BIT_BRIMSTONE, "toxic_vapor_brimstone", "Chemical Warfare", "Vast nerve-blister cloud (+15 DPS, +20% vuln, severe swerving)", Color(0.82, 0.76, 0.44), 0.30, 1.18, 1.24, 0.90, 1.42)
	m.bonus_dps = 15.0
	m.vuln_bonus = 0.20
	m.sway_bonus = 1.8

	# 47. toxic + coolant + resin
	m = _reg(57, BIT_TOXIC | BIT_COOLANT | BIT_RESIN, "toxic_coolant_resin", "Permafrost Ooze", "Frozen toxic sludge adds +22% drag, seizes 38% faster, and corrodes (+12 DPS)", Color(0.46, 0.78, 0.56), 0.16, 1.38, 0.96, 0.30, 1.32)
	m.drag_bonus = 0.22
	m.seize_rate_mult = 1.38
	m.bonus_dps = 12.0

	# 48. toxic + brimstone + resin
	m = _reg(58, BIT_TOXIC | BIT_BRIMSTONE | BIT_RESIN, "toxic_brimstone_resin", "Plague Tar", "Festering mire lingers 40% longer with +16 blister DPS and +16% vuln", Color(0.68, 0.72, 0.16), 0.22, 1.40, 0.98, 0.35, 1.40)
	m.bonus_dps = 16.0
	m.vuln_bonus = 0.16
	m.linger_mult = 1.40

	# 49. vapor + static + brimstone
	m = _reg(59, BIT_VAPOR | BIT_STATIC | BIT_BRIMSTONE, "vapor_static_brimstone", "Lightning Damp", "Volatile storm-fuel fires lightning bolts and marks raiders for +18% vuln", Color(0.76, 0.72, 0.88), 0.36, 1.04, 1.24, 1.25, 1.38)
	m.spark_interval = 0.44
	m.spark_damage = 32.0
	m.vuln_bonus = 0.18
	m.blast_radius_mult = 1.25

	# 50. static + ferro + brimstone
	m = _reg(60, BIT_STATIC | BIT_FERRO | BIT_BRIMSTONE, "static_ferro_brimstone", "Tesla Pyrite", "Arc vortex pulls raiders into crackling bolts and adds +16% vuln", Color(0.54, 0.70, 0.76), 0.32, 1.14, 1.08, 0.95, 1.38)
	m.pull_force = 11.5
	m.spark_interval = 0.46
	m.spark_damage = 30.0
	m.vuln_bonus = 0.16

	# 51. coolant + ferro + resin
	m = _reg(61, BIT_COOLANT | BIT_FERRO | BIT_RESIN, "coolant_ferro_resin", "Cryo-Anchor", "Absolute lockdown: pulls raiders in, +25% drag, and seizes 45% faster", Color(0.42, 0.58, 0.72), 0.14, 1.36, 0.92, 0.30, 1.28)
	m.pull_force = 12.0
	m.drag_bonus = 0.25
	m.seize_rate_mult = 1.45

	# 52. ferro + brimstone + resin
	m = _reg(62, BIT_FERRO | BIT_BRIMSTONE | BIT_RESIN, "ferro_brimstone_resin", "Crucible Tar", "Magnetic sulfur-tar pulls raiders in, lingers 34% longer, and adds +18% vuln", Color(0.66, 0.46, 0.22), 0.18, 1.34, 0.96, 0.50, 1.34)
	m.pull_force = 11.5
	m.linger_mult = 1.34
	m.vuln_bonus = 0.18

	for builtin in _all:
		_defaults_by_mask[builtin.mask] = builtin.clone()
	_rebuild_effective_contradicts()
	load_overrides()


static func _reg(
	puff_kind: int,
	mask: int,
	id: String,
	p_name: String,
	effect_text: String,
	color: Color,
	glow: float,
	life_mult: float,
	spread_mult: float,
	heat_mult: float,
	damage_mult: float,
) -> MixDef:
	var m := MixDef.new()
	m.puff_kind = puff_kind
	m.mask = mask
	m.tier = _popcount(mask)
	m.id = id
	m.name = p_name
	m.effect_text = effect_text
	m.color = color
	m.glow = glow
	m.life_mult = life_mult
	m.spread_mult = spread_mult
	m.heat_mult = heat_mult
	m.damage_mult = damage_mult
	_all.append(m)
	_by_mask[mask] = m
	_by_kind[puff_kind] = m
	return m


static func _popcount(mask: int) -> int:
	var c := 0
	var x := mask
	while x != 0:
		c += x & 1
		x >>= 1
	return c


static func _rebuild_effective_contradicts() -> void:
	_effective_contradicts.assign(CONTRADICTS_MASK)
	for m in _all:
		if m.is_custom:
			# Clear every partner from each member's row, in both directions.
			for i in COMP_COUNT:
				if m.mask & (1 << i):
					_effective_contradicts[i] &= ~m.mask


static func by_mask(mask: int) -> MixDef:
	ensure_init()
	return _by_mask.get(mask, null)


static func get_default_for_mask(mask: int) -> MixDef:
	ensure_init()
	return _defaults_by_mask.get(mask, null)


static func mask_to_compound_ids(mask: int) -> Array[String]:
	ensure_init()
	var ids: Array[String] = []
	for i in COMP_COUNT:
		if mask & (1 << i):
			ids.append(COMPOUND_IDS[i])
	return ids


static func mask_has_default_clash(mask: int) -> bool:
	ensure_init()
	for i in COMP_COUNT:
		if (mask & (1 << i)) != 0 and (mask & CONTRADICTS_MASK[i]) != 0:
			return true
	return false


static func blended_color_for_mask(mask: int) -> Color:
	ensure_init()
	var total := Color(0.0, 0.0, 0.0, 0.0)
	var count := 0
	for i in COMP_COUNT:
		if mask & (1 << i):
			var base: MixDef = _by_mask[1 << i]
			total += base.color
			count += 1
	return total / float(count) if count > 0 else Color(0.95, 0.94, 0.90)


static func get_or_create_mix_for_mask(mask: int) -> MixDef:
	ensure_init()
	if mask <= 0:
		return null
	if _by_mask.has(mask):
		return _by_mask[mask]
	for slot in range(CUSTOM_START_KIND, MIX_TOTAL_KINDS):
		if _by_kind[slot] != null:
			continue
		var ids := mask_to_compound_ids(mask)
		var names: Array[String] = []
		for cid in ids:
			names.append(cid.capitalize())
		var m := _reg(slot, mask, "_".join(ids), " + ".join(names),
			"Custom amalgamated smoke mixture.", blended_color_for_mask(mask),
			0.18, 1.0, 1.0, 1.0, 1.0)
		m.is_custom = true
		_rebuild_effective_contradicts()
		return m
	return null


static func remove_custom_mix(mask: int) -> bool:
	ensure_init()
	var m: MixDef = _by_mask.get(mask, null)
	if m == null or not m.is_custom:
		return false
	_by_mask.erase(mask)
	_by_kind[m.puff_kind] = null
	_all.erase(m)
	_rebuild_effective_contradicts()
	return true


static func reset_mix_to_default(mask: int) -> bool:
	ensure_init()
	if not _defaults_by_mask.has(mask):
		return remove_custom_mix(mask)
	var m: MixDef = _by_mask[mask]
	m.copy_from(_defaults_by_mask[mask])
	return true


static func is_mix_modified(m: MixDef) -> bool:
	ensure_init()
	if m == null:
		return false
	return m.is_custom or not m.equals_values(_defaults_by_mask.get(m.mask, null))


static func modified_mixes() -> Array[MixDef]:
	ensure_init()
	var modified: Array[MixDef] = []
	for m in _all:
		if is_mix_modified(m):
			modified.append(m)
	return modified


static func auto_effect_text(m: MixDef) -> String:
	ensure_init()
	var effects: Array[String] = []
	if m.ignite:
		effects.append("Ignites raiders")
	if m.bonus_dps > 0.0:
		effects.append("+%s DPS" % str(m.bonus_dps))
	if m.spark_interval > 0.0:
		effects.append("%s damage every %ss from sparks" % [m.spark_damage, m.spark_interval])
	if m.pull_force > 0.0:
		effects.append("pulls raiders inward")
	if m.drag_bonus > 0.0:
		effects.append("+%d%% drag" % roundi(m.drag_bonus * 100.0))
	if m.vuln_bonus > 0.0:
		effects.append("+%d%% vulnerability" % roundi(m.vuln_bonus * 100.0))
	if m.sway_bonus > 0.0:
		effects.append("increases swerving")
	var multipliers := {
		"seize rate": m.seize_rate_mult, "charge rate": m.charge_rate_mult,
		"blindness": m.blind_mult, "status duration": m.linger_mult,
		"blast radius": m.blast_radius_mult, "damage": m.damage_mult,
		"lifetime": m.life_mult, "spread": m.spread_mult,
	}
	for label: String in multipliers:
		var factor := float(multipliers[label])
		if absf(factor - 1.0) > 0.001:
			effects.append("%+d%% %s" % [roundi((factor - 1.0) * 100.0), label])
	if effects.is_empty():
		return "Custom smoke blend."
	var description := ", ".join(effects)
	return description.left(1).to_upper() + description.substr(1) + "."


static func to_gdscript_snippet(m: MixDef) -> String:
	ensure_init()
	var data := JSON.stringify(m.to_dict(), "\t")
	return "SmokeMixtures.get_or_create_mix_for_mask(%d).apply_dict(%s)" % [m.mask, data]


static func all_modified_gdscript() -> String:
	ensure_init()
	var snippets: Array[String] = []
	for m in modified_mixes():
		snippets.append(to_gdscript_snippet(m))
	return "\n\n".join(snippets)


static func save_overrides(target_path: String = "") -> Dictionary:
	ensure_init()
	var entries: Array[Dictionary] = []
	for m in modified_mixes():
		entries.append(m.to_dict())
	var payload := JSON.stringify({"version": 1, "mixes": entries}, "\t")
	var path := target_path if target_path != "" else OVERRIDES_RES_PATH
	var directory := path.get_base_dir()
	if directory != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null and target_path == "":
		path = OVERRIDES_USER_PATH
		file = FileAccess.open(path, FileAccess.WRITE)
	var error := FileAccess.get_open_error()
	if file != null:
		file.store_string(payload)
		file.flush()
		error = file.get_error()
		file.close()
	return {"ok": error == OK, "path": path, "error": "" if error == OK else error_string(error), "count": entries.size()}


static func load_overrides(path_override: String = "") -> void:
	ensure_init()
	var paths: Array[String] = []
	if path_override != "":
		paths.append(path_override)
	else:
		# Layer committed repo overrides first, then local device edits on top (mobile + desktop).
		paths.append(OVERRIDES_RES_PATH)
		paths.append(OVERRIDES_USER_PATH)
	var loaded_any := false
	for path in paths:
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var payload: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if not payload is Dictionary or not payload.get("mixes") is Array:
			continue
		var entries: Array = payload["mixes"]
		for entry: Variant in entries:
			if not entry is Dictionary:
				continue
			var mask := int(MixDef._number(entry.get("mask", 0), 0.0))
			if mask > 0:
				var m := get_or_create_mix_for_mask(mask)
				if m != null:
					m.apply_dict(entry)
					loaded_any = true
	if loaded_any:
		_rebuild_effective_contradicts()


static func export_overrides_dict() -> Dictionary:
	ensure_init()
	var entries: Array[Dictionary] = []
	for m in modified_mixes():
		entries.append(m.to_dict())
	return {"version": 1, "mixes": entries}


static func import_overrides_dict(payload: Dictionary, save_local: bool = true) -> int:
	ensure_init()
	if not payload.get("mixes") is Array:
		return 0
	reset_all_overrides(false)
	var count := 0
	for entry: Variant in payload["mixes"]:
		if not entry is Dictionary:
			continue
		var mask := int(MixDef._number(entry.get("mask", 0), 0.0))
		if mask > 0:
			var m := get_or_create_mix_for_mask(mask)
			if m != null:
				m.apply_dict(entry)
				count += 1
	_rebuild_effective_contradicts()
	if save_local:
		save_overrides(OVERRIDES_USER_PATH)
	return count


static func reset_all_overrides(delete_files: bool = false) -> void:
	ensure_init()
	for i in range(_all.size() - 1, -1, -1):
		var m := _all[i]
		if m.is_custom:
			_by_mask.erase(m.mask)
			_by_kind[m.puff_kind] = null
			_all.remove_at(i)
		else:
			m.copy_from(_defaults_by_mask[m.mask])
	_rebuild_effective_contradicts()
	if delete_files:
		for path: String in [OVERRIDES_RES_PATH, OVERRIDES_USER_PATH]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func is_compound(id: String) -> bool:
	ensure_init()
	return _id_to_index.has(id)


static func compound_index(id: String) -> int:
	ensure_init()
	return int(_id_to_index.get(id, -1))


static func compound_bit(id: String) -> int:
	ensure_init()
	var idx := compound_index(id)
	return (1 << idx) if idx >= 0 else 0


static func owned_mask(levels: Dictionary) -> int:
	ensure_init()
	var mask := 0
	for i in COMP_COUNT:
		if int(levels.get(COMPOUND_IDS[i], 0)) > 0:
			mask |= 1 << i
	return mask


static func owned_count(levels: Dictionary) -> int:
	ensure_init()
	return _popcount(owned_mask(levels))


static func owned_compound_ids(levels: Dictionary) -> Array[String]:
	ensure_init()
	return mask_to_compound_ids(owned_mask(levels))


static func blocked_compound_ids(levels: Dictionary) -> Array[String]:
	ensure_init()
	var mask := owned_mask(levels)
	var out: Array[String] = []
	if mask == 0:
		return out
	for i in COMP_COUNT:
		if (mask & (1 << i)) == 0 and (mask & _effective_contradicts[i]) != 0:
			out.append(COMPOUND_IDS[i])
	return out


static func can_add_compound(id: String, levels: Dictionary) -> bool:
	ensure_init()
	var idx := compound_index(id)
	if idx < 0:
		return true
	if int(levels.get(id, 0)) > 0:
		return true
	var mask := owned_mask(levels)
	if _popcount(mask) >= MAX_COMPOUNDS:
		return false
	return (mask & _effective_contradicts[idx]) == 0


static func active_mix(levels: Dictionary) -> MixDef:
	ensure_init()
	var mask := owned_mask(levels)
	if mask == 0:
		return null
	return _by_mask.get(mask, null)


static func preview_mix_with(compound_id: String, levels: Dictionary) -> MixDef:
	ensure_init()
	if not is_compound(compound_id):
		return null
	if int(levels.get(compound_id, 0)) > 0:
		return null
	if not can_add_compound(compound_id, levels):
		return null
	var next_mask := owned_mask(levels) | compound_bit(compound_id)
	return _by_mask.get(next_mask, null)


static func by_puff_kind(k: int) -> MixDef:
	ensure_init()
	if k < 0 or k >= _by_kind.size():
		return null
	return _by_kind[k]


static func mask_for_puff_kind(k: int) -> int:
	ensure_init()
	var m := by_puff_kind(k)
	return m.mask if m != null else 0


static func all_mixes() -> Array[MixDef]:
	ensure_init()
	return _all
