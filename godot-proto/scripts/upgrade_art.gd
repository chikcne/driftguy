class_name UpgradeArt
extends Control

# The moving picture of one upgrade: a few seconds of top-down play that shows
# what it does, on a loop. This is all a card says besides the upgrade's name,
# so an upgrade whose picture needs a caption needs a different mechanic.
#
# The language every picture shares:
#   - the white car is the player, red cars are raiders, the bar over either is
#     its health;
#   - where an upgrade makes something better rather than new, the greyed-out
#     lane is the car as it is now and the coloured lane is the car with it;
#   - the car's smoke is the colour it will really be.
#
# emblem() draws the small still symbol of an upgrade, for sockets and pips.

const CANVAS := Vector2(224.0, 150.0)
const LOOP := 2.6
const BULLET := Color("#ffe27a")
const FIRE := Color("#ff8a2a")
const FIRE_CORE := Color("#ffe08a")
const HP_BACK := Color(0.12, 0.08, 0.07, 0.75)
const HP_RAIDER := Color("#ff5a45")
const HP_CAR := Color("#6fe08a")
const EVOLUTION := Color("#ff7fb8")

var upgrade_id := ""
var tier := 1
var evolved := false
var smoke_colors: Array[Color] = []

var _t := 0.0
var _u := 0.0
var _ghost := false
var _base := Transform2D.IDENTITY


# `levels` is the car as it will be with the upgrade fitted.
func setup(u: Upgrades.UpgradeDef, levels: Dictionary) -> void:
	evolved = u.is_evolution()
	upgrade_id = u.evolves if evolved else u.id
	tier = Upgrades.WEAPON_TIERS if evolved else clampi(int(levels.get(u.id, 1)), 1, u.max_level)
	smoke_colors.clear()
	for cid in SmokeMixtures.owned_compound_ids(levels):
		smoke_colors.append(SmokeMixtures.by_mask(SmokeMixtures.compound_bit(cid)).color)
	if smoke_colors.is_empty():
		smoke_colors.append(Color("#f7f2e8"))
	queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var sc := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	if sc <= 0.0:
		return
	_base = Transform2D(0.0, Vector2(sc, sc), 0.0, (size - CANVAS * sc) * 0.5)
	draw_rect(Rect2(Vector2.ZERO, size), Palette.SAND_SHADOW.darkened(0.12))
	_u = fmod(_t, LOOP) / LOOP
	_ghost = false
	_place(Vector2.ZERO)
	match upgrade_id:
		"engine": _draw_engine()
		"gearing": _draw_gearing()
		"steering": _draw_steering()
		"armor": _draw_armor()
		"magnet": _draw_magnet()
		"sifter": _draw_sifter()
		"overdrive": _draw_overdrive()
		"rich": _draw_rich()
		"fan": _draw_fan()
		"linger": _draw_linger()
		"ember": _draw_ember()
		"toxic": _draw_toxic()
		"static": _draw_static()
		"coolant": _draw_coolant()
		"hotloads": _draw_hotloads()
		"beltfeed": _draw_beltfeed()
		"overbore": _draw_overbore()
		"dynamo": _draw_dynamo()
		"salvo": _draw_salvo()
		"gun": _draw_gun()
		"ram": _draw_ram()
		"mines": _draw_mines()
		"grenades": _draw_grenades()
		"net": _draw_net()
		"oil": _draw_oil()
		"flamethrower": _draw_flamethrower()
		"saws": _draw_saws()
		"coil": _draw_coil()
		"rockets": _draw_rockets()
		"patch": _draw_patch()
		"overtune": _draw_overtune()


# --- Primitives -------------------------------------------------------------

func _place(at: Vector2, angle: float = 0.0, sc: float = 1.0) -> void:
	draw_set_transform_matrix(_base * Transform2D(angle, Vector2(sc, sc), 0.0, at))


func _tint(color: Color, alpha: float = 1.0) -> Color:
	var c := color
	if _ghost:
		var grey := c.get_luminance() * 0.55 + 0.20
		c = Color(grey, grey * 0.92, grey * 0.86, c.a * 0.55)
	c.a *= alpha
	return c


static func _noise(i: int) -> float:
	return fposmod(sin(float(i) * 127.1 + 11.7) * 43758.5453, 1.0)


# 0 before `from`, 1 after `to`, over the loop.
func _phase(from: float, to: float) -> float:
	return clampf((_u - from) / (to - from), 0.0, 1.0)


func _dot(at: Vector2, radius: float, color: Color, alpha: float = 1.0) -> void:
	draw_circle(at, radius, _tint(color, alpha))


func _ring(at: Vector2, radius: float, color: Color, width: float, alpha: float = 1.0) -> void:
	draw_arc(at, radius, 0.0, TAU, 40, _tint(color, alpha), width, true)


func _dashed_ring(at: Vector2, radius: float, color: Color, alpha: float = 1.0) -> void:
	for i in 14:
		var a := float(i) / 14.0 * TAU
		draw_arc(at, radius, a, a + 0.24, 4, _tint(color, alpha), 1.8, true)


func _bar(at: Vector2, width: float, share: float, color: Color) -> void:
	var box := Rect2(at - Vector2(width * 0.5, 0.0), Vector2(width, 4.5))
	draw_rect(box.grow(1.0), _tint(HP_BACK))
	draw_rect(Rect2(box.position, Vector2(width * clampf(share, 0.0, 1.0), box.size.y)), Color(0.92, 0.86, 0.80, 0.55) if _ghost else color)


func _car(at: Vector2, angle: float = 0.0, sc: float = 1.0) -> void:
	_place(at, angle, sc)
	for x: float in [-9.0, 9.0]:
		for y: float in [-8.5, 8.5]:
			draw_rect(Rect2(x - 3.5, y - 2.0, 7.0, 4.0), _tint(Palette.RUBBER))
	draw_rect(Rect2(-16.0, -7.5, 32.0, 15.0), _tint(Palette.CAR_BODY))
	draw_rect(Rect2(-16.0, -2.5, 32.0, 5.0), _tint(Palette.CAR_STRIPE))
	draw_rect(Rect2(-6.0, -6.0, 11.0, 12.0), _tint(Palette.GLASS))
	draw_rect(Rect2(14.0, -6.5, 2.5, 3.5), _tint(Palette.HEADLIGHT))
	draw_rect(Rect2(14.0, 3.0, 2.5, 3.5), _tint(Palette.HEADLIGHT))
	_place(Vector2.ZERO)


# `coat` is the colour a smoke has left on the raider; `ice` grows a block on it.
func _raider(at: Vector2, angle: float, hp: float, coat := Color.TRANSPARENT, ice := 0.0, burning := false) -> void:
	_place(at, angle)
	for x: float in [-7.0, 7.0]:
		for y: float in [-7.0, 7.0]:
			draw_rect(Rect2(x - 3.0, y - 2.0, 6.0, 4.0), _tint(Palette.RUBBER))
	draw_rect(Rect2(-12.0, -6.0, 24.0, 12.0), _tint(Palette.RAIDER_RED))
	draw_rect(Rect2(-5.0, -4.5, 9.0, 9.0), _tint(Palette.RAIDER_BLACK))
	if coat.a > 0.0:
		for i in 5:
			_dot(Vector2(-10.0 + 5.0 * float(i), 4.0 * sin(float(i) * 2.3)), 5.0, coat, 0.6)
	if burning:
		for i in 5:
			var k := fposmod(_t * 2.4 + _noise(i), 1.0)
			_dot(Vector2(-9.0 + 4.5 * float(i), -10.0 * k), 5.0 * (1.0 - k), FIRE if i % 2 else FIRE_CORE, 0.9)
	if ice > 0.0:
		var s := Vector2(17.0, 11.5) * ice
		draw_rect(Rect2(-s, s * 2.0), Color(0.72, 0.94, 1.0, 0.55))
		draw_rect(Rect2(-s, s * 2.0), Color(1.0, 1.0, 1.0, 0.9), false, 1.6)
		draw_line(Vector2(-s.x * 0.6, s.y * 0.5), Vector2(-s.x * 0.1, -s.y * 0.6), Color(1.0, 1.0, 1.0, 0.8), 1.6)
	_place(Vector2.ZERO)
	if hp >= 0.0:
		_bar(at + Vector2(0.0, -19.0), 26.0, hp, HP_RAIDER)


