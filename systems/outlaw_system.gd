class_name OutlawSystem
extends Node3D
## The last one out. When the player's last keep falls, everything they had is gone, and one soldier gets away: in first
## person only, hunted by everybody, and living off the land. There is a way back: old friends, a wagon, and a place far
## from everyone else for a new keep.
##
## Only for the player at this computer. Others who lose their last keep are out, as ever.

signal began
## Back in a keep of their own.
signal returned(keep: Building)
signal died
## Somebody swung an axe or a pick, see [constant CHOP] and [constant DIG], at something there.
signal worked(who: Unit, what: StringName, at: Vector3)

## How much the others know: they see one, they know about where, or they have no idea.
enum Alert { LOST, SEARCHING, HUNTED }

const INTERVAL := 10
## One of a squad stands no chance alone. This one is tougher than that.
const HARDENED := 5.0
## How far from the keep one comes to oneself, in metres.
const ESCAPE := Vector2(55.0, 100.0)
const PURSE := 60.0
const RATIONS := 12.0
## As much as fits on one back.
const PACK_WOOD := 60.0
const PACK_FOOD := 60.0

## A stroke with the axe takes so much of a tree, of which so much can be used, and then one has to swing again.
const STROKE := 12.0
const LOGS := 3.0
## Ore for each stroke of the pick, in a rich vein.
const LUMPS := 2.0
const SWING := 0.75
const AXE_REACH := 2.4
## How far chopping can be heard, and a tree that comes down.
const HEARD := 32.0
const CRASH := 60.0

## Seconds that a fire burns, and what a whole recovery takes in food.
const BURNS := 260.0
const HEARTY := 22.0
const PITCHING := 4.5
## How often somebody may notice smoke, how likely that is in the open, and what woods and darkness leave of that.
const SMOKE_EVERY := 25.0
const SMOKE := 0.5
const UNDER_TREES := 0.35
const AT_NIGHT := 0.5
## A wagon can't hide.
const WAGON_SEEN := 0.35

## Others see one from this far by day.
const SIGHT := 24.0
## Seconds after which they have no idea any more, and by how many metres a second they search wider until then.
const COLD := 150.0
const WIDER := 0.45
## Bounty hunters come in packs that are worth the bounty, so many seconds apart, sooner if they know where to look.
const FIRST_HUNT := 75.0
const HUNT_EVERY := 170.0
const STRAY_HUNT := 330.0
const MOST_HUNTERS := 5
const BOUNTY := 70.0
const BOUNTY_A_DAY := 45.0
const BOUNTY_A_HEAD := 14.0
const HUNTERS_FROM := Vector2(62.0, 95.0)
const LOOK_AROUND := 14.0

## Old friends: how many, how far away, how far off from a camp of theirs one can talk, and how long they take.
const FRIENDS := 4
const FRIENDS_FROM := Vector2(70.0, 210.0)
const TALKING := 3.2
const TAKES := Vector2(60.0, 110.0)
## The others need less time. One is safe from them only further away than this.
const BETRAYS := Vector2(25.0, 55.0)
const TRAP := 30.0
## What is left of their loyalty for certain, and at most. How the lords felt in the end decides what is in between.
const LEAST_LOYAL := 0.3
const MOST_LOYAL := 0.85
## How often a sign, or what others say, is right.
const TELLING := 0.78
## Of one's health, for whoever sleeps in the wrong place. And how often an innkeeper wants the bounty.
const STABBED := 0.45
const SOLD_OUT := 0.35

## Nobody near a wagon can stop one from taking it if they are further away than this, or don't notice.
const GUARDED := 11.0
const WAGON_REACH := 4.5
## A new keep: how far from any other, or a share of the map if that is less; what it takes; and how long.
const FAR := 110.0
const FAR_SHARE := 0.3
const TIMBER := 40.0
const FOUNDING := 100.0
const AT_WORK := 16.0
## Without anything left to hope for, word of another way comes after so many seconds.
const HOPE := DayNight.DAY_LENGTH / 3.0

const CHOP := &"chop"
const DIG := &"dig"
const CAMP := &"camp"
const DOUSE := &"douse"
const SLEEP := &"sleep"
const TALK := &"talk"
const WAGON := &"wagon"
const FOUND := &"found"
## Looking down this steeply means the ground at one's feet.
const DOWNWARDS := -0.55

## Whether a lost keep leads here at all. Not in sandboxes.
@export var enabled := false

var active := false
var unit_id := 0
## Match time at which it began.
var since := 0.0
## Whoever has the last keep.
var conqueror := -1
var bounty := BOUNTY
## Where they think one is, and since when. INF if they have no idea.
var trail := Vector3.INF
var trail_since := 0.0
## What stands beside a friend's camp, for what they offer: [model, where, turned about y].
const CAMP_OF: Dictionary[OldFriend.Help, Array] = {
	OldFriend.Help.WAGON: ["res://art/models/props/camp_wagon.res", Vector3(3.7, 0, -0.4), -0.35],
	OldFriend.Help.TIP: ["res://art/models/props/camp_scout.res", Vector3(-3.4, 0, -0.6), 0.5],
	OldFriend.Help.MEN: ["res://art/models/props/camp_muster.res", Vector3(4.4, 0, -1.6), -0.45],
}
## The telltale that one can see for oneself.
const HONEST_COLOURS: String = OldFriend.HONEST[1]

var friends: Array[OldFriend] = []
## Where a wagon stands that somebody told one about. INF if there is none.
var wagon_at := Vector3.INF
var wagon_id := 0
var site_id := 0
## Those who will come once there is a keep.
var comrades := 0
## What was said last, by whom, and until when it is shown.
var said := ""
var said_by := ""
var said_until := 0.0
## For the end.
var days_lasted := 0.0
var is_record := false

