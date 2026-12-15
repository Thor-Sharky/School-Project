extends "res://tests/test_case.gd"
## v2 enemy roster: shared state machine and fairness rules (wake grace,
## notice, separation), slime tell, crimson acid, skeleton timing, archer
## (zoner), bat (flanker) and the Bone Warden boss.

const SLIME := preload("res://Scenes/Enemies/Slime.tscn")
const SKELETON := preload("res://Scenes/Enemies/Skeleton.tscn")
const ARCHER := preload("res://Scenes/Enemies/Archer.tscn")
const BAT := preload("res://Scenes/Enemies/Bat.tscn")
const WARDEN := preload("res://Scenes/Enemies/BoneWarden.tscn")
const ARROW := preload("res://Scenes/Enemies/Arrow.tscn")
const SHOCKWAVE := preload("res://Scenes/Enemies/Shockwave.tscn")
const DT := 1.0 / 60.0

var arena: Node
var player: Player
var entities: Node2D


func run() -> void:
	arena = await load_scene("res://tests/scenes/TestArena.tscn")
	player = arena.get_node("Entities/Player")
	entities = arena.get_node("Entities")
	await _test_wake_grace_and_notice()
	await _test_slime_tell()
	await _test_crimson_acid()
	await _test_skeleton_timing()
	await _test_separation()
	await _test_archer()
	await _test_archer_rules()
	await _test_arrows()
	await _test_bat()
	await _test_shockwave()
	await _test_warden()
	await unload_scene(arena)


func _spawn(scene: PackedScene, pos: Vector2, setup: Callable = Callable()) -> Node:
	var e: Node = scene.instantiate()
	if setup.is_valid():
		setup.call(e)
	entities.add_child(e)
	e.global_position = pos
	return e


func _reset_player(pos: Vector2) -> void:
	player.global_position = pos
	player.health.current = player.health.max_health
	player.velocity = Vector2.ZERO
	player.facing = Vector2.DOWN
	await wait_physics(2)


func _clear() -> void:
	for n in entities.get_children():
		if n is Enemy or n is Arrow or n is AcidPuddle or n is Shockwave:
			n.queue_free()
	await wait_seconds(1.1)          # let the knight's i-frames run out
	player.health.current = player.health.max_health


func _effect_playing(anim: StringName) -> bool:
	for fx in arena.get_node("Effects").get_children():
		if fx is AnimatedSprite2D and fx.animation == anim:
			return true
	return false


# ------------------------------------------------------------------ fairness
func _test_wake_grace_and_notice() -> void:
	await _reset_player(Vector2(200, 330))
	var start := Vector2(250, 330)
	var sk: Skeleton = _spawn(SKELETON, start, func(e: Enemy) -> void: e.active = false)
	await wait_physics(2)
	sk.active = true                  # the room wakes up
	check(sk.is_waking(), "a waking enemy starts its grace period")
	await wait_seconds(0.45)
	check(sk.global_position.distance_to(start) < 1.0 and not sk.attacking and not sk.aggro,
			"no movement or attack during the 0.6 s wake grace")
	var saw_notice := false
	for i in 20:
		await wait_physics(1)
		if sk.ai_state == Enemy.AIState.NOTICE:
			saw_notice = true
			break
	check(saw_notice, "after the grace it notices the knight (NOTICE state)")
	check(_effect_playing(&"alert"), "a \"!\" pops above the enemy that noticed the knight")
	check_eq(sk.state_name(), "notice", "state name is exposed for the debug overlay")
	await wait_seconds(0.4)
	check(sk.ai_state != Enemy.AIState.NOTICE, "notice lasts a short beat, then it acts")
	await _clear()


func _test_separation() -> void:
	await _reset_player(Vector2(100, 100))
	var a: Enemy = _spawn(SLIME, Vector2(700, 400))
	var b: Enemy = _spawn(SLIME, Vector2(700, 400))
	await wait_seconds(1.0)
	check(a.global_position.distance_to(b.global_position) > 10.0,
			"enemies spawned on one spot steer apart (%.1f px)" % a.global_position.distance_to(b.global_position))
	await _clear()


