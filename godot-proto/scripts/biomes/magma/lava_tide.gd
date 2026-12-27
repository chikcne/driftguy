class_name LavaTide
extends BiomeHazard

# The lava as a thing that happens to the round: it sets Lava's level from the
# clock every frame, shows it (the ground shader's uniforms, thrown slag, frost
# crust), and does what lava does to the car, its tyres and the raiders.
# Lava (lava.gd) says where the lava is; this says what it does.
#
# Another biome that wants lava adds one of these to its `hazards`, sets
# `follows_clock = false` and gives Lava a pool (Lava.set_pool): the burning,
# the heat bands, the patches and the picture all come with it.
#
# Tyres (design/biomes/magma.md, 3.2). Ground heat `g` (Lava.heat) warms the
# rear tyres, soaks them faster while they slide and raises what they can
# hold. Above the car's own ceiling they are cooked: more smoke, and alight.
#
#   COOL --heat over the car's own ceiling--> COOKED --BLOW_SECONDS near the raised ceiling--> BLOWN
#   BLOWN --BLOWN_SECONDS: no smoke, little grip--> SPARED --SPARED_SECONDS--> COOL
#
# The time near the ceiling is kept in `_blow`, which drains at the same rate
# whenever the tyres are below it.

const LAVA_DAMAGE := 16.0 # health a second, whatever the clock says
const LAVA_TOP_SPEED := 0.6
const LAVA_GRIP := 0.6
const LAVA_TYRE_HEAT := 1.5
const SLAG_DAMAGE := 16.0
const SCORCH_RATE := 3.0

const GROUND_WARMTH := 0.5 # tyre heat that hot ground alone brings them to, at g = 1
const SOAK_GAIN := 0.5 # extra heat a second while sliding on it, at g = 1
const CEILING_RISE := 0.6 # how far g = 1 raises the heat ceiling
const CEILING_FALL := 0.3 # a second, once off hot ground
const COOKED_GRIP := 0.75 # rear grip at the top of the cooked range
const COLD_CAP := 1.5
const COLD_COOLING := 0.5
const BLOW_MARGIN := 0.1
const BLOW_SECONDS := 1.5
const BLOW_DAMAGE := 10.0
const BLOWN_SECONDS := 3.0
const BLOWN_GRIP := 0.6
const SPARED_SECONDS := 4.0
const WHISTLE_MARGIN := 0.25

# A surge marks each new stage of the round: a rumble, one breath at double
# height, every vent at once.
const SURGES: Array[float] = [540.0, 840.0, 1020.0, 1620.0, 1800.0]
const SURGE_SECONDS := 6.0
const SURGE_BREATH := 40.0

const TYRE_COOL := 0
const TYRE_COOKED := 1
const TYRE_BLOWN := 2
const TYRE_SPARED := 3

# What lava does to a raider, by weight.
const LIGHT := 0 # 60% of its health a second
const MEDIUM := 1 # 30%
const HEAVY := 2 # wades unharmed, and breaks through skin
const OF_THE_LAVA := 3 # nothing
const RAIDER_TICK := 0.1
const RAIDER_SPEED := 0.6
const MELT_TICK := 0.25
const MELT_SECONDS := 3.0
const BURNING_SMOKE_DPS := 9.0
const BURNING_SMOKE_SECONDS := 3.2
const MAX_BURNING := 40

# Set false for a biome whose lava does not rise: it sets Lava's pool itself.
var follows_clock := true
# Kinds by weight: {kind id: LIGHT ...}. A kind not listed goes by what it is
# a variant of (see _weight_of).
var weights := {}
# Added to the level by whoever is moving the tide: a surge, Motherlode's ebb.
var offset := 0.0
var breath_scale := 1.0
var surge := 0.0 # 0 to 1 while a surge is on: the lava brightens
# What the round has seen, for the census and the tools.
var lava_kills := 0
var blowouts := 0
var seconds_cooked := 0.0
var seconds_in_lava := 0.0
var tyre_state := TYRE_COOL
var cooked := 0.0 # 0 to 1 through the cooked range
var ground_heat := 0.0 # under the car
# Set where a War Drummer's beat keeps its pack from burning in lava.
var rally_shields := false
var immune := {} # raiders the lava cannot hurt just now: {Enemy: seconds left}

