class_name ViewArm
extends Node3D
## An arm in front of one's own eyes, from the shoulder to the fist of [Captain]: wherever a blow takes the hand, the elbow bends and
## the sleeve comes from one's own side. In the space of the camera, or mirrored in it for the left arm.

## Where the arm joins a fist, which holds something along +y through its origin; see tools/build_models.gd.
const WRIST := Vector3(0.018, -0.066, 0.036)
const SHOULDER := Vector3(0.25, -0.36, 0.14)
## Metres of each half, and where the elbow goes: down and out.
const LENGTH := 0.36
const ELBOW := Vector3(0.55, -1.0, 0.25)
## Never quite straight. Further than that the shoulder comes along.
const STRAIGHTEST := 0.97

var _fore := MeshInstance3D.new()
var _upper := MeshInstance3D.new()


func _init() -> void:
	_fore.mesh = load("res://art/models/hands/forearm.res")
	_upper.mesh = load("res://art/models/hands/upper_arm.res")
	for part in parts():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func parts() -> Array[MeshInstance3D]:
	return [_fore, _upper]


## Reaches from the shoulder to that wrist. On the other side if [param mirrored].
func reach(wrist: Vector3, mirrored := false) -> void:
	var side := Vector3(-1, 1, 1) if mirrored else Vector3.ONE
	var shoulder := SHOULDER * side
	var way := wrist - shoulder
	var most := LENGTH * 2.0 * STRAIGHTEST
	if way.length() > most:
		shoulder = wrist - way.normalized() * most
		way = wrist - shoulder
	var far := maxf(way.length(), 0.08)
	way = way.normalized() if way.length() > 0.001 else Vector3.FORWARD
	var out := ELBOW * side
	out = (out - way * out.dot(way)).normalized()
	var elbow := shoulder + way * far / 2.0 + out * sqrt(maxf(LENGTH * LENGTH - far * far / 4.0, 0.0))
	_fore.transform = _down(wrist, elbow)
	_upper.transform = _down(elbow, shoulder)


## At one point, with its -y towards the other.
static func _down(from: Vector3, to: Vector3) -> Transform3D:
	var up := (from - to).normalized()
	var across := up.cross(Vector3.FORWARD)
	if across.length() < 0.05:
		across = up.cross(Vector3.RIGHT)
	across = across.normalized()
	return Transform3D(Basis(across, up, across.cross(up)), from)
