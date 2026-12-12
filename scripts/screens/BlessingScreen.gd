class_name BlessingScreen
extends Control

# Floor 1 Neow-style Ancient Spirit Blessing screen at the start of every new run.
# Kazi, The Ancient Tusker offers 3 blessings:
#   1. Solid Boon (no drawback)
#   2. Deck / Relic Utility (no drawback)
#   3. High-Power Blessing with a real Drawback (risk/reward!)

signal finished

var _bg_rect: TextureRect
var _hdr_label: Label
var _sub_label: Label
var _dialogue_label: Label
var _choices_box: VBoxContainer
var _card_pick_box: VBoxContainer
var _card_pick_row: HBoxContainer
var _continue_btn: Button
var _npc_rig: FighterRig
var _keyword_tooltip: KeywordTooltip

const BOON_POOL := [
	{"id": "max_hp", "label": "Blessing of Vitality: Gain +10 Max HP", "icon_cat": "ui", "icon_id": "heart", "tip": "Permanently gain +10 Max HP and heal 10 HP."},
	{"id": "gold_100", "label": "Savanna Tribute: Gain 100 Gold", "icon_cat": "ui", "icon_id": "gold", "tip": "Start your ascent with +100 extra Gold for Shops & Events."},
	{"id": "two_potions", "label": "Alchemist's Gift: Gain 2 Random Potions", "icon_cat": "potions", "icon_id": "healing_brew", "tip": "Fill up to 2 empty potion slots with random Potions."},
	{"id": "rare_card", "label": "Ancient Technique: Choose 1 of 3 Rare Cards", "icon_cat": "ui", "icon_id": "deck", "tip": "Pick 1 Rare card for your hero to add to your starting deck."},
]

const UTILITY_POOL := [
	{"id": "common_relic", "label": "Ancestral Keepsake: Gain a Random Common Relic", "icon_cat": "relics", "icon_id": "acacia_bark", "tip": "Start your run with an extra Common Relic."},
	{"id": "upgrade_one", "label": "Sharpened Instinct: Upgrade a Random Card", "icon_cat": "ui", "icon_id": "smith", "tip": "Upgrades 1 random starter card in your deck to its + version."},
	{"id": "remove_starter", "label": "Shed the Past: Remove a Starter Card", "icon_cat": "map", "icon_id": "rest", "tip": "Permanently removes 1 basic starter card so your deck is leaner."},
	{"id": "transform_starter", "label": "Spirit Shift: Transform a Starter Card", "icon_cat": "map", "icon_id": "event", "tip": "Transforms 1 basic starter card into a random class card."},
]