var _offset_shown := 0.0
var _ceiling_extra := 0.0
var _blow := 0.0
var _tyre_timer := 0.0
var _raider_tick := 0.0
var _burning: Array[Vector3] = [] # burning smoke: (x, z, seconds left)
var _burn_tick := 0.0
var _surge_left := 0.0
var _melt_tick := 0.0
var _scorch := 0.0
var _melting := {} # scrap on the lava, by place -> seconds it has lain there
var _material: ShaderMaterial
var _slag_discs: SimMath.InstanceBatch
var _frost_discs: SimMath.InstanceBatch
var _tyre_glow: SimMath.InstanceBatch
var _spark := 0.0
var _whistle := 0.0
var _murmur := 4.0


func build(ctx: BiomeContext) -> void:
	_material = ctx.main._look.ground_material
	Lava.material = _material
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.06
	disc.radial_segments = 20
	disc.rings = 1
	_slag_discs = add_batch(_white(disc), Lava.MAX_SLAG, true, true)
	_frost_discs = add_batch(_white(disc), Lava.MAX_FROST, true, true)
	var tyre := CylinderMesh.new()
	tyre.top_radius = 0.46
	tyre.bottom_radius = 0.46
	tyre.height = 0.34
	tyre.radial_segments = 12
	tyre.rings = 1
	_tyre_glow = add_batch(_white(tyre), 2, true, true)


# A primitive with white vertex colours, so a batch's tint is its colour.
static func _white(primitive: PrimitiveMesh) -> ArrayMesh:
	var arrays := primitive.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _reset_melting() -> void:
	_melting.clear()
	_melt_tick = 0.0


func exit(_ctx: BiomeContext) -> void:
	_reset_melting()


func enter(ctx: BiomeContext) -> void:
	_reset_melting()
	Lava.ensure()
	Lava.push_constants()
	if ctx.time < 1.0:
		Lava.slag.clear()
		Lava.frost.clear()
		lava_kills = 0
		blowouts = 0
		seconds_cooked = 0.0
		seconds_in_lava = 0.0
	tyre_state = TYRE_COOL
	_blow = 0.0
	_ceiling_extra = 0.0
	_burning.clear()
	immune.clear()
	offset = 0.0
	_offset_shown = 0.0
	_surge_left = 0.0
	surge = 0.0
	breath_scale = 1.0
	_set_level(ctx.time)


func _set_level(time_s: float) -> void:
	if follows_clock:
		Lava.set_level(Lava.keyed_level(time_s) + Lava.BREATH * breath_scale * sin(TAU * time_s / Lava.BREATH_SECONDS) + _offset_shown)
	if _material != null:
		_material.set_shader_parameter("lava_level", Lava.level)
		_material.set_shader_parameter("lava_pool", Lava.pool)
		_material.set_shader_parameter("lava_surge", surge)


func update(dt: float, ctx: BiomeContext) -> void:
	Lava.ensure()
	_offset_shown = move_toward(_offset_shown, offset, 0.35 * dt)
	if follows_clock:
		_update_surge(dt, ctx)
	_set_level(ctx.time)
	Lava.age_patches(dt)
	_update_car(dt, ctx)
	_raider_tick -= dt
	if _raider_tick <= 0.0:
		_raider_tick += RAIDER_TICK
		_update_raiders(RAIDER_TICK, ctx)
	_update_burning_smoke(dt, ctx)
	_update_patches(dt, ctx)
	_murmur -= dt
	if _murmur <= 0.0:
		_mutter(ctx)
	_melt_tick -= dt
	if _melt_tick <= 0.0:
		_melt_tick += MELT_TICK
		_melt_scrap(ctx)


