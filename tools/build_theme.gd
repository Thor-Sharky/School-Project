extends SceneTree
## Builds Resources/Themes/dungeonbound_theme.tres (the project-wide UI theme)
## from the generated UI art and pixel font.
## Usage: godot --headless --path . -s res://tools/build_theme.gd

const UI := "res://Assets/Sprites/UI/"
const OUT := "res://Resources/Themes/dungeonbound_theme.tres"

const TEXT := Color("d6d0dc")
const DIM := Color("857d91")
const GOLD := Color("f5c451")
const EMBER := Color("de8b2a")
const SHADOW := Color("0b0910")


func _initialize() -> void:
	var theme := Theme.new()
	theme.default_font = load("res://Assets/Fonts/dungeonbound_font.fnt")
	theme.default_font_size = 11

	for type in ["Label", "Button", "CheckBox", "RichTextLabel"]:
		theme.set_color("font_shadow_color", type, SHADOW)
		theme.set_constant("shadow_offset_x", type, 1)
		theme.set_constant("shadow_offset_y", type, 1)
	theme.set_color("font_color", "Label", TEXT)
	theme.set_constant("line_spacing", "Label", 1)
	theme.set_color("default_color", "RichTextLabel", TEXT)

	# Buttons: carved stone slabs; hover/focus light up with a gold rim.
	theme.set_stylebox("normal", "Button", _tex("button_normal", 5, 4, 10, 3))
	theme.set_stylebox("hover", "Button", _tex("button_hover", 5, 4, 10, 3))
	theme.set_stylebox("pressed", "Button", _tex("button_pressed", 5, 4, 10, 3, 1))
	theme.set_stylebox("disabled", "Button", _tex("button_disabled", 5, 4, 10, 3))
	theme.set_stylebox("hover_pressed", "Button", _tex("button_pressed", 5, 4, 10, 3, 1))
	theme.set_stylebox("focus", "Button", _focus_box())
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_focus_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", EMBER)
	theme.set_color("font_hover_pressed_color", "Button", EMBER)
	theme.set_color("font_disabled_color", "Button", DIM)

	var panel := _tex("panel", 7, 7, 10, 9)
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox("panel", "Panel", panel)

	# Check box (fullscreen toggle etc.)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		theme.set_stylebox(st, "CheckBox", StyleBoxEmpty.new() if st != "focus" else _focus_box())
	theme.set_icon("checked", "CheckBox", load(UI + "checkbox_on.png"))
	theme.set_icon("unchecked", "CheckBox", load(UI + "checkbox_off.png"))
	theme.set_constant("h_separation", "CheckBox", 6)
	theme.set_color("font_color", "CheckBox", TEXT)
	theme.set_color("font_hover_color", "CheckBox", GOLD)
	theme.set_color("font_focus_color", "CheckBox", GOLD)
	theme.set_color("font_pressed_color", "CheckBox", TEXT)
	theme.set_color("font_hover_pressed_color", "CheckBox", GOLD)

	# Volume sliders
	# (content margins give the track its height: HSlider draws it at the
	# stylebox's minimum height)
	theme.set_stylebox("slider", "HSlider", _tex("slider_track", 3, 3, 3, 3))
	theme.set_stylebox("grabber_area", "HSlider", _tex("slider_fill", 3, 3, 3, 3))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _tex("slider_fill", 3, 3, 3, 3))
	theme.set_icon("grabber", "HSlider", load(UI + "grabber.png"))
	theme.set_icon("grabber_highlight", "HSlider", load(UI + "grabber_highlight.png"))
	theme.set_icon("grabber_disabled", "HSlider", load(UI + "grabber.png"))
	theme.set_stylebox("focus", "HSlider", _focus_box())

	# --- Type variations -------------------------------------------------
	# Translucent strip behind HUD readouts, toasts and the room banner.
	theme.set_type_variation("HudPanel", "PanelContainer")
	var hud := StyleBoxFlat.new()
	hud.bg_color = Color(SHADOW, 0.72)
	hud.border_color = Color("342e40")
	hud.set_border_width_all(1)
	hud.content_margin_left = 5
	hud.content_margin_right = 5
	hud.content_margin_top = 2
	hud.content_margin_bottom = 3
	theme.set_stylebox("panel", "HudPanel", hud)
	# Big 2x headings (font drawn at exactly twice its pixel size).
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", 22)
	theme.set_color("font_color", "TitleLabel", GOLD)
	theme.set_constant("shadow_offset_x", "TitleLabel", 2)
	theme.set_constant("shadow_offset_y", "TitleLabel", 2)
	theme.set_type_variation("GoldLabel", "Label")
	theme.set_color("font_color", "GoldLabel", GOLD)
	theme.set_type_variation("DimLabel", "Label")
	theme.set_color("font_color", "DimLabel", DIM)
	theme.set_type_variation("DangerLabel", "Label")
	theme.set_color("font_color", "DangerLabel", Color("cc3d45"))

	var err := ResourceSaver.save(theme, OUT)
	print("theme saved: ", OUT, " err=", err)
	quit(0 if err == OK else 1)


func _tex(name: String, mx: int, my: int, cx: int, cy: int, press_shift: int = 0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(UI + name + ".png")
	sb.texture_margin_left = mx
	sb.texture_margin_right = mx
	sb.texture_margin_top = my
	sb.texture_margin_bottom = my
	sb.content_margin_left = cx
	sb.content_margin_right = cx
	sb.content_margin_top = cy + press_shift
	sb.content_margin_bottom = cy - press_shift
	return sb


func _focus_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = GOLD
	sb.set_border_width_all(1)
	sb.set_expand_margin_all(1)
	return sb
