class_name CardWidget
extends PanelContainer

signal card_clicked(widget: CardWidget)
signal card_pressed(widget: CardWidget, global_pointer: Vector2)
signal card_hovered(widget: CardWidget, hovered: bool)

var card_data: Dictionary = {}
var playable: bool = true
var conditional_active: bool = false
var in_combat_hand: bool = false
var selected: bool = false
var hover_lift: bool = true
var base_scale: Vector2 = Vector2.ONE

# Arc layout metadata (used by CombatScreen's curved hand arc)
var arc_pos: Vector2 = Vector2.ZERO
var arc_rot: float = 0.0
var arc_z: int = 0

var _cost_panel: PanelContainer
var _cost_label: Label
var _title_label: Label
var _art_panel: PanelContainer
var _art_rect: TextureRect
var _type_label: Label
var _desc_rtl: RichTextLabel
var _frame_style: StyleBoxFlat
var _art_style: StyleBoxFlat

func _init() -> void:
	custom_minimum_size = Vector2(154, 222)
	size = Vector2(154, 222)
	mouse_filter = Control.MOUSE_FILTER_STOP
	pivot_offset = Vector2(77, 222)

func setup(card: Dictionary, preview_dmg: int = -1, preview_blk: int = -1, can_play: bool = true, is_conditional: bool = false, is_hand_card: bool = false) -> void:
	card_data = card
	playable = can_play
	conditional_active = is_conditional
	in_combat_hand = is_hand_card
	if _title_label == null:
		_build_ui()
	refresh(preview_dmg, preview_blk, can_play, is_conditional)

func _build_ui() -> void:
	_frame_style = UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD_DIM, 11, 3)
	_frame_style.content_margin_left = 8
	_frame_style.content_margin_right = 8
	_frame_style.content_margin_top = 6
	_frame_style.content_margin_bottom = 8
	add_theme_stylebox_override("panel", _frame_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	# Header row: energy orb + title
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header)

	_cost_panel = PanelContainer.new()
	_cost_panel.custom_minimum_size = Vector2(28, 28)
	_cost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var orb_sb := StyleBoxFlat.new()
	orb_sb.bg_color = Color(0.86, 0.54, 0.14)
	orb_sb.border_color = Color(1.0, 0.88, 0.45)
	orb_sb.set_border_width_all(2)
	orb_sb.set_corner_radius_all(14)
	_cost_panel.add_theme_stylebox_override("panel", orb_sb)
	header.add_child(_cost_panel)

	_cost_label = Label.new()
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cost_label.add_theme_font_size_override("font_size", 15)
	_cost_label.add_theme_color_override("font_color", Color.WHITE)
	_cost_label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03))
	_cost_label.add_theme_constant_override("outline_size", 3)
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_panel.add_child(_cost_label)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.clip_text = true
	_title_label.add_theme_font_size_override("font_size", 13)
	_title_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.03))
	_title_label.add_theme_constant_override("outline_size", 2)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_title_label)

	# Art frame (silhouette adapts by card type: angular Attack, shield Skill, emblematic Power)
	_art_panel = PanelContainer.new()
	_art_panel.custom_minimum_size = Vector2(134, 84)
	_art_panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_style = StyleBoxFlat.new()
	_art_style.bg_color = Color(0.06, 0.05, 0.06)
	_art_style.border_color = Color(0.45, 0.36, 0.24)
	_art_style.set_border_width_all(0)
	_art_style.set_corner_radius_all(5)
	_art_panel.add_theme_stylebox_override("panel", _art_style)
	vbox.add_child(_art_panel)

	_art_rect = TextureRect.new()
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.custom_minimum_size = Vector2(130, 80)
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_panel.add_child(_art_rect)

	# Type banner
	_type_label = Label.new()
	_type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_type_label.add_theme_font_size_override("font_size", 9)
	_type_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	_type_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_type_label)

	# Description box with RichTextLabel for green/red live calculated numbers
	var desc_bg := PanelContainer.new()
	desc_bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.08, 0.06, 0.07, 0.34)
	dsb.set_corner_radius_all(6)
	dsb.content_margin_left = 5
	dsb.content_margin_right = 5
	dsb.content_margin_top = 4
	dsb.content_margin_bottom = 4
	desc_bg.add_theme_stylebox_override("panel", dsb)
	vbox.add_child(desc_bg)

	_desc_rtl = RichTextLabel.new()
	_desc_rtl.bbcode_enabled = true
	_desc_rtl.scroll_active = false
	_desc_rtl.fit_content = false
	_desc_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_rtl.custom_minimum_size = Vector2(122, 0)
	_desc_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desc_rtl.add_theme_font_size_override("normal_font_size", 12)
	_desc_rtl.add_theme_font_size_override("bold_font_size", 12)
	_desc_rtl.add_theme_color_override("default_color", UITheme.COL_TEXT)
	_desc_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_bg.add_child(_desc_rtl)
	_desc_rtl.resized.connect(_fit_description)
	_title_label.resized.connect(_fit_title)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func refresh(preview_dmg: int = -1, preview_blk: int = -1, can_play: bool = true, is_conditional: bool = false) -> void:
	playable = can_play
	conditional_active = is_conditional
	var cost: int = int(card_data.get("cost", 0))
	_cost_label.text = "-" if cost < 0 else str(cost)
	_cost_panel.visible = (cost >= 0)
	_cost_label.add_theme_color_override("font_color", Color.WHITE if can_play else Color(1.0, 0.35, 0.32))

	_title_label.text = GameData.get_card_display_name(card_data)
	_title_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.52) if card_data.get("upgraded", false) else UITheme.COL_TEXT)

	var art_path: String = str(card_data.get("art", ""))
	if art_path != "":
		_art_rect.texture = UITheme.load_tex(art_path)

	var ctype_raw: String = str(card_data.get("type", "skill"))
	var ctype: String = ctype_raw.to_upper()
	_type_label.text = ctype
	_type_label.add_theme_color_override("font_color", UITheme.rarity_color(str(card_data.get("rarity", "common"))).lightened(0.3))

	# Distinct art frame silhouettes by card type
	match ctype_raw:
		"attack":
			_art_style.set_corner_radius_all(2)
			_art_style.border_color = Color(0.86, 0.34, 0.20)
		"power":
			_art_style.set_corner_radius_all(34)
			_art_style.border_color = Color(0.96, 0.78, 0.24)
		"status", "curse":
			_art_style.set_corner_radius_all(4)
			_art_style.border_color = Color(0.50, 0.35, 0.56)
		_:
			_art_style.set_corner_radius_all(12)
			_art_style.border_color = Color(0.36, 0.70, 0.78)

	var rules := GameData.get_card_description_bbcode(card_data, preview_dmg, preview_blk)
	for word in ["Scent","Fetch","Momentum","Plating","Crystal","Weak","Bleed","Vulnerable","Frail","Poison","Strength","Metallicize","Block","Dexterity","Thorns","Artifact","Ritual","Regen"]:
		if word in rules:
			var tint: Color = KeywordTooltip.KEYWORD_DEFS[word].color
			rules = rules.replace(word, "[color=#%s]%s[/color]" % [tint.lightened(0.38).to_html(false), word])
	_desc_rtl.text = "[center]" + rules + "[/center]"
	_apply_frame_glow(false)
	_fit_title()
	_fit_description()

