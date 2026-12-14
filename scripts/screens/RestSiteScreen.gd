class_name RestSiteScreen
extends Control

signal finished

var _status_label: Label
var _actions_row: HBoxContainer
var _smith_panel: PanelContainer
var _smith_grid: GridContainer
var _leave_btn: Button
var _revive_btn: Button
var _confirm_modal: CardConfirmModal
var _pending_upgrade_idx: int = -1
var _used: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = UITheme.load_tex(GameData.ART_BG + "campfire_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.05, 0.03, 0.05, 0.63)
	add_child(veil)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_top = 88
	vbox.offset_left = 40
	vbox.offset_right = -40
	vbox.offset_bottom = -76
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	add_child(vbox)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 10)
	title_row.add_child(UITheme.make_icon("map", "rest", 34))
	var title := Label.new()
	title.text = "SAVANNA CAMPFIRE"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1.0, 0.76, 0.30))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02))
	title.add_theme_constant_override("outline_size", 5)
	title_row.add_child(title)
	vbox.add_child(title_row)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 16)
	_status_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vbox.add_child(_status_label)

	_actions_row = HBoxContainer.new()
	_actions_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_actions_row.add_theme_constant_override("separation", 28)
	vbox.add_child(_actions_row)

	var rest_btn := Button.new()
	rest_btn.custom_minimum_size = Vector2(300, 128)
	rest_btn.add_theme_font_size_override("font_size", 17)
	rest_btn.name = "RestBtn"
	rest_btn.icon = UITheme.icon("ui", "heart")
	rest_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rest_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	rest_btn.add_theme_constant_override("icon_max_width", 58)
	UITheme.style_button(rest_btn, UITheme.COL_EMERALD, Color(0.11, 0.22, 0.14, 0.92))
	rest_btn.pressed.connect(_on_rest)
	_actions_row.add_child(rest_btn)

	var smith_btn := Button.new()
	smith_btn.custom_minimum_size = Vector2(300, 128)
	smith_btn.text = "SMITH\nUpgrade a Card in your Deck"
	smith_btn.icon = UITheme.icon("ui", "smith")
	smith_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	smith_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	smith_btn.add_theme_constant_override("icon_max_width", 58)
	smith_btn.add_theme_font_size_override("font_size", 17)
	smith_btn.name = "SmithBtn"
	UITheme.style_button(smith_btn, UITheme.COL_GOLD, Color(0.24, 0.16, 0.11, 0.92))
	smith_btn.pressed.connect(_on_open_smith)
	_actions_row.add_child(smith_btn)

	_revive_btn = Button.new()
	_revive_btn.text = "REVIVE SLASH\nRestore half his HP"
	_revive_btn.custom_minimum_size = Vector2(275, 128)
	_revive_btn.add_theme_font_size_override("font_size", 17)
	_revive_btn.icon = UITheme.icon("ui", "heart")
	_revive_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_revive_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	_revive_btn.add_theme_constant_override("icon_max_width", 58)
	UITheme.style_button(_revive_btn, UITheme.COL_GOLD)
	_revive_btn.pressed.connect(_on_revive)
	_actions_row.add_child(_revive_btn)

	# Smith deck grid (hidden until Smith is clicked)
	_smith_panel = PanelContainer.new()
	_smith_panel.visible = false
	_smith_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_smith_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 12, 2))
	vbox.add_child(_smith_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	_smith_panel.add_child(sv)

	var shdr := Label.new()
	shdr.text = "Select a Card to Upgrade:"
	shdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shdr.add_theme_font_size_override("font_size", 16)
	shdr.add_theme_color_override("font_color", UITheme.COL_GOLD)
	sv.add_child(shdr)

	var back_row := CenterContainer.new()
	sv.add_child(back_row)
	var back := Button.new()
	back.text = "← Back to Campfire"
	UITheme.style_button(back, UITheme.COL_GOLD_DIM)
	back.pressed.connect(func(): close_card_picker())
	back_row.add_child(back)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(scroll)

	_smith_grid = GridContainer.new()
	_smith_grid.columns = 6
	_smith_grid.add_theme_constant_override("h_separation", 12)
	_smith_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_smith_grid)

	var leave_wrap := CenterContainer.new()
	vbox.add_child(leave_wrap)

	_leave_btn = Button.new()
	_leave_btn.text = "Return to Map →"
	_leave_btn.custom_minimum_size = Vector2(220, 44)
	_leave_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(_leave_btn, UITheme.COL_GOLD)
	_leave_btn.pressed.connect(func():
		AudioManager.play("click")
		finished.emit()
	)
	leave_wrap.add_child(_leave_btn)

	_confirm_modal = CardConfirmModal.new()
	_confirm_modal.confirmed.connect(_on_confirm_upgrade)
	_confirm_modal.cancelled.connect(func(): _pending_upgrade_idx = -1)
	add_child(_confirm_modal)

