extends SceneTree

# Run via python3 tools/verify.py to isolate all saves.

func _init() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var errors: Array[String] = []
	root.get_node("AudioManager").muted = true
	var gd = root.get_node("GameData")
	var rs = root.get_node("RunState")
	if not rs._run_save_path().begins_with("res://isolated_saves/"):
		push_error("Run python3 tools/verify.py to isolate profiles.")
		quit(2)
		return

	for id in gd.HEROES:
		var deck: Array = gd.HEROES[id].starter_deck
		var class_count := 3 if id == "anteater" else 2
		if deck.size() != 8 + class_count or deck.count(deck[0]) != 4 or deck.count(deck[4]) != 4 or deck[8] == deck[9]:
			errors.append("Expected four Strikes, four Defends and %d class cards for %s" % [class_count, id])
			continue
		for i in deck.size():
			var card = gd.make_card_instance(deck[i])
			if card.hero != id:
				errors.append("Wrong hero for starter " + deck[i])
			if i < 4 and (card.id != deck[0] or card.cost != 1 or card.damage != 6 or card.get("hits", 1) != 1 or card.upgrade.damage != 9 or card.has("buffs")):
				errors.append("Nonstandard Strike for " + id)
			if i >= 4 and i < 8 and (card.id != deck[4] or card.cost != 1 or card.block != 5 or card.upgrade.block != 8):
				errors.append("Nonstandard Defend for " + id)
	for card in gd.CARDS.values():
		if card.rarity == "starter" and card.hero in gd.HEROES and card.id not in gd.HEROES[card.hero].starter_deck:
			errors.append("Unobtainable former starter " + card.id)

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
		var profiles = root.get_node("Compendium")
		var first := main_scene.instantiate()
		root.add_child(first)
		if first._current_screen != first._profile_screen:
			errors.append("First launch skipped profile selection")
		profiles.update_profile(3, "Returning Hunter", "hero:eagle")
		profiles._load_profiles_meta()
		if profiles.has_selected_profile:
			errors.append("Editing a profile selected it before Play")
		first._profile_screen.profile_selected.emit(3)
		first.free()
		profiles._load_profiles_meta()
		profiles.load_data()
		var main := main_scene.instantiate()
		root.add_child(main)
		if main._current_screen != main._title_screen or profiles.active_profile_idx != 3 or not "Returning Hunter" in main._title_screen._profile_btn.text:
			errors.append("Startup did not restore the last player on the hero screen")
		main._title_screen._profile_btn.pressed.emit()
		if main._current_screen != main._profile_screen:
			errors.append("Profile switch button did not reopen the picker")
		main._profile_screen.profile_selected.emit(0)
		profiles._load_profiles_meta()
		if not profiles.has_selected_profile or profiles.active_profile_idx != 0:
			errors.append("Switching back to the first profile was not remembered")
		await process_frame
		await process_frame
		print("DIAG viewport=", root.get_visible_rect(), " main.size=", main.size, " title.size=", main._title_screen.size, " hud.size=", main._top_hud.size, " map.size=", main._map_screen.size)
		if main.size.x < 1000 or main._map_screen.size.x < 1000:
			errors.append("Root/screen layout collapsed! main.size=" + str(main.size) + " map.size=" + str(main._map_screen.size))

		# Test Tiger run + combat + card play + status effects + potion
		main._on_hero_chosen("tiger")
		await process_frame
		if rs.deck.size() != 10 or rs.hp != 80 or rs.deck.filter(func(c): return c.id == "tiger_boulder_lift").size() != 1:
			errors.append("Tiger starter run mismatch")

		# Start combat vs Savanna Lioness
		main._combat_screen.start_combat(["lioness_scout"], "combat")
		await process_frame
		await process_frame
		var cs = main._combat_screen
		var prig = cs.player_view._rig
		if not prig.visible or not prig.motion or prig.motion._pieces.is_empty():
			errors.append("Missing player animation rig")
		if cs.hand.size() < 5 or cs.enemies.size() != 1:
			errors.append("Combat failed to draw hand or spawn enemy")

		# Apply Vulnerable and play first playable attack/skill
		cs.enemies[0].add_status("vulnerable", 2)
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

		print("   Checking opening Block, Cycling, and the Emperor's second phase...")
		cs.start_combat(["boss_sun_mane"], "boss")
		var warden = cs.enemies[0]
		warden.add_status("artifact", 1)
		cs._apply_debuff(warden, "weak", 1)
		if warden.get_status("weak") != 0:
			errors.append("Artifact failed to block Weak")
		warden.add_status("vulnerable", 2)
		cs._buff_player("strength", 1)
		cs._resolve_card_effects(gd.make_card_instance("tiger_strike"), warden)
		if cs.player_view.block != 0:
			errors.append("Savage Fang should only heal after combat")
		cs._start_player_turn()
		warden.current_intent = {"type":"attack","damage":20}
		if warden.announced_hit(false, true) != 15 or warden.submerged_damage(11) != 8 or warden.submerged_damage(1) != 1:
			errors.append("Submerge should reduce a 20 damage hit to 15")
		_check_balance(main, gd, rs, errors)
		_check_targeted_balance(main, gd, errors)

		# Test Chimpanzee run + Rest Site + Shop + Event + 3-Act transitions
		main._on_hero_chosen("chimp")
		await process_frame
		if rs.deck.size() != 10 or rs.hp != 70 or rs.deck.map(func(c): return c.id).slice(8) != ["thorny_vines", "venom_dart"]:
			errors.append("Chimp starter run mismatch")

		await _check_smith(main, rs, errors)
		main._shop_screen.open_shop()
		main._event_screen.open_random_event()
		main._reward_screen.setup_rewards("boss")
		var room = main._current_screen
		main._top_hud._menu_btn.pressed.emit()
		main._menu._buttons.compendium.pressed.emit()
		if not main._compendium_screen.visible or not main._combat_screen.input_blocked:
			errors.append("Compendium failed to cover the active room")
		var library = main._compendium_screen
		var discovered = profiles.seen_cards.duplicate()
		library._reveal.button_pressed = true
		await process_frame
		if library._grid.get_child_count() != gd.CARDS.size() or not library._grid.get_children().all(func(c): return c.has_signal("card_hovered")):
			errors.append("Show undiscovered cards left hidden entries")
		if profiles.seen_cards != discovered:
			errors.append("Browsing undiscovered cards changed the profile")
		library._reveal.button_pressed = false
		for tab in ["cards", "enemies", "relics", "potions"]:
			main._compendium_screen._current_tab = tab
			main._compendium_screen._refresh()
		await process_frame
		main._compendium_screen.back_pressed.emit()
		if main._current_screen != room or not rs.active:
			errors.append("Compendium changed the active run")

		# Test 5-Profile selection, customization & Shark unlock flow without clobbering real save
		var comp = root.get_node("Compendium")
		var prev_profile_idx: int = comp.active_profile_idx
		var prev_history: Array = comp.history.duplicate()
		var prev_profiles: Array = comp.profiles.duplicate(true)
		var prev_cards: Dictionary = comp.seen_cards.duplicate()
		var prev_enemies: Dictionary = comp.seen_enemies.duplicate()
		var prev_relics: Dictionary = comp.seen_relics.duplicate()
		var prev_potions: Dictionary = comp.seen_potions.duplicate()
		var prev_bosses: Dictionary = comp.act1_boss_beaten_heroes.duplicate()
		var prev_bosses2: Dictionary = comp.act2_boss_beaten_heroes.duplicate()
		var prev_bosses3: Dictionary = comp.act3_boss_beaten_heroes.duplicate()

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

		var wolf = main._combat_screen
		wolf.start_combat(["boss_lion_emperor"], "boss")
		var moon = gd.make_card_instance("moon_scent")
		var trail = gd.make_card_instance("wolf_trail_signs")
		if wolf._wolf_refund(moon) or wolf._wolf_refund(trail):
			errors.append("Starting Pack should not guarantee Energy")
		wolf._resolve_card_effects(gd.make_card_instance("wolf_strike"), wolf.enemies[0])
		if not wolf._wolf_refund(moon) or wolf._wolf_refund(trail):
			errors.append("Moon Scent should reward a previous Attack")
		wolf._resolve_card_effects(gd.make_card_instance("call_the_pack"), null)
		wolf._resolve_card_effects(gd.make_card_instance("pack_overrun"), null)
		if not wolf._wolf_refund(trail) or wolf.player_view.get_status("pack") != 7:
			errors.append("Pack gain or Trail Signs threshold")
		var hp_before = wolf.enemies[0].hp
		wolf._resolve_card_effects(gd.make_card_instance("alpha_command", true), null)
		if hp_before - wolf.enemies[0].hp != 42 or wolf.player_view.get_status("pack") != 7:
			errors.append("Alpha Command should strike twice without consuming Pack")
		for id in ["pack_rush", "alpha_pounce"]:
			var per_wolf := 3 if id == "pack_rush" else 5
			for upgraded in [false, true]:
				var attack = gd.make_card_instance(id, upgraded)
				var base_damage := (10 if upgraded else 7) if id == "pack_rush" else (24 if upgraded else 19)
				var amount := base_damage + 7 * per_wolf
				var text := "+%d damage per Pack." % per_wolf
				if text not in gd.get_card_description(attack) or text not in gd.get_card_description_bbcode(attack):
					errors.append(id + " Pack description")
				if wolf._attack_preview(attack, wolf.enemies[0]) != str(amount):
					errors.append(id + " Pack damage preview")
		for upgraded in [false, true]:
			var howl = gd.make_card_instance("lone_howl", upgraded)
			var hunt = gd.make_card_instance("wolf_gathering_hunt", upgraded)
			if howl.block != (9 if upgraded else 6) or hunt.damage != (20 if upgraded else 15):
				errors.append("Lone Howl Block or Gathering Hunt damage")
		wolf.stop_combat()
		print("   Checking the Anteater unlock, Living Deck, and HP-cost cards...")
		_check_anteater(main, gd, rs, comp, errors)
		print("   Checking the Dog & Cat unlock and partner follow-ups...")
		await _check_duo(main, gd, rs, comp, errors)
		await _check_armadillo(main, gd, rs, comp, errors)

		await _check_interface(main, rs, errors)
		# The boss reward test already advanced to Act 2.
		if not rs.advance_to_next_act() or rs.act_index != 2:
			errors.append("Failed to advance to Act 3")
		for idx in [3, 4]:
			if not rs.advance_to_next_act() or rs.act_index != idx:
				errors.append("Failed to advance to act %d" % (idx + 1))
		if rs.advance_to_next_act():
			errors.append("Should return false after Act 5 victory")
		_check_difficulty(main, rs, gd, errors)
		await _check_rotation(main, rs, gd, errors)
		_check_slash(main, rs, errors)
		_check_slash_progression(main, rs, errors)
		await _check_hero_after_defeat(main, errors)
		await _check_art_update(main, rs, gd, errors)
		await _check_gifts(main, rs, gd, errors)
		await _check_metallicize(main, rs, gd, errors)
		await _check_event_cards(main, rs, gd, errors)

		# Restore previous profiles & Compendium save cleanly
		comp.history = prev_history
		comp.active_profile_idx = prev_profile_idx
		comp.profiles = prev_profiles
		comp.save_profiles_meta()
		comp.seen_cards = prev_cards
		comp.seen_enemies = prev_enemies
		comp.seen_relics = prev_relics
		comp.seen_potions = prev_potions
		comp.act1_boss_beaten_heroes = prev_bosses
		comp.act2_boss_beaten_heroes = prev_bosses2
		comp.act3_boss_beaten_heroes = prev_bosses3
		comp.save_data()

		main.queue_free()
		await process_frame

	root.get_node("AudioManager").stop_score()
	await create_timer(0.35).timeout
	if errors.is_empty():
		print("=== ALL VERIFICATION CHECKS PASSED! ===")
		quit(0)
	else:
		for err in errors:
			push_error("VERIFY FAIL: " + err)
		quit(1)

