extends RefCounted

# Branch only at stable room decisions. After the specified decisions, the
# same policy finishes each run. The checkpoint belongs to the parent.
var Gifts = load("res://scripts/core/GuardianGifts.gd")
var bot
var game
var run
var cfg: Dictionary
var leaves := []
var cut := false
var captured := false

func simulate(driver) -> Dictionary:
	bot = driver
	game = bot.game
	run = bot.run
	cfg = bot.config
	if cfg.load.is_empty():
		OS.set_environment("LION_PLAYTEST_SEED",str(int(cfg.seed)))
		game._on_hero_chosen(cfg.hero,run.LEVELS.find(cfg.difficulty))
	else:
		bot._load()
		assert(bot.combat.teammates.is_empty())
	bot.theme_cards = []
	if bot.result.is_empty():
		bot.result = {"hero":run.hero_id,"seed":int(run.rng.seed),"build":"Open","fights":[],
			"route":[],"drafts":[],"plays":{},"potions_used":[],"blessings":[],"rest_actions":[]}
	if cfg.branch.is_empty() and not cfg.at_fight:
		bot._save()
		captured = true
	await _roll([])
	if cfg.at_fight:
		assert(game._current_screen == bot.combat and not game._end_modal.visible, "Campaign ended before the requested fight")
		return {}
	assert(not leaves.is_empty())
	return {"hero":run.hero_id,"seed":run.rng.seed,"leaves":leaves,"complete":not cut,"reached":captured,"policy":cfg.policy}

func _room() -> String:
	if game._current_screen == game._reward_screen and game._reward_screen.offer.has("choices"):
		return "chest"
	return game._capture_resume_info().screen

func _roll(path: Array) -> void:
	for step in 260:
		await bot.process_frame
		if game._end_modal.visible:
			assert(run.hp <= 0 or (run.stats_bosses_slain == 5 and run.floor_num == 66))
			assert(bot.result.potions_used.is_empty())
			leaves.append({"path":path,"outcome":"win" if run.hp>0 else "loss","act":run.act_index+1,
				"floor":run.floor_num,"hp":run.hp,"bosses":run.stats_bosses_slain,"turns":run.stats_turns_taken,
				"relics":run.relics.duplicate(),"deck":run.deck.map(func(c):return c.id+("+" if c.get("upgraded",false) else "")),
				"plays":bot.result.plays.duplicate(),"fights":bot.result.fights.duplicate(true),
				"drafts":bot.result.drafts.duplicate(true),"blessings":bot.result.blessings.duplicate(true)})
			return
		var room := _room()
		if room == "combat" and bot.result.fights.size()+1 == cfg.at_fight:
			return
		if path.size() < cfg.branch.size() and cfg.branch[path.size()] == room and run.floor_num >= cfg.floor:
			var actions := _choices(room)
			if not actions.is_empty():
				if not captured:
					bot._save()
					captured = true
				var snapshot: Dictionary = bot.state.checkpoint()
				var log: Dictionary = bot.result.duplicate(true)
				for action in actions:
					if leaves.size() >= cfg.limit:
						cut = true
						break
					bot.state.resume(snapshot)
					assert(bot.state.checkpoint() == snapshot, "Restore diverged before " + room)
					bot.result = log.duplicate(true)
					bot.plan.clear()
					action.room = room
					action.floor = run.floor_num
					_apply(action)
					await _roll(path + [action])
				return
		match room:
			"blessing": bot._choose_blessing()
			"map": bot._choose_room()
			"combat":
				bot.plan.clear()
				await bot._fight()
			"chest","reward": bot._claim_rewards()
			"rest": bot._use_rest_site()
			"shop": bot._shop()
			"event": bot._choose_event()
			_: assert(false,"Unknown room "+room)
		assert(bot.failure.is_empty(),bot.failure)
	assert(false,"Campaign exceeded step limit")

func _edit_choices(opt: Dictionary, slots: Array, n: int, out: Array) -> void:
	var id: String = opt.edit
	if slots.size() == n or (id == "unwind" and not slots.is_empty() and slots.size()<run.deck.size()):
		if not Gifts.Edits.valid_last(id,run.deck[slots.back()]): return
		var choices := [""]
		if opt.has("rare_ids"):
			choices = opt.rare_ids.filter(func(k):return k != run.deck[slots[0]].id).slice(0,3)
		for key in choices:
			out.append({"id":id,"slots":slots,"targets":slots.map(func(i):return run.deck[i].id),"replacement":key})
		if slots.size() == n: return
	for i in run.deck.size():
		if i in slots or not Gifts.Edits.eligible(id,run.deck[i]): continue
		if id == "unwind" and slots.size()+1 >= run.deck.size(): continue
		if not slots.is_empty() and id not in ["prune","feed","destiny"] and i < slots.back(): continue
		_edit_choices(opt,slots+[i],n,out)
		if out.size() > cfg.limit: return

