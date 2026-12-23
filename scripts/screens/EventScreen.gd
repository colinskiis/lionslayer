class_name EventScreen
extends Control

signal finished
signal treasure_found
signal start_event_combat(enemy_ids: Array, reward_kind: String, cub_reward_hp: int)
signal run_lost

const DECK_ACTIONS := {
	"transform_card": "Transform", "remove_card": "Remove", "hurt_remove_card": "Remove",
	"duplicate_card": "Duplicate", "upgrade_card": "Upgrade", "upgrade_two_hurt": "Upgrade",
}
var _picker := preload("res://scripts/ui/EventCardPicker.gd").new()
var _reveal := preload("res://scripts/ui/EventCardReveal.gd").new()
var _pending: Dictionary = {}
var _deck_result := ""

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
	panel.custom_minimum_size = Vector2(1060, 468)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)

	var main_hbox := HBoxContainer.new()
	main_hbox.add_theme_constant_override("separation", 24)
	panel.add_child(main_hbox)

	# Left column: Framed Mystery Room Artwork
	var art_col := CenterContainer.new()
	art_col.custom_minimum_size = Vector2(448, 0)
	main_hbox.add_child(art_col)

	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(440, 440)
	var border := UITheme.make_panel_style(Color("201517"), UITheme.COL_GOLD, 5, 1)
	border.set_content_margin_all(4)
	art_frame.add_theme_stylebox_override("panel", border)
	art_col.add_child(art_frame)

	_event_art = TextureRect.new()
	_event_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_event_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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

	add_child(_picker)
	_picker.confirmed.connect(_commit_cards)
	add_child(_reveal)
	_reveal.finished.connect(func():
		_body_label.text = _deck_result
		_leave_btn.show()
	)

var shared_event := ""

# Only independent, nonlethal choices belong in the shared rotation.
const COOP_EVENTS := [
	"coin_nests", "scale_scribe", "berry_stall", "honey_bridge", "mask_drum", "violet_crater",
	"ancient_whetstone", "oasis_spring", "fallen_hunter", "cursed_vault",
	"whispering_idol", "starlit_library", "root_supper", "reed_ferry",
	"ash_steps", "buried_toll", "echo_choir", "dust_tracks", "night_watch", "thorn_school",
]

const TREASURE := "treasure"

func _draw_event(ids: Array) -> String:
	var available := ids.filter(func(id): return id not in RunState.event_history)
	if available.is_empty():
		# Start a new ordinary rotation without resetting the den or lessons.
		for id in ids:
			RunState.event_history.erase(id)
		available = ids
	return available[RunState.rng.randi_range(0, available.size() - 1)]

func pick_coop_event() -> String:
	return TREASURE if RunState.next_mystery_is_chest() else _draw_event(COOP_EVENTS)

func _pick_event(resume_id: String = "") -> Dictionary:
	var by_id := {}
	for ev in GameData.EVENTS:
		by_id[ev.id] = ev
	var requested := shared_event
	shared_event = ""
	# A resume keeps the original encounter without spending a new mystery slot.
	if resume_id in by_id and (resume_id not in GameData.SLASH_LESSONS or RunState.slash_active()):
		return by_id[resume_id]
	if requested in COOP_EVENTS:
		if requested in RunState.event_history:
			# Guests follow the host when it starts a fresh rotation.
			for id in COOP_EVENTS:
				RunState.event_history.erase(id)
		return by_id[requested]
	var den: Dictionary = by_id["orphaned_lion_cub"]
	by_id.erase(den.id)
	var can_visit_den: bool = not RunState.cub_den_seen and RunState.cub_max_hp == 0 and den.id not in RunState.event_history
	if can_visit_den and RunState.rng.randi_range(1, 53) == 1:
		return den
	var lessons := []
	for id in GameData.SLASH_LESSONS:
		var lesson: Dictionary = by_id[id]
		by_id.erase(id)
		if RunState.slash_active() and id not in RunState.slash_training and id not in RunState.event_history:
			lessons.append(lesson)
	if not lessons.is_empty() and RunState.rng.randi_range(1, 4) == 1:
		return lessons[RunState.rng.randi_range(0, lessons.size() - 1)]
	var ordinary := by_id.keys()
	if ordinary.all(func(id): return id in RunState.event_history):
		if not lessons.is_empty():
			return lessons[RunState.rng.randi_range(0, lessons.size() - 1)]
		if can_visit_den: return den
	return by_id[_draw_event(ordinary)]