func _check_balance(main, gd, rs, errors: Array[String]) -> void:
	main._on_hero_chosen("eagle")
	rs.add_relic("acacia_bark")
	var buff_card: Dictionary = gd.make_card_instance("sky_sovereign", true)
	var barrage: Dictionary = gd.make_card_instance("feather_barrage", true)
	var cs = main._combat_screen
	cs.start_combat(["boss_lion_emperor"], "boss")
	var emperor = cs.enemies[0]

	if cs.player_view.block != 8:
		errors.append("Acacia Bark did not grant 8 opening Block")
	cs._start_player_turn()
	if cs.player_view.block != 0:
		errors.append("Acacia Bark Block persisted past the opening turn")

	cs.hand.assign([buff_card, barrage])
	cs.draw_pile.clear()
	for i in 5:
		cs.draw_pile.append(gd.make_card_instance("eagle_defend"))
	cs._play_card(buff_card, null)
	if cs.player_view.get_status("empty_draw") != 3 or cs.hand.size() != 1:
		errors.append("Upgraded Sky Sovereign should wait for the hand to empty")
	cs._play_card(barrage, emperor)
	if cs.hand.size() != 4 or not cs.hand.all(func(c): return c.id == "eagle_defend"):
		errors.append("Sky Sovereign should draw 3 when the hand empties, then Feather Barrage should draw 1")
	cs.hand.assign([gd.make_card_instance("eagle_quill_jab")])
	cs._play_card(cs.hand[0], emperor)
	if not cs.hand.is_empty() or cs.draw_pile.size() != 1:
		errors.append("Sky Sovereign triggered twice in the same turn")

	var reserve: int = emperor.get_reserve_hp()
	var original_intent: Dictionary = emperor.current_intent
	emperor.add_status("poison", 2)
	emperor.receive_damage(emperor.hp + 100, true)
	if reserve <= 0 or emperor.dead or emperor.hp != reserve or rs.stats_bosses_slain != 0:
		errors.append("Lion Emperor was defeated before its second phase")
	if emperor.current_intent != original_intent or emperor.get_status("poison") != 2:
		errors.append("Lion Emperor phase transition changed a telegraphed move or cleared Poison")
	emperor.pick_next_intent()
	if emperor.current_intent.get("label") != "Bloodmoon Rampage":
		errors.append("Lion Emperor did not switch to the Bloodmoon moveset")
	emperor.receive_damage(emperor.hp, true)
	if not emperor.dead or rs.stats_bosses_slain != 1:
		errors.append("Lion Emperor's final defeat did not count exactly one boss")

func _check_targeted_balance(main, gd, errors: Array[String]) -> void:
	var hooks: Dictionary = gd.make_card_instance("bloodied_hooks", true)
	if hooks.get("health_cost") != 3:
		errors.append("Bloodied Hooks did not retain its reduced HP cost when upgraded")

	main._on_hero_chosen("chimp")
	var cs = main._combat_screen
	cs.start_combat(["lioness_scout", "caracal_leaper"], "combat")
	var perch: Dictionary = gd.make_card_instance("bramble_perch")
	var duplicate: Dictionary = perch.duplicate(true)
	cs.hand.assign([perch, duplicate])
	cs._play_card(perch, null)
	cs._play_card(duplicate, null)
	if cs.player_view.climb_dodge_pct != 50:
		errors.append("Two Climb cards should give 50% dodge")
	cs._resolve_card_effects(perch, null, true)
	if cs.player_view.climb_dodge_pct != 50:
		errors.append("Repeating a Climb effect counted as an additional card")
	var first = cs.enemies[0]
	var second = cs.enemies[1]
	var first_hp: int = first.hp
	var second_hp: int = second.hp
	cs._counter_climb_dodge(first)
	cs._counter_climb_dodge(second)
	if first.hp != first_hp - 4 or second.hp != second_hp:
		errors.append("Bramble Perch stacked or countered multiple attackers on the same turn")
	cs._start_player_turn()
	if cs.player_view.climb_dodge_pct != 25 or not cs._turn_hint(perch).ends_with("25%"):
		errors.append("Active Climb must return to 25% dodge next turn")
	cs._resolve_card_effects(perch, null)
	if cs.player_view.climb_dodge_pct != 25 or not cs._turn_hint(perch).ends_with("50%"):
		errors.append("The first Climb each turn should refresh dodge, then preview 50%")
	cs._counter_climb_dodge(second)
	if second.hp != second_hp - 4:
		errors.append("Bramble Perch did not counter again on the next turn")

func _check_anteater(main, gd, rs, comp, errors: Array[String]) -> void:
	var title = main._title_screen
	title._select_hero("anteater")
	if comp.is_hero_unlocked("anteater") or not title._embark_btn.disabled or title._embark_btn.text != "LOCKED (4/5)":
		errors.append("Anteater did not remain locked at four Act II clears")
	comp.record_act1_boss_clear("wolf")
	if comp.is_hero_unlocked("anteater"):
		errors.append("An Act I Wolf clear counted toward Anteater")
	rs.act_index = 1
	main._on_combat_won("boss")
	if not comp.is_hero_unlocked("anteater") or not main._reward_screen._unlock_label.text.contains("MOUNDWARDEN"):
		errors.append("The fifth Act II clear did not unlock and announce Anteater")
	comp.load_data()
	title._select_hero("anteater")
	if title._embark_btn.disabled:
		errors.append("Anteater unlock did not persist in the profile")
	title._embark_btn.pressed.emit()
	if rs.hero_id != "anteater" or rs.deck.map(func(card): return card.id) != gd.HEROES.anteater.starter_deck or rs.hp != 50 or rs.max_hp != 50 or not rs.has_relic("living_deck"):
		errors.append("Anteater could not embark with its starter deck")
		return

	var forage: Dictionary = gd.make_card_instance("grub_hunt")
	var injury: Dictionary = gd.make_card_instance("injury")
	rs.take_damage(10)
	if not rs.deck_hp_preview(injury, 1).contains("+3 Max HP") or not main._event_screen._build_choice_tooltip({"action":"duplicate_card"}).ends_with("Gain 3 Max HP."):
		errors.append("Living Deck previews should show +3 Max HP")
	rs.add_card_to_deck(injury)
	if rs.max_hp != 53 or rs.hp != 43:
		errors.append("Permanent Injury should grant 3 HP and Max HP")
	rs.replace_card_in_deck(rs.deck.size() - 1, forage)
	if rs.max_hp != 53 or rs.hp != 43:
		errors.append("Transform should preserve HP")
	rs.add_card_to_deck(forage)
	if rs.max_hp != 56 or rs.hp != 46:
		errors.append("Duplicate did not grant 3 HP and Max HP")
	rs.remove_card_from_deck(rs.deck.size() - 1)
	if rs.max_hp != 56 or rs.hp != 46:
		errors.append("Removal lost permanent HP")
	main._open_map()
	main._save_and_quit_to_title()
	main._on_continue_run()
	if rs.hero_id != "anteater" or rs.max_hp != 56 or rs.hp != 46 or rs.deck.size() != 12:
		errors.append("Save and Continue changed Anteater deck or HP")
	rs.delete_saved_run()

	var cs = main._combat_screen
	cs.start_combat(["lioness_scout"], "combat")
	var target = cs.enemies[0]
	var rake: Dictionary = gd.make_card_instance("mound_rake")
	var supper: Dictionary = gd.make_card_instance("root_supper")
	var deep_forage: Dictionary = gd.make_card_instance("deep_forage")
	cs.hand.assign([rake, supper, deep_forage])
	cs.player_view.gain_block(8)
	cs._play_card(rake, target)
	if rs.hp != 43 or cs.player_view.block != 8:
		errors.append("Living Deck should let HP costs bypass Block without granting Block")
	cs._play_card(supper, null)
	cs._play_card(deep_forage, null)
	if cs.player_view.get_status("strength") != 0:
		errors.append("Living Deck alone should not grant Strength on healing")
	if rs.hp != 49 or rs.max_hp != 56 or rs.deck.size() != 12:
		errors.append("Forage healing or temporary Exhaust changed permanent deck life")
	cs.player_view.hp = 3
	cs.energy = 3
	cs.hand.append(rake)
	cs._play_card(rake, target)
	if cs.energy != 3 or cs.player_view.hp != 3 or not cs.hand.has(rake):
		errors.append("Anteater paid a lethal HP cost")

	# Exercise full card plays so the attack preview and actual damage must agree.
	cs.start_combat(["boss_lion_emperor", "royal_lion_guard"], "boss")
	target = cs.enemies[0]
	var guard = cs.enemies[1]
	var ids := ["scout_column", "tunnel_rush", "living_bridge", "homeward_hook", "soldier_swarm", "queen_march"]
	var expected := [9, 6, 6, 18, 33, 9]
	var ants := [4, 4, 6, 3, 0, 4]
	for i in ids.size():
		var card: Dictionary = gd.make_card_instance(ids[i])
		if not gd.get_reward_card_pool("anteater").has(ids[i]) or gd.get_reward_card_pool("tiger").has(ids[i]):
			errors.append("Wrong Ants reward pool for " + ids[i])
		if gd.make_card_instance(ids[i], true).damage <= card.damage:
			errors.append("Missing Ants upgrade for " + ids[i])
		cs.hand.assign([card])
		cs.energy = 3
		var before: int = target.hp
		var other: int = guard.hp
		var preview: int = cs._calc_hit_damage(card, target)
		cs._play_card(card, null if card.target == "all_enemies" else target)
		if preview != expected[i] or before - target.hp != preview * card.get("hits", 1):
			errors.append("Ants damage mismatch for " + ids[i])
		if ids[i] == "tunnel_rush" and cs.discard_pile.filter(func(c): return c.id == "tunnel_rush").size() != 2:
			errors.append("Tunnel Ants should discard one extra copy")
		if card.target == "all_enemies" and other - guard.hp != preview:
			errors.append("Ants did not reach all targets")
		if cs.player_view.get_status("ants") != ants[i] or cs.player_view.block != 0:
			errors.append("Recruit and spend once per card, not per hit or target: " + ids[i])
	cs.start_combat(["boss_lion_emperor"], "boss")
	if cs.player_view.get_status("ants") != 3:
		errors.append("Colony did not reset")
	cs.hand.assign([rake, supper])
	cs._play_card(rake, cs.enemies[0])
	var before_return: int = cs.player_view.block
	cs._play_card(supper, null)
	if cs.player_view.block != before_return + supper.block or cs.player_view.get_status("ants") != 3:
		errors.append("A healing Skill should leave the colony alone")
	var defend = gd.make_card_instance("anteater_defend")
	cs.hand.assign([defend])
	cs.energy = 3
	var previous_block: int = cs.player_view.block
	cs._play_card(defend, null)
	if cs.player_view.block != previous_block + defend.block or cs.player_view.get_status("ants") != 3:
		errors.append("Ants should not automatically enhance Skills")
	cs.start_combat(["lioness_scout"], "combat")
	cs.hand.assign([defend])
	cs._play_card(defend, null)
	if cs.player_view.block != defend.block or cs.player_view.get_status("ants") != 3:
		errors.append("Defense before attacking should leave colony unchanged")
	var old_hp: int = cs.player_view.hp
	var old_max: int = rs.max_hp
	cs._finish_victory()
	rs.add_relic("herbal_pouch")
	if rs.hp != old_hp + 12 or rs.max_hp != old_max + 12:
		errors.append("Herbal Pouch must heal once")
	print("   Checking Anteater attacks and reward choices...")
	for rare in [false, true]:
		for n in [2, 3, 5]:
			for roll in 100:
				var offer: Array = rs.get_reward_cards(n, rare)
				var unique := {}
				for c in offer:
					unique[c.id] = true
					if rare and c.rarity != "rare":
						errors.append("Non-rare Anteater boss reward")
						return
				if unique.size() != n or not offer.any(func(c): return c.type == "attack" and c.damage > 0 and not c.has("heal")):
					errors.append("Anteater offer missing an attack or repeated a card")
					return
	for plus in [false, true]:
		for id in ["tongue_snap", "clay_crusher", "dust_wake", "pincer_trap", "twin_talons", "colony_quake"]:
			cs.start_combat(["boss_lion_emperor", "royal_lion_guard"], "boss")
			target = cs.enemies[0]
			guard = cs.enemies[1]
			var card: Dictionary = gd.make_card_instance(id, plus)
			cs._buff_player("ants", 4)
			if id == "twin_talons":
				var meal = gd.make_card_instance("root_supper")
				cs.hand.assign([meal])
				cs._play_card(meal, null)
			var initial: int = target.hp
			var guard_hp: int = guard.hp
			var ant_cost := 3 if id in ["tongue_snap","colony_quake"] else 0
			var expected_hit: int = card.damage + (1 if id == "twin_talons" else 0)
			if cs._calc_hit_damage(card, target) != expected_hit or cs.player_view.get_status("ants") != 7:
				errors.append("Preview should count Ants without spending them for " + id)
			cs.hand.assign([card])
			cs._play_card(card, null if card.target == "all_enemies" else target)
			if cs.player_view.get_status("ants") != 7 - ant_cost:
				errors.append("Only Colony cards should spend 3 Ants once for " + id)
			if initial - target.hp != expected_hit * card.get("hits", 1) or guard_hp - guard.hp != (expected_hit if card.target == "all_enemies" else 0):
				errors.append("Incorrect attack damage for " + id)
			for effect in card.get("debuffs", {}):
				if target.get_status(effect) != card.debuffs[effect]:
					errors.append("Missing attack effect for " + id)

	_check_colony_cards(cs, rs, gd, errors)
	_check_anteater_powers(cs, rs, gd, errors)

