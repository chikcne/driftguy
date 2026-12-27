class_name BiomeDirector
extends Node3D

# Runs what the biomes bring beyond a wave sheet: their enter, update and exit
# hooks, their hazards and creatures, the clock they show underground, the
# nemesis that comes at midnight and Hell's final boss. main.gd calls
# setup(), reset(), update() and on_enemy_killed(); EnemySystem calls the
# rest from its own update and render.
#
# Which biome (_biome): the one the car is in, as the spawner has it.
#
#   none --first update of a round--> A --the car crosses a border--> B ...
#   any --reset(), or the round clock runs backwards--> none
#
# Leaving a biome calls its exit() and its hazards', entering one its
# enter() and theirs. Hazards and creatures are built the first time they
# are needed and kept for the life of the game.
#
# The nemesis schedule (_nemesis_tier, the tiers sent this round): tier 1 of
# the biome the car is in is announced NEMESIS_WARNING seconds before
# Biome.MIDNIGHT so that it arrives on it, and one tier more every
# Biome.NEMESIS_EVERY seconds after, whether or not the earlier ones are
# dead. A clock moved past several at once (debug) sends them all. The biome
# is asked first (Biome.spawn_nemesis); the declared one is sent when it
# answers null. A nemesis's health and ram damage do not grow with the clock
# or the biome's baseline: its declaration's numbers are what it has.
#
# The director also keeps what the biomes share: the car modifiers
# (car_mods), the marks and fires on the ground, the boss bar, and the
# round's tally of what hurt the car (damage_by_tag).

const NEMESIS_WARNING := 8.0
const BOSS_WALL_GUARD := 1.0 # seconds, renewed every frame
const NEMESIS_JACKPOT := 400.0 # scrap a tier 1 nemesis drops; each tier above adds as much again
const JACKPOT_PIECES := 24
const FINAL_BOSS_WARNING := 6.0
const FINAL_BOSS_REACH := 450.0 # metres of path left at which the final boss comes
const STAGE_DISTANCE := 500.0
const MAX_MARKS := 16
const MARK_CLOSING_SCALE := 2.6
const MAX_LANES := 8
const MAX_PATCHES := 24
const MAX_FIRES := 24
const FIRE_PUFFS_PER_SQUARE_METRE := 0.38 # a second; the War Train's fires burn as thick
const FIRE_MAX_PUFFS := 40.0
const FIRE_IGNITE_EVERY := 0.4
const BURN_FLASH_EVERY := 0.45

static var body_material: Material # shaded and outlined as the raiders are
static var glow_material: Material # unshaded vertex colours

var ctx := BiomeContext.new()

var _biome: Biome = null
var _actors: Array[BiomeHazard] = [] # activated by entry or spawn, never by staging
var _creatures: Array[BiomeCreature] = [] # the creatures among them
var _drawn_actors := {}
var _stage_progress := {}
var _staging := false
var _thinkers: Array[EnemySystem.Enemy] = [] # live enemies whose kind has a "think"
var _dismissed := false
var _nemesis_tier := 0
var _pending: Array = [] # nemeses and bosses there was nowhere to put: [kind, tier, biome id, final]
var _final_boss_sent := false
var _last_time := 0.0
var _mark_rings: Array[MeshInstance3D] = []
var _mark_mats: Array[StandardMaterial3D] = []
var _marks_used := 0
var _lanes: Array[MeshInstance3D] = [] # two a lane: the strip, and the part filled so far
var _lane_mats: Array[StandardMaterial3D] = []
var _lanes_used := 0
var _patches: Array[MeshInstance3D] = []
var _patch_mats: Array[StandardMaterial3D] = []
var _patches_used := 0
var _fires: Array[GroundFire] = []
var _shielded: Array[EnemySystem.Enemy] = []
var _bosses: Array[EnemySystem.Enemy] = [] # nemeses and final bosses alive
var _cover := Biome.SmokeCover.new()
var _bar_title := ""
var _bar_share := -1.0
var _bar_second := -1.0
var _bar_notches := PackedFloat32Array()
var _bar_shown := false
var _burn_flash := 0.0

# What a hazard asks of the car this frame: see CarMods.
var car_mods := CarMods.new()
# Health the car has lost to each tag this round: {"fire": 31.0, ...}.
var damage_by_tag := {}


