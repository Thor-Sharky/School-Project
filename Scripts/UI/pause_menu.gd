class_name PauseMenu
extends CanvasLayer
## Pause menu (Esc / P / Start). Pauses the scene tree, muffles the music and
## offers Resume / Options / Controls / Restart / Main Menu / Quit.
## Runs while the tree is paused (process mode Always).

signal pause_changed(paused: bool)

const MAIN_MENU_SCENE := "res://Scenes/MainMenu/MainMenu.tscn"
const GAME_SCENE := "res://Main.tscn"

## Returns false while pausing is not allowed (e.g. after the run ended).
var can_pause: Callable = func() -> bool: return true
var is_open: bool = false

@onready var root: Control = $Root
@onready var panel: Control = $Root/Center/Panel
@onready var resume_button: Button = $Root/Center/Panel/VBox/Resume
@onready var options_button: Button = $Root/Center/Panel/VBox/Options
@onready var controls_button: Button = $Root/Center/Panel/VBox/Controls
@onready var restart_button: Button = $Root/Center/Panel/VBox/Restart
@onready var menu_button: Button = $Root/Center/Panel/VBox/MainMenu
@onready var quit_button: Button = $Root/Center/Panel/VBox/Quit
@onready var options: OptionsMenu = $Root/OptionsMenu
@onready var controls: ControlsPanel = $Root/ControlsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false
	quit_button.visible = not OS.has_feature("web")
	resume_button.pressed.connect(resume)
	options_button.pressed.connect(_open_sub.bind(options))
	controls_button.pressed.connect(_open_sub.bind(controls))
	restart_button.pressed.connect(_leave.bind(GAME_SCENE))
	menu_button.pressed.connect(_leave.bind(MAIN_MENU_SCENE))
	quit_button.pressed.connect(AudioManager.quit_game)
	options.closed.connect(_close_sub.bind(options_button))
	controls.closed.connect(_close_sub.bind(controls_button))
	UISounds.wire(panel)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if not is_open:
			if can_pause.call() and not SceneFader.is_busy():
				open()
		elif options.visible:
			options.close()
		elif controls.visible:
			controls.close()
		else:
			resume()
	elif is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume()


func open() -> void:
	if is_open:
		return
	is_open = true
	get_tree().paused = true
	root.visible = true
	panel.visible = true
	options.visible = false
	controls.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.set_music_muffled(true)
	AudioManager.play_sfx("pause")
	UISounds.focus_quietly(resume_button)
	pause_changed.emit(true)


func resume() -> void:
	if not is_open:
		return
	is_open = false
	root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	AudioManager.set_music_muffled(false)
	pause_changed.emit(false)


func _open_sub(sub: Control) -> void:
	panel.visible = false
	sub.open()


func _close_sub(focus_back: Button) -> void:
	panel.visible = true
	UISounds.focus_quietly(focus_back)


func _leave(scene_path: String) -> void:
	if SceneFader.is_busy():
		return
	AudioManager.set_music_muffled(false)
	SceneFader.change_scene(scene_path)
