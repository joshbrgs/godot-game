class_name Beasts
extends Node3D
## The great monsters of the land. Three of them live in the deep woods, one of a kind each, old and strong, with a lair under rocks and roots. Each has hours at
## which it is out, a habit that makes it hard to kill, and something that it can't stand, which the notice boards know and
## which shows while fighting it. From the second night on they come for workers who are too close. Whoever kills one
## keeps a trophy of it, which is a [Technology] that no building teaches. Cockatrices nest in the foothills, and under one mountain lies the
## [Dragon], which sleeps until late.

enum Kind { MOSSBACK, HOLLOW_HART, FENWYRM, COCKATRICE, DRAGON }

const INTERVAL := 10
const IDS: Array[StringName] = [&"mossback", &"hollow_hart", &"fenwyrm", &"cockatrice", &"dragon"]
## From and until which hour each is out.
const HOURS: Dictionary[Kind, Vector2] = {Kind.MOSSBACK: Vector2(8, 19), Kind.HOLLOW_HART: Vector2(20, 5), Kind.FENWYRM: Vector2(17, 9), Kind.COCKATRICE: Vector2(6, 20), Kind.DRAGON: Vector2(0, 0)}
## What is pinned to notice boards about them.
const RUMOURS: Dictionary[Kind, String] = {
	Kind.MOSSBACK: "The hill by our clearing got up and walked off with the cow. Among trees it heals; out in the open its hide cracks. They say it can't stand witchcraft.",
	Kind.HOLLOW_HART: "A stag with no meat on it, and a light where the heart was. Arrows go right through. A hammer wouldn't. By day it has nowhere to go.",
	Kind.FENWYRM: "It spits. What it hits stays where it is. Cut it and it closes up again, so don't stop, and bring every bow you have.",
	Kind.COCKATRICE: "There are new statues up by the rocks, and we have no mason. Don't meet its eyes! Look away when it stares, go round it, and use a good blade.",
	Kind.DRAGON: "It sleeps on all the gold there ever was. Steel bolts go through its hide, from a crossbow or a ballista. Little else does, and fire makes it laugh.",
}
## What the notice boards pay for each.
const BOUNTIES: Dictionary[Kind, int] = {Kind.MOSSBACK: 450, Kind.HOLLOW_HART: 450, Kind.FENWYRM: 450, Kind.COCKATRICE: 600, Kind.DRAGON: 2500}
const KINDS_OF_HARM: PackedStringArray = ["Blades", "Arrows", "Spells", "Heavy blows"]

## How far from where somebody starts, from each other, and from everything else they live, in metres.
const FROM_STARTS := 92.0
const APART := 80.0
const ELBOW_ROOM := 30.0
## One for each so many metres that the land is wide.
const WIDTH := 256
## So many trees within [constant AMONG] are deep woods.
const AMONG := 13.0
const DEEP := 14
const AREA := Vector2(6.0, 5.0)
const DRAGONS_AREA := Vector2(11.0, 10.0)
## Where it lies, before the rocks.
const BEFORE := 4.0
const DRAGON_BEFORE := 7.0
## Cockatrices: how likely there is one on the smallest maps, and one more for each so many metres.
const NESTS := 0.65
const NEST_WIDTH := 512
## Foothills begin and end so far from where a mountain does, whose foot is up to this much further out than its size.
const FOOTHILLS := Vector2(4.0, 30.0)
const FOOT := 1.26
const SEARCHES := 2500
## The stare of a cockatrice: how often, how far, how long it takes, and how long those stay stiff who met it. One of a squad turns to stone, and
## a captain loses this share of his health. Those who look away feel nothing.
const STARES := 8.0
const STARE_REACH := 10.0
const STARE_TIME := 1.3
const STIFF := 3.5
const MEETS := 0.25
const CAPTAINS_SHARE := 0.35
const MOST_STATUES := 24
## Whoever comes this close wakes it. It gives up so far from its lair, and goes after workers within so much of it.
const WAKES := 8.0
const LEASH := 72.0
const PROWLS := 58.0
const ROAMS := 24.0
const FIRST_NIGHT := 2
## It stays up for so many seconds after the last trouble.
const STAYS_UP := 10.0
## Share of its health regained per second: in the lair, by the mossback among trees and by the fenwyrm anywhere, once
## nothing has hurt them for so many seconds.
const RESTS := 0.02
const MENDS := 0.03
const MENDS_AFTER := 4.0
## What the mossback averts among trees, besides what its hide does.
const BARK := 0.45
## Below this share of its health the hart goes home, once a night.
const FADES := 0.35
const PACK := 2
## How its hollow eyes take the heart out of soldiers close by.
const DREAD := 0.07
const DREAD_REACH := 7.0


