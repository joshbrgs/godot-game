class_name Match
extends Node3D
## Composition root: owns the systems and hands them their dependencies.

const LOCAL_PLAYER := 0
## Players know the land this close to their first keep: two gold veins and a ley line each.
const HOME_RADIUS := 42.0
const PLAYER_COLORS: Array[Color] = [
	Color("4a7fd0"), Color("c2483f"), Color("d9a13b"), Color("8f5bc4"), Color("3fa796"), Color("d76fa3"),
]

@export var player_count := 2
@export var buildings: Array[BuildingData]
@export var worker: UnitData
@export var soldier: UnitData
@export var archer: UnitData
@export var rider: UnitData

## Set before [method _ready] to play on a generated map.
var plan: MapPlan

## Seconds, not counting pauses.
var time_played := 0.0
## Names this match's save files.
var save_name := str(int(Time.get_unix_time_from_system()))

var _player_materials: Array[StandardMaterial3D] = []
var _cargo_materials: Dictionary[ResourceSite.Kind, StandardMaterial3D] = {}

@onready var terrain: Terrain = $Terrain
@onready var navigation: NavigationSystem = $NavigationSystem
@onready var placement: PlacementSystem = $PlacementSystem
@onready var entities: Entities = $Entities
@onready var combat: CombatSystem = $CombatSystem
@onready var economy: EconomySystem = $EconomySystem
@onready var forest: Forest = $Forest
@onready var research: ResearchSystem = $ResearchSystem
@onready var fog: FogSystem = $FogSystem
@onready var victory: VictorySystem = $VictorySystem
@onready var commands: CommandQueue = $CommandQueue
@onready var autosave: Autosave = $Autosave


func _ready() -> void:
	for color in PLAYER_COLORS:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		_player_materials.append(material)
	for kind in ResourceSite.COLORS:
		_cargo_materials[kind] = StandardMaterial3D.new()
		_cargo_materials[kind].albedo_color = ResourceSite.COLORS[kind]
	terrain.setup(plan)
	navigation.setup(terrain)
	placement.setup(self)
	entities.setup(self)
	combat.setup(self)
	economy.setup(self, player_count)
	research.setup(self, player_count)
	forest.setup(self)
	fog.setup(self, player_count)
	victory.setup(self)
	commands.setup(self)
	autosave.setup(self)


func _physics_process(delta: float) -> void:
	time_played += delta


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
		research = research.save_state(),
		economy = economy.save_state(),
		forest = forest.save_state(),
		fog = fog.save_state(),
		entities = entities.save_state(),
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
	autosave.restart_clock()
	research.load_state(state.research)
	economy.load_state(state.economy)
	forest.load_state(state.forest)
	fog.load_state(state.fog)
	entities.load_state(state.entities)
	fog.update_all()
	entities.resume_orders(state.entities) # Needs everything else to be in place.
	for ai in ai_players():
		if state.ais.has(ai.player_id):
			ai.load_state(state.ais[ai.player_id])
	($CameraRig as CameraRig).load_state(state.camera)
	return true


func ai_players() -> Array[AiPlayer]:
	var found: Array[AiPlayer] = []
	for child in get_children():
		if child is AiPlayer:
			found.append(child)
	return found


func get_unit_data(id: StringName) -> UnitData:
	for data: UnitData in [worker, soldier, archer, rider]:
		if data.id == id:
			return data
	for building in buildings:
		var trained := building.trains.duplicate()
		for tier in building.upgrades:
			trained.append_array(tier.trains)
		for data in trained:
			if data.id == id:
				return data
	return null


func get_building_data(id: StringName) -> BuildingData:
	for data in buildings:
		if data.id == id:
			return data
	return null


## Shared per player so that same-coloured meshes can batch.
func get_player_material(player_id: int) -> StandardMaterial3D:
	return _player_materials[player_id]


## For the load a worker carries.
func get_cargo_material(kind: ResourceSite.Kind) -> StandardMaterial3D:
	return _cargo_materials[kind]


## A player's keep, first workers and guards.
func _start_base(owner_id: int, keep: Vector3, front: Vector3) -> void:
	fog.explore(owner_id, keep, HOME_RADIUS)
	_place_finished(&"keep", owner_id, keep)
	_spawn_row(worker, owner_id, keep + front * 6.0, 4)
	_spawn_row(soldier, owner_id, keep + front * 9.0, 3)
	_spawn_row(archer, owner_id, keep + front * 8.0 + Vector3(9, 0, 0), 2)


func _spawn_row(data: UnitData, owner_id: int, center: Vector3, count: int) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in count:
		var at := center + Vector3((i - (count - 1) / 2.0) * 2.0, 0, 0)
		ids.append(entities.spawn_unit(data, owner_id, at).entity_id)
	return ids


func _place_finished(id: StringName, owner_id: int, at: Vector3) -> void:
	var data := get_building_data(id)
	var cells := placement.cells_at(data, at, 0)
	var building := entities.spawn_building(data, owner_id, cells.position, 0)
	building.add_work(data.build_time)