var _game: Match
var _hunters: Dictionary[int, bool] = {}
var _fires: Dictionary[int, float] = {}
var _next_hunt := 0.0
var _next_smoke := 0.0
var _next_swing := 0.0
var _next_search := 0.0
var _hopeless_since := 0.0
var _asleep_for := 0.0
var _keep_at := Vector3.INF
var _mood := CourtSystem.FRESH
var _figures: Dictionary[OldFriend, Node3D] = {}


func setup(game: Match) -> void:
	_game = game
	game.combat.harmed.connect(_on_harmed)


# Being one -----------------------------------------------------------------------------------------------------------

## Null unless there is one.
func unit() -> Unit:
	return _game.entities.get_unit(unit_id) if active else null


func is_outlaw(who: Unit) -> bool:
	return active and who.entity_id == unit_id


func is_active_for(player_id: int) -> bool:
	return active and player_id == Match.LOCAL_PLAYER


func toughness_of(who: Unit) -> float:
	return clampf(who.data.soldiers - 1.0, 1.0, HARDENED) if is_outlaw(who) else 1.0


func days() -> float:
	return (_game.time_played - since) / DayNight.DAY_LENGTH


func alert() -> Alert:
	if trail == Vector3.INF or _game.time_played - trail_since > COLD:
		return Alert.LOST
	return Alert.HUNTED if _game.time_played - trail_since < 4.0 else Alert.SEARCHING


## Call when the player's last keep is gone. Returns false if that is the end.
func begin() -> bool:
	if not enabled or active:
		return active
	conqueror = _find_conqueror()
	if conqueror < 0:
		return false
	var captain := _captain()
	var who := captain.own()
	if who == null or not who.data.can_be_led():
		who = null
		for other in _game.entities.units_of(Match.LOCAL_PLAYER):
			if other.data.can_be_led() and (who == null or other.squad.rank > who.squad.rank):
				who = other
	var from := _keep_at if _keep_at != Vector3.INF else _game.interiors.outside(who.global_position) if who else Vector3.ZERO
	var at: Variant = find_spot(from, ESCAPE.x, ESCAPE.y, 2, 40.0)
	if at == null:
		at = find_spot(from, ESCAPE.x * 0.4, ESCAPE.y, 0, 20.0)
	if at == null:
		return false
	captain.step_out()
	who = _alone(who, at)
	_lose_everything(who)
	_game.diplomacy.end_truces(Match.LOCAL_PLAYER)
	active = true
	unit_id = who.entity_id
	since = _game.time_played
	bounty = BOUNTY
	trail = Vector3.INF
	comrades = 0
	wagon_at = Vector3.INF
	wagon_id = 0
	site_id = 0
	said_until = 0.0
	_fires.clear()
	_next_hunt = _game.time_played + FIRST_HUNT
	_next_smoke = _game.time_played + SMOKE_EVERY
	_hopeless_since = _game.time_played
	_game.economy.refresh_income()
	who.refresh_stats()
	who.health.restore(who.health.maximum * 0.7)
	_find_friends(who.global_position)
	captain.take_over(who)
	began.emit()
	return true


## One soldier, out of the squad that was theirs, at [param at].
func _alone(who: Unit, at: Vector3) -> Unit:
	if who == null:
		who = _game.entities.spawn_unit(_game.own_unit(_game.soldier, Match.LOCAL_PLAYER), Match.LOCAL_PLAYER, at)
	who.squad.introduce(_game.faction_of(who.owner_id))
	var state := who.save_state()
	state.position = at
	state.alive = 1
	state.health = who.health.maximum / who.squad.alive
	state.horses = Unit.Horses.NONE
	state.mounts = 0
	state.alone = [false, 0]
	state.orders = []
	state.sneaking = false
	state.ability = &""
	state.weariness = minf(who.weariness, 0.3)
	_game.entities.remove(who.entity_id)
	return _game.entities.restore_unit(state)


## The army runs, and whatever stands goes to whoever took the keep.
func _lose_everything(survivor: Unit) -> void:
	for building in _game.entities.all_buildings():
		if building.owner_id == Match.LOCAL_PLAYER:
			building.garrison.release()
	for other in _game.entities.units_of(Match.LOCAL_PLAYER):
		if other != survivor:
			_game.entities.remove(other.entity_id)
	for building in _game.entities.all_buildings():
		if building.owner_id != Match.LOCAL_PLAYER:
			continue
		if building.is_complete() and not building.data.is_for_soldiers() and not building.data.is_base:
			_game.entities.change_owner(building, conqueror)
		else:
			_game.entities.remove(building.entity_id)
	var account := _game.economy.account(Match.LOCAL_PLAYER)
	account.gold = minf(account.gold, PURSE)
	account.food = minf(account.food, RATIONS)
	account.wood = 0.0
	account.ore = 0.0


func _find_conqueror() -> int:
	var best := -1
	var closest := INF
	for building in _game.entities.all_buildings():
		if building.data.is_base and building.is_complete() and building.owner_id not in [Match.LOCAL_PLAYER, _game.neutral]:
			var distance := building.global_position.distance_to(_keep_at) if _keep_at != Vector3.INF else 0.0
			if distance < closest:
				closest = distance
				best = building.owner_id
	return best


func _die() -> void:
	days_lasted = days()
	active = false
	_clear_figures()
	if get_tree().current_scene == _game and floori(days_lasted * 10.0) > Settings.longest_alone: # Tests don't count.
		is_record = true
		Settings.change(&"longest_alone", floori(days_lasted * 10.0))
	died.emit()
	_game.victory.finish(conqueror)


# What there is to do -------------------------------------------------------------------------------------------------

