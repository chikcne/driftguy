class_name NavHud
extends Control

# The playing HUD's navigation, under the round clock: how far it is to the
# next outpost, and, only while the dirt path is off screen, a needle that
# points to it with how far off it is. The needle sits with the readouts
# rather than at the screen's edge, which belongs to the enemy arrows and the
# thumb buttons.

const READOUT_COLOR := Color(0.98, 0.94, 0.87, 0.92)
const SHADE := Color(0.168, 0.114, 0.102, 0.85)
const DISTANCE_TOP := 66.0
const PATH_ROW_Y := 97.0 # the centre line of the needle and its words
const PATH_FONT_SIZE := 12
const BANNER_TOP := 112.0
const ANNOUNCE_SECONDS := 6.0

var _distance: Label
var _shown_metres := -1
var _path_on := false
var _path_angle := 0.0
var _path_words := ""
var _font: Font
var _banner: Label
var _banner_left := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font

	_distance = Label.new()
	_distance.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_distance.offset_top = DISTANCE_TOP
	_distance.offset_bottom = DISTANCE_TOP + 20.0
	_distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_distance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_distance.add_theme_font_size_override("font_size", 12)
	_distance.add_theme_color_override("font_color", READOUT_COLOR)
	_distance.add_theme_color_override("font_shadow_color", Color(0.17, 0.11, 0.1, 0.6))
	_distance.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_distance)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_place_banner(BANNER_TOP)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_banner.add_theme_font_size_override("font_size", 15)
	_banner.add_theme_color_override("font_color", Palette.SCRAP)
	_banner.add_theme_color_override("font_outline_color", SHADE)
	_banner.add_theme_constant_override("outline_size", 5)
	add_child(_banner)


# "OUTPOST 21.4 KM", then tens of metres: the last digit would only flicker
# at speed.
static func format_distance(metres: float, place: String = "OUTPOST") -> String:
	if metres >= 1000.0:
		return "%s %.1f KM" % [place, metres / 1000.0]
	return "%s %d M" % [place, int(round(maxf(0.0, metres) / 10.0)) * 10]


func _place_banner(top: float) -> void:
	_banner.offset_top = top
	_banner.offset_bottom = top + 24.0


# Shows a line under the readouts for a few seconds of play.
func announce(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	_banner.visible = true
	_banner_left = ANNOUNCE_SECONDS


func clear_announcement() -> void:
	_banner_left = 0.0
	_banner.visible = false


func _process(delta: float) -> void:
	if _banner_left <= 0.0 or not is_visible_in_tree():
		return
	_banner_left -= delta
	_banner.modulate.a = clampf(_banner_left, 0.0, 1.0)
	_banner.visible = _banner_left > 0.0


# Call once per playing frame.
func show_route(car: CarBody, camera: Camera3D) -> void:
	var at := Route.nearest_path_sample(car.x, car.z)
	var metres := int(round(Route.distance_to_outpost(car.x, car.z, at) / 10.0))
	if metres != _shown_metres:
		_shown_metres = metres
		var place := "TERMINUS" if Route.next_outpost_id(car.x, car.z, at).is_empty() else "OUTPOST"
		_distance.text = format_distance(float(metres) * 10.0, place)
	_place_banner(BossBar.CLEAR_BELOW if BossBar.on_screen else BANNER_TOP)
	_point_at(Route.nearest_path_point(car.x, car.z, at), car, camera)


# Points the needle at `path`, a point on the ground (sim x, z), if it is off
# screen, and hides it otherwise.
func _point_at(path: Vector2, car: CarBody, camera: Camera3D) -> void:
	var view := get_viewport_rect().size
	var on := false
	var angle := 0.0
	var words := ""
	var away := Vector2(path.x - car.x, path.y - car.z)
	if camera != null and away.length() > 1.0 and not _on_screen(path, camera, view):
		# Which way the path lies on screen: the direction a short step toward
		# it moves, as the camera sees the ground. That holds when the point
		# itself is behind the camera, where projecting it would not.
		var from := _project(Vector2(car.x, car.z), camera, view)
		var step := _project(Vector2(car.x, car.z) + away.normalized() * 6.0, camera, view)
		var dir := (step - from).normalized()
		if dir.length() > 0.5:
			on = true
			angle = dir.angle()
			words = "PATH %d M" % (int(round(away.length() / 10.0)) * 10)
	if on != _path_on or words != _path_words or (on and absf(angle_difference(angle, _path_angle)) > 0.02):
		_path_on = on
		_path_angle = angle
		_path_words = words
		queue_redraw()


func _draw() -> void:
	if not _path_on:
		return
	var text_size := _font.get_string_size(_path_words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, PATH_FONT_SIZE)
	var needle_room := 26.0
	var left := (size.x - text_size.x - needle_room) * 0.5
	var hub := Vector2(left + 9.0, PATH_ROW_Y)
	var ahead := Vector2.from_angle(_path_angle)
	var side := ahead.orthogonal()
	var tip := hub + ahead * 10.0
	var shape := PackedVector2Array([tip, hub - ahead * 7.0 + side * 7.5, hub - ahead * 3.0, hub - ahead * 7.0 - side * 7.5])
	draw_colored_polygon(shape, READOUT_COLOR)
	shape.append(tip)
	draw_polyline(shape, SHADE, 1.5, true)
	var origin := Vector2(left + needle_room, PATH_ROW_Y + text_size.y * 0.3)
	draw_string_outline(_font, origin, _path_words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, PATH_FONT_SIZE, 4, SHADE)
	draw_string(_font, origin, _path_words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, PATH_FONT_SIZE, READOUT_COLOR)


# A point on the ground (sim x, z) in this control's coordinates. Points
# behind the camera come out mirrored; _on_screen() rules those out first.
static func _project(ground: Vector2, camera: Camera3D, view: Vector2) -> Vector2:
	var world := Vector3(ground.x, DesertTerrain.ground_height(ground.x, ground.y), -ground.y)
	var eye := camera.global_transform.affine_inverse() * world
	var clip := camera.get_camera_projection() * Vector4(eye.x, eye.y, eye.z, 1.0)
	var w := clip.w if absf(clip.w) > 0.0001 else 0.0001
	return Vector2((clip.x / w * 0.5 + 0.5) * view.x, (0.5 - clip.y / w * 0.5) * view.y)


static func _on_screen(ground: Vector2, camera: Camera3D, view: Vector2) -> bool:
	var world := Vector3(ground.x, DesertTerrain.ground_height(ground.x, ground.y), -ground.y)
	if camera.is_position_behind(world):
		return false
	return Rect2(Vector2.ZERO, view).has_point(_project(ground, camera, view))
