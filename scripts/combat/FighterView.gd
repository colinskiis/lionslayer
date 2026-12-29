class_name FighterView
extends Control

const CRYSTAL_DAMAGE := 20

signal fighter_hovered(fighter: FighterView, hovered: bool)
signal defeated
signal ascended

var is_player: bool = false
var has_ant_meter := false
var fighter_id: String = ""
var display_name: String = ""
var hp: int = 50
var max_hp: int = 50
var block: int = 0
# A co-op guest can distinguish a blocked hit from Block expiring at turn start.
var absorbed_total := 0
var statuses: Dictionary = {} # status_name -> int stacks
var _pack_sprites: Array[TextureRect] = []
var climb_dodge_pct: int = 0
var moves: Array = []
var move_index: int = 0
var current_intent: Dictionary = {}
var dead: bool = false
var targetable: bool = false
var _second_phase: Dictionary = {}
var _phase_name: String = ""

var _rig: FighterRig
var _ground_shadow: Control
# The game resolves immediately. Solo hero hits reveal one HP snapshot per contact.
var _shown_hp := -1
var _shown_block := -1
var _pending_hits := 0
var _intent_panel: PanelContainer
var _intent_row: HBoxContainer
var _name_label: Label
var _hp_bar: ProgressBar
var _health_trace: HealthTrace
var _hp_label: Label
var _block_badge: PanelContainer
var _block_label: Label
var _status_row: HFlowContainer
var _status_pills := {}
var _target_ring: TextureRect
var _brackets: Control
var _hp_bar_bg_style: StyleBoxFlat
var _hp_bar_fill_style: StyleBoxFlat
var _intent_pulse_tween: Tween
var _breath_time: float = 0.0

