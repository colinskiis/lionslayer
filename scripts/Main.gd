extends Control

var coop
var _menu := preload("res://scripts/ui/GameMenu.gd").new()
var _quit_title := Label.new()
var _quit_detail := Label.new()
var _quitting_game := false
var _leave := Button.new()
var _abandon := Button.new()

var _profile_screen: ProfileSelectScreen
var _title_screen: TitleScreen
var _compendium_screen: CompendiumScreen
var _blessing_screen: BlessingScreen
var _map_screen: MapScreen
var _combat_screen: CombatScreen
var _reward_screen: RewardScreen
var _battle_loot := false
var _rest_screen: RestSiteScreen
var _shop_screen: ShopScreen
var _event_screen: EventScreen
var _upgrade_reveal := preload("res://scripts/ui/EventCardReveal.gd").new()
var _upgrade_batch := []
var _top_hud: TopHUD
var _deck_modal: DeckViewerModal
var _settings_modal: SettingsModal
var _abandon_modal: ColorRect
var _keep_playing_btn: Button
var _end_modal: ColorRect
var _end_title: Label
var _end_body: RichTextLabel

var _current_screen: Control = null
var _screen_before_map_peek: Control = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _build_global_theme()
	_build_screens()
	coop = preload("res://scripts/coop/Coop.gd").new()
	coop.name = "Coop" # RPC paths must match even when profiles build different UI trees.
	add_child(coop)
	_title_screen.coop_requested.connect(coop.open)
	_show_screen(_title_screen if Compendium.has_selected_profile else _profile_screen)
	_top_hud.visible = false
	AudioManager.set_title_music()

func _build_global_theme() -> Theme:
	var th := Theme.new()
	var tsb := UITheme.make_panel_style(Color(0.09, 0.07, 0.08, 0.96), UITheme.COL_GOLD, 8, 2)
	th.set_stylebox("panel", "TooltipPanel", tsb)
	th.set_color("font_color", "TooltipLabel", UITheme.COL_TEXT)
	th.set_font_size("font_size", "TooltipLabel", 13)
	return th

func _build_screens() -> void:
	_profile_screen = ProfileSelectScreen.new()
	_profile_screen.profile_selected.connect(_on_profile_selected)
	add_child(_profile_screen)

	_title_screen = TitleScreen.new()
	_title_screen.hero_chosen.connect(_confirm_start)
	_title_screen.continue_run_pressed.connect(_on_continue_run)
	_title_screen.switch_profile_pressed.connect(_open_profile_select)
	add_child(_title_screen)

	_blessing_screen = BlessingScreen.new()
	_blessing_screen.finished.connect(_open_map)
	add_child(_blessing_screen)

	_map_screen = MapScreen.new()
	_map_screen.node_selected.connect(_on_map_node_selected)
	_map_screen.peek_closed.connect(_close_map_peek)
	add_child(_map_screen)

	_combat_screen = CombatScreen.new()
	_combat_screen.log_requested.connect(func(entries): _show_journal("Combat log", entries))
	_combat_screen.combat_won.connect(_on_combat_won)
	_combat_screen.combat_lost.connect(_on_combat_lost)
	_combat_screen.request_pile_view.connect(func(t, cards): _deck_modal.show_cards(t, cards))
	add_child(_combat_screen)

	_reward_screen = RewardScreen.new()
	_reward_screen.finished.connect(_on_reward_finished)
	add_child(_reward_screen)

	_rest_screen = RestSiteScreen.new()
	_rest_screen.finished.connect(_open_map)
	add_child(_rest_screen)

	_shop_screen = ShopScreen.new()
	_shop_screen.finished.connect(_open_map)
	add_child(_shop_screen)

	_event_screen = EventScreen.new()
	_event_screen.finished.connect(_open_map)
	_event_screen.run_lost.connect(_on_combat_lost)
	_event_screen.start_event_combat.connect(func(enemy_ids: Array, reward_kind: String, cub_reward_hp: int):
		_show_screen(_combat_screen)
		_combat_screen.start_combat(enemy_ids, reward_kind, cub_reward_hp)
	)
	add_child(_event_screen)

	_top_hud = TopHUD.new()
	_top_hud.deck_clicked.connect(func(): _deck_modal.show_cards("Master Deck", RunState.deck))
	_top_hud.potion_clicked.connect(_on_hud_potion_clicked)
	_top_hud.map_toggled.connect(_on_hud_map_toggled)
	add_child(_top_hud)
	for screen in [_reward_screen, _event_screen, _blessing_screen]:
		screen.card_claimed.connect(_top_hud.fly_to_deck)

	add_child(_menu)
	_menu.selected.connect(_menu_selected)
	for button in [_title_screen._menu_btn, _profile_screen._menu_btn, _top_hud._menu_btn]:
		button.pressed.connect(_open_menu.bind(button))

	_compendium_screen = CompendiumScreen.new()
	_compendium_screen.hide()
	_compendium_screen.z_index = 145
	_compendium_screen.back_pressed.connect(_compendium_screen.hide)
	add_child(_compendium_screen)

	_deck_modal = DeckViewerModal.new()
	add_child(_deck_modal)

	_settings_modal = SettingsModal.new()
	add_child(_settings_modal)

	add_child(_upgrade_reveal)
	RunState.card_upgraded.connect(_queue_upgrade)
	_build_end_modal()
	_build_abandon_modal()
	for modal in [_menu, _compendium_screen, _blessing_screen.picker, _blessing_screen.preview,
			_deck_modal, _settings_modal, _abandon_modal, _end_modal, _rest_screen._confirm_modal,
			_shop_screen._confirm_modal, _event_screen._picker, _event_screen._reveal, _upgrade_reveal]:
		modal.visibility_changed.connect(_update_modal_input)