class GroundFire:
	extends RefCounted
	var x := 0.0
	var z := 0.0
	var radius := 3.0
	var life := 0.0
	var damage := 0.0 # to the car, a second
	var tag := "fire"
	var puffs := 0.0
	var ignite := 0.0


func setup(main: Node) -> void:
	ctx.main = main
	ctx.director = self
	ctx.car = main._car
	ctx.enemies = main._enemies
	ctx.world = main._world
	ctx.combat = main._combat
	ctx.effects = main._effects
	ctx.audio = main._audio
	ctx.smoke = main._smoke
	ctx.gibs = main._gibs
	ctx.hud = main._hud
	ctx.spawner = main._spawner
	ctx.stats = main._stats
	ctx.biome = Biomes.named("desert")
	ctx.enemies.director = self
	ctx.car_mods = car_mods

	body_material = ctx.enemies.enemy_material
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow_material = glow

	for biome in Biomes.all():
		for creature: BiomeCreature in biome.creatures:
			ctx.gibs.set_alias(creature.id, creature.gibs)
			if not creature.glows.is_empty():
				main._vehicle_lights.set_glows(creature.id, creature.glows)
			elif not creature.lamps:
				main._vehicle_lights.set_unlit(creature.id)
		for variant: Dictionary in biome.variants:
			if variant.has("glows"):
				main._vehicle_lights.set_glows(variant["id"], variant["glows"])

	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.05
	torus.rings = 40
	torus.ring_segments = 6
	for i in MAX_MARKS * 2:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = true
		mat.render_priority = 21
		var ring := MeshInstance3D.new()
		ring.name = "BiomeMark_%d" % i
		ring.mesh = torus
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_mark_rings.append(ring)
		_mark_mats.append(mat)
	var strip := PlaneMesh.new()
	strip.size = Vector2(1.0, 1.0)
	for i in MAX_LANES * 2:
		_lane_mats.append(_ground_material(20))
		_lanes.append(_ground_mesh("BiomeLane_%d" % i, strip, _lane_mats[i]))
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 32
	disc.rings = 1
	for i in MAX_PATCHES:
		_patch_mats.append(_ground_material(19))
		_patches.append(_ground_mesh("BiomePatch_%d" % i, disc, _patch_mats[i]))


func _exit_tree() -> void:
	# Scene teardown can bypass the normal biome exit.
	if _biome is BiomeHell:
		(_biome as BiomeHell).clear_callbacks()
	# Even a staged actor can own nodes outside its batches (lights, audio).
	# A replacement game scene needs fresh actors after those nodes are freed.
	Biomes._by_id.clear()


