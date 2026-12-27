class_name MonsterSystem
extends Node3D

# The monsters that join the raiders from the 12 minute mark
# (EnemySystem.Spawner.MONSTER_TIME). Each is an ordinary EnemySystem.Enemy
# with a spec marked `monster`, so smoke and every weapon work on it as they
# do on a raider; this system steers it, draws it and runs its attack.
#
# Dromedary ("camel"): a huge war-camel that keeps its distance and spits.
# The gob is lobbed at where the car will be, and a green ring on the ground
# shows where it will land for the whole of its flight. Smoke between it and
# the car, or on it, sends the spit wide.
#
#   ROAM --reloaded, in range, not choking--> WINDUP --CAMEL_WINDUP_SECONDS: spits--> RECOVER --CAMEL_RECOVER_SECONDS--> ROAM
#
# Sandworm ("worm", and the boss-sized "elderworm"): it travels under the
# sand, where nothing can touch it and only a furrow of dust and a moving
# mound give it away, and comes up under the car.
#
#   TUNNEL --rested, within WORM_STRIKE_RANGE--> LOCK --DevTuning.worm_warn_seconds--> UP (breaches)
#   UP --DevTuning.worm_up_seconds, or the car is long gone--> DIVE --WORM_DIVE_SECONDS--> TUNNEL
#
# LOCK shows a ring where it will come up. The ring runs ahead of the car for
# the first part and stops WORM_COMMIT_SECONDS before the breach, which is the
# time there is to steer clear. The breach hurts whatever is over it, raiders
# included, and throws the car aside. UP is the only time it can be hurt: it
# stands rooted (EnemySpec.anchored), a solid thing to drive round. A net
# holds it on the surface for as long as the net lasts.
#
# Scarab: fodder that only comes in swarms. A swarm is a column running dead
# straight across the car's path; a scarab never turns, and digs itself in
# (gone, no scrap) once it has run SCARAB_SECONDS or is left far behind.
#
#   RUN --time up, or out of reach--> LEAVING
#
# TUNNEL and LOCK worms are in `burrowed`, not in EnemySystem.active (life is
# LIFE_BURROWED). update() alone moves monsters between lists: a worm whose
# dive has finished and a scarab that is digging in both set LEAVING, and are
# taken out of `active` on the next update().

const WORM_TUNNEL := 0
const WORM_LOCK := 1
const WORM_UP := 2
const WORM_DIVE := 3
const CAMEL_ROAM := 0
const CAMEL_WINDUP := 1
const CAMEL_RECOVER := 2
const SCARAB_RUN := 0
const MON_LEAVING := 9 # any monster: done with `active`, see update()

# Dromedary
const CAMEL_NEAR := 22.0 # closer than this it backs off
const CAMEL_FAR := 40.0 # further than this it closes in; in between it circles
const CAMEL_SPIT_MIN := 9.0
const CAMEL_SPIT_MAX := 48.0
const CAMEL_WINDUP_SECONDS := 0.6
const CAMEL_RECOVER_SECONDS := 0.45
const CAMEL_HEAD_FORWARD := 3.6
const CAMEL_HEAD_HEIGHT := 5.1
const SPIT_SPEED := 34.0
const SPIT_FLIGHT_MIN := 1.05 # the ring is on the ground at least this long
const SPIT_FLIGHT_MAX := 1.5
const SPIT_LEAD := 0.9
const SPIT_SPREAD := 1.0
const SPIT_BLIND_SPREAD := 9.0
const SPIT_RADIUS := 2.8
const SPIT_CAR_PAD := 0.6
const SPIT_ARC := 3.0 # apex above the straight line, plus SPIT_ARC_PER_METRE of the throw
const SPIT_ARC_PER_METRE := 0.1
const MAX_SPITS := 12
const POOL_SECONDS := 2.2
const POOL_DAMAGE_SHARE := 0.9 # of the spit's damage, each second the car sits in its pool
const MAX_POOLS := 12

# Sandworm
const WORM_STRIKE_RANGE := 34.0
const WORM_COMMIT_SECONDS := 1.0
const WORM_LEAD := 0.9
const WORM_BREACH_PAD := 1.6 # the breach reaches this far beyond the worm's own radius
const WORM_CAR_PAD := 0.9
const WORM_RAIDER_DAMAGE := 5.0 # times its breach damage, to raiders caught over it
const WORM_KICK := 12.0
const WORM_KICK_SPIN := 2.4
const WORM_RISE_SECONDS := 0.32
const WORM_DIVE_SECONDS := 0.55
const WORM_ABANDON_RANGE := 110.0 # left this far behind, it goes back under at once
const WORM_FIRST_REST := 1.0
const WORM_REST_MIN := 2.4
const WORM_REST_MAX := 3.8
const WORM_CATCH_UP_RANGE := 90.0 # further out than this it tunnels WORM_CATCH_UP times as fast
const WORM_CATCH_UP := 1.7
const WORM_RECALL_RANGE := 215.0 # and beyond this it is brought back to WORM_RECALL_DISTANCE
const WORM_RECALL_DISTANCE := 110.0
const WORM_LOCK_SPEED := 60.0 # how fast the mound closes on the ring
const WORM_BEND := 0.85 # how far the top of the tower leans at the car, radians
const WORM_SEGMENT_LENGTH := 1.45
const WORM_FURROW_INTERVAL := 0.05
const MAX_WORMS := 8
const MAX_WORM_SEGMENTS := 96

# Scarab
const SCARAB_SECONDS := 9.0
const SCARAB_LEASH := 170.0
const MAX_SCARABS := 64
const MAX_CAMELS := 12

# Ground rings: two per attack about to land, as for the War Train's shells.
const MAX_MARKS := 10
const MARK_CLOSING_SCALE := 2.6
const WORM_RING := Color(1.0, 0.5, 0.1)
const SPIT_RING := Color(0.55, 0.95, 0.2)

const HIDE := Color("#c79a5e")
const HIDE_DARK := Color("#9c7242")
const HIDE_LIGHT := Color("#dcb880")
const WORM_HIDE := Color("#b98058")
const WORM_RIDGE := Color("#8a5438")
const WORM_GULLET := Color("#3a1418")
const BILE := Color(0.66, 0.9, 0.26)
const BILE_DARK := Color(0.46, 0.72, 0.2)
const SHELL := Color("#2f5f63")
const SHELL_LIGHT := Color("#4f8f8a")

const CAMEL_HIPS := [
	Vector3(0.62, 3.05, 1.4),
	Vector3(-0.62, 3.05, 1.4),
	Vector3(0.62, 3.05, -1.55),
	Vector3(-0.62, 3.05, -1.55),
]


