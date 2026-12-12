extends ColorRect

# One trusted LAN guest. Only the host advances encounters and resolves actions.
const PORT := 28764
const BEACON := "LionSlayer-LAN-5"
const RUN_FIELDS := ["difficulty", "hp", "max_hp", "gold", "base_energy", "relic_counters", "potions", "stats_turns_taken", "stats_enemies_slain", "stats_bosses_slain", "stats_damage_dealt", "stats_cards_played", "report"]
const FIGHTER := ["hp", "max_hp", "block", "statuses", "climb_dodge_pct", "dead", "current_intent", "_phase_name", "_second_phase"]
const HAND := ["turn_number", "energy", "max_energy", "is_player_turn", "combat_over", "cards_played_this_turn", "attacks_played_this_turn", "last_partner", "hand", "discard_pile", "exhaust_pile", "draw_pile", "_entries"]

@onready var main = get_parent()
@onready var local: CombatScreen = main._combat_screen
@onready var status: Label = main._top_hud.partner_label
var remote: CombatScreen
var peer: ENetMultiplayerPeer
var udp: PacketPeerUDP
var hosting := false
var level := 0
var active := false
var at_map := false
var fighting := false
var other_ready := false
var other_id := 0
var hero := ""
var other := ""
var checkpoint := ""
var other_checkpoint := ""
var pending := false
var sequence := 0
var acknowledged := 0
var last_state := 0
var next_beacon := 0
var next_update := 0
var ally: FighterView
var awaiting_new_run := false
var resume_map := false
var use_previous := false
var waiting_for_save := false
var column := VBoxContainer.new()
var info := Label.new()
var address := LineEdit.new()
var start := Button.new()
var resume := Button.new()
var host_btn := Button.new()
var join_btn := Button.new()

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(0.035, 0.025, 0.04, 0.94)
	z_index = 200
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 16, 2))
	center.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_" + edge, 32)
	panel.add_child(margin)
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Two-player co-op"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var rules := Label.new()
	rules.text = "Choose a hero on each Mac and use the same Wi-Fi.\nThe host picks the route and difficulty. Play together, then both end turn.\nEnemies strike both heroes. If either falls, the run ends."
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(rules)
	info.custom_minimum_size = Vector2(490, 64)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", UITheme.COL_EMERALD)
	column.add_child(info)
	address.placeholder_text = "Host IP address · auto-filled when discovered"
	address.max_length = 45
	column.add_child(address)
	_button(host_btn, "Host game", host_game)
	_button(join_btn, "Join game", join_game)
	_button(resume, "Resume together", begin.bind(true))
	_button(start, "Start together", _new_game)
	_button(Button.new(), "Back to heroes", close)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_disconnected)
	multiplayer.server_disconnected.connect(_disconnected)
	multiplayer.peer_disconnected.connect(func(id):
		if hosting and id == other_id:
			_disconnected())

func _button(btn: Button, title: String, callback: Callable) -> void:
	btn.text = title
	btn.custom_minimum_size.y = 40
	UITheme.style_button(btn, UITheme.COL_GOLD)
	btn.pressed.connect(callback)
	column.add_child(btn)

func open(selected: String, message := "") -> void:
	hero = selected
	level = main._title_screen.difficulty
	host_btn.text = "Host game  ·  " + RunState.LEVELS[level]
	show()
	main._title_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	info.text = message if message else "Your hero  ·  " + GameData.HEROES[hero].name
	var unlocked := Compendium.is_hero_unlocked(hero)
	if not unlocked:
		info.text = "Choose an unlocked hero first."
	host_btn.visible = unlocked
	join_btn.visible = unlocked
	address.visible = unlocked
	address.clear()
	resume.hide()
	start.hide()
	udp = PacketPeerUDP.new()
	if udp.bind(PORT + 1) != OK:
		udp = null

func _connect_peer() -> void:
	if udp:
		udp.close()
	udp = null
	multiplayer.multiplayer_peer = peer
	host_btn.hide()
	join_btn.hide()
	address.hide()
	RunState.coop_slot = "coop_host_" if hosting else "coop_guest_"
	checkpoint = RunState.get_saved_run_info().get("checkpoint", "")

func host_game() -> void:
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 1) != OK:
		info.text = "Could not host. Check for another game on this Mac."
		peer = null
		return
	hosting = true
	_connect_peer()
	udp = PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	udp.set_dest_address("255.255.255.255", PORT + 1)
	var ips := []
	for ip in IP.get_local_addresses():
		if "." in ip and not ":" in ip and not ip.begins_with("127."):
			ips.append(ip)
	info.text = "Waiting for a guest…\nHost address   " + "  ·  ".join(ips)