# A raider coming apart, `k` from 0 to 1.
func _wreck(at: Vector2, k: float, color: Color = Palette.RAIDER_RED) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	for i in 9:
		var a := float(i) / 9.0 * TAU + _noise(i)
		var out := at + Vector2.from_angle(a) * (6.0 + 34.0 * _noise(i + 40) * sqrt(k))
		_place(out, a + k * 5.0)
		draw_rect(Rect2(-3.0, -2.0, 6.0, 4.0), _tint(color if i % 3 else Palette.RAIDER_BLACK, 1.0 - k))
	_place(Vector2.ZERO)


func _blast(at: Vector2, radius: float, k: float, color: Color = FIRE) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var r := radius * (1.0 - pow(1.0 - k, 3.0))
	_dot(at, r, color, 0.75 * (1.0 - k))
	_dot(at, r * 0.6, FIRE_CORE, 0.9 * (1.0 - k))
	_ring(at, r, FIRE_CORE, 2.5, 1.0 - k)


func _bolt(from: Vector2, to: Vector2, color: Color, alpha: float = 1.0) -> void:
	alpha = sqrt(clampf(alpha, 0.0, 1.0))
	var pts := PackedVector2Array([from])
	var side := (to - from).orthogonal().normalized()
	var tick := int(_t * 18.0)
	for i in range(1, 6):
		pts.append(from.lerp(to, float(i) / 6.0) + side * (_noise(tick + i * 7) - 0.5) * 15.0)
	pts.append(to)
	draw_polyline(pts, _tint(color, 0.55 * alpha), 5.0)
	draw_polyline(pts, _tint(Color.WHITE, alpha), 2.0)


func _shot(at: Vector2, angle: float, sc: float = 1.0, color: Color = BULLET) -> void:
	var d := Vector2.from_angle(angle)
	draw_line(at - d * 8.0 * sc, at, _tint(color, 0.45), 4.0 * sc)
	_dot(at, 2.8 * sc, color)


func _scrap(at: Vector2, radius: float = 5.0) -> void:
	_hexagon(self, at, radius, _tint(Palette.SCRAP))
	_dot(at, radius * 0.4, Palette.RUST_DARK)


func _puff(at: Vector2, radius: float, i: int, alpha: float) -> void:
	var c := smoke_colors[i % smoke_colors.size()]
	_dot(at, radius, c.darkened(0.10 * _noise(i + 3)), alpha)


# Smoke pouring off the back of a car heading right. `reach` is how far it
# gets before it is gone, `flare` how wide it has spread by then.
func _trail(from: Vector2, reach: float, flare: float, count: int, puff: float, alpha: float = 0.62) -> void:
	for i in count:
		var k := fposmod(float(i) / float(count) + _t * 70.0 / reach, 1.0)
		var y := (_noise(i) - 0.5) * 2.0 * lerpf(4.0, flare, k)
		_puff(from + Vector2(-reach * k, y), puff * (0.55 + 0.75 * k), i, alpha * (1.0 - k * k) * minf(1.0, k * 12.0))


func _cloud(at: Vector2, radius: float, alpha: float = 0.6) -> void:
	for i in 17:
		var a := float(i) * 2.4 + _t * 0.25
		var r := radius * sqrt(float(i) / 17.0)
		_puff(at + Vector2(cos(a) * r, sin(a) * r * 0.8), radius * (0.36 + 0.12 * _noise(i)), i, alpha)


# The ground going by under a car that is held in place.
func _road(speed: float) -> void:
	for i in 12:
		var x := CANVAS.x + 30.0 - fposmod(_noise(i) * 300.0 + _t * speed, CANVAS.x + 60.0)
		var y := 8.0 + _noise(i + 20) * (CANVAS.y - 16.0)
		draw_line(Vector2(x, y), Vector2(x + 14.0, y), _tint(Palette.SAND_DARK, 0.5), 2.0)


func _flames(from: Vector2, angle: float, reach: float, half_arc: float, blue := false) -> void:
	for i in 34:
		var k := fposmod(_noise(i) + _t * 2.2, 1.0)
		var a := angle + (_noise(i + 60) - 0.5) * 2.0 * half_arc
		var c := FIRE_CORE.lerp(FIRE, k) if not blue else Palette.NITRO_CYAN.lerp(FIRE, k)
		_dot(from + Vector2.from_angle(a) * reach * k, 3.0 + 9.0 * k, c, 0.75 * (1.0 - k * k))


# --- Chassis ----------------------------------------------------------------

func _draw_engine() -> void:
	draw_line(Vector2(34.0, 14.0), Vector2(34.0, 136.0), _tint(Palette.CAR_BODY, 0.5), 3.0)
	for lane in 2:
		_ghost = lane == 0
		var y := 42.0 + 64.0 * float(lane)
		var k := _phase(0.12, 0.85)
		var x := 16.0 + (72.0 if _ghost else 230.0) * k * k
		if k > 0.0 and k < 0.6 and not _ghost:
			for i in 8:
				_dot(Vector2(x - 18.0 - 14.0 * _noise(i), y + 12.0 * (_noise(i + 9) - 0.5)), 6.0 * k + 2.0, Palette.SAND_LIGHT, 0.6)
			_flames(Vector2(x - 16.0, y), PI, 22.0, 0.25)
		_car(Vector2(x, y))
	_ghost = false


func _draw_gearing() -> void:
	_road(260.0)
	for lane in 2:
		_ghost = lane == 0
		var y := 42.0 + 64.0 * float(lane)
		var x := lerpf(30.0, 92.0 if _ghost else 260.0, _phase(0.0, 0.9))
		for i in (2 if _ghost else 6):
			var dy := -11.0 + 4.4 * float(i)
			draw_line(Vector2(x - 24.0, y + dy), Vector2(x - (34.0 if _ghost else 70.0), y + dy), _tint(Color.WHITE, 0.55), 1.8)
		_car(Vector2(x, y))
	_ghost = false


func _draw_steering() -> void:
	var c := Vector2(128.0, 75.0)
	_place(c)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -9), Vector2(8, 7), Vector2(-8, 7)]), Palette.CAR_STRIPE_ALT)
	_place(Vector2.ZERO)
	for lane in 2:
		_ghost = lane == 0
		var r := 58.0 if _ghost else 27.0
		var straight := c.x + 24.0
		var gone := _phase(0.0, 0.92) * 330.0
		var path := PackedVector2Array()
		var at := Vector2.ZERO
		var angle := 0.0
		for i in 40:
			var d := gone * float(i) / 39.0
			if d < straight:
				at = Vector2(-24.0 + d, c.y + r)
				angle = 0.0
			elif d < straight + PI * r:
				angle = -(d - straight) / r
				at = c + Vector2(-sin(angle), cos(angle)) * r
			else:
				angle = -PI
				at = Vector2(c.x - (d - straight - PI * r), c.y - r)
			path.append(at)
		if gone > 1.0:
			draw_polyline(path, _tint(Palette.RUBBER, 0.35), 6.0)
		_car(at, angle, 0.85)
	_ghost = false


