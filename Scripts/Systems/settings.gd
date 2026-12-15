extends Node
## Player options (autoloaded as `Settings`): music / sound volume,
## fullscreen, screen shake, reduced flashing and key bindings.
## Stored in user://settings.cfg and applied at start-up.

signal changed
signal bindings_changed

## Settings file (tests point this somewhere else).
var path: String = "user://settings.cfg"
const SHAKE_NAMES := ["Off", "Low", "Full"]
const SHAKE_SCALES := [0.0, 0.5, 1.0]
## Actions the player can rebind, in the order the Controls panel lists them.
const REMAPPABLE := {
	"move_up": "Move up", "move_down": "Move down", "move_left": "Move left",
	"move_right": "Move right", "attack": "Attack", "dodge": "Dodge",
	"interact": "Interact", "map": "Map", "pause": "Pause",
}
## Keys that can never be bound to an action (Esc always pauses and backs out
## of menus; F3 and F11 are the debug overlay and fullscreen toggles).
const RESERVED_KEYS := [KEY_ESCAPE, KEY_F3, KEY_F11]
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}

var music_volume: float = 0.8      # 0..1
var sfx_volume: float = 0.9        # 0..1
var fullscreen: bool = false
## Screen shake: 0 Off, 1 Low, 2 Full.
var shake_level: int = 2
## Softer hit flashes, no blinking or pulsing.
var reduced_flashing: bool = false

## The project's own bindings, captured before the saved ones are applied.
var _default_events: Dictionary = {}    # action -> Array[InputEvent]

## Bus levels from the bus layout; the sliders scale on top of these.
var _base_db: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in [&"Music", &"SFX"]:
		var idx := AudioServer.get_bus_index(bus)
		_base_db[bus] = AudioServer.get_bus_volume_db(idx) if idx >= 0 else 0.0
	_capture_default_bindings()
	load_settings()
	apply()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		set_fullscreen(not fullscreen)
		get_viewport().set_input_as_handled()


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_bus(&"Music", music_volume)
	changed.emit()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_bus(&"SFX", sfx_volume)
	changed.emit()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_window()
	changed.emit()


func set_shake_level(level: int) -> void:
	shake_level = clampi(level, 0, SHAKE_NAMES.size() - 1)
	changed.emit()


## Multiplier for every screen shake (0 = off).
func shake_scale() -> float:
	return SHAKE_SCALES[shake_level]


func set_reduced_flashing(on: bool) -> void:
	reduced_flashing = on
	changed.emit()


## How strong hit flashes are: 1 normally, about a third with reduced flashing.
func flash_strength() -> float:
	return 0.35 if reduced_flashing else 1.0


func apply() -> void:
	_apply_bus(&"Music", music_volume)
	_apply_bus(&"SFX", sfx_volume)
	_apply_window()


