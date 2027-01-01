class_name Features
extends RefCounted
## How one person with bones looks, besides what they carry: skin, clothes, hair, beard, scars and the like. Rolled once
## for each of them from their unit and their place in it, so that they look the same every time they are drawn, and
## when they fall. [RiggedSquad] puts it on; the parts are made by art/blender/storybook_folk.py.
##
## Villagers are seldom scarred and often go in shirtsleeves, soldiers have seen a fight or two, and lords have seen most
## of them, are greyer, wear good cloth and a circlet. Each folk has its own skins, hair and beards.

enum Role { VILLAGER, SOLDIER, LORD }

## Where the parts are, among the [StorybookModels].
const PARTS := "folk/%s"
## Kinds that are villagers, besides those who gather.
const VILLAGERS: Array[StringName] = [&"militia"]

## Skins by folk, from fair to dark.
const SKINS: Dictionary[StringName, Array] = {
	&"human": [Color("f0d2bb"), Color("e3bb9b"), Color("d2a582"), Color("c08e68"), Color("a77550"), Color("8a5a3a"),
		Color("6c432a"), Color("4f301e")],
	&"elf": [Color("f3dcc8"), Color("ead0b8"), Color("dcbfa4"), Color("c9a888")],
	&"dwarf": [Color("e8c0a0"), Color("dcac8a"), Color("cf9878"), Color("bf866a"), Color("a87156")],
	&"orc": [Color("6f8a4e"), Color("5e7a40"), Color("7d9658"), Color("677d47"), Color("58703f"), Color("7a8a52")],
	&"goblin": [Color("93a84a"), Color("a3b452"), Color("849a42"), Color("9aa060"), Color("7f9440")],
	&"undead": [Color("8a9399"), Color("7d8a86"), Color("9aa3a0"), Color("6f7c7a"), Color("848c80")],
	&"wight": [Color("b8c6d0"), Color("a9bcc8"), Color("c4d0d8")],
	&"troll": [Color("6f7f6a"), Color("7d8456"), Color("5f6e5c"), Color("807a62"), Color("6a7466")],
	&"vampire": [Color("e8e4e0"), Color("dcd6d2"), Color("d0ccd0"), Color("e2dad8")],
	&"stalker": [Color("6e4238"), Color("5f3a32"), Color("7a4c3c")],
	&"banshee": [Color("8ea6b4"), Color("9cb2ba")],
	&"drowner": [Color("7f9a78"), Color("6c8c7c"), Color("8a9a66")],
	&"werewolf": [Color("4a4038"), Color("5a4c3e"), Color("3c3530"), Color("6a5a48"), Color("7a7068")],
}
## Hair colours by folk; grey and white are added with age.
const HAIR_COLORS: Dictionary[StringName, Array] = {
	&"human": [Color("1e1a17"), Color("2e2219"), Color("3b2a1e"), Color("5a3e28"), Color("7a4a2a"), Color("a4502a"),
		Color("b8955a"), Color("d0b47a")],
	&"elf": [Color("d8c89a"), Color("e6dcc0"), Color("b8955a"), Color("3b2a1e"), Color("c0c0c8")],
	&"dwarf": [Color("b0632f"), Color("8a4a24"), Color("5a3e28"), Color("2e2219"), Color("c49a5a")],
	&"orc": [Color("1e1a17"), Color("2e2219"), Color("3a3330")],
	&"goblin": [Color("1e1a17"), Color("3a3330"), Color("5a5550")],
	&"undead": [Color("cfccc6"), Color("a8a5a0"), Color("8a8682"), Color("5a5550")],
	&"wight": [Color("e4ecf0"), Color("cdd8de")],
	&"troll": [Color("2e2a24"), Color("4a4236")],
	&"vampire": [Color("14100e"), Color("1e1a17"), Color("e8e6e2"), Color("3b2a1e")],
	&"stalker": [Color("1e1a17")],
	&"banshee": [Color("3c5468"), Color("50687a")],
	&"drowner": [Color("3a4a34")],
	&"werewolf": [Color("1e1a17"), Color("2e2219"), Color("3b2a1e"), Color("5a3e28")],
}
const GREYS: Array[Color] = [Color("8a8682"), Color("a8a5a0"), Color("cfccc6")]
## Hair styles by folk, each with how likely it is. "" is bald, or shaved.
const HAIR: Dictionary[StringName, Dictionary] = {
	&"human": {&"": 10, &"hair_short": 42, &"hair_long": 16, &"hair_tail": 12, &"hair_braid": 5, &"hair_mohawk": 3},
	&"elf": {&"hair_long": 50, &"hair_tail": 25, &"hair_braid": 25},
	&"dwarf": {&"": 30, &"hair_short": 35, &"hair_long": 20, &"hair_braid": 15},
	&"orc": {&"": 35, &"hair_topknot": 30, &"hair_mohawk": 25, &"hair_long": 10},
	&"goblin": {&"": 60, &"hair_topknot": 20, &"hair_mohawk": 20},
	&"undead": {&"hair_long": 55, &"": 25, &"hair_braid": 20},
	&"wight": {&"hair_long": 70, &"": 30},
	&"troll": {&"": 70, &"hair_mohawk": 15, &"hair_topknot": 15},
	&"stalker": {&"": 1},
	&"banshee": {&"hair_drowned": 1},
	&"drowner": {&"": 1},
	&"vampire": {&"hair_short": 35, &"hair_tail": 35, &"hair_long": 30},
	&"werewolf": {&"": 1},
}
const BEARDS: Dictionary[StringName, Dictionary] = {
	&"human": {&"": 42, &"beard_short": 26, &"beard_full": 20, &"moustache": 12},
	&"elf": {&"": 1},
	&"dwarf": {&"beard_long": 60, &"beard_full": 40},
	&"orc": {&"": 85, &"beard_short": 15},
	&"goblin": {&"": 1},
	&"undead": {&"beard_long": 45, &"beard_full": 20, &"": 35},
	&"wight": {&"beard_long": 40, &"": 60},
	&"troll": {&"": 1},
	&"stalker": {&"": 1},
	&"banshee": {&"": 1},
	&"drowner": {&"": 1},
	&"vampire": {&"": 85, &"moustache": 15},
	&"werewolf": {&"": 1},
}
## Always there.
const FOLK_PARTS: Dictionary[StringName, Array] = {&"elf": [&"ears"], &"troll": [&"lumps"],
	&"vampire": [&"fangs", &"ears", &"cape", &"collar", &"amulet"]}
## Builds of head by folk, each with how likely it is. Each has a face that goes with it: head_ and face_ of the same name.
const FACES: Dictionary[StringName, Dictionary] = {
	&"human": {&"round": 5, &"long": 2, &"broad": 2}, &"elf": {&"long": 4, &"round": 1},
	&"dwarf": {&"broad": 5, &"round": 1}, &"orc": {&"brute": 1}, &"goblin": {&"goblin": 1}, &"troll": {&"brute": 1},
	&"stalker": {&"hollow": 1}, &"banshee": {&"gaunt": 1}, &"drowner": {&"fen": 1},
	&"vampire": {&"long": 1}, &"wight": {&"gaunt": 1}, &"undead": {&"gaunt": 1}, &"werewolf": {&"wolf": 1},
}
## Eyes by folk.
const EYES: Dictionary[StringName, Array] = {
	&"human": [Color("3a2a22"), Color("3a2a22"), Color("2c3a5c"), Color("2e4a40"), Color("4a3428")],
	&"elf": [Color("2f6a58"), Color("3a4f8a"), Color("5a4a7a")], &"dwarf": [Color("3a2a22"), Color("2c3a5c")],
	&"orc": [Color("7a3020"), Color("5a2a1c")], &"goblin": [Color("ffd24a"), Color("f0b83a")],
}
## What else people carry about them, by role, each with how likely it is.
const GEAR: Dictionary[Role, Dictionary] = {Role.VILLAGER: {&"pouch": 0.55, &"knife": 0.3, &"satchel": 0.25},
	Role.SOLDIER: {&"pouch": 0.4, &"knife": 0.35}, Role.LORD: {&"cape": 0.75, &"amulet": 0.5, &"pouch": 0.3}}
