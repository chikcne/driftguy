class_name Knocker
extends BiomeCreature

const ID := "subterranean_knocker"

var rock: Rockfall
var shift: MineShift
var alive := 0


func _init() -> void:
	id = ID
	title = "The Knocker"
	like = "camel"
	stats = {"hp": 113000.0, "speed": 0.0, "radius": 2.2, "mass": 40.0, "damage": 0.0, "scrap": 60.0}


func rock_landed(_f: Rockfall.Fall, _ctx: BiomeContext) -> void:
	pass