func _draw_armor() -> void:
	var c := Vector2(112.0, 86.0)
	var on := _phase(0.25, 0.4)
	_car(c, 0.0, 1.9)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var at := c + Vector2(-24.0 + 24.0 * float(i), side * (18.0 + 34.0 * (1.0 - on)))
			draw_rect(Rect2(at - Vector2(11.0, 4.0), Vector2(22.0, 8.0)), Color(Palette.METAL.lightened(0.25), on))
			_dot(at - Vector2(7.0, 0.0), 1.6, Palette.METAL_DARK, on)
			_dot(at + Vector2(7.0, 0.0), 1.6, Palette.METAL_DARK, on)
	var old_width := 64.0 + 12.0 * float(tier - 1)
	var more := 26.0 * _phase(0.4, 0.6)
	var x := c.x - (old_width + 26.0) * 0.5
	draw_rect(Rect2(x - 2.0, 28.0, old_width + more + 4.0, 13.0), HP_BACK)
	draw_rect(Rect2(x, 30.0, old_width, 9.0), HP_CAR)
	draw_rect(Rect2(x + old_width, 30.0, more, 9.0), HP_CAR.lightened(0.55))


func _draw_magnet() -> void:
	var c := Vector2(112.0, 75.0)
	var r0 := 26.0
	var r1 := lerpf(r0, 66.0, _phase(0.1, 0.3))
	_dashed_ring(c, r0, Palette.PAPER, 0.4)
	_dot(c, r1, Palette.SCRAP, 0.14)
	_ring(c, r1, Palette.SCRAP, 2.5, 0.9)
	for i in 9:
		var a := float(i) * 2.4
		var r := 38.0 + 24.0 * _noise(i + 5)
		var pull := _phase(0.32 + 0.03 * float(i), 0.6 + 0.03 * float(i))
		if pull < 1.0:
			_scrap(c + Vector2.from_angle(a) * r * (1.0 - pull * pull))
	_car(c)


func _draw_sifter() -> void:
	var c := Vector2(160.0, 66.0)
	var from := Vector2(40.0, 66.0)
	var split := _phase(0.3, 0.45)
	var pull := _phase(0.5, 0.75)
	pull *= pull
	if pull < 1.0:
		_scrap((from + Vector2(0.0, 16.0 * split)).lerp(c, pull), 9.0)
		if split > 0.0:
			var extra := (from + Vector2(0.0, -16.0 * split)).lerp(c, pull)
			_dot(extra, 15.0, Palette.SCRAP, 0.35)
			_scrap(extra, 9.0)
	_car(c, 0.0, 1.2)
	var fill := _phase(0.75, 0.88)
	draw_rect(Rect2(32.0, 122.0, 160.0, 9.0), HP_BACK)
	draw_rect(Rect2(32.0, 122.0, 60.0 + 34.0 * fill, 9.0), Palette.NITRO_CYAN)
	draw_rect(Rect2(92.0 + 34.0 * fill, 122.0, 34.0 * fill, 9.0), Palette.SCRAP)


func _draw_overdrive() -> void:
	_road(340.0)
	var burn := _phase(0.15, 0.25) * (1.0 - _phase(0.85, 0.95))
	var hp := 1.0 - _phase(0.25, 0.72)
	var at := Vector2(76.0, 62.0)
	if burn > 0.0:
		_flames(Vector2(150.0, 62.0), PI, 96.0 * burn, 0.20, true)
	if hp > 0.0:
		_raider(at, 0.0, hp, Color.TRANSPARENT, 0.0, burn > 0.0 and _u > 0.27)
	_wreck(at, _phase(0.72, 0.95))
	_car(Vector2(168.0 + 10.0 * burn, 62.0))
	# The tanks: what the car holds now, then the ones this adds.
	var tanks: int = Upgrades.BASE_NITROUS_MAX_TANKS + Upgrades.AFTERBURNER_TANKS[tier]
	var owned: int = Upgrades.BASE_NITROUS_MAX_TANKS + Upgrades.AFTERBURNER_TANKS[tier - 1]
	for i in tanks:
		var fresh := i >= owned
		var c := Vector2(112.0 + (float(i) - float(tanks - 1) * 0.5) * 20.0, 126.0)
		var r := 6.0 + (2.0 * absf(sin(_t * 4.0)) if fresh else 0.0)
		draw_rect(Rect2(c.x - r, c.y - 6.0, r * 2.0, 12.0), Palette.NITRO_CYAN if fresh else Palette.NITRO_CYAN.darkened(0.45))


# --- Smoke ------------------------------------------------------------------

func _draw_rich() -> void:
	_road(150.0)
	for lane in 2:
		_ghost = lane == 0
		var car := Vector2(182.0, 38.0 + 72.0 * float(lane))
		var at := Vector2(78.0, car.y)
		var hp := 1.0 - _phase(0.05, 0.9) * (0.35 if _ghost else 1.2)
		if _ghost:
			_trail(car - Vector2(14.0, 0.0), 150.0, 9.0, 10, 7.0, 0.8)
		else:
			_trail(car - Vector2(14.0, 0.0), 150.0, 20.0, 40, 14.0, 0.75)
		if hp > 0.0:
			_raider(at, 0.0, hp)
		else:
			_wreck(at, _phase(0.77, 0.98))
		_car(car)
	_ghost = false


func _draw_fan() -> void:
	_road(150.0)
	for lane in 2:
		_ghost = lane == 0
		var car := Vector2(182.0, 24.0 if _ghost else 94.0)
		_trail(car - Vector2(14.0, 0.0), 150.0, 7.0 if _ghost else 46.0, 12 if _ghost else 44, 7.0 if _ghost else 11.0, 0.7)
		if not _ghost:
			var push := _phase(0.35, 0.8)
			for i in 2:
				var y := -16.0 if i == 0 else 20.0
				_raider(car + Vector2(-66.0 - 90.0 * push * push, y * (1.0 + 0.6 * push)), push * (-1.2 if i == 0 else 1.0), -1.0)
			_place(car - Vector2(18.0, 0.0), _t * 14.0)
			for b in 4:
				draw_line(Vector2.ZERO, Vector2.from_angle(float(b) * PI * 0.5) * 10.0, Palette.METAL_DARK, 4.0)
			_place(Vector2.ZERO)
		_car(car)
	_ghost = false


func _draw_linger() -> void:
	# Both cars have gone by; what they left is what matters.
	for lane in 2:
		_ghost = lane == 0
		var y := 42.0 + 64.0 * float(lane)
		var head := 10.0 + 260.0 * _phase(0.0, 0.4)
		var life := 0.28 if _ghost else 0.62
		for i in 22:
			var x := 8.0 + 9.8 * float(i)
			var age := _u - (x - 10.0) / 260.0 * 0.4
			if age <= 0.0 or age >= life:
				continue
			var k := age / life
			_puff(Vector2(x, y + 9.0 * (_noise(i) - 0.5)), 8.0 + 6.0 * minf(1.0, age * 8.0), i, 0.72 * (1.0 - k * k * k))
		_car(Vector2(head, y))
	_ghost = false


# A raider that dies in it goes off, and takes the ones around it along.
func _draw_ember() -> void:
	var a := Vector2(96.0, 76.0)
	var b := Vector2(146.0, 52.0)
	var c := Vector2(138.0, 108.0)
	_cloud(Vector2(88.0, 78.0), 50.0)
	var hp := 1.0 - _phase(0.12, 0.46)
	var coat := SmokeMixtures.by_mask(SmokeMixtures.BIT_EMBER).color
	if hp > 0.0:
		_raider(a - Vector2(90.0 * (1.0 - _phase(0.0, 0.2)), 0.0), 0.0, hp, coat if _u > 0.14 else Color.TRANSPARENT)
	var caught := _phase(0.5, 0.55)
	if _u < 0.62:
		_raider(b, 0.3, 1.0 - caught)
		_raider(c, -0.3, 1.0 - caught)
	_wreck(a, _phase(0.46, 0.8))
	_blast(a, 62.0, _phase(0.46, 0.78))
	_wreck(b, _phase(0.62, 0.95))
	_wreck(c, _phase(0.62, 0.95))


