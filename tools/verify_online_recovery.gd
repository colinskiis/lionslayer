extends "res://tools/verify_coop.gd"

# The driver owns a disposable relay and kills it without a closing handshake.
func _snapshot(tag: String) -> void:
	if not OS.get_environment("LS_SHOTS"): return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(OS.get_environment("LS_SHOTS").path_join("%d-%s.png" % [slot, tag])) == OK)

func _show_lobby() -> void:
	while not net.lobby.visible or net.party_size < count: await process_frame
	await _snapshot("lobby")

func _test() -> void:
	run = root.get_node("RunState")
	assert(online and run._run_save_path().begins_with("res://isolated_saves/"))
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(slot)
	net = main.coop
	screen = net.local
	main._title_screen.coop_requested.emit()
	net.modes.get_node("online").pressed.emit()
	assert(net.online and not net.relay_url.visible and net.relay_mode == net.RelayMode.DEFAULT)
	await _snapshot("online")
	var endpoint: String = net.default_relay
	net.address.text = "ABCD234567 wss://relay.example.org/v1"
	net.address.text_changed.emit(net.address.text)
	net.join_btn.pressed.emit()
	assert(not net.peer and "different server" in net.info.text and net._relay_address() == endpoint)
	net.relay_toggle.pressed.emit()
	assert(net.relay_url.visible)
	assert(net.relay_url.text == "wss://relay.example.org/v1" and net.address.text == "ABCD234567" and not net.peer)
	net.relay_toggle.pressed.emit()
	assert(not net.relay_url.visible and net._relay_address() == endpoint)
	net.address.text = "mistake"
	net.join_btn.pressed.emit()
	assert(not net.peer and "10 characters" in net.info.text)
	net.address.text = "ABCD234567 " + endpoint
	net.join_btn.pressed.emit()
	while net.peer: await process_frame
	assert("not found" in net.info.text and net.online)
	net.close()
	_show_lobby()
	await _connect_pair(false)
	var shared: String = net.checkpoint
	var next: String = run.get_available_next_node_ids()[0]
	var deck = run.deck.map(func(card): return card.id)
	await _snapshot("map")
	net.vote(next)
	while not net.fighting or not screen.is_player_turn: await process_frame
	await _snapshot("fight")
	await _barrier("ready")
	if host:
		FileAccess.open(OS.get_environment("LS_SYNC_DIR").path_join("stop"), FileAccess.WRITE).close()
	while net.away.is_empty(): await process_frame
	await _snapshot("away")
	assert(net.notice.is_visible_in_tree())
	# Split a save deliberately. Only the host can write its new checkpoint.
	if host:
		net.save_and_quit()
		assert(net.checkpoint != shared)
	while net.active: await process_frame
	assert(net.visible and net.online and not net.peer and not net.notice.visible)
	await _snapshot("timeout")
	await _barrier("expired")
	net.close()
	while not FileAccess.file_exists(OS.get_environment("LS_SYNC_DIR").path_join("restarted")): await process_frame
	await _connect_pair(true)
	assert(run.deck.map(func(card): return card.id) == deck)
	assert(run.floor_num == 1 and next in run.get_available_next_node_ids())
	assert(net.voting_open and net.at_map and net.away.is_empty())
	await _snapshot("recovered")
	net.vote(next)
	while not net.fighting or not screen.is_player_turn: await process_frame
	await _barrier("recovered")
	print("RECOVERY PASS ", run.hero_id, " ", screen.current_enemy_ids)
	if host: net.save_and_quit()
	while net.active: await process_frame
	await _finish()
