extends SceneTree

# Run in two isolated test projects with LS_ROLE=host and LS_ROLE=guest.
var host := OS.get_environment("LS_ROLE") == "host"
var count := OS.get_environment("LS_COUNT").to_int()
var slot := OS.get_environment("LS_SLOT").to_int()
var ip := OS.get_environment("LS_IP")
var main
var net
var run
var screen

func _initialize() -> void:
	call_deferred("_test")

func _connect_pair(again: bool) -> void:
	main._title_screen._select_level(2 if host and not again else 0)
	net.open(["tiger", "chimp", "eagle", "tiger"][slot])
	if host:
		net.host_game()
		while not net.start.visible or net.party_size != count:
			await process_frame
		assert(not again or net.resume.visible)
		if again:
			net.resume.pressed.emit()
		else:
			net.start.pressed.emit()
	else:
		await create_timer(0.5).timeout
		if not again and count == 2 and ip == "127.0.0.1":
			while net.address.text.is_empty():
				await process_frame
			assert(net.address.text == "127.0.0.1")
		else:
			net.address.text = ip
		net.join_game()
	while not net.active:
		if net.awaiting_new_run and net.start.visible:
			net.start.pressed.emit()
		await process_frame
	assert(net.party_size == count)
	if not again:
		main._blessing_screen.finished.emit()
	while net.status.text.contains("Waiting"):
		await process_frame
	print("SHARED MAP ", net.checkpoint, " ", run.hero_id, " ", run.floor_num)
	assert(net.at_map and main._map_screen.can_choose == host)
	assert(run.difficulty == 2)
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
	await _connect_pair(false)
	if host:
		var nid = run.get_available_next_node_ids()[0]
		main._on_map_node_selected(run.visit_node(nid))
	while not net.fighting or not screen.is_player_turn:
		await process_frame
	print("FIGHT ", screen.enemies[0].hp, " ", screen.hand.size())
	var turn := 0
	if host:
		while screen.teammates.any(func(m): return m.run_state.stats_cards_played == 0) and net.fighting:
			await process_frame
	while net.fighting:
		await process_frame
		if not screen.is_player_turn or screen.combat_over or net.pending or turn == screen.turn_number:
			continue
		if screen.turn_number == 1 and run.potions.size() > 0:
			var potion = root.get_node("GameData").POTIONS[run.potions[0]]
			screen._execute_potion(0, screen._living_enemies()[0] if potion.target == "enemy" else null)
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
			screen._on_end_turn_pressed()
	print("REWARD ",run.hp, " cards ", run.stats_cards_played)
	assert(main._current_screen == main._reward_screen and run.stats_cards_played > 0)
	var hp = run.hp
	main._reward_screen.finished.emit(false)
	while net.status.text.contains("Waiting"):
		await process_frame
	await create_timer(0.4 if host else 0.9).timeout
	if host:
		main._save_and_quit_to_title()
	else:
		while net.active:
			await process_frame
		net.close()
	assert(run.coop_slot == "" and not run.has_saved_run())
	await _connect_pair(true)
	assert(run.hp == hp and run.floor_num == 2)
	await _verify_transitions()
	await create_timer(0.4).timeout
	main._return_to_title()
	await create_timer(0.4).timeout
	await _connect_pair(false)
	if host:
		main._on_map_node_selected(run.visit_node(run.get_available_next_node_ids()[0]))
		var victim = screen.teammates.filter(func(member): return member.run_state.hero_id == "chimp").front()
		victim._receive_party_damage(10000, true, "Defeat test")
		victim._check_combat_end()
	while not main._end_modal.visible:
		await process_frame
	assert(not run.has_saved_run() and run.stats_bosses_slain == 0)
	assert(run.hp == 0 if slot == 1 else run.hp > 0)
	print("TEAM DEFEAT PASS")
	print("COOP PASS")
	await create_timer(0.3).timeout
	main._return_to_title()
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await create_timer(0.2).timeout
	quit()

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
				if host and main._map_screen.can_choose:
					var nid = run.get_available_next_node_ids()[0]
					print("VISIT ", run.act_index, " ", nid, " ", run.get_node_by_id(nid).type)
					main._on_map_node_selected(run.visit_node(nid))
			main._combat_screen:
				if host and not screen.combat_over:
					for enemy in screen._living_enemies():
						enemy.receive_damage(10000, true)
					screen._check_combat_end()
					if not screen.combat_over:
						await create_timer(0.25).timeout
				if not phase_seen and run.act_index == 4 and screen.encounter_kind == "boss" and screen.enemies[0]._phase_name != "":
					phase_seen = true
					print("BLOODMOON ", screen.enemies[0].max_hp)
					await create_timer(0.15).timeout
			main._blessing_screen:
				main._blessing_screen.finished.emit()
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
