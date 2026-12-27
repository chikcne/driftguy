class_name HellBeat
extends BiomeHazard

# The Beat: the stroke of the Prime Mover, felt through the floor. It is
# Hell's clock (design/biomes/hell.md, section 2) and the tempo of its Flues.
#
# Every stroke a swell of light runs from east to west through the cracks at
# WAVE_SPEED, with a thud. How often it comes, what colour the cracks are and
# how much ash lies on the ground all tell the time:
#
#   0:00  every 6 s, crimson           17:00  every 2.5 s, dull cherry, ash
#  12:00  every 4.5 s, orange-gold     27:00  in stumbling pairs, flickering
#  14:00  the First Misfire, dimmer    30:00  the dark comes from the west;
#                                             the Beat goes on, unseen
#
# From 14:00 some strokes misfire: no light, a dry cough. They are never the
# strokes the Flues fire on (those are the even ones).
#
# The two one-off moments play only if the clock crosses them in Hell:
#
#   14:00: a stroke is skipped --> BACKFIRE (all cracks black, BLACK_SECONDS) --> dimmer light
#   30:00: BACKFIRE --> a dark edge overtakes the car from the west
#          --> SILENCE_SECONDS without a stroke --> dull, unseen strokes
#
# In the Terminus the Prime Mover sets the tempo itself (`held_period`), and
# stops the Beat for good when it dies (stop()).

const PERIOD: Array[Vector2] = [
	Vector2(0.0, 6.0), Vector2(540.0, 6.0), Vector2(720.0, 4.5), Vector2(840.0, 3.5),
	Vector2(1020.0, 2.5), Vector2(1619.0, 2.5), Vector2(1620.0, 2.0), Vector2(1800.0, 2.0),
]
const WAVE_SPEED := 300.0
const WAVE_FROM := 190.0 # metres east of the car a wave starts at
const WAVE_TRAIL := 70.0
const WAVE_GAIN: Array[Vector2] = [
	Vector2(0.0, 1.5), Vector2(540.0, 1.5), Vector2(720.0, 1.1), Vector2(840.0, 1.8),
	Vector2(1020.0, 3.2), Vector2(1620.0, 3.2), Vector2(1790.0, 2.4), Vector2(1800.0, 0.0),
]
const MISFIRE_AT := 840.0
const ASH_AT := 1020.0
const SEIZING_AT := 1620.0
const COLD_AT := 1800.0
const PAIR_GAP := 0.4
const BLACK_SECONDS := 1.2
const SILENCE_SECONDS := 4.0
const DARK_SPEED := 60.0
const DARK_FROM := 130.0 # metres west of the car the dark edge starts at
const DARK_GLOW := 0.04
const DARK_GROUND := 0.55
const STOP_SECONDS := 3.0

