extends CanvasLayer
## Full-screen fade used for every scene change (autoloaded as `SceneFader`).

signal faded_out
signal faded_in

@onready var _rect: ColorRect = $Fade

var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect.color.a = 0.0
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Fades to black, swaps to `scene_path`, then fades back in.
func change_scene(scene_path: String, duration: float = 0.35) -> void:
	if _busy:
		return
	_busy = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_rect, "color:a", 1.0, duration)
	await tween.finished
	faded_out.emit()
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	var tween_in := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween_in.tween_property(_rect, "color:a", 0.0, duration)
	await tween_in.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	faded_in.emit()


func is_busy() -> bool:
	return _busy
