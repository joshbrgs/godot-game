class_name SpellEffects
extends Node3D
## Shows where spells land: a ring that spreads and fades. Only for looks.

const TIME := 0.7

var _game: Match
var _ring := TorusMesh.new()


func setup(game: Match) -> void:
	_game = game
	_ring.inner_radius = 0.86
	_ring.outer_radius = 1.0
	_ring.rings = 40
	_ring.ring_segments = 4
	game.combat.spell_cast.connect(_show)


func _show(ability: Ability, at: Vector3) -> void:
	if not _game.fog.can_see(Match.LOCAL_PLAYER, at):
		return
	var ring := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = ability.color
	ring.mesh = _ring
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(ring)
	ring.global_position = at + Vector3.UP * 0.4
	ring.scale = Vector3.ONE * 0.3
	var radius := maxf(ability.radius, 1.5)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(radius, 1.5, radius), TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "albedo_color:a", 0.0, TIME)
	tween.chain().tween_callback(ring.queue_free)
