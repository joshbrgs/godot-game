class_name Technology
extends Resource
## One skill in a building's upgrade tree. Training and tools count for everything the player
## owns; work on the building itself only for the one it was done to.

@export var id: StringName
@export var display_name: String
@export var description: String
## Only for what is offered outside of the upgrade tree.
@export var icon: Texture2D
## Id of the kind of building whose tree this is in.
@export var building: StringName
## Id of the only faction that has it. Empty for everyone.
@export var faction: StringName
## Tier that building must have reached.
@export var tier := 1
## Whether the whole faction benefits, rather than just the building.
@export var shared := true
@export var cost: Cost
@export var time := 25.0
## Ids of the technologies needed first, from the same tree.
@export var requires: Array[StringName] = []
@export var effects: Array[TechEffect] = []
## What it puts on a section of wall. There is room for one such thing; another replaces it.
@export var is_fitting := false
## What that looks like. Gates look like [member BuildingData.gate_models] instead.
@export var model: Mesh
## What up to three of them in a row along a wall are called, and how those look that go on: towards -x, towards +x, both.
@export var row_name := ""
@export var row_models: Array[Mesh] = []
## Its -z side belongs at the outer edge of a rampart, and it shoots from there.
@export var faces_out := false
## One leaf of what closes the gate, for one in a rampart.
@export var doors: Mesh
## Makes the section a gate that only the owner's units can pass.
@export var is_gate := false
## For ramparts. What it adds to the reach of those standing on that section, and the share of damage by arrows it
## averts, if that is more than the parapet does.
@export var high_ground := 0.0
@export var cover := 0.0
## It only shoots with one of the owner's units next to it.
@export var needs_crew := false
## A unit that every such building can train from then on.
@export var trains: UnitData
## What it teaches the units named there.
@export var ability: Ability
## Lets the building shoot, if it couldn't.
@export var attack: AttackData
