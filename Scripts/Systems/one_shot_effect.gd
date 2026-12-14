extends AnimatedSprite2D
## Plays one animation from effects_frames.tres and frees itself.


func _ready() -> void:
	animation_finished.connect(queue_free)
