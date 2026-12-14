class_name UISounds
extends RefCounted
## Shared menu behaviour: hovering a button focuses it (so mouse and
## keyboard/gamepad share one highlight), and focus changes / presses play
## the UI sounds.

static var _quiet_until_frame: int = -1


## Wires every Button and Slider under `root`.
static func wire(root: Node) -> void:
	for node in root.find_children("*", "Control", true, false):
		if node is BaseButton or node is Slider:
			_wire_control(node)


static func _wire_control(c: Control) -> void:
	if c.has_meta("ui_sounds_wired"):
		return
	c.set_meta("ui_sounds_wired", true)
	c.focus_entered.connect(_on_focus.bind(c))
	c.mouse_entered.connect(func() -> void:
		if c.is_visible_in_tree() and c.focus_mode != Control.FOCUS_NONE and not c.has_focus():
			c.grab_focus())
	if c is BaseButton:
		c.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_back" if c.name in ["Back", "Resume"] else "ui_select"))


static func _on_focus(_c: Control) -> void:
	if Engine.get_process_frames() <= _quiet_until_frame:
		return
	AudioManager.play_sfx("ui_move", 0.0, -2.0)


## Gives `c` keyboard focus without the focus sound (used when a menu opens).
static func focus_quietly(c: Control) -> void:
	_quiet_until_frame = Engine.get_process_frames() + 1
	c.grab_focus()
