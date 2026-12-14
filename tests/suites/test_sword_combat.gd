extends "res://tests/test_case.gd"
## Stage 3: directional sword attacks, hitbox timing, cooldown, player damage.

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
	await _test_wrong_direction()
	await _test_cooldown_and_buffer()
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
	check_eq(player.sprite.animation, &"attack_right", "attack_right animation")
	check(player.slash.visible and player.slash.animation == &"slash_right", "slash effect plays to the right")
	await wait_physics(6)
	check_eq(dummy.hits - before, 1, "dummy hit during the strike window")
	check(get_effects_count() > 0, "hit spark effect spawned")
	await wait_physics(14)
	check_eq(dummy.hits - before, 1, "exactly one hit per swing")
	check(not player.sword_hitbox.active, "hitbox inactive after the strike window")
	await wait_physics(10)
	check_eq(player.state, Player.State.MOVE, "returns to MOVE after the swing")


func _test_wrong_direction() -> void:
	player.global_position = dummy.global_position + Vector2(-18, 0)
	await _face(Vector2.LEFT)
	var before: int = dummy.hits
	await tap(&"attack")
	await wait_physics(30)
	check_eq(dummy.hits, before, "attacking away from the dummy does not hit it")


func _test_cooldown_and_buffer() -> void:
	player.global_position = dummy.global_position + Vector2(-18, 0)
	await _face(Vector2.RIGHT)
	await wait_physics(15)
	var before: int = dummy.hits
	await tap(&"attack")
	await wait_physics(4)
	await tap(&"attack")          # pressed mid-swing -> buffered
	await wait_physics(60)
	check_eq(dummy.hits - before, 2, "buffered second swing lands after the cooldown")
	# Mashing: 10 presses in 10 frames must not produce 10 swings.
	before = dummy.hits
	var swings := [0]
	var counter := func(_d: Vector2) -> void: swings[0] += 1
	player.attacked.connect(counter)
	for i in 10:
		await tap(&"attack")
	await wait_physics(60)
	player.attacked.disconnect(counter)
	check(swings[0] <= 3, "cooldown limits swings when mashing (%d swings)" % swings[0])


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
