extends StaticBody2D
## Lore tablet: Read (Interact) shows its inscription in the dialogue box;
## it closes on a second press or when the knight walks away.

@export_multiline var text: String = "..."

var is_reading: bool = false

@onready var interactable: Interactable = $Interact


func _ready() -> void:
	interactable.interacted.connect(_toggle)
	interactable.player_left.connect(close)


func _toggle(_p: Player) -> void:
	if is_reading:
		close()
		return
	is_reading = true
	Events.dialog_opened.emit(text, self)
	AudioManager.play_sfx("ui_move", 0.0, -6.0)


func close() -> void:
	if is_reading:
		is_reading = false
		Events.dialog_closed.emit(self)


func _exit_tree() -> void:
	close()
