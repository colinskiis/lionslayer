class_name KeywordTooltip
extends PanelContainer

# Keep hover details above the whole card area, including other rows in a scrolled collection.

const KEYWORD_DEFS := {
	"Combo": {"color": Color("ffb451"), "desc": "Use another Attack on the same enemy first this turn."},
	"Biteback": {"color": Color("ffba52"), "desc": "Fully block a hit to spend all Biteback as damage to the attacker."},
	"Bite": {"color": Color("ff8268"), "desc": "Free. Starts at 0 damage. Draw 1. Exhaust. Each play adds 1 damage to all Bites this combat."},
	"Transform": {"color": Color("ff8268"), "desc": "Replace a card in hand for this combat."},
	"Vulnerable": {"color": Color(0.95, 0.38, 0.28), "desc": "Target takes 50% more Attack damage."},
	"Weak": {"color": Color(0.78, 0.56, 0.95), "desc": "Target deals 25% less Attack damage."},
	"Frail": {"color": Color(0.62, 0.74, 0.88), "desc": "Target gains 25% less Block from cards."},
	"Strength": {"color": Color(0.98, 0.54, 0.20), "desc": "+X damage per Attack hit."},
	"Dexterity": {"color": Color(0.28, 0.88, 0.66), "desc": "+X Block from cards."},
	"Poison": {"color": Color(0.36, 0.94, 0.36), "desc": "Target loses X HP and 1 Poison at turn start."},
	"Thorns": {"color": Color(0.45, 0.82, 0.38), "desc": "Deal X damage back per Attack hit."},
	"Metallicize": {"color": Color(0.70, 0.78, 0.90), "desc": "Gain X Block at turn start."},
	"Ritual": {"color": Color(0.96, 0.80, 0.24), "desc": "Gain X Strength at turn start."},
	"Artifact": {"color": Color(0.90, 0.86, 0.48), "desc": "Prevent the next X debuffs."},
	"Regen": {"color": Color(0.96, 0.48, 0.64), "desc": "Heal X at turn start, then lose 1 Regen."},
	"Retain": {"color": Color("ffc562"), "desc": "Keep in hand between turns."},
	"Discard": {"color": Color("ffbd83"), "desc": "Choose a card to discard. Turn-end discards give no bonuses."},
	"Spectral": {"color": Color("92d8ff"), "desc": "1 Energy. Exhaust on play or at turn end."},
	"Merge": {"color": Color("ffeb43"), "desc": "Drag onto a match for free. Two upgraded cards give a +. Playing adds a copy to discard (6 per type per fight)."},
	"Exhaust": {"color": Color(0.76, 0.66, 0.58), "desc": "Set aside for this fight unless retrieved or replayed."},
	"Ethereal": {"color": Color(0.68, 0.76, 0.96), "desc": "Exhaust if held at turn end."},
	"Bone Shiv": {"color": Color(0.46, 0.92, 0.62), "desc": "Free. Deal 4 damage. Exhaust."},
	"Block": {"color": UITheme.COL_TEXT, "desc": "Prevents damage until the start of your next turn."},
	"Climb": {"color": Color(0.32, 0.96, 0.62), "desc": "25% dodge per hit. Each extra Climb adds 25% this turn, up to 75%."},
	"Ants": {"color": Color("ffc562"), "desc": "Unspent Ants carry over."},
	"Scent": {"color": Color("ff8055"), "desc": "+2 damage per stack per hit for all players this turn. Pursuit gets +4. Max 5."},
	"Fetch": {"color": Color("72caff"), "desc": "Return your last discarded Attack. First success each turn gives 1 Energy."},
	"Remove all debuffs": {"color": Color("abffeb"), "desc": "Clear Weak, Vulnerable, Frail and Poison."},
	"Constrict": {"color": Color("ffd16f"), "desc": "Reduce the next Attack’s total damage against each player."},
	"Constrict card": {"color": Color("ffd16f"), "desc": "Counts each copy in your permanent deck."},
	"Shed": {"color": Color("a3ffea"), "desc": "Evolves in discard after play. Resets after combat."},
	"Momentum": {"color": Color("ff9849"), "desc": "+1 damage per stack per Attack hit. Lose 1 at turn end."},
	"Plating": {"color": Color("7bdd91"), "desc": "At turn end, gain X Block and lose 1 Plating. Max 10."},
	"Crystal": {"color": Color("d599ff"), "desc": "Every 3 Crystals hit all enemies for 20. Each burst adds 2 damage to later bursts this fight."},
	"Soar": {"color": Color(0.36, 0.82, 1.0), "desc": "+2 damage per stack per hit. Attacks normally spend 1. Gain 1 Block per stack at turn end (max 5)."},
	"Wind Feather": {"color": Color(0.55, 0.88, 1.0), "desc": "Free. Deal 4 damage + 2 per Soar. Spend 1 Soar if able. Exhaust."},
	"Submerge": {"color": Color(0.24, 0.82, 0.96), "desc": "Take 25% less Attack damage. Lose 1 each turn."},
	"Pack": {"color": Color(0.74, 0.60, 1.0), "desc": "Each wolf hits a random enemy for 3 at turn end. Early triggers keep the wolves."},
}