# --------------------------------------------------------------------- slimes
func _test_slime_tell() -> void:
	await _reset_player(Vector2(200, 330))
	var s: Slime = _spawn(SLIME, Vector2(250, 330))
	var t := 0.0
	var tele_start := -1.0
	var atk_start := -1.0
	var rec_start := -1.0
	var rec_len := -1.0
	var tell_anim := false
	var contact_outside_attack := false
	for i in 240:
		await wait_physics(1)
		t += DT
		if not is_instance_valid(s):
			break
		if s.ai_state == Enemy.AIState.TELEGRAPH and tele_start < 0.0:
			tele_start = t
			tell_anim = s.sprite.animation == &"tell"
		if s.ai_state == Enemy.AIState.ATTACK and tele_start >= 0.0 and atk_start < 0.0:
			atk_start = t
		if s.ai_state == Enemy.AIState.RECOVER and atk_start >= 0.0 and rec_start < 0.0:
			rec_start = t
		if rec_start >= 0.0 and rec_len < 0.0 and s.ai_state != Enemy.AIState.RECOVER:
			rec_len = t - rec_start
		if s.contact_hitbox.active and s.ai_state != Enemy.AIState.ATTACK:
			contact_outside_attack = true
	check(tele_start >= 0.0 and tell_anim, "slime squashes (tell) before hopping at the knight")
	check(atk_start - tele_start >= 0.33, "the tell lasts ~0.35 s (%.2f s)" % (atk_start - tele_start))
	check(not contact_outside_attack, "slime contact damage is live only mid-hop")
	check(rec_len >= 0.45, "slime rests after landing (punish window %.2f s)" % rec_len)
	await _clear()


func _test_crimson_acid() -> void:
	await _reset_player(Vector2(200, 330))
	var s: Slime = _spawn(SLIME, Vector2(255, 330), func(e: Enemy) -> void: e.crimson = true)
	var puddle: AcidPuddle = null
	for i in 300:
		await wait_physics(1)
		var found := tree.get_nodes_in_group("hazards")
		if not found.is_empty():
			puddle = found[0]
			break
	if not check(puddle != null, "crimson slime leaves an acid puddle where it lands"):
		await _clear()
		return
	check(not puddle.is_armed(), "fresh acid is harmless for a moment (seen before it hurts)")
	s.active = false                  # stop it hopping for the rest of the test
	player.global_position = Vector2(120, 330)
	await wait_seconds(0.5)
	check(puddle.is_armed(), "acid arms after 0.3 s")
	await wait_seconds(0.6)
	var hp := player.health.current
	player.global_position = puddle.global_position + Vector2(0, 8)
	await wait_physics(4)
	check(player.health.current < hp, "standing in acid hurts the knight")
	player.global_position = Vector2(120, 330)
	await wait_seconds(2.4)
	check(not is_instance_valid(puddle), "acid evaporates after ~3 s")
	check(s.max_puddles == 3, "a crimson slime keeps at most 3 puddles")
	await _clear()


# -------------------------------------------------------------------- skeleton
func _test_skeleton_timing() -> void:
	await _reset_player(Vector2(200, 330))
	var sk: Skeleton = _spawn(SKELETON, Vector2(222, 330))
	check(is_equal_approx(snappedf(sk.windup_time(), 0.001), 0.4), "skeleton raise (telegraph) = 0.4 s")
	var win := sk.active_window()
	check(is_equal_approx(snappedf(win.y - win.x, 0.001), 0.16), "skeleton blade live for 0.16 s")
	check(is_equal_approx(snappedf(sk.attack_length() - win.y, 0.001), 0.5), "skeleton recovery = 0.5 s")
	var waited := 0
	while not sk.attacking and waited < 120:
		await wait_physics(1)
		waited += 1
	check(sk.attacking, "skeleton starts an attack in range")
	check(_effect_playing(&"glint"), "the raise comes with an eye glint")
	var t := 0.0
	var first_live := -1.0
	var last_live := -1.0
	var saw_recover := false
	while sk.attacking and t < 1.5:
		await wait_physics(1)
		t += DT
		if sk.weapon_hitbox.active:     # measured on the skeleton's own (hit-stop aware) clock
			if first_live < 0.0:
				first_live = sk._attack_t
			last_live = sk._attack_t
		if sk.ai_state == Enemy.AIState.RECOVER:
			saw_recover = true
	check(first_live >= 0.38, "blade not live during the raise (first live at %.2f s)" % first_live)
	check(last_live <= 0.6, "blade live window ends on time (%.2f s)" % last_live)
	check(saw_recover, "skeleton shows a RECOVER state after the swing")
	await _clear()