func _build_abandon_modal() -> void:
	_abandon_modal = ColorRect.new()
	_abandon_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_abandon_modal.color = Color(0.03, 0.02, 0.03, 0.84)
	_abandon_modal.z_index = 130
	_abandon_modal.hide()
	add_child(_abandon_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_abandon_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 224)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 14, 3))
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 18)
	panel.add_child(content)

	var title := _quit_title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	content.add_child(title)

	var detail := _quit_detail
	detail.custom_minimum_size.x = 520
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(detail)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	content.add_child(buttons)

	_keep_playing_btn = Button.new()
	_keep_playing_btn.text = "Keep Playing"
	_keep_playing_btn.custom_minimum_size = Vector2(148, 44)
	UITheme.style_button(_keep_playing_btn, UITheme.COL_GOLD)
	_keep_playing_btn.pressed.connect(func():
		AudioManager.play("click")
		_abandon_modal.hide()
	)
	buttons.add_child(_keep_playing_btn)

	var save_quit_btn := _leave
	save_quit_btn.custom_minimum_size = Vector2(156, 44)
	UITheme.style_button(save_quit_btn, UITheme.COL_EMERALD, Color(0.12, 0.28, 0.16))
	save_quit_btn.pressed.connect(func():
		AudioManager.play("click")
		_save_and_quit_to_title(_quitting_game)
	)
	buttons.add_child(save_quit_btn)

	var abandon_btn := _abandon
	abandon_btn.text = "Abandon Run"
	abandon_btn.custom_minimum_size = Vector2(148, 44)
	UITheme.style_button(abandon_btn, UITheme.COL_CRIMSON)
	abandon_btn.pressed.connect(func():
		AudioManager.play("click")
		RunState.delete_saved_run()
		_return_to_title()
	)
	buttons.add_child(abandon_btn)

func _open_menu(button: Button) -> void:
	var hero := ""
	if _current_screen == _title_screen:
		hero = _title_screen._selected_hero
	elif RunState.active:
		hero = RunState.hero_id
	_menu.open(button, hero, RunState.active)

func _menu_selected(action: String) -> void:
	match action:
		"history": _open_history()
		"compendium": _open_compendium()
		"settings": _settings_modal.open_settings()
		"title": _confirm_exit()
		"quit": _confirm_exit(true)

func _confirm_exit(quit_game := false) -> void:
	_quitting_game = quit_game
	_quit_title.text = "Quit Lion Slayer?" if quit_game else "Return to Title?"
	_keep_playing_btn.text = "Keep Playing" if RunState.active else "Cancel"
	_abandon.visible = not quit_game and not coop.active and RunState.active
	_leave.text = "Save & Quit" if quit_game else "Save & Return"
	if not RunState.active:
		_leave.text = "Quit Game"
		_quit_detail.text = "Your saved runs will be kept."
	elif coop.active:
		_quit_detail.text = "Save for everyone and close the game on this device." if quit_game else "Save for everyone and return to the title."
		_quit_detail.text += "\nReconnect with the same host to resume together."
	elif quit_game:
		_quit_detail.text = "Save your run and close the game."
	else:
		_quit_detail.text = "Save your run to resume later. Abandon Run ends it permanently."
	if RunState.active and _capture_room() == _combat_screen:
		_quit_detail.text += "\nThis fight will restart from the beginning."
	_abandon_modal.show()
	_keep_playing_btn.grab_focus()

