class_name RewardScreen
extends Control

signal finished(was_boss: bool)

var offer: Dictionary = {}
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
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 20)
	vbox.add_child(header)
	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	header.add_child(_title_label)

	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_gold_label)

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
	_card_section.add_theme_constant_override("separation", 6)
	vbox.add_child(_card_section)

	var card_hdr := Label.new()
	card_hdr.text = "Choose a card   ·   Hover to inspect its upgrade"
	card_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_hdr.add_theme_font_size_override("font_size", 15)
	card_hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_card_section.add_child(card_hdr)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 18)
	_card_section.add_child(_cards_row)

	_boss_section = VBoxContainer.new()
	_boss_section.add_theme_constant_override("separation", 3)
	vbox.add_child(_boss_section)

	var boss_hdr := Label.new()
	boss_hdr.text = "Choose a relic"
	boss_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_hdr.add_theme_font_size_override("font_size", 16)
	boss_hdr.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	_boss_section.add_child(boss_hdr)

	_boss_relic_row = HBoxContainer.new()
	_boss_relic_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_relic_row.add_theme_constant_override("separation", 18)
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
	_skip_relic_btn.text = "Skip Relic"
	_skip_relic_btn.custom_minimum_size = Vector2(220, 44)
	_skip_relic_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(_skip_relic_btn, UITheme.COL_GOLD_DIM)
	_skip_relic_btn.pressed.connect(func():
		AudioManager.play("click")
		offer.erase("boss")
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

func setup_rewards(kind: String, recruited_cub: bool = false, unlocked_hero: String = "", saved: Dictionary = {}, legacy_resume: bool = false) -> void:
	offer = saved.duplicate(true)
	if saved.is_empty():
		offer = {"kind": kind, "cub": recruited_cub, "unlock": unlocked_hero}
	else:
		kind = offer.kind
		recruited_cub = offer.cub
		unlocked_hero = offer.unlock
	# kind: combat | elite | boss | treasure
	_was_boss = (kind == "boss")
	_bg_rect.texture = UITheme.load_tex(RunState.get_current_act()["bg"])
	_title_label.text = "TREASURE CHEST!" if kind == "treasure" else ("ACT BOSS SLAIN!" if _was_boss else "SPOILS OF BATTLE")
	_continue_btn.text = "Advance to Next Act →" if (_was_boss and RunState.act_index < GameData.ACTS.size() - 1) else ("Claim Victory!" if _was_boss else "Continue to Map →")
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
	for c in _rewards_vbox.get_children(): c.queue_free()
	for c in _cards_row.get_children(): c.queue_free()
	for c in _boss_relic_row.get_children(): c.queue_free()

	# Gold reward
	if saved.is_empty():
		var base_gold := 22 if kind == "combat" else (42 if kind == "elite" else (95 if kind == "boss" else 50))
		var amount := base_gold + RunState.rng.randi_range(-4, 8)
		if RunState.has_relic("golden_mane") and kind != "treasure":
			amount = int(float(amount) * 1.2)
		offer.gold = 0 if legacy_resume or RunState.has_relic("shackled_mane") else amount
		if offer.gold > 0:
			RunState.add_gold(amount)
		if kind in ["elite", "treasure"]:
			offer.relic = RunState.get_random_unowned_relic(["common", "uncommon", "rare"])
		if RunState.rng.randf() < (0.55 if kind == "combat" else 0.85) and RunState.potions.size() < RunState.max_potions:
			offer.potion = RunState.get_random_potion()
		if kind != "treasure":
			offer.cards = RunState.get_reward_cards(2 if RunState.has_relic("cursed_fang") else 3, _was_boss)
		if _was_boss and RunState.act_index < GameData.ACTS.size() - 1:
			offer.boss = RunState.get_random_boss_relics(3)
	_gold_label.visible = offer.gold > 0
	_gold_label.text = "+%d Gold" % offer.gold
	if offer.has("relic"):
		var rid: String = offer.relic
		Compendium.mark_relic(rid)
		var relic := _relic_choice(rid, false)
		relic.pressed.connect(func():
			if offer.get("relics_claimed", false):
				return
			offer.relics_claimed = true
			RunState.add_relic(rid)
			AudioManager.play("buff")
			relic.disabled = true
		)
		_rewards_vbox.add_child(relic)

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
	_card_section.visible = offer.has("cards")
	if _card_section.visible:
		for card in offer.cards:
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
					_keyword_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size, 1)
				else:
					_keyword_tooltip.hide_tooltip()
			)
			_cards_row.add_child(cw)
			if card.rarity in ["rare", "legendary"] and saved.is_empty():
				cw.modulate = Color(2.0, 1.75, 0.75, 0.25)
				cw.create_tween().tween_property(cw, "modulate", Color.WHITE, 0.65)

	# Boss Relic picker (if boss & not final act)
	_boss_section.visible = offer.has("boss")
	if _boss_section.visible:
		for rid in offer.boss:
			Compendium.mark_relic(rid)
			var btn := _relic_choice(rid, true)
			btn.pressed.connect(func():
				RunState.add_relic(rid)
				AudioManager.play("buff")
				offer.erase("boss")
				_boss_section.visible = false
				_update_footer()
			)
			_boss_relic_row.add_child(btn)
	_update_footer()

