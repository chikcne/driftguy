class_name Garage
extends Node3D

# The garage of one outpost: its room, props and lighting. The outpost screen
# parks the car at the origin and orbits a camera around it. A garage is one
# script in scripts/garages/<outpost_id>.gd that extends this class and
# overrides _build(); scripts/garages/default.gd stands in for an outpost
# without one. design/GARAGE_GUIDE.md is the manual.
#
# Garage space, used by every position and angle here: the car stands at the
# origin on the floor (y = 0) with its nose toward +Z and its right side toward
# +X, the same axes ModelKit builds meshes in. An angle in degrees turns
# clockwise seen from above: 0 faces +Z, 90 faces +X. park_at() stands the car
# somewhere else: up on a platform, off to one side, or turned.
#
# The pieces:
#   park_at()     where the car stands, when it is not the origin
#   outside()     the land around the building: the biome's ground, sun and sky
#   ambience()    how bright the room is away from its lamps
#   shell()       floor, four walls with doors and windows, and a roof
#   wall(), floor_slab(), roof_slab()   the same, one at a time, for other shapes
#   wall_from(), piece()   a wall or any part of the building from your own mesh
#   open_side()   a side with no wall, to mount things on
#   in_the_way()  something tall in the room, which goes only while it hides the car
#   dig()         a hole in the land outside, for a pit
#   shape_land()  hills, or a slope down from the door, in place of flat land
#   car_moved()   override, to carry the car over a ramp of the garage's own
#   put()         stands a prop in the room; GarageWall.mount() fixes one to a wall
#   scenery()     stands one of the biome's own scenery props outside
#   hanging_lamp(), wall_lamp(), tube_light(), work_light(), fire_barrel(), lamp()
#   signboard()   a board with lettering
# GarageProps builds the prop meshes. GarageAir makes shafts of light and dust.

const PAINTED_SHADER := "res://shaders/look/garage_painted.gdshader"
const SKY_SHADER := "res://shaders/look/garage_sky.gdshader"
const MAX_LAMPS := 7 # the Mobile renderer lights a mesh with at most 8 lamps
const GROUND_METRES := 500.0
const GROUND_DROP := 0.06
const FOG_BEGIN := 45.0
const FOG_END := 150.0
const SKY_ZENITH_TINT := Color(0.5, 0.66, 0.92)
const WALL_THICKNESS := 0.3
const CAR_LOOK_HEIGHT := 0.85 # the camera looks at the car's middle, this far above its wheels
const WALL_STYLES := {
	# cell width, cell height (0 = full height), colour jitter, relief, running bond
	"plain": [0.0, 0.0, 0.0, 0.0, false],
	"corrugated": [0.42, 0.0, 0.07, 0.04, false],
	"planks": [0.32, 0.0, 0.12, 0.015, false],
	"blocks": [1.1, 0.5, 0.08, 0.02, true],
	"tiles": [0.5, 0.5, 0.05, 0.012, false],
	"panels": [2.2, 1.3, 0.06, 0.03, false],
	"slabs": [2.4, 2.4, 0.06, 0.0, false],
}

var outpost_id := ""
var biome_id := "desert"
var profile: Profile # the player's, for a garage that shows something of it; null in some tools
var interior: ShaderMaterial # the painted material of everything indoors
var exterior: ShaderMaterial # the same in daylight, for what stands outside
var ground: ShaderMaterial
var environment: Environment
var sun: DirectionalLight3D
var walls := {} # "front", "back", "left", "right" -> GarageWall, after shell()
var roof: GarageWall

# Where the camera starts and how far it may go. `yaw_deg` 0 looks back along
# +Z, at the nose of a car parked the usual way, and 90 looks at its right side.
var camera_home := {"yaw_deg": 32.0, "tilt_deg": 13.0, "distance": 8.6}
var camera_limits := {"min_distance": 4.6, "max_distance": 11.5, "min_tilt_deg": 4.0, "max_tilt_deg": 58.0}
var camera_centre := Vector3(0.0, CAR_LOOK_HEIGHT, 0.0) # the point the camera orbits and looks at
# Where the car stands and which way it faces; set them with park_at().
var car_spot := Vector3.ZERO
var car_yaw_deg := 0.0
var car_entry := Vector3(0.0, 0.0, -17.0) # where the car rolls in from
var car_exit := Vector3(0.0, 0.0, 19.0) # and where it leaves to
# Either may be straight above or below the spot instead: the car is then
# lowered or raised where it stands, and car_moved() tells the garage how high
# it is, to move a cage or a hoist deck with it.
# A car parked above or below the ground climbs to its spot over this many
# metres at the end of its way in, and comes down over them on its way out.
var car_ramp := 3.0

var _cutaways: Array[GarageWall] = []
var _flickers: Array[Dictionary] = []
var _lamps := 0
var _room_ambient := Color(0.36, 0.31, 0.33)
var _clock := 0.0


# Override this: build the room here.
func _build() -> void:
	pass


