extends Node
## Global signal bus (autoloaded as `Events`) for messages that the HUD shows
## on screen, so world objects do not need a reference to the HUD.

## A short notice near the bottom of the screen ("Locked. Needs the Iron Key.").
signal message_shown(text: String)
## A sign's text in the dialogue box while the player stands next to it.
signal dialog_opened(text: String, source: Node)
signal dialog_closed(source: Node)
## Boss encounter (HUD boss bar).
signal boss_started(boss: Node)
signal boss_health_changed(current: int, maximum: int)
signal boss_defeated(boss: Node)
## The run was saved at a shrine (HUD save confirmation).
signal game_saved

## The last notice, kept for tests and debugging.
var last_message: String = ""


func show_message(text: String) -> void:
	last_message = text
	message_shown.emit(text)
