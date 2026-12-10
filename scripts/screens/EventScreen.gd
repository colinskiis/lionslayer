class_name EventScreen
extends Control

signal finished
signal start_event_combat(enemy_ids: Array, reward_kind: String, cub_reward_hp: int)
signal run_lost

var _bg_rect: TextureRect
var _title_label: Label
var _body_label: Label
var _choices_box: VBoxContainer
var _card_reward_box: VBoxContainer
var _card_reward_lbl: Label
var _card_reward_row: HBoxContainer
var _skip_card_btn: Button
var _card_picks_left: int = 0
var _leave_btn: Button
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
	veil.color = Color(0.06, 0.04, 0.07, 0.80)
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 60
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 440)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, Color(0.75, 0.48, 0.95), 14, 3))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vbox.add_child(_title_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 16)
	_body_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vbox.add_child(_body_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_choices_box)

	# Sequential 3-Card Reward picker (used by events like The Lion Cub's Den)
	_card_reward_box = VBoxContainer.new()
	_card_reward_box.visible = false
	_card_reward_box.add_theme_constant_override("separation", 12)
	vbox.add_child(_card_reward_box)

	_card_reward_lbl = Label.new()
	_card_reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_reward_lbl.add_theme_font_size_override("font_size", 16)
	_card_reward_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_card_reward_box.add_child(_card_reward_lbl)

	_card_reward_row = HBoxContainer.new()
	_card_reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_reward_row.add_theme_constant_override("separation", 16)
	_card_reward_box.add_child(_card_reward_row)

	var skip_wrap := CenterContainer.new()
	_card_reward_box.add_child(skip_wrap)
	_skip_card_btn = Button.new()
	_skip_card_btn.text = "Skip This Card"
	_skip_card_btn.custom_minimum_size = Vector2(180, 36)
	UITheme.style_button(_skip_card_btn, UITheme.COL_GOLD_DIM)
	_skip_card_btn.pressed.connect(func():
		AudioManager.play("click")
		_advance_card_reward()
	)
	skip_wrap.add_child(_skip_card_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var btn_wrap := CenterContainer.new()
	vbox.add_child(btn_wrap)

	_leave_btn = Button.new()
	_leave_btn.text = "Continue to Map →"
	_leave_btn.custom_minimum_size = Vector2(220, 44)
	_leave_btn.visible = false
	UITheme.style_button(_leave_btn, UITheme.COL_GOLD)
	_leave_btn.pressed.connect(func():
		AudioManager.play("click")
		finished.emit()
	)
	btn_wrap.add_child(_leave_btn)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func open_random_event() -> void:
	_bg_rect.texture = UITheme.load_tex(RunState.get_current_act()["bg"])
	var ev: Dictionary = GameData.EVENTS[RunState.rng.randi() % GameData.EVENTS.size()]
	_title_label.text = ev["title"]
	_body_label.text = ev["text"]
	_leave_btn.visible = false
	_card_reward_box.visible = false
	_keyword_tooltip.hide_tooltip()
	_choices_box.visible = true

	for c in _choices_box.get_children():
		c.queue_free()

	for choice in ev["choices"]:
		if RunState.cub_max_hp > 0 and choice["action"] in ["fight_cub_60_curse", "fight_cub_30_relic"]:
			continue
		var btn := Button.new()
		btn.text = choice["label"]
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.custom_minimum_size = Vector2(420, 46)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 15)
		btn.tooltip_text = _build_choice_tooltip(choice)
		UITheme.style_button(btn, UITheme.COL_GOLD)
		if choice.has("gold_cost") and RunState.gold < int(choice["gold_cost"]):
			btn.disabled = true
		if RunState.has_relic("shackled_mane") and choice["action"] in ["gold", "gold_and_hurt"]:
			btn.disabled = true
			btn.text += " (Blocked by Shackled Mane)"
		var ch: Dictionary = choice
		btn.pressed.connect(func(): _resolve_choice(ch))
		_choices_box.add_child(btn)
	if ev["id"] == "orphaned_lion_cub" and RunState.cub_max_hp > 0:
		_body_label.text = "You recognize another lion cub's den. You can search the side stash before moving on."
		var leave := Button.new()
		leave.text = "Leave the den"
		leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		leave.custom_minimum_size = Vector2(420, 46)
		UITheme.style_button(leave, UITheme.COL_GOLD)
		leave.pressed.connect(func(): _resolve_choice({"action": "leave"}))
		_choices_box.add_child(leave)

