class_name DigSystem
extends Node3D
## Digging for what lies buried. A camp of two caravans goes down layer by layer, for days. What it finds stays there
## until the camp is broken up, so whoever takes the camp takes that as well. Some of it had better not been
## found; see [DigSite].

signal layer_opened(site: DigSite)
signal woke(site: DigSite)

const INTERVAL := 15
## A camp this close to a site belongs to it, measured between their edges.
const REACH := 7.0
## Half the width of a site, in metres.
const HALF_SIZE := 4.0
## Hours for the first layer, and how much longer each later one takes.
const LAYER_HOURS := 8.0
const HARDER := 0.15
## What the diggers eat in an hour.
const RATION := 4.0
## Gold in a layer, more of it for each one above it, and in the last one on top of that.
const GOLD := 160.0
const DEEPER_GOLD := 140.0
const LAST_GOLD := 800.0
const ORE := 40.0
## How likely there is a tome or a weapon from the third layer on, and that some of the dead climb out.
const TOME_CHANCE := 0.4
const WEAPON_CHANCE := 0.25
const RESTLESS := 0.35
## How often it is armour or shields rather than a weapon.
const GEAR_SHARE := 0.35
## And how often a weapon is a great one for both hands; see [method Arms.named].
const GREAT_SHARE := 0.4
## For the last tome, if one knows all of them.
const PAPER_GOLD := 400.0
const GHOST_GOLD := 600.0
## The dead take the camp when nobody stands up to them for so many seconds.
const OVERRUN := 12.0
const FIGHT_RADIUS := 20.0
## Share of its health that the right preparation leaves, and of its followers.
const PREPARED := 0.45
## What the sun takes from the dead each second, as a share of their health.
const SUNBURN := 0.015
## Weapons with a name: how much harder they hit, and how much on top of that against what comes out at night.
const WEAPON_BONUS := 0.3
const BANE := 1.5
const BLADES: PackedStringArray = ["Frostbrand", "Grave Oath", "The Widow's Tooth", "Sorrowfell", "Kingsbane", "Old Mercy", "Emberwake", "Wolfsong"]
const BOWS: PackedStringArray = ["Longwinter", "The Quiet Word", "Ravensight", "Hartstring", "Dusk Caller"]

@export var wight: UnitData
@export var king: UnitData
@export var vampire: UnitData
## Joins whoever strikes off the chains.
@export var prisoner: UnitData
## By [enum DigSite.Kind]. Open ground has none.
@export var models: Array[Mesh] = []
@export var pit: Mesh

var sites: Array[DigSite] = []
var fiend: Fiend

var _game: Match
var _hungry_until := 0.0


func setup(game: Match) -> void:
	_game = game
	fiend = Fiend.new()
	fiend.name = "Fiend"
	add_child(fiend)
	fiend.setup(game, self)
	game.entities.unit_lost.connect(_pass_on)


func _exit_tree() -> void:
	DigChoice.forget_all()


## Puts one on the map. The same [param secret] always hides the same.
func place(kind: DigSite.Kind, at: Vector3, secret: int) -> DigSite:
	var site := DigSite.create(kind, Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z), secret)
	_add(site)
	return site


## The one that the camp works on. A camp in the open makes its own.
func site_of(camp: Building) -> DigSite:
	for site in sites:
		if site.camp_id == camp.entity_id:
			return site
	var site := site_near(camp.footprint)
	if site and _game.entities.get_building(site.camp_id) == null:
		site.camp_id = camp.entity_id
		return site
	return null


## The closest one that a camp there could work on, or null.
func site_near(area: Rect2) -> DigSite:
	var best: DigSite = null
	var best_gap := REACH
	for site in sites:
		var gap := _gap(site, area)
		if gap <= best_gap:
			best = site
			best_gap = gap
	return best


## Whether the camp there would have to share.
func is_taken(area: Rect2) -> bool:
	var site := site_near(area)
	return site != null and _game.entities.get_building(site.camp_id) != null


