class_name RewardScreen
extends Control

signal finished(was_boss: bool)
signal card_claimed(widget: CardWidget)

var party
var hands := preload("res://scripts/ui/RelicHands.gd").new()
var _choice_hint := Label.new()
var offer: Dictionary = {}
var _was_boss: bool = false
var _bg_rect: TextureRect
var _title_label: Label
var _gold_label: Label
var _cub_label: Label
var _unlock_label: Label
var _rewards_vbox: VBoxContainer
var _cards_row: HBoxContainer
var _choice_row: HBoxContainer
var _card_section: VBoxContainer
var _choice_section: VBoxContainer
var _continue_btn: Button
var _skip_card_btn: Button
var _skip_relic_btn: Button
var _details: RichTextLabel
var _preview: CardWidget
var _inspected: CardWidget
var _preview_caption: Label

var _loot: VBoxContainer
var _center: CenterContainer
var _arrival: Tween
var _loot_panel: PanelContainer
var _gold_row: HBoxContainer
var _chest_section: VBoxContainer
var _chest_button: TextureButton
var _open_art: TextureRect
var _entries: Dictionary = {}

class CoinShower extends Control:
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= 0.9 or not is_visible_in_tree():
			queue_free()
		else:
			queue_redraw()

	func _draw() -> void:
		for i in 21:
			var t := elapsed - (i % 5) * 0.035
			if t <= 0: continue
			var velocity := Vector2(sin(i * 2.4) * 380, -370 - 160 * absf(cos(i * 4.1)))
			var p := velocity * t + Vector2.DOWN * 850 * t * t
			var opacity := 1.0 - smoothstep(0.37, 0.64, t)
			draw_set_transform(p, i + 4 * t, Vector2(0.2 + 0.8 * absf(sin(16 * t + i)), 1))
			draw_circle(Vector2.ZERO, 9, Color("9e460f", opacity), true, -1, true)
			draw_circle(Vector2.UP, 7, Color("ffe882", opacity), true, -1, true)
			draw_circle(Vector2.UP, 5, Color("e59723", opacity), true, -1, true)
			draw_line(Vector2(-2, -4), Vector2(1, -4), Color(1, 1, 0.8, opacity), 2, true)

