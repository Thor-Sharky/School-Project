extends "res://tests/test_case.gd"
## Stage 6: coins, hearts, keys, loot drops, chests, locked doors, the
## room-clear gate, the reward key, the exit (victory) and game over.
## Walks the intended route: cavern key -> iron door -> clear the hall -> gate ->
## vault (gold key) -> gold door -> exit.

var main: Node
var player: Player


func run() -> void:
	_test_game_state()
	main = await load_scene("res://Main.tscn")
	main.auto_advance = false
	player = main.player
	_test_wiring()
	await _test_coin_pickup()
	await _test_airborne_and_heart()
	await _test_loot_drops()
	await _test_urn_drop()
	await _test_iron_door_and_reward_key()
	await _test_gate()
	await _test_vault_chests()
	await _test_gold_door()
	await _test_victory()
	await unload_scene(main)
	await _test_game_over()


# ------------------------------------------------------------------ helpers
func _room(id: String) -> Room:
	for r in main.rooms:
		if r.room_id == id:
			return r
	return null


## Teleports the player into `room` at tile `cell` (feet near the tile bottom),
## the same end state as a finished room transition.
func _warp(room: Room, cell: Vector2i, activate: bool = false) -> void:
	main.current_room.set_active(false)
	player.velocity = Vector2.ZERO
	player.global_position = room.global_position + Vector2(cell * 16) + Vector2(8, 14)
	main.current_room = room
	room.set_active(activate)
	main.camera.bounds = room.get_world_rect()
	main.camera.snap_to_target()
	await wait_physics(3)


func _pickups(room: Room, kind: int) -> Array:
	return room.entities.get_children().filter(func(n: Node) -> bool:
		return n is Pickup and n.kind == kind and not n.is_collected)


func _of_type(room: Room, script_path: String) -> Array:
	return room.entities.get_children().filter(func(n: Node) -> bool:
		return n.get_script() != null and n.get_script().resource_path == script_path)


func _kill_all(room: Room) -> void:
	for e in room.entities.get_children():
		if e is Enemy and not e.is_dead:
			e.health.take_damage(99)


func _hold(action: StringName, seconds: float) -> void:
	press(action)
	await wait_seconds(seconds)
	release_all()
	await wait_physics(2)


func _all_landed_on_floor(room: Room, items: Array) -> bool:
	for p in items:
		if not is_instance_valid(p) or p.is_collected:
			continue
		if p.is_airborne() or room.is_cell_solid(room.world_to_cell(p.global_position + Vector2(0, -2))):
			return false
	return true


# ------------------------------------------------------------------ tests
func _test_game_state() -> void:
	GameState.reset_run()
	GameState.add_coins(3)
	check_eq(GameState.coins, 3, "add_coins")
	check(not GameState.use_key("iron"), "use_key fails without a key")
	GameState.add_key("iron")
	check(GameState.has_key("iron") and not GameState.has_key("gold"), "add_key/has_key")
	check(GameState.use_key("iron") and not GameState.has_key("iron"), "use_key spends the key")
	check_eq(GameState.key_display_name("gold"), "Gold Key", "key display names")
	var won := [false]
	var cb := func() -> void: won[0] = true
	GameState.victory_reached.connect(cb)
	GameState.trigger_victory()
	GameState.trigger_victory()
	check(won[0] and GameState.victory and not GameState.run_active, "trigger_victory sets the flag and ends the run")
	GameState.victory_reached.disconnect(cb)
	GameState.reset_run()
	check(not GameState.victory and GameState.coins == 0 and GameState.keys.is_empty(), "reset_run clears progress")


