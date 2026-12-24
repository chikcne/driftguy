class_name OutpostUi
extends RefCounted

# The few styles the outpost screen's panels share.

const PANEL := Color(0.168, 0.114, 0.102, 0.92)
const PANEL_LIFTED := Color(0.235, 0.16, 0.14, 0.96)
const MUTED := Color(0.98, 0.94, 0.87, 0.62)
const GEM_PIXELS := 48

static var _gem: Texture2D


static func panel_style(radius: int = 10, margin: int = 12, color: Color = PANEL) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = Color(Palette.PAPER, 0.14)
	style.set_content_margin_all(margin)
	return style


static func label(text: String, font_size: int, color: Color = Palette.PAPER) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", color)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func rich(font_size: int) -> RichTextLabel:
	var made := RichTextLabel.new()
	made.bbcode_enabled = true
	made.scroll_active = false
	made.selection_enabled = false
	made.context_menu_enabled = false
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_font_size_override("normal_font_size", font_size)
	made.add_theme_color_override("default_color", Palette.PAPER)
	return made


# The upgrade-point mark: a cut gem in scrap gold.
static func gem() -> Texture2D:
	if _gem == null:
		var image := Image.create(GEM_PIXELS, GEM_PIXELS, false, Image.FORMAT_RGBA8)
		var middle := float(GEM_PIXELS - 1) * 0.5
		for y in GEM_PIXELS:
			for x in GEM_PIXELS:
				var out := (absf(float(x) - middle) + absf(float(y) - middle)) / middle
				if out > 1.0:
					continue
				var facet := Palette.SCRAP_CORE if float(x) + float(y) < middle * 1.7 and out < 0.62 else Palette.SCRAP
				image.set_pixel(x, y, Palette.INK if out > 0.84 else facet)
		_gem = ImageTexture.create_from_image(image)
	return _gem


static func gem_mark(pixels: float) -> TextureRect:
	var mark := TextureRect.new()
	mark.texture = gem()
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size = Vector2(pixels, pixels)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark
