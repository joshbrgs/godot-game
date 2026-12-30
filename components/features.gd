class_name Features
extends RefCounted
## How one person with bones looks, besides what they carry: skin, clothes, hair, beard, scars and the like. Rolled once
## for each of them from their unit and their place in it, so that they look the same every time they are drawn, and
## when they fall. [RiggedSquad] puts it on; the parts are made by tools/build_people.gd.
##
## Villagers are seldom scarred and often go in shirtsleeves, soldiers have seen a fight or two, and lords have seen most
## of them, are greyer, wear good cloth and a circlet. Each folk has its own skins, hair and beards.

enum Role { VILLAGER, SOLDIER, LORD }

const PARTS := "res://art/models/people/%s.res"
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
}
## Hair colours by folk; grey and white are added with age.
const HAIR_COLORS: Dictionary[StringName, Array] = {
	&"human": [Color("1e1a17"), Color("2e2219"), Color("3b2a1e"), Color("5a3e28"), Color("7a4a2a"), Color("a4502a"),
		Color("b8955a"), Color("d0b47a")],
	&"elf": [Color("d8c89a"), Color("e6dcc0"), Color("b8955a"), Color("3b2a1e"), Color("c0c0c8")],
	&"dwarf": [Color("b0632f"), Color("8a4a24"), Color("5a3e28"), Color("2e2219"), Color("c49a5a")],
	&"orc": [Color("1e1a17"), Color("2e2219"), Color("3a3330")],
	&"goblin": [Color("1e1a17"), Color("3a3330"), Color("5a5550")],
}
const GREYS: Array[Color] = [Color("8a8682"), Color("a8a5a0"), Color("cfccc6")]
## Hair styles by folk, each with how likely it is. "" is bald, or shaved.
const HAIR: Dictionary[StringName, Dictionary] = {
	&"human": {&"": 10, &"hair_short": 42, &"hair_long": 16, &"hair_tail": 12, &"hair_braid": 5, &"hair_mohawk": 3},
	&"elf": {&"hair_long": 50, &"hair_tail": 25, &"hair_braid": 25},
	&"dwarf": {&"": 30, &"hair_short": 35, &"hair_long": 20, &"hair_braid": 15},
	&"orc": {&"": 35, &"hair_topknot": 30, &"hair_mohawk": 25, &"hair_long": 10},
	&"goblin": {&"": 60, &"hair_topknot": 20, &"hair_mohawk": 20},
}
const BEARDS: Dictionary[StringName, Dictionary] = {
	&"human": {&"": 42, &"beard_short": 26, &"beard_full": 20, &"moustache": 12},
	&"elf": {&"": 1},
	&"dwarf": {&"beard_long": 60, &"beard_full": 40},
	&"orc": {&"": 85, &"beard_short": 15},
	&"goblin": {&"": 1},
}
## Always there, in the colour of the skin or their own.
const FOLK_PARTS: Dictionary[StringName, Array] = {&"goblin": [&"ears"], &"elf": [&"ears"], &"orc": [&"tusks"]}
## Homespun, for villagers' clothes, and good cloth for lords'.
const HOMESPUN: Array[Color] = [Color("b9ad92"), Color("8a7a58"), Color("6b5a44"), Color("5d6066"), Color("7a5735"),
	Color("8c6e4e")]
const FINE: Array[Color] = [Color("6b1f2a"), Color("23345e"), Color("3e2a55"), Color("1f4a3a"), Color("5a3a1a")]
const BOOTS: Array[Color] = [Color("3b2a1e"), Color("4e3724"), Color("2a2320"), Color("5a4030")]
## How likely someone is to be scarred at all, by role, and how much more for kinds that live by the axe.
const SCARRED: Dictionary[Role, float] = {Role.VILLAGER: 0.06, Role.SOLDIER: 0.3, Role.LORD: 0.65}
const HALF_WILD: Array[StringName] = [&"orc"]
## Where scars may fall on the face, from straight ahead around either side (radians), and how high.
const SCAR_AROUND := 1.15
const SCAR_LOW := 0.035
const SCAR_HIGH := 0.19
## The mannequin's head, in the Head bone's own space (face towards +z), as in tools/build_people.gd.
const HEAD := Vector3(0.087, 0.138, 0.116)
const HEAD_MIDDLE := Vector3(0, 0.122, -0.006)

var skin := Color("c99a78")
var forearms := Color("c99a78")
var shirt := Color("6b5a44")
var trousers := Color("4e3724")
var boots := Color("3b2a1e")
## Parts of art/models/people, by name: hair and beard in [member hair_color], the rest as noted.
var hair := &""
var beard := &""
var hair_color := Color("3b2a1e")
## In the colour of the skin.
var folk_parts: Array[StringName] = []
## Where each scar is on the head, in the Head bone's space.
var scars: Array[Transform3D] = []
var scar_color := Color("8a4a44")
var eyepatch := false
var circlet := false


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
	look.boots = _pick(rng, BOOTS)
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
	var scarred: float = SCARRED[role] + (0.3 if folk in HALF_WILD or data.rig_bare else 0.0)
	if rng.randf() < scarred:
		for i in 1 + int(rng.randf() < 0.35) + int(role == Role.LORD and rng.randf() < 0.4):
			look.scars.append(_scar_at(rng))
	look.scar_color = look.skin.lerp(Color("7a3a36") if folk not in [&"orc", &"goblin"] else Color("c8d0a8"), 0.45)
	look.eyepatch = rng.randf() < {Role.VILLAGER: 0.0, Role.SOLDIER: 0.02, Role.LORD: 0.12}[role]
	look.circlet = role == Role.LORD
	return look


static func role_of(data: UnitData) -> Role:
	if data.is_lord:
		return Role.LORD
	if data.can_gather() or data.id in VILLAGERS:
		return Role.VILLAGER
	return Role.SOLDIER


## On the skin of the face, along it, turned any way.
static func _scar_at(rng: RandomNumberGenerator) -> Transform3D:
	var around := rng.randf_range(-SCAR_AROUND, SCAR_AROUND)
	var height := rng.randf_range(SCAR_LOW, SCAR_HIGH)
	var share := (height - HEAD_MIDDLE.y) / HEAD.y
	var ring := sqrt(maxf(1.0 - share * share, 0.0))
	var offset := Vector3(HEAD.x * sin(around) * ring, height - HEAD_MIDDLE.y, HEAD.z * cos(around) * ring)
	var out := Vector3(offset.x / (HEAD.x * HEAD.x), offset.y / (HEAD.y * HEAD.y), offset.z / (HEAD.z * HEAD.z)).normalized()
	var along := Vector3.UP.slide(out).normalized().rotated(out, rng.randf_range(-1.2, 1.2))
	var basis := Basis(along.cross(out), along, out)
	return Transform3D(basis, HEAD_MIDDLE + offset + out * 0.0015)


static func _pick(rng: RandomNumberGenerator, from: Array) -> Color:
	return from[rng.randi_range(0, from.size() - 1)]


## A little lighter or darker, so that no two are quite alike.
static func _vary(rng: RandomNumberGenerator, color: Color) -> Color:
	var changed := color.lightened(rng.randf_range(0.0, 0.1)) if rng.randf() < 0.5 else color.darkened(rng.randf_range(0.0, 0.12))
	changed.h = wrapf(changed.h + rng.randf_range(-0.015, 0.015), 0.0, 1.0)
	return changed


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
