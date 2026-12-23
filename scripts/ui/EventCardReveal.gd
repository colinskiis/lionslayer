extends ColorRect

# The deck changes are already committed. Animate only the before/after snapshots.
signal finished

const WIDTH := 244
const HEIGHT := 352
var _timeline: Tween
var _done: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(0.025, 0.014, 0.04, 0.87)
	z_index = 110
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	hide()

func reset() -> void:
	hide()
	if _timeline:
		_timeline.kill()
	for child in get_children():
		child.queue_free()

func _face(data: Dictionary, original: Dictionary = {}) -> CardWidget:
	var card := CardWidget.new()
	if not original.is_empty():
		card.setup_upgrade(original, data)
	else:
		card.setup(data)
	card.set_card_width(WIDTH)
	card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	return card

func play(verb: String, changes: Array) -> void:
	reset()
	var tint: Color = {"Transform": Color("c495ff"), "Remove": Color("ff8467"),
		"Duplicate": Color("8ae8ff"), "Upgrade": Color("79f3b4")}[verb]
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	center.add_child(box)
	var heading := UITheme.inscription(GameData.get_card_display_name(changes[0][0]), 28, tint)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	if verb == "Upgrade":
		heading.text = "Card Upgrade" if changes.size() == 1 else "Upgrading %d Cards" % changes.size()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	box.add_child(row)
	_done = Button.new()
	_done.text = "Continue"
	_done.custom_minimum_size = Vector2(190, 46)
	_done.size_flags_horizontal = SIZE_SHRINK_CENTER
	UITheme.style_button(_done, tint)
	box.add_child(_done)
	_done.disabled = true
	_done.modulate.a = 0
	_done.pressed.connect(func():
		if visible and not _done.disabled:
			reset()
			finished.emit()
	)
	show()
	_timeline = create_tween()
	_timeline.tween_property(center, "modulate:a", 1.0, 0.16).from(0.0)
	_timeline.tween_interval(0.45)
	_timeline.tween_callback(AudioManager.play.bind("upgrade" if verb == "Upgrade" else "slash" if verb == "Remove" else "buff"))
	var results := PackedStringArray()
	for pair in changes:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(WIDTH * 2 + 40 if verb == "Duplicate" else WIDTH, HEIGHT)
		row.add_child(holder)
		var glow := UITheme.wash(Color(tint, 0.55))
		glow.position = Vector2(-120, -90)
		glow.size = holder.custom_minimum_size + Vector2(240, 180)
		glow.modulate.a = 0
		holder.add_child(glow)
		_timeline.parallel().tween_property(glow, "modulate:a", 1.0, 0.45)
		var original := _face(pair[0])
		if verb == "Duplicate":
			var twin := _face(pair[1])
			holder.add_child(original)
			holder.add_child(twin)
			for card in [original, twin]:
				card.position.x = (WIDTH + 40) * 0.5
				var end := 0 if card == original else WIDTH + 40
				_timeline.parallel().tween_property(card, "position:x", end, 0.68).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_timeline.parallel().tween_property(twin, "modulate", Color.WHITE, 0.65).from(Color(tint, 0.35))
		else:
			if verb != "Remove":
				var next := _face(pair[1], pair[0]) if verb == "Upgrade" else _face(pair[1])
				holder.add_child(next)
				results.append(GameData.get_card_display_name(pair[1]))
			_sweep(holder, original, tint, verb == "Remove", verb == "Upgrade")
	var title := "  +  ".join(results)
	if verb == "Upgrade":
		title = "Card Upgraded" if changes.size() == 1 else "%d Cards Upgraded" % changes.size()
	elif verb == "Duplicate":
		title = "Duplicated " + heading.text
	elif verb == "Remove":
		title = "Removed " + heading.text
	_timeline.tween_callback(func():
		heading.text = title
		_done.disabled = false
		_done.grab_focus()
	)
	_timeline.tween_property(_done, "modulate:a", 1.0, 0.16)

# Clip the old face away while both cards stay aligned at the same position.
func _sweep(holder: Control, card: CardWidget, tint: Color, removal: bool, downward: bool) -> void:
	var mask := Control.new()
	mask.size = Vector2(WIDTH, HEIGHT)
	mask.clip_contents = true
	holder.add_child(mask)
	mask.add_child(card)
	var seam := UITheme.wash(tint)
	seam.size = Vector2(WIDTH + 80, 84)
	seam.position = Vector2(-40, -42 if downward else HEIGHT - 42)
	holder.add_child(seam)
	var line := ColorRect.new()
	line.color = tint.lightened(0.55)
	line.size = Vector2(WIDTH, 3)
	line.position = Vector2(40, 41)
	seam.add_child(line)
	var duration := 0.84
	_timeline.parallel().tween_property(mask, "size:y", 0.0, duration)
	if downward:
		_timeline.parallel().tween_property(mask, "position:y", float(HEIGHT), duration)
		_timeline.parallel().tween_property(card, "position:y", -float(HEIGHT), duration)
	_timeline.parallel().tween_property(seam, "position:y", HEIGHT - 42.0 if downward else -42.0, duration)
	_timeline.parallel().tween_property(seam, "modulate:a", 0.0, 0.16).set_delay(duration - 0.05)
	for i in 36:
		var t := i / 36.0
		var spark := Polygon2D.new()
		spark.polygon = PackedVector2Array([Vector2(0,-5), Vector2(2,0), Vector2(0,5), Vector2(-2,0)])
		spark.color = tint.lightened(0.18 * (i % 4))
		spark.position = Vector2(9 + (i * 71) % (WIDTH - 18), (t if downward else 1.0 - t) * HEIGHT)
		spark.modulate.a = 0
		holder.add_child(spark)
		var delay := t * duration
		var end := spark.position + Vector2(sin(i * 2.4) * 38, 54 if removal else -50)
		_timeline.parallel().tween_property(spark, "position", end, 0.34).set_delay(delay)
		_timeline.parallel().tween_property(spark, "modulate:a", 1.0, 0.05).set_delay(delay)
		_timeline.parallel().tween_property(spark, "modulate:a", 0.0, 0.25).set_delay(delay + 0.06)
	if removal:
		var mark := UITheme.inscription("Card removed", 23, tint)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mark.modulate.a = 0
		holder.add_child(mark)
		_timeline.parallel().tween_property(mark, "modulate:a", 1.0, 0.28).set_delay(duration)
