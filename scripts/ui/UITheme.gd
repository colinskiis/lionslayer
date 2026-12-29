class_name UITheme
extends RefCounted

# Painterly dark-fantasy UI styling helpers for Lion Slayer.

const COL_BG_DARK := Color(0.09, 0.07, 0.08, 0.94)
const COL_PANEL := Color(0.14, 0.10, 0.11, 0.94)
const COL_PARCHMENT := Color(0.20, 0.15, 0.12, 0.96)
const COL_GOLD := Color(0.92, 0.72, 0.28)
const COL_GOLD_DIM := Color(0.60, 0.45, 0.20)
const COL_CRIMSON := Color(0.84, 0.22, 0.20)
const COL_EMERALD := Color(0.26, 0.78, 0.44)
const COL_BLOCK := Color(0.28, 0.65, 0.95)
const COL_TEXT := Color(0.96, 0.92, 0.84)
const COL_TEXT_DIM := Color(0.74, 0.68, 0.60)

static func resource_disc(diameter: int) -> StyleBoxFlat:
	var disc := StyleBoxFlat.new()
	disc.bg_color = Color(0.86, 0.54, 0.14)
	disc.border_color = Color(1.0, 0.88, 0.45)
	disc.set_border_width_all(2)
	disc.set_corner_radius_all(ceili(diameter * 0.5))
	return disc

static func make_panel_style(bg: Color = COL_PANEL, border: Color = COL_GOLD_DIM, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(border, border.a * 0.38)
	sb.set_border_width_all(mini(1, border_w))
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func style_button(btn: Button, accent: Color = COL_GOLD, bg: Color = Color(0.18, 0.13, 0.12, 0.95)) -> void:
	# Preserve hit areas even when the resting control is just text or artwork.
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color.TRANSPARENT
	normal.set_content_margin_all(6)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(bg.lerp(accent, 0.4), 0.14)
	hover.border_color = Color(accent, 0.75)
	hover.border_width_bottom = 1
	for state in ["normal", "disabled"]:
		btn.add_theme_stylebox_override(state, normal)
	for state in ["hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, hover)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_color_override("font_outline_color", Color(0.025, 0.014, 0.02, 0.8))
	btn.add_theme_color_override("font_color", COL_TEXT.lerp(accent, 0.28))
	btn.add_theme_color_override("font_hover_color", accent.lightened(0.42))
	btn.add_theme_color_override("font_pressed_color", accent)
	btn.add_theme_color_override("font_disabled_color", COL_TEXT_DIM.darkened(0.36))
	btn.add_theme_color_override("icon_hover_color", Color(1.35, 1.22, 1.05))

static func wash(color: Color, radial := true, horizontal := false) -> TextureRect:
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([color, Color(color, 0)])
	ramp.width = 128
	ramp.height = 64
	if radial:
		ramp.fill = GradientTexture2D.FILL_RADIAL
		ramp.fill_from = Vector2(0.5, 0.5)
		ramp.fill_to = Vector2(1, 0.5)
	else:
		ramp.fill_to = Vector2.RIGHT if horizontal else Vector2.DOWN
	var art := TextureRect.new()
	art.texture = ramp
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

static func backdrop(parent: Control) -> void:
	# One soft light behind the content; no nested frames.
	var light := wash(Color(0.32, 0.18, 0.09, 0.38))
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(light)

static func illuminate(btn: BaseButton, art: Control) -> void:
	var light := func(on: bool):
		if not is_instance_valid(art) or btn.disabled:
			return
		if art.has_meta("light"):
			var previous: Tween = art.get_meta("light")
			if previous.is_valid(): previous.kill()
		art.pivot_offset = art.size * 0.5
		var tw := art.create_tween().set_parallel()
		art.set_meta("light", tw)
		tw.tween_property(art, "scale", Vector2.ONE * (1.13 if on else 1.0), 0.16)
		tw.tween_property(art, "modulate", Color(1.5,1.3,1.08) if on else Color.WHITE, 0.16)
	btn.mouse_entered.connect(light.bind(true))
	btn.mouse_exited.connect(light.bind(false))
	btn.focus_entered.connect(light.bind(true))
	btn.focus_exited.connect(light.bind(false))

static func inscription(words: String, px: int, tint: Color) -> Label:
	var lbl := Label.new()
	lbl.text = words
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", tint)
	lbl.add_theme_color_override("font_outline_color", Color(0.025, 0.015, 0.02, 0.85))
	lbl.add_theme_constant_override("outline_size", 3)
	return lbl

static func make_hp_bar_styles(fill_color: Color = COL_CRIMSON) -> Dictionary:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.08, 0.09, 0.92)
	bg.border_color = Color(0.38, 0.30, 0.24)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(5)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(4)
	return {"bg": bg, "fill": fill}

static var _icon_cache: Dictionary = {}

static func load_tex(path: String) -> Texture2D:
	if _icon_cache.has(path):
		return _icon_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	else:
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(path)) == OK:
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_icon_cache[path] = tex
	return tex

