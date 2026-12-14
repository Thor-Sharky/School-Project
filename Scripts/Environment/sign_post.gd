extends StaticBody2D
## Tutorial sign: while the player stands next to it, its text is shown in the
## HUD's dialogue box (sent through the `Events` bus).

@export_multiline var text: String = "..."

var is_reading: bool = false

@onready var detect: Area2D = $Detect


func _ready() -> void:
	detect.body_entered.connect(_on_body_entered)
	detect.body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body is Player and not is_reading:
		is_reading = true
		Events.dialog_opened.emit(text, self)
		AudioManager.play_sfx("ui_move", 0.0, -6.0)


func _on_body_exited(body: Node) -> void:
	if body is Player and is_reading:
		is_reading = false
		Events.dialog_closed.emit(self)


func _exit_tree() -> void:
	if is_reading:
		is_reading = false
		Events.dialog_closed.emit(self)