class Beast:
	var kind := Kind.MOSSBACK
	var lair := Vector3.ZERO
	## About y, 0 being +z.
	var facing := 0.0
	## 0 once it is dead.
	var unit_id := 0
	## Who killed it, or -1.
	var slain_by := -1
	var up_until := 0.0
	var resting := true
	## The night in which it last faded, and last called its wolves.
	var faded := 0
	var called := 0
	## When it stares next, and whether it is about to.
	var stares_at := 0.0
	var staring := false
	## What everybody who fought it has been told already.
	var told: Dictionary[StringName, bool] = {}
	var model: MeshInstance3D


	func bed() -> Vector3:
		return lair + Vector3.BACK.rotated(Vector3.UP, facing) * (DRAGON_BEFORE if kind == Kind.DRAGON else BEFORE)


	func area() -> Vector2:
		return DRAGONS_AREA if kind == Kind.DRAGON else AREA


## Loaded here, as units know of everything that knows of this.
var kinds: Array[UnitData] = [load("res://data/units/mossback.tres"), load("res://data/units/hollow_hart.tres"), load("res://data/units/fenwyrm.tres"), load("res://data/units/cockatrice.tres"), load("res://data/units/dragon.tres")]
var wolf: UnitData = load("res://data/units/wolf.tres")
var all: Array[Beast] = []
## Those who met its eyes, and where they stand.
var statues: Array[Transform3D] = []
## Set while somebody turns to stone: then no body falls, and nothing is left to take.
var petrifies := false

var _game: Match
var _by_unit: Dictionary[int, Beast] = {}
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()
	game.entities.unit_lost.connect(_on_lost)
	game.combat.harmed.connect(_on_harmed)


func get_unit_data(id: StringName) -> UnitData:
	var index := IDS.find(id)
	return kinds[index] if index >= 0 else null


