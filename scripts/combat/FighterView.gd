class_name FighterView
extends Control

signal fighter_hovered(fighter: FighterView, hovered: bool)
signal defeated
signal ascended

var is_player: bool = false
var fighter_id: String = ""
var display_name: String = ""
var hp: int = 50
var max_hp: int = 50
var block: int = 0
var statuses: Dictionary = {} # status_name -> int stacks
var climb_dodge_pct: int = 0  # +25% per Climb card played while Climb is active (max 75%)
var moves: Array = []
var move_index: int = 0
var current_intent: Dictionary = {}
var dead: bool = false
var targetable: bool = false
var _second_phase: Dictionary = {}
var _phase_name: String = ""

var _rig: FighterRig
var _intent_panel: PanelContainer
var _intent_row: HBoxContainer
var _intent_label: Label
var _name_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _block_badge: PanelContainer
var _block_label: Label
var _status_row: HFlowContainer
var _target_ring: TextureRect
var _hp_bar_bg_style: StyleBoxFlat
var _hp_bar_fill_style: StyleBoxFlat
var _intent_pulse_tween: Tween
var _breath_time: float = 0.0

const STATUS_INFO := {
	"vulnerable": {"icon": "💔", "color": Color(0.95, 0.35, 0.25), "desc": "Takes 50% more damage from Attacks."},
	"weak": {"icon": "💫", "color": Color(0.75, 0.55, 0.92), "desc": "Deals 25% less damage with Attacks."},
	"frail": {"icon": "🛡", "color": Color(0.62, 0.72, 0.85), "desc": "Gains 25% less Block from cards."},
	"strength": {"icon": "💪", "color": Color(0.98, 0.52, 0.18), "desc": "Increases Attack damage by X."},
	"dexterity": {"icon": "🪶", "color": Color(0.28, 0.85, 0.65), "desc": "Increases Block gained from cards by X."},
	"bleed": {"icon": "🩸", "color": Color(0.88, 0.14, 0.22), "desc": "Takes X damage at end of turn, then decreases by 1."},
	"poison": {"icon": "☠", "color": Color(0.32, 0.92, 0.34), "desc": "Takes X damage at start of turn, then decreases by 1."},
	"thorns": {"icon": "🌵", "color": Color(0.42, 0.78, 0.35), "desc": "Deals X damage back whenever hit by an Attack."},
	"metallicize": {"icon": "⚙", "color": Color(0.68, 0.76, 0.88), "desc": "Gains X Block at the end of turn."},
	"ritual": {"icon": "🔥", "color": Color(0.95, 0.78, 0.22), "desc": "Gains X Strength at the start of each turn."},
	"artifact": {"icon": "✨", "color": Color(0.88, 0.84, 0.45), "desc": "Negates the next X debuffs."},
	"regen": {"icon": "❤", "color": Color(0.95, 0.45, 0.62), "desc": "Heals X HP at start of turn, then decreases by 1."},
	"noxious": {"icon": "☁", "color": Color(0.35, 0.88, 0.48), "desc": "Applies X Poison to all enemies at start of turn."},
	"thousand_cuts": {"icon": "🗡", "color": Color(0.95, 0.62, 0.32), "desc": "Deals X damage to all enemies whenever you play a card."},
	"climb": {"icon": "🌿", "color": Color(0.30, 0.94, 0.58), "desc": "Chance to dodge incoming enemy attacks. Lasts X turns."},
	"climb_counter": {"label": "Climb Counter", "icon_id": "climb", "color": Color(0.30, 0.94, 0.58), "desc": "Your first Climb dodge each turn deals X damage to the attacker."},
	"scent": {"color": Color("ff8055"), "desc": "Each stack adds 2 damage per Attack hit. Lose 1 Scent after each Attack. Max 5."},
	"momentum": {"color": Color("ff9849"), "desc": "Each stack adds 1 damage per Attack hit. Lose 2 at turn end."},
	"plating": {"color": Color("7bdd91"), "desc": "At turn end gain Block equal to Plating, then lose 1 Plating. Max 10."},
	"resonance": {"icon_id": "crystal", "color": Color("e5adff"), "desc": "Extra damage per Crystal burst this combat."},
	"crystal": {"color": Color("d599ff"), "desc": "Every 3 Crystals deal 11 damage to ALL and grant 5 Block. Each burst adds 1 damage to future bursts this fight."},
	"soar": {"icon": "🪶", "color": Color(0.36, 0.82, 1.0), "desc": "Each stack adds 2 Attack damage, or 1 for Wind Feather. Gain up to 5 Block equal to Soar at turn end. Lose 1 on even turns."},
	"aerie": {"icon": "🦅", "color": Color(0.45, 0.86, 1.0), "desc": "Gain X Soar at the start of each turn."},
	"feather_guard": {"label": "Feather Guard", "icon_id": "soar", "color": Color(0.55, 0.88, 1.0), "desc": "Gain X Block before each Wind Feather hits."},
	"submerge": {"icon": "🌊", "color": Color(0.24, 0.82, 0.96), "desc": "Take 25% less Attack damage and deal +3 bonus Attack damage. Decreases by 1 each turn."},
	"pack": {"icon": "🐺", "color": Color(0.74, 0.60, 1.0), "desc": "At the end of your turn, each stack deals 3 damage to a random enemy."},
}

