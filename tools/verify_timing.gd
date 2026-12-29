extends SceneTree

# Run through tools/verify.py with disposable profiles.
var run
var data
var fight
var failures := 0

func _initialize() -> void:
	call_deferred("_check")

func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1

func _check() -> void:
	run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		push_error("Run python3 tools/verify.py to isolate profiles.")
		quit(2)
		return
	root.get_node("AudioManager").muted = true
	data = root.get_node("GameData")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	fight = main._combat_screen
	main._show_screen(fight)
	_check_stalk()
	_check_x_and_fortified()
	_check_relics()
	fight.stop_combat()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(1.5).timeout
	print("Timing, X costs and turn relics · %d failures" % failures)
	quit(int(failures > 0))

func _start(hero: String, relics := []) -> void:
	run.start_new_run(hero)
	# Isolate exact damage and Block from Lunar Fang and Sunscale.
	run.relics.clear()
	for id in relics:
		run.add_relic(id)
	fight.start_combat(["royal_lion_guard", "royal_lion_guard"], "combat")

func _give(id: String, upgraded := false) -> Dictionary:
	var card: Dictionary = data.make_card_instance(id, upgraded)
	fight.hand.append(card)
	return card

# Skip enemy actions to isolate changes due on the player's turn.
func _advance() -> void:
	fight._commit_end_turn()
	fight._start_player_turn()

func _check_stalk() -> void:
	_start("wolf")
	var a = fight.enemies[0]
	var b = fight.enemies[1]
	var hp_a: int = a.hp
	var hp_b: int = b.hp
	var held := _give("wolf_lead_the_hunt")
	fight._play_card(_give("stalk_prey"), b)
	fight._play_card(_give("wolf_rally_cry"), null)
	check(fight.player_view.block == 8, "Rally Cry Block")
	check(b.get_status("weak") == 2 and b.hp == hp_b, "Stalk Prey should apply Weak immediately and delay damage")
	check(fight._forecast.visible, "Missing Stalk forecast")
	_advance()
	check(a.hp == hp_a and b.hp == hp_b, "Stalk landed one turn early")
	check(fight.energy == fight.max_energy + 1, "Rally Cry did not bank Energy")
	check(held in fight.hand and held.damage == 33, "Lead the Hunt did not retain and grow")
	_advance()
	check(a.hp == hp_a and b.hp == hp_b - 14, "Stalk missed the original target")
	check(fight.energy == fight.max_energy and not fight._forecast.visible, "Pending effects did not expire")
	check(held in fight.hand and held.damage == 41, "Second Retain did not increase damage")
	fight._play_card(held, a)
	check(a.hp == hp_a - 41 and held not in fight.hand, "Retained damage did not resolve")
	check(data.make_card_instance("wolf_lead_the_hunt").damage == 25, "Retain changed the card template")

	_start("wolf")
	a = fight.enemies[0]
	b = fight.enemies[1]
	hp_a = a.hp
	hp_b = b.hp
	fight._play_card(_give("wolf_spirit_fang"), b)
	fight._play_card(_give("wolf_long_night"), null)
	check(b.hp == hp_b - 9, "Spirit Fang lost its immediate hit")
	_advance()
	_advance()
	check(a.hp == hp_a - 30 and b.hp == hp_b - 49, "Long Night should hit both enemies and stack with Spirit Fang")
	fight._play_card(_give("wolf_hunt_signal"), b)
	b.receive_damage(10000, true)
	_advance()
	check(a.hp == hp_a - 30, "Delayed damage repeated")
	_advance()
	check(a.hp == hp_a - 51, "Stalk should retarget a dead enemy")

	_start("wolf")
	a = fight.enemies[0]
	hp_a = a.hp
	fight._play_card(_give("stalk_prey", true), a)
	fight._play_card(_give("wolf_spirit_fang", true), a)
	fight._play_card(_give("wolf_rally_cry", true), null)
	check(a.hp == hp_a - 9 and fight.player_view.block == 11, "Upgraded Spirit Fang and Rally Cry")
	_advance()
	fight._play_card(_give("wolf_close_ranks"), null)
	fight._play_card(_give("wolf_close_ranks", true), null)
	check(fight.player_view.block == 17 + 23, "Close Ranks and Close Ranks+ Block")
	_advance()
	check(a.hp == hp_a - 9 - 19 - 15, "Upgraded Stalk Prey and Spirit Fang delayed damage")