## Whether a mound or some stones stand on this spot.
func covers(area: Rect2) -> bool:
	return sites.any(func(s: DigSite) -> bool: return s.kind != DigSite.Kind.OPEN_GROUND and _area_of(s).intersects(area))


## What the camp's owner can decide now.
func choices(camp: Building) -> Array[DigChoice]:
	var found: Array[DigChoice] = []
	if not camp.data.is_dig or not camp.is_complete():
		return found
	var site := site_of(camp)
	if site == null:
		return found
	var ids: Array[StringName] = []
	match site.phase:
		DigSite.Phase.DIGGING: ids = [&"stop"]
		DigSite.Phase.STOPPED: ids = [&"dig"]
		DigSite.Phase.SEALED: ids = [&"open", &"fire", &"silver"]
		DigSite.Phase.PRISONER: ids = [&"free", &"leave"]
		DigSite.Phase.OFFERING: ids = [&"give", &"take"]
	for id in ids:
		found.append(DigChoice.of(id))
	found.append(DigChoice.of(&"break_camp"))
	return found


## Only for [DigCommand], which checks that this can be decided.
func decide(camp: Building, choice: StringName) -> void:
	var site := site_of(camp)
	if choice == &"break_camp" and is_dangerous(site):
		_tell(camp, "Nobody can load wagons while there are enemies about")
		return
	if not _game.economy.try_spend(camp.owner_id, DigChoice.of(choice).cost):
		return
	match choice:
		&"stop":
			site.phase = DigSite.Phase.STOPPED
		&"dig", &"leave":
			site.phase = DigSite.Phase.DIGGING
		&"break_camp":
			_break_camp(site, camp)
		&"open", &"fire", &"silver":
			_open(site, camp, choice)
		&"free":
			_free_prisoner(site, camp)
		&"give":
			site.phase = DigSite.Phase.DIGGING
			if not _teach(site, camp, site.random(100)):
				site.gold += GHOST_GOLD
				_tell(camp, "She has nothing left to teach you, and shows you where %d gold lies" % GHOST_GOLD)
		&"take":
			site.phase = DigSite.Phase.DIGGING
			site.gold += GHOST_GOLD
			_tell(camp, "%d gold. Around you, the dead sit up" % GHOST_GOLD)
			_wake(site, camp, [wight, wight, wight])


## Whether the dead are up, or anyone else is there who would fight.
func is_dangerous(site: DigSite) -> bool:
	var camp := _game.entities.get_building(site.camp_id)
	return _awake(site).size() > 0 or (camp != null and _game.combat.units_near(camp.global_position, FIGHT_RADIUS).any(
			func(u: Unit) -> bool: return u.owner_id != camp.owner_id and u.data.attack != null and _game.fog.can_see_unit(camp.owner_id, u)))


## For the panel.
func describe(camp: Building) -> String:
	var site := site_of(camp)
	if site == null:
		return ""
	var lines := PackedStringArray()
	lines.append("%s, %s" % [site.title(), "untouched so far" if site.depth == 0 else "one layer down" if site.depth == 1 else "%d layers down" % site.depth])
	var finds := describe_finds(site)
	if finds:
		lines[0] += ".  At the camp: " + finds
	if not _awake(site).is_empty():
		lines.append("The dead are up! Nobody digs until they lie down again")
	elif site.phase == DigSite.Phase.SEALED:
		lines.append(DigSite.SEALS[site.sleeper])
	elif site.phase == DigSite.Phase.PRISONER:
		lines.append(_prisoner_tale(site))
	elif site.phase == DigSite.Phase.OFFERING:
		lines.append("The ghost of a girl wants food for those who starved here. She will share what she knows")
	elif site.phase == DigSite.Phase.DONE:
		lines.append("There is nothing left down there")
	elif site.phase == DigSite.Phase.DIGGING and _game.economy.account(camp.owner_id).food < 1.0:
		lines.append("The diggers have nothing to eat, and wait")
	if site.clue:
		lines.append("“%s”" % site.clue)
	return "\n".join(lines)