func _check_colony_cards(cs, rs, gd, errors: Array[String]) -> void:
	print("   Checking Colony recruitment, upgrades and mandatory costs...")
	if "split_patrol" not in gd.get_reward_card_pool("anteater", "common"):
		errors.append("Split Patrol should remain available as a common reward")
	var ids := ["split_patrol", "fire_line", "jaw_guard", "red_rally", "black_watch"]
	for plus in [false, true]:
		cs.start_combat(["boss_lion_emperor"], "boss")
		var player = cs.player_view
		var enemy = cs.enemies[0]
		if player.get_status("ants") != 3:
			errors.append("Colony carried over to a new combat")
		var counts := [5, 8, 8, 11, 13]
		var expected_damage := [10, 12, 11, 0, 0] if plus else [7, 9, 8, 0, 0]
		var expected_block := [0, 0, 7, 0, 10] if plus else [0, 0, 5, 0, 7]
		for i in ids.size():
			var card: Dictionary = gd.make_card_instance(ids[i], plus)
			if ids[i] not in gd.get_reward_card_pool("anteater", card.rarity) or ids[i] in gd.get_reward_card_pool("tiger"):
				errors.append("Wrong colony reward pool for " + ids[i])
			cs.hand.assign([card])
			cs.energy = 3
			var hp: int = enemy.hp
			var block: int = cs.player_view.block
			if card.type == "attack" and cs._calc_hit_damage(card, enemy) != expected_damage[i]:
				errors.append("Wrong preview for " + ids[i])
			cs._play_card(card, enemy if card.type == "attack" else null)
			if player.get_status("ants") != counts[i]:
				errors.append("Wrong recruitment for " + ids[i])
			if hp - enemy.hp != expected_damage[i] or cs.player_view.block - block != expected_block[i]:
				errors.append("Wrong attack or defense for " + ids[i])
			if ids[i] == "red_rally" and cs.hand.size() != (2 if plus else 1):
				errors.append("Wrong Rally the Nest draw")
		cs._start_player_turn()
		if player.get_status("ants") != 13:
			errors.append("Banked Ants should persist between turns")
		for remaining in [10, 7, 4, 1, 1]:
			var wall = gd.make_card_instance("clay_wall", plus)
			cs.hand.assign([wall])
			cs.energy = 3
			var ready: bool = player.get_status("ants") >= 3
			var gain := 20 if plus else 17
			var before: int = player.block
			if cs._can_play_card(wall) != ready or cs._calc_card_block(wall) != gain:
				errors.append("Clay Wall should require 3 Ants and show its full Block")
			cs._play_card(wall, null)
			if player.block != before + (gain if ready else 0) or player.get_status("ants") != remaining:
				errors.append("Clay Wall should require and spend exactly 3 Ants")
			if not ready and (cs.energy != 3 or cs.hand != [wall]):
				errors.append("Insufficient Ants should leave hand and Energy intact")
		var nursery = gd.make_card_instance("royal_nursery", plus)
		cs.hand.assign([nursery])
		cs._play_card(nursery, null)
		if player.get_status("ants") != (10 if plus else 7) or not cs.exhaust_pile.has(nursery):
			errors.append("Royal Nursery must recruit and Exhaust")
	rs.add_relic("amber_ant")
	cs.start_combat(["boss_lion_emperor"], "boss")
	if cs.player_view.get_status("ants") != 5:
		errors.append("Amber Queen should recruit 2 additional Ants at combat start")

func _check_anteater_powers(cs, rs, gd, errors: Array[String]) -> void:
	for plus in [false, true]:
		rs.hp = rs.max_hp
		cs.start_combat(["boss_lion_emperor"], "boss")
		var player = cs.player_view
		var basket = gd.make_card_instance("anteater_fruit_basket", plus)
		var armor = gd.make_card_instance("earthen_armor", plus)
		var claws = gd.make_card_instance("anteater_crimson_hooks")
		var guard := 5 if plus else 3
		var strength := 2 if plus else 1
		cs.hand.assign([basket, armor, claws])
		cs._play_card(basket, null)
		cs._play_card(armor, null)
		cs._heal_player(2)
		if player.get_status("strength") != 0 or player.block != 0:
			errors.append("Full HP should not trigger Fruit Basket and Powers give no automatic Block")
		cs._play_card(claws, cs.enemies[0])
		if player.block != guard or rs.hp != rs.max_hp - 3:
			errors.append("Earthen Armor must grant Block after an HP payment")
		var second = gd.make_card_instance("anteater_crimson_hooks")
		cs.hand.assign([second])
		cs._play_card(second, cs.enemies[0])
		if player.block != guard * 2 or rs.hp != rs.max_hp - 6:
			errors.append("Earthen Armor must trigger for every payment, even with Block remaining")
		cs._heal_player(1)
		cs._heal_player(1)
		if player.get_status("strength") != strength:
			errors.append("Fruit Basket must trigger on only the first actual heal each turn")
		cs._start_player_turn()
		cs._heal_player(1)
		if player.get_status("strength") != strength * 2:
			errors.append("Fruit Basket should become available next turn")

func _check_armadillo(main, gd, rs, comp, errors: Array[String]) -> void:
	print("   Checking Dustbreaker, Momentum, Plating and Crystal bursts...")
	var title = main._title_screen
	title._select_hero("armadillo")
	if not title._embark_btn.disabled or title._embark_btn.text != "LOCKED (6/7)":
		errors.append("Dustbreaker should require the Dog & Cat clear")
	rs.act_index = 2
	var battle = main._combat_screen
	battle.start_combat(gd.ENCOUNTERS["act3_boss"], "boss")
	var queen = battle.enemies[0]
	queen.receive_damage(queen.hp, true)
	battle._check_combat_end()
	await battle.combat_won
	if not main._reward_screen._unlock_label.text.contains("DUSTBREAKER"):
		errors.append("The seventh Jade Queen clear did not announce Dustbreaker")
	comp.load_data()
	main._return_to_title()
	title._select_hero("armadillo")
	if title._embark_btn.disabled or comp.record_act3_boss_clear("duo") != "":
		errors.append("Dustbreaker unlock did not persist or was awarded twice")
	main._on_hero_chosen("armadillo")
	if rs.hero_id != "armadillo" or rs.hp != 78 or rs.deck.size() != 10 or not rs.has_relic("sunscale"):
		errors.append("Dustbreaker starter deck or relic missing")
		return
	for card in rs.deck:
		for status in ["momentum", "plating", "crystal"]:
			if card.get("buffs", {}).has(status):
				errors.append("Dustbreaker starters should leave build choice to the player")
	var cs = main._combat_screen
	cs.start_combat(["royal_lion_guard", "royal_lion_guard"], "combat")
	var player = cs.player_view
	if player.block != 8 or player.get_status("momentum") != 0 or player.get_status("plating") != 0 or player.get_status("crystal") != 0:
		errors.append("Sunscale should grant only 8 opening Block")
	cs._buff_player("momentum", 3)
	cs._buff_player("plating", 12)
	var roll = gd.make_card_instance("armadillo_burning_arc")
	var slam = gd.make_card_instance("armadillo_shell_slam")
	for enemy in cs.enemies:
		enemy.hp = 120
		enemy.block = 0
		enemy.statuses.clear()
		if cs._attack_preview(roll, enemy) != "9 × 2" or cs._attack_preview(slam, enemy) != "10":
			errors.append("Only Momentum should increase Armadillo attack previews")
	cs._resolve_card_effects(roll, null)
	if player.get_status("momentum") != 3 or cs.enemies.any(func(e): return e.hp != 102):
		errors.append("Momentum should boost every hit without being spent")
	if player.get_status("plating") != 10 or player.block != 8:
		errors.append("Plating should cap at 10 and wait until turn end")
	player.block = 0
	cs._resolve_shell()
	if player.block != 10 or player.get_status("plating") != 9 or player.get_status("momentum") != 2:
		errors.append("End turn shell or Momentum mismatch")
	var motherlode = gd.make_card_instance("armadillo_deep_motherlode")
	cs._buff_player("crystal", 1)
	cs._resolve_card_effects(motherlode, null)
	if player.block != 10 or player.get_status("crystal") != 1 or cs.enemies.any(func(e): return e.hp != 60):
		errors.append("Crystals should burst for 20 then 22 damage")
	cs._resolve_card_effects(gd.make_card_instance("armadillo_earth_heart"), null)
	cs._resolve_card_effects(motherlode, null)
	if player.block != 20 or player.get_status("crystal") != 1 or cs.enemies.any(func(e): return e.hp != 10):
		errors.append("Earth Heart should grant 5 Block on the 24 and 26 damage bursts")
	cs.start_combat(["lioness_scout"], "combat")
	if cs.player_view.get_status("crystal_guard") != 0 or cs.player_view.get_status("crystal") != 0 or cs.player_view.block != 8:
		errors.append("Crystal bonuses carried between encounters or Sunscale did not reset")
	cs.enemies[0].hp = 100
	cs._buff_player("momentum", 4)
	cs._resolve_card_effects(roll, null)
	cs._resolve_card_effects(roll, null)
	if cs.enemies[0].hp != 60 or cs.player_view.get_status("plating") != 0:
		errors.append("Momentum should last for repeated Attacks without adding Plating")
	cs._resolve_card_effects(gd.make_card_instance("armadillo_earth_heart", true), null)
	cs._buff_player("crystal", 3)
	if cs.player_view.block != 16 or cs.enemies[0].hp != 40:
		errors.append("Earth Heart+ should add 8 Block per burst")
	var comet = gd.make_card_instance("armadillo_comet_crash")
	var foe = cs.enemies[0]
	if cs._attack_preview(comet, foe) != "10 × 4" or cs._attack_preview(gd.make_card_instance("armadillo_rockbreaker"), foe) != "9 × 2":
		errors.append("Each Rolling Thunder hit should include current Momentum")
	foe.hp = 100
	cs._resolve_card_effects(comet, foe)
	if foe.hp != 60:
		errors.append("Comet Crash should apply Momentum four times")
	cs.stop_combat()