## Finds lairs for as many as there is room for. The same ones for the same [param map_seed].
func settle(plan: MapPlan, map_seed: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([map_seed, "beasts"])
	var order: Array = [Kind.MOSSBACK, Kind.HOLLOW_HART, Kind.FENWYRM]
	for i in dice.randi() % order.size():
		order.append(order.pop_front())
	for kind: Kind in order.slice(0, plan.land_size / WIDTH):
		var at: Variant = _find_lair(plan, kind, dice)
		if at != null:
			place(kind, at, dice.randf() * TAU)
	# After the others, which are where they were before there were any of these.
	var under: Variant = _find_foothill(plan, DRAGONS_AREA, dice)
	if under != null:
		place(Kind.DRAGON, under, _away_from_mountain(plan, under), false)
	var nests := plan.land_size / NEST_WIDTH + int(dice.randf() < NESTS)
	for i in nests:
		var at: Variant = _find_foothill(plan, AREA, dice)
		if at != null:
			place(Kind.COCKATRICE, at, _away_from_mountain(plan, at))


## The dragon's lair is there from the start, without it: [param lives] is false until it wakes.
func place(kind: Kind, at: Vector3, facing: float, lives := true) -> Beast:
	var beast := Beast.new()
	beast.kind = kind
	beast.lair = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	beast.facing = facing
	var cells := Rect2i(Vector2i(((Vector2(at.x, at.z) - beast.area() / 2.0) / PlacementSystem.CELL).floor()), Vector2i((beast.area() / PlacementSystem.CELL).ceil()))
	_game.forest.clear(cells)
	_game.scenery.clear(cells)
	var bed := beast.bed()
	_game.forest.clear(Rect2i(Vector2i((Vector2(bed.x, bed.z) / PlacementSystem.CELL).floor()) - Vector2i.ONE, Vector2i.ONE * 3))
	if kind == Kind.DRAGON: # Nothing grows where it turns around.
		_game.forest.clear(Rect2i(Vector2i((Vector2(bed.x, bed.z) / PlacementSystem.CELL).floor()) - Vector2i.ONE * 4, Vector2i.ONE * 9))
	_add(beast)
	if lives:
		rouse(beast)
	return beast


func rouse(beast: Beast) -> void:
	var unit := _game.entities.spawn_unit(kinds[beast.kind], _game.neutral, beast.bed())
	unit.stance = Unit.Stance.HOLD
	unit.rotation.y = beast.facing + PI
	unit.reset_physics_interpolation()
	beast.unit_id = unit.entity_id
	_by_unit[unit.entity_id] = beast


func is_resting(unit_id: int) -> bool:
	return _by_unit.has(unit_id) and _by_unit[unit_id].resting


func beast_of(unit_id: int) -> Beast:
	return _by_unit.get(unit_id)


func is_out(kind: Kind) -> bool:
	var hour := _game.day_night.hour()
	var hours := HOURS[kind]
	return hour >= hours.x and hour < hours.y if hours.x < hours.y else hour >= hours.x or hour < hours.y


func is_in_woods(at: Vector3) -> bool:
	return _game.stalkers.is_in_woods(at)


## Whether a lair is in the way of that.
func covers(area: Rect2) -> bool:
	return all.any(func(b: Beast) -> bool: return Rect2(b.lair.x, b.lair.z, 0, 0).grow(b.area().x / 2.0).intersects(area))


func trophy_of(kind: Kind) -> Technology:
	return _game.research.get_technology(StringName("%s_trophy" % IDS[kind]))


func save_state() -> Array:
	return all.map(func(b: Beast) -> Dictionary:
		return {kind = b.kind, lair = b.lair, facing = b.facing, unit = b.unit_id, slain_by = b.slain_by, resting = b.resting, faded = b.faded, called = b.called, told = b.told})


func load_state(states: Array) -> void:
	for state: Dictionary in states:
		var beast := Beast.new()
		beast.kind = state.kind
		beast.lair = state.lair
		beast.facing = state.facing
		beast.unit_id = state.unit
		beast.slain_by = state.slain_by
		beast.resting = state.resting
		beast.faded = state.faded
		beast.called = state.called
		beast.told.assign(state.told)
		_add(beast)
		if beast.unit_id:
			_by_unit[beast.unit_id] = beast


func _add(beast: Beast) -> void:
	all.append(beast)
	beast.model = MeshInstance3D.new()
	beast.model.mesh = load("res://art/models/nature/%s.res" % {Kind.DRAGON: "dragon_lair", Kind.COCKATRICE: "cockatrice_nest"}.get(beast.kind, "beast_lair"))
	beast.model.material_override = _game.get_player_material(_game.neutral)
	add_child(beast.model)
	beast.model.global_transform = Transform3D(Basis(Vector3.UP, beast.facing + PI).scaled(Vector3.ONE * 1.25), beast.lair + Vector3.DOWN * 0.15)
	beast.model.visible = false
	var side := 8.0 if beast.kind == Kind.DRAGON else 3.4
	_game.navigation.set_obstacle(-2000 - all.size(), Rect2(beast.lair.x - side / 2.0, beast.lair.z - side / 2.0, side, side))


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for beast in all:
		if not beast.model.visible and _game.fog.is_explored(Match.LOCAL_PLAYER, beast.lair):
			beast.model.visible = true
			if beast.unit_id and _game.fog.enabled:
				EventBus.notice.emit(Match.LOCAL_PLAYER, "Statues around a nest. They look frightened" if beast.kind == Kind.COCKATRICE else "Scorched rock, and a heap of gold. Something breathes in there" if beast.kind == Kind.DRAGON else "Bones before a hole under the roots. Something large lives here")
			elif beast.kind == Kind.DRAGON and beast.slain_by < 0 and _game.fog.enabled:
				EventBus.notice.emit(Match.LOCAL_PLAYER, "Scorched rock, and gold under it that nobody could lift. It is warm here. Something sleeps, deep down")
		var unit := _game.entities.get_unit(beast.unit_id) if beast.unit_id else null
		if unit and not unit.health.is_dead() and not (beast.kind == Kind.DRAGON and _game.dragon.is_out()):
			_live(beast, unit, INTERVAL / float(Engine.physics_ticks_per_second))


func _live(beast: Beast, unit: Unit, seconds: float) -> void:
	var now := _game.time_played
	var from_home := _flat(unit.global_position).distance_to(_flat(beast.bed()))
	if unit.last_hurt > 0.0 and now - unit.last_hurt < 1.0 or _is_disturbed(unit, WAKES if beast.resting else unit.data.sight):
		if beast.resting:
			Audio.play_at(&"growl", unit.global_position, 4.0)
			_game.entities.set_asleep(unit, false)
		beast.resting = false
		beast.up_until = now + STAYS_UP
	_mend(beast, unit, now, seconds)
	if beast.kind == Kind.HOLLOW_HART and _haunt(beast, unit):
		return
	if beast.kind == Kind.COCKATRICE and not beast.resting:
		_stare(beast, unit, now)
	if from_home > LEASH:
		beast.up_until = 0.0
		unit.stance = Unit.Stance.DEFENSIVE
		unit.issue_order(UnitOrder.move(beast.bed()))
	elif now < beast.up_until:
		if unit.order == null or unit.order.state != &"Move":
			unit.stance = Unit.Stance.AGGRESSIVE
	elif is_out(beast.kind) and _game.night_raids.danger != NightRaids.Danger.NONE:
		beast.resting = false
		_prowl(beast, unit)
	elif from_home > 3.0:
		if unit.is_idle() and not unit.mover.is_moving():
			unit.issue_order(UnitOrder.move(beast.bed()))
	else:
		beast.resting = true
		unit.stance = Unit.Stance.HOLD


func _mend(beast: Beast, unit: Unit, now: float, seconds: float) -> void:
	var among := beast.kind == Kind.MOSSBACK and is_in_woods(unit.global_position)
	unit.health.protection = BARK if among else 0.0
	if now - unit.last_hurt > MENDS_AFTER or unit.last_hurt <= 0.0:
		var rate := MENDS if among or beast.kind == Kind.FENWYRM else RESTS if beast.resting else 0.0
		unit.health.heal(unit.health.maximum * rate * seconds)


## It raises its head and looks at whoever stands before it; a moment later those are stiff who still look back.
func _stare(beast: Beast, unit: Unit, now: float) -> void:
	if now < beast.stares_at:
		return
	var before := _game.combat.units_near(unit.global_position, STARE_REACH).filter(func(u: Unit) -> bool:
		return (u.owner_id != _game.neutral and not u.health.is_dead() and not u.is_hidden() and not u.data.is_machine() and not u.data.is_boat
				and CombatSystem.ahead_of(unit, u.global_position) > MEETS))
	if before.is_empty():
		beast.staring = false
		return
	if not beast.staring:
		beast.staring = true
		beast.stares_at = now + STARE_TIME
		Audio.play_at(&"hex", unit.global_position, 4.0)
		unit.squad.gesture(&"stare", STARE_TIME)
		for other: Unit in before:
			if other.led():
				EventBus.notice.emit(other.owner_id, "It raises its head. Look away!")
		return
	beast.staring = false
	beast.stares_at = now + STARES
	for other: Unit in before:
		if CombatSystem.ahead_of(other, unit.global_position) <= MEETS:
			continue
		other.ensnare(STIFF, "You met its eyes!")
		if other.led() and other.squad.alive == 1:
			other.health.take_damage(other.health.maximum * CAPTAINS_SHARE, unit.entity_id)
		else:
			_petrify(other, unit)


## One of them, the closest but for a captain.
func _petrify(squad_of: Unit, by: Unit) -> void:
	var squad := squad_of.squad
	var index := squad.closest_to(by.global_position)
	if index == 0 and squad_of.led():
		index = squad.alive - 1
	var stands := Transform3D(squad.facing(index).orthonormalized(), squad.stands_at(index))
	petrifies = true
	squad.struck = index
	squad.struck_mount = false
	var before := squad.alive
	squad_of.health.take_damage(squad.wounds[index] + 0.01, by.entity_id)
	petrifies = false
	if is_instance_valid(squad_of) and squad.alive == before:
		return
	_tell(beast_of(by.entity_id), squad_of.owner_id, &"stone", "Turned to stone! Go round it, where it can't look at you")
	_stand_still(stands)


func _stand_still(at: Transform3D) -> void:
	statues.append(at)
	var model := MeshInstance3D.new()
	model.mesh = load("res://art/models/nature/stone_soldier.res")
	model.material_override = _game.get_player_material(_game.neutral)
	model.add_to_group(&"statues")
	add_child(model)
	model.global_transform = at
	if statues.size() > MOST_STATUES:
		statues.pop_front()
		get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"statues"))[0].queue_free()


