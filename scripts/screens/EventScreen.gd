class_name EventScreen
extends Control

signal finished
signal start_event_combat(enemy_ids: Array, reward_kind: String, cub_reward_hp: int)
signal run_lost

var _bg_rect: TextureRect
var _event_art: TextureRect
var _title_label: Label
var _body_label: Label
var _choices_box: VBoxContainer
var _card_reward_box: VBoxContainer
var _card_reward_lbl: Label
var _card_reward_row: HBoxContainer
var _skip_card_btn: Button
var _card_picks_left: int = 0
var _card_picks_rare: bool = false
var _last_event_id: String = ""
var _leave_btn: Button
var _keyword_tooltip: KeywordTooltip
var _upgrades := []
var _reveal: Control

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
	center.offset_top = 94
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 468)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)

	var main_hbox := HBoxContainer.new()
	main_hbox.add_theme_constant_override("separation", 24)
	panel.add_child(main_hbox)

	# Left column: Framed Mystery Room Artwork
	var art_col := CenterContainer.new()
	art_col.custom_minimum_size = Vector2(348, 0)
	main_hbox.add_child(art_col)

	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(340, 290)
	art_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	art_col.add_child(art_frame)

	_event_art = TextureRect.new()
	_event_art.custom_minimum_size = Vector2(328, 278)
	_event_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_event_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_frame.add_child(_event_art)

	# Right column: Event Title, Narrative, Choices & Card Picker
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	main_hbox.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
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

var shared_event := ""

func pick_coop_event() -> String:
	# Independent choices must never start a solo combat or kill one player.
	var safe := ["ancient_whetstone", "oasis_spring", "fallen_hunter", "cursed_vault", "whispering_idol", "starlit_library"]
	safe.erase(_last_event_id)
	return safe[RunState.rng.randi() % safe.size()]

func _pick_event() -> Dictionary:
	var pool := []
	for ev in GameData.EVENTS:
		if shared_event != "" and ev.id == shared_event:
			shared_event = ""
			return ev
		if ev.id == _last_event_id:
			continue
		# Each ordinary event has four tickets. The den has one until Slash joins.
		if ev.id == "orphaned_lion_cub":
			if RunState.cub_max_hp == 0:
				pool.append(ev)
		else:
			for i in 4:
				pool.append(ev)
	shared_event = ""
	return pool[RunState.rng.randi_range(0, pool.size() - 1)]

