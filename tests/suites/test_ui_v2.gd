extends "res://tests/test_case.gd"
## v2 readability, comfort and audio: screen shake and flashing options, key
## remapping (swaps, reserved keys, saving, the Controls panel, the prompt),
## the HUD boss bar, damage direction marker, save notice and objective, the
## objective logic, the map screen (explored rooms, symbols, hidden secret),
## the F3 debug view, scenery fading in front of actors, footstep materials,
## room ambience and the boss music.

var main: Node
var player: Player


func run() -> void:
	await _test_shake_option()
	_test_bindings()
	_test_settings_file()
	await _test_controls_panel()
	main = await load_scene("res://Main.tscn")
	main.auto_advance = false
	player = main.player
	await wait_frames(3)
	await _test_reduced_flashing()
	await _test_prompt_key()
	await _test_damage_marker()
	await _test_save_notice()
	await _test_objectives()
	await _test_map_screen()
	await _test_debug_overlay()
	await _test_occlusion()
	await _test_audio()
	await _test_boss_bar()
	await unload_scene(main)
	Settings.reset_to_defaults()


# ------------------------------------------------------------------ helpers
func _room(id: String) -> Room:
	for r in main.rooms:
		if r.room_id == id:
			return r
	return null


func _warp(room: Room, world_pos: Vector2, wait: int = 3) -> void:
	main.current_room.set_active(false)
	player.velocity = Vector2.ZERO
	player.global_position = world_pos
	main.current_room = room
	room.set_active(true)
	main.camera.bounds = room.get_world_rect()
	main.camera.snap_to_target()
	main.room_entered.emit(room)
	await wait_physics(wait)


func _cell_pos(room: Room, cell: Vector2i) -> Vector2:
	return room.global_position + Vector2(cell * 16) + Vector2(8, 14)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	return e


## Every action an input would trigger.
func _actions_for(e: InputEvent) -> Array:
	var out := []
	for action in Settings.REMAPPABLE:
		if InputMap.event_is_action(e, action, true):
			out.append(action)
	return out


func _first_of(room: Room, type_check: Callable) -> Node:
	for n in room.entities.get_children():
		if type_check.call(n):
			return n
	return null


# --------------------------------------------------------------- comfort
func _test_shake_option() -> void:
	var cam := GameCamera.new()
	tree.root.add_child(cam)
	cam.make_current()
	await wait_frames(1)
	var strengths := []
	for level in [2, 1, 0]:
		Settings.set_shake_level(level)
		cam.set("_shake_strength", 0.0)
		cam.set("_shake_time_left", 0.0)
		FX.shake(cam, 4.0, 0.3)
		strengths.append(float(cam.get("_shake_strength")))
	check_eq(strengths, [4.0, 2.0, 0.0], "screen shake: Full = 4 px, Low = half, Off = none")
	check_eq(Settings.SHAKE_NAMES[Settings.shake_level], "Off", "shake level names")
	Settings.set_shake_level(2)
	cam.queue_free()
	await wait_frames(1)


func _test_reduced_flashing() -> void:
	Settings.set_reduced_flashing(true)
	check(is_equal_approx(Settings.flash_strength(), 0.35), "reduced flashing softens hit flashes")
	# invulnerability: steady see-through instead of blinking
	player.call("_start_invulnerability")
	await wait_frames(2)
	var alphas := {}
	for i in 30:
		await wait_physics(1)
		alphas[snappedf(player.sprite.modulate.a, 0.01)] = true
	check(alphas.size() == 1 and alphas.has(0.55), "reduced flashing: no blinking while invulnerable (%s)" % str(alphas.keys()))
	await wait_seconds(1.3)
	check(is_equal_approx(player.sprite.modulate.a, 1.0), "the knight is opaque again afterwards")
	# last heart: steady red edge, no pulsing tween
	var hud: HUD = main.hud
	player.health.take_damage(player.health.current - 1)
	await wait_frames(30)
	var a1: float = hud.danger.modulate.a
	await wait_frames(25)
	check(hud.is_in_danger() and is_equal_approx(a1, hud.danger.modulate.a) and a1 > 0.2,
			"reduced flashing: the last-heart warning is steady (alpha %.2f -> %.2f)" % [a1, hud.danger.modulate.a])
	player.heal_full()
	Settings.set_reduced_flashing(false)
	player.call("_start_invulnerability")
	await wait_frames(2)
	alphas.clear()
	for i in 30:
		await wait_physics(1)
		alphas[snappedf(player.sprite.modulate.a, 0.01)] = true
	check(alphas.has(0.25) and alphas.has(1.0), "normal flashing: the knight blinks while invulnerable")
	await wait_seconds(1.3)


