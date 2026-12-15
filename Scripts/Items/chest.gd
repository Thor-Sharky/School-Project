class_name Chest
extends StaticBody2D
## Treasure chest. Interact ("Open") next to it to open; it pops out its
## contents (coins, a heart or a key) as pickups. Remembered in the save: an
## opened chest stays open, and a key or heart left inside is still there.

signal opened(chest)

@export var ornate: bool = false
@export_enum("coins", "heart", "key") var contents: String = "coins"
@export var coin_amount: int = 5
## Contents "key" only: which key is inside.
@export var key_id: String = ""

var is_open: bool = false
var memory_id: String = ""

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var interactable: Interactable = $Interact


func _ready() -> void:
	add_to_group("persistent")
	memory_id = GameState.world_id(self)
	sprite.play(StringName(_kind() + "_closed"))
	interactable.interacted.connect(func(_p: Player) -> void: open())


func _kind() -> String:
	return "ornate" if ornate else "wood"


func open() -> void:
	if is_open:
		return
	is_open = true
	interactable.enabled = false
	GameState.remember(memory_id, "open")
	sprite.play(StringName(_kind() + "_open"))
	AudioManager.play_sfx("chest_open")
	opened.emit(self)
	get_tree().create_timer(0.18, false).timeout.connect(_release_contents)
	sprite.animation_finished.connect(
			func() -> void: sprite.play(StringName(_kind() + "_opened")), CONNECT_ONE_SHOT)


func _item_id() -> String:
	return memory_id + "/item" if memory_id != "" else ""


func _release_contents() -> void:
	var mouth := global_position + Vector2(0, -6)
	match contents:
		"key":
			var k := Loot.spawn_key(self, key_id, mouth, Vector2(0, 30), 150.0, 4.0)
			if k:
				k.memory_id = _item_id()
			FX.spawn(self, &"sparkle", mouth + Vector2(0, -6))
		"heart":
			var h := Loot.spawn(self, Loot.HEART_SCENE, mouth, Vector2(0, 30), 150.0, 4.0)
			if h:
				h.memory_id = _item_id()
	if coin_amount > 0:
		Loot.burst_coins(self, mouth, coin_amount, Vector2(0, 0.9))


## Called by Main after a save is loaded.
func apply_memory() -> void:
	if GameState.recall(memory_id) != "open" or is_open:
		return
	is_open = true
	interactable.enabled = false
	sprite.play(StringName(_kind() + "_opened"))
	if contents in ["key", "heart"] and GameState.recall(_item_id()) != "taken":
		# The item was never picked up: it waits on the floor in front.
		var spot := global_position + Vector2(0, 14)
		var p := Loot.spawn_key(self, key_id, spot) if contents == "key" \
				else Loot.spawn(self, Loot.HEART_SCENE, spot)
		if p:
			p.memory_id = _item_id()
