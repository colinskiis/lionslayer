class_name TitleScreen
extends Control

signal history_pressed
signal hero_chosen(hero_id: String)
signal continue_run_pressed
signal compendium_pressed
signal settings_pressed
signal switch_profile_pressed

signal coop_requested(hero: String)
var difficulty := 0
var _level_button := Button.new()
var _level_picker := PopupPanel.new()
var _level_choices: Array[Button] = []
const LEVEL_COLORS := [Color("76dbb3"), Color("ff9166"), Color("df9aff")]
const LEVEL_HINTS := [
	"Original challenge. Energy relics can stack freely.",
	"Four base energy at most. Stronger bosses and enemies.",
	"Four base energy at most. The fiercest enemies in every act."
]
var _selected_hero: String = "tiger"

var _bg_rect: TextureRect
var _bg_fade_rect: TextureRect
var _hero_name_lbl: Label
var _hero_sub_lbl: Label
var _hp_lbl: Label
var _gold_lbl: Label
var _energy_lbl: Label
var _desc_lbl: Label
var _relic_icon: TextureRect
var _relic_name_lbl: Label
var _relic_desc_lbl: Label
var _rig_holder: Control
var _hero_rig: FighterRig
var _locked_box: PanelContainer
var _portrait_btns: Dictionary = {}
var _comic_btn := Button.new()
var _comic := preload("res://scripts/ui/ComicReader.gd").new()
var _embark_btn: Button
var _continue_row: CenterContainer
var _continue_btn: Button
var _profile_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	visibility_changed.connect(func():
		if visible:
			_refresh_profile_btn()
	)
	_refresh_profile_btn()
	_select_hero("tiger")

