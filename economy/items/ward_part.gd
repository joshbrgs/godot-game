class_name WardPart
extends ItemPart
## Turns aside some of what would strike the bearer.

@export var shares: Dictionary[AttackData.Kind, float] = {}


func averts(kind: AttackData.Kind) -> float:
	return shares.get(kind, 0.0)


func describe() -> String:
	var names: Dictionary[AttackData.Kind, String] = {AttackData.Kind.BLADE: "blades", AttackData.Kind.ARROW: "arrows",
			AttackData.Kind.MAGIC: "magic", AttackData.Kind.CRUSHING: "crushing blows"}
	var parts := PackedStringArray()
	for kind in shares:
		parts.append("%d%% of %s" % [roundi(shares[kind] * 100), names[kind]])
	return "Wards off " + ", ".join(parts)