const STATUS_INFO := {
	"foxes":{"label":"Lantern Fox","gift":"lantern_fox","desc":"Each fox deals 6 damage to the weakest enemy at turn end."},
	"gardens":{"label":"Garden of Eternity","gift":"eternal_garden","desc":"Grow a free flower at the start of your turn."},
	"cuirass":{"label":"Coal Cuirass","gift":"coal_cuirass","desc":"Each Exhaust grants 4 Block and deals 4 damage to all enemies."},
	"aurora":{"gift":"aurora","desc":"Double the first Skill on odd turns and the first Attack on even turns."},
	"destiny":{"gift":"destiny_thread","desc":"Your next Attack resolves three times."},
	"free_power":{"label":"Second Sight","gift":"second_sight","desc":"Your next Power costs 0 Energy."},
	"vulnerable": {"icon": "💔", "color": Color(0.95, 0.35, 0.25), "desc": "Takes 50% more damage from Attacks."},
	"constrict": {"icon_id":"weak", "desc":"Reduce the next Attack by X total damage against each player."},
	"emerald_moon": {"icon_id":"poison", "label":"Emerald Moon", "desc":"Enemies keep all Poison after taking damage."},
	"contagion": {"icon_id":"poison", "desc":"Single-target cards apply their printed Poison to all enemies."},
	"shed_guard": {"icon_id":"metallicize", "label":"River Shrine", "desc":"Gain X Block each time a card evolves."},
	"weak": {"icon_id": "broken_blade.svg", "icon": "💫", "color": Color(0.75, 0.55, 0.92), "desc": "Deals 25% less damage with Attacks."},
	"frail": {"icon": "🛡", "color": Color(0.62, 0.72, 0.85), "desc": "Gains 25% less Block from cards."},
	"strength": {"icon": "💪", "color": Color(0.98, 0.52, 0.18), "desc": "Increases Attack damage by X."},
	"dexterity": {"icon": "🪶", "color": Color(0.28, 0.85, 0.65), "desc": "Increases Block gained from cards by X."},
	"poison": {"icon": "☠", "color": Color(0.32, 0.92, 0.34), "desc": "Takes X damage at start of turn, then decreases by 1."},
	"biteback": {"icon_id":"biteback.svg", "color":Color("ffba52"), "desc":KeywordTooltip.KEYWORD_DEFS.Biteback.desc},
	"tenacity": {"icon_id":"strength", "label":"Never Back Down", "desc":"Gain X Biteback at the start of each turn."},
	"thorns": {"icon": "🌵", "color": Color(0.42, 0.78, 0.35), "desc": "Deals X damage back whenever hit by an Attack."},
	"metallicize": {"icon": "⚙", "color": Color(0.68, 0.76, 0.88), "desc": "Gains X Block at the start of each turn."},
	"ritual": {"icon": "🔥", "color": Color(0.95, 0.78, 0.22), "desc": "Gains X Strength at the start of each turn."},
	"artifact": {"icon": "✨", "color": Color(0.88, 0.84, 0.45), "desc": "Negates the next X debuffs."},
	"regen": {"icon": "❤", "color": Color(0.95, 0.45, 0.62), "desc": "Heals X HP at start of turn, then decreases by 1."},
	"noxious": {"icon": "☁", "color": Color(0.35, 0.88, 0.48), "desc": "Applies X Poison to all enemies at start of turn."},
	"thousand_cuts": {"icon": "🗡", "color": Color(0.95, 0.62, 0.32), "desc": "Deals X damage to all enemies whenever you play a card."},
	"climb": {"icon": "🌿", "color": Color(0.30, 0.94, 0.58), "desc": KeywordTooltip.KEYWORD_DEFS.Climb.desc},
	"climb_counter": {"label": "Climb Counter", "icon_id": "climb", "color": Color(0.30, 0.94, 0.58), "desc": "Your first Climb dodge each turn deals X damage to the attacker."},
	"scent": {"color": Color("ff8055"), "desc": KeywordTooltip.KEYWORD_DEFS.Scent.desc},
	"momentum": {"color": Color("ff9849"), "desc": KeywordTooltip.KEYWORD_DEFS.Momentum.desc},
	"plating": {"color": Color("7bdd91"), "desc": "At turn end gain Block equal to Plating, then lose 1 Plating. Max 10."},
	"ants": {"color": Color("ffc562"), "desc": KeywordTooltip.KEYWORD_DEFS.Ants.desc},
	"empty_draw": {"icon_id":"regen", "label":"Refill", "desc":"Draw X the first time you empty your hand each turn."},
	"discard_energy": {"icon_id":"ritual", "label":"Discard", "desc":"Gain X Energy on your first manual discard each turn."},
	"exhaust_block": {"icon_id":"plating", "label":"Taproot", "desc":"Gain X Block whenever you Exhaust a card."},
	"bite_heal": {"icon_id":"regen", "label":"Blood in the Water", "desc":"Heal X HP when you play a Bite."},
	"circling_teeth": {"icon_id":"strength", "label":"Circling Teeth", "desc":"Add X Bites to your discard pile at the start of each turn."},
	"exhaust_replay": {"icon_id":"regen", "label":"Full Larder", "desc":"Replay the latest eligible exhausted Attack each turn. Once per card."},
	"unstoppable": {"icon_id":"metallicize", "desc":"Gain X Block whenever you trigger Combo."},
	"colony_instinct": {"desc":"The first time you play a Merge card each turn, add X copies to your hand."},
	"prowl": {"icon_id":"ritual", "desc":"Each Skill reduces your next Attack’s cost by X this turn, down to 0."},
	"boulder_discount": {"icon_id":"dexterity", "label":"Boulder Lift", "desc":"Your next Attack costs less, even on a later turn. X-cost Attacks still spend all Energy."},
	"prowl_discount": {"icon_id":"dexterity", "label":"Attack discount", "desc":"Your next Attack this turn costs less. X-cost Attacks still spend all Energy."},
	"twin_fangs": {"icon_id":"strength", "desc":"Your next Attack this turn resolves X extra times."},
	"prowl_guard": {"icon_id":"metallicize", "label":"Predator Stance", "desc":"Gain X Block on your first discounted Attack each turn."},
	"prowl_draw": {"icon_id":"regen", "label":"Perfect Ambush", "desc":"Draw X whenever you play a discounted Attack."},
	"hunt_guard": {"icon_id":"weak", "label":"Dread Call", "desc":"Vulnerable enemies deal 50% less Attack damage to you."},
	"hunt_draw": {"icon_id":"vulnerable", "label":"Open Season", "desc":"Draw X per Attack card against a Vulnerable enemy."},
	"fortified": {"icon_id":"plating", "desc":"Keep up to X Block between turns."},
	"forage": {"icon_id": "regen", "desc": "Gain X Strength the first time you heal each turn."},
	"deep_roots": {"icon_id": "regen", "label": "Deep Roots", "desc": "Draw X cards the first time you Exhaust a card each turn."},
	"bloodlust": {"icon_id": "strength", "label": "Bloodlust", "desc": "Gain X Strength the first time you pay HP for a card each turn."},
	"blood_pact": {"icon_id": "regen", "label": "Blood Pact", "desc": "At turn end, heal X HP if you paid HP for a card this turn."},
	"blood_guard": {"icon_id": "metallicize", "desc": "Gain X Block whenever you pay HP for a card."},
	"crystal_guard": {"icon_id": "plating", "desc": "Gain X Block with each Crystal burst."},
	"crystal": {"color": Color("d599ff"), "desc": KeywordTooltip.KEYWORD_DEFS.Crystal.desc},
	"soar": {"icon": "🪶", "color": Color(0.36, 0.82, 1.0), "desc": KeywordTooltip.KEYWORD_DEFS.Soar.desc},
	"aerie": {"icon": "🦅", "color": Color(0.45, 0.86, 1.0), "desc": "Gain X Soar at the start of each turn."},
	"feather_guard": {"label": "Feather Guard", "icon_id": "soar", "color": Color(0.55, 0.88, 1.0), "desc": "Gain X Block before each Wind Feather hits."},
	"submerge": {"icon": "🌊", "color": Color(0.24, 0.82, 0.96), "desc": "Take 25% less Attack damage. Decreases by 1 each turn."},
	"pack": {"icon": "🐺", "color": Color(0.74, 0.60, 1.0), "desc": KeywordTooltip.KEYWORD_DEFS.Pack.desc},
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
	absorbed_total = 0
	_shown_hp = -1
	_shown_block = -1
	_pending_hits = 0
	_status_pills.clear()
	targetable = false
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
	var badge := UITheme.make_panel_style(Color("190f20d9"), UITheme.COL_GOLD_DIM, 16, 1)
	badge.set_content_margin_all(2)
	badge.content_margin_left = 7
	badge.content_margin_right = 7
	badge.shadow_size = 2
	_intent_panel.add_theme_stylebox_override("panel", badge)
	intent_wrap.add_child(_intent_panel)

	_intent_row = HBoxContainer.new()
	_intent_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_intent_row.add_theme_constant_override("separation", 5)
	_intent_panel.add_child(_intent_row)

	_intent_row.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED

	# Sprite container grounded directly above name/HP bar with subtle ground shadow
	var sprite_wrap := Control.new()
	sprite_wrap.custom_minimum_size = Vector2(sprite_w, frame_height)
	sprite_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sprite_wrap)

	var shadow := UITheme.wash(Color(0.02, 0.01, 0.02, 0.78))
	_ground_shadow = shadow
	shadow.size = Vector2(sprite_w, 28)
	shadow.position = Vector2(0, frame_height - 20)
	sprite_wrap.add_child(shadow)
	_target_ring = UITheme.wash(Color(1.0,0.62,0.12,0.67))
	_target_ring.size = Vector2(sprite_w, sprite_h) * 1.34
	_target_ring.position = Vector2(-sprite_w * 0.17, frame_height - sprite_h * 1.17)
	_target_ring.visible = false
	sprite_wrap.add_child(_target_ring)

	_pack_sprites.clear()
	if is_player and fighter_id == "wolf":
		# A small silhouette for the starting pair, then two more as the Pack grows.
		for i in 3:
			var spirit := TextureRect.new()
			spirit.texture = UITheme.load_tex("res://assets/art/heroes/pack_spirit.svg")
			spirit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spirit.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			spirit.mouse_filter = Control.MOUSE_FILTER_IGNORE
			spirit.flip_h = mirror_sprite
			var width := sprite_w * (0.65 - 0.06 * i)
			spirit.size = Vector2(width, width * 0.6875)
			spirit.position = Vector2(-0.21 * sprite_w, frame_height - spirit.size.y - sprite_h * (0.03 + 0.25 * i))
			if mirror_sprite: spirit.position.x = sprite_w - width - spirit.position.x
			spirit.modulate.a = 0.92 - 0.12 * i
			sprite_wrap.add_child(spirit)
			_pack_sprites.append(spirit)

	_rig = FighterRig.new()
	_rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sprite_wrap.add_child(_rig)
	_rig.offset_top = frame_height - sprite_h
	intent_wrap.z_index = 1
	if GameData.ENEMIES.get(fighter_id, {}).get("is_boss", false):
		# The Emperor's crown extends above the normal sprite frame.
		vbox.remove_child(intent_wrap)
		sprite_wrap.add_child(intent_wrap)
		intent_wrap.position = Vector2(-68, -74)
		intent_wrap.size = Vector2(98, 36)
	var texture := UITheme.load_tex(sprite_path)
	if not is_player and not GameData.ENEMIES.get(fighter_id, {}).get("is_boss", false) and texture:
		# Follow the visible silhouette instead of the square animation bounds.
		var drawn_height := minf(sprite_h, sprite_w * texture.get_height() / texture.get_width())
		vbox.remove_child(intent_wrap)
		sprite_wrap.add_child(intent_wrap)
		intent_wrap.position = Vector2(0, frame_height - drawn_height - 46)
		intent_wrap.size = Vector2(sprite_w, 36)
	_rig.setup(texture, sprite_w, sprite_h, is_player, mirror_sprite)
	_brackets = Control.new()
	_brackets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brackets.hide()
	_brackets.draw.connect(_draw_brackets)
	_rig.add_child(_brackets)
	if fighter_id == "anteater":
		_rig.pivot_offset = Vector2(sprite_w * 0.5, sprite_h)
		_rig.scale = Vector2.ONE * _moundwarden_size()
	if _rig.motion:
		_rig.motion.shadow = shadow
		_rig.z_index = 3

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
	hp_row.custom_minimum_size.y = 27
	hp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_row.add_theme_constant_override("separation", 6)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hp_row)

	_block_badge = PanelContainer.new()
	_block_badge.visible = false
	_block_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color("103f70")
	bsb.border_color = Color(0.80, 0.94, 1.0)
	bsb.set_border_width_all(2)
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
	blk_row.add_child(UITheme.make_icon("ui", "block", 23))
	_block_label = Label.new()
	_block_label.add_theme_font_size_override("font_size", 17)
	_block_label.add_theme_constant_override("outline_size", 3)
	_block_label.add_theme_color_override("font_color", Color.WHITE)
	blk_row.add_child(_block_label)
	_block_badge.add_child(blk_row)

	var bar_wrap := Control.new()
	var boss: bool = GameData.ENEMIES.get(fighter_id, {}).get("is_boss", false)
	bar_wrap.custom_minimum_size = Vector2(218, 22) if boss else Vector2(155, 20)
	bar_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(bar_wrap)

	_hp_bar = ProgressBar.new()
	_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar.show_percentage = false
	var styles := UITheme.make_hp_bar_styles(UITheme.COL_CRIMSON)
	_hp_bar_bg_style = styles["bg"]
	_hp_bar_fill_style = styles["fill"]
	_hp_bar.add_theme_stylebox_override("background", _hp_bar_bg_style)
	_hp_bar.add_theme_stylebox_override("fill", _hp_bar_fill_style)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(_hp_bar)
	_health_trace = HealthTrace.new()
	_health_trace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_trace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar_wrap.add_child(_health_trace)

	_hp_label = Label.new()
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 14)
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