# A lake is heard before it is on screen: gouts of it, and now and then a
# rumble, louder the nearer the shore.
func _mutter(ctx: BiomeContext) -> void:
	_murmur = randf_range(1.6, 4.2)
	var at := Lava.nearest_lava(ctx.car.x, ctx.car.z, 60.0)
	if not at.is_finite():
		return
	var near := 1.0 - ctx.distance_to_car(at.x, at.y) / 60.0
	if randf() < 0.3:
		ctx.audio.monster_rumble(0.08 + 0.2 * near)
	else:
		ctx.audio.monster_splat(0.05 + 0.18 * near)


var on_surge := Callable() # (), as one starts


func _update_surge(dt: float, ctx: BiomeContext) -> void:
	for n in SURGES.size():
		if ctx.time >= SURGES[n] and ctx.time < SURGES[n] + 3.0 and ctx.once("lava_surge_%d" % n):
			_surge_left = SURGE_BREATH
			ctx.banner("LAVA RISING")
			ctx.audio.monster_rumble(1.0)
			ctx.shake(0.5)
			if on_surge.is_valid():
				on_surge.call()
	if _surge_left <= 0.0:
		return
	_surge_left -= dt
	var into := SURGE_BREATH - _surge_left
	if into < SURGE_SECONDS:
		ctx.shake(0.16)
		surge = minf(1.0, surge + dt)
	else:
		surge = maxf(0.0, surge - dt * 0.12)
	breath_scale = 1.0 + smoothstep(0.0, 6.0, into) * smoothstep(0.0, 6.0, _surge_left)


# --- the car ---

func _update_car(dt: float, ctx: BiomeContext) -> void:
	var car := ctx.car
	var mods := ctx.car_mods
	var speed := car.speed
	var d := Lava.depth(car.x, car.z)
	var frost := Lava.frost_at(car.x, car.z)
	var puddle := Lava.slag_at(car.x, car.z) if frost == null else null
	var in_lava := frost == null and (d < 0.0 or (d < Lava.SKIN_DEPTH and speed < Lava.SKIN_HOLD_SPEED))
	if in_lava:
		seconds_in_lava += dt
		ctx.burn_car(LAVA_DAMAGE * dt, "lava", true)
		mods.scale_top_speed(LAVA_TOP_SPEED)
		mods.scale_grip(LAVA_GRIP)
		mods.heat_tyres(LAVA_TYRE_HEAT)
		_splash(car.x, car.z, car.vx, car.vz, dt * 22.0, ctx)
	elif puddle != null:
		ctx.burn_car(SLAG_DAMAGE * dt, puddle.tag, true)
		mods.heat_tyres(LAVA_TYRE_HEAT)
	elif frost == null and d < Lava.SKIN_DEPTH and speed > 1.0:
		# Skin holding under a fast car: sparks, and a flare as it nears letting go.
		var close := 1.0 - SimMath.saturate((speed - Lava.SKIN_HOLD_SPEED) / 4.0)
		_splash(car.x, car.z, car.vx, car.vz, dt * (5.0 + 16.0 * close), ctx)

	if in_lava or puddle != null:
		ground_heat = 1.0
	elif frost != null:
		ground_heat = 0.3
	else:
		ground_heat = Lava.ground_heat(car.x, car.z)
	var g := ground_heat
	var chill := 0.0 if g > 0.0 else Lava.cold(car.x, car.z)
	var own := DevTuning.tyre_max_heat * car.tyre_heat_capacity
	_ceiling_extra = maxf(CEILING_RISE * g, _ceiling_extra - CEILING_FALL * dt)
	var ceiling := own + _ceiling_extra
	if chill > 0.5 and _ceiling_extra <= 0.0:
		ceiling = minf(own, COLD_CAP)
		mods.cool_tyres(COLD_COOLING)
	mods.scale_heat_ceiling(ceiling / own)
	if g > 0.0:
		if car.rear_tyre_heat < GROUND_WARMTH * g:
			mods.heat_tyres((GROUND_WARMTH * g - car.rear_tyre_heat) * 2.0 + 0.05)
		mods.heat_tyres(SOAK_GAIN * g * car.slide_intensity())

	if _scorch > 0.0:
		var share := minf(_scorch, SCORCH_RATE * dt)
		_scorch -= share
		mods.heat_tyres(SCORCH_RATE * share / maxf(0.0001, SCORCH_RATE * dt))

	var heat := car.rear_tyre_heat
	cooked = SimMath.saturate((heat - own) / CEILING_RISE)
	_tyre_timer -= dt
	match tyre_state:
		TYRE_COOL, TYRE_COOKED:
			tyre_state = TYRE_COOKED if cooked > 0.0 else TYRE_COOL
			if cooked > 0.0:
				seconds_cooked += dt
				mods.scale_rear_grip(lerpf(1.0, COOKED_GRIP, cooked))
			var near := heat >= ceiling - BLOW_MARGIN and _ceiling_extra > 0.05
			_blow = clampf(_blow + (dt if near else -dt), 0.0, BLOW_SECONDS)
			if cooked > 0.0 and heat >= ceiling - WHISTLE_MARGIN:
				_whistle -= dt
				if _whistle <= 0.0:
					_whistle = lerpf(0.34, 0.12, _blow / BLOW_SECONDS)
					ctx.audio.train_shell_whistle(0.35 + 0.4 * _blow / BLOW_SECONDS)
			if _blow >= BLOW_SECONDS:
				_blow_out(ctx)
		TYRE_BLOWN:
			mods.block_smoke()
			mods.scale_rear_grip(BLOWN_GRIP)
			_flame(car, dt, ctx)
			if _tyre_timer <= 0.0:
				tyre_state = TYRE_SPARED
				_tyre_timer = SPARED_SECONDS
				if heat > 1.0:
					car.cool_tyres(1.0 - 1.0 / heat)
		TYRE_SPARED:
			if _tyre_timer <= 0.0:
				tyre_state = TYRE_COOL