# It clings: the raider drives out the far side and still dies of it.
func _draw_toxic() -> void:
	var green := SmokeMixtures.by_mask(SmokeMixtures.BIT_TOXIC).color
	_cloud(Vector2(62.0, 76.0), 38.0)
	var at := Vector2(-16.0 + 206.0 * _phase(0.0, 0.8), 76.0)
	var hp := 1.0 - 0.3 * _phase(0.16, 0.42) - 0.7 * _phase(0.42, 0.8)
	var coated := _u > 0.2
	if coated and hp > 0.0:
		for i in 7:
			var k := fposmod(float(i) / 7.0 + _t * 1.2, 1.0)
			_dot(at + Vector2(-34.0 * k, 9.0 * (_noise(i) - 0.5) - 8.0 * k), 4.0 * (1.0 - k) + 1.0, green, 0.8)
	if hp > 0.0:
		_raider(at, 0.0, hp, green if coated else Color.TRANSPARENT)
	_wreck(Vector2(190.0, 76.0), _phase(0.8, 0.98), green)


# Every so often a bolt, and it jumps to the next raider.
func _draw_static() -> void:
	var violet := SmokeMixtures.by_mask(SmokeMixtures.BIT_STATIC).color
	var a := Vector2(82.0, 84.0)
	var b := Vector2(172.0, 62.0)
	_cloud(Vector2(82.0, 82.0), 48.0)
	var hits := 0
	for at_u: float in [0.25, 0.5, 0.75]:
		if _u >= at_u:
			hits += 1
	var hp := 1.0 - 0.33 * float(hits)
	if hp > 0.05:
		_raider(a, 0.0, hp, violet)
		_raider(b, 0.2, hp)
	_wreck(a, _phase(0.76, 0.98))
	_wreck(b, _phase(0.76, 0.98))
	for i in 4:
		if hp > 0.05 and _noise(int(_t * 14.0) + i * 3) > 0.45:
			var spark := a + Vector2.from_angle(_noise(int(_t * 14.0) + i) * TAU) * 17.0
			draw_line(spark, spark + Vector2.from_angle(_noise(i + int(_t * 14.0)) * TAU) * 7.0, Color.WHITE, 1.8)
	for at_u: float in [0.25, 0.5, 0.75]:
		var k := (_u - at_u) / 0.12
		if k >= 0.0 and k < 1.0:
			_bolt(a + Vector2(-8.0, -84.0), a, violet, 1.0 - k)
			_bolt(a, b, violet, 1.0 - k)
			_ring(a, 10.0 + 14.0 * k, Color.WHITE, 2.0, 1.0 - k)


# Slower, slower, solid; then anything that hits it breaks it to pieces.
func _draw_coolant() -> void:
	_cloud(Vector2(94.0, 76.0), 50.0)
	var ease_in := 1.0 - pow(1.0 - _phase(0.0, 0.42), 2.6)
	var a := Vector2(-16.0 + 112.0 * ease_in, 76.0)
	var b := Vector2(136.0, 104.0)
	var ice := _phase(0.18, 0.44)
	var hit := _u >= 0.68
	if not hit:
		_raider(a, 0.0, 0.8, Color.TRANSPARENT, ice)
	_raider(b, 0.4, 1.0 if _u < 0.74 else 0.45)
	var shot := _phase(0.56, 0.68)
	if shot > 0.0 and shot < 1.0:
		_shot(Vector2(224.0, 40.0).lerp(a, shot), PI + 0.3, 1.4)
	var k := _phase(0.68, 0.94)
	if k > 0.0 and k < 1.0:
		for i in 14:
			var dir := Vector2.from_angle(float(i) / 14.0 * TAU + _noise(i))
			var tip := a + dir * (10.0 + 50.0 * sqrt(k))
			draw_line(tip, tip + dir * 11.0 * (1.0 - k), Color(0.86, 0.98, 1.0, 1.0 - k), 4.0)
		_ring(a, 54.0 * sqrt(k), Color.WHITE, 2.0, 1.0 - k)


# --- Armory -----------------------------------------------------------------

func _draw_hotloads() -> void:
	for lane in 2:
		_ghost = lane == 0
		var y := 44.0 + 64.0 * float(lane)
		var fly := _phase(0.12, 0.4)
		var hit := _phase(0.4, 0.5)
		var target := Vector2(178.0, y)
		_car(Vector2(34.0, y))
		_raider(target, PI, 1.0 - hit * (0.25 if _ghost else 0.75))
		if fly > 0.0 and fly < 1.0:
			_shot(Vector2(52.0, y).lerp(target, fly), 0.0, 1.0 if _ghost else 2.2, BULLET if _ghost else FIRE)
		_blast(target, 10.0 if _ghost else 24.0, _phase(0.4, 0.62))
	_ghost = false


func _draw_beltfeed() -> void:
	for lane in 2:
		_ghost = lane == 0
		var y := 44.0 + 64.0 * float(lane)
		var gap := 62.0 if _ghost else 20.0
		for i in 9:
			var x := 52.0 + gap * float(i) + fposmod(_t * 130.0, gap)
			if x < 168.0:
				_shot(Vector2(x, y), 0.0, 1.2)
		_car(Vector2(34.0, y))
		_raider(Vector2(182.0, y), PI, 1.0 - _u * (0.3 if _ghost else 0.95))
	_ghost = false


func _draw_overbore() -> void:
	var c := Vector2(112.0, 78.0)
	var hit := _u > 0.45
	for i in 5:
		var at := c + Vector2.from_angle(float(i) * 1.3 + 0.3) * (16.0 if i == 0 else 44.0)
		if not hit:
			_raider(at, float(i), -1.0)
		_wreck(at, _phase(0.45, 0.85))
	_dashed_ring(c, 24.0, Palette.PAPER, 0.8)
	var drop := _phase(0.2, 0.42)
	if drop > 0.0 and drop < 1.0:
		_dot(c - Vector2(0.0, 60.0 * (1.0 - drop)), 6.0, Palette.CACTUS_DARK)
	_blast(c, 64.0, _phase(0.42, 0.8))


func _draw_dynamo() -> void:
	var sliding := fmod(_t, LOOP * 2.0) > LOOP
	var c := Vector2(112.0, 78.0)
	var a := _t * TAU / LOOP
	var at := c + Vector2.from_angle(a) * 36.0
	var heading := a + PI * 0.5
	if sliding:
		for i in 16:
			var back := a - 0.12 * float(i + 1)
			_puff(c + Vector2.from_angle(back) * (38.0 + 3.0 * _noise(i)), 7.0 + 0.6 * float(i), i, 0.7 * (1.0 - float(i) / 16.0))
	var gap := 15.0 if sliding else 52.0
	for side: float in [0.0, 2.1, 4.2]:
		for i in 9:
			var r := 20.0 + gap * float(i) + fposmod(_t * 120.0, gap)
			if r < 130.0:
				_shot(at + Vector2.from_angle(a + side) * r, a + side, 1.0)
	_car(at, heading - (0.75 if sliding else 0.0), 0.95)


func _draw_salvo() -> void:
	for lane in 2:
		_ghost = lane == 0
		var y := 34.0 + 66.0 * float(lane)
		var shots := 1 + (tier - 1 if _ghost else tier)
		for i in shots:
			var dy := (float(i) - float(shots - 1) * 0.5) * 13.0
			for j in 3:
				var x := 52.0 + 56.0 * float(j) + fposmod(_t * 120.0, 56.0)
				_shot(Vector2(x, y + dy), 0.0, 1.25)
			_place(Vector2(38.0, y + dy))
			draw_rect(Rect2(0.0, -2.5, 16.0, 5.0), _tint(Palette.METAL_DARK))
			_place(Vector2.ZERO)
		_car(Vector2(30.0, y))
	_ghost = false


