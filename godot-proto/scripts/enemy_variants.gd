class_name EnemyVariants
extends RefCounted

# Turns what a biome declares (Biome.variants, creatures, nemesis and
# final_boss) into enemy kinds in EnemySystem.specs, and makes the meshes
# their looks need. design/BIOME_GUIDE.md has the how-to.
#
# A variant is an existing kind under a new id. Everything that asks what
# kind it is (the native AI, the monsters' and specials' scripts, gibs,
# lamps) is told the kind it is a variant of, so it behaves as that kind
# does; only its numbers, flags and look differ. One declaration:
#
#   "id"      the new kind's id, as wave sheets name it. Ids are global:
#             start it with the biome's id.
#   "of"      the kind it is a variant of: a stock kind or an earlier variant.
#   "name"    what the debug clock calls it.
#
#   Numbers, as multipliers on the base kind's: "hp", "damage", "speed",
#   "accel", "turn", "scrap", "front_armor", "ram_scale" (these eight follow
#   Dev Mode's tuning of the base kind), and "grip", "mass", "sway",
#   "side_armor", "rear_armor", "hit_scale".
#
#   "set"     values and flags by EnemySpec field name, as they are and not
#             as multipliers: {"molotov": true, "fragile": false,
#             "recycles": false, "front_armor": 30.0}.
#   "traits"  numbers the base kind's script reads in place of its own
#             constants: see TRAITS.
#
#   Look. Any of these gives the variant a mesh of its own, made from the
#   base kind's:
#   "tint"    a colour every vertex colour is multiplied by.
#   "colors"  {from: to}: exact colours of the base model swapped for others
#             (the Palette constant it was built with, before any tint).
#   "scale"   a number: the model, and the body the game collides with, that
#             many times the size.
#   "parts"   func(kit: ModelKit) adding boxes, cylinders and blobs in the
#             model's own space (metres, +Z forward), after the scale.
#   "model"   func(kit: ModelKit) building the whole body, in place of the
#             stock one: tint, colours, scale and parts then apply to it.
#
#   "think"   func(enemy, dt, ctx: BiomeContext), called every frame for each
#             one alive: the place for one changed habit.
#
# What can and cannot vary without touching native/ is in the guide. In short:
# natively drawn vehicles (bike, firebike, buggy, truck, interceptor, rig)
# share EnemySystem.VEHICLE_SLOTS mesh batches, bike riders are always the
# stock rider, and the native AI's own constants cannot be changed per kind.

# The traits each stock kind's script reads, with what they stand in for.
const TRAITS := {
	"camel": {
		"spit_cooldown": "seconds between spits (DevTuning.camel_spit_cooldown)",
		"spit_radius": "metres the bile covers (MonsterSystem.SPIT_RADIUS)",
		"keep_near": "closer than this it backs off (CAMEL_NEAR)",
		"keep_far": "further than this it closes in (CAMEL_FAR)",
	},
	"worm": {
		"warn_seconds": "seconds the ring shows before the breach (DevTuning.worm_warn_seconds)",
		"up_seconds": "seconds it stays up (DevTuning.worm_up_seconds)",
		"strike_range": "metres from the car it strikes from (WORM_STRIKE_RANGE)",
		"rest": "multiplier on the seconds it rests between strikes",
		"strike_point": "func(x, z) -> Vector2: where near a point it may come up; Vector2.INF, nowhere, and it does not strike",
		"furrow": "func(x, z): draws its passing in place of the furrow of dust",
		"breached": "func(enemy): called as it comes up",
	},
	"scarab": {
		"run_seconds": "seconds it runs before digging in (SCARAB_SECONDS)",
	},
	"drummer": {
		"heal_share": "share of its health a beat gives an ally back (DevTuning.drummer_heal_frac)",
	},
	"carrier": {
		"pod": "the id of the kind it drops, in place of Drop Pods",
	},
	"pod": {
		"hatches": "the id of the kind it hatches, in place of bikes (and then never a buggy)",
		"hatch_count": "how many it hatches (DevTuning.pod_hatch_bikes)",
	},
	"bomber": {
		"fuse_seconds": "seconds from priming to the blast (DevTuning.bomber_fuse_seconds)",
		"blast_radius": "metres the blast reaches (DevTuning.bomber_blast_radius)",
	},
}