# 50 → 150 Max HP adds up to 35% to the sprite. Leave the hit area,
# health bar and party layout alone. Use the foot pivot on both player sizes.
func _moundwarden_size() -> float:
	var extra := max_hp - int(GameData.HEROES.anteater.max_hp)
	return 1.0 + clampf(extra * 0.0035, 0.0, 0.35)

func _process(delta: float) -> void:
	if fighter_id != "anteater" or not _rig or dead or not is_visible_in_tree(): return
	var feet := _rig.get_parent_control().global_position + _rig.position + _rig.pivot_offset
	var room := minf(feet.x, get_viewport_rect().size.x - feet.x)
	var limit := maxf(1.0, minf((room - 4.0) / _rig.pivot_offset.x, (feet.y - 85.0) / (_rig.pivot_offset.y * 0.73)))
	var growth := minf(limit, move_toward(_rig.scale.x, _moundwarden_size(), delta * 0.45))
	_rig.scale = Vector2.ONE * growth

func crystal_damage() -> int:
	return CRYSTAL_DAMAGE + 2 * get_status("crystal_bursts")

func get_status(s_name: String) -> int:
	return int(statuses.get(s_name, 0))

func add_status(s_name: String, amount: int) -> bool:
	if amount == 0:
		return false
	# Check Artifact for debuffs
	if s_name in ["vulnerable", "weak", "frail", "poison", "scent", "constrict"] and amount > 0:
		if get_status("artifact") > 0:
			statuses["artifact"] = get_status("artifact") - 1
			if statuses["artifact"] <= 0:
				statuses.erase("artifact")
			spawn_floating_text("BLOCKED!", Color(0.95, 0.88, 0.45))
			update_ui()
			return false
	statuses[s_name] = get_status(s_name) + amount
	if s_name in ["hunt_guard", "contagion", "emerald_moon"]:
		statuses[s_name] = mini(1, statuses[s_name])
	if s_name == "scent":
		statuses[s_name] = mini(statuses[s_name], 5)
	if statuses[s_name] <= 0 and s_name != "strength" and s_name != "dexterity":
		statuses.erase(s_name)
	elif statuses[s_name] == 0:
		statuses.erase(s_name)
	update_ui()
	return true