# --- Weapons ----------------------------------------------------------------

func _draw_gun() -> void:
	var c := Vector2(112.0, 75.0)
	var barrels: int = Upgrades.GUN_BARRELS[tier] + (Upgrades.LEAD_STORM_BARRELS if evolved else 0)
	var spin := 2.4
	var gap := 190.0 / float(Upgrades.GUN_FIRE_RATE[tier]) * (0.8 if evolved else 1.0)
	for b in barrels:
		var a := _t * spin + float(b) / float(barrels) * TAU
		for i in 14:
			var r := 16.0 + gap * float(i) + fposmod(_t * 150.0, gap)
			if r > 130.0:
				break
			var aim := a - r / 150.0 * spin
			_shot(c + Vector2.from_angle(aim) * r, aim, 1.4 if evolved else 1.0, FIRE if evolved else BULLET)
	for i in 4:
		var at := c + Vector2.from_angle(0.6 + float(i) * 1.55) * Vector2(88.0, 54.0)
		var hp := 1.0 - fposmod(_u + _noise(i), 1.0)
		_raider(at, (c - at).angle(), hp)
	_car(c)


func _draw_ram() -> void:
	var hit := 0.4
	var x := 20.0 + 130.0 * _phase(0.0, hit) + 34.0 * _phase(hit, 1.0)
	var car := Vector2(x, 80.0)
	var from := Vector2(178.0, 80.0)
	if _u < hit:
		_raider(from, PI, 1.0)
	else:
		var k := _phase(hit, 0.85)
		var at := from + Vector2(70.0 * k, -86.0 * k)
		_raider(at, PI + k * 9.0, 0.0)
		for i in 7:
			var dir := Vector2.from_angle(float(i) - 3.0 + _noise(i))
			var spark := from + dir * 40.0 * k
			draw_line(spark, spark + dir * 8.0, Color(FIRE_CORE, 1.0 - k), 2.5)
	if evolved:
		var k := _phase(hit, 0.72)
		if k > 0.0 and k < 1.0:
			_ring(from, 76.0 * sqrt(k), Color.WHITE, 6.0 * (1.0 - k) + 1.0, 1.0 - k)
		for i in 2:
			var home := Vector2(150.0, 28.0 if i == 0 else 128.0)
			var away := _phase(hit + 0.05, 0.8)
			_raider(home + Vector2(26.0, -26.0 if i == 0 else 26.0) * away, away * 4.0, 1.0 - 0.6 * minf(1.0, away * 4.0))
	_car(car)
	var w := 11.0 + 1.6 * float(tier)
	_place(car)
	draw_colored_polygon(PackedVector2Array([Vector2(16, -w), Vector2(22, -w), Vector2(33, 0), Vector2(22, w), Vector2(16, w)]), Palette.METAL_DARK)
	draw_line(Vector2(22, -w), Vector2(33, 0), Palette.CAR_STRIPE_ALT, 2.5)
	draw_line(Vector2(33, 0), Vector2(22, w), Palette.CAR_STRIPE_ALT, 2.5)
	_place(Vector2.ZERO)


func _mine(at: Vector2) -> void:
	for i in 8:
		var d := Vector2.from_angle(float(i) * PI * 0.25)
		draw_line(at + d * 5.0, at + d * 9.0, Palette.METAL_DARK, 2.5)
	_dot(at, 6.5, Palette.METAL_DARK)
	_dot(at, 2.8, Palette.TAIL_LIGHT if fmod(_t, 0.4) < 0.25 else Palette.RUST_DARK)


func _draw_mines() -> void:
	_road(110.0)
	var chaser := Vector2(46.0, 118.0 if evolved else 75.0)
	var hit := 0.7
	var car := Vector2(178.0, 75.0)
	for i in 3:
		var x := 160.0 - 178.0 * _u + 62.0 * float(i)
		var at := Vector2(x, 75.0)
		if x > 160.0:
			continue
		if i == 0:
			if _u >= hit:
				continue
			if evolved:
				at.y = lerpf(75.0, chaser.y, pow(_phase(0.2, hit), 1.5))
				for j in 4:
					_dot(at + Vector2(9.0 + 5.0 * float(j), -3.0 * float(j)), 2.0, Palette.SAND_LIGHT, 0.7 * _phase(0.2, 0.3))
		_mine(at)
	if _u < hit:
		_raider(chaser, 0.0, 1.0)
	_wreck(chaser, _phase(hit, 0.98))
	_blast(chaser, 22.0 + 6.0 * float(Upgrades.MINE_RADIUS[tier]) * 0.9, _phase(hit, 0.96))
	_car(car)


func _draw_grenades() -> void:
	var from := Vector2(40.0, 104.0)
	var to := Vector2(158.0, 74.0)
	var fly := _phase(0.05, 0.42)
	var hit := 0.42
	var radius := 9.0 * float(Upgrades.GRENADE_RADIUS[tier])
	for i in 3:
		var at := to + [Vector2(-8.0, 6.0), Vector2(26.0, -20.0), Vector2(30.0, 24.0)][i] as Vector2
		if _u < hit + 0.04:
			_raider(at, 0.4 * float(i), -1.0)
		_wreck(at, _phase(hit + 0.04, 0.82))
	_car(from, -0.25)
	if fly > 0.0 and fly < 1.0:
		var ground := from.lerp(to, fly)
		_dot(ground, 5.0, Palette.INK, 0.35)
		var up := ground - Vector2(0.0, sin(fly * PI) * 58.0)
		_dot(up, 6.5, Palette.CACTUS_DARK)
		_dot(up - Vector2(2.0, 2.0), 2.2, Palette.CACTUS.lightened(0.4))
	_blast(to, radius, _phase(hit, 0.72))
	if evolved:
		for i in Upgrades.CLUSTER_COUNT:
			var out := to + Vector2.from_angle(float(i) / 6.0 * TAU) * Vector2(52.0, 42.0)
			var k := _phase(hit + 0.03, 0.64)
			if k > 0.0 and k < 1.0:
				_dot(to.lerp(out, k) - Vector2(0.0, sin(k * PI) * 18.0), 4.0, Palette.CACTUS_DARK)
			_blast(out, 22.0, _phase(0.64 + 0.015 * float(i), 0.92))


func _net_mesh(at: Vector2, radius: float) -> void:
	for i in 5:
		var o := (float(i) - 2.0) / 2.5
		var half := sqrt(1.0 - o * o) * radius
		draw_line(at + Vector2(o * radius, -half), at + Vector2(o * radius, half), Palette.ROPE_LIGHT.lightened(0.35), 1.6)
		draw_line(at + Vector2(-half, o * radius), at + Vector2(half, o * radius), Palette.ROPE_LIGHT.lightened(0.35), 1.6)
	_ring(at, radius, Palette.ROPE_LIGHT.lightened(0.35), 2.5)


