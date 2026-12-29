class_name CombatScreen
extends Control

const Flight = preload("res://scripts/combat/CardFlight.gd")
const TurnPresentation = preload("res://scripts/combat/TurnPresentation.gd")
const Flow = preload("res://scripts/combat/CardFlow.gd")
const ChoicePanel = preload("res://scripts/ui/CombatChoice.gd")
var _choice_panel
var _forecast := Label.new()
var _bite_label := Label.new()
var _transform_hint := Label.new()
const Rivercoil = preload("res://scripts/core/PythonCards.gd")
const Blessings = preload("res://scripts/combat/BlessingCombat.gd")

# On the host, the second hand uses its own run and the same enemy nodes.
var run_state := RunState
var leader: CombatScreen
var teammates: Array[CombatScreen] = []
var secondary := false
var network


signal combat_won(encounter_kind: String, recruited_cub: bool)
signal combat_lost
signal reward_text(text: String)
signal log_requested(entries: String)

var _entries := PackedStringArray()
var _energy_tween: Tween
var _arena_shake: Tween
var _arena_rest: Vector2
var _motes := CPUParticles2D.new()
var _lighting: Tween
signal request_pile_view(title: String, cards: Array)

var encounter_kind: String = "combat" # combat | elite | boss
var current_enemy_ids: Array = []
var player_view: FighterView
var formation := preload("res://scripts/combat/PartyFormation.gd").new()
var cursors := preload("res://scripts/combat/CombatPointers.gd").new()
var _cub_slot: CenterContainer
var _cub_view: FighterView
var _cub_reward_hp: int = 0
var enemies: Array[FighterView] = []

var energy: int = 3
var max_energy: int = 3
var turn_number: int = 0
var extra_turn := false
var attacks_played_this_turn: int = 0
var cards_played_this_turn: int = 0
var last_partner: String = ""
var _starter_triggers := {}
var _guardian_state := {}
const STALEMATE_ROUNDS := 10
var _partner_label := Label.new()
var _climb_counter_used: bool = false
var is_player_turn: bool = false
var turn_ready := false
var combat_over: bool = false
var victory_active := false
var _skip_victory := false
var input_blocked: bool = false:
	set(value):
		input_blocked = value
		if value and is_node_ready() and (_fusion.visible or not _dragging_card.is_empty()):
			_cancel_targeting()
var _combat_generation: int = 0
var _after_combo := Callable()
var _end_after_combo := false

var draw_pile: Array = []
var hand: Array = []
var discard_pile: Array = []
var exhaust_pile: Array = []

var selected_card_widget: CardWidget = null
var pending_potion_idx: int = -1

var _bg_rect: TextureRect
var _arena_row: HBoxContainer
var _enemy_box: HBoxContainer
var _bottom_dock: HBoxContainer
var _hand_arc: Control
var _guest_play_slot := -1
var _guest_play_origin := Vector2.ZERO
var _shuffle_flight: Tween
var _hand_widgets: Array[CardWidget] = []
var _hovered_hand_widget: CardWidget = null
var _newly_drawn_cards: Array = []
const TURN_RELICS := {"moon_paw":"pack", "geode_shell":"crystal"}
const ENERGY_ART := preload("res://assets/art/icons/ui/hero_energy.png")
const ENERGY_HEROES := ["tiger", "chimp", "eagle", "shark", "wolf", "anteater", "duo", "armadillo"]
var _energy_hero := ""
var _energy_art: TextureRect
var _energy_disc := Panel.new()
var _energy_orb: PanelContainer
var _energy_label: Label
var _ant_meter := preload("res://scripts/ui/AntBadge.gd").new()
const CombatButton := preload("res://scripts/ui/CombatButton.gd")
var _draw_btn: CombatButton
var _discard_btn: CombatButton
var _exhaust_label: Label
var _fuse_btn := Button.new()
var _fuse_menu := PopupMenu.new()
var _merge_tip := Label.new()
var _previewed_slot := -1
var _fusion_slot := -1
var _fusion := preload("res://scripts/ui/FusionOverlay.gd").new()
var _end_turn_btn: CombatButton
var _banner_label := TurnPresentation.new()
var _refill_burst: Node2D
var _cancel_aim_btn: Button
var _targeting_arrow: TargetingArrow
var _keyword_tooltip: KeywordTooltip
var _hovered_enemy: FighterView = null
var _pointer_position: Vector2

var _drag_layer: Control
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
	add_child(cursors)
	cursors.setup(self)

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
	add_child(_motes)
	_motes.amount = 24
	_motes.lifetime = 9
	_motes.preprocess = 8
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.gravity = Vector2.ZERO
	_motes.initial_velocity_min = 42
	_motes.initial_velocity_max = 88
	_motes.angular_velocity_min = -100
	_motes.angular_velocity_max = 100
	_motes.spread = 18
	resized.connect(_position_motes)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_vbox.offset_top = 94 # Leave room for two-tier top HUD + relic shelf
	main_vbox.offset_left = 18
	main_vbox.offset_right = -18
	main_vbox.offset_bottom = -10
	main_vbox.add_theme_constant_override("separation", 6)
	add_child(main_vbox)

	_cancel_aim_btn = Button.new()
	_cancel_aim_btn.text = "Cancel"
	_cancel_aim_btn.tooltip_text = "Cancel targeting with Esc or right-click"
	_cancel_aim_btn.visible = false
	_cancel_aim_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_button(_cancel_aim_btn, UITheme.COL_CRIMSON, Color(0.28, 0.10, 0.10, 0.94))
	_cancel_aim_btn.pressed.connect(func():
		AudioManager.play("click")
		_cancel_targeting()
		_refresh_all_ui()
	)

	# Arena: Player on left, Enemies on right
	_arena_row = HBoxContainer.new()
	_arena_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena_row.alignment = BoxContainer.ALIGNMENT_CENTER
	main_vbox.add_child(_arena_row)

	var allies := HBoxContainer.new()
	allies.add_theme_constant_override("separation", 12)
	_arena_row.add_child(allies)
	allies.add_child(formation)
	formation.setup(self)
	player_view = FighterView.new()
	player_view.has_ant_meter = true
	allies.add_child(player_view)
	_cub_slot = CenterContainer.new()
	_cub_slot.size_flags_vertical = Control.SIZE_SHRINK_END
	_cub_slot.custom_minimum_size.x = 174
	_cub_slot.hide()
	allies.add_child(_cub_slot)

	_enemy_box = HBoxContainer.new()
	_enemy_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemy_box.add_theme_constant_override("separation", 18)
	_arena_row.add_child(_enemy_box)

	# Bottom dock: Energy + Draw | Hand | Discard + End Turn
	var bottom := HBoxContainer.new()
	_bottom_dock = bottom
	var fit_hand := func():
		bottom.custom_minimum_size.y = clampf(size.y - 442, 278, 310)
	resized.connect(fit_hand)
	fit_hand.call()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	main_vbox.add_child(bottom)

	# Left controls
	var left_col := VBoxContainer.new()
	left_col.alignment = BoxContainer.ALIGNMENT_END
	left_col.custom_minimum_size = Vector2(140, 0)
	left_col.add_theme_constant_override("separation", 8)
	bottom.add_child(left_col)

	_energy_orb = PanelContainer.new()
	_energy_orb.custom_minimum_size = Vector2(84, 84)
	_energy_orb.pivot_offset = Vector2(42, 42)
	_energy_orb.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_energy_art = TextureRect.new()
	_energy_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_energy_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_energy_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_orb.add_child(_energy_art)
	# Keep the hero's outer frame around the same gold disc used on cards.
	_energy_disc.custom_minimum_size = Vector2(50, 50)
	_energy_disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_energy_disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_disc.add_theme_stylebox_override("panel", UITheme.resource_disc(50))
	_energy_orb.add_child(_energy_disc)
	var orb_center := CenterContainer.new()
	# Keep resources visible when a fast turn sends cards past the draw pile.
	orb_center.z_index = 86
	_ant_meter.z_index = 86
	orb_center.add_child(_energy_orb)
	var log_button := Button.new()
	log_button.text = "Battle log"
	log_button.add_theme_font_size_override("font_size", 13)
	UITheme.style_button(log_button, UITheme.COL_GOLD_DIM)
	log_button.pressed.connect(func():
		log_requested.emit("\n".join(_entries))
	)
	_partner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_partner_label.add_theme_font_size_override("font_size", 14)
	_partner_label.add_theme_constant_override("outline_size", 4)
	_partner_label.hide()
	left_col.add_child(_partner_label)
	_bite_label.hide()
	_bite_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bite_label.add_theme_font_size_override("font_size", 15)
	_bite_label.add_theme_color_override("font_color", Color("ffaf90"))
	_bite_label.add_theme_constant_override("outline_size", 4)
	_bite_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_bite_label.tooltip_text = "Base damage of all your Bites. Each Bite played adds 1 for this combat."
	left_col.add_child(_bite_label)
	_forecast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_forecast.add_theme_font_size_override("font_size", 13)
	_forecast.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_forecast.add_theme_constant_override("outline_size", 4)
	_forecast.hide()
	left_col.add_child(_forecast)
	_ant_meter.custom_minimum_size = Vector2(84, 72)
	_ant_meter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ant_meter.mouse_filter = Control.MOUSE_FILTER_STOP
	_ant_meter.tooltip_text = KeywordTooltip.KEYWORD_DEFS.Ants.desc
	_ant_meter.hide()
	left_col.add_child(_ant_meter)
	left_col.add_child(orb_center)

	_energy_label = Label.new()
	_energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_energy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_energy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_label.add_theme_color_override("font_color", Color.WHITE)
	_energy_label.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	_energy_label.add_theme_constant_override("outline_size", 4)
	_energy_orb.add_child(_energy_label)

	_draw_btn = CombatButton.new()
	_draw_btn.setup_pile(false)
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
	right_col.add_theme_constant_override("separation", 8)
	bottom.add_child(right_col)

	_end_turn_btn = CombatButton.new()
	_end_turn_btn.setup_turn()
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	right_col.add_child(_end_turn_btn)
	# Reuse the End Turn space so the prompt never covers enemy health.
	_transform_hint.hide()
	_transform_hint.custom_minimum_size = _end_turn_btn.custom_minimum_size
	_transform_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_transform_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_transform_hint.text = "Choose a card\nto turn into Bite"
	_transform_hint.add_theme_font_size_override("font_size", 15)
	_transform_hint.add_theme_color_override("font_color", Color("ffe7c5"))
	var hint_style := UITheme.make_panel_style(Color("28161afa"), Color("ff926e"), 13, 1)
	hint_style.set_content_margin_all(4)
	hint_style.border_color = Color("ff926e")
	_transform_hint.add_theme_stylebox_override("normal", hint_style)
	right_col.add_child(_transform_hint)
	_fuse_btn.hide()
	_fuse_btn.text = "Merge pair"
	_fuse_btn.pressed.connect(_choose_fusion)
	_fuse_btn.add_child(_fuse_menu)
	_fuse_menu.id_pressed.connect(_merge_from_menu)
	UITheme.style_button(_fuse_btn, UITheme.COL_GOLD)
	right_col.add_child(_fuse_btn)

	# Anchor both actions even when the targeting controls appear.
	var gap := CenterContainer.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.add_child(log_button)
	gap.add_child(_cancel_aim_btn)
	_cancel_aim_btn.visibility_changed.connect(func(): log_button.visible = not _cancel_aim_btn.visible)
	right_col.add_child(gap)

	_exhaust_label = Label.new()
	_exhaust_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exhaust_label.add_theme_font_size_override("font_size", 13)
	_exhaust_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	_exhaust_label.add_theme_constant_override("outline_size", 4)
	_exhaust_label.tooltip_text = "View exhausted cards"
	_exhaust_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_exhaust_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_exhaust_label.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			request_pile_view.emit("Exhaust Pile",exhaust_pile))
	right_col.add_child(_exhaust_label)

	_discard_btn = CombatButton.new()
	_discard_btn.setup_pile(true)
	_discard_btn.pressed.connect(func(): request_pile_view.emit("Discard Pile", discard_pile))
	right_col.add_child(_discard_btn)

	# Center floating Turn Banner
	add_child(_banner_label)

	_targeting_arrow = TargetingArrow.new()
	add_child(_targeting_arrow)

	_drag_layer = Control.new()
	_drag_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drag_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_layer.z_index = 85
	add_child(_drag_layer)

	_keyword_tooltip = KeywordTooltip.new()
	add_child(_keyword_tooltip)
	add_child(_fusion)
	_merge_tip.mouse_filter = MOUSE_FILTER_IGNORE
	_merge_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_merge_tip.add_theme_stylebox_override("normal", UITheme.make_panel_style(Color("211716f7"), UITheme.COL_GOLD, 8))
	_merge_tip.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_fusion.add_child(_merge_tip)
	visibility_changed.connect(func():
		if not is_visible_in_tree() and (_fusion.visible or not _dragging_card.is_empty()):
			_cancel_targeting()
	)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_node_ready():
		if _fusion.visible or not _dragging_card.is_empty(): _cancel_targeting()

func start_combat(enemy_ids: Array, kind: String, cub_reward_hp: int = 0, resuming := false) -> void:
	stop_combat()
	_entries.clear()
	if _lighting:
		_lighting.kill()
	_bg_rect.modulate = Color.WHITE
	_set_atmosphere()
	encounter_kind = kind
	AudioManager.start_encounter(run_state.act_index, kind == "boss")
	current_enemy_ids = enemy_ids.duplicate()
	_cub_reward_hp = cub_reward_hp
	combat_over = false
	turn_number = 0
	extra_turn = false
	last_partner = ""
	_starter_triggers.clear()
	_guardian_state.clear()
	max_energy = run_state.base_energy

	var act := run_state.get_current_act()
	_bg_rect.texture = UITheme.load_tex(act["bg"])

	var hero_data: Dictionary = GameData.HEROES[run_state.hero_id]
	player_view.setup_player(hero_data, run_state.hp, run_state.max_hp)
	if is_instance_valid(_cub_view):
		_cub_view.queue_free()
		_cub_view = null
	_cub_slot.visible = run_state.cub_max_hp > 0
	# Keep the arena from forcing the bottom controls offscreen at 720p.
	var crowded := _cub_slot.visible and enemy_ids.size() >= 3
	_arena_row.add_theme_constant_override("separation", 16 if crowded else 180)
	if _cub_slot.visible:
		_cub_view = FighterView.new()
		_cub_slot.add_child(_cub_view)
		var cub_data := {"id": "lion_cub", "name": "Slash", "sprite": GameData.ENEMIES["lion_cub_30"]["sprite"]}
		_cub_view.setup_player(cub_data, run_state.cub_hp, run_state.cub_max_hp, 0.70, true)
		_cub_view.custom_minimum_size.x = 174
		_cub_view.tooltip_text = "Your Block protects Slash. He heals %d HP at the start of each turn. Excess damage reaches you." % run_state.slash_recovery()
		if run_state.cub_hp <= 0:
			_cub_view.show_fallen_cub()

	if secondary:
		enemies.assign(leader.enemies)
	else:
		for e in enemies:
			e.queue_free()
		enemies.clear()
		# Reserve this formation's space so the last defeat doesn't pull the
		# heroes into the middle of the battlefield behind the loot panel.
		var enemy_extent := Vector2.ZERO
		for eid in enemy_ids:
			Compendium.mark_enemy(eid)
			var enemy_data := Blessings.enemy_data(self,eid,run_state.encounter_data(eid))
			var fv := FighterView.new()
			_enemy_box.add_child(fv)
			fv.setup_enemy(enemy_data, run_state.rng)
			if network:
				var multiplier: float = 1.0 + 0.7 * (network.party_size - 1)
				fv.max_hp = ceili(fv.max_hp * multiplier)
				fv.hp = fv.max_hp
				if not fv._second_phase.is_empty():
					fv._second_phase = fv._second_phase.duplicate(true)
					fv._second_phase.hp = ceili(fv._second_phase.hp * multiplier)
			fv.ascended.connect(_bloodmoon.bind(fv))
			fv.defeated.connect(_finisher.bind(fv))
			if cub_reward_hp == 0:
				fv.defeated.connect(_on_enemy_defeated.bind(enemy_data.get("is_boss", false)))
			var frame := fv.get_combined_minimum_size()
			if not enemies.is_empty(): enemy_extent.x += _enemy_box.get_theme_constant("separation")
			enemy_extent.x += frame.x
			enemy_extent.y = maxf(enemy_extent.y, frame.y)
			enemies.append(fv)
		_enemy_box.custom_minimum_size = enemy_extent

	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	exhaust_pile.clear()
	var opening := []
	for i in run_state.deck.size():
		var c: Dictionary = run_state.deck[i].duplicate(true)
		if c.id in Blessings.Cards.TREE: c.seed_index = i
		if c.get("opening",false): opening.append(c)
		else: draw_pile.append(c)
	# The host builds each party member's piles. Guests receive the result.
	if (not network or network.hosting) and run_state.has_relic("living_deck"):
		_add_living_deck_copy()
	draw_pile.shuffle()
	draw_pile.append_array(opening)

	if secondary or (network and not network.hosting):
		return
	for member in teammates:
		member.start_combat(enemy_ids, kind)

	# Resolve opening HP loss for the whole party before anyone takes a turn.
	# Solo resumes already include the loss. LAN restarts from pre-combat HP.
	var party := teammates.duplicate()
	party.append(self)
	if not resuming:
		for member in party:
			member._apply_tusk_cost()
	if party.any(func(member): return member._fallen()):
		_check_combat_end()
	if combat_over:
		energy = 0
		_refresh_all_ui()
		return
	for member in party:
		if member._fallen(): continue
		member._apply_start_of_combat_relics()
		member._start_player_turn(false, resuming)
	_track_round_progress()

