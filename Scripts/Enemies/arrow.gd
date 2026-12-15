class_name Arrow
extends Node2D
## A skeleton archer's arrow. Flies in a straight line at chest height; walls,
## columns and other world solids stop it (it sticks for a moment), the knight's
## hurtbox takes 1 damage unless the knight is invulnerable (a dodge roll
## passes straight through). Water does not stop it.

const FLIGHT_HEIGHT := 10.0

@export var speed: float = 170.0
@export var lifetime: float = 2.5

var direction: Vector2 = Vector2.RIGHT
var stuck: bool = false
var _age: float = 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var hitbox: Hitbox = $Hitbox


func _ready() -> void:
	add_to_group("projectiles")
	hitbox.hit_landed.connect(func(_h: Hurtbox) -> void: queue_free())


## Call after adding the arrow to the tree.
func launch(from: Vector2, dir: Vector2) -> void:
	global_position = from
	direction = dir.normalized()
	hitbox.knockback_direction = direction
	# Pre-rotated frames (16 directions): pixel art is never rotated at runtime.
	sprite.frame = posmod(int(round(direction.angle() / (TAU / 16.0))), 16)


func _physics_process(delta: float) -> void:
	_age += delta
	if stuck:
		if _age > 0.4:
			queue_free()
		return
	var step := direction * speed * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = (hit["position"] as Vector2) - direction * 2.0
		_stick()
		return
	global_position += step
	if _age >= lifetime:
		queue_free()


func _stick() -> void:
	stuck = true
	_age = 0.0
	hitbox.deactivate()
	AudioManager.play_sfx("arrow_hit", 0.15, -4.0)
	FX.spawn(self, &"dust", global_position + Vector2(0, -FLIGHT_HEIGHT + 4))
