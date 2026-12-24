class_name PlainsRiders
extends RefCounted

# The two riders only the Plains has (design/biomes/plains.md, section 4.2).
# Both are bikes steered by script, which a variant of the stock bike cannot
# be: the Drover works the herds, and the Roper works the car.

const TYRE := Color("#1d1a1c")
const FRAME := Color("#4a4f58")


# A bike and its rider, facing +Z. `cloak` is the rider's poncho, `hat` the
# brim over it: the two colours are what tells a Drover from a Roper.
static func bike(cloak: Color, hat: Color) -> ModelKit:
	var kit := ModelKit.new()
	kit.box(Vector3(0.24, 0.72, 0.72), Vector3(0.0, 0.36, 0.78), TYRE)
	kit.box(Vector3(0.24, 0.72, 0.72), Vector3(0.0, 0.36, -0.78), TYRE)
	kit.box(Vector3(0.36, 0.46, 1.5), Vector3(0.0, 0.74, 0.0), FRAME)
	kit.box(Vector3(0.84, 0.08, 0.08), Vector3(0.0, 1.16, 0.56), FRAME)
	kit.box(Vector3(0.62, 0.78, 0.5), Vector3(0.0, 1.38, -0.2), cloak)
	kit.box(Vector3(0.9, 0.16, 0.16), Vector3(0.0, 1.5, 0.2), cloak)
	kit.box(Vector3(0.3, 0.3, 0.3), Vector3(0.0, 1.92, -0.12), Palette.RAIDER_BONE)
	kit.cylinder(0.95, 0.95, 0.09, 8, Vector3(0.0, 2.1, -0.12), hat)
	return kit


static func glow_ball() -> Mesh:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	return ball


