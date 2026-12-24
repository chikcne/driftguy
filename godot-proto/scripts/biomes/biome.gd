class_name Biome
extends RefCounted

# What one biome is: its raiders and hazards, and what its ground is strewn
# and blocked with. One subclass per biome in scripts/biomes/<id>.gd, built
# from its brief in design/biomes/<id>.md. Biomes.named() hands them out.
#
# The base class answers as the Desert does, so a biome only overrides what
# it changes.

var id := ""
var title := ""
var underground := false # no sky: the clock shows some other way


func index() -> int:
	return Route.BIOME_ORDER.find(id)


# --- Raiders, hazards and the nemesis: owned by the biome framework area ---


# --- Scenery, obstacles and roads: owned by the world-and-route area ---
