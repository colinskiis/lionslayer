extends DeckViewerModal

signal confirmed(indices: Array)

var selected: Array[int] = []
var required := 1
var verb := ""
var _summary: Label
var _confirm: Button

func _ready() -> void:
	vertical_margin = 12
	super()
	_vbox.add_theme_constant_override("separation", 7)
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	_close_btn.text = "← Back to event"
	_close_btn.custom_minimum_size.x = 170
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 24)
	_vbox.add_child(footer)
	_summary = UITheme.inscription("", 16, UITheme.COL_TEXT)
	_summary.size_flags_horizontal = SIZE_EXPAND_FILL
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_summary)
	_confirm = Button.new()
	_confirm.custom_minimum_size = Vector2(254, 42)
	UITheme.style_button(_confirm)
	_confirm.pressed.connect(func():
		if visible and selected.size() == required:
			_tooltip.hide_tooltip()
			hide()
			confirmed.emit(selected.duplicate())
	)
	footer.add_child(_confirm)

func open(action: String, count: int, cost: String) -> void:
	verb = action
	deck_change = -1 if verb == "Remove" else (1 if verb == "Duplicate" else 0)
	preview_upgrade = verb == "Upgrade"
	required = count
	selected.clear()
	_scroll.scroll_vertical = 0
	var title := "Choose two cards to upgrade" if count == 2 else "Choose a card to " + verb.to_lower()
	var labels := {"Remove":"Confirm removal", "Transform":"Confirm transformation", "Duplicate":"Confirm copy", "Upgrade":"Confirm upgrade"}
	_confirm.text = labels[verb] + cost + "  →"
	show_cards(title, RunState.deck)
	_update_selection()

func _matches(card: Dictionary) -> bool:
	return eligible(card) and super(card)

func eligible(card: Dictionary) -> bool:
	return verb != "Upgrade" or (card.has("upgrade") and not card.get("upgraded", false))

func _configure_card(widget: CardWidget, index: int) -> void:
	widget.set_meta("deck_index", index)
	widget.set_selected(index in selected)
	widget.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	widget.focus_mode = FOCUS_ALL
	widget.accessibility_name = GameData.get_card_display_name(widget.card_data)
	widget.card_clicked.connect(func(_w): _toggle(index))
	widget.gui_input.connect(func(event):
		if event.is_action_pressed("ui_accept"):
			widget.accept_event()
			_toggle(index)
	)

func _toggle(index: int) -> void:
	if not visible:
		return
	AudioManager.play("click")
	_tooltip.hide_tooltip()
	if index in selected:
		selected.erase(index)
	else:
		if selected.size() == required:
			selected.pop_front()
		selected.append(index)
	_update_selection()

func _update_selection() -> void:
	for widget in _grid.get_children():
		widget.set_selected(widget.get_meta("deck_index") in selected)
	_confirm.disabled = selected.size() != required
	var names := PackedStringArray()
	for index in selected:
		names.append(GameData.get_card_display_name(_cards[index]))
	var info := "Select a card above" if names.is_empty() else " + ".join(names)
	if required == 2:
		info = "%d / 2    " % selected.size() + info
	if verb == "Transform":
		info += "    →    A different random card"
	elif verb == "Remove":
		info += "    ·    Permanent removal"
	if not selected.is_empty() and RunState.hero_id == "anteater":
		var value := RunState._card_deck_hp(_cards[selected[0]])
		var change := deck_change * value
		if verb == "Transform":
			change = int(GameData.HEROES[RunState.hero_id].deck_card_hp) - value
		if change != 0:
			info += "    ·    %s%d Max HP" % ["+" if change > 0 else "", change]
	_summary.text = info
	_summary.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM if selected.is_empty() else UITheme.COL_GOLD)
