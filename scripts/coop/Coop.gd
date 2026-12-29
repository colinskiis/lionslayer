extends ColorRect

# Up to three invited guests. Only the host advances encounters and resolves actions.
const PORT := 28764
const BEACON := "LionSlayer-LAN-36"
const RUN_FIELDS := ["difficulty", "hp", "max_hp", "gold", "base_energy", "cub_hp", "cub_max_hp", "relic_counters", "potions", "stats_turns_taken", "stats_enemies_slain", "stats_bosses_slain", "stats_damage_dealt", "stats_cards_played", "report"]
const FIGHTER := ["absorbed_total", "hp", "max_hp", "block", "statuses", "climb_dodge_pct", "dead", "current_intent", "_phase_name", "_second_phase"]
const HAND := ["_guardian_state", "_starter_triggers", "turn_number", "extra_turn", "energy", "max_energy", "is_player_turn", "turn_ready", "combat_over", "cards_played_this_turn", "attacks_played_this_turn", "last_partner", "hand", "discard_pile", "exhaust_pile", "draw_pile", "_entries"]

@onready var main = get_parent()
@onready var local: CombatScreen = main._combat_screen
@onready var status: Label = main._top_hud.partner_label
var version := str(ProjectSettings.get_setting("application/config/version"))
const MAX_PLAYERS := 4
# Peer IDs own independent hands, readiness barriers and action counters.
var guests := {}
var party_size := 1
var party_ids := []
var my_slot := 0
var ballots := {}
var resolving := false
var voting_open := false
var map_generation := 0
var deadline := 0
var handshake := false
var host_address := ""
var confirming := false
var previous_key := ""
var saved_size := 2
var ally_rows: VBoxContainer
var ally_labels := []
var peer # ENetMultiplayerPeer for local games, OnlineLink for private rooms
var udp: PacketPeerUDP
var hosting := false
var level := 0
var active := false
var at_map := false
var fighting := false
var hero := ""
var hero_ready := false
var party_names := []
var lobby := preload("res://scripts/coop/HeroLobby.gd").new()
var rules := Label.new()
var checkpoint := ""
var pending := false
var sequence := 0
var next_beacon := 0
var next_update := 0
var ally: FighterView
var awaiting_new_run := false
var next_guide := 0
var fight_start := {}
var restoring := {}
var quitting := false
var _quit_app_after_save := false
var chest_choices := []
var chest_picks := {}
var chest_points := {}

var column := VBoxContainer.new()
var info := Label.new()
var address := LineEdit.new()
var start := Button.new()
var resume := Button.new()
var host_btn := Button.new()
var join_btn := Button.new()
const OnlineLink = preload("res://scripts/coop/OnlineLink.gd")
const OnlineMessages = preload("res://scripts/coop/OnlineMessages.gd")
var modes := HBoxContainer.new()
var relay_url := LineEdit.new()
var quick := preload("res://scripts/coop/QuickHost.gd").new()
enum RelayMode { DEFAULT, CUSTOM, TEMPORARY }
var relay_mode := RelayMode.CUSTOM
var default_relay := ""
var relay_options := HBoxContainer.new()
var relay_toggle := Button.new()
var temporary_btn := Button.new()
var invite := HBoxContainer.new()
var copy_code := Button.new()
var copy_invite := Button.new()
var notice := Label.new()
var online := false
var away := {}
var nearby := false
var bridge: Dictionary = {}
var bridge_reply := ""
var bridge_deadline := 0
var room_code := ""
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

func _bridge_path() -> String:
	return OS.get_executable_path().get_base_dir().path_join("LionNearby")

func _supports_nearby() -> bool:
	return OS.get_name() == "macOS" and OS.get_version().get_slice(".", 0).to_int() >= 12 and FileAccess.file_exists(_bridge_path())

func _select_relay(choice: RelayMode) -> void:
	if peer or not quick.process.is_empty(): return
	var entered := address.text
	relay_mode = choice
	_select_mode("online")
	if choice == RelayMode.CUSTOM:
		_parse_invite(entered)

func _select_mode(mode: String) -> void:
	if peer or not quick.process.is_empty(): return
	if udp:
		udp.close()
		udp = null
	nearby = mode == "nearby"
	online = mode == "online"
	for tab in modes.get_children():
		tab.button_pressed = tab.name == mode
		tab.modulate = Color.WHITE if tab.button_pressed else Color("bfafa1")
	relay_toggle.show()
	relay_options.visible = online and (not default_relay.is_empty() or quick.available())
	temporary_btn.visible = quick.available() and relay_mode != RelayMode.TEMPORARY
	relay_url.visible = online and relay_mode == RelayMode.CUSTOM
	invite.hide()
	address.clear()
	address.max_length = 540 if online else 45
	if online:
		host_btn.text = "Host online  ·  " + RunState.LEVELS[level]
		address.placeholder_text = "Room code or invite"
		join_btn.text = "Join with code"
		relay_toggle.text = "Use a custom relay"
		if relay_mode != RelayMode.DEFAULT and default_relay:
			relay_toggle.text = "Use default server"
		match relay_mode:
			RelayMode.DEFAULT:
				info.text = "Host from home, or join from anywhere with a room code or invite."
			RelayMode.TEMPORARY:
				address.placeholder_text = "Paste the full invite from your host"
				join_btn.text = "Join with invite"
				info.text = "Hosting opens a temporary Cloudflare tunnel for this game.\nShare the invite privately. Leaving closes the room."
			RelayMode.CUSTOM:
				if not default_relay: relay_toggle.hide()
				info.text = "Host with a relay address or paste a friend’s invite.\nOnly play with people and relays you trust."
		return
	address.placeholder_text = "Enter the host’s Nearby code to join" if nearby else "Host IP address · auto-filled when discovered"
	join_btn.text = "Join with code" if nearby else "Join game"
	host_btn.text = ("Host nearby" if nearby else "Host game") + "  ·  " + RunState.LEVELS[level]
	info.text = "Keep Wi-Fi on. Host to get a code, or enter a friend’s code." if nearby else "Host or join a game, then choose your hero together."

	if not nearby:
		udp = PacketPeerUDP.new()
		if udp.bind(PORT + 1, "0.0.0.0") != OK:
			udp = null
			info.text = "Discovery unavailable. Enter the host’s Wi-Fi address below."

func _start_bridge() -> void:
	bridge = OS.execute_with_pipe(_bridge_path(), ["host" if hosting else "guest", str(PORT + 2)], false)
	if bridge.is_empty():
		_bridge_error("Could not launch Nearby. Check that both Macs have the full app.")
		return
	bridge.stdio.store_line(room_code)
	bridge.stdio.flush()
	bridge_reply = ""
	bridge_deadline = Time.get_ticks_msec() + 35000
	host_btn.hide()
	join_btn.hide()
	modes.hide()
	relay_url.hide()
	address.hide()
	info.text = "Opening nearby room…" if hosting else "Looking for the nearby host… Keep both Macs awake with Wi-Fi on."

func _bridge_error(message: String) -> void:
	var retry := "" if hosting else room_code
	close()
	open(message)
	address.text = retry

func _poll_bridge(now: int) -> void:
	if not OS.is_process_running(bridge.pid):
		if active:
			_disconnected()
		else:
			_bridge_error("Nearby closed. Check Local Network access and try hosting again.")
		return
	if not bridge_deadline:
		return
	if now >= bridge_deadline:
		_bridge_error("Nearby timed out. Check the code and Local Network access on both Macs.")
		return
	var pipe: FileAccess = bridge.stdio
	for i in 8:
		var part := pipe.get_buffer(1)
		if part.is_empty(): return
		if part[0] == 10:
			bridge_deadline = 0
			if hosting and bridge_reply == "0":
				host_address = room_code.substr(0,4) + "  " + room_code.substr(4,4) + "  " + room_code.substr(8)
				_lobby()
			elif not hosting and bridge_reply.is_valid_int() and int(bridge_reply) > 0 and int(bridge_reply) <= 65535:
				_join_peer("127.0.0.1", int(bridge_reply))
			else:
				_bridge_error("Nearby could not open the room.")
			return
		if part[0] < 48 or part[0] > 57 or bridge_reply.length() >= 5:
			_bridge_error("Unexpected Nearby response.")
			return
		bridge_reply += char(part[0])

func _stop_bridge() -> void:
	bridge_deadline = 0
	if not bridge.is_empty() and OS.is_process_running(bridge.pid):
		OS.kill(bridge.pid)
	bridge = {}
	room_code = ""

