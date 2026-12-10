class_name CombatScreen
extends Control

signal combat_won(encounter_kind: String, recruited_cub: bool)
signal combat_lost
signal request_pile_view(title: String, cards: Array)

var encounter_kind: String = "combat" # combat | elite | boss
var current_enemy_ids: Array = []
var player_view: FighterView
var _cub_slot: CenterContainer
var _cub_view: FighterView
var _cub_reward_hp: int = 0
var enemies: Array[FighterView] = []

var energy: int = 3
var max_energy: int = 3
var turn_number: int = 0
var attacks_played_this_turn: int = 0
var cards_played_this_turn: int = 0
var is_player_turn: bool = false
var combat_over: bool = false
var input_blocked: bool = false
var _combat_generation: int = 0

var draw_pile: Array = []
var hand: Array = []
var discard_pile: Array = []
var exhaust_pile: Array = []

var selected_card_widget: CardWidget = null
var pending_potion_idx: int = -1

var _bg_rect: TextureRect
var _arena_row: HBoxContainer
var _enemy_box: HBoxContainer
var _hand_arc: Control
var _hand_widgets: Array[CardWidget] = []
var _hovered_hand_widget: CardWidget = null
var _newly_drawn_cards: Array = []
var _energy_orb: PanelContainer
var _energy_label: Label
var _draw_btn: Button
var _discard_btn: Button
var _exhaust_label: Label
var _end_turn_btn: Button
var _banner_label: Label
var _hint_label: Label
var _cancel_aim_btn: Button
var _targeting_arrow: TargetingArrow
var _keyword_tooltip: KeywordTooltip
var _hovered_enemy: FighterView = null
var _pointer_position: Vector2

var _drag_layer: Control
var _play_zone_banner: PanelContainer
var _dragging_card: Dictionary = {}
var _drag_ghost: CardWidget = null
var _drag_source_widget: CardWidget = null
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _sticky_card_mode: bool = false
var _aim_left_bottom: bool = false
var _last_drag_x: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_layout()

func _build_layout() -> void:
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	# Atmospheric dark bottom gradient for crisp card readability
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.05, 0.03, 0.04, 0.36)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_vbox.offset_top = 94 # Leave room for two-tier top HUD + relic shelf
	main_vbox.offset_left = 18
	main_vbox.offset_right = -18
	main_vbox.offset_bottom = -10
	main_vbox.add_theme_constant_override("separation", 6)
	add_child(main_vbox)

	# Combat banner / targeting hint + Cancel button
	var hint_row := HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", 12)
	hint_row.custom_minimum_size = Vector2(0, 30)
	main_vbox.add_child(hint_row)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.03))
	_hint_label.add_theme_constant_override("outline_size", 3)
	hint_row.add_child(_hint_label)

	_cancel_aim_btn = Button.new()
	_cancel_aim_btn.text = "✕ Cancel (Right-Click / Esc)"
	_cancel_aim_btn.visible = false
	_cancel_aim_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(_cancel_aim_btn, UITheme.COL_CRIMSON, Color(0.28, 0.10, 0.10, 0.94))
	_cancel_aim_btn.pressed.connect(func():
		AudioManager.play("click")
		_cancel_targeting()
		_refresh_all_ui()
	)
	hint_row.add_child(_cancel_aim_btn)

	# Arena: Player on left, Enemies on right
	_arena_row = HBoxContainer.new()
	_arena_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_arena_row.add_theme_constant_override("separation", 60)
	main_vbox.add_child(_arena_row)

	var allies := HBoxContainer.new()
	allies.add_theme_constant_override("separation", 12)
	_arena_row.add_child(allies)
	player_view = FighterView.new()
	allies.add_child(player_view)
	_cub_slot = CenterContainer.new()
	_cub_slot.size_flags_vertical = Control.SIZE_SHRINK_END
	_cub_slot.custom_minimum_size.x = 174
	_cub_slot.hide()
	allies.add_child(_cub_slot)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(60, 10)
	_arena_row.add_child(spacer)

	_enemy_box = HBoxContainer.new()
	_enemy_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemy_box.add_theme_constant_override("separation", 18)
	_arena_row.add_child(_enemy_box)

	# Bottom dock: Energy + Draw | Hand | Discard + End Turn
	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 232)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	main_vbox.add_child(bottom)

	# Left controls
	var left_col := VBoxContainer.new()
	left_col.alignment = BoxContainer.ALIGNMENT_END
	left_col.custom_minimum_size = Vector2(115, 0)
	left_col.add_theme_constant_override("separation", 8)
	bottom.add_child(left_col)

	_energy_orb = PanelContainer.new()
	_energy_orb.custom_minimum_size = Vector2(84, 84)
	_energy_orb.pivot_offset = Vector2(42, 42)
	var osb := StyleBoxFlat.new()
	osb.bg_color = Color(0.84, 0.48, 0.12)
	osb.border_color = Color(1.0, 0.86, 0.36)
	osb.set_border_width_all(4)
	osb.set_corner_radius_all(42)
	osb.shadow_color = Color(0, 0, 0, 0.5)
	osb.shadow_size = 8
	_energy_orb.add_theme_stylebox_override("panel", osb)
	var orb_center := CenterContainer.new()
	orb_center.add_child(_energy_orb)
	left_col.add_child(orb_center)

	_energy_label = Label.new()
	_energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_energy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_energy_label.add_theme_font_size_override("font_size", 26)
	_energy_label.add_theme_color_override("font_color", Color.WHITE)
	_energy_label.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	_energy_label.add_theme_constant_override("outline_size", 4)
	_energy_orb.add_child(_energy_label)

	_draw_btn = Button.new()
	_draw_btn.text = "Draw: 0"
	UITheme.style_button(_draw_btn, UITheme.COL_GOLD)
	_draw_btn.pressed.connect(func(): request_pile_view.emit("Draw Pile", draw_pile))
	left_col.add_child(_draw_btn)

	# Non-clipping curved hand arc (true Slay-the-Spire fan layout)
	_hand_arc = Control.new()
	_hand_arc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_arc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hand_arc.clip_contents = false
	_hand_arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_arc.resized.connect(_layout_hand_arc)
	bottom.add_child(_hand_arc)

	# Right controls
	var right_col := VBoxContainer.new()
	right_col.alignment = BoxContainer.ALIGNMENT_END
	right_col.custom_minimum_size = Vector2(126, 0)
	right_col.add_theme_constant_override("separation", 8)
	bottom.add_child(right_col)

	_end_turn_btn = Button.new()
	_end_turn_btn.text = "END TURN"
	_end_turn_btn.custom_minimum_size = Vector2(122, 52)
	_end_turn_btn.add_theme_font_size_override("font_size", 16)
	UITheme.style_button(_end_turn_btn, Color(0.95, 0.36, 0.22), Color(0.38, 0.12, 0.10, 0.96))
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	right_col.add_child(_end_turn_btn)

	_discard_btn = Button.new()
	_discard_btn.text = "Discard: 0"
	UITheme.style_button(_discard_btn, UITheme.COL_GOLD_DIM)
	_discard_btn.pressed.connect(func(): request_pile_view.emit("Discard Pile", discard_pile))
	right_col.add_child(_discard_btn)

	_exhaust_label = Label.new()
	_exhaust_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exhaust_label.add_theme_font_size_override("font_size", 11)
	_exhaust_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	right_col.add_child(_exhaust_label)

	# Center floating Turn Banner
	_banner_label = Label.new()
	_banner_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 38)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_label.visible = false
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_label)

	_targeting_arrow = TargetingArrow.new()
	add_child(_targeting_arrow)

	_drag_layer = Control.new()
	_drag_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drag_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_layer.z_index = 85
	add_child(_drag_layer)

	_play_zone_banner = PanelContainer.new()
	_play_zone_banner.visible = false
	_play_zone_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_zone_banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.14, 0.22, 0.12, 0.88), Color(0.45, 0.96, 0.52), 10, 2))
	var pzl := Label.new()
	pzl.text = "▲  Release here to Play  ▲"
	pzl.add_theme_font_size_override("font_size", 15)
	pzl.add_theme_color_override("font_color", Color(0.88, 1.0, 0.88))
	_play_zone_banner.add_child(pzl)
	_drag_layer.add_child(_play_zone_banner)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)

