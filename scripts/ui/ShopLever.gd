extends Button

# A click or keyboard activation pulls the handle. Dragging it down works too.
var pull := 0.0:
	set(value):
		pull = clampf(value, 0, 1)
		queue_redraw()
var _start := 0.0
var _dragging := false
var _spring: Tween

func _ready() -> void:
	flat = true
	for state in ["normal","hover","pressed","disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	accessibility_name = "Pull lever to buy the selected item"
	tooltip_text = "Click or drag down to buy"
	button_down.connect(func():
		if _spring:
			_spring.kill()
		pull = 0
	)
	button_up.connect(func():
		_dragging = false
		if pull >= .8:
			_finish_drag.call_deferred()
		_spring = create_tween()
		_spring.tween_property(self, "pull", 1.0, .09)
		_spring.tween_property(self, "pull", 0.0, .26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)

func _finish_drag() -> void:
	# Normal releases inside the button already fired and locked the lever.
	if not disabled:
		pressed.emit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not disabled:
		_start = event.position.y
		_dragging = true
	if event is InputEventMouseMotion and _dragging:
		pull = (event.position.y - _start) / 62

func _draw() -> void:
	var pivot := Vector2(size.x / 2, size.y / 2)
	var knob := pivot + Vector2(0, lerpf(-34, 34, pull))
	for side in [-1, 1]:
		var cap := pivot + Vector2(0, side * 35)
		draw_circle(cap, 13, Color("b57639"))
		draw_circle(cap, 10, Color("140f16"))
	draw_line(pivot - Vector2(0,36), pivot + Vector2(0,36), Color("b57639"), 26)
	draw_line(pivot - Vector2(0,35), pivot + Vector2(0,35), Color("140f16"), 21)
	draw_circle(pivot, 16, Color("50251b"))
	draw_circle(pivot, 13, Color("eeb556"))
	draw_circle(pivot, 10, Color("452a25"))
	draw_line(pivot, knob, Color("845436"), 12)
	draw_line(pivot, knob, Color("fff4c1"), 6)
	draw_circle(knob, 21, Color("401420"), true, -1, true)
	draw_circle(knob, 20, Color("eba146"), false, 1.8, true)
	draw_circle(knob, 18, Color("ad1923"))
	draw_circle(knob - Vector2(1,3), 14, Color("fb4828"))
	draw_circle(knob - Vector2(5,8), 5, Color("ffddb0"))
