class_name UrbanVan
extends RefCounted

# The Armoured Van: the Scrap Hauler, running from the car by street. At each
# junction it takes whichever way leads furthest from the car, so it can be
# headed off: take the next avenue over.

const KIND := "urban_van"
const THINK_EVERY := 0.25
const PLATE := Color(0.72, 0.6, 0.3)


static func variant() -> Dictionary:
	return {
		"id": KIND, "of": "hoarder", "name": "Armoured Van",
		"hp": 80.0 / 65.0, "speed": 25.0 / 26.5, "model": model, "think": think,
		"glows": [[Vector3(0.0, 2.7, 0.9), Color(1.0, 0.85, 0.35), 1.0]],
	}


static func think(e: EnemySystem.Enemy, dt: float, ctx: BiomeContext) -> void:
	e.mon_x -= dt
	if e.mon_x > 0.0:
		return
	e.mon_x = THINK_EVERY
	var at := UrbanPlan.local(e.x, e.z)
	var car := UrbanPlan.local(ctx.car.x, ctx.car.z)
	var nose := Vector2(sin(e.heading), cos(e.heading))
	var best := -INF
	var goal := at + nose * 30.0
	for j in UrbanLanes._junctions_by(at):
		var corner := UrbanLanes._corner(j)
		if at.distance_to(corner) > 15.0:
			var worth := _worth(at, corner, car, nose)
			if worth > best:
				best = worth
				goal = corner
			continue
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := j + way
			if next.x < 1 or next.x >= UrbanPlan.COLUMNS or not UrbanLanes._leg_open(j, next, true):
				continue
			var worth := _worth(at, UrbanLanes._corner(next), car, nose)
			if worth > best:
				best = worth
				goal = UrbanLanes._corner(next)
	e.data = UrbanPlan.world_of(goal)


static func _worth(at: Vector2, to: Vector2, car: Vector2, nose: Vector2) -> float:
	var way := (to - at).normalized()
	var worth := to.distance_to(car) + way.dot(nose) * 26.0
	if (car - at).normalized().dot(way) > 0.8 and at.distance_to(car) < 120.0:
		worth -= 200.0
	return worth


static func model(kit: ModelKit) -> void:
	UrbanTollmen.wheels(kit, 0.95, 1.2, 0.86, 0.34)
	UrbanTollmen.wheels(kit, 0.95, -1.2, 0.86, 0.34)
	kit \
		.box(Vector3(1.9, 0.6, 4.0), Vector3(0.0, 0.8, 0.0), PLATE) \
		.box(Vector3(2.0, 1.4, 2.6), Vector3(0.0, 1.7, -0.6), PLATE) \
		.box(Vector3(2.06, 0.34, 2.5), Vector3(0.0, 1.6, -0.6), UrbanTollmen.BLACK) \
		.box(Vector3(1.7, 0.5, 0.7), Vector3(0.0, 1.35, 1.0), UrbanTollmen.GLASS) \
		.box(Vector3(1.6, 0.08, 2.2), Vector3(0.0, 2.44, -0.6), Color(0.9, 0.78, 0.42)) \
		.box(Vector3(0.7, 0.34, 0.5), Vector3(0.0, 2.6, 0.4), UrbanTollmen.LIT) \
		.cylinder(0.8, 0.8, 0.06, 10, Vector3(0.0, 2.52, -0.9), Palette.SCRAP)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.14, 2.7), Vector3(side * 1.0, 2.36, -0.6), UrbanTollmen.STEEL)
		kit.box(Vector3(0.1, 0.5, 0.5), Vector3(side * 1.02, 1.95, -1.3), UrbanTollmen.STEEL)
	UrbanTollmen.hazard(kit, 0.8, -2.04, 1.8, 0.3)
