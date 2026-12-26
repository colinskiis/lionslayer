class_name BlessingScreen
extends Control

const Gifts = preload("res://scripts/core/GuardianGifts.gd")
const OFFER_WIDTH := 720
const PREVIEW_WIDTH := 210
const GUARDIAN_SIZE := Vector2(680, 564)

var offers := []
var draft_ids := []
var draft_plus := false
var picker := preload("res://scripts/ui/BlessingPicker.gd").new()
var preview := preload("res://scripts/ui/BlessingPreview.gd").new()
var _pending := {}
var _pick_label: Label
var _back: Button

signal finished

var _bg_rect: TextureRect
var _hdr_label: Label
var _title_label: Label
var _hover_card := CardWidget.new()
var _dialogue_label: Label
var _choices_box: VBoxContainer
var _card_pick_box: VBoxContainer
var _card_pick_row: HBoxContainer
var completed := false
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
	veil.color = Color(0.05, 0.03, 0.07, 0.16)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	# Keep the guardian above the choices as the window grows taller.
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 86
	stage.offset_bottom = -70
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var aura := UITheme.wash(Color(0.97, 0.61, 0.27, 0.42))
	aura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(aura)
	var glow := aura.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	glow.tween_property(aura, "modulate:a", 0.42, 2.6)
	glow.tween_property(aura, "modulate:a", 1.0, 2.6)

	_npc_rig = FighterRig.new()
	_npc_rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_npc_rig.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_npc_rig.pivot_offset = Vector2(GUARDIAN_SIZE.x / 2, 0)
	_npc_rig.offset_left = -GUARDIAN_SIZE.x / 2
	_npc_rig.offset_right = GUARDIAN_SIZE.x / 2
	stage.add_child(_npc_rig)
	var fit_guardian := func():
		_npc_rig.scale = Vector2.ONE * minf(stage.size.y / GUARDIAN_SIZE.y, stage.size.x / GUARDIAN_SIZE.x)
	stage.resized.connect(fit_guardian)
	fit_guardian.call()

	var shade := UITheme.wash(Color(0.035, 0.016, 0.022, 0.92), false)
	shade.flip_v = true
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_top = 0.45
	add_child(shade)

	var signature := VBoxContainer.new()
	signature.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	signature.grow_vertical = Control.GROW_DIRECTION_BEGIN
	signature.offset_left = 32
	signature.offset_right = 264
	signature.offset_bottom = -28
	signature.add_theme_constant_override("separation", -5)
	add_child(signature)
	_hdr_label = UITheme.inscription("", 38, UITheme.COL_GOLD)
	signature.add_child(_hdr_label)
	_title_label = UITheme.inscription("", 16, UITheme.COL_TEXT)
	signature.add_child(_title_label)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.offset_left = -OFFER_WIDTH / 2
	column.offset_right = OFFER_WIDTH / 2
	column.offset_bottom = -24
	column.add_theme_constant_override("separation", 14)
	add_child(column)

	var speech_panel := PanelContainer.new()
	speech_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	speech_panel.custom_minimum_size.x = 576
	var speech := UITheme.make_panel_style(Color("2a1815f7"), UITheme.COL_GOLD, 16)
	speech.content_margin_left = 20
	speech.content_margin_right = 20
	speech_panel.add_theme_stylebox_override("panel", speech)
	column.add_child(speech_panel)
	_dialogue_label = UITheme.inscription("", 16, UITheme.COL_TEXT)
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech_panel.add_child(_dialogue_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	column.add_child(_choices_box)

	_hover_card.hover_lift = false
	_hover_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_hover_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hover_card.hide()
	add_child(_hover_card)
	_choices_box.visibility_changed.connect(_hover_card.hide)

	# Optional Rare Card picker (when player selects Ancient Technique)
	_card_pick_box = VBoxContainer.new()
	_card_pick_box.visible = false
	_card_pick_box.add_theme_constant_override("separation", 10)
	column.add_child(_card_pick_box)

	_pick_label = Label.new()
	_pick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pick_label.add_theme_constant_override("outline_size", 4)
	_pick_label.add_theme_font_size_override("font_size", 15)
	_pick_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_card_pick_box.add_child(_pick_label)

	_card_pick_row = HBoxContainer.new()
	_card_pick_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_pick_row.add_theme_constant_override("separation", 14)
	_card_pick_box.add_child(_card_pick_row)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)
	add_child(picker)
	picker.confirmed.connect(_edit_selected)
	add_child(preview)
	preview.accepted.connect(func():
		if completed or not _pending.has("card"): return
		RunState.add_relic(_pending.relic)
		_complete()
	)
	_back = Button.new()
	_back.text = "← Blessings"
	UITheme.style_button(_back)
	_back.pressed.connect(close_picker)
	_card_pick_box.add_child(_back)

