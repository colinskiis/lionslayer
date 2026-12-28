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
	check(data.make_card_instance("python_snap").damage == 6 and data.make_card_instance("python_snap", true).damage == 9, "Snap should deal 6 damage, or 9 upgraded")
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
			"wolf": check(player.get_status("pack") == 2, "Moon Paw")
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
	var general := []
	for id in data.get_reward_card_pool("python"):
		var card = data.CARDS[id]
		if card.hero != "python": continue
		if card.has("build"):
			families[card.build] += 1
		else:
			general.append(id)
	general.sort()
	check(general == ["python_constrict", "python_glide", "python_poised", "python_shed"], "Former Python starters available as general rewards")
	check(data.HEROES.python.starter_deck.slice(8) == ["python_drop", "python_dew"], "Python starter pair")
	check(families == {"Constrict":10,"Shed":10,"Venom":10}, "Python build distribution")
	var enemy = combat.enemies[1]
	var spiral = data.make_card_instance("python_vortex")
	check(combat._calc_card_block(spiral) == 6, "Only the starter Drop Strike contributes Constrict")
	var deck = combat.run_state.deck
	deck.append(data.make_card_instance("python_drop"))
	deck.append(data.make_card_instance("python_drop", true))
	deck.append(data.make_card_instance("python_thrash"))
	check(combat._calc_card_block(spiral) == 10, "Count copies, not build tags")
	check(data.get_card_description(spiral, 9, 10) == "Deal 9 damage. Gain 10 Block.", "Preview includes deck bonus once")
	data.upgrade_card_instance(spiral)
	check(combat._calc_card_block(spiral) == 15, "Golden Spiral upgrade")
	deck.resize(deck.size() - 3)
	check(combat._calc_card_block(spiral) == 11, "Card removals reduce the bonus")

	combat.hand.clear()
	combat.draw_pile.clear()
	combat.discard_pile.clear()
	for i in 5: combat.discard_pile.append(data.make_card_instance("python_curl"))
	var energy = combat.energy
	combat._draw_cards(1)
	check(combat.hand.size() == 3 and combat.energy == energy + 1, "First reshuffle draws two bonus cards and grants Energy")
	combat.discard_pile.append_array(combat.hand)
	combat.hand.clear()
	combat._draw_cards(3)
	check(combat.hand.size() == 3 and combat.energy == energy + 1, "River Knot triggered twice")
	combat.energy = 99
	var veil = data.make_card_instance("python_veil")
	combat.hand.assign([veil, veil.duplicate(true)])
	combat._play_card(veil,null)
	check(combat.hand[0].block == 5 and veil.block == 5 and combat.discard_pile.back().block == 9, "Only the played copy evolves")
	check(player.block == 8 and player._block_badge.visible and player._block_label.text == "8", "Silver Veil and Opal Husk")
	player.receive_damage(2)
	await create_timer(0.35).timeout
	check(player._block_label.text == "6" and player._hp_bar_fill_style.bg_color == Color("157fc5"), "Partial Block must stay blue")
	player.receive_damage(6)
	check(not player._block_badge.visible and player._hp_bar_fill_style.bg_color == Color(0.84, 0.22, 0.20), "Red unprotected health bar")
	for key in ["weak","poison","frail","vulnerable"]: player.add_status(key,2)
	combat._resolve_card_effects(data.make_card_instance("python_shed"),null)
	for key in ["weak","poison","frail","vulnerable"]:
		check(player.get_status(key) == 0, "Shake Off left " + key)
	var fang = data.make_card_instance("python_bend", true)
	var preview = load("res://scripts/ui/KeywordTooltip.gd").description_for("Shed",fang)
	check("Mature Fang+" in preview and "18 damage" in preview and "Ancient Fang+" in preview and "25 damage" in preview, "Preview both upgraded forms")
	combat.hand.assign([fang])
	combat.draw_pile.assign([data.make_card_instance("python_gilt")])
	combat.discard_pile.assign([data.make_card_instance("python_echo")])
	combat._resolve_card_effects(data.make_card_instance("python_shrine"),null)
	check("python_briar" in data.get_reward_card_pool("python","common"), "Quick Molt is common")
	combat._resolve_card_effects(data.make_card_instance("python_briar"),null)
	check(combat.hand[0].damage == 18 and fang.damage == 13 and player.block == 25, "Quick Molt preserves upgrades and rewards each evolution")
	check(combat.draw_pile[0].block == 17 and combat.discard_pile[0].draw == 3, "Quick Molt evolves draw and discard piles")
	var rebirth = data.make_card_instance("python_aurora")
	check(data.get_card_description(rebirth) == "Evolve all Shed cards. Draw 3 cards. Exhaust.", "Rebirth describes the order of effects")
	check(rebirth.cost == 1 and data.make_card_instance(rebirth.id,true).cost == 0 and rebirth.exhaust, "Rebirth costs and Exhaust")
	combat.draw_pile.append(data.make_card_instance("python_fire"))
	combat.hand.append(rebirth)
	combat.energy = 1
	combat._play_card(rebirth,null)
	check(combat.hand.size() == 4 and combat.hand[0].damage == 25 and not combat.hand[0].has("shed"), "Rebirth evolves then draws three")
	check(combat.hand[1].damage == 17 and combat.hand[2].block == 17 and combat.hand[3].draw == 3, "Draw evolved cards across a reshuffle")
	check(combat.energy == 0 and rebirth in combat.exhaust_pile, "Rebirth pays once and exhausts")
	check(player.block == 39, "River Shrine and Opal Husk count each evolution")
	combat._resolve_card_effects(data.make_card_instance("python_aurora"),null)
	check(player.block == 39, "Final forms cannot evolve again")
	player.block = 0
	var runner = data.make_card_instance("python_vines")
	enemy.add_status("thorns", 3)
	var before = player.hp
	combat._resolve_card_effects(runner,enemy)
	check(player.block == 0 and player.hp == before - 5, "Vine Runner grants Block once before all hits")
	enemy.add_status("thorns", -3)
	var coil = data.make_card_instance("python_constrict")
	check(coil.constrict == 6 and data.make_card_instance("python_constrict",true).constrict == 9, "Constrict 6/9")
	check(data.make_card_instance("python_sand").constrict == 3 and data.make_card_instance("python_sand",true).constrict == 5, "Sand Lash applies 3 or 5 Constrict")
	check(data.make_card_instance("python_crush").constrict == 9 and data.make_card_instance("python_crush",true).constrict == 9, "Stone Crusher applies 9 Constrict")
	target.add_status("artifact",1)
	combat._resolve_card_effects(coil,target)
	check(target.get_status("constrict") == 0 and target.get_status("artifact") == 0, "Artifact stops Constrict")
	combat._resolve_card_effects(coil,target)
	check(combat._calc_hit_damage(data.make_card_instance("python_bolt"),target) == 23, "Final Squeeze previews Constrict")
	check(combat._calc_hit_damage(data.make_card_instance("python_bolt",true),target) == 29, "Final Squeeze+ previews Constrict")
	combat._resolve_card_effects(data.make_card_instance("python_descent"),null)
	enemy.add_status("artifact",1)
	combat._resolve_card_effects(data.make_card_instance("python_dew"),target)
	check(target.get_status("poison") == 2 and enemy.get_status("poison") == 0 and enemy.get_status("artifact") == 0, "Contagion respects each Artifact")
	combat._resolve_card_effects(data.make_card_instance("python_dew",true),target)
	check(target.get_status("poison") == 6 and enemy.get_status("poison") == 4 and enemy.get_status("weak") == 0, "Spread only printed Poison")
	combat._resolve_card_effects(data.make_card_instance("python_reflect"),enemy)
	check(target.get_status("poison") == 6 and enemy.get_status("poison") == 8, "Distill never spreads")
	var whirlpool_plus = data.make_card_instance("python_whirlpool",true)
	check(whirlpool_plus.debuffs.poison == 2 and whirlpool_plus.cost == 1 and whirlpool_plus.damage == 8, "Toxic Whirlpool+ discounts the same attack")
	combat._resolve_card_effects(data.make_card_instance("python_whirlpool"),null)
	check(target.get_status("poison") == 8 and enemy.get_status("poison") == 10, "Area Poison applied exactly once")
	var antidote = data.make_card_instance("python_bronze")
	combat.hand.assign([antidote])
	combat.energy = antidote.cost
	combat._play_card(antidote,enemy)
	check(player.block == 10 and enemy.get_status("poison") == 10 and combat.exhaust_pile.back().id == antidote.id, "Antivenom grants Block without consuming Poison and Exhausts")
	target.add_status("weak",-target.get_status("weak"))
	for unit in combat.enemies:
		unit.current_intent = {"type":"defend","label":"Rest","block":0}
	var hp = target.hp
	await combat._run_enemy_turns()
	check(target.get_status("poison") == 7 and target.hp == hp - 8 and target.get_status("constrict") == 6, "Poison decays normally and Constrict waits for an attack")
	combat._resolve_card_effects(data.make_card_instance("python_moon"),null)
	target.current_intent = {"type":"attack","label":"Test","damage":5,"hits":3}
	enemy.current_intent = {"type":"defend","label":"Rest","block":0}
	check(target.announced_total(false,false) == 9, "Constrict reduces multi-hit preview once")
	before = player.hp
	hp = target.hp
	await combat._run_enemy_turns()
	check(target.get_status("poison") == 7 and target.hp == hp - 7, "Emerald Moon preserves Poison while it ticks")
	check(player.hp == before - 9 and target.get_status("constrict") == 0, "Multi-hit reduction and expiry")
