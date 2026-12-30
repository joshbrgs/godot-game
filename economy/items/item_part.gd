class_name ItemPart
extends Resource
## One thing that a weapon with a name or a rare piece of gear does. An item is made of a few of these, so that a new one
## is put together in the inspector rather than written; see [ItemData] and [member GearData.parts]. Each kind of part
## answers only what it is about and leaves the rest as it is.


## Added to how hard the bearer hits with the kind of weapon it is, as a share.
func damage() -> float:
	return 0.0


## How much harder the bearer strikes that one with it: one if no harder.
func against(_striker: Unit, _target: Unit) -> float:
	return 1.0


## Share of damage of that kind that it averts, on top of what else they wear.
func averts(_kind: AttackData.Kind) -> float:
	return 0.0


## Of how often they strike.
func rate() -> float:
	return 1.0


## For the screen, e.g. "+30% damage". Empty if there is nothing to say.
func describe() -> String:
	return ""
