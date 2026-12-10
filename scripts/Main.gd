extends Control

var _profile_screen: ProfileSelectScreen
var _title_screen: TitleScreen
var _compendium_screen: CompendiumScreen
var _blessing_screen: BlessingScreen
var _map_screen: MapScreen
var _combat_screen: CombatScreen
var _reward_screen: RewardScreen
var _rest_screen: RestSiteScreen
var _shop_screen: ShopScreen
var _event_screen: EventScreen
var _top_hud: TopHUD
var _deck_modal: DeckViewerModal
var _settings_modal: SettingsModal
var _abandon_modal: ColorRect
var _keep_playing_btn: Button
var _end_modal: ColorRect
var _end_title: Label
var _end_body: Label

var _current_screen: Control = null
var _screen_before_map_peek: Control = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _build_global_theme()
	_build_screens()
	_show_screen(_profile_screen)
	_profile_screen.refresh_profiles()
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
	_profile_screen.settings_pressed.connect(func(): _settings_modal.open_settings())
	add_child(_profile_screen)

	_title_screen = TitleScreen.new()
	_title_screen.hero_chosen.connect(_on_hero_chosen)
	_title_screen.continue_run_pressed.connect(_on_continue_run)
	_title_screen.compendium_pressed.connect(_open_compendium)
	_title_screen.settings_pressed.connect(func(): _settings_modal.open_settings())
	_title_screen.switch_profile_pressed.connect(_open_profile_select)
	add_child(_title_screen)

	_compendium_screen = CompendiumScreen.new()
	_compendium_screen.back_pressed.connect(_return_to_title)
	add_child(_compendium_screen)

	_blessing_screen = BlessingScreen.new()
	_blessing_screen.finished.connect(_open_map)
	add_child(_blessing_screen)

	_map_screen = MapScreen.new()
	_map_screen.node_selected.connect(_on_map_node_selected)
	_map_screen.peek_closed.connect(_close_map_peek)
	add_child(_map_screen)

	_combat_screen = CombatScreen.new()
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
	_top_hud.settings_clicked.connect(func(): _settings_modal.open_settings())
	_top_hud.menu_clicked.connect(_ask_to_abandon_run)
	add_child(_top_hud)

	_deck_modal = DeckViewerModal.new()
	add_child(_deck_modal)

	_settings_modal = SettingsModal.new()
	add_child(_settings_modal)

	_build_end_modal()
	_build_abandon_modal()
	for modal in [_deck_modal, _settings_modal, _abandon_modal, _end_modal, _rest_screen._confirm_modal, _shop_screen._confirm_modal]:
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

	var title := Label.new()
	title.text = "Return to Title?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	content.add_child(title)

	var detail := Label.new()
	detail.text = "Save & Quit to resume this run later, or Abandon Run to end it."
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

	var save_quit_btn := Button.new()
	save_quit_btn.text = "Save & Quit"
	save_quit_btn.custom_minimum_size = Vector2(156, 44)
	UITheme.style_button(save_quit_btn, UITheme.COL_EMERALD, Color(0.12, 0.28, 0.16))
	save_quit_btn.pressed.connect(func():
		AudioManager.play("click")
		_save_and_quit_to_title()
	)
	buttons.add_child(save_quit_btn)

	var abandon_btn := Button.new()
	abandon_btn.text = "Abandon Run"
	abandon_btn.custom_minimum_size = Vector2(148, 44)
	UITheme.style_button(abandon_btn, UITheme.COL_CRIMSON)
	abandon_btn.pressed.connect(func():
		AudioManager.play("click")
		RunState.delete_saved_run()
		_return_to_title()
	)
	buttons.add_child(abandon_btn)

func _ask_to_abandon_run() -> void:
	_abandon_modal.show()
	_keep_playing_btn.grab_focus()

