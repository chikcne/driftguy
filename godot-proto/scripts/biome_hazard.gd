class_name BiomeHazard
extends RefCounted

# Something a biome puts in the world that is not an enemy: falling rocks,
# rising lava, a dust storm. Subclass it inside the biome's own file, add one
# to Biome.hazards, and override what it needs. design/BIOME_GUIDE.md has a
# worked example.
#
#   build   once, the first time the biome is entered: make meshes and batches
#   enter   the car came into the biome, or a round began in it: start afresh
#   update  every simulated frame the car is in the biome
#   draw    every drawn frame, between the batches' begin() and commit()
#   exit    the car left, or the round ended: stop, and hide what is showing
#
# Batches made with add_batch() are begun, committed and hidden for it.

var _batches: Array[SimMath.InstanceBatch] = []
var _stage: Node3D
var _built := false


func build(_ctx: BiomeContext) -> void:
	pass


func enter(_ctx: BiomeContext) -> void:
	pass


func update(_dt: float, _ctx: BiomeContext) -> void:
	pass


func draw(_time_s: float, _ctx: BiomeContext) -> void:
	pass


func exit(_ctx: BiomeContext) -> void:
	pass


func draw_rolls_dice() -> bool:
	return false


# A batch of up to `most` copies of `mesh`, drawn with push() from draw().
# `glow` draws it unshaded, in its vertex colours, for fire and warnings;
# otherwise it is shaded and outlined as the raiders are.
func add_batch(mesh: Mesh, most: int, glow: bool = false, tinted: bool = false) -> SimMath.InstanceBatch:
	var material: Material = BiomeDirector.glow_material if glow else BiomeDirector.body_material
	var batch := SimMath.InstanceBatch.new(_stage, mesh, material, most, tinted, not glow, "%s_%d" % [get_script().get_global_name(), _batches.size()])
	_batches.append(batch)
	return batch
