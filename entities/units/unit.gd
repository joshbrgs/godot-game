class_name Unit
extends CharacterBody3D
## Thin shell: components do the work, states decide what to do, orders say why.

enum Mood { STEADY, SHAKEN, HEARTENED }
## What an idle unit does about enemies: hunt them down, see them off, or stay put.
enum Stance { AGGRESSIVE, DEFENSIVE, HOLD }

## By [enum Mood].
const MOOD_NAMES: PackedStringArray = ["", "Shaken by an effigy", "Heartened"]
const MOOD_DAMAGE: PackedFloat32Array = [1.0, 0.8, 1.1]
const MOOD_SPEED: PackedFloat32Array = [1.0, 0.85, 1.0]
## No armour averts more than this.
const MOST_AVERTED := 0.8
## What a shield wall that the commander formed is worth; see [member walled]. Loaded when first wanted, since abilities
## refer back to units.
const SHIELD_WALL := "res://data/abilities/shield_wall.tres"
## Harm that the shields of a squad hold out against, of its health at full strength. And a captain's own while it is
## raised, of the health of one soldier.
const SHIELDS_HOLD := 0.9
## A captain can take as much as this many of their soldiers.
const CAPTAINS_HOLD := 2.5
const OWN_SHIELD_HOLDS := 4.5
## The same for one who went on without them; see [PartySystem]. The whole of every blow is theirs then.
const LONE_HOLDS := 4.0
## What soldiers who are used to a shield no longer avert without one. Can't make anybody worse off than bare.
const WITHOUT_SHIELDS: Dictionary[AttackData.Kind, float] = {AttackData.Kind.BLADE: 0.08, AttackData.Kind.ARROW: 0.14}
## Engines below this share of their health are half broken, and what that leaves of their speed.
const BATTERED := 0.5
const BATTERED_PACE := 0.7
## A charge needs this long a run-up, in metres, to hit as hard as it can.
const RUN_UP := 6.0
## A wedge that stops has lost its force after so many seconds.
const RUN_LASTS := 3.0
const ARMOR_STATS: Dictionary[AttackData.Kind, TechEffect.Stat] = {
	AttackData.Kind.BLADE: TechEffect.Stat.BLADE_ARMOR,
	AttackData.Kind.ARROW: TechEffect.Stat.ARROW_ARMOR,
	AttackData.Kind.MAGIC: TechEffect.Stat.MAGIC_ARMOR,
}
## Whether a squad on foot has horses, and what it does with them.
enum Horses { NONE, LED, RIDDEN }
## How much faster horses are, and what each costs.
const HORSE_PACE := 1.55
const HORSE_GOLD := 15
const HORSE_FOOD := 10
## What a mount can take, and which share of blows at a rider hits it instead when nobody aimed.
const MOUNT_HEALTH := 40.0
const MOUNT_SHARE := 0.35
## Wounds of a mount are gone after so many seconds without another.
const MOUNT_HEALS := 60.0
## Share of what one soldier can take that it costs to be thrown.
const THROWN := 0.3
## How fast those are on foot who were trained to ride.
const UNHORSED := 0.58
## How far from a wall the foot of a ladder is.
const LADDER_GAP := 0.75
## Height of a rider's eyes for a soldier of size 1.
const SADDLE_VIEW := 1.95
## Arrows that a captain carries.
const QUIVER := 24
## And bolts for a crossbow.
const BOLTS := 14
## Those who sneak are seen from this close, in the open and among trees. Darkness helps.
const SEEN_FROM := 10.0
const SEEN_IN_WOODS := 4.5
## So many trees this close make a wood.
const THICKET := 3
const THICKET_RADIUS := 4.5
const SNEAKING_SPEED := 0.55
## Nobody sees what goes on behind their back, further round than this (the cosine of the angle), unless they have been
## fighting in the last few seconds.
const BEHIND := -0.3
const WARY := 8.0
## The same for those at home in the woods, and how much closer others have to come to see them.
const WOODCRAFT_SPEED := 0.8
const WOODCRAFT_SEEN := 0.6
## Seconds that a landing gives strength; see [member Faction.landfall].
const LANDFALL_TIME := 25.0
## Share of a charge that hits those next to whoever it was meant for; see [member Ability.tramples].
const TRAMPLED := 0.5
const SNARED_SPEED := 0.5
## From how much further away a captain with a torch is seen.
const TORCHLIT := 1.8
## How much harder the first blow out of hiding hits.
const AMBUSH := 2.0
const STANCE_NAMES: PackedStringArray = ["Aggressive", "Defensive", "Hold position"]

var game: Match
var data: UnitData
var entity_id: int
var owner_id: int

## The order being carried out; null when idle.
var order: UnitOrder
## What a worker is carrying.
var cargo := 0.0
var cargo_kind := Account.Kind.WOOD

var stance := Stance.DEFENSIVE
## Crouched: slower, and only seen from close by. Ends with the first blow, struck or taken.
var sneaking := false
## Standing in a shield wall that the commander formed: as safe as the ability of that name makes them, and as slow,
## until the next order. See [ArmyFormation].
var walled := false
## How it stands with the others, as [enum ArmyFormation.Shape], until the next order; -1 for no way in particular. What that
## is worth is in [Drill].
var shape := -1
## Whom it goes for at the moment, if anybody.
var quarry := 0
## Its place in a formation that the commander set, to go back to when pushed out of it or done fighting; INF for none.
var spot := Vector3.INF
## And which way to look there; zero for any.
var faces := Vector3.ZERO
## Where it marches behind whoever it follows, seen from them; zero for anywhere near.
var march_at := Vector3.ZERO
## Which part of the army it belongs to, from 1, or 0 for the usual one; see [Sections].
var section := 0
## Set with [method set_horses].
var horses := Horses.NONE
## How many of them have a mount, ridden or led. Always as many as there are soldiers, until some are lost.
var mounts := 0
## Whether the captain has lost his, while others still ride. Only while led.
var leader_afoot := false
## Whether this is the captain of a squad alone, and which unit the others are. See [PartySystem].
var on_their_own := false
var comrades_id := 0
## Only counts while led; see [LedState].
var arrows := QUIVER
var bolts := BOLTS
## Match time at which it last took damage.
var last_hurt := -INF
var last_attacker := 0

