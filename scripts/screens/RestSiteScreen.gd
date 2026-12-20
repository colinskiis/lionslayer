class_name RestSiteScreen
extends Control

signal finished

var _status_label: Label
var _actions_row: HBoxContainer
const CARD_GAP := 12
var _camp_menu: VBoxContainer
var _smith_area: Control
var _previous: Button
var _next: Button
var _range_label: Label
var _first_card := 0
var _page_size := 1
var _last_scroll_ms := -250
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

func _style_action(btn: Button, accent: Color) -> void:
	UITheme.style_button(btn, accent)
	var face := UITheme.make_panel_style(Color("201616ee"), accent, 14)
	face.border_color = accent.darkened(.3)
	face.border_width_bottom = 4
	btn.add_theme_stylebox_override("normal", face)
	var hover := face.duplicate() as StyleBoxFlat
	hover.bg_color = face.bg_color.lerp(accent, .18)
	hover.border_color = accent
	for state in ["hover", "focus", "pressed"]:
		btn.add_theme_stylebox_override(state, hover)
	btn.add_theme_stylebox_override("disabled", UITheme.make_panel_style(Color("160f10da"), UITheme.COL_TEXT_DIM, 14))
	btn.add_theme_color_override("font_disabled_color", Color("baab99"))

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
	_camp_menu = vbox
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
	_style_action(rest_btn, UITheme.COL_EMERALD)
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
	_style_action(smith_btn, UITheme.COL_GOLD)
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
	_style_action(_revive_btn, UITheme.COL_GOLD)
	_revive_btn.pressed.connect(_on_revive)
	_actions_row.add_child(_revive_btn)

	# Give the picker the whole space below the HUD, independent of the camp menu.
	_smith_panel = PanelContainer.new()
	_smith_panel.hide()
	_smith_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_smith_panel.offset_top = 88
	_smith_panel.offset_bottom = -10
	_smith_panel.offset_left = 18
	_smith_panel.offset_right = -18
	_smith_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD, 12, 2))
	add_child(_smith_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	_smith_panel.add_child(sv)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	sv.add_child(header)
	var back := Button.new()
	back.text = "← Back to Campfire"
	UITheme.style_button(back, UITheme.COL_GOLD_DIM)
	back.pressed.connect(close_card_picker)
	header.add_child(back)
	header.add_spacer(false)
	header.add_child(UITheme.make_icon("ui", "smith", 32))
	var heading := Label.new()
	heading.text = "Choose a card to upgrade"
	heading.add_theme_font_size_override("font_size", 21)
	heading.add_theme_color_override("font_color", UITheme.COL_GOLD)
	header.add_child(heading)
	header.add_spacer(false)
	_previous = Button.new()
	_previous.text = "‹ Previous"
	UITheme.style_button(_previous)
	_previous.pressed.connect(turn_page.bind(-1))
	header.add_child(_previous)
	_range_label = Label.new()
	_range_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_range_label.custom_minimum_size.x = 104
	_range_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	header.add_child(_range_label)
	_next = Button.new()
	_next.text = "Next ›"
	UITheme.style_button(_next)
	_next.pressed.connect(turn_page.bind(1))
	header.add_child(_next)

	_smith_area = Control.new()
	_smith_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_smith_area)
	_smith_grid = GridContainer.new()
	_smith_grid.add_theme_constant_override("h_separation", CARD_GAP)
	_smith_grid.add_theme_constant_override("v_separation", CARD_GAP)
	_smith_area.add_child(_smith_grid)
	_smith_area.resized.connect(_layout_cards)
	_smith_area.gui_input.connect(_browse_cards)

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
	_smith_panel.hide()
	_camp_menu.show()
	_actions_row.show()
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
	_camp_menu.show()
	_actions_row.show()
	AudioManager.play("click")
	return true

func _layout_cards() -> void:
	var count := _smith_grid.get_child_count()
	if not _smith_panel.visible or count == 0:
		return
	var card_size: Vector2 = _smith_grid.get_child(0).custom_minimum_size
	var space := _smith_area.size
	var columns := maxi(1, floori((space.x + CARD_GAP) / (card_size.x + CARD_GAP)))
	var rows := maxi(1, floori((space.y + CARD_GAP) / (card_size.y + CARD_GAP)))
	_page_size = columns * rows
	# Keep the first visible card on screen when resizing.
	_first_card -= _first_card % _page_size
	var end := mini(count, _first_card + _page_size)
	for i in count:
		_smith_grid.get_child(i).visible = i >= _first_card and i < end
	_smith_grid.columns = columns
	_smith_grid.reset_size()
	_smith_grid.position = ((space - _smith_grid.size) * 0.5).floor()
	_range_label.text = "%d–%d of %d" % [_first_card + 1, end, count]
	_previous.disabled = _first_card == 0
	_next.disabled = end == count

func turn_page(direction: int) -> bool:
	if not _smith_panel.visible or _confirm_modal.visible:
		return false
	var start := _first_card + direction * _page_size
	if start >= 0 and start < _smith_grid.get_child_count():
		_first_card = start
		_layout_cards()
	return true

func _browse_cards(event: InputEvent) -> void:
	var direction := 0
	if event is InputEventPanGesture:
		direction = signi(roundi(event.delta.y))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			direction = 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
	if direction != 0:
		# Avoid skipping several pages from one trackpad swipe.
		var now := Time.get_ticks_msec()
		if now - _last_scroll_ms >= 250:
			turn_page(direction)
		_last_scroll_ms = now
		_smith_area.accept_event()

func _on_open_smith() -> void:
	if _used:
		return
	AudioManager.play("click")
	_first_card = 0
	for c in _smith_grid.get_children():
		_smith_grid.remove_child(c)
		c.queue_free()
	for i in range(RunState.deck.size()):
		var card: Dictionary = RunState.deck[i]
		if card.get("upgraded", false) or not card.has("upgrade"):
			continue
		var cw := CardWidget.new()
		cw.setup(card, -1, -1, true)
		cw.hover_lift = false
		cw.mouse_filter = Control.MOUSE_FILTER_PASS
		cw.set_card_width(CardWidget.COLLECTION_WIDTH)
		var idx := i
		cw.card_clicked.connect(func(_w):
			AudioManager.play("click")
			_pending_upgrade_idx = idx
			_confirm_modal.open_upgrade_preview(RunState.deck[idx])
		)
		_smith_grid.add_child(cw)
	if _smith_grid.get_child_count() == 0:
		_status_label.text = "All cards in your deck are already upgraded!"
		return
	_camp_menu.hide()
	_smith_panel.show()
	_layout_cards()

func _on_confirm_upgrade() -> void:
	if _pending_upgrade_idx < 0 or _pending_upgrade_idx >= RunState.deck.size():
		return
	var idx := _pending_upgrade_idx
	_pending_upgrade_idx = -1
	RunState.upgrade_card_in_deck(idx)
	AudioManager.play("smith")
	_used = true
	_smith_panel.hide()
	_camp_menu.show()
	_actions_row.hide()
	_status_label.text = "Forged & Upgraded: %s!" % GameData.get_card_display_name(RunState.deck[idx])