func _test_wiring() -> void:
	var coins := 0
	var hearts := 0
	for r in main.rooms:
		coins += _pickups(r, Pickup.Kind.COIN).size()
		hearts += _pickups(r, Pickup.Kind.HEART).size()
	check_eq(coins, 15, "15 coins placed in the dungeon")
	check_eq(hearts, 3, "3 heart pickups placed")
	var cavern := _room("Room02_SlimeCavern")
	var hall := _room("Room03_BoneHall")
	check_eq(cavern.key_spawn_id, "iron", "slime cavern rewards the iron key")
	var doors: Array = _of_type(cavern, "res://Scripts/Items/door.gd") + _of_type(hall, "res://Scripts/Items/door.gd")
	var types := doors.map(func(d: Node) -> String: return d.door_type)
	types.sort()
	check_eq(types, ["gate", "gold", "iron"], "iron door, gate and gold door placed")
	check(doors.all(func(d: Node) -> bool: return d.collision_layer == 1 and not d.is_open), "doors start closed and solid (world layer)")
	var chests := _of_type(_room("Room04_Vault"), "res://Scripts/Items/chest.gd")
	check_eq(chests.size(), 3, "3 chests in the vault")
	var contents := chests.map(func(c: Node) -> String: return "%s:%s:%d" % [c.contents, c.key_id, c.coin_amount])
	contents.sort()
	check_eq(contents, ["coins::15", "heart::8", "key:gold:0"], "chest contents")
	check(chests.any(func(c: Node) -> bool: return c.ornate and c.contents == "key"), "gold key is in the ornate chest")
	var exits := _of_type(_room("Room05_Exit"), "res://Scripts/Items/exit_stairs.gd")
	check_eq(exits.size(), 1, "exit stairway placed in the final room")
	var coin: Pickup = _pickups(_room("Room01_Start"), Pickup.Kind.COIN)[0]
	check(coin.collision_layer == 128 and coin.collision_mask == 2, "pickups on the pickup layer, detecting the player")


func _test_coin_pickup() -> void:
	var start := _room("Room01_Start")
	await _warp(start, Vector2i(14, 19), true)
	var before := GameState.coins
	var coin_count := _pickups(start, Pickup.Kind.COIN).size()
	await _hold(&"move_right", 0.5)     # walks across the guard-room coin at (16, 19)
	await wait_physics(2)
	check_eq(GameState.coins, before + 1, "walking over a coin collects it")
	check_eq(_pickups(start, Pickup.Kind.COIN).size(), coin_count - 1, "collected coin removed")
	# magnet: a coin 20px away slides to the player
	var magnet_coin := Loot.spawn(player, Loot.COIN_SCENE, player.global_position + Vector2(20, 0))
	await wait_physics(40)
	check(not is_instance_valid(magnet_coin) or magnet_coin.is_collected, "nearby coins are pulled in by the magnet")
	check_eq(GameState.coins, before + 2, "magnet coin counted")


func _test_airborne_and_heart() -> void:
	var start := _room("Room01_Start")
	var coins := GameState.coins
	var popped := Loot.spawn(player, Loot.COIN_SCENE, player.global_position, Vector2.ZERO, 120.0)
	await wait_physics(3)
	check(is_instance_valid(popped) and popped.is_airborne() and not popped.is_collected, "airborne loot cannot be collected yet")
	await wait_seconds(1.0)
	check(GameState.coins == coins + 1, "loot is collectable after landing")
	# hearts are ignored at full health
	check(player.health.is_full(), "player at full health")
	var heart := Loot.spawn(player, Loot.HEART_SCENE, player.global_position)
	await wait_physics(10)
	check(is_instance_valid(heart) and not heart.is_collected, "heart not used up at full health")
	player.health.take_damage(2)
	var hp := player.health.current
	await wait_physics(5)
	check_eq(player.health.current, hp + 1, "heart restores 1 HP once hurt")
	check(not is_instance_valid(heart) or heart.is_collected, "heart consumed")
	player.health.heal(5)
	var far := Loot.spawn(player, Loot.HEART_SCENE, player.global_position + Vector2(0, 60))
	await wait_physics(2)
	check(is_instance_valid(far) and far.get_parent() == start.entities, "spawned loot lives in the room's Entities")