func close_picker() -> bool:
	if picker.visible or preview.visible or (_card_pick_box.visible and _back.visible):
		picker.hide()
		preview.hide()
		_card_pick_box.hide()
		_choices_box.show()
		_keyword_tooltip.hide_tooltip()
		_dialogue_label.text = guardian_for(RunState.act_index,guide_index).dialogue
		return true
	return false

func _complete() -> void:
	if completed: return
	_choices_box.hide()
	_card_pick_box.hide()
	_keyword_tooltip.hide_tooltip()
	completed = true
	_pending = {}
	AudioManager.play("buff")
	finished.emit()

func _edit_selected(indices: Array) -> void:
	if _pending.is_empty() or not _choices_box.visible: return
	var opt := _pending
	if opt.has("rare_ids"):
		var choices: Array = opt.rare_ids.filter(func(id): return id != RunState.deck[indices[0]].id)
		_show_options("Choose a replacement",choices.slice(0,3),func(id):
			Gifts.Edits.apply(opt, indices, id)
			_complete(), opt.id == "rebirth")
	else:
		Gifts.Edits.apply(opt, indices)
		_complete()

func _clear_row() -> void:
	for child in _card_pick_row.get_children():
		_card_pick_row.remove_child(child)
		child.queue_free()

func _show_options(title: String, options: Array, choose: Callable, plus := false) -> void:
	_choices_box.hide()
	_card_pick_box.show()
	_back.show()
	_pick_label.text = title
	_clear_row()
	for id in options:
		var select := func():
			if _card_pick_box.visible: choose.call(id)
		if GameData.CARDS.has(id):
			var cw := CardWidget.new()
			cw.setup(GameData.make_card_instance(id,plus))
			cw.set_card_width(202)
			cw.card_clicked.connect(func(_w): select.call())
			cw.card_hovered.connect(func(w,hov):
				if hov: _keyword_tooltip.show_for_card(w.card_data,w.get_global_rect(),get_viewport_rect().size)
				else: _keyword_tooltip.hide_tooltip())
			_card_pick_row.add_child(cw)
		else:
			var btn := Button.new()
			btn.text = id
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.custom_minimum_size = Vector2(195,86)
			UITheme.style_button(btn)
			btn.pressed.connect(select)
			_card_pick_row.add_child(btn)

func _inspect(opt: Dictionary) -> void:
	_hover_card.hide()
	_pending = opt
	if opt.has("edit"):
		picker.open_edit(opt,Gifts.EDITS[opt.edit][2])
	elif opt.has("card"):
		var card := GameData.make_card_instance(opt.card)
		var cards := [card]
		var children: Array = Gifts.Cards.TREE.slice(1) if opt.card == "ancient_seed" else card.get("summon",[])
		for id in children: cards.append(GameData.make_card_instance(id))
		preview.open(cards, opt.name)
	else:
		_show_options("Choose the Emperor’s weakness",Gifts.WEAKNESSES,func(rule):
			RunState.set_relic_counter("kings_weakness",Gifts.WEAKNESSES.find(rule)+1)
			RunState.add_relic("kings_weakness")
			_complete())


func resume_info() -> Dictionary:
	if completed:
		return {"screen":"map"}
	return {"screen":"blessing", "guide":guide_index, "offers":offers, "draft":draft_ids, "plus":draft_plus}

# Name, portrait, greeting. Each row belongs to one act.
const GUIDES := [
	[["Kazi, the Ancient Tusker", "npc_ancient_tusker", "Welcome, %s. The Sun-Mane Warden guards the far end of the plains. Choose a blessing to carry on your journey."]],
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
		"title": guide[0].get_slice(", ", 1),
		"bg": act.bg, "sprite": GameData.ART_HERO + guide[1] + "_hd.png", "color": act.accent,
		"dialogue": "“" + guide[2] % GameData.HEROES[RunState.hero_id].name + "”",
	}

