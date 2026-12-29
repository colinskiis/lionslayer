class_name ShopScreen
extends Control

signal finished

const PICKUP_SIZE := Vector2(52, 46)
const PICKUP_GAP := 6
const CLAW_PRICE := 200
const CABINET := Vector2(1280, 630)
var _scene := preload("res://scripts/screens/MarketScene.gd").new()
var _shade := ColorRect.new()
var _browse_btn := Button.new()
var _back_btn := Button.new()
var _wares: Label
var _award := TextureRect.new()
var _machine := Control.new()
var _stock := Control.new()
var _cards_row := HBoxContainer.new()
var _items_row := HBoxContainer.new()
var _claw := preload("res://scripts/ui/RelicClaw.gd").new()
var _lever := preload("res://scripts/ui/ShopLever.gd").new()
var _pull_btn := Button.new()
var _claw_btn := Button.new()
var _leave_btn := Button.new()
var _remove_btn := Button.new()
var _remove_panel: PanelContainer
var _remove_grid: GridContainer
var _status_label: Label
var _receipt: Label
var _collected := []
var _tray := ScrollContainer.new()
var _pickups := HBoxContainer.new()
var _delivery := TextureRect.new()
var _confirm_modal: CardConfirmModal
var _keyword_tooltip: KeywordTooltip
var _pending_remove_idx := -1
var _removed_here := false
var _price_entries: Array = []
var _selected := {}
var _busy := false
var _drop: Tween

func _place(parent: Control, node: Control, x: int, y: int, w: int, h: int) -> void:
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)

