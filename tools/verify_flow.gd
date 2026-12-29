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
	await _check_card_tips()
	_check_dredge()
	_check_chimp()
	_check_discard()
	_check_volley()
	_check_fuse()
	_check_colony_instinct()
	_check_drag_fusion()
	await _check_hunt()
	_check_foresight()
	_check_growth()
	_survey()
	await _check_loot_transition(main)
	fight.stop_combat()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	await create_timer(0.4).timeout
	print("Discard, spectral copies, fusion, foresight and growth · %d failures" % failures)
	quit(int(failures > 0))

func _check_loot_transition(main) -> void:
	main._on_hero_chosen("anteater")
	main._show_screen(fight)
	fight.start_combat(["cheetah_sprinter", "black_panther"], "combat")
	await process_frame
	await process_frame
	var hero_x: float = fight.player_view.global_position.x - fight._arena_row.global_position.x
	for enemy in fight.enemies: enemy.receive_damage(10000, true)
	fight._check_combat_end()
	await fight.combat_won
	await process_frame
	var loot = main._reward_screen
	var hud = main._top_hud
	check(fight.visible and fight.input_blocked and not loot._bg_rect.visible, "Loot must keep a noninteractive battlefield")
	# Ignore whole-arena shake and fractional container rounding.
	var settled_x: float = fight.player_view.global_position.x - fight._arena_row.global_position.x
	check(absf(hero_x - settled_x) <= 1.0, "Hero moved behind loot after victory")
	main._on_hud_map_toggled()
	check(not fight.visible, "Map peek did not cover battlefield")
	main._close_map_peek()
	check(fight.visible and fight.input_blocked and main._current_screen == loot, "Map peek lost loot backdrop")
	for entry in loot._rewards_vbox.get_children():
		if entry != loot._entries.cards: entry.pressed.emit()
	loot._entries.cards.pressed.emit()
	var card = loot._cards_row.get_child(0)
	var before: int = run.deck.size()
	card.card_clicked.emit(card)
	card.card_clicked.emit(card)
	check(run.deck.size() == before + 1 and hud._flights.get_child_count() == 1, "Reward card must fly and apply exactly once")
	check(main._current_screen == main._map_screen and not fight.visible, "Flight delayed auto-return to map")
	run.add_gold(16)
	run.add_gold(12)
	hud.refresh()
	await create_timer(0.7).timeout
	check(hud._gold_label.text == str(run.gold) and hud._flights.get_child_count() == 0, "Reward effects did not settle")
	run.add_gold(10)
	run.gold -= 5
	hud.refresh()
	await create_timer(0.45).timeout
	check(hud._gold_label.text == str(run.gold), "Interrupted gold count overwrote spending")
	main._open_treasure()
	check(loot._bg_rect.visible and not fight.visible, "Treasure reused previous battlefield")
	main._show_screen(fight)
	check(not fight.input_blocked and fight._bottom_dock.modulate.a == 1.0, "Battle HUD not restored")

func _start(hero: String, ids: Array) -> void:
	run.start_new_run(hero)
	run.relics.clear()
	fight.start_combat(["boss_lion_emperor"], "boss")
	fight.hand.clear()
	fight.draw_pile.clear()
	for id in ids: fight.hand.append(data.make_card_instance(id))
	fight._refresh_all_ui()

func _play(i := 0) -> void:
	var c = fight.hand[i]
	fight._play_card(c,fight.enemies[0] if c.target == "enemy" else null)

