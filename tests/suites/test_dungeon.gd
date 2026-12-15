extends "res://tests/test_case.gd"
## Stage 5: rooms, tile collision, transitions, camera bounds, pathfinding,
## enemy activation, room-clear events and level connectivity.

var main: Node
var player: Player


func run() -> void:
	_test_layout_connectivity()
	main = await load_scene("res://Main.tscn")
	player = main.player
	await _test_setup()
	await _test_wall_collision()
	await _test_transition_east()
	_test_pathfinding()
	await _test_structures()
	_test_architecture_layers()
	await _test_room_cleared()
	await unload_scene(main)
	_test_no_generated_names()
	await _test_reload_after_runtime_spawns()


func _room(id: String) -> Room:
	for r in main.rooms:
		if r.room_id == id:
			return r
	return null


func _test_setup() -> void:
	check_eq(main.rooms.size(), 5, "dungeon has 5 rooms")
	var start := _room("Room01_Start")
	check(main.current_room == start, "game starts in the start room")
	check(start.contains_point(player.global_position), "player spawns inside the start room")
	check_eq(main.camera.bounds, start.get_world_rect(), "camera bounded to the start room")
	var walls: TileMapLayer = start.get_node("Walls")
	check(walls.collision_enabled, "wall layer has collision enabled")
	check_eq(walls.tile_set.get_physics_layer_collision_layer(0), 1, "wall tiles on physics layer 1 (world)")
	check(walls.get_used_cells().size() > 100, "walls painted")
	check((start.get_node("Floor") as TileMapLayer).get_used_cells().size() > 400, "floor painted")
	var slime_room := _room("Room02_SlimeCavern")
	var enemies := slime_room.get_node("Entities").get_children().filter(func(n: Node) -> bool: return n is Enemy)
	check_eq(enemies.size(), 7, "flooded cistern has 7 enemies (3 slimes, 2 crimson, 2 bats)")
	check_eq(enemies.filter(func(e: Enemy) -> bool: return e is Bat).size(), 2, "two bats hunt over the channel")
	check(enemies.all(func(e: Enemy) -> bool: return not e.active), "enemies in other rooms are inactive")
	check(enemies.all(func(e: Enemy) -> bool: return e.navigator == slime_room), "enemies use their room for pathfinding")
	var lights := main.find_children("*", "PointLight2D", true, false)
	check(lights.size() >= 20, "torches/braziers provide lights (%d)" % lights.size())
	check(main.get_node("Ambient") is CanvasModulate, "CanvasModulate darkens the dungeon")


## First wall cell of `room` from `cell` going in direction `d` (room-local).
func _wall_from(room: Room, cell: Vector2i, d: Vector2i) -> Vector2i:
	var walls: TileMapLayer = room.get_node("Walls")
	var c := cell
	while walls.get_cell_source_id(c) == -1:
		c += d
	return c


func _test_wall_collision() -> void:
	var start := _room("Room01_Start")
	var origin := start.global_position
	var spawn: Vector2 = start.get_node("PlayerStart").position
	var cell := Vector2i(spawn / 16.0)
	# walk up inside the prison cell until the cell's back wall stops us
	var wall_y := (_wall_from(start, cell, Vector2i.UP).y + 1) * 16.0
	player.global_position = origin + spawn
	await wait_physics(2)
	press("move_up")
	await wait_physics(60)
	release_all()
	var local_y := player.global_position.y - origin.y
	check(local_y >= wall_y + 5.9 and local_y < wall_y + 8.0,
			"wall face blocks the player (local y=%.1f, wall ends at %.0f)" % [local_y, wall_y])
	var wall_x := (_wall_from(start, cell, Vector2i.LEFT).x + 1) * 16.0
	player.global_position = origin + spawn
	await wait_physics(2)
	press("move_left")
	await wait_physics(60)
	release_all()
	var local_x := player.global_position.x - origin.x
	check(local_x >= wall_x + 4.9 and local_x < wall_x + 7.0,
			"side wall blocks the player (local x=%.1f, wall ends at %.0f)" % [local_x, wall_x])