func _exit_tree() -> void:
	quick.stop()
	_stop_bridge()


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("130d11")
	var scenery := TextureRect.new()
	scenery.texture = UITheme.load_tex(GameData.ACTS[0].bg)
	scenery.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scenery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scenery.modulate.a = 0.27
	scenery.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(scenery)
	z_index = 200
	UITheme.backdrop(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	panel.add_child(margin)
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Co-op  ·  2–4 players  ·  v" + version
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	rules.text = "Use the same game version and connection mode on every device.\nVote on the route together. The host sets difficulty.\nWin the fight to bring fallen heroes back with 1 HP on the map."
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(rules)
	info.custom_minimum_size = Vector2(510, 54)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", Color("ffe4ac"))
	info.add_theme_constant_override("outline_size", 5)
	column.add_child(info)
	column.add_child(lobby)
	lobby.picked.connect(_pick_hero)
	lobby.ready_pressed.connect(_toggle_ready)
	address.placeholder_text = "Host IP address · auto-filled when discovered"
	address.max_length = 45
	address.text_submitted.connect(func(_value):
		if join_btn.is_visible_in_tree():
			join_game())
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override("separation", 10)
	column.add_child(modes)
	nearby = _supports_nearby()
	var group := ButtonGroup.new()
	for mode in ["nearby", "lan", "online"]:
		if mode == "nearby" and not nearby: continue
		var tab := Button.new()
		tab.name = mode
		tab.toggle_mode = true
		tab.button_group = group
		tab.custom_minimum_size.x = 156
		_button(tab, {"lan":"Wi-Fi LAN", "nearby":"Nearby Mac", "online":"Online"}[mode], _select_mode.bind(mode), modes)
		tab.add_theme_stylebox_override("pressed", UITheme.make_panel_style(Color("502f16ea"), UITheme.COL_GOLD))
	relay_url.placeholder_text = "Relay address  ·  wss://…/v1"
	relay_url.max_length = 540
	relay_url.text_changed.connect(_parse_invite)
	address.text_changed.connect(_parse_invite)
	# A pasted invite or remembered custom address never replaces the trusted default.
	default_relay = OS.get_environment("LS_RELAY_URL").strip_edges()
	if not default_relay:
		default_relay = str(ProjectSettings.get_setting("online/relay_url", "")).strip_edges()
		if _temporary_url(default_relay): default_relay = ""
	if default_relay:
		relay_mode = RelayMode.DEFAULT
	var settings := ConfigFile.new()
	if settings.load("user://relay.cfg") == OK:
		relay_url.text = str(settings.get_value("online", "url", ""))
		if _temporary_url(relay_url.text): relay_url.clear()
	column.add_child(relay_url)
	column.add_child(address)
	invite.alignment = BoxContainer.ALIGNMENT_CENTER
	invite.add_theme_constant_override("separation", 12)
	column.add_child(invite)
	_button(copy_code, "Copy room code", _copy_code, invite)
	_button(copy_invite, "Copy invite", _copy_invite, invite)
	notice.hide()
	notice.z_index = 350
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_stylebox_override("normal", UITheme.make_panel_style(Color("271b16fa"), UITheme.COL_GOLD))
	notice.add_theme_color_override("font_color", UITheme.COL_GOLD)
	var overlay := CanvasLayer.new()
	overlay.layer = 4
	add_child(overlay)
	overlay.add_child(notice)
	notice.set_anchors_preset(PRESET_CENTER_TOP)
	notice.offset_left = -210
	notice.offset_right = 210
	notice.offset_top = 47
	notice.offset_bottom = 84
	_button(host_btn, "Host game", host_game)
	_button(join_btn, "Join game", join_game)
	relay_options.alignment = BoxContainer.ALIGNMENT_CENTER
	relay_options.add_theme_constant_override("separation", 36)
	column.add_child(relay_options)
	_button(relay_toggle, "Use a custom relay", func():
		if relay_mode != RelayMode.DEFAULT and default_relay:
			_select_relay(RelayMode.DEFAULT)
		else:
			_select_relay(RelayMode.CUSTOM), relay_options)
	_button(temporary_btn, "Use temporary hosting", _select_relay.bind(RelayMode.TEMPORARY), relay_options)
	relay_toggle.flat = true
	temporary_btn.flat = true
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 24)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(actions)
	_button(Button.new(), "Back to heroes", close, actions)
	_button(resume, "Resume together", begin.bind(true), actions)
	_button(start, "Start together", _new_game, actions)
	for btn in [start, resume, host_btn, join_btn]:
		btn.custom_minimum_size.x = 210
		btn.add_theme_stylebox_override("normal", UITheme.make_panel_style(Color("502f16ea"), UITheme.COL_GOLD))
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_join_failed)
	multiplayer.server_disconnected.connect(_disconnected)
	multiplayer.peer_disconnected.connect(_peer_left)

func _peer_left(id: int) -> void:
	if hosting and guests.has(id):
		if active or confirming:
			_disconnected()
		else:
			guests.erase(id)
			_lobby()

func _copy_code() -> void:
	DisplayServer.clipboard_set(room_code)
	copy_code.text = "Code copied"
	copy_invite.text = "Copy invite"

func _temporary_url(url: String) -> bool:
	return url.strip_edges().to_lower().get_slice("://", 1).get_slice("/", 0).get_slice(":", 0).ends_with(".trycloudflare.com")

func _relay_address() -> String:
	return default_relay if relay_mode == RelayMode.DEFAULT else relay_url.text.strip_edges()

func _invite_text() -> String:
	var url: String = quick.invite_url if relay_mode == RelayMode.TEMPORARY else _relay_address()
	if "/host/" in url: return room_code
	return room_code + " " + url

func _copy_invite() -> void:
	DisplayServer.clipboard_set(_invite_text())
	copy_invite.text = "Invite copied"
	copy_code.text = "Copy room code"

# Pasting a full invite fills both visible fields. Connecting still requires Join.
func _parse_invite(value: String) -> void:
	if not online or peer or relay_mode != RelayMode.CUSTOM: return
	var fields := value.strip_edges().split(" ", false)
	if fields.size() != 2 or fields[0].length() != 10 or not fields[1].begins_with("wss://"): return
	address.text = fields[0].to_upper()
	relay_url.text = fields[1]
	relay_url.caret_column = 0
	info.text = "Review the relay address above before joining."

func _open_online(code := "", url := "") -> void:
	if not url: url = _relay_address()
	if not url:
		info.text = "Enter the relay address first. Everyone must use the same relay."
		relay_url.grab_focus()
		return
	var link := OnlineLink.new()
	add_child(link)
	peer = link
	hosting = code.is_empty()
	_connect_peer()
	info.text = "Opening a private room…" if hosting else "Joining the party…"
	link.opened.connect(func(key: String):
		if peer != link: return
		room_code = key
		var shareable := url.begins_with("wss://") and not "/host/" in url
		if relay_mode == RelayMode.CUSTOM and not OS.has_environment("LS_RELAY_URL") and shareable and not _temporary_url(url):
			var settings := ConfigFile.new()
			settings.set_value("online", "url", url)
			settings.save("user://relay.cfg")
		if hosting:
			host_address = key.left(5) + "  " + key.right(5)
			copy_code.text = "Copy room code"
			copy_invite.text = "Copy invite"
			copy_code.visible = relay_mode != RelayMode.TEMPORARY
			copy_invite.visible = relay_mode == RelayMode.TEMPORARY or shareable
			invite.show()
			_lobby()
		else:
			_connected())
	link.received.connect(func(sender: int, kind: String, data: Array):
		if peer == link: _online_message(sender, kind, data))
	link.left.connect(func(id: int):
		if peer == link:
			_interrupted(id, false)
			_peer_left(id))
	link.interrupted.connect(func(id: int, missing: bool):
		if peer == link: _interrupted(id, missing))
	link.failed.connect(func(reason: String):
		if peer == link: _online_failure(reason))
	link.open(url, BEACON + "-" + version, code)

func _interrupted(id: int, missing: bool) -> void:
	if missing: away[id] = true
	else: away.erase(id)
	notice.visible = not away.is_empty()
	if away.has(0): notice.text = "Reconnecting to the room…"
	elif away.has(1): notice.text = "Waiting for the host to reconnect…"
	else: notice.text = "Waiting for a player to reconnect…"

func _online_failure(reason: String) -> void:
	if active:
		_disconnected()
		return
	var attempted := address.text
	var initial_host := hosting and room_code.is_empty()
	var message: String = {
		"url":"Enter a secure relay address starting with wss://.",
		"connection":"Couldn’t reach the relay. Check the address and your connection.",
		"missing":"Room not found. Check the code and relay address.",
		"version":"Different game versions. Open v%s on every device." % version,
		"locked":"Hosting is restricted to the home network. You can still join with a code." if initial_host else "This room has already started. Ask the host for a new room.",
		"invalid":"Check the room code and relay address.",
		"full":"This room already has four players.",
		"busy":"The relay is busy. Try again later.",
		"expired":"Seat expired. Recreate the room with the same host, party size and profiles. Choose Resume together.",
		"closed":"The host closed the room."
	}.get(reason, "Couldn’t connect to this room. Check the code and relay.")
	if relay_mode == RelayMode.DEFAULT:
		if reason == "missing": message = "Room not found. Check the code with your host."
		if reason in ["connection", "url"]:
			message = "Can’t reach the game server. Try again or choose another connection."
	if relay_mode == RelayMode.TEMPORARY and reason in ["connection", "missing", "url"]:
		message = "Couldn’t reach the room. Ask the host for a fresh invite." if not hosting else "Couldn’t open the room. Try hosting again."
	close()
	open(message)
	address.text = attempted