## What it is called and what [OutlawCommand] calls it, or empty. [param pitch] is where one looks.
func at_hand(who: Unit, pitch: float) -> Array:
	if not is_outlaw(who):
		return []
	var at := who.global_position
	var friend := friend_near(at, TALKING)
	if friend:
		match friend.state:
			OldFriend.State.KNOWN, OldFriend.State.UNHEARD: return ["speak to %s" % friend.name, TALK]
			OldFriend.State.ASKED: return ["give %s %s" % [friend.name, friend.price()], TALK]
			OldFriend.State.WAITING: return ["ask %s how it goes" % friend.name, TALK]
	var fire := fire_near(at)
	if fire and fire.is_complete() and fire.distance_to(at) < 4.0:
		if _game.day_night.is_night() and _game.rest.trouble() == "":
			return ["sleep until morning", SLEEP]
		return ["put out the fire", DOUSE]
	if _wagon_to_take(who):
		return ["take the wagon", WAGON]
	if pitch < DOWNWARDS and not who.is_riding():
		if own_wagon() and own_wagon().global_position.distance_to(at) < 12.0 and site() == null:
			return ["found a keep here (%d wood)" % roundi(TIMBER), FOUND]
		if fire == null:
			return ["pitch a camp (%d wood)" % roundi(_game.get_building_data(&"camp").cost.wood), CAMP]
	return []


## The same for what can wait.
func at_leisure(who: Unit) -> Array:
	if who.is_riding():
		return []
	if _tree_at(who) != Vector2i.MAX:
		return ["chop wood", CHOP]
	if _game.wanderer.has_vein(who):
		return ["dig for ore", DIG]
	return ["dig for ore", DIG] if not is_outlaw(who) and _vein_at(who) else []


## The player's own mine, for those right in front of it.
func _vein_at(who: Unit) -> Building:
	for building in _game.placement.buildings_around(who.global_position, AXE_REACH + 1.0):
		if building.data.income_kind == Account.Kind.ORE and building.data.takes_helpers and building.owner_id == who.owner_id and building.is_complete() and building.distance_to(who.global_position) <= AXE_REACH:
			return building
	return null


## A stroke of the pick.
func _dig(who: Unit) -> void:
	var mine := _vein_at(who)
	if (mine == null and not _game.wanderer.has_vein(who)) or not can_swing() or who.led() == null:
		return
	_next_swing = _game.time_played + SWING
	who.set_sneaking(false)
	if mine == null:
		if _game.wanderer.packs(who):
			_game.wanderer.gather(who, "ore", WandererSystem.LUMPS)
		else:
			_game.economy.account(who.owner_id).add(Account.Kind.ORE, WandererSystem.LUMPS)
		worked.emit(who, DIG, who.global_position - who.global_basis.z * 1.1 + Vector3.UP * 0.4)
		return
	_game.economy.account(who.owner_id).add(Account.Kind.ORE, LUMPS * lerpf(0.4, 1.0, mine.richness))
	worked.emit(who, DIG, who.global_position - who.global_basis.z * minf(mine.distance_to(who.global_position) + 0.2, AXE_REACH) + Vector3.UP * who.eye_height() * 0.8)


## Only [OutlawCommand] calls this.
func act(who: Unit, what: StringName) -> void:
	if _game.terrain.is_indoors(who.global_position.x):
		return
	match what:
		CHOP: _chop(who)
		DIG: _dig(who)
		CAMP: _pitch(who)
		DOUSE:
			var fire := fire_near(who.global_position)
			if fire:
				_game.entities.remove(fire.entity_id)
		SLEEP: _game.rest.sleep()
		TALK:
			var friend := friend_near(who.global_position, TALKING)
			if friend:
				_talk(friend, who)
		WAGON:
			var wagon := _wagon_to_take(who)
			if wagon:
				_take_wagon(wagon)
		FOUND: _found(who)


func _tree_at(who: Unit) -> Vector2i:
	var ahead := who.global_position - who.global_basis.z * 0.8
	var middle := Vector2i((Vector2(ahead.x, ahead.z) / PlacementSystem.CELL).floor())
	var best := Vector2i.MAX
	var closest := AXE_REACH
	for y in range(-1, 2):
		for x in range(-1, 2):
			var cell := middle + Vector2i(x, y)
			if _game.forest.has_tree(cell):
				var gap := ((_game.forest.position_of(cell) - ahead) * Vector3(1, 0, 1)).length()
				if gap < closest:
					closest = gap
					best = cell
	return best


## The side of a trunk that is towards somebody, where they hit it.
static func _face_of(trunk: Vector3, who: Unit) -> Vector3:
	var way := (who.global_position - trunk) * Vector3(1, 0, 1)
	return trunk + way.limit_length(0.35) + Vector3.UP * who.eye_height() * 0.7


func can_swing() -> bool:
	return _game.time_played >= _next_swing


func _chop(who: Unit) -> void:
	var cell := _tree_at(who)
	if cell == Vector2i.MAX or not can_swing() or who.led() == null:
		return
	_next_swing = _game.time_played + SWING
	who.set_sneaking(false)
	var at := _game.forest.position_of(cell)
	var cut := _game.forest.chop(cell, STROKE, who.global_position)
	if _game.wanderer.packs(who):
		_game.wanderer.gather(who, "wood", WandererSystem.LOGS * cut / STROKE)
		worked.emit(who, CHOP, _face_of(at, who))
		return
	if not is_outlaw(who): # It goes to the stores.
		_game.economy.account(who.owner_id).add(Account.Kind.WOOD, LOGS * cut / STROKE)
		worked.emit(who, CHOP, _face_of(at, who))
		return
	var account := _account()
	if account.wood >= PACK_WOOD:
		_tell("You can't carry any more wood")
	account.wood = minf(account.wood + LOGS * cut / STROKE, PACK_WOOD)
	worked.emit(who, CHOP, _face_of(at, who))
	_make_noise(at, HEARD if _game.forest.has_tree(cell) else CRASH)


