class_name Interactable
extends Area2D
## Makes its parent usable with the one Interact key (E / gamepad Y).
## The knight picks the nearest available Interactable in reach (favouring the
## one it faces), shows "[E] <verb>" above it and calls `interact()` on a press;
## the parent object listens to `interacted`. Handbook ch. 46: one key, a
## prompt that says what will happen, and only for the object that will react.

signal interacted(player: Player)
signal player_left

## The word the prompt shows: Open, Pull, Pray, Read, Light...
@export var verb: String = "Use"
## Where the prompt sits, relative to this node.
@export var prompt_offset: Vector2 = Vector2(0, -26)
@export var enabled: bool = true

var player_inside: bool = false


func _ready() -> void:
	add_to_group("interactables")
	collision_layer = 256
	collision_mask = 2
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func is_available() -> bool:
	return enabled and player_inside and is_visible_in_tree()


func prompt_position() -> Vector2:
	return global_position + prompt_offset


func interact(player: Player) -> void:
	if enabled:
		interacted.emit(player)


func _on_body_entered(body: Node) -> void:
	if body is Player:
		player_inside = true


func _on_body_exited(body: Node) -> void:
	if body is Player:
		player_inside = false
		player_left.emit()
