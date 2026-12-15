extends "res://tests/test_case.gd"
## Sword combat (v2): two-hit combo, frame-data timing, buffered inputs,
## dodge cancels, hitbox windows, player damage and death.

var arena: Node
var player: Player
var dummy: Node


func run() -> void:
	arena = await load_scene("res://tests/scenes/TestArena.tscn")
	player = arena.get_node("Entities/Player")
	dummy = arena.get_node("Entities/TrainingDummy")
	check_eq(player.sword_hitbox.collision_layer, 8, "sword hitbox on layer 4 (player_attack)")
	check_eq(player.sword_hitbox.collision_mask, 16, "sword hitbox scans layer 5 (enemy_hurtbox)")
	check_eq(player.hurtbox.collision_layer, 32, "player hurtbox on layer 6")
	check_eq(player.health.current, 5, "player starts with 5 health")

	await _test_single_hit()
	_test_frame_data()
	await _test_wrong_direction()
	await _test_combo()
	await _test_dodge_cancel()
	await _test_input_buffer()
	await _test_all_directions()
	await _test_player_damage()
	await _test_player_death()
	await unload_scene(arena)


func _face(dir: Vector2) -> void:
	player.facing = dir
	await wait_physics(2)


func _test_single_hit() -> void:
	player.global_position = dummy.global_position + Vector2(-18, 0)
	await _face(Vector2.RIGHT)
	var before: int = dummy.hits
	await tap(&"attack")
	await wait_physics(1)
	check_eq(player.state, Player.State.ATTACK, "attack state entered")
	check_eq(player.current_move, "attack1", "first press starts the opening slash")
	check_eq(player.sprite.animation, &"attack1_right", "attack1_right animation")
	check(player.slash.visible and player.slash.animation == &"slash1_right",
			"slash trail plays to the right")
	check(not player.sword_hitbox.active, "hitbox not live during the anticipation frame")
	check_eq(player.sprite.frame, 0, "anticipation pose shows first")
	await wait_physics(6)
	check_eq(dummy.hits - before, 1, "dummy hit during the contact frames")
	check(get_effects_count() > 0, "hit spark effect spawned")
	await wait_physics(14)
	check_eq(dummy.hits - before, 1, "exactly one hit per swing")
	check(not player.sword_hitbox.active, "hitbox inactive during recovery")
	await wait_physics(10)
	check_eq(player.state, Player.State.MOVE, "returns to MOVE after the swing")


## The animation is the timing source: the code's windows come from the
## SpriteFrames per-frame durations (docs/DESIGN.md "Combat contract").
func _test_frame_data() -> void:
	var expect := {
		"attack1": [0.07, 0.15, 0.30], "attack2": [0.09, 0.18, 0.40], "roll": [0.04, 0.25, 0.32],
	}
	for move: String in expect:
		var e: Array = expect[move]
		var active_end: int = (Player.MOVES[move]["active"] as Array).max() + 1
		check(is_equal_approx(snappedf(player.frame_start(move, 1), 0.001), e[0]),
				"%s startup ends at %.2f s" % [move, e[0]])
		check(is_equal_approx(snappedf(player.frame_start(move, active_end), 0.001), e[1]),
				"%s active window ends at %.2f s" % [move, e[1]])
		check(is_equal_approx(snappedf(player.move_length(move), 0.001), e[2]),
				"%s lasts %.2f s" % [move, e[2]])
	var kf: SpriteFrames = player.sprite.sprite_frames
	var ef: SpriteFrames = player.slash.sprite_frames
	for i in [1, 2]:
		for dir in ["down", "up", "left", "right"]:
			var ka := "attack%d_%s" % [i, dir]
			var sa := "slash%d_%s" % [i, dir]
			var same := kf.get_frame_count(ka) == ef.get_frame_count(sa) \
					and kf.get_animation_speed(ka) == ef.get_animation_speed(sa)
			for f in kf.get_frame_count(ka):
				same = same and kf.get_frame_duration(ka, f) == ef.get_frame_duration(sa, f)
			check(same, "%s trail matches %s frame-for-frame" % [sa, ka])


func _test_wrong_direction() -> void:
	player.global_position = dummy.global_position + Vector2(-18, 0)
	await _face(Vector2.LEFT)
	var before: int = dummy.hits
	await tap(&"attack")
	await wait_physics(30)
	check_eq(dummy.hits, before, "attacking away from the dummy does not hit it")


func _test_combo() -> void:
	player.global_position = dummy.global_position + Vector2(-18, 0)
	await _face(Vector2.RIGHT)
	await wait_physics(15)
	var before: int = dummy.hits
	await tap(&"attack")
	await wait_physics(3)
	await tap(&"attack")          # pressed mid-swing -> buffered into the combo
	var saw_second := false
	for i in 40:
		await wait_physics(1)
		if player.current_move == "attack2":
			saw_second = true
			break
	check(saw_second, "a second press during the slash chains into the back-slash")
	check_eq(player.sprite.animation, &"attack2_right", "back-slash animation plays")
	check(player.slash.animation == &"slash2_right", "back-slash trail plays")
	await wait_physics(40)
	check_eq(dummy.hits - before, 2, "both combo hits land on the dummy")
	check_eq(player.state, Player.State.MOVE, "combo ends after the back-slash")
	# A combo has two hits: mashing never produces a third swing in a row.
	var swings := [0]
	var counter := func(_d: Vector2) -> void: swings[0] += 1
	player.attacked.connect(counter)
	for i in 12:
		await tap(&"attack")
	await wait_physics(40)
	player.attacked.disconnect(counter)
	check(swings[0] <= 3, "mashing is limited by the combo and its recovery (%d swings)" % swings[0])


