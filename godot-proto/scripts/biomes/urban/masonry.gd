class_name UrbanMasonry
extends RefCounted

# Builds the city's blocks: one sculptural architectural mesh for each
# UrbanPlan.Slab, with bold 3D facades (recessed bays, projecting pilasters,
# cantilevered awnings/canopies, stepped parapets, corner pylons), distinct
# architectural roof massing (Art-Deco stepped terraces, brutalist ribbed wings,
# sawtooth factory roofs, glass skylight monitors, terraced U-penthouses), and
# stencilled sector numbers. Every vertex follows the gentle terrain roll below.

const BAY := 6.4 # metres of wall to a shopfront bay
const RIM := 0.85
const PIER := 0.16 # structural pier share of a bay

# Architectural block archetypes.
const ARCH_DECO := 0       # Art-Deco civic: fluted pilasters, corner ziggurat pylons, stepped terrace & copper skylight
const ARCH_BRUTALIST := 1  # Brutalist megablock: deep concrete fins, heavy brow slab, asymmetric stepped wings
const ARCH_FACTORY := 2    # Brick foundry/works: steel girders, loading canopies, 3D sawtooth north-light roof
const ARCH_ARCADE := 3     # Mid-century commercial: striped angled awnings, glass monitor atrium, helipad
const ARCH_COURTYARD := 4  # Terraced loggia block: recessed balconies, U-shaped stepped penthouse wing

# Calm-matte architectural palettes per archetype (wall, trim, roof, accent, awning_a, awning_b).
const PALETTES := [
	# 0: Art-Deco limestone, pale travertine trim, slate-blue roof, oxidized copper-teal accent
	{
		"wall": Color(0.77, 0.72, 0.62),
		"trim": Color(0.88, 0.85, 0.77),
		"roof": Color(0.22, 0.27, 0.34),
		"accent": Color(0.20, 0.54, 0.50),
		"awn_a": Color(0.18, 0.46, 0.46),
		"awn_b": Color(0.84, 0.78, 0.64),
	},
	# 1: Brutalist raw concrete, warm ash trim, charcoal-tar roof, ochre-amber industrial accent
	{
		"wall": Color(0.58, 0.57, 0.55),
		"trim": Color(0.75, 0.74, 0.70),
		"roof": Color(0.21, 0.22, 0.25),
		"accent": Color(0.80, 0.58, 0.16),
		"awn_a": Color(0.30, 0.33, 0.38),
		"awn_b": Color(0.72, 0.52, 0.18),
	},
	# 2: Industrial brick terracotta, weathered concrete trim, dark iron-slate roof, steel-teal accent
	{
		"wall": Color(0.68, 0.38, 0.29),
		"trim": Color(0.78, 0.72, 0.62),
		"roof": Color(0.22, 0.23, 0.27),
		"accent": Color(0.22, 0.40, 0.46),
		"awn_a": Color(0.24, 0.30, 0.36),
		"awn_b": Color(0.62, 0.32, 0.24),
	},
	# 3: Mid-century weathered slate-blue, cream trim, cool asphalt roof, bold terracotta/teal awnings
	{
		"wall": Color(0.46, 0.54, 0.64),
		"trim": Color(0.86, 0.84, 0.77),
		"roof": Color(0.23, 0.26, 0.31),
		"accent": Color(0.72, 0.28, 0.22),
		"awn_a": Color(0.70, 0.24, 0.20),
		"awn_b": Color(0.88, 0.82, 0.70),
	},
	# 4: Terraced sage-sandstone plaster, warm buff trim, warm slate-olive roof, olive-terracotta accent
	{
		"wall": Color(0.56, 0.63, 0.52),
		"trim": Color(0.84, 0.79, 0.68),
		"roof": Color(0.27, 0.26, 0.24),
		"accent": Color(0.64, 0.38, 0.26),
		"awn_a": Color(0.30, 0.48, 0.34),
		"awn_b": Color(0.85, 0.79, 0.65),
	},
	# 5: Bonus warm ochre-mustard sandstone variant
	{
		"wall": Color(0.75, 0.61, 0.40),
		"trim": Color(0.88, 0.82, 0.70),
		"roof": Color(0.25, 0.24, 0.28),
		"accent": Color(0.20, 0.42, 0.52),
		"awn_a": Color(0.18, 0.38, 0.50),
		"awn_b": Color(0.86, 0.79, 0.66),
	},
]

const SIGNS: Array[Color] = [
	Color(0.64, 0.25, 0.20),
	Color(0.20, 0.44, 0.48),
	Color(0.68, 0.52, 0.18),
	Color(0.28, 0.34, 0.44),
	Color(0.34, 0.48, 0.32),
	Color(0.58, 0.34, 0.22),
]

const SHUTTER := Color(0.40, 0.42, 0.46)
const DARK_GLASS := Color(0.12, 0.16, 0.22)
const CLERESTORY_GLASS := Color(0.16, 0.26, 0.33)
const BOARD := Color(0.50, 0.39, 0.27)
const PAINT := Color(0.86, 0.85, 0.80)
const WARM_GLOW := Color(1.0, 0.76, 0.42, 0.68) # subtle self-lit transom/marquee accent
const TEAL_GLOW := Color(0.52, 0.88, 0.84, 0.72)

# The seven strokes of a digit: across the top, down the right, ...
const STROKES: Array[int] = [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f]
const DIGIT_HIGH := 12.0
const DIGIT_WIDE := 6.4
const DIGIT_BOLD := 1.7

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _mid := Vector2.ZERO # round position of the slab's middle


# Deterministic architectural archetype for a block.
static func style_of(seed_a: int, seed_b: int, blank: bool) -> int:
	if blank:
		return ARCH_BRUTALIST
	return int(UrbanPlan.dice(seed_a, seed_b, 80) * 5.0) % 5


# Safe local X bounds [min_x, max_x] strictly inside the slab's 45-degree
# chamfered corners across the entire Z span [z0, z1] with `inset` wall margin.
static func safe_x_bounds(slab: UrbanPlan.Slab, z0: float, z1: float, inset: float) -> Vector2:
	var ds := z0 + slab.hz
	var dn := slab.hz - z1
	var min_x := -slab.hx + inset + maxf(0.0, maxf(slab.cut.x - ds, slab.cut.w - dn))
	var max_x := slab.hx - inset - maxf(0.0, maxf(slab.cut.y - ds, slab.cut.z - dn))
	return Vector2(min_x, max_x)


# Extra roof elevation above `slab.high` at local point (lx, lz) so rooftop props
# placed by UrbanLayout sit cleanly on stepped decks and never sink inside wings.
static func roof_elevation_at(slab: UrbanPlan.Slab, lx: float, lz: float, seed_a: int, seed_b: int, blank: bool) -> float:
	if blank:
		if slab.hx >= 22.0 and slab.hz >= 18.0:
			var z0 := -(slab.hz - 8.5)
			var z1 := slab.hz - 13.0
			var bx := safe_x_bounds(slab, z0, z1, 8.5)
			if lx >= bx.x and lx <= bx.y and lz >= z0 and lz <= z1:
				return 1.8
		return 0.0
	if slab.hx < 18.0 or slab.hz < 16.0:
		return 0.0
	var style := style_of(seed_a, seed_b, blank)
	match style:
		ARCH_DECO:
			var z0 := -(slab.hz - 7.5)
			var z1 := slab.hz - 13.5
			var bx := safe_x_bounds(slab, z0, z1, 7.5)
			if lx >= bx.x and lx <= bx.y and lz >= z0 and lz <= z1:
				return 2.2
		ARCH_BRUTALIST:
			# Asymmetric twin wings on west & east flanks, leaving centre channel lower.
			var z0 := -(slab.hz - 6.5)
			var z1 := slab.hz - 13.5
			var bx := safe_x_bounds(slab, z0, z1, 6.0)
			if slab.hx >= 34.0 and lz >= z0 and lz <= z1:
				if lx <= -slab.hx * 0.34 and lx >= bx.x:
					return 2.6
				if lx >= slab.hx * 0.34 and lx <= bx.y:
					return 1.8
		ARCH_COURTYARD:
			# U-shaped perimeter penthouse wing (south, west, east; north stays open).
			if slab.hx >= 26.0 and slab.hz >= 22.0:
				var oz_s := -(slab.hz - 4.0)
				var iz_s := -(slab.hz - 13.0)
				var oz_n := slab.hz - 13.0
				var sb := safe_x_bounds(slab, oz_s, iz_s, 4.0)
				if lz >= oz_s and lz <= iz_s and lx >= sb.x and lx <= sb.y:
					return 2.2
				var arm_b := safe_x_bounds(slab, iz_s, oz_n, 4.0)
				var ix := slab.hx - 13.0
				if lz >= iz_s and lz <= oz_n and ((lx >= arm_b.x and lx <= -ix) or (lx >= ix and lx <= arm_b.y)):
					return 2.2
	return 0.0


