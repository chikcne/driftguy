class_name LooseSystem
extends RefCounted

# Direct port of src/loose.ts: 120 Hz rigid-body physics for uprooted cacti,
# dead trees, shrubs, and knocked-over tire stacks.

const STEP := 1.0 / 120.0
const MAX_STEPS := 8
const MAX_BODIES := 56
const DESPAWN_DISTANCE := 240.0
const GRAVITY := 22.0
const GROUND_BOUNCE := 0.3
const BOUNCE_MIN_SPEED := 3.0
const GROUND_FRICTION := 0.7
const GROUND_SPIN_DAMPING := 1.6
const GROUND_SLIDE_DAMPING := 1.8
const AIR_DAMPING := 0.6
const SLEEP_SPEED_SQ := 0.3
const SLEEP_SPIN_SQ := 0.6
const SLEEP_SECONDS := 0.5
const SHOVE_BOUNCE := 0.1
const SHOVE_LIFT := 0.28
const SHOVE_PLOW_MAX_LIFT := 14.0
const SHOVE_CLEARANCE := 1.1
const OBSTACLE_BOUNCE := 0.3
const GYRATION := 0.6
const UPROOT_SPIN := 0.8

# Car wrecks act as collision-only scrap pinatas: every 20% HP lost drops 1 scrap.
const WRECK_MAX_HP := 100.0
const WRECK_SCRAP_STEPS := 5
const WRECK_MIN_HIT_IMPULSE := 1.5
const WRECK_DAMAGE_PER_IMPULSE := 2.2
const WRECK_OBSTACLE_MIN_SPEED := 4.0
const WRECK_OBSTACLE_DAMAGE_PER_IMPULSE := 1.8
const WRECK_FLINCH_DECAY := 5.0

# A loose body's life (LooseBody.state).
#
#   AWAKE --grounded and almost still for SLEEP_SECONDS--> ASLEEP --shoved--> AWAKE
#   AWAKE --a wreck's hp is knocked to zero--> DEAD
#
# Only AWAKE bodies are integrated. DEAD marks a broken-up wreck for removal:
# shove() and step() prune it before they return, so it never lasts a frame.
const BODY_AWAKE := 0
const BODY_ASLEEP := 1
const BODY_DEAD := 2

# Broadphase grid for shove(): every mover used to test all bodies each frame.
# Rebuilt once per step() around the focus; bodies outside the span are clamped
# into the border cells so they are still found.
const GRID_CELL := 8.0
const GRID_SPAN := 64
const GRID_HALF := 32
const GRID_SLACK := 2.0 # how far a body may be nudged between rebuilds


class ShoveResult:
	extends RefCounted
	var hit: bool = false
	var impulse: float = 0.0
	var recoil: float = 0.0
	var x: float = 0.0
	var z: float = 0.0
	var torn: int = 0
	var metal_impulse: float = 0.0


class Obstruction:
	extends RefCounted
	var hit: bool = false
	var nx: float = 0.0
	var nz: float = 0.0


class WreckHitEvent:
	extends RefCounted
	var x: float = 0.0
	var y: float = 0.0
	var z: float = 0.0
	var vx: float = 0.0
	var vz: float = 0.0
	var yaw: float = 0.0
	var damage: float = 0.0
	var drops: int = 0
	var destroyed: bool = false


class LooseBody:
	extends RefCounted
	var kind: String = ""
	var x: float = 0.0
	var y: float = 0.0
	var z: float = 0.0
	var vx: float = 0.0
	var vy: float = 0.0
	var vz: float = 0.0
	var qx: float = 0.0
	var qy: float = 0.0
	var qz: float = 0.0
	var qw: float = 1.0
	var wx: float = 0.0
	var wy: float = 0.0
	var wz: float = 0.0
	var scale: float = 1.0
	var scale_y: float = 1.0
	var origin: float = 0.0
	var mass: float = 1.0
	var inertia: float = 1.0
	var reach: float = 1.0
	var girth: float = 0.5
	var points: PackedFloat32Array = PackedFloat32Array()
	var state: int = BODY_AWAKE
	var calm: float = 0.0 # seconds an AWAKE body has been still enough to sleep
	var max_hp: float = 0.0
	var hp: float = 0.0
	var flinch: float = 0.0
	var drops_given: int = 0


