extends SceneTree

# Launched by verify.py against its temporary save directory.
var main
var rs
var gd
var gifts
var screen
var cs
var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	rs = root.get_node("RunState")
	if not rs._run_save_path().begins_with("res://isolated_saves/"):
		quit(2)
		return
	root.get_node("AudioManager").muted = true
	gd = root.get_node("GameData")
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	main._on_profile_selected(0)
	main._on_hero_chosen("tiger")
	gifts = load("res://scripts/core/GuardianGifts.gd")
	screen = main._blessing_screen
	cs = main._combat_screen
	# Preview both legendary offers in succession before committing to either.
	var kazi = gifts.catalog("Kazi")
	screen.open_blessing({"guide":0,"offers":[kazi[0],kazi[6],kazi[7]]})
	var original_deck = rs.deck.duplicate(true)
	var original_relics = rs.relics.duplicate()
	for i in [1, 2]:
		var button = screen._choices_box.get_child(i)
		button.mouse_entered.emit()
		await process_frame
		var card = screen._hover_card
		check(card.visible and card.card_data.get("id") == screen.offers[i].card, "Wrong legendary preview")
		check(screen.get_global_rect().encloses(card.get_global_rect()), "Clipped legendary preview")
		check(not screen._choices_box.get_global_rect().intersects(card.get_global_rect()), "Preview covers offers")
		button.mouse_exited.emit()
		check(not card.visible, "Preview stayed visible after mouse exit")
		button.grab_focus()
		check(card.visible, "Missing keyboard preview")
		button.pressed.emit()
		check(screen.preview.visible and not card.visible, "Preview overlapped confirmation")
		screen.close_picker()
	check(rs.deck == original_deck and rs.relics == original_relics, "Preview claimed a blessing")
	var rosters := [
		["Kazi"], ["Safi","Baro","Nuru"], ["Moyo","Luma","Tamu"],
		["Kito","Asha","Roko"], ["Eli","Zuri","Nala"],
	]
	var visitors := []
	var ids := {}
	check(screen.GUIDES.size() == rosters.size(), "One blessing roster per act")
	for act in rosters.size():
		check(screen.GUIDES[act].size() == rosters[act].size(), "Wrong roster size in act %d" % (act+1))
		for index in screen.GUIDES[act].size():
			var giver = screen.guardian_for(act,index).giver
			check(giver in rosters[act] and giver not in visitors, "Wrong act or repeated giver " + giver)
			visitors.append(giver)
			var catalog = gifts.catalog(giver)
			check(catalog.size() == 8,giver)
			for hero in gd.HEROES:
				rs.start_new_run(hero,2)
				rs.act_index = act
				rs.rng.seed = 165
				for i in 20:
					rs.base_energy = 3+i%2
					var rolled = gifts.roll(giver)
					check(rolled.all(func(o): return catalog.any(func(item): return item.id == o.id)), "Foreign blessing from " + giver)
					check(rolled.size() == 3 and not rolled.all(func(o): return o.kind == rolled[0].kind),"Diversity " + giver)
					for o in rolled:
						check(rolled.count(o)==1 and (rs.base_energy==3 or o.id not in rs.ENERGY_RELICS),"Duplicate/cap " + o.id)
			for opt in catalog:
				check(not ids.has(opt.id),opt.id)
				ids[opt.id] = true
				rs.start_new_run("tiger")
				rs.act_index = act
				rs.upgrade_card_in_deck(0)
				screen.open_blessing({"guide":index})
				var before = rs.deck.size()
				if opt.id in ["rewrite","rebirth"]: opt.rare_ids = gifts.Edits.choices(opt.id)
				check(gifts.eligible(opt,gifts.relic_ids("guardian",giver)),"Ineligible " + opt.id)
				screen._apply_blessing(opt)
				if opt.has("card"):
					check(screen.preview.visible and opt.card not in gd.get_reward_card_pool("tiger"),opt.card)
					screen.preview.accept.pressed.emit()
					check(rs.deck.size()==before+1 and rs.deck.back().id==opt.card,opt.card)
				elif opt.has("edit"):
					_choose_edit(opt)
				elif opt.id == "kings_weakness":
					screen._card_pick_row.get_child(0).pressed.emit()
					check(rs.relic_counters.get("kings_weakness")==1,opt.id)
				else:
					check(rs.has_relic(opt.id),opt.id)
				check(screen.completed and not screen._choices_box.visible,"Unfinished " + opt.id)
				check(main._current_screen == main._map_screen, "No automatic map transition " + opt.id)
				var rid = opt.relic if opt.has("relic") else opt.bonus
				check(rs.has_relic(rid) and UITheme.icon("relics", rid) != null, "Missing relic " + rid)
				if opt.has("edit"):
					check(rs.report.blessings.has(rid), "Missing edit record " + rid)
				var cards = rs.deck.duplicate(true)
				rs.save_run({"screen":"map"})
				rs.load_saved_run()
				check(rs.has_relic(rid), "Lost relic " + rid)
				rs.add_relic(rid)
				check(cards == rs.deck,"Changed on reload " + opt.id)
				await process_frame
	check(ids.size()==104,"Incomplete catalog")
	check(visitors.size()==gifts.POOLS.size(),"Unassigned blessing giver")
	# A saved guide is an index within its act. Reject stale offers even if
	# none of the choices carries a relic. Keep valid saves without rerolling.
	rs.start_new_run("tiger")
	rs.act_index = 1
	var safi = gifts.catalog("Safi")
	for foreign in [gifts.catalog("Kazi")[6], gifts.catalog("Baro")[4]]:
		screen.open_blessing({"guide":0,"offers":[safi[5],safi[6],foreign]})
		check(screen.offers.size()==3 and screen.offers.all(func(o): return safi.has(o)), "Wrong saved offer survived: " + foreign.id)
	screen.open_blessing({"guide":0,"offers":safi.slice(5,8)})
	check(screen.offers==safi.slice(5,8),"Valid deck and card choices changed")
	var old = gifts.catalog("Baro").slice(5,8)
	old[0].erase("bonus")
	for o in old.slice(1): o.erase("relic")
	screen.open_blessing({"guide":1,"offers":old})
	check(screen.offers == gifts.catalog("Baro").slice(5,8), "Pre-relic saves keep the rolled choices")
	_check_variable_edits()
	_check_living_deck()
	print("Checked 104 blessings, 13 givers, %d heroes, deck saves and choice UI" % gd.HEROES.size())
	var face = load("res://scripts/ui/CardWidget.gd").new()
	for card_data in gd.CARDS.values():
		if not card_data.has("giver"): continue
		face.setup(card_data)
		check(not face._type_label.text.contains(card_data.giver.to_upper()), "Ancient on card face " + card_data.id)
		if card_data.name == "Tidal Rush":
			check(face._type_label.text == "ATTACK", "Tidal Rush type label")
	face.free()
	main._show_screen(cs)
	for giver in gifts.Cards.PAIRS:
		for id in gifts.Cards.PAIRS[giver]:
			_fight()
			_play(id)
			check(rs.stats_cards_played==1,"Failed to play " + id)
			if id == "constellation":
				check(cs.hand.size()==3,"Star creation")
				_use(cs.hand[1])
				_use(cs.hand.back())
				check(cs.hand.size()==2 and not cs.hand.any(func(c): return c.has("token_icon")) and cs.energy==8,"Star limit")
			if id == "great_forge":
				for c in cs.hand.duplicate(): _use(c)
				check(cs.hand.is_empty() and cs.exhaust_pile.size()==4,"Forge")
			if id == "rewrite_fate":
				_use(cs.hand[1])
				check(cs.hand.is_empty(),"Single future")
				var hp = cs.enemies[0].hp
				_play("tiger_strike")
				check(hp-cs.enemies[0].hp == gd.CARDS.tiger_strike.damage * 3,"Destiny")
			if id == "eternal_garden":
				for i in 12:
					cs.hand.clear()
					cs._start_player_turn()
					check(cs.hand[0].id in gifts.Cards.FLOWERS,"Garden")
				check(cs._guardian_state.get("lotuses",0)<=2,"Unlimited healing")
			await process_frame
	_edge_cases()
	print("Checked 26 legendary cards, summons, evolution, counters and map rules")
	rs.delete_saved_run()
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_score()
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer: player.stop()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)

