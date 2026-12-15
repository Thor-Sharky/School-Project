class_name HUD
extends CanvasLayer
## In-game heads-up display: hearts, coins and keys (top left), the room name
## banner, short notices ("Locked..."), the sign dialogue box, the screen-edge
## vignette and a red pulse when the player is on their last heart.
## Version 2 adds the boss health bar, a marker showing where a hit came from,
## a save confirmation and the current objective when it changes.
## `Main` calls `setup()`; everything else arrives through signals.

const HEART_FULL := preload("res://Assets/Sprites/UI/heart_full.png")
const HEART_EMPTY := preload("res://Assets/Sprites/UI/heart_empty.png")
const BOSS_UNDER := preload("res://Assets/Sprites/UI/boss_bar_under.png")
const BOSS_FILL := preload("res://Assets/Sprites/UI/boss_bar_fill.png")
const BOSS_TRAIL := preload("res://Assets/Sprites/UI/boss_bar_trail.png")
const DAMAGE_MARKER := preload("res://Assets/Sprites/UI/damage_marker.png")
const SAVE_ICON := preload("res://Assets/Sprites/UI/save_icon.png")
const BOSS_BAR_WIDTH := 240
const OBJECTIVE_HOLD := 5.0
const OBJECTIVE_POLL := 0.5
const OBJECTIVE_WIDTH := 220.0
## How far from the knight's middle the damage marker sits.
const MARKER_DISTANCE := 22.0
const DANGER := Color("cc3d45")
const BANNER_HOLD := 1.8
const TOAST_HOLD := 2.2
## The dialogue box and notices move to the top of the screen when the player
## stands below this fraction of the screen height, so they never cover them.
const FLIP_FRACTION := 0.58

var player: Player
var health: int = 0
var max_health: int = 0

var _hearts: Array[TextureRect] = []
var _key_counts: Dictionary = {}
var _dialog_source: Node
var _at_top: bool = false
var _banner_tween: Tween
var _toast_tween: Tween
var _danger_tween: Tween
var _flash_tween: Tween
var _coin_tween: Tween
var _dialog_tween: Tween
var _in_danger: bool = false

## Boss bar
var boss: Node = null
var boss_bar: PanelContainer
var boss_name: Label
var boss_fill: TextureProgressBar
var boss_trail: TextureProgressBar
var _boss_tween: Tween
var _trail_tween: Tween
## Damage direction marker
var damage_marker: TextureRect
var marker_direction: Vector2 = Vector2.ZERO
var _marker_tween: Tween
## Save confirmation and objective
var save_notice: PanelContainer
var _save_tween: Tween
var objective_panel: PanelContainer
var objective_label: Label
var objective_text: String = ""
var _objective_tween: Tween
var _objective_poll: float = 0.0

@onready var vignette: TextureRect = $Vignette
@onready var danger: TextureRect = $Danger
@onready var hearts_box: HBoxContainer = $Stats/Row/Hearts
@onready var coin_label: Label = $Stats/Row/Coins/Count
@onready var coins_box: Control = $Stats/Row/Coins
@onready var key_rows: Dictionary = {"iron": $Stats/Row/IronKey, "gold": $Stats/Row/GoldKey}
@onready var banner: PanelContainer = $Banner
@onready var banner_label: Label = $Banner/Label
@onready var toast: PanelContainer = $Toast
@onready var toast_label: Label = $Toast/Label
@onready var dialog: PanelContainer = $Dialog
@onready var dialog_label: Label = $Dialog/Label


func _ready() -> void:
	banner.modulate.a = 0.0
	toast.visible = false
	dialog.visible = false
	danger.modulate = Color(DANGER, 0.0)
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.keys_changed.connect(_on_keys_changed)
	Events.message_shown.connect(show_message)
	Events.dialog_opened.connect(_on_dialog_opened)
	Events.dialog_closed.connect(_on_dialog_closed)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_health_changed.connect(_on_boss_health_changed)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.game_saved.connect(show_save_notice)
	_build_boss_bar()
	_build_damage_marker()
	_build_save_notice()
	_build_objective()
	coin_label.text = str(GameState.coins)
	for id in key_rows:
		_key_counts[id] = GameState.key_count(id)
	_refresh_keys()


## Connects the HUD to the gameplay scene.
func setup(main: Node, p: Player) -> void:
	player = p
	player.health_changed.connect(_on_health_changed)
	player.damaged_from.connect(show_damage_marker)
	_build_hearts(player.health.max_health)
	_set_health(player.health.current, false)
	main.room_entered.connect(_on_room_entered)
	for r in main.rooms:
		r.cleared.connect(_on_room_cleared)


