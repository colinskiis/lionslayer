class_name BlessingScreen
extends Control

const Gifts = preload("res://scripts/core/GuardianGifts.gd")
var offers := []
var draft_ids := []
var draft_plus := false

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
	veil.color = Color(0.05, 0.03, 0.07, 0.34)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var shade := UITheme.wash(Color(0.035,0.016,0.022,0.94), false, true)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_top = 96
	hbox.offset_bottom = -28
	hbox.offset_left = 48
	hbox.offset_right = -40
	hbox.add_theme_constant_override("separation", 28)
	add_child(hbox)

	# Left column: The blessing giver and relics
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 14)
	hbox.add_child(left_col)

	_hdr_label = Label.new()
	_hdr_label.add_theme_font_size_override("font_size", 32)
	_hdr_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_hdr_label.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02))
	_hdr_label.add_theme_constant_override("outline_size", 6)
	left_col.add_child(_hdr_label)

	_sub_label = Label.new()
	_sub_label.add_theme_font_size_override("font_size", 14)
	_sub_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	left_col.add_child(_sub_label)

	var speech_panel := PanelContainer.new()
	speech_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	left_col.add_child(speech_panel)

	_dialogue_label = Label.new()
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.add_theme_font_size_override("font_size", 16)
	_dialogue_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	speech_panel.add_child(_dialogue_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 4)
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

	# Right column: Blessing giver
	var right_center := CenterContainer.new()
	right_center.custom_minimum_size = Vector2(444, 442)
	hbox.add_child(right_center)

	var rig_wrap := Control.new()
	rig_wrap.custom_minimum_size = Vector2(436, 436)
	right_center.add_child(rig_wrap)

	var shadow := UITheme.wash(Color(0.02, 0.01, 0.02, 0.76))
	shadow.size = Vector2(410, 46)
	shadow.position = Vector2(13, 388)
	rig_wrap.add_child(shadow)
	var aura := UITheme.wash(Color(0.97,0.61,0.27,0.22))
	aura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rig_wrap.add_child(aura)
	var glow := aura.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	glow.tween_property(aura, "modulate:a", 0.42, 2.6)
	glow.tween_property(aura, "modulate:a", 1.0, 2.6)

	_npc_rig = FighterRig.new()
	_npc_rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rig_wrap.add_child(_npc_rig)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func resume_info() -> Dictionary:
	if _continue_btn.visible:
		return {"screen":"map"}
	return {"screen":"blessing", "guide":guide_index, "offers":offers, "draft":draft_ids, "plus":draft_plus}

# Name, portrait, greeting. Each row belongs to one act.
const GUIDES := [
	[["Kazi, the Ancient Tusker", "npc_ancient_tusker", "Welcome, %s. The Sun-Mane Warden guards the far end of the plains. Choose a relic to carry on your journey."]],
	[
		["Safi, Lantern Keeper", "giver_fox", "Walk close, %s. My lantern shows the safe path, but it takes a steady paw to stay on it."],
		["Baro, Voice of the Cliffs", "giver_ibex", "I heard your footsteps echo in the canyon, %s. Take a gift before the shadows hear them too."],
		["Nuru, Star Reader", "giver_owl", "Three stars fell into my nest last night, %s. One of them shines for you."],
	],
	[
		["Moyo, the Wellspring", "giver_hippo", "Drink deep, %s. The river remembers every traveler who has ever crossed it."],
		["Luma, Keeper of Reeds", "giver_heron", "Stand still a moment, %s. See what the current has brought to your feet."],
		["Tamu, Lotus Elder", "giver_tortoise", "I planted these flowers a hundred rains ago, %s. Today they open for you."],
	],
	[
		["Kito, Keeper of Coals", "giver_pangolin", "Cup your hands, %s. Even a single coal can keep the cold away on the climb."],
		["Asha, the Dawn Herald", "giver_sunbird", "I flew above the smoke to bring you a little daylight, %s. Carry it to the gate."],
		["Roko, Mountain Smith", "giver_ram", "I forged these in the heart of the mountain, %s. Choose the one that feels right in your hand."],
	],
	[
		["Eli, the Sky Wanderer", "giver_stag", "Every light in my antlers is a promise kept, %s. Take one to guide your final steps."],
		["Zuri, Weaver of Fate", "giver_peacock", "I see three paths in my feathers, %s. Only you can choose how your story ends."],
		["Nala, the Far Seer", "giver_giraffe", "From here I can see the throne, %s. Take one last gift before you enter."],
	],
]
var guide_index := 0

static func guardian_for(act_idx: int, index := 0) -> Dictionary:
	var act: Dictionary = GameData.ACTS[act_idx]
	var guide: Array = GUIDES[act_idx][index]
	return {
		"giver": guide[0].get_slice(",", 0),
		"name": guide[0].to_upper(), "sub": act.name + "  •  Full HP  •  Choose one relic",
		"bg": act.bg, "sprite": GameData.ART_HERO + guide[1] + ".png", "color": act.accent,
		"btn": "Enter " + act.name.split(": ")[1] + "  →",
		"dialogue": "“" + guide[2] % GameData.HEROES[RunState.hero_id].name + "”",
	}

