extends RefCounted
## Screenshot setup: teleport the knight into a room (ROOM env var) at tile (TX, TY);
## ACTIVE=1 wakes the room's enemies. NO_OBJECTIVE=1 hides the objective panel
## (after a teleport it still shows the first room's objective).
## ATTACK=<up|down|left|right> swings the sword that way and waits ATTACK_FRAMES
## physics frames (attacks are input events, so `hold=attack` cannot start one).
func run(tree: SceneTree, scene: Node) -> void:
	await tree.process_frame
	var id := OS.get_environment("ROOM")
	var tx := int(OS.get_environment("TX"))
	var ty := int(OS.get_environment("TY"))
	for r in scene.rooms:
		if r.room_id == id:
			scene.current_room.set_active(false)
			scene.current_room = r
			scene.player.global_position = r.global_position + Vector2(tx * 16 + 8, ty * 16 + 12)
			scene.camera.bounds = r.get_world_rect()
			scene.camera.snap_to_target()
			r.set_active(OS.get_environment("ACTIVE") == "1")
			scene.room_entered.emit(r)          # room-name banner
	for i in 20:
		await tree.physics_frame
	var attack_dir := OS.get_environment("ATTACK")
	if attack_dir != "":
		Input.action_press("move_" + attack_dir)
		var ev := InputEventAction.new()
		ev.action = &"attack"
		ev.pressed = true
		Input.parse_input_event(ev)
		await tree.physics_frame
		var up := InputEventAction.new()
		up.action = &"attack"
		Input.parse_input_event(up)
		for i in int(OS.get_environment("ATTACK_FRAMES")):
			await tree.physics_frame
		Input.action_release("move_" + attack_dir)
	if OS.get_environment("NO_OBJECTIVE") == "1":
		scene.hud.set("_objective_poll", 999.0)
		scene.hud.objective_panel.hide()