func _process(delta: float) -> void:
	if player != null and is_instance_valid(player):
		var screen_y := player.get_global_transform_with_canvas().origin.y
		_at_top = screen_y > get_viewport().get_visible_rect().size.y * FLIP_FRACTION
		_place_damage_marker()
		_objective_poll -= delta
		if _objective_poll <= 0.0:
			_objective_poll = OBJECTIVE_POLL
			update_objective()
	_place_bottom_widgets()


# --------------------------------------------------------------------- hearts
func _build_hearts(count: int) -> void:
	if _danger_tween:
		_danger_tween.kill()
		_danger_tween = null
	for h in _hearts:
		h.queue_free()
	_hearts.clear()
	max_health = count
	for i in count:
		var t := TextureRect.new()
		t.name = "Heart%d" % i
		t.texture = HEART_FULL
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		t.custom_minimum_size = Vector2(9, 8)
		t.pivot_offset = Vector2(4, 4)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hearts_box.add_child(t)
		_hearts.append(t)


func _on_health_changed(current: int, maximum: int) -> void:
	if maximum != max_health:
		_build_hearts(maximum)
	_set_health(current, true)


func _set_health(value: int, animate: bool) -> void:
	var before := health
	health = value
	for i in _hearts.size():
		_hearts[i].texture = HEART_FULL if i < value else HEART_EMPTY
	if animate:
		if value < before:
			for i in range(value, mini(before, _hearts.size())):
				_pop(_hearts[i], 1.6)
			_flash_damage()
		elif value > before:
			for i in range(before, mini(value, _hearts.size())):
				_pop(_hearts[i], 1.5)
	_update_danger()


func _pop(node: Control, amount: float) -> void:
	node.scale = Vector2.ONE * amount
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash_damage() -> void:
	if _flash_tween:
		_flash_tween.kill()
	vignette.modulate = Color.WHITE.lerp(Color(1.6, 0.5, 0.5, 1.0), Settings.flash_strength())
	_flash_tween = create_tween()
	_flash_tween.tween_property(vignette, "modulate", Color.WHITE, 0.35)


## Red pulse + beating last heart while on 1 HP.
func _update_danger() -> void:
	var in_danger := health == 1 and max_health > 1
	_in_danger = in_danger
	if _danger_tween:
		_danger_tween.kill()
		_danger_tween = null
	if in_danger and Settings.reduced_flashing:
		# reduced flashing: a steady red edge instead of a pulse
		_hearts[0].scale = Vector2.ONE
		var steady := create_tween()
		steady.tween_property(danger, "modulate:a", 0.3, 0.3)
	elif in_danger:
		_danger_tween = create_tween().set_loops()
		_danger_tween.tween_property(danger, "modulate:a", 0.55, 0.45).set_trans(Tween.TRANS_SINE)
		_danger_tween.parallel().tween_property(_hearts[0], "scale", Vector2.ONE * 1.25, 0.12)
		_danger_tween.tween_property(_hearts[0], "scale", Vector2.ONE, 0.2)
		_danger_tween.parallel().tween_property(danger, "modulate:a", 0.12, 0.55).set_trans(Tween.TRANS_SINE)
	else:
		if not _hearts.is_empty():
			_hearts[0].scale = Vector2.ONE
		var t := create_tween()
		t.tween_property(danger, "modulate:a", 0.0, 0.3)


func is_in_danger() -> bool:
	return _in_danger


# -------------------------------------------------------------- coins & keys
func _on_coins_changed(total: int) -> void:
	coin_label.text = str(total)
	if _coin_tween:
		_coin_tween.kill()
	coin_label.modulate = Color("f5c451") if total > 0 else Color.WHITE
	coins_box.pivot_offset = coins_box.size * 0.5
	coins_box.scale = Vector2.ONE * 1.2
	_coin_tween = create_tween().set_parallel(true)
	_coin_tween.tween_property(coins_box, "scale", Vector2.ONE, 0.18)
	_coin_tween.tween_property(coin_label, "modulate", Color.WHITE, 0.4)


func _on_keys_changed() -> void:
	for id in key_rows:
		var n := GameState.key_count(id)
		if n > int(_key_counts.get(id, 0)):
			show_message("Got the %s!" % GameState.key_display_name(id))
			_pop(key_rows[id], 1.5)
		_key_counts[id] = n
	_refresh_keys()


func _refresh_keys() -> void:
	for id in key_rows:
		var row: Control = key_rows[id]
		var n: int = _key_counts.get(id, 0)
		row.visible = n > 0
		(row.get_node("Count") as Label).text = "x%d" % n
		row.pivot_offset = row.size * 0.5


# ------------------------------------------------------------ banner & notices
func _on_room_entered(room: Room) -> void:
	show_banner(room.display_name)


func show_banner(text: String) -> void:
	banner_label.text = text
	if _banner_tween:
		_banner_tween.kill()
	banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(banner, "modulate:a", 1.0, 0.3)
	_banner_tween.tween_interval(BANNER_HOLD)
	_banner_tween.tween_property(banner, "modulate:a", 0.0, 0.6)


