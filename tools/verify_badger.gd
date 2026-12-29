extends SceneTree

# Run via tools/verify.py with disposable saves.
var failures := 0

func _initialize() -> void:
	call_deferred("_check")

func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1

func _check() -> void:
	var run = root.get_node("RunState")
	if not run._run_save_path().begins_with("res://isolated_saves/"):
		quit(2)
		return
	var data = root.get_node("GameData")
	var comp = root.get_node("Compendium")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	var title = main._title_screen
	title._select_hero("badger")
	check(title._embark_btn.disabled and "Legend" in title._desc_lbl.text, "Missing Honey Badger lock")
	run.start_new_run("eagle", run.LEVELS.find("Legend"))
	run.act_index = 3
	main._on_combat_won("boss")
	check(not comp.is_hero_unlocked("badger"), "Act 4 boss unlocked Bristle")
	run.act_index = 4
	main._on_combat_won("combat")
	main._show_end_screen(false)
	check(not comp.is_hero_unlocked("badger"), "Act 5 defeat unlocked Bristle")
	for level in run.LEVELS.size():
		comp.select_profile(level)
		check(not comp.is_hero_unlocked("badger"), "Unlock crossed profiles")
		run.start_new_run(["eagle", "tiger", "chimp"][level], level)
		run.act_index = 4
		main._on_combat_won("boss")
		comp.load_data()
		var legend: bool = run.LEVELS[level] == "Legend"
		check(comp.is_hero_unlocked("badger") == legend, "Wrong Act 5 unlock on " + run.LEVELS[level])
		check(main._reward_screen._unlock_label.visible == legend, "Wrong unlock notification")
		check(not comp.record_act5_boss_clear(level), "Duplicate unlock")
		main._on_reward_finished(true)
		check(comp.is_hero_unlocked("badger") == legend, "Incorrect unlock at end of run")
		check(comp.is_hero_unlocked("python") == (run.LEVELS[level] == "Slayer"), "Python requirement changed")
		var file = FileAccess.open(comp._profile_save_path(level), FileAccess.WRITE)
		file.store_string(JSON.stringify({"history": comp.history, "act5_victory": true}))
		file.close()
		comp.load_data()
		check(comp.is_hero_unlocked("badger") == legend, "Incorrect legacy unlock on " + run.LEVELS[level])
		comp.history.clear()
		comp.save_data()
		comp.load_data()
		check(comp.is_hero_unlocked("badger") == legend, "Incorrect unlock after clearing history")
	comp.select_profile(1)
	check(not comp.is_hero_unlocked("badger"), "Slayer unlock leaked into Legend")
	run.start_new_run("wolf", run.LEVELS.find("Legend"))
	run.act_index = 4
	main._on_reward_finished(true)
	check(comp.is_hero_unlocked("badger"), "Resumed Legend victory ignored")
	comp.select_profile(2)

	main._return_to_title()
	title.refresh_unlocks()
	title._select_hero("badger")
	check(not title._embark_btn.disabled, "Cannot embark after unlocking")
	main._on_hero_chosen("badger", 0)
	var combat = main._combat_screen
	main._show_screen(combat)
	check(run.deck.size() == 10 and run.has_relic("amber_comb"), "Missing starter deck or relic")
	var twist = data.make_card_instance("badger_twist")
	check("Biteback" in data.mechanic_tags(twist) and "Bite" not in data.mechanic_tags(twist), "Shark tag on Biteback")
	combat.start_combat(["royal_lion_guard", "royal_lion_guard"], "combat")
	var player = combat.player_view
	var enemy = combat.enemies[0]
	enemy.statuses.clear()
	enemy.block = 0
	var before = enemy.hp
	check(player.get_status("biteback") == 3, "Amber Comb opening")
	combat._resolve_card_effects(twist, null)
	check(player.get_status("biteback") == 8 and player.block == 7, "Twist Free should stack")
	enemy.current_intent = {"type":"attack", "damage":8}
	await combat._resolve_intent(enemy, enemy.current_intent, "attack", combat._combat_generation)
	check(player.hp == 75 and player.get_status("biteback") == 8 and enemy.hp == before, "Partial block spent Biteback")
	player.gain_block(8)
	enemy.current_intent = {"type":"attack", "damage":4, "hits":2}
	await combat._resolve_intent(enemy, enemy.current_intent, "attack", combat._combat_generation)
	check(player.block == 0 and enemy.hp == before - 8 and player.get_status("biteback") == 0, "Multi-hit counter should fire once")
	combat._resolve_card_effects(data.make_card_instance("badger_musk"), enemy)
	before = enemy.hp
	combat._resolve_card_effects(data.make_card_instance("badger_swipe"), enemy)
	check(enemy.hp == before - 15, "Blind Swipe should benefit from Musk Spray")
	combat._resolve_card_effects(data.make_card_instance("badger_hide"), null)
	before = enemy.hp
	var sting = data.make_card_instance("badger_roll")
	combat.hand.assign([sting])
	combat._play_card(sting, enemy)
	check(enemy.hp == before - 14 and player.get_status("artifact") == 0, "Sting Reversal spends Artifact")
	enemy.hp = before
	var bolt = data.make_card_instance("badger_dash")
	combat.hand.assign([bolt])
	combat._play_card(bolt, enemy)
	check(enemy.hp == before - 4 and player.get_status("artifact") == 0, "Bolt Through works without Artifact")
	enemy.hp = before
	player.add_status("artifact", 2)
	player.add_status("twin_fangs", 1)
	bolt = data.make_card_instance("badger_dash", true)
	combat.hand.assign([bolt])
	combat._play_card(bolt, enemy)
	check(enemy.hp == before - 24 and player.get_status("artifact") == 1, "Echoed Bolt spends only once")
	check("Spend 1 Artifact" in data.get_card_description(sting), "Explain the Artifact cost")
	player.add_status("weak", 1)
	check(player.get_status("weak") == 0 and player.get_status("artifact") == 0, "Artifact should absorb Weak")
	enemy.statuses.clear()
	enemy.hp = 1
	player.add_status("biteback", 1)
	enemy.current_intent = {"type":"attack", "damage":4, "hits":2, "debuffs":{"weak":1}}
	await combat._resolve_intent(enemy, enemy.current_intent, "attack", combat._combat_generation)
	check(enemy.dead and player.block == 4 and player.get_status("weak") == 0, "Lethal counter must stop follow-up effects")
	run.add_relic("broken_fang")
	combat.start_combat(["royal_lion_guard"], "combat")
	player = combat.player_view
	check(player.block == 5 and player.get_status("artifact") == 1, "Broken Fang opening")
	combat._resolve_card_effects(data.make_card_instance("badger_glare"), null)
	combat._start_player_turn()
	check(player.get_status("biteback") == 11, "Biteback carry and turn triggers")
	main.queue_free()
	root.get_node("AudioManager").stop_score()
	await create_timer(2.0).timeout
	print("Bristle unlocks, profile migration and defensive builds · %d failures" % failures)
	quit(1 if failures else 0)
