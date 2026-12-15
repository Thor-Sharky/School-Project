class_name FX
extends RefCounted
## Static helpers for one-shot visual effects and game feel.

const ONE_SHOT := preload("res://Scenes/Effects/OneShotEffect.tscn")


## Spawns a one-shot effect animation ("hit_spark", "poof", "sparkle", "dust").
static func spawn(context: Node, anim: StringName, world_pos: Vector2) -> AnimatedSprite2D:
	var tree := context.get_tree()
	if tree == null:
		return null
	var parent: Node = tree.get_first_node_in_group("effects_layer")
	if parent == null:
		parent = tree.current_scene
	var fx: AnimatedSprite2D = ONE_SHOT.instantiate()
	parent.add_child(fx)
	fx.global_position = world_pos.round()
	fx.play(anim)
	return fx


## Screen shake, scaled by the player's Screen shake option (Off / Low / Full).
static func shake(context: Node, strength: float, duration: float = 0.15) -> void:
	var settings := context.get_node_or_null("/root/Settings")
	if settings != null:
		strength *= settings.shake_scale()
	if strength <= 0.0:
		return
	var cam := context.get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.shake(strength, duration)


## Freezes gameplay for a few frames to sell impacts.
static func hit_stop(context: Node, duration: float = 0.05, scale: float = 0.05) -> void:
	var tree := context.get_tree()
	if tree == null or Engine.time_scale < 1.0:
		return
	Engine.time_scale = scale
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