func describe_finds(site: DigSite) -> String:
	var finds := PackedStringArray()
	if site.gold >= 1.0:
		finds.append("%d gold" % site.gold)
	if site.ore >= 1.0:
		finds.append("%d ore" % site.ore)
	for weapon in site.weapons:
		finds.append(weapon.name)
	return ", ".join(finds)


func get_unit_data(id: StringName) -> UnitData:
	for data: UnitData in [wight, king, vampire, prisoner]:
		if data and data.id == id:
			return data
	return null


## What someone with such a weapon does to [param target], on top of the usual.
static func bane(attacker: Unit, target: Unit, kind: AttackData.Kind) -> float:
	return BANE if attacker.relic_helps(kind) and (target.data.burns_in_daylight or (target.curse and target.curse.is_vampire())) else 1.0


func save_state() -> Dictionary:
	return {sites = sites.map(func(s: DigSite) -> Dictionary: return s.save_state()), fiend = fiend.save_state()}


## Call before there are any buildings.
func load_state(state: Dictionary) -> void:
	for each: Dictionary in state.sites:
		_add(DigSite.from_state(each))
	fiend.load_state(state.fiend)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var seconds := delta * INTERVAL
	for camp in _game.entities.all_buildings():
		if not camp.data.is_dig or not camp.is_complete():
			continue
		var site := site_of(camp)
		if site == null:
			site = place(DigSite.Kind.OPEN_GROUND, camp.global_position, randi())
			site.camp_id = camp.entity_id
		_tend(site, camp, seconds)
	for site in sites:
		_burn(site, seconds)
		_show(site)


func _tend(site: DigSite, camp: Building, seconds: float) -> void:
	if site.awake:
		_check_overrun(site, camp, seconds)
		return
	if camp.owner_id == _game.neutral:
		return
	_hand_out(site, camp)
	if site.phase != DigSite.Phase.DIGGING:
		return
	var hours := seconds / DayNight.DAY_LENGTH * 24.0
	var account := _game.economy.account(camp.owner_id)
	if account.food < RATION * hours:
		if _game.time_played >= _hungry_until:
			_hungry_until = _game.time_played + 60.0
			_tell(camp, "The diggers have nothing to eat, and wait")
		return
	account.food -= RATION * hours
	site.progress += hours / (LAYER_HOURS * (1.0 + HARDER * site.depth))
	if site.progress >= 1.0:
		_finish_layer(site, camp)


func _finish_layer(site: DigSite, camp: Building) -> void:
	site.progress = 0.0
	site.depth += 1
	var random := site.random(site.depth)
	var last := site.depth == site.layers()
	var riches := DigSite.RICHES[site.kind]
	site.gold += roundf(((GOLD + DEEPER_GOLD * (site.depth - 1)) * random.randf_range(0.75, 1.25) + (LAST_GOLD if last else 0.0)) * riches)
	site.ore += roundf(ORE * site.depth * riches)
	site.clue = "" if last else site.tale()
	_tell(camp, "%s, layer %d. %s" % [site.title(), site.depth, "That was the last of it" if last else site.clue])
	if site.kind != DigSite.Kind.OPEN_GROUND:
		if last or (site.depth >= 3 and random.randf() < WEAPON_CHANCE):
			_find_weapon(site, camp, random)
		if (last or site.depth >= 3) and random.randf() < TOME_CHANCE and not _teach(site, camp, random):
			site.gold += PAPER_GOLD
	if not site.is_known:
		_spread_word(site, camp)
	layer_opened.emit(site)
	if last:
		site.phase = DigSite.Phase.DONE
		_tell(camp, "The dig is finished. Break camp and bring home what they found")
	elif site.depth == site.layers() - 1 and site.sleeper != DigSite.Sleeper.NOBODY and not site.is_opened:
		site.phase = DigSite.Phase.SEALED
		_tell(camp, "%s The diggers wait for your word" % DigSite.SEALS[site.sleeper])
	elif site.event != DigSite.Event.NOTHING and site.depth == site.event_after:
		site.phase = DigSite.Phase.PRISONER if site.event == DigSite.Event.PRISONER else DigSite.Phase.OFFERING
		_tell(camp, "Someone is down there, and speaks. The diggers wait for your word")
	elif site.depth >= 2 and random.randf() < RESTLESS:
		_tell(camp, "Something climbs out of the dig!")
		_wake(site, camp, [wight] if site.depth < 3 else [wight, wight])