const RISK_POOL := [
	{"id": "hp_for_rare_relic", "label": "Blood Pact: Lose 15 HP — Gain a Random Rare Relic", "icon_cat": "relics", "icon_id": "golden_mane", "tip": "Take 15 damage right now in exchange for a powerful Rare Relic."},
	{"id": "curse_for_boss_relic", "label": "Weight of the Crown: Gain an Injury Curse — Gain a Boss Relic!", "icon_cat": "relics", "icon_id": "sunstone_amulet", "tip": "Adds an unplayable Injury Curse to your deck, but grants a run-defining Boss Relic for this run!"},
	{"id": "gold_for_rare_relic_card", "label": "Vow of Poverty: Lose All Gold — Gain a Rare Relic & 1 Rare Card", "icon_cat": "relics", "icon_id": "war_drum", "tip": "Surrender all starting Gold to claim both a Rare Relic and a Rare Card."},
	{"id": "hurt_for_250_gold", "label": "Trial of Thorns: Lose 12 HP — Gain 250 Gold", "icon_cat": "ui", "icon_id": "gold", "tip": "Take 12 damage to start your run with a massive 250 Gold fortune."},
	{"id": "maxhp_for_two_upgrades", "label": "Hollow Forge: Lose 10 Max HP — Upgrade 2 Random Cards", "icon_cat": "ui", "icon_id": "smith", "tip": "Permanently lose 10 Max HP to upgrade 2 cards in your starting deck."},
]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.texture = UITheme.load_tex(GameData.ART_BG + "act1_savanna.png")
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.05, 0.03, 0.05, 0.56)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_top = 96
	hbox.offset_bottom = -28
	hbox.offset_left = 48
	hbox.offset_right = -40
	hbox.add_theme_constant_override("separation", 28)
	add_child(hbox)

	# Left column: Kazi's dialogue + 3 Blessing choices
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 14)
	hbox.add_child(left_col)

	_hdr_label = Label.new()
	_hdr_label.text = "KAZI, THE ANCIENT TUSKER"
	_hdr_label.add_theme_font_size_override("font_size", 32)
	_hdr_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_hdr_label.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02))
	_hdr_label.add_theme_constant_override("outline_size", 6)
	left_col.add_child(_hdr_label)

	_sub_label = Label.new()
	_sub_label.text = "Act I  •  Ancient Savanna Shrine"
	_sub_label.add_theme_font_size_override("font_size", 14)
	_sub_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	left_col.add_child(_sub_label)

	var speech_panel := PanelContainer.new()
	speech_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.11, 0.08, 0.09, 0.88), UITheme.COL_GOLD_DIM, 12, 2))
	left_col.add_child(speech_panel)

	_dialogue_label = Label.new()
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.add_theme_font_size_override("font_size", 16)
	_dialogue_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	speech_panel.add_child(_dialogue_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 10)
	left_col.add_child(_choices_box)

	# Optional Rare Card picker (when player selects Ancient Technique)
	_card_pick_box = VBoxContainer.new()
	_card_pick_box.visible = false
	_card_pick_box.add_theme_constant_override("separation", 10)
	left_col.add_child(_card_pick_box)

	var pick_lbl := Label.new()
	pick_lbl.text = "Choose 1 Rare Card to add to your Deck:"
	pick_lbl.add_theme_font_size_override("font_size", 15)
	pick_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_card_pick_box.add_child(pick_lbl)

	_card_pick_row = HBoxContainer.new()
	_card_pick_row.add_theme_constant_override("separation", 14)
	_card_pick_box.add_child(_card_pick_row)

	var cont_wrap := HBoxContainer.new()
	left_col.add_child(cont_wrap)

	_continue_btn = Button.new()
	_continue_btn.text = "Ascend the Savanna  →"
	_continue_btn.custom_minimum_size = Vector2(260, 48)
	_continue_btn.add_theme_font_size_override("font_size", 18)
	_continue_btn.visible = false
	UITheme.style_button(_continue_btn, UITheme.COL_EMERALD, Color(0.12, 0.28, 0.16, 0.96))
	_continue_btn.pressed.connect(func():
		AudioManager.play("click")
		_keyword_tooltip.hide_tooltip()
		finished.emit()
	)
	cont_wrap.add_child(_continue_btn)

	# Right column: Majestic breathing Kazi, The Ancient Tusker
	var right_center := CenterContainer.new()
	right_center.custom_minimum_size = Vector2(400, 420)
	hbox.add_child(right_center)

	var rig_wrap := Control.new()
	rig_wrap.custom_minimum_size = Vector2(360, 360)
	right_center.add_child(rig_wrap)

	var shadow := Panel.new()
	shadow.size = Vector2(270, 28)
	shadow.position = Vector2(45, 332)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh_sb := StyleBoxFlat.new()
	sh_sb.bg_color = Color(0.02, 0.01, 0.02, 0.52)
	sh_sb.set_corner_radius_all(16)
	shadow.add_theme_stylebox_override("panel", sh_sb)
	rig_wrap.add_child(shadow)

	_npc_rig = FighterRig.new()
	_npc_rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rig_wrap.add_child(_npc_rig)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func open_blessing() -> void:
	_keyword_tooltip.hide_tooltip()
	_card_pick_box.visible = false
	_continue_btn.visible = false
	_choices_box.visible = true

	# Ensure full HP at the start of every act!
	if RunState.hp < RunState.max_hp:
		RunState.hp = RunState.max_hp
		RunState.state_changed.emit()

	var h: Dictionary = GameData.HEROES[RunState.hero_id]
	var act_idx := RunState.act_index
	var guardians := [
		{
			"name": "KAZI, THE ANCIENT TUSKER",
			"sub": "Act I  •  Ancient Savanna Shrine  •  Full HP",
			"bg": GameData.ART_BG + "act1_savanna.png",
			"sprite": "res://assets/art/heroes/npc_ancient_tusker.png",
			"color": UITheme.COL_GOLD,
			"btn": "Ascend the Savanna  →",
			"dialogue": "\"Welcome, %s. The Lion Emperor's tyranny casts a long shadow over the plains. Choose one gift before you begin your hunt.\"" % h["name"],
		},
		{
			"name": "ZAHARA, THE CANYON ORACLE",
			"sub": "Act II  •  Twilight Canyon Sanctuary  •  HP Restored to Full!",
			"bg": GameData.ART_BG + "act2_canyon.png",
			"sprite": "res://assets/art/heroes/npc_canyon_oracle.png",
			"color": Color(0.86, 0.62, 1.0),
			"btn": "Enter the Twilight Canyon  →",
			"dialogue": "\"Well fought, %s. My twilight lantern has mended your wounds to full strength. Accept one gift before the shadow cats close in.\"" % h["name"],
		},
		{
			"name": "NIA, KEEPER OF THE MARSH",
			"sub": "Act III  •  Moonlit Mangroves  •  HP restored",
			"bg": GameData.ACTS[2].bg,
			"sprite": GameData.ART_HERO + "npc_shoebill.png",
			"color": GameData.ACTS[2].accent,
			"btn": "Cross the Mangroves  →",
			"dialogue": "“Watch the water, %s. Even the Jade Queen cannot hide her ripples. Take a gift before you cross.”" % h.name,
		},
		{
			"name": "TANO, THE EMBER HERD",
			"sub": "Act IV  •  The Ashen Stair  •  HP restored",
			"bg": GameData.ACTS[3].bg,
			"sprite": GameData.ART_HERO + "npc_buffalo.png",
			"color": GameData.ACTS[3].accent,
			"btn": "Climb the Ashen Stair  →",
			"dialogue": "“The Ash Marshal guards the last gate, %s. Choose a gift to carry up the mountain.”" % h.name,
		},
		{
			"name": "MBEKI, THE BLOODMOON RHINO",
			"sub": "Act V  •  Gates of Pride Citadel  •  HP Restored to Full!",
			"bg": GameData.ART_BG + "act3_citadel.png",
			"sprite": "res://assets/art/heroes/npc_citadel_rhino.png",
			"color": Color(1.0, 0.46, 0.34),
			"btn": "Storm the Pride Citadel  →",
			"dialogue": "\"You stand at the Emperor's gates, %s. Your vigor is restored to full. Claim one final ancestral blessing and dethrone the Lion Emperor!\"" % h["name"],
		},
	]
	var g: Dictionary = guardians[act_idx]
	_bg_rect.texture = UITheme.load_tex(str(g["bg"]))
	_hdr_label.text = str(g["name"])
	_hdr_label.add_theme_color_override("font_color", g["color"])
	_sub_label.text = str(g["sub"])
	_continue_btn.text = str(g["btn"])

	var npc_tex := UITheme.load_tex(str(g["sprite"]))
	if npc_tex == null:
		npc_tex = UITheme.load_tex("res://assets/art/heroes/npc_ancient_tusker.png")
	_npc_rig.setup(npc_tex, 360.0, 350.0, false)
	_npc_rig.play_roar()

	_dialogue_label.text = str(g["dialogue"])

	for c in _choices_box.get_children():
		c.queue_free()

	var opt1: Dictionary = BOON_POOL[RunState.rng.randi() % BOON_POOL.size()]
	var opt2: Dictionary = UTILITY_POOL[RunState.rng.randi() % UTILITY_POOL.size()]
	var opt3: Dictionary = RISK_POOL[RunState.rng.randi() % RISK_POOL.size()]

	_add_choice_btn(opt1, UITheme.COL_EMERALD)
	_add_choice_btn(opt2, UITheme.COL_GOLD)
	_add_choice_btn(opt3, Color(0.95, 0.36, 0.28))
	var gifts := GameData.RELICS.values().filter(func(r):
		return r.get("guardian", -1) == act_idx and not RunState.has_relic(r.id))
	if not gifts.is_empty():
		var gift: Dictionary = gifts[RunState.rng.randi() % gifts.size()]
		_add_choice_btn({"id":"guardian_relic", "label":gift.name + "  ·  " + gift.desc,
			"icon_cat":"relics", "icon_id":gift.id, "tip":"Guardian relic  ·  " + gift.desc}, gift.color)

