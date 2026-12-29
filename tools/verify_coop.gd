extends "res://tools/playtest_campaign.gd"

# Run in isolated test projects via verify_coop.py.
var host := OS.get_environment("LS_ROLE") == "host"
var count := OS.get_environment("LS_COUNT").to_int()
var slot := OS.get_environment("LS_SLOT").to_int()
var ip := OS.get_environment("LS_IP")
var main
var net
var quick_host := not OS.get_environment("LS_TEST_BIN").is_empty()
var online := quick_host or not OS.get_environment("LS_RELAY_URL").is_empty()
var campaign := not OS.get_environment("LS_CAMPAIGN").is_empty()
var screen
var session := 0

func _initialize() -> void:
	call_deferred("_test")

func _prepare_opener(test_balance: bool) -> void:
	var gifts = load("res://scripts/core/GuardianGifts.gd")
	if not host:
		# Force an edited card, a growing card and a generator into the
		# guest opener to exercise the real LAN action and save paths.
		var seed = root.get_node("GameData").make_card_instance("ancient_seed")
		gifts.Cards.etch(seed,"block",5)
		seed.growth = 4
		seed.opening = true
		run.add_card_to_deck(seed)
		var stars = root.get_node("GameData").make_card_instance("constellation")
		stars.opening = true
		run.add_card_to_deck(stars)
		if count == 3 and slot == 1:
			run.add_relic("hidden_path")
			run.add_relic("hushbell")
			run.add_relic("reed_trial")
			run.set_relic_counter("reed_trial",1)
			run.add_relic("kings_weakness")
			run.set_relic_counter("kings_weakness",1)
	if slot == 1:
		run.add_relic("cursed_fang")
		if not test_balance:
			run.add_relic("golden_seed")
	if test_balance and count == 2:
		run.deck.clear()
		for id in (["bleed_slash", "bleed_slash"] if host else ["serrated_bite", "shark_coral_cut", "shark_taste_of_iron", "shark_strike", "shark_hunting_run"]):
			run.add_card_to_deck(root.get_node("GameData").make_card_instance(id))
	if test_balance and count == 4 and slot < 3:
		if slot == 1:
			run.add_relic("second_sunrise")
			run.add_relic("foxfire_wick")
		run.deck.clear()
		var openers := [
			["armadillo_overlapping_scales", "armadillo_geode"],
			["split_patrol", "tongue_snap", "feast_below", "anteater_defend", "anteater_defend"],
			["rake_and_run", "bramble_guard", "darting_pounce"],
		]
		for id in openers[slot]:
			var card = root.get_node("GameData").make_card_instance(id)
			if slot in [1, 2]: card.opening = true
			run.add_card_to_deck(card)
		if slot == 1:
			run.add_card_to_deck(root.get_node("GameData").make_card_instance("anteater_shale_coat", true))
		if slot == 2:
			# Mixed deck to check that the host restores Prowl+ from a guest's upgrade.
			run.add_card_to_deck(root.get_node("GameData").make_card_instance("predator_stance", true))
			for i in 2:
				run.add_card_to_deck(root.get_node("GameData").make_card_instance("shielding_dash"))
	if test_balance and slot == 3:
		run.deck.clear()
		run.add_relic("opal_husk")
		for id in ["python_veil","python_moon","python_dew","python_bronze","python_constrict"]:
			var card = root.get_node("GameData").make_card_instance(id, id == "python_moon")
			card.opening = true
			run.add_card_to_deck(card)
	if test_balance and count == 3 and host:
		run.deck.clear()
		for id in ["pack_rush", "alpha_pounce", "wolf_defend", "wolf_defend", "wolf_defend"]:
			run.add_card_to_deck(root.get_node("GameData").make_card_instance(id))
	if test_balance and count == 3 and not host:
		# Give both guests predictable opening hands before the host imports them.
		run.deck.clear()
		if slot == 1:
			run.add_relic("vine_knot")
			for id in ["canopy_leap", "canopy_leap", "canopy_leap", "toxic_spit", "catalyst_brew"]:
				run.add_card_to_deck(root.get_node("GameData").make_card_instance(id))
		else:
			run.add_relic("sky_ring")
			run.add_relic("iron_bracer")
			run.add_relic("watchful_eye")
			for id in ["wind_feather", "eagle_strike", "eagle_strike", "gale_gust", "keen_sight"]:
				run.add_card_to_deck(root.get_node("GameData").make_card_instance(id))

func _connect_pair(again: bool, room := false, test_balance := false) -> void:
	# Three players exercise Explorer and the shared Emperor weakness together.
	var host_level := 0 if count == 3 or campaign else 2
	main._title_screen._select_level(host_level if host and not again else 1)
	if test_balance and count == 3 and host:
		var unlock = root.get_node("Compendium")
		for id in unlock.WOLF_UNLOCK_HEROES: unlock.act2_boss_beaten_heroes[id] = true
	if test_balance and count == 2 and not host:
		var unlock = root.get_node("Compendium")
		for id in unlock.SHARK_UNLOCK_HEROES: unlock.act1_boss_beaten_heroes[id] = true
	if test_balance and count == 4:
		var unlock = root.get_node("Compendium")
		for id in unlock.ARMADILLO_UNLOCK_HEROES: unlock.act3_boss_beaten_heroes[id] = true
		for id in unlock.ANTEATER_UNLOCK_HEROES: unlock.act2_boss_beaten_heroes[id] = true
	if slot in [2, 3]:
		var comp = root.get_node("Compendium")
		if test_balance and slot == 3: comp.slayer_victory = true
		var required = comp.DUO_UNLOCK_HEROES if slot == 2 else comp.ARMADILLO_UNLOCK_HEROES
		for id in required:
			comp.act3_boss_beaten_heroes[id] = true
	if not host and not again and count == 2:
		# On loopback, let the host release its discovery listener first.
		await create_timer(0.45).timeout
	main._title_screen.coop_requested.emit()
	if online:
		net.modes.get_node("online").pressed.emit()
		assert(net.online)
		if quick_host:
			if net.relay_mode == net.RelayMode.DEFAULT:
				net.temporary_btn.pressed.emit()
			assert(net.relay_mode == net.RelayMode.TEMPORARY and not net.relay_url.visible)
		else:
			assert(net.relay_mode == net.RelayMode.DEFAULT and not net.relay_url.visible)
			assert(net._relay_address() == OS.get_environment("LS_RELAY_URL"))
	assert(net.hero == "" and net.host_btn.visible)
	session += 1
	var room_dir := OS.get_environment("LS_ROOM")
	var file := room_dir.path_join("room%d" % session)
	var deadline := Time.get_ticks_msec() + (180000 if campaign else 45000)
	if host:
		net.host_btn.pressed.emit()
		if quick_host:
			assert(not net.quick.process.is_empty() and not net.host_btn.visible)
		if room_dir != "":
			if online:
				while net.room_code.is_empty() and Time.get_ticks_msec() < deadline:
					assert(not net.host_btn.visible, net.info.text)
					await process_frame
			assert(net.room_code.length() == (10 if online else 12), "Invalid room code length")
			if quick_host:
				assert(net.copy_invite.visible and not net.copy_code.visible)
				assert(net._invite_text().ends_with(".trycloudflare.com/v1") and not "/host/" in net._invite_text())
			elif online:
				assert(net.copy_code.visible and net.quick.process.is_empty())
				assert(net._invite_text() == net.room_code + " " + net.default_relay)
			var output := FileAccess.open(file, FileAccess.WRITE)
			output.store_string(net._invite_text() if quick_host else net.room_code)
			output.close()
		while not net.start.visible or net.party_size != count:
			if Time.get_ticks_msec() > deadline:
				push_error("Lobby timed out with %d players" % net.party_size)
				quit(2)
				return
			await process_frame
		assert(not again or net.resume.visible)
		if again:
			net.resume.pressed.emit()
		else:
			assert(net.start.disabled)
	else:
		await create_timer(0.5).timeout
		if room_dir != "":
			while not FileAccess.file_exists(file) or FileAccess.get_file_as_string(file).is_empty():
				await process_frame
			net.address.text = FileAccess.get_file_as_string(file).to_lower()
		elif not again and count == 2 and ip == "127.0.0.1":
			while net.address.text.is_empty():
				await process_frame
			assert(net.address.text == "127.0.0.1")
		else:
			net.address.text = ip
		net.join_btn.pressed.emit()
		if room_dir != "":
			if online:
				while net.room_code.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
			assert(net.room_code.length() == (10 if online else 12), "Invalid room code length")
	if online:
		net.peer.failed.connect(func(reason): print("RELAY END ", reason))
		net.peer.interrupted.connect(func(id, missing): print("CONNECTION ", id, " away=", missing))
	var wanted := ["tiger", "chimp", "duo", "armadillo"][slot] as String
	if test_balance and count == 2 and not host:
		wanted = "shark"
	if test_balance and count == 4:
		wanted = ["armadillo", "anteater", "duo", "python"][slot]
	if test_balance and count == 3:
		wanted = ["wolf", "chimp", "eagle"][slot]
	if not again:
		while not net.lobby.visible or net.party_size < count:
			if Time.get_ticks_msec() > deadline:
				push_error("Hero selection never opened")
				quit(2)
				return
			await process_frame
		if online and session == 1 and slot == 1:
			await _interrupt("LOBBY")
			assert(net.lobby.visible and net.party_size == count)
		assert(net.lobby.ready_button.disabled)
		net.lobby.portraits[wanted].pressed.emit()
		net.lobby.ready_button.pressed.emit()
		if host:
			net.lobby.ready_button.pressed.emit()
			assert(net.start.disabled)
			net.lobby.ready_button.pressed.emit()
			while net.start.disabled: await process_frame
			net.start.pressed.emit()
	while not net.active:
		if Time.get_ticks_msec() > deadline:
			push_error("Could not start co-op")
			quit(2)
			return
		if net.awaiting_new_run and net.start.visible:
			net.start.pressed.emit()
		await process_frame
	assert(net.party_size == count)
	if not again:
		var hero = root.get_node("GameData").HEROES[wanted]
		assert(run.deck.map(func(card): return card.id) == hero.starter_deck)
		assert(run.hp == hero.max_hp and run.max_hp == hero.max_hp)
		if campaign:
			_choose_blessing()
			assert(failure.is_empty(), failure)
			return
		var gifts = load("res://scripts/core/GuardianGifts.gd")
		var blessing = main._blessing_screen
		assert(blessing.guardian_for(run.act_index, blessing.guide_index).giver == "Kazi")
		assert(gifts.matches_giver(blessing.offers, "Kazi"))
		var option = gifts.catalog("Kazi").filter(func(o): return o.id == ("ivory_wall" if host else ("carve" if slot == 1 and not test_balance else "light"))).front()
		# Inject deterministic fixtures after the choice, before automatic map sync.
		blessing.finished.disconnect(main._open_map)
		blessing.finished.connect(_prepare_opener.bind(test_balance), CONNECT_ONE_SHOT)
		blessing.finished.connect(main._open_map)
		blessing._apply_blessing(option)
		if host:
			blessing.preview.accept.pressed.emit()
			assert(run.has_relic("gift_ivory_wall"))
		elif option.id == "carve":
			var base_max = run.max_hp
			blessing.picker._toggle(0)
			blessing.picker._confirm.pressed.emit()
			assert(run.has_relic("ivory_heart") and run.max_hp == base_max + 4 and run.deck[0].upgraded)
		else:
			var initial = run.deck.size()
			var picker = blessing.picker
			for i in initial:
				if picker.eligible(run.deck[i]): picker._toggle(i)
				if picker.selected.size() == 2: break
			picker._confirm.pressed.emit()
			assert(run.has_relic("travel_light"))
		assert(blessing.completed and main._current_screen == main._map_screen)
	while not net.restoring.is_empty(): await process_frame
	assert(run.hero_id == wanted and net.party_ids[net.my_slot] == wanted)
	assert(net.party_names.size() == count and net.party_names[net.my_slot] == "Hunter %d" % (slot+1))
	print("LOBBY PASS ", wanted)
	if room: return
	while not net.voting_open:
		await process_frame
	print("SHARED MAP ", net.checkpoint, " ", run.hero_id, " ", run.floor_num)
	if count == 3:
		assert(not run.can_offer_relic("hushbell") and "hushbell" not in main._shop_screen._relic_pool())
	if count == 4 and test_balance:
		assert(not run.can_offer_relic("second_sunrise") and "second_sunrise" not in main._shop_screen._relic_pool())
	assert(net.at_map and main._map_screen.can_choose)
	assert(run.difficulty == host_level)
	if host:
		await create_timer(0.18).timeout