## What it has been taught. Casters can know many spells.
var abilities: Array[Ability] = []
## The one in use, or null, and how many more seconds it lasts.
var active: Ability
var ability_left := 0.0
## How badly it needs sleep, from 0 to 1. See [RestSystem].
var weariness := 0.0
## How glad they are to be here, from 0 to 1; see [CompanySystem].
var spirits := CompanySystem.CONTENT
## See [BurialSystem]; set with [method set_mood].
var mood := Mood.STEADY
## A weapon with a name, which the leader carries: its name and [enum AttackData.Kind]. Empty for nearly everyone.
## See [DigSystem].
var relic := {}
## What the whole squad wears: ids of [GearData] by slot. Change it with [method wear].
var gear: Dictionary[GearData.Slot, StringName] = {}
## Null for nearly everyone. Change it with [method set_curse].
var curse: Curse
## What a caravan brings home; see [CargoSystem].
var haul := {}
## Whether they have run into a building from danger; see [Refuge].
var sheltered := false
## Who is aboard, as they were saved when they got in. See [method take_aboard].
var passengers: Array[Dictionary] = []

var _orders: Array[UnitOrder] = []
## Seconds until each ability can be used again, by its id. Those that are ready aren't in there.
var _waits: Dictionary[StringName, float] = {}
## For what was summoned.
var _age := 0.0
## How far it ran since it began to charge.
var _run := 0.0
## Seconds until it gets out of the webs it is caught in.
var _snared := 0.0
## Fresh off the boat; see [method storm_ashore].
var landfall_left := 0.0
## What a witch has laid on it, or null; see [method lay_hex].
var hex: Hex
var hex_left := 0.0
var _hexed_by := 0
var _hex_mark: HexMark
## What the mount that was hit last can still take: of the others, and of the captain. And when that was.
var _mount_left := MOUNT_HEALTH
var _own_mount_left := MOUNT_HEALTH
var _mount_hurt := -INF
var _averts: Dictionary[AttackData.Kind, float] = {}
var _was_battered := false
## How much of their shields is gone, and of the captain's own, up to 1; see [method batter_shields].
var shield_wear := 0.0
var own_shield_wear := 0.0
var shields_broken := false
var own_shield_broken := false
## What is left of its captain alone, from 0 to 1; see [method wound_captain].
var vigour := 1.0
## Whether they stand their ground; see [Nerve].
var nerve := Nerve.new(self)

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var attacker: Attacker = $Attacker
@onready var selectable: Selectable = $Selectable
@onready var squad: Squad = $Squad
@onready var _states: StateMachine = $StateMachine
@onready var _cargo_mesh: MeshInstance3D = $Cargo


## Call after adding to the tree.
func setup(p_game: Match, p_data: UnitData, p_entity_id: int, p_owner_id: int) -> void:
	game = p_game
	data = p_data
	entity_id = p_entity_id
	owner_id = p_owner_id
	mover.terrain = game.terrain
	mover.navigation = game.navigation
	mover.player_id = owner_id
	mover.set_navigation_map(game.navigation.map)
	mover.radius = data.radius
	mover.wades = data.wades
	mover.climbing_pace = ClimbSystem.PACE if game.climbs.can_climb(self) else 1.0
	if data.is_boat:
		_set_afloat()
	selectable.setup(self, entity_id, owner_id, data.id, data.radius + 0.2)
	var top := data.body_mesh.get_aabb().end.y * data.soldier_scale
	health.setup(self, entity_id, owner_id, data.max_health, data.armor, data.radius, top / 2)
	mounts = data.soldiers if data.is_cavalry() else 0
	# Before the health bar, which shows the result.
	squad.setup(data, health, game.get_player_material(owner_id))
	squad.fell.connect(_on_fell)
	squad.soldiers_lost.connect(refresh_stats)
	squad.promoted.connect(_on_promoted)
	squad.improved.connect(refresh_stats)
	health.changed.connect(_on_health_changed)
	health.damaged.connect(func(attacker_id: int) -> void:
		last_hurt = game.time_played
		last_attacker = attacker_id
		if is_hidden() and not sheltered:
			_end_ability()
		set_sneaking(false))
	attacker.setup(game.combat, self, entity_id, owner_id, data.attack, data.radius, top * 0.75)
	($HealthBar as HealthBar).setup(health, selectable, top + 0.5, 1.2)
	($RankBadge as RankBadge).setup(squad, top + 1.2)
	refresh_stats()
	_states.transition(&"Idle")


func _physics_process(delta: float) -> void:
	for id: StringName in _waits.keys():
		_waits[id] -= delta
		if _waits[id] <= 0.0:
			_waits.erase(id)
	if _snared > 0.0:
		_snared -= delta
		if _snared <= 0.0:
			refresh_stats()
	if landfall_left > 0.0:
		landfall_left -= delta
		if landfall_left <= 0.0:
			refresh_stats()
	if hex:
		_suffer(delta)
	nerve.update(delta)
	_age += delta
	if data.lifetime > 0.0 and _age >= data.lifetime:
		game.entities.remove(entity_id)
		return
	if data.is_ladder() and (order == null or order.state != &"Dock"):
		game.entities.remove(entity_id) # Taken down, or the wall is gone.
		return
	if ability_left > 0.0:
		_run += mover.speed * delta if mover.is_moving() else 0.0
		ability_left -= delta
		if ability_left <= 0.0:
			_end_ability()
	elif shape == ArmyFormation.Shape.WEDGE:
		_run = minf(_run + mover.speed * delta, RUN_UP) if mover.is_moving() else maxf(_run - RUN_UP * delta / RUN_LASTS, 0.0)
	if visible:
		if data.can_gather():
			squad.hold(HandTools.in_hand(_tool_at_hand()))
		squad.animate(mover.is_moving(), is_working() or (attacker.is_striking() and not attacker.warns) or (led() != null and led().is_fighting()))
		squad.raise_weapons(attacker.raised(), attacker.striker if attacker.is_raising() or attacker.ward == Swing.ANY else attacker.warder, attacker.leaning())


## The axe for wood, and on the way there and back. The pick for everything else.
func _tool_at_hand() -> StringName:
	return HandTools.for_work(order.kind if order and order.state == &"Gather" else Account.Kind.ORE)


## Building or gathering, rather than on the way there.
func is_working() -> bool:
	return order != null and order.state in [&"Build", &"Gather", &"Fish", &"Raise"] and not mover.is_moving()


## Null if it hasn't learned that.
func known_ability(id: StringName) -> Ability:
	for ability in abilities:
		if ability.id == id:
			return ability
	return null