func _check_x_and_fortified() -> void:
	_start("tiger")
	var enemy = fight.enemies[0]
	var hp: int = enemy.hp
	var ambush := _give("tiger_low_ambush")
	fight.energy = 3
	check(fight._attack_preview(ambush, enemy) == "8 × 3", "Low Ambush preview")
	fight._play_card(ambush, enemy)
	check(fight.energy == 0 and enemy.hp == hp - 24, "Low Ambush should spend all Energy for three hits")
	check(not ambush.has("x_paid") and not fight._can_play_card(ambush), "X cost persisted or allowed a zero-Energy play")

	_start("tiger")
	enemy = fight.enemies[0]
	hp = enemy.hp
	var pounce := _give("tiger_ghost_pounce")
	check(not fight._can_play_card(pounce), "Ghost Pounce should require four Energy")
	fight._play_card(_give("tiger_watchful_eyes"), enemy)
	_advance()
	check(pounce in fight.hand and fight.energy == 4, "Watchful Eyes should enable a retained Ghost Pounce")
	fight._play_card(pounce, enemy)
	check(fight.energy == 0 and enemy.hp == hp - 72, "Ghost Pounce should double damage against Vulnerable")

	_start("armadillo")
	fight._play_card(_give("armadillo_jade_harness"), null)
	var wall := _give("armadillo_basalt_wall", true)
	check(fight._calc_card_block(wall) == 22, "Basalt Wall+ preview")
	fight._play_card(wall, null)
	check(fight.player_view.block == 22 and fight.energy == 0, "Basalt Wall+ should spend two Energy for 22 Block")
	_advance()
	check(fight.player_view.block == 6, "Fortified did not cap carried Block")
	fight.player_view.block = 2
	_advance()
	check(fight.player_view.block == 2, "Fortified created new Block")

func _check_relics() -> void:
	_start("tiger", ["foxfire_wick", "silk_spindle", "second_sunrise"])
	fight._play_card(_give("tiger_open_season"), null)
	check(fight.energy == 5, "First Power should trigger Foxfire Wick and Silk Spindle")
	fight._play_card(_give("tiger_dread_call"), null)
	check(fight.energy == 3, "A second Power on the same turn must not grant Energy")
	fight._on_end_turn_pressed()
	fight._play_card(_give("tiger_open_season"), null)
	check(fight.turn_number == 2 and fight.energy == 1, "Only Foxfire Wick should refresh on the extra turn")
	_advance()
	fight._play_card(_give("tiger_open_season", true), null)
	check(fight.energy == fight.max_energy + 1, "A free first Power should trigger Foxfire Wick on the next turn")

	_start("tiger", ["watchful_eye", "sun_vessel", "resting_stone", "second_sunrise"])
	check(fight._draw_btn.face_card == fight.draw_pile.back(), "Watchful Eye did not reveal the next card")
	fight.draw_pile.clear()
	fight._refresh_all_ui()
	check(fight._draw_btn.face_card.is_empty(), "Watchful Eye kept an empty pile face-up")
	fight.energy = 2
	fight.player_view.block = 5
	fight._on_end_turn_pressed()
	check(fight.turn_number == 2 and fight.is_player_turn, "Second Sunrise did not precede the first enemy turn")
	check(fight.energy == 3, "Bonus turn should grant one Energy plus two carried by Sun Vessel")
	check(fight.player_view.block == 11, "Bonus turn should preserve Block including Resting Stone")
	fight._commit_end_turn()
	check(fight.player_view.block == 20, "Resting Stone did not grant three Block per unspent Energy")
	fight._start_player_turn()
	check(fight.energy == fight.max_energy + 3 and fight.player_view.block == 0, "Normal turn should carry Energy but clear Block")
	_advance()
	check(fight.energy == 2 * fight.max_energy + 3, "Sun Vessel lost Energy banked across multiple turns")
	_start("tiger", ["second_sunrise"])
	check(fight._draw_btn.face_card.is_empty(), "Watchful Eye persisted into a new run")
	fight._on_end_turn_pressed()
	check(fight.energy == 1, "Second Sunrise should give just one base Energy without Sun Vessel")
	fight._on_end_turn_pressed()
	check(not fight.is_player_turn, "Second Sunrise chained bonus turns")