func build(for_outpost: String) -> void:
	outpost_id = for_outpost
	biome_id = Route.BIOME_ORDER[Route.outpost_biome(outpost_id)]
	interior = _painted_material()
	exterior = _painted_material()
	_build()
	if environment == null:
		outside()
	ambience(_room_ambient)
	if _lamps > MAX_LAMPS:
		push_warning("Garage %s has %d lamps; a mesh is lit by at most %d." % [outpost_id, _lamps, MAX_LAMPS])


# Dissolves the walls the camera has gone behind. Called every frame with the
# frame's seconds; with 0 the walls jump to how they should be.
func show_from(camera_position: Vector3, delta: float = 0.0) -> void:
	for cutaway in _cutaways:
		cutaway.show_from(camera_position, delta)


# Called by the outpost screen as it moves on: "arriving" (the car rolls in),
# "talking", "paying" (the weapons come off), "shopping", "leaving" (it rolls
# out). Override it to move something of the garage's own: a hoist, a gate.
func stage_changed(_stage: String) -> void:
	pass


# Called each time the car is moved on its way in or out, after it has been
# placed: `at` is where it is, in garage space. Override it to carry the car
# over ground of the garage's own, by setting `car.position.y` and tipping it
# with `car.rotation.x`: up a loading ramp, onto a wagon.
func car_moved(_car: Node3D, _at: Vector3) -> void:
	pass


# Stands the car at `spot` instead of the origin, facing `yaw_deg`, and moves
# the camera's centre and the car's way in and out to suit: it drives in from
# behind itself and out ahead, the distances shell() or you gave them. Raise
# `spot.y` for a car on a platform or a turntable deck. Call it after shell().
func park_at(spot: Vector3, yaw_deg: float = 0.0) -> void:
	var reach_in := Vector2(car_entry.x - car_spot.x, car_entry.z - car_spot.z).length()
	var reach_out := Vector2(car_exit.x - car_spot.x, car_exit.z - car_spot.z).length()
	var heading := Vector3(sin(deg_to_rad(yaw_deg)), 0.0, cos(deg_to_rad(yaw_deg)))
	car_spot = spot
	car_yaw_deg = yaw_deg
	camera_centre = spot + Vector3(0.0, CAR_LOOK_HEIGHT, 0.0)
	car_entry = Vector3(spot.x, 0.0, spot.z) - heading * reach_in
	car_exit = Vector3(spot.x, 0.0, spot.z) + heading * reach_out


func _process(delta: float) -> void:
	if _flickers.is_empty():
		return
	_clock += delta
	for flicker in _flickers:
		var light: Light3D = flicker["light"]
		var phase: float = flicker["phase"]
		var wobble := 0.82 + 0.12 * sin(_clock * 11.0 + phase) + 0.08 * sin(_clock * 23.7 + phase * 2.3)
		light.light_energy = float(flicker["energy"]) * wobble


# --- The land outside ---------------------------------------------------

# The biome the building stands in: its painted ground, sun, haze and sky.
# Leave `biome` empty for the biome this outpost opens into. Options:
#   "clock"              run seconds whose time of day to show (0 = morning)
#   "sun_yaw_deg"        where the sun stands, as a camera yaw (180 = behind the car)
#   "sun_elevation_deg"  how high; a low sun reaches further in through a door
#   "sealed"             true for a room with no outdoors (a shaft, a vault)
func outside(biome: String = "", opts: Dictionary = {}) -> void:
	if biome != "":
		biome_id = biome
	var mood := WorldLook.biome_mood(biome_id, float(opts.get("clock", 0.0)))
	var haze: Color = mood["haze"]
	var sealed: bool = opts.get("sealed", false)

	environment = Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(SKY_SHADER)
	sky_material.set_shader_parameter("horizon", haze)
	sky_material.set_shader_parameter("zenith", haze if sealed else haze.lerp(SKY_ZENITH_TINT * maxf(haze.get_luminance(), 0.05) * 1.15, 0.6))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = haze
	environment.fog_depth_begin = FOG_BEGIN
	environment.fog_depth_end = FOG_END
	environment.fog_sky_affect = 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = mood["glow"]
	environment.glow_bloom = 0.06

	var shadow_fill: Color = mood["scenery_shadow_fill"]
	var daylight: Color = mood["ambient_color"] * float(mood["ambient_energy"])
	for material: ShaderMaterial in [interior, exterior]:
		material.set_shader_parameter("shadow_fill", Vector3(shadow_fill.r, shadow_fill.g, shadow_fill.b))
	exterior.set_shader_parameter("room_ambient", Vector3(daylight.r, daylight.g, daylight.b))
	if sealed:
		return

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = mood["sun_color"]
	sun.light_energy = mood["sun_energy"]
	sun.shadow_enabled = true
	sun.shadow_blur = WorldLook.CRISP_SHADOW_BLUR
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	var yaw := deg_to_rad(float(opts.get("sun_yaw_deg", 200.0)))
	var elevation := deg_to_rad(float(opts.get("sun_elevation_deg", 31.0)))
	var to_sun := to_godot(Vector3(sin(yaw) * cos(elevation), sin(elevation), cos(yaw) * cos(elevation)))
	sun.look_at_from_position(to_sun * WorldLook.SUN_DISTANCE, Vector3.ZERO, Vector3.UP)

	ground = ShaderMaterial.new()
	ground.shader = load(WorldLook.GROUND_SHADER)
	var painted := WorldLook.biome_ground(biome_id)
	for param: String in painted:
		ground.set_shader_parameter(param, painted[param])
	var ground_light: Color = mood["ground_light"]
	ground.set_shader_parameter("daylight", Vector3(ground_light.r, ground_light.g, ground_light.b))
	ground.set_shader_parameter("shadow_pigment", mood["shadow_pigment"])
	ground.set_shader_parameter("canopy_shadow_strength", mood["shadow_opacity"])
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_METRES, GROUND_METRES)
	var land := MeshInstance3D.new()
	land.name = "Land"
	land.mesh = plane
	land.material_override = ground
	land.position.y = -GROUND_DROP
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)


