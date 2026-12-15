class_name InteractPrompt
extends Node2D
## "[E] Open" floating above the object the knight would use (handbook 46.2:
## the prompt names what will happen, and only one object shows it at a time).
## Created by the Player; lives in world space so it sits on the object.
## Shows the key actually bound to Interact (it can be remapped).

const KEY_ICON := preload("res://Assets/Sprites/UI/prompt_e.png")
const KEYCAP := preload("res://Assets/Sprites/UI/keycap.png")
const FONT := preload("res://Assets/Fonts/dungeonbound_font.fnt")

var target: Interactable = null
var _time: float = 0.0
var _icon: Sprite2D
var _cap: NinePatchRect
var _cap_label: Label
var _label: Label


func _ready() -> void:
	top_level = true
	z_index = 40
	visible = false
	_icon = Sprite2D.new()
	_icon.texture = KEY_ICON
	add_child(_icon)
	# any other key: its name on a blank key cap that stretches to fit
	_cap = NinePatchRect.new()
	_cap.texture = KEYCAP
	_cap.patch_margin_left = 5
	_cap.patch_margin_right = 5
	_cap.patch_margin_top = 4
	_cap.patch_margin_bottom = 5
	_cap.visible = false
	add_child(_cap)
	_cap_label = Label.new()
	_cap_label.add_theme_font_override("font", FONT)
	_cap_label.add_theme_font_size_override("font_size", 11)
	_cap_label.add_theme_color_override("font_color", Color("16121f"))
	_cap_label.position = Vector2(5, 1)
	_cap.add_child(_cap_label)
	_label = Label.new()
	_label.add_theme_font_override("font", FONT)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.8))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.07))
	_label.add_theme_constant_override("outline_size", 3)
	_label.position = Vector2(8, -6)
	add_child(_label)
	Settings.bindings_changed.connect(_on_bindings_changed)


func show_for(new_target: Interactable) -> void:
	target = new_target
	visible = target != null
	if target:
		_show_key(Settings.prompt_text("interact"))
		_label.text = target.verb
		_label.reset_size()
		_time = 0.0
		_place()


func _process(delta: float) -> void:
	if target == null:
		return
	if not is_instance_valid(target):
		show_for(null)
		return
	_time += delta
	_place()


func _on_bindings_changed() -> void:
	if target != null and is_instance_valid(target):
		show_for(target)


func _show_key(key: String) -> void:
	var custom := key != "E"
	_icon.visible = not custom
	_cap.visible = custom
	if custom:
		_cap_label.text = key
		_cap_label.reset_size()
		var w := maxf(16.0, _cap_label.size.x + 10.0)
		_cap.size = Vector2(w, 16)
		_cap.position = Vector2(-8, -8)
		_label.position = Vector2(w - 8, -6)
	else:
		_label.position = Vector2(8, -6)


func _key_width() -> float:
	return _cap.size.x if _cap.visible else 16.0


## Key shown in the prompt (for tests).
func key_text() -> String:
	return _cap_label.text if _cap.visible else "E"


func _place() -> void:
	# Centre the icon + verb as one block over the object; bob gently.
	var width := _key_width() + _label.size.x
	var origin := target.prompt_position()
	global_position = (origin + Vector2(-width * 0.5 + 8.0, round(sin(_time * 4.0)))).round()


## Text currently shown (for tests).
func text() -> String:
	return _label.text if visible else ""