func _test_transition_east() -> void:
	var start := _room("Room01_Start")
	var cavern := _room("Room02_SlimeCavern")
	# the fortified corridor from the guard room runs east into the cistern
	player.global_position = start.global_position + Vector2(45 * 16 + 8, 21 * 16 + 14)
	await wait_physics(2)
	var entered := []
	main.room_entered.connect(func(r: Room) -> void: entered.append(r))
	press("move_right")
	await wait_seconds(1.6)
	release_all()
	await wait_seconds(0.4)
	check(main.current_room == cavern, "walking down the corridor enters the flooded cistern")
	check(entered.has(cavern), "room_entered signal emitted")
	check_eq(main.camera.bounds, cavern.get_world_rect(), "camera re-bounded to the new room")
	check(not main.transitioning and player.controls_enabled, "controls restored after the transition")
	check(cavern.get_node("Entities").get_children().filter(func(n: Node) -> bool: return n is Enemy).all(
		func(e: Enemy) -> bool: return e.active), "new room's enemies activated")
	check(start.contains_point(player.global_position) == false, "player is inside the new room")
	# walk back west -> start room again
	press("move_left")
	await wait_seconds(1.4)
	release_all()
	await wait_seconds(0.4)
	check(main.current_room == start, "can walk back to the start room")
	check(cavern.get_node("Entities").get_children().filter(func(n: Node) -> bool: return n is Enemy).all(
		func(e: Enemy) -> bool: return not e.active), "leaving a room deactivates its enemies")


func _test_pathfinding() -> void:
	var cavern := _room("Room02_SlimeCavern")
	var o := cavern.global_position
	# a brick pier occupies tiles (9..10, 9..11). Path from left of it to right of it.
	var from := o + Vector2(7 * 16 + 8, 10 * 16 + 8)
	var to := o + Vector2(12 * 16 + 8, 10 * 16 + 8)
	var wp := cavern.get_next_point(from, to)
	check(wp != to, "blocked line -> A* waypoint instead of walking into the pier")
	check(not cavern.is_cell_solid(cavern.world_to_cell(wp)), "waypoint is on a free cell")
	var open_to := o + Vector2(7 * 16 + 8, 13 * 16 + 8)
	check_eq(cavern.get_next_point(from, open_to), open_to, "clear line -> walk straight")
	# the channel: no straight line across water, but a path over a bridge
	var north := o + Vector2(6 * 16 + 8, 13 * 16 + 8)
	var south := o + Vector2(6 * 16 + 8, 19 * 16 + 8)
	var step := cavern.get_next_point(north, south)
	check(step != south, "enemies do not try to walk straight through the channel")


## Water, dais risers and balustrades block like walls and are part of the
## navigation grid; wide props block both of their cells.
func _test_structures() -> void:
	var cavern := _room("Room02_SlimeCavern")
	var structures: TileMapLayer = cavern.get_node("Structures")
	check(structures.collision_enabled, "structures layer (water, risers, balustrades) collides")
	check(structures.get_cell_source_id(Vector2i(6, 16)) != -1, "channel water is painted")
	check(cavern.is_cell_solid(Vector2i(6, 16)), "water is solid for pathfinding")
	check(not cavern.is_cell_solid(Vector2i(13, 16)), "bridge deck is walkable")
	var data := structures.get_cell_tile_data(Vector2i(6, 16))
	check(data != null and data.get_collision_polygons_count(1) > 0
			and data.get_collision_polygons_count(0) == 0,
			"water tiles collide on the water layer only (flyers cross it)")
	var ts := structures.tile_set
	check_eq(ts.get_physics_layer_collision_layer(1), 512, "water physics layer = layer 10")
	var src := structures.tile_set.get_source(0) as TileSetAtlasSource
	check(src.get_tile_animation_frames_count(structures.get_cell_atlas_coords(Vector2i(6, 16))) == 4,
			"water is animated (4 frames)")
	# walking south into the channel stops at its edge
	main.current_room.set_active(false)
	main.current_room = cavern
	main.camera.bounds = cavern.get_world_rect()
	player.global_position = cavern.global_position + Vector2(6 * 16 + 8, 12 * 16 + 8)
	await wait_physics(2)
	press("move_down")
	await wait_physics(70)
	release_all()
	var local_y := player.global_position.y - cavern.global_position.y
	check(local_y > 13 * 16 and local_y <= 15 * 16 + 0.5, "water blocks the player (local y=%.1f)" % local_y)
	# wide props (table) block both of their cells
	var start := _room("Room01_Start")
	var table: Node = start.entities.find_child("Table_*", false, false)
	check(table != null, "guard room has a table")
	if table:
		var cells: Array[Vector2i] = start.solid_cells_of(table)
		check_eq(cells.size(), 2, "a 2-tile prop covers two nav cells")
		check(cells.all(func(c: Vector2i) -> bool: return start.is_cell_solid(c)), "both cells are solid")
	# the vault dais: riser and balustrades are solid, the steps are not
	var vault := _room("Room04_Vault")
	check(vault.is_cell_solid(Vector2i(16, 13)) and vault.is_cell_solid(Vector2i(15, 10)),
			"dais riser and balustrade block")
	check(not vault.is_cell_solid(Vector2i(21, 13)), "steps up to the dais are walkable")


