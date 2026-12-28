class_name PauseMenu
extends Control
## Stops the match while open.

const MAIN_MENU := "res://ui/main_menu.tscn"

var controller: PlayerController

@onready var _resume: Button = %Resume
@onready var _save: Button = %Save


func _ready() -> void:
	_resume.pressed.connect(close)
	_save.pressed.connect(_on_save)
	%Restart.pressed.connect(_leave.bind(""))
	%MainMenu.pressed.connect(_leave.bind(MAIN_MENU))
	%Quit.pressed.connect(_quit)
	hide()


func open() -> void:
	if controller.menu_open:
		return # The skill tree is up.
	show()
	_save.disabled = not controller.game.autosave.is_possible()
	_save.text = "Save"
	controller.menu_open = true
	get_tree().paused = true
	_resume.grab_focus()


func close() -> void:
	hide()
	controller.menu_open = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		_leave("")
	elif visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"cancel")):
		close()
	elif event.is_action_pressed(&"pause"):
		open()
	else:
		return
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _on_save() -> void:
	_save.text = "Saved" if MatchSave.write(controller.game, false) == OK else "Could not save"


func _quit() -> void:
	controller.game.autosave.save()
	get_tree().quit()


## To another scene, or to a fresh start of this one.
func _leave(scene: String) -> void:
	get_tree().paused = false
	controller.game.autosave.save()
	if scene:
		get_tree().change_scene_to_file(scene)
	else:
		get_tree().reload_current_scene()
