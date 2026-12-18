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
	veil.color = Color(0.08, 0.05, 0.06, 0.75)
	add_child(veil)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_top = 94
	vbox.offset_left = 28
	vbox.offset_right = -28
	vbox.offset_bottom = -16
	vbox.add_theme_constant_override("separation", 7)
	add_child(vbox)

	var hdr_row := HBoxContainer.new()
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_row.add_theme_constant_override("separation", 10)
	hdr_row.add_child(UITheme.make_icon("map", "shop", 32))
	var hdr := Label.new()
	hdr.text = "Savanna Merchant"
	hdr.add_theme_font_size_override("font_size", 25)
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
	resized.connect(func():
		var width := _shop_card_width()
		for slot in _cards_row.get_children():
			for child in slot.get_children():
				if child is CardWidget:
					child.set_card_width(width)
	)

	_items_row = HBoxContainer.new()
	_items_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_items_row.add_theme_constant_override("separation", 12)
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

func _shop_card_width() -> int:
	return clampi(roundi(size.y * 0.237), 170, 177)

func open_shop() -> void:
	_removed_here = false
	_pending_remove_idx = -1
	_confirm_modal.visible = false
	_keyword_tooltip.hide_tooltip()
	_remove_panel.visible = false
	_cards_row.visible = true
	_items_row.visible = true
	_price_entries.clear()
	_status_label.text = ""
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
		slot.add_theme_constant_override("separation", 1)

		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.set_card_width(_shop_card_width())
		slot.add_child(cw)

		var pbtn := Button.new()
		pbtn.text = str(price) + ("   −50%" if is_sale else "")
		pbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pbtn.custom_minimum_size.x = 102 if is_sale else 62
		pbtn.add_theme_font_size_override("font_size", 15)
		UITheme.set_btn_icon(pbtn, "ui", "gold", 18)
		var entry := {"btn": pbtn, "price": price, "accent": UITheme.COL_GOLD, "sold": false}
		_price_entries.append(entry)
		var buy_fn := func():
			if RunState.spend_gold(price):
				RunState.add_card_to_deck(card)
				AudioManager.play("gold")
				cw.modulate = Color(0.35, 0.35, 0.35, 0.30)
				entry["sold"] = true
				pbtn.disabled = true
				pbtn.icon = null
				pbtn.text = "Sold"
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

	var relic_shelf := _shelf("RELICS")
	var potion_shelf := _shelf("POTIONS")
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
		var rentry := _merchandise("relics", rid, rdata, price)
		var btn: Button = rentry.btn
		btn.pressed.connect(func():
			if RunState.spend_gold(price):
				RunState.add_relic(rid)
				AudioManager.play("gold")
				_sold(rentry)
				_status_label.text = "Bought Relic: %s!" % rdata["name"]
				_refresh_affordability()
			else:
				_status_label.text = "Not enough Gold!"
		)
		relic_shelf.add_child(btn)

	# 2 Potions
	for _i in range(2):
		var pid := RunState.get_random_potion()
		Compendium.mark_potion(pid)
		var pdata: Dictionary = GameData.POTIONS[pid]
		var price := 52 + RunState.rng.randi_range(-4, 10)
		var pentry := _merchandise("potions", pid, pdata, price)
		var btn: Button = pentry.btn
		btn.pressed.connect(func():
			if RunState.potions.size() >= RunState.max_potions:
				_status_label.text = "Potion belt is full (max %d)!" % RunState.max_potions
				return
			if RunState.spend_gold(price):
				RunState.add_potion(pid)
				AudioManager.play("potion")
				_sold(pentry)
				_status_label.text = "Bought Potion: %s!" % pdata["name"]
				_refresh_affordability()
			else:
				_status_label.text = "Not enough Gold!"
		)
		potion_shelf.add_child(btn)

	_refresh_affordability()

func _shelf(title: String) -> HBoxContainer:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 5)
	_items_row.add_child(group)
	var caption := HBoxContainer.new()
	caption.add_theme_constant_override("separation", 14)
	group.add_child(caption)
	for side in 2:
		var line := ColorRect.new()
		line.color = Color(UITheme.COL_GOLD_DIM, 0.55)
		line.custom_minimum_size = Vector2(0,1)
		line.size_flags_horizontal = SIZE_EXPAND_FILL
		line.size_flags_vertical = SIZE_SHRINK_CENTER
		caption.add_child(line)
		if side == 0:
			caption.add_child(UITheme.inscription(title, 12, UITheme.COL_GOLD))
	var shelf := HBoxContainer.new()
	shelf.add_theme_constant_override("separation", 4)
	group.add_child(shelf)
	return shelf

func _merchandise(category: String, id: String, data: Dictionary, price: int) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(201, 100)
	btn.tooltip_text = data.name + "\n" + data.desc
	btn.accessibility_name = "%s, %d gold" % [data.name, price]
	UITheme.style_button(btn)
	var stack := VBoxContainer.new()
	stack.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_theme_constant_override("separation", 2)
	btn.add_child(stack)
	var art := UITheme.make_icon(category, id, 52)
	stack.add_child(art)
	UITheme.illuminate(btn, art)
	var name_label := UITheme.inscription(data.name, 14, UITheme.COL_TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(name_label)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(UITheme.make_icon("ui", "gold", 18))
	var amount := UITheme.inscription(str(price), 15, UITheme.COL_GOLD)
	line.add_child(amount)
	stack.add_child(line)
	var entry := {"category":category, "id":id, "price":price, "art":art, "amount":amount,
			"btn":btn, "sold":false, "stack":stack}
	_price_entries.append(entry)
	return entry

func _sold(entry: Dictionary) -> void:
	entry.sold = true
	entry.btn.disabled = true
	entry.stack.hide()
	entry.btn.text = "Sold"
	entry.btn.tooltip_text = ""
	entry.btn.accessibility_name = "Sold"

func _refresh_affordability() -> void:
	for e in _price_entries:
		if e["sold"]:
			continue
		var b: Button = e["btn"]
		var can_afford: bool = RunState.gold >= int(e["price"])
		var tint := UITheme.COL_GOLD if can_afford else Color("f28b76")
		if e.has("art"):
			e.art.self_modulate = Color.WHITE if can_afford else Color(0.72,0.72,0.72,0.82)
			e.amount.add_theme_color_override("font_color", tint)
		else:
			UITheme.style_button(b, tint)
			b.add_theme_color_override("font_color", tint)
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
		cw.hover_lift = false
		cw.set_card_width(CardWidget.COLLECTION_WIDTH)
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
