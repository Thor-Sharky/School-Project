extends Node2D
## Gameplay root. Owns the dungeon, player and camera; tracks the current room
## and performs room transitions (camera pan + player walks through the door).

signal room_entered(room: Room)

const TRANSITION_TIME := 0.5

var rooms: Array[Room] = []
var current_room: Room
var transitioning: bool = false

@onready var player: Player = $World/Player
@onready var camera: GameCamera = $Camera
@onready var dungeon: Node2D = $World/Dungeon


func _ready() -> void:
	GameState.reset_run()
	for node in get_tree().get_nodes_in_group("rooms"):
		rooms.append(node as Room)
	var start := dungeon.find_child("PlayerStart", true, false) as Marker2D
	if start:
		player.global_position = start.global_position
	current_room = room_at(player.global_position)
	assert(current_room != null, "player must start inside a room")
	camera.bounds = current_room.get_world_rect()
	camera.snap_to_target()
	current_room.set_active(true)
	room_entered.emit.call_deferred(current_room)


func room_at(world_pos: Vector2) -> Room:
	for r in rooms:
		if r.contains_point(world_pos):
			return r
	return null


func _physics_process(_delta: float) -> void:
	if transitioning or player.is_dead():
		return
	if current_room.contains_point(player.global_position):
		return
	var next := room_at(player.global_position)
	if next != null:
		_transition_to(next)


func _transition_to(next: Room) -> void:
	transitioning = true
	var dir := Enemy.to_cardinal(next.get_world_rect().get_center() - current_room.get_world_rect().get_center())
	# Walk in the direction actually travelled when crossing a shared edge.
	if player.velocity.length() > 5.0:
		dir = Enemy.to_cardinal(player.velocity)
	current_room.set_active(false)
	player.controls_enabled = false
	player.auto_walk(dir, TRANSITION_TIME)
	await camera.pan_to_bounds(next.get_world_rect(), TRANSITION_TIME)
	current_room = next
	current_room.set_active(true)
	if not player.is_dead():
		player.controls_enabled = true
	transitioning = false
	room_entered.emit(current_room)