func open_random_event(saved: Dictionary = {}) -> void:
	_picker.hide()
	_reveal.reset()
	_pending = {}
	_deck_result = saved.get("deck_result", "")
	_bg_rect.texture = UITheme.load_tex(RunState.get_current_act()["bg"])
	if shared_event == TREASURE or (shared_event.is_empty() and saved.is_empty() and RunState.next_mystery_is_chest()):
		shared_event = ""
		_last_event_id = ""
		treasure_found.emit()
		return
	var ev := _pick_event(saved.get("id", ""))
	_last_event_id = str(ev["id"])
	if _last_event_id == "orphaned_lion_cub":
		RunState.cub_den_seen = true
	if _last_event_id not in RunState.event_history:
		RunState.event_history.append(_last_event_id)
	_event_art.texture = ev.art
	_title_label.text = ev["title"]
	_body_label.text = ev["text"]
	_leave_btn.visible = false
	_card_reward_box.visible = false
	_card_picks_rare = false
	_keyword_tooltip.hide_tooltip()
	_choices_box.visible = true

	for c in _choices_box.get_children():
		c.queue_free()

	if not _deck_result.is_empty():
		_choices_box.hide()
		_body_label.text = _deck_result
		_leave_btn.show()
		return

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
		if choice.action == "sell_potion":
			btn.disabled = RunState.potions.is_empty()
			if not btn.disabled:
				btn.text = "Sell %s for %d Gold" % [GameData.POTIONS[RunState.potions[0]].name, choice.amount]
		if choice.action == "random_drills" and _drill_candidates().size() < 2:
			btn.disabled = true
			btn.tooltip_text = "You need two cards that can still be upgraded."
		if choice.has("gold_cost") and RunState.gold < int(choice["gold_cost"]):
			btn.disabled = true
		if RunState.has_relic("shackled_mane") and choice["action"] in ["gold", "gold_and_hurt", "gold_and_curse", "gamble_gold", "sell_potion", "watch_pay"]:
			btn.disabled = true
			btn.text += " (Blocked by Shackled Mane)"
		if choice.action in DECK_ACTIONS and not _can_choose(choice):
			btn.disabled = true
			if choice.action in ["upgrade_two_hurt", "upgrade_card"]:
				btn.tooltip_text = "Not enough cards left to upgrade."
			elif choice.action in ["remove_card", "hurt_remove_card"] and RunState.deck.size() <= 1:
				btn.tooltip_text = "Keep at least one card in your deck."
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

func _drill_candidates() -> Array:
	return range(RunState.deck.size()).filter(func(i):
		var card: Dictionary = RunState.deck[i]
		return card.has("upgrade") and not card.get("upgraded", false))

func _watch_pay() -> int:
	return mini(84, 20 + 8 * RunState.relics.size())

