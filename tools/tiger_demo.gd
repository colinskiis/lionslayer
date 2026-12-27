extends SceneTree

# A small, repeatable encounter using the real combat screen and card data.
const HANDS := {
	"tiger": [
		["tiger_strike", "pounce", "crimson_frenzy", "tiger_defend", "primal_roar"],
		["rending_claw", "savage_bite", "ferocious_swipe", "iron_pelt", "king_slayer"],
	],
	"chimp": [
		["chimp_strike", "branch_kick", "twin_daggers", "chimp_defend", "canopy_leap"],
		["venom_dart", "high_branch", "dagger_toss", "agile_feint", "skirmish"],
	],
	"eagle": [
		["eagle_strike", "sky_dive", "feather_barrage", "eagle_defend", "updraft"],
		["dive_bomb", "wind_wall", "thermal_glide", "stoop_strike", "cyclone_sweep"],
	],
	"shark": [
		["shark_strike", "breach_strike", "maelstrom", "shark_defend", "deep_dive"],
		["serrated_bite", "shark_deep_cuts", "megalodon_jaws", "riptide_slash", "kelp_armor"],
	],
	"wolf": [
		["wolf_strike", "moonlit_lunge", "pack_frenzy", "wolf_defend", "call_the_pack"],
		["frost_bite", "alpha_pounce", "feral_howl", "shadow_ambush", "wolf_winter_pursuit"],
	],
	"anteater": [
		["anteater_strike", "tongue_snap", "twin_talons", "anteater_defend", "red_rally"],
		["mound_rake", "root_supper", "tunnel_rush", "split_patrol", "clay_wall"],
	],
	"duo": [
		["ember_swipe", "bay_and_bite", "duo_crossfire", "bramble_guard", "tandem_charge"],
		["warning_bark", "darting_pounce", "shielding_dash", "rake_and_run", "two_against_the_pride"],
	],
	"armadillo": [
		["armadillo_strike", "armadillo_tumble", "armadillo_ricochet", "armadillo_defend", "armadillo_dig"],
		["armadillo_meteor_roll", "armadillo_tail_whip", "armadillo_tuck", "armadillo_spin_up", "armadillo_rockbreaker"],
	],
	"python": [
		["python_snap", "python_constrict", "python_twins", "python_curl", "python_shed"],
		["python_poised", "python_drop", "python_slap", "python_glide", "python_crush"],
	],
}
const PROWL_HANDS := [
	["predator_stance", "tiger_defend", "tiger_trunk_splitter", "tiger_heavy_paws", "tiger_strike"],
	["tiger_stampede", "tiger_sunlit_hide", "tiger_pridebreaker", "tiger_boulder_lift", "tiger_fault_line"],
]
var picker := OptionButton.new()
var combat
var deck_view
var boss := false
var toolbar := HBoxContainer.new()
var slow := Button.new()
var matchup := Button.new()

func _init() -> void:
	call_deferred("_start")

func _start() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Lion Slayer Tiger Practice":
		push_error("Launch with Try Tiger.command to keep practice separate from your saves.")
		quit(1)
		return
	auto_accept_quit = false
	root.close_requested.connect(_quit_practice)
	root.title = "Lion Slayer  •  Hero practice"
	deck_view = load("res://scripts/ui/DeckViewerModal.gd").new()
	root.add_child(deck_view)
	deck_view.visibility_changed.connect(func(): combat.input_blocked = deck_view.visible)
	root.add_child(toolbar)
	toolbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toolbar.grow_vertical = Control.GROW_DIRECTION_END
	toolbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toolbar.offset_top = 12
	toolbar.alignment = BoxContainer.ALIGNMENT_CENTER
	toolbar.add_theme_constant_override("separation", 12)
	toolbar.z_index = 98
	var title := Label.new()
	title.text = "PRACTICE"
	title.add_theme_color_override("font_color", Color("ffdc8d"))
	title.add_theme_constant_override("outline_size", 5)
	toolbar.add_child(title)
	var data = root.get_node("GameData")
	for hero in HANDS:
		picker.add_item(data.HEROES[hero].name)
	picker.add_item("Tiger · Prowl")
	picker.custom_minimum_size = Vector2(224, 38)
	picker.add_theme_color_override("font_color", Color("ffdc8d"))
	picker.add_theme_stylebox_override("normal", load("res://scripts/ui/UITheme.gd").make_panel_style(Color("241910ec"), Color("e7b451"), 7))
	picker.item_selected.connect(func(_index): _restart())
	toolbar.add_child(picker)
	_button(Button.new(), "Restart", _restart)
	_button(matchup, "Fight boss", _swap)
	_button(slow, "Slow motion", _speed)
	_button(Button.new(), "Quit", _quit_practice)
	_restart()

func _button(button: Button, caption: String, action: Callable) -> void:
	button.text = caption
	button.custom_minimum_size = Vector2(128, 38)
	button.focus_mode = Control.FOCUS_NONE
	load("res://scripts/ui/UITheme.gd").style_button(button)
	button.add_theme_stylebox_override("normal", load("res://scripts/ui/UITheme.gd").make_panel_style(Color("241910dc"), Color("e7b451"), 7))
	button.pressed.connect(action)
	toolbar.add_child(button)

func _speed() -> void:
	Engine.time_scale = 0.3 if Engine.time_scale == 1.0 else 1.0
	slow.text = "Normal speed" if Engine.time_scale < 1.0 else "Slow motion"

func _swap() -> void:
	boss = not boss
	matchup.text = "Fight lioness" if boss else "Fight boss"
	_restart()

func _restart() -> void:
	if is_instance_valid(combat):
		combat.stop_combat()
		combat.queue_free()
	var run = root.get_node("RunState")
	var data = root.get_node("GameData")
	var prowl := picker.selected == HANDS.size()
	var hero: String = "tiger" if prowl else HANDS.keys()[picker.selected]
	run.start_new_run(hero)
	if not prowl: run.base_energy = 8
	run.deck.clear()
	var hands: Array = PROWL_HANDS if prowl else HANDS[hero]
	for cards in hands:
		for id in cards:
			run.deck.append(data.make_card_instance(id, false))
	combat = load("res://scripts/combat/CombatScreen.gd").new()
	root.add_child(combat)
	root.move_child(toolbar, -1)
	root.move_child(deck_view, -1)
	combat.request_pile_view.connect(deck_view.show_cards)
	combat.log_requested.connect(_journal)
	combat.start_combat(["boss_sun_mane"] if boss else ["lioness_scout"], "boss" if boss else "combat")
	combat.hand.assign(run.deck.slice(0, 5).duplicate(true))
	combat.draw_pile.assign(run.deck.slice(5).duplicate(true))
	combat.draw_pile.reverse()
	combat._refresh_all_ui()
	combat.combat_won.connect(func(_kind, _cub): combat._show_turn_banner("VICTORY!   •   Restart to practice again", 60.0))
	combat.combat_lost.connect(func(): combat._show_turn_banner("DEFEATED   •   Restart to try again", 60.0))

func _journal(entries: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Practice log"
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.custom_minimum_size = Vector2(610, 350)
	body.text = entries
	dialog.add_child(body)
	combat.add_child(dialog)
	combat.input_blocked = true
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			combat.input_blocked = false
			dialog.queue_free()
	)
	dialog.popup_centered()

func _quit_practice(code := 0) -> void:
	root.get_node("AudioManager").stop_all()
	await create_timer(0.15, true, false, true).timeout
	quit(code)