var _text := RichTextLabel.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 110
	hide()
	var panel := UITheme.make_panel_style(Color(0.09, 0.07, 0.08, 0.97), UITheme.COL_GOLD, 8, 1)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 5
	panel.content_margin_bottom = 5
	panel.shadow_size = 4
	add_theme_stylebox_override("panel", panel)
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override("default_color", UITheme.COL_TEXT)
	_text.add_theme_constant_override("line_separation", 1)
	add_child(_text)
	get_viewport().size_changed.connect(hide_tooltip)

static func description_for(keyword: String, card: Dictionary) -> String:
	if keyword == "Poison" and card.get("buffs", {}).has("contagion"):
		return "Only printed Poison spreads. Distill, Weak and damage keep their original targets."
	if keyword == "Poison" and card.get("buffs", {}).has("emerald_moon"):
		return "Enemies take Poison damage each turn without losing Poison. Applies to the whole party."
	if keyword == "Shed" and card.has("shed"):
		var form := card
		var forms := PackedStringArray()
		while form.has("shed"):
			form = preload("res://scripts/core/PythonCards.gd").evolved(form)
			forms.append(GameData.get_card_display_name(form) + " · " + GameData.get_card_description(form).trim_suffix(" Shed."))
		return KEYWORD_DEFS.Shed.desc + " " + " → ".join(forms)
	if keyword == "Shed" and card.has("advance"):
		var where := "your hand" if card.advance == "hand" else "your hand, draw pile and discard pile"
		return "Advance each Shed card in %s by one form. Forms last until combat ends." % where
	if keyword == "Combo" and card.get("buffs", {}).has("unstoppable"):
		return "Gain Block once per card that activates its Combo bonus, even if it hits multiple enemies."
	if keyword == "Combo" and card.get("target") == "self":
		return "Gain the bonus once if you played an Attack this turn."
	if keyword == "Bite" and card.has("return_bites"):
		return "Bites keep their damage. Any that do not fit in your hand stay exhausted."
	return KEYWORD_DEFS[keyword].desc

