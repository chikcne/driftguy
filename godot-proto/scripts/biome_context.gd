class_name BiomeContext
extends RefCounted

# What a biome's own code is handed to reach the game with: Biome.enter(),
# update(), exit() and show_clock(), every BiomeHazard and BiomeCreature
# hook, and a variant's "think". BiomeDirector owns the one instance and
# refreshes it every frame.

var main: Node # main.gd, for what is not wrapped below
var car: CarBody
var enemies: EnemySystem
var spawner: EnemySystem.Spawner
var world: World
var combat: Combat
var effects: Effects
var audio: GameAudio
var smoke: SmokeSystem
var gibs: GibSystem
var hud: GameHud
var director: BiomeDirector

var biome: Biome # the biome the car is in
var time := 0.0 # the round clock, in seconds
var midnight := 0.0 # the same as a share of the 30 minutes to midnight, 0 to 1
var dt := 0.0 # this frame's step
var hp_scale := 1.0 # what enemy health is multiplied by now (the clock and the biome's baseline)
var damage_scale := 1.0 # and what their damage is multiplied by
var stats: Upgrades.Stats # the car's build
var car_mods: CarMods # what to ask of the car this frame: grip, top speed, pushes, tyre heat
var camera_back := 1.0 # how far back the camera stands, against the usual: for a boss too big for it
var camera_lean := Vector2.ZERO # metres east and north of the car it looks, to keep such a boss in view
var nitro := 0.0 # how hard the car is burning nitrous, 0 to 1


# --- the car ---

# Takes `damage` off the car, with the flash, shake and crunch of a hit.
# `tag` says what did it ("rockfall", "geyser"): BiomeDirector.damage_by_tag
# keeps the round's total for each. Like everything that hurts the car it
# grows with the clock and the biome's baseline unless `fixed`. Returns
# whether it landed: a hit is ignored for half a second after the last one.
func hurt_car(damage: float, tag: String = "hazard", x: float = NAN, z: float = NAN, fixed: bool = false, heavy: bool = false) -> bool:
	var dealt := damage if fixed else damage * damage_scale
	if not main._damage_player(dealt):
		return false
	director.note_damage(tag, dealt)
	var hx := car.x if is_nan(x) else x
	var hz := car.z if is_nan(z) else z
	main._shake = maxf(main._shake, 0.8 if heavy else 0.35)
	gibs.sparks(hx, ground(hx, hz) + 0.8, hz, 12 if heavy else 6, 16.0, car.vx * 0.4, car.vz * 0.4)
	audio.crunch(0.9 if heavy else 0.6, 1.0)
	main._haptic(240 if heavy else 120)
	return true


# Continuous damage: heat, acid, a fire the car is standing in. Pass what
# this frame costs (a rate times ctx.dt). It neither waits for nor starts
# the half second of safety after a hit, so it cannot be dodged by being hit
# and does not shield the car from the next ram. It grows with the clock
# unless `fixed`.
func burn_car(damage: float, tag: String = "hazard", fixed: bool = false) -> void:
	if damage <= 0.0:
		return
	var dealt := damage if fixed else damage * damage_scale
	main._hp -= dealt
	director.note_damage(tag, dealt)
	director.note_burn()


# Bogs the car down for this frame: mud, a herd it is wading through. `drag`
# is the share of its speed it would lose in a second; call it every frame
# the car is in the thing. It never drags the car below `floor_speed`.
func slow_car(drag: float, floor_speed: float = 4.0) -> void:
	var speed := sqrt(car.vx * car.vx + car.vz * car.vz)
	if speed <= floor_speed:
		return
	var keep := maxf(floor_speed / speed, exp(-drag * dt))
	car.vx *= keep
	car.vz *= keep


# Throws the car: `speed` metres a second along (dx, dz), which need not be
# a unit vector, and `spin` radians a second of yaw.
func shove_car(dx: float, dz: float, speed: float, spin: float = 0.0) -> void:
	var length := sqrt(dx * dx + dz * dz)
	if length > 0.001:
		car.vx += dx / length * speed
		car.vz += dz / length * speed
	car.yaw_rate += spin


func distance_to_car(x: float, z: float) -> float:
	return sqrt((x - car.x) * (x - car.x) + (z - car.z) * (z - car.z))