# -------------------------------------------------------------- bindings
func _test_bindings() -> void:
	Settings.reset_bindings()
	check(Settings.bindings_are_default(), "bindings start at the defaults")
	check_eq(Settings.binding_text("attack", "key"), "J", "attack key slot shows J")
	check_eq(Settings.binding_text("pause", "key"), "P", "Esc is fixed, so pause's slot shows P")
	check_eq(Settings.binding_text("dodge", "pad"), "B", "dodge pad slot shows B")
	check_eq(Settings.binding_text("move_up", "pad"), "D-pad up", "movement has d-pad buttons")
	for action in Settings.REMAPPABLE:
		check(Settings.binding(action, "key") != null and Settings.binding(action, "pad") != null,
				"'%s' has a key and a gamepad button" % action)

	# a free key
	check_eq(Settings.rebind("attack", "key", _key(KEY_F)), "", "binding a free key swaps nothing")
	check_eq(_actions_for(_key(KEY_F)), ["attack"], "F now attacks")
	check(_actions_for(_key(KEY_J)).is_empty(), "J no longer does anything")
	check(_actions_for(_key(KEY_SPACE)).has("attack"), "the extra attack key (Space) is kept")
	# a key another action uses: they swap
	check_eq(Settings.rebind("attack", "key", _key(KEY_W)), "move_up", "taking W from Move up swaps them")
	check_eq(_actions_for(_key(KEY_W)), ["attack"], "W only attacks")
	check_eq(_actions_for(_key(KEY_F)), ["move_up"], "Move up got F")
	check_eq(Settings.binding_text("move_up", "key"), "F", "Move up's slot shows F")
	# an extra key of another action is taken without a swap
	Settings.rebind("dodge", "key", _key(KEY_SPACE))
	check_eq(_actions_for(_key(KEY_SPACE)), ["dodge"], "Space moved from attack to dodge")
	check(_actions_for(_key(KEY_SHIFT)).is_empty(), "dodge's old key (Shift) is free again")
	# reserved keys
	for code in [KEY_ESCAPE, KEY_F3, KEY_F11]:
		check(not Settings.can_bind(_key(code), "key"), "%s cannot be bound" % OS.get_keycode_string(code))
	var before := Settings.binding_text("interact", "key")
	check_eq(Settings.rebind("interact", "key", _key(KEY_ESCAPE)), "", "rebinding to Esc is refused")
	check_eq(Settings.binding_text("interact", "key"), before, "interact keeps its key")
	check(_actions_for(_key(KEY_ESCAPE)) == ["pause"], "Esc still pauses")
	check(not Settings.can_bind(_key(KEY_F), "pad") and not Settings.can_bind(_pad(JOY_BUTTON_A), "key"),
			"keys go in key slots and buttons in pad slots only")
	# gamepad
	Settings.rebind("interact", "pad", _pad(JOY_BUTTON_A))
	check_eq(_actions_for(_pad(JOY_BUTTON_A)), ["interact"], "pad A now interacts")
	check_eq(Settings.rebind("dodge", "pad", _pad(JOY_BUTTON_A)), "interact", "pad buttons swap too")
	check_eq(_actions_for(_pad(JOY_BUTTON_B)), ["interact"], "interact got B")
	# no input ever triggers two actions
	var clash := false
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_J, KEY_K, KEY_E, KEY_M, KEY_P, KEY_F, KEY_SPACE, KEY_SHIFT, KEY_TAB]:
		if _actions_for(_key(code)).size() > 1:
			clash = true
	check(not clash, "no key triggers two actions after remapping")
	check(not Settings.bindings_are_default(), "changed bindings are not the defaults")
	Settings.reset_bindings()
	check(Settings.bindings_are_default() and Settings.binding_text("attack", "key") == "J",
			"Defaults restores every binding")


