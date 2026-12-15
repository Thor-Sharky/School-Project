class_name DebugOverlay
extends Node2D
## F3 debug view (handbook 25 and 57): draws, over the current room,
##  * solid cells of the pathfinding grid (walls, water, props),
##  * every collision shape, coloured by what it is: bodies (cyan), hitboxes
##    (red, faint while inactive), hurtboxes (green), interaction areas (yellow),
##  * ground anchors (the point each actor is sorted and placed by),
##  * each enemy's AI state and health, and the path it is following,
##  * a panel with FPS, the room, the knight's cell and state.
## Created by Main; costs nothing while hidden.

const FONT := preload("res://Assets/Fonts/dungeonbound_font.fnt")
const TILE := 16
const COL_SOLID := Color(1.0, 0.25, 0.3, 0.16)
const COL_BODY := Color(0.35, 0.9, 1.0, 0.9)
const COL_HITBOX := Color(1.0, 0.2, 0.2, 1.0)
const COL_HITBOX_OFF := Color(1.0, 0.2, 0.2, 0.25)
const COL_HURTBOX := Color(0.35, 1.0, 0.4, 0.9)
const COL_INTERACT := Color(1.0, 0.85, 0.2, 0.9)
const COL_AREA := Color(0.75, 0.5, 1.0, 0.7)
const COL_PATH := Color(1.0, 0.6, 0.15, 0.9)
const COL_ANCHOR := Color(1.0, 1.0, 1.0, 1.0)

var main: Node = null
var info: Label
var _layer: CanvasLayer
## Shapes drawn in the last frame (for tests).
var shapes_drawn: int = 0
var states_drawn: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_as_relative = false
	z_index = 200
	visible = false
	_layer = CanvasLayer.new()
	_layer.layer = 30
	_layer.visible = false
	add_child(_layer)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"HudPanel"
	panel.position = Vector2(470, 6)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(panel)
	info = Label.new()
	panel.add_child(info)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		get_viewport().set_input_as_handled()
		set_shown(not visible)


func set_shown(on: bool) -> void:
	visible = on
	_layer.visible = on
	queue_redraw()


func _process(_delta: float) -> void:
	if not visible or main == null:
		return
	queue_redraw()
	_update_info()


func _update_info() -> void:
	var p: Player = main.player
	var room: Room = main.current_room
	var lines := PackedStringArray()
	lines.append("FPS %d" % Engine.get_frames_per_second())
	if room:
		lines.append(room.display_name)
		lines.append("Cell %s" % str(room.world_to_cell(p.global_position)))
		lines.append("Enemies %d" % room.get_alive_enemy_count())
	lines.append("Knight: %s" % str(Player.State.keys()[p.state]).to_lower())
	lines.append("F3 hides this view")
	info.text = "\n".join(lines)


func _draw() -> void:
	shapes_drawn = 0
	states_drawn.clear()
	if main == null or main.current_room == null:
		return
	var room: Room = main.current_room
	var view := _view_rect()
	_draw_solid_cells(room, view)
	var nodes: Array[Node] = room.entities.find_children("*", "CollisionShape2D", true, false)
	nodes.append_array(main.player.find_children("*", "CollisionShape2D", true, false))
	for n in nodes:
		var cs := n as CollisionShape2D
		if cs.shape == null or not view.grow(64).has_point(cs.global_position):
			continue
		_draw_shape(cs)
	_draw_anchor(main.player)
	for child in room.entities.get_children():
		if child is Enemy:
			_draw_enemy(child as Enemy, room)
		elif child is Node2D:
			_draw_anchor(child as Node2D)


func _view_rect() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	var size := get_viewport_rect().size
	if cam == null:
		return Rect2(Vector2.ZERO, size)
	return Rect2(cam.get_screen_center_position() - size * 0.5, size)


func _draw_solid_cells(room: Room, view: Rect2) -> void:
	var a := room.world_to_cell(view.position)
	var b := room.world_to_cell(view.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var cell := Vector2i(x, y)
			if x < 0 or y < 0 or x >= room.size_in_tiles.x or y >= room.size_in_tiles.y:
				continue
			if room.is_cell_solid(cell):
				var r := Rect2(room.global_position + Vector2(cell * TILE), Vector2(TILE, TILE))
				draw_rect(r, COL_SOLID, true)
				draw_rect(r.grow(-0.5), Color(COL_SOLID, 0.35), false, 1.0)


func _shape_colour(cs: CollisionShape2D) -> Color:
	var owner_node := cs.get_parent()
	if owner_node is Hitbox:
		return COL_HITBOX if (owner_node as Hitbox).active and not cs.disabled else COL_HITBOX_OFF
	if owner_node is Hurtbox:
		return COL_HURTBOX
	if owner_node is Interactable:
		return COL_INTERACT
	if owner_node is Area2D:
		return COL_AREA
	return COL_BODY


func _draw_shape(cs: CollisionShape2D) -> void:
	var colour := _shape_colour(cs)
	if cs.disabled and not cs.get_parent() is Hitbox:
		colour.a *= 0.3
	draw_set_transform_matrix(cs.global_transform)
	var shape := cs.shape
	if shape is CircleShape2D:
		draw_arc(Vector2.ZERO, (shape as CircleShape2D).radius, 0.0, TAU, 24, colour, 1.0)
	elif shape is CapsuleShape2D:
		var cap := shape as CapsuleShape2D
		var half := maxf(cap.height * 0.5 - cap.radius, 0.0)
		draw_arc(Vector2(0, -half), cap.radius, PI, TAU, 12, colour, 1.0)
		draw_arc(Vector2(0, half), cap.radius, 0.0, PI, 12, colour, 1.0)
		draw_line(Vector2(-cap.radius, -half), Vector2(-cap.radius, half), colour, 1.0)
		draw_line(Vector2(cap.radius, -half), Vector2(cap.radius, half), colour, 1.0)
	else:
		draw_rect(shape.get_rect(), colour, false, 1.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	shapes_drawn += 1


## A small cross on the point an actor or prop is placed and depth-sorted by.
func _draw_anchor(node: Node2D) -> void:
	var p := node.global_position.round()
	draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), COL_ANCHOR, 1.0)
	draw_line(p + Vector2(0, -3), p + Vector2(0, 3), COL_ANCHOR, 1.0)


func _draw_enemy(e: Enemy, room: Room) -> void:
	_draw_anchor(e)
	if e.is_dead:
		return
	var state := e.state_name()
	states_drawn.append(state)
	var text := "%s %d/%d" % [state, e.health.current, e.health.max_health]
	var head := e.global_position + Vector2(0, -float(e.head_height) - 10.0)
	draw_string_outline(FONT, head + Vector2(-40, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, 3, Color(0, 0, 0, 0.9))
	draw_string(FONT, head + Vector2(-40, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(1, 0.95, 0.8))
	if Engine.get_physics_frames() - e.debug_move_frame < 6:
		var path := room.debug_path(e.global_position, e.debug_move_target)
		if path.size() >= 2:
			draw_polyline(path, COL_PATH, 1.0)
			draw_circle(path[path.size() - 1], 2.0, COL_PATH)