func _add_choice_btn(opt: Dictionary, accent: Color) -> void:
	var btn := Button.new()
	btn.text = opt["label"]
	btn.tooltip_text = opt["tip"]
	if opt.id == "curse_for_boss_relic" and RunState.energy_capped():
		btn.text = "Weight of the Crown · Take an Injury Curse for a relic"
		btn.tooltip_text = "At the energy cap, other unowned relics can replace boss relics."
	if RunState.hero_id == "anteater" and opt.id in ["remove_starter", "gold_for_rare_relic_card"]:
		btn.text += "  (%s6 Max HP)" % ("−" if opt.id == "remove_starter" else "+")
	btn.custom_minimum_size = Vector2(460, 50)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 14)
	UITheme.set_btn_icon(btn, opt["icon_cat"], opt["icon_id"], 24)
	UITheme.style_button(btn, accent, accent.darkened(0.76))
	var chosen: Dictionary = opt
	btn.pressed.connect(func(): _apply_blessing(chosen))
	_choices_box.add_child(btn)

func _apply_blessing(opt: Dictionary) -> void:
	AudioManager.play("buff")
	_npc_rig.play_roar()
	_choices_box.visible = false
	var bid: String = opt["id"]
	match bid:
		"guardian_relic":
			var relic: Dictionary = GameData.RELICS[opt.icon_id]
			RunState.add_relic(relic.id)
			_dialogue_label.text = "Received %s. %s" % [relic.name, relic.desc]
			_continue_btn.visible = true
		"max_hp":
			RunState.max_hp += 10
			RunState.heal(10)
			AudioManager.play("heal")
			_dialogue_label.text = "\"May your heart beat strong against the pride.\" (+10 Max HP, healed 10 HP)"
			_continue_btn.visible = true
		"gold_100":
			RunState.add_gold(100)
			AudioManager.play("gold")
			_dialogue_label.text = "\"Spend this tribute wisely at the savanna merchants.\" (+100 Gold)"
			_continue_btn.visible = true
		"two_potions":
			var names: Array[String] = []
			for _i in range(2):
				var pid := RunState.get_random_potion()
				if RunState.add_potion(pid):
					names.append(GameData.POTIONS[pid]["name"])
			AudioManager.play("potion")
			_dialogue_label.text = "\"Drink these brews when the lions close in.\" (Gained: %s)" % (", ".join(names) if not names.is_empty() else "Potion belt full")
			_continue_btn.visible = true
		"rare_card":
			_dialogue_label.text = "\"Study these ancient savanna techniques and choose one.\""
			_show_rare_card_picker()
		"common_relic":
			var rid := RunState.get_random_unowned_relic(["common"])
			RunState.add_relic(rid)
			var r: Dictionary = GameData.RELICS[rid]
			_dialogue_label.text = "\"Carry this relic with honor.\" (Gained %s — %s)" % [r["name"], r["desc"]]
			_continue_btn.visible = true
		"upgrade_one":
			var cname := _upgrade_random_card()
			AudioManager.play("smith")
			_dialogue_label.text = "\"Your strikes now carry ancient weight.\" (Upgraded %s)" % cname
			_continue_btn.visible = true
		"remove_starter":
			var rm_name := _remove_one_starter()
			_dialogue_label.text = "\"Cast aside what slows you down.\" (Removed %s from your deck)" % rm_name
			_continue_btn.visible = true
		"transform_starter":
			var res := _transform_one_starter()
			_dialogue_label.text = "\"Change is the law of the wild.\" (%s)" % res
			_continue_btn.visible = true
		"hp_for_rare_relic":
			RunState.take_damage(15)
			var rid := RunState.get_random_unowned_relic(["rare"])
			RunState.add_relic(rid)
			var r: Dictionary = GameData.RELICS[rid]
			_dialogue_label.text = "\"A steep price, repaid in ancient power.\" (-15 HP, gained %s — %s)" % [r["name"], r["desc"]]
			_continue_btn.visible = true
		"curse_for_boss_relic":
			RunState.add_card_to_deck(GameData.make_card_instance("injury", false))
			var boss_list := RunState.get_random_boss_relics(1)
			var rid: String = boss_list[0] if not boss_list.is_empty() else "sunstone_amulet"
			RunState.add_relic(rid)
			var r: Dictionary = GameData.RELICS[rid]
			_dialogue_label.text = "\"Heavy is the relic that challenges an Emperor.\" (Added Injury Curse, gained %s — %s)" % [r["name"], r["desc"]]
			_continue_btn.visible = true
		"gold_for_rare_relic_card":
			RunState.gold = 0
			RunState.state_changed.emit()
			var rid := RunState.get_random_unowned_relic(["rare"])
			RunState.add_relic(rid)
			var r: Dictionary = GameData.RELICS[rid]
			var rpool := GameData.get_reward_card_pool(RunState.hero_id, "rare")
			var cid: String = rpool[RunState.rng.randi() % rpool.size()]
			var card := GameData.make_card_instance(cid, false)
			RunState.add_card_to_deck(card)
			_dialogue_label.text = "\"Gold means nothing to the dead. Power endures.\" (Lost all Gold; gained %s & %s)" % [r["name"], card["name"]]
			_continue_btn.visible = true
		"hurt_for_250_gold":
			RunState.take_damage(12)
			RunState.add_gold(250)
			AudioManager.play("gold")
			_dialogue_label.text = "\"Endure the thorns, claim the hoard.\" (-12 HP, +250 Gold)"
			_continue_btn.visible = true
		"maxhp_for_two_upgrades":
			RunState.max_hp = maxi(20, RunState.max_hp - 10)
			RunState.hp = mini(RunState.hp, RunState.max_hp)
			RunState.state_changed.emit()
			var u1 := _upgrade_random_card()
			var u2 := _upgrade_random_card()
			AudioManager.play("smith")
			_dialogue_label.text = "\"A leaner frame, sharper fangs.\" (-10 Max HP; upgraded %s%s)" % [u1, (", " + u2) if u2 != "" else ""]
			_continue_btn.visible = true

