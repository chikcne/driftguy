extends Garage

# The garage of an outpost that has none of its own yet: a plain shed standing
# in the biome the outpost opens into.


func _build() -> void:
	outside()
	ambience(Color(0.36, 0.32, 0.35))
	shell(13.0, 11.0, 4.6, {
		"wall": Palette.CONCRETE, "trim": Palette.METAL_DARK, "floor": Palette.CONCRETE_DARK,
		"doors": {"front": {"width": 4.8, "height": 3.5}, "back": {"width": 4.8, "height": 3.5}},
	})
	var back: GarageWall = walls["back"]
	var left: GarageWall = walls["left"]
	var right: GarageWall = walls["right"]
	back.mount(GarageProps.roller_door(4.8, 3.5), back.length * 0.5, 0.0, 0.08)
	left.mount(GarageProps.bench(2.4), 3.2, 0.0, 0.42)
	left.mount(signboard("OUTPOST", {"height": 0.42}), 7.6, 3.1)
	right.mount(GarageProps.shelf(), 7.8, 0.0, 0.3)
	put(GarageProps.bay_marks(), Vector3.ZERO)
	put(GarageProps.tyre_stack(3), Vector3(4.9, 0.0, -3.9))
	put(GarageProps.barrel(), Vector3(-5.3, 0.0, 4.1))
	hanging_lamp(Vector3(0.0, 3.6, 0.4), {"shadow": true})
	wall_lamp(left, 5.6, 2.7)
	wall_lamp(right, 3.0, 2.7)
