extends SceneTree
## Builds the dungeon from data:
##   1. Resources/Tilesets/dungeon_tileset.tres   (TileSet + wall collision)
##   2. Scenes/Rooms/<RoomId>.tscn               (TileMapLayers + entities)
##   3. Scenes/Rooms/Dungeon.tscn                 (all rooms at their offsets)
## Usage: godot --headless --path . -s res://tools/build_dungeon.gd
## Inputs: Resources/Tilesets/tile_map.json (from tools/art/build_all.py)
##         tools/rooms/layouts.json         (from tools/rooms/make_layouts.py)

const TILE := 16
const ATLAS := "res://Assets/Sprites/Environment/dungeon_tiles.png"
const TILE_MAP_JSON := "res://Resources/Tilesets/tile_map.json"
const LAYOUTS_JSON := "res://tools/rooms/layouts.json"
const TILESET_PATH := "res://Resources/Tilesets/dungeon_tileset.tres"
const ROOM_SCRIPT := "res://Scripts/Systems/room.gd"

const WALL_CHARS := "#tf"
const DOOR_CHARS := "123E"
const DECOR_CHARS := {"o": "bones", "x": "skull", "q": "puddle", "g": "grate",
	"z": "rubble", "y": "gold_scatter"}

## marker -> [scene path, placement] ; placement: floor | wall | door
const ENTITY_SCENES := {
	"s": ["res://Scenes/Enemies/Slime.tscn", "floor"],
	"S": ["res://Scenes/Enemies/Slime.tscn", "floor"],
	"k": ["res://Scenes/Enemies/Skeleton.tscn", "floor"],
	"D": ["res://Scenes/Environment/TrainingDummy.tscn", "floor"],
	"n": ["res://Scenes/Environment/Sign.tscn", "floor"],
	"b": ["res://Scenes/Environment/Barrel.tscn", "floor"],
	"c": ["res://Scenes/Environment/Crate.tscn", "floor"],
	"u": ["res://Scenes/Environment/Urn.tscn", "floor"],
	"B": ["res://Scenes/Environment/Brazier.tscn", "floor"],
	"T": ["res://Scenes/Environment/Statue.tscn", "floor"],
	"t": ["res://Scenes/Environment/Torch.tscn", "wall"],
	"f": ["res://Scenes/Environment/Banner.tscn", "wall"],
	"$": ["res://Scenes/Items/Coin.tscn", "floor"],
	"h": ["res://Scenes/Items/HeartPickup.tscn", "floor"],
	"C": ["res://Scenes/Items/Chest.tscn", "floor"],
	"G": ["res://Scenes/Items/Chest.tscn", "floor"],
	"1": ["res://Scenes/Items/Door.tscn", "door"],
	"2": ["res://Scenes/Items/Door.tscn", "door"],
	"3": ["res://Scenes/Items/Door.tscn", "door"],
	"E": ["res://Scenes/Items/ExitStairs.tscn", "door"],
}

var tmap: Dictionary
var tileset: TileSet
var skipped: Dictionary = {}


func _initialize() -> void:
	tmap = _read_json(TILE_MAP_JSON)
	tileset = _build_tileset()
	var layouts: Dictionary = _read_json(LAYOUTS_JSON)
	var room_paths: Array = []
	for spec in layouts["rooms"]:
		room_paths.append(_build_room(spec))
	_build_dungeon(layouts["rooms"], room_paths)
	if not skipped.is_empty():
		print("Skipped markers without scenes yet: ", skipped)
	print("Dungeon build complete.")
	quit()


func _read_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	assert(data != null, "could not parse " + path)
	return data


func _v(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


# ---------------------------------------------------------------------- tileset
func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)    # "world"
	ts.set_physics_layer_collision_mask(0, 0)
	var src := TileSetAtlasSource.new()
	src.texture = load(ATLAS)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	var solid: Dictionary = {}
	for key in tmap["face"]:
		solid[_v(tmap["face"][key])] = true
	for key in tmap["wall_top"]:
		solid[_v(tmap["wall_top"][key])] = true
	var all_cells: Dictionary = solid.duplicate()
	for group in ["floor", "floor_cracked", "floor_moss"]:
		for c in tmap[group]:
			all_cells[_v(c)] = true
	for group in ["floor_shadow", "decor", "rug"]:
		for key in tmap[group]:
			all_cells[_v(tmap[group][key])] = true
	var half := TILE * 0.5
	var square := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half)])
	for cell in all_cells:
		src.create_tile(cell)
		if solid.has(cell):
			var data := src.get_tile_data(cell, 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, square)
	var err := ResourceSaver.save(ts, TILESET_PATH)
	assert(err == OK, "failed to save tileset")
	return load(TILESET_PATH)


