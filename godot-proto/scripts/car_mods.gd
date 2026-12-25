class_name CarMods
extends RefCounted

# What the ground, the weather and the things in a biome are doing to the car
# this frame: the one place a hazard asks for it, so that two of them at once
# add up instead of overwriting each other.
#
# A hazard calls the methods below from its update(), every frame the thing
# lasts (they are reached as `ctx.car_mods`). main.gd applies them around the
# car's next physics step and they are then forgotten:
#
#   set by hazards (BiomeDirector.update) --next frame--> before_step()
#       --CarBody.step()--> after_step() --> cleared
#
# Multipliers multiply together, pushes and heat add, and the strongest hold
# wins.

var grip := 1.0
var rear_grip := 1.0
var top_speed := 1.0
var engine := 1.0
var drag := 0.0
var push_x := 0.0
var push_z := 0.0
var yaw := 0.0
var held := 0.0
var heat := 0.0
var heat_ceiling := 1.0
var cooling := 0.0
var no_smoke := false

# Whether tyre smoke is blocked in the frame now being simulated.
var smoke_blocked := false

var _set := false
var _scaled := false
var _engine := 0.0
var _top_speed := 0.0
var _grip_front := 0.0
var _grip_rear := 0.0
var _heat_capacity := 0.0


# Tyre grip, front and rear: ice 0.4, mud 0.7.
func scale_grip(factor: float) -> void:
	grip *= factor
	_set = true


# Grip at the rear tyres only: the tail steps out and the front still steers.
func scale_rear_grip(factor: float) -> void:
	rear_grip *= factor
	_set = true


# Top speed. Over it the car is dragged back down, as it is over its own.
func scale_top_speed(factor: float) -> void:
	top_speed *= factor
	_set = true


# Engine force: how hard it pulls, not how fast it ends up going.
func scale_engine(factor: float) -> void:
	engine *= factor
	_set = true


# Extra drag: the share of its speed the car loses in a second (0.5 is deep
# sand). Unlike a top speed it slows a car that is coasting or sliding too.
func add_drag(share_per_second: float) -> void:
	drag += share_per_second
	_set = true


# A force on the car, as acceleration in metres a second squared along sim
# (x, z): a current, a rope, a fan. 10 is about what the engine gives.
func push(ax: float, az: float) -> void:
	push_x += ax
	push_z += az
	_set = true


# A kick of yaw, in radians a second, given once.
func kick_yaw(rate: float) -> void:
	yaw += rate
	_set = true


# Holds the car: 1 stops it dead this frame, 0.1 is wading.
func hold(strength: float = 1.0) -> void:
	held = maxf(held, clampf(strength, 0.0, 1.0))
	_set = true


# Heat into the rear tyres, in tyre-heat units a second (the car makes smoke
# above DevTuning.tyre_smoke_temp, about 1 when sliding hard).
func heat_tyres(per_second: float) -> void:
	heat += per_second
	_set = true


# How much heat the tyres can hold: under 1 they top out sooner.
func scale_heat_ceiling(factor: float) -> void:
	heat_ceiling *= factor
	_set = true


# Cools the tyres: the share of their heat lost in a second (a ford, rain).
func cool_tyres(share_per_second: float) -> void:
	cooling += share_per_second
	_set = true


# No tyre smoke at all this frame: under water.
func block_smoke() -> void:
	no_smoke = true
	_set = true


# --- called by main.gd ---

func before_step(car: CarBody) -> void:
	smoke_blocked = no_smoke
	if not _set:
		return
	_scaled = true
	_engine = car.engine_accel
	_top_speed = car.top_speed
	_grip_front = car.grip_front
	_grip_rear = car.grip_rear
	_heat_capacity = car.tyre_heat_capacity
	car.engine_accel *= engine
	car.top_speed *= top_speed
	car.grip_front *= grip
	car.grip_rear *= grip * rear_grip
	car.tyre_soak_room = maxf(0.0, DevTuning.tyre_max_heat * car.tyre_heat_capacity * (heat_ceiling - 1.0))
	car.tyre_heat_capacity *= heat_ceiling


func after_step(car: CarBody, dt: float) -> void:
	if not _scaled:
		return
	_scaled = false
	if heat > 0.0:
		car.add_tyre_heat(heat * dt) # while the ceiling is still this frame's
	car.engine_accel = _engine
	car.top_speed = _top_speed
	car.grip_front = _grip_front
	car.grip_rear = _grip_rear
	car.tyre_heat_capacity = _heat_capacity
	car.tyre_soak_room = 0.0
	car.vx += push_x * dt
	car.vz += push_z * dt
	var keep := exp(-drag * dt) * (1.0 - held)
	if keep < 1.0:
		car.vx *= keep
		car.vz *= keep
	car.yaw_rate += yaw
	if cooling > 0.0:
		car.cool_tyres(cooling * dt)
	clear()


func clear() -> void:
	grip = 1.0
	rear_grip = 1.0
	top_speed = 1.0
	engine = 1.0
	drag = 0.0
	push_x = 0.0
	push_z = 0.0
	yaw = 0.0
	held = 0.0
	heat = 0.0
	heat_ceiling = 1.0
	cooling = 0.0
	no_smoke = false
	_set = false