func _test_loot_drops() -> void:
	var cavern := _room("Room02_SlimeCavern")
	await _warp(cavern, Vector2i(30, 4))   # the landing, away from loot
	var slime: Enemy = cavern.entities.get_children().filter(func(n: Node) -> bool: return n is Slime)[0]
	slime.coin_drop_chance = 1.0
	slime.coin_drop_min = 3
	slime.coin_drop_max = 3
	slime.heart_drop_chance = 1.0
	var coins_before := _pickups(cavern, Pickup.Kind.COIN)
	var hearts_before := _pickups(cavern, Pickup.Kind.HEART)
	slime.health.take_damage(99)
	await wait_physics(2)
	var new_coins := _pickups(cavern, Pickup.Kind.COIN).filter(func(p: Node) -> bool: return not coins_before.has(p))
	var new_hearts := _pickups(cavern, Pickup.Kind.HEART).filter(func(p: Node) -> bool: return not hearts_before.has(p))
	check_eq(new_coins.size(), 3, "defeated enemy drops its coins")
	check_eq(new_hearts.size(), 1, "defeated enemy can drop a heart")
	check(new_coins.all(func(p: Pickup) -> bool: return p.is_airborne()), "drops pop out in an arc")
	await wait_seconds(1.5)
	check(_all_landed_on_floor(cavern, new_coins + new_hearts), "dropped loot lands on walkable floor")
	var zero: Enemy = cavern.entities.get_children().filter(func(n: Node) -> bool: return n is Slime and not n.is_dead)[0]
	zero.coin_drop_chance = 0.0
	zero.heart_drop_chance = 0.0
	var count := cavern.entities.get_child_count()
	zero.health.take_damage(99)
	await wait_physics(2)
	check(_pickups(cavern, Pickup.Kind.COIN).size() + _pickups(cavern, Pickup.Kind.HEART).size()
			== new_coins.size() + new_hearts.size() + coins_before.size() + hearts_before.size(), "0% drop chance drops nothing")
	check(cavern.entities.get_child_count() <= count, "no stray nodes spawned")


func _test_urn_drop() -> void:
	var cavern := _room("Room02_SlimeCavern")
	var urns := cavern.entities.get_children().filter(func(n: Node) -> bool: return n.has_signal("broken"))
	check(urns.size() > 0, "cavern has urns")
	var urn: Node = urns[0]
	urn.coin_drop_chance = 1.0
	urn.heart_drop_chance = 0.0
	var before := _pickups(cavern, Pickup.Kind.COIN).size()
	var hb := Hitbox.new()
	urn.get_node("Hurtbox").receive_hit(hb)
	hb.free()
	await wait_physics(2)
	check(urn.is_broken, "urn breaks")
	check(not cavern.is_cell_solid(cavern.world_to_cell(urn.global_position + Vector2(0, -2))), "smashed urn frees its nav cell")
	check_eq(_pickups(cavern, Pickup.Kind.COIN).size(), before + 1, "broken urn drops a coin")
	await wait_seconds(1.2)
	check(_all_landed_on_floor(cavern, _pickups(cavern, Pickup.Kind.COIN)), "urn loot lands on the floor")