func _test_settings_file() -> void:
	Settings.reset_to_defaults()
	Settings.set_shake_level(1)
	Settings.set_reduced_flashing(true)
	Settings.rebind("map", "key", _key(KEY_N))
	Settings.save_settings()
	Settings.reset_to_defaults()
	check(Settings.binding_text("map", "key") == "M" and Settings.shake_level == 2, "reset before loading")
	Settings.load_settings()
	check_eq(Settings.shake_level, 1, "screen shake level is saved")
	check(Settings.reduced_flashing, "reduced flashing is saved")
	check_eq(Settings.binding_text("map", "key"), "N", "key bindings are saved")
	check_eq(_actions_for(_key(KEY_N)), ["map"], "a loaded binding works")
	# a hand-edited file that would leave an action without keys is ignored
	var cfg := ConfigFile.new()
	cfg.load(Settings.path)
	cfg.set_value("input", "attack", [{"t": "pad", "button": 2}])
	cfg.set_value("input", "dodge", "garbage")
	cfg.save(Settings.path)
	Settings.reset_to_defaults()
	Settings.load_settings()
	check_eq(Settings.binding_text("attack", "key"), "J", "a binding list without keys is ignored")
	check_eq(Settings.binding_text("dodge", "key"), "Shift", "a broken binding entry is ignored")
	Settings.reset_to_defaults()
	DirAccess.remove_absolute(Settings.path)


func _test_controls_panel() -> void:
	var menu := await load_scene("res://Scenes/MainMenu/MainMenu.tscn")
	menu.controls_button.pressed.emit()
	await wait_frames(2)
	var panel: ControlsPanel = menu.controls
	check(panel.visible, "Controls panel opens from the main menu")
	check_eq(panel.slot_buttons.size(), Settings.REMAPPABLE.size() * 2, "a key and a pad box per action")
	var box: Button = panel.slot_buttons["attack/key"]
	check_eq(box.text, "J", "boxes show the current bindings")
	check(panel.reset_button.disabled, "Defaults is greyed out while nothing changed")
	box.pressed.emit()
	check(panel.is_listening() and box.text == "press...", "choosing a box waits for a key")
	panel._input(_key(KEY_ESCAPE))
	check(not panel.is_listening() and box.text == "J", "Esc cancels without changing the key")
	check(panel.visible, "Esc while waiting does not close the panel")
	box.pressed.emit()
	panel._input(_pad(JOY_BUTTON_A))
	check(panel.is_listening(), "a gamepad button does not fit a key box")
	panel._input(_key(KEY_L))
	check(not panel.is_listening() and box.text == "L", "the next key is bound (attack = L)")
	check_eq(_actions_for(_key(KEY_L)), ["attack"], "L attacks")
	check(not panel.reset_button.disabled, "Defaults is available after a change")
	(panel.slot_buttons["dodge/key"] as Button).pressed.emit()
	panel._input(_key(KEY_L))
	check_eq(panel.hint.text, "Swapped with Attack.", "the panel says when two actions swapped")
	check_eq((panel.slot_buttons["attack/key"] as Button).text, "Shift", "the swapped box updates")
	panel.reset_button.pressed.emit()
	check_eq(box.text, "J", "Defaults puts the boxes back")
	panel.back_button.pressed.emit()
	await wait_frames(1)
	check(not panel.visible and FileAccess.file_exists(Settings.path), "closing the panel saves the bindings")
	DirAccess.remove_absolute(Settings.path)
	await unload_scene(menu)


