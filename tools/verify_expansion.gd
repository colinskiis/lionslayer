extends SceneTree

# Use an isolated project like the campaign simulator. Never overwrite a player's run.
func _initialize():
	call_deferred("_check")

func _check():
	var gd = root.get_node("GameData")
	var run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		push_error("Requires isolated saves")
		quit(2)
		return
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	var cs = main._combat_screen
	var errors = []
	var art = {}
	var played = 0
	for hero in gd.HEROES:
		run.start_new_run(hero)
		run.relics.clear()
		var builds = {}
		var cards = []
		for c in gd.CARDS.values():
			if c.hero != hero or not c.has("build"):
				continue
			builds[c.build] = builds.get(c.build, 0) + 1
			cards.append(c.id)
			art[c.art] = true
			for owner in gd.HEROES:
				if gd.get_reward_card_pool(owner, c.rarity).has(c.id) != (owner == hero):
					errors.append("Wrong pool for " + c.id)
			var upgraded = gd.make_card_instance(c.id, true)
			if c.cost == upgraded.cost and gd.get_card_description(c) == gd.get_card_description(upgraded):
				errors.append("No visible upgrade for " + c.id)
		var expected_cards := 16 if hero == "armadillo" else 10
		if hero == "duo":
			if builds != {"Tag Team":18, "Scent Hunt":16, "Fetch":16}:
				errors.append("Wrong Dog & Cat build distribution")
		elif hero in ["tiger","anteater"]:
			var larger := "Combo" if hero == "tiger" else "Colony"
			if builds.size() != 3 or builds.get(larger,0) != 11 or builds.values().count(10) != 2:
				errors.append("Wrong build counts for " + hero)
		elif builds.size() != 3 or builds.values().count(expected_cards) != 3:
			errors.append("Wrong build counts for " + hero)
		cs.start_combat(["boss_lion_emperor", "royal_lion_guard"], "boss")
		await process_frame
		for id in cards:
			for plus in [false, true]:
				var card = gd.make_card_instance(id, plus)
				cs.hand.clear()
				cs.hand.append(card)
				if card.has("return_bites"): cs.exhaust_pile.append(cs.Flow.make_bite(cs))
				cs.hand.append(gd.make_card_instance("tiger_defend"))
				cs.draw_pile.assign([gd.make_card_instance("tiger_strike"),gd.make_card_instance("tiger_strike")])
				cs.energy = 6
				cs.is_player_turn = true
				cs.attacks_played_this_turn = 0
				cs.last_partner = "dog" if card.get("partner") == "cat" else "cat"
				cs.player_view.statuses.clear()
				cs.player_view.climb_dodge_pct = 0
				cs.player_view.hp = mini(40, run.max_hp)
				cs.player_view.block = 0
				run.hp = cs.player_view.hp
				for e in cs.enemies:
					e.hp = e.max_hp
					e.block = 0
					e.statuses.clear()
				var enemy = cs.enemies[0]
				if card.has("ant_cost"):
					if cs._can_play_card(card): errors.append("Missing Ant requirement on " + id)
					cs.player_view.add_status("ants", card.ant_cost)
				if card.has("bonus_if"):
					if cs._bonus_ready(card, enemy):
						errors.append("Unexpected bonus on " + id)
					match card.bonus_if:
						"rapid": cs.attacks_played_this_turn = 1
						"poison", "weak": enemy.add_status(card.bonus_if, 2)
						_: cs.player_view.add_status(card.bonus_if, 2)
					if not cs._bonus_ready(card, enemy):
						errors.append("Missing bonus on " + id)
				cs._refresh_all_ui()
				var preview = cs._calc_hit_damage(card, enemy)
				var before = run.stats_cards_played
				cs._play_card(card, enemy if card.target == "enemy" else null)
				while cs.Flow.pick(cs) != "":
					var choices = cs.Flow.options(cs,cs.Flow.pick(cs))
					cs._choose_card(choices.front())
				if run.stats_cards_played != before + (2 if card.has("play_top") else 1):
					errors.append("Cannot play " + id)
				else:
					played += 1
				if card.has("bonus_if") and enemy.max_hp - enemy.hp != preview:
					errors.append("Preview mismatch for " + id)
				await process_frame
		cs.stop_combat()
		run.deck.clear()
		for id in cards:
			run.deck.append(gd.make_card_instance(id, run.deck.size() % 2 == 0))
		run.save_run({"screen": "map"})
		run.deck.clear()
		run.load_saved_run()
		for i in cards.size():
			if i >= run.deck.size() or run.deck[i].id != cards[i] or run.deck[i].upgraded != (i % 2 == 0):
				errors.append("Save mismatch for " + cards[i])
		print(hero, " ", builds)
	if played != 680 or art.size() != 340:
		errors.append("Unexpected totals")
	print("Played ", played, " variants. Art paths ", art.size(), ". Errors ", errors)
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(2.0).timeout
	quit(0 if errors.is_empty() else 1)