static func climb_chance(plays_this_turn: int) -> int:
	return clampi(plays_this_turn, 1, 3) * 25

func add_climb(turns: int, plays_this_turn: int) -> void:
	statuses["climb"] = maxi(get_status("climb"), turns)
	climb_dodge_pct = climb_chance(plays_this_turn)
	spawn_floating_text("Climb! %d%% Dodge" % climb_dodge_pct, Color(0.32, 0.96, 0.62))
	if _rig != null and not _rig.motion:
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

func receive_damage(amount: int, pierce_block: bool = false, strike: FighterRig = null, beat := 0) -> int:
	if dead or amount <= 0:
		return 0
	var absorbed := 0 if pierce_block else mini(block, amount)
	var remaining := amount - absorbed
	if remaining >= hp and not _second_phase.is_empty():
		if strike:
			strike.finish_contacts()
		var dealt := hp
		_enter_second_phase()
		return dealt
	if strike and not _pending_hits:
		_shown_hp = hp
		_shown_block = block
	block -= absorbed
	absorbed_total += absorbed
	hp = maxi(0, hp - remaining)
	if hp == 0:
		dead = true
		set_targetable(false)
	if strike:
		_pending_hits += 1
		strike.at_contact(beat, _show_damage.bind(remaining, absorbed, hp, block, beat, true))
	else:
		_show_damage(remaining, absorbed, hp, block, 0, false)
	update_ui()
	if dead:
		defeated.emit()
	return remaining