# Whether a local roof point is occupied by a pitched/sawtooth skylight, helipad,
# or north skylight strip where scattered small props should stay clear.
static func roof_prop_blocked(slab: UrbanPlan.Slab, lx: float, lz: float, seed_a: int, seed_b: int, blank: bool) -> bool:
	if blank:
		return false
	if slab.hx < 18.0 or slab.hz < 16.0:
		return true
	var style := style_of(seed_a, seed_b, blank)
	# Keep north-belt architectural skylights/monitors/helipads free of stray vents.
	if lz >= slab.hz - 12.6 and lz <= slab.hz - 3.2:
		if style == ARCH_BRUTALIST or style == ARCH_ARCADE or style == ARCH_COURTYARD:
			return true
		if (style == ARCH_DECO or style == ARCH_FACTORY) and absf(lx) >= slab.hx * 0.08:
			return true
	if style == ARCH_FACTORY:
		# Sawtooth ridges occupy the south-central zone; leave outer wings/margins free.
		if absf(lx) <= slab.hx - 6.0 and lz >= -slab.hz + 5.0 and lz <= slab.hz - 12.0:
			return true
	if style == ARCH_ARCADE:
		# South-visible glass atrium monitor strip.
		if absf(lx) <= minf(slab.hx - 10.0, 24.0) and lz >= -slab.hz + 5.5 and lz <= -slab.hz + 17.5:
			return true
	if style == ARCH_DECO:
		# South terrace copper skylights.
		if lz >= -slab.hz + 8.0 and lz <= -slab.hz + 17.0:
			return true
	return false


# The mesh of a slab whose middle is at `mid` in round coordinates, built round
# that point on the ground's zero level.
func build(slab: UrbanPlan.Slab, mid: Vector2, seed_a: int, seed_b: int, blank: bool) -> ArrayMesh:
	_verts.clear()
	_normals.clear()
	_colors.clear()
	_mid = mid

	var style := style_of(seed_a, seed_b, blank)
	var pal_idx := style
	if not blank and UrbanPlan.dice(seed_a, seed_b, 81) > 0.72:
		pal_idx = 5
	var pal: Dictionary = PALETTES[pal_idx]
	var wall: Color = pal["wall"]
	var trim: Color = pal["trim"]
	var roof: Color = (pal["roof"] as Color).lerp(UrbanProps.ROOF_DARK, UrbanPlan.dice(seed_a, seed_b, 82) * 0.45)
	var accent: Color = pal["accent"]
	var awn_a: Color = pal["awn_a"]
	var awn_b: Color = pal["awn_b"]

	if blank:
		wall = Color(0.62, 0.63, 0.65)
		trim = Color(0.76, 0.77, 0.78)
		roof = Color(0.22, 0.23, 0.26)
		accent = UrbanProps.HAZARD

	var parapet_h := 0.78 if style == ARCH_DECO or style == ARCH_BRUTALIST else 0.62
	if blank:
		parapet_h = 0.85

	var outline := _outline(slab, 0.0)
	var inner := _outline(slab, RIM)

	# --- 1. Street-facing, side, and chamfered facades with true 3D relief ---
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var run := b - a
		var length := run.length()
		if length < 0.05:
			continue
		var out := Vector2(run.y, -run.x) / length # outward normal in (x, z_sim)
		var dir := run / length
		var ia := inner[i]
		var ib := inner[(i + 1) % inner.size()]
		var is_chamfer := absf(out.x) > 0.4 and absf(out.y) > 0.4
		var is_south := out.y < -0.35
		var is_north := out.y > 0.55
		var bays := maxi(1, int(round(length / BAY)))

		# True 3D raised parapet: outer face up to slab.high + parapet_h,
		# coping cap on top, and inner vertical drop-wall down to slab.high.
		var edge_parapet_h := parapet_h
		if is_chamfer and not blank and (style == ARCH_DECO or style == ARCH_BRUTALIST or style == ARCH_COURTYARD):
			edge_parapet_h += 0.85 # sculpted corner pylon crown!

		for n in bays:
			var t0 := float(n) / float(bays)
			var t1 := float(n + 1) / float(bays)
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var q0 := ia.lerp(ib, t0)
			var q1 := ia.lerp(ib, t1)
			var h0 := _height(p0)
			var h1 := _height(p1)
			var bay_parapet := edge_parapet_h
			# Stepped architectural silhouette along south & side parapets.
			if not is_chamfer and not is_north and not blank:
				if style == ARCH_DECO and bays >= 5 and absf(float(n) - float(bays - 1) * 0.5) < 1.6:
					bay_parapet += 0.72 # raised central Art-Deco pediment
				elif style == ARCH_BRUTALIST and n % 2 == 0:
					bay_parapet += 0.36 # rhythmic brutalist merlons
				elif style == ARCH_FACTORY and (n == 0 or n == bays - 1):
					bay_parapet += 0.45 # corner brick gable steps

			if blank:
				_build_fortress_bay(p0, p1, h0, h1, out, dir, slab.high, bay_parapet, wall, trim, n)
			elif is_south:
				_build_south_bay(p0, p1, h0, h1, out, dir, slab.high, bay_parapet, style, is_chamfer, wall, trim, accent, awn_a, awn_b, seed_a, seed_b, i, n, bays)
			elif not is_north:
				_build_side_bay(p0, p1, h0, h1, out, dir, slab.high, bay_parapet, style, wall, trim, accent, seed_a, seed_b, i, n)
			else:
				_build_north_bay(p0, p1, h0, h1, out, slab.high, bay_parapet, style, wall, trim, n)

			# Parapet coping top cap + inner parapet drop wall down to roof slab.
			var cap_col := trim if not is_chamfer else trim.lightened(0.06)
			_top(p0, p1, q0, q1, slab.high + bay_parapet, cap_col)
			_strip(q1, q0, _height(q1), _height(q0), slab.high, slab.high + bay_parapet, -out, wall.darkened(0.28))

		# Bold corner crown block atop chamfered pylons (visible from all angles at junctions!).
		if is_chamfer and not blank and length >= 3.5:
			_build_corner_crown(a, b, ia, ib, out, slab.high + edge_parapet_h, style, wall, trim, accent)

	# --- 2. Main roof membrane deck + crisp perimeter expansion framing ---
	_roof(slab, roof)
	_roof_trim_bands(slab, roof, trim, accent, style, blank)

	# --- 3. Bold architectural roof massing (stepped decks, sawtooths, atriums, penthouses) ---
	_build_roof_architecture(slab, roof, wall, trim, accent, style, seed_a, seed_b, blank)

	# --- 4. Giant stencilled sector number + graphic registration brackets ---
	if slab.number > 0:
		_number(slab, roof, style, seed_a, seed_b, blank)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- Facade bay builders ------------------------------------------------------

func _build_fortress_bay(
	p0: Vector2, p1: Vector2, h0: float, h1: float, out: Vector2, dir: Vector2,
	high: float, parapet_h: float, wall: Color, trim: Color, n: int
) -> void:
	# Institute Quarter blast-fortress wall: hazard plinth, recessed slit window,
	# heavy angled buttress pier, and cantilevered blast-cornice.
	_strip(p0, p1, h0, h1, -1.0, 1.15, out, UrbanProps.HAZARD if n % 2 == 0 else UrbanProps.INK)
	_strip(p0, p1, h0, h1, 1.15, high + parapet_h, out, wall)
	# Heavy projecting concrete buttress rib at bay seam.
	var pw := minf(0.95, p0.distance_to(p1) * 0.18)
	_wall_box(p0, p0 + dir * pw, out, 0.0, 0.42, -0.8, high + parapet_h - 0.1, wall.lightened(0.08), trim)
	# Cantilevered upper cornice band (skip on north face).
	if out.y < 0.45:
		_wall_box(p0, p1, out, 0.0, 0.46, high - 0.15, high + 0.35, trim, trim.lightened(0.08))
		# Recessed observation slit.
		var s0 := p0.lerp(p1, 0.28)
		var s1 := p0.lerp(p1, 0.88)
		_wall_box(s0, s1, out, 0.0, 0.12, high * 0.56, high * 0.70, UrbanProps.INK, wall.darkened(0.25))


