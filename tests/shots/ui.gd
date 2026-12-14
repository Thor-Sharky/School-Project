extends RefCounted
## Screenshot setup for Stage 7 UI. SCENARIO = menu | options | controls |
## hud | dialog | pause | pause_options (scene Main or MainMenu as needed).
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


func _wait(tree: SceneTree, frames: int) -> void:
	for i in frames:
		await tree.process_frame
