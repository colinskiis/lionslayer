extends RefCounted

const Cards = preload("res://scripts/core/BlessingCards.gd")

static func eligible(id: String, card: Dictionary) -> bool:
	if card.get("slash",false): return false
	var playable := not bool(card.get("unplayable",false))
	match id:
		"light","pack": return card.rarity == "starter"
		"unwind": return card.rarity == "starter" or card.type == "curse"
		"carve","hone","guard","flight": return card.has("upgrade") and not card.get("upgraded",false)
		"master": return card.get("upgraded",false) and not card.get("masterwork",false) and playable
		"scout","prepare": return playable and not card.get("opening",false)
		"stone": return playable
		"echo","tide","graft": return card.type == "skill" and playable
		"poise": return card.type == "skill" and int(card.cost) > 0
		"temper": return card.type == "attack" and int(card.cost) > 0 and card.has("damage")
		"prophecy": return card.type == "attack"
	return true

static func valid_last(id: String, card: Dictionary) -> bool:
	if id == "prune": return eligible("hone",card)
	if id == "feed": return card.type == "attack" and card.has("damage")
	return true

static func pool(id: String) -> Array:
	var ids := GameData.get_reward_card_pool(RunState.hero_id,"" if id == "destiny" else "rare")
	if id != "rewrite":
		ids = ids.filter(func(key): return GameData.CARDS[key].has("upgrade"))
	return ids

static func possible(id: String, count: int) -> bool:
	var targets := RunState.deck.filter(func(c): return eligible(id,c))
	if id == "unwind": return not targets.is_empty() and RunState.deck.size() > 1
	if id in ["light","pack","purify","wash","eclipse"] and RunState.deck.size() <= count: return false
	if id in ["rewrite","rebirth","destiny"] and pool(id).size() < 4: return false
	return targets.size() >= count and targets.any(func(c): return valid_last(id,c))

static func choices(id: String) -> Array:
	var ids := pool(id)
	var result := []
	for i in 4:
		result.append(ids.pop_at(RunState.rng.randi_range(0,ids.size()-1)))
	return result

static func modify(id: String, card: Dictionary) -> void:
	match id:
		"scout","prepare": card.opening = true
		"stone","tide": Cards.etch(card,"block",5 if id == "stone" else 4)
		"prophecy": Cards.etch(card,"draw",1)
		"poise","orbit":
			if card.cost > 0: Cards.etch(card,"cost",-1)
		"feed": Cards.etch(card,"damage",6)
		"temper":
			Cards.etch(card,"cost",-1)
			Cards.etch(card,"damage",4)
			card.burnout = true
			card.exhaust = true
		"graft":
			Cards.etch(card,"heal",2)
			card.burnout = true
			card.exhaust = true
		"master":
			card.masterwork = true
			if card.has("damage"): Cards.etch(card,"damage",5)
			elif card.has("block"): Cards.etch(card,"block",7)
			elif int(card.cost) > 0: Cards.etch(card,"cost",-1)
			else: Cards.etch(card,"draw",2)
		"hone","carve","flight","guard","prune","echo":
			GameData.upgrade_card_instance(card)

static func apply(opt: Dictionary, indices: Array, rare := "") -> void:
	var id: String = opt.edit
	if RunState.has_relic(opt.bonus): return
	var slots := indices.duplicate()
	var names := PackedStringArray()
	for i in slots:
		names.append(GameData.get_card_display_name(RunState.deck[i]))
	match id:
		"light","pack","purify","unwind","wash","eclipse":
			slots.sort()
			slots.reverse()
			for i in slots: RunState.remove_card_from_deck(i)
			if id == "wash": RunState.gain_max_hp(6)
		"rewrite","rebirth":
			RunState.replace_card_in_deck(slots[0],GameData.make_card_instance(rare,id == "rebirth"))
			names.append("→ " + GameData.get_card_display_name(RunState.deck[slots[0]]))
		"destiny":
			var ids := pool(id)
			names.clear()
			for i in slots:
				var allowed := ids.filter(func(key): return key != RunState.deck[i].id)
				var key: String = allowed[RunState.rng.randi_range(0,allowed.size()-1)]
				ids.erase(key)
				RunState.replace_card_in_deck(i,GameData.make_card_instance(key,true))
				names.append(GameData.get_card_display_name(RunState.deck[i]))
		"echo","orbit":
			var copy: Dictionary = RunState.deck[slots[0]].duplicate(true)
			modify(id,copy)
			if id == "orbit": RunState.replace_card_in_deck(slots[0],copy)
			RunState.add_card_to_deck(copy)
			names[0] = GameData.get_card_display_name(copy)
		_:
			var sacrifice := -1
			if id in ["feed","prune"]: sacrifice = slots.pop_front()
			for i in slots:
				var card: Dictionary = RunState.deck[i]
				var before := card.duplicate(true)
				modify(id,card)
				RunState.card_upgraded.emit(before,card.duplicate(true))
			if id == "carve": RunState.gain_max_hp(4)
			if sacrifice >= 0: RunState.remove_card_from_deck(sacrifice)
	if not RunState.report.has("blessings"): RunState.report.blessings = {}
	RunState.report.blessings[opt.bonus] = opt.name + " · " + ", ".join(names)
	RunState.add_relic(opt.bonus)