func _build_south_bay(
	p0: Vector2, p1: Vector2, h0: float, h1: float, out: Vector2, dir: Vector2,
	high: float, parapet_h: float, style: int, is_chamfer: bool,
	wall: Color, trim: Color, accent: Color, awn_a: Color, awn_b: Color,
	seed_a: int, seed_b: int, face_i: int, n: int, bays: int
) -> void:
	var bay_len := p0.distance_to(p1)
	var roll := UrbanPlan.dice(seed_a * 31 + n, seed_b * 17 + face_i, 83)
	var pier_w := clampf(bay_len * PIER, 0.65, 1.15)
	var r0 := p0 + dir * pier_w
	var r1 := p1 - dir * 0.12
	if r0.distance_to(p0) >= bay_len - 0.6:
		# Very short chamfer edge: clean masonry wall + cornice.
		_strip(p0, p1, h0, h1, -1.0, high + parapet_h, out, wall)
		_wall_box(p0, p1, out, 0.0, 0.32, high - 0.12, high + 0.24, trim, trim.lightened(0.08))
		return

	# Base wall behind the parapet & spandrel (flush at outline).
	var top_wall_y := high + parapet_h
	var recess_top := high * 0.66
	var recess_bot := 0.42
	var recess_d := 0.52

	# Structural pier (left side of bay) + projecting 3D pilaster relief.
	var hr0 := _height(r0)
	var hr1 := _height(r1)
	_strip(p0, r0, h0, hr0, -1.0, top_wall_y, out, wall.lightened(0.06))
	_strip(r1, p1, hr1, h1, -1.0, top_wall_y, out, wall.lightened(0.04))
	var pilaster_out := 0.28 if style == ARCH_BRUTALIST else (0.24 if style == ARCH_DECO else 0.18)
	var pilaster_col := trim if style == ARCH_DECO else (wall.lightened(0.10) if style != ARCH_FACTORY else UrbanProps.STEEL_DARK)
	_wall_box(p0, p0 + dir * (pier_w * 0.78), out, 0.0, pilaster_out, -0.5, high + parapet_h * 0.7, pilaster_col, trim)

	# Plinth below storefront + upper spandrel/signboard fascia above recess.
	_strip(r0, r1, hr0, hr1, -1.0, recess_bot, out, wall.darkened(0.32))
	var sign_col: Color = SIGNS[int(roll * 97.0) % SIGNS.size()]
	if style == ARCH_DECO:
		sign_col = accent if n % 2 == 0 else wall.darkened(0.18)
	elif style == ARCH_BRUTALIST:
		sign_col = wall.darkened(0.24) if n % 3 != 0 else accent
	_strip(r0, r1, hr0, hr1, recess_top, high * 0.84, out, sign_col)
	_strip(r0, r1, hr0, hr1, high * 0.84, top_wall_y, out, wall)

	# Deeply recessed storefront alcove (back wall, side jambs, soffit & sill!).
	var back0 := r0 - out * recess_d
	var back1 := r1 - out * recess_d
	var hb0 := _height(back0)
	var hb1 := _height(back1)
	var front := SHUTTER if roll < 0.36 else (DARK_GLASS if roll < 0.78 else BOARD)
	if style == ARCH_ARCADE and roll >= 0.36:
		front = DARK_GLASS
	_strip(back0, back1, hb0, hb1, recess_bot, recess_top, out, front)
	# Subtle warm backlit transom window strip at top of glass shopfronts!
	if front == DARK_GLASS and roll > 0.56:
		var glow := WARM_GLOW if (seed_a + n) % 3 != 0 else TEAL_GLOW
		_strip(back0, back1, hb0, hb1, recess_top - 0.55, recess_top - 0.08, out, glow)
		# Crisp vertical mullion bar dividing the glazed bay.
		var mid_b := back0.lerp(back1, 0.5)
		_wall_box(mid_b - dir * 0.08, mid_b + dir * 0.08, out, 0.0, 0.22, recess_bot, recess_top, trim.darkened(0.18), trim)
	# Recessed alcove jambs, sill, and underside soffit (gives crisp dark 3D shadow pocket!).
	_strip(r0, back0, hr0, hb0, recess_bot, recess_top, dir, wall.darkened(0.26))
	_strip(back1, r1, hb1, hr1, recess_bot, recess_top, -dir, wall.darkened(0.26))
	_top(r0, r1, back0, back1, recess_bot, trim.darkened(0.18))
	_bottom(r0, r1, back0, back1, recess_top, wall.darkened(0.40))

	# --- Archetype-specific bold 3D overhangs, canopies, fins & balconies ---
	var cornice_out := 0.38
	match style:
		ARCH_DECO:
			cornice_out = 0.48
			# Stepped Art-Deco fluted capital + horizontal streamline speed-band.
			_wall_box(p0, p1, out, 0.0, 0.26, high * 0.82, high * 0.88, trim, trim.lightened(0.08))
			if is_chamfer or (n == bays / 2 and bays >= 3):
				# Bold projecting chamfer marquee canopy with warm-lit trim band!
				_wall_box(r0, r1, out, 0.0, 1.35, 3.35, 3.88, accent, trim)
				_wall_box(r0, r1, out, 1.25, 1.44, 3.48, 3.74, WARM_GLOW, trim)
		ARCH_BRUTALIST:
			cornice_out = 0.52
			# Heavy cantilevered concrete brow slab over every bay!
			_wall_box(p0, p1, out, 0.0, 1.15, 3.45, 3.92, wall.lightened(0.05), trim)
			# Extra mid-bay vertical concrete brise-soleil fin blade!
			var mid_p := r0.lerp(r1, 0.5)
			_wall_box(mid_p - dir * 0.16, mid_p + dir * 0.16, out, -recess_d * 0.5, 0.42, recess_bot, 3.45, trim.darkened(0.10), trim)
		ARCH_FACTORY:
			cornice_out = 0.32
			# Industrial angled corrugated steel loading canopy on alternating bays.
			if not is_chamfer and (n % 2 == 0 or roll < 0.55):
				_angled_awning(r0, r1, out, 3.75, 3.25, 1.30, UrbanProps.STEEL, UrbanProps.STEEL_DARK, false)
			else:
				# Heavy steel lintel I-beam header.
				_wall_box(r0, r1, out, 0.0, 0.34, 3.30, 3.68, UrbanProps.STEEL_DARK, UrbanProps.STEEL)
		ARCH_ARCADE:
			cornice_out = 0.40
			# Bold striped sloped shopfront awnings over most bays!
			if is_chamfer:
				# Corner cinema/arcade box marquee!
				_wall_box(r0, r1, out, 0.0, 1.45, 3.30, 3.95, awn_a, trim)
				_wall_box(r0, r1, out, 1.35, 1.52, 3.46, 3.78, WARM_GLOW, trim)
			elif roll < 0.82:
				var col_a := awn_a if (n % 2 == 0) else accent
				_angled_awning(r0, r1, out, 3.85, 3.15, 1.45, col_a, awn_b, true)
		ARCH_COURTYARD:
			cornice_out = 0.44
			# Projecting balcony/loggia ledge + dark steel parapet rail!
			if not is_chamfer:
				_wall_box(r0, r1, out, -0.1, 0.72, 2.75, 3.00, trim, trim.lightened(0.06))
				_wall_box(r0, r1, out, 0.58, 0.70, 3.00, 3.55, UrbanProps.STEEL_DARK, UrbanProps.STEEL)
				if roll < 0.45:
					_angled_awning(r0, r1, out, 4.15, 3.72, 0.95, awn_a, awn_b, false)

	# Bold projecting upper cornice overhang right below the parapet!
	_wall_box(p0, p1, out, 0.0, cornice_out, high - 0.16, high + 0.24, trim, trim.lightened(0.08))


func _build_side_bay(
	p0: Vector2, p1: Vector2, h0: float, h1: float, out: Vector2, dir: Vector2,
	high: float, parapet_h: float, style: int,
	wall: Color, trim: Color, accent: Color,
	seed_a: int, seed_b: int, face_i: int, n: int
) -> void:
	var bay_len := p0.distance_to(p1)
	var roll := UrbanPlan.dice(seed_a * 19 + n, seed_b * 23 + face_i, 84)
	var top_wall_y := high + parapet_h
	var pier_w := clampf(bay_len * 0.15, 0.55, 1.0)
	var r0 := p0 + dir * pier_w
	var r1 := p1 - dir * 0.15

	# Main wall + recessed side window/shutter band so cross streets look sculpted too!
	_strip(p0, p1, h0, h1, -1.0, top_wall_y, out, wall)
	if r0.distance_to(p0) < bay_len - 0.9:
		# Recessed window/shutter niche on side street.
		var w0 := p0.lerp(p1, 0.22)
		var w1 := p0.lerp(p1, 0.86)
		var recess_col := DARK_GLASS if roll > 0.45 else SHUTTER
		_wall_box(w0, w1, out, -0.05, 0.10, 1.35, high * 0.64, recess_col, trim.darkened(0.15))
		# Projecting pilaster at bay seam.
		var pil_col := UrbanProps.STEEL_DARK if style == ARCH_FACTORY else trim.darkened(0.08)
		_wall_box(p0, p0 + dir * (pier_w * 0.72), out, 0.0, 0.24, -0.4, high + parapet_h * 0.6, pil_col, trim)
		# Projecting sunshade brow on side street bays.
		if style == ARCH_BRUTALIST or (style == ARCH_ARCADE and n % 2 == 0):
			_wall_box(w0, w1, out, 0.0, 0.55, high * 0.64, high * 0.72, accent if style == ARCH_ARCADE else trim, trim)
	# Crisp upper side cornice ledge.
	_wall_box(p0, p1, out, 0.0, 0.30, high - 0.12, high + 0.22, trim, trim.lightened(0.08))


