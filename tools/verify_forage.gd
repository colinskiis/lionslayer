extends SceneTree

# Run through tools/verify.py with disposable profiles.
var run
var data
var fight
var failures := 0

func _initialize() -> void:
	call_deferred("_check")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _check() -> void:
	run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		push_error("Run python3 tools/verify.py to isolate profiles.")
		quit(2)
		return
	root.get_node("AudioManager").muted = true
	data = root.get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	fight = main._combat_screen
	main._show_screen(fight)
	run.start_new_run("anteater")
	var deck: Array = run.deck.duplicate(true)
	var hp: int = run.max_hp
	_check_living_deck()
	_check_hand_exhaust()
	_check_top_exhaust()
	_check_replay()
	_check_compression()
	_check_colony()
	_check_ant_costs()
	_check_all_ants()
	_check_powers()
	check(run.deck == deck and run.max_hp == hp, "Temporary cards changed Living Deck or the permanent deck")
	fight.stop_combat()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(2.0).timeout
	print("Forage and Colony · %d failures" % failures)
	quit(int(failures > 0))

func _check_living_deck() -> void:
	var permanent = run.deck.duplicate(true)
	var before = [run.hp, run.max_hp]
	fight.start_combat(["royal_lion_guard"], "combat")
	var pile: Array = fight.hand + fight.draw_pile
	var merge_ids := ["tunnel_rush", "anteater_shale_coat", "anteater_moss_mantle"]
	var ants := pile.filter(func(c): return c.has("fuse")).map(func(c): return c.id)
	check(pile.size() == 12 and ants.size() == 4, "Expected three starter Ants and one temporary copy")
	for id in merge_ids:
		check(permanent.filter(func(c): return c.id == id and c.has("fuse")).size() == 1, "Missing starting " + id)
		check(ants.count(id) in [1, 2], "Unexpected combat count for " + id)
	run.deck.assign([data.make_card_instance("anteater_shale_coat", true)])
	for i in 2:
		fight.start_combat(["royal_lion_guard"], "combat")
		check(fight.hand.size() == 2 and fight.hand.all(func(c): return c.upgraded), "Living Deck should copy the upgrade once per combat")
		check(not is_same(fight.hand[0], fight.hand[1]), "Living Deck shared the same card instance")
		fight._fuse_pair()
		check(fight.hand.size() == 1 and fight.hand[0].block == 23, "Temporary Ant failed to merge")
		check(run.deck.size() == 1 and run.deck[0].block == 9, "Merge changed permanent deck")
	run.relics.erase("living_deck")
	fight.start_combat(["royal_lion_guard"], "combat")
	check(fight.hand.size() == 1, "Missing Living Deck still made a copy")
	run.relics.append("living_deck")
	run.deck.assign([data.make_card_instance("anteater_defend")])
	fight.start_combat(["royal_lion_guard"], "combat")
	check(fight.hand.size() == 1, "Living Deck copied a non-Ant")
	check([run.hp, run.max_hp] == before, "Temporary cards changed HP")
	run.deck.assign(permanent)

func _start() -> void:
	fight.start_combat(["boss_lion_emperor", "royal_lion_guard"], "boss")
	fight.hand.clear()
	fight.draw_pile.clear()
	fight.discard_pile.clear()

func _give(id: String, plus := false) -> Dictionary:
	var card: Dictionary = data.make_card_instance(id, plus)
	fight.hand.append(card)
	return card

