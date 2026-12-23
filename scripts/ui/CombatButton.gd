extends Button

# The artwork, count and caption share a single hit area.
var _pile := ""
var _count := 0
var _emblem: Texture2D
var _back := StyleBoxFlat.new()
var _inset := StyleBoxFlat.new()
var _resting: StyleBoxFlat

func _init() -> void:
	# Above cards in flight (85), below deck and settings overlays.
	z_index = 86
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	add_theme_color_override("font_color", Color("fff3d3"))
	add_theme_color_override("font_hover_color", Color.WHITE)
	add_theme_color_override("font_pressed_color", Color.WHITE)
	add_theme_color_override("font_disabled_color", Color("d2c8bc"))
	add_theme_color_override("font_outline_color", Color("2c1010"))
	add_theme_constant_override("outline_size", 4)

func _surface(fill: Color, rim: Color, depth: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(2)
	style.border_width_bottom = depth
	style.set_corner_radius_all(13)
	style.set_content_margin_all(4)
	style.shadow_color = Color(0,0,0,.65)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0,3)
	return style

func _finish(fill: Color, rim: Color) -> void:
	_resting = _surface(fill, rim, 5)
	add_theme_stylebox_override("normal", _resting)
	add_theme_stylebox_override("hover", _surface(fill.lightened(.15), Color("ffe6a5"), 5))
	add_theme_stylebox_override("pressed", _surface(fill.darkened(.2), Color("ffdf8e"), 2))
	add_theme_stylebox_override("disabled", _surface(Color("393137"), Color("84716b"), 4))
	var focus := _surface(Color.TRANSPARENT, Color("fff3cd"), 2)
	focus.shadow_size = 0
	add_theme_stylebox_override("focus", focus)

func setup_turn() -> void:
	custom_minimum_size = Vector2(140, 64)
	text = "END TURN"
	tooltip_text = "End your turn (E or Space)"
	add_theme_font_size_override("font_size", 19)
	_finish(Color("a12f1b"), Color("ecaf57"))

var _undo_bar: ColorRect
var _countdown: Tween

func set_cancel(ready: bool, countdown: bool) -> void:
	if ready != (text == "CANCEL"):
		text = "CANCEL" if ready else "END TURN"
		tooltip_text = "Keep playing (E or Space)" if ready else "End your turn (E or Space)"
		_finish(Color("13716a") if ready else Color("a12f1b"), Color("77efd2") if ready else Color("ecaf57"))
	if ready and countdown:
		if _countdown: return
		if not _undo_bar:
			_undo_bar = ColorRect.new()
			_undo_bar.mouse_filter = MOUSE_FILTER_IGNORE
			_undo_bar.color = Color("a5ffe4")
			add_child(_undo_bar)
		_undo_bar.position = Vector2(12, size.y - 13)
		_undo_bar.size = Vector2(size.x - 24, 3)
		_undo_bar.show()
		_countdown = create_tween()
		_countdown.tween_property(_undo_bar, "size:x", 0.0, 1.0)
	elif _countdown:
		_countdown.kill()
		_countdown = null
		_undo_bar.hide()

func highlight_turn(on: bool) -> void:
	if text == "CANCEL": return
	_resting.bg_color = Color("b94710") if on else Color("a12f1b")
	_resting.border_color = Color("ffe38a") if on else Color("ecaf57")
	_resting.shadow_color = Color("ffb429ae") if on else Color(0,0,0,.65)
	_resting.shadow_size = 12 if on else 6

func setup_pile(discard: bool) -> void:
	_pile = "Discard" if discard else "Draw"
	tooltip_text = "View discard pile (S)" if discard else "View draw pile (A)"
	custom_minimum_size = Vector2(140, 100)
	_finish(Color("312037") if discard else Color("102e39"), Color("ca995d"))
	_emblem = UITheme.icon("map", "boss")
	_back.bg_color = Color("703954") if discard else Color("195368")
	_back.border_color = Color("ffdb95")
	_back.set_border_width_all(2)
	_back.set_corner_radius_all(4)
	_back.shadow_color = Color("120b12ce")
	_back.shadow_size = 3
	_back.shadow_offset = Vector2(0,2)
	_inset.draw_center = false
	_inset.border_color = Color("d29a59")
	_inset.set_border_width_all(1)
	_inset.set_corner_radius_all(2)
	set_count(0)

func set_count(value: int) -> void:
	_count = value
	accessibility_name = "%s pile, %d cards" % [_pile, value]
	queue_redraw()

func _draw() -> void:
	if _pile.is_empty():
		return
	var font := get_theme_font("font")
	var center := Vector2(size.x / 2, 37)
	var discard := _pile == "Discard"
	# Slight offsets and rotations make the two stacks distinct even without color.
	for i in 4:
		var offset := Vector2((i - 1.5) * 2, (1.5 - i) * 2)
		var angle := 0.0
		if discard:
			offset = [Vector2(-11,2), Vector2(10,1), Vector2(-3,-1), Vector2(1,0)][i]
			angle = deg_to_rad([-17,14,-8,6][i])
		draw_set_transform(center + offset, angle)
		draw_style_box(_back, Rect2(-19,-25,38,50))
		draw_style_box(_inset, Rect2(-15,-21,30,42))
		if i == 3:
			draw_texture_rect(_emblem, Rect2(-15,-16,30,32), false)
	draw_set_transform(Vector2.ZERO)
	var badge := center + Vector2(29,14)
	draw_circle(badge, 17, Color("f4ca7b"), true, -1, true)
	draw_circle(badge, 15, Color("170f19"), true, -1, true)
	draw_string(font, badge + Vector2(-20,6), str(_count), HORIZONTAL_ALIGNMENT_CENTER, 40, 17, Color.WHITE)
	draw_string(font, Vector2(0,86), _pile, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color("fff1d5"))
