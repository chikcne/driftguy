class_name RaiderCoats
extends Node3D

# What a coloured smoke has left on each raider, worn where the player can see
# it: a raider keeps the smoke's colour for as long as the effect is on it.
#
#   ember    red clumps, throbbing: it will blow up if it dies now
#   toxic    green clumps: it is still losing health
#   static   violet flecks jumping about it, more of them as the jolt nears
#   coolant  ice climbing up it; closed over the top, it is frozen and brittle

const MAX_CLUMPS := 700
const MAX_ICE := 120
const FREEZE_BUILDUP := 1.4 # COOLANT_SEIZE_BUILDUP in enemies_fast.cpp
const MIN_ICE := 0.12

# Where clumps sit: [across, along] as shares of the half width and half
# length, then the size as a share of the height.
const CLUMPS := [
	[-0.70, 0.55, 0.34], [0.70, 0.10, 0.38], [-0.40, -0.65, 0.36], [0.45, 0.85, 0.28], [0.05, -0.15, 0.30],
]

var _clumps: SimMath.InstanceBatch
var _ice: SimMath.InstanceBatch
var _packer: FastEnemySystem


func setup(fast: FastEnemySystem = null) -> void:
	if fast != null and fast.has_method("pack_raider_coats"):
		_packer = fast
	var clump_mat := StandardMaterial3D.new()
	clump_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	clump_mat.vertex_color_use_as_albedo = true
	clump_mat.vertex_color_is_srgb = true
	clump_mat.disable_fog = true
	# Drawn after the see-through silhouettes, which would grey them out.
	clump_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clump_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	clump_mat.render_priority = 3
	var clump := SphereMesh.new()
	clump.radius = 1.0
	clump.height = 2.0
	clump.radial_segments = 7
	clump.rings = 3
	_clumps = SimMath.InstanceBatch.new(self, clump, clump_mat, MAX_CLUMPS, true, false, "CoatClumps")

	var ice_mat := StandardMaterial3D.new()
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.albedo_color = Color(0.70, 0.94, 1.0, 0.62)
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.30, 0.55, 0.66)
	ice_mat.roughness = 0.15
	_ice = SimMath.InstanceBatch.new(self, BoxMesh.new(), ice_mat, MAX_ICE, false, false, "CoatIce")


func render(enemies: Array, time_s: float) -> void:
	if _packer != null:
		# Native packing sets the visible instance counts directly on the RIDs.
		_clumps.node.visible = true
		_ice.node.visible = true
		_packer.call("pack_raider_coats", _clumps.multimesh.get_rid(), _ice.multimesh.get_rid(), time_s,
			_color(SmokeMixtures.BIT_EMBER), _color(SmokeMixtures.BIT_TOXIC), _color(SmokeMixtures.BIT_STATIC), FREEZE_BUILDUP, MIN_ICE)
		return
	_clumps.begin()
	_ice.begin()
	var tick := int(time_s * 16.0)
	for i in enemies.size():
		var e: EnemySystem.Enemy = enemies[i]
		var ember := e.ember_timer > 0.0
		var toxic := e.toxic_timer > 0.0
		var charge := e.static_charge
		var ice := 1.0 if e.seize_timer > 0.0 else e.chill_buildup / FREEZE_BUILDUP
		if not (ember or toxic or charge > 0.0 or ice > MIN_ICE):
			continue
		if not SimMath.in_view(e.x, e.z, 6.0):
			continue
		var spec := e.spec
		var ground := DesertTerrain.ground_height(e.x, e.z)
		var fx := sin(e.heading)
		var fz := cos(e.heading)
		if ember or toxic:
			var throb := 1.0 + 0.22 * sin(time_s * 9.0 + float(i))
			for c in CLUMPS.size():
				# Both at once share the clumps out between them.
				var red := ember and (not toxic or c % 2 == 0)
				var across: float = CLUMPS[c][0] * spec.half_width
				var along: float = CLUMPS[c][1] * spec.half_length
				var r: float = CLUMPS[c][2] * minf(spec.height, 2.4) * (throb if red else 1.0)
				_clumps.push(
					e.x + fx * along + fz * across, ground + spec.height * 0.92, e.z + fz * along - fx * across,
					e.heading, 0.0, 0.0, r, r * 0.7, r,
				)
				_clumps.tint(_color(SmokeMixtures.BIT_EMBER if red else SmokeMixtures.BIT_TOXIC))
		for f in ceili(charge * 5.0):
			var roll := SimMath.hash2(tick + f * 13, i)
			var turn := roll * TAU
			var out := 1.0 + 0.4 * SimMath.hash2(f, tick)
			_clumps.push(
				e.x + sin(turn) * spec.half_width * out, ground + spec.height * (0.5 + 0.7 * fposmod(roll * 7.0, 1.0)),
				e.z + cos(turn) * spec.half_length * out, turn, roll * 3.0, 0.0, 0.12, 0.12, 0.75,
			)
			_clumps.tint(Color.WHITE if f % 2 else _color(SmokeMixtures.BIT_STATIC))
		if ice > MIN_ICE:
			var tall := spec.height * 1.25 * minf(ice, 1.0)
			_ice.push(
				e.x, ground + tall * 0.5, e.z, e.heading, 0.0, 0.0,
				spec.half_width * 2.5, tall, spec.half_length * 2.3,
			)
	_clumps.commit()
	_ice.commit()


static func _color(bit: int) -> Color:
	return SmokeMixtures.by_mask(bit).color