func open_blessing(saved: Dictionary = {}) -> void:
	picker.hide()
	preview.hide()
	_pending = {}
	_back.hide()
	_pick_label.text = "Choose one rare card"
	draft_ids = saved.get("draft", [])
	draft_plus = saved.get("plus", false)
	_keyword_tooltip.hide_tooltip()
	_card_pick_box.visible = false
	completed = false
	_choices_box.visible = true

	# Ensure full HP at the start of every act!
	if draft_ids.is_empty() and RunState.hp < RunState.max_hp:
		RunState.hp = RunState.max_hp
		RunState.state_changed.emit()

	var count: int = GUIDES[RunState.act_index].size()
	guide_index = int(saved.get("guide", -1))
	if guide_index < 0 or guide_index >= count:
		guide_index = 0 if count == 1 else RunState.rng.randi_range(0, count - 1)
	var g := guardian_for(RunState.act_index, guide_index)
	_bg_rect.texture = UITheme.load_tex(str(g["bg"]))
	_hdr_label.text = g.giver.to_upper()
	_title_label.text = g.title
	_hdr_label.add_theme_color_override("font_color", g["color"].lightened(0.28))
	# Let the previous large portrait leave memory when the rig changes guardians.
	var npc_tex := load(g.sprite) as Texture2D
	# Leave room for Kazi’s tusks and Safi’s lantern above the dialogue.
	var portrait_height := 456.0 if g.giver in ["Kazi", "Safi"] else GUARDIAN_SIZE.y
	_npc_rig.setup(npc_tex, GUARDIAN_SIZE.x, portrait_height, false)
	_npc_rig.play_roar()

	_dialogue_label.text = str(g["dialogue"])

	_hover_card.hide()
	for c in _choices_box.get_children():
		_choices_box.remove_child(c)
		c.queue_free()

	offers = Gifts.restore_offers(saved.get("offers", []), g.giver)
	if not draft_ids.is_empty():
		_choices_box.hide()
		_show_rare_card_picker()
		return
	if offers.is_empty() or not Gifts.matches_giver(offers, g.giver):
		offers = Gifts.roll(g.giver)
	for opt in offers:
		# Saved offers include their old text. Keep the roll and any legacy costs.
		if opt.get("relic") == "cursed_fang":
			if opt.has("kind"):
				opt.rules = GameData.RELICS.cursed_fang.desc
				opt.label = opt.name + "  ·  " + opt.rules
				opt.tip = opt.label
			else:
				Gifts.describe(opt)
		if opt.has("card"): Compendium.mark_card(opt.card)
		if opt.has("bonus"): Compendium.mark_relic(opt.bonus)
		if opt.has("relic"):
			Compendium.mark_relic(opt.relic)
		var accent := UITheme.COL_GOLD if opt.has("relic") else UITheme.COL_EMERALD
		if opt.get("kind") == "Legendary": accent = Color("ffac47")
		if opt.get("kind") == "Bargain" or opt.has("curse") or opt.has("hurt") or opt.has("price"):
			accent = Color(0.95, 0.50, 0.32)
		_add_choice_btn(opt, accent)