func _test_prompt_key() -> void:
	var vault := _room("Room04_Vault")
	var chest: Node2D = vault.entities.get_node("Chest_3_12")
	await _warp(vault, chest.global_position + Vector2(0, 16), 4)
	player.facing = Vector2.UP
	await wait_physics(3)
	check_eq(player.prompt.text(), "Open", "the chest prompt shows")
	check_eq(player.prompt.key_text(), "E", "the prompt shows E by default")
	Settings.rebind("interact", "key", _key(KEY_F))
	await wait_physics(1)
	check_eq(player.prompt.key_text(), "F", "the prompt follows a remapped Interact key")
	Settings.reset_bindings()


# ------------------------------------------------------------------- HUD
func _test_damage_marker() -> void:
	var hud: HUD = main.hud
	var start := _room("Room01_Start")
	await _warp(start, _cell_pos(start, Vector2i(10, 14)))
	player.heal_full()
	var hit := Hitbox.new()
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	hit.add_child(shape)
	start.entities.add_child(hit)
	hit.global_position = player.global_position + Vector2(-30, -10)
	player.hurtbox.invulnerable = false
	player.hurtbox.receive_hit(hit)
	await wait_frames(2)
	check(hud.damage_marker.visible, "a hit shows the damage marker")
	check_eq((hud.damage_marker.texture as AtlasTexture).region.position.x, 44.0, "the chevron points left, toward the hit")
	var centre := player.get_global_transform_with_canvas().origin
	check(hud.damage_marker.position.x + 5 < centre.x, "the marker sits on the side the hit came from")
	await wait_seconds(1.0)
	check(not hud.damage_marker.visible, "the marker fades out")
	hud.show_damage_marker(Vector2(0.3, 1.0))
	check_eq((hud.damage_marker.texture as AtlasTexture).region.position.x, 22.0, "hits from below use the downward chevron")
	hud.show_damage_marker(Vector2(1, -1))
	check_eq((hud.damage_marker.texture as AtlasTexture).region.position.x, 77.0, "diagonal hits use the diagonal chevrons")
	hit.queue_free()
	player.heal_full()
	await wait_seconds(1.3)


func _test_save_notice() -> void:
	var hud: HUD = main.hud
	check(not hud.save_notice.visible, "no save notice at first")
	var start := _room("Room01_Start")
	var shrine := _first_of(start, func(n: Node) -> bool: return n is Shrine) as Shrine
	await _warp(start, shrine.spawn_point())
	shrine.pray(player)
	await wait_frames(15)
	check(hud.save_notice.visible and hud.save_notice.modulate.a > 0.5, "praying shows 'Game saved'")
	var r := hud.save_notice.get_global_rect()
	check(r.end.x <= 640 and r.end.y <= 360 and r.position.x > 320, "the notice sits in the bottom-right corner")
	await wait_seconds(3.2)
	check(not hud.save_notice.visible, "the save notice goes away")
	SaveGame.erase()


