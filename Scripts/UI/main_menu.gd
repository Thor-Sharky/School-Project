extends Node
## Title screen: the Hall of Bones drifts by in the background while the logo
## and menu sit on top. Continue (when a save exists) / New Game / Options /
## Controls / Quit. A save that cannot be read is ignored and the hint line
## says so.

const GAME_SCENE := "res://Main.tscn"
const DRIFT_SPEED := 9.0          # px per second

@onready var backdrop: Room = $World/Backdrop
@onready var camera: Camera2D = $World/Camera
@onready var logo: TextureRect = $UI/Logo
@onready var tagline: Label = $UI/Tagline
@onready var menu: VBoxContainer = $UI/Menu
@onready var continue_button: Button = $UI/Menu/Continue
@onready var start_button: Button = $UI/Menu/Start
@onready var hint: Label = $UI/Hint
@onready var options_button: Button = $UI/Menu/Options
@onready var controls_button: Button = $UI/Menu/Controls
@onready var quit_button: Button = $UI/Menu/Quit
@onready var options: OptionsMenu = $UI/OptionsMenu
@onready var controls: ControlsPanel = $UI/ControlsPanel
@onready var version_label: Label = $UI/Version

var _drift_dir: float = 1.0
var _starting: bool = false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	version_label.text = "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	get_tree().paused = false
	GameState.run_active = false
	quit_button.visible = not OS.has_feature("web")
	var save := SaveGame.read()
	continue_button.visible = not save.is_empty()
	if SaveGame.last_error != "":
		hint.text = SaveGame.error_message()
		hint.add_theme_color_override("font_color", Color(0.95, 0.6, 0.45))
	continue_button.pressed.connect(_on_continue)
	start_button.pressed.connect(_on_start)
	options_button.pressed.connect(_open_sub.bind(options))
	controls_button.pressed.connect(_open_sub.bind(controls))
	quit_button.pressed.connect(AudioManager.quit_game)
	options.closed.connect(_close_sub.bind(options_button))
	controls.closed.connect(_close_sub.bind(controls_button))
	UISounds.wire(menu)
	var rect := backdrop.get_world_rect()
	camera.limit_left = int(rect.position.x)
	camera.limit_top = int(rect.position.y)
	camera.limit_right = int(rect.end.x)
	camera.limit_bottom = int(rect.end.y)
	camera.position = Vector2(rect.position.x + 320.0, rect.get_center().y)
	AudioManager.play_music("title", 1.5)
	_intro()
	UISounds.focus_quietly(continue_button if continue_button.visible else start_button)


func _process(delta: float) -> void:
	# Drift slowly back and forth along the hall.
	var rect := backdrop.get_world_rect()
	camera.position.x += DRIFT_SPEED * _drift_dir * delta
	if camera.position.x > rect.end.x - 320.0:
		_drift_dir = -1.0
	elif camera.position.x < rect.position.x + 320.0:
		_drift_dir = 1.0


func _intro() -> void:
	logo.modulate.a = 0.0
	tagline.modulate.a = 0.0
	menu.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(logo, "modulate:a", 1.0, 0.8)
	t.tween_property(tagline, "modulate:a", 1.0, 0.4)
	t.tween_property(menu, "modulate:a", 1.0, 0.4)


func _on_continue() -> void:
	if _starting or SceneFader.is_busy():
		return
	var save := SaveGame.read()
	if save.is_empty():
		continue_button.visible = false
		return
	SaveGame.pending = save
	_begin()


func _on_start() -> void:
	if _starting or SceneFader.is_busy():
		return
	SaveGame.pending = {}
	_begin()


func _begin() -> void:
	_starting = true
	for b in menu.get_children():
		if b is Button:
			b.disabled = true
	SceneFader.change_scene(GAME_SCENE, 0.5)


func _open_sub(sub: Control) -> void:
	menu.visible = false
	tagline.visible = false
	sub.open()


func _close_sub(focus_back: Button) -> void:
	menu.visible = true
	tagline.visible = true
	UISounds.focus_quietly(focus_back)