func _test_iron_door_and_reward_key() -> void:
	var cavern := _room("Room02_SlimeCavern")
	var door: Node = _of_type(cavern, "res://Scripts/Items/door.gd")[0]
	GameState.keys.clear()
	# locked without a key
	await _warp(cavern, Vector2i(26, 4))
	player.global_position.x = door.global_position.x
	await _hold(&"move_up", 0.8)
	check(not door.is_open, "iron door stays shut without a key")
	check(player.global_position.y >= door.global_position.y + 5.0, "closed door blocks the player")
	check(door.last_message.contains("Iron Key"), "door explains which key it needs")
	check(main.hud.toast.visible and main.hud.toast_label.text == door.last_message,
			"the door's notice is shown by the HUD (screen space, not tinted by the dungeon light)")
	# clear the cavern -> the iron key drops at the K marker
	_kill_all(cavern)
	await wait_physics(2)
	check(cavern.is_cleared, "cavern cleared")
	await wait_seconds(2.0)
	var keys := _pickups(cavern, Pickup.Kind.KEY)
	check_eq(keys.size(), 1, "reward key appears when the room is cleared")
	if keys.is_empty():
		return
	var key: Pickup = keys[0]
	check_eq(key.key_id, "iron", "reward key is the iron key")
	check(key.global_position.distance_to(cavern.global_position + cavern.key_spawn_position) < 2.0, "key drops at the K marker")
	check(not key.is_airborne(), "key has landed")
	player.global_position = key.global_position + Vector2(0, 3)
	await wait_physics(4)
	check(GameState.has_key("iron"), "player picks up the iron key")
	# open the door with the key, then walk through into the hall
	player.global_position = door.global_position + Vector2(0, 30)
	await wait_physics(2)
	press("move_up")
	await wait_seconds(0.5)
	check(door.is_open, "iron door opens when the player bumps it holding the key")
	check(not GameState.has_key("iron"), "the key is used up")
	await wait_seconds(1.6)
	release_all()
	await wait_seconds(0.5)
	check(main.current_room == _room("Room03_BoneHall"), "walking through the open door reaches the Hall of Bones")


func _test_gate() -> void:
	var hall := _room("Room03_BoneHall")
	var doors := _of_type(hall, "res://Scripts/Items/door.gd")
	var gate: Node = doors.filter(func(d: Node) -> bool: return d.door_type == "gate")[0]
	check(not gate.is_open and not hall.is_cleared, "gate starts sealed")
	await _warp(hall, Vector2i(20, 4))
	player.global_position.x = gate.global_position.x
	await _hold(&"move_up", 0.8)
	check(not gate.is_open, "gate cannot be opened by bumping")
	check(gate.last_message.contains("Defeat") and Events.last_message == gate.last_message,
			"gate tells the player to defeat the monsters")
	_kill_all(hall)
	await wait_seconds(0.3)
	check(not gate.is_open, "gate waits a moment after the last enemy falls")
	await wait_seconds(1.2)
	check(gate.is_open, "gate opens once the hall is cleared")
	check(gate.get_node("CollisionShape2D").disabled, "open gate no longer blocks")
	press("move_up")
	await wait_seconds(2.0)
	release_all()
	await wait_seconds(0.5)
	check(main.current_room == _room("Room04_Vault"), "gate leads to the treasure vault")


