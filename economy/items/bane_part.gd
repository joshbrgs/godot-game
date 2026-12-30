class_name BanePart
extends ItemPart
## Made for one kind of foe, and much worse for them.

enum Foe {
	## Whatever the sun burns, and vampires.
	NIGHT,
	## Lords, and the captains whom somebody leads in person.
	LORDS,
	## Those who fight from a saddle.
	MOUNTED,
	## Trolls and whatever else is one great body rather than a squad.
	GIANTS,
}

const NAMES: Dictionary[Foe, String] = {
	Foe.NIGHT: "whatever the sun burns", Foe.LORDS: "lords and captains", Foe.MOUNTED: "riders", Foe.GIANTS: "trolls and giants",
}

@export var foe := Foe.NIGHT
@export var factor := 1.5


func against(_striker: Unit, target: Unit) -> float:
	return factor if is_foe(target) else 1.0


func is_foe(target: Unit) -> bool:
	match foe:
		Foe.NIGHT: return target.data.burns_in_daylight or (target.curse != null and target.curse.is_vampire())
		Foe.LORDS: return target.data.is_lord or target.led() != null
		Foe.MOUNTED: return target.fights_mounted() or target.data.is_cavalry()
		Foe.GIANTS: return target.data.soldiers == 1 and not target.data.is_lord and not target.data.is_machine()
	return false


func describe() -> String:
	return "%s against %s" % ["half as much again" if is_equal_approx(factor, 1.5) else "×%.2f" % factor, NAMES[foe]]