func _test() -> void:
	run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/") or not OS.get_environment("LS_ROLE") in ["host", "guest"]:
		quit(2)
		return
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(slot)
	net = main.coop
	screen = net.local
	if campaign:
		await _campaign()
		return
	await _connect_pair(false)
	var before_max = run.max_hp
	var before_tusk = run.hp
	var pulses := []
	run.relic_triggered.connect(func(id):
		if id == "golden_seed": pulses.append(id))
	if count == 3:
		assert(run.knows_path() and not run.mystery_chests.is_empty())
		print("SHARED PATH PASS")
	net.point_map(Vector2(145,140), true)
	net.mark_map("pen", Vector2(20,20+30*slot), Vector2(90,20+30*slot))
	await create_timer(0.45).timeout
	assert(run.map_marks.size() == count)
	assert(main._map_screen.ink.pointers.size() == count-1)
	if host:
		net.mark_map("eraser", Vector2(50,20), Vector2(50,20))
	await create_timer(0.55).timeout
	assert(run.map_marks.size() == count + 1)
	await create_timer(0.25).timeout
	if slot == 1: net.mark_map("clear", Vector2.ZERO, Vector2.ZERO)
	await create_timer(0.55).timeout
	assert(run.map_marks.is_empty())
	var options = run.get_available_next_node_ids()
	if online:
		# The host must retain a ballot through a host reconnect.
		if host:
			net.vote(options[0])
			await _interrupt("VOTE")
			assert(net.ballots.get(0) == options[0])
		else:
			while not net.ballots.has(0): await process_frame
		await _barrier("host-vote")
	net.vote("invalid")
	net.vote(options[slot % options.size()])
	if options.size() > 1:
		await create_timer(0.4).timeout
		assert(net.resolving and main._map_screen.ink.highlight in options)
		print("SPLIT VOTE PASS")
	while not net.fighting or not screen.is_player_turn:
		await process_frame
	assert(run.hp == before_tusk - (9 if slot == 1 else 0) and screen.player_view.hp == run.hp)
	# The same unowned relic can enter only one private pool in this room.
	for rid in run.PARTY_RELICS:
		var eligible: bool = not (count == 3 and rid == "hushbell") and (net.checkpoint + rid).hash() % count == net.my_slot
		assert(run.can_offer_relic(rid) == eligible)
		assert((rid in main._shop_screen._relic_pool()) == eligible)
		if not eligible and not run.has_relic(rid):
			run.add_relic(rid)
			assert(not run.has_relic(rid))
	print("PARTY RELIC OFFERS PASS")
	print("FIGHT ", screen.enemies[0].hp, " ", screen.hand.size())
	await _check_fight_pointers()
	var original_hand = screen.hand.duplicate(true)
	var original_energy = screen.energy
	# Keep one player in play while the others check cancellation.
	if not host: await create_timer(0.4).timeout
	screen._end_turn_btn.pressed.emit()
	while not screen.turn_ready: await process_frame
	if not host: await create_timer(1.12).timeout
	assert(screen._end_turn_btn.text == "CANCEL" and not screen._end_turn_btn.disabled)
	screen._end_turn_btn.pressed.emit()
	while not screen.is_player_turn: await process_frame
	assert(screen.hand == original_hand and screen.energy == original_energy and screen.turn_number == 1)
	print("CANCEL TURN PASS")
	if not host:
		for key in ["constellation","lunar_veil","shooting_star","ancient_seed"]:
			var matches = screen.hand.filter(func(card): return card.id == key)
			assert(matches.size() == 1)
			screen._play_card(matches[0],null)
			if online and slot == 1 and key == "constellation":
				assert(net.pending)
				await _interrupt("COMBAT")
			while net.pending: await process_frame
		assert(not screen.hand.any(func(card): return card.id == "solar_flare"))
		assert(run.deck[-2].id == "young_sapling" and run.deck[-2].block == 14)
		print("GENERATED CARDS PASS")
	var asked_skip := false
	var saw_party_status := false
	var turn := 0
	if host:
		while screen.teammates.any(func(m): return m.run_state.stats_cards_played == 0) and net.fighting:
			await process_frame
	while net.fighting:
		await process_frame
		if count == 3 and slot == 1 and screen.victory_active and not asked_skip and screen._banner_label.text == "VICTORY!":
			assert(screen.player_view._rig._anim_state != "roar")
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			screen._input(click)
			asked_skip = true
		if net.status.visible and screen.formation.fighters.size() == count - 1:
			saw_party_status = true
		for node in screen.get_children():
			if node is Label:
				assert(not node.text.begins_with("P1  ") and not node.text.begins_with("P2  "))
		if not screen.is_player_turn or screen.combat_over or net.pending or turn == screen.turn_number:
			continue
		if screen.turn_number == 1 and run.potions.size() > 0:
			var potion = root.get_node("GameData").POTIONS[run.potions[0]]
			screen._execute_potion(0, screen._living_enemies()[0] if potion.target == "enemy" else null)
			continue
		var choice = screen.Flow.pick(screen)
		if not choice.is_empty():
			screen._choose_card(screen.Flow.options(screen, choice).front())
			continue
		var used := false
		for card in screen.hand:
			if screen._can_play_card(card):
				screen._play_card(card, screen._living_enemies()[0] if card.get("target") == "enemy" else null)
				used = true
				break
		if not used:
			turn = screen.turn_number
			print("END ", turn," ", run.hp)
			if host and turn == 1:
				while net.fighting and not screen.teammates.all(func(member): return member.turn_ready):
					await process_frame
				if not net.fighting: break
			screen._on_end_turn_pressed()
			if host and turn == 1:
				for member in [screen] + screen.teammates:
					assert(not member.turn_ready and not member.is_player_turn and member.hand.is_empty())
					member._on_end_turn_pressed()
					assert(not member.is_player_turn)
				print("IMMEDIATE COMMIT PASS")
	if count == 3 and slot == 1:
		assert(asked_skip)
		print("GUEST SKIP PASS")
	assert(saw_party_status)
	print("PARTY STATUS PASS")
	print("REWARD ",run.hp, " cards ", run.stats_cards_played)
	assert(main._current_screen == main._reward_screen and run.stats_cards_played > 0)
	assert(screen.visible and screen.input_blocked and not main._reward_screen._bg_rect.visible)
	assert(main._reward_screen.offer.cards.size() == 3)
	assert(pulses.size() == int(slot == 1))
	if slot == 1:
		assert(run.max_hp == before_max and run.relic_counters.golden_seed == 5)
		print("GUEST VICTORY RELIC PASS")
	var loot = main._reward_screen
	await process_frame
	await process_frame
	assert(not screen.cursors.visible and screen.cursors.pointers.is_empty())
	assert(absf(loot._loot_panel.get_global_rect().get_center().x - loot.get_global_rect().get_center().x) <= 1)
	print("CENTERED SPOILS PASS")
	assert(loot._continue_btn.visible and loot._continue_btn.text == "Skip")
	if host:
		for entry in loot._rewards_vbox.get_children():
			if entry != loot._entries.cards:
				entry.pressed.emit()
		loot._entries.cards.pressed.emit()
		var card = loot._cards_row.get_child(0)
		card.card_clicked.emit(card)
		assert(run.deck.back().id == card.card_data.id)
		assert(main._top_hud._flights.get_child_count() == 1)
	else:
		loot._continue_btn.pressed.emit()
	assert(main._current_screen == main._map_screen and net.at_map)
	assert(not screen.visible and main._top_hud._flights.get_child_count() == int(host))
	var hp = run.hp
	while not net.voting_open:
		await process_frame
	await create_timer(0.4 if host else 0.9).timeout
	if host:
		main._save_and_quit_to_title()
		if online: await _interrupt("SAVE")
		while net.active: await process_frame
	else:
		while net.active:
			await process_frame
		net.close()
	assert(run.coop_slot == "" and not run.has_saved_run())
	assert(run.blocked_party_relics.is_empty())
	await _connect_pair(true)
	assert(run.hp == hp and run.floor_num == 2)
	assert(run.base_energy == (4 if slot == 1 else 3))
	if not host: assert(run.deck[-2].id == "young_sapling" and run.deck[-2].block == 14)
	else: assert(screen.teammates.all(func(m): return m.run_state.deck[-2].id == "young_sapling" and m.run_state.deck[-2].block == 14))
	if count == 3 and slot == 1:
		assert(run.relic_counters.reed_trial == 2 and run.has_relic("reed_flute"))
		print("TRIAL PASS")
	print("BLESSING RESUME PASS")
	if host:
		# Even a party that has collected every ordinary relic gets a full chest.
		var owned = run.relics.duplicate()
		var relics = root.get_node("GameData").RELICS
		for id in relics:
			if relics[id].rarity in ["common", "uncommon", "rare"]:
				run.relics.append(id)
		for i in 32:
			var spare = net._shared_relics()
			assert(spare.size() == count and spare.all(func(id): return relics[id].rarity != "guardian" and id not in run.PARTY_RELICS and spare.count(id) == 1))
		run.relics = owned
		print("DEPLETED CHEST PASS")
	await _check_chest(true)
	await _check_chest(false)
	await _check_chest(true, true)
	var fight_id = run.get_available_next_node_ids()[0]
	# Force the same ambush roll with and without a guest carrying Hushbell.
	run.get_node_by_id(fight_id).type = "event"
	# The revival check needs a real enemy turn. A random Second Sunrise
	# from the chest skips it. The separate balance fight tests the extra turn.
	run.relics.erase("second_sunrise")
	# Earlier random chest loot must not protect the unguarded test case.
	if count != 3 or slot != 1:
		run.relics.erase("hushbell")
	if host:
		for member in screen.teammates:
			member.run_state.relics.erase("second_sunrise")
		if count != 3:
			for member in screen.teammates:
				member.run_state.relics.erase("hushbell")
		run.mystery_chests.assign([false])
		var roll: int = run.rng.state
		while run.rng.randi_range(1, 16) not in [1, 5, 9]:
			roll = run.rng.state
		run.rng.state = roll
	net.vote(fight_id)
	while main._current_screen == main._map_screen: await process_frame
	if count == 3:
		assert(main._current_screen == main._event_screen and main._event_screen._last_event_id in main._event_screen.COOP_EVENTS)
		print("GUEST HUSHBELL PASS")
		# Host and first guest finish early and revise their choices while
		# the last guest is still reading the event.
		if slot == 2:
			await create_timer(0.65).timeout
			assert(main._current_screen == main._event_screen and not net.at_map)
		main._event_screen.finished.emit()
		var options_now = run.get_available_next_node_ids()
		fight_id = options_now[0]
		run.get_node_by_id(fight_id).type = "combat"
		if slot != 2:
			assert(main._map_screen.can_choose and not net.voting_open)
			net.vote(options_now.back())
			net.vote(fight_id)
			assert(net.ballots.get(net.my_slot) == fight_id and main._current_screen == main._map_screen)
			print("EARLY VOTE PASS")
		else:
			net.vote(fight_id)
	else:
		assert(net.fighting and screen.encounter_kind == "combat")
		print("MYSTERY FIGHT PASS")
	while not net.fighting: await process_frame
	var ids = screen.current_enemy_ids.duplicate()
	await create_timer(0.4).timeout
	if host: main._save_and_quit_to_title()
	while net.active: await process_frame
	await _connect_pair(true, true)
	assert(net.fighting and screen.current_enemy_ids == ids)
	print("FIGHT RESUME PASS")
	await _check_revival()
	await _verify_transitions()
	await create_timer(0.4).timeout
	main._return_to_title()
	await create_timer(0.4).timeout
	await _connect_pair(false, false, true)
	net.vote(run.get_available_next_node_ids()[0])
	while not net.fighting: await process_frame
	if count == 2:
		await _check_predators()
	elif count == 3:
		await _check_party_balance()
	elif count == 4:
		await _check_python_guest()
		await _check_shared_scent()
	if host:
		var victim = screen.teammates.filter(func(member): return member.run_state.hero_id == ["shark", "chimp", "anteater"][count - 2]).front()
		if count == 2:
			victim.run_state.hp = 9
			screen.start_combat(screen.current_enemy_ids, "combat")
			assert(not screen.combat_over and screen.is_player_turn and screen.turn_number == 1)
			assert(not victim.is_player_turn and victim.turn_number == 0 and victim.hand.is_empty())
			assert(victim.run_state.hp == 0 and victim.run_state.report.cause == "Splintered Tusk")
		else:
			victim._receive_party_damage(10000, true, "Defeat test")
			victim._check_combat_end()
		assert(not screen.combat_over and not victim.turn_ready)
		for member in [screen] + screen.teammates:
			if not member.player_view.dead:
				member._receive_party_damage(10000, true, "Party wipe")
				member._check_combat_end()
		assert(screen.combat_over)
	while not main._end_modal.visible:
		await process_frame
	assert(not run.has_saved_run() and run.stats_bosses_slain == 0)
	assert(run.hp == 0)
	print("TEAM DEFEAT PASS")
	await _finish()