# Cuts a hole through the land outside, for a pit that goes below the ground:
# `hole` is in X and Z. Call it after outside(). The pit's own sides and floor
# are the garage's to build.
func dig(hole: Rect2) -> void:
	var land := get_node_or_null("Land") as MeshInstance3D
	if land == null:
		return
	var half := GROUND_METRES * 0.5
	var near := -hole.end.y # Godot's Z runs the other way
	var far := -hole.position.y
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for strip: Rect2 in [
		Rect2(-half, -half, GROUND_METRES, near + half), Rect2(-half, far, GROUND_METRES, half - far),
		Rect2(-half, near, hole.position.x + half, far - near), Rect2(hole.end.x, near, half - hole.end.x, far - near),
	]:
		var corners := [strip.position, Vector2(strip.end.x, strip.position.y), strip.end, Vector2(strip.position.x, strip.end.y)]
		for index: int in [0, 1, 2, 0, 2, 3]:
			var corner: Vector2 = corners[index]
			tool.set_uv((corner + Vector2(half, half)) / GROUND_METRES)
			tool.add_vertex(Vector3(corner.x, 0.0, corner.y))
	land.mesh = tool.commit()


# Gives the land outside a shape in place of the flat: `height_at` takes an X
# and a Z and returns how high the land is there. Keep it at 0 under the
# building. Call it after outside(), and not with dig().
func shape_land(height_at: Callable, cell_metres: float = 5.0) -> void:
	var land := get_node_or_null("Land") as MeshInstance3D
	if land == null:
		return
	var cells := int(GROUND_METRES / cell_metres)
	var half := GROUND_METRES * 0.5
	var heights := PackedFloat32Array()
	for row in cells + 1:
		for column in cells + 1:
			heights.append(height_at.call(-half + cell_metres * float(column), half - cell_metres * float(row)))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in cells + 1:
		for column in cells + 1:
			var here := row * (cells + 1) + column
			points.append(Vector3(-half + cell_metres * float(column), heights[here], -half + cell_metres * float(row)))
			uvs.append(Vector2(float(column), float(row)) / float(cells))
			var across := heights[here + (1 if column < cells else 0)] - heights[here - (1 if column > 0 else 0)]
			var along := heights[here + (cells + 1 if row < cells else 0)] - heights[here - (cells + 1 if row > 0 else 0)]
			normals.append(Vector3(-across, 2.0 * cell_metres, -along).normalized())
			if row < cells and column < cells:
				indices.append_array([here, here + 1, here + cells + 2, here, here + cells + 2, here + cells + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var shaped := ArrayMesh.new()
	shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	land.mesh = shaped


# How bright the room is where no lamp reaches. The car is lit by it too.
func ambience(color: Color) -> void:
	_room_ambient = color
	interior.set_shader_parameter("room_ambient", Vector3(color.r, color.g, color.b))
	if environment != null:
		environment.ambient_light_color = color
		environment.ambient_light_energy = 1.0


# One of the biome's own scenery props (rockA, rockB, spire, cactus, deadTree,
# shrub, pebble) or a desert one kept everywhere (wreck, tire, shack, tower,
# wall, pylon), standing outside. `of_biome` takes the prop from another
# biome's set, for the land behind an outpost that stands on a border.
func scenery(prop: String, position_m: Vector3, yaw_deg: float = 0.0, scale_by: float = 1.0, of_biome: String = "") -> Node3D:
	var mesh: Mesh = BiomeProps.meshes_for(biome_id if of_biome.is_empty() else of_biome).get(prop)
	if mesh == null:
		var desert := _desert_props()
		if not desert.has(prop):
			push_warning("Garage %s: no scenery prop named %s." % [outpost_id, prop])
			return null
		mesh = desert[prop].mesh
	return put_outside(mesh, position_m, yaw_deg, scale_by)


# --- The building -------------------------------------------------------

# A rectangular shed around the car: floor, four walls and a roof. The walls
# are kept in `walls` as "front" (ahead of the car), "back", "left" and
# "right"; along each, metres are counted left to right as seen from inside.
# Options:
#   "wall", "trim", "floor", "roof"   colours ("roof": false for open sky)
#   "dado", "dado_height"   a second colour for the foot of the walls, and how high it goes
#   "style", "floor_style", "roof_style"   see WALL_STYLES
#   "skylights" [Rect2] in X and Z, holes in the roof that let the sun in
#   "doors"     {"front": {"width": 4.6, "height": 3.4, "at": 0.0}, "back": {...}}
#               "at" shifts the door along its wall, from the middle
#   "windows"   {"left": [{"at": 3.0, "width": 1.6, "height": 1.0, "sill": 1.4}], ...}
#   "rafters"   colour of the roof beams, or false
func shell(width: float, depth: float, height: float, opts: Dictionary = {}) -> void:
	var half_width := width * 0.5
	var half_depth := depth * 0.5
	var wall_color: Color = opts.get("wall", Palette.CONCRETE)
	var trim: Color = opts.get("trim", wall_color.darkened(0.3))
	var doors: Dictionary = opts.get("doors", {})
	var windows: Dictionary = opts.get("windows", {})
	var corners := {
		"front": [Vector2(-half_width, half_depth), Vector2(half_width, half_depth)],
		"right": [Vector2(half_width, half_depth), Vector2(half_width, -half_depth)],
		"back": [Vector2(half_width, -half_depth), Vector2(-half_width, -half_depth)],
		"left": [Vector2(-half_width, -half_depth), Vector2(-half_width, half_depth)],
	}
	floor_slab(Vector2.ZERO, Vector2(width + 0.8, depth + 0.8), opts.get("floor", Palette.CONCRETE_DARK), {"style": opts.get("floor_style", "slabs")})
	for side: String in corners:
		var from: Vector2 = corners[side][0]
		var to: Vector2 = corners[side][1]
		var openings: Array = []
		if doors.has(side):
			var door: Dictionary = doors[side]
			openings.append({
				"at": from.distance_to(to) * 0.5 + float(door.get("at", 0.0)),
				"width": door.get("width", 4.6), "height": door.get("height", 3.4),
			})
		for window: Dictionary in windows.get(side, []):
			openings.append(window)
		walls[side] = wall(from, to, height, wall_color, {
			"style": opts.get("style", "corrugated"), "trim": trim, "openings": openings,
			"dado": opts.get("dado"), "dado_height": opts.get("dado_height", 1.4),
		})
	if opts.get("roof", true) is Color or opts.get("roof", true) == true:
		var roof_color: Color = opts["roof"] if opts.get("roof") is Color else wall_color.darkened(0.35)
		roof = roof_slab(Vector2.ZERO, Vector2(width + 1.0, depth + 1.0), height, roof_color, {
			"style": opts.get("roof_style", "corrugated"), "rafters": opts.get("rafters", trim), "skylights": opts.get("skylights", []),
		})
	car_entry = Vector3(0.0, 0.0, -(half_depth + 11.0))
	car_exit = Vector3(0.0, 0.0, half_depth + 13.0)


# A wall from one corner to another, `height` tall, its inner face on the line.
# The room is taken to be on the side the car is on. Options:
#   "style"      see WALL_STYLES
#   "dado", "dado_height"   a second colour up to that height (1.4)
#   "trim"       colour of the skirting and the door frames
#   "openings"   [{"at": metres along to its middle, "width", "height", "sill"}]
#   "thickness"
func wall(from: Vector2, to: Vector2, height: float, color: Color, opts: Dictionary = {}) -> GarageWall:
	var wall_node := open_side(from, to, height)
	var face := wall_node.along.cross(Vector3.UP)
	var side := 1.0 if face.dot(wall_node.inward) >= 0.0 else -1.0

	var thickness: float = opts.get("thickness", WALL_THICKNESS)
	var openings: Array = opts.get("openings", [])
	var kit := ModelKit.new()
	_cells(kit, Vector2(wall_node.length, height), thickness, color, opts.get("style", "corrugated"), openings, side, opts.get("dado"), opts.get("dado_height", 1.4))
	var trim: Color = opts.get("trim", color.darkened(0.3))
	_skirting(kit, wall_node.length, openings, trim, side)
	for opening: Dictionary in openings:
		_frame(kit, opening, thickness, trim, side)
	var basis := Basis(wall_node.along, Vector3.UP, face)
	_add_cutaway_mesh(wall_node, kit.build(), Transform3D(basis, wall_node.start))
	return wall_node


# A side of the room with no wall built on it: a line from one corner to
# another to mount() things on, which dissolve when the camera goes behind it
# as a wall's fittings do. For a deck on posts, a colonnade, a fence, or a row
# of things standing in a big room that would hide the car from one side.
func open_side(from: Vector2, to: Vector2, height: float) -> GarageWall:
	var side_node := GarageWall.new()
	side_node.garage = self
	side_node.start = to_godot(Vector3(from.x, 0.0, from.y))
	var end := to_godot(Vector3(to.x, 0.0, to.y))
	side_node.length = side_node.start.distance_to(end)
	side_node.along = (end - side_node.start).normalized()
	side_node.height = height
	var face := side_node.along.cross(Vector3.UP)
	side_node.inward = face * (1.0 if face.dot(-(side_node.start + end) * 0.5) >= 0.0 else -1.0)
	add_child(side_node)
	_cutaways.append(side_node)
	return side_node


# Something tall standing in the room near the car: a tram on the next road, a
# column, a crane. It stands along the line from `from` to `to` in X and Z (the
# same point twice for a post) and is `height` tall; `girth` is how far a line
# of sight must pass from that line to clear it, so half its width and a metre
# more. adopt() what it is made of. Where a piece() goes whenever the camera
# is behind its plane, this goes only while it stands between the camera and
# the car, and is the backdrop from everywhere else. For a thing that hangs,
# set `foot` on what this returns to the height of its underside; set
# `goes_with` to a wall to send the thing off with that wall as well.
func in_the_way(from: Vector2, to: Vector2, girth: float, height: float) -> GarageWall:
	var thing := GarageWall.new()
	thing.garage = self
	thing.start = to_godot(Vector3(from.x, 0.0, from.y))
	thing.stands_from = Vector2(from.x, -from.y)
	thing.stands_to = Vector2(to.x, -to.y)
	thing.girth = girth
	thing.height = height
	add_child(thing)
	_cutaways.append(thing)
	return thing


# A floor, its top at y = 0. `centre` and `size` are in X and Z.
func floor_slab(centre: Vector2, size: Vector2, color: Color, opts: Dictionary = {}) -> MeshInstance3D:
	var kit := ModelKit.new()
	_cells(kit, size, float(opts.get("thickness", 0.32)), color, opts.get("style", "slabs"), [], 1.0)
	var node := MeshInstance3D.new()
	node.name = "Floor"
	node.mesh = kit.build()
	node.material_override = interior
	# The cells are built standing up, like a wall; lay them down.
	node.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), to_godot(Vector3(centre.x - size.x * 0.5, 0.0, centre.y - size.y * 0.5)))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


