extends "res://tests/test_case.gd"
## Movement, normalised diagonals, collisions, animations, footsteps,
## dodge roll (v2: i-frames, cooldown, walls) and camera.

var arena: Node
var player: Player
var camera: GameCamera


func run() -> void:
	arena = await load_scene("res://tests/scenes/TestArena.tscn")
	player = arena.get_node("Entities/Player")
	camera = arena.get_node("Camera")
	check(player != null and player is Player, "player instanced with Player script")
	check_eq(player.collision_layer, 2, "player body on layer 2 (player)")
	check_eq(player.collision_mask, 513, "player collides with world + water (layers 1, 10)")
	check_eq(player.motion_mode, CharacterBody2D.MOTION_MODE_FLOATING, "top-down floating motion")
	check_eq(player.sprite.animation, &"idle_down", "starts idle facing down")

	await _test_cardinal()
	await _test_diagonal()
	await _test_collision()
	await _test_footsteps()
	await _test_dodge()
	await _test_dodge_walls()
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


func _test_footsteps() -> void:
	player.global_position = Vector2(200, 330)
	await wait_physics(2)
	var steps := [0]
	var counter := func() -> void: steps[0] += 1
	player.footstep.connect(counter)
	press("move_right")
	await wait_physics(60)
	release_all()
	player.footstep.disconnect(counter)
	check(steps[0] >= 3 and steps[0] <= 6,
			"footstep on each walk contact frame (%d in 1 s at 8 fps)" % steps[0])
	await wait_physics(10)


func _make_hazard(at: Vector2) -> Hitbox:
	var hb := Hitbox.new()
	hb.collision_layer = 64
	hb.collision_mask = 32
	hb.hit_once_per_activation = false
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(16, 16)
	cs.shape = rs
	hb.add_child(cs)
	arena.add_child(hb)
	hb.global_position = at
	return hb


func _test_dodge() -> void:
	player.global_position = Vector2(150, 330)
	player.facing = Vector2.RIGHT
	await wait_physics(30)
	var hp: int = player.health.current
	var hazard := _make_hazard(Vector2(175, 320))
	var rolls := [0]
	player.dodged.connect(func(_d: Vector2) -> void: rolls[0] += 1)
	var start_x := player.global_position.x
	await tap(&"dodge")
	check_eq(player.state, Player.State.DODGE, "dodge starts a roll")
	check(String(player.sprite.animation) == "roll_right", "roll_right animation")
	await wait_physics(4)
	check(player.hurtbox.invulnerable, "invulnerable during the tumble frames")
	await wait_physics(20)
	check_eq(player.state, Player.State.MOVE, "roll ends after ~0.32 s")
	check_eq(player.health.current, hp, "rolled through a hazard without damage (i-frames)")
	check(not player.hurtbox.invulnerable, "i-frames end with the roll")
	var dist := player.global_position.x - start_x
	check(dist > 45.0 and dist < 75.0, "roll covers a fixed distance (%.1f px)" % dist)
	hazard.queue_free()
	# Cooldown: an immediate second press is ignored...
	await tap(&"dodge")
	await wait_physics(2)
	check_eq(player.state, Player.State.MOVE, "dodge has a cooldown")
	await wait_seconds(0.4)
	await tap(&"dodge")
	check_eq(player.state, Player.State.DODGE, "dodge available again after the cooldown")
	await wait_physics(30)
	check_eq(rolls[0], 2, "dodged signal once per roll")
	# Rolls follow the held direction, diagonals included.
	player.global_position = Vector2(200, 300)
	await wait_seconds(0.4)
	var p0 := player.global_position
	press("move_down")
	press("move_left")
	await wait_physics(1)
	await tap(&"dodge")
	await wait_physics(22)
	release_all()
	var moved := player.global_position - p0
	check(moved.x < -20.0 and moved.y > 20.0, "diagonal roll goes down-left (%s)" % moved)
	await wait_physics(20)


func _test_dodge_walls() -> void:
	# Rolling into the left wall stops at the wall, exactly like walking.
	player.global_position = Vector2(40, 330)
	player.facing = Vector2.LEFT
	await wait_seconds(0.4)
	await tap(&"dodge")
	await wait_physics(25)
	check(player.global_position.x >= 20.9, "roll does not pass through walls (x=%.1f)"
			% player.global_position.x)
	await wait_physics(10)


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