func open_random_event() -> void:
	_upgrades.clear()
	if is_instance_valid(_reveal): _reveal.queue_free()
	_bg_rect.texture = UITheme.load_tex(RunState.get_current_act()["bg"])
	var ev := _pick_event()
	_last_event_id = str(ev["id"])
	_event_art.texture = UITheme.load_tex(str(ev.get("art", "")))
	_title_label.text = ev["title"]
	_body_label.text = ev["text"]
	_leave_btn.visible = false
	_card_reward_box.visible = false
	_card_picks_rare = false
	_keyword_tooltip.hide_tooltip()
	_choices_box.visible = true

	for c in _choices_box.get_children():
		c.queue_free()

	for choice in ev["choices"]:
		if RunState.cub_max_hp > 0 and choice["action"] in ["fight_cub_60_curse", "fight_cub_30_relic"]:
			continue
		var btn := Button.new()
		btn.text = choice["label"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(460, 46)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 15)
		btn.tooltip_text = _build_choice_tooltip(choice)
		UITheme.style_button(btn, UITheme.COL_GOLD)
		if choice.has("gold_cost") and RunState.gold < int(choice["gold_cost"]):
			btn.disabled = true
		if RunState.has_relic("shackled_mane") and choice["action"] in ["gold", "gold_and_hurt", "gold_and_curse", "gamble_gold"]:
			btn.disabled = true
			btn.text += " (Blocked by Shackled Mane)"
		var ch: Dictionary = choice
		btn.pressed.connect(func(): _resolve_choice(ch))
		_frame_choice(btn)
		_choices_box.add_child(btn)
	if ev["id"] == "orphaned_lion_cub" and RunState.cub_max_hp > 0:
		_body_label.text = "You recognize another lion cub's den. You can search the side stash before moving on."
		var leave := Button.new()
		leave.text = "Leave the den"
		leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		leave.custom_minimum_size = Vector2(420, 46)
		UITheme.style_button(leave, UITheme.COL_GOLD)
		leave.pressed.connect(func(): _resolve_choice({"action": "leave"}))
		_frame_choice(leave)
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
			return "Spend %d Gold to permanently remove a starter card from your deck." % int(ch.get("gold_cost", 40)) + _removal_hint()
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
			return "Accept Injury, then win a fight to recruit Slash with 45 HP. Your Block protects Slash. He heals 1 HP per turn while alive. Revive him at half HP at camp."
		"fight_cub_30_relic":
			return "Win a fight to recruit Slash with 30 HP. Your Block protects Slash. He heals 1 HP per turn while alive. Revive him at half HP at camp."
		"buy_two_potions":
			return "Spend %d Gold to gain 2 random Potions." % int(ch.get("gold_cost", 55))
		"mystery_brew":
			return "50% chance to heal 25 HP; 50% chance to take 8 damage and gain +8 Max HP."
		"ambush_fight":
			return "Fight a surprise pride patrol from the current Act for full combat rewards."
		"pay_escape":
			return "Spend %d Gold to distract the patrol and escape unharmed." % int(ch.get("gold_cost", 40))
		"hurt_escape":
			return "Take %d damage while fleeing through the thorny brush." % int(ch.get("hp_cost", 7))
		"gold_and_curse":
			return "Gain %d Gold, but add an unplayable Injury Curse to your deck." % int(ch.get("gold", 150))
		"duplicate_card":
			return "Adds an exact copy of a random card from your deck." + (" Playable cards add 6 HP and Max HP." if RunState.hero_id == "anteater" else "")
		"hurt_remove_card":
			return "Take %d damage to permanently remove a basic starter card from your deck." % int(ch.get("hp_cost", 6)) + _removal_hint()
		"gamble_gold":
			return "50% chance to win 120 Gold; 50% chance to lose 10 HP."
		"gamble_relic":
			return "Spend %d Gold for a 60%% chance to win a random Relic." % int(ch.get("gold_cost", 35))
		"maxhp_for_relic":
			return "Permanently lose %d Max HP to claim a random unowned Relic." % int(ch.get("max_hp_cost", 6))
		"gold_for_maxhp":
			return "Spend %d Gold to permanently gain +%d Max HP and heal %d HP." % [int(ch.get("gold_cost", 50)), int(ch.get("amount", 10)), int(ch.get("amount", 10))]
		"rare_card_pick":
			return "Choose 1 of 3 Rare cards for your hero to add to your deck."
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
			_body_label.text = ("Your claws gleam sharper than ever! Upgraded %s." % upg_name) if upg_name != "" else "Every card in your deck is already upgraded."
		"upgrade_two_hurt":
			var u1 := _upgrade_random_card()
			var u2 := _upgrade_random_card()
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
				RunState.replace_card_in_deck(tf_idx, new_card)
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
			start_event_combat.emit(["lion_cub_60"], "combat", 45)
		"fight_cub_30_relic":
			start_event_combat.emit(["lion_cub_30"], "elite", int(GameData.ENEMIES["lion_cub_30"]["hp_max"]))
		"buy_two_potions":
			var gcost := int(ch.get("gold_cost", 55))
			if RunState.spend_gold(gcost):
				var names: Array[String] = []
				for _i in range(2):
					var pid := RunState.get_random_potion()
					if RunState.add_potion(pid):
						names.append(GameData.POTIONS[pid]["name"])
				AudioManager.play("potion")
				_body_label.text = ("The hyena grins and hands over: %s!" % ", ".join(names)) if not names.is_empty() else "Your potion belt was already full!"
		"mystery_brew":
			if RunState.rng.randf() < 0.5:
				var healed := RunState.heal(25)
				AudioManager.play("heal")
				_body_label.text = "Sweet baobab nectar! Your strength surges back (+%d HP)!" % healed
			else:
				RunState.take_damage(8)
				if RunState.hp == 0:
					_body_label.text = "The volatile elixir overwhelms you."
					_leave_btn.hide()
					run_lost.emit()
					return
				RunState.max_hp += 8
				RunState.state_changed.emit()
				AudioManager.play("buff")
				_body_label.text = "Bitter fire scorches your throat (-8 HP), but hardens your body (+8 Max HP)!"
		"ambush_fight":
			var act_num := RunState.act_index + 1
			var pool: Array = GameData.ENCOUNTERS["act%d_normal" % act_num]
			var eids: Array = pool[RunState.rng.randi() % pool.size()]
			start_event_combat.emit(eids, "combat", 0)
		"pay_escape":
			var gcost := int(ch.get("gold_cost", 40))
			if RunState.spend_gold(gcost):
				AudioManager.play("gold")
				_body_label.text = "You scatter %d Gold into the reeds. While the patrol scrambles, you slip away unseen." % gcost
		"hurt_escape":
			AudioManager.play("slash")
			_body_label.text = "Thorns tear at your hide (-%d HP), but you outrun the patrol." % damage
		"gold_and_curse":
			var g := RunState.add_gold(int(ch.get("gold", 150)))
			RunState.add_card_to_deck(GameData.make_card_instance("injury", false))
			AudioManager.play("debuff")
			_body_label.text = "You pry open the imperial strongbox (+%d Gold), but a crimson hex latches onto your deck (Injury)!" % g
		"duplicate_card":
			if RunState.deck.size() > 0:
				var src: Dictionary = RunState.deck[RunState.rng.randi() % RunState.deck.size()]
				var dup := GameData.make_card_instance(str(src["id"]), bool(src.get("upgraded", false)))
				RunState.add_card_to_deck(dup)
				AudioManager.play("buff")
				_body_label.text = "The obsidian glass shimmers—a twin copy of %s joins your deck!" % GameData.get_card_display_name(dup)
		"hurt_remove_card":
			if RunState.deck.size() > 1:
				var rm_idx := 0
				for i in range(RunState.deck.size()):
					if RunState.deck[i]["rarity"] == "starter":
						rm_idx = i
						break
				var cname := GameData.get_card_display_name(RunState.deck[rm_idx])
				RunState.remove_card_from_deck(rm_idx)
				AudioManager.play("slash")
				_body_label.text = "Shards nick your paws (-%d HP), shattering %s from your deck forever!" % [damage, cname]
		"gamble_gold":
			if RunState.rng.randf() < 0.5:
				var g := RunState.add_gold(120)
				AudioManager.play("gold")
				_body_label.text = "Double sixes! The jackal whistles in awe and tosses you %d Gold." % g
			else:
				RunState.take_damage(10)
				if RunState.hp == 0:
					_body_label.text = "The jackal's loaded dice prove fatal."
					_leave_btn.hide()
					run_lost.emit()
					return
				AudioManager.play("slash")
				_body_label.text = "Snake eyes! The jackal snaps at your heels (-10 HP) and vanishes into the dusk."
		"gamble_relic":
			var gcost := int(ch.get("gold_cost", 35))
			if RunState.spend_gold(gcost):
				if RunState.rng.randf() < 0.6:
					var rid := RunState.get_random_unowned_relic()
					RunState.add_relic(rid)
					AudioManager.play("buff")
					_body_label.text = "Lady luck smiles! The jackal hands over %s (%s)!" % [GameData.RELICS[rid]["name"], GameData.RELICS[rid]["desc"]]
				else:
					AudioManager.play("debuff")
					_body_label.text = "No luck—the jackal pockets your %d Gold with a sly wink." % gcost
		"maxhp_for_relic":
			var mcost := int(ch.get("max_hp_cost", 6))
			RunState.max_hp = maxi(10, RunState.max_hp - mcost)
			RunState.hp = mini(RunState.hp, RunState.max_hp)
			var rid := RunState.get_random_unowned_relic()
			RunState.add_relic(rid)
			AudioManager.play("buff")
			_body_label.text = "The idol drains your vigor (-%d Max HP) and bestows %s!" % [mcost, GameData.RELICS[rid]["name"]]
		"gold_for_maxhp":
			var gcost := int(ch.get("gold_cost", 50))
			var amt := int(ch.get("amount", 10))
			if RunState.spend_gold(gcost):
				RunState.max_hp += amt
				RunState.heal(amt)
				AudioManager.play("heal")
				_body_label.text = "Golden warmth floods your limbs! Gained +%d Max HP and healed %d HP." % [amt, amt]
		"rare_card_pick":
			_leave_btn.visible = false
			_card_picks_left = 1
			_card_picks_rare = true
			_body_label.text = "The starlit glyphs illuminate three rare techniques—choose one to master:"
			_show_next_card_reward()
		_:
			_body_label.text = "You slip back into the savanna brush and continue your hunt."

	if not _upgrades.is_empty():
		_reveal_upgrades()

