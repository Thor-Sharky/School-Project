class_name Bat
extends Enemy
## Flanker. Circles the knight at a distance, then dives:
##   CHASE      orbit around the knight (flies over water; walls still block it)
##   TELEGRAPH  stops and screeches for 0.35 s (spread wings, open mouth, cry);
##              the dive direction locks at the end of the screech
##   ATTACK     straight swoop at 210 px/s, contact damage live
##   RECOVER    flutters away, harmless, for 0.6 s
## It punishes tunnel vision: watch the edges of the fight.

@export var orbit_radius: float = 56.0
@export var orbit_speed: float = 75.0
@export var screech_time: float = 0.35
@export var swoop_speed: float = 210.0
@export var swoop_time: float = 0.42
@export var recover_time: float = 0.6
@export var dive_cooldown: float = 1.3
## Height of the bat above its shadow (pixels).
@export var fly_height: float = 12.0

var swoop_dir: Vector2 = Vector2.DOWN
var _orbit_angle: float = 0.0
var _orbit_sign: float = 1.0
var _cooldown: float = 1.0
var _bob: float = 0.0


func _ready() -> void:
	super()
	contact_hitbox.deactivate()
	_orbit_angle = randf() * TAU
	_orbit_sign = 1.0 if randf() < 0.5 else -1.0
	_bob = randf() * TAU


func _physics_process(delta: float) -> void:
	_bob += delta * 6.0
	sprite.offset.y = -fly_height - 4.0 + sin(_bob) * 1.5
	super(delta)


func _play_idle() -> void:
	if sprite.animation != &"fly":
		sprite.play("fly")


func _ai(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var p := get_player()
	match ai_state:
		AIState.TELEGRAPH:
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			if state_time >= screech_time:
				if p:
					swoop_dir = (p.global_position - global_position).normalized()
				_start_swoop()
			return
		AIState.ATTACK:
			velocity = swoop_dir * swoop_speed
			if state_time >= swoop_time or get_slide_collision_count() > 0:
				_end_swoop()
			return
		AIState.RECOVER:
			velocity = velocity.move_toward(-swoop_dir.orthogonal() * 40.0 * _orbit_sign, 300.0 * delta)
			if state_time >= recover_time:
				set_ai_state(AIState.CHASE)
				_cooldown = dive_cooldown
			return
	_play_idle()
	if not aggro or p == null:
		# Idle hover around the roost.
		velocity = Vector2(cos(_bob * 0.3), sin(_bob * 0.4)) * 10.0
		return
	_orbit_angle += _orbit_sign * orbit_speed / orbit_radius * delta
	var target := p.global_position + Vector2.from_angle(_orbit_angle) * orbit_radius
	var to_target := target - global_position
	velocity = velocity.move_toward(to_target.limit_length(1.0) * orbit_speed, 400.0 * delta)
	sprite.flip_h = velocity.x < 0.0
	var dist := global_position.distance_to(p.global_position)
	if _cooldown <= 0.0 and dist > 32.0 and dist < 110.0:
		_start_screech()


func _start_screech() -> void:
	set_ai_state(AIState.TELEGRAPH)
	sprite.play("screech")
	AudioManager.play_sfx("bat_screech", 0.1)


func _start_swoop() -> void:
	set_ai_state(AIState.ATTACK)
	sprite.play("swoop")
	sprite.flip_h = swoop_dir.x < 0.0
	contact_hitbox.knockback_direction = swoop_dir
	contact_hitbox.activate()


func _end_swoop() -> void:
	contact_hitbox.deactivate()
	set_ai_state(AIState.RECOVER)
	_orbit_sign = -_orbit_sign
	_orbit_angle = (global_position - (get_player().global_position if get_player() else global_position)).angle()
	sprite.play("fly")


func uses_separation() -> bool:
	return ai_state != AIState.ATTACK


func _on_hurt_started() -> void:
	contact_hitbox.deactivate()
	sprite.play("hurt")


func _on_hurt_finished() -> void:
	set_ai_state(AIState.RECOVER if aggro else AIState.IDLE)
	_cooldown = maxf(_cooldown, 0.6)
	sprite.play("fly")


func _on_death_finished() -> void:
	FX.spawn(self, &"poof", global_position + Vector2(0, -fly_height))