func _build_north_bay(
	p0: Vector2, p1: Vector2, h0: float, h1: float, out: Vector2,
	high: float, parapet_h: float, style: int, wall: Color, trim: Color, n: int
) -> void:
	# North wall faces away from the camera, so keep it flush (zero overhang into
	# the north street), while giving its parapet top crisp architectural rhythm.
	_strip(p0, p1, h0, h1, -1.0, high * 0.6, out, wall.darkened(0.28 if n % 2 == 0 else 0.36))
	_strip(p0, p1, h0, h1, high * 0.6, high + parapet_h, out, wall)
	if style == ARCH_DECO or style == ARCH_BRUTALIST:
		# Subtle stepped accent strip right at the top rim so the back edge reads sharply.
		_strip(p0, p1, h0, h1, high + parapet_h - 0.26, high + parapet_h, out, trim)


# Sculpted corner pylon crown sitting on each 45-degree chamfer corner.
func _build_corner_crown(
	a: Vector2, b: Vector2, ia: Vector2, ib: Vector2, out: Vector2,
	base_y: float, style: int, wall: Color, trim: Color, accent: Color
) -> void:
	# Inner inset step forming a bold ziggurat / turret cap right over the corner!
	var p0 := a.lerp(b, 0.14)
	var p1 := a.lerp(b, 0.86)
	var q0 := ia.lerp(ib, 0.14) - out * 0.65
	var q1 := ia.lerp(ib, 0.86) - out * 0.65
	var cap_h := 0.95 if style == ARCH_DECO else 0.62
	var col := accent if style == ARCH_DECO else trim
	_quad_prism(p0, p1, q1, q0, base_y - 0.05, base_y + cap_h, wall.lightened(0.05), col)
	if style == ARCH_DECO:
		# Second narrow ziggurat step + oxidized copper finial block!
		var s0 := p0.lerp(p1, 0.22) - out * 0.18
		var s1 := p0.lerp(p1, 0.78) - out * 0.18
		var r0 := q0.lerp(q1, 0.22) + out * 0.18
		var r1 := q0.lerp(q1, 0.78) + out * 0.18
		_quad_prism(s0, s1, r1, r0, base_y + cap_h - 0.02, base_y + cap_h + 0.65, trim, accent)


# --- Roof framing & bold architectural roof massing ---------------------------

func _roof_trim_bands(slab: UrbanPlan.Slab, roof: Color, trim: Color, accent: Color, style: int, blank: bool) -> void:
	if slab.hx < 12.0 or slab.hz < 10.0:
		return
	var hx := slab.hx - RIM - 0.35
	var hz := slab.hz - RIM - 0.35
	var band_col := roof.lightened(0.11)
	var rib_col := roof.darkened(0.18)
	var y := slab.high + 0.06

	# Architectural gravel-stop / roof-membrane expansion seams crossing the deck
	# so even flat roof zones read as deliberate drafted bays (never a blank slab!).
	var x_steps := maxi(2, int(round(hx * 2.0 / 18.0)))
	for n in range(1, x_steps):
		var lx := lerpf(-hx, hx, float(n) / float(x_steps))
		var south_trim := maxf(0.0, maxf(slab.cut.x - (lx + hx), slab.cut.y - (hx - lx)))
		var north_trim := maxf(0.0, maxf(slab.cut.w - (lx + hx), slab.cut.z - (hx - lx)))
		var z0 := -hz + south_trim + 0.4
		var z1 := hz - north_trim - 0.4
		if z1 - z0 > 3.0:
			_roof_box_rect(lx - 0.24, z0, lx + 0.24, z1, slab.high, slab.high + 0.14, rib_col, band_col)

	var z_steps := maxi(2, int(round(hz * 2.0 / 16.0)))
	for m in range(1, z_steps):
		var lz := lerpf(-hz, hz, float(m) / float(z_steps))
		var west_trim := maxf(0.0, maxf(slab.cut.x - (lz + hz), slab.cut.w - (hz - lz)))
		var east_trim := maxf(0.0, maxf(slab.cut.y - (lz + hz), slab.cut.z - (hz - lz)))
		var x0 := -hx + west_trim + 0.4
		var x1 := hx - east_trim - 0.4
		if x1 - x0 > 3.0:
			_roof_box_rect(x0, lz - 0.22, x1, lz + 0.22, slab.high, slab.high + 0.12, rib_col, band_col)

	# Perimeter maintenance walkway strip inside the parapet on large blocks.
	if slab.hx >= 22.0 and slab.hz >= 18.0:
		var walk_col := trim.darkened(0.28) if not blank else accent.darkened(0.18)
		var inset_a := RIM + 1.4
		var inset_b := RIM + 2.1
		var oa := _outline(slab, inset_a)
		var ob := _outline(slab, inset_b)
		for i in oa.size():
			var j := (i + 1) % oa.size()
			if oa[i].distance_to(oa[j]) < 0.2:
				continue
			_top(oa[i], oa[j], ob[i], ob[j], y, walk_col)
		if style == ARCH_BRUTALIST and not blank:
			# Crisp industrial accent bar just south of the north skylight wells.
			var sb := safe_x_bounds(slab, slab.hz - 12.2, slab.hz - 11.0, 5.0)
			if sb.y - sb.x > 10.0:
				_painted(Rect2(sb.x + 2.0, slab.hz - 12.0, (sb.y - sb.x) - 4.0, 0.9), slab.high + 0.14, accent.lerp(roof, 0.22))


func _build_roof_architecture(
	slab: UrbanPlan.Slab, roof: Color, wall: Color, trim: Color, accent: Color,
	style: int, seed_a: int, seed_b: int, blank: bool
) -> void:
	# Small collapsed strips get broken inner rubble coping & skylight hatches only.
	if slab.hx < 18.0 or slab.hz < 16.0:
		_build_small_slab_roof(slab, roof, wall, trim, accent, seed_a, seed_b)
		return

	if blank:
		# Institute Quarter armored stepped bunker crown!
		var z0 := -(slab.hz - 8.5)
		var z1 := slab.hz - 13.0
		var bx := safe_x_bounds(slab, z0, z1, 8.5)
		var x0 := bx.x
		var x1 := bx.y
		if x1 - x0 > 10.0 and z1 - z0 > 8.0:
			_stepped_deck(x0, z0, x1, z1, slab.high, 1.8, wall.darkened(0.08), trim, roof.darkened(0.08), true)
			# Twin heavy armored blast hatches near the visible south & north edges.
			_roof_box_rect(x0 + 4.0, z0 + 2.5, x0 + 14.0, z0 + 8.5, slab.high + 1.8, slab.high + 2.45, UrbanProps.STEEL_DARK, UrbanProps.STEEL)
			_roof_box_rect(x1 - 14.0, z0 + 2.5, x1 - 4.0, z0 + 8.5, slab.high + 1.8, slab.high + 2.45, UrbanProps.STEEL_DARK, UrbanProps.STEEL)
			# Hazard chevrons along the north roof step (highly visible on the south block!).
			for k in 6:
				var hx_bar := lerpf(x0 + 4.0, x1 - 10.0, float(k) / 5.0)
				_painted(Rect2(hx_bar, slab.hz - 7.8, 4.2, 1.4), slab.high + 0.14, UrbanProps.HAZARD if k % 2 == 0 else UrbanProps.INK)
		return

	match style:
		ARCH_DECO:
			_roof_deco(slab, roof, wall, trim, accent)
		ARCH_BRUTALIST:
			_roof_brutalist(slab, roof, wall, trim, accent)
		ARCH_FACTORY:
			_roof_factory(slab, roof, wall, trim, accent)
		ARCH_ARCADE:
			_roof_arcade(slab, roof, wall, trim, accent, seed_a, seed_b)
		ARCH_COURTYARD:
			_roof_courtyard(slab, roof, wall, trim, accent)


func _build_small_slab_roof(slab: UrbanPlan.Slab, roof: Color, wall: Color, trim: Color, accent: Color, seed_a: int, seed_b: int) -> void:
	# Collapsed wall strips / narrow slabs: add a clean linear skylight monitor
	# or stepped parapet block so even narrow ruins have strong silhouette!
	if slab.hx > slab.hz * 1.4 and slab.hx >= 14.0:
		_pitched_skylight(-slab.hx * 0.45, -2.0, slab.hx * 0.45, 2.0, slab.high, 1.4, wall.darkened(0.1), CLERESTORY_GLASS, trim)
	elif slab.hz > slab.hx * 1.4 and slab.hz >= 14.0:
		var count := 2
		for k in count:
			var cz := lerpf(-slab.hz * 0.45, slab.hz * 0.45, (float(k) + 0.5) / float(count))
			_roof_box_rect(-2.4, cz - 3.6, 2.4, cz + 3.6, slab.high, slab.high + 1.15, wall.darkened(0.15), accent if (seed_a + seed_b + k) % 2 == 0 else roof.lightened(0.16))