func _button(btn: Button, title: String, callback: Callable, parent: Container = column) -> void:
	btn.text = title
	btn.custom_minimum_size.y = 40
	UITheme.style_button(btn, UITheme.COL_GOLD)
	btn.pressed.connect(callback)
	parent.add_child(btn)

func open(message := "") -> void:
	hero = ""
	hero_ready = false
	rules.show()
	lobby.hide()
	start.disabled = false
	hosting = false
	deadline = 0
	level = main._title_screen.difficulty
	_select_mode("online" if online else ("nearby" if nearby else "lan"))
	show()
	main._title_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if message: info.text = message
	modes.show()
	host_btn.show()
	join_btn.show()
	address.show()
	address.clear()
	resume.hide()
	start.hide()

func _connect_peer() -> void:
	if udp:
		udp.close()
	udp = null
	# Guests only talk to the host. No guest-to-guest ENet channels are needed.
	if not online:
		multiplayer.server_relay = false
		multiplayer.multiplayer_peer = peer
	modes.hide()
	relay_options.hide()
	relay_url.hide()
	host_btn.hide()
	join_btn.hide()
	address.hide()
	RunState.coop_slot = "coop_host_" if hosting else "coop_guest_"
	var save := RunState.get_saved_run_info()
	checkpoint = save.get("checkpoint", "")
	saved_size = save.get("party_size", 2)
	var slot := RunState.coop_slot
	RunState.coop_slot = slot + "backup_"
	previous_key = RunState.get_saved_run_info().get("checkpoint", "")
	RunState.coop_slot = slot

func host_game() -> void:
	if peer or not quick.process.is_empty(): return
	if online:
		if relay_mode == RelayMode.TEMPORARY:
			if not quick.start():
				info.text = "Couldn’t start online hosting. Check that you have the full Mac app."
				return
			hosting = true
			modes.hide()
			relay_options.hide()
			address.hide()
			host_btn.hide()
			join_btn.hide()
			info.text = "Opening your private room…\nConnecting through Cloudflare. This can take up to a minute."
			return
		_open_online()
		return
	peer = ENetMultiplayerPeer.new()
	if nearby:
		peer.set_bind_ip("127.0.0.1")
	else:
		peer.set_bind_ip("0.0.0.0")
	if peer.create_server(PORT + 2 if nearby else PORT, MAX_PLAYERS - 1) != OK:
		info.text = "Could not host. Check for another game on this device."
		peer = null
		return
	hosting = true
	_connect_peer()
	if nearby:
		room_code = ""
		for byte in Crypto.new().generate_random_bytes(12):
			room_code += CODE_ALPHABET[byte % 32]
		_start_bridge()
		return
	udp = PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	udp.set_dest_address("255.255.255.255", PORT + 1)
	var ips := PackedStringArray()
	for adapter in IP.get_local_interfaces():
		for ip in adapter.addresses:
			if not "." in ip or ":" in ip or ip.begins_with("127.") or ip.begins_with("169.254."):
				continue
			if adapter.name == "en0":
				ips.insert(0, ip)
			elif not adapter.name.begins_with("utun"):
				ips.append(ip)
	host_address = "  ·  ".join(ips) if ips.size() else "Check Wi-Fi in System Settings"
	_lobby()

func _profile_name() -> String:
	return str(Compendium.profiles[Compendium.active_profile_idx].name).strip_edges().left(20)

func _pick_hero(id: String) -> void:
	if not peer or active or confirming or hero_ready or not Compendium.is_hero_unlocked(id):
		return
	AudioManager.play("click")
	hero = id
	_sync_pick()

func _toggle_ready() -> void:
	if not peer or active or confirming or hero.is_empty():
		return
	AudioManager.play("click")
	hero_ready = not hero_ready
	_sync_pick()

func _sync_pick() -> void:
	if hosting:
		_lobby()
	else:
		_send("select", [hero, hero_ready])

func _party_ready() -> bool:
	return hero_ready and not guests.is_empty() and guests.values().all(func(g): return g.hero_ready)

func _show_lobby(players: Array, own: int, locked: bool) -> void:
	my_slot = own
	party_size = players.size()
	party_names = players.map(func(p): return p[0])
	rules.hide()
	lobby.refresh(players, own, locked)
	if locked:
		info.text = "Waiting for everyone to confirm the new run…"
		return
	var count := players.filter(func(p): return p[2]).size()
	var line := "%s   •   %d / %d ready" % [RunState.LEVELS[level], count, party_size]
	if hosting:
		if party_size == 1: line += "   •   Waiting for players…"
		if online and relay_mode == RelayMode.TEMPORARY:
			info.text = "Room open   •   Send your friends the full invite\n" + line
		else:
			info.text = ("Room code   " if online else ("Nearby code   " if nearby else "Host IP   ")) + host_address + "\n" + line
	else:
		info.text = "Joined " + players[0][0] + "’s party\n" + line

func _lobby() -> void:
	var players := [[_profile_name(), hero, hero_ready]]
	var matches := not checkpoint.is_empty() and saved_size == guests.size() + 1
	var old_matches := not previous_key.is_empty() and saved_size == guests.size() + 1
	for guest in guests.values():
		players.append([guest.name, guest.hero, guest.hero_ready])
		matches = matches and checkpoint in guest.keys_saved
		old_matches = old_matches and previous_key in guest.keys_saved
	_show_lobby(players, 0, confirming)
	start.visible = not confirming and not guests.is_empty()
	start.disabled = not _party_ready()
	resume.visible = start.visible and (matches or old_matches)
	resume.set_meta("key", checkpoint if matches else previous_key)
	start.text = "New run · replace co-op saves" if checkpoint or guests.values().any(func(g): return g.keys_saved.size() > 0) else "Start together"
	var slot := 1
	for id in guests:
		_send("lobby", [players, level, slot, confirming], id)
		slot += 1

func join_game() -> void:
	if peer or not quick.process.is_empty(): return
	handshake = false
	if online:
		if relay_mode == RelayMode.TEMPORARY:
			var parts := address.text.strip_edges().split(" ", false)
			var valid := RegEx.create_from_string(r"^wss://[a-z0-9-]+\.trycloudflare\.com/v1$")
			if parts.size() != 2 or not valid.search(parts[1]) or parts[0].length() != 10 \
					or not Array(parts[0].to_upper().split("")).all(func(c): return c in CODE_ALPHABET):
				info.text = "Paste the full invite, including the code and address."
				return
			_open_online(parts[0].to_upper(), parts[1])
			return
		var input := address.text.strip_edges()
		if relay_mode == RelayMode.CUSTOM and "://" in input:
			info.text = "Paste the 10-character code followed by a secure relay address."
			_parse_invite(input)
			return
		if relay_mode == RelayMode.DEFAULT and "://" in input:
			var parts := input.split(" ", false)
			if parts.size() != 2 or parts[1] != default_relay:
				info.text = "This invite uses a different server. Choose a custom relay to review it."
				return
			input = parts[0]
		var code := input.to_upper().replace(" ", "").replace("-", "")
		if code.length() != 10 or not Array(code.split("")).all(func(c): return c in CODE_ALPHABET):
			info.text = "Enter the 10 characters shown by the host."
			return
		_open_online(code)
		return
	if nearby:
		room_code = address.text.to_upper().replace(" ", "").replace("-", "")
		if room_code.length() != 12 or not Array(room_code.split("")).all(func(c): return c in CODE_ALPHABET):
			info.text = "Enter the 12 characters shown on the host Mac."
			return
		hosting = false
		_start_bridge()
		return
	var ip := address.text.strip_edges()
	if not ip.is_valid_ip_address() or ":" in ip:
		info.text = "Enter the numeric IPv4 address shown on the host device."
		return
	_join_peer(ip, PORT)

func _join_peer(ip: String, port: int) -> void:
	hosting = false
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		if nearby:
			peer = null
			_bridge_error("Nearby could not open the local game connection.")
			return
		info.text = "Could not join. Check the host address."
		peer = null
		return
	_connect_peer()
	deadline = Time.get_ticks_msec() + 12000
	info.text = "Found nearby host. Joining…" if nearby else "Connecting to %s… Allow local network access on both devices." % ip

func _new_game() -> void:
	if hosting:
		if confirming or not _party_ready(): return
		confirming = true
		_lobby()
		start.hide()
		resume.hide()
		peer.refuse_new_connections = true
		for id in guests:
			if guests[id].keys_saved.size() > 0:
				guests[id].accepted = false
				_send("confirm", [], id)
		_check_accepts()
	elif awaiting_new_run:
		_send("accept", [])
		start.hide()
		info.text = "Ready. Waiting for other players…"

