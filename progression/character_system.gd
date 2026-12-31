class_name CharacterSystem
extends Node
## Who the player is in person, whichever squad they lead: experience, a level, and what was made of it.
##
## Each level brings two points for stats and one for the tree of skills. Falling costs what was gathered towards the
## next level, but never a level. Nothing here helps a squad that is only commanded from above.

signal changed(player_id: int)
signal rose(player_id: int)

enum Stat { MIGHT, AGILITY, VIGOUR, PRESENCE }
enum Skill {
	HEAVY_HAND, QUICK_GUARD, CLEAVE, EXECUTIONER,
	STEADY_DRAW, DEEP_QUIVER, FAR_SHOT, HUNTERS_EYE,
	DRILLMASTER, SECOND_WIND, SILVER_TONGUE, STANDARD_BEARER,
}

const STAT_NAMES: PackedStringArray = ["Might", "Agility", "Vigour", "Presence"]
const STAT_TEXTS: PackedStringArray = [
	"+6% harm by your own blows and shots", "+5% quicker blows and draws, and +1.5% speed",
	"–5% harm to you and your squad", "+3% harm by your squad, and lords and rivals listen more"]
const FIRST := 3
const MOST := 15
const BRANCHES: PackedStringArray = ["Blade", "Bow", "Banner"]
const BRANCH_LENGTH := 4
## In the order of [enum Skill]. Each needs the one before it in its branch.
const SKILL_NAMES: PackedStringArray = [
	"Heavy hand", "Quick guard", "Cleave", "Executioner",
	"Steady draw", "Deep quiver", "Far shot", "Hunter's eye",
	"Drillmaster", "Second wind", "Silver tongue", "Standard-bearer"]
const SKILL_TEXTS: PackedStringArray = [
	"Blows do 15% more harm", "Twice as much time to throw off whoever strikes at your guard",
	"A blow drawn all the way also hits a second enemy", "Half as much harm again to those who are almost beaten",
	"Draws a bow or a spell a quarter faster", "12 more arrows",
	"Shots fly a quarter faster", "Half as much harm again by shots to the head",
	"Your squad learns a quarter faster", "Out of a fight, your squad recovers by itself",
	"Words with lords count twice, and rivals are easier to win for a truce", "The others in your squad strike a quarter more often"]
const PER_LEVEL := 2

## From the first level to the second, and how much more each further one takes.
const FIRST_LEVEL := 250.0
const HARDER := 150.0
## What is worth something besides fighting.
const TALKED := 8.0
const KEEP_TAKEN := 150.0
const TOME_READ := 40.0

const MIGHT := 0.06
const QUICKNESS := 0.05
const PACE := 0.015
const TOUGHNESS := 0.05
const LEADING := 0.03
const CHARM := 0.04
const HEAVY := 1.15
const GUARD_TIME := 2.0
const CLEFT := 0.6
const EXECUTION := 1.5
const NEARLY_BEATEN := 0.35
const DRAW := 1.25
const ARROWS := 12
const FAR := 1.25
const EYE := 1.5
const DRILL := 1.25
const TONGUE := 2.0
const TONGUE_CHARM := 0.2
const BEARER := 1.25
## Share of its health a second, once so many seconds have passed since it was last hurt.
const WIND := 0.012
const CATCH_BREATH := 6.0
const INTERVAL := 15
## What spells by hand are paid with: how much there is, what each level adds, and what comes back each second.
const MAGICKA := 100.0
const MAGICKA_A_LEVEL := 4.0
const MAGICKA_BACK := 5.0
## What strong blows, bashes, running and warding off are paid with in person: how much there is, what each point of
## vigour adds, and what comes back each second once nothing has been spent for so many seconds.
const STAMINA := 100.0
const STAMINA_A_POINT := 10.0
const STAMINA_BACK := 24.0
const STAMINA_REST := 1.0
## Once it has run out, it has to come back this far before one may run or strike hard again.
const WINDED := 30.0


class Character:
	var level := 1
	## Towards the next level.
	var experience := 0.0
	var stat_points := 0
	var skill_points := 0
	var stats := PackedInt32Array([FIRST, FIRST, FIRST, FIRST])
	var skills: Dictionary[Skill, bool] = {}
	## What they can take into their hands besides what the soldier brings; see [Arms].
	var pack: Array[StringName] = Arms.STARTING.duplicate()
	## Two sets to change between, each what is in the right hand and in the left.
	var sets: Array[Array] = [[Arms.OWN, Arms.OWN], [Arms.OWN, Arms.OWN]]

	var magicka := MAGICKA
	var stamina := STAMINA
	## Seconds since it was last spent, and whether it ran out and hasn't yet come back far enough.
	var resting := 0.0
	var winded := false

	## How far above what everybody has.
	func above(stat: Stat) -> int:
		return stats[stat] - FIRST

	func needed() -> float:
		return FIRST_LEVEL + HARDER * (level - 1)