func setup_player(hero_data: Dictionary, cur_hp: int, cur_max_hp: int, sprite_scale: float = 1.15, mirror_sprite: bool = false) -> void:
	# CombatScreen reuses this view even after a previous hero faded out.
	show()
	is_player = true
	fighter_id = hero_data["id"]
	display_name = hero_data["name"]
	hp = cur_hp
	max_hp = cur_max_hp
	block = 0
	statuses.clear()
	climb_dodge_pct = 0
	dead = false
	_second_phase = {}
	_phase_name = ""
	_build_ui(hero_data["sprite"], sprite_scale, mirror_sprite)
	_intent_panel.visible = false
	update_ui()

func setup_enemy(enemy_data: Dictionary, rng: RandomNumberGenerator) -> void:
	is_player = false
	fighter_id = enemy_data["id"]
	display_name = enemy_data["name"]
	max_hp = rng.randi_range(int(enemy_data["hp_min"]), int(enemy_data["hp_max"]))
	hp = max_hp
	block = 0
	statuses.clear()
	moves = enemy_data["moves"].duplicate(true)
	move_index = 0
	dead = false
	_second_phase = enemy_data.get("second_phase", {})
	_phase_name = ""
	_build_ui(enemy_data["sprite"], float(enemy_data.get("scale", 1.0)))
	pick_next_intent()
	update_ui()