## Folks who carry nothing of the kind.
const BARE_FOLKS: Array[StringName] = [&"werewolf", &"troll", &"wight", &"undead", &"vampire", &"stalker", &"banshee", &"drowner"]
## The colour of a vampire's cloak.
const CLOAK := Color("24161d")
## Eyes that shine in the dark, by folk.
const EYES_GLOW: Dictionary[StringName, Color] = {&"undead": Color("9fe8ff"), &"wight": Color("bff4ff"),
	&"stalker": Color("ff5a2a"), &"banshee": Color("ff6a3a"), &"drowner": Color("d6ff8a"), &"vampire": Color("ff2a2a"), &"werewolf": Color("ffb030"), &"troll": Color("ff9a3a")}
## Whom nobody can see a scar on.
const UNMARKED: Array[StringName] = [&"stalker", &"banshee", &"drowner"]
## Whose skin is a coat of fur.
const FURRED: Array[StringName] = [&"werewolf"]
## What villagers wear on their heads now and then, by how likely, and in what.
const HEADWEAR: Dictionary[StringName, float] = {&"": 50, &"hat_straw": 18, &"hood": 18, &"cap": 14}
const HOODS: Array[Color] = [Color("5d4a36"), Color("6b5a44"), Color("4e5a3e"), Color("7a2f3a"), Color("3e4a5a")]
## Homespun, for villagers' clothes, and good cloth for lords'.
const HOMESPUN: Array[Color] = [Color("b9ad92"), Color("8a7a58"), Color("6b5a44"), Color("5d6066"), Color("7a5735"),
	Color("8c6e4e")]
const FINE: Array[Color] = [Color("6b1f2a"), Color("23345e"), Color("3e2a55"), Color("1f4a3a"), Color("5a3a1a")]
const BOOTS: Array[Color] = [Color("3b2a1e"), Color("4e3724"), Color("2a2320"), Color("5a4030")]
## How likely someone is to be scarred at all, by role, and how much more for kinds that live by the axe.
const SCARRED: Dictionary[Role, float] = {Role.VILLAGER: 0.06, Role.SOLDIER: 0.3, Role.LORD: 0.65}
const HALF_WILD: Array[StringName] = [&"orc"]

var skin := Color("c99a78")
var forearms := Color("c99a78")
var shirt := Color("6b5a44")
var trousers := Color("4e3724")
var boots := Color("3b2a1e")
## Parts of [constant PARTS], by name: hair and beard in [member hair_color], the rest as noted.
var hair := &""
var beard := &""
var hair_color := Color("3b2a1e")
var folk_parts: Array[StringName] = []
## Pouches, knives, bags, cloaks and the like.
var gear: Array[StringName] = []
var cape_color := CLOAK
var scarred := false
var eyepatch := false
var circlet := false
var eyes := Color("3a2a22")
## Whether their eyes shine in the dark.
var shining := false
var furred := false
## A hat, hood or cap, in [member headwear_color]; "" for none.
var headwear := &""
var headwear_color := Color.WHITE
## Which build of head and face.
var face := &"round"