func _build_ui() -> void:
	# Full-bleed atmospheric savanna sunset background + cross-fade layer per hero
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.texture = UITheme.load_tex(GameData.ART_BG + "title_bg.png")
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	_bg_fade_rect = TextureRect.new()
	_bg_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_fade_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_fade_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_fade_rect.modulate.a = 0.0
	add_child(_bg_fade_rect)

	# Soft atmospheric darkening vignette (left side slightly deeper for floating typography readability, NO boxes!)
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.04, 0.02, 0.03, 0.44)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.offset_top = 20
	root_vbox.offset_bottom = -22
	root_vbox.offset_left = 48
	root_vbox.offset_right = -48
	root_vbox.add_theme_constant_override("separation", 8)
	add_child(root_vbox)

	# Top bar: Title + subtle top-right Compendium & Settings buttons
	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(top_bar)

	var left_box := HBoxContainer.new()
	left_box.custom_minimum_size = Vector2(240, 0)
	left_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_bar.add_child(left_box)

	_profile_btn = Button.new()
	_profile_btn.custom_minimum_size = Vector2(180, 38)
	_profile_btn.add_theme_font_size_override("font_size", 13)
	_profile_btn.add_theme_constant_override("icon_max_width", 24)
	_profile_btn.tooltip_text = "Switch or Edit Profile"
	UITheme.style_button(_profile_btn, UITheme.COL_GOLD_DIM, Color(0.14, 0.10, 0.10, 0.86))
	_profile_btn.pressed.connect(func():
		AudioManager.play("click")
		switch_profile_pressed.emit()
	)
	left_box.add_child(_profile_btn)
	var coop := Button.new()
	coop.text = "Co-op"
	coop.custom_minimum_size = Vector2(76, 38)
	UITheme.style_button(coop, UITheme.COL_EMERALD)
	coop.pressed.connect(func(): coop_requested.emit(_selected_hero))
	left_box.add_child(coop)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	top_bar.add_child(title_col)

	var title := Label.new()
	title.text = "LION SLAYER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.03, 0.02))
	title.add_theme_constant_override("outline_size", 9)
	title_col.add_child(title)

	var sub := Label.new()
	sub.text = "Survive Five Acts and Overthrow the Lion Emperor"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.92, 0.86, 0.78))
	sub.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	sub.add_theme_constant_override("outline_size", 4)
	title_col.add_child(sub)

	var top_btns := HBoxContainer.new()
	top_btns.custom_minimum_size = Vector2(240, 0)
	top_btns.alignment = BoxContainer.ALIGNMENT_END
	top_btns.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_btns)

	var history := Button.new()
	history.text = "Run History"
	history.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(history, UITheme.COL_GOLD_DIM)
	history.pressed.connect(history_pressed.emit)
	top_btns.add_child(history)
	var comp_btn := Button.new()
	comp_btn.text = "Compendium"
	UITheme.set_btn_icon(comp_btn, "ui", "compendium", 20)
	comp_btn.custom_minimum_size = Vector2(138, 38)
	comp_btn.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(comp_btn, UITheme.COL_GOLD, Color(0.14, 0.10, 0.10, 0.86))
	comp_btn.pressed.connect(func():
		AudioManager.play("click")
		compendium_pressed.emit()
	)
	top_btns.add_child(comp_btn)

	var set_btn := Button.new()
	set_btn.text = ""
	set_btn.tooltip_text = "Settings and controls"
	UITheme.set_btn_icon(set_btn, "ui", "settings", 20)
	set_btn.custom_minimum_size = Vector2(40, 38)
	UITheme.style_button(set_btn, UITheme.COL_GOLD_DIM, Color(0.14, 0.10, 0.10, 0.86))
	set_btn.pressed.connect(func():
		AudioManager.play("click")
		settings_pressed.emit()
	)
	top_btns.add_child(set_btn)

	# Main Hero Showcase area (NO BOXES — floating left info + huge animated hero on right!)
	var showcase := HBoxContainer.new()
	showcase.size_flags_vertical = Control.SIZE_EXPAND_FILL
	showcase.alignment = BoxContainer.ALIGNMENT_CENTER
	showcase.add_theme_constant_override("separation", 40)
	root_vbox.add_child(showcase)

	# Left column: Clean floating hero details
	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.alignment = BoxContainer.ALIGNMENT_CENTER
	info_col.add_theme_constant_override("separation", 12)
	showcase.add_child(info_col)

	_hero_name_lbl = Label.new()
	_hero_name_lbl.add_theme_font_size_override("font_size", 44)
	_hero_name_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.02))
	_hero_name_lbl.add_theme_constant_override("outline_size", 7)
	info_col.add_child(_hero_name_lbl)

	_hero_sub_lbl = Label.new()
	_hero_sub_lbl.add_theme_font_size_override("font_size", 18)
	_hero_sub_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_hero_sub_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.02))
	_hero_sub_lbl.add_theme_constant_override("outline_size", 4)
	info_col.add_child(_hero_sub_lbl)

	# Inline stats strip (Heart HP • Gold • Energy)
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 18)
	info_col.add_child(stats_row)

	var hp_box := HBoxContainer.new(); hp_box.add_theme_constant_override("separation", 6)
	hp_box.add_child(UITheme.make_icon("ui", "heart", 22))
	_hp_lbl = Label.new()
	_hp_lbl.add_theme_font_size_override("font_size", 18)
	_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42))
	_hp_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_hp_lbl.add_theme_constant_override("outline_size", 4)
	hp_box.add_child(_hp_lbl)
	stats_row.add_child(hp_box)

	var gold_box := HBoxContainer.new(); gold_box.add_theme_constant_override("separation", 6)
	gold_box.add_child(UITheme.make_icon("ui", "gold", 22))
	_gold_lbl = Label.new()
	_gold_lbl.add_theme_font_size_override("font_size", 18)
	_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	_gold_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_gold_lbl.add_theme_constant_override("outline_size", 4)
	gold_box.add_child(_gold_lbl)
	stats_row.add_child(gold_box)

	var en_box := HBoxContainer.new(); en_box.add_theme_constant_override("separation", 6)
	en_box.add_child(UITheme.make_icon("ui", "energy", 22))
	_energy_lbl = Label.new()
	_energy_lbl.add_theme_font_size_override("font_size", 18)
	_energy_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	_energy_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_energy_lbl.add_theme_constant_override("outline_size", 4)
	en_box.add_child(_energy_lbl)
	stats_row.add_child(en_box)

	_comic_btn.text = "My Comic"
	_comic_btn.custom_minimum_size = Vector2(146, 40)
	_comic_btn.add_theme_font_size_override("font_size", 17)
	UITheme.set_btn_icon(_comic_btn, "ui", "compendium", 23)
	UITheme.style_button(_comic_btn, UITheme.COL_GOLD)
	_comic_btn.add_theme_stylebox_override("normal", UITheme.make_panel_style(Color("321f16"), UITheme.COL_GOLD, 8, 1))
	stats_row.add_child(_comic_btn)
	_comic_btn.pressed.connect(func():
		if not Compendium.is_hero_unlocked(_selected_hero):
			return
		AudioManager.play("card_draw")
		_comic.open(_selected_hero)
		root_vbox.visible = not _comic.visible
	)
	_comic.closed.connect(func():
		root_vbox.show()
		if is_visible_in_tree():
			_comic_btn.grab_focus()
	)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.custom_minimum_size = Vector2(480, 0)
	_desc_lbl.add_theme_font_size_override("font_size", 16)
	_desc_lbl.add_theme_color_override("font_color", Color(0.96, 0.93, 0.88))
	_desc_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_desc_lbl.add_theme_constant_override("outline_size", 4)
	info_col.add_child(_desc_lbl)

	# Starter relic row (floating cleanly with painted icon)
	var rel_row := HBoxContainer.new()
	rel_row.add_theme_constant_override("separation", 12)
	info_col.add_child(rel_row)

	_relic_icon = TextureRect.new()
	_relic_icon.custom_minimum_size = Vector2(44, 44)
	_relic_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_relic_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rel_row.add_child(_relic_icon)

	var rel_txt := VBoxContainer.new()
	rel_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rel_txt.add_theme_constant_override("separation", 2)
	rel_row.add_child(rel_txt)

	_relic_name_lbl = Label.new()
	_relic_name_lbl.add_theme_font_size_override("font_size", 16)
	_relic_name_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_relic_name_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_relic_name_lbl.add_theme_constant_override("outline_size", 4)
	rel_txt.add_child(_relic_name_lbl)

	_relic_desc_lbl = Label.new()
	_relic_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_relic_desc_lbl.add_theme_font_size_override("font_size", 14)
	_relic_desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.78))
	_relic_desc_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_relic_desc_lbl.add_theme_constant_override("outline_size", 3)
	rel_txt.add_child(_relic_desc_lbl)

	# Right column: Huge live animated FighterRig showcase!
	var rig_center := CenterContainer.new()
	rig_center.custom_minimum_size = Vector2(420, 380)
	showcase.add_child(rig_center)

	_rig_holder = Control.new()
	_rig_holder.custom_minimum_size = Vector2(360, 360)
	rig_center.add_child(_rig_holder)

	# Subtle ground shadow beneath showcase champion
	var shadow := UITheme.wash(Color(0.02,0.01,0.02,0.75))
	shadow.size = Vector2(250, 28)
	shadow.position = Vector2(55, 332)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig_holder.add_child(shadow)

	_hero_rig = FighterRig.new()
	_hero_rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rig_holder.add_child(_hero_rig)

	_locked_box = PanelContainer.new()
	_locked_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_locked_box.custom_minimum_size = Vector2(260, 290)
	_locked_box.offset_left = -130
	_locked_box.offset_right = 130
	_locked_box.offset_top = -155
	_locked_box.offset_bottom = 135
	_locked_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.02, 0.02, 0.03, 0.98), Color(0.32, 0.34, 0.38), 16, 3))
	_locked_box.visible = false
	_rig_holder.add_child(_locked_box)

	var q_lbl := Label.new()
	q_lbl.text = "?"
	q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_lbl.add_theme_font_size_override("font_size", 148)
	q_lbl.add_theme_color_override("font_color", Color(0.88, 0.88, 0.92))
	_locked_box.add_child(q_lbl)

	# Prominent centered Continue Saved Run banner button (shown whenever active profile has a saved run!)
	_continue_row = CenterContainer.new()
	_continue_row.visible = false
	root_vbox.add_child(_continue_row)

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE SAVED RUN  →"
	_continue_btn.custom_minimum_size = Vector2(480, 50)
	_continue_btn.add_theme_font_size_override("font_size", 17)
	_continue_btn.add_theme_constant_override("icon_max_width", 34)
	UITheme.style_button(_continue_btn, Color(0.36, 0.98, 0.58), Color(0.08, 0.28, 0.16, 0.96))
	_continue_btn.pressed.connect(func():
		AudioManager.play("click")
		continue_run_pressed.emit()
	)
	_continue_row.add_child(_continue_btn)

	# Bottom bar: Slay-the-Spire 2 style portrait selector strip + Embark button
	var bottom_bar := HBoxContainer.new()
	bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_bar.add_theme_constant_override("separation", 20)
	root_vbox.add_child(bottom_bar)

	_build_level_picker(bottom_bar)

	var roster_row := HBoxContainer.new()
	roster_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_row.alignment = BoxContainer.ALIGNMENT_CENTER
	roster_row.add_theme_constant_override("separation", 8)
	bottom_bar.add_child(roster_row)

	for hid in GameData.HEROES:
		var h: Dictionary = GameData.HEROES[hid]
		var pbtn := Button.new()
		pbtn.custom_minimum_size = Vector2(80, 94)
		pbtn.tooltip_text = "%s — %s" % [h["name"], h["title"]]
		pbtn.text = h["species"]
		pbtn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		pbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pbtn.icon = UITheme.load_tex(h["sprite"])
		pbtn.add_theme_constant_override("icon_max_width", 62)
		pbtn.add_theme_font_size_override("font_size", 13)
		var hero_key: String = hid
		pbtn.pressed.connect(func():
			AudioManager.play("click")
			_select_hero(hero_key)
		)
		roster_row.add_child(pbtn)
		_portrait_btns[hid] = pbtn

	_embark_btn = Button.new()
	_embark_btn.text = "EMBARK  →"
	_embark_btn.custom_minimum_size = Vector2(210, 62)
	_embark_btn.add_theme_font_size_override("font_size", 22)
	_embark_btn.pressed.connect(func():
		if not Compendium.is_hero_unlocked(_selected_hero):
			return
		AudioManager.play("click")
		hero_chosen.emit(_selected_hero)
	)
	bottom_bar.add_child(_embark_btn)
	add_child(_comic)