func start_combat(enemy_ids: Array, kind: String, cub_reward_hp: int = 0) -> void:
	stop_combat()
	encounter_kind = kind
	current_enemy_ids = enemy_ids.duplicate()
	_cub_reward_hp = cub_reward_hp
	combat_over = false
	turn_number = 0
	max_energy = RunState.base_energy

	var act := RunState.get_current_act()
	_bg_rect.texture = UITheme.load_tex(act["bg"])

	var hero_data: Dictionary = GameData.HEROES[RunState.hero_id]
	player_view.setup_player(hero_data, RunState.hp, RunState.max_hp)
	if is_instance_valid(_cub_view):
		_cub_view.queue_free()
		_cub_view = null
	_cub_slot.visible = RunState.cub_hp > 0
	if _cub_slot.visible:
		_cub_view = FighterView.new()
		_cub_slot.add_child(_cub_view)
		var cub_data := {"id": "lion_cub", "name": "Lion Cub", "sprite": GameData.ENEMIES["lion_cub_30"]["sprite"]}
		_cub_view.setup_player(cub_data, RunState.cub_hp, RunState.cub_max_hp, 0.70, true)
		_cub_view.custom_minimum_size.x = 174
		_cub_view.tooltip_text = "Takes combat damage for you while alive. Your Block does not protect the cub."

	for e in enemies:
		e.queue_free()
	enemies.clear()
	for eid in enemy_ids:
		Compendium.mark_enemy(eid)
		var enemy_data: Dictionary = GameData.ENEMIES[eid]
		var fv := FighterView.new()
		_enemy_box.add_child(fv)
		fv.setup_enemy(enemy_data, RunState.rng)
		if cub_reward_hp == 0:
			fv.defeated.connect(_on_enemy_defeated.bind(enemy_data.get("is_boss", false)))
		enemies.append(fv)

	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	exhaust_pile.clear()
	for c in RunState.deck:
		draw_pile.append(c.duplicate(true))
	draw_pile.shuffle()

	_apply_start_of_combat_relics()
	_start_player_turn()

func _on_enemy_defeated(is_boss: bool) -> void:
	RunState.stats_enemies_slain += 1
	if is_boss:
		RunState.stats_bosses_slain += 1

func stop_combat() -> void:
	_combat_generation += 1
	combat_over = true
	is_player_turn = false
	_cancel_targeting()

func _apply_start_of_combat_relics() -> void:
	if RunState.has_relic("acacia_bark"):
		player_view.gain_block(8)
		RunState.trigger_relic("acacia_bark")
	if RunState.has_relic("cheetah_claw"):
		player_view.add_status("strength", 1)
		RunState.trigger_relic("cheetah_claw")
	if RunState.has_relic("lion_tooth"):
		player_view.add_status("strength", 2)
		RunState.trigger_relic("lion_tooth")
	if RunState.has_relic("amber_shard"):
		player_view.add_status("dexterity", 1)
		RunState.trigger_relic("amber_shard")
	if RunState.has_relic("thorny_collar"):
		player_view.add_status("thorns", 3)
		RunState.trigger_relic("thorny_collar")
	if RunState.has_relic("iron_bracer"):
		player_view.add_status("metallicize", 3)
		RunState.trigger_relic("iron_bracer")
	if RunState.has_relic("ancestral_mask"):
		player_view.add_status("artifact", 1)
		RunState.trigger_relic("ancestral_mask")
	if RunState.has_relic("sunstone_amulet"):
		player_view.add_status("artifact", 1)
		RunState.trigger_relic("sunstone_amulet")
	if RunState.has_relic("sacred_bark_idol"):
		player_view.add_status("strength", 1)
		player_view.add_status("dexterity", 1)
		RunState.trigger_relic("sacred_bark_idol")
	if RunState.has_relic("obsidian_crown"):
		player_view.add_status("vulnerable", 2)
		RunState.trigger_relic("obsidian_crown")
	for e in enemies:
		if RunState.has_relic("cracked_fang"):
			e.add_status("vulnerable", 1)
			RunState.trigger_relic("cracked_fang")
		if RunState.has_relic("venom_gland"):
			e.add_status("poison", 3)
			RunState.trigger_relic("venom_gland")
	if RunState.has_relic("serrated_tooth"):
		for e in enemies:
			e.add_status("bleed", 2)
		RunState.trigger_relic("serrated_tooth")
	if RunState.has_relic("lunar_fang"):
		player_view.add_status("pack", 2)
		RunState.trigger_relic("lunar_fang")

func _start_player_turn() -> void:
	if combat_over:
		return
	turn_number += 1
	RunState.stats_turns_taken += 1
	attacks_played_this_turn = 0
	cards_played_this_turn = 0
	if RunState.has_relic("bone_talisman"):
		RunState.set_relic_counter("bone_talisman", 0)
	if RunState.has_relic("lunar_fang"):
		RunState.set_relic_counter("lunar_fang", 0)
	if RunState.has_relic("storm_plume"):
		RunState.set_relic_counter("storm_plume", 0)
	if RunState.has_relic("war_drum"):
		RunState.set_relic_counter("war_drum", turn_number % 3)
	is_player_turn = true
	player_view.block = 0
	var gained := max_energy - energy
	energy = max_energy
	if gained > 0 or turn_number == 1:
		_animate_energy_change(max_energy)
	selected_card_widget = null
	pending_potion_idx = -1
	if _targeting_arrow:
		_targeting_arrow.stop_aiming()
	if _keyword_tooltip:
		_keyword_tooltip.hide_tooltip()
	_set_enemies_targetable(false)

	# Start-of-turn powers & relics
	if player_view.get_status("ritual") > 0:
		player_view.add_status("strength", player_view.get_status("ritual"))
	if player_view.get_status("aerie") > 0:
		player_view.add_status("soar", player_view.get_status("aerie"))
	if player_view.get_status("noxious") > 0:
		var n_amt := player_view.get_status("noxious")
		for e in _living_enemies():
			e.add_status("poison", n_amt)
	if player_view.get_status("regen") > 0:
		var r_amt := player_view.get_status("regen")
		player_view.heal_hp(r_amt)
		RunState.hp = player_view.hp
		RunState.state_changed.emit()
		player_view.add_status("regen", -1)
	if RunState.has_relic("war_drum") and turn_number % 3 == 0:
		player_view.add_status("strength", 2)
		player_view.spawn_floating_text("War Drum +2 STR!", UITheme.COL_GOLD)
		RunState.trigger_relic("war_drum")

	var draw_count := 5
	if RunState.has_relic("sunstone_amulet"):
		draw_count += 1
		RunState.trigger_relic("sunstone_amulet")
	if turn_number == 1:
		if RunState.has_relic("jungle_charm"):
			draw_count += 2
			RunState.trigger_relic("jungle_charm")
		if RunState.has_relic("swift_anklet"):
			draw_count += 1
			RunState.trigger_relic("swift_anklet")
	_draw_cards(draw_count)
	_show_turn_banner("YOUR TURN")
	_refresh_all_ui()

func _draw_cards(count: int) -> void:
	var drawn: Array = []
	for _i in range(count):
		if hand.size() >= 10:
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile = discard_pile.duplicate(true)
			discard_pile.clear()
			draw_pile.shuffle()
		if not draw_pile.is_empty():
			var c: Dictionary = draw_pile.pop_back()
			hand.append(c)
			drawn.append(c)
			_newly_drawn_cards.append(c)
	if not drawn.is_empty():
		AudioManager.play("card_draw")
		_pulse_control(_draw_btn, 1.18)