func join_game() -> void:
	var ip := address.text.strip_edges()
	if not ip.is_valid_ip_address():
		info.text = "Enter the address shown on the host Mac."
		return
	hosting = false
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		info.text = "Could not join. Check the host address."
		peer = null
		return
	_connect_peer()
	info.text = "Connecting…"

func _new_game() -> void:
	if hosting:
		if other_checkpoint:
			_send("confirm", [hero])
			info.text = "Waiting for your partner to confirm a new run…"
			start.hide()
			resume.hide()
		else:
			begin(false)
	elif awaiting_new_run:
		_send("accept", [])
		start.hide()

func _connected() -> void:
	info.text = "Connected. Waiting for the host to start…"
	other_id = 1
	_send("hello", [BEACON, hero, checkpoint])

func _disconnected() -> void:
	if not peer:
		return
	if main._end_modal.visible or (active and main._current_screen == main._reward_screen and main._reward_screen._was_boss and RunState.act_index == GameData.ACTS.size() - 1):
		# The final rewards and victory report are local once the Emperor falls.
		_drop_connection()
		return
	if active:
		main._settings_modal.hide()
		main._top_hud._potion_popup.hide()
		main._return_to_title()
	else:
		close()
	open(hero, "Connection ended. Reconnect to resume the last shared map.")

func _drop_connection() -> void:
	other_id = 0
	if peer:
		peer.close()
		peer = null
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if udp:
		udp.close()
		udp = null

func close() -> void:
	active = false
	fighting = false
	at_map = false
	other_ready = false
	pending = false
	awaiting_new_run = false
	resume_map = false
	use_previous = false
	waiting_for_save = false
	_drop_connection()
	_clear_ally()
	if remote:
		remote.stop_combat()
		remote.queue_free()
		remote = null
	local.network = null
	local.partner = null
	main._map_screen.can_choose = true
	main._top_hud._potion_popup.set_item_disabled(1, false)
	main._title_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	RunState.coop_slot = ""
	status.hide()
	hide()

func _process(_delta: float) -> void:
	if visible and udp:
		if peer and hosting:
			if Time.get_ticks_msec() >= next_beacon and not other_id:
				udp.put_packet(BEACON.to_utf8_buffer())
				next_beacon = Time.get_ticks_msec() + 1000
		elif udp.get_available_packet_count() and address.text.is_empty() and not address.has_focus():
			if udp.get_packet().get_string_from_utf8() == BEACON:
				address.text = udp.get_packet_ip()
	if fighting and hosting and (Time.get_ticks_msec() >= next_update or last_state == -1):
		next_update = Time.get_ticks_msec() + 40
		_publish()

func _send(kind: String, data: Array) -> void:
	if peer and other_id:
		_receive.rpc_id(other_id, kind, data)

