class_name SkeletonArcher
extends Enemy
## Zoner. Keeps the knight at bow range and punishes standing in open lanes:
##   CHASE      position: back away when the knight is close, close in when far
##              or out of sight, otherwise strafe
##   TELEGRAPH  draws for 0.6 s: creaking bow + a faint aim line that follows
##              the knight, then locks for the last 0.15 s (dodge window)
##   ATTACK     looses one arrow (170 px/s) on the release frame
##   RECOVER    0.4 s, then a cooldown before the next draw
## Fairness: it only shoots while on screen and with a clear line of sight,
## so columns are real cover.

const ARROW := preload("res://Scenes/Enemies/Arrow.tscn")

@export var min_range: float = 64.0
@export var max_range: float = 140.0
@export var shot_cooldown: float = 1.1
## The aim stops tracking this long before the release.
@export var aim_lock_time: float = 0.15

var facing: Vector2 = Vector2.DOWN
var aim_dir: Vector2 = Vector2.DOWN
var shots_fired: int = 0
var _cooldown: float = 0.6
var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0
var _draw_length: float = 0.6
var _shoot_length: float = 0.4

@onready var aim_line: Line2D = $AimLine


func _ready() -> void:
	super()
	contact_hitbox.deactivate()
	aim_line.visible = false
	_draw_length = Skeleton.timeline_of(sprite.sprite_frames, "draw_down")[-1]
	_shoot_length = Skeleton.timeline_of(sprite.sprite_frames, "shoot_down")[-1]
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func draw_length() -> float:
	return _draw_length


func _ai(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var p := get_player()
	match ai_state:
		AIState.TELEGRAPH:
			_update_draw(p, delta)
			return
		AIState.ATTACK, AIState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			if ai_state == AIState.ATTACK and state_time >= 0.1:
				set_ai_state(AIState.RECOVER)
			if ai_state == AIState.RECOVER and state_time >= _shoot_length - 0.1:
				set_ai_state(AIState.CHASE)
				_cooldown = shot_cooldown
			return
	if not aggro or p == null:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		_play_anim("idle")
		return
	var to_p := p.global_position - global_position
	var dist := to_p.length()
	var sees := has_line_of_sight(p)
	if _cooldown <= 0.0 and sees and dist <= max_range + 20.0 and is_on_screen():
		_start_draw(p)
		return
	var want := Vector2.ZERO
	if dist < min_range:
		want = -to_p.normalized()                       # back away
	elif dist > max_range or not sees:
		want = move_direction_to(p.global_position)     # close in / find a lane
	else:
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_timer = randf_range(1.0, 1.8)
			_strafe_sign = -_strafe_sign
		want = to_p.normalized().orthogonal() * _strafe_sign * 0.6
	velocity = velocity.move_toward(want * move_speed, 500.0 * delta)
	facing = to_cardinal(to_p)
	_play_anim("walk" if velocity.length() > 6.0 else "idle")


func _bow_point() -> Vector2:
	return global_position + Vector2(0, -12) + facing * 6.0


func has_line_of_sight(p: Player) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -4),
			p.global_position + Vector2(0, -4), 1)
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## True when the archer stands inside the visible screen area.
func is_on_screen() -> bool:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return true
	var size := get_viewport_rect().size / cam.zoom
	var rect := Rect2(cam.get_screen_center_position() - size * 0.5, size).grow(-8.0)
	return rect.has_point(global_position)


func _start_draw(p: Player) -> void:
	set_ai_state(AIState.TELEGRAPH)
	velocity = Vector2.ZERO
	aim_dir = (p.global_position - global_position).normalized()
	facing = to_cardinal(aim_dir)
	sprite.play("draw_" + Player.dir_to_name(facing))
	AudioManager.play_sfx("bow_draw", 0.08)
	aim_line.visible = true
	_update_aim_line(false)


func _update_draw(p: Player, delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
	var locked := state_time >= _draw_length - aim_lock_time
	if not locked and p != null:
		aim_dir = (p.global_position - global_position).normalized()
	_update_aim_line(locked)
	if state_time >= _draw_length:
		_release()


func _update_aim_line(locked: bool) -> void:
	var from := _bow_point() - global_position
	aim_line.points = PackedVector2Array([from, from + aim_dir * 72.0])
	# Locked = brighter and solid: the last moment to step out of the lane.
	aim_line.default_color = Color(1.0, 0.85, 0.6, 0.85) if locked else Color(0.95, 0.5, 0.45, 0.35)
	aim_line.width = 1.0


func _release() -> void:
	aim_line.visible = false
	set_ai_state(AIState.ATTACK)
	sprite.play("shoot_" + Player.dir_to_name(facing))
	var arrow: Arrow = ARROW.instantiate()
	get_parent().add_child(arrow)
	arrow.launch(global_position + aim_dir * 8.0, aim_dir)
	shots_fired += 1
	AudioManager.play_sfx("arrow_shot", 0.1)


func _play_anim(base: String) -> void:
	var anim := base + "_" + Player.dir_to_name(facing)
	if sprite.animation != anim:
		sprite.play(anim)


func _play_idle() -> void:
	_play_anim("idle")


func _on_hurt_started() -> void:
	aim_line.visible = false
	_cooldown = maxf(_cooldown, 0.5)
	sprite.play("hurt_" + Player.dir_to_name(facing))


func _on_death_started() -> void:
	aim_line.visible = false


func _on_death_finished() -> void:
	FX.spawn(self, &"poof", global_position + Vector2(0, -8))