const TREASURE_RELICS := [
	"acacia_bark", "cheetah_claw", "amber_shard", "cracked_fang",
	"thorny_collar", "swift_anklet", "hunters_compass", "crimson_vial",
	"venom_gland", "lion_tooth", "iron_bracer", "ancestral_mask",
	"herbal_pouch", "war_drum", "bone_talisman", "golden_mane",
]
const STARTER_RELICS := [
	"savage_fang", "jungle_charm", "storm_plume",
	"serrated_tooth", "lunar_fang", "sunscale",
]
const TURN_RELICS := ["watchful_eye", "sun_vessel", "resting_stone", "second_sunrise"]

const WILD_RELICS := [
	"river_knot", "opal_husk", "ember_talon", "vine_knot",
	"sky_ring", "reef_fin", "moon_paw", "amber_ant",
	"tandem_bell", "geode_shell", "jade_hourglass", "red_flask",
	"living_deck", "trail_bond", "moonlit_reed", "shackled_mane",
]

const SPIRIT_RELICS := [
	"foxfire_wick", "trail_star", "crag_hammer", "granite_hoof", "falling_star",
	"spring_gourd", "torrent_stone", "reed_flute", "lotus_pearl", "jade_shell",
	"coal_scale", "live_coal", "dawn_feather", "sun_nectar", "molten_anvil",
	"comet_pendant", "silk_spindle", "royal_plume", "horizon_lens", "honeycomb",
	"porcupine_quills", "sparrow_whistle", "copper_buckle", "spotted_fang", "rainbow_scarab",
]

# The painted gutters are slightly offset from an even grid.
const SPIRIT_X := [0, 246, 496, 742, 993, 1254]
const SPIRIT_Y := [0, 254, 501, 745, 995, 1254]

static func _atlas_icon(id: String, atlas: Texture2D, region: Rect2) -> Texture2D:
	var key := "relics/" + id
	if not _icon_cache.has(key):
		var frame := AtlasTexture.new()
		frame.atlas = atlas
		frame.region = region
		frame.filter_clip = true
		_icon_cache[key] = frame
	return _icon_cache[key]

const BOON_ICONS := ["solar_flare","lunar_veil","shooting_star","molten_hammer","obsidian_shield",
	"tempered_blade","garden_lotus","thorn_blossom","moonflower","golden_orchid",
	"fortune_thread","destiny_thread","rebirth_thread","hidden_path","river_life",
	"phoenix","kings_weakness","quill_trial","reed_trial","lily_trial",
	"scale_trial","sky_trial","sands_of_time","trail_satchel","bloodmoon_idol"]
const GIFT_ICONS := ["ancient_footprints","dawn_dial","cursed_fang","echo_shell",
	"obsidian_crown","marsh_light","sacred_bark_idol","live_coal",
	"burning_hooves","stampede_horn","bronze_horns","heart_of_the_herd",
	"shackled_mane","sunstone_amulet","last_stand","rhino_aegis"]

static func blessing_art(card: Dictionary) -> Texture2D:
	if card.has("token_icon"):
		return icon("relics",card.token_icon)
	var atlas := load_tex(card.art)
	var cell := atlas.get_size() / Vector2(5,6)
	var tile := int(card.tile)
	var pos := Vector2(tile % 5, floori(tile / 5.0)) * cell
	return _atlas_icon("card_"+card.id,atlas,Rect2(pos,cell).grow(-5))

static var gift_cards := {}
const EDIT_ICONS := [
	"travel_light", "scout_ahead", "stonecarving", "canyon_echo", "read_the_stars",
	"written_in_stars", "wash_away", "still_waters", "silent_wing", "prune_and_grow",
	"grafting", "feed_the_fire", "white_heat", "rise_again", "masterwork",
	"twin_hammers", "twin_moons", "change_your_destiny", "unravel", "battle_plan",
]