func _open(site: DigSite, camp: Building, how: StringName) -> void:
	site.phase = DigSite.Phase.DIGGING
	site.is_opened = true
	var is_vampire := site.sleeper == DigSite.Sleeper.VAMPIRE
	var suits := how == (&"silver" if is_vampire else &"fire")
	var who: Array[UnitData] = [vampire]
	if not is_vampire:
		who = [wight, wight, wight, wight]
		if site.sleeper == DigSite.Sleeper.KING:
			who = [king, wight, wight, wight]
		if suits:
			who.resize(who.size() - 2)
	var units := _wake(site, camp, who)
	if suits:
		for unit in units:
			unit.health.restore(unit.health.maximum * PREPARED)
	if is_vampire:
		_tell(camp, "The silver holds it: an ancient vampire!" if suits else "The lid is thrown off. An ancient vampire is awake!")
		if units:
			fiend.rise(units[0], camp.owner_id, suits)
	else:
		_tell(camp, "What is left of them crawls out of the smoke" if suits else "The dead rise!" if site.sleeper == DigSite.Sleeper.WIGHTS else "The Barrow King rises!")


func _prisoner_tale(site: DigSite) -> String:
	if site.sleeper == DigSite.Sleeper.VAMPIRE:
		return "Somebody in chains asks, very politely, to be let out. Your torches throw no shadow behind them"
	return "Somebody in chains shivers, asks for bread, and wants to know who is king now"


func _free_prisoner(site: DigSite, camp: Building) -> void:
	site.phase = DigSite.Phase.DIGGING
	var beside := _way_out(site, camp, 0)
	if site.sleeper != DigSite.Sleeper.VAMPIRE:
		_game.entities.spawn_unit(prisoner, camp.owner_id, beside)
		_tell(camp, "They were locked in here by those who robbed the place, and swear to serve you")
		return
	site.sleeper = DigSite.Sleeper.NOBODY # The one behind the door was this one.
	_tell(camp, "“You are too kind.” And then there is nobody there")
	fiend.escape(site.position, camp.owner_id, 1.0)


## Sends them out of the ground. They stay until somebody deals with them.
func _wake(site: DigSite, camp: Building, who: Array[UnitData]) -> Array[Unit]:
	var units: Array[Unit] = []
	for i in who.size():
		var unit := _game.entities.spawn_unit(who[i], _game.neutral, _way_out(site, camp, i))
		unit.stance = Unit.Stance.AGGRESSIVE
		unit.issue_order(UnitOrder.attack_move(camp.approach_point(unit.global_position, 1.5)))
		site.awake.append(unit.entity_id)
		units.append(unit)
	site.unopposed = 0.0
	woke.emit(site)
	return units


func _way_out(site: DigSite, camp: Building, index: int) -> Vector3:
	var away := (site.position - camp.global_position) * Vector3(1, 0, 1)
	var from := camp.global_position + (away.normalized() if away.length() > 1.0 else Vector3.BACK) * 6.0
	return _game.navigation.closest_point(from + Vector3.BACK.rotated(Vector3.UP, 2.4 * index) * sqrt(index) * 1.8)


func _awake(site: DigSite) -> Array[Unit]:
	var units: Array[Unit] = []
	for id: int in site.awake.duplicate():
		var unit := _game.entities.get_unit(id)
		if unit and not fiend.is_away(id):
			units.append(unit)
		else:
			site.awake.erase(id)
	return units