class Spit:
	extends RefCounted
	var x0: float
	var y0: float
	var z0: float
	var tx: float # where it lands
	var ty: float
	var tz: float
	var arc: float
	var flight: float
	var age := 0.0
	var damage: float
	var radius := SPIT_RADIUS
	var kind := "" # the id of what spat it
	var trail: Trail3D = null

	func position_at(u: float) -> Vector3:
		return Vector3(
			lerpf(x0, tx, u),
			lerpf(y0, ty, u) + arc * 4.0 * u * (1.0 - u),
			lerpf(z0, tz, u),
		)


class Pool:
	extends RefCounted
	var x: float
	var z: float
	var age := 0.0
	var radius := SPIT_RADIUS
	var damage := 0.0 # to a car in it, a second; a dead monster's pool is harmless

	# How far it reaches now: it spreads fast, then soaks away.
	func reach() -> float:
		return radius * SimMath.smoothstep_f(0.0, 0.18, age) * (1.0 - SimMath.smoothstep_f(POOL_SECONDS * 0.55, POOL_SECONDS, age))


# Callbacks set by main.
var on_player_hit: Callable # (damage, kind: "breach" | "spit", x, z)
var on_fx: Callable # (name: "rumble" | "breach" | "dive" | "spit" | "splat", x, z, size)

var burrowed: Array[EnemySystem.Enemy] = []

var _enemies: EnemySystem
var _can_check_leaving := false
var _spits: Array[Spit] = []
var _spit_trails: TrailPool
var _pools: Array[Pool] = []
var _contact := World.Contact.new()
var _camel_bodies: SimMath.InstanceBatch
var _camel_legs: SimMath.InstanceBatch
var _scarabs: SimMath.InstanceBatch
var _worm_segments: SimMath.InstanceBatch
var _worm_maws: SimMath.InstanceBatch
var _mounds: SimMath.InstanceBatch
# What each look is drawn with: {part: InstanceBatch}. The stock monsters'
# are made in setup(); a variant with a look of its own (EnemyVariants) gets
# its batches the first time one is drawn.
var _skins := {}
var _skin_batches: Array[SimMath.InstanceBatch] = []
var _globs: SimMath.InstanceBatch
var _pool_batch: SimMath.InstanceBatch
var _mark_rings: Array[MeshInstance3D] = []
var _mark_mats: Array[StandardMaterial3D] = []
var _marks_used := 0


func setup(base_material: StandardMaterial3D, enemies: EnemySystem) -> void:
	_enemies = enemies
	_can_check_leaving = enemies._can_set_active and enemies._fast.has_method(&"has_monster_state")
	enemies.monsters = self
	var hide_mat := enemies.enemy_material

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.vertex_color_is_srgb = true

	var models := _build_models()
	_camel_bodies = SimMath.InstanceBatch.new(self, models["camel"], hide_mat, MAX_CAMELS, false, true, "MonsterCamels")
	_camel_legs = SimMath.InstanceBatch.new(self, models["camel_leg"], hide_mat, MAX_CAMELS * 4, false, true, "MonsterCamelLegs")
	_scarabs = SimMath.InstanceBatch.new(self, models["scarab"], hide_mat, MAX_SCARABS, false, true, "MonsterScarabs")
	_worm_segments = SimMath.InstanceBatch.new(self, models["segment"], hide_mat, MAX_WORM_SEGMENTS, false, true, "MonsterWormSegments")
	_worm_maws = SimMath.InstanceBatch.new(self, models["maw"], hide_mat, MAX_WORMS, false, true, "MonsterWormMaws")
	_mounds = SimMath.InstanceBatch.new(self, models["mound"], base_material, MAX_WORMS, false, false, "MonsterMounds")
	_globs = SimMath.InstanceBatch.new(self, models["glob"], glow_mat, MAX_SPITS, false, false, "MonsterSpit")
	_pool_batch = SimMath.InstanceBatch.new(self, models["pool"], glow_mat, MAX_POOLS, false, false, "MonsterBile")
	_skins["camel"] = {"body": _camel_bodies, "leg": _camel_legs}
	_skins["scarab"] = {"body": _scarabs}
	_skins["worm"] = {"body": _worm_segments, "maw": _worm_maws}
	_skin_batches = [_camel_bodies, _camel_legs, _scarabs, _worm_segments, _worm_maws]
	enemies.variants.add_model("camel", "body", models["camel"])
	enemies.variants.add_model("camel", "leg", models["camel_leg"])
	enemies.variants.add_model("scarab", "body", models["scarab"])
	enemies.variants.add_model("worm", "body", models["segment"])
	enemies.variants.add_model("worm", "maw", models["maw"])
	_spit_trails = TrailPool.new()
	_spit_trails.setup(
		"SpitTrails", MAX_SPITS, 0.42, 0.32, 0.25,
		TrailPool.make_gradient([0.0, 0.45, 1.0], [BILE, BILE_DARK, Color(BILE_DARK, 0.0)]),
		TrailPool.make_taper_curve(1.0, 0.65, 0.0),
	)
	add_child(_spit_trails)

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
		ring.name = "MonsterMark_%d" % i
		ring.mesh = torus
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_mark_rings.append(ring)
		_mark_mats.append(mat)


func set_trails_paused(paused: bool) -> void:
	_spit_trails.set_paused(paused)


func clear() -> void:
	_spit_trails.clear_all()
	burrowed.clear()
	_spits.clear()
	_pools.clear()


func count_burrowed(id: String) -> int:
	var count := 0
	for worm in burrowed:
		if worm.spec.id == id:
			count += 1
	return count


# A monster that EnemySystem.spawn() has just made.
func on_spawn(e: EnemySystem.Enemy) -> void:
	match e.spec.kind:
		"camel":
			e.mon_state = CAMEL_ROAM
			e.mon_cooldown = randf_range(1.2, 2.6)
		"scarab":
			e.mon_state = SCARAB_RUN
			e.mon_timer = _trait(e, "run_seconds", SCARAB_SECONDS) * randf_range(0.9, 1.1)
			e.mon_phase = randf() * TAU
			e.vx = sin(e.heading) * e.spec.speed
			e.vz = cos(e.heading) * e.spec.speed


# A sandworm arrives under the sand.
func spawn_burrowed(kind: String, x: float, z: float, hp_scale: float) -> EnemySystem.Enemy:
	var worm := _enemies.make_enemy(kind, x, z, hp_scale, 0.0)
	worm.life = EnemySystem.LIFE_BURROWED
	worm.mon_state = WORM_TUNNEL
	worm.mon_cooldown = WORM_FIRST_REST
	burrowed.append(worm)
	return worm


