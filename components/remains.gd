class_name Remains
## What is seen of somebody who lies where they fell, once they have stopped falling: see tools/bake_fallen.gd. Creatures
## without bones lie on their side.

const LYING := "res://art/models/fallen/%s.res"
const MOUNTS := "res://art/models/mounts/%s.res"
## Above the ground, which is never quite flat, and as the large heads of the storybook need it.
const LIFT := 0.13


## Turns [param shown] into that body; see [method SpoilsSystem.portrait].
static func show_in(shown: MeshInstance3D, who: Dictionary, at: Vector3) -> void:
	var turned := Basis(Vector3.UP, who.yaw)
	var size := Vector3.ONE * float(who.size)
	var path := LYING % who.id
	if ResourceLoader.exists(path):
		shown.mesh = load(path)
		shown.transform = Transform3D(turned.scaled(size), at + Vector3.UP * LIFT * who.size)
		return
	var alive := MOUNTS % who.id
	if not ResourceLoader.exists(alive):
		alive = "res://art/models/units/%s.res" % who.id
	if not ResourceLoader.exists(alive):
		return
	shown.mesh = load(alive)
	var thick := maxf(-shown.mesh.get_aabb().position.x, shown.mesh.get_aabb().end.x)
	shown.transform = Transform3D(turned.scaled(size) * Basis(Vector3.BACK, PI / 2.0), at + Vector3.UP * thick * 0.85 * who.size)
