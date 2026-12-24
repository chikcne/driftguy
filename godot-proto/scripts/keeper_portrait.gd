class_name KeeperPortrait
extends Control

# A keeper's talking head: their painted portrait in a frame, or, until it is
# painted, a stand-in bust in the keeper's colour. Portraits are 4:5
# (Keepers.PORTRAIT_SIZE); a control of another shape crops them, keeping the
# face (the upper middle) in view.

const ASPECT := 0.8 # width over height
const FRAME := 5.0
const FACE_HEIGHT := 0.4 # the eye line, as a share of the portrait's height

var _texture: Texture2D
var _accent := Keepers.DEFAULT_ACCENT
var _seed := 0
var _nod := 0.0
var _clock := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func show_keeper(outpost_id: String) -> void:
	var who := Keepers.keeper(outpost_id)
	_texture = Keepers.portrait(outpost_id)
	_accent = who["accent"]
	_seed = outpost_id.hash() & 0xFFFF
	queue_redraw()


# A small bob of the head, for each word as it is spoken.
func nod() -> void:
	_nod = 1.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	_nod = maxf(0.0, _nod - delta * 5.0)
	queue_redraw()


func _draw() -> void:
	var inner := Rect2(Vector2(FRAME, FRAME), size - Vector2(FRAME, FRAME) * 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	draw_rect(inner.grow(2.0), _accent.darkened(0.15))
	# The picture breathes a little and bobs when the keeper speaks.
	var breath := 1.03 + 0.008 * sin(_clock * 1.7) + 0.012 * _nod
	var picture := Rect2(inner.get_center() - inner.size * breath * 0.5, inner.size * breath)
	picture.position.y += 3.0 * _nod * sin(_clock * 20.0) - inner.size.y * (breath - 1.0) * 0.2
	if _texture != null:
		draw_texture_rect_region(_texture, picture, _face_crop(picture.size.x / picture.size.y))
	else:
		_draw_stand_in(picture)
	# The frame is drawn again over whatever the picture let spill.
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK, false, FRAME * 2.0 - 2.0)
	draw_rect(inner, _accent.lightened(0.2), false, 1.5)


# The part of the portrait to show in a frame of another shape.
func _face_crop(shape: float) -> Rect2:
	var full := Vector2(_texture.get_size())
	var crop := full
	if shape > full.x / full.y:
		crop.y = full.x / shape
	else:
		crop.x = full.y * shape
	var top := clampf(full.y * FACE_HEIGHT - crop.y * 0.45, 0.0, full.y - crop.y)
	return Rect2(Vector2((full.x - crop.x) * 0.5, top), crop)


