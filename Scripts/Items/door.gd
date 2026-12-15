class_name Door
extends StaticBody2D
## Door filling a 2-tile wall opening.
##  * iron / gold: locked; walking into it with a matching key spends the key and opens it.
##  * gate: sealed until every enemy in its room is defeated, then rises by itself.
##  * lever: a portcullis raised by a lever elsewhere (sets `open_flag`).
## An opened door is remembered in the save.

signal opened(door)

@export_enum("iron", "gold", "gate", "lever") var door_type: String = "iron"
## Lever doors: the world flag that raises them.
@export var open_flag: String = "shortcut_open"

var is_open: bool = false
var memory_id: String = ""
## The last notice this door showed (also sent to the HUD through `Events`).
var last_message: String = ""
var _room: Room
var _message_cooldown: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var bump: Area2D = $Bump


func _ready() -> void:
	add_to_group("persistent")
	add_to_group("doors")
	memory_id = GameState.world_id(self)
	sprite.play(StringName(_art() + "_closed"))
	_room = _find_room()
	if door_type == "gate" and _room:
		_room.cleared.connect(_on_room_cleared)
		_check_room_already_clear.call_deferred()
	if door_type == "lever":
		GameState.flag_set.connect(_on_flag_set)


## Lever doors use the portcullis art.
func _art() -> String:
	return "gate" if door_type == "lever" else door_type


func apply_memory() -> void:
	if GameState.recall(memory_id) == "open" \
			or (door_type == "lever" and GameState.has_flag(open_flag)):
		open(true)


func _on_flag_set(flag: String) -> void:
	if flag == open_flag:
		open()


func _physics_process(delta: float) -> void:
	_message_cooldown = maxf(0.0, _message_cooldown - delta)
	if is_open:
		return
	for body in bump.get_overlapping_bodies():
		if body is Player and not body.is_dead():
			_on_player_bump()
			return


func _on_player_bump() -> void:
	if door_type == "gate":
		_show_message("Sealed. Defeat every monster in this hall.")
	elif door_type == "lever":
		_show_message("Barred. The lever must be on the other side.")
	elif GameState.use_key(door_type):
		open()
	else:
		_show_message("Locked. Needs the %s." % GameState.key_display_name(door_type))


## `instant`: already open when the level loads (no animation or sound).
func open(instant: bool = false) -> void:
	if is_open:
		return
	is_open = true
	GameState.remember(memory_id, "open")
	shape.set_deferred("disabled", true)
	if instant:
		sprite.play(StringName(_art() + "_opened"))
		opened.emit(self)
		return
	sprite.play(StringName(_art() + "_open"))
	AudioManager.play_sfx("gate_open" if door_type in ["gate", "lever"] else "door_unlock")
	FX.shake(self, 1.5, 0.3)
	FX.spawn(self, &"dust", global_position + Vector2(-8, -2))
	FX.spawn(self, &"dust", global_position + Vector2(8, -2))
	opened.emit(self)


func _show_message(text: String) -> void:
	if _message_cooldown > 0.0:
		return
	_message_cooldown = 2.0
	last_message = text
	AudioManager.play_sfx("locked")
	Events.show_message(text)


func _on_room_cleared(_r: Room) -> void:
	# Let the last enemy's death play out before the gate grinds open.
	get_tree().create_timer(0.7, false).timeout.connect(open)


func _check_room_already_clear() -> void:
	if _room.is_cleared:
		open()


func _find_room() -> Room:
	var n := get_parent()
	while n:
		if n is Room:
			return n
		n = n.get_parent()
	return null
