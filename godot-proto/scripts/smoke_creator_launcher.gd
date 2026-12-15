extends Node3D


func _ready() -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	if not OS.has_feature("mobile"):
		main.open_smoke_creator()
