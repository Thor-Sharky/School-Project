class_name ControlsPanel
extends PanelContainer
## Lists every action with its keyboard key and gamepad button and lets the
## player rebind them: choose a box, then press the new key or button (Esc
## cancels). A key already used elsewhere swaps places with the old one.
## Bindings are saved with the other settings. Used by the main menu and the
## pause menu.

signal closed

const HINT := "Choose a box, then press a key or button."
const FIXED := "Esc pauses, F11 fullscreen, F3 debug view."

## The action and slot ("key" / "pad") waiting for a new input, if any.
var listening_action: String = ""
var listening_slot: String = ""
var slot_buttons: Dictionary = {}     # "action/slot" -> Button

@onready var grid: GridContainer = $VBox/Grid
@onready var hint: Label = $VBox/Hint
@onready var reset_button: Button = $VBox/Buttons/Reset
@onready var back_button: Button = $VBox/Buttons/Back


func _ready() -> void:
	visible = false
	_build_rows()
	back_button.pressed.connect(close)
	reset_button.pressed.connect(_on_reset)
	Settings.bindings_changed.connect(refresh)
	UISounds.wire(self)
	refresh()


func _build_rows() -> void:
	for header in ["", "Keyboard", "Gamepad"]:
		var h := Label.new()
		h.text = header
		h.theme_type_variation = &"DimLabel"
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(h)
	for action in Settings.REMAPPABLE:
		var label := Label.new()
		label.text = Settings.REMAPPABLE[action]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(label)
		for slot in ["key", "pad"]:
			var b := Button.new()
			b.name = "%s_%s" % [action, slot]
			b.custom_minimum_size = Vector2(64 if slot == "key" else 80, 0)
			b.pressed.connect(start_listening.bind(action, slot))
			grid.add_child(b)
			slot_buttons["%s/%s" % [action, slot]] = b


func open() -> void:
	_stop_listening()
	refresh()
	visible = true
	UISounds.focus_quietly(slot_buttons["%s/key" % Settings.REMAPPABLE.keys()[0]])


func close() -> void:
	if not visible:
		return
	_stop_listening()
	Settings.save_settings()
	visible = false
	closed.emit()


func refresh() -> void:
	for id in slot_buttons:
		var parts: PackedStringArray = id.split("/")
		var b: Button = slot_buttons[id]
		if parts[0] == listening_action and parts[1] == listening_slot:
			b.text = "press..."
		else:
			b.text = Settings.binding_text(parts[0], parts[1])
	reset_button.disabled = Settings.bindings_are_default()


func start_listening(action: String, slot: String) -> void:
	listening_action = action
	listening_slot = slot
	hint.text = "Press a %s for %s. Esc cancels." % ["key" if slot == "key" else "gamepad button",
			Settings.REMAPPABLE[action]]
	refresh()


func is_listening() -> bool:
	return listening_action != ""


func _stop_listening() -> void:
	listening_action = ""
	listening_slot = ""
	if hint:
		hint.text = HINT


## While waiting for a binding, every key and button goes here first, before
## the buttons can use it for navigation.
func _input(event: InputEvent) -> void:
	if not visible or not is_listening():
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var b: Button = slot_buttons["%s/%s" % [listening_action, listening_slot]]
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		AudioManager.play_sfx("ui_back")
		_stop_listening()
		refresh()
		return
	if not Settings.can_bind(event, listening_slot):
		hint.text = "That %s can't be used here." % ("key" if listening_slot == "key" else "input")
		AudioManager.play_sfx("locked")
		return
	var action := listening_action
	var swapped := Settings.rebind(action, listening_slot, event)
	_stop_listening()
	if swapped != "":
		hint.text = "Swapped with %s." % Settings.REMAPPABLE[swapped]
	AudioManager.play_sfx("ui_select")
	refresh()
	b.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and not is_listening() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_back")
		close()


func _on_reset() -> void:
	Settings.reset_bindings()
	hint.text = "Default controls restored."
	UISounds.focus_quietly(back_button)
