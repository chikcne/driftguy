class_name LavaSmokes
extends BiomeHazard

# What heat does to the car's own things: the four smokes and oil, by the
# ground they are laid on. Brief: design/biomes/magma.md, 5.3 and 5.4.
#
#              cool rock      hot ground (g >= 0.5)      skin, lava, slag
#   Frost      as anywhere    flashes to steam           freezes a crust
#   Ember      as anywhere    burns                      burns
#   Shock      as anywhere    a jolt within 3 m of lava runs through it
#   oil        as anywhere    lights in 1.5 s            lights at once
#
# Toxic smoke's burst (a coat dealt at once when its wearer enters lava) is
# with the raiders, in Slaggers.

const HOT := 0.5 # ground heat from which any of this happens
const CRUST_RADIUS := 3.2
const CRUST_SECONDS := 6.0
const SCALD_REACH := 5.0
const FLASH_EVERY := 0.25
const EMBER_SECONDS := 2.4
const OIL_EVERY := 0.25
const OIL_LIGHTS_IN := 1.5
const OIL_PAD := 1.2
const CONDUCT_FROM := 3.0
const CONDUCT_REACH := 18.0
const CONDUCT_MOST := 6
const CONDUCT_SHARE := 0.6

var tide: LavaTide
# (x, z, damage, ctx): a jolt went into the lava here.
var on_conduct := Callable()
# (x, z): Frost smoke was laid here.
var on_frost := Callable()
# For the tools.
var crusts := 0
var flashes := 0
var arcs := 0

var _flash_wait := 0.0
var _oil_wait := 0.0
var _oil: Array[Vector3] = [] # oil that is going to light: (x, z, seconds left)


func enter(_ctx: BiomeContext) -> void:
	_oil.clear()


func on_smoke(x: float, z: float, kind: int, ctx: BiomeContext) -> void:
	tide.note_smoke(x, z, ctx)
	var mix := SmokeMixtures.by_puff_kind(kind)
	if mix == null:
		return
	if mix.mask & SmokeMixtures.BIT_COOLANT:
		_frost_laid(x, z, ctx)
	if mix.mask & SmokeMixtures.BIT_EMBER and _heat_at(x, z) >= HOT:
		tide.set_alight(x, z, EMBER_SECONDS, ctx)


# Ground heat, counting lava itself, and what is under a frost crust, as 1.
static func _heat_at(x: float, z: float) -> float:
	return 1.0 if Lava.is_molten(x, z) else Lava.heat(x, z)


func _frost_laid(x: float, z: float, ctx: BiomeContext) -> void:
	if on_frost.is_valid():
		on_frost.call(x, z)
	if Lava.is_molten(x, z) or Lava.slag_at(x, z) != null:
		var before := Lava.frost.size()
		Lava.add_frost(x, z, CRUST_RADIUS, CRUST_SECONDS)
		if Lava.frost.size() > before:
			crusts += 1
			_steam(x, z, ctx)
			if ctx.stats.steam_damage > 0.0:
				ctx.hurt_enemies(x, z, SCALD_REACH, ctx.stats.steam_damage * 0.5)
		return
	if _flash_wait <= 0.0 and Lava.heat(x, z) >= HOT:
		_flash_wait = FLASH_EVERY
		flashes += 1
		ctx.smoke.trigger_heat_at(x, z, 1.0, true)


func _steam(x: float, z: float, ctx: BiomeContext) -> void:
	if not SimMath.in_view(x, z, 5.0):
		return
	for _n in 3:
		ctx.smoke.emit(
			SmokeSystem.PUFF_MIST, x + SimMath.rand_signed(2.4), ctx.ground(x, z) + 0.5, z + SimMath.rand_signed(2.4),
			SimMath.rand_signed(1.0), randf_range(2.5, 5.0), SimMath.rand_signed(1.0), randf_range(0.7, 1.1), 2.2, randf_range(0.5, 0.9), 0.5, 0.0,
		)


func update(dt: float, ctx: BiomeContext) -> void:
	_flash_wait -= dt
	_oil_wait -= dt
	if _oil_wait <= 0.0:
		_oil_wait = OIL_EVERY
		if ctx.stats.oil_life > 0.0:
			var car := ctx.car
			var x := car.x - sin(car.heading) * CarBody.AXLE_REAR
			var z := car.z - cos(car.heading) * CarBody.AXLE_REAR
			if _heat_at(x, z) >= HOT:
				_oil.append(Vector3(x, z, 0.1 if Lava.is_molten(x, z) or Lava.slag_at(x, z) != null else OIL_LIGHTS_IN))
	for i in range(_oil.size() - 1, -1, -1):
		var spot := _oil[i]
		spot.z -= dt
		_oil[i] = spot
		if spot.z <= 0.0:
			_oil.remove_at(i)
			ctx.smoke.ignite_oil_at(spot.x, spot.y, OIL_PAD)


# Lava conducts: a raider jolted at the shore passes it on to whatever else
# is in the lava or beside it.
func on_jolt(x: float, z: float, damage: float, ctx: BiomeContext) -> void:
	if not _wet(x, z):
		return
	if on_conduct.is_valid():
		on_conduct.call(x, z, damage, ctx)
	var reached := 0
	for e in ctx.enemies.active:
		if e.life != EnemySystem.LIFE_ACTIVE or e.gone:
			continue
		var dx := e.x - x
		var dz := e.z - z
		var away := dx * dx + dz * dz
		if away < 0.25 or away > CONDUCT_REACH * CONDUCT_REACH:
			continue
		if tide._weight_of(e) != LavaTide.OF_THE_LAVA and not _wet(e.x, e.z):
			continue
		ctx.combat.spawn_bolt(Vector3(x, ctx.ground(x, z) + 0.5, z), Vector3(e.x, ctx.ground(e.x, e.z) + 0.8, e.z))
		ctx.hurt_enemy(e, damage * CONDUCT_SHARE)
		e.flinch = 1.0
		reached += 1
		arcs += 1
		if reached >= CONDUCT_MOST:
			return


# In lava, skin or slag, or within CONDUCT_FROM metres of it.
static func _wet(x: float, z: float) -> bool:
	if Lava.is_molten(x, z) or Lava.slag_at(x, z) != null:
		return true
	for n in 6:
		var a := TAU * float(n) / 6.0
		var px := x + sin(a) * CONDUCT_FROM
		var pz := z + cos(a) * CONDUCT_FROM
		if Lava.is_molten(px, pz) or Lava.slag_at(px, pz) != null:
			return true
	return false