# Heat straight into the rear tyres from something burning that they touched,
# past the car's own ceiling if it comes to that.
func scorch(amount: float) -> void:
	_scorch = minf(0.8, _scorch + amount)
	_ceiling_extra = minf(CEILING_RISE, maxf(_ceiling_extra, amount))


func _blow_out(ctx: BiomeContext) -> void:
	blowouts += 1
	tyre_state = TYRE_BLOWN
	_tyre_timer = BLOWN_SECONDS
	_blow = 0.0
	ctx.main._hp -= BLOW_DAMAGE
	ctx.director.note_damage("blowout", BLOW_DAMAGE)
	ctx.hud.flash_damage()
	ctx.shake(0.6)
	ctx.audio.explosion(0.5, 1.0)
	var car := ctx.car
	ctx.gibs.sparks(car.x, ctx.ground(car.x, car.z) + 0.5, car.z, 18, 14.0, car.vx * 0.4, car.vz * 0.4)
	ctx.banner("TYRES BLOWN")


func _flame(car: CarBody, dt: float, ctx: BiomeContext) -> void:
	_spark += dt * 26.0
	while _spark >= 1.0:
		_spark -= 1.0
		var back := CarBody.AXLE_REAR
		var side := SimMath.rand_signed(CarBody.HALF_TRACK)
		var x := car.x - sin(car.heading) * back + cos(car.heading) * side
		var z := car.z - cos(car.heading) * back - sin(car.heading) * side
		ctx.smoke.emit(
			SmokeSystem.PUFF_FIRE if randf() < 0.75 else SmokeSystem.PUFF_SOOT,
			x, ctx.ground(x, z) + 0.3, z, car.vx * 0.3, randf_range(1.0, 2.4), car.vz * 0.3,
			randf_range(0.4, 0.7), 1.2, randf_range(0.35, 0.6), 0.85, 2.0,
		)


