class_name SmokeMixtures
extends RefCounted

# The coloured smokes: four compounds, and the six pairs of them.
#
# A pair is only ever both of its compounds at once. Its clouds carry both
# colours and a raider in them gets both effects, so there is nothing to learn
# about a pair that its two halves have not already shown.
#
# Compound indices, and with them the bits and the puff kinds of the single
# compounds, are fixed by the native samplers (native/sim_accel). The gaps
# (0, 3, 6, 7, 8) belong to compounds that no longer exist.

const MAX_COMPOUNDS := 2
const COMP_COUNT := 9 # slots in a native smoke sample, gaps included

const COMP_EMBER := 1
const COMP_TOXIC := 2
const COMP_STATIC := 4
const COMP_COOLANT := 5

const BIT_EMBER := 1 << COMP_EMBER
const BIT_TOXIC := 1 << COMP_TOXIC
const BIT_STATIC := 1 << COMP_STATIC
const BIT_COOLANT := 1 << COMP_COOLANT

const _COMPOUND_INDEX := {
	"ember": COMP_EMBER,
	"toxic": COMP_TOXIC,
	"static": COMP_STATIC,
	"coolant": COMP_COOLANT,
}
const COMPOUND_IDS: Array[String] = ["ember", "toxic", "static", "coolant"]

const MIX_START_KIND := 11 # 0 = white, compound index + 1 = single compounds, 10 = steam, 11..16 = pairs
const MIX_TOTAL_KINDS := 160 # Exclusive upper bound for airborne damaging kinds

const PAIR_DAMAGE_MULT := 1.3
const FROST_DRAG := 0.25 # of a chilled raider's top speed
const COMPOUND_FX_RATE := 0.8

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
	var tier: int # how many compounds
	var id: String
	var name: String
	var effect_text: String # for the designer; players never see it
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
	var secondary_color: Color = Color(1.0, 1.0, 1.0)
	var secondary_mix: float = 0.0
	var color_mode: int = COLOR_MODE_SOLID
	var scale_mult: float = 1.0
	var density_mult: float = 1.0
	var turbulence_mult: float = 1.0
	var ambient_fx: int = FX_NONE
	var ambient_fx_rate: float = 0.0

	# Keep the editable numeric fields in sync across copy, persistence and comparison.
	const FLOAT_FIELDS: Array[String] = [
		"glow", "secondary_mix", "scale_mult", "density_mult", "turbulence_mult",
		"ambient_fx_rate", "life_mult", "spread_mult", "heat_mult", "damage_mult",
		"bonus_dps", "spark_interval", "spark_damage", "drag_bonus", "vuln_bonus",
		"seize_rate_mult", "charge_rate_mult", "linger_mult", "blind_mult",
		"sway_bonus", "pull_force",
	]

	func clone() -> MixDef:
		var result := MixDef.new()
		result.puff_kind = puff_kind
		result.mask = mask
		result.tier = tier
		result.id = id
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
			"mask": mask, "id": id,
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
		# definitions must retain their slot and mask.
		if puff_kind == 0:
			mask = maxi(0, int(_number(d.get("mask"), mask)))
			tier = SmokeMixtures._popcount(mask)
			id = str(d.get("id", id))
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


static func ensure_init() -> void:
	if _initialized:
		return
	_initialized = true
	_by_kind.resize(MIX_TOTAL_KINDS)
	for i in MIX_TOTAL_KINDS:
		_by_kind[i] = null

	_reg_compound(COMP_EMBER, "ember", "Ember Smoke", "Raiders killed in it explode", Color(0.96, 0.32, 0.20), 0.18, FX_CINDERS)
	_reg_compound(COMP_TOXIC, "toxic", "Toxic Smoke", "Keeps corroding raiders after they leave it", Color(0.50, 0.86, 0.30), 0.12, FX_NONE)
	_reg_compound(COMP_STATIC, "static", "Shock Smoke", "Charges raiders until lightning jumps off them", Color(0.62, 0.40, 1.00), 0.24, FX_SPARKS)
	_reg_compound(COMP_COOLANT, "coolant", "Frost Smoke", "Slows raiders, then freezes them solid", Color(0.62, 0.92, 1.00), 0.12, FX_FROST_MIST)
	var kind := MIX_START_KIND
	for i in COMPOUND_IDS.size():
		for j in range(i + 1, COMPOUND_IDS.size()):
			_reg_pair(kind, compound_bit(COMPOUND_IDS[i]), compound_bit(COMPOUND_IDS[j]))
			kind += 1

	for builtin in _all:
		_defaults_by_mask[builtin.mask] = builtin.clone()
	load_overrides()


