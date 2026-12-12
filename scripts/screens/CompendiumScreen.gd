class_name CompendiumScreen
extends Control

signal back_pressed

var _current_tab: String = "cards"
var _card_filter: String = "all"

var _tab_buttons: Dictionary = {}
var _filter_row: HBoxContainer
var _filter_buttons: Dictionary = {}
var _grid: GridContainer
var _scroll: ScrollContainer
var _keyword_tooltip: KeywordTooltip

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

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
	veil.color = Color(0.05, 0.03, 0.04, 0.84)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_top = 20
	vbox.offset_bottom = -20
	vbox.offset_left = 30
	vbox.offset_right = -30
	vbox.add_theme_constant_override("separation", 12)
	add_child(vbox)

	# Header bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	vbox.add_child(hdr)

	var back_btn := Button.new()
	back_btn.text = "← Back to Title"
	back_btn.custom_minimum_size = Vector2(150, 42)
	back_btn.add_theme_font_size_override("font_size", 15)
	UITheme.style_button(back_btn, UITheme.COL_GOLD)
	back_btn.pressed.connect(func():
		AudioManager.play("click")
		_keyword_tooltip.hide_tooltip()
		back_pressed.emit()
	)
	hdr.add_child(back_btn)

	var title_row := HBoxContainer.new()
	title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 10)
	title_row.add_child(UITheme.make_icon("ui", "compendium", 32))
	var title := Label.new()
	title.text = "SAVANNA COMPENDIUM"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02))
	title.add_theme_constant_override("outline_size", 5)
	title_row.add_child(title)
	hdr.add_child(title_row)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(150, 10)
	hdr.add_child(spacer)

	# Category tabs
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 14)
	vbox.add_child(tabs)

	for t in ["cards", "enemies", "relics", "potions"]:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(210, 42)
		btn.add_theme_font_size_override("font_size", 15)
		var tab_id: String = t
		btn.pressed.connect(func():
			AudioManager.play("click")
			_current_tab = tab_id
			_refresh()
		)
		tabs.add_child(btn)
		_tab_buttons[t] = btn

	# Card class filter row (visible only on Cards tab)
	_filter_row = HBoxContainer.new()
	_filter_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_filter_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_filter_row)

	for f_info in [
		{"id": "all", "label": "All Cards"},
		{"id": "tiger", "label": "Tiger"},
		{"id": "chimp", "label": "Chimpanzee"},
		{"id": "eagle", "label": "Eagle"},
		{"id": "shark", "label": "Shark"},
		{"id": "wolf", "label": "Wolf"},
		{"id": "anteater", "label": "Anteater"},
		{"id": "duo", "label": "Dog & Cat"},
		{"id": "neutral", "label": "Neutral"},
		{"id": "status", "label": "Status"},
	]:
		var fb := Button.new()
		fb.text = f_info["label"]
		fb.custom_minimum_size = Vector2(104, 32)
		fb.add_theme_font_size_override("font_size", 13)
		var fid: String = f_info["id"]
		fb.pressed.connect(func():
			AudioManager.play("click")
			_card_filter = fid
			_refresh()
		)
		_filter_row.add_child(fb)
		_filter_buttons[fid] = fb

	# Content panel
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.10, 0.07, 0.08, 0.90), UITheme.COL_GOLD_DIM, 12, 2))
	vbox.add_child(panel)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(_scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 16)
	pad.add_theme_constant_override("margin_bottom", 16)
	_scroll.add_child(pad)

	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	pad.add_child(_grid)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func open_compendium() -> void:
	_keyword_tooltip.hide_tooltip()
	_refresh()

