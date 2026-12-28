class_name KeywordTooltip
extends PanelContainer

# Floating dark-fantasy hover inspector that explains card keywords & mechanics next to the hovered card.

const KEYWORD_DEFS := {
	"Combo": {"color": Color("ffb451"), "desc": "Activates if you already attacked this enemy with another card this turn. Each player sets up their own Combo."},
	"Bite": {"color": Color("ff8268"), "desc": "0 Energy. Starts at 0 damage. Draw 1. Exhaust. Each play adds 1 damage to all Bites this combat, including future and exhausted ones."},
	"Transform": {"color": Color("ff8268"), "desc": "Replace a card in hand for this combat."},
	"Vulnerable": {"color": Color(0.95, 0.38, 0.28), "desc": "Target takes 50% more damage from Attacks."},
	"Weak": {"color": Color(0.78, 0.56, 0.95), "desc": "Target deals 25% less damage with Attacks."},
	"Frail": {"color": Color(0.62, 0.74, 0.88), "desc": "Target gains 25% less Block from cards."},
	"Strength": {"color": Color(0.98, 0.54, 0.20), "desc": "Increases Attack damage dealt by X."},
	"Dexterity": {"color": Color(0.28, 0.88, 0.66), "desc": "Increases Block gained from cards by X."},
	"Poison": {"color": Color(0.36, 0.94, 0.36), "desc": "Takes X damage (piercing Block) at start of turn, then decreases by 1."},
	"Thorns": {"color": Color(0.45, 0.82, 0.38), "desc": "Deals X damage back whenever hit by an Attack."},
	"Metallicize": {"color": Color(0.70, 0.78, 0.90), "desc": "Gains X Block at the start of each turn."},
	"Ritual": {"color": Color(0.96, 0.80, 0.24), "desc": "Gains X Strength at the start of each turn."},
	"Artifact": {"color": Color(0.90, 0.86, 0.48), "desc": "Negates the next X debuffs applied."},
	"Regen": {"color": Color(0.96, 0.48, 0.64), "desc": "Heals X HP at the start of turn, then decreases by 1."},
	"Retain": {"color": Color("ffc562"), "desc": "Keep this card in hand between turns."},
	"Discard": {"color": Color("ffbd83"), "desc": "Choose a card to discard. End-of-turn cleanup never triggers discard bonuses."},
	"Spectral": {"color": Color("92d8ff"), "desc": "A temporary copy costing 1 Energy. Exhausts when played or at turn end."},
	"Merge": {"color": Color("ffeb43"), "desc": "Drag onto a match to combine for free. Two upgraded cards make a + card. Playing an unmerged card adds a copy to discard, up to 6 per type each combat."},
	"Exhaust": {"color": Color(0.76, 0.66, 0.58), "desc": "Set aside for this combat. A replay effect can play an eligible Attack once more."},
	"Ethereal": {"color": Color(0.68, 0.76, 0.96), "desc": "If still in hand at end of turn, Exhausts."},
	"Bone Shiv": {"color": Color(0.46, 0.92, 0.62), "desc": "0-cost Attack: Deal 4 damage. Exhaust."},
	"Block": {"color": UITheme.COL_TEXT, "desc": "Prevents damage until the start of your next turn."},
	"Climb": {"color": Color(0.32, 0.96, 0.62), "desc": "25% dodge per hit. Each extra Climb card this turn adds 25%, up to 75%. Extra dodge expires at turn end."},
	"Ants": {"color": Color("ffc562"), "desc": "Ants carry over between turns. Pay the Ant cost beside Energy to play a card."},
	"Scent": {"color": Color("ff8055"), "desc": "Each stack adds 2 damage to every player’s Attack hits this turn, or 4 for Pursuit. Max 5."},
	"Fetch": {"color": Color("72caff"), "desc": "Return the most recently discarded Attack to hand. Your first successful Fetch each turn grants 1 Energy."},
	"Remove all debuffs": {"color": Color("abffeb"), "desc": "Clear Weak, Vulnerable, Frail and Poison."},
	"Constrict": {"color": Color("ffd16f"), "desc": "Reduce the enemy’s next Attack by this much in total, even across multiple hits. Protects each player."},
	"Constrict card": {"color": Color("ffd16f"), "desc": "Count cards that apply Constrict in your permanent deck. Each copy counts."},
	"Shed": {"color": Color("a3ffea"), "desc": "After play, this card evolves in your discard pile. Forms last until combat ends."},
	"Momentum": {"color": Color("ff9849"), "desc": "Each stack adds 1 damage per Attack hit. Lose 1 at turn end."},
	"Plating": {"color": Color("7bdd91"), "desc": "At turn end gain Block equal to Plating, then lose 1 Plating. Max 10."},
	"Crystal": {"color": Color("d599ff"), "desc": "Every 3 Crystals hit all enemies for 20 damage. Each burst adds 2 damage to later bursts this combat."},
	"Soar": {"color": Color(0.36, 0.82, 1.0), "desc": "Each stack adds 2 damage per hit. Each Attack spends 1 Soar unless it says otherwise. At turn end, gain 1 Block per stack, up to 5."},
	"Wind Feather": {"color": Color(0.55, 0.88, 1.0), "desc": "Free Attack. Deal 4 damage plus 2 per Soar. Spend 1 Soar if available. Exhaust."},
	"Submerge": {"color": Color(0.24, 0.82, 0.96), "desc": "Take 25% less Attack damage. Decreases by 1 each turn."},
	"Pack": {"color": Color(0.74, 0.60, 1.0), "desc": "Each wolf deals 3 damage to a random enemy at turn end. Triggering Pack early keeps all wolves."},
}

