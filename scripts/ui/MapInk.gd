extends Control

# Points use map coordinates so marks follow the route while scrolling.
var party = null
var votes := {}
var portraits := []
var pointers := {}
var highlight := ""
var chant := ""
var pointer_time := 0
var mode := ""
var drawing := false
var buttons := {}
const RADIUS := 10.0
var last_point := Vector2.ZERO
var hovering := false
var hint := Label.new()

func setup(map_panel: Control) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	map_panel.add_child(bar)
	var tips := {"pen":"Draw on the map", "eraser":"Erase under the cursor", "paper":"Clear all drawings"}
	for tool in tips:
		var btn := Button.new()
		btn.name = tool.capitalize()
		btn.custom_minimum_size = Vector2(44, 40)
		btn.tooltip_text = tips[tool]
		btn.focus_mode = FOCUS_NONE
		btn.icon = load("res://assets/art/icons/ui/map_" + tool + ".svg")
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_constant_override("icon_max_width", 24)
		btn.pressed.connect(select.bind(tool))
		buttons[tool] = btn
		bar.add_child(btn)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	bar.add_child(hint)
	mouse_entered.connect(func():
		hovering = true
		queue_redraw())
	mouse_exited.connect(func():
		hovering = false
		queue_redraw())
	reset()

func reset() -> void:
	select("")
	queue_redraw()

func select(tool: String) -> void:
	drawing = false
	if tool == "paper":
		_mark("clear", Vector2.ZERO, Vector2.ZERO)
		mode = ""
	else:
		mode = "" if mode == tool else tool
	queue_redraw()
	var marking := mode in ["pen","eraser"]
	mouse_filter = MOUSE_FILTER_STOP if marking else MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = CURSOR_CROSS
	hint.text = "" if mode == "" else "Esc to choose a room"
	for key in buttons:
		UITheme.style_button(buttons[key], UITheme.COL_GOLD if key == mode else UITheme.COL_GOLD_DIM,
			Color("775221") if key == mode else Color("281d1a"))

func _input(event: InputEvent) -> void:
	if party and is_visible_in_tree() and event is InputEventMouse:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		var now := Time.get_ticks_msec()
		var pos := get_local_mouse_position()
		if (click or (event is InputEventMouseMotion and now >= pointer_time)) and Rect2(Vector2.ZERO, size).has_point(pos):
			pointer_time = now + 55
			party.point_map(pos, click)
	if not is_visible_in_tree() or mode.is_empty():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		reset()
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drawing = event.pressed
		last_point = event.position
	elif not event is InputEventMouseMotion:
		return
	if mode == "eraser":
		queue_redraw()
	if not drawing:
		return
	var point: Vector2 = event.position.clamp(Vector2.ZERO, size)
	_mark(mode, last_point, point)
	last_point = point
	accept_event()

func _mark(tool: String, start: Vector2, end: Vector2) -> void:
	if party:
		party.mark_map(tool, start, end)
	else:
		apply_mark(tool, start, end)

func apply_mark(tool: String, start: Vector2, end: Vector2) -> void:
	if tool == "clear":
		RunState.map_marks.clear()
	elif tool == "eraser":
		_erase(start, end)
	elif tool == "pen":
		# Interleaved players may be drawing different strokes at the same time.
		if start == end or RunState.map_marks.is_empty() or RunState.map_marks.back()[-1] != start:
			RunState.map_marks.append(PackedVector2Array([start]))
		var stroke: PackedVector2Array = RunState.map_marks.back()
		var steps := ceili(start.distance_to(end) / 2.0)
		for step in range(1, steps + 1):
			stroke.append(start.lerp(end, float(step) / steps))
	queue_redraw()

