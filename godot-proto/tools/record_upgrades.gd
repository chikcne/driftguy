extends SceneTree

# Films the looping picture on each upgrade card: the real game, played by a
# script, on an empty white floor. The raiders are plain grey models, so the
# only colour in the shot is the car and what the upgrade does. Use
# tools/record_upgrades.sh, which turns the frames into art/upgrades/<id>.ogv.
#
#   ... -s res://tools/record_upgrades.gd -- [draft] <frame folder> [id ...]
#
# Needs a real renderer (Forward+, for soft shadows), so not --headless, and
# --fixed-fps 24. `draft`, as the first argument, films a few small stills of each clip.
#
# A clip in CLIPS is a small scene:
#   levels    what is fitted                 speed   starting speed, m/s
#   keys      [[from, to, "WASD_EX"], ...]   heat    1 = tyres already smoking
#   foes      [[kind, bearing, metres, health], ...] when it starts
#   refill    [kinds, count, metres, health, bearing]: keeps that many raiders
#             coming; the last two may be left out (1, from anywhere)
#   scrap     [[ahead, right], ...] metres   crates  the same, for repair crates
#   lead      seconds played before filming  slow    time scale
#   wide      metres across the picture      pitch, yaw   where it is seen from
#   seed      picks another run of luck
#   fire      true where flames are the point; elsewhere they are grey like all else
#   shift     [ahead, right] metres to move the middle of the picture by
#   cross     metres of picture the car drives across; 0 = the camera keeps up
#   still     true for a camera that stays put
#   hurt      share of the hull left at the start, and nothing mends it but the clip

const SIZE := Vector2i(960, 640)
const FPS := 24
const SECONDS := 3.5
const FADE_FRAMES := 7
const OPENING := FADE_FRAMES + 1 # the file starts here in the loop, where the picture is whole
const STEP := 1.0 / 90.0
const LENS := 20.0 # degrees; a long lens from far off keeps the lines quiet
const KEYS := {"W": KEY_W, "A": KEY_A, "S": KEY_S, "D": KEY_D, "_": KEY_SPACE, "E": KEY_E, "X": KEY_X}

const CIRCLE := [[0.0, 99.0, "WD"]]
const DRIFT := [[0.0, 99.0, "WD_"]]
const AHEAD := [[0.0, 99.0, "W"]]
const WEAVE := [
	[0.0, 99.0, "W"], [0.0, 0.35, "D"], [0.35, 1.05, "A"], [1.05, 1.75, "D"], [1.75, 2.45, "A"],
	[2.45, 3.15, "D"], [3.15, 3.85, "A"], [3.85, 4.55, "D"],
]
const RING := [["buggy", 40, 15, 1.0], ["buggy", 165, 16, 1.0], ["buggy", -85, 17, 1.0]]
const CHASERS := [["buggy", 172, 13, 1.0], ["buggy", 190, 17, 1.0], ["buggy", 178, 22, 1.0]]
const COAST := [] # rolls to a stop
const PURSUIT := [["buggy", 180, 16, 0.6], ["buggy", 170, 20, 0.6], ["buggy", 188, 23, 0.6], ["buggy", 178, 29, 0.6]]

