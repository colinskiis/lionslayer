extends Control

signal confirmed

var slots: Array = []
var ingredients: Array = []
var preview := CardWidget.new()
var accept := Button.new()
var cancel := Button.new()
var _dialog := ColorRect.new()
var _rim := UITheme.make_panel_style(Color.TRANSPARENT, UITheme.COL_GOLD, 12)
var _target_transform := Transform2D.IDENTITY
var _phase := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 110
	hide()
	_rim.set_border_width_all(2)
	_rim.shadow_offset = Vector2.ZERO
	_dialog.color = Color("090610c9")
	add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dialog.hide()
	var center := CenterContainer.new()
	_dialog.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 16)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "Merge cards?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	stack.add_child(title)
	preview.hover_lift = false
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	preview.size_flags_horizontal = SIZE_SHRINK_CENTER
	stack.add_child(preview)
	var buttons := HBoxContainer.new()
	stack.add_child(buttons)
	for button: Button in [cancel, accept]:
		button.custom_minimum_size = Vector2(120, 42)
		buttons.add_child(button)
	cancel.text = "Cancel"
	accept.text = "Merge"
	UITheme.style_button(cancel, UITheme.COL_TEXT_DIM)
	UITheme.style_button(accept, UITheme.COL_GOLD)
	cancel.pressed.connect(clear)
	accept.pressed.connect(func(): confirmed.emit())

func present(pair: Array, hand: Array, result: Dictionary) -> void:
	clear()
	slots = pair
	ingredients = [hand[pair[0]], hand[pair[1]]]
	preview.setup(result)
	preview.set_card_width(218)
	_dialog.show()
	show()
	queue_redraw()

func is_current(hand: Array) -> bool:
	for i in slots.size():
		if slots[i] >= hand.size() or not is_same(ingredients[i], hand[slots[i]]):
			return false
	return true

func clear() -> void:
	if visible and not _dialog.visible:
		AudioManager.set_fusion_hover(false)
	_dialog.hide()
	slots = []
	ingredients = []
	hide()

func _exit_tree() -> void:
	clear()

# Draw in the target's own coordinates so the pulse follows the tilted fan.
func highlight(target: CardWidget, ghost: CardWidget, delta: float) -> void:
	if not visible:
		_phase = 0.0
		AudioManager.set_fusion_hover(true)
		show()
	_phase += delta * TAU / 1.2
	var center := target.get_global_transform() * (target.size * 0.5)
	var offset := Vector2(12, -32 + 5 * sin(_phase))
	ghost.position = ghost.position.lerp(center + offset - ghost.get_parent().global_position - ghost.pivot_offset, minf(1.0, delta * 25))
	ghost.rotation = lerpf(ghost.rotation, target.rotation, minf(1.0, delta * 18))
	ghost.scale = Vector2.ONE * (1.03 + 0.025 * cos(_phase))
	_target_transform = get_global_transform().affine_inverse() * target.get_global_transform()
	queue_redraw()

func _draw() -> void:
	if _dialog.visible: return
	draw_set_transform_matrix(_target_transform)
	var pulse := 0.5 + 0.5 * cos(_phase)
	_rim.border_color = UITheme.COL_GOLD.lerp(Color("fff5bf"), pulse)
	_rim.shadow_color = Color(UITheme.COL_GOLD, 0.26 + 0.23 * pulse)
	_rim.shadow_size = roundi(10 + 9 * pulse)
	var frame := Rect2(Vector2.ZERO, CardWidget.BASE_SIZE).grow(3 + 2 * pulse)
	draw_style_box(_rim, frame)
	for i in 2:
		var x := frame.position.x if i == 0 else frame.end.x
		var y := frame.get_center().y + (1 if i == 0 else -1) * 94 * sin(_phase)
		var p := Vector2(x, y)
		draw_circle(p, 7, Color(UITheme.COL_GOLD, 0.4))
		draw_circle(p, 3, Color("fff5bf"))