func _label(words: String, px: int, x: int, y: int, w: int, h: int, tint := UITheme.COL_GOLD) -> Label:
	var label := UITheme.inscription(words, px, tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(_machine, label, x,y,w,h)
	return label

func _key(btn: Button, color: Color, lit := false) -> void:
	UITheme.style_button(btn, color)
	var style := UITheme.make_panel_style(color.darkened(.65 if lit else .85), color, 9, 1)
	style.set_content_margin_all(3)
	style.border_color = color if lit else color.darkened(.28)
	style.set_border_width_all(2 if lit else 1)
	style.border_width_bottom = 4
	style.shadow_size = 5
	if lit:
		style.shadow_color = Color(color, .65)
	btn.add_theme_stylebox_override("normal", style)
	var disabled := style.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("221b18")
	disabled.border_color = Color("715b46")
	disabled.shadow_size = 0
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_disabled_color", Color("ac9783"))
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = color.darkened(.58)
	hover.border_color = color.lightened(.35)
	for state in ["hover","focus","pressed"]:
		btn.add_theme_stylebox_override(state, hover)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = UITheme.load_tex("res://assets/art/market/hearth.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(_scene)
	_scene.keeper.pressed.connect(_browse)
	_scene.counter.pressed.connect(_browse)
	_place(_scene, _browse_btn, 742,591,166,48)
	_key(_browse_btn, UITheme.COL_GOLD, true)
	_browse_btn.text = "Browse"
	_browse_btn.pressed.connect(_browse)
	_claw.scale = Vector2.ONE * .5
	_place(_scene, _claw, 1056,363,236,172)
	_claw.mouse_filter = MOUSE_FILTER_IGNORE
	_place(_scene, _claw_btn, 1047,595,136,40)
	_key(_claw_btn, Color("dfb376"))
	_claw_btn.text = "Claw"
	UITheme.set_btn_icon(_claw_btn, "ui", "gold", 18)
	_claw_btn.pressed.connect(_play_claw)
	_scene.cabinet.pressed.connect(_play_claw)
	_award.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_award.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(_scene, _award, 0,0,72,72)
	_place(_scene, _leave_btn, 52,636,194,44)
	_key(_leave_btn, UITheme.COL_GOLD)
	_leave_btn.text = "Leave Shop  →"
	_leave_btn.pressed.connect(func():
		if not _busy:
			AudioManager.play("click")
			finished.emit()
	)

	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color("08060bdd")
	add_child(_machine)
	_machine.size = CABINET
	_machine.mouse_filter = MOUSE_FILTER_IGNORE
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("15282b"), Color("c48741"), 24, 4))
	_place(_machine, panel, 335,6,910,620)
	_wares = _label("", 26, 560, 28, 460, 48)
	_place(_machine, _back_btn, 367,30,153,44)
	_key(_back_btn, UITheme.COL_GOLD)
	_back_btn.text = "← Back"
	_back_btn.pressed.connect(back_from_stock)
	resized.connect(_resize_cabinet)
	_resize_cabinet()
	_set_browsing(false)

	_place(_machine, _stock, 0,0,1280,465)
	_stock.mouse_filter = MOUSE_FILTER_IGNORE
	for row in [_cards_row, _items_row]:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
	_place(_stock, _cards_row, 370, 100, 822, 259)
	_place(_stock, _items_row, 370, 359, 822, 100)
	_build_tray()
	_place(_machine, _remove_btn, 930, 546, 214, 42)
	_key(_remove_btn, Color("fcaa82"))
	_remove_btn.add_theme_font_size_override("font_size", 15)
	_remove_btn.pressed.connect(func():
		if not close_card_picker():
			_on_open_remove()
	)
	_place(_machine, _pull_btn, 930, 482, 214, 42)
	_key(_pull_btn, UITheme.COL_GOLD, true)
	var idle := UITheme.make_panel_style(Color("24180f"), UITheme.COL_GOLD, 9)
	idle.set_content_margin_all(3)
	_pull_btn.add_theme_stylebox_override("disabled", idle)
	_pull_btn.add_theme_color_override("font_disabled_color", Color("c7a775"))
	_pull_btn.pressed.connect(_vend)
	_place(_machine, _lever, 1152, 484, 60, 105)
	_lever.pressed.connect(_vend)
	_delivery.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_delivery.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_delivery.mouse_filter = MOUSE_FILTER_IGNORE
	_place(_machine, _delivery, 0, 0, 60, 60)
	# Card removal panel (hidden until clicked)
	_remove_panel = PanelContainer.new()
	_remove_panel.visible = false
	_remove_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_remove_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_CRIMSON, 10, 2))
	_place(_machine, _remove_panel, 364, 96, 833, 366)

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
	_remove_grid.columns = 4
	_remove_grid.add_theme_constant_override("h_separation", 10)
	_remove_grid.add_theme_constant_override("v_separation", 10)
	rscroll.add_child(_remove_grid)
	rscroll.get_v_scroll_bar().value_changed.connect(func(_v): _keyword_tooltip.hide_tooltip())

	_confirm_modal = CardConfirmModal.new()
	_confirm_modal.confirmed.connect(_on_confirm_remove)
	_confirm_modal.cancelled.connect(func(): _pending_remove_idx = -1)
	add_child(_confirm_modal)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func _build_tray() -> void:
	var inset := Panel.new()
	var rim := UITheme.make_panel_style(Color("170f10"), Color("d99942"), 15)
	rim.border_color = Color("b87b32")
	rim.set_border_width_all(3)
	rim.border_width_bottom = 6
	inset.add_theme_stylebox_override("panel", rim)
	_place(_machine, inset, 396, 481, 488, 132)
	_label("◆   COLLECTION   ◆", 16, 410, 484, 460, 26)
	_tray.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tray.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_place(_machine, _tray, 410, 512, 460, 64)
	_pickups.size_flags_horizontal = SIZE_EXPAND_FILL
	_pickups.alignment = BoxContainer.ALIGNMENT_CENTER
	_pickups.add_theme_constant_override("separation", PICKUP_GAP)
	_tray.add_child(_pickups)
	_receipt = _label("", 15, 412, 523, 456, 34, Color("d3bda0"))
	_status_label = _label("", 16, 407, 576, 466, 28, UITheme.COL_TEXT)

