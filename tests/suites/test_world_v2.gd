extends "res://tests/test_case.gd"
## v2 world: the save file (versioned, atomic, corrupt/newer files refused),
## the interaction prompt, shrines (heal + save, refused near monsters),
## loading a save (the world remembers), death -> "Rise at the shrine", the
## lever shortcut, the storeroom brazier puzzle + heart container, the
## cracked secret wall, and the Bone Warden's arena lock + sealed exit.

var main: Node
var player: Player


func run() -> void:
	_test_save_file()
	_test_state_round_trip()
	main = await load_scene("res://Main.tscn")
	main.auto_advance = false
	player = main.player
	await _test_interaction()
	await _test_shrine()
	await _test_shortcut()
	await _test_brazier_puzzle()
	await _test_cracked_wall()
	await _test_boss_arena()
	await unload_scene(main)
	await _test_restore()
	await _test_rise_screen()
	await _test_menu_continue()
	SaveGame.erase()


# ------------------------------------------------------------------ helpers
func _room(id: String) -> Room:
	for r in main.rooms:
		if r.room_id == id:
			return r
	return null


func _warp(room: Room, cell: Vector2i, activate: bool = false) -> void:
	main.current_room.set_active(false)
	player.velocity = Vector2.ZERO
	player.global_position = room.global_position + Vector2(cell * 16) + Vector2(8, 14)
	main.current_room = room
	room.set_active(activate)
	main.camera.bounds = room.get_world_rect()
	main.camera.snap_to_target()
	await wait_physics(3)


func _of_type(room: Room, script_path: String) -> Array:
	return room.entities.get_children().filter(func(n: Node) -> bool:
		return n.get_script() != null and n.get_script().resource_path == script_path)


func _one(room: Room, script_path: String) -> Node:
	var all := _of_type(room, script_path)
	return all[0] if not all.is_empty() else null


func _hold(action: StringName, seconds: float) -> void:
	press(action)
	await wait_seconds(seconds)
	release_all()
	await wait_physics(2)


