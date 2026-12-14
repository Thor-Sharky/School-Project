class_name HUD
extends CanvasLayer
## In-game heads-up display: hearts, coins and keys (top left), the room name
## banner, short notices ("Locked..."), the sign dialogue box, the screen-edge
## vignette and a red pulse when the player is on their last heart.
## `Main` calls `setup()`; everything else arrives through signals.

const HEART_FULL := preload("res://Assets/Sprites/UI/heart_full.png")
const HEART_EMPTY := preload("res://Assets/Sprites/UI/heart_empty.png")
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
	coin_label.text = str(GameState.coins)
	for id in key_rows:
		_key_counts[id] = GameState.key_count(id)
	_refresh_keys()


## Connects the HUD to the gameplay scene.
func setup(main: Node, p: Player) -> void:
	player = p
	player.health_changed.connect(_on_health_changed)
	_build_hearts(player.health.max_health)
	_set_health(player.health.current, false)
	main.room_entered.connect(_on_room_entered)
	for r in main.rooms:
		r.cleared.connect(_on_room_cleared)


func _process(_delta: float) -> void:
	if player != null and is_instance_valid(player):
		var screen_y := player.get_global_transform_with_canvas().origin.y
		_at_top = screen_y > get_viewport().get_visible_rect().size.y * FLIP_FRACTION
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
	vignette.modulate = Color(1.6, 0.5, 0.5, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(vignette, "modulate", Color.WHITE, 0.35)


## Red pulse + beating last heart while on 1 HP.
func _update_danger() -> void:
	var in_danger := health == 1 and max_health > 1
	if _danger_tween:
		_danger_tween.kill()
		_danger_tween = null
	if in_danger:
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
	return _danger_tween != null and _danger_tween.is_valid()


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
		dialog.position.y = h - 10 - dialog_h
		toast.position.y = h - 10 - toast_h - (dialog_h + 4 if dialog.visible else 0)