func _build_ui(sprite_path: String, sprite_scale: float, mirror_sprite: bool = false) -> void:
	for c in get_children():
		c.queue_free()

	var sprite_h: float = 205.0 * sprite_scale
	var sprite_w: float = 205.0 * sprite_scale
	# Let the transparent space above large portraits sit behind the intent.
	var frame_height := minf(sprite_h, 196.0 if not is_player else 232.0)
	custom_minimum_size = Vector2(maxf(205.0, sprite_w + 14.0), frame_height + (130.0 if not is_player else 90.0))
	size_flags_vertical = Control.SIZE_SHRINK_END
	mouse_filter = Control.MOUSE_FILTER_STOP
	_breath_time = randf() * TAU
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	# Intent badge (enemies only)
	var intent_wrap := CenterContainer.new()
	intent_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(intent_wrap)

	_intent_panel = PanelContainer.new()
	_intent_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.14, 0.08, 0.09, 0.92), Color(0.92, 0.45, 0.24), 8, 2))
	intent_wrap.add_child(_intent_panel)

	_intent_row = HBoxContainer.new()
	_intent_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_intent_row.add_theme_constant_override("separation", 5)
	_intent_panel.add_child(_intent_row)

	_intent_label = Label.new()
	_intent_label.add_theme_font_size_override("font_size", 14)
	_intent_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.80))
	_intent_row.add_child(_intent_label)

	# Sprite container grounded directly above name/HP bar with subtle ground shadow
	var sprite_wrap := Control.new()
	sprite_wrap.custom_minimum_size = Vector2(sprite_w, frame_height)
	sprite_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sprite_wrap)

	var shadow := UITheme.wash(Color(0.02, 0.01, 0.02, 0.78))
	shadow.size = Vector2(sprite_w, 28)
	shadow.position = Vector2(0, frame_height - 20)
	sprite_wrap.add_child(shadow)
	_target_ring = UITheme.wash(Color(1.0,0.62,0.12,0.67))
	_target_ring.size = Vector2(sprite_w, sprite_h) * 1.34
	_target_ring.position = Vector2(-sprite_w * 0.17, frame_height - sprite_h * 1.17)
	_target_ring.visible = false
	sprite_wrap.add_child(_target_ring)

	_rig = FighterRig.new()
	_rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sprite_wrap.add_child(_rig)
	_rig.offset_top = frame_height - sprite_h
	intent_wrap.z_index = 1
	if GameData.ENEMIES.get(fighter_id, {}).get("is_boss", false):
		# The Emperor's crown extends above the normal sprite frame.
		vbox.remove_child(intent_wrap)
		sprite_wrap.add_child(intent_wrap)
		intent_wrap.position = Vector2(-98, 4)
		intent_wrap.size = Vector2(98, 36)
	_rig.setup(UITheme.load_tex(sprite_path), sprite_w, sprite_h, is_player, mirror_sprite)

	# Name
	_name_label = Label.new()
	_name_label.text = display_name
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.03))
	_name_label.add_theme_constant_override("outline_size", 3)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_name_label)

	# HP bar + Block badge
	var hp_row := HBoxContainer.new()
	hp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_row.add_theme_constant_override("separation", 6)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hp_row)

	_block_badge = PanelContainer.new()
	_block_badge.visible = false
	_block_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color.TRANSPARENT
	bsb.border_color = Color(0.80, 0.94, 1.0)
	bsb.set_border_width_all(0)
	bsb.set_corner_radius_all(8)
	bsb.content_margin_left = 6
	bsb.content_margin_right = 6
	bsb.content_margin_top = 1
	bsb.content_margin_bottom = 1
	_block_badge.add_theme_stylebox_override("panel", bsb)
	hp_row.add_child(_block_badge)

	var blk_row := HBoxContainer.new()
	blk_row.alignment = BoxContainer.ALIGNMENT_CENTER
	blk_row.add_theme_constant_override("separation", 3)
	blk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blk_row.add_child(UITheme.make_icon("ui", "block", 16))
	_block_label = Label.new()
	_block_label.add_theme_font_size_override("font_size", 13)
	_block_label.add_theme_color_override("font_color", Color.WHITE)
	blk_row.add_child(_block_label)
	_block_badge.add_child(blk_row)

	var bar_wrap := Control.new()
	var boss: bool = GameData.ENEMIES.get(fighter_id, {}).get("is_boss", false)
	bar_wrap.custom_minimum_size = Vector2(218, 18) if boss else Vector2(155, 16)
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(bar_wrap)

	_hp_bar = ProgressBar.new()
	_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar.show_percentage = false
	var styles := UITheme.make_hp_bar_styles(UITheme.COL_EMERALD if is_player else UITheme.COL_CRIMSON)
	_hp_bar_bg_style = styles["bg"]
	_hp_bar_fill_style = styles["fill"]
	_hp_bar.add_theme_stylebox_override("background", _hp_bar_bg_style)
	_hp_bar.add_theme_stylebox_override("fill", _hp_bar_fill_style)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.add_theme_color_override("font_color", Color.WHITE)
	_hp_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.03))
	_hp_label.add_theme_constant_override("outline_size", 3)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(_hp_label)

	# Status pills row
	_status_row = HFlowContainer.new()
	_status_row.custom_minimum_size = Vector2(180, 26)
	_status_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_status_row.add_theme_constant_override("h_separation", 4)
	_status_row.add_theme_constant_override("v_separation", 3)
	vbox.add_child(_status_row)