# Several upgrades can be committed synchronously by one event.
func _queue_upgrade(before: Dictionary, after: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_upgrade_batch.append([before, after])
	if _upgrade_batch.size() == 1:
		_show_upgrades.call_deferred()

func _show_upgrades() -> void:
	if _upgrade_batch.is_empty():
		return
	_upgrade_reveal.play("Upgrade", _upgrade_batch)
	_upgrade_batch = []

func _event_card_modal() -> bool:
	return _current_screen == _event_screen and (_event_screen._picker.visible or _event_screen._reveal.visible)

func _update_modal_input() -> void:
	var blocked := (_menu.visible or _compendium_screen.visible or _blessing_screen.picker.visible
			or _blessing_screen.preview.visible or _upgrade_reveal.visible or _event_card_modal()
			or _settings_modal.visible or _abandon_modal.visible or _end_modal.visible
			or _deck_modal.visible or _room_confirmation() != null)
	var focus_behavior := Control.FOCUS_BEHAVIOR_DISABLED if blocked else Control.FOCUS_BEHAVIOR_INHERITED
	_combat_screen.input_blocked = blocked or _current_screen != _combat_screen
	_map_screen.ink.set_process_input(not blocked)
	if _current_screen != null:
		_current_screen.focus_behavior_recursive = focus_behavior
	_top_hud.focus_behavior_recursive = focus_behavior
	_top_hud.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if blocked else Control.MOUSE_BEHAVIOR_INHERITED

func _room_confirmation() -> CardConfirmModal:
	if _current_screen == _rest_screen and _rest_screen._confirm_modal.visible:
		return _rest_screen._confirm_modal
	if _current_screen == _shop_screen and _shop_screen._confirm_modal.visible:
		return _shop_screen._confirm_modal
	return null

func _build_end_modal() -> void:
	_end_modal = ColorRect.new()
	_end_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_modal.color = Color(0.03, 0.02, 0.03, 0.99)
	UITheme.backdrop(_end_modal)
	_end_modal.visible = false
	_end_modal.z_index = 120
	add_child(_end_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(810, 610)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 36)
	_end_title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	v.add_child(_end_title)

	_end_body = RichTextLabel.new()
	_end_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_end_body.bbcode_enabled = true
	_end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body.add_theme_font_size_override("normal_font_size", 16)
	_end_body.add_theme_color_override("font_color", UITheme.COL_TEXT)
	v.add_child(_end_body)

	var btn_c := CenterContainer.new()
	v.add_child(btn_c)

	var again_btn := Button.new()
	again_btn.text = "Play Again"
	again_btn.custom_minimum_size = Vector2(220, 48)
	again_btn.add_theme_font_size_override("font_size", 18)
	UITheme.style_button(again_btn, UITheme.COL_GOLD)
	again_btn.pressed.connect(func():
		_end_modal.visible = false
		_return_to_title()
	)
	btn_c.add_child(again_btn)

func _show_screen(target: Control) -> void:
	_menu.close()
	_compendium_screen.hide()
	_upgrade_batch.clear()
	if _upgrade_reveal.visible:
		_upgrade_reveal.reset()
	if _current_screen != null:
		_current_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	# Keep the finished encounter alive behind its own rewards, including after
	# a map peek. Resumed rewards and treasure have no matching battlefield.
	if target != _reward_screen and not (target == _map_screen and _screen_before_map_peek == _reward_screen):
		_battle_loot = false
	var backdrop := _battle_loot and target == _reward_screen
	_reward_screen.set_battle_backdrop(backdrop)
	_combat_screen.set_backdrop_mode(backdrop)
	for s in [_profile_screen, _title_screen, _blessing_screen, _map_screen, _combat_screen, _reward_screen, _rest_screen, _shop_screen, _event_screen]:
		s.visible = s == target or (backdrop and s == _combat_screen)
	_current_screen = target
	_update_modal_input()

func _open_profile_select() -> void:
	_top_hud.visible = false
	_profile_screen.refresh_profiles()
	_show_screen(_profile_screen)

func _on_profile_selected(profile_idx: int) -> void:
	Compendium.select_profile(profile_idx)
	_title_screen.refresh_unlocks()
	_show_screen(_title_screen)

func _open_compendium() -> void:
	_compendium_screen.show()
	_compendium_screen.open_compendium()

func _confirm_start(hero_id: String) -> void:
	if not RunState.has_saved_run():
		_on_hero_chosen(hero_id)
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Replace saved run?"
	dialog.dialog_text = "Embarking will permanently erase this profile’s saved run. Continue?"
	dialog.ok_button_text = "Replace run"
	dialog.cancel_button_text = "Keep save"
	add_child(dialog)
	dialog.confirmed.connect(_on_hero_chosen.bind(hero_id))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

func _on_hero_chosen(hero_id: String, level: int = -1) -> void:
	RunState.delete_saved_run()
	RunState.start_new_run(hero_id, _title_screen.difficulty if level < 0 else level)
	_screen_before_map_peek = null
	_top_hud.visible = true
	_top_hud.refresh()
	AudioManager.set_act_music(0)
	_show_screen(_blessing_screen)
	_blessing_screen.open_blessing()

func _capture_room() -> Control:
	return _screen_before_map_peek if _current_screen == _map_screen and _screen_before_map_peek != null else _current_screen

func _capture_resume_info() -> Dictionary:
	var active_scr := _capture_room()
	if active_scr == _blessing_screen:
		return _blessing_screen.resume_info()
	elif active_scr == _combat_screen:
		return {"screen": "combat", "kind": _combat_screen.encounter_kind, "enemies": _combat_screen.current_enemy_ids.duplicate(), "cub_reward": _combat_screen._cub_reward_hp}
	elif active_scr == _rest_screen:
		return {"screen": "map" if _rest_screen._used else "rest"}
	elif active_scr == _shop_screen:
		return _shop_screen.resume_info()
	elif active_scr == _event_screen:
		return _event_screen.resume_info()
	elif active_scr == _reward_screen:
		return {"screen": "reward", "was_boss": _reward_screen._was_boss, "offer": _reward_screen.offer}
	return {"screen": "map"}

func _save_and_quit_to_title(quit_game := false) -> void:
	if coop.active:
		coop.save_and_quit(quit_game)
		return
	if RunState.active and not RunState.save_run(_capture_resume_info()):
		_quit_detail.text = "Could not save your run. Check free space and try again."
		return
	if quit_game:
		_quit_game()
	else:
		_return_to_title()

func _quit_game() -> void:
	AudioManager.save_settings()
	get_tree().paused = true
	AudioManager.stop_all()
	# Allow the audio thread to release its streams before Godot exits.
	await get_tree().create_timer(0.15, true, false, true).timeout
	get_tree().quit()

func _on_continue_run() -> void:
	var resume := RunState.load_saved_run()
	if resume.is_empty():
		return
	_restore_room(resume)

func _restore_room(resume: Dictionary) -> void:
	_screen_before_map_peek = null
	_top_hud.visible = true
	_top_hud.refresh()
	AudioManager.set_act_music(RunState.act_index)
	var scr := str(resume.get("screen", "map"))
	match scr:
		"blessing":
			_show_screen(_blessing_screen)
			_blessing_screen.open_blessing(resume)
		"combat":
			var eids: Array = resume.get("enemies", [])
			var kind := str(resume.get("kind", "combat"))
			if eids.is_empty():
				_open_map()
			else:
				_show_screen(_combat_screen)
				_combat_screen.start_combat(eids, kind, int(resume.get("cub_reward", 0)), true)
		"rest":
			_show_screen(_rest_screen)
			_rest_screen.open_rest_site()
		"shop":
			_show_screen(_shop_screen)
			_shop_screen.open_shop(resume)
		"event":
			_show_screen(_event_screen)
			_event_screen.open_random_event(resume)
		"reward":
			_show_screen(_reward_screen)
			var was_boss := bool(resume.get("was_boss", false))
			var unlocked_hero := ""
			# A save may be paused after defeating the third boss.
			if was_boss and RunState.act_index == 2 and RunState.stats_bosses_slain >= 3:
				unlocked_hero = Compendium.record_act3_boss_clear(RunState.hero_id)
			_reward_screen.setup_rewards("boss" if was_boss else "combat", false, unlocked_hero, resume.get("offer", {}), not resume.has("offer"))
		_:
			_open_map()

func _open_map() -> void:
	_screen_before_map_peek = null
	_show_screen(_map_screen)
	if coop.active:
		coop.arrive()
	_map_screen.refresh_map(false)

func _on_hud_map_toggled() -> void:
	if coop.active and _current_screen == _blessing_screen:
		return
	if _current_screen == _map_screen and _screen_before_map_peek != null:
		_close_map_peek()
	elif _current_screen != _map_screen and _current_screen != _title_screen:
		_screen_before_map_peek = _current_screen
		_show_screen(_map_screen)
		_map_screen.refresh_map(true)

func _close_map_peek() -> void:
	if _screen_before_map_peek != null:
		var prev := _screen_before_map_peek
		_screen_before_map_peek = null
		_show_screen(prev)

func _on_map_node_selected(node_data: Dictionary) -> void:
	var ntype: String = str(node_data.get("type", "combat"))
	if coop.active:
		if coop.hosting:
			coop.choose(node_data)
		return
	if ntype == "event":
		ntype = RunState.next_mystery_kind()
	_enter_room(ntype)

func _enter_room(ntype: String, shared_event := "") -> void:
	match ntype:
		"combat", "elite", "boss":
			var enemy_ids := RunState.next_encounter(ntype)
			_show_screen(_combat_screen)
			_combat_screen.start_combat(enemy_ids, ntype)
		"rest":
			_show_screen(_rest_screen)
			_rest_screen.open_rest_site()
		"shop":
			_show_screen(_shop_screen)
			_shop_screen.open_shop()
		"treasure":
			_open_treasure()
		"event":
			_show_screen(_event_screen)
			_event_screen.open_random_event({}, shared_event)

func _open_treasure() -> void:
	_show_screen(_reward_screen)
	_reward_screen.setup_rewards("treasure", false, "", {}, false, coop.chest_choices if coop.active else [])

func _on_combat_won(encounter_kind: String, recruited_cub: bool = false) -> void:
	if coop.active:
		coop.finish_fight(true)
	var unlocked_hero := ""
	if encounter_kind == "boss" and RunState.act_index == 0:
		if Compendium.record_act1_boss_clear(RunState.hero_id):
			unlocked_hero = "shark"
	elif encounter_kind == "boss" and RunState.act_index == 1:
		var anteater_was_unlocked := Compendium.is_anteater_unlocked()
		if Compendium.record_act2_boss_clear(RunState.hero_id):
			unlocked_hero = "wolf"
		if not anteater_was_unlocked and Compendium.is_anteater_unlocked():
			unlocked_hero = "anteater"
	elif encounter_kind == "boss" and RunState.act_index == 2:
		unlocked_hero = Compendium.record_act3_boss_clear(RunState.hero_id)
	elif encounter_kind == "boss" and RunState.act_index == 4:
		if Compendium.record_act5_boss_clear(RunState.difficulty):
			unlocked_hero = "badger"
	_screen_before_map_peek = null
	_battle_loot = true
	_show_screen(_reward_screen)
	_reward_screen.setup_rewards(encounter_kind, recruited_cub, unlocked_hero)

func _on_reward_finished(was_boss: bool) -> void:
	if was_boss:
		if RunState.advance_to_next_act():
			AudioManager.set_act_music(RunState.act_index)
			AudioManager.play("heal")
			_top_hud.refresh()
			_show_screen(_blessing_screen)
			_blessing_screen.open_blessing({"guide":coop.next_guide} if coop.active else {})
		else:
			# The final boss has no map to return to.
			RunState.revive_fallen_hero()
			_show_end_screen(true)
	else:
		_open_map()

func _on_combat_lost() -> void:
	if coop.active:
		coop.finish_fight(false)
	_show_end_screen(false)

func _on_hud_potion_clicked(idx: int, origin_global: Vector2) -> void:
	if coop.active and (coop.at_map or RunState.awaiting_revival()):
		return
	if idx < 0 or idx >= RunState.potions.size():
		return
	var pid: String = RunState.potions[idx]
	if _current_screen == _combat_screen:
		_combat_screen.try_use_potion(idx, origin_global)
	elif _current_screen == _map_screen and _screen_before_map_peek == _combat_screen:
		if pid == "healing_brew":
			_combat_screen.try_use_potion(idx, origin_global)
	elif pid == "healing_brew":
		RunState.remove_potion_at(idx)
		RunState.heal(15)
		AudioManager.play("heal")

func _show_end_screen(victory: bool) -> void:
	_menu.close()
	_compendium_screen.hide()
	RunState.delete_saved_run()
	_abandon_modal.hide()
	var h: Dictionary = GameData.HEROES[RunState.hero_id]
	var stats := RunState.report
	var plays: Dictionary = stats.plays
	var favorite := "—"
	for card in plays:
		if plays[card] > plays.get(favorite, 0):
			favorite = card
	if plays.has(favorite):
		favorite += "  ×%d" % plays[favorite]
	var deck := PackedStringArray()
	var builds := {}
	for card in RunState.deck:
		deck.append(GameData.get_card_display_name(card))
		for tag in GameData.mechanic_tags(card):
			builds[tag] = builds.get(tag, 0) + 1
	var tags := builds.keys()
	tags.sort_custom(func(a,b): return builds[a] > builds[b])
	var breakdown := PackedStringArray()
	for tag in tags:
		breakdown.append("%s %d" % [tag, builds[tag]])
	var relics := PackedStringArray()
	for id in RunState.relics:
		relics.append(GameData.RELICS[id].name)
	# Older saves can resume on the reward screen after the last fight.
	if victory and RunState.act_index == 4:
		Compendium.record_act5_boss_clear(RunState.difficulty)
	var python_unlocked := victory and Compendium.record_victory(RunState.difficulty)
	var unlocks := PackedStringArray()
	for id in ["shark", "wolf", "anteater", "duo", "armadillo", "python", "badger"]:
		unlocks.append("%s %s" % [GameData.HEROES[id].species, _title_screen._unlock_requirement(id).progress])
	var seconds := int(RunState.elapsed_ms() / 1000.0)
	var headline := "%s   ·   %s   ·   Act %d / Floor %d   ·   %d:%02d" % [
		h.name, "Victory" if victory else "Defeat", RunState.act_index + 1, RunState.floor_num, int(seconds / 60.0), seconds % 60]
	if coop.active:
		headline = "Co-op  ·  " + headline
	var lines := PackedStringArray()
	if python_unlocked:
		lines.append("[color=#52e6a1]Rivercoil the Python and his comic unlocked![/color]")
	if not victory:
		lines.append("Fell to  ·  " + (str(stats.cause) if stats.cause else "Event damage"))
	lines.append("Enemies slain  %d     •     Turns  %d     •     Cards played  %d" % [RunState.stats_enemies_slain, RunState.stats_turns_taken, RunState.stats_cards_played])
	lines.append("Damage dealt  %d     •     Best attack hit  %d     •     Damage blocked  %d" % [RunState.stats_damage_dealt, stats.best, stats.blocked])
	lines.append("Most played  ·  " + favorite)
	lines.append("Bosses defeated  ·  " + (", ".join(stats.bosses) if stats.bosses else "None"))
	lines.append("Unlock progress  ·  " + "   /   ".join(unlocks))
	lines.append("Difficulty  ·  %s     •     Seed  ·  %s" % [RunState.LEVELS[RunState.difficulty], stats.seed])
	lines.append("\n[color=#efc479]DECK MECHANICS[/color]\n" + "   ·   ".join(breakdown))
	lines.append("\n[color=#efc479]RELICS  ·  %d[/color]\n%s" % [relics.size(), ", ".join(relics)])
	lines.append("\n[color=#efc479]FINAL DECK  ·  %d[/color]\n%s" % [deck.size(), ", ".join(deck)])
	var summary := "[color=#efc479]" + headline + "[/color]\n\n" + "\n".join(lines)
	Compendium.history.push_front(summary)
	if Compendium.history.size() > 50:
		Compendium.history.pop_back()
	Compendium.save_data()
	AudioManager.finish_run(victory)
	_end_title.text = "THE LION EMPEROR FALLS!" if victory else "FALLEN IN THE SAVANNA"
	_end_title.add_theme_color_override("font_color", UITheme.COL_GOLD if victory else UITheme.COL_CRIMSON)
	_end_body.text = "[center]" + summary + "[/center]"
	_end_body.scroll_to_line(0)
	if victory:
		_end_body.modulate.a = 0.0
		_end_body.create_tween().tween_property(_end_body, "modulate:a", 1.0, 0.55)
		_end_title.pivot_offset = _end_title.size * 0.5
		_end_title.scale = Vector2(0.75, 0.75)
		_end_title.create_tween().tween_property(_end_title, "scale", Vector2.ONE, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for x in [0.16, 0.84]:
			CombatVFX.spawn_on(_end_modal, _end_modal.size * Vector2(x, 0.18), "roar", UITheme.COL_GOLD)
	else:
		_end_body.modulate.a = 1.0
	_end_modal.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _menu.visible:
		return
	elif _compendium_screen.visible:
		if event.keycode == KEY_ESCAPE: _compendium_screen.hide()
	elif _settings_modal.visible:
		if event.keycode == KEY_ESCAPE:
			_settings_modal.hide()
			AudioManager.save_settings()
	elif _current_screen == _profile_screen and event.keycode == KEY_ESCAPE and _profile_screen.close_edit_modal():
		pass
	elif _end_modal.visible:
		return
	elif _abandon_modal.visible:
		if event.keycode == KEY_ESCAPE:
			_abandon_modal.hide()
	elif _deck_modal.visible:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_D:
			_deck_modal.hide()
	elif _upgrade_reveal.visible:
		return
	elif _current_screen == _blessing_screen and (_blessing_screen.picker.visible or _blessing_screen.preview.visible or _blessing_screen._card_pick_box.visible and _blessing_screen._back.visible):
		if event.keycode == KEY_ESCAPE: _blessing_screen.close_picker()
	elif _event_card_modal():
		if event.keycode == KEY_ESCAPE and _event_screen._picker.visible:
			_event_screen._picker.hide()
	elif _room_confirmation() != null:
		if event.keycode == KEY_ESCAPE:
			_room_confirmation().cancel()
	elif not RunState.active:
		return
	elif event.keycode == KEY_D:
		_deck_modal.show_cards("Master Deck", RunState.deck)
	elif event.keycode == KEY_M:
		_on_hud_map_toggled()
	elif event.keycode == KEY_ESCAPE and _current_screen == _map_screen and _screen_before_map_peek != null:
		_close_map_peek()
	elif event.keycode == KEY_ESCAPE and _current_screen == _reward_screen and _reward_screen.close_picker():
		pass
	elif _current_screen == _rest_screen and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_PAGEUP, KEY_PAGEDOWN]:
		if not _rest_screen.turn_page(1 if event.keycode in [KEY_RIGHT, KEY_PAGEDOWN] else -1):
			return
	elif event.keycode == KEY_ESCAPE and _current_screen == _rest_screen and _rest_screen.close_card_picker():
		pass
	elif event.keycode == KEY_ESCAPE and _current_screen == _shop_screen and _shop_screen.back_from_stock():
		pass
	else:
		return
	get_viewport().set_input_as_handled()

func _return_to_title() -> void:
	if coop.active:
		coop.close()
	if RunState.active:
		_combat_screen.stop_combat()
	RunState.active = false
	_abandon_modal.hide()
	_deck_modal.visible = false
	_end_modal.visible = false
	_top_hud.visible = false
	_title_screen.refresh_unlocks()
	_show_screen(_title_screen)
	AudioManager.set_title_music()

func _open_history() -> void:
	var entries := Compendium.history
	_show_journal("Run history", "\n\n─────────────────────────────────────────────\n\n".join(entries) if entries else "Complete a run to see it here.")

func _show_journal(heading: String, content: String) -> void:
	var journal := AcceptDialog.new()
	journal.title = heading
	var style := UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD_DIM, 10, 2)
	journal.add_theme_stylebox_override("panel", style)
	var border := style.duplicate() as StyleBoxFlat
	border.expand_margin_top = 32
	journal.add_theme_stylebox_override("embedded_border", border)
	UITheme.style_button(journal.get_ok_button(), UITheme.COL_GOLD)
	journal.ok_button_text = "Close"
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.add_theme_color_override("default_color", UITheme.COL_TEXT)
	body.add_theme_font_size_override("normal_font_size", AudioManager.reading_size + 2)
	body.text = content
	body.custom_minimum_size = Vector2(730, 450)
	journal.add_child(body)
	add_child(journal)
	_combat_screen.input_blocked = true
	journal.visibility_changed.connect(func():
		if not journal.visible:
			_update_modal_input()
			journal.queue_free()
	)
	journal.popup_centered()
