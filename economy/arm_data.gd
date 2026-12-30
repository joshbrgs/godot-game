class_name ArmData
extends Resource
## Something that a captain holds in one hand or in both; see [Arms]. How a blow with it moves is up to [Swing].

enum Hands { ONE, BOTH }
## A cut from the side, a blow from above, a thrust, or a shot.
enum Way { CUT, CHOP, THRUST, SHOT }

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
## What holding it up averts on top of what every weapon does.
@export var guard := 0.0
@export var gives_light := false
## Left empty for what cannot be ordered from a smith.
@export var cost: Cost
@export var tier := 1


## E.g. "Both hands. 21 damage every 1.6 s, goes through 3, staggers".
func describe() -> String:
	var parts := PackedStringArray()
	if attack:
		parts.append("%d damage every %.1f s" % [roundi(attack.damage * LedState.WORTH), attack.cooldown * LedState.RECOVERY])
	if passes > 1:
		parts.append("goes through %d" % passes)
	if staggers > 0.0:
		parts.append("staggers")
	if guard > 0.0:
		parts.append("blocks better")
	if gives_light:
		parts.append("gives light")
	return ("Both hands. " if hands == Hands.BOTH else "One hand. ") + ", ".join(parts)