static func icon(category: String, id: String) -> Texture2D:
	if category == "relics" and id == "amber_comb":
		return _atlas_icon(id, preload("res://assets/art/market/badger.png"), Rect2(44,670,530,530))
	if category == "relics" and id == "broken_fang":
		return load_tex("res://assets/art/icons/relics/broken_fang.svg")
	if category == "relics" and id in TREASURE_RELICS:
		var atlas := preload("res://assets/art/icons/relics/treasure_relics.png")
		var index := TREASURE_RELICS.find(id)
		# Centre the 310px tiles between the painted gutters.
		var x: int = [8, 318, 625, 944][index % 4]
		var y: int = [4, 316, 630, 943][floori(index / 4.0)]
		return _atlas_icon(id, atlas, Rect2(x, y, 310, 310))
	if category == "relics" and id in STARTER_RELICS:
		var atlas := preload("res://assets/art/icons/relics/starter_relics.png")
		var index := STARTER_RELICS.find(id)
		var cell := atlas.get_size() / Vector2(3, 2)
		return _atlas_icon(id, atlas, Rect2(Vector2(index % 3, floori(index / 3.0)) * cell, cell))
	if category == "relics" and id == "hushbell":
		return load_tex("res://assets/art/icons/relics/hushbell.svg")
	if category == "relics" and id in TURN_RELICS:
		var atlas := load_tex("res://assets/art/icons/relics/turn_relics.svg")
		var index := TURN_RELICS.find(id)
		var cell := atlas.get_size() / 2.0
		return _atlas_icon(id, atlas, Rect2(Vector2(index % 2, floori(index / 2.0)) * cell, cell))
	if category == "relics" and gift_cards.has(id):
		return blessing_art(gift_cards[id])
	if category == "relics" and id in EDIT_ICONS:
		var atlas := load_tex("res://assets/art/icons/relics/deck_gifts.svg")
		var index := EDIT_ICONS.find(id)
		return _atlas_icon(id, atlas, Rect2((index % 5) * 128, floori(index / 5.0) * 128, 128, 128))
	if category == "relics" and id in BOON_ICONS:
		var atlas := load_tex("res://assets/art/icons/relics/boons.png")
		var cell := atlas.get_size() / 5.0
		var index := BOON_ICONS.find(id)
		return _atlas_icon(id,atlas,Rect2(Vector2(index%5,floori(index/5.0))*cell,cell).grow(-1))
	if category == "relics" and id in GIFT_ICONS:
		var atlas := load_tex("res://assets/art/icons/relics/gifts.png")
		var cell := atlas.get_size() / 4.0
		var index := GIFT_ICONS.find(id)
		return _atlas_icon(id,atlas,Rect2(Vector2(index%4,floori(index/4.0))*cell,cell).grow(-2))
	if category == "relics" and id.begins_with("slash_"):
		return load_tex("res://assets/art/icons/relics/%s.tres" % id)
	if category == "relics" and id in WILD_RELICS:
		var atlas := preload("res://assets/art/icons/relics/wild_relics.png")
		var cell := atlas.get_size() / 4.0
		var index := WILD_RELICS.find(id)
		return _atlas_icon(id, atlas, Rect2(Vector2(index % 4, floori(index / 4.0)) * cell, cell).grow(-2))
	if category == "relics" and id in SPIRIT_RELICS:
		var index := SPIRIT_RELICS.find(id)
		var x := index % 5
		var y := floori(index / 5.0)
		var region := Rect2(SPIRIT_X[x], SPIRIT_Y[y], SPIRIT_X[x+1]-SPIRIT_X[x], SPIRIT_Y[y+1]-SPIRIT_Y[y])
		return _atlas_icon(id, preload("res://assets/art/icons/relics/spirit_relics.png"), region)
	var file := id if id.ends_with(".svg") else id + ".png"
	return load_tex("res://assets/art/icons/%s/%s" % [category, file])

static func menu_button() -> Button:
	var button := Button.new()
	button.text = "Menu"
	button.custom_minimum_size = Vector2(92, 36)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_constant_override("h_separation", 9)
	set_btn_icon(button, "ui", "menu.svg", 19)
	style_button(button)
	return button

static func make_icon(category: String, id: String, px: int = 20) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = icon(category, id)
	if category == "relics" and (id in TREASURE_RELICS or id in STARTER_RELICS):
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if category == "relics" and gift_cards.has(id):
		var art := tr.texture as AtlasTexture
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/ui/LegendaryRelic.gdshader")
		var origin := art.region.position / art.atlas.get_size()
		var extent := art.region.size / art.atlas.get_size()
		mat.set_shader_parameter("tile", Vector4(origin.x, origin.y, extent.x, extent.y))
		tr.material = mat
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

static func set_btn_icon(btn: Button, category: String, id: String, px: int = 22) -> void:
	var tex := icon(category, id)
	if tex != null:
		btn.icon = tex
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if btn.text != "" else HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_constant_override("icon_max_width", px)

static func rarity_color(rarity: String) -> Color:
	match rarity:
		"legendary": return Color("ffaf45")
		"rare": return Color(0.98, 0.78, 0.24)
		"uncommon": return Color(0.36, 0.74, 0.96)
		"boss": return Color(0.92, 0.28, 0.35)
		"special": return Color(0.68, 0.56, 0.78)
		_: return Color(0.64, 0.58, 0.50)

static func hero_card_tint(hero: String) -> Color:
	match hero:
		"tiger": return Color(0.28, 0.13, 0.10, 0.98)
		"chimp": return Color(0.11, 0.24, 0.17, 0.98)
		"eagle": return Color(0.10, 0.19, 0.29, 0.98)
		"shark": return Color(0.08, 0.20, 0.25, 0.98)
		"wolf": return Color(0.16, 0.13, 0.27, 0.98)
		"anteater": return Color(0.27, 0.18, 0.10, 0.98)
		"badger": return Color("502619")
		"python": return Color("103a29")
		"armadillo": return Color("123d3c")
		"duo": return Color(0.21, 0.21, 0.10, 0.98)
		"status": return Color(0.16, 0.14, 0.17, 0.98)
		_: return Color(0.22, 0.19, 0.16, 0.98)
