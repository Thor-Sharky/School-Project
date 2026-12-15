extends SceneTree
## Builds the dungeon from data:
##   1. Resources/Tilesets/dungeon_tileset.tres   (TileSet, collision, animated water)
##   2. Scenes/Rooms/<RoomId>.tscn               (tile layers + entities of one room)
##   3. Scenes/Rooms/Dungeon.tscn                 (all rooms at their positions)
## Usage: godot --headless --path . -s res://tools/build_dungeon.gd
## Inputs: Resources/Tilesets/tile_map.json (from tools/art/build_all.py)
##         tools/rooms/layouts.json         (from tools/rooms/make_layouts.py)
##
## The layout is ONE map of the whole fortress. Every room is a rectangle of
## it; tiles are chosen from the GLOBAL neighbourhood, so walls, water and
## floors continue seamlessly across room borders.
##
## Layers of a room (z): Floor -10, Rugs -9 (carpets, inlays), Structures -8
## (water, dais risers, balustrades: solid), Decor -8, Walls -7 (solid),
## WallDetail -6 (carvings on wall faces), Overhead (arches and lintels over
## passages, y-sorted with the entities so the player walks behind them).

const TILE := 16
const ATLAS := "res://Assets/Sprites/Environment/dungeon_tiles.png"
const TILE_MAP_JSON := "res://Resources/Tilesets/tile_map.json"
const LAYOUTS_JSON := "res://tools/rooms/layouts.json"
const TILESET_PATH := "res://Resources/Tilesets/dungeon_tileset.tres"
const ROOM_SCRIPT := "res://Scripts/Systems/room.gd"
const WATER_FPS := 5.0
## Physics layer 10 ("low"): water, dais risers and balustrades. Walkers (the
## knight, slimes, skeletons) are stopped by it; bats, arrows and sight lines
## pass over it, so archers on a dais can shoot down into the nave.
const WATER_LAYER := 512

const ENV := "res://Scenes/Environment/"
## entity type -> [scene, placement]; placement: floor | wide | wall | door
const ENTITY_SCENES := {
	"slime": ["res://Scenes/Enemies/Slime.tscn", "floor"],
	"slime_crimson": ["res://Scenes/Enemies/Slime.tscn", "floor"],
	"skeleton": ["res://Scenes/Enemies/Skeleton.tscn", "floor"],
	"dummy": [ENV + "TrainingDummy.tscn", "floor"],
	"sign": [ENV + "Sign.tscn", "floor"],
	"barrel": [ENV + "Barrel.tscn", "floor"],
	"crate": [ENV + "Crate.tscn", "floor"],
	"urn": [ENV + "Urn.tscn", "floor"],
	"brazier": [ENV + "Brazier.tscn", "floor"],
	"statue": [ENV + "Statue.tscn", "floor"],
	"statue_priest": [ENV + "StatuePriest.tscn", "floor"],
	"obelisk": [ENV + "Obelisk.tscn", "floor"],
	"column": [ENV + "Column.tscn", "floor"],
	"column_broken": [ENV + "ColumnBroken.tscn", "floor"],
	"armor_stand": [ENV + "ArmorStand.tscn", "floor"],
	"sacks": [ENV + "Sacks.tscn", "floor"],
	"candelabra": [ENV + "Candelabra.tscn", "floor"],
	"bars": [ENV + "Bars.tscn", "floor"],
	"bars_broken": [ENV + "BarsBroken.tscn", "floor"],
	"fallen_column": [ENV + "FallenColumn.tscn", "wide"],
	"rubble_heap": [ENV + "RubbleHeap.tscn", "wide"],
	"weapon_rack": [ENV + "WeaponRack.tscn", "wide"],
	"table": [ENV + "Table.tscn", "wide"],
	"shelves": [ENV + "Shelves.tscn", "wide"],
	"altar": [ENV + "Altar.tscn", "wide"],
	"sarcophagus": [ENV + "Sarcophagus.tscn", "wide"],
	"pier_broken": [ENV + "PierBroken.tscn", "wide"],
	"light_shaft": [ENV + "LightShaft.tscn", "wide"],
	"torch": [ENV + "Torch.tscn", "wall"],
	"banner": [ENV + "Banner.tscn", "wall"],
	"coin": ["res://Scenes/Items/Coin.tscn", "floor"],
	"heart": ["res://Scenes/Items/HeartPickup.tscn", "floor"],
	"chest": ["res://Scenes/Items/Chest.tscn", "floor"],
	"chest_ornate": ["res://Scenes/Items/Chest.tscn", "floor"],
	"door": ["res://Scenes/Items/Door.tscn", "door"],
	"exit": ["res://Scenes/Items/ExitStairs.tscn", "door"],
	# v2
	"archer": ["res://Scenes/Enemies/Archer.tscn", "floor"],
	"bat": ["res://Scenes/Enemies/Bat.tscn", "floor"],
	"warden": ["res://Scenes/Enemies/BoneWarden.tscn", "wide"],
	"shrine": [ENV + "Shrine.tscn", "floor"],
	"shrine_wide": [ENV + "Shrine.tscn", "wide"],
	"lever": [ENV + "Lever.tscn", "floor"],
	"puzzle_brazier": [ENV + "PuzzleBrazier.tscn", "floor"],
	"tablet": [ENV + "Tablet.tscn", "floor"],
	"cracked_wall": [ENV + "CrackedWall.tscn", "door"],
	"arena_seal": [ENV + "ArenaSeal.tscn", "seal"],
	"heart_container": ["res://Scenes/Items/HeartContainer.tscn", "floor"],
}