func _check_card_tips() -> void:
	var audio = root.get_node("AudioManager")
	var original_size: int = audio.reading_size
	_start("wolf", ["wolf_winter_pursuit", "wolf_defend", "wolf_strike", "wolf_defend", "wolf_strike",
		"anteater_moss_mantle", "wolf_defend", "wolf_strike", "wolf_defend", "python_bend"])
	await process_frame
	await process_frame
	var tip = fight._keyword_tooltip
	for slot in [0, 5, 9]:
		audio.reading_size = 14 if slot == 0 else 18
		var widget = fight._hand_widgets[slot]
		widget.card_hovered.emit(widget, true)
		await create_timer(0.15).timeout
		var box: Rect2 = tip.get_global_rect()
		check(tip.visible and fight.get_viewport_rect().encloses(box), "Card tip outside viewport")
		for other in fight._hand_widgets:
			var card_rect: Rect2 = other.get_global_transform() * Rect2(Vector2.ZERO, other.size)
			check(box.end.y < card_rect.position.y, "Card tip overlaps hand")
		var text: String = tip._text.get_parsed_text()
		if slot == 0:
			check(tip._text.get_line_count() == 1 and "Rapid Attacks" in text and "Winter Pursuit" not in text, "Compact Winter Pursuit tip")
		elif slot == 5:
			check("Moss Queen" in text and "copies made" in text, "Merge preview and counter")
		else:
			check("Ancient Fang" in text, "Shed evolution preview")
		widget.card_hovered.emit(widget, false)
		check(not tip.visible, "Card tip remained after hover")
	audio.reading_size = original_size

func _check_dredge() -> void:
	check("shark_dredge" in data.get_reward_card_pool("shark","rare"), "Dredge missing from rare Shark rewards")
	_start("shark", ["shark_dredge","shark_strike"])
	var skill = fight.hand[0]
	var held = fight.hand[1]
	var discarded = data.make_card_instance("shark_defend")
	fight.discard_pile.append(discarded)
	check(not fight.Flow.available(fight,skill), "Discard alone cannot fuel Dredge")
	var bite = fight.Flow.make_bite(fight)
	fight.exhaust_pile.append(bite)
	check(fight.Flow.available(fight,skill), "Dredge with an empty draw pile")
	var attack = data.make_card_instance("blood_trail",true)
	fight.draw_pile.assign([attack,data.make_card_instance("dazed")])
	fight.player_view.add_status("exhaust_block",1)
	_play()
	check(fight.hand.size() == 4 and is_same(fight.hand[0], held) and fight.hand.has(attack) and fight.hand.has(bite), "Dredge preserves held cards and returns old and new Exhausts")
	check(fight.player_view.block == 3 and fight.energy == 1, "Dredge triggers Exhaust per card and on itself")
	check(fight.draw_pile.is_empty() and fight.discard_pile == [discarded] and fight.exhaust_pile == [skill], "Dredge leaves discard alone and exhausts last")
	_start("shark", ["shark_dredge"])
	data.upgrade_card_instance(fight.hand[0])
	for i in 15:
		var item = data.make_card_instance("shark_defend")
		item.block = i
		fight.draw_pile.append(item)
	_play()
	var seen := {}
	for c in fight.hand + fight.exhaust_pile:
		if c.id == "shark_defend": seen[c.block] = true
	check(fight.energy == 2 and fight.hand.size() == 10 and fight.exhaust_pile.size() == 6 and seen.size() == 15, "Dredge+ fills to ten without discarding or duplicating leftovers")

func _check_chimp() -> void:
	for upgraded in [false, true]:
		_start("chimp", ["canopy_leap", "treetop_ambush", "canopy_rain"])
		if upgraded:
			for card in fight.hand: data.upgrade_card_instance(card)
		var hp: int = fight.enemies[0].hp
		_play()
		check(fight.player_view.block == (11 if upgraded else 8), "Canopy Leap Block")
		_play()
		check(hp - fight.enemies[0].hp == (12 if upgraded else 9), "Treetop Ambush damage")
		hp = fight.enemies[0].hp
		_play()
		check(hp - fight.enemies[0].hp == (14 if upgraded else 10) and fight.player_view.climb_dodge_pct == 75, "Canopy Rain and third Climb")

		_start("chimp", ["noxious_canopy", "chimp_sap_toss", "chimp_nettle_wrap", "chimp_blight_leap", "chimp_defend", "chimp_defend"])
		if upgraded:
			for card in fight.hand: data.upgrade_card_instance(card)
		fight.energy = 4
		hp = fight.enemies[0].hp
		_play()
		check(fight.energy == (4 if upgraded else 3), "Quick Hands cost")
		_play()
		fight._choose_card(fight.hand.size() - 1)
		check(hp - fight.enemies[0].hp == (17 if upgraded else 13), "Sap Toss damage")
		_play()
		fight._choose_card(fight.hand.size() - 1)
		check(fight.player_view.block == (9 if upgraded else 6), "Nettle Wrap Block")
		hp = fight.enemies[0].hp
		_play()
		check(hp - fight.enemies[0].hp == (37 if upgraded else 27), "Wild Swing after two discards")
		check(fight.energy == (2 if upgraded else 1), "Quick Hands refunds only the first discard")