func _update_modal_input() -> void:
	var blocked := _settings_modal.visible or _abandon_modal.visible or _end_modal.visible or _deck_modal.visible or _room_confirmation() != null
	var focus_behavior := Control.FOCUS_BEHAVIOR_DISABLED if blocked else Control.FOCUS_BEHAVIOR_INHERITED
	_combat_screen.input_blocked = blocked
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
	_end_modal.color = Color(0.03, 0.02, 0.03, 0.88)
	_end_modal.visible = false
	_end_modal.z_index = 120
	add_child(_end_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 320)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 16, 3))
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

	_end_body = Label.new()
	_end_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body.add_theme_font_size_override("font_size", 16)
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
	if _current_screen != null:
		_current_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	for s in [_profile_screen, _title_screen, _compendium_screen, _blessing_screen, _map_screen, _combat_screen, _reward_screen, _rest_screen, _shop_screen, _event_screen]:
		s.visible = (s == target)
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
	_top_hud.visible = false
	_show_screen(_compendium_screen)
	_compendium_screen.open_compendium()

func _on_hero_chosen(hero_id: String) -> void:
	RunState.delete_saved_run()
	RunState.start_new_run(hero_id)
	_screen_before_map_peek = null
	_top_hud.visible = true
	_top_hud.refresh()
	AudioManager.set_act_music(0)
	_show_screen(_blessing_screen)
	_blessing_screen.open_blessing()

func _capture_resume_info() -> Dictionary:
	var active_scr: Control = _screen_before_map_peek if (_current_screen == _map_screen and _screen_before_map_peek != null) else _current_screen
	if active_scr == _blessing_screen:
		return {"screen": "blessing"}
	elif active_scr == _combat_screen:
		return {"screen": "combat", "kind": _combat_screen.encounter_kind, "enemies": _combat_screen.current_enemy_ids.duplicate()}
	elif active_scr == _rest_screen:
		return {"screen": "rest"}
	elif active_scr == _shop_screen:
		return {"screen": "shop"}
	elif active_scr == _event_screen:
		return {"screen": "event"}
	elif active_scr == _reward_screen:
		return {"screen": "reward", "was_boss": _reward_screen._was_boss}
	return {"screen": "map"}

func _save_and_quit_to_title() -> void:
	if RunState.active:
		RunState.save_run(_capture_resume_info())
	_return_to_title()

func _on_continue_run() -> void:
	var resume := RunState.load_saved_run()
	if resume.is_empty():
		return
	_screen_before_map_peek = null
	_top_hud.visible = true
	_top_hud.refresh()
	AudioManager.set_act_music(RunState.act_index)
	var scr := str(resume.get("screen", "map"))
	match scr:
		"blessing":
			_show_screen(_blessing_screen)
			_blessing_screen.open_blessing()
		"combat":
			var eids: Array = resume.get("enemies", [])
			var kind := str(resume.get("kind", "combat"))
			if eids.is_empty():
				_open_map()
			else:
				_show_screen(_combat_screen)
				_combat_screen.start_combat(eids, kind)
		"rest":
			_show_screen(_rest_screen)
			_rest_screen.open_rest_site()
		"shop":
			_show_screen(_shop_screen)
			_shop_screen.open_shop()
		"event":
			_show_screen(_event_screen)
			_event_screen.open_random_event()
		"reward":
			_show_screen(_reward_screen)
			_reward_screen.setup_rewards("boss" if bool(resume.get("was_boss", false)) else "combat")
		_:
			_open_map()

func _open_map() -> void:
	_screen_before_map_peek = null
	_show_screen(_map_screen)
	_map_screen.refresh_map(false)