func _pitch(who: Unit) -> void:
	var data := _game.get_building_data(&"camp")
	var cell: Variant = _free_cell(data, who, 6.0)
	if cell == null:
		_tell("There is no room for a camp here")
	elif not _account().spend(data.cost):
		_tell("A camp takes %s. Chop some first" % data.cost.describe())
	else:
		_fires[_game.entities.spawn_building(data, who.owner_id, cell, 0).entity_id] = _game.time_played + BURNS


## The closest free place in front of one's feet, or null.
func _free_cell(data: BuildingData, who: Unit, reach: float) -> Variant:
	var ahead := who.global_position - who.global_basis.z * (data.size.x * PlacementSystem.CELL / 2.0 + 0.8)
	var steps := ceili(reach / PlacementSystem.CELL)
	var best: Variant = null
	var closest := INF
	for y in range(-steps, steps + 1):
		for x in range(-steps, steps + 1):
			var at := ahead + Vector3(x, 0, y) * PlacementSystem.CELL
			var gap := at.distance_to(ahead)
			if gap >= closest or gap > reach:
				continue
			var cell := _game.placement.cells_at(data, at, 0).position
			if _game.placement.check(data, cell, 0, who.owner_id) == PlacementSystem.Result.OK:
				closest = gap
				best = cell
	return best


## Whose fire warms one there, or null.
func fire_near(at: Vector3) -> Building:
	for id: int in _fires:
		var fire := _game.entities.get_building(id)
		if fire and fire.distance_to(at) < RestSystem.CAMP_RADIUS:
			return fire
	return null


## Whether a fire is one of these, which burn by day, too.
func keeps_burning(id: int) -> bool:
	return active and _fires.has(id)


## Eats for getting back that share of one's health. False without anything to eat.
func eat(share: float) -> bool:
	var account := _account()
	if account.food < share * HEARTY:
		return false
	account.food -= share * HEARTY
	return true


# Being hunted --------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	if not active:
		_watch_home()
		_send_home()
		return
	var who := unit()
	if who == null:
		_die()
		return
	var seconds := delta * INTERVAL
	_carry(who)
	_tend_fires(who, seconds)
	_watch(who)
	_smoke()
	_hunt(who)
	_tend_friends(who, seconds)
	_work(who, seconds)
	_show_figures()


## Remembers what a fall would be about.
func _watch_home() -> void:
	if not enabled:
		return
	var keeps := _game.placement.keeps_of(Match.LOCAL_PLAYER)
	if keeps:
		_keep_at = keeps[0].global_position
		var total := 0.0
		for keep in keeps:
			total += _game.court.mood_of(keep)
		_mood = total / keeps.size()


## Whatever was picked up goes into the pack, as far as it fits.
func _carry(who: Unit) -> void:
	var account := _account()
	if who.haul:
		account.gold += who.haul.get("gold", 0.0)
		account.wood += who.haul.get("wood", 0.0)
		account.food += who.haul.get("food", 0.0)
		var rest := {}
		if who.haul.has("weapons"):
			rest.weapons = who.haul.weapons
		who.set_haul(rest)
	account.wood = minf(account.wood, PACK_WOOD)
	account.food = minf(account.food, PACK_FOOD)


func _tend_fires(who: Unit, seconds: float) -> void:
	for id: int in _fires.keys():
		var fire := _game.entities.get_building(id)
		if fire == null:
			_fires.erase(id)
		elif _game.time_played >= _fires[id] and not _game.rest.sleeping:
			_game.entities.remove(id)
			_fires.erase(id)
			_tell("The fire has burnt down")
		elif not fire.is_complete() and fire.distance_to(who.global_position) < 7.5:
			fire.add_work(seconds * fire.data.build_time / PITCHING)


## Whoever sees one tells everybody.
func _watch(who: Unit) -> void:
	if _game.terrain.is_indoors(who.global_position.x):
		return
	var at := who.global_position
	var sight := who.seen_from() if who.sneaking else SIGHT * _game.day_night.vision()
	for other in _game.combat.units_near(at, sight):
		if (other.owner_id != who.owner_id and (other.owner_id != _game.neutral or _hunters.has(other.entity_id))
				and other.health.distance_to(at) <= sight and (not who.sneaking or other.looks_at(at))):
			_give_away(at)
			return
	for building in _game.placement.buildings_around(at, sight):
		if building.owner_id not in [who.owner_id, _game.neutral] and building.is_complete() and not building.data.is_line():
			_give_away(at)
			return


## They know where to look now, more or less.
func _give_away(at: Vector3, astray := 0.0) -> void:
	trail = at + Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * randf() * astray
	trail_since = _game.time_played


func _make_noise(at: Vector3, reach: float) -> void:
	for other in _game.combat.units_near(at, reach):
		if other.owner_id != Match.LOCAL_PLAYER and (other.owner_id != _game.neutral or _hunters.has(other.entity_id)):
			_give_away(at)
			return


func _smoke() -> void:
	if _game.time_played < _next_smoke:
		return
	_next_smoke = _game.time_played + SMOKE_EVERY
	for id: int in _fires:
		var fire := _game.entities.get_building(id)
		if fire and fire.is_complete() and randf() < smoke_from(fire.global_position):
			_give_away(fire.global_position, 12.0)
	if own_wagon() and randf() < WAGON_SEEN:
		_give_away(own_wagon().global_position, 15.0)
	if site():
		_give_away(site().global_position)


## How likely somebody notices a fire there, each time they could.
func smoke_from(at: Vector3) -> float:
	return SMOKE * (UNDER_TREES if _game.forest.trees_near(at, 7.0) >= 4 else 1.0) * lerpf(1.0, AT_NIGHT, _game.day_night.darkness())


