extends Control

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

func clear() -> void:
	if visible: AudioManager.set_fusion_hover(false)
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