# A roof at `height` over a rectangle in X and Z. It dissolves when the camera
# rises above it. Options: "style", "rafters" (a colour, or false),
# "skylights" ([Rect2] in X and Z, left open).
func roof_slab(centre: Vector2, size: Vector2, height: float, color: Color, opts: Dictionary = {}) -> GarageWall:
	var roof_node := GarageWall.new()
	roof_node.garage = self
	roof_node.start = to_godot(Vector3(centre.x, height, centre.y))
	roof_node.inward = Vector3.DOWN
	roof_node.length = size.x
	roof_node.height = height
	add_child(roof_node)

	var corner := Vector2(centre.x - size.x * 0.5, centre.y - size.y * 0.5)
	var openings: Array = []
	for skylight: Rect2 in opts.get("skylights", []):
		openings.append({
			"at": skylight.position.x + skylight.size.x * 0.5 - corner.x, "width": skylight.size.x,
			"sill": skylight.position.y - corner.y, "height": skylight.size.y,
		})
	var kit := ModelKit.new()
	_cells(kit, size, 0.14, color, opts.get("style", "corrugated"), openings, -1.0)
	var rafters: Variant = opts.get("rafters", color.darkened(0.3))
	if rafters is Color:
		var count := maxi(2, int(round(size.y / 2.6)))
		for i in count:
			var z := size.y * (float(i) + 0.5) / float(count)
			kit.box(Vector3(size.x, 0.2, 0.26), Vector3(size.x * 0.5, z, 0.13), rafters)
		kit.box(Vector3(0.2, size.y, 0.16), Vector3(size.x * 0.5, size.y * 0.5, 0.34), rafters)
	_add_cutaway_mesh(roof_node, kit.build(), Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), to_godot(Vector3(corner.x, height, corner.y))))
	_cutaways.append(roof_node)
	return roof_node