func _check_duo(main, gd, rs, comp, errors: Array[String]) -> void:
	var title = main._title_screen
	comp.act3_boss_beaten_heroes.clear()
	title._select_hero("duo")
	if not title._embark_btn.disabled or title._embark_btn.text != "LOCKED (0/6)":
		errors.append("Dog & Cat did not start locked without Act III wins")
	for hero in ["tiger", "chimp", "eagle", "shark", "wolf"]:
		comp.record_act3_boss_clear(hero)
	if comp.record_act3_boss_clear("wolf") != "":
		errors.append("A duplicate victory unlocked Dog & Cat")
	title._select_hero("duo")
	if comp.is_hero_unlocked("duo") or title._embark_btn.text != "LOCKED (5/6)":
		errors.append("Dog & Cat unlocked before the Anteater clear")

	main._on_hero_chosen("anteater")
	rs.act_index = 2
	var cs = main._combat_screen
	cs.start_combat(gd.ENCOUNTERS["act3_boss"], "boss")
	var queen = cs.enemies[0]
	queen.receive_damage(queen.hp, true)
	cs._check_combat_end()
	await cs.combat_won
	if not comp.is_hero_unlocked("duo") or not main._reward_screen._unlock_label.text.contains("BRAMBLE & EMBER"):
		errors.append("The sixth Jade Queen clear did not unlock and announce Dog & Cat")
	# Replay an older save paused at the third boss reward before clear tracking existed.
	comp.act3_boss_beaten_heroes.erase("anteater")
	comp.save_data()
	rs.stats_bosses_slain = 3
	main._save_and_quit_to_title()
	main._on_continue_run()
	if not comp.is_hero_unlocked("duo"):
		errors.append("A saved Act III victory did not count on Continue")
	comp.load_data()
	title._select_hero("duo")
	if title._embark_btn.disabled:
		errors.append("Dog & Cat unlock did not persist in the profile")
	title._embark_btn.pressed.emit()
	var prompt = main.find_children("*", "ConfirmationDialog", false, false)
	if prompt.is_empty() or not rs.has_saved_run() or rs.hero_id == "duo":
		errors.append("Embark did not protect the previous save")
		return
	prompt.back().confirmed.emit()
	prompt.back().hide()
	if rs.hero_id != "duo" or rs.hp != 79 or rs.deck.size() != 10 or not rs.has_relic("trail_bond"):
		errors.append("Dog & Cat could not embark with their starter deck")
		return

	cs.start_combat(["lioness_scout"], "combat")
	var enemy = cs.enemies[0]
	var guard: Dictionary = gd.make_card_instance("bramble_guard")
	var crossing: Dictionary = gd.make_card_instance("crossing_paths")
	var pounce: Dictionary = gd.make_card_instance("darting_pounce")
	var shield: Dictionary = gd.make_card_instance("shielding_dash")
	cs.energy = 4
	cs.hand.assign([guard, crossing, pounce, shield])
	if cs._calc_hit_damage(pounce, enemy) != 7:
		errors.append("Cat follow-up triggered without a previous Dog card")
	cs._play_card(guard, null)
	cs._play_card(crossing, null)
	var enemy_hp: int = enemy.hp
	var before_switch: int = cs.hand.size()
	cs._play_card(pounce, enemy)
	if cs.hand.size() != before_switch:
		errors.append("Trail Bond should draw a card on the first switch")
	if enemy.hp != enemy_hp - 13 or cs.player_view.block != 17:
		errors.append("Shared cards broke the relay or Trail Bond failed to grant 5 Block")
	cs._play_card(shield, null)
	if enemy.get_status("scent") != 0:
		errors.append("Trail Bond should not mark on a second switch")
	if cs.player_view.block != 27 or cs.hand.size() != before_switch - 1:
		errors.append("Only the first switch should trigger Trail Bond")

	cs._start_player_turn()
	var step: Dictionary = gd.make_card_instance("rooftop_step")
	cs.hand.assign([step])
	cs.draw_pile.assign([guard])
	cs._play_card(step, null)
	if cs.hand.size() != 1 or not cs.hand.has(guard) or cs.player_view.block != 8:
		errors.append("Partner or once-per-turn relay did not carry over correctly")
	cs.start_combat(["lioness_scout"], "combat")
	if not cs.last_partner.is_empty():
		errors.append("Partner relay persisted into a new fight")

	print("   Checking Scent, Fetch and discard order...")
	cs.start_combat(["royal_lion_guard", "royal_lion_guard"], "combat")
	for e in cs.enemies:
		e.hp = 160
		e.block = 0
		e.statuses.clear()
		e.add_status("scent", 7)
	enemy = cs.enemies[0]
	var flurry = gd.make_card_instance("duo_scarlet_flurry")
	if cs._calc_card_damage(flurry, enemy) != 13 or cs._attack_preview(flurry, enemy) != "13 × 4":
		errors.append("Scent cap or multi-hit preview wrong")
	cs._resolve_card_effects(flurry, enemy)
	if enemy.hp != 108 or enemy.get_status("scent") != 5:
		errors.append("Scent must affect every hit without losing stacks")
	var pursuit = gd.make_card_instance("duo_run_them_down")
	if "4 damage per Scent" not in gd.get_card_description(pursuit) or "4 damage per Scent" not in gd.get_card_description_bbcode(pursuit):
		errors.append("Pursuit descriptions should match the per-hit Scent bonus")
	if cs._attack_preview(pursuit, enemy) != "27 × 2":
		errors.append("Run Them Down should preview Scent on both hits")
	cs._resolve_card_effects(pursuit, null)
	if enemy.hp != 54 or cs.enemies[1].hp != 106 or cs.enemies.any(func(e): return e.get_status("scent") != 5):
		errors.append("Pursuit did not resolve consistently on all targets")
	cs._commit_end_turn()
	await cs._run_enemy_turns()
	if cs.enemies.any(func(e): return e.get_status("scent") != 0):
		errors.append("Scent persisted after the party finished its turn")

	cs.start_combat(["royal_lion_guard"], "combat")
	enemy = cs.enemies[0]
	var leap = gd.make_card_instance("duo_second_spring", true)
	var fetch = gd.make_card_instance("duo_bring_it_back")
	cs.discard_pile.assign([guard])
	cs.hand.assign([fetch])
	cs.energy = 2
	cs._play_card(fetch, null)
	if cs.energy != 1 or cs._fetched_this_turn() or cs.hand.size() != 0:
		errors.append("A failed Fetch granted a benefit")
	cs.discard_pile.assign([pounce, leap, guard])
	if not cs._turn_hint(fetch).contains(gd.get_card_display_name(leap)) or not cs._turn_hint(fetch).contains("+1 Energy"):
		errors.append("Fetch did not preview the upgraded Attack and Energy")
	cs.hand.assign([fetch])
	cs._play_card(fetch, null)
	if cs.energy != 1 or cs.hand.size() != 1 or not is_same(cs.hand[0], leap) or cs.discard_pile.has(leap):
		errors.append("Fetch must move the latest Attack and preserve upgrades")
	if cs._calc_card_damage(leap) != 16 or cs._attack_preview(leap, enemy) != "16":
		errors.append("Missing successful Fetch bonus")
	cs._fetch_attack()
	if cs.energy != 1 or not cs.hand.has(pounce):
		errors.append("Fetch Energy should trigger once per turn")
	cs.discard_pile.assign([leap])
	while cs.hand.size() < 10:
		cs.hand.append(guard)
	cs._fetch_attack()
	if cs.hand.size() != 10 or not cs.discard_pile.has(leap):
		errors.append("Fetch lost a card when the hand was full")
	cs.turn_number += 1
	if cs._attack_preview(leap, enemy) != "10":
		errors.append("Fetch bonus carried to the next turn")
	cs.stop_combat()

func _check_metallicize(main, rs, gd, errors: Array[String]) -> void:
	main._on_hero_chosen("tiger")
	var cs = main._combat_screen
	main._show_screen(cs)
	rs.relics.clear()
	rs.add_relic("iron_bracer")
	cs.start_combat(["lioness_scout"], "combat")
	var player = cs.player_view
	var enemy = cs.enemies[0]
	if player.block != 3:
		errors.append("Iron Bracer should grant Block on the opening turn")
	var card = gd.make_card_instance("blood_frenzy")
	cs.hand.append(card)
	cs._play_card(card, null)
	cs._commit_end_turn()
	if player.get_status("metallicize") != 6 or player.block != 3:
		errors.append("Bloodplate should grant Metallicize without extra Block this turn")
	enemy.current_intent = {"type":"defend_buff", "block":20, "buffs":{"metallicize":4}, "label":"Gorge Armor"}
	await cs._run_enemy_turns()
	if player.block != 6 or enemy.block != 20:
		errors.append("Only Metallicize present at turn start should grant Block")
	rs.add_relic("mangrove_roots")
	cs._commit_end_turn()
	enemy.current_intent = {"type":"defend", "block":5, "label":"Guard"}
	await cs._run_enemy_turns()
	if player.block != 11 or enemy.block != 9:
		errors.append("Metallicize should stack with retained Block and enemy defense")
	cs.stop_combat()

func _check_gifts(main, rs, gd, errors: Array[String]) -> void:
	var screen = main._blessing_screen
	var gifts = load("res://scripts/core/GuardianGifts.gd")
	var seen := {}
	for act in 5:
		main._on_hero_chosen("tiger", 2)
		rs.act_index = act
		rs.rng.seed = 93571 + act
		screen.open_blessing()
		var boss = gd.ENEMIES[gd.ENCOUNTERS[gd.ACTS[act].boss_encounter][0]]
		if act == 0:
			if screen._hdr_label.text != "KAZI" or screen._title_label.text != "the Ancient Tusker" or screen.guardian_for(act).sprite != gd.ART_HERO + "npc_ancient_tusker_hd.png":
				errors.append("Kazi must give the first blessing")
			if boss.id != "boss_sun_mane":
				errors.append("The Sun-Mane Warden must remain the Act I boss")
			var saved = gifts.catalog("Kazi").slice(1, 4)
			saved[2].label = "Old three-turn energy offer"
			screen.open_blessing({"guide":0, "offers":saved})
			if screen.offers != gifts.catalog("Kazi").slice(1, 4):
				errors.append("Saved Splintered Tusk offer should refresh without rerolling")
		else:
			var names := []
			for index in 3:
				var guide = screen.guardian_for(act, index)
				if guide.giver.to_upper() in names or guide.sprite == boss.sprite or not ResourceLoader.exists(guide.sprite):
					errors.append("Invalid blessing giver in act %d" % act)
				names.append(guide.giver.to_upper())
			var title = screen._hdr_label.text
			screen.open_blessing(screen.resume_info())
			if title not in names or screen._hdr_label.text != title or screen.offers.size() != 3:
				errors.append("Blessing giver or three choices lost on resume")
		for index in screen.GUIDES[act].size():
			var giver = screen.guardian_for(act, index).giver
			var ids = gifts.relic_ids("guardian", giver)
			if ids.size() < 4 or gifts.catalog(giver).size() != 8:
				errors.append("Wrong relic pool size for " + giver)
			for id in ids:
				if seen.has(id) or rs.can_offer_relic(id) or rs.can_offer_relic(id, "treasure") or rs.can_offer_relic(id, "shop"):
					errors.append("Exclusive relic offered elsewhere: " + id)
				seen[id] = true
			screen.open_blessing({"guide":index})
			var portrait: Texture2D = screen._npc_rig._tex
			if not portrait or portrait.get_height() < 2 * screen._npc_rig.custom_minimum_size.y:
				errors.append("Undersized blessing portrait at 2×: " + giver)
			var rolled = screen.offers.duplicate(true)
			screen.open_blessing(screen.resume_info())
			if rolled != screen.offers or rolled.size() != 3 or not rolled.all(func(g): return not g.has("relic") or g.relic in ids):
				errors.append("Wrong saved choices for " + giver)
			rs.base_energy = 4
			for i in 20:
				var choices = gifts.roll(giver)
				if choices.size() != 3 or not choices.all(func(g): return choices.count(g) == 1 and g.id not in rs.ENERGY_RELICS) or choices.all(func(g): return g.kind == choices[0].kind):
					errors.append("Invalid capped energy choices for " + giver)
					break
			rs.base_energy = 3
			await process_frame
		var chosen = gifts.catalog(screen.guardian_for(act,screen.guide_index).giver)[0]
		screen._apply_blessing(chosen)
		var second = gifts.catalog(screen.guardian_for(act,screen.guide_index).giver)[1]
		screen._apply_blessing(second)
		if not rs.has_relic(chosen.relic) or rs.has_relic(second.relic):
			errors.append("Expected one opening gift")
		if chosen.relic in gifts.relic_ids("guardian", gd.RELICS[chosen.relic].giver):
			errors.append("Owned gift offered again")
		await process_frame
	if seen.size() != 55 + gifts.BOONS.size() + UITheme.EDIT_ICONS.size() + gifts.Cards.PAIRS.size() * 2 or gd.RELICS.values().any(func(r): return r.rarity == "guardian" and not seen.has(r.id)):
		errors.append("Missing blessing relic")
	print("Checked 13 exclusive blessing pools")
	main._on_hero_chosen("tiger")
	var offered = screen.offers.map(func(g): return g.id)
	main._save_and_quit_to_title()
	main._on_continue_run()
	if screen.offers.map(func(g): return g.id) != offered:
		errors.append("Blessings changed on continue")
	var draft = {"name":"Charge", "draft":"rare", "plus":true, "hurt":6}
	gifts.describe(draft)
	screen._apply_blessing(draft)
	var pending = screen.draft_ids.duplicate()
	main._save_and_quit_to_title()
	main._on_continue_run()
	if rs.hp != rs.max_hp - 6 or screen.draft_ids != pending or not screen.draft_plus:
		errors.append("Paid draft did not survive continue")
	main._on_hero_chosen("eagle")
	var cs = main._combat_screen
	main._show_screen(cs)
	rs.relics.clear()
	for rid in ["oracles_mirror","ancient_footprints","trail_satchel","heron_feather","mangrove_roots","heart_of_the_herd","last_stand","ivory_heart","golden_seed","moonlit_reed"]:
		rs.add_relic(rid)
	cs.start_combat(["lioness_scout"], "elite")
	var player = cs.player_view
	if player.block != 0 or cs.hand.size() != 7 or player.get_status("artifact") != 1:
		errors.append("Opening relics")
	var guard = gd.make_card_instance("tiger_defend")
	cs.hand.append(guard)
	cs._play_card(guard, null)
	if player.block != 2 * cs._calc_card_block(guard) or cs.energy != cs.max_energy - 1:
		errors.append("Mirror should repeat the Skill for free")
	cs._start_player_turn()
	if player.block != 5:
		errors.append("Roots carryover")
	cs._lose_hero_hp(57)
	if player.get_status("strength") != 3 or player.block != 30:
		errors.append("HP-loss triggers")
	var gold = rs.gold
	cs._finish_victory()
	if rs.gold != gold+5 or rs.max_hp != 74 or rs.hp != 22:
		errors.append("Post-victory relics")
	rs.relics.clear()
	for rid in ["amethyst_quill","moon_lantern","river_shell","sands_of_time","burning_hooves","cinder_crown","stampede_horn","emperors_bane","iron_gate","sun_star"]:
		rs.add_relic(rid)
	cs.start_combat(["boss_lion_emperor"], "boss")
	if cs.hand.size() != 5 or player.get_status("strength") != 1 or player.get_status("thorns") != 2:
		errors.append("Boss opening relics")
	var power = gd.make_card_instance("apex_fury")
	cs.hand.append(power)
	cs._play_card(power, null)
	if cs.hand.size() != 6:
		errors.append("Quill did not draw a card")
	cs.hand.clear()
	cs.draw_pile = rs.deck.duplicate(true)
	cs._start_player_turn()
	if player.block != 19 or cs.energy != cs.max_energy + 1:
		errors.append("Turn two relics")
	cs.turn_number = 3
	cs.hand.clear()
	cs.draw_pile = rs.deck.duplicate(true)
	cs._start_player_turn()
	if cs.hand.size() != 7:
		errors.append("Last Watch should grant 2 cards on turn 4")
	var strike = gd.make_card_instance("tiger_strike")
	cs.hand.append(strike)
	cs._play_card(strike, cs.enemies[0])
	if cs.energy != cs.max_energy or cs._guardian_state.get("attacks") != 1:
		errors.append("Stampede Horn energy")
	cs._guardian_state.attacks = 4
	var base = cs._calc_card_damage(strike, cs.enemies[0]) + 6
	if cs._calc_hit_damage(strike, cs.enemies[0]) != base + floori(base * 0.15):
		errors.append("Fifth hit and boss damage")
	rs.delete_saved_run()

	_check_spirit_relics(main, rs, gd, errors)

