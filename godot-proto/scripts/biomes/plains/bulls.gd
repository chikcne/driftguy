class_name PlainsBulls
extends RefCounted

# The two bulls that fight alone (design/biomes/plains.md, sections 4.3 and
# 6): the Herd Bull, a boss from 12:00, and the Pale Bull, the nemesis.
# Both telegraph a charge down a lane and are helpless for a while after it.


# Sets an animal moving at `speed` along `heading`, as fast as `accel` allows.
static func run(e: EnemySystem.Enemy, heading: float, speed: float, accel: float, dt: float) -> void:
	e.vx = move_toward(e.vx, sin(heading) * speed, accel * dt)
	e.vz = move_toward(e.vz, cos(heading) * speed, accel * dt)


static func face(e: EnemySystem.Enemy, heading: float, rate: float, dt: float) -> void:
	e.heading += clampf(SimMath.wrap_angle(heading - e.heading), -rate * dt, rate * dt)


# --- the Herd Bull -----------------------------------------------------------
#
#   APPROACH --within reach of the car--> PAW (PAW_SECONDS) --> CHARGE --hit, or the lane run--> BLOWN (BLOWN_SECONDS) --> APPROACH
#
# PAW shows the lane; it follows the car until the last AIM_FIXED seconds.
# Every bellow (the start of PAW) spooks the herds within BELLOW_REACH.
class HerdBull:
	extends BiomeCreature

	const APPROACH := 0
	const PAW := 1
	const CHARGE := 2
	const BLOWN := 3

	const SIZE := 1.65
	const TROT := 14.0
	const HOLD := 45.0 # metres from the car it squares up at
	const HOLD_AHEAD := 60.0 # of a moving car: this far ahead of it
	const AIM_LEAD_MOST := 1.5
	const HOLD_ASIDE := 20.0 # and this far to the side
	const CATCH_UP := 12.0 # m/s faster than the car while it gets there
	const GALLOP := 46.0
	const GIVE_UP := 8.0 # seconds of chasing before it charges from wherever it is
	const PAW_SECONDS := 1.8
	const AIM_FIXED := 0.6
	const LANE := Vector2(6.0, 90.0)
	const CHARGE_SPEED := 34.0
	const BLOWN_SECONDS := 3.0
	const DAMAGE := 22.0
	const THROW := 10.0
	const BELLOW_REACH := 60.0

	var _bodies: SimMath.InstanceBatch

	func _init() -> void:
		id = "plains_herdbull"
		title = "Herd Bull"
		like = "camel"
		gibs = "camel"
		stats = {
			"hp": 1100.0, "speed": GALLOP, "accel": 18.0, "damage": 0.0, "scrap": 40.0,
			"radius": 2.5, "half_length": 2.8, "half_width": 1.3, "height": 3.8, "mass": 6.0,
			"hit_scale": 0.3, "ram_scale": 1.0, "recycles": false,
		}
		glows = [[Vector3(-0.4, 2.4, 2.4), Color(1.0, 0.75, 0.3), 0.35], [Vector3(0.4, 2.4, 2.4), Color(1.0, 0.75, 0.3), 0.35]]

	func build(_ctx: BiomeContext) -> void:
		_bodies = add_batch(PlainsAnimals.bovine(Color("#2c1c14"), Color("#1c120d"), Color("#8c2f1e"), PlainsAnimals.CREAM, Color.WHITE, SIZE, true), 6)

	func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
		e.mon_state = APPROACH
		e.mon_timer = 1.5
		e.mon_phase = 0.0
		e.mon_anim = 0.0

	func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
		var car := ctx.car
		var dx := car.x - e.x
		var dz := car.z - e.z
		var away := maxf(0.5, sqrt(dx * dx + dz * dz))
		e.mon_timer -= dt
		var stuck := e.seize_timer > 0.0 or e.net_timer > 0.0
		match e.mon_state:
			APPROACH:
				# To a point HOLD from the car on the side it is already on. A
				# moving car would leave that point behind, so then it gallops
				# for a place ahead of the car and to its own side of it, and
				# squares up there with the car coming on.
				var pace := sqrt(car.vx * car.vx + car.vz * car.vz)
				var tx := car.x - dx / away * HOLD
				var tz := car.z - dz / away * HOLD
				var ahead := true
				if pace > 12.0:
					var fx := car.vx / pace
					var fz := car.vz / pace
					var side := 1.0 if -dx * fz + dz * fx >= 0.0 else -1.0
					tx = car.x + fx * HOLD_AHEAD + fz * side * HOLD_ASIDE
					tz = car.z + fz * HOLD_AHEAD - fx * side * HOLD_ASIDE
					ahead = -dx * fx - dz * fz > 10.0
				var gap := sqrt((tx - e.x) * (tx - e.x) + (tz - e.z) * (tz - e.z))
				var heading := atan2(tx - e.x, tz - e.z)
				var want := minf(minf(maxf(TROT, pace + CATCH_UP), GALLOP), gap * 1.5)
				PlainsBulls.run(e, heading, 0.0 if stuck else want, 18.0, dt)
				PlainsBulls.face(e, heading if gap > 6.0 else atan2(dx, dz), 3.0, dt)
				var set := ahead or e.mon_timer < -GIVE_UP
				if e.mon_timer <= 0.0 and set and away < HOLD + 25.0 and away > 18.0 and not stuck:
					e.mon_state = PAW
					e.mon_timer = PAW_SECONDS
					e.mon_x = atan2(dx, dz)
					ctx.audio.bellow(ctx.loudness(e.x, e.z))
					PlainsHerds.shared().spook_near(e.x, e.z, BELLOW_REACH, ctx)
			PAW:
				PlainsBulls.run(e, e.heading, 0.0, 30.0, dt)
				if e.mon_timer > AIM_FIXED:
					# At where the car will be when the charge gets there.
					var lead := minf(AIM_LEAD_MOST, e.mon_timer + away / CHARGE_SPEED)
					e.mon_x = atan2(dx + car.vx * lead, dz + car.vz * lead)
				PlainsBulls.face(e, e.mon_x, 5.0, dt)
				if e.mon_timer <= 0.0:
					e.mon_state = CHARGE
					e.mon_timer = LANE.y / CHARGE_SPEED + 0.25
					e.heading = e.mon_x
			CHARGE:
				PlainsBulls.run(e, e.mon_x, 0.0 if stuck else CHARGE_SPEED, 70.0, dt)
				if away < (e.spec as EnemySystem.EnemySpec).radius + 2.6:
					# Hooked and thrown, out of its way.
					var side := 1.0 if dx * cos(e.mon_x) - dz * sin(e.mon_x) >= 0.0 else -1.0
					if ctx.hurt_car(DAMAGE, "herdbull", e.x, e.z, false, true):
						ctx.shove_car(cos(e.mon_x) * side, -sin(e.mon_x) * side, THROW, 2.5 * side)
						ctx.shake(0.7)
					e.mon_timer = 0.0
				if e.mon_timer <= 0.0 or stuck:
					e.mon_state = BLOWN
					e.mon_timer = BLOWN_SECONDS
			BLOWN:
				PlainsBulls.run(e, e.heading, 0.0, 16.0, dt)
				if e.mon_timer <= 0.0:
					e.mon_state = APPROACH
					e.mon_timer = 1.5
		e.mon_phase += dt * PlainsHerds._gait(sqrt(e.vx * e.vx + e.vz * e.vz))

	func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
		var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
		var stride := SimMath.saturate(speed / TROT)
		var y := ctx.ground(e.x, e.z) + absf(sin(e.mon_phase)) * 0.35 * stride
		var pitch := sin(e.mon_phase * 2.0 + 0.6) * 0.1 * stride
		var shake := e.flinch * 0.04 * sin(time_s * 55.0)
		if e.mon_state == PAW:
			pitch = 0.16 + 0.05 * sin(time_s * 22.0) # head down, pawing
			ctx.mark_lane(e.x, e.z, e.mon_x, LANE.y, LANE.x, e.mon_timer / PAW_SECONDS, Color(1.0, 0.5, 0.2, 0.5))
		elif e.mon_state == BLOWN:
			pitch = 0.1
			y -= 0.05 + 0.05 * sin(time_s * 9.0) # heaving
		_bodies.push(e.x, y, e.z, e.heading, pitch, shake, 1.0 + shake, 1.0, 1.0 + shake)