## Effective bus level for a 0..1 slider value.
func bus_db(bus: StringName, linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return float(_base_db.get(bus, 0.0)) + linear_to_db(linear)


func _apply_bus(bus: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, bus_db(bus, linear))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("comfort", "shake_level", shake_level)
	cfg.set_value("comfort", "reduced_flashing", reduced_flashing)
	for action in REMAPPABLE:
		cfg.set_value("input", action, _serialize_events(InputMap.action_get_events(action)))
	var err := cfg.save(path)
	if err != OK:
		push_warning("Settings: could not save %s (error %d)" % [path, err])


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
	shake_level = clampi(int(cfg.get_value("comfort", "shake_level", shake_level)), 0, SHAKE_NAMES.size() - 1)
	reduced_flashing = bool(cfg.get_value("comfort", "reduced_flashing", reduced_flashing))
	for action in REMAPPABLE:
		if not cfg.has_section_key("input", action):
			continue
		var saved = cfg.get_value("input", action)
		if saved is Array:
			var events := _deserialize_events(saved)
			# A binding list without any key would leave the action unusable.
			if events.any(func(e: InputEvent) -> bool: return e is InputEventKey):
				_set_events(action, events)


## Back to the defaults (volumes, comfort options, bindings); not saved.
func reset_to_defaults() -> void:
	music_volume = 0.8
	sfx_volume = 0.9
	shake_level = 2
	reduced_flashing = false
	reset_bindings()
	apply()
	changed.emit()


# ------------------------------------------------------------------ bindings
func _capture_default_bindings() -> void:
	for action in REMAPPABLE:
		if not InputMap.has_action(action):
			push_warning("Settings: input action '%s' is missing" % action)
			continue
		var list: Array[InputEvent] = []
		for e in InputMap.action_get_events(action):
			list.append(e.duplicate())
		_default_events[action] = list


func reset_bindings() -> void:
	for action in _default_events:
		var list: Array[InputEvent] = []
		for e in _default_events[action]:
			list.append(e.duplicate())
		_set_events(action, list)
	bindings_changed.emit()


func bindings_are_default() -> bool:
	for action in _default_events:
		if _serialize_events(InputMap.action_get_events(action)) != _serialize_events(_default_events[action]):
			return false
	return true


## The event shown in a binding slot: the first key (Esc never counts, it is
## fixed) or the first gamepad button of the action.
func binding(action: String, slot: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for e in InputMap.action_get_events(action):
		if slot == "key" and e is InputEventKey and _key_of(e) != KEY_ESCAPE:
			return e
		if slot == "pad" and e is InputEventJoypadButton:
			return e
	return null


func binding_text(action: String, slot: String) -> String:
	return event_text(binding(action, slot))


static func event_text(e: InputEvent) -> String:
	if e is InputEventKey:
		var code := _key_of(e)
		return OS.get_keycode_string(code) if code != KEY_NONE else "?"
	if e is InputEventJoypadButton:
		return PAD_NAMES.get(e.button_index, "Button %d" % e.button_index)
	return "-"


## Short text for an action's prompt, e.g. "E" for interact.
func prompt_text(action: String) -> String:
	return binding_text(action, "key")


static func can_bind(e: InputEvent, slot: String) -> bool:
	if slot == "key":
		return e is InputEventKey and _key_of(e) != KEY_NONE and not RESERVED_KEYS.has(_key_of(e))
	return e is InputEventJoypadButton


## Puts `e` in `action`'s slot. If another action used the same key or
## button, the two swap (or the other loses that extra binding), so no input
## ever triggers two actions. Returns the action that changed with it, or "".
func rebind(action: String, slot: String, e: InputEvent) -> String:
	if not REMAPPABLE.has(action) or not can_bind(e, slot):
		return ""
	var new_event := _clean_event(e)
	var old: InputEvent = binding(action, slot)
	var swapped := ""
	for other in REMAPPABLE:
		for ev in InputMap.action_get_events(other):
			if not _same_input(ev, new_event):
				continue
			var was_slot: bool = other != action and binding(other, slot) == ev
			InputMap.action_erase_event(other, ev)
			if was_slot and old != null:
				_insert_at_slot(other, slot, _clean_event(old))
				swapped = other
			elif was_slot:
				swapped = other
	if old != null and InputMap.action_has_event(action, old):
		InputMap.action_erase_event(action, old)
	_insert_at_slot(action, slot, new_event)
	bindings_changed.emit()
	return swapped


func _insert_at_slot(action: String, slot: String, e: InputEvent) -> void:
	# The slot event goes first among its kind (after a fixed Esc), so that
	# binding() finds it again.
	var events := InputMap.action_get_events(action)
	var list: Array[InputEvent] = []
	var placed := false
	for ev in events:
		var same_kind := (slot == "key" and ev is InputEventKey and _key_of(ev) != KEY_ESCAPE) \
				or (slot == "pad" and ev is InputEventJoypadButton)
		if same_kind and not placed:
			list.append(e)
			placed = true
		list.append(ev)
	if not placed:
		list.append(e)
	_set_events(action, list)


func _set_events(action: String, events: Array) -> void:
	InputMap.action_erase_events(action)
	for e in events:
		InputMap.action_add_event(action, e)


static func _key_of(e: InputEventKey) -> Key:
	return e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode


static func _same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return _key_of(a) == _key_of(b)
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return a.button_index == b.button_index
	return false


## A fresh event for the binding: physical key or button only, any device.
static func _clean_event(e: InputEvent) -> InputEvent:
	if e is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = _key_of(e)
		k.device = -1
		return k
	var b := InputEventJoypadButton.new()
	b.button_index = (e as InputEventJoypadButton).button_index
	b.device = -1
	return b


static func _serialize_events(events: Array) -> Array:
	var out := []
	for e in events:
		if e is InputEventKey:
			out.append({"t": "key", "code": int(_key_of(e))})
		elif e is InputEventJoypadButton:
			out.append({"t": "pad", "button": int(e.button_index)})
		elif e is InputEventJoypadMotion:
			out.append({"t": "axis", "axis": int(e.axis), "value": float(e.axis_value)})
		elif e is InputEventMouseButton:
			out.append({"t": "mouse", "button": int(e.button_index)})
	return out


static func _deserialize_events(data: Array) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	for d in data:
		if not d is Dictionary:
			continue
		match str(d.get("t", "")):
			"key":
				var k := InputEventKey.new()
				k.physical_keycode = int(d.get("code", 0)) as Key
				k.device = -1
				if k.physical_keycode != KEY_NONE:
					out.append(k)
			"pad":
				var b := InputEventJoypadButton.new()
				b.button_index = clampi(int(d.get("button", 0)), 0, JOY_BUTTON_MAX - 1) as JoyButton
				b.device = -1
				out.append(b)
			"axis":
				var m := InputEventJoypadMotion.new()
				m.axis = clampi(int(d.get("axis", 0)), 0, JOY_AXIS_MAX - 1) as JoyAxis
				m.axis_value = clampf(float(d.get("value", 0.0)), -1.0, 1.0)
				m.device = -1
				out.append(m)
			"mouse":
				var mb := InputEventMouseButton.new()
				mb.button_index = clampi(int(d.get("button", 1)), 1, 9) as MouseButton
				mb.device = -1
				out.append(mb)
	return out