# Sparks and gouts of fire thrown up by something moving through lava or skin.
func _splash(x: float, z: float, vx: float, vz: float, amount: float, ctx: BiomeContext) -> void:
	if not SimMath.in_view(x, z, 6.0):
		return
	_spark += amount
	while _spark >= 1.0:
		_spark -= 1.0
		var px := x + SimMath.rand_signed(1.3)
		var pz := z + SimMath.rand_signed(1.3)
		if randf() < 0.5:
			ctx.gibs.sparks(px, ctx.ground(px, pz) + 0.3, pz, 2, 9.0, vx * 0.5, vz * 0.5)
		else:
			ctx.smoke.emit(
				SmokeSystem.PUFF_FIRE, px, ctx.ground(px, pz) + 0.3, pz,
				vx * 0.35 + SimMath.rand_signed(1.0), randf_range(1.2, 3.0), vz * 0.35 + SimMath.rand_signed(1.0),
				randf_range(0.5, 0.9), 1.4, randf_range(0.3, 0.55), 0.9, 2.2,
			)


# Tyre smoke laid while the tyres are cooked is alight: for as long as a puff
# lasts, raiders in it burn.
func note_smoke(x: float, z: float, ctx: BiomeContext) -> void:
	if cooked <= 0.0 or tyre_state == TYRE_BLOWN:
		return
	set_alight(x, z, BURNING_SMOKE_SECONDS, ctx)


# Marks the smoke round a point as burning for `seconds`.
func set_alight(x: float, z: float, seconds: float, ctx: BiomeContext) -> void:
	if not _burning.is_empty():
		var last := _burning[_burning.size() - 1]
		if (last.x - x) * (last.x - x) + (last.y - z) * (last.y - z) < 6.0:
			_burning[_burning.size() - 1] = Vector3(last.x, last.y, seconds)
			return
	if _burning.size() >= MAX_BURNING:
		_burning.pop_front()
	_burning.append(Vector3(x, z, seconds))
	if randf() < 0.5:
		ctx.smoke.emit(SmokeSystem.PUFF_FIRE, x, ctx.ground(x, z) + 0.6, z, SimMath.rand_signed(1.0), randf_range(1.0, 2.2), SimMath.rand_signed(1.0), 0.8, 1.5, 0.6, 0.8, 2.0)


func _update_burning_smoke(dt: float, ctx: BiomeContext) -> void:
	for i in range(_burning.size() - 1, -1, -1):
		var at := _burning[i]
		at.z -= dt
		if at.z <= 0.0:
			_burning.remove_at(i)
		else:
			_burning[i] = at
	_burn_tick -= dt
	if _burn_tick > 0.0 or _burning.is_empty():
		return
	_burn_tick = 0.3
	for at in _burning:
		# Only where there is still smoke to burn.
		if ctx.smoke.sample_density(at.x, at.y) < 0.15:
			continue
		ctx.enemies.ignite_area(at.x, at.y, 3.4, 1.0)
		ctx.hurt_enemies(at.x, at.y, 3.4, BURNING_SMOKE_DPS * 0.3 * ctx.hp_scale)
		# Tongues of flame out of the top of it, so it cannot be taken for plain smoke.
		if SimMath.in_view(at.x, at.y, 4.0):
			for _n in 3:
				var x := at.x + SimMath.rand_signed(3.0)
				var z := at.y + SimMath.rand_signed(2.6)
				ctx.smoke.emit(
					SmokeSystem.PUFF_FIRE, x, ctx.ground(x, z) + randf_range(3.4, 6.4), z,
					SimMath.rand_signed(0.8), randf_range(2.5, 5.0), SimMath.rand_signed(0.8), randf_range(1.1, 1.8), 1.3, randf_range(0.4, 0.7), 0.95, 2.0,
				)


# --- raiders ---

func _weight_of(e: EnemySystem.Enemy) -> int:
	var spec := e.spec as EnemySystem.EnemySpec
	var listed: Variant = weights.get(spec.id)
	if listed != null:
		return listed
	if spec.driver != null or spec.monster:
		listed = OF_THE_LAVA if spec.kind != "camel" else MEDIUM
	else:
		match spec.kind:
			"bike", "pod":
				listed = LIGHT
			"buggy", "interceptor", "bomber":
				listed = MEDIUM
			_:
				listed = HEAVY
	weights[spec.id] = listed
	return listed