var tmap: Dictionary
var tileset: TileSet
var rows: Array = []
var mats: Array = []
var styles: Array = []
var map_w := 0
var map_h := 0
var lintels: Dictionary = {}    # cell -> true: cells drawn as wall on the Overhead layer


func _initialize() -> void:
	tmap = _read_json(TILE_MAP_JSON)
	tileset = _build_tileset()
	var layouts: Dictionary = _read_json(LAYOUTS_JSON)
	var m: Dictionary = layouts["map"]
	rows = m["rows"]
	mats = m["materials"]
	styles = m["styles"]
	map_w = int(m["size"][0])
	map_h = int(m["size"][1])
	_collect_lintels(layouts)
	var paths: Array = []
	for spec in layouts["rooms"]:
		paths.append(_build_room(spec, layouts))
	_build_dungeon(layouts["rooms"], paths)
	print("Dungeon build complete.")
	quit()


func _read_json(path: String) -> Variant:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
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
	# v2: water is its own layer so flyers (bats) and arrows cross it while
	# walkers (the knight, slimes, skeletons) are stopped by it.
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(1, WATER_LAYER)
	ts.set_physics_layer_collision_mask(1, 0)
	# v2: the sound a footstep makes on each floor tile ("" = stone)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "step")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	var src := TileSetAtlasSource.new()
	src.texture = load(ATLAS)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)

	var solid: Dictionary = {}
	var walk: Dictionary = {}
	for style in tmap["face_styles"]:
		for key in tmap["face_styles"][style]:
			solid[_v(tmap["face_styles"][style][key])] = true
	for key in tmap["wall_top"]:
		solid[_v(tmap["wall_top"][key])] = true
	var low: Dictionary = {}
	for group in ["riser", "balustrade"]:
		for key in tmap[group]:
			low[_v(tmap[group][key])] = true
	for group in ["floor", "floor_cracked", "floor_moss", "dais", "dais_shadow"]:
		for c in tmap[group]:
			walk[_v(c)] = true
	for group in ["floor_shadow", "decor", "rug", "stairs", "bridge", "inlay"]:
		for key in tmap[group]:
			walk[_v(tmap[group][key])] = true
	for mat in tmap["floors"]:
		for kind in ["plain", "shadow"]:
			for c in tmap["floors"][mat][kind]:
				walk[_v(c)] = true
	var details: Dictionary = {}
	for name in tmap["detail"]:
		for c in tmap["detail"][name]:
			details[_v(c)] = true
	var tops: Dictionary = {}
	for key in tmap["wall_top"]:
		tops[_v(tmap["wall_top"][key])] = true
	var arches: Dictionary = {}
	for style in tmap["arch"]:
		for c in tmap["arch"][style]:
			arches[_v(c)] = true

	var steps: Dictionary = {}
	for key in tmap["rug"]:
		steps[_v(tmap["rug"][key])] = "soft"
	for key in tmap["bridge"]:
		steps[_v(tmap["bridge"][key])] = "soft"
	for mat in ["w", "g"]:          # worn slabs with earth, and bare earth
		for kind in ["plain", "shadow"]:
			for c in tmap["floors"][mat][kind]:
				steps[_v(c)] = "earth"

	var half := TILE * 0.5
	var square := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half)])
	var all_cells: Dictionary = solid.duplicate()
	all_cells.merge(low)
	all_cells.merge(walk)
	all_cells.merge(details)
	all_cells.merge(arches)
	for cell in all_cells:
		src.create_tile(cell)
		var data := src.get_tile_data(cell, 0)
		if solid.has(cell):
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, square)
		elif low.has(cell):
			data.add_collision_polygon(1)
			data.set_collision_polygon_points(1, 0, square)
		if steps.has(cell):
			data.set_custom_data("step", steps[cell])
		# Overhead tiles y-sort at the foot of the wall they belong to (see
		# _overhead_layer): arches sit one row above it, lintels two.
		if arches.has(cell):
			data.y_sort_origin = 24
		elif tops.has(cell):
			data.y_sort_origin = 40
	# animated water: 4 frames laid out to the right of each base tile
	var frames := int(tmap["water_frames"])
	for key in tmap["water"]:
		var base := _v(tmap["water"][key])
		src.create_tile(base)
		src.set_tile_animation_frames_count(base, frames)
		src.set_tile_animation_speed(base, WATER_FPS)
		var data := src.get_tile_data(base, 0)
		data.add_collision_polygon(1)
		data.set_collision_polygon_points(1, 0, square)
	var err := ResourceSaver.save(ts, TILESET_PATH)
	assert(err == OK, "failed to save tileset")
	return load(TILESET_PATH)


