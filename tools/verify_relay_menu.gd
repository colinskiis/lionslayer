extends SceneTree

const SERVER := "wss://lionslayer.drcolinmacleod.com/v1"
const OLD_TUNNEL := "wss://old-test.trycloudflare.com/v1"

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	assert(root.get_node("RunState")._run_save_path().begins_with("res://isolated_saves/"))
	assert(ProjectSettings.get_setting("online/relay_url") == SERVER)
	var profile := OS.get_environment("LS_MENU_PROFILE")
	var saved := "wss://previous.example.org/v1" if profile == "custom" else OLD_TUNNEL
	if profile != "fresh":
		var settings := ConfigFile.new()
		settings.set_value("online", "url", saved)
		assert(settings.save("res://isolated_saves/relay.cfg") == OK)
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	game._on_profile_selected(0)
	var net = game.coop
	game._title_screen.coop_requested.emit()
	net.modes.get_node("online").pressed.emit()
	assert(net.relay_mode == net.RelayMode.DEFAULT and net._relay_address() == SERVER)
	assert(not net.relay_url.visible and net.quick.process.is_empty())
	net.relay_toggle.pressed.emit()
	assert(net.relay_url.visible and net.relay_url.text == (saved if profile == "custom" else ""))
	net.relay_toggle.pressed.emit()
	net.address.text = "ABCD234567 " + OLD_TUNNEL
	net.join_btn.pressed.emit()
	assert(not net.peer and "different server" in net.info.text)
	net.relay_toggle.pressed.emit()
	assert(net.relay_url.visible and net.relay_url.text == OLD_TUNNEL and not net.peer)
	assert(net.address.text == "ABCD234567" and "Review" in net.info.text)
	net.relay_toggle.pressed.emit()
	assert(net._relay_address() == SERVER)

	if profile == "fresh":
		# Use the restricted loopback relay for every connection, including rejection.
		var url := OS.get_environment("LS_MENU_FIXTURE")
		assert(url.begins_with("ws://127.0.0.1:"))
		net.default_relay = url
		net.host_btn.pressed.emit()
		while net.peer: await process_frame
		assert("home network" in net.info.text and "still join" in net.info.text)
		assert(net.join_btn.is_visible_in_tree() and net.quick.process.is_empty())
		var host = net.OnlineLink.new()
		root.add_child(host)
		host.open(url.trim_suffix("/v1") + "/test-create", net.BEACON + "-" + net.version)
		var code: String = await host.opened
		for invite in [code.to_lower(), code + " " + url]:
			net.address.text = invite
			net.join_btn.pressed.emit()
			while net.peer and not net.handshake: await process_frame
			assert(net.peer and net.handshake and net.room_code == code)
			net.close()
			net.open()
		host.refuse_new_connections = true
		while not host._lock_sent: await process_frame
		await create_timer(0.15).timeout
		net.address.text = code
		net.join_btn.pressed.emit()
		while net.peer: await process_frame
		assert("already started" in net.info.text and not "home network" in net.info.text)
		host.close()
		for pair in [["expired", "Resume together"], ["version", "versions"], ["full", "four players"]]:
			net._online_failure(pair[0])
			assert(pair[1] in net.info.text)
	net.close()
	await create_timer(0.5).timeout
	print("RELAY MENU PASS ", profile)
	game._menu_selected("quit")
	game._leave.pressed.emit()