# ---------------------------------------------------------------------- archer
func _test_archer() -> void:
	await _reset_player(Vector2(330, 330))
	var a: SkeletonArcher = _spawn(ARCHER, Vector2(480, 330))
	check(is_equal_approx(snappedf(a.draw_length(), 0.001), 0.6), "archer draw (telegraph) = 0.6 s")
	check(not a.contact_hitbox.active, "archers do no contact damage (the arrow is the threat)")
	var hp := player.health.current
	var saw_line := false
	var draw_t := 0.0
	var max_draw := 0.0
	for i in 300:
		await wait_physics(1)
		if a.ai_state == Enemy.AIState.TELEGRAPH:
			draw_t += DT
			max_draw = maxf(max_draw, draw_t)
			saw_line = saw_line or a.aim_line.visible
		else:
			draw_t = 0.0
		if a.shots_fired > 0 and player.health.current < hp:
			break
	check(saw_line, "an aim line shows while the archer draws")
	check(max_draw >= 0.58, "the draw is held ~0.6 s before release (%.2f s)" % max_draw)
	check(a.shots_fired > 0, "the archer looses an arrow")
	check(player.health.current < hp, "an arrow that reaches the knight hurts")
	# Backs away when the knight closes in.
	await wait_seconds(1.1)
	player.global_position = a.global_position + Vector2(-30, 0)
	var d0 := a.global_position.distance_to(player.global_position)
	await wait_seconds(0.9)
	var d1 := a.global_position.distance_to(player.global_position)
	check(d1 > d0 + 6.0, "archer backs away from a close knight (%.0f -> %.0f)" % [d0, d1])
	await _clear()


func _test_archer_rules() -> void:
	# Cover: the pillar (384-416, 224-256) blocks the line of sight.
	await _reset_player(Vector2(330, 240))
	var a: SkeletonArcher = _spawn(ARCHER, Vector2(470, 240))
	await wait_physics(2)
	check(not a.has_line_of_sight(player), "the pillar blocks the archer's line of sight")
	await wait_seconds(1.5)
	check_eq(a.shots_fired, 0, "no shots without a clear line of sight (columns are cover)")
	await _clear()
	# Off screen: never shoots.
	await _reset_player(Vector2(100, 100))
	var b: SkeletonArcher = _spawn(ARCHER, Vector2(740, 430), func(e: Enemy) -> void:
		e.detection_radius = 2000.0
		e.max_range = 2000.0
		e.min_range = 0.0)
	await wait_physics(3)
	check(not b.is_on_screen(), "archer outside the camera view is off screen")
	await wait_seconds(1.5)
	check_eq(b.shots_fired, 0, "archers only shoot while on screen")
	await _clear()


func _test_arrows() -> void:
	await _reset_player(Vector2(300, 400))
	var arrow: Arrow = ARROW.instantiate()
	entities.add_child(arrow)
	arrow.launch(Vector2(80, 100), Vector2.LEFT)
	await wait_seconds(0.6)
	check(arrow.stuck or not is_instance_valid(arrow), "walls stop arrows")
	if is_instance_valid(arrow):
		check(arrow.global_position.x >= 14.0, "the arrow sticks at the wall face (x=%.1f)" % arrow.global_position.x)
	# A roll through an incoming arrow: i-frames, no damage.
	await _reset_player(Vector2(300, 400))
	player.facing = Vector2.RIGHT
	await wait_seconds(0.4)
	var hp := player.health.current
	await tap(&"dodge")
	await wait_physics(2)
	var a2: Arrow = ARROW.instantiate()
	entities.add_child(a2)
	a2.launch(player.global_position + Vector2(26, 0), Vector2.LEFT)
	await wait_physics(20)
	check_eq(player.health.current, hp, "rolling through an arrow takes no damage (i-frames)")
	await _clear()


# ------------------------------------------------------------------------- bat
func _test_bat() -> void:
	await _reset_player(Vector2(200, 330))
	var b: Bat = _spawn(BAT, Vector2(260, 300))
	check_eq(b.collision_mask, 1, "bats collide with walls only, so they fly over water")
	check_eq(b.collision_layer, 0, "bats do not body-block anyone")
	var t := 0.0
	var tele_start := -1.0
	var swoop_start := -1.0
	var screech_anim := false
	var contact_outside := false
	var hp := player.health.current
	for i in 360:
		await wait_physics(1)
		t += DT
		if b.ai_state == Enemy.AIState.TELEGRAPH and tele_start < 0.0:
			tele_start = t
			screech_anim = b.sprite.animation == &"screech"
		if b.ai_state == Enemy.AIState.ATTACK and tele_start >= 0.0 and swoop_start < 0.0:
			swoop_start = t
		if b.contact_hitbox.active and b.ai_state != Enemy.AIState.ATTACK:
			contact_outside = true
		if swoop_start >= 0.0 and player.health.current < hp:
			break
	check(tele_start >= 0.0 and screech_anim, "bat hovers and screeches before diving")
	check(swoop_start - tele_start >= 0.33, "the screech lasts ~0.35 s (%.2f s)" % (swoop_start - tele_start))
	check(not contact_outside, "bat contact damage is live only during the swoop")
	check(player.health.current < hp, "a swoop that connects hurts the knight")
	await _clear()


