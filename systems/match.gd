class_name Match
extends Node3D
## Composition root: owns the systems and hands them their dependencies.

const LOCAL_PLAYER := 0
## Players know the land this close to their first keep: three deposits of ore each.
const HOME_RADIUS := 42.0
const NEUTRAL_COLOR := Color("a89f8c")
const PLAYER_COLORS: Array[Color] = [
	Color("4a7fd0"), Color("c2483f"), Color("d9a13b"), Color("8f5bc4"), Color("3fa796"), Color("d76fa3"),
	Color("7fb04a"), Color("dfe3ea"), Color("4d5a75"),
]

@export var player_count := 2
## Room for lords who start kingdoms of their own; see [CourtSystem]. Counts towards [member player_count] once set up.
var rebel_seats := 0
@export var buildings: Array[BuildingData]
## What neutrals can hold, in the order of [member MapPlan.camp_kinds].
@export var camps: Array[CampData]
@export var worker: UnitData
@export var caravan: UnitData
@export var soldier: UnitData
@export var archer: UnitData
@export var rider: UnitData
@export var ladder: UnitData

## Set before [method _ready] to play on a generated map.
var plan: MapPlan

## Owner id of bandits, beasts and whatever they hold. They count as one more player who
## has no keep, and so can neither win nor lose.
var neutral: int:
	get:
		return player_count

## Seconds, not counting pauses.
var time_played := 0.0
## Names this match's save files.
var save_name := str(int(Time.get_unix_time_from_system()))

## All there are, played or not.
var factions: Array[Faction] = []

## By player; null for those who only have what is standard.
var _faction_of: Array[Faction] = []
var _player_materials: Array[ShaderMaterial] = []
var _cargo_materials: Dictionary[Account.Kind, StandardMaterial3D] = {}

@onready var terrain: Terrain = $Terrain
var earthworks: Earthworks
@onready var scenery: Scenery = $Scenery
@onready var navigation: NavigationSystem = $NavigationSystem
@onready var roads: RoadSystem = $RoadSystem
@onready var water: WaterSystem = $WaterSystem
@onready var placement: PlacementSystem = $PlacementSystem
## Props that fill the towns as they grow. Only for looks.
var town_dressing := TownDressing.new()
var climbs := ClimbSystem.new()
var appetite := AppetiteSystem.new()
var blight := Blight.new()
var groves := ElderGroves.new()
var dark_lands := DarkLands.new()
var stalkers := Stalkers.new()
var beasts := Beasts.new()
var dragon := Dragon.new()
var drowners := Drowners.new()
var swamp_air := SwampAir.new()
var refuge := Refuge.new()
var kraken := Kraken.new()
var trade := TradeSystem.new()
var company := CompanySystem.new()
var feats := Feats.new()
var ravens := Ravens.new()
var landmarks := Landmarks.new()
var marches := Marches.new()
var folk := Folk.new()
var training := Training.new()
var bouts := Bouts.new()
var watch := Watch.new()
var prison := PrisonSystem.new()
var plunder := PlunderSystem.new()
var trophies := TrophySystem.new()
var legacy := LegacySystem.new()
var sieges := Sieges.new()
var town_walls := TownWalls.new()
var wanderer := WandererSystem.new()
## The seat of people who belong to no kingdom and are at war with nobody, or -1.
var free_folk := -1
var sections := Sections.new()
var powder := PowderSystem.new()
var renown := RenownSystem.new()
var battles := BattleSystem.new()
var quests := QuestSystem.new()
var tradesfolk := Tradesfolk.new()
var impacts := Impacts.new()
var scars := Scars.new()
## Doors and drains at the foot of the ramparts, that nobody goes through. Only for looks.
var wall_dressing := WallDressing.new()
var night_lights := NightLights.new()
@onready var entities: Entities = $Entities
@onready var combat: CombatSystem = $CombatSystem
@onready var economy: EconomySystem = $EconomySystem
@onready var forest: Forest = $Forest
@onready var research: ResearchSystem = $ResearchSystem
@onready var tomes: TomeSystem = $TomeSystem
@onready var digs: DigSystem = $DigSystem
@onready var delves: DelveSystem = $DelveSystem
@onready var curses: CurseSystem = $CurseSystem
@onready var spoils: SpoilsSystem = $SpoilsSystem
@onready var mounts: MountSystem = $MountSystem
@onready var collapses: CollapseSystem = $CollapseSystem
@onready var debris: Debris = $Debris
@onready var cargo: CargoSystem = $CargoSystem
@onready var diplomacy: DiplomacySystem = $DiplomacySystem
@onready var characters: CharacterSystem = $CharacterSystem
@onready var parties: PartySystem = $PartySystem
@onready var court: CourtSystem = $CourtSystem
@onready var interiors: InteriorSystem = $InteriorSystem
@onready var burials: BurialSystem = $BurialSystem
@onready var fog: FogSystem = $FogSystem
@onready var traps: TrapSystem = $TrapSystem
@onready var outlaw: OutlawSystem = $OutlawSystem
@onready var wildlife: Wildlife = $Wildlife
@onready var victory: VictorySystem = $VictorySystem
@onready var capture: CaptureSystem = $CaptureSystem
## What is beyond the map, if that can be seen from above too.
var vista: Vista

