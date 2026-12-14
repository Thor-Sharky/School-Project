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
	check((start.get_node("Floor") as TileMapLayer).get_used_cells().size() > 600, "floor painted")
	var slime_room := _room("Room02_SlimeCavern")
	var enemies := slime_room.get_node("Entities").get_children().filter(func(n: Node) -> bool: return n is Enemy)
	check_eq(enemies.size(), 6, "slime cavern has 6 slimes")
	check(enemies.all(func(e: Enemy) -> bool: return not e.active), "enemies in other rooms are inactive")
	check(enemies.all(func(e: Enemy) -> bool: return e.navigator == slime_room), "enemies use their room for pathfinding")
	var lights := main.find_children("*", "PointLight2D", true, false)
	check(lights.size() >= 20, "torches/braziers provide lights (%d)" % lights.size())
	check(main.get_node("Ambient") is CanvasModulate, "CanvasModulate darkens the dungeon")


func _test_wall_collision() -> void:
	var start := _room("Room01_Start")
	var origin := start.global_position
	player.global_position = origin + Vector2(5 * 16 + 8, 5 * 16)
	await wait_physics(2)
	press("move_up")
	await wait_physics(60)
	release_all()
	# top wall faces end at y = 3 tiles; the 6px feet box must stop at y >= 48 + 6
	var local_y := player.global_position.y - origin.y
	check(local_y >= 53.9 and local_y < 56.0, "top wall blocks the player (local y=%.1f)" % local_y)
	player.global_position = origin + Vector2(3 * 16, 10 * 16)
	await wait_physics(2)
	press("move_left")
	await wait_physics(60)
	release_all()
	var local_x := player.global_position.x - origin.x
	check(local_x >= 20.9 and local_x < 23.0, "left wall blocks the player (local x=%.1f)" % local_x)


func _test_transition_east() -> void:
	var start := _room("Room01_Start")
	var cavern := _room("Room02_SlimeCavern")
	player.global_position = start.global_position + Vector2(35 * 16, 11 * 16 + 14)
	await wait_physics(2)
	var entered := []
	main.room_entered.connect(func(r: Room) -> void: entered.append(r))
	press("move_right")
	await wait_seconds(1.6)
	release_all()
	await wait_seconds(0.4)
	check(main.current_room == cavern, "walking through the archway enters the slime cavern")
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
	# pillar occupies tiles (7..8, 6..8). Path from left of it to right of it.
	var from := o + Vector2(5 * 16 + 8, 7 * 16 + 8)
	var to := o + Vector2(11 * 16 + 8, 7 * 16 + 8)
	var wp := cavern.get_next_point(from, to)
	check(wp != to, "blocked line -> A* waypoint instead of walking into the pillar")
	check(not cavern.is_cell_solid(cavern.world_to_cell(wp)), "waypoint is on a free cell")
	var open_to := o + Vector2(5 * 16 + 8, 12 * 16 + 8)
	check_eq(cavern.get_next_point(from, open_to), open_to, "clear line -> walk straight")


func _test_room_cleared() -> void:
	var cavern := _room("Room02_SlimeCavern")
	var cleared := [false]
	cavern.cleared.connect(func(_r: Room) -> void: cleared[0] = true)
	var enemies := cavern.get_node("Entities").get_children().filter(func(n: Node) -> bool: return n is Enemy)
	for e in enemies:
		e.health.take_damage(99)
	await wait_physics(2)
	check(cleared[0] and cavern.is_cleared, "room_cleared fires when every enemy is defeated")


## Flood-fills the whole dungeon from the player start using layouts.json:
## every room must be reachable and no walkable cell may touch the void.
func _test_layout_connectivity() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/rooms/layouts.json"))
	var grid := {}   # Vector2i -> char
	var start := Vector2i(-1, -1)
	var room_cells := {}
	var overlaps := 0
	for spec in data["rooms"]:
		var off := Vector2i(int(spec["offset"][0]), int(spec["offset"][1]))
		var rows: Array = spec["rows"]
		for y in rows.size():
			for x in rows[y].length():
				var c := off + Vector2i(x, y)
				if grid.has(c):
					overlaps += 1
				grid[c] = rows[y][x]
				room_cells[c] = spec["id"]
				if rows[y][x] == "P":
					start = c
	check_eq(overlaps, 0, "rooms do not overlap")
	check(start != Vector2i(-1, -1), "layout has a player start")
	var walls := "#tf"
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var reached_rooms := {}
	var leaks := 0
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		reached_rooms[room_cells[c]] = true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not grid.has(n):
				leaks += 1
				continue
			if walls.contains(grid[n]) or seen.has(n):
				continue
			seen[n] = true
			queue.append(n)
	check_eq(reached_rooms.size(), 5, "all 5 rooms reachable from the start")
	check_eq(leaks, 0, "no walkable cell opens onto the void")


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
