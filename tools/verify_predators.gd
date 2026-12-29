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
	await _check_poses(main, fight, data)
	var foes = ["royal_lion_guard", "royal_lion_guard"]
	for upgraded in [false, true]:
		fight.start_combat(foes, "combat")
		var claw = data.make_card_instance("rending_claw", upgraded)
		fight.hand.assign([claw])
		var target = fight.enemies[0]
		var before_claw = target.hp
		var damage = 18 if upgraded else 14
		check(claw.cost == 2 and fight._calc_hit_damage(claw, target) == damage, "Rending Claw preview")
		fight._play_card(claw, target)
		check(before_claw - target.hp == damage and target.get_status("vulnerable") == (3 if upgraded else 2), "Rending Claw resolution")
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
	check(fight._calc_hit_damage(gouge, a) == 18 and fight._calc_hit_damage(gouge, b) == 7, "Combo target")
	check(fight._attack_preview(gouge, a) == "18" and fight._calc_hit_damage(data.make_card_instance("bleed_slash", true), a) == 24, "Combo preview and upgrade")
	check("11 more damage" in data.get_card_description(gouge) and "11 more damage" in data.get_card_description_bbcode(gouge), "Gouge includes the flat bonus once")
	check(fight._calc_hit_damage(data.make_card_instance("king_slayer"), a) == 40, "Apply the flat bonus after doubling")
	check(fight._calc_hit_damage(data.make_card_instance("hemorrhage"), a) == 12, "Combo also boosts healing attacks")
	check(fight._calc_hit_damage(data.make_card_instance("tiger_briar_rush"), a) == 19, "Combo also boosts Energy attacks")
	check(fight._calc_card_block(grip) == 14, "Barbed Grip Combo")
	for id in ["tiger_barbed_grip", "tiger_track_the_wound", "tiger_red_harvest"]:
		var skill = data.make_card_instance(id)
		check(skill.target == "self" and not fight._predator_bonus(skill, null).is_empty(), "Untargeted Combo " + id)
	fight._resolve_card_effects(grip, null)
	check(fight.player_view.block == 14, "Barbed Grip should grant its bonus once")
	var arc = data.make_card_instance("tiger_red_arc")
	arc.hits = 2
	var before_a = a.hp
	var before_b = b.hp
	fight._resolve_card_effects(arc, null)
	check(before_a - a.hp == 26 and before_b - b.hp == 10, "Area Combo must apply per hit only on the primed target")
	fight._start_player_turn()
	check(fight._calc_card_block(grip) == 8, "Untargeted Combo persisted")
	check(fight._calc_hit_damage(gouge, a) == 7, "Combo persisted between turns")

	var unstoppable = data.make_card_instance("tiger_unstoppable")
	var opening = run.BlessingCards.restore({"id":unstoppable.id,"upgraded":true})
	check(unstoppable.cost == 0 and not unstoppable.has("opening") and opening.opening and opening.cost == 0, "Unstoppable+ opens for free")
	run.deck.append(opening)
	fight.start_combat(foes,"combat")
	run.deck.pop_back()
	check(fight.hand.front().id == unstoppable.id, "Unstoppable+ in opening hand")
	fight._play_card(fight.hand.front(), null)
	fight._resolve_card_effects(arc, null)
	check(fight.player_view.block == 0, "Unprimed area attack must not grant Block")
	fight._resolve_card_effects(arc, null)
	check(fight.player_view.block == 4, "One Unstoppable trigger across hits and targets")
	fight._resolve_card_effects(arc, null, true)
	check(fight.player_view.block == 4, "A repeat must not trigger Unstoppable twice")
	fight._resolve_card_effects(unstoppable, null)
	fight._resolve_card_effects(grip, null)
	check(fight.player_view.block == 26, "Combo skills should grant stacked Unstoppable Block")
	_check_prowl(fight, data, foes)
	run.start_new_run("shark")
	fight.start_combat(foes, "combat")
	fight.try_use_potion(0)
	check(fight.enemies.all(func(e): return e.get_status("vulnerable") == 2), "Crimson Extract targets")
	_check_transform(fight, data, foes)
	fight.start_combat(foes, "combat")
	a = fight.enemies[0]
	b = fight.enemies[1]
	a.max_hp = 100
	a.hp = 51
	var triple = data.make_card_instance("feeding_frenzy")
	var bite = data.make_card_instance("serrated_bite")
	var energy = fight.energy
	check(fight._attack_preview(triple, a) == "9 + 4 × 2", "Serrated Tooth preview")
	fight._resolve_card_effects(triple, a)
	check(a.hp == 34 and energy == fight.energy, "Multi-hit crossed half HP or applied Tooth more than once")
	fight._resolve_card_effects(triple, a)
	check(a.hp == 22 and energy == fight.energy, "Triple Snap should not refund Energy")
	a.hp = 50
	fight._start_player_turn()
	check(fight._calc_hit_damage(bite, a) == 9 and fight._calc_hit_damage(bite, b) == 14, "Tooth reset or unexpected half-HP effect")
	var surface = data.make_card_instance("shark_surface_break")
	var improved = data.make_card_instance("shark_surface_break", true)
	check(fight._play_cost(surface) == 1 and fight._calc_card_block(surface) == 4 and fight._calc_hit_damage(surface, a) == 10, "Surface Break")
	check(fight._play_cost(improved) == 1 and fight._calc_hit_damage(improved, a) == 14, "Surface Break+")
	var coil = data.make_card_instance("shark_riptide_coil")
	check(fight._calc_hit_damage(coil, a) == 9, "Riptide Coil without Submerge")
	fight._resolve_card_effects(data.make_card_instance("deep_dive"), null)
	check(fight._calc_hit_damage(surface, a) == 20 and fight._calc_hit_damage(improved, a) == 28, "Submerged Surface Break")
	check(fight._calc_hit_damage(coil, a) == 18, "Riptide Coil doubles while submerged")
	check(fight._calc_hit_damage(bite, a) == 9, "Submerge added passive damage")
	check(fight._calc_hit_damage(data.make_card_instance("breach_strike"), a) == 36, "Breach while submerged")
	var max_hp = run.max_hp
	var devour = data.make_card_instance("megalodon_jaws")
	fight._resolve_card_effects(devour, a)
	check(run.max_hp == max_hp, "Devour rewarded a nonlethal hit")
	a.hp = 1
	fight._resolve_card_effects(devour, a)
	check(run.max_hp == max_hp + 2 and a.dead, "Devour missing kill reward")

	run.start_new_run("tiger")
	run.hp -= 20
	run.add_relic("crimson_vial")
	run.add_relic("hunters_compass")
	fight.combat_won.disconnect(main._on_combat_won)
	var wins := []
	var pulses := []
	fight.combat_won.connect(func(_kind, _cub): wins.append(true))
	run.relic_triggered.connect(func(id): pulses.append(id))
	var hud = main._top_hud
	hud.show()
	hud.refresh()
	var badge = hud._relic_badges.savage_fang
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
	check(pulses == ["savage_fang"] and run.hp == hp + 6, "First reward timing")
	check(hud._relic_badges.savage_fang == badge and badge.has_meta("pulse"), "HUD refresh removed the relic pulse")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	fight._input(click)
	await process_frame
	await process_frame
	check(wins.size() == 1 and pulses == ["savage_fang", "crimson_vial", "hunters_compass"], "Skip lost or duplicated victory effects")
	check(run.hp == hp + 9 and run.gold == gold + 15, "Victory reward totals")
	fight.stop_combat()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(2).timeout
	print("Tiger, Shark and victory checks · %d failures" % failures)
	quit(int(failures > 0))

