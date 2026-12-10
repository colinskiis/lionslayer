class_name RewardScreen
extends Control

signal finished(was_boss: bool)

var _was_boss: bool = false
var _bg_rect: TextureRect
var _title_label: Label
var _gold_label: Label
var _cub_label: Label
var _unlock_label: Label
var _rewards_vbox: VBoxContainer
var _cards_row: HBoxContainer
var _boss_relic_row: HBoxContainer
var _card_section: VBoxContainer
var _boss_section: VBoxContainer
var _continue_btn: Button
var _skip_card_btn: Button
var _skip_relic_btn: Button
var _keyword_tooltip: KeywordTooltip

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_bg_rect)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.06, 0.04, 0.05, 0.82)
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 94
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 520)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 14, 3))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vbox.add_child(_title_label)

	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vbox.add_child(_gold_label)

	_cub_label = Label.new()
	_cub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cub_label.add_theme_color_override("font_color", UITheme.COL_EMERALD)
	vbox.add_child(_cub_label)

	_unlock_label = Label.new()
	_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlock_label.add_theme_font_size_override("font_size", 17)
	_unlock_label.add_theme_color_override("font_color", Color(0.32, 0.94, 1.0))
	_unlock_label.visible = false
	vbox.add_child(_unlock_label)

	_rewards_vbox = VBoxContainer.new()
	_rewards_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_rewards_vbox.add_theme_constant_override("separation", 8)
	vbox.add_child(_rewards_vbox)

	_card_section = VBoxContainer.new()
	_card_section.add_theme_constant_override("separation", 24)
	vbox.add_child(_card_section)

	var card_hdr := Label.new()
	card_hdr.text = "Choose a card to add to your deck"
	card_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_hdr.add_theme_font_size_override("font_size", 15)
	card_hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_card_section.add_child(card_hdr)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 18)
	_card_section.add_child(_cards_row)

	_boss_section = VBoxContainer.new()
	_boss_section.add_theme_constant_override("separation", 8)
	vbox.add_child(_boss_section)

	var boss_hdr := Label.new()
	boss_hdr.text = "BOSS RELIC — Choose 1 Powerful Relic:"
	boss_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_hdr.add_theme_font_size_override("font_size", 16)
	boss_hdr.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	_boss_section.add_child(boss_hdr)

	_boss_relic_row = HBoxContainer.new()
	_boss_relic_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_relic_row.add_theme_constant_override("separation", 12)
	_boss_section.add_child(_boss_relic_row)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var btn_center := CenterContainer.new()
	vbox.add_child(btn_center)

	_skip_card_btn = Button.new()
	_skip_card_btn.text = "Skip Card"
	_skip_card_btn.custom_minimum_size = Vector2(220, 44)
	_skip_card_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(_skip_card_btn, UITheme.COL_GOLD_DIM)
	_skip_card_btn.pressed.connect(func():
		AudioManager.play("click")
		_finish_card_choice()
	)
	btn_center.add_child(_skip_card_btn)

	_skip_relic_btn = Button.new()
	_skip_relic_btn.text = "Skip Boss Relic"
	_skip_relic_btn.custom_minimum_size = Vector2(220, 44)
	_skip_relic_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(_skip_relic_btn, UITheme.COL_GOLD_DIM)
	_skip_relic_btn.pressed.connect(func():
		AudioManager.play("click")
		_boss_section.hide()
		_update_footer()
	)
	btn_center.add_child(_skip_relic_btn)

	_continue_btn = Button.new()
	_continue_btn.custom_minimum_size = Vector2(220, 44)
	_continue_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(_continue_btn, UITheme.COL_EMERALD)
	_continue_btn.pressed.connect(func():
		if _card_section.visible or _boss_section.visible:
			return
		AudioManager.play("click")
		finished.emit(_was_boss)
	)
	btn_center.add_child(_continue_btn)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func setup_rewards(kind: String, recruited_cub: bool = false, unlocked_hero: String = "") -> void:
	# kind: combat | elite | boss | treasure
	_was_boss = (kind == "boss")
	_bg_rect.texture = UITheme.load_tex(RunState.get_current_act()["bg"])
	_title_label.text = "TREASURE CHEST!" if kind == "treasure" else ("ACT BOSS SLAIN!" if _was_boss else "SPOILS OF BATTLE")
	_continue_btn.text = "Advance to Next Act →" if (_was_boss and RunState.act_index < 2) else ("Claim Victory!" if _was_boss else "Continue to Map →")
	_cub_label.visible = recruited_cub
	_cub_label.text = "Lion Cub joined your party · %d HP" % RunState.cub_hp
	_unlock_label.visible = unlocked_hero != ""
	if unlocked_hero == "shark":
		_unlock_label.add_theme_color_override("font_color", Color(0.32, 0.94, 1.0))
		_unlock_label.text = "NEW HERO UNLOCKED: TIDEBREAKER (SHARK)! Available on the Title Screen."
	elif unlocked_hero == "wolf":
		_unlock_label.add_theme_color_override("font_color", Color(0.78, 0.64, 1.0))
		_unlock_label.text = "NEW HERO UNLOCKED: FROSTFANG (WOLF)! Available on the Title Screen."

	for c in _rewards_vbox.get_children(): c.queue_free()
	for c in _cards_row.get_children(): c.queue_free()
	for c in _boss_relic_row.get_children(): c.queue_free()

	# Gold reward
	var base_gold := 22 if kind == "combat" else (42 if kind == "elite" else (95 if kind == "boss" else 50))
	var gold_amt := base_gold + RunState.rng.randi_range(-4, 8)
	if RunState.has_relic("golden_mane") and kind != "treasure":
		gold_amt = int(float(gold_amt) * 1.2)
	_gold_label.visible = not RunState.has_relic("shackled_mane")
	_gold_label.text = "+%d Gold collected" % gold_amt
	if _gold_label.visible:
		RunState.add_gold(gold_amt)

	# Relic reward for elite or treasure
	if kind in ["elite", "treasure"]:
		var rid := RunState.get_random_unowned_relic(["common", "uncommon", "rare"])
		Compendium.mark_relic(rid)
		var rdata: Dictionary = GameData.RELICS[rid]
		_add_claim_button("Claim Relic: %s" % rdata["name"], "relics", rid, rdata["color"], "%s [%s Relic]\n%s" % [rdata["name"], str(rdata["rarity"]).capitalize(), rdata["desc"]], func():
			RunState.add_relic(rid)
			AudioManager.play("buff")
		)

	# Potion reward chance
	var potion_chance := 0.55 if kind == "combat" else 0.85
	if RunState.rng.randf() < potion_chance and RunState.potions.size() < RunState.max_potions:
		var pid := RunState.get_random_potion()
		Compendium.mark_potion(pid)
		var pdata: Dictionary = GameData.POTIONS[pid]
		_add_claim_button("Claim Potion: %s" % pdata["name"], "potions", pid, pdata["color"], "%s [Potion]\n%s" % [pdata["name"], pdata["desc"]], func():
			RunState.add_potion(pid)
			AudioManager.play("potion")
		)

	# Card picker (for combat/elite/boss)
	_card_section.visible = (kind != "treasure")
	if _card_section.visible:
		var num_cards := 2 if RunState.has_relic("cursed_fang") else 3
		var choices := RunState.get_reward_cards(num_cards, _was_boss)
		for card in choices:
			Compendium.mark_card(str(card.get("id", "")))
			var cw := CardWidget.new()
			cw.setup(card, -1, -1, true)
			cw.card_clicked.connect(func(_w):
				RunState.add_card_to_deck(card)
				AudioManager.play("card_play")
				_finish_card_choice()
			)
			cw.card_hovered.connect(func(w, hov):
				if hov:
					_keyword_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size)
				else:
					_keyword_tooltip.hide_tooltip()
			)
			_cards_row.add_child(cw)

	# Boss Relic picker (if boss & not final act)
	_boss_section.visible = (_was_boss and RunState.act_index < 2)
	if _boss_section.visible:
		var boss_relics := RunState.get_random_boss_relics(3)
		for rid in boss_relics:
			Compendium.mark_relic(rid)
			var rdata: Dictionary = GameData.RELICS[rid]
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(215, 86)
			btn.text = "%s\n%s" % [rdata["name"], rdata["desc"]]
			UITheme.set_btn_icon(btn, "relics", rid, 30)
			btn.tooltip_text = "%s [Boss Relic]\n%s\n\nClick to claim this Boss Relic for the rest of your run." % [rdata["name"], rdata["desc"]]
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.add_theme_font_size_override("font_size", 12)
			UITheme.style_button(btn, rdata["color"])
			btn.pressed.connect(func():
				RunState.add_relic(rid)
				AudioManager.play("buff")
				_boss_section.visible = false
				_update_footer()
			)
			_boss_relic_row.add_child(btn)
	_update_footer()

func _finish_card_choice() -> void:
	_keyword_tooltip.hide_tooltip()
	_card_section.hide()
	_update_footer()

func _update_footer() -> void:
	_skip_card_btn.visible = _card_section.visible
	_skip_relic_btn.visible = not _card_section.visible and _boss_section.visible
	_continue_btn.visible = not _card_section.visible and not _boss_section.visible

func _add_claim_button(label_txt: String, icon_cat: String, icon_id: String, col: Color, tip_txt: String, on_claim: Callable) -> void:
	var btn := Button.new()
	btn.text = label_txt
	UITheme.set_btn_icon(btn, icon_cat, icon_id, 24)
	btn.tooltip_text = tip_txt
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(360, 44)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(btn, col)
	btn.pressed.connect(func():
		on_claim.call()
		btn.disabled = true
		btn.text = "✓  Claimed"
	)
	_rewards_vbox.add_child(btn)
