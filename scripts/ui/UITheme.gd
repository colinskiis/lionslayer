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

static func make_panel_style(bg: Color = COL_PANEL, border: Color = COL_GOLD_DIM, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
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
	var normal := make_panel_style(bg, accent.darkened(0.25), 8, 2)
	var hover := make_panel_style(bg.lightened(0.14), accent, 8, 2)
	var pressed := make_panel_style(bg.darkened(0.18), accent.lightened(0.15), 8, 2)
	var disabled := make_panel_style(Color(0.12, 0.11, 0.11, 0.6), Color(0.32, 0.30, 0.28, 0.5), 8, 2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", accent)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.48, 0.45))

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

static func icon(category: String, id: String) -> Texture2D:
	return load_tex("res://assets/art/icons/%s/%s.png" % [category, id])

static func make_icon(category: String, id: String, px: int = 20) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = icon(category, id)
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
		"duo": return Color(0.21, 0.21, 0.10, 0.98)
		"status": return Color(0.16, 0.14, 0.17, 0.98)
		_: return Color(0.22, 0.19, 0.16, 0.98)
