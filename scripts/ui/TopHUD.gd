class_name TopHUD
extends PanelContainer

var partner_label := Label.new()

signal deck_clicked
signal potion_clicked(idx: int, origin_global: Vector2)
signal map_toggled
signal settings_clicked
signal menu_clicked

var _hero_label: Label
var _hp_label: Label
var _gold_label: Label
var _floor_label: Label
var _cub_label: Label
var _potions_box: HBoxContainer
var _relics_box: HBoxContainer
var _relic_badges: Dictionary = {} # relic_id -> PanelContainer
var _potion_popup: PopupMenu
var _popup_potion_idx: int = -1
var _popup_potion_origin: Vector2 = Vector2.ZERO
var _deck_btn: Button
var _map_btn: Button
var _music_btn: Button
var _mute_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	custom_minimum_size = Vector2(0, 88)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	add_theme_stylebox_override("panel", sb)

	var backdrop := UITheme.wash(Color(0.035,0.022,0.028,0.98), false)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.offset_bottom = 76
	backdrop.offset_top = -8
	backdrop.offset_left = -16
	backdrop.offset_right = 16
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.add_child(backdrop)
	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 5)
	add_child(root_vbox)

	# ==================== ROW 1: LEFT STATS & POTIONS | CENTER ACT/FLOOR | RIGHT ACTIONS ====================
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(top_row)

	# Left group: Hero, HP, Gold, Cub, Potions
	var left_grp := HBoxContainer.new()
	left_grp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_grp.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_grp.add_theme_constant_override("separation", 14)
	top_row.add_child(left_grp)

	_hero_label = Label.new()
	_hero_label.add_theme_font_size_override("font_size", 15)
	_hero_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	left_grp.add_child(_hero_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 4)
	hp_row.add_child(UITheme.make_icon("ui", "heart", 18))
	_hp_label = Label.new()
	_hp_label.add_theme_font_size_override("font_size", 15)
	_hp_label.add_theme_color_override("font_color", Color(0.98, 0.40, 0.38))
	hp_row.add_child(_hp_label)
	left_grp.add_child(hp_row)

	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 4)
	gold_row.add_child(UITheme.make_icon("ui", "gold", 18))
	_gold_label = Label.new()
	_gold_label.add_theme_font_size_override("font_size", 15)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	gold_row.add_child(_gold_label)
	left_grp.add_child(gold_row)

	_cub_label = Label.new()
	_cub_label.add_theme_font_size_override("font_size", 13)
	_cub_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_cub_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_cub_label.hide()
	left_grp.add_child(_cub_label)

	var pot_sep := VSeparator.new()
	pot_sep.modulate = Color(1, 1, 1, 0.25)
	left_grp.add_child(pot_sep)

	_potions_box = HBoxContainer.new()
	_potions_box.add_theme_constant_override("separation", 5)
	left_grp.add_child(_potions_box)

	# Center group: Act & Floor
	_floor_label = Label.new()
	_floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_label.add_theme_font_size_override("font_size", 14)
	_floor_label.add_theme_color_override("font_color", Color(0.90, 0.86, 0.78))
	top_row.add_child(_floor_label)

	# Right group: Map, Deck, Audio, Settings, Title
	var right_grp := HBoxContainer.new()
	right_grp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_grp.alignment = BoxContainer.ALIGNMENT_END
	right_grp.add_theme_constant_override("separation", 8)
	top_row.add_child(right_grp)

	_map_btn = Button.new()
	_map_btn.text = "Map"
	UITheme.set_btn_icon(_map_btn, "ui", "map", 18)
	_map_btn.tooltip_text = "Peek at the current Act Map anytime (Hotkey: M)"
	_map_btn.custom_minimum_size = Vector2(78, 34)
	UITheme.style_button(_map_btn, UITheme.COL_GOLD)
	_map_btn.pressed.connect(func():
		AudioManager.play("click")
		map_toggled.emit()
	)
	right_grp.add_child(_map_btn)

	_deck_btn = Button.new()
	_deck_btn.custom_minimum_size = Vector2(104, 34)
	UITheme.set_btn_icon(_deck_btn, "ui", "deck", 18)
	_deck_btn.tooltip_text = "View your Master Deck (Hotkey: D)"
	UITheme.style_button(_deck_btn, UITheme.COL_GOLD)
	_deck_btn.pressed.connect(func():
		AudioManager.play("click")
		deck_clicked.emit()
	)
	right_grp.add_child(_deck_btn)

	_music_btn = Button.new()
	_music_btn.text = ""
	UITheme.set_btn_icon(_music_btn, "ui", "music", 20)
	_music_btn.tooltip_text = "Toggle music"
	_music_btn.custom_minimum_size = Vector2(36, 34)
	UITheme.style_button(_music_btn, UITheme.COL_GOLD_DIM)
	_music_btn.pressed.connect(func():
		var on := AudioManager.toggle_music()
		_music_btn.modulate = Color.WHITE if on else Color(0.55, 0.50, 0.50)
	)
	right_grp.add_child(_music_btn)

	_mute_btn = Button.new()
	_mute_btn.text = ""
	UITheme.set_btn_icon(_mute_btn, "ui", "audio_on", 20)
	_mute_btn.tooltip_text = "Mute / Unmute All Audio"
	_mute_btn.custom_minimum_size = Vector2(36, 34)
	UITheme.style_button(_mute_btn, UITheme.COL_GOLD_DIM)
	_mute_btn.pressed.connect(func():
		AudioManager.muted = not AudioManager.muted
		AudioManager._apply_volumes()
		UITheme.set_btn_icon(_mute_btn, "ui", "audio_off" if AudioManager.muted else "audio_on", 20)
	)
	right_grp.add_child(_mute_btn)

	var settings_btn := Button.new()
	settings_btn.text = ""
	UITheme.set_btn_icon(settings_btn, "ui", "settings", 20)
	settings_btn.tooltip_text = "Settings and controls"
	settings_btn.custom_minimum_size = Vector2(36, 34)
	UITheme.style_button(settings_btn, UITheme.COL_GOLD)
	settings_btn.pressed.connect(func():
		AudioManager.play("click")
		settings_clicked.emit()
	)
	right_grp.add_child(settings_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Title"
	menu_btn.custom_minimum_size = Vector2(60, 34)
	UITheme.style_button(menu_btn, UITheme.COL_CRIMSON)
	menu_btn.pressed.connect(func():
		AudioManager.play("click")
		menu_clicked.emit()
	)
	right_grp.add_child(menu_btn)

	# ==================== ROW 2: DEDICATED FULL-WIDTH RELIC SHELF ====================
	var rel_row_wrap := HBoxContainer.new()
	rel_row_wrap.add_theme_constant_override("separation", 8)
	rel_row_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	root_vbox.add_child(rel_row_wrap)

	var rel_lbl := Label.new()
	rel_lbl.text = "RELICS"
	rel_lbl.add_theme_font_size_override("font_size", 11)
	rel_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD_DIM)
	rel_row_wrap.add_child(rel_lbl)

	var rel_scroll := ScrollContainer.new()
	rel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rel_scroll.custom_minimum_size = Vector2(0, 34)
	rel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rel_row_wrap.add_child(rel_scroll)
	partner_label.add_theme_color_override("font_color", UITheme.COL_EMERALD)
	partner_label.add_theme_font_size_override("font_size", 15)
	partner_label.hide()
	rel_row_wrap.add_child(partner_label)

	_relics_box = HBoxContainer.new()
	_relics_box.add_theme_constant_override("separation", 6)
	rel_scroll.add_child(_relics_box)

	_potion_popup = PopupMenu.new()
	_potion_popup.add_item("Use Potion", 0)
	_potion_popup.add_item("Discard Potion", 1)
	_potion_popup.id_pressed.connect(func(id: int):
		if id == 0:
			potion_clicked.emit(_popup_potion_idx, _popup_potion_origin)
		elif id == 1:
			AudioManager.play("click")
			RunState.remove_potion_at(_popup_potion_idx)
	)
	add_child(_potion_popup)

	RunState.state_changed.connect(refresh)
	RunState.relic_triggered.connect(_on_relic_triggered)

