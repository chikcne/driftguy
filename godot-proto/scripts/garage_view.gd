class_name GarageView
extends Control

# The 3D half of the outpost screen: a garage in a world of its own, the car
# parked in it, and a camera that orbits the car. It draws at the screen's real
# resolution into a texture this control shows.
#
# Angles are in degrees. Yaw 0 looks back along the garage's +Z, at the nose
# of a car parked the usual way, and 90 at its right side; tilt is how far the
# camera is above level. The garage says where the car stands and what the
# camera turns about (Garage.park_at, camera_centre, camera_limits).

const GARAGE_DIR := "res://scripts/garages/"
const DEFAULT_GARAGE := "default"
const FIELD_OF_VIEW_DEG := 36.0
const EASE_PER_SECOND := 7.0
const MAX_RENDER_WIDTH := 2048.0
const ROLL_IN_SECONDS := 2.3
const ROLL_OUT_SECONDS := 1.5
const STRIP_GAP_SECONDS := 0.2
const STRIP_FLIGHT_SECONDS := 0.5
# The order the weapons come off in: front to back.
const STRIP_ORDER: Array[String] = ["ram", "net", "gun", "coil", "rockets", "flamethrower", "grenades", "oil", "mines", "fan"]

var car: CarModel
var garage: Garage

var _viewport: SubViewport
var _camera: Camera3D
var _yaw := 0.0
var _tilt := 12.0
var _distance := 8.0
var _yaw_to := 0.0
var _tilt_to := 12.0
var _distance_to := 8.0
var _shift := Vector2.ZERO # how far off-centre the car is drawn, as a share of the view
var _shift_to := Vector2.ZERO
var _car_tween: Tween
var _strip_tweens: Array[Tween] = []
var _stripped: Dictionary = {} # mount -> its Transform3D before it flew off


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

	_viewport = SubViewport.new()
	_viewport.name = "GarageWorld"
	_viewport.world_3d = World3D.new()
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.positional_shadow_atlas_size = 2048
	add_child(_viewport)

	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW_DEG
	_camera.near = 0.3
	_camera.far = 600.0
	_camera.add_child(WorldLook.scenery_outline_quad())
	_camera.add_child(WorldLook.mover_outline_quad())
	_viewport.add_child(_camera)
	_camera.current = true

	var classic := StandardMaterial3D.new()
	classic.vertex_color_use_as_albedo = true
	classic.vertex_color_is_srgb = true
	classic.roughness = 0.96
	classic.metallic = 0.0
	classic.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	classic.cull_mode = BaseMaterial3D.CULL_DISABLED
	car = CarModel.new()
	car.name = "Car"
	_viewport.add_child(car)
	car.build(WorldLook.cel_shaded(classic), false)

	var screen := TextureRect.new()
	screen.name = "Screen"
	screen.texture = _viewport.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	resized.connect(_fit_render_size)


# Builds the garage of an outpost (the default one when it has none of its
# own), parks the car and puts the camera at the garage's home view.
func show_garage(outpost_id: String, profile: Profile = null) -> void:
	clear()
	var path := GARAGE_DIR + outpost_id + ".gd"
	if not ResourceLoader.exists(path):
		path = GARAGE_DIR + DEFAULT_GARAGE + ".gd"
	garage = (load(path) as GDScript).new()
	garage.name = "Garage"
	garage.profile = profile
	_viewport.add_child(garage)
	garage.build(outpost_id)
	_viewport.world_3d.environment = garage.environment
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fit_render_size()
	park_car()
	look_from(garage.camera_home, true)
	_shift = _shift_to
	_place_camera()


# Stops drawing and frees the garage.
func clear() -> void:
	_stop_car()
	_finish_strip()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if garage != null:
		garage.queue_free()
		garage = null


# --- The camera ---------------------------------------------------------