func _check_discard() -> void:
	_start("chimp", ["noxious_canopy","chimp_simmer","catalyst_brew","venom_dart"])
	for i in 6: fight.draw_pile.append(data.make_card_instance("chimp_defend"))
	_play()
	_play()
	check(fight.hand.size() == 7 and fight.Flow.pick(fight) == "discard_hand", "Draw before choosing discards")
	fight._choose_card(0)
	check(fight.energy == 3 and fight._choice_panel.visible, "First refund and second choice")
	fight._choose_card(0)
	check(fight.hand.size() == 6 and fight.energy == 3 and not fight._choice_panel.visible, "Second discard draws one")
	check(fight._calc_hit_damage(data.make_card_instance("venom_flask"),fight.enemies[0]) == 11,"Discard scaling")
	var brew = fight.discard_pile.pop_at(1)
	check(brew.id == "catalyst_brew", "Discard order")
	fight.Flow.discard(fight,brew)
	check(fight.energy == 3, "One refund per physical card per turn")
	fight.hand.append(data.make_card_instance("catalyst_brew"))
	fight._commit_end_turn()
	check(fight.energy == 3, "Cleanup must not trigger discard bonuses")

func _check_volley() -> void:
	_start("eagle", ["eagle_white_volley"])
	fight.hand[0].cost = 0
	_play()
	for remaining in [3,2,1]:
		check(fight.energy == remaining and fight.hand.size() == 1 and fight.hand[0].cost == 1, "Spectral copies cost one despite discounts")
		_play()
	check(fight.energy == 0 and not fight._can_play_card(fight.hand[0]),"Spectral chain must stop")
	fight._commit_end_turn()
	check(fight.hand.is_empty() and fight.exhaust_pile.size() == 4 and fight.discard_pile.size() == 1, "Only original Volley recycles")

func _check_colony_instinct() -> void:
	_start("anteater", ["anteater_colony_instinct", "tunnel_rush", "anteater_moss_mantle"])
	var power = data.make_card_instance("anteater_colony_instinct",true)
	check(fight.hand[0].cost == 1 and power.cost == 0, "Colony Instinct upgrade")
	_play()
	var ant = fight.hand[0]
	data.upgrade_card_instance(ant)
	_play()
	check(fight.hand.size() == 2 and fight.hand.back() == ant and not is_same(fight.hand.back(),ant), "Independent upgraded copy in hand")
	check(fight.discard_pile.size() == 2, "Keep the usual two Ants in discard")
	_play()
	check(fight.hand.size() == 1, "Only the first Merge card per turn")
	fight._start_player_turn()
	fight.hand.assign([power,ant.duplicate(true)])
	_play()
	_play()
	check(fight.hand.size() == 2 and not is_same(fight.hand[0],fight.hand[1]), "New turn and two stacked Colony Instincts")
	fight._fuse_pair()
	check(fight.hand.front().name == "Tunnel Collapse" and fight.hand.front().upgraded, "Merge the copies")
	fight._start_player_turn()
	fight.hand.assign([fight.hand.front()])
	_play()
	check(fight.hand.is_empty(), "A merged result should never replicate")
	for i in 10: fight.hand.append(data.make_card_instance("tunnel_rush"))
	_play()
	check(fight.hand.size() == 10, "Stacked Colony Instinct respects the hand limit")