func _check_overrun(site: DigSite, camp: Building, seconds: float) -> void:
	var dead := _awake(site)
	if dead.is_empty():
		if camp.owner_id != _game.neutral:
			_tell(camp, "It is quiet again at the dig")
		return
	if camp.owner_id == _game.neutral:
		return
	var defended := _game.combat.units_near(camp.global_position, FIGHT_RADIUS).any(func(u: Unit) -> bool:
		return u.owner_id == camp.owner_id and u.data.attack != null)
	site.unopposed = 0.0 if defended else site.unopposed + seconds
	if site.unopposed >= OVERRUN:
		_tell(camp, "The dead hold your dig, and all that was found there")
		_game.entities.change_owner(camp, _game.neutral)


## Those who come out to fight while the sun is up. Otherwise they stay below.
func _burn(site: DigSite, seconds: float) -> void:
	if site.awake.is_empty() or _game.day_night.is_night():
		return
	for unit in _awake(site):
		if not _game.combat.units_near(unit.global_position, FIGHT_RADIUS).any(func(u: Unit) -> bool: return u.owner_id != _game.neutral):
			continue
		unit.health.take_damage(unit.health.maximum * SUNBURN * seconds, 0)


## The finds go onto the wagons, half on each, and have to be brought home.
func _break_camp(site: DigSite, camp: Building) -> void:
	var owner := camp.owner_id
	var finds := describe_finds(site)
	var wagon := _game.caravan
	var share := 1.0 / camp.data.caravans
	for i in camp.data.caravans:
		var beside := camp.approach_point(camp.global_position + Vector3.BACK.rotated(Vector3.UP, i * 1.2) * 20.0, wagon.radius + 0.5)
		var unit := _game.entities.spawn_unit(wagon, owner, _game.navigation.closest_point(beside))
		_game.cargo.load_up(unit, {gold = site.gold * share, ore = site.ore * share, weapons = site.weapons.duplicate() if i == 0 else []})
	site.gold = 0.0
	site.ore = 0.0
	site.weapons.clear()
	site.camp_id = 0
	site.phase = DigSite.Phase.DIGGING if site.phase == DigSite.Phase.STOPPED else site.phase
	_tell(camp, "On the wagons: %s. It is yours once they reach a keep" % finds if finds else "They pack up with nothing to show for it")
	_game.entities.remove(camp.entity_id)


## Everyone else learns where it is.
func _spread_word(site: DigSite, camp: Building) -> void:
	site.is_known = true
	var faction := _game.faction_of(camp.owner_id)
	for player_id in _game.player_count:
		if player_id == camp.owner_id:
			continue
		_game.fog.explore(player_id, camp.global_position, 14.0)
		_game.fog.remember(player_id, camp)
		EventBus.notice.emit(player_id, "Word gets around: %s found something, and are digging for more. It is on your map" % (faction.display_name if faction else "others"))


# Weapons ----------------------------------------------------------------------------------------------------------

## A weapon with a name, or armour that nobody makes any more. Never the same twice; empty once all of them are found.
func find_relic(random: RandomNumberGenerator) -> Dictionary:
	var taken := _taken()
	var old := CargoSystem.GEAR.filter(func(g: GearData) -> bool: return g.is_rare() and not taken.has(g.display_name))
	if old and random.randf() < GEAR_SHARE:
		var gear: GearData = old[random.randi() % old.size()]
		return gear.item()
	var great := find_great(random) if random.randf() < GREAT_SHARE else {}
	if great:
		return great
	var is_bow := random.randf() < 0.35
	return _find_named(BOWS if is_bow else BLADES, AttackData.Kind.ARROW if is_bow else AttackData.Kind.BLADE, random)


## One of those for both hands, or empty.
func find_great(random: RandomNumberGenerator) -> Dictionary:
	var taken := _taken()
	var free := Arms.named().filter(func(a: ArmData) -> bool: return not taken.has(a.display_name))
	return Arms.item(free[random.randi() % free.size()]) if free else {}


