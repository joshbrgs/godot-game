class_name Fire
extends MultiMeshInstance3D
## Flames and smoke on a badly damaged building, more the closer it is to falling. Only for looks.

## Share of its health below which it burns.
const BURNS_BELOW := 0.5
const MATERIAL := preload("res://art/fire.tres")
## Most flames, and most puffs of smoke, for each square metre it covers.
const FLAMES := 0.45
const SMOKE := 0.45
const MOST_FLAMES := 14
## Light of a campfire.
const GLOW := Color("ff9a45")
const GLOW_RANGE := 13.0

## Spots on top of each model, found once and kept with it.
const SPOTS := &"fire_spots"

var _building: Building
var _body: MeshInstance3D
## What was drawn last, to tell if anything has to change.
var _shown := Vector2i(-1, -1)
var _mesh: Mesh


func setup(building: Building, body: MeshInstance3D) -> void:
	_building = building
	_body = body
	building.health.changed.connect(refresh)


func is_burning() -> bool:
	var data := _building.data
	var is_stone := data.walkway > 0.0 or (data.is_wall and _building.health.armor == AttackData.Armor.STONE)
	return (_building.is_complete() and _building.is_in_view() and not data.is_road and not data.is_earthwork and not is_stone
			and _building.health.fraction() < BURNS_BELOW and not _building.health.is_dead())


func refresh() -> void:
	if _building.data.is_camp or _building.data.is_dig:
		_light_campfire()
		return
	visible = is_burning()
	if not visible:
		return
	var strength := 1.0 - _building.health.fraction() / BURNS_BELOW
	var area := _building.footprint.get_area()
	var flames := clampi(ceili(area * FLAMES * lerpf(0.15, 1.0, strength)), 1, MOST_FLAMES)
	var smoke := clampi(ceili(area * SMOKE * lerpf(0.3, 1.0, strength)), 1, MOST_FLAMES / 2)
	if _shown == Vector2i(flames, smoke) and _mesh == _body.mesh:
		return
	_shown = Vector2i(flames, smoke)
	_mesh = _body.mesh
	_draw(flames, smoke, lerpf(1.0, 1.7, strength))


func _light_campfire() -> void:
	visible = _building.is_complete() and _building.is_in_view()
	if not visible or _mesh:
		return
	_mesh = _body.mesh
	_draw(3, 1, 0.8)
	for i in 4:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.UP * 0.35 + Vector3(0.16, 0, 0).rotated(Vector3.UP, i * 2.1)))
	var light := OmniLight3D.new()
	light.light_color = GLOW
	light.light_energy = 3.0
	light.omni_range = GLOW_RANGE
	light.position.y = 1.6
	add_child(light)


func _draw(flames: int, smoke: int, size: float) -> void:
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = QuadMesh.new()
		material_override = MATERIAL
	multimesh.instance_count = flames + smoke
	var spots := _spots_on(_mesh)
	for i in flames + smoke:
		# The first ones stay where they are when it spreads.
		var place := i if i < flames else i - flames
		var at := _body.transform * spots[(place * 7 + _building.entity_id) % spots.size()]
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		var phase := fposmod(place * 0.618 + _building.entity_id * 0.37, 1.0)
		multimesh.set_instance_custom_data(i, Color(float(i >= flames), phase, size * lerpf(0.7, 1.2, phase), 0.0))
	custom_aabb = (_body.transform * _mesh.get_aabb()).grow(3.0).expand(Vector3.UP * (_mesh.get_aabb().end.y + 8.0))


## Spread over what faces the sky, larger parts more often.
static func _spots_on(mesh: Mesh) -> PackedVector3Array:
	if mesh.has_meta(SPOTS):
		return mesh.get_meta(SPOTS)
	var faces := mesh.get_faces()
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var lowest := mesh.get_aabb().end.y * 0.25
	var parts: Array[int] = []
	var ends := PackedFloat32Array()
	var total := 0.0
	for i in range(0, faces.size(), 3):
		var across := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		var middle := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		if across.y > across.length() * 0.25 and middle.y > lowest:
			total += across.length()
			parts.append(i)
			ends.append(total)
	var found := PackedVector3Array()
	for n in 40:
		if parts.is_empty():
			found.append(mesh.get_aabb().get_center())
			continue
		var i := parts[mini(ends.bsearch(random.randf() * total), parts.size() - 1)]
		var u := random.randf()
		var v := random.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		found.append(faces[i] + (faces[i + 1] - faces[i]) * u + (faces[i + 2] - faces[i]) * v)
	mesh.set_meta(SPOTS, found)
	return found