func _update_raiders(dt: float, ctx: BiomeContext) -> void:
	for e: EnemySystem.Enemy in immune.keys():
		immune[e] -= dt
		if immune[e] <= 0.0 or e.life != EnemySystem.LIFE_ACTIVE:
			immune.erase(e)
	var active := ctx.enemies.active
	for i in Lava.raider_candidates(active):
		var e := active[i]
		if e.life != EnemySystem.LIFE_ACTIVE or e.gone:
			continue
		var weight := _weight_of(e)
		if weight == OF_THE_LAVA:
			continue
		var speed := sqrt(e.vx * e.vx + e.vz * e.vz)
		if not Lava.burns(e.x, e.z, speed, weight == HEAVY):
			continue
		var rallied := rally_shields and e.rally_timer > 0.0
		if rallied:
			e.burn_timer = 0.0
		if weight == HEAVY or rallied or immune.has(e):
			# Wading, behind a bow wave.
			_slow(e, speed)
			_splash(e.x + sin(e.heading) * 2.0, e.z + cos(e.heading) * 2.0, e.vx, e.vz, 1.5, ctx)
			continue
		_slow(e, speed)
		var cost := e.max_hp * (0.6 if weight == LIGHT else 0.3) * dt
		raider_in_lava(e, ctx)
		if e.hp <= cost and e.tier == 0 and not e.shield:
			# It sinks: no wreck, and nothing to collect.
			lava_kills += 1
			if SimMath.in_view(e.x, e.z, 6.0):
				_splash(e.x, e.z, e.vx, e.vz, 8.0, ctx)
				ctx.audio.monster_splat(ctx.loudness(e.x, e.z) * 0.7)
			ctx.dismiss(e)
			continue
		ctx.hurt_enemy(e, cost)
		ctx.enemies.ignite_enemy(e, EnemySystem.BURN_LINGER)
		_splash(e.x, e.z, e.vx, e.vz, 1.2, ctx)


# Called for every raider the lava is hurting, ten times a second: the biome
# can hang a habit on it (a bomber that heat primes, a coat of toxin).
var on_raider_in_lava := Callable()