# A bust in flat painted shapes: nobody in particular, in the keeper's colour.
func _draw_stand_in(area: Rect2) -> void:
	var dark := _accent.darkened(0.72)
	var mid := _accent.darkened(0.45)
	draw_rect(area, dark)
	for stroke in 9:
		var across := area.position.x + area.size.x * _noise(stroke, 1)
		var down := area.position.y + area.size.y * (0.05 + 0.75 * _noise(stroke, 2))
		var slab := Vector2(area.size.x * (0.3 + 0.4 * _noise(stroke, 3)), area.size.y * 0.09)
		draw_set_transform(Vector2(across, down), -0.5 + 0.25 * _noise(stroke, 4), Vector2.ONE)
		draw_rect(Rect2(-slab * 0.5, slab), Color(mid.lerp(_accent, 0.5 * _noise(stroke, 5)), 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var middle := area.position.x + area.size.x * 0.5
	var unit := area.size.y
	var coat := Color(0.13, 0.1, 0.1)
	var skin := Color(0.56, 0.42, 0.34)
	var shade := Color(0.36, 0.25, 0.22)
	var head := Vector2(middle, area.position.y + unit * 0.4)
	# Shoulders, collar, neck.
	draw_colored_polygon(PackedVector2Array([
		Vector2(middle - unit * 0.46, area.end.y), Vector2(middle - unit * 0.36, area.position.y + unit * 0.74),
		Vector2(middle - unit * 0.12, area.position.y + unit * 0.66), Vector2(middle + unit * 0.12, area.position.y + unit * 0.66),
		Vector2(middle + unit * 0.36, area.position.y + unit * 0.74), Vector2(middle + unit * 0.46, area.end.y),
	]), coat)
	draw_colored_polygon(PackedVector2Array([
		Vector2(middle - unit * 0.075, area.position.y + unit * 0.5), Vector2(middle + unit * 0.075, area.position.y + unit * 0.5),
		Vector2(middle + unit * 0.09, area.position.y + unit * 0.69), Vector2(middle - unit * 0.09, area.position.y + unit * 0.69),
	]), shade)
	draw_colored_polygon(PackedVector2Array([
		Vector2(middle - unit * 0.17, area.position.y + unit * 0.64), Vector2(middle, area.position.y + unit * 0.74),
		Vector2(middle + unit * 0.17, area.position.y + unit * 0.64), Vector2(middle + unit * 0.2, area.position.y + unit * 0.72),
		Vector2(middle, area.position.y + unit * 0.86), Vector2(middle - unit * 0.2, area.position.y + unit * 0.72),
	]), _accent.darkened(0.2))
	# The head, lit from one side.
	var face := PackedVector2Array()
	var lit := PackedVector2Array()
	for i in 24:
		var around := float(i) / 24.0 * TAU
		var jaw := 1.0 - 0.16 * maxf(0.0, sin(around)) * absf(cos(around))
		var rim := Vector2(cos(around) * unit * 0.15 * jaw, sin(around) * unit * 0.19)
		face.append(head + rim)
		lit.append(head + Vector2(rim.x * 0.72 - unit * 0.035, rim.y * 0.9 - unit * 0.01))
	draw_colored_polygon(face, shade)
	draw_colored_polygon(lit, skin)
	# Headgear, one of three by the keeper's id, and goggles pushed up or worn.
	match _seed % 3:
		0: # a cap with a peak
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-unit * 0.16, -unit * 0.07), head + Vector2(-unit * 0.13, -unit * 0.2),
				head + Vector2(unit * 0.12, -unit * 0.21), head + Vector2(unit * 0.16, -unit * 0.07),
			]), coat.lightened(0.12))
			draw_rect(Rect2(head + Vector2(-unit * 0.24, -unit * 0.085), Vector2(unit * 0.3, unit * 0.03)), coat)
		1: # a hood
			draw_arc(head + Vector2(0.0, -unit * 0.01), unit * 0.2, PI * 0.95, TAU + PI * 0.05, 20, coat.lightened(0.1), unit * 0.07)
		2: # a wrapped scarf
			draw_rect(Rect2(head + Vector2(-unit * 0.16, -unit * 0.2), Vector2(unit * 0.32, unit * 0.09)), _accent.darkened(0.3))
			draw_rect(Rect2(head + Vector2(-unit * 0.16, -unit * 0.13), Vector2(unit * 0.32, unit * 0.025)), _accent.darkened(0.5))
	var goggles_y := -unit * 0.035 if _seed % 2 == 0 else -unit * 0.115
	for eye: float in [-1.0, 1.0]:
		draw_circle(head + Vector2(eye * unit * 0.062, goggles_y), unit * 0.05, Palette.INK)
		draw_circle(head + Vector2(eye * unit * 0.062, goggles_y), unit * 0.036, Color(0.3, 0.42, 0.46))
		draw_circle(head + Vector2(eye * unit * 0.062 - unit * 0.012, goggles_y - unit * 0.012), unit * 0.012, Color(0.85, 0.92, 0.9, 0.8))
	draw_rect(Rect2(head + Vector2(-unit * 0.15, goggles_y - unit * 0.012), Vector2(unit * 0.3, unit * 0.024)), Palette.INK)
	# A mouth that moves with the bob.
	draw_rect(Rect2(head + Vector2(-unit * 0.04, unit * 0.095), Vector2(unit * 0.08, unit * (0.012 + 0.02 * _nod))), Palette.INK)


func _noise(index: int, salt: int) -> float:
	return SimMath.hash2(index * 7 + _seed, salt)
