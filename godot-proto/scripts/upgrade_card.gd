class_name UpgradeCard
extends Button

# One upgrade on the level-up screen: a recording of it (UpgradeClip), its name,
# concise stat lines (Upgrades.describe / describe_fitted with numbers highlighted)
# and marks for what needs no words:
#
#   pips      tiers owned, the one this pick adds (blinking), and those to come
#   recipe    after a weapon's pips: the emblem of its evolution's partner, dim
#             until it is owned, and the star the two make together
#   gauges    what a weapon tier moves and by how much (Upgrades.tier_changes)
#   border    the colour of its kind; pink for an evolution

const SIZE := Vector2(252.0, 352.0)
const EMPTY := Color(0.98, 0.94, 0.87, 0.24)
const STAT_HEX := "#82eb9a" # bright positive-stat highlight (high contrast on card bg)
const PREV_HEX := "#fbf1df80" # muted prior value in old -> new deltas

static var _stat_re: RegEx = null

var upgrade: Upgrades.UpgradeDef
var accent := Color.WHITE


# `levels` is the car as it stands, before the pick.
func setup(u: Upgrades.UpgradeDef, levels: Dictionary) -> void:
	upgrade = u
	accent = accent_of(u)
	theme_type_variation = &"UpgradeCard"
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE

	var after := levels.duplicate()
	after[u.id] = int(levels.get(u.id, 0)) + 1

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 13)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	margin.add_child(_make_face(u, after, true))
	set_selected(false)


# The same face without the button, for the build screen: an upgrade as fitted.
static func make_tile(u: Upgrades.UpgradeDef, levels: Dictionary) -> PanelContainer:
	var evolution := Upgrades.evolution_of(u.id)
	var shown := u
	if evolution != null and int(levels.get(evolution.id, 0)) > 0:
		shown = evolution
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.168, 0.114, 0.102, 0.95)
	st.set_corner_radius_all(8)
	st.border_width_top = 3
	st.border_color = accent_of(shown)
	st.set_content_margin_all(8)
	HudLook.cast_shadow(st)
	panel.add_theme_stylebox_override("panel", st)
	panel.add_child(_make_face(shown, levels, false))
	return panel


static func accent_of(u: Upgrades.UpgradeDef) -> Color:
	if u.category == "compound":
		return SmokeMixtures.by_mask(SmokeMixtures.compound_bit(u.id)).color
	return Upgrades.CATEGORY_COLORS[u.category]


func set_selected(selected: bool) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.22, 0.145, 0.125, 0.96) if selected else Color(0.168, 0.114, 0.102, 0.9)
	st.set_corner_radius_all(10)
	st.set_border_width_all(3 if selected else 1)
	st.border_width_top = 4
	st.border_color = accent if selected else Color(accent, 0.45)
	HudLook.cast_shadow(st)
	for state: String in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(state, st)


static func _make_face(u: Upgrades.UpgradeDef, levels: Dictionary, offer: bool) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9 if offer else 5)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lv := int(levels.get(u.id, 1))
	var clip := UpgradeClip.new()
	clip.setup(u.id, lv)
	clip.custom_minimum_size = Vector2(0.0, 151.0 if offer else 96.0)
	col.add_child(clip)

	var nm := Label.new()
	nm.text = u.name.to_upper()
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", 18 if offer else 13)
	nm.add_theme_color_override("font_color", Palette.PAPER)
	col.add_child(nm)

	var says := RichTextLabel.new()
	says.bbcode_enabled = true
	says.fit_content = true
	says.scroll_active = false
	says.selection_enabled = false
	says.context_menu_enabled = false
	says.mouse_filter = Control.MOUSE_FILTER_IGNORE
	says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	says.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	says.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	says.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	says.add_theme_font_size_override("normal_font_size", 14 if offer else 11)
	says.add_theme_constant_override("line_separation", 2 if offer else 1)
	says.add_theme_color_override("default_color", Color(Palette.PAPER, 0.82))
	var raw_text := u.describe(lv) if offer else u.describe_fitted(lv)
	says.text = format_description(raw_text)
	col.add_child(says)

	var marks := Marks.new()
	marks.setup(u, levels, offer)
	col.add_child(marks)

	if offer and u.category == "weapon":
		for change: Array in Upgrades.tier_changes(u.id, int(levels[u.id])):
			var gauge := Gauge.new()
			gauge.change = change
			gauge.accent = accent_of(u)
			col.add_child(gauge)
	return col


static func format_description(text: String) -> String:
	if _stat_re == null:
		_stat_re = RegEx.new()
		_stat_re.compile("([+\\-]?\\d+(?:\\.\\d+)?(?:[%×°+]|(?:/s)|(?:s|m)(?![a-zA-Z]))?\\s*→\\s*)?([+\\-]?\\d+(?:\\.\\d+)?(?:[%×°+]|(?:/s)|(?:s|m)(?![a-zA-Z]))?)")
	var safe := text.replace("[", "[lb]")
	var out := ""
	var cursor := 0
	for m: RegExMatch in _stat_re.search_all(safe):
		var start := m.get_start()
		if start > cursor:
			out += safe.substr(cursor, start - cursor)
		var prev := m.get_string(1)
		var val := m.get_string(2)
		if not prev.is_empty():
			out += "[color=%s]%s[/color]" % [PREV_HEX, prev]
		out += "[color=%s]%s[/color]" % [STAT_HEX, val]
		cursor = m.get_end()
	if cursor < safe.length():
		out += safe.substr(cursor)
	return out