func _show_damage(damage: int, absorbed: int, after: int, armor: int, beat: int, timed: bool) -> void:
	if timed:
		_pending_hits -= 1
		_shown_hp = after if _pending_hits else -1
		_shown_block = armor if _pending_hits else -1
		_update_health()
	if absorbed > 0:
		show_shield_impact(armor == 0)
	if damage == 0:
		spawn_floating_text("Blocked (%d)" % absorbed, UITheme.COL_BLOCK)
		AudioManager.play("block")
		if _rig and _rig.motion:
			_rig.play_hit(0, true)
		if _hp_bar:
			_hp_bar.create_tween().tween_property(_hp_bar, "self_modulate", Color.WHITE, 0.28).from(Color(1.6, 1.6, 1.6))
		return
	var lane := float((beat + 1) % 3 - 1) * 47.0 if timed else 0.0
	spawn_floating_text("-%d" % damage, Color("ffce88") if timed else Color(1.0, 0.28, 0.22), lane if timed else INF)
	if _rig:
		_rig.play_hit(damage, false, timed)
	if after == 0:
		if fighter_id == "lion_cub":
			show_fallen_cub()
		elif not is_player:
			play_enemy_defeat()
		elif _rig:
			_rig.play_death(_hide_defeated)
		else:
			hide()

func show_shield_impact(broken: bool) -> void:
	if _rig:
		CombatVFX.shield_hit(self, get_impact_center(), broken)

func play_enemy_defeat() -> void:
	set_targetable(false)
	_intent_panel.hide()
	_rig.play_enemy_defeat(fighter_id, _ground_shadow, _hide_defeated)

func _hide_defeated() -> void:
	if dead:
		hide()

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

func calc_intent_damage(player_vuln: bool, extra_strength: int = 0, hunt_guard := false) -> int:
	if not current_intent.has("damage"):
		return 0
	var dmg: float = float(int(current_intent["damage"]) + get_status("strength") + extra_strength)
	if get_status("weak") > 0:
		dmg *= 0.75
	if player_vuln:
		dmg *= 1.5
	if hunt_guard and get_status("vulnerable") > 0:
		dmg *= 0.5
	return maxi(0, int(floor(dmg)))

static func submerged_damage(hit: int) -> int:
	return maxi(1, floori(hit * 0.75)) if hit > 0 else 0

func announced_hit(vulnerable: bool, submerged: bool, hunt_guard := false) -> int:
	if not current_intent.has("damage"):
		return 0
	var strength := get_status("ritual") + int(current_intent.get("buffs", {}).get("strength", 0))
	if get_status("poison") >= hp:
		if _second_phase.is_empty():
			return 0
		strength += int(_second_phase.strength)
	var hit := calc_intent_damage(vulnerable, strength, hunt_guard)
	return submerged_damage(hit) if submerged else hit

func announced_total(vulnerable: bool, submerged: bool, hunt_guard := false) -> int:
	var damage := announced_hit(vulnerable, submerged, hunt_guard) * int(current_intent.get("hits", 1))
	return maxi(0, damage - get_status("constrict"))

static func _intent_group(amounts: Array, target: String) -> String:
	if amounts.count(amounts[0]) == amounts.size():
		return _intent_damage_text(amounts[0], amounts.size(), target)
	return "Deal %s damage%s." % [" + ".join(amounts.map(func(v): return str(v))), " to " + target if target else ""]

static func _intent_damage_text(damage: int, hits: int, target := "") -> String:
	var amount := str(damage) if hits == 1 else "%d × %d" % [damage, hits]
	return "Deal %s damage%s." % [amount, " to " + target if target != "" else ""]

