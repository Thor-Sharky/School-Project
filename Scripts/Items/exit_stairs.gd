extends Area2D
## The stairway out of the dungeon. Stepping onto it wins the game.

signal reached

var triggered: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	sprite.play(&"exit")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if triggered or not body is Player or body.is_dead():
		return
	triggered = true
	reached.emit()
	GameState.trigger_victory()
