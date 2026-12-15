class_name Shrine
extends StaticBody2D
## Sun shrine, the game's checkpoint (handbook 48.3, 54). Pray (Interact) to
## heal to full and save; after death the knight rises at the last shrine
## used. A dormant shrine shows a dim ember, a used one burns bright. Praying
## is refused while monsters hunt the knight nearby.

signal prayed(shrine: Shrine)

## How close an alerted monster may be before praying is refused.
const DANGER_RADIUS := 200.0

var memory_id: String = ""
var is_lit: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var light: PointLight2D = $Light   # flicker_light.gd: drive base_energy
@onready var interactable: Interactable = $Interact


func _ready() -> void:
	add_to_group("persistent")
	add_to_group("shrines")
	memory_id = GameState.world_id(self)
	interactable.interacted.connect(pray)
	_show_lit(false)


func _show_lit(lit: bool) -> void:
	is_lit = lit
	sprite.play(&"lit" if lit else &"dormant")
	light.set("base_energy", 1.2 if lit else 0.35)


## Where the knight stands up after loading a save made here.
func spawn_point() -> Vector2:
	return global_position + Vector2(0, 18)


func apply_memory() -> void:
	if GameState.recall(memory_id) == "lit":
		_show_lit(true)


## Heals and saves. Returns false (and says why) when it cannot be done.
func pray(player: Player) -> bool:
	if danger_near():
		Events.show_message("You cannot pray while monsters are near.")
		AudioManager.play_sfx("locked")
		return false
	player.heal_full()
	GameState.shrine_id = memory_id
	GameState.remember(memory_id, "lit")
	var saved := SaveGame.write(GameState.to_dict())
	if saved:
		GameState.run_saved = true
		Events.game_saved.emit()
	_show_lit(true)
	sprite.play(&"pray")
	sprite.animation_finished.connect(func() -> void: sprite.play(&"lit"), CONNECT_ONE_SHOT)
	AudioManager.play_sfx("shrine")
	FX.spawn(self, &"sparkle", global_position + Vector2(0, -34))
	var t := create_tween()
	t.tween_property(light, "base_energy", 2.4, 0.15)
	t.tween_property(light, "base_energy", 1.2, 0.6)
	Events.show_message("Your wounds close. Progress saved." if saved
			else "Your wounds close, but the game could not be saved!")
	prayed.emit(self)
	return true


func danger_near() -> bool:
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e and not e.is_dead and e.active and e.aggro \
				and e.global_position.distance_to(global_position) < DANGER_RADIUS:
			return true
	return false