func _draw_net() -> void:
	var from := Vector2(36.0, 78.0)
	var to := Vector2(154.0, 76.0)
	var fly := _phase(0.08, 0.34)
	var radius := 4.6 * float(Upgrades.NET_RADIUS[tier])
	var caught := _u >= 0.34
	var acid := SmokeMixtures.by_mask(SmokeMixtures.BIT_TOXIC).color
	var hp := 1.0 - _phase(0.36, 0.86) if evolved else -1.0
	for i in 2:
		var at := to + Vector2(-9.0 + 18.0 * float(i), -12.0 + 24.0 * float(i))
		if caught:
			at += Vector2(sin(_t * 32.0 + float(i)), cos(_t * 29.0)) * 1.3
		else:
			at.x += 60.0 * (1.0 - _phase(0.0, 0.34))
		if not evolved or hp > 0.0:
			_raider(at, PI + 0.3 * float(i), hp, acid if evolved and caught else Color.TRANSPARENT)
		_wreck(at, _phase(0.86, 1.0) if evolved else 0.0, acid)
	_car(from)
	if fly > 0.0:
		if evolved and caught:
			_dot(to, radius, acid, 0.35)
		_net_mesh(from.lerp(to, fly), lerpf(8.0, radius, fly))


func _draw_oil() -> void:
	_road(120.0)
	var car := Vector2(182.0, 75.0)
	var w := 6.0 * float(Upgrades.OIL_WIDTH[tier])
	for i in 26:
		var x := 164.0 - 7.0 * float(i)
		_dot(Vector2(x, 75.0 + 5.0 * (_noise(i) - 0.5)), w * (0.85 + 0.3 * _noise(i + 8)), Color("#17131a"), 0.95)
	if evolved:
		for i in 40:
			var k := fposmod(_noise(i) + _t * 1.6, 1.0)
			var x := 156.0 - 170.0 * _noise(i + 70)
			_dot(Vector2(x, 75.0 + w * (_noise(i + 33) - 0.5) * 1.8 - 14.0 * k), 9.0 * (1.0 - k) + 2.0, FIRE if i % 3 else FIRE_CORE, 0.85 * (1.0 - k))
	else:
		for i in 6:
			var x := 150.0 - fposmod(_t * 120.0 + 28.0 * float(i), 170.0)
			_dot(Vector2(x, 72.0), 2.4, Color("#8d7fd0"), 0.7)
	var slide := _phase(0.25, 0.95)
	var at := Vector2(30.0 + 50.0 * _phase(0.0, 0.25) - 40.0 * slide, 75.0 + 46.0 * slide * slide)
	if evolved:
		if _u < 0.75:
			_raider(at, slide * 9.0, 1.0 - _phase(0.25, 0.75), Color.TRANSPARENT, 0.0, slide > 0.0)
		_wreck(at, _phase(0.75, 0.98))
	else:
		_raider(at, slide * 13.0, -1.0)
	_car(car)


func _draw_flamethrower() -> void:
	var car := Vector2(36.0, 78.0)
	var reach := 7.4 * float(Upgrades.FLAME_RANGE[tier]) * (1.2 if evolved else 1.0)
	_flames(car + Vector2(18.0, 0.0), 0.0, reach, float(Upgrades.FLAME_ARC[tier]) * (1.35 if evolved else 1.0))
	for i in 2:
		var at := car + Vector2(78.0 + 34.0 * float(i), -14.0 + 34.0 * float(i))
		var dead := 0.55 + 0.12 * float(i)
		if _u < dead:
			_raider(at, PI, 1.0 - _phase(0.1, dead), Color.TRANSPARENT, 0.0, true)
		_wreck(at, _phase(dead, 0.98))
		if evolved:
			_blast(at, 44.0, _phase(dead, dead + 0.28))
	_car(car)


func _blade(at: Vector2, radius: float) -> void:
	_place(at, _t * 16.0)
	var pts := PackedVector2Array()
	for i in 20:
		pts.append(Vector2.from_angle(float(i) / 20.0 * TAU) * (radius if i % 2 == 0 else radius * 0.76))
	draw_colored_polygon(pts, Color("#d5d9de"))
	draw_circle(Vector2.ZERO, radius * 0.35, Palette.METAL_DARK)
	_place(Vector2.ZERO)


func _draw_saws() -> void:
	var c := Vector2(112.0, 75.0)
	var orbit := 8.2 * float(Upgrades.SAW_ORBIT[tier])
	var blades: int = Upgrades.SAW_COUNT[tier]
	_dashed_ring(c, orbit, Palette.PAPER, 0.25)
	for i in 3:
		var dir := Vector2.from_angle(0.5 + float(i) * TAU / 3.0)
		var at := c + dir * lerpf(118.0, orbit, _phase(0.0, 0.55))
		if _u < 0.58:
			_raider(at, dir.angle() + PI, 1.0)
		_wreck(at, _phase(0.58, 0.92))
	for i in blades:
		_blade(c + Vector2.from_angle(_t * 3.4 + float(i) / float(blades) * TAU) * orbit, 10.0)
	if evolved:
		for i in blades:
			_blade(c + Vector2.from_angle(-_t * 3.0 + float(i) / float(blades) * TAU) * orbit * 1.5, 10.0)
	_car(c)


func _draw_coil() -> void:
	var c := Vector2(112.0, 75.0) if not evolved else Vector2(182.0, 75.0)
	var struck: int = Upgrades.COIL_JUMPS[tier]
	var glow := Color("#9fdcff")
	var spots: Array[Vector2] = []
	if evolved:
		_road(120.0)
		_trail(c - Vector2(14.0, 0.0), 190.0, 42.0, 40, 13.0, 0.7)
		for i in Upgrades.THUNDERHEAD_STRIKES:
			spots.append(Vector2(30.0 + 27.0 * float(i), 48.0 + 54.0 * float(i % 2)))
	else:
		for i in struck:
			spots.append(c + Vector2.from_angle(-0.7 + float(i) * 1.18) * Vector2(82.0, 50.0))
	var cycle := fposmod(_u * 2.0, 1.0)
	var flash := clampf((cycle - 0.45) / 0.3, 0.0, 1.0)
	var hits := int(_u > 0.225) + int(_u > 0.725)
	for i in spots.size():
		_raider(spots[i], 0.0 if evolved else (c - spots[i]).angle(), 1.0 - 0.45 * float(hits))
	if cycle > 0.2 and cycle < 0.45:
		_ring(c, 24.0 * (1.0 - (cycle - 0.2) * 3.0), glow, 2.5, 0.9)
	if flash > 0.0 and flash < 1.0:
		var from := c
		for spot in spots:
			if evolved:
				_bolt(spot - Vector2(6.0, 64.0), spot, SmokeMixtures.by_mask(SmokeMixtures.BIT_STATIC).color, 1.0 - flash)
			else:
				_bolt(from, spot, glow, 1.0 - flash)
				from = spot
			_ring(spot, 8.0 + 12.0 * flash, Color.WHITE, 2.0, 1.0 - flash)
	_car(c)


func _rocket(at: Vector2, angle: float, sc: float = 1.0) -> void:
	_place(at, angle, sc)
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(-17.0 - 5.0 * absf(sin(_t * 40.0)), 0.0), Vector2(-8, 3)]), FIRE_CORE)
	draw_rect(Rect2(-9.0, -3.0, 14.0, 6.0), Palette.CAR_BODY)
	draw_colored_polygon(PackedVector2Array([Vector2(5, -3), Vector2(12, 0), Vector2(5, 3)]), Palette.CAR_STRIPE)
	_place(Vector2.ZERO)


