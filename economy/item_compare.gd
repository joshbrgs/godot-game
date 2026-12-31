class_name ItemCompare
extends RefCounted
## What a weapon with a name or a piece of gear does, line by line, beside what is worn in its place: for the loot
## screen, when one points at something. Each line is {label, value, change}: value as it should read, change in
## points of percent against what is worn, positive when it is better for the one who wears it, zero if the same:
## every number here is better the higher it is.

const KINDS: Dictionary[AttackData.Kind, String] = {
	AttackData.Kind.BLADE: "Blades", AttackData.Kind.ARROW: "Arrows", AttackData.Kind.MAGIC: "Magic",
	AttackData.Kind.CRUSHING: "Crushing blows",
}


## [param worn] is what they wear in the same slot now, or empty.
static func lines(item: Dictionary, worn: Dictionary) -> Array[Dictionary]:
	var mine := _numbers(item)
	var theirs := _numbers(worn) if not worn.is_empty() else {}
	var said: Array[Dictionary] = []
	for label: String in mine:
		var value: float = mine[label]
		said.append({label = label, value = _show(label, value), change = snappedf(value - theirs.get(label, 0.0), 0.1)})
	# What the worn one had that this one lacks is lost by changing.
	for label: String in theirs:
		if not mine.has(label):
			said.append({label = label, value = _show(label, 0.0), change = snappedf(-theirs[label], 0.1)})
	return said


## In points of percent, as numbers can be set beside each other: what is absent counts as nothing.
static func _numbers(item: Dictionary) -> Dictionary:
	var numbers := {}
	if item.has("gear"):
		var gear := CargoSystem.get_gear(item.gear)
		if gear == null:
			return numbers
		for kind in KINDS:
			if gear.averts.get(kind, 0.0) > 0.0:
				numbers["Averts " + KINDS[kind].to_lower()] = gear.averts[kind] * 100.0
		if gear.pace != 1.0:
			numbers["Speed"] = (gear.pace - 1.0) * 100.0
		if gear.guard > 0.0:
			numbers["Guard"] = gear.guard * 100.0
		if gear.holds != 1.0:
			numbers["Holds"] = (gear.holds - 1.0) * 100.0
		if gear.has_helmet:
			numbers["Helmet"] = 100.0
		return numbers
	var made := Relics.of(item)
	if made.damage() != 0.0:
		numbers["Damage"] = made.damage() * 100.0
	if made.rate() != 1.0:
		numbers["Strikes"] = (made.rate() - 1.0) * 100.0
	for kind in KINDS:
		if made.averts(kind) > 0.0:
			numbers["Averts " + KINDS[kind].to_lower()] = made.averts(kind) * 100.0
	return numbers


static func _show(label: String, value: float) -> String:
	if label == "Helmet":
		return "Yes" if value > 0.0 else "No"
	if label.begins_with("Averts") or label == "Guard":
		return "%d%%" % roundi(value)
	return "%+d%%" % roundi(value)