func _refresh() -> void:
	_keyword_tooltip.hide_tooltip()
	_scroll.scroll_vertical = 0

	# Update tab labels with discovery counts
	var counts := {
		"cards": ["Cards", "ui", "deck", Compendium.seen_cards.size(), GameData.CARDS.size()],
		"enemies": ["Bestiary", "map", "boss", Compendium.seen_enemies.size(), GameData.ENEMIES.size()],
		"relics": ["Relics", "relics", "sunstone_amulet", Compendium.seen_relics.size(), GameData.RELICS.size()],
		"potions": ["Potions", "potions", "poison_potion", Compendium.seen_potions.size(), GameData.POTIONS.size()],
	}
	for t in _tab_buttons.keys():
		var btn: Button = _tab_buttons[t]
		var c: Array = counts[t]
		btn.text = "%s (%d/%d)" % [c[0], c[3], c[4]]
		UITheme.set_btn_icon(btn, c[1], c[2], 20)
		var active: bool = (str(t) == _current_tab)
		UITheme.style_button(btn, UITheme.COL_GOLD if active else UITheme.COL_GOLD_DIM, Color(0.28, 0.19, 0.12, 0.98) if active else Color(0.14, 0.10, 0.11, 0.90))

	_filter_row.visible = (_current_tab == "cards")
	for fid in _filter_buttons.keys():
		var fb: Button = _filter_buttons[fid]
		var act: bool = (str(fid) == _card_filter)
		UITheme.style_button(fb, UITheme.COL_GOLD if act else UITheme.COL_GOLD_DIM, Color(0.26, 0.18, 0.12, 0.96) if act else Color(0.13, 0.10, 0.11, 0.88))

	for c in _grid.get_children():
		c.queue_free()

	match _current_tab:
		"cards": _populate_cards()
		"enemies": _populate_enemies()
		"relics": _populate_relics()
		"potions": _populate_potions()

func _populate_cards() -> void:
	_grid.columns = 6
	var hero_order := {"tiger": 0, "chimp": 1, "eagle": 2, "shark": 3, "wolf": 4, "anteater": 5, "duo": 6, "neutral": 7, "status": 8}
	var rarity_order := {"starter": 0, "common": 1, "uncommon": 2, "rare": 3, "special": 4}
	var ids := GameData.CARDS.keys()
	ids.sort_custom(func(a, b):
		var ca: Dictionary = GameData.CARDS[a]
		var cb: Dictionary = GameData.CARDS[b]
		var ha: int = hero_order.get(ca["hero"], 9)
		var hb: int = hero_order.get(cb["hero"], 9)
		if ha != hb: return ha < hb
		var ra: int = rarity_order.get(ca["rarity"], 9)
		var rb: int = rarity_order.get(cb["rarity"], 9)
		if ra != rb: return ra < rb
		return str(ca["name"]) < str(cb["name"])
	)
	for cid in ids:
		var card: Dictionary = GameData.CARDS[cid]
		if _card_filter != "all" and card["hero"] != _card_filter:
			continue
		if Compendium.is_card_seen(cid):
			var cw := CardWidget.new()
			cw.hover_lift = false
			cw.setup(GameData.make_card_instance(cid, false), -1, -1, true)
			cw.card_hovered.connect(func(w, hov):
				if hov:
					_keyword_tooltip.show_for_card(w.card_data, w.get_global_rect(), get_viewport_rect().size)
				else:
					_keyword_tooltip.hide_tooltip()
			)
			_grid.add_child(cw)
		else:
			_grid.add_child(_make_unknown_card_placeholder(card))

func _make_unknown_card_placeholder(card: Dictionary) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(154, 222)
	var border_col := UITheme.rarity_color(str(card.get("rarity", "common"))).darkened(0.45)
	p.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.06, 0.07, 0.96), border_col, 11, 3))

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)

	var top_lbl := Label.new()
	top_lbl.text = "???"
	top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_lbl.add_theme_font_size_override("font_size", 14)
	top_lbl.add_theme_color_override("font_color", Color(0.55, 0.50, 0.46))
	v.add_child(top_lbl)

	var q_box := PanelContainer.new()
	q_box.custom_minimum_size = Vector2(126, 92)
	var qsb := StyleBoxFlat.new()
	qsb.bg_color = Color(0.03, 0.02, 0.03, 0.95)
	qsb.border_color = Color(0.24, 0.20, 0.18)
	qsb.set_border_width_all(2)
	qsb.set_corner_radius_all(6)
	q_box.add_theme_stylebox_override("panel", qsb)
	v.add_child(q_box)

	var q_lbl := Label.new()
	q_lbl.text = "?"
	q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_lbl.add_theme_font_size_override("font_size", 52)
	q_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD_DIM)
	q_box.add_child(q_lbl)

	var sub := Label.new()
	sub.text = "%s\nUndiscovered" % str(card.get("rarity", "common")).to_upper()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.45, 0.42, 0.40))
	v.add_child(sub)
	return p