func _hunt(who: Unit) -> void:
	bounty = maxf(bounty, BOUNTY + BOUNTY_A_DAY * days())
	var out: Array[Unit] = []
	for id: int in _hunters.keys():
		var hunter := _game.entities.get_unit(id)
		if hunter:
			out.append(hunter)
		else:
			_hunters.erase(id)
	var here := _game.interiors.outside(who.global_position)
	if _game.time_played >= _next_search:
		_next_search = _game.time_played + LOOK_AROUND
		for hunter in out:
			var far := hunter.global_position.distance_to(here)
			if far > HUNTERS_FROM.y * 1.8 and not _game.fog.can_see(Match.LOCAL_PLAYER, hunter.global_position):
				_hunters.erase(hunter.entity_id)
				_game.entities.remove(hunter.entity_id)
			elif hunter.is_idle() or (alert() == Alert.HUNTED and hunter.order.state == &"AttackMove"):
				_game.entities.set_asleep(hunter, false)
				hunter.issue_order(UnitOrder.attack_move(where_to_look(hunter.entity_id, hunter.global_position)))
	if _game.time_played >= _next_hunt:
		_next_hunt = _game.time_played + (STRAY_HUNT if alert() == Alert.LOST else HUNT_EVERY)
		if out.size() < MOST_HUNTERS:
			# They may be wrong about where to begin.
			send_hunters(here if trail == Vector3.INF else trail, bounty)


## Where [param id] should look next: around the trail, further away the older it is.
func where_to_look(id: int, from: Vector3) -> Vector3:
	var middle := trail if trail != Vector3.INF else from
	var astray := 3.0 + minf(_game.time_played - trail_since, COLD * 1.5) * WIDER if trail != Vector3.INF else 40.0
	var way := Vector3.BACK.rotated(Vector3.UP, hash([id, int(_game.time_played / LOOK_AROUND)]) % 628 / 100.0)
	return _game.navigation.closest_point(_inside(middle + way * astray))


## Whether that player's own soldiers should look for one, too.
func is_wanted_by(player_id: int) -> bool:
	return active and trail != Vector3.INF and _game.time_played - trail_since < COLD and _game.diplomacy.are_enemies(player_id, Match.LOCAL_PLAYER)


## A pack worth so much, out of sight around [param near]. Returns its units.
func send_hunters(near: Vector3, worth: float, distance := HUNTERS_FROM) -> Array[Unit]:
	var pack: Array[Unit] = []
	var from: Variant = find_spot(near, distance.x, distance.y, 0, 0.0)
	if from == null:
		return pack
	var kinds: Array[UnitData] = [_game.get_unit_data(&"bandit"), _game.get_unit_data(&"sellsword")]
	if worth > 180.0:
		kinds.append(_game.rider)
	if worth > 130.0:
		kinds.append(_game.archer)
	kinds.assign(kinds.filter(func(kind: UnitData) -> bool: return kind != null))
	var left := worth
	while pack.size() < 3 and (pack.is_empty() or left >= 45.0):
		var kind: UnitData = kinds.pick_random()
		left -= kind.cost.total()
		var beside := Vector3.BACK.rotated(Vector3.UP, 2.4 * pack.size()) * sqrt(pack.size()) * 2.0
		var hunter := _game.entities.spawn_unit(kind, _game.neutral, _game.navigation.closest_point(from + beside))
		hunter.stance = Unit.Stance.AGGRESSIVE
		_hunters[hunter.entity_id] = true
		pack.append(hunter)
		hunter.issue_order(UnitOrder.attack_move(where_to_look(hunter.entity_id, near)))
	return pack


func is_hunter(id: int) -> bool:
	return _hunters.has(id)


func hunters() -> Array[Unit]:
	var out: Array[Unit] = []
	for id: int in _hunters:
		if _game.entities.get_unit(id):
			out.append(_game.entities.get_unit(id))
	return out


## Once nobody is looking.
func _send_home() -> void:
	for id: int in _hunters.keys():
		var hunter := _game.entities.get_unit(id)
		if hunter == null:
			_hunters.erase(id)
		elif not _game.fog.can_see(Match.LOCAL_PLAYER, hunter.global_position):
			_hunters.erase(id)
			_game.entities.remove(id)


func _on_harmed(attacker: Unit, _target: Health, felled: int) -> void:
	if active and attacker and attacker.entity_id == unit_id:
		bounty += BOUNTY_A_HEAD * felled


# Old friends ---------------------------------------------------------------------------------------------------------

func _find_friends(from: Vector3) -> void:
	friends.clear()
	_clear_figures()
	var callings := Array(OldFriend.CALLINGS)
	callings.shuffle()
	var kinds: Array[OldFriend.Help] = [OldFriend.Help.WAGON, OldFriend.Help.TIP, OldFriend.Help.MEN, OldFriend.Help.WAGON]
	kinds.shuffle()
	for i in FRIENDS:
		# The first one isn't far, and each knows about the next.
		var least := FRIENDS_FROM.x + (FRIENDS_FROM.y - FRIENDS_FROM.x) * i / FRIENDS
		_add_friend(kinds[i], callings[i], from, least)
	var with_wagons := friends.filter(func(f: OldFriend) -> bool: return f.help != OldFriend.Help.MEN)
	if with_wagons and not with_wagons.any(func(f: OldFriend) -> bool: return f.is_true):
		_decide(with_wagons.pick_random(), true)
	if friends:
		friends[0].state = OldFriend.State.KNOWN


func _add_friend(help: OldFriend.Help, calling: String, from: Vector3, least: float) -> OldFriend:
	var reach := minf(1.0, _game.terrain.size / 420.0)
	var at: Variant = find_spot(from, least * reach, (least + 60.0) * reach, 1, 38.0)
	if at == null:
		at = find_spot(from, 25.0, FRIENDS_FROM.y, 0, 20.0)
	if at == null:
		return null
	var friend := OldFriend.new()
	friend.name = Names.random(_game.faction_of(Match.LOCAL_PLAYER))
	friend.calling = calling
	friend.help = help
	friend.at = at
	friend.wants = [Account.Kind.GOLD, Account.Kind.GOLD, Account.Kind.FOOD, Account.Kind.WOOD].pick_random()
	friend.amount = roundi(randf_range(4, 9)) * 10 if friend.wants == Account.Kind.GOLD else 40
	_decide(friend, randf() < loyalty())
	friends.append(friend)
	return friend