# --------------------------------------------------------------- save file
func _test_save_file() -> void:
	SaveGame.erase()
	check(SaveGame.read().is_empty() and SaveGame.last_error == "", "no save: read() is empty, no error")
	check(not SaveGame.has_save(), "has_save() is false without a file")
	check(SaveGame.write({"coins": 3}), "write() succeeds")
	check(FileAccess.file_exists(SaveGame.path), "save file written")
	check(not FileAccess.file_exists(SaveGame.path + ".tmp"), "temporary file replaced the old one (atomic write)")
	var raw = JSON.parse_string(FileAccess.get_file_as_string(SaveGame.path))
	check(raw is Dictionary and int(raw["format"]) == SaveGame.FORMAT and raw.has("game_version"),
			"file carries a format version and the game version")
	check_eq(int(SaveGame.read().get("coins", -1)), 3, "state reads back")
	# corrupt
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	check(SaveGame.read().is_empty() and SaveGame.last_error == "corrupt", "corrupt file is ignored")
	check(SaveGame.error_message() != "", "corrupt file gets a readable notice")
	# newer format
	f = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": SaveGame.FORMAT + 1, "state": {"coins": 1}}))
	f.close()
	check(SaveGame.read().is_empty() and SaveGame.last_error == "newer", "file from a newer version is ignored")
	# interrupted save: only the temporary file exists
	SaveGame.erase()
	f = FileAccess.open(SaveGame.path + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": SaveGame.FORMAT, "state": {"coins": 9}}))
	f.close()
	check_eq(int(SaveGame.read().get("coins", -1)), 9, "a save interrupted before the rename is recovered")
	SaveGame.erase()
	check(not FileAccess.file_exists(SaveGame.path + ".tmp"), "erase() removes both files")


func _test_state_round_trip() -> void:
	GameState.reset_run()
	GameState.add_coins(7)
	GameState.add_key("gold")
	GameState.set_flag("shortcut_open")
	GameState.remember("Room04_Vault/Entities/Chest_3_12", "open")
	GameState.bonus_hearts = 1
	GameState.deaths = 2
	GameState.shrine_id = "Room01_Start/Entities/Shrine_18_24"
	GameState.enemies_defeated = 4
	var text := JSON.stringify(GameState.to_dict())
	GameState.reset_run()
	check(GameState.coins == 0 and not GameState.has_flag("shortcut_open"), "reset_run clears the run")
	GameState.from_dict(JSON.parse_string(text))
	check_eq(GameState.coins, 7, "coins survive JSON")
	check(GameState.has_key("gold") and GameState.key_count("gold") == 1, "keys survive JSON")
	check(GameState.has_flag("shortcut_open"), "flags survive JSON")
	check_eq(GameState.recall("Room04_Vault/Entities/Chest_3_12"), "open", "world memory survives JSON")
	check(GameState.bonus_hearts == 1 and GameState.deaths == 2 and GameState.enemies_defeated == 4,
			"statistics survive JSON")
	check(GameState.run_saved, "a restored run counts as saved")
	GameState.from_dict({"coins": "lots", "keys": 5, "flags": "x", "world": [], "bonus_hearts": 99})
	check(GameState.coins == 0 and GameState.keys.is_empty() and GameState.bonus_hearts == 10,
			"hand-edited garbage values are sanitised")
	GameState.reset_run()


# -------------------------------------------------------------- interaction
func _test_interaction() -> void:
	var start := _room("Room01_Start")
	var tablet: Node = _one(start, "res://Scripts/Environment/tablet.gd")
	check(tablet != null, "a lore tablet stands in the knight's cell")
	await wait_physics(3)
	check(player.interact_target == null, "nothing to use at the spawn point")
	var opened := []
	var closed := []
	var on_open := func(text: String, _s: Node) -> void: opened.append(text)
	var on_close := func(_s: Node) -> void: closed.append(true)
	Events.dialog_opened.connect(on_open)
	Events.dialog_closed.connect(on_close)
	await _warp(start, Vector2i(8, 8))
	check(player.interact_target == tablet.interactable, "the tablet becomes the interaction target")
	check(player.prompt.visible and player.prompt.text() == "Read", "prompt says 'Read'")
	await tap(&"interact")
	check(tablet.is_reading and opened.size() == 1 and opened[0].contains("Warden"), "E reads the tablet")
	await tap(&"interact")
	check(not tablet.is_reading and closed.size() == 1, "E again closes it")
	await tap(&"interact")
	await _warp(start, Vector2i(5, 8))
	await wait_physics(3)
	check(not tablet.is_reading and closed.size() == 2, "walking away closes the text")
	check(not player.prompt.visible, "prompt disappears out of reach")
	Events.dialog_opened.disconnect(on_open)
	Events.dialog_closed.disconnect(on_close)


# ------------------------------------------------------------------ shrines
func _test_shrine() -> void:
	var start := _room("Room01_Start")
	var shrine: Shrine = _one(start, "res://Scripts/Environment/shrine.gd")
	check(shrine != null and not shrine.is_lit, "Shrine 1 waits in the guard room, dormant")
	check(shrine.memory_id.begins_with("Room01_Start/"), "shrine has a stable id (%s)" % shrine.memory_id)
	SaveGame.erase()
	player.health.take_damage(3)
	await _warp(start, Vector2i(18, 25))
	check(player.interact_target == shrine.interactable and player.prompt.text() == "Pray", "prompt says 'Pray'")
	await tap(&"interact")
	check(player.health.is_full(), "praying heals to full")
	check(shrine.is_lit, "the shrine lights up")
	check(SaveGame.has_save(), "praying writes the save")
	check_eq(str(SaveGame.read().get("shrine", "")), shrine.memory_id, "the save remembers this shrine")
	check(GameState.run_saved, "the run now has a save")
	check(Events.last_message.contains("saved"), "HUD confirms 'Progress saved'")
	# refused while a monster hunts the knight nearby
	var slime: Enemy = start.entities.get_children().filter(func(n: Node) -> bool: return n is Slime)[0]
	slime.global_position = shrine.global_position + Vector2(60, 30)
	slime.active = true
	slime.aggro = true
	player.health.take_damage(1)
	await wait_physics(2)
	check(not shrine.pray(player), "praying is refused with a monster near")
	check(not player.health.is_full() and Events.last_message.contains("cannot pray"), "and it says why")
	slime.health.take_damage(99)
	await wait_seconds(1.0)
	check(shrine.pray(player) and player.health.is_full(), "praying works again once it is gone")
	await wait_seconds(0.5)


# ----------------------------------------------------------------- shortcut
func _test_shortcut() -> void:
	var start := _room("Room01_Start")
	var hall := _room("Room03_BoneHall")
	var door: Node = _of_type(start, "res://Scripts/Items/door.gd").filter(
			func(d: Node) -> bool: return d.door_type == "lever")[0]
	var lever: Node = _one(start, "res://Scripts/Environment/lever.gd")
	check(lever != null and not door.is_open, "the old stair is barred by a lever gate")
	await _warp(start, Vector2i(1, 10))
	await _hold(&"move_up", 0.6)
	check(not door.is_open and door.last_message.contains("other side"), "from the cells: 'Barred. The lever must be on the other side.'")
	await _warp(start, Vector2i(2, 4))
	check(player.interact_target == lever.interactable and player.prompt.text() == "Pull", "prompt says 'Pull'")
	await tap(&"interact")
	await wait_seconds(0.5)
	check(lever.is_pulled and GameState.has_flag("shortcut_open"), "pulling sets the shortcut flag")
	check(door.is_open and door.get_node("CollisionShape2D").disabled, "the portcullis rises")
	check_eq(GameState.recall(door.memory_id), "open", "the open gate is remembered")
	# the whole shortcut: from the ossuary down to the cells
	await _warp(hall, Vector2i(1, 24))
	press("move_down")
	await wait_seconds(3.6)
	release_all()
	await wait_seconds(0.6)
	check(main.current_room == start, "the forgotten stair leads from the Hall of Bones to the cells")
	check(player.global_position.y > door.global_position.y, "and through the open gate")


# ------------------------------------------------------------ brazier puzzle
func _test_brazier_puzzle() -> void:
	var cistern := _room("Room02_SlimeCavern")
	var braziers: Array = _of_type(cistern, "res://Scripts/Environment/puzzle_brazier.gd")
	check_eq(braziers.size(), 3, "three sun braziers in the storeroom")
	var reward: Pickup = cistern.entities.get_children().filter(
			func(n: Node) -> bool: return n is Pickup and n.kind == Pickup.Kind.CONTAINER)[0]
	check(reward.is_hidden(), "the heart container is hidden until solved")
	var b0: PuzzleBrazier = braziers[0]
	await _warp(cistern, Vector2i(b0.position / 16.0) + Vector2i(1, 1))
	check(player.interact_target == b0.interactable and player.prompt.text() == "Light", "prompt says 'Light'")
	await tap(&"interact")
	check(b0.is_lit, "E lights a brazier")
	await wait_seconds(b0.burn_time - b0.low_time + 0.2)
	check(b0.is_lit and b0.sprite.animation == &"brazier_low", "its flame sinks before it goes out")
	await wait_seconds(b0.low_time)
	check(not b0.is_lit and b0.interactable.enabled, "it goes out and can be lit again")
	check(not GameState.has_flag("puzzle_storeroom"), "one at a time does not solve it")
	var max_before := player.health.max_health
	for b in braziers:
		b.light_up()
	check(GameState.has_flag("puzzle_storeroom"), "all three burning together solve it")
	check(braziers.all(func(b: PuzzleBrazier) -> bool: return b.solved), "the solved braziers burn for good")
	await wait_seconds(b0.burn_time + 0.5)
	check(braziers.all(func(b: PuzzleBrazier) -> bool: return b.is_lit), "and never go out")
	check(not reward.is_hidden(), "the heart container appears")
	var reward_id := reward.memory_id
	player.global_position = reward.global_position + Vector2(0, 2)
	await wait_physics(6)
	check_eq(player.health.max_health, max_before + 1, "a heart container adds a heart")
	check(player.health.is_full() and GameState.bonus_hearts == 1, "and fills them all")
	check_eq(GameState.recall(reward_id), "taken", "the container is remembered as taken")


# -------------------------------------------------------------- secret wall
func _test_cracked_wall() -> void:
	var hall := _room("Room03_BoneHall")
	var wall: Node = _one(hall, "res://Scripts/Environment/cracked_wall.gd")
	check(wall != null and not wall.is_broken, "a cracked wall in the north aisle")
	var cell := Vector2i(35, 12)
	check(hall.is_cell_solid(cell), "the cracked wall blocks the path grid")
	await _warp(hall, Vector2i(35, 13))
	player.global_position.x = wall.global_position.x
	player.facing = Vector2.UP
	await _hold(&"move_up", 0.15)
	for i in 3:
		await tap(&"attack")
		await wait_seconds(0.55)
	check(wall.is_broken, "three sword hits break it")
	check(wall.get_node("CollisionShape2D").disabled and not hall.is_cell_solid(cell), "the opening is free (body and path grid)")
	check_eq(GameState.recall(wall.memory_id), "broken", "the broken wall is remembered")
	await _hold(&"move_up", 1.0)
	check(player.global_position.y < wall.global_position.y - 20.0, "the knight walks into the alcove")


# --------------------------------------------------------------- boss arena
func _test_boss_arena() -> void:
	var gate := _room("Room05_Exit")
	var seal: ArenaSeal = _one(gate, "res://Scripts/Environment/arena_seal.gd")
	var exit: Node = _one(gate, "res://Scripts/Items/exit_stairs.gd")
	var boss: BoneWarden = gate.entities.get_children().filter(func(n: Node) -> bool: return n is BoneWarden)[0]
	check(seal != null and not seal.is_sealed, "the arena ward is down")
	check(exit.is_sealed, "the exit is sealed while the Warden stands")
	check(boss.dormant, "the Warden waits, dormant")
	var started := []
	var on_start := func(b: Node) -> void: started.append(b)
	Events.boss_started.connect(on_start)
	# the antechamber: the Warden ignores the knight down here
	await _warp(gate, Vector2i(38, 22), true)
	await wait_seconds(1.2)
	check(boss.dormant and not boss.aggro and not seal.is_sealed, "nothing happens in the antechamber")
	await _warp(gate, Vector2i(38, 12), true)
	await wait_physics(3)
	check(seal.is_sealed and not seal.get_node("CollisionShape2D").disabled, "climbing in raises the ward")
	check(not boss.dormant and boss.aggro, "the Warden awakens")
	check_eq(started.size(), 1, "boss_started fires once")
	player.hurtbox.invulnerable = true
	await _hold(&"move_down", 1.5)
	check(player.global_position.y < seal.global_position.y - 4.0, "the ward keeps the knight in")
	boss.health.take_damage(999)
	await wait_seconds(0.4)
	check(GameState.has_flag("boss_defeated"), "the Warden's death is a world flag")
	await wait_seconds(1.5)
	check(not seal.is_sealed and seal.get_node("CollisionShape2D").disabled, "the ward fades after the Warden falls")
	check(not exit.is_sealed, "the seal on the exit breaks")
	player.hurtbox.invulnerable = false
	Events.boss_started.disconnect(on_start)


# ------------------------------------------------------------------ restore
func _test_restore() -> void:
	# A fresh run: change the world, save at Shrine 1, change more, then load.
	SaveGame.erase()
	main = await load_scene("res://Main.tscn")
	main.auto_advance = false
	player = main.player
	var start := _room("Room01_Start")
	var cistern := _room("Room02_SlimeCavern")
	var vault := _room("Room04_Vault")
	var gate := _room("Room05_Exit")
	var chests: Array = _of_type(vault, "res://Scripts/Items/chest.gd")
	var coin_chest: Node = chests.filter(func(c: Node) -> bool: return c.contents == "coins")[0]
	var heart_chest: Node = chests.filter(func(c: Node) -> bool: return c.contents == "heart")[0]
	var ornate: Node = chests.filter(func(c: Node) -> bool: return c.ornate)[0]
	var iron: Node = _of_type(cistern, "res://Scripts/Items/door.gd")[0]
	var slime_names := cistern.entities.get_children().filter(func(n: Node) -> bool: return n is Slime).map(
			func(n: Node) -> String: return n.name)
	var victim: Enemy = cistern.entities.get_node(NodePath(slime_names[0]))
	var placed_coin: Pickup = start.entities.get_children().filter(
			func(n: Node) -> bool: return n is Pickup and n.kind == Pickup.Kind.COIN)[0]
	var coin_name := placed_coin.name
	var boss: Enemy = gate.entities.get_children().filter(func(n: Node) -> bool: return n is BoneWarden)[0]
	var boss_name := boss.name
	coin_chest.open()
	ornate.open()                          # the gold key pops out but is never picked up
	iron.open()
	victim.health.take_damage(99)
	placed_coin.global_position = player.global_position
	GameState.set_flag("shortcut_open")
	boss.health.take_damage(999)
	await wait_seconds(1.2)
	check(not is_instance_valid(placed_coin) or placed_coin.is_collected, "coin collected before saving")
	var shrine: Shrine = _one(start, "res://Scripts/Environment/shrine.gd")
	check(shrine.pray(player), "saved at Shrine 1")
	var coins_at_save := GameState.coins
	heart_chest.open()                     # after the save: must be forgotten
	GameState.add_coins(50)
	await wait_seconds(0.3)
	await unload_scene(main)

	SaveGame.pending = SaveGame.read()
	main = await load_scene("res://Main.tscn")
	main.auto_advance = false
	player = main.player
	await wait_physics(3)
	start = _room("Room01_Start")
	cistern = _room("Room02_SlimeCavern")
	vault = _room("Room04_Vault")
	gate = _room("Room05_Exit")
	shrine = _one(start, "res://Scripts/Environment/shrine.gd")
	check(SaveGame.pending.is_empty(), "the pending save is consumed")
	check(player.global_position.distance_to(shrine.spawn_point()) < 2.0, "the knight rises at the shrine")
	check(main.current_room == start, "in the shrine's room")
	check(shrine.is_lit, "the shrine is still lit")
	check_eq(GameState.coins, coins_at_save, "coins return to the saved amount")
	chests = _of_type(vault, "res://Scripts/Items/chest.gd")
	coin_chest = chests.filter(func(c: Node) -> bool: return c.contents == "coins")[0]
	heart_chest = chests.filter(func(c: Node) -> bool: return c.contents == "heart")[0]
	ornate = chests.filter(func(c: Node) -> bool: return c.ornate)[0]
	check(coin_chest.is_open and coin_chest.sprite.animation == &"wood_opened", "a chest opened before the save stays open")
	check(not heart_chest.is_open, "a chest opened after the save is closed again")
	await wait_physics(2)
	var keys := vault.entities.get_children().filter(func(n: Node) -> bool:
		return n is Pickup and n.kind == Pickup.Kind.KEY)
	check(ornate.is_open and keys.size() == 1, "the gold key left in the opened chest is still there")
	check(_of_type(cistern, "res://Scripts/Items/door.gd")[0].is_open, "an opened door stays open")
	check(not cistern.entities.has_node(NodePath(slime_names[0])), "a monster killed before the save stays dead")
	check(cistern.entities.has_node(NodePath(slime_names[1])), "the others are back")
	check_eq(cistern.get_alive_enemy_count(), 6, "6 of the cistern's 7 monsters remain")
	check(not start.entities.has_node(NodePath(coin_name)), "a coin taken before the save is gone")
	var lever_door: Node = _of_type(start, "res://Scripts/Items/door.gd").filter(
			func(d: Node) -> bool: return d.door_type == "lever")[0]
	check(lever_door.is_open and _one(start, "res://Scripts/Environment/lever.gd").is_pulled,
			"the shortcut stays open")
	check(not gate.entities.has_node(NodePath(boss_name)), "the defeated Warden stays defeated")
	check(not _one(gate, "res://Scripts/Items/exit_stairs.gd").is_sealed, "and the exit stays unsealed")
	check(_one(gate, "res://Scripts/Environment/arena_seal.gd").is_done, "the arena ward never rises again")
	# death: the counter survives rising at the shrine
	player.health.take_damage(99)
	await wait_seconds(2.5)
	check_eq(GameState.deaths, 1, "deaths are counted")
	check_eq(int(SaveGame.read().get("deaths", 0)), 1, "and written into the save")
	await unload_scene(main)


func _test_rise_screen() -> void:
	GameState.run_saved = true
	var screen: Node = await load_scene("res://Scenes/UI/GameOver.tscn")
	check_eq(screen.retry_button.text, "Rise at the Shrine", "after a save, death offers 'Rise at the Shrine'")
	check_eq(screen.title.text, "YOU FELL", "the death screen says 'You Fell'")
	await unload_scene(screen)
	GameState.run_saved = false
	screen = await load_scene("res://Scenes/UI/GameOver.tscn")
	check_eq(screen.retry_button.text, "Try Again", "without a save it offers a new try")
	await unload_scene(screen)


func _test_menu_continue() -> void:
	check(SaveGame.has_save(), "a save exists")
	var menu: Node = await load_scene("res://Scenes/MainMenu/MainMenu.tscn")
	await wait_frames(2)
	check(menu.continue_button.visible and menu.continue_button.has_focus(), "Continue shows (focused) when a save exists")
	await unload_scene(menu)
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	menu = await load_scene("res://Scenes/MainMenu/MainMenu.tscn")
	await wait_frames(2)
	check(not menu.continue_button.visible, "an unreadable save hides Continue")
	check(menu.hint.text.contains("could not be read"), "and the menu says why")
	await unload_scene(menu)
	await load_scene("res://Scenes/UI/GameOver.tscn")   # leave a harmless scene behind