func refresh() -> void:
	if not RunState.active:
		return
	var h: Dictionary = GameData.HEROES[RunState.hero_id]
	_hero_label.text = h["name"]
	_hp_label.text = "%d/%d" % [RunState.hp, RunState.max_hp]
	_gold_label.text = "%d" % RunState.gold
	_floor_label.text = "Act %d  •  Floor %d" % [RunState.act_index + 1, RunState.floor_num]
	_cub_label.visible = RunState.cub_max_hp > 0
	_cub_label.text = "Slash %d/%d" % [RunState.cub_hp, RunState.cub_max_hp] if RunState.cub_hp > 0 else "Slash fallen"
	_cub_label.tooltip_text = "Block protects Slash first. He heals %d HP each turn while alive. Excess damage reaches you." % RunState.slash_recovery() if RunState.cub_hp > 0 else "Revive Slash at a campfire."
	_deck_btn.text = "Deck (%d)" % RunState.deck.size()
	_deck_btn.tooltip_text = GameData.RELICS.living_deck.desc if RunState.has_relic("living_deck") else "View your deck"

	for c in _potions_box.get_children():
		c.queue_free()
	for i in range(RunState.max_potions):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(36, 34)
		if i < RunState.potions.size():
			var pid: String = RunState.potions[i]
			var pdata: Dictionary = GameData.POTIONS[pid]
			btn.text = ""
			UITheme.set_btn_icon(btn, "potions", pid, 30)
			btn.tooltip_text = "%s: %s\n(Left-click to Use, Right-click for options)" % [pdata["name"], pdata["desc"]]
			UITheme.style_button(btn, pdata["color"], (pdata["color"] as Color).darkened(0.65))
			var idx := i
			var b_ref := btn
			btn.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					var r := b_ref.get_global_rect()
					_popup_potion_idx = idx
					_popup_potion_origin = Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y)
					_potion_popup.position = Vector2i(int(r.position.x), int(r.position.y + r.size.y + 4))
					_potion_popup.popup()
			)
			btn.pressed.connect(func():
				var r := b_ref.get_global_rect()
				potion_clicked.emit(idx, Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y))
			)
		else:
			UITheme.set_btn_icon(btn, "potions", "healing_brew", 25)
			btn.self_modulate = Color(0.85, 0.74, 0.62, 0.4)
			btn.disabled = true
			btn.tooltip_text = "Empty Potion Slot"
			UITheme.style_button(btn, Color(0.3, 0.3, 0.3))
		_potions_box.add_child(btn)

	for c in _relics_box.get_children():
		c.queue_free()
	_relic_badges.clear()
	for rid in RunState.relics:
		var rdata: Dictionary = GameData.RELICS[rid]
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(34, 32)
		badge.pivot_offset = Vector2(17, 16)
		var cnt_str := ""
		var goals := preload("res://scripts/core/GuardianGifts.gd").TRIALS
		if goals.has(rid):
			cnt_str = " (%d/%d)" % [int(RunState.relic_counters.get(rid,0)),goals[rid]]
		elif rid == "kings_weakness" and RunState.relic_counters.has(rid):
			cnt_str = " · " + preload("res://scripts/core/GuardianGifts.gd").WEAKNESSES[RunState.relic_counters[rid]-1]
		elif rid == "phoenix" and RunState.relic_counters.has(rid): cnt_str = " (spent)"
		var has_cnt: bool = (rid in ["war_drum", "bone_talisman", "storm_plume", "lunar_fang"]) and RunState.relic_counters.has(rid)
		if has_cnt:
			var denom := 2 if rid == "lunar_fang" else 3
			cnt_str = " (%d/%d)" % [int(RunState.relic_counters[rid]), denom]
		badge.tooltip_text = "%s%s: %s" % [rdata["name"], cnt_str, rdata["desc"]]
		badge.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var rel_row := HBoxContainer.new()
		rel_row.alignment = BoxContainer.ALIGNMENT_CENTER
		rel_row.add_theme_constant_override("separation", 2)
		rel_row.add_child(UITheme.make_icon("relics", rid, 29))
		if has_cnt or goals.has(rid):
			var clbl := Label.new()
			clbl.text = cnt_str.strip_edges().trim_prefix("(").trim_suffix(")") if goals.has(rid) else str(int(RunState.relic_counters[rid]))
			clbl.add_theme_font_size_override("font_size", 11)
			clbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
			clbl.add_theme_constant_override("outline_size", 4)
			clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			clbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			clbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_child(clbl)
			clbl.z_index = 1
		badge.add_child(rel_row)
		_relics_box.add_child(badge)
		_relic_badges[rid] = badge

func _on_relic_triggered(relic_id: String) -> void:
	if not _relic_badges.has(relic_id):
		return
	var badge: PanelContainer = _relic_badges[relic_id]
	if not is_instance_valid(badge):
		return
	badge.scale = Vector2(1.45, 1.45)
	badge.modulate = Color(1.6, 1.45, 0.85)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(badge, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(badge, "modulate", Color.WHITE, 0.35)
