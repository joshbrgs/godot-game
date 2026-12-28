class_name Technology
extends Resource
## One skill in a tree. Its position in the tree follows from what it requires.

enum Branch { ARMY, ECONOMY, BUILDINGS }

@export var id: StringName
@export var display_name: String
@export var description: String
@export var branch: Branch
@export var cost: Cost
@export var time := 25.0
## Ids of the technologies needed first.
@export var requires: Array[StringName] = []
## Tier the player's best keep must have reached.
@export var base_tier := 1
@export var effects: Array[TechEffect] = []