static func _ground_material(priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.render_priority = priority
	return mat


func _ground_mesh(node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


# A round is starting.
func reset() -> void:
	_leave_biome()
	_nemesis_tier = 0
	_pending.clear()
	_final_boss_sent = false
	_last_time = 0.0
	_fires.clear()
	_shielded.clear()
	_bosses.clear()
	_once.clear()
	car_mods.clear()
	damage_by_tag.clear()
	_bar_share = -1.0
	_show_boss_bar()


# Every simulated frame, after the spawner and before the enemies move.
func update(dt: float, time_s: float) -> void:
	if time_s < _last_time - 1.0:
		reset() # the round clock was put back: a new round
	_last_time = time_s
	ctx.spawner = ctx.main._spawner
	ctx.stats = ctx.main._stats
	ctx.dt = dt
	ctx.time = time_s
	ctx.midnight = SimMath.saturate(time_s / Biome.MIDNIGHT)
	ctx.hp_scale = EnemySystem.Spawner.hp_scale_at(time_s)
	ctx.damage_scale = EnemySystem.Spawner.damage_scale_at(time_s)
	ctx.nitro = ctx.main._nitro_level

	var here := ctx.spawner.biome if ctx.spawner.biome != null else Biomes.at(ctx.car.x, ctx.car.z)
	if here != _biome:
		_leave_biome()
		_biome = here
		ctx.biome = here
		for creature: BiomeCreature in here.creatures:
			_build(creature)
		here.enter(ctx)
		for hazard: BiomeHazard in here.hazards:
			_build(hazard)
			hazard.enter(ctx)

	# A direct start or teleport can skip the approach. Finish any remaining
	# looks one per frame while playing, with normal lazy binding on spawn.
	if not stage_next(here):
		var into := Route.into_biome(ctx.car.x)
		if into >= Route.BIOME_SPAN - STAGE_DISTANCE:
			stage_next(Biomes.at(ctx.car.x + STAGE_DISTANCE, ctx.car.z))
		elif into <= STAGE_DISTANCE:
			stage_next(Biomes.at(ctx.car.x - STAGE_DISTANCE, ctx.car.z))

	if _dismissed:
		_sweep_dismissed()
	_biome.update(dt, ctx)
	for hazard: BiomeHazard in _biome.hazards:
		hazard.update(dt, ctx)
	for creature in _creatures:
		creature.update(dt, ctx)
	_biome.show_clock(ctx)
	_update_thinkers(dt)
	_update_nemesis(time_s)
	_update_final_boss()
	_send_pending()
	_guard_bosses()
	_update_fires(dt)
	_show_boss_bar()


func _leave_biome() -> void:
	if _biome == null:
		return
	for hazard: BiomeHazard in _biome.hazards:
		hazard.exit(ctx)
	_biome.exit(ctx)
	_biome = null
	ctx.camera_back = 1.0
	ctx.camera_lean = Vector2.ZERO


# One cache fill per frame. Keep declaration order as later hazards can use
# earlier ones' materials. Only update() at the border calls enter().
func stage_next(biome: Biome) -> bool:
	var step: int = _stage_progress.get(biome, 0)
	if step < 0:
		return false
	if step == 0:
		BiomeProps.meshes_for(biome.id)
		_stage_progress[biome] = 1
		return true
	var actors := biome.creatures.size() + biome.hazards.size()
	while step <= actors:
		var index := step - 1
		step += 1
		var actor: BiomeHazard = biome.creatures[index] if index < biome.creatures.size() else biome.hazards[index - biome.creatures.size()]
		if actor._built:
			continue
		_staging = true
		_build(actor)
		_staging = false
		_stage_progress[biome] = step
		return true
	var look := step - actors - 1
	if look < biome.variants.size():
		var spec: EnemySystem.EnemySpec = ctx.enemies.specs.get(biome.variants[look]["id"])
		if spec != null:
			ctx.enemies.variants.look_mesh(spec, "body")
		_stage_progress[biome] = step + 1
		return true
	_stage_progress[biome] = -1
	return false


func _build(actor: BiomeHazard) -> void:
	if not actor._built:
		actor._built = true
		actor._stage = self
		actor.build(ctx)
	if _staging or _actors.has(actor):
		return
	_actors.append(actor)
	if actor is BiomeCreature:
		_creatures.append(actor)


# --- called by EnemySystem ---

func on_spawn(driver: BiomeCreature, e: EnemySystem.Enemy) -> void:
	_build(driver)
	driver.on_spawn(e, ctx)


func steer(driver: BiomeCreature, e: EnemySystem.Enemy) -> void:
	if not e.gone:
		driver.steer(e, ctx.dt, ctx)


func note_thinker(e: EnemySystem.Enemy) -> void:
	_thinkers.append(e)


func note_dismissed() -> void:
	_dismissed = true


# The field was emptied: a round is being reset.
func clear_enemies() -> void:
	_thinkers.clear()
	_pending.clear()
	_dismissed = false


func begin_render() -> void:
	for actor: BiomeHazard in _drawn_actors:
		for batch in actor._batches:
			batch.begin()
	_marks_used = 0
	_lanes_used = 0
	_patches_used = 0


# Just before the dead are counted: a shielded enemy gets back whatever
# this frame took off it.
func before_sweep() -> void:
	for i in range(_shielded.size() - 1, -1, -1):
		var e := _shielded[i]
		if e.shield and e.life == EnemySystem.LIFE_ACTIVE:
			e.hp = maxf(e.hp, e.shield_hp)
		else:
			_shielded.remove_at(i)


func note_shielded(e: EnemySystem.Enemy) -> void:
	if not _shielded.has(e):
		_shielded.append(e)


func draw(driver: BiomeCreature, e: EnemySystem.Enemy, time_s: float) -> void:
	if not e.gone:
		driver.draw_one(e, time_s, ctx)


func finish_render(time_s: float) -> void:
	for creature in _creatures:
		creature.draw(time_s, ctx)
	if _biome != null:
		for hazard: BiomeHazard in _biome.hazards:
			hazard.draw(time_s, ctx)
	for actor in _actors:
		# A previously empty batch already starts at zero. Check after all
		# draws since actors can also push into another actor's light batches.
		var was_drawn := _drawn_actors.has(actor)
		var drawn := false
		for batch in actor._batches:
			if batch.count > 0:
				drawn = true
			if was_drawn or batch.count > 0:
				batch.commit()
		if drawn and not was_drawn:
			_drawn_actors[actor] = true
		elif was_drawn and not drawn:
			_drawn_actors.erase(actor)
	for fire in _fires:
		var flicker := 0.75 + 0.25 * sin(time_s * 17.0 + fire.x)
		mark_patch(fire.x, fire.z, fire.radius, Color(1.0, 0.42, 0.08, 0.34 * flicker * SimMath.saturate(fire.life / 0.6)))
	for i in range(_marks_used * 2, _mark_rings.size()):
		_mark_rings[i].visible = false
	for i in range(_lanes_used * 2, _lanes.size()):
		_lanes[i].visible = false
	for i in range(_patches_used, _patches.size()):
		_patches[i].visible = false


# --- called by main ---

# The car's physics step is about to run, and has run.
func before_car_step() -> void:
	car_mods.before_step(ctx.car)


func after_car_step(dt: float) -> void:
	car_mods.after_step(ctx.car, dt)


# What a raider's ram on the car comes to: a nemesis's does not grow with
# the clock. Also where the biome hears of the hit.
func scale_hit(e: EnemySystem.Enemy, damage: float, closing_speed: float) -> float:
	if e.flat:
		damage *= DevTuning.enemy_damage_scale / maxf(0.01, ctx.damage_scale)
	if _biome != null:
		_biome.on_player_hit(e, damage, closing_speed, ctx)
	return damage


func on_blast(x: float, z: float, radius: float, damage: float) -> void:
	if _biome != null:
		_biome.on_blast(x, z, radius, damage, ctx)


# A monster's spit has landed. True when the biome dealt with it itself.
func on_spit(kind: String, x: float, z: float, radius: float) -> bool:
	return _biome != null and _biome.on_spit(kind, x, z, radius, ctx)


func on_petrol(x: float, z: float) -> bool:
	return _biome != null and _biome.on_petrol(x, z, ctx)


func on_shell(x: float, z: float, radius: float) -> void:
	if _biome != null:
		_biome.on_shell(x, z, radius, ctx)


func on_jolt(x: float, z: float, damage: float) -> void:
	if _biome != null:
		_biome.on_jolt(x, z, damage, ctx)


func steam_scale() -> float:
	return _biome.steam_scale if _biome != null else 1.0


func on_enemy_wrecked(e: EnemySystem.Enemy) -> void:
	if _biome != null:
		_biome.on_enemy_wrecked(e, ctx)


# How the place the car is in changes the tyre smoke laid there.
func smoke_cover(x: float, z: float) -> Biome.SmokeCover:
	_cover.life = 1.0
	_cover.growth = 1.0
	_cover.launch = 1.0
	if _biome != null and _biome.covers_smoke:
		_biome.smoke_cover(x, z, _cover)
	return _cover


func on_smoke(x: float, z: float, compound: int, puffs: int) -> void:
	if _biome != null:
		_biome.on_smoke(x, z, compound, puffs, ctx)


# After the scrap, the fireball or dust and the gibs of any kill.
func on_enemy_killed(e: EnemySystem.Enemy) -> void:
	var spec := e.spec as EnemySystem.EnemySpec
	if spec.driver != null:
		spec.driver.on_killed(e, ctx)
	if _biome != null:
		_biome.on_enemy_killed(e, ctx)
	if e.tier > 0:
		var decl: Dictionary = Biomes.named(e.nemesis_of).nemesis
		ctx.drop_scrap(e.x, e.z, JACKPOT_PIECES, float(decl.get("jackpot", NEMESIS_JACKPOT)) * float(e.tier))
		ctx.ring(e.x, e.z, spec.radius * 4.0)
		ctx.shake(0.9)
		ctx.audio.level_up()
		if ctx.main.has_method("nemesis_killed"):
			ctx.main.nemesis_killed(e.nemesis_of, e.tier)
	if e.final_boss:
		ctx.ring(e.x, e.z, spec.radius * 5.0)
		ctx.shake(1.0)
		if ctx.main.has_method("win_run"):
			ctx.main.win_run()


# --- the nemesis and the final boss ---

func _update_nemesis(time_s: float) -> void:
	var due := Biome.MIDNIGHT + Biome.NEMESIS_EVERY * float(_nemesis_tier)
	if time_s < due - NEMESIS_WARNING:
		return
	_nemesis_tier += 1
	send_nemesis(_nemesis_tier, maxf(0.5, due - time_s))


# Announces the nemesis of the biome the car is in, at `tier`. The biome may
# bring its own (Biome.spawn_nemesis): then it does its own warning, and the
# enemy it answers with is the one that counts.
func send_nemesis(tier: int, warning: float = NEMESIS_WARNING) -> void:
	var biome := ctx.biome
	var own: Variant = biome.spawn_nemesis(tier, ctx)
	if own is EnemySystem.Enemy:
		_mark_boss(own, tier, biome.id, false)
		return
	var kind := ctx.enemies.variants.tier_kind(biome.nemesis, tier)
	_announce_boss("nemesis", warning, kind, tier, biome.id, false, biome.nemesis_point(tier, ctx))


# Announces the final boss of the biome the car is in, if it has one. It
# comes by itself when the car nears the end of the path; this is also the
# way to bring it on for a test.
func send_final_boss() -> void:
	if ctx.biome.final_boss.is_empty():
		return
	_final_boss_sent = true
	var own: Variant = ctx.biome.spawn_final_boss(ctx)
	if own is EnemySystem.Enemy:
		_mark_boss(own, 0, ctx.biome.id, true)
		return
	_announce_boss("final", FINAL_BOSS_WARNING, ctx.biome.final_boss["kind"], 0, ctx.biome.id, true, Vector2.INF)


func _update_final_boss() -> void:
	if _final_boss_sent or _biome.final_boss.is_empty():
		return
	if Route.distance_to_outpost(ctx.car.x, ctx.car.z) <= FINAL_BOSS_REACH:
		send_final_boss()


func _announce_boss(icon: String, warning: float, kind: String, tier: int, biome_id: String, final: bool, at: Vector2) -> void:
	var bearing := ctx.spawner.travel + SimMath.rand_signed(0.5)
	if at.is_finite():
		bearing = atan2(at.x - ctx.car.x, at.y - ctx.car.z)
	var threat := ctx.spawner.announce(icon, warning, kind, 1, ctx.car, bearing, {"big": true, "hp_scale": DevTuning.enemy_health_scale, "at": at, "always": true})
	threat.on_release = func(released: EnemySystem.Threat) -> void:
		if released.members.is_empty():
			_pending.append([kind, tier, biome_id, final]) # nowhere to put it: it comes as soon as there is
		for e in released.members:
			_mark_boss(e, tier, biome_id, final)


func _mark_boss(e: EnemySystem.Enemy, tier: int, biome_id: String, final: bool) -> void:
	e.tier = tier
	e.nemesis_of = biome_id if tier > 0 else ""
	e.final_boss = final
	e.flat = true
	e.keep = final
	_bosses.append(e)


# The native code takes a share of an enemy's full health when it meets hard
# scenery at speed, all of it above 100 km/h: a nemesis that charges into a
# rock would be dead at once, and the unlock paid to a car that never fought
# it. While this cooldown runs it takes none. A boss that wears a shield
# (BiomeContext.shield) sees to it by itself, and may read the cooldown.
func _guard_bosses() -> void:
	for e in _bosses:
		if e.life == EnemySystem.LIFE_ACTIVE and not e.shield:
			e.wall_hit_cooldown = BOSS_WALL_GUARD


func _send_pending() -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var entry: Array = _pending[i]
		var e := ctx.spawn_offscreen(entry[0], {"hp_scale": DevTuning.enemy_health_scale, "always": true})
		if e != null:
			_mark_boss(e, entry[1], entry[2], entry[3])
			_pending.remove_at(i)


# --- enemies the biomes' code looks after ---

func _update_thinkers(dt: float) -> void:
	for i in range(_thinkers.size() - 1, -1, -1):
		var e := _thinkers[i]
		if e.life == EnemySystem.LIFE_GONE:
			_thinkers[i] = _thinkers[_thinkers.size() - 1]
			_thinkers.pop_back()
		elif e.life == EnemySystem.LIFE_ACTIVE:
			(e.spec as EnemySystem.EnemySpec).think.call(e, dt, ctx)


# Takes out the enemies BiomeContext.dismiss() was called on.
func _sweep_dismissed() -> void:
	_dismissed = false
	var active := ctx.enemies.active
	for i in range(active.size() - 1, -1, -1):
		var e := active[i]
		if not e.gone:
			continue
		active[i] = active[active.size() - 1]
		active.pop_back()
		e.life = EnemySystem.LIFE_GONE
		ctx.enemies._grid_valid = false


# --- the boss bar ---

# Shows `title` with `share` of its health left, and a second gauge under it
# when `second` is 0 or more, for this frame. Called every frame it shows.
func boss_bar(title: String, share: float, second: float = -1.0, notches: PackedFloat32Array = PackedFloat32Array()) -> void:
	_bar_title = title
	_bar_share = clampf(share, 0.0, 1.0)
	_bar_second = second
	_bar_notches = notches


# What a biome asked for this frame, or the nemesis or boss longest alive.
func _show_boss_bar() -> void:
	if _bar_share < 0.0:
		for i in range(_bosses.size() - 1, -1, -1):
			if _bosses[i].life != EnemySystem.LIFE_ACTIVE and _bosses[i].life != EnemySystem.LIFE_BURROWED:
				_bosses.remove_at(i)
		if not _bosses.is_empty():
			var boss := _bosses[0]
			_bar_title = (boss.spec as EnemySystem.EnemySpec).title
			_bar_share = boss.hp / maxf(1.0, boss.max_hp)
			_bar_second = -1.0
			_bar_notches = PackedFloat32Array()
	if _bar_share >= 0.0:
		ctx.hud.set_boss_bar(_bar_title, _bar_share, _bar_second, _bar_notches)
		_bar_shown = true
	elif _bar_shown:
		ctx.hud.set_boss_bar("", -1.0)
		_bar_shown = false
	_bar_share = -1.0


# --- fire on the ground ---

# A patch of ground that burns for `seconds`: flames and soot, `damage` a
# second to a car in it (continuous: it neither waits for nor starts the
# moment of safety after a hit), and it sets alight raiders that drive
# through and smoke that drifts over.
func add_fire(x: float, z: float, radius: float, seconds: float, damage: float, tag: String = "fire") -> void:
	if _fires.size() >= MAX_FIRES:
		_fires.pop_front()
	var fire := GroundFire.new()
	fire.x = x
	fire.z = z
	fire.radius = radius
	fire.life = seconds
	fire.damage = damage
	fire.tag = tag
	_fires.append(fire)
	ctx.smoke.trigger_heat_at(x, z, radius, true)


func _update_fires(dt: float) -> void:
	_burn_flash = maxf(0.0, _burn_flash - dt)
	for i in range(_fires.size() - 1, -1, -1):
		var fire := _fires[i]
		fire.life -= dt
		if fire.life <= 0.0:
			_fires.remove_at(i)
			continue
		if SimMath.in_view(fire.x, fire.z, fire.radius + 4.0):
			fire.puffs += minf(FIRE_MAX_PUFFS, FIRE_PUFFS_PER_SQUARE_METRE * PI * fire.radius * fire.radius) * SimMath.saturate(fire.life / 0.8) * dt
			while fire.puffs >= 1.0:
				fire.puffs -= 1.0
				var a := randf() * TAU
				var r := sqrt(randf()) * fire.radius
				var px := fire.x + sin(a) * r
				var pz := fire.z + cos(a) * r
				ctx.smoke.emit(
					SmokeSystem.PUFF_FIRE if randf() < 0.8 else SmokeSystem.PUFF_SOOT,
					px, DesertTerrain.ground_height(px, pz) + 0.3, pz,
					SimMath.rand_signed(0.8), randf_range(0.8, 2.4), SimMath.rand_signed(0.8),
					randf_range(0.55, 0.95), 1.3, randf_range(0.45, 0.8), 0.85, 2.2,
				)
		fire.ignite -= dt
		if fire.ignite <= 0.0:
			fire.ignite = FIRE_IGNITE_EVERY
			ctx.enemies.ignite_area(fire.x, fire.z, fire.radius, 1.5)
		var reach := fire.radius + 0.6
		if fire.damage > 0.0 and ctx.distance_to_car(fire.x, fire.z) < reach:
			ctx.burn_car(fire.damage * dt, fire.tag)


# Continuous damage has landed: flash and rumble, but not every frame.
func note_burn() -> void:
	if _burn_flash > 0.0:
		return
	_burn_flash = BURN_FLASH_EVERY
	ctx.hud.flash_damage()
	ctx.main._haptic(60)


func note_damage(tag: String, damage: float) -> void:
	damage_by_tag[tag] = float(damage_by_tag.get(tag, 0.0)) + damage


# --- once ---

var _once := {}


# True the first time it is asked about `key` in a round, false after.
func once(key: String) -> bool:
	if _once.has(key):
		return false
	_once[key] = true
	return true


# --- warnings on the ground ---

# A strip on the ground from (x, z), `length` metres along `heading` and
# `width` across: where something is about to charge, sweep or fall in a
# line. The strip fills from its near end as `left` runs from 1 to 0.
func mark_lane(x: float, z: float, heading: float, length: float, width: float, left: float, color: Color) -> void:
	if _lanes_used >= MAX_LANES:
		return
	var u := SimMath.saturate(left)
	var fx := sin(heading)
	var fz := cos(heading)
	for part in 2:
		var reach := length if part == 0 else length * (1.0 - u)
		var node := _lanes[_lanes_used * 2 + part]
		node.visible = reach > 0.05
		if not node.visible:
			continue
		var cx := x + fx * reach * 0.5
		var cz := z + fz * reach * 0.5
		node.position = Vector3(cx, DesertTerrain.ground_height(cx, cz) + 0.4, -cz)
		node.rotation.y = PI - heading
		node.scale = Vector3(width, 1.0, reach)
		_lane_mats[_lanes_used * 2 + part].albedo_color = Color(color.r, color.g, color.b, 0.22 if part == 0 else lerpf(0.6, 0.3, u))
	_lanes_used += 1


# A flat disc of colour on the ground: a pool, scorched earth, a place that
# will be dangerous or still is. Its opacity is the colour's alpha. Call it
# from draw(), every frame it shows.
func mark_patch(x: float, z: float, radius: float, color: Color) -> void:
	if _patches_used >= MAX_PATCHES:
		return
	var node := _patches[_patches_used]
	node.visible = true
	node.position = Vector3(x, DesertTerrain.ground_height(x, z) + 0.35, -z)
	node.scale = Vector3(radius, 1.0, radius)
	_patch_mats[_patches_used].albedo_color = color
	_patches_used += 1


# A ring the size of what is coming and a second closing in on it, as the
# sandworm and the War Train's shells have. `left` runs from 1 to 0.
func mark(x: float, z: float, radius: float, left: float, color: Color) -> void:
	if _marks_used >= MAX_MARKS:
		return
	var u := SimMath.saturate(left)
	var at := Vector3(x, DesertTerrain.ground_height(x, z) + 0.45, -z)
	var size_ring := _mark_rings[_marks_used * 2]
	size_ring.visible = true
	size_ring.position = at
	size_ring.scale = Vector3(radius, 0.6, radius)
	_mark_mats[_marks_used * 2].albedo_color = Color(color.r, color.g, color.b, 0.9)
	var closing := radius * lerpf(1.0, MARK_CLOSING_SCALE, u)
	var closing_ring := _mark_rings[_marks_used * 2 + 1]
	closing_ring.visible = true
	closing_ring.position = at
	closing_ring.scale = Vector3(closing, 0.6, closing)
	_mark_mats[_marks_used * 2 + 1].albedo_color = Color(1.0, 0.95, 0.6, lerpf(0.95, 0.35, u))
	_marks_used += 1