func _check_living_deck() -> void:
	check(rs.living_deck_gain() == 0, "Living Deck growth without the relic")
	rs.start_new_run("anteater")
	rs.act_index = 1
	rs.add_card_to_deck(gd.make_card_instance("injury"))
	check(rs.max_hp == 53 and rs.hp == 53, "Act II Living Deck growth")
	rs.act_index = 2
	screen.open_blessing({"guide":2})
	rs.take_damage(5)
	check(rs.deck_hp_preview({}, 1).contains("+3 Max HP"), "Act III Living Deck preview")
	check(main._event_screen._build_choice_tooltip({"action":"duplicate_card"}).ends_with("Gain 3 Max HP."),
		"Act III Living Deck duplicate preview")
	screen._apply_blessing(gifts.catalog("Tamu").filter(func(o): return o.id == "ancient_seed").front())
	check(screen.preview.accept.text.contains("+3 Max HP"), "Act III legendary preview")
	screen.preview.accept.pressed.emit()
	check(rs.max_hp == 56 and rs.hp == 51, "Act III permanent legendary growth")
	rs.save_run({"screen":"map"})
	rs.load_saved_run()
	check(rs.max_hp == 56 and rs.hp == 51 and rs.living_deck_gain() == 3, "Living Deck growth across saves")
	rs.act_index = 4
	rs.add_card_to_deck(rs.deck.back())
	check(rs.max_hp == 59 and rs.hp == 54, "Act V duplicate growth")

