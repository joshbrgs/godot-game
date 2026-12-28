class_name ResourceSite
extends Node3D
## A rich spot on the map. A matching income building whose footprint covers its
## centre earns much more; since only one building can, no claiming is needed.

enum Kind { GOLD, ESSENCE }

const COLORS: Dictionary[Kind, Color] = {
	Kind.GOLD: Color("f2c230"),
	Kind.ESSENCE: Color("9a5cf5"),
}
const NAMES: Dictionary[Kind, String] = {Kind.GOLD: "gold vein", Kind.ESSENCE: "ley line"}

@export var kind := Kind.GOLD


## Placeholder look: a ring of crystals just outside a 2x2 building, so that the site
## stays recognisable once built on.
func setup(terrain: Terrain) -> void:
	position.y = 0.0
	var material := StandardMaterial3D.new()
	material.albedo_color = COLORS[kind]
	material.emission_enabled = true
	material.emission = COLORS[kind]
	material.emission_energy_multiplier = 0.4
	var crystal := PrismMesh.new()
	crystal.size = Vector3(0.7, 1.3, 0.7)
	crystal.material = material
	var crystals := MultiMesh.new()
	crystals.transform_format = MultiMesh.TRANSFORM_3D
	crystals.mesh = crystal
	crystals.instance_count = 9
	for i in crystals.instance_count:
		var at := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / crystals.instance_count) * 3.4
		at.y = terrain.height_at(position.x + at.x, position.z + at.z) + 0.4
		var tilt := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, 0.25)
		crystals.set_instance_transform(i, Transform3D(tilt, at))
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = crystals
	add_child(visual)
