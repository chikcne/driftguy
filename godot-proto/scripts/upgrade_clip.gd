class_name UpgradeClip
extends Control

# The moving picture of one upgrade: a loop recorded from the game itself by
# tools/record_upgrades.sh, on painted sand. The file opens in the middle of the action
# (the fade that hides the cut comes later in it), so the picture is there on the
# frame the card is.

const FOLDER := "res://art/upgrades/"
const RECORDED_SAND := Color(0.957, 0.769, 0.604)

var _player := VideoStreamPlayer.new()


static func tier_path_of(id: String, tier: int = 1) -> String:
	if tier > 1:
		return "%s%s_t%d.ogv" % [FOLDER, id, tier]
	return "%s%s.ogv" % [FOLDER, id]


static func path_of(id: String, tier: int = 1) -> String:
	if tier > 1:
		var tiered := tier_path_of(id, tier)
		if ResourceLoader.exists(tiered):
			return tiered
	return "%s%s.ogv" % [FOLDER, id]


func setup(id: String, tier: int = 1) -> void:
	_player.stream = load(path_of(id, tier))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.expand = true
	_player.loop = true
	_player.volume = 0.0
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player.material = ShaderMaterial.new()
	_player.material.shader = preload("res://shaders/upgrade_clip.gdshader")
	add_child(_player)
	resized.connect(func() -> void: _player.material.set_shader_parameter("size", size))


func _ready() -> void:
	_player.play()


func _draw() -> void:
	var sand := StyleBoxFlat.new()
	sand.bg_color = RECORDED_SAND
	sand.set_corner_radius_all(6)
	HudLook.ink_outline(sand)
	draw_style_box(sand, Rect2(Vector2.ZERO, size))