## The look of the one at [param index] of the unit [param id], of that kind.
static func roll(data: UnitData, id: int, index: int) -> Features:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(id, index, 7919))
	var look := Features.new()
	var folk := data.rig_folk if SKINS.has(data.rig_folk) else &"human"
	var role := role_of(data)
	look.skin = _pick(rng, SKINS[folk])
	var base := data.rig_cloth
	if role == Role.LORD:
		base = _pick(rng, FINE)
	elif role == Role.VILLAGER:
		base = _pick(rng, HOMESPUN) if rng.randf() < 0.6 else base
	look.shirt = _vary(rng, base)
	look.trousers = _vary(rng, base.darkened(0.35) if rng.randf() < 0.5 else _pick(rng, HOMESPUN).darkened(0.3))
	look.boots = _cheered(_pick(rng, BOOTS))
	var sleeves := {Role.VILLAGER: 0.5, Role.SOLDIER: 0.75, Role.LORD: 1.0}[role] as float
	look.forearms = look.shirt if rng.randf() < sleeves else look.skin
	if data.rig_bare:
		look.shirt = look.skin
		look.forearms = look.skin
		look.trousers = _vary(rng, data.rig_cloth)
	look.hair = data.rig_hair if data.rig_hair else _weighted(rng, HAIR[folk])
	look.beard = &"" if data.rig_beardless else _weighted(rng, BEARDS[folk])
	var age := rng.randf() + (0.45 if role == Role.LORD else 0.0)
	look.hair_color = _pick(rng, GREYS) if age > 1.05 else _pick(rng, HAIR_COLORS[folk])
	look.folk_parts.assign(FOLK_PARTS.get(folk, []))
	look.scarred = rng.randf() < SCARRED[role] + (0.3 if folk in HALF_WILD or data.rig_bare else 0.0) and not folk in FURRED and not folk in UNMARKED
	look.eyepatch = rng.randf() < {Role.VILLAGER: 0.0, Role.SOLDIER: 0.02, Role.LORD: 0.12}[role]
	look.circlet = role == Role.LORD or data.rig_crowned
	look.shining = EYES_GLOW.has(folk)
	look.eyes = EYES_GLOW[folk] if look.shining else _pick(rng, EYES[folk])
	look.furred = folk in FURRED
	if role == Role.VILLAGER and folk in [&"human", &"dwarf", &"elf"]:
		look.headwear = _weighted(rng, HEADWEAR)
		look.headwear_color = Color("cfb06a") if look.headwear == &"hat_straw" else Color("e6dcc4") \
				if look.headwear == &"cap" else _pick(rng, HOODS)
	if data.rig_headwear:
		look.headwear = data.rig_headwear
		look.headwear_color = data.rig_cloth.darkened(0.25) if data.rig_headwear in [&"hood", &"hat_witch"] else Color("e6dcc4")
	if folk not in BARE_FOLKS and not data.rig_spirit:
		for part: StringName in GEAR[role]:
			if rng.randf() < GEAR[role][part]:
				look.gear.append(part)
	if role == Role.LORD:
		look.cape_color = _pick(rng, FINE).darkened(0.15)
	if data.rig_weapon == &"staff" or data.weapon == &"staff":
		if &"amulet" not in look.gear:
			look.gear.append(&"amulet")
	if folk == &"wight":
		# A shroud over the head.
		look.headwear = &"hood"
		look.headwear_color = look.skin.darkened(0.3)
	look.face = _weighted(rng, FACES[folk])
	if data.rig_style == &"vikingr" and role != Role.VILLAGER:
		look.gear.append(&"mantle")
	if data.weapon in [&"bow", &"crossbow"]:
		look.gear.append(&"quiver")
	if look.furred:
		# Their skin is their coat, and so is what shows of their arms; only rags of trousers.
		look.forearms = look.skin
		look.shirt = look.skin
		look.trousers = look.skin.darkened(0.12)
		look.boots = look.skin.darkened(0.2)
	return look


static func role_of(data: UnitData) -> Role:
	if data.is_lord:
		return Role.LORD
	if data.can_gather() or data.id in VILLAGERS:
		return Role.VILLAGER
	return Role.SOLDIER


static func _pick(rng: RandomNumberGenerator, from: Array) -> Color:
	return from[rng.randi_range(0, from.size() - 1)]


## A little lighter or darker, so that no two are quite alike.
static func _vary(rng: RandomNumberGenerator, color: Color) -> Color:
	var changed := color.lightened(rng.randf_range(0.0, 0.1)) if rng.randf() < 0.5 else color.darkened(rng.randf_range(0.0, 0.12))
	changed.h = wrapf(changed.h + rng.randf_range(-0.015, 0.015), 0.0, 1.0)
	return _cheered(changed)


## Brighter and deeper, as everything in a storybook is.
static func _cheered(color: Color) -> Color:
	return Color.from_hsv(color.h, minf(color.s * 1.25 + 0.04, 1.0), lerpf(color.v, 1.0, 0.2))


static func _weighted(rng: RandomNumberGenerator, odds: Dictionary) -> StringName:
	var total := 0.0
	for weight: float in odds.values():
		total += weight
	var roll := rng.randf() * total
	for choice: StringName in odds:
		roll -= odds[choice]
		if roll <= 0.0:
			return choice
	return odds.keys()[0]