func _heading(parent: Control, words: String, px: int = 30) -> Label:
	var label := UITheme.inscription(words, px, UITheme.COL_GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	parent.add_child(row)
	return row

func _action(parent: Control, words: String, action: Callable, color := UITheme.COL_GOLD) -> Button:
	var btn := Button.new()
	btn.text = words
	btn.custom_minimum_size = Vector2(170, 46)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(btn, color)
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn

func _picker(center: Control, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 28)
	center.add_child(box)
	_heading(box, title)
	return box

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func set_battle_backdrop(active: bool) -> void:
	_bg_rect.visible = not active
	if _arrival: _arrival.kill()
	modulate.a = 1.0
	if active:
		_arrival = create_tween()
		_arrival.tween_property(self, "modulate:a", 1.0, 0.24).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _build_ui() -> void:
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_bg_rect)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.045, 0.025, 0.04, 0.78)
	add_child(veil)

	var center := CenterContainer.new()
	_center = center
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 94
	add_child(center)

	_loot_panel = PanelContainer.new()
	var frame := UITheme.make_panel_style(Color("1d1414f5"), UITheme.COL_GOLD, 17)
	frame.set_content_margin_all(24)
	frame.shadow_size = 24
	_loot_panel.add_theme_stylebox_override("panel", frame)
	center.add_child(_loot_panel)
	_loot = VBoxContainer.new()
	_loot.add_theme_constant_override("separation", 18)
	_loot_panel.add_child(_loot)

	_title_label = _heading(_loot, "")
	_gold_row = _row(_loot)
	_gold_row.add_theme_constant_override("separation", 8)
	_gold_row.add_child(UITheme.make_icon("ui", "gold", 34))
	_gold_label = UITheme.inscription("", 19, UITheme.COL_GOLD.lightened(0.42))
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_row.add_child(_gold_label)

	_cub_label = Label.new()
	_cub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cub_label.add_theme_color_override("font_color", UITheme.COL_EMERALD)
	_loot.add_child(_cub_label)

	_unlock_label = Label.new()
	_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlock_label.add_theme_font_size_override("font_size", 17)
	_unlock_label.add_theme_color_override("font_color", Color(0.32, 0.94, 1.0))
	_unlock_label.visible = false
	_loot.add_child(_unlock_label)

	_rewards_vbox = VBoxContainer.new()
	_rewards_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_rewards_vbox.add_theme_constant_override("separation", 8)
	_loot.add_child(_rewards_vbox)

	_continue_btn = _action(_loot, "", _continue_run, UITheme.COL_TEXT_DIM)

	_card_section = _picker(center, "Choose a Card")
	_cards_row = _row(_card_section)
	_card_section.add_theme_constant_override("separation", 20)
	_cards_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_cards_row.item_rect_changed.connect(_place_preview)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.custom_minimum_size = Vector2(1010, 90)
	_details.add_theme_color_override("default_color", UITheme.COL_TEXT)
	_details.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_details.scroll_active = false
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_section.add_child(_details)
	_preview_caption = UITheme.inscription("Upgrade preview", 15, Color("93ecae"))
	_preview_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_caption.hide()
	add_child(_preview_caption)
	resized.connect(_size_offers)
	_card_section.visibility_changed.connect(_clear_preview)
	var actions := _row(_card_section)
	_action(actions, "← Back to Loot", close_picker)
	_skip_card_btn = _action(actions, "Skip Card", _resolve.bind("cards"), UITheme.COL_GOLD_DIM)

	_chest_section = _picker(center, "Treasure of the Pride")
	_chest_section.add_theme_constant_override("separation", 12)
	_chest_button = TextureButton.new()
	_chest_button.texture_normal = _chest_texture(false)
	_chest_button.ignore_texture_size = true
	_chest_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_chest_button.custom_minimum_size = Vector2(360, 360)
	_chest_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chest_button.accessibility_name = "Open treasure chest"
	_chest_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_chest_button.pressed.connect(_open_chest)
	_chest_section.add_child(_chest_button)
	UITheme.illuminate(_chest_button, _chest_button)
	var open := _action(_chest_section, "Open Chest", _open_chest)
	var rim := ShaderMaterial.new()
	rim.shader = preload("res://scripts/screens/ChestRim.gdshader")
	var outline := func():
		var active := open.is_hovered() or open.has_focus() or _chest_button.is_hovered() or _chest_button.has_focus()
		_chest_button.material = rim if active else null
	for action in [_chest_button, open]:
		action.mouse_entered.connect(outline)
		action.mouse_exited.connect(outline)
		action.focus_entered.connect(outline)
		action.focus_exited.connect(outline)

	_choice_section = _picker(center, "Choose One Relic")
	_choice_section.add_theme_constant_override("separation", 12)
	_choice_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choice_hint.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_choice_section.add_child(_choice_hint)
	_choice_row = _row(_choice_section)
	hands.row = _choice_row
	add_child(hands)
	_open_art = TextureRect.new()
	_open_art.texture = _chest_texture(true)
	_open_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_open_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_open_art.custom_minimum_size = Vector2(176, 176)
	_choice_section.add_child(_open_art)
	_skip_relic_btn = _action(_choice_section, "Skip Relic", _skip_choice, UITheme.COL_GOLD_DIM)

func _chest_texture(opened: bool) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = preload("res://assets/art/ui/pride_chest.png")
	var size := frame.atlas.get_size() * Vector2(0.5, 1.0)
	frame.region = Rect2(size.x if opened else 0.0, 0, size.x, size.y)
	frame.filter_clip = true
	return frame

