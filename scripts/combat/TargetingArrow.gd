class_name TargetingArrow
extends Control

# Slay-the-Spire style curved segmented targeting arrow.
# Desaturated muted color when aiming in open air; lights up vibrant crimson-gold over a valid target.

var active: bool = false
var origin: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var is_valid_target: bool = false
var preview_text: String = ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 90
	visible = false

func start_aiming(from_global_pos: Vector2) -> void:
	active = true
	visible = true
	origin = from_global_pos - global_position
	target_pos = get_local_mouse_position()
	is_valid_target = false
	preview_text = ""
	queue_redraw()

func stop_aiming() -> void:
	active = false
	visible = false
	is_valid_target = false
	preview_text = ""
	queue_redraw()

func update_aim(global_pointer: Vector2, valid: bool, dmg_text: String = "") -> void:
	if not active:
		return
	target_pos = get_global_transform().affine_inverse() * global_pointer
	is_valid_target = valid
	preview_text = dmg_text
	queue_redraw()

func _draw() -> void:
	if not active:
		return
	var p0 := origin
	var p2 := target_pos
	var mid := (p0 + p2) * 0.5
	var dist := p0.distance_to(p2)
	# Arc upward like Slay the Spire
	var arc_h := clampf(dist * 0.28, 40.0, 170.0)
	var p1 := Vector2(mid.x, minf(p0.y, p2.y) - arc_h)

	var col_main := Color(1.0, 0.28, 0.20, 0.96) if is_valid_target else Color(0.74, 0.72, 0.68, 0.52)
	var col_outline := Color(0.22, 0.04, 0.02, 0.92) if is_valid_target else Color(0.12, 0.11, 0.12, 0.45)
	var col_glow := Color(1.0, 0.78, 0.28, 0.85) if is_valid_target else Color(0.85, 0.84, 0.80, 0.35)

	var steps := 18
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var pt := _bezier(p0, p1, p2, t)
		var next_pt := _bezier(p0, p1, p2, minf(1.0, t + 0.03))
		var dir := (next_pt - pt).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var seg_len := lerpf(7.0, 12.0, t)
		var seg_w := lerpf(4.5, 8.5, t)
		var poly := PackedVector2Array([
			pt - dir * seg_len * 0.5 + perp * seg_w,
			pt + dir * seg_len * 0.5 + perp * (seg_w * 0.75),
			pt + dir * seg_len * 0.5 - perp * (seg_w * 0.75),
			pt - dir * seg_len * 0.5 - perp * seg_w,
		])
		draw_colored_polygon(poly, col_outline)
		var inner := PackedVector2Array([
			pt - dir * (seg_len * 0.38) + perp * (seg_w * 0.72),
			pt + dir * (seg_len * 0.38) + perp * (seg_w * 0.52),
			pt + dir * (seg_len * 0.38) - perp * (seg_w * 0.52),
			pt - dir * (seg_len * 0.38) - perp * (seg_w * 0.72),
		])
		draw_colored_polygon(inner, col_main)

	# Arrowhead at cursor
	var prev_pt := _bezier(p0, p1, p2, 0.94)
	var head_dir := (p2 - prev_pt).normalized()
	if head_dir.length() < 0.01:
		head_dir = Vector2.UP
	var head_perp := Vector2(-head_dir.y, head_dir.x)
	var tip := p2 + head_dir * 6.0
	var base := p2 - head_dir * 22.0
	var head_outer := PackedVector2Array([
		tip + head_dir * 3.0,
		base + head_perp * 18.0,
		base + head_dir * 5.0,
		base - head_perp * 18.0,
	])
	var head_inner := PackedVector2Array([
		tip,
		base + head_perp * 13.0,
		base + head_dir * 6.0,
		base - head_perp * 13.0,
	])
	draw_colored_polygon(head_outer, col_outline)
	draw_colored_polygon(head_inner, col_glow if is_valid_target else col_main)

	# Optional live damage preview badge near cursor when over a valid target
	if is_valid_target and preview_text != "":
		var font := ThemeDB.fallback_font
		var fsize := 16
		var txt_size := font.get_string_size(preview_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var box_pos := p2 + Vector2(18, -28)
		if box_pos.x + txt_size.x + 10 > get_viewport_rect().size.x:
			box_pos.x = p2.x - txt_size.x - 20
		var rect := Rect2(box_pos - Vector2(8, txt_size.y + 4), txt_size + Vector2(16, 10))
		draw_rect(rect, Color(0.10, 0.04, 0.04, 0.92), true)
		draw_rect(rect, Color(1.0, 0.78, 0.28, 0.95), false, 2.0)
		draw_string(font, box_pos, preview_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1.0, 0.92, 0.72))

func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * p0 + 2.0 * u * t * p1 + t * t * p2