func _process(_delta: float) -> void:
	pass

func get_status(s_name: String) -> int:
	return int(statuses.get(s_name, 0))

func add_status(s_name: String, amount: int) -> bool:
	if amount == 0:
		return false
	# Check Artifact for debuffs
	if s_name in ["vulnerable", "weak", "frail", "bleed", "poison", "scent"] and amount > 0:
		if get_status("artifact") > 0:
			statuses["artifact"] = get_status("artifact") - 1
			if statuses["artifact"] <= 0:
				statuses.erase("artifact")
			spawn_floating_text("BLOCKED!", Color(0.95, 0.88, 0.45))
			update_ui()
			return false
	statuses[s_name] = get_status(s_name) + amount
	if s_name == "scent":
		statuses[s_name] = mini(statuses[s_name], 5)
	if statuses[s_name] <= 0 and s_name != "strength" and s_name != "dexterity":
		statuses.erase(s_name)
	elif statuses[s_name] == 0:
		statuses.erase(s_name)
	update_ui()
	return true

func add_climb(turns: int = 2) -> void:
	statuses["climb"] = maxi(get_status("climb"), turns)
	climb_dodge_pct = mini(75, climb_dodge_pct + 25)
	spawn_floating_text("Climb! %d%% Dodge" % climb_dodge_pct, Color(0.32, 0.96, 0.62))
	if _rig != null:
		_rig.play_roar()
	update_ui()

func decay_debuffs(debuffs: Array = ["vulnerable", "weak", "frail", "climb"]) -> void:
	for k in debuffs:
		if statuses.has(k):
			statuses[k] = int(statuses[k]) - 1
			if statuses[k] <= 0:
				statuses.erase(k)
				if k == "climb":
					climb_dodge_pct = 0
	update_ui()

func gain_block(amount: int) -> void:
	if amount <= 0:
		return
	block += amount
	spawn_floating_text("+%d Block" % amount, UITheme.COL_BLOCK)
	play_block_flash()
	update_ui()

