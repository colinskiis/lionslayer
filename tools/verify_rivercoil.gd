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
	check(data.make_card_instance("python_snap").damage == 6 and data.make_card_instance("python_snap", true).damage == 10, "Snap should deal 6 damage, or 10 upgraded")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(2)
	var comp = root.get_node("Compendium")
	var title = main._title_screen
	title._select_hero("python")
	check(title._embark_btn.disabled and "Slayer" in title._desc_lbl.text, "Missing Python lock")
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
	check(not title._embark_btn.disabled, "Slayer victory did not unlock Python")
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
				var before = combat.hand.size()
				combat._resolve_card_effects(data.make_card_instance("tiger_strike"), target)
				for i in 2:
					combat._resolve_card_effects(data.make_card_instance("bleed_slash"), target)
				check(combat.hand.size() == before + 1, "Raking Claw should draw once")
			"chimp":
				var before = player.block
				combat._resolve_card_effects({"id":"test", "type":"skill", "climb":1}, null)
				check(player.block == before + 5, "Canopy Knot")
			"eagle": check(player.get_status("soar") >= 3, "Sky Ring")
			"wolf": check(player.get_status("pack") == 3, "Moon Paw")
			"shark": check(player.get_status("submerge") == 2, "Reef Fin")
			"anteater": check(player.get_status("ants") == 4, "Amber Queen")
			"armadillo": check(player.get_status("crystal") == 1, "Geode Shell")
			"duo":
				combat.last_partner = "cat"
				var before = combat.energy
				for i in 2:
					combat._resolve_card_effects({"id":"test", "type":"skill", "partner":"dog"}, null)
				check(combat.energy == before + 1, "Tandem Bell must trigger once")
			"python":
				await _check_python(combat, player, target, data)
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

