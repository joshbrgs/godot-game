class_name SectionCommand
extends Command
## An order for whole sections of an army, from above or shouted by a captain. Each section keeps to its own shape, and they
## line up as an army does: foot in front, archers behind them, horse on the wings, engines at the back. See [Sections] and
## [ArmyFormation].

enum What { ASSIGN, FORM, GO, FOLLOW, CHARGE, HOLD, ADVANCE, FALL_BACK }

## How far they go at once when told to advance or fall back.
const STEP := 15.0
## So far behind whom they follow.
const BEHIND := 4.0
## How far they look for somebody to charge at.
const SIGHT := 90.0
## Nobody can charge in these.
const STANDS: Array[ArmyFormation.Shape] = [ArmyFormation.Shape.SHIELD_WALL, ArmyFormation.Shape.CIRCLE, ArmyFormation.Shape.BLOCK]

var unit_ids: PackedInt32Array
var what: What
## Where to go, and which way to face there; zero for the way they are going.
var target := Vector3.ZERO
var facing := Vector3.ZERO
var queued := false
## To fight whomever they meet on the way.
var aggressive := false
## For [constant What.FORM].
var shape := ArmyFormation.Shape.LINE
## The section to join, or whom to follow.
var number := 0


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_what: What) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	what = p_what


func execute(game: Match) -> void:
	var units := own_units(game, unit_ids).filter(Sections.marches)
	if units.is_empty():
		return
	var middle := Vector3.ZERO
	for unit: Unit in units:
		middle += unit.global_position / units.size()
	match what:
		What.ASSIGN:
			for unit: Unit in units:
				unit.section = clampi(number, 1, Sections.COUNT)
		What.FORM:
			for section: int in Sections.sort(units):
				game.sections.set_shape(player_id, section, shape)
			_form_up(game, units, middle, facing if facing else _faces(units))
		What.GO:
			_form_up(game, units, target, facing if facing else (target - middle) * Vector3(1, 0, 1))
		What.ADVANCE, What.FALL_BACK:
			var way := facing if facing else _faces(units)
			_form_up(game, units, middle + way.normalized() * (STEP if what == What.ADVANCE else -STEP), way)
		What.FOLLOW:
			var places := ArmyFormation.field(_groups(game, units), Vector3.BACK * BEHIND, Vector3.FORWARD)
			for unit: Unit in units:
				unit.issue_order(UnitOrder.follow(number))
				unit.squad.set_files(places[unit.entity_id].files, places[unit.entity_id].turns)
				unit.set_shape(game.sections.shape_of(player_id, Sections.of(unit)))
				unit.march_at = places[unit.entity_id].at
		What.HOLD:
			for unit: Unit in units:
				var files := unit.squad.files()
				var shape_now := unit.shape
				unit.clear_orders()
				unit.set_shape(shape_now)
				unit.squad.set_files(files)
				unit.stance = Unit.Stance.HOLD
				unit.spot = unit.global_position
		What.CHARGE:
			_charge(game, units, middle)


## Everybody at the enemy nearest to them, keeping abreast of each other rather than all at one.
func _charge(game: Match, units: Array, middle: Vector3) -> void:
	for unit: Unit in units:
		if unit.data.attack == null:
			continue
		var foe := _nearest(game, unit.global_position)
		if foe == null:
			continue
		unit.set_sneaking(false)
		unit.stance = Unit.Stance.AGGRESSIVE
		var aside := ((unit.global_position - middle) * Vector3(1, 0, 1)).limit_length(6.0) * 0.5
		unit.issue_order(UnitOrder.attack_move(game.navigation.closest_point(foe.global_position + aside)))
		var shape_now := game.sections.shape_of(player_id, Sections.of(unit))
		if shape_now not in STANDS:
			unit.set_shape(shape_now)


func _nearest(game: Match, from: Vector3) -> Unit:
	var best: Unit = null
	for other in game.combat.units_near(from, SIGHT):
		if (game.combat.are_enemies(other.owner_id, player_id) and not other.is_hidden() and not other.health.is_dead() and game.combat.is_noticed(other, player_id)
				and game.fog.is_known(player_id, other.health) and (best == null or other.global_position.distance_to(from) < best.global_position.distance_to(from))):
			best = other
	return best


func _faces(units: Array) -> Vector3:
	var sum := Vector3.ZERO
	for unit: Unit in units:
		sum -= unit.global_basis.z * Vector3(1, 0, 1)
	return sum if sum.length() > 0.3 else Vector3.FORWARD


func _form_up(game: Match, units: Array, at: Vector3, way: Vector3) -> void:
	var forward := (way * Vector3(1, 0, 1)).normalized() if (way * Vector3(1, 0, 1)).length() > 0.05 else Vector3.FORWARD
	form_up(game, _groups(game, units), at, forward, queued, aggressive)


## Those units by section, each with its shape.
func _groups(game: Match, units: Array) -> Array[Array]:
	var groups: Array[Array] = []
	var sorted := Sections.sort(Array(units, TYPE_OBJECT, &"CharacterBody3D", Unit))
	for section: int in range(1, Sections.COUNT + 1):
		if sorted.has(section):
			groups.append([sorted[section], game.sections.shape_of(player_id, section)])
	return groups


## Sends those groups, each an array of units and their shape, to stand there together, facing [param forward].
static func form_up(game: Match, groups: Array[Array], at: Vector3, forward: Vector3, later: bool, fights: bool) -> void:
	var places := ArmyFormation.field(groups, at, forward)
	for group in groups:
		var together: Array[Unit] = []
		for unit: Unit in group[0]:
			var place := places[unit.entity_id]
			var spot := game.navigation.clamp_to_navmesh(place.at, unit.owner_id)
			unit.issue_order(UnitOrder.attack_move(spot) if fights and unit.data.attack else UnitOrder.move(spot), later)
			if later:
				continue
			unit.squad.set_files(place.files, place.turns)
			unit.spot = spot
			unit.faces = forward
			unit.mover.slips = true
			if unit.stance == Unit.Stance.HOLD and fights:
				unit.stance = Unit.Stance.DEFENSIVE
			unit.set_shape(group[1])
			together.append(unit)
		if together:
			game.marches.begin(together)
