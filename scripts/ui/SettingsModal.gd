class_name SettingsModal
extends ColorRect

# Slay-the-Spire style Settings overlay with independent Master, SFX, Music, and Ambience volume sliders.

var _master_slider: HSlider
var _sfx_slider: HSlider
var _music_slider: HSlider
var _ambience_slider: HSlider

var _master_val: Label
var _sfx_val: Label
var _music_val: Label
var _ambience_val: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.02, 0.03, 0.98)
	visible = false
	z_index = 140

	UITheme.backdrop(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(490, 380)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 8)
	title_row.add_child(UITheme.make_icon("ui", "settings", 26))
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	title_row.add_child(title)
	vbox.add_child(title_row)

	var r_master := _make_slider_row("Master Volume", AudioManager.master_vol, func(v: float):
		AudioManager.set_master_vol(v)
		_master_val.text = "%d%%" % int(round(v * 100.0))
	)
	_master_slider = r_master["slider"]
	_master_val = r_master["label"]
	vbox.add_child(r_master["row"])

	var r_sfx := _make_slider_row("Sound Effects (SFX)", AudioManager.sfx_vol, func(v: float):
		AudioManager.set_sfx_vol(v)
		_sfx_val.text = "%d%%" % int(round(v * 100.0))
	)
	_sfx_slider = r_sfx["slider"]
	_sfx_val = r_sfx["label"]
	var test_btn := Button.new()
	test_btn.text = "Test"
	test_btn.custom_minimum_size = Vector2(54, 28)
	UITheme.style_button(test_btn, UITheme.COL_GOLD_DIM)
	test_btn.pressed.connect(func(): AudioManager.play("gold", 0.0))
	(r_sfx["row"] as HBoxContainer).add_child(test_btn)
	vbox.add_child(r_sfx["row"])

	var r_music := _make_slider_row("Music", AudioManager.music_vol, func(v: float):
		AudioManager.set_music_vol(v)
		_music_val.text = "%d%%" % int(round(v * 100.0))
	)
	_music_slider = r_music["slider"]
	_music_val = r_music["label"]
	vbox.add_child(r_music["row"])

	var r_amb := _make_slider_row("Ambience", AudioManager.ambience_vol, func(v: float):
		AudioManager.set_ambience_vol(v)
		_ambience_val.text = "%d%%" % int(round(v * 100.0))
	)
	_ambience_slider = r_amb["slider"]
	_ambience_val = r_amb["label"]
	vbox.add_child(r_amb["row"])

	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	vbox.add_child(options)
	var speed := OptionButton.new()
	for rate in [0.75, 1.0, 1.5, 2.0]:
		speed.add_item("Animation   %s×" % rate)
	speed.select([0.75, 1.0, 1.5, 2.0].find(Engine.time_scale))
	speed.item_selected.connect(func(i): Engine.time_scale = [0.75, 1.0, 1.5, 2.0][i])
	options.add_child(speed)
	var reading := OptionButton.new()
	for points in [14, 16, 18]:
		reading.add_item("Card tips   %d pt" % points)
	reading.select((AudioManager.reading_size - 14) >> 1)
	reading.item_selected.connect(func(i): AudioManager.reading_size = 14 + 2 * i)
	options.add_child(reading)
	var display := CheckButton.new()
	display.text = "Fullscreen"
	display.button_pressed = AudioManager.fullscreen
	display.toggled.connect(AudioManager.set_fullscreen)
	options.add_child(display)
	var controls := Label.new()
	controls.text = "CONTROLS\n1–9   Select card     •     Drag to play     •     Right-click / Esc   Cancel\nE or Space   End turn     •     A   Draw pile     •     S   Discard pile\nM   Map     •     D   Deck     •     Right-click potion   Options"
	controls.add_theme_font_size_override("font_size", 14)
	controls.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vbox.add_child(controls)

	if OS.get_name() in ["macOS", "Windows"]:
		vbox.add_child(preload("res://scripts/ui/UpdatePanel.gd").new())

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 18)
	vbox.add_child(footer)

	var close_btn := Button.new()
	close_btn.text = "Done"
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(close_btn, UITheme.COL_GOLD)
	close_btn.pressed.connect(func():
		AudioManager.play("click")
		AudioManager.save_settings()
		visible = false
	)
	footer.add_child(close_btn)

func open_settings() -> void:
	_master_slider.set_value_no_signal(AudioManager.master_vol)
	_sfx_slider.set_value_no_signal(AudioManager.sfx_vol)
	_music_slider.set_value_no_signal(AudioManager.music_vol)
	_ambience_slider.set_value_no_signal(AudioManager.ambience_vol)
	_master_val.text = "%d%%" % int(round(AudioManager.master_vol * 100.0))
	_sfx_val.text = "%d%%" % int(round(AudioManager.sfx_vol * 100.0))
	_music_val.text = "%d%%" % int(round(AudioManager.music_vol * 100.0))
	_ambience_val.text = "%d%%" % int(round(AudioManager.ambience_vol * 100.0))
	visible = true

func _make_slider_row(label_txt: String, initial: float, on_change: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(160, 0)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.01
	sl.value = initial
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(on_change)
	row.add_child(sl)

	var val_lbl := Label.new()
	val_lbl.text = "%d%%" % int(round(initial * 100.0))
	val_lbl.custom_minimum_size = Vector2(44, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
	row.add_child(val_lbl)

	return {"row": row, "slider": sl, "label": val_lbl}
