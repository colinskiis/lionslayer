extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		quit(2)
		return
	var data = root.get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	main._on_hero_chosen("tiger")
	var combat = main._combat_screen
	main._show_screen(combat)
	combat.start_combat(["lioness_scout"], "combat")
	# Only the held instance leaves the fan, even across a UI rebuild.
	var guard = data.make_card_instance("tiger_defend")
	combat.hand.assign([guard, guard.duplicate(true), data.make_card_instance("tiger_strike")])
	combat._refresh_all_ui()
	combat._on_card_pressed(combat._hand_widgets[0], Vector2(400, 600))
	assert(not combat._hand_widgets[0].visible and combat._hand_widgets[1].visible)
	combat._refresh_all_ui()
	assert(not combat._hand_widgets[0].visible and combat._drag_ghost.visible)
	combat._cancel_targeting()
	assert(combat._hand_widgets[0].visible and combat.hand.size() == 3)
	combat._select_card_by_hotkey(combat._hand_widgets[1])
	assert(combat._hand_widgets[0].visible and not combat._hand_widgets[1].visible)
	combat._cancel_targeting()
	assert(combat._hand_widgets[1].visible)
	combat._on_card_pressed(combat._hand_widgets[2], Vector2(800, 600))
	assert(not combat._hand_widgets[2].visible)
	combat._finish_card_drag(Vector2(800, 600))
	assert(combat._hand_widgets[2].visible and combat._targeting_arrow.active)
	combat._cancel_targeting()
	var enemy = combat.enemies[0]
	var row = enemy._intent_row
	var count := 0
	for definition in data.ENEMIES.values():
		for move in definition.moves + definition.get("second_phase", {}).get("moves", []):
			enemy.current_intent = move
			enemy.update_intent_display(false)
			var expected := int(move.has("damage")) + int(move.has("block")) + int(move.has("status_card"))
			for group in ["buffs", "debuffs"]:
				expected += move.get(group, {}).size()
			var icons := 0
			for child in row.get_children():
				if child is TextureRect:
					assert(child.texture != null, move.label)
					var file = child.texture.resource_path.get_file()
					assert(file not in ["buff.png", "debuff.png", "weak.png"])
					icons += 1
				else:
					assert(child is Label and child.text.replace("×", "").is_valid_int())
			assert(icons == expected and icons > 0, move.label)
			count += 1
	for test in [[7,1,"knife"], [8,1,"sword"], [5,3,"sword"], [4,4,"scythe"]]:
		enemy.current_intent = {"damage":test[0], "hits":test[1]}
		enemy.update_intent_display(false)
		assert(row.get_child(0).texture.resource_path.ends_with("/" + test[2] + ".svg"))
	enemy.current_intent = {"label":"Earthshaker Roar", "damage":27, "status_card":"dazed"}
	enemy.update_intent_display(false)
	assert(enemy._intent_panel.tooltip_text == "Earthshaker Roar\nDeal 27 damage.\nAdd Dazed to your discard pile.")
	assert(enemy._intent_panel.accessibility_name == enemy._intent_panel.tooltip_text)
	enemy.current_intent = {"damage":6, "hits":2, "debuffs":{"weak":1}}
	enemy.update_intent_display(false)
	assert("Deal 6 × 2 damage.\nApply 1 Weak." in enemy._intent_panel.tooltip_text)
	enemy.update_intent_display(true, 6)
	assert(row.get_child(0).texture.resource_path.ends_with("/sword.svg"))
	assert(row.get_child(1).text == "15")
	assert(row.get_child(2).texture.resource_path.ends_with("/broken_blade.svg"))
	assert("Deal 6 damage to Slash.\nDeal 9 damage to you." in enemy._intent_panel.tooltip_text)
	assert("Weak" in enemy._intent_panel.tooltip_text)
	var regions := []
	for hero in data.HEROES:
		run.hero_id = hero
		combat.energy = 0
		combat._refresh_energy()
		assert(combat._energy_art.self_modulate.v < 0.5)
		assert(combat._energy_disc.self_modulate == combat._energy_art.self_modulate)
		var frame = combat._energy_art.texture
		assert(frame.region not in regions and Rect2(Vector2.ZERO, frame.atlas.get_size()).encloses(frame.region))
		regions.append(frame.region)
		combat.energy = 3
		combat._refresh_energy()
		assert(combat._energy_art.self_modulate == Color.WHITE and combat._energy_disc.self_modulate == Color.WHITE)
		var energy_style = combat._energy_disc.get_theme_stylebox("panel")
		var card_style = combat._hand_widgets.front()._cost_panel.get_theme_stylebox("panel")
		assert(energy_style.bg_color == card_style.bg_color and energy_style.border_color == card_style.border_color)
	print("Checked %d enemy moves and %d energy frames." % [count, regions.size()])
	combat.stop_combat()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(2.0).timeout
	quit()