func refresh_unlocks() -> void:
	_refresh_profile_btn()
	_select_hero(_selected_hero)

func _build_level_picker(bar: HBoxContainer) -> void:
	_level_button.custom_minimum_size = Vector2(132, 62)
	_level_button.add_theme_font_size_override("font_size", 15)
	bar.add_child(_level_button)
	add_child(_level_picker)
	_level_picker.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("21191c"), UITheme.COL_GOLD_DIM, 14, 2))
	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	_level_picker.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var heading := Label.new()
	heading.text = "Choose difficulty"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", UITheme.COL_GOLD)
	column.add_child(heading)
	for level in RunState.LEVELS.size():
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(532, 64)
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(_select_level.bind(level))
		column.add_child(btn)
		_level_choices.append(btn)
	var note := Label.new()
	note.text = "Cards can always grant extra energy. Saved runs keep their difficulty."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", UITheme.COL_GOLD_DIM)
	column.add_child(note)
	_level_button.pressed.connect(func():
		_level_picker.popup_centered()
		_level_choices[difficulty].grab_focus()
	)
	_select_level(0)

func _select_level(level: int) -> void:
	difficulty = level
	_level_button.text = "DIFFICULTY\n%s  ▾" % RunState.LEVELS[level]
	_level_button.tooltip_text = LEVEL_HINTS[level]
	UITheme.style_button(_level_button, LEVEL_COLORS[level])
	for i in _level_choices.size():
		var btn := _level_choices[i]
		btn.text = ("✓  " if i == level else "") + RunState.LEVELS[i] + "\n" + LEVEL_HINTS[i]
		UITheme.style_button(btn, LEVEL_COLORS[i], LEVEL_COLORS[i].darkened(0.73) if i == level else Color("261e20"))
	if _level_picker.visible:
		_level_picker.hide()
		_level_button.grab_focus()

