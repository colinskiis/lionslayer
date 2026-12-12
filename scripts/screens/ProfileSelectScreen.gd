class_name ProfileSelectScreen
extends Control

signal profile_selected(profile_idx: int)
signal settings_pressed

var _rows_vbox: VBoxContainer
var _edit_modal: ColorRect
var _edit_title: Label
var _name_input: LineEdit
var _icon_btns: Dictionary = {}
var _editing_idx: int = 0
var _editing_icon: String = "hero:tiger"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	refresh_profiles()

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = UITheme.load_tex(GameData.ART_BG + "title_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.04, 0.02, 0.03, 0.62)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.offset_top = 24
	root_vbox.offset_bottom = -24
	root_vbox.offset_left = 48
	root_vbox.offset_right = -48
	root_vbox.add_theme_constant_override("separation", 18)
	add_child(root_vbox)

	# Top bar
	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(top_bar)

	var l_spacer := Control.new()
	l_spacer.custom_minimum_size = Vector2(80, 10)
	top_bar.add_child(l_spacer)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	top_bar.add_child(title_col)

	var title := Label.new()
	title.text = "LION SLAYER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.03, 0.02))
	title.add_theme_constant_override("outline_size", 8)
	title_col.add_child(title)

	var sub := Label.new()
	sub.text = "Choose a Hunter Profile  •  Customize Name & Icon Anytime"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.92, 0.86, 0.78))
	sub.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	sub.add_theme_constant_override("outline_size", 4)
	title_col.add_child(sub)

	var r_box := HBoxContainer.new()
	r_box.custom_minimum_size = Vector2(80, 0)
	r_box.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_child(r_box)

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
	r_box.add_child(set_btn)

	# Centered 5-profile list
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(center)

	_rows_vbox = VBoxContainer.new()
	_rows_vbox.add_theme_constant_override("separation", 12)
	center.add_child(_rows_vbox)

	_build_edit_modal()

func refresh_profiles() -> void:
	for c in _rows_vbox.get_children():
		_rows_vbox.remove_child(c)
		c.queue_free()

	var total_cards := GameData.CARDS.size()
	for i in range(Compendium.PROFILE_COUNT):
		var prof: Dictionary = Compendium.get_profile(i)
		var summ: Dictionary = Compendium.get_profile_summary(i)
		var is_active: bool = (i == Compendium.active_profile_idx)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(720, 78)
		var border_col := UITheme.COL_GOLD if is_active else Color(0.46, 0.36, 0.24, 0.85)
		var bg_col := Color(0.16, 0.12, 0.11, 0.92) if is_active else Color(0.10, 0.08, 0.09, 0.88)
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bg_col, border_col, 12, 2))
		_rows_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(row)

		# Icon frame
		var icon_frame := PanelContainer.new()
		icon_frame.custom_minimum_size = Vector2(58, 58)
		icon_frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.05, 0.06, 0.95), border_col, 10, 2))
		row.add_child(icon_frame)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(46, 46)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture = Compendium.get_profile_icon_texture(str(prof["icon"]))
		icon_frame.add_child(icon_rect)

		# Name + progress
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = str(prof["name"])
		name_lbl.add_theme_font_size_override("font_size", 21)
		name_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD if is_active else Color(0.96, 0.92, 0.84))
		info.add_child(name_lbl)

		var prog_lbl := Label.new()
		var has_saved_run := RunState.has_saved_run(i)
		var save_tag := "  •  Saved Run" if has_saved_run else ""
		if summ["has_data"] or has_saved_run:
			var extra := "  •  Shark Unlocked!" if summ["shark_unlocked"] else ""
			prog_lbl.text = "Slot %d  •  Act I Bosses: %d/3  •  Cards: %d/%d%s%s" % [i + 1, int(summ["bosses"]), int(summ["cards"]), total_cards, extra, save_tag]
			prog_lbl.add_theme_color_override("font_color", Color(0.36, 0.96, 0.62) if has_saved_run else (Color(0.38, 0.92, 1.0) if summ["shark_unlocked"] else Color(0.78, 0.74, 0.68)))
		else:
			prog_lbl.text = "Slot %d  •  New Profile" % (i + 1)
			prog_lbl.add_theme_color_override("font_color", Color(0.64, 0.60, 0.56))
		prog_lbl.add_theme_font_size_override("font_size", 13)
		info.add_child(prog_lbl)

		# Edit button
		var slot_idx: int = i
		var edit_btn := Button.new()
		edit_btn.text = "Edit"
		edit_btn.custom_minimum_size = Vector2(86, 42)
		edit_btn.add_theme_font_size_override("font_size", 14)
		UITheme.style_button(edit_btn, UITheme.COL_GOLD_DIM, Color(0.16, 0.12, 0.11, 0.92))
		edit_btn.pressed.connect(func():
			AudioManager.play("click")
			_open_edit_modal(slot_idx)
		)
		row.add_child(edit_btn)

		# Play / Select button
		var play_btn := Button.new()
		play_btn.text = "Play  →"
		play_btn.custom_minimum_size = Vector2(120, 42)
		play_btn.add_theme_font_size_override("font_size", 16)
		UITheme.style_button(play_btn, UITheme.COL_EMERALD if is_active else UITheme.COL_GOLD, Color(0.12, 0.26, 0.16, 0.95) if is_active else Color(0.24, 0.16, 0.10, 0.95))
		play_btn.pressed.connect(func():
			AudioManager.play("click")
			profile_selected.emit(slot_idx)
		)
		row.add_child(play_btn)