var _vbox: VBoxContainer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 110
	visible = false
	custom_minimum_size = Vector2(310, 0)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.09, 0.07, 0.08, 0.96), UITheme.COL_GOLD, 10, 2))
	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 6)
	_vbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vbox)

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

func show_for_card(card: Dictionary, anchor_rect: Rect2, viewport_size: Vector2, deck_change: int = 0, preview_upgrade: bool = false, turn_hint := "") -> void:
	var desc := GameData.get_card_description(card)
	var width := 412 if AudioManager.reading_size >= 16 else 322
	var found: Array[String] = []
	for kw in KEYWORD_DEFS.keys():
		if kw == "Constrict" and not card.has("constrict") and card.get("special") != "squeeze":
			continue
		if kw == "Discard":
			if card.has("discard_hand") or card.has("damage_per_discard") or card.has("on_discard_draw") or card.has("on_discard_energy") or card.get("buffs",{}).has("discard_energy"): found.append(kw)
			continue
		if desc.contains(kw) or (kw == "Spectral" and card.has("spectral_copy")) or (kw == "Ants" and (card.get("buffs", {}).has("ants") or card.has("ant_cost"))):
			found.append(kw)

	for c in _vbox.get_children():
		_vbox.remove_child(c)
		c.queue_free()

	# Always show crisp card summary header so EVERY card (including Quick Slash!) has useful hover info
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 2)
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var ctype := str(card.get("rarity", "common")).capitalize() + " " + str(card.get("type", "skill")).capitalize()
	var tgt := str(card.get("target", "self"))
	var tgt_lbl := "Single Enemy" if tgt == "enemy" else ("All Enemies" if tgt == "all_enemies" else "Self")
	var hdr := Label.new()
	hdr.text = "%s  •  %s (%s)" % [GameData.get_card_display_name(card), ctype, tgt_lbl]
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", UITheme.COL_GOLD)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.add_child(hdr)

	var sbody := Label.new()
	var tags := GameData.mechanic_tags(card)
	sbody.text = ("  ·  ".join(tags) + "\n" if not tags.is_empty() else "") + desc
	var buffs: Dictionary = card.get("buffs", {})
	if buffs.has("boulder_discount"):
		sbody.text += "\nCarries over between turns. Any Attack spends it. X still spends all Energy."
	if buffs.has("prowl") or buffs.has("prowl_discount"):
		sbody.text += "\nDiscounts stack down to 0. Any Attack spends them. X still spends all Energy."
	if buffs.has("twin_fangs"):
		sbody.text += "\nPay once. Each Twin Fangs adds one replay."
	if buffs.has("prowl_guard") or buffs.has("prowl_draw"):
		sbody.text += "\nUse Prowl, Boulder Lift or Dawn Ritual to lower an Attack’s cost."
	if card.has("fuse"):
		var fused := preload("res://scripts/combat/CardFlow.gd").fused(card,card)
		var match_hint := "With another upgraded copy" if fused.upgraded else "Drag onto a match"
		sbody.text += "\n%s → %s. %s" % [match_hint, GameData.get_card_display_name(fused), GameData.get_card_description(fused)]
	if card.has("play_top") or card.has("play_exhaust") or card.get("buffs",{}).has("exhaust_replay"):
		sbody.text += "\nAuto-targets the lowest HP enemy. Skips X, HP costs and chained top plays. Ant costs still apply."
	if card.has("delayed_damage"):
		sbody.text += "\nHits at the start of your turn. If the target dies, hits the first living enemy."
	if not turn_hint.is_empty():
		sbody.text += "\n" + turn_hint
	if (preview_upgrade or deck_change > 0) and card.has("upgrade") and not card.get("upgraded", false):
		var upgraded := card.duplicate(true)
		GameData.upgrade_card_instance(upgraded)
		sbody.text += "\n\nUpgrade  ·  %s Energy\n%s" % ["X" if upgraded.has("x_damage") or upgraded.has("x_block") else str(upgraded.cost), GameData.get_card_description(upgraded)]
	if card.has("summon"):
		for id in card.summon:
			var token: Dictionary = GameData.CARDS[id]
			sbody.text += "\n" + token.name + "  ·  " + GameData.get_card_description(token).trim_suffix(" Ethereal. Exhaust.")
	var hp_tip := RunState.deck_hp_preview(card, deck_change)
	if hp_tip != "":
		sbody.text += "\n\n" + hp_tip
	sbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sbody.custom_minimum_size = Vector2(width - 24, 0)
	sbody.add_theme_font_size_override("font_size", AudioManager.reading_size)
	sbody.add_theme_color_override("font_color", UITheme.COL_TEXT)
	sbody.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.add_child(sbody)
	_vbox.add_child(summary)

	if not found.is_empty():
		var sep := HSeparator.new()
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vbox.add_child(sep)

	for kw in found:
		var info: Dictionary = KEYWORD_DEFS[kw]
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 1)
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var title := Label.new()
		title.text = kw
		title.add_theme_font_size_override("font_size", 13)
		title.add_theme_color_override("font_color", info["color"])
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(title)

		var body := Label.new()
		body.text = description_for(kw, card)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(width - 24, 0)
		body.add_theme_font_size_override("font_size", AudioManager.reading_size)
		body.add_theme_color_override("font_color", UITheme.COL_TEXT)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(body)

		_vbox.add_child(entry)

	visible = true
	custom_minimum_size = Vector2(width, 0)
	size = Vector2(width, 0)
	reset_size()
	# Wait one layout pass? Calculate immediately from minimum size & clamp to viewport
	var min_s := get_combined_minimum_size()
	size = Vector2(maxf(width, min_s.x), min_s.y)
	# Position cleanly to the right of the card (or left if near right edge)
	var px := anchor_rect.position.x + anchor_rect.size.x + 30.0
	# Keep the other offers visible when inspecting an outside reward.
	if deck_change > 0 and anchor_rect.position.x - size.x >= 40.0 and anchor_rect.get_center().x < viewport_size.x * 0.45:
		px = anchor_rect.position.x - size.x - 30.0
	elif px + size.x > viewport_size.x - 16.0:
		px = anchor_rect.position.x - size.x - 30.0
	var py := clampf(anchor_rect.position.y, 66.0, viewport_size.y - size.y - 16.0)
	position = Vector2(clampf(px, 4, viewport_size.x - size.x - 4), maxf(4, py))

func hide_tooltip() -> void:
	visible = false