func _pickup_info(item: Dictionary) -> Dictionary:
	if item.category == "cards":
		var card := GameData.make_card_instance(item.id, item.upgraded)
		return {"name": GameData.get_card_display_name(card), "desc": GameData.get_card_description(card),
			"icon": UITheme.load_tex(card.art)}
	var data: Dictionary = GameData.RELICS[item.id] if item.category == "relics" else GameData.POTIONS[item.id]
	return {"name": data.name, "desc": data.desc, "icon": UITheme.icon(item.category, item.id)}

func _show_pickup(info: Dictionary) -> void:
	_receipt.hide()
	var icon := TextureRect.new()
	icon.texture = info.icon
	icon.custom_minimum_size = PICKUP_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = MOUSE_FILTER_PASS
	icon.tooltip_text = info.name + "\n" + info.desc
	icon.accessibility_name = info.name
	_pickups.add_child(icon)
	_pickups.move_child(icon, 0)
	_tray.scroll_horizontal = 0

func _deliver(item: Dictionary, origin: Vector2) -> void:
	var info := _pickup_info(item)
	_delivery.texture = info.icon
	_delivery.position = origin - _delivery.size / 2
	_delivery.show()
	_status_label.text = "Dispensing…"
	_drop = create_tween()
	# Newest pickup occupies the leftmost slot of the centered row.
	_tray.scroll_horizontal = 0
	var offset := _pickups.get_child_count() * (PICKUP_SIZE.x + PICKUP_GAP) / 2
	var destination := _tray.position + _tray.size / 2 - _delivery.size / 2
	destination.x -= minf(offset, (_tray.size.x - PICKUP_SIZE.x) / 2)
	_drop.tween_property(_delivery, "position", destination, .42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_drop.tween_callback(func():
		AudioManager.play("gold")
		_delivery.hide()
		_show_pickup(info)
		_status_label.text = "Collected  •  " + info.name
		_busy = false
		_refresh_affordability()
	)

func _set_browsing(value: bool) -> void:
	_shade.visible = value
	_machine.visible = value
	_scene.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if value else Control.FOCUS_BEHAVIOR_INHERITED
	_scene.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if value else Control.MOUSE_BEHAVIOR_INHERITED

func _browse() -> void:
	if _busy or _machine.visible:
		return
	AudioManager.play("click")
	_set_browsing(true)
	_machine.modulate.a = 0
	create_tween().tween_property(_machine, "modulate:a", 1.0, .16)

func back_from_stock() -> bool:
	if not _machine.visible:
		return false
	if _busy or close_card_picker():
		return true
	_keyword_tooltip.hide_tooltip()
	_set_browsing(false)
	AudioManager.play("click")
	return true

func _resize_cabinet() -> void:
	var ratio := maxf(.01, minf(size.x / 940.0, (size.y - 90) / CABINET.y))
	_machine.scale = Vector2.ONE * ratio
	_machine.position = (size + Vector2(0,90)) / 2 - Vector2(790,315) * ratio
	var scale_factor := minf(size.x / 1280.0, size.y / 720.0)
	_scene.scale = Vector2.ONE * scale_factor
	_scene.position = (size - _scene.size * scale_factor) / 2

func _relic_pool() -> Array:
	return GameData.RELICS.keys().filter(func(id):
		return RunState.can_offer_relic(id, "shop") and GameData.RELICS[id].rarity in ["common","uncommon","rare"]
	)

func _new_stock() -> Array:
	var stock := []
	var cards := RunState.get_reward_cards(4 if RunState.slash_active() else 5, false)
	if RunState.slash_active():
		var ids := GameData.SLASH_CARDS.keys()
		cards.append(GameData.make_card_instance(ids[RunState.rng.randi_range(0, ids.size() - 1)]))
	var sale := RunState.rng.randi_range(0, maxi(0, cards.size()-1))
	for i in cards.size():
		var c: Dictionary = cards[i]
		var price := (48 if c.rarity == "common" else (78 if c.rarity == "uncommon" else 135)) + RunState.rng.randi_range(-6,8)
		stock.append({"category":"cards", "id":c.id, "upgraded":c.upgraded, "sale":i == sale,
			"price":int(price/2) if i == sale else price})
	var pool := _relic_pool()
	var featured := RunState.slash_relic_offer("shop")
	if featured != "":
		pool = pool.filter(func(id): return id not in GameData.SLASH_RELICS)
		pool.push_front(featured)
	for i in mini(2, pool.size()):
		var index := 0 if i == 0 and featured != "" else RunState.rng.randi_range(0, pool.size()-1)
		var id: String = pool.pop_at(index)
		var rarity: String = GameData.RELICS[id].rarity
		stock.append({"category":"relics", "id":id, "price":145 if rarity == "common" else (210 if rarity == "uncommon" else 270)})
	for i in 2:
		stock.append({"category":"potions", "id":RunState.get_random_potion(), "price":52 + RunState.rng.randi_range(-4,10)})
	return stock

func resume_info() -> Dictionary:
	var stock := []
	for entry in _price_entries:
		var item: Dictionary = entry.item.duplicate()
		item.sold = entry.sold
		stock.append(item)
	return {"screen":"shop", "removed":_removed_here, "stock":stock, "collected":_collected.duplicate(true)}

func open_shop(saved: Dictionary = {}) -> void:
	if _drop:
		_drop.kill()
	_claw.reset()
	_award.hide()
	_set_browsing(false)
	_scene.gather(RunState.hero_id, get_parent().get_node_or_null("Coop"), RunState.act_index)
	_wares.text = _scene.caption.text + "’s Wares"
	_busy = false
	_selected = {}
	_removed_here = saved.get("removed", false)
	_pending_remove_idx = -1
	_confirm_modal.hide()
	_keyword_tooltip.hide_tooltip()
	_remove_panel.hide()
	_stock.show()
	_delivery.hide()
	_receipt.text = "Purchases and claw prizes land here."
	_receipt.show()
	for icon in _pickups.get_children():
		_pickups.remove_child(icon)
		icon.queue_free()
	_collected = saved.get("collected", []).duplicate(true)
	for item in _collected:
		_show_pickup(_pickup_info(item))
	_status_label.text = "Choose an item, then pull the lever."
	_price_entries.clear()
	for row in [_cards_row, _items_row]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	var stock: Array = saved.stock if saved.has("stock") else _new_stock()
	for item in stock:
		if not RunState.slash_active() and (item.id in GameData.SLASH_CARDS or item.id in GameData.SLASH_RELICS):
			continue
		var entry := {"item":item, "category":item.category, "id":item.id, "price":int(item.price), "sold":false}
		_price_entries.append(entry)
		if item.category == "cards":
			_card_slot(entry)
		else:
			_item_slot(entry)
		entry.btn.pressed.connect(_select.bind(entry))
		if item.get("sold", false) or (item.category == "relics" and (RunState.has_relic(item.id) or item.id in RunState.blocked_party_relics)):
			_sold(entry)
	_refresh_affordability()

func _card_slot(e: Dictionary) -> void:
	var card := GameData.make_card_instance(e.id, e.item.upgraded)
	Compendium.mark_card(e.id)
	e.name = GameData.get_card_display_name(card)
	e.card = card
	var slot := VBoxContainer.new()
	slot.add_theme_constant_override("separation", 2)
	_cards_row.add_child(slot)
	var cw := CardWidget.new()
	cw.setup(card)
	cw.set_card_width(155)
	e.slot = slot
	e.widget = cw
	slot.add_child(cw)
	var btn := Button.new()
	e.btn = btn
	btn.text = str(e.price) + ("   −50%" if e.item.sale else "")
	btn.custom_minimum_size = Vector2(120,31)
	btn.size_flags_horizontal = SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 15)
	UITheme.set_btn_icon(btn, "ui", "gold", 18)
	slot.add_child(btn)
	cw.card_clicked.connect(func(_w): _select(e))
	cw.card_hovered.connect(func(w, hovered):
		if hovered and not e.sold:
			_keyword_tooltip.show_for_card(w, _cards_row, 1)
		else:
			_keyword_tooltip.hide_tooltip()
	)

