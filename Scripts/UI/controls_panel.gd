class_name ControlsPanel
extends PanelContainer
## Lists the game's controls. Used by the main menu and the pause menu.

signal closed

@onready var back_button: Button = $VBox/Back


func _ready() -> void:
	visible = false
	back_button.pressed.connect(close)
	UISounds.wire(self)


func open() -> void:
	visible = true
	UISounds.focus_quietly(back_button)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_back")
		close()