func _check_accepts() -> void:
	if guests.values().all(func(g): return g.accepted):
		begin(false)
	else:
		info.text = "Waiting for everyone to confirm the new run…"

func _connected() -> void:
	handshake = true
	info.text = "Connected. Checking game version…"
	var keys := []
	for key in [checkpoint, previous_key]:
		if key:
			keys.append(key)
	_send("hello", [BEACON, _profile_name(), keys])

func _join_failed() -> void:
	if not peer:
		return
	if online:
		_online_failure("connection")
		return
	if nearby:
		_bridge_error("Nearby host found but the game did not reply. Check both game versions.")
		return
	var attempted := address.text
	var issue := "Host reached, but the lobby didn’t respond. Check v%s on both devices." % version if handshake else "No reply from %s. Check the IP and use the same non-guest Wi-Fi." % attempted
	close()
	var hint := "On Mac, check Privacy & Security → Local Network." if OS.get_name() == "macOS" else "Check local network permissions on both devices."
	open(issue + "\n" + hint)
	address.text = attempted

func _disconnected() -> void:
	if not peer:
		return
	if quitting and not hosting:
		_finish_save_and_quit()
		return
	if main._end_modal.visible or (active and main._current_screen == main._reward_screen and main._reward_screen._was_boss and RunState.act_index == GameData.ACTS.size() - 1):
		# The final rewards and victory report are local once the Emperor falls.
		_drop_connection()
		return
	if not active and not hosting and deadline:
		_join_failed()
		return
	var had_save := active and not checkpoint.is_empty()
	if active:
		main._settings_modal.hide()
		main._top_hud._potion_popup.hide()
		main._return_to_title()
	else:
		close()
	if online:
		open("Room closed. Create a new room with the same host, party size and profiles.\nChoose Resume together." if had_save else "Room closed. Host or join a new room.")
	else:
		open("Connection ended. Reconnect to resume the last shared save.")

func _drop_connection() -> void:
	quick.stop()
	away.clear()
	notice.hide()
	_stop_bridge()
	deadline = 0
	if peer:
		peer.close()
		peer = null
		if not online:
			multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if udp:
		udp.close()
		udp = null

func close() -> void:
	_quit_app_after_save = false
	quitting = false
	restoring = {}
	fight_start = {}
	chest_choices = []
	chest_picks.clear()
	chest_points.clear()
	main._reward_screen.cancel_contest()
	main._reward_screen.party = null
	active = false
	fighting = false
	at_map = false
	pending = false
	awaiting_new_run = false
	_drop_connection()
	_clear_ally()
	for member in local.teammates:
		member.stop_combat()
		member.queue_free()
	local.teammates.clear()
	guests.clear()
	party_size = 1
	confirming = false
	local.network = null
	_reset_ballots()
	main._map_screen.party = null
	main._map_screen.ink.party = null
	main._map_screen.ink.set_party([])
	party_ids.clear()
	party_names.clear()
	lobby.hide()
	main._map_screen.can_choose = true
	main._top_hud._potion_popup.set_item_disabled(1, false)
	main._title_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	RunState.coop_slot = ""
	RunState.blocked_party_relics.clear()
	status.hide()
	hide()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not quick.closing.is_empty(): quick.reap()
	if not quick.process.is_empty():
		var result := quick.poll(now)
		if result == "limited":
			close()
			open("Cloudflare is limiting new rooms. Try again later or use a custom relay.")
			return
		if result == "failed":
			if active:
				_disconnected()
			else:
				var starting := quick.invite_url.is_empty()
				close()
				open("The public room couldn’t be reached. Try later or use a custom relay." if starting else "The tunnel closed. Try hosting again.")
			return
		if result: _open_online("", result)
	if not bridge.is_empty():
		_poll_bridge(now)
	if deadline and now >= deadline:
		_join_failed()
		return
	if visible and udp and not nearby:
		if hosting and peer:
			if now >= next_beacon and not confirming and party_size < MAX_PLAYERS:
				udp.put_packet(BEACON.to_utf8_buffer())
				next_beacon = now + 1000
		elif udp.get_available_packet_count():
			var packet := udp.get_packet().get_string_from_utf8()
			if packet == BEACON and address.text.is_empty() and not address.has_focus():
				address.text = udp.get_packet_ip()
				info.text = "Found host at %s. Click Join game." % address.text
			elif packet.begins_with("LionSlayer-LAN-") and packet != BEACON and address.text.is_empty():
				info.text = "Different Lion Slayer version found. Open v%s on every device." % version
	if fighting and hosting and now >= next_update:
		next_update = now + 50
		_publish()

func _send(kind: String, data: Array, id := 0) -> void:
	if not peer:
		return
	if online:
		if not hosting or id:
			peer.send(id if hosting else 1, kind, data)
		else:
			for guest_id in guests:
				peer.send(guest_id, kind, data)
	elif not hosting:
		_receive.rpc_id(1, kind, data)
	elif id:
		_receive.rpc_id(id, kind, data)
	else:
		for guest_id in guests:
			_receive.rpc_id(guest_id, kind, data)

@rpc("any_peer", "call_remote", "reliable")
func _receive(kind: String, data: Array) -> void:
	if not online: _dispatch(multiplayer.get_remote_sender_id(), kind, data)

func _online_message(sender: int, kind: String, data: Array) -> void:
	if not OnlineMessages.valid(hosting, sender, kind, data, party_size):
		if hosting: peer.disconnect_peer(sender)
		else: _online_failure("invalid")
		return
	if not hosting and kind == "state" and fighting:
		if data[6] != my_slot or data[4].size() != local.enemies.size() or not OnlineMessages.fields_match(RunState, RUN_FIELDS, data[1]) or not OnlineMessages.fields_match(local, HAND, data[2]):
			_online_failure("invalid")
			return
	if hosting and kind == "ready" and active and guests.has(sender) and not fighting and not guests[sender].ready and data[0] != party_ids[guests[sender].slot]:
		peer.disconnect_peer(sender)
		return
	match kind:
		"_pointer": _map_pointer(sender, data[0], data[1], data[2])
		"_hand": _chest_pointer(sender, data[0], data[1], data[2])
		_: _dispatch(sender, kind, data)

