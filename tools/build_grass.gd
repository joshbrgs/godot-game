extends SceneTree
## Makes the grass of [Undergrowth]: a few broad blades to a clump, and fewer, broader ones for further away. Run with
##   godot --headless --path . -s res://tools/build_grass.gd

var _random := RandomNumberGenerator.new()
var _triangles := 0


func _initialize() -> void:
	_save_grass("grass", 7, 2, 0.062)
	_save_grass("grass_far", 4, 1, 0.12)
	quit()


## Blades in a clump. The colour is only how far up it is: undergrowth.gdshader does the rest.
func _save_grass(id: String, count: int, parts: int, wide: float) -> void:
	_random.seed = 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_triangles = 0
	for i in count:
		var foot := _way(i * 2.4, 0.0) * 0.17 * sqrt(float(i) / count)
		var way := _way(_random.randf() * TAU, 0.0)
		var side := _way(_random.randf() * TAU, 0.0) * wide * _random.randf_range(0.7, 1.1)
		var high := _random.randf_range(0.55, 1.0)
		var lean := _random.randf_range(0.1, 0.5)
		var rows: Array[PackedVector3Array] = []
		for part in parts + 1:
			var t := float(part) / parts
			var at := foot + Vector3.UP * high * t * (1.0 - 0.18 * lean * t) + way * lean * high * t * t
			var half := side * (1.0 - t * t * 0.9) * 0.5
			rows.append([at - half, at + half] if part < parts else [at])
		for part in parts:
			var a := rows[part]
			var b := rows[part + 1]
			var corners: Array[Vector3] = [a[0], a[1], b[0]]
			if b.size() > 1:
				corners.append_array([a[1], b[1], b[0]])
			for corner in corners:
				tool.set_normal((Vector3.UP + way * 0.25).normalized())
				tool.set_uv(Vector2(float(i) / count, clampf(corner.y / high, 0.0, 1.0)))
				tool.add_vertex(corner)
			_triangles += corners.size() / 3
	assert(ResourceSaver.save(tool.commit(), "res://art/models/woods/%s.res" % id, ResourceSaver.FLAG_COMPRESS) == OK)
	print("%s: %d triangles" % [id, _triangles])


static func _way(turn: float, rise: float) -> Vector3:
	return Vector3(sin(turn), rise, cos(turn)).normalized()
