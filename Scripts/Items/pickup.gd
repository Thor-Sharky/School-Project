class_name Pickup
extends Area2D
## A collectible on the floor: coin, heart, key or heart container. Collected
## by touching it. Pickups placed in a room (and keys/hearts that came out of a
## chest or a cleared room) are remembered in the save once taken.
## Freshly dropped loot "pops" out in a little arc (a fake height drawn as a
## sprite offset) and cannot be collected until it lands.

signal collected(pickup: Pickup)

enum Kind { COIN, HEART, KEY, CONTAINER }

const GRAVITY := 520.0
const BOUNCE := 0.35

@export var kind: Kind = Kind.COIN
@export var amount: int = 1
## Key pickups only: which doors it opens ("iron" or "gold").
@export var key_id: String = "iron"
## Coins slide toward a player standing this close (0 = off).
@export var magnet_radius: float = 0.0
## Hidden (and not collectable) until this world flag is set ("" = always there).
@export var reveal_flag: String = ""

## Stable id for the save ("" = not remembered).
var memory_id: String = ""

var is_collected: bool = false
var height: float = 0.0
var _vz: float = 0.0
var _velocity: Vector2 = Vector2.ZERO
var _airborne: bool = false
var _magnet_speed: float = 0.0
var _time: float = 0.0
var _room: Room

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var shadow: Sprite2D = $Shadow


func _ready() -> void:
	add_to_group("pickups")
	add_to_group("persistent")
	if memory_id == "":
		memory_id = GameState.world_id(self)
	_time = randf() * TAU
	match kind:
		Kind.COIN:
			sprite.play(&"coin")
			sprite.frame = randi() % sprite.sprite_frames.get_frame_count(&"coin")
		Kind.HEART:
			sprite.play(&"heart")
		Kind.KEY:
			sprite.play(StringName("key_" + key_id))
		Kind.CONTAINER:
			sprite.play(&"heart_container")
	_room = _find_room()
	_update_visual()
	if reveal_flag != "":
		_set_hidden(not GameState.has_flag(reveal_flag))
		GameState.flag_set.connect(_on_flag_set)


func is_hidden() -> bool:
	return not visible


func _set_hidden(hidden: bool) -> void:
	visible = not hidden
	set_deferred("monitoring", not hidden)


func _on_flag_set(flag: String) -> void:
	if flag == reveal_flag and is_hidden() and not is_collected:
		_set_hidden(false)
		FX.spawn(self, &"sparkle", global_position + Vector2(0, -8))
		pop(Vector2.ZERO, 90.0, 2.0)


## Called by Main after a save is loaded.
func apply_memory() -> void:
	if memory_id != "" and GameState.recall(memory_id) == "taken":
		is_collected = true
		queue_free()
	elif reveal_flag != "":
		_set_hidden(not GameState.has_flag(reveal_flag))


## Launches the pickup in an arc. Call before or after adding it to the tree.
func pop(horizontal: Vector2, up_speed: float = 110.0, start_height: float = 0.0) -> void:
	_velocity = horizontal
	_vz = up_speed
	height = start_height
	_airborne = true


func is_airborne() -> bool:
	return _airborne


func _physics_process(delta: float) -> void:
	_time += delta
	if is_collected or not visible:
		return
	if _airborne:
		_fly(delta)
	else:
		_magnet(delta)
		_try_collect()
	_update_visual()


func _fly(delta: float) -> void:
	_vz -= GRAVITY * delta
	height += _vz * delta
	var next := global_position + _velocity * delta
	# Bounce off walls/props, but let loot that starts inside a solid cell (a
	# chest or urn's own tile) fly out of it.
	if _is_solid(next) and not _is_solid(global_position):
		_velocity = -_velocity * 0.3
	else:
		global_position = next
	if height > 0.0:
		return
	height = 0.0
	if _vz < -60.0:
		_vz = -_vz * BOUNCE
		_velocity *= 0.5
		return
	# Settle on a whole pixel; test the cell of the *rounded* spot so loot never
	# rests a pixel inside a wall or prop.
	var rest := global_position.round()
	if _is_solid(rest):
		_hop_to_free_cell(rest)
	else:
		_vz = 0.0
		_velocity = Vector2.ZERO
		_airborne = false
		global_position = rest


func _is_solid(pos: Vector2) -> bool:
	return _room != null and _room.is_cell_solid(_room.world_to_cell(pos + Vector2(0, -2)))


## Landed on something solid: hop toward the nearest free neighbouring cell
## (south first, toward the player's side of chests).
func _hop_to_free_cell(from: Vector2) -> void:
	var cell := _room.world_to_cell(from + Vector2(0, -2))
	for d in [Vector2i.DOWN, Vector2i(-1, 1), Vector2i(1, 1), Vector2i.LEFT, Vector2i.RIGHT,
			Vector2i.UP, Vector2i(-1, -1), Vector2i(1, -1)]:
		if not _room.is_cell_solid(cell + d):
			var target := _room.global_position + Vector2((cell + d) * Room.TILE) + Vector2(8, 11)
			_velocity = (target - global_position) / 0.35
			_vz = GRAVITY * 0.35 * 0.5
			height = 0.01
			return
	_airborne = false   # boxed in: give up and stay put


func _magnet(delta: float) -> void:
	if magnet_radius <= 0.0:
		return
	var player := _get_player()
	if player == null or player.is_dead():
		_magnet_speed = 0.0
		return
	var target := player.global_position + Vector2(0, -6)
	var to := target - global_position
	if to.length() > magnet_radius:
		_magnet_speed = 0.0
		return
	_magnet_speed = minf(_magnet_speed + 600.0 * delta, 220.0)
	global_position += to.normalized() * minf(_magnet_speed * delta, to.length())


func _try_collect() -> void:
	for body in get_overlapping_bodies():
		if body is Player and not body.is_dead():
			if _can_collect(body):
				_collect(body)
			return


func _can_collect(player: Player) -> bool:
	if kind == Kind.HEART:
		return not player.health.is_full()
	return true


func _collect(player: Player) -> void:
	is_collected = true
	match kind:
		Kind.COIN:
			GameState.add_coins(amount)
			AudioManager.play_sfx("coin", 0.12)
		Kind.HEART:
			player.heal(amount)
			AudioManager.play_sfx("heart")
		Kind.KEY:
			GameState.add_key(key_id)
			AudioManager.play_sfx("key_get")
		Kind.CONTAINER:
			GameState.bonus_hearts += 1
			player.set_max_health(player.health.max_health + 1)
			AudioManager.play_sfx("heart_container")
			Events.show_message("Heart container! Your health grows by one heart.")
	GameState.remember(memory_id, "taken")
	FX.spawn(self, &"sparkle", global_position + Vector2(0, -6 - height))
	collected.emit(self)
	queue_free()


func _update_visual() -> void:
	var bob := 0.0
	if not _airborne and kind != Kind.COIN:
		bob = round(sin(_time * 3.0))
	sprite.offset = Vector2(0, -8 - round(height) + bob)
	shadow.modulate.a = clampf(0.5 - height / 80.0, 0.15, 0.5)


func _get_player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _find_room() -> Room:
	var n := get_parent()
	while n:
		if n is Room:
			return n
		n = n.get_parent()
	return null
