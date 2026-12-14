extends StaticBody2D
## Treasure chest. Press Interact (E) next to it to open; it pops out its
## contents (coins, a heart or a key) as pickups.

signal opened(chest)

@export var ornate: bool = false
@export_enum("coins", "heart", "key") var contents: String = "coins"
@export var coin_amount: int = 5
## Contents "key" only: which key is inside.
@export var key_id: String = ""

var is_open: bool = false
var _player_near: bool = false
var _time: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var prompt: Sprite2D = $Prompt
@onready var detect: Area2D = $Detect


func _ready() -> void:
	sprite.play(StringName(_kind() + "_closed"))
	prompt.visible = false
	detect.body_entered.connect(_on_body_entered)
	detect.body_exited.connect(_on_body_exited)


func _kind() -> String:
	return "ornate" if ornate else "wood"


func _process(delta: float) -> void:
	_time += delta
	prompt.visible = _player_near and not is_open
	if prompt.visible:
		prompt.position.y = -26.0 + round(sin(_time * 4.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _player_near and not is_open:
		var player := get_tree().get_first_node_in_group("player") as Player
		if player and not player.is_dead():
			get_viewport().set_input_as_handled()
			open()


func open() -> void:
	if is_open:
		return
	is_open = true
	prompt.visible = false
	sprite.play(StringName(_kind() + "_open"))
	AudioManager.play_sfx("chest_open")
	opened.emit(self)
	get_tree().create_timer(0.18, false).timeout.connect(_release_contents)
	sprite.animation_finished.connect(
			func() -> void: sprite.play(StringName(_kind() + "_opened")), CONNECT_ONE_SHOT)


func _release_contents() -> void:
	var mouth := global_position + Vector2(0, -6)
	match contents:
		"key":
			Loot.spawn_key(self, key_id, mouth, Vector2(0, 30), 150.0, 4.0)
			FX.spawn(self, &"sparkle", mouth + Vector2(0, -6))
		"heart":
			Loot.spawn(self, Loot.HEART_SCENE, mouth, Vector2(0, 30), 150.0, 4.0)
	if coin_amount > 0:
		Loot.burst_coins(self, mouth, coin_amount, Vector2(0, 0.9))


func _on_body_entered(body: Node) -> void:
	if body is Player:
		_player_near = true


func _on_body_exited(body: Node) -> void:
	if body is Player:
		_player_near = false