func _check_variable_edits() -> void:
	var picker = screen.picker
	var unravel = gifts.catalog("Zuri").filter(func(o): return o.id == "unwind").front()
	for count in [1, 2, 3]:
		rs.start_new_run("tiger")
		rs.act_index = 4
		rs.deck.resize(count)
		rs.deck[0] = gd.make_card_instance("injury")
		rs.add_card_to_deck(gd.make_card_instance("battle_trance"))
		screen.open_blessing({"guide":1})
		screen._apply_blessing(unravel)
		check(picker._confirm.disabled, "Empty Unravel selection")
		for i in count: picker._toggle(i)
		check(not picker._confirm.disabled, "Unravel count %d" % count)
		picker._confirm.pressed.emit()
		check(screen.completed and rs.deck.size() == 1 and rs.deck[0].id == "battle_trance",
			"Unravel did not remove %d selected cards" % count)

	var moons = gifts.catalog("Eli").filter(func(o): return o.id == "orbit").front()
	for id in ["battle_trance", "tiger_strike", "injury"]:
		rs.start_new_run("tiger")
		rs.act_index = 4
		var card = gd.make_card_instance(id)
		var expected = card.cost - 1 if card.cost > 0 else card.cost
		var slot = rs.deck.size()
		rs.add_card_to_deck(card)
		screen.open_blessing({"guide":0})
		screen._apply_blessing(moons)
		check(picker.eligible(card) and not picker.eligible(gd.make_card_instance("slash_nap")), "Twin Moons eligibility")
		picker._toggle(slot)
		picker._confirm.pressed.emit()
		check(screen.completed and rs.deck.size() == slot + 2, "Twin Moons duplicate " + id)
		for copy in rs.deck.slice(slot):
			check(copy.id == id and copy.cost == expected and gifts.Cards.restore(gifts.Cards.pack(copy)) == copy,
				"Twin Moons changed cost or save data for " + id)

func _choose_edit(opt: Dictionary) -> void:
	var picker = screen.picker
	check(picker.visible,"Picker " + opt.id)
	for index in rs.deck.size():
		if not picker.eligible(rs.deck[index]): continue
		if opt.id in ["prune","feed"] and index == 0: continue
		if picker.selected.size()+1 == picker.required and not gifts.Edits.valid_last(opt.id,rs.deck[index]): continue
		picker._toggle(index)
		if picker.selected.size() == picker.required: break
	check(not picker._confirm.disabled,"Invalid confirm " + opt.id)
	picker._confirm.pressed.emit()
	if opt.has("rare_ids"):
		var w = screen._card_pick_row.get_child(0)
		w.card_clicked.emit(w)

func _fight() -> void:
	rs.start_new_run("tiger")
	rs.relics.clear()
	cs.start_combat(["boss_lion_emperor"],"boss")
	cs.hand.clear()
	cs.energy = 10

func _use(card: Dictionary) -> void:
	cs._play_card(card,cs.enemies[0] if card.target=="enemy" else null)

func _play(id: String) -> void:
	var c = gd.make_card_instance(id)
	cs.hand.append(c)
	_use(c)

func _check_ivory_carving() -> void:
	var gift = gifts.catalog("Kazi").filter(func(o): return o.id == "carve")[0]
	gift.rules = "Old rules"
	gift.label = gift.rules
	var restored = gifts.restore_offers([gift], "Kazi")[0]
	check(restored.rules == "Upgrade a card. Gain 4 Max HP." and restored.rules in restored.label,
		"Saved Ivory Carving offers must use the current rules")
	rs.start_new_run("tiger")
	rs.relics.clear()
	rs.hp -= 10
	var base_max = rs.max_hp
	gifts.Edits.apply(restored, [0])
	check(rs.deck[0].get("upgraded",false) and rs.has_relic("ivory_heart"), "Carving upgrade and relic")
	check(rs.hp == base_max - 6 and rs.max_hp == base_max + 4, "Carving grants HP immediately")
	rs.save_run({"screen":"map"})
	rs.load_saved_run()
	gifts.Edits.apply(restored, [1])
	for win in 2:
		cs.start_combat(["lioness_scout"], "combat")
		cs._finish_victory()
	check(rs.max_hp == base_max + 4 and not rs.deck[1].get("upgraded",false), "One-time benefit across saves and victories")

