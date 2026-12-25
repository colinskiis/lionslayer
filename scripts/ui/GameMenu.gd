extends ColorRect

signal selected(action: String)

var _panel := PanelContainer.new()
var _actions := VBoxContainer.new()
var _library := VBoxContainer.new()
var _reader := preload("res://scripts/ui/ComicReader.gd").new()
var _buttons := {}
var _stories := {}
var _source: Button
var _hero := ""

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(0.025, 0.016, 0.022, 0.44)
	z_index = 150
	add_child(_panel)
	_panel.custom_minimum_size.x = 258
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("251a1b"), UITheme.COL_GOLD, 12))
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.add_child(_actions)
	_panel.add_child(_library)
	_item("settings", "Settings", "settings")
	_item("history", "Run History", "map_paper.svg")
	_item("compendium", "Compendium", "compendium")
	_item("comics", "Comics", "deck")
	_actions.add_child(HSeparator.new())
	_item("title", "Return to Title")
	_item("quit", "Quit Game", "", UITheme.COL_CRIMSON.lightened(0.25))

	var back := _row("←  Comics", UITheme.COL_GOLD)
	back.tooltip_text = "Back to menu"
	back.pressed.connect(_back)
	_library.add_child(back)
	_library.add_child(HSeparator.new())
	for id in GameData.HEROES:
		var hero: Dictionary = GameData.HEROES[id]
		var button := _row(hero.species)
		button.icon = Compendium.get_profile_icon_texture("hero:" + id)
		button.add_theme_constant_override("icon_max_width", 32)
		button.pressed.connect(_read.bind(id))
		_library.add_child(button)
		_stories[id] = button
	add_child(_reader)
	_reader.closed.connect(func():
		if visible:
			_panel.show()
			_stories[_hero].grab_focus()
	)
	resized.connect(_place)

func _row(label: String, accent := UITheme.COL_GOLD) -> Button:
	var button := Button.new()
	button.text = label
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 44
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_constant_override("h_separation", 12)
	UITheme.style_button(button, accent)
	return button

func _item(id: String, label: String, icon := "", accent := UITheme.COL_GOLD) -> void:
	var button := _row(label, accent)
	if icon != "": UITheme.set_btn_icon(button, "ui", icon, 24)
	button.pressed.connect(_choose.bind(id))
	_actions.add_child(button)
	_buttons[id] = button

func open(source: Button, hero: String, in_run: bool) -> void:
	_source = source
	_hero = hero
	for id in ["history", "compendium", "comics"]:
		_buttons[id].visible = hero != ""
	_buttons.title.visible = in_run
	_panel.show()
	_library.hide()
	_actions.show()
	show()
	_place()
	_buttons.settings.grab_focus()
	AudioManager.play("click")

func _place() -> void:
	if not visible or not is_instance_valid(_source): return
	_panel.reset_size()
	var corner := _source.get_global_rect().end
	_panel.global_position = Vector2(corner.x - _panel.size.x, corner.y + 6)

func _choose(id: String) -> void:
	if not visible or not _buttons[id].is_visible_in_tree(): return
	AudioManager.play("click")
	if id == "comics":
		for key in _stories:
			var locked := not Compendium.is_hero_unlocked(key)
			var button: Button = _stories[key]
			button.disabled = locked
			button.text = GameData.HEROES[key].species + ("  ·  Locked" if locked else "")
		_actions.hide()
		_library.show()
		_place()
		_stories[_hero if Compendium.is_hero_unlocked(_hero) else "tiger"].grab_focus()
		return
	close()
	selected.emit(id)

func _read(hero: String) -> void:
	if not _library.is_visible_in_tree() or not Compendium.is_hero_unlocked(hero): return
	_hero = hero
	AudioManager.play("card_draw")
	_panel.hide()
	_reader.open(hero)

func _back() -> void:
	if _library.visible:
		_library.hide()
		_actions.show()
		_place()
		_buttons.comics.grab_focus()
	else:
		close()

func close() -> void:
	if not visible: return
	hide()
	_reader.close()
	if _source.is_visible_in_tree(): _source.grab_focus()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()

func _input(event: InputEvent) -> void:
	if visible and not _reader.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_back()
