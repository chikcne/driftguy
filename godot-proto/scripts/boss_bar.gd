class_name BossBar
extends Control

# The health of the nemesis or boss in play, across the top of the playing
# HUD: its name, a bar, and under it a second, thinner gauge when the fight
# has one (a shield, a phase, a timer). BiomeDirector shows a nemesis or
# final boss by itself; a biome shows anything else with ctx.boss_bar().

const TOP := 126.0 # under the clock, the distance and the path needle (NavHud), which stay readable in the fight
const CLEAR_BELOW := 150.0 # the first line free of the bar and its second gauge
const WIDTH_SHARE := 0.62
const MAX_WIDTH := 520.0
const BAR_HEIGHT := 12.0
const SECOND_HEIGHT := 5.0
const TITLE_SIZE := 15

static var on_screen := false # NavHud moves its banner out of the way while it is

var _title := ""
var _share := 1.0
var _second := -1.0
var _notches := PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	on_screen = false
	visible = false


# `share` and `second` are 0 to 1; a `second` under 0 leaves the gauge out.
# `notches` are the shares at which the fight's phases end.
func show_bar(title: String, share: float, second: float = -1.0, notches: PackedFloat32Array = PackedFloat32Array()) -> void:
	on_screen = true
	share = clampf(share, 0.0, 1.0)
	if visible and title == _title and absf(share - _share) < 0.002 and absf(second - _second) < 0.002:
		return
	_title = title
	_share = share
	_second = second
	_notches = notches
	visible = true
	queue_redraw()


func hide_bar() -> void:
	on_screen = false
	visible = false


func _draw() -> void:
	var width := minf(size.x * WIDTH_SHARE, MAX_WIDTH)
	var left := (size.x - width) * 0.5
	var top := TOP
	var font := ThemeDB.fallback_font
	var title := _title.to_upper()
	var title_width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	var title_at := Vector2((size.x - title_width) * 0.5, top - 6.0)
	draw_string(font, title_at + Vector2(0.0, 1.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Palette.INK)
	draw_string(font, title_at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Palette.PAPER)
	draw_rect(Rect2(left - 2.0, top - 2.0, width + 4.0, BAR_HEIGHT + 4.0), Palette.INK)
	draw_rect(Rect2(left, top, width, BAR_HEIGHT), Color(0.16, 0.05, 0.08))
	draw_rect(Rect2(left, top, width * _share, BAR_HEIGHT), Palette.RAIDER_RED)
	draw_rect(Rect2(left, top, width * _share, BAR_HEIGHT * 0.35), Color(1.0, 1.0, 1.0, 0.22))
	for notch in _notches:
		draw_rect(Rect2(left + width * notch - 1.5, top - 2.0, 3.0, BAR_HEIGHT + 4.0), Palette.INK)
	if _second >= 0.0:
		var under := top + BAR_HEIGHT + 4.0
		draw_rect(Rect2(left - 2.0, under - 1.0, width + 4.0, SECOND_HEIGHT + 3.0), Palette.INK)
		draw_rect(Rect2(left, under, width * clampf(_second, 0.0, 1.0), SECOND_HEIGHT), Palette.NITRO_CYAN)