func _check_spirit_relics(main, rs, gd, errors: Array[String]) -> void:
	main._on_hero_chosen("tiger")
	var cs = main._combat_screen
	main._show_screen(cs)
	var shop = main._shop_screen._relic_pool()
	rs.relics.clear()
	# The treasure picker displays 104 logical pixels per icon, doubled on Retina.
	for id in gd.RELICS:
		var art := UITheme.icon("relics", id)
		if not art:
			errors.append("Missing relic art: " + id)
			continue
		if gd.RELICS[id].rarity in ["starter", "common", "uncommon", "rare"] and mini(art.get_width(), art.get_height()) < 208:
			errors.append("Low resolution relic art: " + id)
	for id in UITheme.SPIRIT_RELICS:
		if (id in shop) != (gd.RELICS[id].rarity != "guardian"):
			errors.append("Relic shop pool: " + id)
		rs.add_relic(id)
	rs.take_damage(10)
	cs.start_combat(["boss_lion_emperor"], "boss")
	var player = cs.player_view
	var enemy = cs.enemies[0]
	if player.block != 4 or player.get_status("thorns") != 2 or player.get_status("dexterity") != 1 or cs.energy != 6 or cs.hand.size() != 6:
		errors.append("Spirit opening bonuses")
	for turn in range(2, 7):
		cs.hand.clear()
		cs.draw_pile = rs.deck.duplicate(true)
		cs._start_player_turn()
		if turn == 2 and (enemy.get_status("vulnerable") != 2 or player.get_status("metallicize") != 2 or player.get_status("thorns") != 3 or player.block != 5 or rs.hp != 72 or cs.hand.size() != 6 or cs.energy != 5):
			errors.append("Spirit turn 2 bonuses")
		if turn == 3 and (enemy.get_status("weak") != 2 or player.block != 17 or rs.hp != 76 or cs.hand.size() != 7 or cs.energy != 5):
			errors.append("Spirit turn 3 bonuses")
	if player.get_status("strength") != 7 or cs.energy != 4 or cs.hand.size() != 7:
		errors.append("Repeating spirit bonuses")
	cs.start_combat(["lioness_scout"], "combat")
	if cs.energy != 4:
		errors.append("Horizon Lens fired outside a boss battle")
	cs.hand.clear()
	cs.draw_pile = rs.deck.duplicate(true)
	cs.energy = 10
	for id in ["tiger_defend", "tiger_defend", "apex_fury", "tiger_strike", "tiger_strike"]:
		var card = gd.make_card_instance(id)
		cs.hand.append(card)
		cs._play_card(card, cs.enemies[0] if card.type == "attack" else null)
	if player.block != 43 or player.get_status("dexterity") != 3 or cs.hand.size() != 7 or cs.energy != 9 or cs.enemies[0].get_status("poison") != 2:
		errors.append("Card-triggered relics: %s" % [[player.block, cs.hand.size(), cs.energy]])
	cs.stop_combat()

func _check_art_update(main, rs, gd, errors: Array[String]) -> void:
	main._on_hero_chosen("eagle")
	var shop = main._shop_screen
	main._show_screen(shop)
	rs.gold = 1000
	shop.open_shop()
	var before_browse = shop.resume_info()
	if shop._machine.visible or shop._scene.heroes.size() != 1:
		errors.append("Wrong shop entrance or hero count")
	shop._scene.keeper.pressed.emit()
	if not shop._machine.visible or not shop.back_from_stock():
		errors.append("Shopkeeper interaction failed")
	shop._browse_btn.pressed.emit()
	if shop.resume_info() != before_browse:
		errors.append("Reopening stock changed the offers")
	await process_frame
	var count := 0
	for entry in shop._price_entries:
		if entry.get("category") != "potions":
			continue
		count += 1
		if not entry.amount.is_visible_in_tree() or entry.amount.text != str(entry.price):
			errors.append("Potion price missing or incorrect")
		var gold = rs.gold
		entry.btn.pressed.emit()
		if rs.gold != gold or entry.sold:
			errors.append("Vending selection charged before pulling the lever")
		shop._lever.pressed.emit()
		shop._drop.custom_step(1.0)
		if rs.gold != gold - entry.price or not entry.sold or entry.btn.is_visible_in_tree():
			errors.append("Potion charge or sold state incorrect")
	if count != 2:
		errors.append("Expected both potion prices")
	for category in ["cards", "relics"]:
		for entry in shop._price_entries:
			if entry.category != category:
				continue
			entry.btn.pressed.emit()
			shop._lever.pressed.emit()
			shop._drop.custom_step(1.0)
			if not entry.sold or entry.btn.is_visible_in_tree() or shop._delivery.visible:
				errors.append("Purchased offer still visible for " + category)
			if category == "cards" and entry.widget.is_visible_in_tree():
				errors.append("Sold card art still on shelf")
			break
	if shop._pickups.get_child_count() != 4:
		errors.append("Tray missing vending purchases")
	shop._back_btn.pressed.emit()
	if shop._machine.visible:
		errors.append("Back did not return to the claw")
	var owned = rs.relics.duplicate()
	rs.gold = 199
	shop._play_claw()
	if rs.gold != 199 or rs.relics != owned:
		errors.append("Relic claw accepted too little gold")
	rs.gold = 400
	shop._play_claw()
	shop._play_claw()
	if rs.gold != 200 or rs.relics.size() != owned.size()+1 or owned.has(rs.relics.back()):
		errors.append("Relic claw double charged or awarded a duplicate")
	var snapshot = main._capture_resume_info()
	rs.save_run(snapshot)
	shop.open_shop(rs.load_saved_run())
	if rs.gold != 200 or rs.relics.size() != owned.size()+1 or shop._busy:
		errors.append("Saving during a claw pull lost the prize")
	if shop._pickups.get_child_count() != 5 or shop._collected.back().id != rs.relics.back():
		errors.append("Missing claw prize in resumed collection")
	for i in snapshot.stock.size():
		var offer = snapshot.stock[i]
		var restored = shop._price_entries[i]
		if restored.slot.visible == offer.sold:
			errors.append("Wrong shelf visibility after reload")
		if restored.id != offer.id or restored.sold != offer.sold or restored.price != offer.price:
			errors.append("Shop changed on reload")
	shop._play_claw()
	shop._claw.motion.custom_step(3.0)
	shop._drop.custom_step(1.0)
	if shop._pickups.get_child_count() != 6:
		errors.append("Claw did not deliver to the shared tray")
	if rs.gold != 0 or shop._busy or rs.relics.size() != owned.size()+2:
		errors.append("Second claw pull did not complete")
	rs.relics.assign(gd.RELICS.keys())
	rs.gold = 200
	shop._play_claw()
	if rs.gold != 200:
		errors.append("Empty claw machine spent gold")
	main._on_hero_chosen("eagle")
	var cs = main._combat_screen
	main._show_screen(cs)
	cs.start_combat(["boss_lion_emperor"], "boss")
	var hero = cs.player_view
	hero.add_status("soar", 7)
	cs._resolve_soar()
	if hero.block != 5 or hero.get_status("soar") != 7:
		errors.append("Soar should grant up to 5 Block and persist on odd turns")
	cs.turn_number = 2
	cs._resolve_soar()
	if hero.block != 10 or hero.get_status("soar") != 7:
		errors.append("Soar should persist on even turns")
	cs._resolve_card_effects(gd.make_card_instance("eagle_quill_jab"), cs.enemies[0])
	var gale = gd.make_card_instance("eagle_quill_vortex")
	if hero.get_status("soar") != 6 or cs._soar_cost(gale) != 1:
		errors.append("Free and paid attacks should both spend one Soar")
	cs._resolve_card_effects(gale, null)
	if hero.get_status("soar") != 5 or cs._soar_cost(gale) != 1:
		errors.append("First regular attack should spend one Soar")
	cs._resolve_card_effects(gale, null)
	if hero.block != 14 or hero.get_status("soar") != 4:
		errors.append("Second area Attack should spend one Soar and not trigger Storm Plume")
	cs._resolve_card_effects(gd.make_card_instance("feather_barrage"), cs.enemies[0])
	if hero.get_status("soar") != 3:
		errors.append("Multi-hit attacks must spend only one Soar")
	var dive = gd.make_card_instance("dive_bomb")
	if cs._soar_cost(dive) != 3 or cs._calc_hit_damage(dive, null) != 12 + 6 * 3:
		errors.append("Dive Bomb should use every stack for its full bonus")
	cs._resolve_card_effects(dive, cs.enemies[0])
	if hero.get_status("soar") != 0:
		errors.append("Dives must spend all remaining Soar")
	cs._start_player_turn()
	var ridge = gd.make_card_instance("eagle_ridge_flight")
	cs._resolve_card_effects(ridge, cs.enemies[0])
	if hero.get_status("soar") != 1 or cs._soar_cost(ridge) != 1:
		errors.append("Ridge Flight must grant its Soar after attacking")
	cs._resolve_card_effects(ridge, cs.enemies[0])
	cs._resolve_card_effects(ridge, cs.enemies[0])
	if hero.get_status("soar") != 1 or cs._turn_hint(gale) != "Spends 1 Soar.":
		errors.append("Ridge Flight should spend one existing stack before adding a stack")
	cs._resolve_card_effects(gd.make_card_instance("eagle_solar_wheel"), null)
	if hero.get_status("soar") != 0:
		errors.append("Solar Wheel should spend all remaining Soar")
	cs.enemies[0].receive_damage(9999, true)
	if cs.enemies[0]._rig._tex != load("res://assets/art/enemies/bloodmoon_ascendant.png"):
		errors.append("Bloodmoon appearance missing")
	main._on_hero_chosen("shark")
	main._show_screen(cs)
	for enemy_id in ["boss_ash_marshal", "ember_sentinel"]:
		for other_id in gd.ENEMIES:
			if other_id != enemy_id and gd.ENEMIES[enemy_id].sprite == gd.ENEMIES[other_id].sprite:
				errors.append("Shared enemy art for " + enemy_id + " and " + other_id)
	cs.start_combat(["boss_ash_marshal"], "boss")
	if cs.enemies[0].display_name != "The Ivory Colossus":
		errors.append("Act IV boss")
	var bite = gd.make_card_instance("serrated_bite")
	if cs._calc_hit_damage(bite,cs.enemies[0]) != 14:
		errors.append("Serrated Tooth first bite")
	cs._resolve_card_effects(bite,cs.enemies[0])
	if cs._calc_hit_damage(bite,cs.enemies[0]) != 9:
		errors.append("Serrated Tooth triggered again")
	rs.delete_saved_run()

func _check_hero_after_defeat(main, errors: Array[String]) -> void:
	var cs = main._combat_screen
	main._return_to_title()
	main._on_hero_chosen("tiger")
	main._show_screen(cs)
	cs.start_combat(["lioness_scout"], "combat")
	cs.player_view.receive_damage(999, true)
	await create_timer(0.7).timeout
	# Timers run before the final tween callback in the same frame.
	await process_frame
	if cs.player_view.visible:
		errors.append("Defeated hero did not finish fading out")
	main._return_to_title()
	main._on_hero_chosen("eagle")
	main._show_screen(cs)
	cs.start_combat(["lioness_scout"], "combat")
	await process_frame
	if not cs.player_view.is_visible_in_tree() or cs.player_view._rig._tex == null or cs.player_view.fighter_id != "eagle":
		errors.append("Eagle was invisible after a previous defeat")

