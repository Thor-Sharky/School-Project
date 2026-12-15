class_name Player
extends CharacterBody2D
## The knight (v2): 8-way movement, 4-direction animation, a two-hit sword
## combo, a dodge roll with invulnerability frames, buffered inputs, health
## with i-frames, knockback and death.
##
## Timing contract (docs/DESIGN.md, "Combat contract"): the knight's
## SpriteFrames are the single source of truth. Each move's per-frame
## durations are read at start-up and turned into a frame timeline; the code
## then drives the sprite frame from that timeline, so the hitbox, the slash
## trail and the pose can never drift apart.

signal health_changed(current: int, maximum: int)
signal attacked(direction: Vector2)
signal damaged(amount: int)
## Emitted when hurt, with the world direction the hit came FROM.
signal damaged_from(direction: Vector2)
signal dodged(direction: Vector2)
## Emitted on each walk contact frame (left / right foot plant).
signal footstep
signal died
## The object the Interact key would use now changed (null = none in reach).
signal interact_target_changed(target: Interactable)

enum State { MOVE, ATTACK, DODGE, HURT, DEAD }

@export_group("Movement")
@export var max_speed: float = 92.0
@export var acceleration: float = 1000.0
@export var friction: float = 1300.0

@export_group("Sword")
@export var sword_damage: int = 1
## Pause after the combo finisher before a new combo may start.
@export var combo_end_cooldown: float = 0.08

@export_group("Dodge")
@export var dodge_speed: float = 190.0
@export var dodge_cooldown: float = 0.35

@export_group("Input")
## A press is remembered this long, so a slightly early input still counts.
@export var input_buffer_time: float = 0.15

@export_group("Health")
@export var invulnerability_time: float = 1.0
@export var hurt_stun_time: float = 0.22

## Frame data per move. Frame indices refer to the move's animation:
##   active      - frames on which the hitbox (or roll i-frames) is live
##   cancel_from - first recovery frame; a buffered dodge or combo follow-up
##                 may interrupt from here (startup / active cannot be cancelled)
##   next        - the follow-up move for a buffered attack ("" = combo ends)
const MOVES := {
	"attack1": {"active": [1, 2], "cancel_from": 3, "next": "attack2", "lunge": 70.0,
		"trail": "slash1", "sfx": "sword_swing"},
	"attack2": {"active": [1, 2], "cancel_from": 3, "next": "", "lunge": 95.0,
		"trail": "slash2", "sfx": "sword_swing2"},
	"roll": {"active": [1, 2, 3], "cancel_from": 5, "next": ""},
}

## Sword hitbox placement for each facing: [position, size]. The boxes cover
## the crescent drawn by the slash trail on its contact frames.
const SWORD_BOXES := {
	"down": [Vector2(0, 5), Vector2(28, 14)],
	"up": [Vector2(0, -24), Vector2(28, 14)],
	"left": [Vector2(-13, -9), Vector2(18, 22)],
	"right": [Vector2(13, -9), Vector2(18, 22)],
}
## Centre of the sword arc relative to the feet.
const SLASH_OFFSET := Vector2(0, -10)

var state: State = State.MOVE
## Last cardinal direction the knight faced (attacks go this way).
var facing: Vector2 = Vector2.DOWN
## When false the player ignores input (room transitions, menus, death).
var controls_enabled: bool = true
## The Interactable the knight would use with the Interact key (null = none).
var interact_target: Interactable = null
var prompt: InteractPrompt
## Name of the move being performed ("attack1", "attack2", "roll" or "").
var current_move: String = ""
## Seconds since the current move started.
var move_time: float = 0.0

## move name -> Array of frame start times, plus the total length at the end.
var _timeline: Dictionary = {}
var _clock: float = 0.0
var _attack_pressed_at: float = -INF
var _dodge_pressed_at: float = -INF
var _attack_cooldown: float = 0.0
var _dodge_cooldown: float = 0.0
var _dodge_dir: Vector2 = Vector2.DOWN
var _hurt_timer: float = 0.0
var _damage_invulnerable: bool = false
var _roll_invulnerable: bool = false
var _invuln_tween: Tween
var _auto_walk_dir: Vector2 = Vector2.ZERO
var _auto_walk_time: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var slash: AnimatedSprite2D = $Slash
@onready var shadow: Sprite2D = $Shadow
@onready var sword_hitbox: Hitbox = $SwordHitbox
@onready var sword_shape: CollisionShape2D = $SwordHitbox/CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health


