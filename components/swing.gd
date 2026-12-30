class_name Swing
extends RefCounted
## One blow by a captain: a blade that moves through the air for a moment, and hits whatever body it touches on its way;
## see [HurtBoxes]. It follows where the captain looks. [LedState] keeps it going.

## Where a blow comes from, or a weapon is held up against one, always as seen by the captain in that fight.
enum Side { RIGHT, LEFT, ABOVE, THRUST }

## Whichever side comes naturally; for a guard, all of them a little.
const ANY := -1
const SIDE_NAMES: PackedStringArray = ["right", "left", "above", "thrust"]
## How hard each is, and how much further a thrust gets.
const FORCE: PackedFloat32Array = [1.0, 1.0, 1.15, 0.9]
const LUNGE := 0.2
## Degrees that even a hammer goes when swung from the side.
const LEAST_SWEEP := 34.0

## While it hurts, as shares of the time that all of it takes.
const BEGINS := 0.06
const ENDS := 0.44
## The way between two ticks is looked at in so many steps, so that nobody slips through.
const STEPS := 5
## The arm begins this far below the eyes, and the blade this far from it.
const SHOULDER := 0.3
const GRIP := 0.2
## Aims so far below the eyes. Looking straight ahead at somebody just as tall means their chest, not their face.
const CHIN := 0.24
const THICKNESS := 0.05
## Degrees: how a cut falls from one side to the other, and a blow from above.
const FALL := 16.0
const RAISED := 62.0
const LOWERED := -38.0
## From a saddle one leans down.
const LEANING := -34.0
## What is left of the force for each further body.
const SPENT := 0.5

var arm: ArmData
var attack: AttackData
var is_left := false
var side := Side.RIGHT
var yaw := 0.0
var pitch := 0.0
## How far it was drawn, from 0 to 1.
var power := 1.0
## Before what [CharacterSystem] and the part that is hit make of it.
var harm := 1.0
## Whether it was drawn all the way and paid for with stamina: a strong blow, which throws whoever it meets off balance.
var powered := false
## From the shoulder to the tip.
var reach := 1.0
var time := 0.0
## Who was touched already, by [method key].
var touched: Dictionary[int, bool] = {}
## So many more bodies stop it.
var passes := 1
var has_hit := false


static func key(unit: Unit, index: int) -> int:
	return unit.entity_id * 64 + index


func is_over() -> bool:
	return passes <= 0 or time >= arm.swing * ENDS


## Which way the blade points when that much of its way is done, from 0 to 1.
func direction(share: float, rides: bool) -> Vector3:
	var turn := 0.0
	var lift := 0.0
	match side:
		Side.RIGHT, Side.LEFT:
			var sweep := maxf(arm.sweep, LEAST_SWEEP) * (1.0 if side == Side.LEFT else -1.0)
			turn = lerpf(sweep, -sweep, share)
			lift = lerpf(FALL, -FALL if not rides else -FALL + LEANING, share)
		Side.ABOVE:
			turn = lerpf(10.0, -4.0, share) * (1.0 if is_left else -1.0)
			lift = lerpf(RAISED, LOWERED if not rides else LOWERED + LEANING / 2.0, share)
		Side.THRUST:
			lift = LEANING / 2.0 * share if rides else 0.0
	return Basis.from_euler(Vector3(clampf(pitch + deg_to_rad(lift), -1.5, 1.5), yaw + deg_to_rad(turn), 0)) * Vector3.FORWARD


## How far out the tip is by then. Only thrusts begin close.
func length(share: float) -> float:
	return reach * (lerpf(0.55, 1.0, share) if side == Side.THRUST else 1.0)
