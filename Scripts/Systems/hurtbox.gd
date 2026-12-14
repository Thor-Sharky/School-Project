class_name Hurtbox
extends Area2D
## Receives hits from Hitbox areas. The owning entity listens to `hurt` and
## decides what happens (damage, knockback, invulnerability frames).

signal hurt(hitbox: Hitbox)

## While true, hits are ignored (i-frames, death, cutscenes).
@export var invulnerable: bool = false


func _ready() -> void:
	monitoring = false
	monitorable = true


func receive_hit(hitbox: Hitbox) -> bool:
	if invulnerable:
		return false
	hurt.emit(hitbox)
	return true


## World-space centre of this hurtbox's first collision shape.
func get_center() -> Vector2:
	for child in get_children():
		if child is CollisionShape2D:
			return child.global_position
	return global_position