@onready var lords: LordSystem = $LordSystem
@onready var day_night: DayNight = $DayNight
@onready var night_raids: NightRaids = $NightRaids
@onready var settlements: SettlementSystem = $SettlementSystem
@onready var recovery: RecoverySystem = $RecoverySystem
@onready var rest: RestSystem = $RestSystem
@onready var commands: CommandQueue = $CommandQueue
@onready var alarm: Alarm = $Alarm
@onready var autosave: Autosave = $Autosave
@onready var reactions: Reactions = $Reactions
@onready var play_log: PlayLog = $PlayLog


func _ready() -> void:
	for id in MatchSettings.FACTIONS + MatchSettings.RESTING:
		factions.append(MatchSettings.load_faction(id))
	if MatchSave.pending:
		rebel_seats = MatchSave.pending.get("rebel_seats", 0)
		free_folk = MatchSave.pending.get("free_folk", -1)
	player_count += rebel_seats
	# Saves made before there were factions have none.
	var chosen: Array = MatchSave.pending.get("factions", []) if MatchSave.pending else _choose_factions()
	for player_id in player_count + 1:
		var id: StringName = chosen[player_id] if player_id < chosen.size() else &""
		_faction_of.append(MatchSettings.load_faction(id) if id else null)
	if free_folk >= 0:
		_faction_of[free_folk] = _faction_of[LOCAL_PLAYER]
	for color in PLAYER_COLORS.slice(0, player_count) + [NEUTRAL_COLOR]:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/model.gdshader")
		material.set_shader_parameter(&"team_color", color)
		_player_materials.append(material)
		_tint(_player_materials.size() - 1)
	for kind in Account.COLORS:
		_cargo_materials[kind] = StandardMaterial3D.new()
		_cargo_materials[kind].albedo_color = Account.COLORS[kind]
	day_night.setup(self, $Sun, $WorldEnvironment)
	Settings.follow($Sun, $WorldEnvironment)
	terrain.setup(plan, MatchSave.pending.get("terrain", {}))
	if terrain.has_coast():
		vista = Vista.new()
		vista.setup(terrain)
		add_child(vista)
	earthworks = Earthworks.new(self)
	scenery.setup(terrain)
	navigation.setup(terrain, roads)
	roads.setup(self)
	water.setup(self)
	placement.setup(self)
	entities.setup(self)
	combat.setup(self)
	economy.setup(self, player_count + 1)
	research.setup(self, player_count + 1)
	tomes.setup(self, player_count + 1)
	digs.setup(self)
	delves.setup(self)
	cargo.setup(self)
	battles.name = "BattleSystem"
	add_child(battles)
	battles.setup(self)
	spoils.setup(self)
	mounts.setup(self)
	diplomacy.setup(self)
	court.setup(self)
	characters.setup(self)
	parties.setup(self)
	burials.setup(self)
	interiors.setup(self)
	($SpellEffects as SpellEffects).setup(self)
	forest.setup(self)
	fog.setup(self, player_count + 1)
	traps.setup(self)
	outlaw.setup(self)
	wildlife.setup(self)
	victory.setup(self)
	capture.setup(self)
	lords.setup(self)
	recovery.setup(self)
	rest.setup(self)
	settlements.setup(self)
	($Slumber as Slumber).setup(self)
	($VillageLife as VillageLife).setup(self)
	($Fields as Fields).setup(self)
	town_dressing.name = "TownDressing"
	add_child(town_dressing)
	town_dressing.setup(self)
	for each: Array in [["ClimbSystem", climbs], ["AppetiteSystem", appetite], ["Blight", blight], ["ElderGroves", groves], ["DarkLands", dark_lands], ["Stalkers", stalkers], ["Beasts", beasts], ["Dragon", dragon], ["Drowners", drowners], ["SwampAir", swamp_air], ["Refuge", refuge], ["Kraken", kraken], ["TradeSystem", trade], ["CompanySystem", company], ["Feats", feats], ["Ravens", ravens], ["Landmarks", landmarks], ["Marches", marches], ["PowderSystem", powder], ["RenownSystem", renown], ["QuestSystem", quests], ["Folk", folk], ["Training", training], ["Bouts", bouts], ["Watch", watch], ["PrisonSystem", prison], ["PlunderSystem", plunder], ["TrophySystem", trophies], ["LegacySystem", legacy], ["Sieges", sieges], ["TownWalls", town_walls], ["WandererSystem", wanderer]]:
		each[1].name = each[0]
		add_child(each[1])
	climbs.setup(self)
	appetite.setup(self)
	blight.setup(self)
	groves.setup(self)
	dark_lands.setup(self)
	stalkers.setup(self)
	beasts.setup(self)
	dragon.setup(self)
	drowners.setup(self)
	swamp_air.setup(self)
	refuge.setup(self)
	kraken.setup(self)
	trade.setup(self)
	company.setup(self)
	feats.setup(self)
	ravens.setup(self)
	landmarks.setup(self)
	marches.setup(self)
	powder.setup(self)
	renown.setup(self)
	quests.setup(self)
	folk.setup(self)
	training.setup(self)
	bouts.setup(self)
	watch.setup(self)
	prison.setup(self)
	plunder.setup(self)
	trophies.setup(self)
	legacy.setup(self)
	sieges.setup(self)
	town_walls.setup(self)
	wanderer.setup(self)
	tradesfolk.name = "Tradesfolk"
	add_child(tradesfolk)
	tradesfolk.setup(self)
	impacts.name = "Impacts"
	add_child(impacts)
	impacts.setup(self)
	scars.name = "Scars"
	add_child(scars)
	scars.setup(self)
	wall_dressing.name = "WallDressing"
	add_child(wall_dressing)
	wall_dressing.setup(self)
	night_lights.name = "NightLights"
	add_child(night_lights)
	night_lights.setup(self)
	night_raids.setup(self)
	curses.setup(self)
	commands.setup(self)
	autosave.setup(self)
	alarm.setup(self, $CameraRig)
	reactions.setup(self)
	collapses.setup(self)
	debris.setup(self)
	play_log.setup(self)
	($Soundscape as Soundscape).setup(self, $CameraRig)