var _game: Match
var _characters: Dictionary[int, Character] = {}


func setup(game: Match) -> void:
	_game = game
	game.tomes.read.connect(func(player_id: int, _spell: Ability) -> void:
		if _game.entities.units_of(player_id).any(func(u: Unit) -> bool: return u.led() != null):
			earn(player_id, TOME_READ))


func of(player_id: int) -> Character:
	if not _characters.has(player_id):
		_characters[player_id] = Character.new()
	return _characters[player_id]


func has(player_id: int, skill: Skill) -> bool:
	return _characters.has(player_id) and _characters[player_id].skills.has(skill)


func earn(player_id: int, amount: float) -> void:
	if amount <= 0.0 or player_id == _game.neutral:
		return
	var character := of(player_id)
	character.experience += amount
	while character.experience >= character.needed():
		character.experience -= character.needed()
		character.level += 1
		character.stat_points += PER_LEVEL
		character.skill_points += 1
		rose.emit(player_id)
		EventBus.notice.emit(player_id, "Level %d! %d points for stats and a skill to choose" % [character.level, character.stat_points])
	changed.emit(player_id)


## The captain is dead, and the next one has to make a name for themselves again.
func fall(player_id: int) -> void:
	of(player_id).experience = 0.0
	changed.emit(player_id)


func raise(player_id: int, stat: Stat) -> void:
	var character := of(player_id)
	if character.stat_points <= 0 or character.stats[stat] >= MOST:
		return
	character.stat_points -= 1
	character.stats[stat] += 1
	_refresh(player_id)


## What that hand was told to hold in that set; see [method LedState.weapon] for what comes of it.
func held(player_id: int, which: int, left: bool) -> StringName:
	return _characters[player_id].sets[which][int(left)] if _characters.has(player_id) else Arms.OWN


func hold(player_id: int, which: int, left: bool, id: StringName) -> void:
	var known := id in [Arms.OWN, Arms.NOTHING, Arms.SHIELD] or id in of(player_id).pack or (Arms.is_spell(id) and _knows(player_id, id))
	if not known or (left and not Arms.fits_left(id)) or (not left and id in [Arms.NOTHING, Arms.SHIELD]):
		return
	of(player_id).sets[which][int(left)] = id
	changed.emit(player_id)


func _knows(player_id: int, spell: StringName) -> bool:
	return spell in Arms.spells_of(_game, player_id) or _game.entities.units_of(player_id).any(func(u: Unit) -> bool: return u.known_ability(spell) != null)


func magicka(player_id: int) -> float:
	return of(player_id).magicka


func most_magicka(player_id: int) -> float:
	return MAGICKA + MAGICKA_A_LEVEL * (of(player_id).level - 1)


## Whether there was enough.
func spend_magicka(player_id: int, amount: float) -> bool:
	if of(player_id).magicka < amount:
		return false
	of(player_id).magicka -= amount
	return true


func stamina(player_id: int) -> float:
	return of(player_id).stamina


func most_stamina(player_id: int) -> float:
	return STAMINA + STAMINA_A_POINT * of(player_id).above(Stat.VIGOUR)


## Whether it ran out a moment ago: no running and no strong blows until it has come back a little.
func is_winded(player_id: int) -> bool:
	return of(player_id).winded


## Whether there was enough, and not out of breath. Nothing is spent otherwise.
func spend_stamina(player_id: int, amount: float) -> bool:
	var c := of(player_id)
	if c.winded or c.stamina < amount:
		return false
	_use_stamina(c, amount)
	return true


## Spends as much of it as there is, and says what share of [param amount] that was.
func tire(player_id: int, amount: float) -> float:
	var c := of(player_id)
	var paid := minf(amount, c.stamina)
	_use_stamina(c, paid)
	if paid < amount:
		c.winded = true
	return paid / amount if amount > 0.0 else 1.0


func _use_stamina(c: Character, amount: float) -> void:
	c.stamina -= amount
	c.resting = 0.0
	if c.stamina <= 0.01:
		c.stamina = 0.0
		c.winded = true


## What spells by hand are multiplied by.
func sorcery(player_id: int) -> float:
	return 1.0 + MIGHT * of(player_id).above(Stat.MIGHT)


## Has a smith make it for the captain alone.
func buy(player_id: int, arm: ArmData) -> bool:
	if arm.cost == null or arm.id in of(player_id).pack:
		return false
	if arm.tier > _game.cargo.smithing(player_id):
		EventBus.notice.emit(player_id, "No smithy of yours can make that")
		return false
	var price := _game.cargo.price_of(player_id, arm.cost)
	if not _game.economy.account(player_id).spend(price):
		EventBus.notice.emit(player_id, "A %s costs %s" % [arm.display_name.to_lower(), price.describe()])
		return false
	of(player_id).pack.append(arm.id)
	changed.emit(player_id)
	return true