func _check_hand_exhaust() -> void:
	_start()
	fight.energy = 4
	fight._play_card(_give("anteater_taproot"), null)
	var clay := _give("bramble_clay")
	check(not fight._can_play_card(clay), "Bramble Clay needs another card to Exhaust")
	var payment := _give("mound_rake")
	var claw := _give("anteater_strike")
	fight._play_card(clay, null)
	check(fight.Flow.pick(fight) == "exhaust_hand" and fight._end_turn_btn.disabled, "Missing Exhaust choice")
	fight._choose_card(2)
	check(fight.exhaust_pile.is_empty() and fight.hand.size() == 2, "Invalid Exhaust index removed a card")
	fight._choose_card(0)
	check(fight.hand == [claw] and fight.exhaust_pile == [payment], "Wrong hand card exhausted")
	check(fight.player_view.block == 13, "Bramble Clay and Taproot should both grant Block")
	var hunt = data.make_card_instance("grub_hunt")
	var defend = data.make_card_instance("anteater_defend")
	fight.draw_pile.assign([hunt, defend])
	fight._play_card(_give("hollow_log"), null)
	check(fight.hand == [claw, defend, hunt], "Hollow Log must draw before choosing")
	fight._choose_card(2)
	var dig := _give("dig_in")
	check(dig.cost == 2 and fight.energy == 2, "Taproot and Bramble Clay should leave exactly enough Energy for Dig In")
	fight._play_card(dig, null)
	check(fight.Flow.pick(fight) == "play_exhaust" and fight.Flow.options(fight, "play_exhaust") == [1], "HP costs must not be bypassed by Dig In")
	var guard = fight.enemies[1]
	var before: int = guard.hp
	fight._choose_card(0)
	check(guard.hp == before and fight.Flow.pick(fight) == "play_exhaust", "Invalid replay consumed the choice")
	fight._choose_card(1)
	check(guard.hp == before - 6 and fight.energy == 0, "Dig In should replay the chosen Attack for free against lowest HP")
	check(fight.player_view.block == 19 and fight.exhaust_pile.size() == 2, "Replayed Attack should Exhaust once")
	fight.energy = 1
	var upgraded := _give("dig_in", true)
	check(upgraded.cost == 1 and not fight._can_play_card(upgraded), "Dig In+ should reject spent Attacks even with enough Energy")

func _check_top_exhaust() -> void:
	_start()
	fight._play_card(_give("anteater_taproot", true), null)
	var a = data.make_card_instance("grub_hunt")
	var b = data.make_card_instance("anteater_strike")
	var c = data.make_card_instance("anteater_defend")
	var d = data.make_card_instance("mound_rake")
	fight.draw_pile.assign([a, b, c, d])
	fight._play_card(_give("anteater_sniff_it_out"), null)
	check(fight.hand == [d, c] and fight.exhaust_pile == [b, a], "Sniff It Out must draw two then Exhaust the next two in order")
	check(fight.player_view.block == 10, "Taproot+ should trigger once for each top card")
	var meal = data.make_card_instance("root_supper")
	fight.draw_pile.append(meal)
	var before: int = fight.enemies[1].hp
	fight._play_card(_give("split_the_mound"), null)
	check(fight.enemies[1].hp == before - 5, "Split the Mound should deal 5 damage")
	check(fight.exhaust_pile == [b, a, meal] and fight.player_view.block == 15, "Split the Mound should Exhaust once per play")
	fight.energy = 2
	var soil := _give("anteater_rich_soil")
	var boss = fight.enemies[0]
	var guard = fight.enemies[1]
	var boss_hp: int = boss.hp
	var guard_hp: int = guard.hp
	check(fight._calc_hit_damage(soil, boss) == 12, "Rich Soil preview missed the Exhaust pile")
	fight._play_card(soil, null)
	check(boss.hp == boss_hp - 12 and guard.hp == guard_hp - 12, "Rich Soil bonus should hit all enemies")

func _check_replay() -> void:
	_start()
	var guard = fight.enemies[1]
	fight._play_card(_give("anteater_full_larder"), null)
	fight.draw_pile.append(data.make_card_instance("anteater_strike"))
	fight._play_card(_give("split_the_mound"), null)
	var before: int = guard.hp
	fight.exhaust_pile.append(data.make_card_instance("grub_hunt", true))
	fight.exhaust_pile.append(data.make_card_instance("mound_rake"))
	fight.exhaust_pile.append(data.make_card_instance("root_supper"))
	for expected in [9, 15, 15]:
		fight._commit_end_turn()
		fight._start_player_turn()
		check(guard.hp == before - expected, "Full Larder must replay the most recent eligible Attack only once")
		check(fight.energy == fight.max_energy and fight.exhaust_pile.size() == 4, "Full Larder consumed Energy or changed the pile size")