# ARCH_DECO: Stepped Art-Deco mezzanine deck + oxidized-copper vaulted skylight spine
# + visible north-edge deco skylight court!
func _roof_deco(slab: UrbanPlan.Slab, roof: Color, wall: Color, trim: Color, accent: Color) -> void:
	var z0 := -(slab.hz - 7.5)
	var z1 := slab.hz - 13.5
	var bx := safe_x_bounds(slab, z0, z1, 7.5)
	var x0 := bx.x
	var x1 := bx.y
	if x1 - x0 < 10.0 or z1 - z0 < 8.0:
		return
	var deck_top := slab.high + 2.2
	_stepped_deck(x0, z0, x1, z1, slab.high, 2.2, wall, trim, roof.lightened(0.05), true)

	# Bold oxidized-copper clerestory skylight monitor along the visible south terrace edge!
	var sk_w := minf((x1 - x0) * 0.34, 15.0)
	if slab.tower > 0:
		# Place flanking copper monitors east & west of the centre tower!
		var fw := minf(13.0, (x1 - x0) * 0.24)
		_pitched_skylight(x0 + 3.0, z0 + 2.2, x0 + 3.0 + fw, z0 + 7.4, deck_top, 1.55, accent, CLERESTORY_GLASS, trim)
		_pitched_skylight(x1 - 3.0 - fw, z0 + 2.2, x1 - 3.0, z0 + 7.4, deck_top, 1.55, accent, CLERESTORY_GLASS, trim)
	else:
		_pitched_skylight(x0 + 3.5, z0 + 2.2, x0 + 3.5 + sk_w, z0 + 7.8, deck_top, 1.65, accent, CLERESTORY_GLASS, trim)
		_pitched_skylight(x1 - 3.5 - sk_w, z0 + 2.2, x1 - 3.5, z0 + 7.8, deck_top, 1.65, accent, CLERESTORY_GLASS, trim)

	# Low decorative skylight + copper trim court near the visible north roof belt
	# (kept ≤ 1.3m above roof so it never hides the street north of the block!).
	var nz0 := slab.hz - 10.6
	var nz1 := slab.hz - 5.2
	var nb := safe_x_bounds(slab, nz0, nz1, 4.5)
	if nb.y - nb.x >= 22.0:
		var mid_x := (nb.x + nb.y) * 0.5
		_pitched_skylight(nb.x + 1.5, nz0, mid_x - 3.0, nz1, slab.high, 1.15, accent, CLERESTORY_GLASS, trim)
		_pitched_skylight(mid_x + 3.0, nz0, nb.y - 1.5, nz1, slab.high, 1.15, accent, CLERESTORY_GLASS, trim)


# ARCH_BRUTALIST: Asymmetric twin stepped concrete service wings + coffered north skylight wells!
func _roof_brutalist(slab: UrbanPlan.Slab, roof: Color, wall: Color, trim: Color, accent: Color) -> void:
	var z0 := -(slab.hz - 6.5)
	var z1 := slab.hz - 13.5
	var bx := safe_x_bounds(slab, z0, z1, 6.0)
	if slab.hx >= 34.0 and z1 - z0 >= 10.0:
		# West stepped brutalist wing (+2.6m) with heavy concrete cross-beams!
		var wx0 := bx.x
		var wx1 := -slab.hx * 0.34
		if wx1 - wx0 >= 8.0:
			_stepped_deck(wx0, z0, wx1, z1, slab.high, 2.6, wall, trim, roof.darkened(0.06), true)
			for k in 3:
				var bz := lerpf(z0 + 3.0, z1 - 3.0, float(k) / 2.0)
				_roof_box_rect(wx0 - 0.3, bz - 0.55, wx1 + 0.3, bz + 0.55, slab.high + 2.6, slab.high + 3.15, wall.darkened(0.12), trim)

		# East lower stepped brutalist wing (+1.8m) with dark coffered glass skylights!
		var ex0 := slab.hx * 0.34
		var ex1 := bx.y
		if ex1 - ex0 >= 8.0:
			_stepped_deck(ex0, z0, ex1, z1, slab.high, 1.8, wall.darkened(0.06), trim, roof.lightened(0.04), true)
			var coffer_cols := 2
			for r in 3:
				for c in coffer_cols:
					var cx0 := lerpf(ex0 + 2.2, ex1 - 2.2, float(c) / float(coffer_cols)) + 0.6
					var cx1 := lerpf(ex0 + 2.2, ex1 - 2.2, float(c + 1) / float(coffer_cols)) - 0.6
					var cz0 := lerpf(z0 + 2.2, z1 - 2.2, float(r) / 3.0) + 0.6
					var cz1 := lerpf(z0 + 2.2, z1 - 2.2, float(r + 1) / 3.0) - 0.6
					_roof_box_rect(cx0, cz0, cx1, cz1, slab.high + 1.8, slab.high + 2.35, wall.darkened(0.15), CLERESTORY_GLASS)
	elif bx.y - bx.x >= 8.0:
		# Split block: single stepped brutalist penthouse deck.
		_stepped_deck(bx.x, z0, bx.y, z1, slab.high, 2.1, wall, trim, roof.lightened(0.04), true)

	# Visible north-belt concrete waffle skylight bay (low profile, crisp ink edges!).
	var nz0 := slab.hz - 10.2
	var nz1 := slab.hz - 5.0
	var nb := safe_x_bounds(slab, nz0, nz1, 5.5)
	if nb.y - nb.x >= 16.0:
		for k in 3:
			var bx0 := lerpf(nb.x, nb.y, float(k) / 3.0) + 1.0
			var bx1 := lerpf(nb.x, nb.y, float(k + 1) / 3.0) - 1.0
			if bx1 - bx0 > 4.0:
				_roof_box_rect(bx0, nz0, bx1, nz1, slab.high, slab.high + 0.95, wall.darkened(0.1), CLERESTORY_GLASS)
				# Bold concrete rib across the skylight bay.
				var mx := (bx0 + bx1) * 0.5
				_roof_box_rect(mx - 0.45, nz0 - 0.25, mx + 0.45, nz1 + 0.25, slab.high, slab.high + 1.32, trim, trim.lightened(0.06))
	# Industrial accent stripe on south terrace lip.
	var sb := safe_x_bounds(slab, -slab.hz + 4.0, -slab.hz + 5.6, 5.0)
	if sb.y - sb.x > 8.0:
		_painted(Rect2(sb.x + 2.0, -slab.hz + 4.2, (sb.y - sb.x) - 4.0, 1.2), slab.high + 0.14, accent)


# ARCH_FACTORY: Iconic 3D Sawtooth North-Light Roof Ridges!
func _roof_factory(slab: UrbanPlan.Slab, roof: Color, wall: Color, trim: Color, accent: Color) -> void:
	var z0 := -(slab.hz - 6.0)
	var z1 := slab.hz - 13.0
	var bx := safe_x_bounds(slab, z0, z1, 6.0)
	var x0 := bx.x
	var x1 := bx.y
	if x1 - x0 < 10.0 or z1 - z0 < 10.0:
		return

	# If there's a central tower, split sawtooth bays cleanly to left & right wings!
	var spans: Array[Vector2] = []
	if slab.tower > 0 and slab.hx >= 34.0:
		spans.append(Vector2(x0, -14.5))
		spans.append(Vector2(14.5, x1))
	else:
		spans.append(Vector2(x0, x1))

	var pitch := 9.2
	var ridge_h := 2.75
	var rows := maxi(2, int(floor((z1 - z0) / pitch)))
	var actual_pitch := (z1 - z0) / float(rows)
	var slope_col := roof.lerp(wall, 0.30).lightened(0.08)
	var end_col := wall.darkened(0.06)

	for span in spans:
		if span.y - span.x < 7.0:
			continue
		for r in rows:
			var rz0 := z0 + float(r) * actual_pitch
			var rz1 := rz0 + actual_pitch - 0.35
			_sawtooth_bay(span.x, span.y, rz0, rz1, slab.high, ridge_h, slope_col, CLERESTORY_GLASS, end_col, trim)

	# Low sawtooth monitor strip along the visible north edge (height 1.25m, safe for sightlines!).
	var nz0 := slab.hz - 10.0
	var nz1 := slab.hz - 4.6
	var nb := safe_x_bounds(slab, nz0, nz1, 4.5)
	if nb.y - nb.x >= 20.0:
		var mid_x := (nb.x + nb.y) * 0.5
		_sawtooth_bay(nb.x + 1.0, mid_x - 3.5, nz0, nz1, slab.high, 1.25, slope_col, CLERESTORY_GLASS, end_col, trim)
		_sawtooth_bay(mid_x + 3.5, nb.y - 1.0, nz0, nz1, slab.high, 1.25, slope_col, CLERESTORY_GLASS, end_col, trim)
	# Accent industrial hazard stripe along south loading rim.
	var sb := safe_x_bounds(slab, -slab.hz + 3.2, -slab.hz + 4.6, 5.0)
	if sb.y - sb.x > 8.0:
		_painted(Rect2(sb.x + 2.0, -slab.hz + 3.4, (sb.y - sb.x) - 4.0, 1.0), slab.high + 0.12, accent)


