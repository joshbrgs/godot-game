class_name Beasts
extends Node3D
## The monsters of the deep woods: one of a kind each, old and strong, with a lair under rocks and roots. Each has hours at
## which it is out, a habit that makes it hard to kill, and something that it can't stand, which the notice boards know and
## which shows while fighting it. From the second night on they come for workers who are too close. Whoever kills one
## keeps a trophy of it, which is a [Technology] that no building teaches.

enum Kind { MOSSBACK, HOLLOW_HART, FENWYRM }

const INTERVAL := 10
const IDS: Array[StringName] = [&"mossback", &"hollow_hart", &"fenwyrm"]
## From and until which hour each is out.
const HOURS: Dictionary[Kind, Vector2] = {Kind.MOSSBACK: Vector2(8, 19), Kind.HOLLOW_HART: Vector2(20, 5), Kind.FENWYRM: Vector2(17, 9)}
## What is pinned to notice boards about them.
const RUMOURS: Dictionary[Kind, String] = {
	Kind.MOSSBACK: "The hill by our clearing got up and walked off with the cow. Among trees it heals; out in the open its hide cracks. They say it can't stand witchcraft.",
	Kind.HOLLOW_HART: "A stag with no meat on it, and a light where the heart was. Arrows go right through. A hammer wouldn't. By day it has nowhere to go.",
	Kind.FENWYRM: "It spits. What it hits stays where it is. Cut it and it closes up again, so don't stop, and bring every bow you have.",
}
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
## Where it lies, before the rocks.
const BEFORE := 4.0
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
	## What everybody who fought it has been told already.
	var told: Dictionary[StringName, bool] = {}
	var model: MeshInstance3D


	func bed() -> Vector3:
		return lair + Vector3.BACK.rotated(Vector3.UP, facing) * BEFORE


## Loaded here, as units know of everything that knows of this.
var kinds: Array[UnitData] = [load("res://data/units/mossback.tres"), load("res://data/units/hollow_hart.tres"), load("res://data/units/fenwyrm.tres")]
var wolf: UnitData = load("res://data/units/wolf.tres")
var all: Array[Beast] = []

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


func place(kind: Kind, at: Vector3, facing: float) -> Beast:
	var beast := Beast.new()
	beast.kind = kind
	beast.lair = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	beast.facing = facing
	var cells := Rect2i(Vector2i(((Vector2(at.x, at.z) - AREA / 2.0) / PlacementSystem.CELL).floor()), Vector2i((AREA / PlacementSystem.CELL).ceil()))
	_game.forest.clear(cells)
	_game.scenery.clear(cells)
	var bed := beast.bed()
	_game.forest.clear(Rect2i(Vector2i((Vector2(bed.x, bed.z) / PlacementSystem.CELL).floor()) - Vector2i.ONE, Vector2i.ONE * 3))
	_add(beast)
	var unit := _game.entities.spawn_unit(kinds[kind], _game.neutral, bed)
	unit.stance = Unit.Stance.HOLD
	unit.rotation.y = facing + PI
	unit.reset_physics_interpolation()
	beast.unit_id = unit.entity_id
	_by_unit[unit.entity_id] = beast
	return beast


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
	return all.any(func(b: Beast) -> bool: return Rect2(b.lair.x, b.lair.z, 0, 0).grow(AREA.x / 2.0).intersects(area))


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
	beast.model.mesh = load("res://art/models/nature/beast_lair.res")
	beast.model.material_override = _game.get_player_material(_game.neutral)
	add_child(beast.model)
	beast.model.global_transform = Transform3D(Basis(Vector3.UP, beast.facing + PI).scaled(Vector3.ONE * 1.25), beast.lair + Vector3.DOWN * 0.15)
	beast.model.visible = false
	var side := 3.4
	_game.navigation.set_obstacle(-2000 - all.size(), Rect2(beast.lair.x - side / 2.0, beast.lair.z - side / 2.0, side, side))


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for beast in all:
		if not beast.model.visible and _game.fog.is_explored(Match.LOCAL_PLAYER, beast.lair):
			beast.model.visible = true
			if beast.unit_id and _game.fog.enabled:
				EventBus.notice.emit(Match.LOCAL_PLAYER, "Bones before a hole under the roots. Something large lives here")
		var unit := _game.entities.get_unit(beast.unit_id) if beast.unit_id else null
		if unit and not unit.health.is_dead():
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
	if is_in_woods(at) and _game.water.is_same_land(beast.lair, at):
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