func raider_in_lava(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
	if on_raider_in_lava.is_valid():
		on_raider_in_lava.call(e, ctx)


static func _slow(e: EnemySystem.Enemy, speed: float) -> void:
	var cap: float = (e.spec as EnemySystem.EnemySpec).speed * RAIDER_SPEED
	if speed > cap and speed > 0.1:
		var keep := lerpf(1.0, cap / speed, 0.5)
		e.vx *= keep
		e.vz *= keep


# --- thrown slag and frost crust ---

func _update_patches(dt: float, ctx: BiomeContext) -> void:
	for patch in Lava.slag:
		if not SimMath.in_view(patch.x, patch.z, patch.radius + 3.0):
			continue
		if randf() < dt * 1.6 * patch.radius:
			var a := randf() * TAU
			var r := sqrt(randf()) * patch.radius
			var px := patch.x + sin(a) * r
			var pz := patch.z + cos(a) * r
			ctx.smoke.emit(
				SmokeSystem.PUFF_FIRE if randf() < 0.7 else SmokeSystem.PUFF_SOOT,
				px, ctx.ground(px, pz) + 0.3, pz, SimMath.rand_signed(0.6), randf_range(0.8, 2.0), SimMath.rand_signed(0.6),
				randf_range(0.45, 0.8), 1.2, randf_range(0.4, 0.7), 0.8, 2.0,
			)


# Scrap that comes to rest on open lava melts in MELT_SECONDS, smoking.
func _melt_scrap(ctx: BiomeContext) -> void:
	var still := {}
	# Filtering preserves slot order. Descending removals only swap in a
	# piece we have already visited, never a pending slot on the dry side.
	var drops := Lava.drop_candidates(ctx.combat.live_drops_near(ctx.car.x, ctx.car.z, 90.0))
	for i in range(drops.size() - 3, -1, -3):
		_melt_drop(ctx, Vector2(drops[i], drops[i + 1]), still, int(drops[i + 2]))
	_melting = still


func _melt_drop(ctx: BiomeContext, at: Vector2, still: Dictionary, index: int) -> void:
	if not Lava.is_open(at.x, at.y) or Lava.frost_at(at.x, at.y) != null:
		return
	var key := Vector2i((at * 10.0).round())
	var spent: float = _melting.get(key, 0.0) + MELT_TICK
	if spent >= MELT_SECONDS:
		ctx.combat.take_drop(index)
		if SimMath.in_view(at.x, at.y, 3.0):
			_splash(at.x, at.y, 0.0, 0.0, 3.0, ctx)
		return
	still[key] = spent
	if SimMath.in_view(at.x, at.y, 3.0):
		ctx.smoke.emit(SmokeSystem.PUFF_SOOT, at.x, ctx.ground(at.x, at.y) + 0.5, at.y, 0.0, 1.6, 0.0, 0.5, 1.0, 0.8, 0.6, 1.0)


func draw(time_s: float, ctx: BiomeContext) -> void:
	for patch in Lava.slag:
		if not SimMath.in_view(patch.x, patch.z, patch.radius + 2.0):
			continue
		var slope := DesertTerrain.sample_slope(patch.x, patch.z, 0.0, patch.radius, patch.radius)
		var grown := SimMath.saturate((patch.span - patch.life) / 0.25) * SimMath.saturate(patch.life / 0.5)
		var flicker := 0.85 + 0.15 * sin(time_s * 9.0 + patch.x)
		_slag_discs.push(patch.x, slope.x + 0.14, patch.z, 0.0, slope.y, slope.z, patch.radius * grown, 1.0, patch.radius * grown)
		_slag_discs.tint(Color(2.4 * flicker, 0.7 * flicker, 0.08))
	for patch in Lava.frost:
		if not SimMath.in_view(patch.x, patch.z, patch.radius + 2.0):
			continue
		var slope := DesertTerrain.sample_slope(patch.x, patch.z, 0.0, patch.radius, patch.radius)
		# The seams flash orange for the last second and a half.
		var going := patch.life < 1.5 and sin(time_s * 22.0) > 0.0
		_frost_discs.push(patch.x, slope.x + 0.16, patch.z, 0.0, slope.y, slope.z, patch.radius, 1.0, patch.radius)
		_frost_discs.tint(Color(1.6, 0.6, 0.2) if going else Color(0.62, 0.74, 0.82))
	# The rear tyres glow orange, then white, as they cook.
	var car := ctx.car
	var warm := SimMath.saturate((car.rear_tyre_heat - 1.2) / maxf(0.1, DevTuning.tyre_max_heat * car.tyre_heat_capacity - 1.2)) * 0.5 + cooked
	if warm > 0.05 and tyre_state != TYRE_BLOWN:
		var glow := Color(1.2, 0.35, 0.05).lerp(Color(3.0, 2.6, 2.0), SimMath.saturate(warm - 0.5))
		if cooked > 0.0 and _blow > 0.0 and sin(time_s * 30.0) > 0.0:
			glow = Color(3.4, 3.2, 3.0)
		var fx := sin(car.heading)
		var fz := cos(car.heading)
		for side: float in [-1.0, 1.0]:
			var across := side * (CarBody.HALF_TRACK + 0.06)
			var x := car.x - fx * CarBody.AXLE_REAR + fz * across
			var z := car.z - fz * CarBody.AXLE_REAR - fx * across
			_tyre_glow.push(x, ctx.ground(x, z) + 0.42, z, car.heading, 0.0, PI * 0.5, 1.0, 1.0, 1.0)
			_tyre_glow.tint(Color(glow.r, glow.g, glow.b) * SimMath.saturate(warm * 1.6))
