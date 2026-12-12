class_name ShopScreen
extends Control

signal finished

var _cards_row: HBoxContainer
var _items_row: HBoxContainer
var _remove_btn: Button
var _remove_panel: PanelContainer
var _remove_grid: GridContainer
var _status_label: Label
var _confirm_modal: CardConfirmModal
var _keyword_tooltip: KeywordTooltip
var _pending_remove_idx: int = -1
var _removed_here: bool = false
var _price_entries: Array = [] # [{btn: Button, price: int, accent: Color, sold: bool}]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = UITheme.load_tex(GameData.ART_BG + "campfire_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.08, 0.05, 0.06, 0.84)
	add_child(veil)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_top = 94
	vbox.offset_left = 28
	vbox.offset_right = -28
	vbox.offset_bottom = -16
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var hdr_row := HBoxContainer.new()
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_row.add_theme_constant_override("separation", 10)
	hdr_row.add_child(UITheme.make_icon("map", "shop", 32))
	var hdr := Label.new()
	hdr.text = "SAVANNA MERCHANT"
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", UITheme.COL_GOLD)
	hdr_row.add_child(hdr)
	vbox.add_child(hdr_row)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	vbox.add_child(_status_label)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 14)
	vbox.add_child(_cards_row)

	_items_row = HBoxContainer.new()
	_items_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_items_row.add_theme_constant_override("separation", 16)
	vbox.add_child(_items_row)

	# Card removal panel (hidden until clicked)
	_remove_panel = PanelContainer.new()
	_remove_panel.visible = false
	_remove_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_remove_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_CRIMSON, 10, 2))
	vbox.add_child(_remove_panel)

	var rv := VBoxContainer.new()
	_remove_panel.add_child(rv)
	var rhdr := Label.new()
	rhdr.text = "Choose a Card to Permanently Remove from your Deck:"
	rhdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rhdr.add_theme_font_size_override("font_size", 15)
	rhdr.add_theme_color_override("font_color", UITheme.COL_CRIMSON)
	rv.add_child(rhdr)

	var rscroll := ScrollContainer.new()
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(rscroll)

	_remove_grid = GridContainer.new()
	_remove_grid.columns = 6
	_remove_grid.add_theme_constant_override("h_separation", 10)
	_remove_grid.add_theme_constant_override("v_separation", 10)
	rscroll.add_child(_remove_grid)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 24)
	vbox.add_child(footer)

	_remove_btn = Button.new()
	_remove_btn.custom_minimum_size = Vector2(240, 44)
	UITheme.style_button(_remove_btn, UITheme.COL_CRIMSON)
	_remove_btn.pressed.connect(func():
		if not close_card_picker():
			_on_open_remove()
	)
	footer.add_child(_remove_btn)

	var leave_btn := Button.new()
	leave_btn.text = "Leave Shop →"
	leave_btn.custom_minimum_size = Vector2(200, 44)
	UITheme.style_button(leave_btn, UITheme.COL_GOLD)
	leave_btn.pressed.connect(func():
		AudioManager.play("click")
		finished.emit()
	)
	footer.add_child(leave_btn)

	_confirm_modal = CardConfirmModal.new()
	_confirm_modal.confirmed.connect(_on_confirm_remove)
	_confirm_modal.cancelled.connect(func(): _pending_remove_idx = -1)
	add_child(_confirm_modal)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func open_shop() -> void:
	_removed_here = false
	_pending_remove_idx = -1
	_confirm_modal.visible = false
	_keyword_tooltip.hide_tooltip()
	_remove_panel.visible = false
	_cards_row.visible = true
	_items_row.visible = true
	_price_entries.clear()
	_status_label.text = "Click any card, relic, or potion to buy it."
	_update_remove_btn()

	for c in _cards_row.get_children(): c.queue_free()
	for c in _items_row.get_children(): c.queue_free()

	# 5 Cards for sale (1 random card gets a 50% OFF SALE tag like Slay the Spire!)
	var shop_cards := RunState.get_reward_cards(5, false)
	var sale_idx := RunState.rng.randi() % maxi(1, shop_cards.size())
	for ci in range(shop_cards.size()):
		var card: Dictionary = shop_cards[ci]
		Compendium.mark_card(str(card.get("id", "")))
		var price := 48 if card["rarity"] == "common" else (78 if card["rarity"] == "uncommon" else 135)
		price += RunState.rng.randi_range(-6, 8)
		var is_sale := (ci == sale_idx)
		if is_sale:
			price = maxi(15, int(price / 2))
		var slot := VBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 5)

		if is_sale:
			var sale_lbl := Label.new()
			sale_lbl.text = "50% OFF SALE!"
			sale_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sale_lbl.add_theme_font_size_override("font_size", 12)
			sale_lbl.add_theme_color_override("font_color", Color(1.0, 0.30, 0.25))
			slot.add_child(sale_lbl)
		else:
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(0, 17)
			slot.add_child(sp)

		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		slot.add_child(cw)

		var pbtn := Button.new()
		pbtn.text = "%d g" % price
		UITheme.set_btn_icon(pbtn, "ui", "gold", 16)
		var entry := {"btn": pbtn, "price": price, "accent": UITheme.COL_GOLD, "sold": false}
		_price_entries.append(entry)
		var buy_fn := func():
			if RunState.spend_gold(price):
				RunState.add_card_to_deck(card)
				AudioManager.play("gold")
				cw.modulate = Color(0.35, 0.35, 0.35, 0.45)
				entry["sold"] = true
				pbtn.disabled = true
				pbtn.text = "✓ SOLD"
				_status_label.text = "Purchased %s!" % GameData.get_card_display_name(card)
				_refresh_affordability()
			else:
				_status_label.text = "Not enough Gold!"
		pbtn.pressed.connect(buy_fn)
		cw.card_clicked.connect(func(_w): if not pbtn.disabled: buy_fn.call())
		cw.card_hovered.connect(func(w, hov):
			if hov and not pbtn.disabled:
				_keyword_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size, 1)
			else:
				_keyword_tooltip.hide_tooltip()
		)
		slot.add_child(pbtn)
		_cards_row.add_child(slot)

	# 2 Relics
	var used_relics: Array = []
	for _i in range(2):
		var rid := RunState.get_random_unowned_relic(["common", "uncommon", "rare"])
		if used_relics.has(rid):
			continue
		used_relics.append(rid)
		Compendium.mark_relic(rid)
		var rdata: Dictionary = GameData.RELICS[rid]
		var price := 145 if rdata["rarity"] == "common" else (210 if rdata["rarity"] == "uncommon" else 270)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 74)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = "[RELIC] %s (%dg)\n%s" % [rdata["name"], price, rdata["desc"]]
		UITheme.set_btn_icon(btn, "relics", rid, 28)
		btn.add_theme_font_size_override("font_size", 11)
		var rentry := {"btn": btn, "price": price, "accent": rdata["color"], "sold": false}
		_price_entries.append(rentry)
		btn.pressed.connect(func():
			if RunState.spend_gold(price):
				RunState.add_relic(rid)
				AudioManager.play("gold")
				rentry["sold"] = true
				btn.disabled = true
				btn.text = "✓ SOLD"
				_status_label.text = "Bought Relic: %s!" % rdata["name"]
				_refresh_affordability()
			else:
				_status_label.text = "Not enough Gold!"
		)
		_items_row.add_child(btn)

	# 2 Potions
	for _i in range(2):
		var pid := RunState.get_random_potion()
		Compendium.mark_potion(pid)
		var pdata: Dictionary = GameData.POTIONS[pid]
		var price := 52 + RunState.rng.randi_range(-4, 10)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(205, 74)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.text = "[POTION] %s (%dg)\n%s" % [pdata["name"], price, pdata["desc"]]
		UITheme.set_btn_icon(btn, "potions", pid, 28)
		btn.add_theme_font_size_override("font_size", 11)
		var pentry := {"btn": btn, "price": price, "accent": pdata["color"], "sold": false}
		_price_entries.append(pentry)
		btn.pressed.connect(func():
			if RunState.potions.size() >= RunState.max_potions:
				_status_label.text = "Potion belt is full (max %d)!" % RunState.max_potions
				return
			if RunState.spend_gold(price):
				RunState.add_potion(pid)
				AudioManager.play("potion")
				pentry["sold"] = true
				btn.disabled = true
				btn.text = "✓ SOLD"
				_status_label.text = "Bought Potion: %s!" % pdata["name"]
				_refresh_affordability()
			else:
				_status_label.text = "Not enough Gold!"
		)
		_items_row.add_child(btn)

	_refresh_affordability()