## Both for a cure, with null, and for the first bite.
func set_curse(value: Curse) -> void:
	if curse and curse.changed and (value == null or not value.changed):
		set_changed(false)
	curse = value
	squad.show_curse(Curse.LOOKS[curse.kind] if curse and curse.is_turned() else null, curse.pallor() if curse else 0.0)
	if curse and curse.changed:
		_take_shape(true)
	refresh_stats()


## Not for vampires in the sun.
func can_heal() -> bool:
	return (curse == null or curse.can_heal()) and not (hex and hex.festers)


## Nobody lets in those with a fever, or beasts.
func can_garrison() -> bool:
	return Garrison.may_enter(data) and not is_changed() and (curse == null or curse.is_turned())


func is_changed() -> bool:
	return curse != null and curse.changed


## Into beasts, or back.
func set_changed(value: bool) -> void:
	if curse == null or curse.changed == value:
		return
	if value and horses == Horses.RIDDEN:
		set_horses(Horses.LED)
	if active:
		_end_ability()
	set_sneaking(false)
	curse.changed = value
	_take_shape(value)
	if led() == null:
		stance = Stance.AGGRESSIVE if value else Stance.DEFENSIVE
	refresh_stats()


func _take_shape(is_beast: bool) -> void:
	squad.take_shape(Curse.BEAST if is_beast else null, Curse.BEAST_SIZE)
	attacker.attack = Curse.claws(data) if is_beast else data.attack
	attacker.cooldown_left = maxf(attacker.cooldown_left, 0.5)


## What it lacks: sleep, or blood. Empty if nothing.
func complaint() -> String:
	var fatigue := RestSystem.fatigue_of(weariness)
	if fatigue == RestSystem.Fatigue.RESTED:
		return ""
	return ["", "Thirsty", "Parched"][fatigue] if curse and curse.is_vampire() else RestSystem.NAMES[fatigue]


func can_use(ability: Ability) -> bool:
	return not _waits.has(ability.id) and not health.is_dead()


## Seconds until it can use that again.
func wait_for(ability: Ability) -> float:
	return _waits.get(ability.id, 0.0)


func is_using_ability() -> bool:
	return active != null


## Its state while somebody walks around as its captain; null otherwise.
func led() -> LedState:
	return _states.current as LedState


## Part of a blow lands on the captain. They can take less than all the others together, and fall alone. Returns
## whether they did.
func wound_captain(harm: float) -> bool:
	vigour = maxf(vigour - harm * (1.0 - health.protection) / (squad.toughness() * CAPTAINS_HOLD), 0.0)
	return vigour <= 0.0


## Another one of them takes over.
func lose_captain() -> void:
	vigour = 1.0
	squad.lose_first()
	clear_orders()


func follow_captain() -> void:
	_orders.clear()
	order = null
	_states.transition(&"Led")


## How many soldiers' worth of harm one of them stands. More only for captains without a squad around them.
func hold() -> float:
	return LONE_HOLDS if on_their_own and led() and not game.outlaw.is_outlaw(self) else 1.0


## What it takes up of what the player may have. A captain still counts as one of their squad.
func population() -> int:
	return 0 if game.parties.comrades_of(self) else data.population


func is_riding() -> bool:
	return riders() > 0 and not leader_afoot


## How many of them are on horseback right now.
func riders() -> int:
	return mounts if data.is_cavalry() or horses == Horses.RIDDEN else 0


## Whether so many of them ride that they fight, and suffer, like cavalry.
func fights_mounted() -> bool:
	return riders() * 2 >= squad.alive and riders() > 0


func can_sneak() -> bool:
	return data.can_sneak() and riders() == 0


## Horse, stag or wolf.
func mount_kind() -> StringName:
	return StringName(data.steed.resource_path.get_file().get_basename()) if data.steed else &"horse"


## So many more of them have one from now on, and get on it, or lead it if [param rides] isn't set.
func gain_mounts(count: int, rides := true) -> void:
	mounts = mini(mounts + count, squad.alive)
	leader_afoot = false
	_mount_left = MOUNT_HEALTH
	_own_mount_left = MOUNT_HEALTH
	if rides:
		set_sneaking(false)
	if rides and not data.is_cavalry() and horses != Horses.RIDDEN:
		horses = Horses.RIDDEN
		squad.set_horses(horses)
	show_mounts()


## The captain gets up on somebody else's, who walks.
func take_comrades_mount() -> void:
	leader_afoot = false
	_own_mount_left = _mount_left
	show_mounts()


## From 0 to 1, for the captain's own.
func mount_fraction() -> float:
	return 1.0 if game.time_played - _mount_hurt > MOUNT_HEALS else clampf(_own_mount_left / MOUNT_HEALTH, 0.0, 1.0)


## Which part of that harm their mounts take in place of the riders. Aimed blows hit one or the other. May kill one.
func take_on_mount(harm: float) -> float:
	if riders() == 0 or harm <= 0.0 or health.sealed or health.is_dead():
		return 0.0
	var share := MOUNT_SHARE * riders() / squad.alive
	if squad.struck >= 0:
		share = 1.0 if squad.struck_mount else 0.0
	if share > 0.0:
		# Whoever strikes at a squad mostly strikes at the one in front.
		hurt_mount(harm * share, led() != null and not leader_afoot and (mounts == 1 or squad.struck < 0 and randf() < 0.5))
	return harm * share


func hurt_mount(harm: float, is_captains: bool) -> void:
	if game.time_played - _mount_hurt > MOUNT_HEALS:
		_mount_left = MOUNT_HEALTH
		_own_mount_left = MOUNT_HEALTH
	_mount_hurt = game.time_played
	if is_captains:
		_own_mount_left -= harm
	else:
		_mount_left -= harm
	if (_own_mount_left if is_captains else _mount_left) <= 0.0:
		_lose_mount(is_captains)


func _lose_mount(is_captains: bool) -> void:
	game.mounts.killed.emit(self, 0 if is_captains else mounts if leader_afoot else mounts - 1)
	mounts -= 1
	leader_afoot = mounts > 0 and (leader_afoot or is_captains)
	if is_captains:
		_own_mount_left = MOUNT_HEALTH
		led().fall_off()
		game.mounts.thrown.emit(self)
		EventBus.notice.emit(owner_id, "Your %s is dead" % mount_kind())
	else:
		_mount_left = MOUNT_HEALTH
	if mounts == 0:
		if not data.is_cavalry():
			horses = Horses.NONE
			squad.set_horses(horses)
		if not is_captains:
			EventBus.tell(owner_id, "%s: all on foot now" % data.display_name, EventBus.Weight.SMALL, &"horses")
	show_mounts()
	if (is_captains or mover.is_moving()) and health.current > 1.0:
		# A bad fall, but nobody dies of it.
		health.take_damage(minf(health.maximum / squad.alive * THROWN, health.current - 1.0) / maxf(1.0 - health.protection, 0.01), last_attacker)


