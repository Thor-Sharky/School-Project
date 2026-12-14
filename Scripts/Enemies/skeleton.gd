class_name Skeleton
extends Enemy
## Aggressive melee enemy. Chases the player, then telegraphs (wind-up pose),
## lunges and slashes with a rusty blade in one of four directions.

@export var attack_range: float = 26.0
@export var attack_cooldown: float = 0.9
@export var attack_damage: int = 1

## Attack timeline (seconds) matching skeleton_attack: frame durations 3,1,1,2 @ 10 fps.
const WINDUP_END := 0.3
const HIT_START := 0.34
const HIT_END := 0.5
const ATTACK_END := 0.7
const WEAPON_BOXES := {
	"down": [Vector2(0, 4), Vector2(22, 14)],
	"up": [Vector2(0, -22), Vector2(22, 14)],
	"left": [Vector2(-12, -9), Vector2(16, 18)],
	"right": [Vector2(12, -9), Vector2(16, 18)],
}

var facing: Vector2 = Vector2.DOWN
var attacking: bool = false
var _attack_t: float = 0.0
var _cooldown: float = 0.0

@onready var weapon_hitbox: Hitbox = $WeaponHitbox
@onready var weapon_shape: CollisionShape2D = $WeaponHitbox/CollisionShape2D


func _ready() -> void:
	super()
	weapon_hitbox.damage = attack_damage
	weapon_hitbox.deactivate()


func _ai(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if attacking:
		_update_attack(delta)
		return
	var p := get_player()
	if not aggro or p == null:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		_play_anim("idle")
		return
	var to_player := p.global_position - global_position
	if to_player.length() <= attack_range and _cooldown <= 0.0:
		_start_attack(to_player)
		return
	if to_player.length() <= attack_range * 0.6:
		# Too close while on cooldown: hold ground and face the player.
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		facing = to_cardinal(to_player)
		_play_anim("idle")
		return
	var dir := move_direction_to(p.global_position)
	velocity = velocity.move_toward(dir * move_speed, 600.0 * delta)
	if velocity.length() > 4.0:
		facing = to_cardinal(velocity)
	_play_anim("walk")


func _start_attack(to_player: Vector2) -> void:
	attacking = true
	_attack_t = 0.0
	facing = to_cardinal(to_player)
	velocity = Vector2.ZERO
	var dir_name := Player.dir_to_name(facing)
	var box: Array = WEAPON_BOXES[dir_name]
	weapon_hitbox.position = box[0]
	(weapon_shape.shape as RectangleShape2D).size = box[1]
	weapon_hitbox.knockback_direction = facing
	sprite.play("attack_" + dir_name)
	AudioManager.play_sfx("skeleton_windup", 0.1)


func _update_attack(delta: float) -> void:
	var before := _attack_t
	_attack_t += delta
	if before < WINDUP_END and _attack_t >= WINDUP_END:
		velocity = facing * 75.0     # lunge
		AudioManager.play_sfx("sword_swing", 0.2, -4.0)
	velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
	var live := _attack_t >= HIT_START and _attack_t < HIT_END
	if live and not weapon_hitbox.active:
		weapon_hitbox.activate()
	elif not live and weapon_hitbox.active:
		weapon_hitbox.deactivate()
	if _attack_t >= ATTACK_END:
		_end_attack()


func _end_attack() -> void:
	attacking = false
	weapon_hitbox.deactivate()
	_cooldown = attack_cooldown
	_play_anim("idle")


func _play_anim(base: String) -> void:
	var anim := base + "_" + Player.dir_to_name(facing)
	if sprite.animation != anim:
		sprite.play(anim)


func _play_idle() -> void:
	_play_anim("idle")


func _on_hurt_started() -> void:
	if attacking:
		attacking = false
		weapon_hitbox.deactivate()
		_cooldown = attack_cooldown * 0.5
	sprite.play("hurt_" + Player.dir_to_name(facing))


func _on_death_started() -> void:
	attacking = false
	weapon_hitbox.deactivate()


func _on_death_finished() -> void:
	FX.spawn(self, &"poof", global_position + Vector2(0, -8))