# A wall from a mesh of your own, for what the styles cannot make: boards with
# gaps between them, brick with an arch in it. Build the mesh with ModelKit in
# the wall's own space: X runs along the wall from its left end as seen from
# inside, Y is up, and the inner face is at Z = 0, with the wall's thickness
# behind it at positive Z and anything that stands proud of it at negative Z.
# It dissolves and takes mounts like any wall.
func wall_from(mesh: Mesh, from: Vector2, to: Vector2, height: float) -> GarageWall:
	var start := to_godot(Vector3(from.x, 0.0, from.y))
	var end := to_godot(Vector3(to.x, 0.0, to.y))
	if (end - start).cross(Vector3.UP).dot(-(start + end) * 0.5) < 0.0:
		var swap := start
		start = end
		end = swap
	var wall_node := GarageWall.new()
	wall_node.garage = self
	wall_node.start = start
	wall_node.length = start.distance_to(end)
	wall_node.along = (end - start).normalized()
	wall_node.height = height
	wall_node.inward = wall_node.along.cross(Vector3.UP)
	add_child(wall_node)
	_add_cutaway_mesh(wall_node, mesh, Transform3D(Basis(wall_node.along, Vector3.UP, wall_node.inward), start))
	_cutaways.append(wall_node)
	return wall_node