# The batches a monster is drawn with: its kind's, or its variant's own.
func _skin_of(spec: EnemySystem.EnemySpec) -> Dictionary:
	var skin: Variant = _skins.get(spec.look)
	if skin != null:
		return skin
	var stock: Dictionary = _skins[spec.look_root]
	var made := {}
	for part: String in stock:
		var like: SimMath.InstanceBatch = stock[part]
		# A worm is drawn to its spec's radius and height, so its mesh is not scaled as well.
		var mesh := _enemies.variants.look_mesh(spec, part, spec.look_root != "worm")
		var batch := SimMath.InstanceBatch.new(self, mesh, _enemies.enemy_material, like.capacity, false, true, "Monster_%s_%s" % [spec.look, part])
		made[part] = batch
		_skin_batches.append(batch)
	_skins[spec.look] = made
	return made


static func _trait(e: EnemySystem.Enemy, key: String, fallback: float) -> float:
	return (e.spec as EnemySystem.EnemySpec).trait_of(key, fallback)


# --- simulation ------------------------------------------------------------

# Steers one monster in EnemySystem.active, from inside EnemySystem's own
# update loop, in place of the raiders' steering.
func steer(
	e: EnemySystem.Enemy,
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
	smoke: SmokeSystem,
	damage_scale: float,
) -> void:
	match e.spec.kind:
		"camel":
			_steer_camel(e, dt, car, stats, world, smoke, damage_scale)
		"worm":
			_steer_worm(e, dt, car, world)
		"scarab":
			_steer_scarab(e, dt, car, stats)


func update(dt: float, car: CarBody, smoke: SmokeSystem, damage_scale: float) -> void:
	_spit_trails.step(dt)
	if not _can_check_leaving or _enemies._fast.call(&"has_monster_state", MON_LEAVING):
		var active := _enemies.active
		for i in range(active.size() - 1, -1, -1):
			var e := active[i]
			var spec := e.spec as EnemySystem.EnemySpec
			if not spec.monster or spec.custom_raider or spec.driver != null or e.mon_state != MON_LEAVING:
				continue
			active[i] = active[active.size() - 1]
			active.pop_back()
			_enemies._grid_valid = false
			if e.spec.anchored:
				_go_under(e)
			else:
				e.life = EnemySystem.LIFE_GONE
				if SimMath.in_view(e.x, e.z, 3.0):
					_puff_dust(smoke, e.x, e.z, 0.8, 3, 2.0)

	for i in range(burrowed.size() - 1, -1, -1):
		_update_burrowed(burrowed[i], i, dt, car, smoke, damage_scale)
	_update_spits(dt, car, smoke)
	for i in range(_pools.size() - 1, -1, -1):
		var pool := _pools[i]
		pool.age += dt
		if pool.age >= POOL_SECONDS:
			_pools.remove_at(i)
			continue
		# Bile hurts to sit in: steady damage for as long as the car is in the
		# pool, apart from the splash that made it.
		if pool.damage > 0.0 and _enemies.director != null:
			var reach := pool.reach() + SPIT_CAR_PAD * 0.5
			var dx := car.x - pool.x
			var dz := car.z - pool.z
			if dx * dx + dz * dz < reach * reach:
				_enemies.director.ctx.burn_car(pool.damage * dt, "bile", true)


func _steer_camel(
	e: EnemySystem.Enemy,
	dt: float,
	car: CarBody,
	stats: Upgrades.Stats,
	world: World,
	smoke: SmokeSystem,
	damage_scale: float,
) -> void:
	var rel_x := e.x - car.x
	var rel_z := e.z - car.z
	var dist := sqrt(rel_x * rel_x + rel_z * rel_z) + 0.001
	e.mon_cooldown -= dt
	e.mon_phase += dt * (1.4 + sqrt(e.vx * e.vx + e.vz * e.vz) * 0.42)

	var target_x := car.x
	var target_z := car.z
	var speed_mult := 1.0
	var rearing := false
	match e.mon_state:
		CAMEL_ROAM:
			var out_x := rel_x / dist
			var out_z := rel_z / dist
			var round_x := out_z * e.ai_side
			var round_z := -out_x * e.ai_side
			if dist > _trait(e, "keep_far", CAMEL_FAR):
				var lead := clampf(dist / e.spec.speed, 0.0, 1.2)
				target_x = car.x + car.vx * lead
				target_z = car.z + car.vz * lead
			elif dist < _trait(e, "keep_near", CAMEL_NEAR):
				target_x = e.x + (out_x * 0.8 + round_x * 0.6) * 14.0
				target_z = e.z + (out_z * 0.8 + round_z * 0.6) * 14.0
			else:
				target_x = e.x + (round_x - out_x * 0.1) * 14.0
				target_z = e.z + (round_z - out_z * 0.1) * 14.0
				speed_mult = 0.75
			if (
				e.mon_cooldown <= 0.0
				and dist > CAMEL_SPIT_MIN
				and dist < CAMEL_SPIT_MAX
				and e.blind < EnemySystem.BLIND_NO_THROW
				and _spits.size() < MAX_SPITS
			):
				e.mon_state = CAMEL_WINDUP
				e.mon_timer = CAMEL_WINDUP_SECONDS
		CAMEL_WINDUP:
			# Stops, turns its head on the car and rears back.
			speed_mult = 0.15
			rearing = true
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				_spit(e, car, smoke, damage_scale)
				e.mon_state = CAMEL_RECOVER
				e.mon_timer = CAMEL_RECOVER_SECONDS
				e.mon_cooldown = _trait(e, "spit_cooldown", DevTuning.camel_spit_cooldown) * randf_range(0.85, 1.2)
		CAMEL_RECOVER:
			speed_mult = 0.3
			e.mon_timer -= dt
			if e.mon_timer <= 0.0:
				e.mon_state = CAMEL_ROAM
				if randf() < 0.3:
					e.ai_side = -e.ai_side
	e.mon_anim = SimMath.damp(e.mon_anim, 1.0 if rearing else 0.0, 9.0 if rearing else 14.0, dt)
	_enemies.drive_toward(e, dt, target_x, target_z, stats, world, speed_mult)


