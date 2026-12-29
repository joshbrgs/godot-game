class_name Describe
extends RefCounted
## Puts what is in the data files into words for the interface.

const ARMOR_NAMES: Dictionary[AttackData.Armor, String] = {
	AttackData.Armor.INFANTRY: "infantry",
	AttackData.Armor.CAVALRY: "riders",
	AttackData.Armor.RANGED: "archers and casters",
	AttackData.Armor.BUILDING: "buildings",
	AttackData.Armor.HEAVY: "heavy armour",
}


const KIND_NAMES: Dictionary[AttackData.Kind, String] = {
	AttackData.Kind.BLADE: "blades", AttackData.Kind.ARROW: "arrows", AttackData.Kind.MAGIC: "magic",
}


## What armour does, such as "20% less from arrows, 30% more from magic".
static func armor(averted: Callable) -> String:
	var parts := PackedStringArray()
	for kind in KIND_NAMES:
		var share := roundi(averted.call(kind) * 100)
		if share != 0:
			parts.append("%d%% %s from %s" % [absi(share), "less" if share > 0 else "more", KIND_NAMES[kind]])
	return "Takes " + ", ".join(parts) if parts else ""


## What a lord does for the keep, in one line.
static func lord(garrison: Garrison) -> String:
	var parts := PackedStringArray()
	for part: Array in [[Garrison.Talent.DEFENCE, "health"], [Garrison.Talent.TRAINING, "training"], [Garrison.Talent.STEWARDSHIP, "income"]]:
		var points := garrison.points(part[0])
		if points > 0:
			parts.append("%s +%d%%" % [part[1], roundi(points * Garrison.LORD_BONUS * 100)])
	var text := ", ".join(parts)
	return text.left(1).to_upper() + text.substr(1) + "\n" if parts else ""


static func option(choice: Resource, faction: Faction = null) -> String:
	if choice is UnitData:
		return "%s\n%s" % [choice.description, unit(choice)]
	if choice is BuildingData:
		return choice.description
	if choice is BuildingTier:
		return tier(choice, faction)
	return choice.description


static func unit(data: UnitData) -> String:
	var parts := PackedStringArray(["%d health" % data.max_health])
	if data.attack:
		parts.append("%d damage every %s s" % [data.attack.damage, String.num(data.attack.cooldown, 1)])
		if data.attack.projectile_speed > 0.0:
			parts.append("range %d" % data.attack.reach)
		var strong := PackedStringArray()
		for armor in data.attack.multipliers:
			if data.attack.multipliers[armor] >= 1.4 and ARMOR_NAMES.has(armor):
				strong.append(ARMOR_NAMES[armor])
		if strong:
			parts.append("strong against %s" % " and ".join(strong))
	var armored := armor(func(kind: AttackData.Kind) -> float: return data.averts.get(kind, 0.0))
	if armored:
		parts.append(armored.to_lower())
	if data.heal_power > 0.0:
		parts.append("heals %d a second" % data.heal_power)
	parts.append("takes %d population" % data.population)
	return ", ".join(parts)


static func tier(step: BuildingTier, faction: Faction = null) -> String:
	var parts := PackedStringArray()
	if step.trains:
		parts.append("trains %s" % ", ".join(step.trains.map(func(u: UnitData) -> String:
			return (faction.own(u) if faction else u).display_name)))
	if step.health_bonus > 0.0:
		parts.append("health +%d%%" % roundi(step.health_bonus * 100))
	if step.income_bonus > 0.0:
		parts.append("income +%d%%" % roundi(step.income_bonus * 100))
	if step.housing > 0:
		parts.append("houses %d more" % step.housing)
	if step.worker_slots > 0:
		parts.append("%d more workers" % step.worker_slots)
	if step.build_radius > 0.0:
		parts.append("more land")
	if step.stone:
		parts.append("shrugs off all but siege weapons")
	var text := ", ".join(parts)
	return text.left(1).to_upper() + text.substr(1)


static func duration(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	return "%d:%02d" % [minutes, int(seconds) % 60] if minutes < 60 else "%d:%02d:%02d" % [minutes / 60, minutes % 60, int(seconds) % 60]
