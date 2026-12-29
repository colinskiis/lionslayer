extends Control

# These are presentation copies. Only the host's separate CombatScreens play cards.
const Pointers = preload("res://scripts/ui/PartyPointers.gd")
var fighters := {}
var _fight: CombatScreen

func setup(fight: CombatScreen) -> void:
	_fight = fight
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	resized.connect(_layout)
	fight.resized.connect(_fit)

func clear() -> void:
	for view in fighters.values():
		remove_child(view)
		view.queue_free()
	fighters.clear()
	hide()

func add_partner(slot: int, entry: Dictionary, player_name: String) -> FighterView:
	var view := FighterView.new()
	add_child(view)
	fighters[slot] = view
	view.setup_player(GameData.HEROES[entry.id], entry.fighter.hp, entry.fighter.max_hp, 0.91)
	view.tooltip_text = "%s · %s" % [player_name, view.display_name]
	view._name_label.add_theme_color_override("font_color", Pointers.TINTS[slot])
	view._name_label.add_theme_font_size_override("font_size", 17)
	view._hp_label.add_theme_font_size_override("font_size", 16)
	view._hp_bar.get_parent().custom_minimum_size.x = 116
	view.size = view.custom_minimum_size
	show()
	_fit()
	return view

func _fit() -> void:
	if fighters.is_empty(): return
	# Include the reserved enemy formation even after a kill. Only shrink the
	# back line when a wide encounter leaves less room at the base resolution.
	var room := _fight.size.x - 36 - _fight.player_view.custom_minimum_size.x - 12 - _fight._enemy_box.custom_minimum_size.x
	if _fight._cub_slot.visible: room -= _fight._cub_slot.custom_minimum_size.x + 12
	var width := minf(184.0 * fighters.size(), room - 40)
	custom_minimum_size.x = maxf(1.0, floorf(width))
	_fight._arena_row.add_theme_constant_override("separation", clampi(int(room - width), 40, 180))

func _layout() -> void:
	if fighters.is_empty(): return
	var step := size.x / fighters.size()
	var i := 0
	for view: FighterView in fighters.values():
		view.scale = Vector2.ONE * minf(step / view.size.x, 0.90)
		var extent := view.size * view.scale
		var lift := 36 + 15 * (fighters.size() - 1 - i)
		view.position = Vector2((i + 0.5) * step - extent.x / 2, size.y - extent.y - lift)
		i += 1
