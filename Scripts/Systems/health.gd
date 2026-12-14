class_name Health
extends Node
## Reusable hit-point component for the player and enemies.

signal changed(current: int, maximum: int)
signal damaged(amount: int)
signal healed(amount: int)
signal died

@export var max_health: int = 3
var current: int = 0


func _ready() -> void:
	current = max_health


func take_damage(amount: int) -> void:
	if current <= 0 or amount <= 0:
		return
	current = maxi(0, current - amount)
	damaged.emit(amount)
	changed.emit(current, max_health)
	if current == 0:
		died.emit()


func heal(amount: int) -> int:
	if current <= 0 or amount <= 0:
		return 0
	var before := current
	current = mini(max_health, current + amount)
	var gained := current - before
	if gained > 0:
		healed.emit(gained)
		changed.emit(current, max_health)
	return gained


func is_dead() -> bool:
	return current <= 0


func is_full() -> bool:
	return current >= max_health