func _dispatch(sender: int, kind: String, data: Array) -> void:
	if hosting:
		if kind == "hello" and (active or confirming) and not guests.has(sender):
			peer.disconnect_peer(sender)
			return
		if kind == "hello" and not active and not confirming and not guests.has(sender):
			if data.size() != 3 or data[0] != BEACON or not data[1] is String or not data[2] is Array or guests.size() >= MAX_PLAYERS - 1:
				peer.disconnect_peer(sender)
				return
			guests[sender] = {"name":data[1].strip_edges().left(20), "hero":"", "hero_ready":false, "keys_saved":data[2], "accepted":true, "ready":false, "saved":false, "ack":0, "digest":-1}
			_lobby()
			return
		if not guests.has(sender):
			return
		var guest: Dictionary = guests[sender]
		if not active:
			if not confirming and kind == "select" and data.size() == 2 and data[0] is String and GameData.HEROES.has(data[0]) and data[1] is bool:
				if not guest.hero_ready or guest.hero == data[0]:
					guest.hero = data[0]
					guest.hero_ready = data[1]
					_lobby()
			elif confirming and kind == "accept":
				guest.accepted = true
				_check_accepts()
		elif quitting:
			if kind == "quit_saved" and data == [checkpoint]:
				guest.saved = true
				if guests.values().all(func(g): return g.saved):
					_finish_save_and_quit()
		elif kind == "quit_request":
			save_and_quit()
		elif kind == "loaded" and not restoring.is_empty() and not guest.ready:
			if not _import_guest(data, guest.screen):
				_disconnected()
				return
			guest.ready = true
			if guests.values().all(func(g): return g.ready):
				party_ids = [RunState.hero_id]
				for g in guests.values():
					g.ready = false
					g.screen.run_state.act_index = RunState.act_index
					party_ids.append(g.screen.run_state.hero_id)
				RunState.blocked_party_relics = _owned_party_relics()
				_send("restore", [party_ids, RunState.blocked_party_relics])
				_resume_room()
		elif kind == "pick" and data.size() == 2 and data[0] == checkpoint and data[1] is String:
			_record_pick(guest.slot, data[1])
		elif kind == "saved" and at_map and data == [checkpoint]:
			guest.saved = true
			if guests.values().all(func(g): return g.saved):
				_send("voting", [checkpoint])
				_open_ballot()
		elif kind == "vote" and data.size() == 2 and data[0] == checkpoint and data[1] is String:
			_record_vote(guest.slot, data[1])
		elif kind == "click" and data.size() == 2 and data[0] == RunState.act_index and _valid_point(data[1]):
			_relay_point(guest.slot, data[1], true)
		elif kind == "mark" and data.size() == 4 and data[0] == RunState.act_index:
			if data[1] in ["pen","eraser","clear"] and _valid_point(data[2]) and _valid_point(data[3]):
				mark_map(data[1], data[2], data[3])
		elif kind == "ready" and not guest.ready and not fighting:
			if not _import_guest(data, guest.screen):
				_disconnected()
				return
			guest.ready = true
			_try_map()
		elif kind == "skip_victory" and fighting and local.victory_active:
			local._skip_victory = true
		elif kind == "action" and fighting and data.size() == 5:
			_apply_action(data, guest)
		return
	if sender != 1:
		return
	if not active:
		if kind == "lobby":
			deadline = 0
			level = data[1]
			confirming = data[3]
			_show_lobby(data[0], data[2], confirming)
		elif kind == "confirm":
			info.text = "Start a new run together? This replaces your guest checkpoint."
			awaiting_new_run = true
			start.text = "Replace co-op save"
			start.show()
		elif kind == "begin" and data.size() == 5:
			if data[0] == "" and (checkpoint or previous_key) and not (awaiting_new_run and not start.visible):
				_disconnected()
				return
			level = data[1]
			party_size = data[2]
			party_ids = data[3]
			my_slot = data[4]
			if data[0] == "": hero = party_ids[my_slot]
			resume.set_meta("key", data[0])
			begin(data[0] != "")
		return
	if quitting: return
	match kind:
		"save_quit":
			if _save_for_exit(data[0]):
				_send("quit_saved", [checkpoint])
		"restore":
			if not restoring.is_empty():
				party_ids = data[0]
				RunState.blocked_party_relics = data[1]
				_resume_room()
		"picks":
			if data[0] == checkpoint and not chest_choices.is_empty():
				_update_picks(data[1], data[2], data[3])
		"voting":
			if at_map and data == [checkpoint]: _open_ballot()
		"votes":
			if at_map and data[0] == checkpoint: _display_votes(data[1], data[2])
		"click":
			if data[0] == RunState.act_index:
				main._map_screen.ink.pointer(data[1], data[2], true)
		"mark":
			if data[0] == RunState.act_index:
				main._map_screen.ink.apply_mark(data[1], data[2], data[3])
		"played":
			if fighting: _show_action(data)
		"map":
			if at_map:
				RunState.map_rows = data[0]
				if data[4]:
					RunState.relic_counters.party_path = 1
					RunState.mystery_chests.assign(data[5])
				RunState.map_marks.assign(data[2])
				party_ids = data[3]
				RunState.blocked_party_relics = data[6]
				main._map_screen.ink.set_party(party_ids)
				if _save_map(data[1]):
					_send("saved", [checkpoint])
					main._map_screen.refresh_map(false)
		"room":
			if at_map and data[0] in RunState.get_available_next_node_ids():
				_depart()
				RunState.visit_node(data[0])
				if RunState.knows_path(): RunState.mystery_chests.assign(data[5])
				chest_choices = data[4]
				_enter_room(data[1], data[2], data[3])
		"relic":
			if data.size() == 1 and (fighting or data[0] == "hushbell"):
				RunState.trigger_relic(data[0])
		"reward_text":
			if fighting and data.size() == 1:
				local._show_reward(data[0])
		"victory":
			if fighting:
				local.victory_active = true
				local._show_turn_banner("VICTORY!")
				AudioManager.set_act_music(RunState.act_index)
		"state":
			if fighting:
				_sync(data)
		"result":
			if fighting:
				if data[0]:
					main._on_combat_won(local.encounter_kind)
				else:
					main._on_combat_lost()

func begin(continuing: bool) -> void:
	if active or not peer or (hosting and (guests.is_empty() or (not continuing and not _party_ready()) or (continuing and not resume.visible))):
		return
	var key: String = resume.get_meta("key", "") if continuing else ""
	deadline = 0
	if hosting:
		peer.refuse_new_connections = true
		party_ids = [RunState.hero_id if continuing else hero]
		my_slot = 0
		for g in guests.values():
			g.slot = party_ids.size()
			party_ids.append(g.hero)
		for id in guests:
			_send("begin", [key, level, party_size, party_ids, guests[id].slot], id)
		for id in guests:
			var guest: Dictionary = guests[id]
			var remote := CombatScreen.new()
			remote.secondary = true
			remote.run_state = preload("res://scripts/core/RunState.gd").new()
			remote.add_child(remote.run_state)
			remote.run_state.relic_triggered.connect(_relay_relic.bind(id))
			remote.reward_text.connect(_relay_reward.bind(id))
			remote.leader = local
			local.teammates.append(remote)
			guest.screen = remote
			remote.hide()
			add_child(remote)
	active = true
	main._reward_screen.party = self
	main._map_screen.party = self
	main._map_screen.ink.party = self
	if not continuing:
		main._map_screen.ink.set_party(party_ids)
	lobby.hide()
	hide()
	status.show()
	status.text = "Co-op"
	local.network = self
	if continuing:
		var slot := RunState.coop_slot
		if key != checkpoint:
			RunState.coop_slot = slot + "backup_"
		var saved := RunState.load_saved_run()
		RunState.coop_slot = slot
		if saved.is_empty() or saved.get("checkpoint") != key:
			_disconnected()
			return
		checkpoint = key
		restoring = saved
		if not hosting:
			_send("loaded", _player_data())
	else:
		var slot := RunState.coop_slot
		RunState.coop_slot = slot + "backup_"
		RunState.delete_saved_run()
		RunState.coop_slot = slot
		main._on_hero_chosen(hero, level)
		status.text = "Co-op  ·  " + RunState.LEVELS[level]

func _fields(source: Object, keys: Array) -> Dictionary:
	var output := {}
	for key in keys:
		output[key] = source.get(key)
	return output

func _restore(target: Object, keys: Array, values: Dictionary) -> void:
	for key in keys:
		target.set(key, values[key])

func arrive() -> void:
	# Revive before sending player data or writing the shared checkpoint.
	RunState.revive_fallen_hero()
	# A new act has independently generated maps until the host shares its layout.
	# Mid-act, players can mark a stop before everyone has finished this room.
	main._map_screen.can_choose = hosting or not RunState.current_node_id.is_empty()
	main._top_hud._potion_popup.set_item_disabled(1, true)
	at_map = true
	status.text = "Choose a stop" if main._map_screen.can_choose else "Waiting for party…"
	if hosting:
		_try_map()
	else:
		_send("ready", _player_data())

func _player_data() -> Array:
	var cards := []
	for card in RunState.deck:
		cards.append(RunState.BlessingCards.pack(card))
	return [RunState.hero_id, cards, RunState.relics, _fields(RunState, RUN_FIELDS)]

func _import_guest(data: Array, remote: CombatScreen) -> bool:
	if data.size() != 4 or not GameData.HEROES.has(data[0]) or not data[1] is Array or not data[2] is Array or not data[3] is Dictionary:
		return false
	var run := remote.run_state
	run.hero_id = data[0]
	run.deck.clear()
	for entry in data[1]:
		if not entry is Dictionary or not GameData.CARDS.has(entry.get("id","")) or GameData.CARDS[entry.id].has("token_icon"):
			return false
		run.deck.append(RunState.BlessingCards.restore(entry))
	for id in data[2]:
		if not GameData.RELICS.has(id):
			return false
	run.relics = data[2]
	if not OnlineMessages.fields_match(run, RUN_FIELDS, data[3]): return false
	for id in data[3].potions:
		if not GameData.POTIONS.has(id):
			return false
	_restore(run, RUN_FIELDS, data[3])
	run.rng.randomize()
	return true

func _try_map() -> void:
	if not at_map or not guests.values().all(func(g): return g.ready):
		return
	for member in local.teammates:
		member.run_state.act_index = RunState.act_index
		if member.run_state.has_relic("hidden_path"):
			RunState.relic_counters.party_path = 1
	if RunState.knows_path(): RunState.peek_mystery_is_chest()
	var key := Crypto.new().generate_random_bytes(12).hex_encode()
	if _save_map(key):
		party_ids = [RunState.hero_id]
		for member in local.teammates:
			party_ids.append(member.run_state.hero_id)
		main._map_screen.ink.set_party(party_ids)
		RunState.blocked_party_relics = _owned_party_relics()
		_send("map", [RunState.map_rows, key, RunState.map_marks, party_ids, RunState.knows_path(), RunState.mystery_chests, RunState.blocked_party_relics])

func _save_map(key: String, payload := {}) -> bool:
	if RunState.has_saved_run() and RunState.get_saved_run_info().get("checkpoint") == checkpoint:
		var path := RunState._run_save_path()
		var slot := RunState.coop_slot
		RunState.coop_slot = slot + "backup_"
		var backup := RunState._run_save_path()
		RunState.coop_slot = slot
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup)) != OK:
			_save_error()
			return false
	checkpoint = key
	if payload.is_empty():
		payload = RunState.snapshot({"screen":"map"})
	payload.resume.merge({"checkpoint":key, "party_size":party_size}, true)
	if not RunState.write_snapshot(payload) or RunState.get_saved_run_info().get("checkpoint") != key:
		_save_error()
		return false
	status.text = "Waiting for party…"
	return true