func _physics_process(delta: float) -> void:
	time_played += delta


## Ids by player. None by default, for tests and for trying things out.
func _choose_factions() -> Array[StringName]:
	return []


## How they build.
func _tint(player_id: int) -> void:
	var faction := faction_of(player_id)
	if faction:
		_player_materials[player_id].set_shader_parameter(&"wood_tint", faction.wood)
		_player_materials[player_id].set_shader_parameter(&"stone_tint", faction.stone)
		_player_materials[player_id].set_shader_parameter(&"thatch_tint", faction.thatch)
		var skin := faction.skin
		_player_materials[player_id].set_shader_parameter(&"skin_tone", Vector3(skin.r, skin.g, skin.b))


## Those who were there from the beginning.
func founder_count() -> int:
	return player_count - rebel_seats


## The seat for a new kingdom that splits off from [param from], of the same people and with all they know.
## -1 if there is no room for another one.
func found_kingdom(from: int) -> int:
	for player_id in range(founder_count(), player_count):
		if diplomacy.is_taken(player_id):
			continue
		_faction_of[player_id] = faction_of(from)
		_tint(player_id)
		research.inherit(from, player_id)
		tomes.inherit(from, player_id)
		fog.inherit(from, player_id)
		_add_ai(player_id)
		return player_id
	return -1


