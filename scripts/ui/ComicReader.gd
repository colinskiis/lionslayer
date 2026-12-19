extends ColorRect

signal closed

const STORIES := preload("res://scripts/ui/ComicStories.gd").ALL

var _opening: Texture2D
var _journey: Texture2D
var _page_count := 0
var _hero := ""
var _page := 0
var _heading := Label.new()
var _byline := Label.new()
var _counter := Label.new()
var _back := Button.new()
var _next := Button.new()
var _close := Button.new()
var _pictures: Array[TextureRect] = []
var _captions: Array[Label] = []
var _frames: Array[ColorRect] = []

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("100e13f8")
	for text in [_heading, _byline, _counter]:
		add_child(text)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_heading.add_theme_font_size_override("font_size", 30)
	_heading.add_theme_color_override("font_color", Color("fff1d4"))
	_byline.add_theme_font_size_override("font_size", 14)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for btn in [_back, _next, _close]:
		add_child(btn)
		btn.add_theme_font_size_override("font_size", 17)
		UITheme.style_button(btn, UITheme.COL_GOLD)
	_close.text = "Close  ×"
	_close.tooltip_text = "Return to character selection (Esc)"
	_close.pressed.connect(close)
	_back.text = "←  Previous"
	_back.pressed.connect(_turn.bind(-1))
	_next.pressed.connect(_turn.bind(1))
	for i in 2:
		var frame := ColorRect.new()
		frame.color = Color("f7e8c9")
		add_child(frame)
		_frames.append(frame)
		var art := TextureRect.new()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(art)
		_pictures.append(art)
		var caption := Label.new()
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.clip_text = true
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_color", Color("231812"))
		frame.add_child(caption)
		_captions.append(caption)
	resized.connect(_layout)

func open(hero: String) -> void:
	if not STORIES.has(hero) or not Compendium.is_hero_unlocked(hero):
		return
	_hero = hero
	_page = 0
	var story: Dictionary = STORIES[hero]
	_page_count = (story.opening.size() + story.journey.size()) / 2
	_opening = load("res://assets/art/comics/%s.png" % hero)
	_journey = load("res://assets/art/comics/%s_journey.png" % hero)
	_heading.text = story.title
	_byline.text = "LION SLAYER   /   " + GameData.HEROES[hero].name.to_upper()
	_byline.add_theme_color_override("font_color", GameData.HEROES[hero].accent.lightened(.4))
	_show_page()
	show()
	_next.grab_focus()

func close() -> void:
	if not visible:
		return
	hide()
	for art in _pictures:
		art.texture = null
	_opening = null
	_journey = null
	closed.emit()

func _turn(step: int) -> void:
	if not visible or _page + step < 0:
		return
	AudioManager.play("card_draw")
	if _page + step >= _page_count:
		close()
		return
	_page += step
	_show_page()
	if _back.disabled:
		_next.grab_focus()

func _show_page() -> void:
	_layout()
	_back.disabled = _page == 0
	_next.text = "Finish  ✓" if _page == _page_count - 1 else "Next  →"
	_counter.text = "%d   /   %d" % [_page + 1, _page_count]
	var story: Dictionary = STORIES[_hero]
	for i in 2:
		var index := 2 * _page + i
		if index < story.opening.size():
			_pictures[i].texture = _panel(_opening, 2, 3, index)
			_captions[i].text = story.opening[index]
		else:
			var panel: Array = story.journey[index - story.opening.size()]
			_pictures[i].texture = _panel(_journey, 4, 4, panel[0])
			_captions[i].text = panel[1]
	_layout()

func _panel(sheet: Texture2D, columns: int, rows: int, index: int) -> AtlasTexture:
	var cell := sheet.get_size() / Vector2(columns, rows)
	var origin := Vector2(index % columns, floori(float(index) / columns)) * cell
	var region := AtlasTexture.new()
	region.atlas = sheet
	region.region = Rect2(origin, cell).grow(-5)
	region.filter_clip = true
	return region

func _layout() -> void:
	var side := floorf(minf((size.x - 80) / 2, size.y - 246))
	# Keep both ends of wide comic scenes in view.
	var width := side
	if _opening and _page < 3:
		var aspect := _opening.get_width() * 1.5 / _opening.get_height()
		if aspect > 1.5:
			width = floorf(minf((size.x - 80) / 2, side * aspect))
			side = floorf(width / aspect)
	var x := floorf(size.x / 2 - width - 10)
	var y := floorf((size.y - side - 246) / 2)
	_byline.position = Vector2(x, y + 10)
	_heading.position = Vector2(x, y + 28)
	_close.position = Vector2(size.x - x - 100, y + 20)
	_close.size = Vector2(100, 44)
	for i in 2:
		_frames[i].position = Vector2(x + i * (width + 20), y + 80)
		_frames[i].size = Vector2(width, side + 100)
		_pictures[i].position = Vector2(4, 4)
		_pictures[i].size = Vector2(width - 8, side - 8)
		_captions[i].position = Vector2(17, side)
		_captions[i].add_theme_font_size_override("font_size", clampi(AudioManager.reading_size + 4, 18, 20))
		_captions[i].size = Vector2(width - 34, 96)
	for btn in [_back, _next, _counter]:
		btn.size = Vector2(150, 44)
		btn.position.y = y + side + 190
	_back.position.x = x
	_next.position.x = size.x - x - 150
	_counter.position.x = (size.x - 150) / 2

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT: _turn(-1)
		KEY_RIGHT: _turn(1)
		KEY_ESCAPE: close()
		_: return
	get_viewport().set_input_as_handled()
