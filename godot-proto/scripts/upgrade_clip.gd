class_name UpgradeClip
extends Control

# The moving picture of one upgrade: a loop recorded from the game itself by
# tools/record_upgrades.sh, on white. It fades to white at both ends, so the
# loop has no cut and white can stand in until the first frame is there.

const FOLDER := "res://art/upgrades/"
const STAGGER := 0.7 # seconds between neighbours, so a row never fades as one
const SPREAD := 5

static var _turn := 0

var _player := VideoStreamPlayer.new()
var _wait := 0.0


static func path_of(id: String) -> String:
	return "%s%s.ogv" % [FOLDER, id]


func setup(id: String) -> void:
	_player.stream = load(path_of(id))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wait = STAGGER * float(_turn % SPREAD)
	_turn += 1
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.expand = true
	_player.loop = true
	_player.volume = 0.0
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player.material = ShaderMaterial.new()
	_player.material.shader = preload("res://shaders/upgrade_clip.gdshader")
	add_child(_player)
	resized.connect(func() -> void: _player.material.set_shader_parameter("size", size))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_player.play()
		set_process(false)


func _draw() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color.WHITE
	paper.set_corner_radius_all(6)
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
