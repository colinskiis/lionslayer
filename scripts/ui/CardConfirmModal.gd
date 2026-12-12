class_name CardConfirmModal
extends ColorRect

# Reusable dark-fantasy confirmation modal for Card Upgrades (Before -> After preview)
# and Card Removal (confirm before permanently deleting from deck).

signal confirmed
signal cancelled

var _title_label: Label
var _subtitle_label: Label
var _cards_row: HBoxContainer
var _confirm_btn: Button
var _cancel_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.02, 0.03, 0.84)
	visible = false
	z_index = 130
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 390)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 14, 3))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 24)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 14)
	_subtitle_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	vbox.add_child(_subtitle_label)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 24)
	vbox.add_child(_cards_row)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	vbox.add_child(btn_row)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(150, 44)
	_cancel_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(_cancel_btn, UITheme.COL_GOLD_DIM)
	_cancel_btn.pressed.connect(cancel)
	btn_row.add_child(_cancel_btn)

	_confirm_btn = Button.new()
	_confirm_btn.custom_minimum_size = Vector2(190, 44)
	_confirm_btn.add_theme_font_size_override("font_size", 16)
	_confirm_btn.pressed.connect(func():
		AudioManager.play("click")
		visible = false
		confirmed.emit()
	)
	btn_row.add_child(_confirm_btn)

func open_upgrade_preview(card: Dictionary) -> void:
	_clear_cards()
	_title_label.text = "UPGRADE CARD?"
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_subtitle_label.text = "Preview the forged upgrade before confirming:"
	_confirm_btn.text = "✓  Confirm Upgrade"
	UITheme.style_button(_confirm_btn, UITheme.COL_EMERALD, Color(0.12, 0.28, 0.16, 0.96))

	var before_cw := CardWidget.new()
	before_cw.hover_lift = false
	before_cw.setup(card.duplicate(true), -1, -1, true)
	_cards_row.add_child(before_cw)

	var arrow := Label.new()
	arrow.text = "➜"
	arrow.add_theme_font_size_override("font_size", 36)
	arrow.add_theme_color_override("font_color", Color(0.45, 0.98, 0.52))
	_cards_row.add_child(arrow)

	var upgraded_copy := card.duplicate(true)
	GameData.upgrade_card_instance(upgraded_copy)
	var after_cw := CardWidget.new()
	after_cw.hover_lift = false
	after_cw.setup(upgraded_copy, -1, -1, true)
	after_cw.set_selected(true)
	_cards_row.add_child(after_cw)

	visible = true
	_cancel_btn.grab_focus()

func open_remove_preview(card: Dictionary, gold_cost: int) -> void:
	_clear_cards()
	_title_label.text = "REMOVE CARD?"
	_title_label.add_theme_color_override("font_color", UITheme.COL_CRIMSON)
	_subtitle_label.text = "Permanently remove %s from your deck for %d Gold?" % [GameData.get_card_display_name(card), gold_cost]
	if RunState.hero_id == "anteater":
		_subtitle_label.text += "\n" + RunState.deck_hp_preview(card, -1)
	_confirm_btn.text = "Confirm Remove"
	UITheme.style_button(_confirm_btn, UITheme.COL_CRIMSON, Color(0.36, 0.10, 0.10, 0.96))

	var cw := CardWidget.new()
	cw.hover_lift = false
	cw.setup(card.duplicate(true), -1, -1, true)
	_cards_row.add_child(cw)

	visible = true
	_cancel_btn.grab_focus()

func cancel() -> void:
	AudioManager.play("click")
	hide()
	cancelled.emit()

func _clear_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()
