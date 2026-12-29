class_name AiHero
extends RefCounted
## Looks after the hero: what to learn, what to wear, and when to use which ability. The army gives the orders.

## Money to keep when shopping.
const SPARE_GOLD := 150.0
## Worth going shopping within this distance of home.
const NEAR_HOME := 45.0
## Friends hurt this badly are worth healing, and so many enemies are worth a spell.
const HURT := 0.6
const CROWD := 2
## Seconds after which a walk to a shop is given up.
const ERRAND_TIME := 40.0

var _ai: AiPlayer
var _errand_until := 0.0
var _shop_id := 0


func _init(ai: AiPlayer) -> void:
	_ai = ai


func think() -> void:
	var hero := _ai.game.heroes.of(_ai.player_id)
	var unit := _ai.game.heroes.unit_of(_ai.player_id)
	if unit == null:
		_shop_id = 0
		return
	var skill := next_skill(hero)
	if skill:
		_ai.submit(LearnSkillCommand.new(_ai.player_id, skill.id))
	if _ai.army.under_attack or _ai.army.is_attacking() or _ai.home() == null:
		_shop_id = 0
		return
	_shop(hero, unit)


## While out shopping, the army leaves the hero alone.
func is_busy(unit: Unit) -> bool:
	return unit.data.hero != null and _shop_id != 0 and _ai.time < _errand_until


## One branch after the other, starting with a different one in each place.
func next_skill(hero: Hero) -> HeroSkill:
	var branches := hero.kind().branches
	for i in branches.size():
		for skill in branches[(i + _ai.player_id) % branches.size()].skills:
			if hero.can_learn(skill):
				return skill
	return null


func _shop(hero: Hero, unit: Unit) -> void:
	if AiPlayer.flat_distance(unit.global_position, _ai.home().global_position) > NEAR_HOME:
		return
	var best: HeroItem = null
	var where: Building = null
	for building in _ai.buildings():
		for item in _ai.game.heroes.stock(building):
			if _is_better(hero, item) and _can_spare(item.cost) and (best == null or item.cost.total() > best.cost.total()):
				best = item
				where = building
	if best == null:
		_shop_id = 0
	elif _ai.game.heroes.is_at(unit, where):
		_ai.submit(BuyItemCommand.new(_ai.player_id, where.entity_id, best.id))
		_shop_id = 0
	elif where.entity_id != _shop_id:
		_shop_id = where.entity_id
		_errand_until = _ai.time + ERRAND_TIME
		_ai.submit(MoveCommand.new(_ai.player_id, PackedInt32Array([unit.entity_id]), where.approach_point(unit.global_position, 1.5)))


func _is_better(hero: Hero, item: HeroItem) -> bool:
	var worn: HeroItem = hero.items.get(item.slot)
	return worn == null or item.cost.total() > worn.cost.total()


func _can_spare(cost: Cost) -> bool:
	var account := _ai.account()
	return account.can_afford(cost) and account.gold >= cost.gold + SPARE_GOLD


## Where to use an ability right now, or null to wait. [param enemies] are those nearby that can be seen.
func spot_for(unit: Unit, ability: Ability, enemies: Array[Unit]) -> Variant:
	if ability.leaps and ability.strike == null:
		# Only good for getting away.
		var home := _ai.home()
		return home.global_position if home and unit.health.fraction() < HURT / 2.0 else null
	if ability.heal > 0.0:
		var hurt := _ai.game.combat.units_near(unit.global_position, ability.radius).filter(func(u: Unit) -> bool:
			return u.owner_id == unit.owner_id and u.health.fraction() < HURT)
		return unit.global_position if hurt.size() >= CROWD or unit.health.fraction() < HURT else null
	if ability.summons:
		return unit.global_position if enemies.size() >= CROWD else null
	var best: Variant = null
	var most := 0
	for enemy in enemies:
		# Around the hero, or around whoever has the most others next to them.
		var at := enemy.global_position if ability.is_aimed() else unit.global_position
		if AiPlayer.flat_distance(at, unit.global_position) > ability.reach + 0.1:
			continue
		var hit := enemies.filter(func(u: Unit) -> bool: return AiPlayer.flat_distance(u.global_position, at) <= ability.radius).size()
		if hit > most or best == null:
			most = hit
			best = at
	# A shot at one is worth it when it is ready again soon.
	return best if most >= (CROWD if ability.cooldown > 25.0 else 1) else null