func _item_slot(e: Dictionary) -> void:
	var data: Dictionary
	if e.category == "relics":
		Compendium.mark_relic(e.id)
		data = GameData.RELICS[e.id]
	else:
		Compendium.mark_potion(e.id)
		data = GameData.POTIONS[e.id]
	e.name = data.name
	var btn := Button.new()
	e.btn = btn
	_items_row.add_child(btn)
	btn.custom_minimum_size = Vector2(196, 96)
	btn.tooltip_text = data.name + "\n" + data.desc
	btn.accessibility_name = "%s, %d gold" % [data.name, e.price]
	var stack := VBoxContainer.new()
	e.slot = btn
	stack.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 0)
	btn.add_child(stack)
	var art := UITheme.make_icon(e.category, e.id, 47)
	stack.add_child(art)
	UITheme.illuminate(btn, art)
	var title := UITheme.inscription(data.name, 14, UITheme.COL_TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(title)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(UITheme.make_icon("ui","gold",18))
	e.amount = UITheme.inscription(str(e.price), 15, UITheme.COL_GOLD)
	line.add_child(e.amount)
	stack.add_child(line)

func _sold(e: Dictionary) -> void:
	e.sold = true
	e.btn.disabled = true
	# Keep the stock record for saved runs, but collapse the entire shelf slot.
	e.slot.hide()

func _select(e: Dictionary) -> void:
	if _busy or e.sold or _remove_panel.visible or not _machine.visible:
		return
	AudioManager.play("click")
	_selected = e
	_status_label.text = e.name + "   •   " + str(e.price) + " gold"
	if RunState.gold < e.price:
		_status_label.text = "Need %d more gold for %s." % [e.price - RunState.gold, e.name]
	elif e.category == "potions" and RunState.potions.size() >= RunState.max_potions:
		_status_label.text = "Potion belt is full."
	_refresh_affordability()

func _vend() -> void:
	if _busy or _selected.is_empty() or _remove_panel.visible or not _machine.visible:
		return
	var e := _selected
	if e.sold or (e.category == "relics" and RunState.has_relic(e.id)):
		return
	if e.category == "potions" and RunState.potions.size() >= RunState.max_potions:
		_status_label.text = "Potion belt is full."
		return
	if not RunState.spend_gold(e.price):
		_status_label.text = "Not enough gold."
		return
	var origin: Vector2 = _machine.get_global_transform().affine_inverse() * e.btn.get_global_rect().get_center()
	_busy = true
	_selected = {}
	_sold(e)
	_keyword_tooltip.hide_tooltip()
	match e.category:
		"cards": RunState.add_card_to_deck(e.card)
		"potions": RunState.add_potion(e.id)
		"relics": RunState.add_relic(e.id)
	_collected.append(e.item.duplicate())
	_refresh_affordability()
	AudioManager.play("card_discard")
	_deliver(e.item, origin)

func _play_claw() -> void:
	if _busy or _machine.visible:
		return
	var pool := _relic_pool()
	if pool.is_empty() or not RunState.spend_gold(CLAW_PRICE):
		return
	_busy = true
	_selected = {}
	var id: String = pool[RunState.rng.randi_range(0, pool.size()-1)]
	# Commit immediately so saving during the animation cannot lose the prize.
	RunState.add_relic(id)
	var prize := {"category":"relics", "id":id}
	_collected.append(prize)
	for e in _price_entries:
		if e.category == "relics" and e.id == id:
			_sold(e)
	_status_label.text = "The claw is moving…"
	_refresh_affordability()
	AudioManager.play("click")
	_award.hide()
	var info := _pickup_info(prize)
	_claw.grab(info.icon, func():
		AudioManager.play("buff")
		_award.texture = info.icon
		_award.tooltip_text = info.name + "\n" + info.desc
		_award.position = Vector2(1079,361)
		_award.show()
		_drop = create_tween()
		_drop.tween_property(_award,"position:y",251.0,.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_drop.tween_callback(func():
			_show_pickup(info)
			_status_label.text = "Collected  •  " + info.name
			_scene.speech.text = "You won " + info.name + "!"
			_busy = false
			_refresh_affordability()
		)
	)

func _refresh_affordability() -> void:
	for e in _price_entries:
		if e.sold:
			continue
		var tint := UITheme.COL_GOLD if RunState.gold >= e.price else Color("f28b76")
		if e.has("amount"):
			e.amount.add_theme_color_override("font_color", tint)
		var selected := is_same(e, _selected)
		var color := Color("72fff0") if selected else tint
		if e.item.get("sale",false) and not selected:
			color = Color("ff9550")
		_key(e.btn, color, selected)
		e.btn.add_theme_color_override("font_color", color.lightened(.22))
	var empty := _relic_pool().is_empty()
	_claw_btn.disabled = _busy or _remove_panel.visible or empty or RunState.gold < CLAW_PRICE
	_claw_btn.text = "Empty" if empty else "Claw  %d" % CLAW_PRICE
	_claw_btn.add_theme_color_override("font_disabled_color", Color("ffce99"))
	_claw_btn.tooltip_text = "No more relics." if empty else "Spend %d gold for a random relic." % CLAW_PRICE
	if not empty and RunState.gold < CLAW_PRICE:
		_claw_btn.tooltip_text = "Random relic  •  Need %d more gold." % (CLAW_PRICE - RunState.gold)
	_scene.cabinet.disabled = _claw_btn.disabled
	_scene.cabinet.accessibility_name = _claw_btn.tooltip_text
	_scene.cabinet.tooltip_text = _claw_btn.tooltip_text
	_scene.counter.disabled = _busy
	_leave_btn.disabled = _busy
	_browse_btn.disabled = _busy
	_scene.keeper.disabled = _busy
	_back_btn.disabled = _busy
	var can_buy: bool = not _busy and not _selected.is_empty() and RunState.gold >= _selected.price
	if can_buy and _selected.category == "potions":
		can_buy = RunState.potions.size() < RunState.max_potions
	_pull_btn.disabled = not can_buy
	_lever.disabled = not can_buy
	_lever.modulate = Color.WHITE if can_buy else Color(.72,.66,.66)
	_pull_btn.text = "Pull Lever" if _selected.is_empty() else "Buy  •  %d gold" % _selected.price
	_update_remove_btn()
	if _busy:
		_remove_btn.disabled = true

func _update_remove_btn() -> void:
	if _remove_panel.visible:
		_remove_btn.disabled = false
		_remove_btn.text = "← Back to Shop"
		return
	_remove_btn.disabled = _removed_here or RunState.gold < RunState.card_remove_cost
	_remove_btn.text = "✓ Card Removed" if _removed_here else "Remove a Card (%d g)" % RunState.card_remove_cost
	UITheme.set_btn_icon(_remove_btn, "map", "rest", 20)

func _on_open_remove() -> void:
	if _busy or _removed_here or RunState.gold < RunState.card_remove_cost:
		return
	_stock.hide()
	_selected = {}
	_status_label.text = "Choose a card to remove."
	_remove_panel.visible = true
	_refresh_affordability()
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
				_keyword_tooltip.show_for_card(w, _remove_grid.get_parent(), -1)
			else:
				_keyword_tooltip.hide_tooltip()
		)
		_remove_grid.add_child(cw)

func close_card_picker() -> bool:
	if not _remove_panel.visible:
		return false
	_keyword_tooltip.hide_tooltip()
	_remove_panel.hide()
	_stock.show()
	_status_label.text = "Choose an item, then pull the lever."
	_refresh_affordability()
	AudioManager.play("click")
	return true

func _on_confirm_remove() -> void:
	if _removed_here or _busy or _pending_remove_idx < 0 or _pending_remove_idx >= RunState.deck.size():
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
		_stock.show()
		_status_label.text = "Removed %s from your deck!" % cname
		_refresh_affordability()