func _choices(room: String) -> Array:
	var choices := []
	match room:
		"blessing":
			var b = game._blessing_screen
			if cfg.catalog:
				var giver = b.guardian_for(run.act_index,b.guide_index).giver
				var ids = Gifts.relic_ids("guardian",giver)
				b.offers = Gifts.catalog(giver).filter(func(o):return Gifts.eligible(o,ids))
				for o in b.offers:
					if o.id in ["rewrite","rebirth"]: o.rare_ids = Gifts.Edits.choices(o.id)
			var extra := []
			for opt in b.offers:
				if opt.has("edit"):
					var edits := []
					_edit_choices(opt,[],Gifts.EDITS[opt.id][2],edits)
					assert(not edits.is_empty())
					choices.append(edits.pop_front())
					extra.append_array(edits)
				elif opt.id == "kings_weakness":
					for i in Gifts.WEAKNESSES.size(): choices.append({"id":opt.id,"variant":i})
				else: choices.append({"id":opt.id})
			choices.append_array(extra)
		"map":
			for id in run.get_available_next_node_ids(): choices.append({"id":id,"type":run.get_node_by_id(id).type})
		"rest":
			if run.hp < run.max_hp and not run.has_relic("bloodmoon_idol"): choices.append({"id":"heal"})
			if run.cub_max_hp > 0 and run.cub_hp == 0: choices.append({"id":"revive"})
			choices.append({"id":"leave"})
			for i in run.deck.size():
				var c = run.deck[i]
				if not c.get("upgraded",false) and c.has("upgrade"):
					choices.append({"id":"upgrade","slot":i,"card":c.id})
		"shop":
			var shop = game._shop_screen
			choices.append({"id":"leave"})
			for i in shop._price_entries.size():
				var e = shop._price_entries[i]
				if e.category != "potions" and not e.sold and not e.btn.disabled and e.price <= run.gold:
					choices.append({"id":e.id,"slot":i,"price":e.price})
			if not shop._removed_here and run.card_remove_cost <= run.gold:
				for i in run.deck.size(): choices.append({"id":"remove","slot":i,"card":run.deck[i].id})
		"event":
			for button in game._event_screen._choices_box.get_children():
				if button.disabled or button.is_queued_for_deletion(): continue
				var action = button.get_meta("playtest_option",{"action":"leave"}).action
				if "potion" not in action: choices.append({"id":action,"label":button.text})
		"chest":
			for id in game._reward_screen.offer.choices: choices.append({"id":id})
			choices.append({"id":"skip"})
		"reward":
			var offer = game._reward_screen.offer
			if not offer.has("cards"): return []
			for i in offer.cards.size():
				var card = offer.cards[i]
				choices.append({"id":card.id,"slot":i,"upgraded":card.get("upgraded",false)})
			choices.append({"id":"skip"})
	return choices

func _apply(a: Dictionary) -> void:
	match a.room:
		"blessing":
			var b = game._blessing_screen
			var opt = b.offers.filter(func(o):return o.id==a.id).front()
			b._apply_blessing(opt)
			if b.preview.visible: b.preview.accept.pressed.emit()
			if b.picker.visible:
				b.picker.hide()
				b._edit_selected(a.slots)
			if b._card_pick_box.visible:
				if a.has("variant"): b._card_pick_row.get_child(a.variant).pressed.emit()
				else:
					var w = b._card_pick_row.get_children().filter(func(c):return c.card_data.id==a.replacement).front()
					w.card_clicked.emit(w)
			assert(b.completed and game._current_screen == game._map_screen)
		"map": game._map_screen.node_selected.emit(run.visit_node(a.id))
		"rest":
			var rest = game._rest_screen
			match a.id:
				"heal":rest._on_rest()
				"revive":rest._on_revive()
				"upgrade":
					rest._pending_upgrade_idx = a.slot
					rest._on_confirm_upgrade()
			assert(a.id == "leave" or rest._used)
			rest._leave_btn.pressed.emit()
		"shop":
			var shop = game._shop_screen
			if a.id == "remove":
				shop._pending_remove_idx = a.slot
				shop._on_confirm_remove()
				assert(shop._removed_here)
			elif a.id != "leave":
				var entry = shop._price_entries[a.slot]
				entry.btn.pressed.emit()
				shop._pull_btn.pressed.emit()
				assert(entry.sold)
				if shop._busy: shop._drop.custom_step(1.0)
			shop.finished.emit()
		"event":
			var button = game._event_screen._choices_box.get_children().filter(func(b):return not b.is_queued_for_deletion() and b.text==a.label).front()
			bot._resolve_event_button(button)
		"chest","reward":
			var r = game._reward_screen
			if a.room == "chest":
				if r.offer.get("sealed",false): r._open_chest()
				if a.id == "skip":r._skip_choice()
				else:r._choice_row.get_child(r.offer.choices.find(a.id)).pressed.emit()
			else:
				if r.offer.has("relic") and not r.offer.get("relics_claimed",false):
					r._entries.relic.pressed.emit()
				r._show_picker("cards")
				if a.id == "skip":r._skip_card_btn.pressed.emit()
				else:
					var widget = r._cards_row.get_child(a.slot)
					widget.card_clicked.emit(widget)
			if game._current_screen == r and not game._end_modal.visible:
				assert(r._continue_btn.visible)
				r._continue_run()