func _test_objectives() -> void:
	var hud: HUD = main.hud
	GameState.keys.clear()
	await wait_seconds(0.6)
	check(Objective.current(tree).begins_with("Escape the cells"), "first objective: escape the cells")
	check_eq(hud.objective_text, Objective.current(tree), "the HUD knows the objective")
	GameState.mark_visited("Room02_SlimeCavern")
	check(Objective.current(tree).contains("Iron Key"), "in the cistern: find the Iron Key")
	GameState.add_key("iron")
	await wait_seconds(0.6)
	check(Objective.current(tree).contains("iron door"), "with the Iron Key: open the iron door")
	check(hud.objective_panel.visible, "a new objective is announced")
	check(hud.objective_label.text.begins_with("Objective: "), "the announcement names it")
	var widest := 0.0
	var font := hud.objective_label.get_theme_font("font")
	for line in hud.objective_label.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, hud.objective_label.get_theme_font_size("font_size")).x)
	check(widest <= HUD.OBJECTIVE_WIDTH and hud.objective_panel.size.y < 50,
			"long objectives wrap into a small panel (%d px wide, %d px tall)" % [widest, hud.objective_panel.size.y])
	var doors := {}
	for d in tree.get_nodes_in_group("doors"):
		doors[(d as Door).door_type] = d
	(doors["iron"] as Door).open(true)
	check(Objective.current(tree).contains("Hall of Bones"), "iron door open: clear the Hall of Bones")
	(doors["gate"] as Door).open(true)
	check(Objective.current(tree).contains("Gold Key"), "gate open: claim the Gold Key")
	GameState.add_key("gold")
	check(Objective.current(tree).contains("gold door"), "with the Gold Key: open the gold door")
	(doors["gold"] as Door).open(true)
	check(Objective.current(tree).contains("Gate of Dawn"), "gold door open: go to the Gate of Dawn")
	GameState.mark_visited("Room05_Exit")
	check(Objective.current(tree).contains("Bone Warden"), "at the gate: defeat the Bone Warden")
	GameState.set_flag("boss_defeated")
	check(Objective.current(tree).contains("daylight"), "after the boss: climb into the daylight")
	GameState.flags.erase("boss_defeated")
	await wait_seconds(5.0 + 1.5)
	check(not hud.objective_panel.visible, "the objective notice fades after a few seconds")


# ------------------------------------------------------------------- map
func _test_map_screen() -> void:
	var map: MapScreen = main.map_screen
	var hall := _room("Room03_BoneHall")
	var start := _room("Room01_Start")
	await _warp(start, _cell_pos(start, Vector2i(10, 14)))
	check(GameState.is_visited("Room01_Start"), "entering a room marks it explored")
	await tap(&"map")
	check(map.is_open and tree.paused, "the map key opens the map and pauses")
	check(map.root.visible, "the map is shown")
	check(map.drawn_rooms.has("Room01_Start") and map.drawn_rooms.has("Room02_SlimeCavern"),
			"explored rooms are drawn")
	check(not GameState.is_visited("Room03_BoneHall") and not map.drawn_rooms.has("Room03_BoneHall"),
			"unexplored rooms are not drawn")
	check(map.drawn_symbols.has("shrine") and map.drawn_symbols.has("lever"), "shrine and lever symbols are shown")
	check(map.objective_label.text == Objective.current(tree), "the map shows the current objective")
	check_eq(map.progress_label.text, "Rooms explored: %d / 5" % map.drawn_rooms.size(), "the map counts explored rooms")
	await wait_frames(3)
	await tap(&"pause")
	check(not map.is_open and not tree.paused, "pause / Esc closes the map")
	check(not main.pause_menu.is_open, "closing the map does not open the pause menu")
	# the secret alcove stays off the map until its wall is broken
	GameState.mark_visited("Room03_BoneHall")
	var wall := _first_of(hall, func(n: Node) -> bool: return n is CrackedWall) as CrackedWall
	var chest: Node2D = hall.entities.get_node("Chest_34_6")
	var hidden := MapScreen.hidden_cells(hall)
	check(hidden.has(hall.world_to_cell(chest.global_position + Vector2(0, -2))), "the secret alcove is hidden on the map")
	check(hidden.size() < 60, "only the alcove is hidden (%d cells)" % hidden.size())
	map.open()
	var chests_before := map.drawn_symbols.count("chest")
	check(not map.drawn_symbols.has("secret"), "no secret symbol before the wall breaks")
	map.close()
	wall.call("_break", true)
	map.open()
	check(MapScreen.hidden_cells(hall).is_empty(), "the alcove appears once the wall is broken")
	check(map.drawn_symbols.has("secret"), "the found secret is marked")
	check_eq(map.drawn_symbols.count("chest"), chests_before + 1, "the alcove's chest appears on the map")
	map.close()
	# not while paused or dead
	main.pause_menu.open()
	await tap(&"map")
	check(not map.is_open, "the map does not open over the pause menu")
	main.pause_menu.resume()
	map.open()
	check(not main.pause_menu.can_pause.call(), "the pause menu does not open over the map")
	map.close()
	await wait_frames(2)