func _on_room_cleared(_room: Room) -> void:
	show_message("All monsters defeated!")


func show_message(text: String) -> void:
	toast_label.text = text
	toast.visible = true
	toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_HOLD)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(toast.hide)


func _on_dialog_opened(text: String, source: Node) -> void:
	_dialog_source = source
	dialog_label.text = text
	dialog.visible = true
	if _dialog_tween:
		_dialog_tween.kill()
	dialog.modulate.a = 0.0
	_dialog_tween = create_tween()
	_dialog_tween.tween_property(dialog, "modulate:a", 1.0, 0.15)


func _on_dialog_closed(source: Node) -> void:
	if source != _dialog_source:
		return
	_dialog_source = null
	if _dialog_tween:
		_dialog_tween.kill()
	_dialog_tween = create_tween()
	_dialog_tween.tween_property(dialog, "modulate:a", 0.0, 0.15)
	_dialog_tween.tween_callback(dialog.hide)


func is_dialog_open() -> bool:
	return _dialog_source != null


## Dialogue box and notices sit at the bottom of the screen, or at the top
## while the player is in the lower part of it.
func _place_bottom_widgets() -> void:
	var h := get_viewport().get_visible_rect().size.y
	var dialog_h := maxf(dialog.size.y, dialog.get_combined_minimum_size().y)
	var toast_h := maxf(toast.size.y, toast.get_combined_minimum_size().y)
	if _at_top:
		dialog.position.y = 30
		toast.position.y = 30 + (dialog_h + 4 if dialog.visible else 0)
	else:
		var bottom := h - 10 - (boss_bar.size.y + 6 if boss_bar.visible else 0.0)
		dialog.position.y = bottom - dialog_h
		toast.position.y = bottom - toast_h - (dialog_h + 4 if dialog.visible else 0)
	var w := get_viewport().get_visible_rect().size.x
	boss_bar.position = Vector2(roundf((w - boss_bar.size.x) * 0.5), h - 6 - boss_bar.size.y)
	save_notice.position = Vector2(w - 8 - save_notice.size.x, h - 8 - save_notice.size.y)
	if boss_bar.visible:
		save_notice.position.y = boss_bar.position.y - 4 - save_notice.size.y



# ------------------------------------------------------------------ boss bar
func _build_boss_bar() -> void:
	boss_bar = PanelContainer.new()
	boss_bar.name = "BossBar"
	boss_bar.theme_type_variation = &"HudPanel"
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.visible = false
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	boss_bar.add_child(column)
	boss_name = Label.new()
	boss_name.name = "Name"
	boss_name.theme_type_variation = &"GoldLabel"
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(boss_name)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(BOSS_BAR_WIDTH, 10)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(stack)
	boss_trail = _make_bar("Trail", BOSS_UNDER, BOSS_TRAIL)
	boss_fill = _make_bar("Fill", null, BOSS_FILL)
	stack.add_child(boss_trail)
	stack.add_child(boss_fill)
	add_child(boss_bar)


func _make_bar(bar_name: String, under: Texture2D, progress: Texture2D) -> TextureProgressBar:
	var bar := TextureProgressBar.new()
	bar.name = bar_name
	bar.texture_under = under
	bar.texture_progress = progress
	bar.nine_patch_stretch = true
	bar.stretch_margin_left = 3
	bar.stretch_margin_right = 3
	bar.stretch_margin_top = 3
	bar.stretch_margin_bottom = 3
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.step = 0.01
	return bar


func _on_boss_started(new_boss: Node) -> void:
	boss = new_boss
	boss_name.text = str(new_boss.get("display_name")) if new_boss.get("display_name") != null else "Boss"
	var h: Health = new_boss.get("health")
	var maximum := h.max_health if h else 1
	var current := h.current if h else 1
	for bar in [boss_fill, boss_trail]:
		bar.max_value = maximum
		bar.value = current
	boss_bar.visible = true
	if _boss_tween:
		_boss_tween.kill()
	boss_bar.modulate.a = 0.0
	_boss_tween = create_tween()
	_boss_tween.tween_property(boss_bar, "modulate:a", 1.0, 0.4)


func _on_boss_health_changed(current: int, maximum: int) -> void:
	boss_fill.max_value = maximum
	boss_trail.max_value = maximum
	var before := boss_fill.value
	boss_fill.value = current
	if current > boss_trail.value or current >= before:
		boss_trail.value = current
		return
	# the chunk just lost stays visible for a moment, then drains away
	if _trail_tween:
		_trail_tween.kill()
	_trail_tween = create_tween()
	_trail_tween.tween_interval(0.35)
	_trail_tween.tween_property(boss_trail, "value", float(current), 0.4).set_trans(Tween.TRANS_SINE)