func _test_vault_chests() -> void:
	var vault := _room("Room04_Vault")
	_kill_all(vault)
	await wait_physics(2)
	var chests := _of_type(vault, "res://Scripts/Items/chest.gd")
	var ornate: Node = chests.filter(func(c: Node) -> bool: return c.ornate)[0]
	var coin_chest: Node = chests.filter(func(c: Node) -> bool: return c.contents == "coins")[0]
	var heart_chest: Node = chests.filter(func(c: Node) -> bool: return c.contents == "heart")[0]
	# interact from far away does nothing
	await _warp(vault, Vector2i(16, 18))
	await wait_physics(2)
	check(player.interact_target == null and not player.prompt.visible, "no prompt with nothing in reach")
	await tap(&"interact")
	check(not ornate.is_open, "interact does nothing away from chests")
	# walk up to the ornate chest and press E
	player.global_position = ornate.global_position + Vector2(0, 30)
	await wait_physics(2)
	await _hold(&"move_up", 0.4)
	check(player.interact_target == ornate.interactable and player.prompt.text() == "Open",
			"'[E] Open' prompt shows next to a closed chest")
	await tap(&"interact")
	check(ornate.is_open, "pressing E opens the chest")
	await wait_physics(2)
	check(player.interact_target == null and not player.prompt.visible, "prompt hidden once opened")
	await wait_seconds(1.4)
	if not GameState.has_key("gold"):
		var keys := _pickups(vault, Pickup.Kind.KEY)
		check_eq(keys.size(), 1, "gold key popped out of the chest")
		if keys.size() > 0:
			check(_all_landed_on_floor(vault, keys), "key landed on the floor")
			player.global_position = keys[0].global_position + Vector2(0, 2)
			await wait_physics(4)
	check(GameState.has_key("gold"), "player collects the gold key")
	check_eq(ornate.sprite.animation, &"ornate_opened", "chest shows its opened frame")
	# coin chest: 15 coins burst out
	await _warp(vault, Vector2i(12, 6))   # away from the skeleton's drops and the coins
	var before := _pickups(vault, Pickup.Kind.COIN)
	coin_chest.open()
	await wait_seconds(0.4)
	var burst := _pickups(vault, Pickup.Kind.COIN).filter(func(p: Node) -> bool: return not before.has(p))
	check_eq(burst.size(), 15, "coin chest releases 15 coins")
	await wait_seconds(1.5)
	check(_all_landed_on_floor(vault, burst), "chest coins land on walkable floor")
	coin_chest.open()
	await wait_seconds(0.4)
	check_eq(_pickups(vault, Pickup.Kind.COIN).size(), before.size() + 15, "an open chest cannot be looted twice")
	var hearts := _pickups(vault, Pickup.Kind.HEART).size()
	heart_chest.open()
	await wait_seconds(0.4)
	check_eq(_pickups(vault, Pickup.Kind.HEART).size(), hearts + 1, "heart chest releases a heart")


func _test_gold_door() -> void:
	var hall := _room("Room03_BoneHall")
	var gold: Node = _of_type(hall, "res://Scripts/Items/door.gd").filter(func(d: Node) -> bool: return d.door_type == "gold")[0]
	check(GameState.has_key("gold"), "holding the gold key")
	await _warp(hall, Vector2i(82, 4))
	player.global_position.x = gold.global_position.x
	press("move_up")
	await wait_seconds(0.8)
	check(gold.is_open and not GameState.has_key("gold"), "gold door opens with the gold key")
	await wait_seconds(1.6)
	release_all()
	await wait_seconds(0.5)
	check(main.current_room == _room("Room05_Exit"), "gold door leads to the Gate of Dawn")


func _test_victory() -> void:
	var exit_room := _room("Room05_Exit")
	_kill_all(exit_room)
	await wait_physics(2)
	var stairs: Node = _of_type(exit_room, "res://Scripts/Items/exit_stairs.gd")[0]
	var results := []
	main.game_finished.connect(func(won: bool) -> void: results.append(won))
	await _warp(exit_room, Vector2i(38, 5))
	player.global_position.x = stairs.global_position.x
	press("move_up")
	await wait_seconds(1.2)
	release_all()
	check(stairs.triggered, "stepping onto the stairs triggers the exit")
	check(GameState.victory, "victory flag set")
	check_eq(results, [true], "game_finished(won=true) emitted once")
	check(not player.controls_enabled, "controls locked during the victory walk-out")
	check(main.finished, "run marked finished")


func _test_game_over() -> void:
	main = await load_scene("res://Main.tscn")
	main.auto_advance = false
	player = main.player
	check(not GameState.victory and GameState.run_active, "a new run resets the victory flag")
	var results := []
	main.game_finished.connect(func(won: bool) -> void: results.append(won))
	player.health.take_damage(99)
	await wait_seconds(2.5)
	check(player.is_dead(), "player dies at 0 HP")
	check_eq(results, [false], "game_finished(won=false) emitted on death")
	check(not GameState.run_active, "run timer stops on death")
	await unload_scene(main)