func _check_compression() -> void:
	for plus in [false, true]:
		_start()
		fight._play_card(_give("anteater_taproot"), null)
		var feast := _give("feast_below", plus)
		check(feast.cost == 1, "Feast Below should cost 1 Energy")
		var other := _give("anteater_defend")
		var claw := _give("anteater_strike")
		var matching = data.make_card_instance("anteater_strike")
		if plus:
			fight.draw_pile.append(matching)
		else:
			check(not fight._can_play_card(feast), "Feast Below requires a pair")
			fight.hand.append(matching)
		fight._play_card(feast, null)
		check(fight.Flow.pick(fight) == "compress" and fight.Flow.options(fight, "compress") == [1], "Feast Below should offer one choice per pair after drawing")
		fight._choose_card(1)
		check(fight.hand.size() == 2 and fight.hand.front() == other, "Combining a pair changed another card")
		var copy: Dictionary = fight.hand.back()
		check(copy.id == claw.id and copy.upgraded and copy.cost == 0 and copy.damage == 9, "Combined card must be upgraded and free")
		check(fight.exhaust_pile == [feast, claw, matching] and fight.player_view.block == 9, "Feast Below and both originals should Exhaust")
		check(not claw.upgraded and not matching.upgraded, "Compression mutated an original")

func _check_colony() -> void:
	_start()
	var card := _give("tunnel_rush", true)
	var enemy = fight.enemies[0]
	var before: int = enemy.hp
	for i in 8:
		fight._play_card(card, enemy)
		check(fight.discard_pile.size() == mini(i + 2, 7), "Tunnel Ants must stop at six added copies")
		if i < 7:
			var next: Dictionary = fight.discard_pile.pop_front()
			check(next.upgraded and not is_same(next, card), "Ants should create independent upgraded copies")
			card = next
			fight.hand.append(card)
	check(enemy.hp == before - 64, "Tunnel Ants copies did not preserve damage")
	fight._play_card(_give("anteater_shale_coat"), null)
	fight._play_card(_give("anteater_moss_mantle"), null)
	check(fight.discard_pile.size() == 11 and fight.player_view.block == 7 and fight.player_view.get_status("ants") == 6, "Replicating Ants should have independent limits and effects")
	_start()
	fight._play_card(_give("tunnel_rush"), fight.enemies[0])
	check(fight.discard_pile.size() == 2, "Replication limit carried over to the next fight")

func _check_ant_costs() -> void:
	var costs := {"clay_wall":17, "tongue_snap":12, "colony_quake":26, "homeward_hook":18,
		"soldier_swarm":33, "anteater_ground_slam":13, "anteater_fault_shield":27,
		"anteater_stone_charge":23, "anteater_ancient_grove":40}
	for id in costs:
		_start()
		var card := _give(id)
		check(card.ant_cost == 3 and card.get("block", card.get("damage")) == costs[id], "Ant card values " + id)
		var enemy = fight.enemies[0] if card.target == "enemy" else null
		fight.player_view.add_status("ants", -1)
		fight._refresh_all_ui()
		check(not fight._hand_widgets[0]._ant_badge.affordable and not fight._can_play_card(card), "Missing cost warning " + id)
		fight._play_card(card, enemy)
		check(fight.hand == [card] and fight.energy == 3 and fight.player_view.get_status("ants") == 2, "Unaffordable play " + id)
		fight.player_view.add_status("ants", 1)
		fight._play_card(card, enemy)
		check(fight.hand.is_empty() and fight.energy == 3 - card.cost and fight.player_view.get_status("ants") == 0, "Exact payment " + id)
	_start()
	fight.player_view.add_status("twin_fangs", 1)
	fight.player_view.add_status("ants", 3)
	var before: int = fight.enemies[0].hp
	fight._play_card(_give("colony_quake"), null)
	check(fight.enemies[0].hp == before - 52 and fight.player_view.get_status("ants") == 3, "Repeat should pay Ants once")
	_start()
	fight._play_card(_give("anteater_stone_charge"), fight.enemies[0])
	var replay := _give("dig_in")
	check(not fight._can_play_card(replay), "Exhaust replay must require Ants")
	fight.player_view.add_status("ants", 3)
	fight._play_card(replay, null)
	fight._choose_card(0)
	check(fight.player_view.get_status("ants") == 0 and fight.energy == 0 and fight.hand.is_empty(), "Replay costs Ants once")

