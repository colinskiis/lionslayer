extends Node2D

# Work in the card parent's coordinates. The hand pivots at the bottom,
# whereas the flying copies and rewards pivot around their centres.
var _card: Control
var _from: Vector2
var _to: Vector2
var _arc: float
var _tint: Color
var _progress := 0.0
var _motion: Tween

static func fly(widget: Control, start: Vector2, finish: Vector2, lift: float, duration: float,
		end_scale: float, end_rotation: float, tint := Color("ffd16b"), delay := 0.0) -> Tween:
	var trail := new()
	trail._card = widget
	trail._from = start
	trail._to = finish
	trail._arc = lift
	trail._tint = tint
	trail.show_behind_parent = true
	widget.add_child(trail)
	var move := widget.create_tween()
	trail._motion = move
	var step := trail._advance.bind(widget.scale.x, end_scale, widget.rotation, end_rotation)
	step.call(0.0)
	if delay > 0.0: move.tween_interval(delay)
	move.tween_method(step, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_callback(trail.queue_free)
	return move

func _point(t: float) -> Vector2:
	return _from.lerp(_to, t) + Vector2.UP * (4.0 * t * (1.0 - t) * _arc)

func _advance(t: float, start_scale: float, end_scale: float, start_rot: float, end_rot: float) -> void:
	_progress = t
	_card.rotation = lerpf(start_rot, end_rot, t)
	_card.scale = Vector2.ONE * lerpf(start_scale, end_scale, t)
	var offset := (_card.size * 0.5 - _card.pivot_offset) * _card.scale
	_card.position = _point(t) - _card.pivot_offset - offset.rotated(_card.rotation)
	queue_redraw()

func _process(_delta: float) -> void:
	# A layout change can interrupt a draw before its last callback.
	if not _motion.is_valid(): queue_free()

func _draw() -> void:
	if _progress <= 0.0: return
	draw_set_transform_matrix(_card.get_transform().affine_inverse())
	var fade := minf(1.0, (1.0 - _progress) * 5.0)
	var tail := maxf(0.0, _progress - 0.52)
	var prev := _point(tail)
	for i in range(1, 15):
		var f := i / 14.0
		var p := _point(lerpf(tail, _progress, f))
		var strength := f * fade
		draw_line(prev, p, Color(_tint, 0.21 * strength), 16 * f, true)
		draw_line(prev, p, Color(_tint, 0.9 * strength), 5 * f, true)
		# Fixed spacing keeps presentation independent of the deck RNG.
		if i % 2 == 1:
			var spark := p + Vector2(sin(i * 7.0), cos(i * 5.0)) * (8.0 + 15.0 * (1.0 - f))
			draw_circle(spark, 1.0 + f, Color(_tint, strength))
		prev = p