func _build_choice_tooltip(ch: Dictionary) -> String:
	var act: String = str(ch.get("action", "leave"))
	match act:
		"train_slash":
			return "Train Slash for the rest of this run. Each lesson can be learned once."
		"sell_potion":
			return "Trade the leftmost potion on your belt for %d Gold." % ch.amount
		"watch_pay":
			return "Your current relics earn you %d Gold tonight." % _watch_pay()
		"shop_discount":
			return "Shop card removal will cost %d Gold next time. The usual increases still apply." % maxi(0, RunState.card_remove_cost - ch.amount)
		"random_drills":
			return "Upgrade two different eligible cards at random."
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
		"upgrade_card":
			return "Choose a card to upgrade to its + version."
		"upgrade_two_hurt":
			return "Take %d damage to upgrade two cards of your choice." % int(ch.get("hp_cost", 8))
		"max_hp":
			return "Permanently increases your Max HP by %d and heals %d HP." % [int(ch.get("amount", 6)), int(ch.get("amount", 6))]
		"transform_card":
			return "Choose a card to replace with a different random card from your reward pool."
		"remove_card":
			return "Spend %d Gold to permanently remove a card you choose from your deck." % int(ch.get("gold_cost", 40))
		"heal_oasis":
			var amt := maxi(18, int(float(RunState.max_hp - RunState.hp) * 0.5))
			return "Restores %d HP right now." % amt
		"relic_and_gold":
			return "Gain a random unowned Relic plus %d Gold." % int(ch.get("gold", 35))
		"honor_heal":
			return "Permanently gain +4 Max HP and restore up to 20 HP total."
		"three_card_rewards":
			return "Pick from 3 sequential card rewards (choose 1 of 3 cards each time, or skip)."
		"fight_cub_60_curse":
			return "Accept Injury, then win a fight to recruit Slash with 45 HP. Your Block protects Slash. He heals 1 HP per turn while alive. Revive him at half HP at camp."
		"fight_cub_30_relic":
			return "Win a fight to recruit Slash with 30 HP. Your Block protects Slash. He heals 1 HP per turn while alive. Revive him at half HP at camp."
		"buy_two_potions":
			return "Spend %d Gold to gain 2 random Potions." % int(ch.get("gold_cost", 55))
		"mystery_brew":
			return "50% chance to heal 25 HP; 50% chance to take 8 damage, then gain 8 Max HP and heal 8."
		"ambush_fight":
			return "Fight a surprise pride patrol from the current Act for full combat rewards."
		"pay_escape":
			return "Spend %d Gold to distract the patrol and escape unharmed." % int(ch.get("gold_cost", 40))
		"hurt_escape":
			return "Take %d damage while fleeing through the thorny brush." % int(ch.get("hp_cost", 7))
		"gold_and_curse":
			return "Gain %d Gold, but add an unplayable Injury Curse to your deck." % int(ch.get("gold", 150))
		"duplicate_card":
			var gain: int = GameData.RELICS.living_deck.card_hp
			return "Choose a card to copy, keeping its upgrades." + (" Gain %d Max HP and heal %d." % [gain, gain] if RunState.has_relic("living_deck") else "")
		"hurt_remove_card":
			return "Take %d damage to permanently remove a card you choose from your deck." % int(ch.get("hp_cost", 6))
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
	if _picker.visible or _reveal.visible or not _choices_box.visible:
		return
	AudioManager.play("click")
	if ch.get("action") in DECK_ACTIONS:
		_choose_cards(ch)
		return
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
		"train_slash":
			if RunState.train_slash(_last_event_id):
				_body_label.text = ch.result
				AudioManager.play("buff")
		"sell_potion":
			if not RunState.potions.is_empty() and not RunState.has_relic("shackled_mane"):
				RunState.remove_potion_at(0)
				_body_label.text = "The ferryman tucks the bottle into his coat and hands you %d Gold." % RunState.add_gold(ch.amount)
				AudioManager.play("gold")
		"watch_pay":
			_body_label.text = "The wire jingles just once. A curious mouse. At dawn you collect %d Gold." % RunState.add_gold(_watch_pay())
			AudioManager.play("gold")
		"shop_discount":
			RunState.card_remove_cost = maxi(0, RunState.card_remove_cost - ch.amount)
			RunState.state_changed.emit()
			_body_label.text = "The merchants stamp your ledger. Your next shop removal costs %d Gold." % RunState.card_remove_cost
		"random_drills":
			var candidates := _drill_candidates()
			var names := PackedStringArray()
			for i in mini(2, candidates.size()):
				var index: int = candidates.pop_at(RunState.rng.randi_range(0, candidates.size() - 1))
				RunState.upgrade_card_in_deck(index)
				names.append(GameData.get_card_display_name(RunState.deck[index]))
			_body_label.text = "The coach whistles. Upgraded " + " and ".join(names) + "."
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
		"max_hp":
			var amt := int(ch.get("amount", 6))
			RunState.gain_max_hp(amt)
			AudioManager.play("heal")
			_body_label.text = "Steadied by ancient resolve, you gain +%d Max HP!" % amt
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
			var healed := RunState.gain_max_hp(4)
			healed += RunState.heal(16)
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
				RunState.gain_max_hp(8)
				AudioManager.play("buff")
				_body_label.text = "You withstand 8 damage, gain 8 Max HP and heal 8 HP."
		"ambush_fight":
			start_event_combat.emit(RunState.next_encounter("combat"), "combat", 0)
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
				RunState.gain_max_hp(amt)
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