func _draw_rockets() -> void:
	var from := Vector2(34.0, 100.0)
	var count: int = 1 if evolved else Upgrades.ROCKET_COUNT[tier]
	var hit := 0.5
	for i in count:
		var to := Vector2(178.0 - 16.0 * float(i % 2), 46.0 + 38.0 * float(i))
		if evolved:
			to = Vector2(164.0, 66.0)
		var bend := Vector2(70.0, 2.0 + 46.0 * float(i))
		var fly := _phase(0.05 + 0.03 * float(i), hit)
		if _u < hit:
			_raider(to, PI, 1.0)
		if fly > 0.0 and fly < 1.0:
			var p := from.lerp(bend, fly).lerp(bend.lerp(to, fly), fly)
			var ahead := from.lerp(bend, fly + 0.01).lerp(bend.lerp(to, fly + 0.01), fly + 0.01)
			for j in 6:
				var b := maxf(0.0, fly - 0.03 * float(j + 1))
				_dot(from.lerp(bend, b).lerp(bend.lerp(to, b), b), 3.0 + 0.7 * float(j), Palette.PAPER, 0.5 - 0.07 * float(j))
			_rocket(p, (ahead - p).angle(), 1.7 if evolved else 1.0)
		_wreck(to, _phase(hit, 0.95))
		_blast(to, 74.0 if evolved else 7.5 * float(Upgrades.ROCKET_RADIUS[tier]), _phase(hit, 0.85))
		if evolved and _u > hit:
			for j in 16:
				var k := fposmod(_noise(j) + _t * 1.8, 1.0)
				_dot(to + Vector2((_noise(j + 9) - 0.5) * 84.0, (_noise(j + 21) - 0.5) * 60.0 - 12.0 * k), 9.0 * (1.0 - k), FIRE if j % 3 else FIRE_CORE, 0.9 * (1.0 - _phase(0.85, 1.0)))
	_car(from, -0.4)


# --- Fillers ----------------------------------------------------------------

func _draw_patch() -> void:
	var c := Vector2(112.0, 88.0)
	_car(c, 0.0, 1.8)
	var fill := _phase(0.2, 0.7)
	_bar(Vector2(c.x, 34.0), 96.0, 0.35 + 0.35 * fill, HP_CAR)
	for i in 6:
		var k := fposmod(float(i) / 6.0 + _t * 0.7, 1.0)
		var at := c + Vector2((_noise(i) - 0.5) * 80.0, 20.0 - 60.0 * k)
		for d: Vector2 in [Vector2(5, 0), Vector2(0, 5)]:
			draw_line(at - d, at + d, Color(HP_CAR, 1.0 - k), 3.5)


func _draw_overtune() -> void:
	var car := Vector2(150.0, 100.0)
	_road(120.0)
	_trail(car - Vector2(14.0, 0.0), 150.0, 20.0, 26, 11.0)
	for i in 5:
		_shot(car + Vector2.from_angle(-0.5) * (22.0 + 24.0 * float(i) + fposmod(_t * 110.0, 24.0)), -0.5, 1.1)
	_car(car)
	for i in 3:
		var k := fposmod(float(i) / 3.0 + _t * 0.6, 1.0)
		var at := Vector2(66.0, 76.0 - 56.0 * k)
		draw_polyline(PackedVector2Array([at + Vector2(-14, 10), at, at + Vector2(14, 10)]), Color(Upgrades.CATEGORY_COLORS["tune"], sin(k * PI)), 6.0)


# --- Emblems ----------------------------------------------------------------

static func _hexagon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(c + Vector2.from_angle(float(i) * PI / 3.0) * r)
	ci.draw_colored_polygon(pts, color)


static func star(ci: CanvasItem, c: Vector2, r: float, color: Color, filled := true) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(float(i) * PI / 5.0 - PI * 0.5) * (r if i % 2 == 0 else r * 0.45))
	if filled:
		ci.draw_colored_polygon(pts, color)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, color, maxf(1.2, r * 0.18), true)


static func _poly(ci: CanvasItem, c: Vector2, r: float, points: Array, color: Color) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in points:
		pts.append(c + p * r)
	ci.draw_colored_polygon(pts, color)


static func _strokes(ci: CanvasItem, c: Vector2, r: float, points: Array, color: Color, width := 0.24) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in points:
		pts.append(c + p * r)
	ci.draw_polyline(pts, color, r * width, true)


