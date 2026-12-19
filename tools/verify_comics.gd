extends SceneTree

# Run via tools/verify.py with disposable profiles.
func _initialize() -> void:
	call_deferred("_check")

var failures: Array[String] = []

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures.append(detail)
		push_error(detail)

func _check() -> void:
	var run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		quit(2)
		return
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(3)
	var comp = root.get_node("Compendium")
	var audio = root.get_node("AudioManager")
	audio.reading_size = 18
	var title = main._title_screen
	var reader = title._comic
	reader.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	reader.size = Vector2(1280, 720)
	var heroes = root.get_node("GameData").HEROES
	for hero in heroes:
		title._select_hero(hero)
		check(title._comic_btn.disabled == not comp.is_hero_unlocked(hero), "Wrong comic lock for " + hero)
		if not comp.is_hero_unlocked(hero):
			title._comic_btn.pressed.emit()
			reader.open(hero)
			check(not reader.visible, "Opened locked comic for " + hero)
	for hero in comp.ARMADILLO_UNLOCK_HEROES:
		comp.record_act1_boss_clear(hero)
		comp.record_act2_boss_clear(hero)
		comp.record_act3_boss_clear(hero)
	check(not comp.is_hero_unlocked("python"), "Act III unlocked Rivercoil early")
	comp.record_victory(1)
	title.refresh_unlocks()
	var stories := {}
	for hero in heroes:
		title._select_hero(hero)
		check(not title._comic_btn.disabled, "Comic still locked for " + hero)
		title._comic_btn.pressed.emit()
		check(reader.visible and reader._hero == hero and reader._back.disabled, "Failed to open " + hero)
		stories[reader._heading.text] = true
		var seen := {}
		check(reader._page_count == 10, "Expected ten pages for " + hero)
		for page in 10:
			await process_frame
			await process_frame
			check(reader._page == page, "Wrong comic page for " + hero)
			check(reader._counter.text == "%d   /   10" % (page + 1), "Incorrect counter for " + hero)
			check(reader._next.text.begins_with("Finish") == (page == 9), "Wrong finish button for " + hero)
			for i in 2:
				var art = reader._pictures[i].texture
				var caption = reader._captions[i]
				var sheet := str(hero) + (".png" if page < 3 else "_journey.png")
				check(art != null and art.atlas.resource_path.ends_with("/" + sheet), "Wrong art for " + hero)
				check(Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region), "Panel outside sheet for " + hero)
				seen[sheet + str(art.region)] = true
				check(not caption.text.is_empty() and caption.get_visible_line_count() >= caption.get_line_count(), "Clipped caption for %s %d/%d" % [hero, page, i])
			if page in [1, 3, 9]:
				reader._back.pressed.emit()
				check(reader._page == page - 1, "Previous failed")
				reader._next.pressed.emit()
			reader._next.pressed.emit()
		check(seen.size() == 20, "Repeated panel for " + hero)
		check(not reader.visible and title._selected_hero == hero and title._comic_btn.is_visible_in_tree(), "Finish failed for " + hero)
	check(stories.size() == heroes.size(), "Missing or repeated story")
	title._select_hero("armadillo")
	title._comic_btn.pressed.emit()
	main._on_profile_selected(4)
	check(not reader.visible and title._comic_btn.disabled, "Comic carried across profiles")
	check(not run.active and not run.has_saved_run(), "Reading created a run")
	audio.stop_score()
	main.queue_free()
	await create_timer(2.0).timeout
	print("Comic checks · ", stories.size(), " stories · ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