# The light by the clock: WorldLook mood keys, and what the ground takes:
# "crack" and "glow" are its colour and light, "share" how much of the web is
# lit, "ash" the ground cover, "flecks" the embers in it, "flakes" the ash in
# the air.
const LIGHT: Array[Dictionary] = [
	{
		"at": 0.0, "sun_color": Color(1.0, 0.6, 0.5), "sun_energy": 0.62, "shadow_opacity": 0.65,
		"ambient_color": Color(0.9, 0.36, 0.4), "ambient_energy": 0.7, "haze": Color(0.06, 0.0, 0.012), "ground_light": Color(0.95, 0.62, 0.58),
		"unlit_tint": Color(0.85, 0.5, 0.5), "glow": 0.7,
		"crack": Color(0.6, 0.02, 0.05), "crack_light": Vector3(1.15, 0.05, 0.04), "share": 0.4, "ash": 0.25, "flecks": 0.03, "flakes": 0.0,
	},
	{
		"at": 540.0, "sun_color": Color(1.0, 0.6, 0.5), "sun_energy": 0.62, "shadow_opacity": 0.65,
		"ambient_color": Color(0.9, 0.36, 0.4), "ambient_energy": 0.7, "haze": Color(0.06, 0.0, 0.012), "ground_light": Color(0.95, 0.62, 0.58),
		"unlit_tint": Color(0.85, 0.5, 0.5), "glow": 0.7,
		"crack": Color(0.6, 0.02, 0.05), "crack_light": Vector3(1.15, 0.05, 0.04), "share": 0.4, "ash": 0.25, "flecks": 0.05, "flakes": 0.0,
	},
	{
		"at": 720.0, "sun_color": Color(1.0, 0.66, 0.44), "sun_energy": 0.54, "shadow_opacity": 0.6,
		"ambient_color": Color(1.0, 0.5, 0.3), "ambient_energy": 0.74, "haze": Color(0.09, 0.025, 0.01), "ground_light": Color(1.0, 0.68, 0.54),
		"unlit_tint": Color(0.94, 0.6, 0.46), "glow": 0.75,
		"crack": Color(0.95, 0.45, 0.08), "crack_light": Vector3(1.9, 0.6, 0.08), "share": 0.62, "ash": 0.25, "flecks": 0.06, "flakes": 0.0,
	},
	{
		"at": 839.0, "sun_color": Color(1.0, 0.66, 0.44), "sun_energy": 0.54, "shadow_opacity": 0.6,
		"ambient_color": Color(1.0, 0.5, 0.3), "ambient_energy": 0.74, "haze": Color(0.09, 0.025, 0.01), "ground_light": Color(1.0, 0.68, 0.54),
		"unlit_tint": Color(0.94, 0.6, 0.46), "glow": 0.75,
		"crack": Color(0.95, 0.45, 0.08), "crack_light": Vector3(1.9, 0.6, 0.08), "share": 0.62, "ash": 0.25, "flecks": 0.06, "flakes": 0.0,
	},
	{
		"at": 841.0, "sun_color": Color(1.0, 0.58, 0.5), "sun_energy": 0.4, "shadow_opacity": 0.55,
		"ambient_color": Color(0.82, 0.38, 0.42), "ambient_energy": 0.64, "haze": Color(0.05, 0.008, 0.015), "ground_light": Color(0.8, 0.56, 0.56),
		"unlit_tint": Color(0.76, 0.5, 0.52), "glow": 0.7,
		"crack": Color(0.5, 0.02, 0.04), "crack_light": Vector3(0.72, 0.04, 0.03), "share": 0.36, "ash": 0.3, "flecks": 0.04, "flakes": 0.25,
	},
	{
		"at": 1020.0, "sun_color": Color(0.8, 0.74, 0.96), "sun_energy": 0.36, "shadow_opacity": 0.5,
		"ambient_color": Color(0.55, 0.42, 0.7), "ambient_energy": 0.66, "haze": Color(0.05, 0.03, 0.06), "ground_light": Color(0.7, 0.62, 0.8),
		"unlit_tint": Color(0.66, 0.56, 0.72), "glow": 0.66,
		"crack": Color(0.42, 0.03, 0.04), "crack_light": Vector3(0.46, 0.035, 0.03), "share": 0.34, "ash": 0.7, "flecks": 0.015, "flakes": 1.0,
	},
	{
		"at": 1620.0, "sun_color": Color(0.76, 0.72, 0.98), "sun_energy": 0.32, "shadow_opacity": 0.45,
		"ambient_color": Color(0.5, 0.4, 0.7), "ambient_energy": 0.62, "haze": Color(0.04, 0.025, 0.055), "ground_light": Color(0.62, 0.56, 0.76),
		"unlit_tint": Color(0.58, 0.5, 0.68), "glow": 0.66,
		"crack": Color(0.42, 0.03, 0.04), "crack_light": Vector3(0.46, 0.035, 0.03), "share": 0.34, "ash": 0.85, "flecks": 0.01, "flakes": 1.0,
	},
	{
		"at": 1799.0, "sun_color": Color(0.7, 0.68, 1.0), "sun_energy": 0.26, "shadow_opacity": 0.4,
		"ambient_color": Color(0.46, 0.38, 0.7), "ambient_energy": 0.56, "haze": Color(0.03, 0.02, 0.045), "ground_light": Color(0.52, 0.48, 0.68),
		"unlit_tint": Color(0.5, 0.44, 0.62), "glow": 0.66,
		"crack": Color(0.36, 0.03, 0.04), "crack_light": Vector3(0.42, 0.03, 0.03), "share": 0.3, "ash": 0.9, "flecks": 0.0, "flakes": 0.8,
	},
	{
		"at": 1801.0, "sun_color": Color(0.6, 0.62, 1.0), "sun_energy": 0.14, "shadow_opacity": 0.35,
		"ambient_color": Color(0.34, 0.33, 0.66), "ambient_energy": 0.36, "haze": Color(0.008, 0.007, 0.02), "ground_light": Color(0.2, 0.2, 0.32),
		"unlit_tint": Color(0.3, 0.28, 0.42), "glow": 0.7,
		"crack": Color(0.05, 0.02, 0.03), "crack_light": Vector3(0.03, 0.002, 0.002), "share": 0.3, "ash": 0.9, "flecks": 0.0, "flakes": 0.6,
	},
]
const FROM_CLOCK_KEYS := ["at", "crack", "crack_light", "share", "ash", "flecks", "flakes"]