# A point `forward` metres along the way the car is travelling and `side`
# metres to its right: where to put something for it to meet.
func point_ahead(forward: float, side: float = 0.0) -> Vector2:
	return spawner.point_ahead(car, forward, side)


# --- enemies ---

# Spawns one enemy of any kind at a point. `facing` is a sim heading; left
# out, it faces the car. Null when the biome's cap is full and no field
# raider could be sent off to make room. `options`:
#   "hp_scale"  the health scale, in place of the clock's: 1.0 is the kind's
#               own health whatever the time
#   "no_scrap"  it drops nothing
#   "keep"      it is never brought round again when left behind
#   "always"    it comes even when the field is full: for a nemesis
func spawn(kind: String, x: float, z: float, facing: float = NAN, options: Dictionary = {}) -> EnemySystem.Enemy:
	if not spawner.make_room(enemies, car, 1, biome.alive_cap, bool(options.get("always", false))):
		return null
	var heading := atan2(car.x - x, car.z - z) if is_nan(facing) else facing
	var health := float(options.get("hp_scale", hp_scale))
	var e: EnemySystem.Enemy
	if (enemies.specs[kind] as EnemySystem.EnemySpec).anchored:
		e = enemies.monsters.spawn_burrowed(kind, x, z, health)
	else:
		e = enemies.spawn(kind, x, z, health, heading)
	_apply_options(e, options)
	return e


# Spawns one where a wave would put it: off screen, ahead of the car or
# beside it, or wherever `options["role"]` says ("ahead", "path", "side",
# "behind"). The other options are spawn()'s.
func spawn_offscreen(kind: String, options: Dictionary = {}) -> EnemySystem.Enemy:
	var e := spawner._spawn_at(enemies, kind, car, spawner._pick_bearing(), float(options.get("hp_scale", hp_scale)), -1.0, options.get("role", ""), bool(options.get("always", false)))
	_apply_options(e, options)
	return e


static func _apply_options(e: EnemySystem.Enemy, options: Dictionary) -> void:
	if e == null:
		return
	e.no_scrap = bool(options.get("no_scrap", false))
	e.keep = bool(options.get("keep", false))


# How many are alive of everything that counts against the biome's cap.
func alive() -> int:
	return EnemySystem.Spawner.alive(enemies)


# Holds the waves, quotas and events (a sealed boss fight), or lets them go
# again. Warnings already counting down still release, the nemesis schedule
# runs on, and what the biome spawns itself is its own affair.
func suspend_spawns(on: bool) -> void:
	spawner.suspend(on, time)


# While set the enemy takes no damage: whatever a frame takes off it is
# given back before the dead are counted. Hits still stagger and shove it.
func shield(e: EnemySystem.Enemy, on: bool) -> void:
	if on and not e.shield:
		e.shield_hp = e.hp
		director.note_shielded(e)
	e.shield = on


# True once per round for each `key`: for a thing scripted to happen once,
# at a time (ctx.time) or a place (distance_to_car()).
func once(key: String) -> bool:
	return director.once(key)


# Puts a warning on the HUD and releases `size` of `kind` when its countdown
# is spent, from ahead of the car or beside it. `icon` is a ThreatArt emblem.
func warn_of_pack(icon: String, seconds: float, kind: String, size: int, spread: float = 0.2, big: bool = false) -> EnemySystem.Threat:
	return spawner.announce(icon, seconds, kind, size, car, NAN, {"spread": spread, "big": big})


# Puts a warning about a place on the HUD for `seconds`, pointing at it.
func warn_of_place(icon: String, seconds: float, x: float, z: float, big: bool = false) -> EnemySystem.Threat:
	return spawner.warn_of_place(icon, seconds, x, z, car, big)


# Drives an enemy at a point the way a raider drives: turning at its turn
# rate, round scenery, slowed and blinded by smoke. For BiomeCreature.steer().
func drive_toward(e: EnemySystem.Enemy, x: float, z: float, speed_scale: float = 1.0) -> void:
	enemies.drive_toward(e, dt, x, z, stats, world, speed_scale)


