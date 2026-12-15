extends Node
## Global run state shared between scenes (autoloaded as `GameState`).
## Holds the player's coins, keys, run statistics and the victory flag.

signal coins_changed(total: int)
signal keys_changed
signal victory_reached
signal flag_set(flag: String)

const KEY_NAMES := {"iron": "Iron Key", "gold": "Gold Key"}

var coins: int = 0
var keys: Dictionary = {}          # key_id (String) -> count (int)
var enemies_defeated: int = 0
var run_time: float = 0.0
var run_active: bool = false
var victory: bool = false
## World flags that persist in the save (boss defeated, shortcut opened, ...).
var flags: Dictionary = {}


func reset_run() -> void:
	coins = 0
	keys.clear()
	flags.clear()
	enemies_defeated = 0
	run_time = 0.0
	run_active = true
	victory = false
	coins_changed.emit(coins)
	keys_changed.emit()


func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)


func add_key(key_id: String) -> void:
	keys[key_id] = key_count(key_id) + 1
	keys_changed.emit()


func key_count(key_id: String) -> int:
	return int(keys.get(key_id, 0))


func has_key(key_id: String) -> bool:
	return key_count(key_id) > 0


## Spends one key of `key_id`. Returns false (and changes nothing) if none is held.
func use_key(key_id: String) -> bool:
	if not has_key(key_id):
		return false
	keys[key_id] = key_count(key_id) - 1
	if keys[key_id] <= 0:
		keys.erase(key_id)
	keys_changed.emit()
	return true


func set_flag(flag: String) -> void:
	if not flags.has(flag):
		flags[flag] = true
		flag_set.emit(flag)


func has_flag(flag: String) -> bool:
	return flags.has(flag)


static func key_display_name(key_id: String) -> String:
	return KEY_NAMES.get(key_id, key_id.capitalize() + " Key")


func trigger_victory() -> void:
	if victory:
		return
	victory = true
	run_active = false
	victory_reached.emit()


func _process(delta: float) -> void:
	if run_active and not get_tree().paused:
		run_time += delta
