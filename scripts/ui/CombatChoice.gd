extends ColorRect

const Flow = preload("res://scripts/combat/CardFlow.gd")
var last := 0
var row := HBoxContainer.new()
var heading := Label.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("090715c9")
	z_index = 110
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",18)
	center.add_child(stack)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size",26)
	heading.add_theme_color_override("font_color",UITheme.COL_GOLD)
	stack.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0,265)
	stack.add_child(scroll)
	row.add_theme_constant_override("separation",12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(row)
	resized.connect(func(): scroll.custom_minimum_size.x = size.x * 0.94)
	scroll.custom_minimum_size.x = size.x * 0.94

func present(fight) -> void:
	var kind := Flow.pick(fight)
	var source: Array = fight.exhaust_pile if kind == "play_exhaust" else fight.hand
	var sig := hash([kind,source,fight._guardian_state.choices])
	if visible and last == sig: return
	last = sig
	show()
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	heading.text = Flow.LABELS[kind]
	if kind == "play_exhaust": heading.text += "  ·  Targets lowest HP"
	for i in Flow.options(fight,kind):
		var widget := CardWidget.new()
		widget.hover_lift = false
		widget.setup(source[i])
		var column := VBoxContainer.new()
		row.add_child(column)
		column.add_child(widget)
		var btn := Button.new()
		btn.text = "Combine pair" if kind == "compress" else "Choose"
		btn.custom_minimum_size.y = 32
		btn.pressed.connect(fight._choose_card.bind(i))
		widget.card_clicked.connect(func(_w): fight._choose_card(i))
		column.add_child(btn)