func _ready() -> void:
	add_to_group("player")
	_build_timelines()
	sprite.play("idle_down")
	sprite.frame_changed.connect(_on_sprite_frame_changed)
	slash.visible = false
	sword_hitbox.damage = sword_damage
	sword_hitbox.deactivate()
	sword_hitbox.hit_landed.connect(_on_sword_hit)
	hurtbox.hurt.connect(_on_hurt)
	health.changed.connect(func(c: int, m: int) -> void: health_changed.emit(c, m))
	health.died.connect(_die)
	prompt = InteractPrompt.new()
	prompt.name = "InteractPrompt"
	add_child(prompt)


## Reads each move's per-frame durations from the knight SpriteFrames.
func _build_timelines() -> void:
	var frames := sprite.sprite_frames
	for move: String in MOVES:
		var anim := move + "_down"
		var speed := frames.get_animation_speed(anim)
		var starts: Array[float] = []
		var t := 0.0
		for i in frames.get_frame_count(anim):
			starts.append(t)
			t += frames.get_frame_duration(anim, i) / speed
		starts.append(t)
		_timeline[move] = starts


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event.is_action_pressed("attack"):
		_attack_pressed_at = _clock
	elif event.is_action_pressed("dodge"):
		_dodge_pressed_at = _clock
	elif event.is_action_pressed("interact"):
		if state == State.MOVE and interact_target != null and interact_target.is_available():
			get_viewport().set_input_as_handled()
			interact_target.interact(self)


func _physics_process(delta: float) -> void:
	_clock += delta
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	_auto_walk_time = maxf(0.0, _auto_walk_time - delta)
	match state:
		State.MOVE:
			_state_move(delta)
		State.ATTACK:
			_state_attack(delta)
		State.DODGE:
			_state_dodge(delta)
		State.HURT:
			_state_hurt(delta)
		State.DEAD:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	move_and_slide()
	_update_interact_target()


# ------------------------------------------------------------------ interaction
## Picks the nearest usable object in reach, preferring the one the knight
## faces, so exactly one prompt shows even between two chests.
func _update_interact_target() -> void:
	var best: Interactable = null
	if state == State.MOVE and controls_enabled and _auto_walk_time <= 0.0:
		var best_score := INF
		for node in get_tree().get_nodes_in_group("interactables"):
			var ia := node as Interactable
			if ia == null or not ia.is_available():
				continue
			var to := ia.global_position - global_position
			var score := to.length() - facing.dot(to.normalized()) * 10.0
			if score < best_score:
				best_score = score
				best = ia
	if best != interact_target:
		interact_target = best
		prompt.show_for(best)
		interact_target_changed.emit(best)


# ------------------------------------------------------------------------ input
func _buffered(pressed_at: float) -> bool:
	return controls_enabled and _clock - pressed_at <= input_buffer_time


func _consume_attack() -> bool:
	if _buffered(_attack_pressed_at):
		_attack_pressed_at = -INF
		return true
	return false


func _consume_dodge() -> bool:
	if _buffered(_dodge_pressed_at) and _dodge_cooldown <= 0.0:
		_dodge_pressed_at = -INF
		return true
	return false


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
	_try_buffered_actions()


## Starts a buffered dodge or attack, if any. Called every MOVE tick and on
## the very tick a move ends, so a buffered press is never lost to rounding.
func _try_buffered_actions() -> void:
	if _consume_dodge():
		_start_dodge()
	elif _attack_cooldown <= 0.0 and _consume_attack():
		_start_attack("attack1")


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
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)
	sprite.speed_scale = clampf(velocity.length() / max_speed, 0.6, 1.0) if moving else 1.0


## Footstep sound for the floor under the knight: stone, soft (rugs and
## bridges) or earth (the weathered gate), from the tile's "step" data.
func footstep_sound() -> String:
	for node in get_tree().get_nodes_in_group("rooms"):
		var room := node as Room
		if room.contains_point(global_position):
			return room.footstep_sound(global_position)
	return "footstep"


