extends SceneTree

# Run with: godot --headless --path /Users/colin/projects/lionslayer --script res://tools/verify_game.gd

func _init() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var errors: Array[String] = []
	var gd = root.get_node("GameData")
	var rs = root.get_node("RunState")

	print("1. Checking all art textures exist...")
	for a in gd.ACTS:
		if not FileAccess.file_exists(a["bg"]):
			errors.append("Missing act bg: " + a["bg"])
	for hid in gd.HEROES.keys():
		if not FileAccess.file_exists(gd.HEROES[hid]["sprite"]):
			errors.append("Missing hero sprite: " + gd.HEROES[hid]["sprite"])
	for eid in gd.ENEMIES.keys():
		var e: Dictionary = gd.ENEMIES[eid]
		if eid.to_lower().contains("tiger") or str(e["name"]).to_lower().contains("tiger"):
			errors.append("Forbidden tiger enemy found: " + eid)
		if not FileAccess.file_exists(e["sprite"]):
			errors.append("Missing enemy sprite: " + e["sprite"])
	for cid in gd.CARDS.keys():
		var art: String = gd.CARDS[cid]["art"]
		if not FileAccess.file_exists(art):
			errors.append("Missing card art: " + art)
	for extra in ["title_bg.png", "campfire_bg.png"]:
		if not FileAccess.file_exists(gd.ART_BG + extra):
			errors.append("Missing bg: " + extra)

	print("   Heroes: %d | Cards: %d | Enemies: %d | Relics: %d | Potions: %d | Events: %d" % [
		gd.HEROES.size(), gd.CARDS.size(), gd.ENEMIES.size(), gd.RELICS.size(), gd.POTIONS.size(), gd.EVENTS.size()
	])

	print("2. Instantiating Main.tscn & testing full run flow...")
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	if main_scene == null:
		errors.append("Failed to load res://scenes/Main.tscn")
	else:
		var main := main_scene.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame
		print("DIAG viewport=", root.get_visible_rect(), " main.size=", main.size, " title.size=", main._title_screen.size, " hud.size=", main._top_hud.size, " map.size=", main._map_screen.size)
		if main.size.x < 1000 or main._map_screen.size.x < 1000:
			errors.append("Root/screen layout collapsed! main.size=" + str(main.size) + " map.size=" + str(main._map_screen.size))

		# Test Tiger run + combat + card play + status effects + potion
		main._on_hero_chosen("tiger")
		await process_frame
		if rs.deck.size() != 10 or rs.hp != 80:
			errors.append("Tiger starter run mismatch")

		# Start combat vs Savanna Lioness
		main._combat_screen.start_combat(["lioness_scout"], "combat")
		await process_frame
		await process_frame
		var cs = main._combat_screen
		var prig = cs.player_view._rig
		print("RIG DIAG visible=", prig.visible, " size=", prig.size, " tex=", prig._tex, " v0=", prig._deformed_verts[0], " vLast=", prig._deformed_verts[prig._deformed_verts.size() - 1], " tint=", prig._tint)
		if cs.hand.size() < 5 or cs.enemies.size() != 1:
			errors.append("Combat failed to draw hand or spawn enemy")

		# Apply Vulnerable & Bleed and play first playable attack/skill
		cs.enemies[0].add_status("vulnerable", 2)
		cs.enemies[0].add_status("bleed", 3)
		var played := false
		for c in cs.hand.duplicate():
			if int(c.get("cost", 99)) <= cs.energy:
				cs._play_card(c, cs.enemies[0])
				played = true
				break
		if not played:
			errors.append("Failed to play any card in Tiger combat")

		# Use starter Fire Potion
		cs.try_use_potion(0)
		await process_frame

		# Test Chimpanzee run + Rest Site + Shop + Event + 3-Act transitions
		main._on_hero_chosen("chimp")
		await process_frame
		if rs.deck.size() != 11 or rs.hp != 70:
			errors.append("Chimp starter run mismatch")

		main._rest_screen.open_rest_site()
		main._shop_screen.open_shop()
		main._event_screen.open_random_event()
		main._reward_screen.setup_rewards("boss")
		main._open_compendium()
		for tab in ["cards", "enemies", "relics", "potions"]:
			main._compendium_screen._current_tab = tab
			main._compendium_screen._refresh()
		await process_frame

		# Test 5-Profile selection, customization & Shark unlock flow without clobbering real save
		var comp = root.get_node("Compendium")
		var prev_profile_idx: int = comp.active_profile_idx
		var prev_profiles: Array = comp.profiles.duplicate(true)
		var prev_cards: Dictionary = comp.seen_cards.duplicate()
		var prev_enemies: Dictionary = comp.seen_enemies.duplicate()
		var prev_relics: Dictionary = comp.seen_relics.duplicate()
		var prev_potions: Dictionary = comp.seen_potions.duplicate()
		var prev_bosses: Dictionary = comp.act1_boss_beaten_heroes.duplicate()
		var prev_bosses2: Dictionary = comp.act2_boss_beaten_heroes.duplicate()

		if main._profile_screen.size.x < 1000:
			errors.append("ProfileSelectScreen collapsed!")
		comp.update_profile(0, "Test Hunter", "hero:shark")
		if str(comp.get_profile(0)["name"]) != "Test Hunter" or str(comp.get_profile(0)["icon"]) != "hero:shark":
			errors.append("Profile rename/icon update failed")
		main._on_profile_selected(0)

		comp.act1_boss_beaten_heroes.clear()
		if comp.is_shark_unlocked():
			errors.append("Shark should start locked")
		comp.record_act1_boss_clear("tiger")
		comp.record_act1_boss_clear("chimp")
		if comp.is_shark_unlocked():
			errors.append("Shark should still be locked at 2/3")
		var just_unlocked: bool = comp.record_act1_boss_clear("eagle")
		if not just_unlocked or not comp.is_shark_unlocked():
			errors.append("Shark failed to unlock on 3rd Act 1 boss clear")
		main._title_screen.refresh_unlocks()
		main._title_screen._select_hero("shark")
		main._on_hero_chosen("shark")
		await process_frame
		if rs.deck.size() != 10 or rs.hp != 84 or not rs.has_relic("serrated_tooth"):
			errors.append("Shark starter run mismatch")

		# Test Save & Quit + Continue Run on active profile
		rs.gold = 222
		main._save_and_quit_to_title()
		if not rs.has_saved_run():
			errors.append("Save & Quit did not write run save file")
		main._on_continue_run()
		if not rs.active or rs.hero_id != "shark" or rs.gold != 222 or rs.deck.size() != 10:
			errors.append("Continue Run failed to restore saved run state")
		rs.delete_saved_run()

		# Test Wolf unlock flow (Act II boss with Tiger, Chimp, Eagle, Shark)
		comp.act2_boss_beaten_heroes.clear()
		if comp.is_wolf_unlocked():
			errors.append("Wolf should start locked")
		comp.record_act2_boss_clear("tiger")
		comp.record_act2_boss_clear("chimp")
		comp.record_act2_boss_clear("eagle")
		if comp.is_wolf_unlocked():
			errors.append("Wolf should still be locked at 3/4")
		var wolf_unlocked: bool = comp.record_act2_boss_clear("shark")
		if not wolf_unlocked or not comp.is_wolf_unlocked():
			errors.append("Wolf failed to unlock on 4th Act II boss clear")
		main._title_screen.refresh_unlocks()
		main._title_screen._select_hero("wolf")
		main._on_hero_chosen("wolf")
		await process_frame
		if rs.deck.size() != 10 or rs.hp != 78 or not rs.has_relic("lunar_fang"):
			errors.append("Wolf starter run mismatch")

		# Restore previous profiles & Compendium save cleanly
		comp.active_profile_idx = prev_profile_idx
		comp.profiles = prev_profiles
		comp.save_profiles_meta()
		comp.seen_cards = prev_cards
		comp.seen_enemies = prev_enemies
		comp.seen_relics = prev_relics
		comp.seen_potions = prev_potions
		comp.act1_boss_beaten_heroes = prev_bosses
		comp.act2_boss_beaten_heroes = prev_bosses2
		comp.save_data()

		# Advance through Act 2 & Act 3
		if not rs.advance_to_next_act() or rs.act_index != 1:
			errors.append("Failed to advance to Act 2")
		if not rs.advance_to_next_act() or rs.act_index != 2:
			errors.append("Failed to advance to Act 3")
		if rs.advance_to_next_act():
			errors.append("Should return false after Act 3 victory")

	if errors.is_empty():
		print("=== ALL VERIFICATION CHECKS PASSED! ===")
		quit(0)
	else:
		for err in errors:
			push_error("VERIFY FAIL: " + err)
		quit(1)