const MULT_KEYS: Array[String] = [
	"hp", "damage", "speed", "accel", "turn", "scrap", "front_armor", "ram_scale",
	"grip", "mass", "sway", "side_armor", "rear_armor", "hit_scale",
]
const LOOK_KEYS: Array[String] = ["tint", "colors", "scale", "parts", "model"]
const KNOWN_KEYS: Array[String] = [
	"id", "of", "kind", "name", "set", "traits", "think", "glows",
	"tier_hp", "tier_damage", "tier_speed", "jackpot",
]
# Every EnemySpec field a variant starts with a copy of.
const COPIED: Array[String] = [
	"kind", "molotov", "monster", "fragile", "recycles", "anchored", "hit_scale", "radius", "hp", "speed",
	"accel", "turn", "grip", "damage", "scrap", "half_length", "half_width", "height", "mass", "sway",
	"wreck_seconds", "wreck_spin", "front_armor", "side_armor", "rear_armor", "front_bonus", "side_bonus",
	"rear_bonus", "ram_arc", "ram_scale", "custom_raider",
]
const COLOR_MATCH := 0.02

var _enemies: EnemySystem
var _models := {} # look root -> {part name: Mesh}
var _by_biome := {} # biome id -> its own kinds (Array[EnemySpec])
var _meshes := {} # "look/part" -> Mesh
var _problems: PackedStringArray = []
# Every mistake found in a biome's declarations since the game started, as
# printed: tools/verify_biome.gd fails on any.
var problems: PackedStringArray = []


func setup(enemies: EnemySystem) -> void:
	_enemies = enemies


# The stock model of one part of a kind ("body" for a vehicle; a camel has a
# "body" and a "leg"). Variants' meshes are made from these.
func add_model(look_root: String, part: String, mesh: Mesh) -> void:
	if not _models.has(look_root):
		_models[look_root] = {}
	_models[look_root][part] = mesh


# Makes kinds of everything `biome` declares. Problems are printed as errors,
# which tools/verify_biome.gd and the landing check both catch.
func declare_biome(biome: Biome) -> void:
	var own: Array[EnemySystem.EnemySpec] = []
	for decl: Dictionary in biome.variants:
		var spec := _add_variant(decl, biome.id)
		if spec != null:
			own.append(spec)
	_by_biome[biome.id] = own
	for creature: BiomeCreature in biome.creatures:
		_add_creature(creature, biome.id)
	biome.nemesis = _resolve_boss(biome.nemesis, "%s_nemesis" % biome.id, biome.id)
	if not biome.final_boss.is_empty():
		biome.final_boss = _resolve_boss(biome.final_boss, "%s_final_boss" % biome.id, biome.id)
	_check_sheet(biome)
	for problem in _problems:
		push_error(problem)
		problems.append(problem)
	_problems.clear()


# A nemesis or final boss: an inline variant becomes a kind, and either way
# the declaration ends up naming it in "kind".
func _resolve_boss(decl: Dictionary, id: String, biome_id: String) -> Dictionary:
	if decl.has("of"):
		var inline := decl.duplicate()
		inline["id"] = id
		inline.erase("kind")
		_add_variant(inline, biome_id)
		decl = decl.duplicate()
		decl["kind"] = id
	elif not _enemies.specs.has(decl.get("kind", "")):
		_problems.append("Biome '%s': its nemesis or final boss names the kind '%s', which does not exist." % [biome_id, decl.get("kind", "")])
		decl = {"kind": "rig"}
	return decl


