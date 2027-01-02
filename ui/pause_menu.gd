class_name PauseMenu
extends Control
## Stops the match while open.

const MAIN_MENU := "res://ui/main_menu.tscn"

var controller: PlayerController

## The button that leads to the open page, if one is.
var _opener: Button

@onready var _resume: Button = %Resume
@onready var _save: Button = %Save


func _ready() -> void:
	_resume.pressed.connect(close)
	_save.pressed.connect(_on_save)
	%Mark.tooltip_text = "Leaves a mark in the play log, so that you find this moment again. F9 does it without a break"
	%Mark.pressed.connect(func() -> void:
		controller.game.play_log.mark()
		%Mark.text = "Marked")
	%Settings.pressed.connect(func() -> void: _open_page(%SettingsPage, %Settings))
	%Controls.pressed.connect(func() -> void: _open_page(%ControlsPage, %Controls))
	%SettingsPage.closed.connect(_close_page)
	%ControlsPage.closed.connect(_close_page)
	%Quit.visible = not OS.has_feature("web")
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
	%Mark.visible = controller.game.play_log.is_on()
	%Mark.text = "Mark this moment"
	%Match.text = "%s, %s played" % [controller.game.describe(), Describe.duration(controller.game.time_played)]
	controller.menu_open = true
	get_tree().paused = true
	_resume.grab_focus()


func close() -> void:
	if _opener:
		_close_page()
	hide()
	controller.menu_open = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		_leave("")
	elif _opener and event.is_action_pressed(&"cancel"):
		_close_page()
	elif visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"cancel")):
		close()
	elif event.is_action_pressed(&"pause"):
		open()
	else:
		return
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _open_page(page: Control, opener: Button) -> void:
	_opener = opener
	%Rows.hide()
	page.open()


func _close_page() -> void:
	%SettingsPage.hide()
	%ControlsPage.hide()
	%Rows.show()
	_opener.grab_focus()
	_opener = null


func _on_save() -> void:
	_save.text = "Saved" if MatchSave.write(controller.game, false) == OK else "Could not save"


func _quit() -> void:
	controller.game.autosave.save()
	get_tree().quit()


func leave_to_menu() -> void:
	_leave(MAIN_MENU)


## To another scene, or to a fresh start of this one.
func _leave(scene: String) -> void:
	get_tree().paused = false
	controller.game.autosave.save()
	if scene:
		get_tree().change_scene_to_file(scene)
	else:
		get_tree().reload_current_scene()