func _edge_cases() -> void:
	_check_ivory_carving()
	_fight()
	rs.add_relic("scale_trial")
	var trial = gifts.catalog("Kito").filter(func(o): return o.id == "scale_trial")[0]
	trial.label = "old rules"
	var restored = gifts.restore_offers([trial],"Kito")[0]
	check("8 Block" in restored.label and "2 starting Thorns" in restored.label,"Trial by Fire should explain both rewards on resume")
	for i in 2: _play("tiger_strike")
	cs._commit_end_turn()
	cs._start_player_turn()
	_play("tiger_strike")
	cs._finish_victory()
	check(int(rs.relic_counters.get("scale_trial",0)) == 0,"Attacks on different turns cannot be added together")
	for win in 2:
		cs.start_combat(["boss_lion_emperor"],"boss")
		cs.hand.clear()
		cs.energy = 10
		for i in 4: _play("tiger_strike")
		cs._finish_victory()
		check(rs.relic_counters.get("scale_trial") == win + 1 and rs.has_relic("coal_scale") == (win == 1),"One trial credit per qualifying victory")
	cs.start_combat(["boss_lion_emperor"],"boss")
	cs.hand.clear()
	cs.energy = 10
	check(cs.player_view.get_status("thorns") == 2, "Trial starting Thorns")
	_play("predator_stance")
	_play("predator_stance")
	check(cs.player_view.block == 8, "Coal Scale grants Block only on the first Power")
	_fight()
	cs.start_combat(["royal_lion_guard","royal_lion_guard"],"combat")
	cs.hand.clear()
	cs.enemies[0].hp = 90
	cs.enemies[1].hp = 70
	cs.energy = 3
	_play("lantern_fox")
	_play("coal_cuirass")
	check(cs.energy == 0 and cs.player_view.block == 0, "Both Powers should cost three Energy total")
	_play("first_light")
	check(cs.player_view.block == 4 and cs.enemies[0].hp == 86 and cs.enemies[1].hp == 66, "Coal Cuirass should trigger once per Exhaust across all targets")
	cs.Blessings.end_turn(cs)
	check(cs.enemies[0].hp == 86 and cs.enemies[1].hp == 60, "Lantern Fox should hit the weakest enemy")
	_fight()
	rs.add_relic("phoenix")
	cs._lose_hero_hp(500)
	check(cs.player_view.hp==24 and not cs.player_view.dead,"Phoenix")
	cs._lose_hero_hp(500)
	check(cs.player_view.dead,"Phoenix repeated")
	_fight()
	rs.add_relic("sun_star")
	_play("tiger_strike")
	check(cs.hand.size()==2,"Sun Star empty hand")
	cs.hand.clear()
	_play("tiger_strike")
	check(cs.hand.is_empty(),"Repeated Sun Star")
	for i in 9: cs.hand.append(gd.make_card_instance("tiger_defend"))
	_play("constellation")
	check(cs.hand.size()==10,"Hand cap")
	_use(cs.hand[7])
	_use(cs.hand[7])
	check(cs.hand.size()==9 and not cs._guardian_state.has("reserve"),"Restore shelved cards")
	_fight()
	rs.add_relic("ancient_footprints")
	cs._commit_end_turn()
	check(cs.player_view.block==8,"Footprint rescue")
	rs.add_relic("golden_seed")
	rs.add_relic("lily_trial")
	var gold = rs.gold
	for i in 5: cs._finish_victory()
	check(rs.gold-gold==70 and rs.has_relic("moon_lily") and rs.max_hp==95,"Trial and growing Gold")
	rs.add_relic("hidden_path")
	rs.visit_node(rs.map_rows[0][0].id)
	check(rs.get_available_next_node_ids().size()==rs.map_rows[1].size(),"Crossing")
	var room = rs.map_rows[1].filter(func(n): return n.id not in rs.map_rows[0][0].next).front()
	rs.visit_node(room.id)
	check(not rs.can_cross(),"Crossing consumed")
	rs.advance_to_next_act()
	check(rs.can_cross() and not rs.relic_counters.has("golden_seed"),"Act reset")
	_fight()
	rs.deck = [gd.make_card_instance("ancient_seed")]
	var seed = rs.deck[0].duplicate(true)
	seed.seed_index = 0
	for i in 15: gifts.Cards.grow(cs,seed)
	check(rs.deck[0].id=="tree_of_life" and seed.art==gd.CARDS.tree_of_life.art,"Tree")