## What the lord of a great house has above the hearth: a bow for archers, and nothing for mages.
func find_heirloom(kind: AttackData.Kind, random: RandomNumberGenerator) -> Dictionary:
	match kind:
		AttackData.Kind.BLADE: return find_great(random)
		AttackData.Kind.ARROW: return _find_named(BOWS, kind, random)
	return {}


func _find_named(names: PackedStringArray, kind: AttackData.Kind, random: RandomNumberGenerator) -> Dictionary:
	var taken := _taken()
	var free := Array(names).filter(func(each: String) -> bool: return not taken.has(each))
	return {name = free[random.randi() % free.size()], kind = kind} if free else {}


## Every name that somebody somewhere has already.
func _taken() -> Dictionary:
	var taken := {}
	for building in _game.entities.all_buildings():
		taken[building.garrison.lord.get("relic", {}).get("name", "")] = true
	for unit in _game.entities.all_units():
		taken[unit.relic.get("name", "")] = true
		for slot in unit.gear:
			taken[unit.worn(slot).display_name] = true
		for weapon: Dictionary in unit.haul.get("weapons", []):
			taken[weapon.name] = true
	for each in sites:
		for weapon in each.weapons:
			taken[weapon.name] = true
	for player_id in _game.player_count:
		for weapon: Dictionary in _game.cargo.armoury(player_id):
			taken[weapon.name] = true
	for called in _game.spoils.names():
		taken[called] = true
	return taken


func _find_weapon(site: DigSite, camp: Building, random: RandomNumberGenerator) -> void:
	var found := find_relic(random)
	if found:
		site.weapons.append(found)
		_tell(camp, ("Nobody makes this any more: %s" if found.has("gear") else "A weapon with a name on it: %s") % found.name)
		_hand_out(site, camp)


## Whoever guards the camp may as well use what lies there.
func _hand_out(site: DigSite, camp: Building) -> void:
	for weapon: Dictionary in site.weapons.duplicate():
		var bearer := best_bearer(weapon, _game.combat.units_near(camp.global_position, FIGHT_RADIUS).filter(
				func(u: Unit) -> bool: return u.owner_id == camp.owner_id))
		if bearer:
			site.weapons.erase(weapon)
			arm(bearer, weapon)


## The most seasoned of them who can use it, or null.
func best_bearer(weapon: Dictionary, units: Array[Unit]) -> Unit:
	var best: Unit = null
	for unit in units:
		if can_bear(unit, weapon) and (best == null or unit.squad.experience > best.squad.experience):
			best = unit
	return best


func can_bear(unit: Unit, weapon: Dictionary) -> bool:
	var slot := CargoSystem.slot_of(weapon)
	return (unit.relic.is_empty() if slot == GearData.Slot.WEAPON else unit.worn(slot) == null) and suits(unit, weapon)


## Whether it would know how to use that.
func suits(unit: Unit, weapon: Dictionary) -> bool:
	if weapon.has("gear") and not CargoSystem.fits(unit, CargoSystem.get_gear(weapon.gear)):
		return false
	return (unit.owner_id != _game.neutral and not unit.health.is_dead() and unit.data.lifetime <= 0.0
			and (unit.data.can_be_led() or unit.data.is_lord) and (weapon.has("gear") or unit.data.attack.kind == weapon.kind))


## Works for armour and shields too.
func arm(unit: Unit, weapon: Dictionary) -> void:
	if weapon.has("gear"):
		var gear := CargoSystem.get_gear(weapon.gear)
		unit.wear(gear.slot, gear)
		EventBus.notice.emit(unit.owner_id, "%s: %s" % [unit.data.display_name, gear.display_name])
		return
	unit.relic = weapon
	unit.refresh_stats()
	unit.squad.introduce(_game.faction_of(unit.owner_id))
	EventBus.notice.emit(unit.owner_id, "%s of the %s carries %s now" % [unit.squad.names[0], unit.data.display_name, weapon.name])