func _check_prowl(fight, data, foes) -> void:
	var totem = data.make_card_instance("ancient_totem", true)
	check(totem.buffs.metallicize == 3 and totem.buffs.regen == 3, "Ancient Totem+ should add one of each")
	fight.start_combat(foes,"combat")
	var lift = data.make_card_instance("tiger_boulder_lift", true)
	check(not "this turn" in data.get_card_description(lift), "Boulder Lift text")
	fight.hand.assign([lift, data.make_card_instance("tiger_dawn_ritual")])
	fight._play_card(lift,null)
	fight._play_card(fight.hand[0],null)
	fight._commit_end_turn()
	fight._start_player_turn()
	var next = data.make_card_instance("tiger_heavy_paws")
	fight.hand.assign([next])
	check(fight._play_cost(next) == 1 and fight.player_view.get_status("prowl_discount") == 0, "Only Boulder Lift should carry over")
	fight._play_card(next,fight.enemies[0])
	check(fight._play_cost(next) == 2, "Boulder Lift should apply once")
	var run = fight.run_state
	var base = data.make_card_instance("predator_stance")
	var upgraded = run.BlessingCards.restore({"id":base.id, "upgraded":true})
	check(base.cost == 1 and not base.get("opening", false), "Base Prowl should draw normally")
	check(upgraded.cost == 0 and upgraded.get("opening", false), "Prowl+ should open for free after a save or LAN restore")
	check(data.get_card_description_bbcode(upgraded).contains("Opening hand") and not data.get_card_description(base).contains("Opening hand"), "Show opening hand on Prowl+ only")
	run.deck.append(upgraded)
	fight.start_combat(foes, "combat")
	run.deck.pop_back()
	check(fight.hand.size() == 5 and fight.hand[0].id == base.id and fight.hand[0].upgraded, "Prowl+ should take a normal opening slot")
	var player = fight.player_view
	var enemy = fight.enemies[0]
	enemy.hp = 500
	enemy.max_hp = 500
	fight.hand.clear()
	for id in ["tiger_defend", "predator_stance", "tiger_defend", "apex_fury", "apex_predator", "tiger_trunk_splitter", "tiger_heavy_paws", "tiger_strike"]:
		fight.hand.append(data.make_card_instance(id))
	fight.energy = 7
	var heavy = fight.hand[6]
	fight._play_card(fight.hand[0], null)
	fight._play_card(fight.hand[0], null)
	check(fight._play_cost(heavy) == 2, "Prowl counted an earlier Skill")
	fight._play_card(fight.hand[0], null)
	check(fight._play_cost(heavy) == 1 and heavy.cost == 2, "Prowl mutated the card")
	for i in 3: fight._play_card(fight.hand[0], null)
	check(fight.energy == 0 and fight._can_play_card(heavy) and fight._hand_widgets[0]._cost_label.text == "0", "Zero-cost Attack")
	check("replay" in fight._attack_preview(heavy,enemy), "Missing Twin Fangs preview")
	fight._play_card(heavy, enemy)
	check(enemy.hp == 474 and fight.attacks_played_this_turn == 1 and fight.discard_pile.count(heavy) == 1, "Repeat must resolve twice and spend one card")
	check(player.block == 15 and fight.hand.size() == 2, "Prowl Powers should trigger once")
	check(not fight._can_play_card(fight.hand[0]) and fight._hand_widgets[0]._cost_label.text == "1", "Discount persisted after Attack")
	fight.energy = 5
	fight.hand.assign([data.make_card_instance("tiger_sunlit_hide"),data.make_card_instance("tiger_trunk_splitter",true)])
	fight.draw_pile.append(data.make_card_instance("tiger_strike"))
	fight._play_card(fight.hand[0],null)
	check(fight._play_cost(fight.hand.back()) == 0, "New draw did not receive Prowl")
	fight._play_card(fight.hand.back(),enemy)
	check(player.block == 22 and fight.hand.size() == 2 and enemy.hp == 468, "Second discount, Block limit or repeat reset")
	fight._play_card(fight.hand[0],null)
	fight._commit_end_turn()
	check(player.get_status("prowl_discount") == 0 and player.get_status("twin_fangs") == 0 and player.get_status("prowl") == 1, "Turn boundary")
	fight.start_combat(foes, "combat")
	fight.hand.clear()
	for id in ["tiger_boulder_lift","tiger_dawn_ritual","tiger_fault_line","tiger_trunk_splitter","tiger_low_ambush"]:
		fight.hand.append(data.make_card_instance(id))
	fight.energy = 6
	for i in 2: fight._play_card(fight.hand[0],null)
	check(player.get_status("prowl") == 0 and fight._play_cost(fight.hand[0]) == 0, "Standalone discounts or combat reset")
	var other = fight.enemies[1]
	var hp = other.hp
	fight._play_card(fight.hand[0],null)
	check(other.hp == hp - 16 and player.get_status("prowl_discount") == 0, "AoE discount")
	fight._play_card(fight.hand[0],null)
	fight.enemies[0].hp = 200
	fight._play_card(fight.hand[0],fight.enemies[0])
	check(fight.enemies[0].hp == 152 and fight.energy == 0, "Repeated X Attack must reuse actual Energy paid")

