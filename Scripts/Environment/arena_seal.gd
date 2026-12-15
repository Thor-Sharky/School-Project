class_name ArenaSeal
extends StaticBody2D
## The boss arena's lock (handbook 48.4): an arcane ward across the bottom of
## the Gate of Dawn's staircase. When the knight climbs into the stair hall
## the ward rises behind them and the dormant Bone Warden awakens; when the
## Warden falls the ward fades. Once the boss is defeated it never rises again.

signal sealed
signal released

const FRAMES := preload("res://Resources/SpriteFrames/world_frames.tres")

## Width of the ward in tiles; the node sits at its bottom centre.
@export var width_tiles: int = 12
## Where the knight must stand to trigger it, relative to this node (kept
## well above the ward so it never rises on top of the knight).
@export var trigger_rect: Rect2 = Rect2(-176, -224, 352, 176)

var is_sealed: bool = false
var is_done: bool = false
var _segments: Array[AnimatedSprite2D] = []

@onready var shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("persistent")
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width_tiles * 16, 10)
	shape.shape = rect
	shape.position = Vector2(0, -5)
	shape.disabled = true
	for i in width_tiles:
		var s := AnimatedSprite2D.new()
		s.sprite_frames = FRAMES
		s.animation = &"ward"
		s.offset = Vector2(0, -14)
		s.position = Vector2((i - width_tiles * 0.5 + 0.5) * 16.0, 0)
		s.visible = false
		add_child(s)
		_segments.append(s)
	Events.boss_defeated.connect(_on_boss_defeated)


func _physics_process(_delta: float) -> void:
	if is_sealed or is_done:
		return
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or p.is_dead():
		return
	if Rect2(global_position + trigger_rect.position, trigger_rect.size).has_point(p.global_position):
		engage()


## The boss of this seal's room (null if there is none or it is dead).
func find_boss() -> Enemy:
	var room := _find_room()
	for node in get_tree().get_nodes_in_group("bosses"):
		var b := node as Enemy
		if b and not b.is_dead and (room == null or room.is_ancestor_of(b)):
			return b
	return null


func engage() -> void:
	var boss := find_boss()
	if boss == null:
		is_done = true
		return
	is_sealed = true
	shape.set_deferred("disabled", false)
	for s in _segments:
		s.visible = true
		s.modulate.a = 1.0
		s.play(&"ward_rise")
		s.animation_finished.connect(func() -> void: s.play(&"ward"), CONNECT_ONE_SHOT)
	AudioManager.play_sfx("gate_open")
	FX.shake(self, 3.0, 0.4)
	boss.awaken()
	sealed.emit()


func _on_boss_defeated(_boss: Node) -> void:
	if not is_sealed:
		is_done = true
		return
	get_tree().create_timer(1.2, false).timeout.connect(release)


func release() -> void:
	if not is_sealed:
		return
	is_sealed = false
	is_done = true
	shape.set_deferred("disabled", true)
	AudioManager.play_sfx("secret")
	for s in _segments:
		var t := s.create_tween()
		t.tween_property(s, "modulate:a", 0.0, 0.6)
		t.tween_callback(s.hide)
	released.emit()


func apply_memory() -> void:
	if GameState.has_flag("boss_defeated"):
		is_done = true


func _find_room() -> Room:
	var n := get_parent()
	while n:
		if n is Room:
			return n
		n = n.get_parent()
	return null
