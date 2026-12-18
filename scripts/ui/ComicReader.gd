extends ColorRect

signal closed

# Each spread reads left to right. Keep lettering separate from the painted pages.
const STORIES := {
	"tiger": ["The Last Gate",
		"I guarded the Emperor’s water for seven dry seasons. Nobody got past me.",
		"Then a calf poked her nose through the gate. “How much does a drink cost?”",
		"I looked down at the lock. “One lousy padlock.”",
		"By sundown the river had found its old bed. So had every thirsty mouth in the valley.",
		"“Give me your badge,” the Emperor said. “You’ll never stand guard in my kingdom again.”",
		"That suited me. There were six more gates between us and his throne."],
	"chimp": ["The Long Way Round",
		"One rule in my line of work. Always pick the fellow with the fanciest lock.",
		"Second rule. Cut the strap.",
		"I’d hoped for gold. I got tomorrow’s raid route. The first red cross was over Mum’s kitchen.",
		"By the time the lions arrived, even the soup was gone.",
		"“You saved the village,” Mum said. “Now put that bag back.”",
		"I did. I even drew them a shortcut. Hope they like crocodiles."],
	"eagle": ["The Second Bell",
		"On our mountain, one bell meant fog. Two meant the Emperor’s soldiers were coming.",
		"The first lion up the pass knew our signal. He cut the bell down.",
		"Below me, a hundred spears. Above me, my little brother asleep in his nest.",
		"I tucked my wings and dropped. Father always said I flew too fast.",
		"I snapped my wings open above the roofs. Every shutter on the mountain slammed at once.",
		"My brother still calls that sound the second bell. Now we fly ahead of the army."],
	"shark": ["A Hole in the Net",
		"The little rays used to follow me home. I think they liked the shade.",
		"One morning the shade stretched all the way across the reef.",
		"The Emperor’s trawlers had come. One little wing kept beating against the knots.",
		"A hook caught my cheek. I pulled harder. Something had to give.",
		"Through the tear went one ray, then fifty. The smallest came back to wait for me.",
		"That scar still tugs when I smile. I smiled all the way to the Emperor’s docks."],
	"wolf": ["Who Answered",
		"I taught the pups a simple rule. If you lose the trail, howl once and wait.",
		"The Emperor’s hunters let the mountain fall on us under a blood-red moon.",
		"I dug until my claws split. All I found was my sister’s collar.",
		"For the first time in my life, I was the one who’d lost the trail. I howled once.",
		"I waited. Then came her crooked little howl, half a note too high.",
		"Now the hunters hear us coming. They count one set of tracks and wonder."],
	"anteater": ["One Leaf Wide",
		"The first bridge I ever built was one leaf wide. It took the ants all morning to cross.",
		"One boot from the Emperor’s patrol crushed their whole street.",
		"I caught the roof on my shoulders. Underneath it, a thousand tiny feet were still moving.",
		"The Black Ants braced the ceiling. Little by little, the weight came off my back.",
		"The Red Ants went looking for the boot. They found a way in at the ankle.",
		"By dawn we’d rebuilt the street. At the far end stood a new house. Just my size."],
	"duo": ["The Bread Thief",
		"Bramble had one job. Guard the Emperor’s bread. Ember had one job, too.",
		"“Drop it!” barked Bramble. “Can’t,” said Ember through a mouthful of crust.",
		"Then Bramble saw who was waiting for supper. He counted the kittens. He counted the slices.",
		"“There’s a thief in this alley!” roared the patrol. Bramble looked at Ember.",
		"“There are two,” he said, and barked loud enough to wake the whole market.",
		"These days Bramble carries the bread. Ember keeps count. Nobody goes to bed hungry."],
	"armadillo": ["Special Delivery",
		"Fastest courier on the Deep Roads. Never late. Never broke a seal.",
		"The miners knew my route by heart. They’d set a place for me at supper.",
		"That day the wax cracked. Inside was an order to bury the mine. Supper was in ten minutes.",
		"The fuse had a head start. I tucked in my nose and rolled.",
		"I hit the old west wall so hard the whole mountain blinked daylight.",
		"I lost my job. Kept my place at the table. Now I carry messages for the rebellion."],
}

var _sheet: Texture2D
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
	_sheet = load("res://assets/art/comics/%s.png" % hero)
	_layout()
	_heading.text = STORIES[hero][0]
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
	_sheet = null
	closed.emit()

func _turn(step: int) -> void:
	if not visible or _page + step < 0:
		return
	AudioManager.play("card_draw")
	if _page + step >= 3:
		close()
		return
	_page += step
	_show_page()
	if _back.disabled:
		_next.grab_focus()

func _show_page() -> void:
	_back.disabled = _page == 0
	_next.text = "Finish  ✓" if _page == 2 else "Next  →"
	_counter.text = "%d   /   3" % (_page + 1)
	var cell := _sheet.get_size() / Vector2(2, 3)
	for i in 2:
		var region := AtlasTexture.new()
		region.atlas = _sheet
		region.region = Rect2(Vector2(i, _page) * cell, cell).grow(-5)
		region.filter_clip = true
		_pictures[i].texture = region
		_captions[i].text = STORIES[_hero][1 + 2 * _page + i]
	_layout()

func _layout() -> void:
	var side := floorf(minf((size.x - 80) / 2, size.y - 246))
	var x := floorf(size.x / 2 - side - 10)
	var y := floorf((size.y - side - 246) / 2)
	_byline.position = Vector2(x, y + 10)
	_heading.position = Vector2(x, y + 28)
	_close.position = Vector2(size.x - x - 100, y + 20)
	_close.size = Vector2(100, 44)
	for i in 2:
		_frames[i].position = Vector2(x + i * (side + 20), y + 80)
		_frames[i].size = Vector2(side, side + 100)
		_pictures[i].position = Vector2(4, 4)
		_pictures[i].size = Vector2.ONE * (side - 8)
		_captions[i].position = Vector2(17, side)
		_captions[i].add_theme_font_size_override("font_size", clampi(AudioManager.reading_size + 4, 18, 20))
		_captions[i].size = Vector2(side - 34, 96)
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