func _on_sprite_frame_changed() -> void:
	if state == State.MOVE and String(sprite.animation).begins_with("walk_") \
			and sprite.frame % 2 == 0:
		footstep.emit()
		AudioManager.play_sfx(footstep_sound(), 0.15, -6.0)
		if sprite.frame == 0:
			var puff := FX.spawn(self, &"dust", global_position + Vector2(0, -1))
			if puff:
				puff.modulate.a = 0.5


# ------------------------------------------------------------------ move timing
## Index of the frame of `move` that is showing `t` seconds into it.
func frame_at(move: String, t: float) -> int:
	var starts: Array = _timeline[move]
	for i in range(starts.size() - 2, -1, -1):
		if t >= starts[i]:
			return i
	return 0


func move_length(move: String) -> float:
	var starts: Array = _timeline[move]
	return starts[starts.size() - 1]


## Start time of `frame` within `move` (the cancel / active boundaries).
func frame_start(move: String, frame: int) -> float:
	return _timeline[move][frame]


func _show_move_frame() -> void:
	var f := frame_at(current_move, move_time)
	if sprite.frame != f:
		sprite.frame = f
	if slash.visible and slash.frame != f:
		slash.frame = f


func _play_move(move: String) -> void:
	current_move = move
	move_time = 0.0
	sprite.speed_scale = 1.0
	sprite.animation = move + "_" + facing_name()
	sprite.pause()
	sprite.frame = 0


# ------------------------------------------------------------------------ sword
func _start_attack(move: String) -> void:
	# Let the player re-aim with the held direction at the moment of the swing.
	var input := get_input_vector()
	if input != Vector2.ZERO:
		_update_facing(input)
	_stop_roll_invulnerability()
	state = State.ATTACK
	_play_move(move)
	var data: Dictionary = MOVES[move]
	var dir_name := facing_name()
	velocity = facing * float(data["lunge"])
	slash.position = SLASH_OFFSET + facing * 2.0
	slash.animation = String(data["trail"]) + "_" + dir_name
	slash.pause()
	slash.frame = 0
	slash.visible = true
	var box: Array = SWORD_BOXES[dir_name]
	sword_hitbox.position = box[0]
	(sword_shape.shape as RectangleShape2D).size = box[1]
	sword_hitbox.knockback_direction = facing
	sword_hitbox.deactivate()
	AudioManager.play_sfx(String(data["sfx"]), 0.1)
	attacked.emit(facing)


func _state_attack(delta: float) -> void:
	move_time += delta
	velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
	var data: Dictionary = MOVES[current_move]
	var f := frame_at(current_move, move_time)
	var live: bool = f in data["active"] and move_time < move_length(current_move)
	if live and not sword_hitbox.active:
		sword_hitbox.activate()
	elif not live and sword_hitbox.active:
		sword_hitbox.deactivate()
	_show_move_frame()
	# Recovery may be cancelled by a buffered dodge or the combo follow-up.
	if f >= int(data["cancel_from"]):
		if _consume_dodge():
			_end_attack(false)
			_start_dodge()
			return
		if data["next"] != "" and _consume_attack():
			_start_attack(String(data["next"]))
			return
	if move_time >= move_length(current_move):
		_end_attack(data["next"] == "")
		_try_buffered_actions()


func _end_attack(finisher: bool = false) -> void:
	sword_hitbox.deactivate()
	slash.visible = false
	current_move = ""
	if finisher:
		_attack_cooldown = combo_end_cooldown
	state = State.MOVE
	_update_move_animation()


func is_attacking() -> bool:
	return state == State.ATTACK


func _on_sword_hit(target: Hurtbox) -> void:
	var spark_pos := sword_hitbox.global_position.lerp(target.get_center(), 0.6)
	FX.spawn(self, &"hit_spark", spark_pos)
	FX.shake(self, 2.0, 0.12)
	FX.hit_stop(self, 0.045)


# ------------------------------------------------------------------------ dodge
func _start_dodge() -> void:
	var input := get_input_vector()
	_dodge_dir = input.normalized() if input != Vector2.ZERO else facing
	if input != Vector2.ZERO:
		_update_facing(input)
	state = State.DODGE
	_play_move("roll")
	velocity = _dodge_dir * dodge_speed
	FX.spawn(self, &"dust", global_position)
	AudioManager.play_sfx("roll", 0.08)
	dodged.emit(_dodge_dir)