const CLIPS := {
	"engine": {"levels": {"engine": 5}, "keys": AHEAD, "foes": [["buggy", 90, 5, 1.0], ["buggy", -90, 5, 1.0]], "lead": 0.1, "cross": 17.0, "wide": 30.0, "yaw": 60.0, "pitch": 24.0, "slow": 0.7},
	"gearing": {"levels": {"gearing": 5}, "speed": 44.0, "keys": AHEAD, "foes": [["interceptor", 14, 16, 1.0], ["interceptor", -9, 34, 1.0], ["interceptor", 6, 54, 1.0]], "lead": 0.05, "cross": 22.0, "wide": 36.0, "yaw": 60.0, "pitch": 26.0, "slow": 0.35},
	"steering": {"levels": {"steering": 5}, "speed": 17.0, "keys": WEAVE, "foes": [["truck", 3, 20, 9.0], ["truck", -2, 42, 9.0]], "lead": 0.2, "cross": 8.0, "wide": 34.0, "yaw": 50.0, "pitch": 42.0, "slow": 0.7},
	"armor": {"levels": {"armor": 5}, "keys": COAST, "foes": [["buggy", 50, 17, 1.0], ["buggy", -70, 23, 1.0], ["buggy", 170, 28, 1.0]], "lead": 0.3, "wide": 24.0, "yaw": 35.0, "pitch": 30.0, "slow": 0.55},
	"magnet": {"levels": {"magnet": 4}, "speed": 9.0, "keys": AHEAD, "scrap": "ring", "lead": 0.0, "cross": 8.0, "wide": 40.0, "yaw": 35.0, "pitch": 46.0, "slow": 0.4},
	"sifter": {"levels": {"sifter": 4}, "speed": 15.0, "keys": AHEAD, "scrap": "line", "lead": 0.0, "cross": 10.0, "wide": 28.0, "yaw": 58.0, "pitch": 28.0, "slow": 0.6},
	"overdrive": {"fire": true, "levels": {"overdrive": 2}, "speed": 17.0, "keys": [[0.0, 99.0, "W"], [0.45, 0.55, "E"]], "foes": [["buggy", 172, 6, 1.0], ["buggy", 186, 9, 1.0]], "lead": 0.35, "cross": 6.0, "shift": [-6.0, 0.0], "wide": 38.0, "yaw": 60.0, "pitch": 26.0, "slow": 0.4},

	"rich": {"levels": {"rich": 5}, "speed": 15.0, "heat": 1.0, "keys": DRIFT, "foes": RING, "lead": 1.6, "wide": 46.0, "slow": 0.6},
	"fan": {"levels": {"fan": 5, "rich": 1}, "speed": 18.0, "heat": 1.0, "keys": [[0.0, 99.0, "WD"], [0.0, 1.2, "_"]], "foes": CHASERS, "lead": 0.8, "wide": 48.0, "shift": [-3.0, -5.0], "slow": 0.6},
	"linger": {"levels": {"linger": 4}, "speed": 20.0, "heat": 1.0, "keys": [[0.0, 99.0, "W"], [0.0, 1.0, "D_"], [1.2, 2.4, "A_"]], "lead": 0.8, "wide": 54.0, "shift": [-4.0, 0.0], "slow": 0.8},

	"ember": {"fire": true, "levels": {"ember": 3, "rich": 1}, "speed": 15.0, "heat": 1.0, "keys": DRIFT, "foes": [["buggy", 40, 15, 0.45], ["buggy", 165, 16, 0.45], ["buggy", -85, 17, 0.45]], "refill": [["buggy"], 4, 20.0], "lead": 1.4, "wide": 46.0, "slow": 0.6},
	"toxic": {"levels": {"toxic": 3, "rich": 1}, "speed": 15.0, "heat": 1.0, "keys": DRIFT, "foes": [["buggy", 40, 15, 0.7], ["buggy", 165, 16, 0.7], ["buggy", -85, 17, 0.7]], "refill": [["buggy"], 4, 20.0], "lead": 1.4, "wide": 46.0, "slow": 0.6},
	"static": {"levels": {"static": 3}, "speed": 14.0, "heat": 0.7, "keys": [[0.0, 99.0, "WD"], [0.0, 1.5, "_"]], "foes": [["buggy", 40, 11, 6.0], ["buggy", 165, 12, 6.0], ["buggy", -85, 12, 6.0]], "refill": [["buggy"], 5, 15.0, 6.0], "seed": 38, "lead": 1.2, "wide": 42.0, "slow": 0.6},
	"coolant": {"levels": {"coolant": 3, "rich": 1}, "speed": 15.0, "heat": 1.0, "keys": [[0.0, 99.0, "WD"], [0.0, 2.2, "_"]], "foes": [["buggy", 40, 15, 3.0], ["buggy", 165, 16, 3.0], ["buggy", -85, 17, 3.0]], "refill": [["buggy"], 4, 20.0], "lead": 1.4, "wide": 46.0, "slow": 0.6},

	"hotloads": {"fire": true, "levels": {"rockets": 5, "hotloads": 5}, "speed": 12.0, "keys": CIRCLE, "foes": [["truck", 20, 22, 0.3], ["truck", 60, 26, 0.3]], "lead": 0.2, "wide": 40.0, "slow": 0.5},
	"beltfeed": {"fire": true, "levels": {"rockets": 3, "beltfeed": 5}, "speed": 10.0, "keys": CIRCLE, "foes": [["truck", 40, 24, 9.0]], "still": true, "lead": 0.2, "wide": 46.0, "shift": [8.0, -2.0], "slow": 1.0},
	"overbore": {"fire": true, "levels": {"grenades": 6, "overbore": 5}, "speed": 11.0, "keys": AHEAD, "foes": PURSUIT, "refill": [["buggy"], 4, 30.0, 0.6, 180], "seed": 33, "lead": 0.5, "wide": 45.0, "shift": [-15.0, 0.0], "yaw": 62.0, "pitch": 34.0, "slow": 0.7},
	"dynamo": {"levels": {"gun": 6, "dynamo": 5}, "speed": 15.0, "heat": 0.6, "keys": DRIFT, "foes": RING, "lead": 0.6, "wide": 46.0, "slow": 0.6},
	"salvo": {"fire": true, "levels": {"saws": 6, "rockets": 6, "salvo": 2}, "speed": 12.0, "keys": CIRCLE, "foes": [["truck", 40, 22, 2.0], ["truck", 90, 24, 2.0]], "lead": 0.2, "wide": 40.0, "slow": 0.5},

	"gun": {"levels": {"gun": 6}, "speed": 12.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 3, 20.0], "lead": 0.5, "wide": 34.0, "slow": 0.6},
	"ram": {"levels": {"ram": 6}, "speed": 27.0, "keys": AHEAD, "foes": [["buggy", 0, 17, 0.4], ["buggy", 5, 24, 0.4], ["buggy", -4, 30, 0.4], ["buggy", 1, 38, 0.4]], "seed": 18, "lead": 0.1, "cross": 12.0, "wide": 28.0, "yaw": 55.0, "pitch": 26.0, "slow": 0.35},
	"mines": {"fire": true, "levels": {"mines": 6}, "speed": 13.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 4, 24.0], "seed": 20, "lead": 1.4, "wide": 42.0, "shift": [-3.0, 0.0], "slow": 0.6},
	"grenades": {"fire": true, "levels": {"grenades": 6}, "speed": 11.0, "keys": AHEAD, "foes": PURSUIT, "refill": [["buggy"], 4, 30.0, 0.6, 180], "seed": 58, "lead": 0.5, "wide": 45.0, "shift": [-15.0, 0.0], "yaw": 62.0, "pitch": 34.0, "slow": 0.7},
	"net": {"levels": {"net": 6}, "speed": 9.0, "keys": CIRCLE, "foes": [["buggy", 172, 20, 3], ["buggy", 186, 21, 3.9000000000000004], ["buggy", 180, 25, 4.800000000000001]], "lead": 0.3, "still": true, "wide": 44.0, "shift": [-12.0, 2.0], "slow": 0.7},
	"oil": {"levels": {"oil": 6}, "speed": 15.0, "keys": [[0.0, 99.0, "W"], [0.0, 1.4, "D"], [1.6, 3.0, "A"]], "foes": CHASERS, "lead": 0.8, "shift": [-7.0, 0.0], "wide": 40.0, "slow": 0.7},
	"flamethrower": {"fire": true, "levels": {"flamethrower": 6}, "speed": 11.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 3, 20.0], "lead": 0.4, "wide": 34.0, "slow": 0.6},
	"saws": {"levels": {"saws": 6}, "speed": 10.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 3, 20.0], "lead": 0.6, "wide": 28.0, "slow": 0.6},
	"coil": {"levels": {"coil": 6}, "speed": 12.0, "keys": CIRCLE, "foes": [["buggy", 40, 11, 4.0], ["buggy", 165, 12, 4.0], ["buggy", -85, 12, 4.0]], "refill": [["buggy"], 5, 15.0, 4.0], "lead": 0.8, "wide": 36.0, "slow": 0.5},
	"rockets": {"fire": true, "levels": {"rockets": 5}, "speed": 12.0, "keys": CIRCLE, "foes": [["buggy", 20, 22, 1.0], ["buggy", 60, 26, 1.0], ["buggy", -50, 26, 1.0]], "lead": 0.2, "wide": 40.0, "slow": 0.55},

	"evo_gun": {"levels": {"gun": 6, "beltfeed": 1, "evo_gun": 1}, "speed": 12.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 3, 22.0], "lead": 0.5, "wide": 38.0, "slow": 0.55},
	"evo_ram": {"fire": true, "levels": {"ram": 6, "armor": 1, "evo_ram": 1}, "speed": 22.0, "keys": AHEAD, "foes": [["buggy", 0, 24, 1.0], ["buggy", 12, 26, 1.0], ["buggy", -10, 28, 1.0], ["buggy", 0, 44, 1.0], ["buggy", 8, 46, 1.0]], "lead": 0.2, "cross": 10.0, "wide": 32.0, "yaw": 50.0, "pitch": 34.0, "slow": 0.45},
	"evo_mines": {"fire": true, "levels": {"mines": 6, "magnet": 1, "evo_mines": 1}, "speed": 13.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 4, 22.0], "lead": 1.4, "wide": 38.0, "slow": 0.6},
	"evo_grenades": {"fire": true, "levels": {"grenades": 6, "overbore": 1, "evo_grenades": 1}, "speed": 11.0, "keys": AHEAD, "foes": PURSUIT, "refill": [["buggy"], 4, 30.0, 0.6, 180], "seed": 27, "lead": 0.5, "wide": 45.0, "shift": [-15.0, 0.0], "yaw": 62.0, "pitch": 34.0, "slow": 0.7},
	"evo_net": {"levels": {"net": 6, "toxic": 1, "evo_net": 1}, "speed": 9.0, "keys": CIRCLE, "foes": [["buggy", 172, 20, 0.6], ["buggy", 186, 21, 0.78], ["buggy", 180, 25, 0.96]], "lead": 0.3, "still": true, "wide": 44.0, "shift": [-12.0, 2.0], "slow": 0.7},
	"evo_oil": {"fire": true, "levels": {"oil": 6, "ember": 1, "evo_oil": 1}, "speed": 15.0, "keys": [[0.0, 99.0, "W"], [0.0, 1.4, "D"], [1.6, 3.0, "A"]], "foes": CHASERS, "lead": 0.8, "shift": [-7.0, 0.0], "wide": 42.0, "slow": 0.7},
	"evo_flamethrower": {"fire": true, "levels": {"flamethrower": 6, "rich": 1, "evo_flamethrower": 1}, "speed": 11.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 3, 22.0], "lead": 0.4, "wide": 40.0, "slow": 0.6},
	"evo_saws": {"levels": {"saws": 6, "steering": 1, "evo_saws": 1}, "speed": 10.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 4, 20.0], "lead": 0.6, "wide": 34.0, "slow": 0.6},
	"evo_coil": {"levels": {"coil": 6, "static": 1, "rich": 2, "evo_coil": 1}, "speed": 15.0, "heat": 1.0, "keys": DRIFT, "foes": [["buggy", 40, 11, 4.0], ["buggy", 165, 12, 4.0], ["buggy", -85, 12, 4.0]], "refill": [["buggy"], 3, 16.0, 4.0], "lead": 1.4, "wide": 46.0, "slow": 0.5},
	"evo_rockets": {"fire": true, "levels": {"rockets": 6, "hotloads": 1, "evo_rockets": 1}, "speed": 12.0, "keys": CIRCLE, "foes": [["truck", 10, 22, 2.0], ["truck", 60, 26, 2.0], ["truck", -60, 24, 2.0]], "lead": 0.2, "wide": 42.0, "slow": 0.45},

	"patch": {"levels": {}, "speed": 11.0, "keys": AHEAD, "crates": [[27.0, 0.0]], "hurt": 0.15, "lead": 0.0, "cross": 10.0, "wide": 24.0, "yaw": 55.0, "pitch": 30.0, "slow": 0.6},
	"overtune": {"levels": {"gun": 6, "coil": 6, "saws": 6, "overtune": 9}, "speed": 12.0, "keys": CIRCLE, "foes": RING, "refill": [["buggy"], 4, 20.0], "lead": 0.5, "wide": 38.0, "slow": 0.5},
}