func update_intent_display(player_vuln: bool, cub_hp: int = 0, submerged: bool = false, hunt_guard := false) -> void:
	if is_player or _intent_row == null:
		return
	for c in _intent_row.get_children():
		_intent_row.remove_child(c)
		c.queue_free()

	var tip := PackedStringArray([str(current_intent.get("label", ""))])
	var heavy_attack := false
	if current_intent.has("damage"):
		var d := announced_hit(player_vuln, submerged, hunt_guard)
		var hits := int(current_intent.get("hits", 1))
		var cub_damage := announced_hit(false, false)
		# Constrict absorbs the first points of the whole move, once per seat.
		var reduction := get_status("constrict")
		var cub_hits := 0
		var total := 0
		var amounts: Array[int] = []
		for i in hits:
			var hit := cub_damage if cub_hp > 0 else d
			var prevented := mini(hit, reduction)
			reduction -= prevented
			hit -= prevented
			if cub_hp > 0:
				cub_hits += 1
				cub_hp -= hit
			amounts.append(hit)
			total += hit
		var hero_hits := hits - cub_hits
		heavy_attack = total >= 16
		var weapon := "scythe.svg" if heavy_attack else ("sword.svg" if total >= 8 else "knife.svg")
		_intent_row.add_child(UITheme.make_icon("intents", weapon, 30 if heavy_attack else 27))
		var amount := Label.new()
		# A single per-hit number would be misleading when Slash takes different damage.
		amount.text = str(total)
		if hits > 1 and amounts.count(amounts[0]) == hits:
			amount.text = "%d×%d" % [amounts[0], hits]
		amount.add_theme_font_size_override("font_size", 18)
		amount.add_theme_color_override("font_color", Color("fff1d5"))
		_intent_row.add_child(amount)
		if cub_hits > 0:
			tip.append(_intent_group(amounts.slice(0, cub_hits), "Slash"))
		if hero_hits > 0:
			tip.append(_intent_group(amounts.slice(cub_hits), "you" if cub_hits else ""))
		if cub_hits > 0:
			tip.append("Your Block protects Slash. Excess damage hits you.")

	if current_intent.get("block", 0) > 0:
		_intent_row.add_child(UITheme.make_icon("intents", "defend", 25))
		tip.append("Gain %d Block." % current_intent.block)
	for group in ["buffs", "debuffs"]:
		var effects: Dictionary = current_intent.get(group, {})
		for key in effects:
			var info: Dictionary = STATUS_INFO.get(key, {})
			_intent_row.add_child(UITheme.make_icon("statuses", info.get("icon_id", key), 25))
			var line := "Gain %d %s." if group == "buffs" else "Apply %d %s."
			tip.append(line % [effects[key], str(key).capitalize()])
	if current_intent.has("status_card"):
		var card_id := str(current_intent.status_card)
		_intent_row.add_child(UITheme.make_icon("intents", card_id + ".svg", 25))
		tip.append("Add %s to your discard pile." % GameData.CARDS[card_id].name)
	if get_reserve_hp() > 0:
		tip.append("%s rises with %d HP when this health bar is depleted." % [_second_phase["name"], get_reserve_hp()])
	_intent_panel.tooltip_text = "\n".join(tip)
	_intent_panel.accessibility_name = _intent_panel.tooltip_text
	if _intent_pulse_tween != null and _intent_pulse_tween.is_valid():
		_intent_pulse_tween.kill()
		_intent_panel.scale = Vector2.ONE
	if heavy_attack:
		_intent_panel.pivot_offset = _intent_panel.size * 0.5
		_intent_pulse_tween = create_tween().set_loops()
		_intent_pulse_tween.tween_property(_intent_panel, "scale", Vector2(1.05, 1.05), 0.55).set_trans(Tween.TRANS_SINE)
		_intent_pulse_tween.tween_property(_intent_panel, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)

func _update_health() -> void:
	var shown := hp if _shown_hp < 0 else _shown_hp
	var armor := block if _shown_block < 0 else _shown_block
	_hp_bar.max_value = max_hp
	_hp_bar.value = shown
	_health_trace.show_hp(shown, max_hp)
	_hp_label.text = "%d / %d" % [shown, max_hp]
	if get_reserve_hp() > 0:
		_hp_label.text = "I · " + _hp_label.text
	elif not _phase_name.is_empty():
		_hp_label.text = "II · " + _hp_label.text
	_block_badge.visible = armor > 0
	_block_label.text = "%d" % armor
	var boss: bool = GameData.ENEMIES.get(fighter_id, {}).get("is_boss", false)
	_hp_bar_fill_style.bg_color = Color("157fc5") if armor > 0 else UITheme.COL_CRIMSON
	_hp_bar_bg_style.border_color = Color("8fe6ff") if armor > 0 else (UITheme.COL_GOLD if boss else Color("67302f"))
	_hp_bar_bg_style.bg_color = Color("112f50") if armor > 0 else Color("31191c")
	_hp_bar_bg_style.set_border_width_all(2 if armor > 0 else 1)