# --- the Drover --------------------------------------------------------------
#
#   SEEK --at the far side of a standing herd--> LIGHT (LIGHT_SECONDS) --flare lit--> ESCORT
#   ESCORT --the herd has stopped running--> SEEK
#   SEEK --no herd within reach of the car--> HARRY --one has come within reach--> SEEK
#
# SEEK rides for the side of the nearest herd away from the car, so the herd
# runs at it. ESCORT rides the stampede's flank and goads it at where the car
# will be. HARRY throws flares at the car itself. A Drover blinded by smoke
# can neither light nor goad.
class Drover:
	extends BiomeCreature

	const SEEK := 0
	const LIGHT := 1
	const ESCORT := 2
	const HARRY := 3

	const HERD_REACH := 260.0
	const LIGHT_SECONDS := 1.0
	const GOAD_EVERY := 2.5
	const GOAD_TURN := 0.3
	const THROW_EVERY := 3.5
	const THROW_REACH := 28.0

	var herds: PlainsHerds
	var _bikes: SimMath.InstanceBatch
	var _flares: SimMath.InstanceBatch

	func _init() -> void:
		id = "plains_drover"
		title = "Drover"
		like = "bike"
		mechanical = true
		gibs = "bike"
		lamps = true
		stats = {"hp": 14.0, "speed": 28.0, "accel": 18.0, "scrap": 3.0, "fragile": true, "damage": 4.0}
		herds = PlainsHerds.shared()

	func build(_ctx: BiomeContext) -> void:
		var kit := PlainsRiders.bike(BiomePlains.COBALT, BiomePlains.BONE)
		# The flare pole it carries upright behind the saddle.
		kit.box(Vector3(0.07, 1.5, 0.07), Vector3(0.3, 1.9, -0.5), BiomePlains.BONE)
		_bikes = add_batch(kit.build(), 16)
		_flares = add_batch(PlainsRiders.glow_ball(), 16, true, true)

	# Puts one straight on a running herd's flank: the Crossing's outriders.
	static func ride_with(e: EnemySystem.Enemy, herd: PlainsHerds.Herd) -> void:
		e.data = herd
		e.mon_state = ESCORT
		e.ai_side = 1.0 if herd.to_local(e.x, e.z).x >= 0.0 else -1.0

	func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
		e.mon_state = SEEK
		e.mon_timer = 0.0
		e.mon_cooldown = randf_range(1.0, THROW_EVERY)
		e.mon_anim = 0.0
		e.ai_side = 1.0 if randf() < 0.5 else -1.0
		e.data = null

	func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
		var car := ctx.car
		var h := e.data as PlainsHerds.Herd
		if h != null and h.removed:
			h = null
			e.data = null
		e.mon_timer -= dt
		e.mon_cooldown -= dt
		e.mon_anim = maxf(0.0, e.mon_anim - dt * 2.0)
		var blind := e.blind_timer > 0.0
		match e.mon_state:
			SEEK:
				if h == null or h.state >= PlainsHerds.ALERT:
					if h != null and (h.state == PlainsHerds.ALERT or h.state == PlainsHerds.RISE or h.state == PlainsHerds.STAMPEDE):
						_escort(e, h)
						return
					if e.mon_timer <= 0.0:
						e.mon_timer = 1.0
						h = herds.nearest_herd(car.x, car.z, HERD_REACH, true)
						e.data = h
					if h == null:
						e.mon_state = HARRY
						return
				# The far side of the herd from the car, a little way outside it.
				var dx := h.x - car.x
				var dz := h.z - car.z
				var d := maxf(1.0, sqrt(dx * dx + dz * dz))
				var px := h.x + dx / d * (h.half_w + 12.0)
				var pz := h.z + dz / d * (h.half_w + 12.0)
				ctx.drive_toward(e, px, pz, 1.0)
				if (px - e.x) * (px - e.x) + (pz - e.z) * (pz - e.z) < 100.0:
					e.mon_state = LIGHT
					e.mon_timer = LIGHT_SECONDS
			LIGHT:
				if h == null or h.state >= PlainsHerds.ALERT:
					e.mon_state = SEEK
					return
				ctx.drive_toward(e, h.x, h.z, 0.2)
				if blind:
					e.mon_timer = maxf(e.mon_timer, 0.4)
				elif e.mon_timer <= 0.0:
					_throw(e, (e.x + h.x) * 0.5, (e.z + h.z) * 0.5, ctx)
					herds.spook(h, e.x, e.z, ctx)
					_escort(e, h)
			ESCORT:
				if h == null or not (h.state == PlainsHerds.ALERT or h.state == PlainsHerds.RISE or h.running()):
					e.mon_state = SEEK
					e.data = null
					e.mon_timer = 2.0
					return
				var out := (h.half_w + 8.0) * e.ai_side
				var up := h.front * 0.3 + h.speed * 0.6
				ctx.drive_toward(e, h.x + h.cos_h * out + h.sin_h * up, h.z - h.sin_h * out + h.cos_h * up, 1.0)
				if e.mon_cooldown > 0.0 or blind:
					return
				var away := ctx.distance_to_car(e.x, e.z)
				if h.state == PlainsHerds.STAMPEDE:
					# Goads it at where the car will be.
					e.mon_cooldown = GOAD_EVERY
					e.mon_anim = 1.0
					var t := clampf(ctx.distance_to_car(h.x, h.z) / PlainsHerds.STAMPEDE_SPEED, 0.0, 4.0)
					herds.goad(h, car.x + car.vx * t, car.z + car.vz * t, GOAD_TURN)
				elif h.committed and away < THROW_REACH:
					e.mon_cooldown = THROW_EVERY
					_throw(e, car.x + car.vx * 0.8, car.z + car.vz * 0.8, ctx)
			HARRY:
				if e.mon_timer <= 0.0:
					e.mon_timer = 1.5
					h = herds.nearest_herd(car.x, car.z, HERD_REACH, true)
					if h != null:
						e.data = h
						e.mon_state = SEEK
						return
				var ax := car.x + cos(car.heading) * 16.0 * e.ai_side + car.vx * 0.5
				var az := car.z - sin(car.heading) * 16.0 * e.ai_side + car.vz * 0.5
				ctx.drive_toward(e, ax, az, 1.0)
				if e.mon_cooldown <= 0.0 and not blind and ctx.distance_to_car(e.x, e.z) < THROW_REACH:
					e.mon_cooldown = THROW_EVERY
					_throw(e, car.x + car.vx * 0.8, car.z + car.vz * 0.8, ctx)

	func _escort(e: EnemySystem.Enemy, h: PlainsHerds.Herd) -> void:
		e.mon_state = ESCORT
		e.mon_cooldown = GOAD_EVERY
		e.ai_side = 1.0 if h.to_local(e.x, e.z).x >= 0.0 else -1.0

	# A flare is a molotov: it bursts into a patch of fire where it lands.
	func _throw(e: EnemySystem.Enemy, x: float, z: float, ctx: BiomeContext) -> void:
		e.mon_anim = 1.0
		var damage: float = (ctx.enemies.specs["firebike"] as EnemySystem.EnemySpec).damage * ctx.damage_scale
		ctx.main._train.lob_molotov(e.x, ctx.ground(e.x, e.z) + 2.4, e.z, x, z, damage)

	func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
		var y := ctx.ground(e.x, e.z)
		_bikes.push(e.x, y, e.z, e.heading)
		# The flare burns whenever it has a herd to work, and flares up as it is used.
		var lit := 0.0
		if e.mon_state == LIGHT:
			lit = 0.5 + 0.9 * (1.0 - e.mon_timer / LIGHT_SECONDS)
		elif e.mon_state == ESCORT:
			lit = 0.5
		lit += e.mon_anim * 0.9
		if lit <= 0.0:
			return
		var size := lit * (0.85 + 0.15 * sin(time_s * 31.0 + e.x))
		_flares.push(e.x + cos(e.heading) * 0.3 - sin(e.heading) * 0.5, y + 2.75, e.z - sin(e.heading) * 0.3 - cos(e.heading) * 0.5, 0.0, 0.0, 0.0, size, size, size)
		_flares.tint(Color(1.0, 0.42, 0.16))