func _open_chest() -> void:
	if not offer.get("sealed", false):
		return
	offer.erase("sealed")
	if offer.gold > 0:
		RunState.add_gold(int(offer.gold))
	AudioManager.play("gold")
	_reveal_choices()
	_show_picker("")
	if offer.gold > 0 and _choice_section.visible and DisplayServer.get_name() != "headless":
		var coins := CoinShower.new()
		coins.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_open_art.add_child(coins)
		coins.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for i in _choice_row.get_child_count():
		var item := _choice_row.get_child(i)
		var tween := item.create_tween().set_parallel()
		tween.tween_property(item, "modulate:a", 1.0, 0.2).from(0.0).set_delay(i * 0.07)
		tween.tween_property(item, "position:y", 0.0, 0.32).from(70.0).set_delay(i * 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _reveal_choices() -> void:
	for rid in offer.get("choices", []):
		Compendium.mark_relic(rid)
		_choice_row.add_child(_relic_choice(rid))

func _size_offers() -> void:
	# Reserve a comparison slot on either edge so hover never moves a choice.
	var width := clampi(roundi(minf(size.x / 5.8, size.y * 0.29)), 204, 218)
	for card in _cards_row.get_children():
		card.set_card_width(width)
	if _preview:
		_preview.set_card_width(width)
		_place_preview()

func _place_preview() -> void:
	if not _preview or not _inspected:
		return
	var row := _cards_row.get_global_rect()
	var on_left := _inspected.get_index() == 0
	var x := row.position.x - _preview.size.x - 30 if on_left else row.end.x + 30
	_preview.global_position = Vector2(x, row.position.y)
	_preview_caption.size.x = _preview.size.x
	_preview_caption.global_position = _preview.global_position - Vector2(0, 29)

func _clear_preview() -> void:
	if _preview:
		_preview.hide()
		_preview.queue_free()
		_preview = null
	if _inspected:
		_inspected.set_selected(false)
		_inspected = null
	_preview_caption.hide()
	_details.text = "[center]Hover over a card to compare its upgrade[/center]"

func _inspect_card(widget: CardWidget, hovered: bool) -> void:
	if not hovered and widget != _inspected:
		return
	_clear_preview()
	if not hovered or not _card_section.visible:
		return
	_inspected = widget
	widget.set_selected(true)
	var card := widget.card_data
	var notes: Array[String] = [str(card.rarity).capitalize() + " " + str(card.type).capitalize()]
	if card.get("upgraded", false):
		notes.append("Already upgraded")
	elif card.has("upgrade"):
		_preview = CardWidget.new()
		_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_preview.setup_upgrade(card)
		_preview.set_card_width(roundi(widget.custom_minimum_size.x))
		add_child(_preview)
		_preview_caption.show()
		_place_preview()
	var hp := RunState.deck_hp_preview(card, 1)
	if not hp.is_empty():
		notes.append(hp)
	var rules := GameData.get_card_description(card)
	for keyword in KeywordTooltip.KEYWORD_DEFS:
		if keyword == "Constrict" and rules.contains("Constrict card"): continue
		if rules.contains(keyword):
			var info: Dictionary = KeywordTooltip.KEYWORD_DEFS[keyword]
			notes.append("[color=#%s]%s[/color]  %s" % [info.color.lightened(0.25).to_html(false), keyword, KeywordTooltip.description_for(keyword, card)])
	var points := clampi(AudioManager.reading_size, 15, 18)
	_details.add_theme_font_size_override("normal_font_size", points)
	_details.text = "[center]" + "   ·   ".join(notes) + "[/center]"
	while points > 13 and _details.get_content_height() > _details.size.y:
		points -= 1
		_details.add_theme_font_size_override("normal_font_size", points)

func setup_rewards(kind: String, recruited_cub: bool = false, unlocked_hero: String = "", saved: Dictionary = {}, legacy_resume: bool = false, shared: Array = []) -> void:
	hands.party = party
	hands.targets.clear()
	_skip_relic_btn.disabled = false
	_choice_hint.visible = party != null
	_choice_hint.text = "Pick a relic. A tie starts an automatic thumb war! Each contender has an equal chance to win."
	offer = saved.duplicate(true)
	if saved.is_empty():
		offer = {"kind": kind, "cub": recruited_cub, "unlock": unlocked_hero}
	else:
		kind = offer.kind
		recruited_cub = offer.cub
		if unlocked_hero != "":
			offer.unlock = unlocked_hero
		else:
			unlocked_hero = offer.unlock
	# kind: combat | elite | boss | treasure
	_was_boss = (kind == "boss")
	_title_label.text = "TREASURE CHEST!" if kind == "treasure" else ("ACT BOSS SLAIN!" if _was_boss else "SPOILS OF BATTLE")
	_continue_btn.text = "Continue to Map →" if kind == "treasure" else "Skip"
	_continue_btn.tooltip_text = "" if kind == "treasure" else "Leave all remaining rewards behind."
	_cub_label.visible = recruited_cub
	_cub_label.text = "Slash joined your party · %d HP" % RunState.cub_hp
	_unlock_label.visible = unlocked_hero != ""
	if _unlock_label.visible:
		var hero: Dictionary = GameData.HEROES[unlocked_hero]
		_unlock_label.add_theme_color_override("font_color", hero["accent"])
		_unlock_label.text = "NEW HERO UNLOCKED: %s (%s)! Available on the Title Screen." % [
			str(hero["name"]).to_upper(), str(hero["species"]).to_upper(),
		]

	if _unlock_label.visible and saved.is_empty():
		AudioManager.celebrate_unlock()
		_unlock_label.reset_size()
		_unlock_label.pivot_offset = _unlock_label.size * 0.5
		_unlock_label.scale = Vector2(0.72, 0.72)
		_unlock_label.create_tween().tween_property(_unlock_label, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_unlock_label.modulate.a = 0
		_unlock_label.create_tween().tween_property(_unlock_label, "modulate:a", 1.0, 0.6)
	_clear_preview()
	_entries.clear()
	for container in [_rewards_vbox, _cards_row, _choice_row]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()

	# Gold reward
	if saved.is_empty():
		var base_gold := 22 if kind == "combat" else (42 if kind == "elite" else (95 if kind == "boss" else 50))
		var amount := base_gold + RunState.rng.randi_range(-4, 8)
		if RunState.has_relic("golden_mane") and kind != "treasure":
			amount = int(float(amount) * 1.2)
		offer.gold = 0 if legacy_resume or RunState.has_relic("shackled_mane") else amount
		if kind == "treasure":
			offer.sealed = true
			var options := shared if party else RunState.loot_relics(true)
			if not options.is_empty():
				offer.choices = options
		else:
			if offer.gold > 0:
				RunState.add_gold(offer.gold)
			if kind == "elite" or (_was_boss and RunState.act_index < GameData.ACTS.size() - 1):
				var ordinary := RunState.loot_relics(false)
				if not ordinary.is_empty():
					offer.relic = ordinary.front()
		if RunState.rng.randf() < (0.55 if kind == "combat" else 0.85) and RunState.potions.size() < RunState.max_potions:
			offer.potion = RunState.get_random_potion()
		if kind != "treasure":
			offer.cards = RunState.get_reward_cards(3, _was_boss)
	# An older co-op save may still offer a teammate's party relic.
	if not offer.get("relics_claimed", false) and offer.get("relic", "") in RunState.blocked_party_relics:
		offer.erase("relic")
		var replacement := RunState.loot_relics(false)
		if not replacement.is_empty(): offer.relic = replacement.front()
	_gold_row.visible = offer.gold > 0
	_gold_label.text = "+%d Gold" % offer.gold
	if offer.has("chosen_relic"):
		_show_chosen_relic(offer.chosen_relic)
	if offer.has("relic"):
		var rid: String = offer.relic
		Compendium.mark_relic(rid)
		var relic: Dictionary = GameData.RELICS[rid]
		_entries.relic = _add_claim_button("Claim " + relic.name, "relics", rid, UITheme.COL_GOLD,
				relic.name + "\n" + relic.desc, _claim_relic.bind(rid), "✓  " + relic.name)

	# Potion reward chance
	if offer.has("potion"):
		var pid: String = offer.potion
		Compendium.mark_potion(pid)
		var pdata: Dictionary = GameData.POTIONS[pid]
		_add_claim_button("Claim Potion: %s" % pdata["name"], "potions", pid, pdata["color"], "%s [Potion]\n%s" % [pdata["name"], pdata["desc"]], func():
			RunState.add_potion(pid)
			AudioManager.play("potion")
		)

	# Card picker (for combat/elite/boss)
	if offer.has("cards"):
		var cards := _action(_rewards_vbox, "Add a card to your deck   →", _show_picker.bind("cards"))
		_style_reward(cards, UITheme.COL_GOLD)
		UITheme.set_btn_icon(cards, "ui", "deck", 44)
		_entries.cards = cards
		for card in offer.cards:
			Compendium.mark_card(str(card.get("id", "")))
			var cw := CardWidget.new()
			cw.setup(card, -1, -1, true)
			cw.card_clicked.connect(func(_w):
				if not _card_section.visible or not offer.has("cards"):
					return
				card_claimed.emit(_w)
				RunState.add_card_to_deck(card)
				AudioManager.play("card_play")
				_resolve("cards")
			)
			cw.hover_lift = false
			cw.card_hovered.connect(_inspect_card)
			_cards_row.add_child(cw)
		_size_offers()

	# Honor the pending three-way selection in saves from earlier versions.
	if offer.has("boss"):
		offer.choices = offer.boss
		offer.erase("boss")
	# Replace legacy unclaimed boss rewards and co-op overflow gifts.
	# Every peer uses the same order, independent of local RNG and inventory.
	if offer.has("choices"):
		for i in offer.choices.size():
			if GameData.RELICS[offer.choices[i]].rarity == "guardian" or offer.choices[i] in RunState.blocked_party_relics:
				for id in GameData.RELICS:
					var relic: Dictionary = GameData.RELICS[id]
					if relic.rarity in ["common","uncommon","rare"] and id not in offer.choices and not relic.has("hero") and id not in GameData.SLASH_RELICS and (id not in RunState.PARTY_RELICS if party else not RunState.has_relic(id)):
						offer.choices[i] = id
						break
		offer.choices = offer.choices.filter(func(id): return GameData.RELICS[id].rarity != "guardian" and id not in RunState.blocked_party_relics)
		if offer.choices.is_empty():
			offer.erase("choices")
		if party:
			party.chest_choices = offer.get("choices", [])
	if not offer.get("sealed", false):
		_reveal_choices()
	_show_picker(offer.get("picker", ""))

const DUPLICATE_HP := 5

func _show_chosen_relic(rid: String) -> void:
	var label: String = GameData.RELICS[rid].name
	if offer.has("duplicate_hp"):
		label += "  ·  +%d Max HP" % offer.duplicate_hp
	var claimed := _action(_rewards_vbox, "✓  " + label, func(): pass)
	UITheme.set_btn_icon(claimed, "relics", rid, 44)
	claimed.disabled = true

func _claim_relic(rid: String) -> void:
	_collect(_entries.relic, rid)
	RunState.add_relic(rid)
	AudioManager.play("buff")

func _show_picker(key: String) -> void:
	if offer.get("sealed", false):
		key = "sealed"
	elif offer.has("choices"):
		key = "choices"
	# Older saves may have been made inside the retired single-relic picker.
	elif key != "cards" or not offer.has("cards"):
		key = ""
	offer.picker = key
	_clear_preview()
	_loot.visible = key.is_empty()
	_loot_panel.visible = _loot.visible
	# Leave space for the team on the left. Full card drafts still use the
	# entire screen, including room for their upgrade preview.
	_center.anchor_left = 0.38 if _loot.visible and party and not _bg_rect.visible else 0.0
	_card_section.visible = key == "cards"
	if _card_section.visible:
		for card in _cards_row.get_children():
			var rare: bool = card.card_data.rarity in ["rare", "legendary"]
			var tint := Color(1.6, 1.4, 0.8, 0.65) if rare else Color(1, 1, 1, 0.64)
			card.create_tween().tween_property(card, "modulate", Color.WHITE, 0.45 if rare else 0.18).from(tint).set_delay(card.get_index() * 0.045)
	_chest_section.visible = key == "sealed"
	_choice_section.visible = key == "choices"
	hands.visible = party != null and key == "choices"
	_bg_rect.texture = UITheme.load_tex(RunState.get_current_act().bg)
	_refresh_loot()

func _refresh_loot() -> void:
	_continue_btn.visible = _loot.visible
	# Chests keep their result screen, including the outcome of a co-op draw.
	if not _loot.visible or offer.kind == "treasure":
		return
	if offer.has("cards") or (offer.has("relic") and not offer.get("relics_claimed", false)):
		return
	if offer.has("potion") and not offer.get("potions_claimed", false):
		return
	_finish_loot()

func close_picker() -> bool:
	if _loot.visible or _chest_section.visible or _choice_section.visible:
		return false
	_show_picker("")
	return true

func _resolve(key: String) -> void:
	if offer.get("picker") != key:
		return
	offer.erase(key)
	if _entries.has(key):
		_entries[key].hide()
		_entries.erase(key)
	_show_picker("")

func _continue_run() -> void:
	if _loot.visible and _continue_btn.visible:
		AudioManager.play("click")
		_finish_loot()

func _finish_loot() -> void:
	_loot.hide()
	_loot_panel.hide()
	_continue_btn.hide()
	finished.emit(_was_boss)

# The whole illustration and caption form one keyboard-focusable choice.
func _relic_choice(rid: String) -> Button:
	var data: Dictionary = GameData.RELICS[rid]
	var btn := Button.new()
	btn.set_meta("relic_id", rid)
	btn.accessibility_name = "Choose " + str(data.name)
	var description: String = data.desc
	if party and RunState.has_relic(rid):
		description = "Already yours. Gain %d Max HP instead." % DUPLICATE_HP
	btn.accessibility_description = description
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(250, 230)
	var clear := StyleBoxEmpty.new()
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color.TRANSPARENT
	lit.border_color = UITheme.COL_GOLD_DIM
	lit.border_width_bottom = 1
	lit.set_corner_radius_all(12)
	for state in ["normal", "disabled"]:
		btn.add_theme_stylebox_override(state, clear)
	for state in ["hover", "focus", "pressed"]:
		btn.add_theme_stylebox_override(state, lit)
	var row := VBoxContainer.new()
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 1)
	btn.add_child(row)
	var art := UITheme.make_icon("relics", rid, 104)
	if DisplayServer.get_name() != "headless":
		var pool := UITheme.wash(Color(data.color, 0.34))
		pool.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		pool.offset_left = -100
		pool.offset_right = 100
		pool.offset_top = 186 if party else 76
		pool.offset_bottom = pool.offset_top + 34
		btn.add_child(pool)
		btn.move_child(pool, 0)
		# Deterministic drift avoids consuming the deck shuffle RNG.
		for i in 10:
			var mote := ColorRect.new()
			mote.size = Vector2(2, 2)
			mote.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mote.color = UITheme.COL_GOLD
			mote.modulate.a = 0
			var start := Vector2(125 + (i * 37 % 89) - 44, 198 if party else 88)
			btn.add_child(mote)
			var drift := mote.create_tween().set_loops()
			drift.tween_interval(i * 0.12)
			drift.tween_property(mote, "position", start + Vector2(7, -36 - i * 2), 1.45).from(start)
			drift.parallel().tween_property(mote, "modulate:a", 0.76, 0.4)
			drift.parallel().tween_property(mote, "modulate:a", 0.0, 1.05).set_delay(0.4)
	row.add_child(art)
	btn.set_meta("art", art)
	UITheme.illuminate(btn, art)
	btn.pressed.connect(func():
		if offer.get("picker") != "choices":
			return
		if party:
			_lock_pick(rid)
			return
		_collect(art, rid)
		offer.chosen_relic = rid
		_show_chosen_relic(rid)
		RunState.add_relic(rid)
		AudioManager.play("buff")
		_resolve("choices")
	)
	var caption := VBoxContainer.new()
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.add_theme_constant_override("separation", 2)
	row.add_child(caption)
	if party:
		# Keep the description clear of hands reaching up from below.
		caption.custom_minimum_size.y = 110
		row.move_child(caption, 0)

	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = data.name
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	caption.add_child(title)
	var detail := Label.new()
	detail.horizontal_alignment = title.horizontal_alignment
	detail.text = description
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 15)
	detail.add_theme_color_override("font_color", UITheme.COL_TEXT)
	caption.add_child(detail)
	return btn

