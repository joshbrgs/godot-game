class_name Fighting
extends RefCounted
## How one soldier with bones moves his arms in a fight: the strokes of [Strokes], from one side and then the other, from above or
## straight ahead, with both hands on what takes two; bows drawn, and weapons held up after a victory. [RiggedSquad] tells it what
## happens, and it moves a [LedPose].

## Seconds to draw back and for a blow. Together they land when [Ranks] says so.
const DRAWS := 0.2
const SWINGS := 0.5
## Seconds that a bow takes to loose and to come down.
const LOOSES := 0.36
## Seconds until the arms are up, or down again.
const LIFTS := 0.18
const LOWERS := 0.4
## How a weapon is held up after a victory, and how often it is shaken.
const TRIUMPH: Array = [Vector3(0.3, 0.3, -0.16), Vector3(4, 0, -14)]
const SHAKES := 7.0
## Where the other hand is on a spear: ahead of the first.
const FORE := Vector3(0, 0.34, 0)
## A soldier waits with lower hands than a captain, who has to see them; and claws are held wide.
const LOW := Vector3(0.05, -0.15, 0.02)
const WIDE := Vector3(0.2, -0.1, -0.05)
const NO_WEAPON: StringName = &"none"
## How much the chest leans into it.
const LEANS := 0.22

var side := Swing.Side.RIGHT
var left := false
## How far it is drawn back, and the share of the blow that is over.
var drawn := 0.0
var time := 1.0
## Seconds since a blow of his own began, or below zero.
var _since := -1.0
var _told := false
var _right := Transform3D.IDENTITY
var _off := Transform3D.IDENTITY
var _clock := randf() * 10.0
var _last := -1


## Strikes: draws back, and comes down by himself.
func begin(kind: StringName, with_left: bool) -> void:
	left = with_left
	side = _next_side(kind)
	_since = 0.0
	time = 1.0


## Draws back from there as far as he is told, and comes down once he isn't any more.
func follow(from: int, how_far: float) -> void:
	_told = true
	_since = -1.0
	left = false
	side = from as Swing.Side
	drawn = how_far
	time = 1.0


func is_busy() -> bool:
	return _since >= 0.0 or time < 1.0 or drawn > 0.0


## Most of them cut, from the other side each time, and now and then from above or ahead.
func _next_side(kind: StringName) -> Swing.Side:
	var arm := Arms.find(kind)
	if arm == null or arm.way != ArmData.Way.CUT:
		if arm and arm.way == ArmData.Way.CHOP and randf() < 0.45:
			return Swing.Side.RIGHT if randf() < 0.6 else Swing.Side.LEFT
		return arm.natural(left) if arm else Swing.Side.RIGHT
	var chance := randf()
	if chance < 0.2:
		_last = Swing.Side.ABOVE
	elif chance < 0.38 and arm.thrusts:
		_last = Swing.Side.THRUST
	else:
		_last = Swing.Side.LEFT if _last == Swing.Side.RIGHT else Swing.Side.RIGHT
	return _last as Swing.Side


func advance(delta: float, kind: StringName) -> void:
	_clock += delta
	var shoots := kind in [&"bow", &"crossbow"]
	if _since >= 0.0:
		_since += delta
		drawn = minf(_since / DRAWS, 1.0)
		if _since >= DRAWS:
			_since = -1.0
			time = 0.0
			drawn = 0.0
	elif not _told and drawn > 0.0:
		drawn = 0.0
		time = 0.0
	elif time < 1.0:
		time = minf(time + delta / (LOOSES if shoots else SWINGS), 1.0)
	_told = false