# ------------------------------------------------------------------ map queries
func _ch(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= map_w or y >= map_h:
		return "#"
	return rows[y][x]


func _mat(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= map_w or y >= map_h:
		return "#"
	if _ch(x, y) == "#":
		return "#"
	return mats[y][x]


func _wall(x: int, y: int) -> bool:
	return _ch(x, y) == "#"


func _hash(x: int, y: int, salt: int) -> int:
	var h := (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return posmod(h ^ (h >> 16), 1000)


func _collect_lintels(layouts: Dictionary) -> void:
	# Passages under an arch and doors get a lintel: the wall top drawn over
	# the passage on the Overhead layer, so the opening reads as a doorway
	# through a thick wall instead of a gap in it.
	for o in layouts["overhead"]:
		var c := _v(o["cell"])
		for dx in 2:
			lintels[Vector2i(c.x + dx, c.y - 1)] = true
	for e in layouts["entities"]:
		if e["type"] in ["door", "cracked_wall"]:
			var c := _v(e["cell"])
			for dx in 2:
				lintels[Vector2i(c.x + dx, c.y - 2)] = true


# ------------------------------------------------------------------------ rooms
func _build_room(spec: Dictionary, layouts: Dictionary) -> String:
	var rect := Rect2i(int(spec["rect"][0]), int(spec["rect"][1]), int(spec["rect"][2]), int(spec["rect"][3]))
	var root := Node2D.new()
	root.name = spec["id"]
	root.y_sort_enabled = true
	root.set_script(load(ROOM_SCRIPT))
	root.set("room_id", spec["id"])
	root.set("display_name", spec["title"])
	root.set("size_in_tiles", rect.size)
	root.set("key_spawn_id", spec.get("key_spawn", ""))

	var floor_layer := _layer(root, "Floor", -10)
	var rug_layer := _layer(root, "Rugs", -9)
	var struct_layer := _layer(root, "Structures", -8)
	struct_layer.collision_enabled = true
	var decor_layer := _layer(root, "Decor", -8)
	var wall_layer := _layer(root, "Walls", -7)
	wall_layer.collision_enabled = true
	var detail_layer := _layer(root, "WallDetail", -6)
	var entities := Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	root.add_child(entities)
	entities.owner = root
	var over_layer := _layer(root, "Overhead", 0)
	over_layer.y_sort_enabled = true

	for ly in rect.size.y:
		for lx in rect.size.x:
			var x := rect.position.x + lx
			var y := rect.position.y + ly
			var local := Vector2i(lx, ly)
			var ch := _ch(x, y)
			if ch == "#":
				wall_layer.set_cell(local, 0, _wall_tile(x, y))
				continue
			floor_layer.set_cell(local, 0, _floor_tile(x, y))
			var m := _mat(x, y)
			if m == "r":
				rug_layer.set_cell(local, 0, _rug_tile(x, y))
			elif m == "i":
				rug_layer.set_cell(local, 0, _inlay_tile(x, y))
			match ch:
				"=":
					struct_layer.set_cell(local, 0, _water_tile(x, y))
				"!":
					struct_layer.set_cell(local, 0, _riser_tile(x, y))
				"|":
					struct_layer.set_cell(local, 0, _balustrade_tile(x, y))
			if lintels.has(Vector2i(x, y)):
				over_layer.set_cell(local, 0, _wall_top_tile(x, y, true))

	for d in layouts["decor"]:
		var c := _v(d["cell"])
		if rect.has_point(c):
			decor_layer.set_cell(c - rect.position, 0, _v(tmap["decor"][d["name"]]))
	for d in layouts["details"]:
		var c := _v(d["cell"])
		var halves: Array = tmap["detail"][d["name"]]
		for i in 2:
			var cell := Vector2i(c.x, c.y - 1 + i)
			if rect.has_point(cell):
				detail_layer.set_cell(cell - rect.position, 0, _v(halves[i]))
	for o in layouts["overhead"]:
		var c := _v(o["cell"])
		var pair: Array = tmap["arch"][styles[c.y][c.x - 1]]
		for i in 2:
			var cell := Vector2i(c.x + i, c.y)
			if rect.has_point(cell):
				over_layer.set_cell(cell - rect.position, 0, _v(pair[i]))

	for e in layouts["entities"]:
		var c := _v(e["cell"])
		if rect.has_point(c):
			_place_entity(e, c - rect.position, root, entities)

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


func _place_entity(e: Dictionary, cell: Vector2i, root: Node, parent: Node) -> void:
	var kind: String = e["type"]
	if kind == "player_start":
		var m := Marker2D.new()
		m.name = "PlayerStart"
		m.position = Vector2(cell.x * TILE + 8, cell.y * TILE + 12)
		root.add_child(m)
		m.owner = root
		return
	if kind == "key_spawn":
		root.set("key_spawn_position", Vector2(cell.x * TILE + 8, cell.y * TILE + 12))
		return
	assert(ENTITY_SCENES.has(kind), "no scene for entity type " + kind)
	var info: Array = ENTITY_SCENES[kind]
	var scene: PackedScene = load(info[0])
	var node: Node2D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	match info[1]:
		"floor":
			node.position = Vector2(cell.x * TILE + 8, cell.y * TILE + 14)
		"wide":
			node.position = Vector2(cell.x * TILE + TILE, cell.y * TILE + 14)
		"wall":
			node.position = Vector2(cell.x * TILE + 8, cell.y * TILE)
		"door":
			node.position = Vector2(cell.x * TILE + TILE, (cell.y + 1) * TILE)
		"seal":
			# (cell) = left cell of the row it spans; the node sits at the
			# bottom centre of that row.
			var w := int(e.get("width", 2))
			node.position = Vector2(cell.x * TILE + w * TILE * 0.5, (cell.y + 1) * TILE)
	# Unique, readable names. Never let Godot auto-name siblings: generated
	# "@Type@N" names are not meant to be saved, and a saved one can collide
	# with a name generated at runtime (e.g. dropped loot), corrupting the tree.
	node.name = "%s_%d_%d" % [node.name, cell.x, cell.y]
	parent.add_child(node)
	node.owner = root
	match kind:
		"slime_crimson":
			node.set("crimson", true)
		"sign":
			node.set("text", e["text"])
		"chest", "chest_ornate":
			node.set("ornate", kind == "chest_ornate")
			node.set("contents", e.get("item", "coins"))
			node.set("coin_amount", int(e.get("coins", 0)))
			node.set("key_id", e.get("key_id", ""))
		"door":
			node.set("door_type", e["door_type"])
			if e.has("flag"):
				node.set("open_flag", e["flag"])
		"exit":
			node.set("requires_flag", e.get("requires", ""))
		"warden":
			node.set("dormant", true)
		"tablet":
			node.set("text", e["text"])
		"arena_seal":
			node.set("width_tiles", int(e.get("width", 2)))
		"puzzle_brazier":
			node.set("puzzle_id", e.get("puzzle", "storeroom"))
		"heart_container":
			node.set("reveal_flag", e.get("reveal", ""))
		"lever":
			node.set("flag", e.get("flag", "shortcut_open"))


# ------------------------------------------------------------------ tile choice
func _pick_variant(r: int) -> int:
	return [0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 4, 5][r % 13]


func _floor_tile(x: int, y: int) -> Vector2i:
	var m := _mat(x, y)
	var shadow := _wall(x, y - 1)
	var r := _hash(x, y, 11)
	match m:
		"^":
			var key := (1 if _mat(x - 1, y) != "^" else 0) | (2 if _mat(x + 1, y) != "^" else 0)
			return _v(tmap["stairs"][str(key)])
		"-":
			var key := (1 if _ch(x - 1, y) == "=" else 0) | (2 if _ch(x + 1, y) == "=" else 0)
			return _v(tmap["bridge"][str(key)])
		"_":
			return _v(tmap["dais_shadow" if shadow else "dais"][r % 4])
		"c", "t", "v", "w", "g":
			var set: Dictionary = tmap["floors"][m]
			var col := _pick_variant(r)
			return _v(set["shadow" if shadow else "plain"][col])
	# flagstones (also under rugs and inlays), mossy or cracked
	var c: int
	if m == "~" or r < 15:
		c = 8 + (r % 2)
	elif m == "%" or r > 975:
		c = 6 + (r % 2)
	else:
		c = [0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 3, 4, 5][r % 14]
	if shadow:
		return _v(tmap["floor_shadow"][str(c)])
	return Vector2i(c, 0)


func _wall_tile(x: int, y: int) -> Vector2i:
	var below_open := not _wall(x, y + 1)
	var below2_open := not _wall(x, y + 2)
	if below_open or below2_open:
		var course := 1 if below_open else 0
		var edge := 0
		if not _wall(x - 1, y):
			edge |= 1
		if not _wall(x + 1, y):
			edge |= 2
		var style: String = styles[y][x]
		var r := _hash(x, y, 7)
		var variant := 0
		var moss_chance: int = {"b": 220, "o": 200, "a": 50, "r": 60}[style]
		if r < moss_chance:
			variant = 3
		elif r < moss_chance + 90:
			variant = 2
		elif r < moss_chance + 400:
			variant = 1
		return _v(tmap["face_styles"][style]["%d_%d_%d" % [course, variant, edge]])
	return _wall_top_tile(x, y, false)


func _wall_top_tile(x: int, y: int, as_lintel: bool) -> Vector2i:
	var mask := 0
	var bits := [[0, -1, 1], [1, 0, 2], [0, 1, 4], [-1, 0, 8],
		[1, -1, 16], [1, 1, 32], [-1, 1, 64], [-1, -1, 128]]
	for b in bits:
		var nx: int = x + b[0]
		var ny: int = y + b[1]
		var wall := _wall(nx, ny)
		if as_lintel:
			# the lintel continues the wall over the passage: it rests on the
			# arch / door below and joins the lintel cell beside it
			wall = wall or lintels.has(Vector2i(nx, ny)) or b[1] == 1
		if wall:
			mask |= b[2]
	return _v(tmap["wall_top"][str(mask)])


func _rug_tile(x: int, y: int) -> Vector2i:
	var n := _mat(x, y - 1) == "r"
	var s := _mat(x, y + 1) == "r"
	var wst := _mat(x - 1, y) == "r"
	var e := _mat(x + 1, y) == "r"
	var key := ("n" if not n else ("s" if not s else "")) + ("w" if not wst else ("e" if not e else ""))
	if key == "":
		key = "c"
	return _v(tmap["rug"][key])


func _inlay_tile(x: int, y: int) -> Vector2i:
	var mask := 0
	if _mat(x, y - 1) != "i":
		mask |= 1
	if _mat(x + 1, y) != "i":
		mask |= 2
	if _mat(x, y + 1) != "i":
		mask |= 4
	if _mat(x - 1, y) != "i":
		mask |= 8
	return _v(tmap["inlay"][str(mask)])


func _water_tile(x: int, y: int) -> Vector2i:
	var mask := 0
	if _ch(x, y - 1) != "=":
		mask |= 1
	if _ch(x + 1, y) != "=":
		mask |= 2
	if _ch(x, y + 1) != "=":
		mask |= 4
	if _ch(x - 1, y) != "=":
		mask |= 8
	return _v(tmap["water"][str(mask)])


func _riser_tile(x: int, y: int) -> Vector2i:
	var edge := 0
	if not "!|".contains(_ch(x - 1, y)):
		edge |= 1
	if not "!|".contains(_ch(x + 1, y)):
		edge |= 2
	return _v(tmap["riser"][str(edge)])


func _balustrade_tile(x: int, y: int) -> Vector2i:
	var mask := 0
	if "!|".contains(_ch(x, y - 1)):
		mask |= 1
	if "!|".contains(_ch(x + 1, y)):
		mask |= 2
	if "!|".contains(_ch(x, y + 1)):
		mask |= 4
	if "!|".contains(_ch(x - 1, y)):
		mask |= 8
	return _v(tmap["balustrade"][str(mask)])


# ---------------------------------------------------------------------- dungeon
func _build_dungeon(specs: Array, paths: Array) -> void:
	var root := Node2D.new()
	root.name = "Dungeon"
	root.y_sort_enabled = true
	for i in specs.size():
		var scene: PackedScene = ResourceLoader.load(paths[i], "", ResourceLoader.CACHE_MODE_REPLACE)
		var inst: Node2D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		inst.position = Vector2(int(specs[i]["rect"][0]), int(specs[i]["rect"][1])) * TILE
		root.add_child(inst)
		inst.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, "res://Scenes/Rooms/Dungeon.tscn")
	assert(err == OK, "save failed for Dungeon.tscn")
	root.free()
	print("built res://Scenes/Rooms/Dungeon.tscn")