func _calc_card_damage(card: Dictionary, target: FighterView = null) -> int:
	if not card.has("damage"):
		return -1
	var soar_bonus := player_view.get_status("soar") * 2
	var submerge_bonus := 3 if player_view.get_status("submerge") > 0 else 0
	var dmg: float = float(int(card["damage"]) + player_view.get_status("strength") + soar_bonus + submerge_bonus)
	if player_view.get_status("weak") > 0:
		dmg *= 0.75
	if target != null and target.get_status("vulnerable") > 0:
		dmg *= 1.5
		if card.get("special") == "double_if_vulnerable":
			dmg *= 2.0
	if card.get("special") == "double_if_submerged" and player_view.get_status("submerge") > 0:
		dmg *= 2.0
	return maxi(0, int(floor(dmg)))

func _calc_hit_damage(card: Dictionary, target: FighterView) -> int:
	var damage := _calc_card_damage(card, target)
	if card.get("special") == "bleed_burst":
		damage += target.get_status("bleed") * 2
	elif card.get("special") == "pack_burst":
		damage += player_view.get_status("pack") * 2
	elif card.get("special") == "alpha_pack_burst":
		damage += player_view.get_status("pack") * 3
	return damage

func _calc_card_block(card: Dictionary) -> int:
	if not card.has("block"):
		return -1
	var blk: float = float(int(card["block"]) + player_view.get_status("dexterity"))
	if player_view.get_status("frail") > 0:
		blk *= 0.75
	return maxi(0, int(floor(blk)))

func _refresh_all_ui() -> void:
	player_view.update_ui()
	var p_vuln := player_view.get_status("vulnerable") > 0
	var cub_hp := RunState.cub_hp
	for e in enemies:
		if not e.dead:
			e.update_intent_display(p_vuln, cub_hp)
			e.update_ui()
			if cub_hp > 0 and e.get_status("poison") < e.hp:
				cub_hp = maxi(0, cub_hp - e.calc_intent_damage(false) * int(e.current_intent.get("hits", 1)))

	_energy_label.text = "%d/%d" % [energy, max_energy]
	_draw_btn.text = "Draw: %d" % draw_pile.size()
	_discard_btn.text = "Discard: %d" % discard_pile.size()
	_exhaust_label.text = "Exhaust: %d" % exhaust_pile.size()
	_end_turn_btn.disabled = not is_player_turn or combat_over

	if pending_potion_idx >= 0:
		var pid: String = RunState.potions[pending_potion_idx]
		_hint_label.text = "Aim & click an enemy for %s" % GameData.POTIONS[pid]["name"]
		_cancel_aim_btn.visible = true
	elif not _dragging_card.is_empty():
		var cname := GameData.get_card_display_name(_dragging_card)
		if _dragging_card.get("target") == "enemy":
			_hint_label.text = "Drag onto an enemy to play %s" % cname
		else:
			_hint_label.text = "Drag upward toward center to play %s" % cname
		_cancel_aim_btn.visible = false
	elif selected_card_widget != null:
		_hint_label.text = "Aim & click an enemy for %s" % GameData.get_card_display_name(selected_card_widget.card_data)
		_cancel_aim_btn.visible = true
	else:
		_hint_label.text = ""
		_cancel_aim_btn.visible = false

	# Rebuild hand cards along a true Slay-the-Spire curved fan arc
	var sel_card_ref: Dictionary = selected_card_widget.card_data if selected_card_widget else {}
	selected_card_widget = null
	_hovered_hand_widget = null
	for c in _hand_arc.get_children():
		c.queue_free()
	_hand_widgets.clear()

	var living := _living_enemies()
	var single_target: FighterView = living[0] if living.size() == 1 else null
	var any_playable := false

	for i in range(hand.size()):
		var card: Dictionary = hand[i]
		var cw := CardWidget.new()
		var cost: int = int(card.get("cost", 0))
		var can_play: bool = is_player_turn and not combat_over and not bool(card.get("unplayable", false)) and cost <= energy
		if can_play:
			any_playable = true
		var is_cond := _is_card_conditional_active(card, living)
		var p_dmg := _calc_card_damage(card, single_target)
		var p_blk := _calc_card_block(card)
		cw.setup(card, p_dmg, p_blk, can_play, is_cond, true)
		if is_same(card, sel_card_ref):
			selected_card_widget = cw
			cw.set_selected(true)
		cw.card_pressed.connect(_on_card_pressed)
		cw.card_hovered.connect(_on_card_hovered)
		_hand_arc.add_child(cw)
		_hand_widgets.append(cw)

	# Highlight END TURN button when no playable cards remain!
	if is_player_turn and not combat_over and not any_playable:
		UITheme.style_button(_end_turn_btn, Color(1.0, 0.86, 0.28), Color(0.54, 0.24, 0.10, 0.98))
		var sb := _end_turn_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if sb:
			sb.shadow_color = Color(1.0, 0.80, 0.24, 0.72)
			sb.shadow_size = 12
	else:
		UITheme.style_button(_end_turn_btn, Color(0.95, 0.36, 0.22), Color(0.38, 0.12, 0.10, 0.96))

	_layout_hand_arc()
	_newly_drawn_cards.clear()

func _is_card_conditional_active(card: Dictionary, living: Array[FighterView]) -> bool:
	var sp := str(card.get("special", ""))
	if sp == "":
		return false
	if sp in ["soar_burst", "energy_if_soar"] and player_view.get_status("soar") > 0:
		return true
	for e in living:
		if sp == "double_if_vulnerable" and e.get_status("vulnerable") > 0:
			return true
		if sp == "bleed_burst" and e.get_status("bleed") > 0:
			return true
		if sp == "multiply_poison" and e.get_status("poison") > 0:
			return true
	return false