## How likely an old friend still is one.
func loyalty() -> float:
	var name_left := _mood / 100.0 + _game.charm_of(Match.LOCAL_PLAYER) * 0.5 - _game.diplomacy.truces_broken_by(Match.LOCAL_PLAYER) * 0.1
	return clampf(name_left, LEAST_LOYAL, MOST_LOYAL)


func _decide(friend: OldFriend, is_true: bool) -> void:
	friend.is_true = is_true
	friend.telltale = Array(OldFriend.HONEST if is_true == (randf() < TELLING) else OldFriend.FALSE).pick_random()


func friend_near(at: Vector3, reach: float) -> OldFriend:
	for friend in friends:
		if friend.state != OldFriend.State.DONE and ((friend.at - at) * Vector3(1, 0, 1)).length() <= reach:
			return friend
	return null


func known_friends() -> Array[OldFriend]:
	return friends.filter(func(f: OldFriend) -> bool: return f.state != OldFriend.State.UNHEARD and f.state != OldFriend.State.DONE)


func _talk(friend: OldFriend, who: Unit) -> void:
	match friend.state:
		OldFriend.State.UNHEARD, OldFriend.State.KNOWN:
			friend.state = OldFriend.State.ASKED
			_say(friend, "%s But not for nothing: %s." % [OldFriend.OFFERS[friend.help], friend.price()], friend.telltale)
		OldFriend.State.ASKED:
			var account := _account()
			if account.stock(friend.wants) < friend.amount:
				_say(friend, "%s. Come back when you have it." % friend.price().capitalize())
				return
			account.add(friend.wants, -friend.amount)
			friend.state = OldFriend.State.WAITING
			var span := TAKES if friend.is_true else BETRAYS
			friend.ready_at = _game.time_played + randf_range(span.x, span.y)
			_say(friend, "Good. It takes a while. Sit down, you look tired.")
		OldFriend.State.WAITING:
			if _game.time_played < friend.ready_at or not friend.is_true:
				_say(friend, "Soon. Stay where I can find you.")
			else:
				_help(friend, who)


func _help(friend: OldFriend, who: Unit) -> void:
	friend.state = OldFriend.State.DONE
	match friend.help:
		OldFriend.Help.WAGON:
			_give_wagon(friend.at)
			_say(friend, "There it is. It is slow, and everybody will see it. Go far away from here.")
		OldFriend.Help.TIP:
			var at: Variant = find_spot(who.global_position, 45.0, 130.0, 0, 30.0)
			if at == null:
				_give_wagon(friend.at)
				_say(friend, "Never mind theirs. Take mine.")
			else:
				_park_wagon(at)
				_say(friend, "They left it by itself, or nearly. Go at night, and go quietly.")
		OldFriend.Help.MEN:
			comrades += 1
			_account().gold += 40.0
			who.arrows = _game.characters.quiver(who.owner_id)
			who.bolts = Unit.BOLTS
			_say(friend, "We will be there. Take this until then. You need it more than I do.")
	hear_of_another()


## Somebody tells one about the next. Returns false if there is nobody else.
func hear_of_another() -> bool:
	for friend in friends:
		if friend.state == OldFriend.State.UNHEARD:
			friend.state = OldFriend.State.KNOWN
			var good := friend.is_true == (randf() < TELLING)
			friend.word = "They say you can trust %s." % friend.name if good else "They say %s has been seen with the wrong people." % friend.name
			_tell("There is also %s, %s. %s" % [friend.name, friend.calling, friend.word])
			return true
	return false


func _tend_friends(who: Unit, seconds: float) -> void:
	var here := _game.interiors.outside(who.global_position)
	_asleep_for = _asleep_for + seconds if _game.rest.sleeping else 0.0
	for friend in friends:
		if friend.is_true or friend.state not in [OldFriend.State.ASKED, OldFriend.State.WAITING] or friend.at.distance_to(here) > TRAP:
			continue
		if _asleep_for > 12.0:
			_stab(who)
			_betray(friend, who, "%s stands over you with a knife" % friend.name)
		elif friend.state == OldFriend.State.WAITING and _game.time_played >= friend.ready_at:
			_betray(friend, who, "%s has sold you. They are here" % friend.name)
	if _asleep_for > 12.0 and _game.interiors.is_lodging(Match.LOCAL_PLAYER):
		_asleep_for = -INF # Once a night.
		if randf() < SOLD_OUT:
			_stab(who)
			_game.rest.wake(true)
			_give_away(here)
			_tell("The innkeeper wants the bounty")
			send_hunters(here, bounty, Vector2(20.0, 45.0))
	var hopes := own_wagon() != null or wagon_at != Vector3.INF or site() != null or friends.any(func(f: OldFriend) -> bool: return f.state != OldFriend.State.DONE)
	if hopes:
		_hopeless_since = _game.time_played
	elif _game.time_played - _hopeless_since > HOPE:
		var friend := _add_friend([OldFriend.Help.WAGON, OldFriend.Help.TIP].pick_random(), Array(OldFriend.CALLINGS).pick_random(), here, FRIENDS_FROM.x)
		if friend:
			hear_of_another()
		_hopeless_since = _game.time_played


## Never the end by itself.
func _stab(who: Unit) -> void:
	who.health.take_damage(minf(who.health.maximum * STABBED, who.health.current - 1.0) / maxf(1.0 - who.health.protection, 0.01), 0)


