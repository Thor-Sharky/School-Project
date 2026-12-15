class_name CrackedWall
extends StaticBody2D
## A cracked stretch of wall filling a 2-tile opening: a hinted secret
## (visible cracks, dust at its foot). Three sword hits break it open; the
## passage behind it stays open, also after loading a save.

signal broken

@export var hits_to_break: int = 3

var hits: int = 0
var is_broken: bool = false
var memory_id: String = ""

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("persistent")
	memory_id = GameState.world_id(self)
	sprite.animation = &"cracked_wall"
	sprite.pause()
	sprite.frame = 0
	hurtbox.hurt.connect(_on_hurt)


func _on_hurt(_hitbox: Hitbox) -> void:
	if is_broken:
		return
	hits += 1
	FX.shake(self, 1.5, 0.15)
	FX.spawn(self, &"dust", global_position + Vector2(randf_range(-8, 8), -4))
	if hits >= hits_to_break:
		_break(false)
	else:
		sprite.frame = hits
		AudioManager.play_sfx("wall_break", 0.15, -10.0)


func _break(instant: bool) -> void:
	is_broken = true
	sprite.frame = 3
	hurtbox.invulnerable = true
	remove_from_group("solid")
	var room := _find_room()
	if room:
		room.set_cells_solid(room.solid_cells_of(self), false)
	shape.set_deferred("disabled", true)
	GameState.remember(memory_id, "broken")
	if instant:
		return
	AudioManager.play_sfx("wall_break")
	get_tree().create_timer(0.4, false).timeout.connect(AudioManager.play_sfx.bind("secret"))
	FX.shake(self, 3.5, 0.35)
	for dx in [-10, 0, 10]:
		FX.spawn(self, &"dust", global_position + Vector2(dx, -8))
	Events.show_message("The wall crumbles: a hidden alcove!")
	broken.emit()


func apply_memory() -> void:
	if GameState.recall(memory_id) == "broken" and not is_broken:
		_break(true)


func _find_room() -> Room:
	var n := get_parent()
	while n:
		if n is Room:
			return n
		n = n.get_parent()
	return null