func update_ui() -> void:
	if _hp_bar == null:
		return
	_update_health()
	for i in _pack_sprites.size():
		_pack_sprites[i].visible = get_status("pack") >= [1, 4, 7][i]
	# Repeated refreshes and network snapshots must not replay status effects.
	var previous := _status_pills
	_status_pills = {}
	var visible_statuses := statuses.keys()
	if visible_statuses.has("crystal_bursts"):
		visible_statuses.erase("crystal_bursts")
		if not visible_statuses.has("crystal"): visible_statuses.append("crystal")
	if has_ant_meter:
		visible_statuses.erase("ants")
	for k in visible_statuses:
		var val := get_status(k)
		if val == 0 and k not in ["ants", "crystal"]:
			continue
		var detail := climb_dodge_pct if k == "climb" else (crystal_damage() if k == "crystal" else 0)
		var stamp := Vector2i(val, detail)
		var prior: Dictionary = previous.get(k, {})
		previous.erase(k)
		if prior.get("stamp") == stamp:
			_status_pills[k] = prior
			continue
		if not prior.is_empty():
			_status_row.remove_child(prior.pill)
			prior.pill.queue_free()
		var info: Dictionary = STATUS_INFO.get(k, {"icon": "•", "color": Color.GRAY, "desc": k})
		var pill := PanelContainer.new()
		if k == "climb":
			pill.tooltip_text = "Climb · %d turns · %d%% dodge\n%s" % [val, climb_dodge_pct, info.desc]
		else:
			pill.tooltip_text = "%s (%d): %s" % [info.get("label", k.capitalize()), val, info["desc"]]
		pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var prow := HBoxContainer.new()
		prow.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		prow.alignment = BoxContainer.ALIGNMENT_CENTER
		prow.add_theme_constant_override("separation", 3)
		if info.has("gift"):
			var icon := TextureRect.new()
			icon.texture = UITheme.blessing_art(GameData.CARDS[info.gift])
			icon.custom_minimum_size = Vector2(22,22)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			prow.add_child(icon)
		elif k in ["ants", "colony_instinct"]:
			prow.add_child(UITheme.make_icon("relics", "amber_ant", 22))
		elif k == "constrict":
			prow.add_child(UITheme.make_icon("relics", "river_knot", 22))
		else:
			prow.add_child(UITheme.make_icon("statuses", info.get("icon_id", k), 23 if k == "weak" else 20))
		var lbl := Label.new()
		lbl.text = ("%d%%·%dt" % [climb_dodge_pct, val]) if k == "climb" else ("%d" % val)
		if k == "constrict": lbl.text = "−%d" % val
		if k in ["contagion", "emerald_moon"]: lbl.text = info.get("label", k.capitalize())
		if k == "crystal":
			lbl.text = "%d/3 · %d dmg" % [val, crystal_damage()]
		if k == "ants":
			lbl.text = "Ants %d" % val
		if k == "boulder_discount":
			lbl.text = "Boulder −%d" % val
		if k == "prowl_discount":
			lbl.text = "Next Attack −%d" % val
		if k in ["unstoppable", "colony_instinct", "prowl", "twin_fangs", "forage", "deep_roots", "bloodlust", "blood_pact", "blood_guard", "crystal_guard", "exhaust_block", "exhaust_replay", "circling_teeth", "bite_heal", "fortified", "empty_draw", "discard_energy"]:
			lbl.text = "%s %d" % [info.get("label",k.capitalize()), val]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_constant_override("outline_size", 4)
		prow.add_child(lbl)
		pill.add_child(prow)
		_status_row.add_child(pill)
		_status_pills[k] = {"pill":pill, "stamp":stamp}
		var bright := Color(1.75, 1.55, 1.14) if prior.is_empty() or val > prior.stamp.x else Color(0.72, 0.83, 1.0)
		var pulse := pill.create_tween().set_parallel()
		pulse.tween_property(pill, "modulate", Color.WHITE, 0.38).from(bright)
		pill.pivot_offset = pill.get_combined_minimum_size() * 0.5
		pulse.tween_property(pill, "scale", Vector2.ONE, 0.28).from(Vector2.ONE * 1.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for k in previous:
		_fade_status(previous[k].pill)
	_status_row.visible = not _status_pills.is_empty()
	var index := 0
	for k in _status_pills:
		var pill: PanelContainer = _status_pills[k].pill
		if pill.get_index() != index:
			_status_row.move_child(pill, index)
		index += 1

func _fade_status(pill: PanelContainer) -> void:
	if dead or not pill.is_visible_in_tree() or pill.size.x == 0:
		_status_row.remove_child(pill)
		pill.queue_free()
		return
	pill.reparent(self)
	pill.z_index = 5
	pill.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var fade := pill.create_tween().set_parallel()
	fade.tween_property(pill, "position:y", pill.position.y - 34.0, 0.4)
	fade.tween_property(pill, "modulate:a", 0.0, 0.4)
	fade.chain().tween_callback(pill.queue_free)

func set_targetable(enabled: bool) -> void:
	targetable = enabled and not dead
	set_aim_highlighted(false)

func set_aim_highlighted(active: bool) -> void:
	if not _target_ring:
		return
	active = active and not dead
	if active != _brackets.visible:
		_brackets.visible = active
		if active:
			# Animate the four corners into place, keeping the fighter itself still.
			_brackets.pivot_offset = _rig.custom_minimum_size * 0.5
			_brackets.create_tween().tween_property(_brackets, "scale", Vector2.ONE, 0.16).from(Vector2.ONE * 1.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not active:
		set_damage_preview(0)
	_target_ring.visible = (active or targetable) and not dead
	_target_ring.modulate.a = 1.0 if active else 0.34
	_rig.modulate = Color(1.24,1.1,1.04) if active and not dead else Color.WHITE

func set_damage_preview(total: int) -> void:
	if _health_trace:
		_health_trace.preview = clampi(total - block, 0, hp) if not dead else 0

func _draw_brackets() -> void:
	var start := _rig._draw_offset
	var extent := _rig.custom_minimum_size - Vector2(start.x * 2, start.y)
	var shade := Color("7beaff") if is_player else Color("ffc24a")
	for side in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var direction: Vector2 = Vector2.ONE - side * 2.0
		var corner: Vector2 = start + extent * side
		var path := PackedVector2Array([
			corner + direction * Vector2(0, 18), corner + direction * Vector2(0, 6),
			corner + direction * Vector2(6, 0), corner + direction * Vector2(18, 0)])
		_brackets.draw_polyline(path, Color("1e0f18dd"), 7.0, true)
		_brackets.draw_polyline(path, shade, 3.5, true)
		_brackets.draw_circle(corner + direction * 3.0, 2.0, Color("fff8e2"), true, -1, true)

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

func play_shed(message := "Shed!") -> void:
	spawn_floating_text(message, Color("abffeb"))
	# Let a shedding Attack finish its strike.
	if _rig and _rig._anim_state != "attack":
		_rig.play_roar()
	if DisplayServer.get_name() == "headless":
		return
	# Leave a pale cast of the old skin as the living serpent rises.
	var husk := TextureRect.new()
	husk.texture = _rig._tex
	husk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	husk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	husk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	husk.size = _rig.size
	_rig.get_parent().add_child(husk)
	husk.position = _rig.position
	husk.modulate = Color(1.8, 2.4, 2.4, 0.78)
	var fade := husk.create_tween().set_parallel()
	fade.tween_property(husk, "position", husk.position + Vector2(-54, 18), 0.65)
	fade.tween_property(husk, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.chain().tween_callback(husk.queue_free)

func play_roar_anim() -> void:
	if _rig != null:
		_rig.play_roar()

func play_hit_flash() -> void:
	if _rig != null:
		_rig.play_hit()

func spawn_floating_text(txt: String, col: Color, lane := INF) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 31 if txt.begins_with("-") else (22 if txt.length() > 12 else 26))
	if col == UITheme.COL_BLOCK:
		col = Color("90ecff")
	elif txt.begins_with("-"):
		col = col.lerp(Color("fff4d2"), 0.24)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.z_index = 50
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var start_y := size.y * .43
	if not is_player and _intent_panel and _intent_panel.is_visible_in_tree():
		var badge_bottom := _intent_panel.get_global_rect().end.y
		start_y = maxf(start_y, (get_global_transform().affine_inverse() * Vector2(0, badge_bottom)).y + 54)
	lbl.pivot_offset = lbl.get_combined_minimum_size() * 0.5
	var center_x := size.x * 0.5 + (lane if is_finite(lane) else randf_range(-18, 18))
	lbl.position = _float_position(Vector2(center_x - lbl.pivot_offset.x, start_y), lbl.pivot_offset * 2)
	add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	lbl.scale = Vector2.ONE * 1.3
	tw.tween_property(lbl, "scale", Vector2.ONE, .16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - 48.0, 0.95)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)

# Separate simultaneous Block and HP hits. Equal drift speed preserves spacing.
func _float_position(start: Vector2, extent: Vector2) -> Vector2:
	var occupied: Array[Rect2] = []
	for child in get_children():
		if child is Label and child.modulate.a > 0.25:
			occupied.append(Rect2(child.position, child.get_combined_minimum_size()))
	var margin := extent.x * 0.12 + 4.0
	var minimum := margin - global_position.x
	var maximum := get_viewport_rect().size.x - global_position.x - extent.x - margin
	start.x = clampf(start.x, minimum, maximum)
	for offset in [Vector2.ZERO, Vector2(-56,0), Vector2(56,0), Vector2(0,44), Vector2(-56,44), Vector2(56,44)]:
		var candidate := Rect2(start + offset, extent)
		if candidate.position.x < minimum or candidate.position.x > maximum:
			continue
		if not occupied.any(func(rect): return rect.intersects(candidate)):
			return candidate.position
	return start

# Presentation only. Follow the HP revealed at each contact or co-op snapshot.
class HealthTrace extends Control:
	var preview := 0:
		set(value):
			if value != preview:
				preview = value
				queue_redraw()
	var _current := 0
	var _maximum := 0
	var _trail := 0.0
	var _fade: Tween

	func show_hp(current: int, maximum: int) -> void:
		if current == _current and maximum == _maximum:
			return
		if _fade:
			_fade.kill()
		if current < _current and maximum == _maximum:
			_trail = maxf(_trail, _current)
			_fade = create_tween()
			_fade.tween_method(_set_trail, _trail, float(current), 0.32).set_delay(0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			_trail = current
		_current = current
		_maximum = maximum
		queue_redraw()

	func _set_trail(value: float) -> void:
		_trail = value
		queue_redraw()

	func _draw() -> void:
		if _maximum <= 0 or size.y <= 4:
			return
		var unit := (size.x - 4.0) / _maximum
		var edge := 2.0 + _current * unit
		if _trail > _current:
			draw_rect(Rect2(edge, 2, (_trail - _current) * unit, size.y - 4), Color("ffa346"))
		if preview > 0:
			var left := maxf(2.0, edge - preview * unit)
			draw_rect(Rect2(left, 2, edge - left, size.y - 4), Color("381620c9"))
			# Hatch the threatened part to distinguish an aim from an actual hit.
			for x in range(int(left), int(edge) - 4, 7):
				draw_line(Vector2(x, size.y - 3), Vector2(x + 4, 3), Color("ffc768bd"), 2, true)
			draw_line(Vector2(left, 2), Vector2(left, size.y - 2), Color("fff2c6"), 2)