func _erase(start: Vector2, end: Vector2) -> void:
	# Sweep the circle between pointer events and keep each surviving fragment.
	var fragments: Array[PackedVector2Array] = []
	for stroke in RunState.map_marks:
		var first := 0
		for i in stroke.size():
			var nearest := start if start == end else Geometry2D.get_closest_point_to_segment(stroke[i], start, end)
			if stroke[i].distance_squared_to(nearest) <= RADIUS * RADIUS:
				if i > first:
					fragments.append(stroke.slice(first, i))
				first = i + 1
		if first < stroke.size():
			fragments.append(stroke if first == 0 else stroke.slice(first))
	RunState.map_marks = fragments

func _draw() -> void:
	for stroke in RunState.map_marks:
		if stroke.size() > 1:
			draw_polyline(stroke, Color("391d12"), 6, true)
			draw_polyline(stroke, Color("ffdf6e"), 3, true)
		elif stroke.size() == 1:
			draw_circle(stroke[0], 3, Color("ffdf6e"))

	if mode == "eraser" and hovering:
		var cursor := get_local_mouse_position()
		draw_circle(cursor, RADIUS, Color(1, 0.93, 0.78, 0.25))
		draw_circle(cursor, RADIUS, Color.WHITE, false, 1.5, true)

	_draw_party()

const TINTS := [Color("ffda72"), Color("69e7ff"), Color("fd94bd"), Color("aaf191")]

func set_party(ids: Array) -> void:
	portraits.clear()
	votes.clear()
	pointers.clear()
	highlight = ""
	chant = ""
	for id in ids:
		portraits.append(UITheme.load_tex(GameData.HEROES[id].sprite))
	queue_redraw()

func pointer(slot: int, pos: Vector2, clicked: bool) -> void:
	var now := Time.get_ticks_msec()
	var pulse: int = now if clicked else pointers.get(slot, {}).get("pulse", -1000)
	pointers[slot] = {"pos":pos, "time":now, "pulse":pulse}
	queue_redraw()

func _process(_delta: float) -> void:
	if not pointers.is_empty() and is_visible_in_tree():
		queue_redraw()

func _badge(slot: int, center: Vector2) -> void:
	var tint: Color = TINTS[slot]
	draw_circle(center, 15, Color("191421"))
	draw_circle(center, 15, tint, false, 1.6, true)
	if portraits[slot]:
		draw_texture_rect(portraits[slot], Rect2(center - Vector2(13,13), Vector2(26,26)), false)
	draw_circle(center + Vector2(11,9), 7, tint)
	draw_string(ThemeDB.fallback_font, center + Vector2(8,13), str(slot + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.BLACK)

func _draw_party() -> void:
	if portraits.is_empty(): return
	var positions: Dictionary = get_parent().node_positions
	for id in positions:
		if id == highlight:
			draw_circle(positions[id], 29, UITheme.COL_GOLD, false, 4, true)
			var spot: Vector2 = positions[id] + Vector2(-65, 52)
			draw_string_outline(ThemeDB.fallback_font, spot, chant, HORIZONTAL_ALIGNMENT_CENTER, 130, 21, 6, Color("1c0e0b"))
			draw_string(ThemeDB.fallback_font, spot, chant, HORIZONTAL_ALIGNMENT_CENTER, 130, 21, UITheme.COL_GOLD)
		var voters := votes.keys().filter(func(slot): return votes[slot] == id)
		voters.sort()
		for i in voters.size():
			_badge(voters[i], positions[id] + Vector2((i - (voters.size()-1)*0.5)*31, -30))
	var now := Time.get_ticks_msec()
	for slot in pointers.keys():
		var entry: Dictionary = pointers[slot]
		if now - entry.time > 2200:
			pointers.erase(slot)
			continue
		var pos: Vector2 = entry.pos
		var color: Color = TINTS[slot]
		var t := float(now - entry.pulse) / 550.0
		if t < 1:
			draw_circle(pos, 6 + 29*t, Color(color, 1-t), false, 3, true)
		draw_colored_polygon(PackedVector2Array([pos, pos+Vector2(5,18), pos+Vector2(16,12)]), color)
		_badge(slot, pos + Vector2(23,25))