func _add_variant(decl: Dictionary, biome_id: String) -> EnemySystem.EnemySpec:
	var id: String = decl.get("id", "")
	var of: String = decl.get("of", "")
	if id.is_empty() or not _enemies.specs.has(of):
		_problems.append("Biome '%s': a variant needs an \"id\" and an \"of\" naming an existing kind (id '%s', of '%s')." % [biome_id, id, of])
		return null
	if _enemies.specs.has(id):
		_problems.append("Biome '%s': the enemy kind '%s' is declared twice. Ids are global: start them with the biome's id." % [biome_id, id])
		return null
	for key: String in decl:
		if not (key in MULT_KEYS or key in LOOK_KEYS or key in KNOWN_KEYS):
			_problems.append("Biome '%s': variant '%s' has an unknown key \"%s\"." % [biome_id, id, key])
	var base: EnemySystem.EnemySpec = _enemies.specs[of]
	var spec := _copy(base, id)
	spec.base = base
	spec.title = decl.get("name", id.capitalize())
	for stat in MULT_KEYS:
		if not decl.has(stat):
			continue
		if stat in EnemySystem.EnemySpec.TUNED:
			spec.mults[stat] = float(decl[stat])
		else:
			spec.set(stat, float(spec.get(stat)) * float(decl[stat]))
	var set_values: Dictionary = decl.get("set", {})
	for field: String in set_values:
		if not field in spec:
			_problems.append("Biome '%s': variant '%s' sets \"%s\", which is not an EnemySpec field." % [biome_id, id, field])
		elif field in EnemySystem.EnemySpec.TUNED:
			spec.fixed[field] = float(set_values[field])
		else:
			spec.set(field, set_values[field])
	spec.traits = base.traits.duplicate()
	var known_traits: Dictionary = TRAITS.get(spec.kind, {})
	var traits: Dictionary = decl.get("traits", {})
	for key: String in traits:
		if not known_traits.has(key):
			_problems.append("Biome '%s': variant '%s' sets the trait \"%s\", which '%s' does not read. It reads: %s." % [biome_id, id, key, spec.kind, ", ".join(known_traits.keys())])
		spec.traits[key] = traits[key]
	if decl.has("think"):
		spec.think = decl["think"]

	var has_look := false
	for key in LOOK_KEYS:
		has_look = has_look or decl.has(key)
	if has_look:
		spec.look = id
		spec.look_decl = {}
		for key in LOOK_KEYS:
			if decl.has(key):
				spec.look_decl[key] = decl[key]
		var scale := float(decl.get("scale", 1.0))
		spec.look_scale = base.look_scale * scale
		spec.look_decl["scale"] = spec.look_scale
		for size: String in ["radius", "half_length", "half_width", "height"]:
			spec.set(size, float(spec.get(size)) * scale)
	_enemies.specs[id] = spec
	return spec


func _add_creature(creature: BiomeCreature, biome_id: String) -> void:
	if creature.id.is_empty() or _enemies.specs.has(creature.id):
		_problems.append("Biome '%s': a creature needs an id no other enemy kind has (got '%s')." % [biome_id, creature.id])
		return
	if not _enemies.specs.has(creature.like):
		_problems.append("Biome '%s': creature '%s' is `like` the kind '%s', which does not exist." % [biome_id, creature.id, creature.like])
		return
	var spec := _copy(_enemies.specs[creature.like], creature.id)
	spec.kind = creature.id
	spec.title = creature.title if not creature.title.is_empty() else creature.id.capitalize()
	spec.monster = true
	spec.custom_raider = creature.mechanical
	spec.molotov = false
	spec.traits = {}
	spec.look_root = creature.id
	spec.look = creature.id
	spec.look_scale = 1.0
	spec.driver = creature
	for field: String in creature.stats:
		if field in spec:
			spec.set(field, creature.stats[field])
		else:
			_problems.append("Biome '%s': creature '%s' sets \"%s\", which is not an EnemySpec field." % [biome_id, creature.id, field])
	EnemySystem.note_stock(spec)
	creature.spec = spec
	_enemies.specs[creature.id] = spec


# The nemesis kind for a tier past the first: the same thing with more
# health, damage and speed. Made the first time the tier is reached.
func tier_kind(decl: Dictionary, tier: int) -> String:
	var kind: String = decl["kind"]
	if tier <= 1:
		return kind
	var id := "%s_t%d" % [kind, tier]
	if not _enemies.specs.has(id):
		var extra := float(tier - 1)
		var spec := _add_variant({
			"id": id,
			"of": kind,
			"name": "%s %d" % [(_enemies.specs[kind] as EnemySystem.EnemySpec).title, tier],
			"hp": 1.0 + float(decl.get("tier_hp", 0.6)) * extra,
			"damage": 1.0 + float(decl.get("tier_damage", 0.25)) * extra,
			"speed": 1.0 + float(decl.get("tier_speed", 0.03)) * extra,
		}, "")
		spec.driver = (_enemies.specs[kind] as EnemySystem.EnemySpec).driver
		spec.think = (_enemies.specs[kind] as EnemySystem.EnemySpec).think
		_enemies.apply_tuning()
	return id


