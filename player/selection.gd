class_name Selection
extends Node
## What the local player has selected, plus control groups.

var _items: Array[Selectable] = []
var _groups: Dictionary[int, Array] = {}


func items() -> Array[Selectable]:
	return _items


func replace(new_items: Array[Selectable]) -> void:
	for item in _items:
		item.set_selected(false)
	_items = []
	add(new_items)


func add(new_items: Array[Selectable]) -> void:
	for item in new_items:
		if item not in _items:
			_items.append(item)
			item.set_selected(true)
			if not item.tree_exiting.is_connected(_on_item_gone):
				item.tree_exiting.connect(_on_item_gone.bind(item), CONNECT_ONE_SHOT)
	EventBus.selection_changed.emit(_items)


func toggle(item: Selectable) -> void:
	if item in _items:
		_items.erase(item)
		item.set_selected(false)
		EventBus.selection_changed.emit(_items)
	else:
		add([item])


## Those that take orders.
func unit_ids(builders_only := false) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for item in _items:
		var unit := item.entity as Unit
		if unit and not unit.data.is_lord and (unit.data.can_build() or not builders_only):
			ids.append(item.entity_id)
	return ids


func store_group(index: int) -> void:
	_groups[index] = _items.duplicate()


func recall_group(index: int) -> void:
	if _groups.has(index):
		var group: Array[Selectable] = []
		group.assign(_groups[index])
		replace(group)


func _on_item_gone(item: Selectable) -> void:
	for group: Array in _groups.values():
		group.erase(item)
	if item in _items:
		_items.erase(item)
		EventBus.selection_changed.emit(_items)