func _betray(friend: OldFriend, who: Unit, words: String) -> void:
	friend.state = OldFriend.State.DONE
	_game.rest.wake(true)
	_give_away(who.global_position)
	_tell(words)
	var killers := send_hunters(friend.at, maxf(bounty, 100.0), Vector2(14.0, 30.0))
	if killers.is_empty(): # They would have been seen coming.
		killers = send_hunters(friend.at, maxf(bounty, 100.0), Vector2(24.0, 60.0))
	for killer in killers:
		killer.issue_order(UnitOrder.attack(who.entity_id))
	hear_of_another()


func _say(friend: OldFriend, words: String, telltale := "") -> void:
	said_by = friend.name
	said = "\"%s\"%s" % [words, "\n" + telltale if telltale else ""]
	said_until = _game.time_played + 5.0 + words.length() * 0.05 + telltale.length() * 0.05


func _tell(words: String) -> void:
	EventBus.tell(Match.LOCAL_PLAYER, words)


# The way back --------------------------------------------------------------------------------------------------------

func own_wagon() -> Unit:
	return _game.entities.get_unit(wagon_id) if active and wagon_id else null


func site() -> Building:
	return _game.entities.get_building(site_id) if active and site_id else null


func _give_wagon(at: Vector3) -> void:
	var beside := _game.navigation.closest_point(at + Vector3(4, 0, 2))
	_lead_wagon(_game.entities.spawn_unit(_game.caravan, Match.LOCAL_PLAYER, beside))


func _lead_wagon(wagon: Unit) -> void:
	wagon_id = wagon.entity_id
	wagon_at = Vector3.INF
	wagon.issue_order(UnitOrder.follow(unit_id))


## One of theirs, with a guard or two.
func _park_wagon(at: Vector3) -> void:
	wagon_at = at
	_game.entities.spawn_unit(_game.caravan, _game.neutral, at)
	for i in 1 + int(bounty > 200.0):
		var beside := _game.navigation.closest_point(at + Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * 5.0)
		_game.entities.spawn_unit(_game.get_unit_data(&"bandit"), _game.neutral, beside)


## Somebody else's that nobody would miss at once, or null.
func _wagon_to_take(who: Unit) -> Unit:
	if own_wagon():
		return null
	for other in _game.combat.units_near(who.global_position, WAGON_REACH):
		if other.data.is_caravan and other.owner_id != who.owner_id and not _is_guarded(other, who):
			return other
	return null


func _is_guarded(wagon: Unit, who: Unit) -> bool:
	return _game.combat.units_near(wagon.global_position, GUARDED).any(func(u: Unit) -> bool:
		return u.data.attack != null and u.owner_id != who.owner_id and (not who.sneaking or (u.global_position.distance_to(who.global_position) <= who.seen_from() and u.looks_at(who.global_position))))


func _take_wagon(wagon: Unit) -> void:
	var state := wagon.save_state()
	state.owner = Match.LOCAL_PLAYER
	state.orders = []
	_game.entities.remove(wagon.entity_id)
	_lead_wagon(_game.entities.restore_unit(state))
	_tell("The wagon is yours, until they notice")


## How much further from everybody else a keep would have to be, in metres.
func too_close_by(at: Vector3) -> float:
	var closest := INF
	for building in _game.entities.all_buildings():
		if building.data.is_base and building.owner_id != Match.LOCAL_PLAYER:
			closest = minf(closest, building.distance_to(at))
	return maxf(minf(FAR, _game.terrain.size * FAR_SHARE) - closest, 0.0)


func _found(who: Unit) -> void:
	var wagon := own_wagon()
	if wagon == null or site():
		return
	var short := too_close_by(who.global_position)
	if short > 0.0:
		_tell("Too close to a keep of theirs. %d more metres" % ceili(short))
		return
	var data := _game.get_building_data(&"keep")
	var cell: Variant = _free_cell(data, who, 9.0)
	if cell == null:
		_tell("A keep needs more room than there is here")
	elif _account().wood < TIMBER:
		_tell("It takes %d wood to begin" % roundi(TIMBER))
	else:
		_account().wood -= TIMBER
		_game.entities.remove(wagon.entity_id)
		wagon_id = 0
		site_id = _game.entities.spawn_building(data, who.owner_id, cell, 0).entity_id
		_give_away(site().global_position)
		_next_hunt = minf(_next_hunt, _game.time_played + 20.0)
		_tell("Stay here until it stands. They will have seen the smoke")


func _work(who: Unit, seconds: float) -> void:
	var keep := site()
	if keep == null:
		site_id = 0
		return
	if keep.distance_to(who.global_position) > AT_WORK:
		return
	if not keep.is_complete() and keep.progress() + seconds / FOUNDING >= 1.0:
		keep.founders = 1 # Has a lord from the beginning.
	keep.add_work(seconds * keep.data.build_time / FOUNDING)
	if keep.is_complete():
		_return(keep, who)


func _return(keep: Building, who: Unit) -> void:
	if not keep.is_ruled(): # Would not count as a keep.
		keep.garrison.appoint(0)
	days_lasted = days()
	active = false
	_fires.clear()
	_clear_figures()
	friends.clear()
	_game.economy.refresh_income()
	var account := _account()
	account.gold += 150.0
	account.wood += 200.0
	account.ore += 60.0
	account.food += 120.0
	var front := keep.global_position + Vector3(0, 0, keep.footprint.size.y / 2.0 + 4.0)
	_game._spawn_row(_game.worker, who.owner_id, _game.navigation.closest_point(front), 2)
	if comrades > 0:
		_game._spawn_row(_game.soldier, who.owner_id, _game.navigation.closest_point(front + Vector3(0, 0, 3)), comrades)
	# Those who had run find their way back to who led them.
	var captain := _captain()
	captain.step_out()
	var state := who.save_state()
	state.alive = who.data.soldiers
	state.maximum = who.data.max_health
	state.health = who.data.max_health
	state.orders = []
	_game.entities.remove(who.entity_id)
	who = _game.entities.restore_unit(state)
	captain.take_over(who)
	_tell("You have a keep again, and everybody knows that you are alive")
	returned.emit(keep)