func _check_fuse() -> void:
	for id in ["anteater_shale_coat", "tunnel_rush", "anteater_moss_mantle"]:
		var base = data.make_card_instance(id)
		var plus = data.make_card_instance(id,true)
		var normal = fight.Flow.fused(base,base)
		for mixed in [fight.Flow.fused(base,plus),fight.Flow.fused(plus,base)]:
			check(mixed == normal, "Mixed Merge differs by order or keeps an upgrade " + id)
		var improved = fight.Flow.fused(plus,plus)
		check(improved.upgraded and data.get_card_display_name(improved).ends_with("+"), "Merged upgrade missing " + id)
		if id == "tunnel_rush": check(normal.damage == 20 and improved.damage == 24, "Tunnel Collapse+")
		if id == "anteater_moss_mantle": check(improved.gain_energy == 2, "Moss Queen+")
		if id == "anteater_shale_coat":
			var edited = base.duplicate(true)
			edited.block += 4
			check(fight.Flow.fused(plus,edited).block == 23, "A single edit must contribute once")
		check("Merge" in data.get_card_description(base) and "Merge" in data.mechanic_tags(base), "Missing Merge keyword")
		_start("anteater", [id, "anteater_defend"])
		fight._commit_end_turn()
		check(fight.hand.size() == 1 and fight.hand[0].id == id, "Unpaired Ants should Retain")
		fight.draw_pile.append(data.make_card_instance(id))
		fight._start_player_turn()
		fight.energy = 0
		fight._fuse_pair()
		check(not fight.hand[0].has("retain") and not fight.hand[0].has("fuse"), "Fused Ants should stop retaining and pairing")

	for fuse in [true,false]:
		_start("anteater", ["anteater_shale_coat","anteater_shale_coat"])
		for i in 2: fight.draw_pile.append(data.make_card_instance("anteater_strike"))
		check(fight._fuse_btn.visible,"Missing optional fusion")
		if fuse:
			fight._fuse_btn.pressed.emit()
			check(fight.hand.size()==1 and not fight._fuse_btn.visible,"Fuse pair")
			_play()
			check(fight.player_view.block==19 and fight.hand.size()==2, "United Shield")
			check(fight.exhaust_pile.is_empty() and fight.discard_pile.size()==1 and fight.discard_pile[0].name=="United Shield", "United Shield should discard without replicating")
			fight._draw_cards(1)
			check(fight.hand.size()==3 and fight.hand.back().name=="United Shield", "Redraw United Shield")
			for i in 2: fight.draw_pile.append(data.make_card_instance("anteater_strike"))
			_play(2)
			check(fight.player_view.block==38 and fight.hand.size()==4, "United Shield draws on every play")
		else:
			_play()
			_play()
			check(fight.player_view.block==14 and fight.hand.is_empty(), "Unfused shields")
		check(fight.energy==3,"Fusion and shields are free")

	for upgrades in [1,2]:
		_start("anteater", ["anteater_shale_coat","anteater_shale_coat"])
		for i in upgrades: data.upgrade_card_instance(fight.hand[i])
		fight._refresh_all_ui()
		var amount = 23 if upgrades == 2 else 19
		check(fight._fuse_btn.tooltip_text.contains("Gain %d Block" % amount), "Preview combined Block")
		fight._fuse_btn.pressed.emit()
		_play()
		check(fight.player_view.block==amount and fight.hand.is_empty(), "Keep both upgrades when fusing")

	_start("anteater",["anteater_shale_coat","tunnel_rush","anteater_moss_mantle"])
	check(not fight._fuse_btn.visible, "Different Ants must not fuse")
	fight.hand.append(data.make_card_instance("tunnel_rush",true))
	fight.hand.append(data.make_card_instance("anteater_moss_mantle"))
	fight._refresh_all_ui()
	check(fight.Flow.pairs(fight).size()==2, "Offer both matching pairs")
	fight._fuse_pair(0)
	check(fight.hand.size()==5, "Reject nonmatching pair")
	fight._fuse_btn.pressed.emit()
	check(fight._fuse_menu.item_count==2, "Show both fusion options")
	fight._fuse_menu.id_pressed.emit(2)
	fight._fuse_menu.hide()
	check(fight.hand[2].name=="Moss Queen" and not fight.hand[2].has("replicate"), "Choose a specific pair")
	_play(2)
	check(fight.energy==4 and fight.player_view.get_status("ants")==12, "Moss Queen recruits and grants Energy")
	fight._fuse_btn.pressed.emit()
	check(fight.hand[1].target=="all_enemies" and fight.hand[1].damage==20, "Mixed Tunnel pair")
	var before: int = fight.enemies[0].hp
	_play(1)
	check(before-fight.enemies[0].hp==20 and fight.discard_pile.size()==2, "Tunnel Collapse does not copy")

