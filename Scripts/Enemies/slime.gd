class_name Slime
extends Enemy
## Chaser (green) / controller (crimson). A hopping blob that is only
## dangerous mid-hop:
##   TELEGRAPH  squashes down for 0.35 s ("tell" + squelch), aim locked at the end
##   ATTACK     the hop; moves and deals contact damage on airborne frames 1-4
##   RECOVER    lands and rests 0.5 s (harmless: the punish window)
## Crimson slimes hop faster and leave an acid puddle wherever they land.

const CRIMSON_FRAMES := preload("res://Resources/SpriteFrames/slime_crimson_frames.tres")
const ACID := preload("res://Scenes/Enemies/AcidPuddle.tscn")

@export var crimson: bool = false
@export var hop_speed: float = 62.0
@export var wander_speed: float = 26.0
## Rest after a hop at the knight.
@export var rest_time: float = 0.5
## Most acid puddles one crimson slime keeps alive at once.
@export var max_puddles: int = 3

var _hop_dir: Vector2 = Vector2.ZERO
var _hop_speed_now: float = 0.0
var _wander_timer: float = 0.0
var _hop_t: float = 0.0
var _puddles: Array[Node] = []


func _ready() -> void:
	if crimson:
		max_health = 5
		hop_speed = 82.0
		rest_time = 0.45
		coin_drop_chance = 0.9
		coin_drop_max = 3
	super()
	if crimson:
		sprite.sprite_frames = CRIMSON_FRAMES
		_play_idle()
	contact_hitbox.deactivate()
	_wander_timer = randf_range(0.4, 1.2)


func _ai(delta: float) -> void:
	match ai_state:
		AIState.IDLE:
			_wander(delta)
		AIState.CHASE:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			_start_tell()
		AIState.TELEGRAPH:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			if state_time >= tell_length():
				var p := get_player()
				_hop_dir = move_direction_to(p.global_position) if p else Vector2.ZERO
				_hop_speed_now = hop_speed
				_start_hop()
		AIState.ATTACK:
			_update_hop(delta)
		AIState.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			if state_time >= rest_time:
				set_ai_state(AIState.CHASE if aggro else AIState.IDLE)


func tell_length() -> float:
	var f := sprite.sprite_frames
	var total := 0.0
	for i in f.get_frame_count("tell"):
		total += f.get_frame_duration("tell", i)
	return total / f.get_animation_speed("tell")


func _start_tell() -> void:
	set_ai_state(AIState.TELEGRAPH)
	sprite.play("tell")
	AudioManager.play_sfx("slime_tell", 0.12, -6.0)


## Wandering while unaware: short random hops with no contact damage.
func _wander(delta: float) -> void:
	if sprite.animation == &"move":
		_update_hop(delta)
		return
	velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(1.0, 2.2)
		_hop_dir = Vector2.from_angle(randf() * TAU) if randf() < 0.6 else Vector2.ZERO
		_hop_speed_now = wander_speed
		_hop_t = 0.0
		sprite.play("move")
		sprite.frame = 0


func _start_hop() -> void:
	set_ai_state(AIState.ATTACK)
	_hop_t = 0.0
	sprite.play("move")
	sprite.frame = 0
	if _hop_dir != Vector2.ZERO:
		sprite.flip_h = _hop_dir.x < 0.0
	contact_hitbox.activate()
	AudioManager.play_sfx("slime_hop", 0.15, -8.0)


## One hop = one pass through the 6-frame "move" animation.
func hop_length() -> float:
	var f := sprite.sprite_frames
	return f.get_frame_count("move") / f.get_animation_speed("move")


func _update_hop(delta: float) -> void:
	_hop_t += delta
	var airborne := sprite.animation == &"move" and sprite.frame >= 1 and sprite.frame <= 4
	if airborne:
		velocity = _hop_dir * _hop_speed_now
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	# Crimson: glows on the falling frame, just before the acid lands.
	if crimson and ai_state == AIState.ATTACK:
		sprite.modulate = Color.WHITE.lerp(Color(1.5, 1.25, 1.25), Settings.flash_strength()) if sprite.frame == 4 else Color.WHITE
	if _hop_t >= hop_length() - 0.01:
		if ai_state == AIState.ATTACK:
			_land()
		else:
			_play_idle()


func _land() -> void:
	contact_hitbox.deactivate()
	sprite.modulate = Color.WHITE
	set_ai_state(AIState.RECOVER)
	_play_idle()
	if crimson:
		_spawn_acid()


func _spawn_acid() -> void:
	_puddles = _puddles.filter(func(n: Node) -> bool: return is_instance_valid(n))
	while _puddles.size() >= max_puddles:
		var old: Node = _puddles.pop_front()
		old.queue_free()
	var puddle: Node2D = ACID.instantiate()
	get_parent().add_child(puddle)
	# Sorted 8 px "behind" its centre so anyone standing in it draws on top.
	puddle.global_position = global_position + Vector2(0, -8)
	_puddles.append(puddle)


func _on_hurt_started() -> void:
	contact_hitbox.deactivate()
	sprite.modulate = Color.WHITE
	sprite.play("hurt")


func _on_hurt_finished() -> void:
	set_ai_state(AIState.RECOVER if aggro else AIState.IDLE)
	_play_idle()


func _on_death_started() -> void:
	sprite.flip_h = false
	sprite.modulate = Color.WHITE