## Mounts without a rider run away. Those on foot take them first.
func _on_fell(_count: int) -> void:
	var spare := mounts - squad.alive
	if spare <= 0:
		return
	mounts = squad.alive
	leader_afoot = false
	for i in spare:
		game.mounts.release(mount_kind(), owner_id, global_position)
	squad.set_mounts(mounts, leader_afoot)


func show_mounts() -> void:
	squad.set_mounts(mounts, leader_afoot)
	refresh_stats()


func set_horses(value: Horses) -> void:
	if value == horses or (value == Horses.RIDDEN and is_changed()):
		return
	if value == Horses.NONE:
		mounts = 0
	elif horses == Horses.NONE:
		mounts = squad.alive
	horses = value
	leader_afoot = false
	if riders() > 0:
		set_sneaking(false)
	squad.set_horses(value)
	show_mounts()


## For everyone who has none.
func horse_price() -> Cost:
	var price := Cost.new()
	var faction := game.faction_of(owner_id)
	var share := 1.0 - faction.horse_trade if faction else 1.0
	price.gold = roundi(HORSE_GOLD * (squad.alive - mounts) * share)
	price.food = roundi(HORSE_FOOD * (squad.alive - mounts) * share)
	return price


## Null if there is nothing in that slot.
func worn(slot: GearData.Slot) -> GearData:
	return CargoSystem.get_gear(gear[slot]) if gear.has(slot) else null


## Puts that on, or for null takes off what they have there.
func wear(slot: GearData.Slot, piece: GearData) -> void:
	gear.erase(slot)
	if slot == GearData.Slot.SHIELD and piece: # New ones.
		shield_wear = 0.0
		own_shield_wear = 0.0
		shields_broken = false
		own_shield_broken = false
	if piece:
		gear[slot] = piece.id
	squad.show_gear(slot, piece)
	refresh_stats()


## All of that at once, as it was saved.
func put_on(pieces: Dictionary) -> void:
	for slot: int in pieces:
		wear(slot, CargoSystem.get_gear(pieces[slot]))


## In one piece. For a captain, that is their own.
func has_shield() -> bool:
	return not is_changed() and (data.has_shield or gear.has(GearData.Slot.SHIELD)) and not shields_broken and not (own_shield_broken and led())


## Shields took that much harm for the squad, or the captain's own for them. In the end they break, except for those
## that nobody can make any more.
func batter_shields(harm: float, is_captains: bool) -> void:
	if not has_shield() or harm <= 0.0 or health.is_dead():
		return
	var piece := worn(GearData.Slot.SHIELD)
	if piece and piece.is_rare():
		return
	var holds := piece.holds if piece else 1.0
	if is_captains:
		own_shield_wear += harm / (health.maximum / squad.alive * OWN_SHIELD_HOLDS * holds)
		own_shield_broken = own_shield_wear >= 1.0
	else:
		shield_wear += harm / (data.max_health * SHIELDS_HOLD * holds)
		if shield_wear >= 1.0:
			# Bought ones are gone for good.
			shields_broken = data.has_shield
			wear(GearData.Slot.SHIELD, null)
	if own_shield_broken or shields_broken or shield_wear >= 1.0:
		game.combat.shield_broke.emit(self, is_captains)
		EventBus.notice.emit(owner_id, "Your shield is in splinters" if led() else "%s: their shields are broken" % data.display_name)
	if shield_wear >= 1.0 and not data.has_shield:
		shield_wear = 0.0


## Where there is wood and a hammer. Broken ones are of use again once they are whole.
func mend_shields(share: float) -> void:
	if shield_wear <= 0.0 and own_shield_wear <= 0.0:
		return
	shield_wear = maxf(shield_wear - share, 0.0)
	own_shield_wear = maxf(own_shield_wear - share, 0.0)
	own_shield_broken = own_shield_broken and own_shield_wear > 0.0
	if shields_broken and shield_wear <= 0.0:
		shields_broken = false
		refresh_stats()


## What is left of what counts here, from 0 to 1.
func shield_fraction() -> float:
	return clampf(1.0 - maxf(shield_wear, own_shield_wear if led() else 0.0), 0.0, 1.0) if has_shield() else 0.0


## Siege engines that are half broken creep along, and take longer to load.
func is_battered() -> bool:
	return data.is_engine() and health.fraction() < BATTERED


func _on_health_changed() -> void:
	if not health.is_dead() and is_battered() != _was_battered:
		_was_battered = not _was_battered
		refresh_stats()


func has_helmet() -> bool:
	return is_changed() or data.has_helmet or (gear.has(GearData.Slot.ARMOR) and worn(GearData.Slot.ARMOR).has_helmet)


## From the feet to the top of the head.
func figure_height() -> float:
	return squad.height()


## Above its feet.
func eye_height() -> float:
	if is_riding():
		return SADDLE_VIEW * data.soldier_scale
	if is_changed():
		return figure_height() * 0.86
	return data.stature() * data.soldier_scale * (0.62 if sneaking else 0.9)


func set_sneaking(value: bool) -> void:
	if value != sneaking:
		sneaking = value
		squad.crouch(value)
		refresh_stats()


func is_among_trees() -> bool:
	return game.forest.count_near(Vector2(global_position.x, global_position.z), THICKET_RADIUS) >= THICKET


## Whether its people are at home there.
func knows_woods() -> bool:
	var faction := game.faction_of(owner_id)
	return faction != null and faction.woodcraft


## How close others have to come to see it while it sneaks.
func seen_from() -> float:
	return (SEEN_IN_WOODS if is_among_trees() else SEEN_FROM) * (WOODCRAFT_SEEN if knows_woods() else 1.0) * lerpf(1.0, 0.7, game.day_night.darkness()) * (TORCHLIT if led() and led().has_light() else 1.0)