func _collect(source: Control, rid: String) -> void:
	var ghost := UITheme.make_icon("relics", rid, 20)
	ghost.size = Vector2(60,60)
	ghost.pivot_offset = ghost.size * 0.5
	ghost.z_index = 100
	get_parent().add_child(ghost)
	var origin := source.size * 0.5
	if source is Button:
		# Battle rewards use a left-aligned icon. Chest choices pass the artwork itself.
		origin.x = source.get_theme_stylebox("normal").get_content_margin(SIDE_LEFT) + source.get_theme_constant("icon_max_width") * 0.5
	ghost.global_position = source.get_global_transform() * origin - ghost.pivot_offset
	# Wait for the HUD to lay out the newly acquired icon.
	await get_tree().process_frame
	await get_tree().process_frame
	var hud = get_parent()._top_hud
	var badge = hud._relic_badges.get(rid)
	var dest := Vector2(65,64)
	if is_instance_valid(badge):
		dest = badge.get_global_rect().get_center()
	var tw := ghost.create_tween().set_parallel()
	tw.tween_property(ghost, "global_position", dest - ghost.pivot_offset, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ghost, "scale", Vector2(0.48,0.48), 0.48)
	tw.chain().tween_callback(ghost.queue_free)

func _style_reward(btn: Button, accent: Color) -> void:
	btn.custom_minimum_size = Vector2(368, 58)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override("h_separation", 15)
	var plate := UITheme.make_panel_style(Color("2d211f").lerp(accent, 0.09), accent, 9)
	plate.border_width_left = 3
	plate.shadow_size = 2
	btn.add_theme_stylebox_override("normal", plate)
	var lit := plate.duplicate() as StyleBoxFlat
	lit.bg_color = plate.bg_color.lerp(accent, 0.16)
	lit.border_color = accent
	for state in ["hover", "focus", "pressed"]:
		btn.add_theme_stylebox_override(state, lit)

