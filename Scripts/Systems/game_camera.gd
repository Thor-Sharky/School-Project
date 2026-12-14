class_name GameCamera
extends Camera2D
## Pixel-perfect follow camera.
## - Tracks a target every physics frame (rounded to whole pixels, no smoothing,
##   so sprites never jitter against the tile grid).
## - Clamps to the current room bounds; rooms smaller than the screen are centred.
## - Pans smoothly between rooms and supports decaying screen shake.

@export var target_path: NodePath

var target: Node2D
## World-space rectangle the view must stay inside (size zero = unbounded).
@export var bounds: Rect2 = Rect2()

var _shake_strength: float = 0.0
var _shake_duration: float = 0.0
var _shake_time_left: float = 0.0
var _transitioning: bool = false


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	process_physics_priority = 100     # run after the player has moved
	position_smoothing_enabled = false
	if not target_path.is_empty():
		target = get_node_or_null(target_path)
	snap_to_target()


func _physics_process(delta: float) -> void:
	if not _transitioning and is_instance_valid(target):
		global_position = clamp_to_bounds(target.global_position, bounds).round()
	_update_shake(delta)


func snap_to_target() -> void:
	if is_instance_valid(target):
		global_position = clamp_to_bounds(target.global_position, bounds).round()
		reset_physics_interpolation()


## Returns the camera centre that keeps `point` in view without leaving `rect`.
func clamp_to_bounds(point: Vector2, rect: Rect2) -> Vector2:
	if rect.size == Vector2.ZERO:
		return point
	var half := get_viewport_rect().size * 0.5 / zoom
	var result := point
	var min_p := rect.position + half
	var max_p := rect.end - half
	result.x = rect.get_center().x if min_p.x > max_p.x else clampf(point.x, min_p.x, max_p.x)
	result.y = rect.get_center().y if min_p.y > max_p.y else clampf(point.y, min_p.y, max_p.y)
	return result


## Smoothly pans into a new room. Awaitable: `await camera.pan_to_bounds(rect)`.
## The destination follows the target while panning, so nothing snaps at the end.
func pan_to_bounds(new_bounds: Rect2, duration: float = 0.45) -> void:
	_transitioning = true
	var from := global_position
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(t: float) -> void:
		var goal := clamp_to_bounds(target.global_position if is_instance_valid(target) else from, new_bounds)
		global_position = from.lerp(goal, t).round(), 0.0, 1.0, duration)
	await tween.finished
	bounds = new_bounds
	_transitioning = false


func is_transitioning() -> bool:
	return _transitioning


## Screen shake: `strength` in pixels, fades out over `duration` seconds.
func shake(strength: float, duration: float = 0.2) -> void:
	if strength >= _shake_strength * (_shake_time_left / maxf(_shake_duration, 0.001)):
		_shake_strength = strength
		_shake_duration = duration
		_shake_time_left = duration


func _update_shake(delta: float) -> void:
	if _shake_time_left <= 0.0:
		offset = Vector2.ZERO
		return
	_shake_time_left -= delta
	var k := clampf(_shake_time_left / _shake_duration, 0.0, 1.0)
	var amount := _shake_strength * k
	offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount)).round()