func _add_choice_btn(opt: Dictionary, accent: Color) -> void:
	var btn := Button.new()
	btn.accessibility_name = opt.label
	btn.custom_minimum_size.y = 68
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := UITheme.make_panel_style(Color("160f14e6"), accent, 12)
	var highlight := normal.duplicate() as StyleBoxFlat
	highlight.bg_color = Color("312021fb")
	highlight.border_color = accent.lightened(0.42)
	highlight.set_border_width_all(2)
	highlight.shadow_color = Color(accent, 0.48)
	highlight.shadow_offset = Vector2.ZERO
	highlight.shadow_size = 9
	btn.add_theme_stylebox_override("normal", normal)
	for state in ["hover", "pressed", "hover_pressed"]:
		btn.add_theme_stylebox_override(state, highlight)
	var focus := highlight.duplicate() as StyleBoxFlat
	focus.draw_center = false
	btn.add_theme_stylebox_override("focus", focus)
	var row := HBoxContainer.new()
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	row.add_theme_constant_override("separation", 14)
	row.minimum_size_changed.connect(func():
		btn.custom_minimum_size.y = maxf(68, row.get_combined_minimum_size().y + 12))
	btn.add_child(row)
	var icon := UITheme.make_icon(opt.icon_cat, opt.icon_id, 48)
	row.add_child(icon)
	UITheme.illuminate(btn, icon)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	row.add_child(lines)
	lines.add_child(UITheme.inscription(opt.name, 17, UITheme.COL_GOLD.lightened(0.18)))
	var detail := UITheme.inscription(str(opt.label).trim_prefix(str(opt.name) + "  ·  "), 14, UITheme.COL_TEXT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for cost in ["Gain Injury", "Lose %d HP" % opt.get("hurt", 0), "Pay %d Gold" % opt.get("price", 0)]:
		if detail.text.contains(cost):
			detail.text = detail.text.replace("  ·  " + cost, "")
			lines.add_child(UITheme.inscription(cost, 14, Color("ff9985")))
	lines.add_child(detail)
	if opt.has("card"):
		var show_card := _show_hover_card.bind(opt.card)
		btn.mouse_entered.connect(show_card)
		btn.mouse_exited.connect(_hover_card.hide)
		btn.focus_entered.connect(show_card)
		btn.focus_exited.connect(_hover_card.hide)
	btn.pressed.connect(_apply_blessing.bind(opt))
	_choices_box.add_child(btn)

func _show_hover_card(id: String) -> void:
	if not _choices_box.is_visible_in_tree() or preview.visible or picker.visible:
		return
	_hover_card.setup(GameData.make_card_instance(id))
	_hover_card.set_card_width(PREVIEW_WIDTH)
	_hover_card.position = Vector2((size.x + OFFER_WIDTH) / 2 + 20, size.y - 24 - _hover_card.size.y)
	_hover_card.show()

func _apply_blessing(opt: Dictionary) -> void:
	if completed or not _choices_box.visible or picker.visible or preview.visible:
		return
	if opt.has("edit") or opt.has("card") or opt.get("id") == "kings_weakness":
		_inspect(opt)
		return
	if opt.has("kind"):
		if opt.id == "river_life":
			RunState.max_hp -= 10
			RunState.hp = mini(RunState.hp,RunState.max_hp)
		RunState.add_relic(opt.relic)
		if opt.has("bonus"): RunState.add_relic(opt.bonus)
		_complete()
		return
	# Finish pending choices saved by older builds.
	_choices_box.visible = false
	if opt.has("price"): RunState.spend_gold(int(opt.price))
	if opt.has("hurt"): RunState.take_damage(int(opt.hurt))
	if opt.has("curse"): RunState.add_card_to_deck(GameData.make_card_instance("injury"))
	if opt.has("relic"): RunState.add_relic(opt.relic)
	if opt.has("cleanse"):
		var idx := RunState.deck.find_custom(func(c): return c.type == "curse")
		if idx >= 0: RunState.remove_card_from_deck(idx)
	for i in int(opt.get("remove", 0)):
		_remove_one_starter()
	if opt.has("transform"): _transform_one_starter()
	for i in int(opt.get("upgrade", 0)):
		_upgrade_random_card()
	if opt.has("life"):
		RunState.gain_max_hp(int(opt.life))
	if opt.has("gold"): RunState.add_gold(int(opt.gold))
	for i in int(opt.get("potions", 0)):
		var pid := RunState.get_random_potion()
		RunState.add_potion(pid)
	if opt.has("draft"):
		var pool := GameData.get_reward_card_pool(RunState.hero_id, opt.draft)
		draft_plus = opt.has("plus")
		if draft_plus:
			pool = pool.filter(func(cid): return GameData.CARDS[cid].has("upgrade"))
		for i in mini(3, pool.size()):
			draft_ids.append(pool.pop_at(RunState.rng.randi_range(0, pool.size() - 1)))
		_show_rare_card_picker()
		return
	_complete()

func _show_rare_card_picker() -> void:
	_dialogue_label.text = "Choose one technique to carry with you."
	_card_pick_box.visible = true
	_clear_row()
	var choices := []
	for cid in draft_ids:
		choices.append(GameData.make_card_instance(cid, draft_plus))
	for card: Dictionary in choices:
		Compendium.mark_card(str(card.get("id", "")))
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.set_card_width(208)
		cw.card_clicked.connect(func(_w):
			if completed or not _card_pick_box.visible: return
			RunState.add_card_to_deck(card)
			AudioManager.play("card_play")
			_complete()
		)
		cw.card_hovered.connect(func(w, hov):
			if hov:
				_keyword_tooltip.show_for_card(w.card_data, _card_pick_row.get_global_rect(), get_viewport_rect().size, 1)
			else:
				_keyword_tooltip.hide_tooltip()
		)
		_card_pick_row.add_child(cw)

func _upgrade_random_card() -> void:
	var cands: Array = []
	for i in range(RunState.deck.size()):
		var c: Dictionary = RunState.deck[i]
		if not c.get("upgraded", false) and c.has("upgrade"):
			cands.append(i)
	if cands.is_empty():
		return
	var pick: int = cands[RunState.rng.randi() % cands.size()]
	RunState.upgrade_card_in_deck(pick)

func _remove_one_starter() -> void:
	for i in range(RunState.deck.size()):
		if RunState.deck[i]["rarity"] == "starter":
			RunState.remove_card_from_deck(i)
			return

func _transform_one_starter() -> void:
	for i in range(RunState.deck.size()):
		if RunState.deck[i]["rarity"] == "starter":
			var pool := GameData.get_reward_card_pool(RunState.hero_id, "")
			var new_id: String = pool[RunState.rng.randi() % pool.size()]
			var nc := GameData.make_card_instance(new_id, false)
			RunState.replace_card_in_deck(i, nc)
			return
