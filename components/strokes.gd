class_name Strokes
## How weapons move: the same for a captain, through his own eyes and from outside (see [Captain] and [LedPose]), and for soldiers with
## bones ([RiggedSquad]). Everything is where it is seen from between the eyes: x to the right, y up, and z behind.

## Where each weapon is held, and how it is turned in degrees: at rest, drawn back, at the end of a blow, and
## raised to ward one off. The grip is at the origin and the rest points up.
const POSES: Dictionary[StringName, Array] = {
	&"sword": [[Vector3(0.27, -0.27, -0.5), Vector3(-28, 0, 8)], [Vector3(0.36, -0.06, -0.42), Vector3(22, 0, -32)],
		[Vector3(-0.16, -0.3, -0.56), Vector3(-80, 30, 40)], [Vector3(0.2, -0.16, -0.46), Vector3(-8, 0, 68)]],
	&"axe": [[Vector3(0.28, -0.32, -0.52), Vector3(-24, 0, 6)], [Vector3(0.34, -0.06, -0.4), Vector3(38, 0, -20)],
		[Vector3(-0.04, -0.4, -0.6), Vector3(-92, 14, 22)], [Vector3(0.22, -0.22, -0.46), Vector3(-8, 0, 64)]],
	&"hammer": [[Vector3(0.28, -0.34, -0.52), Vector3(-24, 0, 6)], [Vector3(0.3, -0.04, -0.38), Vector3(46, 0, -12)],
		[Vector3(0.02, -0.42, -0.62), Vector3(-96, 8, 14)], [Vector3(0.24, -0.24, -0.46), Vector3(-8, 0, 62)]],
	&"spear": [[Vector3(0.26, -0.27, -0.42), Vector3(-74, 6, 0)], [Vector3(0.28, -0.2, -0.14), Vector3(-84, 5, 0)],
		[Vector3(0.12, -0.18, -0.86), Vector3(-87, 5, 0)], [Vector3(0.26, -0.3, -0.42), Vector3(-30, 0, 48)]],
	&"bow": [[Vector3(-0.2, -0.26, -0.55), Vector3(-6, 0, -30)], [Vector3(-0.15, -0.05, -0.6), Vector3(2, 21, -12)],
		[Vector3(-0.16, -0.06, -0.62), Vector3(-4, 21, -12)], [Vector3(-0.1, -0.2, -0.5), Vector3(0, 0, -70)]],
	# Aimed from the shoulder; the last is how it is held while loading.
	&"crossbow": [[Vector3(0.17, -0.25, -0.5), Vector3(-80, 8, 0)], [Vector3(0.06, -0.15, -0.42), Vector3(-90, 0, 0)],
		[Vector3(0.07, -0.13, -0.34), Vector3(-84, 0, 0)], [Vector3(0.14, -0.3, -0.52), Vector3(-148, 20, 0)]],
	&"claws": [[Vector3(0.34, -0.34, -0.5), Vector3(24, 14, 10)], [Vector3(0.42, -0.08, -0.34), Vector3(62, 6, -20)],
		[Vector3(-0.12, -0.34, -0.66), Vector3(-14, 34, 40)], [Vector3(0.16, -0.24, -0.44), Vector3(48, 40, 30)]],
	# These two rest where a blow begins, since one goes on for a while.
	&"woodaxe": [[Vector3(0.3, -0.24, -0.6), Vector3(12, -20, -14)], [Vector3(0.3, -0.24, -0.6), Vector3(12, -20, -14)],
		[Vector3(-0.02, -0.32, -0.7), Vector3(-62, 40, 58)], [Vector3(0.3, -0.24, -0.6), Vector3(12, -20, -14)]],
	&"pick": [[Vector3(0.26, -0.22, -0.6), Vector3(16, -14, -4)], [Vector3(0.26, -0.22, -0.6), Vector3(16, -14, -4)],
		[Vector3(0.12, -0.34, -0.74), Vector3(-66, 6, 10)], [Vector3(0.26, -0.22, -0.6), Vector3(16, -14, -4)]],
	&"dagger": [[Vector3(0.24, -0.25, -0.46), Vector3(-34, 0, 10)], [Vector3(0.32, -0.12, -0.34), Vector3(10, 0, -24)],
		[Vector3(-0.08, -0.24, -0.64), Vector3(-84, 22, 24)], [Vector3(0.16, -0.16, -0.42), Vector3(-10, 0, 62)]],
	&"torch": [[Vector3(0.36, -0.3, -0.62), Vector3(-10, 0, -8)], [Vector3(0.42, -0.1, -0.44), Vector3(28, 0, -26)],
		[Vector3(-0.08, -0.34, -0.66), Vector3(-70, 26, 34)], [Vector3(0.24, -0.2, -0.5), Vector3(-8, 0, 50)]],
	&"greatsword": [[Vector3(0.2, -0.25, -0.6), Vector3(-26, 0, 12)], [Vector3(0.44, -0.14, -0.56), Vector3(22, 0, -44)],
		[Vector3(-0.32, -0.26, -0.58), Vector3(-76, 34, 62)], [Vector3(0.24, -0.14, -0.52), Vector3(-6, 0, 78)]],
	&"great_axe": [[Vector3(0.21, -0.27, -0.62), Vector3(-22, 0, 12)], [Vector3(0.44, -0.15, -0.56), Vector3(26, 0, -40)],
		[Vector3(-0.28, -0.32, -0.6), Vector3(-80, 30, 56)], [Vector3(0.24, -0.18, -0.52), Vector3(-6, 0, 74)]],
	&"maul": [[Vector3(0.21, -0.27, -0.62), Vector3(-22, 0, 12)], [Vector3(0.34, -0.08, -0.54), Vector3(44, 0, -16)],
		[Vector3(0.0, -0.46, -0.66), Vector3(-98, 6, 10)], [Vector3(0.24, -0.18, -0.52), Vector3(-6, 0, 74)]],
	&"spell": [[Vector3(0.32, -0.34, -0.6), Vector3(-38, 0, -6)], [Vector3(0.25, -0.2, -0.58), Vector3(-8, 0, -4)],
		[Vector3(0.12, -0.13, -0.78), Vector3(-22, 0, 4)], [Vector3(0.32, -0.34, -0.6), Vector3(-38, 0, -6)]],
	&"staff": [[Vector3(0.27, -0.36, -0.52), Vector3(-14, 0, 4)], [Vector3(0.24, -0.24, -0.42), Vector3(12, 0, -8)],
		[Vector3(0.12, -0.28, -0.72), Vector3(-48, 4, 8)], [Vector3(0.22, -0.3, -0.46), Vector3(-6, 0, 58)]],
}
## The same for blows that don't come from where that weapon's come from by nature: drawn back, and at the end.
const STROKES: Dictionary[Swing.Side, Array] = {
	Swing.Side.RIGHT: [[Vector3(0.38, -0.08, -0.44), Vector3(22, 0, -36)], [Vector3(-0.18, -0.3, -0.58), Vector3(-80, 30, 44)]],
	Swing.Side.LEFT: [[Vector3(-0.2, -0.12, -0.5), Vector3(14, 0, 52)], [Vector3(0.4, -0.28, -0.6), Vector3(-78, -34, -48)]],
	Swing.Side.ABOVE: [[Vector3(0.17, 0.03, -0.46), Vector3(48, 0, -8)], [Vector3(0.03, -0.42, -0.66), Vector3(-96, 6, 12)]],
	Swing.Side.THRUST: [[Vector3(0.28, -0.22, -0.22), Vector3(-80, 5, 0)], [Vector3(0.1, -0.18, -0.86), Vector3(-87, 5, 0)]],
}
## Held up against a blow from there.
const WARDS: Dictionary[Swing.Side, Array] = {
	Swing.Side.RIGHT: [Vector3(0.36, -0.24, -0.56), Vector3(-4, 0, -6)],
	Swing.Side.LEFT: [Vector3(-0.24, -0.24, -0.56), Vector3(-4, 0, 10)],
	Swing.Side.ABOVE: [Vector3(0.32, 0.05, -0.6), Vector3(-6, 0, 84)],
	Swing.Side.THRUST: [Vector3(0.3, -0.3, -0.56), Vector3(-10, 0, 76)],
}
## Where that space is on the body, which looks towards +z: the grip of what one sees in front of oneself at the bottom right is at the
## belt, and arms are longer than they look.
const AT_HAND := Vector3(0.0, 1.66, 0.02)
const AT_HAND_SIZE := Vector3(1.15, 1.35, 0.7)
## Where the other hand is on what takes two, seen from the first.
const SECOND_HAND := Vector3(0, -0.2, 0)
## How far out a blow bows on its way, from one end to the other, and how far it swings past its end.
const BOW := 0.2
const PAST := 0.14
## As shares of the time of a blow: when it is out, and when it goes back.
const OUT := 0.35
const BACK := 0.52