static func _copy(base: EnemySystem.EnemySpec, id: String) -> EnemySystem.EnemySpec:
	var spec := EnemySystem.EnemySpec.new(base.kind, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0)
	for field in COPIED:
		spec.set(field, base.get(field))
	spec.id = id
	spec.look_root = base.look_root
	spec.look = base.look
	spec.look_decl = base.look_decl
	spec.look_scale = base.look_scale
	spec.driver = base.driver
	spec.think = base.think
	return spec


# Every kind a biome's sheet, quotas and events name has to exist.
func _check_sheet(biome: Biome) -> void:
	var named := {}
	for row: Array in biome.waves:
		for entry: Array in row[1]:
			named[entry[0]] = "its waves"
	for quota: Dictionary in biome.quotas:
		named[quota.get("kind", "")] = "a quota"
	for event: Dictionary in biome.events:
		for pack: Dictionary in event.get("packs", []):
			named[pack.get("kind", "")] = "the event '%s'" % event.get("id", "")
	for kind: String in named:
		if not _enemies.specs.has(kind):
			_problems.append("Biome '%s': %s names the kind '%s', which does not exist." % [biome.id, named[kind], kind])
	var needed := int(ceil(Biome.MIDNIGHT / 60.0)) + 1
	if biome.waves.size() < needed:
		_problems.append("Biome '%s': its wave sheet has %d rows; it needs one for each of minutes 0 to %d." % [biome.id, biome.waves.size(), needed - 1])


# --- looks -----------------------------------------------------------------

# Makes the looks of all of a biome's own kinds, so that none is made in the
# middle of a fight: one takes some 20 ms, the first time only. The spawner
# calls it as it takes the biome's sheet up.
func warm_looks(biome_id: String) -> void:
	for spec: EnemySystem.EnemySpec in _by_biome.get(biome_id, []):
		look_mesh(spec, "body")


# The mesh of one part of a kind's look: the stock model, or the variant's
# version of it, made the first time it is asked for.
func look_mesh(spec: EnemySystem.EnemySpec, part: String, scaled: bool = true) -> Mesh:
	var key := "%s/%s" % [spec.look, part]
	if _meshes.has(key):
		return _meshes[key]
	var stock: Mesh = (_models.get(spec.look_root, {}) as Dictionary).get(part)
	var mesh := stock
	if stock != null and not spec.look_decl.is_empty():
		var decl := spec.look_decl
		if not scaled:
			decl = decl.duplicate()
			decl["scale"] = 1.0
		mesh = derive_mesh(stock, decl, part == "body")
	_meshes[key] = mesh
	return mesh


# `source` recoloured, scaled and added to as a look declares. `with_parts`
# is false for the parts of a model that "parts" does not belong on.
static func derive_mesh(source: Mesh, decl: Dictionary, with_parts: bool = true) -> ArrayMesh:
	var out := ArrayMesh.new()
	if with_parts and decl.has("model"):
		var whole := ModelKit.new()
		(decl["model"] as Callable).call(whole)
		source = whole.build()
	var tint: Color = decl.get("tint", Color.WHITE)
	var swaps: Dictionary = decl.get("colors", {})
	var scale := float(decl.get("scale", 1.0))
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if not is_equal_approx(scale, 1.0):
			for i in vertices.size():
				vertices[i] *= scale
			arrays[Mesh.ARRAY_VERTEX] = vertices
		if arrays[Mesh.ARRAY_COLOR] != null:
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i in colors.size():
				var color := colors[i]
				for from: Color in swaps:
					if absf(color.r - from.r) < COLOR_MATCH and absf(color.g - from.g) < COLOR_MATCH and absf(color.b - from.b) < COLOR_MATCH:
						color = Color(swaps[from], color.a)
						break
				colors[i] = Color(color.r * tint.r, color.g * tint.g, color.b * tint.b, color.a)
			arrays[Mesh.ARRAY_COLOR] = colors
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if with_parts and decl.has("parts"):
		var kit := ModelKit.new()
		(decl["parts"] as Callable).call(kit)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kit.build().surface_get_arrays(0))
	return out