func _on_hud_map_toggled() -> void:
	if _current_screen == _map_screen and _screen_before_map_peek != null:
		_close_map_peek()
	elif _current_screen != _map_screen and _current_screen != _title_screen and _current_screen != _compendium_screen:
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
	var act_num := RunState.act_index + 1
	match ntype:
		"combat":
			var pool: Array = GameData.ENCOUNTERS["act%d_normal" % act_num]
			var enemy_ids: Array = pool[RunState.rng.randi() % pool.size()]
			_show_screen(_combat_screen)
			_combat_screen.start_combat(enemy_ids, "combat")
		"elite":
			var pool: Array = GameData.ENCOUNTERS["act%d_elite" % act_num]
			var enemy_ids: Array = pool[RunState.rng.randi() % pool.size()]
			_show_screen(_combat_screen)
			_combat_screen.start_combat(enemy_ids, "elite")
		"boss":
			var enemy_ids: Array = GameData.ENCOUNTERS["act%d_boss" % act_num]
			_show_screen(_combat_screen)
			_combat_screen.start_combat(enemy_ids, "boss")
		"rest":
			_show_screen(_rest_screen)
			_rest_screen.open_rest_site()
		"shop":
			_show_screen(_shop_screen)
			_shop_screen.open_shop()
		"treasure":
			_show_screen(_reward_screen)
			_reward_screen.setup_rewards("treasure")
		"event":
			_show_screen(_event_screen)
			_event_screen.open_random_event()

func _on_combat_won(encounter_kind: String, recruited_cub: bool = false) -> void:
	var unlocked_hero := ""
	if encounter_kind == "boss" and RunState.act_index == 0:
		if Compendium.record_act1_boss_clear(RunState.hero_id):
			unlocked_hero = "shark"
	elif encounter_kind == "boss" and RunState.act_index == 1:
		if Compendium.record_act2_boss_clear(RunState.hero_id):
			unlocked_hero = "wolf"
	_show_screen(_reward_screen)
	_reward_screen.setup_rewards(encounter_kind, recruited_cub, unlocked_hero)

func _on_reward_finished(was_boss: bool) -> void:
	if was_boss:
		if RunState.advance_to_next_act():
			AudioManager.set_act_music(RunState.act_index)
			AudioManager.play("heal")
			_top_hud.refresh()
			_show_screen(_blessing_screen)
			_blessing_screen.open_blessing()
		else:
			_show_end_screen(true)
	else:
		_open_map()

func _on_combat_lost() -> void:
	_show_end_screen(false)

func _on_hud_potion_clicked(idx: int, origin_global: Vector2) -> void:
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
	RunState.delete_saved_run()
	_abandon_modal.hide()
	var h: Dictionary = GameData.HEROES[RunState.hero_id]
	var stats := "\n\nAct Reached: %d   •   Floor: %d\nEnemies Slain: %d   •   Bosses Slain: %d\nDamage Dealt: %d   •   Cards Played: %d\nFinal Deck: %d Cards   •   Relics: %d" % [
		RunState.act_index + 1, RunState.floor_num,
		RunState.stats_enemies_slain, RunState.stats_bosses_slain,
		RunState.stats_damage_dealt, RunState.stats_cards_played,
		RunState.deck.size(), RunState.relics.size()
	]
	if victory:
		AudioManager.play("victory")
		_end_title.text = "THE LION EMPEROR FALLS!"
		_end_title.add_theme_color_override("font_color", UITheme.COL_GOLD)
		_end_body.text = "Victory! As the %s, you conquered all 3 Acts of the Savanna!" % h["name"] + stats
	else:
		AudioManager.play("defeat")
		_end_title.text = "FALLEN IN THE SAVANNA"
		_end_title.add_theme_color_override("font_color", UITheme.COL_CRIMSON)
		_end_body.text = "Your %s fell in battle. Sharpen your claws and challenge the pride again!" % h["name"] + stats
	_end_modal.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _settings_modal.visible:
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
	elif event.keycode == KEY_ESCAPE and _current_screen == _rest_screen and _rest_screen.close_card_picker():
		pass
	elif event.keycode == KEY_ESCAPE and _current_screen == _shop_screen and _shop_screen.close_card_picker():
		pass
	else:
		return
	get_viewport().set_input_as_handled()

func _return_to_title() -> void:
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