func _check_transform(fight, data, foes) -> void:
	check("shark_bite" not in data.get_reward_card_pool("shark"), "Bite leaked into rewards")
	check(("Starts at %d damage" % data.CARDS.shark_bite.damage) in load("res://scripts/ui/KeywordTooltip.gd").description_for("Bite", {}), "Bite tooltip matches base damage")
	check("All Bites gain 1 damage this combat." in data.get_card_description(data.make_card_instance("shark_bite")), "Bite describes per-play growth")
	check(not fight._bite_label.visible, "Starter Shark should not show a Bite counter")
	for card in fight.run_state.deck:
		check(not fight.Flow.creates_bites(card) and "Bite" not in card.name and "Bite" not in data.get_card_description(card), "Bite in starter deck")
	check(fight.run_state.deck.any(func(c): return c.name == "Rushing Jaws" and c.damage == 9 and c.debuffs.weak == 1), "Missing neutral Shark attack")
	for card in data.CARDS.values():
		check(card.has("transform_hand") == (card.id == "shark_taste_of_iron"), "Unexpected Transform on " + card.id)
		if card.hero == "shark":
			check(not card.has("frenzy") and "Frenzy" not in data.get_card_description(card), "Retired Shark bonus on " + card.id)
	for upgraded in [false, true]:
		fight.start_combat(foes, "combat")
		var deck = fight.run_state.deck.duplicate(true)
		var target = fight.enemies[0]
		var taste = data.make_card_instance("shark_taste_of_iron", upgraded)
		var another = data.make_card_instance("shark_taste_of_iron")
		var hunt = data.make_card_instance("shark_hunting_run")
		fight.hand.assign([taste, another, hunt, data.make_card_instance("dazed"), data.make_card_instance("shark_defend")])
		fight.draw_pile.clear()
		for i in 6: fight.draw_pile.append(data.make_card_instance("shark_strike"))
		fight._refresh_all_ui()
		check(fight.Flow.next_bite_damage(fight) == 4, "Bites reset each combat")
		fight._play_card(taste, null)
		check(fight.hand.size() == (5 if upgraded else 4) and fight.Flow.pick(fight) == "transform_hand", "Draw then choose")
		check(fight._transform_hint.visible and (not fight._choice_panel or not fight._choice_panel.visible), "Transform should stay in hand")
		check(fight._bite_label.visible and fight._bite_label.text == "Bite · 4 dmg", "Current Bite damage")
		fight._choose_card(-1)
		check(fight.Flow.bites_played(fight) == 0, "Invalid selection counted")
		check(fight._hand_widgets[2].transform_target, "Dazed can be transformed")
		fight._hand_widgets[2].card_pressed.emit(fight._hand_widgets[2],Vector2.ZERO)
		check(not fight._transform_hint.visible and fight._dragging_card.is_empty(), "In-place Transform without dragging")
		var first = fight.hand[2]
		check(first.id == "shark_bite" and first.damage == 4 and first.cost == 0, "Transform a Dazed")
		fight._play_card(another, null)
		check(fight._transform_hint.visible, "Second Bite preview")
		check(not fight._hand_widgets[1].transform_target, "Existing Bite must not glow")
		fight._hand_widgets[1].card_pressed.emit(fight._hand_widgets[1],Vector2.ZERO)
		check(fight.Flow.pick(fight) == "transform_hand", "Bite cannot transform itself")
		var key := InputEventKey.new()
		key.keycode = KEY_3
		key.pressed = true
		fight._input(key)
		var second = fight.hand[2]
		check(second.damage == 4 and first.damage == 4 and fight.Flow.next_bite_damage(fight) == 4, "Creating Bites does not increase damage")
		check(fight._calc_hit_damage(hunt,target) == 7 + 5, "Hunting Run ignores unplayed Bites")
		var n = fight.hand.size()
		var hp = target.hp
		var energy = fight.energy
		fight._play_card(second, target)
		check(first.damage == 5 and second.damage == 5 and fight._calc_hit_damage(hunt,target) == 10, "First play strengthens every Bite")
		fight._play_card(first, target)
		check(first.damage == 6 and second.damage == 6 and fight.Flow.next_bite_damage(fight) == 6 and fight._calc_hit_damage(hunt,target) == 13, "Second play strengthens exhausted and future Bites")
		check(fight._calc_hit_damage(data.make_card_instance("thrash"), target) == 10, "Thrash gains 2 per played Bite")
		check(target.hp == hp - 14 and fight.energy == energy and fight.hand.size() == n, "Free Bites draw one each, Tooth applies once")
		check(fight.exhaust_pile.has(first) and fight.exhaust_pile.has(second), "Both Bites Exhaust")
		check(fight.run_state.deck == deck, "Combat transformations edited permanent deck")
		check(fight._bite_label.text == "Bite · 6 dmg", "Live Bite damage indicator")
		# All other generators put current-strength Bites into discard, even with a full hand.
		fight.energy = 5
		fight.discard_pile.clear()
		fight.draw_pile.clear()
		var current = data.make_card_instance("shark_blood_current", upgraded)
		for i in current.draw: fight.draw_pile.append(data.make_card_instance("shark_strike"))
		fight.hand.assign([current])
		fight._play_card(current, null)
		check(fight.hand.size() == current.draw and fight.hand.all(func(c): return c.id == "shark_strike"), "Blood Current draws before adding a Bite")
		var coral = data.make_card_instance("shark_coral_cut", upgraded)
		fight.hand.append(coral)
		fight._play_card(coral,null)
		check(fight.player_view.block == coral.block and fight.Flow.pick(fight) == "", "Coral Cut blocks without Transform")
		var wave = data.make_card_instance("shark_red_wake", upgraded)
		var other = fight.enemies[1]
		var before = [target.hp,other.hp]
		fight.hand.append(wave)
		fight._play_card(wave,null)
		var damage = 8 if upgraded else 5
		check(target.hp == before[0]-damage and other.hp == before[1]-damage-5 and not fight._transform_hint.visible, "Red Wake hits both without Transform")
		var trail = data.make_card_instance("blood_trail", upgraded)
		while fight.hand.size() < 9: fight.hand.append(data.make_card_instance("shark_defend"))
		fight.hand.append(trail)
		fight._play_card(trail,null)
		var stored = fight.discard_pile.filter(func(c): return c.id == "shark_bite")
		check(stored.size() == (6 if upgraded else 5) and stored.all(func(c): return c.damage == 6), "Bites belong in discard at current damage")
		check(fight.hand.size() == 9 and fight.exhaust_pile.has(trail) and fight.Flow.bites_played(fight) == 2, "Blood Trail ignores hand limit without playing Bites")
		fight.hand.clear()
		fight._draw_cards(fight.discard_pile.size())
		check(fight.hand.filter(func(c): return c.id == "shark_bite").size() == stored.size(), "Bites should arrive on the next shuffle")
		fight.hand.assign([data.make_card_instance("shark_taste_of_iron")])
		fight._play_card(fight.hand[0], null)
		check(fight.Flow.pick(fight) == "" and fight.Flow.bites_played(fight) == 2, "Taste of Iron without a valid target")

	# Only a play should heal or strengthen Bites, even with an Attack echo.
	fight.start_combat(foes, "combat")
	var run = fight.run_state
	var wounded = run.max_hp - 2
	run.hp = wounded
	fight.player_view.hp = wounded
	var blood = data.make_card_instance("shark_deep_cuts")
	var teeth = data.make_card_instance("shark_circling_teeth")
	var recall = data.make_card_instance("shark_red_bloom")
	fight.hand.assign([blood, teeth])
	fight._play_card(blood, null)
	fight._play_card(teeth, null)
	check(not fight.Flow.available(fight, recall), "Empty Feeding Time")
	var bite = fight.Flow.make_bite(fight)
	fight.hand.append(bite)
	check(run.hp == wounded and fight.player_view.hp == wounded, "Bite creation should not heal")
	fight._guardian_state.destiny = 1
	fight.player_view.add_status("destiny", 1)
	fight._play_card(bite, fight.enemies[0])
	check(run.hp == wounded + 1 and fight.player_view.hp == run.hp and bite.damage == 5, "Echoed Bite heals and grows once")
	fight._commit_end_turn()
	fight._start_player_turn()
	var created = fight.discard_pile.filter(func(c): return c.id == "shark_bite")
	check(created.size() == 1 and created[0].damage == 5 and run.hp == wounded + 1 and not fight.hand.has(created[0]), "Circling Teeth adds one current Bite to discard without healing")
	fight.hand.append(recall)
	fight._play_card(recall, null)
	check(fight.exhaust_pile.has(recall) and not fight.discard_pile.has(recall), "Feeding Time must Exhaust after resolving")
	check(fight.energy == 0 and fight.hand.has(bite) and fight.Flow.exhausted_bites(fight) == 0 and run.hp == wounded + 1, "Feeding Time returns Bites without healing")
	# Leave a card for Bite to draw so it cannot reshuffle the discard before growth.
	fight.draw_pile.assign([data.make_card_instance("shark_strike")])
	fight._play_card(bite, fight.enemies[0])
	check(fight.discard_pile.has(created[0]) and created[0].damage == 6, "Playing a Bite grows discarded Bites")
	fight._draw_cards(1)
	fight._play_card(fight.hand.back(), fight.enemies[0])
	check(run.hp == run.max_hp and fight.player_view.hp == run.max_hp and bite.damage == 7, "Recovered Bites heal up to Max HP")
	fight.energy = 3
	recall = data.make_card_instance("shark_red_bloom", true)
	fight.hand.assign([recall])
	for i in 9: fight.hand.append(data.make_card_instance("shark_strike"))
	fight._play_card(recall, null)
	check(fight.hand.size() == 10 and fight.Flow.exhausted_bites(fight) == 1, "Excess Bites stay exhausted")