# A desert with nothing standing on it.
class BareWorld:
	extends World
	var ground: ShaderMaterial

	func _create_ground(cx: int, cz: int) -> MeshInstance3D:
		var node := super(cx, cz)
		node.material_override = ground
		return node

	func _place_depot(_chunk: ChunkData, _x: float, _z: float) -> void:
		pass

	func _place_drift_gate(_chunk: ChunkData, _x: float, _z: float) -> void:
		pass

	func _place_outpost(_chunk: ChunkData, _x: float, _z: float, _facing: float, _rng: SimMath.SeededRng) -> bool:
		return false

	func _place_chunk_scraps(_chunk: ChunkData, _ox: float, _oz: float, _has: bool, _x: float, _z: float, _facing: float, _features: Array[Dictionary], _rng: SimMath.SeededRng) -> void:
		pass

	func _place_stack(_chunk: ChunkData, _parts: Array, _footprint: float, _x: float, _z: float, _yaw: float, _rng: SimMath.SeededRng) -> bool:
		return false

	func _place(_chunk: ChunkData, _name: String, _x: float, _z: float, _yaw: float, _rng: SimMath.SeededRng, _is_stack: bool = false, _scale: float = 1.0, _y: float = 0.0, _group: Array = [], _fixed: float = 0.0) -> bool:
		return false


