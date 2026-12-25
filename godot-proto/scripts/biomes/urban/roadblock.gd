class_name UrbanRoadblock
extends RoadCheckpoint

# The Tollmen's barricade: RoadCheckpoint across a street from wall to wall,
# with no crew. Its gate is the ram gap: closed by two dead cars nose to nose,
# sprayed yellow, which the car shoulders aside at speed. The gap may be
# anywhere across the street. A site has, besides RoadCheckpoint's keys:
#   "gate_at"   metres across to the middle of the gap
#   "row"       which way the car comes at it (+1 or -1 along the heading)

const FLARE := Color(1.0, 0.16, 0.08)

var _buses: SimMath.InstanceBatch
var _blocks: SimMath.InstanceBatch
var _crosses: SimMath.InstanceBatch
var _flares: SimMath.InstanceBatch


static func register_icon() -> void:
	ThreatArt.register("roadblock", func(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
		ci.draw_rect(Rect2(c + Vector2(-0.95, -0.3) * r, Vector2(1.9, 0.6) * r), colour)
		for n in 3:
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.75 + 0.6 * n, 0.3) * r, c + Vector2(-0.5 + 0.6 * n, 0.3) * r,
				c + Vector2(-0.25 + 0.6 * n, -0.3) * r, c + Vector2(-0.5 + 0.6 * n, -0.3) * r]), Palette.INK)
		for x: float in [-0.7, 0.7]:
			ci.draw_line(c + Vector2(x, 0.3) * r, c + Vector2(x, 0.85) * r, colour, r * 0.18))


func build(_ctx: BiomeContext) -> void:
	_blocks = add_batch(UrbanProps.barrier(), 12)
	_buses = add_batch(UrbanProps.bus(), 3)
	var kit := ModelKit.new()
	for way: float in [-1.0, 1.0]:
		kit.box(Vector3(2.6, 0.05, 0.42), Vector3.ZERO, UrbanProps.HAZARD, Vector3(0.0, way * 0.75, 0.0))
	_crosses = add_batch(kit.build(), 8, true)
	_flares = add_batch(ModelKit.new().cylinder(0.12, 0.12, 0.5, 5, Vector3(0.0, 0.25, 0.0), Palette.RAIDER_RED).box(Vector3(0.3, 0.3, 0.3), Vector3(0.0, 0.6, 0.0), Color(1.0, 0.6, 0.5)).build(), 24, true)


func raise(site: Dictionary, ctx: BiomeContext) -> Post:
	var there := standing(site["key"])
	if there != null:
		return there
	var post := Post.new()
	post.site = site
	post.x = site["x"]
	post.z = site["z"]
	post.fx = sin(float(site["heading"]))
	post.fz = cos(float(site["heading"]))
	var front: float = site["front"]
	var half_gap: float = float(site["gate"]) * 0.5
	post.gate_from = float(site["gate_at"]) - half_gap
	post.gate_to = float(site["gate_at"]) + half_gap
	post.gate_open = true # nothing to break: the wrecks are what it costs
	for side: Vector2 in [Vector2(-front, post.gate_from), Vector2(post.gate_to, front)]:
		var span := side.y - side.x
		if span < 0.8:
			continue
		var circles := maxi(1, int(ceil(span / 2.6)))
		for n in circles:
			_block(post, side.x + (float(n) + 0.5) * span / float(circles), minf(1.6, span / float(circles) * 0.5 + 0.3), ctx)
		# A bus on its side where one fits, and concrete for the rest.
		var at := side.x
		if span > 12.0:
			post.fills.append(Vector2(at + 5.9, 1.0))
			at += 11.8
		var pieces := maxi(1, int(round((side.y - at) / 4.2))) if side.y - at > 1.0 else 0
		for n in pieces:
			post.bars.append(at + (float(n) + 0.5) * (side.y - at) / float(pieces))
			post.fills.append(Vector2((side.y - at) / float(pieces), -1.0))
	ctx.world.refresh_colliders()
	posts.append(post)
	return post


# No crew: UrbanTolls sends what comes. The two dead cars in the gap are laid
# now, when there is ground loaded for them to lie on.
func _man(post: Post, ctx: BiomeContext) -> void:
	post.crewed = true
	var heading := atan2(post.fx, post.fz)
	var middle := (post.gate_from + post.gate_to) * 0.5
	for n in 2:
		var p := post.point(0.4 * (float(n) - 0.5), middle + (float(n) - 0.5) * 3.7)
		ctx.world.drop_loose("wreck", p.x, ctx.ground(p.x, p.y) + 0.05, p.y, heading + PI * 0.5 + 0.12 * (float(n) - 0.5) + PI * float(n), 1.1)


func draw(time_s: float, ctx: BiomeContext) -> void:
	for post in posts:
		var heading := atan2(post.fx, post.fz)
		if ctx.in_view(post.x, post.z, 24.0):
			var n := 0
			for fill in post.fills:
				if fill.y > 0.0:
					var p := post.point(0.0, fill.x)
					_buses.push(p.x, ctx.ground(p.x, p.y) + 1.3, p.y, heading + PI * 0.5, 0.0, PI * 0.5)
				else:
					var p := post.point(0.0, post.bars[n])
					n += 1
					_blocks.push(p.x, ctx.ground(p.x, p.y), p.y, heading + (0.0 if float(post.site["row"]) < 0.0 else PI), 0.0, 0.0, fill.x / 4.0)
			var middle := (post.gate_from + post.gate_to) * 0.5
			for side: float in [-1.0, 1.0]:
				_flare(post.point(-float(post.site["row"]) * 2.6, middle + side * (post.gate_to - post.gate_from) * 0.5), time_s, ctx)
			var x := post.point(-float(post.site["row"]) * 8.0, middle)
			_crosses.push(x.x, ctx.ground(x.x, x.y) + 0.16, x.y, heading, 0.0, 0.0, 1.8, 1.0, 1.8)
		# And on the corners of the junction before it.
		for corner: Vector2 in post.site.get("corners", []):
			if ctx.in_view(corner.x, corner.y, 8.0):
				_flare(corner, time_s, ctx)


func _flare(at: Vector2, time_s: float, ctx: BiomeContext) -> void:
	_flares.push(at.x, ctx.ground(at.x, at.y), at.y, at.x)
	UrbanGlow.pool(at.x, at.y, 6.0, FLARE * (0.75 + 0.25 * sin(time_s * 19.0 + at.x)))
	if randf() < 0.06:
		ctx.smoke.emit(SmokeSystem.PUFF_DUST, at.x, ctx.ground(at.x, at.y) + 0.8, at.y, 0.6, 2.6, 0.4, 0.4, 1.3, 1.4, 0.35, 0.3)