@rpc("any_peer", "call_remote", "reliable")
func _receive(kind: String, data: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if hosting and not active and not other_id and kind == "hello" and data.size() == 3:
		if data[0] != BEACON or not GameData.HEROES.has(data[1]):
			peer.disconnect_peer(sender)
			return
		other_id = sender
		other = data[1]
		other_checkpoint = str(data[2])
		info.text = "%s joins as %s" % [peer.get_peer(sender).get_remote_address(), GameData.HEROES[other].name]
		# If a disconnect interrupted the map message, the guest still
		# holds the host's previous checkpoint.
		use_previous = false
		if checkpoint and other_checkpoint and checkpoint != other_checkpoint:
			RunState.coop_slot = "coop_previous_"
			use_previous = RunState.get_saved_run_info().get("checkpoint") == other_checkpoint
			RunState.coop_slot = "coop_host_"
		resume.visible = use_previous or (checkpoint != "" and checkpoint == other_checkpoint)
		start.text = "New run · replace co-op saves" if checkpoint or other_checkpoint else "Start together"
		start.show()
		return
	if sender != other_id:
		return
	if not active:
		if hosting and kind == "accept" and not start.visible and other_checkpoint:
			begin(false)
		elif not hosting and kind == "confirm":
			info.text = "Start a new run together? This replaces your guest checkpoint."
			awaiting_new_run = true
			start.text = "Replace co-op save"
			start.show()
		elif not hosting and kind == "begin" and data.size() == 3 and GameData.HEROES.has(data[0]) and data[2] is int and data[2] >= 0 and data[2] < RunState.LEVELS.size():
			if not data[1] and checkpoint and not (awaiting_new_run and not start.visible):
				_disconnected()
				return
			other = data[0]
			level = data[2]
			begin(data[1])
		return
	if hosting:
		if kind == "saved" and waiting_for_save and data == [checkpoint]:
			waiting_for_save = false
			status.text = "Choose the route"
			main._map_screen.can_choose = true
			main._map_screen.refresh_map(false)
		elif kind == "ready" and not other_ready and not fighting:
			if not _import_guest(data):
				_disconnected()
				return
			other_ready = true
			_try_map()
		elif kind == "action" and fighting and data.size() == 5:
			_apply_action(data)
		return
	match kind:
		"map":
			if at_map:
				RunState.map_rows = data[0]
				if _save_map(data[1]):
					_send("saved", [checkpoint])
					main._map_screen.refresh_map(false)
		"room":
			if at_map and data[0] in RunState.get_available_next_node_ids():
				_depart()
				var node := RunState.visit_node(data[0])
				if node.type == "event":
					main._event_screen.shared_event = data[2]
				if not data[1].is_empty():
					_fight(data[1], node.type)
				else:
					main._on_map_node_selected(node)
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
	if active or not other_id:
		return
	if hosting:
		_send("begin", [hero, continuing, level])
		remote = CombatScreen.new()
		remote.secondary = true
		remote.run_state = preload("res://scripts/core/RunState.gd").new()
		remote.add_child(remote.run_state)
		remote.partner = local
		local.partner = remote
		remote.hide()
		add_child(remote)
	active = true
	hide()
	status.show()
	status.text = "Co-op  ·  Choose a blessing"
	local.network = self
	if continuing:
		resume_map = true
		if use_previous:
			RunState.coop_slot = "coop_previous_"
			checkpoint = other_checkpoint
		var saved := RunState.load_saved_run()
		if hosting:
			RunState.coop_slot = "coop_host_"
		if saved.is_empty() or saved.get("checkpoint") != checkpoint:
			_disconnected()
			return
		main._top_hud.show()
		main._top_hud.refresh()
		AudioManager.set_act_music(RunState.act_index)
		main._open_map()
	else:
		if hosting:
			RunState.coop_slot = "coop_previous_"
			RunState.delete_saved_run()
			RunState.coop_slot = "coop_host_"
		main._on_hero_chosen(hero, level)
		status.text = RunState.LEVELS[level] + "  ·  Choose a blessing"

func _fields(source: Object, keys: Array) -> Dictionary:
	var output := {}
	for key in keys:
		output[key] = source.get(key)
	return output

func _restore(target: Object, keys: Array, values: Dictionary) -> void:
	for key in keys:
		target.set(key, values[key])

func arrive() -> void:
	main._map_screen.can_choose = false
	main._top_hud._potion_popup.set_item_disabled(1, true)
	at_map = true
	status.text = "Waiting for partner…"
	if hosting:
		_try_map()
	else:
		var cards := []
		for card in RunState.deck:
			cards.append([card.id, card.get("upgraded", false)])
		_send("ready", [RunState.hero_id, cards, RunState.relics, _fields(RunState, RUN_FIELDS)])

func _import_guest(data: Array) -> bool:
	if data.size() != 4 or not GameData.HEROES.has(data[0]) or not data[1] is Array or not data[2] is Array or not data[3] is Dictionary:
		return false
	var run := remote.run_state
	run.hero_id = data[0]
	run.deck.clear()
	for entry in data[1]:
		if not entry is Array or entry.size() != 2 or not GameData.CARDS.has(entry[0]):
			return false
		run.deck.append(GameData.make_card_instance(entry[0], bool(entry[1])))
	for id in data[2]:
		if not GameData.RELICS.has(id):
			return false
	run.relics = data[2]
	for key in RUN_FIELDS:
		if not data[3].has(key) or typeof(data[3][key]) != typeof(run.get(key)):
			return false
	for id in data[3].potions:
		if not GameData.POTIONS.has(id):
			return false
	_restore(run, RUN_FIELDS, data[3])
	run.rng.randomize()
	return true

func _try_map() -> void:
	if not at_map or not other_ready:
		return
	remote.run_state.act_index = RunState.act_index
	var key := checkpoint if resume_map else Crypto.new().generate_random_bytes(12).hex_encode()
	if not resume_map and RunState.has_saved_run():
		var path := RunState._run_save_path()
		RunState.coop_slot = "coop_previous_"
		var backup := RunState._run_save_path()
		RunState.coop_slot = "coop_host_"
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup)) != OK:
			_save_error()
			return
	resume_map = false
	if _save_map(key):
		waiting_for_save = true
		_send("map", [RunState.map_rows, key])

func _save_map(key: String) -> bool:
	checkpoint = key
	RunState.save_run({"screen":"map", "checkpoint":key})
	if RunState.get_saved_run_info().get("checkpoint") != key:
		_save_error()
		return false
	status.text = "Waiting for partner…" if hosting else "Host choosing the route…"
	return true

func _save_error() -> void:
	_disconnected()
	info.text = "Could not save co-op progress. Check free space on this Mac."

func _depart() -> void:
	at_map = false
	other_ready = false
	status.text = "Co-op  ·  Finish the room to regroup"
	main._top_hud._potion_popup.set_item_disabled(1, false)