var bodies: Array[LooseBody] = []
var wreck_events: Array[WreckHitEvent] = []
# Set whenever a body is added, removed or moved; the renderer clears it once
# it has redrawn. Lets a field of sleeping debris cost nothing per frame.
var dirty := true
var _obstruction := Obstruction.new()
var _grid_head := PackedInt32Array()
var _grid_next := PackedInt32Array()
var _grid_ox := -GRID_HALF
var _grid_oz := -GRID_HALF
var _max_reach := 0.0
var _near := PackedInt32Array()
var _leftover := 0.0
var _b := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])


func _init() -> void:
	_grid_head.resize(GRID_SPAN * GRID_SPAN)
	_grid_head.fill(-1)
	_grid_next.resize(MAX_BODIES + 1)


func clear() -> void:
	bodies.clear()
	wreck_events.clear()
	_leftover = 0.0
	_grid_head.fill(-1)
	_max_reach = 0.0
	dirty = true


func _rebuild_grid() -> void:
	_grid_head.fill(-1)
	_max_reach = 0.0
	for i in bodies.size():
		_grid_insert(i)


func _grid_insert(index: int) -> void:
	var body := bodies[index]
	var gx := clampi(int(floor(body.x / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
	var gz := clampi(int(floor(body.z / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
	var cell := gz * GRID_SPAN + gx
	_grid_next[index] = _grid_head[cell]
	_grid_head[cell] = index
	if body.reach > _max_reach:
		_max_reach = body.reach


func spawn(kind: String, spec: Props.LooseSpec, x: float, base_y: float, z: float, yaw: float, scale: float, scale_y: float) -> LooseBody:
	var orig := spec.centre * scale_y
	var pts := PackedFloat32Array()
	pts.resize(spec.points.size() * 4)
	var reach := 0.0
	for i in spec.points.size():
		var p: Vector4 = spec.points[i]
		var lx := p.x * scale
		var ly := p.y * scale_y - orig
		var lz := p.z * scale
		pts[i * 4] = lx
		pts[i * 4 + 1] = ly
		pts[i * 4 + 2] = lz
		pts[i * 4 + 3] = p.w * scale
		reach = maxf(reach, sqrt(lx * lx + ly * ly + lz * lz) + p.w * scale)
	var mass := spec.mass * scale * scale
	var body := LooseBody.new()
	body.kind = kind
	body.x = x
	body.y = base_y + orig
	body.z = z
	body.qy = sin(yaw * 0.5)
	body.qw = cos(yaw * 0.5)
	var spin_mag := spec.uproot_spin
	body.wx = SimMath.rand_signed(spin_mag)
	body.wy = SimMath.rand_signed(spin_mag)
	body.wz = SimMath.rand_signed(spin_mag)
	body.scale = scale
	body.scale_y = scale_y
	body.origin = orig
	body.mass = mass
	var gy := GYRATION * reach
	body.inertia = mass * gy * gy
	body.reach = reach
	body.girth = spec.radius * scale
	body.points = pts
	if kind == "wreck":
		body.max_hp = WRECK_MAX_HP
		body.hp = WRECK_MAX_HP
	bodies.append(body)
	if bodies.size() > MAX_BODIES:
		bodies.pop_front()
		_rebuild_grid() # every index shifted down by one
	else:
		_grid_insert(bodies.size() - 1)
	dirty = true
	return body


func _orient(body: LooseBody) -> void:
	var qx := body.qx
	var qy := body.qy
	var qz := body.qz
	var qw := body.qw
	_b[0] = 1.0 - 2.0 * (qy * qy + qz * qz)
	_b[1] = 2.0 * (qx * qy - qz * qw)
	_b[2] = 2.0 * (qx * qz + qy * qw)
	_b[3] = 2.0 * (qx * qy + qz * qw)
	_b[4] = 1.0 - 2.0 * (qx * qx + qz * qz)
	_b[5] = 2.0 * (qy * qz - qx * qw)
	_b[6] = 2.0 * (qx * qz - qy * qw)
	_b[7] = 2.0 * (qy * qz + qx * qw)
	_b[8] = 1.0 - 2.0 * (qx * qx + qy * qy)


func _punch(body: LooseBody, rx: float, ry: float, rz: float, jx: float, jy: float, jz: float) -> void:
	body.vx += jx / body.mass
	body.vy += jy / body.mass
	body.vz += jz / body.mass
	body.wx += (ry * jz - rz * jy) / body.inertia
	body.wy += (rz * jx - rx * jz) / body.inertia
	body.wz += (rx * jy - ry * jx) / body.inertia


func shove(
	mover: Variant,
	radius: float,
	mass: float,
	out: ShoveResult,
	plow_mass: float = 0.0,
	plow_wedge: float = 0.0,
	plow_lift: float = 0.0,
	plow_extend: float = 0.0,
	heading: float = 0.0,
) -> ShoveResult:
	out.hit = false
	out.impulse = 0.0
	out.recoil = 0.0
	out.x = 0.0
	out.z = 0.0
	out.torn = 0
	out.metal_impulse = 0.0
	if bodies.is_empty():
		return out
	var mx: float = mover.x
	var mz: float = mover.z
	var pad := radius + plow_extend + _max_reach + GRID_SLACK
	var min_x := clampi(int(floor((mx - pad) / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
	var max_x := clampi(int(floor((mx + pad) / GRID_CELL)) - _grid_ox, 0, GRID_SPAN - 1)
	var min_z := clampi(int(floor((mz - pad) / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
	var max_z := clampi(int(floor((mz + pad) / GRID_CELL)) - _grid_oz, 0, GRID_SPAN - 1)
	_near.clear()
	for gz in range(min_z, max_z + 1):
		var row := gz * GRID_SPAN
		for gx in range(min_x, max_x + 1):
			var index := _grid_head[row + gx]
			while index >= 0:
				var body := bodies[index]
				var span := radius + plow_extend + body.reach
				var off_x := body.x - mx
				var off_z := body.z - mz
				if off_x * off_x + off_z * off_z < span * span:
					_near.append(index)
				index = _grid_next[index]
	if _near.is_empty():
		return out
	# Shove in body order, exactly as the old all-bodies loop did.
	if _near.size() > 1:
		_near.sort()
	var ceiling := DesertTerrain.ground_height(mx, mz) + SHOVE_CLEARANCE
	var any_dead := false
	for index in _near:
		var body := bodies[index]
		if body.state == BODY_DEAD:
			continue
		_shove_body(body, mover, mx, mz, radius, mass, ceiling, out, plow_mass, plow_wedge, plow_lift, plow_extend, heading)
		if body.state == BODY_DEAD:
			any_dead = true
	if any_dead:
		_prune_dead()
	if out.impulse > 0.0:
		out.x /= out.impulse
		out.z /= out.impulse
	return out


func _shove_body(
	body: LooseBody,
	mover: Variant,
	mx: float,
	mz: float,
	radius: float,
	mass: float,
	ceiling: float,
	out: ShoveResult,
	plow_mass: float = 0.0,
	plow_wedge: float = 0.0,
	plow_lift: float = 0.0,
	plow_extend: float = 0.0,
	heading: float = 0.0,
) -> void:
	_orient(body)
	var has_plow := plow_mass > mass or plow_wedge > 0.0 or plow_lift > 0.0 or plow_extend > 0.0
	var fx := 0.0
	var fz := 0.0
	var perp_x := 0.0
	var perp_z := 0.0
	var side_sign := 1.0
	if has_plow:
		fx = sin(heading)
		fz = cos(heading)
		var m_spd := sqrt(mover.vx * mover.vx + mover.vz * mover.vz)
		var dir_x: float = mover.vx / m_spd if m_spd > 1.0 else fx
		var dir_z: float = mover.vz / m_spd if m_spd > 1.0 else fz
		perp_x = dir_z
		perp_z = -dir_x
		var path_side := (body.x - mx) * perp_x + (body.z - mz) * perp_z
		if absf(path_side) > 0.05:
			side_sign = 1.0 if path_side > 0.0 else -1.0
		else:
			var nose_side := fx * perp_x + fz * perp_z
			if absf(nose_side) > 0.05:
				side_sign = 1.0 if nose_side > 0.0 else -1.0
			else:
				side_sign = 1.0 if path_side >= 0.0 else -1.0
	var pts := body.points
	var i := 0
	var plen := pts.size()
	var body_imp := 0.0
	while i < plen:
		var lx := pts[i]
		var ly := pts[i + 1]
		var lz := pts[i + 2]
		var sz := pts[i + 3]
		i += 4
		var cx := _b[0] * lx + _b[1] * ly + _b[2] * lz
		var cy := _b[3] * lx + _b[4] * ly + _b[5] * lz
		var cz := _b[6] * lx + _b[7] * ly + _b[8] * lz
		if body.y + cy - sz > ceiling:
			continue
		var car_x := mx
		var car_z := mz
		if plow_extend > 0.0:
			var t := clampf((body.x + cx - mx) * fx + (body.z + cz - mz) * fz, 0.0, plow_extend)
			car_x = mx + fx * t
			car_z = mz + fz * t
		var dx: float = body.x + cx - car_x
		var dz: float = body.z + cz - car_z
		var limit := radius + sz
		var dist_sq := dx * dx + dz * dz
		if dist_sq >= limit * limit:
			continue
		var dist := sqrt(dist_sq)
		if dist < 0.001:
			var spd := sqrt(mover.vx * mover.vx + mover.vz * mover.vz)
			dx = mover.vx / spd if spd > 0.0 else 0.0
			dz = mover.vz / spd if spd > 0.0 else 1.0
			dist = 1.0
		var nx := dx / dist
		var nz := dz / dist
		var rx := cx - nx * sz
		var ry := cy
		var rz := cz - nz * sz
		var ux := body.vx + body.wy * rz - body.wz * ry
		var uz := body.vz + body.wx * ry - body.wy * rx
		var closing: float = (ux - mover.vx) * nx + (uz - mover.vz) * nz
		var depth := limit - sqrt(dist_sq)
		body.x += nx * depth
		body.z += nz * depth
		body.state = BODY_AWAKE
		body.calm = 0.0
		out.hit = true
		dirty = true
		if closing >= 0.0:
			continue
		var eff_mass := mass
		var plow_blend := 0.0
		if has_plow:
			var front_align := nx * fx + nz * fz
			plow_blend = SimMath.smoothstep_f(-0.25, 0.25, front_align)
			if plow_mass > mass:
				eff_mass = lerpf(mass, plow_mass, plow_blend)
		var tx := ry * nz
		var ty := rz * nx - rx * nz
		var tz := -ry * nx
		var resistance := 1.0 / body.mass + (tx * tx + ty * ty + tz * tz) / body.inertia + 1.0 / eff_mass
		var imp := (-(1.0 + SHOVE_BOUNCE) * closing) / resistance
		var jx := imp * nx
		var jz := imp * nz
		if plow_blend > 0.001 and plow_wedge > 0.0:
			var wedge_imp := imp * plow_wedge * plow_blend
			jx += side_sign * perp_x * wedge_imp
			jz += side_sign * perp_z * wedge_imp
		_punch(body, rx, ry, rz, jx, 0.0, jz)
		var lift_factor := SHOVE_LIFT + plow_lift * plow_blend
		var lift_dv := (imp * lift_factor) / body.mass
		if has_plow:
			lift_dv = minf(lift_dv, SHOVE_PLOW_MAX_LIFT)
		body.vy += lift_dv
		var dv := imp / eff_mass
		mover.vx -= nx * dv
		mover.vz -= nz * dv
		out.impulse += imp
		out.recoil += dv
		body_imp += imp
		if body.kind == "wreck":
			out.metal_impulse += imp
		out.x += (car_x + nx * radius) * imp
		out.z += (car_z + nz * radius) * imp
	if body.max_hp > 0.0 and body_imp >= WRECK_MIN_HIT_IMPULSE:
		_damage_wreck(body, body_imp * WRECK_DAMAGE_PER_IMPULSE)


func _damage_wreck(body: LooseBody, damage: float) -> void:
	if body.state == BODY_DEAD or body.max_hp <= 0.0 or damage <= 0.0:
		return
	body.hp = maxf(0.0, body.hp - damage)
	body.flinch = 1.0
	var damage_frac := 1.0 - (body.hp / body.max_hp)
	var target_drops := mini(WRECK_SCRAP_STEPS, int(floor(damage_frac * float(WRECK_SCRAP_STEPS) + 0.0001)))
	var new_drops := maxi(0, target_drops - body.drops_given)
	body.drops_given = maxi(body.drops_given, target_drops)
	var destroyed := body.hp <= 0.0
	if destroyed:
		body.state = BODY_DEAD
		dirty = true
	var ev := WreckHitEvent.new()
	ev.x = body.x
	ev.y = body.y
	ev.z = body.z
	ev.vx = body.vx
	ev.vz = body.vz
	ev.yaw = atan2(2.0 * (body.qw * body.qy + body.qx * body.qz), 1.0 - 2.0 * (body.qy * body.qy + body.qz * body.qz))
	ev.damage = damage
	ev.drops = new_drops
	ev.destroyed = destroyed
	wreck_events.append(ev)


func _prune_dead() -> void:
	var removed := false
	for i in range(bodies.size() - 1, -1, -1):
		if bodies[i].state == BODY_DEAD:
			bodies.remove_at(i)
			removed = true
	if removed:
		dirty = true
		_rebuild_grid()


func step(dt: float, focus_x: float, focus_z: float, resolve_fn: Callable = Callable()) -> void:
	for i in range(bodies.size() - 1, -1, -1):
		var body := bodies[i]
		if body.state == BODY_DEAD or absf(body.x - focus_x) > DESPAWN_DISTANCE or absf(body.z - focus_z) > DESPAWN_DISTANCE:
			bodies.remove_at(i)
			dirty = true
		elif body.flinch > 0.0:
			body.flinch = maxf(0.0, body.flinch - dt * WRECK_FLINCH_DECAY)
	_leftover += dt
	var steps := 0
	var any_dead := false
	while _leftover >= STEP:
		_leftover -= STEP
		if steps >= MAX_STEPS:
			steps += 1
			continue
		steps += 1
		for body in bodies:
			if body.state == BODY_AWAKE:
				_integrate(body, STEP, resolve_fn)
				if body.state == BODY_DEAD:
					any_dead = true
				dirty = true
	if any_dead:
		for i in range(bodies.size() - 1, -1, -1):
			if bodies[i].state == BODY_DEAD:
				bodies.remove_at(i)
				dirty = true
	_grid_ox = int(floor(focus_x / GRID_CELL)) - GRID_HALF
	_grid_oz = int(floor(focus_z / GRID_CELL)) - GRID_HALF
	_rebuild_grid()


func _integrate(body: LooseBody, dt: float, resolve_fn: Callable) -> void:
	body.vy -= GRAVITY * dt
	body.x += body.vx * dt
	body.y += body.vy * dt
	body.z += body.vz * dt

	var qx := body.qx
	var qy := body.qy
	var qz := body.qz
	var qw := body.qw
	var wx := body.wx
	var wy := body.wy
	var wz := body.wz
	var half := dt * 0.5
	body.qx = qx + half * (wx * qw + wy * qz - wz * qy)
	body.qy = qy + half * (wy * qw + wz * qx - wx * qz)
	body.qz = qz + half * (wz * qw + wx * qy - wy * qx)
	body.qw = qw - half * (wx * qx + wy * qy + wz * qz)
	var norm := sqrt(body.qx * body.qx + body.qy * body.qy + body.qz * body.qz + body.qw * body.qw)
	if norm < 0.000001:
		norm = 1.0
	body.qx /= norm
	body.qy /= norm
	body.qz /= norm
	body.qw /= norm

	_orient(body)
	var pts := body.points
	var sunk := 0.0
	var grounded := false
	var i := 0
	var plen := pts.size()
	while i < plen:
		var lx := pts[i]
		var ly := pts[i + 1]
		var lz := pts[i + 2]
		var sz := pts[i + 3]
		i += 4
		var rx := _b[0] * lx + _b[1] * ly + _b[2] * lz
		var ry := _b[3] * lx + _b[4] * ly + _b[5] * lz - sz
		var rz := _b[6] * lx + _b[7] * ly + _b[8] * lz
		var depth := DesertTerrain.ground_height(body.x + rx, body.z + rz) - (body.y + ry)
		if depth <= 0.0:
			continue
		grounded = true
		if depth > sunk:
			sunk = depth
		var uy := body.vy + body.wz * rx - body.wx * rz
		if uy >= 0.0:
			continue
		var bounce := GROUND_BOUNCE if uy < -BOUNCE_MIN_SPEED else 0.0
		var normal := (-(1.0 + bounce) * uy) / (1.0 / body.mass + (rx * rx + rz * rz) / body.inertia)
		_punch(body, rx, ry, rz, 0.0, normal, 0.0)

		var ux := body.vx + body.wy * rz - body.wz * ry
		var uz := body.vz + body.wx * ry - body.wy * rx
		var slide := sqrt(ux * ux + uz * uz)
		if slide < 0.001:
			continue
		var tx := ux / slide
		var tz := uz / slide
		var ax := ry * tz
		var ay := rz * tx - rx * tz
		var az := -ry * tx
		var grip := minf(GROUND_FRICTION * normal, slide / (1.0 / body.mass + (ax * ax + ay * ay + az * az) / body.inertia))
		_punch(body, rx, ry, rz, -grip * tx, 0.0, -grip * tz)

	if grounded:
		body.y += sunk
		var spin := exp(-GROUND_SPIN_DAMPING * dt)
		var slide_d := exp(-GROUND_SLIDE_DAMPING * dt)
		body.wx *= spin
		body.wy *= spin
		body.wz *= spin
		body.vx *= slide_d
		body.vz *= slide_d
	else:
		var drag := exp(-AIR_DAMPING * dt)
		body.vx *= drag
		body.vz *= drag

	if resolve_fn.is_valid():
		resolve_fn.call(body, body.girth, _obstruction)
		if _obstruction.hit:
			var into := body.vx * _obstruction.nx + body.vz * _obstruction.nz
			if into < 0.0:
				body.vx -= (1.0 + OBSTACLE_BOUNCE) * into * _obstruction.nx
				body.vz -= (1.0 + OBSTACLE_BOUNCE) * into * _obstruction.nz
				if body.max_hp > 0.0 and -into >= WRECK_OBSTACLE_MIN_SPEED:
					_damage_wreck(body, body.mass * (-into) * WRECK_OBSTACLE_DAMAGE_PER_IMPULSE)

	var speed_sq := body.vx * body.vx + body.vy * body.vy + body.vz * body.vz
	var spin_sq := body.wx * body.wx + body.wy * body.wy + body.wz * body.wz
	if grounded and speed_sq < SLEEP_SPEED_SQ and spin_sq < SLEEP_SPIN_SQ:
		body.calm += dt
		# A wreck broken on this very step stays DEAD.
		if body.calm > SLEEP_SECONDS and body.state == BODY_AWAKE:
			body.state = BODY_ASLEEP
			body.vx = 0.0
			body.vy = 0.0
			body.vz = 0.0
			body.wx = 0.0
			body.wy = 0.0
			body.wz = 0.0
	else:
		body.calm = 0.0
