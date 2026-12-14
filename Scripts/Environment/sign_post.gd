extends StaticBody2D
## Tutorial sign: shows its message in a speech bubble while the player is near.

@export_multiline var text: String = "..."

@onready var bubble: Control = $Bubble
@onready var label: Label = $Bubble/Panel/Label
@onready var detect: Area2D = $Detect


func _ready() -> void:
	label.text = text
	bubble.visible = false
	detect.body_entered.connect(_on_body_entered)
	detect.body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body is Player:
		bubble.visible = true
		AudioManager.play_sfx("ui_move", 0.0, -6.0)


func _on_body_exited(body: Node) -> void:
	if body is Player:
		bubble.visible = false
