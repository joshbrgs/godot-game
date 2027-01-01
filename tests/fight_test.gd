class_name FightTest
extends MatchTest
## What tests of fights in person have in common.

var _parts: Array[HurtBoxes.Part] = []
var _harmed: Array[Unit] = []


func start_match() -> void:
	await super()
	await _clear()
	_parts.clear()
	_harmed.clear()
	game.combat.contact.connect(func(_u: Unit, _at: Vector3, part: HurtBoxes.Part) -> void: _parts.append(part))
	game.combat.harmed.connect(func(by: Unit, target: Health, _felled: int) -> void:
		if by and by.owner_id == 0:
			_harmed.append(target.entity as Unit))


func _unit(id: StringName, owner_id: int, at: Vector3, alive := 0) -> Unit:
	var unit := game.entities.spawn_unit(game.get_unit_data(id), owner_id, game.navigation.closest_point(at))
	unit.stance = Unit.Stance.HOLD
	if alive:
		unit.squad.restore(alive, 0.0)
		unit.refresh_stats()
	return unit


## A lone captain at the origin, who looks to -z, and nobody else moves.
func _captain(id := &"soldier") -> Unit:
	var unit := _unit(id, 0, Vector3.ZERO, 1)
	await _ticks(4)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	return unit


## One enemy soldier, [param at] seen from the captain, who stands still.
func _dummy(unit: Unit, at: Vector3, id := &"archer") -> Unit:
	var enemy := _unit(id, 1, unit.global_position + at, 1)
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	enemy.global_position = unit.global_position + at - enemy.squad.place_of(0)
	enemy.squad.settle()
	return enemy


func _blow(unit: Unit, pitch := 0.0, power := 1.0, left := false) -> void:
	unit.attacker.cooldown_left = 0.0
	game.commands.submit(BlowCommand.new(0, unit.entity_id, 0.0, pitch, power, left))
	await _ticks(14)


func _take(id: StringName, left := false, which := 0) -> void:
	if id in Arms.ALL.map(func(a: ArmData) -> StringName: return a.id):
		game.characters.of(0).pack.append(id)
	game.commands.submit(HoldCommand.new(0, which, left, id))
	await _ticks(2)