func _test_architecture_layers() -> void:
	for r in main.rooms:
		for layer_name in ["Floor", "Rugs", "Structures", "Decor", "Walls", "WallDetail", "Overhead"]:
			check(r.get_node_or_null(layer_name) is TileMapLayer, "%s has a %s layer" % [r.room_id, layer_name])
		check(r.get_world_rect().size.x >= 640 and r.get_world_rect().size.y >= 360,
				"%s is at least one screen large (no neighbouring room shows)" % r.room_id)
		check((r.get_node("WallDetail") as TileMapLayer).get_used_cells().size() > 0,
				"%s has carved wall details" % r.room_id)
	var hall := _room("Room03_BoneHall")
	var overhead := 0
	for r in main.rooms:
		var over: TileMapLayer = r.get_node("Overhead")
		check(over.y_sort_enabled, "%s Overhead layer is y-sorted" % r.room_id)
		overhead += over.get_used_cells().size()
	# 3 doors (2 lintel cells each), 2 arches (2 arch + 2 lintel cells each)
	check(overhead >= 14, "door lintels and arches drawn on the Overhead layer (%d cells)" % overhead)
	# the walls of neighbouring rooms meet: each room autotiles from the global
	# map, so a solid wall on the hall/cistern border has no rim on either side
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/rooms/layouts.json"))
	var rows: Array = data["map"]["rows"]
	var tmap: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Resources/Tilesets/tile_map.json"))
	var mask_of := {}
	for k in tmap["wall_top"]:
		var v: Array = tmap["wall_top"][k]
		mask_of[Vector2i(int(v[0]), int(v[1]))] = int(k)
	var cavern := _room("Room02_SlimeCavern")
	var hw: TileMapLayer = hall.get_node("Walls")
	var cw: TileMapLayer = cavern.get_node("Walls")
	var seam_all := 0
	var seam_ok := 0
	for x in range(48, 104):
		# deep wall on both sides of the border (no wall faces involved)
		if range(60, 65).any(func(y: int) -> bool: return rows[y][x] != "#"):
			continue
		seam_all += 1
		var hall_mask: int = mask_of.get(hw.get_cell_atlas_coords(Vector2i(x, 31)), -1)
		var cav_mask: int = mask_of.get(cw.get_cell_atlas_coords(Vector2i(x - 48, 0)), -1)
		if hall_mask != -1 and hall_mask & 4 and cav_mask != -1 and cav_mask & 1:
			seam_ok += 1
	check(seam_all > 20 and seam_ok == seam_all,
			"wall tiles continue across the hall/cistern border (%d/%d)" % [seam_ok, seam_all])


func _test_room_cleared() -> void:
	var cavern := _room("Room02_SlimeCavern")
	var cleared := [false]
	cavern.cleared.connect(func(_r: Room) -> void: cleared[0] = true)
	var enemies := cavern.get_node("Entities").get_children().filter(func(n: Node) -> bool: return n is Enemy)
	for e in enemies:
		e.health.take_damage(99)
	await wait_physics(2)
	check(cleared[0] and cavern.is_cleared, "room_cleared fires when every enemy is defeated")