func _add_living_deck_copy() -> void:
	# Equal odds per Ant type, even if the deck already contains duplicates.
	var ants := {}
	for card in run_state.deck:
		if card.has("fuse") and not ants.has(card.id):
			ants[card.id] = card
	if ants.is_empty():
		return
	var options := ants.values()
	var source: Dictionary = options.front() if options.size() == 1 else options.pick_random()
	draw_pile.append(source.duplicate(true))
	run_state.trigger_relic("living_deck")

func _apply_tusk_cost() -> void:
	if not run_state.has_relic("cursed_fang"):
		return
	run_state.trigger_relic("cursed_fang")
	_lose_hero_hp(GameData.TUSK_HP_LOSS)
	run_state.hp = player_view.hp
	_entries.append("Splintered Tusk → Hero · %d" % GameData.TUSK_HP_LOSS)
	if player_view.dead:
		run_state.report.cause = GameData.RELICS.cursed_fang.name
	run_state.state_changed.emit()

func _on_enemy_defeated(is_boss: bool) -> void:
	for member in teammates:
		member._on_enemy_defeated(is_boss)
	run_state.stats_enemies_slain += 1
	if is_boss:
		run_state.stats_bosses_slain += 1

func stop_combat() -> void:
	formation.clear()
	cursors.set_party([])
	_banner_label.hide()
	_stop_shake()
	if is_instance_valid(_refill_burst): _refill_burst.queue_free()
	if _energy_tween:
		_energy_tween.kill()
		_energy_orb.scale = Vector2.ONE
		_energy_orb.modulate = Color.WHITE
	_guest_play_slot = -1
	_newly_drawn_cards.clear()
	_shuffle_flight = null
	if _drag_layer:
		for visual in _drag_layer.get_children():
			visual.queue_free()
	_fusion_slot = -1
	victory_active = false
	_skip_victory = false
	turn_ready = false
	_combat_generation += 1
	_after_combo = Callable()
	_end_after_combo = false
	if _choice_panel: _choice_panel.hide()
	_transform_hint.hide()
	if player_view and player_view._rig:
		player_view._rig.cancel_contacts()
	combat_over = true
	is_player_turn = false
	_cancel_targeting()

func _apply_start_of_combat_relics() -> void:
	if run_state.slash_active():
		if "slash_steps" in run_state.slash_training:
			player_view.gain_block(4)
		if run_state.has_relic("slash_fang"):
			player_view.add_status("strength", 1)
			run_state.trigger_relic("slash_fang")
	if run_state.has_relic("sky_ring"):
		player_view.add_status("soar", 3)
		run_state.trigger_relic("sky_ring")
	if run_state.has_relic("reef_fin"):
		player_view.add_status("submerge", 2)
		run_state.trigger_relic("reef_fin")
	if run_state.hero_id == "anteater":
		_buff_player("ants", 3)
	if run_state.has_relic("amber_ant") and run_state.hero_id == "anteater":
		_buff_player("ants", 2)
		run_state.trigger_relic("amber_ant")
	if run_state.has_relic("red_flask"):
		player_view.add_status("regen", 2)
		run_state.trigger_relic("red_flask")
	if run_state.has_relic("sunscale"):
		player_view.gain_block(8)
		run_state.trigger_relic("sunscale")
	Blessings.opening(self)
	if run_state.has_relic("heron_feather"):
		player_view.add_status("artifact", 1)
		_buff_player("dexterity", 1)
	if run_state.has_relic("cinder_crown"):
		_buff_player("strength", 1)
		player_view.add_status("thorns", 2)
	if run_state.has_relic("moon_lily"):
		player_view.add_status("regen", 3)
		run_state.trigger_relic("moon_lily")
	if run_state.has_relic("marsh_light"):
		for enemy in enemies:
			enemy.add_status("weak", 2)
		run_state.trigger_relic("marsh_light")
	if run_state.has_relic("rhino_aegis"):
		player_view.gain_block(12)
		player_view.add_status("artifact", 1)
		run_state.trigger_relic("rhino_aegis")
	if encounter_kind == "boss" and run_state.has_relic("eclipse_seal"):
		_buff_player("strength", 3)
		player_view.add_status("dexterity", 2)
		run_state.trigger_relic("eclipse_seal")
	if run_state.has_relic("acacia_bark"):
		player_view.gain_block(8)
		run_state.trigger_relic("acacia_bark")
	if run_state.has_relic("cheetah_claw"):
		_buff_player("strength", 1)
		run_state.trigger_relic("cheetah_claw")
	if run_state.has_relic("lion_tooth"):
		_buff_player("strength", 2)
		run_state.trigger_relic("lion_tooth")
	if run_state.has_relic("amber_shard"):
		player_view.add_status("dexterity", 1)
		run_state.trigger_relic("amber_shard")
	if run_state.has_relic("broken_fang"):
		player_view.add_status("artifact", 1)
		player_view.gain_block(5)
		run_state.trigger_relic("broken_fang")
	if run_state.has_relic("thorny_collar"):
		player_view.add_status("thorns", 3)
		run_state.trigger_relic("thorny_collar")
	if run_state.has_relic("iron_bracer"):
		player_view.add_status("metallicize", 3)
		run_state.trigger_relic("iron_bracer")
	if run_state.has_relic("ancestral_mask"):
		player_view.add_status("artifact", 1)
		run_state.trigger_relic("ancestral_mask")
	if run_state.has_relic("sunstone_amulet"):
		player_view.add_status("artifact", 1)
		run_state.trigger_relic("sunstone_amulet")
	if run_state.has_relic("obsidian_crown"):
		player_view.add_status("vulnerable", 2)
		run_state.trigger_relic("obsidian_crown")
	for e in enemies:
		if run_state.has_relic("cracked_fang"):
			e.add_status("vulnerable", 1)
			run_state.trigger_relic("cracked_fang")
		if run_state.has_relic("venom_gland"):
			e.add_status("poison", 3)
			run_state.trigger_relic("venom_gland")
	if run_state.has_relic("lunar_fang"):
		player_view.add_status("pack", 1)
		run_state.trigger_relic("lunar_fang")

func _buff_player(status: String, amount: int) -> void:
	if status == "plating":
		amount = mini(amount, 10 - player_view.get_status("plating"))
	if status == "crystal":
		var total := player_view.get_status("crystal") + amount
		player_view.add_status("crystal", total % 3 - player_view.get_status("crystal"))
		for burst in floori(total / 3.0):
			var blast := player_view.crystal_damage()
			player_view.add_status("crystal_bursts", 1)
			player_view.gain_block(player_view.get_status("crystal_guard"))
			player_view.spawn_floating_text("Crystal burst! %d" % blast, Color("dd9aff"))
			for enemy in _living_enemies():
				run_state.stats_damage_dealt += enemy.receive_damage(blast)
				CombatVFX.spawn_on(self, enemy.get_impact_center(), "roar", Color("c578ff"))
			AudioManager.play("heavy_hit")
		return
	player_view.add_status(status, amount)

func _apply_debuff(enemy: FighterView, status: String, amount: int) -> void:
	enemy.add_status(status, amount)

func _heal_player(amount: int) -> void:
	var before := player_view.hp
	player_view.heal_hp(amount)
	if player_view.hp <= before or _starter_triggers.has("heal"):
		return
	_starter_triggers.heal = true
	if player_view.get_status("forage") > 0:
		_buff_player("strength", player_view.get_status("forage"))
	if run_state.has_relic("lotus_pearl"):
		player_view.gain_block(5)
		run_state.trigger_relic("lotus_pearl")

# Return extra draws so the whole opening hand arrives in one animation.
func _turn_gifts() -> int:
	var extra := 0
	if turn_number == 1:
		if run_state.has_relic("sun_nectar"):
			energy += 1
			_buff_player("dexterity", 1)
			run_state.trigger_relic("sun_nectar")
		if run_state.has_relic("porcupine_quills"):
			player_view.gain_block(4)
			_buff_player("thorns", 2)
			run_state.trigger_relic("porcupine_quills")
	if turn_number <= 2:
		if run_state.has_relic("trail_star"):
			extra += 1
			run_state.trigger_relic("trail_star")
		if encounter_kind == "boss" and run_state.has_relic("horizon_lens"):
			energy += 2
			run_state.trigger_relic("horizon_lens")
	if turn_number == 2:
		if run_state.has_relic("crag_hammer"):
			for enemy in _living_enemies():
				_apply_debuff(enemy, "vulnerable", 2)
			run_state.trigger_relic("crag_hammer")
		if run_state.has_relic("jade_shell"):
			_buff_player("metallicize", 2)
			_buff_player("thorns", 1)
			run_state.trigger_relic("jade_shell")
		if run_state.has_relic("honeycomb"):
			_heal_player(2)
			run_state.hp = player_view.hp
			run_state.state_changed.emit()
			run_state.trigger_relic("honeycomb")
	if turn_number == 3:
		if run_state.has_relic("spring_gourd"):
			var excess := maxi(0,4 - (player_view.max_hp-player_view.hp))
			_heal_player(4)
			if excess: player_view.gain_block(excess*2)
			run_state.hp = player_view.hp
			run_state.state_changed.emit()
			run_state.trigger_relic("spring_gourd")
		if run_state.has_relic("torrent_stone"):
			player_view.gain_block(10)
			energy += 1
			run_state.trigger_relic("torrent_stone")
		if run_state.has_relic("live_coal"):
			for enemy in _living_enemies():
				_apply_debuff(enemy, "weak", 2)
			run_state.trigger_relic("live_coal")
	if turn_number % 2 == 0 and run_state.has_relic("dawn_feather"):
		_buff_player("strength", 1)
		run_state.trigger_relic("dawn_feather")
	if turn_number in [2, 4] and run_state.has_relic("royal_plume"):
		_buff_player("strength", 2)
		run_state.trigger_relic("royal_plume")
	if turn_number % 3 == 0 and run_state.has_relic("comet_pendant"):
		energy += 1
		extra += 2
		run_state.trigger_relic("comet_pendant")
	return extra

func _start_player_turn(extra := false, resuming := false) -> void:
	if combat_over or _fallen():
		return
	turn_number += 1
	extra_turn = extra
	if is_instance_valid(_cub_view) and run_state.cub_hp > 0 and run_state.cub_hp < run_state.cub_max_hp:
		_cub_view.heal_hp(run_state.slash_recovery())
		run_state.cub_hp = _cub_view.hp
		run_state.state_changed.emit()
	_entries.append("[color=#efc479]Turn %d[/color]" % turn_number)
	run_state.stats_turns_taken += 1
	attacks_played_this_turn = 0
	cards_played_this_turn = 0
	_climb_counter_used = false
	if run_state.has_relic("bone_talisman"):
		run_state.set_relic_counter("bone_talisman", 0)
	if run_state.has_relic("lunar_fang"):
		run_state.set_relic_counter("lunar_fang", 0)
	if run_state.has_relic("storm_plume"):
		run_state.set_relic_counter("storm_plume", 0)
	if run_state.has_relic("trail_bond"):
		run_state.set_relic_counter("trail_bond", 0)
	if run_state.has_relic("war_drum"):
		run_state.set_relic_counter("war_drum", turn_number % 3)
	is_player_turn = true
	# The first turn begins with Block granted by combat-start relics.
	if turn_number > 1:
		_starter_triggers.clear()
		if player_view.get_status("climb") > 0:
			player_view.climb_dodge_pct = FighterView.climb_chance(0)
		if not extra:
			var keep := player_view.get_status("fortified") + (5 if run_state.has_relic("mangrove_roots") else 0)
			player_view.block = mini(keep, player_view.block)
	player_view.gain_block(player_view.get_status("metallicize"))
	var carried := energy if turn_number > 1 and run_state.has_relic("sun_vessel") else 0
	if carried > 0: run_state.trigger_relic("sun_vessel")
	# The bonus turn replaces only the hero's base allowance. Keep permanent Energy relics.
	var allowance := max_energy
	if extra: allowance = 1 + maxi(0, max_energy - int(GameData.HEROES[run_state.hero_id].energy))
	energy = allowance + carried + int(_guardian_state.get("next_energy",0))
	_guardian_state.erase("next_energy")
	if run_state.has_relic("amber_comb"):
		_buff_player("biteback", 3)
		run_state.trigger_relic("amber_comb")
	if player_view.get_status("tenacity") > 0:
		_buff_player("biteback", player_view.get_status("tenacity"))
	for relic in TURN_RELICS:
		if run_state.has_relic(relic):
			_buff_player(TURN_RELICS[relic], 1)
			run_state.trigger_relic(relic)
	if turn_number == 3 and run_state.has_relic("jade_hourglass"):
		energy += 2
		run_state.trigger_relic("jade_hourglass")
	if turn_number == 2 and run_state.has_relic("moon_lantern"):
		energy += 1
		run_state.trigger_relic("moon_lantern")
	if turn_number == 2 and encounter_kind == "boss" and run_state.has_relic("iron_gate"):
		player_view.gain_block(15)
		run_state.trigger_relic("iron_gate")
	if turn_number % 2 == 0 and run_state.has_relic("river_shell"):
		player_view.gain_block(4)
		run_state.trigger_relic("river_shell")
	if turn_number <= 2 and run_state.has_relic("tusk_charm"):
		player_view.gain_block(5)
		run_state.trigger_relic("tusk_charm")
	if turn_number == 1 and run_state.has_relic("dawn_dial"):
		energy += 1
		run_state.trigger_relic("dawn_dial")
	if turn_number == 2 and run_state.has_relic("bronze_horns"):
		_buff_player("strength", 2)
		player_view.gain_block(6)
		run_state.trigger_relic("bronze_horns")
	if turn_number % 3 == 0 and run_state.has_relic("ember_heart"):
		energy += 1
		run_state.trigger_relic("ember_heart")
	selected_card_widget = null
	pending_potion_idx = -1
	if _targeting_arrow:
		_targeting_arrow.stop_aiming()
	if _keyword_tooltip:
		_keyword_tooltip.hide_tooltip()
	_set_enemies_targetable(false)

	# Start-of-turn powers & relics
	if player_view.get_status("ritual") > 0:
		_buff_player("strength", player_view.get_status("ritual"))
	if player_view.get_status("aerie") > 0:
		player_view.add_status("soar", player_view.get_status("aerie"))
	if player_view.get_status("noxious") > 0:
		var n_amt := player_view.get_status("noxious")
		for e in _living_enemies():
			e.add_status("poison", n_amt)
	if player_view.get_status("regen") > 0:
		var r_amt := player_view.get_status("regen")
		_heal_player(r_amt)
		run_state.hp = player_view.hp
		run_state.state_changed.emit()
		player_view.add_status("regen", -1)
	if run_state.has_relic("war_drum") and turn_number % 3 == 0:
		_buff_player("strength", 2)
		player_view.spawn_floating_text("War Drum +2 STR!", UITheme.COL_GOLD)
		run_state.trigger_relic("war_drum")

	var draw_count := 5 + _turn_gifts() + Blessings.new_turn(self)
	if turn_number == 1 and run_state.has_relic("trail_satchel"):
		draw_count += 2
		run_state.trigger_relic("trail_satchel")
	if turn_number % 4 == 0 and run_state.has_relic("sands_of_time"):
		draw_count += 2
		run_state.trigger_relic("sands_of_time")
	if turn_number % 2 == 0 and run_state.has_relic("oracle_eye"):
		draw_count += 1
		run_state.trigger_relic("oracle_eye")
	if run_state.has_relic("sunstone_amulet"):
		draw_count += 1
		run_state.trigger_relic("sunstone_amulet")
	if turn_number == 1:
		if run_state.slash_active() and run_state.has_relic("slash_bell"):
			draw_count += 1
			run_state.trigger_relic("slash_bell")
		if run_state.has_relic("jungle_charm"):
			draw_count += 2
			run_state.trigger_relic("jungle_charm")
		if run_state.has_relic("swift_anklet"):
			draw_count += 1
			run_state.trigger_relic("swift_anklet")
	_draw_cards(draw_count)
	Flow.start(self)
	if combat_over or _fallen(): return
	if not resuming:
		_show_player_turn_banner(extra)
	_refresh_all_ui()

