class_name Objective
extends RefCounted
## The current objective, worked out from the run's state (keys held, doors
## opened, rooms visited, flags), so it is always right after loading a save.
## Shown on the map screen and announced by the HUD when it changes
## (handbook 49: the player should always know what to do next).


static func current(tree: SceneTree) -> String:
	if tree == null:
		return ""
	if GameState.victory:
		return "You escaped the dungeon."
	if GameState.has_flag("boss_defeated"):
		return "Climb the great stair into the daylight."
	if _door_open(tree, "gold"):
		if GameState.is_visited("Room05_Exit"):
			return "Defeat the Bone Warden at the top of the stair."
		return "Go through the gold door into the Gate of Dawn."
	if GameState.key_count("gold") > 0:
		return "Open the gold door in the east transept of the Hall of Bones."
	if _door_open(tree, "gate"):
		return "Claim the Gold Key from the chest in the Treasure Vault."
	if _door_open(tree, "iron"):
		return "Defeat the skeletons in the Hall of Bones to raise the west gate."
	if GameState.key_count("iron") > 0:
		return "Open the iron door at the top of the cistern landing."
	if GameState.is_visited("Room02_SlimeCavern"):
		return "Defeat the slimes in the Flooded Cistern to find the Iron Key."
	return "Escape the cells: follow the corridor east."


## True when a door of that type in the level is open.
static func _door_open(tree: SceneTree, door_type: String) -> bool:
	for node in tree.get_nodes_in_group("doors"):
		var d := node as Door
		if d and d.door_type == door_type and d.is_open:
			return true
	return false
