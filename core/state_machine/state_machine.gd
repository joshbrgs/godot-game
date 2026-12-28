class_name StateMachine
extends Node
## Runs exactly one child [State] at a time.

var current: State


func transition(state_name: StringName, context: Variant = null) -> void:
	var next := get_node(NodePath(state_name)) as State
	if current:
		current.exit()
	current = next
	current.enter(context)


func _physics_process(delta: float) -> void:
	if current:
		current.physics_update(delta)
