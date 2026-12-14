class_name Hitbox
extends Area2D
## Deals damage to Hurtbox areas it overlaps while `active`.
## Monitoring stays on permanently; `active` gates whether hits are applied,
## so repositioning + activating never misses an overlap.

signal hit_landed(hurtbox: Hurtbox)

@export var damage: int = 1
@export var knockback_force: float = 150.0
@export var active: bool = true
## true: each hurtbox can be hit once per activation (sword swings).
## false: keeps trying every frame (contact damage; the victim's i-frames gate it).
@export var hit_once_per_activation: bool = true
## If non-zero, knockback uses this direction instead of "away from the hitbox".
var knockback_direction: Vector2 = Vector2.ZERO
## The entity that owns this hitbox (used to ignore self-hits and for stats).
var source: Node = null

var _already_hit: Dictionary = {}


func _ready() -> void:
	monitoring = true
	monitorable = false
	if source == null:
		source = owner


func activate() -> void:
	_already_hit.clear()
	active = true


func deactivate() -> void:
	active = false


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for area in get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.owner == source:
			continue
		if hit_once_per_activation and _already_hit.has(hurtbox):
			continue
		if hurtbox.receive_hit(self):
			_already_hit[hurtbox] = true
			hit_landed.emit(hurtbox)


func get_knockback(target_position: Vector2) -> Vector2:
	var dir := knockback_direction
	if dir == Vector2.ZERO:
		dir = (target_position - global_position).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.DOWN
	return dir * knockback_force
