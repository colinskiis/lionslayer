extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		quit(2)
		return
	var camps := 0
	var events := 0
	var elite := 0
	var doubles := 0
	for seed_id in 5000:
		run.rng.seed = seed_id+1
		run.generate_act_map()
		var reachable := {}
		var streaks := {}
		for row in run.map_rows:
			for node in row:
				assert(node.row == 0 or reachable.has(node.id))
				assert(node.row == 12 or node.next.size() > 0)
				if node.row == 11:
					assert(node.type == "rest")
				elif node.type == "rest":
					camps += 1
				elif node.type == "event":
					events += 1
				if node.type == "elite":
					elite += 1
				var streak: int = streaks.get(node.id,0)+1 if node.type == "rest" else 0
				assert(streak < 3)
				if streak == 2:
					doubles += 1
				for next_id in node.next:
					var child = run.get_node_by_id(next_id)
					assert(child.type != node.type or not node.type in ["shop","elite"])
					reachable[next_id] = true
					streaks[next_id] = maxi(streaks.get(next_id,0),streak)
	assert(events/5000.0 > 15.5 and events/5000.0 < 16.5)
	print("Random camps per map ", camps/5000.0, ", mystery nodes ", events/5000.0)
	print("5000 maps valid, average elites ",elite/5000.0, ", double campfire nodes ",doubles)
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	main._on_hero_chosen("tiger")
	main._open_map()
	await create_timer(.6).timeout
	var ink = main._map_screen.ink
	ink.buttons.pen.pressed.emit()
	var pos = main._map_screen._scroll.global_position + Vector2(170,120)
	for down in [true,false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = pos
		root.push_input(event,true)
		if down:
			var motion = InputEventMouseMotion.new()
			motion.position = pos + Vector2(110,45)
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(motion,true)
		await process_frame
	assert(run.map_marks.size() == 1 and run.map_marks[0].size() > 50)
	var original = run.map_marks[0].duplicate()
	await process_frame
	main._save_and_quit_to_title()
	main._on_continue_run()
	await create_timer(.5).timeout
	assert(run.map_marks.size() == 1 and run.map_marks[0] == original)
	ink.buttons.eraser.pressed.emit()
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = pos + Vector2(55,22.5)
	root.push_input(click,true)
	await process_frame
	assert(run.map_marks.size() == 2)
	assert(run.map_marks[0][0] == original[0] and run.map_marks[1][-1] == original[-1])
	assert(run.map_marks[0][-1].distance_to(run.map_marks[1][0]) >= 19)
	ink.buttons.paper.pressed.emit()
	assert(run.map_marks.is_empty() and ink.mode == "")
	print("DRAW SAVE LOAD SPOT ERASE AND CLEAR PASS")
	root.get_node("AudioManager").stop_score()
	await create_timer(.4).timeout
	quit()