func _check_python(combat, player, target, data) -> void:
	var families := {"Constrict":0, "Shed":0, "Venom":0}
	var independent := 0
	for id in data.get_reward_card_pool("python"):
		var card = data.CARDS[id]
		if card.hero != "python": continue
		families[card.build] += 1
		if not card.has("constrict") and not card.has("shed") and not card.get("buffs",{}).has("slither"):
			independent += 1
	check(families == {"Constrict":10,"Shed":10,"Venom":10} and independent >= 15, "Python build distribution")
	check(player.get_status("slither") == 1, "River Knot")
	combat._buff_player("slither", 8)
	check(player.get_status("slither") == 6, "Slither cap")
	var sweep = data.make_card_instance("python_sweep")
	var veil = data.make_card_instance("python_veil")
	var drop = data.make_card_instance("python_drop")
	var living = combat._living_enemies()
	check(combat._calc_hit_damage(sweep,target) == 22, "Wide Sweep preview")
	check(data.get_card_description(drop) == "Deal 9 damage. Constrict.", "Keep rule text off the card")
	check(data.get_card_description(veil, -1, 15) == "Gain 15 Block. Shed.", "Shed total should include its bonus once")
	check("Constrict" not in data.mechanic_tags(data.CARDS.python_thrash), "Build label mistaken for a spending keyword")
	combat._resolve_card_effects(sweep,null)
	for enemy in combat.enemies:
		check(enemy.max_hp - enemy.hp == 22, "Constrict should boost every target")
	check(player.get_status("slither") == 3 and player.block == 0, "Constrict spends once and grants no Block")
	check(player.get_status("strength") == 0 and player.get_status("dexterity") == 0, "Unexpected River Knot scaling")
	check(combat._calc_card_block(veil) == 15 and combat._is_card_conditional_active(veil,living), "Shed preview at threshold")
	player.add_status("weak", 2)
	var cards = combat.hand.size()
	combat._resolve_card_effects(veil,null)
	check(player.get_status("slither") == 0 and player.get_status("weak") == 2, "Shed spent incorrectly or cleansed")
	check(combat.hand.size() == cards + 1, "Opal Husk should draw once")
	check(player.block == 15 and player._block_badge.visible and player._block_label.text == "15", "Shed Block")
	check(player._hp_bar_fill_style.bg_color == Color("157fc5"), "Blue protected health bar")
	player.receive_damage(11)
	await create_timer(0.35).timeout
	check(player._block_label.text == "4" and player._hp_bar_fill_style.bg_color == Color("157fc5"), "Partial Block must stay blue after the hit flash")
	player.receive_damage(4)
	check(not player._block_badge.visible and player._hp_bar_fill_style.bg_color == Color(0.84, 0.22, 0.20), "Red unprotected health bar")
	for key in ["poison","frail","vulnerable"]:
		player.add_status(key,2)
	var skin = data.make_card_instance("python_shed")
	combat._resolve_card_effects(skin,null)
	for key in ["weak","poison","frail","vulnerable"]:
		check(player.get_status(key) == 0, "Shed Skin left " + key)
	check(player.get_status("slither") == 1 and combat.hand.size() == cards+1, "Shed Skin generates rather than spending")
	player.add_status("slither",1)
	check(not combat._is_card_conditional_active(drop,living) and not combat._is_card_conditional_active(veil,living), "Two stacks should not light cards")
	check(combat._calc_hit_damage(drop,target) == 9 and combat._calc_card_block(veil) == 3, "Base previews at two stacks")
	combat._resolve_card_effects(veil,null)
	combat._resolve_card_effects(drop,target)
	check(player.get_status("slither") == 2 and player.block == 3 and combat.hand.size() == cards+1, "Partial bank consumed or triggered Opal Husk")
	combat._start_player_turn()
	check(player.get_status("slither") == 3 and combat._calc_hit_damage(drop,target) == 21, "Slither carry and threshold")
	combat._resolve_card_effects(data.make_card_instance("python_moon"),null)
	var enemy = combat.enemies[1]
	# Match the Emperor's 3 Thorns. One shield before the first bite absorbs two retaliations.
	enemy.add_status("thorns", 3)
	var hp_before = player.hp
	var runner = data.make_card_instance("python_vines")
	check(combat._calc_card_block(runner) == 6, "Vine Runner Block preview")
	combat._resolve_card_effects(runner,enemy)
	check(player.block == 0 and player.hp == hp_before - 3, "Vine Runner grants Block once before all hits")
	enemy.add_status("thorns", -3)
	check(enemy.get_status("poison") == 6 and target.get_status("poison") == 0, "Emerald Moon must poison once per hit")
	check(player.get_status("slither") == 3, "Venom spent Slither")
	combat._resolve_card_effects(data.make_card_instance("python_reflect"),enemy)
	check(enemy.get_status("poison") == 12, "Distill should double Poison")
	var ambush = data.make_card_instance("python_ambush")
	check(combat._calc_hit_damage(ambush,enemy) == 16 and combat._calc_hit_damage(ambush,target) == 7, "Mist Ambush checks its target")
	target.add_status("artifact",1)
	for unit in combat.enemies:
		unit.gain_block(50)
	combat._resolve_card_effects(data.make_card_instance("python_descent"),null)
	check(target.get_status("poison") == 2 and enemy.get_status("poison") == 16, "Venom checks Artifact per hit on each enemy, even through Block")
	var spiral = data.make_card_instance("python_vortex")
	check(combat._calc_card_block(spiral) == 6, "Only the starter Constrict counts")
	check("Constrict" not in data.mechanic_tags(spiral), "Golden Spiral is not a Slither spender")
	var deck = combat.run_state.deck
	deck.append(data.make_card_instance("python_drop"))
	deck.append(data.make_card_instance("python_drop", true))
	deck.append(data.make_card_instance("python_thrash"))
	check(combat._calc_card_block(spiral) == 10, "Count duplicate and upgraded Constrict cards, not build tags")
	check(data.get_card_description(spiral, 9, 10) == "Deal 9 damage. Gain 10 Block.", "Preview includes deck bonus once")
	combat._resolve_card_effects(spiral,target)
	check(player.block == 10 and player.get_status("slither") == 3, "Golden Spiral preserves Slither")
	data.upgrade_card_instance(spiral)
	check(combat._calc_card_block(spiral) == 15 and spiral.damage == 9, "Golden Spiral upgrade focuses on Block")
	deck.resize(deck.size() - 3)
	check(combat._calc_card_block(spiral) == 11, "Card removals reduce the bonus")
	data.upgrade_card_instance(runner)
	check(combat._calc_card_block(runner) == 6 and runner.damage == 6 and runner.hits == 3, "Vine Runner upgrade preserves Block")
	var venom_drop = data.make_card_instance("python_dew", true)
	var prior_poison = target.get_status("poison")
	combat._resolve_card_effects(venom_drop, target)
	check(target.get_status("weak") == 1 and target.get_status("poison") == prior_poison + 5, "Venom Drop+ applies Weak and Poison")