func _save_error() -> void:
	_disconnected()
	info.text = "Could not save co-op progress. Check free space on this device."

func _depart() -> void:
	chest_choices = []
	chest_picks.clear()
	chest_points.clear()
	_reset_ballots()
	main._map_screen.can_choose = false
	for g in guests.values():
		g.ready = false
		g.saved = false
	at_map = false
	status.text = "Co-op  ·  Finish the room to regroup"
	main._top_hud._potion_popup.set_item_disabled(1, false)

func choose(node: Dictionary) -> void:
	_depart()
	# Resolve a question mark once, on the host. Keep the original map node intact.
	var kind: String = RunState.next_mystery_kind(local.teammates) if node.type == "event" else node.type
	var ids := RunState.next_encounter(kind) if kind in ["combat", "elite", "boss"] else []
	var event_id: String = main._event_screen.pick_coop_event() if kind == "event" else ""
	if kind == "treasure":
		chest_choices = _shared_relics()
	# Hidden Path must show the next chest even before the next map checkpoint.
	if RunState.knows_path(): RunState.peek_mystery_is_chest()
	_send("room", [node.id, kind, ids, event_id, chest_choices, RunState.mystery_chests])
	_enter_room(kind, ids, event_id)

func _owned_party_relics() -> Array:
	return RunState.PARTY_RELICS.filter(func(id):
		return RunState.has_relic(id) or local.teammates.any(func(member): return member.run_state.has_relic(id)))

func _reserve_party_relics() -> void:
	# Everyone rolls private loot locally. Use the same map key on every device
	# to give each unowned party relic one eligible seat for this room only.
	for rid in RunState.PARTY_RELICS:
		if rid not in RunState.blocked_party_relics and (checkpoint + rid).hash() % party_size != my_slot:
			RunState.blocked_party_relics.append(rid)

func _enter_room(kind: String, ids: Array, event_id: String) -> void:
	if kind != "treasure":
		_reserve_party_relics()
	if not ids.is_empty():
		_fight(ids, kind)
	else:
		main._enter_room(kind, event_id)

func _clear_ally() -> void:
	if is_instance_valid(ally):
		ally.queue_free()
		ally = null
	if is_instance_valid(ally_rows):
		ally_rows.queue_free()
		ally_rows = null
		ally_labels.clear()
	local._cub_slot.hide()

func _show_ally(id: String, values: Dictionary) -> void:
	if not ally:
		ally = FighterView.new()
		local._cub_slot.add_child(ally)
		local._cub_slot.show()
		ally.setup_player(GameData.HEROES[id], values.hp, values.max_hp, 0.78)
		ally.custom_minimum_size.x = 174
		ally.tooltip_text = "Your partner"
	_sync_fighter(ally, values)

func _fight(ids: Array, kind: String, saved_guide := -1) -> void:
	# All seats share the map key. A mid-boss save gets a new key, so keep its roll.
	var next_act := RunState.act_index + 1
	if kind == "boss" and next_act < BlessingScreen.GUIDES.size():
		var count: int = BlessingScreen.GUIDES[next_act].size()
		next_guide = saved_guide if saved_guide >= 0 and saved_guide < count else checkpoint.hash() % count
	fight_start = RunState.snapshot({"screen":"party_fight", "enemies":ids, "kind":kind})
	main._top_hud._potion_popup.set_item_disabled(1, true)
	sequence = 0
	for guest in guests.values():
		guest.ack = 0
		guest.digest = -1
	pending = false
	fighting = true
	_clear_ally()
	main._show_screen(local)
	local.start_combat(ids, kind)

func _relay_relic(relic_id: String, id: int) -> void:
	if hosting and (fighting or relic_id == "hushbell"):
		_send("relic", [relic_id], id)

func _relay_reward(label: String, id: int) -> void:
	if fighting and hosting:
		_send("reward_text", [label], id)

func announce_victory() -> void:
	_publish()
	_send("victory", [])

func request_victory_skip() -> void:
	_send("skip_victory", [])

func finish_fight(won: bool) -> void:
	local.victory_active = false
	if hosting:
		_publish()
		_send("result", [won])
	elif won:
		AudioManager.set_act_music(RunState.act_index)
	fighting = false
	status.text = "Co-op  ·  Choose your rewards"
	if won and local.player_view.dead:
		status.text = "Return with 1 HP on the map"
	main._top_hud._potion_popup.set_item_disabled(1, false)
	main._screen_before_map_peek = null

func request_action(kind: String, index: int, target: int) -> void:
	if pending or not fighting or (local.turn_ready if kind == "cancel_end" else local.is_player_turn) == false:
		return
	sequence += 1
	pending = true
	_send("action", [sequence, local.turn_number, kind, index, target])

func _apply_action(data: Array, guest: Dictionary) -> void:
	var remote: CombatScreen = guest.screen
	if data[0] != guest.ack + 1 or not data[3] is int or not data[4] is int:
		return
	guest.ack += 1
	next_update = 0
	if remote.combat_over or remote._fallen() or data[1] != remote.turn_number:
		return
	if data[2] == "cancel_end":
		if remote.turn_ready:
			remote._on_end_turn_pressed()
		return
	if not remote.is_player_turn:
		return
	var idx := int(data[3])
	var aim := int(data[4])
	# For a fusion the second index is another hand slot, never an enemy.
	if data[2] == "fuse_cards":
		if aim >= 0: remote._fuse_pair(idx, aim)
		return
	var target: FighterView = null
	if aim >= 0 and aim < local.enemies.size():
		target = local.enemies[aim]
		if target.dead:
			return
	match data[2]:
		"fuse": remote._fuse_pair(idx)
		"pick": remote._choose_card(idx)
		"end":
			remote._on_end_turn_pressed()
		"card":
			if idx >= 0 and idx < remote.hand.size():
				var card: Dictionary = remote.hand[idx]
				if (card.get("target") == "enemy") == (target != null):
					remote._play_card(card, target)
		"potion":
			if idx >= 0 and idx < remote.run_state.potions.size():
				var potion: Dictionary = GameData.POTIONS[remote.run_state.potions[idx]]
				if (potion.target == "enemy") == (target != null):
					remote._execute_potion(idx, target)
	if local._dragging_card.is_empty():
		local._refresh_all_ui()

func _show_party(roster: Array, own: int) -> void:
	var allies := []
	for i in roster.size():
		if i != own:
			allies.append(roster[i])
	if allies.size() == 1:
		var entry: Dictionary = allies[0]
		_show_ally(entry.id, entry.fighter.duplicate(true))
		status.text = "%s  ·  %s" % [GameData.HEROES[entry.id].species, entry.action]
		return
	var living := roster.filter(func(r): return not r.fighter.dead)
	status.text = "Party  ·  %d of %d ended" % [living.filter(func(r): return r.ended).size(), living.size()]
	if not ally_rows:
		ally_rows = VBoxContainer.new()
		ally_rows.add_theme_constant_override("separation", 6)
		local._cub_slot.add_child(ally_rows)
		local._cub_slot.show()
		for member in allies:
			var panel := PanelContainer.new()
			var h: Dictionary = GameData.HEROES[member.id]
			panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("15131af0"), h.accent, 8, 1))
			ally_rows.add_child(panel)
			var row := HBoxContainer.new()
			panel.add_child(row)
			var portrait := TextureRect.new()
			portrait.texture = UITheme.load_tex(h.sprite)
			portrait.custom_minimum_size = Vector2(50, 60)
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(portrait)
			var label := Label.new()
			label.custom_minimum_size.x = 125
			label.add_theme_font_size_override("font_size", 13)
			row.add_child(label)
			ally_labels.append(label)
	for i in allies.size():
		var entry: Dictionary = allies[i]
		var v: Dictionary = entry.fighter
		ally_labels[i].text = "P%d · %s\n%d/%d HP · %d Block\n%s" % [entry.slot, GameData.HEROES[entry.id].species, v.hp, v.max_hp, v.block, entry.action]
		ally_labels[i].modulate = UITheme.COL_CRIMSON if v.dead else (UITheme.COL_EMERALD if entry.ended else Color.WHITE)