func _check_all_ants() -> void:
	for id in ["overrun", "living_fortress"]:
		check(id in data.get_reward_card_pool("anteater", "uncommon") and id not in data.get_reward_card_pool("wolf"), "Wrong pool " + id)
		for plus in [false, true]:
			_start()
			var card := _give(id, plus)
			var player = fight.player_view
			var enemy = fight.enemies[0]
			var target = enemy if id == "overrun" else null
			player.add_status("ants", -3)
			fight._refresh_all_ui()
			var badge = fight._hand_widgets[0]._ant_badge
			check(badge._number.text == "X" and not badge.affordable and not fight._can_play_card(card), "Empty X-Ant badge " + id)
			fight._play_card(card, target)
			check(fight.energy == 3 and fight.hand == [card], "Zero Ants should prevent " + id)
			player.add_status("ants", 1)
			check(fight._can_play_card(card) and not fight.Flow.eligible(card), "X-Ant eligibility " + id)
			player.add_status("ants", 12)
			player.add_status("strength" if target else "dexterity", 2)
			var expected := 13 * (4 if plus else 3) + 2
			var dmg: int = fight._calc_hit_damage(card, target)
			var blk: int = fight._calc_card_block(card)
			check((dmg if target else blk) == expected and player.get_status("ants") == 13, "X-Ant preview " + id)
			check(data.get_card_description_bbcode(card, dmg, blk).contains("%d total" % expected), "Missing total " + id)
			var hp: int = enemy.hp
			var armor: int = player.block
			fight._play_card(card, target)
			check((hp - enemy.hp if target else player.block - armor) == expected, "X-Ant result " + id)
			check(fight.energy == 2 and player.get_status("ants") == 0 and not card.has("ants_paid"), "X-Ant payment " + id)
			player.add_status("ants", 2)
			check((fight._calc_hit_damage(card, target) if target else fight._calc_card_block(card)) == (10 if plus else 8), "X payment leaked into next play " + id)
	_start()
	fight.player_view.add_status("twin_fangs", 1)
	var foe = fight.enemies[0]
	var before: int = foe.hp
	fight._play_card(_give("overrun"), foe)
	check(foe.hp == before - 18 and fight.player_view.get_status("ants") == 0, "Repeated Overrun should use the same payment")
	_start()
	run.relics.append("oracles_mirror")
	fight._play_card(_give("living_fortress"), null)
	run.relics.erase("oracles_mirror")
	check(fight.player_view.block == 18 and fight.player_view.get_status("ants") == 0, "Mirrored Fortress should use the same payment")

func _check_powers() -> void:
	check("anteater_moss_mantle" in data.get_reward_card_pool("anteater","common"), "Moss Ants should be common")
	check("twin_talons" in data.get_reward_card_pool("anteater","common"), "Twin Talons should be common")
	for plus in [false, true]:
		_start()
		var level := 2 if plus else 1
		check(data.make_card_instance("anteater_full_larder", plus).cost == 3 - level, "Full Larder cost")
		check(data.make_card_instance("deep_roots", plus).cost == 2, "Deep Roots should cost 2 Energy")
		fight._play_card(_give("deep_roots", plus), null)
		for i in 6: fight.draw_pile.append(data.make_card_instance("anteater_strike"))
		fight.Flow.exhaust(fight, data.make_card_instance("root_supper"))
		fight.Flow.exhaust(fight, data.make_card_instance("root_supper"))
		check(fight.hand.size() == level, "Deep Roots should draw on just the first Exhaust")
		fight._commit_end_turn()
		fight._start_player_turn()
		fight.hand.clear()
		for i in 2: fight.draw_pile.append(data.make_card_instance("anteater_strike"))
		fight._play_card(_give("anteater_berry_pouch"), null)
		check(fight.hand.size() == level, "Deep Roots should refresh next turn")

		_start()
		var before: int = fight.player_view.hp
		var strength := 3 if plus else 2
		var healing := 5 if plus else 4
		fight._play_card(_give("bloodlust", plus), null)
		fight._play_card(_give("blood_pact", plus), null)
		for i in 2:
			var attack := _give("anteater_crimson_hooks")
			var target = fight.enemies[1]
			var hp_before: int = target.hp
			var preview: int = fight._calc_hit_damage(attack, target)
			fight._play_card(attack, target)
			check(preview == 8 + strength and target.hp == hp_before - preview, "Bloodlust preview and damage should agree")
		check(fight.player_view.get_status("strength") == strength and run.hp == before - 6, "Bloodlust should trigger once")
		fight._commit_end_turn()
		check(run.hp == before - 6 + healing and fight.player_view.hp == run.hp, "Blood Pact should heal once")
		fight._start_player_turn()
		var paid: int = run.hp
		fight._lose_hero_hp(2)
		run.hp = fight.player_view.hp
		fight._commit_end_turn()
		check(run.hp == paid - 2 and fight.player_view.get_status("strength") == strength, "Other HP loss should not count")