# ARCH_ARCADE: Sleek Glass Atrium Monitor + Graphic Rooftop Helipad!
func _roof_arcade(slab: UrbanPlan.Slab, roof: Color, wall: Color, trim: Color, accent: Color, seed_a: int, seed_b: int) -> void:
	# Sleek south-visible pitched glass atrium monitor with steel ribs.
	var az0 := -slab.hz + 7.5
	var az1 := -slab.hz + 15.5
	var ab := safe_x_bounds(slab, az0, az1, 6.5)
	var ax0 := maxf(ab.x, -22.0)
	var ax1 := minf(ab.y, 22.0)
	if ax1 - ax0 > 10.0 and az1 < slab.hz - 14.0:
		_pitched_skylight(ax0, az0, ax1, az1, slab.high, 2.2, wall.lightened(0.06), CLERESTORY_GLASS, trim)
		# Crisp exterior steel arch ribs across the glass monitor!
		var ribs := maxi(3, int(round((ax1 - ax0) / 6.5)))
		for k in ribs + 1:
			var rx := lerpf(ax0, ax1, float(k) / float(ribs))
			_roof_box_rect(rx - 0.22, az0 - 0.15, rx + 0.22, az1 + 0.15, slab.high, slab.high + 2.32, UrbanProps.STEEL_DARK, trim)

	# Bold graphic rooftop Helipad + opposite terrace deck near the visible north rim!
	var nb := safe_x_bounds(slab, slab.hz - 14.5, slab.hz - 5.2, 5.0)
	if nb.y - nb.x >= 34.0 and slab.hz >= 24.0:
		var side := 1.0 if UrbanPlan.dice(seed_a, seed_b, 87) < 0.5 else -1.0
		var hx_pad := clampf(side * (slab.hx * 0.42), nb.x + 7.5, nb.y - 7.5)
		var hz_pad := slab.hz - 11.5
		_helipad(hx_pad, hz_pad, 6.2, slab.high + 0.14, roof.darkened(0.14), PAINT, UrbanProps.HAZARD)

		var other := -side
		var cx_deck := clampf(other * (slab.hx * 0.42), nb.x + 9.0, nb.y - 9.0)
		_stepped_deck(cx_deck - 8.2, slab.hz - 13.8, cx_deck + 8.2, slab.hz - 5.4, slab.high, 0.95, wall, trim, accent.lerp(roof, 0.45), false)


# ARCH_COURTYARD: Bold U-Shaped Stepped Penthouse Wing wrapping a recessed roof court!
func _roof_courtyard(slab: UrbanPlan.Slab, roof: Color, wall: Color, trim: Color, accent: Color) -> void:
	if slab.hx < 26.0 or slab.hz < 22.0:
		var z0 := -(slab.hz - 5.5)
		var z1 := slab.hz - 12.5
		var bx := safe_x_bounds(slab, z0, z1, 5.5)
		if bx.y - bx.x >= 8.0:
			_stepped_deck(bx.x, z0, bx.y, z1, slab.high, 2.0, wall, trim, roof.lightened(0.06), true)
		return

	var ix := slab.hx - 13.0
	var oz_s := -(slab.hz - 4.0)
	var iz_s := -(slab.hz - 13.0)
	var oz_n := slab.hz - 13.0
	var wing_h := 2.2
	var wing_roof := roof.lerp(accent, 0.24)

	# South bar of the U-penthouse (chamfer-safe so wide 18 m corners never overhang!).
	var sb := safe_x_bounds(slab, oz_s, iz_s, 4.0)
	if sb.y - sb.x >= 10.0:
		_stepped_deck(sb.x, oz_s, sb.y, iz_s, slab.high, wing_h, wall, trim, wing_roof, true)
	# West arm & East arm reaching north (chamfer-safe at both south and north ends!).
	var arm_b := safe_x_bounds(slab, iz_s, oz_n, 4.0)
	if oz_n > iz_s + 4.0:
		if -ix - arm_b.x >= 4.5:
			_stepped_deck(arm_b.x, iz_s, -ix, oz_n, slab.high, wing_h, wall, trim, wing_roof, true)
		if arm_b.y - ix >= 4.5:
			_stepped_deck(ix, iz_s, arm_b.y, oz_n, slab.high, wing_h, wall, trim, wing_roof, true)

	# Terracotta/sage courtyard skylight lantern in the open northern roof court (low, 1.1m tall).
	var nz0 := slab.hz - 10.4
	var nz1 := slab.hz - 5.0
	var nb := safe_x_bounds(slab, nz0, nz1, 6.0)
	if nb.y - nb.x >= 12.0:
		var sx0 := maxf(nb.x, -ix * 0.65)
		var sx1 := minf(nb.y, ix * 0.65)
		if sx1 - sx0 >= 8.0:
			_pitched_skylight(sx0, nz0, sx1, nz1, slab.high, 1.1, accent, CLERESTORY_GLASS, trim)
	# Crisp courtyard paving trim stripes inside the sunken court.
	_painted(Rect2(-ix + 2.0, iz_s + 2.0, (ix - 2.0) * 2.0, 1.0), slab.high + 0.10, trim.darkened(0.18))


# --- Low-level architectural geometry primitives ------------------------------

# A 3D rectangular prism protruding outward from a wall segment [p0, p1].
# `d0` to `d1` is along `out` (negative = recessed into wall, positive = protruding).
func _wall_box(
	p0: Vector2, p1: Vector2, out: Vector2, d0: float, d1: float,
	low: float, high: float, side_col: Color, top_col: Color
) -> void:
	var a0 := p0 + out * d0
	var b0 := p1 + out * d0
	var a1 := p0 + out * d1
	var b1 := p1 + out * d1
	var dir := (p1 - p0).normalized()
	var ha0 := _height(a0)
	var hb0 := _height(b0)
	var ha1 := _height(a1)
	var hb1 := _height(b1)
	# Front face (+out)
	_strip(a1, b1, ha1, hb1, low, high, out, side_col)
	# Left & right end cheeks (-dir, +dir)
	_strip(a0, a1, ha0, ha1, low, high, -dir, side_col.darkened(0.14))
	_strip(b1, b0, hb1, hb0, low, high, dir, side_col.darkened(0.14))
	# Top cap (+UP) and underside soffit (-UP)
	_top(a1, b1, a0, b0, high, top_col)
	_bottom(a1, b1, a0, b0, low, side_col.darkened(0.32))


# A 3D sloped shopfront awning or industrial canopy projecting from [p0, p1].
func _angled_awning(
	p0: Vector2, p1: Vector2, out: Vector2, top_y: float, front_y: float,
	reach: float, col_a: Color, col_b: Color, striped: bool
) -> void:
	var dir := (p1 - p0).normalized()
	var stripes := 5 if striped else 1
	var valence_h := 0.24 if striped else 0.14
	for s in stripes:
		var t0 := float(s) / float(stripes)
		var t1 := float(s + 1) / float(stripes)
		var a0 := p0.lerp(p1, t0)
		var b0 := p0.lerp(p1, t1)
		var a1 := a0 + out * reach
		var b1 := b0 + out * reach
		var col := col_a if s % 2 == 0 else col_b
		# Sloped top canvas/steel sheet
		var va := Vector3(a0.x, _height(a0) + top_y, -a0.y)
		var vb := Vector3(b0.x, _height(b0) + top_y, -b0.y)
		var vc := Vector3(b1.x, _height(b1) + front_y, -b1.y)
		var vd := Vector3(a1.x, _height(a1) + front_y, -a1.y)
		var slope_n := Vector3(out.x * (top_y - front_y), reach, -out.y * (top_y - front_y)).normalized()
		_tri(va, vb, vc, slope_n, col)
		_tri(va, vc, vd, slope_n, col)
		# Front vertical valance lip (catches crisp outline!)
		_strip(a1, b1, _height(a1), _height(b1), front_y - valence_h, front_y, out, col.darkened(0.12))
	# Side triangular gussets so the awning reads as a solid 3D wedge.
	var p0_out := p0 + out * reach
	var p1_out := p1 + out * reach
	var g0_top := Vector3(p0.x, _height(p0) + top_y, -p0.y)
	var g0_bot := Vector3(p0.x, _height(p0) + front_y, -p0.y)
	var g0_tip := Vector3(p0_out.x, _height(p0_out) + front_y, -p0_out.y)
	_tri(g0_top, g0_bot, g0_tip, Vector3(-dir.x, 0.0, dir.y), col_a.darkened(0.22))
	var g1_top := Vector3(p1.x, _height(p1) + top_y, -p1.y)
	var g1_bot := Vector3(p1.x, _height(p1) + front_y, -p1.y)
	var g1_tip := Vector3(p1_out.x, _height(p1_out) + front_y, -p1_out.y)
	_tri(g1_top, g1_tip, g1_bot, Vector3(dir.x, 0.0, -dir.y), col_a.darkened(0.22))