func _add_claim_button(label_txt: String, icon_cat: String, icon_id: String, col: Color, tip_txt: String, on_claim: Callable, claimed_text := "✓  Claimed") -> Button:
	var btn := Button.new()
	btn.text = label_txt
	UITheme.set_btn_icon(btn, icon_cat, icon_id, 44)
	btn.tooltip_text = tip_txt
	btn.accessibility_description = tip_txt
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(btn, col)
	_style_reward(btn, col)
	btn.add_theme_color_override("font_color", col.lightened(0.45))
	btn.add_theme_color_override("font_hover_color", UITheme.COL_GOLD)
	btn.disabled = offer.get(icon_cat + "_claimed", false)
	if btn.disabled:
		btn.text = claimed_text
	btn.pressed.connect(func():
		if not _loot.visible or offer.get(icon_cat + "_claimed", false):
			return
		offer[icon_cat + "_claimed"] = true
		on_claim.call()
		btn.disabled = true
		btn.text = claimed_text
		_refresh_loot()
	)
	_rewards_vbox.add_child(btn)
	return btn

func _skip_choice() -> void:
	if party:
		_lock_pick("")
	else:
		_resolve("choices")

func _lock_pick(rid: String) -> void:
	if _skip_relic_btn.disabled or offer.get("picker") != "choices": return
	_skip_relic_btn.disabled = true
	for item in _choice_row.get_children():
		item.disabled = true
	_choice_hint.text = ("Skipped" if rid == "" else "You chose " + GameData.RELICS[rid].name) + "  ·  Waiting for the party…"
	party.pick_relic(rid)

