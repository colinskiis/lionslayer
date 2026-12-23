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
var session := 0

func _initialize() -> void:
	call_deferred("_test")

func _connect_pair(again: bool, room := false) -> void:
	main._title_screen._select_level(2 if host and not again else 0)
	if slot in [2, 3]:
		var comp = root.get_node("Compendium")
		var required = comp.DUO_UNLOCK_HEROES if slot == 2 else comp.ARMADILLO_UNLOCK_HEROES
		for id in required:
			comp.act3_boss_beaten_heroes[id] = true
	if not host and not again and count == 2:
		# On loopback, let the host release its discovery listener first.
		await create_timer(0.45).timeout
	net.open(["tiger", "chimp", "duo", "armadillo"][slot])
	session += 1
	var room_dir := OS.get_environment("LS_ROOM")
	var file := room_dir.path_join("room%d" % session)
	var deadline := Time.get_ticks_msec() + 45000
	if host:
		net.host_game()
		if room_dir != "":
			assert(net.room_code.length() == 12)
			var output := FileAccess.open(file, FileAccess.WRITE)
			output.store_string(net.room_code)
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
			net.start.pressed.emit()
	else:
		await create_timer(0.5).timeout
		if room_dir != "":
			while not FileAccess.file_exists(file):
				await process_frame
			net.address.text = FileAccess.get_file_as_string(file).to_lower()
		elif not again and count == 2 and ip == "127.0.0.1":
			while net.address.text.is_empty():
				await process_frame
			assert(net.address.text == "127.0.0.1")
		else:
			net.address.text = ip
		net.join_game()
		if room_dir != "":
			assert(net.room_code.length() == 12)
	while not net.active:
		if Time.get_ticks_msec() > deadline:
			push_error("Could not start co-op: " + net.info.text)
			quit(2)
			return
		if net.awaiting_new_run and net.start.visible:
			net.start.pressed.emit()
		await process_frame
	assert(net.party_size == count)
	if not again:
		main._blessing_screen.finished.emit()
	while not net.restoring.is_empty(): await process_frame
	if room: return
	while not net.voting_open:
		await process_frame
	print("SHARED MAP ", net.checkpoint, " ", run.hero_id, " ", run.floor_num)
	assert(net.at_map and main._map_screen.can_choose)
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
	net.vote("invalid")
	net.vote(options[slot % options.size()])
	if options.size() > 1:
		await create_timer(0.4).timeout
		assert(net.resolving and main._map_screen.ink.highlight in options)
		print("SPLIT VOTE PASS")
	while not net.fighting or not screen.is_player_turn:
		await process_frame
	print("FIGHT ", screen.enemies[0].hp, " ", screen.hand.size())
	var original_hand = screen.hand.duplicate(true)
	var original_energy = screen.energy
	screen._end_turn_btn.pressed.emit()
	while not screen.turn_ready: await process_frame
	assert(screen._end_turn_btn.text == "CANCEL" and not screen._end_turn_btn.disabled)
	screen._end_turn_btn.pressed.emit()
	while not screen.is_player_turn: await process_frame
	assert(screen.hand == original_hand and screen.energy == original_energy and screen.turn_number == 1)
	print("CANCEL TURN PASS")
	var saw_teammate := false
	var turn := 0
	if host:
		while screen.teammates.any(func(m): return m.run_state.stats_cards_played == 0) and net.fighting:
			await process_frame
	while net.fighting:
		await process_frame
		if not net.action_notes.is_empty(): saw_teammate = true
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
	assert(saw_teammate)
	print("TEAM ACTION PASS")
	print("REWARD ",run.hp, " cards ", run.stats_cards_played)
	assert(main._current_screen == main._reward_screen and run.stats_cards_played > 0)
	var hp = run.hp
	main._reward_screen.finished.emit(false)
	while not net.voting_open:
		await process_frame
	await create_timer(0.4 if host else 0.9).timeout
	if host:
		main._save_and_quit_to_title()
		while net.active: await process_frame
	else:
		while net.active:
			await process_frame
		net.close()
	assert(run.coop_slot == "" and not run.has_saved_run())
	await _connect_pair(true)
	assert(run.hp == hp and run.floor_num == 2)
	await _check_chest(true)
	await _check_chest(false)
	var fight_id = run.get_available_next_node_ids()[0]
	run.get_node_by_id(fight_id).type = "combat"
	net.vote(fight_id)
	while not net.fighting: await process_frame
	var ids = screen.current_enemy_ids.duplicate()
	await create_timer(0.4).timeout
	if host: main._save_and_quit_to_title()
	while net.active: await process_frame
	await _connect_pair(true, true)
	assert(net.fighting and screen.current_enemy_ids == ids)
	print("FIGHT RESUME PASS")
	await _verify_transitions()
	await create_timer(0.4).timeout
	main._return_to_title()
	await create_timer(0.4).timeout
	await _connect_pair(false)
	net.vote(run.get_available_next_node_ids()[0])
	while not net.fighting: await process_frame
	if host:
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
				if main._map_screen.can_choose and not net.ballots.has(net.my_slot):
					var nid = run.get_available_next_node_ids()[0]
					print("VISIT ", run.act_index, " ", nid, " ", run.get_node_by_id(nid).type)
					net.vote(nid)
					await create_timer(0.04).timeout
			main._combat_screen:
				if host and not screen.combat_over:
					for enemy in screen._living_enemies():
						enemy.receive_damage(10000, true)
					screen._check_combat_end()
					if not screen.combat_over:
						await create_timer(0.55).timeout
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

func _check_chest(tie: bool) -> void:
	var nid = run.get_available_next_node_ids()[0]
	run.get_node_by_id(nid).type = "treasure"
	net.vote(nid)
	var reward = main._reward_screen
	while main._current_screen != reward: await process_frame
	reward._open_chest()
	var choices = reward.offer.choices.duplicate()
	assert(choices.size() == maxi(3, count))
	var before = run.relics.size()
	var gold = run.gold
	await create_timer(0.6).timeout
	assert(net.chest_points.size() == count-1)
	if tie:
		if slot == 1:
			main._ask_to_abandon_run()
			main._leave.pressed.emit()
		while net.active: await process_frame
		await _connect_pair(true, true)
		assert(reward.offer.choices == choices and reward._choice_section.visible and run.gold == gold)
		print("CHEST RESUME PASS")
	var pick = choices[0 if tie else net.my_slot]
	reward._choice_row.get_child(choices.find(pick)).pressed.emit()
	while reward.offer.has("choices"): await process_frame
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
