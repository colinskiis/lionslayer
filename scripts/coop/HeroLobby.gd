extends VBoxContainer

signal picked(id: String)
signal ready_pressed

const COLORS = preload("res://scripts/ui/RelicHands.gd").COLORS
var seats := HBoxContainer.new()
var portraits := {}
var ready_button := Button.new()
var prompt := Label.new()

func _ready() -> void:
	hide()
	add_theme_constant_override("separation", 10)
	seats.alignment = BoxContainer.ALIGNMENT_CENTER
	seats.add_theme_constant_override("separation", 20)
	add_child(seats)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_color", UITheme.COL_GOLD)
	prompt.add_theme_font_size_override("font_size", 18)
	add_child(prompt)
	var roster := HBoxContainer.new()
	roster.alignment = BoxContainer.ALIGNMENT_CENTER
	roster.add_theme_constant_override("separation", 8)
	add_child(roster)
	for id in GameData.HEROES:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(102, 88)
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_constant_override("icon_max_width", 54)
		btn.add_theme_font_size_override("font_size", 14)
		UITheme.style_button(btn)
		btn.pressed.connect(picked.emit.bind(id))
		roster.add_child(btn)
		portraits[id] = btn
	ready_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ready_button.custom_minimum_size = Vector2(234, 44)
	UITheme.style_button(ready_button, UITheme.COL_EMERALD)
	ready_button.pressed.connect(ready_pressed.emit)
	add_child(ready_button)

func _seat() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 235
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var nameplate := Label.new()
	nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nameplate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nameplate.add_theme_font_size_override("font_size", 18)
	stack.add_child(nameplate)
	var stage := CenterContainer.new()
	stack.add_child(stage)
	var pending := UITheme.inscription("?", 84, UITheme.COL_GOLD_DIM)
	stage.custom_minimum_size.y = 148
	stage.add_child(pending)
	var rig := FighterRig.new()
	rig.custom_minimum_size = Vector2(154, 148)
	stage.add_child(rig)
	var caption := Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(caption)
	var state := Label.new()
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state.add_theme_font_size_override("font_size", 14)
	stack.add_child(state)
	panel.set_meta("labels", [nameplate, rig, caption, state, pending])
	seats.add_child(panel)
	return panel

func refresh(players: Array, own: int, locked: bool) -> void:
	show()
	while seats.get_child_count() > players.size():
		seats.get_child(-1).free()
	for i in players.size():
		var panel := seats.get_child(i) as PanelContainer if i < seats.get_child_count() else _seat()
		var row: Array = players[i]
		var accent: Color = COLORS[i]
		var skin := UITheme.make_panel_style(Color("1b1518f2"), accent, 14)
		skin.border_color = Color(accent, 0.95 if i == own else 0.42)
		panel.add_theme_stylebox_override("panel", skin)
		var labels: Array = panel.get_meta("labels")
		labels[0].text = "P%d   %s%s" % [i+1, row[0], "   (You)" if i == own else ""]
		labels[0].add_theme_color_override("font_color", accent)
		var rig: FighterRig = labels[1]
		var id: String = row[1]
		if rig.get_meta("id", "-") != id:
			rig.set_meta("id", id)
			labels[4].visible = id.is_empty()
			rig.visible = not id.is_empty()
			if id:
				rig.setup(UITheme.load_tex(GameData.HEROES[id].sprite), 154, 148, true)
				rig.play_roar()
		labels[2].text = GameData.HEROES[id].name if id else "Choosing a hero…"
		labels[3].text = ("HOST    •    " if i == 0 else "") + ("READY" if row[2] else "NOT READY")
		labels[3].add_theme_color_override("font_color", UITheme.COL_EMERALD if row[2] else UITheme.COL_TEXT_DIM)
	var selected: String = players[own][1]
	var confirmed: bool = players[own][2]
	for id in portraits:
		var btn: Button = portraits[id]
		var data: Dictionary = GameData.HEROES[id]
		var unlocked := Compendium.is_hero_unlocked(id)
		btn.icon = UITheme.load_tex(data.sprite) if unlocked else null
		btn.text = data.species if unlocked else "?\nLocked"
		btn.tooltip_text = data.name + "\n" + data.description if unlocked else "Unlock this hero on your profile first"
		btn.disabled = locked or confirmed or not unlocked
		var style := UITheme.make_panel_style(Color("53381c") if selected == id else Color("171218"), UITheme.COL_GOLD, 8)
		style.set_content_margin_all(5)
		if id == selected:
			style.border_color = UITheme.COL_GOLD
			style.set_border_width_all(2)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("disabled", style)
	prompt.text = "Choose your hero"
	if selected:
		var data: Dictionary = GameData.HEROES[selected]
		prompt.text = "%s    •    %d HP    •    %s" % [data.title, data.max_hp, GameData.RELICS[data.starter_relic].name]
	ready_button.disabled = locked or selected.is_empty()
	ready_button.text = "Change hero" if confirmed else "Ready"
	var fill := UITheme.make_panel_style(Color("284634") if selected else Color("252125"), UITheme.COL_EMERALD)
	ready_button.add_theme_stylebox_override("normal", fill)