static func _lump(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_circle(c + Vector2(-0.48, 0.18) * r, r * 0.46, color)
	ci.draw_circle(c + Vector2(0.50, 0.20) * r, r * 0.44, color)
	ci.draw_circle(c + Vector2(-0.12, -0.26) * r, r * 0.54, color)
	ci.draw_circle(c + Vector2(0.24, 0.06) * r, r * 0.52, color)
	ci.draw_circle(c + Vector2(-0.08, 0.26) * r, r * 0.42, color)


static func _flame(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	_poly(ci, c, r, [
		Vector2(0.05, -1.0), Vector2(0.45, -0.35), Vector2(0.62, 0.2), Vector2(0.42, 0.72), Vector2(0.0, 0.9),
		Vector2(-0.42, 0.72), Vector2(-0.62, 0.2), Vector2(-0.38, -0.12), Vector2(-0.18, 0.05),
	], color)


static func _spark(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	_poly(ci, c, r, [Vector2(0.25, -1.0), Vector2(-0.55, 0.15), Vector2(-0.05, 0.15)], color)
	_poly(ci, c, r, [Vector2(-0.25, 1.0), Vector2(0.55, -0.15), Vector2(0.05, -0.15)], color)


# The still symbol of an upgrade, about `r` in radius. An evolution is drawn as
# the weapon it came from.
static func emblem(ci: CanvasItem, id: String, c: Vector2, r: float, color: Color) -> void:
	var ink := Palette.INK
	match id:
		"engine":
			for i in 2:
				_strokes(ci, c + Vector2(0.0, 0.42 * r * float(i * 2 - 1)), r, [Vector2(-0.7, 0.4), Vector2(0.0, -0.3), Vector2(0.7, 0.4)], color, 0.28)
		"gearing":
			ci.draw_arc(c + Vector2(0.0, 0.25 * r), r * 0.85, PI, TAU, 20, color, r * 0.22, true)
			ci.draw_line(c + Vector2(0.0, 0.25 * r), c + Vector2(0.5, -0.32) * r, color, r * 0.2, true)
			ci.draw_circle(c + Vector2(0.0, 0.25 * r), r * 0.18, color)
		"steering":
			ci.draw_arc(c, r * 0.8, 0.0, TAU, 26, color, r * 0.22, true)
			for a: float in [0.0, PI, PI * 0.5]:
				ci.draw_line(c, c + Vector2.from_angle(a) * r * 0.75, color, r * 0.2, true)
			ci.draw_circle(c, r * 0.24, color)
		"armor":
			_poly(ci, c, r, [Vector2(-0.75, -0.75), Vector2(0.75, -0.75), Vector2(0.75, 0.1), Vector2(0.0, 0.95), Vector2(-0.75, 0.1)], color)
			for x: float in [-0.45, 0.45]:
				ci.draw_circle(c + Vector2(x, -0.45) * r, r * 0.12, ink)
		"magnet":
			ci.draw_arc(c + Vector2(0.0, -0.1 * r), r * 0.55, PI, TAU, 16, color, r * 0.38, true)
			for x: float in [-0.55, 0.55]:
				ci.draw_rect(Rect2(c + Vector2(x - 0.19, -0.12) * r, Vector2(0.38, 0.5) * r), color)
				ci.draw_rect(Rect2(c + Vector2(x - 0.19, 0.44) * r, Vector2(0.38, 0.32) * r), Palette.PAPER)
		"sifter":
			_hexagon(ci, c + Vector2(-0.3, 0.2) * r, r * 0.6, color)
			ci.draw_circle(c + Vector2(-0.3, 0.2) * r, r * 0.24, ink)
			_strokes(ci, c, r, [Vector2(0.62, -0.85), Vector2(0.62, -0.15)], color)
			_strokes(ci, c, r, [Vector2(0.27, -0.5), Vector2(0.97, -0.5)], color)
		"overdrive":
			ci.draw_rect(Rect2(c + Vector2(-0.1, -0.42) * r, Vector2(0.95, 0.84) * r), color)
			_poly(ci, c, r, [Vector2(-0.2, -0.35), Vector2(-1.0, 0.0), Vector2(-0.2, 0.35)], Palette.NITRO_CYAN)
		"rich":
			_lump(ci, c + Vector2(0.18, -0.16) * r, r * 0.85, color.darkened(0.35))
			_lump(ci, c + Vector2(-0.12, 0.2) * r, r * 0.85, color)
		"fan":
			for i in 3:
				var a := float(i) * TAU / 3.0 - PI * 0.5
				ci.draw_circle(c + Vector2.from_angle(a) * r * 0.52, r * 0.38, color)
			ci.draw_circle(c, r * 0.26, color)
			ci.draw_circle(c, r * 0.13, ink)
		"linger":
			_lump(ci, c, r, color)
			ci.draw_arc(c, r * 0.42, 0.0, TAU, 18, ink, r * 0.13, true)
			_strokes(ci, c, r, [Vector2(0.0, -0.26), Vector2(0.0, 0.0), Vector2(0.2, 0.08)], ink, 0.13)
		"ember", "toxic", "static", "coolant":
			_lump(ci, c, r, SmokeMixtures.by_mask(SmokeMixtures.compound_bit(id)).color)
			match id:
				"ember": _flame(ci, c, r * 0.5, ink)
				"static": _spark(ci, c, r * 0.58, ink)
				"toxic":
					ci.draw_circle(c + Vector2(0.0, -0.1) * r, r * 0.34, ink)
					ci.draw_rect(Rect2(c + Vector2(-0.18, 0.1) * r, Vector2(0.36, 0.32) * r), ink)
					var hole := SmokeMixtures.by_mask(SmokeMixtures.BIT_TOXIC).color
					for x: float in [-0.13, 0.13]:
						ci.draw_circle(c + Vector2(x, -0.08) * r, r * 0.1, hole)
				"coolant":
					for i in 3:
						var d := Vector2.from_angle(float(i) * PI / 3.0 + PI * 0.5) * r * 0.48
						ci.draw_line(c - d, c + d, ink, r * 0.14, true)
		"hotloads":
			_poly(ci, c, r, [Vector2(-0.35, 0.9), Vector2(-0.35, -0.1), Vector2(0.0, -0.95), Vector2(0.35, -0.1), Vector2(0.35, 0.9)], color)
			ci.draw_rect(Rect2(c + Vector2(-0.35, 0.3) * r, Vector2(0.7, 0.14) * r), ink)
		"beltfeed":
			for i in 3:
				var x := -0.62 + 0.62 * float(i)
				_poly(ci, c, r, [Vector2(x - 0.2, 0.75), Vector2(x - 0.2, -0.25), Vector2(x, -0.75), Vector2(x + 0.2, -0.25), Vector2(x + 0.2, 0.75)], color)
			ci.draw_rect(Rect2(c + Vector2(-0.9, 0.18) * r, Vector2(1.8, 0.2) * r), ink)
		"overbore":
			ci.draw_circle(c, r * 0.3, color)
			ci.draw_arc(c, r * 0.8, 0.0, TAU, 26, color, r * 0.2, true)
		"dynamo":
			ci.draw_arc(c, r * 0.78, -0.4, PI * 1.35, 24, color, r * 0.2, true)
			_poly(ci, c + Vector2.from_angle(-0.4) * r * 0.78, r, [Vector2(-0.34, 0.05), Vector2(0.3, 0.14), Vector2(0.02, -0.42)], color)
			_spark(ci, c, r * 0.48, color)
		"salvo":
			for y: float in [-0.4, 0.4]:
				_strokes(ci, c, r, [Vector2(-0.85, y), Vector2(0.4, y)], color, 0.26)
				_poly(ci, c, r, [Vector2(0.3, y - 0.34), Vector2(0.95, y), Vector2(0.3, y + 0.34)], color)
		"gun":
			ci.draw_circle(c, r * 0.24, color)
			for i in 9:
				ci.draw_circle(c + Vector2.from_angle(float(i) * 0.75) * r * (0.36 + 0.065 * float(i)), r * (0.09 + 0.012 * float(i)), color)
		"ram":
			_poly(ci, c, r, [Vector2(-0.15, -0.95), Vector2(0.9, 0.0), Vector2(-0.15, 0.95), Vector2(-0.6, 0.95), Vector2(0.2, 0.0), Vector2(-0.6, -0.95)], color)
		"mines":
			for i in 8:
				var d := Vector2.from_angle(float(i) * PI * 0.25)
				ci.draw_line(c + d * r * 0.5, c + d * r * 0.98, color, r * 0.2, true)
			ci.draw_circle(c, r * 0.62, color)
			ci.draw_circle(c, r * 0.24, Palette.CAR_STRIPE)
		"grenades":
			ci.draw_circle(c + Vector2(0.0, 0.22) * r, r * 0.68, color)
			ci.draw_rect(Rect2(c + Vector2(-0.22, -0.75) * r, Vector2(0.44, 0.35) * r), color)
			_strokes(ci, c, r, [Vector2(0.1, -0.72), Vector2(0.72, -0.62), Vector2(0.86, -0.05)], color, 0.16)
			ci.draw_line(c + Vector2(-0.6, 0.22) * r, c + Vector2(0.6, 0.22) * r, ink, r * 0.1)
			ci.draw_line(c + Vector2(0.0, -0.4) * r, c + Vector2(0.0, 0.85) * r, ink, r * 0.1)
		"net":
			ci.draw_arc(c, r * 0.86, 0.0, TAU, 26, color, r * 0.16, true)
			for o: float in [-0.4, 0.0, 0.4]:
				var half := sqrt(0.74 - o * o)
				ci.draw_line(c + Vector2(o, -half) * r, c + Vector2(o, half) * r, color, r * 0.1, true)
				ci.draw_line(c + Vector2(-half, o) * r, c + Vector2(half, o) * r, color, r * 0.1, true)
		"oil":
			_poly(ci, c, r, [Vector2(0.0, -1.0), Vector2(0.42, -0.3), Vector2(-0.42, -0.3)], color)
			ci.draw_circle(c + Vector2(0.0, 0.25) * r, r * 0.66, color)
			ci.draw_arc(c + Vector2(0.0, 0.25) * r, r * 0.4, 0.4, 1.6, 8, ink, r * 0.12, true)
		"flamethrower":
			_flame(ci, c, r, color)
			_flame(ci, c + Vector2(0.0, 0.35) * r, r * 0.5, Palette.CAR_STRIPE)
		"saws":
			var pts: Array = []
			for i in 16:
				pts.append(Vector2.from_angle(float(i) / 16.0 * TAU) * (0.98 if i % 2 == 0 else 0.7))
			_poly(ci, c, r, pts, color)
			ci.draw_circle(c, r * 0.24, ink)
		"coil":
			_spark(ci, c, r, color)
		"rockets":
			_poly(ci, c, r, [Vector2(0.9, -0.9), Vector2(0.55, 0.05), Vector2(-0.25, 0.75), Vector2(-0.75, 0.25), Vector2(-0.05, -0.55)], color)
			_poly(ci, c, r, [Vector2(-0.55, 0.4), Vector2(-0.95, 0.95), Vector2(-0.4, 0.6)], Palette.CAR_STRIPE_ALT)
			ci.draw_circle(c + Vector2(0.32, -0.32) * r, r * 0.17, ink)
		"patch":
			ci.draw_rect(Rect2(c + Vector2(-0.25, -0.8) * r, Vector2(0.5, 1.6) * r), color)
			ci.draw_rect(Rect2(c + Vector2(-0.8, -0.25) * r, Vector2(1.6, 0.5) * r), color)
		"overtune":
			for i in 3:
				_strokes(ci, c + Vector2(0.0, 0.5 * r * float(i - 1)), r, [Vector2(-0.6, 0.25), Vector2(0.0, -0.25), Vector2(0.6, 0.25)], color, 0.2)