# Places --------------------------------------------------------------------------------------------------------------

## Somewhere on foot from [param near], between so many metres away, that nobody of the player's sees. With at least
## [param trees] trees around it, and nobody else's buildings within [param clear] metres. Null if there is none.
func find_spot(near: Vector3, least: float, most: float, trees: int, clear: float) -> Variant:
	var goal := _game.navigation.closest_point(near)
	for attempt in 48:
		var at := near + Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * randf_range(least, most)
		if not _game.terrain.bounds().grow(-6.0).has_point(Vector2(at.x, at.z)):
			continue
		at = _game.navigation.closest_point(at)
		at.y = _game.terrain.height_at(at.x, at.z)
		if at.distance_to(near) < least * 0.7 or at.y < Terrain.WATER_LEVEL + 0.1:
			continue
		if _game.fog.enabled and _game.fog.can_see(Match.LOCAL_PLAYER, at):
			continue
		if trees > 0 and _game.forest.trees_near(at, 9.0) < trees:
			continue
		if clear > 0.0 and _is_near_others(at, clear):
			continue
		var path := _game.navigation.find_path(at, goal)
		if path and Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() < 6.0:
			return at
	return null


func _is_near_others(at: Vector3, reach: float) -> bool:
	for building in _game.entities.all_buildings():
		if building.owner_id != Match.LOCAL_PLAYER and building.distance_to(at) < (reach if building.owner_id != _game.neutral else minf(reach, 24.0)):
			return true
	return false


func _inside(at: Vector3) -> Vector3:
	var most := _game.terrain.size / 2.0 - 6.0
	return Vector3(clampf(at.x, -most, most), at.y, clampf(at.z, -most, most))


# Those who wait ------------------------------------------------------------------------------------------------------

## A tent and somebody in front of it. Only for looks.
func _show_figures() -> void:
	for friend: OldFriend in _figures.keys():
		if friend.state == OldFriend.State.DONE or friend not in friends:
			_figures[friend].queue_free()
			_figures.erase(friend)
	for friend in friends:
		if friend.state == OldFriend.State.DONE or _figures.has(friend):
			continue
		var place := Node3D.new()
		add_child(place)
		place.global_position = Vector3(friend.at.x, _game.terrain.height_at(friend.at.x, friend.at.z), friend.at.z)
		place.rotation.y = hash(friend.name) % 628 / 100.0
		var who: UnitData = [_game.soldier, null, _game.archer][hash(friend.calling) % 3]
		# The old colours hang in the tent only where one is told so.
		var outlaw := unit()
		var colours := outlaw.owner_id if outlaw and friend.telltale == HONEST_COLOURS else _game.neutral
		_add_mesh(place, preload("res://art/models/props/friend_camp.res"), Vector3.ZERO, 0.0, 1.0, colours)
		var help: Array = CAMP_OF[friend.help]
		_add_mesh(place, load(help[0]), help[1], help[2], 1.0, colours)
		_add_mesh(place, _body(who), Vector3(0.9, 0, 1.7), -2.6, _size(who))
		if friend.help == OldFriend.Help.MEN:
			# Some of those who would come back, already there.
			for i in 2:
				var other: UnitData = [_game.soldier, _game.archer][(hash(friend.name) + i) % 2]
				_add_mesh(place, _body(other), [Vector3(-1.4, 0, 1.4), Vector3(1.5, 0, 0.3)][i], [2.2, -1.9][i], _size(other))
		_figures[friend] = place


func _body(who: UnitData) -> Mesh:
	return who.body_mesh if who else preload("res://art/models/units/villager.res")


func _size(who: UnitData) -> float:
	return who.soldier_scale if who else VillageLife.SCALE


func _add_mesh(place: Node3D, mesh: Mesh, at: Vector3, yaw: float, size: float, colours := -1) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _game.get_player_material(_game.neutral if colours < 0 else colours)
	part.position = at
	part.rotation.y = yaw
	part.scale = Vector3.ONE * size
	part.visibility_range_end = 90.0
	place.add_child(part)


func _clear_figures() -> void:
	for friend: OldFriend in _figures:
		_figures[friend].queue_free()
	_figures.clear()


func _account() -> Account:
	return _game.economy.account(Match.LOCAL_PLAYER)


func _captain() -> Captain:
	return (_game.get_node("PlayerController") as PlayerController).captain


# Saving --------------------------------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {
		active = active, unit_id = unit_id, since = since, conqueror = conqueror, bounty = bounty, trail = trail, trail_since = trail_since,
		friends = friends.map(func(f: OldFriend) -> Array: return f.save_state()), wagon_at = wagon_at, wagon_id = wagon_id, site_id = site_id,
		comrades = comrades, hunters = _hunters.keys(), fires = _fires, next_hunt = _next_hunt, keep_at = _keep_at, mood = _mood,
	}


## Before any units are there. Empty for matches from before there were outlaws.
func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	active = state.active
	unit_id = state.unit_id
	since = state.since
	conqueror = state.conqueror
	bounty = state.bounty
	trail = state.trail
	trail_since = state.trail_since
	for each: Array in state.friends:
		friends.append(OldFriend.from_state(each))
	wagon_at = state.wagon_at
	wagon_id = state.wagon_id
	site_id = state.site_id
	comrades = state.comrades
	for id: int in state.hunters:
		_hunters[id] = true
	_fires.assign(state.fires)
	_next_hunt = state.next_hunt
	_keep_at = state.keep_at
	_mood = state.mood
	_hopeless_since = _game.time_played


## There is no view from above to come back to. Call once everything is loaded.
func resume() -> void:
	if unit():
		_captain().take_over(unit())