# Raiders come only from the clip.
class QuietSpawner:
	extends EnemySystem.Spawner

	func update(_dt: float, _time: float, _car: CarBody, _enemies: EnemySystem) -> void:
		pass


var _main: Node
var _out := ""
var _draft := false
var _floor := ShaderMaterial.new()
var _clay := ShaderMaterial.new()
var _fade := ShaderMaterial.new()
var _now := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	_draft = args[0] == "draft"
	if _draft:
		args.pop_front()
	_out = args.pop_front()
	root.size = SIZE / 2 if _draft else SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	Input.emulate_touch_from_mouse = false
	_build_set()
	for i in 6: # the title screen compiles its shaders first
		await process_frame
	_main.set_process(false)
	for id: String in args if not args.is_empty() else CLIPS.keys():
		await _film(id)
	quit()


func _build_set() -> void:
	_main = preload("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_floor.shader = preload("res://tools/recording/floor.gdshader")
	_clay.shader = preload("res://tools/recording/clay.gdshader")
	_fade.shader = preload("res://tools/recording/fade.gdshader")

	# The HUD is still updated by the game, but draws somewhere nobody looks.
	var elsewhere := SubViewport.new()
	root.add_child(elsewhere)
	_main._hud.process_mode = Node.PROCESS_MODE_DISABLED
	for layer: Node in _main._hud.find_children("*", "CanvasLayer", true, false) + [_main._hud]:
		if layer is CanvasLayer:
			layer.custom_viewport = elsewhere

	var bare := BareWorld.new()
	bare.ground = _floor
	var old: World = _main._world
	_main.add_child(bare)
	bare.setup(old._material)
	_main._world = bare
	old.queue_free()
	_main._rails.visible = false
	_main._spawner = QuietSpawner.new()

	_paint_grey(_main._enemies._batch_nodes)
	_paint_grey(_main._enemies._wreck_batch_nodes)
	_paint_grey([_main._enemies._riders.node, _main._enemies._legs.node, _main._enemies._arms.node])
	for kind: String in _main._enemies.specs:
		_main._enemies.specs[kind].scrap = 0.0

	var env: Environment = _main._env
	env.background_color = Color.WHITE
	env.fog_enabled = false
	env.glow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_color = Color(0.93, 0.95, 1.0)
	env.ambient_light_energy = 0.75
	var sun: DirectionalLight3D = _main._sun
	sun.light_color = Color(1.0, 0.98, 0.95)
	sun.light_energy = 0.75
	sun.light_angular_distance = 2.5
	sun.directional_shadow_max_distance = 260.0
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)

	var smoke: SmokeSystem = _main._smoke
	smoke._look_colors[SmokeSystem.PUFF_SOOT] = Color(0.84, 0.84, 0.87)
	smoke._look_colors[SmokeSystem.PUFF_DUST] = Color(0.93, 0.93, 0.95)
	for mmi: MultiMeshInstance3D in [smoke._dense_mmi, smoke._dust_mmi]:
		mmi.material_override.set_shader_parameter("fog_range", Vector2(9000.0, 10000.0))
	smoke._dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke._dense_mat.set_shader_parameter("rim_color", Color.WHITE)
	smoke._dense_mat.set_shader_parameter("shade_tint", Vector3(0.80, 0.80, 0.86))
	var bolts: BaseMaterial3D = _main._combat._bolt_batch.node.material_override.duplicate()
	bolts.no_depth_test = true # lightning inside a cloud lights it up; this lets it be seen
	bolts.render_priority = 10
	_main._combat._bolt_batch.node.material_override = bolts
	_main._car_model._material.next_pass.set_shader_parameter("veil_color", Color(0.93, 0.45, 0.32, 0.45))
	_main._tracks._mat.set_shader_parameter("mark_color", Color(0.55, 0.56, 0.60, 0.42))
	_main._enemy_tracks._mat.set_shader_parameter("mark_color", Color(0.55, 0.56, 0.60, 0.20))

	var layer := CanvasLayer.new()
	layer.layer = 120
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.material = _fade
	layer.add_child(veil)
	root.add_child(layer)


