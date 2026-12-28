extends RefCounted

# Integration checks exercise the live card and enemy paths in the same
# disposable project as the solver. Assertions fail the worker.
static func run_all(bot):
	var s = bot.state
	var f = bot.combat
	var r = bot.run
	var cfg := {"nodes":5000, "depth":18, "turns":1, "goal":"damage"}
	var choose = bot.Solver.new(s,cfg)
	var tests := []
	# Rank real opening gifts independently of their position on the screen.
	var gifts = load("res://scripts/core/GuardianGifts.gd")
	for hero in ["tiger", "wolf", "chimp", "anteater"]:
		r.start_new_run(hero, r.LEVELS.find("Slayer"))
		var options: Array = gifts.catalog("Kazi")
		var expected := ["carve", "tusk_charm", "ancient_footprints", "light",
			"ivory_wall", "golden_seed", "plains_charge"]
		expected.insert({"wolf":2, "chimp":2, "anteater":7}.get(hero, 1), "cursed_fang")
		options.reverse()
		options.sort_custom(func(a,b): return bot._blessing_score(a) > bot._blessing_score(b))
		assert(options.map(func(g): return g.id) == expected)
		for i in range(1, options.size()):
			assert(bot._blessing_score(options[i-1]) > bot._blessing_score(options[i]))
	r.act_index = 1
	assert(bot._blessing_score({"id":"echo","edit":"echo"}) == 18)
	assert(bot._blessing_score({"id":"obsidian_crown","relic":"obsidian_crown"}) == 21)
	tests.append("Kazi blessing preferences and later-act scoring")

	bot._scenario("tiger",["lioness_scout","caracal_leaper"],["tiger_strike","tiger_strike","tiger_defend"],[])
	var cp = s.checkpoint()
	assert(cp.state.players[0].run.has("map_rows") and cp.state.discovery.has("seen_cards"))
	var result = choose.solve()
	var brute = bot.Solver.new(s,cfg)
	brute.memo_enabled = false
	var all_paths = brute.solve()
	assert(result.complete and result.best == all_paths.best and result.roots == all_paths.roots)
	assert(result.cache_hits > 0 and result.nodes < all_paths.nodes and result.roots.size() == 6)
	assert(result.best.damage == 12)
	assert(cp == s.checkpoint())
	tests.append("all card orders, targeting and memoization against brute force")
	var limited = bot.Solver.new(s,{"nodes":2,"depth":1,"turns":1,"goal":"balanced"}).solve()
	assert(not limited.complete and limited.nodes <= 2 and s.checkpoint() == cp)
	tests.append("budget cutoff restores root")

	bot.set_meta("searching",true)
	# Corrupt every level of the public state after taking a snapshot.
	r.map_rows[0][0].type = "changed"
	r.deck[0].cost = 99
	r.gold = -50
	r.potions.clear()
	f.hand.clear()
	f.enemies[0].moves.clear()
	s.profile.seen_cards.clear()
	s.resume(bytes_to_var(var_to_bytes(cp)))
	assert(s.checkpoint() == cp and r.deck[0].cost != 99 and not r.potions.is_empty())
	tests.append("binary round trip, nested isolation, map and inventory")

	bot._scenario("tiger",["boss_lion_emperor"],["predator_stance","tiger_defend","tiger_trunk_splitter","tiger_heavy_paws"],[])
	for i in 3: f._play_card(f.hand.front(),null)
	var prowl_setup = s.checkpoint()
	assert(f.energy == 0 and f._can_play_card(f.hand.front()))
	var pounce = choose.solve()
	assert(pounce.complete and pounce.best.damage == 26 and s.checkpoint() == prowl_setup)
	f._play_card(f.hand.front(), f.enemies.front())
	s.resume(bytes_to_var(var_to_bytes(prowl_setup)))
	assert(f._play_cost(f.hand.front()) == 0 and f.player_view.get_status("twin_fangs") == 1)
	tests.append("Prowl, Twin Fangs and zero-Energy attack checkpoint")

	for hero in bot.BUILDS:
		bot._scenario(hero,["boss_lion_emperor"],[],[])
		f.player_view.gain_block(100)
		f.player_view.add_status("pack",2)
		f.player_view.add_status("climb",3)
		f.player_view.climb_dodge_pct = 50
		f.draw_pile.clear()
		f.discard_pile = r.deck.duplicate(true)
		var original = s.checkpoint()
		var after := {}
		for i in 2:
			choose.apply({"kind":"end"})
			assert(f.turn_number == 2 and not f.hand.is_empty())
			if i == 0: after = s.checkpoint()
			else: assert(after == s.checkpoint())
			s.resume(original)
			assert(original == s.checkpoint())
	tests.append("all nine heroes, enemy intents, random effects and reshuffles")

	bot._scenario("tiger",["boss_lion_emperor"],["constellation"],["oracles_mirror"])
	f.energy = 8
	for i in 9: f.hand.append(bot.data.make_card_instance("tiger_defend"))
	f._play_card(f.hand[0],null)
	assert(f._guardian_state.has("reserve"))
	var generated = s.checkpoint()
	f._play_card(f.hand[0],null)
	s.resume(generated)
	assert(s.checkpoint() == generated)
	tests.append("generated card batches and overflow reserve")

	var policy = bot.config.policy
	bot.config.policy = "heuristic"
	for id in ["great_forge","constellation","rewrite_fate","lantern_fox","aurora","eternal_garden"]:
		bot._scenario("tiger",["boss_lion_emperor"],[id],[])
		var original = s.checkpoint()
		var move = bot._best_card_move()
		assert(not move.is_empty() and move.card.id == id, "Bot ignored "+id)
		assert(original == s.checkpoint(), "Scoring changed combat state")
		if id in ["great_forge","constellation","rewrite_fate"]:
			f._play_card(move.card,move.target)
			var follow = bot._best_card_move()
			assert(not follow.is_empty() and follow.card.id in bot.data.CARDS[id].summon)
	bot._scenario("tiger",["boss_lion_emperor"],["owls_reflection"],[])
	assert(bot._best_card_move().is_empty())
	f.discard_pile.append(bot.data.make_card_instance("tiger_strike"))
	assert(bot._best_card_move().card.id == "owls_reflection")
	bot._scenario("tiger",["boss_lion_emperor"],["coal_cuirass"],[])
	f.draw_pile = bot._cards(["first_light","ivory_wall"])
	assert(bot._best_card_move().card.id == "coal_cuirass")
	bot.config.policy = policy
	tests.append("legendary setups, generated follow-ups and discard prerequisites")

	bot._scenario("anteater",["boss_lion_emperor"],[],[])
	var threshold = bot._draft_threshold()
	for act in bot.data.ACTS.size():
		r.act_index = act
		assert(r.living_deck_gain() == 3 and bot._draft_threshold() == threshold)
	r.relics.erase("living_deck")
	assert(bot._draft_threshold() > threshold)
	tests.append("Living Deck pickup value")

	bot._scenario("tiger",["boss_lion_emperor"],[],[])
	var seed_card = bot.data.make_card_instance("ancient_seed")
	seed_card.growth = 4
	seed_card.opening = true
	r.deck.append(seed_card)
	f.start_combat(["boss_lion_emperor"],"boss")
	var growing = s.checkpoint()
	f._play_card(f.hand.filter(func(c):return c.id=="ancient_seed").front(),null)
	assert(r.deck.back().id == "young_sapling")
	s.resume(growing)
	assert(s.checkpoint() == growing and r.deck.back().growth == 4)
	tests.append("permanent deck evolution rollback")

	bot._scenario("tiger",["boss_lion_emperor"],["tiger_strike"],[])
	f.enemies[0].hp = 1
	var phase = s.checkpoint()
	f._play_card(f.hand[0],f.enemies[0])
	assert(not f.combat_over and f.enemies[0].get_reserve_hp() == 0)
	s.resume(phase)
	assert(s.checkpoint() == phase and f.enemies[0].get_reserve_hp() > 0)
	tests.append("Emperor phase transition")

	bot._scenario("tiger",["lioness_scout"],["tiger_strike"],["golden_seed"])
	r.recruit_cub(20)
	f.start_combat(["lioness_scout"],"combat")
	f.hand = bot._cards(["tiger_strike"])
	f.enemies[0].hp = 1
	var victory = s.checkpoint()
	f._play_card(f.hand[0],f.enemies[0])
	assert(f.combat_over and r.gold == victory.state.players[0].run.gold + 5 and r.relic_counters.golden_seed == 5)
	s.resume(victory)
	f._receive_party_damage(22,true)
	assert(r.cub_hp == 0)
	f._receive_party_damage(999,true)
	f._check_combat_end()
	assert(f.combat_over and f.player_view.dead)
	s.resume(victory)
	await bot.process_frame
	await bot.process_frame
	assert(s.checkpoint() == victory and not bot.game._end_modal.visible)
	tests.append("speculative victory, loss, companion and delayed signal isolation")

	bot._scenario("eagle",["boss_lion_emperor"],["eagle_loose_quill","eagle_strike","eagle_strike"],["sky_ring"])
	var multi = bot.Solver.new(s,{"nodes":4000,"depth":10,"turns":2,"goal":"balanced"}).solve()
	assert(multi.turns_reached == 2)
	var before = s.checkpoint()
	var replay := {}
	for i in 2:
		for a in multi.best.line: choose.apply(a)
		if i == 0: replay = s.capture(true)
		else: assert(s.capture(true) == replay)
		s.resume(before)
	tests.append("multi-turn principal line replay")
	var sampled := {"search":"uct","nodes":150,"turns":2,"depth":8,"goal":"balanced","seed":175}
	var first = bot.Solver.new(s,sampled).solve()
	var again = bot.Solver.new(s,sampled).solve()
	assert(not first.complete and first.nodes <= 150 and first.roots == again.roots and s.checkpoint() == before)
	tests.append("repeatable Monte Carlo rollouts")

	bot.set_meta("searching",false)
	for room in ["blessing","map","event","shop","rest","reward"]:
		bot.game._on_hero_chosen("tiger",1)
		match room:
			"map": bot.game._open_map()
			"event":
				r.add_relic("hushbell")
				r.mystery_chests.assign([false])
				bot.game._on_map_node_selected({"type":"event"})
			"shop","rest": bot.game._on_map_node_selected({"type":room})
			"reward": bot.game._on_combat_won("elite")
		var frozen = s.checkpoint()
		assert(frozen.room.screen == room)
		r.rng.randi()
		r.gold = -10
		s.resume(frozen)
		assert(s.checkpoint() == frozen,"Failed room checkpoint "+room)
	tests.append("all campaign room types")

	bot.config.allies = []
	bot._scenario("anteater", ["royal_lion_guard"], ["anteater_shale_coat","anteater_shale_coat","bramble_clay","anteater_strike"], [])
	var fusion = bot.Solver.new(s,cfg)
	var original_pair = s.checkpoint()
	var fuse = fusion.actions().filter(func(a):return a.kind == "fuse").front()
	fusion.apply(fuse)
	assert(f.hand.size() == 3 and f.hand[0].draw == 2 and f.hand[0].block == 19 and not f.hand[0].get("exhaust",false))
	s.resume(original_pair)
	f._play_card(f.hand[2],null)
	var pending = s.checkpoint()
	var options = fusion.actions()
	assert(options.size() == 3 and options.all(func(a):return a.kind == "pick"))
	fusion.apply(options[2])
	assert(f.exhaust_pile.back().id == "anteater_strike")
	s.resume(pending)
	assert(fusion.actions() == options and s.checkpoint() == pending)
	tests.append("pending pile choices and optional fusion survive solver restores")

	bot._scenario("shark", ["royal_lion_guard"], ["serrated_bite","shark_taste_of_iron","shark_strike","shark_taste_of_iron","dazed"], [])
	f._play_card(f.hand[0], f.enemies[0])
	assert(f.Flow.pick(f) == "")
	f._play_card(f.hand[0], null)
	var before_bite = s.checkpoint()
	assert(f.Flow.pick(f) == "transform_hand")
	f._choose_card(0)
	f._play_card(f.hand[1], null)
	var second_bite = s.checkpoint()
	f._choose_card(1)
	assert(f.hand[0].damage == 0 and f.hand[1].damage == 0)
	var pre_bite_hp = f.enemies[0].hp
	var pre_bite_hand = f.hand.size()
	f._play_card(f.hand[0], f.enemies[0])
	assert(f.enemies[0].hp == pre_bite_hp and f.hand.size() == pre_bite_hand)
	assert(f.hand[0].damage == 1 and f.exhaust_pile.back().damage == 1 and f.Flow.next_bite_damage(f) == 1)
	s.resume(second_bite)
	assert(f.Flow.next_bite_damage(f) == 0 and f.hand[0].damage == 0)
	s.resume(before_bite)
	assert(f.Flow.next_bite_damage(f) == 0 and f.hand[0].id == "shark_strike")
	tests.append("Bite play scaling and pending Transform survive solver restores")

	bot._scenario("shark", ["royal_lion_guard"], ["shark_dredge","shark_strike","shark_defend"], [])
	for i in 12:
		var item = f.Flow.make_bite(f)
		item.damage += i
		f.exhaust_pile.append(item)
	var before_dredge = s.checkpoint()
	f._play_card(f.hand[0], null)
	assert(f.hand.size() == 10 and f.draw_pile.is_empty() and f.exhaust_pile.back().id == "shark_dredge")
	var after_dredge = s.checkpoint()
	s.resume(before_dredge)
	f._play_card(f.hand[0], null)
	assert(s.checkpoint() == after_dredge)
	tests.append("Dredge restores its random sample without replacement")

	_policy_checks(bot)
	tests.append("draft payoffs, visible information and conditional hand decisions")

	# A Shark left with only Taste of Iron cannot attack. Sun Vessel and
	# Resting Stone used to outgrow the enemy's damage forever (2306782068).
	bot._scenario("shark", ["royal_lion_guard"], ["shark_taste_of_iron"],
		["sun_vessel", "resting_stone", "second_sunrise"])
	f.draw_pile.clear()
	f.discard_pile.clear()
	f.player_view.gain_block(100)
	choose.apply({"kind":"end"})
	assert(f.turn_number == 2 and f._guardian_state.get("stalled_rounds", 0) == 0)
	for i in 9: choose.apply({"kind":"end"})
	assert(f.enemies[0].get_status("ritual") == 0)
	var stalled = s.checkpoint()
	choose.apply({"kind":"end"})
	assert(f.enemies[0].get_status("ritual") == 1)
	s.resume(stalled)
	for i in 60:
		if f.combat_over: break
		choose.apply({"kind":"end"})
	assert(f.combat_over and f.player_view.dead)
	tests.append("Sun Vessel and Resting Stone stalemate ends, even across a checkpoint")

	bot.config.allies = ["chimp","eagle","python"]
	bot._party(["tiger"]+bot.config.allies)
	bot._scenario("tiger",["lioness_scout"],[],[])
	for m in s.party(): m.hand = [m.hand[0]]
	var together = s.checkpoint()
	var party_result = bot.Solver.new(s,cfg).solve()
	assert(party_result.complete and party_result.roots.size() == 5 and s.checkpoint() == together)
	s.resume(together)
	assert(s.checkpoint() == together and f.enemies[0] == f.teammates[2].enemies[0])
	tests.append("four-seat joint turn, shared enemies and private hands")

	for i in 9:
		for member in s.party(): member.player_view.gain_block(100)
		choose.apply({"kind":"end"})
	assert(f.enemies[0].get_status("ritual") == 0)
	f.teammates[2]._receive_party_damage(1,true)
	for member in s.party(): member.player_view.gain_block(100)
	choose.apply({"kind":"end"})
	assert(f._guardian_state.stalled_rounds == 0)
	for i in 10:
		# Healing and losing the same HP again must not restart the clock.
		if i % 2 == 0: f.teammates[2]._heal_player(1)
		else: f.teammates[2]._receive_party_damage(1,true)
		for member in s.party(): member.player_view.gain_block(100)
		choose.apply({"kind":"end"})
	assert(f.enemies[0].get_status("ritual") == 1)
	assert(s.party().all(func(m):return m._guardian_state.stalled_rounds == 10))
	f.enemies[0].receive_damage(1,true)
	choose.apply({"kind":"end"})
	assert(f._guardian_state.stalled_rounds == 0 and f.enemies[0].get_status("ritual") == 1)
	s.resume(together)
	tests.append("one stall count per party, reset only by a new HP low on either side")

	var chimp = f.teammates[0]
	var python = f.teammates[2]
	var enemy = f.enemies[0]
	f.hand = bot._cards(["tiger_strike"])
	# Shared Poison can be doubled and converted to private Block by another player.
	chimp.hand = bot._cards(["python_twins"])
	python.hand = bot._cards(["python_moon+","python_bronze","python_reflect"])
	python._play_card(python.hand[0], null)
	chimp._play_card(chimp.hand[0], enemy)
	f._play_card(f.hand[0], enemy)
	assert(enemy.get_status("poison") == 3)
	var poisoned = s.checkpoint()
	python._play_card(python.hand[0], enemy)
	assert(enemy.get_status("poison") == 3 and python.player_view.block == 3 and python.exhaust_pile.back().id == "python_bronze")
	python._play_card(python.hand[0], enemy)
	assert(enemy.get_status("poison") == 6)
	s.resume(poisoned)
	assert(s.checkpoint() == poisoned and python.player_view.get_status("emerald_moon") == 1)
	tests.append("Antivenom, Emerald Moon and Distill use shared Poison and survive restore")
	python.hand = bot._cards(["python_vortex"])
	python.run_state.deck.append_array(bot._cards(["python_drop","python_sand"]))
	var spiral = python.hand[0]
	var shield = python._calc_card_block(spiral)
	assert(shield == 4 + 2 * python.run_state.deck.filter(func(c): return c.has("constrict")).size())
	var hp_guard = python.player_view.block
	python._play_card(spiral, enemy)
	assert(python.player_view.block == hp_guard + shield and f.player_view.block == 0)
	s.resume(poisoned)
	assert(s.checkpoint() == poisoned)
	tests.append("Golden Spiral counts only its owner's deck and protects only that hero")

	bot._scenario("tiger", ["lioness_scout","lioness_scout"], [], [])
	python = f.teammates[2]
	python.hand = bot._cards(["python_whirlpool+"])
	python._play_card(python.hand[0], null)
	assert(f.enemies.size() == 2 and f.enemies.all(func(e): return e.get_status("poison") == 2))
	assert(python.exhaust_pile.back().id == "python_whirlpool")
	tests.append("Toxic Whirlpool+ applies 2 Poison to each shared enemy and Exhausts")

	bot.config.allies = ["armadillo","anteater","python"]
	bot._scenario("tiger",["boss_lion_emperor"],[],[])
	var shell = f.teammates[0]
	var anteater = f.teammates[1]
	var colony = anteater.run_state
	colony.act_index = 2
	var initial_hp = colony.max_hp
	colony.add_card_to_deck(bot.data.make_card_instance("grub_hunt"))
	assert(colony.max_hp == initial_hp + 3 and r.living_deck_gain() == 0)
	var snake = f.teammates[2]
	shell.hand = bot._cards(["armadillo_burning_arc"])
	shell._buff_player("plating", 2)
	shell._buff_player("momentum", 3)
	shell._buff_player("crystal", 2)
	anteater.hand = bot._cards(["split_patrol","tongue_snap"])
	snake.hand = bot._cards(["python_constrict","python_veil"])
	var setup = s.checkpoint()
	shell._play_card(shell.hand[0],null)
	anteater._play_card(anteater.hand[0], f.enemies[0])
	anteater._play_card(anteater.hand[0], f.enemies[0])
	assert(anteater.player_view.get_status("ants") == 2)
	snake._play_card(snake.hand[0],f.enemies[0])
	assert(shell.player_view.get_status("plating") == 2 and shell.player_view.get_status("momentum") == 3 and shell.player_view.block == 8)
	assert(f.enemies[0].get_status("constrict") == 6 and snake.player_view.block == 0)
	snake._play_card(snake.hand[0],null)
	assert(snake.player_view.block == 5 and snake.discard_pile.back().block == 9)
	for member in s.party():
		if member != shell: assert(member.player_view.get_status("plating") == 0 and member.player_view.get_status("crystal") == 0)
		if member != anteater: assert(member.player_view.get_status("ants") == 0)
		assert(member.player_view.get_status("strength") == 0 and member.player_view.get_status("dexterity") == 0)
		if member != snake: assert(not member.discard_pile.any(func(card):return card.name == "Silver Scales"))
	var evolved = s.checkpoint()
	f.enemies[0].current_intent = {"type":"attack", "label":"Test", "damage":5, "hits":3}
	for member in s.party(): member.player_view.block = 0
	shell.player_view.add_status("plating", -2)
	var health = s.party().map(func(m):return m.player_view.hp)
	choose.apply({"kind":"end"})
	for i in 4:
		assert(s.party()[i].player_view.hp == health[i] - 9)
	assert(f.enemies[0].get_status("constrict") == 0)
	s.resume(evolved)
	assert(s.checkpoint() == evolved and snake.discard_pile.back().name == "Silver Scales")
	s.resume(setup)
	assert(s.checkpoint() == setup)
	tests.append("co-op Momentum, Plating, Crystal, Colony, Living Deck, private Shed and shared Constrict")
	return tests