func _details(card: Dictionary, deck_change: int, preview_upgrade: bool, turn_hint: String) -> PackedStringArray:
	var desc := GameData.get_card_description(card)
	var found: Array[String] = []
	for kw in KEYWORD_DEFS.keys():
		if kw == "Bite" and not desc.replace("Biteback", "").contains("Bite"): continue
		if kw == "Block": continue
		if kw == "Constrict" and not card.has("constrict") and card.get("special") != "squeeze":
			continue
		if kw == "Discard":
			if card.has("discard_hand") or card.has("damage_per_discard") or card.has("on_discard_draw") or card.has("on_discard_energy") or card.get("buffs",{}).has("discard_energy"): found.append(kw)
			continue
		if desc.contains(kw) or (kw == "Spectral" and card.has("spectral_copy")) or (kw == "Ants" and (card.get("buffs", {}).has("ants") or card.has("ant_cost"))):
			found.append(kw)

	# The face already shows the name, type and current (possibly modified) rules.
	var header := PackedStringArray([str(card.get("rarity", "common")).capitalize()])
	if card.has("build"): header.append(card.build)
	if card.has("partner"): header.append(str(card.partner).capitalize())
	match card.get("target"):
		"enemy": header.append("1 enemy")
		"all_enemies": header.append("All enemies")
	var lines := PackedStringArray(["[color=#%s]%s[/color]" % [UITheme.COL_GOLD.to_html(false), " · ".join(header)]])
	if not turn_hint.is_empty():
		if card.has("replicate"):
			lines[0] += "  ·  " + turn_hint
		else:
			lines.append(turn_hint)
	var buffs: Dictionary = card.get("buffs", {})
	if buffs.has("boulder_discount"):
		lines.append("Lasts until your next Attack. X still spends all Energy.")
	if buffs.has("prowl") or buffs.has("prowl_discount"):
		lines.append("Discounts stack to 0 and reset on Attack. X spends all Energy.")
	if buffs.has("twin_fangs"):
		lines.append("Pay once. Each Twin Fangs adds one replay.")
	if buffs.has("prowl_guard") or buffs.has("prowl_draw"):
		lines.append("Prowl, Boulder Lift and Dawn Ritual discount Attacks.")
	if card.has("fuse"):
		var fused := preload("res://scripts/combat/CardFlow.gd").fused(card,card)
		lines.append("[color=#ffeb43]%s[/color]  %s" % [GameData.get_card_display_name(fused), GameData.get_card_description(fused)])
	if card.has("play_top") or card.has("play_exhaust") or buffs.has("exhaust_replay"):
		lines.append("Targets lowest HP. Skips X, HP costs and chained top plays. Ant costs apply.")
	if card.has("delayed_damage"):
		lines.append("Hits at turn start. If the target dies, hits the first living enemy.")
	if (preview_upgrade or deck_change > 0) and card.has("upgrade") and not card.get("upgraded", false):
		var upgraded := card.duplicate(true)
		GameData.upgrade_card_instance(upgraded)
		var cost := "X" if upgraded.has("x_damage") or upgraded.has("x_block") else str(upgraded.cost)
		lines.append("[color=#85e6a4]Upgrade · %s Energy[/color]  %s" % [cost, GameData.get_card_description(upgraded)])
	if card.has("summon"):
		for id in card.summon:
			var token: Dictionary = GameData.CARDS[id]
			lines.append(token.name + "  ·  " + GameData.get_card_description(token).trim_suffix(" Ethereal. Exhaust."))
	var hp_tip := RunState.deck_hp_preview(card, deck_change)
	if hp_tip != "": lines.append(hp_tip)
	for kw in found:
		var color: Color = KEYWORD_DEFS[kw].color
		lines.append("[color=#%s]%s[/color]  %s" % [color.lightened(0.2).to_html(false), kw, description_for(kw, card)])
	return lines

func show_for_card(widget: CardWidget, area: Control, deck_change := 0, preview_upgrade := false, turn_hint := "") -> void:
	var bounds := area.get_global_rect()
	var center := widget.get_global_rect().get_center().x
	var bottom := bounds.position.y - 10.0
	if widget.in_combat_hand:
		# Use the final center, independent of draw and fan animations.
		center = bounds.position.x + widget.arc_pos.x + widget.pivot_offset.x
		bottom -= 20.0
	elif widget.hover_lift:
		bottom -= widget.get_global_rect().size.y * 0.05

	var card := widget.card_data
	var lines := _details(card, deck_change, preview_upgrade, turn_hint)
	if (widget.in_combat_hand and lines.size() == 1 and card.get("rarity") == "starter"
			and not card.has("build") and not card.has("partner") and turn_hint.is_empty()):
		hide()
		return
	var padding := get_theme_stylebox("panel").get_minimum_size()
	var screen_width := get_viewport_rect().size.x
	var max_width := screen_width - padding.x - 24.0
	var max_height := bottom - padding.y - 8.0
	if max_height < 1.0:
		hide()
		return
	var points := AudioManager.reading_size
	if lines.size() == 1 and points == 14: points = 13
	_text.add_theme_font_size_override("normal_font_size", points)
	_text.text = "\n".join(lines)
	_text.size.x = minf(max_width, 22.0 * AudioManager.reading_size)
	# In a shallow header, let extra details flow horizontally above the grid.
	if _text.get_content_height() > max_height:
		_text.text = "   ·   ".join(lines)
		while _text.get_content_height() > max_height and _text.size.x < max_width:
			_text.size.x = minf(max_width, _text.size.x * 1.5)
		# On very shallow screens omit trailing explanations a whole line at a time.
		while _text.get_content_height() > max_height and lines.size() > 1:
			lines.resize(lines.size() - 1)
			_text.text = "   ·   ".join(lines)
	# Trimming a wrapped line can push its final word onto a new line.
	if _text.get_line_count() == 1:
		_text.size.x = minf(_text.size.x, _text.get_content_width() + 2)
	if _text.get_content_height() > max_height:
		hide()
		return
	size = Vector2(_text.size.x, _text.get_content_height()) + padding
	global_position = Vector2(clampf(center - size.x / 2, 12, screen_width - size.x - 12), bottom - size.y).floor()
	show()

func hide_tooltip() -> void:
	hide()