# --- the Roper ---------------------------------------------------------------
#
#   CLOSE --abeam of the car with a clear throw--> WHIRL (WHIRL_SECONDS) --thrown true--> TETHERED (TETHER_SECONDS)
#   WHIRL --smoke on the line, or the car out of reach--> CLOSE (a miss)
#   TETHERED --timer, smoke on the Roper, a hit on it, a Back Dash, nitro past SNAP_SPEED--> CLOSE
#   TETHERED --the car spun for WHIP_SECONDS--> FLAIL (FLAIL_SECONDS) --> wrecked, for double scrap
#
# While TETHERED the rope drags the car at the Roper. At most MAX_ROPES hold
# the car at once.
class Roper:
	extends BiomeCreature

	const CLOSE := 0
	const WHIRL := 1
	const TETHERED := 2
	const FLAIL := 3

	const ABEAM := 10.5
	const THROW_NEAR := 6.0
	const THROW_FAR := 13.5
	const WHIRL_SECONDS := 0.9
	const TETHER_SECONDS := 5.0
	const COOLDOWN := 4.0
	const ROPE_LENGTH := 12.0
	const ROPE_SNAPS := 19.0
	const PULL := 9.0 # m/s² on the car, towards the Roper
	const WHIP_RATE := 1.6 # rad/s of the car's spin that winds the Roper in
	const WHIP_SECONDS := 0.5
	const FLAIL_SECONDS := 1.5
	const SNAP_SPEED := 38.0
	const MAX_ROPES := 2
	const SIGHT := 0.25 # smoke along the line thicker than this spoils the throw

	var ropes: Array[EnemySystem.Enemy] = []
	var _bikes: SimMath.InstanceBatch
	var _ropes: SimMath.InstanceBatch
	var _loops: SimMath.InstanceBatch
	var _knots: SimMath.InstanceBatch

	func _init() -> void:
		id = "plains_roper"
		title = "Roper"
		like = "bike"
		mechanical = true
		gibs = "bike"
		lamps = true
		stats = {"hp": 12.0, "speed": 31.0, "accel": 20.0, "scrap": 3.0, "fragile": true, "damage": 4.0}

	func build(_ctx: BiomeContext) -> void:
		var kit := PlainsRiders.bike(BiomePlains.BONE, BiomePlains.COBALT)
		# The coil of rope on its back.
		kit.cylinder(0.6, 0.6, 0.14, 8, Vector3(0.0, 1.4, -0.5), Color("#c9a66b"), Vector3(PI * 0.5, 0.0, 0.0))
		_bikes = add_batch(kit.build(), 12)
		var strand := ModelKit.new()
		strand.box(Vector3(0.09, 0.09, 1.0), Vector3.ZERO, Color.WHITE)
		_ropes = add_batch(strand.build(), 8, true, true)
		var loop := TorusMesh.new()
		loop.inner_radius = 0.92
		loop.outer_radius = 1.0
		loop.rings = 16
		loop.ring_segments = 4
		_loops = add_batch(loop, 8, true, true)
		_knots = add_batch(PlainsRiders.glow_ball(), 8, true, true)

	func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
		e.mon_state = CLOSE
		e.mon_timer = 0.0
		e.mon_cooldown = 1.0
		e.mon_phase = 0.0
		e.mon_x = 0.0
		e.ai_side = 1.0 if randf() < 0.5 else -1.0

	func update(_dt: float, _ctx: BiomeContext) -> void:
		for i in range(ropes.size() - 1, -1, -1):
			var e := ropes[i]
			if e.life != EnemySystem.LIFE_ACTIVE or e.gone or e.mon_state != TETHERED:
				ropes.remove_at(i)

	func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
		var car := ctx.car
		var dx := e.x - car.x
		var dz := e.z - car.z
		var away := maxf(0.5, sqrt(dx * dx + dz * dz))
		var right_x := cos(car.heading)
		var right_z := -sin(car.heading)
		e.mon_timer -= dt
		e.mon_cooldown -= dt
		e.mon_phase += dt * 11.0
		match e.mon_state:
			CLOSE, WHIRL:
				if e.mon_state == CLOSE and away < 30.0:
					e.ai_side = 1.0 if dx * right_x + dz * right_z >= 0.0 else -1.0
				var ax := car.x + right_x * ABEAM * e.ai_side + car.vx * 0.4
				var az := car.z + right_z * ABEAM * e.ai_side + car.vz * 0.4
				ctx.drive_toward(e, ax, az, 1.25 if away > 22.0 else 1.0)
				if e.mon_state == CLOSE:
					if e.mon_cooldown <= 0.0 and away > THROW_NEAR and away < THROW_FAR and ropes.size() < MAX_ROPES and e.blind_timer <= 0.0 \
							and ctx.smoke.obscuration_along_ray(e.x, e.z, car.x, car.z) < SIGHT:
						e.mon_state = WHIRL
						e.mon_timer = WHIRL_SECONDS
				elif e.mon_timer <= 0.0:
					e.mon_state = CLOSE
					e.mon_cooldown = COOLDOWN
					if away > ROPE_LENGTH + 3.0 or e.blind_timer > 0.0 or ropes.size() >= MAX_ROPES \
							or ctx.smoke.obscuration_along_ray(e.x, e.z, car.x, car.z) >= SIGHT:
						ctx.dust(car.x + dx * 0.5, car.z + dz * 0.5, 1.0, 2, 1.5) # the loop falls short
					else:
						e.mon_state = TETHERED
						e.mon_timer = TETHER_SECONDS
						e.mon_x = 0.0
						e.mon_z = e.hp
						ropes.append(e)
						ctx.audio.thud(0.5)
						if ctx.once("plains_roped"):
							ctx.banner("ROPED: SPIN THE CAR TO WHIP IT OFF")
			TETHERED:
				# It hangs back and out, and the rope does the rest.
				var ax := car.x + right_x * ROPE_LENGTH * e.ai_side - sin(car.heading) * 7.0
				var az := car.z + right_z * ROPE_LENGTH * e.ai_side - cos(car.heading) * 7.0
				ctx.drive_toward(e, ax, az, 0.8)
				if away > 5.0:
					ctx.car_mods.push(dx / away * PULL, dz / away * PULL)
				if absf(car.yaw_rate) > WHIP_RATE:
					e.mon_x += dt
				else:
					e.mon_x = maxf(0.0, e.mon_x - dt * 2.0)
				if e.mon_x >= WHIP_SECONDS:
					# Whipped off its wheels: it is swung round on the end of its own rope.
					e.mon_state = FLAIL
					e.mon_timer = FLAIL_SECONDS
					e.ai_side = signf(car.yaw_rate)
					ctx.audio.crunch(0.5, ctx.loudness(e.x, e.z))
				elif e.mon_timer <= 0.0 or e.blind_timer > 0.0 or e.hp < e.mon_z - 0.01 or away > ROPE_SNAPS \
						or car.dash_state != CarBody.DASH_OFF or (ctx.nitro > 0.2 and car.speed > SNAP_SPEED):
					e.mon_state = CLOSE
					e.mon_cooldown = COOLDOWN
					ctx.dust(car.x + dx * 0.5, car.z + dz * 0.5, 1.0, 3, 2.0)
			FLAIL:
				# Round the car on the rope's end, then into the ground.
				var tx := -dz / away * e.ai_side
				var tz := dx / away * e.ai_side
				var pull := (away - ROPE_LENGTH) * 3.0
				e.vx = car.vx + tx * 26.0 - dx / away * pull
				e.vz = car.vz + tz * 26.0 - dz / away * pull
				e.heading += 9.0 * dt
				if e.mon_timer <= 0.0:
					ctx.drop_scrap(e.x, e.z, 2, (e.spec as EnemySystem.EnemySpec).scrap)
					ctx.hurt_enemy(e, e.hp + 1.0)

	func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
		var y := ctx.ground(e.x, e.z)
		var roll := 1.2 if e.mon_state == FLAIL else 0.0
		_bikes.push(e.x, y + (0.5 if e.mon_state == FLAIL else 0.0), e.z, e.heading, 0.0, roll)
		var rope := Color(1.0, 0.92, 0.72)
		if e.mon_state == WHIRL:
			var lift := y + 3.0
			_loops.push(e.x, lift, e.z, 0.0, 0.0, 0.0, 1.5, 1.5, 1.5)
			_loops.tint(rope)
			_knots.push(e.x + sin(e.mon_phase) * 1.5, lift, e.z + cos(e.mon_phase) * 1.5, 0.0, 0.0, 0.0, 0.45, 0.45, 0.45)
			_knots.tint(Color.WHITE)
		elif e.mon_state == TETHERED or e.mon_state == FLAIL:
			var car := ctx.car
			var dx := car.x - e.x
			var dz := car.z - e.z
			var length := sqrt(dx * dx + dz * dz)
			var taut := 1.0 + 0.5 * sin(time_s * 40.0) * SimMath.saturate(e.mon_x / WHIP_SECONDS)
			_ropes.push(e.x + dx * 0.5, (y + ctx.ground(car.x, car.z)) * 0.5 + 1.2, e.z + dz * 0.5, atan2(dx, dz), 0.0, 0.0, taut, taut, length)
			_ropes.tint(rope if e.mon_x <= 0.0 else Color(1.0, 0.6, 0.4))