func _add_ai(player_id: int) -> AiPlayer:
	var ai := AiPlayer.new()
	ai.name = "AiPlayer%d" % player_id
	ai.player_id = player_id
	ai.difficulty = MatchSettings.current.difficulty
	add_child(ai)
	return ai


## Null for neutrals and whoever else has nothing of their own.
func faction_of(player_id: int) -> Faction:
	return _faction_of[player_id]


## What [param player_id] trains where others would train [param unit].
func own_unit(unit: UnitData, player_id: int) -> UnitData:
	var faction := faction_of(player_id)
	return faction.own(unit) if faction else unit


## Whether that people puts up such a building at all.
func builds(data: BuildingData, player_id: int) -> bool:
	var faction := faction_of(player_id)
	return faction == null or data.id not in faction.never_builds


## What others make of whoever walks around in person for that player, on top of everything else.
func charm_of(player_id: int) -> float:
	return characters.charm(player_id) - curses.disgrace(player_id)


func icon_for(standard: Texture2D, player_id: int) -> Texture2D:
	var faction := faction_of(player_id)
	return faction.icon(standard) if faction else standard


## Light, sky and mist.
func surroundings() -> Environment:
	return ($WorldEnvironment as WorldEnvironment).environment


## For the list of saves.
func describe() -> String:
	return "Valley"


## Everything that isn't the same in every match on this map, as plain values.
func save_state() -> Dictionary:
	commands.flush() # Orders given this tick would be lost otherwise.
	var ais := {}
	for ai in ai_players():
		ais[ai.player_id] = ai.save_state()
	return {
		time_played = time_played,
		save_name = save_name,
		rebel_seats = rebel_seats,
		factions = _faction_of.map(func(f: Faction) -> StringName: return f.id if f else &""),
		research = research.save_state(),
		tomes = tomes.save_state(),
		digs = digs.save_state(),
		delves = delves.save_state(),
		cargo = cargo.save_state(),
		spoils = spoils.save_state(),
		mounts = mounts.save_state(),
		burials = burials.save_state(),
		diplomacy = diplomacy.save_state(),
		court = court.save_state(),
		characters = characters.save_state(),
		own_squad = ($PlayerController as PlayerController).captain.own_id,
		economy = economy.save_state(),
		forest = forest.save_state(),
		terrain = terrain.save_state(),
		roads = roads.save_state(),
		traps = traps.save_state(),
		blight = blight.save_state(),
		dark_lands = dark_lands.save_state(),
		stalkers = stalkers.save_state(),
		beasts = beasts.save_state(),
		dragon = dragon.save_state(),
		statues = beasts.statues,
		drowners = drowners.save_state(),
		kraken = kraken.save_state(),
		trade = trade.save_state(),
		feats = feats.save_state(),
		ravens = ravens.save_state(),
		landmarks = landmarks.save_state(),
		sections = sections.save_state(),
		groves = groves.save_state(),
		powder = powder.save_state(),
		renown = renown.save_state(),
		quests = quests.save_state(),
		folk = folk.save_state(),
		training = training.save_state(),
		bouts = bouts.save_state(),
		watch = watch.save_state(),
		prison = prison.save_state(),
		plunder = plunder.save_state(),
		trophies = trophies.save_state(),
		legacy = legacy.save_state(),
		sieges = sieges.save_state(),
		town_walls = town_walls.save_state(),
		wanderer = wanderer.save_state(),
		free_folk = free_folk,
		night_raids = night_raids.save_state(),
		fog = fog.save_state(),
		entities = entities.save_state(),
		lords = lords.save_state(),
		interiors = interiors.save_state(),
		outlaw = outlaw.save_state(),
		wildlife = wildlife.save_state(),
		ais = ais,
		camera = ($CameraRig as CameraRig).save_state(),
	}