## Wolves, dread, and being gone again. Returns whether it is gone.
func _haunt(beast: Beast, unit: Unit) -> bool:
	var night := _game.day_night.night()
	if not _game.day_night.is_night() or beast.resting:
		return false
	if unit.health.fraction() < FADES and beast.faded != night:
		beast.faded = night
		for other in _game.combat.units_near(unit.global_position, 20.0):
			if other.owner_id != _game.neutral:
				EventBus.notice.emit(other.owner_id, "The Hollow Hart is gone between two trees. It went home")
				break
		Audio.play_at(&"whisper", unit.global_position, 4.0)
		unit.clear_orders()
		unit.global_position = beast.bed()
		unit.reset_physics_interpolation()
		unit.stance = Unit.Stance.HOLD
		beast.resting = true
		beast.up_until = 0.0
		return true
	if beast.called != night and unit.health.fraction() < 0.99 and _game.time_played < beast.up_until:
		beast.called = night
		Audio.play_at(&"howl", unit.global_position, 4.0)
		for i in PACK:
			var at := _game.navigation.closest_point(unit.global_position + Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / PACK) * 7.0)
			_game.night_raids.add(_game.entities.spawn_unit(wolf, _game.neutral, at), at)
	if Engine.get_physics_frames() % (INTERVAL * 6) == 0:
		for other in _game.combat.units_near(unit.global_position, DREAD_REACH):
			if other.owner_id != _game.neutral and not other.data.is_machine() and not other.health.is_dead():
				other.nerve.shake(DREAD)
	return false