var lights: HellLights
var count := 0 # strokes so far; the Flues fire on the even ones
var since := 10.0 # seconds since the last stroke
var left := 3.0 # seconds to the next
var struck := false # a stroke fell this frame
var misfired := false # and it was a misfire
var held_period := 0.0 # the Prime Mover's own, while it is fought
var stopped := -1.0 # seconds since the Beat stopped for good; under 0, it has not

var _last_time := -1.0
var _wave_x := -1.0e6
var _pair := -1.0 # seconds to the second thud of a pair
var _black := 0.0
var _skip_next := false
var _backfire_next := false
var _cold := -1.0 # seconds since the backfire at 30:00; under 0, not running
var _dark_x := -1.0e6
var _drone: AudioStreamPlayer
var _shown := {}


# Seconds between strokes at a time of the round.
static func period_at(time_s: float) -> float:
	return by_clock(PERIOD, time_s)


static func by_clock(keys: Array[Vector2], time_s: float) -> float:
	for k in range(1, keys.size()):
		if time_s < keys[k].x:
			return lerpf(keys[k - 1].y, keys[k].y, clampf((time_s - keys[k - 1].x) / (keys[k].x - keys[k - 1].x), 0.0, 1.0))
	return keys[keys.size() - 1].y


# How far gone the ash is, 0 at 14:00 to 1 at 27:00: loose underfoot.
static func ash_at(time_s: float) -> float:
	return SimMath.saturate((time_s - MISFIRE_AT) / (SEIZING_AT - MISFIRE_AT))


func period(ctx: BiomeContext) -> float:
	return held_period if held_period > 0.0 else period_at(ctx.time)


# Seconds until stroke number `n`, counted as `count` is, if the tempo holds.
func until(n: int, ctx: BiomeContext) -> float:
	return left + float(n - count - 1) * period(ctx)


func stop() -> void:
	if stopped < 0.0:
		stopped = 0.0


func build(ctx: BiomeContext) -> void:
	HellSounds.add_to(ctx.audio)
	_drone = AudioStreamPlayer.new()
	_drone.name = "HellDrone"
	_drone.stream = ctx.audio._streams[HellSounds.DRONE]
	_drone.volume_db = -80.0
	_stage.add_child(_drone)


func enter(ctx: BiomeContext) -> void:
	count = 0
	since = 10.0
	left = minf(3.0, period(ctx))
	held_period = 0.0
	stopped = -1.0
	_last_time = ctx.time
	_wave_x = -1.0e6
	_pair = -1.0
	_black = 0.0
	_skip_next = false
	_backfire_next = false
	_cold = -1.0
	_dark_x = -1.0e6
	_shown = {}


