class_name Enemy
extends CharacterBody2D
## Shared enemy behaviour (v2): a readable state machine, wake-up grace,
## noticing the knight, separation, hurt reaction + knockback, death and loot.
##
## Every enemy moves through the same states (handbook 44.4), which the F3
## debug overlay shows above its head:
##   IDLE -> NOTICE -> CHASE -> TELEGRAPH -> ATTACK -> RECOVER -> CHASE ...
##   any  -> HURT -> CHASE,  any -> DEAD
## Subclasses implement `_ai(delta)` and drive TELEGRAPH / ATTACK / RECOVER.

signal defeated(enemy: Enemy)

enum AIState { IDLE, NOTICE, CHASE, TELEGRAPH, ATTACK, RECOVER, HURT, DEAD }
const STATE_NAMES := ["idle", "notice", "chase", "telegraph", "attack", "recover", "hurt",
	"dead"]

@export var max_health: int = 3
@export var move_speed: float = 40.0
## Distance at which the enemy notices the player.
@export var detection_radius: float = 150.0
## 0 = full knockback, 1 = immovable.
@export_range(0.0, 1.0) var knockback_resistance: float = 0.0
@export var hurt_time: float = 0.22
## When its room wakes up the enemy waits this long before acting (fairness).
@export var wake_grace: float = 0.6
## Pause after noticing the knight, while the "!" shows.
@export var notice_time: float = 0.3
## Enemies closer than this push apart so groups stay readable.
@export var separation_radius: float = 16.0
## Height of the head above the feet (for the "!" and the debug label).
@export var head_height: float = 26.0
## A dormant enemy ignores the knight until `awaken()` (boss arenas).
@export var dormant: bool = false

@export_group("Loot")
@export_range(0.0, 1.0) var coin_drop_chance: float = 0.6
@export var coin_drop_min: int = 1
@export var coin_drop_max: int = 2
@export_range(0.0, 1.0) var heart_drop_chance: float = 0.1

## Rooms switch this on only while the player is inside them. Waking up
## starts the grace period.
var active: bool = true:
	set(value):
		if value and not active:
			_wake_timer = wake_grace
		active = value
## True once the enemy has noticed the player.
var aggro: bool = false
var is_dead: bool = false
## Optional pathfinding provider with `get_next_point(from, to) -> Vector2`.
var navigator: Object = null
var ai_state: AIState = AIState.IDLE
## Where the enemy last tried to walk, and when (for the F3 debug overlay).
var debug_move_target: Vector2 = Vector2.ZERO
var debug_move_frame: int = -1000
## Seconds spent in the current ai_state.
var state_time: float = 0.0

## Stable id for the save: placed enemies stay dead once killed and saved.
var memory_id: String = ""
var _hurt_timer: float = 0.0
var _wake_timer: float = 0.0
var _noticed: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var contact_hitbox: Hitbox = $ContactHitbox
@onready var health: Health = $Health


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("persistent")
	memory_id = GameState.world_id(self)
	health.max_health = max_health
	health.current = max_health
	hurtbox.hurt.connect(_on_hurt)
	health.died.connect(_die)
	_play_idle()


func _physics_process(delta: float) -> void:
	state_time += delta
	if is_dead:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		return
	if _hurt_timer > 0.0:
		_hurt_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
		move_and_slide()
		if _hurt_timer <= 0.0:
			set_ai_state(AIState.CHASE if aggro else AIState.IDLE)
			_on_hurt_finished()
		return
	if not active:
		velocity = Vector2.ZERO
		return
	if _wake_timer > 0.0:
		_wake_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		return
	_update_aggro()
	if ai_state == AIState.NOTICE:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		if state_time >= notice_time:
			set_ai_state(AIState.CHASE)
	else:
		_ai(delta)
	if uses_separation():
		velocity += separation_push() * delta * 60.0
	move_and_slide()


func set_ai_state(s: AIState) -> void:
	ai_state = s
	state_time = 0.0