func open_blessing(saved: Dictionary = {}) -> void:
	draft_ids = saved.get("draft", [])
	draft_plus = saved.get("plus", false)
	_keyword_tooltip.hide_tooltip()
	_card_pick_box.visible = false
	_continue_btn.visible = false
	_choices_box.visible = true

	# Ensure full HP at the start of every act!
	if draft_ids.is_empty() and RunState.hp < RunState.max_hp:
		RunState.hp = RunState.max_hp
		RunState.state_changed.emit()

	guide_index = int(saved.get("guide", -1))
	if guide_index < 0 or guide_index >= GUIDES[RunState.act_index].size():
		guide_index = 0 if RunState.act_index == 0 else RunState.rng.randi_range(0, 2)
	var g := guardian_for(RunState.act_index, guide_index)
	_bg_rect.texture = UITheme.load_tex(str(g["bg"]))
	_hdr_label.text = str(g["name"])
	_hdr_label.add_theme_color_override("font_color", g["color"])
	_sub_label.text = str(g["sub"])
	_continue_btn.text = str(g["btn"])

	var npc_tex := UITheme.load_tex(str(g["sprite"]))
	_npc_rig.setup(npc_tex, 436.0, 426.0, false)
	_npc_rig.play_roar()

	_dialogue_label.text = str(g["dialogue"])

	for c in _choices_box.get_children():
		c.queue_free()

	offers = saved.get("offers", [])
	if not draft_ids.is_empty():
		_choices_box.hide()
		_show_rare_card_picker()
		return
	# Before personal pools, saved choices could belong to another visitor.
	if offers.is_empty() or offers.any(func(opt): return opt.has("relic") and not RunState.can_offer_relic(opt.relic, "blessing", g.giver)):
		offers = Gifts.roll(g.giver)
	for opt in offers:
		if opt.has("relic"):
			Compendium.mark_relic(opt.relic)
		var accent := UITheme.COL_GOLD if opt.has("relic") else UITheme.COL_EMERALD
		if opt.has("curse") or opt.has("hurt") or opt.has("price"):
			accent = Color(0.95, 0.50, 0.32)
		_add_choice_btn(opt, accent)

func _add_choice_btn(opt: Dictionary, accent: Color) -> void:
	var btn := Button.new()
	btn.accessibility_name = opt.label
	btn.custom_minimum_size = Vector2(460, 88)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(btn, accent)
	var divider := UITheme.wash(Color(UITheme.COL_GOLD, 0.54), false, true)
	divider.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	divider.offset_bottom = 1
	btn.add_child(divider)
	var row := HBoxContainer.new()
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -10
	row.add_theme_constant_override("separation", 18)
	btn.add_child(row)
	var icon := UITheme.make_icon(opt.icon_cat, opt.icon_id, 62)
	row.add_child(icon)
	UITheme.illuminate(btn, icon)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(lines)
	lines.add_child(UITheme.inscription(opt.name, 19, UITheme.COL_GOLD.lightened(0.18)))
	var detail := UITheme.inscription(str(opt.label).trim_prefix(str(opt.name) + "  ·  "), 15, UITheme.COL_TEXT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for cost in ["Gain Injury", "Lose %d HP" % opt.get("hurt", 0), "Pay %d Gold" % opt.get("price", 0)]:
		if detail.text.contains(cost):
			detail.text = detail.text.replace("  ·  " + cost, "")
			lines.add_child(UITheme.inscription(cost, 14, Color("ff9985")))
	lines.add_child(detail)
	var chosen: Dictionary = opt
	btn.pressed.connect(func(): _apply_blessing(chosen))
	_choices_box.add_child(btn)

func _apply_blessing(opt: Dictionary) -> void:
	if not _choices_box.visible:
		return
	AudioManager.play("buff")
	_npc_rig.play_roar()
	_choices_box.visible = false
	var details := PackedStringArray()
	if opt.has("price"): RunState.spend_gold(int(opt.price))
	if opt.has("hurt"): RunState.take_damage(int(opt.hurt))
	if opt.has("curse"): RunState.add_card_to_deck(GameData.make_card_instance("injury"))
	if opt.has("relic"): RunState.add_relic(opt.relic)
	if opt.has("cleanse"):
		var idx := RunState.deck.find_custom(func(c): return c.type == "curse")
		if idx >= 0: RunState.remove_card_from_deck(idx)
	for i in int(opt.get("remove", 0)):
		details.append("Removed " + _remove_one_starter())
	if opt.has("transform"): details.append(_transform_one_starter())
	for i in int(opt.get("upgrade", 0)):
		details.append("Upgraded " + _upgrade_random_card())
	if opt.has("life"):
		RunState.gain_max_hp(int(opt.life))
	if opt.has("gold"): RunState.add_gold(int(opt.gold))
	for i in int(opt.get("potions", 0)):
		var pid := RunState.get_random_potion()
		RunState.add_potion(pid)
		details.append(GameData.POTIONS[pid].name)
	if opt.has("draft"):
		var pool := GameData.get_reward_card_pool(RunState.hero_id, opt.draft)
		draft_plus = opt.has("plus")
		if draft_plus:
			pool = pool.filter(func(cid): return GameData.CARDS[cid].has("upgrade"))
		for i in mini(3, pool.size()):
			draft_ids.append(pool.pop_at(RunState.rng.randi_range(0, pool.size() - 1)))
		_show_rare_card_picker()
		return
	_dialogue_label.text = opt.label + ("\n" + " · ".join(details) if not details.is_empty() else "")
	_continue_btn.visible = true

func _show_rare_card_picker() -> void:
	_dialogue_label.text = "Choose one technique to carry with you."
	_card_pick_box.visible = true
	for c in _card_pick_row.get_children():
		c.queue_free()
	var choices := []
	for cid in draft_ids:
		choices.append(GameData.make_card_instance(cid, draft_plus))
	for card: Dictionary in choices:
		Compendium.mark_card(str(card.get("id", "")))
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.set_card_width(208)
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
				_keyword_tooltip.show_for_card(w.card_data, _card_pick_row.get_global_rect(), get_viewport_rect().size, 1)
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
