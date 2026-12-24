class_name PlainsAnimals
extends RefCounted

# The three animals a herd is made of (design/biomes/plains.md, section 4.1):
# the rustback buffalo, its bull, and the black bull of the Night Herd. Each is
# an ordinary enemy kind, steered and drawn by PlainsHerds; the Buffalo is the
# one that hosts it, so the herds run in whatever biome an animal is spawned.

const UMBER := Color("#40291b")
const UMBER_DARK := Color("#2a1b13")
const RUST := Color("#a5412a")
const CREAM := Color("#eadfc2")
const HORN := Color("#e6dcc4")
const NIGHT := Color("#17141a")
const NIGHT_SHAG := Color("#2a2430")
const NIGHT_HORN := Color("#6c6470")

const STATS := {
	"hp": 260.0, "speed": 24.0, "accel": 9.0, "turn": 2.0, "damage": 0.0, "scrap": 4.0,
	"radius": 1.5, "half_length": 1.7, "half_width": 0.8, "height": 2.3, "mass": 3.0,
	"hit_scale": 0.5, "ram_scale": 0.5, "recycles": false, "fragile": false,
	"front_armor": 0.0, "side_armor": 0.0, "rear_armor": 0.0, "front_bonus": 0.0, "side_bonus": 0.0, "rear_bonus": 0.0,
}
const BULL_SIZE := 1.25


# One animal, standing on y = 0 and facing +Z, about 3.6 m long at `size` 1.
# From the fixed camera it is read by its back: the pale stripe down the
# spine, the red hump and the horns.
static func bovine(coat: Color, legs: Color, shag: Color, stripe: Color, horn: Color, size: float, wide_horns: bool) -> ArrayMesh:
	var kit := ModelKit.new()
	var s := size
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.34, 1.0, 0.38) * s, Vector3(0.48 * side, 0.5, 0.62) * s, legs)
		kit.box(Vector3(0.34, 1.0, 0.38) * s, Vector3(0.48 * side, 0.5, -1.2) * s, legs)
	kit.box(Vector3(1.45, 1.1, 2.5) * s, Vector3(0.0, 1.45, -0.35) * s, coat)
	kit.blob(0.82 * s, Vector3(0.0, 1.95, 0.45) * s, shag, Vector3(0.98, 0.8, 1.15), 0.18, 7, 1)
	kit.box(Vector3(0.82, 0.8, 0.85) * s, Vector3(0.0, 1.38, 1.38) * s, legs)
	kit.box(Vector3(0.56, 0.44, 0.36) * s, Vector3(0.0, 1.12, 1.9) * s, coat)
	kit.box(Vector3(0.34, 0.1, 1.9) * s, Vector3(0.0, 2.03, -0.75) * s, stripe)
	kit.box(Vector3(0.13, 0.85, 0.13) * s, Vector3(0.0, 1.5, -1.66) * s, legs)
	for side: float in [-1.0, 1.0]:
		if wide_horns:
			kit.box(Vector3(0.95, 0.2, 0.2) * s, Vector3(0.82 * side, 1.86, 1.42) * s, horn)
			kit.box(Vector3(0.2, 0.6, 0.2) * s, Vector3(1.24 * side, 2.12, 1.5) * s, horn)
		else:
			kit.box(Vector3(0.5, 0.15, 0.15) * s, Vector3(0.6 * side, 1.84, 1.42) * s, horn)
	return kit.build()


# What all three have in common: every one of them belongs to PlainsHerds.
class Animal:
	extends BiomeCreature

	var is_herd_animal := true # PlainsHerds: never trampled by its own kind
	var herds: PlainsHerds

	func _init() -> void:
		like = "camel"
		gibs = "camel"
		herds = PlainsHerds.shared()

	func build(ctx: BiomeContext) -> void:
		PlainsHerds.shared(ctx)

	func steer(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
		herds.steer(e, dt, ctx)

	func draw_one(e: EnemySystem.Enemy, time_s: float, _ctx: BiomeContext) -> void:
		herds.draw_one(e, time_s)

	func on_killed(e: EnemySystem.Enemy, ctx: BiomeContext) -> void:
		herds.animal_killed(e, ctx)


class Buffalo:
	extends Animal

	func _init() -> void:
		super()
		id = PlainsHerds.KIND_IDS[PlainsHerds.COW]
		title = "Buffalo"
		stats = PlainsAnimals.STATS.duplicate()
		herds.host = self

	func build(_ctx: BiomeContext) -> void:
		var meshes: Array[Mesh] = [
			PlainsAnimals.bovine(UMBER, UMBER_DARK, RUST, CREAM, HORN, 1.0, false),
			PlainsAnimals.bovine(UMBER, UMBER_DARK, RUST, CREAM, Color.WHITE, BULL_SIZE, true),
			PlainsAnimals.bovine(NIGHT, NIGHT, NIGHT_SHAG, NIGHT_SHAG, NIGHT_HORN, BULL_SIZE, true),
		]
		var most: Array[int] = [300, 64, 48]
		herds.build(self, meshes, most)

	func update(dt: float, ctx: BiomeContext) -> void:
		herds.update(dt, ctx)

	func draw(time_s: float, ctx: BiomeContext) -> void:
		herds.draw(time_s, ctx)


class Bull:
	extends Animal

	func _init() -> void:
		super()
		id = PlainsHerds.KIND_IDS[PlainsHerds.BULL]
		title = "Buffalo Bull"
		stats = PlainsAnimals.STATS.duplicate()
		stats.merge({"hp": 420.0, "mass": 4.0, "scrap": 7.0, "radius": 1.8, "half_length": 2.1, "half_width": 1.0, "height": 2.9}, true)


class NightBull:
	extends Animal

	func _init() -> void:
		super()
		id = PlainsHerds.KIND_IDS[PlainsHerds.NIGHT]
		title = "Night Bull"
		stats = PlainsAnimals.STATS.duplicate()
		stats.merge({"hp": 420.0, "mass": 4.0, "scrap": 0.0, "radius": 1.8, "half_length": 2.1, "half_width": 1.0, "height": 2.9}, true)
