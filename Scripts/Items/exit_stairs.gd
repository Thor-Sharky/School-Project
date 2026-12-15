class_name ExitStairs
extends Area2D
## The stairway out of the dungeon. Stepping onto it wins the game.
## v2: while `requires_flag` is missing (the Bone Warden still stands) an
## arcane ward seals it; walking into it says why. The ward breaks when the
## flag is set.

signal reached
signal unsealed

const FRAMES := preload("res://Resources/SpriteFrames/world_frames.tres")

## World flag needed to use the stairs ("" = always open).
@export var requires_flag: String = ""

var triggered: bool = false
var is_sealed: bool = false
var _seal_body: StaticBody2D
var _wards: Array[AnimatedSprite2D] = []
var _message_cooldown: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	add_to_group("persistent")
	sprite.play(&"exit")
	body_entered.connect(_on_body_entered)
	if requires_flag != "" and not GameState.has_flag(requires_flag):
		_seal()
	GameState.flag_set.connect(_on_flag_set)


func _seal() -> void:
	is_sealed = true
	_seal_body = StaticBody2D.new()
	_seal_body.collision_layer = 1
	_seal_body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(32, 8)
	cs.shape = rect
	cs.position = Vector2(0, -4)
	_seal_body.add_child(cs)
	add_child(_seal_body)
	for x in [-8.0, 8.0]:
		var w := AnimatedSprite2D.new()
		w.sprite_frames = FRAMES
		w.offset = Vector2(0, -14)
		w.position = Vector2(x, 0)
		w.z_index = 1
		add_child(w)
		w.play(&"ward")
		_wards.append(w)


func unseal(instant: bool = false) -> void:
	if not is_sealed:
		return
	is_sealed = false
	if _seal_body:
		_seal_body.queue_free()
		_seal_body = null
	for w in _wards:
		if instant:
			w.queue_free()
		else:
			var t := w.create_tween()
			t.tween_property(w, "modulate:a", 0.0, 0.8)
			t.tween_callback(w.queue_free)
	_wards.clear()
	if not instant:
		AudioManager.play_sfx("secret")
		Events.show_message("The ward on the stairway breaks. Daylight!")
	unsealed.emit()


func apply_memory() -> void:
	if is_sealed and GameState.has_flag(requires_flag):
		unseal(true)


func _on_flag_set(flag: String) -> void:
	if flag == requires_flag:
		unseal()


func _physics_process(delta: float) -> void:
	_message_cooldown = maxf(0.0, _message_cooldown - delta)
	if not is_sealed or _message_cooldown > 0.0:
		return
	var p := get_tree().get_first_node_in_group("player") as Player
	if p and not p.is_dead() and p.global_position.distance_to(global_position + Vector2(0, 8)) < 18.0:
		_message_cooldown = 2.5
		AudioManager.play_sfx("locked")
		Events.show_message("A ward seals the stairway. The Warden's power holds it.")


func _on_body_entered(body: Node) -> void:
	if triggered or is_sealed or not body is Player or body.is_dead():
		return
	triggered = true
	reached.emit()
	GameState.trigger_victory()