# A 4-corner prism standing between y0 and y1 (p0->p1->p2->p3 around perimeter).
func _quad_prism(
	p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2,
	y0: float, y1: float, side_col: Color, top_col: Color
) -> void:
	var pts: Array[Vector2] = [p0, p1, p2, p3]
	for k in 4:
		var a := pts[k]
		var b := pts[(k + 1) % 4]
		var run := b - a
		var ln := run.length()
		if ln < 0.02:
			continue
		var out := Vector2(run.y, -run.x) / ln
		_strip(a, b, _height(a), _height(b), y0, y1, out, side_col)
	var up := PackedVector3Array()
	for p in pts:
		up.append(Vector3(p.x, _height(p) + y1, -p.y))
	_tri(up[0], up[1], up[2], Vector3.UP, top_col)
	_tri(up[0], up[2], up[3], Vector3.UP, top_col)


# Axis-aligned rectangular box on the roof from (x0, z0) to (x1, z1), heights y0..y1.
func _roof_box_rect(
	x0: float, z0: float, x1: float, z1: float,
	y0: float, y1: float, side_col: Color, top_col: Color
) -> void:
	if x1 <= x0 + 0.05 or z1 <= z0 + 0.05:
		return
	_quad_prism(
		Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1),
		y0, y1, side_col, top_col
	)


# Stepped architectural roof terrace / penthouse volume with clerestory ribbon
# windows and a pale perimeter coping rim!
func _stepped_deck(
	x0: float, z0: float, x1: float, z1: float,
	base_y: float, rise: float, wall_col: Color, trim_col: Color, top_col: Color,
	with_windows: bool
) -> void:
	if x1 - x0 < 3.0 or z1 - z0 < 3.0:
		return
	var top_y := base_y + rise
	var rim := 0.55
	var coping_h := 0.28
	var corners: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	var inner: Array[Vector2] = [
		Vector2(x0 + rim, z0 + rim), Vector2(x1 - rim, z0 + rim),
		Vector2(x1 - rim, z1 - rim), Vector2(x0 + rim, z1 - rim),
	]
	for k in 4:
		var a := corners[k]
		var b := corners[(k + 1) % 4]
		var run := b - a
		var ln := run.length()
		if ln < 0.05:
			continue
		var out := Vector2(run.y, -run.x) / ln
		var ha := _height(a)
		var hb := _height(b)
		if with_windows and rise >= 1.6 and out.y < 0.5:
			_strip(a, b, ha, hb, base_y, base_y + rise * 0.35, out, wall_col)
			_strip(a, b, ha, hb, base_y + rise * 0.35, base_y + rise * 0.72, out, CLERESTORY_GLASS)
			_strip(a, b, ha, hb, base_y + rise * 0.72, top_y + coping_h, out, trim_col)
		else:
			_strip(a, b, ha, hb, base_y, top_y, out, wall_col)
			_strip(a, b, ha, hb, top_y, top_y + coping_h, out, trim_col)
		# Parapet coping cap + inner drop to the stepped deck roof!
		var ia := inner[k]
		var ib := inner[(k + 1) % 4]
		_top(a, b, ia, ib, top_y + coping_h, trim_col.lightened(0.06))
		_strip(ib, ia, _height(ib), _height(ia), top_y, top_y + coping_h, -out, wall_col.darkened(0.28))

	# Recessed flat roof inside the stepped deck.
	_painted(Rect2(x0 + rim, z0 + rim, (x1 - x0) - rim * 2.0, (z1 - z0) - rim * 2.0), top_y, top_col)


# A bold 3D sawtooth factory roof prism spanning [x0, x1] x [z0, z1].
# Gently slopes up toward the north edge (z1), with a steep glazed north-light face!
func _sawtooth_bay(
	x0: float, x1: float, z0: float, z1: float,
	base_y: float, rise: float, slope_col: Color, glass_col: Color, end_col: Color, ridge_col: Color
) -> void:
	if x1 - x0 < 2.0 or z1 - z0 < 2.0:
		return
	var peak_z := lerpf(z0, z1, 0.78)
	var sw := Vector2(x0, z0)
	var se := Vector2(x1, z0)
	var pw := Vector2(x0, peak_z)
	var pe := Vector2(x1, peak_z)
	var nw := Vector2(x0, z1)
	var ne := Vector2(x1, z1)

	var v_sw := Vector3(sw.x, _height(sw) + base_y, -sw.y)
	var v_se := Vector3(se.x, _height(se) + base_y, -se.y)
	var v_pw := Vector3(pw.x, _height(pw) + base_y + rise, -pw.y)
	var v_pe := Vector3(pe.x, _height(pe) + base_y + rise, -pe.y)
	var v_nw := Vector3(nw.x, _height(nw) + base_y, -nw.y)
	var v_ne := Vector3(ne.x, _height(ne) + base_y, -ne.y)

	# Long sunlit south-facing roof slope!
	var n_south := Vector3(0.0, peak_z - z0, rise).normalized()
	_tri(v_sw, v_se, v_pe, n_south, slope_col)
	_tri(v_sw, v_pe, v_pw, n_south, slope_col)
	# Steep glazed north-light clerestory face!
	var n_north := Vector3(0.0, z1 - peak_z, -rise).normalized()
	_tri(v_pw, v_pe, v_ne, n_north, glass_col)
	_tri(v_pw, v_ne, v_nw, n_north, glass_col)
	# Triangular gable end walls (west & east)
	_tri(v_sw, v_pw, v_nw, Vector3(-1.0, 0.0, 0.0), end_col)
	_tri(v_se, v_ne, v_pe, Vector3(1.0, 0.0, 0.0), end_col)
	# Crisp steel ridge cap bar along the crest (gives razor-sharp drafting line!).
	_roof_box_rect(x0 - 0.12, peak_z - 0.22, x1 + 0.12, peak_z + 0.22, base_y + rise - 0.15, base_y + rise + 0.16, ridge_col.darkened(0.14), ridge_col)


# A double-pitched glazed atrium / skylight monitor running east-west.
func _pitched_skylight(
	x0: float, z0: float, x1: float, z1: float,
	base_y: float, rise: float, curb_col: Color, glass_col: Color, ridge_col: Color
) -> void:
	if x1 - x0 < 2.0 or z1 - z0 < 2.0:
		return
	var curb_h := minf(0.45, rise * 0.35)
	_roof_box_rect(x0, z0, x1, z1, base_y, base_y + curb_h, curb_col, curb_col.darkened(0.12))
	var mid_z := (z0 + z1) * 0.5
	var y_eave := base_y + curb_h
	var y_peak := base_y + rise
	var half_z := (z1 - z0) * 0.5

	var sw := Vector3(x0, _height(Vector2(x0, z0)) + y_eave, -z0)
	var se := Vector3(x1, _height(Vector2(x1, z0)) + y_eave, -z0)
	var nw := Vector3(x0, _height(Vector2(x0, z1)) + y_eave, -z1)
	var ne := Vector3(x1, _height(Vector2(x1, z1)) + y_eave, -z1)
	var pw := Vector3(x0, _height(Vector2(x0, mid_z)) + y_peak, -mid_z)
	var pe := Vector3(x1, _height(Vector2(x1, mid_z)) + y_peak, -mid_z)

	var n_s := Vector3(0.0, half_z, y_peak - y_eave).normalized()
	var n_n := Vector3(0.0, half_z, -(y_peak - y_eave)).normalized()
	_tri(sw, se, pe, n_s, glass_col.lightened(0.06))
	_tri(sw, pe, pw, n_s, glass_col.lightened(0.06))
	_tri(pw, pe, ne, n_n, glass_col.darkened(0.08))
	_tri(pw, ne, nw, n_n, glass_col.darkened(0.08))
	_tri(sw, pw, nw, Vector3(-1.0, 0.0, 0.0), curb_col)
	_tri(se, ne, pe, Vector3(1.0, 0.0, 0.0), curb_col)
	_roof_box_rect(x0 - 0.1, mid_z - 0.18, x1 + 0.1, mid_z + 0.18, y_peak - 0.12, y_peak + 0.14, ridge_col.darkened(0.1), ridge_col)