func _refresh_affordability() -> void:
	for e in _price_entries:
		if e["sold"]:
			continue
		var b: Button = e["btn"]
		var can_afford: bool = RunState.gold >= int(e["price"])
		UITheme.style_button(b, e["accent"] if can_afford else UITheme.COL_CRIMSON)
		b.add_theme_color_override("font_color", UITheme.COL_TEXT if can_afford else Color(1.0, 0.32, 0.28))
	_update_remove_btn()

func _update_remove_btn() -> void:
	if _remove_panel.visible:
		_remove_btn.disabled = false
		_remove_btn.text = "← Back to Shop"
		return
	_remove_btn.disabled = _removed_here or RunState.gold < RunState.card_remove_cost
	_remove_btn.text = "✓ Card Removed" if _removed_here else "Remove a Card (%d g)" % RunState.card_remove_cost
	UITheme.set_btn_icon(_remove_btn, "map", "rest", 20)

func _on_open_remove() -> void:
	if _removed_here or RunState.gold < RunState.card_remove_cost:
		return
	_cards_row.visible = false
	_items_row.visible = false
	_remove_panel.visible = true
	_update_remove_btn()
	for c in _remove_grid.get_children():
		c.queue_free()
	for i in range(RunState.deck.size()):
		var card: Dictionary = RunState.deck[i]
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		var idx := i
		cw.card_clicked.connect(func(_w):
			AudioManager.play("click")
			_keyword_tooltip.hide_tooltip()
			_pending_remove_idx = idx
			_confirm_modal.open_remove_preview(RunState.deck[idx], RunState.card_remove_cost)
		)
		cw.card_hovered.connect(func(w, hov):
			if hov:
				_keyword_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size, -1)
			else:
				_keyword_tooltip.hide_tooltip()
		)
		_remove_grid.add_child(cw)

func close_card_picker() -> bool:
	if not _remove_panel.visible:
		return false
	_keyword_tooltip.hide_tooltip()
	_remove_panel.hide()
	_cards_row.show()
	_items_row.show()
	_update_remove_btn()
	AudioManager.play("click")
	return true

func _on_confirm_remove() -> void:
	if _pending_remove_idx < 0 or _pending_remove_idx >= RunState.deck.size():
		return
	var idx := _pending_remove_idx
	_pending_remove_idx = -1
	if RunState.spend_gold(RunState.card_remove_cost):
		var cname := GameData.get_card_display_name(RunState.deck[idx])
		RunState.remove_card_from_deck(idx)
		RunState.card_remove_cost += 25
		_removed_here = true
		AudioManager.play("gold")
		_remove_panel.visible = false
		_cards_row.visible = true
		_items_row.visible = true
		_status_label.text = "Removed %s from your deck!" % cname
		_refresh_affordability()