# The whole illustration and caption form one keyboard-focusable choice.
func _relic_choice(rid: String, boss: bool) -> Button:
	var data: Dictionary = GameData.RELICS[rid]
	var btn := Button.new()
	btn.disabled = not boss and offer.get("relics_claimed", false)
	btn.set_meta("relic_id", rid)
	btn.accessibility_name = ("Choose " if boss else "Claim ") + str(data.name)
	btn.accessibility_description = data.desc
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(270, 150) if boss else Vector2(522, 74)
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
	var row: BoxContainer = VBoxContainer.new() if boss else HBoxContainer.new()
	row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	row.alignment = BoxContainer.ALIGNMENT_BEGIN if boss else BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 1 if boss else 14)
	btn.add_child(row)
	var art := UITheme.make_icon("relics", rid, 66 if boss else 60)
	if (boss or data.rarity == "rare") and DisplayServer.get_name() != "headless":
		var pool := UITheme.wash(Color(data.color, 0.34))
		pool.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		pool.offset_left = -100
		pool.offset_right = 100
		pool.offset_top = 43
		pool.offset_bottom = 78
		btn.add_child(pool)
		btn.move_child(pool, 0)
		# Deterministic drift avoids consuming the deck shuffle RNG.
		for i in 10:
			var mote := ColorRect.new()
			mote.size = Vector2(2, 2)
			mote.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mote.color = UITheme.COL_GOLD
			mote.modulate.a = 0
			var start := Vector2((135 if boss else 46) + (i * 37 % 89) - 44, 54)
			btn.add_child(mote)
			var drift := mote.create_tween().set_loops()
			drift.tween_interval(i * 0.12)
			drift.tween_property(mote, "position", start + Vector2(7, -36 - i * 2), 1.45).from(start)
			drift.parallel().tween_property(mote, "modulate:a", 0.76, 0.4)
			drift.parallel().tween_property(mote, "modulate:a", 0.0, 1.05).set_delay(0.4)
	row.add_child(art)
	UITheme.illuminate(btn, art)
	if not btn.disabled:
		btn.pressed.connect(func(): _collect(art, rid))
	var caption := VBoxContainer.new()
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.add_theme_constant_override("separation", 2)
	row.add_child(caption)
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if boss else HORIZONTAL_ALIGNMENT_LEFT
	title.text = data.name
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	caption.add_child(title)
	var detail := Label.new()
	detail.horizontal_alignment = title.horizontal_alignment
	detail.text = data.desc
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 13)
	detail.add_theme_color_override("font_color", UITheme.COL_TEXT)
	caption.add_child(detail)
	if not boss:
		var claim := Label.new()
		claim.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		claim.add_theme_font_size_override("font_size", 15)
		row.add_child(claim)
		var update_claim := func():
			claim.text = "✓ Claimed" if btn.disabled else "Claim  →"
			claim.add_theme_color_override("font_color", UITheme.COL_EMERALD if btn.disabled else UITheme.COL_GOLD)
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if btn.disabled else Control.CURSOR_POINTING_HAND
		update_claim.call()
		btn.pressed.connect(update_claim, CONNECT_DEFERRED)
	return btn

func _collect(art: TextureRect, rid: String) -> void:
	var ghost := UITheme.make_icon("relics", rid, 20)
	ghost.size = Vector2(60,60)
	ghost.pivot_offset = ghost.size * 0.5
	ghost.z_index = 100
	get_parent().add_child(ghost)
	ghost.global_position = art.global_position + art.size * 0.5 - ghost.pivot_offset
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

func _finish_card_choice() -> void:
	_keyword_tooltip.hide_tooltip()
	offer.erase("cards")
	_card_section.hide()
	_update_footer()

func _update_footer() -> void:
	_skip_card_btn.visible = _card_section.visible
	_skip_relic_btn.visible = not _card_section.visible and _boss_section.visible
	_continue_btn.visible = not _card_section.visible and not _boss_section.visible

func _add_claim_button(label_txt: String, icon_cat: String, icon_id: String, col: Color, tip_txt: String, on_claim: Callable) -> void:
	var btn := Button.new()
	btn.text = label_txt
	UITheme.set_btn_icon(btn, icon_cat, icon_id, 32)
	btn.tooltip_text = tip_txt
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(310, 34)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 15)
	btn.flat = true
	btn.add_theme_color_override("font_color", col.lightened(0.45))
	btn.add_theme_color_override("font_hover_color", UITheme.COL_GOLD)
	btn.disabled = offer.get(icon_cat + "_claimed", false)
	if btn.disabled:
		btn.text = "✓  Claimed"
	btn.pressed.connect(func():
		if offer.get(icon_cat + "_claimed", false):
			return
		offer[icon_cat + "_claimed"] = true
		on_claim.call()
		btn.disabled = true
		btn.text = "✓  Claimed"
	)
	_rewards_vbox.add_child(btn)
