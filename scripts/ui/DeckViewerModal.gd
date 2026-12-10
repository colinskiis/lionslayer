class_name DeckViewerModal
extends ColorRect

var _title_label: Label
var _grid: GridContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.02, 0.03, 0.85)
	visible = false
	z_index = 100

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1040, 580)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 14, 3))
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

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)

func show_cards(title: String, cards: Array) -> void:
	_title_label.text = "%s (%d Cards)" % [title, cards.size()]
	for c in _grid.get_children():
		c.queue_free()
	for card in cards:
		var cw := CardWidget.new()
		cw.hover_lift = false
		cw.setup(card, -1, -1, true)
		_grid.add_child(cw)
	visible = true