func _populate_enemies() -> void:
	_grid.columns = 3
	var ordered := [
		"caracal_leaper", "cheetah_sprinter", "lioness_scout", "lion_cub_30", "lion_cub_60", "spotted_leopard", "boss_sun_mane",
		"black_panther", "obsidian_jaguar", "shadow_panther_assassin", "boss_obsidian_jaguar",
		"royal_lion_guard", "snow_leopard_mystic", "frost_leopard_elder", "boss_lion_emperor",
	]
	for eid in ordered:
		if not GameData.ENEMIES.has(eid):
			continue
		var e: Dictionary = GameData.ENEMIES[eid]
		var seen := Compendium.is_enemy_seen(eid)
		var is_boss := bool(e.get("is_boss", false))
		var is_elite := bool(e.get("is_elite", false))
		var tier_txt := "ACT BOSS" if is_boss else ("ELITE" if is_elite else "NORMAL")
		var accent := Color(0.95, 0.25, 0.22) if is_boss else (Color(0.92, 0.62, 0.22) if is_elite else UITheme.COL_GOLD_DIM)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(360, 220)
		panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.11, 0.08, 0.09, 0.94), accent if seen else accent.darkened(0.5), 12, 2))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		panel.add_child(hbox)

		# Sprite box (blacked-out silhouette + ? if unseen!)
		var sprite_box := Control.new()
		sprite_box.custom_minimum_size = Vector2(145, 185)
		hbox.add_child(sprite_box)

		var tex := TextureRect.new()
		tex.texture = UITheme.load_tex(e["sprite"])
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not seen:
			tex.modulate = Color(0.02, 0.02, 0.03, 0.95)
		sprite_box.add_child(tex)

		if not seen:
			var q := Label.new()
			q.text = "?"
			q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.add_theme_font_size_override("font_size", 64)
			q.add_theme_color_override("font_color", UITheme.COL_GOLD)
			q.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02))
			q.add_theme_constant_override("outline_size", 6)
			sprite_box.add_child(q)

		# Details column
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 6)
		hbox.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = str(e["name"]) if seen else "???"
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD if seen else Color(0.55, 0.50, 0.48))
		info.add_child(name_lbl)

		var tier_lbl := Label.new()
		tier_lbl.text = "%s  •  HP %d–%d" % [tier_txt, int(e["hp_min"]), int(e["hp_max"])] if seen else "%s  •  HP ???" % tier_txt
		tier_lbl.add_theme_font_size_override("font_size", 12)
		tier_lbl.add_theme_color_override("font_color", accent)
		info.add_child(tier_lbl)

		var moves_lbl := Label.new()
		moves_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		moves_lbl.add_theme_font_size_override("font_size", 12)
		moves_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
		if seen:
			var mnames: Array[String] = []
			for m in e["moves"]:
				mnames.append("• " + str(m.get("label", "Strike")))
			moves_lbl.text = "Signature Moves:\n" + "\n".join(mnames)
		else:
			moves_lbl.text = "Encounter this predator in battle to record it in the Bestiary."
		info.add_child(moves_lbl)

		_grid.add_child(panel)