func state_name() -> String:
	return STATE_NAMES[ai_state]


## True while the enemy waits out its wake-up grace period.
func is_waking() -> bool:
	return _wake_timer > 0.0


# ------------------------------------------------------------------- targeting
func get_player() -> Player:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or p.is_dead():
		return null
	return p


## Called by Main after a save is loaded: enemies killed before the save
## are gone.
func apply_memory() -> void:
	if GameState.recall(memory_id) == "dead":
		is_dead = true
		if navigator is Room:
			(navigator as Room).forget_enemy(self)
		queue_free()


## Ends dormancy: the enemy notices the knight at once.
func awaken() -> void:
	dormant = false
	_wake_timer = 0.0
	if get_player() and not aggro:
		aggro = true
		_notice()


func _update_aggro() -> void:
	if dormant:
		return
	var p := get_player()
	if p == null:
		if aggro:
			aggro = false
			set_ai_state(AIState.IDLE)
	elif not aggro and global_position.distance_to(p.global_position) <= detection_radius:
		aggro = true
		_notice()


## The knight has been spotted: a "!" pops above the head with a short cue.
func _notice() -> void:
	if _noticed:
		set_ai_state(AIState.CHASE)
		return
	_noticed = true
	set_ai_state(AIState.NOTICE)
	FX.spawn(self, &"alert", global_position + Vector2(0, -head_height - 6))
	AudioManager.play_sfx("enemy_notice", 0.1, -6.0)


## Direction to walk to reach `target_pos`, using the room's pathfinding grid
## when available so enemies route around pillars.
func move_direction_to(target_pos: Vector2) -> Vector2:
	debug_move_target = target_pos
	debug_move_frame = Engine.get_physics_frames()
	var next := target_pos
	if navigator != null:
		next = navigator.get_next_point(global_position, target_pos)
	var dir := next - global_position
	return dir.normalized() if dir.length() > 1.0 else Vector2.ZERO


static func to_cardinal(v: Vector2) -> Vector2:
	if absf(v.x) >= absf(v.y):
		return Vector2.RIGHT if v.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if v.y >= 0.0 else Vector2.UP


## Steering away from nearby enemies (pixels per second).
func separation_push() -> Vector2:
	var push := Vector2.ZERO
	for node in get_tree().get_nodes_in_group("enemies"):
		var other := node as Enemy
		if other == null or other == self or other.is_dead:
			continue
		var d := global_position - other.global_position
		var dist := d.length()
		if dist < separation_radius:
			if dist < 0.5:
				d = Vector2.RIGHT.rotated(float(get_instance_id() % 628) / 100.0)
				dist = 0.5
			push += d / dist * (separation_radius - dist) / separation_radius
	return push * 50.0


## Committed attacks are not nudged off course; subclasses may override.
func uses_separation() -> bool:
	return ai_state != AIState.ATTACK and ai_state != AIState.TELEGRAPH


## A telegraph glint at `offset` from the feet plus an optional cue sound.
func telegraph_glint(offset: Vector2, sfx: String = "") -> void:
	FX.spawn(self, &"glint", global_position + offset)
	if sfx != "":
		AudioManager.play_sfx(sfx, 0.08)


# ----------------------------------------------------------------------- damage
func _on_hurt(hitbox: Hitbox) -> void:
	if is_dead:
		return
	aggro = true
	_noticed = true
	velocity = hitbox.get_knockback(global_position) * (1.0 - knockback_resistance)
	AudioManager.play_sfx("enemy_hit", 0.1)
	health.take_damage(hitbox.damage)   # may trigger _die()
	if not is_dead:
		_hurt_timer = hurt_time
		set_ai_state(AIState.HURT)
		_on_hurt_started()


func _die() -> void:
	is_dead = true
	set_ai_state(AIState.DEAD)
	contact_hitbox.deactivate()
	hurtbox.invulnerable = true
	set_deferred("collision_layer", 0)
	GameState.enemies_defeated += 1
	GameState.remember(memory_id, "dead")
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