func _drag_over(source: int, target: int) -> Vector2:
	var a = fight._hand_widgets[source]
	var b = fight._hand_widgets[target]
	fight._on_card_pressed(a, a.get_global_transform() * (a.size * 0.5))
	var point: Vector2 = b.get_global_transform() * (b.size * 0.5)
	fight._pointer_position = point
	fight._drag_moved = true
	fight._process(0.016)
	return point

func _check_drag_fusion() -> void:
	var audio = root.get_node("AudioManager")
	var shield := "anteater_shale_coat"
	_start("anteater", [shield, "tunnel_rush", shield, shield])
	data.upgrade_card_instance(fight.hand[2])
	fight.energy = 0
	fight._refresh_all_ui()
	check(fight.Flow.pair(fight) == [0,3], "Merge pair should save the only upgraded copy")
	for i in 4:
		check(fight._hand_widgets[i].merge_ready == (i != 1), "All matches should glow, including third copy")
	var point := _drag_over(0, 1)
	fight._finish_card_drag(point)
	check(not fight._fusion.visible and fight.hand.size() == 4, "Mismatched drop should cancel")
	point = _drag_over(3, 0)
	check(fight._fusion.visible and audio._fusion_player.playing, "A match should glow and chime")
	check("United Shield" in fight._merge_tip.text and "19" in fight._merge_tip.text, "Merge preview should describe the matched pair")
	fight._pointer_position = Vector2(0, 0)
	fight._process(0.016)
	check(not fight._fusion.visible and not audio._fusion_player.playing, "Leaving the match should stop the glow and chime")
	fight._finish_card_drag(Vector2(0, fight.get_viewport_rect().size.y - 1))
	check(fight.hand.size() == 4, "Release away from a match should cancel")
	point = _drag_over(3, 0)
	fight._finish_card_drag(point)
	check(not fight._fusion.visible and not audio._fusion_player.playing, "Drop must end the hover effect")
	check(fight.hand.size() == 3 and fight.hand[0].block == 19 and fight.hand[2].upgraded and fight.energy == 0, "Leave unselected upgrade untouched")
	check(not fight._hand_widgets[0].merge_ready and not fight._hand_widgets[2].merge_ready, "Old glow after merging")
	_start("anteater", ["tunnel_rush", "tunnel_rush"])
	point = _drag_over(0, 1)
	fight._refresh_all_ui()
	fight._finish_card_drag(point)
	check(fight.hand.size() == 1 and fight.hand[0].name == "Tunnel Collapse" and not fight._targeting_arrow.active, "Merge targeted cards immediately after hand rebuild")
	_start("anteater", ["tunnel_rush", "tunnel_rush"])
	point = _drag_over(0, 1)
	fight.hand[1] = fight.hand[1].duplicate(true)
	fight._finish_card_drag(point)
	check(not fight._fusion.visible and fight.hand.size() == 2, "Reject stale drop")
	fight._refresh_all_ui()
	for pair in [[0,0],[0,2],[-1,1]]:
		check(fight.Flow.exact_pair(fight,pair[0],pair[1]).is_empty(), "Invalid fusion indices")
	point = _drag_over(0, 1)
	fight.input_blocked = true
	check(not audio._fusion_player.playing and fight._dragging_card.is_empty(), "Modal interrupts fusion")
	fight.input_blocked = false

