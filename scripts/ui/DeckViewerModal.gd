class_name DeckViewerModal
extends ColorRect

var _title_label: Label
var _grid: GridContainer
var _cards: Array
var _filters: Array[OptionButton] = []
var _tooltip: KeywordTooltip
var _heading: String
var vertical_margin := 32
var deck_change := 0
var preview_upgrade := false
var _vbox: VBoxContainer
var _close_btn: Button
var _scroll: ScrollContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.02, 0.03, 0.98)
	visible = false
	z_index = 100

	UITheme.backdrop(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	var fit_panel := func():
		panel.custom_minimum_size = Vector2(minf(1440, size.x - 72), size.y - 2 * vertical_margin)
	resized.connect(fit_panel)
	fit_panel.call()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 12)
	panel.add_child(_vbox)

	var hdr := HBoxContainer.new()
	_vbox.add_child(hdr)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	hdr.add_child(_title_label)

	_close_btn = Button.new()
	_close_btn.text = "✕ Close"
	_close_btn.custom_minimum_size = Vector2(100, 36)
	UITheme.style_button(_close_btn, UITheme.COL_CRIMSON)
	_close_btn.pressed.connect(func():
		AudioManager.play("click")
		visible = false
	)
	hdr.add_child(_close_btn)

	var filters := HBoxContainer.new()
	_vbox.add_child(filters)
	for caption in ["Sort", "Mechanic", "Cost", "Type"]:
		var label := Label.new()
		label.text = caption
		filters.add_child(label)
		var choice := OptionButton.new()
		choice.custom_minimum_size.x = 160
		choice.item_selected.connect(func(_i): _render())
		filters.add_child(choice)
		_filters.append(choice)
	_tooltip = KeywordTooltip.new()
	add_child(_tooltip)
	_scroll = ScrollContainer.new()
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v): _tooltip.hide_tooltip())
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vbox.add_child(_scroll)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_scroll.resized.connect(func():
		_grid.columns = maxi(1, floori((_scroll.size.x - 10) / (CardWidget.COLLECTION_WIDTH + 12)))
	)

func show_cards(title: String, cards: Array) -> void:
	_cards = cards.duplicate()
	_heading = title
	var options := [["Original", "Name", "Cost", "Type", "Mechanic"], [], [], []]
	for card in _cards:
		for tag in GameData.mechanic_tags(card):
			if not options[1].has(tag):
				options[1].append(tag)
		for i in [2, 3]:
			var value := _value(card, i)
			if not options[i].has(value):
				options[i].append(value)
	for i in range(4):
		_filters[i].clear()
		if i > 0:
			options[i].sort()
			_filters[i].add_item("All")
		for item in options[i]:
			_filters[i].add_item(item)
		_filters[i].select(0)
	_render()
	visible = true

func _value(card: Dictionary, i: int) -> String:
	if i == 2:
		if card.has("x_damage") or card.has("x_block"): return "X"
		return "Unplayable" if int(card.cost) < 0 else str(int(card.cost))
	return str(card.type).capitalize()

func _matches(card: Dictionary) -> bool:
	if _filters[1].selected > 0 and not GameData.mechanic_tags(card).has(_filters[1].text):
		return false
	for i in [2, 3]:
		if _filters[i].selected > 0 and _value(card, i) != _filters[i].text:
			return false
	return true

func _sort_key(card: Dictionary) -> String:
	match _filters[0].selected:
		2, 3: return _value(card, _filters[0].selected)
		4: return ", ".join(GameData.mechanic_tags(card))
	return GameData.get_card_display_name(card)

func _render() -> void:
	_tooltip.hide_tooltip()
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	# Preserve deck positions across sorting, filtering and identical copies.
	var shown := range(_cards.size()).filter(func(i): return _matches(_cards[i]))
	if _filters[0].selected > 0:
		shown.sort_custom(func(a, b): return _sort_key(_cards[a]) < _sort_key(_cards[b]))
	_title_label.text = "%s   ·   %d of %d cards" % [_heading, shown.size(), _cards.size()]
	for i in shown:
		var card: Dictionary = _cards[i]
		var cw := CardWidget.new()
		cw.hover_lift = false
		cw.setup(card)
		cw.set_card_width(CardWidget.COLLECTION_WIDTH)
		cw.card_hovered.connect(func(w, hovered):
			if hovered:
				_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size, deck_change, preview_upgrade)
			else:
				_tooltip.hide_tooltip()
		)
		_grid.add_child(cw)
		_configure_card(cw, i)

func _configure_card(_widget: CardWidget, _index: int) -> void:
	pass