func _build_choice_tooltip(ch: Dictionary) -> String:
	var act: String = str(ch.get("action", "leave"))
	match act:
		"hp_for_relic":
			return "Lose %d HP to receive a random unowned Relic." % int(ch.get("hp_cost", 10))
		"heal":
			return "Restore %d HP (up to your Max HP of %d)." % [int(ch.get("amount", 15)), RunState.max_hp]
		"gold":
			return "Gain %d Gold to spend at Merchant Shops." % int(ch.get("amount", 45))
		"gold_and_hurt":
			return "Gain %d Gold, but take %d damage immediately." % [int(ch.get("gold", 80)), int(ch.get("damage", 8))]
		"potion":
			return "Receive a random Potion (or 30 Gold if your belt is full)."
		"specific_potion":
			var pid := str(ch.get("potion_id", "healing_brew"))
			var p: Dictionary = GameData.POTIONS.get(pid, {})
			return "%s: %s" % [p.get("name", "Potion"), p.get("desc", "")]
		"upgrade_random":
			return "Upgrades 1 random upgradable card in your deck to its + version."
		"upgrade_two_hurt":
			return "Take %d damage to upgrade 2 random cards in your deck." % int(ch.get("hp_cost", 8))
		"max_hp":
			return "Permanently increases your Max HP by %d and heals %d HP." % [int(ch.get("amount", 6)), int(ch.get("amount", 6))]
		"transform_card":
			return "Transforms 1 basic starter card in your deck into a random card for your hero."
		"remove_card":
			return "Spend %d Gold to permanently remove a starter card from your deck." % int(ch.get("gold_cost", 40))
		"heal_oasis":
			var amt := maxi(18, int(float(RunState.max_hp - RunState.hp) * 0.5))
			return "Restores %d HP right now." % amt
		"relic_and_gold":
			return "Gain a random unowned Relic plus %d Gold." % int(ch.get("gold", 35))
		"honor_heal":
			return "Permanently gain +4 Max HP and restore up to 16 HP."
		"three_card_rewards":
			return "Pick from 3 sequential card rewards (choose 1 of 3 cards each time, or skip)."
		"fight_cub_60_curse":
			return "Accept Injury, then win a fight to recruit the Fierce Cub with 60 HP. The cub takes combat damage for you and can be revived at a campfire."
		"fight_cub_30_relic":
			return "Win a fight to recruit the Stray Cub with 30 HP. The cub takes combat damage for you and can be revived at a campfire."
		_:
			return "Continue onward without taking a risk."

