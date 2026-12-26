extends ColorRect

signal accepted

@onready var _tooltip := KeywordTooltip.new()
var _title: Label
var _subtitle: Label
var _cards: HBoxContainer
var accept: Button

func _ready() -> void:
	hide()
	z_index = 100
	color = Color("100b0bee")
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UITheme.backdrop(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",18)
	center.add_child(column)
	_title = UITheme.inscription("",30,UITheme.COL_GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_subtitle = UITheme.inscription("",17,UITheme.COL_TEXT)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_subtitle)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation",18)
	column.add_child(_cards)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation",32)
	column.add_child(actions)
	var back := Button.new()
	back.text = "← Blessings"
	UITheme.style_button(back)
	back.custom_minimum_size = Vector2(170,54)
	back.pressed.connect(hide)
	actions.add_child(back)
	accept = Button.new()
	accept.custom_minimum_size = Vector2(308,54)
	UITheme.style_button(accept,UITheme.COL_EMERALD)
	accept.pressed.connect(func():
		if visible:
			hide()
			accepted.emit())
	actions.add_child(accept)
	add_child(_tooltip)

func open(cards: Array, relic_name: String) -> void:
	var main: Dictionary = cards.front()
	_title.text = "%s  ·  %s" % [main.giver,relic_name]
	_subtitle.text = "Add this legendary card to your deck."
	if main.id == "ancient_seed":
		_subtitle.text = "Take the seed. It grows into its next form every five plays, even across fights."
	elif main.has("summon"):
		_subtitle.text = "Only %s joins your deck. It creates the other cards during combat." % main.name
	var gain := RunState.living_deck_gain()
	accept.text = "Take " + relic_name + ("  ·  +%d Max HP" % gain if gain > 0 else "") + "  →"
	_tooltip.hide_tooltip()
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for card in cards:
		var widget := CardWidget.new()
		widget.hover_lift = false
		widget.setup(card)
		widget.set_card_width(222 if cards.size()==5 else 250)
		widget.card_hovered.connect(func(w,hovered):
			if hovered: _tooltip.show_for_card(w.card_data,w.get_global_rect(),get_viewport_rect().size)
			else: _tooltip.hide_tooltip())
		_cards.add_child(widget)
	show()
	accept.grab_focus()
