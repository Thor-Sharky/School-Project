extends Node
## Plays sound effects and music (autoloaded as `AudioManager`).
## Filled in during Stage 7; the API exists early so gameplay code can call it.


func play_sfx(_sfx_name: String, _pitch_variation: float = 0.0, _volume_db: float = 0.0) -> void:
	pass


func play_music(_track_name: String) -> void:
	pass


func stop_music() -> void:
	pass
