extends RefCounted

# Synthetic, explicitly controlled hands. A card replaces a fixed slot in
# the control hand. A relic is added before the opening draw. They can be
# deliberately combined outside normal progression to stress the engine.
var bot
var cfg: Dictionary
var data
var rng := RandomNumberGenerator.new()
var complete := true
var cache := {}
var pool := []

func run(driver) -> Dictionary:
	bot = driver
	cfg = bot.config
	data = bot.data
	rng.seed = int(cfg.seed)
	bot._party([cfg.hero]+cfg.allies)
	bot._scenario(cfg.hero,cfg.enemies,cfg.hand,cfg.relics)
	var baseline: Array = bot.combat.hand.map(func(c):return c.id+("+" if c.get("upgraded",false) else ""))
	pool = data.get_reward_card_pool(cfg.hero)
	if cfg.mode == "hunt": return _hunt(baseline)
	var items: Array = cfg.items.duplicate()
	if cfg.pool == "cards": items = pool.duplicate()
	if cfg.pool == "relics":
		items = data.RELICS.keys().filter(func(id):return bot.run.can_offer_relic(id))
	assert(not items.is_empty())
	var rows := []
	var control := _test(baseline,[])
	rows.append(control)
	var singles := []
	for i in items.size():
		# Paired items occupy separate slots. Compare each single in the
		# same slot it uses in the combination.
		var solo := _case(baseline,items[i],"")
		singles.append(solo)
		rows.append(solo)
	if cfg.pairs:
		for i in items.size():
			for j in range(i+1,items.size()):
				var other := _case(baseline,"",items[j])
				var both := _case(baseline,items[i],items[j])
				both.second_only = other.best
				both.interaction = both.best.score - singles[i].best.score - other.best.score + control.best.score
				both.pair_complete = both.complete and singles[i].complete and other.complete and control.complete
				rows.append(both)
	return {"hero":cfg.hero,"cases":rows,"enemies":bot.combat.current_enemy_ids,"complete":complete,"evaluations":cache.size()}

func _case(base: Array, first: String, second: String) -> Dictionary:
	var cards := base.duplicate()
	var relics := []
	var ids := [first,second]
	for i in 2:
		var id: String = ids[i]
		if id.is_empty(): continue
		if data.RELICS.has(id):
			assert(id != data.HEROES[cfg.hero].starter_relic and id not in cfg.relics)
			relics.append(id)
		else:
			assert(i < cards.size(),"Need more control cards")
			cards[i] = id
	var row := _test(cards,relics).duplicate()
	row.items = ids.filter(func(x):return not x.is_empty())
	return row

func _test(cards: Array, relics: Array) -> Dictionary:
	var key := var_to_bytes([cards,relics])
	if cache.has(key): return cache[key]
	bot._scenario(cfg.hero,cfg.enemies,cards,cfg.relics+relics)
	var search: Dictionary = bot.Solver.new(bot.state,cfg).solve()
	complete = complete and search.complete
	var row := {"hand":cards,"relics":relics,"best":search.best,"nodes":search.nodes,
		"complete":search.complete,"peak_chain":search.peak_chain,"peak_energy":search.peak_energy,
		"peak_block":search.peak_block}
	cache[key] = row
	return row

func _hunt(base: Array) -> Dictionary:
	var candidates: Array = cfg.items if not cfg.items.is_empty() else pool
	var elite := [_test(base,[])]
	var history := []
	for generation in int(cfg.generations):
		var batch := elite.duplicate()
		for n in int(cfg.population):
			var parent = elite[rng.randi_range(0,elite.size()-1)]
			var cards: Array = parent.hand.duplicate()
			var relics: Array = parent.relics.duplicate()
			for change in rng.randi_range(1,3):
				var item: String = candidates[rng.randi_range(0,candidates.size()-1)]
				if data.RELICS.has(item):
					if item in relics: relics.erase(item)
					elif item not in cfg.relics and item != data.HEROES[cfg.hero].starter_relic:
						if relics.size() == 2: relics.pop_front()
						relics.append(item)
				else:
					cards[rng.randi_range(0,cards.size()-1)] = item
			var trial := _test(cards,relics)
			if trial not in batch: batch.append(trial)
		batch.sort_custom(func(a,b):return a.best.score > b.best.score)
		elite = batch.slice(0,4)
		history.append(elite[0].best.score)
	return {"hero":cfg.hero,"cases":elite,"enemies":bot.combat.current_enemy_ids,"history":history,"evaluations":cache.size(),
		"complete":false,"all_inner_searches_complete":complete}