func _refresh_profile_btn() -> void:
	if _profile_btn == null:
		return
	var prof: Dictionary = Compendium.get_active_profile()
	_profile_btn.text = "  %s  ▾" % str(prof["name"])
	_profile_btn.icon = Compendium.get_profile_icon_texture(str(prof["icon"]))
	if _continue_row != null and _continue_btn != null:
		var has_save := RunState.has_saved_run()
		_continue_row.visible = has_save
		if has_save:
			var info := RunState.get_saved_run_info()
			var hid := str(info.get("hero_id", "tiger"))
			var sp := str(GameData.HEROES[hid]["species"]) if GameData.HEROES.has(hid) else "Hero"
			var act_num := int(info.get("act_index", 0)) + 1
			var flr := int(info.get("floor_num", 1))
			var cur_hp := int(info.get("hp", 0))
			var max_h := int(info.get("max_hp", 0))
			_continue_btn.icon = UITheme.load_tex(GameData.HEROES[hid]["sprite"]) if GameData.HEROES.has(hid) else null
			_continue_btn.text = "  CONTINUE RUN  •  %s  •  %s  (Act %d, Floor %d  •  %d/%d HP)  →" % [sp, RunState.LEVELS[info.difficulty], act_num, flr, cur_hp, max_h]

func _select_hero(hid: String) -> void:
	_comic.close()
	_selected_hero = hid
	var h: Dictionary = GameData.HEROES[hid]
	var accent: Color = h["accent"]
	var relic: Dictionary = GameData.RELICS[h["starter_relic"]]
	var unlocked: bool = Compendium.is_hero_unlocked(hid)

	# Smoothly cross-fade hero-themed title background
	var bg_file := "title_bg_%s.png" % hid if hid in ["chimp", "eagle", "shark", "wolf", "anteater"] else "title_bg.png"
	var bg_path := GameData.ART_BG + bg_file
	var new_bg := UITheme.load_tex(bg_path)
	if new_bg != null and _bg_rect.texture != new_bg:
		_bg_fade_rect.texture = _bg_rect.texture
		_bg_fade_rect.modulate.a = 1.0
		_bg_rect.texture = new_bg
		var btw := create_tween()
		btw.tween_property(_bg_fade_rect, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)

	if unlocked:
		_hero_name_lbl.text = str(h["name"]).to_upper()
		_hero_name_lbl.add_theme_color_override("font_color", accent.lightened(0.18))
		_hero_sub_lbl.text = "%s  •  %s" % [h["species"], h["title"]]
		_hp_lbl.text = "%d / %d HP" % [int(h["max_hp"]), int(h["max_hp"])]
		_gold_lbl.text = "%d Gold" % int(h["gold"])
		_energy_lbl.text = "%d Energy" % int(h["energy"])
		_desc_lbl.text = str(h["description"])
		_relic_icon.texture = UITheme.icon("relics", h["starter_relic"])
		_relic_icon.modulate = Color.WHITE
		_relic_name_lbl.text = "Starter Relic: %s" % relic["name"]
		_relic_desc_lbl.text = str(relic["desc"])
	else:
		_hero_name_lbl.text = "???  (LOCKED)"
		_hero_name_lbl.add_theme_color_override("font_color", Color(0.74, 0.78, 0.84))
		_hero_sub_lbl.text = "Secret Hero  •  ???"
		_hp_lbl.text = "?? / ?? HP"
		_gold_lbl.text = "?? Gold"
		_energy_lbl.text = "? Energy"
		var requirement := _unlock_requirement(hid)
		_desc_lbl.text = "%s\n\nProgress (%s)  •  %s" % [
			requirement["description"], requirement["progress"], requirement["checklist"],
		]
		_relic_icon.texture = UITheme.icon("relics", h["starter_relic"])
		_relic_icon.modulate = Color(0.05, 0.05, 0.06, 0.95)
		_relic_name_lbl.text = "Starter Relic: ???"
		_relic_desc_lbl.text = "Unlock this hero to reveal its starter relic."

	# Update live animated hero showcase (or black '?' box if locked!)
	_hero_rig.visible = unlocked
	_locked_box.visible = not unlocked
	if unlocked:
		_hero_rig.setup(UITheme.load_tex(h["sprite"]), 360.0, 350.0, true)
		_hero_rig.modulate = Color.WHITE
		_hero_rig.play_roar()

	# Style portrait buttons & Embark button
	for key in _portrait_btns.keys():
		var pb: Button = _portrait_btns[key]
		var kh: Dictionary = GameData.HEROES[key]
		var ka: Color = kh["accent"]
		var is_sel: bool = (str(key) == _selected_hero)
		var k_unlocked: bool = Compendium.is_hero_unlocked(str(key))
		if k_unlocked:
			pb.icon = UITheme.load_tex(kh["sprite"])
			pb.text = kh["species"]
			pb.add_theme_font_size_override("font_size", 13)
			pb.tooltip_text = "%s — %s" % [kh["name"], kh["title"]]
			UITheme.style_button(pb, Color(1.0, 0.88, 0.30) if is_sel else ka.darkened(0.35), ka.darkened(0.62) if is_sel else Color(0.10, 0.08, 0.09, 0.85))
			pb.modulate = Color.WHITE if is_sel else Color(0.87, 0.85, 0.85)
			if is_sel:
				pb.add_theme_stylebox_override("normal", pb.get_theme_stylebox("hover"))
				pb.add_theme_color_override("font_color", UITheme.COL_GOLD)
		else:
			pb.icon = null
			pb.text = "?"
			pb.add_theme_font_size_override("font_size", 44)
			var requirement := _unlock_requirement(str(key))
			pb.tooltip_text = "%s (%s)" % [requirement["description"], requirement["progress"]]
			UITheme.style_button(pb, Color(1.0, 0.88, 0.30) if is_sel else Color(0.34, 0.36, 0.40), Color(0.02, 0.02, 0.03, 0.98))
			pb.modulate = Color.WHITE if is_sel else Color(0.82, 0.82, 0.86)

	_comic_btn.disabled = not unlocked
	_comic_btn.tooltip_text = "Read the story of " + h.name if unlocked else "Unlock this hero to read their comic."
	_embark_btn.disabled = not unlocked
	if unlocked:
		_embark_btn.text = "EMBARK  →"
	else:
		_embark_btn.text = "LOCKED (%s)" % _unlock_requirement(hid)["progress"]
	UITheme.style_button(_embark_btn, Color(1.0, 0.88, 0.32) if unlocked else Color(0.42, 0.46, 0.52), accent.darkened(0.55) if unlocked else Color(0.14, 0.14, 0.18))