# ----------------------------------------------------------------- debug
func _test_debug_overlay() -> void:
	var overlay: DebugOverlay = main.debug_overlay
	check(not overlay.visible, "the debug view starts hidden")
	var hall := _room("Room03_BoneHall")
	var enemy := _first_of(hall, func(n: Node) -> bool: return n is Enemy and not (n as Enemy).is_dead) as Enemy
	await _warp(hall, enemy.global_position + Vector2(-60, 0))
	await tap(&"debug_overlay")
	check(overlay.visible, "F3 shows the debug view")
	await wait_frames(20)
	check(overlay.shapes_drawn > 5, "collision shapes are drawn (%d)" % overlay.shapes_drawn)
	check(not overlay.states_drawn.is_empty(), "enemy states are labelled (%s)" % str(overlay.states_drawn))
	check(overlay.info.text.contains("FPS") and overlay.info.text.contains("Hall of Bones"), "the info panel shows FPS and the room")
	var path := hall.debug_path(enemy.global_position, player.global_position)
	check(path.size() >= 2 and path[0] == enemy.global_position, "enemy paths can be traced")
	await tap(&"debug_overlay")
	check(not overlay.visible, "F3 hides it again")


# ------------------------------------------------------------- occlusion
func _test_occlusion() -> void:
	var hall := _room("Room03_BoneHall")
	var fader: OcclusionFader = main.occlusion
	var props := fader.props_of(hall)
	var column: Node2D = hall.entities.get_node("Column_27_15")
	var entry := {}
	for e in props:
		if e["node"] == column:
			entry = e
	check(not entry.is_empty(), "columns can hide actors (%d tall props in the hall)" % props.size())
	check(props.all(func(e: Dictionary) -> bool: return not str(e["node"].name).begins_with("Bars")), "bars are never faded")
	var sprite: Node2D = entry["sprite"]
	# move every enemy far away so only the knight counts
	await _warp(hall, column.global_position + Vector2(0, 30))
	await wait_physics(20)
	check(is_equal_approx(sprite.modulate.a, 1.0), "a column in front of nobody stays solid")
	player.global_position = column.global_position + Vector2(0, -8)
	await wait_physics(20)
	check(sprite.modulate.a < 0.5, "the column fades while the knight is behind it (%.2f)" % sprite.modulate.a)
	player.global_position = column.global_position + Vector2(0, 30)
	await wait_physics(20)
	check(is_equal_approx(sprite.modulate.a, 1.0), "it comes back when the knight leaves")
	# lintels over doorways
	var groups := fader.overhead_groups(hall)
	check(not groups.is_empty(), "the hall has lintels over its doorways (%d)" % groups.size())
	var g: Dictionary = groups[0]
	var r: Rect2 = g["rect"]
	player.global_position = Vector2(r.get_center().x, r.end.y + 6)
	await wait_physics(20)
	check(g["alpha"] < 0.5, "a lintel fades while the knight is under it (%.2f)" % g["alpha"])
	var layer: TileMapLayer = g["layer"]
	check(not (layer.get("cell_alpha") as Dictionary).is_empty(), "its tiles are drawn faded")
	player.global_position = Vector2(r.get_center().x, r.end.y + 60)
	await wait_physics(20)
	check(is_equal_approx(g["alpha"], 1.0) and (layer.get("cell_alpha") as Dictionary).is_empty(),
			"the lintel is solid again once the knight walks out")


