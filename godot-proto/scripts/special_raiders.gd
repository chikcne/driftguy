class_name SpecialRaiders
extends Node3D

# Specialist wasteland vehicles inspired by survivor-like archetypes that fit
# Driftguy's drifting, tyre smoke, nitrous and ramming loop:
#
#   Nitro Bomber ("bomber"): volatile fuel-drum buggy that rushes in, primes
#     when close, burning or badly hurt, projects a closing ground blast ring,
#     and detonates with heavy friendly-fire damage that chain-primes nearby
#     bombers. Killing it before the fuse finishes triggers an enemy-only chain
#     blast (so close-range weapons are never cheaply punished); frost smoke
#     holds its fuse while frozen.
#
#   Scrap Hauler ("hoarder"): gleaming gold treasure runner announced as a
#     special chase. Once spotted it panics and weaves away across the dunes,
#     spilling bonus scrap every 20% HP lost. Drifting smoke across its path
#     blinds and slows it; destroying it drops a scrap jackpot plus a repair
#     crate before its escape timer runs out.
#
#   War Drummer ("drummer"): armored speaker-rig that cruises inside raider
#     packs, projecting a pulsing crimson rally aura that speeds up nearby
#     allies, clears stagger and patches a little hull damage on every beat
#     (never healing bosses). Tyre smoke, nets or frost jam its speakers and
#     collapse the aura.
#
#   Bike Carrier ("carrier") & Drop Pod ("pod"): heavy teal cage-truck that
#     prowls at mid-range and periodically brakes to drop two fragile Drop Pods
#     behind it. Each pod shakes with a shrinking amber countdown ring for a
#     few seconds: smash it with the car, smoke or weapons for bonus scrap, or
#     it cracks open into fresh raiders.

const BOMBER_CHASE := 0
const BOMBER_PRIMED := 1

const HOARDER_CRUISE := 0
const HOARDER_FLEE := 1
const HOARDER_ESCAPE := 2

const DRUMMER_ACTIVE := 0
const DRUMMER_JAMMED := 1

const CARRIER_PROWL := 0
const CARRIER_DEPLOY := 1

const POD_ARMED := 0

const SPECIAL_LEAVING := 9
const SPECIAL_DETONATE := 10
const SPECIAL_HATCH := 11

# Nitro Bomber (most thresholds live in DevTuning)
const BOMBER_HURT_PRIME_RANGE := 22.0
const BOMBER_PLAYER_KICK := 11.0
const BOMBER_PLAYER_SPIN := 2.0
const MAX_BOMBERS := 64

# Scrap Hauler (range, escape timer, spill step/scrap live in DevTuning)
const HOARDER_ABANDON_RANGE := 165.0
const HOARDER_ESCAPE_MAX := 5.5
const HOARDER_SPILL_PIECES := 2
const MAX_HOARDERS := 4

# War Drummer (radius, beat, speed, heal, stagger, orbit, jam live in DevTuning)
const DRUMMER_ALLY_PULL_RANGE := 42.0
const DRUMMER_BUFF_HOLD := 0.38
const DRUMMER_RALLY_ACCEL := 26.0
const MAX_DRUMMERS := 8

# Bike Carrier & Drop Pod (cooldown, ramp time, counts, range, orbit, hatch live in DevTuning)
const CARRIER_DEPLOY_MIN := 16.0
const CARRIER_FIRST_COOLDOWN := 3.5
const CARRIER_POD_GAP := 3.8
const MAX_CARRIERS := 6
const MAX_PODS_BUFFER := 24

# Ground ring visuals
const MAX_RINGS := 48
const MAX_BEACONS := 96
const MAX_RALLY_MARKS := 140
const RING_CLOSING_SCALE := 2.4

const BOMBER_ORANGE := Color("#ff5a14")
const BOMBER_STRIPE := Color("#ffd83b")
const BOMBER_RING := Color(1.0, 0.36, 0.08)
const HOARDER_GOLD := Color("#ffcf40")
const HOARDER_TRIM := Color("#d48a1e")
const HOARDER_RING := Color(1.0, 0.84, 0.25)
const DRUMMER_CRIMSON := Color("#e2362a")
const DRUMMER_AMP := Color("#ff8a24")
const DRUMMER_RING := Color(1.0, 0.22, 0.16)
const DRUMMER_JAM_RING := Color(0.58, 0.55, 0.52)
const CARRIER_TEAL := Color("#3d7d78")
const CARRIER_DARK := Color("#23494d")
const POD_RING := Color(1.0, 0.72, 0.14)

const HALF_PI := PI * 0.5
const WHEEL_AXIS := Vector3(0.0, 0.0, HALF_PI)

# Callbacks set by main.
var on_player_hit: Callable # (damage, kind: "bomber", x, z)
var on_blast: Callable # (x, z, radius, enemy_damage, burn_seconds, delayed)
var on_scrap_spill: Callable # (x, z, pieces, total_scrap)
var on_hoarder_jackpot: Callable # (x, z)
var on_fx: Callable: # (name, x, z, size)
	set(value):
		on_fx = value
		if _enemies != null:
			_enemies.configure_bombers()

var _enemies: EnemySystem
var _specialists: Array[EnemySystem.Enemy] = []
var _indices := PackedInt32Array()
var _aura_sources: Array[EnemySystem.Enemy] = []
var _rallied: Array[EnemySystem.Enemy] = []
var _near: Array[EnemySystem.Enemy] = []

var _bombers: SimMath.InstanceBatch
var _hoarders: SimMath.InstanceBatch
var _drummers: SimMath.InstanceBatch
var _carriers: SimMath.InstanceBatch
var _pods: SimMath.InstanceBatch
var _beacons: SimMath.InstanceBatch
var _rally_marks: SimMath.InstanceBatch

# What each look is drawn with. The stock five are made in setup(); a variant
# with a look of its own (EnemyVariants) gets a batch the first time it is drawn.
var _skins := {}
var _skin_batches: Array[SimMath.InstanceBatch] = []