func can_learn(player_id: int, skill: Skill) -> bool:
	return of(player_id).skill_points > 0 and not has(player_id, skill) and is_open(player_id, skill)


## Whether the one before it is known.
func is_open(player_id: int, skill: Skill) -> bool:
	return skill % BRANCH_LENGTH == 0 or has(player_id, (skill - 1) as Skill)


func learn(player_id: int, skill: Skill) -> void:
	if not can_learn(player_id, skill):
		return
	of(player_id).skill_points -= 1
	of(player_id).skills[skill] = true
	_refresh(player_id)


# What it does -----------------------------------------------------------------------------------------------------

## What a captain's own blow or shot is multiplied by.
func harm_by(unit: Unit, attack: AttackData, target: Health = null) -> float:
	var total := 1.0 + MIGHT * of(unit.owner_id).above(Stat.MIGHT)
	if attack.projectile_speed <= 0.0 and has(unit.owner_id, Skill.HEAVY_HAND):
		total *= HEAVY
	if target and target.fraction() < NEARLY_BEATEN and has(unit.owner_id, Skill.EXECUTIONER):
		total *= EXECUTION
	return total


## What the squad's own blows are multiplied by.
func harm_by_others(unit: Unit) -> float:
	return 1.0 + LEADING * of(unit.owner_id).above(Stat.PRESENCE)


## How much faster a captain strikes and gets ready.
func quickness(player_id: int) -> float:
	return 1.0 + QUICKNESS * of(player_id).above(Stat.AGILITY)


func draw_speed(player_id: int, shoots: bool) -> float:
	return quickness(player_id) * (DRAW if shoots and has(player_id, Skill.STEADY_DRAW) else 1.0)


func pace(player_id: int) -> float:
	return 1.0 + PACE * of(player_id).above(Stat.AGILITY)


## Share of the harm to a squad that gets through to it while it is led.
func frailty(player_id: int) -> float:
	return 1.0 / (1.0 + TOUGHNESS * of(player_id).above(Stat.VIGOUR))


func quiver(player_id: int) -> int:
	return Unit.QUIVER + (ARROWS if has(player_id, Skill.DEEP_QUIVER) else 0)


## What it adds to how much rivals like a truce.
func charm(player_id: int) -> float:
	return CHARM * of(player_id).above(Stat.PRESENCE) + (TONGUE_CHARM if has(player_id, Skill.SILVER_TONGUE) else 0.0)


## What words with a lord are worth.
func eloquence(player_id: int) -> float:
	return (1.0 + CHARM * of(player_id).above(Stat.PRESENCE)) * (TONGUE if has(player_id, Skill.SILVER_TONGUE) else 1.0)


func save_state() -> Dictionary:
	var states := {}
	for player_id in _characters:
		var c := _characters[player_id]
		states[player_id] = [c.level, c.experience, c.stat_points, c.skill_points, c.stats, c.skills.keys(), c.pack, c.sets, c.magicka, c.stamina]
	return states


func load_state(states: Dictionary) -> void:
	for player_id: int in states:
		var c := of(player_id)
		c.level = states[player_id][0]
		c.experience = states[player_id][1]
		c.stat_points = states[player_id][2]
		c.skill_points = states[player_id][3]
		c.stats = states[player_id][4]
		for skill: Skill in states[player_id][5]:
			c.skills[skill] = true
		if states[player_id].size() > 6:
			c.pack.assign(states[player_id][6])
			c.sets.assign(states[player_id][7])
		if states[player_id].size() > 8:
			c.magicka = states[player_id][8]
		if states[player_id].size() > 9:
			c.stamina = states[player_id][9]


func _physics_process(delta: float) -> void:
	for player_id in _characters:
		var c := _characters[player_id]
		c.resting += delta
		if c.resting >= STAMINA_REST:
			c.stamina = minf(c.stamina + STAMINA_BACK * delta, most_stamina(player_id))
		if c.winded and c.stamina >= WINDED:
			c.winded = false
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for player_id in _characters:
		_characters[player_id].magicka = minf(magicka(player_id) + MAGICKA_BACK * delta * INTERVAL, most_magicka(player_id))
		if not has(player_id, Skill.SECOND_WIND):
			continue
		for unit in _game.entities.units_of(player_id):
			if unit.led() and unit.can_heal() and _game.time_played - unit.last_hurt >= CATCH_BREATH:
				unit.health.heal(unit.health.maximum * WIND * delta * INTERVAL)


func _refresh(player_id: int) -> void:
	for unit in _game.entities.units_of(player_id):
		if unit.led():
			unit.refresh_stats()
	changed.emit(player_id)
