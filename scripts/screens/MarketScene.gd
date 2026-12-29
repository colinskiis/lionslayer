extends Control

const Poses = preload("res://scripts/ui/HeroPoses.gd")
const KEEPERS := ["Copper", "Flint", "Fern", "Cinder", "Regent"]
const CATS := ["Marmalade", "Fig", "Juniper", "Soot", "Pearl"]
const GREETINGS := [
	"Shh… Marmalade’s asleep.",
	"Fresh from the mines!",
	"Have a look. Everything’s in bloom.",
	"Hot off the forge. Literally.",
	"Only the finest for the final climb."
]
const ASIDES := [
	"Marmalade takes his cut in sardines.",
	"Fig fell asleep on the ledger again.",
	"Juniper grew into those paws. Eventually.",
	"Soot found my good blanket.",
	"Pearl lets me wear her crown."
]
const CAT_RECTS := [
	Rect2(0,55,500,453), Rect2(500,75,500,405), Rect2(1000,0,536,528),
	Rect2(0,570,512,435), Rect2(512,545,506,460)
]
# The hearth, then the books, footstool, blanket and pillow near the counter.
const CAT_FEET := [Vector2(570,525), Vector2(663,582), Vector2(633,567), Vector2(636,590), Vector2(650,580)]
const SEATS := [
	[Vector2(293,565)],
	[Vector2(390,580), Vector2(204,522)],
	[Vector2(393,585), Vector2(156,565), Vector2(290,471)],
	[Vector2(394,590), Vector2(196,590), Vector2(310,466), Vector2(119,466)]
]
var counter := TextureButton.new()
var cabinet := TextureButton.new()
var _clock := 0.0
var keeper := TextureButton.new()
var cat := TextureButton.new()
var caption := UITheme.inscription("", 24, UITheme.COL_GOLD)
var speech := UITheme.inscription("", 18, UITheme.COL_TEXT)
var heroes: Array[Texture2D] = []
var act := 0
var _glow := GradientTexture2D.new()

func _ready() -> void:
	size = Vector2(1280, 720)
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(.5,.5)
	_glow.fill_to = Vector2(1,.5)
	for button in [keeper, counter, cat, cabinet]:
		button.ignore_texture_size = true
	keeper.position = Vector2(663,222)
	keeper.size = Vector2(318,318)
	counter.texture_normal = Poses.region("counter",Rect2(0,0,1536,585))
	counter.position = Vector2(633,423)
	counter.size = Vector2(385,147)
	counter.accessibility_name = "Browse wares"
	var stand := TextureRect.new()
	stand.texture = Poses.region("counter",Rect2(0,640,1536,384))
	stand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stand.position = Vector2(1020,488)
	stand.size = Vector2(190,78)
	stand.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stand)
	cabinet.texture_normal = UITheme.load_tex("res://assets/art/market/cabinet.png")
	cabinet.position = Vector2(1027,329)
	cabinet.size = Vector2(176,168)
	for button in [keeper, counter, cat, cabinet]:
		add_child(button)
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.mouse_entered.connect(func(): button.modulate = Color(1.16,1.16,1.1))
		button.mouse_exited.connect(func(): button.modulate = Color.WHITE)
	cat.pressed.connect(func():
		AudioManager.play("click")
		speech.text = ASIDES[act]
	)
	var signboard := Panel.new()
	signboard.add_theme_stylebox_override("panel",UITheme.make_panel_style(Color("231610e8"),Color("94602e"),14,2))
	signboard.position = Vector2(617,136)
	signboard.size = Vector2(414,76)
	signboard.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(signboard)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())
	for label in [caption, speech]:
		add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(544,34)
		label.position = Vector2(552, 140 if label == caption else 173)

func gather(local_id: String, coop, index: int) -> void:
	heroes = Poses.gather(local_id, coop, false)
	act = clampi(index, 0, KEEPERS.size()-1)
	caption.text = KEEPERS[act]
	speech.text = GREETINGS[act]
	keeper.accessibility_name = "Browse " + KEEPERS[act] + "’s wares"
	if act == 0:
		keeper.texture_normal = Poses.region("keeper", Rect2(887,0,887,887))
	else:
		var x := (act - 1) % 2 * 627
		keeper.texture_normal = Poses.region("bots", Rect2(x,0,627,578) if act <= 2 else Rect2(x,601,627,625))
	cat.texture_normal = Poses.region("cats", CAT_RECTS[act])
	cat.tooltip_text = CATS[act]
	cat.accessibility_name = CATS[act]
	var width: float = [135, 132, 143, 139, 136][act]
	cat.size = Vector2(width, width * cat.texture_normal.get_height() / cat.texture_normal.get_width())
	cat.position = CAT_FEET[act] - cat.size * Vector2(.5,1)
	queue_redraw()

func _shadow(feet: Vector2, width: float) -> void:
	draw_texture_rect(_glow, Rect2(feet - Vector2(width*.5,26), Vector2(width,48)), false, Color(0.09,0.025,0.01,.96))

func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()

func _draw() -> void:
	var warmth := .13 + .036 * sin(_clock * 5.4) + .024 * sin(_clock * 14.5)
	draw_texture_rect(_glow, Rect2(442,212,308,341), false, Color(1,.56,.1,warmth))
	_shadow(Vector2(824,566), 508)
	_shadow(CAT_FEET[act], 178)
	_shadow(Vector2(1115,563), 240)
	for i in range(heroes.size()-1,-1,-1):
		var feet: Vector2 = SEATS[heroes.size()-1][i]
		var pose := heroes[i]
		var height: float = [323,285,245,218][heroes.size()-1] * (.87 if i >= 2 else 1.0)
		var dims := pose.get_size() * height / pose.get_height()
		_shadow(feet - Vector2(0,6), dims.x * 1.13)
		draw_texture_rect(pose, Rect2(feet - dims * Vector2(.5,1),dims), false, Color("e2cdbe") if i >= 2 else Color.WHITE)