func _check_rotation(main, rs, gd, errors: Array[String]) -> void:
	var sprites := {}
	for enemy in gd.ENEMIES.values():
		if sprites.has(enemy.sprite):
			errors.append("Shared enemy sprite: " + enemy.id)
		sprites[enemy.sprite] = true
	rs.start_new_run("tiger")
	for act in gd.ACTS.size():
		rs.act_index = act
		for kind in ["normal", "elite"]:
			var pool = gd.ENCOUNTERS["act%d_%s" % [act+1,kind]]
			var seen := []
			for i in pool.size():
				var group = rs.next_encounter(kind)
				if seen.has(group) or not pool.has(group):
					errors.append("Repeated or unknown encounter in act " + str(act+1))
				for id in group:
					if not gd.ENEMIES.has(id):
						errors.append("Unknown enemy " + id)
				seen.append(group)
				if i == 0 and act == 0:
					rs.save_run({"screen":"map"})
					rs.encounter_history.clear()
					rs.load_saved_run()
					if rs.encounter_history.is_empty():
						errors.append("Encounter rotation lost on save")
			if rs.next_encounter(kind) == seen.back():
				errors.append("Back-to-back encounter at reshuffle")
	var screen = main._event_screen
	var illustrations := {}
	for event in gd.EVENTS:
		var art = event.get("art")
		if not art is AtlasTexture or not art.atlas or not art.atlas.resource_path.begins_with("res://assets/art/events/"):
			errors.append("Missing dedicated event illustration for " + event.id)
			continue
		var key := str(art.atlas.resource_path, art.region)
		if key in illustrations or not Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region):
			errors.append("Repeated or invalid event illustration for " + event.id)
		illustrations[key] = true
	main._return_to_title()
	main._on_hero_chosen("tiger")
	rs.rng.seed = 2823
	var outcomes := {"event":0, "treasure":0, "combat":0}
	for i in 10000:
		outcomes[rs.next_mystery_kind()] += 1
	if outcomes.treasure != 2000 or abs(outcomes.combat - 1500) > 150:
		errors.append("Unexpected mystery distribution " + str(outcomes))
	print("Mystery rooms over 10000 visits ", outcomes)
	if gd.RELICS.hushbell.rarity != "common" or not rs.can_offer_relic("hushbell"):
		errors.append("Hushbell missing from common rewards")
	# Replay a known fight roll through the actual map selection path.
	rs.mystery_chests.assign([false])
	var roll: int = rs.rng.state
	while rs.rng.randi_range(1, 16) not in [1, 5, 9]:
		roll = rs.rng.state
	rs.rng.state = roll
	main._on_map_node_selected({"type":"event"})
	await process_frame
	var fight = main._capture_resume_info()
	if fight.screen != "combat" or fight.kind != "combat" or fight.enemies.is_empty() or not rs.mystery_chests.is_empty() or not rs.event_history.is_empty():
		errors.append("Surprise battle did not start a normal fight")
	for shared in [false, true]:
		main._return_to_title()
		main._on_hero_chosen("tiger")
		main._show_screen(screen)
		rs.cub_den_seen = true
		rs.add_relic("hushbell")
		var count: int = screen.COOP_EVENTS.size() if shared else gd.EVENTS.size() - 1 - gd.SLASH_LESSONS.size()
		var seen := {}
		var chests := 0
		var lessons := {}
		for i in 50:
			var kind: String = rs.next_mystery_kind()
			if kind == "combat":
				errors.append("Hushbell allowed a surprise fight")
				return
			main._enter_room(kind, screen.pick_coop_event() if shared and kind == "event" else "")
			await process_frame
			var id: String = screen._last_event_id if kind == "event" else ""
			if id.is_empty():
				chests += 1
				if main._current_screen != main._reward_screen or main._reward_screen.offer.kind != "treasure":
					errors.append("Mystery chest did not open")
			elif id in gd.SLASH_LESSONS:
				if shared or id in lessons:
					errors.append("Unexpected lesson " + id)
				lessons[id] = true
			else:
				if seen.size() == count:
					seen.clear()
				if id in seen or id == "orphaned_lion_cub" or screen._event_art.texture == null:
					errors.append("Unexpected mystery: " + id)
				seen[id] = true
				if seen.size() == 5:
					var slots = rs.mystery_chests.duplicate()
					rs.save_run(screen.resume_info())
					rs.event_history.clear()
					rs.mystery_chests.clear()
					screen.open_random_event(rs.load_saved_run())
					if rs.event_history.size() < 5 or screen._last_event_id != id or rs.mystery_chests != slots:
						errors.append("Event rotation lost on resume")
				if not shared and seen.size() == count:
					rs.recruit_cub(30)
			if i % 5 == 4:
				if chests != 1:
					errors.append("Expected exactly one chest per five mysteries")
				chests = 0
		if not shared and lessons.size() != gd.SLASH_LESSONS.size():
			errors.append("Missing Slash lessons at end of rotation")
	print("Solo and shared mysteries cycle with one chest per five visits")
	main._return_to_title()
	main._on_hero_chosen("tiger")
	main._show_screen(screen)
	if not rs.event_history.is_empty():
		errors.append("Event history carried into a new run")
	rs.potions.clear()
	screen.open_random_event({"id":"reed_ferry"})
	await process_frame
	if not screen._choices_box.get_child(0).disabled:
		errors.append("Allowed a sale without a potion")
	rs.add_potion("healing_brew")
	var gold: int = rs.gold
	var price: int = rs.card_remove_cost
	for id in ["reed_ferry", "buried_toll", "night_watch", "thorn_school"]:
		screen.open_random_event({"id":id})
		await process_frame
		screen._choices_box.get_child(0).pressed.emit()
	if not rs.potions.is_empty() or rs.gold != gold + 65 + mini(84, 20 + 8 * rs.relics.size()) or rs.card_remove_cost != price - 35:
		errors.append("New mystery event costs or rewards incorrect")
	if rs.deck.filter(func(card): return card.get("upgraded", false)).size() != 2:
		errors.append("Thorn School should upgrade two distinct cards")
	rs.delete_saved_run()
	main._return_to_title()

func _check_slash_progression(main, rs, errors: Array[String]) -> void:
	var gd = root.get_node("GameData")
	var shop = main._shop_screen
	var events = main._event_screen
	var cs = main._combat_screen
	var rewards = main._reward_screen
	main._return_to_title()
	main._on_hero_chosen("tiger")
	rs.rng.seed = 914
	if not rs.slash_training.is_empty() or rs.train_slash("slash_steps"):
		errors.append("Slash training available before recruitment")
	for id in gd.SLASH_CARDS:
		if id in gd.get_reward_card_pool(rs.hero_id) or not gd.make_card_instance(id, true).upgraded:
			errors.append("Unexpected draft or upgrade for " + id)
	for phase in ["absent", "awake", "fallen"]:
		if phase == "awake":
			rs.recruit_cub(30)
		elif phase == "fallen":
			rs.cub_hp = 0
		var active: bool = phase == "awake"
		var lessons := {}
		for i in 150:
			var event = events._pick_event()
			if event.id in gd.SLASH_LESSONS:
				lessons[event.id] = true
		if lessons.size() != (3 if active else 0):
			errors.append("Unexpected lessons while " + phase)
		var stock = shop._new_stock()
		var cards = stock.filter(func(item): return item.id in gd.SLASH_CARDS)
		var relics = stock.filter(func(item): return item.id in gd.SLASH_RELICS)
		if cards.size() != int(active) or relics.size() != int(active):
			errors.append("Unexpected shop while %s: %s" % [phase, stock])
		for id in gd.SLASH_RELICS:
			if rs.can_offer_relic(id) or rs.can_offer_relic(id, "treasure") != active or (id in shop._relic_pool()) != active:
				errors.append("Wrong source for " + id)
		if not active:
			continue
		var found := false
		for i in 15:
			rewards.setup_rewards("treasure")
			if rewards.offer.choices.any(func(rid): return rid in gd.SLASH_RELICS):
				found = true
				break
		if not found:
			errors.append("No Slash chest reward")
		rewards.setup_rewards("elite")
		if rewards.offer.relic in gd.SLASH_RELICS:
			errors.append("Slash relic in elite rewards")
	if rs.train_slash("slash_steps") or not rs.revive_cub():
		errors.append("Fallen Slash training or revival failed")
	main._show_screen(events)
	for id in gd.SLASH_LESSONS:
		events.open_random_event({"id":id})
		var ev = gd.EVENTS.filter(func(e): return e.id == id).front()
		events._resolve_choice(ev.choices[0])
		if id not in rs.slash_training or rs.train_slash(id):
			errors.append("Expected exactly one lesson for " + id)
	rs.save_run(events.resume_info())
	rs.slash_training.clear()
	rs.load_saved_run()
	if rs.slash_training.size() != 3 or rs.cub_max_hp != 42 or rs.cub_hp != 27:
		errors.append("Lost Slash progress on reload")
	for i in 100:
		if events._pick_event().id in gd.SLASH_LESSONS:
			errors.append("Repeated completed training")
			break
	for id in gd.SLASH_RELICS:
		rs.add_relic(id)
	if rs.slash_relic_offer("shop") != "" or rs.slash_relic_offer("treasure") != "":
		errors.append("Already owned Slash relic offered again")
	main._show_screen(cs)
	cs.start_combat(["lioness_scout"], "combat")
	if rs.cub_hp != 30 or cs.player_view.block != 4 or cs.player_view.get_status("strength") != 1 or cs.hand.size() != 6:
		errors.append("Incorrect Slash opening bonuses")
	var pounce = gd.make_card_instance("slash_pounce")
	var guard = gd.make_card_instance("slash_guard")
	if cs._calc_card_damage(pounce) != 13 or cs._calc_card_block(guard) != 12:
		errors.append("Missing Slash card bonuses")
	cs._resolve_card_effects(gd.make_card_instance("slash_nap"), null)
	if rs.cub_hp != 40:
		errors.append("Slash did not heal from Firefly Nap")
	cs._receive_party_damage(51)
	if rs.cub_hp != 0 or cs._calc_card_damage(pounce) != 8 or cs._calc_card_block(guard) != 6:
		errors.append("Slash card bonuses still active after falling")
	rs.delete_saved_run()
	print("Slash shop, chest, lessons, saves and combat checked")

func _check_slash(main, rs, errors: Array[String]) -> void:
	main._on_hero_chosen("tiger")
	var cs = main._combat_screen
	var events = main._event_screen
	var dens := 0
	rs.rng.seed = 88757
	events._last_event_id = ""
	for i in 30000:
		var event = events._pick_event()
		if event.id == "orphaned_lion_cub":
			dens += 1
	print("Slash dens per 30,000 solo events: ", dens)
	if dens < 420 or dens > 740:
		errors.append("Unexpected den frequency")
	events.open_random_event({"id": "orphaned_lion_cub"})
	rs.save_run({"screen": "map"})
	rs.cub_den_seen = false
	rs.load_saved_run()
	if not rs.cub_den_seen:
		errors.append("Forgot the den visit without recruiting Slash")
	events._last_event_id = ""
	for i in 1000:
		if events._pick_event().id == "orphaned_lion_cub":
			errors.append("Den offered twice without recruiting Slash")
			break
	main._show_screen(cs)
	cs.start_combat(["lion_cub_30"], "elite", 30)
	main._save_and_quit_to_title()
	main._on_continue_run()
	if cs._cub_reward_hp != 30:
		errors.append("Continuing a den fight lost its recruitment reward")
	rs.recruit_cub(30)
	cs.start_combat(["lioness_scout"], "combat")
	var hp = rs.hp
	cs.player_view.block = 8
	cs._receive_party_damage(6)
	if rs.cub_hp != 30 or cs.player_view.block != 2:
		errors.append("Block should protect Slash")
	cs._receive_party_damage(11)
	if rs.cub_hp != 21 or rs.hp != hp or rs.report.blocked != 8:
		errors.append("Slash should take only unblocked damage")
	cs._start_player_turn()
	if rs.cub_hp != 22:
		errors.append("Slash should recover 1 HP")
	cs._receive_party_damage(25)
	if rs.hp != hp - 3 or rs.cub_hp != 0 or not cs._cub_view.visible or not cs._cub_view.dead:
		errors.append("Fallen cub or spillover damage incorrect")
	cs._start_player_turn()
	main._save_and_quit_to_title()
	main._on_continue_run()
	if rs.cub_hp != 0 or not cs._cub_view.dead or not cs._cub_view.visible or cs._cub_view._rig.is_processing():
		errors.append("Fallen Slash did not stay visible and still after continuing")
	cs._receive_party_damage(2)
	if rs.hp != hp - 5 or not rs.revive_cub() or rs.cub_hp != 15:
		errors.append("Fallen cub intercepted damage or camp revival failed")
	cs.start_combat(["lioness_scout"], "combat")
	if cs._cub_view.dead or cs._cub_view.hp != 16:
		errors.append("Expected 15 HP from revival and 1 HP from the first turn")
	for i in 1000:
		if events._pick_event().id == "orphaned_lion_cub":
			errors.append("Den offered after recruiting Slash")
			break
	rs.delete_saved_run()

	main._return_to_title()
	main._on_hero_chosen("tiger")
	if rs.cub_den_seen:
		errors.append("Den visit carried into a new run")
	events._resolve_choice({"action": "fight_cub_60_curse"})
	if cs._cub_reward_hp != 45 or rs.deck.back().id != "injury":
		errors.append("Fierce challenge must grant Injury and offer 45 HP Slash")
	rs.recruit_cub(cs._cub_reward_hp)
	rs.cub_hp = 0
	if not rs.revive_cub() or rs.cub_hp != 23 or rs.revive_cub():
		errors.append("Fierce Slash should revive once at 23 HP")
	rs.delete_saved_run()

