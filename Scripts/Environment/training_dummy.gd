extends StaticBody2D
## Straw training dummy for the tutorial room. Indestructible; wobbles when hit.

signal hit_taken(total_hits: int)

var hits: int = 0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	hurtbox.hurt.connect(_on_hurt)
	sprite.play("idle")


func _on_hurt(_hitbox: Hitbox) -> void:
	hits += 1
	sprite.stop()
	sprite.play("hit")
	AudioManager.play_sfx("hit_dummy", 0.1)
	hit_taken.emit(hits)