func _build_edit_modal() -> void:
	_edit_modal = ColorRect.new()
	_edit_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edit_modal.color = Color(0.02, 0.01, 0.02, 0.84)
	_edit_modal.z_index = 140
	_edit_modal.visible = false
	add_child(_edit_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edit_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 440)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.11, 0.08, 0.09, 0.98), UITheme.COL_GOLD, 16, 3))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	_edit_title = Label.new()
	_edit_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit_title.add_theme_font_size_override("font_size", 24)
	_edit_title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	v.add_child(_edit_title)

	var name_hdr := Label.new()
	name_hdr.text = "Profile Name"
	name_hdr.add_theme_font_size_override("font_size", 14)
	name_hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	v.add_child(name_hdr)

	_name_input = LineEdit.new()
	_name_input.max_length = 20
	_name_input.placeholder_text = "Enter profile name..."
	_name_input.custom_minimum_size = Vector2(0, 42)
	_name_input.add_theme_font_size_override("font_size", 17)
	_name_input.text_submitted.connect(func(_t): _save_edit())
	v.add_child(_name_input)

	var icon_hdr := Label.new()
	icon_hdr.text = "Choose Icon"
	icon_hdr.add_theme_font_size_override("font_size", 14)
	icon_hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	v.add_child(icon_hdr)

	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)

	_icon_btns.clear()
	for opt in Compendium.PROFILE_ICON_OPTIONS:
		var ikey: String = str(opt["key"])
		var ibtn := Button.new()
		ibtn.custom_minimum_size = Vector2(78, 76)
		ibtn.text = str(opt["label"])
		ibtn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		ibtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ibtn.icon = Compendium.get_profile_icon_texture(ikey)
		ibtn.add_theme_constant_override("icon_max_width", 42)
		ibtn.add_theme_font_size_override("font_size", 11)
		ibtn.pressed.connect(func():
			AudioManager.play("click")
			_select_edit_icon(ikey)
		)
		grid.add_child(ibtn)
		_icon_btns[ikey] = ibtn

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 18)
	v.add_child(btns)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	cancel_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(cancel_btn, UITheme.COL_GOLD_DIM)
	cancel_btn.pressed.connect(func():
		AudioManager.play("click")
		_edit_modal.visible = false
	)
	btns.add_child(cancel_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Profile"
	save_btn.custom_minimum_size = Vector2(160, 44)
	save_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(save_btn, UITheme.COL_EMERALD, Color(0.12, 0.28, 0.16))
	save_btn.pressed.connect(func():
		AudioManager.play("click")
		_save_edit()
	)
	btns.add_child(save_btn)

func _open_edit_modal(idx: int) -> void:
	_editing_idx = idx
	var prof: Dictionary = Compendium.get_profile(idx)
	_edit_title.text = "Edit Profile %d" % (idx + 1)
	_name_input.text = str(prof["name"])
	_select_edit_icon(str(prof["icon"]))
	_edit_modal.visible = true
	_name_input.grab_focus()
	_name_input.select_all()

func _select_edit_icon(ikey: String) -> void:
	_editing_icon = ikey
	for k in _icon_btns.keys():
		var b: Button = _icon_btns[k]
		var sel: bool = (str(k) == _editing_icon)
		UITheme.style_button(b, UITheme.COL_GOLD if sel else Color(0.38, 0.32, 0.28), Color(0.26, 0.20, 0.12, 0.96) if sel else Color(0.10, 0.08, 0.09, 0.90))
		b.modulate = Color.WHITE if sel else Color(0.80, 0.78, 0.78)

func _save_edit() -> void:
	Compendium.update_profile(_editing_idx, _name_input.text, _editing_icon)
	_edit_modal.visible = false
	refresh_profiles()

func close_edit_modal() -> bool:
	if _edit_modal != null and _edit_modal.visible:
		_edit_modal.visible = false
		return true
	return false