func _populate_relics() -> void:
	_grid.columns = 3
	var rarity_order := {"starter": 0, "common": 1, "uncommon": 2, "rare": 3, "boss": 4, "guardian": 5}
	var ids := GameData.RELICS.keys()
	ids.sort_custom(func(a, b):
		var ra: int = rarity_order.get(GameData.RELICS[a]["rarity"], 9)
		var rb: int = rarity_order.get(GameData.RELICS[b]["rarity"], 9)
		if ra != rb: return ra < rb
		return str(GameData.RELICS[a]["name"]) < str(GameData.RELICS[b]["name"])
	)
	for rid in ids:
		var r: Dictionary = GameData.RELICS[rid]
		var seen := Compendium.is_relic_seen(rid)
		var col: Color = r["color"] if seen else Color(0.28, 0.25, 0.25)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(360, 108)
		panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.11, 0.08, 0.09, 0.94), col, 10, 2))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		panel.add_child(hbox)

		var icon_box := PanelContainer.new()
		icon_box.custom_minimum_size = Vector2(64, 64)
		var isb := StyleBoxFlat.new()
		isb.bg_color = col.darkened(0.68) if seen else Color(0.03, 0.02, 0.03, 0.95)
		isb.border_color = col
		isb.set_border_width_all(2)
		isb.set_corner_radius_all(10)
		icon_box.add_theme_stylebox_override("panel", isb)
		hbox.add_child(icon_box)

		if seen:
			var ic_c := CenterContainer.new()
			ic_c.add_child(UITheme.make_icon("relics", rid, 46))
			icon_box.add_child(ic_c)
		else:
			var ilbl := Label.new()
			ilbl.text = "?"
			ilbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ilbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ilbl.add_theme_font_size_override("font_size", 30)
			ilbl.add_theme_color_override("font_color", UITheme.COL_GOLD_DIM)
			icon_box.add_child(ilbl)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 3)
		hbox.add_child(v)

		var nm := Label.new()
		nm.text = ("%s  [%s]" % [r["name"], str(r["rarity"]).to_upper()]) if seen else ("???  [%s]" % str(r["rarity"]).to_upper())
		nm.add_theme_font_size_override("font_size", 15)
		nm.add_theme_color_override("font_color", col.lightened(0.18) if seen else Color(0.55, 0.50, 0.48))
		v.add_child(nm)

		var desc := Label.new()
		desc.text = str(r["desc"]) if seen else "Discover this relic during a run to unlock its details."
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", UITheme.COL_TEXT if seen else Color(0.45, 0.42, 0.40))
		v.add_child(desc)

		_grid.add_child(panel)

func _populate_potions() -> void:
	_grid.columns = 3
	var ids := GameData.POTIONS.keys()
	ids.sort()
	for pid in ids:
		var p: Dictionary = GameData.POTIONS[pid]
		var seen := Compendium.is_potion_seen(pid)
		var col: Color = p["color"] if seen else Color(0.28, 0.25, 0.25)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(360, 108)
		panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.11, 0.08, 0.09, 0.94), col, 10, 2))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		panel.add_child(hbox)

		var icon_box := PanelContainer.new()
		icon_box.custom_minimum_size = Vector2(64, 64)
		var isb := StyleBoxFlat.new()
		isb.bg_color = col.darkened(0.68) if seen else Color(0.03, 0.02, 0.03, 0.95)
		isb.border_color = col
		isb.set_border_width_all(2)
		isb.set_corner_radius_all(10)
		icon_box.add_theme_stylebox_override("panel", isb)
		hbox.add_child(icon_box)

		if seen:
			var ic_c := CenterContainer.new()
			ic_c.add_child(UITheme.make_icon("potions", pid, 46))
			icon_box.add_child(ic_c)
		else:
			var ilbl := Label.new()
			ilbl.text = "?"
			ilbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ilbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ilbl.add_theme_font_size_override("font_size", 30)
			ilbl.add_theme_color_override("font_color", UITheme.COL_GOLD_DIM)
			icon_box.add_child(ilbl)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 3)
		hbox.add_child(v)

		var nm := Label.new()
		nm.text = str(p["name"]) if seen else "???"
		nm.add_theme_font_size_override("font_size", 15)
		nm.add_theme_color_override("font_color", col.lightened(0.18) if seen else Color(0.55, 0.50, 0.48))
		v.add_child(nm)

		var desc := Label.new()
		desc.text = str(p["desc"]) if seen else "Find this potion during a run to unlock its recipe."
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", UITheme.COL_TEXT if seen else Color(0.45, 0.42, 0.40))
		v.add_child(desc)

		_grid.add_child(panel)
