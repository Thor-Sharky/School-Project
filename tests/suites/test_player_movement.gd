extends "res://tests/test_case.gd"
## Stage 2: movement, normalised diagonals, collisions, animations, camera.

var arena: Node
var player: Player
var camera: GameCamera


func run() -> void:
	arena = await load_scene("res://tests/scenes/TestArena.tscn")
	player = arena.get_node("Entities/Player")
	camera = arena.get_node("Camera")
	check(player != null and player is Player, "player instanced with Player script")
	check_eq(player.collision_layer, 2, "player body on layer 2 (player)")
	check_eq(player.collision_mask, 1, "player collides with layer 1 (world)")
	check_eq(player.motion_mode, CharacterBody2D.MOTION_MODE_FLOATING, "top-down floating motion")
	check_eq(player.sprite.animation, &"idle_down", "starts idle facing down")

	await _test_cardinal()
	await _test_diagonal()
	await _test_collision()
	await _test_camera()
	await unload_scene(arena)


func _test_cardinal() -> void:
	var start := player.global_position
	press("move_right")
	await wait_physics(30)
	check(player.global_position.x > start.x + 30.0, "moves right (dx=%.1f)" % (player.global_position.x - start.x))
	check(absf(player.global_position.y - start.y) < 0.01, "no vertical drift when moving right")
	check(absf(player.velocity.length() - player.max_speed) < 0.5, "reaches max speed")
	check_eq(player.sprite.animation, &"walk_right", "walk_right animation plays")
	check(player.sprite.is_playing(), "walk animation is playing")
	release("move_right")
	await wait_physics(12)
	check(player.velocity.length() < 0.01, "stops when input released")
	check_eq(player.sprite.animation, &"idle_right", "idle_right after stopping")
	for pair in [["move_up", &"walk_up"], ["move_left", &"walk_left"], ["move_down", &"walk_down"]]:
		press(pair[0])
		await wait_physics(6)
		check_eq(player.sprite.animation, pair[1], "animation for " + pair[0])
		release(pair[0])
	await wait_physics(12)
	check_eq(player.facing, Vector2.DOWN, "facing down after moving down")


func _test_diagonal() -> void:
	player.global_position = Vector2(200, 200)
	await wait_physics(1)
	press("move_right")
	press("move_down")
	await wait_physics(30)
	var v := player.velocity
	check(absf(v.length() - player.max_speed) < 0.5, "diagonal speed equals max speed (%.2f)" % v.length())
	check(absf(v.x - v.y) < 0.5, "diagonal components equal")
	check(player.sprite.animation in [&"walk_right", &"walk_down"], "diagonal uses a 4-dir walk anim")
	var anim_before := player.sprite.animation
	await wait_physics(10)
	check_eq(player.sprite.animation, anim_before, "no facing flicker on a held diagonal")
	release_all()
	await wait_physics(12)


func _test_collision() -> void:
	# Left wall inner edge is x=16; the 10px-wide body must stop at x >= 21.
	player.global_position = Vector2(100, 300)
	await wait_physics(1)
	press("move_left")
	await wait_physics(90)
	release_all()
	check(player.global_position.x >= 20.9 and player.global_position.x < 23.0,
		"stopped by left wall (x=%.2f)" % player.global_position.x)
	# Walk up into the pillar (bottom edge y=256). The feet box spans y-6..y,
	# so the player must stop with its origin at y=262.
	player.global_position = Vector2(400, 300)
	await wait_physics(1)
	press("move_up")
	await wait_physics(90)
	release_all()
	check(player.global_position.y >= 261.9 and player.global_position.y < 264.0,
		"stopped under pillar (y=%.2f)" % player.global_position.y)


func _test_camera() -> void:
	player.global_position = Vector2(400, 380)
	await wait_physics(2)
	var expected := camera.clamp_to_bounds(player.global_position, camera.bounds).round()
	check(camera.global_position.is_equal_approx(expected), "camera follows player (%s vs %s)" % [camera.global_position, expected])
	check_eq(camera.global_position, camera.global_position.round(), "camera on whole pixels")
	player.global_position = Vector2(30, 30)
	await wait_physics(2)
	check_eq(camera.global_position, Vector2(320, 180), "camera clamps at top-left room corner")
	camera.shake(4.0, 0.2)
	await wait_physics(2)
	check(camera._shake_time_left > 0.0, "shake is active")
	check_eq(camera.offset, camera.offset.round(), "shake offset on whole pixels")
	await wait_physics(20)
	check_eq(camera.offset, Vector2.ZERO, "shake decays to zero")