func _show_rare_card_picker() -> void:
	_card_pick_box.visible = true
	for c in _card_pick_row.get_children():
		c.queue_free()
	var choices := RunState.get_reward_cards(3, true)
	for card in choices:
		Compendium.mark_card(str(card.get("id", "")))
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.card_clicked.connect(func(_w):
			RunState.add_card_to_deck(card)
			AudioManager.play("card_play")
			_keyword_tooltip.hide_tooltip()
			_card_pick_box.visible = false
			_dialogue_label.text = "\"Wield %s well against the Lion Emperor.\"" % GameData.get_card_display_name(card)
			_continue_btn.visible = true
		)
		cw.card_hovered.connect(func(w, hov):
			if hov:
				_keyword_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size, 1)
			else:
				_keyword_tooltip.hide_tooltip()
		)
		_card_pick_row.add_child(cw)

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

func _remove_one_starter() -> String:
	for i in range(RunState.deck.size()):
		if RunState.deck[i]["rarity"] == "starter":
			var nm := GameData.get_card_display_name(RunState.deck[i])
			RunState.remove_card_from_deck(i)
			return nm
	return ""

func _transform_one_starter() -> String:
	for i in range(RunState.deck.size()):
		if RunState.deck[i]["rarity"] == "starter":
			var old_nm := GameData.get_card_display_name(RunState.deck[i])
			var pool := GameData.get_reward_card_pool(RunState.hero_id, "")
			var new_id: String = pool[RunState.rng.randi() % pool.size()]
			var nc := GameData.make_card_instance(new_id, false)
			RunState.replace_card_in_deck(i, nc)
			return "%s transformed into %s" % [old_nm, nc["name"]]
	return "No starter card to transform"
