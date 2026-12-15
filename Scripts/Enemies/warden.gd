class_name BoneWarden
extends Enemy
## Elite / boss. Tests everything the dungeon taught:
##   Sweep  TELEGRAPH 0.6 s (cleaver drawn back, glint, grinding scrape), a wide
##          cut toward the knight, long recovery. Counter: dodge through it or
##          step back, then punish.
##   Slam   TELEGRAPH 0.7 s (cleaver overhead, glint, dashed ring on the floor
##          showing how far the shockwave will reach), smash, shockwave ring,
##          cleaver stuck in the floor for 0.45 s. Counter: get outside the
##          ring or roll through its band, then punish the stuck cleaver.
##   Half health: roars and calls two skeletons from the floor, then attacks a
##   little faster (telegraphs never drop below 0.5 s).
## Timing is read from warden_frames (sweep / slam / roar per-frame durations).
## The Warden has super armour: hits flash it but never interrupt an attack.

signal phase_changed(phase: int)

const SHOCKWAVE := preload("res://Scenes/Enemies/Shockwave.tscn")
const SKELETON := preload("res://Scenes/Enemies/Skeleton.tscn")

@export var display_name: String = "The Bone Warden"
@export var sweep_range: float = 58.0
@export var slam_range: float = 120.0
@export var attack_cooldown: float = 0.7
@export var phase2_speed: float = 1.15
## Where summoned skeletons rise, relative to the Warden's start position.
@export var summon_offsets: Array[Vector2] = [Vector2(-72, 24), Vector2(72, 24)]

const SWEEP_ACTIVE := [1, 2]
const SLAM_IMPACT_FRAME := 2
const SWEEP_BOXES := {
	"down": [Vector2(0, 6), Vector2(70, 28)],
	"up": [Vector2(0, -50), Vector2(70, 26)],
	"left": [Vector2(-34, -18), Vector2(34, 46)],
	"right": [Vector2(34, -18), Vector2(34, 46)],
}

var phase: int = 1
var current_attack: String = ""
var attack_dir: Vector2 = Vector2.DOWN
var summoned: Array[Enemy] = []
var _timelines: Dictionary = {}
var _attack_t: float = 0.0
var _speed: float = 1.0
var _cooldown: float = 1.0
var _last_attack: String = ""
var _repeat: int = 0
var _impact_done: bool = false
var _marker: Node2D = null
var _home: Vector2 = Vector2.ZERO
var _flash_tween: Tween

@onready var weapon_hitbox: Hitbox = $WeaponHitbox
@onready var weapon_shape: CollisionShape2D = $WeaponHitbox/CollisionShape2D
@onready var shock_hitbox: Hitbox = $ShockHitbox
@onready var sweep_fx: AnimatedSprite2D = $SweepFX


func _ready() -> void:
	super()
	add_to_group("bosses")
	weapon_hitbox.deactivate()
	shock_hitbox.deactivate()
	sweep_fx.visible = false
	sweep_fx.animation_finished.connect(func() -> void: sweep_fx.visible = false)
	for anim in ["sweep", "slam", "roar"]:
		_timelines[anim] = Skeleton.timeline_of(sprite.sprite_frames, anim)
	_home = global_position
	health.changed.connect(func(c: int, m: int) -> void: Events.boss_health_changed.emit(c, m))


func timeline(anim: String) -> Array:
	return _timelines[anim]


## Telegraph length of an attack at the current speed.
func windup_of(anim: String) -> float:
	return timeline(anim)[1] / _speed


func _notice() -> void:
	super()
	Events.boss_started.emit(self)


