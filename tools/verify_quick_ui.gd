extends SceneTree

var net
var bin := OS.get_environment("LS_TEST_BIN")

func _initialize() -> void:
	call_deferred("_test")

func _snap(tag: String) -> void:
	if not OS.get_environment("LS_SHOTS"): return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("LS_SHOTS").path_join(tag + ".png")) == OK)

func _alive(pid: int) -> bool:
	# The tunnel is a grandchild. Godot can only query direct children.
	return OS.execute("/bin/kill", ["-0", str(pid)], [], true) == 0

func _wait_for_exit(pid: int) -> void:
	var until := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < until:
		if not _alive(pid): return
		await create_timer(0.08).timeout
	assert(not _alive(pid))

func _test() -> void:
	assert(root.get_node("RunState")._run_save_path().begins_with("res://isolated_saves/"))
	var preset := OS.get_environment("LS_TEST_PRESET")
	ProjectSettings.set_setting("online/relay_url", preset)
	if preset:
		var settings := ConfigFile.new()
		settings.set_value("online", "url", "wss://previous.example.org/v1")
		assert(settings.save("res://isolated_saves/relay.cfg") == OK)
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	game._on_profile_selected(0)
	net = game.coop
	game._title_screen.coop_requested.emit()
	net.modes.get_node("online").pressed.emit()
	if preset:
		assert(net.relay_mode == net.RelayMode.DEFAULT and not net.relay_url.visible)
		assert(net.temporary_btn.is_visible_in_tree() and net._relay_address() == preset)
		await _snap("default")
		net.host_btn.pressed.emit()
		assert(net.quick.process.is_empty() and net.peer and net.peer._url == preset)
		while net.peer: await process_frame
		assert("reach the game server" in net.info.text and net.quick.process.is_empty())
		net.relay_toggle.pressed.emit()
		assert(net.relay_url.visible and net.relay_url.text == "wss://previous.example.org/v1")
		net.relay_toggle.pressed.emit()
		assert(net._relay_address() == preset)
		net.temporary_btn.pressed.emit()
		assert(net.relay_mode == net.RelayMode.TEMPORARY)
		net.relay_toggle.pressed.emit()
		assert(net.relay_mode == net.RelayMode.DEFAULT)
		net.close()
		print("DEFAULT UI PASS preset priority, outage, manual fallback, return")
		game._menu_selected("quit")
		game._leave.pressed.emit()
		return
	assert(net.relay_mode == net.RelayMode.CUSTOM and net.quick.process.is_empty())
	net.temporary_btn.pressed.emit()
	assert(net.relay_mode == net.RelayMode.TEMPORARY and not net.relay_url.visible)
	await _snap("online")
	net.address.text = "ABCDEFGHJK"
	net.join_btn.pressed.emit()
	assert(not net.peer and "full invite" in net.info.text)
	net.address.text = "ABCDEFGHJK wss://example.org/v1"
	net.join_btn.pressed.emit()
	assert(not net.peer and "full invite" in net.info.text)
	net.relay_toggle.pressed.emit()
	assert(net.relay_url.visible and net.relay_mode == net.RelayMode.CUSTOM)
	net.temporary_btn.pressed.emit()
	net.host_btn.pressed.emit()
	var first: int = net.quick.process.pid
	net.host_game()
	assert(net.quick.process.pid == first and not net.modes.visible)
	await _snap("opening")
	net.close()
	await _wait_for_exit(first)
	net.open()
	var limited := bin.path_join("limited")
	FileAccess.open(limited, FileAccess.WRITE).close()
	net.host_btn.pressed.emit()
	while not net.host_btn.visible: await process_frame
	assert(not net.peer and "limiting" in net.info.text, net.info.text)
	DirAccess.remove_absolute(limited)
	for i in 2:
		net.host_btn.pressed.emit()
		while not net.lobby.visible:
			assert(not net.host_btn.visible, net.info.text)
			await process_frame
		var pid: int = net.quick.process.pid
		var child := FileAccess.get_file_as_string(bin.path_join("pid")).to_int()
		assert(child > 1 and _alive(child))
		assert(net._invite_text().begins_with(net.room_code + " wss://test-"))
		assert(net.copy_invite.visible and not net.copy_code.visible)
		if i == 0:
			await _snap("lobby")
			net.close()
		else:
			assert(OS.execute("/bin/kill", ["-TERM", str(child)]) == 0)
			while not net.host_btn.visible: await process_frame
			assert("closed" in net.info.text)
		await _wait_for_exit(pid)
		await _wait_for_exit(child)
		assert(net.quick.process.is_empty() and net.quick.invite_url.is_empty() and not net.peer)
		net.open()
	net.close()
	print("QUICK UI PASS cancel, throttle, retry, lobby, leave, tunnel loss, cleanup")
	game._menu_selected("quit")
	game._leave.pressed.emit()
