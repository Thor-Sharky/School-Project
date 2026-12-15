class_name OcclusionFader
extends Node
## Keeps actors visible behind scenery (handbook 25.2 and 40): while the
## knight or an enemy stands behind a tall prop (column, statue, shrine,
## rack...) or under a lintel or arch drawn over the actors, that prop or
## overhead span fades to see-through, and comes back when they leave.
## Created by Main; only the current room is checked.

const OVERHEAD_SCRIPT := preload("res://Scripts/Environment/overhead_layer.gd")
const FADED_ALPHA := 0.4
const FADE_SPEED := 5.0          # alpha per second
## Sprites at least this tall can hide an actor.
const MIN_HEIGHT := 28.0
const TILE := 16

var main: Node = null
## room -> Array of {node, sprite}
var _props: Dictionary = {}
## room -> Array of {layer, cells, rect, sort_y}
var _overhead: Dictionary = {}


func setup(main_node: Node) -> void:
	main = main_node
	for room in main.rooms:
		_props[room] = _collect_props(room)
		_overhead[room] = _collect_overhead(room)


func _collect_props(room: Room) -> Array:
	var out := []
	for child in room.entities.get_children():
		if child is Enemy or child is Door or child is ExitStairs or child is CrackedWall \
				or child is ArenaSeal or child is Chest or child is Pickup:
			continue
		if str(child.name).begins_with("Bars"):
			continue    # bars are see-through already
		var sprite := child.get_node_or_null("Sprite") as Node2D
		if sprite == null or not (sprite is Sprite2D or sprite is AnimatedSprite2D):
			continue
		if _local_rect(sprite).size.y >= MIN_HEIGHT:
			out.append({"node": child, "sprite": sprite})
	return out


func _collect_overhead(room: Room) -> Array:
	var layer := room.get_node_or_null("Overhead") as TileMapLayer
	if layer == null or layer.get_used_cells().is_empty():
		return []
	layer.set_script(OVERHEAD_SCRIPT)
	layer = room.get_node("Overhead") as TileMapLayer
	# group touching cells: one lintel or arch fades as a whole
	var left := {}
	for c in layer.get_used_cells():
		left[c] = true
	var groups := []
	while not left.is_empty():
		var start: Vector2i = left.keys()[0]
		var stack: Array[Vector2i] = [start]
		left.erase(start)
		var cells: Array[Vector2i] = []
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			cells.append(c)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if left.has(c + d):
					left.erase(c + d)
					stack.append(c + d)
		var rect := Rect2()
		var sort_y := -INF
		for c in cells:
			var r := Rect2(layer.to_global(layer.map_to_local(c)) - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE))
			rect = r if rect.size == Vector2.ZERO else rect.merge(r)
			var data := layer.get_cell_tile_data(c)
			sort_y = maxf(sort_y, layer.to_global(layer.map_to_local(c)).y + (data.y_sort_origin if data else 0))
		groups.append({"layer": layer, "cells": cells, "rect": rect, "sort_y": sort_y, "alpha": 1.0})
	return groups


## Sprite bounds in its parent's space (offset and centring included).
static func _local_rect(sprite: Node2D) -> Rect2:
	var size := Vector2.ZERO
	var centered := true
	var offset := Vector2.ZERO
	if sprite is Sprite2D:
		var s := sprite as Sprite2D
		if s.texture:
			size = s.texture.get_size() / Vector2(s.hframes, s.vframes)
		centered = s.centered
		offset = s.offset
	elif sprite is AnimatedSprite2D:
		var a := sprite as AnimatedSprite2D
		if a.sprite_frames and a.sprite_frames.has_animation(a.animation):
			var tex := a.sprite_frames.get_frame_texture(a.animation, a.frame)
			if tex:
				size = tex.get_size()
		centered = a.centered
		offset = a.offset
	var pos := offset - (size * 0.5 if centered else Vector2.ZERO)
	return Rect2(sprite.position + pos, size)


## Body box of an actor standing at `pos` (feet at the bottom).
static func actor_rect(pos: Vector2) -> Rect2:
	return Rect2(pos + Vector2(-6, -22), Vector2(12, 22))


func _actors() -> Array[Node2D]:
	var out: Array[Node2D] = []
	if is_instance_valid(main.player) and not main.player.is_dead():
		out.append(main.player)
	for child in main.current_room.entities.get_children():
		if child is Enemy and not (child as Enemy).is_dead:
			out.append(child)
	return out


func _physics_process(delta: float) -> void:
	if main == null or main.current_room == null:
		return
	var room: Room = main.current_room
	var actors := _actors()
	var step := FADE_SPEED * delta
	for entry in _props.get(room, []):
		var node: Node2D = entry["node"]
		if not is_instance_valid(node):
			continue
		var sprite: Node2D = entry["sprite"]
		var target := FADED_ALPHA if _hides_actor(node, sprite, actors) else 1.0
		sprite.modulate.a = move_toward(sprite.modulate.a, target, step)
	for group in _overhead.get(room, []):
		var target := FADED_ALPHA if _overhead_hides_actor(group, actors) else 1.0
		var alpha: float = group["alpha"]
		if is_equal_approx(alpha, target):
			continue
		alpha = move_toward(alpha, target, step)
		group["alpha"] = alpha
		var layer: TileMapLayer = group["layer"]
		var faded: Dictionary = layer.get("cell_alpha")
		for c in group["cells"]:
			if alpha >= 1.0:
				faded.erase(c)
			else:
				faded[c] = alpha
		layer.notify_runtime_tile_data_update()


static func _hides_actor(node: Node2D, sprite: Node2D, actors: Array[Node2D]) -> bool:
	var local := _local_rect(sprite)
	var rect := Rect2(node.global_position + local.position, local.size).grow(-2.0)
	for a in actors:
		if a == node:
			continue
		# behind = standing further up the screen than the prop's base
		if a.global_position.y < node.global_position.y - 1.0 and rect.intersects(actor_rect(a.global_position)):
			return true
	return false


static func _overhead_hides_actor(group: Dictionary, actors: Array[Node2D]) -> bool:
	var rect: Rect2 = group["rect"]
	for a in actors:
		if a.global_position.y < float(group["sort_y"]) and rect.intersects(actor_rect(a.global_position)):
			return true
	return false


## Alpha of a prop's sprite or an overhead span (for tests).
func overhead_alpha(room: Room, index: int) -> float:
	return _overhead[room][index]["alpha"]


func overhead_groups(room: Room) -> Array:
	return _overhead.get(room, [])


func props_of(room: Room) -> Array:
	return _props.get(room, [])
