class_name Outfits
## What people with bones wear, by name: the id of a piece of armour ([GearData]), or what a kind of them wears without
## ([member UnitData.rig_outfit]). Each is a whole body from the neck down, folk/body_<name>.glb of [StorybookModels], on
## the bones of the Universal Animation Library's mannequin. It is made by art/blender/storybook_folk.py.

const BODY := "folk/body_%s"
## What those wear who were given nothing, go without a shirt, or are covered in fur.
const PLAIN := &"cloth"
const BARE := &"bare"
const FUR := &"fur"


## Whether there is an outfit by that name.
static func has(id: StringName) -> bool:
	return id != &"" and StorybookModels.exists(BODY % id)


## The body of somebody who wears [param id].
static func body_of(id: StringName, bare := false, furred := false) -> String:
	return BODY % (id if has(id) else FUR if furred else BARE if bare else PLAIN)
