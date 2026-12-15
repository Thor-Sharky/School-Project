extends RefCounted
## Screenshot setup for Stage 7 UI. SCENARIO = menu | options | controls |
## hud | dialog | pause | pause_options (scene Main or MainMenu as needed).
## Version 2: map | boss | boss_fight | damage | saved | debug | occlusion | prompt (Main).
## NO_OBJECTIVE=1 hides the objective panel.
func run(tree: SceneTree, scene: Node) -> void:
	await tree.process_frame
	var scenario := OS.get_environment("SCENARIO")
	match scenario:
		"options":
			await _wait(tree, 90)
			scene.options_button.pressed.emit()
		"controls":
			await _wait(tree, 90)
			scene.controls_button.pressed.emit()
		"menu":
			await _wait(tree, 120)
		"hud":
			GameState.add_coins(27)
			GameState.add_key("iron")
			scene.player.health.take_damage(4)
			await _wait(tree, 30)
			Events.show_message("Locked. Needs the Gold Key.")
			await _wait(tree, 20)
		"dialog":
			await _wait(tree, 10)
			var sign: Node2D = scene.dungeon.find_child("Sign_7_12", true, false)
			scene.player.global_position = sign.global_position + Vector2(0, 14)
			await _wait(tree, 40)
		"pause":
			await _wait(tree, 30)
			scene.pause_menu.open()
		"pause_options":
			await _wait(tree, 30)
			scene.pause_menu.open()
			await _wait(tree, 5)
			scene.pause_menu.options_button.pressed.emit()
		"map":
			await _wait(tree, 10)
			for id in ["Room01_Start", "Room02_SlimeCavern", "Room03_BoneHall"]:
				GameState.mark_visited(id)
			GameState.add_key("iron")
			var hall: Room = scene.dungeon.get_node("Room03_BoneHall")
			scene.player.global_position = hall.global_position + Vector2(40 * 16, 20 * 16)
			await _wait(tree, 60)
			scene.map_screen.open()
			await _wait(tree, 10)
		"boss":
			await _wait(tree, 10)
			var seal: ArenaSeal = tree.get_first_node_in_group("arena_seals")
			if seal == null:
				for n in scene.dungeon.find_children("*", "Node2D", true, false):
					if n is ArenaSeal:
						seal = n
			scene.player.global_position = seal.global_position + Vector2(0, 60)
			await _wait(tree, 60)
			seal.engage()
			await _wait(tree, 50)
			var boss: Node = scene.hud.boss
			boss.health.take_damage(6)
			await _wait(tree, 8)
		"boss_fight":
			# the knight inside the stair hall, the Warden awake and coming down
			await _wait(tree, 10)
			var seal2: ArenaSeal = null
			for n in scene.dungeon.find_children("*", "Node2D", true, false):
				if n is ArenaSeal:
					seal2 = n
			scene.player.global_position = seal2.global_position + Vector2(0, -56)
			scene.player.facing = Vector2.UP
			await _wait(tree, 30)
			seal2.engage()
			await _wait(tree, int(OS.get_environment("WAIT")) if OS.get_environment("WAIT") != "" else 70)
			scene.hud.boss.health.take_damage(4)
			await _wait(tree, 8)
		"damage":
			await _wait(tree, 20)
			scene.player.health.take_damage(1)
			scene.hud.show_damage_marker(Vector2(1, -0.4))
			await _wait(tree, 6)
		"saved":
			await _wait(tree, 40)
			scene.hud.show_save_notice()
			await _wait(tree, 20)
		"debug":
			await _wait(tree, 10)
			var hall2: Room = scene.dungeon.get_node("Room03_BoneHall")
			scene.player.global_position = hall2.global_position + Vector2(62 * 16, 22 * 16)
			await _wait(tree, 60)
			scene.debug_overlay.set_shown(true)
			await _wait(tree, 40)
		"occlusion":
			await _wait(tree, 10)
			var target := OS.get_environment("PROP")
			var prop: Node2D = scene.dungeon.find_child(target, true, false)
			scene.player.global_position = prop.global_position + Vector2(0, -7)
			await _wait(tree, 70)
		"prompt":
			await _wait(tree, 10)
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_F
			Settings.rebind("interact", "key", ev)
			var chest: Node2D = scene.dungeon.find_child(OS.get_environment("PROP"), true, false)
			scene.player.global_position = chest.global_position + Vector2(0, 16)
			scene.player.facing = Vector2.UP
			await _wait(tree, 70)
	# NO_OBJECTIVE=1: hide the objective panel (warping skips the story, so it
	# would still show the first room's objective)
	if OS.get_environment("NO_OBJECTIVE") == "1" and scene.get("hud") != null:
		scene.hud.set("_objective_poll", 999.0)
		scene.hud.objective_panel.hide()
		await _wait(tree, 1)


func _wait(tree: SceneTree, frames: int) -> void:
	for i in frames:
		await tree.process_frame