func open_rest_site() -> void:
	_used = false
	_pending_upgrade_idx = -1
	_confirm_modal.visible = false
	_smith_panel.visible = false
	_actions_row.visible = true
	_revive_btn.text = "REVIVE SLASH\nRestore %d of %d HP" % [RunState.cub_revival_hp(), RunState.cub_max_hp]
	_revive_btn.visible = RunState.cub_max_hp > 0 and RunState.cub_hp == 0
	_status_label.text = "The embers crackle in the cool savanna night. Choose one action."
	if RunState.has_relic("golden_mane"):
		var healed := RunState.heal(10)
		if healed > 0:
			_status_label.text = "Golden Mane restored %d HP. Choose an action at the campfire." % healed

	var heal_amt := mini(RunState.max_hp - RunState.hp, int(float(RunState.max_hp) * 0.30))
	var rest_btn := _actions_row.get_node("RestBtn") as Button
	if RunState.has_relic("bloodmoon_idol"):
		rest_btn.disabled = true
		rest_btn.text = "REST (Blocked)\nBloodmoon Idol prevents resting"
		rest_btn.tooltip_text = "Blocked by Bloodmoon Idol: You can no longer Rest at Campfires."
	else:
		rest_btn.disabled = heal_amt == 0
		rest_btn.text = "REST\nHeal %d HP" % heal_amt if heal_amt > 0 else "REST\nAlready at full HP"
		rest_btn.tooltip_text = "Rest to heal up to 30% of your maximum HP."

func _on_rest() -> void:
	if _used or RunState.hp >= RunState.max_hp or RunState.has_relic("bloodmoon_idol"):
		return
	_used = true
	var healed := RunState.heal(int(float(RunState.max_hp) * 0.30))
	AudioManager.play("heal")
	_actions_row.visible = false
	_status_label.text = "You rested by the flames and recovered %d HP. (%d / %d)" % [healed, RunState.hp, RunState.max_hp]

func _on_revive() -> void:
	if _used or not RunState.revive_cub():
		return
	_used = true
	_actions_row.hide()
	_revive_btn.hide()
	_status_label.text = "Slash is back on its paws at %d HP." % RunState.cub_hp
	AudioManager.play("heal")

func close_card_picker() -> bool:
	if not _smith_panel.visible:
		return false
	_smith_panel.hide()
	_actions_row.show()
	AudioManager.play("click")
	return true

func _on_open_smith() -> void:
	if _used:
		return
	AudioManager.play("click")
	_actions_row.visible = false
	_smith_panel.visible = true
	for c in _smith_grid.get_children():
		c.queue_free()
	var any_upgradable := false
	for i in range(RunState.deck.size()):
		var card: Dictionary = RunState.deck[i]
		if card.get("upgraded", false) or not card.has("upgrade"):
			continue
		any_upgradable = true
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.hover_lift = false
		cw.set_card_width(CardWidget.COLLECTION_WIDTH)
		var idx := i
		cw.card_clicked.connect(func(_w):
			AudioManager.play("click")
			_pending_upgrade_idx = idx
			_confirm_modal.open_upgrade_preview(RunState.deck[idx])
		)
		_smith_grid.add_child(cw)
	if not any_upgradable:
		_smith_panel.visible = false
		_actions_row.visible = true
		_status_label.text = "All cards in your deck are already upgraded!"

func _on_confirm_upgrade() -> void:
	if _pending_upgrade_idx < 0 or _pending_upgrade_idx >= RunState.deck.size():
		return
	var idx := _pending_upgrade_idx
	_pending_upgrade_idx = -1
	RunState.upgrade_card_in_deck(idx)
	AudioManager.play("smith")
	_used = true
	_smith_panel.visible = false
	_status_label.text = "Forged & Upgraded: %s!" % GameData.get_card_display_name(RunState.deck[idx])