func _spit(e: EnemySystem.Enemy, car: CarBody, smoke: SmokeSystem, damage_scale: float) -> void:
	var size := (e.spec as EnemySystem.EnemySpec).look_scale
	var sx := e.x + sin(e.heading) * CAMEL_HEAD_FORWARD * size
	var sz := e.z + cos(e.heading) * CAMEL_HEAD_FORWARD * size
	var dx := car.x - sx
	var dz := car.z - sz
	var flight := clampf(sqrt(dx * dx + dz * dz) / SPIT_SPEED, SPIT_FLIGHT_MIN, SPIT_FLIGHT_MAX)
	var unsighted := (
		e.blind >= EnemySystem.BLIND_WILD_THROW
		or smoke.obscuration_along_ray(e.x, e.z, car.x, car.z) >= EnemySystem.PIPE_SMOKE_LOS_THRESHOLD
	)
	var spread := SPIT_BLIND_SPREAD
	var s := Spit.new()
	s.tx = car.x
	s.tz = car.z
	if not unsighted:
		s.tx += car.vx * flight * SPIT_LEAD
		s.tz += car.vz * flight * SPIT_LEAD
		spread = SPIT_SPREAD
	s.tx += SimMath.rand_signed(spread)
	s.tz += SimMath.rand_signed(spread)
	s.ty = DesertTerrain.ground_height(s.tx, s.tz)
	s.x0 = sx
	s.y0 = DesertTerrain.ground_height(sx, sz) + CAMEL_HEAD_HEIGHT * size
	s.z0 = sz
	var reach := sqrt((s.tx - sx) * (s.tx - sx) + (s.tz - sz) * (s.tz - sz))
	s.arc = SPIT_ARC + reach * SPIT_ARC_PER_METRE
	s.flight = flight
	s.damage = e.spec.damage * damage_scale
	s.radius = _trait(e, "spit_radius", SPIT_RADIUS)
	s.kind = e.spec.id
	s.trail = _spit_trails.acquire(s.x0, s.y0, s.z0)
	_spits.append(s)
	if on_fx.is_valid():
		on_fx.call("spit", sx, sz, 1.0)


func _update_spits(dt: float, car: CarBody, smoke: SmokeSystem) -> void:
	for i in range(_spits.size() - 1, -1, -1):
		var s := _spits[i]
		s.age += dt
		if s.age < s.flight:
			var pos := s.position_at(s.age / s.flight)
			_spit_trails.move(s.trail, pos.x, pos.y, pos.z)
			continue
		_spit_trails.release(s.trail)
		s.trail = null
		_spits.remove_at(i)
		# A biome may make something else of it (Biome.on_spit): a satchel
		# charge, a rock from the roof.
		if _enemies != null and _enemies.director != null and _enemies.director.on_spit(s.kind, s.tx, s.tz, s.radius):
			continue
		if _pools.size() >= MAX_POOLS:
			_pools.pop_front()
		var pool := Pool.new()
		pool.x = s.tx
		pool.z = s.tz
		pool.radius = s.radius
		pool.damage = s.damage * POOL_DAMAGE_SHARE
		_pools.append(pool)
		if SimMath.in_view(s.tx, s.tz, 6.0):
			_puff_dust(smoke, s.tx, s.tz, s.radius * 0.6, 5, 3.0)
		var dx := car.x - s.tx
		var dz := car.z - s.tz
		var reach := s.radius + SPIT_CAR_PAD
		if dx * dx + dz * dz < reach * reach and on_player_hit.is_valid():
			on_player_hit.call(s.damage, "spit", s.tx, s.tz)
		if on_fx.is_valid():
			on_fx.call("splat", s.tx, s.tz, s.radius)


# A surfaced worm: rooted where it came up until its time is spent. Only
# solid scenery moves it, and then it stays where that put it.
func _steer_worm(e: EnemySystem.Enemy, dt: float, car: CarBody, world: World) -> void:
	e.x = e.mon_x
	e.z = e.mon_z
	if world.resolve(e, e.spec.radius, _contact).hit:
		e.mon_x = e.x
		e.mon_z = e.z
	e.vx = 0.0
	e.vz = 0.0
	e.spin = 0.0
	e.mon_phase += dt
	var dx := car.x - e.x
	var dz := car.z - e.z
	e.heading = SimMath.damp_angle(e.heading, atan2(dx, dz), 2.2, dt)
	match e.mon_state:
		WORM_UP:
			e.mon_anim = minf(1.0, e.mon_anim + dt / WORM_RISE_SECONDS)
			e.mon_timer -= dt
			if e.mon_timer <= 0.0 or absf(dx) > WORM_ABANDON_RANGE or absf(dz) > WORM_ABANDON_RANGE:
				e.mon_state = WORM_DIVE
				e.mon_timer = WORM_DIVE_SECONDS
				if on_fx.is_valid():
					on_fx.call("dive", e.x, e.z, e.spec.radius)
		WORM_DIVE:
			e.mon_timer -= dt
			e.mon_anim = clampf(e.mon_timer / WORM_DIVE_SECONDS, 0.0, 1.0)
			if e.mon_timer <= 0.0:
				e.mon_state = MON_LEAVING


# The worm has sunk out of sight: back to `burrowed`, shaking off whatever was on it.
func _go_under(worm: EnemySystem.Enemy) -> void:
	worm.life = EnemySystem.LIFE_BURROWED
	worm.mon_state = WORM_TUNNEL
	worm.mon_cooldown = randf_range(WORM_REST_MIN, WORM_REST_MAX) * _trait(worm, "rest", 1.0)
	worm.mon_anim = 0.0
	worm.net_timer = 0.0
	worm.burn_timer = 0.0
	worm.toxic_timer = 0.0
	worm.ember_timer = 0.0
	worm.slow_timer = 0.0
	worm.oil_timer = 0.0
	worm.oil_slip = 0.0
	worm.blind_timer = 0.0
	worm.blind = 0.0
	worm.flinch = 0.0
	burrowed.append(worm)