var _ring_nodes: Array[MeshInstance3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _rings_used := 0


func setup(enemies: EnemySystem) -> void:
	_enemies = enemies
	enemies.specials = self
	enemies.configure_bombers()
	var mat := enemies.enemy_material

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.vertex_color_is_srgb = true
	glow_mat.disable_fog = true
	glow_mat.render_priority = 4

	var models := _build_models()
	_bombers = SimMath.InstanceBatch.new(self, models["bomber"], mat, MAX_BOMBERS, false, true, "SpecialBombers")
	_hoarders = SimMath.InstanceBatch.new(self, models["hoarder"], mat, MAX_HOARDERS, false, true, "SpecialHoarders")
	_drummers = SimMath.InstanceBatch.new(self, models["drummer"], mat, MAX_DRUMMERS, false, true, "SpecialDrummers")
	_carriers = SimMath.InstanceBatch.new(self, models["carrier"], mat, MAX_CARRIERS, false, true, "SpecialCarriers")
	_pods = SimMath.InstanceBatch.new(self, models["pod"], mat, MAX_PODS_BUFFER, false, true, "SpecialPods")
	_skins = {"bomber": _bombers, "hoarder": _hoarders, "drummer": _drummers, "carrier": _carriers, "pod": _pods}
	for look: String in _skins:
		_skin_batches.append(_skins[look])
		enemies.variants.add_model(look, "body", models[look])
	_beacons = SimMath.InstanceBatch.new(self, models["beacon"], glow_mat, MAX_BEACONS, true, false, "SpecialBeacons")
	_rally_marks = SimMath.InstanceBatch.new(self, models["rally"], glow_mat, MAX_RALLY_MARKS, true, false, "SpecialRallyMarks")

	var torus := TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.06
	torus.rings = 40
	torus.ring_segments = 6
	for i in MAX_RINGS:
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		rmat.no_depth_test = true
		rmat.render_priority = 21
		var ring := MeshInstance3D.new()
		ring.name = "SpecialRing_%d" % i
		ring.mesh = torus
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_ring_nodes.append(ring)
		_ring_mats.append(rmat)


# The batch a special is drawn with: its kind's, or its variant's own.
func _skin_of(e: EnemySystem.Enemy) -> SimMath.InstanceBatch:
	var spec := e.spec as EnemySystem.EnemySpec
	var batch: SimMath.InstanceBatch = _skins.get(spec.look)
	if batch == null:
		var like: SimMath.InstanceBatch = _skins[spec.look_root]
		batch = SimMath.InstanceBatch.new(self, _enemies.variants.look_mesh(spec, "body"), _enemies.enemy_material, like.capacity, false, true, "Special_" + spec.look)
		_skins[spec.look] = batch
		_skin_batches.append(batch)
	return batch


static func _trait(e: EnemySystem.Enemy, key: String, fallback: float) -> float:
	return (e.spec as EnemySystem.EnemySpec).trait_of(key, fallback)


func clear() -> void:
	_specialists.clear()
	_indices.clear()
	_aura_sources.clear()
	_rallied.clear()
	_near.clear()
	for ring in _ring_nodes:
		ring.visible = false
	_rings_used = 0


func on_spawn(e: EnemySystem.Enemy) -> void:
	_specialists.append(e)
	match e.spec.kind:
		"bomber":
			e.mon_state = BOMBER_CHASE
			e.mon_timer = _trait(e, "fuse_seconds", DevTuning.bomber_fuse_seconds)
			e.mon_phase = randf() * TAU
			e.mon_anim = 0.0
		"hoarder":
			e.mon_state = HOARDER_CRUISE
			e.mon_timer = DevTuning.hoarder_escape_seconds
			e.mon_cooldown = 1.0 - maxf(0.05, DevTuning.hoarder_spill_step)
			e.mon_phase = randf() * TAU
			e.mon_anim = 0.0
		"drummer":
			e.mon_state = DRUMMER_ACTIVE
			var beat_s := maxf(0.1, DevTuning.drummer_beat_seconds)
			e.mon_timer = randf_range(minf(0.3, beat_s), beat_s)
			e.mon_phase = 0.0
			e.mon_anim = 1.0
		"carrier":
			e.mon_state = CARRIER_PROWL
			e.mon_cooldown = CARRIER_FIRST_COOLDOWN * randf_range(0.8, 1.2)
			e.mon_timer = 0.0
			e.mon_anim = 0.0
		"pod":
			e.mon_state = POD_ARMED
			e.mon_timer = DevTuning.pod_hatch_seconds
			e.mon_phase = randf() * TAU
			e.mon_anim = 0.0
			e.vx = 0.0
			e.vz = 0.0


# --- simulation ------------------------------------------------------------

func steer(
	e: EnemySystem.Enemy,
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
	smoke: SmokeSystem,
	_damage_scale: float,
) -> void:
	match e.spec.kind:
		"bomber":
			_steer_bomber(e, dt, car, stats, world)
		"hoarder":
			_steer_hoarder(e, dt, car, stats, world)
		"drummer":
			_steer_drummer(e, dt, car, stats, world)
		"carrier":
			_steer_carrier(e, dt, car, stats, world)
		"pod":
			_steer_pod(e, dt)


func update(dt: float, time_s: float, car: CarBody, smoke: SmokeSystem, damage_scale: float) -> void:
	var active := _enemies.active
	if _specialists.is_empty() and _rallied.is_empty():
		return
	# Native sweeps swap-remove enemies. Recover the current indices with
	# Array.find so simultaneous actions still run in reverse active order.
	_indices.clear()
	_aura_sources.clear()
	for i in range(_specialists.size() - 1, -1, -1):
		var index := active.find(_specialists[i])
		if index < 0:
			_specialists.remove_at(i)
		else:
			_indices.append(index)
	_indices.sort()
	for j in range(_indices.size() - 1, -1, -1):
		var i := _indices[j]
		var e := active[i]
		var kind := e.spec.kind
		# Primed bombers still tick their fuse when netted (but frost freeze holds it).
		if kind == "bomber" and e.mon_state == BOMBER_PRIMED and e.net_timer > 0.0 and e.seize_timer <= 0.0:
			e.mon_timer -= dt
			e.mon_phase += dt * 18.0
			e.mon_anim = SimMath.saturate(1.0 - e.mon_timer / maxf(0.15, _trait(e, "fuse_seconds", DevTuning.bomber_fuse_seconds)))
			if e.mon_timer <= 0.0:
				e.mon_state = SPECIAL_DETONATE
		elif kind == "hoarder":
			_check_hoarder_spill(e, car, smoke)
		elif kind == "drummer":
			_aura_sources.append(e)
		elif kind == "carrier" and e.mon_phase > 0.5:
			e.mon_phase = 0.0
			_drop_pods(e, smoke)

		if e.mon_state == SPECIAL_DETONATE:
			active[i] = active[active.size() - 1]
			active.pop_back()
			_enemies._grid_valid = false
			e.life = EnemySystem.LIFE_GONE
			_detonate_bomber(e, car, damage_scale)
		elif e.mon_state == SPECIAL_HATCH:
			active[i] = active[active.size() - 1]
			active.pop_back()
			_enemies._grid_valid = false
			e.life = EnemySystem.LIFE_GONE
			_hatch_pod(e, time_s, EnemySystem.Spawner.hp_scale_at(time_s), car, smoke)
		elif e.mon_state == SPECIAL_LEAVING:
			active[i] = active[active.size() - 1]
			active.pop_back()
			_enemies._grid_valid = false
			e.life = EnemySystem.LIFE_GONE
			if SimMath.in_view(e.x, e.z, 8.0):
				_puff_dust(smoke, e.x, e.z, 1.5, 6, 3.0)
			if kind == "hoarder" and on_fx.is_valid():
				on_fx.call("hoarder_escape", e.x, e.z, 1.0)

	_update_drummer_auras(dt, _aura_sources)
	_apply_rally_buffs(dt)


func on_killed(enemy: EnemySystem.Enemy, _car: CarBody, smoke: SmokeSystem, _damage_scale: float) -> void:
	match enemy.spec.kind:
		"bomber":
			# Killed before its fuse expired: triggers an enemy-only volatile chain blast.
			var radius := _trait(enemy, "blast_radius", DevTuning.bomber_blast_radius)
			if on_blast.is_valid():
				on_blast.call(enemy.x, enemy.z, radius, DevTuning.bomber_enemy_damage, DevTuning.bomber_burn_seconds, true)
			chain_prime_near(enemy.x, enemy.z, radius + DevTuning.bomber_chain_pad)
		"hoarder":
			# Flush any remaining pinata chunks and drop the guaranteed repair jackpot.
			if on_hoarder_jackpot.is_valid():
				on_hoarder_jackpot.call(enemy.x, enemy.z)
		"pod":
			if SimMath.in_view(enemy.x, enemy.z, 6.0):
				_puff_dust(smoke, enemy.x, enemy.z, 1.2, 5, 2.8)


func chain_prime_near(x: float, z: float, radius: float) -> void:
	var chain_fuse := maxf(0.05, DevTuning.bomber_chain_fuse)
	_enemies.all_within(x, z, radius, _near)
	for other in _near:
		var ospec := other.spec as EnemySystem.EnemySpec
		if not ospec.custom_raider or ospec.kind != "bomber":
			continue
		if other.life != EnemySystem.LIFE_ACTIVE or other.seize_timer > 0.0:
			continue
		if other.mon_state == BOMBER_CHASE:
			other.mon_state = BOMBER_PRIMED
			other.mon_timer = chain_fuse
			if on_fx.is_valid():
				on_fx.call("prime", other.x, other.z, 1.0)
		elif other.mon_state == BOMBER_PRIMED:
			other.mon_timer = minf(other.mon_timer, chain_fuse)


func _steer_bomber(
	e: EnemySystem.Enemy,
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
) -> void:
	var dx := car.x - e.x
	var dz := car.z - e.z
	var dist := sqrt(dx * dx + dz * dz) + 0.001
	var frozen := e.seize_timer > 0.0

	if e.mon_state == BOMBER_CHASE:
		e.mon_phase += dt * 5.0
		var prime_range := DevTuning.bomber_prime_range
		var hurt_range := maxf(BOMBER_HURT_PRIME_RANGE, prime_range * 1.9)
		var hurt_frac := DevTuning.bomber_hurt_prime_frac
		var should_prime := (
			not frozen
			and (
				dist <= prime_range
				or e.burn_timer > 0.0
				or (hurt_frac > 0.0 and e.hp <= e.max_hp * hurt_frac and dist <= hurt_range)
			)
		)
		if should_prime:
			e.mon_state = BOMBER_PRIMED
			e.mon_timer = _trait(e, "fuse_seconds", DevTuning.bomber_fuse_seconds)
			if on_fx.is_valid():
				on_fx.call("prime", e.x, e.z, 1.0)
		var lead := clampf(dist / maxf(14.0, e.spec.speed), 0.05, 0.55)
		_enemies.drive_toward(e, dt, car.x + car.vx * lead, car.z + car.vz * lead, stats, world, 1.0)
		return

	# BOMBER_PRIMED: surges forward with flashing fuse; frost freezes the timer.
	var fuse_s := maxf(0.15, _trait(e, "fuse_seconds", DevTuning.bomber_fuse_seconds))
	e.mon_timer = minf(e.mon_timer, fuse_s)
	if not frozen:
		e.mon_timer -= dt
	e.mon_phase += dt * (10.0 + 18.0 * e.mon_anim)
	e.mon_anim = SimMath.saturate(1.0 - e.mon_timer / fuse_s)
	if e.mon_timer <= 0.0:
		e.mon_state = SPECIAL_DETONATE
		return
	var target_x := car.x + car.vx * 0.2
	var target_z := car.z + car.vz * 0.2
	if e.blind >= EnemySystem.BLIND_WILD_THROW:
		# Blinded in tyre smoke: barrels wildly off-angle (often straight into allies!).
		var wild := e.heading + sin(e.sway_phase * 1.4) * 1.15
		target_x = e.x + sin(wild) * 20.0
		target_z = e.z + cos(wild) * 20.0
	_enemies.drive_toward(e, dt, target_x, target_z, stats, world, DevTuning.bomber_prime_speed_mult)


func _detonate_bomber(e: EnemySystem.Enemy, car: CarBody, damage_scale: float) -> void:
	var radius := _trait(e, "blast_radius", DevTuning.bomber_blast_radius)
	if on_blast.is_valid():
		on_blast.call(e.x, e.z, radius, DevTuning.bomber_enemy_damage, DevTuning.bomber_burn_seconds, false)
	chain_prime_near(e.x, e.z, radius + DevTuning.bomber_chain_pad)

	var dx := car.x - e.x
	var dz := car.z - e.z
	var dist := sqrt(dx * dx + dz * dz)
	var car_reach := radius + 0.9
	if dist < car_reach:
		var nx := dx / dist if dist > 0.2 else sin(car.heading)
		var nz := dz / dist if dist > 0.2 else cos(car.heading)
		var falloff := lerpf(1.0, 0.55, SimMath.saturate(dist / maxf(1.0, car_reach)))
		var kick := DevTuning.bomber_player_kick
		car.vx += nx * kick * falloff
		car.vz += nz * kick * falloff
		if kick > 0.0:
			var spin_scale := kick / maxf(1.0, BOMBER_PLAYER_KICK)
			car.yaw_rate += BOMBER_PLAYER_SPIN * spin_scale * (1.0 if nx * cos(car.heading) - nz * sin(car.heading) >= 0.0 else -1.0)
		if on_player_hit.is_valid():
			on_player_hit.call(e.spec.damage * damage_scale, "bomber", e.x, e.z)


func _steer_hoarder(
	e: EnemySystem.Enemy,
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
) -> void:
	var rel_x := e.x - car.x
	var rel_z := e.z - car.z
	var dist := sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001
	e.mon_phase += dt * 7.5
	var spot_range := DevTuning.hoarder_spot_range
	var despawn_range := maxf(DevTuning.hoarder_despawn_range, spot_range + 15.0)
	var abandon_range := maxf(HOARDER_ABANDON_RANGE, despawn_range + 35.0)

	if e.mon_state == HOARDER_CRUISE:
		# Cruises across the car's path to enter view; leaves if ignored and left far behind.
		if dist < spot_range or e.hp < e.max_hp:
			e.mon_state = HOARDER_FLEE
			e.mon_timer = minf(e.mon_timer, DevTuning.hoarder_escape_seconds)
			e.mon_anim = 1.0
			if on_fx.is_valid():
				on_fx.call("hoarder_spook", e.x, e.z, 1.0)
		elif dist > abandon_range:
			e.mon_state = SPECIAL_LEAVING
			return
		else:
			var lead := clampf(dist / maxf(18.0, e.spec.speed), 0.3, 1.6)
			var tx := car.x + car.vx * lead + (rel_z / dist) * e.ai_side * 18.0
			var tz := car.z + car.vz * lead - (rel_x / dist) * e.ai_side * 18.0
			_enemies.drive_toward(e, dt, tx, tz, stats, world, 1.12)
			return

	var out_x := rel_x / dist
	var out_z := rel_z / dist
	# Where the biome asks (Biome.hauler_flee_cone), it runs the way the path
	# goes and not merely away from the car, so the chase is never a detour.
	var cone := EnemySystem.Spawner.sheet().hauler_flee_cone
	if cone < PI:
		var along := Route.travel_heading_at(e.x, e.z)
		var run := along + clampf(SimMath.wrap_angle(atan2(out_x, out_z) - along), -cone, cone)
		out_x = sin(run)
		out_z = cos(run)
	# A variant's own idea of where to run: its "think" keeps a point in `data`.
	if e.data is Vector2:
		var goal: Vector2 = e.data
		var away := sqrt((goal.x - e.x) * (goal.x - e.x) + (goal.y - e.z) * (goal.y - e.z))
		if away > 1.0:
			out_x = (goal.x - e.x) / away
			out_z = (goal.y - e.z) / away
	var side_x := out_z * e.ai_side
	var side_z := -out_x * e.ai_side

	if e.mon_state == HOARDER_FLEE:
		e.mon_timer = minf(e.mon_timer, DevTuning.hoarder_escape_seconds)
		e.mon_timer -= dt
		if dist > despawn_range:
			e.mon_state = SPECIAL_LEAVING
			return
		if e.mon_timer <= 0.0:
			e.mon_state = HOARDER_ESCAPE
			e.mon_timer = HOARDER_ESCAPE_MAX
			return
		# Evasive weave: runs away while curving slightly so a drifting car can cut corners.
		var weave := 0.38 * sin(e.mon_phase * 0.28 + e.flank * 4.0) + 0.22
		var dir_x := out_x + side_x * weave
		var dir_z := out_z + side_z * weave
		var speed_mult := 1.04 if dist < 24.0 else (0.90 if dist > 62.0 else 0.98)
		_enemies.drive_toward(e, dt, e.x + dir_x * 28.0, e.z + dir_z * 28.0, stats, world, speed_mult)
		return

	# HOARDER_ESCAPE: bolts into the desert haze.
	e.mon_timer -= dt
	if dist > despawn_range or e.mon_timer <= 0.0:
		e.mon_state = SPECIAL_LEAVING
		return
	_enemies.drive_toward(e, dt, e.x + out_x * 32.0, e.z + out_z * 32.0, stats, world, DevTuning.hoarder_escape_speed_mult)


func _check_hoarder_spill(e: EnemySystem.Enemy, _car: CarBody, smoke: SmokeSystem) -> void:
	if e.max_hp <= 0.0 or e.hp <= 0.0:
		return
	var step := maxf(0.05, DevTuning.hoarder_spill_step)
	var frac := e.hp / e.max_hp
	var spills := 0
	while e.mon_cooldown > 0.02 and frac <= e.mon_cooldown and spills < 20:
		e.mon_cooldown -= step
		spills += 1
		if DevTuning.hoarder_spill_scrap > 0.0 and on_scrap_spill.is_valid():
			on_scrap_spill.call(e.x, e.z, HOARDER_SPILL_PIECES, DevTuning.hoarder_spill_scrap)
		if SimMath.in_view(e.x, e.z, 6.0):
			_puff_dust(smoke, e.x, e.z, 0.9, 3, 2.2)


func _steer_drummer(
	e: EnemySystem.Enemy,
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
) -> void:
	var rel_x := e.x - car.x
	var rel_z := e.z - car.z
	var dist := sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001
	var out_x := rel_x / dist
	var out_z := rel_z / dist
	var round_x := out_z * e.ai_side
	var round_z := -out_x * e.ai_side

	var near_r := DevTuning.drummer_orbit_near
	var far_r := maxf(near_r + 4.0, DevTuning.drummer_orbit_far)
	var target_x := car.x
	var target_z := car.z
	var speed_mult := 1.0
	if dist > far_r:
		target_x = car.x + car.vx * 0.6
		target_z = car.z + car.vz * 0.6
	elif dist < near_r:
		target_x = e.x + (out_x * 0.75 + round_x * 0.65) * 16.0
		target_z = e.z + (out_z * 0.75 + round_z * 0.65) * 16.0
	else:
		target_x = e.x + (round_x - out_x * 0.08) * 16.0
		target_z = e.z + (round_z - out_z * 0.08) * 16.0
		speed_mult = 0.82

	# Gently gravitate toward the ally cluster cached on the previous frame.
	if e.mon_cooldown > 0.5:
		target_x = lerpf(target_x, e.mon_x, 0.35)
		target_z = lerpf(target_z, e.mon_z, 0.35)

	_enemies.drive_toward(e, dt, target_x, target_z, stats, world, speed_mult)


func _update_drummer_auras(dt: float, drummers: Array[EnemySystem.Enemy]) -> void:
	if drummers.is_empty():
		return
	var radius := DevTuning.drummer_aura_radius
	var radius_sq := radius * radius
	var beat_s := maxf(0.1, DevTuning.drummer_beat_seconds)
	var stagger_keep := 1.0 - clampf(DevTuning.drummer_stagger_clear, 0.0, 1.0)
	var jam_blind := DevTuning.drummer_jam_blind
	var query_r := maxf(DRUMMER_ALLY_PULL_RANGE, radius + 4.0)
	for d in drummers:
		var heal_frac := _trait(d, "heal_share", DevTuning.drummer_heal_frac)
		# Cache nearby ally centroid for next frame's steering without querying during steer().
		_enemies.all_within(d.x, d.z, query_r, _near)
		var ax := 0.0
		var az := 0.0
		var ally_count := 0
		for other in _near:
			if other == d or not _is_rally_eligible(other):
				continue
			ax += other.x
			az += other.z
			ally_count += 1
		if ally_count >= 2:
			d.mon_x = ax / float(ally_count)
			d.mon_z = az / float(ally_count)
			d.mon_cooldown = 1.0
		else:
			d.mon_cooldown = 0.0

		var jammed := d.blind >= jam_blind or d.net_timer > 0.0 or d.seize_timer > 0.0
		var was_jammed := d.mon_state == DRUMMER_JAMMED
		d.mon_state = DRUMMER_JAMMED if jammed else DRUMMER_ACTIVE
		d.mon_anim = SimMath.damp(d.mon_anim, 0.0 if jammed else 1.0, 9.0, dt)
		if jammed:
			if not was_jammed and on_fx.is_valid():
				on_fx.call("drum_jam", d.x, d.z, 1.0)
			continue
		d.mon_timer = minf(d.mon_timer, beat_s)
		d.mon_timer -= dt
		var beat := false
		if d.mon_timer <= 0.0:
			d.mon_timer += beat_s
			beat = true
			d.mon_phase = 1.0
			if on_fx.is_valid():
				on_fx.call("drum_beat", d.x, d.z, radius)
		else:
			d.mon_phase = maxf(0.0, d.mon_phase - dt * 2.4)

		for ally in _near:
			if ally == d or not _is_rally_eligible(ally):
				continue
			var adx := ally.x - d.x
			var adz := ally.z - d.z
			var reach := radius + ally.spec.radius
			if adx * adx + adz * adz > reach * reach and adx * adx + adz * adz > radius_sq:
				continue
			ally.rally_timer = maxf(ally.rally_timer, DRUMMER_BUFF_HOLD)
			if beat:
				ally.reel *= stagger_keep
				if heal_frac > 0.0 and ally.hp > 0.0 and ally.hp < ally.max_hp:
					ally.hp = minf(ally.max_hp, ally.hp + ally.max_hp * heal_frac)


func note_rally(e: EnemySystem.Enemy) -> void:
	if not _rallied.has(e):
		_rallied.append(e)


func _apply_rally_buffs(dt: float) -> void:
	var bonus := DevTuning.drummer_speed_bonus
	for i in range(_rallied.size() - 1, -1, -1):
		var e := _rallied[i]
		if e.rally_timer <= 0.0 or e.life == EnemySystem.LIFE_GONE or e.life == EnemySystem.LIFE_WRECK:
			_rallied.remove_at(i)
			continue
		if e.life != EnemySystem.LIFE_ACTIVE:
			continue
		e.rally_timer = maxf(0.0, e.rally_timer - dt)
		if e.rally_timer <= 0.0:
			_rallied.remove_at(i)
		if bonus <= 0.0 or e.net_timer > 0.0 or e.seize_timer > 0.0 or e.spec.anchored or e.spec.speed <= 0.0:
			continue
		var fx := sin(e.heading)
		var fz := cos(e.heading)
		var fwd := e.vx * fx + e.vz * fz
		var boosted_cap := e.spec.speed * (1.0 + bonus)
		if fwd < boosted_cap:
			var step := minf(boosted_cap - fwd, DRUMMER_RALLY_ACCEL * bonus * dt)
			e.vx += fx * step
			e.vz += fz * step


static func _is_rally_eligible(e: EnemySystem.Enemy) -> bool:
	if e.life != EnemySystem.LIFE_ACTIVE or e.spec.anchored:
		return false
	var kind := e.spec.kind
	return kind != "drummer" and kind != "rig" and kind != "hoarder" and kind != "pod"


func _steer_carrier(
	e: EnemySystem.Enemy,
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
) -> void:
	var rel_x := e.x - car.x
	var rel_z := e.z - car.z
	var dist := sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001
	e.mon_cooldown -= dt

	var out_x := rel_x / dist
	var out_z := rel_z / dist
	var round_x := out_z * e.ai_side
	var round_z := -out_x * e.ai_side

	var target_x := car.x
	var target_z := car.z
	var speed_mult := 1.0

	var near_r := DevTuning.carrier_orbit_near
	var far_r := maxf(near_r + 4.0, DevTuning.carrier_orbit_far)
	var deploy_max := maxf(CARRIER_DEPLOY_MIN + 4.0, DevTuning.carrier_deploy_range)
	var deploy_s := maxf(0.2, DevTuning.carrier_deploy_seconds)
	var max_pods := clampi(mini(int(round(DevTuning.carrier_max_pods)), EnemySystem.Spawner.sheet().pod_cap), 1, MAX_PODS_BUFFER)

	if e.mon_state == CARRIER_PROWL:
		e.mon_cooldown = minf(e.mon_cooldown, DevTuning.carrier_deploy_cooldown * 1.15)
		e.mon_anim = SimMath.damp(e.mon_anim, 0.0, 6.0, dt)
		if dist > far_r:
			target_x = car.x + car.vx * 0.7
			target_z = car.z + car.vz * 0.7
		elif dist < near_r:
			target_x = e.x + (out_x * 0.8 + round_x * 0.6) * 18.0
			target_z = e.z + (out_z * 0.8 + round_z * 0.6) * 18.0
		else:
			target_x = e.x + (round_x - out_x * 0.1) * 18.0
			target_z = e.z + (round_z - out_z * 0.1) * 18.0
			speed_mult = 0.8

		if (
			e.mon_cooldown <= 0.0
			and dist >= CARRIER_DEPLOY_MIN
			and dist <= deploy_max
			and e.blind < DevTuning.carrier_jam_blind
			and e.seize_timer <= 0.0
			and EnemySystem.Spawner.alive(_enemies) < EnemySystem.Spawner.sheet().alive_cap - 4
			and _enemies.count_kind("pod") < max_pods
		):
			e.mon_state = CARRIER_DEPLOY
			e.mon_timer = deploy_s
			e.mon_phase = 0.0
	else:
		# CARRIER_DEPLOY: brakes, drops rear ramp, and flags update() to release pods halfway through.
		speed_mult = 0.22
		e.mon_anim = SimMath.damp(e.mon_anim, 1.0, 9.0, dt)
		e.mon_timer = minf(e.mon_timer, deploy_s)
		var prev := e.mon_timer
		e.mon_timer -= dt
		if prev > deploy_s * 0.45 and e.mon_timer <= deploy_s * 0.45:
			e.mon_phase = 1.0
		if e.mon_timer <= 0.0:
			e.mon_state = CARRIER_PROWL
			e.mon_cooldown = DevTuning.carrier_deploy_cooldown * randf_range(0.88, 1.15)
			if randf() < 0.35:
				e.ai_side = -e.ai_side
		target_x = e.x + sin(e.heading) * 12.0
		target_z = e.z + cos(e.heading) * 12.0

	_enemies.drive_toward(e, dt, target_x, target_z, stats, world, speed_mult)


func _drop_pods(carrier: EnemySystem.Enemy, smoke: SmokeSystem) -> void:
	var max_pods := clampi(mini(int(round(DevTuning.carrier_max_pods)), EnemySystem.Spawner.sheet().pod_cap), 1, MAX_PODS_BUFFER)
	var room := max_pods - _enemies.count_kind(String((carrier.spec as EnemySystem.EnemySpec).traits.get("pod", "pod")))
	if room <= 0:
		return
	var want := mini(room, clampi(int(round(DevTuning.carrier_pod_count)), 1, 4))
	var fx := sin(carrier.heading)
	var fz := cos(carrier.heading)
	var rx := fz
	var rz := -fx
	var hp_scale := carrier.max_hp / maxf(1.0, carrier.spec.hp)
	var kind := String((carrier.spec as EnemySystem.EnemySpec).traits.get("pod", "pod"))
	var dropped := 0
	var span := CARRIER_POD_GAP * maxf(1.0, float(want - 1) * 0.65)
	for k in want:
		var side := 0.0 if want == 1 else lerpf(-1.0, 1.0, float(k) / float(want - 1))
		var px := carrier.x - fx * 3.6 + rx * side * (span * 0.5)
		var pz := carrier.z - fz * 3.6 + rz * side * (span * 0.5)
		var pod := _enemies.spawn(kind, px, pz, hp_scale, carrier.heading + PI)
		if pod != null:
			pod.vx = -fx * 4.5 + rx * side * 3.0
			pod.vz = -fz * 4.5 + rz * side * 3.0
			dropped += 1
	if dropped > 0:
		if SimMath.in_view(carrier.x, carrier.z, 10.0):
			_puff_dust(smoke, carrier.x - fx * 3.2, carrier.z - fz * 3.2, 1.6, 5, 2.5)
		if on_fx.is_valid():
			on_fx.call("carrier_drop", carrier.x, carrier.z, 1.0)


func _steer_pod(e: EnemySystem.Enemy, dt: float) -> void:
	# Ground friction brings a dropped pod quickly to rest where it landed.
	var drag := exp(-7.5 * dt)
	e.vx *= drag
	e.vz *= drag
	e.spin *= drag
	if e.seize_timer > 0.0:
		return
	var hatch_s := maxf(0.2, DevTuning.pod_hatch_seconds)
	e.mon_timer = minf(e.mon_timer, hatch_s)
	e.mon_timer -= dt
	e.mon_anim = SimMath.saturate(1.0 - e.mon_timer / hatch_s)
	e.mon_phase += dt * (8.0 + 24.0 * e.mon_anim)
	if e.mon_timer <= 0.0:
		e.mon_state = SPECIAL_HATCH


func _hatch_pod(pod: EnemySystem.Enemy, time_s: float, hp_scale: float, car: CarBody, smoke: SmokeSystem) -> void:
	if SimMath.in_view(pod.x, pod.z, 8.0):
		_puff_dust(smoke, pod.x, pod.z, 1.5, 7, 3.6)
	if on_fx.is_valid():
		on_fx.call("pod_hatch", pod.x, pod.z, 1.0)
	if EnemySystem.Spawner.alive(_enemies) >= EnemySystem.Spawner.sheet().alive_cap:
		return
	var toward := atan2(car.x - pod.x, car.z - pod.z)
	# A variant may hatch a kind of its own (the traits "hatches" and
	# "hatch_count"), and then never a buggy.
	var hatches := String((pod.spec as EnemySystem.EnemySpec).traits.get("hatches", ""))
	if hatches.is_empty() or not _enemies.specs.has(hatches):
		hatches = "bike"
	if hatches == "bike" and time_s >= DevTuning.pod_buggy_time and randf() < DevTuning.pod_buggy_chance:
		_enemies.spawn("buggy", pod.x, pod.z, hp_scale, toward)
	else:
		var count := clampi(int(round(_trait(pod, "hatch_count", DevTuning.pod_hatch_bikes))), 1, 5)
		var spread := 1.1 if count <= 2 else 1.6
		for k in count:
			if EnemySystem.Spawner.alive(_enemies) >= EnemySystem.Spawner.sheet().alive_cap:
				break
			var s := 0.0 if count == 1 else lerpf(-1.0, 1.0, float(k) / float(count - 1))
			var angle := toward + s * 0.4
			var px := pod.x + cos(toward) * s * spread
			var pz := pod.z - sin(toward) * s * spread
			_enemies.spawn(hatches, px, pz, hp_scale, angle)


func _puff_dust(smoke: SmokeSystem, x: float, z: float, spread: float, count: int, lift: float) -> void:
	for _i in count:
		var px := x + SimMath.rand_signed(spread)
		var pz := z + SimMath.rand_signed(spread)
		smoke.emit(
			SmokeSystem.PUFF_DUST,
			px, DesertTerrain.ground_height(px, pz) + 0.3, pz,
			SimMath.rand_signed(1.4), randf_range(lift * 0.6, lift * 1.4), SimMath.rand_signed(1.4),
			randf_range(0.6, 1.0), 1.3, randf_range(0.6, 1.1), 0.6, 0.2,
		)


# --- drawing ---------------------------------------------------------------

func begin_render() -> void:
	for batch in _skin_batches:
		batch.begin()
	_beacons.begin()
	_rally_marks.begin()
	_rings_used = 0


func draw(e: EnemySystem.Enemy, time_s: float) -> void:
	match e.spec.kind:
		"bomber":
			_draw_bomber(e, time_s)
		"hoarder":
			_draw_hoarder(e, time_s)
		"drummer":
			_draw_drummer(e, time_s)
		"carrier":
			_draw_carrier(e, time_s)
		"pod":
			_draw_pod(e, time_s)


func finish_render(time_s: float) -> void:
	# Draw unmistakable pulsing crimson-gold rally markers over every buffed ally.
	for e in _rallied:
		if e.life != EnemySystem.LIFE_ACTIVE or e.rally_timer <= 0.0:
			continue
		if not SimMath.in_view(e.x, e.z, 6.0):
			continue
		var gy := DesertTerrain.ground_height(e.x, e.z) + e.spec.height + 0.72 + 0.14 * sin(time_s * 14.0 + e.flank * 7.0)
		var pop := 0.85 + 0.2 * sin(time_s * 18.0 + e.flank * 5.0)
		_rally_marks.push(e.x, gy, e.z, time_s * 3.5 + e.flank, 0.0, 0.0, pop, pop, pop)
		_rally_marks.tint(DRUMMER_CRIMSON.lerp(BOMBER_STRIPE, 0.35 + 0.35 * sin(time_s * 16.0)))

	for batch in _skin_batches:
		batch.commit()
	_beacons.commit()
	_rally_marks.commit()
	for i in range(_rings_used, MAX_RINGS):
		_ring_nodes[i].visible = false


func _draw_bomber(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec
	var slope := DesertTerrain.sample_slope(e.x, e.z, e.heading, spec.half_length, spec.half_width)
	var primed := e.mon_state == BOMBER_PRIMED
	var pulse := 0.0
	if primed:
		pulse = 0.06 + 0.10 * e.mon_anim * (0.5 + 0.5 * sin(e.mon_phase * 2.2))
	var shake := e.flinch * 0.07 * sin(time_s * 55.0 + e.flank * 9.0) + (0.04 * e.mon_anim * sin(time_s * 48.0) if primed else 0.0)
	var lean := clampf((e.vx * cos(e.heading) - e.vz * sin(e.heading)) * 0.02, -0.3, 0.3)
	_skin_of(e).push(
		e.x, slope.x, e.z,
		e.heading, slope.y, slope.z + lean + shake,
		1.0 + shake + pulse, 1.0 - shake + pulse * 0.8, 1.0 + shake + pulse,
	)
	var flash := 0.5 + 0.5 * sin(e.mon_phase * (3.2 if primed else 1.4))
	var orb_sc := (0.48 + 0.42 * e.mon_anim + 0.16 * flash) if primed else (0.28 + 0.08 * flash)
	_beacons.push(e.x, slope.x + 2.05 + pulse * 0.6, e.z, 0.0, 0.0, 0.0, orb_sc, orb_sc, orb_sc)
	_beacons.tint(BOMBER_ORANGE.lerp(Color(1.0, 0.96, 0.65), flash if primed else flash * 0.4))
	if primed:
		var left := SimMath.saturate(e.mon_timer / maxf(0.15, _trait(e, "fuse_seconds", DevTuning.bomber_fuse_seconds)))
		_push_dual_ring(e.x, e.z, _trait(e, "blast_radius", DevTuning.bomber_blast_radius), left, BOMBER_RING, time_s)


func _draw_hoarder(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec
	var slope := DesertTerrain.sample_slope(e.x, e.z, e.heading, spec.half_length, spec.half_width)
	var shake := e.flinch * 0.09 * sin(time_s * 60.0 + e.flank * 9.0)
	var lean := clampf((e.vx * cos(e.heading) - e.vz * sin(e.heading)) * 0.025, -0.34, 0.34)
	var bounce := absf(sin(e.mon_phase)) * 0.08
	_skin_of(e).push(
		e.x, slope.x + bounce, e.z,
		e.heading, slope.y, slope.z + lean + shake,
		1.0 + shake, 1.0 - shake, 1.0 + shake,
	)
	var glint := 0.5 + 0.5 * sin(time_s * 12.0 + e.flank * 4.0)
	var sc := 0.34 + 0.12 * glint
	_beacons.push(e.x, slope.x + 3.0 + bounce, e.z, time_s * 4.0, 0.0, 0.0, sc, sc * 1.25, sc)
	_beacons.tint(HOARDER_GOLD.lerp(Color.WHITE, glint * 0.65))
	_push_ring(e.x, e.z, 2.7 + 0.25 * glint, Color(HOARDER_RING.r, HOARDER_RING.g, HOARDER_RING.b, 0.68))


func _draw_drummer(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec
	var slope := DesertTerrain.sample_slope(e.x, e.z, e.heading, spec.half_length, spec.half_width)
	var shake := e.flinch * 0.06 * sin(time_s * 55.0 + e.flank * 9.0)
	var thump := e.mon_phase * e.mon_anim * 0.09
	var lean := clampf((e.vx * cos(e.heading) - e.vz * sin(e.heading)) * 0.016, -0.25, 0.25)
	_skin_of(e).push(
		e.x, slope.x + thump * 0.6, e.z,
		e.heading, slope.y, slope.z + lean + shake,
		1.0 + shake + thump * 0.7, 1.0 - shake + thump, 1.0 + shake + thump * 0.7,
	)
	var active_amp := e.mon_anim
	var glow_sc := lerpf(0.22, 0.52 + 0.26 * e.mon_phase, active_amp)
	_beacons.push(e.x, slope.x + 3.45 + thump * 0.8, e.z, 0.0, 0.0, 0.0, glow_sc, glow_sc, glow_sc)
	_beacons.tint(DRUMMER_JAM_RING.lerp(DRUMMER_CRIMSON.lerp(BOMBER_STRIPE, e.mon_phase), active_amp))

	var aura_r := DevTuning.drummer_aura_radius
	if active_amp > 0.15:
		var pulse_alpha := (0.48 + 0.28 * e.mon_phase) * active_amp
		_push_ring(e.x, e.z, aura_r * lerpf(0.4, 1.0, active_amp), Color(DRUMMER_RING.r, DRUMMER_RING.g + 0.18 * e.mon_phase, DRUMMER_RING.b, pulse_alpha))
		if e.mon_phase > 0.05:
			var wave_r := aura_r * (1.0 - e.mon_phase)
			_push_ring(e.x, e.z, maxf(2.0, wave_r), Color(1.0, 0.72, 0.28, 0.65 * e.mon_phase * active_amp))
	else:
		# Smoke-jammed indicator: small flickering grey ring.
		var flicker := 0.35 + 0.25 * sin(time_s * 24.0)
		_push_ring(e.x, e.z, 3.6, Color(DRUMMER_JAM_RING.r, DRUMMER_JAM_RING.g, DRUMMER_JAM_RING.b, flicker))


func _draw_carrier(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec
	var slope := DesertTerrain.sample_slope(e.x, e.z, e.heading, spec.half_length, spec.half_width)
	var shake := e.flinch * 0.06 * sin(time_s * 55.0 + e.flank * 9.0)
	var lean := clampf((e.vx * cos(e.heading) - e.vz * sin(e.heading)) * 0.015, -0.22, 0.22)
	var pitch_dip := e.mon_anim * 0.07
	_skin_of(e).push(
		e.x, slope.x, e.z,
		e.heading, slope.y + pitch_dip, slope.z + lean + shake,
		1.0 + shake, 1.0 - shake, 1.0 + shake,
	)
	var deploying := e.mon_state == CARRIER_DEPLOY
	var flash := 0.5 + 0.5 * sin(time_s * (18.0 if deploying else 5.0))
	var sc := (0.40 + 0.16 * flash) if deploying else (0.24 + 0.06 * flash)
	_beacons.push(e.x, slope.x + 2.95, e.z, 0.0, 0.0, 0.0, sc, sc, sc)
	_beacons.tint(POD_RING.lerp(Color.WHITE, flash * 0.5) if deploying else Color(0.35, 0.92, 0.85))


func _draw_pod(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec
	var slope := DesertTerrain.sample_slope(e.x, e.z, e.heading, spec.half_length, spec.half_width)
	var tremble := (0.04 + 0.14 * e.mon_anim) * sin(e.mon_phase)
	var shake := e.flinch * 0.09 * sin(time_s * 55.0)
	_skin_of(e).push(
		e.x, slope.x + absf(tremble) * 0.25, e.z,
		e.heading + tremble * 0.4, slope.y, slope.z + tremble + shake,
		1.0 + shake + 0.08 * e.mon_anim, 1.0 - shake + 0.06 * e.mon_anim, 1.0 + shake + 0.08 * e.mon_anim,
	)
	var flash := 0.5 + 0.5 * sin(e.mon_phase * 1.8)
	var sc := 0.26 + 0.22 * e.mon_anim + 0.08 * flash
	_beacons.push(e.x, slope.x + 1.55, e.z, 0.0, 0.0, 0.0, sc, sc, sc)
	_beacons.tint(POD_RING.lerp(Color(1.0, 0.96, 0.7), flash))
	var left := SimMath.saturate(e.mon_timer / maxf(0.2, DevTuning.pod_hatch_seconds))
	_push_dual_ring(e.x, e.z, 2.5, left, POD_RING, time_s)


func _push_ring(x: float, z: float, radius: float, color: Color) -> void:
	if _rings_used >= MAX_RINGS:
		return
	var ring := _ring_nodes[_rings_used]
	ring.visible = true
	ring.position = Vector3(x, DesertTerrain.ground_height(x, z) + 0.42, -z)
	ring.scale = Vector3(radius, 0.55, radius)
	_ring_mats[_rings_used].albedo_color = color
	_rings_used += 1


func _push_dual_ring(x: float, z: float, radius: float, left: float, color: Color, time_s: float) -> void:
	var u := SimMath.saturate(left)
	var flash := 0.5 + 0.5 * sin(time_s * lerpf(32.0, 10.0, u))
	_push_ring(x, z, radius, Color(color.r, minf(1.0, color.g + 0.22 * flash), color.b, 0.88))
	_push_ring(x, z, radius * lerpf(1.0, RING_CLOSING_SCALE, u), Color(1.0, 0.95, 0.62, lerpf(0.92, 0.32, u)))


# --- procedural models -----------------------------------------------------

static func _wheel_pair(kit: ModelKit, x: float, z: float, diameter: float, width: float) -> void:
	kit.cylinder(diameter, diameter, width, 8, Vector3(x, diameter * 0.5, z), Palette.RUBBER, WHEEL_AXIS)
	kit.cylinder(diameter, diameter, width, 8, Vector3(-x, diameter * 0.5, z), Palette.RUBBER, WHEEL_AXIS)


static func _build_models() -> Dictionary:
	var kit := ModelKit.new()

	# Nitro Bomber: squat dune-buggy hauling twin bright-orange volatile tanks
	# with hazard stripes and a spiked front ram bar.
	_wheel_pair(kit, 0.92, 0.95, 0.88, 0.38)
	_wheel_pair(kit, 0.98, -0.95, 1.0, 0.46)
	kit \
		.box(Vector3(1.55, 0.30, 2.85), Vector3(0.0, 0.56, 0.0), Palette.RAIDER_BLACK) \
		.box(Vector3(1.25, 0.34, 0.95), Vector3(0.0, 0.84, 0.92), Palette.RUST_DARK, Vector3(0.14, 0.0, 0.0)) \
		.box(Vector3(1.75, 0.22, 0.24), Vector3(0.0, 0.58, 1.52), Palette.METAL_DARK) \
		.cylinder(0.0, 0.16, 0.62, 5, Vector3(0.55, 0.60, 1.82), Palette.RAIDER_BONE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.0, 0.16, 0.62, 5, Vector3(-0.55, 0.60, 1.82), Palette.RAIDER_BONE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.84, 0.84, 1.65, 8, Vector3(0.46, 1.24, -0.45), BOMBER_ORANGE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.84, 0.84, 1.65, 8, Vector3(-0.46, 1.24, -0.45), BOMBER_ORANGE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.88, 0.88, 0.24, 8, Vector3(0.46, 1.24, -0.45), BOMBER_STRIPE, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.88, 0.88, 0.24, 8, Vector3(-0.46, 1.24, -0.45), BOMBER_STRIPE, Vector3(HALF_PI, 0.0, 0.0)) \
		.box(Vector3(0.14, 0.62, 0.14), Vector3(0.0, 1.68, -0.15), Palette.METAL_DARK)
	var bomber := kit.build()

	# Scrap Hauler: gleaming gold-plated desert runner overflowing with hex scrap,
	# a green repair canister on the tail, and a tall golden pennant flag.
	_wheel_pair(kit, 1.02, 1.15, 0.92, 0.42)
	_wheel_pair(kit, 1.08, -1.15, 1.02, 0.48)
	kit \
		.box(Vector3(1.82, 0.34, 3.45), Vector3(0.0, 0.62, 0.0), Palette.METAL_DARK) \
		.box(Vector3(1.66, 0.42, 1.25), Vector3(0.0, 0.96, 1.05), HOARDER_GOLD, Vector3(0.08, 0.0, 0.0)) \
		.box(Vector3(1.48, 0.56, 1.10), Vector3(0.0, 1.38, 0.20), HOARDER_TRIM) \
		.box(Vector3(1.24, 0.32, 0.10), Vector3(0.0, 1.44, 0.76), Palette.GLASS) \
		.box(Vector3(1.88, 0.22, 0.22), Vector3(0.0, 0.64, 1.78), HOARDER_GOLD) \
		.box(Vector3(1.72, 0.46, 1.55), Vector3(0.0, 1.02, -0.95), HOARDER_TRIM) \
		.cylinder(0.68, 0.68, 0.38, 6, Vector3(0.36, 1.44, -0.78), Palette.SCRAP, Vector3(0.2, 0.4, 0.3)) \
		.cylinder(0.66, 0.66, 0.36, 6, Vector3(-0.34, 1.48, -0.92), Palette.SCRAP_CORE, Vector3(-0.2, 0.1, -0.25)) \
		.cylinder(0.62, 0.62, 0.36, 6, Vector3(0.04, 1.66, -1.02), Palette.SCRAP, Vector3(0.35, 0.2, 0.15)) \
		.box(Vector3(0.95, 0.36, 0.44), Vector3(0.0, 1.42, -1.52), Palette.REPAIR) \
		.box(Vector3(0.08, 1.95, 0.08), Vector3(0.75, 2.05, -1.45), Palette.METAL) \
		.box(Vector3(0.06, 0.52, 0.92), Vector3(0.75, 2.75, -1.92), HOARDER_GOLD)
	var hoarder := kit.build()

	# War Drummer: Mad-Max Doof-Wagon sound rig with massive stacked horn speakers,
	# crimson trim, and twin vertical flame-stacks.
	_wheel_pair(kit, 1.18, 1.55, 1.15, 0.50)
	_wheel_pair(kit, 1.22, -1.25, 1.25, 0.54)
	kit \
		.box(Vector3(2.15, 0.46, 4.75), Vector3(0.0, 0.88, 0.0), Palette.RAIDER_BLACK) \
		.box(Vector3(2.05, 1.05, 1.65), Vector3(0.0, 1.58, 1.35), DRUMMER_CRIMSON) \
		.box(Vector3(1.75, 0.42, 0.10), Vector3(0.0, 1.72, 2.18), Palette.GLASS) \
		.box(Vector3(2.30, 0.52, 0.26), Vector3(0.0, 0.78, 2.46), Palette.METAL) \
		.box(Vector3(2.22, 1.55, 1.75), Vector3(0.0, 1.92, -0.95), Palette.RAIDER_BLACK) \
		.box(Vector3(2.30, 0.20, 1.82), Vector3(0.0, 2.74, -0.95), DRUMMER_CRIMSON) \
		.cylinder(0.92, 0.46, 0.65, 8, Vector3(0.0, 2.38, -0.02), DRUMMER_AMP, Vector3(HALF_PI, 0.0, 0.0)) \
		.cylinder(0.72, 0.36, 0.55, 8, Vector3(0.74, 2.12, -0.04), DRUMMER_CRIMSON, Vector3(HALF_PI, 0.25, 0.0)) \
		.cylinder(0.72, 0.36, 0.55, 8, Vector3(-0.74, 2.12, -0.04), DRUMMER_CRIMSON, Vector3(HALF_PI, -0.25, 0.0)) \
		.cylinder(0.22, 0.22, 2.1, 6, Vector3(1.06, 2.75, 0.35), Palette.METAL) \
		.cylinder(0.22, 0.22, 2.1, 6, Vector3(-1.06, 2.75, 0.35), Palette.METAL) \
		.box(Vector3(0.10, 1.45, 0.10), Vector3(0.0, 3.15, -1.62), Palette.METAL_DARK) \
		.box(Vector3(0.06, 0.55, 0.95), Vector3(0.0, 3.65, -2.08), DRUMMER_CRIMSON)
	var drummer := kit.build()

	# Bike Carrier: 6-wheeled industrial teal cage-hauler with open rear bay
	# and hazard stripes so it stands apart from trucks and War Rigs.
	_wheel_pair(kit, 1.24, 1.85, 1.22, 0.50)
	_wheel_pair(kit, 1.24, -0.75, 1.22, 0.50)
	_wheel_pair(kit, 1.24, -2.15, 1.22, 0.50)
	kit \
		.box(Vector3(2.32, 0.48, 5.75), Vector3(0.0, 0.94, -0.15), Palette.RAIDER_BLACK) \
		.box(Vector3(2.26, 1.32, 1.65), Vector3(0.0, 1.84, 1.68), CARRIER_TEAL) \
		.box(Vector3(1.94, 0.50, 0.10), Vector3(0.0, 1.98, 2.52), Palette.GLASS) \
		.box(Vector3(2.44, 0.64, 0.26), Vector3(0.0, 0.86, 2.86), Palette.METAL) \
		.box(Vector3(0.18, 1.36, 3.45), Vector3(1.14, 1.86, -1.18), CARRIER_DARK) \
		.box(Vector3(0.18, 1.36, 3.45), Vector3(-1.14, 1.86, -1.18), CARRIER_DARK) \
		.box(Vector3(2.42, 0.20, 3.55), Vector3(0.0, 2.60, -1.18), CARRIER_TEAL) \
		.box(Vector3(2.48, 0.16, 0.45), Vector3(0.0, 2.62, -2.72), BOMBER_STRIPE) \
		.box(Vector3(2.10, 0.14, 1.25), Vector3(0.0, 0.85, -3.10), Palette.METAL, Vector3(-0.35, 0.0, 0.0)) \
		.cylinder(0.18, 0.18, 1.5, 6, Vector3(1.06, 2.95, 0.72), Palette.METAL) \
		.cylinder(0.18, 0.18, 1.5, 6, Vector3(-1.06, 2.95, 0.72), Palette.METAL)
	var carrier := kit.build()

	# Drop Pod: compact steel-and-teal raider deploy crate with bright hazard bands.
	kit \
		.box(Vector3(1.75, 1.15, 1.95), Vector3(0.0, 0.62, 0.0), CARRIER_DARK) \
		.box(Vector3(1.86, 0.22, 2.06), Vector3(0.0, 0.64, 0.0), BOMBER_STRIPE) \
		.box(Vector3(1.82, 0.18, 2.02), Vector3(0.0, 1.22, 0.0), CARRIER_TEAL) \
		.box(Vector3(0.18, 1.28, 0.18), Vector3(0.84, 0.66, 0.92), Palette.METAL) \
		.box(Vector3(0.18, 1.28, 0.18), Vector3(-0.84, 0.66, 0.92), Palette.METAL) \
		.box(Vector3(0.18, 1.28, 0.18), Vector3(0.84, 0.66, -0.92), Palette.METAL) \
		.box(Vector3(0.18, 1.28, 0.18), Vector3(-0.84, 0.66, -0.92), Palette.METAL)
	var pod := kit.build()

	var beacon := kit.blob(1.0, Vector3.ZERO, Color.WHITE, Vector3.ONE, 0.06, 1, 2).build()

	# Rally mark: spinning diamond beacon floating above War-Drummer-buffed allies.
	kit \
		.cylinder(0.0, 0.42, 0.48, 4, Vector3(0.0, 0.24, 0.0), Color.WHITE) \
		.cylinder(0.42, 0.0, 0.48, 4, Vector3(0.0, -0.24, 0.0), Color.WHITE)
	var rally := kit.build()

	return {
		"bomber": bomber,
		"hoarder": hoarder,
		"drummer": drummer,
		"carrier": carrier,
		"pod": pod,
		"beacon": beacon,
		"rally": rally,
	}