func _check_difficulty(main, rs, gd, errors: Array[String]) -> void:
	print("   Checking difficulty selection, rewards, card changes and legacy saves...")
	var title = main._title_screen
	var cs = main._combat_screen
	for level in rs.LEVELS.size():
		main._return_to_title()
		title._level_choices[level].pressed.emit()
		main._on_hero_chosen("eagle")
		if rs.difficulty != level:
			errors.append("Selected difficulty lost on embark")
		if level == 0:
			# Check the middle-act ramp and the smaller bonus in the final act.
			for act in 5:
				rs.act_index = act
				var boss_id = gd.ENCOUNTERS["act%d_boss" % (act + 1)][0]
				var scaled = rs.encounter_data(boss_id)
				if scaled.hp_min != [155, 247, 390, 574, 491][act]:
					errors.append("Wrong Explorer boss HP in act %d" % (act + 1))
				var first_attack = scaled.moves.filter(func(move): return move.has("damage")).front()
				if first_attack.damage != [14, 19, 20, 28, 26][act]:
					errors.append("Wrong Explorer boss damage in act %d" % (act + 1))
				# The guard's 100 base HP makes field scaling easy to check across acts.
				var guard = rs.encounter_data("royal_lion_guard")
				if guard.hp_min != [100, 102, 117, 123, 114][act] or guard.moves[1].damage != [18, 18, 21, 22, 21][act]:
					errors.append("Wrong Explorer field stats in act %d" % (act + 1))
		rs.act_index = 4
		var boss = rs.encounter_data("boss_lion_emperor")
		if boss.second_phase.hp != [254, 303, 369][level] or boss.moves[0].damage != [26, 31, 35][level]:
			errors.append("Wrong Emperor stats for " + rs.LEVELS[level])
		if gd.ENEMIES.boss_lion_emperor.second_phase.hp != 205:
			errors.append("Campaign scaling mutated base enemies")
		cs.start_combat(["boss_lion_emperor"], "boss")
		cs.player_view.add_status("soar", 3)
		if cs._calc_card_damage(gd.CARDS.eagle_quill_jab) != 10 or cs._calc_card_damage({"damage": 4}) != 10:
			errors.append("Quill Jab should get the normal Soar bonus")
		cs.stop_combat()
		rs.add_relic("cursed_fang")
		if rs.base_energy != 4 or rs.energy_capped() != (level > 0):
			errors.append("Splintered Tusk should grant recurring Energy and respect the cap")
		var before_tusk = rs.hp
		cs.start_combat(["boss_lion_emperor"], "boss")
		for turn in range(1, 6):
			if turn > 1: cs._start_player_turn()
			if cs.energy != 4 or cs.max_energy != 4:
				errors.append("Incorrect Splintered Tusk energy on turn %d" % turn)
			if rs.hp != before_tusk - 9 or cs.player_view.hp != rs.hp:
				errors.append("Splintered Tusk should cost 9 HP just once per fight")
		cs.stop_combat()
		for kind in ["combat", "elite", "boss"]:
			main._reward_screen.setup_rewards(kind)
			if main._reward_screen.offer.cards.size() != 3 or main._reward_screen._cards_row.get_child_count() != 3:
				errors.append("Expected normal card choices with Splintered Tusk for " + kind)
		var old_tusk_save = rs.snapshot({"screen":"map"})
		old_tusk_save.erase("save_version")
		rs.write_snapshot(old_tusk_save)
		if rs.load_saved_run().is_empty() or rs.base_energy != 4:
			errors.append("Original Tusk saves should keep their existing bonus")
		old_tusk_save.save_version = 2
		old_tusk_save.base_energy = 3
		rs.write_snapshot(old_tusk_save)
		if rs.load_saved_run().is_empty() or rs.base_energy != 4:
			errors.append("Three-turn Tusk saves should regain recurring energy")
		rs.add_relic("obsidian_crown")
		var offered = load("res://scripts/core/GuardianGifts.gd").roll("Zuri").map(func(g): return g.id)
		if offered.size() != 3 or (level and offered.any(func(id): return id in rs.ENERGY_RELICS)):
			errors.append("Invalid opening energy relics")
		var expected_energy := 5 if level == 0 else 4
		if rs.base_energy != expected_energy:
			errors.append("Incorrect recurring energy with Tusk and Crown")
		rs.save_run({"screen":"map"})
		rs.difficulty = (level + 1) % rs.LEVELS.size()
		if rs.get_saved_run_info().difficulty != level or rs.load_saved_run().is_empty() or rs.difficulty != level:
			errors.append("Difficulty was lost on reload")
		if rs.base_energy != expected_energy:
			errors.append("Tusk migration applied again after saving")
	if gd.CARDS.anteater_beetle_feast.damage != 4 or gd.make_card_instance("anteater_beetle_feast", true).damage != 6 or gd.make_card_instance("darting_pounce", true).relay_damage != 8:
		errors.append("Adjusted card stats changed")
	if rs._run_save_path().begins_with("res://isolated_saves/"):
		var path = rs._run_save_path()
		var legacy = JSON.parse_string(FileAccess.get_file_as_string(path))
		for old_id in [0, 1, 2, 3]:
			legacy.difficulty = old_id
			var old_file = FileAccess.open(path, FileAccess.WRITE)
			old_file.store_string(JSON.stringify(legacy))
			old_file.close()
			var expected = [0, 0, 1, 2][old_id]
			if rs.get_saved_run_info().difficulty != expected or rs.load_saved_run().is_empty() or rs.difficulty != expected:
				errors.append("Wrong migration for difficulty %d" % old_id)
		legacy.erase("difficulty")
		var file = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(legacy))
		file.close()
		if rs.load_saved_run().is_empty() or rs.difficulty != 0:
			errors.append("Old saves should load on Explorer")
	rs.start_new_run("tiger", 1)
	rs.add_relic("cursed_fang")
	rs.add_relic("acacia_bark")
	rs.cub_max_hp = 30
	rs.cub_hp = 30
	rs.hp = 10
	main._show_screen(cs)
	cs.start_combat(["lioness_scout"], "combat")
	if rs.hp != 1 or rs.cub_hp != 30 or cs.player_view.block != 8 or not cs.is_player_turn:
		errors.append("Tusk should bypass Block and Slash and leave a 10 HP hero at 1")
	rs.save_run(main._capture_resume_info())
	cs.stop_combat()
	main._on_continue_run()
	if rs.hp != 1 or cs.player_view.hp != 1 or not cs.is_player_turn:
		errors.append("Resuming a fight charged Tusk twice")
	for hp in [9, 1]:
		rs.hp = hp
		cs.start_combat(["lioness_scout"], "elite")
		if not cs.combat_over or rs.hp != 0 or cs.turn_number != 0 or not cs.hand.is_empty() or rs.report.cause != "Splintered Tusk":
			errors.append("Tusk must be lethal before turn one at %d HP" % hp)
		cs.stop_combat()
	rs.add_relic("phoenix")
	rs.hp = 9
	cs.start_combat(["lioness_scout"], "combat")
	if rs.hp != ceili(rs.max_hp * 0.3) or not cs.is_player_turn or not rs.relic_counters.has("phoenix"):
		errors.append("Phoenix should still rescue a lethal Tusk opener")
	cs.stop_combat()
	rs.delete_saved_run()
	title._select_level(0)

func _check_interface(main, rs, errors: Array[String]) -> void:
	print("   Checking hero layout, previews, deck filters, reward saves and encounter restart...")
	main._return_to_title()
	var title = main._title_screen
	var embark_x := -1.0
	for hero in root.get_node("GameData").HEROES:
		title._select_hero(hero)
		await process_frame
		await process_frame
		var rect: Rect2 = title._embark_btn.get_global_rect()
		if embark_x < 0:
			embark_x = rect.position.x
		if rect.position.x != embark_x or rect.end.x > title.size.x:
			errors.append("Embark moved outside the roster layout for " + str(hero))
	main._on_hero_chosen("anteater")
	var combat = main._combat_screen
	main._show_screen(combat)
	combat.start_combat(["boss_lion_emperor"], "boss")
	var boss = combat.enemies[0]
	boss.hp = 10
	boss.block = 30
	var attack := {"damage": 13, "hits": 3}
	if combat._attack_preview(attack, boss) != "13 × 3":
		errors.append("Multi-hit preview should ignore Block and remaining health")
	boss.block = 0
	boss.add_status("vulnerable", 1)
	attack.hits = 1
	if combat._attack_preview(attack, boss) != "19":
		errors.append("Preview should show modified damage without predicting defeat")
	combat.turn_number = 5
	main._save_and_quit_to_title()
	main._on_continue_run()
	if combat.turn_number != 1 or combat.enemies[0].hp != combat.enemies[0].max_hp:
		errors.append("Saved encounter should restart at turn one")
	var deck = main._deck_modal
	deck.show_cards("Master Deck", rs.deck)
	deck._filters[3].select(1)
	deck._render()
	if deck._grid.get_child_count() == 0 or deck._grid.get_child_count() >= rs.deck.size():
		errors.append("Deck type filter failed")
	deck.hide()
	var reward = main._reward_screen
	main._show_screen(reward)
	await _check_card_layout(main, rs, errors)
	# A shared relic that is now unavailable must keep its original receipt.
	rs.blocked_party_relics.assign(rs.PARTY_RELICS)
	for rid in rs.PARTY_RELICS:
		var saved := {"kind":"elite", "cub":false, "unlock":"", "gold":0, "relic":rid,
			"relics_claimed":true, "cards":[rs.deck[0]]}
		reward.setup_rewards("elite", false, "", saved)
		if reward.offer.relic != rid or not reward._entries.relic.disabled:
			errors.append("Changed a claimed party relic on resume")
		saved.relics_claimed = false
		reward.setup_rewards("elite", false, "", saved)
		if reward.offer.relic in rs.PARTY_RELICS or reward._entries.relic.disabled:
			errors.append("Failed to replace an unavailable party relic on resume")
	rs.blocked_party_relics.clear()
	reward.setup_rewards("elite")
	await process_frame
	var original_gold = rs.gold
	var first_id = reward.offer.cards[0].id
	var data = root.get_node("GameData")
	var relic = data.RELICS[reward.offer.relic]
	var entry = reward._entries.relic
	if not entry.tooltip_text.contains(relic.desc) or rs.has_relic(relic.id):
		errors.append("Relic description should be available before claiming")
	entry.pressed.emit()
	entry.pressed.emit()
	if not reward._loot.visible or reward._card_section.visible or not entry.disabled or not reward.offer.get("relics_claimed", false):
		errors.append("Relic should be claimed directly on the loot screen")
	if rs.relics.count(relic.id) != 1 or reward.offer.cards[0].id != first_id:
		errors.append("Relic should be granted once and preserve the card offer")
	reward._entries.cards.pressed.emit()
	var relic_count = rs.relics.size()
	main._save_and_quit_to_title()
	main._on_continue_run()
	await process_frame
	if reward.offer.cards[0].id != first_id or reward.offer.kind != "elite" or rs.gold != original_gold:
		errors.append("Save changed reward choices or paid gold twice")
	if not reward._card_section.visible or not reward._entries.relic.disabled or rs.relics.size() != relic_count:
		errors.append("Claimed relic did not stay claimed")
	var widget = reward._cards_row.get_child(0)
	var before = rs.max_hp
	widget.card_hovered.emit(widget, true)
	if rs.max_hp != before or widget.card_data.upgraded:
		errors.append("Upgrade or HP preview changed the run")
	widget.card_clicked.emit(widget)
	main._save_and_quit_to_title()
	main._on_continue_run()
	if rs.max_hp != before + 3 or reward.offer.has("cards") or rs.gold != original_gold:
		errors.append("Claimed card was lost or offered twice")
	rs.delete_saved_run()
	main._show_screen(reward)
	reward.setup_rewards("boss")
	await process_frame
	for act in 5:
		rs.act_index = act
		reward.setup_rewards("boss")
		if reward.offer.has("boss") or reward.offer.has("choices") or reward.offer.has("relic") != (act < 4):
			errors.append("Incorrect boss loot for act " + str(act))
		elif act < 4 and data.RELICS[reward.offer.relic].rarity not in ["common", "uncommon", "rare"]:
			errors.append("Special relic after a boss")
	rs.act_index = 0
	reward.setup_rewards("treasure")
	var choices = reward.offer.choices.duplicate()
	var gold_before = rs.gold
	if choices.size() != 3 or not reward._chest_section.visible or reward._choice_row.get_child_count() != 0:
		errors.append("Expected a sealed chest")
	for rid in choices:
		if choices.count(rid) != 1 or rs.has_relic(rid) or data.RELICS[rid].rarity not in ["common", "uncommon", "rare"]:
			errors.append("Invalid treasure choice")
	main._save_and_quit_to_title()
	main._on_continue_run()
	if reward.offer.choices != choices or rs.gold != gold_before or not reward._chest_section.visible:
		errors.append("Sealed chest changed on reload")
	reward._chest_button.pressed.emit()
	reward._chest_button.pressed.emit()
	main._save_and_quit_to_title()
	main._on_continue_run()
	if rs.gold != gold_before + reward.offer.gold or reward.offer.choices != choices or reward._choice_row.get_child_count() != 3 or not reward._choice_section.visible:
		errors.append("Opening the chest paid twice or changed on reload")
	reward._choice_row.get_child(1).pressed.emit()
	reward._choice_row.get_child(2).pressed.emit()
	main._save_and_quit_to_title()
	main._on_continue_run()
	if not rs.has_relic(choices[1]) or rs.has_relic(choices[2]) or reward.offer.has("choices") or not reward._loot.visible:
		errors.append("Chest should allow exactly one relic")
	rs.delete_saved_run()
	reward.setup_rewards("boss", false, "", {"kind":"boss", "cub":false, "unlock":"", "gold":0,
			"cards":[data.make_card_instance("anteater_strike")], "relic":choices[0]})
	reward._entries.relic.pressed.emit()
	if not rs.has_relic(reward.offer.relic) or not reward.offer.has("cards") or not reward._loot.visible:
		errors.append("Act relic did not preserve card choice")
	reward._entries.cards.pressed.emit()
	reward._skip_card_btn.pressed.emit()
	if main._current_screen != main._blessing_screen or rs.act_index != 1 or reward.offer.has("cards"):
		errors.append("Resolving the last boss reward should open the next blessing")

	main._show_screen(reward)
	var offered = data.make_card_instance("shark_blood_current", true)
	var upgrades := []
	var record := func(before_card, after_card): upgrades.append([before_card, after_card])
	rs.card_upgraded.connect(record)
	reward.setup_rewards("combat", false, "", {"kind":"combat", "cub":false, "unlock":"", "gold":0, "cards":[offered], "picker":"cards"})
	var upgraded_widget = reward._cards_row.get_child(0)
	upgraded_widget.card_hovered.emit(upgraded_widget, true)
	if "Bite" not in reward._details.text or reward._preview != null:
		errors.append("Blood Current+ should explain Bite without another upgrade preview")
	upgraded_widget.card_clicked.emit(upgraded_widget)
	rs.card_upgraded.disconnect(record)
	if rs.deck.back() != offered or not upgrades.is_empty() or main._current_screen != main._map_screen:
		errors.append("The last upgraded card should enter the deck and return to the map without an upgrade reveal")

	main._show_screen(reward)
	reward.setup_rewards("elite")
	var pending = reward.offer.duplicate(true)
	pending.picker = "relic"
	reward.setup_rewards("elite", false, "", pending)
	if not reward._loot.visible or reward.offer.picker != "" or reward._entries.relic.disabled:
		errors.append("Old relic picker saves should reopen on loot")
	var deck_size = rs.deck.size()
	if not reward._continue_btn.visible or reward._continue_btn.text != "Skip":
		errors.append("Skip should be available even with an unopened card reward")
	reward._continue_btn.pressed.emit()
	if main._current_screen != main._map_screen or rs.has_relic(pending.relic) or rs.deck.size() != deck_size:
		errors.append("Skip should leave all remaining battle rewards behind")

	main._show_screen(reward)
	pending.picker = ""
	pending.erase("potion")
	reward.setup_rewards("elite", false, "", pending)
	reward._entries.cards.pressed.emit()
	reward.close_picker()
	if not reward.offer.has("cards") or not reward._continue_btn.visible:
		errors.append("Backing out of the card picker should preserve the offer")
	reward._entries.cards.pressed.emit()
	reward._skip_card_btn.pressed.emit()
	if main._current_screen != reward or not reward._continue_btn.visible:
		errors.append("Skipping a card should leave a pending relic available")
	reward._entries.relic.pressed.emit()
	if main._current_screen != main._map_screen or not rs.has_relic(pending.relic):
		errors.append("Collecting the last relic should return to the map")

	main._show_screen(reward)
	rs.potions.clear()
	pending.erase("cards")
	pending.relics_claimed = true
	pending.potion = "healing_brew"
	reward.setup_rewards("elite", false, "", pending)
	if main._current_screen != reward or not reward._continue_btn.visible:
		errors.append("A remaining potion should keep battle rewards open")
	reward._rewards_vbox.get_child(1).pressed.emit()
	if main._current_screen != main._map_screen or rs.potions != ["healing_brew"]:
		errors.append("Collecting the last potion should return to the map")
	main._show_screen(reward)
	reward.setup_rewards("elite", false, "", reward.offer)
	if main._current_screen != main._map_screen or rs.potions.size() != 1:
		errors.append("An exhausted reward save should return to the map without paying twice")