## Whether it could notice somebody who sneaks over there.
func looks_at(point: Vector3) -> bool:
	if game.time_played - last_hurt < WARY or attacker.cooldown_left > 0.0:
		return true
	var way := ((point - global_position) * Vector3(1, 0, 1)).normalized()
	return way.dot(-global_basis.z.normalized()) > BEHIND


## Harder on those who don't know that it is there. Gives itself away.
func take_surprise(target: Health) -> float:
	if not sneaking:
		return 1.0
	var unaware := target == null or not game.combat.is_noticed(self, target.owner_id)
	set_sneaking(false)
	return AMBUSH if unaware else 1.0


## From everyone but its owner.
## In the air, where only what flies reaches it. See [Dragon].
var aloft := false:
	set(value):
		if value != aloft:
			aloft = value
			_states.set_physics_process(not value) # Whoever flies it knows where to.
			create_tween().tween_method(func(share: float) -> void: squad.set_instance_shader_parameter(&"aloft", share), 1.0 - float(value), float(value), 0.8)


func is_hidden() -> bool:
	return sheltered or (active != null and active.hides)


## [param point] is for those that are aimed; the nearest enemy, if left out. A captain who casts it by hand needs no rest
## after it, but it only has [param by_hand] of its strength.
func use_ability(ability: Ability, point := Vector3.INF, by_hand := 0.0) -> void:
	if ability.changes:
		if is_changed() and game.curses.is_forced(self):
			EventBus.notice.emit(owner_id, "Not before dawn")
			return
		_waits[ability.id] = ability.cooldown
		set_changed(not is_changed())
		game.combat.ability_used.emit(self, ability)
		return
	if by_hand == 0.0:
		_waits[ability.id] = ability.cooldown / _multiplier(TechEffect.Stat.HASTE)
	if ability.duration > 0.0:
		active = ability
		ability_left = ability.duration
		_run = 0.0
		squad.form(ability.formation)
		refresh_stats()
	if ability.is_spell():
		game.combat.cast(self, ability, aim(ability, point), by_hand if by_hand > 0.0 else 1.0)
	game.combat.ability_used.emit(self, ability)


## Where a spell would land: as close to [param point] as it reaches.
func aim(ability: Ability, point: Vector3) -> Vector3:
	if not ability.is_aimed():
		return global_position
	if point == Vector3.INF:
		var target := game.combat.find_target(owner_id, global_position, ability.reach)
		point = target.entity.global_position if target else global_position - basis.z * ability.reach / 2.0
	var offset := ((point - global_position) * Vector3(1, 0, 1)).limit_length(ability.reach)
	var at := global_position + offset
	at.y = game.terrain.height_at(at.x, at.z)
	return at


## Turns up somewhere else at once, and forgets what it was doing.
func leap(to: Vector3) -> void:
	if led() == null:
		clear_orders()
	global_position = Vector3(to.x, game.terrain.height_at(to.x, to.z), to.z)
	reset_physics_interpolation()


## Any squad on foot can.
func can_raise_ladder() -> bool:
	return data.can_have_horses() and riders() == 0 and not is_changed() and not game.terrain.is_indoors(global_position.x)


## Where a ladder at that wall would stand, on the side closest to here. INF if there is no room for one.
func foot_of_ladder(wall: Building) -> Vector3:
	var side := game.navigation.side_to_climb(wall.footprint, global_position, not wall.data.is_rampart())
	if side == Vector2.ZERO:
		return Vector3.INF
	var at := wall.footprint.get_center() + side * (wall.footprint.size / 2.0 + Vector2.ONE * LADDER_GAP)
	return Vector3(at.x, game.terrain.height_at(at.x, at.y), at.y)


## Puts one up right now, if they can pay for it.
func raise_ladder(wall: Building) -> bool:
	var foot := foot_of_ladder(wall)
	if foot == Vector3.INF:
		EventBus.notice.emit(owner_id, "No room for a ladder there: try a straight part of the wall")
		return false
	if not game.economy.account(owner_id).spend(game.ladder.cost):
		EventBus.notice.emit(owner_id, "A ladder takes %s" % game.ladder.cost.describe())
		return false
	var ladder := game.entities.spawn_unit(game.ladder, owner_id, foot)
	ladder.global_position = foot
	ladder.look_at(Vector3(wall.global_position.x if absf(foot.x - wall.global_position.x) > 0.5 else foot.x, foot.y, wall.global_position.z if absf(foot.z - wall.global_position.z) > 0.5 else foot.z))
	ladder.reset_physics_interpolation()
	ladder.issue_order(UnitOrder.dock(wall.entity_id))
	return true


func has_room() -> bool:
	return passengers.size() < data.carries


## Like in a garrison, those aboard are plain data. They share the fate of the boat.
func take_aboard(unit: Unit) -> void:
	var state := unit.save_state()
	state.orders = []
	passengers.append(state)
	game.entities.remove(unit.entity_id)


## Everyone gets off on the shore, if it is within [param reach], and walks on to [param goal].
func put_ashore(goal: Vector3, reach: float) -> bool:
	var towards := ((goal - global_position) * Vector3(1, 0, 1)).limit_length(reach * 0.6)
	var shore := game.navigation.closest_point(global_position + towards)
	if ((shore - global_position) * Vector3(1, 0, 1)).length() > reach:
		return false
	var leaving := passengers.duplicate()
	passengers.clear()
	var ids := PackedInt32Array()
	for i in leaving.size():
		var beside := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * sqrt(i) * 1.4
		leaving[i].position = game.navigation.closest_point(shore + beside)
		game.entities.restore_unit(leaving[i])
		game.entities.get_unit(leaving[i].id).storm_ashore()
		ids.append(leaving[i].id)
	if ((goal - shore) * Vector3(1, 0, 1)).length() > 3.0:
		game.commands.submit(MoveCommand.new(owner_id, ids, goal, false, true))
	return true


## Population of those aboard.
func population_aboard() -> int:
	return passengers.reduce(func(total: int, state: Dictionary) -> int:
		return total + game.get_unit_data(state.type).population, 0)


## E.g. "3 Archers, 1 Spearmen".
func describe_passengers() -> String:
	var counts: Dictionary[String, int] = {}
	for state in passengers:
		var kind := game.get_unit_data(state.type).display_name
		counts[kind] = counts.get(kind, 0) + 1
	return ", ".join(counts.keys().map(func(kind: String) -> String: return "%d %s" % [counts[kind], kind]))