# Takes an enemy out of the game without a kill: it has run off, sunk, or
# done what it came for. No scrap, no wreck. Safe from inside steer().
func dismiss(e: EnemySystem.Enemy) -> void:
	e.gone = true
	director.note_dismissed()


func hurt_enemy(e: EnemySystem.Enemy, damage: float) -> void:
	enemies.hurt(e, damage)


func hurt_enemies(x: float, z: float, radius: float, damage: float) -> void:
	enemies.hurt_area(x, z, radius, damage)


# --- the world ---

func ground(x: float, z: float) -> float:
	return DesertTerrain.ground_height(x, z)


func in_view(x: float, z: float, pad: float = 6.0) -> bool:
	return SimMath.in_view(x, z, pad)


# A ring on the ground the size of what is about to land there, with a
# second closing in on it. `left` runs from 1 (just announced) to 0 (now).
# Call it from draw(), every frame the warning shows.
func mark(x: float, z: float, radius: float, left: float, color: Color) -> void:
	director.mark(x, z, radius, left, color)


# A strip on the ground from (x, z), `length` metres along `heading` and
# `width` across, filling from its near end as `left` runs from 1 to 0: a
# charge, a sweep, a line of fire. From draw(), every frame it shows.
func mark_lane(x: float, z: float, heading: float, length: float, width: float, left: float, color: Color) -> void:
	director.mark_lane(x, z, heading, length, width, left, color)


# A flat disc of colour on the ground, as opaque as the colour's alpha.
# From draw(), every frame it shows.
func mark_patch(x: float, z: float, radius: float, color: Color) -> void:
	director.mark_patch(x, z, radius, color)


# Sets a patch of ground alight for `seconds`. It costs a car standing in
# it `damage_per_second` (continuous, and growing with the clock), sets
# raiders that cross it alight and ignites smoke that can burn.
func ground_fire(x: float, z: float, radius: float, seconds: float, damage_per_second: float = 0.0, tag: String = "fire") -> void:
	director.add_fire(x, z, radius, seconds, damage_per_second, tag)


# --- the HUD ---

# One line across the top of the screen for a few seconds.
func banner(text: String) -> void:
	main._run_menus.announce(text)


# A boss's name and health across the top of the screen, with a second
# gauge under it when `second` is 0 or more, and a notch at each share in
# `notches` (where its phases end). Call it every frame it shows.
# A nemesis or final boss the framework sent is shown without asking; this
# is for anything else, and overrides it.
func boss_bar(title: String, share: float, second: float = -1.0, notches: PackedFloat32Array = PackedFloat32Array()) -> void:
	director.boss_bar(title, share, second, notches)


# An explosion: the fireball, the bang, the shove, and `damage` to every
# enemy in `radius`. It does not hurt the car; hurt_car() does.
func blast(x: float, z: float, radius: float, damage: float) -> void:
	main._detonate(x, z, radius, damage)


func ring(x: float, z: float, radius: float) -> void:
	effects.spawn_ring(x, z, radius)


func shake(amount: float) -> void:
	main._shake = maxf(main._shake, amount)


# `count` puffs of dust kicked up around a point.
func dust(x: float, z: float, spread: float = 1.0, count: int = 4, lift: float = 2.5) -> void:
	if not SimMath.in_view(x, z, 8.0):
		return
	for _i in count:
		var px := x + SimMath.rand_signed(spread)
		var pz := z + SimMath.rand_signed(spread)
		smoke.emit(
			SmokeSystem.PUFF_DUST,
			px, DesertTerrain.ground_height(px, pz) + 0.3, pz,
			SimMath.rand_signed(1.2), randf_range(lift * 0.6, lift * 1.4), SimMath.rand_signed(1.2),
			randf_range(0.6, 1.0), 1.3, randf_range(0.6, 1.1), 0.6, 0.2,
		)


# Scrap on the ground at a point, `total` in all, in `pieces` pickups.
func drop_scrap(x: float, z: float, pieces: int, total: float) -> void:
	if total > 0.0 and pieces > 0:
		combat.drop_pickup("scrap", x, z, pieces, total * DevTuning.enemy_scrap_scale / float(pieces))


# How loud something at a point is to the player, 0 to 1, for GameAudio calls.
func loudness(x: float, z: float) -> float:
	return main._loudness_at(x, z)
