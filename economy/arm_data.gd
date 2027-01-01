class_name ArmData
extends Resource
## Something that a captain holds in one hand or in both; see [Arms]. How a blow with it moves is up to [Swing].

enum Hands { ONE, BOTH }
## A cut from the side, a blow from above, a thrust, or a shot.
enum Way { CUT, CHOP, THRUST, SHOT, SPELL }

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
@export var hands := Hands.ONE
@export var way := Way.CUT
## What it does. Left empty for what only soldiers bring along, who hit as hard with it as their squad does.
@export var attack: AttackData
## Seconds that one blow takes, back to rest.
@export var swing := 0.34
## Degrees to each side that a cut goes.
@export var sweep := 38.0
## So many bodies it goes through, each with less force.
@export var passes := 1
## Seconds by which a full blow sets back whoever it hits.
@export var staggers := 0.0
## Kills whoever doesn't know that one stands right behind them; see [method LedState.mark].
@export var assassinates := false
## What holding it up averts on top of what every weapon does.
@export var guard := 0.0
@export var gives_light := false
## What a full blow lays on whoever it hits, if anything.
@export var hex: Hex
## One of a kind, and only to be found; see [member ItemData.arm].
@export var is_named := false
## Whose looks and movements it has, if there are none for its own [member id].
@export var model: StringName
## The light that a weapon with a name sheds on itself.
@export var gleam := Color.WHITE
## Whether one can also thrust with it.
@export var thrusts := false
## What a hand without a weapon casts; see [method Arms.find].
@export var spell: Ability
## Left empty for what cannot be ordered from a smith.
@export var cost: Cost
@export var tier := 1


## Where a blow comes from if that is up to the arm.
func natural(left: bool) -> Swing.Side:
	match way:
		Way.CHOP: return Swing.Side.ABOVE
		Way.THRUST: return Swing.Side.THRUST
	return Swing.Side.LEFT if left else Swing.Side.RIGHT


## The side one wants, or the natural one if it can't be done with this.
func pick(side: int, left: bool) -> Swing.Side:
	if side == Swing.ANY or (side == Swing.Side.THRUST and not thrusts and way != Way.THRUST) or (way == Way.THRUST and side != Swing.Side.ABOVE):
		return natural(left)
	return side as Swing.Side


## Whether nothing that is held up stops a full blow with it.
func breaks_guards() -> bool:
	return staggers >= 0.5


## E.g. "Both hands. 21 damage every 1.6 s, goes through 3, staggers".
func describe() -> String:
	var parts := PackedStringArray()
	if spell:
		return "%d magicka" % roundi(spell.effort)
	if attack:
		parts.append("%d damage every %.1f s" % [roundi(attack.damage * LedState.WORTH), attack.cooldown * LedState.RECOVERY])
	if passes > 1:
		parts.append("goes through %d" % passes)
	if staggers > 0.0:
		parts.append("staggers")
	if hex:
		parts.append(hex.display_name.to_lower())
	if attack and attack.drain > 0.0:
		parts.append("heals you")
	if breaks_guards():
		parts.append("breaks guards")
	if guard > 0.0:
		parts.append("blocks better")
	if assassinates:
		parts.append("kills from behind, unseen")
	if gives_light:
		parts.append("gives light")
	return ("Both hands. " if hands == Hands.BOTH else "One hand. ") + ", ".join(parts)
