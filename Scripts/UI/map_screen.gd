class_name MapScreen
extends CanvasLayer
## Full-screen dungeon map (M / Tab / Back). Pauses the game and shows the
## rooms the knight has entered, drawn from their own tiles, with symbols for
## doors, shrines, chests, levers, the exit and the boss, a blinking marker
## for the knight, the current objective and a legend (handbook 49 and 53:
## symbols differ in shape, not only in colour).
## Created by Main; reads the level directly, so it is never out of date.

const ICONS := preload("res://Assets/Sprites/UI/map_icons.png")
const ICON_SIZE := 11
const ICON_ORDER := ["player", "shrine", "door_iron", "door_gold", "door_open", "gate", "chest",
		"exit", "boss", "lever", "key", "secret"]
const LEGEND := [["shrine", "Shrine (pray to save)"], ["door_iron", "Iron door"],
		["door_gold", "Gold door"], ["gate", "Gate / portcullis"], ["door_open", "Open door"],
		["chest", "Closed chest"], ["lever", "Lever"], ["key", "Key on the floor"],
		["exit", "Exit stair"], ["boss", "Boss"], ["secret", "Secret found"]]
## Map pixels per tile.
const SCALE := 3
const TILE := 16

const COL_FLOOR := Color("4a4357")
const COL_FLOOR_HERE := Color("655d72")
const COL_WALL := Color("aaa3b4")
const COL_WALL_HERE := Color("d6d0dc")
const COL_WATER := Color("2f6b74")
const COL_LOW := Color("342e40")
const COL_FRAME := Color("16121f")

var main: Node = null
var is_open: bool = false
## What the last open drew (for tests): room ids and symbol names.
var drawn_rooms: Array[String] = []
var drawn_symbols: Array[String] = []

var _time: float = 0.0
var _origin := Vector2i.ZERO          # top-left cell of the whole dungeon
var _texture: ImageTexture
var _symbols: Array = []              # [icon name, map position]
var _icon_regions: Dictionary = {}

var root: Control
var map_view: Control
var title_label: Label
var objective_label: Label
var progress_label: Label


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in ICON_ORDER.size():
		_icon_regions[ICON_ORDER[i]] = Rect2(i * ICON_SIZE, 0, ICON_SIZE, ICON_SIZE)
	_build()
	root.visible = false