func _paint_grey(nodes: Array) -> void:
	for node: MultiMeshInstance3D in nodes:
		var veil := node.material_override.next_pass if not _main._enemies._wreck_batch_nodes.has(node) else null
		var own := _clay
		if veil != null: # keeps the raider showing faintly through smoke
			own = _clay.duplicate()
			own.next_pass = veil
		node.material_override = own


func _start(id: String) -> void:
	var clip: Dictionary = CLIPS[id]
	var luck := hash(id) + int(clip.get("seed", 0))
	seed(luck)
	_main._start_run()
	seed(luck)
	var levels: Dictionary = clip["levels"]
	for k: String in levels:
		_main._levels[k] = levels[k]
	var fire := bool(clip.get("fire", false))
	_main._smoke._look_colors[SmokeSystem.PUFF_FIRE] = Color(1.0, 0.60, 0.18) if fire else Color(0.76, 0.76, 0.79)
	_main._effects._blast_batch.node.layers = 1 if fire else 0
	_main._effects._ring_batch.node.layers = 1 if fire else 0
	_main._smoke.sync_mix_tables()
	var crates := 1 if clip.has("crates") else 0 # wrecks may drop one, and this is not about that
	for batch: SimMath.InstanceBatch in [_main._combat._repair_batch, _main._combat._repair_halo_batch, _main._combat._repair_beacon_batch]:
		batch.node.layers = crates
	_main._stats = Upgrades.derive_stats(_main._levels)
	Upgrades.apply_to_car(_main._car, _main._stats)
	_main._sync_car_attachments()
	_main._hp = _main._stats.max_hp * float(clip.get("hurt", 1.0))
	_main._next_crate = 1e9
	_main._nitro_tanks = 6
	var car: CarBody = _main._car
	car.vz = float(clip.get("speed", 0.0))
	var heat := float(clip.get("heat", 0.0))
	car.rear_tyre_temp = heat
	car._rear_bulk = heat * 0.9
	car._rear_soak = heat * 0.8
	for foe: Array in clip.get("foes", []):
		_spawn(foe[0], deg_to_rad(float(foe[1])), float(foe[2]), float(foe[3]))
	match clip.get("scrap", ""):
		"ring":
			for i in 26:
				var spot := Vector2.from_angle(float(i) * 2.4) * (4.0 + 4.0 * sqrt(float(i)))
				_main._combat.place_pickup("scrap", spot.x, spot.y + 12.0, 1.0)
		"line":
			for i in 12:
				_main._combat.place_pickup("scrap", 0.0, 9.0 + 3.0 * float(i), 1.0)
	for spot: Array in clip.get("crates", []):
		_main._combat.place_pickup("repair", float(spot[1]), float(spot[0]), 35.0)
	_now = 0.0


