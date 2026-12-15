extends Node2D
## Gameplay root. Owns the dungeon, player and camera; tracks the current room
## and performs room transitions (camera pan + player walks through the door).
## v2: starts a new run, or restores the one in `SaveGame.pending` (Continue,
## "Rise at the shrine"): the world's memory is applied to every persistent
## object and the knight stands up at the last shrine used.

signal room_entered(room: Room)
signal game_finished(won: bool)

const TRANSITION_TIME := 0.5
const GAME_OVER_SCENE := "res://Scenes/UI/GameOver.tscn"
const VICTORY_SCENE := "res://Scenes/UI/Victory.tscn"

## When false the end screens are not loaded (used by automated tests).
@export var auto_advance: bool = true

var rooms: Array[Room] = []
var current_room: Room
var transitioning: bool = false
var finished: bool = false

@onready var player: Player = $World/Player
@onready var camera: GameCamera = $Camera
@onready var dungeon: Node2D = $World/Dungeon
@onready var hud: HUD = $HUD
@onready var pause_menu: PauseMenu = $PauseMenu


## Hearts the knight starts with (heart containers add to it).
var base_hearts: int = 5
var restored: bool = false


func _ready() -> void:
	var save := SaveGame.pending
	SaveGame.pending = {}
	restored = not save.is_empty()
	if restored:
		GameState.from_dict(save)
	else:
		GameState.reset_run()
	for node in get_tree().get_nodes_in_group("rooms"):
		rooms.append(node as Room)
	var start := dungeon.find_child("PlayerStart", true, false) as Marker2D
	if start:
		player.global_position = start.global_position
	base_hearts = player.health.max_health
	_apply_world_memory()
	if GameState.bonus_hearts > 0:
		player.set_max_health(base_hearts + GameState.bonus_hearts)
	if restored:
		var shrine := find_shrine(GameState.shrine_id)
		if shrine:
			player.global_position = shrine.spawn_point()
	current_room = room_at(player.global_position)
	assert(current_room != null, "player must start inside a room")
	camera.bounds = current_room.get_world_rect()
	camera.snap_to_target()
	current_room.set_active(true)
	room_entered.emit.call_deferred(current_room)
	player.died.connect(_on_player_died)
	GameState.victory_reached.connect(_on_victory)
	hud.setup(self, player)
	pause_menu.can_pause = func() -> bool: return not finished and not player.is_dead()
	# The sword is aimed with the keyboard, so the menu cursor is hidden in play.
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	AudioManager.play_music("dungeon")


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Applies the world's memory (from a loaded save) to the level: opened doors
## and chests, dead enemies, taken pickups, broken walls, lit shrines, flags.
func _apply_world_memory() -> void:
	get_tree().call_group("persistent", "apply_memory")
	for r in rooms:
		r.refresh_after_load()


func find_shrine(id: String) -> Shrine:
	if id == "":
		return null
	for node in get_tree().get_nodes_in_group("shrines"):
		if (node as Shrine).memory_id == id:
			return node
	return null


func room_at(world_pos: Vector2) -> Room:
	for r in rooms:
		if r.contains_point(world_pos):
			return r
	return null


func _physics_process(_delta: float) -> void:
	if transitioning or finished or player.is_dead():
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


# ------------------------------------------------------------------ run end
func _on_player_died() -> void:
	if finished:
		return
	finished = true
	GameState.run_active = false
	GameState.deaths += 1
	_record_death_in_save()
	AudioManager.stop_music(0.8)
	game_finished.emit(false)
	get_tree().create_timer(0.9, false).timeout.connect(_go_to.bind(GAME_OVER_SCENE))


## The death counter survives rising at the shrine (the rest of the run
## returns to the saved state).
func _record_death_in_save() -> void:
	if not GameState.run_saved:
		return
	var data := SaveGame.read()
	if not data.is_empty():
		data["deaths"] = GameState.deaths
		SaveGame.write(data)


func _on_victory() -> void:
	if finished:
		return
	finished = true
	current_room.set_active(false)
	player.controls_enabled = false
	player.auto_walk(Vector2.UP, 1.5, 0.45)
	AudioManager.stop_music(0.6)
	AudioManager.play_sfx("victory")
	game_finished.emit(true)
	get_tree().create_timer(1.2, false).timeout.connect(_go_to.bind(VICTORY_SCENE))


func _go_to(path: String) -> void:
	if not auto_advance or not is_inside_tree():
		return
	if ResourceLoader.exists(path):
		SceneFader.change_scene(path)
	else:
		push_warning("End screen not built yet: " + path)