static func pose(way: Array) -> Transform3D:
	return Transform3D(Basis.from_euler((way[1] as Vector3) * PI / 180.0), way[0] as Vector3)


## How that is held, and struck with: see [constant POSES].
static func of(kind: StringName) -> Array:
	return POSES.get(kind, POSES[&"hammer"])


## Where the hand is. It rests like [param rest], is drawn back that far from there, and once [param time], the share of a blow that is
## over, is below one, comes down between the two of [param stroke]: out fast, a little past its end, and easily back.
static func held(rest: Array, stroke: Array, drawn: float, time: float) -> Transform3D:
	if time >= 1.0:
		return pose(rest).interpolate_with(pose(stroke[0]), smoothstep(0.0, 1.0, drawn))
	var back := smoothstep(BACK, 1.0, time)
	return along(stroke[0], stroke[1], _share(time)).interpolate_with(pose(rest), back)


static func _share(time: float) -> float:
	if time < OUT:
		var t := time / OUT
		return t * t * (3.0 - 2.0 * t) * (1.0 + PAST)
	return 1.0 + PAST * (1.0 - smoothstep(OUT, BACK, time))


## Somewhere on the way from one to the other, or past it if that is more than one. Cuts go round, and thrusts go straight.
static func along(from: Array, to: Array, share: float) -> Transform3D:
	var start := pose(from)
	var end := pose(to)
	var place := start.origin.lerp(end.origin, share)
	var across := Vector2(end.origin.x - start.origin.x, end.origin.y - start.origin.y).length()
	place.z -= BOW * clampf(across * 1.6, 0.0, 1.0) * sin(PI * clampf(share, 0.0, 1.0))
	var turned := start.basis.get_rotation_quaternion()
	var last := end.basis.get_rotation_quaternion()
	var most := turned.slerp(last, minf(share, 1.0))
	if share > 1.0:
		most = Quaternion.IDENTITY.slerp(last * turned.slerp(last, 0.8).inverse(), (share - 1.0) * 5.0) * last
	return Transform3D(Basis(most), place)


## How much of a blow there is at that time of it, from 0 to 1 and back: for whatever goes along with it.
static func force(time: float) -> float:
	return smoothstep(0.0, OUT, time) * (1.0 - smoothstep(BACK, 1.0, time))


## From in front of one's eyes to one's body, which looks the other way.
static func on_body(held: Transform3D) -> Transform3D:
	var turned := Basis(Vector3.UP, PI)
	return Transform3D(turned * held.basis.orthonormalized(), turned * (held.origin * AT_HAND_SIZE) + AT_HAND)


## Where the hand is that holds something there in that way.
static func gripped(held: Transform3D, grip: Transform3D) -> Transform3D:
	return held * grip.affine_inverse()
