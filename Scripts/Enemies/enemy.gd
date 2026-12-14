class_name Enemy
extends CharacterBody2D
## Shared enemy behaviour: health, aggro, hurt reaction + knockback, death and
## loot. Subclasses implement `_ai(delta)` and the animation hooks.

signal defeated(enemy: Enemy)

@export var max_health: int = 3
@export var move_speed: float = 40.0
## Distance at which the enemy notices the player.
@export var detection_radius: float = 150.0
## 0 = full knockback, 1 = immovable.
@export_range(0.0, 1.0) var knockback_resistance: float = 0.0
@export var hurt_time: float = 0.22

@export_group("Loot")
@export_range(0.0, 1.0) var coin_drop_chance: float = 0.6
@export var coin_drop_min: int = 1
@export var coin_drop_max: int = 2
@export_range(0.0, 1.0) var heart_drop_chance: float = 0.1

## Rooms switch this on only while the player is inside them.
var active: bool = true
## True once the enemy has noticed the player.
var aggro: bool = false
var is_dead: bool = false
## Optional pathfinding provider with `get_next_point(from, to) -> Vector2`.
var navigator: Object = null

var _hurt_timer: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var contact_hitbox: Hitbox = $ContactHitbox
@onready var health: Health = $Health


func _ready() -> void:
	add_to_group("enemies")
	health.max_health = max_health
	health.current = max_health
	hurtbox.hurt.connect(_on_hurt)
	health.died.connect(_die)
	_play_idle()


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		return
	if _hurt_timer > 0.0:
		_hurt_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
		move_and_slide()
		if _hurt_timer <= 0.0:
			_on_hurt_finished()
		return
	if not active:
		velocity = Vector2.ZERO
		return
	_update_aggro()
	_ai(delta)
	move_and_slide()


# ------------------------------------------------------------------- targeting
func get_player() -> Player:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or p.is_dead():
		return null
	return p


func _update_aggro() -> void:
	var p := get_player()
	if p == null:
		aggro = false
	elif not aggro and global_position.distance_to(p.global_position) <= detection_radius:
		aggro = true


## Direction to walk to reach `target_pos`, using the room's pathfinding grid
## when available so enemies route around pillars.
func move_direction_to(target_pos: Vector2) -> Vector2:
	var next := target_pos
	if navigator != null:
		next = navigator.get_next_point(global_position, target_pos)
	var dir := next - global_position
	return dir.normalized() if dir.length() > 1.0 else Vector2.ZERO


static func to_cardinal(v: Vector2) -> Vector2:
	if absf(v.x) >= absf(v.y):
		return Vector2.RIGHT if v.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if v.y >= 0.0 else Vector2.UP


# ----------------------------------------------------------------------- damage
func _on_hurt(hitbox: Hitbox) -> void:
	if is_dead:
		return
	aggro = true
	velocity = hitbox.get_knockback(global_position) * (1.0 - knockback_resistance)
	AudioManager.play_sfx("enemy_hit", 0.1)
	health.take_damage(hitbox.damage)   # may trigger _die()
	if not is_dead:
		_hurt_timer = hurt_time
		_on_hurt_started()


func _die() -> void:
	is_dead = true
	contact_hitbox.deactivate()
	hurtbox.invulnerable = true
	set_deferred("collision_layer", 0)
	GameState.enemies_defeated += 1
	AudioManager.play_sfx("enemy_die", 0.08)
	_on_death_started()
	defeated.emit(self)
	_drop_loot()
	sprite.speed_scale = 1.0
	sprite.play("death")
	await sprite.animation_finished
	_on_death_finished()
	queue_free()


func _drop_loot() -> void:
	Loot.drop_random(self, global_position + Vector2(0, -2), coin_drop_chance,
			coin_drop_min, coin_drop_max, heart_drop_chance)


# ------------------------------------------------------------- subclass hooks
func _ai(_delta: float) -> void:
	pass


func _play_idle() -> void:
	sprite.play("idle")


func _on_hurt_started() -> void:
	sprite.play("hurt")


func _on_hurt_finished() -> void:
	_play_idle()


func _on_death_started() -> void:
	pass


func _on_death_finished() -> void:
	pass