func receive_relic(rid: String, wanted: String) -> void:
	if offer.get("picker") != "choices": return
	if rid != "" and rid in offer.choices:
		var btn := _choice_row.get_child(offer.choices.find(rid))
		_collect(btn.get_meta("art"), rid)
		offer.chosen_relic = rid
		if RunState.has_relic(rid):
			offer.duplicate_hp = DUPLICATE_HP
			RunState.gain_max_hp(DUPLICATE_HP)
		else:
			RunState.add_relic(rid)
		_show_chosen_relic(rid)
		AudioManager.play("buff")
	if rid != wanted:
		_heading(_rewards_vbox, "Your partner won the thumb war. You drew another relic." if rid != "" else "No unclaimed relics remain.", 16)
	_resolve("choices")

# A contest is cosmetic. Keep the authoritative award available for Save & Quit
# even when a player is partway through the animation on a slower machine.
var contest: Control
var _award := ""
var _wanted := ""

func show_draw(rounds: Array, rid: String, wanted: String) -> void:
	if rounds.is_empty():
		receive_relic(rid, wanted)
		return
	_award = rid
	_wanted = wanted
	hands.hide()
	var showpiece := preload("res://scripts/ui/ThumbWar.gd").new()
	contest = showpiece
	add_child(contest)
	var fit := minf(size.x / 1280, size.y / 620)
	for duel in rounds:
		var item := _choice_row.get_child(offer.choices.find(duel.relic))
		var art: TextureRect = item.get_meta("art")
		showpiece.origins[duel.relic] = (art.get_global_rect().get_center() - get_global_rect().get_center()) / fit + showpiece.CENTER
	showpiece.finished.connect(finish_contest)
	showpiece.play(rounds, party.party_ids, party.party_names)

func finish_contest() -> void:
	if not contest: return
	cancel_contest()
	receive_relic(_award, _wanted)

func cancel_contest() -> void:
	if contest:
		contest.set_process(false)
		contest.queue_free()
		contest = null
