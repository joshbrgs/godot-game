class_name HurtBoxes
## Where the bodies of soldiers can be hit: legs, body, head, and what they ride. Blades and arrows aimed by hand have to
## touch one of these; see [Swing] and [method CombatSystem.shoot]. Squads that fight on their own don't need them.

enum Part { LEGS, BODY, HEAD, MOUNT }

## From where to where, as shares of somebody's height, and how thick.
const LEGS := Vector3(0.14, 0.4, 0.14)
const BODY := Vector3(0.5, 0.6, 0.2)
const HEAD := Vector3(0.87, 0.88, 0.1)
## Of a mount, in metres: half its length, how high up as a share of the seat, and how thick.
const MOUNT := Vector3(0.62, 0.8, 0.36)
## Those who sneak are so much lower.
const CROUCHED := 0.72
## How much of the ground they stand on machines and beasts fill.
const BULK := 0.85


class Box:
	var part := Part.BODY
	## The middle runs from one to the other.
	var from: Vector3
	var to: Vector3
	var radius: float

	func _init(p_part: Part, p_from: Vector3, p_to: Vector3, p_radius: float) -> void:
		part = p_part
		from = p_from
		to = p_to
		radius = p_radius

	## From its surface to that line; below zero for a hit.
	func distance_to(a: Vector3, b: Vector3) -> float:
		var points := Geometry3D.get_closest_points_between_segments(a, b, from, to)
		return points[0].distance_to(points[1]) - radius


## Those of one soldier, where they stand right now.
static func of(unit: Unit, index: int) -> Array[Box]:
	var boxes: Array[Box] = []
	var squad := unit.squad
	var feet := squad.stands_at(index)
	var facing := squad.facing(index).orthonormalized()
	var bulk := squad.multimesh.mesh.get_aabb().size
	if unit.data.is_machine() or unit.data.is_boat or (squad.size == 1 and bulk.z > bulk.y * 1.1):
		# Longer than high.
		var girth := minf(unit.data.radius * BULK, squad.height() * 0.5)
		var half := maxf(maxf(bulk.z * unit.data.soldier_scale / 2.0, unit.data.radius) - girth, 0.0)
		var middle := feet + Vector3.UP * squad.height() * 0.5
		boxes.append(Box.new(Part.BODY, middle - facing.z * half, middle + facing.z * half, girth))
		return boxes
	var seat := squad.seat_of(index) if squad.is_mounted(index) else 0.0
	var height := squad.height_of(index) - seat
	if squad.is_crouching():
		height *= CROUCHED
	var stout := maxf(1.0, unit.data.radius * BULK / (BODY.z * height)) if squad.size == 1 else 1.0
	for each: Array in [[Part.LEGS, LEGS, stout], [Part.BODY, BODY, stout], [Part.HEAD, HEAD, 1.0]]:
		var shape: Vector3 = each[1]
		if each[0] == Part.LEGS and seat > 0.0:
			continue # Beside the horse, and one with it.
		boxes.append(Box.new(each[0], feet + Vector3.UP * (seat + shape.x * height), feet + Vector3.UP * (seat + shape.y * height), shape.z * height * each[2]))
	if seat > 0.0:
		var back := feet + Vector3.UP * seat * MOUNT.y
		boxes.append(Box.new(Part.MOUNT, back - facing.z * MOUNT.x, back + facing.z * MOUNT.x, MOUNT.z))
	return boxes