func _state_dodge(delta: float) -> void:
	move_time += delta
	var f := frame_at("roll", move_time)
	var invuln: bool = f in MOVES["roll"]["active"]
	if invuln != _roll_invulnerable:
		_roll_invulnerable = invuln
		_refresh_invulnerability()
	# Full speed while tumbling, then brake on the rise frame.
	var target := _dodge_dir * dodge_speed if f < 4 else _dodge_dir * max_speed * 0.4
	velocity = velocity.move_toward(target, 2400.0 * delta)
	shadow.scale = Vector2.ONE * (0.85 if f in [1, 2, 3] else 1.0)
	_show_move_frame()
	if move_time >= move_length("roll"):
		_end_dodge()
		_try_buffered_actions()


func _end_dodge() -> void:
	_stop_roll_invulnerability()
	shadow.scale = Vector2.ONE
	current_move = ""
	_dodge_cooldown = dodge_cooldown
	FX.spawn(self, &"dust", global_position)
	state = State.MOVE
	_update_move_animation()


func is_dodging() -> bool:
	return state == State.DODGE


func _stop_roll_invulnerability() -> void:
	if _roll_invulnerable:
		_roll_invulnerable = false
		_refresh_invulnerability()


func _refresh_invulnerability() -> void:
	if state == State.DEAD:
		hurtbox.invulnerable = true
	else:
		hurtbox.invulnerable = _damage_invulnerable or _roll_invulnerable


## Walks the knight in `dir` without player input (used by room transitions).
func auto_walk(dir: Vector2, duration: float, speed_factor: float = 0.6) -> void:
	if state == State.ATTACK:
		_end_attack()
	elif state == State.DODGE:
		_end_dodge()
	_attack_pressed_at = -INF
	_dodge_pressed_at = -INF
	_auto_walk_dir = dir.normalized() * speed_factor
	_auto_walk_time = duration


# ----------------------------------------------------------------------- health
func _on_hurt(hitbox: Hitbox) -> void:
	if state == State.DEAD:
		return
	_start_invulnerability()
	velocity = hitbox.get_knockback(global_position)
	sword_hitbox.deactivate()
	slash.visible = false
	current_move = ""
	shadow.scale = Vector2.ONE
	_roll_invulnerable = false
	FX.shake(self, 4.0, 0.25)
	FX.hit_stop(self, 0.07)
	AudioManager.play_sfx("player_hurt", 0.05)
	var from := hitbox.global_position - global_position
	damaged_from.emit(from.normalized() if from != Vector2.ZERO else -facing)
	damaged.emit(hitbox.damage)
	health.take_damage(hitbox.damage)   # may call _die()
	if state != State.DEAD:
		state = State.HURT
		_hurt_timer = hurt_stun_time
		sprite.speed_scale = 1.0
		sprite.play("hurt_" + facing_name())


func _state_hurt(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	_hurt_timer -= delta
	if _hurt_timer <= 0.0:
		state = State.MOVE
		_update_move_animation()


func _start_invulnerability() -> void:
	_damage_invulnerable = true
	_refresh_invulnerability()
	if _invuln_tween:
		_invuln_tween.kill()
	_invuln_tween = create_tween()
	if Settings.reduced_flashing:
		# no blinking: the knight stays half see-through while invulnerable
		_invuln_tween.tween_property(sprite, "modulate:a", 0.55, 0.0)
		_invuln_tween.tween_interval(invulnerability_time)
	else:
		var blinks := int(invulnerability_time / 0.1)
		for i in blinks:
			_invuln_tween.tween_property(sprite, "modulate:a", 0.25 if i % 2 == 0 else 1.0, 0.0)
			_invuln_tween.tween_interval(0.1)
	_invuln_tween.tween_property(sprite, "modulate:a", 1.0, 0.0)
	_invuln_tween.tween_callback(func() -> void:
		_damage_invulnerable = false
		_refresh_invulnerability())


func heal(amount: int) -> int:
	return health.heal(amount)


## Changes the number of hearts (heart containers, loading a save).
func set_max_health(value: int, refill: bool = true) -> void:
	health.max_health = maxi(1, value)
	health.current = health.max_health if refill else mini(health.current, health.max_health)
	health.changed.emit(health.current, health.max_health)


func heal_full() -> void:
	health.current = health.max_health
	health.changed.emit(health.current, health.max_health)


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