# A part of the building of any shape that dissolves as a wall does: a pitched
# roof, a loft, a gallery. Build the mesh with ModelKit where it stands in the
# room. It goes when the camera passes behind the plane through `on_plane`
# whose normal `inward` points at the room. Do not mount() on it; to make a
# prop go with it, give it the prop: piece.adopt(put(...)). With no mesh it is
# only the plane, for a tall prop that would stand in the camera's way.
func piece(mesh: Mesh, on_plane: Vector3, inward: Vector3) -> GarageWall:
	var part := GarageWall.new()
	part.garage = self
	part.start = to_godot(on_plane)
	part.inward = to_godot(inward).normalized()
	add_child(part)
	if mesh != null:
		_add_cutaway_mesh(part, mesh, Transform3D.IDENTITY)
	_cutaways.append(part)
	return part


# --- Props --------------------------------------------------------------

# Stands a prop in the room. `thing` is a Mesh (see GarageProps) or a Node3D.
func put(thing: Variant, position_m: Vector3, yaw_deg: float = 0.0, scale_by: float = 1.0) -> Node3D:
	return _place(as_node(thing, interior), position_m, yaw_deg, scale_by)


# The same, lit as outdoors.
func put_outside(thing: Variant, position_m: Vector3, yaw_deg: float = 0.0, scale_by: float = 1.0) -> Node3D:
	return _place(as_node(thing, exterior), position_m, yaw_deg, scale_by)


# A board with lettering, facing +Z; put() it or mount() it on a wall.
# Options: "height" of the letters in metres, "board" and "ink" colours,
# "pad" around the text, "glow" (0..1) for a lit sign.
func signboard(text: String, opts: Dictionary = {}) -> Node3D:
	var letter_height: float = opts.get("height", 0.4)
	var pad: float = opts.get("pad", letter_height * 0.45)
	var ink: Color = opts.get("ink", Palette.PAPER)
	var lines := text.split("\n")
	var longest := 0
	for line in lines:
		longest = maxi(longest, line.length())
	var board_size := Vector2(float(longest) * letter_height * 0.64 + pad * 2.0, float(lines.size()) * letter_height * 1.22 + pad * 2.0)
	var node := Node3D.new()
	node.name = "Sign"
	var board := MeshInstance3D.new()
	var board_color: Color = opts.get("board", Palette.RUST_DARK)
	board.mesh = ModelKit.new() \
		.box(Vector3(board_size.x, board_size.y, 0.06), Vector3(0.0, 0.0, 0.03), board_color) \
		.box(Vector3(board_size.x + 0.1, 0.07, 0.09), Vector3(0.0, board_size.y * 0.5, 0.04), board_color.darkened(0.35)) \
		.box(Vector3(board_size.x + 0.1, 0.07, 0.09), Vector3(0.0, -board_size.y * 0.5, 0.04), board_color.darkened(0.35)) \
		.build()
	node.add_child(board)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = letter_height / 70.0
	label.outline_size = 0
	label.modulate = ink
	label.shaded = float(opts.get("glow", 0.0)) <= 0.0
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.line_spacing = -18.0
	label.position = Vector3(0.0, 0.0, -0.075)
	label.rotation.y = PI
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(label)
	return node


# --- Lamps --------------------------------------------------------------
# Every lamp counts against MAX_LAMPS. Options shared by the fittings:
# "color", "energy", "range", and "shadow" (true on at most one lamp).