# ------------------------------------------------------------------------ rooms
func _hash(x: int, y: int, salt: int) -> int:
	var h := (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return posmod(h ^ (h >> 16), 1000)


func _build_room(spec: Dictionary) -> String:
	var rows: Array = spec["rows"]
	var mats: Array = spec["materials"]
	var w: int = int(spec["size"][0])
	var h: int = int(spec["size"][1])
	var salt: int = spec["id"].hash() % 9973
	var mossy: bool = spec["id"].contains("Slime")

	var root := Node2D.new()
	root.name = spec["id"]
	root.y_sort_enabled = true
	root.set_script(load(ROOM_SCRIPT))
	root.set("room_id", spec["id"])
	root.set("display_name", spec["title"])
	root.set("size_in_tiles", Vector2i(w, h))
	root.set("key_spawn_id", spec.get("key_spawn", ""))

	var floor_layer := _layer(root, "Floor", -10)
	var rug_layer := _layer(root, "Rugs", -9)
	var decor_layer := _layer(root, "Decor", -8)
	var wall_layer := _layer(root, "Walls", -7)
	wall_layer.collision_enabled = true
	var entities := Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	root.add_child(entities)
	entities.owner = root

	var is_wall := func(x: int, y: int) -> bool:
		if x < 0 or y < 0 or x >= w or y >= h:
			return true
		return WALL_CHARS.contains(rows[y][x])
	var mat := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or x >= w or y >= h:
			return "#"
		return mats[y][x]

	var sign_i := 0
	var chest_i := 0
	for y in h:
		for x in w:
			var ch: String = rows[y][x]
			var cell := Vector2i(x, y)
			if is_wall.call(x, y):
				wall_layer.set_cell(cell, 0, _wall_tile(x, y, is_wall, salt, mossy))
			else:
				floor_layer.set_cell(cell, 0, _floor_tile(x, y, mat.call(x, y), is_wall, salt))
				if mat.call(x, y) == "r":
					rug_layer.set_cell(cell, 0, _rug_tile(x, y, mat))
			if DECOR_CHARS.has(ch):
				decor_layer.set_cell(cell, 0, _v(tmap["decor"][DECOR_CHARS[ch]]))
			elif ch == "w":
				var side := "cobweb_l" if x < w / 2 else "cobweb_r"
				decor_layer.set_cell(cell, 0, _v(tmap["decor"][side]))
			elif ch == "P":
				var m := Marker2D.new()
				m.name = "PlayerStart"
				m.position = Vector2(x * TILE + 8, y * TILE + 12)
				root.add_child(m)
				m.owner = root
			elif ch == "K":
				root.set("key_spawn_position", Vector2(x * TILE + 8, y * TILE + 12))
			elif ENTITY_SCENES.has(ch):
				var node := _spawn_entity(ch, x, y, entities, root)
				if node == null:
					continue
				match ch:
					"S":
						node.set("crimson", true)
					"n":
						node.set("text", spec["signs"][sign_i])
						sign_i += 1
					"C", "G":
						_configure_chest(node, spec["chests"][chest_i], ch == "G")
						chest_i += 1
					"1":
						node.set("door_type", "iron")
					"2":
						node.set("door_type", "gold")
					"3":
						node.set("door_type", "gate")

	_assert_no_generated_names(root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	assert(err == OK, "pack failed for " + spec["id"])
	var path := "res://Scenes/Rooms/%s.tscn" % spec["id"]
	err = ResourceSaver.save(packed, path)
	assert(err == OK, "save failed for " + path)
	root.free()
	print("built ", path)
	return path


func _assert_no_generated_names(node: Node) -> void:
	if String(node.name).begins_with("@"):
		push_error("auto-generated node name would be saved: %s (child of %s)" % [node.name, node.get_parent().name])
		assert(false)
	for child in node.get_children():
		_assert_no_generated_names(child)


func _layer(root: Node, layer_name: String, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tileset
	layer.z_index = z
	layer.collision_enabled = false
	root.add_child(layer)
	layer.owner = root
	return layer


func _spawn_entity(ch: String, x: int, y: int, parent: Node, root: Node) -> Node2D:
	var info: Array = ENTITY_SCENES[ch]
	if not ResourceLoader.exists(info[0]):
		skipped[ch] = skipped.get(ch, 0) + 1
		return null
	var scene: PackedScene = load(info[0])
	var node: Node2D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	match info[1]:
		"floor":
			node.position = Vector2(x * TILE + 8, y * TILE + 14)
		"wall":
			node.position = Vector2(x * TILE + 8, y * TILE)
		"door":
			node.position = Vector2(x * TILE + TILE, (y + 1) * TILE)
	# Unique, readable names. Never let Godot auto-name siblings: generated
	# "@Type@N" names are not meant to be saved, and a saved one can collide
	# with a name generated at runtime (e.g. dropped loot), corrupting the tree.
	node.name = "%s_%d_%d" % [node.name, x, y]
	parent.add_child(node)
	node.owner = root
	return node


func _configure_chest(node: Node, data: Dictionary, ornate: bool) -> void:
	node.set("ornate", ornate)
	node.set("contents", data.get("item", "coins"))
	node.set("coin_amount", int(data.get("coins", 0)))
	node.set("key_id", data.get("key_id", ""))


func _floor_tile(x: int, y: int, material: String, is_wall: Callable, salt: int) -> Vector2i:
	var r := _hash(x, y, salt)
	var col: int
	if material == "~" or r < 15:
		col = 8 + (r % 2)
	elif material == "%" or r > 975:
		col = 6 + (r % 2)
	else:
		var pick := r % 14   # weights: 0x5 1x3 2x2 3x2 4x1 5x1
		col = [0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 3, 4, 5][pick]
	if is_wall.call(x, y - 1):
		return _v(tmap["floor_shadow"][str(col)])
	return Vector2i(col, 0)


func _wall_tile(x: int, y: int, is_wall: Callable, salt: int, mossy: bool) -> Vector2i:
	var below_open: bool = not is_wall.call(x, y + 1)
	var below2_open: bool = not is_wall.call(x, y + 2)
	if below_open or below2_open:
		var course := 1 if below_open else 0
		var edge := 0
		if not is_wall.call(x - 1, y):
			edge |= 1
		if not is_wall.call(x + 1, y):
			edge |= 2
		var r := _hash(x, y, salt + 7)
		var variant := 0
		if mossy and r < 250:
			variant = 3
		elif r < 70:
			variant = 3
		elif r < 150:
			variant = 2
		elif r < 450:
			variant = 1
		return _v(tmap["face"]["%d_%d_%d" % [course, variant, edge]])
	var mask := 0
	var bits := [[0, -1, 1], [1, 0, 2], [0, 1, 4], [-1, 0, 8],
		[1, -1, 16], [1, 1, 32], [-1, 1, 64], [-1, -1, 128]]
	for b in bits:
		if is_wall.call(x + b[0], y + b[1]):
			mask |= b[2]
	return _v(tmap["wall_top"][str(mask)])


func _rug_tile(x: int, y: int, mat: Callable) -> Vector2i:
	var n: bool = mat.call(x, y - 1) == "r"
	var s: bool = mat.call(x, y + 1) == "r"
	var wst: bool = mat.call(x - 1, y) == "r"
	var e: bool = mat.call(x + 1, y) == "r"
	var key := ("n" if not n else ("s" if not s else "")) + ("w" if not wst else ("e" if not e else ""))
	if key == "":
		key = "c"
	return _v(tmap["rug"][key])


# ---------------------------------------------------------------------- dungeon
func _build_dungeon(specs: Array, paths: Array) -> void:
	var root := Node2D.new()
	root.name = "Dungeon"
	root.y_sort_enabled = true
	for i in specs.size():
		var scene: PackedScene = ResourceLoader.load(paths[i], "", ResourceLoader.CACHE_MODE_REPLACE)
		var inst: Node2D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		inst.position = Vector2(_v(specs[i]["offset"]) * TILE)
		root.add_child(inst)
		inst.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, "res://Scenes/Rooms/Dungeon.tscn")
	assert(err == OK, "save failed for Dungeon.tscn")
	root.free()
	print("built res://Scenes/Rooms/Dungeon.tscn")
