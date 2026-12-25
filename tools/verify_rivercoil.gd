extends SceneTree

# Run via tools/verify.py with disposable saves.
var failures := 0

func _initialize() -> void:
	call_deferred("_check")

func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1

func _check() -> void:
	var run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		quit(2)
		return
	var data = root.get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(2)
	var comp = root.get_node("Compendium")
	var title = main._title_screen
	title._select_hero("python")
	check(title._embark_btn.disabled and title._comic_btn.disabled and "Slayer" in title._desc_lbl.text, "Missing Python lock")
	run.start_new_run("eagle", 1)
	run.act_index = 4
	main._show_end_screen(false)
	check(not comp.is_hero_unlocked("python"), "Slayer defeat unlocked Python")
	run.start_new_run("tiger", 0)
	run.act_index = 4
	main._on_reward_finished(true)
	check(not comp.is_hero_unlocked("python"), "Explorer victory unlocked Python")
	run.start_new_run("chimp", 1)
	run.act_index = 4
	main._on_reward_finished(true)
	title.refresh_unlocks()
	title._select_hero("python")
	check(not title._embark_btn.disabled and not title._comic_btn.disabled, "Slayer victory did not unlock Python")
	var file = FileAccess.open(comp._profile_save_path(comp.active_profile_idx), FileAccess.WRITE)
	file.store_string(JSON.stringify({"history": comp.history}))
	file.close()
	comp.load_data()
	check(comp.is_hero_unlocked("python"), "Legacy victory ignored")
	comp.history.clear()
	comp.save_data()
	comp.select_profile(0)
	check(not comp.is_hero_unlocked("python"), "Unlock crossed profiles")
	comp.select_profile(2)
	check(comp.is_hero_unlocked("python"), "Unlock lost after clearing history")
	main._return_to_title()
	main._on_hero_chosen("python")
	var combat = main._combat_screen
	main._show_screen(combat)
	check(run.deck.size() == 10 and run.has_relic("river_knot"), "Starter deck or relic missing")
	for card in data.CARDS.values():
		if card.hero != "python":
			continue
		var art = load(card.art)
		check(art is AtlasTexture and art.atlas != null, "Missing art for " + card.id)
	for hero in data.HEROES:
		run.start_new_run(hero)
		var shop = main._shop_screen._relic_pool()
		var gifts = load("res://scripts/core/GuardianGifts.gd").relic_ids("uncommon")
		var exclusive := 0
		for relic in data.RELICS.values():
			if not relic.has("hero") or relic.rarity == "starter":
				continue
			var eligible: bool = relic.hero == hero
			check(shop.has(relic.id) == eligible and gifts.has(relic.id) == eligible, "Wrong pool for " + relic.id)
			if eligible:
				exclusive += 1
				run.add_relic(relic.id)
		check(exclusive == 1, "Expected one exclusive reward per hero")
		combat.start_combat(["royal_lion_guard", "royal_lion_guard"], "combat")
		var player = combat.player_view
		var target = combat.enemies[0]
		match hero:
			"tiger":
				for i in 2:
					combat._resolve_card_effects(data.make_card_instance("tiger_strike"), target)
				check(target.get_status("bleed") == 2, "Ember Talon should trigger once")
			"chimp":
				var before = player.block
				combat._resolve_card_effects({"id":"test", "type":"skill", "climb":1}, null)
				check(player.block == before + 5, "Canopy Knot")
			"eagle": check(player.get_status("soar") >= 3, "Sky Ring")
			"wolf": check(player.get_status("pack") == 3, "Moon Paw")
			"shark": check(player.get_status("submerge") == 2, "Reef Fin")
			"anteater": check(combat._guardian_state.red_ants == 4 and combat._guardian_state.black_ants == 4, "Amber Queen")
			"armadillo": check(player.get_status("crystal") == 2, "Geode Shell")
			"duo":
				combat.last_partner = "cat"
				var before = combat.energy
				for i in 2:
					combat._resolve_card_effects({"id":"test", "type":"skill", "partner":"dog"}, null)
				check(combat.energy == before + 1, "Tandem Bell must trigger once")
			"python":
				check(player.get_status("slither") == 1, "River Knot")
				combat._buff_player("slither", 8)
				check(player.get_status("slither") == 6, "Slither cap")
				var sweep = data.make_card_instance("python_sweep")
				check(combat._calc_hit_damage(sweep, target) == 28, "Constrict preview")
				check(combat._calc_card_block(sweep) == 6 and combat._calc_card_block(data.make_card_instance("python_constrict")) == 10, "Constrict Block previews")
				combat._resolve_card_effects(sweep, null)
				for enemy in combat.enemies:
					check(enemy.max_hp - enemy.hp == 28, "Constrict spent too early")
				check(player.get_status("slither") == 0, "Constrict cost")
				check(player.get_status("strength") == 1, "Full Constrict should trigger River Knot once across all targets")
				check(player.get_status("dexterity") == 1, "River Knot should grant Dexterity once per full spend")
				check(player.block == 6 and player._block_badge.visible and player._block_label.text == "6", "Constrict must grant Block once per stack across targets")
				check(player._hp_bar_fill_style.bg_color == Color("157fc5"), "Blue protected health bar")
				player.receive_damage(2)
				await create_timer(0.35).timeout
				check(player._block_label.text == "4" and player._hp_bar_fill_style.bg_color == Color("157fc5"), "Partial Block must stay blue after the hit flash")
				player.receive_damage(4)
				check(not player._block_badge.visible and player._hp_bar_fill_style.bg_color == Color(0.84, 0.22, 0.20), "Red unprotected health bar")
				combat._resolve_card_effects(data.make_card_instance("python_sand"), target)
				check(player.block == 0, "Free Block from empty Constrict")
				var shed = data.make_card_instance("python_shed")
				player.add_status("weak", 2)
				combat._resolve_card_effects(shed, null)
				check(player.get_status("weak") == 2 and player.block == 6, "Zero Slither should keep Dexterity but not cleanse")
				for key in ["bleed", "poison", "frail", "vulnerable"]:
					player.add_status(key, 2)
				player.add_status("slither", 4)
				player.add_status("strength", 1)
				var cards = combat.hand.size()
				var preview = combat._calc_card_block(shed)
				combat._resolve_card_effects(shed, null)
				check(player.block == 6 + preview and preview == 13, "Shed preview with Dexterity and Frail")
				check(combat.hand.size() == cards + 1, "Opal Husk draw")
				for key in ["slither", "weak", "bleed", "poison", "frail", "vulnerable"]:
					check(player.get_status(key) == 0, "Shed left " + key)
				check(player.get_status("strength") == 2 and player.get_status("dexterity") == 1, "Partial Shed should not trigger River Knot")
				player.add_status("slither", 6)
				var block_before = player.block
				preview = combat._calc_card_block(shed)
				combat._resolve_card_effects(shed, null)
				check(player.block == block_before + preview, "River Knot should only boost later cards")
				check(player.get_status("strength") == 3 and player.get_status("dexterity") == 2, "Full Shed should stack both bonuses")
				run.relics.erase("river_knot")
				player.add_status("slither", 6)
				combat._resolve_card_effects(shed, null)
				check(player.get_status("strength") == 3 and player.get_status("dexterity") == 2, "Full spend without River Knot should give no bonuses")
				run.add_relic("river_knot")
				player.add_status("slither", 3)
				combat._start_player_turn()
				check(player.get_status("slither") == 4, "Slither carry")
		combat.stop_combat()
		await process_frame
	run.start_new_run("python")
	run.hp -= 10
	run.add_relic("red_flask")
	run.add_relic("jade_hourglass")
	combat.start_combat(["lioness_scout"], "combat")
	check(combat.player_view.hp == run.max_hp - 8, "Trail Flask")
	combat.turn_number = 2
	combat._start_player_turn()
	check(combat.energy == run.base_energy + 2, "Jade Hourglass")
	combat.stop_combat()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(2).timeout
	print("Rivercoil and class relic checks · %d failures" % failures)
	quit(1 if failures else 0)
