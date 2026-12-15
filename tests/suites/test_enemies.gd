extends "res://tests/test_case.gd"
## Stage 4: slime + skeleton AI, enemy damage/knockback/death, player damage.

const SLIME := preload("res://Scenes/Enemies/Slime.tscn")
const SKELETON := preload("res://Scenes/Enemies/Skeleton.tscn")

var arena: Node
var player: Player
var entities: Node2D


func run() -> void:
	arena = await load_scene("res://tests/scenes/TestArena.tscn")
	player = arena.get_node("Entities/Player")
	entities = arena.get_node("Entities")
	await _test_layers()
	await _test_inactive()
	await _test_slime_chase_and_contact()
	await _test_slime_dies_from_sword()
	await _test_knockback()
	await _test_crimson()
	await _test_skeleton_chase_and_attack()
	await _test_skeleton_health()
	await unload_scene(arena)


func _spawn(scene: PackedScene, pos: Vector2, setup: Callable = Callable()) -> Enemy:
	var e: Enemy = scene.instantiate()
	if setup.is_valid():
		setup.call(e)
	entities.add_child(e)
	e.global_position = pos
	return e


func _reset_player(pos: Vector2) -> void:
	player.global_position = pos
	player.health.current = player.health.max_health
	player.velocity = Vector2.ZERO
	await wait_physics(2)


func _test_layers() -> void:
	var s := _spawn(SLIME, Vector2(700, 400))
	await wait_physics(1)
	check_eq(s.collision_layer, 4, "enemy body on layer 3 (enemy)")
	check_eq(s.collision_mask, 517, "walking enemy collides with world + enemies + water")
	check_eq(s.hurtbox.collision_layer, 16, "enemy hurtbox on layer 5")
	check_eq(s.contact_hitbox.collision_layer, 64, "contact hitbox on layer 7")
	check_eq(s.contact_hitbox.collision_mask, 32, "contact hitbox scans player hurtbox")
	s.queue_free()
	await wait_physics(1)


func _test_inactive() -> void:
	await _reset_player(Vector2(200, 300))
	var s := _spawn(SLIME, Vector2(260, 300), func(e: Enemy) -> void: e.active = false)
	var start := s.global_position
	await wait_seconds(1.5)
	check(s.global_position.is_equal_approx(start), "inactive enemy does not move")
	s.queue_free()
	await wait_physics(1)


func _test_slime_chase_and_contact() -> void:
	await _reset_player(Vector2(200, 300))
	var s := _spawn(SLIME, Vector2(290, 300))
	var d0 := s.global_position.distance_to(player.global_position)
	var hit_times: Array[float] = []
	var clock := GameClock.new()
	arena.add_child(clock)
	var on_damage := func(_n: int) -> void: hit_times.append(clock.t)
	player.damaged.connect(on_damage)
	await wait_seconds(2.5)
	check(s.aggro, "slime notices the player")
	var d1 := s.global_position.distance_to(player.global_position)
	check(d1 < d0 - 15.0 or player.health.current < 5, "slime hops toward the player (%.0f -> %.0f)" % [d0, d1])
	await wait_seconds(4.0)
	check(player.health.current < 5, "slime contact damages the player (hp=%d)" % player.health.current)
	player.damaged.disconnect(on_damage)
	var min_gap := 999.0
	for i in range(1, hit_times.size()):
		min_gap = minf(min_gap, hit_times[i] - hit_times[i - 1])
	check(min_gap >= player.invulnerability_time - 0.05, "hits are spaced by i-frames (min gap %.2fs over %d hits)" % [min_gap, hit_times.size()])
	clock.queue_free()
	s.queue_free()
	await wait_seconds(1.1)


func _test_slime_dies_from_sword() -> void:
	await _reset_player(Vector2(200, 300))
	player.facing = Vector2.RIGHT
	var s := _spawn(SLIME, Vector2(218, 300), func(e: Enemy) -> void: e.active = false)
	var defeated := [false]
	s.defeated.connect(func(_e: Enemy) -> void: defeated[0] = true)
	var kills_before := GameState.enemies_defeated
	check_eq(s.health.current, 3, "green slime has 3 health")
	for i in 3:
		player.global_position = Vector2(200, 300)
		s.global_position = Vector2(218, 300)
		await wait_physics(2)
		await tap(&"attack")
		await wait_physics(30)
	check(defeated[0], "slime defeated after 3 sword hits")
	check_eq(GameState.enemies_defeated, kills_before + 1, "kill counted in GameState")
	check(s.is_dead and s.hurtbox.invulnerable, "dead slime ignores further hits")
	await wait_seconds(1.0)
	check(not is_instance_valid(s), "slime freed after its death animation")


func _test_knockback() -> void:
	await _reset_player(Vector2(200, 300))
	player.facing = Vector2.RIGHT
	var s := _spawn(SLIME, Vector2(216, 300), func(e: Enemy) -> void: e.active = false)
	await wait_physics(2)
	var x0 := s.global_position.x
	await tap(&"attack")
	await wait_physics(20)
	check(s.global_position.x > x0 + 6.0, "sword knocks the slime away (dx=%.1f)" % (s.global_position.x - x0))
	check_eq(s.health.current, 2, "one hit removes one health")
	s.queue_free()
	await wait_physics(1)


func _test_crimson() -> void:
	var s := _spawn(SLIME, Vector2(700, 400), func(e: Enemy) -> void: e.crimson = true; e.active = false)
	await wait_physics(1)
	check_eq(s.health.current, 5, "crimson slime has 5 health")
	check(s.sprite.sprite_frames.resource_path.ends_with("slime_crimson_frames.tres"), "crimson slime uses crimson frames")
	s.queue_free()
	await wait_physics(1)


func _test_skeleton_chase_and_attack() -> void:
	await _reset_player(Vector2(200, 300))
	var sk: Skeleton = _spawn(SKELETON, Vector2(300, 300))
	var attacked := [false]
	var hp_before := player.health.current
	var d0 := sk.global_position.distance_to(player.global_position)
	for i in 240:
		await wait_physics(1)
		if sk.attacking:
			attacked[0] = true
	check(attacked[0], "skeleton reaches the player and attacks")
	check(sk.global_position.distance_to(player.global_position) < d0 - 40.0, "skeleton chases the player")
	check(player.health.current < hp_before, "skeleton damages the player (hp %d -> %d)" % [hp_before, player.health.current])
	check_eq(sk.facing, Vector2.LEFT, "skeleton faces the player when attacking from the right")
	sk.queue_free()
	await wait_seconds(1.1)


func _test_skeleton_health() -> void:
	await _reset_player(Vector2(200, 300))
	var sk: Skeleton = _spawn(SKELETON, Vector2(600, 100), func(e: Enemy) -> void: e.active = false)
	await wait_physics(2)
	check_eq(sk.health.current, 6, "skeleton has 6 health")
	for i in 5:
		sk.hurtbox.receive_hit(player.sword_hitbox)
		await wait_physics(20)
	check(not sk.is_dead, "skeleton survives 5 hits")
	sk.hurtbox.receive_hit(player.sword_hitbox)
	await wait_physics(2)
	check(sk.is_dead, "skeleton dies on the 6th hit")
	check_eq(sk.sprite.animation, &"death", "skeleton death animation plays")
	await wait_seconds(1.0)
	check(not is_instance_valid(sk), "skeleton freed after death")


## Accumulates scaled game time (wall-clock is meaningless under --fixed-fps).
class GameClock extends Node:
	var t := 0.0
	func _process(delta: float) -> void:
		t += delta