func _resolve_choice(ch: Dictionary) -> void:
	AudioManager.play("click")
	_choices_box.visible = false
	_leave_btn.visible = true
	var act: String = str(ch.get("action", "leave"))
	if RunState.has_relic("shackled_mane") and act in ["gold", "gold_and_hurt"]:
		_choices_box.show()
		_leave_btn.hide()
		return
	var damage := int(ch.get("hp_cost", ch.get("damage", 0)))
	if damage > 0:
		RunState.take_damage(damage)
		if RunState.hp == 0:
			_body_label.text = "Your wounds are fatal."
			_leave_btn.hide()
			run_lost.emit()
			return
	match act:
		"hp_for_relic":
			var rid := RunState.get_random_unowned_relic()
			RunState.add_relic(rid)
			AudioManager.play("buff")
			_body_label.text = "You bleed onto the ancient roots (-%d HP). The altar reveals a relic: %s (%s)!" % [damage, GameData.RELICS[rid]["name"], GameData.RELICS[rid]["desc"]]
		"heal":
			var amt := RunState.heal(int(ch.get("amount", 15)))
			AudioManager.play("heal")
			_body_label.text = "You catch your breath and tend your wounds. Restored %d HP!" % amt
		"gold":
			var g := RunState.add_gold(int(ch.get("amount", 45)))
			AudioManager.play("gold")
			_body_label.text = "You uncover a pouch of tarnished pride coins. Gained %d Gold!" % g
		"gold_and_hurt":
			var g := RunState.add_gold(int(ch.get("gold", 80)))
			AudioManager.play("gold")
			_body_label.text = "A lioness scout grazes your flank (-%d HP). You escape with %d Gold." % [damage, g]
		"potion":
			var pid := RunState.get_random_potion()
			if RunState.add_potion(pid):
				AudioManager.play("potion")
				_body_label.text = "You snatch a gleaming bottle: %s!" % GameData.POTIONS[pid]["name"]
			else:
				var g := RunState.add_gold(30)
				_body_label.text = "Your potion belt is full. You take %d Gold instead." % g if g > 0 else "Your belt is full and Shackled Mane prevents you from taking the gold."
		"specific_potion":
			var pid := str(ch.get("potion_id", "healing_brew"))
			if RunState.add_potion(pid):
				AudioManager.play("potion")
				_body_label.text = "You bottle the shimmering spring water: %s!" % GameData.POTIONS[pid]["name"]
			else:
				var healed := RunState.heal(15)
				_body_label.text = "Your belt is full, so you drink it immediately (+%d HP)." % healed
		"upgrade_random":
			var upg_name := _upgrade_random_card()
			AudioManager.play("buff")
			_body_label.text = ("Your claws gleam sharper than ever! Upgraded %s." % upg_name) if upg_name != "" else "Every card in your deck is already upgraded."
		"upgrade_two_hurt":
			var u1 := _upgrade_random_card()
			var u2 := _upgrade_random_card()
			AudioManager.play("buff")
			_body_label.text = "The mystic's burning incense sears your fur (-%d HP), empowering %s%s." % [damage, u1, (", " + u2) if u2 != "" else ""]
		"max_hp":
			var amt := int(ch.get("amount", 6))
			RunState.max_hp += amt
			RunState.heal(amt)
			AudioManager.play("heal")
			_body_label.text = "Steadied by ancient resolve, you gain +%d Max HP!" % amt
		"transform_card":
			if RunState.deck.size() > 0:
				var tf_idx := 0
				for i in range(RunState.deck.size()):
					if RunState.deck[i]["rarity"] == "starter":
						tf_idx = i
						break
				var old_name := GameData.get_card_display_name(RunState.deck[tf_idx])
				var pool := GameData.get_reward_card_pool(RunState.hero_id, "")
				var new_id: String = pool[RunState.rng.randi() % pool.size()]
				var new_card := GameData.make_card_instance(new_id, false)
				RunState.deck[tf_idx] = new_card
				Compendium.mark_card(new_id)
				RunState.state_changed.emit()
				AudioManager.play("buff")
				_body_label.text = "The incense swirls violet! Your %s transforms into %s!" % [old_name, GameData.get_card_display_name(new_card)]
		"remove_card":
			var gcost := int(ch.get("gold_cost", 40))
			if RunState.spend_gold(gcost) and RunState.deck.size() > 1:
				# Remove a basic starter Strike/Defend if present, else first card
				var rm_idx := 0
				for i in range(RunState.deck.size()):
					if RunState.deck[i]["rarity"] == "starter":
						rm_idx = i
						break
				var cname := GameData.get_card_display_name(RunState.deck[rm_idx])
				RunState.remove_card_from_deck(rm_idx)
				AudioManager.play("gold")
				_body_label.text = "The mandrill burns %s into violet ash. Your deck feels leaner and deadlier." % cname
		"heal_oasis":
			var amt := RunState.heal(maxi(18, int(float(RunState.max_hp - RunState.hp) * 0.5)))
			AudioManager.play("heal")
			_body_label.text = "The moonlit spring knits your scars. Healed %d HP!" % amt
		"relic_and_gold":
			var rid := RunState.get_random_unowned_relic()
			RunState.add_relic(rid)
			var g := RunState.add_gold(int(ch.get("gold", 35)))
			AudioManager.play("buff")
			_body_label.text = "You claim %s from the fallen scout's satchel." % GameData.RELICS[rid]["name"]
			_body_label.text += " You also take %d Gold." % g if g > 0 else " Shackled Mane prevents you from taking the gold."
		"honor_heal":
			RunState.max_hp += 4
			var healed := RunState.heal(16)
			AudioManager.play("heal")
			_body_label.text = "You lay stones over the rebel scout. Gained +4 Max HP and healed %d HP." % healed
		"three_card_rewards":
			_leave_btn.visible = false
			_card_picks_left = 3
			_body_label.text = "You rifle through the cub's hidden stash and uncover three caches of battle techniques!"
			_show_next_card_reward()
		"fight_cub_60_curse":
			var injury := GameData.make_card_instance("injury", false)
			RunState.add_card_to_deck(injury)
			AudioManager.play("debuff")
			start_event_combat.emit(["lion_cub_60"], "combat", int(GameData.ENEMIES["lion_cub_60"]["hp_max"]))
		"fight_cub_30_relic":
			start_event_combat.emit(["lion_cub_30"], "elite", int(GameData.ENEMIES["lion_cub_30"]["hp_max"]))
		_:
			_body_label.text = "You slip back into the savanna brush and continue your hunt."

func _show_next_card_reward() -> void:
	_keyword_tooltip.hide_tooltip()
	if _card_picks_left <= 0:
		_card_reward_box.visible = false
		_leave_btn.visible = true
		_body_label.text = "You finish gathering techniques from the den and prepare to move on."
		return
	_card_reward_box.visible = true
	var pick_num := 4 - _card_picks_left
	_card_reward_lbl.text = "Card Reward %d of 3 — Choose a Card:" % pick_num
	for c in _card_reward_row.get_children():
		c.queue_free()
	var choices := RunState.get_reward_cards(3, false)
	for card in choices:
		Compendium.mark_card(str(card.get("id", "")))
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.card_clicked.connect(func(_w):
			RunState.add_card_to_deck(card)
			AudioManager.play("card_play")
			_advance_card_reward()
		)
		cw.card_hovered.connect(func(w, hov):
			if hov:
				_keyword_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size)
			else:
				_keyword_tooltip.hide_tooltip()
		)
		_card_reward_row.add_child(cw)

func _advance_card_reward() -> void:
	_card_picks_left -= 1
	_show_next_card_reward()

func _upgrade_random_card() -> String:
	var cands: Array = []
	for i in range(RunState.deck.size()):
		var c: Dictionary = RunState.deck[i]
		if not c.get("upgraded", false) and c.has("upgrade"):
			cands.append(i)
	if cands.is_empty():
		return ""
	var pick: int = cands[RunState.rng.randi() % cands.size()]
	RunState.upgrade_card_in_deck(pick)
	return GameData.get_card_display_name(RunState.deck[pick])