# Swings the camera to a view: {"yaw_deg", "tilt_deg", "distance"}, any of
# which may be left out. `snap` jumps there. `about_car` counts the yaw from
# the car's nose and not the garage's +Z, for a view of one of its parts.
func look_from(view: Dictionary, snap: bool = false, about_car: bool = false) -> void:
	if view.has("yaw_deg"):
		var yaw: float = float(view["yaw_deg"]) + (garage.car_yaw_deg if about_car and garage != null else 0.0)
		_yaw_to = _yaw_to + wrapf(yaw - _yaw_to, -180.0, 180.0)
	_tilt_to = view.get("tilt_deg", _tilt_to)
	_distance_to = view.get("distance", _distance_to)
	_keep_in_limits()
	if snap:
		_yaw = _yaw_to
		_tilt = _tilt_to
		_distance = _distance_to
		_place_camera()


func orbit(yaw_deg: float, tilt_deg: float) -> void:
	_yaw_to += yaw_deg
	_tilt_to += tilt_deg
	_keep_in_limits()


# Above 1 moves the camera away, below 1 brings it in.
func zoom(factor: float) -> void:
	_distance_to *= factor
	_keep_in_limits()


# Draws the car off-centre, to clear a panel: a share of the view's width
# (positive is right) and height (positive is up).
func frame_car(shift: Vector2) -> void:
	_shift_to = shift


func view() -> Dictionary:
	return {"yaw_deg": _yaw_to, "tilt_deg": _tilt_to, "distance": _distance_to}


func _keep_in_limits() -> void:
	if garage == null:
		return
	var limits := garage.camera_limits
	_tilt_to = clampf(_tilt_to, limits["min_tilt_deg"], limits["max_tilt_deg"])
	_distance_to = clampf(_distance_to, limits["min_distance"], limits["max_distance"])


func _process(delta: float) -> void:
	if garage == null or not is_visible_in_tree():
		return
	var blend := 1.0 - exp(-EASE_PER_SECOND * delta)
	_yaw = lerpf(_yaw, _yaw_to, blend)
	_tilt = lerpf(_tilt, _tilt_to, blend)
	_distance = lerpf(_distance, _distance_to, blend)
	_shift = _shift.lerp(_shift_to, blend)
	# A garage may turn the car where it stands, on a turntable.
	car.rotation.y = -deg_to_rad(garage.car_yaw_deg)
	_place_camera(delta)


func _place_camera(delta: float = 0.0) -> void:
	var yaw := deg_to_rad(_yaw)
	var tilt := deg_to_rad(_tilt)
	var target := Garage.to_godot(garage.camera_centre) if garage != null else Vector3(0.0, Garage.CAR_LOOK_HEIGHT, 0.0)
	var from := target + Garage.to_godot(Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))) * _distance
	_camera.look_at_from_position(from, target, Vector3.UP)
	var view_height := 2.0 * _distance * tan(deg_to_rad(FIELD_OF_VIEW_DEG) * 0.5)
	var aspect := size.x / maxf(size.y, 1.0)
	_camera.h_offset = -_shift.x * view_height * aspect
	_camera.v_offset = -_shift.y * view_height
	if garage != null:
		# The offsets slide the eye itself, so a wall must go for where that is.
		var eye := _camera.global_position + _camera.global_basis.x * _camera.h_offset + _camera.global_basis.y * _camera.v_offset
		garage.show_from(eye, delta)


func _fit_render_size() -> void:
	var logical := get_viewport_rect().size if is_inside_tree() else Vector2.ZERO
	if logical.x <= 0.0 or size.x <= 0.0:
		return
	var pixels := Vector2(get_window().size) * (size / logical)
	if pixels.x > MAX_RENDER_WIDTH:
		pixels *= MAX_RENDER_WIDTH / pixels.x
	_viewport.size = Vector2i(maxi(16, int(pixels.x)), maxi(16, int(pixels.y)))


# --- The car ------------------------------------------------------------

func park_car() -> void:
	_stop_car()
	car.rotation = Vector3(0.0, -deg_to_rad(garage.car_yaw_deg), 0.0)
	_set_car_at(garage.car_spot)
	car.lean.rotation = Vector3.ZERO