## Here and there among the trees; or to somebody who works too close by.
func _prowl(beast: Beast, unit: Unit) -> void:
	unit.stance = Unit.Stance.AGGRESSIVE
	if not unit.is_idle() or unit.mover.is_moving() or _random.randf() > 0.06:
		return
	_game.entities.set_asleep(unit, false)
	var prey := _prey_near(beast)
	if prey:
		unit.issue_order(UnitOrder.attack_move(_game.navigation.closest_point(prey.global_position)))
		return
	var at := _game.navigation.closest_point(beast.lair + Vector3.BACK.rotated(Vector3.UP, _random.randf() * TAU) * _random.randf_range(5.0, ROAMS))
	if (beast.kind == Kind.COCKATRICE or is_in_woods(at)) and _game.water.is_same_land(beast.lair, at):
		unit.issue_order(UnitOrder.attack_move(at))


func _prey_near(beast: Beast) -> Unit:
	if _game.day_night.night() < FIRST_NIGHT:
		return null
	var near := _game.combat.units_near(beast.lair, PROWLS).filter(func(u: Unit) -> bool:
		return u.owner_id != _game.neutral and u.data.can_build() and not u.is_hidden() and not u.data.is_boat and _game.water.is_same_land(beast.lair, u.global_position))
	return near[_random.randi() % near.size()] if near else null


func _is_disturbed(unit: Unit, radius: float) -> bool:
	return _game.combat.units_near(unit.global_position, radius).any(func(u: Unit) -> bool:
		return u.owner_id != _game.neutral and not u.health.is_dead() and not u.is_hidden() and not u.data.is_boat and _game.combat.is_noticed(u, _game.neutral))


## What somebody who fights it finds out.
func _on_harmed(attacker: Unit, target: Health, _felled: int) -> void:
	var beast := beast_of(target.entity_id)
	if beast == null or attacker == null or attacker.owner_id == _game.neutral or attacker.attacker.attack == null:
		return
	var unit := target.entity as Unit
	var kind := attacker.attacker.attack.kind
	var averted: float = unit.data.averts.get(kind, 0.0)
	if averted >= 0.45:
		_tell(beast, attacker.owner_id, StringName("bad_%d" % kind), "%s hardly hurt the %s" % [KINDS_OF_HARM[kind], unit.data.display_name])
	elif averted < 0.0:
		_tell(beast, attacker.owner_id, StringName("good_%d" % kind), "%s! The %s can't stand that" % [KINDS_OF_HARM[kind], unit.data.display_name])
	if beast.kind == Kind.MOSSBACK and not is_in_woods(unit.global_position):
		_tell(beast, attacker.owner_id, &"open", "Out in the open the Mossback's hide dries and cracks")


func _tell(beast: Beast, player_id: int, what: StringName, words: String) -> void:
	var key := StringName("%s_%d" % [what, player_id])
	if not beast.told.has(key):
		beast.told[key] = true
		EventBus.notice.emit(player_id, words)


func _on_lost(unit: Unit) -> void:
	var beast := beast_of(unit.entity_id)
	if beast == null:
		return
	_by_unit.erase(unit.entity_id)
	beast.unit_id = 0
	beast.resting = false
	var killer := _game.entities.get_unit(unit.last_attacker)
	if killer == null or killer.owner_id == _game.neutral:
		return
	beast.slain_by = killer.owner_id
	var trophy := trophy_of(beast.kind)
	_game.research.complete(killer.owner_id, trophy)
	for player_id in _game.player_count:
		EventBus.notice.emit(player_id, "%s: from now on %s" % [trophy.display_name, trophy.description] if player_id == killer.owner_id else "Somebody killed the %s" % unit.data.display_name)