func _check_hunt() -> void:
	_start("tiger",["tiger_dread_call","tiger_open_season","tiger_expose","tiger_blood_debt","tiger_red_arc"])
	fight.energy = 7
	for i in 5: fight.draw_pile.append(data.make_card_instance("tiger_strike"))
	var enemy = fight.enemies[0]
	enemy.current_intent = {"damage":21,"type":"attack","label":"Strike"}
	_play()
	_play()
	check(enemy.announced_hit(false,false,true)==21, "Dread Call needs Vulnerable")
	_play()
	check(fight.draw_pile.size()==5, "Applying Vulnerable does not retroactively draw")
	check(enemy.announced_hit(false,false,true)==10 and enemy.announced_hit(false,false)==21, "Dread Call preview only protects its owner")
	_play()
	check(fight.draw_pile.size()==4, "Open Season draws once for two hits")
	_play()
	check(fight.draw_pile.size()==3, "Open Season counts area attacks")
	fight.player_view.add_status("hunt_guard", 1)
	check(fight.player_view.get_status("hunt_guard")==1, "Dread Call does not stack")
	var hp: int = fight.player_view.hp
	await fight._resolve_intent(enemy, enemy.current_intent, "attack", fight._combat_generation)
	check(hp-fight.player_view.hp==10, "Dread Call actual damage matches intent")

func _check_foresight() -> void:
	_start("eagle", ["eagle_dust_devil", "keen_sight", "eagle_strike"])
	fight.draw_pile.append(data.make_card_instance("eagle_tailwind"))
	_play()
	check(fight.Flow.pick(fight) == "put_on_top", "Dust Devil must offer a hand choice")
	fight._choose_card(1)
	fight._draw_cards(1)
	check(fight.hand.back().id == "eagle_strike" and fight.draw_pile.back().id == "eagle_tailwind", "Dust Devil must draw the selected card next")
	_start("eagle", ["keen_sight","gale_gust","eagle_tailwind"])
	fight.draw_pile.append(data.make_card_instance("eagle_strike"))
	_play()
	_play()
	fight._choose_card(1)
	check(fight._draw_btn.face_card.id == "eagle_strike", "Face-up prepared card")
	var hp: int = fight.enemies[0].hp
	_play()
	check(fight.energy == 1 and fight.enemies[0].hp < hp and fight._draw_btn.face_card.is_empty(), "Free play must remove the shown card")
	_start("eagle", ["eagle_tailwind"])
	fight.draw_pile.append(data.make_card_instance("eagle_tailwind"))
	_play()
	check(fight.draw_pile.size()==1 and fight.player_view.block==3, "No recursive free-play chain")

func _check_growth() -> void:
	_start("duo", ["duo_feather_flick","duo_bring_it_back"])
	_play()
	_play()
	check(fight.hand[0].damage == 10 and data.CARDS.duo_feather_flick.damage == 7,"Fetched damage grows only in combat")

# Descriptive measure only. Count each status and each rule, grouping its
# parameters, with payment and lifecycle keywords excluded across all rarities.
func _survey() -> void:
	var unique := {}
	for hero in data.HEROES:
		for id in data.get_reward_card_pool(hero): unique[id] = true
	var counts := {}
	for id in unique:
		var c = data.CARDS[id]
		var n := 0
		for group in ["buffs","debuffs","self_debuffs"]: n += c.get(group,{}).size()
		for key in ["add_cards","block","cleanse","climb","combo","compress","constrict","advance","antivenom","damage","delayed_damage","discard_hand","draw","exhaust_hand","exhaust_top","fatal_hp","fetch","discard_bites","transform_hand","return_bites","dredge","damage_per_bite","gain_energy","grow_damage","heal","next_energy","on_discard_draw","on_discard_energy","play_exhaust","play_top","put_on_top","relay_block","relay_damage","relay_draw","replicate","reveal_top","shed","special","retain","bonus_if","damage_per_discard","damage_per_exhaust","fuse","spectral_copy"]:
			if c.has(key): n += 1
		counts[n] = int(counts.get(n,0))+1
	print("Distinct base reward cards by effect count ",counts)
