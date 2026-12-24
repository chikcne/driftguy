class_name BiomeCreature
extends BiomeHazard

# An enemy only one biome has, steered and drawn by that biome's own script:
# a buffalo, a tree that walks at dusk. Subclass it inside the biome's file
# and add one to Biome.creatures. design/BIOME_GUIDE.md has a worked example.
#
# It is an ordinary EnemySystem.Enemy as far as the rest of the game goes:
# smoke, every weapon, nets, fire and the car's bumper work on it, it drops
# scrap, and wave sheets, quotas and events can name its id. What it does not
# get is the raiders' steering. The native enemy update moves it by its
# velocity, holds it off scenery and other enemies, and hurts the car when it
# rams (EnemySpec.damage); steer() decides where it goes.
#
# Per enemy, the fields to keep state in are the ones MonsterSystem uses:
# mon_state, mon_timer, mon_cooldown, mon_phase, mon_anim, mon_x, mon_z, and
# `data` for anything else.
#
# It is also a BiomeHazard, so build(), update() and draw() are there for
# what is not one enemy: the meshes, projectiles in flight, rings on the
# ground. A creature's update() and draw() run for as long as the game does,
# not only while the car is in its biome, because its enemies can outlive
# the border.

var id := "" # the enemy kind's id. Ids are global: start it with the biome's id.
var title := "" # what the debug clock calls it
var like := "camel" # the stock kind its numbers start as a copy of
var stats := {} # EnemySpec fields to set on top: {"hp": 240.0, "speed": 13.0, "radius": 2.0, ...}
var mechanical := false # dies as a machine (fireball, sparks) and not as flesh (dust)
var gibs := "camel" # the wreckage it leaves: a GibSystem recipe, or "" for none
# Glows it carries after dusk in place of headlamps (eyes, a furnace mouth):
# [[Vector3(right, up, forward) from its middle, Color, metres across], ...]
var glows: Array = []
var lamps := false # carries head and tail lamps at night
var spec: EnemySystem.EnemySpec # its kind, once the game is set up


# One has just been spawned.
func on_spawn(_e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	pass


# Every simulated frame, for each one alive, in place of the raiders'
# steering. ctx.drive_toward() drives it at a point the way a raider drives.
func steer(_e: EnemySystem.Enemy, _dt: float, _ctx: BiomeContext) -> void:
	pass


# Every drawn frame, for each one the camera can see: push it to a batch.
func draw_one(_e: EnemySystem.Enemy, _time_s: float, _ctx: BiomeContext) -> void:
	pass


# One has been killed. The scrap, the dust or fireball and the gibs are done.
func on_killed(_e: EnemySystem.Enemy, _ctx: BiomeContext) -> void:
	pass