func _spawn(kind: String, bearing: float, metres: float, health: float) -> void:
	var car: CarBody = _main._car
	var a := car.heading + bearing
	# Everyone keeps driving the way that brings them to the car.
	_main._enemies.spawn(kind, car.x + sin(a) * metres, car.z + cos(a) * metres, health, a + PI)


func _press(clip: Dictionary) -> void:
	var down := ""
	for span: Array in clip["keys"]:
		if _now >= float(span[0]) and _now < float(span[1]):
			down += String(span[2])
	for letter: String in KEYS:
		var held := down.contains(letter)
		if Input.is_key_pressed(KEYS[letter]) != held:
			var event := InputEventKey.new()
			event.keycode = KEYS[letter]
			event.physical_keycode = KEYS[letter]
			event.pressed = held
			Input.parse_input_event(event)
	Input.flush_buffered_events()


func _play(clip: Dictionary, seconds: float) -> void:
	var steps := maxi(1, ceili(seconds / STEP))
	var dt := seconds / float(steps)
	for i in steps:
		_now += dt
		_press(clip)
		if clip.has("refill"):
			var refill: Array = clip["refill"]
			while _main._enemies.active.size() < int(refill[1]):
				var from := deg_to_rad(float(refill[4]) + randf_range(-14.0, 14.0)) if refill.size() > 4 else randf() * TAU
				_spawn(refill[0][randi() % refill[0].size()], from, float(refill[2]) * randf_range(0.9, 1.3), float(refill[3]) if refill.size() > 3 else 1.0)
		if not clip.has("hurt"):
			_main._hp = _main._stats.max_hp
		_main._scrap = 0.0
		_main._clock += dt
		_main._simulate(dt)
		_main._gibs.clear() # or they trail smoke behind them, seen or not


