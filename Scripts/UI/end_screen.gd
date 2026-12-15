class_name EndScreen
extends Control
## Shared script for the Game Over and Victory screens: shows the hero, a
## title, the run's statistics and Retry / Main Menu buttons.

const GAME_SCENE := "res://Main.tscn"
const MENU_SCENE := "res://Scenes/MainMenu/MainMenu.tscn"

@export var victory: bool = false

@onready var hero: AnimatedSprite2D = $Hero
@onready var glow: TextureRect = $Glow
@onready var title: Label = $Content/Title
@onready var subtitle: Label = $Content/Subtitle
@onready var stats: Control = $Content/Stats
@onready var coins_value: Label = $Content/Stats/Grid/CoinsValue
@onready var kills_value: Label = $Content/Stats/Grid/KillsValue
@onready var time_value: Label = $Content/Stats/Grid/TimeValue
@onready var buttons: Control = $Content/Buttons
@onready var retry_button: Button = $Content/Buttons/Retry
@onready var menu_button: Button = $Content/Buttons/MainMenu

var _leaving: bool = false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	coins_value.text = str(GameState.coins)
	kills_value.text = str(GameState.enemies_defeated)
	time_value.text = format_time(GameState.run_time)
	if not victory and GameState.run_saved and SaveGame.has_save():
		# Death is a setback, not the end (handbook 54): back to the last shrine.
		retry_button.text = "Rise at the Shrine"
		retry_button.pressed.connect(_rise)
	else:
		retry_button.pressed.connect(_leave.bind(GAME_SCENE))
	menu_button.pressed.connect(_leave.bind(MENU_SCENE))
	UISounds.wire(buttons)
	if victory:
		hero.play("idle_down")
		AudioManager.play_music("ending", 0.6)
	else:
		hero.play("death")
		AudioManager.play_sfx("game_over")
		AudioManager.play_music("gameover", 2.5)
	_intro()
	UISounds.focus_quietly(retry_button)


static func format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]


func _process(delta: float) -> void:
	if victory:
		glow.rotation += delta * 0.1


func _intro() -> void:
	for c in [title, subtitle, stats, buttons]:
		c.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(0.3)
	t.tween_property(title, "modulate:a", 1.0, 0.5)
	t.tween_property(subtitle, "modulate:a", 1.0, 0.4)
	t.tween_property(stats, "modulate:a", 1.0, 0.4)
	t.tween_property(buttons, "modulate:a", 1.0, 0.3)


func _rise() -> void:
	if _leaving or SceneFader.is_busy():
		return
	SaveGame.pending = SaveGame.read()
	_leave(GAME_SCENE)


func _leave(path: String) -> void:
	if _leaving or SceneFader.is_busy():
		return
	_leaving = true
	SceneFader.change_scene(path, 0.45)
