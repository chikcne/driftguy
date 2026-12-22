class_name LoadoutStrip
extends Control

# Everything the car can carry, as a row of sockets: hexagons for weapons, round
# ones for smoke, square ones for mods. Under the level-up cards the selected
# upgrade blinks in the socket it would take; a full row speaks for itself.

const RADIUS := 21.0
const STEP := 50.0
const GROUP_GAP := 22.0
const HEIGHT := 62.0
const GROUPS := [Upgrades.SLOT_WEAPON, Upgrades.SLOT_SMOKE, Upgrades.SLOT_MOD]

var _levels: Dictionary = {}
var _preview: Upgrades.UpgradeDef = null
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sockets := Upgrades.WEAPON_SLOTS + Upgrades.SMOKE_SLOTS + Upgrades.MOD_SLOTS
	custom_minimum_size = Vector2(STEP * float(sockets) + GROUP_GAP * 2.0, HEIGHT)


func set_levels(levels: Dictionary) -> void:
	_levels = levels.duplicate()
	queue_redraw()


func set_preview(u: Upgrades.UpgradeDef) -> void:
	_preview = u
	_t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _preview != null and is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	# The strip shrinks rather than spill out of a narrow screen.
	var sc := minf(1.0, size.x / custom_minimum_size.x)
	draw_set_transform(Vector2((size.x - custom_minimum_size.x * sc) * 0.5, 0.0), 0.0, Vector2(sc, sc))
	var beat := 0.5 + 0.5 * cos(_t * 5.0)
	var x := STEP * 0.5
	for kind: String in GROUPS:
		var held := Upgrades.fitted(_levels, kind)
		for i in Upgrades.slot_limit(kind):
			var c := Vector2(x, RADIUS + 3.0)
			if i < held.size():
				_draw_held(held[i], kind, c, beat)
			elif i == held.size() and _is_new(kind):
				_socket(kind, c, UpgradeCard.accent_of(_preview), 0.4 + 0.6 * beat)
				UpgradeArt.emblem(self, _preview.id, c, 13.0, Color(UpgradeCard.accent_of(_preview), 0.3 + 0.7 * beat))
				_pips(c, 1, _preview.max_level, Color.WHITE)
			else:
				_socket(kind, c, UpgradeCard.EMPTY, 1.0)
			x += STEP
		x += GROUP_GAP


# Whether the previewed upgrade would take an empty socket of this kind.
func _is_new(kind: String) -> bool:
	return _preview != null and _preview.slot() == kind and int(_levels.get(_preview.id, 0)) == 0


func _draw_held(u: Upgrades.UpgradeDef, kind: String, c: Vector2, beat: float) -> void:
	var evolution := Upgrades.evolution_of(u.id)
	var evolving := _preview != null and evolution == _preview
	var evolved := evolution != null and int(_levels.get(evolution.id, 0)) > 0
	var tone := UpgradeArt.EVOLUTION if evolved or evolving else UpgradeCard.accent_of(u)
	var chosen := evolving or (_preview != null and _preview.id == u.id)
	_socket(kind, c, tone, 0.4 + 0.6 * beat if chosen else 0.9)
	UpgradeArt.emblem(self, u.id, c, 13.0, tone)
	if evolved or evolving:
		UpgradeArt.star(self, c + Vector2(0.0, RADIUS + 9.0), 7.0, Color(UpgradeArt.EVOLUTION, beat if evolving else 1.0))
	else:
		_pips(c, int(_levels[u.id]) + int(chosen), u.max_level, Color.WHITE if chosen else tone)


func _socket(kind: String, c: Vector2, color: Color, alpha: float) -> void:
	var line := Color(color, color.a * alpha)
	var fill := Color(0.10, 0.07, 0.065, 0.85)
	match kind:
		Upgrades.SLOT_WEAPON:
			var pts := PackedVector2Array()
			for i in 6:
				pts.append(c + Vector2.from_angle(float(i) * PI / 3.0) * (RADIUS + 1.0))
			draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			draw_polyline(pts, line, 2.0, true)
		Upgrades.SLOT_SMOKE:
			draw_circle(c, RADIUS, fill)
			draw_arc(c, RADIUS, 0.0, TAU, 32, line, 2.0, true)
		_:
			var box := Rect2(c - Vector2.ONE * (RADIUS - 2.0), Vector2.ONE * (RADIUS - 2.0) * 2.0)
			draw_rect(box, fill)
			draw_rect(box, line, false, 2.0)


func _pips(c: Vector2, owned: int, total: int, color: Color) -> void:
	for i in total:
		var at := c + Vector2((float(i) - float(total - 1) * 0.5) * 6.4, RADIUS + 9.0)
		draw_circle(at, 2.2, color if i < owned else UpgradeCard.EMPTY)