# A bare point of light.
func lamp(position_m: Vector3, color: Color, energy: float = 1.0, reach: float = 9.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.position = to_godot(position_m)
	add_child(light)
	_lamps += 1
	return light


# A shaded lamp on a cord, throwing a pool of light straight down. `position_m`
# is the bulb; the cord runs up `drop` metres. More options: "angle_deg",
# "shade" colour, "drop".
func hanging_lamp(position_m: Vector3, opts: Dictionary = {}) -> SpotLight3D:
	var color: Color = opts.get("color", Color(1.0, 0.78, 0.5))
	var drop: float = opts.get("drop", 1.2)
	put(GarageProps.lamp_shade(drop, opts.get("shade", Palette.TEAL_DARK), glow(color)), position_m)
	return _spot(position_m + Vector3(0.0, -0.05, 0.0), position_m + Vector3.DOWN, color, opts, 5.5, 14.0, 64.0)


# A caged bulkhead lamp fixed to a wall.
func wall_lamp(on: GarageWall, along_m: float, height_m: float, opts: Dictionary = {}) -> OmniLight3D:
	var color: Color = opts.get("color", Color(1.0, 0.72, 0.42))
	on.mount(GarageProps.bulkhead_lamp(glow(color)), along_m, height_m)
	var light := lamp(Vector3.ZERO, color, opts.get("energy", 1.6), opts.get("range", 7.0))
	light.position = on.point(along_m, height_m, 0.45)
	return light


# A fluorescent tube hung level at `position_m`, running along `yaw_deg`.
func tube_light(position_m: Vector3, yaw_deg: float = 90.0, length: float = 1.6, opts: Dictionary = {}) -> OmniLight3D:
	var color: Color = opts.get("color", Color(0.82, 0.95, 1.0))
	put(GarageProps.tube_light(length, glow(color, 0.9)), position_m, yaw_deg)
	return lamp(position_m + Vector3(0.0, -0.25, 0.0), color, opts.get("energy", 1.8), opts.get("range", 9.0))


# A floodlight on a tripod, standing at `position_m` and aimed at `aim_at`.
func work_light(position_m: Vector3, aim_at: Vector3 = Vector3(0.0, 0.8, 0.0), opts: Dictionary = {}) -> SpotLight3D:
	var color: Color = opts.get("color", Color(1.0, 0.9, 0.7))
	var to_aim := aim_at - position_m
	put(GarageProps.work_light(glow(color, 0.9)), position_m, rad_to_deg(atan2(to_aim.x, to_aim.z)))
	return _spot(position_m + Vector3(0.0, 1.75, 0.0), aim_at, color, opts, 4.0, 13.0, 38.0)


# An oil drum with a fire in it, and the flickering light of the fire.
func fire_barrel(position_m: Vector3, opts: Dictionary = {}) -> OmniLight3D:
	var color: Color = opts.get("color", Color(1.0, 0.55, 0.22))
	put(GarageProps.fire_barrel(glow(color, 0.95)), position_m)
	var light := lamp(position_m + Vector3(0.0, 1.25, 0.0), color, opts.get("energy", 1.7), opts.get("range", 6.5))
	_flickers.append({"light": light, "energy": light.light_energy, "phase": position_m.x * 3.1 + position_m.z * 1.7})
	return light


# Makes a lamp waver like a flame.
func flicker(light: Light3D) -> void:
	_flickers.append({"light": light, "energy": light.light_energy, "phase": light.position.x * 3.1 - light.position.z * 1.7})


# A colour that glows by itself, for bulbs, screens and lit signs.
static func glow(color: Color, strength: float = 0.8) -> Color:
	return Color(color.r, color.g, color.b, 1.0 - strength)


# --- Plumbing -----------------------------------------------------------

static func to_godot(garage_space: Vector3) -> Vector3:
	return Vector3(garage_space.x, garage_space.y, -garage_space.z)


func as_node(thing: Variant, material: Material) -> Node3D:
	if thing is Mesh:
		var mesh_node := MeshInstance3D.new()
		mesh_node.mesh = thing
		mesh_node.material_override = material
		return mesh_node
	var node: Node3D = thing
	_dress(node, material)
	return node


func _dress(node: Node, material: Material) -> void:
	if node is MeshInstance3D and node.material_override == null:
		node.material_override = material
	for child in node.get_children():
		_dress(child, material)


func _place(node: Node3D, position_m: Vector3, yaw_deg: float, scale_by: float) -> Node3D:
	add_child(node)
	node.position = to_godot(position_m)
	node.rotation.y = -deg_to_rad(yaw_deg)
	node.scale = Vector3.ONE * scale_by
	return node


func _spot(position_m: Vector3, aim_at: Vector3, color: Color, opts: Dictionary, energy: float, reach: float, angle_deg: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = opts.get("energy", energy)
	light.spot_range = opts.get("range", reach)
	light.spot_angle = opts.get("angle_deg", angle_deg)
	light.spot_angle_attenuation = 0.6
	light.spot_attenuation = 0.9
	light.shadow_enabled = opts.get("shadow", false)
	light.shadow_blur = 1.6
	add_child(light)
	var up := Vector3.FORWARD if absf((aim_at - position_m).normalized().y) > 0.98 else Vector3.UP
	light.look_at_from_position(to_godot(position_m), to_godot(aim_at), up)
	_lamps += 1
	return light


func _painted_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(PAINTED_SHADER)
	return material


func _add_cutaway_mesh(on: GarageWall, mesh: Mesh, at: Transform3D) -> void:
	var seen := MeshInstance3D.new()
	seen.mesh = mesh
	seen.material_override = interior
	seen.transform = at
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(seen)
	on.adopt(seen)
	# A dissolved wall still keeps the sun out, or the room would flood with
	# light as the camera orbits.
	var shade := MeshInstance3D.new()
	shade.mesh = mesh
	shade.transform = at
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shade)


# Fills a rectangle (wide along X, tall along Y, `thickness` deep behind the
# face at Z = 0) with boxes in a style's bond, leaving the openings clear.
# `side` is which way the face looks: +1 toward +Z of the mesh, -1 toward -Z.
# `foot`, when a Color, paints everything below `foot_height` in it.
func _cells(kit: ModelKit, size: Vector2, thickness: float, color: Color, style: String, openings: Array, side: float, foot: Variant = null, foot_height: float = 0.0) -> void:
	var bond: Array = WALL_STYLES.get(style, WALL_STYLES["plain"])
	var cell_width: float = bond[0] if bond[0] > 0.0 else size.x
	var cell_height: float = bond[1] if bond[1] > 0.0 else size.y
	var row_cuts := openings.duplicate()
	if foot is Color:
		row_cuts.append({"sill": foot_height, "height": 0.0})
	var rows := _cuts(size.y, cell_height, 0.0, row_cuts, "sill", "height", false)
	for row in rows.size() - 1:
		var offset := cell_width * 0.5 if bond[4] and row % 2 == 1 else 0.0
		var columns := _cuts(size.x, cell_width, offset, openings, "at", "width", true)
		for column in columns.size() - 1:
			var low := Vector2(columns[column], rows[row])
			var high := Vector2(columns[column + 1], rows[row + 1])
			var middle := (low + high) * 0.5
			if high.x - low.x < 0.005 or high.y - low.y < 0.005 or _in_opening(middle, openings):
				continue
			var cell_seed := int(floor(middle.x * 7.3)) * 31 + int(floor(middle.y * 5.1)) * 17
			var shade := (SimMath.hash2(cell_seed, 11) - 0.5) * 2.0 * float(bond[2])
			var relief := float(bond[3]) * (float(column % 2) if bond[1] <= 0.0 else SimMath.hash2(cell_seed, 5))
			var paint: Color = foot if foot is Color and middle.y < foot_height else color
			var tone := paint.lightened(shade) if shade > 0.0 else paint.darkened(-shade)
			tone.a = paint.a
			# ModelKit flips Z, so a cell behind the face is given a positive Z.
			kit.box(Vector3(high.x - low.x, high.y - low.y, thickness + relief), Vector3(middle.x, middle.y, side * (thickness - relief) * 0.5), tone)


# Where a rectangle is cut along one axis: at each cell edge and at the edges
# of each opening.
func _cuts(extent: float, cell: float, offset: float, openings: Array, start_key: String, size_key: String, centred: bool) -> Array[float]:
	var cuts: Array[float] = [0.0, extent]
	var at := offset if offset > 0.0 else cell
	while at < extent - 0.01:
		cuts.append(at)
		at += cell
	for opening: Dictionary in openings:
		var span: float = opening.get(size_key, 1.0)
		var from: float = float(opening.get(start_key, 0.0)) - (span * 0.5 if centred else 0.0)
		cuts.append(clampf(from, 0.0, extent))
		cuts.append(clampf(from + span, 0.0, extent))
	cuts.sort()
	return cuts


func _in_opening(spot: Vector2, openings: Array) -> bool:
	for opening: Dictionary in openings:
		var sill: float = opening.get("sill", 0.0)
		if absf(spot.x - float(opening["at"])) < float(opening["width"]) * 0.5 and spot.y > sill and spot.y < sill + float(opening["height"]):
			return true
	return false


func _skirting(kit: ModelKit, length: float, openings: Array, color: Color, side: float) -> void:
	var cuts := _cuts(length, length, 0.0, openings, "at", "width", true)
	for i in cuts.size() - 1:
		var middle := (cuts[i] + cuts[i + 1]) * 0.5
		if cuts[i + 1] - cuts[i] < 0.01 or _in_opening(Vector2(middle, 0.15), openings):
			continue
		kit.box(Vector3(cuts[i + 1] - cuts[i], 0.3, 0.07), Vector3(middle, 0.15, -side * 0.035), color)


func _frame(kit: ModelKit, opening: Dictionary, thickness: float, color: Color, side: float) -> void:
	var sill: float = opening.get("sill", 0.0)
	var half: float = float(opening["width"]) * 0.5
	var top: float = sill + float(opening["height"])
	var at: float = opening["at"]
	var depth := thickness + 0.14
	var z := side * (thickness * 0.5)
	for edge: float in [-half - 0.08, half + 0.08]:
		kit.box(Vector3(0.16, top - sill + 0.16, depth), Vector3(at + edge, (sill + top) * 0.5 + 0.08, z), color)
	kit.box(Vector3(half * 2.0 + 0.32, 0.18, depth), Vector3(at, top + 0.09, z), color)
	if sill > 0.0:
		kit.box(Vector3(half * 2.0 + 0.32, 0.1, depth + 0.1), Vector3(at, sill - 0.05, z), color)


static var _desert: Dictionary = {}


static func _desert_props() -> Dictionary:
	if _desert.is_empty():
		_desert = Props.build_props()
	return _desert