func _layout_hand_arc() -> void:
	var n := _hand_widgets.size()
	if n == 0:
		return
	var vp := get_viewport_rect().size
	var arc_w := _hand_arc.size.x if _hand_arc.size.x > 200.0 else maxf(880.0, vp.x - 300.0)
	var arc_h := _hand_arc.size.y if _hand_arc.size.y > 100.0 else 232.0
	var center_x := arc_w * 0.5
	var base_y := arc_h - 232.0
	var spacing := minf(152.0, (arc_w - 160.0) / maxf(1.0, float(n - 1)))
	var draw_origin := Vector2(40.0, arc_h - 60.0)
	if _draw_btn != null and is_instance_valid(_draw_btn):
		draw_origin = (_draw_btn.global_position + _draw_btn.size * 0.5) - _hand_arc.global_position - Vector2(77, 111)

	var draw_idx := 0
	for i in range(n):
		var cw := _hand_widgets[i]
		var norm := float(i) - float(n - 1) * 0.5
		var tx := center_x + norm * spacing - 77.0
		var ty := base_y + norm * norm * 3.2
		var trot := clampf(norm * 0.038, -0.18, 0.18)
		cw.arc_pos = Vector2(tx, ty)
		cw.arc_rot = trot
		cw.arc_z = i + 1
		cw.z_index = cw.arc_z

		if _newly_drawn_cards.has(cw.card_data):
			cw.position = draw_origin
			cw.scale = Vector2(0.26, 0.26)
			cw.rotation = -0.35
			var delay := float(draw_idx) * 0.045
			draw_idx += 1
			var tw := cw.create_tween()
			if delay > 0.0:
				tw.tween_interval(delay)
			var par := tw.parallel()
			par.tween_property(cw, "position", cw.arc_pos, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			par.tween_property(cw, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			par.tween_property(cw, "rotation", cw.arc_rot, 0.24).set_ease(Tween.EASE_OUT)
		else:
			cw.position = cw.arc_pos
			cw.rotation = cw.arc_rot
			cw.scale = Vector2.ONE

func _update_arc_hover_spread() -> void:
	var n := _hand_widgets.size()
	var hov_i := _hand_widgets.find(_hovered_hand_widget)
	for i in range(n):
		var cw := _hand_widgets[i]
		if not is_instance_valid(cw):
			continue
		var target_pos := cw.arc_pos
		var target_rot := cw.arc_rot
		var target_scale := Vector2.ONE
		if i == hov_i:
			target_pos = Vector2(cw.arc_pos.x, cw.arc_pos.y - 16.0)
			target_rot = 0.0
			target_scale = Vector2(1.09, 1.09)
			cw.z_index = 45
		else:
			cw.z_index = cw.arc_z
			if hov_i >= 0:
				var dist := i - hov_i
				var push := (28.0 / float(abs(dist))) * (1.0 if dist > 0 else -1.0)
				target_pos.x += push
		var tw := cw.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(cw, "position", target_pos, 0.11)
		tw.tween_property(cw, "rotation", target_rot, 0.11)
		tw.tween_property(cw, "scale", target_scale, 0.11)

func _on_card_hovered(widget: CardWidget, hovered: bool) -> void:
	if hovered and not _targeting_arrow.active and _dragging_card.is_empty():
		_hovered_hand_widget = widget
		_update_arc_hover_spread()
		_keyword_tooltip.show_for_card(widget.card_data, widget.get_global_rect(), get_viewport_rect().size)
	elif not hovered:
		if _hovered_hand_widget == widget:
			_hovered_hand_widget = null
			_update_arc_hover_spread()
		_keyword_tooltip.hide_tooltip()

func _on_card_pressed(widget: CardWidget, pointer: Vector2) -> void:
	if not is_player_turn or combat_over or not widget.playable:
		return
	_keyword_tooltip.hide_tooltip()
	_cancel_targeting()

	# Start grabbing / dragging this card!
	_dragging_card = widget.card_data
	_drag_source_widget = widget
	_drag_start_pos = pointer
	_last_drag_x = _drag_start_pos.x
	_drag_moved = false
	_sticky_card_mode = false
	_aim_left_bottom = false
	widget.modulate = Color(1, 1, 1, 0.18)

	_drag_ghost = CardWidget.new()
	_drag_ghost.hover_lift = false
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.pivot_offset = Vector2(77, 111)
	var living := _living_enemies()
	var single_t: FighterView = living[0] if living.size() == 1 else null
	_drag_ghost.setup(_dragging_card, _calc_card_damage(_dragging_card, single_t), _calc_card_block(_dragging_card), true)
	_drag_ghost.set_selected(true)
	_drag_ghost.scale = Vector2(1.08, 1.08)
	_drag_ghost.position = widget.get_global_rect().position - _drag_layer.global_position
	_drag_layer.add_child(_drag_ghost)

	if _dragging_card.get("target") == "enemy":
		_set_enemies_targetable(true)
	# Silent card select (no click SFX on grabbing a card)
	_hint_label.text = "Drag upward to play %s (or release below to cancel)" % GameData.get_card_display_name(_dragging_card)

func _finish_card_drag(mpos: Vector2) -> void:
	if _dragging_card.is_empty():
		return
	var card := _dragging_card
	var src_widget := _drag_source_widget
	var moved := _drag_moved or mpos.distance_to(_drag_start_pos) > 12.0
	var vp := get_viewport_rect().size
	var in_play_zone := mpos.y < vp.y * 0.66
	var tgt_enemy := _enemy_at(mpos)

	if card.get("target") == "enemy":
		if moved:
			_clear_drag_visuals()
			if tgt_enemy != null and not tgt_enemy.dead:
				_cancel_targeting()
				_play_card(card, tgt_enemy)
			else:
				_cancel_targeting()
				_refresh_all_ui()
		else:
			# Quick click without dragging -> enter click-to-aim arrow mode!
			_clear_drag_visuals()
			if src_widget != null and is_instance_valid(src_widget):
				selected_card_widget = src_widget
				_aim_left_bottom = false
				_set_enemies_targetable(true)
				var card_rect := src_widget.get_global_rect()
				var origin := Vector2(card_rect.position.x + card_rect.size.x * 0.5, card_rect.position.y + 18.0)
				_targeting_arrow.start_aiming(origin)
				_refresh_all_ui()
	else:
		if moved:
			_clear_drag_visuals()
			if in_play_zone:
				_cancel_targeting()
				_play_card(card, null)
			else:
				_cancel_targeting()
				_refresh_all_ui()
		else:
			# Quick click & release on non-targeted card -> attach card to pointer!
			# Move into the play field and click once to drop & play, or return to bottom to cancel.
			_sticky_card_mode = true
			_aim_left_bottom = false
			_hint_label.text = "Click in the field to play %s (or move cursor to bottom / Right-Click to cancel)" % GameData.get_card_display_name(card)
			_cancel_aim_btn.visible = true

func _clear_drag_visuals() -> void:
	_dragging_card = {}
	_sticky_card_mode = false
	_aim_left_bottom = false
	if _drag_source_widget != null and is_instance_valid(_drag_source_widget):
		_drag_source_widget.modulate = Color.WHITE
	_drag_source_widget = null
	if _drag_ghost != null and is_instance_valid(_drag_ghost):
		_drag_ghost.queue_free()
	_drag_ghost = null
	if _play_zone_banner:
		_play_zone_banner.visible = false
	_drag_moved = false

func _on_enemy_clicked(enemy: FighterView) -> void:
	if not is_player_turn or combat_over or enemy.dead:
		return
	if pending_potion_idx >= 0:
		var pidx := pending_potion_idx
		_cancel_targeting()
		_execute_potion(pidx, enemy)
		_refresh_all_ui()
		return
	if selected_card_widget != null:
		var card: Dictionary = selected_card_widget.card_data
		_cancel_targeting()
		_play_card(card, enemy)

func try_use_potion(potion_idx: int, from_global_pos: Vector2 = Vector2.ZERO) -> void:
	if not is_player_turn or combat_over:
		return
	if potion_idx < 0 or potion_idx >= RunState.potions.size():
		return
	var pdata: Dictionary = GameData.POTIONS[RunState.potions[potion_idx]]
	_cancel_targeting()
	if pdata["target"] == "enemy":
		pending_potion_idx = potion_idx
		_set_enemies_targetable(true)
		var origin := from_global_pos if from_global_pos != Vector2.ZERO else Vector2(420, 48)
		_targeting_arrow.start_aiming(origin)
		_refresh_all_ui()
	else:
		_execute_potion(potion_idx, null)

func _cancel_targeting() -> void:
	_clear_drag_visuals()
	selected_card_widget = null
	pending_potion_idx = -1
	_hovered_enemy = null
	if _targeting_arrow:
		_targeting_arrow.stop_aiming()
	_set_enemies_targetable(false)

func _process(delta: float) -> void:
	if not visible or input_blocked:
		return
	var mpos := _pointer_position
	var vp := get_viewport_rect().size

	# Handle active card dragging OR click-attached sticky card
	if not _dragging_card.is_empty() and _drag_ghost != null:
		if mpos.y < vp.y - 120.0:
			_aim_left_bottom = true
		# Auto-cancel if user moves a click-attached card back down close to bottom edge
		if _sticky_card_mode and _aim_left_bottom and mpos.y > vp.y - 54.0:
			AudioManager.play("click")
			_cancel_targeting()
			_refresh_all_ui()
			return

		var in_play_zone := mpos.y < vp.y * 0.66
		var is_enemy_card: bool = (_dragging_card.get("target") == "enemy")

		if is_enemy_card and in_play_zone:
			# Dock card at bottom-center and aim with curved StS arrow!
			var dock_pos := Vector2(vp.x * 0.5 - 77.0, vp.y - 238.0)
			_drag_ghost.position = _drag_ghost.position.lerp(dock_pos, minf(1.0, delta * 18.0))
			_drag_ghost.rotation = lerpf(_drag_ghost.rotation, 0.0, minf(1.0, delta * 18.0))
			var arrow_origin := Vector2(vp.x * 0.5, vp.y - 220.0)
			if not _targeting_arrow.active:
				_targeting_arrow.start_aiming(arrow_origin)
			_play_zone_banner.visible = false
		else:
			if is_enemy_card and _targeting_arrow.active:
				_targeting_arrow.stop_aiming()
				_hovered_enemy = null
				for e in enemies:
					if not e.dead:
						e.set_aim_highlighted(false)
			# Smoothly follow cursor with subtle tilt based on horizontal movement
			var desired := mpos - _drag_layer.global_position - Vector2(77.0, 111.0)
			_drag_ghost.position = _drag_ghost.position.lerp(desired, minf(1.0, delta * 24.0))
			var vx := mpos.x - _last_drag_x
			_last_drag_x = mpos.x
			var target_rot := clampf(vx * 0.008, -0.22, 0.22)
			_drag_ghost.rotation = lerpf(_drag_ghost.rotation, target_rot, minf(1.0, delta * 14.0))

			if not is_enemy_card:
				_play_zone_banner.visible = true
				_play_zone_banner.position = Vector2(vp.x * 0.5 - _play_zone_banner.size.x * 0.5, vp.y * 0.55)
				_play_zone_banner.modulate = Color(1.0, 1.0, 1.0, 0.98) if in_play_zone else Color(0.75, 0.75, 0.75, 0.45)
				_drag_ghost.scale = Vector2(1.14, 1.14) if in_play_zone else Vector2(1.05, 1.05)

	if _targeting_arrow == null or not _targeting_arrow.active:
		return
	# Auto-cancel click-to-aim arrow when returning pointer close to bottom edge of screen
	if _dragging_card.is_empty():
		if mpos.y < vp.y - 120.0:
			_aim_left_bottom = true
		elif _aim_left_bottom and mpos.y > vp.y - 54.0:
			AudioManager.play("click")
			_cancel_targeting()
			_refresh_all_ui()
			return
	var found := _enemy_at(mpos)
	if found != _hovered_enemy:
		_hovered_enemy = found
		for e in enemies:
			if not e.dead:
				e.set_aim_highlighted(e == _hovered_enemy)
	var preview := ""
	if _hovered_enemy != null:
		var active_card: Dictionary = _dragging_card if not _dragging_card.is_empty() else (selected_card_widget.card_data if selected_card_widget != null else {})
		if not active_card.is_empty():
			if active_card.has("damage"):
				var d := _calc_hit_damage(active_card, _hovered_enemy)
				var hits := int(active_card.get("hits", 1))
				preview = "%d" % d if hits == 1 else "%dx%d" % [d, hits]
			else:
				preview = GameData.get_card_display_name(active_card)
		elif pending_potion_idx >= 0 and pending_potion_idx < RunState.potions.size():
			preview = GameData.POTIONS[RunState.potions[pending_potion_idx]]["name"]
	_targeting_arrow.update_aim(mpos, _hovered_enemy != null, preview)

func _execute_potion(potion_idx: int, target: FighterView) -> void:
	if potion_idx < 0 or potion_idx >= RunState.potions.size():
		return
	var pid: String = RunState.potions[potion_idx]
	RunState.remove_potion_at(potion_idx)
	AudioManager.play("potion")
	match pid:
		"fire_potion":
			if target:
				target.receive_damage(20)
				AudioManager.play("heavy_hit")
		"block_potion":
			player_view.gain_block(12)
			AudioManager.play("block")
		"strength_potion":
			player_view.add_status("strength", 2)
		"dexterity_potion":
			player_view.add_status("dexterity", 2)
		"poison_potion":
			if target:
				target.add_status("poison", 6)
				AudioManager.play("poison")
		"bleed_potion":
			if target:
				target.add_status("bleed", 6)
		"energy_potion":
			energy += 2
			_animate_energy_change(2)
		"swift_potion":
			_draw_cards(3)
		"healing_brew":
			player_view.heal_hp(15)
			RunState.hp = player_view.hp
			RunState.state_changed.emit()
			AudioManager.play("heal")
		"fear_potion":
			if target:
				target.add_status("vulnerable", 3)
				target.add_status("weak", 3)
				AudioManager.play("debuff")
	_check_combat_end()
	if not combat_over:
		_refresh_all_ui()

func _play_card(card: Dictionary, target: FighterView) -> void:
	var cost: int = int(card.get("cost", 0))
	var hand_index := hand.find_custom(func(entry): return is_same(entry, card))
	if cost > energy or hand_index < 0:
		return
	energy -= cost
	if cost > 0:
		_animate_energy_change(-cost)
	RunState.stats_cards_played += 1
	cards_played_this_turn += 1
	hand.remove_at(hand_index)
	AudioManager.play("card_play")

	if RunState.has_relic("storm_plume"):
		RunState.set_relic_counter("storm_plume", cards_played_this_turn % 3)
		if cards_played_this_turn % 3 == 0:
			RunState.trigger_relic("storm_plume")
			for e in _living_enemies():
				e.receive_damage(4)
				CombatVFX.spawn_on(self, e.get_impact_center(), "dagger", Color(0.36, 0.84, 1.0))

	var is_attack: bool = (card.get("type") == "attack")
	if is_attack:
		attacks_played_this_turn += 1
		player_view.play_attack_lunge(1.0)
		if RunState.has_relic("bone_talisman"):
			RunState.set_relic_counter("bone_talisman", attacks_played_this_turn % 3)
			if attacks_played_this_turn % 3 == 0:
				player_view.gain_block(6)
				RunState.trigger_relic("bone_talisman")
		if RunState.has_relic("lunar_fang"):
			RunState.set_relic_counter("lunar_fang", attacks_played_this_turn % 2)
			if attacks_played_this_turn % 2 == 0:
				player_view.gain_block(4)
				RunState.trigger_relic("lunar_fang")

	# Block
	if card.has("block"):
		var blk := _calc_card_block(card)
		player_view.gain_block(blk)
		AudioManager.play("block")

	# Heal
	if card.has("heal"):
		player_view.heal_hp(int(card["heal"]))
		RunState.hp = player_view.hp
		RunState.state_changed.emit()
		AudioManager.play("heal")

	# Climb (Chimpanzee canopy dodge!)
	if card.has("climb"):
		player_view.add_climb(int(card["climb"]))
		CombatVFX.spawn_on(self, player_view.get_impact_center(), "roar", Color(0.32, 0.96, 0.62))
		AudioManager.play("buff")

	# Damage
	if card.has("damage"):
		var hits: int = int(card.get("hits", 1))
		var targets: Array = _living_enemies() if card.get("target") == "all_enemies" else ([target] if target != null else [])
		for _h in range(hits):
			for t in targets:
				if t.dead:
					continue
				var dmg := _calc_hit_damage(card, t)
				if card.get("special") == "soar_burst":
					var cur_soar := player_view.get_status("soar")
					if cur_soar > 0:
						dmg += cur_soar * 4
				var dealt: int = int(t.receive_damage(dmg))
				RunState.stats_damage_dealt += dealt
				var fx_kind := "dagger" if RunState.hero_id in ["chimp", "eagle"] else "claw"
				var fx_col := Color(0.74, 0.58, 1.0) if RunState.hero_id == "wolf" else (Color(0.22, 0.78, 0.94) if RunState.hero_id == "shark" else (Color(0.36, 0.84, 1.0) if RunState.hero_id == "eagle" else (Color(0.32, 0.96, 0.58) if RunState.hero_id == "chimp" else Color(1.0, 0.52, 0.16))))
				CombatVFX.spawn_on(self, t.get_impact_center(), fx_kind, fx_col)
				if dmg >= 12:
					_shake_arena(7.0)
				AudioManager.play("slash" if dmg < 14 else "heavy_hit")
				# Enemy Thorns retaliation
				if not t.dead and t.get_status("thorns") > 0:
					_receive_party_damage(t.get_status("thorns"))

	# Special effects
	if card.get("special") == "soar_burst" and player_view.get_status("soar") > 0:
		player_view.add_status("soar", -player_view.get_status("soar"))
	if card.get("special") == "energy_if_soar" and player_view.get_status("soar") > 0:
		energy += 1
		_animate_energy_change(1)
	if card.get("special") == "energy_if_submerged" and player_view.get_status("submerge") > 0:
		energy += 1
		_animate_energy_change(1)
	if card.get("special") == "energy_if_pack" and player_view.get_status("pack") > 0:
		energy += 1
		_animate_energy_change(1)
	if card.get("special") == "double_pack" and player_view.get_status("pack") > 0:
		player_view.add_status("pack", player_view.get_status("pack"))
	if card.get("special") == "trigger_pack":
		_trigger_pack_attacks(int(card.get("special_val", 1)))
	if card.get("special") == "multiply_poison" and target != null and not target.dead:
		var mult: int = int(card.get("special_val", 2))
		var cur_p: int = target.get_status("poison")
		if cur_p > 0:
			target.add_status("poison", cur_p * (mult - 1))
			AudioManager.play("poison")

	# Debuffs to enemy/all
	if card.has("debuffs"):
		var targets: Array = _living_enemies() if card.get("target") == "all_enemies" else ([target] if target != null else [])
		for t in targets:
			if t.dead:
				continue
			for dk in card["debuffs"].keys():
				t.add_status(dk, int(card["debuffs"][dk]))
			if card["debuffs"].has("poison"):
				CombatVFX.spawn_on(self, t.get_impact_center(), "poison", Color(0.32, 0.95, 0.36))
			elif card["debuffs"].has("bleed"):
				CombatVFX.spawn_on(self, t.get_impact_center(), "bleed", Color(0.92, 0.16, 0.22))
				if RunState.has_relic("serrated_tooth"):
					player_view.gain_block(2)
					RunState.trigger_relic("serrated_tooth")
			else:
				CombatVFX.spawn_on(self, t.get_impact_center(), "roar", Color(0.78, 0.45, 0.96))
		AudioManager.play("poison" if card["debuffs"].has("poison") else "debuff")

	# Buffs to self
	if card.has("buffs"):
		player_view.play_roar_anim()
		CombatVFX.spawn_on(self, player_view.get_impact_center(), "roar", UITheme.COL_GOLD)
		for bk in card["buffs"].keys():
			player_view.add_status(bk, int(card["buffs"][bk]))
		AudioManager.play("buff")

	# Self debuffs
	if card.has("self_debuffs"):
		for sk in card["self_debuffs"].keys():
			player_view.add_status(sk, int(card["self_debuffs"][sk]))

	# Energy / Draw / Add cards
	if card.has("gain_energy"):
		var ge := int(card["gain_energy"])
		energy += ge
		_animate_energy_change(ge)
	if card.has("draw"):
		_draw_cards(int(card["draw"]))
	if card.has("add_cards"):
		for cid in card["add_cards"]:
			Compendium.mark_card(cid)
			if hand.size() < 10:
				hand.append(GameData.make_card_instance(cid, false))

	# Thousand Cuts power
	if player_view.get_status("thousand_cuts") > 0:
		var cut_dmg := player_view.get_status("thousand_cuts")
		for e in _living_enemies():
			e.receive_damage(cut_dmg)

	# Capture screen origin before removing card so discard/exhaust/power flights start right where it was played
	var play_origin := get_viewport_rect().size * Vector2(0.5, 0.56)
	if _drag_ghost != null and is_instance_valid(_drag_ghost):
		play_origin = _drag_ghost.global_position + Vector2(77, 111)
	elif selected_card_widget != null and is_instance_valid(selected_card_widget):
		play_origin = selected_card_widget.global_position + Vector2(77, 111)
	elif _drag_source_widget != null and is_instance_valid(_drag_source_widget):
		play_origin = _drag_source_widget.global_position + Vector2(77, 111)

	# Destination pile + flight animation
	if card.get("type") == "power":
		_animate_card_power(card, play_origin)
	elif card.get("exhaust", false):
		exhaust_pile.append(card)
		_animate_card_exhaust(card, play_origin)
	else:
		discard_pile.append(card)
		_animate_card_discard(card, play_origin)

	_check_combat_end()
	if not combat_over:
		_refresh_all_ui()

func _on_end_turn_pressed() -> void:
	if not is_player_turn or combat_over:
		return
	is_player_turn = false
	selected_card_widget = null
	pending_potion_idx = -1
	if _targeting_arrow:
		_targeting_arrow.stop_aiming()
	if _keyword_tooltip:
		_keyword_tooltip.hide_tooltip()
	_set_enemies_targetable(false)
	AudioManager.play("click")

	# End-of-turn hand effects (Burn, Ethereal) & animated discard/exhaust of remaining hand
	for i in range(hand.size()):
		var card: Dictionary = hand[i]
		var origin := get_viewport_rect().size * Vector2(0.5, 0.78)
		if i < _hand_widgets.size() and is_instance_valid(_hand_widgets[i]):
			var w := _hand_widgets[i]
			origin = w.global_position + w.size * 0.5
		if card.has("end_turn_damage"):
			_receive_party_damage(int(card["end_turn_damage"]))
		if card.get("ethereal", false):
			exhaust_pile.append(card)
			_animate_card_exhaust(card, origin, float(i) * 0.05)
		else:
			discard_pile.append(card)
			_animate_card_discard(card, origin, float(i) * 0.045)
	hand.clear()

	# Player end-of-turn Pack strikes, Metallicize & Bleed
	if player_view.get_status("pack") > 0:
		_trigger_pack_attacks(1)
	if player_view.get_status("metallicize") > 0:
		player_view.gain_block(player_view.get_status("metallicize"))
	if player_view.get_status("bleed") > 0:
		_receive_party_damage(player_view.get_status("bleed"), true)
		player_view.add_status("bleed", -1)
	if player_view.get_status("soar") > 0:
		player_view.add_status("soar", -1)

	player_view.decay_debuffs(["weak", "frail"])
	_refresh_all_ui()
	_check_combat_end()
	if not combat_over:
		_run_enemy_turns()

func _trigger_pack_attacks(times: int = 1) -> void:
	var stacks := player_view.get_status("pack")
	if stacks <= 0:
		return
	for _t in range(times):
		for _s in range(stacks):
			var alive := _living_enemies()
			if alive.is_empty():
				return
			var tgt: FighterView = alive[RunState.rng.randi() % alive.size()]
			var dealt: int = int(tgt.receive_damage(3))
			RunState.stats_damage_dealt += dealt
			CombatVFX.spawn_on(self, tgt.get_impact_center(), "claw", Color(0.76, 0.60, 1.0))
	AudioManager.play("slash")
	_check_combat_end()

func _receive_party_damage(amount: int, pierce_block: bool = false) -> FighterView:
	if RunState.cub_hp > 0 and is_instance_valid(_cub_view):
		_cub_view.receive_damage(amount, true)
		RunState.cub_hp = _cub_view.hp
		RunState.state_changed.emit()
		return _cub_view
	player_view.receive_damage(amount, pierce_block)
	RunState.hp = player_view.hp
	RunState.state_changed.emit()
	return player_view

func _run_enemy_turns() -> void:
	var generation := _combat_generation
	var vulnerable_at_start := player_view.get_status("vulnerable") > 0
	_show_turn_banner("ENEMY TURN")
	await get_tree().create_timer(0.35).timeout
	if generation != _combat_generation:
		return
	for e in enemies:
		if combat_over or e.dead:
			continue
		# Poison ticks at start of enemy turn
		if e.get_status("poison") > 0:
			var p_dmg := e.get_status("poison")
			e.receive_damage(p_dmg, true)
			AudioManager.play("poison")
			e.add_status("poison", -1)
			_check_combat_end()
			if combat_over or e.dead:
				await get_tree().create_timer(0.22).timeout
				if generation != _combat_generation:
					return
				continue
		if e.get_status("ritual") > 0:
			e.add_status("strength", e.get_status("ritual"))

		e.block = 0
		var intent: Dictionary = e.current_intent
		var mtype: String = str(intent.get("type", "attack"))

		if intent.has("block"):
			e.gain_block(int(intent["block"]))
			AudioManager.play("block")
		if intent.has("buffs"):
			e.play_roar_anim()
			CombatVFX.spawn_on(self, e.get_impact_center(), "roar", Color(0.96, 0.62, 0.22))
			for bk in intent["buffs"].keys():
				e.add_status(bk, int(intent["buffs"][bk]))
			AudioManager.play("buff")
		if intent.has("damage"):
			var hits: int = int(intent.get("hits", 1))
			for _h in range(hits):
				if combat_over:
					break
				e.play_attack_lunge(-1.0)
				# Check Chimpanzee Climb dodge chance when hero is targeted!
				if RunState.cub_hp == 0 and player_view.get_status("climb") > 0 and player_view.climb_dodge_pct > 0 and RunState.rng.randf() * 100.0 < float(player_view.climb_dodge_pct):
					player_view.spawn_floating_text("DODGED! (Climb)", Color(0.36, 0.98, 0.66))
					player_view.play_roar_anim()
					AudioManager.play("card_play")
					if hits > 1:
						await get_tree().create_timer(0.18).timeout
						if generation != _combat_generation:
							return
					continue
				var hero_vulnerable := RunState.cub_hp == 0 and player_view.get_status("vulnerable") > 0
				var dmg := e.calc_intent_damage(hero_vulnerable)
				if RunState.cub_hp == 0 and player_view.get_status("submerge") > 0:
					dmg = maxi(1, int(floor(float(dmg) * 0.5)))
					player_view.spawn_floating_text("Submerged! -50%", Color(0.26, 0.84, 0.98))
				var defender := _receive_party_damage(dmg)
				CombatVFX.spawn_on(self, defender.get_impact_center(), "claw", Color(0.98, 0.28, 0.22))
				if dmg >= 10:
					_shake_arena(6.5)
				AudioManager.play("heavy_hit" if dmg >= 12 else "slash")
				if defender == player_view and player_view.get_status("thorns") > 0 and not e.dead:
					e.receive_damage(player_view.get_status("thorns"))
				_check_combat_end()
				if hits > 1:
					await get_tree().create_timer(0.18).timeout
					if generation != _combat_generation:
						return
		if intent.has("debuffs") and not combat_over:
			for dk in intent["debuffs"].keys():
				player_view.add_status(dk, int(intent["debuffs"][dk]))
			AudioManager.play("debuff")
		if mtype == "attack_status" and intent.has("status_card") and not combat_over:
			Compendium.mark_card(intent["status_card"])
			discard_pile.append(GameData.make_card_instance(intent["status_card"], false))
			player_view.spawn_floating_text("+%s!" % GameData.CARDS[intent["status_card"]]["name"], Color(0.95, 0.45, 0.35))

		# Enemy end-of-turn Metallicize & Bleed
		if not e.dead and e.get_status("metallicize") > 0:
			e.gain_block(e.get_status("metallicize"))
		if not e.dead and e.get_status("bleed") > 0:
			var eb := e.get_status("bleed")
			e.receive_damage(eb, true)
			e.add_status("bleed", -1)
			_check_combat_end()
		if not e.dead:
			e.decay_debuffs()
			e.pick_next_intent()
		await get_tree().create_timer(0.32).timeout
		if generation != _combat_generation:
			return

	if not combat_over:
		if vulnerable_at_start:
			player_view.decay_debuffs(["vulnerable"])
		player_view.decay_debuffs(["climb", "submerge"])
		_start_player_turn()

func _check_combat_end() -> void:
	if combat_over:
		return
	var generation := _combat_generation
	if player_view.dead or player_view.hp <= 0:
		combat_over = true
		RunState.hp = 0
		RunState.state_changed.emit()
		AudioManager.play("defeat")
		_show_turn_banner("DEFEATED")
		await get_tree().create_timer(1.1).timeout
		if generation == _combat_generation:
			combat_lost.emit()
		return
	if _living_enemies().is_empty():
		combat_over = true
		# Post-combat relics
		if RunState.has_relic("savage_fang"):
			player_view.heal_hp(6)
			RunState.trigger_relic("savage_fang")
		if RunState.has_relic("crimson_vial"):
			player_view.heal_hp(3)
			RunState.trigger_relic("crimson_vial")
		if RunState.has_relic("hunters_compass"):
			RunState.add_gold(15)
			RunState.trigger_relic("hunters_compass")
		RunState.hp = player_view.hp
		RunState.state_changed.emit()
		AudioManager.play("victory")
		_show_turn_banner("VICTORY!")
		await get_tree().create_timer(0.9).timeout
		if generation == _combat_generation:
			combat_won.emit(encounter_kind, RunState.recruit_cub(_cub_reward_hp))

func _enemy_at(pointer: Vector2) -> FighterView:
	for enemy in enemies:
		if not enemy.dead and enemy.get_global_rect().has_point(pointer):
			return enemy
	return null

func _living_enemies() -> Array[FighterView]:
	var res: Array[FighterView] = []
	for e in enemies:
		if not e.dead:
			res.append(e)
	return res

func _set_enemies_targetable(on: bool) -> void:
	for e in enemies:
		e.set_targetable(on)

func _pulse_control(ctrl: Control, peak: float = 1.22) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := create_tween()
	tw.tween_property(ctrl, "scale", Vector2(peak, peak), 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _spawn_anim_card(card: Dictionary, start_global: Vector2) -> CardWidget:
	var g := CardWidget.new()
	g.hover_lift = false
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.pivot_offset = Vector2(77, 111)
	g.setup(card, -1, -1, true)
	g.position = start_global - _drag_layer.global_position - Vector2(77, 111)
	_drag_layer.add_child(g)
	return g

func _animate_card_draw(cards_drawn: Array) -> void:
	if _drag_layer == null or _draw_btn == null:
		return
	_pulse_control(_draw_btn, 1.18)
	var vp := get_viewport_rect().size
	var start_pos := _draw_btn.global_position + _draw_btn.size * 0.5
	var n := cards_drawn.size()
	for i in range(n):
		var g := _spawn_anim_card(cards_drawn[i], start_pos)
		g.scale = Vector2(0.24, 0.24)
		g.rotation = -0.38
		g.modulate.a = 0.0
		var target_x := vp.x * 0.5 + (float(i) - float(n - 1) * 0.5) * 95.0
		var dest := Vector2(target_x, vp.y - 120.0) - _drag_layer.global_position - Vector2(77, 111)
		var delay := float(i) * 0.055
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(func():
			if i > 0:
				AudioManager.play("card_draw", 0.09)
		)
		var move_tw := tw.parallel()
		move_tw.tween_property(g, "position", dest, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		move_tw.tween_property(g, "scale", Vector2(0.95, 0.95), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		move_tw.tween_property(g, "rotation", 0.0, 0.24).set_ease(Tween.EASE_OUT)
		move_tw.tween_property(g, "modulate:a", 0.92, 0.08)
		tw.tween_property(g, "modulate:a", 0.0, 0.10)
		tw.tween_callback(g.queue_free)

func _animate_card_discard(card: Dictionary, from_global: Vector2, delay: float = 0.0) -> void:
	if _drag_layer == null or _discard_btn == null:
		return
	var g := _spawn_anim_card(card, from_global)
	g.scale = Vector2(0.86, 0.86)
	var dest := (_discard_btn.global_position + _discard_btn.size * 0.5) - _drag_layer.global_position - Vector2(77, 111)
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func(): AudioManager.play("card_discard", 0.08))
	var fly := tw.parallel()
	fly.tween_property(g, "position", dest, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fly.tween_property(g, "scale", Vector2(0.18, 0.18), 0.24).set_ease(Tween.EASE_IN)
	fly.tween_property(g, "rotation", 0.55, 0.24)
	fly.tween_property(g, "modulate:a", 0.15, 0.24)
	tw.tween_callback(func():
		_pulse_control(_discard_btn, 1.18)
		g.queue_free()
	)

func _animate_card_exhaust(card: Dictionary, from_global: Vector2, delay: float = 0.0) -> void:
	if _drag_layer == null:
		return
	var g := _spawn_anim_card(card, from_global)
	g.scale = Vector2(0.92, 0.92)
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func():
		AudioManager.play("card_exhaust", 0.06)
		CombatVFX.spawn_on(self, from_global, "roar", Color(0.98, 0.36, 0.18))
	)
	var burn := tw.parallel()
	burn.tween_property(g, "position:y", g.position.y - 68.0, 0.38).set_ease(Tween.EASE_OUT)
	burn.tween_property(g, "scale", Vector2(0.45, 0.45), 0.38).set_ease(Tween.EASE_IN)
	burn.tween_property(g, "rotation", randf_range(-0.28, 0.28), 0.38)
	burn.tween_property(g, "modulate", Color(1.8, 0.45, 0.18, 0.0), 0.38)
	tw.tween_callback(func():
		_pulse_control(_exhaust_label, 1.35)
		g.queue_free()
	)

func _animate_card_power(card: Dictionary, from_global: Vector2) -> void:
	if _drag_layer == null or player_view == null:
		return
	var g := _spawn_anim_card(card, from_global)
	var dest := player_view.get_impact_center() - _drag_layer.global_position - Vector2(77, 111)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(g, "position", dest, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(g, "scale", Vector2(0.35, 0.35), 0.34)
	tw.tween_property(g, "modulate", Color(1.6, 1.35, 0.65, 0.0), 0.34)
	tw.chain().tween_callback(g.queue_free)

func _shake_arena(intensity: float = 6.0) -> void:
	if _arena_row == null:
		return
	var orig := _arena_row.position
	var tw := create_tween()
	tw.tween_property(_arena_row, "position", orig + Vector2(intensity, -intensity * 0.5), 0.04)
	tw.tween_property(_arena_row, "position", orig + Vector2(-intensity, intensity * 0.4), 0.04)
	tw.tween_property(_arena_row, "position", orig + Vector2(intensity * 0.5, 0.0), 0.04)
	tw.tween_property(_arena_row, "position", orig, 0.04)

func _animate_energy_change(delta_energy: int) -> void:
	if _energy_orb == null or delta_energy == 0:
		return
	var tw := create_tween().set_parallel(true)
	if delta_energy > 0:
		_energy_orb.scale = Vector2(1.28, 1.28)
		_energy_orb.modulate = Color(1.45, 1.35, 0.85)
		tw.tween_property(_energy_orb, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_energy_orb, "modulate", Color.WHITE, 0.28)
	else:
		_energy_orb.scale = Vector2(0.82, 0.82)
		_energy_orb.modulate = Color(1.3, 0.75, 0.55)
		tw.tween_property(_energy_orb, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_energy_orb, "modulate", Color.WHITE, 0.22)

	var pop := Label.new()
	pop.text = ("+%d" % delta_energy) if delta_energy > 0 else ("%d" % delta_energy)
	pop.add_theme_font_size_override("font_size", 18)
	pop.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35) if delta_energy > 0 else Color(1.0, 0.55, 0.35))
	pop.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02))
	pop.add_theme_constant_override("outline_size", 3)
	pop.z_index = 95
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.position = _energy_orb.global_position - global_position + Vector2(22, -14)
	add_child(pop)
	var ptw := create_tween().set_parallel(true)
	ptw.tween_property(pop, "position:y", pop.position.y - 36.0, 0.65).set_ease(Tween.EASE_OUT)
	ptw.tween_property(pop, "modulate:a", 0.0, 0.65).set_delay(0.18)
	ptw.chain().tween_callback(pop.queue_free)

func _show_turn_banner(txt: String) -> void:
	_banner_label.text = txt
	_banner_label.visible = true
	_banner_label.modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.tween_interval(0.55)
	tw.tween_property(_banner_label, "modulate:a", 0.0, 0.30)
	tw.tween_callback(func(): _banner_label.visible = false)

func _input(event: InputEvent) -> void:
	if not visible or input_blocked:
		return
	if event is InputEventMouse:
		_pointer_position = get_canvas_transform().affine_inverse() * event.position
		if event is InputEventMouseMotion and not _dragging_card.is_empty():
			_drag_moved = _drag_moved or _pointer_position.distance_to(_drag_start_pos) > 12.0
	# Keyboard shortcuts during player turn (1-9 select card, E/Space End Turn, A Draw, S Discard)
	if event is InputEventKey and event.pressed and not event.echo and is_player_turn and not combat_over:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var idx: int = int(event.keycode - KEY_1)
			if idx < _hand_widgets.size() and is_instance_valid(_hand_widgets[idx]):
				var w := _hand_widgets[idx]
				if w.playable:
					_select_card_by_hotkey(w)
					get_viewport().set_input_as_handled()
					return
		elif event.keycode == KEY_E or event.keycode == KEY_SPACE:
			if _dragging_card.is_empty() and (_targeting_arrow == null or not _targeting_arrow.active):
				_on_end_turn_pressed()
				get_viewport().set_input_as_handled()
				return
		elif event.keycode == KEY_A:
			request_pile_view.emit("Draw Pile", draw_pile)
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_S:
			request_pile_view.emit("Discard Pile", discard_pile)
			get_viewport().set_input_as_handled()
			return

	# Handle active drag release OR second-click drop in sticky card mode
	if not _dragging_card.is_empty():
		if _sticky_card_mode:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var vp := get_viewport_rect().size
				var card := _dragging_card
				if _pointer_position.y < vp.y * 0.66:
					_cancel_targeting()
					_play_card(card, null)
				else:
					AudioManager.play("click")
					_cancel_targeting()
					_refresh_all_ui()
				get_viewport().set_input_as_handled()
				return
			elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
				AudioManager.play("click")
				_cancel_targeting()
				_refresh_all_ui()
				get_viewport().set_input_as_handled()
				return
		else:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				_finish_card_drag(_pointer_position)
				get_viewport().set_input_as_handled()
				return
			elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
				AudioManager.play("click")
				_cancel_targeting()
				_refresh_all_ui()
				get_viewport().set_input_as_handled()
				return

	if _targeting_arrow == null or not _targeting_arrow.active:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		AudioManager.play("click")
		_cancel_targeting()
		_refresh_all_ui()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			AudioManager.play("click")
			_cancel_targeting()
			_refresh_all_ui()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var mpos := _pointer_position
			var enemy := _enemy_at(mpos)
			if enemy != null:
				_on_enemy_clicked(enemy)
				get_viewport().set_input_as_handled()
				return
			if _cancel_aim_btn.visible and _cancel_aim_btn.get_global_rect().has_point(mpos):
				return
			for c in _hand_widgets:
				if is_instance_valid(c) and c.get_global_rect().has_point(mpos):
					return
			_cancel_targeting()
			_refresh_all_ui()
			get_viewport().set_input_as_handled()

func _select_card_by_hotkey(widget: CardWidget) -> void:
	_keyword_tooltip.hide_tooltip()
	_cancel_targeting()
	var card := widget.card_data
	if card.get("target") == "enemy":
		selected_card_widget = widget
		_aim_left_bottom = false
		_set_enemies_targetable(true)
		var r := widget.get_global_rect()
		_targeting_arrow.start_aiming(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 18.0))
		_refresh_all_ui()
	else:
		_dragging_card = card
		_drag_source_widget = widget
		_sticky_card_mode = true
		_aim_left_bottom = false
		widget.modulate = Color(1, 1, 1, 0.18)
		_drag_ghost = _spawn_anim_card(card, widget.global_position + Vector2(77, 111))
		_drag_ghost.set_selected(true)
		_hint_label.text = "Click in the field to play %s (or Esc / Right-Click to cancel)" % GameData.get_card_display_name(card)
		_cancel_aim_btn.visible = true
