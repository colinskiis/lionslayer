extends Control

# The logs are centred at (640, 510) in the 1280 × 720 painting.
const FIRE := Vector2(640, 510)
const SEATS := [Vector2(-278, 88), Vector2(278, 88), Vector2(-445, 41), Vector2(445, 41)]
var _painting := UITheme.load_tex(GameData.ART_BG + "campfire_bg.png")
var _glow := GradientTexture2D.new()
var _heroes := []
var _clock := 0.0
var _burst := 0.0
var _accent: Color

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1, 0.5)
	_glow.width = 128
	_glow.height = 128
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())

func gather(local_id: String, coop) -> void:
	_burst = 0.0
	_heroes.clear()
	var roster := [local_id]
	if coop and coop.active:
		for i in coop.party_ids.size():
			if i != coop.my_slot:
				roster.append(coop.party_ids[i])
	for id in roster:
		if not FighterRig.MOTIONS.has(id): continue
		var texture := UITheme.load_tex(GameData.HEROES[id].sprite)
		if not texture: continue
		var factor := minf(254.0 / texture.get_width(), 230.0 / texture.get_height())
		var feet := Vector2(texture.get_width() * -0.5, -texture.get_height()) * factor
		_heroes.append(FighterRig.MOTIONS[id].new(texture, factor, feet))

func celebrate(color: Color) -> void:
	_burst = 1.0
	_accent = color

func _process(delta: float) -> void:
	_clock += delta
	_burst = maxf(0.0, _burst - delta * 0.85)
	queue_redraw()

func _draw() -> void:
	var unit := maxf(size.x / 1280.0, size.y / 720.0)
	var fire := Vector2(size.x * 0.5, size.y * (FIRE.y / 720.0))
	draw_set_transform(fire, 0, Vector2.ONE * unit)
	draw_texture(_painting, -FIRE, Color(0.89, 0.86, 0.9))
	var warmth := 0.5 + 0.3 * sin(_clock * 5.1) + 0.2 * sin(_clock * 13.7)
	draw_texture_rect(_glow, Rect2(-221, -199, 442, 384), false, Color(1, 0.49, 0.10, 0.10 + warmth * 0.17))
	for i in 31:
		var age := fposmod(_clock * (0.32 + 0.05 * (i % 5)) + i * 0.618, 1.0)
		var drift := sin(5 * age + i) * 17.0 + sin(11 * age + i) * 7.0
		var point := Vector2(drift + sin(i * 2.4) * (31 + age * 36), 24 - age * (165 + i * 3))
		draw_line(point, point + Vector2(sin(i), 2 + i % 4), Color(1, 0.7, 0.24, sin(PI * age)), 1.5, true)
	# Draw the far seats first. Keep the local hero at the near left on every client.
	for i in range(_heroes.size() - 1, -1, -1):
		var seat: Vector2 = SEATS[i]
		var distance := 0.78 if i >= 2 else 1.0
		draw_set_transform(fire + seat, 0, Vector2(-distance if seat.x > 0 else distance, distance))
		draw_texture_rect(_glow, Rect2(-143, -26, 286, 42), false, Color(0, 0, 0, 0.9))
		if i == 0 and _burst > 0:
			draw_texture_rect(_glow, Rect2(-184, -290, 368, 336), false, Color(_accent, _burst * 0.8))
		_heroes[i].draw(self, _clock * 0.68 + i, "idle", 0, 1, Color(0.97 + warmth * 0.1, 0.84 + warmth * 0.1, 0.76))
		if i == 0 and _burst > 0:
			for j in 14:
				var p := Vector2(112 * sin(j * 4.9), -j * 6 - (1.0 - _burst) * (140 + j * 7))
				var ray := 7 * sin(PI * _burst)
				draw_line(p - Vector2.UP * ray, p + Vector2.UP * ray, _accent, 2, true)
				draw_line(p - Vector2.LEFT * ray, p + Vector2.LEFT * ray, _accent, 2, true)
