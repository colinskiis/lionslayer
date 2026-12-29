class_name TargetingArrow
extends Control

# Muted while searching, crimson and gold on a valid target.

var active: bool = false
var origin: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var is_valid_target: bool = false
var preview_text: String = ""

var _flow := 0.0

func _process(delta: float) -> void:
	_flow = fmod(_flow + delta * (3.8 if is_valid_target else 2.2), 1.0)
	queue_redraw()

func _ready() -> void:
	set_process(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 90
	visible = false

func start_aiming(from_global_pos: Vector2) -> void:
	active = true
	_flow = 0.0
	set_process(true)
	visible = true
	origin = get_global_transform().affine_inverse() * from_global_pos
	target_pos = get_local_mouse_position()
	is_valid_target = false
	preview_text = ""
	queue_redraw()

func stop_aiming() -> void:
	active = false
	set_process(false)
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
	# A near-vertical aim must not double back past the pointer.
	var arc_h := minf(absf(p2.x - p0.x) * 0.42, 182.0)
	var p1 := Vector2(mid.x, maxf(0, mid.y - arc_h))

	var col_main := Color(1.0, 0.28, 0.20, 0.96) if is_valid_target else Color(0.74, 0.72, 0.68, 0.52)
	var col_outline := Color(0.22, 0.04, 0.02, 0.92) if is_valid_target else Color(0.12, 0.11, 0.12, 0.45)
	var col_glow := Color(1.0, 0.78, 0.28, 0.85) if is_valid_target else Color(0.85, 0.84, 0.80, 0.35)

	# Leave room for the head and fade in the tail so the flow loops smoothly.
	var steps := maxf(1.0, dist / 21.0)
	for i in ceili(steps):
		var t := (i + _flow) / steps
		if t >= 1.0:
			break
		var pt := _bezier(p0, p1, p2, t)
		var fade := minf(1.0, minf(pt.distance_to(p0) / 22.0, (pt.distance_to(p2) - 22.0) / 14.0))
		if fade <= 0.01:
			continue
		var dir := (p1 - p0).lerp(p2 - p1, t).normalized()
		var wing := dir.orthogonal() * lerpf(4.0, 8.4, t)
		var tail := pt - dir * 4
		var chevron := PackedVector2Array([tail + wing, pt + dir * 3, tail - wing])
		draw_polyline(chevron, Color(col_outline, col_outline.a * fade), 7, true)
		var ink := col_main.lerp(col_glow, t * t * 0.7)
		draw_polyline(chevron, Color(ink, ink.a * fade), 3.5, true)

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
		var rect := Rect2(p2 + Vector2(17, -txt_size.y - 28), txt_size + Vector2(16, 10))
		if rect.end.x > size.x - 5:
			rect.position.x = p2.x - rect.size.x - 17
		if rect.position.y < 5:
			rect.position.y = p2.y + 18
		rect.position = rect.position.clamp(Vector2(5, 5), (size - rect.size - Vector2(5, 5)).max(Vector2(5, 5)))
		var box_pos := rect.position + Vector2(8, font.get_ascent(fsize) + 5)
		draw_rect(rect, Color(0.10, 0.04, 0.04, 0.92), true)
		draw_rect(rect, Color(1.0, 0.78, 0.28, 0.95), false, 2.0)
		draw_string(font, box_pos, preview_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1.0, 0.92, 0.72))

func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * p0 + 2.0 * u * t * p1 + t * t * p2
