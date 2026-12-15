class_name Skeleton
extends Enemy
## Bruiser. Chases the knight, then commits to a heavy lunging slash:
##   TELEGRAPH  raises the blade for 0.4 s: eye glint + bone rattle + pose
##   ATTACK     lunge; the blade hitbox is live on the swing/strike frames
##   RECOVER    0.5 s with its guard down (punish window), then a cooldown
## Timing comes from the skeleton_attack frame durations (the animation is the
## source of truth), so pose, hitbox and sound cannot drift apart.

@export var attack_range: float = 26.0
@export var attack_cooldown: float = 0.6
@export var attack_damage: int = 1
@export var lunge_speed: float = 80.0

## Frames of attack_<dir> on which the blade is live.
const ACTIVE_FRAMES := [1, 2]
const WEAPON_BOXES := {
	"down": [Vector2(0, 4), Vector2(22, 14)],
	"up": [Vector2(0, -22), Vector2(22, 14)],
	"left": [Vector2(-12, -9), Vector2(16, 18)],
	"right": [Vector2(12, -9), Vector2(16, 18)],
}

var facing: Vector2 = Vector2.DOWN
var attacking: bool = false
## Frame start times of the attack (plus its total length at the end).
var attack_timeline: Array[float] = []
var _attack_t: float = 0.0
var _cooldown: float = 0.0

@onready var weapon_hitbox: Hitbox = $WeaponHitbox
@onready var weapon_shape: CollisionShape2D = $WeaponHitbox/CollisionShape2D


func _ready() -> void:
	super()
	weapon_hitbox.damage = attack_damage
	weapon_hitbox.deactivate()
	attack_timeline = timeline_of(sprite.sprite_frames, "attack_down")


## Frame start times of `anim` in seconds, plus its total length.
static func timeline_of(frames: SpriteFrames, anim: String) -> Array[float]:
	var out: Array[float] = []
	var t := 0.0
	var speed := frames.get_animation_speed(anim)
	for i in frames.get_frame_count(anim):
		out.append(t)
		t += frames.get_frame_duration(anim, i) / speed
	out.append(t)
	return out


func windup_time() -> float:
	return attack_timeline[1]


func active_window() -> Vector2:
	return Vector2(attack_timeline[ACTIVE_FRAMES[0]], attack_timeline[ACTIVE_FRAMES[-1] + 1])


func attack_length() -> float:
	return attack_timeline[-1]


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
	if ai_state != AIState.CHASE:
		set_ai_state(AIState.CHASE)
	var dir := move_direction_to(p.global_position)
	velocity = velocity.move_toward(dir * move_speed, 600.0 * delta)
	if velocity.length() > 4.0:
		facing = to_cardinal(velocity)
	_play_anim("walk")


func _start_attack(to_player: Vector2) -> void:
	attacking = true
	_attack_t = 0.0
	set_ai_state(AIState.TELEGRAPH)
	facing = to_cardinal(to_player)
	velocity = Vector2.ZERO
	var dir_name := Player.dir_to_name(facing)
	var box: Array = WEAPON_BOXES[dir_name]
	weapon_hitbox.position = box[0]
	(weapon_shape.shape as RectangleShape2D).size = box[1]
	weapon_hitbox.knockback_direction = facing
	sprite.play("attack_" + dir_name)
	# Three-channel telegraph: raised pose, eye glint, rattle.
	telegraph_glint(Vector2(-3 if facing == Vector2.LEFT else 3, -20), "skeleton_windup")


func _update_attack(delta: float) -> void:
	var before := _attack_t
	_attack_t += delta
	if before < windup_time() and _attack_t >= windup_time():
		velocity = facing * lunge_speed
		set_ai_state(AIState.ATTACK)
		AudioManager.play_sfx("sword_swing", 0.2, -4.0)
	velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
	var win := active_window()
	var live := _attack_t >= win.x and _attack_t < win.y
	if live and not weapon_hitbox.active:
		weapon_hitbox.activate()
	elif not live and weapon_hitbox.active:
		weapon_hitbox.deactivate()
	if _attack_t >= win.y and ai_state == AIState.ATTACK:
		set_ai_state(AIState.RECOVER)
	if _attack_t >= attack_length():
		_end_attack()


func _end_attack() -> void:
	attacking = false
	weapon_hitbox.deactivate()
	_cooldown = attack_cooldown
	set_ai_state(AIState.CHASE)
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