func _fit_title() -> void:
	if _title_label.size.x <= 0:
		return
	var font := _title_label.get_theme_font("font")
	var points := 13
	while points > 10 and font.get_string_size(_title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > _title_label.size.x:
		points -= 1
	if _title_label.get_theme_font_size("font_size") != points:
		_title_label.add_theme_font_size_override("font_size", points)

func _fit_description() -> void:
	if _desc_rtl.size.x < 100:
		return
	# Give longer rules more of the fixed card height.
	var height := clampi(144 - _desc_rtl.get_content_height(), 38, 84)
	if _art_panel.custom_minimum_size.y != height:
		_art_panel.custom_minimum_size.y = height
		_art_rect.custom_minimum_size.y = height - 4

func _apply_frame_glow(hovered: bool) -> void:
	if _frame_style == null:
		return
	var bg_col := UITheme.hero_card_tint(str(card_data.get("hero", "neutral")))
	var border_col := UITheme.rarity_color(str(card_data.get("rarity", "common")))
	if not playable:
		bg_col = bg_col.darkened(0.34)
		border_col = border_col.darkened(0.48)
		_frame_style.shadow_color = Color(0, 0, 0, 0.40)
		_frame_style.shadow_size = 5
		_frame_style.set_border_width_all(1)
	elif selected or hovered:
		border_col = Color(1.0, 0.90, 0.34)
		_frame_style.shadow_color = Color(1.0, 0.84, 0.24, 0.80)
		_frame_style.shadow_size = 14
		_frame_style.set_border_width_all(2)
	elif in_combat_hand and conditional_active:
		# Golden conditional combo glow (e.g. Execution Maul vs Vulnerable, Hemorrhage vs Bleed, Catalyst vs Poison)
		border_col = Color(1.0, 0.82, 0.20)
		_frame_style.shadow_color = Color(1.0, 0.78, 0.14, 0.85)
		_frame_style.shadow_size = 14
		_frame_style.set_border_width_all(2)
	elif in_combat_hand:
		# Soft Slay-the-Spire cyan/teal playable glow
		border_col = border_col.lerp(Color(0.35, 0.92, 0.98), 0.45)
		_frame_style.shadow_color = Color(0.24, 0.86, 0.96, 0.29)
		_frame_style.shadow_size = 6
		_frame_style.set_border_width_all(1)
	else:
		_frame_style.shadow_color = Color(0, 0, 0, 0.45)
		_frame_style.shadow_size = 6
		_frame_style.set_border_width_all(1)

	_frame_style.bg_color = bg_col
	_frame_style.border_color = border_col
	modulate = Color.WHITE if playable else Color(0.75, 0.72, 0.72, 0.92)

func set_selected(is_sel: bool) -> void:
	selected = is_sel
	_apply_frame_glow(false)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_pressed.emit(self, get_global_transform() * event.position)
		card_clicked.emit(self)

func _on_mouse_entered() -> void:
	card_hovered.emit(self, true)
	if hover_lift and not in_combat_hand:
		z_index = 35
		_apply_frame_glow(true)
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(self, "scale", base_scale * 1.22, 0.10)
	elif in_combat_hand:
		_apply_frame_glow(true)

func _on_mouse_exited() -> void:
	card_hovered.emit(self, false)
	if hover_lift and not in_combat_hand:
		z_index = 0
		_apply_frame_glow(false)
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(self, "scale", base_scale, 0.10)
	elif in_combat_hand:
		_apply_frame_glow(false)
