extends Node
## Global run state shared between scenes (autoloaded as `GameState`).
## Holds the player's coins, keys, run statistics, the victory flag and the
## world's memory (what was opened, killed, taken, broken), which is exactly
## what the save file stores (see SaveGame, `to_dict()` / `from_dict()`).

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
## Memory of persistent objects: stable id (`<room id>/<node path>`) -> state
## ("open", "dead", "taken", "broken", "lit").
var world: Dictionary = {}
var deaths: int = 0
## Hearts gained from heart containers on top of the knight's base health.
var bonus_hearts: int = 0
## Stable id of the last shrine prayed at ("" = none yet).
var shrine_id: String = ""
## True once this run has a save to return to (a shrine was used, or the run
## was continued from one).
var run_saved: bool = false


func reset_run() -> void:
	coins = 0
	keys.clear()
	flags.clear()
	world.clear()
	deaths = 0
	bonus_hearts = 0
	shrine_id = ""
	run_saved = false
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


## Remembers the state of a persistent object (ignored for an empty id).
func remember(id: String, state: String) -> void:
	if id != "":
		world[id] = state


func recall(id: String) -> String:
	return str(world.get(id, ""))


## Rooms the knight has entered are shown on the map (saved with the world).
func mark_visited(room_id: String) -> void:
	if room_id != "" and not is_visited(room_id):
		remember(room_id, "visited")


func is_visited(room_id: String) -> bool:
	return recall(room_id) == "visited"


## Stable id of a node placed in a room scene: "<room id>/<path in the room>".
## Nodes created at runtime (loot, summoned enemies) have none ("").
static func world_id(node: Node) -> String:
	var n := node.get_parent()
	while n:
		if n is Room:
			if node.owner != n:
				return ""
			return "%s/%s" % [(n as Room).room_id, n.get_path_to(node)]
		n = n.get_parent()
	return ""


# ------------------------------------------------------------------- save data
func to_dict() -> Dictionary:
	return {
		"coins": coins,
		"keys": keys.duplicate(),
		"enemies_defeated": enemies_defeated,
		"run_time": run_time,
		"deaths": deaths,
		"bonus_hearts": bonus_hearts,
		"shrine": shrine_id,
		"flags": flags.keys(),
		"world": world.duplicate(),
	}


## Restores a run from `to_dict()` data (values are type-checked, since the
## file may have been edited by hand).
func from_dict(d: Dictionary) -> void:
	reset_run()
	coins = maxi(0, int(d.get("coins", 0)))
	var k = d.get("keys", {})
	if k is Dictionary:
		for key_id in k:
			if int(k[key_id]) > 0:
				keys[str(key_id)] = int(k[key_id])
	enemies_defeated = maxi(0, int(d.get("enemies_defeated", 0)))
	run_time = maxf(0.0, float(d.get("run_time", 0.0)))
	deaths = maxi(0, int(d.get("deaths", 0)))
	bonus_hearts = clampi(int(d.get("bonus_hearts", 0)), 0, 10)
	shrine_id = str(d.get("shrine", ""))
	var f = d.get("flags", [])
	if f is Array:
		for flag in f:
			flags[str(flag)] = true
	var w = d.get("world", {})
	if w is Dictionary:
		for id in w:
			world[str(id)] = str(w[id])
	run_saved = true
	coins_changed.emit(coins)
	keys_changed.emit()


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