func _unlock_requirement(hero_id: String) -> Dictionary:
	if hero_id == "python":
		return {
			"description": "Beat the game with any hero on Slayer difficulty.",
			"progress": "1/1" if Compendium.is_hero_unlocked(hero_id) else "0/1",
			"checklist": "Defeat the Lion Emperor in Act V",
		}
	var act := "I" if hero_id == "shark" else "II"
	var required := Compendium.SHARK_UNLOCK_HEROES
	if hero_id == "wolf":
		required = Compendium.WOLF_UNLOCK_HEROES
	elif hero_id == "anteater":
		required = Compendium.ANTEATER_UNLOCK_HEROES
	elif hero_id == "duo":
		act = "III"
		required = Compendium.DUO_UNLOCK_HEROES
	elif hero_id == "armadillo":
		act = "III"
		required = Compendium.ARMADILLO_UNLOCK_HEROES
	var checklist := PackedStringArray()
	var count := 0
	for hero in required:
		var cleared: bool
		match act:
			"I": cleared = Compendium.has_beaten_act1_boss(hero)
			"II": cleared = Compendium.has_beaten_act2_boss(hero)
			_: cleared = Compendium.has_beaten_act3_boss(hero)
		var species: String = GameData.HEROES[hero]["species"]
		checklist.append("%s\u00a0%s" % ["✓" if cleared else "○", species.replace(" ", "\u00a0")])
		if cleared:
			count += 1
	var boss := "the Jade Queen (Act III)" if act == "III" else "the Act %s boss" % act
	return {
		"description": "Defeat %s with each hero below." % boss,
		"progress": "%d/%d" % [count, required.size()],
		"checklist": "  •  ".join(checklist),
	}