func _update_burrowed(
	worm: EnemySystem.Enemy,
	index: int,
	dt: float,
	car: CarBody,
	smoke: SmokeSystem,
	damage_scale: float,
) -> void:
	var spec := worm.spec
	var dx := car.x - worm.x
	var dz := car.z - worm.z
	var dist := sqrt(dx * dx + dz * dz) + 0.001
	if worm.mon_state == WORM_TUNNEL:
		worm.mon_cooldown -= dt
		if dist > WORM_RECALL_RANGE:
			# Outrun for good: it turns up again ahead of the car.
			var angle := atan2(car.vx, car.vz) + SimMath.rand_signed(1.0) if car.speed > 8.0 else randf() * TAU
			worm.x = car.x + sin(angle) * WORM_RECALL_DISTANCE
			worm.z = car.z + cos(angle) * WORM_RECALL_DISTANCE
			return
		var lead := clampf(dist / spec.speed, 0.0, 1.4)
		var pace := spec.speed * (WORM_CATCH_UP if dist > WORM_CATCH_UP_RANGE else 1.0)
		_tunnel(worm, car.x + car.vx * lead, car.z + car.vz * lead, pace, dt, smoke)
		if worm.mon_cooldown <= 0.0 and dist < _trait(worm, "strike_range", WORM_STRIKE_RANGE):
			var warn_seconds := _trait(worm, "warn_seconds", DevTuning.worm_warn_seconds)
			if not _strike_point(worm, car.x + car.vx * warn_seconds * WORM_LEAD, car.z + car.vz * warn_seconds * WORM_LEAD).is_finite():
				worm.mon_cooldown = 0.4 # nowhere it can come up: it shadows the car
				return
			worm.mon_state = WORM_LOCK
			worm.mon_timer = warn_seconds
			_aim(worm, car.x + car.vx * warn_seconds * WORM_LEAD, car.z + car.vz * warn_seconds * WORM_LEAD)
			if on_fx.is_valid():
				on_fx.call("rumble", worm.mon_x, worm.mon_z, spec.radius)
		return

	# LOCK: the ring runs ahead of the car until the worm commits.
	worm.mon_timer -= dt
	if worm.mon_timer > WORM_COMMIT_SECONDS:
		_aim(worm, car.x + car.vx * worm.mon_timer * WORM_LEAD, car.z + car.vz * worm.mon_timer * WORM_LEAD)
	_tunnel(worm, worm.mon_x, worm.mon_z, WORM_LOCK_SPEED, dt, smoke)
	if SimMath.in_view(worm.mon_x, worm.mon_z, 8.0) and randf() < dt * 26.0:
		# The ground over it starts to boil.
		var a := randf() * TAU
		var r := sqrt(randf()) * (spec.radius + WORM_BREACH_PAD)
		_puff_dust(smoke, worm.mon_x + sin(a) * r, worm.mon_z + cos(a) * r, 0.5, 1, 2.6)
	if worm.mon_timer <= 0.0:
		if _strike_point(worm, worm.mon_x, worm.mon_z).is_finite():
			_breach(worm, index, car, smoke, damage_scale)
		else:
			worm.mon_state = WORM_TUNNEL
			worm.mon_cooldown = 1.5


# Where a worm may come up near a point: anywhere, unless its variant says
# otherwise (the trait "strike_point").
static func _strike_point(worm: EnemySystem.Enemy, x: float, z: float) -> Vector2:
	var pick: Variant = (worm.spec as EnemySystem.EnemySpec).traits.get("strike_point")
	return Vector2(x, z) if pick == null else (pick as Callable).call(x, z)


static func _aim(worm: EnemySystem.Enemy, x: float, z: float) -> void:
	var at := _strike_point(worm, x, z)
	if at.is_finite():
		worm.mon_x = at.x
		worm.mon_z = at.y


func _tunnel(worm: EnemySystem.Enemy, tx: float, tz: float, pace: float, dt: float, smoke: SmokeSystem) -> void:
	var dx := tx - worm.x
	var dz := tz - worm.z
	var dist := sqrt(dx * dx + dz * dz)
	if dist > 0.05:
		var step := minf(dist, pace * dt)
		worm.x += dx / dist * step
		worm.z += dz / dist * step
		worm.heading = atan2(dx, dz)
	worm.dust_timer -= dt
	if worm.dust_timer > 0.0:
		return
	worm.dust_timer = WORM_FURROW_INTERVAL
	var furrow: Variant = (worm.spec as EnemySystem.EnemySpec).traits.get("furrow")
	if furrow != null:
		(furrow as Callable).call(worm.x, worm.z)
		return
	if dist > 0.5 and SimMath.in_view(worm.x, worm.z, 6.0):
		_puff_dust(smoke, worm.x + SimMath.rand_signed(worm.spec.radius * 0.5), worm.z + SimMath.rand_signed(worm.spec.radius * 0.5), 0.75, 1, 1.4)


func _breach(worm: EnemySystem.Enemy, index: int, car: CarBody, smoke: SmokeSystem, damage_scale: float) -> void:
	if _enemies.active.size() >= EnemySystem.MAX_ENEMIES:
		# No room on the field: it goes round again.
		worm.mon_state = WORM_TUNNEL
		worm.mon_cooldown = 1.0
		return
	var spec := worm.spec
	burrowed[index] = burrowed[burrowed.size() - 1]
	burrowed.pop_back()
	worm.x = worm.mon_x
	worm.z = worm.mon_z
	worm.vx = 0.0
	worm.vz = 0.0
	worm.heading = atan2(car.x - worm.x, car.z - worm.z)
	worm.mon_state = WORM_UP
	worm.mon_timer = _trait(worm, "up_seconds", DevTuning.worm_up_seconds)
	worm.mon_anim = 0.0
	worm.flinch = 0.0

	# It does not care who is over it: raiders are thrown about too. The worm
	# itself joins `active` only afterwards.
	var reach := spec.radius + WORM_BREACH_PAD
	_enemies.hurt_area(worm.x, worm.z, reach, spec.damage * WORM_RAIDER_DAMAGE * worm.max_hp / spec.hp)
	worm.life = EnemySystem.LIFE_ACTIVE
	_enemies.active.append(worm)
	_enemies._grid_valid = false

	var dx := car.x - worm.x
	var dz := car.z - worm.z
	var dist := sqrt(dx * dx + dz * dz)
	var car_reach := reach + WORM_CAR_PAD
	if dist < car_reach:
		# Thrown clear, off to whichever side the car was on.
		var nx := dx / dist if dist > 0.2 else cos(car.heading)
		var nz := dz / dist if dist > 0.2 else -sin(car.heading)
		car.x = worm.x + nx * car_reach
		car.z = worm.z + nz * car_reach
		car.vx += nx * WORM_KICK
		car.vz += nz * WORM_KICK
		car.yaw_rate += WORM_KICK_SPIN * (1.0 if nx * cos(car.heading) - nz * sin(car.heading) >= 0.0 else -1.0)
		if on_player_hit.is_valid():
			on_player_hit.call(spec.damage * damage_scale, "breach", worm.x, worm.z)

	if SimMath.in_view(worm.x, worm.z, 20.0):
		for i in 18:
			var a := (float(i) + randf()) / 18.0 * TAU
			var r := reach * randf_range(0.4, 1.0)
			var px := worm.x + sin(a) * r
			var pz := worm.z + cos(a) * r
			smoke.emit(
				SmokeSystem.PUFF_DUST,
				px, DesertTerrain.ground_height(px, pz) + 0.5, pz,
				sin(a) * randf_range(3.0, 8.0), randf_range(5.0, 12.0), cos(a) * randf_range(3.0, 8.0),
				randf_range(0.9, 1.5) * (0.6 + spec.radius * 0.2), 2.2, randf_range(1.0, 1.9), 0.8, 0.3,
			)
	if on_fx.is_valid():
		on_fx.call("breach", worm.x, worm.z, reach)
	var breached: Variant = (worm.spec as EnemySystem.EnemySpec).traits.get("breached")
	if breached != null:
		(breached as Callable).call(worm)