func resume_info() -> Dictionary:
	var info := {"screen": "event"}
	if _leave_btn.visible:
		info.id = _last_event_id
		info.deck_result = _body_label.text
	elif not _deck_result.is_empty() or _choices_box.visible:
		info.id = _last_event_id
		info.deck_result = _deck_result
	return info

func _required(action: String) -> int:
	return 2 if action == "upgrade_two_hurt" else 1

func _can_choose(ch: Dictionary) -> bool:
	if RunState.gold < int(ch.get("gold_cost", 0)):
		return false
	match DECK_ACTIONS[ch.action]:
		"Duplicate": return RunState.deck.any(func(card): return not card.get("slash", false))
		"Remove": return RunState.deck.size() > 1
		"Upgrade":
			var eligible := RunState.deck.filter(func(c): return c.has("upgrade") and not c.get("upgraded", false))
			return eligible.size() >= _required(ch.action)
	return not RunState.deck.is_empty()

func _choose_cards(ch: Dictionary) -> void:
	if not _can_choose(ch):
		return
	_pending = ch
	var cost := ""
	if ch.has("gold_cost"):
		cost = "  ·  %d Gold" % int(ch.gold_cost)
	elif ch.has("hp_cost"):
		cost = "  ·  −%d HP" % int(ch.hp_cost)
		if int(ch.hp_cost) >= RunState.hp:
			cost += " (fatal)"
	_picker.open(DECK_ACTIONS[ch.action], _required(ch.action), cost)

func _commit_cards(indices: Array) -> void:
	var ch := _pending
	_pending = {}
	if ch.is_empty() or not _choices_box.visible or not _can_choose(ch) or indices.size() != _required(ch.action):
		return
	var verb: String = DECK_ACTIONS[ch.action]
	var changes := []
	for i in indices:
		if i < 0 or i >= RunState.deck.size() or indices.count(i) != 1:
			return
		var card: Dictionary = RunState.deck[i]
		if i >= _picker._cards.size() or not is_same(card, _picker._cards[i]) or not _picker.eligible(card):
			return
		changes.append([card.duplicate(true), {}])

	# Only a confirmed selection may spend resources or advance the run RNG.
	var pool := []
	if verb == "Transform":
		pool = GameData.get_reward_card_pool(RunState.hero_id)
		pool.erase(changes[0][0].id)
		if pool.is_empty():
			return
	if ch.has("gold_cost") and not RunState.spend_gold(int(ch.gold_cost)):
		return
	_choices_box.hide()
	var damage := int(ch.get("hp_cost", 0))
	if damage > 0:
		RunState.take_damage(damage)
		if RunState.hp == 0:
			_body_label.text = "Your wounds are fatal."
			run_lost.emit()
			return

	var index: int = indices[0]
	var before := GameData.get_card_display_name(changes[0][0])
	match verb:
		"Transform":
			var replacement := GameData.make_card_instance(pool[RunState.rng.randi() % pool.size()])
			RunState.replace_card_in_deck(index, replacement)
			changes[0][1] = replacement
			_deck_result = ch.get("result", "The incense swirls violet. %s becomes %s!") % [before, GameData.get_card_display_name(replacement)]
		"Remove":
			RunState.remove_card_from_deck(index)
			_deck_result = "The mirror shatters, taking %s with it." % before if damage else ch.get("result", "The mystic burns %s into violet ash.") % before
		"Duplicate":
			RunState.add_card_to_deck(changes[0][0], false)
			changes[0][1] = RunState.deck.back()
			_deck_result = ch.get("result", "The mirror gives you a second copy of %s.") % before
		"Upgrade":
			var names := PackedStringArray()
			for slot in indices.size():
				var i: int = indices[slot]
				RunState.upgrade_card_in_deck(i)
				names.append(GameData.get_card_display_name(RunState.deck[i]))
			_deck_result = "Upgraded " + " and ".join(names) + "."
	if damage:
		_deck_result += "  (−%d HP)" % damage
	if ch.has("gold_cost"):
		_deck_result += "  (−%d Gold)" % int(ch.gold_cost)
	if verb == "Upgrade" or DisplayServer.get_name() == "headless":
		_body_label.text = _deck_result
		_leave_btn.show()
	else:
		_reveal.play(verb, changes)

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