func update(dt: float, ctx: BiomeContext) -> void:
	struck = false
	misfired = false
	since += dt
	_black = maxf(0.0, _black - dt)
	_wave_x -= WAVE_SPEED * dt
	if stopped >= 0.0:
		stopped += dt
		_quieten(ctx)
		return
	# A jump of the clock (a tool's, or the debug menu's) is not a crossing.
	var ran_on := ctx.time - _last_time < 1.0
	if ran_on and _last_time < MISFIRE_AT and ctx.time >= MISFIRE_AT:
		_skip_next = true
		_backfire_next = true
	if ran_on and _last_time < SEIZING_AT and ctx.time >= SEIZING_AT:
		ctx.banner("SEIZING")
		ctx.audio.warning(true)
	if ran_on and _last_time < COLD_AT and ctx.time >= COLD_AT:
		_cold = 0.0
		_dark_x = ctx.car.x - DARK_FROM
		_pair = -1.0
		left = SILENCE_SECONDS + DARK_FROM / DARK_SPEED
		_backfire(ctx)
	_last_time = ctx.time
	if _cold >= 0.0:
		_cold += dt
		_dark_x += DARK_SPEED * dt
	if _pair > 0.0:
		_pair -= dt
		if _pair <= 0.0:
			_wave_x = ctx.car.x + WAVE_FROM
			_thud(0.8, ctx)
	left -= dt
	if left <= 0.0:
		left += maxf(0.5, period(ctx))
		_stroke(ctx)
	_quieten(ctx)


func _stroke(ctx: BiomeContext) -> void:
	if _skip_next:
		_skip_next = false
		return
	count += 1
	since = 0.0
	struck = true
	if _backfire_next:
		_backfire_next = false
		_backfire(ctx)
		return
	if held_period <= 0.0 and ctx.time >= MISFIRE_AT and ctx.time < COLD_AT:
		var every := 8 if ctx.time < ASH_AT else 4
		if count % every == every - 1:
			misfired = true
			ctx.audio.play(HellSounds.COUGH, 0.5, randf_range(0.9, 1.1), "Master")
			return
	_wave_x = ctx.car.x + WAVE_FROM
	_thud(1.0, ctx)
	if held_period <= 0.0 and ctx.time >= SEIZING_AT and ctx.time < COLD_AT:
		_pair = PAIR_GAP


func _thud(strength: float, ctx: BiomeContext) -> void:
	var late := ctx.time >= COLD_AT
	var close := held_period > 0.0
	ctx.shake((0.3 if close else 0.2) * strength)
	var hot := ctx.time > 600.0 and ctx.time < MISFIRE_AT
	ctx.audio.play(HellSounds.RINGING_THUD if hot or close else HellSounds.THUD, (0.75 if close else 0.4 if late else 0.55) * strength, 0.86 if late else randf_range(0.97, 1.03), "Master")


func _backfire(ctx: BiomeContext) -> void:
	_black = BLACK_SECONDS
	ctx.shake(0.75)
	ctx.audio.play(HellSounds.BACKFIRE, 0.95, 1.0, "Master")


# The grinding that fades in from 27:00 and climbs until the last backfire.
func _quieten(ctx: BiomeContext) -> void:
	var level := 0.0
	if stopped < 0.0 and ctx.time >= SEIZING_AT and ctx.time < COLD_AT:
		level = (ctx.time - SEIZING_AT) / (COLD_AT - SEIZING_AT)
	if level > 0.0 and not _drone.playing:
		_drone.play()
	elif level <= 0.0 and _drone.playing:
		_drone.stop()
	if level > 0.0:
		_drone.pitch_scale = lerpf(0.7, 1.5, level * level)
		_drone.volume_db = GameAudio._gain_to_db(0.05 + 0.13 * level)


func exit(ctx: BiomeContext) -> void:
	_drone.stop()
	var ground: ShaderMaterial = ctx.main._look.ground_material
	ground.set_shader_parameter("crack_wave", Vector3(1.0e6, 1.0, 0.0))
	ground.set_shader_parameter("dark_from_west", Vector3(-1.0e6, 1.0, 1.0))
	ctx.main._look.relight({}, 0.0)


# How bright the light of the cracks is at a point just now, 0 to about 3: a
# share of what is painted there, for lamps and grates to breathe with.
func swell_at(x: float, ctx: BiomeContext) -> float:
	var behind := x - _wave_x
	return by_clock(WAVE_GAIN, ctx.time) * exp(-behind / WAVE_TRAIL) if behind > 0.0 else 0.0


