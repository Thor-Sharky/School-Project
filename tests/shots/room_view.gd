extends RefCounted
## Screenshot setup: teleport the knight into a room (ROOM env var) at tile (TX, TY);
## ACTIVE=1 wakes the room's enemies.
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