func _on_boss_defeated(_boss: Node) -> void:
	boss_fill.value = 0
	if _boss_tween:
		_boss_tween.kill()
	_boss_tween = create_tween()
	_boss_tween.tween_interval(1.2)
	_boss_tween.tween_property(boss_bar, "modulate:a", 0.0, 0.6)
	_boss_tween.tween_callback(boss_bar.hide)
	boss = null


func is_boss_bar_shown() -> bool:
	return boss_bar.visible and boss_bar.modulate.a > 0.0


# ---------------------------------------------------------- damage direction
func _build_damage_marker() -> void:
	damage_marker = TextureRect.new()
	damage_marker.name = "DamageMarker"
	var atlas := AtlasTexture.new()
	atlas.atlas = DAMAGE_MARKER
	atlas.region = Rect2(0, 0, 11, 11)
	damage_marker.texture = atlas
	damage_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_marker.size = Vector2(11, 11)
	damage_marker.visible = false
	add_child(damage_marker)


## A red chevron beside the knight, pointing at where the hit came from
## (snapped to 8 directions).
func show_damage_marker(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	# one of 8 pre-drawn chevrons (rotating pixel art would blur it)
	var index := posmod(roundi(direction.angle() / (PI / 4.0)), 8)
	marker_direction = Vector2.RIGHT.rotated(index * PI / 4.0)
	(damage_marker.texture as AtlasTexture).region = Rect2(index * 11, 0, 11, 11)
	damage_marker.visible = true
	damage_marker.modulate.a = 1.0
	_place_damage_marker()
	if _marker_tween:
		_marker_tween.kill()
	_marker_tween = create_tween()
	_marker_tween.tween_interval(0.45)
	_marker_tween.tween_property(damage_marker, "modulate:a", 0.0, 0.35)
	_marker_tween.tween_callback(damage_marker.hide)


func _place_damage_marker() -> void:
	if not damage_marker.visible:
		return
	var centre := player.get_global_transform_with_canvas().origin + Vector2(0, -10)
	damage_marker.position = (centre + marker_direction * MARKER_DISTANCE - damage_marker.size * 0.5).round()


# --------------------------------------------------------- save confirmation
func _build_save_notice() -> void:
	save_notice = PanelContainer.new()
	save_notice.name = "SaveNotice"
	save_notice.theme_type_variation = &"HudPanel"
	save_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = SAVE_ICON
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = "Game saved"
	row.add_child(label)
	save_notice.add_child(row)
	save_notice.visible = false
	add_child(save_notice)


func show_save_notice() -> void:
	save_notice.visible = true
	save_notice.modulate.a = 0.0
	if _save_tween:
		_save_tween.kill()
	_save_tween = create_tween()
	_save_tween.tween_property(save_notice, "modulate:a", 1.0, 0.2)
	_save_tween.tween_interval(2.2)
	_save_tween.tween_property(save_notice, "modulate:a", 0.0, 0.5)
	_save_tween.tween_callback(save_notice.hide)


# ------------------------------------------------------------------ objective
func _build_objective() -> void:
	objective_panel = PanelContainer.new()
	objective_panel.name = "Objective"
	objective_panel.theme_type_variation = &"HudPanel"
	objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_panel.position = Vector2(6, 26)
	objective_label = Label.new()
	objective_panel.add_child(objective_label)
	objective_panel.visible = false
	add_child(objective_panel)


## Recomputes the objective; announces it when it changed.
func update_objective() -> void:
	var text := Objective.current(get_tree())
	if text == objective_text:
		return
	objective_text = text
	show_objective()


func show_objective() -> void:
	if objective_text == "":
		return
	objective_label.text = "Objective: " + objective_text
	# Long objectives wrap, so the panel never reaches the room banner.
	objective_label.text = wrap_text(objective_label.text, objective_label, OBJECTIVE_WIDTH)
	objective_label.reset_size()
	objective_panel.reset_size()
	objective_panel.visible = true
	objective_panel.modulate.a = 0.0
	if _objective_tween:
		_objective_tween.kill()
	_objective_tween = create_tween()
	_objective_tween.tween_property(objective_panel, "modulate:a", 1.0, 0.3)
	_objective_tween.tween_interval(OBJECTIVE_HOLD)
	_objective_tween.tween_property(objective_panel, "modulate:a", 0.0, 0.6)
	_objective_tween.tween_callback(objective_panel.hide)


## Breaks `text` into lines no wider than `width` pixels in `label`'s font.
static func wrap_text(text: String, label: Label, width: float) -> String:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		var attempt := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(attempt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
			lines.append(line)
			line = word
		else:
			line = attempt
	if line != "":
		lines.append(line)
	return "\n".join(lines)