func _ai(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if current_attack != "":
		_update_attack(delta)
		return
	var p := get_player()
	if not aggro or p == null:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		_play("idle")
		return
	if phase == 1 and health.current * 2 <= health.max_health:
		_start_attack("roar", p)
		return
	var to_p := p.global_position - global_position
	var dist := to_p.length()
	if _cooldown <= 0.0:
		if dist <= sweep_range and _allowed("sweep"):
			_start_attack("sweep", p)
			return
		if dist <= slam_range and _allowed("slam"):
			_start_attack("slam", p)
			return
	if dist > sweep_range * 0.7:
		velocity = velocity.move_toward(move_direction_to(p.global_position) * move_speed, 400.0 * delta)
		_play("walk")
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		_play("idle")
	sprite.flip_h = to_p.x > 0.0


## Never the same attack three times in a row (keeps the fight readable).
func _allowed(attack: String) -> bool:
	return not (attack == _last_attack and _repeat >= 2)


func _start_attack(attack: String, p: Player) -> void:
	current_attack = attack
	_attack_t = 0.0
	_impact_done = false
	velocity = Vector2.ZERO
	_repeat = _repeat + 1 if attack == _last_attack else 1
	_last_attack = attack
	set_ai_state(AIState.TELEGRAPH)
	var to_p := p.global_position - global_position
	attack_dir = to_cardinal(to_p)
	sprite.flip_h = to_p.x > 0.0
	sprite.animation = attack
	sprite.pause()
	sprite.frame = 0
	match attack:
		"sweep":
			var box: Array = SWEEP_BOXES[Player.dir_to_name(attack_dir)]
			weapon_hitbox.position = box[0]
			(weapon_shape.shape as RectangleShape2D).size = box[1]
			weapon_hitbox.knockback_direction = attack_dir
			# glint on the chambered blade tip (upper right, or upper left if flipped)
			telegraph_glint(Vector2(-30.0 if sprite.flip_h else 30.0, -44.0), "boss_windup")
		"slam":
			telegraph_glint(Vector2(0, -60), "blade_glint")
			_marker = SHOCKWAVE.instantiate()
			_marker.set("marker", true)
			get_parent().add_child(_marker)
			_marker.global_position = global_position
		"roar":
			phase = 2
			_speed = phase2_speed
			sprite.speed_scale = 1.0
			AudioManager.play_sfx("boss_roar")
			FX.shake(self, 3.0, 0.8)
			phase_changed.emit(phase)


func _update_attack(delta: float) -> void:
	_attack_t += delta * (_speed if current_attack != "roar" else 1.0)
	var tl: Array = timeline(current_attack)
	var f := 0
	for i in range(tl.size() - 2, -1, -1):
		if _attack_t >= tl[i]:
			f = i
			break
	if sprite.frame != f:
		sprite.frame = f
	velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
	match current_attack:
		"sweep":
			var live: bool = f in SWEEP_ACTIVE and _attack_t < tl[-1]
			if live and not weapon_hitbox.active:
				weapon_hitbox.activate()
				set_ai_state(AIState.ATTACK)
				_play_sweep_fx()
				AudioManager.play_sfx("sword_swing2", 0.05, 2.0)
			elif not live and weapon_hitbox.active:
				weapon_hitbox.deactivate()
				set_ai_state(AIState.RECOVER)
		"slam":
			if f >= SLAM_IMPACT_FRAME and not _impact_done:
				_impact_done = true
				_slam_impact()
		"roar":
			if f >= 1 and not _impact_done:
				_impact_done = true
				_summon()
	if _attack_t >= tl[-1]:
		_end_attack()


func _play_sweep_fx() -> void:
	sweep_fx.visible = true
	sweep_fx.position = Vector2(0, -22) + attack_dir * 10.0
	sweep_fx.play("boss_sweep_" + Player.dir_to_name(attack_dir))


func _slam_impact() -> void:
	set_ai_state(AIState.RECOVER)
	if is_instance_valid(_marker):
		_marker.queue_free()
	var wave: Shockwave = SHOCKWAVE.instantiate()
	wave.source_hitbox = shock_hitbox
	get_parent().add_child(wave)
	wave.global_position = global_position
	AudioManager.play_sfx("boss_slam")
	FX.shake(self, 5.0, 0.35)
	FX.spawn(self, &"dust", global_position + Vector2(-10, 0))
	FX.spawn(self, &"dust", global_position + Vector2(10, 0))


func _summon() -> void:
	for off in summon_offsets:
		var s: Enemy = SKELETON.instantiate()
		get_parent().add_child(s)
		s.global_position = _home + off
		s.active = false
		s.active = true                       # rises with the wake-up grace
		s.aggro = true
		if navigator != null and navigator.has_method("register_enemy"):
			navigator.register_enemy(s)
		summoned.append(s)
		FX.spawn(self, &"poof", s.global_position + Vector2(0, -8))


func _end_attack() -> void:
	weapon_hitbox.deactivate()
	if is_instance_valid(_marker):
		_marker.queue_free()
	current_attack = ""
	_cooldown = attack_cooldown / _speed
	set_ai_state(AIState.CHASE)
	sprite.speed_scale = 1.0
	_play("idle")


func _play(anim: String) -> void:
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func _play_idle() -> void:
	_play("idle")


## Super armour: damage and a white flash, but no knockback or interruption.
func _on_hurt(hitbox: Hitbox) -> void:
	if is_dead:
		return
	if not aggro:
		aggro = true
		_notice()
	AudioManager.play_sfx("enemy_hit", 0.1, 2.0)
	health.take_damage(hitbox.damage)
	if is_dead:
		return
	if _flash_tween:
		_flash_tween.kill()
	sprite.modulate = Color.WHITE.lerp(Color(2.2, 2.2, 2.2), Settings.flash_strength())
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.12)


func _on_death_started() -> void:
	weapon_hitbox.deactivate()
	sweep_fx.visible = false
	if is_instance_valid(_marker):
		_marker.queue_free()
	current_attack = ""
	sprite.modulate = Color.WHITE
	sprite.flip_h = false
	AudioManager.play_sfx("boss_die")
	FX.shake(self, 4.0, 0.6)
	GameState.set_flag("boss_defeated")
	Events.boss_defeated.emit(self)


func uses_separation() -> bool:
	return false
