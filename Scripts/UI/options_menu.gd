class_name OptionsMenu
extends PanelContainer
## Options panel (music / sound volume, fullscreen), used by the main menu and
## the pause menu. Changes apply immediately and are saved when it closes.

signal closed

var _syncing: bool = false

@onready var music_slider: HSlider = $VBox/Grid/MusicSlider
@onready var music_value: Label = $VBox/Grid/MusicValue
@onready var sfx_slider: HSlider = $VBox/Grid/SfxSlider
@onready var sfx_value: Label = $VBox/Grid/SfxValue
@onready var fullscreen_box: CheckBox = $VBox/Grid/Fullscreen
@onready var back_button: Button = $VBox/Back


func _ready() -> void:
	visible = false
	_sync_from_settings()
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	fullscreen_box.toggled.connect(_on_fullscreen_toggled)
	back_button.pressed.connect(close)
	UISounds.wire(self)


func open() -> void:
	_sync_from_settings()
	visible = true
	UISounds.focus_quietly(music_slider)


func close() -> void:
	if not visible:
		return
	Settings.save_settings()
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_back")
		close()


func _sync_from_settings() -> void:
	_syncing = true
	music_slider.value = Settings.music_volume
	sfx_slider.value = Settings.sfx_volume
	fullscreen_box.button_pressed = Settings.fullscreen
	_update_labels()
	_syncing = false


func _update_labels() -> void:
	music_value.text = "%d%%" % roundi(music_slider.value * 100.0)
	sfx_value.text = "%d%%" % roundi(sfx_slider.value * 100.0)


func _on_music_changed(v: float) -> void:
	_update_labels()
	if not _syncing:
		Settings.set_music_volume(v)


func _on_sfx_changed(v: float) -> void:
	_update_labels()
	if not _syncing:
		Settings.set_sfx_volume(v)
		AudioManager.play_sfx("coin")


func _on_fullscreen_toggled(on: bool) -> void:
	if not _syncing:
		Settings.set_fullscreen(on)
