extends Node
## Global run state shared between scenes (autoloaded as `GameState`).
## Holds the player's coins, keys and run statistics.

signal coins_changed(total: int)
signal keys_changed

var coins: int = 0
var keys: Dictionary = {}          # key_id (String) -> count (int)
var enemies_defeated: int = 0
var run_time: float = 0.0
var run_active: bool = false


func reset_run() -> void:
	coins = 0
	keys.clear()
	enemies_defeated = 0
	run_time = 0.0
	run_active = true
	coins_changed.emit(coins)
	keys_changed.emit()


func _process(delta: float) -> void:
	if run_active and not get_tree().paused:
		run_time += delta