func _publish() -> void:
	var enemies := []
	for enemy in local.enemies:
		enemies.append(_fields(enemy, FIGHTER))
	var roster := []
	var party := [local]
	party.append_array(local.teammates)
	for member in party:
		var action := "Ready" if member.turn_ready else "Turn ended"
		if member._fallen():
			action = "Fallen"
		elif member.is_player_turn:
			action = str(member.energy) + " Energy"
		roster.append({"id":member.run_state.hero_id, "slot":roster.size() + 1,
			"fighter":_fields(member.player_view, FIGHTER), "ended":not member.is_player_turn,
			"action":action})
	_show_party(roster, 0)
	for id in guests:
		var g: Dictionary = guests[id]
		var remote: CombatScreen = g.screen
		var index := party.find(remote)
		var state := [g.ack, _fields(remote.run_state, RUN_FIELDS), _fields(remote, HAND), roster[index].fighter, enemies, roster, index]
		# Only the growing seed can change a permanent card during a fight.
		var seeds := {}
		for i in remote.run_state.deck.size():
			var card: Dictionary = remote.run_state.deck[i]
			if card.id in RunState.BlessingCards.TREE:
				seeds[i] = RunState.BlessingCards.pack(card)
		state.append(seeds)
		state.append(remote.run_state.relics)
		var digest := hash(state)
		if digest != g.digest:
			g.digest = digest
			_send("state", state, id)

func _sync_fighter(view: FighterView, values: Dictionary) -> void:
	# Older hosts on this LAN version omit presentation-only counters.
	if not values.has("absorbed_total"): values.absorbed_total = view.absorbed_total
	var was_dead := view.dead
	var loss: int = view.hp - values.hp
	# Block also expires at turn boundaries. Only absorbed damage is a hit.
	var absorbed: int = values.absorbed_total - view.absorbed_total
	if absorbed > 0 and local.turn_number > 0:
		view.show_shield_impact(values.block == 0)
		if loss == 0:
			view.spawn_floating_text("Blocked (%d)" % absorbed, UITheme.COL_BLOCK)
			AudioManager.play("block")
	elif values.block > view.block and local.turn_number > 0:
		view.play_block_flash()
	if values._phase_name != view._phase_name:
		local._bloodmoon(view)
	elif loss > 0 and local.turn_number > 0:
		view.spawn_floating_text("-%d" % loss, UITheme.COL_CRIMSON)
		view.play_hit_flash()
	_restore(view, FIGHTER, values)
	# Later snapshots must neither restart nor cut short a guest's death animation.
	if not view.is_player and view.dead:
		if not was_dead: view.play_enemy_defeat()
	else:
		view.visible = not view.dead
	view.update_ui()

func _sync(data: Array) -> void:
	if not data[2].has("extra_turn"): data[2].extra_turn = false
	var new_turn: bool = data[2].turn_number > local.turn_number
	var fell: bool = data[3].dead and not local.player_view.dead
	var confirmed: bool = pending and data[0] == sequence
	if confirmed or new_turn or fell or data[2].combat_over:
		pending = false
	if confirmed and data[2].cards_played_this_turn > local.cards_played_this_turn:
		if data[2].attacks_played_this_turn > local.attacks_played_this_turn:
			local.player_view.play_attack_lunge(1.0)
		AudioManager.play("card_play")
	var before_hp := local.player_view.hp
	var before_max := local.player_view.max_hp
	_restore(RunState, RUN_FIELDS, data[1])
	for id in data[8]:
		if not RunState.has_relic(id):
			Compendium.mark_relic(id)
			RunState.relics.append(id)
	for index in data[7]:
		if index < RunState.deck.size():
			RunState.deck[index] = RunState.BlessingCards.restore(data[7][index])
			Compendium.mark_card(data[7][index].id)
	for card in data[2].hand + data[2].discard_pile:
		if card.has("token_icon") or card.id == "shark_bite":
			Compendium.mark_card(card.id)
	_sync_fighter(local.player_view, data[3])
	# Max HP carries its own source label, including the heal it grants.
	if local.turn_number > 0 and local.player_view.max_hp == before_max and local.player_view.hp > before_hp:
		local.player_view.spawn_floating_text("+%d HP" % (local.player_view.hp - before_hp), UITheme.COL_EMERALD)
	for i in local.enemies.size():
		_sync_fighter(local.enemies[i], data[4][i])
	_show_party(data[5], data[6])
	if new_turn or confirmed or fell or data[2].combat_over or local.hand != data[2].hand or local.turn_ready != data[2].turn_ready:
		local._cancel_targeting()
		var was_acting := local.is_player_turn or local.turn_ready
		local._guest_hand_motion(data[2], confirmed)
		if confirmed and not new_turn and not data[2].combat_over:
			local._animate_energy_change(data[2].energy - local.energy)
		_restore(local, HAND, data[2])
		if local.combat_over:
			if data[5].all(func(r): return r.fighter.dead):
				local._show_turn_banner("DEFEATED")
			else:
				local.victory_active = true
		elif fell:
			local._show_turn_banner("FALLEN")
		elif new_turn:
			local._show_player_turn_banner(local.extra_turn)
		elif was_acting and not local.is_player_turn and not local.turn_ready and not local._fallen():
			local._show_turn_banner("ENEMY TURN")
	else:
		local.discard_pile = data[2].discard_pile
		local._entries = data[2]._entries
	if local._dragging_card.is_empty():
		local._refresh_all_ui()
	RunState.state_changed.emit()

func _reset_ballots() -> void:
	map_generation += 1
	resolving = false
	voting_open = false
	ballots.clear()
	main._map_screen.ink.votes = {}
	main._map_screen.ink.highlight = ""
	main._map_screen.ink.chant = ""
	main._map_screen.ink.queue_redraw()

func _open_ballot() -> void:
	var early: String = ballots.get(my_slot, "")
	_reset_ballots()
	voting_open = true
	main._map_screen.can_choose = true
	main._map_screen.refresh_map(false)
	status.text = "Vote for the next stop  ·  0/%d" % party_size
	if early != "": vote(early)

func vote(id: String) -> void:
	if quitting or not at_map or not main._map_screen.can_choose or resolving or ballots.get(my_slot) == id: return
	if not id in RunState.get_available_next_node_ids(): return
	if not voting_open:
		# Queue locally until all players have saved the same checkpoint.
		# Revalidate the latest choice against the host map in _open_ballot.
		_display_votes({my_slot:id}, "")
		status.text = "Vote queued  ·  Waiting for party"
		return
	if hosting:
		_record_vote(0, id)
	else:
		_send("vote", [checkpoint, id])

func _record_vote(slot: int, id: String) -> void:
	if not at_map or not voting_open or resolving or not id in RunState.get_available_next_node_ids(): return
	if ballots.get(slot) == id: return
	ballots[slot] = id
	var choices := []
	for node in ballots.values():
		if not choices.has(node): choices.append(node)
	var winner := ""
	if ballots.size() == party_size:
		winner = choices[0] if choices.size() == 1 else choices[RunState.rng.randi_range(0, choices.size()-1)]
	_send("votes", [checkpoint, ballots, winner])
	_display_votes(ballots, winner)

func _display_votes(votes: Dictionary, winner: String) -> void:
	ballots = votes.duplicate()
	var ink = main._map_screen.ink
	# Refreshing party portraits clears the ink layer at checkpoint sync.
	ink.votes = ballots.duplicate()
	ink.queue_redraw()
	status.text = ("Vote cast" if ballots.has(my_slot) else "Choose a stop") + "  ·  %d/%d" % [ballots.size(), party_size]
	if winner.is_empty(): return
	resolving = true
	main._map_screen.can_choose = false
	var generation := map_generation
	var choices := []
	for id in ballots.values():
		if not choices.has(id): choices.append(id)
	if choices.size() > 1:
		choices.sort()
		var words := ["Eeny…", "Meeny…", "Miny…", "Mo!"]
		for i in words.size():
			var index := posmod(choices.find(winner) + i - 3, choices.size())
			ink.highlight = choices[index]
			ink.chant = words[i]
			ink.queue_redraw()
			status.text = "Split vote  ·  Drawing a path"
			AudioManager.play("click" if i < 3 else "gold")
			await get_tree().create_timer([0.24,0.29,0.36,0.54][i]).timeout
			if generation != map_generation or quitting: return
	if hosting:
		main._on_map_node_selected(RunState.visit_node(winner))

func _valid_point(point: Variant) -> bool:
	return point is Vector2 and point.is_finite() and Rect2(0,0,2048,4096).has_point(point)

func mark_map(tool: String, start_point: Vector2, end_point: Vector2) -> void:
	# Echo edits in host order so simultaneous erasing and drawing agree.
	if hosting: main._map_screen.ink.apply_mark(tool, start_point, end_point)
	_send("mark", [RunState.act_index, tool, start_point, end_point])

func point_map(pos: Vector2, click: bool) -> void:
	if hosting:
		_relay_point(0, pos, click)
	elif click:
		_send("click", [RunState.act_index, pos])
	else:
		_send_cursor(1, RunState.act_index, my_slot, pos)

@rpc("any_peer","call_remote","unreliable_ordered", 1)
func _cursor(act: int, slot: int, pos: Vector2) -> void:
	if not online: _map_pointer(multiplayer.get_remote_sender_id(), act, slot, pos)

func _send_cursor(id: int, act: int, slot: int, pos: Vector2) -> void:
	if online: peer.send(id, "_pointer", [act, slot, pos], true)
	else: _cursor.rpc_id(id, act, slot, pos)