func _steer_scarab(e: EnemySystem.Enemy, dt: float, car: CarBody, stats: Upgrades.Stats) -> void:
	e.mon_timer -= dt
	e.mon_phase += dt * 24.0
	if e.mon_timer <= 0.0 or absf(e.x - car.x) > SCARAB_LEASH or absf(e.z - car.z) > SCARAB_LEASH:
		e.mon_state = MON_LEAVING
		return
	var cap := e.spec.speed
	if e.blind_timer > 0.0:
		# Smoke-blind scarabs lose the line and blunder about.
		cap *= EnemySystem.BLINDED_SPEED_FACTOR
		e.heading += sin(e.sway_phase) * 1.6 * e.blind * dt
	if e.chill_timer > 0.0:
		cap *= 1.0 - stats.coolant_chill
	if e.pitch_timer > 0.0:
		cap *= 0.45
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var forward := move_toward(e.vx * fx + e.vz * fz, cap, e.spec.accel * dt)
	var side := (e.vx * fz - e.vz * fx) * exp(-e.spec.grip * dt)
	e.vx = fx * forward + fz * side
	e.vz = fz * forward - fx * side


# Kicks up `count` puffs of dust around a point.
func _puff_dust(smoke: SmokeSystem, x: float, z: float, spread: float, count: int, lift: float) -> void:
	for _i in count:
		var px := x + SimMath.rand_signed(spread)
		var pz := z + SimMath.rand_signed(spread)
		smoke.emit(
			SmokeSystem.PUFF_DUST,
			px, DesertTerrain.ground_height(px, pz) + 0.3, pz,
			SimMath.rand_signed(1.2), randf_range(lift * 0.6, lift * 1.4), SimMath.rand_signed(1.2),
			randf_range(0.6, 1.0), 1.3, randf_range(0.6, 1.1), 0.6, 0.2,
		)


# What is left when a monster dies: dust and bile where a raider leaves fire.
func burst(e: EnemySystem.Enemy, smoke: SmokeSystem) -> void:
	var spec := e.spec
	var puffs := 4 + int(round(spec.radius * 3.0))
	for _i in puffs:
		var px := e.x + SimMath.rand_signed(spec.radius)
		var pz := e.z + SimMath.rand_signed(spec.radius)
		smoke.emit(
			SmokeSystem.PUFF_DUST,
			px, DesertTerrain.ground_height(px, pz) + randf_range(0.4, spec.height * 0.5), pz,
			e.vx * 0.3 + SimMath.rand_signed(4.0), randf_range(2.0, 6.0), e.vz * 0.3 + SimMath.rand_signed(4.0),
			randf_range(0.7, 1.2) * (0.6 + spec.radius * 0.25), 1.8, randf_range(0.9, 1.7), 0.75, 0.3,
		)
	if (spec as EnemySystem.EnemySpec).driver != null:
		return # a biome's own creature: dust, but none of the monsters' bile
	if _pools.size() >= MAX_POOLS:
		_pools.pop_front()
	var pool := Pool.new()
	pool.x = e.x
	pool.z = e.z
	_pools.append(pool)


# --- drawing ---------------------------------------------------------------
# EnemySystem.render_all() brackets its own drawing with begin_render() and
# finish_render(), and calls draw() for each monster in view in between.

func begin_render() -> void:
	for batch in _skin_batches:
		batch.begin()
	_mounds.begin()
	_globs.begin()
	_pool_batch.begin()
	_marks_used = 0


func draw(e: EnemySystem.Enemy, time_s: float) -> void:
	match e.spec.kind:
		"camel":
			_draw_camel(e, time_s)
		"worm":
			_draw_worm(e, time_s)
		"scarab":
			_draw_scarab(e, time_s)


func finish_render(time_s: float) -> void:
	for worm in burrowed:
		var spec := worm.spec
		var locking := worm.mon_state == WORM_LOCK
		if SimMath.in_view(worm.x, worm.z, spec.radius + 4.0):
			# The mound heaves harder as the worm gathers itself to come up.
			var heave := 1.0 + 0.12 * sin(time_s * (26.0 if locking else 9.0) + worm.flank * 5.0) * (1.6 if locking else 1.0)
			_mounds.push(
				worm.x, DesertTerrain.ground_height(worm.x, worm.z) - 0.1, worm.z,
				worm.heading, 0.0, 0.0,
				spec.radius * 1.15, spec.radius * 0.5 * heave, spec.radius * 1.5,
			)
		if locking:
			_mark(worm.mon_x, worm.mon_z, spec.radius + WORM_BREACH_PAD, worm.mon_timer / _trait(worm, "warn_seconds", DevTuning.worm_warn_seconds), WORM_RING, time_s)

	for s in _spits:
		var u := s.age / s.flight
		var pos := s.position_at(u)
		_globs.push(
			pos.x, pos.y, pos.z,
			time_s * 9.0, time_s * 6.0, 0.0,
			1.0 + 0.2 * sin(time_s * 31.0), 1.0, 1.0 - 0.2 * sin(time_s * 31.0),
		)
		_mark(s.tx, s.tz, s.radius, 1.0 - u, SPIT_RING, time_s)
	for pool in _pools:
		var size := pool.reach()
		_pool_batch.push(pool.x, DesertTerrain.ground_height(pool.x, pool.z) + 0.12, pool.z, pool.x * 1.7, 0.0, 0.0, size, 1.0, size)

	for batch in _skin_batches:
		batch.commit()
	_mounds.commit()
	_globs.commit()
	_pool_batch.commit()
	for i in range(_marks_used * 2, MAX_MARKS * 2):
		_mark_rings[i].visible = false


# A ring the size of what is coming, and a second one closing in on it that
# meets it as the attack lands. `left` runs from 1 (just announced) to 0.
func _mark(x: float, z: float, radius: float, left: float, color: Color, time_s: float) -> void:
	if _marks_used >= MAX_MARKS:
		return
	var u := SimMath.saturate(left)
	var at := Vector3(x, DesertTerrain.ground_height(x, z) + 0.45, -z)
	var flash := 0.5 + 0.5 * sin(time_s * lerpf(34.0, 10.0, u))
	var size_ring := _mark_rings[_marks_used * 2]
	size_ring.visible = true
	size_ring.position = at
	size_ring.scale = Vector3(radius, 0.6, radius)
	_mark_mats[_marks_used * 2].albedo_color = Color(color.r, color.g + 0.25 * flash, color.b, 0.9)
	var closing := radius * lerpf(1.0, MARK_CLOSING_SCALE, u)
	var closing_ring := _mark_rings[_marks_used * 2 + 1]
	closing_ring.visible = true
	closing_ring.position = at
	closing_ring.scale = Vector3(closing, 0.6, closing)
	_mark_mats[_marks_used * 2 + 1].albedo_color = Color(1.0, 0.95, 0.6, lerpf(0.95, 0.35, u))
	_marks_used += 1