# ----------------------------------------------------------------- audio
func _test_audio() -> void:
	for amb in ["cells", "cistern", "hall", "vault", "gate"]:
		var s := load("res://Assets/Audio/Ambience/%s.wav" % amb) as AudioStreamWAV
		check(s != null and s.loop_mode == AudioStreamWAV.LOOP_FORWARD, "ambience '%s' is a forward loop" % amb)
	var boss_track := load("res://Assets/Audio/Music/boss.wav") as AudioStreamWAV
	check(boss_track != null and boss_track.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the boss music loops")
	for sfx in ["footstep", "footstep_soft", "footstep_earth"]:
		check(AudioManager.has_sfx(sfx), "sound '%s' exists" % sfx)
	var start := _room("Room01_Start")
	await _warp(start, _cell_pos(start, Vector2i(10, 14)))
	check_eq(AudioManager.current_ambience, "cells", "the cells have their own ambience")
	check(AudioManager.is_ambience_playing(), "the ambience is playing")
	var hall := _room("Room03_BoneHall")
	await _warp(hall, _cell_pos(hall, Vector2i(40, 20)))
	check_eq(AudioManager.current_ambience, "hall", "the ambience changes with the room")
	# footsteps by floor
	var rug_cell := Vector2i(-1, -1)
	var rugs: TileMapLayer = hall.get_node("Rugs")
	for c in rugs.get_used_cells():
		if str(rugs.get_cell_tile_data(c).get_custom_data("step")) == "soft":
			rug_cell = c
			break
	check(rug_cell != Vector2i(-1, -1), "the hall has a carpet")
	player.global_position = hall.global_position + Vector2(rug_cell * 16) + Vector2(8, 8)
	check_eq(player.footstep_sound(), "footstep_soft", "steps are muffled on the carpet")
	player.global_position = _cell_pos(start, Vector2i(10, 14))
	check_eq(player.footstep_sound(), "footstep", "steps ring on the stone of the cells")
	var gate := _room("Room05_Exit")
	var earth := 0
	var floor_layer: TileMapLayer = gate.get_node("Floor")
	for c in floor_layer.get_used_cells():
		if gate.footstep_sound(gate.global_position + Vector2(c * 16) + Vector2(8, 8)) == "footstep_earth":
			earth += 1
	check(earth > 40, "the weathered gate has earthy floors (%d cells)" % earth)
	await _warp(start, _cell_pos(start, Vector2i(10, 14)))


func _test_boss_bar() -> void:
	var hud: HUD = main.hud
	check(not hud.boss_bar.visible, "no boss bar before the fight")
	var gate := _room("Room05_Exit")
	var warden := _first_of(gate, func(n: Node) -> bool: return n is BoneWarden) as BoneWarden
	await _warp(gate, warden.global_position + Vector2(0, 80))
	warden.awaken()
	await wait_frames(30)
	check(hud.is_boss_bar_shown(), "the boss bar appears when the Warden wakes")
	check_eq(hud.boss_name.text, warden.display_name, "it names the boss")
	check_eq(AudioManager.current_track, "boss", "the boss music starts")
	var m := warden.health.max_health
	check(hud.boss_fill.max_value == m and hud.boss_fill.value == m, "the bar starts full")
	warden.health.take_damage(3)
	await wait_frames(2)
	check_eq(int(hud.boss_fill.value), m - 3, "the fill drops at once")
	check_eq(int(hud.boss_trail.value), m, "the trail still shows the chunk just lost")
	await wait_seconds(1.0)
	check_eq(int(hud.boss_trail.value), m - 3, "then the trail drains")
	var bar := hud.boss_bar.get_global_rect()
	check(bar.end.y <= 360 and bar.position.y > 300, "the bar sits at the bottom of the screen")
	Events.message_shown.emit("Test notice")
	await wait_frames(3)
	check(hud.toast.get_global_rect().end.y <= bar.position.y, "notices move up above the boss bar")
	warden.health.take_damage(warden.health.current)
	await wait_seconds(2.5)
	check(not hud.boss_bar.visible, "the boss bar leaves after the Warden falls")
	await wait_seconds(2.0)
	check_eq(AudioManager.current_track, "dungeon", "the dungeon theme returns after the fight")