func _map_pointer(sender: int, act: int, slot: int, pos: Vector2) -> void:
	if not active or act != RunState.act_index or not _valid_point(pos): return
	if hosting:
		if guests.has(sender): _relay_point(guests[sender].slot, pos, false)
	elif sender == 1 and slot >= 0 and slot < party_size and slot != my_slot:
		main._map_screen.ink.pointer(slot, pos, false)

func _relay_point(slot: int, pos: Vector2, click: bool) -> void:
	if slot != 0: main._map_screen.ink.pointer(slot, pos, click)
	for id in guests:
		if guests[id].slot == slot: continue
		if click:
			_send("click", [RunState.act_index, slot, pos], id)
		else:
			_send_cursor(id, RunState.act_index, slot, pos)

func played(actor: CombatScreen, kind: String, target: FighterView) -> void:
	if not hosting or not fighting: return
	var slot := 0 if actor == local else local.teammates.find(actor) + 1
	var data := [slot, kind, local.enemies.find(target)]
	_send("played", data)
	_show_action(data)

func _show_action(data: Array) -> void:
	var slot: int = data[0]
	if slot == my_slot: return
	var aim: int = data[2]
	if aim >= 0 and aim < local.enemies.size():
		local.enemies[aim].play_hit_flash()
	if is_instance_valid(ally):
		if data[1] == "attack": ally.play_attack_lunge(1)
		else: ally.play_roar_anim()
	elif ally_rows:
		var index := slot if slot < my_slot else slot - 1
		var row := ally_rows.get_child(index) as Control
		var tween := row.create_tween()
		tween.tween_property(row, "scale", Vector2.ONE*1.09, 0.1)
		tween.tween_property(row, "scale", Vector2.ONE, 0.25)

# Each computer keeps its own inventory. The host only closes the connection
# after all machines have read the new checkpoint back from disk.
func save_and_quit(quit_game := false) -> void:
	if quitting or not active or not peer or not RunState.active: return
	_quit_app_after_save = quit_game
	if not hosting:
		_send("quit_request", [])
		return
	for guest in guests.values():
		guest.saved = false
	if _save_for_exit(Crypto.new().generate_random_bytes(12).hex_encode()):
		_send("save_quit", [checkpoint])

func _finish_save_and_quit() -> void:
	if _quit_app_after_save:
		close()
		main._quit_game()
	else:
		main._return_to_title()

func _save_for_exit(key: String) -> bool:
	main._reward_screen.finish_contest()
	var payload := fight_start if fighting else RunState.snapshot(main._capture_resume_info())
	payload.resume.next_guide = next_guide
	# A mid-room save changes the checkpoint and guests can rejoin in any order.
	payload.resume.blocked_party_relics = RunState.blocked_party_relics.duplicate()
	if not _save_map(key, payload): return false
	quitting = true
	status.text = "Saving party…"
	main._settings_modal.hide()
	main._abandon_modal.hide()
	main._top_hud._potion_popup.hide()
	return true

func _resume_room() -> void:
	var saved := restoring
	next_guide = int(saved.get("next_guide", 0))
	if saved.has("blocked_party_relics"):
		for rid in saved.blocked_party_relics:
			if rid in RunState.PARTY_RELICS and rid not in RunState.blocked_party_relics:
				RunState.blocked_party_relics.append(rid)
	elif saved.screen != "map" and saved.get("offer", {}).get("kind") != "treasure":
		_reserve_party_relics()
	restoring = {}
	main._map_screen.ink.set_party(party_ids)
	status.text = "Co-op  ·  Finish the room to regroup"
	if saved.screen == "party_fight":
		main._top_hud.show()
		main._top_hud.refresh()
		AudioManager.set_act_music(RunState.act_index)
		_fight(saved.enemies, saved.kind, int(saved.get("next_guide", -1)))
	else:
		if saved.screen == "reward" and saved.get("offer", {}).get("kind") == "treasure":
			# Earlier versions offered three choices to a party of two.
			if saved.offer.has("choices"):
				chest_choices = saved.offer.choices.slice(0, party_size)
				saved.offer.choices = chest_choices
		main._restore_room(saved)

func _shared_relics() -> Array:
	var pool := []
	var specials := []
	# If the party collectively owns the entire regular pool, prefer
	# relics owned by the fewest players. Never borrow a spirit's gift.
	var spares := [[], [], [], []]
	var party := [RunState]
	for teammate in local.teammates:
		party.append(teammate.run_state)
	for rid in GameData.RELICS:
		var relic: Dictionary = GameData.RELICS[rid]
		if relic.rarity not in ["common", "uncommon", "rare"]: continue
		if party.all(func(run): return run.can_offer_relic(rid, "treasure")):
			if rid in GameData.SLASH_RELICS:
				specials.append(rid)
			else:
				pool.append(rid)
		elif not relic.has("hero") and rid not in GameData.SLASH_RELICS and rid not in RunState.PARTY_RELICS:
			var owners := party.filter(func(run): return run.has_relic(rid)).size()
			if owners > 0:
				spares[owners-1].append(rid)
	var choices := []
	if not specials.is_empty() and RunState.rng.randi_range(1, 3) == 1:
		choices.append(specials.pop_at(RunState.rng.randi_range(0, specials.size()-1)))
	for source in [pool, specials] + spares:
		while choices.size() < party_size and not source.is_empty():
			choices.append(source.pop_at(RunState.rng.randi_range(0, source.size()-1)))
	return choices

func pick_relic(rid: String) -> void:
	if hosting:
		_record_pick(0, rid)
	else:
		_send("pick", [checkpoint, rid])

func _record_pick(slot: int, rid: String) -> void:
	if quitting or chest_choices.is_empty() or chest_picks.has(slot): return
	if rid != "" and rid not in chest_choices: return
	chest_picks[slot] = rid
	var awards := {}
	var contests := []
	if chest_picks.size() == party_size:
		# Reserve every uncontested pick before assigning consolation prizes.
		var remaining := chest_choices.duplicate()
		var redraw := []
		for choice in chest_choices:
			var contenders := chest_picks.keys().filter(func(i): return chest_picks[i] == choice)
			if contenders.is_empty(): continue
			var winner = contenders.pop_at(RunState.rng.randi_range(0, contenders.size()-1))
			awards[winner] = choice
			if not contenders.is_empty():
				# Keep the presentation order independent of network arrival order.
				var order := contenders.duplicate()
				order.sort()
				var variant := RunState.rng.randi_range(0, 11)
				if order.size() > 1:
					var finalist = order.pop_at(RunState.rng.randi_range(0, order.size()-1))
					order.push_front(finalist)
				order.insert(variant % 2, winner)
				contests.append({"relic":choice, "winner":winner, "slots":order, "variant":variant})
			remaining.erase(choice)
			redraw.append_array(contenders)
		while not redraw.is_empty() and not remaining.is_empty():
			var player = redraw.pop_at(RunState.rng.randi_range(0, redraw.size()-1))
			awards[player] = remaining.pop_at(RunState.rng.randi_range(0, remaining.size()-1))
	_send("picks", [checkpoint, chest_picks, awards, contests])
	_update_picks(chest_picks, awards, contests)

func _update_picks(picks: Dictionary, awards: Dictionary, contests: Array) -> void:
	chest_picks = picks
	if picks.size() < party_size:
		status.text = "Relics chosen  ·  %d/%d" % [picks.size(), party_size]
		return
	chest_choices = []
	status.text = "Co-op  ·  Finish the room to regroup"
	main._reward_screen.show_draw(contests, awards.get(my_slot, ""), picks[my_slot])

func point_chest(point: Vector2) -> void:
	if not peer or chest_choices.is_empty(): return
	if hosting:
		_relay_hand(0, point)
	else:
		_send_hand(1, checkpoint, my_slot, point)

@rpc("any_peer","call_remote","unreliable_ordered", 2)
func _hand(key: String, slot: int, point: Vector2) -> void:
	if not online: _chest_pointer(multiplayer.get_remote_sender_id(), key, slot, point)

func _send_hand(id: int, key: String, slot: int, point: Vector2) -> void:
	if online: peer.send(id, "_hand", [key, slot, point], true)
	else: _hand.rpc_id(id, key, slot, point)

func _chest_pointer(sender: int, key: String, slot: int, point: Vector2) -> void:
	if not active or key != checkpoint or chest_choices.is_empty(): return
	if not point.is_finite() or point.length() > 10: return
	if hosting:
		if guests.has(sender): _relay_hand(guests[sender].slot, point)
	elif sender == 1 and slot >= 0 and slot < party_size and slot != my_slot:
		chest_points[slot] = point

func _relay_hand(slot: int, point: Vector2) -> void:
	if slot != 0: chest_points[slot] = point
	for id in guests:
		if guests[id].slot != slot:
			_send_hand(id, checkpoint, slot, point)
