class_name HudLook
extends RefCounted

# What the HUD borrows from the painted world (see "Look" in the README): the
# ink line drawn round everything that moves, shadows laid in as violet pigment
# rather than black, and a brushed wash behind the menus.

const INK_LINE := Palette.INK
const INK_LINE_PX := 2
const READOUT_INK_PX := 7
const CAPTION_INK_PX := 4
const SHADOW_PIGMENT := Color(0.23, 0.17, 0.46, 0.62)
const SHADOW_DROP_PX := 4.0
const SHADOW_SPREAD_PX := 1
const BACKDROP_SHADER := "res://shaders/look/hud_backdrop.gdshader"


static func ink_outline(box: StyleBoxFlat) -> void:
	box.set_border_width_all(INK_LINE_PX)
	box.border_color = INK_LINE


static func cast_shadow(box: StyleBoxFlat) -> void:
	box.shadow_color = SHADOW_PIGMENT
	box.shadow_size = SHADOW_SPREAD_PX
	box.shadow_offset = Vector2(0.0, SHADOW_DROP_PX)


static func ink_text(text: Control, line_px: int = READOUT_INK_PX) -> void:
	text.add_theme_color_override("font_outline_color", INK_LINE)
	text.add_theme_constant_override("outline_size", line_px)


static func brushed_wash(wash: Color) -> ColorRect:
	var backdrop := ColorRect.new()
	backdrop.color = wash
	backdrop.material = ShaderMaterial.new()
	backdrop.material.shader = load(BACKDROP_SHADER)
	return backdrop