# Drives the car in from the garage's entry to its spot. Returns the seconds
# it takes.
func roll_in() -> float:
	_drive(garage.car_entry, garage.car_spot, ROLL_IN_SECONDS, Tween.EASE_OUT)
	# The nose dips as it stops, then settles.
	_car_tween.tween_property(car.lean, "rotation:x", 0.035, 0.16).set_trans(Tween.TRANS_SINE)
	_car_tween.tween_property(car.lean, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	return ROLL_IN_SECONDS


# Drives it out toward the garage's exit.
func roll_out() -> float:
	_drive(garage.car_spot, garage.car_exit, ROLL_OUT_SECONDS, Tween.EASE_IN)
	return ROLL_OUT_SECONDS


# Along the ground in a straight line. The spot may be above or below the
# ground outside; the car climbs to it over the garage's car_ramp metres. A
# way in or out that is straight above or below the spot lowers or raises the
# car there instead, as a cage or a hoist does.
func _drive(from: Vector3, to: Vector3, seconds: float, easing: Tween.EaseType) -> void:
	_stop_car()
	car.rotation.y = -deg_to_rad(garage.car_yaw_deg)
	_set_car_at(from)
	var spot := garage.car_spot
	var ramp := maxf(garage.car_ramp, 0.01)
	var hoisted := Vector2(from.x - to.x, from.z - to.z).length() < 0.01
	var move := func(progress: float) -> void:
		var at := from.lerp(to, progress)
		if not hoisted:
			var away := Vector2(at.x - spot.x, at.z - spot.z).length()
			var outside := from.y if from != spot else to.y
			at.y = lerpf(spot.y, outside, smoothstep(0.0, 1.0, away / ramp))
		_set_car_at(at)
	_car_tween = create_tween()
	_car_tween.tween_method(move, 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(easing)


func _set_car_at(spot: Vector3) -> void:
	var before := car.position
	car.position = Garage.to_godot(spot)
	# The wheels turn by how far it went along its own length.
	var rolled := (car.position - before).dot(-car.global_transform.basis.z) / CarModel.WHEEL_RADIUS
	for wheel in car.wheels:
		wheel.rotation.x -= rolled
	if garage != null:
		garage.car_moved(car, spot)


func _stop_car() -> void:
	if _car_tween != null:
		_car_tween.kill()
		_car_tween = null


# Takes the weapon mounts off the car one at a time. `on_item` is called with
# the upgrade id as each comes off, `on_done` when the car is bare. Returns
# the seconds it takes.
func strip_weapons(on_item: Callable, on_done: Callable) -> float:
	_finish_strip()
	var mounts := car.attachments()
	var wait := 0.0
	var turn := 0
	for id in STRIP_ORDER:
		var mount: Node3D = mounts[id]
		if not mount.visible:
			continue
		_stripped[mount] = mount.transform
		var side := -1.0 if turn % 2 == 0 else 1.0
		var flight := create_tween()
		flight.tween_interval(wait)
		flight.tween_callback(on_item.bind(id))
		flight.tween_property(mount, "position", mount.position + Vector3(side * 2.6, 1.5, 0.4), STRIP_FLIGHT_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		flight.parallel().tween_property(mount, "rotation", mount.rotation + Vector3(1.4, side * 2.2, side * 0.9), STRIP_FLIGHT_SECONDS)
		flight.parallel().tween_property(mount, "scale", Vector3.ONE * 0.05, STRIP_FLIGHT_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		flight.tween_callback(mount.hide)
		_strip_tweens.append(flight)
		wait += STRIP_GAP_SECONDS
		turn += 1
	var total := wait + STRIP_FLIGHT_SECONDS if turn > 0 else 0.0
	var finish := create_tween()
	finish.tween_interval(total)
	finish.tween_callback(_finish_strip)
	if on_done.is_valid():
		finish.tween_callback(on_done)
	_strip_tweens.append(finish)
	return total


# Ends a strip at once: the car is bare and every mount is back where it bolts on.
func _finish_strip() -> void:
	for tween in _strip_tweens:
		tween.kill()
	_strip_tweens.clear()
	for mount: Node3D in _stripped:
		mount.transform = _stripped[mount]
		mount.visible = false
	_stripped.clear()


func bare_car() -> void:
	_finish_strip()
	car.wear({})