# ----------------------------------------------------------------------- boss
func _test_shockwave() -> void:
	await _reset_player(Vector2(300, 330))
	var w: BoneWarden = _spawn(WARDEN, Vector2(600, 400), func(e: Enemy) -> void: e.active = false)
	await wait_physics(2)
	var cases := [[60.0, false, true], [130.0, false, false], [60.0, true, false]]
	for c in cases:
		await wait_seconds(1.1)
		player.health.current = player.health.max_health
		player.hurtbox.invulnerable = c[1]
		var hp := player.health.current
		var wave: Shockwave = SHOCKWAVE.instantiate()
		wave.source_hitbox = w.shock_hitbox
		entities.add_child(wave)
		wave.global_position = player.global_position + Vector2(c[0], 0)
		await wait_seconds(0.8)
		var hurt := player.health.current < hp
		var what := "at %d px%s" % [int(c[0]), " while invulnerable" if c[1] else ""]
		check(hurt == c[2], "shockwave %s %s" % [what, "hits" if c[2] else "misses"])
		player.hurtbox.invulnerable = false
	await _clear()


func _test_warden() -> void:
	GameState.flags.erase("boss_defeated")
	await _reset_player(Vector2(200, 330))
	var started := [false]
	var defeated := [false]
	var on_start := func(_b: Node) -> void: started[0] = true
	var on_defeat := func(_b: Node) -> void: defeated[0] = true
	Events.boss_started.connect(on_start)
	Events.boss_defeated.connect(on_defeat)
	var w: BoneWarden = _spawn(WARDEN, Vector2(240, 330))
	check(w.windup_of("sweep") >= 0.5 and w.windup_of("slam") >= 0.5, "boss telegraphs >= 0.5 s")
	check(is_equal_approx(snappedf(w.windup_of("sweep"), 0.001), 0.6), "sweep wind-up 0.6 s")
	check(is_equal_approx(snappedf(w.windup_of("slam"), 0.001), 0.7), "slam wind-up 0.7 s")
	# --- sweep at close range, with super armour
	var waited := 0
	while w.current_attack != "sweep" and waited < 300:
		await wait_physics(1)
		waited += 1
		player.health.current = player.health.max_health
	check(started[0], "boss_started fires when the Warden notices the knight (HUD bar)")
	check_eq(w.current_attack, "sweep", "the Warden sweeps at close range")
	var t := 0.0
	var first_live := -1.0
	var hp_boss := w.health.current
	w.hurtbox.receive_hit(player.sword_hitbox)
	check_eq(w.current_attack, "sweep", "super armour: a hit does not interrupt the sweep")
	check_eq(w.health.current, hp_boss - 1, "the hit still deals damage")
	var hp := player.health.current
	while w.current_attack == "sweep" and t < 2.0:
		await wait_physics(1)
		t += DT
		if w.weapon_hitbox.active and first_live < 0.0:
			first_live = t
	check(first_live >= 0.5, "sweep blade is not live during its wind-up (%.2f s)" % first_live)
	check(player.health.current < hp, "the sweep hits a knight who stays put")
	# --- slam at mid range: marker during the rise, then the shockwave
	await wait_seconds(1.1)
	player.health.current = player.health.max_health
	player.global_position = w.global_position + Vector2(-90, 0)
	var saw_marker := false
	var saw_wave := false
	waited = 0
	while waited < 400 and not saw_wave:
		await wait_physics(1)
		waited += 1
		player.global_position = w.global_position + Vector2(-90, 0)
		for n in entities.get_children():
			if n is Shockwave:
				if n.marker:
					saw_marker = true
				else:
					saw_wave = true
	check(saw_marker, "the slam's rise shows a dashed ring where the shockwave will reach")
	check(saw_wave, "the slam sends out a shockwave ring")
	# --- half health: roar, summons, phase 2
	await wait_seconds(1.2)
	player.global_position = Vector2(80, 420)
	w.health.take_damage(w.health.current - w.health.max_health / 2)
	waited = 0
	while w.phase == 1 and waited < 240:
		await wait_physics(1)
		waited += 1
	check_eq(w.phase, 2, "at half health the Warden roars into phase 2")
	await wait_seconds(1.3)
	check_eq(w.summoned.size(), 2, "the roar calls two skeletons")
	check(w.windup_of("sweep") >= 0.5 and w.windup_of("slam") >= 0.5,
			"phase 2 is faster but telegraphs stay >= 0.5 s (%.2f / %.2f)" % [w.windup_of("sweep"), w.windup_of("slam")])
	# --- defeat
	w.health.take_damage(999)
	await wait_physics(2)
	check(defeated[0], "boss_defeated fires on death")
	check(GameState.has_flag("boss_defeated"), "the defeat is recorded as a world flag (saved)")
	Events.boss_started.disconnect(on_start)
	Events.boss_defeated.disconnect(on_defeat)
	await wait_seconds(2.0)
	await _clear()