static func _policy_checks(bot) -> void:
	var fight = bot.combat
	var foe := ["boss_lion_emperor"]
	# The policy must give a build's defining secondary effects credit
	# even when little or none of the payoff is immediate.
	for pair in [["wolf","wolf_hunt_signal"], ["armadillo","armadillo_jade_harness"],
			["eagle","sky_sovereign"], ["eagle","eagle_tailwind"], ["anteater","dig_in"]]:
		bot._scenario(pair[0], foe, [pair[1]], [])
		bot.theme_cards = [pair[1]]
		if pair[1] == "dig_in":
			# The 2-Energy replay needs an eligible Attack to be worth drafting.
			var unsupported: float = bot._draft_value(fight.hand[0])
			bot.run.deck.append(bot.data.make_card_instance("grub_hunt"))
			assert(bot._draft_value(fight.hand[0]) > unsupported)
		assert(bot._draft_value(fight.hand[0]) > bot._draft_threshold())
	bot.theme_cards = []
	bot._scenario("anteater", foe, ["anteater_shale_coat","anteater_shale_coat"], [])
	bot.run.relics.clear()
	fight._fuse_pair()
	var shield = fight.hand[0]
	fight.draw_pile.clear()
	fight.discard_pile.assign([shield.duplicate(true)])
	fight.energy = 2
	var enemies = fight._living_enemies()
	var loop_score = bot._combat_value(shield, null, enemies, 200, 0.0)
	assert(loop_score < 0.65 and bot._combat_value(shield, null, enemies, 200, 10.0) > 0.65)
	fight.discard_pile.append(bot.data.make_card_instance("anteater_strike"))
	assert(bot._combat_value(shield, null, enemies, 200, 0.0) > loop_score)
	bot._scenario("shark", foe, ["predator_surge"], [])
	bot.run.relics.clear()
	fight.player_view.add_status("submerge", 1)
	fight.draw_pile.clear()
	fight.discard_pile.assign([bot.data.make_card_instance("predator_surge", true)])
	assert(bot._best_card_move().is_empty())
	fight.discard_pile.append(bot.data.make_card_instance("shark_strike"))
	assert(bot._best_card_move().card.id == "predator_surge")
	bot._scenario("eagle", foe, ["eagle_tailwind"], [])
	bot.run.relics.clear()
	var score := func():
		return bot._combat_value(fight.hand[0], null, fight._living_enemies(), 200, 0.0)
	fight.draw_pile.assign([bot.data.make_card_instance("hurricane_fury")])
	var hidden: float = score.call()
	fight.draw_pile.assign([bot.data.make_card_instance("apex_stoop")])
	assert(is_equal_approx(hidden, score.call()))
	fight._guardian_state.reveal_top = true
	assert(score.call() > hidden)
	bot._scenario("chimp", foe, ["catalyst_brew","venom_dart"], [])
	fight._guardian_state.choices = ["discard_hand"]
	assert(bot._best_pick() == 0)
	fight.hand.front().refund_turn = fight.turn_number
	assert(bot._best_pick() == 1)
	bot._scenario("tiger", foe, ["tiger_track_the_wound"], [])
	bot.run.relics.clear()
	fight.energy = 0
	var unprimed: float = score.call()
	fight.attacks_played_this_turn = 1
	assert(score.call() > unprimed)
	bot._scenario("duo", foe, ["duo_crossfire","duo_lookout_duty"], [])
	assert(bot._sequence_bonus(fight.hand[1], null, 0, 2, 2) >= 4)
	bot._scenario("python", foe, ["python_aurora"], [])
	var without_reserve: float = score.call()
	fight._guardian_state.reserve = [bot.data.make_card_instance("python_bend")]
	assert(score.call() > without_reserve)
	bot._scenario("shark", foe, ["shark_taste_of_iron","shark_bite"], [])
	var no_target: float = score.call()
	fight.hand.append(bot.data.make_card_instance("shark_strike"))
	assert(score.call() > no_target)
