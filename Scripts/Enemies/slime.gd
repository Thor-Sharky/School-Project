class_name Slime
extends Enemy
## Slow hopping blob. Moves only while airborne (frames 1-4 of "move"), so
## it creeps toward the player in short hops and deals contact damage.

const CRIMSON_FRAMES := preload("res://Resources/SpriteFrames/slime_crimson_frames.tres")

## Crimson slimes are tougher and hop faster.
@export var crimson: bool = false
@export var hop_speed: float = 62.0
@export var wander_speed: float = 26.0
@export var rest_min: float = 0.3
@export var rest_max: float = 0.7

enum Phase { REST, HOP }

var _phase: Phase = Phase.REST
var _phase_timer: float = 0.0
var _hop_dir: Vector2 = Vector2.ZERO
var _hop_speed_now: float = 0.0


func _ready() -> void:
	if crimson:
		max_health = 5
		hop_speed = 82.0
		rest_min = 0.15
		rest_max = 0.4
		coin_drop_chance = 0.9
		coin_drop_max = 3
	super()
	if crimson:
		sprite.sprite_frames = CRIMSON_FRAMES
		_play_idle()
	_phase_timer = randf_range(0.2, 1.0)


func _ai(delta: float) -> void:
	_phase_timer -= delta
	match _phase:
		Phase.REST:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			if _phase_timer <= 0.0:
				_start_hop()
		Phase.HOP:
			var airborne := sprite.animation == &"move" and sprite.frame >= 1 and sprite.frame <= 4
			velocity = _hop_dir * _hop_speed_now if airborne else velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			if _phase_timer <= 0.0 or (sprite.animation == &"move" and not sprite.is_playing()):
				_phase = Phase.REST
				_phase_timer = randf_range(rest_min, rest_max) * (1.0 if aggro else 2.5)
				_play_idle()


func _start_hop() -> void:
	var p := get_player()
	if aggro and p:
		_hop_dir = move_direction_to(p.global_position)
		_hop_speed_now = hop_speed
	else:
		_hop_dir = Vector2.from_angle(randf() * TAU) if randf() < 0.6 else Vector2.ZERO
		_hop_speed_now = wander_speed
	_phase = Phase.HOP
	_phase_timer = 0.6
	sprite.play("move")
	sprite.frame = 0
	if _hop_dir != Vector2.ZERO:
		sprite.flip_h = _hop_dir.x < 0.0
	AudioManager.play_sfx("slime_hop", 0.15, -8.0)


func _on_hurt_finished() -> void:
	_phase = Phase.REST
	_phase_timer = 0.15
	_play_idle()


func _on_death_started() -> void:
	sprite.flip_h = false
