class_name Shockwave
extends Node2D
## The Bone Warden's slam shockwave: a ring of dust that expands from the
## impact point. The knight is hit when the ring's band passes their feet,
## unless they are invulnerable (a dodge roll through the band works) or
## already outside `max_radius`.
## In "marker" mode it only draws the telegraph: a dashed circle at the
## radius the ring will reach, shown while the Warden raises its cleaver.

@export var max_radius: float = 96.0
@export var start_radius: float = 12.0
@export var expand_time: float = 0.55
@export var band: float = 6.0
@export var marker: bool = false

var radius: float = 0.0
var source_hitbox: Hitbox = null
var _t: float = 0.0
var _hit_done: bool = false

const DUST := Color(0.92, 0.88, 0.76, 0.9)       # bone 4
const DUST_DIM := Color(0.74, 0.69, 0.55, 0.55)  # bone 3
const MARK := Color(0.92, 0.88, 0.76, 0.35)


func _ready() -> void:
	z_index = -1 if marker else 1
	radius = max_radius if marker else start_radius


func _physics_process(delta: float) -> void:
	if marker:
		queue_redraw()
		return
	_t += delta
	radius = lerpf(start_radius, max_radius, clampf(_t / expand_time, 0.0, 1.0))
	if not _hit_done:
		_check_player()
	queue_redraw()
	if _t >= expand_time + 0.15:
		queue_free()


func _check_player() -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or p.is_dead() or source_hitbox == null or not is_instance_valid(source_hitbox):
		return
	var d := p.global_position.distance_to(global_position)
	if absf(d - radius) <= band:
		if p.hurtbox.receive_hit(source_hitbox):
			_hit_done = true


func _draw() -> void:
	if marker:
		var segs := 28
		for i in segs:
			if i % 2 == 0:
				var a0 := TAU * i / segs
				var a1 := TAU * (i + 1) / segs
				draw_arc(Vector2.ZERO, radius, a0, a1, 3, MARK, 1.0, false)
		return
	var fade := 1.0 - clampf((_t - expand_time) / 0.15, 0.0, 1.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(DUST, DUST.a * fade), 2.0, false)
	draw_arc(Vector2.ZERO, maxf(1.0, radius - 3.0), 0.0, TAU, 48,
			Color(DUST_DIM, DUST_DIM.a * fade), 1.0, false)