func _set_afloat() -> void:
	mover.water = game.water
	mover.avoidance_layers = 2
	mover.avoidance_mask = 2
	var size := data.body_mesh.get_aabb().size * data.soldier_scale
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, minf(size.y, 2.5), size.z)
	var shape: CollisionShape3D = $CollisionShape3D
	shape.shape = box
	shape.position.y = box.size.y / 2.0
	var motion := BoatMotion.new()
	motion.name = "BoatMotion"
	add_child(motion)
	motion.setup(self, squad)


func spell_power() -> float:
	return _multiplier(TechEffect.Stat.SPELL_POWER) * squad.skilled_damage()


func _end_ability() -> void:
	active = null
	ability_left = 0.0
	squad.form(Ability.Formation.LINE if walled else Ability.Formation.RING)
	refresh_stats()


## Whether the next blow has the force of a run behind it.
func can_charge() -> bool:
	return active.impact > 1.0 if active else shape == ArmyFormation.Shape.WEDGE and _run > RUN_UP * 0.5


## In that formation from now on, or in none for -1.
func set_shape(value: int) -> void:
	set_walled(value == ArmyFormation.Shape.SHIELD_WALL and data.has_shield)
	if value != shape:
		shape = value
		_run = 0.0
		refresh_stats()


## A wedge runs into somebody.
func _break_in(target: Health) -> float:
	var drill := Drill.of(shape)
	var force := lerpf(1.0, drill.charge, _run / RUN_UP)
	_run = 0.0
	var other := target.entity as Unit
	if other == null or other.braces():
		return 1.0
	other.nerve.shake(drill.terror)
	return force


## How much harder the next blow is after a run-up. Uses that up.
func take_impact(target: Health) -> float:
	if active == null and can_charge():
		return _break_in(target)
	if active == null or active.impact <= 1.0:
		return 1.0
	var impact := active.impact
	if data.is_cavalry():
		impact = lerpf(1.0, impact, float(riders()) / squad.alive)
	var other := target.entity as Unit
	if other and other.data.attack:
		# Spears, and whatever else is good against riders, take the force out of it.
		impact /= maxf(other.data.attack.multipliers.get(health.armor, 1.0), 1.0)
	if not active.hides:
		impact = lerpf(1.0, impact, minf(_run / RUN_UP, 1.0))
	var tramples := active.tramples
	_end_ability()
	if other and other.braces():
		return 1.0
	if tramples > 0.0 and impact > 1.0:
		game.combat.trample(self, target, tramples, impact * TRAMPLED)
	return impact


## Whether the weapon with a name that they bear is behind a blow of that kind. A great one has to be in the captain's hands.
func relic_helps(kind: AttackData.Kind) -> bool:
	if relic.is_empty() or is_changed():
		return false
	if relic.has("arm") and led():
		return led().weapon() == relic.arm
	return relic.kind == kind


## Share of such damage that its armour averts.
func averted(kind: AttackData.Kind) -> float:
	return _averts.get(kind, 0.0)


## In a shield wall, or out of it again.
func set_walled(on: bool) -> void:
	if walled == on:
		return
	walled = on
	if active == null:
		squad.form(Ability.Formation.LINE if on else Ability.Formation.RING)
	refresh_stats()


## Whether a charge breaks on them.
func braces() -> bool:
	return (active != null and active.braces) or walled or (shape >= 0 and Drill.of(shape).braces)


## Call when the owner's research or the squad changes.
func refresh_stats() -> void:
	var held: Ability = active
	if held == null and walled:
		held = load(SHIELD_WALL)
	var vigour := RestSystem.VIGOUR[RestSystem.fatigue_of(weariness)]
	squad.set_toughness(data.max_health / data.soldiers * _multiplier(TechEffect.Stat.HEALTH) * squad.health_multiplier() * (curse.health() if curse else 1.0) * game.outlaw.toughness_of(self) * hold())
	if data.attack:
		attacker.reach = attacker.attack.reach * _multiplier(TechEffect.Stat.REACH)
		attacker.damage_multiplier = _multiplier(TechEffect.Stat.DAMAGE) * squad.damage_multiplier() * vigour * MOOD_DAMAGE[mood] * (1.0 + Relics.of(relic).damage() if relic and not is_changed() else 1.0) * (curse.damage() if curse else 1.0) * (1.0 + _landfall())
	var taught := game.lords.ability_of(self) if data.is_lord else game.research.ability_of(owner_id, data)
	health.armor = AttackData.Armor.CAVALRY if fights_mounted() else AttackData.Armor.INFANTRY if data.is_cavalry() else data.armor
	abilities.clear()
	if not is_changed():
		abilities.append_array(data.knows)
		if taught:
			abilities.append(taught)
		abilities.append_array(game.tomes.spells_of(owner_id, data))
	if curse:
		abilities.append_array(curse.abilities())
	attacker.rate = _multiplier(TechEffect.Stat.RATE) * (held.rate if held else 1.0) * (BATTERED_PACE if is_battered() else 1.0) * (hex.rate if hex else 1.0) * (Relics.of(relic).rate() if relic and not is_changed() else 1.0)
	attacker.splash = held.splash if held else 0.0
	for kind in ARMOR_STATS:
		_averts[kind] = minf(data.averts.get(kind, 0.0) + _bonus(ARMOR_STATS[kind]) + _gear_averts(kind) - (WITHOUT_SHIELDS.get(kind, 0.0) if shields_broken else 0.0)
				+ (held.armor.get(kind, 0.0) if held else 0.0), MOST_AVERTED)
	_averts[AttackData.Kind.CRUSHING] = minf(data.averts.get(AttackData.Kind.CRUSHING, 0.0) + _gear_averts(AttackData.Kind.CRUSHING), MOST_AVERTED)
	var burden := 1.0
	for slot in gear if not is_changed() else {}:
		burden *= worn(slot).pace
	mover.speed = burden * MOOD_SPEED[mood] * (curse.speed() if curse else 1.0) * data.speed * _multiplier(TechEffect.Stat.SPEED) * vigour * (held.speed if held else Drill.of(shape).pace) * ((WOODCRAFT_SPEED if knows_woods() else SNEAKING_SPEED) if sneaking else 1.0) * (SNARED_SPEED if _snared > 0.0 else 1.0) * (1.0 + _landfall()) * (hex.pace if hex else 1.0) * _mounted_pace() * (BATTERED_PACE if is_battered() else 1.0) * (game.characters.pace(owner_id) if led() and not data.is_crewed else 1.0)
	mover.max_speed = mover.speed * RoadSystem.PACE[RoadSystem.Kind.PAVED]


