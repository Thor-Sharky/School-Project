extends RefCounted
## Screenshot setup for Stage 6 (SCENARIO env var: vault | door | loot | exit).

func _room(scene: Node, id: String) -> Room:
	for r in scene.rooms:
		if r.room_id == id:
			return r
	return null


func _warp(scene: Node, room: Room, cell: Vector2i) -> void:
	scene.current_room.set_active(false)
	scene.current_room = room
	scene.player.global_position = room.global_position + Vector2(cell.x * 16 + 8, cell.y * 16 + 12)
	scene.camera.bounds = room.get_world_rect()
	scene.camera.snap_to_target()
	scene.room_entered.emit(room)          # room-name banner


func _kill(room: Room) -> void:
	for e in room.entities.get_children():
		if e is Enemy:
			e.health.take_damage(99)


func run(tree: SceneTree, scene: Node) -> void:
	scene.auto_advance = false
	await tree.process_frame
	match OS.get_environment("SCENARIO"):
		"vault":
			var vault := _room(scene, "Room04_Vault")
			_warp(scene, vault, Vector2i(21, 11))
			_kill(vault)
			for c in vault.entities.get_children():
				if c.has_signal("opened") and not c.ornate:
					c.open()
		"door":
			_warp(scene, _room(scene, "Room02_SlimeCavern"), Vector2i(26, 4))
		"loot":
			var cav := _room(scene, "Room02_SlimeCavern")
			_warp(scene, cav, Vector2i(16, 21))
			_kill(cav)
			var urns := cav.entities.get_children().filter(func(n: Node) -> bool: return n.has_signal("broken"))
		"exit":
			var ex := _room(scene, "Room05_Exit")
			_warp(scene, ex, Vector2i(38, 6))
			_kill(ex)
	for i in 120:
		await tree.physics_frame
