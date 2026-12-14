extends StaticBody2D
## Breakable urn: one sword hit smashes it and it may drop loot.

signal broken

@export_range(0.0, 1.0) var coin_drop_chance: float = 0.5
@export_range(0.0, 1.0) var heart_drop_chance: float = 0.1

var is_broken: bool = false

@onready var sprite: Sprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	hurtbox.hurt.connect(_on_hurt)


func _on_hurt(_hitbox: Hitbox) -> void:
	if is_broken:
		return
	is_broken = true
	sprite.frame = 1
	hurtbox.invulnerable = true
	shape.set_deferred("disabled", true)
	remove_from_group("solid")
	AudioManager.play_sfx("urn_break", 0.1)
	FX.spawn(self, &"dust", global_position + Vector2(0, -4))
	_drop_loot()
	broken.emit()


func _drop_loot() -> void:
	pass  # wired to the Loot helper with the collectibles (Stage 6)