## Those on foot hold up the rest.
func _mounted_pace() -> float:
	var share := float(riders()) / maxi(squad.alive, 1) if not leader_afoot else 0.0
	return lerpf(UNHORSED, 1.0, share) if data.is_cavalry() else lerpf(1.0, HORSE_PACE, share)


func _gear_averts(kind: AttackData.Kind) -> float:
	var total := 0.0
	if is_changed():
		return 0.0
	for slot in gear:
		total += worn(slot).averts.get(kind, 0.0)
		for part in worn(slot).parts:
			total += part.averts(kind)
	if relic:
		total += Relics.of(relic).averts(kind)
	return total


## Caught in webs or a trap for that long. It doesn't add up.
func ensnare(seconds: float, words := "Caught in webs!") -> void:
	var was_free := _snared <= 0.0
	_snared = maxf(_snared, seconds)
	if was_free:
		refresh_stats()
		if led():
			EventBus.notice.emit(owner_id, words)


## Raiders from the sea run and strike like nobody else until they get their breath back.
func storm_ashore() -> void:
	if game.faction_of(owner_id) and game.faction_of(owner_id).landfall > 0.0 and data.attack and not data.is_machine():
		landfall_left = LANDFALL_TIME
		refresh_stats()


func _landfall() -> float:
	return game.faction_of(owner_id).landfall if landfall_left > 0.0 else 0.0


## Lays [param what] on it, in place of any other. Armour against magic makes it pass sooner.
func lay_hex(what: Hex, witch_id: int, seconds := what.seconds * (1.0 - averted(AttackData.Kind.MAGIC))) -> void:
	if seconds <= 0.0 or health.is_dead() or (what.festers and (data.is_machine() or data.is_boat)):
		return
	hex = what
	hex_left = seconds
	_hexed_by = witch_id
	if _hex_mark == null:
		_hex_mark = HexMark.new()
		add_child(_hex_mark)
	_hex_mark.show_hex(what, data.radius)
	refresh_stats()
	if led():
		EventBus.notice.emit(owner_id, "Cursed: %s" % what.display_name)


func lift_hex() -> void:
	hex = null
	hex_left = 0.0
	if _hex_mark:
		_hex_mark.queue_free()
		_hex_mark = null
	refresh_stats()


func _suffer(delta: float) -> void:
	if hex.rot > 0.0:
		var harm := minf(health.maximum * hex.rot * delta, health.current - 1.0)
		if harm > 0.0:
			health.take_damage(harm, _hexed_by)
	hex_left -= delta
	if hex_left <= 0.0 and hex:
		lift_hex()


func set_weariness(value: float) -> void:
	var before := RestSystem.fatigue_of(weariness)
	weariness = value
	if RestSystem.fatigue_of(weariness) != before:
		refresh_stats()


func set_mood(value: Mood) -> void:
	if value != mood:
		mood = value
		refresh_stats()


func issue_order(new_order: UnitOrder, queued := false) -> void:
	if nerve.routing:
		return # Deaf to orders until they rally.
	nerve.fled = false
	if not queued:
		set_shape(-1) # A new order breaks it; those who march together are put back in it by [SectionCommand].
		spot = Vector3.INF
		faces = Vector3.ZERO
		mover.slips = false
		march_at = Vector3.ZERO
	var is_building := order != null and order.state == &"Build" and data.can_build()
	# What workers are building gets finished before they begin with the next thing.
	if new_order.state == &"Build" and is_building and not queued:
		if order.target_id == new_order.target_id:
			return
		queued = true
	# There is no end to gathering, so everything else comes before it.
	if queued and order != null and order.state == &"Gather" and new_order.state != &"Gather":
		queued = false
	if queued and not is_idle():
		if new_order.state != &"Gather" and _orders and _orders[-1].state == &"Gather":
			_orders.insert(_orders.size() - 1, new_order)
		else:
			_orders.append(new_order)
		return
	_orders.clear()
	# Called away to build: go back to gathering afterwards.
	if new_order.state == &"Build" and order and order.state == &"Gather":
		_orders.append(order)
	_start(new_order)


## They run for a building of their own, and go on with what they were doing afterwards.
func take_shelter(building: Building) -> void:
	if order:
		_orders.push_front(order)
	_start(UnitOrder.shelter(building.entity_id))


## Inside: nobody sees them, and nothing reaches them.
func set_sheltered(value: bool) -> void:
	if value != sheltered:
		sheltered = value
		health.sealed = value
		visible = not value and (not game.fog.enabled or game.fog.can_see_unit(Match.LOCAL_PLAYER, self))


## Their nerve is gone: they drop everything and run.
func rout() -> void:
	set_shape(-1)
	_orders.clear()
	order = null
	_states.transition(&"Rout")


## They have got away and come back to their senses, but keep out of it until told otherwise.
func rally() -> void:
	if stance == Stance.AGGRESSIVE:
		stance = Stance.DEFENSIVE
	_start(null)


## Called by states when their order is done or impossible.
func finish_order() -> void:
	if order and order.repeats:
		_orders.append(order)
	_start(null if _orders.is_empty() else _orders.pop_front())


## What comes after the current order.
func queued_orders() -> Array[UnitOrder]:
	return _orders


## Whether there is something else for it to do after this, other than going back to gather.
func has_plans() -> bool:
	return _orders.any(func(o: UnitOrder) -> bool: return o.state != &"Gather")


func is_going_to_build(site_id: int) -> bool:
	return ([order] + _orders).any(func(o: UnitOrder) -> bool: return o != null and o.state == &"Build" and o.target_id == site_id)


func clear_orders() -> void:
	_orders.clear()
	_start(null)


func is_idle() -> bool:
	return _states.current.name == &"Idle"


## Whether they lie in camp while the night goes by.
func is_asleep() -> bool:
	return game != null and game.rest.sleeping and is_idle() and game.rest.tires(self)


func build_speed() -> float:
	return data.build_power * _multiplier(TechEffect.Stat.BUILD_SPEED)


func gather_speed(kind: Account.Kind) -> float:
	match kind:
		Account.Kind.WOOD: return data.gather_rate * _multiplier(TechEffect.Stat.GATHER_WOOD)
		Account.Kind.ORE: return data.gather_rate * _multiplier(TechEffect.Stat.GATHER_ORE)
	return data.gather_rate


