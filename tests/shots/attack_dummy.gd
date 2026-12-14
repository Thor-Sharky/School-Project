extends RefCounted
## Screenshot setup: knight swinging at the training dummy.
func run(tree: SceneTree, scene: Node) -> void:
	var player: Player = scene.get_node("Entities/Player")
	var dummy: Node2D = scene.get_node("Entities/TrainingDummy")
	player.global_position = dummy.global_position + Vector2(-18, 0)
	player.facing = Vector2.RIGHT
	for i in 3:
		await tree.physics_frame
	var ev := InputEventAction.new()
	ev.action = &"attack"
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 9:
		await tree.physics_frame