func _check_poses(main, fight, data) -> void:
	var ally = fight.player_view
	ally.setup_player(data.HEROES.anteater,50,50,0.78)
	await process_frame
	await process_frame
	check(ally._rig.scale == Vector2.ONE, "Moundwarden starting scale")
	ally.max_hp = 79
	ally._process(1.0)
	check(ally._rig.scale.x > 1.0 and ally._rig.scale.x < 1.35, "Max HP should increase ally size")
	ally.max_hp = 300
	ally._process(1.0)
	check(is_equal_approx(ally._rig.scale.x,1.35), "Moundwarden size cap")
	fight.start_combat(["reed_stalker","bone_kite","royal_lion_guard","boss_jade_queen","royal_rhino"],"combat")
	var styles = {}
	for e in fight.enemies:
		# A guest may receive many snapshots of the same kill.
		var packet = main.coop._fields(e,main.coop.FIGHTER)
		packet.dead = true
		packet.hp = 0
		main.coop._sync_fighter(e,packet)
		var pose = e._rig.defeat
		main.coop._sync_fighter(e,packet)
		check(e.visible and e._rig.defeat == pose and not e.targetable,"Repeated sync interrupted defeat")
		styles[pose.style] = true
		pose.pose(e._rig,0.6)
		check(e._rig._deformed_verts != e._rig._rest_verts and pose.colors.size() == e._rig._uvs.size(), "Missing enemy pose")
	check(styles.size() == 5, "Enemy defeat variety")
	await create_timer(1.25).timeout
	for e in fight.enemies:
		check(not e.visible, "Enemy did not finish fading")