# Guests arrive here only after the host confirms a new turn.
func _show_player_turn_banner(extra := false) -> void:
	if secondary: return
	if energy > 0:
		_animate_energy_change(energy, true)
	if turn_number == 1 and encounter_kind == "boss":
		_show_turn_banner(enemies[0].display_name.to_upper(), 1.35)
		enemies[0].play_roar_anim()
		if _animate_solo():
			var boss := enemies[0]._rig
			var arrival := boss.create_tween().set_parallel()
			arrival.tween_property(boss, "position:x", boss.position.x, 0.38).from(boss.position.x + 90.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			arrival.tween_property(boss, "modulate:a", 1.0, 0.25).from(0.0)
			player_view._rig.play_defend()
		_bg_rect.modulate = Color(0.25, 0.18, 0.17)
		_lighting = create_tween()
		_lighting.tween_property(_bg_rect, "modulate", Color.WHITE, 1.1)
	elif _guardian_state.get("stalled_rounds", 0) == STALEMATE_ROUNDS:
		_show_turn_banner("STALEMATE · ENEMIES GAIN RITUAL", 1.5)
	else:
		_show_turn_banner("EXTRA TURN" if extra else "YOUR TURN")

func _ensure_draw() -> void:
	if draw_pile.is_empty() and not discard_pile.is_empty():
		_animate_reshuffle(discard_pile.size())
		draw_pile = discard_pile.duplicate(true)
		discard_pile.clear()
		draw_pile.shuffle()
		if run_state.has_relic("river_knot") and not _guardian_state.has("river_knot"):
			_guardian_state.river_knot = true
			_guardian_state.knot_draw = true
			energy += 1
			run_state.trigger_relic("river_knot")

# Finish the action that caused the reshuffle (including play/exhaust top)
# before drawing the bonus cards. The ordinary hand limit still applies.
func _finish_reshuffle() -> void:
	if _guardian_state.erase("knot_draw"): _draw_cards(2)

func _draw_cards(count: int) -> void:
	var drawn: Array = []
	for _i in range(count):
		if hand.size() >= 10:
			break
		_ensure_draw()
		if not draw_pile.is_empty():
			var c: Dictionary = draw_pile.pop_back()
			hand.append(c)
			drawn.append(c)
			_newly_drawn_cards.append(c)
	if not drawn.is_empty():
		AudioManager.play("card_draw")
		_pulse_control(_draw_btn, 1.07)
	_finish_reshuffle()

func _bonus_ready(card: Dictionary, target: FighterView) -> bool:
	var condition := str(card.bonus_if)
	match condition:
		"rapid": return attacks_played_this_turn > 0
		"poison", "weak": return target != null and target.get_status(condition) > 0
		_: return player_view.get_status(condition) > 0

# Slots, rather than nodes or species, survive a network snapshot and distinguish twins.
# The two histories are private to this hand. Combo clears each turn, Tooth each fight.
func _predator_bonus(card: Dictionary, target: FighterView) -> Dictionary:
	if card.has("combo") and card.target == "self":
		return card.combo if attacks_played_this_turn > 0 else {}
	if target == null or target.dead:
		return {}
	if card.has("combo") and enemies.find(target) in _starter_triggers.get("combo_targets", []):
		return card.combo
	return {}

func _first_bite(card: Dictionary, target: FighterView) -> bool:
	return target != null and card.get("type") == "attack" and run_state.has_relic("serrated_tooth") and enemies.find(target) not in _guardian_state.get("bitten", [])

# For X-Ant cards, ant_cost is the minimum. Snapshot the full payment for
# repeated effects and use the acting hero’s live balance for previews.
func _ant_multiplier(card: Dictionary) -> int:
	if not card.has("all_ants"): return 1
	return int(card.get("ants_paid", player_view.get_status("ants")))

func _calc_card_damage(card: Dictionary, target: FighterView = null, bonus: Dictionary = {}) -> int:
	if not card.has("damage"):
		return -1
	var soar_bonus := player_view.get_status("soar") * 2
	var dmg: float = float(int(card["damage"]) * _ant_multiplier(card) + player_view.get_status("strength") + soar_bonus + player_view.get_status("momentum"))
	# Preview the Strength gained when paying. During resolution it is already in Strength.
	if int(card.get("health_cost", 0)) > 0 and not _starter_triggers.has("paid_hp"):
		dmg += player_view.get_status("bloodlust")
	dmg += int(bonus.get("damage", 0))
	dmg += int(card.get("damage_per_discard",0)) * int(_starter_triggers.get("discarded",0))
	if card.has("damage_per_bite"):
		dmg += int(card.damage_per_bite) * Flow.bites_played(self)
	dmg += int(card.get("damage_per_exhaust",0)) * exhaust_pile.size()
	if bonus.get("double", false):
		dmg *= 2.0
	if card.get("id") == "smiths_blow": dmg += player_view.block
	if card.get("id") == "reed_strike" and (cards_played_this_turn == 0 or _guardian_state.get("first_reed",false)):
		dmg *= 2.0
	if run_state.slash_active():
		dmg += int(card.get("slash_damage", 0))
	if _is_partner_switch(card):
		dmg += int(card.get("relay_damage", 0))
	if player_view.get_status("weak") > 0:
		dmg *= 0.75
	if target != null and target.get_status("vulnerable") > 0:
		dmg *= 1.5
		if card.get("special") == "double_if_vulnerable":
			dmg *= 2.0
	if card.get("special") == "double_if_submerged" and player_view.get_status("submerge") > 0:
		dmg *= 2.0
	# These flat bonuses apply after Weak and Vulnerable. A hand facing
	# several enemies can show Fetch immediately, but Scent needs a target.
	var damage := maxi(0, int(floor(dmg)))
	if card.get("type") == "attack":
		if target != null:
			# Combo is checked per enemy. Its flat bonus comes after damage multipliers.
			if card.has("combo") and not bonus.is_empty():
				damage += GameData.COMBO_HIT_BONUS
			damage += target.get_status("scent") * (4 if card.get("special") == "pursuit" else 2)
		if card.get("special") == "replay" and _fetched_this_turn():
			damage += 6
	return damage

func _calc_hit_damage(card: Dictionary, target: FighterView, bonus = null) -> int:
	var damage := _calc_card_damage(card, target, _predator_bonus(card, target) if bonus == null else bonus)
	if card.get("special") == "squeeze" and target:
		damage += target.get_status("constrict")
	# The hand lists conditional damage separately. Include it once in the arrow and hit.
	if card.has("bonus_if") and _bonus_ready(card, target):
		damage += int(card.bonus_damage)
	if GameData.PACK_DAMAGE.has(card.get("special")):
		damage += player_view.get_status("pack") * int(GameData.PACK_DAMAGE[card.special])
	if card.get("special") == "soar_burst":
		damage += player_view.get_status("soar") * 4
	if card.get("type") == "attack":
		if run_state.has_relic("burning_hooves") and int(_guardian_state.get("attacks", 0)) % 5 == 4:
			damage += 6
		if encounter_kind == "boss" and run_state.has_relic("emperors_bane"):
			damage += floori(damage * 0.15)
	return damage + (5 if _first_bite(card, target) else 0)

func _calc_card_block(card: Dictionary, target: FighterView = null) -> int:
	if card.has("antivenom"):
		return target.get_status("poison") if target else -1
	if not card.has("block"):
		return -1
	var blk: float = float(int(card["block"]) * _ant_multiplier(card) + player_view.get_status("dexterity"))
	blk += Rivercoil.spiral_block(card, run_state.deck)
	blk += int(_predator_bonus(card, target).get("block", 0))
	if run_state.slash_active():
		blk += int(card.get("slash_block", 0))
	if _is_partner_switch(card):
		blk += int(card.get("relay_block", 0))
	if player_view.get_status("frail") > 0:
		blk *= 0.75
	return maxi(0, int(floor(blk))) * (int(card.get("x_paid",energy)) if card.has("x_block") else 1)

func _refresh_energy() -> void:
	_ant_meter.visible = run_state.hero_id == "anteater"
	if _ant_meter.visible: _ant_meter.set_count(player_view.get_status("ants"))
	if _energy_hero != run_state.hero_id:
		_energy_hero = run_state.hero_id
		var index := maxi(0, ENERGY_HEROES.find(_energy_hero))
		var frame := AtlasTexture.new()
		if _energy_hero == "badger":
			frame.atlas = preload("res://assets/art/market/badger.png")
			frame.region = Rect2(633,641,600,600)
		elif _energy_hero == "python":
			frame.atlas = preload("res://assets/art/icons/ui/python_energy.png")
			frame.region = Rect2(Vector2.ZERO, frame.atlas.get_size())
		else:
			var cell := ENERGY_ART.get_size() / Vector2(4, 2)
			frame.atlas = ENERGY_ART
			frame.region = Rect2(Vector2(index % 4, floori(index / 4.0)) * cell, cell).grow(-1)
		frame.filter_clip = true
		_energy_art.texture = frame
	_energy_art.self_modulate = Color("666477") if energy <= 0 else Color.WHITE
	_energy_disc.self_modulate = _energy_art.self_modulate
	_energy_label.text = "%d/%d" % [energy, max_energy]
	_energy_label.add_theme_font_size_override("font_size", 22 if _energy_label.text.length() <= 3 else 17)
	_energy_orb.accessibility_name = "Energy %d of %d" % [energy, max_energy]

func _refresh_all_ui() -> void:
	if secondary:
		_newly_drawn_cards.clear()
		return
	if _fusion.visible and (not is_player_turn or combat_over or Flow.pick(self) != ""):
		_cancel_targeting()
	player_view.update_ui()
	var p_vuln := player_view.get_status("vulnerable") > 0
	var cub_hp := run_state.cub_hp + player_view.block if run_state.cub_hp > 0 else 0
	var submerged := player_view.get_status("submerge") > 0
	var artifact := player_view.get_status("artifact")
	for e in _living_enemies():
		e.update_intent_display(p_vuln, cub_hp, submerged, player_view.get_status("hunt_guard") > 0)
		e.update_ui()
		if cub_hp > 0:
			cub_hp = maxi(0, cub_hp - e.announced_total(false, false))
		if e.hp > e.get_status("poison") or e.get_reserve_hp() > 0:
			for debuff in e.current_intent.get("debuffs", {}):
				if artifact > 0 and debuff in ["vulnerable", "weak", "frail", "poison"]:
					artifact -= 1
				elif debuff == "vulnerable":
					p_vuln = true
	_partner_label.visible = run_state.hero_id == "duo" and not last_partner.is_empty()
	if _partner_label.visible:
		_partner_label.text = "Last · " + last_partner.capitalize()
		_partner_label.add_theme_color_override("font_color", Color("8cdbff") if last_partner == "dog" else Color("ffb482"))
	_refresh_energy()
	var choice := "" if combat_over else Flow.pick(self)
	var transforming := choice == "transform_hand"
	var targets := Flow.options(self, choice) if transforming else []
	_bite_label.visible = run_state.hero_id == "shark" and (
		Flow.bites_played(self) > 0 or run_state.deck.any(Flow.creates_bites) or hand.any(Flow.creates_bites)
		or hand.any(func(c): return c.id == "shark_bite"))
	if _bite_label.visible:
		_bite_label.text = "Bite · %d dmg" % Flow.next_bite_damage(self)
	_transform_hint.visible = transforming
	_end_turn_btn.visible = not transforming
	_draw_btn.set_count(draw_pile.size())
	var reveal := run_state.has_relic("watchful_eye") or _guardian_state.has("reveal_top")
	_draw_btn.set_face(draw_pile.back() if reveal and not draw_pile.is_empty() else {})
	var forecast := PackedStringArray()
	var details := PackedStringArray()
	for effect in _guardian_state.get("due",[]):
		var who := "All enemies" if effect.area else enemies[effect.target].display_name
		forecast.append("%d in %dt" % [effect.amount, effect.turn-turn_number])
		details.append("%d damage to %s on turn %d" % [effect.amount,who,effect.turn])
	if _guardian_state.has("next_energy"):
		forecast.append("+%d Energy" % _guardian_state.next_energy)
		details.append("+%d Energy next turn" % _guardian_state.next_energy)
	_forecast.visible = not forecast.is_empty()
	if forecast.size() <= 2:
		_forecast.text = " · ".join(forecast)
	else:
		_forecast.text = forecast[0] + "  +%d more" % (forecast.size()-1)
	_forecast.tooltip_text = "\n".join(details)
	_discard_btn.set_count(discard_pile.size())
	_exhaust_label.text = "Exhaust: %d" % exhaust_pile.size()
	_end_turn_btn.disabled = not (is_player_turn or turn_ready) or combat_over or _end_after_combo or Flow.pick(self) != ""
	_end_turn_btn.set_cancel(turn_ready and not combat_over)
	var pairs := Flow.pairs(self)
	var merge_ids := {}
	_fuse_btn.visible = is_player_turn and not combat_over and Flow.pick(self) == "" and not pairs.is_empty()
	if _fuse_btn.visible:
		var tips := PackedStringArray()
		for slots in pairs:
			merge_ids[hand[slots[0]].id] = true
			var fused := Flow.fused(hand[slots[0]],hand[slots[1]])
			tips.append("%s → %s. 0 Energy. %s" % [hand[slots[0]].name,GameData.get_card_display_name(fused),GameData.get_card_description(fused)])
		_fuse_btn.tooltip_text = "\n".join(tips)

	_cancel_aim_btn.visible = pending_potion_idx >= 0 or selected_card_widget != null or _sticky_card_mode

	# Rebuild hand cards along a true Slay-the-Spire curved fan arc
	var sel_card_ref: Dictionary = selected_card_widget.card_data if selected_card_widget else {}
	selected_card_widget = null
	if _hovered_hand_widget and _dragging_card.is_empty() and not _targeting_arrow.active:
		_show_card_targets({})
	_hovered_hand_widget = null
	# Compare the old hand to the authoritative result. Guests animate only
	# after the host confirms a replacement in the selected slot.
	var turned := -1
	var merged := -1
	if _fusion_slot >= 0 and (not network or network.hosting or not network.pending):
		if _fusion_slot < hand.size() and hand.size() == _hand_widgets.size() - 1 and not hand[_fusion_slot].has("fuse"):
			merged = _fusion_slot
		_fusion_slot = -1
	for i in _hand_widgets.size():
		var old := _hand_widgets[i]
		if old.transform_target and hand.size() == _hand_widgets.size() and hand[i].id == "shark_bite":
			turned = i
		old.queue_free()
	_hand_widgets.clear()

	var living := _living_enemies()
	var single_target: FighterView = living[0] if living.size() == 1 else null
	var any_playable := false

	for i in range(hand.size()):
		var card: Dictionary = hand[i]
		var cw := CardWidget.new()
		cw.transform_target = i in targets
		cw.merge_ready = card.id in merge_ids and card.has("fuse") and not card.has("batch")
		if cw.transform_target: cw.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var can_play := cw.transform_target or _can_play_card(card)
		if can_play:
			any_playable = true
		var is_cond := _is_card_conditional_active(card, living)
		var p_dmg := _calc_card_damage(card, single_target)
		var p_blk := _calc_card_block(card)
		cw.setup(card, p_dmg, p_blk, can_play, is_cond, true)
		_show_play_cost(cw)
		if is_same(card, sel_card_ref):
			selected_card_widget = cw
			cw.set_selected(true)
		cw.card_pressed.connect(_on_card_pressed)
		cw.card_hovered.connect(_on_card_hovered)
		_hand_arc.add_child(cw)
		_hand_widgets.append(cw)
		# A refresh can replace the hand while the pointer is still holding a card.
		if is_same(card, _dragging_card):
			_hide_drag_source(cw)

	_keyword_tooltip.hide_tooltip()
	if choice != "" and not transforming:
		if not _choice_panel:
			_choice_panel = ChoicePanel.new()
			add_child(_choice_panel)
		_choice_panel.present(self)
	elif _choice_panel: _choice_panel.hide()
	_end_turn_btn.highlight_turn(is_player_turn and not combat_over and choice == "" and not any_playable)
	_layout_hand_arc()
	_newly_drawn_cards.clear()
	if merged >= 0 and not combat_over:
		AudioManager.play("relic")
		_reveal_card(_hand_widgets[merged])
	elif turned >= 0 and not combat_over:
		_reveal_card(_hand_widgets[turned])

func _reveal_card(widget: CardWidget) -> void:
	# Open horizontally around the card's bottom-center pivot in its existing slot.
	widget.scale.x = 0.06
	widget.arc_tween = widget.create_tween()
	widget.arc_tween.tween_property(widget, "scale:x", widget.base_scale.x, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	widget.create_tween().tween_property(widget, "modulate", widget.modulate, 0.3).from(Color(1.8, 1.25, 0.9)).set_ease(Tween.EASE_OUT)

func _is_card_conditional_active(card: Dictionary, living: Array[FighterView]) -> bool:
	if card.has("antivenom"): return living.any(func(e): return e.get_status("poison") > 0)
	if card.get("special") == "squeeze": return living.any(func(e): return e.get_status("constrict") > 0)
	if card.get("fetch", false) and _fetch_index() >= 0:
		return true
	match card.get("special"):
		"replay": return _fetched_this_turn()
		"pursuit": return living.any(func(e): return e.get_status("scent") > 0)
	if card.get("buffs", {}).has("crystal") and card.buffs.crystal + player_view.get_status("crystal") >= 3:
		return true
	if _is_partner_switch(card) and (card.has("relay_damage") or card.has("relay_block") or card.has("relay_draw")):
		return true
	if card.has("damage_per_bite"):
		return Flow.bites_played(self) > 0
	if card.has("combo"):
		return living.any(func(enemy): return not _predator_bonus(card, enemy).is_empty())
	if card.has("bonus_if"):
		return living.any(func(enemy): return _bonus_ready(card, enemy))
	var sp := str(card.get("special", ""))
	if sp in ["energy_if_pack", "energy_after_attack"]:
		return _wolf_refund(card)
	if sp in ["pack_burst", "alpha_pack_burst", "trigger_pack"] and player_view.get_status("pack") > 0:
		return true
	if sp in ["double_if_submerged", "energy_if_submerged"] and player_view.get_status("submerge") > 0:
		return true
	if sp == "heal_from_exhaust" and not exhaust_pile.is_empty():
		return true
	if card.id == "wind_feather" and player_view.get_status("feather_guard") > 0:
		return true
	if sp == "":
		return false
	if sp in ["soar_burst", "energy_if_soar"] and player_view.get_status("soar") > 0:
		return true
	for e in living:
		if sp == "double_if_vulnerable" and e.get_status("vulnerable") > 0:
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
	var arc_h := _hand_arc.size.y if _hand_arc.size.y > 100.0 else 278.0
	var center_x := arc_w * 0.5
	var base_y := arc_h - 236.0
	# Cards pivot at their bottom center. Leave space for the rotated
	# outer corners and spread the hand only within the two side docks.
	var zoom := clampf(vp.y / 625.0, 1.15, 1.20)
	var edge := CardWidget.BASE_SIZE.x * zoom + 2.0 * CardWidget.BASE_SIZE.y * zoom * minf(0.135, (n - 1) * 0.015)
	var spacing := minf(152.0 * zoom, (arc_w - edge) / maxf(1.0, float(n - 1)))
	var draw_idx := 0
	for i in range(n):
		var cw := _hand_widgets[i]
		var norm := float(i) - float(n - 1) * 0.5
		var tx := center_x + norm * spacing - 77.0
		var ty := base_y + minf(9.0, norm * norm * 2.0)
		var trot := clampf(norm * 0.03, -0.135, 0.135)
		cw.base_scale = Vector2.ONE * zoom
		cw.arc_pos = Vector2(tx, ty)
		cw.arc_rot = trot
		cw.arc_z = i + 1
		cw.z_index = cw.arc_z

		# A pending deal reads its destination after the containers settle.
		if cw.mouse_filter == MOUSE_FILTER_IGNORE and cw.arc_tween and cw.arc_tween.get_total_elapsed_time() == 0:
			continue
		if cw.arc_tween:
			cw.arc_tween.kill()
		cw.mouse_filter = MOUSE_FILTER_STOP
		# Equal dictionaries may represent different copies of one card.
		if DisplayServer.get_name() != "headless" and _newly_drawn_cards.any(func(c): return is_same(c, cw.card_data)):
			cw.scale = Vector2.ZERO
			cw.mouse_filter = MOUSE_FILTER_IGNORE
			cw.arc_tween = cw.create_tween()
			cw.arc_tween.tween_callback(_deal_into_hand.bind(cw, draw_idx))
			draw_idx += 1
		else:
			cw.position = cw.arc_pos
			cw.rotation = cw.arc_rot
			cw.scale = cw.base_scale

func _hand_landing(cw: CardWidget) -> Vector2:
	return cw.arc_pos + cw.pivot_offset + ((cw.size * 0.5 - cw.pivot_offset) * cw.base_scale).rotated(cw.arc_rot)

func _deal_into_hand(cw: CardWidget, index: int) -> void:
	if cw.is_queued_for_deletion(): return
	var origin := _center(_draw_btn) - _hand_arc.global_position
	var landing := _hand_landing(cw)
	var delay := index * 0.038
	if _shuffle_flight and _shuffle_flight.is_running():
		delay += maxf(0.0, 0.26 - _shuffle_flight.get_total_elapsed_time())
	cw.scale = Vector2.ONE * 0.24
	cw.rotation = -0.38
	cw.arc_tween = Flight.fly(cw, origin, landing, 46, 0.29, cw.base_scale.x, cw.arc_rot, Color("ffda7a"), delay)
	cw.arc_tween.tween_callback(func():
		cw.position = cw.arc_pos
		cw.rotation = cw.arc_rot
		cw.scale = cw.base_scale
		cw.mouse_filter = MOUSE_FILTER_STOP
	)

func _update_arc_hover_spread() -> void:
	var n := _hand_widgets.size()
	var hov_i := _hand_widgets.find(_hovered_hand_widget)
	for i in range(n):
		var cw := _hand_widgets[i]
		if not is_instance_valid(cw):
			continue
		if cw.mouse_filter == MOUSE_FILTER_IGNORE: continue
		var target_pos := cw.arc_pos
		var target_rot := cw.arc_rot
		var target_scale := cw.base_scale
		if i == hov_i:
			target_pos = Vector2(cw.arc_pos.x, minf(cw.arc_pos.y - 12.0, _hand_arc.size.y - 240.0))
			target_rot = 0.0
			# Keep the enlarged card below the arena even at 720p.
			var max_zoom := (_hand_arc.size.y - 6.0) / CardWidget.BASE_SIZE.y
			target_scale = Vector2.ONE * clampf(max_zoom, cw.base_scale.x, cw.base_scale.x * 1.10)
			target_pos.y = maxf(target_pos.y, CardWidget.BASE_SIZE.y * (target_scale.y - 1.0))
			cw.z_index = 45
		else:
			cw.z_index = cw.arc_z
			if hov_i >= 0:
				var dist := i - hov_i
				var spacing := absf(cw.arc_pos.x - _hovered_hand_widget.arc_pos.x) / absf(dist)
				var room := clampf(CardWidget.BASE_SIZE.x * cw.base_scale.x - spacing + 16.0, 20.0, 46.0)
				var push := room / float(dist)
				# Keep the outside cards inside the hand when a neighbor lifts.
				var margin := (CardWidget.BASE_SIZE.x * (cw.base_scale.x - 1.0) * .5
					+ CardWidget.BASE_SIZE.y * cw.base_scale.y * absf(sin(cw.arc_rot)))
				target_pos.x = clampf(target_pos.x + push, margin, _hand_arc.size.x - CardWidget.BASE_SIZE.x - margin)
		if cw.arc_tween:
			cw.arc_tween.kill()
		var tw := cw.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		cw.arc_tween = tw
		tw.tween_property(cw, "position", target_pos, 0.11)
		tw.tween_property(cw, "rotation", target_rot, 0.11)
		tw.tween_property(cw, "scale", target_scale, 0.11)

func _wolf_refund(card: Dictionary) -> bool:
	match card.get("special"):
		"energy_if_pack": return player_view.get_status("pack") >= 4
		"energy_after_attack": return attacks_played_this_turn > 0
	return false

func _soar_cost(card: Dictionary) -> int:
	var stacks := player_view.get_status("soar")
	if stacks <= 0 or card.get("type") != "attack":
		return 0
	if card.get("special") == "soar_burst":
		return stacks
	return 1

func _twin_fangs_hint() -> String:
	var extra := player_view.get_status("twin_fangs")
	return "+%d replay%s" % [extra, "s" if extra > 1 else ""]

func _turn_hint(card: Dictionary) -> String:
	if card.get("type") == "attack" and player_view.get_status("twin_fangs") > 0:
		return "Twin Fangs · " + _twin_fangs_hint()
	if Flow.creates_bites(card):
		return "Next Bite · %d damage" % Flow.next_bite_damage(self)
	if card.has("damage_per_bite"):
		return "Bites played · %d" % Flow.bites_played(self)
	if card.has("dredge"):
		var pool := draw_pile.size() + exhaust_pile.size()
		return "Retrieve %d of %d cards" % [mini(11 - hand.size(), pool), pool]
	if card.has("return_bites"):
		return "Bites in Exhaust · %d" % Flow.exhausted_bites(self)
	if card.has("all_ants"): return "X = %d Ants" % player_view.get_status("ants")
	if Flow.is_x(card): return "X = %d Energy" % energy
	if card.has("replicate"): return "%d of 6 copies made" % int(_guardian_state.get("copies",{}).get(card.id,0))
	if card.has("play_top") and (run_state.has_relic("watchful_eye") or _guardian_state.has("reveal_top")) and not draw_pile.is_empty():
		return ("Play " if Flow.eligible(draw_pile.back()) and Flow.can_pay_ants(self, draw_pile.back()) else "Cannot play ") + GameData.get_card_display_name(draw_pile.back())
	if card.get("hero") == "duo":
		var hints := PackedStringArray()
		if card.get("fetch", false):
			var index := _fetch_index()
			if index < 0:
				hints.append("No Attack to Fetch.")
			else:
				var refund := "" if _fetched_this_turn() else " · +1 Energy"
				hints.append("Fetch → " + GameData.get_card_display_name(discard_pile[index]) + refund)
		if _is_partner_switch(card):
			if _trail_bond_ready():
				hints.append("First switch · +5 Block · Draw 1")
			if run_state.has_relic("tandem_bell") and not _starter_triggers.has("bell"):
				hints.append("Tandem Bell · +1 Energy")
			if card.has("relay_draw"): hints.append("Draw %d extra." % card.relay_draw)
		return "\n".join(hints)
	if card.get("special") == "trigger_pack":
		var hits := player_view.get_status("pack") * int(card.get("special_val", 1))
		return "Pack · %d hits for %d total damage." % [hits, 3 * hits]
	if card.has("climb"):
		var plays := int(_starter_triggers.get("climbs", 0)) + 1
		return "Dodge after play · %d%%" % FighterView.climb_chance(plays)
	if card.get("type") == "attack" and player_view.get_status("soar") > 0:
		var cost := _soar_cost(card)
		return "Spends %d Soar." % cost
	return ""

func _show_card_targets(card: Dictionary) -> void:
	player_view.set_aim_highlighted(card.get("target") == "self")
	var all_enemies: bool = card.get("target") == "all_enemies"
	for enemy in _living_enemies():
		enemy.set_aim_highlighted(all_enemies)
		if all_enemies: _attack_preview(card, enemy)

func _on_card_hovered(widget: CardWidget, hovered: bool) -> void:
	if widget not in _hand_widgets: return
	if hovered and not _targeting_arrow.active and _dragging_card.is_empty():
		_hovered_hand_widget = widget
		if widget.playable and not widget.transform_target: _show_card_targets(widget.card_data)
		_update_arc_hover_spread()
		_keyword_tooltip.show_for_card(widget, _hand_arc, 0, false, _turn_hint(widget.card_data))
	elif not hovered and _hovered_hand_widget == widget:
		_hovered_hand_widget = null
		if _dragging_card.is_empty() and not _targeting_arrow.active: _show_card_targets({})
		_update_arc_hover_spread()
		_keyword_tooltip.hide_tooltip()

func _hide_drag_source(widget: CardWidget) -> void:
	_drag_source_widget = widget
	widget.hide()

func _on_card_pressed(widget: CardWidget, pointer: Vector2) -> void:
	if input_blocked or _after_combo.is_valid() or _end_after_combo or not is_player_turn or combat_over or not widget.playable:
		return
	if Flow.pick(self) != "":
		if widget.transform_target and Flow.pick(self) == "transform_hand":
			_choose_card(_hand_widgets.find(widget))
		return
	_keyword_tooltip.hide_tooltip()
	_cancel_targeting()

	# Start grabbing / dragging this card!
	_dragging_card = widget.card_data
	_drag_start_pos = pointer
	_last_drag_x = _drag_start_pos.x
	_drag_moved = false
	_sticky_card_mode = false
	_aim_left_bottom = false
	_hide_drag_source(widget)

	_drag_ghost = CardWidget.new()
	_drag_ghost.hover_lift = false
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.pivot_offset = Vector2(77, 111)
	var living := _living_enemies()
	var single_t: FighterView = living[0] if living.size() == 1 else null
	_drag_ghost.setup(_dragging_card, _calc_card_damage(_dragging_card, single_t),
			_calc_card_block(_dragging_card), true, widget.conditional_active)
	_show_play_cost(_drag_ghost)
	_drag_ghost.set_selected(true)
	_drag_ghost.scale = Vector2(1.08, 1.08)
	_drag_ghost.position = widget.get_global_rect().position - _drag_layer.global_position
	_drag_layer.add_child(_drag_ghost)

	if _dragging_card.get("target") == "enemy":
		_set_enemies_targetable(true)
	else:
		_show_card_targets(_dragging_card)

# The hand is a rotated, overlapping fan. Hit-test in each card's local space
# and respect the top card even when a matching copy is underneath it.
func _ant_drop_slot(point: Vector2) -> int:
	if not _dragging_card.has("fuse"): return -1
	var top := -1
	for i in _hand_widgets.size():
		var widget := _hand_widgets[i]
		if not widget.visible or widget.mouse_filter == MOUSE_FILTER_IGNORE: continue
		if top >= 0 and widget.z_index <= _hand_widgets[top].z_index: continue
		var local := widget.get_global_transform().affine_inverse() * point
		if Rect2(Vector2.ZERO, widget.size).has_point(local): top = i
	return top

func _drag_pair(slot: int) -> Array:
	var source := _hand_widgets.find(_drag_source_widget)
	var pair := Flow.exact_pair(self, source, slot)
	if pair.is_empty() or not is_same(_dragging_card, hand[source]) or not is_same(_hand_widgets[slot].card_data, hand[slot]):
		return []
	return pair

func _preview_merge(slot: int) -> void:
	var result := Flow.fused(_dragging_card, hand[slot])
	var living := _living_enemies()
	var damage := _calc_card_damage(result, living[0] if living.size() == 1 else null)
	_merge_tip.add_theme_font_size_override("font_size", AudioManager.reading_size)
	_merge_tip.text = "%s  ·  %d Energy\n%s" % [GameData.get_card_display_name(result), result.cost,
			GameData.get_card_description(result, damage, _calc_card_block(result))]
	_merge_tip.reset_size()
	var center := _center(_hand_widgets[slot]).x
	var left := clampf(center - _merge_tip.size.x * 0.5, 12, size.x - _merge_tip.size.x - 12)
	_merge_tip.global_position = Vector2(left, _hand_arc.global_position.y - _merge_tip.size.y - 62).floor()

func _drop_on_hand(point: Vector2) -> bool:
	var slot := _ant_drop_slot(point)
	if slot < 0: return false
	var pair := _drag_pair(slot)
	_merge_selected(pair)
	return true

func _finish_card_drag(mpos: Vector2) -> void:
	if _dragging_card.is_empty():
		return
	var card := _dragging_card
	var src_widget := _drag_source_widget
	var released_at := _center(_drag_ghost)
	var moved := _drag_moved or mpos.distance_to(_drag_start_pos) > 12.0
	if moved and _drop_on_hand(mpos): return
	var vp := get_viewport_rect().size
	var in_play_zone := mpos.y < vp.y * 0.66
	var tgt_enemy := _enemy_at(mpos)

	if card.get("target") == "enemy":
		if moved:
			_clear_drag_visuals()
			if tgt_enemy != null and not tgt_enemy.dead:
				_cancel_targeting()
				_play_card(card, tgt_enemy, false, released_at)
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
				_play_card(card, null, false, released_at)
			else:
				_cancel_targeting()
				_refresh_all_ui()
		else:
			# Quick click & release on non-targeted card -> attach card to pointer!
			# Move into the play field and click once to drop & play, or return to bottom to cancel.
			_sticky_card_mode = true
			_aim_left_bottom = false
			_cancel_aim_btn.visible = true

func _clear_drag_visuals() -> void:
	_fusion.clear()
	_dragging_card = {}
	_sticky_card_mode = false
	_aim_left_bottom = false
	if _drag_source_widget != null and is_instance_valid(_drag_source_widget):
		_drag_source_widget.show()
	_drag_source_widget = null
	if _drag_ghost != null and is_instance_valid(_drag_ghost):
		_drag_ghost.hide()
		_drag_ghost.queue_free()
	_drag_ghost = null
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
	if Flow.pick(self) != "": return
	if _after_combo.is_valid() or _end_after_combo or not is_player_turn or combat_over:
		return
	if potion_idx < 0 or potion_idx >= run_state.potions.size():
		return
	var pdata: Dictionary = GameData.POTIONS[run_state.potions[potion_idx]]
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
	if _cancel_aim_btn: _cancel_aim_btn.hide()
	selected_card_widget = null
	pending_potion_idx = -1
	_hovered_enemy = null
	if player_view: player_view.set_aim_highlighted(false)
	if _targeting_arrow:
		_targeting_arrow.stop_aiming()
	_set_enemies_targetable(false)

# Accept the next play while the hero is mid-combo. Starting it immediately
# would flush the remaining contacts (including all their sounds) in one frame.
func _combo_active() -> bool:
	return _animate_solo() and player_view._rig.playing_combo()

func _process(delta: float) -> void:
	if not visible or input_blocked:
		return
	if (_after_combo.is_valid() or _end_after_combo) and is_player_turn and not combat_over and not _combo_active():
		if _after_combo.is_valid():
			var next := _after_combo
			_after_combo = Callable()
			next.call()
		elif _end_after_combo:
			_end_after_combo = false
			_on_end_turn_pressed()

	var mpos := _pointer_position
	var vp := get_viewport_rect().size

	# Handle active card dragging OR click-attached sticky card
	if not _dragging_card.is_empty() and _drag_ghost != null:
		if (_drag_moved or _sticky_card_mode) and _dragging_card.has("fuse"):
			var slot := _ant_drop_slot(mpos)
			if slot >= 0 and not _drag_pair(slot).is_empty():
				if not _fusion.visible:
					_targeting_arrow.stop_aiming()
					_hovered_enemy = null
					_set_enemies_targetable(false)
					player_view.set_aim_highlighted(false)
				if _previewed_slot != slot or not _fusion.visible:
					_previewed_slot = slot
					_preview_merge(slot)
				_fusion.highlight(_hand_widgets[slot], _drag_ghost, delta)
				_last_drag_x = mpos.x
				return
			if _fusion.visible:
				_fusion.clear()
				_drag_ghost.scale = Vector2.ONE * 1.08
				if _dragging_card.target == "enemy": _set_enemies_targetable(true)
				else: _show_card_targets(_dragging_card)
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
			# Aim from the play area, clear of both the hand and the first target.
			var center := _play_center() + _drag_layer.global_position
			var dock_pos := center - _drag_layer.global_position - CardWidget.BASE_SIZE * 0.5
			_drag_ghost.position = _drag_ghost.position.lerp(dock_pos, minf(1.0, delta * 18.0))
			_drag_ghost.rotation = lerpf(_drag_ghost.rotation, 0.0, minf(1.0, delta * 18.0))
			var arrow_origin := center + Vector2(0, -115)
			if not _targeting_arrow.active:
				_targeting_arrow.start_aiming(arrow_origin)
			else:
				_targeting_arrow.origin = arrow_origin - _targeting_arrow.global_position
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
			preview = _attack_preview(active_card, _hovered_enemy)
		elif pending_potion_idx >= 0 and pending_potion_idx < run_state.potions.size():
			var pid: String = run_state.potions[pending_potion_idx]
			if pid == "fire_potion": _hovered_enemy.set_damage_preview(20)
			preview = "20" if pid == "fire_potion" else GameData.POTIONS[pid]["name"]
	_targeting_arrow.update_aim(mpos, _hovered_enemy != null, preview)

func _attack_preview(card: Dictionary, enemy: FighterView) -> String:
	if not card.has("damage"):
		if card.has("block") or card.has("antivenom"): return "%d Block" % _calc_card_block(card, enemy)
		if not _predator_bonus(card, enemy).is_empty(): return "Combo"
		return GameData.get_card_display_name(card)
	var damage := _calc_hit_damage(card, enemy)
	var hits := energy if card.has("x_damage") else int(card.get("hits", 1))
	var first_bite := hits > 1 and _first_bite(card, enemy)
	enemy.set_damage_preview(damage * hits - (5 * (hits - 1) if first_bite else 0))
	var preview := str(damage) if hits == 1 else "%d × %d" % [damage, hits]
	if first_bite:
		preview = "%d + %d × %d" % [damage, damage - 5, hits - 1]
	if card.get("type") == "attack" and player_view.get_status("twin_fangs") > 0:
		preview += " " + _twin_fangs_hint()
	return preview

func _execute_potion(potion_idx: int, target: FighterView) -> void:
	if _fallen() or Flow.pick(self) != "": return
	if potion_idx < 0 or potion_idx >= run_state.potions.size():
		return
	if network and not network.hosting:
		network.request_action("potion", potion_idx, enemies.find(target))
		return
	if _combo_active():
		_after_combo = _execute_potion.bind(potion_idx, target)
		return
	if _animate_solo():
		player_view._rig.finish_contacts()
	var pid: String = run_state.potions[potion_idx]
	var session = leader.network if secondary else network
	if session: session.played(self, "potion", target)
	_entries.append(GameData.POTIONS[pid].name)
	run_state.remove_potion_at(potion_idx)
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
			_buff_player("strength", 2)
		"dexterity_potion":
			player_view.add_status("dexterity", 2)
		"poison_potion":
			if target:
				target.add_status("poison", 6)
				AudioManager.play("poison")
		"bleed_potion":
			for enemy in _living_enemies():
				_apply_debuff(enemy, "vulnerable", 2)
			AudioManager.play("debuff")
		"energy_potion":
			energy += 2
			_animate_energy_change(2)
		"swift_potion":
			_draw_cards(3)
		"healing_brew":
			_heal_player(15)
			run_state.hp = player_view.hp
			run_state.state_changed.emit()
			AudioManager.play("heal")
		"fear_potion":
			if target:
				target.add_status("vulnerable", 3)
				target.add_status("weak", 3)
				AudioManager.play("debuff")
	_check_combat_end()
	if not combat_over:
		_refresh_all_ui()

func _fetch_index() -> int:
	for i in range(discard_pile.size() - 1, -1, -1):
		if discard_pile[i].type == "attack":
			return i
	return -1

func _fetched_this_turn() -> bool:
	return _guardian_state.get("fetch_turn", -1) == turn_number

func _fetch_attack() -> void:
	var index := _fetch_index()
	if index < 0 or hand.size() >= 10:
		return
	var retrieved: Dictionary = discard_pile.pop_at(index)
	hand.append(retrieved)
	_newly_drawn_cards.append(retrieved)
	_entries.append("Fetched " + GameData.get_card_display_name(retrieved))
	AudioManager.play("card_draw")
	if not _fetched_this_turn():
		_guardian_state.fetch_turn = turn_number
		energy += 1
		_animate_energy_change(1)
		player_view.spawn_floating_text("Fetch +1 Energy", Color("72caff"))

func _trail_bond_ready() -> bool:
	return run_state.has_relic("trail_bond") and run_state.relic_counters.get("trail_bond", 0) == 0

func _is_partner_switch(card: Dictionary) -> bool:
	var partner: String = card.get("partner", "")
	return not last_partner.is_empty() and not partner.is_empty() and partner != last_partner

func _play_cost(card: Dictionary) -> int:
	if Flow.is_x(card): return energy
	if card.type == "power" and _guardian_state.has("free_power"): return 0
	var cost := int(card.get("cost",0))
	if card.type == "attack":
		return maxi(0, cost - player_view.get_status("prowl_discount") - player_view.get_status("boulder_discount"))
	return cost

func _show_play_cost(widget: CardWidget) -> void:
	var card := widget.card_data
	if Flow.is_x(card): return
	var cost := _play_cost(card)
	if card.has("ant_cost"):
		widget._ant_badge.set_count(card.ant_cost, Flow.can_pay_ants(self, card), card.has("all_ants"))
		if cost <= energy: widget._cost_label.add_theme_color_override("font_color", Color.WHITE)
	if cost < card.cost:
		widget._cost_label.text = str(cost)
		if cost <= energy: widget._cost_label.add_theme_color_override("font_color", Color("69ff91"))

func _discounted_attack(card: Dictionary) -> bool:
	return card.type == "attack" and not Flow.is_x(card) and _play_cost(card) < int(card.get("normal_cost",card.cost))

# These are per-play bonuses. Spending them once here keeps repeats, hits and
# targets from charging the next card or triggering extra draws.
func _consume_attack_setup(end_turn := false) -> int:
	if not end_turn:
		player_view.add_status("boulder_discount", -player_view.get_status("boulder_discount"))
	var repeats := player_view.get_status("twin_fangs")
	player_view.add_status("twin_fangs", -repeats)
	player_view.add_status("prowl_discount", -player_view.get_status("prowl_discount"))
	return repeats

func _can_play_card(card: Dictionary) -> bool:
	return (
		is_player_turn and not combat_over and Flow.pick(self) == "" and Flow.available(self,card) and not bool(card.get("unplayable", false))
		and Flow.can_pay_ants(self, card) and _play_cost(card) <= energy and int(card.get("health_cost", 0)) < player_view.hp
	)

# Count actual plays once, even if Oracle's Mirror repeats the effects.
func _card_gifts(kind: String) -> void:
	if cards_played_this_turn == 3 and run_state.has_relic("molten_anvil"):
		player_view.gain_block(6)
		run_state.trigger_relic("molten_anvil")
	if cards_played_this_turn == 5 and run_state.has_relic("rainbow_scarab"):
		energy += 1
		_draw_cards(1)
		run_state.trigger_relic("rainbow_scarab")
	match kind:
		"attack":
			if attacks_played_this_turn == 1 and run_state.has_relic("spotted_fang"):
				for enemy in _living_enemies():
					_apply_debuff(enemy, "poison", 2)
				run_state.trigger_relic("spotted_fang")
			if attacks_played_this_turn == 2 and run_state.has_relic("sparrow_whistle"):
				_draw_cards(1)
				run_state.trigger_relic("sparrow_whistle")
		"skill":
			_starter_triggers.skills = int(_starter_triggers.get("skills", 0)) + 1
			if _starter_triggers.skills == 1 and run_state.has_relic("granite_hoof"):
				player_view.gain_block(5)
				run_state.trigger_relic("granite_hoof")
			if _starter_triggers.skills == 2 and run_state.has_relic("falling_star"):
				var first := hand.size()
				_draw_cards(2)
				if hand.size() == first+2:
					hand[first].starlit = true
					hand[first+1].starlit = true
				run_state.trigger_relic("falling_star")
			if not _guardian_state.has("played_skill"):
				_guardian_state.played_skill = true
				if run_state.has_relic("reed_flute"):
					_buff_player("dexterity", 2)
					run_state.trigger_relic("reed_flute")
				if run_state.has_relic("copper_buckle"):
					player_view.gain_block(6)
					_draw_cards(1)
					run_state.trigger_relic("copper_buckle")
		"power":
			if not _starter_triggers.has("power"):
				_starter_triggers.power = true
				if run_state.has_relic("coal_scale"):
					player_view.gain_block(8)
					run_state.trigger_relic("coal_scale")
				if run_state.has_relic("amethyst_quill"):
					_draw_cards(1)
					run_state.trigger_relic("amethyst_quill")
				if run_state.has_relic("foxfire_wick"):
					energy += 1
					run_state.trigger_relic("foxfire_wick")
			if not _guardian_state.has("played_power"):
				_guardian_state.played_power = true
				if run_state.has_relic("silk_spindle"):
					energy += 2
					_draw_cards(2)
					run_state.trigger_relic("silk_spindle")

func _choose_fusion() -> void:
	var options := Flow.pairs(self)
	if options.size() < 2:
		_merge_from_menu()
		return
	_fuse_menu.clear()
	for slots in options:
		var result := Flow.fused(hand[slots[0]],hand[slots[1]])
		_fuse_menu.add_item("%s   →   %s   ·   %s" % [hand[slots[0]].name,GameData.get_card_display_name(result),GameData.get_card_description(result)],slots[0])
	_fuse_menu.reset_size()
	var rect := _fuse_btn.get_screen_transform().origin
	_fuse_menu.popup(Rect2i(Vector2i(rect) - Vector2i(_fuse_menu.size.x,0),_fuse_menu.size))

func _merge_from_menu(index := -1) -> void:
	_merge_selected(Flow.pair(self, index))

func _merge_selected(pair: Array) -> void:
	_cancel_targeting()
	if input_blocked or pair.is_empty(): return
	_keyword_tooltip.hide_tooltip()
	_fuse_pair(pair[0], pair[1])

func _fuse_pair(index := -1, second := -1) -> void:
	if not is_player_turn or combat_over or not Flow.pick(self).is_empty() or _after_combo.is_valid() or _end_after_combo: return
	var pair := Flow.pair(self,index) if second == -1 else Flow.exact_pair(self,index,second)
	if pair.is_empty(): return
	if network and not network.hosting and network.pending: return
	_cancel_targeting()
	if not secondary: _fusion_slot = pair[0]
	if network and not network.hosting:
		network.request_action("fuse_cards",pair[0],pair[1])
		return
	Flow.fuse(self,pair)

func _choose_card(index: int) -> void:
	if not is_player_turn or combat_over or Flow.pick(self).is_empty(): return
	if network and not network.hosting:
		network.request_action("pick", index, -1)
		return
	Flow.choose(self,index)

func _play_free(card: Dictionary) -> void:
	var living := _living_enemies()
	if living.is_empty() or combat_over or _fallen(): return
	var target: FighterView
	if card.target == "enemy":
		target = living[0]
		for enemy in living:
			if enemy.hp < target.hp: target = enemy
	# Resolve like a normal play without occupying a hand slot during draw.
	hand.append(card)
	_play_card(card,target,true)

func _hunts_vulnerable(card: Dictionary, target: FighterView) -> bool:
	if card.type != "attack": return false
	if card.target == "all_enemies":
		return enemies.any(func(e): return not e.dead and e.get_status("vulnerable") > 0)
	return target != null and not target.dead and target.get_status("vulnerable") > 0

func _play_card(card: Dictionary, target: FighterView, automatic := false, released_at := Vector2.ZERO) -> void:
	var cost := 0 if automatic else _play_cost(card)
	var hand_index := hand.find_custom(func(entry): return is_same(entry, card))
	if hand_index < 0 or not (Flow.can_pay_ants(self, card) if automatic else _can_play_card(card)):
		return
	var play_origin := released_at if released_at != Vector2.ZERO else _hand_origin(hand_index)
	if network and not network.hosting:
		if not network.pending:
			_guest_play_slot = hand_index
			_guest_play_origin = play_origin
		network.request_action("card", hand_index, enemies.find(target))
		return
	if not automatic and _combo_active():
		_after_combo = _play_card.bind(card, target, false, play_origin)
		if hand_index < _hand_widgets.size():
			_hand_widgets[hand_index].modulate = Color(1.2, 0.92, 0.55, 0.62)
		return
	energy -= cost
	if card.has("ant_cost"):
		var paid: int = player_view.get_status("ants") if card.has("all_ants") else card.ant_cost
		if card.has("all_ants"): card.ants_paid = paid
		player_view.add_status("ants", -paid)
		CombatVFX.march(self, player_view.get_impact_center(), paid, card.type == "skill")
	if Flow.is_x(card): card.x_paid = cost
	if cost > 0:
		_animate_energy_change(-cost)
	run_state.stats_cards_played += 1
	var title := GameData.get_card_display_name(card)
	var session = leader.network if secondary else network
	if session: session.played(self, card.type, target)
	var tally: Dictionary = run_state.report.plays
	tally[title] = tally.get(title, 0) + 1
	_entries.append(title + (" → " + target.display_name if target else ""))
	cards_played_this_turn += 1
	# A winning play can end combat before the next hand rebuild.
	if hand_index < _hand_widgets.size() and is_same(_hand_widgets[hand_index].card_data, card):
		_hand_widgets[hand_index].hide()
	hand.remove_at(hand_index)
	AudioManager.play("card_play")
	if card.has("health_cost"):
		_lose_hero_hp(int(card["health_cost"]))
		if int(card.health_cost) > 0:
			player_view.gain_block(player_view.get_status("blood_guard"))
			if not _starter_triggers.has("paid_hp"):
				_starter_triggers.paid_hp = true
				var strength := player_view.get_status("bloodlust")
				if strength > 0:
					_buff_player("strength", strength)
		run_state.hp = player_view.hp
		run_state.state_changed.emit()
	# Snapshot before damage or debuffs. A kill counts, but hits, echoes and targets never multiply the draw.
	var hunt_draw := player_view.get_status("hunt_draw")
	if hunt_draw > 0 and not _hunts_vulnerable(card,target): hunt_draw = 0
	var discounted := not automatic and _discounted_attack(card)
	var repeats := Blessings.before_play(self,card,target)
	if card.type == "skill":
		player_view.add_status("prowl_discount", player_view.get_status("prowl"))
	elif card.type == "attack":
		repeats += _consume_attack_setup()
		if discounted and not _starter_triggers.has("prowl_guard"):
			_starter_triggers.prowl_guard = true
			player_view.gain_block(player_view.get_status("prowl_guard"))
	Flow.spectral(self,card)
	Flow.empty(self)
	Blessings.refill(self)
	# A repeated Attack cannot activate its own Combo.
	_resolve_card_effects(card, target, false, repeats == 0)
	for i in repeats:
		if player_view.dead or _living_enemies().is_empty() or (target != null and target.dead): break
		_resolve_card_effects(card, target, true, i == repeats - 1)
	# Artifact powers the whole play, including echoes. Pay once after damage.
	if card.get("bonus_if") == "artifact" and player_view.get_status("artifact") > 0:
		player_view.add_status("artifact", -1)
	_guardian_state.erase("first_reed")
	if card.type == "skill" and run_state.has_relic("oracles_mirror") and not _guardian_state.has("mirror"):
		_guardian_state.mirror = true
		if not player_view.dead and not _living_enemies().is_empty():
			run_state.trigger_relic("oracles_mirror")
			_resolve_card_effects(card, target, true)
	if card.id == "shark_bite":
		Flow.grow_bites(self, card)
		var bite_heal := player_view.get_status("bite_heal")
		if bite_heal > 0 and not player_view.dead:
			_heal_player(bite_heal)
			run_state.hp = player_view.hp
			run_state.state_changed.emit()
	# Only the original play counts, even when the card resolves more than once.
	if card.has("fuse") and not _starter_triggers.has("colony_instinct"):
		var copies := player_view.get_status("colony_instinct")
		if copies > 0:
			_starter_triggers.colony_instinct = true
			for i in mini(copies, 10 - hand.size()):
				var copy := card.duplicate(true)
				hand.append(copy)
				_newly_drawn_cards.append(copy)
	if discounted: hunt_draw += player_view.get_status("prowl_draw")
	if hunt_draw > 0 and not player_view.dead: _draw_cards(hunt_draw)
	_card_gifts(card.type)
	Blessings.Cards.grow(self,card)
	if _guardian_state.erase("draw_stars"):
		_draw_cards(2)
		run_state.trigger_relic("sun_star")
	Blessings.refill(self)

	card.erase("x_paid")
	card.erase("ants_paid")
	if card.has("grow_damage"): card.damage += card.grow_damage
	var free_plays: Array = _guardian_state.get("free_plays",[])
	_guardian_state.erase("free_plays")
	for next in free_plays:
		if combat_over or _living_enemies().is_empty(): break
		# A repeated top-deck effect may have queued more than we can afford.
		if not Flow.can_pay_ants(self, next):
			draw_pile.append(next)
			continue
		_play_free(next)
	Flow.trim(self)

	# Destination pile + flight animation
	if card.get("type") == "power":
		_animate_card_power(card, play_origin)
	elif card.get("exhaust", false) or card.has("replayed"):
		Flow.exhaust(self,card)
		_animate_card_exhaust(card, play_origin)
	else:
		# Replays resolve the same form. Evolve the discarded copy once per play.
		if card.has("shed"):
			discard_pile.append(Rivercoil.evolved(card))
			_on_shed(1)
		else:
			discard_pile.append(card)
		_animate_card_discard(card, play_origin)

	_check_combat_end()
	if not combat_over:
		_refresh_all_ui()

func _shed_forms(piles: Array) -> void:
	var count := 0
	for pile in piles:
		for i in pile.size():
			if pile[i].has("shed"):
				pile[i] = Rivercoil.evolved(pile[i])
				count += 1
	if count > 0: _on_shed(count)

func _on_shed(count: int) -> void:
	player_view.play_shed()
	var guard := player_view.get_status("shed_guard")
	if run_state.has_relic("opal_husk"):
		guard += 3
		run_state.trigger_relic("opal_husk")
	player_view.gain_block(guard * count)

func _animate_solo() -> bool:
	return not network and not secondary and DisplayServer.get_name() != "headless" \
		and player_view != null and player_view._rig != null and player_view._rig.motion != null

func _hero_strike(card: Dictionary, target: FighterView) -> FighterRig:
	var rig := player_view._rig
	var victim := target
	if victim == null:
		for enemy in enemies:
			if not enemy.dead:
				victim = enemy
				break
	var distance := 64.0
	if victim:
		var gap := victim.get_impact_center().x - rig.global_position.x - rig.size.x
		distance = clampf(gap - 28.0, 32.0, 430.0)
	rig.play_strike(card, distance)
	return rig

func _hero_impact(enemy: FighterView, beat: int, damage: int, sound: bool, killed: bool) -> void:
	if not is_instance_valid(enemy):
		return
	var swing := player_view._rig.motion
	var strong := swing.heavy or damage >= 12
	var upward := swing.upswing(beat)
	# The return cut starts by the jaw, above the low end of the downward rake.
	var center := enemy._rig.get_global_rect().get_center() + Vector2(-21, -16 if upward else 19)
	CombatVFX.hero_hit(self, center, upward, strong, damage == 0, swing.bite, swing.effect, swing.accent)
	if swing.poisons and not killed:
		CombatVFX.spawn_on(self, center, "poison", Color(0.32, 0.95, 0.36))
	if sound and damage > 0:
		if strong and swing.hits == 1:
			AudioManager.play("heavy_hit")
		else:
			AudioManager.play("tiger_up" if upward else "tiger_down", 0.025)
		if strong:
			_shake_arena(6.0)
	if killed:
		_finish_effect(enemy)

func _resolve_card_effects(card: Dictionary, target: FighterView, repeated := false, record_attack := true) -> void:
	# Evaluate Combo before this attack changes the target history.
	var bonus := _predator_bonus(card, target)
	var combo_active := card.has("combo") and not bonus.is_empty()
	if _animate_solo() and not repeated:
		player_view._rig.finish_contacts()
	if card.get("slash", false) and run_state.slash_active() and is_instance_valid(_cub_view):
		if card.has("slash_heal"):
			_cub_view.heal_hp(card.slash_heal)
			run_state.cub_hp = _cub_view.hp
			run_state.state_changed.emit()
		elif card.has("damage"):
			_cub_view.play_attack_lunge(1.0)
	var switched := _is_partner_switch(card)
	if switched and not repeated and run_state.has_relic("tandem_bell") and not _starter_triggers.has("bell"):
		_starter_triggers.bell = true
		energy += 1
		run_state.trigger_relic("tandem_bell")
	if switched and not repeated and _trail_bond_ready():
		run_state.set_relic_counter("trail_bond", 1)
		player_view.gain_block(5)
		run_state.trigger_relic("trail_bond")
		_draw_cards(1)

	if card.get("target") == "all_enemies" and card.type == "attack" and run_state.has_relic("storm_plume") and not _starter_triggers.has("gale"):
		_starter_triggers.gale = true
		player_view.gain_block(4)
		run_state.trigger_relic("storm_plume")
	if not repeated and run_state.has_relic("storm_plume"):
		run_state.set_relic_counter("storm_plume", cards_played_this_turn % 3)
		if cards_played_this_turn % 3 == 0:
			run_state.trigger_relic("storm_plume")
			for e in _living_enemies():
				e.receive_damage(4)
				CombatVFX.spawn_on(self, e.get_impact_center(), "dagger", Color(0.36, 0.84, 1.0))

	var strike: FighterRig
	var is_attack: bool = (card.get("type") == "attack")
	if _animate_solo() and not repeated and not is_attack:
		player_view._rig.motion.set_card(card)
		if card.get("id") == "primal_roar" or not card.has("block"):
			player_view.play_roar_anim()
		else:
			player_view._rig.play_defend()
	if is_attack and not repeated:
		# Rapid attacks check how many attacks preceded this one, just like the preview.
		var attack_number := attacks_played_this_turn + 1
		if attack_number == 1 and run_state.has_relic("echo_shell"):
			player_view.gain_block(3)
			run_state.trigger_relic("echo_shell")
		if _animate_solo() and not card.get("slash", false):
			strike = _hero_strike(card, target)
		else:
			player_view.play_attack_lunge(1.0)
		if run_state.has_relic("bone_talisman"):
			run_state.set_relic_counter("bone_talisman", attack_number % 3)
			if attack_number % 3 == 0:
				player_view.gain_block(6)
				run_state.trigger_relic("bone_talisman")
		if run_state.has_relic("lunar_fang"):
			run_state.set_relic_counter("lunar_fang", attack_number % 2)
			if attack_number % 2 == 0:
				player_view.gain_block(2)
				run_state.trigger_relic("lunar_fang")

	# Block
	if card.has("block") or card.has("antivenom"):
		var blk := _calc_card_block(card, target)
		player_view.gain_block(blk)
		AudioManager.play("block")
	if card.get("id") == "wind_feather":
		player_view.gain_block(player_view.get_status("feather_guard"))

	# Heal
	var heal_amount := int(card.get("heal", 0)) + int(bonus.get("heal", 0))
	if card.get("special") == "heal_from_exhaust":
		heal_amount += mini(exhaust_pile.size() * 2, int(card["special_val"]))
	if heal_amount > 0:
		_heal_player(heal_amount)
		run_state.hp = player_view.hp
		run_state.state_changed.emit()
		AudioManager.play("heal")

	# Climb (Chimpanzee canopy dodge!)
	if card.has("climb"):
		var climbs := int(_starter_triggers.get("climbs", 0))
		if not repeated:
			climbs += 1
			_starter_triggers.climbs = climbs
		player_view.add_climb(int(card["climb"]), climbs)
		if not repeated and climbs == 1 and run_state.has_relic("vine_knot"):
			player_view.gain_block(5)
			run_state.trigger_relic("vine_knot")
		CombatVFX.spawn_on(self, player_view.get_impact_center(), "roar", Color(0.32, 0.96, 0.62))
		AudioManager.play("buff")

	# Damage
	var struck := _living_enemies().size() if card.get("id") == "tidal_rush" else 0
	if card.has("damage"):
		var hits: int = int(card.get("x_paid",energy)) if card.has("x_damage") else int(card.get("hits", 1))
		# Schedule replays after the original impacts. Combat still resolves
		# synchronously, just like the separate hits of a multi-hit Attack.
		var first_beat := 0
		if repeated and is_attack and hits > 0 and _animate_solo() and not card.get("slash", false):
			strike = player_view._rig
			first_beat = strike.motion.hits
			strike.set_strike_hits(first_beat + hits)
		var targets: Array = _living_enemies() if card.get("target") == "all_enemies" else ([target] if target != null else [])
		var bonuses := {}
		for t in targets:
			bonuses[t] = _predator_bonus(card, t)
			if card.has("combo") and not bonuses[t].is_empty():
				combo_active = true
		var bit := false
		for beat in range(first_beat, first_beat + hits):
			for t in targets:
				if t.dead:
					continue
				var dmg := _calc_hit_damage(card, t, bonuses[t])
				if _first_bite(card, t):
					if not _guardian_state.has("bitten"): _guardian_state.bitten = []
					_guardian_state.bitten.append(enemies.find(t))
					bit = true
				var hit := mini(t.hp, maxi(0, dmg - t.block))
				run_state.report.best = maxi(int(run_state.report.best), hit)
				_entries.append("Hit %s for %d" % [t.display_name, hit])
				var dealt: int = int(t.receive_damage(dmg, false, strike, beat))
				run_state.stats_damage_dealt += dealt
				if t.dead and card.has("fatal_hp"):
					_award_max_hp(card.fatal_hp, card.name, strike, beat)
				if strike:
					strike.at_contact(beat, _hero_impact.bind(t, beat, dealt, t == targets[0], t.dead))
					if t.dead and targets.size() == 1:
						strike.set_strike_hits(beat + 1)
				else:
					var fx_kind := "dagger" if run_state.hero_id in ["chimp", "eagle"] else "claw"
					var fx_col := Color(0.74, 0.58, 1.0) if run_state.hero_id == "wolf" else (Color(0.22, 0.78, 0.94) if run_state.hero_id == "shark" else (Color(0.36, 0.84, 1.0) if run_state.hero_id == "eagle" else (Color(0.32, 0.96, 0.58) if run_state.hero_id == "chimp" else Color(1.0, 0.52, 0.16))))
					CombatVFX.spawn_on(self, t.get_impact_center(), fx_kind, fx_col)
					if dmg >= 12:
						_shake_arena(7.0)
					AudioManager.play("slash" if dmg < 14 else "heavy_hit")
				# Enemy Thorns retaliation
				if not t.dead and t.get_status("thorns") > 0:
					_receive_party_damage(t.get_status("thorns"), false, t.display_name + " · Thorns")

		if bit:
			run_state.trigger_relic("serrated_tooth")
		if is_attack and record_attack and run_state.hero_id == "tiger":
			if not _starter_triggers.has("combo_targets"): _starter_triggers.combo_targets = []
			for enemy in targets:
				var slot := enemies.find(enemy)
				if slot not in _starter_triggers.combo_targets:
					_starter_triggers.combo_targets.append(slot)

	if is_attack and not repeated:
		attacks_played_this_turn += 1
		_guardian_state.attacks = int(_guardian_state.get("attacks", 0)) + 1
		if _guardian_state.attacks == 1 and run_state.has_relic("stampede_horn"):
			energy += 1
			run_state.trigger_relic("stampede_horn")

	if card.get("cleanse", false):
		for status in Rivercoil.CLEANSE:
			player_view.add_status(status, -player_view.get_status(status))
		player_view.play_shed("Cleansed")
	if card.has("advance"):
		var piles := [hand]
		if card.advance == "all":
			piles.append_array([draw_pile, discard_pile, _guardian_state.get("reserve", [])])
		_shed_forms(piles)
	if card.has("constrict"):
		for foe in _living_enemies():
			if foe == target or card.target == "all_enemies":
				_apply_debuff(foe, "constrict", card.constrict)

	# Special effects
	if card.get("special") == "climb_counter" and player_view.get_status("climb_counter") == 0:
		player_view.add_status("climb_counter", 4)
	if card.get("special") == "energy_if_soar" and player_view.get_status("soar") > 0:
		energy += 1
		_animate_energy_change(1)
	# Spend once after all hits and any energy refund, before gaining new Soar.
	if is_attack and not repeated:
		player_view.add_status("soar", -_soar_cost(card))
	if card.get("special") == "energy_if_submerged" and player_view.get_status("submerge") > 0:
		energy += 1
		_animate_energy_change(1)
	if _wolf_refund(card):
		energy += 1
		_animate_energy_change(1)
	if card.get("special") == "trigger_pack":
		_trigger_pack_attacks(int(card.get("special_val", 1)))
	if card.get("special") == "multiply_poison" and target != null and not target.dead:
		var mult: int = int(card.get("special_val", 2))
		var cur_p: int = target.get_status("poison")
		if cur_p > 0:
			target.add_status("poison", cur_p * (mult - 1))
			AudioManager.play("poison")

	# Contagion copies only printed single-target Poison. Each recipient
	# checks Artifact separately, even when the original target died.
	if card.get("target") == "enemy" and card.get("debuffs", {}).has("poison") and player_view.get_status("contagion") > 0:
		for foe in _living_enemies():
			if foe != target: _apply_debuff(foe, "poison", card.debuffs.poison)
	# Debuffs to enemy/all
	if card.has("debuffs"):
		var targets: Array = _living_enemies() if card.get("target") == "all_enemies" else ([target] if target != null else [])
		for t in targets:
			if t.dead:
				continue
			for dk in card["debuffs"].keys():
				_apply_debuff(t, dk, int(card["debuffs"][dk]))
			if card["debuffs"].has("poison"):
				if not strike:
					CombatVFX.spawn_on(self, t.get_impact_center(), "poison", Color(0.32, 0.95, 0.36))
			elif not strike:
				CombatVFX.spawn_on(self, t.get_impact_center(), "roar", Color(0.78, 0.45, 0.96))
		if not strike:
			AudioManager.play("poison" if card["debuffs"].has("poison") else "debuff")

	# Buffs to self
	if card.has("buffs"):
		if not _animate_solo():
			player_view.play_roar_anim()
		CombatVFX.spawn_on(self, player_view.get_impact_center(), "roar", UITheme.COL_GOLD)
		for bk in card["buffs"].keys():
			_buff_player(bk, int(card["buffs"][bk]))
		AudioManager.play("buff")

	# Self debuffs
	if card.has("self_debuffs"):
		for sk in card["self_debuffs"].keys():
			player_view.add_status(sk, int(card["self_debuffs"][sk]))

	# Energy / Draw / Add cards
	var ge := int(card.get("gain_energy", 0)) + int(bonus.get("energy", 0))
	if ge > 0:
		energy += ge
		_animate_energy_change(ge)
	if card.get("fetch", false):
		_fetch_attack()
	var drawn_at := hand.size()
	var draw_count := int(card.get("draw", 0)) + int(bonus.get("draw", 0))
	if combo_active and not repeated:
		player_view.gain_block(player_view.get_status("unstoppable"))
	if combo_active and run_state.has_relic("ember_talon") and not _starter_triggers.has("claw"):
		_starter_triggers.claw = true
		draw_count += 1
		run_state.trigger_relic("ember_talon")
	if switched:
		draw_count += int(card.get("relay_draw", 0))
	if draw_count > 0:
		_draw_cards(draw_count)
	if card.has("giver"):
		Blessings.resolve(self,card,target,drawn_at,struck)
	if card.has("add_cards"):
		for cid in card["add_cards"]:
			if hand.size() >= 10: break
			Compendium.mark_card(cid)
			hand.append(GameData.make_card_instance(cid, false))
	Flow.effects(self,card,target)
	_finish_reshuffle()
	if card.has("partner"):
		last_partner = card["partner"]

	# Thousand Cuts power
	if player_view.get_status("thousand_cuts") > 0:
		var cut_dmg := player_view.get_status("thousand_cuts")
		for e in _living_enemies():
			e.receive_damage(cut_dmg)

func _resolve_shell() -> void:
	var plates := player_view.get_status("plating")
	if plates > 0:
		player_view.gain_block(plates)
		player_view.add_status("plating", -1)
	if player_view.get_status("momentum") > 0:
		player_view.add_status("momentum", -1)

func _resolve_soar() -> void:
	if player_view.get_status("soar") > 0:
		player_view.gain_block(mini(5, player_view.get_status("soar")))

func _on_end_turn_pressed() -> void:
	if combat_over or Flow.pick(self) != "" or not (is_player_turn or turn_ready):
		return
	if _combo_active() or _after_combo.is_valid():
		_end_after_combo = true
		_cancel_targeting()
		_end_turn_btn.disabled = true
		return
	if network and not network.hosting:
		network.request_action("cancel_end" if turn_ready else "end", -1, -1)
		return
	var host := leader if secondary else self
	turn_ready = not turn_ready
	is_player_turn = not turn_ready
	if not secondary:
		_cancel_targeting()
		_keyword_tooltip.hide_tooltip()
		AudioManager.play("click")
	# The host accepts cancellations until the last player commits. Clear
	# readiness for everyone synchronously before any end-of-turn effects.
	if not host._party_ready():
		_refresh_all_ui()
		return
	host._end_party_turn()

func _fallen() -> bool:
	return player_view.dead or player_view.hp <= 0

func _party_ready() -> bool:
	return (turn_ready or _fallen()) and teammates.all(func(m): return m.turn_ready or m._fallen())

func _end_party_turn() -> void:
	var party := ([self] + teammates).filter(func(m): return not m._fallen())
	for member in party:
		member.turn_ready = false
	for member in party:
		member._commit_end_turn()
		if combat_over: return
	# Burn can drop a hero during cleanup. The host may be spectating.
	party = party.filter(func(m): return not m._fallen())
	if party[0].turn_number == 1:
		var sources := party.filter(func(m): return m.run_state.has_relic("second_sunrise"))
		if not sources.is_empty():
			for owner in sources: owner.run_state.trigger_relic("second_sunrise")
			_clear_scent()
			for member in party:
				if combat_over: break
				member._start_player_turn(true)
			return
	_run_enemy_turns()

func _commit_end_turn() -> void:
	_consume_attack_setup(true)
	var pact := player_view.get_status("blood_pact")
	if pact > 0 and _starter_triggers.has("paid_hp") and not player_view.dead:
		_heal_player(pact)
		run_state.hp = player_view.hp
		run_state.state_changed.emit()
	# Shelved cards still take all normal end-of-turn effects.
	hand.append_array(_guardian_state.get("reserve",[]))
	var retained := []
	var ethereal: Array[Dictionary] = []
	for held in hand: held.erase("starlit")
	if energy > 0 and run_state.has_relic("resting_stone"):
		player_view.gain_block(3 * energy)
		run_state.trigger_relic("resting_stone")
	# End-of-turn hand effects (Burn, Ethereal) & animated discard/exhaust of remaining hand
	for i in range(hand.size()):
		var card: Dictionary = hand[i]
		var origin := _hand_origin(i)
		if card.has("end_turn_damage"):
			_receive_party_damage(int(card["end_turn_damage"]), false, card.name)
			if _fallen():
				_check_combat_end()
				return
		if card.get("ethereal", false):
			ethereal.append(card)
			_animate_card_exhaust(card, origin, float(i) * 0.05)
		elif card.get("retain",false) and retained.size() < 10:
			if card.has("retain_gain"): card.damage += card.retain_gain
			retained.append(card)
		else:
			discard_pile.append(card)
			_animate_card_discard(card, origin, float(i) * 0.045)
	hand.assign(retained)
	for card in ethereal:
		Flow.exhaust(self,card)
	_guardian_state.erase("reserve")
	Blessings.end_turn(self)

	if player_view.get_status("pack") > 0:
		_trigger_pack_attacks(1)
	_resolve_soar()
	_resolve_shell()

	player_view.decay_debuffs(["weak", "frail"])
	_refresh_all_ui()
	_check_combat_end()

func _trigger_pack_attacks(times: int = 1) -> void:
	var stacks := player_view.get_status("pack")
	if stacks <= 0:
		return
	for _t in range(times):
		for _s in range(stacks):
			var alive := _living_enemies()
			if alive.is_empty():
				return
			var tgt: FighterView = alive[run_state.rng.randi() % alive.size()]
			var dealt: int = int(tgt.receive_damage(3))
			run_state.stats_damage_dealt += dealt
			CombatVFX.spawn_on(self, tgt.get_impact_center(), "claw", Color(0.76, 0.60, 1.0))
	AudioManager.play("slash")
	_check_combat_end()

func _lose_hero_hp(amount: int) -> void:
	var before := player_view.hp
	if amount > 0 and turn_number == 1: _guardian_state.hurt_first = true
	if amount >= before and before > 0 and run_state.has_relic("phoenix") and not run_state.relic_counters.has("phoenix"):
		run_state.set_relic_counter("phoenix",1)
		player_view.receive_damage(before-1,true)
		player_view.heal_hp(ceili(player_view.max_hp*0.30)-1)
		player_view.spawn_floating_text("Phoenix Rising",UITheme.COL_GOLD)
		run_state.trigger_relic("phoenix")
	else:
		player_view.receive_damage(amount, true)
	if player_view.dead or player_view.hp >= before:
		return
	if run_state.has_relic("heart_of_the_herd"):
		var lost := int(_guardian_state.get("lost", 0)) + before - player_view.hp
		_guardian_state.lost = lost % 15
		if lost >= 15:
			_buff_player("strength", floori(lost / 15.0))
			run_state.trigger_relic("heart_of_the_herd")
	if run_state.has_relic("last_stand") and not _guardian_state.has("stand") and player_view.hp * 4 < player_view.max_hp:
		_guardian_state.stand = true
		player_view.gain_block(25)
		run_state.trigger_relic("last_stand")

func _receive_party_damage(amount: int, pierce_block: bool = false, source: String = "Attack") -> FighterView:
	# Spend shared Block once, then Slash's HP, then the hero's HP.
	var absorbed := 0 if pierce_block else mini(amount, player_view.block)
	if absorbed > 0:
		run_state.report.blocked += absorbed
		player_view.receive_damage(absorbed)
		amount -= absorbed
		_entries.append("%s · Blocked %d" % [source, absorbed])
	if run_state.cub_hp > 0 and is_instance_valid(_cub_view):
		var taken := mini(amount, run_state.cub_hp)
		if taken > 0:
			_entries.append("%s → Slash · %d" % [source, taken])
			_cub_view.receive_damage(taken, true)
			run_state.cub_hp = _cub_view.hp
			amount -= taken
		if amount == 0:
			run_state.state_changed.emit()
			return _cub_view
	if amount > 0:
		_entries.append("%s → Hero · %d" % [source, amount])
		_lose_hero_hp(amount)
	if player_view.dead and not run_state.report.cause:
		run_state.report.cause = source
	run_state.hp = player_view.hp
	run_state.state_changed.emit()
	return player_view

func _counter_climb_dodge(attacker: FighterView) -> bool:
	var damage := player_view.get_status("climb_counter")
	if damage <= 0 or _climb_counter_used:
		return false
	_climb_counter_used = true
	attacker.receive_damage(damage)
	_check_combat_end()
	return attacker.dead

func _clear_scent() -> void:
	# Scent belongs to the shared target until every player has committed.
	for enemy in enemies:
		enemy.add_status("scent", -enemy.get_status("scent"))

# Sample once at setup and after each full enemy turn. Only a new HP low
# counts, so healing and taking the same damage cannot reset the clock.
func _track_round_progress() -> void:
	var party := [self] + teammates
	var hp: Array[int] = []
	for member in party:
		hp.append(member.player_view.hp)
		hp.append(member.run_state.cub_hp)
	for enemy in enemies:
		hp.append(enemy.hp + enemy.get_reserve_hp())
	var lows: Array = _guardian_state.get("hp_lows", [])
	if lows.size() != hp.size():
		_guardian_state.hp_lows = hp
		return
	var rounds := int(_guardian_state.get("stalled_rounds", 0)) + 1
	for i in hp.size():
		if hp[i] < lows[i]:
			lows[i] = hp[i]
			rounds = 0
	for member in party:
		member._guardian_state.stalled_rounds = rounds
		if rounds >= STALEMATE_ROUNDS:
			member._entries.append("Stalemate · enemies gain 1 Ritual")
	# Stacking Ritual eventually outpaces even Sun Vessel + Resting Stone.
	if rounds >= STALEMATE_ROUNDS:
		for enemy in _living_enemies():
			enemy.add_status("ritual", 1)

func _run_enemy_turns() -> void:
	_clear_scent()
	var generation := _combat_generation
	var vulnerable_members := teammates.filter(func(member): return member.player_view.get_status("vulnerable") > 0)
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
			if not ([self] + teammates).any(func(m): return not m._fallen() and m.player_view.get_status("emerald_moon") > 0):
				e.add_status("poison", -1)
			_check_combat_end()
			if combat_over or e.dead:
				await get_tree().create_timer(0.22).timeout
				if generation != _combat_generation:
					return
				continue
		if e.get_status("ritual") > 0:
			e.add_status("strength", e.get_status("ritual"))

		if e.block > 0:
			e.block = 0
			e.update_ui()
		e.gain_block(e.get_status("metallicize"))
		var intent: Dictionary = e.current_intent
		var mtype: String = str(intent.get("type", "attack"))
		_entries.append(e.display_name + " · " + str(intent.get("label", mtype)))

		if intent.has("block"):
			e.gain_block(int(intent["block"]))
			AudioManager.play("block")
		if intent.has("buffs"):
			e.play_roar_anim()
			CombatVFX.spawn_on(self, e.get_impact_center(), "roar", Color(0.96, 0.62, 0.22))
			for bk in intent["buffs"].keys():
				e.add_status(bk, int(intent["buffs"][bk]))
			AudioManager.play("buff")
		for member in [self] + teammates:
			if e.dead or combat_over:
				break
			if member._fallen(): continue
			await member._resolve_intent(e, intent, mtype, member._combat_generation)
			if generation != _combat_generation:
				return

		# Every seat receives the same reduction. Consume it after the whole attack.
		if intent.has("damage"): e.add_status("constrict", -e.get_status("constrict"))
		if not e.dead:
			e.decay_debuffs()
			e.pick_next_intent()
		await get_tree().create_timer(0.32).timeout
		if generation != _combat_generation:
			return

	if not combat_over:
		_track_round_progress()
		for member in [self] + teammates:
			if combat_over:
				break
			if member._fallen(): continue
			if (member == self and vulnerable_at_start) or member in vulnerable_members:
				member.player_view.decay_debuffs(["vulnerable"])
			member.player_view.decay_debuffs(["climb", "submerge"])
			member._start_player_turn()

func _resolve_intent(e: FighterView, intent: Dictionary, mtype: String, generation: int) -> void:
	var counter_killed_attacker := false
	var reduction := e.get_status("constrict")
	if intent.has("damage"):
		var hits: int = int(intent.get("hits", 1))
		for _h in range(hits):
			if combat_over or (network != null and e.dead):
				break
			e.play_attack_lunge(-1.0)
			if _animate_solo():
				# The standard enemy motion reaches its apex 58% through its lunge.
				await get_tree().create_timer(0.42 * 0.58).timeout
				if generation != _combat_generation or combat_over or e.dead:
					return
			# Check Chimpanzee Climb dodge chance when hero is targeted!
			if run_state.cub_hp == 0 and player_view.get_status("climb") > 0 and player_view.climb_dodge_pct > 0 and run_state.rng.randf() * 100.0 < float(player_view.climb_dodge_pct):
				_entries.append("Dodged " + e.display_name)
				player_view.spawn_floating_text("DODGED! (Climb)", Color(0.36, 0.98, 0.66))
				if player_view._rig and player_view._rig.motion:
					player_view._rig.play_dodge()
				AudioManager.play("card_play")
				if _counter_climb_dodge(e):
					counter_killed_attacker = true
					break
				if hits > 1:
					await get_tree().create_timer(0.18).timeout
					if generation != _combat_generation:
						return
				continue
			var hero_vulnerable := run_state.cub_hp == 0 and player_view.get_status("vulnerable") > 0
			var dmg := e.calc_intent_damage(hero_vulnerable, 0, run_state.cub_hp == 0 and player_view.get_status("hunt_guard") > 0)
			if run_state.cub_hp == 0 and player_view.get_status("submerge") > 0:
				dmg = FighterView.submerged_damage(dmg)
				player_view.spawn_floating_text("Submerged! -25%", Color(0.26, 0.84, 0.98))
			var prevented := mini(dmg, reduction)
			reduction -= prevented
			dmg -= prevented
			# Snapshot before spending Block. Count only real incoming hits, even with Slash.
			var biteback := player_view.get_status("biteback") if dmg > 0 and player_view.block >= dmg else 0
			var guarded := _animate_solo() and run_state.cub_hp == 0 and player_view.block >= dmg
			var defender := _receive_party_damage(dmg, false, e.display_name + " · " + str(intent.get("label", "Attack")))
			if guarded:
				CombatVFX.hero_hit(self, player_view.get_impact_center(), false, false, true, false)
			else:
				CombatVFX.spawn_on(self, defender.get_impact_center(), "claw", Color(0.98, 0.28, 0.22))
				if dmg >= 10:
					_shake_arena(6.5)
				if _animate_solo() and hits > 1 and dmg < 12:
					AudioManager.play("tiger_down" if _h % 2 == 0 else "tiger_up")
				else:
					AudioManager.play("heavy_hit" if dmg >= 12 else "slash")
			if biteback > 0 and not e.dead:
				player_view.add_status("biteback", -biteback)
				player_view.spawn_floating_text("Biteback!", Color("ffba52"))
				var dealt := e.receive_damage(biteback)
				run_state.stats_damage_dealt += dealt
				_entries.append("Biteback → %s · %d" % [e.display_name, dealt])
				counter_killed_attacker = e.dead
			if defender == player_view and player_view.get_status("thorns") > 0 and not e.dead:
				e.receive_damage(player_view.get_status("thorns"))
			_check_combat_end()
			if _fallen() or counter_killed_attacker: return
			if hits > 1:
				var recovery := 0.29 if _animate_solo() and _h + 1 < hits else 0.18
				await get_tree().create_timer(recovery).timeout
				if generation != _combat_generation:
					return
	if counter_killed_attacker:
		return
	if intent.has("debuffs") and not combat_over:
		for dk in intent["debuffs"].keys():
			player_view.add_status(dk, int(intent["debuffs"][dk]))
		AudioManager.play("debuff")
	if mtype == "attack_status" and intent.has("status_card") and not combat_over:
		Compendium.mark_card(intent["status_card"])
		discard_pile.append(GameData.make_card_instance(intent["status_card"], false))
		player_view.spawn_floating_text("+%s!" % GameData.CARDS[intent["status_card"]]["name"], Color(0.95, 0.45, 0.35))

func _sit_out() -> void:
	_guardian_state.fallen = true
	_guardian_state.erase("choices")
	is_player_turn = false
	turn_ready = false
	energy = 0
	hand.clear()
	run_state.hp = 0
	if not secondary:
		_cancel_targeting()
		_refresh_all_ui()
		_show_turn_banner("FALLEN")

func _check_combat_end() -> void:
	if secondary:
		leader._check_combat_end()
		return
	if combat_over:
		return
	var generation := _combat_generation
	if _fallen() and teammates.all(func(member): return member._fallen()):
		for member in teammates:
			member.combat_over = true
			member.is_player_turn = false
			member.turn_ready = false
		is_player_turn = false
		turn_ready = false
		combat_over = true
		run_state.hp = player_view.hp
		run_state.state_changed.emit()
		_transform_hint.hide()
		_show_turn_banner("DEFEATED")
		await get_tree().create_timer(1.1).timeout
		if generation == _combat_generation:
			combat_lost.emit()
		return
	var lost_active_player := false
	if not teammates.is_empty():
		for member in [self] + teammates:
			if member._fallen() and not member._guardian_state.has("fallen"):
				lost_active_player = lost_active_player or member.is_player_turn
				member._sit_out()
	if _living_enemies().is_empty():
		combat_over = true
		for member in teammates:
			member.combat_over = true
		_transform_hint.hide()
		await _victory_sequence(generation)
		if generation == _combat_generation:
			victory_active = false
			combat_won.emit(encounter_kind, run_state.recruit_cub(_cub_reward_hp))
	elif lost_active_player and _party_ready():
		# A final player can fall to Thorns after everyone else pressed End Turn.
		_end_party_turn()

func _victory_wait(seconds: float, generation: int) -> void:
	while seconds > 0.0 and not _skip_victory and generation == _combat_generation:
		await get_tree().process_frame
		seconds -= get_process_delta_time()

func _victory_sequence(generation: int) -> void:
	victory_active = true
	# Count from the final visible strike, even on multi-hit attacks.
	var pause := 0.5
	if _animate_solo():
		pause += player_view._rig.time_to_last_contact()
	await _victory_wait(pause, generation)
	if generation != _combat_generation: return
	AudioManager.set_act_music(run_state.act_index)
	if not _skip_victory:
		_show_turn_banner("VICTORY!")
		if network: network.announce_victory()

	# Each seat sees its own effects, one at a time. Only the host applies rewards.
	var party: Array[CombatScreen] = [self]
	party.append_array(teammates)
	var queues := []
	var longest := 0
	for member in party:
		var ids := member._victory_relics()
		queues.append(ids)
		longest = maxi(longest, ids.size())
	for step in longest:
		for i in party.size():
			if step < queues[i].size():
				party[i]._apply_victory_relic(queues[i][step])
		if step + 1 < longest:
			await _victory_wait(0.4, generation)
			if generation != _combat_generation: return
	# Let the banner and last pulse finish in parallel.
	await _victory_wait(0.85 if longest <= 1 else 0.55, generation)

func _victory_relics() -> Array[String]:
	run_state.hp = player_view.hp
	run_state.state_changed.emit()
	var ids: Array[String] = []
	ids.append_array(Blessings.victory_relics(self))
	for id in ["savage_fang", "crimson_vial", "hunters_compass"]:
		if run_state.has_relic(id): ids.append(id)
	return ids

func _apply_victory_relic(id: String) -> void:
	run_state.trigger_relic(id)
	match id:
		"savage_fang": player_view.heal_hp(6)
		"crimson_vial": player_view.heal_hp(3)
		"hunters_compass": run_state.add_gold(15)
		_: Blessings.apply_victory_relic(self, id)
	run_state.hp = player_view.hp
	run_state.state_changed.emit()

func _award_max_hp(amount: int, source: String, strike: FighterRig = null, beat := 0) -> void:
	run_state.hp = player_view.hp
	run_state.gain_max_hp(amount)
	player_view.max_hp = run_state.max_hp
	player_view.hp = run_state.hp
	player_view.update_ui()
	var label := "%s  +%d Max HP" % [source, amount]
	if strike:
		strike.at_contact(beat, _show_reward.bind(label))
	else:
		_show_reward(label)

func _show_reward(label: String) -> void:
	if secondary:
		reward_text.emit(label)
	else:
		player_view.spawn_floating_text(label, UITheme.COL_GOLD)

# Immediate resolution for the offline simulator and focused rule checks.
func _finish_victory() -> void:
	for id in _victory_relics():
		_apply_victory_relic(id)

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

func _center(widget: Control) -> Vector2:
	return widget.get_global_transform() * (widget.size * 0.5)

func _hand_origin(i: int) -> Vector2:
	if i < _hand_widgets.size() and is_instance_valid(_hand_widgets[i]):
		var widget := _hand_widgets[i]
		if widget.mouse_filter == MOUSE_FILTER_IGNORE:
			# Fast play or End Turn can preempt the deal. Use its landing slot.
			return _hand_arc.global_position + _hand_landing(widget)
		return _center(widget)
	return get_viewport_rect().size * Vector2(0.5, 0.78)

# Compare the guest's old hand with the host's accepted result before restore.
# Readiness can be cancelled, so discard only when the party actually commits.
func _guest_hand_motion(state: Dictionary, confirmed: bool) -> void:
	var new_turn: bool = state.turn_number > turn_number
	var played: bool = (confirmed and not new_turn and state.cards_played_this_turn > cards_played_this_turn
			and _guest_play_slot >= 0 and _guest_play_slot < hand.size())
	if played:
		var card: Dictionary = hand[_guest_play_slot]
		if card.type == "power":
			_animate_card_power(card, _guest_play_origin)
		elif card.get("exhaust", false) or card.has("replayed"):
			_animate_card_exhaust(card, _guest_play_origin)
		else:
			_animate_card_discard(card, _guest_play_origin)
	if new_turn or confirmed or state.combat_over or _fallen(): _guest_play_slot = -1
	if state.combat_over or _fallen(): return
	var kept := hand.size() - int(played)
	if new_turn or (not state.is_player_turn and not state.turn_ready and (is_player_turn or turn_ready)):
		kept = 0
		for i in hand.size():
			var card: Dictionary = hand[i]
			if card.get("ethereal", false):
				_animate_card_exhaust(card, _hand_origin(i), float(i) * 0.05)
			elif card.get("retain", false):
				kept += 1
			else:
				_animate_card_discard(card, _hand_origin(i), float(i) * 0.045)
	var gained: int = state.hand.size() - kept
	if gained > 0:
		if turn_number > 0 and gained > draw_pile.size() and state.discard_pile.size() < discard_pile.size():
			_animate_reshuffle(discard_pile.size())
		_newly_drawn_cards.append_array(state.hand.slice(kept))
		_pulse_control(_draw_btn, 1.07)
		AudioManager.play("card_draw")

func _animate_reshuffle(count: int) -> void:
	if secondary or not _drag_layer or DisplayServer.get_name() == "headless": return
	var start := _center(_discard_btn) - _drag_layer.global_position
	var finish := _center(_draw_btn) - _drag_layer.global_position
	for i in mini(count, 5):
		var back := Panel.new()
		back.mouse_filter = MOUSE_FILTER_IGNORE
		back.size = Vector2(40, 58)
		back.pivot_offset = back.size * 0.5
		back.rotation = 0.4
		back.add_theme_stylebox_override("panel", _draw_btn._back)
		var emblem := TextureRect.new()
		emblem.mouse_filter = MOUSE_FILTER_IGNORE
		emblem.texture = UITheme.icon("map", "boss")
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.size = Vector2(30, 32)
		emblem.position = (back.size - emblem.size) * 0.5
		back.add_child(emblem)
		_drag_layer.add_child(back)
		var motion := Flight.fly(back, start, finish, 116 + i * 10, 0.32, 0.76, -0.4, Color("f4be67"), i * 0.029)
		if i == 0: _shuffle_flight = motion
		motion.tween_callback(back.queue_free)

func _play_center() -> Vector2:
	# The gap moves right when Slash or a teammate joins the formation.
	var x := _enemy_box.global_position.x - 90.0
	return Vector2(x, size.y * 0.42) - _drag_layer.global_position

func _animate_card_discard(card: Dictionary, from_global: Vector2, delay: float = -1.0) -> void:
	if secondary or not _drag_layer or DisplayServer.get_name() == "headless": return
	var g := _spawn_anim_card(card, from_global)
	g.scale = Vector2.ONE * 1.08
	if delay < 0.0:
		# Keep the played face readable briefly. Inputs and damage never wait.
		var lift := g.create_tween()
		lift.tween_property(g, "position", _play_center() - g.pivot_offset, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		lift.tween_interval(0.09)
		lift.tween_callback(_send_to_discard.bind(g, 0.0))
	else:
		_send_to_discard(g, delay)

func _send_to_discard(g: CardWidget, delay: float) -> void:
	var dest := _center(_discard_btn) - _drag_layer.global_position
	var start := _center(g) - _drag_layer.global_position
	var rise := clampf(absf(dest.x - start.x) * 0.14, 55.0, 137.0)
	var tw := Flight.fly(g, start, dest, rise, 0.30, 0.17, 0.68, Color("ffc95d"), delay)
	g.create_tween().tween_callback(func(): AudioManager.play("card_discard", 0.08)).set_delay(delay)
	tw.tween_callback(_pulse_control.bind(_discard_btn, 1.07))
	tw.tween_callback(g.queue_free)

func _animate_card_exhaust(card: Dictionary, from_global: Vector2, delay: float = -1.0) -> void:
	_dissolve_card(card, from_global, delay, false)

func _animate_card_power(card: Dictionary, from_global: Vector2) -> void:
	_dissolve_card(card, from_global, -1.0, true)

func _dissolve_card(card: Dictionary, origin: Vector2, delay: float, power: bool) -> void:
	if secondary or not _drag_layer or DisplayServer.get_name() == "headless":
		return
	# Render the whole widget once so art, text and frame dissolve as one surface.
	var surface := TextureRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.size = Vector2(174,242)
	surface.position = origin - _drag_layer.global_position - surface.size * 0.5
	_drag_layer.add_child(surface)
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.size = Vector2i(surface.size)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	surface.add_child(viewport)
	var widget := CardWidget.new()
	widget.setup(card)
	widget.position = Vector2(10,10)
	viewport.add_child(widget)
	surface.texture = viewport.get_texture()
	var fx := ShaderMaterial.new()
	fx.shader = preload("res://scripts/combat/Evaporate.gdshader")
	if power:
		fx.set_shader_parameter("ember", Color("64f9ef"))
	surface.material = fx
	var tw := surface.create_tween()
	var goal := _play_center() - surface.size * 0.5 if delay < 0.0 else surface.position.clamp(Vector2(0,90), _drag_layer.size - surface.size)
	tw.tween_property(surface, "position", goal, 0.13).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(0, delay) + 0.18)
	tw.tween_callback(func():
		if not power: AudioManager.play("card_exhaust", 0.06)
		_sparks(surface.position + surface.size * 0.5, power)
	)
	tw.tween_method(func(value: float): fx.set_shader_parameter("progress", value), 0.0, 1.0, 0.58)
	if not power:
		tw.tween_callback(_pulse_control.bind(_exhaust_label, 1.25))
	tw.tween_callback(surface.queue_free)

func _sparks(center: Vector2, power: bool) -> void:
	# Local RNG keeps particle placement independent of deck shuffles.
	var rng := RandomNumberGenerator.new()
	var dust := Node2D.new()
	_drag_layer.add_child(dust)
	var dest := player_view.get_impact_center() - _drag_layer.global_position
	for i in 40:
		var spark := Polygon2D.new()
		spark.polygon = PackedVector2Array([Vector2.LEFT, Vector2.UP*1.8, Vector2.RIGHT, Vector2.DOWN*1.8])
		spark.position = center + Vector2(rng.randf_range(-70,70),rng.randf_range(-90,90))
		spark.color = Color("93fff8") if power else Color(1,rng.randf_range(0.48,0.86),0.17)
		spark.scale = Vector2.ONE * rng.randf_range(0.5,1.65)
		spark.modulate.a = 0
		dust.add_child(spark)
		var tw := spark.create_tween()
		tw.tween_interval(rng.randf_range(0.05,0.35))
		tw.tween_property(spark, "modulate:a", 1.0, 0.06)
		var end := dest if power else spark.position + Vector2(rng.randf_range(-26,26),rng.randf_range(-98,-34))
		tw.tween_property(spark, "position", end, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(spark, "modulate:a", 0.0, 0.36).set_delay(0.16)
	dust.create_tween().tween_interval(1.0).finished.connect(dust.queue_free)

func _stop_shake() -> void:
	if _arena_shake and _arena_shake.is_running():
		_arena_shake.kill()
		_arena_row.position = _arena_rest

func _shake_arena(intensity: float = 6.0) -> void:
	if _arena_row == null:
		return
	_stop_shake()
	var orig := _arena_row.position
	_arena_rest = orig
	var tw := create_tween()
	_arena_shake = tw
	tw.tween_property(_arena_row, "position", orig + Vector2(intensity, -intensity * 0.5), 0.04)
	tw.tween_property(_arena_row, "position", orig + Vector2(-intensity, intensity * 0.4), 0.04)
	tw.tween_property(_arena_row, "position", orig + Vector2(intensity * 0.5, 0.0), 0.04)
	tw.tween_property(_arena_row, "position", orig, 0.04)

func _animate_energy_change(delta_energy: int, refill := false) -> void:
	if secondary or _energy_orb == null or delta_energy == 0 or DisplayServer.get_name() == "headless":
		return
	if _energy_tween: _energy_tween.kill()
	var tw := create_tween().set_parallel(true)
	_energy_tween = tw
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

	if refill:
		# The meter shows the final allowance. A floating delta would imply
		# that unspent Energy always carries over to the new turn.
		if is_instance_valid(_refill_burst): _refill_burst.queue_free()
		_refill_burst = TurnPresentation.Refill.new()
		_refill_burst.position = _energy_orb.pivot_offset
		_energy_orb.add_child(_refill_burst)
		return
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

func set_backdrop_mode(active: bool) -> void:
	z_index = -512 if active else 0
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if active else MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if active else FOCUS_BEHAVIOR_INHERITED
	# Preserve the arena layout when hiding the hand and combat controls.
	_bottom_dock.modulate.a = 0.0 if active else 1.0
	if active:
		_banner_label.hide()
		_drag_layer.hide()
	else:
		_drag_layer.show()

func _show_turn_banner(txt: String, duration: float = 0.55) -> void:
	if secondary: return
	var number := turn_number
	if txt == "ENEMY TURN" and _fallen():
		for member in teammates:
			number = maxi(number, member.turn_number)
	_banner_label.present(txt, number, duration)

func _input(event: InputEvent) -> void:
	if not visible or input_blocked:
		return
	if not combat_over and Flow.pick(self) != "":
		if Flow.pick(self) == "transform_hand" and event is InputEventKey and event.pressed and not event.echo:
			if event.keycode >= KEY_0 and event.keycode <= KEY_9:
				var slot := 9 if event.keycode == KEY_0 else int(event.keycode - KEY_1)
				if slot < _hand_widgets.size() and _hand_widgets[slot].transform_target:
					_choose_card(slot)
				get_viewport().set_input_as_handled()
		return
	if victory_active and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if network and not network.hosting:
			network.request_victory_skip()
		else:
			_skip_victory = true
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		_pointer_position = get_canvas_transform().affine_inverse() * event.position
		if event is InputEventMouseMotion and not _dragging_card.is_empty():
			_drag_moved = _drag_moved or _pointer_position.distance_to(_drag_start_pos) > 12.0
	# Keyboard shortcuts during player turn (1-9 select card, E/Space End Turn, A Draw, S Discard)
	if event is InputEventKey and event.pressed and not event.echo and (is_player_turn or turn_ready) and not combat_over:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var idx: int = int(event.keycode - KEY_1)
			if not _after_combo.is_valid() and not _end_after_combo and idx < _hand_widgets.size() and is_instance_valid(_hand_widgets[idx]):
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
				if _drop_on_hand(_pointer_position):
					get_viewport().set_input_as_handled()
					return
				if _pointer_position.y < vp.y * 0.66:
					var released_at := _center(_drag_ghost)
					_cancel_targeting()
					_play_card(card, null, false, released_at)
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
		_sticky_card_mode = true
		_aim_left_bottom = false
		_hide_drag_source(widget)
		_show_card_targets(card)
		_drag_ghost = _spawn_anim_card(card, _center(widget))
		_show_play_cost(_drag_ghost)
		_drag_ghost.set_selected(true)
		_cancel_aim_btn.visible = true

func _position_motes() -> void:
	_motes.position = size * Vector2(0.5, 0.75 if run_state.act_index >= 3 else 0.28)
	_motes.emission_rect_extents = size * Vector2(0.6, 0.35)

func _set_atmosphere() -> void:
	_position_motes()
	var act := run_state.act_index
	_motes.direction = [Vector2(0.8, 0.6), Vector2(1.0, 0.1), Vector2(-0.6, -0.25), Vector2(0.35, -0.85), Vector2(0.15, -1.0)][act]
	_motes.color = [Color("c1bd6280"), Color("eea88470"), Color("68ffb8bb"), Color("ffc365b0"), Color("ff7534ba")][act]
	var mote := GradientTexture2D.new()
	mote.width = 12 if act == 0 else 5
	mote.height = 5
	mote.fill = GradientTexture2D.FILL_RADIAL
	mote.fill_from = Vector2(0.5, 0.5)
	mote.fill_to = Vector2(1, 0.5)
	mote.gradient = Gradient.new()
	mote.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_motes.texture = mote
	_motes.restart()

func _bloodmoon(enemy: FighterView) -> void:
	if _guardian_state.has("exposed") and (not network or network.hosting): enemy.add_status("vulnerable",4)
	enemy.show_bloodmoon()
	if _lighting:
		_lighting.kill()
	_lighting = create_tween()
	_lighting.tween_property(_bg_rect, "modulate", Color(1.6, 0.25, 0.25), 0.2)
	_lighting.tween_property(_bg_rect, "modulate", Color(1.12, 0.49, 0.55), 0.9)
	CombatVFX.spawn_on(self, enemy.get_impact_center(), "roar", UITheme.COL_CRIMSON)
	_entries.append("Bloodmoon Ascendant")
	_show_turn_banner("BLOODMOON ASCENDANT", 1.25)
	AudioManager.play("heavy_hit")
	AudioManager.bloodmoon()

func _finisher(enemy: FighterView) -> void:
	_entries.append(enemy.display_name + " defeated")
	if not enemy._pending_hits:
		_finish_effect(enemy)
	if GameData.ENEMIES[enemy.fighter_id].get("is_boss", false):
		run_state.report.bosses.append(enemy.display_name)
		for member in teammates:
			member.run_state.report.bosses.append(enemy.display_name)

func _finish_effect(enemy: FighterView) -> void:
	CombatVFX.spawn_on(self, enemy.get_impact_center(), "roar", UITheme.COL_GOLD)
	AudioManager.play("heavy_hit")
	if GameData.ENEMIES[enemy.fighter_id].get("is_boss", false):
		_shake_arena(9.0)
