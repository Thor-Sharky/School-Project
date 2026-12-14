extends RefCounted
## Base class for Dungeonbound automated test suites.
## Suites extend this file and implement `func run() -> void` (may await).

var tree: SceneTree
var failures: Array[String] = []
var checks: int = 0
var suite_name: String = ""


func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("[FAIL] %s: %s" % [suite_name, message])
	return condition


func check_eq(actual, expected, message: String) -> bool:
	return check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func wait_frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func wait_physics(n: int) -> void:
	for i in n:
		await tree.physics_frame


func wait_seconds(seconds: float) -> void:
	await tree.create_timer(seconds, true, true).timeout


func press(action: StringName) -> void:
	Input.action_press(action)


func release(action: StringName) -> void:
	Input.action_release(action)


## Sends a real press + release through the input pipeline (reaches _unhandled_input).
func tap(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	await wait_frames(1)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await wait_frames(1)


func release_all() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "attack", "interact", "pause"]:
		Input.action_release(a)


## Instance a scene as the current scene and wait until it is ready.
func load_scene(path: String) -> Node:
	var packed: PackedScene = load(path)
	if not check(packed != null, "scene loads: " + path):
		return null
	var inst := packed.instantiate()
	var old := tree.current_scene
	tree.root.add_child(inst)
	tree.current_scene = inst
	if old:
		old.queue_free()
	await wait_frames(2)
	return inst


func unload_scene(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
	tree.paused = false
	await wait_frames(2)


func run() -> void:
	pass
