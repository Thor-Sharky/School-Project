class_name Player
extends CharacterBody2D
## The knight. Handles 8-way movement, 4-direction animation and (later) combat.

enum State { MOVE, ATTACK, HURT, DEAD }

@export_group("Movement")
@export var max_speed: float = 92.0
@export var acceleration: float = 1000.0
@export var friction: float = 1300.0

var state: State = State.MOVE
## Last non-zero cardinal direction the knight faced (used for attacks).
var facing: Vector2 = Vector2.DOWN
## When false the player ignores input (room transitions, dialogue, death).
var controls_enabled: bool = true

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	add_to_group("player")
	sprite.play("idle_down")


func _physics_process(delta: float) -> void:
	match state:
		State.MOVE:
			_state_move(delta)
	move_and_slide()


# --------------------------------------------------------------------- movement
func get_input_vector() -> Vector2:
	if not controls_enabled:
		return Vector2.ZERO
	# get_vector() clamps the length to 1, so diagonals are already normalised.
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func _state_move(delta: float) -> void:
	var input := get_input_vector()
	if input != Vector2.ZERO:
		velocity = velocity.move_toward(input * max_speed, acceleration * delta)
		_update_facing(input)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	_update_move_animation()


## Converts an 8-way input into one of four facings. On a perfect diagonal the
## current facing is kept if it is one of the two pressed directions, which
## stops the sprite flickering between e.g. "up" and "right".
func _update_facing(input: Vector2) -> void:
	var ax := absf(input.x)
	var ay := absf(input.y)
	var horiz := Vector2(signf(input.x), 0)
	var vert := Vector2(0, signf(input.y))
	if is_equal_approx(ax, ay):
		if facing == horiz or facing == vert:
			return
		facing = horiz
	elif ax > ay:
		facing = horiz
	else:
		facing = vert


func _update_move_animation() -> void:
	var moving := velocity.length() > 8.0
	var anim := ("walk_" if moving else "idle_") + facing_name()
	if sprite.animation != anim:
		sprite.play(anim)
	sprite.speed_scale = clampf(velocity.length() / max_speed, 0.6, 1.0) if moving else 1.0


func facing_name() -> String:
	return dir_to_name(facing)


static func dir_to_name(dir: Vector2) -> String:
	if dir == Vector2.UP:
		return "up"
	if dir == Vector2.LEFT:
		return "left"
	if dir == Vector2.RIGHT:
		return "right"
	return "down"
