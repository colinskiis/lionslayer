extends Control

# Map and combat use the same colors, portraits and seat numbers.
var portraits := []
var pointers := {}
const TINTS := [Color("ffda72"), Color("69e7ff"), Color("fd94bd"), Color("aaf191")]

func set_party(ids: Array) -> void:
	portraits.clear()
	pointers.clear()
	for id in ids:
		portraits.append(UITheme.load_tex(GameData.HEROES[id].sprite))
	queue_redraw()

func pointer(slot: int, pos: Vector2, clicked: bool) -> void:
	if slot < 0 or slot >= portraits.size(): return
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

func _draw_pointers() -> void:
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
		var offset := Vector2(23,25)
		if pos.x + 44 > size.x: offset.x *= -1
		if pos.y + 44 > size.y: offset.y *= -1
		_badge(slot, pos + offset)
