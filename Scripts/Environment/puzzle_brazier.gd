class_name PuzzleBrazier
extends StaticBody2D
## One of a set of braziers marked with the sun (same `puzzle_id`). Light one
## with Interact; it burns for `burn_time` seconds (its flame visibly sinks in
## the last seconds) and goes out. When every brazier of the set burns at the
## same time the puzzle is solved: they burn for good and the world flag
## "puzzle_<id>" is set (the storeroom's heart container appears).
## Readable state at a glance: cold / burning / low (handbook 49.2).

signal lit
signal went_out

@export var puzzle_id: String = "storeroom"
@export var burn_time: float = 6.0
## The flame sinks this long before it goes out.
@export var low_time: float = 2.0

var is_lit: bool = false
var solved: bool = false
var burn_left: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var light: PointLight2D = $Light
@onready var interactable: Interactable = $Interact


func _ready() -> void:
	add_to_group("persistent")
	add_to_group("puzzle_braziers")
	interactable.interacted.connect(func(_p: Player) -> void: light_up())
	_show_cold()


func flag_name() -> String:
	return "puzzle_" + puzzle_id


func light_up() -> void:
	if is_lit or solved:
		return
	is_lit = true
	burn_left = burn_time
	interactable.enabled = false
	sprite.play(&"brazier_burning")
	light.enabled = true
	AudioManager.play_sfx("brazier_light")
	FX.spawn(self, &"sparkle", global_position + Vector2(0, -20))
	lit.emit()
	_check_solved()


func _physics_process(delta: float) -> void:
	if not is_lit or solved:
		return
	burn_left -= delta
	if burn_left <= low_time and sprite.animation != &"brazier_low":
		sprite.play(&"brazier_low")
		light.set("base_energy", 0.6)
	if burn_left <= 0.0:
		_go_out()


func _go_out() -> void:
	_show_cold()
	AudioManager.play_sfx("acid_hiss", 0.1, -8.0)
	went_out.emit()


func _show_cold() -> void:
	is_lit = false
	interactable.enabled = true
	sprite.play(&"brazier_cold")
	# A faint ember glow keeps a cold brazier readable in the dark.
	light.enabled = true
	light.set("base_energy", 0.5)


func set_members() -> Array[PuzzleBrazier]:
	var out: Array[PuzzleBrazier] = []
	for node in get_tree().get_nodes_in_group("puzzle_braziers"):
		var b := node as PuzzleBrazier
		if b and b.puzzle_id == puzzle_id:
			out.append(b)
	return out


func _check_solved() -> void:
	var members := set_members()
	for b in members:
		if not b.is_lit:
			return
	for b in members:
		b._solve()
	GameState.set_flag(flag_name())
	AudioManager.play_sfx("secret")
	Events.show_message("The three flames burn as one. Something glimmers in the storeroom.")


func _solve() -> void:
	solved = true
	is_lit = true
	interactable.enabled = false
	sprite.play(&"brazier_burning")
	light.enabled = true
	light.set("base_energy", 1.1)


func apply_memory() -> void:
	if GameState.has_flag(flag_name()):
		_solve()
