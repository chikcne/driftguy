class_name SuburbLights
extends BiomeHazard

# The suburb after dark (design/biomes/suburban.md, section 1): one street
# lamp in four still works, and one house in five has somebody in. From 14:00
# they show; from 27:00 they go out a block at a time from the east, and by
# midnight none is left. Nothing here lights anything: the windows are panes
# laid over the houses' own, and a lamp is a
# lit head: a pool of colour on the road read as a warning.

const FROM := 840.0
const FULL := 960.0
const DYING := 1620.0
const REACH_BLOCKS := 7 # how far east of the car the dark starts from
const POLL := 0.4

const WINDOW := Color(1.0, 0.66, 0.24)
const SODIUM := Color(1.0, 0.55, 0.16)

var _panes: SimMath.InstanceBatch
var _heads: SimMath.InstanceBatch
var _poll := 0.0
var _windows: Array[Vector4] = [] # x, z, how bright, whether it faces south
var _lamps: Array[Vector3] = [] # x, z, a number of its own to flicker by


func build(_ctx: BiomeContext) -> void:
	var white := Color(1.0, 1.0, 1.0)
	_panes = add_batch(ModelKit.new().box(Vector3(1.45, 0.95, 0.1), Vector3.ZERO, white).build(), 80, true, true)
	_heads = add_batch(ModelKit.new().box(Vector3(0.9, 0.22, 0.5), Vector3.ZERO, white).build(), 24, true, true)


func enter(_ctx: BiomeContext) -> void:
	_windows.clear()
	_lamps.clear()
	_poll = 0.0


func update(dt: float, ctx: BiomeContext) -> void:
	_poll -= dt
	if _poll > 0.0:
		return
	_poll = POLL
	_windows.clear()
	_lamps.clear()
	var at := SuburbPlan.local(ctx.car.x, ctx.car.z)
	if ctx.time < FROM or ctx.time >= Biome.MIDNIGHT or not SuburbPlan.in_grid(at.x + 60.0):
		return
	var here := SuburbPlan.block_at(at.x, at.y)
	# Blocks still lit: all of them, then fewer and fewer from the east.
	var last := int(here.x) + REACH_BLOCKS
	if ctx.time > DYING:
		last = int(here.x) + REACH_BLOCKS - int((ctx.time - DYING) / (Biome.MIDNIGHT - DYING) * float(REACH_BLOCKS + 3))
	for i in range(int(here.x) - 1, mini(int(here.x) + 1, last) + 1):
		if not SuburbPlan.has_block(i):
			continue
		for j in range(int(here.y) - 1, int(here.y) + 2):
			_block(i, j, ctx)


func _block(i: int, j: int, ctx: BiomeContext) -> void:
	for row in 2:
		var plan := SuburbPlan.row_of(i, j, row)
		for k in SuburbPlan.LOTS:
			if plan.kinds[k] != SuburbPlan.LOT_HOUSE or plan.garage == k or SuburbPlan._dice(i, j, row, k, 31) > 0.22:
				continue
			var model := SuburbPlan._dice(i, j, row, k, 11)
			if model >= 0.85:
				continue
			var spot := SuburbPlan.world(plan.lot_bx(k), plan.house_bz)
			if row == 0:
				# Its front is to the south, where the camera is: mirrored.
				var door := -1.8 if model < 0.45 else 1.6
				_windows.append(Vector4(spot.x - door - 2.4, spot.y - 4.28, 1.0, 1.0))
				if SuburbPlan._dice(i, j, row, k, 32) < 0.6:
					_windows.append(Vector4(spot.x - door + 2.4, spot.y - 4.28, 1.0, 1.0))
			else:
				_windows.append(Vector4(spot.x - 1.6, spot.y - 4.28, 0.8, 1.0))
	var bx := SuburbPlan.avenue_bx(i)
	var bz := float(j) * SuburbPlan.BLOCK_Z
	if SuburbPlan._dice(i, j, 0, 0, 33) < 0.4:
		var wide := SuburbPlan.on_parkway(bx, bz, 2.0) or SuburbPlan.on_parkway(bx + 20.0, bz, 2.0) or SuburbPlan.on_parkway(bx - 20.0, bz, 2.0)
		if wide or (i + j) % 2 == 0:
			var out := (SuburbPlan.PARKWAY_EDGE + 4.4) if wide else (SuburbPlan.EDGE + 0.9)
			var foot := SuburbPlan.world(bx - out, bz + out)
			# Out with it if somebody has driven through its post.
			if not ctx.world.obstacles_near(foot.x, foot.y, 0.6).is_empty():
				_lamps.append(Vector3(foot.x, foot.y, SuburbPlan._dice(i, j, 0, 0, 34)))


func draw(time_s: float, ctx: BiomeContext) -> void:
	var level := smoothstep(FROM, FULL, ctx.time)
	if level <= 0.0:
		return
	for pane in _windows:
		_panes.push(pane.x, ctx.ground(pane.x, pane.y) + 1.9, pane.y)
		_panes.tint(WINDOW * (level * pane.z))
	for lamp in _lamps:
		# Most burn steadily; some stutter.
		var on := 1.0
		if lamp.z > 0.6:
			on = 1.0 if sin(time_s * 7.0 + lamp.z * 90.0) + sin(time_s * 17.3) > -0.9 else 0.15
		var x := lamp.x + 1.6
		var z := lamp.y - 1.6
		_heads.push(x, ctx.ground(x, z) + 5.2, z)
		_heads.tint(SODIUM * maxf(0.2, on * level))