## Continues the match that was chosen in the menu, if any. Otherwise returns false, and the
## map should place the starting bases. AI players must have been added before.
func _load_pending() -> bool:
	if MatchSave.pending.is_empty():
		return false
	var state := MatchSave.pending
	MatchSave.pending = {}
	time_played = state.time_played
	save_name = state.save_name
	day_night.sync()
	autosave.restart_clock()
	research.load_state(state.research)
	tomes.load_state(state.tomes)
	digs.load_state(state.digs)
	delves.load_state(state.get("delves", []))
	cargo.load_state(state.cargo)
	spoils.load_state(state.get("spoils", {}))
	mounts.load_state(state.get("mounts", []))
	burials.load_state(state.get("burials", {}))
	diplomacy.load_state(state.get("diplomacy", {}))
	court.load_state(state.get("court", {}))
	characters.load_state(state.get("characters", {}))
	($PlayerController as PlayerController).captain.own_id = state.own_squad
	economy.load_state(state.economy)
	forest.load_state(state.forest)
	fog.load_state(state.fog)
	roads.load_state(state.roads)
	traps.load_state(state.get("traps", []))
	blight.load_state(state.get("blight", []))
	groves.load_state(state.get("groves", {}))
	powder.load_state(state.get("powder", []))
	renown.load_state(state.get("renown", {}))
	prison.load_state(state.get("prison", {}))
	plunder.load_state(state.get("plunder", {}))
	trophies.load_state(state.get("trophies", {}))
	legacy.load_state(state.get("legacy", {}))
	sieges.load_state(state.get("sieges", {}))
	town_walls.load_state(state.get("town_walls", []))
	quests.load_state(state.get("quests", {}))
	folk.load_state(state.get("folk", {}))
	wanderer.load_state(state.get("wanderer", {}))
	outlaw.load_state(state.get("outlaw", {})) # Units want to know whether they are one.
	entities.load_state(state.entities)
	dark_lands.load_state(state.get("dark_lands", []))
	lords.load_state(state.get("lords", {}))
	interiors.load_state(state.get("interiors", {}))
	training.load_state(state.get("training", {}))
	bouts.load_state(state.get("bouts", {}))
	watch.load_state(state.get("watch", {}))
	night_raids.load_state(state.night_raids)
	stalkers.load_state(state.get("stalkers", {}))
	beasts.load_state(state.get("beasts", []))
	for stands: Transform3D in state.get("statues", []):
		beasts._stand_still(stands)
	dragon.load_state(state.get("dragon", {}))
	drowners.load_state(state.get("drowners", []))
	kraken.load_state(state.get("kraken", {}))
	trade.load_state(state.get("trade", {}))
	feats.load_state(state.get("feats", {}))
	ravens.load_state(state.get("ravens", []))
	landmarks.load_state(state.get("landmarks", []))
	sections.load_state(state.get("sections", {}))
	wildlife.load_state(state.get("wildlife", []))
	fog.update_all()
	entities.resume_orders(state.entities) # Needs everything else to be in place.
	for player_id in range(founder_count(), player_count):
		if state.ais.has(player_id):
			_add_ai(player_id)
	for ai in ai_players():
		if state.ais.has(ai.player_id):
			ai.load_state(state.ais[ai.player_id])
	($CameraRig as CameraRig).load_state(state.camera)
	outlaw.resume()
	wanderer.resume()
	return true


func ai_players() -> Array[AiPlayer]:
	var found: Array[AiPlayer] = []
	for child in get_children():
		if child is AiPlayer:
			found.append(child)
	return found