func _check_fight_pointers() -> void:
	while screen.formation.fighters.size() != count - 1: await process_frame
	await process_frame
	await process_frame
	var allies: Dictionary = screen.formation.fighters
	assert(not allies.has(net.my_slot) and screen.cursors.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var front: Rect2 = screen.player_view.get_global_rect()
	for seat in allies:
		var view = allies[seat]
		assert(view.is_visible_in_tree() and view._rig.is_visible_in_tree() and view.fighter_id == net.party_ids[seat])
		var rect: Rect2 = view.get_global_rect()
		assert(screen.get_global_rect().encloses(rect) and rect.end.x <= front.position.x and rect.end.y < front.end.y)
	await _barrier("formation")
	# Click your own hero. Each receiver should see the pointer on your back-line copy.
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = screen.get_canvas_transform() * front.get_center()
	screen.cursors._input(click)
	await create_timer(0.55).timeout
	var pointers: Dictionary = screen.cursors.pointers
	assert(pointers.size() == count - 1 and not pointers.has(net.my_slot))
	for seat in allies:
		assert(pointers[seat].pos.distance_to(allies[seat].get_global_rect().get_center()) < 1)
		assert(pointers[seat].pulse >= 0)
	await _barrier("heroes")
	var motion := InputEventMouseMotion.new()
	motion.position = screen.get_canvas_transform() * screen.enemies[0].get_global_rect().get_center()
	screen.cursors._input(motion)
	await create_timer(0.55).timeout
	for seat in allies:
		assert(pointers[seat].pos.distance_to(screen.enemies[0].get_global_rect().get_center()) < 1)
	var before := pointers.duplicate(true)
	net._fight_pointer(1, "old-fight", 0, -1, Vector2.ZERO, true)
	net._fight_pointer(1, net.checkpoint, 0, 999, Vector2.ZERO, true)
	assert(pointers == before)
	await _barrier("enemies")
	print("PARTY FORMATION AND POINTERS PASS")

func _finish() -> void:
	Engine.time_scale = 1.0
	print("COOP PASS")
	await create_timer(0.3).timeout
	main._return_to_title()
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await create_timer(1.2 if campaign else 0.2).timeout
	quit()

func _check_revival() -> void:
	# Leave one player to complete a full round, including a guest with a fallen host.
	var survivor := "tiger" if count == 3 else "chimp"
	if host:
		var party = [screen] + screen.teammates
		var last = party.filter(func(m): return m.run_state.hero_id == survivor).front()
		for enemy in screen.enemies:
			enemy.current_intent = {"type":"attack", "damage":2, "hits":2, "label":"Test attack"}
		last.player_view.gain_block(60)
		if count == 2:
			# A knockout after the partner committed must start the enemy turn.
			last._on_end_turn_pressed()
			assert(last.turn_ready)
		for member in party:
			if member == last: continue
			# Avoid a random Phoenix pickup rescuing a test victim.
			member.run_state.relic_counters.phoenix = 1
			member._receive_party_damage(10000, true, "Test knockout")
			member._check_combat_end()
			assert(not member.combat_over and not member.is_player_turn and not member.turn_ready)
		if count != 2: last._on_end_turn_pressed()
		while not last.is_player_turn: await process_frame
		assert(last.turn_number == 2 and not screen.combat_over)
		assert(last.player_view.absorbed_total > 0 and not last.extra_turn)
		for member in party:
			if member != last:
				assert(member.turn_number == 1 and member.hand.is_empty() and member.run_state.hp == 0)
		for enemy in screen.enemies.slice(1): enemy.receive_damage(10000, true)
		var target = screen.enemies[0]
		target.hp = 1
		target.block = 0
		last.hand.assign([root.get_node("GameData").make_card_instance("tiger_strike")])
		net._publish()
	if run.hero_id == survivor:
		while screen.turn_number != 2 or screen.hand.size() != 1: await process_frame
		assert(screen.player_view.absorbed_total > 0 and not screen.extra_turn)
		await _play_named("tiger_strike")
	else:
		while not screen.player_view.dead: await process_frame
		assert(not screen.is_player_turn and not screen.turn_ready and run.hp == 0)
		screen._on_end_turn_pressed()
		assert(not net.pending)
	while net.fighting: await process_frame
	assert(main._current_screen == main._reward_screen)
	var hp_after := int(run.hp)
	if run.hero_id != survivor: assert(hp_after == 0)
	main._reward_screen._continue_btn.pressed.emit()
	while not net.voting_open: await process_frame
	assert(net.at_map and run.hp == (hp_after if run.hero_id == survivor else 1))
	assert(run.report.cause == "" and run.get_saved_run_info().hp == run.hp)
	if host:
		for member in screen.teammates:
			if member.run_state.hero_id != survivor: assert(member.run_state.hp == 1)
	print("REVIVAL PASS ", run.hero_id, " ", run.hp)

func _check_predators() -> void:
	while not screen.is_player_turn or net.pending: await process_frame
	var enemy = screen.enemies[0]
	if host:
		enemy.max_hp = 200
		enemy.hp = 120
		enemy.block = 0
		enemy.statuses.clear()
		# The Tiger brings the shared enemy to half HP without priming Combo.
		screen._execute_potion(run.potions.find("fire_potion"), enemy)
		assert(enemy.hp == 100)
		var shark = screen.teammates[0]
		shark.player_view.hp = shark.player_view.max_hp - 5
		shark.run_state.hp = shark.player_view.hp
		shark.energy += 8
		shark.draw_pile.clear()
		for id in ["shark_red_wake", "shark_strike", "shark_defend"]:
			shark.draw_pile.append(root.get_node("GameData").make_card_instance(id))
		for id in ["shark_deep_cuts", "shark_red_bloom", "shark_dredge", "blood_trail", "shark_taste_of_iron"]:
			shark.hand.append(root.get_node("GameData").make_card_instance(id))
		net._publish()
		while not shark.turn_ready: await process_frame
		assert(enemy.hp == 53 and shark.player_view.block == 8)
		assert(shark.player_view.hp == shark.player_view.max_hp - 2 and shark.run_state.hp == shark.player_view.hp)
		assert(screen.player_view.get_status("bite_heal") == 0)
		assert(shark.Flow.bites_played(shark) == 3 and screen.Flow.bites_played(screen) == 0)
		assert(shark.draw_pile.is_empty() and shark.exhaust_pile.map(func(card): return card.id) == ["shark_dredge","blood_trail"])
		assert(shark.hand.filter(func(card): return card.id == "shark_bite" and card.damage == 7).size() == 2)
		assert(shark.discard_pile.filter(func(card): return card.id == "shark_bite" and card.damage == 7).size() == 4)
		assert(not screen.discard_pile.any(func(card): return card.id == "shark_bite"))
		var power = root.get_node("GameData").make_card_instance("tiger_unstoppable")
		screen.hand.append(power)
		screen._play_card(power,null)
		var initial_block = screen.player_view.block
		# Shark attacks cannot prime the Tiger's Combo.
		for damage in [7, 18]:
			assert(screen._calc_hit_damage(screen.hand[0], enemy) == damage)
			screen._play_card(screen.hand[0], enemy)
			assert(screen.player_view.block == initial_block + (4 if damage == 18 else 0))
		assert(shark.player_view.block == 8 and shark.player_view.get_status("unstoppable") == 0)
		assert(enemy.hp == 28)
		print("TIGER COMBO PASS")
		# Queue both players' setups. Only the guest spends theirs.
		for member in [screen, shark]:
			member.hand.clear()
			member.energy = 3
			for id in ["predator_stance", "tiger_defend", "tiger_trunk_splitter", "tiger_heavy_paws", "tiger_strike"]:
				member.hand.append(root.get_node("GameData").make_card_instance(id))
		# Guest spends their own Artifact, leaving the host's charge untouched.
		enemy.hp = 70
		screen.player_view.add_status("artifact", 1)
		shark.player_view.add_status("artifact", 1)
		shark.hand.append(root.get_node("GameData").make_card_instance("badger_dash"))
		shark.energy += 1
		shark.player_view.add_status("submerge", 1)
		shark.hand.append(root.get_node("GameData").make_card_instance("shark_surface_break"))
		for i in 2: screen._play_card(screen.hand[0], null)
		net._publish()
		while shark.hand.size() != 1 or not shark.turn_ready: await process_frame
		assert(enemy.hp == 15 and shark.energy == 0)
		assert(shark.player_view.get_status("artifact") == 0 and screen.player_view.get_status("artifact") == 1)
		assert(shark.player_view.get_status("prowl_discount") == 0 and shark.player_view.get_status("twin_fangs") == 0)
		assert(screen.player_view.get_status("prowl_discount") == 1 and screen._play_cost(screen.hand[1]) == 1)
		print("INDEPENDENT PROWL PASS")
		var claw = root.get_node("GameData").make_card_instance("rending_claw")
		screen.hand.append(claw)
		assert(screen._play_cost(claw) == 1)
		screen._play_card(claw, enemy)
		assert(enemy.hp == 1 and enemy.get_status("vulnerable") == 2)
		print("CO-OP RENDING CLAW PASS")
	else:
		while enemy.max_hp != 200: await process_frame
		var energy = screen.energy
		await _play_named("shark_deep_cuts")
		await _play_named("serrated_bite")
		assert(enemy.get_status("weak") == 1 and screen.Flow.pick(screen) == "")
		assert(not screen.discard_pile.any(func(c): return c.id == "shark_bite"))
		await _play_named("shark_coral_cut")
		assert(screen.Flow.pick(screen) == "" and screen.discard_pile.filter(func(c): return c.id == "shark_bite").size() == 1)
		await _play_named("shark_taste_of_iron")
		await _guest_pick("transform_hand", "shark_strike")
		var before_bite = enemy.hp
		await _play_named("shark_bite")
		assert(enemy.hp == before_bite - 4 and screen.player_view.hp == screen.player_view.max_hp - 4)
		assert(screen.Flow.next_bite_damage(screen) == 5 and screen.Flow.exhausted_bites(screen) == 1)
		await _play_named("shark_taste_of_iron")
		await _guest_pick("transform_hand", "shark_defend")
		await _play_named("shark_bite")
		assert(enemy.hp == before_bite - 9 and screen.Flow.next_bite_damage(screen) == 6)
		await _play_named("shark_hunting_run")
		assert(screen.energy == energy - 4 and enemy.hp == 64)
		await _play_named("shark_red_bloom")
		assert(screen.exhaust_pile.any(func(c): return c.id == "shark_red_bloom"))
		assert(screen.player_view.hp == screen.player_view.max_hp - 3)
		await _play_named("shark_bite")
		assert(screen.energy == energy - 7 and enemy.hp == 58 and screen.player_view.hp == screen.player_view.max_hp - 2)
		assert(screen.Flow.exhausted_bites(screen) == 1)
		await _play_named("shark_dredge")
		assert(screen.energy == energy - 9 and screen.draw_pile.is_empty())
		assert(screen.hand.filter(func(card): return card.id == "shark_bite" and card.damage == 7).size() == 2)
		await _play_named("blood_trail")
		assert(screen.discard_pile.filter(func(card): return card.id == "shark_bite" and card.damage == 7).size() == 3)
		assert(screen._bite_label.text == "Bite · 7 dmg")
		await _play_named("shark_red_wake")
		assert(screen.Flow.pick(screen) == "" and not screen._transform_hint.visible)
		assert(screen.hand.filter(func(card): return card.id == "shark_bite" and card.damage == 7).size() == 2)
		assert(screen.discard_pile.filter(func(card): return card.id == "shark_bite" and card.damage == 7).size() == 4)
		assert(screen.energy == energy - 11 and enemy.hp == 53)
		print("SHARK GUEST PASS")
		screen._on_end_turn_pressed()
		while net.pending or not screen.hand.any(func(c): return c.id == "predator_stance"): await process_frame
		screen._on_end_turn_pressed()
		while net.pending: await process_frame
		await _play_named("badger_dash")
		assert(screen.player_view.get_status("artifact") == 0 and enemy.hp == 61)
		await _play_named("shark_surface_break")
		assert(screen.energy == 3 and enemy.hp == 41 and screen.player_view.block == 12)
		for id in ["predator_stance", "tiger_defend", "tiger_trunk_splitter"]:
			await _play_named(id)
		assert(screen.energy == 0 and screen._hand_widgets[0]._cost_label.text == "0")
		screen._on_end_turn_pressed()
		while net.pending: await process_frame
		screen._on_end_turn_pressed()
		while net.pending: await process_frame
		assert(screen._can_play_card(screen.hand[0]) and screen.player_view.get_status("twin_fangs") == 1)
		await _play_named("tiger_heavy_paws")
		assert(enemy.hp == 15 and not screen._can_play_card(screen.hand[0]))
		assert(screen._hand_widgets[0]._cost_label.text == "1")
		print("GUEST PROWL PASS")
		screen._on_end_turn_pressed()

# A real guest plays all three Python mechanics. The host checks the shared
# enemy and the guest state before allowing the scripted team defeat.
func _check_python_guest() -> void:
	if host:
		while not screen.is_player_turn: await process_frame
		var guest = screen.teammates.filter(func(m): return m.run_state.hero_id == "python").front()
		var data = root.get_node("GameData")
		guest.hand.append(data.make_card_instance("python_briar"))
		guest.hand.append(data.make_card_instance("python_aurora",true))
		guest.draw_pile.append(data.make_card_instance("python_snap"))
		guest.draw_pile.append(data.make_card_instance("python_bend"))
		guest.draw_pile.append(data.make_card_instance("python_gilt", true))
		guest.discard_pile.append(data.make_card_instance("python_fire"))
		net._publish()
	if slot == 3:
		while not screen.is_player_turn or net.pending or screen.hand.size() != 7: await process_frame
		var player = screen.player_view
		assert(screen.hand.size() == 7)
		for id in ["python_veil","python_briar","python_moon","python_dew","python_bronze","python_constrict"]:
			await _play_named(id)
		assert(player.block == 24 and screen.enemies[0].get_status("poison") == 2)
		assert(screen.enemies[0].get_status("constrict") == 6 and player.get_status("emerald_moon") == 1)
		assert(screen.discard_pile.any(func(card): return card.name == "Silver Scales" and card.block == 9))
		assert(screen.draw_pile.back().block == 20 and screen.discard_pile.front().damage == 17)
		assert(screen.exhaust_pile.back().id == "python_bronze")
		await _play_named("python_aurora")
		assert(screen.exhaust_pile.back().id == "python_aurora" and screen.energy == 0)
		assert(screen.hand.size() == 3 and screen.hand[1].name == "Ancient Fang" and screen.hand[1].damage == 22 and player.block == 27)
		screen._on_end_turn_pressed()
	if host:
		var snake = screen.teammates.filter(func(m): return m.run_state.hero_id == "python").front()
		while not snake.turn_ready: await process_frame
		assert(snake.player_view.block == 27 and snake.energy == 0)
		assert(snake.player_view.get_status("emerald_moon") == 1 and screen.player_view.get_status("emerald_moon") == 0)
		assert(screen.enemies[0].get_status("poison") == 2 and screen.enemies[0].get_status("constrict") == 6)
		assert(snake.discard_pile.any(func(card):return card.name == "Silver Scales" and card.block == 9 and not card.has("shed")))
		assert(snake.draw_pile.is_empty() and snake.hand[0].block == 20 and snake.discard_pile.front().damage == 17)
		assert(snake.hand.size() == 3 and snake.hand[1].damage == 22 and snake.exhaust_pile.back().id == "python_aurora")
		assert(not screen.draw_pile.any(func(card): return card.id == "python_gilt"))
		print("PYTHON GUEST PASS")

func _play_named(id: String) -> void:
	var card = screen.hand.filter(func(c): return c.id == id).front()
	screen._play_card(card, screen.enemies[0] if card.target == "enemy" else null)
	while net.pending: await process_frame

# Python has finished. Use the same enemy for both guests, even after
# Dog & Cat press End Turn. Only the host should clear the mark.
func _check_shared_scent() -> void:
	if slot == 3: return
	while not screen.is_player_turn or net.pending: await process_frame
	var enemy = screen.enemies[0]
	if host:
		assert(screen.player_view.block == 8)
		var guest_ant = screen.teammates.filter(func(m): return m.run_state.hero_id == "anteater").front()
		assert(guest_ant.run_state.deck.size() == 6 and guest_ant.draw_pile.size() == 2)
		assert(guest_ant.draw_pile.all(func(c): return c.id == "anteater_shale_coat" and c.upgraded))
		assert(not (screen.hand + screen.draw_pile).any(func(c): return c.id == "anteater_shale_coat"))
		enemy.max_hp = 500
		enemy.hp = 500
		enemy.block = 0
		net._publish()
		while not screen.teammates.all(func(m): return m.turn_ready): await process_frame
		assert(enemy.hp == 500 - 7 - 17 - 11 - 16 and enemy.get_status("scent") == 2)
		for member in screen.teammates:
			assert(member.player_view.get_status("ants") == (2 if member.run_state.hero_id == "anteater" else 0))
			assert(member.player_view.get_status("plating") == 0)
		await _play_named("armadillo_overlapping_scales")
		await _play_named("armadillo_geode")
		assert(screen.player_view.get_status("plating") == 3 and screen.player_view.block == 21)
		assert(enemy.hp == 429 and enemy.get_status("scent") == 2)
		screen._on_end_turn_pressed()
		while screen.turn_number == 1: await process_frame
		assert(enemy.get_status("scent") == 0 and screen.player_view.get_status("plating") == 2)
		assert(screen.energy == 1 and screen.player_view.block == 24 and enemy.hp == 429)
		var ant = screen.teammates.filter(func(m): return m.run_state.hero_id == "anteater").front()
		assert(ant.exhaust_pile.size() == 3 and ant.energy == 2)
		print("SHARED SCENT, COLONY, COMPRESSION AND BONUS TURN PASS")
		# Exercise multiple Fuse options, personal Tiger powers and repeatable spectral attacks on a guest.
		ant.hand.clear()
		for id in ["tunnel_rush","anteater_shale_coat","anteater_shale_coat","eagle_white_volley","tunnel_rush","tiger_open_season","tiger_dread_call","anteater_moss_mantle","anteater_moss_mantle"]:
			ant.hand.append(root.get_node("GameData").make_card_instance(id))
		ant.energy = 4
		enemy.add_status("vulnerable",2)
		for i in 5: ant.draw_pile.append(root.get_node("GameData").make_card_instance("anteater_strike"))
		net._publish()
		while not ant.turn_ready: await process_frame
		assert(ant.energy == 1 and ant.player_view.block == 19 and ant.player_view.get_status("ants")==11)
		assert(ant.hand.any(func(c): return c.has("spectral")))
		assert(ant.player_view.get_status("hunt_guard")==1 and screen.player_view.get_status("hunt_guard")==0)
		assert(ant.hand.filter(func(c):return c.id=="anteater_strike").size()==5)
		assert(ant.discard_pile.any(func(c):return c.name=="Tunnel Collapse" and c.damage == 20))
		assert(ant.discard_pile.any(func(c): return c.name == "United Shield"))
		print("GUEST FUSION AND SPECTRAL CHAIN PASS")
		# Isolate the copy from the previous Open Season draw trigger.
		enemy.add_status("vulnerable", -enemy.get_status("vulnerable"))
		ant._on_end_turn_pressed()
		var data = root.get_node("GameData")
		ant.hand.assign([data.make_card_instance("anteater_colony_instinct",true),
			data.make_card_instance("tunnel_rush",true),data.make_card_instance("tunnel_rush",true)])
		net._publish()
		while not ant.turn_ready: await process_frame
		assert(ant.hand.size() == 1 and ant.hand.front().name == "Tunnel Collapse" and ant.hand.front().damage == 24)
		assert(ant.player_view.get_status("colony_instinct") == 1 and screen.player_view.get_status("colony_instinct") == 0)
		print("GUEST COLONY INSTINCT PASS")
		ant._on_end_turn_pressed()
		ant.hand.assign([data.make_card_instance("overrun"), data.make_card_instance("royal_nursery"),
			data.make_card_instance("living_fortress", true)])
		ant.energy = 3
		var hp_before_swarm = enemy.hp
		net._publish()
		while not ant.turn_ready: await process_frame
		assert(enemy.hp == hp_before_swarm - 33 and ant.player_view.block == 43)
		assert(ant.energy == 0 and ant.player_view.get_status("ants") == 0)
		assert(screen.player_view.get_status("ants") == 0 and screen.player_view.block == 24 and screen.energy == 1)
		print("GUEST X ANT COSTS PASS")
		# Send a new hand to this guest while the other seats wait.
		ant._on_end_turn_pressed() # Undo ready so the guest can play the new hand.
		ant._starter_triggers.clear() # The spectral copy already Exhausted in the previous test.
		ant.hand.clear()
		for id in ["deep_roots","bloodlust","blood_pact","anteater_blood_pool","anteater_red_eclipse"]:
			ant.hand.append(root.get_node("GameData").make_card_instance(id))
		ant.energy = 4
		ant.draw_pile.append(root.get_node("GameData").make_card_instance("anteater_strike"))
		var hp_before = ant.player_view.hp
		net._publish()
		while not ant.turn_ready: await process_frame
		assert(ant.hand.size() == 1 and ant.hand.front().id == "anteater_strike")
		assert(ant.player_view.get_status("strength") == 3 and ant.player_view.hp == hp_before - 7)
		assert(screen.player_view.get_status("strength") == 0 and not screen._starter_triggers.has("paid_hp"))
		ant._commit_end_turn()
		assert(ant.player_view.hp == hp_before - 3 and ant.run_state.hp == ant.player_view.hp)
		print("GUEST ANTEATER POWERS PASS")
	elif slot == 2:
		while enemy.max_hp != 500: await process_frame
		var first = screen.hand.front()
		assert(screen.hand.size() == 5 and first.id == "predator_stance" and first.upgraded and first.cost == 0 and first.opening)
		print("GUEST PROWL+ OPENING PASS")
		await _play_named("rake_and_run")
		await _play_named("bramble_guard")
		assert(screen.hand.size() == 4 and screen.draw_pile.is_empty())
		await _play_named("darting_pounce")
		assert(screen.hand.size() == 3)
		assert(screen.player_view.block == 10 and enemy.get_status("scent") == 2)
		screen._on_end_turn_pressed()
	else:
		while enemy.hp != 476: await process_frame
		assert(run.deck.size() == 6 and screen.draw_pile.size() == 2)
		assert(screen.draw_pile.all(func(c): return c.id == "anteater_shale_coat" and c.upgraded))
		print("GUEST LIVING DECK PASS")
		assert(screen.player_view.get_status("ants") == 3 and screen._ant_meter.count == 3 and enemy.get_status("scent") == 2)
		await _play_named("split_patrol")
		assert(screen.player_view.get_status("ants") == 5 and enemy.hp == 465)
		await _play_named("tongue_snap")
		assert(screen.player_view.get_status("ants") == 2 and enemy.hp == 449)
		await _play_named("feast_below")
		await _guest_pick("compress","anteater_defend")
		assert(screen.energy == 2) # Split Patrol and Feast Below each cost one of four Energy.
		assert(screen.hand.size() == 1 and screen.hand[0].upgraded and screen.hand[0].cost == 0)
		screen._on_end_turn_pressed()
		while net.pending or screen.turn_number != 2 or screen.hand.size() != 9 or not screen._fuse_btn.visible: await process_frame
		assert(screen.extra_turn and screen._banner_label.text == "EXTRA TURN")
		var source = screen._hand_widgets[7]
		var target = screen._hand_widgets[8]
		var drop: Vector2 = target.get_global_transform() * (target.size * 0.5)
		screen._on_card_pressed(source, source.get_global_transform() * (source.size * 0.5))
		screen._finish_card_drag(drop)
		assert(net.pending and not screen._fusion.visible)
		while net.pending: await process_frame
		assert(screen.hand[7].name == "Moss Queen")
		await _play_named("anteater_moss_mantle")
		assert(screen.energy == 5 and screen.player_view.get_status("ants") == 11 and screen._ant_meter.count == 11)
		screen._fuse_pair(1)
		while net.pending: await process_frame
		assert(screen.hand[1].name=="United Shield" and screen._fuse_btn.visible)
		screen._fuse_btn.pressed.emit()
		while net.pending: await process_frame
		assert(screen.hand.size() == 5 and not screen._fuse_btn.visible)
		await _play_named("tiger_open_season")
		assert(screen.energy == 5)
		await _play_named("tiger_dread_call")
		assert(screen.energy == 3)
		print("GUEST FOXFIRE WICK PASS")
		await _play_named("tunnel_rush")
		await _play_named("anteater_shale_coat")
		assert(screen.player_view.block == 19 and screen.discard_pile.back().name == "United Shield")
		await _play_named("eagle_white_volley")
		assert(screen.energy == 2 and screen.hand.any(func(c):return c.get("spectral",false)))
		await _play_named("eagle_white_volley")
		assert(screen.energy == 1 and screen.hand.any(func(c):return c.get("spectral",false) and c.cost == 1))
		screen._on_end_turn_pressed()
		while net.pending or not screen.hand.any(func(c): return c.id == "anteater_colony_instinct"): await process_frame
		await _play_named("anteater_colony_instinct")
		await _play_named("tunnel_rush")
		assert(screen.hand.size() == 2 and screen._starter_triggers.has("colony_instinct"))
		screen._fuse_pair()
		while net.pending: await process_frame
		assert(screen.hand.size() == 1 and screen.hand.front().damage == 24)
		screen._on_end_turn_pressed()
		while net.pending or not screen.hand.any(func(c): return c.id == "overrun"): await process_frame
		assert(screen._hand_widgets[0]._ant_badge._number.text == "X" and screen._ant_meter.count == 11)
		var hp_before_swarm = enemy.hp
		await _play_named("overrun")
		assert(enemy.hp == hp_before_swarm - 33 and screen._ant_meter.count == 0 and screen.energy == 2)
		assert(not screen._can_play_card(screen.hand.back()))
		await _play_named("royal_nursery")
		assert(screen._ant_meter.count == 6 and screen._can_play_card(screen.hand.back()))
		await _play_named("living_fortress")
		assert(screen._ant_meter.count == 0 and screen.player_view.block == 43 and screen.energy == 0)
		screen._on_end_turn_pressed()
		while net.pending or not screen.hand.any(func(c): return c.id == "deep_roots"): await process_frame
		for id in ["deep_roots","bloodlust","blood_pact","anteater_blood_pool","anteater_red_eclipse"]:
			await _play_named(id)
		assert(screen.hand.size() == 1 and screen.hand.front().id == "anteater_strike")
		assert(screen.player_view.get_status("strength") == 3)
		screen._on_end_turn_pressed()

func _guest_pick(kind: String, id: String) -> void:
	assert(screen.Flow.pick(screen) == kind)
	if kind == "transform_hand":
		assert(screen._transform_hint.visible and (not screen._choice_panel or not screen._choice_panel.visible))
	else:
		assert(screen._choice_panel.visible)
	screen._on_end_turn_pressed()
	assert(not screen.turn_ready and not net.pending)
	var index = screen.hand.find_custom(func(c): return c.id == id)
	assert(index >= 0)
	if kind == "transform_hand":
		var widget = screen._hand_widgets[index]
		assert(widget.transform_target)
		widget.card_pressed.emit(widget,Vector2.ZERO)
		assert(net.pending)
	else:
		screen._choose_card(index)
	while net.pending: await process_frame
	assert(screen.Flow.pick(screen) == "" and (not screen._choice_panel or not screen._choice_panel.visible))
	if kind == "transform_hand":
		assert(screen.hand[index].id == "shark_bite" and not screen._transform_hint.visible)

func _check_party_balance() -> void:
	for turn in range(1, 5):
		while screen.turn_number != turn or not screen.is_player_turn or net.pending:
			await process_frame
		assert(run.base_energy == (4 if slot == 1 else 3) and screen.energy == run.base_energy)
		var player = screen.player_view
		if slot == 2:
			assert(player.get_status("metallicize") == 3 and player.block == 3)
		assert(not screen._starter_triggers.has("glide") and not screen._starter_triggers.has("climbs"))
		if slot == 1 and turn == 1:
			for n in range(1, 4):
				await _play_named("canopy_leap")
				assert(player.climb_dodge_pct == 25 * n and player.block == 8 * n + 5)
				assert(screen._starter_triggers.climbs == n)
			await _play_named("toxic_spit")
			await _guest_pick("discard_hand","catalyst_brew")
			assert(screen.energy == 1 and screen._starter_triggers.discarded == 1)
		elif slot == 2 and turn == 1:
			for i in 3:
				var id = "wind_feather" if i == 0 else "eagle_strike"
				var card = screen.hand.filter(func(c): return c.id == id).front()
				assert(screen._soar_cost(card) == 1)
				screen._play_card(card, screen.enemies[0])
				while net.pending: await process_frame
				assert(player.get_status("soar") == [2, 1, 0][i])
			await _play_named("gale_gust")
			await _guest_pick("put_on_top","keen_sight")
			assert(screen._draw_btn.face_card.id == "keen_sight")
		else:
			assert(player.climb_dodge_pct == (25 if slot == 1 and turn == 2 else 0))
			assert(player.get_status("soar") == 0)
		if host:
			while not screen.teammates.all(func(m): return m.turn_ready): await process_frame
			if turn == 1:
				# Isolate Wolf's hits after the guests' attacks and debuffs.
				var target = screen.enemies[0]
				target.max_hp = 300
				target.hp = 300
				target.block = 0
				target.statuses.clear()
				assert(player.get_status("pack") == 1)
				player.add_status("pack", 2)
				await _play_named("pack_rush")
				assert(target.hp == 284)
				await _play_named("alpha_pounce")
				assert(target.hp == 250 and player.get_status("pack") == 3)
				assert(screen.teammates.all(func(m): return m.player_view.get_status("pack") == 0))
				print("WOLF PACK PASS")
			if turn == 4: break
		screen._on_end_turn_pressed()
	print("PARTY BALANCE PASS")

# Exercise every remaining room and all boss transitions independently of balance.
# Fast-forward enemy HP after the initial real card-and-potion encounter.
func _verify_transitions() -> void:
	var phase_seen := false
	while not main._end_modal.visible:
		await process_frame
		if main._end_modal.visible:
			break
		match main._current_screen:
			main._map_screen:
				if main._map_screen.can_choose and not net.ballots.has(net.my_slot):
					var nid = run.get_available_next_node_ids()[0]
					print("VISIT ", run.act_index, " ", nid, " ", run.get_node_by_id(nid).type)
					net.vote(nid)
					await create_timer(0.04).timeout
			main._combat_screen:
				if host and screen.victory_active: screen._skip_victory = true
				if host and not screen.combat_over:
					if count == 2 and run.act_index == 0 and screen.encounter_kind == "boss":
						var guest = screen.teammates[0]
						guest.run_state.relic_counters.phoenix = 1
						guest._receive_party_damage(10000, true, "Boss knockout")
						guest._check_combat_end()
						assert(not screen.combat_over and guest.player_view.dead)
					for enemy in screen._living_enemies():
						enemy.receive_damage(10000, true)
					screen._check_combat_end()
					if not screen.combat_over:
						await create_timer(0.55).timeout
				if not phase_seen and run.act_index == 4 and screen.encounter_kind == "boss" and screen.enemies[0]._phase_name != "":
					phase_seen = true
					print("BLOODMOON ", screen.enemies[0].max_hp)
					if count == 3:
						assert(screen.enemies[0].max_hp == ceili(roundi(run.encounter_data("boss_lion_emperor").second_phase.hp * 0.85)*2.4))
						print("SHARED WEAKNESS PASS")
					await create_timer(0.15).timeout
			main._blessing_screen:
				var blessing = main._blessing_screen
				var recovering: bool = count == 2 and run.act_index == 1 and not host
				if recovering: assert(run.hp == 0)
				var giver = blessing.guardian_for(run.act_index, blessing.guide_index).giver
				assert(blessing.Gifts.matches_giver(blessing.offers, giver))
				print("ACT GIVER ", run.act_index + 1, " ", giver)
				var options = blessing.offers.filter(func(o): return o.has("card") or o.has("relic"))
				if options.is_empty():
					# Only two edits exist, so every roll must include a third kind.
					assert(false)
				var selected = options[slot % options.size()]
				blessing._apply_blessing(selected)
				if selected.has("card"): blessing.preview.accept.pressed.emit()
				if selected.id == "kings_weakness": blessing._card_pick_row.get_child(0).pressed.emit()
				assert(blessing.completed and main._current_screen == main._map_screen)
				if recovering:
					assert(run.hp == 1)
					print("BOSS REVIVAL PASS")
			main._reward_screen:
				main._reward_screen.finished.emit(main._reward_screen._was_boss)
			main._rest_screen:
				main._rest_screen.finished.emit()
			main._event_screen:
				main._event_screen.finished.emit()
			main._shop_screen:
				main._shop_screen.finished.emit()
	assert(phase_seen)
	assert(run.floor_num == 66 and run.stats_bosses_slain == 5 and run.report.bosses.size() == 5)
	assert(not run.has_saved_run())

func _check_pairings(contest: Dictionary) -> void:
	var seats: Array = contest.slots
	var scores := {}
	var seen := {}
	for seat in seats: scores[seat] = 0
	assert(contest.regular == seats.size() * (seats.size()-1) / 2)
	for i in contest.regular:
		var duel: Dictionary = contest.bouts[i]
		var pair: Array = duel.slots.duplicate()
		pair.sort()
		assert(pair.size() == 2 and pair[0] != pair[1] and duel.winner in pair)
		assert(pair[0] in seats and pair[1] in seats and not seen.has(pair))
		seen[pair] = true
		scores[duel.winner] += 1
	var best: int = scores.values().max()
	var leaders := seats.filter(func(seat): return scores[seat] == best)
	for duel in contest.bouts.slice(contest.regular):
		assert(duel.winner in duel.slots and duel.slots.size() == 2)
		for seat in duel.slots:
			assert(seat in leaders)
			if seat != duel.winner: leaders.erase(seat)
	assert(leaders == [contest.winner])

func _check_chest(tie: bool, save_mid := false) -> void:
	var nid = run.get_available_next_node_ids()[0]
	run.get_node_by_id(nid).type = "event" if save_mid else "treasure"
	if save_mid and host:
		run.mystery_chests.assign([true])
	net.vote(nid)
	var reward = main._reward_screen
	while main._current_screen != reward: await process_frame
	await process_frame
	await process_frame
	# Exercise actual input routing on both the chest and its button.
	var button = reward._chest_button if slot % 2 == 0 else reward._chest_section.get_child(-1)
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	root.push_input(motion, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = motion.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)
	await process_frame
	assert(reward._choice_section.is_visible_in_tree() and not reward._chest_section.visible)
	var choices = reward.offer.choices.duplicate()
	assert(choices.size() == count)
	var before = run.relics.size()
	var gold = run.gold
	# The peers open their chests independently and stream hands over unreliable RPC.
	var deadline := Time.get_ticks_msec() + 5000
	while net.chest_points.size() < count - 1 and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(net.chest_points.size() == count-1)
	if tie and not save_mid:
		# Leaving clears the party's cursors. Wait for each process to see
		# all hands before the guest deliberately breaks the connection.
		await _barrier("hands")
		if slot == 1:
			main._top_hud._menu_btn.pressed.emit()
			main._menu._buttons.title.pressed.emit()
			assert(main._abandon_modal.visible and not main._abandon.visible)
			main._leave.pressed.emit()
		while net.active: await process_frame
		await _connect_pair(true, true)
		assert(reward.offer.choices == choices and reward._choice_section.visible and run.gold == gold)
		print("CHEST RESUME PASS")
	if online and not tie and slot == 1:
		await _interrupt("CHEST")
		assert(reward.offer.choices == choices and run.gold == gold)
	var paired := save_mid and count == 4
	var single: bool = save_mid and count == 3 and net.my_slot == 2
	var pick = choices[net.my_slot if not tie or single else (net.my_slot / 2 if paired else 0)]
	var my_slot: int = net.my_slot
	var won := false
	reward._choice_row.get_child(choices.find(pick)).pressed.emit()
	if tie:
		while not reward.contest: await process_frame
		assert(reward.contest.rounds.size() == (2 if paired else 1))
		var duel = reward.contest.rounds[my_slot / 2 if paired else 0]
		assert((my_slot in duel.slots) != single and duel.slots.size() == (2 if save_mid else count))
		for contest in reward.contest.rounds:
			_check_pairings(contest)
		won = single or duel.winner == my_slot
		if save_mid:
			if host:
				await create_timer(0.55).timeout
				main._save_and_quit_to_title()
			while net.active: await process_frame
			await _connect_pair(true, true)
			assert(not reward.contest and not reward.offer.has("choices") and run.gold == gold)
			print("MID DRAW SAVE PASS")
	while reward.offer.has("choices"):
		assert(tie or not reward.contest)
		await process_frame
	if tie:
		assert((reward.offer.chosen_relic == pick) == won)
		print("THUMB WAR PASS")
	assert(run.relics.size() == before + 1)
	assert(reward.offer.chosen_relic in choices and (tie or reward.offer.chosen_relic == pick))
	var claimed = reward.offer.chosen_relic
	reward._continue_run()
	while not net.voting_open: await process_frame
	if host:
		var taken = [claimed]
		for member in screen.teammates:
			var other = member.run_state.relics.back()
			assert(other in choices and other not in taken)
			taken.append(other)
		assert(choices[0] in taken)
	print("CHEST PASS ", claimed)

# For tests that require every process to see the same partial result.
# Independent campaigns use only the game's own synchronization.
func _barrier(tag: String) -> void:
	if not OS.get_environment("LS_SYNC_DIR"): return
	var marker := OS.get_environment("LS_SYNC_DIR").path_join(tag + "-%d")
	FileAccess.open(marker % slot, FileAccess.WRITE).close()
	for other in count:
		while not FileAccess.file_exists(marker % other): await process_frame

func _interrupt(stage: String) -> void:
	var link = net.peer
	var code: String = net.room_code
	var seat: int = net.my_slot
	var key: String = net.checkpoint
	assert(link.online)
	link.interrupt_for_test()
	assert(net.away.has(0))
	while net.away.has(0): await process_frame
	assert(net.peer == link and link.online and net.room_code == code)
	assert(net.my_slot == seat and net.checkpoint == key)
	print("RECONNECT PASS ", stage)

# Compare each imported guest snapshot on the host with that client’s
# own state. The session's seat order can differ from process launch order.
func _seat_snapshot(state) -> void:
	var cards = state.deck.map(func(card): return run.BlessingCards.pack(card))
	var inventory = [state.hero_id, cards, state.relics, state.potions, state.gold,
		state.hp, state.max_hp, state.stats_cards_played, state.stats_bosses_slain]
	print("SEAT ", run.floor_num, " ", state.hero_id, " ", JSON.stringify(inventory).sha256_text())

# Real decks, room rolls, enemy HP and actions. The solo policy chooses moves.
# A guest must wait for the host's acknowledgement after each move.
func _campaign() -> void:
	game = main
	combat = screen
	data = root.get_node("GameData")
	include_potions = true
	result = {"blessings": [], "potions_used": [], "drafts": [], "rest_actions": []}
	await _connect_pair(false)
	Engine.time_scale = 4.0
	var limit := OS.get_environment("LS_CAMPAIGN").to_int()
	var last_checkpoint := ""
	var last_battle := ""
	var heartbeat := Time.get_ticks_msec() + 10000
	while not main._end_modal.visible:
		await process_frame
		if main._end_modal.visible: break
		assert(net.active, "Disconnected during campaign")
		if Time.get_ticks_msec() > heartbeat:
			heartbeat += 10000
			print("PROGRESS ", run.floor_num, " turn=", combat.turn_number, " pending=", net.pending, " seq=", net.sequence)
		match main._current_screen:
			main._map_screen:
				if not net.voting_open or last_checkpoint == net.checkpoint: continue
				last_checkpoint = net.checkpoint
				assert(run.get_saved_run_info().get("checkpoint") == last_checkpoint)
				print("CHECKPOINT ", run.floor_num, " ", last_checkpoint, " ", run.current_node_id, " ", net.party_ids)
				_seat_snapshot(run)
				if host:
					for member in combat.teammates: _seat_snapshot(member.run_state)
				if limit > 0 and run.floor_num > limit:
					# A manual exit writes another checkpoint. Wait for every guest
					# to observe the map first, even when packets arrive in a batch.
					var save_slot: String = run.coop_slot
					if host:
						while net.ballots.size() < count - 1:
							await process_frame
							assert(net.active)
						main._save_and_quit_to_title()
					else:
						net.vote(run.get_available_next_node_ids()[0])
					while net.active: await process_frame
					run.coop_slot = save_slot + "backup_"
					assert(run.get_saved_run_info().get("checkpoint") == last_checkpoint)
					run.coop_slot = save_slot
					var exit_key: String = run.get_saved_run_info().get("checkpoint", "")
					run.coop_slot = ""
					assert(exit_key != "" and exit_key != last_checkpoint and exit_key == net.checkpoint)
					print("OUTCOME saved ", limit, " ", exit_key)
					break
				net.vote(run.get_available_next_node_ids()[0])
			main._combat_screen:
				if last_battle != last_checkpoint:
					last_battle = last_checkpoint
					print("BATTLE ", run.floor_num, " ", combat.current_enemy_ids)
				if combat.victory_active:
					if host: combat._skip_victory = true
					continue
				if net.pending or combat.combat_over or not combat.is_player_turn: continue
				assert(combat.turn_number <= MAX_COMBAT_TURNS)
				if combat.Flow.pick(combat) != "":
					combat._choose_card(_best_pick())
				elif not _use_potion():
					var move := _best_card_move()
					if net.pending: continue
					if move.is_empty():
						combat._on_end_turn_pressed()
					else:
						combat._play_card(move.card, move.target)
			main._reward_screen:
				var reward = main._reward_screen
				if reward._chest_section.visible:
					reward._open_chest()
					reward._choice_row.get_child(net.my_slot).pressed.emit()
					while reward.offer.has("choices"): await process_frame
					reward._continue_run()
				else:
					_claim_rewards()
			main._blessing_screen: _choose_blessing()
			main._rest_screen: _use_rest_site()
			main._shop_screen: _shop()
			main._event_screen: _choose_event()
		assert(failure.is_empty(), failure)
	if main._end_modal.visible:
		assert(not run.has_saved_run())
		assert(run.hp == 0 or (run.stats_bosses_slain == 5 and run.floor_num == 66))
		print("OUTCOME ", "victory" if run.stats_bosses_slain == 5 else "defeat", " ", run.floor_num)
	print("CARDS ", run.stats_cards_played, " TURNS ", run.stats_turns_taken)
	assert(run.stats_cards_played > 0)
	await _finish()
