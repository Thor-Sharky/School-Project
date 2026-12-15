class_name InteractPrompt
extends Node2D
## "[E] Open" floating above the object the knight would use (handbook 46.2:
## the prompt names what will happen, and only one object shows it at a time).
## Created by the Player; lives in world space so it sits on the object.

const KEY_ICON := preload("res://Assets/Sprites/UI/prompt_e.png")
const FONT := preload("res://Assets/Fonts/dungeonbound_font.fnt")

var target: Interactable = null
var _time: float = 0.0
var _icon: Sprite2D
var _label: Label


func _ready() -> void:
	top_level = true
	z_index = 40
	visible = false
	_icon = Sprite2D.new()
	_icon.texture = KEY_ICON
	add_child(_icon)
	_label = Label.new()
	_label.add_theme_font_override("font", FONT)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.8))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.07))
	_label.add_theme_constant_override("outline_size", 3)
	_label.position = Vector2(8, -6)
	add_child(_label)


func show_for(new_target: Interactable) -> void:
	target = new_target
	visible = target != null
	if target:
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


func _place() -> void:
	# Centre the icon + verb as one block over the object; bob gently.
	var width := 16.0 + _label.size.x
	var origin := target.prompt_position()
	global_position = (origin + Vector2(-width * 0.5 + 8.0, round(sin(_time * 4.0)))).round()


## Text currently shown (for tests).
func text() -> String:
	return _label.text if visible else ""
