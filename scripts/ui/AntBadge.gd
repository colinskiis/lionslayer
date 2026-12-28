extends Control

# Cards and the HUD share a flat-topped hexagon. Only the HUD adds legs and jaws.
var _card_cost: bool
var count := 0
var affordable := true
var _number := Label.new()

func _init(card_cost := false) -> void:
	_card_cost = card_cost
	mouse_filter = MOUSE_FILTER_IGNORE
	_number.mouse_filter = MOUSE_FILTER_IGNORE
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.add_theme_color_override("font_outline_color", Color("260e12"))
	add_child(_number)
	_number.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_fit_number)

func set_count(amount: int, available := true, all_ants := false) -> void:
	count = amount
	affordable = available
	accessibility_name = "All Ants" if all_ants else "%d Ants" % amount
	_number.text = "X" if all_ants else str(count)
	_number.add_theme_color_override("font_color", Color.WHITE if affordable else Color("ffded4"))
	_fit_number()
	queue_redraw()

func _fit_number() -> void:
	var diameter := minf(size.x, size.y)
	if diameter <= 0: return
	var font := _number.get_theme_font("font")
	var points := roundi(15.0 * diameter / 28.0) if _card_cost else 22
	while points > 9 and font.get_string_size(_number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > diameter * 0.54:
		points -= 1
	_number.add_theme_font_size_override("font_size", points)
	_number.add_theme_constant_override("outline_size", 3 if _card_cost else 4)

func _draw() -> void:
	var diameter := minf(size.x, size.y)
	if diameter <= 0: return
	if _card_cost:
		draw_set_transform(size * 0.5)
		_hexagon(diameter * 0.5 - 1, Color("c82e25") if affordable else Color("770f21"),
			Color("ff9b87") if affordable else Color("ff6054"))
		return

	var ratio := diameter / 72.0
	var ink := Color("260e12")
	var rim := Color("ffcc69")
	var shell := Color("c13c18") if count > 0 else Color("63504a")
	# Three jointed legs per side and inward-facing mandibles.
	for side in [-1, 1]:
		draw_set_transform(size * 0.5, 0, Vector2(side, 1) * ratio)
		for path in [
			[Vector2(17,-12), Vector2(28,-17), Vector2(31,-27)],
			[Vector2(20,0), Vector2(31,-2), Vector2(36,5)],
			[Vector2(16,12), Vector2(29,19), Vector2(29,30)]
		]:
			var points := PackedVector2Array(path)
			draw_polyline(points, ink, 8, true)
			draw_polyline(points, rim, 4.0, true)
			draw_polyline(points, Color("b3611b"), 2, true)
			draw_circle(points[1], 2.6, rim, true, -1, true)
			draw_circle(points[1] - Vector2(0,1), 1.2, Color("fffae0"), true, -1, true)
		var jaw := PackedVector2Array([Vector2(7,-19), Vector2(12,-29), Vector2(5,-37), Vector2(17,-33), Vector2(19,-26), Vector2(15,-18), Vector2(7,-19)])
		draw_polyline(jaw, ink, 4, true)
		draw_colored_polygon(jaw, rim)
		draw_polyline(PackedVector2Array([Vector2(13,-31),Vector2(17,-28),Vector2(14,-22)]), Color("fff1ae"), 2, true)

	draw_set_transform(size * 0.5, 0, Vector2.ONE * ratio)
	_hexagon(26, shell, rim)

func _hexagon(radius: float, fill: Color, rim: Color) -> void:
	var corners := PackedVector2Array()
	for i in 6:
		corners.append(Vector2.from_angle(i * TAU / 6) * radius)
	draw_colored_polygon(corners, fill)
	corners.append(corners[0])
	if not _card_cost:
		draw_polyline(corners, Color("260e12"), 6, true)
		draw_polyline(corners.slice(0, 4), fill.darkened(0.45), 5, true)
	draw_polyline(corners, rim, 2, true)
	if not _card_cost:
		draw_polyline(corners.slice(4, 6), Color("fff2b0"), 2, true)