# Bold graphic rooftop Helipad (dark octadecagon pad, painted ring, crisp H).
func _helipad(cx: float, cz: float, radius: float, high: float, pad_col: Color, ring_col: Color, accent_col: Color) -> void:
	var segs := 16
	var centre := Vector3(cx, _height(Vector2(cx, cz)) + high, -cz)
	var inner_r := radius * 0.84
	for k in segs:
		var a0 := TAU * float(k) / float(segs)
		var a1 := TAU * float(k + 1) / float(segs)
		var p0 := Vector2(cx + cos(a0) * radius, cz + sin(a0) * radius)
		var p1 := Vector2(cx + cos(a1) * radius, cz + sin(a1) * radius)
		var q0 := Vector2(cx + cos(a0) * inner_r, cz + sin(a0) * inner_r)
		var q1 := Vector2(cx + cos(a1) * inner_r, cz + sin(a1) * inner_r)
		var vp0 := Vector3(p0.x, _height(p0) + high, -p0.y)
		var vp1 := Vector3(p1.x, _height(p1) + high, -p1.y)
		var vq0 := Vector3(q0.x, _height(q0) + high, -q0.y)
		var vq1 := Vector3(q1.x, _height(q1) + high, -q1.y)
		_tri(centre, vq0, vq1, Vector3.UP, pad_col)
		var seg_ring := accent_col if k % 4 == 0 else ring_col
		_tri(vq0, vp0, vp1, Vector3.UP, seg_ring)
		_tri(vq0, vp1, vq1, Vector3.UP, seg_ring)
	# Painted H in the middle.
	var hw := radius * 0.42
	var hh := radius * 0.48
	var bar := radius * 0.16
	_painted(Rect2(cx - hw, cz - hh, bar, hh * 2.0), high + 0.04, ring_col)
	_painted(Rect2(cx + hw - bar, cz - hh, bar, hh * 2.0), high + 0.04, ring_col)
	_painted(Rect2(cx - hw + bar, cz - bar * 0.5, (hw - bar) * 2.0, bar), high + 0.04, ring_col)


func _height(p: Vector2) -> float:
	return DesertTerrain.ground_height(_mid.x + p.x, _mid.y + p.y)


# The slab's corners round from the south-west, about its middle.
static func _outline(slab: UrbanPlan.Slab, inset: float) -> PackedVector2Array:
	var hx := slab.hx - inset
	var hz := slab.hz - inset
	var out := PackedVector2Array()
	var trim := inset * 0.586
	var sw := maxf(0.0, slab.cut.x - trim)
	var se := maxf(0.0, slab.cut.y - trim)
	var ne := maxf(0.0, slab.cut.z - trim)
	var nw := maxf(0.0, slab.cut.w - trim)
	out.append(Vector2(-hx + sw, -hz))
	out.append(Vector2(hx - se, -hz))
	out.append(Vector2(hx, -hz + se))
	out.append(Vector2(hx, hz - ne))
	out.append(Vector2(hx - ne, hz))
	out.append(Vector2(-hx + nw, hz))
	out.append(Vector2(-hx, hz - nw))
	out.append(Vector2(-hx, -hz + sw))
	return out


func _tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	var turned := (b - a).cross(c - a).dot(normal) > 0.0 # front faces wind clockwise
	_verts.append(a)
	_verts.append(c if turned else b)
	_verts.append(b if turned else c)
	for _i in 3:
		_normals.append(normal)
		_colors.append(color)


# A stretch of wall between two heights over the ground.
func _strip(p0: Vector2, p1: Vector2, h0: float, h1: float, low: float, high: float, out: Vector2, color: Color) -> void:
	var a := Vector3(p0.x, h0 + low, -p0.y)
	var b := Vector3(p1.x, h1 + low, -p1.y)
	var c := Vector3(p1.x, h1 + high, -p1.y)
	var d := Vector3(p0.x, h0 + high, -p0.y)
	var normal := Vector3(out.x, 0.0, -out.y)
	_tri(a, b, c, normal, color)
	_tri(a, c, d, normal, color)


func _top(p0: Vector2, p1: Vector2, q0: Vector2, q1: Vector2, high: float, color: Color) -> void:
	# (q0 is inside p0 and q1 inside p1.)
	var a := Vector3(p0.x, _height(p0) + high, -p0.y)
	var b := Vector3(p1.x, _height(p1) + high, -p1.y)
	var c := Vector3(q1.x, _height(q1) + high, -q1.y)
	var d := Vector3(q0.x, _height(q0) + high, -q0.y)
	_tri(a, b, c, Vector3.UP, color)
	_tri(a, c, d, Vector3.UP, color)


func _bottom(p0: Vector2, p1: Vector2, q0: Vector2, q1: Vector2, low: float, color: Color) -> void:
	var a := Vector3(p0.x, _height(p0) + low, -p0.y)
	var b := Vector3(p1.x, _height(p1) + low, -p1.y)
	var c := Vector3(q1.x, _height(q1) + low, -q1.y)
	var d := Vector3(q0.x, _height(q0) + low, -q0.y)
	_tri(a, c, b, Vector3.DOWN, color)
	_tri(a, d, c, Vector3.DOWN, color)


func _roof(slab: UrbanPlan.Slab, color: Color) -> void:
	var hx := slab.hx - 0.3
	var hz := slab.hz - 0.3
	var rows := PackedFloat64Array()
	var count := maxi(1, int(ceil(hz * 2.0 / 9.0)))
	for n in count + 1:
		rows.append(-hz + hz * 2.0 * float(n) / float(count))
	for cut: float in [slab.cut.x, slab.cut.y]:
		if cut > 0.5:
			rows.append(-hz + cut)
	for cut: float in [slab.cut.z, slab.cut.w]:
		if cut > 0.5:
			rows.append(hz - cut)
	rows.sort()
	var columns := maxi(1, int(ceil(hx * 2.0 / 9.0)))
	var before := PackedVector3Array()
	for z in rows:
		var south := z + hz
		var north := hz - z
		var west := -hx + maxf(0.0, maxf(slab.cut.x - south, slab.cut.w - north))
		var east := hx - maxf(0.0, maxf(slab.cut.y - south, slab.cut.z - north))
		var line := PackedVector3Array()
		for n in columns + 1:
			var p := Vector2(lerpf(west, east, float(n) / float(columns)), z)
			line.append(Vector3(p.x, _height(p) + slab.high, -p.y))
		if not before.is_empty():
			for n in columns:
				_tri(before[n], before[n + 1], line[n + 1], Vector3.UP, color)
				_tri(before[n], line[n + 1], line[n], Vector3.UP, color)
		before = line


# The sector's number, twelve metres tall, upright to the camera, plus crisp
# drafted corner registration brackets.
func _number(slab: UrbanPlan.Slab, roof: Color, style: int, seed_a: int, seed_b: int, blank: bool) -> void:
	if slab.hx < 20.0 or slab.hz < 12.0:
		return
	# Skip big centre number on sawtooth factory roofs (place a smaller stencil near the north rim instead).
	var text := str(slab.number)
	var step := DIGIT_WIDE + 2.4
	var middle := -slab.hx * 0.56 if slab.tower > 0 else 0.0
	var num_z := 0.0
	var scale := 1.0
	if not blank and style == ARCH_FACTORY and slab.hx >= 20.0 and slab.hz >= 18.0:
		num_z = slab.hz - 7.6
		middle = 0.0
		scale = 0.52
		step *= scale
	var base_elev := roof_elevation_at(slab, middle, num_z, seed_a, seed_b, blank)
	var y := slab.high + base_elev + 0.24
	var color := roof.lerp(PAINT, 0.72)
	for n in text.length():
		var x := middle + (float(n) - float(text.length() - 1) * 0.5) * step
		var strokes := STROKES[int(text[n])]
		var w := DIGIT_WIDE * 0.5 * scale
		var h := DIGIT_HIGH * 0.5 * scale
		var b := DIGIT_BOLD * scale
		var gap := 0.22 * scale # the bridges of a stencil
		var bars: Array[Rect2] = [
			Rect2(x - w + b, num_z + h - b, w * 2.0 - b * 2.0, b),
			Rect2(x + w - b, num_z + gap, b, h - gap),
			Rect2(x + w - b, num_z - h, b, h - gap),
			Rect2(x - w + b, num_z - h, w * 2.0 - b * 2.0, b),
			Rect2(x - w, num_z - h, b, h - gap),
			Rect2(x - w, num_z + gap, b, h - gap),
			Rect2(x - w + b, num_z - b * 0.5, w * 2.0 - b * 2.0, b),
		]
		for bar in 7:
			if strokes & (1 << bar):
				_painted(bars[bar], y, color)
	# Drafted corner registration brackets framing the sector stencil.
	var span_w := (float(text.length()) * step) * 0.5 + 1.6 * scale
	var span_h := DIGIT_HIGH * 0.5 * scale + 1.4 * scale
	var arm := 2.4 * scale
	var thick := 0.55 * scale
	var bcol := roof.lerp(PAINT, 0.45)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cx := middle + sx * span_w
			var cz := num_z + sz * span_h
			_painted(Rect2(cx - (arm if sx > 0.0 else 0.0), cz - (thick if sz > 0.0 else 0.0), arm, thick), y, bcol)
			_painted(Rect2(cx - (thick if sx > 0.0 else 0.0), cz - (arm if sz > 0.0 else 0.0), thick, arm), y, bcol)


func _painted(bar: Rect2, high: float, color: Color) -> void:
	var a := bar.position
	var c := bar.end
	var corners: Array[Vector2] = [a, Vector2(c.x, a.y), c, Vector2(a.x, c.y)]
	var up := PackedVector3Array()
	for p in corners:
		up.append(Vector3(p.x, _height(p) + high, -p.y))
	_tri(up[0], up[1], up[2], Vector3.UP, color)
	_tri(up[0], up[2], up[3], Vector3.UP, color)