# --- the Pale Bull -----------------------------------------------------------
#
#   STALK (STALK_SECONDS) --> LINE_UP --> CHARGE --hit, or the lane run--> SKID (SKID_SECONDS) --> STALK
#   every third time round, CALL (CALL_SECONDS) comes before the STALK
#   STALK or SKID --the car slow and close--> STOMP (STOMP_SECONDS) --> STALK
#   CHARGE --into another Pale Bull--> SKID for STUN_SECONDS, both of them
#
# It takes a tenth of all damage except in SKID, and in SKID a tenth from a
# car in front of it: its flank after a charge is the only way in. Nothing
# blinds, slows, nets or shoves it. e.tier (1 for the first) shortens LINE_UP
# and quickens CHARGE; from the third copy it calls every second time round,
# and from the fourth it charges twice.
#
# Per bull: mon_state, mon_timer, mon_x (the lane's heading), mon_z (metres
# of charge run), mon_cooldown (cycles since it came), and e.data for the
# health it had last frame and what it has already struck.
class PaleBull:
	extends BiomeCreature

	const STALK := 0
	const LINE_UP := 1
	const CHARGE := 2
	const SKID := 3
	const CALL := 4
	const STOMP := 5

	const SIZE := 2.5
	const HEALTH := 62000.0
	const TIER_HEALTH := 0.35
	const HIDE := 0.1 # the share of damage that gets through it when it is closed
	const FRONT := 0.5 # cos of half the arc in front of it that stays closed in SKID

	const STALK_SECONDS := 4.0
	const TROT := 16.0
	const HOLD_AHEAD := 75.0
	const HOLD_ASIDE := 35.0
	const LINE_UP_SECONDS := 1.6
	const LINE_UP_LEAST := 1.0
	const AIM_FIXED := 0.5
	const AIM_LEAD_MOST := 1.7
	const LOST := 150.0 # further than this from where it wants to be, and unseen, it is put back ahead
	const LANE := Vector2(9.0, 170.0)
	const STOP_RING := 9.0
	const CHARGE_SPEED := 46.0
	const CHARGE_MOST := 54.0
	const CHARGE_DAMAGE := 40.0
	const CHARGE_THROW := 16.0
	const SKID_SECONDS := 2.4
	const CALL_SECONDS := 1.5
	const CALL_REACH := 120.0
	const STOMP_SECONDS := 0.9
	const STOMP_NEAR := 13.0
	const STOMP_SLOW := 10.0
	const STOMP_RING := 12.0
	const STOMP_DAMAGE := 30.0
	const STUN_SECONDS := 4.0
	const STUN_COST := 0.12
	const FLANK_COST := 0.004

	# (bull, ctx): it has called. BiomePlains brings the Night Herd.
	var on_call := Callable()

	var _bodies: SimMath.InstanceBatch
	var _fires: SimMath.InstanceBatch

	func _init() -> void:
		id = "plains_palebull"
		title = "The Pale Bull"
		like = "camel"
		gibs = "camel"
		stats = {
			"hp": HEALTH, "speed": CHARGE_MOST, "accel": 20.0, "damage": 0.0, "scrap": 0.0,
			"radius": 3.4, "half_length": 4.6, "half_width": 1.9, "height": 5.2, "mass": 14.0,
			"hit_scale": 0.2, "ram_scale": 1.0, "recycles": false,
		}

	static func tier_health(tier: int) -> float:
		return 1.0 + TIER_HEALTH * float(maxi(1, tier) - 1)

	func alive_count(ctx: BiomeContext) -> int:
		var count := 0
		for e in ctx.enemies.active:
			if (e.spec as EnemySystem.EnemySpec).driver == self:
				count += 1
		return count

	func build(_ctx: BiomeContext) -> void:
		var bone := Color("#f3ecdc")
		var mesh := PlainsAnimals.bovine(bone, Color("#cfc6b4"), Color("#fffaf0"), Color("#bfb6a2"), Color("#3a2f2a"), SIZE, true)
		# Lit from inside: it shows at midnight with no lamp on it.
		var lit := StandardMaterial3D.new()
		lit.vertex_color_use_as_albedo = true
		lit.roughness = 1.0
		lit.emission_enabled = true
		lit.emission = Color(0.36, 0.35, 0.33)
		_bodies = SimMath.InstanceBatch.new(_stage, mesh, lit, 6, false, true, "PaleBull")
		_batches.append(_bodies)
		_fires = add_batch(PlainsRiders.glow_ball(), 24, true, true)

	func on_spawn(e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
		e.mon_state = STALK
		e.mon_timer = BiomeDirector.NEMESIS_WARNING + 2.0
		e.mon_cooldown = 0.0
		e.mon_phase = 0.0
		e.mon_x = e.heading
		e.mon_z = 0.0
		e.ai_side = 1.0
		e.data = {"hp": e.hp, "struck": {}, "second": false}

	func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
		var car := ctx.car
		var spec := e.spec as EnemySystem.EnemySpec
		var state: Dictionary = e.data
		var tier := maxi(1, e.tier)
		var dx := car.x - e.x
		var dz := car.z - e.z
		var away := maxf(0.5, sqrt(dx * dx + dz * dz))
		e.ai_side = 1.0 if tier % 2 == 1 else -1.0

		# Nothing holds it.
		e.blind_timer = 0.0
		e.blind = 0.0
		e.slow_timer = 0.0
		e.net_timer = 0.0
		e.seize_timer = 0.0
		e.chill_timer = 0.0
		e.chill_buildup = 0.0
		e.pitch_timer = 0.0
		e.oil_slip = 0.0
		e.reel = 0.0
		e.spin = 0.0
		e.knock_x = 0.0
		e.knock_z = 0.0

		# Its hide: most of what hit it since the last frame is given back.
		var taken: float = float(state["hp"]) - e.hp
		if taken > 0.0:
			var open := e.mon_state == SKID and (dx * sin(e.heading) + dz * cos(e.heading)) / away < FRONT
			if not open:
				e.hp += taken * (1.0 - HIDE)
		state["hp"] = e.hp

		e.mon_timer -= dt
		match e.mon_state:
			STALK:
				var hold := ctx.point_ahead(HOLD_AHEAD, HOLD_ASIDE * e.ai_side)
				var gap := sqrt((hold.x - e.x) * (hold.x - e.x) + (hold.y - e.z) * (hold.y - e.z))
				var heading := atan2(hold.x - e.x, hold.y - e.z)
				# A trot when it is where it wants to be, a gallop to get back in front.
				if gap > LOST and not ctx.in_view(e.x, e.z, 14.0):
					# Left far behind in the dark: it comes out of the dark ahead instead.
					var out := ctx.point_ahead(HOLD_AHEAD + 50.0, HOLD_ASIDE * e.ai_side)
					if not ctx.in_view(out.x, out.y, 14.0):
						e.x = out.x
						e.z = out.y
						e.vx = 0.0
						e.vz = 0.0
						return
				var pace := minf(gap * 1.2, TROT if gap < 40.0 else maxf(TROT, car.speed + 14.0))
				PlainsBulls.run(e, heading, pace, 26.0, dt)
				PlainsBulls.face(e, heading if gap > 8.0 else atan2(dx, dz), 2.5, dt)
				if _stomps(e, away, ctx):
					return
				if e.mon_timer <= 0.0 and away > 35.0 and away < 135.0:
					e.mon_state = LINE_UP
					e.mon_timer = maxf(LINE_UP_LEAST, LINE_UP_SECONDS - 0.15 * float(tier - 1))
					e.mon_x = atan2(dx, dz)
					ctx.audio.bellow(ctx.loudness(e.x, e.z))
			LINE_UP:
				PlainsBulls.run(e, e.heading, 0.0, 40.0, dt)
				if e.mon_timer > AIM_FIXED:
					# At where the car will be when the charge gets there, if it holds its line.
					var lead := minf(AIM_LEAD_MOST, e.mon_timer + away / CHARGE_SPEED)
					e.mon_x = atan2(dx + car.vx * lead, dz + car.vz * lead)
				PlainsBulls.face(e, e.mon_x, 6.0, dt)
				if e.mon_timer <= 0.0:
					e.mon_state = CHARGE
					e.mon_z = 0.0
					e.heading = e.mon_x
					ctx.audio.monster_rumble(ctx.loudness(e.x, e.z))
			CHARGE:
				var speed := minf(CHARGE_MOST, CHARGE_SPEED + 2.0 * float(tier - 1))
				PlainsBulls.run(e, e.mon_x, speed, 110.0, dt)
				e.mon_z += sqrt(e.vx * e.vx + e.vz * e.vz) * dt
				var done := e.mon_z >= LANE.y
				if away < spec.radius + 2.8:
					var side := 1.0 if dx * cos(e.mon_x) - dz * sin(e.mon_x) >= 0.0 else -1.0
					if ctx.hurt_car(CHARGE_DAMAGE, "palebull", e.x, e.z, true, true):
						ctx.shove_car(cos(e.mon_x) * side, -sin(e.mon_x) * side, CHARGE_THROW, 5.0 * side)
						ctx.shake(1.0)
					done = true
				_trample(e, ctx)
				if done:
					_skid(e, SKID_SECONDS)
			SKID:
				# Sliding to a stop, side on: this is when it can be hurt.
				PlainsBulls.run(e, e.mon_x, 0.0, 20.0, dt)
				PlainsBulls.face(e, e.mon_x + 0.9 * e.ai_side, 1.6, dt)
				if (e.vx * e.vx + e.vz * e.vz) > 16.0 and ctx.in_view(e.x, e.z):
					ctx.dust(e.x, e.z, 3.0, 2, 3.5)
				_take_flank_hits(e, ctx)
				if _stomps(e, away, ctx):
					return
				if e.mon_timer <= 0.0:
					e.mon_cooldown += 1.0
					var cycle := int(e.mon_cooldown)
					if tier >= 4 and not bool(state["second"]):
						# The fourth and later copies come straight back.
						state["second"] = true
						e.mon_state = STALK
						e.mon_timer = 0.6
					elif cycle % (2 if tier >= 3 else 3) == 0:
						state["second"] = false
						e.mon_state = CALL
						e.mon_timer = CALL_SECONDS
						ctx.audio.bellow(1.0)
					else:
						state["second"] = false
						e.mon_state = STALK
						e.mon_timer = STALK_SECONDS
			CALL:
				PlainsBulls.run(e, e.heading, 0.0, 30.0, dt)
				PlainsBulls.face(e, atan2(dx, dz), 2.0, dt)
				if e.mon_timer <= 0.0:
					if on_call.is_valid():
						on_call.call(e, ctx)
					e.mon_state = STALK
					e.mon_timer = 1.5
			STOMP:
				PlainsBulls.run(e, e.heading, 0.0, 40.0, dt)
				if e.mon_timer <= 0.0:
					ctx.ring(e.x, e.z, STOMP_RING)
					ctx.shake(0.9)
					ctx.dust(e.x, e.z, 6.0, 12, 4.0)
					ctx.audio.thud(1.0)
					if away < STOMP_RING and ctx.hurt_car(STOMP_DAMAGE, "palebull", e.x, e.z, true, true):
						ctx.shove_car(dx / away, dz / away, 14.0, 3.0)
					e.mon_state = STALK
					e.mon_timer = 2.0
		e.mon_phase += dt * PlainsHerds._gait(sqrt(e.vx * e.vx + e.vz * e.vz)) * 0.6

	func _skid(e: EnemySystem.Enemy, seconds: float) -> void:
		e.mon_state = SKID
		e.mon_timer = seconds
		(e.data["struck"] as Dictionary).clear()

	func _stomps(e: EnemySystem.Enemy, away: float, ctx: BiomeContext) -> bool:
		if away > STOMP_NEAR or ctx.car.speed > STOMP_SLOW:
			return false
		e.mon_state = STOMP
		e.mon_timer = STOMP_SECONDS
		return true

	# What a charge does to whatever is in its lane: raiders are wrecked, and
	# another Pale Bull stops both of them dead.
	func _trample(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
		var reach := (e.spec as EnemySystem.EnemySpec).radius + 2.5
		for other in ctx.enemies.active:
			if other == e or absf(other.x - e.x) > reach + 3.0 or absf(other.z - e.z) > reach + 3.0:
				continue
			var spec := other.spec as EnemySystem.EnemySpec
			if spec.driver == self:
				if other.mon_state != SKID:
					for bull: EnemySystem.Enemy in [e, other]:
						bull.hp -= bull.max_hp * STUN_COST
						bull.data["hp"] = bull.hp
						_skid(bull, STUN_SECONDS)
					ctx.ring(e.x, e.z, 14.0)
					ctx.shake(1.0)
					ctx.audio.thud(1.0)
				continue
			if spec.driver != null and spec.driver.get("is_herd_animal") == true:
				continue
			if (other.x - e.x) * (other.x - e.x) + (other.z - e.z) * (other.z - e.z) < reach * reach:
				ctx.hurt_enemy(other, other.hp + 1.0)

	# A stampede turned into its flank while it skids costs it a little for
	# every animal that arrives at a run.
	func _take_flank_hits(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
		var struck: Dictionary = e.data["struck"]
		var reach := (e.spec as EnemySystem.EnemySpec).radius + 2.6
		for h in PlainsHerds.shared().herds:
			if h.removed or h.night or h.reals == 0 or not h.running():
				continue
			if absf(h.x - e.x) > 90.0 or absf(h.z - e.z) > 90.0:
				continue
			for i in h.n:
				var animal := h.real[i]
				if animal == null or struck.has(animal.get_instance_id()):
					continue
				if (animal.x - e.x) * (animal.x - e.x) + (animal.z - e.z) * (animal.z - e.z) < reach * reach:
					struck[animal.get_instance_id()] = true
					e.hp -= e.max_hp * FLANK_COST
					e.data["hp"] = e.hp
					e.flinch = 1.0
					ctx.dust(animal.x, animal.z, 1.5, 3, 3.0)

	func draw_one(e: EnemySystem.Enemy, time_s: float, ctx: BiomeContext) -> void:
		var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
		var stride := SimMath.saturate(speed / TROT)
		var y := ctx.ground(e.x, e.z) + absf(sin(e.mon_phase)) * 0.5 * stride
		var pitch := sin(e.mon_phase * 2.0 + 0.6) * 0.08 * stride
		var roll := e.flinch * 0.03 * sin(time_s * 50.0)
		var fire := 1.0
		match e.mon_state:
			LINE_UP:
				var total := maxf(LINE_UP_LEAST, LINE_UP_SECONDS - 0.15 * float(maxi(1, e.tier) - 1))
				var left := SimMath.saturate(e.mon_timer / total)
				pitch = 0.15 + 0.04 * sin(time_s * 24.0)
				fire = 1.6
				# The lane, in two lengths (a strip keeps to the ground better
				# when it is shorter), and the ring where the charge will stop.
				var fixed := e.mon_timer <= AIM_FIXED
				var color := Color(1.0, 0.25, 0.12, 0.6) if fixed else Color(1.0, 0.62, 0.2, 0.5)
				var fx := sin(e.mon_x)
				var fz := cos(e.mon_x)
				ctx.mark_lane(e.x, e.z, e.mon_x, LANE.y * 0.5, LANE.x, left, color)
				ctx.mark_lane(e.x + fx * LANE.y * 0.5, e.z + fz * LANE.y * 0.5, e.mon_x, LANE.y * 0.5, LANE.x, left, color)
				ctx.mark(e.x + fx * LANE.y, e.z + fz * LANE.y, STOP_RING, left, color)
			CHARGE:
				fire = 2.0
				var fx := sin(e.mon_x)
				var fz := cos(e.mon_x)
				var left := maxf(0.0, LANE.y - e.mon_z)
				ctx.mark_lane(e.x, e.z, e.mon_x, minf(left, LANE.y * 0.5), LANE.x, 0.0, Color(1.0, 0.25, 0.12, 0.5))
				ctx.mark(e.x + fx * left, e.z + fz * left, STOP_RING, 0.0, Color(1.0, 0.25, 0.12, 0.6))
			SKID:
				roll += 0.12 * e.ai_side * SimMath.saturate(speed / 20.0)
				fire = 0.5
			CALL:
				pitch = -0.22
				fire = 2.2
				var grown := 1.0 - SimMath.saturate(e.mon_timer / CALL_SECONDS)
				ctx.mark(e.x, e.z, CALL_REACH * grown, 0.0, Color(1.0, 1.0, 1.0, 0.7 * (1.0 - grown * 0.6)))
			STOMP:
				var up := sin(SimMath.saturate(1.0 - e.mon_timer / STOMP_SECONDS) * PI)
				pitch = -0.5 * up
				y += 1.2 * up
				ctx.mark(e.x, e.z, STOMP_RING, SimMath.saturate(e.mon_timer / STOMP_SECONDS), Color(1.0, 0.25, 0.12, 0.6))
		_bodies.push(e.x, y, e.z, e.heading, pitch, roll)
		# The two fires on its horns.
		var fx := sin(e.heading)
		var fz := cos(e.heading)
		for side: float in [-1.0, 1.0]:
			var hx := e.x + fx * 1.5 * SIZE + fz * 1.24 * SIZE * side
			var hz := e.z + fz * 1.5 * SIZE - fx * 1.24 * SIZE * side
			var size := fire * (1.5 + 0.35 * sin(time_s * 23.0 + side * 2.0 + e.x))
			_fires.push(hx, y + 2.5 * SIZE + size * 0.3, hz, 0.0, 0.0, 0.0, size, size * 1.5, size)
			_fires.tint(Color(1.0, 0.5, 0.14))
			_fires.push(hx, y + 2.5 * SIZE + size * 0.2, hz, 0.0, 0.0, 0.0, size * 0.5, size * 0.8, size * 0.5)
			_fires.tint(Color(1.0, 0.9, 0.5))