## In the thickest woods there are, far from everybody. The fenwyrm wants water close by.
func _find_lair(plan: MapPlan, kind: Kind, dice: RandomNumberGenerator) -> Variant:
	var best: Variant = null
	var most := 0.0
	var half := plan.land_size / 2.0 - 14.0
	for attempt in 500:
		var flat := Vector2(dice.randf_range(-half, half), dice.randf_range(-half, half))
		var at := Vector3(flat.x, 0, flat.y)
		if plan.is_near_start(flat, FROM_STARTS) or plan.is_on_mountain(flat, 6.0) or _game.forest.trees_near(at, AMONG) < DEEP or not _has_room(plan, flat):
			continue
		var heights := _game.terrain.height_range(Rect2(flat - Vector2.ONE * 3.0, Vector2.ONE * 6.0))
		if heights.y - heights.x > 1.5 or heights.x < Terrain.WATER_LEVEL + 0.3 or not _game.water.is_same_land(plan.starts[0], at):
			continue
		var worth := float(_game.forest.count_near(flat, 30.0)) * dice.randf_range(0.8, 1.2)
		if kind == Kind.FENWYRM and not range(12).any(func(i: int) -> bool:
				var wet := flat + Vector2.from_angle(TAU * i / 12.0) * 20.0
				return _game.terrain.is_water(wet.x, wet.y)):
			worth *= 0.3
		if worth > most:
			most = worth
			best = at
	return best


## On level ground at the foot of a mountain, out of everybody's way. Less level, and less far away, the longer it takes to find any.
func _find_foothill(plan: MapPlan, area: Vector2, dice: RandomNumberGenerator) -> Variant:
	if plan.mountains.is_empty():
		return null
	for attempt in SEARCHES:
		var patience := 1.0 - attempt / float(SEARCHES)
		var mountain := plan.mountains[dice.randi() % plan.mountains.size()]
		var flat := Vector2(mountain.x, mountain.z) + Vector2.from_angle(dice.randf() * TAU) * (mountain.y * FOOT + area.x / 2.0 + dice.randf_range(FOOTHILLS.x, FOOTHILLS.y))
		if maxf(absf(flat.x), absf(flat.y)) > plan.land_size / 2.0 - 16.0 or plan.is_near_start(flat, lerpf(FROM_STARTS * 0.65, FROM_STARTS, patience)) or not _has_room(plan, flat):
			continue
		if _is_on_foot(plan, flat, area.x / 2.0 + 1.0):
			continue
		var heights := _game.terrain.height_range(Rect2(flat - area / 2.0, area))
		var at := Vector3(flat.x, 0, flat.y)
		if heights.y - heights.x > lerpf(4.0 if area == DRAGONS_AREA else 2.2, 1.5, patience) or heights.x < Terrain.WATER_LEVEL + 0.3 or not _game.water.is_same_land(plan.starts[0], at):
			continue
		return at
	return null


static func _is_on_foot(plan: MapPlan, at: Vector2, margin: float) -> bool:
	for mountain in plan.mountains:
		if Vector2(mountain.x, mountain.z).distance_to(at) < mountain.y * FOOT + margin:
			return true
	return false


## With the rock behind it.
static func _away_from_mountain(plan: MapPlan, at: Vector3) -> float:
	var closest := plan.mountains[0]
	for mountain in plan.mountains:
		if _flat(mountain).distance_to(_flat(at)) - mountain.y < _flat(closest).distance_to(_flat(at)) - closest.y:
			closest = mountain
	var way := _flat(at) - _flat(closest)
	return atan2(way.x, way.y)


func _has_room(plan: MapPlan, at: Vector2) -> bool:
	for places: PackedVector3Array in [plan.camps, plan.digs, plan.delves, plan.ore, plan.tomes]:
		for place in places:
			if Vector2(place.x, place.z).distance_to(at) < ELBOW_ROOM:
				return false
	for haunt in plan.haunts:
		if Vector2(haunt.x, haunt.z).distance_to(at) < MapPlan.HAUNT + ELBOW_ROOM:
			return false
	return not all.any(func(b: Beast) -> bool: return _flat(b.lair).distance_to(at) < APART)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