## Moves the arms. [param other] is what the left hand holds, if anything, and [param ward] from where he expects a blow.
func show(pose: LedPose, delta: float, kind: StringName, other: StringName, shielded: bool, fights: bool, ward: int, cheers: bool, size: float) -> void:
	var wanted := fights or cheers or is_busy() or ward != Swing.ANY
	pose.amount = move_toward(pose.amount, float(wanted), delta / (LIFTS if wanted else LOWERS))
	if pose.amount <= 0.0:
		pose.holds[false] = false
		pose.holds[true] = false
		pose.twist = 0.0
		pose.lean = 0.0
		return
	var bare := kind == NO_WEAPON
	var named: StringName = &"claws" if bare else kind
	var ease := 1.0 - exp(-(40.0 if is_busy() else 12.0) * delta) if pose.holds[false] else 1.0
	_right = _right.interpolate_with(_hand(named, not left, ward, cheers), ease)
	var breath := Vector3(sin(_clock * 1.1) * 0.006, sin(_clock * 1.9) * 0.01, 0)
	var right := Strokes.on_body(_right.translated(breath))
	var bow := kind == &"bow"
	var crossbow := kind == &"crossbow"
	pose.holds[false] = true
	pose.lean = -LEANS * Strokes.force(time) * float(time < 1.0) + 0.1 * drawn if not bow and not crossbow else 0.0
	if bow and cheers:
		var high := Strokes.pose(TRIUMPH).translated(Vector3(0, 0.07 * sin(_clock * SHAKES), 0))
		var raised := Strokes.on_body(Transform3D(high.basis, high.origin * Vector3(-1, 1, 1)))
		pose.hands[true] = Strokes.gripped(raised, RiggedSquad.BOW_GRIP)
		pose.holds[true] = true
		pose.holds[false] = false
		pose.twist = 0.0
		return
	if bow:
		# Side-on, with the other hand at the string, and back behind the ear once it is loosed.
		var pulled := drawn if time >= 1.0 else 1.0 - 0.4 * smoothstep(0.3, 1.0, time)
		pulled = 0.0 if not is_busy() else pulled
		pose.twist = -lerpf(0.35, 0.75, pulled)
		pose.hands[true] = Strokes.gripped(right, RiggedSquad.BOW_GRIP)
		pose.hands[false] = Strokes.gripped(right * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, lerpf(0.145, 0.46, smoothstep(0.0, 1.0, pulled))) / size), RiggedSquad.RIGHT_GRIP)
		pose.holds[true] = true
		return
	pose.twist = clampf((right.origin.x + 0.28) * 1.3, -0.5, 0.6)
	pose.hands[false] = Strokes.gripped(right, RiggedSquad.STOCK_GRIP if crossbow else RiggedSquad.RIGHT_GRIP)
	var arm := Arms.find(named)
	var both := crossbow or not shielded and other == &"" and not cheers and (kind == &"spear" or arm != null and arm.hands == ArmData.Hands.BOTH)
	pose.holds[true] = false
	if both:
		var at := Captain.FORE_HAND if crossbow else FORE if kind == &"spear" else Strokes.SECOND_HAND
		pose.hands[true] = Strokes.gripped(right * Transform3D(Basis.IDENTITY, at), RiggedSquad.LEFT_GRIP)
		pose.holds[true] = true
	elif other != &"" or bare:
		_off = _off.interpolate_with(_hand(named if bare else other, left, Swing.ANY, cheers), ease)
		var mirrored := Strokes.on_body(Transform3D(Basis.FLIP_X * _off.basis * Basis.FLIP_X, _off.origin * Vector3(-1, 1, 1)))
		pose.twist += clampf((mirrored.origin.x - 0.28) * 1.3, -0.6, 0.5)
		pose.hands[true] = Strokes.gripped(mirrored, RiggedSquad.LEFT_GRIP)
		pose.holds[true] = true


## Where a hand is, as if it were the right one.
func _hand(kind: StringName, strikes: bool, ward: int, cheers: bool) -> Transform3D:
	var poses := Strokes.of(kind)
	if cheers:
		return Strokes.pose(TRIUMPH).translated(Vector3(0, 0.07 * sin(_clock * SHAKES), 0))
	var rest: Array = Strokes.WARDS[ward] if ward != Swing.ANY and not kind in [&"bow", &"crossbow"] else poses[0]
	if ward == Swing.ANY and not kind in [&"bow", &"crossbow"]:
		rest = [(rest[0] as Vector3) + (WIDE if kind == &"claws" else LOW), rest[1]]
	if not strikes:
		return Strokes.pose(rest)
	var arm := Arms.find(kind)
	var from := side
	if left and from in [Swing.Side.LEFT, Swing.Side.RIGHT]:
		from = Swing.Side.RIGHT if from == Swing.Side.LEFT else Swing.Side.LEFT
	var stroke: Array = [poses[1], poses[2]] if arm == null or side == arm.natural(left) else Strokes.STROKES[from]
	return Strokes.held(rest, stroke, drawn, time)
