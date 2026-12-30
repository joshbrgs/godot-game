class_name HandTools
extends RefCounted
## Tools made in Blender: art/blender/*.blend, exported to art/models/tools/*.glb. See tools/blender/export.py.
##
## In first person they are shown the way they come. For the hands of workers they are turned into what
## shaders/model.gdshader wants, see [ModelKit], so that they swing along with the arm.

const AXE := &"axe"
const PICK := &"pick"
const FILES: Dictionary[StringName, PackedScene] = {
	AXE: preload("res://art/models/tools/axe.glb"),
	PICK: preload("res://art/models/tools/pick.glb"),
}
## Where the fist of a worker is, and how much larger than in front of one's eyes tools are there.
const FIST := Vector3(0.33, 0.95, -0.45)
const LARGER := 1.35
## The arm of a worker, as in tools/build_models.gd.
const SHOULDER := 1.15
const REACH := 1.8

static var _in_hand: Dictionary[StringName, ArrayMesh] = {}


static func for_work(kind: Account.Kind) -> StringName:
	return AXE if kind == Account.Kind.WOOD else PICK


## For [method Squad.hold], in the colours of its materials.
static func in_hand(tool: StringName) -> ArrayMesh:
	if not _in_hand.has(tool):
		_in_hand[tool] = _build(tool)
	return _in_hand[tool]


## Which tool that is, of those made by [method in_hand], or empty.
static func named(mesh: Mesh) -> StringName:
	for tool in _in_hand:
		if _in_hand[tool] == mesh:
			return tool
	return &""


static func _build(tool: StringName) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var scene: Node3D = FILES[tool].instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var place := Transform3D(Basis.from_scale(Vector3.ONE * LARGER), FIST) * _within(node, scene)
		for surface in node.mesh.get_surface_count():
			var material := node.get_active_material(surface) as BaseMaterial3D
			var color := material.albedo_color if material else Color.GRAY
			var given := node.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = given[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = given[Mesh.ARRAY_NORMAL]
			var colors := PackedColorArray()
			var parts := PackedVector2Array()
			var swings := PackedVector2Array()
			colors.resize(points.size())
			colors.fill(Color(color, 1.0))
			parts.resize(points.size())
			parts.fill(Vector2(ModelKit.Part.ARM, SHOULDER))
			swings.resize(points.size())
			swings.fill(Vector2(0.0, REACH))
			var upright := place.basis.inverse().transposed()
			for i in normals.size():
				normals[i] = (upright * normals[i]).normalized()
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = place * points
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_TEX_UV] = parts
			arrays[Mesh.ARRAY_TEX_UV2] = swings
			arrays[Mesh.ARRAY_INDEX] = given[Mesh.ARRAY_INDEX]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	scene.free()
	return mesh


## Where a part is in the whole scene. The scene isn't in the tree, so it can't say so itself.
static func _within(node: Node3D, scene: Node3D) -> Transform3D:
	var place := Transform3D.IDENTITY
	while node != scene:
		place = node.transform * place
		node = node.get_parent()
	return place
