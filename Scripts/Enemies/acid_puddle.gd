class_name AcidPuddle
extends Node2D
## Crimson slime acid: a floor hazard that lasts `lifetime` seconds and hurts
## the knight (1 damage, i-frames apply). It is harmless for `arm_delay`
## seconds after landing so it can never hit without being seen first, and
## stops hurting while it visibly fades out.

@export var lifetime: float = 3.0
@export var arm_delay: float = 0.3
@export var fade_time: float = 0.6

var age: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hitbox: Hitbox = $Hitbox


func _ready() -> void:
	add_to_group("hazards")
	hitbox.deactivate()
	sprite.play("acid_spawn")
	sprite.animation_finished.connect(func() -> void: sprite.play("acid"))
	AudioManager.play_sfx("acid_hiss", 0.15, -8.0)


func _physics_process(delta: float) -> void:
	age += delta
	var armed := age >= arm_delay and age < lifetime - fade_time * 0.5
	if armed and not hitbox.active:
		hitbox.activate()
	elif not armed and hitbox.active:
		hitbox.deactivate()
	if age > lifetime - fade_time:
		sprite.modulate.a = clampf((lifetime - age) / fade_time, 0.0, 1.0)
	if age >= lifetime:
		queue_free()


func is_armed() -> bool:
	return hitbox.active