# Where the car goes while the camera is running, as two points: the middle of
# the first half of its path and of the second. The camera glides evenly along
# the line through them and never chases anything.
func _rehearse(id: String, frames: int) -> PackedVector2Array:
	var clip: Dictionary = CLIPS[id]
	_start(id)
	_play(clip, float(clip.get("lead", 0.5)))
	var halves := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	for frame in frames:
		_play(clip, float(clip.get("slow", 1.0)) / FPS)
		halves[0 if frame * 2 < frames else 1] += Vector2(_main._car.x, _main._car.z) / (frames * 0.5)
	return halves


func _place_camera(clip: Dictionary, path: PackedVector2Array, share: float) -> void:
	var shift: Array = clip.get("shift", [0.0, 0.0])
	var along := 0.5 if clip.has("still") else (share - 0.25) * 2.0
	var spot := path[0].lerp(path[1], along) + Vector2(float(shift[1]), float(shift[0]))
	spot -= (path[1] - path[0]).normalized() * float(clip.get("cross", 0.0)) * (share - 0.5)
	var look := Vector3(spot.x, DesertTerrain.ground_height(spot.x, spot.y) + 0.6, -spot.y)
	var a := deg_to_rad(float(clip.get("yaw", 30.0)) + 5.0 * (share - 0.5))
	var pitch := deg_to_rad(float(clip.get("pitch", 40.0)))
	var across := tan(deg_to_rad(LENS * 0.5)) * float(SIZE.x) / float(SIZE.y)
	var metres := float(clip["wide"]) * 0.5 / across
	var camera: Camera3D = _main._camera
	camera.fov = LENS
	camera.position = look + Vector3(-sin(a) * cos(pitch), sin(pitch), cos(a) * cos(pitch)) * metres
	camera.look_at(look, Vector3.UP)
	SimMath.update_view(camera)
	_main._enemies.render_all(_main._clock)
	_main._combat.render_all(_main._clock)


func _film(id: String) -> void:
	var clip: Dictionary = CLIPS[id]
	var folder := "%s/%s" % [_out, id]
	DirAccess.make_dir_recursive_absolute(folder)
	var frames := roundi(SECONDS * FPS)
	# A little different for each, so that a row of cards never fades as one.
	var opening := OPENING + 4 * (CLIPS.keys().find(id) % 5)
	RenderingServer.render_loop_enabled = false
	var path := _rehearse(id, frames)
	_start(id)
	_play(clip, float(clip.get("lead", 0.5)))
	for frame in frames:
		_play(clip, float(clip.get("slow", 1.0)) / FPS)
		_place_camera(clip, path, float(frame) / frames)
		var edge := minf(frame + 1, frames - frame)
		_fade.set_shader_parameter("gone", 1.0 - smoothstep(0.0, 1.0, edge / FADE_FRAMES))
		if _draft and frame % 14 != 7:
			await process_frame
			continue
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%04d.png" % [folder, posmod(frame - opening, frames)])
		RenderingServer.render_loop_enabled = not _draft
	print("filmed ", id, " kills ", _main._kills)