## To whoever struck the bearer down, or to a friend nearby.
## Armour that a smith can make again is left where it lies, if there is anything left of it.
func _pass_on(unit: Unit) -> void:
	var left: Array[Dictionary] = []
	if unit.relic:
		left.append(unit.relic)
	for slot in unit.gear:
		if unit.worn(slot).is_rare():
			left.append(unit.worn(slot).item())
		elif randf() < SpoilsSystem.INTACT:
			_game.spoils.drop(unit.global_position, {weapons = [unit.worn(slot).item()]})
	unit.relic = {}
	unit.gear.clear()
	for item in left:
		_pass(unit, item)


func _pass(unit: Unit, weapon: Dictionary) -> void:
	var killer := _game.entities.get_unit(unit.last_attacker)
	if killer and killer.owner_id != unit.owner_id and can_bear(killer, weapon):
		EventBus.notice.emit(unit.owner_id, "%s has fallen into the hands of the enemy" % weapon.name)
		arm(killer, weapon)
		return
	var friend := best_bearer(weapon, _game.combat.units_near(unit.global_position, FIGHT_RADIUS).filter(
			func(u: Unit) -> bool: return u != unit and u.owner_id == unit.owner_id))
	if friend:
		arm(friend, weapon)
	else:
		EventBus.notice.emit(unit.owner_id, "%s lies where they fell" % weapon.name)
		_game.spoils.drop(unit.global_position, {weapons = [weapon]})


# Sites ------------------------------------------------------------------------------------------------------------

## False if they know every spell there is.
func _teach(_site: DigSite, camp: Building, random: RandomNumberGenerator) -> bool:
	var unknown := _game.tomes.spells.filter(func(s: Ability) -> bool: return not _game.tomes.knows(camp.owner_id, s))
	if unknown.is_empty():
		return false
	_game.tomes.learn(camp.owner_id, unknown[random.randi() % unknown.size()])
	return true


func _tell(camp: Building, text: String) -> void:
	EventBus.notice.emit(camp.owner_id, text)


func _area_of(site: DigSite) -> Rect2:
	return Rect2(site.position.x, site.position.z, 0, 0).grow(HALF_SIZE)


func _gap(site: DigSite, area: Rect2) -> float:
	var own := _area_of(site)
	if site.kind == DigSite.Kind.OPEN_GROUND:
		own = Rect2(own.get_center(), Vector2.ZERO)
	var apart := (area.get_center() - own.get_center()).abs() - (area.size + own.size) / 2.0
	return apart.max(Vector2.ZERO).length()


func _add(site: DigSite) -> void:
	sites.append(site)
	if site.kind == DigSite.Kind.OPEN_GROUND:
		return
	var cells := Rect2i(Vector2i((_area_of(site).position / PlacementSystem.CELL).round()), Vector2i.ONE * int(HALF_SIZE * 2.0 / PlacementSystem.CELL))
	_game.scenery.clear(cells)
	if site.kind != DigSite.Kind.STONES: # One can walk between those.
		_game.navigation.set_obstacle(-1000 - sites.size(), _area_of(site).grow(-0.8))
	site.model = _model(models[site.kind], site.position)
	site.model.rotation.y = PI / 2.0 * (site.secret % 4)
	site.pit = _model(pit, Vector3.ZERO)
	site.pit.reparent(site.model, false)


func _model(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = _game.get_player_material(_game.neutral)
	made.position = at
	add_child(made)
	return made


func _show(site: DigSite) -> void:
	if site.model == null:
		return
	site.model.visible = _game.fog.is_explored(Match.LOCAL_PLAYER, site.position)
	site.pit.visible = site.depth > 0 or site.progress > 0.2
	site.pit.scale = Vector3.ONE * (0.6 + 0.4 * minf(site.depth / 3.0, 1.0))
