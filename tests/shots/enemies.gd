extends RefCounted
## Screenshot setup: slimes and a skeleton closing in on the knight.
func run(tree: SceneTree, scene: Node) -> void:
	var ents: Node2D = scene.get_node("Entities")
	var player: Player = ents.get_node("Player")
	player.global_position = Vector2(300, 220)
	var specs := [["res://Scenes/Enemies/Slime.tscn", Vector2(250, 190), false],
		["res://Scenes/Enemies/Slime.tscn", Vector2(350, 260), true],
		["res://Scenes/Enemies/Skeleton.tscn", Vector2(370, 200), false],
		["res://Scenes/Enemies/Skeleton.tscn", Vector2(240, 250), false]]
	for s in specs:
		var e: Enemy = load(s[0]).instantiate()
		if s[2]:
			e.crimson = true
		ents.add_child(e)
		e.global_position = s[1]
	for i in 50:
		await tree.physics_frame
