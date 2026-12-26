extends SceneTree

# Disposable saves only. Exercise actual card resolution, HUD and victory input.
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
	for card in data.CARDS.values():
		check("bleed" not in data.get_card_description(card).to_lower(), "Obsolete text on " + card.name)
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	var fight = main._combat_screen
	run.start_new_run("tiger")
	main._show_screen(fight)
	var foes = ["royal_lion_guard", "royal_lion_guard"]
	fight.start_combat(foes, "combat")
	var a = fight.enemies[0]
	var b = fight.enemies[1]
	var gouge = data.make_card_instance("bleed_slash")
	var grip = data.make_card_instance("tiger_barbed_grip")
	fight._guardian_state.destiny = 1
	fight.player_view.add_status("destiny", 1)
	fight.hand.append(gouge)
	var hp = a.hp
	fight._play_card(gouge, a)
	check(hp - a.hp == 21, "A repeated attack primed its own Combo")
	check(fight._calc_hit_damage(gouge, a) == 14 and fight._calc_hit_damage(gouge, b) == 7, "Combo target")
	check(fight._calc_card_block(grip) == 12, "Barbed Grip Combo")
	for id in ["tiger_barbed_grip", "tiger_track_the_wound", "tiger_red_harvest"]:
		var skill = data.make_card_instance(id)
		check(skill.target == "self" and not fight._predator_bonus(skill, null).is_empty(), "Untargeted Combo " + id)
	fight._resolve_card_effects(grip, null)
	check(fight.player_view.block == 12, "Barbed Grip should grant its bonus once")
	fight._start_player_turn()
	check(fight._calc_card_block(grip) == 6, "Untargeted Combo persisted")
	check(fight._calc_hit_damage(gouge, a) == 7, "Combo persisted between turns")

	run.start_new_run("shark")
	fight.start_combat(foes, "combat")
	fight.try_use_potion(0)
	check(fight.enemies.all(func(e): return e.get_status("vulnerable") == 2), "Crimson Extract targets")
	_check_frenzy_skills(fight, data, foes)
	fight.start_combat(foes, "combat")
	a = fight.enemies[0]
	b = fight.enemies[1]
	a.max_hp = 100
	a.hp = 51
	var frenzy = data.make_card_instance("feeding_frenzy")
	var bite = data.make_card_instance("serrated_bite")
	var energy = fight.energy
	check(fight._attack_preview(frenzy, a) == "9 + 4 × 2", "Serrated Tooth preview")
	fight._resolve_card_effects(frenzy, a)
	check(a.hp == 34 and energy == fight.energy, "Multi-hit crossed half HP or applied Tooth more than once")
	fight._resolve_card_effects(frenzy, a)
	check(a.hp == 22 and energy + 1 == fight.energy, "Frenzy refund")
	a.hp = 50
	fight._start_player_turn()
	check(fight._calc_hit_damage(bite, a) == 16 and fight._calc_hit_damage(bite, b) == 13, "Frenzy threshold or Tooth reset")
	fight._resolve_card_effects(data.make_card_instance("deep_dive"), null)
	check(fight._calc_hit_damage(bite, a) == 16, "Submerge added passive damage")
	check(fight._calc_hit_damage(data.make_card_instance("breach_strike"), a) == 30, "Breach while submerged")
	var max_hp = run.max_hp
	var devour = data.make_card_instance("megalodon_jaws")
	fight._resolve_card_effects(devour, a)
	check(run.max_hp == max_hp, "Devour rewarded a nonlethal hit")
	a.hp = 1
	fight._resolve_card_effects(devour, a)
	check(run.max_hp == max_hp + 2 and a.dead, "Devour missing kill reward")

	run.start_new_run("tiger")
	run.hp -= 20
	run.add_relic("ivory_heart")
	run.add_relic("hunters_compass")
	fight.combat_won.disconnect(main._on_combat_won)
	var wins := []
	var pulses := []
	fight.combat_won.connect(func(_kind, _cub): wins.append(true))
	run.relic_triggered.connect(func(id): pulses.append(id))
	var hud = main._top_hud
	hud.show()
	hud.refresh()
	var badge = hud._relic_badges.ivory_heart
	fight.start_combat(["lioness_scout"], "combat")
	hp = run.hp
	max_hp = run.max_hp
	var gold = run.gold
	fight.enemies[0].receive_damage(10000, true)
	fight._check_combat_end()
	fight._check_combat_end()
	check(fight.victory_active and pulses.is_empty(), "Victory rewards fired on final hit")
	await create_timer(0.25).timeout
	check(pulses.is_empty(), "Missing pause after the final blow")
	await create_timer(0.4).timeout
	check(fight._banner_label.text == "VICTORY!", "Victory banner should accompany first reward")
	check(fight.player_view._rig._anim_state == "idle", "Victory rewards should leave the hero idle")
	check(pulses == ["ivory_heart"] and run.max_hp == max_hp + 1, "First reward timing")
	check(hud._relic_badges.ivory_heart == badge and badge.has_meta("pulse"), "HUD refresh removed the relic pulse")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	fight._input(click)
	await process_frame
	await process_frame
	check(wins.size() == 1 and pulses == ["ivory_heart", "savage_fang", "hunters_compass"], "Skip lost or duplicated victory effects")
	check(run.hp == hp + 7 and run.gold == gold + 15, "Victory reward totals")
	fight.stop_combat()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(2).timeout
	print("Tiger, Shark and victory checks · %d failures" % failures)
	quit(int(failures > 0))

func _check_frenzy_skills(fight, data, foes) -> void:
	for upgraded in [false, true]:
		fight.start_combat(foes, "combat")
		var a = fight.enemies[0]
		var b = fight.enemies[1]
		b.max_hp = 100
		b.hp = 51
		var current = data.make_card_instance("shark_blood_current", upgraded)
		var taste = data.make_card_instance("shark_taste_of_iron", upgraded)
		var coral = data.make_card_instance("shark_coral_cut", upgraded)
		for skill in [current, taste, coral]:
			check(skill.target == "self" and fight._predator_bonus(skill, null).is_empty(), "Unexpected target or early Frenzy on " + skill.name)
		check(fight._calc_card_block(coral) == coral.block, "Coral Cut above half HP")
		b.hp = 50
		fight.hand.assign([current, taste, coral])
		fight._refresh_all_ui()
		check(fight._hand_widgets.all(func(w): return w.conditional_active), "Frenzy skills should glow at half HP")
		var preview = fight._hand_widgets[2]._desc_rtl.get_parsed_text()
		check(str(coral.block + 8) in preview and "8 more" not in preview, "Coral Cut counted Frenzy twice in its preview")
		var energy = fight.energy
		fight._play_card(current, null)
		check(fight.energy == energy and fight.hand.size() == 2 + current.draw, "Blood Current draw or refund")
		a.hp = 1
		var hand_size = fight.hand.size()
		fight._play_card(taste, null)
		check(fight.hand.size() == hand_size + (2 if upgraded else 1), "Taste of Iron should award one bonus for two wounded enemies")
		fight._play_card(coral, null)
		check(fight.player_view.block == coral.block + 8, "Coral Cut should award one bonus")
		b.receive_damage(10000, true)
		a.hp = a.max_hp
		check(fight._predator_bonus(current, null).is_empty(), "Defeated enemies must not trigger Frenzy")
