class_name Loot
extends RefCounted
## Spawns collectibles (coins, hearts, keys) into the world, with a pop-out arc.
## Pickups go into the Entities node of the room that contains them, so they
## y-sort with everything else; outside a room they go into the current scene.

const COIN_SCENE := "res://Scenes/Items/Coin.tscn"
const HEART_SCENE := "res://Scenes/Items/HeartPickup.tscn"
const KEY_SCENE := "res://Scenes/Items/KeyPickup.tscn"


## Spawns one pickup at `world_pos`. `velocity` and `up_speed` describe the pop arc
## (pass up_speed 0 and start_height 0 to place it on the floor directly).
static func spawn(context: Node, scene_path: String, world_pos: Vector2,
		velocity: Vector2 = Vector2.ZERO, up_speed: float = 0.0,
		start_height: float = 0.0) -> Pickup:
	var parent := container_for(context, world_pos)
	if parent == null:
		return null
	var pickup: Pickup = (load(scene_path) as PackedScene).instantiate()
	pickup.position = world_pos - (parent as Node2D).global_position if parent is Node2D else world_pos
	if up_speed > 0.0 or start_height > 0.0:
		pickup.pop(velocity, up_speed, start_height)
	# Deferred: loot is often spawned from inside physics callbacks (hits, deaths).
	parent.add_child.call_deferred(pickup)
	return pickup


static func spawn_key(context: Node, key_id: String, world_pos: Vector2,
		velocity: Vector2 = Vector2.ZERO, up_speed: float = 0.0,
		start_height: float = 0.0) -> Pickup:
	var parent := container_for(context, world_pos)
	if parent == null:
		return null
	var pickup: Pickup = (load(KEY_SCENE) as PackedScene).instantiate()
	pickup.key_id = key_id
	pickup.position = world_pos - (parent as Node2D).global_position if parent is Node2D else world_pos
	if up_speed > 0.0 or start_height > 0.0:
		pickup.pop(velocity, up_speed, start_height)
	parent.add_child.call_deferred(pickup)
	return pickup


## Bursts `count` coins out of `world_pos` in a fan. `bias` tilts the fan
## (e.g. Vector2.DOWN for a chest that opens toward the player).
static func burst_coins(context: Node, world_pos: Vector2, count: int,
		bias: Vector2 = Vector2.ZERO) -> Array[Pickup]:
	var out: Array[Pickup] = []
	for i in count:
		var angle := randf() * TAU
		var dir := Vector2.from_angle(angle) + bias
		var speed := randf_range(22.0, 48.0) + 4.0 * minf(count, 10)
		var p := spawn(context, COIN_SCENE, world_pos, dir.normalized() * speed,
				randf_range(90.0, 140.0))
		if p:
			out.append(p)
	return out


## Random enemy/urn drop: maybe some coins, maybe a heart.
static func drop_random(context: Node, world_pos: Vector2, coin_chance: float,
		coin_min: int, coin_max: int, heart_chance: float) -> Array[Pickup]:
	var out: Array[Pickup] = []
	if coin_max > 0 and randf() < coin_chance:
		out.append_array(burst_coins(context, world_pos, randi_range(coin_min, coin_max)))
	if randf() < heart_chance:
		var dir := Vector2.from_angle(randf() * TAU)
		var p := spawn(context, HEART_SCENE, world_pos, dir * 26.0, 110.0)
		if p:
			out.append(p)
	return out


## The Entities node of the room containing `world_pos` (or of `context`'s own
## room), falling back to the current scene.
static func container_for(context: Node, world_pos: Vector2) -> Node:
	if context == null or not context.is_inside_tree():
		return null
	var n := context
	while n:
		if n is Room:
			return (n as Room).entities
		n = n.get_parent()
	for room in context.get_tree().get_nodes_in_group("rooms"):
		if (room as Room).contains_point(world_pos):
			return (room as Room).entities
	return context.get_tree().current_scene