# Everything the clock does to the light and the ground.
func show(ctx: BiomeContext, weight: float) -> void:
	# While the dark edge crosses, the light is still the last minute's, and
	# eases down once it has passed.
	var at := ctx.time
	var passed := 1.0
	if _cold >= 0.0:
		var overtaken := _dark_x - ctx.car.x
		passed = SimMath.saturate((overtaken - 60.0) / 180.0)
		at = lerpf(1799.0, 1801.0, passed) if passed < 1.0 else ctx.time
	var row := light_by_clock(at)
	var look: WorldLook = ctx.main._look
	var lit: Vector3 = row["crack_light"]
	# With a pool set, the shader banks the cracks on cool ground to 0.4.
	lit *= 1.9
	if at >= SEIZING_AT and at < COLD_AT and stopped < 0.0:
		lit *= 0.45 + 0.85 * SimMath.hash2(int(ctx.time * 6.0), 9)
	if _black > 0.0:
		lit *= 0.0
	if stopped >= 0.0:
		lit *= 1.0 - SimMath.saturate(stopped / STOP_SECONDS)
	var mood := row.duplicate()
	for key: String in FROM_CLOCK_KEYS:
		mood.erase(key)
	mood["sun_elevation_deg"] = 66.0
	mood["shadow_pigment"] = Color(0.07, 0.0, 0.07)
	mood["scenery_shadow_fill"] = Color(0.05, 0.0, 0.02)
	mood["lamps_on"] = 1.0
	# The swell lifts the whole scene a little as it passes over the car.
	var swell := swell_at(ctx.car.x, ctx)
	mood["ambient_energy"] = float(mood["ambient_energy"]) * (1.0 + 0.1 * minf(swell, 2.0))
	look.relight(mood, weight, true)
	var stock := WorldLook.biome_named("hell")["ground"] as Dictionary
	var ground := look.ground_material
	if weight >= 1.0:
		ground.set_shader_parameter("crack_color", row["crack"])
		ground.set_shader_parameter("crack_glow", lit)
		ground.set_shader_parameter("crack_lit_reach", row["share"])
		ground.set_shader_parameter("grass_cover", row["ash"])
		ground.set_shader_parameter("fleck_density", row["flecks"])
		var ash := SimMath.saturate((float(row["ash"]) - 0.25) / 0.45)
		var dead := 0.55 if at >= COLD_AT else 1.0
		ground.set_shader_parameter("grass_light", (stock["grass_light"] as Color).lerp(Color(0.62 * dead, 0.56 * dead, 0.58 * dead), ash))
		ground.set_shader_parameter("grass_dark", (stock["grass_dark"] as Color).lerp(Color(0.36 * dead, 0.3 * dead, 0.34 * dead), ash))
	ground.set_shader_parameter("crack_wave", Vector3(_wave_x, WAVE_TRAIL, by_clock(WAVE_GAIN, minf(at, 1799.0) if _cold >= 0.0 and passed < 1.0 else ctx.time) * weight))
	if _cold >= 0.0 and passed < 1.0:
		ground.set_shader_parameter("dark_from_west", Vector3(_dark_x, DARK_GLOW, lerpf(DARK_GROUND, 1.0, passed)))
	else:
		ground.set_shader_parameter("dark_from_west", Vector3(-1.0e6, 1.0, 1.0))
	_shown = row


static func light_by_clock(time_s: float) -> Dictionary:
	var later := 1
	while later < LIGHT.size() - 1 and float(LIGHT[later]["at"]) < time_s:
		later += 1
	var from := LIGHT[later - 1]
	var to := LIGHT[later]
	return WorldLook._between(from, to, SimMath.saturate((time_s - float(from["at"])) / (float(to["at"]) - float(from["at"]))))


func draw(time_s: float, ctx: BiomeContext) -> void:
	if lights != null and not _shown.is_empty() and float(_shown["flakes"]) > 0.0:
		lights.fall_ash(float(_shown["flakes"]), time_s, ctx)
