class_name DeckViewerModal
extends ColorRect

var _title_label: Label
var _grid: GridContainer
var _cards: Array
var _filters: Array[OptionButton] = []
var _tooltip: KeywordTooltip
var _heading: String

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
		panel.custom_minimum_size = Vector2(minf(1440, size.x - 72), size.y - 64)
	resized.connect(fit_panel)
	fit_panel.call()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	hdr.add_child(_title_label)

	var close_btn := Button.new()
	close_btn.text = "✕ Close"
	close_btn.custom_minimum_size = Vector2(100, 36)
	UITheme.style_button(close_btn, UITheme.COL_CRIMSON)
	close_btn.pressed.connect(func():
		AudioManager.play("click")
		visible = false
	)
	hdr.add_child(close_btn)

	var filters := HBoxContainer.new()
	vbox.add_child(filters)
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
	var scroll := ScrollContainer.new()
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): _tooltip.hide_tooltip())
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scroll.resized.connect(func():
		_grid.columns = maxi(1, floori((scroll.size.x - 10) / (CardWidget.COLLECTION_WIDTH + 12)))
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
	var shown := _cards.filter(_matches)
	if _filters[0].selected > 0:
		shown.sort_custom(func(a, b): return _sort_key(a) < _sort_key(b))
	_title_label.text = "%s   ·   %d of %d cards" % [_heading, shown.size(), _cards.size()]
	for card in shown:
		var cw := CardWidget.new()
		cw.hover_lift = false
		cw.setup(card)
		cw.set_card_width(CardWidget.COLLECTION_WIDTH)
		cw.card_hovered.connect(func(w, hovered):
			if hovered:
				_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size)
			else:
				_tooltip.hide_tooltip()
		)
		_grid.add_child(cw)