func _test_dodge_cancel() -> void:
	player.global_position = dummy.global_position + Vector2(-18, 0)
	await _face(Vector2.RIGHT)
	await wait_physics(30)
	var before: int = dummy.hits
	await tap(&"attack")
	await wait_physics(3)
	await tap(&"dodge")           # during the active frames: cannot cancel, so it waits
	check_eq(player.state, Player.State.ATTACK, "dodge cannot cancel startup / active frames")
	var dodged_at := -1
	for i in 30:
		await wait_physics(1)
		if player.state == Player.State.DODGE:
			dodged_at = i
			break
	check(dodged_at >= 0, "a buffered dodge cancels the slash's recovery")
	check_eq(dummy.hits - before, 1, "the slash still landed before the cancel")
	await wait_physics(40)
	check_eq(player.state, Player.State.MOVE, "back to MOVE after the roll")


func _test_input_buffer() -> void:
	player.global_position = dummy.global_position + Vector2(-60, 40)
	await wait_physics(30)
	# A press made just before a roll ends is kept and fires straight after it.
	await tap(&"dodge")
	await wait_physics(12)        # ~0.23 s into the 0.32 s roll
	await tap(&"attack")
	var attacked_after := false
	for i in 15:
		await wait_physics(1)
		if player.state == Player.State.ATTACK:
			attacked_after = true
			break
	check(attacked_after, "attack pressed late in the roll is buffered and fires")
	await wait_physics(40)
	# A press made too early (beyond the 0.15 s buffer) is dropped.
	await tap(&"dodge")
	await wait_physics(1)
	await tap(&"attack")          # ~0.05 s into the roll: expires before it ends
	var fired := false
	for i in 25:
		await wait_physics(1)
		if player.state == Player.State.ATTACK:
			fired = true
	check(not fired, "an attack pressed early in the roll expires (no surprise swing)")
	await wait_physics(30)


func _test_all_directions() -> void:
	var offsets := {
		Vector2.DOWN: Vector2(0, -16), Vector2.UP: Vector2(0, 20),
		Vector2.LEFT: Vector2(18, 0), Vector2.RIGHT: Vector2(-18, 0),
	}
	for dir in offsets:
		await wait_physics(20)
		player.global_position = dummy.global_position + offsets[dir]
		await _face(dir)
		var before: int = dummy.hits
		await tap(&"attack")
		await wait_physics(25)
		check_eq(dummy.hits - before, 1, "sword hits when facing " + Player.dir_to_name(dir))


func _make_enemy_hitbox(at: Vector2) -> Hitbox:
	var hb := Hitbox.new()
	hb.collision_layer = 64
	hb.collision_mask = 32
	hb.hit_once_per_activation = false
	hb.damage = 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(16, 16)
	cs.shape = rs
	hb.add_child(cs)
	arena.add_child(hb)
	hb.global_position = at
	return hb


func _test_player_damage() -> void:
	player.global_position = Vector2(200, 300)
	await wait_physics(20)
	var hb := _make_enemy_hitbox(player.global_position + Vector2(0, -8))
	await wait_physics(3)
	check_eq(player.health.current, 4, "contact hitbox deals 1 damage")
	check(player.hurtbox.invulnerable, "player invulnerable after being hit")
	check_eq(player.state, Player.State.HURT, "hurt state after hit")
	hb.global_position = player.global_position + Vector2(0, -8)   # keep overlapping
	await wait_physics(30)
	check_eq(player.health.current, 4, "no extra damage during invulnerability")
	await wait_seconds(1.0)
	hb.global_position = player.global_position + Vector2(0, -8)
	await wait_physics(4)
	check_eq(player.health.current, 3, "damaged again once invulnerability ends")
	hb.queue_free()
	await wait_physics(2)
	player.heal(5)
	check_eq(player.health.current, 5, "heal is capped at max health")


func _test_player_death() -> void:
	await wait_seconds(1.1)
	var died := [false]
	player.died.connect(func() -> void: died[0] = true)
	player.health.current = 1
	var hb := _make_enemy_hitbox(player.global_position + Vector2(0, -8))
	await wait_physics(3)
	check(player.is_dead(), "player dies at 0 health")
	check(not player.controls_enabled, "controls disabled on death")
	check_eq(player.sprite.animation, &"death", "death animation plays")
	hb.queue_free()
	await wait_seconds(1.2)
	check(died[0], "died signal after the death animation")


func get_effects_count() -> int:
	return arena.get_node("Effects").get_child_count()