# The row under the name: tier pips, then the evolution recipe.
class Marks:
	extends Control
	const PIP := 5.0
	const STEP := 15.0

	var _upgrade: Upgrades.UpgradeDef
	var _owned := 0
	var _fresh := false
	var _accent := Color.WHITE
	var _partner := "" # shown as emblem + star
	var _partner_owned := false
	var _t := 0.0

	func setup(u: Upgrades.UpgradeDef, levels: Dictionary, offer: bool) -> void:
		_upgrade = u
		_owned = int(levels.get(u.id, 0))
		_fresh = offer
		_accent = UpgradeCard.accent_of(u)
		custom_minimum_size = Vector2(0.0, 26.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if u.category == "weapon":
			var evolution := Upgrades.evolution_of(u.id)
			_partner = evolution.partner
			_partner_owned = int(levels.get(_partner, 0)) > 0
		elif offer and _owned == 1:
			# A partner's first tier: show whose evolution it brings.
			for weapon_id in Upgrades.weapons_waiting_on(u.id, levels):
				_partner = weapon_id
				_partner_owned = true

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var y := size.y * 0.5
		if _upgrade.is_evolution():
			UpgradeArt.star(self, Vector2(size.x * 0.5, y), 12.0, _accent)
			return
		var pips := _upgrade.max_level if _upgrade.max_level < 999 else 0
		var width := STEP * float(pips - 1) + (56.0 if _partner != "" else 0.0)
		var x := (size.x - width) * 0.5
		for i in pips:
			var at := Vector2(x + STEP * float(i), y)
			if i < _owned:
				var last := _fresh and i == _owned - 1
				var beat := 0.5 + 0.5 * sin(_t * 6.0)
				if last:
					draw_circle(at, PIP + 1.0 + 2.5 * beat, Color(Color.WHITE, 0.30 + 0.35 * beat))
				draw_circle(at, PIP, Color.WHITE if last else _accent)
			else:
				draw_arc(at, PIP - 1.0, 0.0, TAU, 14, UpgradeCard.EMPTY, 2.0, true)
		if _partner == "":
			return
		x += STEP * float(pips - 1) + 28.0
		var partner := Upgrades.find(_partner)
		var tone := UpgradeCard.accent_of(partner)
		UpgradeArt.emblem(self, _partner, Vector2(x, y), 11.0, tone)
		if not _partner_owned:
			draw_circle(Vector2(x, y), 14.0, Color(0.168, 0.114, 0.102, 0.68))
		draw_arc(Vector2(x, y), 14.0, 0.0, TAU, 24, tone if _partner_owned else UpgradeCard.EMPTY, 1.5, true)
		var ready := _partner_owned and (_upgrade.category != "weapon" or _owned >= Upgrades.WEAPON_TIERS)
		UpgradeArt.star(self, Vector2(x + 28.0, y), 10.0, UpgradeArt.EVOLUTION if _partner_owned else UpgradeCard.EMPTY, ready)


# One thing a weapon tier moves: a symbol, and a bar with the gain lit up.
class Gauge:
	extends Control
	var change: Array # [gauge, share before, share after]
	var accent := Color.WHITE

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 16.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := size.y * 0.5
		var left := 40.0
		var width := size.x - left - 14.0
		_symbol(Vector2(24.0, y), Palette.PAPER)
		var bar := Rect2(left, y - 4.0, width, 8.0)
		draw_rect(bar, Color(0.0, 0.0, 0.0, 0.35))
		draw_rect(Rect2(bar.position, Vector2(width * float(change[1]), 8.0)), Color(accent, 0.55))
		draw_rect(Rect2(left + width * float(change[1]), y - 5.0, width * (float(change[2]) - float(change[1])), 10.0), Color.WHITE)

	func _symbol(c: Vector2, ink: Color) -> void:
		match String(change[0]):
			"count":
				for i in 3:
					draw_circle(c + Vector2(-5.0 + 5.0 * float(i), 3.0 if i != 1 else -3.0), 2.6, ink)
			"rate":
				for i in 3:
					var x := c.x - 6.0 + 5.0 * float(i)
					draw_polyline(PackedVector2Array([Vector2(x, c.y - 5.0), Vector2(x + 4.0, c.y), Vector2(x, c.y + 5.0)]), ink, 2.0, true)
			"damage":
				var burst := PackedVector2Array()
				for i in 16:
					burst.append(c + Vector2.from_angle(float(i) * PI / 8.0) * (8.5 if i % 2 == 0 else 4.5))
				draw_colored_polygon(burst, ink)
			"size":
				draw_circle(c, 2.4, ink)
				draw_arc(c, 6.5, 0.0, TAU, 20, ink, 1.8, true)
			"reach":
				draw_line(c + Vector2(-8.0, 0.0), c + Vector2(4.0, 0.0), ink, 2.0)
				draw_line(c + Vector2(-8.0, -4.0), c + Vector2(-8.0, 4.0), ink, 2.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(3.0, -4.5), c + Vector2(9.0, 0.0), c + Vector2(3.0, 4.5)]), ink)
			"time":
				draw_arc(c, 6.5, 0.0, TAU, 20, ink, 1.8, true)
				draw_polyline(PackedVector2Array([c + Vector2(0.0, -4.0), c, c + Vector2(3.0, 1.5)]), ink, 1.8, true)
			"armor":
				UpgradeArt.emblem(self, "armor", c, 7.5, ink)
			"pierce":
				draw_line(c + Vector2(-8.0, 0.0), c + Vector2(4.0, 0.0), ink, 2.0)
				draw_line(c + Vector2(-2.0, -6.0), c + Vector2(-2.0, 6.0), ink, 2.6)
				draw_colored_polygon(PackedVector2Array([c + Vector2(3.0, -4.0), c + Vector2(9.0, 0.0), c + Vector2(3.0, 4.0)]), ink)
