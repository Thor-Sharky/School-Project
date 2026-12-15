extends Node
## The save file (autoloaded as `SaveGame`). Handbook 48.3 / 54:
##  * one JSON file with a format version, so a future build can migrate or
##    refuse it;
##  * written atomically: the new data goes to a temporary file that then
##    replaces the old one, so a crash mid-save never leaves half a file;
##  * a file that cannot be read, or that comes from a newer build, is
##    ignored (and the menu says so) instead of crashing the game.
## Only praying at a shrine writes it (see Shrine). Its content is
## `GameState.to_dict()`: hearts, coins, keys, statistics, world flags and
## the memory of every persistent object by stable id (`<room id>/<node path>`).

const FORMAT := 1

## Overridable for tests.
var path: String = "user://savegame.json"
## "" after a good read; "corrupt" or "newer" when the last read was refused.
var last_error: String = ""
## Set by Continue / "Rise at the shrine": the next Main scene restores this
## state instead of starting a new run.
var pending: Dictionary = {}


func write(state: Dictionary) -> bool:
	var data := {
		"format": FORMAT,
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"saved_at": Time.get_datetime_string_from_system(true),
		"state": state,
	}
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("SaveGame: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		# Some platforms refuse to rename over an existing file.
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_warning("SaveGame: cannot replace %s (%s)" % [path, error_string(err)])
		return false
	return true


## The saved state, or {} when there is no usable save (see `last_error`).
func read() -> Dictionary:
	last_error = ""
	var p := path
	if not FileAccess.file_exists(p):
		# A save interrupted between writing and renaming left only the new file.
		if FileAccess.file_exists(path + ".tmp"):
			p = path + ".tmp"
		else:
			return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(data) != TYPE_DICTIONARY or not data.has("format") or not data.has("state") \
			or typeof(data["state"]) != TYPE_DICTIONARY:
		last_error = "corrupt"
		return {}
	if int(data["format"]) > FORMAT:
		last_error = "newer"
		return {}
	return data["state"]


func has_save() -> bool:
	return not read().is_empty()


func erase() -> void:
	for p in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Human-readable reason for the last refused read ("" if none).
func error_message() -> String:
	match last_error:
		"corrupt":
			return "The save file could not be read, so it was ignored."
		"newer":
			return "The save file is from a newer version of the game, so it was ignored."
	return ""