static func _reg_compound(index: int, id: String, p_name: String, effect_text: String, color: Color, glow: float, fx: int) -> void:
	var m := _reg(index + 1, 1 << index, id, p_name, effect_text, color, glow)
	m.ambient_fx = fx
	m.ambient_fx_rate = COMPOUND_FX_RATE if fx != FX_NONE else 0.0
	if index == COMP_COOLANT:
		m.drag_bonus = FROST_DRAG


static func _reg_pair(kind: int, bit_a: int, bit_b: int) -> void:
	var a: MixDef = _by_mask[bit_a]
	var b: MixDef = _by_mask[bit_b]
	var m := _reg(kind, bit_a | bit_b, "%s_%s" % [a.id, b.id],
		"%s + %s" % [a.name.get_slice(" ", 0), b.name.get_slice(" ", 0)],
		"%s. %s" % [a.effect_text, b.effect_text], a.color, (a.glow + b.glow) * 0.5)
	m.secondary_color = b.color
	m.secondary_mix = 1.0
	m.color_mode = COLOR_MODE_SWIRL
	m.ambient_fx = a.ambient_fx | b.ambient_fx
	m.ambient_fx_rate = COMPOUND_FX_RATE
	m.damage_mult = PAIR_DAMAGE_MULT
	m.drag_bonus = maxf(a.drag_bonus, b.drag_bonus)


static func _reg(
	puff_kind: int,
	mask: int,
	id: String,
	p_name: String,
	effect_text: String,
	color: Color,
	glow: float,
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


static func by_mask(mask: int) -> MixDef:
	ensure_init()
	return _by_mask.get(mask, null)


static func get_default_for_mask(mask: int) -> MixDef:
	ensure_init()
	return _defaults_by_mask.get(mask, null)


static func mask_to_compound_ids(mask: int) -> Array[String]:
	ensure_init()
	var ids: Array[String] = []
	for id in COMPOUND_IDS:
		if mask & compound_bit(id):
			ids.append(id)
	return ids


static func blended_color_for_mask(mask: int) -> Color:
	ensure_init()
	var total := Color(0.0, 0.0, 0.0, 0.0)
	var count := 0
	for id in mask_to_compound_ids(mask):
		total += (_by_mask[compound_bit(id)] as MixDef).color
		count += 1
	return total / float(count) if count > 0 else Color(0.95, 0.94, 0.90)


static func reset_mix_to_default(mask: int) -> bool:
	ensure_init()
	if not _defaults_by_mask.has(mask):
		return false
	var m: MixDef = _by_mask[mask]
	m.copy_from(_defaults_by_mask[mask])
	return true


static func is_mix_modified(m: MixDef) -> bool:
	ensure_init()
	if m == null:
		return false
	return not m.equals_values(_defaults_by_mask.get(m.mask, null))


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
		"damage": m.damage_mult,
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
	return "SmokeMixtures.by_mask(%d).apply_dict(%s)" % [m.mask, data]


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
				var m := by_mask(mask)
				if m != null:
					m.apply_dict(entry)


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
			var m := by_mask(mask)
			if m != null:
				m.apply_dict(entry)
				count += 1
	if save_local:
		save_overrides(OVERRIDES_USER_PATH)
	return count


static func reset_all_overrides(delete_files: bool = false) -> void:
	ensure_init()
	for m in _all:
		m.copy_from(_defaults_by_mask[m.mask])
	if delete_files:
		for path: String in [OVERRIDES_RES_PATH, OVERRIDES_USER_PATH]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func is_compound(id: String) -> bool:
	return _COMPOUND_INDEX.has(id)


static func compound_bit(id: String) -> int:
	return (1 << int(_COMPOUND_INDEX[id])) if _COMPOUND_INDEX.has(id) else 0


# The compounds in the car's smoke. The debug menu can fit more than the smoke
# holds; the surplus is left out, so there is always a mixture for the mask.
static func owned_mask(levels: Dictionary) -> int:
	var mask := 0
	var held := 0
	for id in COMPOUND_IDS:
		if held < MAX_COMPOUNDS and int(levels.get(id, 0)) > 0:
			mask |= compound_bit(id)
			held += 1
	return mask


static func owned_count(levels: Dictionary) -> int:
	ensure_init()
	return _popcount(owned_mask(levels))


static func owned_compound_ids(levels: Dictionary) -> Array[String]:
	ensure_init()
	return mask_to_compound_ids(owned_mask(levels))


static func active_mix(levels: Dictionary) -> MixDef:
	ensure_init()
	var mask := owned_mask(levels)
	if mask == 0:
		return null
	return _by_mask.get(mask, null)


static func by_puff_kind(k: int) -> MixDef:
	ensure_init()
	if k < 0 or k >= _by_kind.size():
		return null
	return _by_kind[k]


static func all_mixes() -> Array[MixDef]:
	ensure_init()
	return _all
