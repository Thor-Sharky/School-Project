class_name Lever
extends StaticBody2D
## Floor lever. Pull (Interact) to set a world flag; doors of type "lever"
## listening to that flag open (the shortcut from the Hall of Bones down to
## the cells). It stays pulled, also after loading a save.

signal pulled

@export var flag: String = "shortcut_open"
@export var message: String = "The portcullis rises: a way back down to the cells."

var is_pulled: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var interactable: Interactable = $Interact


func _ready() -> void:
	add_to_group("persistent")
	sprite.play(&"lever_off")
	interactable.interacted.connect(func(_p: Player) -> void: pull())


func pull() -> void:
	if is_pulled:
		return
	is_pulled = true
	interactable.enabled = false
	sprite.play(&"lever_pull")
	AudioManager.play_sfx("lever")
	FX.shake(self, 1.0, 0.2)
	get_tree().create_timer(0.25, false).timeout.connect(func() -> void:
		GameState.set_flag(flag)
		Events.show_message(message))
	pulled.emit()


func apply_memory() -> void:
	if GameState.has_flag(flag):
		is_pulled = true
		interactable.enabled = false
		sprite.play(&"lever_on")
