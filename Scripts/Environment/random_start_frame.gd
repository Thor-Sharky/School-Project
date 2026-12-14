extends AnimatedSprite2D
## Starts a looping animation on a random frame so rows of torches don't sync.


func _ready() -> void:
	play()
	frame = randi() % maxi(1, sprite_frames.get_frame_count(animation))
