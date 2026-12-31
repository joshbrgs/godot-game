extends SceneTree
## Writes the mannequin's head, in the frame of the parts of
## tools/build_people.gd (the Head bone, the face towards -z), as JSON for art/blender/hair.py to fit hair to:
##   godot --headless --path . -s res://tools/export_head.gd -- <file.json>

const RIG := "res://art/people/animations/ual/UAL1_Standard.glb"
const CAP := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


func _init() -> void:
	var root: Node = (load(RIG) as PackedScene).instantiate()
	var body: MeshInstance3D
	for found: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if found.skin:
			body = found
			break
	var arrays := body.mesh.surface_get_arrays(0)
	var head := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == "Head":
			head = i
	var into := CAP.affine_inverse() * body.skin.get_bind_pose(head)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / points.size()
	var on_head := PackedByteArray()
	on_head.resize(points.size())
	for i in points.size():
		var share := 0.0
		for k in per:
			if bones[i * per + k] == head:
				share += weights[i * per + k]
		on_head[i] = int(share > 0.5)
	var out_points: Array = []
	for p in points:
		var q := into * p
		out_points.append([q.x, q.y, q.z])
	var tris: Array = []
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for t in range(0, indices.size(), 3):
		if on_head[indices[t]] or on_head[indices[t + 1]] or on_head[indices[t + 2]]:
			tris.append_array([indices[t], indices[t + 1], indices[t + 2]])
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"points": out_points, "triangles": tris}))
	print("head: %d triangles" % (tris.size() / 3))
	root.free()
	quit()