func play_block_flash() -> void:
	if _block_badge != null:
		_block_badge.pivot_offset = _block_badge.size * 0.5
		_block_badge.scale = Vector2(1.45, 1.45)
		var btw := create_tween()
		btw.tween_property(_block_badge, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Glowing blue shield burst over the fighter sprite (using painted Block icon!)
	var shield := UITheme.make_icon("ui", "block", 82)
	shield.modulate = Color(0.75, 0.94, 1.0, 0.92)
	shield.z_index = 45
	shield.pivot_offset = Vector2(41, 41)
	shield.position = Vector2(size.x * 0.5 - 41.0, size.y * 0.35 - 24.0)
	shield.scale = Vector2(0.55, 0.55)
	add_child(shield)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(shield, "scale", Vector2(1.35, 1.35), 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(shield, "modulate:a", 0.0, 0.42).set_delay(0.08)
	tw.chain().tween_callback(shield.queue_free)

func receive_damage(amount: int, pierce_block: bool = false) -> int:
	if dead or amount <= 0:
		return 0
	var remaining := amount
	if not pierce_block and block > 0:
		var absorbed := mini(block, remaining)
		block -= absorbed
		remaining -= absorbed
		if remaining == 0:
			spawn_floating_text("Blocked (%d)" % absorbed, UITheme.COL_BLOCK)
			AudioManager.play("block")
			if _hp_bar_fill_style:
				var base_c := UITheme.COL_EMERALD if is_player else UITheme.COL_CRIMSON
				_hp_bar_fill_style.bg_color = Color(0.45, 0.84, 1.0)
				var ftw := create_tween()
				ftw.tween_property(_hp_bar_fill_style, "bg_color", base_c, 0.28)
			update_ui()
			return 0
	if remaining >= hp and not _second_phase.is_empty():
		var dealt := hp
		_enter_second_phase()
		return dealt
	hp = maxi(0, hp - remaining)
	spawn_floating_text("-%d" % remaining, Color(1.0, 0.28, 0.22))
	play_hit_flash()
	if hp <= 0:
		dead = true
		set_targetable(false)
		if fighter_id == "lion_cub":
			show_fallen_cub()
		elif _rig != null:
			_rig.play_death(func():
				if is_instance_valid(self) and dead:
					visible = false
			)
		else:
			visible = false
	update_ui()
	if dead:
		defeated.emit()
	return remaining

func show_fallen_cub() -> void:
	dead = true
	hp = 0
	visible = true
	tooltip_text = "Slash has fallen. Revive him at a campfire."
	_rig.setup(UITheme.load_tex(GameData.ART_ENEMY + "lion_cub_fallen.png"), 150, 142, true, true)
	_rig.set_process(false)
	_rig.queue_redraw()
	update_ui()

func get_reserve_hp() -> int:
	return int(_second_phase.get("hp", 0))

func _enter_second_phase() -> void:
	var phase := _second_phase
	_second_phase = {}
	_phase_name = phase["name"]
	max_hp = int(phase["hp"])
	hp = max_hp
	block = 0
	moves = phase["moves"]
	move_index = 0
	# Keep the current telegraphed intent. The new moves start on the next enemy turn.
	add_status("strength", int(phase["strength"]))
	gain_block(int(phase["block"]))
	spawn_floating_text(_phase_name, UITheme.COL_GOLD)
	play_roar_anim()
	ascended.emit()

func heal_hp(amount: int) -> void:
	if dead or amount <= 0:
		return
	var before := hp
	hp = mini(max_hp, hp + amount)
	if hp > before:
		spawn_floating_text("+%d HP" % (hp - before), UITheme.COL_EMERALD)
	update_ui()

func pick_next_intent() -> void:
	if moves.is_empty():
		return
	current_intent = moves[move_index % moves.size()]
	move_index += 1

func calc_intent_damage(player_vuln: bool, extra_strength: int = 0) -> int:
	if not current_intent.has("damage"):
		return 0
	var dmg: float = float(int(current_intent["damage"]) + get_status("strength") + extra_strength)
	if get_status("weak") > 0:
		dmg *= 0.75
	if player_vuln:
		dmg *= 1.5
	return maxi(0, int(floor(dmg)))

static func submerged_damage(hit: int) -> int:
	return maxi(1, floori(hit * 0.75)) if hit > 0 else 0

func announced_hit(vulnerable: bool, submerged: bool) -> int:
	if not current_intent.has("damage"):
		return 0
	var strength := get_status("ritual") + int(current_intent.get("buffs", {}).get("strength", 0))
	if get_status("poison") >= hp:
		if _second_phase.is_empty():
			return 0
		strength += int(_second_phase.strength)
	var hit := calc_intent_damage(vulnerable, strength)
	return submerged_damage(hit) if submerged else hit

func update_intent_display(player_vuln: bool, cub_hp: int = 0, submerged: bool = false) -> void:
	if is_player or _intent_row == null:
		return
	for c in _intent_row.get_children():
		c.queue_free()

	var mtype: String = str(current_intent.get("type", "attack"))
	var label_name: String = str(current_intent.get("label", ""))
	var text := ""
	var tip := label_name + ": "
	var border_col := Color(0.92, 0.45, 0.24)
	var heavy_attack := false
	var icons_to_add: Array[String] = []

	if current_intent.has("damage"):
		var d := announced_hit(player_vuln, submerged)
		var hits := int(current_intent.get("hits", 1))
		var cub_hits := 0
		var cub_damage := 0
		if cub_hp > 0:
			cub_damage = announced_hit(false, false)
			cub_hits = hits if cub_damage == 0 else mini(hits, ceili(float(cub_hp) / cub_damage))
		var hero_hits := hits - cub_hits
		var total_d := d * hits
		var icon_id := "attack_light" if total_d < 8 else ("attack_med" if total_d < 16 else "attack_heavy")
		icons_to_add.append(icon_id)
		heavy_attack = (total_d >= 16)
		text = "%d" % d if hits == 1 else "%dx%d" % [d, hits]
		tip += "Deals %d damage%s. " % [d, (" x%d" % hits) if hits > 1 else ""]
		if cub_hits > 0:
			text = "%d to Slash" % cub_damage if cub_hits == 1 else "%dx%d to Slash" % [cub_damage, cub_hits]
			tip = "%s: %s. Your Block protects Slash. Excess damage reaches you. " % [label_name, text]
			if hero_hits > 0:
				text += " · %dx%d to you" % [d, hero_hits]
				tip += "If Slash falls, the remaining hits target you for %d damage each. " % d
		border_col = Color(1.0, 0.22, 0.16) if heavy_attack else Color(0.95, 0.34, 0.22)
		if mtype in ["attack_debuff", "attack_status"]:
			icons_to_add.append("debuff")
			tip += "Also applies debuff/status."
	elif mtype == "defend":
		icons_to_add.append("defend")
		text = "Defend"
		tip += "Gains %d Block." % int(current_intent.get("block", 0))
		border_col = UITheme.COL_BLOCK
	elif mtype == "defend_buff":
		icons_to_add.append("defend")
		icons_to_add.append("buff")
		text = "Guard"
		tip += "Gains Block and buffs itself."
		border_col = Color(0.45, 0.75, 0.95)
	elif mtype == "buff":
		icons_to_add.append("buff")
		text = "Buff"
		tip += "Strengthens itself."
		border_col = Color(0.95, 0.78, 0.22)
	elif mtype == "debuff_buff":
		icons_to_add.append("debuff")
		icons_to_add.append("buff")
		text = "Roar"
		tip += "Debuffs you and buffs itself."
		border_col = Color(0.82, 0.35, 0.92)

	for ic in icons_to_add:
		_intent_row.add_child(UITheme.make_icon("intents", ic, 22))
	if text != "":
		var lbl := Label.new()
		lbl.text = text
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_constant_override("outline_size", 4)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
		lbl.add_theme_color_override("font_outline_color", Color("190e11"))
		_intent_row.add_child(lbl)
	if get_reserve_hp() > 0:
		tip += "%s rises with %d HP when this health bar is depleted." % [_second_phase["name"], get_reserve_hp()]
	_intent_panel.tooltip_text = tip
	var sb := _intent_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_color = border_col
		sb.set_border_width_all(0)
		sb.bg_color = Color.TRANSPARENT
		sb.shadow_size = 0
	if _intent_pulse_tween != null and _intent_pulse_tween.is_valid():
		_intent_pulse_tween.kill()
		_intent_panel.scale = Vector2.ONE
	if heavy_attack:
		_intent_panel.pivot_offset = _intent_panel.size * 0.5
		_intent_pulse_tween = create_tween().set_loops()
		_intent_pulse_tween.tween_property(_intent_panel, "scale", Vector2(1.10, 1.10), 0.55).set_trans(Tween.TRANS_SINE)
		_intent_pulse_tween.tween_property(_intent_panel, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)

func update_ui() -> void:
	if _hp_bar == null:
		return
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "%d / %d" % [hp, max_hp]
	if get_reserve_hp() > 0:
		_hp_label.text = "I · " + _hp_label.text
	elif not _phase_name.is_empty():
		_hp_label.text = "II · " + _hp_label.text
	_block_badge.visible = block > 0
	_block_label.text = "%d" % block
	if _hp_bar_bg_style != null:
		if GameData.ENEMIES.get(fighter_id, {}).get("is_boss", false):
			_hp_bar_bg_style.border_color = UITheme.COL_BLOCK if block > 0 else UITheme.COL_GOLD
			_hp_bar_bg_style.set_border_width_all(1)
			_hp_bar_fill_style.bg_color = Color("b12351") if not _phase_name.is_empty() else Color("97351b")
		elif block > 0:
			_hp_bar_bg_style.border_color = Color(0.38, 0.78, 1.0)
			_hp_bar_bg_style.set_border_width_all(1)
		else:
			_hp_bar_bg_style.border_color = Color(0.38, 0.30, 0.24)
			_hp_bar_bg_style.set_border_width_all(1)

	for c in _status_row.get_children():
		c.queue_free()
	_status_row.visible = false
	# Show the next burst and progress together, even just after a burst.
	var visible_statuses := statuses.keys()
	if "resonance" in visible_statuses:
		visible_statuses.erase("resonance")
		if "crystal" not in visible_statuses:
			visible_statuses.append("crystal")
	for k in visible_statuses:
		var val := get_status(k)
		if val == 0 and k != "crystal":
			continue
		var info: Dictionary = STATUS_INFO.get(k, {"icon": "•", "color": Color.GRAY, "desc": k})
		var pill := PanelContainer.new()
		if k == "crystal":
			pill.tooltip_text = "Next burst deals %d damage to all enemies and grants 5 Block. Each burst adds 1 damage this fight." % (11 + get_status("resonance"))
		elif k == "climb":
			pill.tooltip_text = "Climb (%d turns): %d%% chance to dodge incoming enemy attacks!" % [val, climb_dodge_pct]
		else:
			pill.tooltip_text = "%s (%d): %s" % [info.get("label", k.capitalize()), val, info["desc"]]
		pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var prow := HBoxContainer.new()
		prow.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		prow.alignment = BoxContainer.ALIGNMENT_CENTER
		prow.add_theme_constant_override("separation", 3)
		prow.add_child(UITheme.make_icon("statuses", info.get("icon_id", k), 20))
		var lbl := Label.new()
		lbl.text = ("%d%%·%dt" % [climb_dodge_pct, val]) if k == "climb" else ("%d" % val)
		if k == "crystal":
			lbl.text = "%d/3 · %d dmg" % [val, 11 + get_status("resonance")]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_constant_override("outline_size", 4)
		prow.add_child(lbl)
		pill.add_child(prow)
		_status_row.visible = true
		_status_row.add_child(pill)

func set_targetable(enabled: bool) -> void:
	targetable = enabled and not dead
	set_aim_highlighted(false)

func set_aim_highlighted(active: bool) -> void:
	if not _target_ring:
		return
	_target_ring.visible = (active or targetable) and not dead
	_target_ring.modulate.a = 1.0 if active else 0.34
	_rig.modulate = Color(1.24,1.1,1.04) if active and not dead else Color.WHITE

func show_bloodmoon() -> void:
	if fighter_id == "boss_lion_emperor":
		var extent := _rig.custom_minimum_size
		_rig.setup(UITheme.load_tex(GameData.ART_ENEMY + "bloodmoon_ascendant.png"), extent.x, extent.y, false)
		_rig.play_roar()

func _on_mouse_entered() -> void:
	fighter_hovered.emit(self, true)

func _on_mouse_exited() -> void:
	fighter_hovered.emit(self, false)

func get_impact_center() -> Vector2:
	var r := get_global_rect()
	return Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.44)

func play_attack_lunge(_dir_x: float) -> void:
	if _rig != null:
		_rig.play_attack()

func play_roar_anim() -> void:
	if _rig != null:
		_rig.play_roar()

func play_hit_flash() -> void:
	if _rig != null:
		_rig.play_hit()

func spawn_floating_text(txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.z_index = 50
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.position = Vector2(size.x * 0.35 + randf_range(-18, 18), 45 + randf_range(-12, 12))
	add_child(lbl)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 55.0, 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)