## Flood-fills the whole fortress from the player start using layouts.json
## (one map for the whole dungeon). Solid props block their cells, doors count
## as passable. Every room, enemy, pickup, chest, sign and the reward key must
## be reachable, so no decoration ever blocks the way.
func _test_layout_connectivity() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/rooms/layouts.json"))
	var rows: Array = data["map"]["rows"]
	var size := Vector2i(int(data["map"]["size"][0]), int(data["map"]["size"][1]))
	var rects := {}
	var overlaps := 0
	for spec in data["rooms"]:
		var r := Rect2i(int(spec["rect"][0]), int(spec["rect"][1]), int(spec["rect"][2]), int(spec["rect"][3]))
		for id in rects:
			if (rects[id] as Rect2i).intersects(r):
				overlaps += 1
		check(Rect2i(Vector2i.ZERO, size).encloses(r), "%s lies inside the map" % spec["id"])
		rects[spec["id"]] = r
	check_eq(overlaps, 0, "rooms do not overlap")
	const PASSABLE := ["slime", "slime_crimson", "skeleton", "coin", "heart", "key_spawn",
		"player_start", "torch", "banner", "light_shaft", "bars_broken", "door", "exit"]
	const WIDE := ["fallen_column", "rubble_heap", "weapon_rack", "table", "shelves", "altar",
		"sarcophagus", "pier_broken"]
	var blocked := {}
	var start := Vector2i(-1, -1)
	for e in data["entities"]:
		var c := Vector2i(int(e["cell"][0]), int(e["cell"][1]))
		if e["type"] == "player_start":
			start = c
		if e["type"] in PASSABLE:
			continue
		blocked[c] = e["type"]
		if e["type"] in WIDE:
			blocked[c + Vector2i.RIGHT] = e["type"]
	check(start != Vector2i(-1, -1), "layout has a player start")
	var walkable := func(c: Vector2i) -> bool:
		if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
			return false
		return rows[c.y][c.x] == "." and not blocked.has(c)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var edge_leaks := 0
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if c.x == 0 or c.y == 0 or c.x == size.x - 1 or c.y == size.y - 1:
			edge_leaks += 1
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if walkable.call(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	var reached_rooms := {}
	for c in seen:
		for id in rects:
			if (rects[id] as Rect2i).has_point(c):
				reached_rooms[id] = true
	check_eq(reached_rooms.size(), 5, "all 5 rooms reachable from the start")
	check_eq(edge_leaks, 0, "no walkable cell on the edge of the map")
	# every gameplay object can be reached (blocking props stand next to the path)
	var unreachable: Array[String] = []
	for e in data["entities"]:
		var c := Vector2i(int(e["cell"][0]), int(e["cell"][1]))
		match e["type"]:
			"slime", "slime_crimson", "skeleton", "coin", "heart", "key_spawn":
				if not seen.has(c):
					unreachable.append("%s %s" % [e["type"], c])
			"chest", "chest_ornate", "sign", "dummy":
				if not (seen.has(c + Vector2i.DOWN) or seen.has(c + Vector2i.LEFT) or seen.has(c + Vector2i.RIGHT)):
					unreachable.append("%s %s" % [e["type"], c])
			"door", "exit":
				if not seen.has(c + Vector2i.DOWN) and not seen.has(c + Vector2i(1, 1)):
					unreachable.append("%s %s" % [e["type"], c])
	check(unreachable.is_empty(), "every enemy, pickup, chest, sign and door is reachable %s" % str(unreachable))
	# rooms meet inside passages: every border crossing has room to walk on
	var crossings := 0
	for c in seen:
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if seen.has(n) and _room_id_at(rects, c) != _room_id_at(rects, n):
				crossings += 1
	check(crossings >= 4, "rooms are joined by walkable passages (%d border cells)" % crossings)


func _room_id_at(rects: Dictionary, c: Vector2i) -> String:
	for id in rects:
		if (rects[id] as Rect2i).has_point(c):
			return id
	return ""


## Regression: the room builder once saved auto-generated "@Type@N" child names.
## Godot generates the same names for children added at runtime without a
## uniqueness check, so dropped loot could collide with a saved node, corrupt
## the tree and crash the next time Main was loaded.
func _test_no_generated_names() -> void:
	var bad: Array[String] = []
	var dirs := ["res://Scenes"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".tscn") and FileAccess.get_file_as_string(dir.path_join(f)).contains("[node name=\"@"):
				bad.append(f)
	check(bad.is_empty(), "no scene saves auto-generated '@' node names %s" % str(bad))


func _test_reload_after_runtime_spawns() -> void:
	for cycle in 3:
		var m: Node = await load_scene("res://Main.tscn")
		var cavern: Room = null
		for r in m.rooms:
			if r.room_id == "Room02_SlimeCavern":
				cavern = r
		for i in 15:
			cavern.entities.add_child(Node2D.new())
		Loot.burst_coins(cavern, cavern.global_position + Vector2(300, 200), 15)
		await wait_physics(30)
		await unload_scene(m)
	var final: Node = await load_scene("res://Main.tscn")
	await wait_physics(10)
	check_eq(final.rooms.size(), 5, "Main reloads cleanly after runtime spawns (3 cycles)")
	await unload_scene(final)