func _draw_camel(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec as EnemySystem.EnemySpec
	var skin := _skin_of(spec)
	var size := spec.look_scale
	var slope := DesertTerrain.sample_slope(e.x, e.z, e.heading, spec.half_length, spec.half_width)
	var stride := SimMath.saturate(sqrt(e.vx * e.vx + e.vz * e.vz) / spec.speed)
	var shake := e.flinch * 0.05 * sin(time_s * 55.0 + e.flank * 9.0)
	var loose := maxf(e.blind, e.reel)
	# It rears back to spit, then throws its head forward as the gob goes.
	var rear := e.mon_anim
	var lunge := 0.16 if e.mon_state == CAMEL_RECOVER else 0.0
	var mount := SimMath.sim_transform(
		e.x,
		slope.x + absf(sin(e.mon_phase)) * 0.14 * stride * size,
		e.z,
		e.heading + sin(e.sway_phase) * 0.12 * loose,
		slope.y - 0.2 * rear + lunge + sin(e.mon_phase * 2.0) * 0.02 * stride,
		slope.z + sin(e.mon_phase) * 0.05 * stride + shake,
		1.0 + shake, 1.0 - shake, 1.0 + shake,
	)
	(skin["body"] as SimMath.InstanceBatch).push_transform(mount)
	var legs: SimMath.InstanceBatch = skin["leg"]
	# A camel paces: both legs of a side swing together.
	for i in 4:
		var hip: Vector3 = CAMEL_HIPS[i] * size
		var phase := e.mon_phase + (0.0 if hip.x > 0.0 else PI) + (0.0 if hip.z > 0.0 else 0.45)
		legs.push_under(mount, hip.x, hip.y, hip.z, 0.0, sin(phase) * 0.5 * stride + 0.2 * rear, 0.0, 1.0, 1.0, 1.0)


func _draw_scarab(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec
	var slope := DesertTerrain.sample_slope(e.x, e.z, e.heading, spec.half_length, spec.half_width)
	var shake := e.flinch * 0.07 * sin(time_s * 55.0 + e.flank * 9.0)
	var scuttle := sin(e.mon_phase)
	(_skin_of(e.spec as EnemySystem.EnemySpec)["body"] as SimMath.InstanceBatch).push(
		e.x, slope.x + 0.05 + absf(scuttle) * 0.07, e.z,
		e.heading + scuttle * 0.07, slope.y, slope.z + scuttle * 0.13 + shake,
		1.0 + shake, 1.0 - shake, 1.0 + shake,
	)


# A surfaced worm: a tower of segments that leans over at the car, with the
# maw on top. `mon_anim` is how much of it is out of the ground.
func _draw_worm(e: EnemySystem.Enemy, time_s: float) -> void:
	var spec := e.spec as EnemySystem.EnemySpec
	var skin := _skin_of(spec)
	var segments: SimMath.InstanceBatch = skin["body"]
	var height := spec.height
	var count := int(round(height / WORM_SEGMENT_LENGTH))
	var seg_len := height / float(count)
	var hidden := (1.0 - e.mon_anim) * height
	var fx := sin(e.heading)
	var fz := cos(e.heading)
	var ground := DesertTerrain.ground_height(e.x, e.z)
	var shake := e.flinch * 0.05 * sin(time_s * 55.0 + e.flank * 9.0)
	var out := 0.0 # metres toward the car
	var up := -0.3
	var started := false
	var lean := 0.0
	for i in count:
		var top := float(i + 1) * seg_len
		if top <= hidden:
			continue
		var along := (float(i) + 0.5) / float(count)
		lean = WORM_BEND * SimMath.smoothstep_f(0.25, 1.0, along) + sin(e.mon_phase * 1.1 + float(i) * 0.6) * 0.07 * along
		if not started:
			# The lowest segment showing is still partly under the sand.
			started = true
			up -= hidden - float(i) * seg_len
		var girth := spec.radius * (1.0 - 0.2 * along) * (1.0 + shake)
		var mid_out := out + sin(lean) * seg_len * 0.5
		var mid_up := up + cos(lean) * seg_len * 0.5
		segments.push(
			e.x + fx * mid_out, ground + mid_up, e.z + fz * mid_out,
			e.heading, lean, sin(e.mon_phase * 0.9 + float(i) * 0.8) * 0.05 * along,
			girth, seg_len * 1.12, girth,
		)
		out += sin(lean) * seg_len
		up += cos(lean) * seg_len
	if not started:
		return
	var maw := spec.radius * 0.8 * (1.0 + shake)
	# The maw gapes wider as it comes up, and when it is hurt.
	var gape := 1.0 + 0.1 * sin(e.mon_phase * 3.0) + 0.2 * e.flinch
	(skin["maw"] as SimMath.InstanceBatch).push(
		e.x + fx * out, ground + up, e.z + fz * out,
		e.heading, lean + 0.2, 0.0,
		maw * gape, maw, maw * gape,
	)


# --- models ----------------------------------------------------------------

static func _build_models() -> Dictionary:
	var kit := ModelKit.new()
	var half_pi := PI * 0.5

	# Dromedary: body, hump, neck and head in one piece, standing 3.05 m at
	# the hip with its feet on y = 0 (the legs are drawn separately). It wears
	# the raiders' colours: a blanket, a skull pole behind the hump.
	kit \
		.blob(1.0, Vector3(0.0, 3.25, -0.1), HIDE, Vector3(1.05, 0.95, 2.15), 0.1, 3) \
		.blob(0.75, Vector3(0.0, 3.05, 1.35), HIDE, Vector3(1.05, 1.15, 0.95), 0.08, 4) \
		.blob(0.78, Vector3(0.0, 3.1, -1.6), HIDE, Vector3(1.05, 1.1, 1.0), 0.08, 5) \
		.blob(0.9, Vector3(0.0, 4.1, -0.35), HIDE_DARK, Vector3(0.85, 1.0, 1.15), 0.14, 6) \
		.cylinder(0.6, 0.95, 2.4, 7, Vector3(0.0, 4.25, 2.3), HIDE, Vector3(0.55, 0.0, 0.0)) \
		.box(Vector3(0.64, 0.66, 1.3), Vector3(0.0, 5.3, 3.3), HIDE, Vector3(0.2, 0.0, 0.0)) \
		.box(Vector3(0.5, 0.44, 0.6), Vector3(0.0, 5.05, 4.0), HIDE_LIGHT, Vector3(0.2, 0.0, 0.0)) \
		.box(Vector3(0.42, 0.14, 0.5), Vector3(0.0, 4.78, 3.9), Palette.RAIDER_BONE, Vector3(0.3, 0.0, 0.0)) \
		.blob(0.16, Vector3(0.0, 4.72, 4.22), BILE, Vector3.ONE, 0.25, 7) \
		.box(Vector3(0.14, 0.34, 0.2), Vector3(0.3, 5.72, 2.85), HIDE_DARK) \
		.box(Vector3(0.14, 0.34, 0.2), Vector3(-0.3, 5.72, 2.85), HIDE_DARK) \
		.box(Vector3(0.14, 1.3, 0.14), Vector3(0.0, 2.85, -2.5), HIDE_DARK, Vector3(-0.3, 0.0, 0.0)) \
		.box(Vector3(0.1, 1.15, 1.6), Vector3(1.04, 3.45, -0.3), Palette.RAIDER_RED) \
		.box(Vector3(0.1, 1.15, 1.6), Vector3(-1.04, 3.45, -0.3), Palette.RAIDER_RED) \
		.box(Vector3(0.12, 0.16, 1.66), Vector3(1.05, 2.86, -0.3), Palette.RAIDER_YELLOW) \
		.box(Vector3(0.12, 0.16, 1.66), Vector3(-1.05, 2.86, -0.3), Palette.RAIDER_YELLOW) \
		.box(Vector3(1.9, 0.12, 0.3), Vector3(0.0, 4.05, 0.55), Palette.RAIDER_BLACK) \
		.box(Vector3(0.08, 1.7, 0.08), Vector3(0.0, 5.5, -1.15), Palette.METAL_DARK) \
		.blob(0.3, Vector3(0.0, 6.4, -1.15), Palette.RAIDER_BONE, Vector3.ONE, 0.08, 8)
	var camel := kit.build()

	# One leg, hanging from the hip at its origin.
	kit \
		.box(Vector3(0.42, 1.5, 0.5), Vector3(0.0, -0.7, 0.0), HIDE) \
		.box(Vector3(0.3, 1.55, 0.34), Vector3(0.0, -2.1, 0.03), HIDE_DARK) \
		.box(Vector3(0.5, 0.3, 0.62), Vector3(0.0, -2.9, 0.1), HIDE_LIGHT)
	var camel_leg := kit.build()

	# Scarab: a horned beetle the size of a bike.
	kit \
		.blob(0.6, Vector3(0.0, 0.62, -0.2), SHELL, Vector3(1.0, 0.72, 1.45), 0.06, 2) \
		.box(Vector3(0.06, 0.1, 1.5), Vector3(0.0, 1.0, -0.2), Palette.RAIDER_BLACK) \
		.blob(0.2, Vector3(0.3, 0.88, -0.45), SHELL_LIGHT, Vector3(1.0, 0.5, 1.6), 0.05, 3) \
		.blob(0.36, Vector3(0.0, 0.5, 0.82), Palette.RAIDER_BLACK, Vector3(1.15, 0.85, 1.0), 0.05, 4) \
		.cylinder(0.0, 0.22, 0.9, 5, Vector3(0.0, 0.86, 1.25), Palette.RAIDER_BONE, Vector3(0.85, 0.0, 0.0))
	for leg_z: float in [0.55, -0.05, -0.65]:
		kit.box(Vector3(0.95, 0.09, 0.11), Vector3(0.72, 0.28, leg_z), Palette.RAIDER_BLACK, Vector3(0.0, 0.0, -0.45))
		kit.box(Vector3(0.95, 0.09, 0.11), Vector3(-0.72, 0.28, leg_z), Palette.RAIDER_BLACK, Vector3(0.0, 0.0, 0.45))
	var scarab := kit.build()

	# Sandworm body segment: radius 1, length 1, standing on end and centred,
	# to be scaled to the worm. Ribbed, so the tower reads as rings.
	kit \
		.cylinder(2.0, 2.0, 1.0, 12, Vector3.ZERO, WORM_HIDE) \
		.cylinder(2.18, 2.18, 0.2, 12, Vector3(0.0, 0.34, 0.0), WORM_RIDGE) \
		.cylinder(2.1, 2.1, 0.12, 12, Vector3(0.0, -0.16, 0.0), WORM_RIDGE)
	var segment := kit.build()

	# Its maw, opening upward from the neck at the origin: a flared lip around
	# a dark gullet, ringed with teeth that lean in over it.
	kit \
		.cylinder(2.6, 2.0, 1.3, 12, Vector3(0.0, 0.65, 0.0), WORM_HIDE) \
		.cylinder(2.7, 2.7, 0.16, 12, Vector3(0.0, 1.26, 0.0), WORM_RIDGE) \
		.cylinder(2.3, 2.3, 0.1, 12, Vector3(0.0, 1.36, 0.0), WORM_GULLET) \
		.cylinder(1.3, 1.3, 0.1, 10, Vector3(0.0, 1.4, 0.0), Palette.RAIDER_BLACK)
	for i in 12:
		var a := float(i) / 12.0 * TAU
		kit.cylinder(0.0, 0.3, 1.0, 5, Vector3(sin(a) * 1.12, 1.75, cos(a) * 1.12), Palette.RAIDER_BONE, Vector3(-0.45, a, 0.0))
	for i in 8:
		var a := (float(i) + 0.5) / 8.0 * TAU
		kit.cylinder(0.0, 0.22, 0.7, 5, Vector3(sin(a) * 0.72, 1.68, cos(a) * 0.72), Palette.RAIDER_BONE, Vector3(-0.3, a, 0.0))
	var maw := kit.build()

	# The mound a tunnelling worm pushes up, radius 1.
	var mound := kit.blob(1.0, Vector3.ZERO, Palette.SAND_DARK.lerp(Palette.SAND_SHADOW, 0.45), Vector3(1.0, 1.0, 1.0), 0.16, 7, 2).build()

	var glob := kit.blob(0.5, Vector3.ZERO, BILE, Vector3.ONE, 0.22, 9).build()
	var pool := kit.blob(1.0, Vector3.ZERO, BILE_DARK, Vector3(1.0, 0.07, 1.0), 0.14, 11, 2).build()

	return {
		"camel": camel,
		"camel_leg": camel_leg,
		"scarab": scarab,
		"segment": segment,
		"maw": maw,
		"mound": mound,
		"glob": glob,
		"pool": pool,
	}