func _check_card_layout(main, rs, errors: Array[String]) -> void:
	var gd = root.get_node("GameData")
	var reward = main._reward_screen
	var offers := [gd.make_card_instance("chimp_drop_kick"), gd.make_card_instance("treetop_ambush"), gd.make_card_instance("chimp_handhold", true)]
	var original_size := root.size
	var original_deck = rs.deck.duplicate(true)
	reward.setup_rewards("combat", false, "", {"picker":"cards", "kind":"combat", "gold":0, "cub":false, "unlock":"", "cards":offers})
	for viewport in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
		root.size = viewport
		for frame in 4:
			await process_frame
		for card in reward._cards_row.get_children():
			var rect: Rect2 = card.get_global_rect()
			card.card_hovered.emit(card, true)
			await process_frame
			if rect != card.get_global_rect() or rect.size.x < 207 or card._type_label.text != card.card_data.type.to_upper():
				errors.append("Reward moved on hover, too small or has a duplicate type label")
			if card.card_data.upgraded:
				if reward._preview != null:
					errors.append("Already upgraded reward offered another upgrade")
			else:
				var preview = reward._preview
				if not preview or not preview.card_data.upgraded or not "69ff91" in preview._desc_rtl.text:
					errors.append("Missing highlighted upgrade")
				else:
					var shown: Rect2 = preview.get_global_rect()
					if not reward.get_global_rect().encloses(shown) or shown.intersects(reward._cards_row.get_global_rect()):
						errors.append("Upgrade preview is clipped or obscures another card")
			card.card_hovered.emit(card, false)
			if reward._preview != null or rs.deck != original_deck:
				errors.append("Preview did not close cleanly")
	reward.close_picker()
	root.size = original_size
	await process_frame

func _check_event_cards(main, rs, gd, errors: Array[String]) -> void:
	print("   Checking event selection, costs, cancellation and resume...")
	main._return_to_title()
	main._on_hero_chosen("chimp")
	var screen = main._event_screen
	var picker = screen._picker
	main._show_screen(screen)
	rs.deck.clear()
	for id in ["chimp_handhold", "treetop_ambush", "chimp_handhold", "chimp_drop_kick"]:
		rs.add_card_to_deck(gd.make_card_instance(id))
	rs.gold = 80
	var original = rs.deck.duplicate(true)
	var hp = rs.hp
	screen.open_random_event({"id":"wandering_mandrill"})
	await process_frame
	var rng_state = rs.rng.state
	for i in [0, 1, 2]:
		screen._choices_box.get_child(i).pressed.emit()
		picker._toggle(2)
		picker._close_btn.pressed.emit()
		if not screen._choices_box.visible or screen._leave_btn.visible or rs.deck != original or rs.hp != hp or rs.gold != 80 or rs.rng.state != rng_state:
			errors.append("Cancelled event changed the run")
	screen._choices_box.get_child(0).pressed.emit()
	picker._filters[0].select(1)
	picker._render()
	for widget in picker._grid.get_children():
		if widget.get_meta("deck_index") == 2:
			widget.card_clicked.emit(widget)
	picker._confirm.pressed.emit()
	if rs.deck[0] != original[0] or rs.deck[2].id == original[2].id or rs.deck.size() != 4:
		errors.append("Transform must replace only the selected copy")
	var transformed = rs.deck.duplicate(true)
	main._save_and_quit_to_title()
	main._on_continue_run()
	await process_frame
	if rs.deck != transformed or screen._choices_box.visible or not screen._leave_btn.visible:
		errors.append("Resuming a resolved event offered another change")
	screen.open_random_event({"id":"spirit_mirror"})
	await process_frame
	screen._choices_box.get_child(1).pressed.emit()
	picker._toggle(3)
	if rs.hp != hp:
		errors.append("Mirror charged before confirmation")
	picker._confirm.pressed.emit()
	picker._confirm.pressed.emit()
	if rs.hp != hp - 6 or rs.deck != transformed.slice(0, 3):
		errors.append("Mirror must remove the chosen non-starter and charge once")
	screen.open_random_event({"id":"ancient_forge"})
	await process_frame
	screen._choices_box.get_child(0).pressed.emit()
	picker._toggle(0)
	if not picker._confirm.disabled:
		errors.append("Forge accepted only one of two cards")
	picker._toggle(1)
	picker._confirm.pressed.emit()
	if not rs.deck[0].upgraded or not rs.deck[1].upgraded or rs.deck[2].upgraded or rs.hp != hp - 18:
		errors.append("Forge did not upgrade the selected cards for 12 HP")
	screen.open_random_event({"id":"spirit_mirror"})
	await process_frame
	screen._choices_box.get_child(0).pressed.emit()
	picker._toggle(1)
	picker._confirm.pressed.emit()
	if rs.deck.size() != 4 or rs.deck.back() != rs.deck[1] or is_same(rs.deck.back(), rs.deck[1]):
		errors.append("Mirror did not make a separate upgraded copy")
	screen.open_random_event({"id":"wandering_mandrill"})
	await process_frame
	screen._choices_box.get_child(1).pressed.emit()
	picker._toggle(2)
	picker._confirm.pressed.emit()
	if rs.gold != 40 or rs.deck.size() != 3 or rs.deck[2].id != "treetop_ambush":
		errors.append("Mystic removed the wrong card or charged the wrong amount")
	screen.open_random_event({"id":"ancient_whetstone"})
	await process_frame
	if not screen._choices_box.get_child(0).disabled:
		errors.append("Upgrade offered with no eligible cards")
	screen.open_random_event({"id":"dust_tracks"})
	await process_frame
	screen._choices_box.get_child(0).pressed.emit()
	picker._toggle(0)
	picker._confirm.pressed.emit()
	if rs.gold != 15 or rs.deck.size() != 2 or picker.visible or screen._reveal.visible or not screen._leave_btn.visible or "tracker brushes" not in screen._body_label.text:
		errors.append("Tracks in the Red Dust should go straight to the event result after removal")
	rs.deck.resize(1)
	screen.open_random_event({"id":"spirit_mirror"})
	await process_frame
	if not screen._choices_box.get_child(1).disabled:
		errors.append("Mirror can remove the last card")
	rs.delete_saved_run()
	main._return_to_title()

func _check_smith(main, run, errors: Array[String]) -> void:
	var camp = main._rest_screen
	var original: Array = run.deck
	run.deck = original.duplicate(true)
	while run.deck.size() < 32:
		run.deck.append(original[0].duplicate(true))
	run.deck[2].upgraded = true
	main._show_screen(camp)
	camp.open_rest_site()
	camp._on_open_smith()
	for frame in 4:
		await process_frame
	if camp._page_size < 12 or camp._smith_grid.get_child_count() != 31:
		errors.append("Campfire should show two full rows and omit upgraded cards")
	var area: Rect2 = camp._smith_area.get_global_rect()
	for card in camp._smith_grid.get_children():
		if card.visible and not area.encloses(card.get_global_rect()):
			errors.append("Campfire card clipped")
	camp.turn_page(1)
	camp.turn_page(1)
	var last = camp._smith_grid.get_child(-1)
	if not last.visible or not camp._next.disabled:
		errors.append("Campfire last page inaccessible")
	var upgrades := []
	var record_upgrade := func(before: Dictionary, after: Dictionary): upgrades.append([before, after])
	run.card_upgraded.connect(record_upgrade)
	last.card_clicked.emit(last)
	if camp._pending_upgrade_idx != 31 or not camp._confirm_modal.visible:
		errors.append("Campfire preview targeted wrong copy")
	camp._confirm_modal.cancel()
	if not last.visible or camp._pending_upgrade_idx != -1:
		errors.append("Campfire lost position on cancel")
	camp.close_card_picker()
	if not camp._camp_menu.visible or camp._used:
		errors.append("Browsing upgrades consumed the campfire")
	camp._on_open_smith()
	camp._smith_grid.get_child(0).card_clicked.emit(null)
	camp._confirm_modal._confirm_btn.pressed.emit()
	if run.upgrade_card_in_deck(0) or upgrades.size() != 1:
		errors.append("Only a confirmed, first upgrade should trigger a reveal")
	elif upgrades[0][0] != original[0] or upgrades[0][1] != run.deck[0] or is_same(upgrades[0][1], run.deck[0]):
		errors.append("Upgrade reveal needs independent before and after cards")
	run.card_upgraded.disconnect(record_upgrade)
	run.deck = original
