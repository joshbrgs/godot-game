class_name Match
extends Node3D
## Composition root: owns the systems and hands them their dependencies.

const LOCAL_PLAYER := 0

@export var player_colors: Array[Color] = [Color("4a7fd0"), Color("c2483f")]
@export var buildings: Array[BuildingData]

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


func _ready() -> void:
	for color in player_colors:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		_player_materials.append(material)
	for kind in ResourceSite.COLORS:
		_cargo_materials[kind] = StandardMaterial3D.new()
		_cargo_materials[kind].albedo_color = ResourceSite.COLORS[kind]
	navigation.setup(terrain)
	placement.setup(self)
	entities.setup(self)
	combat.setup(self)
	economy.setup(self, player_colors.size())
	research.setup(self, player_colors.size())
	forest.setup(self)
	fog.setup(self, player_colors.size())
	victory.setup(self)
	commands.setup(self)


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
