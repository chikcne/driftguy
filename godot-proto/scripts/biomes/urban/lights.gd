class_name UrbanLights
extends BiomeHazard

# The street lamps' light. Every street has lamps, but only those along the
# path still work: from twilight the way on is the lit street, and the rest of
# the city is dark. Layout stands the posts; this throws their pools.

const FROM := 750.0 # they flicker on from here
const FULL := 870.0
const REACH := 88.0
const RADIUS := 9.5
const COLD := -1.0 # in a spot's third place: a floodlight
const COLD_TINT := Color(0.72, 0.88, 1.0)
const TINT := Color(1.0, 0.56, 0.2)

var _spots := PackedVector3Array() # (x, z, a number of its own) of each lit lamp about
var _wait := 0.0


func enter(_ctx: BiomeContext) -> void:
	_wait = 0.0
	_spots.clear()


func update(dt: float, ctx: BiomeContext) -> void:
	_wait -= dt
	if _wait > 0.0 or ctx.time < FROM:
		return
	_wait = 0.4
	_spots.clear()
	var at := UrbanPlan.local(ctx.car.x, ctx.car.z)
	if at.x < UrbanPlan.GRID_FROM - REACH or at.x > UrbanPlan.WALL_AT + REACH:
		return
	var c0 := int(floor((at.x - REACH - UrbanPlan.GRID_FROM) / UrbanPlan.PITCH_X))
	var c1 := int(floor((at.x + REACH - UrbanPlan.GRID_FROM) / UrbanPlan.PITCH_X)) + 1
	var r0 := int(floor((at.y - REACH) / UrbanPlan.PITCH_Z))
	var r1 := int(floor((at.y + REACH) / UrbanPlan.PITCH_Z)) + 1
	for c in range(maxi(c0, 0), mini(c1, UrbanPlan.COLUMNS) + 1):
		for r in range(r0, r1 + 1):
			for avenue: bool in [true, false]:
				if avenue and c >= UrbanPlan.COLUMNS or not UrbanPlan.path_uses(avenue, c, r):
					continue
				if avenue and UrbanPlan.is_approach(c, r):
					# The Institute's own floodlights, which never flicker.
					for n in 8:
						var foot := UrbanPlan.street(true, c, r).at(16.0 + 32.0 * float(n >> 1), 13.0 if n % 2 == 0 else -13.0)
						if absf(foot.x - at.x) < REACH and absf(foot.y - at.y) < REACH:
							var w := UrbanPlan.world_of(foot)
							_spots.append(Vector3(w.x, w.y, COLD))
					continue
				for lamp in UrbanLayout.lamps_of(UrbanPlan.street(avenue, c, r)):
					if absf(lamp.x - at.x) > REACH or absf(lamp.y - at.y) > REACH:
						continue
					var head := UrbanProps.LAMP_HEAD.x
					var p := UrbanPlan.world(lamp.x + cos(lamp.z) * head, lamp.y - sin(lamp.z) * head)
					_spots.append(Vector3(p.x, p.y, fposmod(lamp.x * 0.37 + lamp.y * 0.61, 1.0)))


func draw(time_s: float, ctx: BiomeContext) -> void:
	if ctx.time < FROM:
		return
	for spot in _spots:
		if spot.z == COLD:
			UrbanGlow.pool(spot.x, spot.y, RADIUS * 1.25, COLD_TINT * (0.38 * SimMath.saturate((ctx.time - FROM) / (FULL - FROM))))
			continue
		# They come on one after another, and one in nine never settles.
		var on := SimMath.saturate((ctx.time - FROM - spot.z * 60.0) / (FULL - FROM - 60.0))
		if on < 1.0 and on > 0.0 and fmod(time_s * 7.0 + spot.z * 9.0, 1.0) < 0.35:
			on *= 0.3
		if spot.z > 0.89 and sin(time_s * 31.0) + sin(time_s * 7.3 + spot.z * 40.0) > 1.1:
			on *= 0.25
		if on > 0.02:
			UrbanGlow.pool(spot.x, spot.y, RADIUS, TINT * (0.62 * on))
