class_name Player
extends CharacterBody2D
## The knight: 8-way movement, 4-direction animation, directional sword
## attacks, health with invulnerability frames, knockback and death.

signal health_changed(current: int, maximum: int)
signal attacked(direction: Vector2)
signal damaged(amount: int)
signal died

enum State { MOVE, ATTACK, HURT, DEAD }

@export_group("Movement")
@export var max_speed: float = 92.0
@export var acceleration: float = 1000.0
@export var friction: float = 1300.0

@export_group("Sword")
## Total swing length; matches the 4-frame attack animation at 16 fps.
@export var attack_duration: float = 0.25
## Window (seconds into the swing) in which the sword hitbox is live.
@export var attack_active_start: float = 0.07
@export var attack_active_end: float = 0.19
## Extra delay after a swing before the next one may start.
@export var attack_cooldown: float = 0.1
@export var attack_lunge_speed: float = 70.0
@export var sword_damage: int = 1

@export_group("Health")
@export var invulnerability_time: float = 1.0
@export var hurt_stun_time: float = 0.22

## Sword hitbox placement for each facing: [position, size].
const SWORD_BOXES := {
	"down": [Vector2(0, 5), Vector2(26, 14)],
	"up": [Vector2(0, -24), Vector2(26, 14)],
	"left": [Vector2(-13, -9), Vector2(18, 20)],
	"right": [Vector2(13, -9), Vector2(18, 20)],
}
## Centre of the sword arc relative to the feet.
const SLASH_OFFSET := Vector2(0, -10)

var state: State = State.MOVE
## Last cardinal direction the knight faced (attacks go this way).
var facing: Vector2 = Vector2.DOWN
## When false the player ignores input (room transitions, menus, death).
var controls_enabled: bool = true

var _attack_requested: bool = false
var _attack_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _hurt_timer: float = 0.0
var _invuln_tween: Tween
var _auto_walk_dir: Vector2 = Vector2.ZERO
var _auto_walk_time: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var slash: AnimatedSprite2D = $Slash
@onready var sword_hitbox: Hitbox = $SwordHitbox
@onready var sword_shape: CollisionShape2D = $SwordHitbox/CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health


func _ready() -> void:
	add_to_group("player")
	sprite.play("idle_down")
	slash.visible = false
	slash.animation_finished.connect(func() -> void: slash.visible = false)
	sword_hitbox.damage = sword_damage
	sword_hitbox.deactivate()
	sword_hitbox.hit_landed.connect(_on_sword_hit)
	hurtbox.hurt.connect(_on_hurt)
	health.changed.connect(func(c: int, m: int) -> void: health_changed.emit(c, m))
	health.died.connect(_die)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack") and controls_enabled:
		_attack_requested = true


func _physics_process(delta: float) -> void:
	_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	_auto_walk_time = maxf(0.0, _auto_walk_time - delta)
	match state:
		State.MOVE:
			_state_move(delta)
		State.ATTACK:
			_state_attack(delta)
		State.HURT:
			_state_hurt(delta)
		State.DEAD:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	move_and_slide()


# --------------------------------------------------------------------- movement
func get_input_vector() -> Vector2:
	if _auto_walk_time > 0.0:
		return _auto_walk_dir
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
	if _attack_requested and _cooldown_timer <= 0.0 and controls_enabled:
		_start_attack()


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


# ------------------------------------------------------------------------ sword
func _start_attack() -> void:
	_attack_requested = false
	# Let the player re-aim with the held direction at the moment of the swing.
	var input := get_input_vector()
	if input != Vector2.ZERO:
		_update_facing(input)
	state = State.ATTACK
	_attack_timer = 0.0
	var dir_name := facing_name()
	velocity = facing * attack_lunge_speed
	sprite.speed_scale = 1.0
	sprite.play("attack_" + dir_name)
	slash.position = SLASH_OFFSET + facing * 2.0
	slash.visible = true
	slash.play("slash_" + dir_name)
	var box: Array = SWORD_BOXES[dir_name]
	sword_hitbox.position = box[0]
	(sword_shape.shape as RectangleShape2D).size = box[1]
	sword_hitbox.knockback_direction = facing
	AudioManager.play_sfx("sword_swing", 0.12)
	attacked.emit(facing)


func _state_attack(delta: float) -> void:
	_attack_timer += delta
	velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
	var live := _attack_timer >= attack_active_start and _attack_timer < attack_active_end
	if live and not sword_hitbox.active:
		sword_hitbox.activate()
	elif not live and sword_hitbox.active:
		sword_hitbox.deactivate()
	if _attack_timer >= attack_duration:
		_end_attack()


func _end_attack() -> void:
	sword_hitbox.deactivate()
	_cooldown_timer = attack_cooldown
	state = State.MOVE
	_update_move_animation()


## Walks the knight in `dir` without player input (used by room transitions).
func auto_walk(dir: Vector2, duration: float, speed_factor: float = 0.6) -> void:
	if state == State.ATTACK:
		_end_attack()
	_attack_requested = false
	_auto_walk_dir = dir.normalized() * speed_factor
	_auto_walk_time = duration


func is_attacking() -> bool:
	return state == State.ATTACK


func _on_sword_hit(target: Hurtbox) -> void:
	var spark_pos := sword_hitbox.global_position.lerp(target.get_center(), 0.6)
	FX.spawn(self, &"hit_spark", spark_pos)
	FX.shake(self, 2.0, 0.12)
	FX.hit_stop(self, 0.045)


# ----------------------------------------------------------------------- health
func _on_hurt(hitbox: Hitbox) -> void:
	if state == State.DEAD:
		return
	_start_invulnerability()
	velocity = hitbox.get_knockback(global_position)
	sword_hitbox.deactivate()
	slash.visible = false
	FX.shake(self, 4.0, 0.25)
	FX.hit_stop(self, 0.07)
	AudioManager.play_sfx("player_hurt", 0.05)
	damaged.emit(hitbox.damage)
	health.take_damage(hitbox.damage)   # may call _die()
	if state != State.DEAD:
		state = State.HURT
		_hurt_timer = hurt_stun_time
		sprite.play("hurt_" + facing_name())


func _state_hurt(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	_hurt_timer -= delta
	if _hurt_timer <= 0.0:
		state = State.MOVE
		_update_move_animation()


func _start_invulnerability() -> void:
	hurtbox.invulnerable = true
	if _invuln_tween:
		_invuln_tween.kill()
	_invuln_tween = create_tween()
	var blinks := int(invulnerability_time / 0.1)
	for i in blinks:
		_invuln_tween.tween_property(sprite, "modulate:a", 0.25 if i % 2 == 0 else 1.0, 0.0)
		_invuln_tween.tween_interval(0.1)
	_invuln_tween.tween_property(sprite, "modulate:a", 1.0, 0.0)
	_invuln_tween.tween_callback(func() -> void:
		if state != State.DEAD:
			hurtbox.invulnerable = false)


func heal(amount: int) -> int:
	return health.heal(amount)


func is_dead() -> bool:
	return state == State.DEAD


func _die() -> void:
	state = State.DEAD
	controls_enabled = false
	hurtbox.invulnerable = true
	sword_hitbox.deactivate()
	slash.visible = false
	if _invuln_tween:
		_invuln_tween.kill()
	sprite.modulate.a = 1.0
	sprite.speed_scale = 1.0
	sprite.play("death")
	AudioManager.play_sfx("player_death")
	await sprite.animation_finished
	died.emit()


# ---------------------------------------------------------------------- helpers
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