func get_unit_data(id: StringName) -> UnitData:
	if id.begins_with(LordSystem.PREFIX):
		return lords.kind(id)
	for data: UnitData in [worker, caravan, soldier, archer, rider, ladder]:
		if data.id == id:
			return data
	for technology in research.technologies:
		if technology.trains and technology.trains.id == id:
			return technology.trains
	for camp in camps:
		for data: UnitData in camp.guards + [camp.leader]:
			if data and data.id == id:
				return data
	if wildlife.get_unit_data(id):
		return wildlife.get_unit_data(id)
	if digs.get_unit_data(id):
		return digs.get_unit_data(id)
	if id == dark_lands.thrall.id:
		return dark_lands.thrall
	if stalkers.get_unit_data(id):
		return stalkers.get_unit_data(id)
	if id == drowners.drowner.id:
		return drowners.drowner
	if beasts.get_unit_data(id):
		return beasts.get_unit_data(id)
	if delves.get_unit_data(id):
		return delves.get_unit_data(id)
	if bouts.get_unit_data(id):
		return bouts.get_unit_data(id)
	for spell in tomes.spells:
		if spell.summons and spell.summons.id == id:
			return spell.summons
	for data in night_raids.creatures:
		if data.id == id:
			return data
	for building in _all_building_data():
		var trained := building.trains.duplicate()
		for tier in building.upgrades:
			trained.append_array(tier.trains)
		for data in trained:
			if data.id == id:
				return data
	for faction in factions:
		for data: UnitData in faction.units.values():
			if data.id == id:
				return data
	return null


func _all_building_data() -> Array[BuildingData]:
	var all := buildings.duplicate()
	for camp in camps:
		all.append(camp.building)
	all.append_array([dark_lands.castle_data, dark_lands.crypt_data] + dark_lands.house_data)
	return all


func get_building_data(id: StringName) -> BuildingData:
	for data in _all_building_data():
		if data.id == id:
			return data
	return null


## Shared per player so that same-coloured meshes can batch.
func get_player_material(player_id: int) -> ShaderMaterial:
	return _player_materials[player_id]


func get_player_color(player_id: int) -> Color:
	return NEUTRAL_COLOR if player_id == neutral else PLAYER_COLORS[player_id]


## For the load a worker carries.
func get_cargo_material(kind: Account.Kind) -> StandardMaterial3D:
	return _cargo_materials[kind]


## A worker, a unit of soldiers, and all that a keep takes, on wagons.
func _start_journey(owner_id: int, at: Vector3, front: Vector3) -> void:
	if MatchSettings.settled:
		_start_base(owner_id, at, front)
		return
	fog.explore(owner_id, at, HOME_RADIUS)
	for i in get_building_data(&"keep").caravans:
		entities.spawn_unit(caravan, owner_id, at + Vector3((i - 1) * 4.5, 0, 0))
	_spawn_row(worker, owner_id, at + front * 5.0, 1)
	_spawn_row(soldier, owner_id, at + front * 9.0, 1)


## A player's keep, first workers and guards.
func _start_base(owner_id: int, keep: Vector3, front: Vector3) -> void:
	fog.explore(owner_id, keep, HOME_RADIUS)
	# Its door, made on the model's +z, towards the people waiting outside it.
	_place_finished(&"keep", owner_id, keep, posmod(roundi(atan2(front.x, front.z) / (PI / 2.0)), 4))
	_spawn_row(worker, owner_id, keep + front * 6.0, 4)
	_spawn_row(soldier, owner_id, keep + front * 9.0, 3)
	_spawn_row(archer, owner_id, keep + front * 8.0 + Vector3(9, 0, 0), 2)


## A neutral building with its guards around it.
func _place_camp(camp: CampData, at: Vector3, level: int) -> void:
	_place_finished(camp.building.id, neutral, at)
	var force := camp.force(level)
	for i in force.size():
		var beside := Vector3.BACK.rotated(Vector3.UP, TAU * i / force.size()) * 7.0
		entities.spawn_unit(force[i], neutral, at + beside)


func _spawn_row(standard: UnitData, owner_id: int, center: Vector3, count: int) -> PackedInt32Array:
	var data := own_unit(standard, owner_id)
	var ids := PackedInt32Array()
	for i in count:
		var at := center + Vector3((i - (count - 1) / 2.0) * 2.0, 0, 0)
		ids.append(entities.spawn_unit(data, owner_id, at).entity_id)
	return ids


func _place_finished(id: StringName, owner_id: int, at: Vector3, turns := 0) -> Building:
	var data := get_building_data(id)
	var cells := placement.cells_at(data, at, turns)
	var building := entities.spawn_building(data, owner_id, cells.position, turns)
	if data.is_base:
		building.garrison.appoint(0)
	building.add_work(data.build_time)
	return building