func cargo_room() -> float:
	return data.carry_capacity * _multiplier(TechEffect.Stat.CARRY) - cargo


func set_cargo(kind: Account.Kind, amount: float) -> void:
	if amount > 0.0 and (cargo <= 0.0 or cargo_kind != kind):
		_cargo_mesh.material_override = game.get_cargo_material(kind)
	cargo_kind = kind
	cargo = amount
	_cargo_mesh.visible = amount > 0.0


## Chests in the back of the wagon show that there is something on it.
func set_haul(value: Dictionary) -> void:
	haul = value
	if data.is_caravan:
		_cargo_mesh.position = Vector3(0, 0.98, 1.05)
		_cargo_mesh.material_override = game.get_cargo_material(Account.Kind.GOLD)
		_cargo_mesh.visible = not haul.is_empty()


func save_state() -> Dictionary:
	var orders := _orders.duplicate()
	if order:
		orders.push_front(order)
	return {
		id = entity_id,
		type = data.id,
		owner = owner_id,
		position = global_position,
		yaw = rotation.y,
		alive = squad.alive,
		experience = squad.experience,
		nerve = [nerve.value, nerve.routing, nerve.fled],
		skills = squad.skills,
		names = squad.names,
		merits = squad.merits,
		health = health.current / hold(),
		wounds = squad.wounds.slice(0, squad.alive),
		maximum = health.maximum / hold(),
		alone = [on_their_own, comrades_id],
		cooldown = attacker.cooldown_left,
		stance = stance,
		sneaking = sneaking,
		section = section,
		march_at = march_at,
		shape = shape,
		place = [spot, faces],
		files = [squad.files(), squad.turns()],
		arrows = arrows,
		bolts = bolts,
		horses = horses,
		mounts = mounts,
		ability = active.id if active else &"",
		ability_left = ability_left,
		waits = _waits,
		weariness = weariness,
		spirits = spirits,
		relic = relic,
		curse = curse.save_state() if curse else {},
		gear = gear,
		shields = [shield_wear, own_shield_wear, shields_broken, own_shield_broken],
		haul = haul,
		vigour = vigour,
		landfall = landfall_left,
		hex = [hex.id, hex_left, _hexed_by] if hex else [],
		age = _age,
		run = _run,
		passengers = passengers,
		cargo = cargo,
		cargo_kind = cargo_kind,
		orders = orders.map(func(each: UnitOrder) -> Array: return each.save_state()),
	}


## Without its orders, which may refer to units that aren't there yet.
func load_state(state: Dictionary) -> void:
	rotation.y = state.yaw
	reset_physics_interpolation()
	squad.restore(state.alive, state.experience, state.get("skills", {}))
	squad.names = state.get("names", PackedStringArray())
	on_their_own = state.get("alone", [false, 0])[0]
	comrades_id = state.get("alone", [false, 0])[1]
	squad.merits = state.get("merits", PackedFloat32Array())
	_run = state.get("run", 0.0)
	_age = state.get("age", 0.0)
	nerve.value = state.get("nerve", [1.0, false])[0]
	nerve.routing = state.get("nerve", [1.0, false])[1]
	nerve.fled = state.get("nerve", [1.0, false, false])[2] if state.get("nerve", []).size() > 2 else nerve.routing
	_waits.assign(state.get("waits", {}))
	weariness = state.get("weariness", 0.0)
	spirits = state.get("spirits", CompanySystem.CONTENT)
	relic = state.get("relic", {})
	put_on(state.get("gear", {}))
	var shields: Array = state.get("shields", [0.0, 0.0, false, false])
	shield_wear = shields[0]
	own_shield_wear = shields[1]
	shields_broken = shields[2]
	own_shield_broken = shields[3]
	set_curse(Curse.from_state(state.get("curse", {})))
	set_haul(state.get("haul", {}))
	vigour = state.get("vigour", 1.0)
	landfall_left = state.get("landfall", 0.0)
	var hexed: Array = state.get("hex", [])
	if hexed and Hex.find(hexed[0]):
		lay_hex(Hex.find(hexed[0]), hexed[2], hexed[1])
	elif landfall_left > 0.0:
		refresh_stats()
	refresh_stats()
	active = known_ability(state.get("ability", &""))
	if active:
		ability_left = state.ability_left
		squad.form(active.formation)
		refresh_stats()
	squad.restore_wounds(state.get("wounds", PackedFloat32Array()), state.health)
	health.restore(state.health)
	($RankBadge as RankBadge).refresh()
	attacker.cooldown_left = state.cooldown
	stance = state.stance
	set_horses(state.get("horses", Horses.NONE))
	mounts = clampi(state.get("mounts", squad.alive if data.is_cavalry() or horses != Horses.NONE else 0), 0, squad.alive)
	show_mounts()
	set_sneaking(state.get("sneaking", false))
	arrows = state.get("arrows", QUIVER)
	bolts = state.get("bolts", BOLTS)
	section = state.get("section", 0)
	march_at = state.get("march_at", Vector3.ZERO)
	var files: Array = state.get("files", [])
	if files:
		squad.set_files(files[0], files[1])
	set_shape(state.get("shape", -1))
	spot = state.get("place", [spot, faces])[0]
	faces = state.get("place", [spot, faces])[1]
	passengers.assign(state.get("passengers", []))
	if haul.is_empty():
		set_cargo(state.cargo_kind, state.cargo)


func resume_orders(state: Dictionary) -> void:
	if nerve.routing:
		rout()
		return
	for each: Array in state.orders:
		_orders.append(UnitOrder.from_state(each))
	finish_order()


func _on_promoted() -> void:
	refresh_stats()
	EventBus.tell(owner_id, "%s promoted to %s" % [data.display_name, squad.rank_name()], EventBus.Weight.SMALL, &"rank")


func _start(new_order: UnitOrder) -> void:
	order = new_order
	if order:
		_states.transition(order.state, order)
	else:
		_states.transition(&"Idle")


func _multiplier(stat: TechEffect.Stat) -> float:
	return 1.0 + _bonus(stat)


func _bonus(stat: TechEffect.Stat) -> float:
	return game.research.bonus(owner_id, stat, data.line())


## Above its head, for as long as it lives.
func show_name(text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.position.y = data.body_mesh.get_aabb().end.y * data.soldier_scale + 1.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 20
	label.outline_size = 8
	label.modulate = Color("ffe2a0")
	label.no_depth_test = true
	add_child(label)