func _build() -> void:
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.05, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var frame := PanelContainer.new()
	frame.name = "MapFrame"
	frame.position = Vector2(14, 22)
	root.add_child(frame)
	map_view = Control.new()
	map_view.name = "MapView"
	map_view.custom_minimum_size = Vector2(104 * SCALE, 96 * SCALE)
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_view.draw.connect(_draw_map)
	frame.add_child(map_view)

	title_label = Label.new()
	title_label.theme_type_variation = &"GoldLabel"
	title_label.position = Vector2(18, 6)
	root.add_child(title_label)

	var side := VBoxContainer.new()
	side.name = "Side"
	side.position = Vector2(362, 22)
	side.custom_minimum_size = Vector2(262, 0)
	side.add_theme_constant_override("separation", 4)
	root.add_child(side)
	var obj_title := Label.new()
	obj_title.text = "OBJECTIVE"
	obj_title.theme_type_variation = &"GoldLabel"
	side.add_child(obj_title)
	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(262, 0)
	side.add_child(objective_label)
	progress_label = Label.new()
	progress_label.theme_type_variation = &"DimLabel"
	side.add_child(progress_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	side.add_child(gap)
	var legend_title := Label.new()
	legend_title.text = "LEGEND"
	legend_title.theme_type_variation = &"GoldLabel"
	side.add_child(legend_title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 2)
	side.add_child(grid)
	var you := [["player", "You"]]
	for entry in you + LEGEND:
		var icon := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = ICONS
		atlas.region = _icon_regions[entry[0]]
		icon.texture = atlas
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		grid.add_child(icon)
		var label := Label.new()
		label.text = entry[1]
		grid.add_child(label)
	var hint := Label.new()
	hint.name = "Hint"
	hint.theme_type_variation = &"DimLabel"
	hint.position = Vector2(362, 338)
	root.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	if is_open:
		if event.is_action_pressed("map") or event.is_action_pressed("pause") \
				or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close()
		return
	if event.is_action_pressed("map") and can_open():
		get_viewport().set_input_as_handled()
		open()


func can_open() -> bool:
	if main == null or get_tree().paused or SceneFader.is_busy():
		return false
	return not main.finished and not main.transitioning and not main.player.is_dead()


func open() -> void:
	if is_open:
		return
	is_open = true
	get_tree().paused = true
	_rebuild()
	root.visible = true
	_time = 0.0
	AudioManager.set_music_muffled(true)
	AudioManager.play_sfx("map_open")


func close() -> void:
	if not is_open:
		return
	is_open = false
	root.visible = false
	get_tree().paused = false
	AudioManager.set_music_muffled(false)
	AudioManager.play_sfx("ui_back")


func _process(delta: float) -> void:
	if is_open:
		_time += delta
		map_view.queue_redraw()


# ------------------------------------------------------------------ building
func _rebuild() -> void:
	var rooms: Array = main.rooms
	var area := Rect2i()
	for r in rooms:
		var rr := Rect2i(Vector2i(r.global_position / TILE), r.size_in_tiles)
		area = rr if area.size == Vector2i.ZERO else area.merge(rr)
	_origin = area.position
	map_view.custom_minimum_size = Vector2(area.size * SCALE)
	var img := Image.create(area.size.x * SCALE, area.size.y * SCALE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	drawn_rooms.clear()
	var explored := 0
	for r in rooms:
		if not GameState.is_visited(r.room_id):
			continue
		explored += 1
		drawn_rooms.append(r.room_id)
		_paint_room(img, r, r == main.current_room)
	_texture = ImageTexture.create_from_image(img)
	_collect_symbols()
	var here: String = main.current_room.display_name if main.current_room else ""
	title_label.text = "MAP  -  " + here
	objective_label.text = Objective.current(get_tree())
	progress_label.text = "Rooms explored: %d / %d" % [explored, rooms.size()]
	(root.get_node("Hint") as Label).text = "[%s] or Esc to close" % Settings.prompt_text("map")


func _paint_room(img: Image, room: Room, here: bool) -> void:
	var base := Vector2i(room.global_position / TILE) - _origin
	var floor_layer: TileMapLayer = room.get_node("Floor")
	var hidden := hidden_cells(room)
	var floor_cells := {}
	for c in floor_layer.get_used_cells():
		if hidden.has(c):
			continue
		floor_cells[c] = true
		_fill(img, base + c, COL_FLOOR_HERE if here else COL_FLOOR)
	var structures := room.structures
	if structures:
		for c in structures.get_used_cells():
			if hidden.has(c):
				continue
			_fill(img, base + c, COL_WATER if _is_water(structures, c) else COL_LOW)
	# walls only where they touch the floor: crisp outlines, no solid blocks
	var wall_cells := room.walls.get_used_cells()
	for c in hidden:
		if hidden[c] == "wall":
			wall_cells.append(c)
	for c in wall_cells:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			if floor_cells.has(c + d):
				_fill(img, base + c, COL_WALL_HERE if here else COL_WALL)
				break


## Floor behind a cracked wall that is still standing: kept off the map, so
## the map never gives a secret away. Found by flooding the floor from each
## side of the wall; the small, closed-off side is the secret. The wall's own
## cells map to "wall" (drawn like the walls around them).
static func hidden_cells(room: Room) -> Dictionary:
	var out := {}
	var floor_layer: TileMapLayer = room.get_node("Floor")
	for node in room.entities.get_children():
		var wall := node as CrackedWall
		if wall == null or wall.is_broken:
			continue
		var blocked := {}
		for c in room.solid_cells_of(wall):
			blocked[c] = true
			out[c] = "wall"
		for c in blocked:
			for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				var start: Vector2i = c + d
				if blocked.has(start) or floor_layer.get_cell_source_id(start) == -1 or out.has(start):
					continue
				var area := _flood(room, floor_layer, start, blocked, 400)
				if area.size() < 400:
					out.merge(area, false)
	return out


static func _flood(room: Room, floor_layer: TileMapLayer, start: Vector2i, blocked: Dictionary, limit: int) -> Dictionary:
	var seen := {start: "floor"}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty() and seen.size() < limit:
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var n: Vector2i = c + d
			if seen.has(n) or blocked.has(n) or floor_layer.get_cell_source_id(n) == -1:
				continue
			if room.walls.get_cell_source_id(n) != -1:
				continue
			seen[n] = "floor"
			stack.append(n)
	return seen


static func _is_water(layer: TileMapLayer, cell: Vector2i) -> bool:
	# water is the only animated tile on the Structures layer
	var src := layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
	return src != null and src.get_tile_animation_frames_count(layer.get_cell_atlas_coords(cell)) > 1


func _fill(img: Image, cell: Vector2i, color: Color) -> void:
	img.fill_rect(Rect2i(cell * SCALE, Vector2i(SCALE, SCALE)), color)


func _collect_symbols() -> void:
	_symbols.clear()
	drawn_symbols.clear()
	for r in main.rooms:
		if not GameState.is_visited(r.room_id):
			continue
		var hidden := hidden_cells(r)
		for node in r.entities.get_children():
			var icon := _icon_for(node)
			if icon != "" and not hidden.has(r.world_to_cell((node as Node2D).global_position + Vector2(0, -2))):
				_symbols.append([icon, _to_map(node.global_position + _icon_nudge(node))])
				drawn_symbols.append(icon)


func _icon_for(node: Node) -> String:
	if node is Shrine:
		return "shrine"
	if node is Door:
		var d := node as Door
		if d.is_open:
			return "door_open"
		match d.door_type:
			"iron":
				return "door_iron"
			"gold":
				return "door_gold"
		return "gate"
	if node is Chest:
		return "" if (node as Chest).is_open else "chest"
	if node is ExitStairs:
		return "exit"
	if node is BoneWarden:
		return "" if (node as Enemy).is_dead else "boss"
	if node is Lever:
		return "" if (node as Lever).is_pulled else "lever"
	if node is CrackedWall:
		return "secret" if (node as CrackedWall).is_broken else ""
	if node is Pickup:
		var p := node as Pickup
		return "key" if p.kind == Pickup.Kind.KEY and not p.is_collected and not p.is_hidden() else ""
	return ""


## Doors and the exit sit at the foot of a 2-tile opening: centre the symbol on it.
func _icon_nudge(node: Node) -> Vector2:
	if node is Door or node is ExitStairs or node is CrackedWall:
		return Vector2(0, -TILE)
	if node is Shrine:
		return Vector2(0, -8)
	return Vector2.ZERO


func _to_map(world_pos: Vector2) -> Vector2:
	return (world_pos / TILE - Vector2(_origin)) * SCALE


# ------------------------------------------------------------------- drawing
func _draw_map() -> void:
	if _texture == null:
		return
	map_view.draw_texture(_texture, Vector2.ZERO)
	for s in _symbols:
		_draw_icon(s[0], s[1], 0.0)
	var blink_on := Settings.reduced_flashing or fmod(_time, 0.8) < 0.55
	if blink_on and is_instance_valid(main.player):
		var facing: Vector2 = main.player.facing
		_draw_icon("player", _to_map(main.player.global_position + Vector2(0, -6)), facing.angle() + PI * 0.5)


func _draw_icon(icon: String, centre: Vector2, angle: float) -> void:
	var region: Rect2 = _icon_regions[icon]
	var half := Vector2(ICON_SIZE, ICON_SIZE) * 0.5
	map_view.draw_set_transform(centre.round(), angle)
	map_view.draw_texture_rect_region(ICONS, Rect2(-half, region.size), region)
	map_view.draw_set_transform(Vector2.ZERO, 0.0)
