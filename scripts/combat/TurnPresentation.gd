extends Label

# The turn cue sits in the strip between the relics and the fighters' intents.
var _subtitle := Label.new()
var _motion: Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_color_override("font_outline_color", Color("210f09"))
	add_theme_constant_override("outline_size", 6)
	_subtitle.mouse_filter = MOUSE_FILTER_IGNORE
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 16)
	_subtitle.add_theme_color_override("font_color", Color("fff1c8"))
	_subtitle.add_theme_color_override("font_outline_color", Color("200e08"))
	_subtitle.add_theme_constant_override("outline_size", 5)
	add_child(_subtitle)
	hide()

func present(words: String, number: int, duration: float) -> void:
	if _motion: _motion.kill()
	var phase := words in ["YOUR TURN", "ENEMY TURN", "EXTRA TURN"]
	var tint := Color("ff9067") if words == "ENEMY TURN" else Color("ffdc78")
	text = words
	add_theme_color_override("font_color", tint)
	add_theme_font_size_override("font_size", 30 if phase else 38)
	reset_size()
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP if phase else PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	if phase:
		position.y = 88
		_subtitle.text = "—  Turn %d  —" % number
		_subtitle.reset_size()
		_subtitle.position = Vector2((size.x - _subtitle.size.x) * 0.5, size.y - 3)
	_subtitle.visible = phase
	pivot_offset = size * 0.5
	show()
	modulate = Color.WHITE
	scale = Vector2.ONE
	_motion = create_tween()
	if phase:
		_motion.tween_property(self, "scale", Vector2.ONE, 0.16).from(Vector2.ONE * 0.83).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion.parallel().tween_property(self, "modulate:a", 1.0, 0.09).from(0.0)
		_motion.tween_interval(0.32)
	elif duration > 1.0:
		_motion.tween_property(self, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_motion.tween_interval(duration)
	else:
		_motion.tween_interval(duration)
	_motion.tween_property(self, "modulate:a", 0.0, 0.22 if phase else 0.30)
	_motion.tween_callback(hide)

# Parent the ring to the meter so the opening combat layout can settle while it
# animates. The arcs and sparks use fixed angles and never roll gameplay RNG.
class Refill extends Node2D:
	var progress := 0.0

	func _process(delta: float) -> void:
		progress += delta / 0.48
		if progress >= 1.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - progress
		var radius := 37.0 + 18.0 * (1.0 - fade * fade)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(1, 0.51, 0.08, fade * 0.45), 10 * fade, true)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(1, 0.87, 0.27, fade), 3 * fade, true)
		for i in 12:
			var dir := Vector2.from_angle(i * TAU / 12 + progress * 0.34)
			var tip := radius + (7 + i % 3 * 4) * progress
			draw_line(dir * tip, dir * (tip + 8 * fade), Color(1, 0.78, 0.28, fade), 2.5 * fade, true)