func _show_next_card_reward() -> void:
	_keyword_tooltip.hide_tooltip()
	if _card_picks_left <= 0:
		_card_reward_box.visible = false
		_leave_btn.visible = true
		_body_label.text = "You finish gathering techniques and prepare to move on."
		return
	_card_reward_box.visible = true
	if _card_picks_rare:
		_card_reward_lbl.text = "Choose 1 Rare Card:"
	else:
		var pick_num := 4 - _card_picks_left
		_card_reward_lbl.text = "Card Reward %d of 3 — Choose a Card:" % pick_num
	for c in _card_reward_row.get_children():
		c.queue_free()
	var choices := RunState.get_reward_cards(3, _card_picks_rare)
	for card in choices:
		Compendium.mark_card(str(card.get("id", "")))
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.set_card_width(208)
		cw.card_clicked.connect(func(_w):
			RunState.add_card_to_deck(card)
			AudioManager.play("card_play")
			_advance_card_reward()
		)
		cw.card_hovered.connect(func(w, hov):
			if hov:
				_keyword_tooltip.show_for_card(w.card_data, _card_reward_row.get_global_rect(), get_viewport_rect().size, 1)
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
	var original: Dictionary = RunState.deck[pick].duplicate(true)
	RunState.upgrade_card_in_deck(pick)
	_upgrades.append([original, RunState.deck[pick].duplicate(true)])
	return GameData.get_card_display_name(RunState.deck[pick])

func _removal_hint() -> String:
	return " Removing a playable card also costs 6 Max HP and up to 6 HP." if RunState.hero_id == "anteater" else ""

# Open-ended gold filigree keeps the scenery visible between choices.
func _frame_choice(btn: Button) -> void:
	var blank := StyleBoxEmpty.new()
	blank.content_margin_left = 28
	blank.content_margin_right = 28
	for state in ["normal","disabled","hover","pressed","focus"]:
		btn.add_theme_stylebox_override(state, blank)
	if not btn.disabled: btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.draw.connect(func():
		var lit := not btn.disabled and (btn.is_hovered() or btn.has_focus())
		var tint := UITheme.COL_GOLD if lit else Color("c69a61")
		if btn.disabled: tint.a = 0.35
		var w := btn.size.x
		var h := btn.size.y * 0.5
		for side in [0,1]:
			var origin := Vector2(w * side, h)
			var dir := 1.0 if side == 0 else -1.0
			var diamond := origin + Vector2(dir * 13,0)
			btn.draw_colored_polygon(PackedVector2Array([diamond+Vector2(-4,0),diamond+Vector2(0,-6),diamond+Vector2(4,0),diamond+Vector2(0,6)]),tint)
			for sign_y in [-1,1]:
				var elbow := origin + Vector2(23 * dir, (h-2)*sign_y)
				btn.draw_line(origin, elbow, tint, 1.25, true)
				btn.draw_line(elbow, elbow+Vector2(dir * (w*0.5-23),0), Color(tint, tint.a * (0.85 if lit else 0.38)),1,true)
	)

func _reveal_upgrades() -> void:
	if DisplayServer.get_name() == "headless":
		_upgrades.clear()
		return
	_leave_btn.hide()
	var shade := ColorRect.new()
	_reveal = shade
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.color = Color(0.04,0.02,0.035,0.84)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var heading := UITheme.inscription("Forging an upgrade", 26, UITheme.COL_GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	box.add_child(row)
	var timeline := shade.create_tween()
	timeline.tween_property(shade, "modulate:a", 1.0, 0.18).from(0.0)
	timeline.tween_interval(0.55)
	for pair in _upgrades:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(247,356)
		row.add_child(holder)
		var glow := UITheme.wash(Color(1,0.72,0.28,0.8))
		glow.position = Vector2(-100,-90)
		glow.size = Vector2(447,536)
		glow.modulate.a = 0
		holder.add_child(glow)
		var card := CardWidget.new()
		card.setup(pair[0])
		card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		card.pivot_offset = card.size * 0.5
		card.position = (holder.custom_minimum_size - card.size) * 0.5
		card.scale = Vector2.ONE * 1.55
		holder.add_child(card)
		var upgraded: Dictionary = pair[1]
		timeline.tween_property(card, "scale:x", 0.02, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		timeline.parallel().tween_property(glow, "modulate:a", 1.0, 0.18)
		timeline.tween_callback(func():
			card.setup(upgraded)
			AudioManager.play("smith"))
		timeline.tween_property(card, "scale:x", 1.55, 0.33).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		timeline.parallel().tween_property(glow, "modulate:a", 0.42, 0.42)
	var done := Button.new()
	done.text = "Continue"
	done.custom_minimum_size = Vector2(170,46)
	done.size_flags_horizontal = SIZE_SHRINK_CENTER
	UITheme.style_button(done)
	box.add_child(done)
	done.disabled = true
	done.modulate.a = 0
	var title := "Cards upgraded" if _upgrades.size() > 1 else "Card upgraded"
	_upgrades.clear()
	timeline.tween_callback(func():
		heading.text = title
		AudioManager.play("buff")
		done.disabled = false
		done.modulate.a = 1)
	done.pressed.connect(func():
		shade.queue_free()
		_leave_btn.show())