func choose(node: Dictionary) -> void:
	_depart()
	var ids := []
	if node.type in ["combat", "elite", "boss"]:
		var suffix: String = "normal" if node.type == "combat" else node.type
		var pool: Array = GameData.ENCOUNTERS["act%d_%s" % [RunState.act_index + 1, suffix]]
		ids = pool if suffix == "boss" else pool[RunState.rng.randi() % pool.size()]
	var event_id := ""
	if node.type == "event":
		event_id = main._event_screen.pick_coop_event()
		main._event_screen.shared_event = event_id
	_send("room", [node.id, ids, event_id])
	if not ids.is_empty():
		_fight(ids, node.type)

func _clear_ally() -> void:
	if is_instance_valid(ally):
		ally.queue_free()
		ally = null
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

func _fight(ids: Array, kind: String) -> void:
	main._top_hud._potion_popup.set_item_disabled(1, true)
	sequence = 0
	acknowledged = 0
	last_state = -1
	pending = false
	fighting = true
	_clear_ally()
	main._show_screen(local)
	local.start_combat(ids, kind)

func finish_fight(won: bool) -> void:
	if hosting:
		_publish()
		_send("result", [won])
	elif won:
		AudioManager.set_act_music(RunState.act_index)
	fighting = false
	status.text = "Co-op  ·  Choose your rewards"
	main._top_hud._potion_popup.set_item_disabled(1, false)
	main._screen_before_map_peek = null

func request_action(kind: String, index: int, target: int) -> void:
	if pending or not fighting or not local.is_player_turn:
		return
	sequence += 1
	pending = true
	_send("action", [sequence, local.turn_number, kind, index, target])

func _apply_action(data: Array) -> void:
	if data[0] != acknowledged + 1 or not data[3] is int or not data[4] is int:
		return
	acknowledged += 1
	next_update = 0
	if remote.combat_over or not remote.is_player_turn or data[1] != remote.turn_number:
		return
	var idx := int(data[3])
	var aim := int(data[4])
	var target: FighterView = null
	if aim >= 0 and aim < local.enemies.size():
		target = local.enemies[aim]
		if target.dead:
			return
	match data[2]:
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

func _summary(screen: CombatScreen) -> String:
	var p := screen.player_view
	return "%s  ·  %s" % [p.display_name, str(screen.energy) + " Energy" if screen.is_player_turn else "Turn ended"]

func _publish() -> void:
	var enemies := []
	for enemy in local.enemies:
		enemies.append(_fields(enemy, FIGHTER))
	var state := [acknowledged, _fields(remote.run_state, RUN_FIELDS), _fields(remote, HAND), _fields(remote.player_view, FIGHTER), enemies, _summary(local), RunState.hero_id, _fields(local.player_view, FIGHTER)]
	var digest := hash(state)
	if digest != last_state:
		last_state = digest
		_show_ally(remote.run_state.hero_id, state[3].duplicate(true))
		status.text = _summary(remote)
		_send("state", state)

func _sync_fighter(view: FighterView, values: Dictionary) -> void:
	var loss: int = view.hp - values.hp
	if values._phase_name != view._phase_name:
		local._bloodmoon(view)
	elif loss > 0 and local.turn_number > 0:
		view.spawn_floating_text("-%d" % loss, UITheme.COL_CRIMSON)
		view.play_hit_flash()
	_restore(view, FIGHTER, values)
	view.visible = not view.dead
	view.update_ui()

func _sync(data: Array) -> void:
	var new_turn: bool = data[2].turn_number > local.turn_number
	var confirmed: bool = pending and data[0] == sequence
	if confirmed or new_turn or data[2].combat_over:
		pending = false
		local._cancel_targeting()
	if confirmed:
		if data[2].attacks_played_this_turn > local.attacks_played_this_turn:
			local.player_view.play_attack_lunge(1.0)
		AudioManager.play("card_play")
	_restore(RunState, RUN_FIELDS, data[1])
	_sync_fighter(local.player_view, data[3])
	for i in local.enemies.size():
		_sync_fighter(local.enemies[i], data[4][i])
	status.text = data[5]
	_show_ally(data[6], data[7])
	if new_turn or confirmed or data[2].combat_over or local.hand != data[2].hand:
		_restore(local, HAND, data[2])
		if new_turn:
			local._animate_card_draw(local.hand.duplicate())
			local._show_turn_banner("YOUR TURN")
		elif local.combat_over:
			local._show_turn_banner("DEFEATED" if local.player_view.dead or not local._living_enemies().is_empty() else "VICTORY!")
		elif not local.is_player_turn:
			local._show_turn_banner("TURN ENDED")
	else:
		local.discard_pile = data[2].discard_pile
		local._entries = data[2]._entries
	if local._dragging_card.is_empty():
		local._refresh_all_ui()
	RunState.state_changed.emit()
